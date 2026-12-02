# 交付：luiluu/t668

- 车道／工作者：小A · T668 main 红灯：xiyou_tianqi_shell_hide shell_count 上限更新（271→273）
- 状态：可合并
- 公共规矩 v1.8＋附则 A
- 基线：`main` `4044af43c`（`github/main`，dev.1009）

## 变更记录草稿

## 2026-12-02 【小A·T668·未经审查】更新 xiyou_tianqi_shell_hide 空壳上限 271→273 并注明 T543／T663 来源（dev.待定）

- 玩家可见：无（仅测试基线与注释更新，不动生产代码、天启篇数据表与西游档）。
- 问题复现与根因核查：
  - 在最新 `github/main`（`4044af43c`，dev.1009）本机单跑 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_shell_hide.tscn`（`--headless --audio-driver Dummy`），实测复现为 `FAIL shell_count 273`（14/15 通过，而非 T662 R1 旧基线 run 46839913529 的 272）。
  - 对比 T524 更新测试上限的提交（`d45a320ab`，271 个）至今的空壳集合（匹配 `XTianqiSkills.is_shell` 正则 `^效果：(已并入.*|原.*已移除)$`），共新增 2 个空壳，无删减、无其他混入项：
    1. `10182` 斩意（T543 `db8b10d30`，dev.1005）：`desc` 为「效果：原固定物攻加成已移除」（对应 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/yomi_jingliu.gd:196` 天启篇 `param_plus` 去掉固定 `+888` 物攻，无实效被动收口，属本意隐藏；T543 文字审已由 cc Sonnet 完成）。
    2. `10183` 赤雨暴烈（T663 `0b2f519d0`，dev.1006）：`desc` 为「效果：原暴击伤害加成已移除」（对应 `yomi_jingliu.gd:256-257` 被 `MODULE_CAP_ALL` 收口且未接线，T663 经协调定 B 不动数值、卡面收口，属本意隐藏；T663 核查＋文字审已由 cc Opus 完成）。
  - 按派单约定发现第 2 个空壳后停下向协调 `ask`，协调批复选 A：确认两项均为本意隐藏，将上限改为 `273` 并在测试中双注 T543 与 T663 来源。
- 改动：
  - 仅修改 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_shell_hide.gd:65-67`：`shell_count` 上限由 `271` 更新为 `273`，并在注释中逐项写明 T543（`db8b10d30` 10182 斩意）与 T663（`0b2f519d0` 10183 赤雨暴烈）来源。
- 验证：
  - 本机单跑专项（`--headless --audio-driver Dummy`）：`03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_shell_hide.tscn` `15/15` 通过（退出码 0）。
  - 天启篇数据校验：`python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py` 全部通过（退出码 0）。
  - 发行空壳：`python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check` 退出码 0（99 个脚本，998 个函数都有）。
  - 语法检查：`python3 03_再刷重制_Godot/07_开发环境/语法检查.py` 退出码 0（1323 个 `.gd`，0 个问题）。
  - 云端选测：提交 `7fcbbd84a5`（`ci/luiluu/t668`，基准 `4044af43c8f9c8f2b0c56a14d91d928f5213a41b`），1 个场景（`xiyou_tianqi_shell_hide.tscn`）、1 片全部通过，最长一片 0.2 分钟，运行页 https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46844107741 。
  - 截图：本单仅更新测试基线数字与注释，无新增截图。
- 提交：`7fcbbd84a`

## 交接板

- 下一步：可由总装合并 `luiluu/t668`，修复 main 红灯。
- 用户试玩说明：无（仅内部测试基线同步）。
- 需要用户决定：无。

## 进度账

- T668 main 红灯（`xiyou_tianqi_shell_hide` 空壳计数基线）：0% → 100%，在 `github/main`（dev.1009）复现 `shell_count 273 > 271`，核实系 T543（`10182` 斩意）与 T663（`10183` 赤雨暴烈）两个无实效被动收口新增，经协调批复后更新上限为 `273` 并双注来源，本机、数据校验、发行空壳、交付自检与云端选测（run `46844107741`）全部通过。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

无

## 本分支提交

- `7fcbbd84a` T668：更新 xiyou_tianqi_shell_hide 空壳上限 271→273 并注明 T543/T663 来源
