extends Node
## 【小A·T963·未经审查】启封回血统一吃不吃受疗（XTianqiCombat.heal_amount＋HEAL_REC_UNIFY 总开关）。
## 覆盖清单全部吃受疗／不吃受疗点（含 2a～2e）、防重复乘、重伤无 +0 战报与飘字、重伤文案、T952 P2-7 next_unmute、开关逐条退回、西游档同种子零差异。
## 参数 --bench：受疗加成最高的一套治疗队，3 种子量心之钢、米拉、月魄、春生改前／改后各回多少。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const TIP := preload("res://modes/xiyou/core/tianqi_state_tip.gd")

const ARMOR_REC_50 := 841    # 祝福：rec ×1.5（etypeId=8）
const ARMOR_REC_35 := 477    # 繁茂生长之帽：rec ×1.35（etypeId=3）
const ARMOR_REC_15 := 171    # 歌者短靴：rec ×1.15（etypeId=7）
const WPN_REC_10 := 1408     # 穿云弩：rec ×1.10（破界武器）

var passed := 0
var total := 0


func _check(name: String, ok: bool, got = "") -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("✗ ", name, " ", str(got).left(900))


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	XMessageBox.auto = true
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XTianqiFukong.ENABLED = true
	XTianqiMiemiezi.ENABLED = true
	XTianqiReid.ENABLED = true
	XTianqiCombat.HEAL_REC_UNIFY = true
	var args := Array(OS.get_cmdline_user_args())
	if "--bench" in args:
		_bench()
	else:
		_test_helper_and_no_double()
		_test_ally_heals()
		_test_regen_end_heals()
		_test_self_cast_heals()
		_test_non_rec_heals()
		_test_t952_p2_7_next_unmute()
		_test_state53_wording()
		_test_west_zero_diff()
	XTianqiCombat.HEAL_REC_UNIFY = true
	XTianqiPlaceholders.unlock_override = {}
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 工具 ----

func _new_tq(seed_id := 963, extra_actors: Array = []) -> XState:
	var s := Kit.new_game("lianyu", "war", seed_id)
	var base_id := int(s.party[0])
	var want := [base_id]
	for aid in extra_actors:
		var id := int(aid)
		if not want.has(id):
			want.append(id)
	s.party.clear()
	s.battle_slots.clear()
	for id in want:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
		var a: XActor = s.actor(int(id))
		a.keep_unequippable = true
		a.change_level(81)
		a.recover_all()
	return s


func _logic(s: XState, troop_id := 1, seed_str := "0000000000000963") -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.elite_roll = 100.0
	lg.setup(troop_id, s, XBattleRandom.create(seed_str))
	for e in lg.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
	return lg


func _clear_states(b: XBattler) -> void:
	for id in b.state_ids.duplicate():
		b.remove_state(id)
	if b.has_meta(XTianqiSkills.LOCK_META):
		b.remove_meta(XTianqiSkills.LOCK_META)
	b.param_mark_dirty()


func _set_rec_boost(s: XState, a: XActor, on: bool) -> void:
	a.keep_unequippable = true
	if on:
		var inst := XGear.create("armor", ARMOR_REC_50, s)
		a.equips[7] = inst
	else:
		a.equips[7] = null
	a.param_mark_dirty()
	a.param_refresh()


func _make_orb_gear(s: XState, kind: String, id: int, tag: String, gems: Array) -> Dictionary:
	var g := XGear.create("weapon", id, s) if kind == "weapon" else XActor.make_equip("armor", id)
	g["instanceId"] = "t963_" + tag
	var stype := XOrbs.WEAPON_TYPE if kind == "weapon" else XOrbs.ARMOR_TYPE
	g["augmentSlots"] = []
	for _i in gems.size():
		g.augmentSlots.append(stype)
	XOrbs.ensure(g)
	for i in gems.size():
		var gid := int(gems[i])
		s.gain_item(gid, 1)
		XOrbs.apply(g, XDB.rec("Items", gid), i, s)
	return g


func _wound_on(b: XBattler) -> void:
	if b.has_meta(XTianqiSkills.LOCK_META):
		b.remove_meta(XTianqiSkills.LOCK_META)
	b.add_state(53)
	b.param_mark_dirty()
	b.param_refresh()


func _wound_off(b: XBattler) -> void:
	b.remove_state(53)
	if b.has_meta(XTianqiSkills.LOCK_META):
		b.remove_meta(XTianqiSkills.LOCK_META)
	b.param_mark_dirty()
	b.param_refresh()


func _put_breaker_weapon(s: XState, a: XActor, key: String) -> void:
	a.keep_unequippable = true
	var r := RandomNumberGenerator.new()
	r.seed = 963
	var inst := XTianqiBreaker.make(key, "seal", s, func(): return r.randf())
	s.register_gear(inst)
	XTianqiAffixRoll.set_affixes(inst, [])
	a.equips[0] = inst
	a.param_mark_dirty()
	a.refresh_passive()
	a.param_refresh()


func _has_zero_regen(logs: Array, target = null) -> bool:
	for l in logs:
		if not (l is Dictionary):
			continue
		if str(l.get("type", "")) == "regen":
			if target == null or is_same(l.get("target"), target):
				if is_zero_approx(float(l.get("hp", 0.0))):
					return true
	return false


func _has_regen_for(logs: Array, target) -> bool:
	for l in logs:
		if l is Dictionary and str(l.get("type", "")) == "regen" and is_same(l.get("target"), target):
			return true
	return false


# ---- 1. 共用函数与防重复乘 ----

func _test_helper_and_no_double() -> void:
	var s := _new_tq(96301)
	var a: XActor = s.actor(int(s.party[0]))
	_clear_states(a)
	_set_rec_boost(s, a, true)
	_check("helper_rec_is_1_5", is_equal_approx(a.rec, 1.5), a.rec)
	for k in ["ally_heal", "regen_end", "self_cast"]:
		_check("helper_eat_%s_boost" % k, is_equal_approx(XTianqiCombat.heal_amount(a, 1000.0, k, s), 1500.0))
	for k in ["drain", "kill", "lethal_save", "other"]:
		_check("helper_noeat_%s_boost" % k, is_equal_approx(XTianqiCombat.heal_amount(a, 1000.0, k, s), 1000.0))
	_check("helper_neg_untouched", is_equal_approx(XTianqiCombat.heal_amount(a, -500.0, "self_cast", s), -500.0))
	_wound_on(a)
	for k in ["ally_heal", "regen_end", "self_cast"]:
		_check("helper_eat_%s_wound" % k, is_equal_approx(XTianqiCombat.heal_amount(a, 1000.0, k, s), 0.0))
	for k in ["drain", "kill", "lethal_save", "other"]:
		_check("helper_noeat_%s_wound" % k, is_equal_approx(XTianqiCombat.heal_amount(a, 1000.0, k, s), 1000.0))
	XTianqiCombat.HEAL_REC_UNIFY = false
	_check("helper_switch_off_rollback", is_equal_approx(XTianqiCombat.heal_amount(a, 1000.0, "ally_heal", s), 1000.0))
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(a)

	# 已有通路（type 3、effect 11、原生 hrg、催花）不乘两次
	var lg := _logic(s)
	var u: XActor = lg.actors[0]
	_clear_states(u)
	_set_rec_boost(s, u, false)
	var sk3 := {"id": 990963, "name": "测治疗", "scope": 7, "hitType": 0, "damage": {"type": 3, "elementId": 0, "formula": "1000", "variance": 0, "critical": false}, "effects": []}
	var h1 := -float(XDamage.calculate(sk3, u, u, {"random": null, "variance": false}).value)
	_set_rec_boost(s, u, true)
	var h15 := -float(XDamage.calculate(sk3, u, u, {"random": null, "variance": false}).value)
	_check("no_double_type3_rec15", is_equal_approx(h15, floorf(h1 * 1.5)), [h1, h15])
	_wound_on(u)
	var h0 := -float(XDamage.calculate(sk3, u, u, {"random": null, "variance": false}).value)
	_check("type3_wound_zero", is_equal_approx(h0, 0.0), h0)
	_wound_off(u)

	# effect 11
	u.hp = floorf(u.mhp * 0.2)
	var b11 := u.hp
	var r11 := {"skill": {"id": 0, "effects": []}, "hp": 0.0, "record_hp": 0.0}
	lg._effect(u, u, {"code": 11, "dataId": 0, "value1": 0.1, "value2": 0.0}, r11)
	_check("no_double_eff11_rec15", is_equal_approx(u.hp - b11, floorf(u.mhp * 0.1 * 1.5)), [u.hp - b11, floorf(u.mhp * 0.1 * 1.5)])
	_wound_on(u)
	u.hp = floorf(u.mhp * 0.2)
	b11 = u.hp
	lg._effect(u, u, {"code": 11, "dataId": 0, "value1": 0.1, "value2": 0.0}, r11)
	_check("eff11_wound_zero", is_equal_approx(u.hp - b11, 0.0), u.hp - b11)
	_wound_off(u)

	# 原生 hrg 再生（state 283 正再生）
	u.add_state(283)
	u.param_mark_dirty()
	u.param_refresh()
	var hrg := float(u.hrg)
	u.hp = floorf(u.mhp * 0.2)
	var bhr := u.hp
	var rlogs := []
	lg._regenerate(u, rlogs)
	_check("no_double_hrg_rec15", hrg > 0.0 and is_equal_approx(u.hp - bhr, floorf(u.mhp * hrg * 1.5)), [u.hp - bhr, floorf(u.mhp * hrg * 1.5)])
	_wound_on(u)
	u.hp = floorf(u.mhp * 0.2)
	bhr = u.hp
	rlogs.clear()
	lg._regenerate(u, rlogs)
	_check("hrg_wound_zero_no_log", is_equal_approx(u.hp - bhr, 0.0) and not _has_regen_for(rlogs, u), [u.hp - bhr, rlogs])
	_clear_states(u)
	_set_rec_boost(s, u, false)
	lg.end_battle()


