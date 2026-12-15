# 交付：luiluu/t773-c2

- 车道／工作者：T773 启封替代武器 C2／小A（Gemini 4 Neon + high，职级 P8）
- 状态：可合并

## 变更记录草稿

## 2026-12-14 【小A·未经审查】T773 启封替代武器 C2：补齐余下 21 把破印兵器（共 24 把）、22～31 层掉落与 EV054 铸兵台（dev.待定）

- 依据：`00_项目管理/设计草稿/天启篇_专武撤除与替代武器_v0.2.md` 第三节、8.1、8.2 卡 C；D338、D339 卡 C2、D352（C1 三把样板数值不动留 T687）；基于 `main` `6910d1c7f`（dev.1078）。
- 玩家可见：启封篇补齐全部 24 把破印替代兵器（6 大流派方向 × 12 类武器各 2 把，同类异向）；22～27 层副本首领／深渊精英按层段掉落 65 级传说「试锋胚」，28～30 层守层者／深渊精英与 31 层德颜天守护者／超级 Boss 掉落 75 级不朽「破印阶」，30/31 层强敌掉落升阶材料「破印铁」；大厅人族首领 EV054 第 21 层解锁「铸兵」子页，支持以人道意志碎片定向铸造试锋胚，并以试锋胚＋人道意志碎片＋破印铁原地锻升为破印阶（保留已有吸取词条、宝珠与异化，吸取上限 1→2 槽）。
- 数据与实现：
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/breaker_weapons.json`：补齐余下 21 把兵器（共 24 把，`complete: true`），保持 D352 三把样板（斩风、钝锋、赤铜指虎）数值不动；新增表外材料 `iron_item: 3411`（破印铁）、`directions`、`craft_trial`（21 层解锁、40 人道意志碎片）与 `upgrade`（30 人道意志碎片＋6 破印铁）配置化定价；全部武器系数与参数为整数（附则 E）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_breaker_weapons.gd`：新增表外物品「破印铁」（`Items:3411`）与冰系持续伤状态「冻伤」（`States:10961`）（均仅 `XTianqi.active` 可见）；实现全部 21 把新兵器固有特效（飞蝗暗镖、掠影刃急影、连珠弩冷箭、裂山槌蓄势、破城高耗穿防、轰雷筒奇数溅射顺延、贯岳单段/蓄势穿防、断息残血斩杀回能、沉铁剑灰印禁暴转伤＋残血穿防、开膛斧损血增伤＋击倒下回合穿防、余烬枝异常减抗＋持续伤、万象残页换系增伤返耗、燃霜火冰取优弱点增伤＋灼烧/冻伤、千针匣减益计数增伤＋延回合、点星铳星标全队命中暴伤、无声录沉默/普攻防御援护＋普攻回蓝、清净杖普攻算技能驱散＋辅助返蓝、压阵枪生命/周期护盾/持盾增伤、穿云弩受疗护盾增幅＋护盾附加稳定伤受主攻上限封顶、镇海杵生命/全队扣血护盾、铁壁护腕双防/高血自动反击回血）；所有伤害增幅归入既有五池（①技能/全伤池 `normalAdd`、③伤害加成池 `finalAdd`、④爆伤池 `criticalAdd`），无视防御归入 `XTianqiLedger.def_ignore_summary` 总上限，派生攻击均走 `horseman_strike`＋`deriving` 守卫，不触发再释放、不自触发、不占黑印 5 招、不破 `EQUIP_EXTRA_HITS_CAP=1`；补齐 22～31 层掉落与 30/31 层破印铁发放、EV054 定向铸造与事务回滚原地升阶。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/tianqi_data/drop_table.json`：新增 `breaker_drop` 段，按层段与流派分摊 22～27 层试锋胚、28～30 层守层者/精英与 31 层德颜天 7 位守护者/超级 Boss（125/126/816/817/818/830/831）及守层者女娲（467）破印阶，以及 30/31 层破印铁掉落。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_secrets.gd`：大厅 EV054 菜单新增 21 层解锁「铸兵」子页，接入定向铸造试锋胚（6 方向分组）与原地破印升阶（预览吸取/宝珠保留与材料余量、事务回滚）。
  - `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_gear.gd`：`borrowed_base()` 补认 `item.has(XTianqiBreaker.FIELD)`，防止所借原版底模落入 `skill_rework.json["gear"]` 时误覆写破印兵器 `meta` 导致底子归零。
  - 公共战斗与数据口极薄调用（全部加 `XTianqiBreaker.on()`／`XTianqi.active` 守卫，西游档零改动）：`core/xdb.gd`、`core/actor.gd`、`core/battler.gd`、`core/damage.gd`、`core/tianqi_ledger.gd`、`core/tianqi_element_effects.gd`、`core/tianqi_qiyin_effects.gd`、`core/tianqi_qiyin_rule.gd`、`battle/battle_logic.gd`。
  - `03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：补全 24 把结构硬校验（24 把、12 类各 2 把、6 方向各 4 把、同类异向、全库＋七印零重名、`base_id` 合法、全整数系数、材料引用有效）与 `drop_table.json` `breaker_drop` 段 6 方向覆盖校验。
  - 单测：`tests/xiyou_tianqi_breaker.gd` 适配 24 把魔攻底模与双材料升阶（434/434）；新增 `tests/xiyou_tianqi_breaker_c2.gd`／`.tscn`／`.gd.uid`（117/117，含 R1 新增 17 条、R2 新增 7 条、R3 新增 2 条与 R4 新增 2 条 P1/P2 回归断言），覆盖全部 21 把机制、6 大方向七印克制、22～31 层掉落、EV054 全流程与事务回滚、48 份 `XHelpCard.detail_rows` 玩家详情探针、T687 全 24 把装配结算、全部战斗机制 P1 边界与西游档零改动。

## R1 返修（针对小o 换家核查 `6910d1c7f..187d1b312` 退回单）

本轮返修全部 7 条战斗机制 P1 及 2 条极小 P2（P2-1、P2-6），并在 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_breaker_c2.gd` 新增 `_r1_p1_regressions()` 共 17 条「去掉修复必红」的专项回归断言。

### P1-1～P1-7 逐条改法与回归断言

