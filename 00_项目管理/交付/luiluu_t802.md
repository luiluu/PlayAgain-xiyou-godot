# 交付：luiluu/t802

- 车道／工作者：T802 圣诞G 坐骑战斗、平安夜与共用战斗挂点／cc（Opus 5.5＋medium）
- 状态：可合并
- 依据：D353～D374；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md`（特殊挑战掉落坐骑表、红袜子行）；接口审 `协作交接/核查报告/圣诞_接口审_小o.md` P1-8、P1-10、P2-6、3.4、第六节 G 行；追加：`协作交接/核查报告/T801_复核.md` P2-2（一株莲伤害段）
- 底座：从 `luiluu/t800`（81621d3cb）开出，合入 `luiluu/t801`（41c378926，合并提交 04a2b7834，无冲突）；交付前再合 `luiluu/t800` 的 R1（cf79670bc，合并提交 d778875f4）：R1 只动 `battle_random.gd`、`xmas_rewards.gd`、`help_card.gd` 和它自己的专项，没碰 `battle_logic.gd`，自动合并无冲突

## 变更记录草稿

## 2026-12-15 【cc·未经审查】T802 圣诞活动 G 卡：坐骑战斗、灵影先手、平安夜与共用战斗挂点（dev.待定）

- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_mount_battle.gd`（`XXmasMountBattle`，开关 `ENABLED`、灵影先手单独开关 `PREEMPT`，都默认开）：
  - 表外记录（`XXmasRecords` 自动发现，只西游档）：技能 19703 雪原冲撞、19704 鹿角回击；状态 19714 雪原冲撞眩晕（本卡新占）、19704 鹿角创伤（rec ×0.3，2 回合）、19705／19716／19717 冬王威压 1～3 层（19716、19717 本卡新占）、19706 礼物雨（物理／魔法承伤 ×0.5，2 回合）。
  - 凛冬巨型雪橇犬：每回合开始（排顺序之前）每位穿戴者各掷一次（占位 30%），扑随机一名敌人造成 `max(atk, mat) × 1.5`（占位）伤害并眩晕一回合；撞晕的敌人这一回合排不进。
  - 圣冬麋鹿：被敌人的伤害行动打中且还活着时顶回去（`max(atk, mat) × 0.8` 占位），被顶中的敌人受治疗 ×0.3 两回合（占位，设计「大幅降低」）；同一次敌方行动对同一穿戴者只顶一次；回击不走 apply，不会引出反击、挂灯、之影。
  - 圣冬麋鹿王：全队只算一份；每回合开始敌方全体叠一层，最多三层，每层攻击、魔攻 −10%（占位）；只看状态免疫，不掷状态有效度（光环性质）。
  - 圣诞老人的雪橇：全队只算一份；每回合结束随机两名存活队员（不重复，挂在冻枝上的不选）生命、魔法、TP 回满，挂礼物雨两回合；再被祝福只刷新回合、不叠。
  - 圣冬雪夜灵影：全队只算一只（出战、活着、能行动、穿着它的第一位）；本回合骑手先出手，其余我方全部先于敌方；骑手倒下或被控当场失效。
- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_stocking_battle.gd`（`XXmasStockingBattle`，开关 `ENABLED`）：红袜子「平安夜」，每场全队一次，在真实扣血点把致命一击改成留 1 点，再给全队存活队员各回 50% 最大生命；穿戴者 99 级起被挡下的人下一回合必定先手（状态 19708 只作侧栏标记）。
- 改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_logic.gd`：
  - 接上 F 卡 7 个挂点：`setup` 末尾 `battle_setup`、`_start_turn_body` 排顺序前 `turn_begin`、`_act_body` 行动开始 `begin_action`（必接，一次行动对同一目标之影至多一段）、`apply` 末尾 `after_apply`、`_die` 里 `on_actor_died`、`end_turn` 末尾 `turn_end`、`end_battle` 里 `end_battle`；F 卡返回的自定义记录由 `XXmasMountBattle.present` 转成画面认得的 regen／collapse／battle_text，`after_apply` 的记录存到行动收尾统一出。
  - 本卡挂点：回合开始雪原冲撞／冬王威压，`apply` 末尾鹿角回击，回合末礼物雨与平安夜先手标记清理，行动收尾与回合末收拢记录，退战清账。
  - `next_subject`：取下一位改成 `pop_at(XXmasMountBattle.pick_index(...))`，没有优先效果时取第 0 个，跟原来一样。
  - `_execute_hp_damage`：蛮骨限额之后套 `XXmasStockingBattle.lethal_guard`，写完生命后 `after_guard` 回血。
  - 一株莲（7303）伤害段（T801 复核 P2-2）：新 `_lotus_rate`，施放者穿天灾圣诞树时这一段属性照霜木口径（自然／寒冰按目标有效抗性取低者、两系 +30% 穿透、雪绒护手寒冰减伤，与 `XDamage` 同一套 `XXmasGearBattle` 函数）；没穿时照旧读技能属性 6 的有效度。