# ---- 2. 吃受疗：给别人的治疗 ----

func _test_ally_heals() -> void:
	# 2.1 宝珠「春生」
	var s := _new_tq(96302, [183])
	var u: XActor = s.actor(int(s.party[0]))
	var ally: XActor = s.actor(183)
	u.equips[0] = _make_orb_gear(s, "weapon", 1, "cs_w", [2976, 2996])
	u.equips[1] = _make_orb_gear(s, "armor", 1, "cs_a", [3006])
	u.param_mark_dirty()
	var lg := _logic(s)
	var nat_sk := {"id": 990964, "name": "测自然", "scope": 1, "damage": {"type": 1, "elementId": 6, "formula": "100", "variance": 0, "critical": false}, "effects": []}
	_clear_states(ally)
	_set_rec_boost(s, ally, true)
	for m in lg.actors:
		m.hp = m.mhp
	ally.hp = floorf(ally.mhp * 0.4)
	var lost0 := ally.mhp - ally.hp
	var pre := ally.hp
	var logs := XTianqiOrbSets.end_action(lg, u, nat_sk, true, false)
	var want := minf(floorf(floorf(lost0 * 0.10) * 1.5), lost0)
	_check("chunsheng_rec15", is_equal_approx(ally.hp - pre, want), [ally.hp - pre, want])
	lg.turn += 1
	_wound_on(ally)
	ally.hp = floorf(ally.mhp * 0.4)
	pre = ally.hp
	logs = XTianqiOrbSets.end_action(lg, u, nat_sk, true, false)
	_check("chunsheng_wound_zero_no_log", is_equal_approx(ally.hp - pre, 0.0) and not _has_regen_for(logs, ally), [ally.hp - pre, logs])
	lg.turn += 1
	XTianqiCombat.HEAL_REC_UNIFY = false
	ally.hp = floorf(ally.mhp * 0.4)
	pre = ally.hp
	XTianqiOrbSets.end_action(lg, u, nat_sk, true, false)
	_check("chunsheng_rollback", is_equal_approx(ally.hp - pre, floorf((ally.mhp - pre) * 0.10)), ally.hp - pre)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(ally)
	_set_rec_boost(s, ally, false)
	lg.end_battle()

	# 2.2 七印「无字」普攻后回最低血队友
	var s2 := _new_tq(96303, [183])
	var u2: XActor = s2.actor(int(s2.party[0]))
	var low2: XActor = s2.actor(183)
	var inst_w := XGear.create("weapon", 1, s2)
	inst_w["qiyin"] = {"kind": "weapon", "seal": "mo", "key": ""}
	u2.equips[0] = inst_w
	u2.param_mark_dirty()
	var lg2 := _logic(s2)
	var foe2: XEnemy = lg2.enemies[0]
	_clear_states(low2)
	_set_rec_boost(s2, low2, true)
	u2.hp = u2.mhp
	for m in lg2.actors:
		m.hp = m.mhp
	low2.hp = floorf(low2.mhp * 0.3)
	var p2 := low2.hp
	XTianqiQiyinEffects.begin_action(lg2, u2, u2.attack_skill())
	XTianqiQiyinEffects.after_apply(lg2, u2, u2.attack_skill(), foe2, {"hp": 10000.0, "missed": false, "evaded": false})
	var h_boost := low2.hp - p2
	var want2 := floorf(floorf(10000.0 * XTianqiNoX6.steal_mult(u2) * 10.0 / 100.0 * XTianqiQiyinEffects.heal_mult(lg2, u2, low2)) * 1.5)
	_check("wuzi_rec15", is_equal_approx(h_boost, want2), [h_boost, want2])
	_wound_on(low2)
	low2.hp = floorf(low2.mhp * 0.3)
	p2 = low2.hp
	XTianqiQiyinEffects.begin_action(lg2, u2, u2.attack_skill())
	XTianqiQiyinEffects.after_apply(lg2, u2, u2.attack_skill(), foe2, {"hp": 10000.0, "missed": false, "evaded": false})
	_check("wuzi_wound_zero", is_equal_approx(low2.hp - p2, 0.0), low2.hp - p2)
	XTianqiCombat.HEAL_REC_UNIFY = false
	low2.hp = floorf(low2.mhp * 0.3)
	p2 = low2.hp
	XTianqiQiyinEffects.begin_action(lg2, u2, u2.attack_skill())
	XTianqiQiyinEffects.after_apply(lg2, u2, u2.attack_skill(), foe2, {"hp": 10000.0, "missed": false, "evaded": false})
	_check("wuzi_rollback", low2.hp - p2 > 0.0, low2.hp - p2)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(low2)
	_set_rec_boost(s2, low2, false)
	lg2.end_battle()

	# 2.3 圣咏木槌「三祷」（每人乘自己的受疗）
	var s3 := _new_tq(96304, [168, 170])
	var u3: XActor = s3.actor(int(s3.party[0]))
	var b3: XActor = s3.actor(168)
	var c3: XActor = s3.actor(170)
	var lg3 := _logic(s3)
	_clear_states(u3)
	_clear_states(b3)
	_clear_states(c3)
	_set_rec_boost(s3, u3, true)   # rec = 1.5
	_set_rec_boost(s3, b3, false)  # rec = 1.0
	_wound_on(c3)                  # rec = 0.0
	for m in [u3, b3, c3]:
		m.hp = floorf(m.mhp * 0.3)
	var pu3 := u3.hp
	var pb3 := b3.hp
	var pc3 := c3.hp
	var heal_sk3 := {"id": 990965, "scope": 7, "damage": {"type": 3, "elementId": 0, "formula": "1000"}}
	var un3 := {"heals": 2}
	var f3 := {"u": u3, "skill": heal_sk3, "effect": {"code": "third_prayer", "every": 3, "pct": 30}, "healed": {b3: 2000.0}}
	var logs3 := XTianqiAbyssWeapons._prayer(lg3, un3, f3)
	_check("prayer_each_own_rec",
		is_equal_approx(u3.hp - pu3, floorf(600.0 * 1.5))
		and is_equal_approx(b3.hp - pb3, 600.0)
		and is_equal_approx(c3.hp - pc3, 0.0),
		[u3.hp - pu3, b3.hp - pb3, c3.hp - pc3])
	_check("prayer_wound_no_zero_log", not _has_regen_for(logs3, c3) and not _has_zero_regen(logs3), logs3)
	XTianqiCombat.HEAL_REC_UNIFY = false
	c3.hp = floorf(c3.mhp * 0.3)
	pc3 = c3.hp
	un3.heals = 2
	XTianqiAbyssWeapons._prayer(lg3, un3, f3)
	_check("prayer_rollback", is_equal_approx(c3.hp - pc3, 600.0), c3.hp - pc3)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(c3)
	_set_rec_boost(s3, u3, false)
	lg3.end_battle()

	# 2.4 无声录（HP 吃受疗，TP 照回）
	var s4 := _new_tq(96305, [168])
	var u4: XActor = s4.actor(int(s4.party[0]))
	var ally4: XActor = s4.actor(168)
	_put_breaker_weapon(s4, u4, "wushenglu")
	var lg4 := _logic(s4)
	lg4.start_turn()
	var foe4: XEnemy = lg4.enemies[0]
	_clear_states(ally4)
	_set_rec_boost(s4, ally4, true)
	var guard_sk := XDB.rec("Skills", 2)
	u4.hp = u4.mhp
	for m in lg4.actors:
		m.hp = m.mhp
	ally4.hp = floorf(ally4.mhp * 0.4)
	ally4.tp = 0.0
	var p4 := ally4.hp
	lg4.act(u4, guard_sk, u4)
	_check("wushenglu_rec15", is_equal_approx(ally4.hp - p4, floorf(floorf(ally4.mhp * 0.06) * 1.5)), [ally4.hp - p4, floorf(floorf(ally4.mhp * 0.06) * 1.5)])
	_wound_on(ally4)
	ally4.hp = floorf(ally4.mhp * 0.4)
	ally4.tp = 0.0
	p4 = ally4.hp
	lg4.act(u4, guard_sk, u4)
	_check("wushenglu_wound_hp0_tp_ok", is_equal_approx(ally4.hp - p4, 0.0) and ally4.tp >= 8.0, [ally4.hp - p4, ally4.tp])
	XTianqiCombat.HEAL_REC_UNIFY = false
	ally4.hp = floorf(ally4.mhp * 0.4)
	p4 = ally4.hp
	lg4.act(u4, guard_sk, u4)
	_check("wushenglu_rollback", is_equal_approx(ally4.hp - p4, floorf(ally4.mhp * 0.06)), ally4.hp - p4)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(ally4)
	_set_rec_boost(s4, ally4, false)
	XTianqiBreaker.finish(lg4)
	lg4.end_battle()

	# 2.5 里德全队回复（天道吃受疗，饿鬼道吸血在 non_rec 测）
	var s5 := _new_tq(96306, [183])
	var r5: XActor = s5.actor(183)
	var m5: XActor = s5.actor(int(s5.party[0]))
	var lg5 := _logic(s5)
	_clear_states(m5)
	_set_rec_boost(s5, m5, true)
	m5.hp = floorf(m5.mhp * 0.3)
	var p5 := m5.hp
	var rlogs5 := []
	XTianqiReid._heal(lg5, m5, floorf(m5.mhp * 0.15), rlogs5, "ally_heal")
	_check("reid_heaven_rec15", is_equal_approx(m5.hp - p5, floorf(floorf(m5.mhp * 0.15) * 1.5)), [m5.hp - p5, floorf(floorf(m5.mhp * 0.15) * 1.5)])
	_wound_on(m5)
	m5.hp = floorf(m5.mhp * 0.3)
	p5 = m5.hp
	rlogs5.clear()
	XTianqiReid._heal(lg5, m5, floorf(m5.mhp * 0.15), rlogs5, "ally_heal")
	_check("reid_heaven_wound_zero_no_log", is_equal_approx(m5.hp - p5, 0.0) and rlogs5.is_empty(), [m5.hp - p5, rlogs5])
	XTianqiCombat.HEAL_REC_UNIFY = false
	m5.hp = floorf(m5.mhp * 0.3)
	p5 = m5.hp
	XTianqiReid._heal(lg5, m5, floorf(m5.mhp * 0.15), rlogs5, "ally_heal")
	_check("reid_heaven_rollback", is_equal_approx(m5.hp - p5, floorf(m5.mhp * 0.15)), m5.hp - p5)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(m5)
	_set_rec_boost(s5, m5, false)
	lg5.end_battle()


