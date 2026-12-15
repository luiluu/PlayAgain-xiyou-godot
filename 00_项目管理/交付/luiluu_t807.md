# 交付：luiluu/t807

- 车道／工作者：T807 圣诞美术接进游戏／小A（gemini-4-neon high，乙档资源接线）
- 状态：可合并

## 变更记录草稿

## 2026-12-15 【小A·未经审查】T807 西游档圣诞活动美术 27 张全量接线（dev.待定）

- 大厅诡异圣诞树、残树与圣诞老人行走图（`modes/xiyou/map/xmas_lobby.gd`、`modes/xiyou/core/xdb.gd`）：
  - `XXmasLobby` 贴图名对齐 T805 正式文件（`lobby_eerie_tree.png` 336×816、`lobby_eerie_tree_remnant.png` 240×192、`$santa_walk.png` 144×192），均经 `ResourceLoader.exists` + `load()` 读取已入库 `.png.import`。
  - 树与残树按 T805 四阶段大厅西侧冰区摆位并在 R1 右移 2 格避开西墙 NPC：两态共用树根像素锚点 `(312, 808)`，活动期树左上角 `(144, -4)`、活动后残树左上角 `(192, 621)`；树节点挂 `host.chars` 并置 `TREE_Z_INDEX = -2`（高于地表与四阶变身提层 `-4`，低于底层事件 `-1` 与 NPC／玩家 `0`），确保西墙原有 NPC 与通行玩家始终绘制在树与残树前方、完整可见。
  - 交互与阻挡格落在西侧冰区实心石板（`TREE_CELL=(6,15)`、`TREE_CELL_R=(7,15)`、`SANTA_CELL=(8,16)`、`NOTICE_CELL=(7,17)`），四阶段底图支撑率 ≥99%、全在异化中心 `(14,19)` 6 格圈外，完整保留绪绪 `(4,15)` 北／东／南三侧相邻格及 `(4,16)`／`(5,16)` 通往西门 EV29「塔外」的通行。
  - `XDB.img_path("characters", "$santa_walk")` 分流至 `XXmasLobby.character_path`（仅西游档生效，天启篇返回 `""`）；圣诞老人事件（EV85）改由原生 `MVEvent` 渲染 3×4 行走图并在对话时朝向玩家，避免重复绘制。
- 试炼战斗图（`modes/xiyou/core/xmas_trial.gd`、`modes/xiyou/core/xdb.gd`）：
  - `XXmasTrial.ART` 改为 T805 正式文件名：树根与树顶首领共用 `battle_winter_maw_tree`（368×408），冻枝用 `battle_winter_maw_frozen_branch`（168×216）。
  - `XDB.img_path("sv_enemies", name)` 新增 `XXmasTrial.battler_path(name)` 分流（守 `on()` 与 `XXmas.db_xiyou_allowed()`，天启篇零影响）。
- 装备／坐骑／成就／称号图标路由（`modes/xiyou/core/xmas_gear.gd`、`modes/xiyou/core/xmas_shop.gd`、`modes/xiyou/ui/xui.gd`、`modes/xiyou/ui/item_status_painter.gd`）：
  - `XXmasGear.USE_ART_ICONS` 置 `true`，13 件装备与 5 个坐骑的 `DEFS.art` 对齐 T805 全部 18 张 32×32 PNG；`XXmasGear.finalize` 兜底保留圣诞图标号，防止带 `prefixSuffixReplaceIcon` 的随机词缀把圣诞图标改回旧 IconSet。
  - `XXmasGear` 新增 `EXTRA_ICON_FILES`、`is_icon`、`icon_path`、`icon_texture(index, size := 32)`，统一覆盖 350000～350099 号段：18 件装备／坐骑（350001～350041）、4 个称号专图（350081～350084，128×128 最近邻缩至 32×32）与 9 项成就（350071～350079，4 项称号成就用对应称号专图，其余 5 项复用同主题 T805 图标）。
  - `XUI.icon_texture` 与 `XItemStatusPainter.large_icon` 接入 `XXmasGear.is_icon` 分流；同步对齐 `XXmasShop.SHOP_ITEMS`／`SPECIAL_GEAR_META` 的 `art` 文件名与 `_fallback_template` 的 `iconIndex`。
- 不改玩法与数值、不改玩家可见文案，天启篇零改动。
- 玩家可见：西游档圣诞活动大厅的诡异圣诞树、残树、圣诞老人，试炼战斗中的噬冬古树与冻枝，以及全部圣诞装备、坐骑、成就与称号图标全部换上正式美术。

## 交接板

