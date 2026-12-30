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
	if "--bench-wound" in args:
		_bench_wound_15_troops()
	elif "--bench" in args:
		_bench()
	else:
		_test_helper_and_no_double()
		_test_wound53_deepen_and_abs_zero()
		_test_actor_mixed_regen()
		_test_plague_healing()
		_test_ally_heals()
		_test_regen_end_heals()
		_test_self_cast_heals()
		_test_non_rec_heals()
		_test_mid_action_and_orb_growth()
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
	XTianqiSkills.heal_cut_on_clear(b, 53)
	b.param_mark_dirty()


func _set_rec_boost(s: XState, a: XActor, on: bool) -> void:
	a.keep_unequippable = true
	if on:
		var inst := XGear.create("armor", ARMOR_REC_50, s)
		XTianqiAffixRoll.set_affixes(inst, [])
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


func _wound_on(b: XBattler, turn_num := 1) -> void:
	XTianqiSkills.heal_cut_on_clear(b, 53)
	b.remove_state(53)
	XStateEffects.battle_turn = turn_num
	b.add_state(53)
	b.param_mark_dirty()
	b.param_refresh()


func _wound_off(b: XBattler) -> void:
	b.remove_state(53)
	XTianqiSkills.heal_cut_on_clear(b, 53)
	b.param_mark_dirty()
	b.param_refresh()


func _abs_zero_on(b: XBattler, sid := 1385) -> void:
	b.add_state(sid)
	b.param_mark_dirty()
	b.param_refresh()


func _abs_zero_off(b: XBattler, sid := 1385) -> void:
	b.remove_state(sid)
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
	_check("helper_rec_15_wound40_is_09", absf(a.rec - 0.9) < 1e-6, a.rec)
	for k in ["ally_heal", "regen_end", "self_cast"]:
		_check("helper_eat_%s_wound" % k, is_equal_approx(XTianqiCombat.heal_amount(a, 1000.0, k, s), 900.0), XTianqiCombat.heal_amount(a, 1000.0, k, s))
	for k in ["drain", "kill", "lethal_save", "other"]:
		_check("helper_noeat_%s_wound" % k, is_equal_approx(XTianqiCombat.heal_amount(a, 1000.0, k, s), 1000.0))
	XTianqiCombat.HEAL_REC_UNIFY = false
	_check("helper_switch_off_rollback", is_equal_approx(XTianqiCombat.heal_amount(a, 1000.0, "ally_heal", s), 1000.0))
	XTianqiCombat.HEAL_REC_UNIFY = true
	_wound_off(a)

	# 已有通路（type 3、effect 11、原生 hrg）不乘两次，且重伤 −40% 按受疗 1.5×0.6=0.9 结算
	var lg := _logic(s)
	var u: XActor = lg.actors[0]
	_clear_states(u)
	_set_rec_boost(s, u, false)
	var sk3 := {"id": 990963, "name": "测治疗", "scope": 7, "hitType": 0, "damage": {"type": 3, "elementId": 0, "formula": "1000", "variance": 0, "critical": false}, "effects": []}
	var h1 := -float(XDamage.calculate(sk3, u, u, {"rawValue": -1000.0, "random": null, "variance": false}).value)
	_check("type3_nonzero_base", h1 == 1000.0, h1)
	_set_rec_boost(s, u, true)
	var h15 := -float(XDamage.calculate(sk3, u, u, {"rawValue": -1000.0, "random": null, "variance": false}).value)
	_check("no_double_type3_rec15", is_equal_approx(h15, floorf(h1 * 1.5)), [h1, h15])
	_wound_on(u)
	var h09 := -float(XDamage.calculate(sk3, u, u, {"rawValue": -1000.0, "random": null, "variance": false}).value)
	_check("type3_wound40", is_equal_approx(h09, floorf(h1 * 0.9)), [h1, h09])
	var tiny := -float(XDamage.calculate(sk3, u, u, {"rawValue": -0.5, "variance": false}).value)
	_check("type3_positive_rounds_to_one", tiny == 1.0, tiny)
	u.hp = floorf(u.mhp * 0.5)
	var before := u.hp
	var seq := XActionSequence.new()
	seq.logic = lg
	seq.user = u
	seq.skill = sk3
	seq._resources = lg._new_lifecycle_resources()
	seq._modify("HP", "HP +1", [u], "user")
	_check("seq_positive_rounds_to_one", u.hp - before == 1.0 and seq._gains.size() == 1, [u.hp - before, seq._gains])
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
	_check("eff11_wound40", is_equal_approx(u.hp - b11, floorf(u.mhp * 0.1 * 0.9)), [u.hp - b11, floorf(u.mhp * 0.1 * 0.9)])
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
	_check("hrg_wound40", is_equal_approx(u.hp - bhr, floorf(u.mhp * hrg * 0.9)), [u.hp - bhr, floorf(u.mhp * hrg * 0.9)])
	_abs_zero_on(u, 1723)
	u.hp = floorf(u.mhp * 0.2)
	bhr = u.hp
	rlogs.clear()
	lg._regenerate(u, rlogs)
	_check("hrg_abs1723_zero_no_log", is_equal_approx(u.hp - bhr, 0.0) and not _has_regen_for(rlogs, u), [u.hp - bhr, rlogs])
	_clear_states(u)
	_set_rec_boost(s, u, false)
	lg.end_battle()


# ---- 1B. 重伤 53 会加深的减疗 + 1385/1723/1729 仍为 0 + 持续扣血脱开受疗 + 存读档 ----

