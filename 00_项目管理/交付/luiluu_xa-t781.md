# 交付：luiluu/xa-t781

- 车道／工作者：小A（Gemini 4 Neon＋high，luiluu/xa-t781，含返修 R1）
- 状态：可合并

## 变更记录草稿

## 2026-12-09 【小A·未经审查】T781 西游档异化怪血条下方状态说明与开战效果补句（含 R1 返修）（dev.待定）

- 依据：Kyo 12-09 事项 155（把异化状态写到血条下方，效果文字写清楚，玩家不用猜）；返修 R1 依据小o 核查报告（`协作交接/核查报告/T781_小o核查报告.md`）与小A·文字审（`协作交接/核查报告/T781_小A文字审.md`）。
- 玩家可见：战斗中遇到异化怪时，首领顶部血条下方与普通敌人血条下方都会直接显示异化状态与清晰效果说明（含丧钟实时剩余回合），点击或悬停（含手机触屏防重，点一下展开不闪关）可展开完整机制说明；开战战斗文字同步补上一句效果说明。
- 改动摘要：
  1. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/rift_alien.gd`：新增可回退开关 `XRiftAlien.BAR_STATUS`（默认 `true`），新增 `short_label`、`effect_text`、`bar_tag`、`bar_line`、`detail_lines`、`enemy_status`；所有数值实时从 `rift_alien.json` 与当前异化级读取、不写死；`apply()` 开战日志在原句后补发一条效果说明；战斗数值与随机流逻辑零改动；天启篇存档在 `enemy_status()` 中直接返回空。R1 按小A·文字审落定 5 处 P2＋P3-1 润色（荒年者全角 `／` 与真减号 `−`、化形战狂 `+` 空格与括号收属、毒腺「致毒」与层数前移「限 N 层」、丧钟去「余众」并补「最大生命」与侵染／蚀骨详情卡「无视不死与护盾」、荒年者／毒腺详情卡消主语歧义）。
  2. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/rift_alien_status_ui.gd`（及 `.gd.uid`）：新增只读 UI 组件 `XRiftAlienStatusUI`，提供血条下方异化状态栏自适应排版（避头标点＋避尾左括号、`−` 真减号不断行、最多 2 行、极窄空间保底完整显示短标签＋省略号）与 `DetailCard` 完整说明浮卡（支持鼠标悬停预览、桌面鼠标左键／手机触屏点按开关与 `Esc` 关闭，自动避让屏幕边缘）。R1 新增 `is_tap_press()`、`is_emulated_mouse_press()` 与 `DetailCard.mark_touch_handled()/touch_handled_recently()`，手机端同一次点按只认 `ScreenTouch`（并配合 `XKeyMap.first_press`），吞掉 `emulate_mouse_from_touch` 模拟出的鼠标左键防展开即收起及防穿透。
  3. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/boss_hp_bar.gd` 与 `boss_status_panel.gd`：首领顶部血条固定框正下方挂载 `alien_box`（与 507px 框等宽，随血条淡入淡出同步），无异化或天启篇隐藏且高度返回 0；`_on_alien_input` R1 接入触屏防重；`XBossStatusPanel` 通过 `top_offset_source` 自动下移让出异化状态条高度，避免遮挡，未异化首领位置保持 `(105, 131.5)` 不变。
  4. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_scene.gd`：普通异化怪（非当前顶部首领血条显示目标）血条常显并在血条下方绘制异化状态栏（左右边界钳制、避让行动条），接入共享 `alien_detail` 浮卡的悬停／点击／手机触屏交互；R1 在 `_gui_input` 接入触屏防重，吞掉同帧模拟鼠标左键防闪关及关闭后防穿透；没异化的怪不显示；天启篇零变化。
  5. `03_再刷重制_Godot/01_Godot工程/tests/xiyou_t781_alien_bar.gd`（及 `.tscn`、`.gd.uid`）：新增专项测试，覆盖 4 种 × 3 级文案与 json／真实结算一致性、动态改 json 防写死、禁用词扫描、窄屏短标签保底、毒腺无孤字折行、真减号不断行、开战日志与 `BAR_STATUS` 回退开关、首领血条 12 组实机渲染＋状态面板零遮挡＋同帧 `ScreenTouch`＋模拟鼠标左键防重与桌面鼠标回归、普通敌人常显与双事件防重／关闭防重开、未异化对照及天启篇零变化；R1 改为 `shot()` 仅失败时记错、不计入 `checks`，确保无头与窗口模式用例数完全一致（64/64）。

