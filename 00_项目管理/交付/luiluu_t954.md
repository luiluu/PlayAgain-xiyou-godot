# 交付：luiluu/t954

- 车道／工作者：T954 背包里的技能书看不到这招有什么用／小A（gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·T954·未经审查】启封：背包技能书右牌完整展示技能说明，点「使用」后展开选角色（dev.待定）

- **玩家可见**：无（正式发行版不含启封，西游档零变动；启封档背包里选中技能书、被动书、功法书时，右牌不再被底部 5 人选角色栏截断，直接按技能面板口径展示完整效果，超长或带补充说明走 Y 详情折叠展开；点「使用」后才展开选角色栏并标明各人「已学会」「不能学」及原因，学完自动回到列表）。
- **核心改动**：
  - `modes/xiyou/ui/skin/skin_item_page.gd`：新增回退开关 `BOOK_DEFER_TARGETS`（默认 `true`）。学习类物品（`code 43`）在 `list` 态隐藏常驻 `targets` 栏、保留牌底「使用」按钮，只在 `actor` 态展开选角色栏；启封 `card_data` 对所学技能复用 `XHelpCard.skin_card_data` 的 `kv_rows`、类别标签、`state_hints` 与 `detail_sections`，并开 `fold = true` 复用装备卡同款「Y 详情」展开与滚动；展开态拦截列表方向键防误移。
  - `modes/xiyou/ui/skin/tianqi_skin_show.gd`：`dress_target` 在保留号卷原有「已学会 / 已学 X / Y」的前提下，为秘籍格书补齐「已学会」「已学会 · 已封印」「不能学 · 秘籍格已满」「不能学 · 已有同系」「不能学 · 已停用」「不能学 · 仅XX」「秘籍格 X/Y」，天启篇专用词条留在 `XTianqi*` 模块不进发行包。
  - `modes/xiyou/ui/skin/skin_target_list.gd`：行数据带 `no_bar = true`（仅学习类物品选角色用）时隐藏无关血条与血量数字，给角色全名与右侧状态词留足宽度、防重叠截断；药水等非学习类物品保持原状。
  - `modes/xiyou/ui/item_scene.gd`：新皮肤下学习类物品使用成功后自动退回 `list` 态并夹紧 `_index`（西游档及非学习类物品零变动）。
- **验证**：专项 `xiyou_t954_skill_book_bag` 62/62；直接相关 9 场全过；`语法检查.py` 0 问题；`发行空壳.py check` 161 脚本 1759 函数全过；`工具回归.py` 26/26 全过；没跑云端（选测 76 场，超过 60 场留给合批）。
- 不出补丁。

## 交接板

- 下一步：T954 已交，待 cc 核查；本分支基于 T949（`b4ba28aa6`）切出，合批时在 T949 之后并入即可。
- 用户试玩说明：启封档打开背包选中任意技能书、被动书或功法书，右侧直接看清完整效果，按 Y（或触屏点「详情 ▾」）可展开长说明，点「使用」后展开选角色栏（标明已学会／不能学原因），学会后自动回列表。
- 需要用户决定：无。

## 进度账

- 无（启封新皮肤界面优化，不动重制进度账）。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSkinItemPage.BOOK_DEFER_TARGETS` | 新增回退开关（`skin_item_page.gd`、`item_scene.gd`） | `false` 完整回退至旧布局（选中即常驻选角色栏、不走 `fold` 与 `no_bar`、学完不自动退回列表），专项有回退断言 |
| `XSkinItemPage.card_data` | 11 处（`git grep -nE 'XSkinItemPage\.card_data\s*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 仅对 `code 43` 学习类物品且启封态改用技能面板 `kv_rows` 并设 `fold = true`；装备、药水、材料完全不变；商店／仓库／打造／商人／进阶页调用处均兼容（`skin_crafting_page`／`skin_equip_page`／`skin_merchant_page` 本就会对装备擦除 `fold`，`xiyou_tianqi_gongfa_shop` 与 `xiyou_t949_abyss_six` 与 `xiyou_ui_skin_3a` 均实跑全过） |
| `XSkinItemPage.target_rows` | 1 处（本文件 `_sync_card`：`git grep -nE '[^[:alnum:]_]target_rows[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`，去掉定义） | 仅学习类物品加 `no_bar` 与状态字；非学习类物品（药水、复活药等）逐行原样 |
| `XTianqiSkinShow.dress_target` | 2 处（`skin_item_page.gd` 两处：`git grep -nE '[^[:alnum:]_]dress_target[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`，去掉定义） | 号卷分支一行未改（`xiyou_ui_skin_3a` 90/90 全过）；仅对非号卷且占秘籍格的书新增状态字；签名不变 |
| `XSkinTargetList._draw` | 内部绘制（新增可选字段 `row.no_bar`） | `no_bar` 缺省为 `false` 时走原绘制路径一字不改（`xiyou_ui_detail_d1c` 116/116、`xiyou_ui_skin_1b` 85/85 全过） |
| `XItemScene._after_use` | 2 处（本文件 `_use`、`_use_direct`：`git grep -nE '[^[:alnum:]_]_after_use[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`，去掉定义） | 仅在 `skin != null`（启封新皮肤）且 `BOOK_DEFER_TARGETS` 且 `_learns(_item)` 时退回 `list` 态；西游档（`skin == null`）和非学习类物品（药水留 `actor` 态）零变化 |

