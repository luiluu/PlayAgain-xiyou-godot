# 交付：luiluu/t602

- 车道／工作者：T602 法宝浸染 J4 材料（启封）（小A，Gemini 4 Neon＋high，职级 P8）
- 状态：可合并
- 依据：定稿 `luiluu/fabao-jinran` `574c078de` `00_项目管理/设计草稿/天启篇_法宝浸染_v0.5.md` 第 8.1、10、14 节 J4（事项 96）；J0 本命实核表 `a9133cbda` 第五节；协调批复口径（1～33 层守层者首胜同时校验持久 `got` 与 `var20 <= 层`；`XTianqiJinran.ENABLED` 默认保持 `false`，全部发放受 `on(s)` 守卫，表外物品 3401 仅对启封档可见）；公共规矩 v1.8＋附则 A。

## 变更记录草稿

### 2026-12-03 【小A·T602·未经审查】天启篇（启封）法宝浸染 J4 材料「异源」与全部来源发放接入（dev.待定）
- 玩家可见：启封档新增法宝浸染材料「异源」（不可买卖，开关默认保持关，待 J5～J8 收口后统一开放），接入普通战斗（含挂机）、副本首领四档、1～30 层守层者（含替身）首胜与 10／20／30 节点、31～33 层守层者首胜、34～36 层首胜与再挑战、藏宝图宝点等游戏内来源；西游档零改动。
- **表外物品与数值表**：`03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/jinran.json` 补填 `material_item = 3401` 与 `sources` 整数配置表（普通战斗三档千分表、副本四档倍数、1～30 守层者首胜三档与 10／20／30 节点、31～33 首胜、34～36 首胜与再挑战、宝点数量区间）；`03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 同步补齐 `sources` 校验规则。`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_jinran.gd` 新增表外物品 3401「异源」（借 2873 底模，`price = 0` 不可卖、非消耗、`occasion = 3`），`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xdb.gd` 的 `rec` 表外号段新增分派，仅对 `XTianqi.active` 启封档可见。
- **五处调用点接线（全部受 `XTianqiJinran.on(s)` 守卫）**：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd`：`rewards()` 挂载 `XTianqiJinran.battle_drops(self)`（按数量逐条产出掉落项以兼容 `XVictoryScreen.grouped_drops` 显示；`logic.random == null` 退路走 `XTianqiRandom.save_stream(s, "jinran|battle|" + XTianqiRandom.battle_key(s, int(logic.troop_id)))`，不再调用全局 `randi()`），`grant(r)` 放行 `jinran` 标记过 `drop_lock`（已合入最新 `main` 的 T683 西游档 `mira_abyss`/`liuying_core` 放行并保留两边逻辑）并调 `XTianqiJinran.commit_battle(self, r)` 落盘首胜去重（输、逃、仅预览不发、不写 `got`）；自动排除真气试炼、五条悟试炼、31～36 层守层者／巅峰战、副本内 Boss 战（防与 `boss_reward` 重复掷）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/dungeon.gd`：`battle_finished` 初始化 `jinran = false`，`boss_reward(s)` 在 `battle.won` 且每场仅一次条件下按 `battle.floor` 与 `VAR_TIER`（1～4）调用 `XTianqiJinran.grant_dungeon_boss`。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_rewards.gd`：`after_map_battle` 挂 31～33 层守层者首胜（排除 `XTianqiSummit.last_was_hongjun()` 借 469 敌群）；`after_hongjun`、`after_shadow`、`after_final` 挂 34～36 层首胜（来源键 `jinran|summit|层`，只一次）与大厅再挑战（每场固定量）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/treasure_map.gd`：`_dig` 已按 T688 顺序预先写好：先取 `var items: Array = spot.item`，启封档且存在 `item_gain_blocked` 时先过滤被挡物品、再判空 `if items.is_empty()`、非空时再对副本追加 3401 并按 `v` 确定 1～3 个发放，不修改缓存的 `spots()` 或原版 `Plugins.json`。
- **专项测试**：新增 `03_再刷重制_Godot/01_Godot工程/tests/tianqi_jinran_material.{gd,tscn}`（21/21），逐条覆盖派单 8 项验收、7 类来源、真气试炼排除、开关关着与西游档零改动、`logic.random == null` 直接调 `battle_drops` 走天启存档随机流可复现且不触全局随机，以及藏宝图宝点用例兼容 T688 过滤后候选长度。

## 验收逐条核对（卡上 8 条）

1. **输不发**：✓。普通战／守层者败退不走 `grant`、副本首领 `result=2` 不进 `battle.won`、31～36 层 `result=2` 提前返回，均不发异源、不写 `got`（`1_2_battle_lose_escape_preview`、`1_2_dungeon_lose_escape`、`1_2_rewards_lose_escape`）。
2. **逃不发**：✓。普通战／守层者／副本首领／31～36 层 `result=1` 均不发异源、不写 `got`（同上）。
3. **读档不发**：✓。读回战前存档为 0 且无 `got`；读回战后存档经 `XTianqiSave.after_load` 不重复发放且再战 10 层不再发（`3_reload_no_grant`）。
4. **首胜只一次（替身也认）**：✓。1～30 层含 `XZhenqi.GUARDIANS` 与 `STAND_IN_GUARDIANS` 混合实跑累计 5/10/20/30 层严格为 10/30/90/180（30 层结算页聚合 `×36`、过 `drop_lock`），同层原版／替身互换再打 0；31～33 层首胜累计 204 且排除 34 层鸿钧借 469；34～36 层首胜 `jinran|summit|34..36` 只一次、再挑战可重复（`4_guardian_1_30_cumulative`、`4_stand_in_dedup_once`、`4_guardian_31_33_and_hongjun_excl`、`4_summit_34_36_first_and_repeat`）。
5. **挂机和手打一样**：✓。同一固定存档种子下，挂机开着 `DropShield` 与全品质 `pingbi_quality` 跑 80 场与手打逐场一致，且 `XHangUpAuto.after_battle_sell` 不卖异源（`5_hangup_equals_manual`）。
6. **不吃难度倍率和掉率加成**：✓。最低难度 1 与最高难度 5（叠饥荒线与寻宝猎人状态）下，普通战斗三档千分边界与副本首领四档千分边界均完全一致，且副本内 Boss 战不在 `battle_drops` 双重掷（`6_ordinary_bands_no_diff_drop_mult`、`6_dungeon_4tiers_oneshot_no_double`）。
7. **楼层图和副本认层对**：✓。身处楼层图时优先认图名楼层（`var20=31` 在 5 层图仍走 1～10 档），不带层名图与副本按进度层 `var20-1`（进度层 0 不掉，15 层走 11～20 档，副本首领同理）（`7_floor_map_and_dungeon_layer`）。
8. **J0 第五节（30～33 层经大厅牢妲 EV062 再挑战走 guardian late_repeat；异源首胜只按浸染持久去重发，再战不发首胜量）**：✓。实核 `XTianqiDrop.guardian_grades(s, 466)` 仍走 `late_repeat`（6 件），异源首胜按持久 `got` 与 `var20 <= 层` 双检，30 层首胜后再战 0，已过 30～33 层旧档去牢妲再战 30～33 均 0（`8_laoda_30_33_late_repeat_no_first`）。

## 交接板

- 下一步：
  - **与 T688 合并顺序注明（交付时 T688 尚未合入 `main`，总装先合 T688 再合 T602 时按此顺序解冲突）**：
    1. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd` 约 4070 行 `rewards()` 末尾：保留 `drops.append_array(XTianqiJinran.battle_drops(self))` 在 T688 的 `drops = _tianqi_gainable(drops)` 过滤之前；
    2. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/treasure_map.gd` 约 168-177 行 `_dig` 物品段：已预先按「取 `var items = spot.item` → 过滤被挡物品（`item_gain_blocked`）→ 判空 `if items.is_empty()` → `else:` 追加浸染材料 `jid` 并按 `v` 算数量 `cnt` 发放」的顺序写好（`tests/tianqi_jinran_material.gd` 第 9 项亦已兼容过滤后的候选长度），合入 T688 后直接保持该顺序即可。
  - 待换家核查后由总装合入 `main`；后续 J5 界面（异源池窗口）、J6 美术（异源正式图标，当前暂借 2873 图标 160）、J7 文字（异源物品说明待小A 审定）、J8 标定可直接使用 `XTianqiJinran.material_id()`（3401）与 `jinran.json` 的 `sources` 旋钮。
- 用户试玩说明：
  - 开关 `XTianqiJinran.ENABLED` 仍默认关闭（待 J5～J8 完成后统一开启），当前对玩家无可见变化；西游档零改动。
- 需要用户决定：无（1～33 层首胜双检口径与开关默认关均已获协调确认）。

## 进度账

- 法宝浸染 J4 材料（T602）：0% → 100%，依据：物品 3401「异源」与 7 类来源发放／去重全部落码接线，已合入最新 `main`（含 T683）并消除 `battle_drops` 全局 `randi()` 退路；新增专项 `tianqi_jinran_material.tscn` 21/21、本地回归与 T683 专项全过、随机守卫与工具快速回归 24/24、数据校验与发行空壳退出 0、最新云端选测 725 场景／16 片（run 47187287353）全绿。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDB.rec` | 3405 处（`git grep -nE '[^[:alnum:]_]rec[[:space:]]*\(' -- '*.gd'`） | 调用方 3405 处逐处结论：仅在 `id >= t.size()` 且 `name == "Items"` 且 `id == 3401` 且 `XTianqi.active(XState.current)` 时分派 `XTianqiJinran.new_rec`；所有表内号段与西游档零影响（`xiyou_t574_lag.tscn` 44/44 与 43141 条对照 0 差）。 |
| `XBattleLogic.rewards` | 66 处（`git grep -nE '[^[:alnum:]_]rewards[[:space:]]*\(' -- '*.gd'`） | 调用方 66 处逐处结论：仅追加 `XTianqiJinran.battle_drops(self)`（开关关或西游档返回空数组，不触随机流）；在 `zq_trial_loot` 清空前接入，试炼与现有掉落流不受影响。 |
| `XBattleLogic.grant` | 92 处（`git grep -nE '[^[:alnum:]_]grant[[:space:]]*\(' -- '*.gd'`） | 调用方 92 处逐处结论：`drop_lock` 过滤放行 `jinran` 标记，末尾调 `XTianqiJinran.commit_battle(self, r)`（仅在胜利且存在 `jinran_got` 时写 `got`）；开关关与西游档空操作。 |
| `XDungeon.battle_finished` | 8 处（`git grep -nE '[^[:alnum:]_]battle_finished[[:space:]]*\(' -- '*.gd'`） | 调用方 8 处逐处结论：`battle` 字典新增 `"jinran": false` 单次守卫键，其余键与行为不变。 |
| `XDungeon.boss_reward` | 9 处（`git grep -nE '[^[:alnum:]_]boss_reward[[:space:]]*\(' -- '*.gd'`） | 调用方 9 处逐处结论：末尾在 `battle.won` 且未领过 `battle.jinran` 时调 `XTianqiJinran.grant_dungeon_boss`；开关关与西游档返回 0，不增 toast 不动 RNG（`xiyou_dungeon.tscn` 6954/6954 全过）。 |
| `XTianqiRewards.after_shadow`／`after_final`／`after_hongjun`／`after_map_battle` | 3／3／4／27 处（`git grep -nE '[^[:alnum:]_](after_shadow|after_final|after_hongjun|after_map_battle)[[:space:]]*\(' -- '*.gd'`） | 调用方合计 37 处逐处结论：原 `on(s)` 分支逻辑与返回条件完整保留，仅在胜利（`result == 0`）后追加 `XTianqiJinran` 首胜／再挑战发放；开关关与西游档返回 0、无额外对话（`xiyou_tianqi_rewards.tscn` 81/81 全过）。 |
| `XTreasureMap._dig` | 3 处（`git grep -nE '[^[:alnum:]_]_dig[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：仅在 `roll < 20` 且 `XTianqiJinran.treasure_item_id(s) > 0` 时对 `spot.item` 副本追加 3401；开关关与西游档 `jid == 0`，走原路径零改动（`xiyou_treasure_map.tscn` 35/35 全过）。 |

## 验证与云端选测

- **本地专项与回归（`--headless --audio-driver Dummy`，合入 `main` 与随机守卫返修后实跑）**：
  - `tests/tianqi_jinran_material.tscn`：21/21（含新增 `12_null_random_reproducible_no_global_rng`）
  - `tests/xiyou_t683_abyss_drop_lock.tscn`：23/23（确认与 T683 合并后 `grant()` 两边放行均通过）
  - `tests/tianqi_jinran.tscn`：51/51
  - `tests/tianqi_jinran_bind.tscn`：65/65
  - `tests/xiyou_tianqi_drop.tscn`：102/102
  - `tests/xiyou_tianqi_rewards.tscn`：81/81
  - `tests/xiyou_treasure_map.tscn`：35/35
  - `tests/xiyou_dungeon.tscn`：6954/6954（返修前同本单实跑；本次云端选测 47187287353 复验通过）
  - `tests/xiyou_tianqi_shell_hide.tscn`：15/15（返修前同本单实跑；本次云端选测 47187287353 复验通过）
  - `tests/xiyou_t574_lag.tscn`：44/44（返修前同本单实跑；本次云端选测 47187287353 复验通过）
- **工具与静态自检**：
  - `python3 03_再刷重制_Godot/07_开发环境/随机守卫.py`：退出码 0（102 个天启篇脚本零未注明全局随机）
  - `python3 03_再刷重制_Godot/07_开发环境/测试随机守卫.py`：退出码 0（9/9 通过，含 `test_project_clean`）
  - `python3 03_再刷重制_Godot/07_开发环境/工具回归.py`：退出码 0（24/24 全部通过）
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：退出码 0（含 `jinran.json` 新增 `sources` 规则校验）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（99 个脚本，1005 个函数齐全）
  - 截图：不涉及（本单无新界面或画面改动）
- **云端选测**：
  - **最新增量选测（预写 T688 顺序后，提交 `c8797b79d7`，基准 `77a35e7cf9`，8 个场景／1 片，最长一片 7.8 分钟，全部通过）**：[云端选测 47192734712](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47192734712)
  - **全量影响面选测（合入 `main`＋随机守卫返修后，提交 `12b1834a0b`，基准 `e4e2939190`，725 个场景／16 片，最长一片 16.7 分钟，一次全部通过）**：[云端选测 47187287353](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47187287353)
  - 历史选测记录：`42997b4170`（729 场景／16 片，[云端选测 47116812840](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47116812840)）、`631902f0cb`（1 场景／1 片，[云端选测 47176766029](https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47176766029)）

## 本分支提交

- `4d8608048` WIP: T602 法宝浸染 J4 异源物品定义、数值表与发放／去重核心逻辑
- `42997b417` T602 法宝浸染 J4 接线与专项：接入五处调用点并补专项 `tianqi_jinran_material` 20/20
- `631902f0c` T602 专项去抖动：固定 `5_hangup_equals_manual` 存档种子与测试模式隔离
- `aca704d61` T602 交付单 `luiluu_t602.md`（含云端选测 47116812840／47176766029）
- `fb86a5191` T602 补齐 `tests/tianqi_jinran_material.gd.uid` 与交付单提交记录
- `52992fd95` T602 合并最新 `main`（含 T683 `grant` `drop_lock` 改动），保留两边放行逻辑
- `12b1834a0` T602 修复随机守卫：`battle_drops` 无 `logic.random` 退路改走 `XTianqiRandom.save_stream`，并补复现与不触全局随机测试（21/21）
- `77a35e7cf` T602 更新交付单：随机守卫返修、合入 `main`、工具快速回归与云端选测 47187287353
- `c8797b79d` T602 预写 T688 兼容：`treasure_map._dig` 先过滤被挡物品再判空再追加异源，专项同步兼容过滤后长度
- （本提交）更新交付单 `luiluu_t602.md`（注明 T688 两处合并顺序与最新增量云端选测 47192734712）