func _test_wound53_deepen_and_abs_zero() -> void:
	var kit := Kit.new("t963_wound53")
	var s := _new_tq(96353)
	var lg := _logic(s)
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	_clear_states(a)
	_clear_states(e)
	_set_rec_boost(s, a, true)  # rec = 1.5
	# 1. 不再中：40% → 30% → 掉（敌我一致；减疗乘在最后 1.5×0.6=0.9、1.5×0.7=1.05）
	for b in [a, e]:
		var tag := "foe" if b is XEnemy else "actor"
		var base_rec: float = b.rec
		XStateEffects.battle_turn = 1
		b.add_state(53)
		var c1 := XTianqiSkills.heal_cut_pct(b, 53)
		var r1: float = b.rec
		# 同回合再中多次只刷新不加重、不变轻
		b.add_state(53)
		b.add_state(53)
		var c1_same := XTianqiSkills.heal_cut_pct(b, 53)
		_check("w53_%s_same_turn_no_deepen" % tag, c1 == 40 and c1_same == 40 and absf(r1 - base_rec * 0.6) < 1e-5, [c1, c1_same, r1, base_rec])
		# 回合末减时间：40% → 30%
		lg._tick_states(b, 2)
		var c2 := XTianqiSkills.heal_cut_pct(b, 53)
		var r2: float = b.rec
		_check("w53_%s_decay_40_to_30" % tag, c2 == 30 and absf(r2 - base_rec * 0.7) < 1e-5 and int(b.state_turns.get(53, 0)) == 1, [c2, r2, b.state_turns.get(53)])
		# 再过一回合末：掉光清零
		lg._tick_states(b, 2)
		_check("w53_%s_expire_clear" % tag, not b.state_ids.has(53) and XTianqiSkills.heal_cut_pct(b, 53) == 0 and absf(b.rec - base_rec) < 1e-5 and not b.has_meta(XTianqiSkills.WOUND_STACK_META), [b.state_ids, b.rec])
		# 掉了之后重挂回到 40%
		XStateEffects.battle_turn = 3
		b.add_state(53)
		_check("w53_%s_reset_after_expire" % tag, XTianqiSkills.heal_cut_pct(b, 53) == 40, XTianqiSkills.heal_cut_pct(b, 53))
		# 隔到下一回合再中（40%→回合末30%→下回合再中→50%）；同回合再打还是 50%
		lg._tick_states(b, 2)
		XStateEffects.battle_turn = 4
		b.add_state(53)
		var c_50 := XTianqiSkills.heal_cut_pct(b, 53)
		b.add_state(53)
		var c_50_again := XTianqiSkills.heal_cut_pct(b, 53)
		_check("w53_%s_next_turn_deepen_50" % tag, c_50 == 50 and c_50_again == 50 and int(b.state_turns.get(53, 0)) == 2, [c_50, c_50_again, b.state_turns.get(53)])
		# 连着中：50% → 60% → 60% 封顶，下回合 50%
		XStateEffects.battle_turn = 5
		b.add_state(53)
		var c_60 := XTianqiSkills.heal_cut_pct(b, 53)
		XStateEffects.battle_turn = 6
		b.add_state(53)
		var c_60_cap := XTianqiSkills.heal_cut_pct(b, 53)
		lg._tick_states(b, 2)
		var c_60_next := XTianqiSkills.heal_cut_pct(b, 53)
		_check("w53_%s_cap_60_decay_50" % tag, c_60 == 60 and c_60_cap == 60 and c_60_next == 50, [c_60, c_60_cap, c_60_next])
		# 净化清零 → 重来 40%；倒下清零 → 重来 40%
		b.remove_state(53)
		_check("w53_%s_purify_clear_meta" % tag, not b.has_meta(XTianqiSkills.WOUND_STACK_META) and not b.has_meta(XTianqiSkills.WOUND_TURN_META))
		XStateEffects.battle_turn = 7
		b.add_state(53)
		var after_pur := XTianqiSkills.heal_cut_pct(b, 53)
		XStateEffects.battle_turn = 8
		b.add_state(53)  # 50%
		b.add_new_state(1)
		var meta_dead: bool = b.has_meta(XTianqiSkills.WOUND_STACK_META) or b.has_meta(XTianqiSkills.WOUND_TURN_META)
		b.remove_state(1)
		b.hp = b.mhp
		XStateEffects.battle_turn = 9
		b.add_state(53)
		var after_dead := XTianqiSkills.heal_cut_pct(b, 53)
		_check("w53_%s_purify_and_death_reset" % tag, after_pur == 40 and not meta_dead and after_dead == 40, [after_pur, meta_dead, after_dead])
		_clear_states(b)

	# 2. 1385 绝对死亡、1723、1729 照旧是 0、不冒 +0
	for abs_id in [1385, 1723, 1729]:
		_clear_states(a)
		_abs_zero_on(a, abs_id)
		_check("abs_zero_%d_rec0" % abs_id, is_zero_approx(a.rec) and is_zero_approx(XTianqiCombat.heal_amount(a, 1000.0, "ally_heal", s)), [abs_id, a.rec])
		var seq_z := XActionSequence.new()
		seq_z.logic = lg
		seq_z.user = a
		seq_z.skill = XDB.rec("Skills", 2358)
		seq_z.targets = [e]
		seq_z._resources = lg._new_lifecycle_resources()
		seq_z._gains = []
		seq_z._modify("HP", "HP +30%", [a], "user")
		_check("abs_zero_%d_no_plus0" % abs_id, seq_z._gains.is_empty(), seq_z._gains)
		_abs_zero_off(a, abs_id)

	# 3. 持续扣血与受疗脱开：我方穿 +50% 受疗装／带重伤 53／带邪毒 54（×0.8），负再生都按 1 倍扣
	for mode in ["boost15", "wound53", "xiedu54"]:
		_clear_states(a)
		if mode == "wound53":
			_wound_on(a)
		elif mode == "xiedu54":
			a.add_state(54)
		a.add_state(1011)  # -5% hrg
		a.param_mark_dirty()
		a.param_refresh()
		a.hp = a.mhp
		var dlogs := []
		lg._regenerate(a, dlogs)
		var want_loss := -floorf(a.mhp * a.hrg)
		_check("dot_loss_rec1_%s" % mode, a.hrg < 0.0 and is_equal_approx(a.mhp - a.hp, want_loss), [mode, a.mhp - a.hp, want_loss, a.rec])
	_clear_states(a)

	# 4. 敌人正负再生并存（enemy.gd:403 regen_rates）：首领负再生仍按 1 倍夹 5%，正再生受重伤 −40%
	var s_boss := _new_tq(96354)
	var lg_b := _logic(s_boss, int(XGuardianRework.TROOPS[17]))
	var boss: XEnemy = lg_b.enemies[0]
	boss.add_param(0, 9999999.0)
	boss.param_refresh()
	_clear_states(boss)
	boss.shield = 0.0
	boss.add_new_state(1011)  # 破阵——附骨之疽*极恶：-8% hrg 且 rec ×0.8，首领负再生仍按 1 倍夹 5%
	boss.param_mark_dirty()
	boss.param_refresh()
	boss.hp = boss.mhp
	var blogs := []
	lg_b._regenerate(boss, blogs)
	_check("boss_neg_hrg_cap5_with_rec08", is_equal_approx(boss.mhp - boss.hp, floorf(boss.mhp * 0.05)), [boss.mhp - boss.hp, floorf(boss.mhp * 0.05), boss.hrg, boss.state_ids])
	# 正负并存（283 正再生 + 1011 负再生）：挂重伤 53 只削正再生 40%，不削负再生
	_clear_states(boss)
	boss.add_state(283)
	boss.add_state(1011)
	boss.param_mark_dirty()
	boss.param_refresh()
	var rr_clean: Array = boss.regen_rates()
	_wound_on(boss)
	var rr_w: Array = boss.regen_rates()
	_check("enemy_pos_neg_regen_wound53", float(rr_w[0]) < float(rr_clean[0]) and is_equal_approx(float(rr_w[1]), 1.0), [rr_clean, rr_w])
	_clear_states(boss)
	lg_b.end_battle()

	# 5. 正常存读档不丢不多
	XState.current = s
	_clear_states(a)
	lg.start_turn()
	a.add_state(53)
	lg._tick_states(a, 2)
	lg.start_turn()
	a.add_state(53)  # 50%
	var back_mid := kit.roundtrip()
	var a_mid: XActor = back_mid.actor(a.actor_id)
	_check("save_roundtrip_keeps_wound50", a_mid.state_ids.has(53) and XTianqiSkills.heal_cut_pct(a_mid, 53) == 50 and absf(a_mid.rec - 0.75) < 1e-5, [a_mid.state_ids, XTianqiSkills.heal_cut_pct(a_mid, 53), a_mid.rec])
	var loaded_turn := XStateEffects.battle_turn
	a_mid.add_state(53)
	_check("save_roundtrip_same_turn_stays50", XTianqiSkills.heal_cut_pct(a_mid, 53) == 50 and is_equal_approx(a_mid.rec, 0.75), [loaded_turn, a_mid.rec])
	# 接着推进同一场的回合。setup 会开新战并清除战内标记。
	lg.state = back_mid
	lg.actors = back_mid.battle_members()
	lg.start_turn()
	a_mid.add_state(53)
	_check("save_roundtrip_next_turn_reaches60", XStateEffects.battle_turn > loaded_turn and XTianqiSkills.heal_cut_pct(a_mid, 53) == 60 and is_equal_approx(a_mid.rec, 0.6), [XStateEffects.battle_turn, a_mid.rec])
	# 战后清空再存读档：存档无 _xtqWound 残留
	lg.end_battle()
	var back_clean := kit.roundtrip()
	var raw_actor: Dictionary = kit.raw().get("actors", {}).get(str(a.actor_id), {})
	var sd_raw = raw_actor.get("stateData", {})
	_check("save_roundtrip_clean_no_extra", not back_clean.actor(a.actor_id).state_ids.has(53) and not (sd_raw is Dictionary and sd_raw.has("_xtqWound")), sd_raw)
	XState.current = s
	kit.teardown()
	_set_rec_boost(s, a, false)
	lg.end_battle()


