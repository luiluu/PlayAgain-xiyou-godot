#!/usr/bin/env python3
"""以游戏帧计时复测挂机和重复事件战。每次只占一个 Godot 槽。"""

import argparse
from pathlib import Path
import subprocess

from run import ENV, ROOT


SCENE = "res://tests/virtual_player/hangup_rate_probe.tscn"
DIFFICULTIES = ("xunchang", "jianxian", "jiusi", "lianyu", "zhengdao")
MAPS = {5: (10, 15, 18), 21: (117, 24, 22), 25: (147, 13, 13), 27: (182, 18, 13), 28: (145, 21, 12)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--secs", type=int, default=120)
    parser.add_argument("--boost", type=int, default=1)
    parser.add_argument("--trained", action="store_true", help="用 T606 证道 35 层常规装队伍，不额外抬属性。")
    parser.add_argument("--seed", type=int, default=20261212)
    parser.add_argument("--cases", nargs="+", required=True,
                        help="层数:难度:std|fast|event|dungeon1～4。all25 展开为 25 层五档默认挂机。")
    args = parser.parse_args()
    output = args.out.resolve()
    output.mkdir(parents=True, exist_ok=True)
    cases = []
    for spec in args.cases:
        if spec == "all25":
            cases.extend(f"25:{diff}:std" for diff in DIFFICULTIES)
        else:
            cases.append(spec)
    for spec in cases:
        floor_text, diff, mode = spec.split(":")
        floor = int(floor_text)
        modes = {28: ("event",), 25: ("std", "fast", "dungeon1", "dungeon2", "dungeon3", "dungeon4")}
        if floor not in MAPS or diff not in DIFFICULTIES or mode not in modes.get(floor, ("std", "fast")):
            parser.error(f"场景参数无效：{spec}")
        if args.trained and (diff != "zhengdao" or args.boost != 1):
            parser.error("--trained 仅用于证道，且不与 --boost 同用")
        map_id, x, y = MAPS[floor]
        if mode.startswith("dungeon"):
            x, y = 12, 7
        name = f"t606-rate-{floor}-{diff}-{mode}"
        command = [
            "bash", str(ENV / "量数公共.sh"), "run", "--godot", str(ENV / "godot"),
            "--proj", str(ROOT / "01_Godot工程"), "--name", name, "--scene", SCENE,
            "--log", str(output / f"{name}.log"), "--out", str(output / f"{name}.json"),
            "--", f"--map={map_id}", f"--x={x}", f"--y={y}", f"--floor={floor}",
            f"--diff={diff}", f"--secs={args.secs}", f"--boost={args.boost}", f"--seed={args.seed}",
        ]
        if mode == "fast":
            command.append("--fast")
        if args.trained:
            command.append("--trained")
        if mode == "event":
            command.append("--event_repeats=6")
        if mode.startswith("dungeon"):
            command.append(f"--dungeon_tier={mode[-1]}")
        subprocess.run(command, check=True)


if __name__ == "__main__":
    main()
