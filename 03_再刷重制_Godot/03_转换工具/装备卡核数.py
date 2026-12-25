#!/usr/bin/env python3
"""T907：启封装备卡卡面数字逐件核对（只读）。

先导出：godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/t907_gear_dump.tscn -- --out=<json>
再核对：python3 03_转换工具/装备卡核数.py <json> [--list]
这里从装备实际读的备注、特性和总账封顶表另算一遍，不用卡面模块的结果；对不上就列出来，退出码 1。
普攻倍率和技能面板导出表（04_验证/T893_技能类别/全技能面板导出.tsv）比。
"""
import collections
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "01_Godot工程/modes/xiyou/tianqi_data"
CAPS = json.loads((DATA / "damage_ledger.json").read_text(encoding="utf8"))["split_caps"]
PARAM = ["生命", "魔法", "物攻", "物抗", "魔攻", "魔抗", "敏捷", "幸运"]
XP = {0: "命中", 1: "闪避", 2: "暴击"}


def fmt(v):
    v = round(v + (1e-9 if v >= 0 else -1e-9), 2)
    s = ("%.2f" % v).rstrip("0").rstrip(".")
    head, _, tail = s.partition(".")
    return "{:,}".format(int(head)) + ("." + tail if tail else "")


def cap(bucket, field, v):
    c = CAPS["lines"].get(bucket, {}).get(field)
    return v if c is None else min(v, c / 100)


def tags(note, pat):
    return [m for m in re.findall(pat, note)]


def bucket(v):
    # 导出表的 bucket 是运行时归类；符文之语等挂在实例上的不在基础装备里
    return v["bucket"]


def expect(v):
    """这件装备该有的行：{(名目, 文字): 说明}。只算数据里有唯一写法的几项。"""
    out, note, b = {}, v["note"], bucket(v)
    if v["etype"] == 16 and "Magic Weapon" not in note and len(v["card"]["rows"]) <= 2:
        return out
    x = collections.Counter()
    for t in v["traits"]:
        if int(t["code"]) == 22 and int(t["dataId"]) in XP:
            x[int(t["dataId"])] += t["value"]
    for i, n in x.items():
        if abs(n) > 1e-9:
            out[(XP[i], ("+" if n > 0 else "−") + fmt(abs(n) * 100) + "%")] = "特性 22"
    # 实战的读法冒号后面不许有空格：写成「: 8」的 8 件（备注录入问题）实战不给，卡面也不写
    crit = sum(float(m) for m in tags(note, r"<passiveCrHarmRi:([\d.]+)"))
    if crit:
        out[("爆伤", "+" + fmt(cap(b, "crit_pct", crit / 100) * 100) + "%")] = "爆伤线"
    bonus = sum(float(m) for m in tags(note, r"<passiveHarmRi:([\d.]+)"))
    if bonus:
        out[("增伤", "所有伤害 +" + fmt(cap(b, "bonus_pct", bonus / 100) * 100) + "%")] = "伤害加成线"
    sk = collections.Counter()
    for t, n in tags(note, r"<SkillTypesDvup([ABC]):\s*([\d.]+)"):
        sk[t] += float(n) / 100
    names = {"A": "1～30 级技能", "B": "40 级技能", "C": "45 级、三阶技能", "AB": "1～40 级技能",
             "AC": "1～30 级、45 级、三阶技能", "BC": "40～45 级、三阶技能", "ABC": "1～45 级、三阶技能"}
    by = collections.defaultdict(str)
    for t in "ABC":
        if sk[t]:
            by[fmt(cap(b, "skill_pct", sk[t]) * 100)] += t
    for n, ts in by.items():
        out[("技能", "%s +%s%%" % (names[ts], n))] = "技能线"
    return out


def panel():
    out = {}
    p = ROOT / "04_验证/T893_技能类别/全技能面板导出.tsv"
    for line in p.read_text(encoding="utf8").split("\n")[1:]:
        c = line.split("\t")
        if len(c) > 3:
            m = re.search(r"伤害:([^|]*)", c[3])
            if m:
                out[int(c[0])] = (c[1], re.sub(r" · 浮动.*", "", m.group(1)).strip())
    return out


def main():
    d = json.loads(Path(sys.argv[1]).read_text(encoding="utf8"))
    pan, bad, n, atk = panel(), [], 0, 0
    for k, v in d.items():
        if not v["card"]:
            continue
        rows = {(a, b) for a, b in v["card"]["rows"]}
        for want, why in expect(v).items():
            n += 1
            if want not in rows:
                near = [b for a, b in v["card"]["rows"] if a == want[0]]
                bad.append("%s %s：%s 应为 %s，卡面 %s（%s）" % (k, v["name"], want[0], want[1], near, why))
        for i in tags(v["note"], r"<Replace Attack:\s*(\d+)>"):
            i = int(i)
            if i in pan:
                atk += 1
                coef = lambda s: [c.replace(",", "") for c in re.findall(r"×[\d.,]+|\d+ 段", s)]
                got = [b for a, b in v["card"]["rows"] if a == "普攻"]
                if not any(coef(pan[i][1]) == coef(g) for g in got):
                    bad.append("%s %s：普攻 %d 面板「%s」，卡面 %s" % (k, v["name"], i, pan[i][1], got))
    lost = [(k, v["name"], m) for k, v in d.items() for m in v["miss"] if m[0] in ("none", "dead")]
    print("核对 %d 件，能力行 %d 条，普攻 %d 条；原版说明写了、启封不生效因而不上卡的 %d 句" % (
        sum(1 for v in d.values() if v["card"]), n, atk, len(lost)))
    if "--list" in sys.argv:
        for k, nm, m in lost:
            print("  %s\t%s\t%s\t%s" % (k, nm, {"none": "数据里没有", "dead": "启封停用"}[m[0]], m[1]))
    for b in bad:
        print("✗", b)
    print("GEAR CARD CHECK", "FAILED %d" % len(bad) if bad else "PASSED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