### 返修 R1 逐条核销表

#### A. 小o 代码核查报告（`T781_小o核查报告.md`）

| 编号／级别 | 问题 | 处理结论与验证 |
| --- | --- | --- |
| 1（P1） | 手机点一下触发 `ScreenTouch`＋模拟鼠标左键（`device == DEVICE_ID_EMULATION`）两次，展开即收起 | **已修**：`XRiftAlienStatusUI` 新增 `is_tap_press()`（只认 `ScreenTouch` 与桌面真鼠标 `device != DEVICE_ID_EMULATION`）与 `is_emulated_mouse_press()`；`boss_hp._on_alien_input`、`battle_scene._gui_input`、`DetailCard._gui_input` 统一对模拟鼠标左键调用 `accept_event()` 吞掉（并在 `ScreenTouch` 侧叠加 `XKeyMap.first_press` 与 `touch_handled_recently()` 防重／防关闭穿透）。专项 `xiyou_t781_alien_bar` 补齐首领与普通敌人两处「同帧先发 `ScreenTouch` 再发模拟鼠标左键」保持展开断言、关闭浮卡同帧模拟鼠标不重开断言，以及桌面真鼠标 `device == 0` 开关断言，均通过。 |
| 2（P2） | `xiyou_boss_status` 的 `hidden_when_dead` 间歇失败（小o 本机 3 跑 2 败） | **已核实为改前基线原有不稳（非 T781 引入）**：在同一机器同条件串行各跑 10 次（`--headless --audio-driver Dummy`）：改前基线 `a3b10d632` 通过 **7/10**（第 6、8、10 次均挂在 `FAIL hidden_when_dead`），本分支 `luiluu/xa-t781` 通过 **9/10**（第 4 次挂在 `FAIL hidden_when_dead`）。本单未改 `xiyou_boss_status.gd`。 |
| 3（P2） | 测试数对不上：初版交付单写 `xiyou_t781_alien_bar` 74/74，小o 本机跑 57/57 | **已查清并统一**：差的 17 项是窗口截图模式（`-- --out=<目录>`）下 `shot()` 内部对 17 张 PNG 保存各调用了一次 `check("shot_" + name, ...)`（57 + 17 = 74）；无头模式跳过截图早退，因此报 57/57，功能断言 0 项被跳过。R1 已改为 `shot()` 仅在保存失败时记入 `failures`、成功时不增加 `checks`，并补入 7 项新断言（触屏防重＋桌面鼠标＋防孤字／不断行＋侵染丧钟详情），现无头与窗口实跑均稳定报 **64/64**。 |
| 4（P3） | 战狂生命叠乘到 ×6（原设计或 bug） | **不改**（按派单，由 cc 另问 Kyo；文案继续按现行结算如实呈现）。 |

#### B. 小A·文字审报告（`T781_小A文字审.md`，5 处 P2＋2 处 P3）

