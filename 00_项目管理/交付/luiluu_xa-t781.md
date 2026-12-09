# 交付：luiluu/xa-t781

- 车道／工作者：小A（Gemini 4 Neon＋high，luiluu/xa-t781）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T781 西游档异化怪血条下方状态说明与开战效果补句（dev.待定）

- 依据：Kyo 12-09 事项 155（把异化状态写到血条下方，效果文字写清楚，玩家不用猜）。
- 玩家可见：战斗中遇到异化怪时，首领顶部血条下方与普通敌人血条下方都会直接显示异化状态与清晰效果说明（含丧钟实时剩余回合），点击或悬停（含手机触屏）可展开完整机制说明；开战战斗文字同步补上一句效果说明。
- 改动摘要：
  1. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/rift_alien.gd`：新增可回退开关 `XRiftAlien.BAR_STATUS`（默认 `true`），新增 `short_label`、`effect_text`、`bar_tag`、`bar_line`、`detail_lines`、`enemy_status`；所有数值实时从 `rift_alien.json` 与当前异化级读取、不写死；`apply()` 开战日志在原句后补发一条效果说明；战斗数值与随机流逻辑零改动；天启篇存档在 `enemy_status()` 中直接返回空。
  2. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/rift_alien_status_ui.gd`（及 `.gd.uid`）：新增只读 UI 组件 `XRiftAlienStatusUI`，提供血条下方异化状态栏自适应排版（避头中文标点、最多 2 行、极窄空间保底完整显示短标签＋省略号）与 `DetailCard` 完整说明浮卡（支持鼠标悬停预览、鼠标左键／手机触屏点按开关与 `Esc` 关闭，自动避让屏幕边缘）。
  3. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/boss_hp_bar.gd` 与 `boss_status_panel.gd`：首领顶部血条固定框正下方挂载 `alien_box`（与 507px 框等宽，随血条淡入淡出同步），无异化或天启篇隐藏且高度返回 0；`XBossStatusPanel` 通过 `top_offset_source` 自动下移让出异化状态条高度，避免遮挡，未异化首领位置保持 `(105, 131.5)` 不变。
  4. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_scene.gd`：普通异化怪（非当前顶部首领血条显示目标）血条常显并在血条下方绘制异化状态栏（左右边界钳制、避让行动条），接入共享 `alien_detail` 浮卡的悬停／点击／手机触屏交互；没异化的怪不显示；天启篇零变化。
  5. `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t781_alien_bar.gd`（及 `.tscn`、`.gd.uid`）：新增专项测试，覆盖 4 种 × 3 级文案与 json／真实结算一致性、动态改 json 防写死、禁用词扫描、窄屏短标签保底、开战日志与 `BAR_STATUS` 回退开关、首领血条 12 组实机渲染＋状态面板零遮挡＋触屏展开、普通敌人常显与展开、未异化对照及天启篇零变化。

### 西游档异化怪 4 种 × 3 级真实效果核对表（来源：`modes/xiyou/core/rift_alien.gd`＋`modes/xiyou/rift_alien.json`）

