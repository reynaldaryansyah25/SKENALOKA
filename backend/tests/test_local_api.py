import hashlib
import json
from contextlib import contextmanager
from http.client import HTTPConnection
from pathlib import Path
from threading import Thread
from time import monotonic, sleep

import pytest
from jsonschema import Draft202012Validator
from referencing import Registry, Resource

from skenaloka_sim import create_initial_world, step
from skenaloka_sim.api.local_server import LocalServer
from skenaloka_sim.api.world_state import world_state_v1

CONTRACTS = Path(__file__).resolve().parents[2] / "contracts/v1"


@contextmanager
def running_server(server):
    with server:
        worker = Thread(target=server.serve_forever, args=(0.02,), daemon=True)
        worker.start()
        try:
            yield server
        finally:
            server.shutdown()
            worker.join()


@pytest.fixture
def server():
    with running_server(LocalServer(0)) as active:
        yield active


def request(server, path="/v1/state", body=None, media="application/json"):
    with_connection = HTTPConnection("127.0.0.1", server.server_port, timeout=4)
    try:
        payload = body if isinstance(body, bytes) else json.dumps(body).encode()
        with_connection.request(
            "GET" if body is None else "POST",
            path,
            None if body is None else payload,
            {"Content-Type": media},
        )
        response = with_connection.getresponse()
        assert response.getheader("Content-Type").startswith("application/json")
        return response.status, json.loads(response.read())
    finally:
        with_connection.close()


def command(state, kind, **fields):
    return {
        "schema_version": 1,
        "run_id": state["world"]["run_id"],
        "command": kind,
        "expected_version": state["version"],
        "request_id": f"{kind}-{state['version']}",
        **fields,
    }


def validators():
    registry = Registry()
    schemas = {}
    for path in CONTRACTS.glob("*.schema.json"):
        schema = json.loads(path.read_text(encoding="utf-8"))
        Draft202012Validator.check_schema(schema)
        registry = registry.with_resource(path.name, Resource.from_contents(schema))
        schemas[path.name] = schema
    return {
        name: Draft202012Validator(schema, registry=registry) for name, schema in schemas.items()
    }


def test_round_trip_contract_and_retries(server):
    contracts = validators()
    envelope = contracts["session.schema.json"]
    status, state = request(server)
    assert server.server_address[0] == "127.0.0.1" and status == 200
    envelope.validate(state)
    cmd = command(state, "step")
    contracts["commands.schema.json"].validate(cmd)
    code, receipt = request(server, "/v1/commands", cmd)
    assert code == 200 and receipt["version"] == 1
    envelope.validate(receipt)
    assert request(server, "/v1/commands", cmd) == (200, receipt)
    code, error = request(server, "/v1/commands", {**cmd, "request_id": "stale"})
    assert code == 409 and error["error"]["code"] == "version_conflict"
    envelope.validate(error)
    status, state = request(server)
    envelope.validate(state)
    assert len(state["events"]) == len(state["latest"]) == 6
    suffix = f"?run_id={receipt['run_id']}&after=6"
    assert request(server, "/v1/state" + suffix)[1]["events"] == []
    assert request(server, "/v1/state" + suffix + "0")[0] == 409
    for index in range(16):
        view = server.session.view()
        assert (
            request(
                server,
                "/v1/commands",
                {**cmd, "expected_version": view.version, "request_id": f"step-{index + 100}"},
            )[0]
            == 200
        )
    head = request(server)[1]
    assert head["gap"] and [e["sequence"] for e in head["events"]] == list(range(7, 103))
    assert request(server, "/v1/commands", command(head, "reset"))[0] == 200
    new = request(server, "/v1/state" + suffix)[1]
    assert new["world"]["tick"] == 0 and new["world"]["run_id"] != receipt["run_id"]
    assert new["events"] == [] and new["latest"] == {}


