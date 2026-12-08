# 交付：luiluu/t747

- 车道／工作者：T747 洪荒碑专项失败定位与修复／小A（Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-08 【小A·未经审查】T747 修复 xiyou_honghuang_monument 回退阶段夹具并补四阶覆盖断言（dev.待定）

- 二分定位：`git bisect --first-parent e2336edeb a35387681` 逐合并实测，确认首个引入 `xiyou_honghuang_monument` 66/67 失败（`FAIL rollback.stage3_decay_restored [0, 5]`）的合并提交为 `c8ee56b06`（`合并 luiluu/t733`，dev.1048）；其前序 `5377787f2`（`合并 luiluu/t741`）仍为 67/67 全绿。
- 根因判定：**测试夹具／断言过期，非游戏代码回归**。
  1. `tests/xiyou_honghuang_monument.gd` 写于 T460（彼时大厅最高为三阶），第 2b 节循环结束后将 `XLobbyCorruption.STAGE_OVERRIDE` 置回 `0`（第 329 行），第 5 节 `rollback.stage3_decay_restored` 默认 `STAGE_OVERRIDE == 0` 处于大厅三阶，断言关闭洪荒碑后恢复三阶 9 家具＋5 灯。
  2. T708（`ea696968d`）新增四阶并在公共夹具 `TestEnv.isolate()`（`tests/xiyou_test_env.gd:22`）一并标记 `rift4`，此后 `STAGE_OVERRIDE == 0` 时 `XRift.stage()` 返回 `4`。
  3. T729（`fc10eaed2`／`4436b7ecc`）与 T737（`69361e08f`）实装大厅四阶表现：按设计在四阶正式整图底图就绪（`_s4_art_ready == true`）后隐藏三阶程序腐烂家具（`modes/xiyou/map/lobby_corruption.gd:1785` `_decay_furniture_node.visible = on and not _s4_art_ready`），灯具由 `_s4_lamp_layer` 接管并继续按洪荒碑显隐 `north_candle_e`（开碑 4 灯、关碑 5 灯）；因 `4436b7ecc` 令 `STAGE_OVERRIDE == 3` 保持三阶，第 2b 节未报错，而 T729／T737 合入时四阶正式贴图尚未入库（`_s4_art_ready == false`），掩盖了第 5 节实际进入四阶的问题。
  4. T733（`c8ee56b06`）合入 `content/lobby/hall_stage4_*.png` 正式四阶贴图后，第 5 节 `STAGE_OVERRIDE == 0` 正式启用四阶底图（`_s4_art_ready == true`），`decay_furniture_count()` 按设计为 `0`、`decay_lamp_count()` 按设计恢复为 `5`，返回 `[0, 5]` 触发旧三阶断言。实际游戏代码在三阶（9 家具＋5 灯）与四阶（0 三阶家具＋5 四阶灯）下回退均正常，无需改动游戏代码。
- 改动内容（仅改 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_honghuang_monument.gd`）：
  - 第 5a 节在 `rollback.stage3_decay_restored` 前显式设 `XLobbyCorruption.STAGE_OVERRIDE = 3`，真正验证三阶关闭洪荒碑后的 9 家具＋5 灯完整恢复；
  - 新增第 5b 节 `rollback.stage4_decay_restored`，在 `STAGE_OVERRIDE = 0`（四阶正式底图 `_s4_art_ready == true`）下验证关碑后三阶程序家具保持 `0`、四阶灯具由 `4` 恢复为 `5`；
  - 第 2b 节阶段×庆典矩阵补入 `[4, false]` 与 `[4, true]`，覆盖四阶平时／庆典下洪荒碑存在、去花盆、可调查及四阶灯具隐藏（4／2 灯），总断言 67 → 76。
- 验证：
  - 本机 Godot 4.7.2（跑前 `pgrep -x Godot` 为 0，临时 HOME、`--headless --audio-driver Dummy`、测试模式关）：`xiyou_honghuang_monument.tscn` 76/76 全部通过；
  - `语法检查.py`：1369 个 `.gd`，0 个问题；
  - `工具回归.py`：24/24 全部通过；
  - `发行空壳.py check`：102 个脚本、1087 个函数全部通过（退出码 0）；
  - 云端选测（`ci/luiluu/t747`，提交 `d6b53d82c8`，基准 `e2336edeb6`）：1 个场景、1 片全部通过（最长 0.3 分钟），运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48046084252 。

## 交接板

- 下一步：由小o 换家核查 `luiluu/t747` 后由总装并入 `main`。
- 用户试玩说明：无（仅测试夹具与断言同步至大厅四阶预期，不改游戏行为）。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

- 无。

## 本分支提交

- `d6b53d82c` T747 修复 xiyou_honghuang_monument 回退阶段夹具并补四阶覆盖断言
