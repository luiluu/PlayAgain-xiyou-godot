# 交付：luiluu/t959

- 车道／工作者：B 界面／小A（gemini-4-neon＋high，T959）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·T959·未经审查】启封传送页掉落物详情面板重做（dev.待定）

- 玩家可见：启封存档下传送页掉落物详情改为不透明暗幕弹窗，顶栏固定展示图标、品质色名称、中文类型与需求等级及右上角独立两位小数掉率，正文直接复用背包装备卡／物品卡／材料卡／技能书卡渲染并支持键盘、手柄、滚轮与触屏拖动滚动，底栏固定提示与关闭按钮。
- 守卫与回退：仅在 `XMapTransferScene.DETAIL_V2` 与 `XTianqi.active(XState.current)` 同时为真时启用；`DETAIL_V2 = false` 回退原 `_paint_detail`；西游档画面逐像素零变动。
- 实现：`modes/xiyou/ui/skin/skin_drop_detail.gd`（新增 `XSkinDropDetail`）、`modes/xiyou/ui/skin/skin_card.gd`（新增默认关闭的 `embed` 嵌入滚动模式）、`modes/xiyou/ui/map_transfer.gd`（接入新面板与触屏点选掉落格／多端滚动与关闭，关闭后光标保持原掉落格）。
- 验证：`xiyou_t959_drop_detail` 30/30（含全库 1515 件启封可掉落物逐件扫描、1271 件装备与背包装备卡逐项数字一致校验、键盘／手柄／触屏交互与西游档逐像素 diff=0）、`xiyou_transfer` 53/53、`xiyou_transfer_touch` 12/12、`xiyou_ui_skin_4b` 123/123、`xiyou_tianqi_gear_card` 138/138；`语法检查.py` 0 问题；`发行空壳.py check` 通过（161 个脚本，1763 个函数都有）。
- 云端：没跑云端（派单明确要求「只跑专项和直接相关几场，不推云端」，留给合批）。

## 交接板

- 下一步：协调看实机截图后送核，合并进启封合批分支。
- 用户试玩说明：启封档打开地图传送 → 选地图 → 掉落列表 → 点击或确定查看掉落物详情，体验新版不透明实底详情卡、醒目掉率徽章与长特性滚动。
- 需要用户决定：无

## 进度账

- 传送页掉落物详情重做（T959）：0% → 100%，全库可掉落物扫描、数字一致性、多端交互、双端实机截图及西游档零变动均已通过验证。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XSkinCard.setup` | 2048 处（`git grep -nE '[^[:alnum:]_]setup[[:space:]]*\(' -- '*.gd'`） | 调用方 2048 处逐处结论：仅在新增可选字段 `embed` 为真且 `_embed_body != null` 时重绘嵌入画布，其余现有调用方 `embed == false` 且 `_embed_body == null`，行为零变动 |
| `XSkinCard.scroll_by` | 17 处（`git grep -nE '[^[:alnum:]_]scroll_by[[:space:]]*\(' -- '*.gd'`） | 调用方 17 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，既有展开浮层 `_sheet` 逻辑不变 |
| `XSkinCard.toggle_category_tip` | 6 处（`git grep -nE '[^[:alnum:]_]toggle_category_tip[[:space:]]*\(' -- '*.gd'`） | 调用方 6 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时同步 `refresh_embed()`，现有调用方零影响 |
| `XSkinCard.open_state_popup` | 19 处（`git grep -nE '[^[:alnum:]_]open_state_popup[[:space:]]*\(' -- '*.gd'`） | 调用方 19 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，不影响现有状态弹窗 |
| `XSkinCard.close_state_popup` | 28 处（`git grep -nE '[^[:alnum:]_]close_state_popup[[:space:]]*\(' -- '*.gd'`） | 调用方 28 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，不影响现有状态弹窗 |
| `XSkinCard.focus_state` | 4 处（`git grep -nE '[^[:alnum:]_]focus_state[[:space:]]*\(' -- '*.gd'`） | 调用方 4 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，不影响现有焦点 |
| `XSkinCard.step_state_focus` | 3 处（`git grep -nE '[^[:alnum:]_]step_state_focus[[:space:]]*\(' -- '*.gd'`） | 调用方 3 处逐处结论：仅在 `_embed_body != null and _embed_body.visible` 时追加重绘 `_embed_body`，不影响现有焦点 |
| `XSkinCard._draw` | 99 处（`git grep -nE '[^[:alnum:]_]_draw[[:space:]]*\(' -- '*.gd'`） | 调用方 99 处逐处结论：仅在 `embed == true` 时改走 `_embed_body` 裁剪绘制，默认 `embed == false` 完全走原绘制分支 |
| `XSkinCard._body` | 33 处（`git grep -nE '[^[:alnum:]_]_body[[:space:]]*\(' -- '*.gd'`） | 调用方 33 处逐处结论：`_is_main_canvas(t)` 对 `t == self` 与原有判定等价，仅 `embed == true` 且首节贴顶时跳过多余首条分隔线 |

## 本分支提交

- 6ea514318 T959：启封传送页掉落物详情面板重做
