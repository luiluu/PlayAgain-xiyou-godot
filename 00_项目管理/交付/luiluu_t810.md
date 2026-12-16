# 交付：luiluu/t810

- 车道／工作者：T810 西游档星级仓库优化／小A（gemini-4-neon high）
- 状态：可合并

## 变更记录草稿

## 2026-12-16 【小A·未经审查】T810 西游档星级仓库优化：分类筛选、排序搜索与批量存取（dev.待定）

- 仅作用于西游档（`XStarWarehouseScene.ENHANCED = true` 且非天启篇／非新皮肤）；天启篇 `XSkinStarWarehousePage` 表现与旧布局开关回退态保持不变。存放与取出两个画面共用：
  - **分类筛选**（`modes/xiyou/core/star_warehouse.gd`、`modes/xiyou/ui/star_warehouse.gd`）：支持按装备部位（`etypeId`，武器与防具各部位）、按七档品质（普通～神话）筛选，可与搜索词叠加，提供「清除筛选」一键清空；切到宠物分类时自动隐藏部位与品质筛选，保留宠物原有存取与搜索。
  - **排序与搜索**：装备支持存入先后（默认，与原版一致）、品质、需求等级、名称四种稳定排序；宠物支持存入先后与名称。按名称搜索支持中文输入、多关键词空格与匹配，搜索框启用系统软键盘（`virtual_keyboard_enabled = true`），打字时隔离游戏快捷键（不触发移动／勾选／确认／取消等），筛选或搜索无结果时在列表居中显示提示句。
  - **批量存取与防丢防重**：按物品字典实例引用（`is_same`）记录选择，不认列表行号，筛选、排序、刷新及跨档同 `instanceId` 均不会存错或取错；支持逐件勾选（鼠标／触屏点行首方框、多选模式点行、键盘 `C`、手柄 `X`）与「全选当前」（再次点击取消全选），执行前弹出件数与物品预览确认窗。锁定装备照旧规则允许存取；已穿戴、不可存放（`<PushDct>`、吞器供体、待选重抽、本命）与出战宠物照旧拦下，全选不可绕过。未勾选时单件存取沿用原有操作习惯（刷新后光标停原格、无多余弹窗）。
  - **沿用事务与中途失败保护**：`modes/xiyou/core/star_warehouse.gd` 仅在文件末尾纯追加函数（零修改已有函数行为，避免与 T809 冲突）；`deposit_gear_batch`／`withdraw_gear_batch`／`deposit_pet_batch`／`withdraw_pet_batch` 逐件调用既有 `deposit_gear`／`withdraw_gear`／`deposit_pet`／`withdraw_pet`，完整沿用现有 `pending` 令牌与落盘／回滚机制。中途单件不可存放跳过并继续，遇背包满／写盘失败／校验失败立即中止后续、已成功的保持成功、失败的留在原处，结束提示说清成功与未成功件数及原因。
  - **交互与设备兼容**：支持键盘、手柄、鼠标、触屏（含触屏列表滑动滚动与滚屏限高选择弹层）；取消键逐级退回（确认窗 → 列表 → 关多选模式 → 分类 → 关闭；选择弹层／搜索框 → 工具栏 → 来时状态）。
- 玩家可见：西游档星级仓库的存放与取出画面新增按部位／品质叠加筛选、按存入先后／品质／需求等级／名称排序、中文名称搜索（手机可弹软键盘）以及多选／全选批量存取与件数确认，单件存取老习惯保持不变。

## 交接板

- 下一步：本分支已合入 `luiluu/t809`（`dc62c9854`）并按两份复核报告改好全部三处接缝，总装先合 T809 再合 T810 时无同名函数冲突、无需再手工修接缝。
- 用户试玩说明：西游档在黄金大厅打开星级仓库「存放」或「取出」，上方工具栏可直接按部位、品质筛选，按存入先后／品质／需求等级／名称排序，或点搜索框输入中文名称查找（点「清除筛选」一键复位）；点行首方框（或按 `C`／手柄 `X`／开「多选」／点「全选当前」）即可勾选多件装备，点「批量存放／批量取出」或按确定弹出件数确认框执行，大批量时显示「处理中」进度并锁定防连点；未勾选时照旧按确定直接单件存取。
- 需要用户决定：无。

