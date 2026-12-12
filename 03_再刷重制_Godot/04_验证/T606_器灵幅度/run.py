#!/usr/bin/env python3
"""运行 T606 逐种子对照。Godot 实际启动由共用量数入口限流并隔离用户目录。"""

import argparse
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import subprocess


ROOT = Path(__file__).resolve().parents[2]
ENV = ROOT / "07_开发环境"
SCENE = "res://tests/virtual_player/t606_jinran.tscn"
SUITES = ("singles", "packs", "lines", "runes")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--jobs", type=int, choices=(1, 2), default=2)
    parser.add_argument("--suite", nargs="+",
                        choices=(*SUITES, "pilot", "audit", "round2", "quality", "tables", "release"),
                        default=SUITES)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--seeds", type=int, default=20)
    parser.add_argument("--seed-from", type=int, default=1)
    parser.add_argument("--templates", default="X,A,B,C,D")
    parser.add_argument("--floors", default="20,30,35")
    parser.add_argument("--max-turns", type=int, default=35)
    parser.add_argument("--stock", type=Path, help="指定旧版运行表作为现幅参照")
    args = parser.parse_args()
    if args.seeds < 1 or args.seed_from < 1:
        parser.error("种子起点和场次都须为正整数")
    output = args.out.resolve()
    output.mkdir(parents=True, exist_ok=True)
    seed_arg = ",".join(map(str, range(args.seed_from, args.seed_from + args.seeds)))

    def run(job):
        suite, shard = job
        name = f"t606-{suite}-{shard}"
        cmd = [
            "bash", str(ENV / "量数公共.sh"), "run",
            "--godot", str(ENV / "godot"), "--proj", str(ROOT / "01_Godot工程"),
            "--name", name, "--scene", SCENE, "--log", str(output / f"{name}.log"),
            "--out", str(output / f"{name}.json"),
            "--", f"--suite={suite}", f"--shard={shard}", f"--shards={args.jobs}",
            f"--seeds={seed_arg}", f"--templates={args.templates}",
            f"--floors={args.floors}", f"--max-turns={args.max_turns}",
        ]
        if args.stock:
            cmd.append(f"--stock={args.stock.resolve()}")
        subprocess.run(cmd, check=True)

    with ThreadPoolExecutor(max_workers=args.jobs) as executor:
        for suite in args.suite:
            list(executor.map(run, ((suite, shard) for shard in range(args.jobs))))


if __name__ == "__main__":
    main()
