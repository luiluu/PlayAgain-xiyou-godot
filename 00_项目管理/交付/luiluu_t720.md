# 交付：luiluu/t720

- 车道／工作者：T720 符文之语 2K 减益命中护盾量实战接线（小A，Neon＋high，P8；返修 R1 由小A 做到消融，小A 周额度用完后 cc（Opus 5.5）接手核对、补测、提交）
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【小A·未经审查】天启篇符文之语 2K 减益命中与技能卡护盾量实战接线（dev.待定）

- 对应 T680 核查 P2-2（2K 两接口是否本该进实战待查）；返修 R1 处理小o 核查 P2×2、P3×2 并补齐 30 场与 T680 合入快照 `cd4c85bf9` 关开关逐场对照。
- 查证结论（验收 1）：
  - 查重：`git log github/main` 无 T720 提交。
  - 设计原意：私密设计仓 `天启篇_原版养成线重做方案_v0.3.md` 第三节第 2 条明确 36 条符文之语每条＝数段＋招牌，其中 4 条数段为减益命中（4 束缚 +6%、17 洞悉破绽 +10%、24 捆仙绳 +10%、28 施咒者 +15%）、1 条数段为护盾量（21 坚不可摧 +10%）；2J（T519）专门在 `skill_rework.json` 标出 181 个减益技能标记；预算 v0.16 九.6 甲仅改结算形式，未取消这两类。
  - 漏接责任：T675（小A，2K 核心，`f99c977ce`）只把 `attack_mult`／`heal_mult`／`guard_mult` 接进 `damage.gd`，把 `shield_mult` 与 `debuff_rate_add` 留成仅单测的 0 调用空悬接口（注释误写供 T680 调用），T675 核查（cc）未察觉；T680 初版实现（`dca3a43df`，小A）顺手接进 `battle_logic.gd` 与 `tianqi_skills.gd`，小o 核查判 P2-2 越界后于 T680 R1（`ea4122138`）撤回。
  - 不接后果：这 5 条的 2L～2O 招牌本身不依赖两接口、不会白挂，但 5/36（13.9%）符文之语的 2K 数段在实战完全白挂（0 调用点），因此判定「本该接实战」。
- 实战接线（按协调者批复推进；36 条配方数与接口倍率完全不改；独立回退开关 `XTianqiRunewords.WIRE_DEBUFF_SHIELD := true`，全入口受 `XTianqiRunewords.on()` 即 `XTianqi.active` 守卫，西游档零改动）：
  - `modes/xiyou/core/tianqi_runewords.gd`：新增独立回退开关 `WIRE_DEBUFF_SHIELD`、实战入口 `battle_debuff_rate_add`／`battle_shield_mult`、天启篇专用减益状态判定 `is_debuff_state`（R1 P2-1：不改 `XBattleEval.harmful_state`，补齐天启篇显式「异常」标、元素易伤 `code 11 > 1.0`、特殊能力值减益 `code 23` 含受治疗 `rec < 1.0` 如坏死 10806／鹿 911、封印 `code 42/44` 如封脉 1829 及 `<G_ShuXing>` 负属性，排除死亡与增益状态）及默认关闭的消融触发计数与着陆确认探针（`begin_wire_audit`／`end_wire_audit`／`arm_wire_land`／`note_wire_landed`／`take_wire_land`／`record_debuff_wire`／`record_shield_wire`）。
  - `modes/xiyou/battle/battle_logic.gd` `code==21`（`_apply_effect`）：我方角色对敌附加非即死且 `chance > 0.0` 状态时，先由 `battle_debuff_rate_add` 短路，再经 `XTianqiRunewords.is_debuff_state(id)` 判定减益状态并叠加命中（防加成即死、防穿 0 有效度、置于状态免疫／镇定判定之前不穿状态免疫）；R1 P2-2 将命中计数 `record_debuff_wire("state", ...)` 挪至 `_state_add(t, id)` 之后，配合 `arm_wire_land`／`take_wire_land`（`modes/xiyou/core/battler.gd` `_add_state` 真正上身时调 `note_wire_landed(self)`）确认实际着陆，霸体首领（`enemy.gd:103`）等硬免控拒绝不再误记命中／翻盘，归入拦截计数。
  - `modes/xiyou/battle/battle_logic.gd` `code==32`（`_apply_effect` → `add_debuff_effect`／`sequence_buff`）：补传 `r.get("skill", {})` 并在 `add_debuff_effect` 中对我方对敌且 `base_rate > 0.0` 叠加 `battle_debuff_rate_add`，覆盖唯一能力弱化减益标技 10150 天坠翼击；`item` 设默认空字典 `{}`，原有 4 参调用方行为零变化；R1 P2-2 将命中计数 `record_debuff_wire("param", ...)` 挪至 `sequence_buff` 之后，仅当 `sequence_buff` 通过死亡／暴君／异化路由／米拉／终焉战狂全部拦截后才记命中。
  - `modes/xiyou/core/tianqi_skills.gd` `after_formula`：技能卡重构护盾（钟离／立希／云霄 6 招）护盾值乘 `XTianqiRunewords.battle_shield_mult(a)`，保留 `XTianqiRunewordSigs.set_shield_caster(a)` 来源追踪，不改预览模式行为。
  - 范围取舍（协调者确认）：不动 `XShieldLedger.grant`，因此璇移光迁盾、屠苏／谷雨专属期限盾不吃 `shield_mult`（避免璇移光迁盾重乘与专属机制盾被意外放大）。
