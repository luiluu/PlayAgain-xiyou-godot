#!/usr/bin/env python3
"""T941：启封里「写了没生效」的备注标签全库检查。装备、状态、技能的生效备注（原表＋abyss_gear.json＋skill_rework.json，tune 全开）逐条过：
  位置：只从技能备注读的标签（passiveSPBST 之类）写在装备或状态上，没人读；
  写法：标签的样子对、解析器却不认（冒号后多空格或少空格、等号两侧空格、少正负号、拼错属性名）；
  重名：按标签名存的（必中、招式增伤、开场状态、消耗），同一件写几条只留最后一条；
  套装：卡面写了「套装(n)」，却没有套装登记。
已知不修的登记在 备注标签检查_已知.json（键 → 理由），新冒出来的就报错；登记了却已经不在的只提示。
用法：备注标签检查.py [--all]（--all 连已知的一起列）。数据校验和装备卡反查都会跑。"""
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
# 样子 → 解析器认的写法（XActor.PASSIVE_SCAN_PATTERNS、xiyou_export 的 _EDOT_*、XBattler 换普攻、parse_yep）
N = r"[+-]?\d+(?:\.\d+)?"
FORMS = [
    (r"passiveHarmRi\b", r"(?i:<passiveHarmRi:-?\d+(?:\.\d+)?%?>)"),
    (r"passiveCrHarmRi\b", r"(?i:<passiveCrHarmRi:-?\d+(?:\.\d+)?%?>)"),
    (r"passiveHarmRe\s*\d", r"<passiveHarmRe\d+:\s*[\d.]+>"),
    (r"DepassiveHarmRe", r"<DepassiveHarmRe\d+:\s*[+-]?[\d.]+%?>"),
    (r"SkillTypesDvup", r"<SkillTypesDvup[A-Za-z]+:\s*[\d.]+%?>"),
    (r"SkETypeHarmRi", r"<SkETypeHarmRi\d+:\s*[\d.]+%?>"),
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


def notes():
    """(键, 名字, 生效备注)；改写过又换了 dot 的状态，备注里的公式只供卡面读，一样要写对"""
    sr, ab = load("tianqi_data/skill_rework.json"), load("tianqi_data/abyss_gear.json")
    sec = {k: dict(sr[k]) for k in ("gear", "states", "skills")}
    for t in sr["tune"].values():
        for k in sec:
            for i, v in t.get(k, {}).items():
                if not i.startswith("_"):
                    sec[k][i] = merge(sec[k].get(i, {}), v)
    for f, kind in (("Armors", "armor"), ("Weapons", "weapon")):
        for r in load("generated/db/%s.json" % f):
            if r and str(r.get("name", "")).strip():
                n = edit(r.get("note", ""), ab.get(kind + "s", {}).get(str(r["id"]), {}))
                yield "%s:%d" % (kind, r["id"]), r["name"], edit(n, sec["gear"].get("%s:%d" % (kind, r["id"]), {}))
    for f, kind in (("States", "states"), ("Skills", "skills")):
        for r in load("generated/db/%s.json" % f):
            if r and str(r.get("name", "")).strip():
                yield "%s:%d" % (kind[:-1], r["id"]), r["name"], edit(r.get("note", ""), sec[kind].get(str(r["id"]), {}))


def faults(key, note):
    """这份备注里没人读的：[(类, 原文)]"""
    out, kind = [], key.split(":")[0]
    if kind != "skill":
        out += [("位置", m[0]) for m in SKILL_ONLY.finditer(note)]
    for m in re.finditer(r"<[^<>\n]*>", note):
        for like, good in FORMS:
            if like.match(m[0]):
                if not good.fullmatch(m[0]):
                    out.append(("写法", m[0]))
                break
    rows = collections.defaultdict(list)
    for m in SAME.finditer(note):
        rows[m[1]].append(m[2].strip())
    out += [("重名", "<%s> %s" % (k, "／".join(v))) for k, v in rows.items() if len(set(v)) > 1]
    if kind == "state":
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
    rows, seen = [], set()
    for key, name, note in notes():
        for what, text in faults(key, note):
            k = "%s %s" % (key, text)
            seen.add(k)
            if k in known and not show_all:
                continue
            rows.append((key, name, what, text, known.get(k, "")))
    return rows, [k for k in known if k not in seen]


def main():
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
