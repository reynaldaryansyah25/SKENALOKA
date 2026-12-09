"""Single desktop clock. Each mutation and its receipt commit together."""

import json
import sqlite3
from dataclasses import asdict, dataclass, field
from pathlib import Path
from threading import Condition
from time import monotonic
from uuid import uuid4

from skenaloka_sim.application import metrics
from skenaloka_sim.application.branching import (
    add_warehouse_food,
    child_frame,
    frame,
    load_world,
    summary,
)
from skenaloka_sim.application.records import inspection_record
from skenaloka_sim.application.simulation import step
from skenaloka_sim.domain.world import WorldState, create_initial_world
from skenaloka_sim.infrastructure.sqlite_store import (
    MissingRecord,
    RecordError,
    SQLiteStore,
    canonical,
)

SPEEDS = (1, 2, 4)


class SessionError(ValueError):
    def __init__(self, code: str, message: str):
        super().__init__(f"{code}: {message}")
        self.code = code
        self.message = message


@dataclass(frozen=True, slots=True)
class Command:
    request_id: str
    run_id: str
    expected_version: int
    command: str
    speed: int | None = None
    snapshot_id: str | None = None
    target_run_id: str | None = None
    name: str | None = None
    template: str | None = None
    project_id: str | None = None


@dataclass(frozen=True, slots=True)
class Receipt:
    request_id: str
    run_id: str
    version: int
    details: dict = field(default_factory=dict)


@dataclass(frozen=True, slots=True)
class SessionView:
    world: WorldState
    version: int
    playing: bool
    speed: int
    latest: list
    events: list
    gap: bool
    catalog: dict
    mode: str
    storage_error: str
    audit_tail: list


