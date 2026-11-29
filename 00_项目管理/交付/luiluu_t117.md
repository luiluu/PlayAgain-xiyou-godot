# 交付：luiluu/t117

- 车道／工作者：事项 117 本机开证道（cc，tuna 工作树；Opus 5.5＋medium）
- 状态：可合并

## 变更记录草稿

## 2026-11-29 【cc·事项117·未经审查】证道难度可在本机单独打开（dev.待定）

- Kyo 11-29「证道：要，只在本机开」；「弱者新局：不开」。
- `XTianqi.locked` 改看新的 `XTianqi.zhengdao_open()`＝`ZHENGDAO_OPEN` 或 `local_zhengdao()`：开发构建里 `user://modes/xiyou/zhengdao_unlock` 文件在就当证道已开放（照测试模式解锁文件的做法：在工程外，不进 Git、不进导出包）。
- 发行构建（`ReleaseEntry.is_release`）一律不读；读真实路径前过 `_local_allowed(存档目录, 截图模式, 专项场景)`：测试改了存档目录（`XSave.dir_override`）、截图模式、主场景是 `res://tests/` 下的专项（`_test_scene`，看命令行）都不读，Kyo 本机的文件不会带偏别的专项（本机所有工作树共用同一个 user 目录）。另外 `并行测试.py` 本来就给每个测试换临时 HOME，双保险。
- 五条悟「最强之名」认哪档难度仍看公共的 `ZHENGDAO_OPEN`（证道开放前炼狱也算），不因本机文件改变。
- 关掉：删掉 `zhengdao_unlock` 文件。公共开关 `ZHENGDAO_OPEN` 不变（仍 false）。
- 专项：`xiyou_tianqi_opening` 加 10 条（设了存档目录时不读真实文件、守卫四个分支、临时清空存档目录守卫翻转且专项场景仍不读、测试文件写得进、没文件锁、有文件开、五条悟规则不变、模拟发行不读、删文件回锁），60→70。测试文件放在本专项存档目录下、创建前先删。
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
| `XTianqi.locked` | 非测试 3 处＋测试 1 处（`git grep -n 'XTianqi.locked' -- '*.gd'`） | 调用方 4 处逐处结论：entry.gd 旧选难度窗口、tianqi_start_page.gd 两处（新皮肤选难度、按确定）、xiyou_tianqi_opening 测试；都只是「证道锁不锁」，本机文件不在时行为与原来完全一样 |
| `XTianqi.ZHENGDAO_OPEN` | 2 处非测试（`git grep -n 'ZHENGDAO_OPEN' -- '*.gd'`） | 调用方 2 处逐处结论：tianqi.gd locked 改走 zhengdao_open（含它）；gojo.gd unlock_difficulties 故意不改，仍看公共开关 |

## 验证

- 审查（Fable 5.2）P2-2 的回答：没设 `dir_override` 的专项很多（`grep -rln 'XTianqi.locked\|TianqiDifficulty_\|build_difficulty\|_tq_difficulty\|zhengdao' tests/*.gd` 列出 40 个，其中 32 个没设，如 xiyou_tianqi_zhengdao_knights、xiyou_tianqi_e2e、xiyou_tianqi_balance），所以没走「逐个确认」，改成按专项场景统一判定（项目里原来没有现成的「正在跑测试」判定）。
- 本机实测（真实 HOME、Kyo 的 zhengdao_unlock 在）：工程根下的临时场景 test_scene=false、locked=false；`res://tests/` 下的临时场景 test_scene=true、local=false、locked=true。临时场景跑完已删。

- `语法检查.py` 0 问题；`并行测试.py` 第一轮 xiyou_tianqi_opening、xiyou_gojo、xiyou_tianqi_hall、xiyou_tianqi_summit、xiyou_ui_skin_3b、xiyou_tianqi_battle_rules 全过；返修后 xiyou_tianqi_opening（70/70）、xiyou_gojo、xiyou_tianqi_title_flow、xiyou_tianqi_zhengdao_party、xiyou_tianqi_zhengdao_knights、xiyou_newgame_back、xiyou_tianqi_hall、xiyou_ui_skin_3b 全过；`工具回归.py` 全过；`发行空壳.py check` 通过。
- `选测.py main --list` 列了 211 个（tianqi.gd 被广泛依赖）；没全跑：改动只加了一个函数、locked 在没有本机文件时结果不变，跑了直接用到 locked／ZHENGDAO_OPEN 的场景和战斗规则场景。
- 没跑云端：改动小、只本机生效，本地已跑相关专项。

## 本分支提交

- 见 `git log main..luiluu/t117`
