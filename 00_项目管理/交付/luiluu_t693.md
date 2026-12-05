# 交付：luiluu/t693

- 车道／工作者：T693 角色自带元素减伤每系封顶 −10%＋伊莉雅 bug（小A，Gemini 4 Neon＋high，职级 P8；含 R1 返修）
- 状态：可合并
- 依据：Kyo 12-04 事项 98 拍 T536 两张拍板卡（`00_项目管理/归档/交付截图/luiluu_t536/T536_拍板卡_角色自带元素率.md` 选项甲、`T536_抗性矩阵报告.md` 第四节）；小o 换家核查退回报告（P1-1 夏娜常驻火免、P2-1 T689 护栏复量与原始归档）；公共规矩 v1.8＋附则 A、E。

## 变更记录草稿

### 2026-12-04 【小A·T693·未经审查】天启篇角色自带元素减伤每系封顶 −10%、修复伊莉雅 6269 并按新规复量 31／34 层（dev.待定）
- 玩家可见：天启篇我方角色本体、职业、被动技能与常驻开战免疫状态提供的元素减伤收进「角色自带」一线，每系封顶 −10%（最低有效度 0.90），并与装备固定抗性相乘（不再相加叠至免疫）；常驻免疫、近免疫与元素吸收统一压至 −10%，仅角色主动施放且有回合／行动解除的限时无敌／免疫状态照留；修复伊莉雅「精灵女王」原写反成 −80% 的缺陷并统一改为 −10%，同步调整伊莉雅 6269、张楚岚 5741、天蓬元帅 1100 三处技能卡面与天蓬／张楚岚两处人物图鉴特点文案（均待换家文字审）；西游档零改动。
- **核心算法与配置**：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/damage_ledger.json`：`split_caps.lines.self` 新增整数配置 `"element_resist_pct": 10`；`03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 同步补充校验。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_ledger.gd`：`actor_element_rate(a: XActor, e: int) -> float` **保持函数签名不变（兼容并行 T692）**。拆出装备线（`is_gear`）、自带线（本体 `XTianqiSkills.actor_trait_obj(a, a.data())`／`a.data()`、职业 `a.class_data()`、被动 `a.passive_element_values(e)` 及无自动解除的常驻免疫状态）与状态线（其余 `trait_objects`）：本体／职业／被动 `v <= 0.0` 压进自带线封顶 `0.90`（不直接返回 0）；状态层仅真正有回合／行动自动解除（`autoRemovalTiming in [1, 2]` 且 `maxTurns > 0`，如佛祖金身 1375）的免疫状态保留 `0.0`，无自动解除的常驻／开战被动免疫（如夏娜「天壤之劫火」开战自挂的状态 2543「火焰减伤」，`autoRemovalTiming=0`）统一收进自带线吃 `0.90` 封顶（R1 修 P1-1）；自带线单独封顶 `maxf(0.90, 1.0 + self_delta)`（易伤 `>1` 照留）后与装备线 `maxf(0.0, 1.0 - min(0.30, gear_res) + gear_weak)` 相乘，非 0 状态沿用加算叠在乘积之后 `maxf(0.0, gear_rate * self_rate + state_delta)`；天启篇我方不再读元素吸收。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/battler.gd`：`is_absorb_element(e: int)` 新增 `if self is XActor and XTianqiLedger.elem_resist_cap_on(): return false`，与敌方 `deck_on()` 分支对称；西游档零改动。
- **数据修复与玩家可见文字（待换家文字审）**：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/skill_rework.json`：
    - 伊莉雅 6269「精灵女王」：`note_add` 的 `<passiveELEM02..09:20>` 改为 `90`（修复原 −80% bug 并压至 −10%），`desc` 改为 `["效果：受到的元素伤害 −10%"]`。
    - 张楚岚 5741「迅雷」：`note_remove` 追加 `"passiveELEM\\d+"`、`note_add` 追加 `<passiveELEM05:90>`，`desc` 首行「免疫雷电伤害」改为 `"效果：受到的雷电伤害 −10%"`（注：紧邻技能 5742 为「雷电伤害 +20%」出伤词条，加「受到的」避免与出伤减伤混淆，待换家文字审定夺）。
    - 天蓬元帅 1100「独行水法」：`desc` 次行「吸收所有雷电伤害」改为 `"效果：受到的雷电伤害 −10%"`（本体 `Actors.json` 已有九系 0.9，摘吸收后雷有效度即 0.90）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/actor_notes.json`：同步修正两处与新规矛盾的图鉴特点文字（待换家文字审）——天蓬元帅（37）「能吸收雷电伤害」→「自带雷电减伤」、张楚岚（128）「免疫雷电伤害」→「自带雷电减伤」。
