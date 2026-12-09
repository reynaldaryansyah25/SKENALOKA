"""Create the reproducible food experiment in a NEW database."""

import argparse
import json
import sys
from pathlib import Path
from uuid import uuid4

ROOT = Path(__file__).resolve().parents[1]
source = ROOT / "backend/src"
sys.path.insert(0, str(source if source.is_dir() else ROOT / "backend"))

from skenaloka_sim.application.session import Command, Session  # noqa: E402


def seed_experiment(session, fixture):
    def send(kind, **fields):
        view = session.view()
        cmd = Command(uuid4().hex, view.world.run_id, view.version, kind, **fields)
        return session.execute(cmd).details

    for _ in range(fixture["checkpoint_tick"]):
        send("step")
    sid = send("checkpoint")["snapshot_id"]
    runs = send("fork_ab", snapshot_id=sid)
    for label in ("A", "B"):
        send("switch_run", target_run_id=runs[label])
        if label == "B":
            send(fixture["intervention"])
        for _ in range(fixture["horizon_ticks"]):
            send("step")
    return runs


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--db", required=True, type=Path)
    args = parser.parse_args()
    args.db.parent.mkdir(parents=True, exist_ok=True)
    try:
        args.db.touch(exist_ok=False)
    except FileExistsError:
        parser.error("Pilih nama berkas baru untuk fixture demonstrasi.")
    fixture = json.loads((ROOT / "scenarios/village_food/experiment.json").read_text())
    session = Session(database=args.db, seed=fixture["seed"])
    try:
        pair = seed_experiment(session, fixture)
        report = session.analytics("compare", pair["A"], other=pair["B"])
        print(json.dumps(report, ensure_ascii=False, indent=2))
    finally:
        session.close()


if __name__ == "__main__":
    main()
