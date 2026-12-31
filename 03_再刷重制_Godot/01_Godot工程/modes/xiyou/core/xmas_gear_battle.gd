class_name XXmasGearBattle
extends RefCounted
## 【小A·T801·未经审查】圣诞活动 F 卡：天灾圣诞树武器、圣诞老人之影与散件实战特效（D353～D374）。
## 依据：重制设定/圣诞活动_v0.6_整理稿.md 第三节、圣诞活动_歪松摇铃_整理稿.md（冬青棘环四选一）、
## 协作交接/核查报告/圣诞_接口审_小o.md P1-7、P2-6、3.4、第五节、第六节 F 行、圣诞_设计审_小A.md P1-3。
##
## 覆盖装备与机制（全部仅西游档生效，天启篇与空档零影响）：
## 1. 天灾圣诞树（Weapons 4101）：
##    - 霜木同化：穿戴者所有伤害（不含治疗 3/4）转为自然(6)/寒冰(3)双属性，按敌人两系中有效抗性较低的那系结算（同值固定取自然 6），
##      自然与寒冰抗性穿透 +30%（复用 XDamage.apply_resistance_pierce：保吸收、低于 100% 不破完全免疫），自身两系增伤提高（占位 +50%）；
##      身上其他装备的静态元素增伤（yep.elementAmplify / elementMagnify）按件去重转入自然、寒冰：
##      每件取最高非自然/寒冰单系正值，逐目标元素只补超过该件已有自然/寒冰增伤的正差，全属性同值装零膨胀，不算光环与临时状态。
##    - 挂灯：主动伤害命中敌人叠 1 层（19701），满 3 层引爆，按穿戴者 max(atk, mat) 基准对敌方全体造成自然/寒冰伤害，无递归。
## 2. 圣诞老人之影（Armors 8205）：攻击命中存活敌人时召唤圣诞老人，追加一段寒冰(3)伤害，只附加一段、严格无递归。
## 3. 冻铃（Armors 8207）：开战时摇铃，敌方全体敏捷降低 2 回合（状态 19703，占位 -20%）。
## 4. 雪绒护手（Armors 8208）：受到的寒冰伤害降低（占位 -30%）；攻击命中敌方有几率冰冻 1 回合（状态 19713，占位 20%）。
## 5. 姜饼人（Armors 8209）：回合结束随机给存活受伤队员回血（占位 12% 最大生命，尊重挂树禁疗与 rec）；
##    穿戴者倒下后，下回合开始以 30% 生命复活，每场战斗每穿戴者仅一次（退出战斗清除，不跨场）。
## 6. 枯冬青花冠（Armors 8210）：生命越低攻击/出伤越高（缺失生命比例线性增幅，满额占位 +60%）。
## 7. 冬青棘环（Armors 8206，四选一 meta.xmas_holly）：
##    - 0 煤块投掷：每 3 回合末向随机存活敌人造成穿戴者最大生命 15% 的固定伤害（无递归）；
##    - 1 暖炉余温：每 3 回合末给我方生命比例最低的存活队员回复 15% 最大生命（尊重挂树禁疗与 rec）；
##    - 2 偷塞糖果：开战时我方全体获得 10% 最大生命护盾；
##    - 3 漩涡触角：普攻命中 12% 几率使目标本回合物防 -20%（状态 19709）。
##
## 给 G 卡预留的 battle_logic.gd 共用挂点签名（本卡不改 battle_logic.gd）：
## - XXmasGearBattle.battle_setup(logic) -> Array          # setup() 末尾，actors/enemies 就位后
## - XXmasGearBattle.turn_begin(logic) -> Array            # _start_turn_body() 排行动顺序之前
## - XXmasGearBattle.begin_action(logic) -> void           # _act_body() 行动开始【必接，保证一次行动内多段技能对同一目标之影至多追加一段】
## - XXmasGearBattle.after_apply(logic, u, skill, t, r) -> Array  # apply() 末尾
## - XXmasGearBattle.on_actor_died(logic, b) -> void       # _die(b) 处（turn_end 亦补扫双保险）
## - XXmasGearBattle.turn_end(logic) -> Array              # end_turn() 末尾
## - XXmasGearBattle.end_battle(logic) -> void             # end_battle() 清理本场运行态
## - XXmasGearBattle.direct_damage_element_rate(u, target, fallback_elem, options) -> Dictionary  # 供 _lotus_strike 等按元素有效度直算的脚本伤害段套用霜木同化口径
##
## 可回退开关：ENABLED = false 时全部伤害覆盖、增伤与战斗挂点直接短路。

static var ENABLED := true

const ELEM_ICE := 3
const ELEM_NATURE := 6
const ASSIM_ELEMENTS := [ELEM_NATURE, ELEM_ICE]
const DEATH_STATE := 1

## 战斗态挂在 XBattleLogic 的 meta 键（严禁跨战斗／跨存档静态留存）
const META := "xmas_gear_battle"

## 表外追加技能与状态号（位于 XXmas.SKILL_RANGE / STATE_RANGE 19701～19740，零碰撞）
const SKILL_HOLLY_COAL := 19710       # 冬青棘环·煤块投掷固定伤害
const STATE_HOLLY_VORTEX_DEF := 19709 # 冬青棘环·漩涡触角（XXmas.STATE_HOLLY_BASE，物防 -20%）
const STATE_SNOW_FREEZE := 19713      # 雪绒护手·冰冻（1 回合不能行动）

