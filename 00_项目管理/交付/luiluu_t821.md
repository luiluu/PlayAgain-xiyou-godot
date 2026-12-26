# 交付：luiluu/t821

- 车道／工作者：小A（gemini-4-neon-high，T821）
- 状态：可合并

## 变更记录草稿

## 2026-12-26 【小A·未经审查】启封定回合秒杀首领战前一回合醒目警告与状态栏倒计时（T821，dev.待定）

- 玩家可见：启封篇中恶魔城主（第 10 回合「魔星降世」）、神·金之巨人（第 20 回合「神·金之陨」）与圣劫使（第 30 回合「灭世雷劫」）施放定回合秒杀的前一回合开头，屏幕顶部首领信息区下方弹出醒目警示提示，同时首领状态栏留驻倒计时胶囊（下回合／本回合），自动战斗与加速时同样可见且不挡出手菜单；大招放完、首领倒下或条件失效后标记自动撤掉。
- 配置与实战核实（协调拍板）：核实恶魔城主（218 / Troop 203 P1）第 10 回合、神·金之巨人（960 / Troop 830 P4）第 20 回合、圣劫使（935 / Troop 825 P3）第 30 回合均 `span=0`（整场仅触发一次）。删去 `enemy_line.json` 与 `skill_overrides.json` 的 `repeat_every`，统一 `once_per_battle: true`、`mode: "live_warning"` 与 `ui_status`（去 `ui_todo`）；新增 `troop_825`（`trigger_kind: "troop_wipe"`）与 `troop_2014`（朽木白哉初战，剧情必败不加，标 `story_defeat_excluded` 注明原因）。同步补强 `天启篇数据校验.py` 跨表核对 `Troops.json` 首次触发回合与 `span=0`（并排除 `code 333` 敌人自灭如雷劫使／神劫使）、`测试天启篇数据校验.py` 及 `xiyou_t610_boss_mechanics.gd` 断言。
- 战斗钩子与 UI 接线：新增 `modes/xiyou/core/tianqi_boss_enrage.gd`（开关 `XTianqiBossEnrage.ENABLED`，仅启封档生效，西游档零改动），挂接 `XBattleLogic._start_turn_body` 一处钩子；同时支持 `force_skill`（`code 339`）与 `troop_wipe`（`code 313` 全队死亡／`code 353` 游戏结束），绝不误报雷劫使（T823）、神劫使（T824）与朽木白哉初战（T2014）；回合数与文案全从配置读，实时核对敌群事件页 `_event_flags` 与非回合条件，首领阵亡／推迟或取消／读档重进／多首领同场均不误弹、不漏弹。警告弹窗沿用 `XSkinNoticeLane`（朱红警示强化、`urgent` 优先插队、真实时钟不吃 4x 变速、按实际排版矩形横向／上移避让出手菜单与技能列表；技能列表打开无避让空间时仅对 `enrage_warning` 暂停计时并暂隐，关列表后接着显示剩余时间，其他提示不变；旧皮肤回退 `XToast`），首领状态栏沿用 `XSkinBossStatus` 与 `XBossStatusPanel` 增加警示倒计时胶囊／条（圣劫使无既有 30 回合提示与血弧，触发预警后纳入顶部无血弧状态胶囊排并收紧普通状态位至 1 枚，避免压右侧队伍栏）。同时根治新界面首领信息区压住技能／物品列表与透底问题：`XSkinBossStatus` 折叠行降至 `z_index = 5`（展开详情保持 `5+6=11`）并在列表覆盖区内放行点击给列表（不隔着列表点开「详情」，列表关闭立刻恢复），`XSkinBattleSkillList` 在烟底之下垫柔边深炭实底（不透出下方首领名字／血量／胶囊／弱抗行，开关 `UNDER_BATTLE_LIST`／`OPAQUE_BACK` 可回退，西游档走旧皮肤零变动）。
- 验证：`xiyou_t821_enrage_warning`（43/43，含真鼠标点击第 2／3 行选中招式不点开「详情」、部分／完全重叠与不相交、物品列表、关闭恢复、西游档零变动及同种子逐字一致）、`xiyou_boss_status`（57/57，隔离 HOME）、`xiyou_ui_detail_d4`（40/40）、`xiyou_ui_skin_hud`（112/112，隔离 HOME），以及前轮未动区域的 `xiyou_t607_enemy_line`（189/189）、`xiyou_t610_boss_mechanics`（113/113）、`xiyou_determinism`（310/310）；`发行空壳.py check` 0、`天启篇数据校验.py` 全通；三只首领双端 6 张＋开技能列表 4 张（恶魔城主／金之巨人／普通首领电脑 1280×720 与恶魔城主手机 1600×720）共 10 张实机图已入仓并目视核验。

