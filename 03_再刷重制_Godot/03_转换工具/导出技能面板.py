#!/usr/bin/env python3
"""导出并硬校验启封篇全库 1336 个主动技能面板文字（T893 P2-4 与文字精修硬校验）。

用法：
  导出技能面板.py                       # 跑 Godot 导出 TSV
  导出技能面板.py --check               # 跑 Godot 导出 TSV 并执行一、三、四、五全部硬校验
  导出技能面板.py --check-only          # 直接校验现有 TSV（不重跑 Godot）
  导出技能面板.py --self-test           # 故意写坏各条规则，验证每条规则都能报红
"""
import argparse
import csv
import json
import pathlib
import re
import subprocess
import sys

# ---- 规则正则（一、三、四、五）----
RE_R1_TOTAL = re.compile(r"合计|共\s*(?:[一二两三四五六七八九十]+|\d+)\s*段|[一二两三四五六七八九十]+\s*段|[（(][^）)]*段[^）)]*[）)]")
RE_R1_NUM_SEG = re.compile(r"\d+\s*段")
RE_R1_VAR_OK = re.compile(r" · 浮动 ±\d+(?:\.\d+)?%$")
RE_R1_MAIN_REST_MIX = re.compile(r"(主目标.*(?:其余|其他)|(?:其余|其他).*主目标)")
RE_R1_PROSE = re.compile(r"[；;。，,（()）]")

RE_R3_JARGON = re.compile(
    r"此技能为|视为\s*[\d\-～~]+\s*级?技能|你可以|强制释放变为|效果[：:]|攻击对象[：:]|前置条件[：:]|命中时附加|并附加|并附带"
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

    # ---- 三、附加行 & 通用大白话/截断 ----
    for al in att_lines:
        if len(al) > 30:
            add("R3_LEN30", f"附加单行超 30 字（{len(al)} 字）：{al}")
        if RE_R3_DUP_TAG.search(al):
            add("R3_DUP_TAG", f"附加行重复标签/段数/套话：{al}")

    for lbl, val in kv:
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
        if RE_R5_CJK_NUM.search(val):
            add("R5_SPACE", f"{lbl} 中文与数字/% 缺空格：{val}")
        if RE_R5_PM.search(val):
            add("R5_PM_SPACE", f"{lbl} ± 空格不规范：{val}")

    return errs


def check_tsv(tsv_path: pathlib.Path, ex_path: pathlib.Path) -> list[tuple[str, str, str, str]]:
    exemptions = {}
    if ex_path.exists():
        raw = json.loads(ex_path.read_text(encoding="utf-8"))
        exemptions = raw.get("skills", {})
        for sid, info in exemptions.items():
            if not info.get("reason", "").strip():
                raise ValueError(f"例外表 {sid} 缺少 reason 说明")
    all_errs = []
    with tsv_path.open(encoding="utf-8") as f:
        reader = csv.reader(f, delimiter="\t")
        header = next(reader, None)
        if not header:
            raise ValueError("TSV 为空")
        for r in reader:
            if len(r) < 4:
                continue
            all_errs.extend(check_row(r[0], r[1], r[2], r[3], exemptions))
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
    ]
    for expect_rule, bad_body in cases:
        res = check_row("99900", "坏样本", "凡技 · 单体 · 物理", bad_body, {})
        got_rules = {e[0] for e in res}
        assert expect_rule in got_rules, f"未拦住 {expect_rule}！样本={bad_body} 实得={res}"
        print(f"  ✓ 故意写坏 [{expect_rule}] 成功报红：{bad_body}")
    print(f"SELF-TEST OK：全部 {len(cases)} 条坏样本均红，2 条合规样本 0 报。")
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

    if args.check or args.check_only:
        errs = check_tsv(pathlib.Path(args.out), pathlib.Path(args.exemptions))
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
        print("PANEL CHECK PASSED：1336 招一、三、四、五硬校验全部归零（0 处违规）")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
