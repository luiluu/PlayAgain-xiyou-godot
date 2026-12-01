# 交付：luiluu/t644

- 车道／工作者：T644 T628 K-D 改型（cc，claude-opus-5-5＋medium，P8）
- 依赖：从 `main` `0ae4dc7a0` 切；与 T641（K-A）、T642（K-B）、T643（K-C）同改 `skill_rework.json` 的 `tune` 段，本单只在 `tune` 末尾新加 `T644` 一层，不碰别的层。
- 状态：可合并

## 变更记录草稿

## 2026-12-01 【cc·T644·未经审查】天启篇 K-D 改型：剑九可重复、释魂刀冷却、米拉准备 1 回合、拳一每拳 2（dev.待定）

- 依据：私密仓 `重制设定/天启篇_超强者系数口径_T628_v1.1.md`（`f2f03d12`）第二节、第六节第 3、4、5、7 件、第七节 K-D 行；Kyo 12-01 事项 125「全按推荐」。只管天启篇，西游档零改动（`XTianqiSkills.cards_on()` 守卫；专项 `xiyou_unchanged`）。不碰 `xufeng.gd`、`generated/db/Skills.json`。
- `skill_rework.json` 新覆盖层 `tune.T644`，叠在 D287 之后，开关 `XTianqiBase.TUNE_T644`（默认开；关掉＋`XTianqiSkills.reload_table()` 照 D287）。改了四招、一行角色：

| 招 | 改前（D287） | 改后（T644） | 纸面（含档，×2.5） |
| --- | --- | --- | --- |
| 9995 徐凤年 剑九 | 终式，冷却 99（每场一次），放完挂 10833 剑竭（下回合不能动），八段×物攻40% | 大招，冷却 6，不挂剑竭，八段×物攻75%，斩杀（目标生命＜30%）翻倍保留 | 15，满条件 30（大招上限） |
| 1 号普攻·徐凤年（`actors.152.attack1`） | 物攻×1 | 物攻2＋生命上限1%（R2，Kyo 12-01 定按剑一到剑八叠满 +95% 算纸面；R0／R1 是物攻3＋生命1%） | 5.625，叠满剑意 ×1.95 约 10.97（常规 8～11） |
| 10218 甚尔 释魂刀 | 普攻，无冷却，一段 物攻2 | 爆发，冷却 3，两段，每段 物攻3＋生命上限1% | 16.25（爆发 16～20），单段 8.125 |
| 10151 米拉 黑日焚界 | 开战预热 2 回合（Warmup 2），三段×(物攻4＋魔攻1)，卡上写「准备 2 回合，伤害 +50%」 | **每次施放前紧挨着准备 1 回合**（返修 R1：`prep`，见下；去掉开战预热），四段×(物攻3＋魔攻1)，卡上去掉 +50% | 每个目标 40（准备 1 回合放宽后主目标上限 41） |
| 9934 拳一 普通一拳 | 随机两敌，每拳 物攻3＋生命上限1% | 随机两敌不动，每拳 物攻2 | 每拳 5，木桩两拳 10（常规） |