1. **P1-1 贯岳（`pierce_peak`）**：
   - **改法**：在 `battle_logic.gd` `_execute_body`（序列路与非序列路算完真实 `times`/`repeats`、含 `AgainUse`／七印攻次／角色包装后）新增薄调用 `XTianqiBreaker.note_exec(self, u, skill, exec_repeats, targets, is_seq)`；`tianqi_breaker_weapons.gd` 新增 `_seq_action_effects`（正确遍历 Dictionary 格式 `yepSeq` 各阶段 `ACTION EFFECT`）、`_wrap_hits_mult`（止戈环 `XTusu.segments`、宿傩 `XSukuna` 捌 2 段与终式多段）及 `_actual_exec_hits`（含甚尔 `XToji._count`、小猫剑圣 `XCat.casts`），将实际直接段数实时同步到主动帧 `f.planned_hits`；`_pierce_peak_ok` 同时校验 `int(f.hit_count) == 0` 且保留蓄势首招 `bool(f.poise_armed)` 例外并排除道具。
   - **新断言**：`p1_1_guanyue_again_use_2hits_no_bonus`（未蓄势下战神 2071 AgainUse 掷中 2 段均不吃 +18%／12% 穿防，1 段照吃）、`p1_1_guanyue_poise_2hits_keeps_bonus`（蓄势首招即使 AgainUse 掷中 2 段仍保留加成）。
2. **P1-2 连珠弩（`ally_bolt`）**：
   - **改法**：在 `note_exec` 与 `after_apply`（`missed/evaded` 早期返回前）共同登记队友主动单体攻击技能的实际敌方出手目标到 `f.cast_targets`，并全程加 `not XBattleLogic.is_item(skill)` 守卫排除伤害道具；`act_end` 优先取 `f.direct_targets[0]`、未命中/闪避时回退 `f.cast_targets[0]`，只要目标存活仍照常补射冷箭；保留目标已倒停手、每回合 2 次上限、派生入口不占黑印 5 招、不触发再释放。
   - **新断言**：`p1_2_lianzhunu_miss_still_bolts`（队友单体技 `successRate=0` 未命中仍补射冷箭并造成正伤）、`p1_2_lianzhunu_item_no_bolt`（单体伤害道具不触发连珠冷箭）。
3. **P1-3 万象残页（`elem_switch_bonus`）**：
   - **改法**：改用 `XDamage.action_elements(skill, a)`（兼容属性转换 `<DamageElements>`、多候选与无属性映射）实现 `_skill_effective_elements` 与 `_elem_switch_match`；`after_apply` 对非普攻非道具主动伤害技从 `r.best_row.element` 写入实际结算系 `f.settled_elem`；`act_end` 仅由非普攻主动伤害技写入 `un.this_elem`（普攻绝不覆写，无属性技记 0），并按实际结算系复核 15% 消耗返还；`end_turn` 无条件滚存 `un.last_elem = int(un.this_elem)` 并将 `un.this_elem` 归零（当回合未行动／空过／防御／仅放无属性招均将 `last_elem` 清为 0，不再沿用更早回合旧系）。
   - **新断言**：`p1_3_wanxiang_fire_idle_ice_no`（火→空过→冰不加伤不返耗）、`p1_3_wanxiang_noelem_resets`（冰→无属性招→火不加伤不返耗）、`p1_3_wanxiang_conversion_and_atk_guard`（同回合火技后普攻不覆写，`DamageElements:3` 把无属性技转为冰后触发换系 +15% 与返耗并把下回合基准记为冰）。
4. **P1-4 燃霜（`fire_ice_dual`）**：
   - **改法**：`damage.gd` 向 `extra_elements` 传入 `frame.noElement` 且仅在 `own_strike` 允许属性的直击追加火/冰候选；`weak_hit_add` 严格限定 `elem in [ELEM_FIRE, ELEM_ICE]`、非免疫且 `resistance > 0.0` 才给 +15%；`damage.gd` 在 `XTianqiBreaker.on()` 时于 `cands` 附记 `element`/`tianqiKind`、`battle_logic.gd` 写入 `_damage_record["breaker_cands"]`；`after_apply` 与 `_apply_fire_or_ice` 严格要求实际掉血 `hp_loss > 0.0`（零伤/全盾吸绝不触发、不强给 DOT 基数 1），经 `_pick_fire_or_ice_elem` 与实际伤害结算赢家系一致，并统一走元素抗性免疫、体质/种族免疫（`XTianqiElementEffects._immune`）与状态硬免疫（`_hard_blocked`）门禁。
   - **新断言**：`p1_4_ranshuang_non_fi_weak_no_bonus`（雷弱点不加伤、火冰弱点照加 +15%）、`p1_4_ranshuang_respects_no_element`（`frame.noElement == true` 不追加火/冰）、`p1_4_ranshuang_dual_immune_and_zero_hp_no_ailment`（火冰双免疫目标实战与直调均绝不挂灼烧/冻伤；全盾吸与 0 基数零掉血绝不挂异常）。
5. **P1-5 千针匣（`extend_debuff`）**：
   - **改法**：将每目标每回合限 1 次计数由佩戴者 `_unit` 移至战斗级 `_store(logic).extend_targets`（按 `extend_turn` 每回合重置），多名持匣者共享同一目标上限；`_extend_one_debuff` 严格过滤 `int(XDB.rec("States", id).get("autoRemovalTiming", 0)) in [1, 2]`（彻底排除 `autoRemovalTiming == 0` 等永久/无自动倒计时减益），并补加 `not XBattleLogic.is_item(skill)` 守卫。
   - **本场计时减益口径说明**：点星铳星标（`st.marks`）、余烬枝减抗（`st.res_down`）与七印疫（`qiyin:plague`）计入千针匣增伤种类（`_debuff_count`），但**不参与**回合延长候选；千针匣延长候选严格限定为 `autoRemovalTiming in [1, 2]` 且 `state_turns > 0` 的标准减益/持续伤害状态，以及 `buffs[i] < 0` 且 `buff_turns[i] > 0` 的能力减益。
   - **新断言**：`p1_5_qianzhen_two_holders_share_cap`（双持匣者同目标同回合只延 1 次）、`p1_5_qianzhen_skip_permanent_debuff`（永久减益不被选中且不浪费该目标本回合延长名额）。
