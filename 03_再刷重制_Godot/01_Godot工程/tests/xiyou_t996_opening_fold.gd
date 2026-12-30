extends Node
## 【小A·T996】专项测试：启封去掉开场压制类 buff 并折进怪物属性（D569）＋西游档零改动。

class _Host extends Node:
	func refresh_events() -> void: pass
	func refresh_party_sprites() -> void: pass
	func toast(_t: String) -> void: pass
	func show_text(_a = "", _b = 0, _c = []) -> void: pass

var passed := 0
var failed := 0

func _ready() -> void:
	_run.call_deferred()

func check(name: String, cond: bool, detail := "") -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL|%s|%s" % [name, detail])

func _make_tianqi_state() -> XState:
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	var s := XTianqi.start_new_game(3, "jianxian", [1, 2, 8, 9, 10])
	XState.current = s
	var cmds := XTianqi.take_pending()
	var filtered := []
	for c in cmds:
		if int(c.get("code", 0)) in [101, 401]:
			continue
		if int(c.get("code", 0)) == 355 and str(c.get("parameters", [""])[0]).contains("prompt("):
			continue
		filtered.append(c)
	var host := _Host.new()
	add_child(host)
	var interp := MVInterpreter.new(host, 4, 0, filtered)
	await interp.run()
	host.queue_free()
	for id in s.party:
		var a := s.actor(id)
		a.change_level(90)
		a.add_param(0, 60000)
		a.add_param(2, 4000)
		a.add_param(4, 4000)
		a.add_param(3, 3000)
		a.add_param(5, 3000)
		a.recover_all()
	return s

func _make_xiyou_state() -> XState:
	var s := XState.new()
	s.party.assign([1, 2, 8, 9])
	s.battle_slots = [1, 2, 8, 9]
	s.difficulty = 3
	s.flags["DCultyL3"] = true
	XState.current = s
	for id in s.party:
		var a := s.actor(id)
		a.change_level(90)
		a.add_param(0, 60000)
		a.recover_all()
	return s

func _probe_troop(s: XState, tid: int, map_id: int) -> Dictionary:
	XState.current = s
	s.map_id = map_id
	s.set_variable(842, 0)
	var br := XBattleRandom.create("0000000000000996")
	var logic := XBattleLogic.new()
	logic.setup(tid, s, br)
	for a in logic.actors:
		a.recover_all()
	var cmds := {}
	for a in logic.actors:
		cmds[a] = [XDB.rec("Skills", a.attack_skill_id()), logic.enemies[0]]
	logic.run_turn(cmds)
	var guard := 0
	while logic.is_event_waiting() and guard < 20:
		guard += 1
		logic.resume_event(0, 0)
	var a_states := []
	for a in logic.actors:
		for st in a.state_ids:
			if not a_states.has(st):
				a_states.append(st)
	var e0: XEnemy = logic.enemies[0]
	return {
		"tid": tid,
		"eid": e0.enemy_id,
		"mhp": int(e0.mhp),
		"atk": int(e0.atk),
		"e_states": e0.state_ids.duplicate(),
		"a_states": a_states,
	}

