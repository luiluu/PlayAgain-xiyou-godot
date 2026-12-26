#!/usr/bin/env python3
"""导出并硬校验启封篇全库 1336 个主动技能面板文字（T893 P2-4 与文字精修硬校验）。

用法：
  导出技能面板.py                       # 跑 Godot 导出 TSV
  导出技能面板.py --check               # 跑 Godot 导出 TSV 并执行一、三、四、五全部硬校验
  导出技能面板.py --check-only          # 直接校验现有 TSV（不重跑 Godot）
  导出技能面板.py --self-test           # 故意写坏各条规则，验证每条规则都能报红
"""
import argparse
import difflib
import hashlib
import json
import pathlib
import re
import subprocess
import sys
import tempfile

# ---- 规则正则（一、三、四、五）----
RE_R1_TOTAL = re.compile(r"合计|共\s*(?:[一二两三四五六七八九十]+|\d+)\s*段|[一二两三四五六七八九十]+\s*段|[（(][^）)]*段[^）)]*[）)]")
RE_R1_NUM_SEG = re.compile(r"\d+\s*段")
RE_R1_VAR_OK = re.compile(r" · 浮动 ±\d+(?:\.\d+)?%$")
RE_R1_MAIN_REST_MIX = re.compile(r"(主目标.*(?:其余|其他)|(?:其余|其他).*主目标)")
RE_R1_PROSE = re.compile(r"[；;。，,（()）]")

RE_R3_JARGON = re.compile(
    r"此技能为|视为\s*[\d\-～~]+\s*级?技能|你可以|强制释放变为|效果[：:]|攻击对象[：:]|前置条件[：:]|命中时附加|并附加|并附带|出手速度[：:]|CD\s*时间|\d+\s*级技能"
)
RE_R3_DUP_TAG = re.compile(
    r"对所有敌人|对一名敌人|敌方全体|敌方单体|全体敌人|一名敌人"
    r"|(?:全体|单体|随机敌人?)[一二两三四五六七八九十\d]+\s*段"
    r"|贯扫全体|横扫全体|连拍敌方全体|重劈敌方全体|疾斩敌方全体|绞杀单体"
    r"|每段\s*\d+(?:\.\d+)?%\s*(?:概率|几率)"
)

RE_R4_RES = re.compile(r"生命上限|魔法上限|最大生命值|最大魔法值|最大\s*MP|MP\s*不足|蓝量|点\s*TP|点\s*MP")

# 中文与数字、±、% 之间必须留半角空格；± 前留空格、后紧跟数字
RE_R5_CJK_NUM = re.compile(r"[\u4e00-\u9fff]\d|(?:\d|%)[\u4e00-\u9fff]")
RE_R5_PM = re.compile(r"[\u4e00-\u9fff]±|±[\u4e00-\u9fff]|±\s+\d|[^\s（(]±")

RE_R5_RES = re.compile(r"[\u4e00-\u9fff](?:TP|MP|HP)|\d(?:TP|MP|HP)|(?:TP|MP|HP)[\u4e00-\u9fff\d]")
RE_R5_MINUS = re.compile(r"(?<![A-Za-z0-9])-\d")
RE_R1_HAS_MULT = re.compile(r"×\s*\d|\d%|^其余 (?:一半|按扩散结算)$")
RE_R1_SEG_TAIL = re.compile(r" · \d+ 段")
RE_STAT = re.compile(r"最大生命|最大魔法|物攻|物抗|魔攻|魔抗|敏捷|幸运")
RE_R3_EACH = re.compile(r"每段\s*[^，；]*×\s*\d")
RE_R3_TALK = re.compile(r"有机会|[让使]敌人|晕过去|%\s*的?(?:概率|几率)使|的(?:概率|几率)")
# 占比统一属性在前（启封用词表 v2.0）；每份刻度「每 10% 最大生命」「每少 10% 魔法」不算
RE_R7_ORDER = re.compile(r"(?<![\d.])(?<!每)(?<!每 )(?<!每少)(?<!每少 )(?<!每损失 )(?<!生命 )(?<!魔法 )\d+(?:\.\d+)?% ?的? ?(?:最大|当前|已损)?(?:生命|魔法)(?!储备|上限|恢复|回复|消耗|伤害|攻|防|抗)")
RE_R7_WORD = re.compile(r"下一次|回血|扣血|暴伤|半血|血量|蓝耗|此招|本招|每招|几率|纯粹伤害")
LONG_LABELS = ("附加", "条件", "特质", "代价", "限制", "特性", "心法", "时点", "护盾")
MIN_ROWS = 1300
HASH_HEAD = "# 数据表"