6. **P1-6 开膛斧（`missing_hp_dmg`＋`kill_next_def_ignore`）**：
   - **改法**：新增 `_missing_hp_steps(hp, mhp, step_pct)`，对整数血量采用 64 位整数乘法比较 `lost_i * 100 >= step_pct * k * mhp_i`（大数/小数分支用 `mhp * 1e-9` 误差安全比较），彻底消除 `55/100` 浮点 `44.99999999999999` 少算一档；明确下回合首次主动攻击在出手（`_execute_body` `note_exec` 攻击开始）时立刻置 `un.next_pen_used = true` 消费穿防（`act_end` 兜底），即使未命中或被护盾全吸收也消费，不留给后续攻击重复领。
   - **新断言**：`p1_6_kaitang_exact_55pct_3steps`（`55/100` 精确得 3 档 +12%，`56/100` 得 2 档 +8%）、`p1_6_kaitang_miss_and_shield_consume_pen`（下回合首次攻击未命中或全盾吸后均已消费穿防）。
7. **P1-7 镇海杵（`party_loss_shield`）**：
   - **改法**：`tianqi_qiyin_rule.gd` `_lose` 改为返回实际扣血量 `maxf(0.0, before - b.hp)`，殉印与震印仅在累计我方 `XActor` 实际扣血 `actor_lost > 0.0` 时才调用 `XTianqiBreaker.on_party_mechanic_loss(logic, actor_lost)`；`on_party_mechanic_loss` 对 `actor_hp_lost <= 0.0` 直接短路返回不占冷却；`after_apply` 敌方群体攻击改按实际掉血 `r.get("hp_loss", r.get("hp", 0.0)) > 0.0` 计入 `enemy_hit_actors`（全盾吸不计）。
   - **新断言**：`p1_7_zhenhai_zero_loss_no_trigger_no_cd`（1 HP 震印星坠扣整为 0 与敌方群体全盾吸均不触发护盾、不占冷却，同回合真掉血仍可触发）。

### 顺手修与不修项说明（P2／P3）

- **已顺手修**：
  - **P2-1**：`XTianqiBreaker.has_new` 改为守卫 `on(XState.current)`，`XTianqiBreaker.ENABLED = false` 时表外 `3411`（破印铁）与 `10961`（冻伤）均不可查；新断言 `p2_1_disabled_hides_extra_recs`。
  - **P2-6**：穿云弩附加伤改用独立派生技能字典 `{"id": 0, "name": "穿云附伤", ...}` 并以 `XTianqiWeakAffix.push_kind(logic, DERIVED)`＋`deriving`＋`_hit_direct = false` 包裹 `horseman_strike`，避免混入弱者主动命中表，同时将带 `breaker_derived: true, breaker_label: "穿云附伤"` 的 hit 日志（及可能 `collapse`）通过 `f.extra_logs` 并入行动日志（保留 `r["breaker_shield_dmg"]` 兼容）；新断言 `p2_6_chuanyun_derived_log_and_no_weak_hit`。
- **不扩大改动面、口径说明留后续**：
  - **P2-2**（升阶补词条异常回滚时随机计数已先递增）：常规词条池远超 6 条，正常路径不触发；留后续随随机流重构统一处理。
  - **P2-3**（无声录援护目标与受疗倍率）：当前口径为全队存活成员（含自身）按血量比例最低者固定回复 6% 最大生命＋8 TP，不改现有口径，留后续按需要统一受疗入口。
  - **P2-4**（余烬枝持续伤害 +15% 范围）：当前口径覆盖天启篇元素灼烧／寄生、燃霜冻伤与七印疫病，未侵入原版 `XExtDot` 独立路径，留后续评估是否纳入。
  - **P2-5**（轰雷筒顺延条件）：当前实现按「上回合未放伤害技」顺延（默印沉默或纯辅助回合均顺延至下个偶数回合），与文案一致，留后续如要收紧再统一改文案与逻辑。
  - **P3-1 / P3-2**（冻伤说明敏捷 −5%、飞蝗同类伤害文案）：按 Kyo 12-09 规矩本轮不动文案，留后续文字审统一收口。

## R2 返修（针对小o R1 换家复核 `187d1b312..1a4bedcb5` 退回单）