- **测试与 R1 护栏复量**：
  - 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t693_actor_element_cap.{gd,tscn}`（13/13），覆盖全部 18 人压顶 0.90、命运编织者 0.90、孔明／西西卡 2.0 照留、装备×自带相乘（0.63／0.378／1.35）、夏娜 154 已学 10010 脱装备走正常开战路径挂 2543 裸装火 0.90／满固定火抗 0.63、佛祖金身 1375 有效期间 0.0 且回合解除后恢复原有效度、三处卡面与图鉴更新、西游档零改动（含西游档夏娜开战挂 2543 仍为 0.0 火免）。
  - 同步更新 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t530_ledger_core.gd`（5 处旧加算断言改相乘；`t3_timed_state_immunity_kept` 与 `t3_dual_one_immune_other_hits` 改用 `autoRemovalTiming=2, maxTurns=1` 限时火免状态，不再误用常驻状态 2543，59/59）与 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_xufeng.gd`（`ACTOR_TRAITS_STRIP=false` 回退时本体物理 0.80 封顶至 0.90，31/31）。
  - 合入 `github/main`（`b8f49c3a6`，含 T689 `vp_test_mode_guard.gd` 与 T690 `fest.gd` 修复）后，在 T689 护栏与临时 HOME 下重跑 31 层雷、34 层黑暗四态三种子复量：全部 32/32 日志打印 `VP_TEST_MODE|entry=t438_d271_benchmark|real=false|isolated=false`、0 场中止；逐场原始 JSON、日志、汇总脚本与报告全部入仓 `00_项目管理/归档/交付截图/luiluu_t693/T693_量数/` 可独立回算。结论完全复现未翻：31 层雷随机·空 1.085（旧 1.084，仍仅此格过线）、固定·空 1.048（旧 1.051）；34 层黑暗随机·空 1.070（旧 1.069，仍不过）、固定·空 1.056（旧 1.060）。

## 验收逐条核对（卡上 4 条）

1. **`actor_element_rate` 拆出本体／职业的 0 与状态的 0，自带线单独封顶 0.90 再相乘；限时免疫状态照留**：✓。`tianqi_ledger.gd:1814-1873` 拆出装备、自带（本体／职业／`passiveELEM`／无自动解除的常驻免疫状态）、限时状态三路，函数签名 `actor_element_rate(a: XActor, e: int) -> float` 不变；蕾姆本体冰 0 与夏娜开战自挂的常驻火免 2543（`autoRemovalTiming=0`）均压成 0.90（满固定火抗 0.63），真正有回合解除的佛祖金身 1375（`autoRemovalTiming=2, maxTurns=1`）有效期间为 0.0、回合结束自动解除后恢复原有效度；非 0 状态沿用加算（`xiyou_t693_actor_element_cap` 13/13、`xiyou_t530_ledger_core` 59/59、`xiyou_tianqi_fukong_k1` 63/63、`xiyou_tianqi_element_effects` 101/101）。
2. **18 人按卡压到 0.90，伊莉雅、张楚岚、天蓬三处卡面改字（待换家文字审）**：✓。全系 12 人（83/84/90/91/100/163/80/149/74/86/147/146）、单系 3 人（159/161/115）、被动 2 人（124 伊莉雅 6269 写 90、128 张楚岚 5741 写 90）、吸收 1 人（37 天蓬元帅摘吸收留 0.90）共 18 人＋夏娜常驻火免逐一在专项中实测为 0.90；三处技能卡面与两处图鉴特点已改字，标待换家文字审。
3. **31 层雷、34 层黑暗按新规则复量（临时 HOME，三种子四态）**：✓。在 T689 护栏（`b8f49c3a6`）下重跑，32/32 作业均 `exit=0 err=0` 且 `VP_TEST_MODE|entry=t438_d271_benchmark|real=false|isolated=false`，0 场中止；原始逐场 JSON、日志与汇总已入仓 `00_项目管理/归档/交付截图/luiluu_t693/T693_量数/`，可供独立回算。
4. **只管天启篇，西游档零改动**：✓。改动全部受 `XTianqiLedger.elem_resist_cap_on()`／`XTianqiSkills.cards_on()`／`XTianqiActorNotes.active()` 守卫；西游档下蕾姆冰 0.0、苍龙 0.30、天蓬雷吸收（`<0` 且 `is_absorb_element(5)==true`）、伊莉雅 6269 原版 0.30、张楚岚 5741 原版 0.01、夏娜开战挂 2543 火 0.0、技能 1100 原版备注均零改动（`t4_xiyou_untouched` 通过）。

## 交接板

- 下一步：
  - **与并行 T692 兼容说明**：`XTianqiLedger.actor_element_rate(a: XActor, e: int) -> float` 与 `XBattler.element_rate(e: int) -> float`、`XBattler.is_absorb_element(e: int) -> bool` 签名均未改动，T692 骑士／影子调用我方 `element_rate` 直接兼容；双单合入后 35／36 层承伤标定需按最终有效度复核。
  - **待换家文字审**：
    - `skill_rework.json` 6269（伊莉雅「精灵女王」）：`效果：受到的元素伤害 −20%` → `效果：受到的元素伤害 −10%`
    - `skill_rework.json` 5741（张楚岚「迅雷」）：`效果：免疫雷电伤害` → `效果：受到的雷电伤害 −10%`（注：派单简称「雷电伤害 −10%」，因同角色相邻被动 5742 写「雷电伤害 +20%」表出伤，加「受到的」统一受击口径；文字审可定夺）
    - `skill_rework.json` 1100（天蓬元帅「独行水法」）：`效果：吸收所有雷电伤害` → `效果：受到的雷电伤害 −10%`
    - `actor_notes.json` 37（天蓬元帅 `trait`）：`能吸收雷电伤害` → `自带雷电减伤`
    - `actor_notes.json` 128（张楚岚 `trait`）：`免疫雷电伤害` → `自带雷电减伤`
  - **顺带发现的非本单遗留（未越界改动）**：炮姐（158）原版技能 10042 备注里有不进 `trait_objects()` 的无效 `<Element Absorb: 5>`，其 `skill_rework.json` 10042 与 `actor_notes.json` 158 仍写「吸收雷电伤害」，交后续单卡核实。
- 用户试玩说明：
  - 天启篇下角色自带元素减伤（含常驻开战免疫状态）每系封顶 −10%，伊莉雅不再因穿 20% 抗性即八系全免疫，天蓬元帅天启篇改为雷电受击 −10%，张楚岚「迅雷」改为雷电受击 −10%；西游档完全不变。
- 需要用户决定：无（依据 Kyo 12-04 事项 98 拍板落地）。

## 进度账

- T693 角色自带元素减伤每系封顶 −10%＋伊莉雅 bug（R1 返修）：0% → 100%，依据：P1-1（夏娜常驻火免收进自带线、限时状态按 `autoRemovalTiming∈{1,2}` 且 `maxTurns>0` 严格判定、补夏娜开战与佛祖金身解除对照断言）与 P2-1（合入 `github/main` `b8f49c3a6` 后在 T689 护栏下重跑 31／34 层复量，32/32 `isolated=false`，逐场 JSON／日志入仓可回算）全部落地，R1 云端选测 run 47446538712（271 场景／13 片）全绿。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiLedger.actor_element_rate` | 2 处（`git grep -nE '[^[:alnum:]_]actor_element_rate[[:space:]]*\(' -- '*.gd'`） | 调用方 2 处逐处结论：仅定义于 `modes/xiyou/core/tianqi_ledger.gd:1814` 并由 `modes/xiyou/core/battler.gd:936` `XBattler.element_rate` 在 `self is XActor and XTianqiLedger.elem_resist_cap_on()` 时调用；函数签名 `(a: XActor, e: int) -> float` 保持不变，西游档与 `ELEM_RESIST_CAP=false` 不走此路，兼容并行 T692；R1 收紧状态 0 放行条件为 `autoRemovalTiming in [1, 2] and maxTurns > 0`，确保夏娜常驻火免 2543 吃 0.90 封顶、佛祖金身 1375 等限时免疫照留、非 0 状态沿用加算不破坏既有行为。 |
| `XBattler.is_absorb_element` | 9 处（`git grep -nE '[^[:alnum:]_]is_absorb_element[[:space:]]*\(' -- '*.gd'`） | 调用方 9 处逐处结论：定义于 `modes/xiyou/core/battler.gd:983`，生产代码仅 `battler.gd:941` 与 `battler.gd:970`（均为 `element_rate` 原生链）调用，其余 6 处为测试断言（`xiyou_tianqi_elements.gd:349` 1 处＋`xiyou_t693_actor_element_cap.gd` 5 处）；新增 `if self is XActor and XTianqiLedger.elem_resist_cap_on(): return false` 只管天启篇我方，敌人与西游档完全不受影响。 |