# ---- 3. 吃受疗：回合末或状态结束时回复 ----

func _test_regen_end_heals() -> void:
	# 3.1 心之钢
	var s1 := _new_tq(96307)
	var a1: XActor = s1.actor(int(s1.party[0]))
	a1.equips[1] = XGear.create("armor", XHeartsteel.ARMOR, s1)
	a1.param_mark_dirty()
	var lg1 := _logic(s1)
	_clear_states(a1)
	_set_rec_boost(s1, a1, true)
	a1.hp = floorf(a1.mhp * 0.3)
	var p1 := a1.hp
	XHeartsteel._healed_turn = -1
	XHeartsteel.end_turn(lg1)
	_check("heartsteel_rec15", is_equal_approx(a1.hp - p1, floorf(floorf(a1.mhp * 0.03) * 1.5)), [a1.hp - p1, floorf(floorf(a1.mhp * 0.03) * 1.5)])
	_wound_on(a1)
	a1.hp = floorf(a1.mhp * 0.3)
	p1 = a1.hp
	XHeartsteel._healed_turn = -1
	XHeartsteel.end_turn(lg1)
	_check("heartsteel_wound_zero", is_equal_approx(a1.hp - p1, 0.0), a1.hp - p1)
	XTianqiCombat.HEAL_REC_UNIFY = false
	a1.hp = floorf(a1.mhp * 0.3)
	p1 = a1.hp
	XHeartsteel._healed_turn = -1
	XHeartsteel.end_turn(lg1)
	_check("heartsteel_rollback", is_equal_approx(a1.hp - p1, floorf(a1.mhp * 0.03)), a1.hp - p1)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(a1)
	_set_rec_boost(s1, a1, false)
	lg1.end_battle()

	# 3.2 米拉不灭龙血
	var s2 := _new_tq(96308, [168])
	var mira: XActor = s2.actor(168)
	s2.actor_advance[168] = 3
	mira.learn_skill(10154)
	mira.learn_skill(10161)
	var lg2 := _logic(s2)
	mira.add_state(XMira.DRAGON)
	_set_rec_boost(s2, mira, true)
	mira.hp = floorf(mira.mhp * 0.3)
	var p2 := mira.hp
	var mlogs := []
	XMira.turn_end(lg2, mira, mlogs)
	_check("mira_rec15", is_equal_approx(mira.hp - p2, floorf(floorf(mira.mhp * 0.05) * 1.5)), [mira.hp - p2, floorf(floorf(mira.mhp * 0.05) * 1.5)])
	_wound_on(mira)
	mira.hp = floorf(mira.mhp * 0.3)
	p2 = mira.hp
	mlogs.clear()
	XMira.turn_end(lg2, mira, mlogs)
	_check("mira_wound_zero_no_log", is_equal_approx(mira.hp - p2, 0.0) and mlogs.is_empty(), [mira.hp - p2, mlogs])
	XTianqiCombat.HEAL_REC_UNIFY = false
	mira.hp = floorf(mira.mhp * 0.3)
	p2 = mira.hp
	XMira.turn_end(lg2, mira, mlogs)
	_check("mira_rollback", is_equal_approx(mira.hp - p2, floorf(mira.mhp * 0.05)), mira.hp - p2)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(mira)
	_set_rec_boost(s2, mira, false)
	lg2.end_battle()

	# 3.3 月魄剑匣
	var s3 := _new_tq(96309, [170])
	var jl: XActor = s3.actor(170)
	var ally3: XActor = s3.actor(int(s3.party[0]))
	var lg3 := _logic(s3)
	_clear_states(ally3)
	_set_rec_boost(s3, ally3, true)
	ally3.hp = floorf(ally3.mhp * 0.3)
	var p3 := ally3.hp
	XYomiJingliu._refund = {ally3: 2000.0}
	var ylogs := XYomiJingliu.tq_end_turn(lg3)
	_check("yuepo_rec15", is_equal_approx(ally3.hp - p3, floorf(1000.0 * 1.5)), [ally3.hp - p3, 1500.0])
	_wound_on(ally3)
	ally3.hp = floorf(ally3.mhp * 0.3)
	p3 = ally3.hp
	XYomiJingliu._refund = {ally3: 2000.0}
	ylogs = XYomiJingliu.tq_end_turn(lg3)
	_check("yuepo_wound_zero_no_log", is_equal_approx(ally3.hp - p3, 0.0) and ylogs.is_empty(), [ally3.hp - p3, ylogs])
	XTianqiCombat.HEAL_REC_UNIFY = false
	ally3.hp = floorf(ally3.mhp * 0.3)
	p3 = ally3.hp
	XYomiJingliu._refund = {ally3: 2000.0}
	XYomiJingliu.tq_end_turn(lg3)
	_check("yuepo_rollback", is_equal_approx(ally3.hp - p3, 1000.0), ally3.hp - p3)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(ally3)
	_set_rec_boost(s3, ally3, false)
	lg3.end_battle()

	# 3.4 杰诺「领袖精神」
	var s4 := _new_tq(96310, [64])
	var jn: XActor = s4.actor(64)
	var w64_gear := XGear.create("armor", 1, s4)
	w64_gear[XTianqiWeakAffix.ITEM_KEY] = {"key": "w64"}
	jn.equips[1] = w64_gear
	jn.param_mark_dirty()
	var lg4 := _logic(s4)
	_clear_states(jn)
	_set_rec_boost(s4, jn, true)
	jn.hp = floorf(jn.mhp * 0.2)
	var p4 := jn.hp
	XTianqiWeakB3A._stock(lg4, jn, "w64").wait = true
	var jlogs := XTianqiWeakB3A.rise(lg4)
	var want_j := floorf(floorf(jn.mhp * XTianqiWeakB3A._n("w64", "heal") / 100.0) * 1.5)
	_check("jienuo_rec15", is_equal_approx(jn.hp - p4, want_j) and not jlogs.is_empty(), [jn.hp - p4, want_j, jlogs])
	_wound_on(jn)
	jn.hp = floorf(jn.mhp * 0.2)
	p4 = jn.hp
	XTianqiWeakB3A._stock(lg4, jn, "w64").wait = true
	jlogs = XTianqiWeakB3A.rise(lg4)
	_check("jienuo_wound_zero_no_log", is_equal_approx(jn.hp - p4, 0.0) and jlogs.is_empty(), [jn.hp - p4, jlogs])
	XTianqiCombat.HEAL_REC_UNIFY = false
	jn.hp = floorf(jn.mhp * 0.2)
	p4 = jn.hp
	XTianqiWeakB3A._stock(lg4, jn, "w64").wait = true
	XTianqiWeakB3A.rise(lg4)
	_check("jienuo_rollback", is_equal_approx(jn.hp - p4, floorf(jn.mhp * XTianqiWeakB3A._n("w64", "heal") / 100.0)), jn.hp - p4)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(jn)
	_set_rec_boost(s4, jn, false)
	lg4.end_battle()

	# 3.5 2a: XExtDot 持续回复（state 57 治愈之歌，无浮动取样；持续扣血不受影响）
	var s5 := _new_tq(96311)
	var a5: XActor = s5.actor(int(s5.party[0]))
	var lg5 := _logic(s5)
	_clear_states(a5)
	_set_rec_boost(s5, a5, false)
	a5.add_state(57)
	var dot_logs := []
	a5.hp = floorf(a5.mhp * 0.2)
	var p5 := a5.hp
	XExtDot.tick(lg5, a5, dot_logs)
	var base_dot := a5.hp - p5
	_set_rec_boost(s5, a5, true)
	a5.hp = floorf(a5.mhp * 0.2)
	p5 = a5.hp
	dot_logs.clear()
	lg5.random = XBattleRandom.create("0000000000000963")
	XExtDot.tick(lg5, a5, dot_logs)
	var boost_dot := a5.hp - p5
	_check("extdot_heal_rec15", base_dot > 0.0 and boost_dot > base_dot * 1.15, [base_dot, boost_dot])
	_wound_on(a5)
	a5.hp = floorf(a5.mhp * 0.2)
	p5 = a5.hp
	dot_logs.clear()
	XExtDot.tick(lg5, a5, dot_logs)
	_check("extdot_heal_wound_zero_no_log", is_equal_approx(a5.hp - p5, 0.0) and dot_logs.is_empty(), [a5.hp - p5, dot_logs])
	XTianqiCombat.HEAL_REC_UNIFY = false
	a5.hp = floorf(a5.mhp * 0.2)
	p5 = a5.hp
	XExtDot.tick(lg5, a5, dot_logs)
	_check("extdot_heal_rollback", a5.hp - p5 > 0.0, a5.hp - p5)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_clear_states(a5)
	_set_rec_boost(s5, a5, false)
	lg5.end_battle()

	# 3.6 2d: 四骑士证道敌方回合末持续回复（_zd_regen）
	var s6 := Kit.new_game("zhengdao", "war", 96312)
	var lg6 := _logic(s6)
	var kn: XEnemy = lg6.enemies[0]
	var f6 := {"knight": kn, "mode": "body", "key": "zhengdao", "line": "death", "tier": 4, "layer": 6}
	var rate6 := XTianqiHorsemen.zd_regen_rate(f6)
	if rate6 <= 0.0:
		f6["line"] = "war"
		rate6 = XTianqiHorsemen.zd_regen_rate(f6)
	_check("zd_regen_rate_positive", rate6 > 0.0, rate6)
	_clear_states(kn)
	kn.hp = floorf(kn.mhp * 0.5)
	var pk := kn.hp
	var klogs := []
	XTianqiHorsemen._zd_regen(lg6, f6, klogs)
	_check("zd_regen_normal", is_equal_approx(kn.hp - pk, floorf(kn.mhp * rate6)), [kn.hp - pk, floorf(kn.mhp * rate6)])
	_wound_on(kn)
	kn.hp = floorf(kn.mhp * 0.5)
	pk = kn.hp
	klogs.clear()
	XTianqiHorsemen._zd_regen(lg6, f6, klogs)
	_check("zd_regen_wound_zero_no_log", is_equal_approx(kn.hp - pk, 0.0) and klogs.is_empty(), [kn.hp - pk, klogs])
	XTianqiCombat.HEAL_REC_UNIFY = false
	kn.hp = floorf(kn.mhp * 0.5)
	pk = kn.hp
	XTianqiHorsemen._zd_regen(lg6, f6, klogs)
	_check("zd_regen_rollback", is_equal_approx(kn.hp - pk, floorf(kn.mhp * rate6)), kn.hp - pk)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_clear_states(kn)
	lg6.end_battle()