本轮窄返修收口小o R1 复核查出的全部剩余 **5 条精确 P1**（P1-1 贯岳、P1-2 连珠弩、P1-3 万象残页、P1-4 燃霜、P1-6 开膛斧）及 **1 条演出残留（P2-6 穿云弩）**，并在 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_breaker_c2.gd` 新增 `_r2_p1_regressions()` 共 7 条「去掉修复必红」的专项边界回归断言（全场景由 106 条增至 113 条，113/113 全过）。

### 5 条 P1 与 P2-6 演出逐条改法与回归断言

1. **P1-1 贯岳（`pierce_peak`）**：
   - **改法**：`modes/xiyou/core/tianqi_breaker_weapons.gd` 的 `_actual_exec_hits` 不再忽略传入的 `targets` 列表，统计真实存活敌方目标命中总次数（含 `scope=4/5/6` 随机多击在仅剩 1 名敌人时对同目标的多次打击），乘以 `exec_repeats`、序列 `ACTION EFFECT` 数与角色段数包装；同步在 `_planned_hits` 中计入 `scope in [4, 5, 6]` 的 `scope - 2` 次随机打击，确保预览与实战口径一致，非蓄势下随机多击同一敌人首段也不吃 +18%／12% 穿防；蓄势首招例外照常保留。
   - **新断言**：`p1_1_guanyue_random_2hits_single_enemy_no_bonus`（`scope=4, repeats=1` 剩 1 名敌人且非蓄势时，2 段直击首段与次段均无 +18%／12% 穿防；蓄势防御切回合后首招仍保留加成）。
2. **P1-2 连珠弩（`ally_bolt`）**：
   - **改法**：行动帧新增 `resolved_targets` 字段，在 `after_apply`（`missed/evaded` 早期返回前）记录单体攻击技实际承接者（掩护生效时即掩护者）；`act_end` 按 `direct_targets → resolved_targets → cast_targets` 优先级取目标，不再把原指令目标留在首位压过掩护者，确保掩护生效且主技落空时冷箭精准补射向实际承接者（掩护者）。
   - **新断言**：`p1_2_lianzhunu_substitute_miss_bolts_protector`（原目标濒死、敌方掩护者承接主技且主技 `successRate=0` 落空时，冷箭精准射向掩护者而非原指令目标）。
3. **P1-3 万象残页（`elem_switch_bonus`）**：
   - **改法**：移除 `damage_ops` 中基于基础抗性预选元素的万象残页增伤，改为在 `modes/xiyou/core/damage.gd` 多候选循环决出唯一实际伤害赢家 `best` 后，仅在 `XTianqiBreaker.on()` 守卫下调用 `XTianqiBreaker.elem_switch_add(a, b, item, int(best.element), options)` 将 +15% 并入赢家行的 `normal`（①技能／全伤池）并按原浮点顺序重算赢家行数值（西游档零分配、零浮点顺序改动）；`act_end` 返耗经 `_resolved_skill_elem` 共用同一实际伤害赢家元素（未命中时按 `XDamage.preview_detail` 取同口径赢家），彻底杜绝增伤与返耗元素分歧或异系候选被强抬。
   - **新断言**：`p1_3_wanxiang_multi_cand_amp_same_winner_no_bonus_no_refund`（上回合火、本回合候选 `[冰(3), 火(2)]` 且两系抗性均为 1.0，带火系增幅 +20% 使实伤赢家仍为火时，正常伤害池倍率恒 1.00 且不返耗；改冰系增幅使实伤赢家变冰时，同步享 1.15 与 15% 返耗）。
4. **P1-4 燃霜（`fire_ice_dual`）**：
   - **改法**：收紧 `_pick_fire_or_ice_elem`，当 `best_row` 非空（正式结算路径）时严格要求实际伤害赢家本身就是火（2）或冰（3）且非免疫，非火／冰赢家（如虚空、雷、无属性等）胜出直接返回 0，绝不从落选候选里重挑挂灼烧／冻伤；同步清理 `damage.gd` 与 `battle_logic.gd` 不再需要的 `breaker_cands` 透传。
   - **新断言**：`p1_4_ranshuang_void_winner_no_burn_no_frost`（虚空 11 主系伤害严格胜过火／冰候选造成正掉血，连续 40 次实战绝不挂灼烧或冻伤）。
5. **P1-6 开膛斧（`missing_hp_dmg`＋`kill_next_def_ignore`）**：
   - **改法**：穿防消费仅绑定确认进入真正出手的 `note_exec`（且 `not targets.is_empty()`），删除 `act_end` 中凭原指令执行的兜底消费，确保天逆鉾封印等在 `note_exec` 前取消整段行动的绝不误消费穿防；`_missing_hp_steps` 彻底移除 `is_equal_approx` 与 `+ mhp * 1e-9` 容差，改用严格精确整数判定 `float(mhp_i) == mhp and float(hp_i) == clamped_hp` 配合 64 位整数乘法比较，非整数走严格无容差比较 `lost_f * 100.0 >= float(step_pct * kf) * mhp`。
   - **新断言**：`p1_6_kaitang_toji_suppress_keeps_pen`（击倒后下回合被天逆鉾封印 `XToji.SEAL` 取消行动无命中段，穿防仍保留 15%，随后真正攻击吃到 15% 穿防并归 0）与 `p1_6_kaitang_decimal_55_0002_is_2steps`（`55.0002/100` 损血 44.9998% 严格 2 档 +8%，`55/100` 精确 45% 为 3 档 +12%）。
6. **P2-6 穿云弩（及派生直伤）演出残留**：
   - **改法**：穿云弩附伤（及 `_derived_fixed`）派生技能字典补齐 `"animationId": 0` 避免 `battle_scene.gd:_show_hit` 缺键；穿云弩附伤、`_derived_fixed` 与 `_derived_attack_scaled` 在 `horseman_strike` 已置 `died=true` 时不再追加独立 `collapse` 事件（`if t.is_dead() and not bool(sh_r.get("died", false)):`），避免主攻留 1 HP、附伤击倒时双倒地演出。
   - **新断言**：`p2_6_chuanyun_anim_id_and_single_collapse`（主攻关闭暴击留 1 HP、穿云附伤击倒时，附伤命中含 `animationId` 与 `died=true`，行动日志无针对同目标的额外 `collapse`）。

## R3 返修（针对小o R2 换家复核 `1a4bedcb5..6b6f4d1bf` 退回单）

本轮极窄返修仅收口小o R2 复核剩下的最后 **1 项 P1（P1-3 万象残页落空元素预估）**，并在 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_breaker_c2.gd` 新增 `_r3_p1_regressions()` 共 2 条「去掉修复必红」的专项回归断言（全场景由 113 条增至 115 条，修复前两条新断言精准必红 113/115，修复后 115/115 全过）。

### P1-3 万象残页落空元素预估改法与回归断言

- **根因**：`_resolved_skill_elem`（`modes/xiyou/core/tianqi_breaker_weapons.gd`）在技能落空无实伤行时调用 `XDamage.preview_detail` 后读取 `prev.get("breakdown", {}).get("row", {})`，但 `XDamage.preview_detail`（`modes/xiyou/core/damage.gd`）此前仅返回 `value`/`criticalIf`/`tianqiKind`（不返回 `breakdown`/`row` 或 `element`），导致恒读空并退回首候选（如冰），令同系双选招火赢落空时误返 15% MP 且污染回合元素历史，进而导致下回合火系实伤命中误吃 +15% 与返耗；同时 `note_exec` 与 `after_apply` 的 `cast_targets`/`resolved_targets` 此前仅记录 `scope == 1` 单体技，群攻全员落空同样无法拿到目标。
- **改法**：
  1. `modes/xiyou/core/damage.gd`：`XDamage.preview_detail` 保持原有字段不变，补充返回实际结算赢家元素 `"element": int(row.get("element", 0))` 与 `"hasRow": not row.is_empty()`。
  2. `modes/xiyou/core/tianqi_breaker_weapons.gd`：`_resolved_skill_elem` 在落空无实伤行时带 `tianqi_logic`/`battleRound`/`vars` 调用 `XDamage.preview_detail`，只要 `bool(prev.get("hasRow", false))` 即直接返回 `int(prev.get("element", 0))`（不退回首候选）；`act_end` 仅算一次 `eff_elem` 并同时用于写入 `un.this_elem` 与万象残页返耗判定，确保绝对同口径；`note_exec` 与 `after_apply` 放开非普攻伤害技写入 `cast_targets`/`resolved_targets`（连珠弩在 `act_end` 仍保留 `scope == 1` 守卫），覆盖群攻全员落空场景。
