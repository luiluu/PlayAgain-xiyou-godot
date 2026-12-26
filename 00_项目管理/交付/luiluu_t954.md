# 交付：luiluu/t954

- 车道／工作者：T954 背包里的技能书看不到这招有什么用／小A（gemini-4-neon＋high）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·T954·未经审查】启封：背包技能书右牌完整展示技能说明，点「使用」后展开选角色（dev.待定）

- **玩家可见**：无（正式发行版不含启封，西游档零变动；启封档背包里选中技能书、被动书、功法书时，右牌不再被底部 5 人选角色栏截断，直接按技能面板口径展示完整效果，超长或带补充说明走 Y 详情折叠展开；点「使用」后才展开选角色栏并标明各人「已学会」「不能学」及原因，学完自动回到列表）。
- **核心改动**：
  - `modes/xiyou/ui/skin/skin_item_page.gd`：新增回退开关 `BOOK_DEFER_TARGETS`（默认 `true`）。学习类物品（`code 43`）在 `list` 态隐藏常驻 `targets` 栏、保留牌底「使用」按钮，只在 `actor` 态展开选角色栏且让出「使用」按钮原位并附 0.35s 同位点击护栏（防连点误学）；启封 `card_data` 对所学技能复用 `XHelpCard.skin_card_data` 的 `kv_rows`、类别标签、`state_hints`、`detail_sections` 并补齐比例消耗行（如「最大魔法 5%」），开 `fold = true` 复用装备卡同款「Y 详情」展开与滚动；仅书牌展开态拦截列表方向键，装备牌展开照旧。
  - `modes/xiyou/ui/skin/tianqi_skin_show.gd`：`dress_target` 在保留号卷原有「已学会 / 已学 X / Y」的前提下，在 `BOOK_DEFER_TARGETS` 开启时为全部秘籍格书（含 `code 43` 与心法／转换书／小药丸等非 43 项）统一严格按 `row.dim`（即 `scene._effective_for` 实际可用性）填状态字（绝不反向改 `dim`），覆盖「已学会」「已学会 · 已封印」「不能学 · 秘籍格已满」「不能学 · 已有同系」「不能学 · 已停用」「不能学 · 仅XX」「不能学 · 倒下」「秘籍格 X/Y」，天启篇专用词条留在 `XTianqi*` 模块不进发行包。
  - `modes/xiyou/ui/skin/skin_target_list.gd`：行数据带 `no_bar = true` 时隐藏无关血条与血量数字，给角色全名与右侧状态词留足宽度、防重叠截断；新增 `arm_click_guard` 0.35s 同位防连点护栏；药水等非学习类物品保持原状。
  - `modes/xiyou/ui/item_scene.gd`：新皮肤下学习类物品使用成功后自动退回 `list` 态并夹紧 `_index`；启封下血脉书（27 本 `code 43 + CE1510`，CE1510 仅清固定 90 号角色对已学会目标无用）与达上限抽奖被动（`stype 5`）在 `_effective` 直接判不可用，不白扣书不弹回地图；西游档零变动。
- **验证**：专项 `xiyou_t954_skill_book_bag` 84/84；直接相关回归全过（返修后复跑 `xiyou_item_use` 13/13、`xiyou_ui_skin_1b` 85/85、`xiyou_ui_skin_3a` 90/90、`xiyou_book_capacity` 928/928）；`语法检查.py` 0 问题；`发行空壳.py check` 161 脚本 1759 函数全过；没跑云端（选测 76 场，超过 60 场留给合批）。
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
| `XItemScene._effective`／`_use`／`_after_use` | `_effective` 4 处（`_effective_for`／`_use`／`_open_bulk` 传递）、`_after_use` 2 处（`_use`／`_use_direct`） | `_effective` 仅在启封态对血脉书 CE1510（仅清 90 号角色对已学目标无用）与达上限抽奖被动 `stype 5` 返回 `false`；`_after_use` 仅在启封新皮肤学习类物品退回 `list`；西游档（`xiyou_item_use` 13/13、`xiyou_book_capacity` 928/928）零变化 |

## 返修（对照 T954_复核.md）