- 改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/battle/battle_scene.gd`：OTB 条 5 处 `show_orders` 改读 `XXmasMountBattle.project`（与实际取人同一套优先层；没有优先效果原样返回同一个数组）。
- 改 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xmas_gear_battle.gd` 一处夹具：`setup()` 现在会跑开场挂点，偷塞糖果的护盾断言前先清零再单独调一次（只改夹具，不改断言）。
- 新增专项 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xmas_mount_battle.gd`／`.tscn`（65 项）。
- 玩家可见：新增技能、状态名与战斗提示文字（`xmas_mount_battle.gd`、`xmas_stocking_battle.gd` 里的 `battle_text` 和状态名），待小A 文字审。

## 交接板

- 下一步：小A 甲档复核本卡（战斗核心）；复核过后总装合批跑一次云端 `--mode full`（改了开战／退战／回合挂点，是全局链路）；小A 审战斗提示文字。
- 用户试玩说明：西游档穿上活动坐骑、红袜子进战斗就能看到效果：灵影骑手每回合第一个出手、我方全部在敌人前面；雪橇回合末随机两人回满并减伤；麋鹿王给敌人叠威压；麋鹿被打会顶回去；雪橇犬回合开始扑人撞晕；红袜子一场救一次命并全队回半血。F 卡的挂灯、之影、冻铃、姜饼人、冬青棘环这次也在完整战斗里生效了。
- 需要用户决定：见下「要 Kyo 定」。

### 要 Kyo 定

1. 占位数值（Kyo 已定先按占位上线，集中在 `xmas_mount_battle.gd` 顶部）：雪原冲撞几率 30%、伤害 1.5 倍、眩晕 1 回合；鹿角回击 0.8 倍、受治疗 ×0.3 两回合；冬王威压每层 −10%。
2. 平安夜挡哪些伤害：本卡定为「走伤害结算扣血的都算」（技能、普攻、反击、反射、模块直接伤害）；回合末持续伤害（中毒、ExtDoT、状态脚本扣血）不算。要连持续伤害也挡，得在 `ext_dot.gd` 和状态脚本扣血处各加一道，不在本卡独占文件里，可另开小单。
3. 平安夜要穿戴者活着才生效（穿戴者自己挨致命一击也算）；倒下的人身上的袜子不救别人。设计稿没写，我按常理定的。
4. 冬王威压只看状态免疫、不掷状态有效度：首领状态有效度普遍低，掷的话基本挂不上，跟「敌方全体每回合降低」的说法不符。

## 进度账

- 圣诞活动（西游档，天启篇零影响）：G 卡五只坐骑战斗特效、灵影先手、平安夜完成并验过；F 卡 7 个共用挂点接进完整战斗；一株莲霜木口径补上。剩 H（红袜吸取）、I（成就称号）等卡。

## 可优化（流程／工具／效率）

- 建议：`tests/xiyou_xmas_gear.gd` 的 `load_conflict_bag_first_*_second_to_bag` 是随机失败（掷出词条时读档后 `affixIds` 的 id 从 1492 变成 1492.0，按 JSON 字符串比对就不等；同一份代码本机连跑 3 次过 2 次，换回合并点的 battle_logic 也一样会出）。改成按 `int(id)` 比对即可，归 C 卡（T798）原执行方，几分钟的活。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XBattleLogic.next_subject` | 4 处（`git grep -nE 'next_subject\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 调用方 4 处逐处结论：取人改成 `pop_at(pick_index)`；非西游档、开关关、没有灵影骑手和平安夜先手时 `pick_index` 恒 0，等同原 `pop_front`；不掷随机数；`xiyou_otb` 34/34 通过。 |
| `XBattleLogic._execute_hp_damage` | 2 处（`git grep -nE '_execute_hp_damage\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 调用方 2 处逐处结论：只在西游档、目标是出战角色、出战队伍里有人穿红袜子、本场没用过、这一下确实打到 0 时把扣量改成留 1 点；其余原样返回；天启篇 `lethal_guard` 直通（专项 `tq.guard_passthrough`）。`xiyou_state_effects` 32816/32816、`xiyou_hangup_heartsteel` 100/100 通过。 |
| `XBattleLogic.apply`／`_die`／`end_turn`／`_start_turn_body`／`setup`／`end_battle` | apply 100 处（`git grep -nE '\.apply\(|[^_a-z]apply\(' -- …`，含别的类的同名方法）、_die 28 处（`git grep -nE '[^a-z_]_die\(' -- …`）、start_turn 8 处、end_turn 28 处（`git grep -nE '\.end_turn\(' -- …`，大多是别的模块自己的 end_turn） | 调用方逐处结论：只在函数末尾／原有挂点旁追加圣诞挂点，挂点内部先判西游档＋开关，天启篇与空档立即返回，不取随机数；`xiyou_battle_state_batch` 54/54、`xiyou_state_effects_tp` 544/544、`xiyou_tianqi_gear` 36/36、`xiyou_rules10` 90/90 通过。 |
| `XBattleLogic._lotus_strike`（经新 `_lotus_rate`） | 3 处（`git grep -nE '_lotus_strike\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 调用方 3 处逐处结论：只在施放者西游档穿天灾圣诞树时换属性倍率，其余仍是 `element_rate(6)`；`xiyou_rules10` 90/90、`xiyou_state_effects` 32816/32816 通过。 |
| `battle_scene.gd` 的 `otb.show_orders` | 8 处（`git grep -nE 'show_orders\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`，含定义 2 处） | 调用方 5 处改读 `XXmasMountBattle.project`，没有优先效果时原样返回原数组；只影响显示。没跑界面截图（见「截图」）。 |
| `XXmasMountBattle.ENABLED`／`PREEMPT`、`XXmasStockingBattle.ENABLED`（新开关） | 新增 | 关掉＝对应特效短路，照原逻辑；专项 `spirit.toggle_off_natural`、`eve.toggle_off` 验过。 |