- **新断言（修复前必红实测验证）**：
  - `p1_3_wanxiang_multi_cand_miss_keeps_winner_elem`（小o 指定固定两回合探针：1,000 MP、每招原耗 100 MP，上回合火系实伤→本回合双系候选 `[冰(3), 火(2)]` 且火增幅 +20% 使火为预估赢家并必定落空→`preview_detail.element == 2`、剩余 900 MP 且正确记火→下回合火系实伤命中→①池 `normal == 1.00` 且剩余 900 MP；去掉修复时精准失败 `[0, true, 915.0, 1.15, 915.0]`）。
  - `p1_3_wanxiang_aoe_miss_and_switch_winner`（群攻 `scope=2` 双系候选全员落空对照：火赢全员落空剩 900 MP 且下回合火系实伤①池 1.00、剩 900 MP；切冰增幅 +20% 使冰赢全员落空时正确返耗剩 915 MP 且下回合火系实伤①池 1.15、剩 915 MP；去掉修复时精准失败 `[915.0, 1.15, 915.0, ...]`）。

## R4 返修（针对小o R3 换家复核 `6b6f4d1bf..b643ae8b6` 退回单）

本轮极窄返修仅收口小o R3 复核发现的唯一剩余项 **P1-3 万象残页异赢家群攻全中 vs 全落空目标选取口径分岔**，并在 `03_再刷重制_Godot/01_Godot工程/tests/xiyou_tianqi_breaker_c2.gd` 新增 `_r4_p1_regressions()` 共 2 条「去掉修复必红」的异赢家群攻对照回归断言（全场景由 115 条增至 117 条；修复前两条新断言精准必红 115/117，修复后 117/117 全过）。

### P1-3 统一多目标行动赢家选取口径改法与回归断言

