# 交付：luiluu/t720

- 车道／工作者：T720 符文之语 2K 减益命中护盾量实战接线（小A，Neon＋high，P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【小A·未经审查】天启篇符文之语 2K 减益命中与技能卡护盾量实战接线（dev.待定）

- 对应 T680 核查 P2-2（2K 两接口是否本该进实战待查）。
- 查证结论（验收 1）：
  - 查重：`git log github/main` 无 T720 提交。
  - 设计原意：私密设计仓 `天启篇_原版养成线重做方案_v0.3.md` 第三节第 2 条明确 36 条符文之语每条＝数段＋招牌，其中 4 条数段为减益命中（4 束缚 +6%、17 洞悉破绽 +10%、24 捆仙绳 +10%、28 施咒者 +15%）、1 条数段为护盾量（21 坚不可摧 +10%）；2J（T519）专门在 `skill_rework.json` 标出 181 个减益技能标记；预算 v0.16 九.6 甲仅改结算形式，未取消这两类。
  - 漏接责任：T675（小A，2K 核心，`f99c977ce`）只把 `attack_mult`／`heal_mult`／`guard_mult` 接进 `damage.gd`，把 `shield_mult` 与 `debuff_rate_add` 留成仅单测的 0 调用空悬接口（注释误写供 T680 调用），T675 核查（cc）未察觉；T680 初版实现（`dca3a43df`，小A）顺手接进 `battle_logic.gd` 与 `tianqi_skills.gd`，小o 核查判 P2-2 越界后于 T680 R1（`ea4122138`）撤回。
  - 不接后果：这 5 条的 2L～2O 招牌本身不依赖两接口、不会白挂，但 5/36（13.9%）符文之语的 2K 数段在实战完全白挂（0 调用点），因此判定「本该接实战」。
- 实战接线（按协调者批复推进；36 条配方数与接口倍率完全不改；独立回退开关 `XTianqiRunewords.WIRE_DEBUFF_SHIELD := true`，全入口受 `XTianqiRunewords.on()` 即 `XTianqi.active` 守卫，西游档零改动）：
  - `modes/xiyou/core/tianqi_runewords.gd`：新增独立回退开关 `WIRE_DEBUFF_SHIELD`、实战入口 `battle_debuff_rate_add`／`battle_shield_mult` 及默认关闭的消融触发计数探针（`begin_wire_audit`／`end_wire_audit`／`record_debuff_wire`／`record_shield_wire`）。
  - `modes/xiyou/battle/battle_logic.gd` `code==21`（`_apply_effect`）：我方角色对敌附加有害状态时叠加 `XTianqiRunewords.battle_debuff_rate_add(u, r.get("skill", {}))`，补加 `id != DEATH_STATE and chance > 0.0` 守卫（防加成即死、防穿 0 有效度），置于状态免疫／镇定判定之前（不穿状态免疫）。
  - `modes/xiyou/battle/battle_logic.gd` `code==32`（`_apply_effect` → `add_debuff_effect`）：补传 `r.get("skill", {})` 并在 `add_debuff_effect` 中对我方对敌且 `base_rate > 0.0` 叠加 `battle_debuff_rate_add`，覆盖唯一能力弱化减益标技 10150 天坠翼击；`item` 设默认空字典 `{}`，原有 4 参调用方行为零变化。
  - `modes/xiyou/core/tianqi_skills.gd` `after_formula`：技能卡重构护盾（钟离／立希／云霄 6 招）护盾值乘 `XTianqiRunewords.battle_shield_mult(a)`，保留 `XTianqiRunewordSigs.set_shield_caster(a)` 来源追踪，不改预览模式行为。
  - 范围取舍（协调者确认）：不动 `XShieldLedger.grant`，因此璇移光迁盾、屠苏／谷雨专属期限盾不吃 `shield_mult`（避免璇移光迁盾重乘与专属机制盾被意外放大）。
