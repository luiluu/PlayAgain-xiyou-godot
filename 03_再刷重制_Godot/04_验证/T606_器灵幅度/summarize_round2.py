#!/usr/bin/env python3
"""核对 T606 二轮配对，按预先登记的 30 层条件选择稳档。"""

import argparse
from collections import defaultdict
import gzip
import json
from pathlib import Path
from statistics import mean, median

from summarize import load, share


ARMS = {
    ("round2", 30): ("none", "current", "stable", "light", "firm"),
    ("round2", 35): ("none", "current", "light", "firm"),
    ("quality", 35): ("epic_yihen", "immortal_yihen", "epic_yigou", "immortal_yigou"),
}
LABELS = {
    "none": "无器灵", "current": "现幅", "stable": "首轮稳档", "light": "轻压",
    "firm": "次选", "epic_yihen": "史诗异痕", "immortal_yihen": "不朽异痕",
    "epic_yigou": "史诗异构", "immortal_yigou": "不朽异构",
}


def paired(current, baseline):
    pairs = [(row, baseline[seed]) for seed, row in current.items()]
    both = [row["turns"] - ref["turns"] for row, ref in pairs if row["won"] and ref["won"]]
    return {
        "wins": sum(row["won"] for row, _ in pairs),
        "up": sum(row["won"] and not ref["won"] for row, ref in pairs),
        "down": sum(ref["won"] and not row["won"] for row, ref in pairs),
        "turn_diff": mean(both) if both else None,
        "both": len(both),
        "timeout": sum(row["timeout"] for row, _ in pairs),
        "falls": mean(row["falls"] for row, _ in pairs),
        "team": mean(share(row) for row, _ in pairs),
        "solo": 100 * median(row["max_host_share"] for row, _ in pairs),
        "ceiling": 100 * max(row["max_host_share"] for row, _ in pairs),
        "solo_zero": sum(row["max_host_share"] == 1 for row, _ in pairs),
    }


def turn_text(r):
    if r["turn_diff"] is None:
        return "无共同胜场"
    return f'{r["turn_diff"]:+.2f}（{r["both"]} 场）'