- **根因**：命中时 `after_apply`（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_breaker_weapons.gd:1578`）对每条有效实伤行覆盖写入 `f.settled_elem`，收尾采用**最后一条**有效实伤行；全落空时 `_resolved_skill_elem`（`03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_breaker_weapons.gd:1146`）顺序遍历 `tgts` 并在遇到第一条 `hasRow` 预估行即提前返回（取**第一条**）。当群攻中首目标冰胜、末目标火胜时，全中记火（900 MP、下回合火①池 1.00），全落空误记冰（915 MP、下回合火①池 1.15），返耗与下回合增伤一起分岔。
- **改法**：
  1. `03_再刷重制_Godot/01_Godot工程/modes/xiyou/core/tianqi_breaker_weapons.gd`：`_resolved_skill_elem` 改为逆序遍历承接目标列表（`for i in range(tgts.size() - 1, -1, -1)`），取**最后一条**带有效预估行（`hasRow == true`）的目标赢家元素，与 `after_apply` 逐段覆盖 `settled_elem` 取最后一条有效实伤行严格同口径。
  2. `note_exec` 与 `after_apply` 登记 `cast_targets`／`resolved_targets` 改为仅跳过连续重复目标（`is_empty() or not is_same(list[-1], t)`），既不影响连珠弩取首位 `bolt_tgts[0]`，又保证随机多击回头打到首目标（如 `[T0, T1, T0]`）时末目标顺序同样与 `after_apply` 严格一致。
- **新断言（修复前必红实测验证）**：
  - `p1_3_wanxiang_aoe_hetero_ice_fire_hit_vs_miss_consistent`（首目标冰胜、末目标火胜双系群攻全中 vs 全落空对照：上回合火系实伤后，两路均记火、群攻后均余 900 MP、下回合火命中①池均 1.00 且余 900 MP；去掉修复前全中 900/1.0/900、全落空 915/1.15/915 精准失败）。
  - `p1_3_wanxiang_aoe_hetero_fire_ice_hit_vs_miss_consistent`（反向对照：首目标火胜、末目标冰胜双系群攻全中 vs 全落空，两路均记冰、群攻后均余 915 MP、下回合火命中①池均 1.15 且余 915 MP；去掉修复前全中 915/1.15/915、全落空 900/1.0/900 精准失败）。

## 验收逐条核对（设计稿 8.2 卡 C 五条硬验收）

1. **样板先行与 24 把结构硬校验**：结构与五池通过，Kyo 看手感单据待核实。沿用 C1 三把样板（斩风、钝锋、赤铜指虎数值按 D352 未动）铺齐 24 把；`天启篇数据校验.py` 机检确认共 24 把、`wtypeId 1～12` 各恰好 2 把、6 方向各恰好 4 把、同类两把方向互异、与 `Weapons.json` 及 13 把七印武器全库零重名、固有特效全部归入既有五池与既定通道（Kyo 逐把看手感回执仍以项目记录为准）。
2. **装备攻次 +1 统一上限验证**：通过。`xiyou_tianqi_breaker.tscn`（434/434）全过，含 `EQUIP_EXTRA_HITS_CAP=1`、斩风＋红印＋连击＋特性 34 不叠加、以及伏黑甚尔／渡鸦／哈基米／黄泉回归。
3. **双阶数值边界与原地升阶**：通过。全 24 把试锋胚 65 级传说（5 词条／1 槽吸取）、破印阶 75 级不朽（6 词条／2 槽吸取），底子严格低于 80 级神话七印武器；EV054 铸兵台原地升阶保留已有吸取词条／宝珠／异化，补第 6 条不重复随机词条，吸取上限 1→2 槽，破印阶显示斜角球框，缺材料事务回滚不吞料。
4. **22～31 层投放与七印克制机制验证**：通过（R2＋R3＋R4 返修收口全部战斗机制 P1）。22～27 层副本首领／深渊精英按层段覆盖全部 6 方向试锋胚；28～30 层守层者／深渊精英及 31 层德颜天 7 位守护者/超级 Boss（125/126/816/817/818/830/831）与女娲（467）覆盖全部 6 方向破印阶；30/31 层强敌掉落破印铁（3411）；6 大方向核心克制与 R1/R2/R3/R4 全部边界回归（贯岳随机多击与蓄势、连珠弩掩护落空补射、万象残页实伤与落空单/多目标异赢家严格同口径、燃霜严格火冰赢家、千针匣双持与永久状态、开膛斧封印取消与小数边界、镇海杵零掉血守卫）全部实测通过。
5. **汇入 T687 复量准备就绪**：输入清单与 24 把结算就绪，全角色穿戴与实际复量交 T687。`xiyou_tianqi_breaker_c2.tscn` 中 `_t687_readiness()` 使用 `c_tier.gd` 同口径装配全部 24 把破印阶并运行战斗与 `XDamage.preview_detail`（探针使用 `keep_unequippable=true` 夹具验证全 24 把结算），24/24 出伤正常且 `XTianqiLedger.violations` 为空；下方附 T687 复量新基线输入清单（不提前调怪，全角色自然穿戴与复量交 T687）。

## T687 复量新基线输入清单

- **总体口径**：与卡 B（7 槽、12 进攻特效上限、传说起 1～3 槽吸取）合入后，T687 必须废弃 v0.17 的旧纸面估数，按新配装基线统一重算进攻面、总涨幅、超÷弱≤3.5 与「不死队」防守对照；本单不提前调怪。
- **D352 保留项**：斩风（+1 攻次／6 段 +12%）、钝锋（禁暴必中／10% 暴击转 3% 上限 25%）、赤铜指虎（普攻算技能／回 10 TP + 5% MP）数值未改，统一留 T687 复量标定。
- **需重点标定项**：
  - **穿云弩（`chuanyunnu`）**：护盾附加稳定伤害起点数为 `shield_pct=25`（当前护盾 25%）、`atk_cap_pct=50`（上限自身主攻 50%，并同乘天启档位出伤倍率 `XTianqiCombat.damage_mult`），留 T687 按护盾流实测标定。
  - **全 24 把破印兵器起点数清单（6 方向 × 12 类，试锋胚 65 级传说 5 词条/1 槽吸取，破印阶 75 级不朽 6 词条/2 槽吸取，全部为整数系数）**：
    1. 连段与追击：斩风（剑）、飞蝗（暗器，15% 暗镖×2）、掠影刃（匕首，急影 3% 敏/4% 伤×4 层）、连珠弩（弓弩，70% 冷箭×2）
    2. 重击与蓄势：裂山槌（钝器，蓄势 +20% 伤/+15 TP）、破城（斧，高耗无视 12% 防/+15% 伤）、轰雷筒（枪械，奇数 +18% 伤/25% 溅射）、贯岳（矛，单段或蓄势 +18% 伤/无视 12% 防）
    3. 无暴破甲与斩杀：钝锋（太刀）、断息（匕首，<35% 血 +20% 伤/击倒回 15% MP + 15 TP）、沉铁剑（剑，禁暴转伤上限 +25%/<40% 血无视 10% 防）、开膛斧（斧，每损 15% 血 +4% 上限 20%/击倒下回合无视 15% 防）
    4. 元素共鸣与异常：余烬枝（法杖，异常对应系 −10% 抗/持续伤 +15%）、万象残页（书，换系 +15% 伤/返耗 15%）、燃霜（太刀，火冰取优弱点 +15%/35% 挂 2 回合灼烧或冻伤）、千针匣（暗器，每减益 +5% 上限 20%/技能延 1 回合）
    5. 普攻特化与战术回转：赤铜指虎（拳套）、点星铳（枪械，星标 2 回合全队命中 +10%/暴伤 +15%）、无声录（书，沉默或普攻防御援护最低血队友 6% HP + 8 TP/普攻回自身 10% MP）、清净杖（法杖，普攻算技能 50% 驱散/辅助返蓝 12%）
    6. 厚血承伤与援护：压阵枪（矛，生命 +10%/开战及每 3 回合 8% 护盾/持盾 +12% 伤）、穿云弩（弓弩，受疗与护盾 +10%/护盾 25% 附加伤上限主攻 50%）、镇海杵（钝器，生命 +10%/全队扣血施加自身 5% 护盾 2 回合冷却）、铁壁护腕（拳套，双防 +10%/>50% 血受击反击 80% 普攻并回 5% 血×2）
- **定价占位（可配置）**：EV054 定向铸造试锋胚 40 人道意志碎片；原地升阶 30 人道意志碎片＋6 破印铁（3411）；30 层强敌掉 1～2 破印铁、31 层强敌掉 2～3 破印铁。

## 验证与测试

- **没跑云端**：本单按小A派单红线不跑云端 CI，全部在本机前台逐项跑完专项、C1 回归、西游档确定性、EV054 商店、全武器吸取、七印效果与底子回归、发行空壳、数据校验与交付自检（全部带 `--audio-driver Dummy`）。
- **实测通过清单（R4 返修后全量前台串行复跑，全部带 `--audio-driver Dummy`，不跑云端 CI）**：
  - `res://tests/xiyou_tianqi_breaker_c2.tscn`：**117/117**（原 89 条＋R1 新增 17 条＋R2 新增 7 条＋R3 新增 2 条＋R4 新增 2 条万象残页异赢家群攻全中 vs 全落空同口径回归断言）
  - `res://tests/xiyou_tianqi_breaker.tscn`：**434/434**（24 把双阶生成/底子/吸取槽/低于七印＋C1 攻次封顶含甚尔/渡鸦/哈基米/黄泉＋黑闪/反击/流萤＋升阶 300 轮＋西游档隔离）
  - `res://tests/xiyou_determinism.tscn`：**372/372**（西游档确定性零回归）
  - `res://tests/xiyou_tianqi_gongfa_shop.tscn`：**42/42**（大厅 EV054 商店回归）
  - `res://tests/xiyou_tianqi_t794_qiyin_base.tscn`：**16/16**（`borrowed_base` 底子保护回归）
  - `python3 03_再刷重制_Godot/03_转换工具/天启篇数据校验.py`：退出码 0（全部通过，未传私密参数文件时数值测算对照按工具默认跳过）
  - `python3 03_再刷重制_Godot/07_开发环境/发行空壳.py check`：退出码 0（116 个脚本，1266 个函数都有）
  - `python3 03_再刷重制_Godot/07_开发环境/交付自检.py`：退出码 0
  - 五个指定 Godot 场景合计 **981/981** 全过；C2 初版另已跑通 `xiyou_t771_weapon_rework` 137/137、`xiyou_tianqi_weapon_absorb` 81/81、`xiyou_tianqi_qiyin_effects` 71/71（R1/R2/R3/R4 未触及上述三项关联模块）。

