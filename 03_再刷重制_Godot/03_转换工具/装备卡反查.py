#!/usr/bin/env python3
"""T907：启封装备卡反查（只读）。拿装备原说明的每一句、每个能给效果的标签和特性，逐条对卡面。

单独跑：python3 03_转换工具/装备卡反查.py <装备卡导出.json> [--out=<目录>]；装备卡核数.py 每次也会带着跑。
三类：①卡上有 ②代码里没有所以不写（每句带在哪查过、为什么）③代码里有但卡上没写（必须是 0，有就退出码 1）。
标签和特性按下面两张登记表认，没登记的种类直接算第③类，新标签漏不掉。
说明里写了、卡上也写了、但数据里没找到读取方的另列「待查实」，不算漏写。
装备号被技能、公共事件、状态或代码点名的，判「没有」时必须在 装备卡反查_人工判定.json 里写明理由。
"""
import collections
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
MODE = ROOT / "01_Godot工程/modes/xiyou"
JUDGE = HERE / "装备卡反查_人工判定.json"
PUNCT = re.compile(r"[\W_]+")
NUM = re.compile(r"(?<![\d.])\d+(?:\.\d+)?")


def bare(s):
    return PUNCT.sub("", s)


def nums(s):
    return {"%g" % float(x) for x in NUM.findall(s.replace(",", ""))}


def has(*labels):
    """卡上有没有这几种名目的行"""
    return lambda v, m: any(a in labels for a, b in v["card"]["rows"])


XP = ["命中", "闪避", "暴击率", "暴击闪避", "魔闪", "反射", "反击", "回生", "回魔", "TP 回复"]
SP = ["仇恨", "防御", "受疗", "药效|药剂", "魔法?消耗|魔耗", "充能", "物理承伤|^承伤", "魔法承伤|^承伤", "地形", "经验"]
P8 = ["生命", "魔法", "物攻", "物抗", "魔攻", "魔抗", "敏捷|行动速度", "幸运"]
EL = dict(enumerate(json.loads((MODE / "generated/db/System.json").read_text(encoding="utf8"))["elements"]))


def label(k):
    """能力键在卡上该叫什么（正则）。认的是名目，不看卡面模块给的键"""
    head, _, sub = k.partition(":")
    if re.match(r"x\d$", head):
        i = int(head[1])
        return {0: "^命中", 1: "^闪避|全闪避", 2: "^暴击率", 3: "暴击闪避|避暴|全闪避", 4: "魔闪|全闪避", 5: "反射", 6: "反击"}.get(i, XP[i])
    if re.match(r"s\d$", head):
        return SP[int(head[1])]
    if re.match(r"p\d$", head):
        return P8[int(head[1])] + "|全属性"
    if head in ("el", "eln"):
        e = int(sub)
        return "治疗" if e == 10 else "(?:%s).*伤害" % EL.get(e, "没有这一系") + "|全系伤害"
    if head == "rate":
        return "(?:%s|所有元素).*承伤" % EL[int(sub)]
    if head == "pen":
        return "(?:%s).*无视双抗|^无视双抗" % EL.get(int(sub), "无")
    if head == "flat":
        return "每段.*承伤"
    if head == "sk":
        return {"A": "凡技.*伤害", "B": "玄技.*伤害", "C": "天技.*伤害"}[sub] + "|^技能伤害"  # T939（D536）
    return {"crit": "爆伤", "bonus": "^(?:所有)?伤害$", "spd": "攻速", "wt": "持.*伤害|武器伤害", "race": "对.*伤害", "cri": "暴击率", "use": "消耗", "skp": "「.*伤害", "imm": "免疫", "sr": "抵抗", "dr": "抵抗", "tpmax": "上限"}.get(head, ".")


def shown(v, k):
    pat = label(k)
    return any(re.search(pat, b) for a, b in v["card"]["nums"]) or any(re.search(pat, a + " " + b) for a, b in v["card"]["rows"] if a not in ("命中", "专属", "开场", "治疗") and k.partition(":")[0] in ("imm", "sr", "dr", "wt", "tpmax", "s0", "s1", "s2", "s4", "s5", "s9"))


def stat(prefix):
    """能力数据里有这一项，而且卡上真有对应名目的行（数由 装备卡核数.py 对）"""
    def f(v, m):
        ks = [k for k in v["stats"].get("cap", {}) if k == prefix or k.partition(":")[0] == prefix.rstrip(":")]
        if isinstance(m, dict) and prefix in ("rate", "sr", "dr", "imm"):
            ks = [k for k in ks if k.endswith(":%d" % m["dataId"])]
        elif isinstance(m, str):
            i = re.match(r"[^:：]*?(\d+|[ABC])\s*[:：]", m)
            if i and i[1] in "ABC" or i and prefix != "skp":
                ks = [k for k in ks if k.partition(":")[2] in ("", i[1].lstrip("0"))]
        return bool(ks) and all(shown(v, k) for k in ks)
    return f


def name(words):
    """卡上名目或行里出现这个词"""
    return lambda v, m: any(re.search(words, a + " " + b) for a, b in v["card"]["nums"] + v["card"]["rows"] + v["card"]["cells"])


def ok(v, m):
    return True


# 标签 → (卡上怎么找, 说明)。第一项是 None 表示没有效果或没人读，第二项写理由
NOREAD = "core、battle、ui 全库搜过，只从技能备注读，写在装备上的没人读"
TAGS = [
    (r"pos=|/?Prefixes$|/?Prefix|dh$|quality$|ici$|Random Variance$|Weapon Image$|Upgrade Slots$", None, "显示、改名、随机浮动、贴图用，不给效果"),
    (r"req_level$|req_actors$", None, "使用条件，卡头和专属行另有"),
    (r"(?:item|Item|Variable) .*Price$|Not (?:Sellable|Discardable)$|kms_shop_stock$|/?Disassemble Pool$", None, "商店、分解用，不给效果"),
    (r"(?:hp|mp|atk|def|mat|mdf|agi|luk|mhp|mmp)$", ok, "基础属性，算进基础属性格（XTianqiGear.effective_params）"),
    (r"(?:mhp|mmp|atk|def|mat|mdf|agi|luk) Param [+-]\d+ per Level$", ok, "法宝每级成长，算进基础属性格"),
    (r"Magic Weapon$|Init (?:Level|Exp)$|Max Level$", None, "法宝等级，卡上「等级」格"),
    (r"Magic Weapon Learn Skill", None, "法宝学技能在启封停用"),
    (r"/?Custom Parameters$", lambda v, m: v["card_custom"] or name("每升 1 级|养成已加")(v, m), "人物等级成长"),
    (r"Equip LevelUp Trait Armor$", ok, "升级继承特性，并进能力行（法宝等级 0 时不加）"),
    (r"Equip Suit$", lambda v, m: bool(v["card"]["suits"] or v["fixed"]), "套装或单件固定特效"),
    (r"Element Amplify\s+\d+$", lambda v, m: any(shown(v, k) for k in v["stats"].get("cap", {}) if re.match(r"eln?:%d$" % int(re.search(r"\d+", m)[0]), k)) or v["amp0"](int(re.search(r"\d+", m)[0])), "元素增幅，逐数在核数里对"),
    (r"passiveHarmRe\d+$", stat("flat"), "减伤线"),
    (r"DepassiveHarmRe\d+$", stat("pen"), "破防线"),
    (r"passiveCrHarmRi$", stat("crit"), "爆伤线"),
    (r"passiveHarmRi$", stat("bonus"), "伤害加成线"),
    (r"SkillTypesDvup[ABC]$", stat("sk"), "技能线"),
    (r"SkillPass\d+$", stat("skp"), "招式线"),
    (r"SkETypeHarmRi\d+$", stat("wt"), "持械增伤"),
    (r"SkillCriPush(?:Mf|Zj|All|\d+)$", stat("cri"), "技能暴击率"),
    (r"ConsumeReduce(?:Mf|Zj|All|\d+)$", stat("use"), "消耗"),
    (r"Element Reflect \d+$", name("反弹|反射"), "元素反弹"),
    (r"EnemyRaceBo\d+$", stat("race"), "种族增伤"),
    (r"passiveELUP\d+$", lambda v, m: stat("el")(v, m) or None, "被动元素增幅，只认启封名单（XTianqiSkills.is_passive_elup_obj）"),
    (r"(?:Start(?:WT|AE|RomAct|RomEme)?PushState|PushState|PushsubState|RecPushState)\d+$", "push", "开场、命中、治疗挂的状态"),
    (r"Replace Attack$|Weapon Unleash \d+%$", has("普攻"), "换普攻"),
    (r"Share(?:Learn)?Skill$", "skill", "装备带来的技能"),
    (r"SkillCertainHit$", name("必中"), "必中"),
    (r"AgainUse(?:All|Mf|Zj)$", None, "再释放，启封九线停用（XTianqiLedger 九线表）"),
    (r"SvPngFd$", name("体型"), "体型放大"),
    (r"passive(?:SPBST|PBST|XPBST|WPNM)\d+$|passive(?:APLUS|EXTTP|IRUP|STREG\d+)$", None, NOREAD),
    (r"/?ImmunityBuff(?:Obbs)?$|/?BuffTimeReduce$|/?BuffTimeAdd$|learningSkill\d*$|lx$|Passive State$|itemRateUp$", None, "core、battle、ui 全库搜过，没有读取方"),
    (r"PushDct$|KyoUnique$", None, "唯一去重、外框标记，本身不给数；写的那句在说明里另核"),
    (r"YunshangRobe$|GarouRelicStage$|CodexRavenArtifact$|AlienTransition$|Codex(?:Tusu|Xuan|Heartsteel|Leviathan|Hubris|Ataraxia|DemonCrown|Cat|QiyuWeapon29)$|GuyuRelic$|YunshangRelic$|ClaudeShuangSource$|Port1227Source$", "own", "专属模块的装备，说明逐句写在卡上"),
]
TRAITS = {
    11: (lambda v, t: abs(t["value"] - 1) < 1e-9 or stat("rate")(v, t), "元素承伤"),
    12: (stat("dr"), "能力下降抗性"),
    13: (lambda v, t: stat("sr")(v, t) or name("%g%%" % ((1 - t["value"]) * 100))(v, t), "状态抗性"),
    14: (stat("imm"), "状态免疫"),
    21: (lambda v, t: abs(t["value"] - 1) < 1e-9 or stat("p%d" % t["dataId"])(v, t), "属性倍率"),
    22: (lambda v, t: abs(t["value"]) < 1e-9 or stat("x%d" % t["dataId"])(v, t) or v["zero"](22, t["dataId"], 0), "命中等十项"),
    23: (lambda v, t: abs(t["value"] - 1) < 1e-9 or stat("s%d" % t["dataId"])(v, t) or v["zero"](23, t["dataId"], 1), "仇恨、承伤等十项"),
    31: (lambda v, t: t["dataId"] <= 1 or name("攻击属性")(v, t), "攻击属性（物理是默认，不写）"),
    32: ("state", "普攻附带状态"),
    33: (None, "攻击速度特性：原版没人读，启封按 T977 不在卡上显示"),
    34: (None, "攻击次数，启封九线停用"),
    61: (None, "再动，启封九线停用"),
    35: (None, "攻击技能（特性 35）：core、battle 全库搜过，没有读取方"),
    41: (None, "准用战技：全部职业本来就有，不给新东西"),
    42: (name("战技|魔法"), "封技能类"),
    43: ("skill", "装备带来的技能"),
    51: (has("可用"), "可用武器"),
    52: (has("可用"), "可用防具"),
    53: (name("不能更换|不可更换"), "锁定栏"),
    54: (name("占用副手|不能装备"), "封栏"),
    55: (has("双持"), "双持"),
    62: (name("掩护"), "掩护"),
    64: (has("队伍"), "队伍能力"),
}
# 句子判成这一类时，卡上得有哪种行
MADE = {"push": ("开场", "命中", "治疗", "普攻命中", "暴击"), "push_text": ("附加", "开场", "命中", "治疗", "普攻命中", "暴击"), "aura": ("光环", "被动", "习得"), "learn": ("光环", "被动", "习得", "附加"), "growth": ("成长",), "attack": ("普攻",), "when": ("被动",),
        "party": ("可用", "双持", "限制", "队伍", "属性", "附加")}