# ---- 4. 吃受疗：放招／反击时自己回 ----

func _test_self_cast_heals() -> void:
	# 4.1 self_heal 五招：10070、2612、7120、7129、8018
	var s1 := _new_tq(96313)
	var a1: XActor = s1.actor(int(s1.party[0]))
	a1.learn_skill(2614)  # 2612 醉拳前置
	var lg1 := _logic(s1)
	for pair in [[10070, 0.2], [2612, 0.1], [7120, 0.1], [7129, 0.15], [8018, 0.05]]:
		var sid: int = int(pair[0])
		var pct: float = float(pair[1])
		var sk := XDB.rec("Skills", sid)
		_clear_states(a1)
		_set_rec_boost(s1, a1, true)
		a1.hp = floorf(a1.mhp * 0.3)
		var p := a1.hp
		XTianqiSkills._self_heal(a1, sk, lg1)
		_check("self_heal_%d_rec15" % sid, is_equal_approx(a1.hp - p, floorf(floorf(a1.mhp * pct) * 1.5)), [a1.hp - p, floorf(floorf(a1.mhp * pct) * 1.5)])
		_wound_on(a1)
		a1.hp = floorf(a1.mhp * 0.3)
		p = a1.hp
		XTianqiSkills._self_heal(a1, sk, lg1)
		_check("self_heal_%d_wound_zero" % sid, is_equal_approx(a1.hp - p, 0.0), a1.hp - p)
		XTianqiCombat.HEAL_REC_UNIFY = false
		a1.hp = floorf(a1.mhp * 0.3)
		p = a1.hp
		XTianqiSkills._self_heal(a1, sk, lg1)
		_check("self_heal_%d_rollback" % sid, is_equal_approx(a1.hp - p, floorf(a1.mhp * pct)), a1.hp - p)
		XTianqiCombat.HEAL_REC_UNIFY = true
		_wound_off(a1)
	_set_rec_boost(s1, a1, false)
	lg1.end_battle()

	# 4.2 咩咩子「破棘灭尽旋·极」
	var s2 := _new_tq(96314, [182])
	var mm: XActor = s2.actor(182)
	mm.learn_skill(XTianqiMiemiezi.MM_KING_DIVE)
	XTianqiMiemiezi.set_king(true, s2)
	var lg2 := _logic(s2)
	var foe2: XEnemy = lg2.enemies[0]
	var dive_sk := XDB.rec("Skills", XTianqiMiemiezi.MM_KING_DIVE)
	_clear_states(mm)
	_set_rec_boost(s2, mm, true)
	XTianqiMiemiezi.set_lacer(lg2, foe2, 3)
	mm.hp = floorf(mm.mhp * 0.3)
	var p2 := mm.hp
	XTianqiMiemiezi.begin(lg2, mm, dive_sk)
	XTianqiMiemiezi.finish(lg2, mm, dive_sk)
	var want_mm := floorf(floorf(mm.mhp * minf(XTianqiMiemiezi.DIVE_HEAL_CAP, XTianqiMiemiezi.DIVE_HEAL_PER * 3.0)) * 1.5)
	_check("miemiezi_dive_rec15", absf((mm.hp - p2) - want_mm) <= 2.0, [mm.hp - p2, want_mm])
	_wound_on(mm)
	XTianqiMiemiezi.set_lacer(lg2, foe2, 3)
	mm.hp = floorf(mm.mhp * 0.3)
	p2 = mm.hp
	XTianqiMiemiezi.begin(lg2, mm, dive_sk)
	XTianqiMiemiezi.finish(lg2, mm, dive_sk)
	_check("miemiezi_dive_wound_zero", is_equal_approx(mm.hp - p2, 0.0), mm.hp - p2)
	XTianqiCombat.HEAL_REC_UNIFY = false
	XTianqiMiemiezi.set_lacer(lg2, foe2, 3)
	mm.hp = floorf(mm.mhp * 0.3)
	p2 = mm.hp
	XTianqiMiemiezi.begin(lg2, mm, dive_sk)
	XTianqiMiemiezi.finish(lg2, mm, dive_sk)
	_check("miemiezi_dive_rollback", mm.hp - p2 > 0.0, mm.hp - p2)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(mm)
	_set_rec_boost(s2, mm, false)
	lg2.end_battle()

	# 4.3 动作脚本 HP +N（sequence_gain + ActionSequence）：995/2358/3647/6271/8044/4029，负值不动，敌群事件(subject=null)不动，重伤不塞 0 进 _gains
	var s3 := _new_tq(96315)
	var a3: XActor = s3.actor(int(s3.party[0]))
	var lg3 := _logic(s3)
	_clear_states(a3)
	_set_rec_boost(s3, a3, true)
	a3.hp = floorf(a3.mhp * 0.3)
	var p3 := a3.hp
	var got_pos := lg3.sequence_gain(a3, "HP", 1000.0, a3)
	_check("seq_hp_plus_rec15", is_equal_approx(a3.hp - p3, 1500.0) and is_equal_approx(got_pos, 1500.0), [a3.hp - p3, got_pos])
	# 负值扣自己血不受受疗影响
	p3 = a3.hp
	lg3.sequence_gain(a3, "HP", -500.0, a3)
	_check("seq_hp_neg_rec15_untouched", is_equal_approx(p3 - a3.hp, 500.0), p3 - a3.hp)
	# 重伤时 HP +N 为 0 且 ActionSequence 不塞 [t, "HP", 0.0] 进 _gains；扣自己血照扣；敌群事件（subject=null）照加
	_wound_on(a3)
	a3.hp = floorf(a3.mhp * 0.3)
	p3 = a3.hp
	var got_zero := lg3.sequence_gain(a3, "HP", 1000.0, a3)
	_check("seq_hp_plus_wound_zero", is_equal_approx(a3.hp - p3, 0.0) and is_equal_approx(got_zero, 0.0), [a3.hp - p3, got_zero])
	# 验证 ActionSequence._resource_change 对重伤不写入 _gains（避免 sequence_player 弹 +0）
	var seq := XActionSequence.new()
	seq.logic = lg3
	seq.user = a3
	seq.skill = XDB.rec("Skills", 2358)
	seq.targets = [lg3.enemies[0]]
	seq._resources = lg3._new_lifecycle_resources()
	seq._gains = []
	seq._modify("HP", "HP +30%", [a3], "user")
	_check("seq_wound_no_zero_popup_gain", seq._gains.is_empty(), seq._gains)
	# 负值扣血在重伤下照常扣
	p3 = a3.hp
	lg3.sequence_gain(a3, "HP", -500.0, a3)
	_check("seq_hp_neg_wound_untouched", is_equal_approx(p3 - a3.hp, 500.0), p3 - a3.hp)
	# 敌群事件（subject == null）不受受疗影响
	p3 = a3.hp
	lg3.sequence_gain(a3, "HP", 1000.0, null)
	_check("seq_event_null_subject_untouched", is_equal_approx(a3.hp - p3, 1000.0), a3.hp - p3)
	# 关开关退回
	XTianqiCombat.HEAL_REC_UNIFY = false
	a3.hp = floorf(a3.mhp * 0.3)
	p3 = a3.hp
	lg3.sequence_gain(a3, "HP", 1000.0, a3)
	_check("seq_hp_plus_rollback", is_equal_approx(a3.hp - p3, 1000.0), a3.hp - p3)
	XTianqiCombat.HEAL_REC_UNIFY = true
	# 实招确认：2358 破血狂攻（Hp +30%: user）、6271 潮汐·龙语（Hp +20%: user）走完整序列
	for sid_seq in [2358, 6271, 8044, 995, 3647, 4029]:
		var sk_s := XDB.rec("Skills", sid_seq)
		_check("seq_skill_%d_present" % sid_seq, not sk_s.is_empty())
	_wound_off(a3)
	_set_rec_boost(s3, a3, false)
	lg3.end_battle()

	# 4.4 铁壁护腕反击后自回
	var s4 := _new_tq(96316)
	var a4: XActor = s4.actor(int(s4.party[0]))
	_put_breaker_weapon(s4, a4, "tiebihuwan")
	var lg4 := _logic(s4)
	lg4.start_turn()
	var foe4: XEnemy = lg4.enemies[0]
	foe4.add_param(2, -foe4.atk + 10.0)
	foe4.param_refresh()
	_clear_states(a4)
	_set_rec_boost(s4, a4, true)
	a4.hp = floorf(a4.mhp * 0.7)
	var p4 := a4.hp
	var hit_logs4 := lg4.act(foe4, foe4.attack_skill(), a4)
	var dealt4 := 0.0
	for l in hit_logs4:
		if l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("target"), a4):
			dealt4 += maxf(0.0, float(l.get("hp", 0.0)))
	var want_tb := floorf(floorf(a4.mhp * 0.05) * 1.5)
	_check("tiebi_rec15", absf((a4.hp - (p4 - dealt4)) - want_tb) <= 2.0, [a4.hp - (p4 - dealt4), want_tb])
	_wound_on(a4)
	a4.hp = floorf(a4.mhp * 0.7)
	p4 = a4.hp
	hit_logs4 = lg4.act(foe4, foe4.attack_skill(), a4)
	dealt4 = 0.0
	for l in hit_logs4:
		if l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("target"), a4):
			dealt4 += maxf(0.0, float(l.get("hp", 0.0)))
	_check("tiebi_wound_zero", absf((a4.hp - (p4 - dealt4))) <= 1.0, [a4.hp, p4, dealt4])
	lg4.end_turn()
	lg4.start_turn()
	XTianqiCombat.HEAL_REC_UNIFY = false
	a4.hp = floorf(a4.mhp * 0.7)
	p4 = a4.hp
	hit_logs4 = lg4.act(foe4, foe4.attack_skill(), a4)
	dealt4 = 0.0
	for l in hit_logs4:
		if l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("target"), a4):
			dealt4 += maxf(0.0, float(l.get("hp", 0.0)))
	_check("tiebi_rollback", absf((a4.hp - (p4 - dealt4)) - floorf(a4.mhp * 0.05)) <= 2.0, [a4.hp - (p4 - dealt4), floorf(a4.mhp * 0.05)])
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(a4)
	_set_rec_boost(s4, a4, false)
	XTianqiBreaker.finish(lg4)
	lg4.end_battle()

	# 4.5 2c: 流萤天启篇完全燃烧（按差值吃受疗）
	var s5 := _new_tq(96317, [179])
	var ly: XActor = s5.actor(179)
	ly.learn_skill(XLiuying.RANSHAO)
	var lg5 := _logic(s5)
	var foe5: XEnemy = lg5.enemies[0]
	var rs_sk := XDB.rec("Skills", XLiuying.RANSHAO)
	# 挂 653 假酒（rec ×0.5）：差值只回一半
	_clear_states(ly)
	ly.add_state(653)
	ly.param_mark_dirty()
	ly.param_refresh()
	ly.hp = floorf(ly.mhp * 0.4)
	var miss5 := ly.mhp - ly.hp
	var p5 := ly.hp
	XLiuying._frame = {}
	XLiuying.apply(lg5, ly, rs_sk, foe5)
	var want_ly := floorf(miss5 * ly.rec)
	_check("liuying_ranshao_rec_half", absf((ly.hp - p5) - want_ly) <= 2.0, [ly.hp - p5, want_ly, ly.rec])
	# 重伤 53：不回血
	_clear_states(ly)
	_wound_on(ly)
	ly.state_data["_codexLbRsReady"] = 0
	ly.hp = floorf(ly.mhp * 0.4)
	p5 = ly.hp
	XLiuying._frame = {}
	XLiuying.apply(lg5, ly, rs_sk, foe5)
	_check("liuying_ranshao_wound_zero", is_equal_approx(ly.hp - p5, 0.0), ly.hp - p5)
	# 关开关退回：重伤照样回满
	XTianqiCombat.HEAL_REC_UNIFY = false
	ly.state_data["_codexLbRsReady"] = 0
	ly.hp = floorf(ly.mhp * 0.4)
	XLiuying._frame = {}
	XLiuying.apply(lg5, ly, rs_sk, foe5)
	_check("liuying_ranshao_rollback", is_equal_approx(ly.hp, ly.mhp), [ly.hp, ly.mhp])
	XTianqiCombat.HEAL_REC_UNIFY = true
	_clear_states(ly)
	lg5.end_battle()


