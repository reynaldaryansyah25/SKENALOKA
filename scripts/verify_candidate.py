"""Exercise the extracted kit without user site packages or the source checkout."""

import argparse
import json
import sqlite3
import subprocess
import sys
import tempfile
import zipfile
from contextlib import closing
from pathlib import Path


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("archive", type=Path)
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="Skenaloka QA ") as tmp:
        with zipfile.ZipFile(args.archive) as archive:
            archive.extractall(tmp)
        kit = Path(tmp) / "Skenaloka"
        db = Path(tmp) / "data pengguna/demo.sqlite3"

        def execute(*cmd):
            result = subprocess.run(
                [sys.executable, "-I", "-S", *map(str, cmd)],
                cwd=kit,
                check=False,
                capture_output=True,
                text=True,
                timeout=60,
            )
            if result.returncode:
                raise RuntimeError(result.stdout + result.stderr)
            return result.stdout

        pair = json.loads(execute("scripts/demo.py", "--db", db))
        if pair["end_tick"] != 16 or pair["absolute_delta"]["warehouse"] != 12:
            raise RuntimeError("Fixture tidak terpulihkan.")
        for attempt in (1, 2):
            print(execute("launch.py", "--db", db, "--verify").strip())
            with closing(sqlite3.connect(db)) as con:
                integrity = con.execute("PRAGMA integrity_check").fetchone()[0]
                heads = dict(con.execute("SELECT label,head_tick FROM runs"))
            if integrity != "ok" or heads != {"Desa Lembah": 4, "A": 16, "B": 16}:
                raise RuntimeError("Head atau integritas database berubah.")
            print(f"Pembukaan {attempt}: integrity_check={integrity}, heads={heads}")
        if (kit / "Lihat Budi.cmd").is_file():
            print(execute("launch.py", "--lihat-budi", "--verify").strip())
        print("OK: ZIP diekstrak dan dijalankan dua kali, Python -I -S.")


if __name__ == "__main__":
    main()
