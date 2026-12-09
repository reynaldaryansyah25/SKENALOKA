"""Run the local Python clock and the Godot desktop together on Windows."""

import argparse
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
from pathlib import Path
from threading import Thread

if sys.version_info < (3, 11):  # noqa: UP036 - standalone launcher checks the host interpreter
    raise SystemExit("Skenaloka memerlukan Python 3.11 atau lebih baru.")

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "backend"
if not SOURCE.is_dir():
    ROOT = ROOT.parent
    SOURCE = ROOT / "backend/src"
elif (SOURCE / "src").is_dir():
    SOURCE = SOURCE / "src"
sys.path.insert(0, str(SOURCE))

from skenaloka_sim.api.local_server import LocalServer  # noqa: E402
from skenaloka_sim.application.session import Command  # noqa: E402


def main():
    parser = argparse.ArgumentParser(description="Skenaloka Genesis 3D")
    parser.add_argument(
        "--db",
        type=Path,
        default=Path(os.environ.get("LOCALAPPDATA", Path.home())) / "Skenaloka/desa-lembah.sqlite3",
    )
    parser.add_argument("--godot", type=Path)
    parser.add_argument("--verify", action="store_true", help="Smoke test desktop dan backend")
    parser.add_argument(
        "--lihat-budi",
        action="store_true",
        help="Buka tur di bengkel pada simulasi contoh sementara",
    )
    args = parser.parse_args()
    local = ROOT / ".tools/godot-4.5.1/Godot_v4.5.1-stable_win64.exe"
    if args.godot and not args.godot.is_file():
        parser.error("Executable --godot tidak ditemukan.")
    godot = args.godot or ROOT / "engine/Godot.exe"
    if not godot.is_file():
        godot = local if local.is_file() else shutil.which("godot")
    if not godot:
        parser.error("Godot 4.5.1 diperlukan. Tentukan executable dengan --godot.")
    if not args.lihat_budi:
        args.db.parent.mkdir(parents=True, exist_ok=True)
    pack = ROOT / "Skenaloka.pck"
    command = [
        str(godot),
        *(["--main-pack", str(pack)] if pack.is_file() else ["--path", str(ROOT / "apps/desktop")]),
    ]
    if args.verify:
        command += [
            *(
                ["--resolution", "1280x720", "--borderless"]
                if os.environ.get("SKENALOKA_PACKED_CAPTURE")
                else ["--headless"]
            ),
            "--script",
            str((ROOT / "scripts/smoke_release.gd").resolve()),
        ]
    database = ":memory:" if args.lihat_budi else args.db
    user_args = ["--", "--lihat-budi"] if args.lihat_budi else []
    with LocalServer(0, database=database) as server:
        if args.lihat_budi:
            for tick in (1, 2):
                view = server.session.view()
                server.session.execute(
                    Command(f"budi-{tick}", view.world.run_id, view.version, "step")
                )
        thread = Thread(target=server.serve_forever, args=(0.05,), daemon=True)
        thread.start()
        try:
            print(
                f"SQLite: {database}\nAPI: http://127.0.0.1:{server.server_port}",
                flush=True,
            )
            env = {**os.environ, "SKENALOKA_PORT": str(server.server_port)}
            if args.verify:
                with tempfile.TemporaryDirectory() as temp:
                    log = Path(temp) / "godot.log"
                    status = subprocess.call(
                        [*command, "--log-file", str(log), *user_args], env=env
                    )
                    output = (
                        log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
                    )
                    if status or "OK: kandidat desktop" not in output or "ERROR:" in output:
                        print(output, file=sys.stderr)
                        return status or 1
                    if args.lihat_budi:
                        if "OK: tur Warung Sari" not in output:
                            return 1
                        print("OK: tur Warung Sari dan mode Potret pada tick 2.")
                    print("OK: kandidat desktop membuka Studio, enam warga, dan Analytics.")
                    return 0
            return subprocess.call([*command, *user_args], env=env)
        finally:
            server.shutdown()
            thread.join()


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except (sqlite3.Error, OSError, ValueError) as exc:
        raise SystemExit(
            f"Gagal membuka Skenaloka. Periksa database dan proses backend lain. {exc}"
        ) from exc