RE_PCT_MULT = re.compile(r"×\s*\d+(?:\.\d+)?%")
RE_OLD_STAT = re.compile(r"物理攻击|魔法攻击|物理防御|魔法防御|物防|魔防")


def _brackets_balanced(text: str) -> bool:
    pairs = [("（", "）"), ("(", ")"), ("「", "」"), ("“", "”"), ("［", "］")]
    for lo, hi in pairs:
        if text.count(lo) != text.count(hi):
            return False
    return True


def parse_panel_rows(body: str) -> list[tuple[str, str]]:
    out = []
    cur = ""
    for chunk in body.split(" | "):
        chunk = chunk.strip()
        if not chunk:
            continue
        lbl, sep, val = chunk.partition(":")
        if sep:
            if lbl != "":
                cur = lbl
            out.append((cur, val.strip()))
        else:
            out.append((cur, chunk))
    return out


def near_dup(a: str, b: str) -> bool:
    """两行说的是同一件事：去掉空格标点后，短的那行有大半连续出现在长的里。"""
    x, y = (re.sub(r"[\s，。；、：「」（）]", "", v) for v in (a, b))
    short = min(len(x), len(y))
    if "　" in a and "　" in b:  # 「状态　几率　回合」这种列着写的，名字像不算
        return False
    if short >= 4 and (x in y or y in x):
        return True
    if short < 5:
        return False
    size = difflib.SequenceMatcher(None, x, y, autojunk=False).find_longest_match(0, len(x), 0, len(y)).size
    return size >= 5 and size >= 0.75 * short


RE_OLD_DROP = re.compile(r"[\s，。；、「」：:（）()]")


def _plain_old(s: str) -> str:
    s = RE_OLD_DROP.sub("", s)
    for a, b in (("物理防御", "物抗"), ("魔法防御", "魔抗"), ("物防", "物抗"), ("魔防", "魔抗"), ("速度", "敏捷"), ("－", "-"), ("−", "-"), ("＋", "+"), ("％", "%")):
        s = s.replace(a, b)
    return s


def old_numbers(sid: str, body: str, note: str, rework: str) -> list[str]:
    """附加、条件、时点里带数字、数字只在原版旧说明里有而重做稿没提的行：多半是西游档的旧数。"""
    note, rework, out = _plain_old(note), _plain_old(rework), []
    for lbl, val in parse_panel_rows(body):
        t = _plain_old(val)
        if lbl not in ("附加", "条件", "时点") or not re.search(r"\d", t):
            continue
        pct = re.findall(r"\d+(?:\.\d+)?%", t)
        if (t in note and t not in rework) or (pct and all(x in note for x in pct) and not all(x in rework for x in pct)):
            out.append(val)
    return out


def check_old_numbers(rows, root: pathlib.Path) -> list[tuple[str, str, str, str]]:
    """每一条旧数都要对过代码、登记在「旧说明数字已核.json」；新冒出来的、字变了的都红。没有转换出来的原版表就跳过。"""
    db = root / "01_Godot工程/modes/xiyou/generated/db/Skills.json"
    if not db.exists():
        print("（没有 generated/db/Skills.json，跳过旧说明数字核对）")
        return []
    skills = json.loads(db.read_text(encoding="utf-8"))
    data = root / "01_Godot工程/modes/xiyou/tianqi_data"
    rework = json.loads((data / "skill_rework.json").read_text(encoding="utf-8"))
    cats = json.loads((data / "skill_categories.json").read_text(encoding="utf-8")).get("panel_overrides", {})
    seen = json.loads((root / "04_验证/T893_技能类别/旧说明数字已核.json").read_text(encoding="utf-8"))["skills"]
    layers = [rework.get("skills", {})] + [v.get("skills", {}) for v in rework.get("tune", {}).values() if isinstance(v, dict)]
    errs = []
    for r in rows:
        sid = r[0]
        if len(r) < 4 or "attach" in cats.get(sid, {}):
            continue
        rec = skills[int(sid)] if int(sid) < len(skills) else None
        got = old_numbers(sid, r[3], (rec or {}).get("note", ""), json.dumps([x[sid] for x in layers if sid in x], ensure_ascii=False))
        ok = seen.get(sid, {}).get("lines", [])
        errs += [("R6_OLD_NUM", sid, r[1], f"旧说明里的数没核过：{x}") for x in got if x not in ok]
    return errs