## 数值报告：逐种子分布（R1：T689 护栏下重跑并归档原始数据）

- **原始逐场数据与复算入口（全部入仓）**：
  - 目录：`00_项目管理/归档/交付截图/luiluu_t693/T693_量数/`
  - 复量脚本：`00_项目管理/归档/交付截图/luiluu_t693/T693_量数/run.sh`
  - 原始 JSON 与日志（32 个 JSON ＋ 32 个日志）：`00_项目管理/归档/交付截图/luiluu_t693/T693_量数/{r0f0,r1f0,r0f1,r1f1}_{e5,e9}/{A,B,C,D}_{31,34}.{json,log}`
  - 逐场明细与逐种子汇总：`00_项目管理/归档/交付截图/luiluu_t693/T693_量数/{实打_31雷,逐种子_31雷,实打_34黑暗,逐种子_34黑暗}.md`
  - 独立回算命令（复用 T536 汇总脚本）：
    - `python3 00_项目管理/归档/交付截图/luiluu_t536/T536_量数/抗性矩阵汇总.py 实打 5 00_项目管理/归档/交付截图/luiluu_t693/T693_量数/{r0f0,r1f0,r0f1,r1f1}_e5`
    - `python3 00_项目管理/归档/交付截图/luiluu_t536/T536_量数/抗性矩阵汇总.py 实打 9 00_项目管理/归档/交付截图/luiluu_t693/T693_量数/{r0f0,r1f0,r0f1,r1f1}_e9`