- 专项与消融（R1 补齐）：
  - `tests/xiyou_tianqi_runewords.gd` 扩至 46/46（T720 新增 11 项，含 R1 新增 `t720_debuff_necrotic_ray_wire` 坏死光线开关两态命中率对照与 `t720_debuff_boss_hyper_armor_and_seq_buff_probe` 霸体首领＋`sequence_buff` 拦截定点探针）。
  - `tests/virtual_player/t720_rw_debuff_shield_ablation.gd`／`.tscn` 按 D271 五档（X/A/B/C/D）× 32～33 层 × 3 种子、三态判剔除中止场、回合中位数重跑 R1 `wire_on`（60 场 0 中止，胜率与回合中位数零漂移，总胜场 16/30＝16 胜 7 负 7 超时；R1 `wire_on` 实打减益状态评估 175 次、真实上身 134 次、直接翻盘 0 次、免疫／硬免控拦截 18 次；技能卡护盾 12 次、额外 +84,998 盾量，C32 s2 实挡一次破盾），并补跑 30 场 `t680_wire_off`（关开关 `WIRE_DEBUFF_SHIELD=false`）与 T680 合入快照 `cd4c85bf9` 逐场对照，30/30 场全部一致。
- 玩家可见：天启篇符文之语 2K 的减益命中（束缚／洞悉破绽／捆仙绳／施咒者）与护盾量（坚不可摧，作用于技能卡重构护盾）在实战中正式生效（不改界面文字）。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/tianqi_runewords.gd` `XTianqiRunewords.WIRE_DEBUFF_SHIELD` | （天启篇 2K 漏接）`debuff_rate_add` 与 `shield_mult` 仅存在于接口层、实战 0 调用点 | 将 2K 减益命中接进 `battle_logic.gd` `code==21`/`code==32`（全减益状态识别＋防即死／0 有效度／不穿免疫／着陆后记数），将 2K 护盾量接进 `tianqi_skills.gd` `after_formula`（不动 `XShieldLedger.grant`）；受 `XTianqi.active` 守卫，西游档零改动 | 养成方案 v0.3 第三节第 2 条＋2J 181 减益标＋T680 核查 P2-2（T720） | `XTianqiRunewords.WIRE_DEBUFF_SHIELD = false` | 小A（T720） | 保留 |

## 交接板

- 下一步：无新增（如后续要评估璇移光迁盾、屠苏／谷雨专属盾是否纳入 `shield_mult`，另卡讨论）
- 用户试玩说明：天启篇符文之语 2K 的减益命中（束缚／洞悉破绽／捆仙绳／施咒者）和护盾量（坚不可摧，作用于角色技能卡护盾）已在实战中生效；璇移光迁盾、屠苏／谷雨专属盾不吃该护盾倍率
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic._apply_effect` | 1 处非测试调用（`git grep -nE '[^[:alnum:]_]_apply_effect[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`modes/xiyou/battle/battle_logic.gd:3878`；另有测试 13 处） | 调用方 1 处逐处结论：`battle_logic.gd:3878` 是 `apply_effect` 唯一内部入口，签名和返回值未改；仅在天启篇且 `WIRE_DEBUFF_SHIELD` 开、我方对敌非即死减益状态（经 `XTianqiRunewords.is_debuff_state` 判定）且 `chance > 0.0` 时叠加 `battle_debuff_rate_add`，且不穿状态免疫；探针计数挪至 `_state_add` 之后，仅审计开启时生效；西游档及关开关时加成恒为 0.0，行为零变化 |
| `XBattleLogic.add_debuff_effect` | 3 处非测试调用（`git grep -nE '[^[:alnum:]_]add_debuff_effect[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`modes/xiyou/battle/battle_logic.gd:3969`、`modes/xiyou/core/alien_battle.gd:1202`、`modes/xiyou/core/xinmo_traits.gd:319`） | 调用方 3 处逐处结论：新增第 5 参 `item: Dictionary = {}` 默认空字典、返回值仍为 `bool`。（1）`battle_logic.gd:3969` 传入 `r.get("skill", {})`，仅天启篇我方施放带减益标技（如 10150 天坠翼击）且 `base_rate > 0.0` 时叠加 `battle_debuff_rate_add`，探针计数挪至 `sequence_buff` 之后；（2）`alien_battle.gd:1202`（异化词条传染）与（3）`xinmo_traits.gd:319`（心魔斩尘弱化）均按原 4 参调用，`item` 为 `{}`，`debuff_rate_add` 对空 `item` 恒返回 0.0，行为与改前完全一致 |
| `XBattleLogic.sequence_buff` | 12 处非测试调用（`git grep -nE '[^[:alnum:]_]sequence_buff[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`action_sequence.gd:285`、`battle_logic.gd:3967`、`battle_logic.gd:4082`、`alien_battle.gd:1091`、`alien_battle.gd:1097`、`mira.gd:281`、`tianqi_war_alien.gd:309`、`tusu.gd:632`、`xinmo_traits.gd:434`、`xuan_battle.gd:387`、`xuan_battle.gd:388`、`xuan_battle.gd:469`） | 调用方 12 处逐处结论：签名与返回值未改；仅在 `add and not buff` 通过全部死亡／暴君／异化／米拉／终焉战狂拦截后增加一行 `XTianqiRunewords.note_wire_landed(t)`，常态与西游档因 `_wire_audit_active == false` 立即返回，全部 12 处调用方计算路径与状态变化零影响 |
| `XBattler._add_state` | 1 处本类非测试调用（`git grep -nE '[^[:alnum:]_]_add_state[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`modes/xiyou/core/battler.gd:537`；其余 4 处匹配为 `XStateEffects._add_state` 同名静态函数，未动） | 调用方 1 处逐处结论：`battler.gd:537`（`XBattler.add_state`）签名与返回值未改；仅在状态通过全部硬拦截、完成写入并 `push_state_result("addedStates", id)` 后增加一行 `XTianqiRunewords.note_wire_landed(self)`，常态与西游档因 `_wire_audit_active == false` 立即返回，零行为变化 |
| `XTianqiSkills.after_formula` | 1 处非测试调用（`git grep -nE '[^[:alnum:]_]after_formula[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`modes/xiyou/core/formula_execution.gd:48`；另有测试 4 处） | 调用方 1 处逐处结论：`formula_execution.gd:48` 仅在 `execute=true`（正式结算、非预览估值）调用，签名未改；改后仅当 `battle_shield_mult(a) != 1.0` 时对技能卡护盾量乘倍率并保留坚不可摧来源追踪；西游档／未装备坚不可摧／关开关时 `mult == 1.0`，计算路径与结果与改前一致 |
| `XTianqiRunewords.WIRE_DEBUFF_SHIELD`（新增开关，默认 `true`） | 2 处非测试读取（`git grep -nE 'WIRE_DEBUFF_SHIELD' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`modes/xiyou/core/tianqi_runewords.gd:493`、`modes/xiyou/core/tianqi_runewords.gd:500`） | 调用方 2 处逐处结论：分别守卫 `battle_shield_mult` 与 `battle_debuff_rate_add`，且与 `on()`（即 `XTianqi.active`）与并；关此开关即可一键回到 T720 前行为，不影响 2K 其余数段与 2L～2O 招牌 |