# ==== 数值常量（已定项按设计稿，占位项 Kyo 定先按占位上线、测完再调） ====
const TREE_RES_PIERCE := 30.0          # 已定：天灾圣诞树自然／寒冰抗性穿透 30%
const TREE_ELEM_BONUS := 0.50          # 占位：天灾圣诞树自带自然／寒冰伤害提高 +50%
const LANTERN_MAX_STACKS := 3          # 已定：挂灯满 3 盏炸开
const LANTERN_BURST_RATE := 2.50       # 占位：挂灯引爆倍率 × max(atk, mat)
const SHADOW_ICE_RATE := 0.80          # 占位：圣诞老人之影追加寒冰伤害倍率 × max(atk, mat)
const BELL_SLOW_RATE := 0.80           # 占位：冻铃降敏倍率（-20%，2 回合）
const BELL_SLOW_TURNS := 2             # 已定：冻铃持续 2 回合
const SNOW_GLOVES_ICE_TAKEN := 0.70    # 占位：雪绒护手受到寒冰伤害倍率（-30%）
const SNOW_GLOVES_FREEZE_CHANCE := 0.20 # 占位：雪绒护手攻击冰冻几率 20%
const GINGER_HEAL_RATE := 0.12         # 占位：姜饼人回合末随机回血 12% 最大生命
const GINGER_REVIVE_HP_RATE := 0.30    # 已定：姜饼人下回合 30% 生命复活（每场一次）
const HOLLY_CROWN_MAX_BONUS := 0.60    # 占位：枯冬青花冠满额缺血增伤 +60%
const HOLLY_COAL_HP_RATE := 0.15       # 旧稿已定：煤块投掷 15% 穿戴者最大生命固定伤（每 3 回合）
const HOLLY_HEARTH_HEAL_RATE := 0.15   # 旧稿已定：暖炉余温 15% 最大生命回血（每 3 回合）
const HOLLY_CANDY_SHIELD_RATE := 0.10  # 旧稿已定：偷塞糖果开战全队 10% 最大生命护盾
const HOLLY_VORTEX_CHANCE := 0.12      # 旧稿已定：漩涡触角普攻 12% 几率
const HOLLY_VORTEX_DEF_RATE := 0.80    # v0.6 已定：漩涡触角物防 -20%
const HOLLY_PERIOD_TURNS := 3          # 旧稿已定：煤块投掷／暖炉余温每 3 回合

## 挂树禁疗标记键（与 D 卡 XXmasTreeBattle.HUNG_META 同名，避免硬依赖 D 卡）
const _TREE_HUNG_META := "xmas_tree_hung"


# ==== 表外记录注册（XXmasRecords 自动发现调用，幂等） ====

static func xmas_register_records() -> void:
	if not ENABLED:
		return
	XXmasRecords.register_rec("Skills", XXmas.SKILL_LANTERN_BURST, _build_skill_lantern(), true)
	XXmasRecords.register_rec("Skills", XXmas.SKILL_SHADOW_ICE, _build_skill_shadow(), true)
	XXmasRecords.register_rec("Skills", SKILL_HOLLY_COAL, _build_skill_coal(), true)
	XXmasRecords.register_rec("States", XXmas.STATE_LANTERN, _build_state_lantern(), true)
	XXmasRecords.register_rec("States", XXmas.STATE_BELL_SLOW, _build_state_bell_slow(), true)
	XXmasRecords.register_rec("States", XXmas.STATE_GINGER_REVIVE, _build_state_ginger_revive(), true)
	XXmasRecords.register_rec("States", STATE_HOLLY_VORTEX_DEF, _build_state_holly_vortex(), true)
	XXmasRecords.register_rec("States", STATE_SNOW_FREEZE, _build_state_snow_freeze(), true)


static func _base_skill(id: int, name: String, elem_id: int, scope: int, multi_elems: Array = []) -> Dictionary:
	var rec := {
		"id": id,
		"name": name,
		"description": "",
		"iconIndex": 0,
		"animationId": 0,
		"stypeId": 0,
		"scope": scope,
		"occasion": 1,
		"speed": 0,
		"successRate": 100,
		"repeats": 1,
		"tpGain": 0,
		"hitType": 0,
		"mpCost": 0,
		"tpCost": 0,
		"requiredWtypeId1": 0,
		"requiredWtypeId2": 0,
		"message1": "",
		"message2": "",
		"messageType": 1,
		"note": "",
		"meta": {},
		"effects": [],
		"damage": {
			"type": 1,
			"elementId": elem_id,
			"formula": "Math.max(a.atk, a.mat)",
			"variance": 0,
			"critical": false,
			"custom": false,
			"formulaGd": "maxf(a.atk, a.mat)",
			"formulaProgram": {},
		},
	}
	if not multi_elems.is_empty():
		rec["yep"] = {"multipleElements": multi_elems.duplicate()}
	return rec


static func _build_skill_lantern() -> Dictionary:
	return _base_skill(XXmas.SKILL_LANTERN_BURST, "挂灯引爆", ELEM_NATURE, 2, [ELEM_NATURE, ELEM_ICE])


static func _build_skill_shadow() -> Dictionary:
	var rec := _base_skill(XXmas.SKILL_SHADOW_ICE, "圣诞老人之影", ELEM_ICE, 1)
	rec["meta"] = {"xmasLockElement": ELEM_ICE}
	return rec


static func _build_skill_coal() -> Dictionary:
	return _base_skill(SKILL_HOLLY_COAL, "煤块投掷", 0, 1)


static func _base_state(id: int, name: String, traits: Array, min_turns: int, max_turns: int, auto_timing: int, restriction := 0) -> Dictionary:
	return {
		"id": id,
		"name": name,
		"iconIndex": 0,
		"restriction": restriction,
		"priority": 60,
		"motion": 1 if restriction >= 4 else 0,
		"overlay": 0,
		"removeAtBattleEnd": true,
		"removeByRestriction": false,
		"autoRemovalTiming": auto_timing,
		"minTurns": min_turns,
		"maxTurns": max_turns,
		"removeByDamage": false,
		"chanceByDamage": 100,
		"releaseByDamage": false,
		"removeByWalking": false,
		"stepsToRemove": 100,
		"message1": "",
		"message2": "",
		"message3": "",
		"message4": "",
		"messageType": 1,
		"traits": traits,
		"note": "",
		"meta": {},
		"effects": [],
	}


static func _build_state_lantern() -> Dictionary:
	return _base_state(XXmas.STATE_LANTERN, "挂灯", [], 1, 1, 0, 0)


