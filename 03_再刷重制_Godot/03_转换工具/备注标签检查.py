#!/usr/bin/env python3
"""T941：启封里「写了没生效」的备注标签全库检查。装备、状态、技能的生效备注（原表＋abyss_gear.json＋skill_rework.json，tune 全开）逐条过：
  位置：只从技能备注读的标签（passiveSPBST 之类）写在装备或状态上，没人读；元素增幅（Element Amplify）写在技能上也没人读；
  写法：标签的样子对、解析器却不认（冒号后多空格或少空格、等号两侧空格、少正负号、拼错属性名、元素号带前导 0）；
  说明：状态 <StateNote> 里写了「属性 = ±数」，数据却什么都没有（T952，虚弱剧毒 178 那种把数写进说明的）；
  重名：按标签名存的（必中、招式增伤、开场状态、消耗），同一件写几条只留最后一条；
  没人读：带数的标签名在游戏代码和转换器里都找不到（T952 返修 1）。整类标签不读的写在 UNREAD，带理由；
  套装：卡面写了「套装(n)」，却没有套装登记。
已知不修的登记在 备注标签检查_已知.json（键 → 理由），新冒出来的就报错；登记了却已经不在的只提示。
状态类的登记还要对来路：装备能挂上的（自己的挂状态标签和特性，或自带技能、换普攻、触发技能再挂），理由必须以「装备给：」开头，不然照样报错。
用法：备注标签检查.py [--all]（--all 连已知的一起列）、--ways（列已知单里每个状态从哪几条路挂上）。数据校验和装备卡反查都会跑。"""
import collections
import json
import re
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
MODE = HERE.parent / "01_Godot工程/modes/xiyou"
KNOWN = HERE / "备注标签检查_已知.json"

# XActor.passive_values／passive_state_resists 只扫 skills()
SKILL_ONLY = re.compile(r"<((?:passive(?:PBST|PBSTEX|XPBST|XPBSTEX|SPBST|STREG|WPNM|ARMM|ELEM|ATKST|EWPN|EARM)\d+|passive(?:EXTTP|APLUS|ASUP|GRUP|GUARD|HEUP|IRUP|PREE|PRETP|SUBS)\d*))\s*(?::[^>\n]*)?>")
# YEP_ElementCore 的元素增幅只扫状态、装备、角色、职业（XDamage._yep_objects），写在技能上没人读，要写 passiveELUP
NOT_SKILL = re.compile(r"(?i)<Element (?:Amplify|Magnify)\s[^>\n]*>")
# 样子 → 解析器认的写法（XActor.PASSIVE_SCAN_PATTERNS、xiyou_export 的 _EDOT_*、XBattler 换普攻、parse_yep）
N = r"[+-]?\d+(?:\.\d+)?"
FORMS = [
    (r"passiveHarmRi\b", r"(?i:<passiveHarmRi:-?\d+(?:\.\d+)?%?>)"),
    (r"passiveCrHarmRi\b", r"(?i:<passiveCrHarmRi:-?\d+(?:\.\d+)?%?>)"),
    (r"passiveHarmRe\s*\d", r"<passiveHarmRe\d+:\s*[\d.]+>"),
    (r"DepassiveHarmRe", r"<DepassiveHarmRe\d+:\s*[+-]?[\d.]+%?>"),
    (r"SkillTypesDvup", r"<SkillTypesDvup[A-Za-z]+:\s*[\d.]+%?>"),
    (r"SkETypeHarmRi", r"<SkETypeHarmRi\d+:\s*[+-]?[\d.]+%?>"),
    (r"(?:Rec|sub)?PushState|PushsubState", r"<(?:RecPushState|PushState|PushsubState)\d+:\s*\d+%?>"),
    (r"Start\w*PushState", r"<Start(?:RomAct|RomEme|Rom|AE|WT)?PushState\d+:\s*\d+%?>"),
    (r"SkillCriPush", r"<SkillCriPush\w+:\s*[+-]?\d+\s*%?\s*>"),
    (r"SkillPass\s*\d", r"<SkillPass\d+:\s*%s%%?>" % N),
    (r"SkillCertainHit(?!ss)", r"<SkillCertainHit\d*:\s*\d+(?:,\d+)*\s*>"),
    (r"(?:DoT|Regen|Regenerate|Damage Over Time) Formula", r"(?i:<(?:DoT|Damage Over Time|Regen|Regenerate) Formula: .*>)"),
    (r"(?:DoT|Regen) (?:Animation|Element)", r"(?i:<(?:DoT|Regen) (?:Animation|Element): \d+>)"),
    (r"(?:DoT|Regen) Variance", r"(?i:<(?:DoT|Regen) Variance: \d+[%％]>)"),
    (r"(?:Replace Attack|Attack Replace)", r"(?i:<(?:Replace Attack|Attack Replace): .*\d+.*>)"),
    (r"Weapon Unleash", r"(?i:<Weapon Unleash \d+[%％]: .*\d+.*>)"),
    (r"Element (?:Amplify|Reflect|Absorb|Null)\b", r"(?i:<Element (?:Amplify|Reflect) .+: [+-]?\d+(?:\.\d+)?[%％]?>|<Element (?:Absorb|Null): .+>)"),
]
FORMS = [(re.compile(r"(?i)<\s*(?:%s)" % a), re.compile(b)) for a, b in FORMS]
# 按 meta 键存，重名只留最后一条（XTianqiSkills.parse_meta）
SAME = re.compile(r"<((?:SkillPass|ConsumeReduce|SkillCertainHit|DamageElements|Start(?:RomAct|RomEme|Rom|AE|WT)?PushState)\w*)\s*:([^>\n]*)>")
SX_NAMES = {"MHP", "MAXHP", "MAX HP", "HP", "MMP", "MAXMP", "MAX MP", "MP", "ATK", "ATTACK", "DEF", "DEFENSE", "MAT", "MAGIC ATTACK", "M.ATTACK", "INT",
            "MDF", "MAGIC DEFENSE", "M.DEFENSE", "RES", "AGI", "AGILITY", "SPD", "LUK", "ALL"}