WHERE = {
    "sk": "技能线标签 SkillTypesDvup／SkillPass", "bonus": "伤害加成标签 passiveHarmRi", "crit": "爆伤标签 passiveCrHarmRi", "el": "元素增幅（Element Amplify、passiveELUP 名单）", "eln": "元素固定值（Element Amplify +数）",
    "pen": "无视抗性标签 DepassiveHarmRe", "flat": "减伤标签 passiveHarmRe、特性 11、特性 23", "use": "消耗标签 ConsumeReduce、特性 23", "x": "特性 22", "s": "特性 23", "p": "特性 21、基础属性", "cri": "技能暴击标签 SkillCriPush",
    "wt": "持械标签 SkETypeHarmRi", "imm": "特性 14", "spd": "特性 33", "act": "特性 61", "hits": "特性 34", "again": "AgainUse 标签", "tpmax": "passiveEXTTP（只认技能上的）",
    "fabao_old_growth": "XTianqiGear.fabao_applies（启封法宝统一成长公式，原版旧每级说明停用）",
    "variance_text": "原版 Random Variance 随机浮动说明（基础属性格已按实算显示）",
    "BuffTime_noread": "core、battle、ui 全库（BuffTimeReduce/BuffTimeAdd 无读取方）",
    "ImmunityBuff_noread": "core、battle、ui 全库（ImmunityBuffObbs 无读取方）",
    "learningSkill_noread": "core、battle、ui 全库（learningSkill00 无读取方）",
    "passiveWPNM_gear": "core、battle、ui 全库（passiveWPNM 仅从技能备注读，写在武器上不生效）",
    "passiveXPBST_gear": "core、battle、ui 全库（passiveXPBST 仅从技能备注读，写在防具上不生效）",
    "no_code_hook": "core、battle、skill_rework、general_books、Skills、CommonEvents 全库（无代码钩子）",
    "no_code_hits": "core、battle、skill_rework、general_books、Skills 全库（无多段钩子或已被 drop_if 移除）",
    "empty_or_missing_state": "States 表与 core、battle 全库（指向空状态或无对应状态标签）",
    "no_code_confirm": "States 表与 state_effects.gd（无 confirm 结算状态或代码钩子）",
    "pooled_confirm": "归入装备增伤，封 10%",
    "stopped_confirm": "启封停用",
    "enemy_elem_rate": "启封敌人元素弱抗按本层牌组结算，状态元素承伤不生效（XTianqiElements.element_rate_for）",
}


def load(f):
    return json.loads((MODE / "generated/db" / (f + ".json")).read_text(encoding="utf8"))


def refs():
    """技能、公共事件、状态、改写表、词条表、通用书和代码里点名的装备号：{"A:1903": ["技能 562 …"]}"""
    out = collections.defaultdict(list)
    def add_ref(k, label):
        if label not in out[k]:
            out[k].append(label)

    for f, cn in (("Skills", "技能"), ("CommonEvents", "公共事件"), ("States", "状态")):
        for r in load(f):
            if r and not (f == "CommonEvents" and str(r.get("name", "")).startswith("招募")):
                for a, i in set(re.findall(r"data(Armors|Weapons)\[(\d+)\]", json.dumps(r, ensure_ascii=False))):
                    add_ref(("A:" if a == "Armors" else "W:") + i, "%s %d %s" % (cn, r["id"], r.get("name", "")))
                if f == "CommonEvents":
                    for cmd in r.get("list") or []:
                        if cmd.get("code") == 111:
                            p = cmd.get("parameters") or []
                            if len(p) >= 4 and p[0] == 4 and p[2] in (4, 5):
                                add_ref(("W:" if p[2] == 4 else "A:") + str(p[3]), "公共事件 %d %s" % (r["id"], r.get("name", "")))
                            elif len(p) >= 2 and p[0] in (9, 10):
                                add_ref(("W:" if p[0] == 9 else "A:") + str(p[1]), "公共事件 %d %s" % (r["id"], r.get("name", "")))
    rw = json.loads((MODE / "tianqi_data/skill_rework.json").read_text(encoding="utf8"))
    gear_kinds = collections.defaultdict(list)
    for gk in rw.get("gear", {}):
        if ":" in gk:
            gear_kinds[int(gk.split(":")[1])].append(gk.split(":")[0])

    def add_e(i, label):
        ks = gear_kinds.get(i) or ["weapon", "armor"]
        for kd in ks if len(ks) == 1 else ["weapon", "armor"]:
            add_ref(("A:" if kd == "armor" else "W:") + str(i), label)

    for (kind, i), names in rework_refs().items():
        for nm in names:
            add_ref(("A:" if kind == "armor" else "W:") + str(i), nm)
    # 词条表与通用技能书里点名的装备号
    for fn, cn in (("weak_affix_table.json", "词条表"), ("general_books.json", "通用书")):
        p = MODE / "tianqi_data" / fn
        if not p.exists():
            continue
        txt = p.read_text(encoding="utf8")
        for i in set(re.findall(r'"e(\d+)"', txt)):
            add_e(int(i), "%s e%s" % (cn, i))
        for kd, i in set(re.findall(r'"(weapon|armor):(\d+)"', txt)):
            add_ref(("A:" if kd == "armor" else "W:") + i, "%s %s:%s" % (cn, kd, i))
        for i in set(re.findall(r'"cap_item"\s*:\s*(\d+)', txt)):
            add_e(int(i), "%s cap_item:%s" % (cn, i))
    # 角色模块里写死的底装备号：单值常量（含 2 位号与 RELIC）、数组/字典常量、core 内联 "eNNNN"
    skip_const = ("TYPE", "SLOT", "MAX_LEVEL", "SCALE", "BLOCK", "WAIT", "STATE", "RANGE", "CAP_ETYPES", "BOSS", "RATE", "HELP", "STATS", "EVOLUTION", "TRIAL")
    w_max, a_max = len(load("Weapons")), len(load("Armors"))
    for f in sorted(MODE.rglob("*.gd")):
        txt = f.read_text(encoding="utf8")
        for name, val in re.findall(r"^const (\w*(?:ARMOR|WEAPON|RELIC|FATE_DICE|ZHUANWU|SHARE_MAP)\w*)\s*:?=\s*(.+)$", txt, re.M):
            if name.startswith(("CE_", "ITEM_", "ST_", "KIND_", "OFFER_", "T_")) or any(s in name for s in skip_const):
                continue
            val = re.sub(r"#.*$", "", val).strip()
            m1 = re.fullmatch(r"(\d{2,})", val)
            if m1:
                add_ref(("W:" if "WEAPON" in name else "A:") + m1[1], "代码 %s %s" % (f.name, name))
            elif val.startswith("[") and val.endswith("]"):
                for ei in re.findall(r'"e(\d+)"', val):
                    add_e(int(ei), "代码 %s %s" % (f.name, name))
                for ni in re.findall(r"(?<![\"'\w])(\d{2,})(?![\"'\w])", val):
                    add_ref(("W:" if "WEAPON" in name else "A:") + ni, "代码 %s %s" % (f.name, name))
            elif val.startswith("{") and val.endswith("}"):
                for ki in re.findall(r"(?<=[{,\s])(\d{2,})\s*:", val):
                    add_ref(("W:" if "WEAPON" in name else "A:") + ki, "代码 %s %s" % (f.name, name))
                if "RELIC" in name:
                    for vi in re.findall(r":\s*(\d{2,})", val):
                        add_ref("A:" + vi, "代码 %s %s" % (f.name, name))
        if f.parent.name == "core":
            for ei in set(re.findall(r'"e(\d{2,4})"', txt)):
                n = int(ei)
                if n < w_max or n < a_max:
                    add_e(n, "代码 %s e%s" % (f.name, ei))
    return out


def rework_refs():
    """启封技能改写表里用 "e装备号" 点名的（条件、上限、几率、治疗量、回合数……）：{("armor", 3588): ["启封技能表 actors/13/heal_mult"]}。
    底号两边都有时按 gear 表登记的类别认（同 XTianqiSkills.owns）"""
    s = json.loads((MODE / "tianqi_data/skill_rework.json").read_text(encoding="utf8"))
    kinds = collections.defaultdict(list)
    for k in s.get("gear", {}):
        if ":" in k:
            kinds[int(k.split(":")[1])].append(k.split(":")[0])
    out = collections.defaultdict(list)

    def add(i, path):
        ks = kinds.get(i) or ["weapon", "armor"]
        for kd in ks if len(ks) == 1 else ["weapon", "armor"]:
            if path not in out[(kd, i)]:
                out[(kd, i)].append(path)

    def walk(o, path):
        if isinstance(o, dict):
            for k, v in o.items():
                m = re.fullmatch(r"e(\d+)", k)
                if m:
                    add(int(m[1]), "启封技能表 " + path)
                walk(v, path + "/" + k if path else k)
        elif isinstance(o, list):
            for v in o:
                walk(v, path)
        elif isinstance(o, str):
            m = re.fullmatch(r"e(\d+)", o) or re.fullmatch(r"(weapon|armor):(\d+)", o)
            if m and m.lastindex == 1:
                add(int(m[1]), "启封技能表 " + path)
            elif m and "启封技能表 " + path not in out[(m[1], int(m[2]))]:
                out[(m[1], int(m[2]))].append("启封技能表 " + path)

    walk({k: v for k, v in s.items() if k != "gear"}, "")
    return out


