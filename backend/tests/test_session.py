from concurrent.futures import ThreadPoolExecutor

import pytest

from skenaloka_sim.application.session import Command, Session, SessionError


def test_atomic_retry_conflict_and_reset():
    session = Session(seed=42)
    initial = session.view()
    cmd = Command("first", initial.world.run_id, initial.version, "step")
    with ThreadPoolExecutor(4) as pool:
        receipts = list(pool.map(session.execute, [cmd] * 4))
    assert receipts == [receipts[0]] * 4
    assert session.view().world.tick == 1
    with pytest.raises(SessionError, match="idempotency"):
        session.execute(Command("first", cmd.run_id, 0, "play"))
    with pytest.raises(SessionError, match="version"):
        session.execute(Command("another", cmd.run_id, 0, "step"))
    session.execute(Command("new", cmd.run_id, 1, "reset"))
    reset = session.view()
    assert reset.world.tick == 0 and reset.world.run_id != cmd.run_id and not reset.playing
    assert session.execute(cmd) == receipts[0]
    assert session.view() == reset
