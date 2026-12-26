#!/usr/bin/env python3
"""T907：启封装备卡卡面数字逐件核对（只读）。

先导出：godot --headless --audio-driver Dummy --path 01_Godot工程 res://tests/t907_gear_dump.tscn -- --out=<json>
再核对：python3 03_转换工具/装备卡核数.py <json> [--list] [--out=<反查三类清单的目录>]
每次都带着跑 装备卡反查.py：说明的每一句、每个标签和特性逐条对卡面，代码里有而卡上没写的必须是 0。
覆盖：命中等十项、爆伤、所有伤害、三档技能、元素、承伤、破防、招式、套装件数、换普攻。这里从装备实际读的备注、特性和总账封顶表另算一遍，不用卡面模块的结果；对不上就列出来，退出码 1。
普攻倍率和技能面板导出表（04_验证/T893_技能类别/全技能面板导出.tsv）比。
"""
import collections
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import 装备卡反查 as reverse  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "01_Godot工程/modes/xiyou/tianqi_data"
ELEMENTS = {}
SKILLS = {}
CAPS = json.loads((DATA / "damage_ledger.json").read_text(encoding="utf8"))["split_caps"]
_CATEGORIES = json.loads((DATA / "skill_categories.json").read_text(encoding="utf8"))
DVUP = _CATEGORIES["dvup"]
TIER_NAMES = {k: v["name"] for k, v in _CATEGORIES["tiers"].items()}
PARAM = ["生命", "魔法", "物攻", "物抗", "魔攻", "魔抗", "敏捷", "幸运"]
XP = {0: "命中", 1: "闪避", 2: "暴击率", 3: "暴击闪避", 4: "魔闪", 5: "反射", 6: "反击", 7: "回生", 8: "回魔", 9: "TP 回复"}
NAMELESS = {6289: "往生秘传枪法"}   # 护摩之杖把普攻换成的那一招，数据里没写名字
DB = ROOT / "01_Godot工程/modes/xiyou/generated/db"


RACES = {1: "野兽", 2: "亡灵", 3: "人形", 4: "龙族", 5: "元素", 6: "恶魔", 7: "巨人", 8: "灵魂", 9: "植物", 10: "妖精", 11: "机械", 12: "外界"}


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


def sign(n):
    return ("+" if n > 0 else "−") + fmt(abs(n) * 100) + "%"


def grouped(vals, whole, name):
    """{系: 数} → [(数, 名目)]：九系同值写全系，不含物理且 2~9 同值写除物理外全系，其余同值写在一起。"""
    out = []
    base = {e: n for e, n in vals.items() if 1 <= e <= 9 and abs(n) > 1e-9}
    if len(base) == 9 and len({round(n, 6) for n in base.values()}) == 1:
        first = base[1]
        out.append((first, whole))
        vals = {e: n for e, n in vals.items() if abs(n - first) > 1e-6}
    elif 1 not in base:
        nonphys = {e: n for e, n in vals.items() if 2 <= e <= 9 and abs(n) > 1e-9}
        if len(nonphys) == 8 and len({round(n, 6) for n in nonphys.values()}) == 1:
            first = nonphys[2]
            out.append((first, "除物理外" + whole))
            vals = {e: n for e, n in vals.items() if abs(n - first) > 1e-6}
    by = collections.defaultdict(list)
    for e, n in sorted(vals.items()):
        if abs(n) > 1e-9:
            by[fmt(n * 100)].append((e, n))
    for es in by.values():
        out.append((es[0][1], "、".join(ELEMENTS[e] for e, _ in es) + name))
    return out


