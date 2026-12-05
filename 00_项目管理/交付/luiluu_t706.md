# 交付：luiluu/t706

- 车道／工作者：T706 启封图鉴占位角色剪影（cc，Sonnet 5.5＋medium，职级 P6）
- 状态：可合并
- 依据：Kyo 12-05 事项 134；T704 排查（XActorBook.index_ids→XImportedBalance.is_hidden_actor→XTianqiPlaceholders.hidden，unlocked() 恒否；该报告文件本分支里没有，按卡上的链路自查）。

## 变更记录草稿

### 2026-12-05 【cc·T706·未经审查】天启篇人物图鉴列出占位角色：未解锁只露名字＋剪影，测试模式全貌（dev.待定）
- 玩家可见：天启篇人物图鉴现已收录芙空、咩咩子、轮回者·里德与四骑士。未解锁时仅显示名字、剪影与「尚未解锁」，暂不展示立绘、技能与数值，也无法进入技能详情；解锁后显示完整信息。西游模式图鉴不受影响。
- `modes/xiyou/core/tianqi_placeholders.gd`：新增 `in_book(id)`（占位角色且天启篇存档）、`book_silhouette(id)`（在目录里、没开放、`XTestMode.book_all()` 为假）、常量 `BOOK_SILHOUETTE_HINT`；`hidden()`、`unlocked()` 不动，仓库、入队、学技能循环照旧隐藏。
- `modes/xiyou/ui/actor_book.gd`：`index_ids()` 对 `in_book` 的号放行；`status_ops` 剪影态只出名字＋说明两项；旧版状态窗立绘以黑色调色画出；`ok()` 剪影态蜂鸣、不进技能详情。
- `modes/xiyou/ui/skin/skin_book_page.gd`：`actor_row` 剪影态不露头像；`actor_info` 剪影态只返回名字（带 `silhouette` 标记）；右牌新增 `_draw_actor_silhouette`（法阵＋黑色剪影＋名字＋「尚未解锁」）。
- 测试：新增 `tests/xiyou_book_placeholder_t706.{gd,tscn}`（72/72，云端首跑漏打 TEST_RESULT 行判失败，已补；西游档不列、未解锁／已解锁／测试模式三态、测试模式关回剪影、`ENABLED` 回退）；旧专项两处断言按新口径改：`xiyou_tianqi_placeholders.gd`（天启篇目录列占位、西游档不列、仓库仍隐藏）55/55，`xiyou_tianqi_actor_notes.gd`（163 名统计排除占位）14/14。

## 返修 R1（小A 核退回，P1×2 P2×1 P3×2）

- P1-1：`actor_book.gd` `sprite_spec` 对 181／182 且天启篇存档时改用 `XAppearance.TIANQI_ACTOR_SHEETS` 专属图集（剪影与全貌都是她们本人）；183～187 仍占位模板。专项补 `sheet.*` 4 条。
- P1-2：剪影改暗灰填充＋四周浅金描边（`XActorBook.draw_silhouette`，新旧界面共用），新界面法阵内圆再垫淡金底光。（R1 仍是对彩色原图乘暗色，R2 已改，见下）
- P2-1：`_sync_actor` 缓存键加剪影态数组。P3-1：剪影态底栏不提示「看技能详情」。P3-2：`_draw_actor_silhouette` 清零 `_skill_max`／`_note_max`。
- 截图（实机，新旧界面）：`00_项目管理/交付截图/luiluu_t706/`：`01_剪影态_181芙空.png`、`01_剪影态_181芙空_old.png`、`03_测试模式全貌_181芙空.png`、`04_测试模式全貌_182咩咩子.png`；工具场景 `tests/t706_shots.tscn`。
- 没做：新界面左目录里 181／182 全貌态头像仍是占位头像（小A 报告没提，本单未改，要不要补头像另说）。

## 玩家可见文字（待小A 审）

- 剪影态占位说明：`尚未解锁`（`XTianqiPlaceholders.BOOK_SILHOUETTE_HINT`，旧版状态窗与新版右牌共用一处）。
- 目录里名字直接用 `actor_names.json` 的 placeholders 名；是否要给剪影态写更具体的提示（如「某条件达成后开放」）请小A 定，条件本身 K4 以后才有。

