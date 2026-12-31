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
        out[(n + "%", "无视双抗" if len(es) >= 8 else "、".join(ELEMENTS[e] for e in es) + "伤害无视双抗")] = "破防"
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


# T1032：启封拿得到、装得上的装备，卡面特效行写了下面几类数，数值区就要有对应项。
# 「爆伤、终伤+50%」这种并列写法，后面那个数两边都算写了；_AND 就是认中间那截并列
_AND = r"(?:[、,，和与 ]?(?:爆伤|暴击伤害|终伤|最终伤害|结算伤害|全伤))*"
_PCT = r"\s*[+＋]\s*\d+(?:\.\d+)?%"
CLAIMS = {
    "承伤固定值": (r"受到的.{0,8}伤害.{0,2}[-−]\s*\d+(?![\d%])", lambda b: "每段" in b and "承伤" in b),
    "爆伤": (r"(?:爆伤|暴击伤害)" + _AND + r"[^，,、；+＋]{0,3}[+＋]\s*\d+", lambda b: "爆伤" in b),
    # 不分系、不分招的伤害加成：终伤，或前面没有限定词的「伤害」；数值区名目就叫「伤害」
    "伤害百分比": (r"(?:(?:终伤|最终伤害|结算伤害)" + _AND + r"|(?:^|[:：(（，,；、\s])伤害)" + _PCT, lambda b: b == "伤害"),
    "技能伤害": (r"(?:技能|凡技|玄技|天技)伤害?" + _PCT, lambda b: "伤害" in b and ("技能" in b or "「" in b or any(t in b for t in TIER_NAMES.values()))),
    # 前面有限定词的伤害（黑暗伤、全系伤害、某一招伤害……）；上面几类不算
    "限定伤害": (r"(?<!技能)(?<!凡技)(?<!玄技)(?<!天技)(?<!爆)(?<!终)(?<!暴击)(?<!最终)(?<!结算)(?<![:：(（，,；、\s])(?<!^)伤害?" + _PCT, lambda b: "伤害" in b and b != "伤害" and "技能" not in b),
    "治疗值": (r"治疗值\s*[+＋]?\s*\d+", lambda b: b.startswith("每次") and "治疗" in b),
}
# 有意不给数的：键 → (类别, 原因)。登记了却已经对上、或已经拿不到，也算错（名单别越攒越旧）
CLAIM_EXEMPT = {
    ("A:3746", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("A:3750", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("A:3824", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("A:4524", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("A:77", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("W:1045", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("W:1108", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("W:1927", "伤害百分比"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("W:67", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("W:68", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("W:69", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("W:70", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("W:72", "限定伤害"): ("招式效果", "改招式的段数或伤害，不是常驻数值"),
    ("A:96", "限定伤害"): ("触发效果", "有条件才生效或挂在目标身上，不进数值区；T1032 没逐件实战验"),
    ("A:4564", "限定伤害"): ("触发效果", "有条件才生效或挂在目标身上，不进数值区；T1032 没逐件实战验"),
    ("A:4565", "限定伤害"): ("触发效果", "有条件才生效或挂在目标身上，不进数值区；T1032 没逐件实战验"),
    ("A:4991", "限定伤害"): ("触发效果", "有条件才生效或挂在目标身上，不进数值区；T1032 没逐件实战验"),
    ("A:4993", "限定伤害"): ("触发效果", "有条件才生效或挂在目标身上，不进数值区；T1032 没逐件实战验"),
    ("A:4999", "限定伤害"): ("触发效果", "有条件才生效或挂在目标身上，不进数值区；T1032 没逐件实战验"),
    ("A:584", "伤害百分比"): ("触发效果", "有条件才生效或挂在目标身上，不进数值区；T1032 没逐件实战验"),
    ("W:1063", "限定伤害"): ("触发效果", "有条件才生效或挂在目标身上，不进数值区；T1032 没逐件实战验"),
    ("A:2941", "爆伤"): ("触发效果", "靠状态生效，不进数值区；T1032 没逐件实战验"),
    ("A:2941", "伤害百分比"): ("触发效果", "靠状态生效，不进数值区；T1032 没逐件实战验"),
    ("A:5198", "爆伤"): ("触发效果", "靠状态生效，不进数值区；T1032 没逐件实战验"),
    ("A:5198", "限定伤害"): ("触发效果", "靠状态生效，不进数值区；T1032 没逐件实战验"),
    ("W:1713", "爆伤"): ("触发效果", "开战给全队状态，不进数值区；T1032 没逐件实战验"),
    ("A:4116", "爆伤"): ("待定", "「茁壮」状态原版数据里没有；原样留着，并进新特效那张设计卡定"),
    ("A:3995", "治疗值"): ("待定", "治疗结算不读固定治疗值；这件还没补标签，T1034 接结算时一起看"),
    ("A:3996", "治疗值"): ("待定", "治疗结算不读固定治疗值；这件还没补标签，T1034 接结算时一起看"),
    ("A:3998", "治疗值"): ("待定", "治疗结算不读固定治疗值；这件还没补标签，T1034 接结算时一起看"),
    ("W:1058", "治疗值"): ("待定", "治疗结算不读固定治疗值；这件还没补标签，T1034 接结算时一起看"),
    ("A:2985", "伤害百分比"): ("触发效果", "有条件才生效或挂在队友身上，不进数值区；T1032 返修新认出来的，没逐件实战验"),
    ("A:4072", "伤害百分比"): ("触发效果", "有条件才生效或挂在队友身上，不进数值区；T1032 返修新认出来的，没逐件实战验"),
    ("W:1658", "伤害百分比"): ("触发效果", "有条件才生效或挂在队友身上，不进数值区；T1032 返修新认出来的，没逐件实战验"),
    ("W:1838", "伤害百分比"): ("触发效果", "有条件才生效或挂在队友身上，不进数值区；T1032 返修新认出来的，没逐件实战验"),
    ("W:1044", "限定伤害"): ("触发效果", "有条件才生效或挂在队友身上，不进数值区；T1032 返修新认出来的，没逐件实战验"),
    ("A:3670", "限定伤害"): ("触发效果", "只给女帝，数值区写成「伤害」+8%"),
    ("A:4116", "伤害百分比"): ("待定", "同这件的爆伤：「茁壮」状态原版数据里没有"),
    ("A:3992", "伤害百分比"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("A:4020", "伤害百分比"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("A:4311", "技能伤害"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("W:1663", "技能伤害"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("W:1685", "技能伤害"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("W:1686", "技能伤害"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("W:1734", "限定伤害"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("W:92", "伤害百分比"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("W:1681", "治疗值"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("A:2604", "技能伤害"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("A:2629", "技能伤害"): ("待定", "T1032 返修新认出来的：卡面写了、数值区没有，只列名单，等协调另开卡"),
    ("A:4108", "技能伤害"): ("触发效果", "有条件才生效或挂在队友身上，不进数值区；T1032 返修新认出来的，没逐件实战验"),
    ("A:4528", "技能伤害"): ("触发效果", "T1028 日轮刀：交替施放时才加，走 XTianqiRelicFx，不进数值区"),
    ("A:4567", "限定伤害"): ("触发效果", "T1028 白雨心弦：放完指定招后下一次才加，走 XTianqiRelicFx，不进数值区"),
}
# 先登记、等别的分支合进来才用得上的：暂不算过期。T1028 合进主线后清空
EXEMPT_AHEAD = {("A:4528", "技能伤害"), ("A:4567", "限定伤害")}
# 启封开着的栏位（core/tianqi_gear.gd 的 ORDER）：宝物、护符、灵兽等删掉的栏位装不上
SLOTS = {1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 13, 16, 17}

# 卡面有数但启封装不上（栏位删了），不进上面的核对；哪天装得上了要回来补
UNEQUIPPABLE = {"A:4130": "共工印", "A:4971": "同谐的众音", "A:4973": "存护的坚墙"}

def obtainable():
    """敌人掉落、事件和商店、深渊商人货单里出现过的装备键"""
    got = set()
    for e in json.loads((DB / "Enemies.json").read_text(encoding="utf8")):
        if not e:
            continue
        for x in e.get("dropItems", []):
            if x.get("kind") in (2, 3) and x.get("denominator", 0) > 0:
                got.add(("W" if x["kind"] == 2 else "A") + ":%d" % int(x["dataId"]))
        m = re.search(r"(?is)<Enemy Drops>(.*?)</Enemy Drops>", e.get("note", ""))
        for x in re.finditer(r"(?i)(Weapon|Armor)\s+(\d+):\s*([\d.]+)%", m.group(1) if m else ""):
            if float(x.group(3)) > 0:
                got.add(x.group(1)[0].upper() + ":" + x.group(2))

    def walk(o):
        if isinstance(o, dict):
            c, p = o.get("code"), o.get("parameters")
            if isinstance(p, list) and c is not None:
                c = int(c)
                if c in (127, 128) and len(p) > 1 and int(p[1]) == 0:
                    got.add(("W" if c == 127 else "A") + ":%d" % int(p[0]))
                if c in (302, 605) and len(p) > 1 and int(p[0]) in (1, 2):
                    got.add(("W" if int(p[0]) == 1 else "A") + ":%d" % int(p[1]))
            if o.get("db") in ("Weapons", "Armors") and "id" in o:
                got.add(("W" if o["db"] == "Weapons" else "A") + ":%d" % int(o["id"]))
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)

    for f in sorted(DB.parent.rglob("*.json")):
        if re.fullmatch(r"(CommonEvents|Troops|[Mm]ap\d+|CodexMerchants)\.json", f.name):
            walk(json.loads(f.read_text(encoding="utf8")))
    return got


def unmet(lines, labels):
    """特效行写了哪几类数、数值区却没有对应项：[(类别, 那一行)]"""
    out = []
    for kind, (pat, ok) in CLAIMS.items():
        said = [l for l in lines if "特效" in l and re.search(pat, l)]
        if said and not any(ok(b) for b in labels):
            out.append((kind, said[0]))
    return out


def claims(d):
    bad, hit, checked = [], set(), 0
    got = obtainable()
    for k, v in d.items():
        if not v.get("card") or k not in got or int(v.get("etype", 0)) not in SLOTS:
            continue
        checked += 1
        lines = [re.sub(r"\\[a-z]+\[[^\]]*\]", "", r[1]) for r in v["rows"]]
        labels = [b for _, b in v["card"]["nums"]]
        for kind, line in unmet(lines, labels):
            if (k, kind) in CLAIM_EXEMPT:
                hit.add((k, kind))
                continue
            bad.append("%s %s：卡面写了%s，数值区没有（%s）" % (k, v["name"], kind, line))
    bad += ["登记启封装不上的现在装得上了：%s %s" % q for q in UNEQUIPPABLE.items()
            if q[0] in d and int(d[q[0]].get("etype", 0)) in SLOTS]
    bad += ["豁免登记过期：%s %s" % q for q in CLAIM_EXEMPT if q not in hit and q not in EXEMPT_AHEAD]
    print("卡面承诺核对 %d 件（拿得到、装得上），豁免 %d 项，启封装不上 %d 件" % (checked, len(hit), len(UNEQUIPPABLE)))
    return bad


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
    bad += claims(d)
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