## 数值报告：逐种子分布（D271 五档 × 32～33 层 × 3 种子同种子消融）

配置：`tests/virtual_player/t720_rw_debuff_shield_ablation.tscn`（基准 D271 五档基准队 X/A/B/C/D，32～33 层，战争线，上限 25 回合，`base_seed=20261123`，种子 `1/2/3`，不穿神器，三态判剔除中止场，临时 HOME、`--audio-driver Dummy`、测试模式关）。给带技能卡护盾的队员（钟离／立希／云霄）换穿 73 坚不可摧（+10% 护盾量），给带减益招的队员换穿 62 施咒者（+15% 减益命中），其余队员按治疗／输出配 169 治疗之神／119 冻血；X 档（马宝国）与 A 档（沙和尚）均实际装备了 62 施咒者（且全队均装备 2K 符文之语），只是本批战斗中未触发 `code==21`/`code==32` 减益评估（零触发）。对照开关：`wire_off`（`WIRE_DEBUFF_SHIELD=false`，其余全开）vs R1 重跑 `wire_on`（`WIRE_DEBUFF_SHIELD=true`，其余全开）。

原始归档（已入仓 `00_项目管理/归档/交付截图/luiluu_t720/`）：
- T720 接线消融：`ablation_wire_off.json`、`ablation_wire_off.log`、`ablation_wire_off_summary.md`、`ablation_wire_on.json`、`ablation_wire_on.log`、`ablation_wire_on_summary.md`、`ablation_wire_on_run.log`
- T680 合入快照 `cd4c85bf9` 关开关 30 场对照：`ablation_t680_wire_off.json`、`ablation_t680_wire_off.log`、`ablation_t680_wire_off_summary.md`、`ablation_t680_wire_off_run.log`

