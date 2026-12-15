# 交付：luiluu/t801

- 车道／工作者：T801 圣诞F 圣诞树之影四散件／小A（Gemini 4 Neon High）
- 状态：可合并
- 依据：D353～D374；设计稿 `重制设定/圣诞活动_v0.6_整理稿.md` 第三节、`重制设定/圣诞活动_歪松摇铃_整理稿.md`（冬青棘环四选一）；接口审 `协作交接/核查报告/圣诞_接口审_小o.md` P1-7、P2-6、3.4、第五节、第六节 F 行；设计审 `协作交接/核查报告/圣诞_设计审_小A.md` P1-3
- 底座：从 `luiluu/t798`（1c873170b，T798 R1）开出并合入 `luiluu/t796` 最新 R2（1b79d66f6，合并提交 00251bbe1）；未改动 `battle_logic.gd`、`actor.gd`、`state_effects.gd` 及 A/C 卡文件

## 变更记录草稿

## 2026-12-15 【小A·未经审查】T801 圣诞活动 F 卡：天灾圣诞树霜木同化与挂灯、圣诞老人之影与散件实战特效（dev.待定）

- 新增 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/xmas_gear_battle.gd`（`XXmasGearBattle`，含可回退开关 `ENABLED = true`）：
  - **表外注册（`XXmasRecords` 自动发现，永久常驻、仅西游档可见、零碰撞、共享表长不变）**：
    - 技能：`19701` 挂灯引爆、`19702` 圣诞老人之影、`19710` 煤块投掷；
    - 状态：`19701` 挂灯、`19703` 冻铃迟缓（敏捷 ×0.8，2 回合）、`19707` 姜饼苏生、`19709` 漩涡破甲（物防 ×0.8，1 回合）、`19713` 寒霜冰冻（`restriction = 4`，1 回合）。
  - **天灾圣诞树（Weapons 4101）**：
    - **霜木同化**：穿戴者所有伤害行动（`damage.type in [1,2,5,6]`，排除治疗 `3/4` 与无 `damage` 键技能）覆盖原元素、普通单系 `<DamageElements>` 转换与显式 `elements`，按目标对自然(6)／寒冰(3)的最终有效抗性择低抗者结算（同值固定取自然 6；不受固定减伤或其他增伤拉回高抗系）；自然／寒冰抗性穿透 +30%（复用 `XDamage.apply_resistance_pierce`：保吸收、低于 100% 不破完全免疫）；两系基础增伤占位 +50%；身上其他装备静态元素增伤（`yep.elementAmplify`＋`yep.elementMagnify`）**按件去重**转入自然、寒冰（每件取非自然/寒冰最高单系正值，逐目标元素只补超过该件已有自然/寒冰增伤的正差，全属性同值装补差为 0 零膨胀；仅扫 `stat_equips()`，不计光环与临时状态）。
    - **挂灯**：主动伤害命中敌人叠 1 层并同步 `19701` 状态计数，满 3 层清层引爆，按 `max(atk, mat) * 2.5`（占位）对敌方全体存活敌人造成自然／寒冰伤害，受递归深度守卫保护，绝不再叠灯或触发其他追加。
  - **圣诞老人之影（Armors 8205）**：主动伤害命中存活敌人时召唤圣诞老人，追加一段寒冰(3)伤害（`max(atk, mat) * 0.8` 占位；支持 `begin_action` 按次行动每目标去重只追一段；受递归守卫保护，不二次触发挂灯或自身）。
  - **四散件＋冬青棘环四选一**：
    - **冻铃（8207）**：开战 `battle_setup` 对存活敌人挂 `19703` 降敏 2 回合（尊重状态免疫／抗性）；
    - **雪绒护手（8208）**：受寒冰(3)伤害 ×0.7（占位，仅西游档、非吸收；并纳入霜木同化择系口径）；主动命中敌人 20%（占位）几率挂 `19713` 冰冻 1 回合（走本场 `_rule()` 随机流，尊重状态免疫／抗性）；
    - **姜饼人（8209）**：回合末随机给存活受伤队员回血 12%（占位，尊重挂树禁疗与 `rec`）；穿戴者倒下后下一回合 `turn_begin` 以 30% 生命复活，每场每穿戴者仅一次，退出战斗 `end_battle` 清账不跨场；
    - **枯冬青花冠（8210）**：按缺失生命比例线性提高出伤倍率（满血 ×1.0，残血最高 +60% 占位）；
    - **冬青棘环（8206，读取 `XXmasGear.holly_choice`）**：`0 煤块投掷`（每 3 回合末随机敌人受 15% 穿戴者最大生命固定伤）、`1 暖炉余温`（每 3 回合末血量比例最低存活队友回 15% 生命，尊重挂树禁疗与 `rec`）、`2 偷塞糖果`（开战全队 10% 最大生命护盾）、`3 漩涡触角`（普攻 12% 几率挂 `19709` 本回合物防 −20%）。
- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/damage.gd`：
  - `action_elements` 接入 `XXmasGearBattle.override_action_elements`（西游档穿天灾圣诞树伤害行动返回 `[6, 3]`）；
  - `_calculate` 接入 `pierce_by_element`（自然／寒冰 +30% 穿透）、霜木同化按目标有效抗性择系与 `eff_no_element` 分叉、以及雪绒护手寒冰承伤 `incoming_element_mult`。