- **隔离护栏证据**：全部 32/32 日志首段均打印 `VP_TEST_MODE|entry=t438_d271_benchmark|real=false|isolated=false`（`grep -h "VP_TEST_MODE|" 00_项目管理/归档/交付截图/luiluu_t693/T693_量数/*/*.log | sort | uniq -c` 仅这一行，计数 32），退出码全 0、0 个 `SCRIPT ERROR`。
- **口径**：D271 五档基准队（T438 脚手架，`t536_resist_bench.tscn`；C 三阵容、A／B／D 各一阵容；每格 18 场；种子 1～3；max-turns 25［A 35］；不带神器；临时 HOME；四态 `r0f0`/`r1f0`/`r0f1`/`r1f1`；来源 D290）。全部 72 场×2 格均为 **0 场事件中止（全部计入，未剔除）**。

### 一、新旧规则汇总对照（每回合实承比＝没它 ÷ 有它，≥1.08 过线）

| 格子 | 系 | 规则 | 场数 | 胜率 r0f0/r1f0/r0f1/r1f1 | 回合中位 | 随机·空 | 随机·满 | 固定·空 | 固定·满 | 本系占比(r0f0) | 判 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 31 | 雷(5) | T536 旧规 | 18 | 6/6/6/6 | 25/25/25/25 | 1.084 ✓ | 1.040 ✗ | 1.051 ✗ | 1.008 ✗ | 25.0%／1.4% | 仅随机·空过 |
| 31 | 雷(5) | **T693 新规（R1 护栏）** | 18 | 6/6/6/6 | 25/25/25/25 | **1.085 ✓** | 1.060 ✗ | 1.048 ✗ | 1.024 ✗ | 25.0%／1.4% | **仅随机·空过（未翻）** |
| 34 | 黑暗(9) | T536 旧规 | 18 | 1/1/1/1 | 25/25/25/25 | 1.069 ✗ | 1.056 ✗ | 1.060 ✗ | 1.047 ✗ | 18.1%／0.4% | 不过 |
| 34 | 黑暗(9) | **T693 新规（R1 护栏）** | 18 | 1/1/1/1 | 25/25/25/25 | 1.070 ✗ | 1.059 ✗ | 1.056 ✗ | 1.046 ✗ | 18.1%／0.4% | **仍不过（未翻）** |

### 二、逐种子分布（种子 1～3，每种子 6 场，0 场中止，全部计入）

