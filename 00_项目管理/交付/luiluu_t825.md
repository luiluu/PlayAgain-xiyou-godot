# 交付：luiluu/t825

- 车道／工作者：T825 天启角色品质方案 A 实现（小A，gemini-4-neon-high）
- 状态：可合并

优化登记草稿：无

## 变更记录草稿

## 2026-12-16 【小A·未经审查】T825 天启角色品质方案 A 实现（dev.待定）

- 依 Kyo D454／D455 与私密仓设计稿 `重制设定/天启角色品质_方案_v0.1.md` 方案 A 完成天启篇角色品质重构，西游档零改动、老存档零迁移：
  - **单一查询层与天启守卫**：新增 `modes/xiyou/core/tianqi_actor_quality.gd`（`XTianqiActorQuality`，含总开关 `ENABLED := true`，全部供西游侧调用的函数首行守卫 `XTianqiActorQuality.on(...)` 并已通过 `发行空壳.py check` 零特例验证），并在 `modes/xiyou/core/quality.gd` 新增 `XQuality.ACTOR_GRADES`、`actor_raw`、`actor_legacy_grade_of`、`actor_legacy_grade`、`actor_grade`、`actor_grade_name`、`actor_color`、`actor_skin_color` 统一入口。天启篇角色品质仅由 `XTianqiSkills.tier_of` 名单档派生：弱者→史诗（3，紫，83 人）、强者→不朽（5，金，54 人）、超强者→神话（6，红，17 人）；成长型角色（95 三笠／173 饿狼）恒定按名单档归神话，不随局内形态或进阶跳动；180 五条悟无论是否解锁「最强之名」均归神话并在天启图鉴／衣橱可见；占位 181～187 保持剪影规则（181 芙空／182 咩咩子／183 轮回者·里德解锁后归神话，184～187 待定回退无品质）。
  - **图鉴隐藏与同步**：`modes/xiyou/ui/actor_book.gd`（旧图鉴与目录源）及 `modes/xiyou/ui/skin/skin_book_page.gd`（新图鉴详情）改走 `XQuality.actor_grade`；天启图鉴过滤 14 名不开放／停用角色（`110–114, 121, 141, 143–145, 157, 160, 161, 166`），保留 146 苍龙破晓（T815 仅移出抽卡池）与 181～187 占位（天启可见总计 `154 + 7 = 161 位`）。
  - **天启衣橱 4 球与 181/182 修复**：`modes/xiyou/core/change_clothes.gd` 新增 `categories()`（西游 8 档／天启 4 档：`史诗／不朽／神话／典藏`），`actor_grade` 改走单一查询层，`list()` 在天启态隐藏同 14 名不开放／停用角色，并改读 `XDB.rec("Actors", i)` 修复 181 芙空／182 咩咩子解锁后绕过 `XTianqiFukong.actor_rec` 落入普通档的问题；同步改造 `modes/xiyou/ui/change_clothes.gd` 与 `modes/xiyou/ui/skin/skin_change_clothes_page.gd`（修复 `totals()` 静态缓存键，带入 `XTianqi.active`／`XTianqiActorQuality.on`／`FIX_TABS` 防止西游↔天启切档串数，并按分类名比对重建圆环与索引夹值）。
  - **开局阵容页、本机自选与旧回退页对齐品质色**：`modes/xiyou/ui/tianqi_start_page.gd`（开局随机阵容卡片边框与档位芯片）、`modes/xiyou/ui/tianqi_free_pick.gd`（本机开发自选槽位与候选按钮边框及档位色）、`modes/xiyou/entry.gd`（旧回退页 `_tq_actor_row` 品质色边框与标签色）全部对齐方案 A 品质色（超强者神话红／强者不朽金／弱者史诗紫），标签文字维持「超强者／强者／弱者」。
  - **可回退与隔离**：置 `XTianqiActorQuality.ENABLED = false` 可一键回退至原版品质、8 档衣橱、原图鉴目录与开局旧色；西游档下所有查询与渲染路径完全旁路，老存档不写品质字段、不丢角色、不降养成。
  - **专项测试与截图**：新增 `tests/xiyou_tianqi_actor_quality.gd`／`.tscn`（39 条逻辑断言，覆盖全员 154 人映射、40 名非超强原神话降档、成长型恒定神话、180 五条悟、14 人隐藏＋181～187 占位、4 球衣橱与缓存隔离、开局／自选／回退页色值、老档往返、西游 167 人零改动与 `ENABLED=false` 回退；有窗模式 67/67 通过含 11 张实机截图），并适配既有专项 `xiyou_ui_skin_card_p.gd`、`xiyou_ui_skin_card_q.gd`、`xiyou_tianqi_actor_notes.gd`。
