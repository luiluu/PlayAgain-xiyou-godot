# 交付：luiluu/t661

- 车道／工作者：T661 main 红灯 xiyou_tianqi_swap_view／Sonnet＋medium（职级 P6）
- 状态：可合并

## 验收

1. **查清是哪次合并引入**：不是 T641／T644／T654／T657／T647／T642 中的任何一次，没有「引入点」。逐个检出对比：`2bf37fb9d^1`（T641 之前）本机同样 55/62，`fcdd48ecf`（T640）56/62，`4e371fb95` 57～58/62，通过数每次不同。根因是**测试没隔离配置**（见下）：`XConfig` 默认读本机真实 `options.json`，Kyo 本机开了「进战斗默认自动」（`codexBattleAutoDefault`，O-383，`battle_scene.gd:151,157`）后，专项里 `XBattleScene.setup` 一开局 `logic.auto = true`，场景自动一路打到第 3 回合，永远停不到玩家输入（`scene_waiting_input_1／39` 失败）；自动战斗中途助力位吕布被烙印发作换进 `logic.actors`，演出器 `_perform_finish`（`sequence_player.gd:641`）遍历 `logic.actors` 时精灵表里还没有他，于是 `set_mirror on Nil`。红灯随本机设置而来，所以每次通过数不一样。
2. **修到 62/62，不改测试意图**：`tests/xiyou_tianqi_swap_view.gd` 的 `_run` 开头把 `XConfig.path_override` 指到专项自己的空配置（默认全关），结尾还原。只加 5 行，断言一条没动。本机连跑 3 次均 62/62。
3. **西游档零改动**：只改了这一个测试文件，运行时代码、数据零改动。

## 另一条红：云端那次 61/62（没复现）

- 云端选测 46755093909 里该场景是 61/62，失败项是 `p3_2_hold_released`，**不是** `set_mirror`（云端没有本机 options.json，默认关）。是另一个问题：该检查靠「`_hold_swap` 函数里的 `logic` 出作用域即被释放」判定，依赖引用计数释放时机。
- 本单云端选测（下方）同一场景通过，本机也 3/3，没复现，所以**没改**。若再红，疑似战斗对象被别处引用而没释放，需另开单查。

## 变更记录草稿

## 2026-12-02 【cc·未经审查】T661 修 xiyou_tianqi_swap_view 专项红灯（dev.待定）

- 专项不隔离配置，读到本机「进战斗默认自动」就卡在等输入；改用独立配置路径，本机 62/62。不涉及游戏运行时代码。

## 交接板

- 下一步：总装合并 `luiluu/t661`。另提示：同类的「测试读本机设置」坑可能还藏在别的专项里（凡 `XBattleScene.setup` 后等输入的都要看）；云端 `p3_2_hold_released` 偶发见上。
- 用户试玩说明：无玩家可见变化。
- 需要用户决定：无。

## 进度账

- main 红灯 xiyou_tianqi_swap_view：本机修复，云端选测通过。

## 可优化（流程／工具／效率）

- 开专项前统一隔离 `XConfig`（`TestEnv.isolate` 若已含这一步可在此类专项里统一调用）；本单未动工具。

## 动了的共用函数和开关

无。

## 验证

- 本机 `07_开发环境/godot --headless --audio-driver Dummy` 跑 `res://tests/xiyou_tianqi_swap_view.tscn`：修前 55～58/62（每次不同），修后 3 次均 `{"passed":62,"total":62}`。
- 云端选测（`云端选测.py run`，基准 `4e371fb95d`，4 个场景 1 片）：提交 316e615272 通过，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46765078026。
- 截图：无。

## 本分支提交

- 316e61527 T661 修 xiyou_tianqi_swap_view：专项隔离 XConfig，不读本机「进战斗默认自动」