| 条 | 改法 | 断言与反证 |
| --- | --- | --- |
| P2-1 | `dress_target` 秘籍格分支加守 `XSkinItemPage.BOOK_DEFER_TARGETS` 且绝不改写 `row.dim`，统一以 `scene._effective_for` 为准；`dim == true` 且倒下标「不能学 · 倒下」 | 5 件 code 43 + 5 件非 43（心法／转换书／小药丸／暴爽秘籍）× 5 状态逐条核 `dim`/文案并真调 `_use()`；反证：`BOOK_DEFER_TARGETS=false` 非 43 心法退回旧样；补「倒下心法」电脑／手机图 |
| P3-1 | 学习类 `actor` 态让出牌底「使用」按钮原位 + `targets.arm_click_guard(0.35, rect)` 挡同位连点 | 按钮原位连点 5 次不误学且不与人名行重叠，0.35s 护栏单测命中拦截 |
| P3-2 | 核查 27 本血脉书的 CE1510 仅对固定 90 号角色忘血脉、对已学会目标无用；启封下 `_effective` 跳过 CE1510，已学会角色真点不动不扣书 | 815／1255 启封已学会真挡不扣书、未学会正常学；西游档反证保持原样 |
| P3-3 | 启封下抽奖被动达上限 `_effective` 判不可用、`_dress_learn_target` 标「不能学 · 已达上限」且不扣书不回地图；先清 `row.right` 避免 1998 残留「+415」 | 1460 达上限／未达上限双测 + 1998 残血满格写原因 |
| P3-4 | `card_data` 无消耗行时补 `_skill_cost_text(sk)`（如 `<MP Cost: 5%>` →「最大魔法 5%」） | 15／16 补「最大魔法 5%」，2461／17 不重复 |
| P3-5 | `input` 仅在 `_learns(scene._current())` 时吞展开态按键，装备牌展开恢复左右与翻页 | 装备牌展开按右／翻页照旧生效 |

## 玩家可见文字自审（小A 已按技能面板口径定稿）

| 位置 | 文字 | 来源依据 |
| --- | --- | --- |
| 选角色状态（已学会） | `已学会` / `已学会 · 已封印` | 沿用 `tianqi_skin_show.gd`「已学会」与技能页「已封印」 |
| 选角色状态（不可学） | `不能学 · 秘籍格已满` / `不能学 · 已有同系` / `不能学 · 已停用` / `不能学 · 仅XX` / `不能学 · 已达上限` / `不能学 · 倒下` / `不能学` | 沿用 `tianqi_secrets.gd`、`alienation.gd` 与 `skin_battle.gd` 既有词条，无具体原因只标「不能学」并置灰 |
| 选角色状态（可学占格秘籍） | `秘籍格 X/Y` | 沿用 `XTianqiSecrets.ui_slot_text` 口径 |
| 展开详情条 | `Y 详情 ▾` / `详情 ▾`（触屏） | 复用 `XSkinCard._strip_text`，未新造文字 |

## 验证

- 专项 `xiyou_t954_skill_book_bag`：84/84，0 SCRIPT ERROR（初交 62 条＋返修 22 条：5 件 code 43 与 5 件非 code 43 秘籍 × 5 状态实测与真用、回退反证、P3-1 连点五次防误学与 0.35s 护栏、P3-2 血脉书启封拦／西游原样、P3-3 抽奖被动达上限与 1998、P3-4 消耗行、P3-5 装备牌展开翻页）。
- 返修后复跑指定相关 4 场全过（0 SCRIPT ERROR）：
  - `xiyou_item_use`：13/13
  - `xiyou_ui_skin_1b`：85/85
  - `xiyou_ui_skin_3a`：90/90
  - `xiyou_book_capacity`：928/928
  - （初交另跑过 `xiyou_ui_detail_d1c` 116/116、`xiyou_ui_t366` 35/35、`xiyou_tianqi_gongfa_shop` 42/42、`xiyou_t949_abyss_six` 116/116、`xiyou_power_books_menu` 1083/1083、`xiyou_ui_skin_close` 71/71、`工具回归.py` 26/26，返修后未重跑）
- 静态检查（返修后复跑）：
  - `语法检查.py`：1768 个 `.gd`，0 问题
  - `发行空壳.py check`：161 个脚本，1759 个函数都有（退出码 0）
- 没跑云端：相对 T949 基线 `b4ba28aa6` 选测 76 场，超过 60 场，按公共规矩 v1.13 留给合批。
- 没测：安卓真机实测（手机版面与触屏逻辑用 2340×1080 窗口与 `touch_override = 1` 实测并截图核验）。

## 截图

均位于 `00_项目管理/交付截图/luiluu_t954/`（由 `tests/virtual_player/t954_shots.tscn` 实拍，均已逐张高清放大核验）：
- 电脑 1280×720：`电脑_主动书.jpg`、`电脑_被动书.jpg`、`电脑_功法书.jpg`、`电脑_选角色.jpg`、`电脑_倒下心法.jpg`
- 手机 2340×1080：`手机_主动书.jpg`、`手机_被动书.jpg`、`手机_功法书.jpg`、`手机_选角色.jpg`、`手机_倒下心法.jpg`

## 本分支提交

- 01b5dd35b T954 启封背包技能书右牌完整显示与点使用展开选角色（含专项与 8 张截图）
- b876ff63b T954 交付单
- 18cdf9a00 T954 补齐新增测试与截图脚本 .gd.uid
- 2d2260303 T954 返修：统一可用性置灰与文字（P2-1）并修齐五条 P3（含 84/84 专项与「倒下心法」截图）