func _test_actor_mixed_regen() -> void:
	var s := _new_tq(987)
	var a: XActor = s.actor(int(s.party[0]))
	a.equips[1] = _make_orb_gear(s, "armor", 1, "mixed_regen", [3006])
	var lg := _logic(s)
	_clear_states(a)
	_set_rec_boost(s, a, true)
	a.add_param(0, 61077.0 - a.mhp)
	a.param_refresh()
	_check("actor_regen_report_fixture", a.mhp == 61077.0 and is_equal_approx(a.hrg, 0.15) and is_equal_approx(a.rec, 1.5), [a.mhp, a.hrg, a.rec])
	for row in [
		["orb", [], 13742.0],
		["orb_poison", [4], 7634.0],
		["orb_burn", [18], 12520.0],
		["orb_wound", [53], 8245.0],
		["orb_wound_poison", [53, 4], 2137.0],
		["orb_wound_burn", [53, 18], 7023.0],
		["orb_blocked_poison", [1723, 4], -6108.0],
	]:
		_clear_states(a)
		for id in row[1]:
			a.add_state(id)
		a.hp = floorf(a.mhp * 0.5)
		var hp0 := a.hp
		lg._regenerate(a, [])
		_check("mixed_actor_" + str(row[0]), a.hp - hp0 == float(row[2]), [a.hp - hp0, row[2], a.hrg, a.rec])

	a.equips[1] = null
	_set_rec_boost(s, a, false)
	_clear_states(a)
	a.add_param(0, 43956.0 - a.mhp)
	a.add_state(283)  # 佛陀真身 +10%
	a.add_state(4)  # 中毒 −10%
	a.param_refresh()
	a.hp = floorf(a.mhp * 0.5)
	var before := a.hp
	var logs := []
	lg._regenerate(a, logs)
	_check("mixed_actor_exact_zero", a.hp == before and not _has_regen_for(logs, a), [a.hp - before, logs.size()])
	_wound_on(a)
	lg._regenerate(a, [])
	_check("mixed_actor_wound_net_negative", a.hp - before == -1759.0, a.hp - before)

	var rr := [a.hrg, a.rec, false]
	var parts := lg._actor_regen_parts(a, 0.0, 1.0)
	var imported := XBattleLogic._apply_imported_regen(a, rr, 0.0, [4], -1759.0, parts)
	_check("mixed_actor_imported_recompute", imported == 2594.0, imported)
	XTianqiSkillPeak.put_state(lg, a, 283, [3, XTianqiSkillPeak.HEAL])
	var peak := XTianqiSkillPeak.regen_add(lg, a)
	a.hp = before
	lg._regenerate(a, [])
	_check("mixed_actor_peak_is_positive_regen", peak > 0.0 and a.hp - before == floorf(a.mhp * ((0.1 + peak) * 0.6 - 0.1)), [peak, a.hp - before])
	lg.end_battle()


