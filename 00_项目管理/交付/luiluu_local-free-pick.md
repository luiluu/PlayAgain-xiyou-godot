# 交付：luiluu/local-free-pick

- 车道／工作者：天启启封本机开发自选角色（小A，Neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【小A·天启启封本机自选·未经审查】天启启封开局阵容支持本机开发自选，未来发行版硬隔离禁用（dev.待定）

- 依据：Kyo 2026-12-01 需求（「我电脑上的天启启封选人是随机的，能不能让我自己选人，只在我本地的项目能这么做，未来发行不能自己选人」）及拍板口径（方案 A 本机开关文件＋非发行硬隔离；选 (a) 严格遵守当前难度池、超强者上限 `super_cap` 与助力位规则，不放宽 `XItemMarks.enforce_party`）。
- 本机闸门与未来发行版四重硬隔离：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi.gd`：新增 `_free_pick_build_allowed()`、`local_free_pick()` 与 `free_pick_pool(key)`。沿用事项 117 证道开关模式，需同时满足非发行构建（`not ReleaseEntry.is_release()`，即 `OS.is_debug_build() == true`）、不含三大发行预设自定义特性（`not OS.has_feature("tianqi_release")`）、非专项／非截图（`_local_allowed`）且本机存在 `user://modes/xiyou/free_pick_unlock`。三大发行预设（`macOS 发行`、`Windows 发行`、`安卓 发行`）均由 `发行出包.py` 以 `--export-release` 导出且在 `export_presets.cfg` 带 `custom_features="tianqi_release"`，即便未来天启篇正式开放（`RELEASE_OPEN = true` 且不再换空壳），玩家反编译、手建解锁文件或改存档均恒为 `false`。
  - `03_再刷重制_Godot/01_Godot工程/export_presets.cfg`：全部 6 个导出预设的 `exclude_filter` 补加 `*free_pick_unlock*`。
  - 当前发行空壳：`XTianqiFreePick` 类名以 `XTianqi` 开头，自动纳入 `发行空壳.py` 空壳替换（发行包内 `XTianqi.local_free_pick()` 恒返回 `false`、`XTianqiFreePick.open()` 恒返回 `null`）。
- 本机自选界面与 P2 焦点围栏：
  - 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/tianqi_free_pick.gd`（`XTianqiFreePick`）并在 `modes/xiyou/ui/tianqi_start_page.gd` 与 `modes/xiyou/entry.gd` 接入：仅当 `XTianqi.local_free_pick()` 为真时，在开局阵容页提供「自选角色」按钮与 5 张角色卡点击换人弹窗（兼容新皮肤与旧窗口），支持按角色名／称号／编号搜索、按档位筛选、5 槽位互换与一键随机填满；打开弹窗时立即＋延后一帧将焦点切入 `_slot_btns[_active_slot]`，闭合方向键与 Tab 焦点环（`_wire_focus`）并挂接 `viewport.gui_focus_changed` 焦点围栏防止键盘／手柄逸出到背后按钮，关闭或应用前先卸载围栏以恢复背后按钮焦点。
  - 规则与边界：`XTianqiFreePick` 仅展示当前难度候选池（`XTianqi.free_pick_pool(key)`）并严格按 `XTianqi.lineup_ok(key, picked)` 校验；`entry._tq_start`、`XItemMarks.enforce_party`、存档结构及西游档均零改动。
- 核查与验证：
  - 换家核查（cc / Claude Opus）：通过（0 个 P1，1 条 P2 弹窗打开抢占焦点与焦点围栏已于提交 `db17953b3` 补修）。
  - 本机验证：`发行空壳.py check`（93 脚本 910 函数）、`测试发行空壳.py`（29/29）、`测试发行预设排除检查.py`（22/22）、`天启篇存档登记.py`、`随机守卫.py`、`语法检查.py`（1303 `.gd` 0 问题）、`工具回归.py`（24/24）全部通过；Godot 无头专项 `xiyou_tianqi_opening`（94/94，新增 24 条断言覆盖闸门开关、新旧界面自选、严格难度池与超强者／助力位规则、真开局进大厅、弹窗焦点围栏与取消回焦、模拟未来发行与 `tianqi_release` 硬拦截及西游档零影响）与 `xiyou_entry_release`（18/18）、`xiyou_tianqi_title_flow`（45/45）、`xiyou_tianqi_zhengdao_party`（94/94）、`xiyou_tianqi_zhengdao_wipe`（87/87）、`xiyou_newgame_back`（68/68）、`xiyou_input_handled`（10/10）、`xiyou_ui_skin_3b`（42/42）全部通过。
  - 云端选测：通过（提交 `db17953b32` → `ci/luiluu/local-free-pick`，基准 `fcdd48ecf311b991e89d0a203ba7572f268c385e`，224 个场景、16 片全过，最长一片 10.8 分钟，https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46701309753 ）。
- 玩家可见：无（未来发行版硬隔离禁用，玩家包照旧随机抽人）。

## 优化登记草稿

无

## 交接板

- 下一步：无。
- 用户试玩说明：合并进 `main` 后，在 Kyo 本机终端执行 `mkdir -p ~/Library/Application\ Support/KYO/再刷重制_开发/modes/xiyou && touch ~/Library/Application\ Support/KYO/再刷重制_开发/modes/xiyou/free_pick_unlock` 即可在天启启封「阵容」页看到「自选角色」按钮并可点击 5 张角色卡换人；执行 `rm -f ~/Library/Application\ Support/KYO/再刷重制_开发/modes/xiyou/free_pick_unlock` 随时还原关闭。
- 需要用户决定：无。

## 进度账

- 无（本机开发辅助工具，不改变玩家可玩内容完成度）。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqi.lineup_ok` | 39 处（`git grep -nE '(^\|[^[:alnum:]_])lineup_ok[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'` 排除 `static func` 定义行 `tianqi.gd:365`） | 调用方 39 处逐处结论：`lineup_ok` 自身签名与函数体逻辑一字未改（仅因紧随其后新增 `free_pick_pool` 的 `##` 注释被交付门禁 `func_bodies` 计入尾段）。非测试 3 处（`entry.gd:791` 开局确认校验、`tianqi_free_pick.gd:515/554` 新增本机自选弹窗状态与应用校验）、虚拟玩家 2 处（`tests/virtual_player/virtual_player.gd:778/785`）、专项测试 34 处（`xiyou_tianqi_e2e.gd` 4 处、`xiyou_tianqi_opening.gd` 18 处、`xiyou_tianqi_title_flow.gd` 1 处、`xiyou_tianqi_zhengdao_party.gd` 11 处）语义与行为均完全不变，未被改坏。 |
| `XTianqi.local_zhengdao` | 3 处（`git grep -nE '(^\|[^[:alnum:]_])local_zhengdao[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'` 排除 `static func` 定义行 `tianqi.gd:192`） | 调用方 3 处逐处结论：`local_zhengdao` 自身签名、开关文件路径与函数体逻辑一字未改（仅因紧随其后新增 `_free_pick_build_allowed` 的 `##` 注释被交付门禁 `func_bodies` 计入尾段）。非测试 1 处（`tianqi.gd:189` `zhengdao_open()`）及专项测试 2 处（`tests/xiyou_tianqi_opening.gd:126/132` 事项 117 证道开关隔离断言）行为完全不变，未被改坏。 |

## 本分支提交

- `000c7f86a` 天启启封本机开发自选角色（方案 A＋选 a，未来发行版硬隔离禁用）
- `db17953b3` 天启启封本机开发自选角色 P2 返修：弹窗打开抢占焦点与焦点围栏