## 玩家可见文字自审（小A 已按技能面板口径定稿）

| 位置 | 文字 | 来源依据 |
| --- | --- | --- |
| 选角色状态（已学会） | `已学会` / `已学会 · 已封印` | 沿用 `tianqi_skin_show.gd`「已学会」与技能页「已封印」 |
| 选角色状态（不可学） | `不能学 · 秘籍格已满` / `不能学 · 已有同系` / `不能学 · 已停用` / `不能学 · 仅XX` / `不能学 · 倒下` / `不能学` | 沿用 `tianqi_secrets.gd` 与 `skin_battle.gd` 既有词条，无具体原因只标「不能学」并置灰 |
| 选角色状态（可学占格秘籍） | `秘籍格 X/Y` | 沿用 `XTianqiSecrets.ui_slot_text` 口径 |
| 展开详情条 | `Y 详情 ▾` / `详情 ▾`（触屏） | 复用 `XSkinCard._strip_text`，未新造文字 |

## 验证

- 专项 `xiyou_t954_skill_book_bag`：62/62，0 SCRIPT ERROR（覆盖 12 本书在 1280×720 与 2340×1080 无裁切、Y 详情展开滚动、选角色全部状态标注、键盘／手柄／触屏三种操作与逐级取消、只扣一本只学一次、最后一本扣至 0 退回列表、5 种非学习类物品前后一致、西游档零改动与回退开关）。
- 直接相关 9 场全过（单槽逐场实跑，0 SCRIPT ERROR）：
  - `xiyou_ui_skin_1b`：85/85
  - `xiyou_ui_skin_3a`：90/90
  - `xiyou_ui_detail_d1c`：116/116
  - `xiyou_ui_t366`：35/35
  - `xiyou_tianqi_gongfa_shop`：42/42
  - `xiyou_t949_abyss_six`：116/116
  - `xiyou_item_use`：13/13
  - `xiyou_power_books_menu`：1083/1083
  - `xiyou_ui_skin_close`：71/71
- 静态检查与工具回归：
  - `语法检查.py`：1768 个 `.gd`，0 问题
  - `发行空壳.py check`：161 个脚本，1759 个函数都有（退出码 0）
  - `工具回归.py`：26/26 项全部通过
- 没跑云端：相对 T949 基线 `b4ba28aa6` 选测 76 场，超过 60 场，按公共规矩 v1.13 留给合批。
- 没测：安卓真机实测（手机版面与触屏逻辑用 2340×1080 窗口与 `touch_override = 1` 实测并截图核验）。

## 截图

均位于 `00_项目管理/交付截图/luiluu_t954/`（由 `tests/virtual_player/t954_shots.tscn` 实拍，均已逐张高清放大核验）：
- 电脑 1280×720：`电脑_主动书.jpg`、`电脑_被动书.jpg`、`电脑_功法书.jpg`、`电脑_选角色.jpg`
- 手机 2340×1080：`手机_主动书.jpg`、`手机_被动书.jpg`、`手机_功法书.jpg`、`手机_选角色.jpg`

## 本分支提交

- 01b5dd35b T954 启封背包技能书右牌完整显示与点使用展开选角色（含专项与 8 张截图）
