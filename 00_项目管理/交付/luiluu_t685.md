# 交付：luiluu/t685

- 车道／工作者：T685 天启篇深渊附加掉落（2903、3062）drop_lock 放行／小A（gemini-4-hydrogen，职级 P7）
- 状态：可合并
- 基线：`batch/xmas-1216a` `ded169432`

## 变更记录草稿

### 2026-12-16 【小A·T685·未经审查】修复天启篇深渊附加掉落（黑龙进阶石 2903／萨姆残核 3062）在 drop_lock 下只显示不入包（dev.待定）

- 玩家可见：修复天启篇开启「开启掉落动画」后，在深渊通关结算看到掉落「黑龙进阶石」或「萨姆残核」却未入包的问题；西游档零改动。
- 基线与复现：
  - 确认 `batch/xmas-1216a`（`ded169432`）已包含 T602（`fa5ea6f80`、`52992fd95`）与 T683（`d166944a1`、`f3746d2a1`）。
  - 修复前运行新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_t685_abyss_drop_lock.tscn`：`47/58`（11 处精准失败，均为天启篇开掉落动画 `drop_lock=true` 时结算 `XVictoryScreen.grouped_drops(r.drops)` 显示 2903／3062 而 `grant(r)` 后背包增量为 0）。
- 修改内容：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd` `grant()`：将 `mira_abyss`（2903）与 `liuying_core`（3062）合并进 `drop_lock == true` 的统一放行过滤条件（移除 T683 遗留的 `if not XTianqi.active(state):` 限制），天启篇与西游档在倒下即发加锁时均于胜利结算发放两类附加掉落，受 `_rewards_granted` 幂等守卫不重复发；`drop_lock == false` 路径及西游档行为零改动。
  - `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t683_abyss_drop_lock.gd`：第 6 节天启篇对照按 T685 放行后口径更新（`tianqi_mira_granted_under_lock`、`tianqi_liuying_granted_under_lock`，23/23 通过），第 1～5 节西游档用例原样保留。
  - 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_t685_abyss_drop_lock.{gd,gd.uid,tscn}`（58/58 通过）：覆盖动画开／关、仅 2903／仅 3062／双方同中、寻常（3%）与证道（6%）路线、背包满（`XState.item_max(2903) == 9999`、`XState.item_max(3062) == 999` 及差 1 满）、自动战斗（场内 `logic.auto = true` 与挂机 `XHangUp` 含 `DropShield`）、真气幻化清掉落及西游档零改动对照。
- 验证：
  - 修复前复现：`xiyou_tianqi_t685_abyss_drop_lock.tscn` `47/58` → 修复后 `58/58` 通过。
  - 本机单进程（`--jobs 1`）`grant` 相关专项与 `xiyou_determinism`（18/18 场景全过，日志 `03_再刷重制_Godot/04_验证/本地结果/并行测试/20261216_080645_qmfepzc1`）：
    - `xiyou_tianqi_t685_abyss_drop_lock.tscn`：58/58
    - `xiyou_t683_abyss_drop_lock.tscn`：23/23
    - `xiyou_determinism.tscn`：372/372
    - `tianqi_jinran_material.tscn`：21/21
    - `xiyou_tianqi_t688.tscn`：233/233
    - `xiyou_tianqi_drop.tscn`：116/116
    - `xiyou_elemental_king.tscn`：1107/1107
    - `xiyou_t622_pity.tscn`：192/192
    - `xiyou_xmas_rewards.tscn`：86/86
    - `xiyou_mira_abyss.tscn`：41/41
    - `xiyou_liuying3.tscn`：50/50
    - `xiyou_battle_drop.tscn`：19/19
    - `xiyou_drop_record.tscn`：26/26
    - `xiyou_gojo_trials.tscn`：163/163
    - `xiyou_tianqi_medal_sure.tscn`：56/56
    - `xiyou_tianqi_alien_gear.tscn`：56/56
    - `xiyou_tianqi_breaker_c2.tscn`：117/117
    - `xiyou_battle.tscn`：9/9
  - 云端选测（`--affected`，基准 `ded169432`）：提交 `44b6bc8f06`（`ci/luiluu/t685`），451 个场景、16 片全部通过，最长一片 17.6 分钟，0 失败 0 偶发，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49745667608 。
  - `语法检查.py`：1480 个 `.gd`，0 个问题，退出码 0。
  - `发行空壳.py check`：117 个脚本，1285 个函数都有，退出码 0。
  - `工具回归.py`：25/25 全部通过，退出码 0。
  - 截图：本单为纯逻辑层掉落放行修复，无新增 UI／画面截图。

## 交接板

- 下一步：圣诞补丁推出前不合并；圣诞补丁推出后由总装并入目标分支。
- 用户试玩说明：修复天启篇开启「开启掉落动画」后，深渊结算显示掉落「黑龙进阶石」或「萨姆残核」却未进背包的问题。
- 需要用户决定：无。

## 进度账

- T685 天启篇深渊附加掉落（2903、3062）drop_lock 放行：0% → 100%，完成 T602／T683 基线核对、修复前复现（47/58）、天启篇放行修改、新专项 58/58、grant 与 determinism 18 场景全过、云端 `--affected` 451 场景全绿（run `49745667608`）。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic.grant` | 170 处（`git grep -nE '[^[:alnum:]_]grant[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 170 处逐处结论（含同名方法及测试调用；生产代码 `modes/` 38 处，其中 `XBattleLogic.grant` 定义 1 处 `modes/xiyou/battle/battle_logic.gd:4852`、生产调用 1 处 `modes/xiyou/battle/battle_scene.gd:3624`）：仅在 `drop_lock == true` 分支将 `mira_abyss` 与 `liuying_core` 合并进放行过滤，天启篇与西游档统一处理；`drop_lock == false` 路径、常规掉落不重发、`grant()` 幂等与西游档行为均零改动，本机 18 场景与云端 451 场景全过。 |

## 本分支提交

- `44b6bc8f0` T685 天启篇：drop_lock 放行深渊附加掉落（2903／3062）
- （本交付单提交）