- 修改 `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/actor_damage_hooks.gd`：
  - `REST_TAGS` 追加 `"xmas_gear"`，`module_parts` 末尾追加 `XXmasGearBattle.damage_ops(item, a, b)`（霜木同化 `elementAdd` 与枯冬青花冠 `finalMultiplier`）。
- 新增专项测试 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_xmas_gear_battle.gd`／`.tscn`（52 项）：覆盖表外注册隔离、霜木同化元素覆盖与按抗性择系、30% 穿透边界（抗性／免疫／100% 破免／吸收）、按件去重（全属性同值装零膨胀／单系／多系不等／混合正差／原生更高／光环与临时状态排除）、挂灯无递归、之影一段无递归、四散件与冬青棘环四选一、开关回退及西游↔启封零影响切换。
- 玩家可见：新增表外技能／状态名及战斗提示草稿（位于 `modes/xiyou/core/xmas_gear_battle.gd` 的 `_build_skill_*`、`_build_state_*` 与 `battle_text`），待小A 文字审；共用战斗挂点由 G 卡接入 `battle_logic.gd` 后完整实装进战局。

## 交接板

- 下一步（供 G 卡接线）：在 `modes/xiyou/battle/battle_logic.gd` 接入以下 7 个共用战斗挂点＋1 个脚本直伤辅助口（均内置西游档守卫、启封档零开销且不消耗随机流；本卡未碰 `battle_logic.gd`）：
  1. `XXmasGearBattle.battle_setup(self)` —— `setup()` 末尾（actors/enemies 就位后），返回开战日志；
  2. `XXmasGearBattle.turn_begin(self)` —— `_start_turn_body()` 排行动顺序 `_make_action_orders()` 之前（同 `XTianqiRunewordSigs.turn_begin`），返回姜饼人复活日志；
  3. `XXmasGearBattle.begin_action(self)` —— `_act_body()` 行动开始【**必接**】，递增行动序号并清本行动去重表，保证一次行动内多段技能下圣诞老人之影对同一目标至多追加一段；
  4. `XXmasGearBattle.after_apply(self, u, skill, t, r)` —— `apply()` 末尾（同 `XTianqiBreaker.after_apply`），返回挂灯／之影／雪绒护手／漩涡触角日志；
  5. `XXmasGearBattle.on_actor_died(self, b)` —— `_die(b)` 处（`turn_end` 亦自带补扫双保险）；
  6. `XXmasGearBattle.turn_end(self)` —— `end_turn()` 末尾，返回姜饼人回血与冬青棘环周期日志；
  7. `XXmasGearBattle.end_battle(self)` —— `end_battle()` 清理本场运行态；
  8. `XXmasGearBattle.direct_damage_element_rate(u, e, element, {"tianqi_logic": self})` —— 供 G 卡修复 P2-2（如 `_lotus_strike` 一株莲 7303 对敌实际伤害段等按元素有效度直算的脚本伤害段）时直接取霜木同化口径倍率 `{"assimilated": bool, "element": int, "rate": float}`。
- F／G 交界边界说明（供 G 卡联调核对）：
  - **脚本元素伤害段**（如 `battle_logic.gd:_lotus_strike` 一株莲 7303 的对敌附伤段）：不经 `XDamage.calculate`，需由 G 卡在 `_lotus_strike` 里把 `e.element_rate(element)` 换成 `float(XXmasGearBattle.direct_damage_element_rate(u, e, element, {"tianqi_logic": self}).rate)`（或改走共享伤害入口）；对友方的治疗段保持原样，不走霜木同化；
  - **固定结算**（`kind == "settled"`，如冬青棘环·煤块投掷 15% 最大生命固定伤）：在 `XDamage._calculate` 已短路直接返回固定值，不走元素抗性与霜木同化；
  - **治疗**（`damage.type in [3, 4]`）：在 `assimilation_on`、`damage_ops`、`after_apply` 全部排除，不走霜木同化，也不叠挂灯／触发之影；
  - **机制即死**（如噬冬古树挂满全队团灭、脚本直接 `_die`）：不走伤害计算，不触发霜木同化或攻击命中特效，由 G 卡保持原机制直判。
- 用户试玩说明：天灾圣诞树的霜木同化、雪绒护手寒冰减伤与枯冬青花冠低血增伤已直接生效于伤害计算；挂灯、圣诞老人之影追加、冻铃、护手冰冻、姜饼人回血与复活、冬青棘环周期特效待 G 卡接入 `battle_logic.gd` 后在完整战局中生效。
- 需要用户决定：见「要 Kyo 定」。

### 要 Kyo 定

以下数值按派单「占位数值 Kyo 已定先按占位上线、测完再调」暂定，均集中在 `modes/xiyou/core/xmas_gear_battle.gd` 顶部常量区，实测后可一键调整：
1. 天灾圣诞树自身自然／寒冰基础增伤 `TREE_ELEM_BONUS = 0.50`（+50%）；挂灯满 3 盏引爆倍率 `LANTERN_BURST_RATE = 2.50`（× `max(atk, mat)`）。
2. 圣诞老人之影寒冰追加倍率 `SHADOW_ICE_RATE = 0.80`（× `max(atk, mat)`）。
3. 冻铃降敏幅度 `BELL_SLOW_RATE = 0.80`（敏捷 −20%，2 回合）。
4. 雪绒护手寒冰承伤倍率 `SNOW_GLOVES_ICE_TAKEN = 0.70`（−30%），攻击冰冻几率 `SNOW_GLOVES_FREEZE_CHANCE = 0.20`（20%，1 回合）。
5. 姜饼人回合末随机回血比例 `GINGER_HEAL_RATE = 0.12`（12% 最大生命；复活生命已按设计稿定死 30%）。
6. 枯冬青花冠满额缺血增伤 `HOLLY_CROWN_MAX_BONUS = 0.60`（最高 +60%）。

## 进度账

- 圣诞活动（西游档，天启篇零影响）：F 卡天灾圣诞树（霜木同化按件去重＋挂灯）、圣诞老人之影、四散件与冬青棘环四选一实战模块与伤害接线完成并验过；共用战斗挂点留好签名待 G 卡接入 `battle_logic.gd`。

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XDamage.action_elements`（＋`element_reflect_rate`） | 16 处（`git grep -nE 'XDamage\.action_elements[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`）；`element_reflect_rate` 2 处 | 调用方逐处结论：新增可选默认参数 `options := {}`（全调用方向后兼容）并透传给 `XXmasGearBattle.override_action_elements(item, a, options)`；西游档下锁定元素技能（之影 19702）返回锁定系 `[3]`，穿戴天灾圣诞树 4101 的伤害行动返回 `[6, 3]`，其余角色、治疗技、无 `damage` 键技、天启篇档、空档与显式非西游战斗档一律返回 `[]` 走原路径；`xiyou_multi_element` 675/675、`xiyou_attack_element` 66/66、`xiyou_xmas_gear_battle` 63/63 全部通过。 |
| `XDamage._calculate`（经 `XDamage.calculate`，含 `matchup`／`conversion_id`／`original_elements`／`deck_physical`／`pass_attack`／`_calc_incoming`／`certain_incoming_applies`／`_flat_mitigation`／`_independent`／`_self_rates`） | 15 处（`git grep -nE 'XDamage\.calculate[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`）；辅助函数外部调用 5 处（`git grep -nE 'XDamage\.(matchup\|conversion_id\|original_elements\|deck_physical\|pass_attack\|certain_incoming_applies)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方逐处结论：新增 `_context_save(options)` 解析显式战斗档（`options.tianqi_logic.state` 优先、含 `null`，无则回落 `XState.current`），统一用于候选元素、霜木同化择系、目标抗性分支（`tq_elem`／`XBattler.element_rate_in`／`matchup`／守层者折算）与天启篇乘区／归池／明细／审计守卫；全部外部辅助函数均以可选默认参数向后兼容；对非穿戴者、治疗分叉与天启篇零变化；`xiyou_custom_damage` 145/145、`xiyou_multi_element` 675/675、`xiyou_xmas_gear_battle` 65/65、云端选测 327/327 全部通过。 |
| `XBattler.element_rate`（＋新增 `XBattler.element_rate_in`） | 27 处（`git grep -nE '\.element_rate[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`） | 调用方 27 处逐处结论：保持 `element_rate(e: int) -> float` 原单参签名不变（100% 兼容 `power.gd` 与 6 个测试子类覆写）；新增静态栈 `XBattler.element_rate_in(b, e, save_ctx)`，栈空时回落 `XState.current`、入栈时按显式战斗档判敌人天启牌组与角色抗性封顶，确保正式结算与霜木择系读到同一份战斗档；语法检查 1459/1459 零错、云端选测 327/327 全部通过。 |
| `XRimuru._before_cache_key` | 3 处（`git grep -nE '_before_cache_key[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`：`rimuru.gd` 内部 `cached_before`／`store_before`） | 调用方逐处结论：仅在预备帧缓存键前缀加入战斗档身份 `save_sig`（显式 `options.tianqi_logic.state` 优先，含 `null` 与 `XTianqi.active` 位），不改利姆露任何招式行为；同一战斗档内照常命中缓存，跨战斗档（同一行动帧先西游后启封）严格隔离走冷算；`xiyou_rimuru_perf` 68/68、`xiyou_xmas_gear_battle` 65/65 通过。 |
| `XModuleRegistry.capture_facts` | 1 处（`git grep -nE 'capture_facts[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/'`：`damage.gd:425`） | 调用方 1 处结论：捕获 `actorModules` 时将已有的 `options` 传给 `XActorDamageHooks.capture(item, a, b, options)`（与同函数相邻的 `XCatDamageHooks.capture`、`XRaceBattle.capture` 一致）；`xiyou_actor_modules` 56/56、`xiyou_tianqi_ledger` 86/86 通过。 |
| `XActorDamageHooks.capture`／`module_parts`／`REST_TAGS` | 1 处生产调用（`module_registry.gd:318`；另有测试直调均走默认参数 `options := {}`） | 调用方逐处结论：`capture` 与 `module_parts` 新增可选默认参数 `options := {}`，末尾 `XXmasGearBattle.damage_ops(item, a, b, options)` 读取同一份战斗档；保持 `MODULE_TAGS` 前 15 项次序与天启篇总账守卫不变，天启篇与非西游战斗档恒返回 `[]`；`xiyou_actor_modules` 56/56、`xiyou_tianqi_ledger` 86/86 通过。 |
| `XXmasGearBattle.ENABLED`（新开关） | 新增 | 关掉＝所有霜木同化、雪绒减伤、枯冬青花冠与战斗挂点短路回退原行为。 |

