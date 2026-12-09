"""Opt-in desktop E2E. Each run owns a loopback server on an ephemeral port."""

import json
import os
import subprocess
from pathlib import Path
from threading import Event, Thread
from time import sleep
from uuid import uuid4

import pytest

from skenaloka_sim import create_initial_world, step
from skenaloka_sim.api.local_server import Handler, LocalServer, state_response
from skenaloka_sim.application.session import Command

GODOT = os.environ.get("SKENALOKA_GODOT")
DESKTOP = Path(__file__).resolve().parents[2] / "apps/desktop"
pytestmark = pytest.mark.skipif(not GODOT, reason="Set SKENALOKA_GODOT to run desktop E2E")


def run_client(server, fps, *args, script="smoke_live", resolution="1280x720"):
    env = {**os.environ, "SKENALOKA_PORT": str(server.server_port)}
    capture = (
        bool(os.environ.get("SKENALOKA_CAPTURE"))
        and fps == 60
        and not args
        and script == "smoke_live"
    )
    if script == "smoke_history":
        capture = bool(os.environ.get("SKENALOKA_HISTORY_CAPTURE"))
    if script == "smoke_dashboard":
        capture = bool(os.environ.get("SKENALOKA_DASH_CAPTURE"))
    if script == "smoke_warung":
        capture = bool(
            os.environ.get("SKENALOKA_VISUAL_DIR") or os.environ.get("SKENALOKA_VISUAL_FRAMES")
        )
    if script == "smoke_residents":
        capture = bool(env.get("SKENALOKA_CAST_DIR") or env.get("SKENALOKA_CAST_FRAMES"))
    worker = Thread(target=server.serve_forever, args=(0.02,), daemon=True)
    worker.start()
    try:
        process = subprocess.run(
            [
                GODOT,
                *([] if capture else ["--headless"]),
                "--path",
                str(DESKTOP),
                *(["--fullscreen"] if capture and resolution == "1920x1080" else ["--borderless"]),
                "--resolution",
                resolution,
                *(["--disable-vsync"] if "--profile" in args else []),
                *(
                    ["--fixed-fps", "24"]
                    if (script == "smoke_warung" and env.get("SKENALOKA_VISUAL_FRAMES"))
                    or (script == "smoke_residents" and env.get("SKENALOKA_CAST_FRAMES"))
                    else []
                ),
                "--max-fps",
                str(fps),
                "--script",
                f"res://tests/{script}.gd",
                "--",
                *args,
            ],
            env=env,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            timeout=240 if script in {"smoke_warung", "smoke_residents"} else 75,
        )
    finally:
        server.shutdown()
        worker.join()
    log = process.stdout.decode("utf-8", errors="replace")
    assert process.returncode == 0 and "OK: Godot HTTP end-to-end" in log and "ERROR:" not in log, (
        log
    )
    print(log)


@pytest.mark.parametrize("fps", [30, 60])
def test_desktop_inputs_movement_and_state_at_tick_18(fps):
    class LatePause(Handler):
        delayed = False
        rejected = False

        def do_POST(self):
            # Hold the first command received while Play is running across a 4x clock tick.
            if not type(self).delayed and self.server.session.view().playing:
                type(self).delayed = True
                sleep(0.35)
            super().do_POST()

        def error(self, status, code, message):
            if code == "version_conflict":
                type(self).rejected = True
            super().error(status, code, message)

    with LocalServer(0, seed=42) as server:
        if fps == 30:
            server.RequestHandlerClass = LatePause
        run_client(server, fps)
        if fps == 30:
            assert LatePause.delayed and LatePause.rejected
        view = server.session.view()
        expected = create_initial_world(run_id=view.world.run_id, seed=42)
        for _ in range(18):
            expected = step(expected).world
        assert view.world == expected