### 霜木同化与各种结算的边界（T801 复核 P2-2 要求写清）

| 结算 | 走不走霜木同化 | 说明 |
| --- | --- | --- |
| 普通技能、普攻（经 `XDamage.calculate`） | 走 | F 卡已接（`damage.gd`）。 |
| 一株莲 7303 伤害段 | 走（只换属性） | 本卡 `_lotus_rate`：选系、穿透、雪绒减伤照霜木；这一段原本就只按回复量折算、不吃增伤，霜木 +50% 和按件转入的增伤也不加。 |
| 一株莲对队友的治疗段、其他治疗（伤害类型 3／4） | 不走 | 治疗原样。 |
| 脚本直扣（状态 Regenerate 脚本、ExtDoT、`gain_hp` 直接扣、user_param_damage） | 不走 | 不经伤害计算，没有「属性」可换。 |
| 固定结算（煤块投掷按最大生命、挂灯／之影的附加伤） | 挂灯、之影按 F 卡自带属性；煤块投掷无属性 | 都是 F 卡 `_deal_extra_damage` 走 `XDamage.calculate`，挂灯本身就是自然／寒冰。 |
| 机制即死（挂满树、加死亡状态） | 不走 | 不是伤害；平安夜同样不挡。 |

## 验证

### 本机（前台，全部 `--audio-driver Dummy`，Godot 同时最多 2 个）