func _run() -> void:
	var s := await _make_tianqi_state()
	# 1. A1 天启注视已去除、A2 agi_rate=0
	check("A1_k_base_1", is_equal_approx(XTianqiBase.k_base(s), 1.0), str(XTianqiBase.k_base(s)))
	check("A1_enemy_hp_80", XTianqiBase.enemy_hp_pct(s) == 80, str(XTianqiBase.enemy_hp_pct(s)))
	check("A1_gaze_row_empty", XTianqiBase.gaze_row(s).is_empty(), str(XTianqiBase.gaze_row(s)))
	check("A2_agi_rate_zero", is_equal_approx(XTianqiCombat.combat_rule("agi_rate", -1.0), 0.0))
	# GAZE_FOLD_EQUIV 回退开关检查
	var dummy_a := s.actor(1)
	var dummy_e := XEnemy.new()
	dummy_e.setup(1, 3, 100.0)
	check("A1_gaze_fold_on", is_equal_approx(XTianqiNoX6.actor_dmg_heal_mult(dummy_a, dummy_e), 0.5) and is_equal_approx(XTianqiNoX6.actor_direct_mult(dummy_a, dummy_e), 2.0))
	XTianqiNoX6.GAZE_FOLD_EQUIV = false
	check("A1_gaze_fold_off", is_equal_approx(XTianqiNoX6.actor_dmg_heal_mult(dummy_a, dummy_e), 1.0) and is_equal_approx(XTianqiNoX6.actor_direct_mult(dummy_a, dummy_e), 1.0))
	XTianqiNoX6.GAZE_FOLD_EQUIV = true

	# 2. E1 / A5 / A3 / A4 / E2 / E3 / E4 启封实跑断言
	var r668 := _probe_troop(s, 668, 4)
	check("A3_668_no_692", not (r668.a_states as Array).has(692), str(r668.a_states))
	var r454 := _probe_troop(s, 454, 152)
	check("A3_454_no_692", not (r454.a_states as Array).has(692), str(r454.a_states))
	check("E1_454_no_1460", not (r454.e_states as Array).has(1460), str(r454.e_states))
	var r584 := _probe_troop(s, 584, 177)
	check("A3_584_no_693", not (r584.a_states as Array).has(693), str(r584.a_states))
	var r344 := _probe_troop(s, 344, 164)
	check("A4_344_no_186", not (r344.a_states as Array).has(186), str(r344.a_states))
	var r467 := _probe_troop(s, 467, 155)
	check("E2_467_no_1053", not (r467.e_states as Array).has(1053), str(r467.e_states))
	check("E3_467_no_1047", not (r467.e_states as Array).has(1047), str(r467.e_states))
	var r469 := _probe_troop(s, 469, 157)
	check("E2_469_no_1053", not (r469.e_states as Array).has(1053), str(r469.e_states))
	check("E3_469_no_1047", not (r469.e_states as Array).has(1047), str(r469.e_states))
	var r794 := _probe_troop(s, 794, 55)
	check("E4_794_no_1115", not (r794.e_states as Array).has(1115), str(r794.e_states))
	check("A5_794_no_1106", not (r794.a_states as Array).has(1106), str(r794.a_states))
	check("E1_794_no_1460", not (r794.e_states as Array).has(1460), str(r794.e_states))

	# 3. 豁免敌群：826 木桩与 270 秃头男不动
	var r826 := _probe_troop(s, 826, 4)
	check("EXEMPT_826_keep_1115", (r826.e_states as Array).has(1115), str(r826.e_states))
	var r270 := _probe_troop(s, 270, 4)
	check("EXEMPT_270_keep_1460", (r270.e_states as Array).has(1460), str(r270.e_states))
	check("EXEMPT_270_keep_1053", (r270.e_states as Array).has(1053), str(r270.e_states))

	# 4. 逐项开关回退与血量折算验证
	XTianqiOpeningFold.E1_1460_OFF = false
	var r454_e1off := _probe_troop(s, 454, 152)
	XTianqiOpeningFold.E1_1460_OFF = true
	check("ROLLBACK_E1_454", (r454_e1off.e_states as Array).has(1460) and absf(float(r454.mhp) / maxf(1.0, float(r454_e1off.mhp)) - 2.0) < 0.005, "on=%d off=%d" % [r454.mhp, r454_e1off.mhp])

	XTianqiOpeningFold.A5_DOMAIN_OFF = false
	var r830_a5off := _probe_troop(s, 830, 148)
	XTianqiOpeningFold.A5_DOMAIN_OFF = true
	var r830_a5on := _probe_troop(s, 830, 148)
	check("ROLLBACK_A5_830", (r830_a5off.a_states as Array).has(1106) and not (r830_a5on.a_states as Array).has(1106), "off=%s on=%s" % [str(r830_a5off.a_states), str(r830_a5on.a_states)])

	XTianqiOpeningFold.A3_REVELATION_OFF = false
	var r454_a3off := _probe_troop(s, 454, 152)
	XTianqiOpeningFold.A3_REVELATION_OFF = true
	check("ROLLBACK_A3_454", (r454_a3off.a_states as Array).has(692) and absf(float(r454.mhp) / maxf(1.0, float(r454_a3off.mhp)) - 1.25) < 0.005, "on=%d off=%d" % [r454.mhp, r454_a3off.mhp])

	XTianqiOpeningFold.A4_MIASMA_OFF = false
	var r344_a4off := _probe_troop(s, 344, 164)
	XTianqiOpeningFold.A4_MIASMA_OFF = true
	check("ROLLBACK_A4_344", (r344_a4off.a_states as Array).has(186) and absf(float(r344.mhp) / maxf(1.0, float(r344_a4off.mhp)) - 1.45) < 0.005, "on=%d off=%d" % [r344.mhp, r344_a4off.mhp])

	XTianqiOpeningFold.E2_POZHEN_NORMAL_OFF = false
	var r467_e2off := _probe_troop(s, 467, 155)
	XTianqiOpeningFold.E2_POZHEN_NORMAL_OFF = true
	check("ROLLBACK_E2_467", (r467_e2off.e_states as Array).has(1053) and abs(int(r467.mhp) - int(r467_e2off.mhp)) <= 2, "on=%d off=%d" % [r467.mhp, r467_e2off.mhp])

	XTianqiOpeningFold.E3_POZHEN_SHELL_OFF = false
	var r467_e3off := _probe_troop(s, 467, 155)
	XTianqiOpeningFold.E3_POZHEN_SHELL_OFF = true
	check("ROLLBACK_E3_467", (r467_e3off.e_states as Array).has(1047), str(r467_e3off.e_states))

	XTianqiOpeningFold.E4_ETERNAL_OFF = false
	var r794_e4off := _probe_troop(s, 794, 55)
	XTianqiOpeningFold.E4_ETERNAL_OFF = true
	check("ROLLBACK_E4_794", (r794_e4off.e_states as Array).has(1115) and absf(float(r794.mhp) / maxf(1.0, float(r794_e4off.mhp)) - 4.0 / 3.0) < 0.005, "on=%d off=%d" % [r794.mhp, r794_e4off.mhp])

	# 5. 统一线标记跳过折算表
	var e_test := XEnemy.new()
	e_test.setup(1, 3, 100.0)
	e_test.opening_fold = {"E1": {"hp": 2.0, "hp_dr": 2.0}}
	check("UNIFIED_BEFORE", is_equal_approx(XTianqiOpeningFold.param_mult(e_test, 0), 2.0))
	e_test.set_meta(XTianqiOpeningFold.META_UNIFIED_FINAL, true)
	check("UNIFIED_SKIP", is_equal_approx(XTianqiOpeningFold.param_mult(e_test, 0), 1.0) and is_equal_approx(XTianqiOpeningFold.hp_dr_mult(e_test), 1.0))

	# 6. 西游档零改动
	var xs := _make_xiyou_state()
	var xr454 := _probe_troop(xs, 454, 152)
	check("XIYOU_454_keep_692", (xr454.a_states as Array).has(692), str(xr454.a_states))
	check("XIYOU_454_keep_1460", (xr454.e_states as Array).has(1460), str(xr454.e_states))
	var xr794 := _probe_troop(xs, 794, 55)
	check("XIYOU_794_keep_1115", (xr794.e_states as Array).has(1115), str(xr794.e_states))
	check("XIYOU_794_keep_1106", (xr794.a_states as Array).has(1106), str(xr794.a_states))

	print("T996_OPENING_FOLD|%d/%d" % [passed, passed + failed])
	get_tree().quit(0 if failed == 0 else 1)