# ---- 5. 不吃受疗（无重伤 rec=1.5 与 重伤 rec=0 均照原值回） ----

func _test_non_rec_heals() -> void:
	var s := _new_tq(96318, [180, 181, 182, 183, 65])
	var a: XActor = s.actor(int(s.party[0]))
	var gojo: XActor = s.actor(180)
	var fk: XActor = s.actor(181)
	var mm: XActor = s.actor(182)
	var reid: XActor = s.actor(183)
	var sq: XActor = s.actor(65)
	XTianqiFukong.set_fukong_route(fk, "alien")
	XTianqiMiemiezi.set_king(true, s)
	var lg := _logic(s)
	var foe: XEnemy = lg.enemies[0]

	# 5.1 YEP 吸血（_life_steal）
	var ls_sk := {"id": 990966, "hitType": 1, "lifeSteal": {"hpRate": 0.2}, "damage": {"type": 1, "elementId": 0}}
	_set_rec_boost(s, a, true)
	var ls_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(a)
		if mode == "wound":
			_wound_on(a)
		a.hp = floorf(a.mhp * 0.3)
		var p := a.hp
		lg._action_resources = lg._new_lifecycle_resources()
		lg._action_resources.labels[a] = lg.stable_id(a)
		lg._life_steal(a, 10000.0, ls_sk, foe)
		lg._action_resources = null
		var got := a.hp - p
		if mode == "boost":
			ls_base = got
		_check("yep_lifesteal_%s" % mode, got > 0.0 and is_equal_approx(got, ls_base), [mode, got, ls_base])

	# 5.2 吸取（damage.type == 5）
	var dr_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(a)
		if mode == "wound":
			_wound_on(a)
		a.hp = floorf(a.mhp * 0.3)
		var p := a.hp
		lg._action_resources = lg._new_lifecycle_resources()
		lg._action_resources.labels[a] = lg.stable_id(a)
		lg._action_resources.labels[foe] = lg.stable_id(foe)
		lg._execute_hp_damage(a, foe, 5000.0, true)
		lg._action_resources = null
		var got := a.hp - p
		if mode == "boost":
			dr_base = got
		_check("drain_type5_%s" % mode, got > 0.0 and is_equal_approx(got, dr_base), [mode, got, dr_base])

	# 5.3 词条吸血 + 词条斩获
	var aff_gear := {"kind": "armor", "name": "测试词条", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3,
		"tianqi_affixes": [{"key": "lifesteal", "tier": 4, "grade": "perfect", "extra": {}}, {"key": "harvest", "tier": 4, "grade": "perfect", "extra": {}}]}
	a.equips[1] = aff_gear
	a.param_mark_dirty()
	var aff_ls_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(a)
		if mode == "wound":
			_wound_on(a)
		a.hp = floorf(a.mhp * 0.3)
		var p := a.hp
		XTianqiAffixBattle.begin_action(lg, a, a.attack_skill())
		XTianqiAffixBattle.after_apply(lg, a, a.attack_skill(), foe, {"hp": 10000.0, "missed": false, "evaded": false})
		var got := a.hp - p
		if mode == "boost":
			aff_ls_base = got
		_check("affix_lifesteal_%s" % mode, got > 0.0 and is_equal_approx(got, aff_ls_base), [mode, got, aff_ls_base])
	# 斩获击杀回血
	var harv_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(a)
		if mode == "wound":
			_wound_on(a)
		a.hp = floorf(a.mhp * 0.3)
		var p := a.hp
		var st_h := XTianqiAffixBattle._store(lg)
		st_h.last = {"u": a, "harvested": false}
		XTianqiAffixBattle.followup_harvest(lg, a)
		var got := a.hp - p
		if mode == "boost":
			harv_base = got
		_check("affix_harvest_%s" % mode, got > 0.0 and is_equal_approx(got, harv_base), [mode, got, harv_base])
	a.equips[1] = null
	a.param_mark_dirty()

	# 5.4 里德饿鬼道吸血
	var rd_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(reid)
		_set_rec_boost(s, reid, mode == "boost")
		if mode == "wound":
			_wound_on(reid)
		reid.hp = floorf(reid.mhp * 0.3)
		var p := reid.hp
		var rl := []
		XTianqiReid._heal(lg, reid, 1000.0, rl, "drain")
		var got := reid.hp - p
		if mode == "boost":
			rd_base = got
		_check("reid_drain_%s" % mode, is_equal_approx(got, 1000.0) and is_equal_approx(got, rd_base), [mode, got])

	# 5.5 咩咩子吸血（ST_ROAR_KING）
	var mm_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(mm)
		mm.add_state(XTianqiMiemiezi.ST_ROAR_KING)
		_set_rec_boost(s, mm, mode == "boost")
		if mode == "wound":
			_wound_on(mm)
		mm.hp = floorf(mm.mhp * 0.3)
		var p := mm.hp
		XTianqiMiemiezi.after_apply(lg, mm, mm.attack_skill(), foe, {"hp": 10000.0, "missed": false, "evaded": false})
		var got := mm.hp - p
		if mode == "boost":
			mm_base = got
		_check("miemiezi_drain_%s" % mode, got > 0.0 and is_equal_approx(got, mm_base), [mode, got, mm_base])

	# 5.6 芙空异化吸血（776）与 异化不死鸟挡致命回血（705）
	fk.learn_skill(XTianqiFukongAlien.P_BLOODFEED)
	fk.learn_skill(XTianqiFukongAlien.P_PHOENIX)
	XTianqiFukongAlien.add_erosion(lg, foe, 5, fk)
	var fk_dr_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(fk)
		_set_rec_boost(s, fk, mode == "boost")
		if mode == "wound":
			_wound_on(fk)
		fk.hp = floorf(fk.mhp * 0.3)
		var p := fk.hp
		XTianqiFukongAlien.after_apply(lg, fk, fk.attack_skill(), foe, {"hp": 10000.0, "missed": false, "evaded": false})
		var got := fk.hp - p
		if mode == "boost":
			fk_dr_base = got
		_check("fukong_drain_%s" % mode, got > 0.0 and is_equal_approx(got, fk_dr_base), [mode, got, fk_dr_base])
	var fk_ph_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(fk)
		_set_rec_boost(s, fk, mode == "boost")
		if mode == "wound":
			_wound_on(fk)
		fk.hp = 1.0
		XTianqiFukongAlien._d(fk).pending_heal = 2000.0
		XTianqiFukongAlien._settle_pending_heal(lg, fk)
		var got := fk.hp - 1.0
		if mode == "boost":
			fk_ph_base = got
		_check("fukong_phoenix_705_%s" % mode, is_equal_approx(got, 2000.0) and is_equal_approx(got, fk_ph_base), [mode, got])

	# 5.7 元素「寄生」回给挂的人
	var par_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(a)
		_set_rec_boost(s, a, mode == "boost")
		if mode == "wound":
			_wound_on(a)
		for m in lg.actors:
			m.hp = m.mhp
		a.hp = floorf(a.mhp * 0.3)
		var p := a.hp
		var pl := []
		XTianqiElementEffects._parasite_heal(lg, a, 1200.0, pl)
		var got := a.hp - p
		if mode == "boost":
			par_base = got
		_check("parasite_heal_%s" % mode, is_equal_approx(got, 1200.0) and is_equal_approx(got, par_base), [mode, got])

	# 5.8 苍穹不灭「护佑」挡致命后回血
	_set_rec_boost(s, a, true)
	var aeg_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(a)
		if mode == "wound":
			_wound_on(a)
		a.hp = 1.0
		var st_aeg := XTianqiAbyssWeapons._st(lg)
		st_aeg["aegis_heal"] = [a, 25]
		XTianqiAbyssWeapons.aegis_heal(lg, a)
		var got := a.hp - 1.0
		if mode == "boost":
			aeg_base = got
		_check("aegis_heal_%s" % mode, is_equal_approx(got, floorf(a.mhp * 0.25)) and is_equal_approx(got, aeg_base), [mode, got, floorf(a.mhp * 0.25)])

	# 5.9 烙印「逆命」低血触发回血
	var ral_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(a)
		if mode == "wound":
			_wound_on(a)
		# 找到逆命对应的境支配置
		var rally_key := ""
		var rally_realm := 0
		for rk in XTianqiBrandRealm.data().get("realms", {}):
			for br in XTianqiBrandRealm.data().realms[rk].get("branches", []):
				if str(br.get("effect", {}).get("kind", "")) == "rally":
					rally_key = str(br.key)
					rally_realm = int(rk)
					break
			if rally_key != "":
				break
		if rally_key != "":
			XTianqiBrandRealm.choose(s, a, rally_realm, rally_key)
			var c_br := XTianqiBrand._fc(lg)
			c_br.erase(XTianqiBrandRealm.RALLY)
			c_br[XTianqiBrandRealm.RALLY_HIT] = [a]
			a.hp = floorf(a.mhp * 0.15)
			var p := a.hp
			XTianqiBrandRealm.after_hit(lg)
			var got := a.hp - p
			if mode == "boost":
				ral_base = got
			_check("brand_rally_%s" % mode, got > 0.0 and is_equal_approx(got, ral_base), [mode, got, ral_base])

	# 5.10 复活（龙涎 114）
	for mode in ["boost", "wound"]:
		_clear_states(a)
		_set_rec_boost(s, a, mode == "boost")
		if mode == "wound":
			_wound_on(a)
		a.add_state(114)
		a.hp = 0.0
		a.add_new_state(1)
		var rc_rev := lg._new_lifecycle_resources()
		rc_rev.labels[a] = lg.stable_id(a)
		var rev_ctx := {"target": a, "resources": rc_rev, "random": lg._rule(), "state_id": 114, "emit": func(_x): pass}
		var st114 := XDB.rec("States", 114)
		var rev_eff := {}
		for ef in st114.get("effects", []):
			if ef is Dictionary and str(ef.get("op", "")) == "revive":
				rev_eff = ef
				break
		if not rev_eff.is_empty():
			XStateEffects._revive(rev_eff, a, 114, rev_ctx)
		_check("revive_114_%s" % mode, a.is_alive() and a.hp > 0.0, [mode, a.is_alive(), a.hp])

	# 5.11 五条悟自动反转
	gojo.learn_skill(XGojo.ADV[2])
	_set_rec_boost(s, gojo, true)
	var gj_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(gojo)
		if mode == "wound":
			_wound_on(gojo)
		XGojo.temp(gojo).reversed = false
		gojo.hp = floorf(gojo.mhp * 0.2)
		var p := gojo.hp
		XGojo.after_hit(lg, gojo)
		var got := gojo.hp - p
		if mode == "boost":
			gj_base = got
		_check("gojo_auto_reverse_%s" % mode, is_equal_approx(got, floorf(gojo.mhp * XGojo.AUTO_REVERSE_HEAL)) and is_equal_approx(got, gj_base), [mode, got])

	# 5.12 2b: 孙权 2584 制衡（不吃受疗）
	var s_sq := _new_tq(963181, [65])
	var sq2: XActor = s_sq.actor(65)
	var lg_sq := _logic(s_sq)
	var sq_sk := XDB.rec("Skills", 2584)
	_set_rec_boost(s_sq, sq2, true)
	var sq_base := 0.0
	for mode in ["boost", "wound"]:
		_clear_states(sq2)
		if mode == "wound":
			_wound_on(sq2)
		for m in lg_sq.actors:
			m.hp = m.mhp
		sq2.hp = floorf(sq2.mhp * 0.2)
		var p := sq2.hp
		XTianqiSkills._hp_equalize(lg_sq, sq2, sq_sk)
		var got := sq2.hp - p
		if mode == "boost":
			sq_base = got
		_check("sunquan_zhiheng_2b_%s" % mode, got > 0.0 and is_equal_approx(got, sq_base), [mode, got, sq_base])
	lg_sq.end_battle()

	# 5.13 2e: 死亡线收尸人(363)、死亡线替身(497)、开场 start_recover(2488)、怀玉五条悟领悟反转(687)
	# (a) 怀玉五条悟领悟反转
	var trial_lg := _logic(s)
	var f_gt := {"tier": 1, "gojo": gojo, "awakened": false, "shadow": trial_lg.enemies[0], "queue": []}
	trial_lg.set_meta(XTianqiGojoTrial.META, f_gt)
	for mode in ["boost", "wound"]:
		_clear_states(gojo)
		_set_rec_boost(s, gojo, mode == "boost")
		if mode == "wound":
			_wound_on(gojo)
		f_gt.awakened = false
		gojo.hp = floorf(gojo.mhp * 0.1)
		XTianqiGojoTrial.check_awaken(trial_lg)
		_check("gojo_trial_awaken_2e_%s" % mode, is_equal_approx(gojo.hp, gojo.mhp), [mode, gojo.hp, gojo.mhp])
	trial_lg.end_battle()

	# (b) 开场 start_recover（荒天弟 83 或带 start_recover 的角色）
	var sr_aid := 0
	var sr_need = null
	var sr_pct := 0.0
	for ak in XTianqiSkills.data().get("actors", {}):
		var arr = XTianqiSkills.data().actors[ak].get("start_recover", [])
		if arr is Array and not arr.is_empty():
			sr_aid = int(ak)
			sr_need = arr[0].need
			sr_pct = float(arr[0].hp)
			break
	if sr_aid > 0 and sr_pct > 0.0:
		var s_sr := _new_tq(96319, [sr_aid])
		var asr: XActor = s_sr.actor(sr_aid)
		asr.learn_skill(int(sr_need))
		_set_rec_boost(s_sr, asr, true)
		for mode in ["boost", "wound"]:
			_clear_states(asr)
			if mode == "wound":
				_wound_on(asr)
			asr.hp = floorf(asr.mhp * 0.3)
			var p := asr.hp
			XTianqiSkills.start_turns([asr], [])
			_check("start_recover_2e_%s" % mode, is_equal_approx(asr.hp - p, floorf(asr.mhp * sr_pct)), [mode, asr.hp - p, floorf(asr.mhp * sr_pct)])
	else:
		_check("start_recover_2e_found", false, "no start_recover actor")

	# (c) 死亡线异化：收尸人(363) 与 替身(497)
	var s_da := _new_tq(96320, [168])
	var lg_da := _logic(s_da)
	var e_da: XEnemy = lg_da.enemies[0]
	var vic: XActor = lg_da.actors[1]
	var f_da := {"units": {e_da: {"kind": "reaper", "idx": 1, "base": [e_da.mhp, e_da.mmp, e_da.atk, e_da.def, e_da.mat, e_da.mdf, e_da.agi, e_da.luk]}}, "dead": {}, "lock": {}, "absorbed": {}, "no_revive": {}, "logs": [], "queue": []}
	lg_da.set_meta(XTianqiDeathAlien.META, f_da)
	var r_info := XTianqiDeathAlien.kind_info("reaper")
	for mode in ["normal", "wound"]:
		_clear_states(e_da)
		if mode == "wound":
			_wound_on(e_da)
		f_da.dead = {}
		vic.hp = 0.0
		vic.add_new_state(1)
		e_da.hp = floorf(e_da.mhp * 0.3)
		var p := e_da.hp
		XTianqiDeathAlien._scan_deaths(lg_da)
		_check("death_alien_reaper_2e_%s" % mode, is_equal_approx(e_da.hp - p, floorf(e_da.mhp * float(r_info.heal[1]))), [mode, e_da.hp - p, floorf(e_da.mhp * float(r_info.heal[1]))])
		vic.remove_state(1)
		vic.hp = vic.mhp
	# 替身(497)
	var d_info := XTianqiDeathAlien.kind_info("double")
	f_da.units = {e_da: {"kind": "double", "idx": 1, "used": 0}}
	for mode in ["normal", "wound"]:
		_clear_states(e_da)
		if mode == "wound":
			_wound_on(e_da)
		f_da.units[e_da].used = 0
		vic.remove_state(1)
		vic.hp = floorf(vic.mhp * 0.1)
		e_da.hp = 10.0
		XTianqiDeathAlien.hp_damage(lg_da, lg_da.actors[0], e_da, 999999.0)
		_check("death_alien_double_2e_%s" % mode, is_equal_approx(e_da.hp, maxf(1.0, floorf(e_da.mhp * float(d_info.heal[1])))), [mode, e_da.hp, floorf(e_da.mhp * float(d_info.heal[1]))])
	lg_da.end_battle()
	lg.end_battle()