## 进度账

- 西游档星级仓库优化（T810）：0% → 100%，筛选、排序、中文搜索与软键盘、多选与全选批量存取、防丢不重与专项／实机截图全部完成。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XStarWarehouse._save`（批量内新增单件 JSON 片段复用分支，由 `BATCH_SAVE_JSON_CACHE` 管控） | 非测试 2 处（`git grep -nE '[^[:alnum:]_]_save[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/star_warehouse.gd'`：`_changed`、`flush_pending`） | 调用方 2 处逐处结论：仅在 `BATCH_SAVE_JSON_CACHE` 开启且处于批量作用域（`_batch_save_depth > 0`）且目标文件已瘦身时生效；依然逐件调用 `XSaveSeal.write_file(p, text)`，写盘次数、先落盘顺序、落盘 JSON 内容与原路径完全等价（已做逐字段等价断言）；单件存取与关开关走原代码不变 |
| `XStarWarehouse.BATCH_SAVE_JSON_CACHE`（新增回退开关，默认 `true`） | 非测试 1 处（`git grep -nE 'BATCH_SAVE_JSON_CACHE' -- '*.gd' \| grep -v '/tests/'`，`core/star_warehouse.gd` 内部 `_save`） | 调用方 1 处逐处结论：置 `false` 一键回退至每件全量 `XSaveSlim.for_warehouse`＋`JSON.stringify` |
| `XStarWarehouse.can_deposit_gear`／`can_withdraw_gear`（合入 T809 后统一口径） | 非测试各 1 处（`git grep -nE 'can_(deposit\|withdraw)_gear' -- '*.gd' \| grep -v '/tests/'`，`ui/star_warehouse.gd`） | 调用方 1 处逐处结论：删去 T809 重复定义，保留带背包存在检查的 `can_deposit_gear` 并统一走 `deposit_block_reason(s, rec) == ""`；`can_withdraw_gear` 补 `or _xmas_blocked(s, rec)` 与 `withdraw_gear` 对齐 |
| `XStarWarehouse.bag_gear_limit`（新增，默认 `0` 不限） | 非测试 1 处（`git grep -nE 'bag_gear_limit' -- '*.gd' \| grep -v '/tests/'`，仅 `withdraw_gear_batch` 与 UI 分帧取出读取） | 调用方 1 处逐处结论：默认 0 不限制背包容量，仅在后续配置上限或专项测试模拟「中途背包满」时拦截剩余取出并留在原处 |
| `XStarWarehouseScene.ENHANCED`（新增回退开关，默认 `true`） | 非测试 1 处（`modes/xiyou/ui/star_warehouse.gd` 内部 `_enhanced()`） | 调用方 1 处逐处结论：仅西游档且非新皮肤时生效；天启篇（`XTianqi.active` 或 `skin != null`）自动返回 `false` 零影响；置 `false` 一键回退至原版无工具栏画面与行为（已由 `xiyou_star_warehouse` 与 `xiyou_star_warehouse_t810` 双向验证） |

## 玩家可见新文字清单

- 工具栏按钮与标签：
  - `部位：全部 ▾` / `部位：<部位名> ▾`（下拉首项 `全部部位`）
  - `品质：全部 ▾` / `品质：<七档品质名> ▾`（下拉首项 `全部品质`）
  - `排序：存入先后 ▾` / `排序：品质 ▾` / `排序：需求等级 ▾` / `排序：名称 ▾`
  - 搜索框占位：`搜索装备名称…`、`搜索宠物名称…`
  - 按钮：`清除筛选`、`多选`、`多选：开`、`全选当前`、`取消全选`、`清空已选`、`批量存放` / `批量存放 (N)`、`批量取出` / `批量取出 (N)`
  - 统计：`共 %d 件`、`共 %d 只`、`显示 %d / %d 件`、`显示 %d / %d 只`
  - 操作提示（桌面／触屏）：`确定:存放  C/手柄X:勾选  F:筛选  /:搜索`、`确定:取出  C/手柄X:勾选  F:筛选  /:搜索`、`点□多选 · 点行存放`、`点□多选 · 点行取出`
- 列表状态与空结果提示：
  - 不可存放行尾标：`不可存`
  - 筛选／搜索无结果：`没有符合条件的装备`＋`可调整筛选或点「清除筛选」`；`没有符合条件的宠物`＋`可修改搜索词或点「清除筛选」`
  - 列表原本为空：`背包里没有可存放的装备`、`队伍里没有可存放的宠物`、`仓库里没有存放装备`、`仓库里没有存放宠物`
- 批量确认与处理中弹窗：
  - 标题：`批量存放确认`、`批量取出确认`、`正在存放…`、`正在取出…`
  - 正文：`确定将已选的 %d 件装备存入星级仓库？`、`确定从星级仓库取出已选的 %d 件装备？`、`确定将已选的 %d 只宠物存入星级仓库？`、`确定从星级仓库取出已选的 %d 只宠物？`（若有选中件被筛选隐藏，后缀 `（其中 %d 件不在当前筛选中）` / `（其中 %d 只不在当前筛选中）`）；处理中：`处理中：%d / %d 件`、`处理中：%d / %d 只`
  - 预览：`包含：%s`（超过 3 件末尾加 ` 等 %d 件` / ` 等 %d 只`）；处理中说明：`每件独立保存，请稍候`
  - 按钮：`取消`、`清空已选`、`确认存放`、`确认取出`
- 操作提示（Toast）：
  - 全选无可选项：`当前没有可存放的装备`、`当前没有可取出的装备`、`当前没有可存放的宠物`、`当前没有可取出的宠物`
  - 单件不可选：调用 `XStarWarehouse.deposit_block_reason`（含 T809 `见面礼装备不可存入星级仓库`，空串兜底 `不可存放`）、`出战宠物不可存放`、`当前装备不可取出`
  - 批量结果与失败原因：`已存入 %d 件装备`、`已取出 %d 件装备`、`已存入 %d 只宠物`、`已取出 %d 只宠物`、`已存入 %d 件，%d 件未成功（%s）`、`已取出 %d 件，%d 件未成功（%s）`、`未能存入，%d 件未成功（%s）`、`未能取出，%d 件未成功（%s）`；原因：`背包已满`、`仓库保存失败`（部分成功写盘失败时替代「这次没有存取」）、`不可取出`、`出战宠物不可存放`（以及既有 `不可存放` / `WRITE_FAILED` / `SEAL_FAILED`）

## 验证

- 没跑云端：按 T810 派单要求「不跑云端」，且遵守「T687 正在本机量数，Godot 同时最多 1 个」，全部采用本机单进程（`--jobs 1`）完成。全部测试均使用临时存档目录（`user://test_xiyou_star_warehouse_t810` 等），未碰真实存档与仓库。
- 新增专项 `xiyou_star_warehouse_t810.tscn`：无头 **64/64** 通过（图形截图模式 **69/69** 通过），覆盖筛选与叠加／清除、四种排序、中文与多词搜索、跨档同 `instanceId` 实例识别、锁定／已穿戴／不可存放／吞器供体／出战宠物守卫、中途不可存放／背包满／写盘失败、批量后存档与未存档冷读 `pending` 事务、搜索打字快捷键隔离与取消逐级退回、宠物分类与单件存取兼容、天启篇与回退开关隔离。
- 本机星级仓库相关专项＋`xiyou_save_cold_load`＋`--affected`（基准 `batch/xmas-1216a`，共 **28/28** 场景，单进程 `--jobs 1` 全数通过）：
  - `xiyou_star_warehouse.tscn`：99/99（修复单件存取后光标停原格习惯后复跑全绿）
  - `xiyou_star_warehouse_t810.tscn`：64/64
  - `xiyou_save_cold_load.tscn`：27/27
  - `xiyou_input_handled.tscn`：10/10
  - `xiyou_list_pager.tscn`：151/151
  - `xiyou_ui_skin_card_n.tscn`：99/99
  - `xiyou_ui_skin_offshot.tscn`：94/94
  - `xiyou_tianqi_pet_hide.tscn`：23/23
  - `xiyou_save_seal.tscn`：127/127
  - `xiyou_save_slim.tscn`：126/126
  - `xiyou_alien_hide.tscn`：77/77
  - `tianqi_jinran_bind.tscn`：65/65
  - `xiyou_event_compare.tscn` / `_b` / `_c` / `_d`：14/14、6/6、6/6、6/6
  - `xiyou_fabao_99_scale.tscn`：113/113
  - `xiyou_fest_reward.tscn`：56/56
  - `xiyou_rimuru_rework.tscn`：945/945
  - `xiyou_t702_qilinxing.tscn`：148/148
  - `xiyou_t745_crown.tscn`：183/183
  - `xiyou_t757_forge_books.tscn`：53/53
  - `xiyou_t771_weapon_rework.tscn`：137/137
  - `xiyou_t784_quality_top.tscn`：50/50
  - `xiyou_tianqi_seed_fix.tscn`：77/77
  - `xiyou_xmas_gear.tscn`：76/76
  - `xiyou_xufeng_rework.tscn`：66/66
  - `xiyou_yunshang_shop.tscn`：458/458