### 逐场逐种子明细（30 组同种子对照，共 60 场，全部计入、0 中止剔除）

| 档／层 | 种子 | wire_off 结果（回合） | wire_on 结果（回合） | R1 wire_on 减益状态评/中/翻/免 | R1 wire_on 护盾评/额外盾量 | 剔除没有、为什么 |
| --- | --- | --- | --- | --- | --- | --- |
| X 32 层 | 1 / 2 / 3 | timeout(25) / timeout(25) / timeout(25) | timeout(25) / timeout(25) / timeout(25) | 0/0/0/0（3 场均 0，装有 62 施咒者本批零触发） | 0/+0（3 场均 0） | 没剔除（0 中止） |
| X 33 层 | 1 / 2 / 3 | lost(10) / won(10) / won(13) | lost(10) / won(10) / won(13) | 0/0/0/0（3 场均 0，装有 62 施咒者本批零触发） | 0/+0（3 场均 0） | 没剔除（0 中止） |
| A 32 层 | 1 / 2 / 3 | timeout(25) / timeout(25) / lost(13) | timeout(25) / timeout(25) / lost(13) | 0/0/0/0（3 场均 0，装有 62 施咒者本批零触发） | 0/+0（3 场均 0） | 没剔除（0 中止） |
| A 33 层 | 1 / 2 / 3 | lost(10) / won(13) / won(17) | lost(10) / won(13) / won(17) | 0/0/0/0（3 场均 0，装有 62 施咒者本批零触发） | 0/+0（3 场均 0） | 没剔除（0 中止） |
| B 32 层 | 1 / 2 / 3 | lost(18) / timeout(25) / lost(17) | lost(18) / timeout(25) / lost(17) | s1: 3/1/0/1；s2: 36/26/0/6；s3: 9/6/0/2 | 0/+0（3 场均 0） | 没剔除（0 中止） |
| B 33 层 | 1 / 2 / 3 | won(5) / lost(13) / timeout(25) | won(5) / lost(13) / timeout(25) | s1: 9/7/0/1；s2: 5/4/0/1；s3: 19/11/0/5 | 0/+0（3 场均 0） | 没剔除（0 中止） |
| C 32 层 | 1 / 2 / 3 | lost(10) / won(11) / won(7) | lost(10) / won(11) / won(7) | s1: 7/6/0/1；s2: 12/12/0/0；s3: 21/21/0/0 | s1: 2/+13,662；s2: 4/+28,166；s3: 2/+14,754 | 没剔除（0 中止） |
| C 33 层 | 1 / 2 / 3 | won(7) / won(2) / won(6) | won(7) / won(2) / won(6) | s1: 4/4/0/0；s2: 2/2/0/0；s3: 2/2/0/0 | s1: 2/+13,662；s2: 0/+0；s3: 2/+14,754 | 没剔除（0 中止） |
| D 32 层 | 1 / 2 / 3 | won(3) / won(9) / won(3) | won(3) / won(9) / won(3) | s1: 9/6/0/0；s2: 18/15/0/1；s3: 8/6/0/0 | 0/+0（3 场均 0） | 没剔除（0 中止） |
| D 33 层 | 1 / 2 / 3 | won(2) / won(3) / won(1) | won(2) / won(3) / won(1) | s1: 1/0/0/0；s2: 8/5/0/0；s3: 2/0/0/0 | 0/+0（3 场均 0） | 没剔除（0 中止） |