- 代码（都在天启篇守卫里）：
  - `core/tianqi_skills.gd`：叠层名单加 `T644`；新增 `attack1_spec(a)`，`attack1_formula` 先读角色行 `attack1`，没写的照 `ATTACK1_SPEC`（只在 `attack1_applies`＝`cards_on` 之后走）。
  - `core/toji.gd`：新增 `shihun_hits()`，天启篇且 `TUNE_T644` 开着时释魂刀 2 段，否则照原版 1 段（`_tq()`＝`cards_on()` 守卫）。
  - `core/tianqi_base.gd`：开关 `TUNE_T644`。
  - 返修 R1：`core/tianqi_skills.gd` 新增 `_prep_change`，`change_to` 开头调（`cards_on` 守卫）：技能行 `prep {state, cast}`——身上没有准备状态、或是本回合才挂上的，这次行动换成准备招 `cast`（不出伤、不付本招魔法与冷却，放完挂 `state`）；有、且是之前回合挂上的，照常放本招并去掉状态。黑日焚界 `prep {state: 10834, cast: 10780}`：新招 10780「黑日焚界·蓄焰」（底子 2 号防御，去掉挂防御状态，`self_states` 挂 10834）、新状态 10834「蓄焰」（底子 31，2 回合、回合末减、战斗结束清）。准备后下一回合不放就过期，再选又是准备。`prep` 只写在 `tune.T644`，关开关就没有这一步。
  - 返修 R1：`core/toji.gd` `ai_profile` 释魂刀段数改读 `shihun_hits()`；`battle/smart_ai.gd` `_parts` 默认估值在天启篇重构技且是甚尔释魂刀时段数取 `XToji.shihun_hits()`，`tq_hits`（统一预览）对释魂刀同游云读档案段数。西游档、开关关时都是 1。
  - 返修 R1：`天启篇数据校验.py` 新增 `_attack1_shape`（`actors.<id>.attack1` 要字典、`damage` 字典、`stats` 非空字典且属性认识、正数，`coef` 正数）、`coef_integer_rules` 对 `attack1` 守整数／整数百分比、技能行 `prep` 结构与 `cast` 存在；`测试天启篇数据校验.py` 加 `SkillReworkT644` 6 条坏字段回归（damage 换数组、坏属性、小数权重、非字典、prep 缺字段、cast 不存在）。
  - `03_转换工具/天启篇数据校验.py`（`TUNE_KEYS`）、`天启篇漏项扫描.py`（`TUNE_ORDER`）加 `T644`，同游戏叠法。数据校验退出码 0。
- 专项：新增 `tests/xiyou_tianqi_t644.tscn` 36/36（四招规格与实打、徐凤年普攻正式＝预估、别人普攻照 ×1、回退、西游档；R1 加：黑日焚界经 `XBattleLogic.act`／`end_turn`／`start_turn` 真回合入口验第 1 回合准备不出伤不付魔法、同回合再选仍准备、下一回合放出 4 段并冷却 6、冷却好后又要先准备、准备隔一回合不放过期；甚尔释魂刀智能 AI 档案、默认估值、统一预览三处段数都是 2，开关关回 1）；`xiyou_tianqi_xufeng` 剑九段按开关分两态（开：八段、不挂剑竭、能动、冷却 6）；`xiyou_tianqi_phase4` 看 D189～D198 各层时连 T644 一起关；`xiyou_tianqi_t528` 释魂刀断言按开关分两态。
- 玩家可见：天启篇徐凤年剑九每 6 回合能再放、放完能接着行动；甚尔释魂刀改成两段、冷却 3 回合；米拉黑日焚界每次放之前要先蓄焰 1 回合（第一次选只蓄焰，下一回合再选才放出）；拳一普通一拳伤害降低。

## 卡面文字（待小A 文字审）

以下是本单写的玩家可见文字（技能说明框里 `\c[1]` 那几行和改了的表头），都是草稿：

- 9995 剑九：「效果：八段；目标生命低于30%时伤害翻倍」「伤害：每段 物理攻击×75%（斩杀时每段×150%）」「冷却：6回合」（删掉「放完自己1回合不能动」「每场战斗只能用一次」）
- 10218 释魂刀：「效果：两段；无视物防30%」「伤害：每段 物理攻击×3＋生命上限×1%」「冷却：3回合」；原表头「攻击次数：1」改「攻击次数：2」
- 10151 黑日焚界：「效果：黑龙形态；每次施放前先准备1回合（选它的这一回合只准备，下一回合再选才放出）；四段」「伤害：每个敌人每段 物理攻击×3＋魔法攻击×1」；原表头「准备时间：2回合」改「准备时间：每次1回合」、「攻击次数：1」改「攻击次数：4」
- （R2 无新增文字；徐凤年普攻无卡面系数）
- 10780 黑日焚界·蓄焰（新招，准备回合放的）：名字「黑日焚界·蓄焰」、战斗消息「开始凝聚黑日之焰！」、卡面「效果：黑日焚界的准备回合；下一回合再选黑日焚界即放出」
- 10834 蓄焰（新状态）：名字「蓄焰」、状态说明「下一回合可放出黑日焚界」、右下说明「黑日之焰正在凝聚。」
- 9934 普通一拳：「效果：随机两个敌人各一拳；回复20点TP」「伤害：每拳 物理攻击×2」
- 徐凤年普攻：1 号技能卡面共用，没改字（原版「攻击」卡不写系数）。