SAME = [("几率", "概率"), ("机率", "概率"), ("你的", ""), ("你", ""), ("敌人", "目标"), ("对方", "目标"), ("暴击伤害", "爆伤"), ("最终伤害", "伤害"), ("暴伤", "爆伤"), ("法力", "魔法"), ("能量", "TP"), ("攻击力", "物攻"),
        ("物理攻击", "物攻"), ("魔法攻击", "魔攻"), ("物防", "物抗"), ("魔防", "魔抗"), ("双防", "双抗"), ("收到", "受到"), ("恢复", "回复"), ("时时", "时"), ("雷电意外", "雷电以外"), ("任何", ""), ("所有", ""), ("都会", ""), ("必定命中", "必中"), ("下一次", "下次")]


def norm(t):
    """把原版的几种写法换成卡上的写法再比：*150%→×1.5、减伤 600→承伤每段 600、几率→概率……"""
    t = t.replace("％", "%").replace("＋", "+")
    t = re.sub(r"最大MP[,，]HP", "最大魔法、最大生命", t)
    for a, b in SAME:
        t = t.replace(a, b)
    t = re.sub(r"受到攻击的?(?:概率|率)", "仇恨", t)
    t = re.sub(r"[*xX×]\s*(-?\d+(?:\.\d+)?)%", lambda m: "×%g" % (float(m[1]) / 100), t)
    t = re.sub(r"(?:减伤|(?:受到的?)?伤害(?:降低|减少|-))\s*(\d{2,})(?![\d.]*%)", r"承伤每段\1", t)
    return re.sub(r"(\d)[wW](?![a-zA-Z])", r"\1万", t)


def clauses(line):
    t = norm(re.sub(r"\\lock\[1\]", "", line).strip())
    t = re.sub(r"^◆唯一\s*", "", t)
    t = re.sub(r"^(?:固有)?(?:特效|效果|符石)(?:（(?:常驻|唤醒)）)?\s*[：:]\s*", "", t)
    if "每级" not in t:
        t = t.replace("　", "，")
    return [c.strip() for c in re.split(r"[，,；;。（）()]|(?<=%)、", t) if bare(c)]


def close(c, tbare):
    """措辞改过的句子：汉字两两相连，有一半以上还在卡上"""
    zh = "".join(re.findall(r"[\u4e00-\u9fff]", c))
    two = [zh[i:i + 2] for i in range(len(zh) - 1)]
    return not two or sum(x in tbare for x in two) * 2 >= len(two)


def said(c, text, tnums, tbare):
    """这一小句在卡上写着吗：数全在、话里有两个字以上对得上；没数的整句都在"""
    b = bare(c)
    if b in tbare:
        return True
    q = re.search(r"[“'](.+?)[”']", c)
    if q and not nums(c) and bare(q[1]) in tbare:   # 「获得'X'效果」：卡上有 X 那行
        return True
    n = nums(re.sub(r"\d+\s*[-～~、]\s*\d+(?=\s*(?:级|技))", "", c))
    if not n or not n <= tnums:
        return False
    zh = re.findall(r"[\u4e00-\u9fff]", c)
    return sum(1 for a, d in zip(zh, zh[1:]) if a + d in tbare) >= 1


TUNE_ORDER = (
    "D189", "D200", "D198", "D208", "D209", "D287", "T644", "T643", "T645", "T783",
    "T771", "T838A", "T838B", "T863", "T874", "T865", "T870", "T870F", "T871", "T899", "T935", "T941", "T952", "T1023",
)


def _iter_rework(data, sec):
    """按 XTianqiSkills.data() 同顺序叠加顶层与 tune 补丁（保证与运行时 XDB.rec 一致）"""
    if isinstance(data.get(sec), dict):
        yield data[sec]
    tune = data.get("tune")
    if isinstance(tune, dict):
        for tk in TUNE_ORDER:
            sub = tune.get(tk, {}).get(sec)
            if isinstance(sub, dict):
                yield sub


def load_skills():
    """合并 skill_rework.json["skills"]（含 tune）后的技能表（与运行时 XDB.rec("Skills", id) 一致）"""
    skills = {r["id"]: dict(r) for r in load("Skills") if r}
    raw = json.loads((MODE / "tianqi_data/skill_rework.json").read_text(encoding="utf8"))
    for rw in _iter_rework(raw, "skills"):
        for sid_s, sp in rw.items():
            if not sid_s.isdigit():
                continue
            sid = int(sid_s)
            if sid not in skills:
                continue
            r = dict(skills[sid])
            note = str(r.get("note", ""))
            for pat in sp.get("note_remove", []):
                note = re.sub(r"<" + pat + r"[^>]*>", "", note, flags=re.I)
            for sub in sp.get("note_sub", []):
                if len(sub) == 2:
                    note = re.sub(sub[0], sub[1], note, flags=re.I)
            note += str(sp.get("note_add", ""))
            r["note"] = note
            if "name" in sp:
                r["name"] = sp["name"]
            skills[sid] = r
    return skills


def load_states():
    """合并 skill_rework.json["states"]（含 tune）、general_books.json["states"] 与仙道·破虚（1223）后的状态表（与运行时 XDB.rec("States", id) 一致）"""
    states = {r["id"]: dict(r) for r in load("States") if r}
    for fn in ("skill_rework.json", "general_books.json"):
        p = MODE / "tianqi_data" / fn
        if not p.exists():
            continue
        raw = json.loads(p.read_text(encoding="utf8"))
        for rw in _iter_rework(raw, "states"):
            for sid_s, sp in rw.items():
                if not sid_s.isdigit():
                    continue
                sid = int(sid_s)
                if sid not in states:
                    continue
                r = dict(states[sid])
                note = str(r.get("note", ""))
                for pat in sp.get("note_remove", []):
                    note = re.sub(r"<" + pat + r"[^>]*>", "", note, flags=re.I)
                for sub in sp.get("note_sub", []):
                    if len(sub) == 2:
                        note = re.sub(sub[0], sub[1], note, flags=re.I | re.S)
                note += str(sp.get("note_add", ""))
                r["note"] = note
                if "name" in sp:
                    r["name"] = sp["name"]
                if "traits" in sp:
                    r["traits"] = sp["traits"]
                if "turns" in sp:
                    r["minTurns"] = int(sp["turns"])
                    r["maxTurns"] = int(sp["turns"])
                    if int(r.get("autoRemovalTiming", 0)) == 0 and "auto" not in sp:
                        r["autoRemovalTiming"] = 2
                if "auto" in sp:
                    r["autoRemovalTiming"] = int(sp["auto"])
                if "battle_end" in sp:
                    r["removeAtBattleEnd"] = bool(sp["battle_end"])
                if "effects_remove" in sp:
                    r["effects"] = []
                if "dot" in sp:
                    r["dot"] = sp["dot"]
                if "state_note" in sp:
                    r["_tq_state_note"] = str(sp["state_note"])
                states[sid] = r
    # 仙道·破虚（State 1223）：XTianqiGear.xiandao_state_rec 改写
    if 1223 in states:
        r1223 = dict(states[1223])
        r1223["name"] = "仙道·破虚"
        r1223["traits"] = []
        r1223["autoRemovalTiming"] = 0
        r1223["removeAtBattleEnd"] = True
        r1223["note"] = re.sub(r"(?i)<passiveHarmRi[^>]*>", "", str(r1223.get("note", ""))) + "\n<Permanent>"
        r1223["_tq_state_note"] = "前 3 回合伤害 +20%、爆伤 +25%；第 4 回合起转为常驻伤害 +8%"
        states[1223] = r1223
    return states


def xpower_state_params(note):
    """与实战 XPower.state_params(state) 完全同口径解析 <G_ShuXing>（core/power.gd:209）"""
    out = [0] * 8
    on = False
    line_re = re.compile(r"(.*) = ([\+\-]\d+)")
    table = [
        (["MHP", "MAXHP", "MAX HP", "HP"], 0), (["MMP", "MAXMP", "MAX MP", "MP"], 1),
        (["ATK", "ATTACK"], 2), (["DEF", "DEFENSE"], 3),
        (["MAT", "MAGIC ATTACK", "M.ATTACK", "INT"], 4), (["MDF", "MAGIC DEFENSE", "M.DEFENSE", "RES"], 5),
        (["AGI", "AGILITY", "SPD"], 6), (["LUK"], 7), (["ALL"], 8),
    ]
    for line in str(note).split("\n"):
        if re.search(r"(?i)<G_ShuXing>", line):
            on = True
        elif re.search(r"(?i)</G_ShuXing>", line):
            on = False
        elif on:
            m = line_re.search(line)
            if m:
                k = m.group(1).upper().strip()
                idx = next((i for ks, i in table if k in ks), -1)
                if idx == 8:
                    for j in range(8):
                        out[j] += int(m.group(2))
                elif idx >= 0:
                    out[idx] += int(m.group(2))
    return out


LEGACY_APLUS_STATES = {244, 690, 764, 805, 652}


# 我方挂给敌人的元素承伤实战读不读：跟着代码里的开关走（T943；XTianqiElements.FOE_STATE_ELEM）
ENEMY_ELEM_OFF = re.search(r"static var FOE_STATE_ELEM := true", (MODE / "core/tianqi_elements.gd").read_text(encoding="utf8")) is None


def state_is_elem_rate_only(rec):
    """状态是否仅靠特性 11（元素承伤）生效（用于敌方元素承伤不生效时的判断，含 ST 1409 龙虎）"""
    if not rec:
        return False
    traits = rec.get("traits") or []
    has_11 = False
    for tr in traits:
        if int(tr.get("code", 0)) == 11:
            if abs(float(tr.get("value", 1.0)) - 1.0) > 1e-9:
                has_11 = True
        else:
            return False
    if not has_11 or int(rec.get("restriction", 0)) > 0 or rec.get("dot"):
        return False
    for e in (rec.get("effects") or []):
        if isinstance(e, dict) and e.get("op") not in ("noop", "syntax_error", "costume_image", "costume_restore", "costume_form_remove"):
            return False
    note = str(rec.get("note", ""))
    if any(x != 0 for x in xpower_state_params(note)):
        return False
    if re.search(r"<(?:DoT Formula|Regen Formula|Element Amplify|SkillCertainHit|Replace Attack|DBHPLSteal|passiveHarmRe\d+|DepassiveHarmRe\d+|passiveHarmRi|passiveCrHarmRi|SkillTypesDvup[ABC]|SkETypeHarmRi\d+|SkillCriPush|EnemyRaceBo\d+|SkillPass\d+|ConsumeReduce)", note, re.I):
        return False
    return True


