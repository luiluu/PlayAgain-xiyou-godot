# 交付：luiluu/t683

- 车道／工作者：小A · T683 西游档过深渊显示掉黑龙进阶石（2903）／萨姆残核（3062）但背包没有
- 状态：可合并
- 公共规矩 v1.8＋附则 A
- 基线：`main` `2a937c476`（`github/main`，dev.1010）

## 变更记录草稿

## 2026-12-03 【小A·T683·未经审查】修复西游档深渊附加掉落（黑龙进阶石 2903／萨姆残核 3062）在开启掉落动画时只显示不入包（dev.待定）

- 玩家可见：修复西游档开启「开启掉落动画」后，在深渊通关结算看到掉落「黑龙进阶石」或「萨姆残核」但背包实际未获得的问题（天启篇行为保持不变）。
- 复现情况：
  - 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t683_abyss_drop_lock.tscn`，在修复前对 `main`（`2a937c476`）实跑复现：`19/23`（4 处精准失败：`mira_lock_gained_in_bag`、`mira_lock_grant_idempotent`、`liuying_lock_core_gained`、`liuying_lock_stone_gained`）。在开启「开启掉落动画」（`MOG_TrPopUpBattle_Key=true`）且地图 37（`深渊:无垠虚空`）敌群倒下触发掉落时，结算页 `XVictoryScreen.grouped_drops(r.drops)` 显示黑龙进阶石（2903）与萨姆残核（3062）各 1 枚，但 `logic.grant(r)` 后背包数量仍为 `0`；关闭「开启掉落动画」时则正常入包。
- 根因分析（显示与入包两条路径断开位置）：
  - **倒下即发加锁路径**：当玩家开启设置项「开启掉落动画」（`MOG_TrPopUpBattle_Key=true`）时，`XBattleLogic.setup`（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd:182`）将 `advance_loot_on_collapse` 置为 `true`。战斗中任意敌人倒下并掉落常规物品时，`resolve_collapse()`（`battle_logic.gd:4111-4118`）立即把该敌人的 `drops_of(e)` 发进背包，并将 `drop_lock` 置为 `true`（防止胜利结算重复发普通掉落）。
  - **胜利结算显示路径**：胜利时 `battle_scene.gd:3322` 调用 `var r := logic.rewards()`，其中 `battle_logic.gd:4066` 追加 `XMira.abyss_bonus(self)`（黑龙进阶石 2903，未带 `drop_lock` 放行标记）、`battle_logic.gd:4067` 追加 `_liuying_core()`（萨姆残核 3062，同样未带放行标记）；`battle_scene.gd:3385-3386` 将完整 `r` 交给 `XVictoryScreen.setup()`，结算页通过 `grouped_drops(r.drops)`（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/victory_screen.gd:57,89-100`）无条件展示全部条目，因此玩家会在结算界面看到黑龙进阶石／萨姆残核。
  - **胜利结算入包路径**：紧接着 `battle_scene.gd:3323` 调用 `logic.grant(r)`，但 `battle_logic.gd:4237-4240` 在 `drop_lock == true` 分支只放行带 `generic`（天启篇通用掉落）或 `elem_king`（元素之王的赐福）标记的条目，导致同样在 `rewards()` 阶段才生成、从未在倒下时发放的 `XMira.abyss_bonus`（2903）与 `XLiuying.core_drops`（3062）被静默过滤丢弃，背包收不到。
  - **历史原因与旧测试漏检**：冻结原版 RPGMV（v0.62.12）的 `MOG_TrPopUpBattle.js`（`$gameTemp._trBatDropLock` 直接跳过 `BattleManager.gainDropItems`）与 `installNativeMiraRuntime.js`／`installLiuyingRuntime.js`（`BattleManager.makeRewards` 追加奖励）即存在同样交互断层；旧专项 `tests/xiyou_mira_abyss.gd:44` 与 `tests/xiyou_liuying3.gd:50` 只直接调用了 `gain_drops(XMira.abyss_bonus(logic))` 或 `XLiuying.core_drops(logic)`，未覆盖「开启掉落动画 → `resolve_collapses()` 置 `drop_lock=true` → `grant(rewards())`」真实链路。
- 全量同类深渊／胜利掉落排查（验收 4）：
  - `rewards()` 内全部 4 处胜利附加掉落（`battle_logic.gd:4066-4069`）：
    1. `XMira.abyss_bonus`（黑龙进阶石 2903）：**受影响**（只显示不入包），本单已修复。
    2. `XLiuying.core_drops`（萨姆残核 3062，深渊未知存在／`<CodexLiuyingCoreDrop>` 地图）：**受影响（完全同一根因）**，经协调批复（选 A）在本单与黑龙进阶石一并修复。
    3. `XElementalKing.battle_drops`（元素之王的赐福 2911）：**不受影响**（已带 `elem_king: true` 并在 `battle_logic.gd:4240` 放行，已有 `tests/xiyou_elemental_king.gd:315-319` 覆盖）。
    4. `XTianqiDrop.battle_drops`（天启篇通用掉落）：**不受影响**（已带 `generic: true` 并在 `battle_logic.gd:4240` 放行，已有 `tests/xiyou_tianqi_drop.gd:261-262` 覆盖）。
  - 其余深渊／首领／胜利掉落模块（`XStarburstBooks.on_victory` 星爆书／阐释者、`XYunshangOrders.end_battle` 不朽天丝、`XGuyu.end_battle` 谷种金缮石、`XGarou.credit_victory` 神之触媒、`XAlienBattle.grant`／`XRiftAlien.grant`／`XTianqiAlienGear.grant` 异化装备、`XDungeon` 副本熟练度／专属书／神秘珠／种族补给／甚尔与宿傩进阶石、`XAbyssMerchant` 深渊商人等）：均直接走 `state.gain_item`／`gain_gear` 或独立账本，不经 `r.drops` 与 `drop_lock`，**均不受影响**。
- 天启篇结论（按协调要求单列）：
  - 天启篇模式下 `XMira.abyss_bonus` 与 `XLiuying.core_drops` 同样会在 `rewards()` 阶段追加且未在倒下时发放，开启「开启掉落动画」并触发 `drop_lock` 时同样存在只显示不入包的问题；本单按「只修西游档、天启篇不动」的口径在 `battle_logic.gd:4241` 加了 `if not XTianqi.active(state):` 守卫，天启篇行为保持不变，是否同步放行留待总装另定。
- 改动：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/mira.gd:409`：`XMira.abyss_bonus()` 返回的 2903 掉落项附加 `"mira_abyss": true`。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/liuying.gd:850`：`XLiuying.core_drops()` 返回的 3062 掉落项附加 `"liuying_core": true`。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd:4241-4242`：不改动原 `4240` 行，在其下方新增独立 2 行 `if not XTianqi.active(state): gain_drops((r.drops as Array).filter(func(d): return d.get("mira_abyss", false) or d.get("liuying_core", false)))`。**合并提示**：此处与法宝浸染 J4（T602，分支 `luiluu/t602`）修改 `grant()` 的 `drop_lock` 放行分支相邻，保留原 `4240` 行不变并写成独立分支，合并时直接并列保留即可。
  - 新增专项测试 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t683_abyss_drop_lock.gd`、`.gd.uid`、`.tscn`，覆盖西游档开／关掉落动画下的 2903 与 3062 显示入包一致性、普通掉落不重复发、`grant()` 幂等、真气幻化清掉落以及天启篇隔离与通用掉落回归。
- 玩家已「掉了没拿到」的补发方案（验收 5，只出方案给 Kyo，本单未实现任何自动补发）：
  - **存档可查事实**：`XMira.abyss_bonus` 与 `XLiuying.core_drops` 仅把判定结果暂存在单场战斗的 `logic` meta 中，被 `drop_lock` 丢弃时未写入 `XState`、成就或日志；存档里仅能看到当前背包／仓库存量、`actor_advance` 进阶次数、`codexAbyssMerchant` 深渊商人余额与保底记录、`boss_mastery` 首领熟练度，且 `MOG_TrPopUpBattle_Key` 存在全局 `options.json` 而非单个存档内。因此**技术上无法从存档精准反查某位玩家历史被吞了几颗**。
  - **方案 A1（推荐，零通胀、最稳妥）：不自动全员补发**。随补丁更新说明公开根因（开启掉落动画时深渊结算附加掉落未入包，现已修复），因无法从存档反查真实丢失次数，且修好后即可正常刷取（黑龙进阶石全满共需 3 枚）；若个别玩家反馈卡进度，可由 Kyo 决定是否通过口令／手动补偿。
  - **方案 A2（轻度一次性安抚补发）**：对西游档满足「已有深渊参与记录（如深渊商人账本 `codexAbyssMerchant` 非空）」且米拉尚未 3 阶的老档，下次进图时一次性补发 1 枚黑龙进阶石（用存档 `flags` 防重复，并同步决定是否按同类口径对有未知存在记录的老档补 1 枚萨姆残核）。优点是安抚受影响玩家体验好、单档最多补 1 枚不破坏后期节奏；缺点是打过深渊但实际没触发过丢失的玩家也会收到 1 枚。
  - **方案 A3（按角色缺口兜底补齐）**：对已招募米拉且打过深渊的老档直接补满差额（3 减已进阶数与现存数）。优点是彻底省心；缺点是会跳过刷取过程，不推荐。
  - **建议**：优先采用 **A1**；若 Kyo 希望照顾已踩坑玩家情绪，可选 **A2**（并一并确认是否纳入萨姆残核 3062）。
- 验证：
  - 本机单跑专项（`--headless --audio-driver Dummy`）：
    - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t683_abyss_drop_lock.tscn`：修前 `19/23`（精准复现 4 处失败）→ 修后 `23/23` 通过（退出码 0）。
    - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_mira_abyss.tscn`：`41/41` 通过（退出码 0）。
    - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_liuying3.tscn`：`50/50` 通过（退出码 0）。
    - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_elemental_king.tscn`：`1107/1107` 通过（退出码 0）。
    - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_drop.tscn`：`102/102` 通过（退出码 0）。
  - 发行空壳：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` 退出码 0（99 个脚本，998 个函数都有）。
  - 语法检查：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` 退出码 0（1325 个 `.gd`，0 个问题）。
  - 云端选测：提交 `d166944a12`（`ci/luiluu/t683`，基准 `2a937c47617abd9435e014920c68495a956081ca`），415 个场景、16 片全部通过，最长一片 17.2 分钟，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47118666920 。
  - 截图：本单为纯逻辑层掉落入包修复，无新增 UI／画面截图。