def check_row(sid: str, name: str, tag: str, body: str, exemptions: dict) -> list[tuple[str, str, str, str]]:
    """检查单条技能面板，返回 [(rule_id, sid, name, detail), ...]。"""
    errs = []
    ex_rules = set(exemptions.get(sid, {}).get("rules", []))

    def add(rule_id: str, detail: str) -> None:
        if rule_id not in ex_rules:
            errs.append((rule_id, sid, name, detail))

    kv = parse_panel_rows(body)
    dmg_lines = [val for lbl, val in kv if lbl == "伤害"]
    att_lines = [val for lbl, val in kv if lbl == "附加"]

    # ---- 一、伤害行 ----
    is_damage_role = not any(w in tag for w in ("治疗", "复活", "辅助"))
    if is_damage_role and not dmg_lines:
        add("R1_MISSING_DMG", "伤害类主动技能缺少伤害行")

    for dl in dmg_lines:
        if RE_R1_TOTAL.search(dl):
            add("R1_TOTAL", f"伤害行含合计/中文段/括号段：{dl}")
        if len(RE_R1_NUM_SEG.findall(dl)) >= 2:
            add("R1_DUP_HITS", f"伤害行段数重复：{dl}")
        if "浮动" in dl and not RE_R1_VAR_OK.search(dl):
            add("R1_VAR", f"浮动须在行尾写「 · 浮动 ±N%」：{dl}")
        if RE_R1_MAIN_REST_MIX.search(dl):
            add("R1_MAIN_REST", f"主目标与其余须分两行：{dl}")
        if RE_R1_PROSE.search(dl):
            add("R1_PROSE", f"伤害行夹说明或标点：{dl}")
        if RE_PCT_MULT.search(dl):
            add("R1_PCT_MULT", f"伤害行倍率未转小数：{dl}")
        if not RE_R1_HAS_MULT.search(dl):
            add("R1_NO_MULT", f"伤害行没有倍率：{dl or '（空）'}")
        if ("每段 " in dl) != bool(RE_R1_SEG_TAIL.search(dl)):
            add("R1_EACH_SEG", f"「每段」和「· N 段」要同时写：{dl}")
        stats = RE_STAT.findall(dl.split("取高")[-1] if "取高" in dl else dl)
        if len(stats) != len(set(stats)):
            add("R1_DUP_STAT", f"同一属性写了两遍：{dl}")

    # ---- 三、附加行 & 通用大白话/截断 ----
    for al in att_lines:
        if RE_PCT_MULT.search(al):
            add("R3_PCT_MULT", f"附加行倍率未转小数：{al}")
        if RE_R3_EACH.search(al):
            add("R3_EACH_MULT", f"每段倍率要写在伤害行：{al}")
        if RE_R3_DUP_TAG.search(al):
            add("R3_DUP_TAG", f"附加行重复标签/段数/套话：{al}")

    if len(kv) != len({(lbl, val) for lbl, val in kv}):
        add("R3_DUP_ROW", "有两行一样的字")
    prose = [val for lbl, val in kv if lbl in ("附加", "条件", "时点", "武器")]
    for i, a in enumerate(prose):
        for b in prose[i + 1:]:
            if a != b and near_dup(a, b):
                add("R3_NEAR_DUP", f"两行说的是同一件事：{a}／{b}")
    if not is_damage_role and any(re.fullmatch(r"不(?:可|会|能)?暴击", x.replace(" ", "")) for x in att_lines):
        add("R7_CRIT", "不出伤的招不用写能不能暴击")
    if len([x for x in att_lines if re.fullmatch(r"不(?:可|会|能)?暴击", x.replace(" ", ""))]) > 1:
        add("R7_CRIT", "不可暴击写了两遍")
    if body.count("每场一次") > 1:
        add("R7_ONCE", "「每场一次」写了两遍")
    for lbl, val in kv:
        if RE_R7_ORDER.search(val):
            add("R7_ORDER", f"{lbl} 数字写在属性前面：{val}")
        if RE_R7_WORD.search(val):
            add("R7_WORD", f"{lbl} 有停用词：{val}")
        if lbl in LONG_LABELS and len(val) > 30:
            add("R3_LEN30", f"{lbl}单行超 30 字（{len(val)} 字）：{val}")
        if RE_R3_TALK.search(val):
            add("R3_TALK", f"{lbl} 是大白话：{val}")
        if RE_R3_JARGON.search(val):
            add("R3_JARGON", f"{lbl} 含禁词/程序话：{val}")
        if "…" in val or "..." in val:
            add("R3_TRUNC", f"{lbl} 含省略号：{val}")
        if not _brackets_balanced(val):
            add("R3_BRACKET", f"{lbl} 括号或引号未闭合：{val}")
        if RE_OLD_STAT.search(val):
            add("R3_OLD_STAT", f"{lbl} 含旧属性名：{val}")
        # ---- 四、资源名 ----
        if RE_R4_RES.search(val):
            add("R4_RES", f"{lbl} 含旧资源名：{val}")
        # ---- 五、空格 ----
        if RE_R5_CJK_NUM.search(re.sub(r"「([^」\n]*[\u4e00-\u9fff])\d+」", r"「\1」", val)):
            add("R5_SPACE", f"{lbl} 中文与数字/% 缺空格：{val}")
        if RE_R5_PM.search(val):
            add("R5_PM_SPACE", f"{lbl} ± 空格不规范：{val}")
        if RE_R5_RES.search(val):
            add("R5_RES_SPACE", f"{lbl} TP／MP／HP 两边要空格：{val}")
        if RE_R5_MINUS.search(val):
            add("R5_MINUS", f"{lbl} 负号要用「−」：{val}")

    return errs


