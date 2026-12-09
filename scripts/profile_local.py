"""Median wall-clock timings from a private loopback server and temporary demo DB."""

import json
import statistics
import tempfile
from pathlib import Path
from threading import Thread
from time import perf_counter_ns
from urllib.request import urlopen
from uuid import uuid4

from skenaloka_sim import create_initial_world, step
from skenaloka_sim.api.local_server import LocalServer
from skenaloka_sim.application.session import Command

from demo import ROOT, seed_experiment


def measure(call, n):
    durations = []
    for _ in range(n):
        start = perf_counter_ns()
        call()
        durations.append((perf_counter_ns() - start) / 1e6)
    return round(statistics.median(durations), 3)


def main():
    fixture = json.loads((ROOT / "scenarios/village_food/experiment.json").read_text())
    with (
        tempfile.TemporaryDirectory() as directory,
        LocalServer(0, database=Path(directory) / "qa.db") as server,
    ):
        s = server.session
        pair = seed_experiment(s, fixture)
        worker = Thread(target=server.serve_forever, args=(0.02,), daemon=True)
        worker.start()
        try:

            def read(path):
                with urlopen(f"http://127.0.0.1:{server.server_port}/v1/{path}") as response:
                    return json.load(response)

            results = {
                key: measure(lambda p=path: read(p), 15)
                for key, path in {
                    "live_get_ms": "state",
                    "overview_http_ms": f"analytics/{pair['B']}/overview",
                    "compare_http_ms": f"analytics/{pair['A']}/compare?other={pair['B']}",
                }.items()
            }
            world = create_initial_world(run_id="profile", seed=42)

            def pure_tick():
                nonlocal world
                world = step(world).world

            results["domain_tick_ms"] = measure(pure_tick, 100)
            rid = s.view().world.run_id
            version = s.view().version

            def write_tick():
                nonlocal version
                version = s.execute(Command(uuid4().hex, rid, version, "step")).version

            results["sqlite_tick_ms"] = measure(write_tick, 100)
            print(json.dumps(results, indent=2))
        finally:
            server.shutdown()
            worker.join()


if __name__ == "__main__":
    main()
