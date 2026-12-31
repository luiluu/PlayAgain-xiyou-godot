class_name XTianqiRelicFx
extends RefCounted
## 【cc·天启篇·T1027·未经审查】专属法宝特效（设计《启封_专属法宝特效_设计_v0.2》第九节，Kyo D577 点头）。
## 第一批 A＋B＋C 共 18 件；D、E 两类另有一单。
## - 只在启封档、期四角色卡开着时生效；只认本人身上穿着的那一件（worn）。别人穿、没穿、西游档都不动。
## - 卡面在 skill_rework.json 的 tune.T1022.gear；炭治郎、希格雯、金狐的「下一招」加成写在 actors.conds／skills.crit_if，读这里挂的状态。
## - 这场战斗里的次数、冷却存在战斗对象上（fx），换一场就没了；挂的状态战斗结束就掉。
## - 主招的结算放在行动最后（act_end）：回响、追加、反击都算完了才挂状态、给盾、反击，所以它们不会多给一份。
## 开关：XTianqiBase.TUNE_T1022＝false 后 XTianqiSkills.reload_table()，整批关掉。

# 角色号 → 法宝底号
const RELIC := {93: 4528, 98: 4526, 120: 4567,
	81: 3638, 117: 4556, 129: 4568, 131: 4570, 162: 123}

# 挂的状态（skill_rework.json 的 states／new_states）
const ST_SUN := 11721      # 日息：刚放过日之呼吸，下一招水之呼吸 +15%
const ST_WATER := 11722    # 水息
const ST_MOON := 11723     # 月华：下一次灵狐之箭必定暴击
const ST_CARE := 11724     # 心弦：下一次伤害版水疗法／注射 +15%

const SUN := [7097, 7098, 7101, 7102, 7103, 7104, 7106, 7107, 7108, 7110]
const WATER := [7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129]
const ARROW := 7074
const MOON_DANCE := 7072
const HYDRO_HEAL := 5623
const HYDRO_HIT := [5622, 5624, 5625]
const BLEED := [4825, 4826, 4827]        # 道友请留步、慢走、上路
const DOMAINS := [5781, 6257, 6259]      # 蔷薇、速度、神话领域
const SELF_CUT := [5633, 5635, 5637]     # 即兴碎拨、独奏风暴、随性伴音
const BURN_BLOOD := 10458                # 舍身剑·燃血
const DRUM := 5646                       # 基础重鼓

const BLEED_SHIELD_PCT := 50
const DOMAIN_SHIELD_PCT := 8
const DOMAIN_TP := 5
const CUT_SHIELD_PCT := 50
const BURN_SHIELD_PCT := 12
const DRUM_TP := 10
const DRUM_GAP := 2                      # 每 2 回合限 1 次


static func on(s = null) -> bool:
	return XTianqiBase.TUNE_T1022 and XTianqiSkills.cards_flag() and XTianqiSkills.cards_on() and XTianqi.active(s if s != null else XState.current)


## 本人身上穿着自己那件专属法宝
static func worn(u, actor: int) -> bool:
	return u is XActor and int(u.actor_id) == actor and on() and XTianqiSkills.owns(u, "armor:%d" % int(RELIC[actor]))


## 本场的次数、冷却
static func fx(logic) -> Dictionary:
	if not logic.has_meta("relic_fx"):
		logic.set_meta("relic_fx", {})
	return logic.get_meta("relic_fx")


static func _has(b, id: int) -> bool:
	return b.state_ids.has(id)


static func _drop(logic, b, id: int) -> void:
	if _has(b, id):
		logic._state_remove(b, id, true)


## 一次行动全部结算完（XBattleLogic._act_body 末尾）。skill＝主招；没放成（被控、被跳过）为 null
static func act_end(logic, u, skill) -> Array:
	var logs := []
	if not on(logic.state):
		return logs
	if u is XActor and u.is_alive() and skill is Dictionary and not XBattleLogic.is_item(skill):
		_cast_done(logic, u, int(skill.get("id", 0)), logs)
	_drum(logic, logs)
	return logs