## 验证

### 本机（前台，全部 `--audio-driver Dummy`，Godot 同时最多 2 个）

- `xiyou_xmas_gear_battle`（新专项）：52/52
- `xiyou_multi_element`：675/675
- `xiyou_attack_element`：66/66
- `xiyou_custom_damage`：145/145
- `xiyou_state_effects`：32816/32816
- `xiyou_xmas_core`：59/59
- `xiyou_xmas_gear`：76/76
- `xiyou_tianqi_save`：82/82
- `xiyou_tianqi_ledger`：86/86
- `xiyou_elemental_king`：1107/1107
- `语法检查.py`：1459 个 .gd，0 个问题
- `发行空壳.py check`：116 个脚本，1284 个函数都有
- `随机守卫.py`：119 个天启篇脚本没有未注明的全局随机

### 云端选测（`--affected`，基准 `1c873170b5`，176 个场景，分 14 片）

- Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49534831252 （提交 `0270b28329`，`gh run watch 49534831252 --exit-status` 前台等完：completed success；`云端选测.py wait` 汇总：176 个场景、14 片全部通过，最长一片 9.8 分钟）

## 截图

- 底层伤害与战斗特效逻辑卡，无界面／美术变更，不涉及截图。

## R1 返修

依据私密仓 `协作交接/核查报告/T801_复核.md`（`b40beb2c`）与协调 R1 返修单，天启篇零改动，未碰 `battle_logic.gd`：