static func _build_state_bell_slow() -> Dictionary:
	return _base_state(
		XXmas.STATE_BELL_SLOW,
		"冻铃迟缓",
		[{"code": 21, "dataId": 6, "value": BELL_SLOW_RATE}],
		BELL_SLOW_TURNS,
		BELL_SLOW_TURNS,
		2,
		0
	)


static func _build_state_ginger_revive() -> Dictionary:
	return _base_state(XXmas.STATE_GINGER_REVIVE, "姜饼苏生", [], 1, 1, 0, 0)


static func _build_state_holly_vortex() -> Dictionary:
	return _base_state(
		STATE_HOLLY_VORTEX_DEF,
		"漩涡破甲",
		[{"code": 21, "dataId": 3, "value": HOLLY_VORTEX_DEF_RATE}],
		1,
		1,
		2,
		0
	)


static func _build_state_snow_freeze() -> Dictionary:
	return _base_state(STATE_SNOW_FREEZE, "寒霜冰冻", [], 1, 1, 2, 4)


# ==== 档身份与装备穿戴判定 ====

static func _save_from_options(options := {}):
	if options is Dictionary:
		var lg = options.get("tianqi_logic")
		if lg != null:
			var st = lg.get("state")
			if st is XState:
				return st
			if lg is Object and "state" in lg:
				return null
	return XState.current


## 当前上下文是否为允许圣诞装备实战特效的西游档（显式 s 优先，其次 options.tianqi_logic.state，最后 XState.current）
static func save_allowed(s = null, options := {}) -> bool:
	if not ENABLED or not XXmasGear.ENABLED:
		return false
	var target_save = s if s != null else _save_from_options(options)
	return XXmas.is_xiyou_save(target_save)


static func _logic_ok(logic) -> bool:
	return ENABLED and XXmasGear.ENABLED and logic != null and XXmas.is_xiyou_save(logic.state)


static func _equips_of(b: XBattler) -> Array:
	if not (b is XActor):
		return []
	var ax := b as XActor
	return ax.call("stat_equips") if ax.has_method("stat_equips") else ax.equip_list()


static func has_gear(b: XBattler, kind: String, base_id: int) -> bool:
	if not (b is XActor):
		return false
	for eq in (b as XActor).equip_list():
		if not (eq is Dictionary):
			continue
		var k := str(eq.get("kind", "weapon" if eq.has("wtypeId") else "armor"))
		var bid := int(eq.get("base", eq.get("id", 0)))
		if k == kind and bid == base_id:
			return true
	return false


static func holly_choices_of(b: XBattler) -> Array:
	var out: Array = []
	if not (b is XActor):
		return out
	for eq in (b as XActor).equip_list():
		if not (eq is Dictionary):
			continue
		var k := str(eq.get("kind", "weapon" if eq.has("wtypeId") else "armor"))
		var bid := int(eq.get("base", eq.get("id", 0)))
		if k == "armor" and bid == XXmas.ARMOR_HOLLY_RING:
			var ch := XXmasGear.holly_choice(eq)
			if ch >= 0 and not out.has(ch):
				out.append(ch)
	return out


static func _is_damage_item(item) -> bool:
	if not (item is Dictionary):
		return false
	var dmg = item.get("damage")
	if not (dmg is Dictionary):
		return false
	return int((dmg as Dictionary).get("type", 0)) in [1, 2, 5, 6]


# ==== 一、天灾圣诞树：霜木同化（供 damage.gd 与 actor_damage_hooks.gd 调用） ====

## 锁定元素技能（如圣诞老人之影 19702 锁定寒冰 3）：西游档下不被霜木同化或普通单系 <DamageElements> 转换改系
static func locked_elements(item, options := {}) -> Array:
	if not (item is Dictionary) or not save_allowed(null, options):
		return []
	if int(item.get("id", 0)) == XXmas.SKILL_SHADOW_ICE:
		return [ELEM_ICE]
	var meta = item.get("meta")
	if meta is Dictionary:
		var lock_e := int((meta as Dictionary).get("xmasLockElement", 0))
		if lock_e >= 1 and lock_e <= 15:
			return [lock_e]
	return []


static func _tree_damage_on(item, a: XBattler, options := {}) -> bool:
	if a == null or not (a is XActor):
		return false
	if not save_allowed(null, options):
		return false
	if not _is_damage_item(item):
		return false
	return has_gear(a, "weapon", XXmas.WEAPON_TREE)


## 是否对本次 (item, a) 启用霜木同化：西游档、穿天灾圣诞树、伤害类行动（排除治疗 3/4、无 damage 键的防御/辅助与锁定元素技能如圣诞老人之影）
static func assimilation_on(item, a: XBattler, options := {}) -> bool:
	if options is Dictionary and bool(options.get("xmas_keep_elements", false)):
		return false
	if not locked_elements(item, options).is_empty():
		return false
	return _tree_damage_on(item, a, options)


## action_elements 覆盖：锁定元素技能返回其锁定系（如之影 [3]）；霜木同化返回 [6, 3]（自然、寒冰）；其余返回 [] 由 XDamage 走原流程
static func override_action_elements(item, a: XBattler, options := {}) -> Array:
	var locked := locked_elements(item, options)
	if not locked.is_empty():
		return locked
	if not assimilation_on(item, a, options):
		return []
	return [ELEM_NATURE, ELEM_ICE]


## 抗性穿透叠加（damage.gd initial.resistancePierceByElement）：穿戴天灾圣诞树的伤害行动，自然(6)、寒冰(3)各 +30%（封顶 100%）
static func pierce_by_element(item, a: XBattler, base_pierce: Dictionary, options := {}) -> Dictionary:
	if not _tree_damage_on(item, a, options):
		return base_pierce
	var out: Dictionary = base_pierce.duplicate()
	for e in ASSIM_ELEMENTS:
		out[e] = clampf(float(out.get(e, 0.0)) + TREE_RES_PIERCE, 0.0, 100.0)
	return out


static func _target_base_element_rate(b: XBattler, elem_id: int, options := {}) -> float:
	if b == null or elem_id <= 0:
		return 1.0
	var ctx_save = _save_from_options(options)
	var raw := XBattler.element_rate_in(b, elem_id, ctx_save)
	if ctx_save != null and XTianqi.active(ctx_save):
		return 1.0 if XGuardianRework.neutral(b) else XGuardianRework.resistance(b, raw)
	return raw