func _test_plague_healing() -> void:
	var s := Kit.new_game("zhengdao", "plague", 888)
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	a.change_level(81)
	a.equips[1] = _make_orb_gear(s, "armor", 1, "plague_regen", [3006])
	_put_breaker_weapon(s, a, "chuanyunnu")
	_set_rec_boost(s, a, true)
	XTianqiHorsemen.prepare("plague", s, "body")
	var lg := _logic(s, 0, "0000000000000888")
	lg.start_turn()
	_clear_states(a)
	_wound_on(a)
	a.param_refresh()
	var hp0 := floorf(a.mhp * 0.5)
	_check("plague_fixture", is_equal_approx(a.rec, 0.99) and is_equal_approx(a.hrg, 0.15) and is_equal_approx(XTianqiHorsemen.heal_mult(lg, a), 0.5), [a.mhp, a.rec, a.hrg, XTianqiHorsemen.heal_mult(lg, a)])
	var heal_skill := {"id": 990963, "name": "测治疗", "scope": 7, "hitType": 0, "damage": {"type": 3, "elementId": 0, "formula": "10000", "variance": 0, "critical": false}, "effects": []}
	a.hp = hp0
	var v := float(XDamage.calculate(heal_skill, a, a, {"rawValue": -10000.0, "variance": false}).value)
	lg._action_resources = lg._new_lifecycle_resources()
	lg.execute_hp_damage(a, a, v, false, heal_skill)
	lg._action_resources = null
	_check("plague_type3_once", v == -9900.0 and a.hp - hp0 == 4950.0, [v, a.hp - hp0])
	a.hp = hp0
	lg._effect(a, a, {"code": 11, "dataId": 0, "value1": 0.0, "value2": 10000.0}, {"skill": heal_skill})
	_check("plague_effect11_once", a.hp - hp0 == 4950.0, a.hp - hp0)
	a.hp = hp0
	var seq := XActionSequence.new()
	seq.logic = lg
	seq.user = a
	seq.skill = heal_skill
	seq._resources = lg._new_lifecycle_resources()
	seq._modify("HP", "HP +10000", [a], "user")
	_check("plague_sequence_once", a.hp - hp0 == 4950.0 and seq._gains.size() == 1, [a.hp - hp0, seq._gains])
	a.hp = hp0
	var module_heal := XTianqiCombat.heal_amount(a, 10000.0, "regen_end", s)
	_check("plague_module_once", module_heal == 4950.0, module_heal)
	var settled := XTianqiWeakB2.heal_once(lg, a, a, 9900.0)
	_check("plague_settlement_once", settled == 4950 and a.hp - hp0 == 4950.0, [settled, a.hp - hp0])
	a.hp = hp0
	lg._regenerate(a, [])
	var regen := floorf(a.mhp * 0.15 * 0.99 * 0.5)
	_check("plague_orb_once", a.hp - hp0 == regen and regen == 4594.0, [a.hp - hp0, regen, a.mhp])
	a.hp = hp0
	a.add_state(4)
	lg._regenerate(a, [])
	var mixed := floorf(a.mhp * (0.15 * 0.99 * 0.5 - 0.1))
	_check("plague_orb_does_not_reduce_dot", a.hp - hp0 == mixed and mixed == -1594.0, [a.hp - hp0, mixed])
	_check("plague_drain_and_lethal_save_exempt", XTianqiCombat.heal_amount(a, 10000.0, "drain", s) == 10000.0 and XTianqiCombat.heal_amount(a, 10000.0, "lethal_save", s) == 10000.0)

	# 骑士战实出手：回魂秘药与复苏之歌均先移除阵亡，再以效果 11 回血。
	var caster: XActor = lg.actors[1]
	caster.recover_all()
	_clear_states(a)
	var medicine := XDB.rec("Items", 137)
	var song := XDB.rec("Skills", 622)
	s.gain_item(137, 1)
	var want_medicine := 1.0 + floorf(a.mhp * 0.2 * a.rec * caster.pha)
	var want_song := 1.0 + floorf(a.mhp * 0.3 * a.rec)
	a.hp = 0.0
	a.add_new_state(XBattleLogic.DEATH_STATE)
	lg.act(caster, medicine, a)
	_check("plague_revive_medicine_full", a.is_alive() and a.hp == want_medicine, [a.hp, want_medicine])
	a.hp = 0.0
	a.add_new_state(XBattleLogic.DEATH_STATE)
	lg.act(caster, song, a)
	_check("plague_revive_song_full", a.is_alive() and a.hp == want_song, [a.hp, want_song])

	# 用莲花招的全员目标，换入复苏之歌的先复活后回血顺序，单次出手同时覆盖两种目标。
	var mixed_song := XDB.rec("Skills", 7303).duplicate()
	mixed_song.effects = song.effects
	caster.recover_all()
	caster.hp = 1.0
	var want_living := 1.0 + floorf(caster.mhp * 0.3 * caster.rec * 0.5)
	a.hp = 0.0
	a.add_new_state(XBattleLogic.DEATH_STATE)
	lg.act(caster, mixed_song, null)
	_check("plague_mixed_revive_and_living_target", a.is_alive() and a.hp == want_song and caster.hp == want_living,
		[a.hp, want_song, caster.hp, want_living])

	XTianqiCombat.HEAL_REC_UNIFY = false
	var off_amount := XTianqiCombat.heal_amount(a, 101.0, "ally_heal", s)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_check("plague_switch_off_rounds_down", off_amount == 50.0, off_amount)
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
	lost0 = ally.mhp - ally.hp
	pre = ally.hp
	logs = XTianqiOrbSets.end_action(lg, u, nat_sk, true, false)
	_check("chunsheng_wound40", is_equal_approx(ally.hp - pre, floorf(floorf(lost0 * 0.10) * 0.9)), [ally.hp - pre, floorf(floorf(lost0 * 0.10) * 0.9)])
	lg.turn += 1
	_abs_zero_on(ally, 1723)
	ally.hp = floorf(ally.mhp * 0.4)
	pre = ally.hp
	logs = XTianqiOrbSets.end_action(lg, u, nat_sk, true, false)
	_check("chunsheng_abs1723_zero_no_log", is_equal_approx(ally.hp - pre, 0.0) and not _has_regen_for(logs, ally), [ally.hp - pre, logs])
	_abs_zero_off(ally, 1723)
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
	var want2 := floorf(floorf(10000.0 * XTianqiNoX6.steal_mult(u2, foe2) * 10.0 / 100.0 * XTianqiQiyinEffects.heal_mult(lg2, u2, low2)) * 1.5)
	_check("wuzi_rec15", is_equal_approx(h_boost, want2), [h_boost, want2])
	_wound_on(low2)
	low2.hp = floorf(low2.mhp * 0.3)
	p2 = low2.hp
	XTianqiQiyinEffects.begin_action(lg2, u2, u2.attack_skill())
	XTianqiQiyinEffects.after_apply(lg2, u2, u2.attack_skill(), foe2, {"hp": 10000.0, "missed": false, "evaded": false})
	var want2_w := floorf(floorf(10000.0 * XTianqiNoX6.steal_mult(u2, foe2) * 10.0 / 100.0 * XTianqiQiyinEffects.heal_mult(lg2, u2, low2)) * 0.9)
	_check("wuzi_wound40", is_equal_approx(low2.hp - p2, want2_w), [low2.hp - p2, want2_w])
	XTianqiCombat.HEAL_REC_UNIFY = false
	low2.hp = floorf(low2.mhp * 0.3)
	p2 = low2.hp
	XTianqiQiyinEffects.begin_action(lg2, u2, u2.attack_skill())
	XTianqiQiyinEffects.after_apply(lg2, u2, u2.attack_skill(), foe2, {"hp": 10000.0, "missed": false, "evaded": false})
	_check("wuzi_rollback", is_equal_approx(low2.hp - p2, floorf(10000.0 * XTianqiNoX6.steal_mult(u2, foe2) * 10.0 / 100.0 * XTianqiQiyinEffects.heal_mult(lg2, u2, low2))), low2.hp - p2)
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
	_wound_on(c3)                  # rec = 0.6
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
		and is_equal_approx(c3.hp - pc3, floorf(600.0 * 0.6)),
		[u3.hp - pu3, b3.hp - pb3, c3.hp - pc3])
	_abs_zero_on(c3, 1723)
	c3.hp = floorf(c3.mhp * 0.3)
	pc3 = c3.hp
	un3.heals = 2
	logs3 = XTianqiAbyssWeapons._prayer(lg3, un3, f3)
	_check("prayer_abs1723_no_zero_log", is_equal_approx(c3.hp - pc3, 0.0) and not _has_regen_for(logs3, c3) and not _has_zero_regen(logs3), [c3.hp - pc3, logs3])
	_abs_zero_off(c3, 1723)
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
	_check("wushenglu_wound40_tp_ok", is_equal_approx(ally4.hp - p4, floorf(floorf(ally4.mhp * 0.06) * 0.9)) and ally4.tp >= 8.0, [ally4.hp - p4, ally4.tp])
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
	_check("reid_heaven_wound40", is_equal_approx(m5.hp - p5, floorf(floorf(m5.mhp * 0.15) * 0.9)), [m5.hp - p5, floorf(floorf(m5.mhp * 0.15) * 0.9)])
	_abs_zero_on(m5, 1723)
	m5.hp = floorf(m5.mhp * 0.3)
	p5 = m5.hp
	rlogs5.clear()
	XTianqiReid._heal(lg5, m5, floorf(m5.mhp * 0.15), rlogs5, "ally_heal")
	_check("reid_heaven_abs1723_zero_no_log", is_equal_approx(m5.hp - p5, 0.0) and rlogs5.is_empty(), [m5.hp - p5, rlogs5])
	_abs_zero_off(m5, 1723)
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
	_check("heartsteel_wound40", is_equal_approx(a1.hp - p1, floorf(floorf(a1.mhp * 0.03) * 0.9)), [a1.hp - p1, floorf(floorf(a1.mhp * 0.03) * 0.9)])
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
	_check("mira_wound40", is_equal_approx(mira.hp - p2, floorf(floorf(mira.mhp * 0.05) * 0.9)), [mira.hp - p2, floorf(floorf(mira.mhp * 0.05) * 0.9)])
	_abs_zero_on(mira, 1723)
	mira.hp = floorf(mira.mhp * 0.3)
	p2 = mira.hp
	mlogs.clear()
	XMira.turn_end(lg2, mira, mlogs)
	_check("mira_abs1723_zero_no_log", is_equal_approx(mira.hp - p2, 0.0) and mlogs.is_empty(), [mira.hp - p2, mlogs])
	_abs_zero_off(mira, 1723)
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
	_check("yuepo_wound40", is_equal_approx(ally3.hp - p3, floorf(1000.0 * 0.9)), [ally3.hp - p3, 900.0])
	_abs_zero_on(ally3, 1723)
	ally3.hp = floorf(ally3.mhp * 0.3)
	p3 = ally3.hp
	XYomiJingliu._refund = {ally3: 2000.0}
	ylogs = XYomiJingliu.tq_end_turn(lg3)
	_check("yuepo_abs1723_zero_no_log", is_equal_approx(ally3.hp - p3, 0.0) and ylogs.is_empty(), [ally3.hp - p3, ylogs])
	_abs_zero_off(ally3, 1723)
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
	_check("jienuo_wound40", is_equal_approx(jn.hp - p4, floorf(floorf(jn.mhp * XTianqiWeakB3A._n("w64", "heal") / 100.0) * 0.9)), [jn.hp - p4, jlogs])
	_abs_zero_on(jn, 1723)
	jn.hp = floorf(jn.mhp * 0.2)
	p4 = jn.hp
	XTianqiWeakB3A._stock(lg4, jn, "w64").wait = true
	jlogs = XTianqiWeakB3A.rise(lg4)
	_check("jienuo_abs1723_zero_no_log", is_equal_approx(jn.hp - p4, 0.0) and jlogs.is_empty(), [jn.hp - p4, jlogs])
	_abs_zero_off(jn, 1723)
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

	# 3.5 2a: XExtDot 持续回复（state 619 桃木宝杖 a.mat*6，另找队友当施加者固定 a.mat，拉高上限防溢出）
	var s5 := _new_tq(96311, [168])
	var a5: XActor = s5.actor(int(s5.party[0]))
	var caster5: XActor = s5.actor(168)
	a5.add_param(0, 500000.0)
	a5.param_refresh()
	var lg5 := _logic(s5)
	_clear_states(a5)
	_set_rec_boost(s5, a5, false)
	a5.add_state(619)
	a5.state_origins[619] = weakref(caster5)
	var dot_logs := []
	a5.hp = floorf(a5.mhp * 0.2)
	var p5 := a5.hp
	lg5.random = XBattleRandom.create("0000000000000963")
	XExtDot.tick(lg5, a5, dot_logs)
	var base_dot := a5.hp - p5
	_set_rec_boost(s5, a5, true)
	a5.hp = floorf(a5.mhp * 0.2)
	p5 = a5.hp
	dot_logs.clear()
	lg5.random = XBattleRandom.create("0000000000000963")
	XExtDot.tick(lg5, a5, dot_logs)
	var boost_dot := a5.hp - p5
	_check("extdot_heal_rec15", base_dot > 0.0 and absf(boost_dot / maxf(1.0, base_dot) - 1.5) < 0.02, [base_dot, boost_dot])
	_wound_on(a5)
	a5.hp = floorf(a5.mhp * 0.2)
	p5 = a5.hp
	dot_logs.clear()
	lg5.random = XBattleRandom.create("0000000000000963")
	XExtDot.tick(lg5, a5, dot_logs)
	var wound_dot := a5.hp - p5
	_check("extdot_heal_wound40", wound_dot > 0.0 and wound_dot < boost_dot and absf(wound_dot / maxf(1.0, boost_dot) - 0.6) < 0.02, [base_dot, boost_dot, wound_dot])
	_abs_zero_on(a5, 1723)
	a5.hp = floorf(a5.mhp * 0.2)
	p5 = a5.hp
	dot_logs.clear()
	XExtDot.tick(lg5, a5, dot_logs)
	_check("extdot_heal_abs1723_zero_no_log", is_equal_approx(a5.hp - p5, 0.0) and dot_logs.is_empty(), [a5.hp - p5, dot_logs])
	_abs_zero_off(a5, 1723)
	XTianqiCombat.HEAL_REC_UNIFY = false
	a5.hp = floorf(a5.mhp * 0.2)
	p5 = a5.hp
	XExtDot.tick(lg5, a5, dot_logs)
	_check("extdot_heal_rollback", a5.hp - p5 > 0.0, a5.hp - p5)
	XTianqiCombat.HEAL_REC_UNIFY = true
	_clear_states(a5)
	_set_rec_boost(s5, a5, false)
	lg5.end_battle()

	# 3.6 2d＋P1-1: 四骑士证道敌方回合末持续回复（_zd_regen），明确开着 DCultyL3（warehouse_rate=2.0）验证不翻倍，战争 1.5%／死亡 2%
	var s6 := Kit.new_game("zhengdao", "war", 96312)
	s6.flags["DCultyL3"] = true
	var lg6 := _logic(s6)
	var kn: XEnemy = lg6.enemies[0]
	_check("zd_dcultyl3_warehouse_1", is_equal_approx(kn.warehouse_rate(), 1.0) and is_equal_approx(kn.rec, 1.0), [kn.warehouse_rate(), kn.rec])
	for pair_k in [["war", 0.015], ["death", 0.02]]:
		var kline: String = str(pair_k[0])
		var want_r: float = float(pair_k[1])
		var f6 := {"knight": kn, "mode": "body", "key": "zhengdao", "line": kline, "tier": 4, "layer": 6}
		var rate6 := XTianqiHorsemen.zd_regen_rate(f6)
		_check("zd_regen_%s_rate" % kline, absf(rate6 - want_r) < 1e-6, [kline, rate6])
		_clear_states(kn)
		kn.hp = floorf(kn.mhp * 0.5)
		var pk := kn.hp
		var klogs := []
		XTianqiHorsemen._zd_regen(lg6, f6, klogs)
		_check("zd_regen_%s_dcultyl3_exact" % kline, is_equal_approx(kn.hp - pk, floorf(kn.mhp * rate6)), [kline, kn.hp - pk, floorf(kn.mhp * rate6)])
		_wound_on(kn)
		kn.hp = floorf(kn.mhp * 0.5)
		pk = kn.hp
		klogs.clear()
		XTianqiHorsemen._zd_regen(lg6, f6, klogs)
		_check("zd_regen_%s_wound40" % kline, is_equal_approx(kn.hp - pk, floorf(floorf(kn.mhp * rate6) * 0.6)), [kline, kn.hp - pk, floorf(floorf(kn.mhp * rate6) * 0.6)])
		XTianqiCombat.HEAL_REC_UNIFY = false
		kn.hp = floorf(kn.mhp * 0.5)
		pk = kn.hp
		XTianqiHorsemen._zd_regen(lg6, f6, klogs)
		_check("zd_regen_%s_rollback" % kline, is_equal_approx(kn.hp - pk, floorf(kn.mhp * rate6)), kn.hp - pk)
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
		_check("self_heal_%d_wound40" % sid, is_equal_approx(a1.hp - p, floorf(floorf(a1.mhp * pct) * 0.9)), [a1.hp - p, floorf(floorf(a1.mhp * pct) * 0.9)])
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
	var want_mm_w := floorf(floorf(mm.mhp * minf(XTianqiMiemiezi.DIVE_HEAL_CAP, XTianqiMiemiezi.DIVE_HEAL_PER * 3.0)) * 0.9)
	_check("miemiezi_dive_wound40", absf((mm.hp - p2) - want_mm_w) <= 2.0, [mm.hp - p2, want_mm_w])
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
	# 重伤 −40% 时（rec=1.5×0.6=0.9）按 900 回；1723 归零时不塞 [t, "HP", 0.0] 进 _gains；敌方 DCultyL3 动作脚本 HP +100000 不翻倍
	_wound_on(a3)
	a3.hp = floorf(a3.mhp * 0.3)
	p3 = a3.hp
	var got_w := lg3.sequence_gain(a3, "HP", 1000.0, a3)
	_check("seq_hp_plus_wound40", is_equal_approx(a3.hp - p3, 900.0) and is_equal_approx(got_w, 900.0), [a3.hp - p3, got_w])
	var foe3: XEnemy = lg3.enemies[0]
	foe3.hp = floorf(foe3.mhp * 0.3)
	var pf3 := foe3.hp
	lg3.sequence_gain(foe3, "HP", 100000.0, foe3)
	_check("seq_enemy_dcultyl3_no_double", is_equal_approx(foe3.hp - pf3, 100000.0), foe3.hp - pf3)
	_abs_zero_on(a3, 1723)
	# 验证 ActionSequence._resource_change 对受疗为 0 不写入 _gains（避免 sequence_player 弹 +0）
	var seq := XActionSequence.new()
	seq.logic = lg3
	seq.user = a3
	seq.skill = XDB.rec("Skills", 2358)
	seq.targets = [foe3]
	seq._resources = lg3._new_lifecycle_resources()
	seq._gains = []
	seq._modify("HP", "HP +30%", [a3], "user")
	_check("seq_abs1723_no_zero_popup_gain", seq._gains.is_empty(), seq._gains)
	_abs_zero_off(a3, 1723)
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
	var want_tb_w := floorf(floorf(a4.mhp * 0.05) * 0.9)
	_check("tiebi_wound40", absf((a4.hp - (p4 - dealt4)) - want_tb_w) <= 2.0, [a4.hp - (p4 - dealt4), want_tb_w])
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
	# 重伤 53（−40%）：按差值 ×0.6 回血
	_clear_states(ly)
	_wound_on(ly)
	ly.state_data["_codexLbRsReady"] = 0
	ly.hp = floorf(ly.mhp * 0.4)
	miss5 = ly.mhp - ly.hp
	p5 = ly.hp
	XLiuying._frame = {}
	XLiuying.apply(lg5, ly, rs_sk, foe5)
	_check("liuying_ranshao_wound40", absf((ly.hp - p5) - floorf(miss5 * 0.6)) <= 2.0, [ly.hp - p5, floorf(miss5 * 0.6)])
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
	# 5.14 P2-1：赤狐（97）「赤狐真体」吸取不吃受疗；同文件嫦娥（156）「月华」仍吃受疗
	var s_fox := _new_tq(96323, [97, 156])
	var fox: XActor = s_fox.actor(97)
	var ce: XActor = s_fox.actor(156)
	var w97_eq := XGear.create("armor", 1, s_fox)
	w97_eq[XTianqiWeakAffix.ITEM_KEY] = {"key": "w97"}
	fox.equips[1] = w97_eq
	fox.learn_skill(7061)
	fox.learn_skill(7059)
	fox.learn_skill(7057)
	var w156_eq := XGear.create("armor", 1, s_fox)
	w156_eq[XTianqiWeakAffix.ITEM_KEY] = {"key": "w156"}
	ce.equips[1] = w156_eq
	ce.learn_skill(10558)
	var lg_fox := _logic(s_fox)
	var foe_fox: XEnemy = lg_fox.enemies[0]
	var sid97 := int(XTianqiWeakAffix.entry("w97").c2b.state)
	_set_rec_boost(s_fox, fox, true)  # 同一件 A841 固定 mhp，三态只变受疗（1.5 / 0.9 / 0.0）
	var fox_vals := []
	for mode in ["boost", "wound", "abs1385"]:
		_clear_states(fox)
		if mode == "wound":
			_wound_on(fox)
		elif mode == "abs1385":
			_abs_zero_on(fox, 1385)
		fox.add_state(sid97)
		fox.hp = 1.0
		XTianqiWeakAffix.root_begin(lg_fox, fox, XDB.rec("Skills", 7057))
		XTianqiWeakAffix.root_skill(lg_fox, XDB.rec("Skills", 7057))
		XTianqiWeakAffix.note_hit(lg_fox, fox, XDB.rec("Skills", 7057), foe_fox, {"type": "hit", "hp": 1e13})
		XTianqiWeakAffix.root_end(lg_fox)
		fox_vals.append(fox.hp - 1.0)
	_check("p2_1_chihu_drain_no_rec", is_equal_approx(fox_vals[0], floorf(fox.mhp * 0.2)) and is_equal_approx(fox_vals[0], fox_vals[1]) and is_equal_approx(fox_vals[0], fox_vals[2]), [fox_vals, floorf(fox.mhp * 0.2)])
	# 嫦娥「月华」吃受疗（月缺＝双数回合）
	lg_fox.turn = 2
	_clear_states(ce)
	_clear_states(fox)
	_set_rec_boost(s_fox, ce, true)
	_set_rec_boost(s_fox, fox, false)
	_wound_on(fox)
	for m in lg_fox.actors:
		m.hp = 1.0
	var n_team := lg_fox.actors.filter(func(x): return XTianqiWeakAffix.legal(lg_fox, x)).size()
	var per_ce := floorf(ce.mhp * 0.2) / float(n_team)
	var sk156 := XDB.rec("Skills", 10558)
	XTianqiWeakAffix.root_begin(lg_fox, ce, sk156)
	XTianqiWeakAffix.reshape(lg_fox, ce, sk156, [foe_fox])
	XTianqiWeakAffix.note_hit(lg_fox, ce, sk156, foe_fox, {"type": "hit", "hp": 1e13})
	XTianqiWeakAffix.root_end(lg_fox)
	_check("p2_1_change_yuehua_eats_rec", absf((ce.hp - 1.0) - floorf(per_ce * 1.5)) <= 2.0 and absf((fox.hp - 1.0) - floorf(per_ce * 0.6)) <= 2.0, [ce.hp - 1.0, fox.hp - 1.0, per_ce])
	lg_fox.end_battle()
	lg_da.end_battle()
	lg.end_battle()