| 编号／级别 | 问题 | 处理结论 | 改前／改后截图对照 |
| --- | --- | --- | --- |
| P2-1 | 荒年者半角 `/` 与 `-` 缺空格、化形 `-50%且再生失效` 粘连、化形战狂 `+` 前缺空格 | **已修**：荒年者改为 `生命／法力回复 −%s` 与 `，回合末再生失效`；化形战狂血条与详情改为 `+%s` 前加半角空格；`XRiftAlienStatusUI._is_ascii_word` 加入真减号 `−`（U+2212）防折行拆断，并新增 `wrap_keeps_true_minus_intact` 断言。 | 改前 `00_项目管理/归档/交付截图/T781/r1_before/boss_lean_huaxing.png`、`00_项目管理/归档/交付截图/T781/r1_before/boss_berserk_huaxing.png` → 改后 `00_项目管理/归档/交付截图/T781/boss_lean_huaxing.png`、`00_项目管理/归档/交付截图/T781/boss_berserk_huaxing.png` |
| P2-2 | 化形丧钟「余众」偏文言且漏「最大生命」，三档「令生命比例最低我方倒下」语序偏硬 | **已修**：三档统一为 `令我方生命比例最低者倒下`，化形后半句改为 `其余我方损 %s 最大生命`。另补 `NO_LINE_END` 避尾左括号，消除 `侵染·丧钟` 首行末尾孤立 `（`。 | 改前 `00_项目管理/归档/交付截图/T781/r1_before/boss_knell_huaxing.png`、`00_项目管理/归档/交付截图/T781/r1_before/boss_knell_qinran.png` → 改后 `00_项目管理/归档/交付截图/T781/boss_knell_huaxing.png`、`00_项目管理/归档/交付截图/T781/boss_knell_qinran.png` |
| P2-3 | 侵染／蚀骨·丧钟详情卡漏写「无视不死与护盾」，与 `_kill()` 实效口径不对称 | **已修**：改为 `（即死免疫可挡，无视不死与护盾）`，并新增 `00_项目管理/归档/交付截图/T781/boss_knell_qinran_detail.png` 实机截图校验。 | 改后新增 `00_项目管理/归档/交付截图/T781/boss_knell_qinran_detail.png` |
| P2-4 | 化形·毒腺 507px 实机把 `（最多 3 层）` 劈成两行、「挂毒」偏口语、层数词不统一 | **已修**：改为 `命中致毒 %d 回合（限 %d 层），回合末每层扣 %s 最大生命`（侵染／蚀骨为 `限 1 层`），507px 首领血条已整句单行显示、零孤字折行，新增 `boss_gland_no_orphan_wrap` 断言。 | 改前 `00_项目管理/归档/交付截图/T781/r1_before/boss_gland_huaxing.png` → 改后 `00_项目管理/归档/交付截图/T781/boss_gland_huaxing.png` |
| P2-5 | 战狂「生命合计」未用括号收属；毒腺／荒年者详情卡「自身倒下后／倒下后」主语歧义 | **已修**：战狂改为 `全属性×%s（生命合计×%s）`；荒年者详情改为 `荒年者倒下后解除`；毒腺详情改为 `毒腺倒下后剩余层数／剩余回合按 %s 结算`。 | 改前 `00_项目管理/归档/交付截图/T781/r1_before/boss_berserk_huaxing.png`、`00_项目管理/归档/交付截图/T781/r1_before/enemy_normal_gland_huaxing_detail.png` → 改后 `00_项目管理/归档/交付截图/T781/boss_berserk_huaxing.png`、`00_项目管理/归档/交付截图/T781/enemy_normal_gland_huaxing_detail.png` |
| P3-1（可选） | 毒腺详情卡「造成生命伤害附加中毒」语流略紧 | **已顺手采纳**：改为 `存活时造成生命伤害时，对目标附加中毒，……`。 | 改前 `00_项目管理/归档/交付截图/T781/r1_before/enemy_normal_gland_huaxing_detail.png` → 改后 `00_项目管理/归档/交付截图/T781/enemy_normal_gland_huaxing_detail.png` |
| P3-2（可选） | 「法力」vs「魔法／MP」术语全站统一 | **暂不改**（按文字审建议保持与异化工坊一致，留待全站统一术语时一并处理）。 | — |

### 西游档异化怪 4 种 × 3 级真实效果核对表（R1 终稿，来源：`modes/xiyou/core/rift_alien.gd`＋`modes/xiyou/rift_alien.json`）