## 供 G 卡（battle_logic.gd）对「按目标元素有效度直算的脚本伤害段」（如一株莲 7303 的 _lotus_strike）套用霜木同化口径：
## 返回 {"assimilated": bool, "element": int, "rate": float}。
## 仅西游档、开关开启且攻击方 u 穿戴天灾圣诞树时介入：按目标对自然(6)/寒冰(3)的最终有效抗性（含穿戴者自然/寒冰穿透 +30% 与雪绒护手寒冰减伤）
## 择抗性较低者返回；未触发时保持原口径（target.element_rate(fallback_elem) 或 1.0）。
static func direct_damage_element_rate(u: XBattler, target: XBattler, fallback_elem: int, options := {}) -> Dictionary:
	var raw_rate := _target_base_element_rate(target, fallback_elem, options) if (target != null and fallback_elem > 0) else 1.0
	if target == null or u == null or not (u is XActor) or not save_allowed(null, options):
		return {"assimilated": false, "element": fallback_elem, "rate": raw_rate}
	if not has_gear(u, "weapon", XXmas.WEAPON_TREE):
		return {"assimilated": false, "element": fallback_elem, "rate": raw_rate}
	var pierce: Dictionary = XDamage._resistance_pierce_by_element(u).duplicate()
	for e in ASSIM_ELEMENTS:
		pierce[e] = clampf(float(pierce.get(e, 0.0)) + TREE_RES_PIERCE, 0.0, 100.0)
	var frame := {"resistancePierce": 0.0, "resistancePierceByElement": pierce}
	var elem := choose_assimilation_element(target, frame, "normal", options)
	var rate := effective_target_resistance(target, elem, frame, options)
	return {"assimilated": true, "element": elem, "rate": rate}


## 目标对指定元素的最终有效抗性倍率（与 XDamage._calculate 西游分支完全同口径：基础抗性 -> 穿透 -> 雪绒护手寒冰减伤）
static func effective_target_resistance(b: XBattler, elem_id: int, frame: Dictionary, options := {}) -> float:
	if b == null:
		return 1.0
	var r := _target_base_element_rate(b, elem_id, options)
	var absorb := r < 0.0
	r = XDamage.apply_resistance_pierce(r, frame, elem_id)
	if not absorb and r > 0.0:
		r *= incoming_element_mult(b, elem_id, options)
	return r


## 霜木同化按目标抗性择系（P1-7 & 3.4）：
## 在自然(6)与寒冰(3)中选目标抗性更低（有效承伤倍率更高）的一系；
## 不受固定减伤、克制或其他增伤影响；两系有效抗性同值时固定优先取自然(6)。
static func choose_assimilation_element(b: XBattler, frame: Dictionary, kind: String, options := {}) -> int:
	if b == null or kind == "true":
		return ELEM_NATURE
	var r_nature := effective_target_resistance(b, ELEM_NATURE, frame, options)
	var r_ice := effective_target_resistance(b, ELEM_ICE, frame, options)
	if r_ice > r_nature + 1e-9:
		return ELEM_ICE
	return ELEM_NATURE


static func _read_elem_map(d, elem_id: int) -> float:
	if not (d is Dictionary):
		return 0.0
	var s_key := str(elem_id)
	if (d as Dictionary).has(s_key):
		return float(d[s_key])
	if (d as Dictionary).has(elem_id):
		return float(d[elem_id])
	return 0.0


## 计算单件装备的元素增伤转换补差（只看装备静态 yep.elementAmplify + yep.elementMagnify）：
## - 取该件所有非自然/寒冰元素（1..15 排除 3、6）中的最大正值 max_other；
## - 对自然(6)补 max(0, max_other - own_nature)，对寒冰(3)补 max(0, max_other - own_ice)；
## - 全属性同值装（如 1..15 全 +10.0）补差恒为 0，绝不重复叠加；
## - 仅算装备自身静态字段，绝不算光环技能与临时状态。
static func equip_assimilation_delta(eq: Dictionary) -> Dictionary:
	var yep = eq.get("yep")
	if not (yep is Dictionary):
		return {"nature": 0.0, "ice": 0.0}
	var amp = (yep as Dictionary).get("elementAmplify")
	var mag = (yep as Dictionary).get("elementMagnify")
	if not (amp is Dictionary) and not (mag is Dictionary):
		return {"nature": 0.0, "ice": 0.0}
	var max_other := 0.0
	for e in range(1, 16):
		if e == ELEM_NATURE or e == ELEM_ICE:
			continue
		var v := _read_elem_map(amp, e) + _read_elem_map(mag, e)
		if v > max_other:
			max_other = v
	if max_other <= 0.0:
		return {"nature": 0.0, "ice": 0.0}
	var own_nature := maxf(0.0, _read_elem_map(amp, ELEM_NATURE) + _read_elem_map(mag, ELEM_NATURE))
	var own_ice := maxf(0.0, _read_elem_map(amp, ELEM_ICE) + _read_elem_map(mag, ELEM_ICE))
	return {
		"nature": maxf(0.0, max_other - own_nature),
		"ice": maxf(0.0, max_other - own_ice),
	}


## 汇总穿戴者身上「其他装备」按件去重转入自然(6)、寒冰(3)的增伤补差（不含天灾圣诞树自身基础加伤）
static func assimilation_convert_bonus(a: XBattler) -> Dictionary:
	var add_nature := 0.0
	var add_ice := 0.0
	if not (a is XActor):
		return {"nature": 0.0, "ice": 0.0}
	for eq in _equips_of(a):
		if not (eq is Dictionary):
			continue
		var k := str(eq.get("kind", "weapon" if eq.has("wtypeId") else "armor"))
		var bid := int(eq.get("base", eq.get("id", 0)))
		if k == "weapon" and bid == XXmas.WEAPON_TREE:
			continue
		var d := equip_assimilation_delta(eq)
		add_nature += float(d.nature)
		add_ice += float(d.ice)
	return {"nature": add_nature, "ice": add_ice}