SX = re.compile(r"(.*)[ ]=[ ]([+-]\d+)")

# 带数的标签：名字（去掉空格、末尾的号）要在代码里出现过。FAMILY：代码按「前缀＋后缀」认的，只对这几种写法放行
NUMBERED = re.compile(r"<\s*([A-Za-z][A-Za-z_ ]*?)\s*\d*\s*:\s*[+-]?\d+(?:\.\d+)?\s*[%％]?\s*>")
FAMILY = re.compile(r"(?:ConsumeReduce|SkillCriPush)(?:All|Mf|Zj)|SkillTypesDvup[ABC]|Equip LevelUp Trait (?:Weapon|Armor|State)")
UNREAD = {
    "ClaudeShuangSource": "制作登记：这条从哪个原号抄来，不是效果",
    "CodexShuangSourceSkill": "制作登记：这招从哪个原号抄来，不是效果",
    "CodexMergedInto": "制作登记：这招并进了哪一招，不是效果",
    "CodexTojiSwitch": "伏黑甚尔切形态的登记，切换由 toji.gd 按技能号做",
    "GarouFormStage": "饿狼形态的登记，阶段由 garou.gd 按状态号做",
    "YunshangRobe": "天衣序号的登记，yunshang.gd 按装备号算",
    "YunshangUnlockLevel": "云裳解锁等级的登记，数在 yunshang.gd 的 GATES",
    "YunshangUnlockRank": "云裳解锁进阶的登记，数在 yunshang.gd 的 GATES",
    "SkillKillGoon": "技能 2035 一条，原表残留，重制没有读它的地方；只列不修",
    "item Sell Buy Price": "防具 2974 一条，原表残留的买卖价标签，重制没有读它的地方；只列不修",
}
_CODE = []


def code():
    """游戏脚本（不含注释行、不含测试）和转换器的全文，去掉空格和正则里的空白写法，小写"""
    if not _CODE:
        out = [l for d in ("modes", "core", "scenes") for p in sorted((MODE.parent.parent / d).rglob("*.gd")) for l in p.read_text(encoding="utf8").split("\n") if not l.lstrip().startswith("#")]
        out.append((HERE / "xiyou_export.py").read_text(encoding="utf8"))
        _CODE.append(re.sub(r"\\s[*+]?|[ \\]", "", "\n".join(out)).lower())
    return _CODE[0]


_READ = {}


def tag_read(name):
    if name not in _READ:
        _READ[name] = name in UNREAD or bool(FAMILY.fullmatch(name)) or name.replace(" ", "").lower() in code()
    return _READ[name]


def merge(a, b):
    """XTianqiSkills.tune_merge：字典逐层合并，其余整段换"""
    out = dict(a)
    for k, v in b.items():
        if not k.startswith("_"):
            out[k] = merge(out[k], v) if isinstance(v, dict) and isinstance(out.get(k), dict) else v
    return out


