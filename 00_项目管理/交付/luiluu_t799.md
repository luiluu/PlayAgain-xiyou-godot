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
- R1 发现：冠军之路 `XFestRoad.run` 同一协程连打，胜后的 1308 预约会被下一场覆盖（大厅入口占着 busy），同 T799 复核 P2-4；可照 `XXmasTrial._drain_reserved` 每场后就地跑（归庆典线，由总装派）。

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

## R1 返修（小o 复核 `协作交接/核查报告/T799_复核.md`，P1×2、P2×4、P3×2）

先并入 T796 R1（`ed7797adc`，合并提交 `fe50bfd15`）。返修代码提交 `3b12a4f94`。逐条：

| 条 | 改法 | 覆盖 |
| --- | --- | --- |
| P1-1 B/D 入口参数 | 以 B 卡 `XXmasLobby._enter_trial` 的找法为准：新增 `XXmasTrial.enter_root(host, s)`、`enter_top(host, s)`，`enter(host, s, branch := "")` 加第三参。带分路时直接进选档，不再问树根／树顶；不带分路时照旧自己问。T796 交付单没有写 D 入口签名，所以没有冲突。 | `r1_entry_methods` 验参数个数（2／2／3）；`r1_entry_{root,top}_{named,unified}` 四条验两路都直接选档开战。`r1_lobby_real_{root,top}` 用真 `XXmasLobby._enter_trial` 跑两路首战＋再战，查到本分支没有 B 卡时打 SKIP；**合并 T797 后会自动跑**，归总装合并时确认。 |
| P1-2 流萤免疫刷新抹掉冻住 | 被挂队员身上记 `XXmasTreeBattle.HUNG_META`。`forced(b, id)` 让 `XLiuying.after_refresh`（飞萤负面免疫）和 `XResourceContext._refresh_base`（状态抵抗）都放过这个状态。放人、被挂的人倒下、收场时摘掉标记。 | `r1_liuying_*` 四条：真流萤（招募＋学飞萤＋`XLiuying.start_battle` 给免疫）在免疫中被挂，再刷新一次后冻住和免疫都还在；`can_move` 为假，不进 `current_order`／`next_order`，败北判定与「全员被挂且冻住」一致，收场摘干净。反向验证：拿掉豁免后这几条失败。 |
| P2-1 定星被消耗、世界随机流 | `_hang_state` 不再走普通 `_state_add`：直接 `add_new_state`（含 onRestrict）＋固定 `state_turns=1`＋标脏＋刷新，不经负面免疫、暴君、异化绝缘、定星这些拦截器，也不掷时长。 | `r1_xuan_in_battle`、`r1_hang_keeps_dingxing`：璇在队、给被挂者登记定星，挂完定星仍在。`r1_hang_no_world_rng`：世界流和本场流快照都不变，回合数为 1。 |
| P2-2 直接回血 | `XResourceContext.gain` 正向 HP 先问 `XXmasTreeBattle.blocks_heal(b)`，被挂着就不回（心钢每轮回血、`gain_hp` 都走这里）。扣血照常。 | `r1_hung_no_direct_heal`（+100 前后 HP 不变）、`r1_hung_still_takes_loss`、`r1_released_heals_again`。反向验证：拿掉守卫后失败（260→360，与复核实测同型）。 |
| P2-3 冻枝继承反击／再生、血量口径 | 冻枝只留属性有效度（11）和防御／魔防比率（21 的 3、5）。反击、再生、闪避、命中、攻击属性都不带，备注 meta 只留 `Element Absorb`。开战时按古树**实战**最大生命（含难度倍率、人数增益等）×3% 用 paramPlus 补齐，本场固定。 | `r1_branch_no_counter_regen_hp3pct`：三档冻枝 traits 只剩上述两类；反击率、HP 再生为 0；开战 mhp＝hp＝floor(古树 mhp×0.03)。原 `six_troops_three_tiers` 表面板断言不变。**要 Kyo 过目**：闪避也一起去掉了（复核说保留防御与抗性，闪避算不算可议）。 |
| P2-4 连续再战覆盖战后预约 | `run` 每场打完先 `_drain_reserved`：大厅事件占着 busy 时，就地跑单槽里的预约公共事件（1308 战斗结束变量清除），跑法同藏宝图批量（先清槽再执行，链式上限 8），再问是否再战。 | `r1_rematch_drains_each`：胜、逃、胜三场连打，每场都跑一次 1308，最后槽空。`r1_real_map_drain_{0,1}`：真 `XMapScene`（5 号图）在 busy 中，地图自己的 `run_reserved_common_event` 不消费；`_drain_reserved` 跑掉 1308，变量 1204 从 77 清到 0，busy 不动，胜和逃各一次。**未做**：真大厅事件里实打两场完整战斗（要 B 卡入口和自动战斗，合并 T797 后由 `r1_lobby_real_*` 加上替身战斗覆盖流程）。 |
| P3-1 普通战收场遍历全队 | `XXmasTreeBattle.end` 没有本场挂树账就直接返回，不碰队伍。 | `r1_plain_end_short_circuit`：西游普通战（手放的残留状态原样保留）→ 启封普通战（无上下文）→ 西游普通战（无挂树账、队员无标记）。 |
| P3-2 场次与存档校验 | `run` 开打前登记 `_armed`（场次号＋敌群＋存档弱引用），`battle_setup` 认领后在上下文里盖场次号。打完只兑现场次号、敌群对得上，并且当前档仍是这份档的快照；对不上（快照丢失、替身没开真战斗、中途换档）时**不计胜、不发结束事件**，也不接着开。开打前当前档不是这份档则不开。去掉了「无上下文临时合成」的退路。 | `r1_no_snapshot_not_counted`、`r1_fake_battle_not_counted`、`r1_swapped_save_not_counted`、`r1_cross_date_counted_by_snapshot`（01-02 开打、01-03 收场仍按 01-02 快照计）。原 `_flow` 的替身改成真建 `XBattleLogic` 留快照。 |