def expect(v):
    """这件装备该有的项：{(数, 名目): 说明}，从备注、特性、封顶表另算。"""
    out, note, b = {}, v["note"], bucket(v)
    if v["etype"] == 16 and "Magic Weapon" not in note and len(v["card"]["nums"]) <= 2:
        return out   # 坐骑只留敏捷和先制
    x = collections.Counter()
    rate = {}
    for t in v["traits"]:
        code, i = int(t["code"]), int(t["dataId"])
        if code == 22 and i in XP:
            x[i] += t["value"]
        elif code == 23 and i in (6, 7):
            rate[i] = rate.get(i, 1.0) * t["value"]
    hrg_cap = CAPS.get("regen", {}).get("actor_pct", 10.0) / 100.0
    for i, n in x.items():
        if i == 7 and n > 0:
            n = min(n, hrg_cap)   # P2-10：装备自带正回生与状态同走 10% 上限（回魔不封）
        if abs(n) > 1e-9:
            out[(sign(n), XP[i])] = "特性 22"
    if 6 in rate and 7 in rate and abs(rate[6] - rate[7]) < 1e-9:
        if abs(rate[6] - 1) > 1e-9:
            out[(sign(rate[6] - 1), "承伤")] = "特性 23"
    else:
        for i, n in rate.items():
            if abs(n - 1) > 1e-9:
                out[(sign(n - 1), {6: "物理承伤", 7: "魔法承伤"}[i])] = "特性 23"
    # 实战的读法冒号后面不许有空格：写成「: 8」的 8 件（备注录入问题）实战不给，卡面也不写
    crit = sum(float(m) for m in tags(note, r"(?i)<passiveCrHarmRi:(-?[\d.]+)%?>"))
    if crit:
        out[(sign(cap(b, "crit_pct", crit / 100)), "爆伤")] = "爆伤线"
    bonus = sum(float(m) for m in tags(note, r"(?i)<passiveHarmRi:(-?[\d.]+)%?>"))
    if bonus:
        out[(sign(cap(b, "bonus_pct", bonus / 100)), "伤害")] = "伤害加成线"
    sk = collections.Counter()
    for t, n in tags(note, r"<SkillTypesDvup([ABC]):\s*([\d.]+)"):
        sk[t] += float(n) / 100
    if len(sk) == 1:  # 只挂一档的装备实际给哪几档（T939，skill_categories.json 的 dvup.only_gear）
        t, n = next(iter(sk.items()))
        sk = collections.Counter({x: n for x in DVUP["only_gear"].get(t, t)})
    by = collections.defaultdict(str)
    for t in "ABC":
        if sk[t]:
            by[fmt(cap(b, "skill_pct", sk[t]) * 100)] += t
    for n, ts in by.items():
        out[("+%s%%" % n, "技能伤害" if ts == "ABC" else "、".join(TIER_NAMES[DVUP["tier"][t]] for t in ts) + "伤害")] = "技能线"
    # 元素：YEP 元素增幅；<passiveELUP> 要不要算由启封名单定，带这个标签的这里不核
    if "<passiveELUP" not in note:
        el = {int(e): cap(b, "element_pct", n) for e, n in v["yep"].get("elementAmplify", {}).items() if n and int(e) in ELEMENTS}
        heal = el.pop(10, 0)
        for n, nm in grouped(el, "全系伤害", "伤害"):
            out[(sign(n), nm)] = "元素增幅"
        if heal:
            out[(sign(heal), "治疗")] = "元素增幅（治疗）"
    # 元素承伤（特性 11）：一件最多减到总账的元素抗性额度，免疫也按它折
    res = {}
    for t in v["traits"]:
        if int(t["code"]) == 11:
            res[int(t["dataId"])] = res.get(int(t["dataId"]), 1.0) * t["value"]
    res = {e: 1 - min(CAPS.get("immunity_fold", {}).get("resist_pct", 30) / 100 if n <= 0 else 1 - n, CAPS["lines"]["equip"]["element_resist_pct"] / 100) for e, n in res.items() if abs(n - 1) > 1e-9}
    for e, n in res.items():
        if e != 10:   # 治疗不是承伤
            out[(sign(n - 1), "承伤#" + ELEMENTS[e])] = "元素承伤"
    # 对某一族的增伤
    for r, n in tags(note, r"<EnemyRaceBo(\d+)\s*:\s*([+-]?[\d.]+)%?\s*>"):
        out[("+" + fmt(float(n)) + "%", "伤害#" + RACES[int(r)])] = "种族增伤"
    # 承伤：每段各扣多少
    flat = collections.Counter()
    for e, n in tags(note, r"<passiveHarmRe(\d+):\s*([\d.]+)>"):
        flat[int(e)] += float(n)
    flat = {e: n for e, n in flat.items() if n}
    if len(flat) >= 8 and len(set(flat.values())) == 1:
        out[("−" + fmt(next(iter(flat.values()))), "每段承伤")] = "减伤线"
    else:
        for e, n in flat.items():
            out[("−" + fmt(n), "每段%s承伤" % ELEMENTS[e])] = "减伤线"
    # 破防：旧的无视抗性按比例折成无视防御，同一件相同标签只算一次
    pen = collections.Counter()
    for e, n in set(tags(note, r"<DepassiveHarmRe(\d+):\s*([+-]?[\d.]+%)>")):
        pen[int(e)] += float(n[:-1]) / 100
    di = CAPS.get("def_ignore", {})
    by = collections.defaultdict(list)
    for e, n in sorted(pen.items()):
        if n:
            by[fmt(min(n / max(1.0, di.get("percent_pen_ratio", 4)), di.get("percent_pen_cap_pct", 15) / 100) * 100)].append(e)
    for n, es in by.items():
        out[(n + "%", "无视防御" if len(es) >= 8 else "、".join(ELEMENTS[e] for e in es) + "伤害无视防御")] = "破防"
    # 招式：同一招写几次相同标签时后一个盖前一个（meta 的读法）
    sp = {}
    for i, n in tags(note, r"<SkillPass(\d+):\s*([^>]*%[^>]*)>"):
        sp[int(i)] = float(re.search(r"[-+]?\d*\.?\d+", n).group()) / 100
    by = collections.defaultdict(list)
    for i, n in sorted(sp.items()):
        nm = (NAMELESS.get(i) or SKILLS.get(i, "")).replace("·再释放", "").replace("再释放", "").strip()
        if not nm:
            continue   # 没名字的招全库没有出口（7216、7217），不写空书名号
        n = cap(b, "skill_pct", n)
        if n and nm not in by[fmt(n * 100)]:
            by[fmt(n * 100)].append(nm)
    for n, nms in by.items():
        out[(("" if n.startswith("-") else "+") + n + "%", "".join("「%s」" % x for x in nms) + "伤害")] = "招式线"
    return out