def check_override(sid: str, ov: dict) -> list[tuple[str, str, str, str]]:
    """覆写原文走同一套规则。倍率和段数由程序从实际公式取，覆写里不许再写伤害行。"""
    if not isinstance(ov, dict):
        return [("OV_SHAPE", sid, "覆写", "不是字典")]
    errs = []
    if ov.get("damage"):
        errs.append(("OV_DAMAGE", sid, "覆写", f"伤害行不许手写：{ov['damage']}"))
    parts = [f"伤害:{x}" for x in ov.get("damage", [])]
    parts += [f"附加:{x}" for x in ov.get("attach", [])]
    parts += [f"条件:{x}" for x in ov.get("cond", [])]
    parts += [f"说明:{x}" for x in ov.get("detail", [])]
    parts += [f"{lbl}:{ov[k]}" for k, lbl in (("cost", "消耗"), ("revive", "复活")) if ov.get(k)]
    if ov.get("desc"):
        parts.append(f"简介:{ov['desc']}")
    # {state:801} 这类由程序填：状态效果当一段字（不同状态不同字），其余当一个数
    plain = [re.sub(r"\{state:(\d+)\}", lambda m: "效果" + chr(0x4E00 + int(m[1])), x) for x in parts]
    plain = [re.sub(r"\{[a-z]+(?::[\d.]+)?\}", "10", x) for x in plain]
    got = check_row(sid, "覆写", "辅助", " | ".join(plain), {})
    got = [e for e in got if "不出伤的招" not in e[3]]  # 覆写里看不出出不出伤，这条只查导出的面板
    return errs + got