def state_has_real_effect(rec, live_pool=None, to_enemy=False, enemy_elem_off=ENEMY_ELEM_OFF):
    """按实战数据判断一个状态是否真的有任何生效能力（不含空壳、不含损坏的 G_ShuXing、不含 T826 已清掉的再动、stop 停用倍率与启封不生效的敌方元素承伤）"""
    if not rec:
        return False
    sid = int(rec.get("id", 0))
    if to_enemy and enemy_elem_off and state_is_elem_rate_only(rec):
        return False
    if rec.get("_tq_state_note"):
        return True
    # 过滤掉 T826 已清理的 trait 61（再动）与敌方不生效的 trait 11（元素承伤）
    traits = [
        t for t in (rec.get("traits") or [])
        if not (sid in LEGACY_APLUS_STATES and int(t.get("code", 0)) == 61)
        and not (to_enemy and enemy_elem_off and int(t.get("code", 0)) == 11)
    ]
    if traits:
        return True
    if int(rec.get("restriction", 0)) > 0:
        return True
    if rec.get("dot"):
        return True
    live_row = (live_pool or {}).get(sid, {})
    effs = []
    for e in (rec.get("effects") or []):
        if not isinstance(e, dict):
            continue
        op = e.get("op")
        if op in ("noop", "syntax_error", "costume_image", "costume_restore", "costume_form_remove"):
            continue
        if op == "mul" and e.get("phase") == "confirm" and float(e.get("k", 1.0)) > 1.0 and live_row.get("action") == "stop":
            continue
        effs.append(e)
    if effs:
        return True
    note = str(rec.get("note", ""))
    if any(x != 0 for x in xpower_state_params(note)):
        return True
    if re.search(r"<(?:DoT Formula|Regen Formula|Element Amplify|SkillCertainHit|Replace Attack|DBHPLSteal|passiveHarmRe\d+|DepassiveHarmRe\d+|passiveHarmRi|passiveCrHarmRi|SkillTypesDvup[ABC]|SkETypeHarmRi\d+|SkillCriPush|EnemyRaceBo\d+|SkillPass\d+|ConsumeReduce)", note, re.I):
        return True
    return False


def fmt_num(v):
    v = round(v + (1e-9 if v >= 0 else -1e-9), 2)
    s = ("%.2f" % v).rstrip("0").rstrip(".")
    head, _, tail = s.partition(".")
    return "{:,}".format(int(head)) + ("." + tail if tail else "")