class Session:
    def __init__(self, seed: int = 42, database: str | Path = ":memory:"):
        self._condition = Condition()
        self._closed = False
        self._deadline = 0.0
        self._clock_error = ""
        self.store = SQLiteStore(database)
        try:
            with self.store.transaction():
                self.store.start_project(
                    lambda: create_initial_world(run_id=uuid4().hex, seed=seed)
                )
        except BaseException:
            self.store.db.close()
            raise

    def _view(self, p, doc, cursor, mode):
        world = load_world(doc["world"])
        if cursor > world.event_sequence:
            raise SessionError("cursor_ahead", "Urutan event melampaui head run.")
        recent = doc["recent"]
        tail = self.store.audit_tail(world.run_id, world.tick) if mode == "replay" else []
        return SessionView(
            world,
            p["version"],
            bool(p["playing"]) and mode == "live",
            p["speed"],
            doc["latest"],
            [e for e in recent if e["sequence"] > cursor],
            bool(recent and cursor < recent[0]["sequence"] - 1),
            {**self.store.catalog(), "active_run_id": p["active_run"]},
            mode,
            self._clock_error,
            tail,
        )

    def view(self, run_id: str | None = None, after: int = 0) -> SessionView:
        with self._condition:
            p = self.store.project()
            rid = p["active_run"]
            return self._view(
                p, self.store.recorded_frame(rid), after if rid == run_id else 0, "live"
            )

    def history(self, rid, tick=None):
        with self._condition:
            self.store.verify(rid)
            doc = self.store.recorded_frame(rid, tick)
            return self._view(self.store.project(), doc, 0, "replay")

    def snapshot(self, sid):
        with self._condition:
            return self.store.snapshot(sid)[0]

    def saved_state(self, sid):
        with self._condition:
            metadata, doc = self.store.snapshot(sid)
            return {"snapshot": metadata, **doc}

    def projects(self):
        with self._condition:
            return self.store.projects()

    def catalog(self):
        with self._condition:
            p = self.store.project()
            return {"projects": [{**p, "config": json.loads(p["config"])}], **self.store.catalog()}

    def analytics(self, kind, rid, **options):
        with self._condition:
            match kind:
                case "overview":
                    return metrics.overview(self.store, rid, options.get("tick"))
                case "compare":
                    return metrics.compare(self.store, rid, options["other"])
                case "timeline":
                    return metrics.timeline(self.store, rid, **options)
                case "event":
                    self.store.verify(rid)
                    return {"event": self.store.event_detail(rid, options["sequence"])}
                case _:
                    raise MissingRecord("Analisis tidak ditemukan.")

    def audit(self, rid, after):
        with self._condition:
            return self.store.audit(rid, after)

    def _advance(self, rid):
        old = self.store.recorded_frame(rid)
        result = step(load_world(old["world"]))
        latest = [inspection_record(e) for e in result.events]
        recent = (old["recent"] + [summary(e) for e in latest])[-96:]
        self.store.append(
            frame(result.world, latest, recent),
            [
                (
                    e["result"]["proposal"]["kind"] if e["result"]["accepted"] else "rejected",
                    e["agent_id"],
                    e,
                )
                for e in latest
            ],
        )

    def _apply(self, cmd, project):
        rid = project["active_run"]
        playing, speed = project["playing"], project["speed"]
        details = {}
        match cmd.command:
            case "open_project" | "create_project":
                if playing:
                    self.store.set_controls(rid, False, speed)
                if cmd.command == "create_project":
                    if cmd.template != "village_food" or not cmd.name or not cmd.name.strip():
                        raise SessionError("invalid_command", "Nama atau template tidak valid.")
                    self.store.create_project(
                        create_initial_world(run_id=uuid4().hex, seed=42), cmd.name
                    )
                else:
                    self.store.select_project(cmd.project_id)
                selected = self.store.project()
                rid = selected["active_run"]
                self.store.verify(rid)
                playing, speed = False, selected["speed"]
                details["project_id"] = self.store.project_id
            case "step":
                if playing:
                    raise SessionError("playing", "Pause sebelum menjalankan Step.")
                self._advance(rid)
            case "reset":
                world = create_initial_world(
                    run_id=uuid4().hex, seed=json.loads(project["config"])["seed"]
                )
                self.store.new_run(frame(world, [], []), "Desa Lembah")
                rid, speed, playing = world.run_id, 1, False
            case "speed" if cmd.speed in SPEEDS:
                speed = cmd.speed
            case "play" | "pause":
                playing = cmd.command == "play"
            case "checkpoint":
                details["snapshot_id"] = self.store.checkpoint(rid)
            case "restore" | "fork_ab":
                meta, doc = self.store.snapshot(cmd.snapshot_id)
                for label in ("Restore",) if cmd.command == "restore" else ("A", "B"):
                    child = uuid4().hex
                    self.store.new_run(child_frame(doc, child), label, meta)
                    details[label] = child
                if cmd.command == "restore":
                    rid = details["Restore"]
                playing = False
            case "switch_run":
                self.store.verify(cmd.target_run_id)
                rid, playing = cmd.target_run_id, False
            case "add_food_12":
                run = self.store.run(rid)
                if run["label"] != "B":
                    raise SessionError("wrong_branch", "Intervensi hanya tersedia pada Run B.")
                if self.store.intervention_applied(rid):
                    raise SessionError("already_applied", "Tambahan pangan sudah diterapkan.")
                old = self.store.recorded_frame(rid)
                world = add_warehouse_food(load_world(old["world"]))
                self.store.append(
                    frame(world, old["latest"], old["recent"]),
                    [
                        (
                            "add_food_12",
                            None,
                            {"facility_id": "gudang", "delta": 12, "request_id": cmd.request_id},
                        )
                    ],
                )
                self.store.register_intervention(rid, cmd.command, cmd.request_id)
            case _:
                raise SessionError("invalid_command", "Perintah atau kecepatan tidak valid.")
        return rid, playing, speed, details

    def execute(self, cmd: Command) -> Receipt:
        with self._condition:
            with self.store.transaction():
                serialized = canonical(
                    {
                        k: v
                        for k, v in asdict(cmd).items()
                        if k not in ("project_id", "template", "name") or v is not None
                    }
                )
                prior = self.store.command_receipt(cmd.request_id)
                if prior is not None:
                    if prior["request"] != serialized:
                        raise SessionError("idempotency_conflict", "ID perintah sudah dipakai.")
                    return Receipt(**json.loads(prior["receipt"]))
                p = self.store.project()
                if (cmd.run_id, cmd.expected_version) != (p["active_run"], p["version"]):
                    raise SessionError(
                        "version_conflict", "Run atau versi berubah. Segarkan state."
                    )
                rid, playing, speed, details = self._apply(cmd, p)
                self.store.set_controls(rid, playing, speed)
                receipt = Receipt(cmd.request_id, rid, self.store.project()["version"], details)
                self.store.remember_command(cmd.request_id, serialized, asdict(receipt))
            if (playing, speed) != (p["playing"], p["speed"]):
                self._deadline = monotonic() + 1 / speed
            self._condition.notify_all()
            return receipt

    def run_clock(self) -> None:
        with self._condition:
            while not self._closed:
                try:
                    p = self.store.project()
                    if not p["playing"]:
                        self._condition.wait()
                    elif (remaining := self._deadline - monotonic()) > 0:
                        self._condition.wait(remaining)
                    else:
                        with self.store.transaction():
                            self._advance(p["active_run"])
                            self.store.set_controls(p["active_run"], True, p["speed"])
                        self._clock_error = ""
                        self._deadline = monotonic() + 1 / p["speed"]
                except (sqlite3.Error, RecordError):
                    self._clock_error = "Penulisan tick gagal. Periksa database atau ruang disk."
                    self._deadline = monotonic() + 1
                    self._condition.wait(1)

    def close(self) -> None:
        with self._condition:
            if not self._closed:
                self._closed = True
                self._condition.notify_all()
                self.store.db.close()
