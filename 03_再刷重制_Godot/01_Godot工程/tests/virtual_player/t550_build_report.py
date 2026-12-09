#!/usr/bin/env python3
"""【小A·T550】根据 matrix_all_r1.json 生成正式报告 T550_宝珠全角色矩阵报告.md。"""

import json
import statistics
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
IN_JSON = ROOT / "00_项目管理/归档/交付截图/luiluu_t550/matrix_all_r1.json"
OUT_MD = ROOT / "00_项目管理/归档/交付截图/luiluu_t550/T550_宝珠全角色矩阵报告.md"

ELEM_NAMES = {
    0: "无属性", 1: "物理", 2: "火焰", 3: "寒冰", 4: "大地", 5: "雷电",
    6: "自然", 7: "奥术", 8: "神圣", 9: "黑暗", 10: "治疗",
    11: "虚空", 12: "时空", 13: "空间", 14: "水", 15: "风",
}
SEG_META = [
    ("seg1", "段一(1~5层)", "R2(蕴灵)", False),
    ("seg2", "段二(6~11层)", "R3(通玄)", False),
    ("seg3", "段三(12~18层)", "R4(化境)", False),
    ("seg4", "段四(19~25层)", "R5(归真)", True),
    ("seg5", "段五(26~30层)", "R5(归真)", True),
    ("grad", "毕业(31~36层)", "R5(归真)", True),
]


def calc_stats(vals: list[float]) -> dict:
    return {
        "n": len(vals),
        "pass8": sum(1 for v in vals if v >= 8.0),
        "over35": sum(1 for v in vals if v > 35.0),
        "mean": statistics.mean(vals),
        "med": statistics.median(vals),
        "min": min(vals),
        "max": max(vals),
        "sd": statistics.pstdev(vals),
    }


WEAPON_FAMS = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 14, 15, 16, 17}


def fmt_inlaid(inlaid: list[dict], limit: int = 3) -> str:
    if not inlaid:
        return "无"
    w_only = [x for x in inlaid if int(x.get("fam", -1)) in WEAPON_FAMS]
    if not w_only:
        return "无"
    w_parts = [f"{x['name']}×{x['count']}" for x in w_only[:limit]]
    return "+".join(w_parts)