# ==== 二、雪绒护手（寒冰减伤）与枯冬青花冠（低血增伤） ====

## 雪绒护手：受到的寒冰(3)伤害降低（damage.gd 元素抗性分支调用；非西游档／非寒冰／未穿戴恒返回 1.0）
static func incoming_element_mult(b: XBattler, elem_id: int, options := {}) -> float:
	if elem_id != ELEM_ICE or not (b is XActor):
		return 1.0
	if not save_allowed(null, options):
		return 1.0
	if not has_gear(b, "armor", XXmas.ARMOR_SNOW_GLOVES):
		return 1.0
	return SNOW_GLOVES_ICE_TAKEN


## 枯冬青花冠：生命越低，攻击／出伤倍率越高（1.0 ～ 1.0 + HOLLY_CROWN_MAX_BONUS）
static func holly_crown_atk_rate(a: XBattler, options := {}) -> float:
	if not (a is XActor) or not save_allowed(null, options):
		return 1.0
	if not has_gear(a, "armor", XXmas.ARMOR_HOLLY_CROWN):
		return 1.0
	var mhp := maxf(1.0, float(a.mhp))
	var ratio := clampf(1.0 - float(a.hp) / mhp, 0.0, 1.0)
	return 1.0 + ratio * HOLLY_CROWN_MAX_BONUS


## 供 XActorDamageHooks.module_parts 调用的 damage.before 操作（仅西游档、非治疗伤害行动）：
## - 天灾圣诞树：自然(6)／寒冰(3)基础增伤 + 其他装备按件去重转入增伤（写 elementAdd）
## - 枯冬青花冠：缺血增伤倍率（写 finalMultiplier）
static func damage_ops(item: Dictionary, a: XBattler, _b: XBattler, options := {}) -> Array:
	if a == null or not (a is XActor) or not save_allowed(null, options):
		return []
	if not _is_damage_item(item):
		return []
	var ops: Array = []
	if has_gear(a, "weapon", XXmas.WEAPON_TREE):
		var conv := assimilation_convert_bonus(a)
		var nat_add := TREE_ELEM_BONUS + float(conv.nature)
		var ice_add := TREE_ELEM_BONUS + float(conv.ice)
		if nat_add != 0.0:
			ops.append({"op": "add", "field": "elementAdd", "element": ELEM_NATURE, "value": nat_add})
		if ice_add != 0.0:
			ops.append({"op": "add", "field": "elementAdd", "element": ELEM_ICE, "value": ice_add})
	var crown_mul := holly_crown_atk_rate(a, options)
	if crown_mul > 1.0 + 1e-9:
		ops.append({"op": "mul", "field": "finalMultiplier", "value": crown_mul})
	return ops


# ==== 三、战斗运行态账本（挂在 logic meta，退战即清） ====

static func _store(logic) -> Dictionary:
	if not logic.has_meta(META):
		logic.set_meta(META, {
			"lanterns": {},        # enemy -> int (0..2)
			"ginger_pending": {},  # actor -> int (倒下时的回合号)
			"ginger_used": {},     # actor -> bool（本场已复活）
			"extra_depth": 0,      # 派生追加伤害递归深度守卫
			"action_seq": 0,       # 当前行动序号（可选，供多段技能之影只追一段）
			"shadow_done": {},     # "seq|actor_id|enemy_idx" -> true
		})
	return logic.get_meta(META)


static func lantern_stacks(logic, target: XBattler) -> int:
	if logic == null or not logic.has_meta(META) or target == null:
		return 0
	return int((logic.get_meta(META).get("lanterns", {}) as Dictionary).get(target, 0))


static func ginger_revive_used(logic, actor: XBattler) -> bool:
	if logic == null or not logic.has_meta(META) or actor == null:
		return false
	return bool((logic.get_meta(META).get("ginger_used", {}) as Dictionary).get(actor, false))


static func ginger_revive_pending(logic, actor: XBattler) -> bool:
	if logic == null or not logic.has_meta(META) or actor == null:
		return false
	return (logic.get_meta(META).get("ginger_pending", {}) as Dictionary).has(actor)


static func _alive_enemies(logic) -> Array:
	var out: Array = []
	for e in logic.enemies:
		if e != null and e.is_alive() and not (e is XEnemy and (e as XEnemy).hidden):
			out.append(e)
	return out


static func _alive_actors(logic) -> Array:
	var out: Array = []
	for a in logic.actors:
		if a != null and a.is_alive():
			out.append(a)
	return out


static func _is_heal_blocked(b: XBattler) -> bool:
	if b == null:
		return true
	if b is Object and b.has_meta(_TREE_HUNG_META):
		return true
	return b.is_state_affected(XXmas.STATE_TREE_FROZEN)


static func _rule_float(logic, tag: String) -> float:
	if logic != null and logic.has_method("_rule"):
		var rng = logic._rule()
		if rng != null and rng.has_method("next_float"):
			return float(rng.next_float("xmas_gear", tag))
	return 0.0


static func _pick_one(logic, items: Array, tag: String):
	if items.is_empty():
		return null
	if items.size() == 1:
		return items[0]
	var idx := clampi(floori(_rule_float(logic, tag) * float(items.size())), 0, items.size() - 1)
	return items[idx]


static func _try_add_state(target: XBattler, state_id: int, logic = null, chance := 1.0, tag := "", by = null) -> bool:
	if target == null or not target.is_alive():
		return false
	if target.traits_set(XBattler.TRAIT_STATE_RESIST).has(state_id):
		return false
	var rate := clampf(chance * float(target.traits_pi(XBattler.TRAIT_STATE_RATE, state_id)), 0.0, 1.0)
	if logic != null and by != null and XTianqiCombat.foe_debuff(logic, by, target):
		rate = clampf(XTianqiCombat.foe_rate(logic, by, target, state_id, chance), 0.0, 1.0)  # 启封（T1020 返修 1）：和技能同一条判定
	if rate <= 0.0:
		return false
	if rate < 1.0:
		if _rule_float(logic, tag) >= rate:
			return false
	target.add_state(state_id)
	target.param_mark_dirty()
	target.param_refresh()
	return target.is_state_affected(state_id)