- **P2-1（之影追加段锁定寒冰＋多段去重）**：
  - `modes/xiyou/core/xmas_gear_battle.gd`：`_build_skill_shadow` 写入 `meta.xmasLockElement = 3`，新增 `locked_elements(item, options)` 与 `_tree_damage_on` 分离（锁定元素技能不走霜木同化，穿树时仍保留 30% 寒冰穿透且不破完全免疫）；`_deal_extra_damage` 支持 `extra_opts`，之影分支显式传 `{"xmas_keep_elements": true, "elements": [ELEM_ICE]}`；`damage.gd` 中 `explicit == null` 时对锁定元素技能自动视同显式元素，避免普通单系 `<DamageElements>` 转换改系。
  - `after_apply` 之影去重键改为 `get_instance_id()` 组合，并在源码注释与交付单中将 `begin_action(logic)` 标为 G 卡**必接**，保证一次行动内对同一目标至多追加一段。
  - 专项 `tests/xiyou_xmas_gear_battle.gd` 补齐 4 组用例：同穿圣诞树＋之影打寒冰免疫／自然正常目标（锁定寒冰、0 伤、1 层挂灯）、同穿打自然弱点目标（仍锁定寒冰）、单穿与同穿叠 `<DamageElements: 2>` 普通单系转换（均锁定寒冰）、同穿多段同目标＋多段多目标＋新行动恢复。