| 格子 | 种子 | r0f0 胜/场·回合中位 | r1f0 胜/场·回合中位 | r0f1 胜/场·回合中位 | r1f1 胜/场·回合中位 | 随机·空 | 随机·满 | 固定·空 | 固定·满 | 剔除情况 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 31 雷 | 1 | 2/6·25 | 2/6·25 | 2/6·25 | 2/6·25 | 1.148 | 1.040 | 1.111 | 1.007 | 没剔除（全部计入） |
| 31 雷 | 2 | 2/6·25 | 2/6·25 | 2/6·25 | 2/6·25 | 1.062 | 1.059 | 1.021 | 1.018 | 没剔除（全部计入） |
| 31 雷 | 3 | 2/6·19 | 2/6·20 | 2/6·20 | 2/6·20 | 1.044 | 1.084 | 1.016 | 1.054 | 没剔除（全部计入） |
| 34 黑暗 | 1 | 0/6·25 | 0/6·25 | 0/6·25 | 0/6·25 | 1.060 | 1.066 | 1.060 | 1.067 | 没剔除（全部计入） |
| 34 黑暗 | 2 | 0/6·25 | 0/6·25 | 0/6·25 | 0/6·25 | 1.082 | 1.059 | 1.057 | 1.035 | 没剔除（全部计入） |
| 34 黑暗 | 3 | 1/6·25 | 1/6·25 | 1/6·25 | 1/6·25 | 1.069 | 1.050 | 1.051 | 1.032 | 没剔除（全部计入） |

统计量（逐种子，样本数 n＝3，全部计入）：
- **31 层雷**：
  - 随机·空：均值 1.085、中位数 1.062、范围 1.044～1.148、标准差 0.056
  - 随机·满：均值 1.061、中位数 1.059、范围 1.040～1.084、标准差 0.022
  - 固定·空：均值 1.049、中位数 1.021、范围 1.016～1.111、标准差 0.053
  - 固定·满：均值 1.026、中位数 1.018、范围 1.007～1.054、标准差 0.025
- **34 层黑暗**：
  - 随机·空：均值 1.070、中位数 1.069、范围 1.060～1.082、标准差 0.011
  - 随机·满：均值 1.058、中位数 1.059、范围 1.050～1.066、标准差 0.008
  - 固定·空：均值 1.056、中位数 1.057、范围 1.051～1.060、标准差 0.005
  - 固定·满：均值 1.045、中位数 1.035、范围 1.032～1.067、标准差 0.019

## 合 main 后修复

- **触发背景**：T693 合进 `main`（基准 `08daeb692`＝T670 收尾 `dev.1019`）后，云端选测 run `47460281600` 仅本卡专项 `xiyou_t693_actor_element_cap` 两次失败 12/13：`FAIL t2_state_add_and_no_absorb {"is_abs9":false,"st_abs9":0.7,"st_weak":0.73}`。
- **合入与复现**：将 `github/main`（`08daeb692`）合入 `luiluu/t693`（合并提交 `d3276e7b4`，自动无冲突），本地即一比一复现相同 12/13 失败。
- **根因定位（应改测试期望，不改实现、不动 T564/T670 代码）**：
  - `main` 新合入的 **T564-r1（`dev.1018`）** 在 `modes/xiyou/tianqi_data/skill_rework.json` 中按标准减益口径改写了装备招批 3 的状态 `722`（火语）：原版 `States.json` 为火焰易伤 +50%（`value = 1.5`，5 回合），改写后为受到的火焰伤害 +10%（`value = 1.1`，3 回合）。
  - 本卡 `XTianqiLedger.actor_element_rate` 机制计算完全正确：固定抗性 −30%（`0.70`）× 苍龙破晓自带封顶（`0.90`）＋ 火语 722 改写后 `state_delta`（`+0.10`）＝ `0.63 + 0.10 = 0.73`（仍严格区别于旧加算 `0.70` 与状态乘算 `0.693`）。
  - 本卡测试 `tests/xiyou_t693_actor_element_cap.gd` 的 `t2_state_add_and_no_absorb` 写于 T564-r1 合入前，仍按原版 `1.5`（`+0.50`）硬编码期望 `0.70 * 0.90 + 0.50 = 1.13`，因此合 `main` 后断言失配；其余交互一并排查确认：`tianqi_skills.gd` 新增 `build()` 重算 `yep` 对 T693 改动的 6269／5741／1100 零影响（三者原版均无 `yep` 字段），T670／T691／T651／T696 与本卡无冲突。