def table_hash(ids, root: pathlib.Path) -> str:
    """面板用到的两张数据表的指纹：改写表只算导出的这些招（和状态），别的角色数据改了不用重导。"""
    data = root / "01_Godot工程/modes/xiyou/tianqi_data"
    rework = json.loads((data / "skill_rework.json").read_text(encoding="utf-8"))
    cats = json.loads((data / "skill_categories.json").read_text(encoding="utf-8"))
    h = lambda v: hashlib.sha256(json.dumps(v, ensure_ascii=False, sort_keys=True).encode()).hexdigest()[:16]
    layers = {k: v for k, v in rework.get("tune", {}).items() if isinstance(v, dict)}  # 调数层叠在 skills 上，一样会改面板
    pick = lambda t: {i: t[i] for i in sorted(ids) if i in t}
    part = {"skills": pick(rework.get("skills", {})), "states": rework.get("states", {}),
            "tune": {k: {"skills": pick(v.get("skills", {})), "states": v.get("states", {})} for k, v in layers.items()}}
    return f"{HASH_HEAD}\tskill_rework={h(part)}\tskill_categories={h(cats)}"


def read_tsv(path: pathlib.Path) -> tuple[list[list[str]], str]:
    rows, stamp = [], ""
    for ln in path.read_text(encoding="utf-8").split("\n")[1:]:
        if ln.startswith(HASH_HEAD):
            stamp = ln
        elif ln.strip():
            rows.append(ln.split("\t"))
    return rows, stamp


def stamp_tsv(path: pathlib.Path, root: pathlib.Path) -> None:
    lines = [x for x in path.read_text(encoding="utf-8").rstrip("\n").split("\n") if not x.startswith(HASH_HEAD)]
    ids = [x.split("\t")[0] for x in lines[1:]]
    path.write_text("\n".join([lines[0], table_hash(ids, root)] + lines[1:]) + "\n", encoding="utf-8")


def check_tsv(tsv_path: pathlib.Path, ex_path: pathlib.Path, root: pathlib.Path | None = None) -> list[tuple[str, str, str, str]]:
    exemptions = {}
    if ex_path.exists():
        raw = json.loads(ex_path.read_text(encoding="utf-8"))
        exemptions = raw.get("skills", {})
        for sid, info in exemptions.items():
            if not info.get("reason", "").strip():
                raise ValueError(f"例外表 {sid} 缺少 reason 说明")
    rows, stamp = read_tsv(tsv_path)
    all_errs = []
    if len(rows) < MIN_ROWS:
        all_errs.append(("F_ROWS", "-", "导出表", f"只有 {len(rows)} 行，少于 {MIN_ROWS}"))
    for r in rows:
        if len(r) < 4:
            all_errs.append(("F_COLS", r[0], "导出表", f"缺列（{len(r)} 列）"))
            continue
        all_errs.extend(check_row(r[0], r[1], r[2], r[3], exemptions))
        for x in (r[4].split(" | ") if len(r) > 4 else []):
            if RE_R7_ORDER.search(x) or RE_R7_WORD.search(x):
                all_errs.append(("R7_DETAIL", r[0], r[1], f"完整说明数字在前或有停用词：{x}"))
    if root is not None:
        if stamp != table_hash([r[0] for r in rows], root):
            all_errs.append(("F_STALE", "-", "导出表", "数据表改过、面板没重导：跑 导出技能面板.py --check"))
        all_errs.extend(check_old_numbers(rows, root))
        cats = json.loads((root / "01_Godot工程/modes/xiyou/tianqi_data/skill_categories.json").read_text(encoding="utf-8"))
        for sid, ov in cats.get("panel_overrides", {}).items():
            all_errs.extend(check_override(sid, ov))
    return all_errs