def check_state_details(k, v, card, states, abs_sx, abs_dot, abs_ref, abs_rule, split_caps, live_pool, combat_rules, put):
    """通道五：对装备挂上的每个状态逐项核对「六维、增伤/爆伤（含 self 封顶）、承伤/减伤（含我方相加与敌方屏蔽）、命中闪避/敌方暴击上限、回血封顶/首领掉血封顶、归池/停用（含停用禁写增伤）、再动清理、复活概率、吸血倍率、持续回合、效果程序、去重」"""
    note = v["note"]
    # 按不按「自己挂的」封顶读导出的 push_self（XTianqiGearCard.push_self_cap），跟卡面同一个判断
    push_pats = [
        ("StartPushState", False), ("StartWTPushState", False), ("StartAEPushState", True), ("StartRomActPushState", False),
        ("StartRomEmePushState", True), ("PushState", True), ("PushsubState", False), ("RecPushState", False),
    ]
    entries = []
    for tag, to_enemy in push_pats:
        for m in re.finditer(r"<%s(\d+):\s*(\d+)%%?>" % tag, note):
            entries.append((int(m.group(1)), bool(v["push_self"][tag]), to_enemy))
    for t in v["traits"]:
        if int(t["code"]) == 32 and not re.search(r"<PushState0*%d:" % int(t["dataId"]), note):
            entries.append((int(t["dataId"]), False, True))

    state_rows = [(a, b) for a, b in card["rows"] if a in ("开场", "命中", "治疗", "普攻命中", "暴击")]
    all_rows_txt = "\n".join(b for _, b in card["rows"])
    self_caps = split_caps.get("lines", {}).get("self", {})
    equip_bonus_cap = float(split_caps.get("lines", {}).get("equip", {}).get("bonus_pct", 10)) / 100.0
    actor_hrg_cap = float(split_caps.get("regen", {}).get("actor_pct", 10.0)) / 100.0
    boss_neg_hrg_cap = int(combat_rules.get("boss_neg_hrg_cap_pct", 5))
    cri_cfg = combat_rules.get("enemy_xparam_cap", {}).get("cri", {})
    enemy_max_cri = (max(cri_cfg.values()) / 100.0) if isinstance(cri_cfg, dict) and cri_cfg else -1.0
    p_names = ["最大生命|生命|全属性", "最大魔法|魔法|全属性", "物攻|双攻|六维|全属性", "物抗|双抗|六维|全属性", "魔攻|双攻|六维|全属性", "魔抗|双抗|六维|全属性", "敏捷|六维|全属性", "幸运|六维|全属性"]
    p_short = ["最大生命", "最大魔法", "物攻", "物抗", "魔攻", "魔抗", "敏捷", "幸运"]
    xp_pats = [
        r"命中", r"闪避|全闪避", r"暴击率", r"暴击闪避|避暴|全闪避",
        r"魔闪|魔法闪避|全闪避", r"反射", r"反击率?", r"生命|回生", r"魔法|回魔", r"TP|回气",
    ]
    # 先收集该装备上所有确实生效的状态（区分同名状态的不同目标，如 A:4321 自身「天破」有效、目标「天破」无效）
    def _norm_st_name(s):
        return bare(str(s).replace("不详", "不祥").replace("奥数", "奥术"))

    def _row_is_both(b):
        return b.startswith(("敌我全体", "敌我双方各")) or bool(re.match(r"^\d+%\s*概率敌我全体", b))

    def _row_is_enemy(b):
        return b.startswith(("敌方全体", "随机一名敌人", "目标附加", "目标下次暴击")) or bool(re.match(r"^\d+%\s*概率(?:敌方全体|随机一名敌人|目标附加|目标下次暴击)", b))

    def _dir_match(b, to_e):
        if _row_is_both(b):
            return True
        return _row_is_enemy(b) == to_e

    live_pairs = set()
    for sid0, _s0, _e0 in entries:
        st0 = states.get(sid0)
        if st0 and state_has_real_effect(st0, live_pool, to_enemy=_e0):
            live_pairs.add((_norm_st_name(v.get("state_names", {}).get(str(sid0), st0.get("name", ""))), _e0))

    # 逐行做 P2-2 防重复/防矛盾检查（每行独立检查，不把多行同名状态拼一起误报）
    for lbl_r, row_b in state_rows:
        if "首领最多" in row_b or "首领每回合至多" in row_b:  # 现行写法是「上限」
            put("miss", "状态行残留旧措辞", "应统一为「对首领每回合上限 5%」：「%s」" % row_b[:90])
        if row_b.count("对首领每回合上限") > 1:
            put("miss", "状态行封顶说明叠写两遍", "同一行出现多次「对首领每回合上限」：「%s」" % row_b[:90])
        bp = row_b.split("\u3000", 1)[1] if "\u3000" in row_b else (row_b.split("：", 1)[1] if "：" in row_b else "")
        if bp:
            if len(re.findall(r"(?:每段承伤|承伤每段)\s*[−-]\d", bp)) > 1:
                put("miss", "状态行每段承伤重复/矛盾", "同一行出现多次每段承伤：「%s」" % row_b[:90])
            parts_c = [p.strip() for p in re.split(r"[，；]", bp) if p.strip()]
            if len(parts_c) != len(set(parts_c)):
                put("miss", "状态行效果重复", "同一状态行出现重复片段：「%s」" % row_b[:90])

    for sid0, is_self, to_enemy in entries:
        st = states.get(sid0)
        if not st:
            continue
        nm = str(v.get("state_names", {}).get(str(sid0), st.get("name", ""))).strip() or str(st.get("name", "")).strip()
        if not nm or nm == "0":
            continue
        # 暴击挂钩转到真正的状态
        for e in (st.get("effects") or []):
            if isinstance(e, dict) and e.get("op") == "add_state" and e.get("criticalOnly"):
                st = states.get(int(e["id"]), {})
                nm = str(v.get("state_names", {}).get(str(e["id"]), st.get("name", ""))).strip() or str(st.get("name", "")).strip()
                if not is_self:
                    is_self = False
                    to_enemy = True
                break
        if not st or not nm or nm == "0":
            continue
        sid = int(st["id"])
        st_note = str(st.get("note", ""))
        nm_key = _norm_st_name(nm)

        # 损坏的 <G_ShuXing>、T826 已清再动、或启封不生效的敌方纯元素承伤：不许写上卡（按目标方向区分，防同名自身/目标互扰）
        if not state_has_real_effect(st, live_pool, to_enemy=to_enemy):
            if (nm_key, to_enemy) not in live_pairs:
                bad_rows = [b for _, b in state_rows if nm_key and nm_key in _norm_st_name(b) and _dir_match(b, to_enemy)]
                if bad_rows:
                    why_dead = "启封敌人元素弱抗按本层牌组结算，状态元素承伤不生效，不应上卡" if (ENEMY_ELEM_OFF and to_enemy and state_is_elem_rate_only(st)) else "状态无真实生效能力（空壳、损坏 <G_ShuXing> 或 T826 已清再动），不应上卡"
                    put("miss", "状态 %d「%s」" % (sid, nm), "%s：「%s」" % (why_dead, bad_rows[0][:80]))
            continue

        # 找到该状态对应的卡面行（优先按目标方向匹配，避免 A:4321/W:1843 同名或双行混淆）
        matched_rows = [b for _, b in state_rows if ((nm_key and nm_key in _norm_st_name(b)) or (sid == 1450 and "「智识」" in b) or (nm.isdigit() and b.strip())) and _dir_match(b, to_enemy)]
        if not matched_rows:
            matched_rows = [b for _, b in state_rows if (nm_key and nm_key in _norm_st_name(b)) or (sid == 1450 and "「智识」" in b) or (nm.isdigit() and b.strip())]
        # 若为 state_loose 复杂程序保留原句，或与同装备复杂程序状态共句（如 A:4977 神秘1..6、A:4980 巡猎1..10），检查附加行存在即可
        effs_real = [e for e in (st.get("effects") or []) if isinstance(e, dict) and e.get("op") not in ("noop", "syntax_error", "costume_image", "costume_restore", "costume_form_remove")]
        has_complex = sid != 1450 and any(e.get("op") in ("value_program", "value_steps", "effect_program", "gain_resource", "gain_steps", "user_param_damage", "param_add") for e in effs_real)
        if (has_complex or v.get("state_loose")) and not matched_rows:
            if any(a == "附加" and b.strip() for a, b in card["rows"]):
                continue
            put("miss", "状态程序 %d「%s」" % (sid, nm), "状态含复杂效果程序，卡面缺少对应说明行")
            continue

        # 效果程序通道（P2-6）：必须有实质效果内容，不能只留状态名
        if effs_real and not matched_rows:
            put("miss", "状态效果程序 %d「%s」" % (sid, nm), "状态含生效 effects 程序，卡面未写出对应状态行")
            continue
        row_txt = "；".join(matched_rows)
        if not row_txt:
            if not (str(sid) in v.get("state_loose", []) and all_rows_txt):
                put("miss", "状态 %d「%s」" % (sid, nm), "状态有真实效果但卡面未写出")
            continue
        # 若只留了状态名和回合数（例如「自身「智识 1」，整场战斗」），不含任何效果正文，判漏写（状态名本身即效果如「无法行动」除外）
        body_part = "；".join(
            (r.split("\u3000", 1)[1] if "\u3000" in r else (r.split("：", 1)[1] if "：" in r else ""))
            for r in matched_rows
        ).strip("； ")
        if not body_part and nm not in ("无法行动", "会攻击队友", "自动攻击敌人", "自动攻击任意目标"):
            put("miss", "状态 %d「%s」" % (sid, nm), "卡面只写了状态名未写任何效果：%s" % row_txt)
            continue

        # 若为 skill_rework / 仙道破虚 手写 state_note，核对持续回合后结束
        if not st.get("_tq_state_note"):
            # 1) 状态六维：<G_ShuXing>（与 XPower.state_params + XTianqiBase.shuxing_value 同口径）
            gsx = xpower_state_params(st_note)
            e_sx = abs_sx.get(sid, {})
            new_sx = e_sx.get("new", {})
            mode_sx = str(new_sx.get("mode", ""))
            orig_sx = e_sx.get("orig")
            pa_sx = new_sx.get("pct")
            t21 = collections.Counter()
            for tr in st.get("traits", []):
                if int(tr["code"]) == 21:
                    t21[int(tr["dataId"])] += float(tr["value"]) - 1.0

            def with_t21(i, pv):  # 特性 21 的同一项跟换算出来的百分比相乘，卡面合写一个数
                return ((1.0 + pv / 100.0) * (1.0 + t21.pop(i, 0.0)) - 1.0) * 100.0

            for i in range(8):
                raw_v = float(gsx[i])
                if raw_v == 0.0:
                    continue
                if mode_sx == "raw":
                    want_s = fmt_num(abs(raw_v))
                elif isinstance(orig_sx, list) and len(orig_sx) == 8 and isinstance(pa_sx, list) and len(pa_sx) == 8 and float(orig_sx[i]) == raw_v:
                    pv = float(pa_sx[i])
                    if pv == 0.0:
                        continue
                    raw_v = pv = with_t21(i, pv)
                    want_s = fmt_num(abs(pv)) + "%"
                elif len(abs_ref) == 8 and abs_ref[i] > 0:
                    # T946：表里没有或原数对不上的，六维按 base.shuxing_rule 现算（同 XTianqiBase.shuxing_calc），生命、魔法照参考值
                    q = abs(raw_v) / abs_ref[i] * 100.0
                    low = 1
                    if i >= 2 and abs_rule:
                        r = abs_rule
                        q = abs(raw_v) / r["ref"] * 100.0
                        if q > r["knee"]:
                            q = min(r["cap"], r["knee"] + (q - r["knee"]) * (r["cap"] - r["knee"]) / (r["full"] / r["ref"] * 100.0 - r["knee"]))
                        low = 1 if new_sx.get("food") else r["min"]
                    pv = max(low, int(q + 0.5)) * (1 if raw_v > 0 else -1)
                    raw_v = pv = with_t21(i, pv)
                    want_s = fmt_num(abs(pv)) + "%"
                else:
                    want_s = fmt_num(abs(raw_v))
                sgn = r"\+" if raw_v > 0 else r"[−-]"
                if not re.search(r"(?:%s)\s*%s%s" % (p_names[i], sgn, re.escape(want_s)), body_part):
                    put("miss", "状态 %d「%s」六维 %s" % (sid, nm, p_short[i]), "实战应为 %s%s，卡面为「%s」" % ("+" if raw_v > 0 else "−", want_s, body_part[:80]))

            # 1b) Trait 21 属性倍率（上面已经合写的不再查）
            for i, dv in t21.items():
                if abs(dv) > 1e-9:
                    want_s = fmt_num(abs(dv) * 100.0) + "%"
                    sgn = r"\+" if dv > 0 else r"[−-]"
                    if not re.search(r"(?:%s)\s*%s%s" % (p_names[i], sgn, re.escape(want_s)), body_part):
                        put("miss", "状态 %d「%s」特性21 %s" % (sid, nm, p_short[i]), "实战应为 %s%s，卡面为「%s」" % ("+" if dv > 0 else "−", want_s, body_part[:80]))

            # 2) 增伤 / 爆伤 / 元素增幅 / 技能增伤（自身状态按 self 线封顶）
            def cap_self(field, val):
                if not is_self or val <= 0:
                    return val
                c = self_caps.get(field)
                return min(val, c / 100.0) if c is not None else val

            bonus = sum(float(m) for m in re.findall(r"(?i)<passiveHarmRi:(-?[\d.]+)%?>", st_note)) / 100.0
            if abs(bonus) > 1e-9:
                bv = cap_self("bonus_pct", bonus)
                sgn = r"\+" if bv > 0 else r"[−-]"
                want_s = fmt_num(abs(bv) * 100.0) + "%"
                if not re.search(r"(?:所有伤害|伤害)\s*%s%s" % (sgn, re.escape(want_s)), body_part):
                    put("miss", "状态 %d「%s」增伤" % (sid, nm), "实战应为 %s%s（self_cap=%s），卡面为「%s」" % ("+" if bv > 0 else "−", want_s, is_self, body_part[:80]))

            crit = sum(float(m) for m in re.findall(r"(?i)<passiveCrHarmRi:(-?[\d.]+)%?>", st_note)) / 100.0
            if abs(crit) > 1e-9:
                cv = cap_self("crit_pct", crit)
                sgn = r"\+" if cv > 0 else r"[−-]"
                want_s = fmt_num(abs(cv) * 100.0) + "%"
                if not re.search(r"爆伤\s*%s%s" % (sgn, re.escape(want_s)), body_part):
                    put("miss", "状态 %d「%s」爆伤" % (sid, nm), "实战应为 %s%s（self_cap=%s），卡面为「%s」" % ("+" if cv > 0 else "−", want_s, is_self, body_part[:80]))

            el_amp = collections.Counter()
            for eid_s, val_s in re.findall(r"(?i)<Element Amplify\s+(\d+)\s*:\s*([+-]?[\d.]+)%?>", st_note):
                el_amp[int(eid_s)] += float(val_s) / 100.0
            for eid, ev in el_amp.items():
                if abs(ev) > 1e-9 and eid in EL:
                    ev2 = ev if eid == 10 else cap_self("element_pct", ev)
                    sgn = r"\+" if ev2 > 0 else r"[−-]"
                    want_s = fmt_num(abs(ev2) * 100.0) + "%"
                    ep = "治疗" if eid == 10 else "(?:%s|全系)" % EL[eid]
                    if not re.search(r"%s[^，；]*%s%s" % (ep, sgn, re.escape(want_s)), body_part):
                        put("miss", "状态 %d「%s」元素增伤 %s" % (sid, nm, EL[eid]), "实战应为 %s%s（self_cap=%s），卡面为「%s」" % ("+" if ev2 > 0 else "−", want_s, is_self, body_part[:80]))

            # 3) 承伤 / 减伤（passiveHarmRe、Trait 11 敌方屏蔽 & 我方相加）
            flat = collections.Counter()
            for eid_s, val_s in re.findall(r"<passiveHarmRe(\d+):\s*([\d.]+)>", st_note):
                flat[int(eid_s)] += float(val_s)
            if flat:
                vals = set(flat.values())
                if len(flat) >= 8 and len(vals) == 1:
                    want_s = fmt_num(next(iter(vals)))
                    if not re.search(r"每段承伤\s*[−-]%s" % re.escape(want_s), body_part):
                        put("miss", "状态 %d「%s」每段承伤" % (sid, nm), "实战应为 −%s，卡面为「%s」" % (want_s, body_part[:80]))

            # 通道 5d（P2-11 & P3-8）：Trait 11 元素承伤（敌我两边都按相加核对；FOE_STATE_ELEM 关着时敌方禁写）
            t11_add = collections.Counter()
            for tr in st.get("traits", []):
                if int(tr["code"]) == 11:
                    eid = int(tr["dataId"])
                    if eid in EL and EL[eid] != "治疗":
                        t11_add[eid] += float(tr["value"]) - 1.0
            t11_add = {e: dv for e, dv in t11_add.items() if abs(dv) > 1e-9}
            if t11_add:
                side = "敌方" if to_enemy else "我方"
                if to_enemy and ENEMY_ELEM_OFF:
                    if re.search(r"(?:所有元素|物理|火焰|寒冰|大地|雷电|自然|奥术|神圣|黑暗)承伤|受到的.{0,4}伤害\s*[+−-]", body_part):
                        put("miss", "状态 %d「%s」敌方元素承伤" % (sid, nm), "启封敌方状态元素承伤不生效，不应写上卡：「%s」" % body_part[:80])
                else:
                    if len(t11_add) >= 9 and len({round(v0, 6) for v0 in t11_add.values()}) == 1:
                        dv0 = next(iter(t11_add.values()))
                        sgn = r"\+" if dv0 > 0 else r"[−-]"
                        want_s = fmt_num(abs(dv0) * 100.0) + "%"
                        if not re.search(r"所有元素承伤\s*%s%s" % (sgn, re.escape(want_s)), body_part):
                            put("miss", "状态 %d「%s」%s元素承伤" % (sid, nm, side), "状态元素承伤相加应为「所有元素承伤 %s%s」，卡面为「%s」" % ("+" if dv0 > 0 else "−", want_s, body_part[:80]))
                    else:
                        for eid, dv in t11_add.items():
                            sgn = r"\+" if dv > 0 else r"[−-]"
                            want_s = fmt_num(abs(dv) * 100.0) + "%"
                            if not re.search(r"(?:(?:%s|所有元素)承伤|受到的%s伤害)\s*%s%s" % (EL[eid], EL[eid], sgn, re.escape(want_s)), body_part):
                                put("miss", "状态 %d「%s」%s元素承伤 %s" % (sid, nm, side, EL[eid]), "状态元素承伤相加应为 %s%s，卡面为「%s」" % ("+" if dv > 0 else "−", want_s, body_part[:80]))

            # 4) 命中/闪避/暴击(含敌方上限 P3-9)/暴击闪避/魔闪/反射/反击/回复(含回血封顶 P2-9 & 首领掉血封顶 P3-7)
            x22 = collections.Counter()
            for tr in st.get("traits", []):
                if int(tr["code"]) == 22:
                    x22[int(tr["dataId"])] += float(tr["value"])
            for xi, xv in x22.items():
                if abs(xv) > 1e-9 and xi < len(xp_pats):
                    if xi == 2 and to_enemy and enemy_max_cri >= 0 and xv > enemy_max_cri + 1e-6:
                        if "暴击率提高到上限" not in body_part or re.search(r"暴击率\s*\+\d", body_part):
                            put("miss", "状态 %d「%s」敌方暴击上限" % (sid, nm), "超过敌方暴击上限应写「暴击率提高到上限」，卡面为「%s」" % body_part[:80])
                        continue
                    eff_xv = min(xv, actor_hrg_cap) if (xi == 7 and xv > 0) else xv
                    want_s = fmt_num(abs(eff_xv) * 100.0) + ("" if xi == 9 else "%")
                    if xi in (7, 8):
                        pat_x = r"(?:回复|损失)%s\s*%s" % ("生命" if xi == 7 else "魔法", re.escape(want_s))
                    elif xi == 9:
                        pat_x = r"(?:回复|损失)\s*%s\s*TP" % re.escape(want_s)
                    else:
                        sgn = r"\+" if eff_xv > 0 else r"[−-]"
                        pat_x = r"(?:%s)\s*%s%s" % (xp_pats[xi], sgn, re.escape(want_s))
                    if not re.search(pat_x, body_part):
                        put("miss", "状态 %d「%s」特性22·%d" % (sid, nm, xi), "实战应为 %s%s，卡面为「%s」" % ("+" if eff_xv > 0 else "−", want_s, body_part[:80]))
                    if xi == 7 and xv < 0 and to_enemy and boss_neg_hrg_cap > 0:
                        want_boss = "对首领每回合上限 %d%%" % boss_neg_hrg_cap
                        if want_boss not in body_part:
                            put("miss", "状态 %d「%s」首领掉血封顶" % (sid, nm), "应注明「%s」，卡面为「%s」" % (want_boss, body_part[:80]))

            # 通道 5e（P3-10）：状态吸血倍率 <DBHPLSteal: N%>
            steal_vals = [float(m) / 100.0 for m in re.findall(r"(?i)<DBHPLSteal:\s*([+-]?[\d.]+)%>", st_note)]
            if steal_vals:
                steal_v = 1.0
                for sv in steal_vals:
                    steal_v *= sv
                if abs(steal_v - 1.0) > 1e-9:
                    want_st = "吸血 ×%s" % fmt_num(steal_v)
                    if want_st not in body_part:
                        put("miss", "状态 %d「%s」吸血倍率" % (sid, nm), "应写「%s」，卡面为「%s」" % (want_st, body_part[:80]))

            # 通道 5a（P2-7）：状态确认阶段 mul 归池／停用逐项核对（含 stop 禁写虚假增伤）
            live_row = live_pool.get(sid, {})
            for e in effs_real:
                if e.get("op") == "mul" and e.get("phase") == "confirm" and float(e.get("k", 1.0)) > 1.0:
                    if live_row:
                        if re.search(r"造成伤害结果\s*×", body_part):
                            put("miss", "状态 %d「%s」归池/停用" % (sid, nm), "启封已归池或停用，不应写「造成伤害结果 ×k」：「%s」" % body_part[:80])
                        if live_row.get("action") == "pool":
                            add_v = float(int(live_row.get("add", 0))) / 100.0
                            if live_row.get("cap") == "nine":
                                add_v = min(add_v, equip_bonus_cap)
                            want_s = fmt_num(add_v * 100.0) + "%"
                            if not re.search(r"(?:所有伤害|伤害)\s*\+%s" % re.escape(want_s), body_part):
                                put("miss", "状态 %d「%s」归池增伤" % (sid, nm), "归池后实战应为「伤害 +%s」，卡面为「%s」" % (want_s, body_part[:80]))
                        elif live_row.get("action") == "stop" and abs(bonus) < 1e-9:
                            if re.search(r"(?:所有)?伤害\s*\+\d", body_part):
                                put("miss", "状态 %d「%s」停用禁写增伤" % (sid, nm), "启封已停用该结算倍率，不应写增伤：「%s」" % body_part[:80])
                    else:
                        want_k = fmt_num(float(e["k"]))
                        if not re.search(r"造成伤害结果\s*×%s" % re.escape(want_k), body_part):
                            put("miss", "状态 %d「%s」确认倍率" % (sid, nm), "实战应为「造成伤害结果 ×%s」，卡面为「%s」" % (want_k, body_part[:80]))
                elif e.get("op") == "revive":
                    cond_r = e["cond"] if isinstance(e.get("cond"), dict) else {}
                    below = float(cond_r.get("below", 0.0))
                    if cond_r.get("kind") == "down_each" and "above" in cond_r:  # 掷出大于 above 才复活；hp_zero_variable 的 above 是变量门槛
                        below = 1.0 - float(cond_r["above"])
                    if 0.0 < below < 1.0:
                        want_p = fmt_num(below * 100.0) + "%"
                        if not re.search(r"%s\s*概率复活" % re.escape(want_p), body_part):
                            put("miss", "状态 %d「%s」复活概率" % (sid, nm), "实战复活概率为 %s，卡面为「%s」" % (want_p, body_part[:80]))

            # 通道 5b（P2-8）：再动清理 T826 核对（LEGACY_APLUS_STATES 不许写再动；其余合法再动必须写对数）
            if sid in LEGACY_APLUS_STATES:
                if "再动" in body_part:
                    put("miss", "状态 %d「%s」再动已清理" % (sid, nm), "T826 已清掉该状态再动，卡面不应写「再动」：「%s」" % body_part[:80])
            else:
                act_v = sum(float(tr["value"]) for tr in st.get("traits", []) if int(tr["code"]) == 61 and int(tr.get("dataId", 0)) == 0)
                if abs(act_v) > 1e-9:
                    want_a = fmt_num(abs(act_v) * 100.0) + "%"
                    if not re.search(r"再动\s*\+%s" % re.escape(want_a), body_part):
                        put("miss", "状态 %d「%s」再动" % (sid, nm), "实战应为「再动 +%s」，卡面为「%s」" % (want_a, body_part[:80]))

        # T944：真受首领每回合 5% 封顶的敌方持续扣血状态（负 hrg 或 life-based DoT，无论是否走 _tq_state_note），都必须注明「对首领每回合上限 5%」
        if to_enemy and boss_neg_hrg_cap > 0:
            neg_hrg_sum = sum(float(tr["value"]) for tr in st.get("traits", []) if int(tr["code"]) == 22 and int(tr["dataId"]) == 7)
            is_neg_hrg = neg_hrg_sum < -1e-9
            dot_rec = st.get("dot")
            is_life_dot = False
            if isinstance(dot_rec, dict) and not dot_rec.get("healing") and dot_rec.get("kind") not in ("unresolved", "tianqi", "damagedot"):
                e_dt = abs_dot.get(sid, {})
                if e_dt and str(e_dt.get("new", {}).get("mode", "")) != "raw" and str(e_dt.get("new", {}).get("pct_of", "mhp")) == "mhp":
                    is_life_dot = True
                elif re.search(r"\bb\.(?:hp|mhp|hp_rate)\b", st_note):
                    is_life_dot = True
            if is_neg_hrg or is_life_dot:
                want_boss = "对首领每回合上限 %d%%" % boss_neg_hrg_cap
                if want_boss not in body_part:
                    put("miss", "状态 %d「%s」首领掉血封顶" % (sid, nm), "应注明「%s」，卡面为「%s」" % (want_boss, body_part[:80]))

        # 5) 持续回合核对（P2-5）
        auto = int(st.get("autoRemovalTiming", 0))
        min_t = int(st.get("minTurns", 0))
        max_t = int(st.get("maxTurns", 0))
        is_perm = "<permanent>" in st_note.lower()
        end_battle = bool(st.get("removeAtBattleEnd", False))
        if auto > 0 and max_t > 0 and not is_perm:
            want_turn = "%d 回合" % min_t if min_t == max_t else "%d～%d 回合" % (min_t, max_t)
            if want_turn not in row_txt and not re.search(r"前\s*\d+\s*回合", row_txt):
                put("miss", "状态 %d「%s」持续回合" % (sid, nm), "应写「%s」，卡面为「%s」" % (want_turn, row_txt[:80]))
        elif end_battle:
            if "整场战斗" not in row_txt and "战斗结束" not in row_txt and "本场战斗" not in row_txt:
                put("miss", "状态 %d「%s」持续回合" % (sid, nm), "应写「整场战斗」，卡面为「%s」" % row_txt[:80])