# ---- 6. T952 P2-7 next_unmute 不整份覆写 ----

func _test_t952_p2_7_next_unmute() -> void:
	var s := _new_tq(96321)
	var a: XActor = s.actor(int(s.party[0]))
	var lg := _logic(s)
	_clear_states(a)
	for sid in [115, 230, 2721, 119]:
		a.add_state(sid)
	XTianqiSkills.counter_depth = 1  # 反击时不吃 next_strike="use"，next_mute 会拿开 230、2721
	var taken := XTianqiSkills.next_mute(lg, a)
	_check("p2_7_muted_230_2721", not a.state_ids.has(230) and not a.state_ids.has(2721) and a.state_ids.has(115) and a.state_ids.has(119), a.state_ids)
	# 模拟算伤期间新增 285 且移除 119
	a.add_state(285)
	a.remove_state(119)
	XTianqiSkills.next_unmute(a, taken)
	_check("p2_7_unmute_preserves_mid_changes",
		a.state_ids.has(230) and a.state_ids.has(2721) and a.state_ids.has(285) and not a.state_ids.has(119) and a.state_ids.has(115),
		a.state_ids)
	# 模拟算伤期间倒下：不把 230/2721 塞回死人身上
	var taken2 := XTianqiSkills.next_mute(lg, a)
	a.hp = 0.0
	a.add_new_state(1)
	XTianqiSkills.next_unmute(a, taken2)
	_check("p2_7_unmute_skips_dead", a.is_dead() and not a.state_ids.has(230) and not a.state_ids.has(2721), a.state_ids)
	XTianqiSkills.counter_depth = 0
	lg.end_battle()