- 玩家可见：天启篇伙伴品质已与强弱档位对齐，神话仅归超强者、强者为不朽、弱者为史诗；开局阵容卡边框与档位标识同步对应品质色，更衣室精简为史诗／不朽／神话／典藏四档，图鉴与更衣室不再显示未开放或已停用伙伴。
- 验证：
  - 本机新增与直接相关 16 个 Godot 专项全部通过（`xiyou_tianqi_actor_quality` 39/39 headless、有窗模式 67/67；`xiyou_actor_book` 28/28、`xiyou_change_clothes` 32/32、`xiyou_ui_skin_card_p` 106/106、`xiyou_ui_skin_card_q` 131/131、`xiyou_book_placeholder_t706` 76/76、`xiyou_tianqi_placeholders` 55/55、`xiyou_hidden_actors` 32/32、`xiyou_tianqi_opening` 94/94、`xiyou_tianqi_title` 46/46、`xiyou_tianqi_title_flow` 45/45、`xiyou_tianqi_actor_book_head` 50/50、`xiyou_tianqi_actor_notes` 14/14、`xiyou_tianqi_six_dim_radar` 33/33、`xiyou_gojo` 96/96、`xiyou_entry_release` 18/18，共 895 条断言 0 失败）。
  - 云端选测（`--affected`，115 个受影响场景，2 片并发）全部通过：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49825350192（提交 `59256b8045`）。
  - `发行空壳.py check`（119 脚本 1295 函数）通过；`语法检查.py`（1488 个 `.gd`）0 问题；`工具回归.py` 25/25 通过。
  - 16:9／20:9 实机截图目检通过（共 11 张，已提交至 `00_项目管理/交付截图/luiluu_t825/`）：
    - 天启图鉴（三爷神话红／头柱不朽金／161 位）：`00_项目管理/交付截图/luiluu_t825/t825_book_tianqi_95_16x9.png`、`00_项目管理/交付截图/luiluu_t825/t825_book_tianqi_95_20x9.png`、`00_项目管理/交付截图/luiluu_t825/t825_book_tianqi_93_16x9.png`、`00_项目管理/交付截图/luiluu_t825/t825_book_tianqi_93_20x9.png`
    - 西游图鉴对照（炭治郎仍为神话红）：`00_项目管理/交付截图/luiluu_t825/t825_book_xiyou_93_16x9.png`
    - 天启衣橱（4 球圆环：史／朽／神／典，神话档 17 人含三爷）：`00_项目管理/交付截图/luiluu_t825/t825_wardrobe_tianqi_16x9.png`、`00_项目管理/交付截图/luiluu_t825/t825_wardrobe_tianqi_20x9.png`
    - 西游衣橱对照（原 8 档普通～典藏，神话档 65 人）：`00_项目管理/交付截图/luiluu_t825/t825_wardrobe_xiyou_16x9.png`
    - 天启开局随机阵容（红框红标超强者／金框金标强者／紫框紫标弱者）：`00_项目管理/交付截图/luiluu_t825/t825_start_tianqi_16x9.png`、`00_项目管理/交付截图/luiluu_t825/t825_start_tianqi_20x9.png`
    - 西游入口页对照：`00_项目管理/交付截图/luiluu_t825/t825_start_xiyou_16x9.png`
- 提交：`59256b804`
- 未完成／已知问题：无。

## 交接板

- 下一步：合并 `luiluu/t825` 后可安排跨模型甲档复核；后续若天启篇新增角色或调整 `XTianqiSkills` 强度名单，品质自动同步无需改表。
- 用户试玩说明：天启篇中超强者显示神话红、强者显示不朽金、弱者显示史诗紫；开局阵容页卡片边框与强弱标签颜色同步对齐品质色，更衣室精简为史诗／不朽／神话／典藏 4 球，图鉴与更衣室隐藏不开放和已停用伙伴；西游档保持原样无改动。
- 需要用户决定：无（方案 A、颜色对齐、隐藏名单、衣橱 4 球已由 D455 拍板）。

## 进度账

- 无主表进度百分比变动（属天启篇角色品质优化 T825）。

## 可优化（流程／工具／效率）