def suits(v, member, tpl_suits):
    """套装：说明里写的件数档都在卡上（98 套模板套按 suit_template.json 的启封档位核），总件数＝全库挂这套的不同名装备数。"""
    bad = []
    names = [b for a, b in v["card"]["suits"] if a == ""]
    for t in names:
        m = re.search(r"共 (\d+) 件$", t)
        if m and int(m.group(1)) not in {len(member[s]) for s in v["suits"]}:
            bad.append("%s 应为 %s 件" % (t, [len(member[s]) for s in v["suits"]]))
    got = sorted(int(a[:-2]) for a, b in v["card"]["suits"] if a.endswith(" 件"))
    if v["suits"] and all(str(s) in tpl_suits for s in v["suits"]):
        if not got:
            bad.append("模板套卡面缺少件数档 %s" % v["suits"])
        return bad
    want = sorted(int(m) for r in v["rows"] for m in re.findall(r"^套装[：:]?[^（(\n]*[（(](\d+)件?[）)]", r[1], re.M))
    if set(want) - set(got):
        bad.append("件数档 说明 %s，卡面 %s" % (want, got))
    return bad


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
    ELEMENTS.update(enumerate(json.loads((DB / "System.json").read_text(encoding="utf8"))["elements"]))
    SKILLS.update({r["id"]: r["name"] for r in json.loads((DB / "Skills.json").read_text(encoding="utf8")) if r})
    pan, bad, n, atk, ns = panel(), [], 0, 0, 0
    kinds = collections.Counter()
    tpl_suits = json.loads((DATA / "suit_template.json").read_text(encoding="utf8")).get("suits", {})
    member = collections.defaultdict(set)
    for v in d.values():
        for x in (v["suits"] or v["all_suits"]):
            member[x].add(v["name"])
    for k, v in d.items():
        if not v["card"]:
            continue
        rows = {(a, b) for a, b in v["card"]["nums"]}
        for want, why in expect(v).items():
            n += 1
            kinds[why] += 1
            if "#" in want[1]:   # 同值的几系、几族合成一行：名目里点到就算
                tail, one = want[1].split("#")
                if any(a == want[0] and b.endswith(tail) and (one in b or "所有元素" in b) for a, b in rows):
                    continue
            if want not in rows:
                near = [a for a, b in v["card"]["nums"] if b == want[1]]
                bad.append("%s %s：%s 应为 %s，卡面 %s（%s）" % (k, v["name"], want[1], want[0], near, why))
        if v["card"]["suits"]:
            ns += 1
            bad += ["%s %s：%s（套装）" % (k, v["name"], x) for x in suits(v, member, tpl_suits)]
        for i in tags(v["note"], r"<Replace Attack:\s*(\d+)>"):
            i = int(i)
            if i in pan:
                atk += 1
                coef = lambda s: [c.replace(",", "") for c in re.findall(r"×[\d.,]+|\d+ 段", s)]
                got = [b for a, b in v["card"]["rows"] if a == "普攻"]
                if not any(coef(pan[i][1]) == coef(g) for g in got):
                    bad.append("%s %s：普攻 %d 面板「%s」，卡面 %s" % (k, v["name"], i, pan[i][1], got))
    lost = [(k, v["name"], m) for k, v in d.items() for m in v.get("miss", []) if m[0] in ("none", "dead")]
    print("核对 %d 件，能力 %d 项，普攻 %d 条，套装 %d 件；原版说明写了、启封不生效因而不上卡的 %d 句" % (
        sum(1 for v in d.values() if v["card"]), n, atk, ns, len(lost)))
    print("  " + "，".join("%s %d" % q for q in kinds.most_common()))
    if "--list" in sys.argv:
        for k, nm, m in lost:
            print("  %s\t%s\t%s\t%s" % (k, nm, {"none": "数据里没有", "dead": "启封停用"}[m[0]], m[1]))
    for b in bad:
        print("✗", b)
    dirs = [a[6:] for a in sys.argv[2:] if a.startswith("--out=")]
    miss = reverse.report(d, dirs[0] if dirs else None)
    for b in miss:
        print("✗ 漏写", b)
    bad += miss
    print("GEAR CARD CHECK", "FAILED %d" % len(bad) if bad else "PASSED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
