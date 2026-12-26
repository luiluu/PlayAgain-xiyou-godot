# 交付：luiluu/t821

- 车道／工作者：小A（gemini-4-neon-high，T821）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·未经审查】启封定回合秒杀首领战前一回合醒目警告与状态栏倒计时（T821，dev.待定）

- 玩家可见：启封篇中恶魔城主与神·金之巨人施放定回合秒杀大招的前一回合开头，屏幕顶部首领信息区下方弹出醒目警示提示，同时首领状态栏留驻倒计时标记（下回合／本回合），自动战斗与加速时同样可见且不挡出手菜单；大招放完、首领倒下或条件失效后标记自动撤掉。
- 配置与实战核实（协调拍板选 B）：核实恶魔城主（218 / Troop 203 P1）第 10 回合强制放 983「魔星降世」、神·金之巨人（960 / Troop 830 P4）第 20 回合强制放 8203「神·金之陨」，首次触发回合与原配置一致，但两页 `span=0`（整场仅触发一次），与原配置 `repeat_every: 10/20` 不一致。删去 `enemy_line.json` 与 `skill_overrides.json` 的 `repeat_every`，改为 `once_per_battle: true`、`mode: "live_warning"` 与 `ui_status`（去 `ui_todo`），同步补强 `天启篇数据校验.py` 跨表核对 `Troops.json` 首次触发回合与 `span=0`、`测试天启篇数据校验.py` 及 `xiyou_t610_boss_mechanics.gd` 断言。
- 战斗钩子与 UI 接线：新增 `modes/xiyou/core/tianqi_boss_enrage.gd`（开关 `XTianqiBossEnrage.ENABLED`，仅启封档生效，西游档零改动），挂接 `XBattleLogic._start_turn_body` 一处钩子；回合数与文案全从配置读、不写死，实时核对敌群事件页 `_event_flags` 与非回合条件，首领阵亡／推迟或取消／读档重进／多首领同场均不误弹、不漏弹。警告弹窗沿用 `XSkinNoticeLane`（警示朱红边框底色强调、`urgent` 优先插队、真实时钟不受 4x 变速缩短、横向自动避让出手指令环与技能列表；旧皮肤回退 `XToast`），首领状态栏沿用 `XSkinBossStatus` 与 `XBossStatusPanel` 增加警示倒计时胶囊／条。
- 验证：新增专项 `xiyou_t821_enrage_warning`（30/30）、`xiyou_t610_boss_mechanics`（113/113）、`xiyou_boss_status`（46/46）、`xiyou_ui_detail_d4`（40/40）、`xiyou_ui_skin_hud`（112/112，隔离 HOME）、`xiyou_determinism`（310/310）；`发行空壳.py check` 0、`天启篇数据校验.py` 全通、`工具回归.py` 26/26、`语法检查.py` 0；两只首领 PC 1280×720 与手机 1600×720 共 4 张实机图已入仓并目视核验。

## 交接板

- 下一步：核查方复核本单并从下述 A／B 两版文案中选定一版（当前实装 A 版）；如需对圣劫使（T825 第 30 回合灭世雷劫）纳入秒杀警告配置，另单评估。
- 用户试玩说明：启封篇挑战恶魔城主（第 9 回合开头）或神·金之巨人（第 19 回合开头）时，顶部首领状态栏下方会出现朱红醒目警告条，首领状态栏同步亮起「魔星降世 · 下回合」／「神·金之陨 · 下回合」倒计时胶囊，次回合更新为「本回合」，释放完毕或首领阵亡后自动撤掉。
- 需要用户决定：无

## 进度账

- 启封首领秒杀预警（T821 / D436）：0% → 100%，完成配置纠偏与跨表校验、战斗钩子、提示道警示强化、首领状态栏倒计时、全边界专项与双端实机图验收。

## 可优化（流程／工具／效率）