| 种类 | 级 | 基础生命倍率（`ti.hp`） | 种类参数与实际结算（触发时机／叠层上限／生效对象／倒下后） | 血条下方文案（动态读表） |
| --- | --- | --- | --- | --- |
| 战狂（`berserk`） | 侵染（idx 0） | ×1.25 | 开战 `apply`：自身 8 项基础属性 ×1.5，再对最大生命叠乘 ×1.25 → **生命合计 ×1.875**；对自身生效 | `侵染·战狂：全属性×1.5，生命合计×1.875` |
| 战狂（`berserk`） | 蚀骨（idx 1） | ×1.5 | 开战 `apply`：自身 8 项基础属性 ×2，再对最大生命叠乘 ×1.5 → **生命合计 ×3**；对自身生效 | `蚀骨·战狂：全属性×2，生命合计×3` |
| 战狂（`berserk`） | 化形（idx 2） | ×2 | 开战 `apply`：自身 8 项基础属性 ×3，生命叠乘 → **生命合计 ×6**；`hp_damage`：每次受到 >0 生命伤害且存活时，自身基础物攻（param 2）永久 +5%，无叠层上限 | `化形·战狂：全属性×3，生命合计×6，每次受伤物攻+5%` |
| 荒年者（`lean`） | 侵染（idx 0） | ×1.25 | 在场光环（`gain`／`regen`）：存活期间，我方全体生命与法力回复（含回合末再生）减少 20%（向下取整，不影响 TP 与敌人）；倒下即解除 | `侵染·荒年者：生命×1.25，在场时我方生命/法力回复-20%` |
| 荒年者（`lean`） | 蚀骨（idx 1） | ×1.5 | 在场光环（`gain`／`regen`）：存活期间，我方全体生命与法力回复（含回合末再生）减少 30%；倒下即解除 | `蚀骨·荒年者：生命×1.5，在场时我方生命/法力回复-30%` |
| 荒年者（`lean`） | 化形（idx 2） | ×2 | 在场光环（`gain`／`regen`）：存活期间，我方全体生命与法力回复减少 50%，且回合末生命与法力再生失效（降为 0）；倒下即解除 | `化形·荒年者：生命×2，在场时我方生命/法力回复-50%且再生失效` |
| 毒腺（`gland`） | 侵染（idx 0） | ×1.25 | 命中 `hp_damage`：存活时造成 >0 伤害对我方附加中毒，持续 3 回合、限 1 层（重复命中刷新）；`end_turn` 每回合末扣目标 3% 最大生命（可致死） | `侵染·毒腺：生命×1.25，命中挂毒 3 回合，回合末扣 3% 最大生命（限 1 层）` |
| 毒腺（`gland`） | 蚀骨（idx 1） | ×1.5 | 命中 `hp_damage`：持续 3 回合、限 1 层（重复命中刷新）；`end_turn` 每回合末扣目标 5% 最大生命（毒腺倒下后已挂中毒按侵染档 3% 走完剩余回合） | `蚀骨·毒腺：生命×1.5，命中挂毒 3 回合，回合末扣 5% 最大生命（限 1 层）` |
| 毒腺（`gland`） | 化形（idx 2） | ×2 | 命中 `hp_damage`：每层持续 3 回合、最多叠 3 层（叠满刷新最快到期层）；`end_turn` 每回合末每层扣目标 8% 最大生命（毒腺倒下后按 3% 走完） | `化形·毒腺：生命×2，命中挂毒 3 回合，回合末每层扣 8% 最大生命（最多 3 层）` |
| 丧钟（`knell`） | 侵染（idx 0） | ×1.25 | `end_turn`：存活时每回合末倒数，每 5 回合末触发并重置，令我方当前生命比例最低的 1 人倒下（即死免疫可挡） | `侵染·丧钟（剩 N 回合）：生命×1.25，每 5 回合末令生命比例最低我方倒下（即死免疫可挡）` |
| 丧钟（`knell`） | 蚀骨（idx 1） | ×1.5 | `end_turn`：存活时每 3 回合末触发并重置，令我方当前生命比例最低的 1 人倒下（即死免疫可挡） | `蚀骨·丧钟（剩 N 回合）：生命×1.5，每 3 回合末令生命比例最低我方倒下（即死免疫可挡）` |
| 丧钟（`knell`） | 化形（idx 2） | ×2 | `end_turn`：存活时每 2 回合末触发并重置，令我方当前生命比例最低的 1 人倒下（无视即死免疫，清不死与护盾），其余存活我方各再损 20% 最大生命（最低留 1 点） | `化形·丧钟（剩 N 回合）：生命×2，每 2 回合末令生命比例最低我方倒下（无视即死免疫），余众损 20% 生命` |

### 验证记录

- 本机专项与回归（全部 `--audio-driver Dummy` 前台串行）：
  - `tests/xiyou_t781_alien_bar.tscn`：74/74 通过
  - `tests/xiyou_rift_alien.tscn`：150/150 通过
  - `tests/xiyou_boss_hp_bar.tscn`：109/109 通过
  - `tests/xiyou_boss_status.tscn`：46/46 通过
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（102 个脚本，1087 个函数都有）
  - `03_再刷重制_Godot/07_开发环境/语法检查.py`：退出码 0（1388 个 .gd，0 个问题）
- 云端 `--affected` 选测：
  - Run 链接：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48261796215
  - 结论：通过（提交 `d835f0897e`，基准 `cb254c2cce`，311 个场景分 9 片全部通过；偶发 `xiyou_star_warehouse.tscn` 并行失败后单跑通过）。
- 实机截图（17 张，已全部提交入仓，MD5 均唯一）：
  - 首领 4 种 × 3 级（12 张）：
    - `00_项目管理/归档/交付截图/T781/boss_berserk_qinran.png`
    - `00_项目管理/归档/交付截图/T781/boss_berserk_shigu.png`
    - `00_项目管理/归档/交付截图/T781/boss_berserk_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/boss_lean_qinran.png`
    - `00_项目管理/归档/交付截图/T781/boss_lean_shigu.png`
    - `00_项目管理/归档/交付截图/T781/boss_lean_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/boss_gland_qinran.png`
    - `00_项目管理/归档/交付截图/T781/boss_gland_shigu.png`
    - `00_项目管理/归档/交付截图/T781/boss_gland_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/boss_knell_qinran.png`
    - `00_项目管理/归档/交付截图/T781/boss_knell_shigu.png`
    - `00_项目管理/归档/交付截图/T781/boss_knell_huaxing.png`
  - 首领触屏点按展开完整说明：`00_项目管理/归档/交付截图/T781/boss_knell_huaxing_detail.png`
  - 普通敌人血条下方常显与触屏点按展开：`00_项目管理/归档/交付截图/T781/enemy_normal_gland_huaxing.png`、`00_项目管理/归档/交付截图/T781/enemy_normal_gland_huaxing_detail.png`
  - 未异化对照与天启篇零变化：`00_项目管理/归档/交付截图/T781/normal_no_alien.png`、`00_项目管理/归档/交付截图/T781/tianqi_zero_diff.png`