@pytest.mark.parametrize(
    "updates",
    [
        {"command": "advance"},
        {"expected_version": True},
        {"schema_version": 2},
        {"request_id": ""},
        {"extra": 1},
        {"speed": 2},
        {"command": "speed", "speed": 3},
        {"command": "speed", "speed": True},
        {"command": "speed"},
    ],
)
def test_bad_commands_do_not_change_head(server, updates):
    _, state = request(server)
    code, error = request(server, "/v1/commands", command(state, "step", **updates))
    assert code == 400 and error["error"]["code"] == "invalid_command"
    assert request(server)[1] == state


def test_invalid_transport_and_query(server):
    assert request(server, "/v1/commands", b"bad json")[0] == 400
    assert request(server, "/v1/commands", b"xx", "text/plain")[0] == 415
    assert request(server, "/v1/commands", b"x" * 4097)[0] == 413
    assert request(server, "/v1/state?after=-1")[0] == 400
    assert request(server, "/missing")[0] == 404
    assert request(server)[1]["version"] == 0


def test_backend_clock_without_polling_and_exact_step(server):
    state = request(server)[1]
    assert request(server, "/v1/commands", command(state, "speed", speed=4))[0] == 200
    state = request(server)[1]
    assert request(server, "/v1/commands", command(state, "play"))[0] == 200
    sleep(0.65)  # No client or rendering loop is driving ticks.
    deadline = monotonic() + 2
    while monotonic() < deadline:
        state = request(server)[1]
        assert state["world"]["tick"] >= 2
        if request(server, "/v1/commands", command(state, "pause"))[0] == 200:
            break
    paused = request(server)[1]
    assert not paused["playing"]
    sleep(0.30)
    assert request(server)[1] == paused
    assert request(server, "/v1/commands", command(paused, "step"))[0] == 200
    final = request(server)[1]["world"]
    assert final["tick"] == paused["world"]["tick"] + 1
    reference = create_initial_world(run_id=final["run_id"], seed=42)
    for _ in range(final["tick"]):
        reference = step(reference).world
    assert world_state_v1(reference) == final


def test_persistence_http_contracts_and_same_tick_checkpoint(server):
    contracts = validators()
    api = contracts["persistence.schema.json"]
    session = contracts["session.schema.json"]
    commands = contracts["commands.schema.json"]

    def get(path, validator):
        status, body = request(server, "/v1/" + path)
        assert status == 200
        validator.validate(body)
        return body

    def post(name, **params):
        cmd = command(get("active", session), name, **params)
        commands.validate(cmd)
        code, body = request(server, "/v1/commands", cmd)
        assert code == 200
        session.validate(body)
        assert request(server, "/v1/commands", cmd) == (code, body)
        return body

    get("projects", api)
    post("step")
    parent = get("state", session)["world"]["run_id"]
    sid = post("checkpoint")["details"]["snapshot_id"]
    source = get(f"snapshots/{sid}", api)
    frame = {k: source[k] for k in ("world", "config", "latest", "recent")}
    canonical = json.dumps(
        frame, ensure_ascii=False, sort_keys=True, separators=(",", ":")
    ).encode()
    assert hashlib.sha256(canonical).hexdigest() == source["snapshot"]["state_hash"]
    assert get("snapshots", api)["snapshots"] == [source["snapshot"]]
    pair = post("fork_ab", snapshot_id=sid)["details"]
    assert len(get("runs", api)["runs"]) == 3
    assert get("active", session)["world"]["run_id"] == parent
    bad = command(get("state", session), "add_food_12")
    assert request(server, "/v1/commands", bad)[1]["error"]["code"] == "wrong_branch"
    post("switch_run", target_run_id=pair["B"])
    before = post("checkpoint")["details"]["snapshot_id"]
    post("add_food_12")
    head = get("state", session)
    past = get(f"runs/{pair['B']}/history?tick=1", session)
    assert past["mode"] == "replay" and head["world"] == past["world"]
    unmodified = get(f"snapshots/{before}", api)["world"]
    assert [f["food_stock"] for f in unmodified["facilities"] if f["facility_id"] == "gudang"] == [
        next(
            f["food_stock"] - 12
            for f in past["world"]["facilities"]
            if f["facility_id"] == "gudang"
        )
    ]
    audit = get(f"runs/{pair['B']}/events?after=1", api)
    assert [e["event_type"] for e in audit["events"]] == ["add_food_12"]
    assert get(f"runs/{pair['A']}/state", session)["world"]["agents"] == source["world"]["agents"]
    assert get("active", session) == head
    restored = post("restore", snapshot_id=before)
    assert restored["run_id"] not in pair.values()
    assert get("active", session)["world"] == {**unmodified, "run_id": restored["run_id"]}
    old = command(head, "checkpoint", request_id="old-version")
    assert request(server, "/v1/commands", old)[1]["error"]["code"] == "version_conflict"
    for kind, extra in [
        ("fork_ab", {}),
        ("restore", {"snapshot_id": "../bad"}),
        ("checkpoint", {"speed": 2}),
        ("switch_run", {"target_run_id": 0}),
    ]:
        invalid = command(head, kind, **extra)
        assert not commands.is_valid(invalid)
        assert request(server, "/v1/commands", invalid)[0] == 400
    assert request(server, "/v1/runs/missing/events")[0] == 404
    assert request(server, f"/v1/runs/{parent}/history?tick=999")[0] == 404