static func _set_lantern_state(target: XBattler, stacks: int) -> void:
	if target == null:
		return
	var counters: Dictionary = target.state_data.get("_stateCounter", {})
	if stacks <= 0 or not target.is_alive():
		counters.erase(str(XXmas.STATE_LANTERN))
		target.state_data["_stateCounter"] = counters
		if target.is_state_affected(XXmas.STATE_LANTERN):
			target.remove_state(XXmas.STATE_LANTERN)
		return
	if not target.is_state_affected(XXmas.STATE_LANTERN):
		target.add_state(XXmas.STATE_LANTERN)
	counters[str(XXmas.STATE_LANTERN)] = float(stacks)
	target.state_data["_stateCounter"] = counters


## 对单一目标结算一次附加伤害（走 XDamage.calculate + finish，支持过盾／吸收／击杀，带递归守卫）
static func _deal_extra_damage(logic, u: XActor, skill_id: int, target: XBattler, raw_value: float, kind := "normal", main_target: XBattler = null, r: Dictionary = {}, extra_opts := {}) -> Dictionary:
	if target == null or not target.is_alive() or raw_value <= 0.0:
		return {}
	var sk := XDB.rec("Skills", skill_id)
	if sk.is_empty():
		return {}
	var opts := {
		"rawValue": raw_value,
		"critical": false,
		"variance": false,
		"kind": kind,
		"vars": logic.vars() if logic.has_method("vars") else [],
		"battleRound": maxi(1, int(logic.turn)),
		"tianqi_logic": logic,
	}
	if extra_opts is Dictionary and not extra_opts.is_empty():
		opts.merge(extra_opts, true)
	var calc := XDamage.calculate(sk, u, target, opts)
	if not bool(calc.get("available", true)):
		return {}
	var dmg := XDamage.finish(calc, sk, u, target, false, {"variables": opts.vars})
	var row: Dictionary = calc.get("breakdown", {}).get("row", {})
	var elem := int(row.get("element", int(sk.get("damage", {}).get("elementId", 0))))
	var hp_before := target.hp
	var died := false
	if dmg < 0.0:
		# 元素吸收：按引擎口径回血
		if not _is_heal_blocked(target):
			target.hp = minf(target.mhp, target.hp - dmg)
			target.refresh_resources()
	elif dmg > 0.0:
		var after_ledger := XShieldLedger.hp_gain(target, -dmg)
		var net := target.absorb_shield(-after_ledger) if after_ledger < 0.0 else 0.0
		if net > 0.0:
			target.hp = maxf(0.0, target.hp - net)
		target.refresh_resources()
		if target.hp <= 0.0 and target.is_dead():
			died = true
			if logic.has_method("_die"):
				logic._die(target)
			if main_target != null and is_same(target, main_target) and not r.is_empty():
				r["died"] = true
	if main_target != null and is_same(target, main_target) and not r.is_empty() and dmg > 0.0:
		var ex: Array = r.get("extra", []).duplicate()
		ex.append(dmg)
		r["extra"] = ex
		r["record_hp"] = float(r.get("record_hp", 0.0)) + floorf(dmg)
	return {
		"target": target,
		"element": elem,
		"damage": dmg,
		"hp_loss": maxf(0.0, hp_before - target.hp),
		"died": died,
	}


# ==== 四、给 G 卡预留的共用战斗挂点接口 ====

## 挂点 1：开战初始化（setup() 末尾调用）
## 触发：冻铃（敌方全体敏捷 -20%，2 回合）、冬青棘环·偷塞糖果（我方全体 10% 最大生命护盾）
static func battle_setup(logic) -> Array:
	var logs: Array = []
	if logic != null and logic.has_meta(META):
		logic.remove_meta(META)
	if not _logic_ok(logic):
		return logs
	_store(logic)
	var alive_party := _alive_actors(logic)
	if alive_party.is_empty():
		return logs
	var bell_holder: XActor = null
	var candy_holder: XActor = null
	for a in alive_party:
		if bell_holder == null and has_gear(a, "armor", XXmas.ARMOR_FROST_BELL):
			bell_holder = a
		if candy_holder == null and holly_choices_of(a).has(2):
			candy_holder = a
	if bell_holder != null:
		var affected: Array = []
		for e in _alive_enemies(logic):
			if _try_add_state(e, XXmas.STATE_BELL_SLOW, logic, 1.0, "bell_slow", bell_holder):
				affected.append(e)
		if not affected.is_empty():
			logs.append({"type": "xmas_bell_slow", "user": bell_holder, "targets": affected, "state": XXmas.STATE_BELL_SLOW})
			logs.append({"type": "battle_text", "text": "【冻铃】%s 轻摇寒铃，敌方全体敏捷降低！" % bell_holder.display_name()})
	if candy_holder != null:
		var shielded: Array = []
		for a in alive_party:
			var amount := floorf(float(a.mhp) * HOLLY_CANDY_SHIELD_RATE)
			if amount > 0.0:
				a.add_shield(amount)
				shielded.append({"target": a, "shield": amount})
		if not shielded.is_empty():
			logs.append({"type": "xmas_holly_candy", "user": candy_holder, "targets": shielded})
			logs.append({"type": "battle_text", "text": "【偷塞糖果】%s 为我方全体添上护盾！" % candy_holder.display_name()})
	return logs