## 核查返修回应（小o 换家核 `be0219ea`：P1×1、P2×2、P3×1）

| 编号 | 改法与落点 | 回归 |
| --- | --- | --- |
| P1-1 黑日焚界没有每次准备 | 照 Kyo 定的 T628 第 3 件 A（每次施放紧挨着准备 1 回合、准备回合记 0）落成真准备：`XTianqiSkills._prep_change`＋10151 `prep`＋准备招 10780＋状态 10834，去掉开战预热（准备只靠 `prep`，不叠两层）。准备回合换招后不付黑日焚界的魔法和冷却，放出那回合才付；同一回合多次行动再选仍是准备，不能当回合蓄当回合放。智能 AI 在准备回合照旧按黑日焚界估值选它（下一回合再选就放出），没另改 AI。 | `xiyou_tianqi_t644` 的 `mira_usable_turn1`、`mira_prep_turn`、`mira_same_turn_still_prep`、`mira_cast_next_turn`、`mira_prep_again_after_cd`、`mira_prep_expires`、`mira_expired_preps_again`（真回合入口 `act`／`end_turn`／`start_turn`），`rollback` 验关开关后 `prep` 消失；`xiyou_mira_battle`、`xiyou_mira_dragon_art` 全过 |
| P2-1 智能 AI 少算一段 | `toji.gd` `ai_profile` 释魂刀 `hits` 读 `shihun_hits()`；`smart_ai.gd` `_parts` 天启篇释魂刀段数取 `shihun_hits()`，`tq_hits` 对释魂刀读档案段数。 | `shihun_ai_hits2`（档案 2、默认估值 2、统一预览 2、`tq_hits` 2）、`shihun_ai_hits_off1`（开关关 1），`xiyou_toji*`、`xiyou_smart_ai`、`xiyou_tianqi_smart_ai*` 全过 |
| P2-2 徐凤年普攻剑意口径 | 照核查意见不改数，两种口径见下面「徐凤年普攻纸面两种口径」，交协调给 Kyo 定或并进 K-C 实测。 | 不适用 |
| P3-1 校验器漏 attack1 | 见上「代码」第 3 条返修。 | `测试天启篇数据校验.py` `SkillReworkT644` 6/6，整份 185 OK；数据校验 0 |

## 徐凤年普攻纸面两种口径（P2-2；Kyo 12-01 已定 B，R2 落表物攻2＋生命上限1%）

普攻落表 物攻3＋生命上限1%（Σ权重 3.25，含档 ×2.5＝8.125）。剑一到剑八命中追加 2%、4%、6%、8%、10%、15%、20%、30%，学了都生效：

| 口径 | 剑意追加 | 纸面 | 在不在常规 8～11 |
| --- | --- | --- | --- |
| A：只算剑八 +30%（v1.1 第二节 3.25 的口径，本单交付按它落） | ×1.30 | 10.5625 | 在 |
| B：剑一到剑八叠满 +95% | ×1.95 | 15.84375 | 超 4.84375（比 A 多 5.28125） |

- 小o 探针八项全挂时主伤 8,956、追加 8,505（逐项取整，约 +94.96%），对得上 B。
- 若按 B 守常规上限 11，普攻 Σ权重要 ≤2.256（例如物攻2＋生命上限1%＝2.25，纸面 10.97）；或者把剑意追加算作「追击」另记（v1.1 §1.2 追击每回合 ≤3，B 的追加纸面 7.72 也超）。三条路都要 Kyo 定，本单没改数。

## 小A Neon 复核回应（R2，报告 `afba27fa`：P1-1 仍开、P2-3、P2-4、P3-2 新增）