# 全库玩家可见卡面允许的合法英文词（术语/罗马数字/品级/合法角色或枪械名）
ALLOWED_ASCII = {
    "TP", "HP", "MP", "MP99", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X",
    "EX", "MAX", "S", "A", "B", "C", "D", "SSR", "SP", "Lv", "LV", "BOSS", "Boss", "CD",
    "5t5", "t5", "AK", "AK47", "M16", "RPG", "MP5", "AWM", "USP", "UMP", "SVD", "P90", "PP",
    "NPC", "GM", "VIP", "MVP", "KO", "OK", "VS", "No", "NO", "K", "M", "G", "T", "E", "F", "R", "W", "Q", "Z", "O", "L", "N", "P",
}


def scan_code_leaks(d, put):
    """通道六（P2-4）：全库扫描卡面玩家可见文字，出现原始代码、公式变量、未替换占位或非法英文标识符就红"""
    code_re = re.compile(
        r"\b(?:a|b|user|target|Math)\.[a-zA-Z_]\w*"
        r"|\b(?:mhp|mmp|atk|mat|def|mdf|agi|luk|atkt)\s*="
        r"|\{[^{}]*\}"
        r"|%[sd]"
        r"|\\[a-zA-Z]+\["
        r"|<[^<>\n]{2,40}>"
    )
    word_re = re.compile(r"[a-zA-Z_][a-zA-Z0-9_]*")
    for k, v in d.items():
        card = v.get("card")
        if not card:
            continue
        nm = v["name"]
        texts = []
        for sec in ("cells", "nums", "rows", "suits", "affix"):
            for a, b in card.get(sec, []):
                texts.append((sec, str(a) + " " + str(b)))
        if card.get("sub"):
            texts.append(("sub", str(card["sub"])))
        for dt in card.get("detail", []):
            texts.append(("detail", str(dt)))
        desc_s = str(card.get("desc", ""))
        if desc_s:
            m_d = code_re.search(desc_s)
            if m_d:
                put("miss", "背景文案泄露原始代码/变量/占位", "命中 %r：「%s」" % (m_d.group(0), desc_s[:80]), k, nm)
        for sec, s in texts:
            m = code_re.search(s)
            if m:
                put("miss", "卡面泄露原始代码/变量/占位（%s）" % sec, "命中 %r：「%s」" % (m.group(0), s[:80]), k, nm)
                continue
            for wm in word_re.finditer(s):
                w = wm.group(0)
                if w in ALLOWED_ASCII:
                    continue
                # 允许专有装备/状态/角色名自带的英文串（如「深V」「X-」「A级」已被白名单涵盖，其余中文夹带字母如「物攻t」必红）
                if w in nm:
                    continue
                put("miss", "卡面出现非法英文标识符（%s）" % sec, "命中 %r：「%s」" % (w, s[:80]), k, nm)
                break


