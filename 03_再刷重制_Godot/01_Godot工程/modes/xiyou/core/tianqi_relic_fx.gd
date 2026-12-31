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
	81: 3638, 117: 4556, 129: 4568, 131: 4570, 162: 123,
	88: 1905, 92: 4518, 95: 4522, 100: 4559, 103: 4527, 107: 4571, 123: 4576, 158: 119, 159: 120, 164: 125}

# 挂的状态（skill_rework.json 的 states／new_states）
const ST_SUN := 11721      # 日息：刚放过日之呼吸，下一招水之呼吸 +15%
const ST_WATER := 11722    # 水息
const ST_MOON := 11723     # 月华：下一次灵狐之箭必定暴击
const ST_CARE := 11724     # 心弦：下一次伤害版水疗法／注射 +15%
const ST_READ := 11725     # 余读：下次受击 −25%
const ST_SAKURA := 11726   # 樱闪：闪避 +10%，闪避回 TP
const ST_FLASH := 11727    # 飞雷印：闪避下次非必中单体攻击
const ST_COIL := 11728     # 电磁障：下次受敌方攻击 −40%
const ST_LIFE_GATE := 10816  # 生门（云霄挂给敌人）
const ST_FIVE := 1828        # 五绝护体
const ST_UNDYING := 2554     # 不死之躯（琴里不灭之躯开战给的）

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

const LEIQIE := [5888, 5889, 5890]       # 雷切、神威雷切、须佐能乎*神威雷切
const SAKURA_FIRE := 7006                # 八重火恒
const FLY_GOD := 7089                    # 飞雷神
const COIN := 10750                      # 超电磁炮·硬币
const HORSE := 6037                      # 怒马凌关
const UNDYING := 10052                   # 不灭之躯
const VAR_FIRE := 1510                   # 琴里火力值
const FORMS := [[10565, 2773], [10564, 2772], [10563, 2771]]  # 超赛3、2、1：[招, 状态]
const FORM_STATES := [2567, 2770, 2771, 2772, 2773, 2774]     # 界王拳两档、超赛三档、超蓝

const READ_MP_PCT := 10
const READ_CUT := 25
const COIL_CUT := 40
const DODGE_TP := 15
const GATE_CUT := 15
const FIVE_CUT := 15
const HORSE_COST_PCT := 50               # 自损 20% → 10%
const SHARE_PCT := 30
const FLASH_GAP := 3                     # 每 3 回合限 1 次
const FIRE_NEED := 500
const REVIVE_PCT := 30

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
	if u is XActor:  # 「1 回合」的两种撑到自己下一次行动。不用状态自带的行动计数：复制招、公共事件放的招也会减它
		_drop(logic, u, ST_READ)
		_drop(logic, u, ST_SAKURA)
	if u is XActor and u.is_alive() and skill is Dictionary and not XBattleLogic.is_item(skill):
		_cast_done(logic, u, int(skill.get("id", 0)), logs)
	_drum(logic, logs)
	settle(logic)
	logs.append_array(flush(logic))
	return logs


## 这次攻击打完：挨过一次就解除的状态、三笠的「本次攻击免疫」都到此为止（回合末再收一次，管公共事件放的招）
static func settle(logic) -> void:
	var f := fx(logic)
	for t in f.get("hit", {}):
		_drop(logic, t, ST_READ)
		_drop(logic, t, ST_COIL)
	for t in f.get("dodged", {}):
		_drop(logic, t, ST_FLASH)
	f.erase("hit")
	f.erase("dodged")
	f.erase("immune")


static func _mark(logic, key: String, t) -> void:
	var f := fx(logic)
	if not f.has(key):
		f[key] = {}
	f[key][t] = true


## 自己放完一招
static func _cast_done(logic, u, id: int, _logs: Array) -> void:
	match int(u.actor_id):
		88:  # 复制招由公共事件在行动之后放出，放出来时看这个记号（copied）
			fx(logic).leiqie = LEIQIE.has(id)
		92:
			if id == SAKURA_FIRE and worn(u, 92):
				logic._state_add(u, ST_SAKURA)
		103:
			if id == FLY_GOD and worn(u, 103):
				_flash(logic, u)
		158:
			if id == COIN and worn(u, 158):
				logic._state_add(u, ST_COIL)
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