| 编号 | 改法与落点 | 回归 |
| --- | --- | --- |
| P1-1 准备招白给先手和 TP | `skill_rework.json` 10780 加 `tp_gain: 0`、`fields.speed: 0`，覆盖防御底子的 speed 2000 与 tpGain 10。准备回合不再拉下回合先手，也不回 TP。 | `prep_skill_no_speed_tp`（记录 speed 0、tpGain 0）、`mira_prep_turn` 加 TP 不变断言 |
| P2-3 智能 AI 不懂准备 | `XTianqiSkills.prep_phase`（只读，判法同 `_prep_change`）分三态：`same`、`prep`、`ready`。`smart_ai.gd` `score_candidate` 遇 `same`（本回合刚准备过，同回合二动）直接 0 分；遇 `prep`（这次只会准备）时上下文带 `prepTurn`，`damage_utility` 不吃斩杀加分和本回合伤害尺度，并按 `PREP_DILUTE` 50% 摊薄（2 回合打出 1 次）；`choose` 算本回合伤害尺度和 `best_attack`（longFight 判定）时跳过 `prep`／`same` 的招。`ready` 照四段满伤估。 | `ai_same_turn_zero`、`ai_prep_phase_diluted`、`ai_low_hp_not_prep`（三敌 1 血、未准备时不选黑日焚界）。反向验证：去掉 `score_candidate` 这段后 `ai_same_turn_zero`、`ai_low_hp_not_prep` 都挂 |
| P2-4 打断与清理 | `rec_state` 新支持状态行 `restrict_remove`→`removeByRestriction`，10834 设 true，眩晕、睡眠、混乱时去掉蓄焰，净化后也得重新准备；`XTianqiSkills.prep_leave` 在 `battle_logic.tianqi_swap` 离场时去掉准备状态和 `xtq_prep_turn_*` 记号；`clear_marks`（开战、战后）一并清 `xtq_prep_turn_*`。 | `prep_state_restrict_remove`、`prep_broken_by_restrict`（睡眠后 10834 没了）、`prep_leave_clears`、`clear_marks_prep_meta`；`xiyou_tianqi_swap_init`、`xiyou_tianqi_swap_view` 全过 |
| P3-2 校验器缺口 | `coef_integer_rules` 对 `attack1` 补乘积有效系数（同技能行）；`prep.state` 要在 states、new_states 里，或是原表状态。 | `测试天启篇数据校验.py` `SkillReworkT644` 加 `test_attack1_product`、`test_prep_state_missing`，8/8，整份 187 OK |
| Kyo 12-01 徐凤年普攻 | 按剑一到剑八叠满 +95% 算纸面，`attack1` 从物攻3＋生命1% 降到物攻2＋生命1%：2.25×2.5×1.95＝10.97，在常规 8～11 内。 | `xu_attack1` 改按物攻2 断言 |

## 交接板

- 下一步：K-C（T643）量数时按这一层的纸面数标定；K-B（T642）合并后黑日焚界副目标按 ≤21 分算（本层全体每个目标都吃 40，比 D287 的 37.5 多一点，K-B 前副目标暂时超副目标上限）。
- 需要用户决定：
  1. **10164 终焉王权变空**（协调已另立 T655）：卡上效果是「黑日焚界准备回合减至1回合」，返修后开战预热没了、每次准备 1 回合由 `prep` 管，这个被动没用了（`mira.gd` `tq_battle_start` 只改预热，现在碰不到）。本单没动。
  2. **甚尔自动战斗**：释魂刀是甚尔第三形态的攻击指令。手动时冷却中「攻击」灰显，要切咒具或防御；**没开智能 AI 的自动战斗**按原版直接选攻击指令、角色行动不查冷却（`battle_logic.gd` 行动无效判断只对敌人），所以冷却中仍会放释魂刀。开了智能 AI 照可用性选，没问题。协调已另立 T654，本单没动。
  3. ~~徐凤年普攻剑意口径~~：Kyo 12-01 定按叠满 +95%，R2 已落表（物攻2＋生命1%）。

## 进度账

- 无（数值口径接线，量数在 K-C T643）

## 可优化（流程／工具／效率）