- `xiyou_xmas_mount_battle`（新专项）：65/65
- `xiyou_xmas_gear_battle`：52/52（改夹具后；改前 51/52，原因见上）
- `xiyou_otb`：34/34
- `xiyou_battle_state_batch`：54/54
- `xiyou_state_effects_tp`：544/544
- `xiyou_tianqi_gear`：36/36
- `xiyou_elemental_king`：1107/1107
- `xiyou_xmas_trial`：70/70
- `xiyou_xmas_core`：59/59
- `xiyou_xmas_rewards`：74/74
- `xiyou_rules10`：90/90
- `xiyou_hangup_heartsteel`：100/100
- `xiyou_battle_drop`：19/19
- `xiyou_custom_damage`：145/145
- `xiyou_multi_element`：675/675
- `xiyou_state_effects`：32816/32816
- `xiyou_xmas_gear`：76/76 与 74/76 都出现过（随机失败，与本卡无关，见「可优化」）
- `语法检查.py`：1466 个 .gd，0 个问题
- `发行空壳.py check`：116 个脚本，1284 个函数都有
- `随机守卫.py`：119 个天启篇脚本没有未注明的全局随机

### 专项覆盖（派单验收点）

- 羁绊插队：我方中途插到队首照样先于敌方；敌方插到最前面也排在我方后面（`spirit.jump_*`）。
- 追加次数：骑手两次行动连着最先，各人次数不变（`spirit.order`）。
- 骑手死亡与控制：中途倒下剩下的回到自然顺序；被撞晕不生效（`spirit.rider_dead_*`、`spirit.rider_stunned_off`）。
- 偷袭：首回合队列里没有我方，灵影不加（`spirit.surprise_no_actor`）。
- 双雪橇／双麋鹿王：礼物雨仍两人、威压每回合一层（`gift.two_only`、`king.double_one_stack`）；双灵影只算一只、双红袜只救一次。
- 护盾足量：不触发、不耗次数（`eve.shield_enough_not_used`）。
- 机制即死：加死亡状态不挡（`eve.mechanism_death_not_blocked`）。
- 99 级先手：下回合排在灵影骑手前面，只管那一回合（`eve99.*`）。
- 整回合冒烟：灵影、雪橇、红袜、麋鹿王全挂上跑三回合，每回合骑手第一个出手，退战清账（`full.*`）。
- 天启篇零影响（`tq.*`）。

### 云端选测（`--affected`，基准 `0270b28329`，610 个场景，分 16 片）

- Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49575502548 （提交 `ecb3161176`，`gh run watch 49575502548 --exit-status` 前台等完：completed success；`云端选测.py wait` 汇总：610 个场景、16 片全部通过，最长一片 19.8 分钟；偶发（并行失败、单跑通过，按通过算）：xiyou_rift_alien_parts、xiyou_tianqi_enemy_ai_scene、xiyou_tianqi_seed_fix）

### 合入 T800 R1 之后（本机）

- 语法检查通过；`xiyou_xmas_mount_battle` 65/65、`xiyou_xmas_rewards` 86/86、`xiyou_xmas_gear_battle` 52/52、`xiyou_otb` 34/34。
- 上面那轮云端跑在合并 R1 之前的 `ecb3161176`；R1 的改动由 T800 自己的云端覆盖，本卡没再跑一轮云端。

## 截图

- 没截。只动了 OTB 条的数据来源（投影后的顺序），没有新界面；没有优先效果时显示与原来完全一样。

## 本分支提交

- `04a2b7834` Merge branch 'luiluu/t801' into luiluu/t802
- `8d2827d0b` T802 圣诞G：坐骑战斗、灵影先手、平安夜与 F 卡七个共用挂点接线；一株莲伤害段走霜木口径（T801 复核 P2-2）
- `ecb316117` T802 F 卡专项夹具：setup() 已接开场挂点，糖果护盾断言前先清零再单调一次
- `e624bad50`、`2ca8090a5` T802 交付单与云端结果
- `d778875f4` Merge branch 'luiluu/t800' into luiluu/t802（T800 R1）
