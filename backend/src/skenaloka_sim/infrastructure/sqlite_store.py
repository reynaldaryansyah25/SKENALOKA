"""Local append-only frames and audit log. One writer owns each desktop project."""

import hashlib
import json
import sqlite3
from contextlib import contextmanager
from datetime import UTC, datetime
from pathlib import Path
from uuid import uuid4

from skenaloka_sim.application.branching import CONFIG, frame
from skenaloka_sim.infrastructure.migrations import migrate

ZERO = "0" * 64


class RecordError(ValueError):
    pass


class MissingRecord(LookupError):
    pass


def canonical(value: object) -> str:
    return json.dumps(
        value, sort_keys=True, ensure_ascii=False, allow_nan=False, separators=(",", ":")
    )


def digest(value: object) -> str:
    return hashlib.sha256(canonical(value).encode()).hexdigest()


def recorded_json(raw):
    try:
        value = json.loads(raw)
    except (TypeError, ValueError) as exc:
        raise RecordError("JSON rekaman rusak.") from exc
    if not isinstance(value, dict):
        raise RecordError("Format rekaman rusak.")
    return value


class SQLiteStore:
    def __init__(self, database: str | Path):
        self.db = sqlite3.connect(
            database, isolation_level=None, check_same_thread=False, timeout=1
        )
        self.db.row_factory = sqlite3.Row
        try:
            self.db.execute("PRAGMA foreign_keys=ON")
            self.db.execute("PRAGMA locking_mode=EXCLUSIVE")
            with self.transaction():
                migrate(self.db)

        except BaseException:
            self.db.close()
            raise

    @contextmanager
    def transaction(self):
        self.db.execute("BEGIN IMMEDIATE")
        try:
            yield
            self.db.commit()
        except BaseException:
            self.db.rollback()
            raise

    def one(self, sql, *args) -> dict:
        row = self.db.execute(sql, args).fetchone()
        if row is None:
            raise MissingRecord("Rekaman tidak ditemukan.")
        return dict(row)

    @property
    def project_id(self):
        return self.one("SELECT project_id FROM studio WHERE slot=1")["project_id"]

    def select_project(self, pid):
        self.db.execute("INSERT OR REPLACE INTO studio VALUES (1,?)", (pid,))

    def create_project(self, world, name):
        self.select_project(uuid4().hex)
        self.new_run(frame(world, [], []), "Desa Lembah")
        self.db.execute(
            """INSERT INTO projects VALUES (?,?,?,?,0,1,0,
            strftime('%Y-%m-%dT%H:%M:%fZ','now'))""",
            (self.project_id, name, canonical({**CONFIG, "seed": world.seed}), world.run_id),
        )

    def projects(self):
        rows = self.db.execute("""SELECT p.*,r.head_tick AS tick,
            json_extract(f.document,'$.world.scenario_id') AS scenario_id,
            json_array_length(f.document,'$.world.agents') AS agent_count
            FROM projects p JOIN runs r ON r.run_id=p.active_run
            JOIN frames f ON f.run_id=r.run_id AND f.frame_no=r.head_frame
            ORDER BY p.last_saved DESC,p.project_id""")
        return {
            "active_project_id": self.project_id,
            "projects": [{**dict(r), "config": json.loads(r["config"])} for r in rows],
            "templates": [{"id": "village_food", "name": "Desa Lembah"}],
        }

    def start_project(self, initial_world):
        if not self.db.execute("SELECT 1 FROM projects").fetchone():
            self.create_project(initial_world(), "Desa Lembah")
        project = self.project()
        self.verify(project["active_run"])
        if project["playing"]:
            self.set_controls(project["active_run"], False, project["speed"])

    def set_controls(self, rid, playing, speed):
        self.db.execute(
            """UPDATE projects SET active_run=?,playing=?,speed=?,version=version+1
               WHERE project_id=?""",
            (rid, playing, speed, self.project_id),
        )

    def command_receipt(self, key):
        return self.db.execute("SELECT * FROM commands WHERE request_id=?", (key,)).fetchone()

    def remember_command(self, key, request, receipt):
        self.db.execute("INSERT INTO commands VALUES (?,?,?)", (key, request, canonical(receipt)))

    def intervention_applied(self, rid):
        return self.db.execute("SELECT 1 FROM interventions WHERE run_id=?", (rid,)).fetchone()

    def register_intervention(self, rid, kind, key):
        self.db.execute("INSERT INTO interventions VALUES (?,?,?)", (rid, kind, key))

    def recorded_frame(self, rid, tick=None):
        if tick is None:
            number = self.run(rid)["head_frame"]
        else:
            number = self.one(
                """SELECT frame_no FROM frames WHERE run_id=? AND tick=?
                ORDER BY frame_no DESC LIMIT 1""",
                rid,
                tick,
            )["frame_no"]
        return self.read_frame(rid, number)

    def audit_tail(self, rid, tick):
        rows = self.db.execute(
            """SELECT run_id,sequence,tick,event_type,agent_id FROM events
            WHERE run_id=? AND tick<=? ORDER BY sequence DESC LIMIT 30""",
            (rid, tick),
        )
        return [dict(row) for row in rows][::-1]

    def project(self):
        return self.one("SELECT * FROM projects WHERE project_id=?", self.project_id)

    def run(self, rid):
        return self.one("SELECT * FROM runs WHERE run_id=? AND project_id=?", rid, self.project_id)

    def catalog(self):
        runs = [
            dict(r)
            for r in self.db.execute(
                """SELECT r.*, EXISTS(SELECT 1 FROM interventions i WHERE i.run_id=r.run_id)
               AS intervened FROM runs r WHERE r.project_id=? ORDER BY r.rowid""",
                (self.project_id,),
            )
        ]
        snaps = [
            dict(s)
            for s in self.db.execute(
                """SELECT s.* FROM snapshots s JOIN runs r USING(run_id)
               WHERE r.project_id=? ORDER BY s.rowid""",
                (self.project_id,),
            )
        ]
        return {"runs": runs, "snapshots": snaps}

    def new_run(self, doc, label, snapshot=None):
        w = doc["world"]
        origin = snapshot or {}
        self.db.execute(
            """INSERT INTO runs(run_id,project_id,parent_run_id,snapshot_id,
            fork_tick,label,head_hash) VALUES (?,?,?,?,?,?,?)""",
            (
                w["run_id"],
                self.project_id,
                origin.get("run_id"),
                origin.get("snapshot_id"),
                w["tick"],
                label,
                ZERO,
            ),
        )
        self.append(
            doc,
            [
                (
                    "fork" if snapshot else "created",
                    None,
                    {
                        "label": label,
                        "source_snapshot": origin.get("snapshot_id"),
                        "source_hash": origin.get("state_hash"),
                    },
                )
            ],
        )

    def append(self, doc, records):
        w = doc["world"]
        rid, tick = w["run_id"], w["tick"]
        run = self.run(rid)
        number = run["head_frame"] + 1
        sequence, previous = run["head_sequence"], run["head_hash"]
        checksum = digest(doc)
        self.db.execute(
            "INSERT INTO frames VALUES (?,?,?,?,?)", (rid, number, tick, canonical(doc), checksum)
        )
        for kind, actor, payload in records:
            sequence += 1
            event = {
                "run_id": rid,
                "sequence": sequence,
                "event_id": f"{rid}/audit/{sequence}",
                "tick": tick,
                "frame_no": number,
                "agent_id": actor,
                "event_type": kind,
                "payload": payload,
                "previous_hash": previous,
                "state_hash": checksum,
            }
            previous = digest(event)
            self.db.execute(
                """INSERT INTO events VALUES (:run_id,:sequence,:event_id,:tick,
                :frame_no,:agent_id,:event_type,:payload,:previous_hash,:state_hash,:event_hash)""",
                {**event, "payload": canonical(payload), "event_hash": previous},
            )
        self.db.execute(
            """UPDATE runs SET head_frame=?,head_tick=?,head_sequence=?,head_hash=?
            WHERE run_id=?""",
            (number, tick, sequence, previous, rid),
        )

    def read_frame(self, rid, number):
        row = self.one("SELECT * FROM frames WHERE run_id=? AND frame_no=?", rid, number)
        return self.decode_frame(row)

    @staticmethod
    def decode_frame(row):
        doc = recorded_json(row["document"])
        if (
            digest(doc) != row["state_hash"]
            or doc["config"] != CONFIG
            or doc["world"]["run_id"] != row["run_id"]
            or doc["world"]["tick"] != row["tick"]
        ):
            raise RecordError("Hash state, versi aturan, atau identitas frame tidak cocok.")
        return doc

    def verify_origin(self, run, event):
        payload = event["payload"]
        if run["project_id"] != self.project_id or payload.get("label") != run["label"]:
            raise RecordError("Identitas run tidak cocok dengan asal rekaman.")
        if not run["snapshot_id"]:
            if (
                event["event_type"] != "created"
                or run["parent_run_id"] is not None
                or run["fork_tick"] != 0
                or payload.get("source_snapshot") is not None
            ):
                raise RecordError("Asal run utama rusak.")
            return
        meta = self.snapshot_metadata(run["snapshot_id"])
        if (
            event["event_type"] != "fork"
            or meta["run_id"] != run["parent_run_id"]
            or meta["tick"] != run["fork_tick"]
            or meta["state_hash"] != payload.get("source_hash")
            or meta["snapshot_id"] != payload.get("source_snapshot")
        ):
            raise RecordError("Hubungan antara cabang dan checkpoint rusak.")

    def verify(self, rid):
        """Cross-check every frame and event, including tail truncation against the run head."""
        run = self.run(rid)
        previous, sequence, count, head_tick = ZERO, 0, 0, -1
        events = iter(
            self.db.execute("SELECT * FROM events WHERE run_id=? ORDER BY sequence", (rid,))
        )
        event = next(events, None)
        for row in self.db.execute("SELECT * FROM frames WHERE run_id=? ORDER BY frame_no", (rid,)):
            number, tick = row["frame_no"], row["tick"]
            if number != count or event is None or event["frame_no"] != number:
                raise RecordError("Frame atau event hilang.")
            self.decode_frame(row)
            if (count == 0 and tick != run["fork_tick"]) or (
                count and tick not in (head_tick, head_tick + 1)
            ):
                raise RecordError("Urutan tick rusak.")
            count += 1
            head_tick = tick
            while event is not None and event["frame_no"] == number:
                body = dict(event)
                checksum = body.pop("event_hash")
                body["payload"] = recorded_json(body["payload"])
                sequence += 1
                if sequence == 1:
                    self.verify_origin(run, body)
                if (
                    body["sequence"] != sequence
                    or body["tick"] != tick
                    or body["previous_hash"] != previous
                    or body["state_hash"] != row["state_hash"]
                    or digest(body) != checksum
                ):
                    raise RecordError("Rantai hash atau urutan event rusak.")
                previous = checksum
                event = next(events, None)
        if event is not None or (count - 1, head_tick, sequence, previous) != (
            run["head_frame"],
            run["head_tick"],
            run["head_sequence"],
            run["head_hash"],
        ):
            raise RecordError("Head run tidak cocok dengan log.")

    def snapshot_metadata(self, sid):
        data = self.one(
            """SELECT s.* FROM snapshots s JOIN runs r USING(run_id)
               WHERE s.snapshot_id=? AND r.project_id=?""",
            sid,
            self.project_id,
        )
        seal = data.pop("metadata_hash")
        if digest(data) != seal:
            raise RecordError("Metadata snapshot rusak.")
        return {**data, "metadata_hash": seal}

    def snapshot(self, sid):
        data = self.snapshot_metadata(sid)
        self.verify(data["run_id"])
        doc = self.read_frame(data["run_id"], data["frame_no"])
        if digest(doc) != data["state_hash"] or doc["world"]["tick"] != data["tick"]:
            raise RecordError("Referensi snapshot rusak.")
        return data, doc

    def checkpoint(self, rid):
        run = self.run(rid)
        number = run["head_frame"]
        self.verify(rid)
        row = self.one("SELECT state_hash FROM frames WHERE run_id=? AND frame_no=?", rid, number)
        data = {
            "snapshot_id": uuid4().hex,
            "run_id": rid,
            "frame_no": number,
            "tick": run["head_tick"],
            "schema_version": 1,
            "scenario_version": CONFIG["scenario_version"],
            "state_hash": row["state_hash"],
            "created_at": datetime.now(UTC).isoformat(),
        }
        self.db.execute(
            """INSERT INTO snapshots VALUES (:snapshot_id,:run_id,:frame_no,:tick,
            :schema_version,:scenario_version,:state_hash,:created_at,:metadata_hash)""",
            {**data, "metadata_hash": digest(data)},
        )
        return data["snapshot_id"]

    def event_index(self, rid, tick, agent=None):
        sql = """SELECT run_id,event_id,sequence,tick,agent_id,event_type,
            json_extract(payload,'$.observation.actor.hunger') AS hunger_before,
            json_extract(payload,'$.agent_after.hunger') AS hunger_after,
            json_extract(payload,'$.observation.actor.energy') AS energy_before,
            json_extract(payload,'$.agent_after.energy') AS energy_after
            FROM events WHERE run_id=? AND tick<=?"""
        args = [rid, tick]
        if agent is not None:
            sql += " AND agent_id=?"
            args.append(agent)
        return [dict(r) for r in self.db.execute(sql + " ORDER BY sequence", args)]

    def event_detail(self, rid, sequence):
        row = self.one("SELECT * FROM events WHERE run_id=? AND sequence=?", rid, sequence)
        return {**row, "payload": recorded_json(row["payload"])}

    def stock_history(self, rid, end):
        rows = self.db.execute(
            """SELECT f.tick, json_extract(j.value,'$.food_stock') AS warehouse
            FROM frames f JOIN (SELECT tick,MAX(frame_no) AS frame_no FROM frames
            WHERE run_id=? AND tick<=? GROUP BY tick) h USING(frame_no,tick)
            JOIN json_each(f.document,'$.world.facilities') j
            WHERE f.run_id=? AND json_extract(j.value,'$.facility_id')='gudang' ORDER BY tick""",
            (rid, end, rid),
        )
        return [dict(r) for r in rows]

    def audit(self, rid, after):
        self.verify(rid)
        rows = self.db.execute(
            """SELECT * FROM events WHERE run_id=? AND sequence>?
            ORDER BY sequence LIMIT 128""",
            (rid, after),
        )
        return {
            "events": [{**dict(row), "payload": json.loads(row["payload"])} for row in rows],
            "head_sequence": self.run(rid)["head_sequence"],
        }