## 交接板

- 下一步：核查方复核本单并合批推进云端回归。
- 用户试玩说明：启封篇挑战恶魔城主（第 9 回合开头）、神·金之巨人（第 19 回合开头）或圣劫使（第 29 回合开头）时，顶部首领状态栏下方会出现朱红醒目警告条，首领状态栏同步亮起对应倒计时胶囊，次回合更新为「本回合」，释放完毕或首领阵亡后自动撤掉。
- 需要用户决定：无

## 进度账

- 启封首领秒杀预警（T821 / D436）：0% → 100%，完成恶魔城主、神·金之巨人、圣劫使三首领配置与跨表校验、朽木白哉初战排除说明、战斗钩子、提示道警示强化与技能列表避让暂隐、首领状态栏层级沉底与列表防透防点穿、全边界与真点击／同种子专项、T607 定种及 10 张实机图验收。

## 可优化（流程／工具／效率）

- 已做：`XSkinNoticeLane._place` 增加战斗出手菜单／技能列表（`cmd_win`／`list_win`）按未缩放排版矩形自动避让（先横向、再上移；无空间时仅对 `enrage_warning` 暂隐暂停计时，关闭后续播），所有战斗中顶部提示道不再擦到指令环或压住技能列表（回退：删去 `_avoid_battle_menu` 调用即可）；另将 `XSkinBossStatus` 折叠行层级降至 `z 5`（详情保持绝对 `z 11`）并在列表覆盖区放行点击、给 `XSkinBattleSkillList` 烟底垫柔边实底（开关 `XSkinBossStatus.UNDER_BATTLE_LIST`／`XSkinBattleSkillList.OPAQUE_BACK` 可回退），解决所有首领战中列表被胶囊／弱抗压住与底字透出的老问题。
- 建议：无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic._start_turn_body` | 5 处（`git grep -nE '[^[:alnum:]_]_start_turn_body[[:space:]]*\(' -- '*.gd'`） | 调用方 5 处均为 `battle_logic.gd` 内部 `start_turn` 入口；末尾追加 `XTianqiBossEnrage.start_turn(self)`，西游档与开关关时首行短路返回 `[]`，零状态变更、不耗随机数。 |
| `XBossStatusPanel.bosses` / `_bar_height` / `refresh` / `_paint_bar` | `bosses` 2 处、`_bar_height` 5 处、`_paint_bar` 2 处（`git grep -nE '[^[:alnum:]_]_bar_height[[:space:]]*\(' -- '*.gd'`） | 调用方均为 `boss_status_panel.gd`、`skin_boss_status.gd` 与 `battle_scene.gd`；新增 `_tq_enrage()` 在西游档及非预警时刻恒返回 `[]`，不改变 `XBossStatus.is_boss` 结算判定与西游档绘制。 |
| `XSkinBossStatus.capsules` | 3 处（`git grep -nE '[^[:alnum:]_]capsules[[:space:]]*\(' -- '*.gd'`） | 仅当 `_tq_enrage()` 非空时在首领状态胶囊前插入 `kind="enrage"` 警示胶囊，无血弧且存在警示胶囊时普通状态位收为 1 枚（其余入 `+N`）避免压右侧队伍栏；其余情况与原版逐项一致。 |
| `XSkinNoticeLane.push` / `_place` | `push` 13 处、`_place` 24 处（`git grep -nE 'XSkinNoticeLane\.push[[:space:]]*\(' -- '*.gd'`） | 现有 13 处 `push` 调用方均不传 `urgent` 且非 `enrage_warning`，队列与排版不变；`_place` 新增 `_avoid_battle_menu` 按未缩放排版矩形先横向、再上移避让 `cmd_win`／`list_win`，仅 `enrage_warning` 无避让空间时暂隐并暂停计时、关列表后续播（`xiyou_ui_detail_d4` 40/40、`xiyou_ui_skin_hud` 112/112、`xiyou_t821_enrage_warning` 37/37 通过）。 |
| `XTianqiEnemyLine.build_traj` | 10 处（`git grep -nE '[^[:alnum:]_]build_traj[[:space:]]*\(' -- '*.gd'`） | 仅放宽 `enrage_warnings` 读取判断同时接受 `live_warning` 与 `shadow_config`，不影响数值与轨迹（`xiyou_t610_boss_mechanics` 113/113 通过）。 |
| `XSkinBossStatus`（`_ready` / `_layout` / `_on_bar_input` / `UNDER_BATTLE_LIST`） | 1 处（`git grep -n 'XSkinBossStatus\.new' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/'`） | 仅 `XSkinBattle.boss_panel` 在新界面（启封档）创建；折叠行沉至 `z 5`（详情相对 `z 6`、绝对 `11`），与活跃 `list_win` 相交时 `bar.mouse_filter` 切 `IGNORE`／`PASS` 并放行列表覆盖区内点击，关列表立刻恢复 `STOP` 与 tooltip；西游档走 `XBossStatusPanel` 零变动（`xiyou_boss_status` 57/57、`xiyou_ui_skin_hud` 112/112、`xiyou_t821_enrage_warning` 43/43 通过）。 |
| `XSkinBattleSkillList.create_list` / `OPAQUE_BACK` | 1 处（`git grep -n 'XSkinBattleSkillList\.create_list' -- '03_再刷重制_Godot/01_Godot工程/modes/xiyou/'`） | 仅 `XSkinBattle.list` 在新界面（启封档）创建技能／物品列表；烟底之下内缩 4px 垫不透明墨炭圆角底＋外扩 5px 柔阴影，不透出下方首领信息，保持无框烟底柔和边缘；西游档走 `XBattleList` 零变动。 |
| `XTianqiBossEnrage.ENABLED`（新增开关） | 0 处外部调用（`git grep -nE 'XTianqiBossEnrage\.ENABLED' -- '*.gd'`） | 默认 `true`；设为 `false` 时 `start_turn` 与 `status_for` 均返回 `[]`，完整回退至改动前。 |