def edit(note, sp):
    for tag in sp.get("note_remove", []):
        note = re.sub(r"<\s*(?:%s)\s*(?::[^>]*)?>" % tag, "", note)
    for a, b in sp.get("note_sub", []):
        note = re.sub("(?s)" + a, lambda m, b=b: re.sub(r"\$\{?(\d)\}?", lambda g: m.group(int(g[1])) or "", b), note)
    return note + str(sp.get("note_add", ""))


def load(p):
    return json.loads((MODE / p).read_text(encoding="utf8"))


def tune_order():
    """tune 各段的叠加顺序照 tianqi_skills.gd 的 data()，不看文件里谁先谁后"""
    m = re.search(r'for key in \[((?:"\w+"(?:, )?)+)\]', (MODE / "core/tianqi_skills.gd").read_text(encoding="utf8"))
    return re.findall(r'"(\w+)"', m[1])


_NOTES = []


def notes():
    """[(键, 名字, 生效备注)]；改写过又换了 dot 的状态，备注里的公式只供卡面读，一样要写对"""
    if _NOTES:
        return _NOTES
    sr, ab, gb = load("tianqi_data/skill_rework.json"), load("tianqi_data/abyss_gear.json"), load("tianqi_data/general_books.json")
    sec = {k: dict(sr[k]) for k in ("gear", "states", "skills")}
    order = tune_order()
    if set(order) != set(sr["tune"]):
        raise SystemExit("tune 的键跟 tianqi_skills.gd 的顺序表对不上：%s" % sorted(set(order) ^ set(sr["tune"])))
    for t in order:
        for k in sec:
            for i, v in sr["tune"][t].get(k, {}).items():
                if not i.startswith("_"):
                    sec[k][i] = merge(sec[k].get(i, {}), v)
    for f, kind in (("Armors", "armor"), ("Weapons", "weapon")):
        for r in load("generated/db/%s.json" % f):
            if r and str(r.get("name", "")).strip():
                n = edit(r.get("note", ""), ab.get(kind + "s", {}).get(str(r["id"]), {}))
                _NOTES.append(("%s:%d" % (kind, r["id"]), r["name"], edit(n, sec["gear"].get("%s:%d" % (kind, r["id"]), {}))))
    for f, kind in (("States", "states"), ("Skills", "skills")):  # 通用书表套在技能表后面（XDB.rec）
        for r in load("generated/db/%s.json" % f):
            if r and str(r.get("name", "")).strip():
                n = edit(r.get("note", ""), sec[kind].get(str(r["id"]), {}))
                _NOTES.append(("%s:%d" % (kind[:-1], r["id"]), r["name"], edit(n, gb.get(kind, {}).get(str(r["id"]), {}))))
    return _NOTES


GIVE = re.compile(r"<\w*Push(?:sub)?State(\d+)\s*:")
CAST = re.compile(r"(?i)<(?:Replace Attack|Attack Replace|Weapon Unleash[^:>]*):\s*([\d, ]+)>")


def ways():
    """状态号 → 能挂上它的来路。装备：挂状态标签（给敌人的 PushState、给自己的 PushsubState、开场的 Start…）、附带状态特性、
    特性 43 自带技能、换普攻、触发技能；技能：效果 21 和挂状态标签，后面注明这招谁有；另有道具、敌人招、公共事件 313。"""
    note = {k: (n, s) for k, n, s in notes()}
    db = {f: [r for r in load("generated/db/%s.json" % f) if r] for f in ("Weapons", "Armors", "Skills", "Items", "Enemies", "Classes", "Actors")}
    has, out = collections.defaultdict(set), collections.defaultdict(set)
    for f, kind in (("Weapons", "weapon"), ("Armors", "armor"), ("Classes", "class"), ("Actors", "actor"), ("Enemies", "enemy")):
        for r in db[f]:
            key = "%s:%d" % (kind, r["id"])
            text = note.get(key, ("", r.get("note", "")))[1]
            for tr in r.get("traits", []):
                if tr["code"] == 43:
                    has[tr["dataId"]].add(key)
                if tr["code"] == 32:
                    out[tr["dataId"]].add(key)
            for m in CAST.finditer(text):
                for x in re.findall(r"\d+", m[1]):
                    has[int(x)].add(key)
            for m in GIVE.finditer(text):
                out[int(m[1])].add(key)
            for x in r.get("learnings", []):
                has[x["skillId"]].add(key)
            for x in r.get("actions", []):
                has[x["skillId"]].add(key)
    for r in db["Items"]:
        for e in r.get("effects", []):
            if e["code"] == 43:
                has[e["dataId"]].add("item:%d" % r["id"])
            if e["code"] == 21:
                out[e["dataId"]].add("item:%d" % r["id"])
    for r in db["Skills"]:
        key = "skill:%d" % r["id"]
        got = {int(m[1]) for m in GIVE.finditer(note.get(key, ("", ""))[1])} | {e["dataId"] for e in r.get("effects", []) if e["code"] == 21}
        for s in got:
            out[s].add(key)
            out[s] |= {"%s→%s" % (h, key) for h in has[r["id"]]}
    for r in load("generated/db/CommonEvents.json"):
        for c in (r or {}).get("list", []):
            if c["code"] == 313 and c["parameters"][2] == 0:
                out[c["parameters"][3]].add("event:%d" % r["id"])
    return out


