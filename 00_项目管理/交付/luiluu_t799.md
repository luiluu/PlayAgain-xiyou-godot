# 交付：luiluu/t799

- 车道／工作者：T799 圣诞D 树根树顶六场与挂树／cc（Opus＋medium，P8）
- 状态：可合并
- 依据：D353～D374；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md`（第一、二节）；接口审 `协作交接/核查报告/圣诞_接口审_小o.md`（P1-10、P2-2、3.1、3.4「树枝挂人」、第五节、第六节 D 行）
- 前置：已 `git merge luiluu/t796`（T796 公共底座，小o 复核中）；没改 `xmas.gd`／`xmas_records.gd`／`xdb.gd`

## 变更记录草稿

## 2026-12-15 【cc·T799·未经审查】圣诞活动 D 卡：树根／树顶三档六场、噬冬古树挂树与机制败北、原地再战（dev.待定）

- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_trial.gd`（`XXmasTrial`）：
  - 六场表外记录（经 `XXmasRecords` 自动发现，`xmas_register_records`）：树根首领 9701～9703、树顶噬冬古树 9704～9706、冻枝 9707～9709；敌群 9701～9706。敌人敌群受 `XXmas.ENABLED` 门控，挂树状态 19702 常驻定义。
  - 三档首领固定照原守层者（接口审 3.1）：第一档 24 层黑熊精 527、第二档 27 层多宝 531、第三档 30 层玉皇大帝 534（开场基准，不带原战 25% 变身成 538）。只复制能力值、属性吸收、行动表；名字不带【守层者】（漩涡异化、守层识别都不认），不掉东西、不给经验金钱，不开原敌群 460／463／466，原楼层强制技能、变身、首通、真气都不触发。首领身份（Boss）照原守层者。
  - 难度（P2-2、3.1）：开战快照存档难度与洪荒标志；真洪荒（`XHonghuang.is_honghuang`）按 8 号倍率，否则按存档难度夹在 2～6。替换 `XEnemy.setup` 已取的那份倍率（只套一次，不叠乘）；仓库难度倍率照常吃，同原守层战。
  - 场次上下文 `XXmasTrial.context(logic)`（kind／tier／troop／difficulty／honghuang／save_difficulty／date／phase），给 E 卡结算、G 卡战斗挂点、I 卡成就用；结束事件 `on_trial_end(cb)`。
  - 大厅入口 `XXmasTrial.enter(host, s)`（B 卡大厅树 EV084 调）：选树根／树顶 → 选档 → 开打；打完原地再战、换档或离开，不用回大厅点对话；每场开打前重验活动阶段与西游档身份，已开打的按开战快照结算。输了队伍回满（照冠军之路）。
  - 存档 `flags.xmas_2026.trial` 只记数不发奖：进过树、树根累计通关（三档合计）、树顶各档通关、树顶第三档天灾／真洪荒通关数。
- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_tree_battle.gd`（`XXmasTreeBattle`）：噬冬古树挂树（P1-10）。
  - 每回合开始（排行动顺序之前）把一名活着、没被挂的队员挂上冻枝：树顶敌群预留的 5 个隐藏冻枝格出现、回满，与队员绑定；队员挂上「挂树冻住」（不能行动、受治疗 ×0、不随受伤／回合解除）。角色自己的负面免疫、暴君之类挡下时照样挂（机制来源）。
  - 冻枝能选中，打断就放人；被挂的人倒下，那根冻枝跟着断；古树倒下，剩下的冻枝一起断并判赢。被驱散、被清掉的挂树状态在行动收尾和回合开始补回（绑定为准，普通治疗、解控救不下来）。
  - 机制败北：活着的队员全被挂着（含只剩一人还被挂）时 `XBattleLogic.is_lost` 直接判输，不经伤害、免死、复活。收场放下所有人、清本场账。
  - 只在西游档树顶场跑；别的战斗不进分支、不取随机数、不加记录。
- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd`：`setup` 接 `XXmasTrial.battle_setup`；`_start_turn_body` 排顺序前接 `XXmasTreeBattle.start_turn`；`_act_body` 收尾（`resolve_collapses` 前）接 `XXmasTreeBattle.after_action`；`is_lost` 加 `XXmasTreeBattle.all_hung`；`end_battle` 接 `XXmasTrial.battle_end`、`XXmasTreeBattle.end`。
- 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xmas_trial.gd`（及 `.tscn`），42 项。
- 玩家可见：活动期（12-20～01-02）大厅诡异圣诞树可进树根副本、树顶特殊挑战三档，打完原地再战（入口由 B 卡大厅树接上后才看得到）。

## 交接板

- 下一步：B 卡大厅树 EV084 交互调 `XXmasTrial.enter(host, s)`；E 卡在胜利结算读 `XXmasTrial.context(logic)`（树根掉热红酒、树顶坐骑与保底），树根伐木计数已在 `flags.xmas_2026.trial.root_wins`；I 卡「树下来客」读 `trial.entered`、「雪林伐木工」读 `root_wins`、「凛冬之主」读 `top3_hard` 或挂 `on_trial_end`。
- 美术接口：正式战斗图放 content/xiyou/img/christmas/ 目录，文件名 xmas_tree_root、xmas_tree_top、xmas_tree_branch（PNG，美术未到），`XXmasTrial.battler_name` 见到文件就换上；但 `XDB.img_path` 只认 `generated/img/sv_enemies/`，还要在 `xdb.gd` 的 sv_enemies 分支加一行 `XXmasTrial.battler_path(name)`（本卡不许改 xdb.gd，交总装或 B 卡顺手加）。现在用占位图：树根 `sj-export`（蚀世树）、古树 `OT02_02_Treant_c-export`、冻枝 `gblmn`。
- 用户试玩说明：入口在 B 卡；本卡单独合并后玩家侧还看不到。
- 需要用户决定：见下「要 Kyo 定」。

## 要 Kyo 定（按默认先做了，可改常量）

1. 冻枝血量＝本档古树最大生命 ×3%（`XXmasTrial.BRANCH_HP_RATE`）；冻枝不出手。数值没实测。
2. 第三档只按玉皇大帝开场形态（534），不做原战残血变身 538 的二阶段。
3. 每回合挂一人，从第 1 回合起挂。
4. 树根、树顶允许逃跑（逃跑不计通关）；输了队伍回满。
5. 仓库难度倍率（DCultyL）照常吃（冠军之路是不吃的）。

## 进度账

- 圣诞活动（西游档，天启篇零影响）：11% → 22%（D 卡六场与挂树完成并验过，待 B 接入口、E 接结算）。

## 可优化（流程／工具／效率）

- 建议：`XDB.img_path` 的 sv_enemies 分支给圣诞留一个统一的 `content/xiyou/img/christmas/` 路由（一行），B／D／E 的新怪图都走它，免得每张卡都要碰 xdb.gd（归总装或 B 卡）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic.is_lost` | 71 处（`git grep -nE 'is_lost[[:space:]]*\(' -- '*.gd'`；非测试 11 处：battle_event_runner 1、battle_logic 2、battle_scene 7、hang_up_heartsteel 1；另 04_验证 探针 1） | 调用方 71 处逐处结论：新增项 `XXmasTreeBattle.all_hung` 在本场没有 `xmas_tree` meta 时第一步就返回 false，只有西游档树顶场（`XXmasTrial.battle_setup` 建账）才可能为真；为真时与原「全灭」同路收场（battle_scene 1254 败北、can_lose 下复活到 1 血、result 2），事件页 346、心钢 568、is_over 757 都按「已输」停，与全灭一致。测试场景里的调用全是普通战斗，结果不变（本机 boss_state_origin 15723/15723、otb 34/34、state_operation 1431/1431 通过）。 |
| `XBattleLogic.setup`／`_start_turn_body`／`_act_body`／`end_battle` | 只加一行挂点，没改签名、没改原有语句 | 挂点在非圣诞敌群时立即返回：不取随机数、不加记录（专项 `plain_hooks_no_rng_no_logs` 验随机流快照不变）。 |

## 验证

### 本机（前台，`--audio-driver` 由并行测试.py 统一处理，无窗口）

- `python3 03_再刷重制_Godot/07_开发环境/语法检查.py`：1458 个 .gd，0 个问题
- `xiyou_xmas_trial`：42/42（新专项）
- `xiyou_fest_road` 66/66、`xiyou_boss_state_origin` 15723/15723、`xiyou_state_operation` 1431/1431、`xiyou_xmas_core` 50/50、`xiyou_tianqi_save` 82/82、`xiyou_save_cold_load` 27/27、`xiyou_otb` 34/34

### 云端选测

- 通过：444 个场景、16 片，最长一片 16.7 分钟（基准 b1172975b，T796 合并点）；`gh run watch` 前台等完。Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49515925573
- 本机另跑：`发行空壳.py check` 退出码 0（116 个脚本，1284 个函数都有）；`工具回归.py` 全部通过

## 截图

- 本卡只有战斗机制与表外记录，入口在 B 卡；没有截图。

## 本分支提交

- `3b66b70fe` T799 圣诞D：树根／树顶六场、噬冬古树挂树与机制败北、原地再战
- `d865a209a` T799 交付单
- 本提交 T799 交付单：补云端选测结果
