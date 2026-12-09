import json
import os
import subprocess
import sys
from pathlib import Path

from jsonschema import Draft202012Validator
from referencing import Registry, Resource

CONTRACTS = Path(__file__).resolve().parents[2] / "contracts/v1"


def run_cli(cwd, salt, *args):
    return subprocess.check_output(
        [sys.executable, "-m", "skenaloka_sim", *args],
        cwd=cwd,
        env={**os.environ, "PYTHONHASHSEED": str(salt)},
        text=True,
    )


def test_installed_cli_trace_matches_inspect_across_processes(tmp_path):
    args = ("--seed", "42", "--run-id", "cli", "--ticks", "3")
    raw = run_cli(tmp_path, 1, *args, "--trace")
    assert raw == run_cli(tmp_path, 971, *args, "--trace")
    events = [json.loads(line) for line in raw.splitlines()]
    assert [e["sequence"] for e in events] == list(range(1, 19))
    assert json.loads(run_cli(tmp_path, 5, *args, "--inspect", "warga-06")) == events[-1]
    schema = json.loads((CONTRACTS / "events.schema.json").read_text(encoding="utf-8"))
    world_schema = json.loads((CONTRACTS / "world_state.schema.json").read_text(encoding="utf-8"))
    registry = Registry().with_resource(
        "world_state.schema.json", Resource.from_contents(world_schema)
    )
    Draft202012Validator.check_schema(schema)
    validator = Draft202012Validator(schema, registry=registry)
    for event in events:
        validator.validate(event)
    assert not validator.is_valid({**events[0], "decision": {"candidates": []}})
