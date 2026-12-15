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

- 下一步（供 G 卡接线）：在 `modes/xiyou/battle/battle_logic.gd` 接入已预留的 7 个静态挂点（均内置西游档守卫、启封档零开销且不消耗随机流）：
  1. `XXmasGearBattle.battle_setup(self)` —— `setup()` 末尾（actors/enemies 就位后），返回开战日志；
  2. `XXmasGearBattle.turn_begin(self)` —— `_start_turn_body()` 排行动顺序 `_make_action_orders()` 之前（同 `XTianqiRunewordSigs.turn_begin`），返回姜饼人复活日志；
  3. `XXmasGearBattle.begin_action(self)` —— `_act_body()` 行动开始（可选，用于多段技能之影每目标只追一段）；
  4. `XXmasGearBattle.after_apply(self, u, skill, t, r)` —— `apply()` 末尾（同 `XTianqiBreaker.after_apply`），返回挂灯／之影／雪绒护手／漩涡触角日志；
  5. `XXmasGearBattle.on_actor_died(self, b)` —— `_die(b)` 处（`turn_end` 亦自带补扫双保险）；
  6. `XXmasGearBattle.turn_end(self)` —— `end_turn()` 末尾，返回姜饼人回血与冬青棘环周期日志；
  7. `XXmasGearBattle.end_battle(self)` —— `end_battle()` 清理本场运行态。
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
| `XDamage.action_elements` | 16 处（`git grep -nE 'XDamage\.action_elements[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 调用方 16 处逐处结论：新增前置分流 `XXmasGearBattle.override_action_elements(item, a)` 仅在西游档、穿戴天灾圣诞树 4101 且为伤害类行动（`damage.type in [1,2,5,6]`）时返回 `[6, 3]`，对其余角色、治疗技、无 `damage` 键技、天启篇档与空档一律返回 `[]` 走原路径；`xiyou_multi_element` 675/675、`xiyou_attack_element` 66/66、`xiyou_elemental_king` 1107/1107、`xiyou_state_effects` 32816/32816 全部通过。 |
| `XDamage._calculate`（经 `XDamage.calculate`） | 15 处（`git grep -nE 'XDamage\.calculate[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`） | 调用方 15 处逐处结论：新增 3 处西游圣诞逻辑（`pierce_by_element`、`choose_assimilation_element`、`incoming_element_mult`）均先守西游档与圣诞装备穿戴，对非穿戴者、治疗分叉与天启篇零变化；`xiyou_custom_damage` 145/145、`xiyou_tianqi_ledger` 86/86、`xiyou_tianqi_save` 82/82 全部通过。 |
| `XActorDamageHooks.module_parts`／`REST_TAGS` | 1 处（`git grep -nE 'XActorDamageHooks\.(capture\|module_parts)[[:space:]]*\(' -- '03_再刷重制_Godot/01_Godot工程/modes/*.gd'`，外部经 `XModuleRegistry.capture_facts` 调 `capture`） | 调用方 1 处逐处结论：末尾追加 `"xmas_gear"` 与 `XXmasGearBattle.damage_ops(item, a, b)`，保持 `MODULE_TAGS` 前 15 项次序与天启篇总账守卫不变，天启篇与非穿戴者恒返回 `[]`；`xiyou_tianqi_ledger` 86/86 通过。 |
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

## 本分支提交

- `00251bbe1` Merge branch 'luiluu/t796' into luiluu/t801（从 `luiluu/t798` 开出并合入 T796 R2）
- `0270b2832` T801 圣诞F：天灾圣诞树霜木同化按件去重与挂灯、圣诞老人之影与散件实战特效（留 G 卡挂点，天启篇零影响）