- **P2-2（一株莲绕过共享入口——归 G 卡 T802）**：
  - 本单不改 `battle_logic.gd`；F 侧在 `XXmasGearBattle` 新增 `direct_damage_element_rate(u, target, fallback_elem, options)` 辅助口并补单元测试，在上方「交接板」写清 G 卡 `_lotus_strike` 接法以及脚本直伤／固定结算／治疗／机制即死四类边界。
- **P2-3（同一次伤害计算统一战斗档）**：
  - `modes/xiyou/core/xmas_gear_battle.gd`：`_save_from_options` 当 `options.tianqi_logic` 显式存在且带有 `state` 属性时严格以 `lg.state` 为准（含 `state == null` 时不再误回落全局 `XState.current`），未传 `tianqi_logic` 时才回落 `XState.current`；`damage_ops` 接收 `options` 并透传给 `save_allowed` 与 `holly_crown_atk_rate`。
  - `modes/xiyou/core/damage.gd`：`action_elements`、`element_reflect_rate` 新增可选 `options := {}`，`_calculate` 统一把 `options` 传入 `action_elements(item, a, options)`。
  - `modes/xiyou/core/module_registry.gd` 与 `actor_damage_hooks.gd`：`capture_facts` 将 `options` 传给 `XActorDamageHooks.capture(item, a, b, options)` -> `module_parts(..., options)` -> `XXmasGearBattle.damage_ops(..., options)`。
  - 专项补齐显式启封战斗档 vs 全局西游档错位零泄漏（候选、火技结算、自然穿透、树＋花冠增伤、雪绒护手承伤开关开／关逐项一致）、显式空档逻辑 vs 全局西游档零泄漏、以及显式西游战斗档优先于全局空档／启封档的反向断言。
