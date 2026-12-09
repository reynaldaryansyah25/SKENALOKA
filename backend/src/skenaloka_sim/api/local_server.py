"""Run with python -m skenaloka_sim.api.local_server."""

import argparse
import json
import os
import re
import sqlite3
from dataclasses import asdict
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from threading import Thread
from urllib.parse import parse_qs, urlsplit

from skenaloka_sim.api.world_state import world_state_v1
from skenaloka_sim.application.session import SPEEDS, Command, Session, SessionError, SessionView
from skenaloka_sim.infrastructure.sqlite_store import MissingRecord, RecordError

ID = re.compile(r"[a-zA-Z0-9_-]{1,80}")


def valid_id(value: object) -> bool:
    return isinstance(value, str) and ID.fullmatch(value) is not None


def parse_command(body: object) -> Command:
    required = {"schema_version", "command", "expected_version", "run_id", "request_id"}
    if not isinstance(body, dict):
        raise ValueError("Perintah harus berupa objek.")
    kind = body.get("command")
    if kind == "create_project":
        required.update(("name", "template"))
        name = body.get("name")
        if (
            not isinstance(name, str)
            or not name.isprintable()
            or name != name.strip()
            or not 1 <= len(name) <= 80
            or body.get("template") != "village_food"
        ):
            raise ValueError("Nama proyek atau template tidak valid.")
    if kind == "open_project":
        required.add("project_id")
        if not valid_id(body.get("project_id")):
            raise ValueError("ID proyek tidak valid.")
    if kind == "speed":
        required.add("speed")
        if type(body.get("speed")) is not int or body["speed"] not in SPEEDS:
            raise ValueError("Speed harus 1, 2, atau 4.")
    if kind in ("restore", "fork_ab"):
        required.add("snapshot_id")
        if not valid_id(body.get("snapshot_id")):
            raise ValueError("snapshot_id tidak valid.")
    if kind == "switch_run":
        required.add("target_run_id")
        if not valid_id(body.get("target_run_id")):
            raise ValueError("target_run_id tidak valid.")
    if (
        set(body) != required
        or type(body["schema_version"]) is not int
        or body["schema_version"] != 1
        or kind
        not in (
            "play",
            "pause",
            "step",
            "reset",
            "speed",
            "checkpoint",
            "open_project",
            "create_project",
            "restore",
            "fork_ab",
            "switch_run",
            "add_food_12",
        )
        or not valid_id(body["request_id"])
        or not valid_id(body["run_id"])
        or type(body["expected_version"]) is not int
        or body["expected_version"] < 0
    ):
        raise ValueError("Periksa field perintah dan schema_version v1.")
    return Command(
        body["request_id"],
        body["run_id"],
        body["expected_version"],
        kind,
        body.get("speed"),
        body.get("snapshot_id"),
        body.get("target_run_id"),
        body.get("name"),
        body.get("template"),
        body.get("project_id"),
    )


def state_response(view: SessionView) -> dict:
    return {
        "schema_version": 1,
        "world": world_state_v1(view.world),
        "version": view.version,
        "playing": view.playing,
        "speed": view.speed,
        "gap": view.gap,
        "latest": {e["agent_id"]: e for e in view.latest},
        "events": view.events,
        "catalog": view.catalog,
        "mode": view.mode,
        "audit_tail": view.audit_tail,
        "storage_error": view.storage_error,
    }