- 无

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiSkills.attack1_formula` | 1 处（`git grep -n 'attack1_formula' -- '*.gd'`，`core/formula_execution.gd:44`） | 调用方 1 处逐处结论：只在 `attack1_applies`（我方、1 号技能记录、`cards_on`）为真时调；没写 `attack1` 的角色规格仍是 `ATTACK1_SPEC`，结果逐位不变（专项 `others_attack1_x1`、`xiyou_tianqi_attack1` 全过） |
| `XToji` `start_action` 里释魂刀段数 | 1 处（`toji.gd` 自己，`action.count`） | 调用方 1 处逐处结论：西游档 `_tq()` 假，`shihun_hits()` 返回 1，同原版；`xiyou_toji`、`xiyou_toji_battle` 全过 |
| `XTianqiBase.TUNE_T644` | 新开关，读处 3 个（`tianqi_skills.gd` 叠层、`toji.gd` `shihun_hits`、测试） | 新加的，默认开 |
| `XTianqiSkills.data()` 叠层名单 | 1 处 | 多叠一层 `T644`，键只有 9995、10151、10780、10218、9934、actors.152 |
| `XTianqiSkills.change_to`（R1 开头加 `_prep_change`） | 1 处（`git grep -n 'XTianqiSkills.change_to' -- '*.gd'`，`battle/battle_logic.gd:2496`） | 调用方 1 处逐处结论：`_execute_body` 换招处；只有技能行写了 `prep` 才换（全表只有 10151，且只在 `tune.T644`），别的技能返回 null 照走原来的 `variants` |
| `XToji.ai_profile`（R1 释魂刀 hits） | 读处：`smart_ai.gd` `profile`／`tq_hits`、`smart_ai_profiles` 等（`git grep -n 'XToji.ai_profile' -- '*.gd'`） | 西游档 `shihun_hits()`＝1，同原值 1.0；天启篇且开关开才 2 |
| `XSmartAI.damage_utility`（R2 加 `prepTurn` 分支） | 调处多（`git grep -n 'damage_utility(' -- '*.gd'`） | 只有上下文带 `prepTurn` 才走新分支，只由 `score_candidate` 在 `prep_phase == "prep"` 时设；别处结果不变 |
| `XSmartAI.score_candidate`、`choose`（R2） | `score_candidate` 由 `choose` 等调 | `prep_phase` 在卡没开、技能没写 `prep` 时返回空串，原路不变（西游档、别的技能逐位不变；`xiyou_smart_ai` 5355 项全过） |
| `XBattleLogic.tianqi_swap`（R2 加 `prep_leave`） | 1 处入口 | `prep_leave` 只处理带 `xtq_prep_turn_*` 记号的角色，没有就什么都不做 |
| `XTianqiSkills.rec_state`、`clear_marks`（R2） | `rec_state` 由 XDB 状态记录取；`clear_marks` 开战、`finish` 调 | 新字段 `restrict_remove` 只 10834 写了；`clear_marks` 多清 `xtq_prep_turn_*` 前缀 |
| `XSmartAI._parts`、`tq_hits`（R1） | `_parts` 由 `safe_damage` 等估值入口调；`tq_hits` 只在 `_parts` 统一预览分支 | 新分支只认天启篇重构技＋甚尔＋释魂刀，其余走原路 |

## 验证

- 返修 R2 本机专项（`--headless --audio-driver Dummy`）22 个场景全过：`xiyou_tianqi_t644` 44/44、`xiyou_tianqi_xufeng`、`xiyou_tianqi_skills`、`xiyou_tianqi_phase4`、`xiyou_tianqi_t528`、`xiyou_toji`、`xiyou_toji_battle`、`xiyou_toji_eva`、`xiyou_mira_battle`、`xiyou_mira_dragon_art`、`xiyou_tianqi_attack1`、`xiyou_tianqi_smart_ai`、`xiyou_tianqi_smart_ai_eval`、`xiyou_smart_ai`、`xiyou_tianqi_balance`、`xiyou_garou_battle`、`xiyou_battle_stream`、`xiyou_gojo`、`xiyou_json_cache`、`xiyou_tianqi_swap_init`、`xiyou_tianqi_swap_view`、`xiyou_determinism`。数据校验 0、`测试天启篇数据校验.py` 187 OK、语法检查通过、发行空壳 check 0。
- 返修 R2 云端选测：通过，提交 `34768b3b6`（ci/luiluu/t644），基准 `1c6c65dac`，422 个场景、16 片；偶发 1 个（`xiyou_tianqi_enemy_ai_scene` 并行时失败、单跑通过，工具算通过）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46696321095
- 返修 R1 本机专项（`--headless --audio-driver Dummy`）22 个场景全过：`xiyou_tianqi_t644` 36/36、`xiyou_tianqi_xufeng`、`xiyou_tianqi_skills`、`xiyou_tianqi_phase4`、`xiyou_tianqi_t528`、`xiyou_toji`、`xiyou_toji_battle`、`xiyou_toji_eva`、`xiyou_mira_battle`、`xiyou_mira_dragon_art`、`xiyou_tianqi_attack1`、`xiyou_xufeng_t586`、`xiyou_tianqi_smart_ai`、`xiyou_tianqi_smart_ai_eval`、`xiyou_smart_ai`、`xiyou_tianqi_balance`、`xiyou_garou_battle`、`xiyou_tianqi_trumpet`、`xiyou_battle_stream`、`xiyou_gojo`、`xiyou_json_cache`、`xiyou_tianqi_shell_hide`。数据校验 0、`测试天启篇数据校验.py` 185 OK、`测试天启篇漏项扫描.py` OK、语法检查通过、发行空壳 check 0。
- 首轮本机专项（`07_开发环境/并行测试.py`，`--headless --audio-driver Dummy`）：`xiyou_tianqi_t644` 27/27；另 21 个全过：`xiyou_tianqi_xufeng`、`xiyou_tianqi_skills`、`xiyou_tianqi_phase4`、`xiyou_tianqi_t528`、`xiyou_toji`、`xiyou_toji_battle`、`xiyou_mira_battle`、`xiyou_tianqi_attack1`、`xiyou_xufeng_t586`、`xiyou_xufeng_t585`、`xiyou_xufeng_rework`、`xiyou_tianqi_smart_ai`、`xiyou_tianqi_balance`、`xiyou_garou_battle`、`xiyou_tianqi_trumpet`、`xiyou_tianqi_suit_template`、`xiyou_qiyu`、`xiyou_battle_stream`、`xiyou_gojo`、`xiyou_tianqi_shell_hide`、`xiyou_json_cache`（phase4、t528 第一轮挂，是它们关 D287 看下层时 T644 还开着，跟改后重跑过）。
- `03_转换工具/天启篇数据校验.py` 0；`测试天启篇数据校验.py` 179 OK；`测试天启篇漏项扫描.py` OK；`07_开发环境/语法检查.py` 通过；`07_开发环境/工具回归.py` 全过；`07_开发环境/发行空壳.py check` 0。
- 返修 R1 云端选测：通过，提交 `7812a4f95`（ci/luiluu/t644），基准 `d150a498a`，131 个场景、6 片；偶发 1 个（`xiyou_tianqi_brand` 并行时失败、单跑通过，工具算通过）：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46681411245
- 首轮云端选测：通过，提交 `9801927c9`（ci/luiluu/t644），基准 main `0ae4dc7a0`，117 个场景、16 片，`gh run watch` 前台等完 success：https://github.com/luiluu/PlayAgain-xiyou-godot/actions/runs/46674776445
- 没量数（量数口径：本卡不量数，量数在 K-C T643）。

## 本分支提交

- `280154796` WIP: T644 K-D 改型（tune.T644）
- `9801927c9` T644 专项跟改：phase4、t528
- `d150a498a` 交付单
- `7812a4f95` 返修 R1（小o 换家核 P1-1、P2-1、P3-1）
- `1c6c65dac` 交付单 R1
- `34768b3b6` 返修 R2（小A Neon 复核 P1-1、P2-3、P2-4、P3-2；Kyo 定徐凤年普攻）
- 交付单 R2（本条之后）