- 提交：`d166944a1`

## 交接板

- 下一步：
  - 可由总装合并 `luiluu/t683`（注意 `battle_logic.gd:4241-4242` 与 T602 `luiluu/t602` 的 `grant()` `drop_lock` 放行分支相邻，两段独立条件并列保留即可）。
  - 另留待评估：天启篇下 `XMira.abyss_bonus` 与 `XLiuying.core_drops` 在 `drop_lock=true` 时同样只显示不入包，本单按范围约定未动天启篇，需总装决定是否单开卡同步放行。
- 用户试玩说明：修复西游档开启「开启掉落动画」后，在深渊通关结算看到掉落「黑龙进阶石」或「萨姆残核」却未入包的问题。
- 需要用户决定：
  - 对此前已在西游档深渊「结算显示掉了黑龙进阶石（及萨姆残核）但背包没拿到」的老存档，是否补发以及采用上述方案 A1（不自动补发，推荐）／A2（有深渊记录老档一次性轻补 1 枚）／A3（按缺口补满），详见上文补发方案。

## 进度账

- T683 西游档深渊掉落只显示不入包修复：0% → 100%，完成复现、根因定位、全量深渊掉落排查、黑龙进阶石（2903）与同根因萨姆残核（3062）西游档修复、专项测试 `xiyou_t683_abyss_drop_lock`（23/23）及云端选测 415 场景全过（run `47118666920`），补发方案已拟定待 Kyo 拍板。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XMira.abyss_bonus` | 3 处（`git grep -nE '[^[:alnum:]_]abyss_bonus[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处（定义 1 处 `modes/xiyou/core/mira.gd:402`、生产调用 1 处 `modes/xiyou/battle/battle_logic.gd:4066`、测试调用 1 处 `tests/xiyou_mira_abyss.gd:44`）：仅在返回字典增加 `"mira_abyss": true`，`gain_drops()`、`XVictoryScreen.grouped_drops()` 与测试均只读 `kind`／`id`，向下完全兼容、不会被改坏。 |
| `XLiuying.core_drops` | 3 处（`git grep -nE '[^[:alnum:]_]core_drops[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处（定义 1 处 `modes/xiyou/core/liuying.gd:840`、生产调用 1 处 `modes/xiyou/battle/battle_logic.gd:4030`、测试调用 1 处 `tests/xiyou_liuying3.gd:50`）：仅在返回字典增加 `"liuying_core": true`，各调用方只读数组长度或 `kind`／`id`，向下完全兼容、不会被改坏。 |
| `XBattleLogic.grant` | 103 处（`git grep -nE '[^[:alnum:]_]grant[[:space:]]*\(' -- '*.gd'`） | 粗数 103 处（含同名方法 `XAlienBattle/XRiftAlien/XTianqiAlienGear/XDemonCrown/XFestRing/XShieldLedger.grant` 17 处及各测试调用；`XBattleLogic.grant` 自身定义 1 处 `modes/xiyou/battle/battle_logic.gd:4221`、生产调用 1 处 `modes/xiyou/battle/battle_scene.gd:3323`）：仅在 `drop_lock == true` 且 `not XTianqi.active(state)` 分支补发带 `mira_abyss`／`liuying_core` 标记的结算附加项，`drop_lock == false` 路径、普通掉落与天启篇分支均零改动，云端选测 415 场景全过。 |

## 本分支提交

- `d166944a1` T683：修复西游档深渊附加掉落（黑龙进阶石 2903／萨姆残核 3062）在 drop_lock 下只显示不入包