- 已做：统一原先分散在 `actor_book.gd` 与 `change_clothes.gd` 两处的 `ACTOR_GRADES` 映射表与品质解析逻辑，收敛至 `XQuality.actor_grade` 单一查询层，并修复天启衣橱绕过 `XDB.rec` 与 `totals()` 跨模式缓存串数问题（通过 `XTianqiActorQuality.ENABLED = false` 可一键回退全部天启篇行为）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XQuality.parse_rgba`（`core/quality.gd`） | 17 处（`git grep -nE 'parse_rgba[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 17 处逐处结论：原函数体未改动（仅在其下方新增 `ACTOR_GRADES` 及 `actor_*` 角色品质查询函数），全部 17 处现有调用方（`actor_book.gd`、`item_scene.gd`、`star_warehouse.gd`、新增 `tianqi_actor_quality.gd` 及 10 个测试）行为零变化。 |
| `XChangeClothes.actor_grade`（`core/change_clothes.gd`） | 2 处（`git grep -nE 'XChangeClothes\.actor_grade\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`＋同文件 `list()` 内部 1 处） | 调用方 2 处逐处结论：`change_clothes.gd:list()` 在天启态按方案 A 归档、西游态走 `XQuality.actor_legacy_grade` 结果 100% 一致；`tests/xiyou_change_clothes.gd:283` 在西游态验证 65 名神话角色完全不变（32/32 通过）。 |
| `XChangeClothes.entries`（`core/change_clothes.gd`） | 8 处（`git grep -nE 'XChangeClothes\.entries\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`＋同文件 `list()` 内部 1 处） | 调用方 8 处逐处结论：原函数体未改动（仅在其下方新增 `categories()` 静态函数），全部 8 处调用方（`list()`、`xiyou_change_clothes.gd` 5 处、`xiyou_text_fix.gd` 1 处、`xiyou_tianqi_actor_quality.gd` 1 处）行为零变化。 |
| `XChangeClothes.list`（`core/change_clothes.gd`） | 20 处（`git grep -nE 'XChangeClothes\.list\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 20 处逐处结论：`ui/change_clothes.gd:88` 与 `skin/skin_change_clothes_page.gd:157` 均已改配 `XChangeClothes.categories()`，西游态 8 档原样返回、天启态按 4 球映射返回并隐藏 14 人且走 `XDB.rec`；`tests/xiyou_change_clothes.gd` 3 处（西游态）零改动通过；`tests/xiyou_tianqi_placeholders.gd:94` 与 `tests/xiyou_ui_skin_card_q.gd` 5 处均已适配并通过；其余 9 处为本单新增 `xiyou_tianqi_actor_quality.gd` 断言。 |
| `XSkinBookPage.actor_info`（`ui/skin/skin_book_page.gd`） | 28 处（`git grep -nE 'XSkinBookPage\.actor_info\(' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`＋同文件内部调用） | 调用方 28 处逐处结论：返回字典结构与键名不变，仅 `quality` 与 `name_color` 在天启态改由 `XQuality.actor_grade` 派生、西游态完全不变；`xiyou_book_placeholder_t706.gd`（2 处）、`xiyou_text_fix.gd`（1 处）、`xiyou_tianqi_actor_book_head.gd`（11 处）、`xiyou_tianqi_actor_notes.gd`（4 处）全部通过，`xiyou_ui_skin_card_p.gd`（3 处）已同步改对照 `XQuality.actor_skin_color(id)` 并 106/106 通过，其余为本单新增专项。 |
| `XSkinChangeClothesPage.totals`（`ui/skin/skin_change_clothes_page.gd`） | 5 处（`git grep -nE 'totals\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/skin/skin_change_clothes_page.gd' '03_再刷重制_Godot/01_Godot工程/tests/*.gd'`） | 调用方 5 处逐处结论：`skin_change_clothes_page.gd:sync()`、`xiyou_ui_skin_card_q.gd:344` 与 `xiyou_tianqi_actor_quality.gd` 3 处均返回 `[have, all]` 二元数组，缓存键补入模式与开关后跨档不再串数，全部通过。 |
| `XSkinChangeClothesPage.row_for`／`card_data`／`sync`（`ui/skin/skin_change_clothes_page.gd`） | `row_for` 1 处、`card_data` 1 处、`sync` 2 处（仅 `XSkinChangeClothesPage` 实例与 `ui/change_clothes.gd` 内部调用） | 调用方 4 处逐处结论：`row_for` 函数体未改动；`card_data` 改读 `XChangeClothes.categories()` 并夹值防越界；`sync` 改用分类名数组比对重建 4 球／8 球圆环并对索引夹值，西游 8 球与天启 4 球经 `xiyou_ui_skin_card_q`（131/131）及实机截图验证无越界无错位。 |
| `XTianqiActorQuality.ENABLED`（新增总开关） | 1 处定义（`core/tianqi_actor_quality.gd:13`，`on()` 唯一读取） | 调用方 1 处逐处结论：默认 `true` 且仅在 `XTianqi.active(s)` 与发行门开启时生效；置 `false` 时一键回退全部天启品质、衣橱 4 球、图鉴隐藏与开局颜色，已在 `xiyou_tianqi_actor_quality.gd` 验证开关正反两支。 |

## 本分支提交

- `59256b804` T825 天启角色品质方案 A 实现（图鉴／衣橱／开局页＋西游隔离）