统计量（全部 30 场有效样本计入，0 中止剔除）：
- `wire_off`（1928.32s）：总胜场 16/30（16 胜 7 负 7 超时），回合数均值 12.60、中位数 10.5、最小～最大 1～25、样本标准差 8.28（总体标准差 8.14）；触发计数全 0。
- R1 `wire_on`（1888.19s）：总胜场 16/30（16 胜 7 负 7 超时），回合数均值 12.60、中位数 10.5、最小～最大 1～25、样本标准差 8.28（总体标准差 8.14）；各档胜率与回合中位数零漂移（X32 0/3 t_med=25、X33 2/3 t_med=10、A32 0/3 t_med=25、A33 2/3 t_med=13、B32 0/3 t_med=18、B33 1/3 t_med=13、C32 2/3 t_med=10、C33 3/3 t_med=6、D32 3/3 t_med=3、D33 3/3 t_med=2）。
- 实打触发证据（R1 `wire_on`）：
  - `code==21` 减益状态评估 175 次（较 R1 前 159 次增加 16 次，来自 P2-1 补齐的减益状态识别，集中在 D32 23→35、D33 7→11）、真实上身 134 次、直接翻盘上身 0 次、免疫／硬免控拦截 18 次（P2-2 挪至 `_state_add` 后如实捕获霸体首领等硬免控拒绝：B32 9 次、B33 7 次、C32 1 次、D32 1 次；R1 前记录的 9 次翻盘挪后归零：据新旧计数对照推断这 9 次都是被硬免控拒绝的假命中（B32 旧版 中 42／免 0 → 新版 中 33／免 9，评估次数同为 48）；有效翻盘路径已由本机专项 `t720_debuff_code21_battle_wiring`、`t720_debuff_necrotic_ray_wire` 实测覆盖）。
  - `code==32` 能力弱化评估 0 次（D271 五档队伍未带唯一标技 10150 天坠翼击，已由本机专项 `t720_debuff_code32_battle_wiring` 与 `t720_debuff_boss_hyper_armor_and_seq_buff_probe` 实测覆盖）。
  - 技能卡护盾评估 12 次（基础盾合计 849,972、最终盾合计 934,970、额外 +84,998 盾量）；C32 s2 额外 +28,166 盾量实际挡下一次破盾（`shield_hold` 由 2 降至 1）。

### 关开关（`WIRE_DEBUFF_SHIELD=false`）与 T680 合入快照 `cd4c85bf9` 30 场逐场对照