## 挂点 2：回合开始、排行动顺序之前（_start_turn_body() 调用）
## 触发：姜饼人下回合 30% 生命复活（每场战斗每穿戴者仅一次）
static func turn_begin(logic) -> Array:
	var logs: Array = []
	if not _logic_ok(logic):
		return logs
	var st := _store(logic)
	var pending: Dictionary = st.get("ginger_pending", {})
	if pending.is_empty():
		return logs
	var cur_turn := int(logic.turn)
	var ready: Array = []
	for a in pending.keys():
		if cur_turn > int(pending[a]):
			ready.append(a)
	for a in ready:
		pending.erase(a)
		if not (a is XActor) or not logic.actors.has(a):
			continue
		if not (a as XActor).is_dead():
			# 在下回合开始前已被其他手段救起，不消耗本场复活次数
			continue
		if bool((st.ginger_used as Dictionary).get(a, false)):
			continue
		if not has_gear(a, "armor", XXmas.ARMOR_GINGERBREAD):
			continue
		var ax := a as XActor
		ax.remove_state(DEATH_STATE)
		if ax.is_dead():
			continue
		ax.hp = maxf(1.0, floorf(float(ax.mhp) * GINGER_REVIVE_HP_RATE))
		ax.remove_state(XXmas.STATE_GINGER_REVIVE)
		ax.param_mark_dirty()
		ax.param_refresh()
		st.ginger_used[ax] = true
		logs.append({"type": "xmas_ginger_revive", "target": ax, "hp": ax.hp})
		logs.append({"type": "battle_text", "text": "【姜饼人】甜香弥散，%s 以 %d 点生命重返战场！" % [ax.display_name(), int(ax.hp)]})
	return logs


## 挂点 3：单次行动开始（_act_body() 开头【必接】；保证一次行动内多段技能下圣诞老人之影对同一目标至多追加一段）
static func begin_action(logic) -> void:
	if not _logic_ok(logic):
		return
	var st := _store(logic)
	st.action_seq = int(st.get("action_seq", 0)) + 1
	(st.shadow_done as Dictionary).clear()


## 挂点 4：单次命中收尾（apply() 末尾调用）
## 触发：天灾圣诞树挂灯（叠层／满 3 盏引爆全体，无递归）、圣诞老人之影（追加一段寒冰，无递归）、
## 雪绒护手（几率冰冻）、冬青棘环·漩涡触角（普攻 12% 降物防 -20%）。
static func after_apply(logic, u: XBattler, skill: Dictionary, t: XBattler, r: Dictionary) -> Array:
	var logs: Array = []
	if not _logic_ok(logic) or u == null or t == null or skill.is_empty() or XTianqiLedger.is_recast(logic):
		return logs
	var st := _store(logic)
	if int(st.get("extra_depth", 0)) > 0:
		return logs
	if bool(r.get("missed", false)) or bool(r.get("evaded", false)):
		return logs
	if not _is_damage_item(skill):
		return logs
	var dt: XBattler = r.get("hit_target", t) if r.get("hit_target") is XBattler else t
	if not (u is XActor) or not (dt is XEnemy):
		return logs
	var ax := u as XActor
	var enemy := dt as XEnemy

	# 1. 天灾圣诞树：挂灯（满 3 盏炸开敌方全体自然／寒冰，无递归）
	if has_gear(ax, "weapon", XXmas.WEAPON_TREE):
		var cur := int((st.lanterns as Dictionary).get(enemy, 0)) + 1
		if cur >= LANTERN_MAX_STACKS:
			st.lanterns[enemy] = 0
			_set_lantern_state(enemy, 0)
			var base := maxf(float(ax.atk), float(ax.mat)) * LANTERN_BURST_RATE
			var hits: Array = []
			st.extra_depth = int(st.get("extra_depth", 0)) + 1
			for foe in _alive_enemies(logic):
				var res := _deal_extra_damage(logic, ax, XXmas.SKILL_LANTERN_BURST, foe, base, "normal", enemy, r)
				if not res.is_empty():
					hits.append(res)
			st.extra_depth = maxi(0, int(st.get("extra_depth", 1)) - 1)
			var entry := {"type": "xmas_lantern_burst", "user": ax, "origin": enemy, "hits": hits}
			logs.append(entry)
			logs.append({"type": "battle_text", "text": "【挂灯】三盏寒灯轰然炸裂，霜木寒光席卷敌阵！"})
		else:
			if enemy.is_alive():
				st.lanterns[enemy] = cur
				_set_lantern_state(enemy, cur)
				logs.append({"type": "xmas_lantern_stack", "user": ax, "target": enemy, "stacks": cur})
			else:
				st.lanterns[enemy] = 0
				_set_lantern_state(enemy, 0)

	# 2. 圣诞老人之影：召唤圣诞老人追加一段寒冰伤害（锁定寒冰 3，不被霜木同化或单系转换改系；同行动同目标至多一段、严格无递归）
	if has_gear(ax, "armor", XXmas.ARMOR_SHADOW) and enemy.is_alive():
		var seq := int(st.get("action_seq", 0))
		var dedup_key := "%d|%d|%d" % [seq, ax.get_instance_id(), enemy.get_instance_id()]
		var allow_shadow := (seq == 0) or not (st.shadow_done as Dictionary).has(dedup_key)
		if allow_shadow:
			if seq > 0:
				st.shadow_done[dedup_key] = true
			var s_base := maxf(float(ax.atk), float(ax.mat)) * SHADOW_ICE_RATE
			st.extra_depth = int(st.get("extra_depth", 0)) + 1
			var s_res := _deal_extra_damage(logic, ax, XXmas.SKILL_SHADOW_ICE, enemy, s_base, "normal", enemy, r, {"xmas_keep_elements": true, "elements": [ELEM_ICE]})
			st.extra_depth = maxi(0, int(st.get("extra_depth", 1)) - 1)
			if not s_res.is_empty():
				logs.append({"type": "xmas_shadow_ice", "user": ax, "hit": s_res})
				logs.append({"type": "battle_text", "text": "【圣诞老人之影】虚影掠过，向 %s 追加寒冰一击！" % enemy.display_name()})

	# 3. 雪绒护手：攻击命中敌方有几率冰冻 1 回合
	if has_gear(ax, "armor", XXmas.ARMOR_SNOW_GLOVES) and enemy.is_alive():
		if _try_add_state(enemy, STATE_SNOW_FREEZE, logic, SNOW_GLOVES_FREEZE_CHANCE, "snow_freeze", ax):
			logs.append({"type": "xmas_snow_freeze", "user": ax, "target": enemy, "state": STATE_SNOW_FREEZE})
			logs.append({"type": "battle_text", "text": "【雪绒护手】%s 陷入寒霜冰冻！" % enemy.display_name()})

	# 4. 冬青棘环·漩涡触角（holly=3）：普攻 12% 几率让目标本回合物防 -20%
	if enemy.is_alive() and ax.is_attack(skill) and holly_choices_of(ax).has(3):
		if _try_add_state(enemy, STATE_HOLLY_VORTEX_DEF, logic, HOLLY_VORTEX_CHANCE, "holly_vortex", ax):
			logs.append({"type": "xmas_holly_vortex", "user": ax, "target": enemy, "state": STATE_HOLLY_VORTEX_DEF})
			logs.append({"type": "battle_text", "text": "【漩涡触角】触角缠绕，%s 物防降低！" % enemy.display_name()})

	if not logs.is_empty():
		var prev: Array = r.get("xmas_logs", [])
		r["xmas_logs"] = prev + logs
	return logs