| 种类 | 级 | 基础生命倍率（`ti.hp`） | 种类参数与实际结算（触发时机／叠层上限／生效对象／倒下后） | 血条下方文案（动态读表，开战补句复用） |
| --- | --- | --- | --- | --- |
| 战狂（`berserk`） | 侵染（idx 0） | ×1.25 | 开战 `apply`：自身 8 项基础属性 ×1.5，再对最大生命叠乘 ×1.25 → **生命合计 ×1.875**；对自身生效 | `侵染·战狂：全属性×1.5（生命合计×1.875）` |
| 战狂（`berserk`） | 蚀骨（idx 1） | ×1.5 | 开战 `apply`：自身 8 项基础属性 ×2，再对最大生命叠乘 ×1.5 → **生命合计 ×3**；对自身生效 | `蚀骨·战狂：全属性×2（生命合计×3）` |
| 战狂（`berserk`） | 化形（idx 2） | ×2 | 开战 `apply`：自身 8 项基础属性 ×3，生命叠乘 → **生命合计 ×6**；`hp_damage`：每次受到 >0 生命伤害且存活时，自身基础物攻（param 2）永久 +5%，无叠层上限 | `化形·战狂：全属性×3（生命合计×6），每次受伤物攻 +5%` |
| 荒年者（`lean`） | 侵染（idx 0） | ×1.25 | 在场光环（`gain`／`regen`）：存活期间，我方全体生命与法力回复（含回合末再生）减少 20%（向下取整，不影响 TP 与敌人）；荒年者倒下即解除 | `侵染·荒年者：生命×1.25，在场时我方生命／法力回复 −20%` |
| 荒年者（`lean`） | 蚀骨（idx 1） | ×1.5 | 在场光环（`gain`／`regen`）：存活期间，我方全体生命与法力回复（含回合末再生）减少 30%；荒年者倒下即解除 | `蚀骨·荒年者：生命×1.5，在场时我方生命／法力回复 −30%` |
| 荒年者（`lean`） | 化形（idx 2） | ×2 | 在场光环（`gain`／`regen`）：存活期间，我方全体生命与法力回复减少 50%，且回合末生命与法力再生失效（降为 0）；荒年者倒下即解除 | `化形·荒年者：生命×2，在场时我方生命／法力回复 −50%，回合末再生失效` |
| 毒腺（`gland`） | 侵染（idx 0） | ×1.25 | 命中 `hp_damage`：存活时造成 >0 伤害对我方附加中毒，持续 3 回合、限 1 层（重复命中刷新）；`end_turn` 每回合末扣目标 3% 最大生命（可致死） | `侵染·毒腺：生命×1.25，命中致毒 3 回合（限 1 层），回合末扣 3% 最大生命` |
| 毒腺（`gland`） | 蚀骨（idx 1） | ×1.5 | 命中 `hp_damage`：持续 3 回合、限 1 层（重复命中刷新）；`end_turn` 每回合末扣目标 5% 最大生命（毒腺倒下后已挂中毒按侵染档 3% 走完剩余回合） | `蚀骨·毒腺：生命×1.5，命中致毒 3 回合（限 1 层），回合末扣 5% 最大生命` |
| 毒腺（`gland`） | 化形（idx 2） | ×2 | 命中 `hp_damage`：每层持续 3 回合、最多叠 3 层（叠满刷新最快到期层）；`end_turn` 每回合末每层扣目标 8% 最大生命（毒腺倒下后按 3% 走完） | `化形·毒腺：生命×2，命中致毒 3 回合（限 3 层），回合末每层扣 8% 最大生命` |
| 丧钟（`knell`） | 侵染（idx 0） | ×1.25 | `end_turn`：存活时每回合末倒数，每 5 回合末触发并重置，令我方当前生命比例最低的 1 人倒下（即死免疫可挡，无视不死与护盾） | `侵染·丧钟（剩 N 回合）：生命×1.25，每 5 回合末令我方生命比例最低者倒下（即死免疫可挡）` |
| 丧钟（`knell`） | 蚀骨（idx 1） | ×1.5 | `end_turn`：存活时每回合末倒数，每 3 回合末触发并重置，令我方当前生命比例最低的 1 人倒下（即死免疫可挡，无视不死与护盾） | `蚀骨·丧钟（剩 N 回合）：生命×1.5，每 3 回合末令我方生命比例最低者倒下（即死免疫可挡）` |
| 丧钟（`knell`） | 化形（idx 2） | ×2 | `end_turn`：存活时每回合末倒数，每 2 回合末触发并重置，令我方当前生命比例最低的 1 人倒下（无视即死免疫、不死与护盾），其余存活我方各再损 20% 最大生命（最低留 1 点） | `化形·丧钟（剩 N 回合）：生命×2，每 2 回合末令我方生命比例最低者倒下（无视即死免疫），其余我方损 20% 最大生命` |

### 验证记录