class Handler(BaseHTTPRequestHandler):
    def log_request(self, code="-", size="-"):
        if int(code) >= 400:
            super().log_request(code, size)

    def reply(self, status: int, body: dict) -> None:
        data = json.dumps(body, ensure_ascii=False, allow_nan=False, separators=(",", ":")).encode()
        try:
            self.send_response(status)
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Cache-Control", "no-store")
            self.send_header("Content-Length", str(len(data)))
            self.end_headers()
            if self.command != "HEAD":
                self.wfile.write(data)
        except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
            pass  # Client may time out after the server committed a command.

    def error(self, status: int, code: str, message: str) -> None:
        self.reply(status, {"schema_version": 1, "error": {"code": code, "message": message}})

    def send_error(self, code, message=None, explain=None):
        if code == 501:
            self.error(405, "method_not_allowed", "Gunakan GET /v1/state atau POST /v1/commands.")
        else:
            self.error(code, "http_error", "Permintaan HTTP tidak dapat diproses.")

    def do_GET(self):
        path = urlsplit(self.path)
        try:
            query = parse_qs(
                path.query, keep_blank_values=True, strict_parsing=True, max_num_fields=3
            )
            if any(len(values) != 1 for values in query.values()):
                raise ValueError("Parameter duplikat.")
            session = self.server.session
            parts = path.path.strip("/").split("/")
            if parts in (["v1", "state"], ["v1", "active"]):
                if query:
                    if set(query) != {"run_id", "after"} or not valid_id(query["run_id"][0]):
                        raise ValueError("Gunakan run_id dan after bersama.")
                    view = session.view(query["run_id"][0], self.number(query, "after"))
                else:
                    view = session.view()
                data = state_response(view)
            elif len(parts) == 4 and parts[:2] == ["v1", "analytics"] and valid_id(parts[2]):
                rid, op = parts[2:]
                allowed = {
                    "overview": {"tick"},
                    "compare": {"other"},
                    "timeline": {"tick", "before", "agent"},
                    "event": {"sequence"},
                }
                if op not in allowed or set(query) - allowed[op]:
                    raise ValueError("Parameter analisis tidak valid.")
                params = {}
                for key in query:
                    if key in ("other", "agent"):
                        if not valid_id(query[key][0]):
                            raise ValueError("ID tidak valid.")
                        params[key] = query[key][0]
                    else:
                        params[key] = self.number(query, key)
                if op in ("compare", "event") and set(query) != allowed[op]:
                    raise ValueError("Parameter analisis kurang.")
                data = session.analytics(op, rid, **params)
            elif (
                len(parts) == 3
                and parts[:2] == ["v1", "projects"]
                and valid_id(parts[2])
                and not query
            ):
                project = next(
                    (p for p in session.projects()["projects"] if p["project_id"] == parts[2]), None
                )
                if project is None:
                    raise MissingRecord("Proyek tidak ditemukan.")
                data = {"project": project}
            elif parts == ["v1", "projects"] and not query:
                data = session.projects()
            elif (
                len(parts) == 2
                and parts[0] == "v1"
                and parts[1] in ("runs", "snapshots")
                and not query
            ):
                data = {parts[1]: session.catalog()[parts[1]]}
            elif (
                len(parts) == 3
                and parts[:2] == ["v1", "snapshots"]
                and valid_id(parts[2])
                and not query
            ):
                data = session.saved_state(parts[2])
            elif len(parts) == 4 and parts[:2] == ["v1", "runs"] and valid_id(parts[2]):
                rid, op = parts[2:]
                if op == "state" and not query:
                    data = state_response(session.history(rid))
                elif op == "history" and set(query) == {"tick"}:
                    data = state_response(session.history(rid, self.number(query, "tick")))
                elif op == "events" and set(query) <= {"after"}:
                    data = session.audit(rid, self.number(query, "after") if query else 0)
                else:
                    raise ValueError("Operasi atau parameter run tidak sesuai.")
            else:
                raise MissingRecord("Endpoint tidak ditemukan.")
            self.reply(200, {"schema_version": 1, **data})
        except MissingRecord as exc:
            self.error(404, "not_found", str(exc))
        except SessionError as exc:
            self.error(409, exc.code, exc.message)
        except (RecordError, sqlite3.Error) as exc:
            self.storage_failure(exc)
        except ValueError as exc:
            self.error(400, "invalid_query", str(exc))

    @staticmethod
    def number(query, key):
        if not re.fullmatch(r"[0-9]{1,16}", query[key][0]):
            raise ValueError("Angka query tidak valid.")
        return int(query[key][0])

    def storage_failure(self, exc):
        if isinstance(exc, RecordError):
            self.error(503, "invalid_record", str(exc))
        else:
            self.error(503, "database_unavailable", "Database lokal tidak tersedia.")

    def do_POST(self):
        if self.path != "/v1/commands":
            self.error(404, "not_found", "Endpoint tidak ditemukan.")
            return
        if self.headers.get_content_type() != "application/json":
            self.error(415, "media_type", "Gunakan application/json.")
            return
        try:
            length = int(self.headers.get("Content-Length", "0"))
            if not 0 < length <= 4096:
                self.error(413, "body_size", "Ukuran perintah harus 1 sampai 4096 byte.")
                return
            cmd = parse_command(json.loads(self.rfile.read(length).decode("utf-8")))
            receipt = self.server.session.execute(cmd)
        except SessionError as exc:
            self.error(409, exc.code, exc.message)
            return
        except MissingRecord as exc:
            self.error(404, "not_found", str(exc))
            return
        except (RecordError, sqlite3.Error) as exc:
            self.storage_failure(exc)
            return
        except (ValueError, RecursionError):
            self.error(400, "invalid_command", "JSON atau field perintah tidak sesuai kontrak v1.")
            return
        self.reply(200, {"schema_version": 1, **asdict(receipt)})


class LocalServer(ThreadingHTTPServer):
    def __init__(self, port: int = 8765, seed: int = 42, database: str | Path = ":memory:"):
        self.session = Session(seed, database)
        try:
            super().__init__(("127.0.0.1", port), Handler)
        except BaseException:
            self.session.close()
            raise
        self.clock = Thread(target=self.session.run_clock, name="simulation-clock", daemon=True)
        self.clock.start()

    def server_close(self):
        self.session.close()
        if hasattr(self, "clock"):
            self.clock.join()
        super().server_close()


def main():
    parser = argparse.ArgumentParser(description="API simulasi lokal Desa Lembah")
    parser.add_argument("--port", type=int, default=8765)
    parser.add_argument("--seed", type=int, default=42)
    base = Path(
        os.environ.get("LOCALAPPDATA")
        or os.environ.get("XDG_DATA_HOME")
        or Path.home() / ".local/share"
    )
    parser.add_argument("--db", type=Path, default=base / "Skenaloka" / "desa-lembah.sqlite3")
    args = parser.parse_args()
    args.db.parent.mkdir(parents=True, exist_ok=True)
    with LocalServer(args.port, args.seed, args.db) as server:
        print(f"Database proyek: {args.db.resolve()}", flush=True)
        print(f"Skenaloka siap di http://127.0.0.1:{server.server_port}/v1/state", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == "__main__":
    main()