## 交接板

- 下一步：小o 代码复核、小A·文字审复核本单玩家可见文案，通过后总装合并进 `main`（合批跑云端 `--mode full`）并打入 0.05.02。
- 用户试玩说明：西游档战斗中遇到异化怪时，首领顶部血条与普通敌人血条下方都会直接显示异化状态与清晰效果说明（支持鼠标悬停与鼠标／手机触屏点按展开完整机制浮卡），开战战斗日志同步补一句效果说明；未异化怪与天启篇无变化。
- 需要用户决定：无。

## 进度账

- 西游档漩涡异化战斗可读性（T781）：新增血条下方异化状态栏、点按／悬停展开说明卡及开战日志效果补句，12 组效果与代码数值一致，测试与云端选测通过。

## 可优化（流程／工具／效率）

- 已做：`XRiftAlien.BAR_STATUS` 可回退开关（设为 `false` 即完全关闭血条下方状态栏、浮卡与开战效果补句，回到改前）；`XRiftAlienStatusUI.wrap_lines` 内置中文避头标点，防止标点落到行首。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XRiftAlien.apply` | 9 处（`git grep -nE '[^[:alnum:]_]apply[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/rift_alien.gd' '03_再刷重制_Godot/01_Godot工程/tests/*.gd'`） | 调用方 9 处逐处结论：仅在 `BAR_STATUS == true` 时于原开战日志句后追加一条 `%s效果：%s。`，原句格式、随机流与属性结算零改动；`xiyou_rift_alien.tscn` 150/150 与 `xiyou_t781_alien_bar.tscn` 74/74 全过。 |
| `XBossHpBar._build` / `XBossHpBar.step` | 14 处（`git grep -nE '[^[:alnum:]_](_build\|step)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/boss_hp_bar.gd' '03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/skin/skin_boss_arc.gd' '03_再刷重制_Godot/01_Godot工程/tests/xiyou_boss_hp_bar.gd'`） | 调用方 14 处逐处结论：新增子节点 `alien_box` 默认隐藏，仅西游档异化首领显示；子类 `XSkinBossArc` 在天启篇 `enemy_status()` 恒空保持隐藏；`xiyou_boss_hp_bar.tscn` 109/109 全过。 |
| `XBossStatusPanel._layout` | 4 处（`git grep -nE '[^[:alnum:]_]_layout[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/boss_status_panel.gd' '03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/skin/skin_boss_status.gd'`） | 调用方 4 处逐处结论：`top_offset_source` 未绑定或上方无异化条时偏移恒为 `0.0`，折叠栏位置保持 `(105, 131.5)` 不变；子类 `XSkinBossStatus._layout` 独立覆写不受影响；`xiyou_boss_status.tscn` 46/46 全过。 |
| `XBattleScene._paint_enemy` / `_build_ui` / `_gui_input` / `_hide_field_ui_for_result` | 112 处（`git grep -nE '[^[:alnum:]_](_paint_enemy\|_build_ui\|_gui_input\|_hide_field_ui_for_result)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_scene.gd' '03_再刷重制_Godot/01_Godot工程/tests/*.gd'`） | 调用方 112 处逐处结论：非异化怪与天启篇下 `_enemy_has_own_alien_bar()` 恒为 `false`、`alien_rect` 为空，原有血条显隐、选目标点击与结算隐藏逻辑零变化；311 场景云端选测全过。 |
| `XRiftAlien.BAR_STATUS`（新增开关） | 3 处（`git grep -n 'BAR_STATUS' -- '03_再刷重制_Godot/01_Godot工程/*.gd'`） | 调用方 3 处逐处结论：默认 `true`，设 `false` 回退到改前无血条下状态条、无开战效果补句；已在 `tests/xiyou_t781_alien_bar.gd` 覆盖开关真假双支。 |

## 本分支提交

- `d835f0897` T781：西游档异化怪血条下方状态说明、开战效果补句与 4×3 专项截图
- （本交付单提交紧随其后）