## XBattleLogic.execute_hp_damage 末尾：这一下打完。shield_before＝打之前的护盾；direct＝真出手打的（反弹、灼伤不算挨打）
static func after_hp(logic, u, t, value: float, shield_before: float, direct: bool) -> void:
	if value <= 0.0 or not (t is XActor) or not (u is XEnemy) or not on(logic.state):
		return
	if direct and (_has(t, ST_READ) or _has(t, ST_COIL)):
		_mark(logic, "hit", t)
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


# ---- C 类 ----

## 亲热天堂：雷切系带出了复制招（XBattleLogic 强制行动，15 个复制版）。一次出手带几门都只算 1 次
static func copied(logic, u) -> void:
	if not worn(u, 88) or not bool(fx(logic).get("leiqie", false)):
		return
	fx(logic).leiqie = false
	u.mp = minf(float(u.mmp), float(u.mp) + floorf(float(u.mmp) * READ_MP_PCT / 100.0))
	logic._state_add(u, ST_READ)


## 仁爱之剑：给生命比例最低、身上还没有印的队友
static func _flash(logic, u) -> void:
	var f := fx(logic)
	if int(logic.turn) - int(f.get("flash_turn", -FLASH_GAP)) < FLASH_GAP:
		return
	var best = _lowest(XTianqiBrand.filter_team(logic, u, logic.alive(logic.actors)).filter(func(x): return not is_same(x, u) and not _has(x, ST_FLASH)))
	if best != null:
		f.flash_turn = int(logic.turn)
		logic._state_add(best, ST_FLASH)


static func _rate(b) -> float:
	return float(b.hp) / maxf(1.0, float(b.mhp))


static func _lowest(list: Array):
	var best = null
	for x in list:
		if best == null or _rate(x) < _rate(best):
			best = x
	return best


## 飞雷印：命中检定之前问（XBattleLogic._apply）。整招每段都躲，打完解除
static func dodges(logic, u, skill: Dictionary, t) -> bool:
	if not _has(t, ST_FLASH) or not (u is XEnemy) or int(skill.get("scope", 0)) != 1 or int(skill.get("hitType", 0)) == 0 or not on(logic.state):
		return false
	_mark(logic, "dodged", t)
	return true


## 赤染樱：樱闪期间躲开一次攻击回 TP，每回合 1 次。本作的闪避并进了命中率，敌人没打中就算闪开
static func after_apply(logic, u, t, r: Dictionary) -> void:
	if not (t is XActor) or not (u is XEnemy):
		return
	if int(t.actor_id) == 159:
		_note_undying(logic, t)
	if (bool(r.get("missed", false)) or bool(r.get("evaded", false))) and _has(t, ST_SAKURA) and worn(t, 92) and int(fx(logic).get("dodge_turn", -1)) != int(logic.turn):
		fx(logic).dodge_turn = int(logic.turn)
		t.tp = float(t.tp) + XTianqiFamineAlien.tp_gain(logic, t, DODGE_TP)


## 承伤：敌人打我方时单独乘（XDamage 天启篇乘区、骑士的 _strike）
static func taken_mult(b, a, item: Dictionary) -> float:
	if not (b is XActor) or not (a is XEnemy) or not on():
		return 1.0
	var m := 1.0
	var scope := int(item.get("scope", 0))
	if _has(b, ST_READ) and worn(b, 88):
		m *= (100.0 - READ_CUT) / 100.0
	if _has(b, ST_COIL) and worn(b, 158):
		m *= (100.0 - COIL_CUT) / 100.0
	if scope == 1 and _has(b, ST_FIVE) and worn(b, 123):
		m *= (100.0 - FIVE_CUT) / 100.0
	if scope == 2 and _has(a, ST_LIFE_GATE) and XState.current.battle_members().any(func(x): return worn(x, 100) and x.is_alive()):
		m *= (100.0 - GATE_CUT) / 100.0
	return m