## 玩家可见定稿文案（已按协调定 A 版）

- 恶魔城主（983 魔星降世）：`恶魔城主暗召「魔星降世」，下回合将降下绝命一击！`
- 神·金之巨人（8203 神·金之陨）：`神·金之巨人金光骤聚，下回合将降下「神·金之陨」！`
- 圣劫使（Troop 825 灭世雷劫，沿用原三段雷劫词「圣雷」「灭世雷劫」）：`圣劫使引动圣雷蓄至极境，下回合将降下「灭世雷劫」！`
- 状态栏倒计时胶囊：`魔星降世 · 下回合`／`本回合`、`神·金之陨 · 下回合`／`本回合`、`灭世雷劫 · 下回合`／`本回合`（复用 `XTianqiBattleRules.countdown_text`）。

## 启封其他首领定回合秒杀全量排查结论

全量扫描启封可达 741 个敌群与 592 只首领（`03_再刷重制_Godot/01_Godot工程/tests/t944_boss_list.json`）：
- **已接入警告**：恶魔城主（218 / T203 第 10 回合）、神·金之巨人（960 / T830 第 20 回合）、圣劫使（935 / T825 第 30 回合，原战前与战中均无 30 回合提示或规则条，红条＋胶囊同上）。
- **已配置说明不加**：怨之脑·魇之眼（961 / T831 8208，MP 条件触发且有原版开场三段提示，标 `original_opening_hint`）、朽木白哉初战（2014 / T2014，Map043 剧情必败战，标 `story_defeat_excluded`）、秃头男（303 / T270，彩蛋排除）。
- **已核实排除（不属秒杀我方）**：雷劫使（933 / T823 第 15 回合）与神劫使（934 / T824 第 30 回合）为 `code 333` 敌人自灭（撑过回合即胜），专项与校验已覆盖绝不误报；其余原版高常数招在 `skill_overrides.json` 均已改直伤；四骑士／死亡线／七首之龙均已接入 `XTianqiBattleRules` 与 `XTianqiMeter`。