### 留给别的卡

- 冠军之路 `XFestRoad.run` 也是同一协程连打，有同样的单槽预约覆盖问题（P2-4 同型）。不在本卡范围，写进「可优化」，由总装派给庆典线。
- B 卡真大厅入口的整链覆盖（`r1_lobby_real_*`）要等 T797 合并后才跑，见上表。

### R1 验证（本机，Godot 并发 2）

- `语法检查.py` 1458 个 .gd，0 个问题；`发行空壳.py check` 退出码 0
- `xiyou_xmas_trial` 67/67（另有 1 条 SKIP：`r1_lobby_real`，本分支没有 B 卡）、`xiyou_otb` 34/34、`xiyou_fest_road` 66/66
- 相关专项：`xiyou_xmas_core` 56/56、`xiyou_liuying` 144/144、`xiyou_liuying2` 188/188、`xiyou_liuying3` 50/50、`xiyou_xuan_battle` 272/272、`xiyou_guyu_battle` 1638/1638、`xiyou_state_operation` 1431/1431、`xiyou_shield_ledger` 232/232、`xiyou_state_effects` 32816/32816（日志 `04_验证/本地结果/并行测试/20261215_120115_61yj_osh`）
- 选测（基准 `5d6ab12db`）列出的其余场景没有在本机跑，按派单不等云端

## R2 返修（小o R1 复核 `d74c061e` 退回项：P2，原 P2-4／P3-2 交界）

返修代码提交 `45ab7b73a`，只改 `core/xmas_trial.gd` 的 `_drain_reserved`，公共签名不变，天启篇零改动。

| 条 | 改法 | 覆盖 |
| --- | --- | --- |
| 换档后原地清预约写进新档 | `_drain_reserved` 进门先核 `s == XState.current`，不同档直接返回：旧档预约留着、不清，也不构造地图解释器（解释器 `state()` 读当前档）。真地图分支的循环每跑一个预约前再核一次，跑到一半换档就停。同档照旧清。`run` 里等待返回后结算前原有的同档校验不变。 | `r2_cross_save_drain_untouched`：真 `XMapScene` busy 中，西游档变量 1204＝77 并预约 1308，切进启封档（`new_game_blank(true)`，1204＝88）后调用：旧档预约仍为 1308、旧档 77、新档 88、新档无预约。`r2_same_save_drains_again`：切回同档再调用，照旧清掉预约、1204 清到 0。`r2_swapped_save_reserve_untouched`：`XXmasTrial.enter` 整条流程中替身开战时换档、预约记在旧档，原地清理没跑（`drained` 空），旧档预约留着。反向验证：换回 R1 代码后这三条都失败，新档 1204 为 **88→0**，和复核实测一致。 |

### R2 验证（本机，Godot 并发 2）

- `语法检查.py` 1458 个 .gd，0 个问题；`发行空壳.py check` 退出码 0
- `xiyou_xmas_trial` 70/70、`xiyou_xmas_core` 56/56、`xiyou_tianqi_save` 82/82（日志 `04_验证/本地结果/并行测试/20261215_121229_7w0j8kh4`）
- `r1_lobby_real` 仍为 SKIP（本分支没有 B 卡），合并 T797 后自动跑
