# 交付：luiluu/t117

- 车道／工作者：事项 117 本机开证道（cc，tuna 工作树；Opus 5.5＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-11-29 【cc·事项117·未经审查】证道难度可在本机单独打开（dev.待定）

- Kyo 11-29「证道：要，只在本机开」；「弱者新局：不开」。
- `XTianqi.locked` 改看新的 `XTianqi.zhengdao_open()`＝`ZHENGDAO_OPEN` 或 `local_zhengdao()`：开发构建里 `user://modes/xiyou/zhengdao_unlock` 文件在就当证道已开放（照测试模式解锁文件的做法：在工程外，不进 Git、不进导出包）。
- 发行构建（`ReleaseEntry.is_release`）一律不读；测试改了存档目录（`XSave.dir_override`）或截图模式也不读真实路径，Kyo 本机的文件不会带偏别的专项（本机所有工作树共用同一个 user 目录）。
- 五条悟「最强之名」认哪档难度仍看公共的 `ZHENGDAO_OPEN`（证道开放前炼狱也算），不因本机文件改变。
- 关掉：删掉 `zhengdao_unlock` 文件。公共开关 `ZHENGDAO_OPEN` 不变（仍 false）。
- 专项：`xiyou_tianqi_opening` 加 7 条（改了存档目录不读真实文件、没文件锁、有文件开、五条悟规则不变、模拟发行不读、删文件回锁）。
- 玩家可见：无（玩家包和别人机器上证道照旧锁定）。

## 交接板

- 下一步：无
- 用户试玩说明：Kyo 本机已放好 `~/Library/Application Support/KYO/再刷重制_开发/modes/xiyou/zhengdao_unlock`，main 合进这条后选难度页证道可选。注意证道「全灭即删档」没找到实现（目前全灭照原版回标题）。
- 需要用户决定：无

## 进度账

- 无

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqi.locked` | 4 处（`git grep -n 'XTianqi.locked' -- '*.gd'`，不含测试 1 处） | 调用方 4 处逐处结论：entry.gd 旧选难度窗口、tianqi_start_page.gd 两处（新皮肤选难度、按确定）、xiyou_tianqi_opening 测试；都只是「证道锁不锁」，本机文件不在时行为与原来完全一样 |
| `XTianqi.ZHENGDAO_OPEN` | 2 处非测试（`git grep -n 'ZHENGDAO_OPEN' -- '*.gd'`） | 调用方 2 处逐处结论：tianqi.gd locked 改走 zhengdao_open（含它）；gojo.gd unlock_difficulties 故意不改，仍看公共开关 |

## 验证

- `语法检查.py` 0 问题；`并行测试.py` xiyou_tianqi_opening（67/67）、xiyou_gojo、xiyou_tianqi_hall、xiyou_tianqi_summit、xiyou_ui_skin_3b、xiyou_tianqi_battle_rules 全过；`工具回归.py` 全过；`发行空壳.py check` 通过。
- `选测.py main --list` 列了 211 个（tianqi.gd 被广泛依赖）；没全跑：改动只加了一个函数、locked 在没有本机文件时结果不变，跑了直接用到 locked／ZHENGDAO_OPEN 的场景和战斗规则场景。
- 没跑云端：改动小、只本机生效，本地已跑相关专项。

## 本分支提交

- 见 `git log main..luiluu/t117`