def validate(raw):
    cells = defaultdict(lambda: defaultdict(dict))
    for row in raw:
        cell = (row["suite"], row["floor"])
        if cell not in ARMS or row["arm"] not in ARMS[cell]:
            raise ValueError(f"{cell} 有未登记的方案")
        if row["aborted"] or row["equipped"]["bound"] != 5:
            raise ValueError(f"{cell}/{row['arm']}/{row['seed']} 中止或本命缺失")
        hosts = row["hosts"]
        if (len(hosts) != 4 or sum(h["own"] for h in hosts) != row["own"]
                or sum(h["qiling"] for h in hosts) != row["recorded"]
                or max(h["share"] for h in hosts) != row["max_host_share"]
                or any(h["denominator"] != h["own"] + h["qiling"] for h in hosts)):
            raise ValueError(f"{cell}/{row['arm']}/{row['seed']} 逐人记账不一致")
        arm_rows = cells[cell][row["arm"]]
        if row["seed"] in arm_rows:
            raise ValueError(f"{cell}/{row['arm']} 有重复种子")
        arm_rows[row["seed"]] = row
    for cell in (("round2", 30), ("round2", 35)):
        if cell not in cells:
            raise ValueError(f"{cell} 没有结果")
    for cell, arms in cells.items():
        if set(arms) != set(ARMS[cell]):
            raise ValueError(f"{cell} 缺预先登记的方案")
        baseline = arms[ARMS[cell][0]]
        for arm, rows in arms.items():
            if set(rows) != set(range(1, 21)):
                raise ValueError(f"{cell}/{arm} 须恰有种子 1～20")
            for seed, row in rows.items():
                ref = baseline[seed]
                if any(row[key] != ref[key] for key in ("team", "helper", "line", "template", "encounter")):
                    raise ValueError(f"{cell}/{arm}/{seed} 队伍或遭遇不配对")
                if any(row["equipped"][key] != ref["equipped"][key] for key in ("base_names", "seals")):
                    raise ValueError(f"{cell}/{arm}/{seed} 法宝底本或预期底装变了")
                if cell[0] == "quality":
                    loadout = row["equipped"]
                    grade = 3 if arm.startswith("epic_") else 5
                    stats = loadout["quality_pair"]
                    if any(loadout["slots"]) or len(stats) != 5 or any(g["grade"] != grade for g in stats):
                        raise ValueError(f"{arm}/{seed} 没有装齐该品质的空词条本命")
                    opening = loadout.get("opening_stats", [])
                    if len(opening) != 4 or [a["name"] for a in opening] != [h["name"] for h in row["hosts"]]:
                        raise ValueError(f"{arm}/{seed} 缺少四名出战者的进战面板")
                    if arm.startswith("immortal_"):
                        epic = arms[arm.replace("immortal_", "epic_", 1)][seed]["equipped"]["opening_stats"]
                        if any(high["mhp"] <= low["mhp"] for high, low in zip(opening, epic, strict=True)):
                            raise ValueError(f"{arm}/{seed} 同阶不朽未抬高出战者生命上限")
                    coefficient = {"epic_yihen": 1.0, "immortal_yihen": 1.5,
                                   "epic_yigou": 1.5, "immortal_yigou": 2.25}[arm]
                    for gear, starter in zip(stats, ref["equipped"]["quality_pair"], strict=True):
                        if starter["hp"] <= 0 or any(abs(gear[key] - starter[key] * coefficient) > coefficient
                                                      for key in ("hp", "atk", "mat")):
                            raise ValueError(f"{arm}/{seed} 本命属性与 C 案的取整量级不符")
    return cells


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw", nargs="+", type=Path)
    parser.add_argument("--archive", type=Path)
    args = parser.parse_args()
    rows = sorted(load(args.raw), key=lambda r: (r["suite"], r["floor"], r["seed"], r["arm"]))
    cells = validate(rows)
    print(f"# T606 二轮配对汇总\n\n有效 {len(rows)} 场，每格每臂固定种子 1～20。")
    for cell in sorted(cells):
        suite, floor = cell
        arms = cells[cell]
        baseline = arms[ARMS[cell][0]]
        current = arms.get("current", baseline)
        print(f"\n## {floor} 层 {'史诗／不朽对照' if suite == 'quality' else '炼狱守层' if floor == 30 else '炼狱常规装骑士影'}\n")
        print("| 方案 | 胜场 | 对首臂转胜／转负 | 超时 | 对首臂回合差 | 对现幅回合差 | 平均倒地 | 全队器灵 % | 单人中位 % | 单人最高 % | 100% 场次 |")
        print("|" + "|".join(["---"] * 11) + "|")
        for arm in ARMS[cell]:
            ref = paired(arms[arm], baseline)
            direct = paired(arms[arm], current)
            values = [LABELS[arm], ref["wins"], f'{ref["up"]}/{ref["down"]}', ref["timeout"],
                      turn_text(ref), turn_text(direct), f'{ref["falls"]:.2f}', f'{ref["team"]:.2f}',
                      f'{ref["solo"]:.2f}', f'{ref["ceiling"]:.2f}', ref["solo_zero"]]
            print("| " + " | ".join(map(str, values)) + " |")
        if suite == "quality":
            wins = {arm: sum(row["won"] for row in r.values()) for arm, r in arms.items()}
            gap_initial = wins["immortal_yihen"] - wins["epic_yihen"]
            gap_final = wins["immortal_yigou"] - wins["epic_yigou"]
            print(f"\n不朽减史诗的胜率差净放大 {(gap_final - gap_initial) * 5:+d} 个百分点。")
        if cell == ("round2", 30):
            old = paired(current, baseline)
            selected = []
            print("\n| 候选 | 器灵中位 ≤15% | 全队占比高于现幅 | 共同胜场快于现幅 | 以空词条为参照仍更快 |")
            print("|---|---|---|---|---|")
            for arm in ("light", "firm"):
                new = paired(arms[arm], baseline)
                diff = paired(arms[arm], current)["turn_diff"]
                base_diff, new_diff = old["turn_diff"], new["turn_diff"]
                checks = (new["solo"] <= 15, new["team"] > old["team"], diff is not None and diff < 0,
                          base_diff is not None and new_diff is not None and new_diff < base_diff)
                print("| " + " | ".join([LABELS[arm], *("过" if x else "未过" for x in checks)]) + " |")
                if all(checks):
                    selected.append(LABELS[arm])
            print(f"\n预设选择为{selected[0] if selected else '两案均未过线'}。")
    if args.archive:
        with args.archive.open("wb") as target, gzip.GzipFile(fileobj=target, mode="wb", mtime=0, filename="") as file:
            for row in rows:
                file.write((json.dumps(row, ensure_ascii=False, sort_keys=True) + "\n").encode())


if __name__ == "__main__":
    main()