- **P2-4（v0.6 霜木择系口径确认与三组用例锁定）**：
  - 确认按 v0.6 设计稿口径：仅按目标两系最终有效抗性择低抗者，其他增伤与固定减伤不反转赢家（原实现方向正确）。
  - 专项补齐三组锁定用例：`p24_group1_resistance_changes_winner`（直接抗性、穿透后抗性、雪绒护手寒冰承伤均能改变赢家）、`p24_group2_bonus_cannot_flip_winner`（+500% 单系寒冰／自然增伤使单算反超，但自动择系仍锁定低抗系）、`p24_group3_flat_mitigation_cannot_flip_winner`（敌人挂 50000 自然／寒冰固定减伤状态使 `finish()` 单算为 0 而另一系 > 0，但自动择系仍锁定低抗系）。

### R1 验证

- **本机（前台，`--audio-driver Dummy`，Godot 同时最多 2 个）**：
  - `xiyou_xmas_gear_battle`：63/63（新增 11 项，零报错）
  - `xiyou_multi_element`：675/675
  - `xiyou_custom_damage`：145/145
  - `xiyou_attack_element`：66/66
  - `xiyou_actor_modules`：56/56
  - `xiyou_tianqi_ledger`：86/86
  - `语法检查.py`：1459 个 .gd，0 个问题
  - `发行空壳.py check`：116 个脚本，1284 个函数都有
  - `随机守卫.py`：119 个天启篇脚本没有未注明的全局随机
- **云端选测（`--affected`，提交 `89d8fe1868`，基准 `41c378926e`）**：
  - Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49575424227 （`云端选测.py wait` 通过：176 个场景、10 片全部通过，最长一片 13.5 分钟）

## R2 返修

依据私密仓 `协作交接/核查报告/T801_复核.md`「P2-3 复现及返修验收」（`6006b098`）与协调 R2 返修单（P2-1、P2-4 已过，仅窄修 P2-3 两条；未碰 `battle_logic.gd`，天启篇零改动，`rimuru.gd` 只加缓存键、不改招式行为）：