def check(d):
    judge = json.loads(JUDGE.read_text(encoding="utf8")) if JUDGE.exists() else {}
    ref = refs()
    skills = load_skills()
    states = load_states()
    abs_data = json.loads((MODE / "tianqi_data/abs_rescale.json").read_text(encoding="utf8"))
    abs_sx = {int(e["id"]): e for e in abs_data.get("entries", []) if e.get("kind") == "state_shuxing"}
    abs_dot = {int(e["id"]): e for e in abs_data.get("entries", []) if e.get("kind") == "state_dot"}
    ref_d = abs_data.get("base", {}).get("shuxing_ref", {})
    abs_ref = [float(ref_d.get(sk, 0.0)) for sk in ("mhp", "mmp", "atk", "def", "mat", "mdf", "agi", "luk")]
    abs_rule = abs_data.get("base", {}).get("shuxing_rule", {})
    dl_data = json.loads((MODE / "tianqi_data/damage_ledger.json").read_text(encoding="utf8"))
    split_caps = dl_data["split_caps"]
    live_pool = {int(e["id"]): e for e in dl_data.get("state_confirm_class", {}).get("pool", [])}
    bt_data = json.loads((MODE / "tianqi_data/balance_table.json").read_text(encoding="utf8"))
    combat_rules = bt_data.get("combat_rules", {})
    steal_scale = 6.0 / (float(combat_rules.get("enemy_hp_pct", 40)) / 100.0)  # 同 XTianqiNoX6.steal_mult = 1 / (1/6 * enemy_hp_pct/100)
    raw_w, raw_a = load("Weapons"), load("Armors")
    res = {"on": [], "none": [], "miss": [], "open": []}
    for k, v in d.items():
        if not v["card"]:
            continue
        nm = v["name"]
        put = lambda kind, what, why: res[kind].append((k, nm, what, why))
        card = v["card"]
        text = "\n".join([a + " " + b for q in ("cells", "nums", "rows", "suits", "affix") for a, b in card[q]] + [card["desc"], card.get("sub", "")] + card["detail"])
        text = norm(text)
        tn, tb = nums(text), bare(text)
        v["fixed"] = v.get("fixed", [])
        v["card_custom"] = not v.get("custom", True)

        def zero(code, i, base, v=v):   # 几条特性加起来正好抵消
            xs = [t["value"] for t in v["traits"] if t["code"] == code and t["dataId"] == i]
            tot = sum(xs) if base == 0 else __import__("math").prod(xs)
            return abs(tot - base) < 1e-9
        v["zero"] = zero
        v["amp0"] = lambda e, v=v: not v["yep"].get("elementAmplify", {}).get(str(e)) and not v["yep"].get("elementAmplifyN", {}).get(str(e))   # 实战视图里这一系已经是 0
        # 通道五：状态六维、增伤/封顶、承伤(含敌方屏蔽/我方相加)、命中闪避(含敌方暴击上限)、回血/首领掉血封顶、归池/停用、再动清理、复活概率、吸血倍率、持续回合、效果程序逐项比对
        check_state_details(k, v, card, states, abs_sx, abs_dot, abs_ref, abs_rule, split_caps, live_pool, combat_rules, put)
        # 通道 5f（P2-12）：换普攻招式自带 <HP Life Steal> 按启封实算倍率核对（如 W:466 30% -> 450%）
        for m_ra in re.finditer(r"<Replace Attack:\s*(\d+)>", v["note"]):
            sk_ra = skills.get(int(m_ra.group(1)), {})
            m_ls = re.search(r"(?i)<HP Life Steal:\s*([\d.]+)%>", str(sk_ra.get("note", "")))
            if m_ls:
                want_ls = fmt_num(float(m_ls.group(1)) * steal_scale) + "%"
                atk_rows_txt = "；".join(b for a, b in card["rows"] if a == "普攻")
                if ("吸取造成伤害的 %s 生命" % want_ls) not in atk_rows_txt:
                    put("miss", "普攻吸血换算（SK %s）" % m_ra.group(1), "启封实算应为「吸取造成伤害的 %s 生命」，卡面为「%s」" % (want_ls, atk_rows_txt[:80]))
        # 一、标签
        for m in re.findall(r"<([^<>\n]+)>", v["note"]):
            tag = re.split(r"[:：]", m)[0].strip()
            row = next((r for r in TAGS if re.match(r[0], tag)), None)
            if row is None:
                put("miss", "标签 <%s>" % m[:60], "登记表里没有这种标签")
                continue
            want, why = row[1], row[2]
            if want is None:
                if why.startswith(("core", "再释放", "法宝学")):
                    put("none", "标签 <%s>" % m[:60], why)
                continue
            if re.match(r"Element Amplify\s+\d{3,}$", tag):
                put("none", "标签 <%s>" % m[:60], "没有这个编号的元素（元素只有 15 种）")
                continue
            if want in ("push", "skill"):
                i = int(re.search(r"(\d+)$", tag).group(1)) if want == "push" else int(re.search(r"\d+", m[len(tag):]).group())
                rec = (states if want == "push" else skills).get(i, {})
                to_e = want == "push" and bool(re.match(r"(?:StartAE|StartRomEme)?PushState\d+$", tag))
                got, note = linked(want, rec, card, tb, states, v["state_names"] if want in ("push", "state") else {}, v["state_loose"], live_pool=live_pool, to_enemy=to_e)
                put("on" if got else "none" if note else "miss", "标签 <%s>" % m[:60], note or why)
            elif want == "own":
                put("on", "标签 <%s>" % m[:60], why)
            else:
                got = want(v, m)
                bad_space = re.search(r"[:：]\s{1,}[+-]?\d", m) and re.match(r"passive(?:Cr)?HarmRi|SkETypeHarmRi|passiveHarmRe", tag)
                if got:
                    put("on", "标签 <%s>" % m[:60], why)
                elif got is None:
                    put("none", "标签 <%s>" % m[:60], "不在启封被动元素增幅名单里，实战不读")
                elif bad_space:
                    put("none", "标签 <%s>" % m[:60], "冒号后多了空格，实战的读法（XActor._note_scans）认不出")
                elif re.search(r"[:：]\s*[+-]?0+%?$", m):
                    put("none", "标签 <%s>" % m[:60], "数是 0")
                else:
                    put("miss", "标签 <%s>" % m[:60], why)
        # 二、特性
        for t in v["traits"]:
            t["code"], t["dataId"] = int(t["code"]), int(t["dataId"])
            what = "特性 %d·%d＝%g" % (t["code"], t["dataId"], t["value"])
            if t["code"] not in TRAITS:
                put("miss", what, "登记表里没有这种特性")
                continue
            want, why = TRAITS[t["code"]]
            if want is None:
                put("none", what, why)
            elif want in ("state", "skill"):
                got, note = linked("push" if want == "state" else "skill", (states if want == "state" else skills).get(t["dataId"], {}), card, tb, states, v["state_names"] if want in ("push", "state") else {}, v["state_loose"], live_pool=live_pool, to_enemy=(want == "state"))
                put("on" if got else "none" if note else "miss", what, note or why)
            else:
                put("on" if want(v, t) else "miss", what, why)
        given = {t["dataId"] for t in v["traits"] if t["code"] == 43} | {int(x) for x in re.findall(r"<Share(?:Learn)?Skill:(\d+)>", v["note"])}
        given = {i for i in given if linked("skill", skills.get(i, {}), {"rows": [("被动", "")]}, "", states, {}, (), True)[0]}
        got = sum(1 for a, b in card["rows"] if a in ("光环", "被动", "习得") or a == "附加" and any(bare(norm(re.sub(r"^\S{2}[:：]", "", str(skills[i]["name"])))) in bare(b) for i in given))
        if len(given) > got:
            put("miss", "带来的技能 %s" % sorted(given), "给了 %d 个，卡上只有 %d 行" % (len(given), got))
        for y in v["yep"]:
            if y == "elementReflect":
                put("on" if re.search("反射|反弹", text) else "miss", "反射 %s" % v["yep"][y], "元素反射")
            elif y not in ("elementAmplify", "elementAmplifyN"):
                put("miss", "插件数据 %s" % y, "登记表里没有")
        # 三、单件固定特效
        for f in v["fixed"]:
            put("on" if all(said(c, text, tn, tb) for c in clauses(f)) else "miss", "单件固定特效：" + f, "XTianqiSuitFixed")
        # 四、说明里的每一句
        tr = [(a, bare(norm(b)), keys) for a, b, keys in v["miss"]]
        jd = judge.get(k, {})
        tab = raw_w if k[0] == "W" else raw_a
        rawrec = tab[int(k[2:])] if int(k[2:]) < len(tab) else {"traits": []}   # 表外装备（天启篇自己加的）
        gone = {(int(t["code"]), int(t["dataId"])) for t in rawrec["traits"]} - {(t["code"], t["dataId"]) for t in v["traits"]}
        for kind, line in v["rows"]:
            if v["mount"] and kind in ("affix", "effect", "growth", "now", "formula"):
                put("none", re.sub(r"\\lock\[1\]", "", line)[:80], "普通坐骑在启封只给敏捷和先制（XTianqiGear.plain_mount 先滤掉原特性）")
                continue
            if kind not in ("affix", "effect", "growth", "now", "formula"):
                continue
            for ln in line.split("\n"):
                if re.search(r"套装[：:（(]", ln):
                    continue   # 套装件数和内容由 装备卡核数.py 对
                for c in clauses(ln):
                    if re.search(r"装备、套装、种族、宝珠", c):
                        continue   # 封顶说明，Kyo 定过不上卡（排版定稿）
                    if re.search(r"无级别|此物品无等级限制|^使用等级[：:]?\d+$|等级上限随楼层", c):
                        continue
                    if re.fullmatch(r"可带\s*1\s*条法宝光环", c):
                        put("on", c, "XTianqiGear.element_fabao_view（启封系别法宝光环位规则）")
                        continue
                    own = re.match(r"专属(?:武器)?\s*[：: ]\s*(.+)$|只有(.+?)能够?装备$", c)
                    if own:
                        who = own[1] or own[2]
                        who = re.sub(r"^武器[：:]", "", who)
                        put("on" if bare(who) in tb else "miss", c, "专属")
                        continue
                    j = next((x for x in jd if x in c), None)
                    if j:
                        put("on" if jd[j].startswith("卡上") else "none", c, "人工判定：" + jd[j])
                        continue
                    if re.search(r"×1$", c):
                        put("none", c, "倍率正好 1，等于没有")
                        continue
                    if re.search(r"^光环", c) and not any(a in ("光环", "被动") for a, b in card["rows"]):
                        put("none", c, "光环技能的加成只写在 Element Amplify 上（仅装备/状态/职业读，技能不读）且无 passiveELUP 等被动标签")
                        continue
                    hit = [q for q in tr if bare(c) and (bare(c) in q[1] or q[1] and q[1] in bare(c) or loose(c, q[1]))]
                    ks = [q[0] for q in hit]
                    same = [q[0] for q in tr if q[1] == bare(c)]
                    if not (same and all(x in ("none", "dead") for x in same)) and said(c, text, tn, tb) and (k not in ref or close(c, tb)):   # 卡面自己记了「没写」的，别被同名同数的行蒙过去
                        put("on", c, "")
                    elif any(x in ("row", "off") for x in ks):
                        put("on", c, "照实际数据写成能力行（说明的数是旧的或没算封顶）")
                    elif "多持续" not in c and any(x in MADE and any(a in MADE[x] for a, b in card["rows"]) for x in ks) or "fixed" in ks and v["fixed"] or "certain" in ks:
                        put("on", c, "照实际数据另写成行")
                    elif any(x in ("none", "dead") for x in ks):
                        q = next(q for q in hit if q[0] in ("none", "dead"))
                        if q[2] and all((21, int(x[1:])) in gone or (22, int(x[1:])) in gone for x in q[2] if re.match(r"[px]\d$", x)) and all(re.match(r"[px]\d$", x) for x in q[2]):
                            put("none", c, "启封专属装备改写时去掉了这项特性（XTianqiGear.stat_list 的改写视图里没有）")
                            continue
                        if re.fullmatch(r"攻击速度\s*[+-]\d+", c):  # 点名与否都一样：特性 33 全库没人读
                            put("none", c, "原版攻击速度没人读，启封按 T977 不显示")
                            continue
                        if k in ref:
                            put("miss", c, "装备号被点名（%s），要人工判定" % "、".join(ref[k][:4]))
                        elif q[0] == "dead":
                            put("none", c, "再动、攻击次数、再释放在启封九线停用（XTianqiLedger 九线表），特性和 AgainUse 标签都不结算")
                        elif q[2] and all(x in ("pooled_confirm", "stopped_confirm", "enemy_elem_rate") for x in q[2]):
                            put("none", c, "；".join(sorted({WHERE[x] for x in q[2]})))
                        else:
                            fam = sorted({WHERE.get(x.split(":")[0].rstrip("0123456789"), x) for x in q[2]}) or ["全部能力特性和标签"]
                            put("none", c, "查过%s，这件没有；给的技能、状态、单件固定特效里也没有；技能、公共事件、状态和代码没有点名这个装备号" % "、".join(fam))
                    elif "name" in ks or not nums(c) and (not hit or "text" in ks and close(c, tb) or any(x in ("push", "attack", "fixed") for x in ks)) and len(bare(c)) <= 10 and not re.search("必定?中|必定命中", c):
                        put("on", c, "只是名字或连接的话")
                    elif "text" in ks and nums(c) <= tn and close(c, tb):
                        put("on", c, "原句改过措辞")
                    else:
                        put("miss", c, "卡上没有，也没说明去向（%s）" % ",".join(ks))
                    if res["on"] and res["on"][-1][:3] == (k, nm, c) and "text" in ks and k not in ref and not re.search(OWN, v["note"]) and nums(c):
                        put("open", c, "卡上照写了原句，数据里没找到对应的标签或特性")
    # 通道六：全库扫描玩家可见文字，出现原始代码、公式变量、未替换占位、非法英文标识符即红
    scan_code_leaks(d, lambda kind, what, why, _k="", _nm="": res[kind].append((_k, _nm, what, why)))
    return res


