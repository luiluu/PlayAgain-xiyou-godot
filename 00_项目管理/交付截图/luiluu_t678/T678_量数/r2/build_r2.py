#!/usr/bin/env python3
"""T678 R2：改前（r1/d271_pre_cap）、改后 R1（r1/d271_post_cap，修扬名影子 bug 前）、改后 R2（r2/d271_post_cap，hubris.SHADOW_KEEP 修后）三组逐种子对照（Markdown）。
统计量：胜率＋回合中位数（只算胜场回合，另给全场回合中位）；剔除事件中止场（aborted，三态判：胜／负／超时之外另记）。"""
import json, statistics, sys
from pathlib import Path
D = Path(__file__).resolve().parent
MODES = [("pre_cap", "改前（T526 夹阶）"), ("post_cap_r1", "改后 R1（修影子前）"), ("post_cap", "改后 R2（修影子后）")]
R1 = D.parent / "r1"
LABEL = {"A": "A 艰险", "B": "B 九死", "C": "C 炼狱", "D": "D 证道"}

def load(mode, tpl):
    p = (R1 / f"d271_{mode}_{tpl}.json") if mode == "pre_cap" else (R1 / f"d271_post_cap_{tpl}.json") if mode == "post_cap_r1" else (D / f"d271_{mode}_{tpl}.json")
    if not p.exists():
        return None
    return json.loads(p.read_text())["templates"][tpl]

def cases_of(fl):
    if "cases" in fl:
        return fl["cases"]
    out = []
    for ln, v in fl["by_line"].items():
        out += v["cases"]
    return out

def tag(c):
    if c.get("aborted"):
        return "中止"
    if c.get("won"):
        return f"胜{c['turns']}"
    if c.get("timeout"):
        return f"超时{c['turns']}"
    return f"负{c['turns']}"

def summ(cs):
    v = [c for c in cs if not c.get("aborted")]
    w = [c for c in v if c.get("won")]
    med_w = statistics.median([c["turns"] for c in w]) if w else None
    med_all = statistics.median([c["turns"] for c in v]) if v else None
    return len(w), len(v), med_w, med_all, len(cs) - len(v)

def fmt_med(x):
    return "—" if x is None else (str(int(x)) if x == int(x) else f"{x:.1f}")

rows = []
tot = {m: [0, 0, 0] for m, _ in MODES}
print("| 档 | 层 | 线 | " + " | ".join(f"{lab}：逐种子" for _, lab in MODES) + " | " + " | ".join(f"{lab}：胜率／胜场回合中位" for _, lab in MODES) + " |")
print("|" + "---|" * (3 + 2 * len(MODES)))
for tpl in "ABCD":
    data = {m: load(m, tpl) for m, _ in MODES}
    if not any(data.values()):
        continue
    ref = next(v for v in data.values() if v)
    for f in sorted(ref["floors"], key=int):
        groups = []
        fl0 = ref["floors"][f]
        if "by_line" in fl0:
            for ln in fl0["by_line"]:
                groups.append((ln, lambda fl, ln=ln: fl["by_line"][ln]["cases"]))
        else:
            groups.append(("轮换", lambda fl: fl["cases"]))
        for ln, get in groups:
            per, sm = [], []
            for m, _ in MODES:
                if not data[m]:
                    per.append("没跑"); sm.append("—"); continue
                cs = sorted(get(data[m]["floors"][f]), key=lambda c: c["seed"])
                lines = "、".join(f"种子{c['seed']}{'(' + c['line'] + ')' if ln == '轮换' else ''}：{tag(c)}" for c in cs)
                per.append(lines)
                w, n, mw, ma, ab = summ(cs)
                tot[m][0] += w; tot[m][1] += n; tot[m][2] += ab
                sm.append(f"{w}/{n}，{fmt_med(mw)}" + (f"（中止 {ab}）" if ab else ""))
            print(f"| {LABEL[tpl]} | {f} | {ln} | " + " | ".join(per) + " | " + " | ".join(sm) + " |")
print()
for m, lab in MODES:
    w, n, ab = tot[m]
    print(f"- {lab}：合计胜 {w}/{n}（剔除中止 {ab} 场）")

# 每档每层的胜率与胜场回合中位合计
print()
print("| 档 | 层 | " + " | ".join(f"{lab}" for _, lab in MODES) + " |")
print("|" + "---|" * (2 + len(MODES)))
for tpl in "ABCD":
    data = {m: load(m, tpl) for m, _ in MODES}
    if not any(data.values()):
        continue
    ref = next(v for v in data.values() if v)
    for f in sorted(ref["floors"], key=int):
        cells = []
        for m, _ in MODES:
            if not data[m]:
                cells.append("没跑"); continue
            w, n, mw, ma, ab = summ(cases_of(data[m]["floors"][f]))
            cells.append(f"{w}/{n}，胜场中位 {fmt_med(mw)}，全场中位 {fmt_med(ma)}")
        print(f"| {LABEL[tpl]} | {f} | " + " | ".join(cells) + " |")
# 神器摆放（取改后 cap 第 1 场）
print()
for tpl in "ABCD":
    for m in ("pre_cap", "post_cap_r1", "post_cap"):
        d = load(m, tpl)
        if d:
            c = cases_of(d["floors"]["31"])[0]
            print(f"- {LABEL[tpl]} {m} 阵容 {c.get('team')} 神器栏：{c.get('artifacts')}")