# ---- 5B. 补测复核未测项：动作中途换人与复活、宝珠生命回复与养成回血 ----

func _test_mid_action_and_orb_growth() -> void:
	# 1) 换人：带着 50% 重伤换下后保留层数，换上来的助力位受疗正常
	var s := _new_tq(96324, [168, 170, 63, 40])
	var lg := _logic(s)
	var out_a: XActor = lg.actors[0]
	var in_h: XActor = s.actor(int(s.battle_slots[XTianqi.HELPER_SLOT]))
	_clear_states(out_a)
	_clear_states(in_h)
	XStateEffects.battle_turn = 1
	out_a.add_state(53)
	XStateEffects.battle_turn = 2
	out_a.add_state(53)  # 50%
	var swapped := lg.tianqi_swap(out_a)
	_check("mid_swap_wound_kept_on_out_clean_on_in", swapped == in_h and out_a.state_ids.has(53) and XTianqiSkills.heal_cut_pct(out_a, 53) == 50 and XTianqiSkills.heal_cut_pct(in_h, 53) == 0 and is_equal_approx(in_h.rec, 1.0), [swapped == in_h, XTianqiSkills.heal_cut_pct(out_a, 53), in_h.rec])
	# 2) 复活：带着 50% 重伤倒下并中途复活后，重伤层数清零，治疗正常且再中重伤从 40% 起
	var a2: XActor = lg.actors[1]
	_clear_states(a2)
	XStateEffects.battle_turn = 2
	a2.add_state(53)
	XStateEffects.battle_turn = 3
	a2.add_state(53)  # 50%
	a2.hp = 0.0
	a2.add_new_state(1)
	var rev_sk := XDB.rec("Skills", 622)  # 复苏之歌（复活＋effect 11 回 30% 生命）
	lg.act(in_h, rev_sk, a2)
	var alive_ok := a2.is_alive() and a2.hp > 0.0 and not a2.state_ids.has(53) and not a2.has_meta(XTianqiSkills.WOUND_STACK_META)
	XStateEffects.battle_turn = 4
	a2.add_state(53)
	_check("mid_revive_clears_wound_and_restarts_40", alive_ok and XTianqiSkills.heal_cut_pct(a2, 53) == 40, [alive_ok, XTianqiSkills.heal_cut_pct(a2, 53)])
	lg.end_battle()

	# 3) 宝珠回血（长生五阶 3006 每回合生命回复实读 +15%，经 _regenerate 吃受疗与重伤）
	var s_orb := _new_tq(96325)
	var ao: XActor = s_orb.actor(int(s_orb.party[0]))
	ao.equips[1] = _make_orb_gear(s_orb, "armor", 1, "regen_orb", [3006])
	ao.param_mark_dirty()
	ao.param_refresh()
	var lg_orb := _logic(s_orb)
	_clear_states(ao)
	_set_rec_boost(s_orb, ao, true)  # rec=1.5
	var orb_hrg := float(ao.hrg)
	ao.hp = floorf(ao.mhp * 0.2)
	var bo := ao.hp
	var ologs := []
	lg_orb._regenerate(ao, ologs)
	var got_orb_boost := ao.hp - bo
	_wound_on(ao)  # rec=0.9
	ao.hp = floorf(ao.mhp * 0.2)
	bo = ao.hp
	ologs.clear()
	lg_orb._regenerate(ao, ologs)
	var got_orb_w := ao.hp - bo
	_check("orb_regen_3006_rec15_and_wound40",
		is_equal_approx(orb_hrg, 0.15)
		and is_equal_approx(got_orb_boost, floorf(ao.mhp * orb_hrg * 1.5))
		and is_equal_approx(got_orb_w, floorf(ao.mhp * orb_hrg * 0.9)),
		[orb_hrg, got_orb_boost, got_orb_w])
	lg_orb.end_battle()

	# 4) 养成回血（烙印境底砥柱低血回血 +15% ＋ 装备词条 hrg 回合末回复，吃受疗与重伤不重复乘）
	var s_gr := _new_tq(96326)
	var ag: XActor = s_gr.actor(int(s_gr.party[0]))
	XZhenqi.data(ag)["brand_realm"] = 3  # 砥柱（低血受到的回复 +15%）
	var hrg_gear := {"kind": "armor", "name": "测养成回血", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3,
		"tianqi_affixes": [{"key": "hrg", "tier": 4, "grade": "perfect", "extra": {}}]}
	ag.equips[1] = hrg_gear
	ag.param_mark_dirty()
	ag.param_refresh()
	var lg_gr := _logic(s_gr)
	_clear_states(ag)
	_set_rec_boost(s_gr, ag, true)  # rec=1.5
	var gr_hrg := float(ag.hrg)
	ag.hp = floorf(ag.mhp * 0.2)  # < 50% 触发砥柱
	var bg := ag.hp
	var glogs := []
	lg_gr._regenerate(ag, glogs)
	var got_gr_boost := ag.hp - bg
	var want_gr_boost := XTianqiBrand.heal(ag, floorf(ag.mhp * gr_hrg * 1.5))
	_wound_on(ag)  # rec=0.9
	ag.hp = floorf(ag.mhp * 0.2)
	bg = ag.hp
	glogs.clear()
	lg_gr._regenerate(ag, glogs)
	var got_gr_w := ag.hp - bg
	var want_gr_w := XTianqiBrand.heal(ag, floorf(ag.mhp * gr_hrg * 0.9))
	_check("growth_hrg_and_dizhu_rec15_and_wound40",
		gr_hrg > 0.0 and is_equal_approx(got_gr_boost, want_gr_boost) and is_equal_approx(got_gr_w, want_gr_w),
		[gr_hrg, got_gr_boost, want_gr_boost, got_gr_w, want_gr_w])
	lg_gr.end_battle()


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


