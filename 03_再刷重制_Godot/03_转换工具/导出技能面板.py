#!/usr/bin/env python3
"""导出启封篇全库 1336 个主动技能面板文字（T893 P2-4 入库脚本）。

调用 Godot headless 跑 xiyou_tianqi_skill_category.tscn -- --dump=<输出路径>，
自动走一遍 XStatText.show() 并核查禁用句式、省略号、括号成对与伤害倍率齐全。
"""
import argparse
import pathlib
import subprocess
import sys


def main() -> int:
    root = pathlib.Path(__file__).resolve().parents[1]
    default_out = root / "04_验证/T893_技能类别/全技能面板导出.tsv"
    parser = argparse.ArgumentParser(description="导出启封篇全库主动技能面板文字")
    parser.add_argument("--out", default=str(default_out), help="输出 TSV 路径")
    parser.add_argument("--no-slot", action="store_true", help="不套占槽.py（仅在已外层占槽时用）")
    args = parser.parse_args()

    godot = root / "07_开发环境/godot"
    proj = root / "01_Godot工程"
    slot = root / "07_开发环境/占槽.py"
    cmd = [
        str(godot), "--headless", "--audio-driver", "Dummy",
        "--path", str(proj), "res://tests/xiyou_tianqi_skill_category.tscn",
        "--", f"--dump={args.out}",
    ]
    if not args.no_slot:
        cmd = [sys.executable, str(slot), "--label", "t893_dump", "--", "perl", "-e", "alarm 600; exec @ARGV", "--"] + cmd
    return subprocess.call(cmd)


if __name__ == "__main__":
    raise SystemExit(main())