def run_self_test() -> int:
    """故意写坏一、三、四、五各一条，断言每条都能报红，且合规样本 0 报错。"""
    good = check_row(
        "99999", "合规示例", "玄技 · 全体 · 物理 · 寒冰",
        "消耗:最大魔法 10%　冷却 3 回合 | 等级:0 / 13　　熟练 0 / 6 | 极限:下次凡技或普攻伤害 +40% | 伤害:每段 物攻 ×1 · 2 段 · 浮动 ±25% | 附加:眩晕　30%　1 回合 | :首领改为「潮压」：伤害 −20% | :二阶后自动施放",
        {},
    )
    assert good == [], f"合规样本误报：{good}"

    good_split = check_row(
        "99998", "主其余示例", "玄技 · 全体 · 魔法 · 奥术",
        "消耗:最大魔法 20%　冷却 3 回合 | 伤害:主目标 每段 魔攻 ×2 ＋ 最大魔法 8% · 2 段 | :其余 每段 魔攻 ×1 ＋ 最大魔法 4% · 2 段",
        {},
    )
    assert good_split == [], f"主目标/其余合规样本误报：{good_split}"

    good_step = check_row(
        "99997", "每份刻度示例", "玄技 · 单体 · 物理",
        "消耗:最大魔法 20%　生命 20% | 伤害:物攻 ×1 | 附加:每少 10% 魔法 +3%（最多 +30%） | :耗全部护盾，每 10% 最大生命 +10%（上限 +30%） | :不可暴击",
        {},
    )
    assert good_step == [], f"每份刻度误报：{good_step}"

    cases = [
        ("R1_TOTAL", "伤害:每段 物攻 ×1（两段合计 ×2） · 2 段"),
        ("R1_DUP_HITS", "伤害:每段 物攻 ×1 · 3 段 · 2 段"),
        ("R1_VAR", "伤害:物攻 ×1，浮动±25%"),
        ("R1_MAIN_REST", "伤害:主目标 魔攻 ×2，其余 魔攻 ×1"),
        ("R1_PROSE", "伤害:每段 物攻 ×2 · 6 段；自己敏捷低于目标时 +30%"),
        ("R3_LEN30", "伤害:物攻 ×1 | 附加:这是一段故意超过三十个字用来验证附加单行超长拦截的测试文字内容"),
        ("R3_JARGON", "伤害:物攻 ×1 | 附加:命中时附加眩晕"),
        ("R3_JARGON", "伤害:物攻 ×1 | 附加:此技能为 1-30 技能"),
        ("R3_JARGON", "伤害:物攻 ×1 | 附加:你可以在战斗中切换模式"),
        ("R3_JARGON", "伤害:物攻 ×1 | 附加:强制释放变为一气化三千"),
        ("R3_DUP_TAG", "伤害:物攻 ×1 | 附加:水龙贯扫全体两段"),
        ("R3_TRUNC", "伤害:物攻 ×1 | 附加:未完待续…"),
        ("R4_RES", "消耗:最大MP 8% | 伤害:物攻 ×1 ＋ 生命上限 1%"),
        ("R5_SPACE", "伤害:物攻 ×1 | 附加:眩晕 30% 1回合"),
        ("R5_PM_SPACE", "伤害:物攻 ×1 · 浮动±25%"),
        # T893 第三轮核查自造的坏样本：原来一条都拦不住
        ("R1_NO_MULT", "伤害:单独判定暴击"),
        ("R1_NO_MULT", "伤害:"),
        ("R1_NO_MULT", "伤害:剥落 2 层金刚棘"),
        ("R1_EACH_SEG", "伤害:每段 物攻 ×1"),
        ("R1_EACH_SEG", "伤害:物攻 ×1 · 3 段"),
        ("R1_DUP_STAT", "伤害:物攻 ×1 ＋ 物攻 ×2"),
        ("R1_PCT_MULT", "伤害:物攻 ×99%"),
        ("R1_VAR", "伤害:每段 物攻 ×1 · 浮动 ±25% · 2 段"),
        ("R3_PCT_MULT", "伤害:物攻 ×1 | 附加:追击 物攻 ×150%"),
        ("R3_EACH_MULT", "伤害:物攻 ×1 | 附加:追击每段 魔攻 ×0.33"),
        ("R3_LEN30", "伤害:物攻 ×1 | 条件:这是一段故意超过三十个字用来验证条件单行超长拦截的测试文字内容"),
        ("R3_LEN30", "伤害:物攻 ×1 | 特质:这是一段故意超过三十个字用来验证特质单行超长拦截的测试文字内容"),
        ("R3_DUP_ROW", "伤害:物攻 ×1 | 附加:回复 10 TP | :回复 10 TP"),
        ("R3_NEAR_DUP", "伤害:物攻 ×1 | 条件:消耗 9 点残梦；本技能不获得残梦 | 附加:耗 9 点残梦"),
        ("R3_NEAR_DUP", "伤害:物攻 ×1 | 武器:剑或太刀 | 附加:限剑或太刀"),
        ("R3_JARGON", "伤害:物攻 ×1 | 附加:出手速度：0"),
        ("R3_JARGON", "伤害:物攻 ×1 | 附加:CD时间：5 回合"),
        ("R3_JARGON", "伤害:物攻 ×1 | 附加:45 级技能"),
        ("R3_TALK", "伤害:物攻 ×1 | 附加:有机会让敌人晕过去"),
        ("R3_TALK", "伤害:物攻 ×1 | 附加:30% 的概率使敌人眩晕"),
        ("R5_RES_SPACE", "伤害:物攻 ×1 | 附加:不另耗TP"),
        ("R5_RES_SPACE", "伤害:物攻 ×1 | 附加:回复 10TP"),
        ("R5_MINUS", "伤害:物攻 ×1 | 附加:承伤 -20%"),
        ("R4_RES", "伤害:物攻 ×1 | 附加:回复 10 点 TP"),
        ("R7_ORDER", "伤害:物攻 ×1 | 附加:全队回复 20% 生命、20 TP"),
        ("R7_ORDER", "消耗:最大魔法 20%　20% 生命 | 伤害:物攻 ×1"),
        ("R7_ORDER", "伤害:物攻 ×1 | 附加:回复 30% 的生命值及 50 TP"),
        ("R7_WORD", "伤害:物攻 ×1 | 附加:造成伤害的 15% 回血"),
        ("R7_WORD", "伤害:物攻 ×1 | 附加:纯粹伤害 是"),
        ("R7_CRIT", "伤害:物攻 ×1 | 附加:不暴击 | :不可暴击"),
        ("R7_ONCE", "消耗:每场一次　每场一次 | 伤害:物攻 ×1"),
        ("R3_BRACKET", "伤害:物攻 ×1 | 附加:追加「水龙"),
        ("R3_OLD_STAT", "伤害:物攻 ×1 | 附加:魔防 −10%"),
    ]
    for expect_rule, bad_body in cases:
        res = check_row("99900", "坏样本", "凡技 · 单体 · 物理", bad_body, {})
        got_rules = {e[0] for e in res}
        assert expect_rule in got_rules, f"未拦住 {expect_rule}！样本={bad_body} 实得={res}"
        print(f"  ✓ 故意写坏 [{expect_rule}] 成功报红：{bad_body}")
    ov_cases = [
        ("OV_DAMAGE", {"damage": ["两段合计 物攻 ×99%，浮动±25%"]}),
        ("OV_DAMAGE", {"damage": ["魔攻 ×999"]}),
        ("R3_JARGON", {"attach": ["命中时附加灼伤II，持续两回合…"]}),
        ("R3_TRUNC", {"attach": ["命中时附加灼伤II，持续两回合…"]}),
        ("R5_SPACE", {"cond": ["目标生命低于30% 时"]}),
    ]
    for expect_rule, bad_ov in ov_cases:
        got_rules = {e[0] for e in check_override("99900", bad_ov)}
        assert expect_rule in got_rules, f"覆写没拦住 {expect_rule}！样本={bad_ov} 实得={got_rules}"
        print(f"  ✓ 覆写写坏 [{expect_rule}] 成功报红：{bad_ov}")
    note, plan = "效果：命中使目标物防－30%，持续3回合", "目标物防 −10%（2回合）"
    assert old_numbers("1", "附加:命中使目标物抗－30%，持续 3 回合", note, plan), "旧数没拦住"
    assert not old_numbers("1", "附加:目标物抗 −10%　2 回合", note, plan), "新数误报"
    print("  ✓ 旧说明的数漏上面板 [R6_OLD_NUM] 成功报红")
    root = pathlib.Path(__file__).resolve().parents[1]
    none = pathlib.Path("/nonexistent")
    line = "\t".join(["%d", "招", "凡技 · 单体 · 物理", "伤害:物攻 ×1", ""])
    full = ["ID\t技能名\t标签\t面板行\t完整说明"] + [line % i for i in range(1, MIN_ROWS + 101)]
    with tempfile.TemporaryDirectory() as tmp:
        t = pathlib.Path(tmp) / "x.tsv"

        def rules(lines, stamp=True):
            t.write_text("\n".join(lines) + "\n", encoding="utf-8")
            if stamp:
                stamp_tsv(t, root)
            return {e[0] for e in check_tsv(t, none, root) if e[0].startswith("F_")}

        assert rules(full) == set(), "完整导出表误报"
        files = [("F_ROWS", full[:1], True), ("F_ROWS", full[:-500], True), ("F_COLS", full + ["9\t招\t凡技"], True), ("F_STALE", full, False)]
        for expect_rule, lines, st in files:
            assert expect_rule in rules(lines, st), f"文件级没拦住 {expect_rule}"
            print(f"  ✓ 导出表写坏 [{expect_rule}] 成功报红")
        # 改了数据表没重导：系数、旧说明各改一处，指纹都要变
        fake = pathlib.Path(tmp) / "r"
        dst = fake / "01_Godot工程/modes/xiyou/tianqi_data"
        dst.mkdir(parents=True)
        src = root / "01_Godot工程/modes/xiyou/tianqi_data"
        cats = (src / "skill_categories.json").read_text(encoding="utf-8")
        rework = json.loads((src / "skill_rework.json").read_text(encoding="utf-8"))
        (dst / "skill_categories.json").write_text(cats, encoding="utf-8")
        ids = ["7101", "7104"]
        base = table_hash(ids, root)
        for sid, edit in (("7104", lambda k: k["damage"].update(coef=k["damage"]["coef"] + 2)), ("7101", lambda k: k.update(desc=["效果：有机会让敌人晕过去"]))):
            one = json.loads(json.dumps(rework))
            edit(one["skills"][sid])
            (dst / "skill_rework.json").write_text(json.dumps(one, ensure_ascii=False), encoding="utf-8")
            assert table_hash(ids, fake) != base, f"改了 {sid} 指纹没变"
            print(f"  ✓ 改数据表不重导 [{sid}] 成功报红")
    print(f"SELF-TEST OK：全部 {len(cases) + len(ov_cases) + len(files) + 3} 条坏样本均红，3 条合规样本 0 报。")
    return 0