# ---- 7. 重伤 53 文案 ----

func _test_state53_wording() -> void:
	var s := _new_tq(96322)
	var txt := TIP.effect_text(XDB.rec("States", 53))
	_check("state53_wording_exact", txt == "受疗 ×0，治疗与持续回复归零，吸血不受影响；期间不刷新，解除后 2 回合内免疫", txt)


# ---- 8. 西游档同种子零差异 ----

func _test_west_zero_diff() -> void:
	var traces := []
	var s := XState.new_game(3, 1, [8, 168])
	var a0: XActor = s.actor(8)
	var mira: XActor = s.actor(168)
	a0.keep_unequippable = true
	mira.keep_unequippable = true
	a0.change_level(80)
	mira.change_level(80)
	a0.equips[1] = XGear.create("armor", XHeartsteel.ARMOR, s)
	a0.equips[7] = XGear.create("armor", ARMOR_REC_50, s)
	mira.equips[7] = XGear.create("armor", ARMOR_REC_50, s)
	s.actor_advance[168] = 3
	mira.learn_skill(10154)
	mira.learn_skill(10161)
	mira.add_state(XMira.DRAGON)
	a0.param_mark_dirty()
	mira.param_mark_dirty()
	for on in [true, false]:
		XTianqiCombat.HEAL_REC_UNIFY = on
		var lg := XBattleLogic.new()
		lg.setup(1, s, XBattleRandom.create("0000000000000963"))
		_clear_states(a0)
		_clear_states(mira)
		mira.add_state(XMira.DRAGON)
		a0.hp = floorf(a0.mhp * 0.3)
		mira.hp = floorf(mira.mhp * 0.3)
		a0.add_state(53)
		mira.add_state(53)
		a0.add_state(57)
		var t_out := []
		XHeartsteel._healed_turn = -1
		XHeartsteel.end_turn(lg)
		t_out.append("hs=%s" % str(a0.hp))
		var ml := []
		XMira.turn_end(lg, mira, ml)
		t_out.append("mira=%s:%d" % [str(mira.hp), ml.size()])
		var dl := []
		XExtDot.tick(lg, a0, dl)
		t_out.append("dot=%s:%d" % [str(a0.hp), dl.size()])
		lg.sequence_gain(a0, "HP", 500.0, a0)
		t_out.append("seq=%s" % str(a0.hp))
		lg.end_battle()
		traces.append("|".join(PackedStringArray(t_out)))
	XTianqiCombat.HEAL_REC_UNIFY = true
	_check("west_zero_diff", traces[0] == traces[1], traces)