def test_desktop_recovers_from_bad_responses_and_uncertain_commit():
    class FaultHandler(Handler):
        reads = 0
        receipts = []
        late = Event()

        def do_GET(self):
            type(self).reads += 1
            match type(self).reads:
                case 2:
                    self.send_response(200)
                    self.end_headers()
                    self.wfile.write(b"{not JSON")
                case 3:
                    bad = state_response(self.server.session.view())
                    bad["world"]["agents"][0]["position"]["x"] += 20
                    self.reply(200, bad)
                case 4:
                    self.error(503, "unavailable", "Uji gangguan")
                case 5:
                    self.close_connection = True
                case _:
                    super().do_GET()

        def reply(self, status, body):
            if self.command == "POST" and status == 200:
                self.receipts.append(json.dumps(body, sort_keys=True))
                if len(self.receipts) == 1:
                    sleep(3.4)  # The command is committed; only its HTTP acknowledgement is late.
                    super().reply(status, body)
                    self.late.set()
                    return
            super().reply(status, body)

    with LocalServer(0) as server:
        server.RequestHandlerClass = FaultHandler
        run_client(server, 60, "--faults")
        assert FaultHandler.late.wait(4)
        assert len(FaultHandler.receipts) == 2
        assert FaultHandler.receipts[0] == FaultHandler.receipts[1]
        assert server.session.view().world.tick == 1


def test_desktop_checkpoint_restore_and_replay(tmp_path):
    database = tmp_path / "godot.sqlite3"
    with LocalServer(0, database=database) as server:
        run_client(server, 60, script="smoke_history")
    with LocalServer(0, database=database) as reopened:
        session = reopened.session
        runs = {r["label"]: r for r in session.catalog()["runs"]}
        assert session.view().world.run_id == runs["B"]["run_id"]
        for label, stock in [("A", 4), ("B", 16)]:
            world = session.history(runs[label]["run_id"]).world
            assert world.tick == 16 and world.facility_at("gudang").food_stock == stock
        assert runs["Desa Lembah"]["head_tick"] == 5
        assert runs["Restore"]["head_tick"] == 4


@pytest.mark.parametrize("resolution", ["1280x720", "1920x1080"])
def test_studio_analytics_navigation(tmp_path, resolution):
    class StudioFault(Handler):
        fail = True

        def do_GET(self):
            if self.path == "/v1/projects" and type(self).fail:
                type(self).fail = False
                self.error(503, "unavailable", "Uji gangguan backend.")
            else:
                super().do_GET()

    with LocalServer(0, database=tmp_path / "library.db") as server:
        session = server.session

        def send(kind, **args):
            v = session.view()
            return session.execute(
                Command(uuid4().hex, v.world.run_id, v.version, kind, **args)
            ).details

        for _ in range(4):
            send("step")
        snap = send("checkpoint")["snapshot_id"]
        runs = send("fork_ab", snapshot_id=snap)
        for branch in ("A", "B"):
            send("switch_run", target_run_id=runs[branch])
            if branch == "B":
                send("add_food_12")
            for _ in range(12):
                send("step")
        server.RequestHandlerClass = StudioFault
        profile = (
            resolution == "1280x720"
            and os.environ.get("SKENALOKA_DASH_CAPTURE")
            and not os.environ.get("SKENALOKA_DEMO_FRAMES")
        )
        run_client(
            server,
            0 if profile else 60,
            "--fault",
            f"--size={resolution}",
            *(["--profile"] if profile else []),
            script="smoke_dashboard",
            resolution=resolution,
        )
        assert session.view().world.tick >= 16 if profile else session.view().world.tick == 16
        assert session.view().world.run_id == runs["B"]


def test_warung_camera_tool_contact_and_picking():
    with LocalServer(0, seed=42) as server:
        run_client(server, 0, "--profile", script="smoke_warung")
        assert server.session.view().world.tick == 2


def test_resident_rigs_tod_lighting_and_selection(tmp_path):
    with LocalServer(0, seed=42, database=tmp_path / "desa.sqlite3") as server:
        for _ in range(156):
            head = server.session.view()
            server.session.execute(Command(uuid4().hex, head.world.run_id, head.version, "step"))
        before = server.session.view()
        run_client(server, 0, "--profile", script="smoke_residents")
        after = server.session.view()
        assert after.world == before.world and after.version == before.version