def test_failed_write_over_http_can_retry_same_key(server):
    state = request(server)[1]
    cmd = command(state, "step")
    db = server.session.store.db
    db.execute("""CREATE TRIGGER fail_receipt BEFORE INSERT ON commands
               BEGIN SELECT RAISE(ABORT,'fault'); END""")
    code, failure = request(server, "/v1/commands", cmd)
    assert code == 503 and failure["error"]["code"] == "database_unavailable"
    assert request(server)[1] == state
    db.execute("DROP TRIGGER fail_receipt")
    first = request(server, "/v1/commands", cmd)
    assert first[0] == 200 and request(server, "/v1/commands", cmd) == first
    assert request(server)[1]["world"]["tick"] == 1


def test_dashboard_contracts_and_read_only(server):
    schemas = validators()
    schema = schemas["dashboard.schema.json"]

    def get(path):
        code, data = request(server, "/v1/" + path)
        assert code == 200
        schema.validate(data)
        return data

    def post(kind, **args):
        state = request(server)[1]
        cmd = command(state, kind, **args)
        schemas["commands.schema.json"].validate(cmd)
        code, data = request(server, "/v1/commands", cmd)
        assert code == 200
        schemas["session.schema.json"].validate(data)
        return data

    projects = get("projects")
    assert get("projects/" + projects["active_project_id"])["project"] == projects["projects"][0]
    parent = projects["projects"][0]["active_run"]
    created = post("create_project", name="Kedua", template="village_food")
    assert len(get("projects")["projects"]) == 2
    assert request(server, f"/v1/analytics/{parent}/overview")[0] == 404
    post("open_project", project_id=projects["active_project_id"])
    assert created["run_id"] != parent
    snap = post("checkpoint")["details"]["snapshot_id"]
    runs = post("fork_ab", snapshot_id=snap)["details"]
    before = request(server)[1]
    report = get(f"analytics/{parent}/overview")
    assert report["metrics"]["accepted"] == 0 and len(report["history"]) == 1
    get(f"analytics/{parent}/timeline?agent=warga-01")
    get(f"analytics/{parent}/event?sequence=1")
    get(f"analytics/{runs['A']}/compare?other={runs['B']}")
    assert request(server, f"/v1/analytics/{parent}/compare?other={runs['A']}")[0] == 400
    assert request(server, f"/v1/analytics/{parent}/event?sequence=999")[0] == 404
    assert request(server)[1] == before