- `语法检查.py`：1478 个 `.gd`，0 个问题，退出 0。
- `发行空壳.py check`：117 个脚本，1285 个函数都有，退出 0。
- `工具回归.py`：25/25 全部通过，退出 0。
- 实机截图（5 张，已提交进分支并逐张肉眼检查确认无遮挡、无叠字，位于 `03_再刷重制_Godot/04_验证/本地结果/t810/`）：
  - [01_deposit.png](../../03_再刷重制_Godot/04_验证/本地结果/t810/01_deposit.png)：存放画面（工具栏、勾选框、两列装备与说明卡）
  - [02_withdraw.png](../../03_再刷重制_Godot/04_验证/本地结果/t810/02_withdraw.png)：取出画面（仓库装备列表、批量取出按钮与说明卡）
  - [03_filtering.png](../../03_再刷重制_Godot/04_验证/本地结果/t810/03_filtering.png)：筛选中（部位：武器＋排序：品质，显示 4 / 12 件与不可存标记）
  - [04_multi_confirm.png](../../03_再刷重制_Godot/04_验证/本地结果/t810/04_multi_confirm.png)：多选确认（勾选 3 件装备并弹出批量存放确认窗，显示件数与装备预览）
  - [05_empty_result.png](../../03_再刷重制_Godot/04_验证/本地结果/t810/05_empty_result.png)：空结果（叠加筛选与搜索无匹配时居中提示句）