def main() -> int:
    data = json.loads(IN_JSON.read_text(encoding="utf-8"))
    rows = data["rows"]
    main_rows = [r for r in rows if not (int(r["actor_id"]) == 176 and str(r.get("form", "")) != "arm")]
    assert len(main_rows) == 158, f"expected 158 main rows, got {len(main_rows)}"

    lines: list[str] = []
    add = lines.append

    add("# T550 天启篇宝珠（2G，T518 续）全 158 角色矩阵量数与拆顶结论报告")
    add("")
    add("- **任务**：`T550`（宝珠全角色矩阵量数，T518 续；只管天启篇，西游档零改动）")
    add("- **依据**：T518 返修回执 11-26；预算稿 v0.17 六.3／六.5／九.5／九.6；D290（Kyo 11-26 事项 75：九.5 宝珠算一条线）；Kyo 11-26 事项 81（特性 22 小表 1/3/6/10/15%、小猫持剑翻倍照算封顶）；`天启篇_1至30层进度标尺_v0.2.md`；`CodexOrbs.json` `bands`（与 T673 核同值）；公共规矩 v1.8＋附则 A、E。")
    add("- **探针与原始归档（仓内相对路径）**：")
    add("  - 只读探针：`03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t550_orb_matrix_probe.{gd,gd.uid,tscn}`（继承 `vp_test_mode_guard.gd`，全部分片均打印 `VP_TEST_MODE|entry=t550_orb_matrix_probe|real=false|isolated=false`，0 报错，Dummy 音频，独立临时 HOME）")
    add("  - 分片运行与报告脚本：`03_再刷重制_Godot/01_Godot工程/tests/virtual_player/t550_run_matrix.py`、`t550_build_report.py`")
    add("  - 全量逐格原始数据：`00_项目管理/归档/交付截图/luiluu_t550/matrix_all_r1.json`（全 158 名可玩角色主格＋176 屠苏 4 形态共 161 行 × 6 层段 × 3 种子）")
    add("")

    add("## 一、量数口径与可达层段")
    add("")
    add("### 1.1 各层段宝珠可达阶（严格对齐 `CodexOrbs.bands` 与进度标尺 v0.2）")
    add("")
    add("| 层段 | 代表层 | 等级 / 装备需求 | 神秘珠层段（`CodexOrbs.bands`） | 最高可达阶 | 5阶归真开放（验 8%～35%） | 基准防御通过率目标 |")
    add("| --- | --- | --- | --- | --- | --- | --- |")
    add("| 段一(1~5层) | F5 | Lv15 / req 15 | 1~6层 3027 尘封 `[85,15,0,0,0]` | **2 阶（蕴灵）**：元素+5%、属性+2%、小表+3% | 过渡段（只验逐档变大） | 88% |")
    add("| 段二(6~11层) | F11 | Lv30 / req 30 | 7~12层 3028 灵蕴 `[25,60,15,0,0]` | **3 阶（通玄）**：元素+6%、属性+3%、小表+6% | 过渡段（只验逐档变大） | 82% |")
    add("| 段三(12~18层) | F18 | Lv48 / req 48 | 13~18层 3029 玄藏 `[0,25,60,15,0]` | **4 阶（化境）**：元素+8%、属性+5%、小表+10% | 过渡段（只验逐档变大） | 75% |")
    add("| 段四(19~25层) | F25 | Lv65 / req 65 | 19~25层 3030 天封 `[0,0,25,60,15]` | **5 阶（归真）**：元素+10%、属性+6%、小表+15% | **已开放** | 68% |")
    add("| 段五(26~30层) | F30 | Lv75 / req 75 | 26~30层 3031 太初 `[0,0,0,35,65]` | **5 阶（归真）**：元素+10%、属性+6%、小表+15% | **已开放** | 60% |")
    add("| 毕业(31~36层) | F36 | Lv80 / req 75 | 26~99层 3031 太初 `[0,0,0,35,65]` | **5 阶（归真）**：元素+10%、属性+6%、小表+15% | **已开放** | 60% |")
    add("")
    add("> 注：`CodexOrbs.bands` 与 N03 进度标尺在 6 层、12 层差一档的边界观测已由 T673 记档；本单按各段代表末层（5/11/18/25/30/36）取阶，不改 `drop_table.json` 与 `tianqi_drop.gd`。纯 2G 量数关闭 3B 化刃（`XTianqiBrandRealm.LINKS_ENABLED = false`）。")
    add("")
    add("### 1.2 实验组、对照组与合法组合穷举说明")
    add("")
    add("1. **合法镶嵌与穷举最优（吸取 T679 核查 P1 教训）**：全部宝珠均经真实 `XOrbs.apply` 镶入合法孔位（武器／副手／神器为武器宝珠孔各 3 孔，每件同类最多 1 颗；常规防具与法宝为防具宝珠孔各 2 孔；`178 哈基米` 按真实槽位无副手，持剑×2＋神器×1 实测）。对每格在完备武器族候选集（角色循环内全部出现过的元素族 ∪ `{14 鹰眼, 15 灵慧}`，多系另补 `8 幽影`）上**穷举全部大小 1～3 的子集**，同时搭配防具 4 族（10 玄甲、11 长生、12 藏气、13 流风），分别取不计暴击最优与含暴击期望最优（例如 `169 黄泉` 若强制满 3 族装鹰眼会令物攻越过 `2×幸运` 阈值掉段反亏 −24.5%，穷举大小 1～3 后自动选纯雷霆 3 颗达 +16.56%；`102 碧霄` 段一选出单族后由 6.12% 升至 18.85%）。全部 158 人（161 行）× 6 层段 × 3 种子均由当前穷举 1～3 探针完整跑完；`71 诸葛孔明`、`88 西西卡` 因元素系多单人 6 段超 300 秒，已按只读 `--segments` 拆成每批 2 层段、每批严格限时 300 秒全部跑完（不估数，并已抽 `102 碧霄` 校验拆层段合并与整跑逐字段完全一致）。")
    add("2. **两套养成环境（严格遵循预算稿九.5「在基准配和极品最优配两处验」）**：")
    add("   - **极品最优配（`opt`，试验分支 `CAP_NINE = false, SPLIT_CAPS = true`）**：最严验 **8% 下限**。武器带 T451 满档元素增幅（毕业 +50%）、法宝 +10%、防具带 3 条 4 阶极品元素词条（+66%）＋2 条属性词条＋终伤／技能伤／爆伤 4 阶极品词条、段四起带满阶成长神器「头顶」（八项 +30%，白板归零）。")
    add("   - **基准配（`bench`，养成 80%，试验分支 `CAP_NINE = false, SPLIT_CAPS = true`）**：最严验 **35% 上限**。武器 +35%、法宝 +10%、1 条 3 阶上品元素词条、1 条 3 阶属性词条、终伤／技能伤 3 阶上品词条、神器「头顶」+24%（80%）。")
    add("3. **双对照**：")
    add("   - **旧规则对照（`ctrl_old`）**：在 `opt` 完全同装同种子下打开 `XTianqiLedger.CAP_NINE = true`（保留现网九线合用封顶 `element=30%`、`param=30%`、`bonus=35%`）。")
    add("   - **现网 2H 共鸣对照（`with_2h`）**：在 `opt` 拆 `CAP_NINE = false` 时保留未重做的 2H `orb-sets`（2 件 +30%／3 件 +50% 进终伤池），专门检验拆终伤顶前的漏口风险。**注意**：`with_2h` 直接沿用纯 2G 含暴击最优配法，未专门搜索使 2H 共鸣最大化的组合，因此报出的是**下沿，不是最坏情况**。")
    add("4. **循环与防御口径说明**：攻击循环按「该角色去重后的全部伤害招各放一次 × 段数（含 169 黄泉 `tq_extra_hits`）」算，3 种子走 CRN 耦合流控制伤害浮动，非实战出招频率分布；暴击期望按角色真实面板暴击率 `a.cri`（含 O-421 天道诅咒常驻 +50% 暴击）对可暴击招真算 `(1−cri)·非暴 + cri·暴击`。坦克有效生命按 **50% 物理＋50% 魔法混合防御通过率**（`EHP = MHP / (0.5·p_pass + 0.5·m_pass)`）计算，物魔两路均覆写。")
    add("")

    add("## 二、全 158 角色 × 6 层段矩阵总览（试验分支纯 2G，0 剔除）")
    add("")
    add("### 2.1 六层段总表（主格 158 人，极品最优配 `opt`，纯 2G 不含 2H 共鸣）")
    add("")
    add("| 层段 | 最高阶 | 口径 | 过线(≥8%) | 过渡段(<8%) | 已开放未过(第三态) | 超35%人数 | 均值 | 中位数 | 最小～最大 |")
    add("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    for skey, sname, rlbl, gopen in SEG_META:
        for clbl, vals_fn, st_key in [
            ("宝珠单线·不计暴击(`line_nc`)", lambda r, s=skey: r["segments"][s]["line_2g"]["nc_med"], "status_line_nc"),
            ("宝珠单线·含暴击(`line_exp`)", lambda r, s=skey: r["segments"][s]["line_2g"]["exp_med"], "status_line_exp"),
            ("拆分对照·纯元素增幅(`elem_amp`)", lambda r, s=skey: r["segments"][s]["elem3"]["amp_med"], "status_elem_amp"),
            ("拆分对照·纯属性不含暴击(`attr_nc`)", lambda r, s=skey: r["segments"][s]["attr3_nc"]["nc_med"], "status_attr_nc"),
        ]:
            vals = [vals_fn(r) for r in main_rows]
            st = calc_stats(vals)
            trans = sum(1 for r in main_rows if r["segments"][skey][st_key] == "过渡段")
            fail3 = sum(1 for r in main_rows if r["segments"][skey][st_key] == "已开放但没有合格配法")
            add(f"| {sname} | {rlbl} | {clbl} | **{st['pass8']}/158** | {trans} | **{fail3}** | {st['over35']} | {st['mean']:.2f}% | {st['med']:.2f}% | {st['min']:.2f}%～{st['max']:.2f}% |")
    seg_meds = {
        skey: statistics.median([r["segments"][skey]["line_2g"]["nc_med"] for r in main_rows])
        for skey, _, _, _ in SEG_META
    }
    add("")
    add(
        f"> **逐段递增核查**：段一（R2，中位数 {seg_meds['seg1']:.2f}%）→ 段二（R3，{seg_meds['seg2']:.2f}%）→ 段三（R4，{seg_meds['seg3']:.2f}%）→ 段四（R5，{seg_meds['seg4']:.2f}%）逐阶单调上升；段四→段五微降约 1.0 个百分点（{seg_meds['seg4']:.2f}%→{seg_meds['seg5']:.2f}%，毕业 {seg_meds['grad']:.2f}%）是因为两段宝珠同为 5 阶归真上限，而段五起基线武器增幅由 45% 升至 50%、随机元素词条由 3 阶升至 4 阶（稀释分母变大，非宝珠数值回退）。"
    )
    add("")

    add("### 2.2 毕业档（31～36 层）逐种子统计分布（全部 158 人计入，0 剔除）")
    add("")
    add("| 环境与口径 | 种子 | 过线(≥8%) | 超35% | 均值 | 中位数 | 最小～最大 | 标准差 | 剔除说明 |")
    add("| --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    seed_rows = [
        ("极品最优 `opt` · 宝珠单线不计暴击", lambda r, si: r["segments"]["grad"]["line_2g"]["nc_seeds"][si], lambda r: r["segments"]["grad"]["line_2g"]["nc_med"]),
        ("极品最优 `opt` · 宝珠单线含暴击", lambda r, si: r["segments"]["grad"]["line_2g"]["exp_seeds"][si], lambda r: r["segments"]["grad"]["line_2g"]["exp_med"]),
        ("基准配 `bench` (80%) · 宝珠单线不计暴击", lambda r, si: r["segments"]["grad"]["bench"]["line_nc_seeds"][si], lambda r: r["segments"]["grad"]["bench"]["line_nc_med"]),
        ("基准配 `bench` (80%) · 宝珠单线含暴击", lambda r, si: r["segments"]["grad"]["bench"]["line_exp_seeds"][si], lambda r: r["segments"]["grad"]["bench"]["line_exp_med"]),
        ("极品最优 `opt` · 拆分纯元素增幅", lambda r, si: r["segments"]["grad"]["elem3"]["amp_seeds"][si], lambda r: r["segments"]["grad"]["elem3"]["amp_med"]),
        ("极品最优 `opt` · 拆分纯属性不含暴击", lambda r, si: r["segments"]["grad"]["attr3_nc"]["nc_seeds"][si], lambda r: r["segments"]["grad"]["attr3_nc"]["nc_med"]),
    ]
    for label, s_fn, m_fn in seed_rows:
        for si in range(3):
            st = calc_stats([s_fn(r, si) for r in main_rows])
            add(f"| {label} | 种子 {si+1} | {st['pass8']}/158 ({st['pass8']/158*100:.1f}%) | {st['over35']} | {st['mean']:.2f}% | {st['med']:.2f}% | {st['min']:.2f}%～{st['max']:.2f}% | {st['sd']:.2f}% | 没剔除，全部计入 |")
        stm = calc_stats([m_fn(r) for r in main_rows])
        add(f"| {label} | **三种子中位数汇总** | **{stm['pass8']}/158 ({stm['pass8']/158*100:.1f}%)** | **{stm['over35']}** | **{stm['mean']:.2f}%** | **{stm['med']:.2f}%** | **{stm['min']:.2f}%～{stm['max']:.2f}%** | **{stm['sd']:.2f}%** | 没剔除，全部计入 |")
    add("")

    add("### 2.3 旧规则合用封顶对照（`CAP_NINE=true`）与现网未重做 2H 共鸣对照（毕业档 158 人）")
    add("")
    add("| 对照组 | 过线(≥8%) | 超35% | 均值 | 中位数 | 最小～最大 | 核心含义 |")
    add("| --- | --- | --- | --- | --- | --- | --- |")
    ctrl_specs = [
        ("旧规则 `ctrl_old` · 纯元素增幅", [r["segments"]["grad"]["ctrl_old"]["elem_amp_med"] for r in main_rows], "武器+50%占满 `nine_cap.element=30%`，158/158 元素珠增幅归零"),
        ("旧规则 `ctrl_old` · 纯属性不含暴击", [r["segments"]["grad"]["ctrl_old"]["attr_nc_med"] for r in main_rows], "神器「头顶」+30%占满 `nine_cap.param=30%`，155/158 归零（仅 93 炭治郎无法穿头顶留 18.09%，70/90 微余 0.35%）"),
        ("旧规则 `ctrl_old` · 宝珠单线不计暴击", [r["segments"]["grad"]["ctrl_old"]["line_nc_med"] for r in main_rows], "**157/158 不及 8%（155 人直接 0.00%）**——不拆合用顶则宝珠元素与属性基本白镶"),
        ("旧规则 `ctrl_old` · 宝珠单线含暴击", [r["segments"]["grad"]["ctrl_old"]["line_exp_med"] for r in main_rows], "唯一未被旧顶拦掉的是鹰眼暴击率（不进 `param_cap`），中位数 +18.9%"),
        ("现网未重做 2H `with_2h` · 不计暴击（下沿）", [r["segments"]["grad"]["with_2h"]["nc_med"] for r in main_rows], "**158/158 爆超 35%**（沿用 2G 含暴击最优配，为下沿非最坏情况；`orb-sets` 2/3 件给 +30%/+50% 无顶终伤）"),
        ("现网未重做 2H `with_2h` · 含暴击（下沿）", [r["segments"]["grad"]["with_2h"]["exp_med"] for r in main_rows], "**158/158 爆超 35%**（下沿已达最高 +143.0%，拆终伤顶前必须等 T674 重做 2H）"),
    ]
    for lbl, vals, note in ctrl_specs:
        st = calc_stats(vals)
        add(f"| {lbl} | {st['pass8']}/158 | {st['over35']} | {st['mean']:.2f}% | {st['med']:.2f}% | {st['min']:.2f}%～{st['max']:.2f}% | {note} |")
    add("")
    add("> 注：现网 2H 对照（`with_2h`）直接沿用纯 2G 含暴击最优配法，未专门搜索使 2H 共鸣最大化的组合，因此报出的是**下沿，不是最坏情况**（例如 14 名单系／满暴角色在穷举 1～3 选出少于 3 族时仅触发 2 件 +30%，若刻意凑满 3 族触发 3 件 +50% 数值会更高）。")
    add("")

    add("### 2.4 特殊角色群补充实测（176 屠苏 4 形态、10 名坦克守珠、32 名治疗角色、178 哈基米、93 炭治郎）")
    add("")
    add("1. **176 屠苏四形态（全过 8% 线）**：")
    add("   - `屠苏`（全招）：opt 不计暴击 **+29.02%** / 含暴击 **+59.85%** / bench **+36.07%** / 旧顶 **0.00%**")
    add("   - `屠苏[arm]`：opt 不计暴击 **+29.02%** / 含暴击 **+59.85%** / bench **+36.07%** / 旧顶 **0.00%**")
    add("   - `屠苏[body]`：opt 不计暴击 **+29.03%** / 含暴击 **+59.86%** / bench **+36.08%** / 旧顶 **0.00%**")
    add("   - `屠苏[support]`：opt 不计暴击 **+29.02%** / 含暴击 **+59.84%** / bench **+36.06%** / 旧顶 **0.00%**")
    add("2. **10 名坦克角色守珠（3×玄甲 + 3×长生，防具孔合法满镶，按 50% 物理＋50% 魔法混合防御通过率算有效生命）**：")
    tanks = [r for r in main_rows if r["role"] == "坦克"]
    add("   - **10/10 全部过 8% 有效生命线且稳在 35% 以内**：拆顶试验分支下，全部 10 名坦克（27 齐格鲁德、39 沙和尚、60 马宝国、74 陈、89 虎姐、102 碧霄、107 岩王爷、119 糖粉毛、128 不摇碧莲、131 压力怪）**最大生命 +13.85%、物防、魔防各 +13.85%、混合有效生命 EHP +21.73%、每回合生命回复 +45.00%**；")
    add("   - **10 人同为 +21.73% 的原因说明**：探针算受击防御通过率时，参考攻击取的是该角色自己的物防、魔防均值（`ref_atk = (def0 + mdf0) / 2`），当最大生命与物防、魔防同比例提升（均 +13.85%）时，防御公式里的角色物防、魔防底数相互约掉，因此 10 人得出同一理论增幅比例，并非逐人量出的个体差异。")
    add("   - **旧规则对照（`CAP_NINE=true`）**：10/10 坦克的 **最大生命（MHP）、物防、魔防（DEF/MDF）、EHP 增益全部被 `param_cap` 压成 0.00%**（仅 HRG +45% 保留）。")
    heals = [r for r in main_rows if r["segments"]["grad"]["heal"]]
    hvals = [r["segments"]["grad"]["heal"]["heal_med"] for r in heals]
    hpass = sum(1 for v in hvals if v >= 8.0)
    add(f"3. **含主动治疗技能的角色（{len(heals)} 人，3×春泽：治疗效果 +30% ＋ MAT +18% ＋ MHP +18%）**：")
    add(f"   - **{hpass}/{len(heals)} 过 8% 线**（中位数 **+{statistics.median(hvals):.2f}%**，最大 **+{max(hvals):.2f}%**；余 4 人［69 花木兰、102 碧霄、107 岩王爷、131 压力怪］的治疗招均为不吃治疗加成的 0% 个例，且四人输出／坦克口径均已过线）。")
    r178 = next(r for r in main_rows if int(r["actor_id"]) == 178)
    g178 = r178["segments"]["grad"]
    w178_nc = fmt_inlaid(g178["line_2g"]["inlaid_nc"])
    w178_exp = fmt_inlaid(g178["line_2g"]["inlaid_exp"])
    add(f"4. **178 哈基米（无副手槽，持剑翻倍 ×2 ＋ 神器 ×1，封顶照算）**：武器孔仅 2 件仍通过持剑翻倍完整吃满 3 颗额度，最优武器珠组合不计暴击 `{w178_nc}`、含暴击 `{w178_exp}`（＋防具 4 族），opt 不计暴击 **+{g178['line_2g']['nc_med']:.2f}%**、含暴击 **+{g178['line_2g']['exp_med']:.2f}%**、bench **+{g178['bench']['line_nc_med']:.2f}%**、旧顶 **0.00%**，验证 Kyo 事项 81 持剑翻倍＋封顶规则无异常。")
    r93 = next(r for r in main_rows if int(r["actor_id"]) == 93)
    g93 = r93["segments"]["grad"]
    add(f"5. **93 炭治郎（结构性观测，不改代码）**：全库 158 人中唯一缺少防具类型 `12`（`atypeId=12`）的角色，无法装备「心之钢／利维坦／狂妄／无我／头顶」5 件成长神器，只能穿 `atypeId=2` 纪念神器（如 5198）凑第 3 个武器宝珠孔；也因此未带「头顶」+30% 属性，毕业 opt **+{g93['line_2g']['nc_med']:.2f}%**、旧顶对照仍留 **+{g93['ctrl_old']['line_nc_med']:.2f}%**。报给角色／装备车道确认是否补 `atypeId=12`。")
    add("")

    add("## 三、对照预算稿九.5 判定与移交 T687 结论（验收第 2 条）")
    add("")
    add("### 3.1 结论一：属性合用封顶（`tianqi_ledger.gd` `param_cap`）—— 宝珠侧【可拆】，移交 T687")
    add("")
    add("1. **满足预算稿九.5 与 D290 全部拆顶前置（下限 158/158 全过，0 第三态）**：")
    add("   - D290 已拍板「宝珠算一条线（元素珠不对口的角色，属性珠过线也算过）」。在此口径下，段四、段五、毕业三个 5 阶已开放层段均为 **158/158（100.0%）全过 8% 线，0 人进入第三态**（毕业极品最优配不计暴击最小 **+9.31%**［155 病娇］、中位数 **+27.80%**；无属性／虚空／空间角色 155/180/181/182 全部靠属性珠过线 +9.31%～+13.90%；169 黄泉靠纯雷霆 3 颗避开物攻阈值过线 +16.56%；10/10 坦克守珠 EHP +21.73% 全过）。")
    add("   - 对比拆成「纯元素」「纯属性」两条线：纯元素有 26/158 不及 8%（无属性/空间/多系杂伤角色），纯属性不含暴击有 26/158 不及 8%（双攻或低单属性占比角色），实测再次印证 D290「宝珠合算一条线」拍板合理。")
    add("2. **旧属性合用封顶（`param_cap`）与元素合用封顶（`nine_cap.element`）必须拆**：")
    add("   - 旧顶开着时，满阶「头顶」（+30%）直接吞光 `nine_cap.param=30%`，T451 武器（+50%）直接吞光 `nine_cap.element=30%`，导致 **155/158 名角色的宝珠属性与元素增伤实际归零（0.00%）**，10/10 坦克守珠有效生命也归零（0.00%）。")
    opt_exp_st = calc_stats([r["segments"]["grad"]["line_2g"]["exp_med"] for r in main_rows])
    bench_exp_st = calc_stats([r["segments"]["grad"]["bench"]["line_exp_med"] for r in main_rows])
    opt_nc_st = calc_stats([r["segments"]["grad"]["line_2g"]["nc_med"] for r in main_rows])
    bench_nc_st = calc_stats([r["segments"]["grad"]["bench"]["line_nc_med"] for r in main_rows])
    attr_nc_st = calc_stats([r["segments"]["grad"]["attr3_nc"]["nc_med"] for r in main_rows])
    with2h_nc_st = calc_stats([r["segments"]["grad"]["with_2h"]["nc_med"] for r in main_rows])
    with2h_exp_st = calc_stats([r["segments"]["grad"]["with_2h"]["exp_med"] for r in main_rows])
    crit_deltas = sorted(
        r["segments"]["grad"]["line_2g"]["exp_med"] - r["segments"]["grad"]["line_2g"]["nc_med"]
        for r in main_rows
    )
    crit_d_med = statistics.median(crit_deltas)
    crit_d_p90 = crit_deltas[int(len(crit_deltas) * 0.9)]
    crit_d_max = max(crit_deltas)

    add(f"   - 拆掉 `param_cap` 后，宝珠属性本身已由 `XTianqiOrbs.ATTR_CAP = true`（同项属性跨族全身只算最高 3 颗，单属性封顶 +18%）锁死，单独只给 **+{attr_nc_st['min']:.2f}%～+{attr_nc_st['max']:.2f}%（中位数 +{attr_nc_st['med']:.2f}%）**，绝不会失控。")
    add("3. **本单不自行改 `tianqi_ledger.gd` 拆顶开关**：照派单分工，保持 `CAP_NINE = true` 现状，将本报告与原始数据 `matrix_all_r1.json` 移交 **T687**（拆 N07 旧顶续卡）汇总四矩阵后统一拆顶。")
    add("")

    add("### 3.2 结论二：移交 T687 的终伤顶硬拦截（T674）与独立的鹰眼暴击率拍板项")
    add("")
    add("1. **硬拦截 ①（T687 拆终伤顶前置，等 T674，与鹰眼脱钩）：2H 宝珠共鸣 (`orb-sets`) 尚未重做**。")
    add("   - 现状：`damage_ledger.json` 里 `split_caps.lines.orb` 只有 `element_pct: 30` 和 `hrg_pct: 45`，**没有 `bonus_pct`**；而 `damage.gd` 的 `orb-sets` 仍给 2 件 +30%、3 件 +50% 终伤。")
    add(f"   - 实测（下沿，非最坏情况）：一旦拆掉 `CAP_NINE` 终伤顶，`with_2h` 下沿已令 **158/158 全员飙升至 +{with2h_nc_st['min']:.2f}%～+{with2h_nc_st['max']:.2f}%（中位数 +{with2h_nc_st['med']:.2f}%，含暴击中位数 +{with2h_exp_st['med']:.2f}%）**；若专门凑满 3 件共鸣，最坏情况更高。")
    add("   - **给 T687 的操作要求**：拆 `param_cap`（属性顶）和 `element`（元素顶）可直接推进；**拆 `CAP_NINE` 终伤顶之前，必须等 T674（2H 宝珠共鸣重做）完成，或先在 `split_caps.lines.orb` 补 `bonus_pct: 0` 兜住**。该项拦截只与 T674 有关，与下面的鹰眼暴击率完全脱钩（暴击率不进终伤顶）。")
    add("2. **超 35% 线待 Kyo 拍板 ②（独立事项，不阻塞 T687 拆终伤顶）：鹰眼暴击率（Kyo 11-26 事项 81 亲口定为 5 阶每颗 +15%、3 颗 +45%）**。")
    add(f"   - 不计暴击率时：极品最优配仅 **{opt_nc_st['over35']}/158** 极轻微越 35%（16 克莱德、100 云霄均为 35.28%，因治疗伤害无元素词条稀释）；**基准配 80% 已有 {bench_nc_st['over35']}/158 超 35%**（落在 35.07%～{bench_nc_st['max']:.2f}%，中位数 {bench_nc_st['med']:.2f}%）。")
    add(f"   - **计入鹰眼暴击率后**：天启篇 117 名角色基础暴击率在 50%～70%（另有 25 人原本即满暴），3 颗 5 阶鹰眼加 +45% 暴击率使绝大多数角色满暴，暴击率单独带来的伤害增量（极品配含暴击减不计暴击）中位数 **+{crit_d_med:.1f} 个百分点**、九成人在 **{crit_d_p90:.1f} 个百分点**以内、最高 **+{crit_d_max:.1f} 个百分点**；整条宝珠线随之在极品最优配达到 **{opt_exp_st['over35']}/158 超 35%（中位数 {opt_exp_st['med']:.2f}%，最高 {opt_exp_st['max']:.2f}%）**、基准配达到 **{bench_exp_st['over35']}/158 超 35%（中位数 {bench_exp_st['med']:.2f}%，最高 {bench_exp_st['max']:.2f}%）**。详见下节拍板卡。")
    add("")

    add("## 四、给 Kyo 的拍板卡（鹰眼暴击率与宝珠 35% 上限）")
    add("")
    add(f"1. **要定什么**：五阶鹰眼宝珠目前每颗加 15% 暴击率（三颗 +45%），和元素伤、属性加成叠在一起后，158 名角色里有 **{opt_exp_st['over35']} 人**（极品装备）到 **{bench_exp_st['over35']} 人**（八成基准装备）整条宝珠线总收益超过 35% 预算线，中位数 **+{opt_exp_st['med']:.1f}%～+{bench_exp_st['med']:.1f}%**，最高 **+{opt_exp_st['max']:.1f}%～+{bench_exp_st['max']:.1f}%**。现在要定的是：要不要把鹰眼的暴击率压低，还是保留每颗 15%、把宝珠按超线特例算？")
    add(f"2. **怎么来的**：你 11-26 事项 81 亲口定了回复、暴击、命中、闪避五阶统一每颗 15%（三颗 45%）。天启篇里 117 名角色基础暴击率本来就在 50%～70%（另有 25 人本来就满暴），三颗五阶鹰眼直接加 45% 暴击率，绝大多数人因此满暴；实测单靠暴击率这一项带来的伤害增量，中位数是 **+{crit_d_med:.1f} 个百分点**，九成人在 **{crit_d_p90:.1f} 个百分点**以内，最高 **+{crit_d_max:.1f} 个百分点**。如果不算暴击率、只看元素伤和属性加成，极品装备下只有 **{opt_nc_st['over35']}/158** 人微超 35%（中位数 **+{opt_nc_st['med']:.1f}%**，最高 **+{opt_nc_st['max']:.1f}%**），但**八成基准装备下本来就已有 {bench_nc_st['over35']}/158 人超 35%（中位数 +{bench_nc_st['med']:.1f}%，最高 +{bench_nc_st['max']:.1f}%）**。")
    add("3. **两个选项**：")
    add(f"   - **选项 A（把鹰眼暴击率改回原预算五阶每颗 3%、三颗 9%；长生回血、藏气回蓝保留 15%）**：**这会推翻你 11-26 事项 81 亲口定的暴击每颗 15%**（那次同时定的命中、闪避每颗 15% 没进伤害表、这次没有改动依据，默认保留；如果你要把暴击、命中、闪避三个一并改回 3%，回复里顺口说一声就行）。")
    add(f"     - **后果**：能砍掉满暴带来的大部分溢伤（当前暴击增量中位数 +{crit_d_med:.1f}、最高 +{crit_d_max:.1f} 个百分点），但不会把全员都压回 35% 以内——因为**不计暴击时，八成基准装备下本来就已有 {bench_nc_st['over35']}/158 人超 35%（最高 +{bench_nc_st['max']:.1f}%）**，只压鹰眼暴击率后基准装备仍会有一批人超 35%，这批边缘超线后续还要另决定是放行还是继续收口（具体超线人数和分布待改表后实量，这里不估数）。")
    add(f"   - **选项 B（保留你 11-26 事项 81 定的全部每颗 15% 不改，把宝珠单线约五成收益登记为 35% 线的特例）**：")
    add(f"     - **后果**：所有宝珠照你定过的数生效，不翻旧账；代价是 {opt_exp_st['over35']}～{bench_exp_st['over35']} 名角色的宝珠总收益达到 +{opt_exp_st['med']:.1f}%～+{bench_exp_st['max']:.1f}%，后续重标怪物血量和全局倍率时必须把这套实测收益算进去，不能再按 35% 算宝珠。")
    add("4. **取舍建议**：如果要尽量保住「单线不超 35%」的预算盘子，选 **A**（或自报一个每颗 5%～6% 的中间档），同时接受基准装备那批边缘超线后续再处理；如果要保住 11-26 定下的满暴手感、不回头改小表，选 **B**，把约五成收益计入后续怪物血量。")
    add("5. **不定会怎样**：宝珠下限全 158 人都已达标，拆属性和元素旧封顶可以直接往下推；拆终伤旧封顶等的是「宝珠共鸣重做」，暴击率不进终伤封顶，跟鹰眼怎么定无关，不会因为这里还没定就卡住拆终伤封顶或别的工作。")
    add("6. **怎么回**：直接回 **A**（若连命中、闪避也一起改回 3%，补一句说明）、回 **B**，或者直接报一个你想要的五阶单颗暴击率数字（比如 5% 或 6%）。本单未改任何宝珠数值表，等你定完再改表重测。")
    add("")

    add("## 五、T518 复核 P3-5 两处代码小修摘要（验收第 3 条）")
    add("")
    add("1. **`modes/xiyou/core/tianqi_ledger.gd`**：抽共用 `_dropped_orbs_map(a)` 并在调 `XOrbs.cap_drops` 前按 `XTianqiGear.mount_on()` 先滤掉普通坐骑（与 `XTianqiGear.stat_list` 严格同口径）；`param_cap` 改为复用 `_dropped_orbs_map(a)` 与 `_orb_trait_dropped`，同步覆盖 `actor_element_rate` 与 `cap_actor_hrg`，修复老档坐骑镶高阶同族珠把身上第 3 件误踢出计额的问题。西游档零改动。")
    add("2. **`modes/xiyou/core/tianqi_orbs.gd`**：新增 `_cache_sig` 与 `_sync_cache()`，在 `config()`、`new_rec()`、`item_view()` 入口自动检测 `SMALL_ON`／`ATTR_CAP` 运行期切换并触发 `clear_cache()`，避免切换开关后读到过期缓存。")
    add("3. **新增专项断言（`tests/xiyou_tianqi_orbs.gd`）**：新增 `t550_p35_small_on_runtime_cache`、`t550_p35_attr_cap_runtime_cache`、`t550_p35_param_cap_filters_mount`、`t550_p35_hrg_filters_mount` 4 条断言，场景由 56/56 增至 **60/60** 全过。")
    add("")

    add("## 六、全 158 角色（161 行）× 6 层段宝珠矩阵明细（纯 2G，0 剔除）")
    add("")
    add("> 各层段列为极品最优配 `opt` 下「宝珠单线不计暴击 / 含暴击期望」3 种子中位数（%）；毕业列附 3 种子明细、基准配 `bench` 不计暴击、拆分 `elem_amp / attr_nc`、旧顶对照 `ctrl_old`（`CAP_NINE=true`）与最优武器宝珠组合。完整原始 JSON 见 `00_项目管理/归档/交付截图/luiluu_t550/matrix_all_r1.json`。")
    add("")
    add("| ID | 角色 | 定位/档 | 主系(占比) | 段一(nc/exp) | 段二(nc/exp) | 段三(nc/exp) | 段四(nc/exp) | 段五(nc/exp) | 毕业nc(s1/s2/s3) | 毕业exp(s1/s2/s3) | 毕业bench(nc) | 拆分(elem/attr) | 旧顶(nc/exp) | 毕业最优武器珠(nc) | 判定(nc) |")
    add("| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |")
    for r in rows:
        g = r["segments"]["grad"]
        dom_n = ELEM_NAMES.get(int(g["dom_eid"]), str(g["dom_eid"]))
        s1 = r["segments"]["seg1"]["line_2g"]
        s2 = r["segments"]["seg2"]["line_2g"]
        s3 = r["segments"]["seg3"]["line_2g"]
        s4 = r["segments"]["seg4"]["line_2g"]
        s5 = r["segments"]["seg5"]["line_2g"]
        gl = g["line_2g"]
        gb = g["bench"]
        gc = g["ctrl_old"]
        ncs = "/".join(f"{x:.1f}" for x in gl["nc_seeds"])
        exs = "/".join(f"{x:.1f}" for x in gl["exp_seeds"])
        verdict = "过" if gl["nc_med"] >= 8.0 else "三态"
        if gl["nc_med"] > 35.0:
            verdict += "(>35)"
        add(
            f"| {r['actor_id']} | {r['name']} | {r['role']}/{r['tier']} | {dom_n}({g['dom_share']:.0f}%) | "
            f"{s1['nc_med']:.1f}/{s1['exp_med']:.1f} | {s2['nc_med']:.1f}/{s2['exp_med']:.1f} | "
            f"{s3['nc_med']:.1f}/{s3['exp_med']:.1f} | {s4['nc_med']:.1f}/{s4['exp_med']:.1f} | "
            f"{s5['nc_med']:.1f}/{s5['exp_med']:.1f} | "
            f"{gl['nc_med']:.2f}% ({ncs}) | {gl['exp_med']:.2f}% ({exs}) | "
            f"{gb['line_nc_med']:.2f}% | {g['elem3']['amp_med']:.1f}/{g['attr3_nc']['nc_med']:.1f} | "
            f"{gc['line_nc_med']:.1f}/{gc['line_exp_med']:.1f} | {fmt_inlaid(gl['inlaid_nc'])} | {verdict} |"
        )
    add("")

    OUT_MD.parent.mkdir(parents=True, exist_ok=True)
    OUT_MD.write_text("\n".join(lines), encoding="utf-8")
    print(f"Wrote {OUT_MD} ({len(lines)} lines)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