- **P2-3 条 1（目标抗性正式计算与择系统一显式战斗档）**：
  - `modes/xiyou/core/battler.gd`：保持 `element_rate(e: int) -> float` 原单参签名以兼容全工程子类覆写，新增静态作用域栈 `XBattler.element_rate_in(b, e, save_ctx)`；`element_rate(e)` 优先读取栈顶显式战斗档（空栈回落 `XState.current`），按显式战斗档判定 `XTianqiElements.deck_on(ctx_save)` 与 `XTianqi.active(ctx_save) and XTianqiLedger.ELEM_RESIST_CAP`。
  - `modes/xiyou/core/xmas_gear_battle.gd`：新增 `_target_base_element_rate(b, elem_id, options)`，经 `XBattler.element_rate_in(b, elem_id, ctx_save)` 读取目标基础抗性（仅天启战斗档才套守层者折算），供 `effective_target_resistance`（择系）与 `direct_damage_element_rate`（G 卡辅助口）共用。
  - `modes/xiyou/core/damage.gd`：新增 `_context_save(options)` 解析显式战斗档（与 `XXmasGearBattle._save_from_options` 同口径），正式结算的目标抗性分支（`tq_elem`、`map_element_id`、`element_rate_for`、`XBattler.element_rate_in`、守层者折算、`matchup`）及各天启篇乘区／归池／明细／审计守卫均以显式战斗档为准；所有辅助函数新增参数均带默认值向后兼容。
  - `tests/xiyou_xmas_gear_battle.gd`：新增 `p23_r2_explicit_xiyou_vs_global_tianqi_full_calc` 反向错位（显式西游／全局启封）完整计算用例，覆盖 `XBattleLogic._calculate_damage`、`XDamage.calculate`、`XXmasGearBattle.direct_damage_element_rate` 与雪绒护手受击，锁定自然 0.50／寒冰 0.55 木桩在全局切到启封档时仍选寒冰(3)、有效抗性倍率 `0.685`、`tianqiKind == ""`、活动增伤增量一致。
- **P2-3 条 2（利姆露预备帧缓存键加入战斗档身份）**：
  - `modes/xiyou/core/rimuru.gd`：仅在 `_before_cache_key` 加入战斗档身份 `save_sig`（显式 `options.tianqi_logic.state` 优先，含 `null` 与 `XTianqi.active` 位），不改利姆露任何招式行为；保证同一战斗档内照常命中缓存、跨战斗档绝不复用预备帧。
  - `tests/xiyou_xmas_gear_battle.gd`：新增 `p23_r2_rimuru_before_cache_save_isolated` 用例，在同一利姆露行动帧内先以显式西游写入预备帧缓存，再以显式启封对同一敌人目标与角色目标结算，断言结果（`element`、`resistance`、`bonus`、`terminal`、`value`）与关闭 `XRimuru.DAMAGE_CACHE` 的冷算逐项一致，且同西游档再次调用仍命中缓存。

### R2 验证

- **本机（前台，`--audio-driver Dummy`，`--jobs 2` 最多 2 个 Godot 并发）**：
  - `xiyou_xmas_gear_battle`：65/65（新增 2 项 R2 反例，零报错）
  - `xiyou_multi_element`：675/675
  - `xiyou_custom_damage`：145/145
  - `xiyou_actor_modules`：56/56
  - `xiyou_rimuru_perf`：68/68
  - `语法检查.py`：1459 个 .gd，0 个问题
  - `发行空壳.py check`：116 个脚本，1284 个函数都有
  - `随机守卫.py`：119 个天启篇脚本没有未注明的全局随机
  - `工具回归.py`：25/25 全部通过
- **云端选测（`--affected`，提交 `43016205d5`，基准 `79b9c308a8`）**：
  - Run：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/49588879017 （`云端选测.py wait` 通过：327 个场景、16 片全部通过，最长一片 14.1 分钟）

## 本分支提交

- `00251bbe1` Merge branch 'luiluu/t796' into luiluu/t801（从 `luiluu/t798` 开出并合入 T796 R2）
- `0270b2832` T801 圣诞F：天灾圣诞树霜木同化按件去重与挂灯、圣诞老人之影与散件实战特效（留 G 卡挂点，天启篇零影响）
- `41c378926` T801 交付单：圣诞F 天灾圣诞树霜木同化与挂灯、圣诞老人之影与散件实战特效
- `89d8fe186` T801 R1 返修：之影锁定寒冰、同次计算统一战斗档、锁定 v0.6 抗性择系用例并补 G 卡直伤辅助口
- `79b9c308a` T801 R1 交付单：追加 R1 返修节（P2-1/P2-3/P2-4 落地、G 卡必接与 P2-2 边界说明、本机与云端选测通过）
- `43016205d` T801 R2 返修：目标抗性路径统一显式战斗档、利姆露预备帧缓存键加入战斗档身份并补齐反例