OWN = r"<(?:Codex|Garou|Yunshang|Guyu|Claude|AlienTransition)"


def loose(c, t):
    n = nums(c)
    m = set(re.findall(r"\d+(?:\.\d+)?", t))
    zh = re.findall(r"[\u4e00-\u9fff]", c)
    return bool(n) and n <= {"%g" % float(x) for x in m} and sum(1 for a, b in zip(zh, zh[1:]) if a + b in t) >= max(1, len(zh) // 3)


def linked(kind, rec, card, tb, states, names, loose_ids=(), probe=False, live_pool=None, to_enemy=False):
    """挂的状态、带来的技能在卡上有没有提到。返回 (有没有, 不用写的理由)"""
    nm = str(names.get(str(rec.get("id")), rec.get("name", ""))).strip()
    if not rec or nm in ("", "0"):
        return False, "指向的%s是空记录" % ("状态" if kind == "push" else "技能")
    for e in rec.get("effects") or []:
        if kind == "push" and isinstance(e, dict) and e.get("criticalOnly"):
            nm = names.get(str(e["id"]), states[int(e["id"])]["name"])
    nm = norm(nm)
    if kind == "push":   # 状态说明不全时照写原句：要有带触发词的那句
        st_note = str(rec.get("note", ""))
        if not state_has_real_effect(rec, live_pool, to_enemy=to_enemy):
            if ENEMY_ELEM_OFF and to_enemy and state_is_elem_rate_only(rec):
                return False, "启封敌人元素弱抗按本层牌组结算，状态元素承伤不生效（XTianqiElements.element_rate_for）"
            if int(rec.get("id", 0)) in LEGACY_APLUS_STATES:
                return False, "再动、攻击次数、再释放在启封九线停用（T826 清理旧装再动状态）"
            if re.search(r"(?i)<G_ShuXing>", st_note):
                return False, "状态「%s」的 <G_ShuXing> 等号后多空格或格式错，实战 XPower.state_params 不认且无其他生效特性（移交 T941）" % nm
            return False, "状态「%s」为空状态（无特性、无效果、无限制、无有效标签），实战不生效" % nm
        if int(rec.get("id", 0)) == 1450:
            return any("「智识」" in b and "150,000" in b for _, b in card["rows"]), ""
        if nm.isdigit():
            return any(a in ("开场", "命中", "治疗", "普攻命中", "暴击") and b.strip() for a, b in card["rows"]), ""
        if bare(nm) in tb or bare(re.sub(r"^(?:装备|光环)[:：]", "", nm)) in tb:
            return True, ""
        return str(rec.get("id")) in loose_ids and any(a in ("附加", "开场", "命中", "治疗") and re.search("开局|开场|开战|战斗开始|造成|命中|攻击|暴击|治疗|附带|存活|死亡|全队|状态|免疫|持续|施加", b) for a, b in card["rows"]), ""
    note = str(rec.get("note", ""))
    if not probe:
        has_elup = bool(re.search(r"<passiveELUP\d+:\s*[+-]?(?!0+%?>)[\d.]+", note))
        has_wpnm = bool(re.search(r"<passive(?:WPNM|ARMM)\d+:\s*[+-]?(?!0+%?>)[\d.]+", note))
        if has_elup and not any(a in ("光环", "被动") and re.search(r"伤害\s*[+−]\d", b) for a, b in card["rows"]):
            return False, ""
        if has_wpnm and not any(a in ("光环", "被动") and "基础属性" in b for a, b in card["rows"]):
            return False, ""
    eff = re.search(r"<(?:passive|SkillTypesDvup|SkillPass|Element Amplify|SkETypeHarmRi|ConsumeReduce|SkillCriPush|DepassiveHarmRe|\w*PushState)", note) or [t for t in rec.get("traits", []) if t]
    # 若技能只剩 PushState 标签但指向空状态（如 W:2222 SK 7328 仅剩外观状态 1297），则无实战能力
    if eff and not [t for t in rec.get("traits", []) if t] and not re.search(r"<(?:passive|SkillTypesDvup|SkillPass|Element Amplify|SkETypeHarmRi|ConsumeReduce|SkillCriPush|DepassiveHarmRe)", note):
        ps_ids = [int(x) for x in re.findall(r"PushState(\d+)|PushsubState(\d+)", note) for x in x if x]
        if ps_ids and not any(state_has_real_effect(states.get(pid, {}), live_pool) for pid in ps_ids):
            return False, "技能「%s」仅挂空壳/纯外观状态，无实战能力" % nm
    if re.search(r"<Element Amplify", note) and not re.search(r"<(?:passive|SkillTypesDvup|SkillPass|SkETypeHarmRi|ConsumeReduce|SkillCriPush|DepassiveHarmRe|\w*PushState)", note):
        return False, "技能「%s」只有 Element Amplify 标签：元素增幅只从装备、状态、职业读，不认技能" % nm
    if not eff:
        return False, "技能「%s」没有能力标签，也没有可写的说明" % nm
    if bare(nm) in tb or bare(re.sub(r"^(?:装备|光环)[:：]", "", nm)) in tb:
        return True, ""
    return any(a in ("光环", "被动", "习得") for a, b in card["rows"]), ""


def report(d, out=None):
    res = check(d)
    n = {k: len(v) for k, v in res.items()}
    print("反查：①卡上有 %d 条，②代码里没有不写 %d 条，③代码里有卡上没写 %d 条；另有 %d 条照写原句、待查实" % (n["on"], n["none"], n["miss"], n["open"]))
    if out:
        out = Path(out)
        out.mkdir(parents=True, exist_ok=True)
        for k, f in (("on", "反查1_卡上有.tsv"), ("none", "反查2_代码里没有.tsv"), ("miss", "反查3_漏写.tsv"), ("open", "反查_待查实.tsv")):
            (out / f).write_text("\n".join(["装备\t名字\t内容\t依据"] + ["\t".join(x.replace("\t", " ") for x in r) for r in res[k]]) + "\n", encoding="utf8")
    import 备注标签检查 as tags  # T941：标签写在引擎不读的地方、写法不认、重名、漏套装登记
    return ["%s %s：%s（%s）" % r for r in res["miss"]] + ["%s %s：标签没人读（%s）%s" % r[:4] for r in tags.run()[0]]


if __name__ == "__main__":
    dirs = [a[6:] for a in sys.argv[2:] if a.startswith("--out=")]
    bad = report(json.loads(Path(sys.argv[1]).read_text(encoding="utf8")), dirs[0] if dirs else None)
    for b in bad:
        print("✗", b)
    print("GEAR REVERSE CHECK", "FAILED %d" % len(bad) if bad else "PASSED")
    sys.exit(1 if bad else 0)