# ---- 9. 量数（--bench）：受疗加成最高的一套治疗队，3 种子改前／改后对比 ----

func _bench() -> void:
	# 两组最高受疗加成治疗队（A477繁茂生长之帽+35% + A171歌者短靴+15% + A841祝福+50%，合计×2.0，再乘穿云弩×1.10 => 单人受疗=2.20；10回合，3种子）：
	# A组（带谷雨）：谷雨(175，春生) + 米拉(168，心之钢+不灭龙血) + 镜流(170，月魄剑匣) + 拉尔(63) —— 含谷雨生命储备→MHP正反馈
	# B组（不带谷雨）：小白龙(40，春生) + 米拉(168，心之钢+不灭龙血) + 镜流(170，月魄剑匣) + 拉尔(63) —— 纯受疗倍率对照
	var seeds := [96301, 96302, 96303]
	for group in [["A_带谷雨", [175, 168, 170, 63]], ["B_不带谷雨", [40, 168, 170, 63]]]:
		var gname: String = str(group[0])
		var ids: Array = group[1]
		print("BENCH_HEADER|%s|队伍=%s|装备=A477(+35%%)+A171(+15%%)+A841(+50%%)+穿云弩(×1.10)=>rec=2.20|10回合×3种子" % [gname, str(ids)])
		for seed_id in seeds:
			var res := {}
			for tag in ["before", "after"]:
				XTianqiCombat.HEAL_REC_UNIFY = (tag == "after")
				var s := Kit.new_game("lianyu", "war", seed_id)
				s.party.clear()
				s.battle_slots.clear()
				for aid in ids:
					XTianqi._joining = true
					s.add_actor(int(aid))
					XTianqi._joining = false
				var healer: XActor = s.actor(int(ids[0]))
				var mira: XActor = s.actor(168)
				var jingliu: XActor = s.actor(170)
				var laer: XActor = s.actor(63)
				var team := [healer, mira, jingliu, laer]
				for m in team:
					m.keep_unequippable = true
					m.change_level(81)
					m.equips = [null, null, null, null, null, null, null, null]
					_put_breaker_weapon(s, m, "chuanyunnu")
					m.equips[2] = XGear.create("armor", ARMOR_REC_35, s)
					m.equips[6] = XGear.create("armor", ARMOR_REC_15, s)
					m.equips[7] = XGear.create("armor", ARMOR_REC_50, s)
					for eq in m.equips:
						if eq is Dictionary:
							XTianqiAffixRoll.set_affixes(eq, [])
					m.param_mark_dirty()
					m.param_refresh()
					m.recover_all()
				# 治疗手镶春生 3 件五阶宝珠（青木 2976、春泽 2996 武器孔 + 长生 3006 防具孔）
				var gw: Dictionary = healer.equips[0]
				gw["instanceId"] = "t963_bench_w_%s_%d" % [tag, seed_id]
				gw["augmentSlots"] = [XOrbs.WEAPON_TYPE, XOrbs.WEAPON_TYPE]
				XOrbs.ensure(gw)
				s.gain_item(2976, 1)
				XOrbs.apply(gw, XDB.rec("Items", 2976), 0, s)
				s.gain_item(2996, 1)
				XOrbs.apply(gw, XDB.rec("Items", 2996), 1, s)
				var ga: Dictionary = healer.equips[2]
				ga["instanceId"] = "t963_bench_a_%s_%d" % [tag, seed_id]
				ga["augmentSlots"] = [XOrbs.ARMOR_TYPE]
				XOrbs.ensure(ga)
				s.gain_item(3006, 1)
				XOrbs.apply(ga, XDB.rec("Items", 3006), 0, s)
				# 米拉穿心之钢 + 学会不灭龙血 3 阶 + 黑龙形态
				var hs_eq := XGear.create("armor", XHeartsteel.ARMOR, s)
				XTianqiAffixRoll.set_affixes(hs_eq, [])
				mira.equips[1] = hs_eq
				s.actor_advance[168] = 3
				mira.learn_skill(10154)
				mira.learn_skill(10161)
				for m in team:
					m.param_mark_dirty()
					m.param_refresh()
					m.recover_all()
				var lg := XBattleLogic.new()
				lg.elite_roll = 100.0
				lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("%016d" % seed_id))
				mira.add_state(XMira.DRAGON)
				mira.param_mark_dirty()
				mira.param_refresh()
				var mhp_start := mira.mhp
				var rng := RandomNumberGenerator.new()
				rng.seed = seed_id + 1000
				var tot_hs := 0.0
				var tot_mira := 0.0
				var tot_yuepo := 0.0
				var tot_chunsheng := 0.0
				var nat_sk := {"id": 990967, "name": "治疗招", "scope": 7, "damage": {"type": 3, "elementId": 6, "formula": "100", "variance": 0, "critical": false}, "effects": []}
				for turn in range(1, 11):
					lg.turn = turn
					for m in team:
						var rate: float = 0.25 + rng.randf() * 0.20
						m.hp = maxf(1.0, floorf(m.mhp * rate))
					# 1) 镜流月魄剑匣抽队友 4% mhp 并记入 _refund
					XYomiJingliu._refund.clear()
					for m in [healer, mira, laer]:
						var drain := floorf(m.mhp * 0.04)
						m.hp = maxf(1.0, m.hp - drain)
						XYomiJingliu._refund[m] = drain
					# 2) 治疗手放自然/治疗招触发春生（给生命比例最低队友回已损 10%）
					var low_before := {}
					for m in team:
						low_before[m] = m.hp
					XTianqiOrbSets.end_action(lg, healer, nat_sk, true, false)
					for m in team:
						tot_chunsheng += maxf(0.0, m.hp - float(low_before[m]))
					# 3) 回合末：心之钢（米拉）
					var b_hs := mira.hp
					XHeartsteel._healed_turn = -1
					XHeartsteel.end_turn(lg)
					tot_hs += maxf(0.0, mira.hp - b_hs)
					# 4) 回合末：米拉不灭龙血
					var b_mira := mira.hp
					var ml := []
					XMira.turn_end(lg, mira, ml)
					tot_mira += maxf(0.0, mira.hp - b_mira)
					# 5) 回合末：月魄剑匣返还（全队合计）
					var b_yp := {}
					for m in [healer, mira, laer]:
						b_yp[m] = m.hp
					XYomiJingliu.tq_end_turn(lg)
					for m in [healer, mira, laer]:
						tot_yuepo += maxf(0.0, m.hp - float(b_yp[m]))
				res[tag] = {"rec": mira.rec, "mhp0": mhp_start, "mhp1": mira.mhp, "hs": tot_hs, "mira": tot_mira, "yuepo": tot_yuepo, "chunsheng": tot_chunsheng}
				lg.end_battle()
			var b: Dictionary = res["before"]
			var af: Dictionary = res["after"]
			print("BENCH|%s|seed=%d|mhp0=%d/%d|mhp_end=%d->%d|rec=%.2f|心之钢=%d->%d(x%.2f)|米拉=%d->%d(x%.2f)|月魄=%d->%d(x%.2f)|春生=%d->%d(x%.2f)" % [
				gname, seed_id, int(b.mhp0), int(af.mhp0), int(b.mhp1), int(af.mhp1), float(af.rec),
				int(b.hs), int(af.hs), float(af.hs) / maxf(1.0, float(b.hs)),
				int(b.mira), int(af.mira), float(af.mira) / maxf(1.0, float(b.mira)),
				int(b.yuepo), int(af.yuepo), float(af.yuepo) / maxf(1.0, float(b.yuepo)),
				int(b.chunsheng), int(af.chunsheng), float(af.chunsheng) / maxf(1.0, float(b.chunsheng)),
			])
	_check("bench_completed", true)