## 阴阳扇·武道：怒马凌关自损减半（XBattleLogic.skill_hp_cost）
static func hp_cost(u, skill: Dictionary, cost: int) -> int:
	return cost * HORSE_COST_PCT / 100 if int(skill.get("id", 0)) == HORSE and worn(u, 123) else cost


## 贯虹之槊：挡灾之后剩下的单体直接伤害，三成转给钟离的护盾，只扣盾（XBattleLogic.execute_hp_damage）
static func share(logic, u, t, value: float, item: Dictionary, direct: bool) -> float:
	if value <= 0.0 or not direct or not (t is XActor) or not (u is XEnemy) or int(item.get("scope", 0)) != 1:
		return value
	for z in logic.actors:
		if z is XActor and int(z.actor_id) == 107 and not is_same(z, t) and z.is_alive() and float(z.shield) > 0.0 and worn(z, 107):
			if logic.alive(logic.actors).any(func(x): return not is_same(x, z) and _rate(x) < _rate(t)):
				return value  # 有别的队友比他更残
			var take := minf(floorf(value * SHARE_PCT / 100.0), float(z.shield))
			z.absorb_shield(take)
			return value - take
	return value


## 红色围巾：别的免死都没拦下，才用她这条。留 1 点，这次攻击后面的段不再掉血
static func hp_damage(logic, t, value: float) -> float:
	if value <= 0.0 or not (t is XActor) or int(t.actor_id) != 95 or not t.is_alive():
		return value
	var f := fx(logic)
	if (f.get("immune", {}) as Dictionary).has(t):
		return 0.0
	if value < float(t.hp) + float(t.shield) or bool(f.get("scarf", false)) or not worn(t, 95) or XTianqiQiyinEffects.doom_kill or XTianqiDeathAlien.breaks_saves(logic):
		return value
	f.scarf = true
	_mark(logic, "immune", t)
	t.absorb_shield(float(t.shield))
	return maxf(0.0, float(t.hp) - 1.0)


## 琴里：学了不灭之躯、活着、身上却没有「不死之躯」了＝那一次已经用掉
static func _note_undying(logic, a) -> void:
	if a.is_alive() and not _has(a, ST_UNDYING) and a.skill_ids.has(UNDYING):
		fx(logic).undying_used = true


static func _can_revive(logic, a) -> bool:
	if not (a is XActor) or not a.is_dead():
		return false
	var f := fx(logic)
	match int(a.actor_id):
		159:
			return bool(f.get("undying_used", false)) and not bool(f.get("fire_revived", false)) and float(logic.state.variable(VAR_FIRE)) >= FIRE_NEED and worn(a, 159)
		164:
			return not bool(f.get("saiyan_revived", false)) and worn(a, 164)
	return false


## 倒下了、还没结算复活：这一刻不判全灭（XBattleLogic.is_lost）
static func pending(logic) -> bool:
	return on(logic.state) and logic.actors.any(func(a): return _can_revive(logic, a))


## 行动最后、回合末各问一次：到这时还躺着，说明别的复活都没用上，一次倒下只会用掉一条
static func flush(logic) -> Array:
	var logs := []
	if not on(logic.state):
		return logs
	for a in logic.actors:
		if not _can_revive(logic, a):
			continue
		var f := fx(logic)
		logic._state_remove(a, 1)
		if not a.is_alive():
			continue
		a.hp = maxf(1.0, floorf(float(a.mhp) * REVIVE_PCT / 100.0))
		if int(a.actor_id) == 159:
			f.fire_revived = true
			logic.state.set_variable(VAR_FIRE, 0)
		else:
			f.saiyan_revived = true
			for id in FORM_STATES:
				_drop(logic, a, id)
			for form in FORMS:
				if a.skill_ids.has(form[0]):
					logic._state_add(a, form[1])
					break
		logs.append({"type": "battle_text", "text": "%s 的「%s」生效，重新站了起来！" % [a.display_name(), str(XDB.rec("Armors", int(RELIC[int(a.actor_id)])).get("name", ""))]})
		logs.append({"type": "regen", "target": a, "hp": -float(a.hp), "views": logic.views([a])})
	return logs