- **修复内容**：仅更新 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t693_actor_element_cap.gd` 第 229～241 行 `t2_state_add_and_no_absorb` 的注释与期望值（`0.70 * 0.90 + 0.50` → `0.70 * 0.90 + 0.10`，提交 `ea454803f`）；未改动任何本卡核心实现，也未改动 T564／T670 代码。
- **31／34 层复量数值结论是否受影响**：**不受影响，无需重跑**。本次修复仅调整单测对状态 722 的期望值，未改动任何核心算法、技能数据或 18 位角色自带有效度；新合入 `main` 的 T564-r1（装备招批 3 套装／装备被动，`actor_only: true`）、T670（套装模板）、T691（26 层丹房）、T651（职业名）、T696（测试脚本）均不改变 T693 自带元素抗性封顶规则，原 T689 护栏下 31 层雷／34 层黑暗复量结论保持有效。

## 验证与云端选测

- **本地专项与回归（`--headless --audio-driver Dummy`，临时 HOME，全机 ≤4 Godot 限流，合 main 后修复提交 `ea454803f` 实跑全绿）**：
  - `tests/xiyou_t693_actor_element_cap.tscn`：13/13
  - `tests/xiyou_t530_ledger_core.tscn`：59/59
  - `tests/xiyou_t564_gear_passives.tscn`：91/91
  - `tests/xiyou_tianqi_xufeng.tscn`：31/31
  - `tests/xiyou_tianqi_element_effects.tscn`：101/101
  - `tests/xiyou_tianqi_fukong_k1.tscn`：63/63
  - `tests/xiyou_tianqi_elements.tscn`：60/60
  - `tests/xiyou_tianqi_skills.tscn`：257/257
  - `tests/xiyou_tianqi_actor_notes.tscn`：14/14
  - `tests/xiyou_tianqi_ledger.tscn`：83/83
  - `tests/xiyou_element_ternary.tscn`：33/33
- **工具与静态自检（合 main 后修复全量重跑）**：
  - `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：退出码 0（1333 个 `.gd`，0 问题）
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：退出码 0（含 `damage_ledger.json` 新增 `element_resist_pct=10` 与 `actor_notes.json`）
  - `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：退出码 0（102 个天启篇脚本零未注明全局随机）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（99 个脚本，1005 个函数都有）
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：退出码 0（24/24 全部通过）
  - 截图：不涉及（本单无新界面或画面布局改动）
- **云端选测**：
  - **最新合 main 后修复定版选测（提交 `ea454803f6`，基准 `08daeb6922`，272 个场景／13 片，最长一片 14.0 分钟，全部通过，0 偶发）**：[云端选测 47466771190](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47466771190)
  - 历史记录：R1 定版 `2f4e142b83`（271 场景／13 片，全绿，[云端选测 47446538712](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47446538712)）；初轮定版 `888840ecc0`（271 场景／13 片，全绿，[云端选测 47431471265](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47431471265)）；初版 `fa31e68709`（730 场景／16 片，[云端选测 47423866408](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47423866408)）。

## 本分支提交

- `fa31e6870` T693 角色自带元素减伤每系封顶 −10%＋伊莉雅 6269 修复与三处卡面改字
- `888840ecc` T693 修正非 0 状态沿用加算口径并更新徐凤年回退断言
- `f0c3aeb51` T693 交付单 `luiluu_t693.md`（含 31 层雷／34 层黑暗复量与云端选测 47431471265）
- `ddec2a18f` Merge remote-tracking branch `github/main` into `luiluu/t693`（合入 T689 测试模式护栏与 T690 `fest.gd` 修复）
- `2f4e142b8` T693 R1 修复 P1-1：无自动解除常驻免疫状态收进自带线封顶 0.90 并补夏娜开战与限时金身对照断言
- `0f0ed77f8` T693 R1 归档 T689 护栏复量原始数据与更新交付单 `luiluu_t693.md`（云端选测 47446538712）
- `d3276e7b4` Merge remote-tracking branch `github/main` into `luiluu/t693`（合入 T696／T651／T691／T564-r1／T670 至 `08daeb692`）
- `ea454803f` T693 合 main 后修复：`t2_state_add_and_no_absorb` 状态 722 期望对齐 T564-r1（+10% → 0.73）
- （本提交）T693 交付单补「合 main 后修复」节与云端选测 `47466771190` 记录