## 自己放完一招
static func _cast_done(logic, u, id: int, _logs: Array) -> void:
	match int(u.actor_id):
		93:
			if worn(u, 93):  # 日、水只留最近放的那一种；功能招不打断
				if SUN.has(id):
					_drop(logic, u, ST_WATER)
					logic._state_add(u, ST_SUN)
				elif WATER.has(id):
					_drop(logic, u, ST_SUN)
					logic._state_add(u, ST_WATER)
		98:
			if id == ARROW:
				_drop(logic, u, ST_MOON)
			elif id == MOON_DANCE and worn(u, 98):
				logic._state_add(u, ST_MOON)
		120:
			if HYDRO_HIT.has(id):
				_drop(logic, u, ST_CARE)
			elif id == HYDRO_HEAL and worn(u, 120):
				logic._state_add(u, ST_CARE)
		117:
			if DOMAINS.has(id) and worn(u, 117) and int(fx(logic).get("domain", -1)) != int(logic.turn):
				fx(logic).domain = int(logic.turn)
				for t in logic.alive(logic.actors):
					_give_shield(u, t, float(u.mhp) * DOMAIN_SHIELD_PCT / 100.0)
					t.tp = float(t.tp) + XTianqiFamineAlien.tp_gain(logic, t, DOMAIN_TP)
		162:
			if id == BURN_BLOOD and worn(u, 162):  # 这时生命已经降到 1 点（XTianqiSkills.end_action）
				_give_shield(u, u, float(u.mhp) * BURN_SHIELD_PCT / 100.0)


## 给盾：同技能卡的护盾（XTianqiSkills.after_formula），吃施放者的护盾加成
static func _give_shield(u, t, value: float) -> void:
	var v := floorf(value * XTianqiRunewords.battle_shield_mult(u))
	if v <= 0.0:
		return
	XTianqiRunewordSigs.set_shield_caster(u)
	t.add_shield(v)
	XTianqiRunewordSigs.set_shield_caster(null)


## 豹鸣：扣血最低留 1 点（XBattleLogic._apply_effect 效果码 11 扣血前问）
static func bleed(u, t, skill: Dictionary, v: float) -> float:
	return maxf(v, minf(0.0, 1.0 - float(t.hp))) if v < 0.0 and BLEED.has(int(skill.get("id", 0))) and worn(u, 81) else v


## 豹鸣：按实际掉的生命给盾
static func bled(u, t, skill: Dictionary, lost: float) -> void:
	if lost > 0.0 and BLEED.has(int(skill.get("id", 0))) and worn(u, 81):
		_give_shield(u, t, lost * BLEED_SHIELD_PCT / 100.0)


## 碎音冷瑶：付完生命消耗（XBattleLogic.pay_hp）。回响不付生命，走不到
static func paid_hp(u, skill: Dictionary, lost: float) -> void:
	if lost > 0.0 and SELF_CUT.has(int(skill.get("id", 0))) and worn(u, 129):
		_give_shield(u, u, lost * CUT_SHIELD_PCT / 100.0)


## XBattleLogic.execute_hp_damage 末尾：这一下打完。shield_before＝打之前的护盾
static func after_hp(logic, u, t, value: float, shield_before: float) -> void:
	if value <= 0.0 or not (t is XActor) or not (u is XEnemy) or not on(logic.state):
		return
	if shield_before > 0.0 and float(t.shield) <= 0.0 and worn(t, 131):
		fx(logic).drum_foe = u


## 震岳擂魂：整次攻击打完再反击击破者
static func _drum(logic, logs: Array) -> void:
	var f := fx(logic)
	var foe = f.get("drum_foe")
	f.erase("drum_foe")
	if foe == null or not foe.is_alive() or int(logic.turn) - int(f.get("drum_turn", -DRUM_GAP)) < DRUM_GAP:
		return
	for t in logic.actors:
		if worn(t, 131) and t.is_alive() and logic.can_move(t):
			f.drum_turn = int(logic.turn)
			var cast: Dictionary = XDB.rec("Skills", DRUM).duplicate()
			cast.tpGain = DRUM_TP
			logs.append_array(logic.mark_views(logic._counter_attack(foe, t, cast)))