- 下一步：T807 可并入圣诞合批分支；如 T805 后续补画 9 张独立成就图标，仅需替换 `XXmasGear.EXTRA_ICON_FILES` 对应文件名即可无痛生效。
- 用户试玩说明：西游档在活动期进方桌大厅西侧冰区可见诡异圣诞树与圣诞老人，活动后变为枯萎残树；进树顶／树根试炼可见噬冬古树与冻枝战斗图；背包／装备详情与头顶称号牌均显示正式圣诞图标。
- 需要用户决定：无。

## 进度账

- 西游档圣诞活动美术接线（T807）：0% → 100%，T805 全部 27 张 PNG 全部路由到位并完成实机截图与专项验证。

## 可优化（流程／工具／效率）

- 无。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDB.img_path`（在 `characters` 增加 `XXmasLobby.character_path`，在 `sv_enemies` 增加 `XXmasTrial.battler_path`） | 非测试 71 处（`git grep -nE '[^[:alnum:]_]img_path[[:space:]]*\(' -- '*.gd' \| grep -v '/tests/'`） | 调用方 71 处逐处结论：签名与返回值不变；两处分流只匹配圣诞专用文件名（`$santa_walk`、`battle_winter_maw_tree`、`battle_winter_maw_frozen_branch`）且均守 `XXmas.db_xiyou_allowed()`，其余 71 处非圣诞与天启篇调用完全不受影响 |
| `XUI.icon_texture`（末尾 IconSet 之前增加 `XXmasGear.is_icon` 分流） | 非测试 15 处（`git grep -nE 'XUI\.icon_texture[[:space:]]*\(' -- '*.gd' \| grep -v '/tests/'`） | 调用方 15 处逐处结论：签名与返回类型（`AtlasTexture` 32×32）不变；仅拦截 `350000～350099` 圣诞号段（该段原落入不存在的 IconSet_219 返回 null），15 处既有调用行为不变 |
| `XItemStatusPainter.large_icon`（增加 `XXmasGear.is_icon` 128px 最近邻分流） | 非测试 2 处（`git grep -nE '[^[:alnum:]_]large_icon[[:space:]]*\(' -- '*.gd' \| grep -v '/tests/'`） | 调用方 2 处逐处结论：仅在圣诞图标号段命中，返回 128×128 最近邻缩放 `AtlasTexture`，装备详情页大图标保持像素锐利，其余号段走原路径 |
| `XXmasGear.USE_ART_ICONS`（`false` → `true`）与 `XXmasGear.finalize`（落定前保圣诞图标号） | 非测试各 3 处（`git grep -nE 'USE_ART_ICONS' -- '*.gd' \| grep -v '/tests/'`；`xmas_gear.gd` 内部） | 调用方 3 处逐处结论：置 `true` 后 18 件圣诞底件 `iconIndex` 切至 `350001～350041`，置 `false` 可一键回退模板占位图标；`finalize` 仅在 `USE_ART_ICONS` 开启时恢复圣诞图标号，不动词缀与数值 |
| `XXmasTrial.battler_path`（补 `on()` 与 `XXmas.db_xiyou_allowed()` 档身份守卫） | 非测试 1 处（`xdb.gd`） | 调用方 1 处逐处结论：由 `XDB.img_path("sv_enemies", ...)` 唯一调用，非西游档与关开关时返回 `""`，确保天启篇零串档 |

## 验证

- 专项测试（`并行测试.py --jobs 2 --full`，Godot 最多 2 个）：
  - `xiyou_xmas_art.tscn`：15/15 通过（断言 27/27 PNG 全部路由且加载非空贴图、四阶摆位锚点与西门 EV29 通行、试炼外观加载、18 件装备／坐骑 32px＋128px 图标、4 称号＋9 成就图标、天启篇零影响，0 泄漏）。
  - `xiyou_xmas_lobby.tscn`：147/147 通过。
  - `xiyou_xmas_trial.tscn`：72/72 通过。
  - `xiyou_xmas_gear.tscn`：76/76 通过。
  - `xiyou_xmas_achievements.tscn`：81/81 通过。
  - `xiyou_lobby_stage4_transform.tscn`：95/95 通过。
- `语法检查.py`：1474 个 .gd，0 个问题。
- `发行空壳.py check`：117 个脚本，1285 个函数都有，退出 0。
- `工具回归.py`：25/25 通过，退出 0。
- 没跑云端：按 T807 派单要求「不起云端」，本机已完成全部指定专项与实机截图验证。
- 实机截图（均以 `--audio-driver Dummy` 图形模式实跑并已提交进分支，位于 `03_再刷重制_Godot/04_验证/本地结果/T807/`）：
  - [01_lobby_active_stage4.png](../../03_再刷重制_Godot/04_验证/本地结果/T807/01_lobby_active_stage4.png)：四阶大厅活动中（2026-12-24），西侧冰区诡异圣诞树＋圣诞老人行走图。
  - [02_lobby_ended_stage4.png](../../03_再刷重制_Godot/04_验证/本地结果/T807/02_lobby_ended_stage4.png)：四阶大厅活动后（2027-01-06），同锚点枯萎残树。
  - [03_trial_battle.png](../../03_再刷重制_Godot/04_验证/本地结果/T807/03_trial_battle.png)：树顶特殊挑战战斗，噬冬古树＋冻枝同框实机画面。
  - [04_bag_gear_detail.png](../../03_再刷重制_Godot/04_验证/本地结果/T807/04_bag_gear_detail.png)：背包装备详情页，128px 放大圣诞坐骑图标与 32px 圣诞装备／坐骑／红袜列表图标。
  - [05_designation_plate.png](../../03_再刷重制_Godot/04_验证/本地结果/T807/05_designation_plate.png)：玩家头顶「守岁人」实机称号牌与全部 4 个圣诞称号图标实测对照。

## 本分支提交

- `12443d4da` T807 接入西游档圣诞活动 27 张正式美术（大厅树与残树西侧冰区摆位、圣诞老人行走图、噬冬古树与冻枝战斗图、装备／坐骑／成就／称号图标路由）＋专项测试与实机截图
- `1e5886800` T807 交付单
- （R1 返修提交）

## R1 返修

针对小o 复核 `T807_复核.md` 唯一一条 **P2（圣诞树和残树盖住原有西墙 NPC）** 窄修：

- **修法与取舍**：
  1. 先按优先级①在原锚点 `(216, 808)` 将 `_tree_node` 压到角色层下方（`TREE_Z_INDEX = -2`）并实机出图目检：三名 NPC 虽不被盖住，但残树桩与活树主干正落在绪绪 `(4, 15)` 脚下，视觉上出现「绪绪站在残树桩正中、西墙一列 NPC 嵌在树干中轴线上」的违和观感。
  2. 按优先级②在保持西侧冰区、且保留 `TREE_Z_INDEX = -2`（确保所有 NPC 与通行玩家在任何格均绘制在树与残树前方）的前提下，将树与残树**小幅右移 2 格（`dx = +96 px`，`y` 不变）**：
     - 共用树根锚点：`(216, 808)` → **`(312, 808)`**
     - 活树贴图左上角（336×816）：`(48, -4)` → **`(144, -4)`**（树顶睁眼之星同步避开左上角挂机按钮）
     - 残树贴图左上角（240×192）：`(96, 621)` → **`(192, 621)`**（与仓库管理员／人族首领／绪绪真实站立帧逐像素重叠为 **0**，绪绪彻底离开残树桩）
     - 树底座交互格：`TREE_CELL=(6,15)`、`TREE_CELL_R=(7,15)`（原 `(5,15)`、`(6,15)`）；`SANTA_CELL=(8,16)`、`NOTICE_CELL=(7,17)` 不变。四格均在四阶实心底图支撑率 ≥99%、异化中心 `(14,19)` 6 格圈外，不进漩涡、不碰中央楼梯、不挡西门 EV29 `(3,16)` 通道，且完整恢复绪绪东侧 `(5,15)` 在内的全部 3 个相邻互动格。
- **新增专项断言**（`tests/xiyou_xmas_art.gd`，15/15 → **26/26**）：
  - 在活动中（2026-12-24）与活动后（2027-01-06）两态分别校验：仓库管理员（EV8，`(4,9)`）、人族首领（EV54，`(4,11)`）、绪绪（EV56，`(4,15)`）三名 NPC 均可见且贴图非空；树有效 `z_index = -2` 严格低于三名 NPC 与玩家；残树与三名 NPC 真实站立帧逐像素重叠为 0；三名 NPC 及树／残树底座均可触发真实对话；绪绪北／东／南三格与西门 EV29 通路 `(6,16)->(5,16)->(4,16)->(3,16)` 全部畅通。
- **重截大厅两态标注图**（已更新至 `03_再刷重制_Godot/04_验证/本地结果/T807/`，清除成就弹窗并以彩色外框＋标签标出仓库管理员 EV8、人族首领 EV54、绪绪 EV56）：
  - [01_lobby_active_stage4.png](../../03_再刷重制_Godot/04_验证/本地结果/T807/01_lobby_active_stage4.png)
  - [02_lobby_ended_stage4.png](../../03_再刷重制_Godot/04_验证/本地结果/T807/02_lobby_ended_stage4.png)
- **R1 本机验证**（Godot 最多 2 进程，`--jobs 2 --full`，未起云端）：
  - `xiyou_xmas_art.tscn`：**26/26** 通过
  - `xiyou_xmas_lobby.tscn`：**147/147** 通过
  - `xiyou_lobby_stage4_transform.tscn`：**95/95** 通过
  - `语法检查.py`：1474 个 `.gd`，0 个问题
  - `发行空壳.py check`：117 个脚本，1285 个函数都有，退出 0
  - `工具回归.py`：25/25 全部通过，退出 0