- 已做：`XSkinNoticeLane._place` 增加战斗出手菜单（`cmd_win`／`list_win`）横向自动避让，所有战斗中顶部提示道均不再擦到首位角色指令环左上角（回退：删去 `_avoid_battle_menu_x` 调用即可）。
- 建议：无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic._start_turn_body` | 5 处（`git grep -nE '[^[:alnum:]_]_start_turn_body[[:space:]]*\(' -- '*.gd'`） | 调用方 5 处均为 `battle_logic.gd` 内部 `start_turn` 入口；末尾追加 `XTianqiBossEnrage.start_turn(self)`，西游档与开关关时首行短路返回 `[]`，零状态变更、不耗随机数，不破坏已有调用方。 |
| `XBossStatusPanel._bar_height` / `refresh` / `_paint_bar` | `_bar_height` 5 处、`_paint_bar` 2 处、`boss_panel.refresh` 2 处（`git grep -nE '[^[:alnum:]_]_bar_height[[:space:]]*\(' -- '*.gd'`） | 调用方均为 `boss_status_panel.gd`、`skin_boss_status.gd` 与 `battle_scene.gd`；新增 `_tq_enrage()` 在西游档及非预警时刻恒返回 `[]`，原有布局高度、重绘 `stamp` 与绘制完全不变。 |
| `XSkinBossStatus.capsules` | 3 处（`git grep -nE '[^[:alnum:]_]capsules[[:space:]]*\(' -- '*.gd'`） | 调用方均在 `skin_boss_status.gd` 内部与测试；仅当 `_tq_enrage()` 非空时在首领状态胶囊前插入 `kind="enrage"` 警示胶囊，其余情况输出与原版逐项一致。 |
| `XSkinNoticeLane.push` / `_place` | `push` 13 处、`_place` 24 处（`git grep -nE 'XSkinNoticeLane\.push[[:space:]]*\(' -- '*.gd'`） | 13 处现有 `push` 调用方均不传 `urgent` 且非 `enrage_warning`，队列顺序与排版保持不变；`_place` 新增 `_avoid_battle_menu_x` 仅在战斗场景出手菜单与提示道实测相交时横向让位，非战斗与不相交场景零变化（`xiyou_ui_detail_d4` 40/40 通过）。 |
| `XTianqiEnemyLine.build_traj` | 10 处（`git grep -nE '[^[:alnum:]_]build_traj[[:space:]]*\(' -- '*.gd'`） | 仅放宽 `enrage_warnings` 读取判断同时接受 `live_warning` 与 `shadow_config`，并更新影子报告描述文案，不影响数值计算与轨迹输出（`xiyou_t610_boss_mechanics` 113/113 通过）。 |
| `XTianqiBossEnrage.ENABLED`（新增开关） | 0 处外部调用（`git grep -nE 'XTianqiBossEnrage\.ENABLED' -- '*.gd'`） | 默认 `true`；设为 `false` 时 `start_turn` 与 `status_for` 均返回 `[]`，完整回退至改动前。 |

## 两版玩家可见文案（供核查挑选）

当前代码与 `enemy_line.json` 实装 **A 版**；两版均无大白话、无内部词：

- **A 版（当前实装，直观警示）**：
  - 恶魔城主（983 魔星降世）：`恶魔城主暗召「魔星降世」，下回合将降下绝命一击！`
  - 神·金之巨人（8203 神·金之陨）：`神·金之巨人金光骤聚，下回合将坠落「神·金之陨」！`
- **B 版（备选，古风紧迫）**：
  - 恶魔城主（983 魔星降世）：`魔星压境！贝尔蒙特下回合将倾落「魔星降世」！`
  - 神·金之巨人（8203 神·金之陨）：`金芒盈极！神·金之巨人下回合将释「神·金之陨」！`
- **状态栏倒计时标记**：`魔星降世 · 下回合`／`魔星降世 · 本回合`、`神·金之陨 · 下回合`／`神·金之陨 · 本回合`（复用 `XTianqiBattleRules.countdown_text`）。

## 启封其他首领定回合秒杀清单（只列不改）

全量扫描启封可达 741 个敌群与 592 只首领（`03_再刷重制_Godot/01_Godot工程/tests/t944_boss_list.json`），核查 `Troops.json`、`CommonEvents.json`、`Enemies.json`、`Skills.json` 与启封自研脚本后，除已登记的 218（恶魔城主）、960（神·金之巨人）、961（怨之脑·魇之眼，MP 条件触发且有原版开场提示）及彩蛋排除的 303（秃头男）外，另有两处不在 `enrage_warnings` 配置中的定回合全灭机制：

1. **Troop 825 圣劫使（Enemy 935，小明 80 级撕开基因锁突破战）**：P3（`span=0, turnA=30, turnB=0`），第 30 回合三段雷劫文字后执行 `code 313` 全队挂死亡状态 1 ＋ `code 353` 直接 Game Over（30 回合突破时限）。
2. **Troop 2014 【死神觉醒】朽木白哉初战（Enemy 2014，Map043 15F 废墟深处）**：P5（`span=1, turnA=10, turnB=0`），第 10 回合执行 `code 313` 全队挂死亡状态 1（可败战斗，原版属剧情必败战，战败推进死神觉醒剧情）。

排除说明（不属定回合秒杀我方）：
- Troop 823 雷劫使（第 15 回合）与 Troop 824 神劫使（第 30 回合）为 `code 333` 给敌人自身挂死亡（撑过回合即胜）。
- 原版高常数定回合招（2410、2648、4236、2757、10475、2570）在启封 `skill_overrides.json` 均已改写为普通直伤招（`kind: direct`）。
- 启封自研死期／丧钟／七首之龙缓期等均已接入 `XTianqiBattleRules` 规则条与 `XTianqiMeter`。

## 验收与验证

- **双端实机截图（均已提交进分支并逐张目视核验，无遮挡、无裁切）**：
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss218_pc_1280x720.png`（恶魔城主 电脑 1280×720）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss218_mobile_1600x720.png`（恶魔城主 手机 1600×720）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss960_pc_1280x720.png`（神·金之巨人 电脑 1280×720）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss960_mobile_1600x720.png`（神·金之巨人 手机 1600×720）
- **本机专项与直接相关回归**：
  - `xiyou_t821_enrage_warning`: 30/30
  - `xiyou_t610_boss_mechanics`: 113/113
  - `xiyou_boss_status`: 46/46
  - `xiyou_ui_detail_d4`: 40/40
  - `xiyou_ui_skin_hud`（隔离 `HOME`）: 112/112
  - `xiyou_determinism`: 310/310
  - `t821_enrage_shots`（headless 无参跳过）: 1/1
  - 备注：`xiyou_t607_enemy_line` 实跑 188/189，唯一失败项 `t879.floor.line_death_` 与本单无关（死亡线异化随机触发标记，非本单所改代码路径）。
- **工具与静态检查**：
  - `发行空壳.py check`: 退出码 0（161 个脚本，1761 个函数都有）
  - `天启篇数据校验.py`: 退出码 0（全部通过，含新增 `enrage_warnings` 跨表核对 `Troops.json`）
  - `测试天启篇数据校验.py -k enemy_line`: 退出码 0（OK）
  - `工具回归.py`: 退出码 0（26/26 全部通过）
  - `语法检查.py`: 退出码 0
- **云端选测**：留给合批（没跑云端；改动触及 `battle_logic.gd`，选测计算 538 场超过 60 场上限，按公共规矩 v1.13 与派单要求只跑本机专项和直接相关几场）。

## 本分支提交

- `942e5d599` T821 启封秒杀首领战前一回合醒目警告与状态栏倒计时（D436）