- 本机专项与回归（全部 `--audio-driver Dummy` 前台串行，开前均核对 Godot 进程数 < 6）：
  - `tests/xiyou_t781_alien_bar.tscn`（无头）：**64/64 通过**
  - `tests/xiyou_t781_alien_bar.tscn`（窗口重拍截图 `-- --out=...`）：**64/64 通过**（与无头断言数完全一致）
  - `tests/xiyou_rift_alien.tscn`：**150/150 通过**
  - `tests/xiyou_boss_hp_bar.tscn`：**109/109 通过**
  - `tests/xiyou_boss_status.tscn` 10 次基线对照（针对 P2 `hidden_when_dead`）：
    - 改前基线 `a3b10d632`：**7/10 通过**（第 6、8、10 次失败于 `hidden_when_dead`）
    - 本分支 `luiluu/xa-t781`：**9/10 通过**（第 4 次失败于 `hidden_when_dead`）
    - 结论：改前基线原有帧时序不稳，非 T781 引入。
  - `03_再刷重制_Godot/07_开发环境/工具回归.py`：25/25 全部通过
  - `03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（102 个脚本，1087 个函数都有）
  - `03_再刷重制_Godot/07_开发环境/语法检查.py`：退出码 0（1388 个 .gd，0 个问题）
- 云端 `--affected` 选测：
  - R1 Run 链接：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48287998000
  - 结论：**通过**（提交 `acfb0b280b`，基准 `d9190b1594`，220 个场景分 9 片全部通过，最长一片 11.5 分钟）。
  - （初版 Run 链接：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/48261796215，提交 `d835f0897e`，311 场景全过。）
- 实机截图（均已提交入仓，18 张改后图 MD5 全部唯一＋6 张 R1 改前对照图）：
  - R1 改前对照（6 张）：
    - `00_项目管理/归档/交付截图/T781/r1_before/boss_berserk_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/r1_before/boss_lean_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/r1_before/boss_gland_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/r1_before/boss_knell_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/r1_before/boss_knell_qinran.png`
    - `00_项目管理/归档/交付截图/T781/r1_before/enemy_normal_gland_huaxing_detail.png`
  - R1 改后首领 4 种 × 3 级（12 张）：
    - `00_项目管理/归档/交付截图/T781/boss_berserk_qinran.png`、`00_项目管理/归档/交付截图/T781/boss_berserk_shigu.png`、`00_项目管理/归档/交付截图/T781/boss_berserk_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/boss_lean_qinran.png`、`00_项目管理/归档/交付截图/T781/boss_lean_shigu.png`、`00_项目管理/归档/交付截图/T781/boss_lean_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/boss_gland_qinran.png`、`00_项目管理/归档/交付截图/T781/boss_gland_shigu.png`、`00_项目管理/归档/交付截图/T781/boss_gland_huaxing.png`
    - `00_项目管理/归档/交付截图/T781/boss_knell_qinran.png`、`00_项目管理/归档/交付截图/T781/boss_knell_shigu.png`、`00_项目管理/归档/交付截图/T781/boss_knell_huaxing.png`
  - R1 改后首领展开详情卡（2 张）：`00_项目管理/归档/交付截图/T781/boss_knell_huaxing_detail.png`、`00_项目管理/归档/交付截图/T781/boss_knell_qinran_detail.png`（验证 P2-3「无视不死与护盾」与避尾左括号）
  - R1 改后普通敌人常显与展开详情卡（2 张）：`00_项目管理/归档/交付截图/T781/enemy_normal_gland_huaxing.png`、`00_项目管理/归档/交付截图/T781/enemy_normal_gland_huaxing_detail.png`
  - 未异化对照与天启篇零变化（2 张）：`00_项目管理/归档/交付截图/T781/normal_no_alien.png`、`00_项目管理/归档/交付截图/T781/tianqi_zero_diff.png`

## 交接板

- 下一步：小o 复核 R1 代码与触屏防重、小A·文字审复核 R1 改后文案与截图；换家复核通过后总装合并进 `main`（合批跑云端 `--mode full`）并打入 0.05.02。
- 用户试玩说明：西游档战斗中遇到异化怪时，首领顶部血条与普通敌人血条下方都会直接显示异化状态与清晰效果说明（支持鼠标悬停与桌面鼠标／手机触屏点按展开完整机制浮卡，手机点一下不再闪关），开战战斗日志同步补一句效果说明；未异化怪与天启篇无变化。
- 需要用户决定：无（战狂生命叠乘 P3 由 cc 另行确认，不阻塞本单）。

## 进度账

- 西游档漩涡异化战斗可读性（T781，含 R1 返修）：完成血条下方异化状态栏、点按／悬停展开说明卡、手机触屏防重、文字审 5 处 P2＋P3-1 润色与开战日志效果补句，本机专项与云端 `--affected` 全过。

## 可优化（流程／工具／效率）

- 已做：`XRiftAlien.BAR_STATUS` 可回退开关（设为 `false` 即完全关闭血条下方状态栏、浮卡与开战效果补句，回到改前）；`XRiftAlienStatusUI.wrap_lines` 内置中文避头标点与避尾左括号，并防 `−` 真减号拆行；`XRiftAlienStatusUI.is_tap_press` / `is_emulated_mouse_press` 统一治理 `emulate_mouse_from_touch` 双事件防重。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XRiftAlien.apply` | 30 处（`git grep -nE 'XRiftAlien\.apply\(|^[[:space:]]*static func apply\(' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 30 处逐处结论：仅在 `BAR_STATUS == true` 时于原开战日志句后追加一条 `%s效果：%s。`，原句格式、随机流与属性结算零改动；`xiyou_rift_alien.tscn` 150/150 与 `xiyou_t781_alien_bar.tscn` 64/64 全过。 |
| `XBossHpBar._build` / `XBossHpBar.step` | 19 处（`git grep -nE '[^[:alnum:]_](_build\|step)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/boss_hp_bar.gd' '03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/skin/skin_boss_arc.gd' '03_再刷重制_Godot/01_Godot工程/tests/xiyou_boss_hp_bar.gd'`） | 调用方 19 处逐处结论：新增子节点 `alien_box` 默认隐藏，仅西游档异化首领显示；`_on_alien_input` 已接触屏防重；子类 `XSkinBossArc` 在天启篇 `enemy_status()` 恒空保持隐藏；`xiyou_boss_hp_bar.tscn` 109/109 全过。 |
| `XBossStatusPanel._layout` | 5 处（`git grep -nE '[^[:alnum:]_]_layout[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/boss_status_panel.gd' '03_再刷重制_Godot/01_Godot工程/modes/xiyou/ui/skin/skin_boss_status.gd'`） | 调用方 5 处逐处结论：`top_offset_source` 未绑定或上方无异化条时偏移恒为 `0.0`，折叠栏位置保持 `(105, 131.5)` 不变；子类 `XSkinBossStatus._layout` 独立覆写不受影响；`xiyou_boss_status.tscn` 10 跑对照证实现有 `hidden_when_dead` 偶发属基线原有不稳（基线 7/10 vs 本分支 9/10）。 |
| `XBattleScene._paint_enemy` / `_build_ui` / `_gui_input` / `_hide_field_ui_for_result` | 119 处（`git grep -nE '[^[:alnum:]_](_paint_enemy\|_build_ui\|_gui_input\|_hide_field_ui_for_result)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_scene.gd' '03_再刷重制_Godot/01_Godot工程/tests/*.gd'`） | 调用方 119 处逐处结论：非异化怪与天启篇下 `_enemy_has_own_alien_bar()` 恒为 `false`、`alien_rect` 为空，原有血条显隐、选目标点击与结算隐藏逻辑零变化；R1 触屏防重仅拦截命中异化条或浮卡刚关闭时的模拟鼠标左键；220 场景云端选测全过。 |
| `XRiftAlien.BAR_STATUS`（新增开关） | 10 处，其中运行代码 3 处（`git grep -n 'BAR_STATUS' -- '03_再刷重制_Godot/01_Godot工程/'`） | 调用方 10 处逐处结论：默认 `true`，设 `false` 回退到改前无血条下状态条、无开战效果补句；已在 `tests/xiyou_t781_alien_bar.gd` 覆盖开关真假双支。 |

## 本分支提交

- `d835f0897` T781：西游档异化怪血条下方状态说明、开战效果补句与 4×3 专项截图
- `d9190b159` T781：补齐交付单 luiluu_xa-t781.md（4×3 效果核对表、17 张截图清单与云端 311 场景选测通过 run 48261796215）
- `acfb0b280` T781 返修 R1：触屏点按防重、文字审 5 处 P2＋P3-1、专项测试数对齐与改前改后截图
- （本交付单更新提交紧随其后）