## 交接板

- 下一步：由协调方派小o（gpt-6.2-sol high）换家核查 `luiluu/t773-c2`；核过并入后，卡 A/B/C 全部齐活，即可进入 T687 拆旧顶＋全角色复量（带 24 把破印兵器新基线）。
- 用户试玩说明：启封档 21 层起可在大厅人族首领 EV054「铸兵」处定向铸造 24 把 65 级试锋胚，或以试锋胚＋人道意志碎片＋破印铁原地锻升为 75 级不朽破印阶（保留吸取词条与宝珠）；22～27 层副本首领/深渊精英掉落试锋胚，28～31 层强敌掉落破印阶，30/31 层精英掉落破印铁。
- 需要用户决定：无（数值起点数与穿云弩系数留 T687 复量阶段统一标定）。

## 进度账

- 启封替代武器（T773 卡 C）：C1 样板（3 把）→ C2 全铺（24 把＋22～31 层掉落＋EV054 铸兵台＋校验与单测全绿），100% 完成待换家核查。

## 可优化（流程／工具／效率）

- 已做：将 `XTianqiGear.borrowed_base(item)` 扩展至覆盖破印兵器（`item.has(XTianqiBreaker.FIELD)`），根治所借原版武器底模落入 `skill_rework.json["gear"]` 时覆盖 `meta` 导致攻防归零的潜伏隐患（关闭 `QIYIN_OWN_NOTE` 可回退，已由 `xiyou_tianqi_t794_qiyin_base` 16/16 与 `xiyou_tianqi_breaker` 434/434 验证）。

## 动了的共用函数和开关