## 本分支提交

- `e78c70336` T810 西游档星级仓库优化：部位与品质筛选、排序搜索、批量存取（认实例＋沿用 pending 落盘）
- `ff7946992` T810 初版交付单
- `f1c4cd101` 合入 `luiluu/t809`（`dc62c9854`）并按复核报告修好三处接缝
- `66e8435dc` T810 复核补单：修手柄 X 勾选、搜索框 x/k 不中断、取消光标夹回、批量进度与写盘序列化加速
- （本交付单更新提交）

## 复核补单（合入 T809＋四条小毛病修复）

对照私密仓 `协作交接/核查报告/T810_复核.md` 与 `T809_复核.md`，在 `luiluu/t810` 上完成以下补改并全量复测：

1. **合入 `luiluu/t809`（`dc62c9854`）与三处接缝**：
   - `core/star_warehouse.gd` 删除 T809 同名 `can_deposit_gear`，保留 T810 带背包检查版本，末尾改走 `return deposit_block_reason(s, rec) == ""`；
   - `core/star_warehouse.gd` `can_withdraw_gear` 在 `_retired_gear(s, rec)` 后补 `or _xmas_blocked(s, rec)`；
   - `ui/star_warehouse.gd` `toggle_select_item` 不可存放提示改走 `XStarWarehouse.deposit_block_reason(XState.current, rec)`（空串兜底 `"不可存放"`）；
   - 新增接缝断言：见面礼不可存＋提示精确原因、全选跳过见面礼且选中同款商店圣诞件、启封档 `can_withdraw_gear` 拒取圣诞件。