# ---- 7. 重伤 53 文案（静默弹窗＋带着时写当前值） ----

func _test_state53_wording() -> void:
	var s := _new_tq(96322)
	var lg := _logic(s)
	var a: XActor = lg.actors[0]
	var st53 := XDB.rec("States", 53)
	var txt := TIP.effect_text(st53)
	_check("state53_wording_exact", txt == "受疗 −40%，下一回合 −30%；再次受到重伤时刷新并加重 10%，最多 −60%；吸血不受影响" and not txt.contains("归零"), txt)
	_clear_states(a)
	XStateEffects.battle_turn = 1
	a.add_state(53)
	var t40 := XTianqiGearCard.state_text(st53, a)
	lg._tick_states(a, 2)
	var t30 := XTianqiGearCard.state_text(st53, a)
	XStateEffects.battle_turn = 2
	a.add_state(53)
	var t50 := XTianqiGearCard.state_text(st53, a)
	_check("state53_live_holder_wording",
		t40 == "当前受疗 −40%，下一回合 −30%；再次受到重伤时刷新并加重 10%，最多 −60%；吸血不受影响"
		and t30 == "当前受疗 −30%；再次受到重伤时刷新并加重 10%，最多 −60%；吸血不受影响"
		and t50 == "当前受疗 −50%，下一回合 −40%；再次受到重伤时刷新并加重 10%，最多 −60%；吸血不受影响",
		[t40, t30, t50])
	XTianqiCombat.HEAL_REC_UNIFY = false
	var off53 := XDB.rec("States", 53)
	var off_static := TIP.effect_text(off53)
	var off_held := XTianqiGearCard.state_text(off53, a)
	_check("state53_wording_off", off_static == "没有数值效果" and off_held == off_static and XTianqiSkills.heal_cut_pct(a, 53) == 0, [off_static, off_held])
	XTianqiCombat.HEAL_REC_UNIFY = true
	_check("state53_wording_after_toggle", TIP.effect_text(XDB.rec("States", 53)) == txt, TIP.effect_text(XDB.rec("States", 53)))
	_clear_states(a)
	lg.end_battle()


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


