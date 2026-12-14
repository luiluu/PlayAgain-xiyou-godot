#!/usr/bin/env python3
"""核对逐种子配对并输出 Markdown。可合并多次跑的结果或读取已归档的 JSONL。"""

import argparse
from collections import Counter, defaultdict
import gzip
import json
from pathlib import Path
from statistics import mean, median
import sys


NAMES = {
    "suiji": "随击", "suihen": "碎痕", "yishi": "溢噬", "canguang": "残光",
    "tunyan": "吞咽", "dangzai": "挡灾", "buzhu": "哺主", "manying": "满盈", "juyi": "聚异", "wuding": "无定",
    "none": "无词条", "yihen": "异痕全队", "current": "现幅异构", "stable": "稳档", "bold": "有感档",
    "no_seals": "同级常规装", "runewords": "符文对照",
    "stable_head": "稳档头部浓条", "bold_head": "有感档头部浓条", "carrier": "单随击",
    "none_repeat": "无词条重跑",
}
DIFFS = dict(zip("XABCD", ("寻常", "艰险", "九死", "炼狱", "证道")))
ENCOUNTERS = {"guard": "守层", "wild": "常敌", "shadow": "骑士影"}


def load(paths):
    rows = []
    for path in paths:
        if path.suffix == ".gz":
            with gzip.open(path, "rt", encoding="utf-8") as file:
                rows.extend(map(json.loads, file))
        else:
            rows.extend(json.loads(path.read_text(encoding="utf-8")))
    return rows


def share(row):
    return row["recorded"] / max(1, row["recorded"] + row["own"]) * 100


def prevented(row):
    return row["blocked"] / max(1, row["incoming"]) * 100


def pct(value):
    return f"{value:+.2f}"


def ordering(arm):
    return tuple(NAMES).index(arm)


def reference_arm(arm):
    if arm in ("manying", "juyi"):
        return "carrier"
    if arm == "runewords":
        return "no_seals"
    return "none"


def describe(cell, arm, current, base):
    seeds = sorted(current)
    if not set(seeds) <= base.keys():
        raise ValueError(f"{cell}/{arm} 缺对照种子")
    pairs = [(current[s], base[s]) for s in seeds]
    cross = [r for pair in pairs for r in pair if r["aborted"]]
    if cross:
        raise ValueError(f"{cell}/{arm} 有 {len(cross)} 条中止记录")
    won_both = [(row, ref) for row, ref in pairs if row["won"] and ref["won"]]
    won_change = sum(int(row["won"]) - int(ref["won"]) for row, ref in pairs)
    gains = sum(row["won"] and not ref["won"] for row, ref in pairs)
    losses = sum(ref["won"] and not row["won"] for row, ref in pairs)
    turns = [row["turns"] - ref["turns"] for row, ref in won_both]
    turn_md = pct(mean(turns)) + f" ({len(turns)})" if turns else "没量（无共同胜场）"
    hp_md = pct(mean((row["enemy_left"] - ref["enemy_left"]) * 100 for row, ref in pairs))
    draws = Counter()
    for row in current.values():
        draws.update(row["drawn"])
    triggers = sum(bool(any(row["hits"].values()) or row["swallowed"] or row["blocks"] or row["tp_times"])
                   for row in current.values())
    return [
        "/".join((str(cell[2]), DIFFS[cell[1]], ENCOUNTERS[cell[3]])), NAMES[arm], NAMES[reference_arm(arm)], len(pairs),
        f'{sum(row["won"] for row in base.values() if row["seed"] in current)}→{sum(row["won"] for row in current.values())}',
        f"{pct(100 * won_change / len(pairs))} ({gains}↑{losses}↓)",
        sum(row["timeout"] for row in current.values()),
        turn_md, hp_md, pct(mean(row["falls"] - ref["falls"] for row, ref in pairs)),
        pct(mean(share(row) - share(ref) for row, ref in pairs)),
        pct(mean(prevented(row) - prevented(ref) for row, ref in pairs)),
        pct(mean(row["tp"] - ref["tp"] for row, ref in pairs)),
        pct(mean(row["swallowed"] - ref["swallowed"] for row, ref in pairs)), triggers,
        f'{100 * max(row["max_host_share"] for row in current.values()):.2f}',
    ], {NAMES[k]: v for k, v in draws.items()}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("raw", nargs="+", type=Path)
    parser.add_argument("--archive", type=Path)
    parser.add_argument("--min-seeds", type=int, default=20)
    args = parser.parse_args()
    rows = sorted(load(args.raw), key=lambda r: (r["suite"], r["floor"], r["template"], r["encounter"], r["arm"], r["seed"]))
    invalid_rune = [row for row in rows if row["arm"] == "runewords" and row["equipped"]["runewords"] != 4]
    if invalid_rune:
        print(f"去掉 {len(invalid_rune)} 场未装齐符文的早轮无效对照", file=sys.stderr)
        rows = [row for row in rows if row["arm"] != "runewords" or row["equipped"]["runewords"] == 4]
    by_cell = defaultdict(lambda: defaultdict(dict))
    for row in rows:
        cell = (row["suite"], row["template"], row["floor"], row["encounter"], row["stock_ai"])
        if row["seed"] in by_cell[cell][row["arm"]]:
            raise ValueError(f"重复场次 {cell}/{row['arm']}/{row['seed']}")
        if row["equipped"]["bound"] != 5:
            raise ValueError(f"本命装配不足 {cell}/{row['seed']}")
        by_cell[cell][row["arm"]][row["seed"]] = row
    print(f"# T606 逐种子配对汇总\n\n逐种子共 {len(rows)} 场，{len(by_cell)} 个场景。")
    incomplete = False
    for cell, arms in by_cell.items():
        suffix = "完整智能选招" if cell[-1] else "固定选招策略"
        print(f"\n#### {cell[0]} · {cell[2]} 层 {DIFFS[cell[1]]}{ENCOUNTERS[cell[3]]} · {suffix}\n")
        labels = ["场景", "方案", "参照", "配对数", "胜场", "胜率差 pp（逆转）", "超时", "共同胜场回合差（场数）",
                  "敌余血差 pp", "倒地差", "器灵伤占比差 pp", "挡灾拦截占比差 pp", "补 TP 差", "吞减益差",
                  "有触发场数", "单人器灵占比最高 %"]
        print("| " + " | ".join(labels) + " |")
        print("|" + "---|" * len(labels))
        for arm in sorted(arms, key=ordering):
            current = arms[arm]
            if len(current) < args.min_seeds:
                print(f"{cell}/{arm} 只有 {len(current)} 个种子", file=sys.stderr)
                incomplete = True
            ref = reference_arm(arm)
            if ref not in arms:
                raise ValueError(f"{cell}/{arm} 缺少 {ref}")
            summary, draws = describe(cell, arm, current, arms[ref])
            if arm == "none_repeat":
                differences = [(seed, k) for seed, row in current.items() for k in row
                               if k != "arm" and row[k] != arms["none"][seed][k]]
                if differences:
                    raise ValueError(f"同种子空白对照不一致 {cell}: {differences}")
            print("| " + " | ".join(map(str, summary)) + " |")
            if draws:
                print(f"无定抽取 {cell}/{arm} {draws}", file=sys.stderr)
    if incomplete:
        raise SystemExit(2)
    if args.archive:
        with args.archive.open("wb") as target, gzip.GzipFile(fileobj=target, mode="wb", mtime=0, filename="") as file:
            for row in rows:
                file.write((json.dumps(row, ensure_ascii=False, sort_keys=True) + "\n").encode())


if __name__ == "__main__":
    main()