配置：`tests/virtual_player/t720_rw_debuff_shield_ablation.tscn --modes=t680_wire_off`（复用 `t680_runeword_ablation.gd` 换穿策略并强制 `WIRE_DEBUFF_SHIELD=false`，1943.40s），与 `git show cd4c85bf9:00_项目管理/归档/交付截图/luiluu_t680/ablation_all_on.json` 全部 30 场逐场核对两边共有的 25 项字段（`aborted`、`alien`、`artifacts`、`batch_triggers`、`deaths`、`enemy_hp0`、`enemy_hp_left_pct`、`equipped_sigs`、`falls_total`、`helper`、`hp_audit`、`instant_loss`、`line`、`lost`、`opening_enemies`、`party_hp0`、`revive_casts`、`revive_items`、`seed`、`sig_stats`、`team`、`team_idx`、`timeout`、`turns`、`won`）：**30/30 场全部完全一致（0 差异，关开关零回归）**。cc 接手后用独立脚本对两份 json 重核一遍，结果相同。

| 档／层 | 种子 1 / 2 / 3（`t680_wire_off` 与 `cd4c85bf9` 逐场对照） | 25 项字段一致数 |
| --- | --- | --- |
| X 32 层 | s1: timeout(25) / s2: timeout(25) / s3: timeout(25) | 3/3 全等 |
| X 33 层 | s1: lost(12) / s2: won(10) / s3: won(22) | 3/3 全等 |
| A 32 层 | s1: timeout(25) / s2: lost(14) / s3: lost(13) | 3/3 全等 |
| A 33 层 | s1: lost(12) / s2: won(13) / s3: won(19) | 3/3 全等 |
| B 32 层 | s1: lost(18) / s2: timeout(25) / s3: lost(18) | 3/3 全等 |
| B 33 层 | s1: won(11) / s2: lost(12) / s3: timeout(25) | 3/3 全等 |
| C 32 层 | s1: lost(10) / s2: won(11) / s3: won(7) | 3/3 全等 |
| C 33 层 | s1: won(7) / s2: won(2) / s3: won(7) | 3/3 全等 |
| D 32 层 | s1: won(3) / s2: won(9) / s3: won(3) | 3/3 全等 |
| D 33 层 | s1: won(2) / s2: won(3) / s3: won(1) | 3/3 全等 |

## 测试

- 本机专项（cc 接手后在提交 `23d745e36` 上重跑，`并行测试.py --jobs 1 --full`，临时 HOME、测试模式关、整机 Godot ≤4）：
  - `xiyou_determinism`：372/372 通过（战斗核心必跑）
  - `xiyou_tianqi_runewords`：46/46 通过（含 T720 原 9 项＋R1 新增坏死光线开关两态命中率、霸体首领与 `sequence_buff` 拦截定点探针 2 项）
  - `xiyou_tianqi_runeword_sigs`：43/43 通过
  - `xiyou_runewords`：23/23 通过（西游档基线回归）
- 校验脚本：`语法检查.py` 1363 个 .gd 0 问题；`工具回归.py` 全部通过；`交付自检.py` 结论见回执（R1 前 `发行空壳.py check`、`天启篇数据校验.py` 退出码 0，R1 未动数据表与发行空壳范围）。
- 云端选测：<https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47993955225> 通过（提交 `23d745e36a`，`ci/luiluu/t720`，选测基准 `bd3e211c8f`，441 个场景、16 片，最长一片 15.7 分钟；`gh run watch` 退出码 0）。R1 前基线 run `47648366010` 447 场景通过。

## 本分支提交

- 6b460c0d9 T720：符文之语 2K 减益命中与技能卡护盾量实战接线＋专项＋五档同种子消融
- bd3e211c8 T720 交付单：符文之语 2K 减益命中与护盾量实战接线
- 13132595c T720：补交消融脚本 .gd.uid
- 23d745e36 T720 R1：坏死等全减益吃 2K 命中、命中计数挪到上身之后、重跑消融＋T680 快照关开关 30 场对照
- （交付单更新提交见最新 HEAD）