def main() -> int:
    root = pathlib.Path(__file__).resolve().parents[1]
    default_out = root / "04_验证/T893_技能类别/全技能面板导出.tsv"
    default_ex = root / "04_验证/T893_技能类别/面板校验例外.json"
    parser = argparse.ArgumentParser(description="导出并校验启封篇全库主动技能面板文字")
    parser.add_argument("--out", default=str(default_out), help="输出 TSV 路径")
    parser.add_argument("--exemptions", default=str(default_ex), help="例外登记 JSON 路径")
    parser.add_argument("--no-slot", action="store_true", help="不套占槽.py（仅在已外层占槽时用）")
    parser.add_argument("--check", action="store_true", help="导出后执行一、三、四、五硬校验")
    parser.add_argument("--check-only", action="store_true", help="仅校验现有 TSV，不重跑 Godot")
    parser.add_argument("--self-test", action="store_true", help="故意写坏各条规则，验证均能报红")
    parser.add_argument("--limit", type=int, default=40, help="最多打印前 N 条报错明细")
    args = parser.parse_args()

    if args.self_test:
        return run_self_test()

    if not args.check_only:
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
        rc = subprocess.call(cmd)
        if rc != 0:
            return rc
        stamp_tsv(pathlib.Path(args.out), root)

    if args.check or args.check_only:
        errs = check_tsv(pathlib.Path(args.out), pathlib.Path(args.exemptions), root)
        by_rule: dict[str, int] = {}
        for r, _, _, _ in errs:
            by_rule[r] = by_rule.get(r, 0) + 1
        if errs:
            print(f"PANEL CHECK FAILED：{len(errs)} 处违规，分布：{json.dumps(by_rule, ensure_ascii=False)}")
            for r, sid, nm, det in errs[: args.limit]:
                print(f"  [{r}] {sid} {nm} | {det}")
            if len(errs) > args.limit:
                print(f"  ... 其余 {len(errs) - args.limit} 处省略")
            return 1
        print("PANEL CHECK PASSED：全部主动招和覆写硬校验归零（0 处违规）")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