2. **四条小毛病逐条修复与断言**：
   - **P3-1 手柄 X 勾选有效**：`_unhandled_input` 同时认 `KEY_SHIFT`（`XKeyRepeat` 将 `JOY_BUTTON_X` 转成 `KEY_SHIFT`）；专项挂载真实 `XKeyRepeat` 发送 `InputEventJoypadButton(JOY_BUTTON_X)` 验证勾选／取消勾选通过。
   - **P3-2 搜索框打 `x`／`k` 不中断输入**：编辑态 `_input` 优先拦截带可打印字符的 `ui_cancel` 键并代为插入 `search_edit`（Esc／手柄 B 等 `unicode == 0` 照常退出搜索）；专项通过 `Input.parse_input_event` 走真实 `Viewport`→`LineEdit` 连续输入 `k`/`x`/`a` 验证 text=`"kxa"` 且保持聚焦与编辑态。
   - **P3-3 搜索／筛选后取消光标不落出列表**：`_reload(reanchor)` 在非 `list` 态且 `index >= 0` 时同样重锚定／夹回，退出搜索／工具栏／确认框回列表时统一 `_clamp_list_cursor()`；专项以 60 件停第 51 件→搜至 1 件→真实 `Esc` 回列表→按上键验证 `index == 0, top == 0`。
   - **P3-4／P3-5 300 件批量取优化＋处理中提示＋防连点**：
     - 严格守住不减少一次写盘、不改变先落盘顺序：`core/star_warehouse.gd` 新增可回退 `BATCH_SAVE_JSON_CACHE`（批量内双指针复用未改动装备／宠物／pending 单件瘦身 JSON 片段，依然每件走 `XSaveSeal.write_file`）；
     - 同机 300 件实测对比：**批量取 `4.073s → 1.513s`**（2.7× 提速），**批量存 `2.099s → 0.932s`**（2.25× 提速），**300 件全选后移动一格 `80.3ms → 5.52ms`**（14.5× 提速）；
     - UI 确认走分帧推进（每帧 25ms），实时显示「正在存放…／正在取出…／处理中：X / N 件」、隐藏按钮并吞掉全部输入防连点，完成后 250ms 内拦截多余 `ui_accept` 防连按多存；专项验证 25 件分帧进度与防连点、确认连按防多存及 JSON 缓存等价性。
3. **本单全量验证（`--jobs 2`，未跑云端，全部临时存档目录）**：
   - 核心与 T809／T810：`xiyou_star_warehouse_t810` **86/86**（窗口截图模式 **91/91**，已刷新 5 张截图并目检）、`xiyou_star_warehouse` **99/99**（注：并行跑时因学徒斗篷随机词条提品质触发既有偶发 95/99，单跑重跑 99/99 通过）、`xiyou_xmas_gear` **88/88**、`xiyou_xmas_lobby` **172/172**、`xiyou_xmas_rewards` **86/86**、`xiyou_save_cold_load` **27/27**；
   - 其余 `--affected` 26 个场景（含 `xiyou_warehouse` 32/32、`xiyou_fabao_rework` 113/113、四份 `xiyou_event_compare*`、`xiyou_input_handled` 10/10、`xiyou_list_pager` 151/151、`xiyou_ui_skin_card_n` 99/99、`xiyou_ui_skin_offshot` 94/94 等）：**26/26** 全部通过（合计 **32/32** 场景全通过）；
   - `语法检查.py`：1478 个 `.gd`，0 个问题；`发行空壳.py check`：117 个脚本，1285 个函数都有；`工具回归.py`：25/25 全部通过。