- 专项与消融：
  - `tests/xiyou_tianqi_runewords.gd` 扩至 44/44（新增 9 项：开关默认与回退、`code==21` 实打翻盘、即死守卫、0 有效度守卫、状态免疫不穿透、非减益标技不加成、`code==32` 实打翻盘与 0 有效度守卫、技能卡护盾 +10% 与预览不加盾、西游档零改动对照）。
  - 新增 `tests/virtual_player/t720_rw_debuff_shield_ablation.gd`／`.tscn`，按 D271 五档（X/A/B/C/D）× 32～33 层 × 3 种子、三态判剔除中止场、回合中位数跑同种子消融（`wire_off` vs `wire_on`），60 场 0 中止，胜率与回合中位数零漂移，`wire_on` 实打减益命中评估 159 次（命中 136 次、直接翻盘 9 次）、技能卡护盾 12 次（额外 +84,998 盾量，C32 s2 实挡一次破盾）。
- 玩家可见：天启篇符文之语 2K 的减益命中（束缚／洞悉破绽／捆仙绳／施咒者）与护盾量（坚不可摧，作用于技能卡重构护盾）在实战中正式生效（不改界面文字）。

## 优化登记草稿

| 编号 | 位置 | 原版行为 | 优化 | 理由 | 恢复方法 | 执行者 | 状态 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| O-待定 | `modes/xiyou/core/tianqi_runewords.gd` `XTianqiRunewords.WIRE_DEBUFF_SHIELD` | （天启篇 2K 漏接）`debuff_rate_add` 与 `shield_mult` 仅存在于接口层、实战 0 调用点 | 将 2K 减益命中接进 `battle_logic.gd` `code==21`/`code==32`（防即死／0 有效度／不穿免疫），将 2K 护盾量接进 `tianqi_skills.gd` `after_formula`（不动 `XShieldLedger.grant`）；受 `XTianqi.active` 守卫，西游档零改动 | 养成方案 v0.3 第三节第 2 条＋2J 181 减益标＋T680 核查 P2-2（T720） | `XTianqiRunewords.WIRE_DEBUFF_SHIELD = false` | 小A（T720） | 保留 |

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
| `XBattleLogic._apply_effect` | 1 处非测试调用（`git grep -nE '[^[:alnum:]_]_apply_effect[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`modes/xiyou/battle/battle_logic.gd:3878`；另有测试 13 处） | 调用方 1 处逐处结论：`battle_logic.gd:3878` 是 `apply_effect` 唯一内部入口，签名和返回值未改；仅在天启篇且 `WIRE_DEBUFF_SHIELD` 开、我方对敌有害非即死状态且 `chance > 0.0` 时叠加 `battle_debuff_rate_add`，且不穿状态免疫；西游档及关开关时加成恒为 0.0，行为零变化 |
| `XBattleLogic.add_debuff_effect` | 3 处非测试调用（`git grep -nE '[^[:alnum:]_]add_debuff_effect[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`modes/xiyou/battle/battle_logic.gd:3960`、`modes/xiyou/core/alien_battle.gd:1202`、`modes/xiyou/core/xinmo_traits.gd:319`） | 调用方 3 处逐处结论：新增第 5 参 `item: Dictionary = {}` 默认空字典、返回值仍为 `bool`。（1）`battle_logic.gd:3960` 传入 `r.get("skill", {})`，仅天启篇我方施放带减益标技（如 10150 天坠翼击）且 `base_rate > 0.0` 时叠加 `battle_debuff_rate_add`；（2）`alien_battle.gd:1202`（异化词条传染）与（3）`xinmo_traits.gd:319`（心魔斩尘弱化）均按原 4 参调用，`item` 为 `{}`，`debuff_rate_add` 对空 `item` 恒返回 0.0，行为与改前完全一致 |
| `XTianqiSkills.after_formula` | 1 处非测试调用（`git grep -nE '[^[:alnum:]_]after_formula[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`modes/xiyou/core/formula_execution.gd:48`；另有测试 4 处） | 调用方 1 处逐处结论：`formula_execution.gd:48` 仅在 `execute=true`（正式结算、非预览估值）调用，签名未改；改后仅当 `battle_shield_mult(a) != 1.0` 时对技能卡护盾量乘倍率并保留坚不可摧来源追踪；西游档／未装备坚不可摧／关开关时 `mult == 1.0`，计算路径与结果与改前一致 |
| `XTianqiRunewords.WIRE_DEBUFF_SHIELD`（新增开关，默认 `true`） | 2 处非测试读取（`git grep -nE 'WIRE_DEBUFF_SHIELD' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`：`modes/xiyou/core/tianqi_runewords.gd:493`、`modes/xiyou/core/tianqi_runewords.gd:500`） | 调用方 2 处逐处结论：分别守卫 `battle_shield_mult` 与 `battle_debuff_rate_add`，且与 `on()`（即 `XTianqi.active`）与并；关此开关即可一键回到 T720 前行为，不影响 2K 其余数段与 2L～2O 招牌 |

## 数值报告：逐种子分布（D271 五档 × 32～33 层 × 3 种子同种子消融）

配置：`tests/virtual_player/t720_rw_debuff_shield_ablation.tscn`（基准 D271 五档基准队 X/A/B/C/D，32～33 层，战争线，上限 25 回合，`base_seed=20261123`，种子 `1/2/3`，不穿神器，三态判剔除中止场，临时 HOME、`--audio-driver Dummy`、测试模式关）。给带减益招的队员换穿 62 施咒者（+15% 减益命中），给带技能卡护盾的队员（钟离／立希／云霄）换穿 73 坚不可摧（+10% 护盾量）；X／A 档无 2K 符文之语作零漂移对照。对照开关：`wire_off`（`WIRE_DEBUFF_SHIELD=false`，其余全开）vs `wire_on`（`WIRE_DEBUFF_SHIELD=true`，其余全开）。

原始归档（已入仓 `00_项目管理/归档/交付截图/luiluu_t720/`）：
- `ablation_run.log`
- `ablation_wire_off.json`、`ablation_wire_off.log`、`ablation_wire_off_summary.md`
- `ablation_wire_on.json`、`ablation_wire_on.log`、`ablation_wire_on_summary.md`

### 逐场逐种子明细（30 组同种子对照，共 60 场，全部计入、0 中止剔除）

| 档／层 | 种子 | wire_off 结果（回合） | wire_on 结果（回合） | wire_on 减益状态评/中/翻/免 | wire_on 护盾评/额外盾量 | 剔除没有、为什么 |
| --- | --- | --- | --- | --- | --- | --- |
| X 32 层 | 1 / 2 / 3 | timeout(25) / timeout(25) / timeout(25) | timeout(25) / timeout(25) / timeout(25) | 0/0/0/0（3 场均 0） | 0/+0（3 场均 0） | 没剔除（0 中止） |
| X 33 层 | 1 / 2 / 3 | lost(10) / won(10) / won(13) | lost(10) / won(10) / won(13) | 0/0/0/0（3 场均 0） | 0/+0（3 场均 0） | 没剔除（0 中止） |
| A 32 层 | 1 / 2 / 3 | timeout(25) / timeout(25) / lost(13) | timeout(25) / timeout(25) / lost(13) | 0/0/0/0（3 场均 0） | 0/+0（3 场均 0） | 没剔除（0 中止） |
| A 33 层 | 1 / 2 / 3 | lost(10) / won(13) / won(17) | lost(10) / won(13) / won(17) | 0/0/0/0（3 场均 0） | 0/+0（3 场均 0） | 没剔除（0 中止） |
| B 32 层 | 1 / 2 / 3 | lost(18) / timeout(25) / lost(17) | lost(18) / timeout(25) / lost(17) | s1: 3/2/0/0；s2: 36/32/4/0；s3: 9/8/1/0 | 0/+0（3 场均 0） | 没剔除（0 中止） |
| B 33 层 | 1 / 2 / 3 | won(5) / lost(13) / timeout(25) | won(5) / lost(13) / timeout(25) | s1: 9/8/0/0；s2: 5/5/0/0；s3: 19/16/3/0 | 0/+0（3 场均 0） | 没剔除（0 中止） |
| C 32 层 | 1 / 2 / 3 | lost(10) / won(11) / won(7) | lost(10) / won(11) / won(7) | s1: 7/7/0/0；s2: 12/12/0/0；s3: 21/21/0/0 | s1: 2/+13,662；s2: 4/+28,166；s3: 2/+14,754 | 没剔除（0 中止） |
| C 33 层 | 1 / 2 / 3 | won(7) / won(2) / won(6) | won(7) / won(2) / won(6) | s1: 4/4/0/0；s2: 2/2/0/0；s3: 2/2/0/0 | s1: 2/+13,662；s2: 0/+0；s3: 2/+14,754 | 没剔除（0 中止） |
| D 32 层 | 1 / 2 / 3 | won(3) / won(9) / won(3) | won(3) / won(9) / won(3) | s1: 5/2/0/0；s2: 14/12/1/0；s3: 4/2/0/0 | 0/+0（3 场均 0） | 没剔除（0 中止） |
| D 33 层 | 1 / 2 / 3 | won(2) / won(3) / won(1) | won(2) / won(3) / won(1) | s1: 1/0/0/0；s2: 4/1/0/0；s3: 2/0/0/0 | 0/+0（3 场均 0） | 没剔除（0 中止） |

统计量（全部 30 场有效样本计入，0 中止剔除）：
- `wire_off`（1928.32s）：总胜场 17/30，回合数均值 12.60、中位数 10.5、最小～最大 1～25、标准差 8.28；触发计数全 0。
- `wire_on`（1912.51s）：总胜场 17/30，回合数均值 12.60、中位数 10.5、最小～最大 1～25、标准差 8.28；各档胜率与回合中位数零漂移（X32 0/3 t_med=25、X33 2/3 t_med=10、A32 0/3 t_med=25、A33 2/3 t_med=13、B32 0/3 t_med=18、B33 1/3 t_med=13、C32 2/3 t_med=10、C33 3/3 t_med=6、D32 3/3 t_med=3、D33 3/3 t_med=2）。
- 实打触发证据（`wire_on`）：
  - `code==21` 减益状态评估 159 次、命中 136 次、直接因 +15% 翻盘命中 9 次（B32 s2 4 次、B32 s3 1 次、B33 s3 3 次、D32 s2 1 次）、状态免疫拦截 0 次。
  - `code==32` 能力弱化评估 0 次（D271 五档队伍未带唯一标技 10150 天坠翼击，已由本机专项 `t720_debuff_code32_wire` 与 `t720_debuff_code32_zero_rate_guard` 实测覆盖）。
  - 技能卡护盾评估 12 次（基础盾合计 849,972、最终盾合计 934,970、额外 +84,998 盾量）；C32 s2 额外 +28,166 盾量实际挡下一次破盾（`shield_hold` 由 2 降至 1）。

## 测试

- 本机专项（临时 HOME、`--audio-driver Dummy`、测试模式关、整机 Godot ≤4）：
  - `xiyou_tianqi_runewords`：44/44 通过（含 T720 新增 9 项）
  - `xiyou_tianqi_runeword_sigs`：43/43 通过
  - `xiyou_runewords`：23/23 通过（西游档基线回归）
- 校验脚本：`发行空壳.py check` 退出码 0；`天启篇数据校验.py` 全部通过（退出码 0）。
- 云端选测：<https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47648366010> 通过（提交 `6b460c0d90`，`ci/luiluu/t720`，选测基准 `0433fdd1e4`，447 个场景、16 片，最长一片 19.1 分钟；偶发并行失败单跑通过 2 项：`xiyou_tianqi_battle_seed.tscn`、`xiyou_tianqi_deck_phys_amp.tscn`，按云端规则算通过）。

## 本分支提交

- 6b460c0d9 T720：符文之语 2K 减益命中与技能卡护盾量实战接线＋专项＋五档同种子消融