# ---- 10. 15 个会挂重伤的敌群量数（--bench-wound）：各 3 种子 × 20 回合 ----

func _bench_wound_15_troops() -> void:
	var troops := [91, 94, 98, 141, 145, 151, 162, 167, 204, 207, 365, 377, 462, 761, 787]
	var seeds := [96301, 96302, 96303]
	var grand_actor_turns := 0
	var grand_wounded := 0
	var grand_cut_sum := 0
	var grand_hit60_turns := 0
	var grand_hit60_events := 0
	var guard_sk := XDB.rec("Skills", 2)
	for tid in troops:
		var tname := str(XDB.rec("Troops", tid).get("name", "Troop#%d" % tid))
		var t_at := 0
		var t_w := 0
		var t_csum := 0
		var t_60t := 0
		var t_60e := 0
		var per_seed := []
		for sd in seeds:
			var s := Kit.new_game("jianxian", "war", sd)
			for aid in s.party:
				var a: XActor = s.actor(int(aid))
				a.change_level(81)
				a.add_param(0, 99999999.0)
				a.param_refresh()
				a.recover_all()
			var lg := XBattleLogic.new()
			lg.elite_roll = 100.0
			lg.setup(tid, s, XBattleRandom.create("%016d" % (tid * 100000 + sd)))
			for e in lg.enemies:
				e.add_param(0, 99999999.0)
				e.param_refresh()
				e.hp = e.mhp
				e.mp = e.mmp
			var s_at := 0
			var s_w := 0
			var s_csum := 0
			var s_60t := 0
			var s_60e := 0
			var prev_60 := {}
			for _turn in range(1, 21):
				lg.start_turn()
				for a in lg.actors:
					a.hp = a.mhp
					a.mp = a.mmp
				for b in lg.current_order.duplicate():
					if not b.is_alive():
						continue
					if b is XActor:
						lg.act(b, guard_sk, b)
					else:
						var act_sk := XTianqiEnemyAI.enemy_action(lg, b)
						if not act_sk.is_empty():
							lg.act(b, act_sk, null)
						for a in lg.actors:
							if a.is_dead():
								a.remove_state(1)
							a.hp = a.mhp
				# 在本回合所有行动结束后、回合末状态递减前，统计全队 4 人本回合实际承受的重伤状态
				for a in lg.actors:
					s_at += 1
					var pct := XTianqiSkills.heal_cut_pct(a, 53)
					if pct > 0:
						s_w += 1
						s_csum += pct
					if pct >= 60:
						s_60t += 1
						if not bool(prev_60.get(a, false)):
							s_60e += 1
						prev_60[a] = true
					else:
						prev_60[a] = false
				lg.end_turn()
				for a in lg.actors:
					if a.is_dead():
						a.remove_state(1)
					a.hp = a.mhp
			lg.end_battle()
			t_at += s_at
			t_w += s_w
			t_csum += s_csum
			t_60t += s_60t
			t_60e += s_60e
			var avg_w := float(s_csum) / float(s_w) if s_w > 0 else 0.0
			per_seed.append("s%d:%.1f%%(均%.1f%%/60%%×%d)" % [sd, 100.0 * s_w / maxf(1.0, float(s_at)), avg_w, s_60t])
		grand_actor_turns += t_at
		grand_wounded += t_w
		grand_cut_sum += t_csum
		grand_hit60_turns += t_60t
		grand_hit60_events += t_60e
		var pct_w := 100.0 * float(t_w) / maxf(1.0, float(t_at))
		var avg_when := float(t_csum) / float(t_w) if t_w > 0 else 0.0
		var avg_all := float(t_csum) / maxf(1.0, float(t_at))
		print("WOUND15|T%d|%s|带重伤占比=%.1f%%(%d/%d)|带时均减疗=%.1f%%|全体均减疗=%.1f%%|到60%%人次=%d(触发%d次)|%s" % [
			tid, tname, pct_w, t_w, t_at, avg_when, avg_all, t_60t, t_60e, "; ".join(PackedStringArray(per_seed))
		])
	print("WOUND15_TOTAL|15敌群×3种子×20回合|带重伤占比=%.1f%%(%d/%d)|带时均减疗=%.1f%%|全体均减疗=%.1f%%|到60%%人次=%d(触发%d次)" % [
		100.0 * float(grand_wounded) / maxf(1.0, float(grand_actor_turns)), grand_wounded, grand_actor_turns,
		float(grand_cut_sum) / maxf(1.0, float(grand_wounded)), float(grand_cut_sum) / maxf(1.0, float(grand_actor_turns)),
		grand_hit60_turns, grand_hit60_events
	])
	_check("bench_wound_completed", true)
