import argparse
import json
from collections import Counter

from skenaloka_sim import create_initial_world, step
from skenaloka_sim.api.inspection import inspection_record


def main() -> None:
    parser = argparse.ArgumentParser(description="Jalankan enam warga Desa Lembah di Python.")
    parser.add_argument("--ticks", type=int, default=20, help="Jumlah tick sejak state awal")
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--run-id", default="desa-demo")
    output = parser.add_mutually_exclusive_group()
    output.add_argument(
        "--inspect", metavar="AGENT_ID", help="Cetak rekaman JSON pada tick terakhir"
    )
    output.add_argument(
        "--trace", action="store_true", help="Cetak setiap keputusan sebagai JSON Lines"
    )
    args = parser.parse_args()
    if args.ticks < 1:
        parser.error("--ticks minimal 1")
    try:
        world = create_initial_world(run_id=args.run_id, seed=args.seed)
    except ValueError as error:
        parser.error(str(error))
    counts: dict[str, Counter[str]] = {a.agent_id: Counter() for a in world.agents}
    if args.inspect is not None and args.inspect not in counts:
        parser.error("ID warga tersedia: " + ", ".join(counts))
    for _ in range(args.ticks):
        tick = step(world)
        world = tick.world
        for event in tick.events:
            if args.trace:
                print(
                    json.dumps(inspection_record(event), ensure_ascii=False, separators=(",", ":"))
                )
            outcome = event.result.proposal.kind if event.result.accepted else "rejected"
            counts[event.agent_id][outcome] += 1
    if args.trace:
        return
    if args.inspect:
        event = next(e for e in tick.events if e.agent_id == args.inspect)
        print(json.dumps(inspection_record(event), ensure_ascii=False, indent=2))
        return
    print(
        f"{world.village_name} | run={world.run_id} seed={world.seed} tick={world.tick} "
        f"menit={world.elapsed_minutes} keputusan={world.event_sequence}"
    )
    actions = ("move", "eat", "collect_food", "work", "buy_food", "wait", "rejected")
    print("Warga\tNama\t" + "\t".join(actions))
    for actor in world.agents:
        cells = (str(counts[actor.agent_id][action]) for action in actions)
        print(f"{actor.agent_id}\t{actor.name}\t" + "\t".join(cells))


if __name__ == "__main__":
    main()