| 函数／开关 | 调用方 N 处（附 grep 命令） | 逐处结论 |
| --- | --- | --- |
| `XTianqiBreaker.act_end` | 3 处（`git grep -nE 'XTianqiBreaker\.act_end\s*\(' -- '*.gd'`） | 调用方 3 处逐处结论：`battle_logic.gd` 改为 `logs.append_array(XTianqiBreaker.act_end(self, started, skipped))` 接收派生战斗日志；`tests/tianqi_qiling.gd` 与 `tests/tianqi_qiling_words.gd` 仍用单参 `act_end(lg)`，新签名提供默认参数 `started := true, skipped := false` 完全向后兼容。 |
| `XTianqiBreaker.damage_ops` | 1 处（`git grep -nE 'XTianqiBreaker\.damage_ops\s*\(' -- '*.gd'`） | 调用方 1 处逐处结论：`core/actor_damage_hooks.gd:63` 唯一生产调用方，全部返回 `op == "add"` 归入既有五池（`normalAdd`/`finalAdd`），西游档与开关关时返回 `[]`，不新开乘区。 |
| `XTianqiBreaker.upgrade` | 1 处（`git grep -nE 'XTianqiBreaker\.upgrade\s*\(' -- '*.gd'`） | 调用方 1 处逐处结论：`core/tianqi_secrets.gd` 铸兵台与单测调用；改为先校验与试填第 6 条词条再扣材料，异常时完整回滚元数据与名称不吞料。 |
| `XTianqiGear.borrowed_base` | 5 处（`git grep -nE 'borrowed_base\s*\(' -- '*.gd'`） | 调用方 5 处逐处结论：`tianqi_skills.gd:670` 与 `tianqi_gear.gd:1487` 及测试；扩认 `item.has(XTianqiBreaker.FIELD)` 只跳过破印兵器走原版 `gear_view`/`elem_amp_view`，七印与普通装零变化（`xiyou_tianqi_t794_qiyin_base` 16/16 全过）。 |
| `XTianqiLedger.def_ignore_summary` | 6 处（`git grep -nE 'def_ignore_summary\s*\(' -- '*.gd'`） | 调用方 6 处逐处结论：`core/damage.gd:550` 生产口与专项单测；仅并入 `breaker_ign` 进 `minf(cap, ...)` 总上限，未穿破印兵器或西游档时 `breaker_ign == 0.0` 零影响。 |
| `XTianqiSecrets.ev54_menu` / `run_ev54` | 9 处 / 3 处（`git grep -nE 'ev54_menu\s*\(\|run_ev54\s*\(' -- '*.gd'`） | 调用方 12 处逐处结论：仅在 `XTianqiBreaker.on(s)` 时追加「铸兵」入口，不改既有「修习功法／传承法宝／神武装备／深渊秘传」标签与顺序；`xiyou_tianqi_gongfa_shop` 42/42 与 `xiyou_t771_weapon_rework` 137/137 全部通过。 |
| `XTianqiElementEffects.dot_record` / `tick_dot` | 14 处 / 7 处（`git grep -nE 'dot_record\s*\(\|tick_dot\s*\(' -- '*.gd'`） | 调用方 21 处逐处结论：`dot_record` 仅乘 `XTianqiBreaker.dot_mult(src)`（未穿余烬枝或西游档恒 1.0）且仍受 5% 上限；`tick_dot` 末尾仅结算挂有 `ST_FROSTBITE`（10961）的单位，无该状态直接返回。 |
| `XTianqiQiyinEffects.plague_tick` | 2 处（`git grep -nE 'plague_tick\s*\(' -- '*.gd'`） | 调用方 2 处逐处结论：在既有 `dot_dealt_pct` 加法槽中叠加 `XTianqiBreaker.dot_bonus_pct(src)`（未穿余烬枝恒 0），不改变原有公式结构（`xiyou_tianqi_qiyin_effects` 71/71 全过）。 |
| `XTianqiQiyinRule.start_turn` | 4 处（`git grep -nE 'XTianqiQiyinRule\.start_turn\s*\(' -- '*.gd'`） | 调用方 4 处逐处结论：仅在献祭／星坠对我方造成机制扣血后调用 `XTianqiBreaker.on_party_mechanic_loss(logic)`，未穿镇海杵返回 `[]`，不改原有扣血与日志。 |
| `XBattler.shield_effect_bonus` | 29 处（`git grep -nE 'shield_effect_bonus\s*\(' -- '*.gd'`） | 调用方 29 处逐处结论：末尾加 `XTianqiBreaker.shield_effect_bonus(self)`（未穿穿云弩或西游档恒 0.0），与原有真气金身／流萤装甲同口径叠加。 |
| `XTianqiBreaker.note_exec` | 2 处（`git grep -nE 'XTianqiBreaker\.note_exec\s*\(' -- '*.gd'`） | 调用方 2 处逐处结论：`battle_logic.gd` `_execute_body` 序列路（行 2979）与非序列路（行 3004）在确定真实执行段数与目标后调用，同步贯岳真实直接段数、记录连珠弩单体出手目标并消费开膛斧首次攻击穿防；西游档或开关关闭时直接返回。 |
| `XTianqiBreaker.extra_elements` / `weak_hit_add` / `on_party_mechanic_loss` | 2 处 / 3 处 / 6 处（`git grep -nE '(extra_elements\|weak_hit_add\|on_party_mechanic_loss)\s*\(' -- '*.gd'`） | 新增尾部可选默认参数（`no_element := false`、`item := {}`、`actor_hp_lost := 1.0`），向后兼容全部既有调用方；生产口（`damage.gd`、`tianqi_qiyin_rule.gd`）均传入新实参严格收紧边界。 |
| `XTianqiBreaker.elem_switch_add` | 1 处（`git grep -nE 'XTianqiBreaker\.elem_switch_add\s*\(' -- '*.gd'`） | 调用方 1 处逐处结论：`core/damage.gd:602` 在多候选循环决出实际伤害赢家 `best` 后仅在 `XTianqiBreaker.on()` 守卫下调用，将万象残页 +15% 并入赢家行的①池 `normal`；西游档与开关关时零分配、零浮点乘法顺序改动。 |
| `XDamage.preview_detail` | 13 处（`git grep -nE 'preview_detail\s*\(' -- '*.gd'`，共 14 行含 1 处定义） | 调用方 13 处逐处结论：`battle_eval.gd`、`damage.gd:preview_hit`、`rimuru.gd`、`tianqi_breaker_weapons.gd` 及 5 个测试脚本；返回值仅新增 `element`（实际赢家元素 ID，无伤害明细行时 0）与 `hasRow`（是否有伤害明细行），原有 `value`/`criticalIf`/`tianqiKind`/`_batch_report` 零改动，全部既有调用方完全向后兼容，`xiyou_determinism` 372/372 零回归。 |
| `XDB.rec`／`XActor.param_rate`／`XActor._sparam_now`／`XDamage._calculate`／`XBattleLogic`（`setup`／`_start_turn_body`／`end_turn`／`pay_skill_cost`／`item_hit`／`grant`） | 核心热路径薄调用 | 所有新增调用均在 `XTianqiBreaker.on()`／`XTianqi.active` 守卫下执行，未佩戴对应破印兵器或西游档均直接短路返回中性值（0／1.0／原列表／空数组）；`xiyou_determinism` 372/372 全过验证西游档零差异。 |

## 我不同意的地方

1. **穿云弩护盾附加稳定伤害的量级防爆**：设计稿仅写「按自身攻击力设合理上限防纯血爆表」，但天启篇角色攻击力在进入伤害计算前须乘天启档位出伤倍率 `XTianqiCombat.damage_mult(a, b)`（含 `K`）。若护盾附加稳定伤害直接取 `min(护盾×25%, 攻击×50%)` 而不乘 `damage_mult`，在缩血环境下会绕过 `K` 造成数值爆表。本单已统一乘 `XTianqiCombat.damage_mult(a, b)`，与直伤同量级；起点系数（25%／上限主攻 50%）已登记至 T687 复量清单待标定。
2. **破印兵器底模免受 `skill_rework.json["gear"]` 改写**：C1 仅在 `elem_amp_view` 放行破印兵器，未在 `XTianqiGear.borrowed_base` 放行；铺开 24 把后，所借原版底模中 1089／1362／1564 命中 `skill_rework.json["gear"]`，导致 `stat_list` 视图攻防归零。本单直接在 `XTianqiGear.borrowed_base` 统一放行 `item.has(XTianqiBreaker.FIELD)`，彻底根治此类底模冲突。

## 本分支提交

- `1c8a84d4d` T773 启封替代武器 C2：补齐 21 把破印兵器（共 24 把）、22～31 层掉落与 EV054 铸兵台
- `187d1b312` T773 C2：补充单测 `.gd.uid` 与交付单
- `1a4bedcb5` T773 C2 R1返修：修复7项战斗机制P1（贯岳/连珠弩/万象残页/燃霜/千针匣/开膛斧/镇海杵）与P2-1/P2-6
- `6b6f4d1bf` T773 C2 R2返修：收口剩余5项战斗机制P1（贯岳/连珠弩/万象残页/燃霜/开膛斧）与P2-6演出残留
- `b643ae8b6` T773 C2 R3返修：修复P1-3万象残页落空元素预估并补固定两回合回归
- 本提交（R4 返修）：收口小o R3 复核唯一剩余项 P1-3 万象残页异赢家群攻全中 vs 全落空口径分岔（`_resolved_skill_elem` 逆序取末目标预估赢家与 `after_apply` 末条实伤严格同口径，`cast_targets`/`resolved_targets` 保留末目标顺序，补正反向异赢家群攻全中/全落空回归断言，更新交付单）