## 验收与验证

- **双端与开技能列表实机截图（10 张全部入仓并逐张目视核验，无遮挡、无透底、无裁切）**：
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss218_pc_1280x720.png`（恶魔城主 电脑 1280×720）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss218_mobile_1600x720.png`（恶魔城主 手机 1600×720）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss218_skill_list_pc_1280x720.png`（恶魔城主 电脑 1280×720，首位角色开技能列表：8 行招名与 MP 全清、红条暂隐、首领信息整块在列表下不透底）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss218_skill_list_mobile_1600x720.png`（恶魔城主 手机 1600×720，首位角色开技能列表：宽屏布局不受影响、8 行招名与 MP 全清）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss960_pc_1280x720.png`（神·金之巨人 电脑 1280×720，已更正「降下」）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss960_mobile_1600x720.png`（神·金之巨人 手机 1600×720，已更正「降下」）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss960_skill_list_pc_1280x720.png`（神·金之巨人 电脑 1280×720，首位角色开技能列表：8 行招名与 MP 全清、红条暂隐、首领信息不透底、右侧未相交的「详情」照常露出）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss6_skill_list_pc_1280x720.png`（普通首领【守层者】里德 电脑 1280×720，首位角色开技能列表：8 行招名与 MP 全清、状态胶囊与弱抗不压列表不透底）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss935_pc_1280x720.png`（圣劫使 电脑 1280×720）
  - `03_再刷重制_Godot/04_验证/T821_秒杀警告/boss935_mobile_1600x720.png`（圣劫使 手机 1600×720）
- **本轮实跑（补首领信息区压列表／透底／防点穿根治后）**：
  - `xiyou_t821_enrage_warning`: 43/43
  - `xiyou_boss_status`（隔离 `HOME`）: 57/57
  - `xiyou_ui_detail_d4`（隔离 `HOME`）: 40/40
  - `xiyou_ui_skin_hud`（隔离 `HOME`）: 112/112
- **前轮相关回归（未动其覆盖范围）**：
  - `xiyou_t607_enemy_line`: 189/189、`xiyou_t610_boss_mechanics`: 113/113、`xiyou_determinism`: 310/310、`t821_enrage_shots`（headless 无参跳过）: 1/1
- **工具与静态检查**：
  - `发行空壳.py check`: 退出码 0（161 个脚本，1761 个函数都有）
  - `天启篇数据校验.py`: 退出码 0（前轮，数据表未动）
  - `测试天启篇数据校验.py -k enemy_line`: 退出码 0（前轮）
  - `工具回归.py`: 退出码 0（26/26，前轮）
  - `语法检查.py`: 退出码 0（1764 个 `.gd`，0 问题，前轮）
- **云端选测**：留给合批（没跑云端；改动触及 `battle_logic.gd`，选测超 60 场，按公共规矩 v1.13 与派单要求只跑本机专项与直接相关几场）。

## 本分支提交

- `942e5d599` T821 启封秒杀首领战前一回合醒目警告与状态栏倒计时（D436）
- `715d61b8c` T821 交付单
- `f7361f6f2` T821 补圣劫使（T825）第 29 回合灭世雷劫警告与朽木白哉初战排除说明
- `9ace978c1` T821 更新交付单（补圣劫使、定稿 A 版删 B 版）
- `9bf90b7ea` T821 补复核三项：技能列表避让暂隐、神·金之陨改字、同种子对照与 T607 定种
- `b81da9ad1` T821 更新交付单（补复核 P2-1、P3-1、P3-2、P3-3）
- `5676ae08e` T821 首领状态栏沉至技能列表下方、列表烟底垫实与防点击穿透