def faults(key, note):
    """这份备注里没人读的：[(类, 原文)]"""
    out, kind = [], key.split(":")[0]
    if kind != "skill":
        # T952 起状态上的 passiveSPBST 有结算读（XTianqiGearCard.state_spbst），装备上的照旧没人读
        out += [("位置", m[0]) for m in SKILL_ONLY.finditer(note) if not (kind == "state" and m[1].startswith("passiveSPBST"))]
    else:
        out += [("位置", m[0]) for m in NOT_SKILL.finditer(note)]
    out += [("写法", m[0]) for m in re.finditer(r"(?i)<Element (?:Amplify|Magnify|Reflect) 0\d+:[^>\n]*>", note)]
    for m in re.finditer(r"<[^<>\n]*>", note):
        for like, good in FORMS:
            if like.match(m[0]):
                if not good.fullmatch(m[0]):
                    out.append(("写法", m[0]))
                break
    out += [("没人读", m[0]) for m in NUMBERED.finditer(note) if not tag_read(m[1])]
    rows = collections.defaultdict(list)
    for m in SAME.finditer(note):
        rows[m[1]].append(m[2].strip())
    out += [("重名", "<%s> %s" % (k, "／".join(v))) for k, v in rows.items() if len(set(v)) > 1]
    if kind == "state":
        m = re.search(r"(?s)<StateNote>(.*?)</StateNote>", note)
        if m and "<G_ShuXing>" not in note:
            out += [("说明", l.strip()) for l in m[1].split("\n") if SX.search(l.strip()) or re.fullmatch(r"(?i)(?:atk|def|mat|mdf|agi|luk|mhp|mmp)\s*[=＝]\s*[+-]?\d+", l.strip())]
        on = False
        for line in note.split("\n"):
            if re.search(r"(?i)<G_ShuXing>", line):
                on = True
            elif re.search(r"(?i)</G_ShuXing>", line):
                on = False
            elif on and line.strip():
                m = SX.search(line)
                if not m or m[1].upper().strip() not in SX_NAMES:
                    out.append(("写法", line.strip()))
    if kind in ("armor", "weapon") and re.search(r"<pos=[^>]*套装[(（]\d", note) and "<Equip Suit" not in note:
        out.append(("套装", "卡面写了套装，没有套装登记"))
    return out


def run(show_all=False):
    known = json.loads(KNOWN.read_text(encoding="utf8")) if KNOWN.exists() else {}
    rows, seen, way = [], set(), ways()
    for key, name, note in notes():
        for what, text in faults(key, note):
            gear = sorted(w for w in way[int(key[6:])] if w.startswith(("weapon:", "armor:"))) if key.startswith("state:") else []
            k = "%s %s" % (key, text)
            seen.add(k)
            if k in known and gear and not known[k].startswith("装备给："):
                rows.append((key, name, "理由不对", "%s；装备能挂上：%s" % (text, "、".join(gear)), ""))
                continue
            if k in known and not show_all:
                continue
            rows.append((key, name, what, text, known.get(k, "")))
    return rows, [k for k in known if k not in seen]


def main():
    if "--ways" in sys.argv:
        way = ways()
        for s in sorted({int(k.split()[0][6:]) for k in json.loads(KNOWN.read_text(encoding="utf8")) if k.startswith("state:")}):
            print(s, "、".join(sorted(way[s])) or "没有来路")
        return 0
    rows, stale = run("--all" in sys.argv)
    for r in rows:
        print("%s %s %s\t%s\t%s\t%s" % ((" " if r[4] else "✗",) + r))
    for k in stale:
        print("提示：已知单里这条已经不在了，可以删：", k)
    bad = [r for r in rows if not r[4]]
    print("NOTE TAG CHECK", "FAILED %d" % len(bad) if bad else "PASSED")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