## 验收逐条核对（卡上 3 条）

1. ✓ 占位角色进图鉴，未解锁名字＋剪影，解锁后全貌（`xiyou_book_placeholder_t706` locked／unlocked 两段）。
2. ✓ 测试模式（`XTestMode.book_all()`）开着全部全貌，仅限图鉴显示，不放行入队；发行空壳 `发行空壳.py check` 退出 0（占位名字表在发行包里读不到则 `named` 为假、目录不出现，空壳不变）。
3. ✓ 西游档零改动（`in_book` 要求天启篇存档；测试模式开着的西游档也不列）；三态专项见上。

## 没测／没做

- 剪影观感已由实机截图（新旧界面各两张）确认只剩轮廓；真机手感没测，视觉请小A／Kyo 看一眼。
- 解锁条件本身不在本单。
- `xiyou_list_pager`、`xiyou_gojo`、`xiyou_xufeng_release` 里也用到 `index_ids/actor_count`，本机没单跑，交云端选测。

## 交接板

- 下一步：K4 以后把各角色解锁条件接到 `XTianqiPlaceholders.unlocked`。
- 用户试玩说明：天启篇 → 主菜单人物图鉴，翻到末尾能看到七个剪影；设置里开测试模式（本机）则显示全貌。
- 需要用户决定：无。

## 进度账

- T706 图鉴占位角色剪影：0% → 100%（云端选测见下）。

## 云端选测

提交 50d9f14009，300 个场景／13 片全绿：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47477747177
（首跑 run 47475988503 只因专项漏打 TEST_RESULT 行判失败，已补。）
发行空壳检查：`发行空壳.py check` 退出 0。

## 调用方逐处结论

- `hidden`（54 处，粗数）：函数体一字未改，只在同文件新增 `in_book`／`book_silhouette`；调用方行为不变。
- `actor_row`、`actor_info`（34／22 处，粗数）：只在 `book_silhouette(id)` 为真时多走一条分支；西游档、已解锁、测试模式下恒假，原路径不变；调用方为图鉴页自身与图鉴专项，相关专项云端全绿。
- `_draw_actor`／`_draw_right`：`_draw_actor` 未改，`_draw_right` 只在 `silhouette` 标记为真时转去新函数。

## R1 调用方逐处结论

- `_hints`（9 处，粗数）：只在 actor 页、剪影态下多一个分支（去掉「看技能详情」）；其余 kind 与已解锁态原样返回，调用方 `_sync_*` 仍是同一调用。
- `_sync_actor`（1 处）：只在 `_set_list` 的缓存键多一项剪影态数组，行内容不变；图鉴专项与 `xiyou_ui_skin_card_p`（106/106）通过。
- `sprite_spec`：新增分支只在天启篇存档＋181／182＋占位模板名时命中，其余原路径；`XActorBook.draw_silhouette` 只由剪影态两处调用。

## R1 云端选测

提交 3f5345b26f，31 个场景全绿：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47492052402

## R2 返修（小A 复核 P1-2：剪影仍露红眼、白发、甲纹）

- `XActorBook.silhouette_mask(tex)`：按 `tex.get_rid()` 缓存一张纯白＋原透明通道的遮罩图（`blend_rect_mask`）；`draw_silhouette` 改画遮罩：8 方向浅金描边＋均匀暗炭色（0.13,0.12,0.14）填充，不再取原图任何颜色。新旧界面都走同一函数，无其它改动。
- 专项 `xiyou_book_placeholder_t706` 本机 76/76（headless）。
- 重截剪影态（181 芙空、182 咩咩子，新旧各一张，另 03／04 全貌图同时重截）：`00_项目管理/交付截图/luiluu_t706/01_剪影态_181芙空.png`、`02_剪影态_182咩咩子.png` 及 `_old` 版；肉眼只剩轮廓。
- 小头像占位不在本单。

## R2 云端选测

提交 01e548745b，云端选测全绿（plan／prepare／test／report 均 ✓）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/47495236746