## 挂点 5：角色倒下登记（_die(b) 处调用；turn_end 亦会补扫防止遗漏）
static func on_actor_died(logic, b: XBattler) -> void:
	if not _logic_ok(logic) or not (b is XActor):
		return
	var ax := b as XActor
	if not logic.actors.has(ax) or not ax.is_dead():
		return
	if not has_gear(ax, "armor", XXmas.ARMOR_GINGERBREAD):
		return
	var st := _store(logic)
	if bool((st.ginger_used as Dictionary).get(ax, false)):
		return
	if (st.ginger_pending as Dictionary).has(ax):
		return
	st.ginger_pending[ax] = int(logic.turn)


## 挂点 6：回合结束（end_turn() 末尾调用）
## 触发：姜饼人随机回血＋补扫新倒下穿戴者；冬青棘环·煤块投掷／暖炉余温（每 3 回合）。
static func turn_end(logic) -> Array:
	var logs: Array = []
	if not _logic_ok(logic):
		return logs
	var st := _store(logic)

	# 补扫本回合新倒下的姜饼人穿戴者（防止调用方未接 on_actor_died 或经由脚本倒下）
	for a in logic.actors:
		if a is XActor and a.is_dead():
			on_actor_died(logic, a)

	var alive_party := _alive_actors(logic)
	if alive_party.is_empty():
		return logs

	# 1. 姜饼人：存活穿戴者回合末随机给一名存活且未满血、未被挂树禁疗的队友回血
	for a in alive_party:
		if not has_gear(a, "armor", XXmas.ARMOR_GINGERBREAD):
			continue
		var healable: Array = alive_party.filter(func(m): return m.hp < m.mhp and not _is_heal_blocked(m))
		if healable.is_empty():
			continue
		var target: XActor = _pick_one(logic, healable, "ginger_heal")
		if target == null:
			continue
		var heal := floorf(float(target.mhp) * GINGER_HEAL_RATE * maxf(0.0, float(target.rec)))
		if heal <= 0.0:
			continue
		var before := target.hp
		target.hp = minf(float(target.mhp), target.hp + heal)
		var gained := target.hp - before
		if gained > 0.0:
			logs.append({"type": "xmas_ginger_heal", "user": a, "target": target, "heal": gained})
			logs.append({"type": "battle_text", "text": "【姜饼人】%s 受到姜饼人照料，回复了 %d 点生命！" % [target.display_name(), int(gained)]})

	# 2. 冬青棘环每 3 回合周期效果：煤块投掷(0)／暖炉余温(1)
	var cur_turn := int(logic.turn)
	if cur_turn > 0 and cur_turn % HOLLY_PERIOD_TURNS == 0:
		for a in alive_party:
			var choices := holly_choices_of(a)
			if choices.is_empty():
				continue
			if choices.has(0):
				var foes := _alive_enemies(logic)
				var foe = _pick_one(logic, foes, "holly_coal")
				if foe != null:
					var dmg := floorf(float(a.mhp) * HOLLY_COAL_HP_RATE)
					st.extra_depth = int(st.get("extra_depth", 0)) + 1
					var res := _deal_extra_damage(logic, a, SKILL_HOLLY_COAL, foe, dmg, "settled")
					st.extra_depth = maxi(0, int(st.get("extra_depth", 1)) - 1)
					if not res.is_empty():
						logs.append({"type": "xmas_holly_coal", "user": a, "hit": res})
						logs.append({"type": "battle_text", "text": "【煤块投掷】%s 朝 %s 掷出滚烫炭块！" % [a.display_name(), foe.display_name()]})
			if choices.has(1):
				var healable := alive_party.filter(func(m): return not _is_heal_blocked(m))
				if not healable.is_empty():
					var lowest: XActor = healable[0]
					var low_ratio := float(lowest.hp) / maxf(1.0, float(lowest.mhp))
					for m in healable:
						var ratio := float(m.hp) / maxf(1.0, float(m.mhp))
						if ratio < low_ratio - 1e-9:
							lowest = m
							low_ratio = ratio
					var heal := floorf(float(lowest.mhp) * HOLLY_HEARTH_HEAL_RATE * maxf(0.0, float(lowest.rec)))
					if heal > 0.0:
						var before := lowest.hp
						lowest.hp = minf(float(lowest.mhp), lowest.hp + heal)
						var gained := lowest.hp - before
						if gained > 0.0:
							logs.append({"type": "xmas_holly_hearth", "user": a, "target": lowest, "heal": gained})
							logs.append({"type": "battle_text", "text": "【暖炉余温】温暖拂过，%s 回复了 %d 点生命！" % [lowest.display_name(), int(gained)]})

	return logs


## 挂点 7：战斗结束清理（end_battle() 调用，防止任何运行态带出战斗或跨场残留）
static func end_battle(logic) -> void:
	if logic == null:
		return
	if logic.has_meta(META):
		var st: Dictionary = logic.get_meta(META)
		for enemy in (st.get("lanterns", {}) as Dictionary).keys():
			if enemy is XBattler:
				_set_lantern_state(enemy, 0)
		logic.remove_meta(META)
