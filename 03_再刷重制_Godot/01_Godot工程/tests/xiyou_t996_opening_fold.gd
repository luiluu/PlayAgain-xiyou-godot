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
	seed(4242)
	XState.SEED_PIN.pin(4242)  # 开局会掷首领的弱点和抗性，不钉住吞云打怪那两条时红时绿
	var s := XTianqi.start_new_game(3, "jianxian", [1, 2, 8, 9, 10])
	XState.current = s
	s.random_master = XRandomStream.hex64(4242)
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
	# GAZE_FOLD_EQUIV 与 E5_NO_WAREHOUSE 联动检查
	var dummy_a := s.actor(1)
	var dummy_e := XEnemy.new()
	dummy_e.setup(1, 3, 100.0)
	check("A1_E5_net_on", is_equal_approx(XTianqiNoX6.actor_dmg_heal_mult(dummy_a, dummy_e), 1.0) and is_equal_approx(XTianqiNoX6.actor_dmg_heal_mult(dummy_a, dummy_a), 0.5) and is_equal_approx(XTianqiNoX6.actor_direct_mult(dummy_a, dummy_e), 1.0))
	XTianqiOpeningFold.E5_NO_WAREHOUSE = false
	check("A1_gaze_fold_on", is_equal_approx(XTianqiNoX6.actor_dmg_heal_mult(dummy_a, dummy_e), 0.5) and is_equal_approx(XTianqiNoX6.actor_direct_mult(dummy_a, dummy_e), 2.0))
	XTianqiNoX6.GAZE_FOLD_EQUIV = false
	check("A1_gaze_fold_off", is_equal_approx(XTianqiNoX6.actor_dmg_heal_mult(dummy_a, dummy_e), 1.0) and is_equal_approx(XTianqiNoX6.actor_direct_mult(dummy_a, dummy_e), 1.0))
	XTianqiNoX6.GAZE_FOLD_EQUIV = true
	XTianqiOpeningFold.E5_NO_WAREHOUSE = true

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

	# 6. E5 拆启封仓库难度倍率 DCultyL3 ×2（普通怪/守层者/骑士/五条悟影子/心魔/七印/七首之龙）
	_check_e5(s)

	# 6b. 返修1：折血倍率的唯一口子、特殊场的折算行、领域漏网
	_check_entry(s)
	_check_rows(s)
	_check_fix2(s)

	# 7. 西游档零改动
	var xs := _make_xiyou_state()
	var xr454 := _probe_troop(xs, 454, 152)
	check("XIYOU_454_keep_692", (xr454.a_states as Array).has(692), str(xr454.a_states))
	check("XIYOU_454_keep_1460", (xr454.e_states as Array).has(1460), str(xr454.e_states))
	var xr794 := _probe_troop(xs, 794, 55)
	check("XIYOU_794_keep_1115", (xr794.e_states as Array).has(1115), str(xr794.e_states))
	check("XIYOU_794_keep_1106", (xr794.a_states as Array).has(1106), str(xr794.a_states))
	var xe := XEnemy.new()
	xe.setup(1, 3, 100.0)
	check("XIYOU_warehouse_keep_2", is_equal_approx(xe.warehouse_rate(), 2.0) and is_equal_approx(xe.pdr, 2.0) and is_equal_approx(xe.mdr, 2.0) and is_equal_approx(xe.rec, 2.0), "w=%s pdr=%s rec=%s" % [xe.warehouse_rate(), xe.pdr, xe.rec])

	print("T996_OPENING_FOLD|%d/%d" % [passed, passed + failed])
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": passed + failed}))
	get_tree().quit(0 if failed == 0 else 1)


func _snap_enemy(e: XEnemy) -> Dictionary:
	return {
		"w": e.warehouse_rate(), "pdr": e.pdr, "mdr": e.mdr, "rec": e.rec,
		"mhp": int(e.mhp), "p": range(2, 8).map(func(i): return int(e.param(i))),
	}


func _check_e5_pair(label: String, build: Callable) -> void:
	XTianqiOpeningFold.E5_NO_WAREHOUSE = false
	var off: Dictionary = build.call()
	XTianqiOpeningFold.E5_NO_WAREHOUSE = true
	var on: Dictionary = build.call()
	var hp_ratio := float(on.mhp) / maxf(1.0, float(off.mhp))
	var six_ok := true
	for i in range(6):
		if abs(int(on.p[i]) - int(off.p[i])) > 2:
			six_ok = false
	check("E5_%s_rates" % label, is_equal_approx(float(on.w), 1.0) and is_equal_approx(float(on.pdr), 1.0) and is_equal_approx(float(on.mdr), 1.0) and is_equal_approx(float(on.rec), 1.0) and is_equal_approx(float(off.w), 2.0), "on=%s off=%s" % [str(on), str(off)])
	check("E5_%s_hp_half" % label, absf(hp_ratio - 0.5) < 0.005 or abs(int(on.mhp) * 2 - int(off.mhp)) <= 2, "on=%d off=%d ratio=%.5f" % [on.mhp, off.mhp, hp_ratio])
	check("E5_%s_six_same" % label, six_ok, "on=%s off=%s" % [str(on.p), str(off.p)])
	if on.has("is_xinmo"):
		check("E5_%s_real_xinmo" % label, bool(on.is_xinmo) and bool(off.is_xinmo))
	if on.has("is_qiyin"):
		check("E5_%s_real_qiyin" % label, bool(on.is_qiyin) and bool(off.is_qiyin))
	if on.has("is_dragon"):
		check("E5_%s_real_dragon" % label, bool(on.is_dragon) and bool(off.is_dragon))


func _check_e5(s: XState) -> void:
	XState.current = s
	# 普通楼层小怪（1F）
	_check_e5_pair("mob_f1", func():
		s.map_id = 5
		var lg := XBattleLogic.new()
		lg.setup(1, s, XBattleRandom.create("0000000000000e51"))
		return _snap_enemy(lg.enemies[0]))
	# 守层者（20F、31F、17F妖精公主）
	_check_e5_pair("guard_f20", func():
		s.map_id = 116
		var lg := XBattleLogic.new()
		lg.setup(456, s, XBattleRandom.create("0000000000000e52"))
		return _snap_enemy(lg.enemies[0]))
	_check_e5_pair("guard_f31", func():
		s.map_id = 155
		var lg := XBattleLogic.new()
		lg.setup(467, s, XBattleRandom.create("0000000000000e53"))
		return _snap_enemy(lg.enemies[0]))
	# 四骑士（战争）
	_check_e5_pair("horseman_war", func():
		s.map_id = 158
		s.flags.tianqi["line"] = "war"
		XTianqiHorsemen.prepare("war", s, "body")
		var lg := XBattleLogic.new()
		lg.setup(30, s, XBattleRandom.create("0000000000000e54"))
		return _snap_enemy(lg.enemies[0]))
	# 五条悟试炼影子
	_check_e5_pair("gojo_shadow", func():
		var gs := XState.new()
		gs.flags["tianqi"] = s.flags["tianqi"].duplicate(true)
		gs.flags["DCultyL3"] = true
		gs.difficulty = 3
		gs.party.assign([180])
		gs.battle_slots = [180, 0, 0, 0, 0]
		gs.actor(180).change_level(80)
		gs.actor(180).recover_all()
		XState.current = gs
		XTianqiGojoTrial.prepare(1)
		var lg := XBattleLogic.new()
		lg.setup(30, gs, XBattleRandom.create("0000000000000e55"))
		var out := _snap_enemy(lg.enemies[0])
		XState.current = s
		return out)
	# 心魔（对齐 20 层守层者石日天 enemy_id=523）
	_check_e5_pair("xinmo_f20", func():
		s.map_id = 4
		XZhenqi.pending_trial = {"troopId": 901, "target": 4, "ref": {"enemyId": 523, "floor": 20, "scale": 1.0}}
		var lg := XBattleLogic.new()
		lg.setup(901, s, XBattleRandom.create("0000000000000e56"))
		var out := _snap_enemy(lg.enemies[0])
		out["is_xinmo"] = XGuardianRework.xinmo_floor(lg.enemies[0]) == 20
		XZhenqi.battle = {}
		return out)
	# 七印里副本（白印 Boss）
	_check_e5_pair("qiyin_white", func():
		s.map_id = 157
		s.flags.tianqi["line"] = "war"  # 七印、鸿钧只在选了线之后开
		XTianqiQiyinRule.prepare("bai", true, {})
		var lg := XBattleLogic.new()
		lg.setup(52, s, XBattleRandom.create("0000000000000e57"))
		var out := _snap_enemy(lg.enemies[0])
		out["is_qiyin"] = XTianqiQiyinRule.active(lg) and str(lg.enemies[0].horseman.get("rec", {}).get("_ref", "")) == "qiyin"
		return out)
	# 七首之龙（七印，借普拉顿 troop 221）
	_check_e5_pair("qiyin_dragon", func():
		s.map_id = 157
		XTianqiQiyinDragonRun.prepare("jianxian")
		var lg := XBattleLogic.new()
		lg.setup(221, s, XBattleRandom.create("0000000000000e59"))
		var out := _snap_enemy(lg.enemies[0])
		out["is_dragon"] = XTianqiQiyinDragonRun.active(lg)
		return out)
	# 34 层鸿钧
	_check_e5_pair("hongjun_f34", func():
		s.map_id = 158
		s.flags.tianqi["line"] = "war"
		XTianqiSummit.prepare_hongjun(s)
		var lg := XBattleLogic.new()
		lg.setup(469, s, XBattleRandom.create("0000000000000e5a"))
		return _snap_enemy(lg.enemies[0]))
	# 17 层妖精公主治愈之歌（906）从 14% 回血：E5=false 回到 ~96%，E5=true 回到 ~54-56%
	var fairy_heal := func(e5_on: bool) -> float:
		XTianqiOpeningFold.E5_NO_WAREHOUSE = e5_on
		s.map_id = 91
		var lg := XBattleLogic.new()
		lg.setup(173, s, XBattleRandom.create("0000000000000e58"))
		var fp: XEnemy = lg.enemies[0]
		fp.hp = floorf(fp.mhp * 0.14)
		var sk := XDB.rec("Skills", 906)
		lg.apply(fp, sk, fp)
		return fp.hp / maxf(1.0, fp.mhp)
	var fp_before: float = fairy_heal.call(false)
	var fp_after: float = fairy_heal.call(true)
	check("E5_fairy_17f_heal_song", fp_before > 0.90 and fp_after > 0.50 and fp_after < 0.62, "before=%.4f after=%.4f" % [fp_before, fp_after])


func _start(s: XState, tid: int, map_id: int, kind := "") -> XBattleLogic:
	XState.current = s
	s.map_id = map_id
	s.flags.tianqi["line"] = "war"
	if kind == "hongjun":
		XTianqiSummit.prepare_hongjun(s)
	elif kind != "":
		XTianqiQiyinRule.prepare(kind, true, {})
	var lg := XBattleLogic.new()
	lg.setup(tid, s, XBattleRandom.create("0000000000000e60"))
	return lg


func _raw_item() -> Dictionary:
	var it: Dictionary = (XDB.rec("Skills", 1) as Dictionary).duplicate(true)
	it.id = 99990
	it.hitType = 1
	it.effects = []
	it.note = ""
	it.erase("meta")
	it.erase("yep")
	it.damage = {"type": 1, "elementId": 0, "formula": "1", "variance": 0, "critical": false}
	return it


## 期望值都写死：里德（敌群 4）只挂「轮回困难」，拆掉后生命 ×2。下面每一条说的是「占这只怪血的几成」前后不变
func _check_entry(s: XState) -> void:
	var share := func(on: bool) -> Dictionary:
		XTianqiOpeningFold.E1_1460_OFF = on
		var lg := _start(s, 4, 5)
		var e: XEnemy = lg.enemies[0]
		var a: XActor = lg.actors[0]
		var hp: float = e.mhp
		var o := {"mhp": hp}
		o.panel = XTianqiNoX6.scale_direct(a, e, 1.0e6) / hp  # 面板直伤（叠毒、判决、疫、反弹）
		o.reflect = XTianqiNoX6.scale_direct(a, e, 1.0e6, false) / hp
		o.nobody = XTianqiNoX6.scale_direct(null, e, 1.0e6) / hp
		o.foe_direct = XTianqiNoX6.scale_direct(e, e, 1.0e6) / hp
		o.lotus = XTianqiNoX6.actor_direct_mult(a, e) / hp * 1.0e4
		o.steal = XTianqiNoX6.steal_mult(a, e) * hp  # 打掉同样几成血回多少
		o.drain = hp / XTianqiNoX6.dealt_scale(a, e)
		o.dealt_heal = XTianqiNoX6.actor_dmg_heal_mult(a, e) * hp
		o.dot_mixed = XExtDot.expected_tick(lg, a, e, 43) / hp  # 猛击之伤：15% 生命＋物攻×7，生命那份跟血条、面板那份乘
		o.foe_heal = XTianqiNoX6.heal_scale(e) / hp * 1.0e6
		# 正常结算（折之前「轮回困难」还要在挨打时减半，所以打出的占比该是一半）
		for row in [["hit", "normal", a], ["true", "true", a], ["foe", "normal", e], ["foe_true", "true", e]]:
			var r: Dictionary = XDamage.calculate(_raw_item(), row[2], e, {"kind": row[1], "variance": false, "critical": false, "rawValue": 1.0e6, "tianqi_logic": lg})
			var v := XDamage.finish(r, _raw_item(), row[2], e)
			o[row[0]] = (v if on else v * 0.5) / hp
		return o
	var on: Dictionary = share.call(true)
	var off: Dictionary = share.call(false)
	XTianqiOpeningFold.E1_1460_OFF = true
	check("ENTRY_hp_x2", is_equal_approx(float(on.mhp), float(off.mhp) * 2.0), "%s/%s" % [on.mhp, off.mhp])
	for k in on:
		if k != "mhp":
			check("ENTRY_%s_same_share" % k, float(off[k]) > 0.0 and absf(float(on[k]) / float(off[k]) - 1.0) < 0.01, "on=%s off=%s" % [on[k], off[k]])
	# 统一线写过数的怪倍率是 1；西游档是 1
	var lg := _start(s, 4, 5)
	var e: XEnemy = lg.enemies[0]
	check("ENTRY_mult_2", XTianqiOpeningFold.hp_dr_mult(e) == 2.0)
	e.set_meta(XTianqiOpeningFold.META_UNIFIED_FINAL, true)
	check("ENTRY_unified_1", XTianqiOpeningFold.hp_dr_mult(e) == 1.0 and XTianqiOpeningFold.out_mult(e, 1) == 1.0)
	# 误伤、混乱打自己人：天启注视去掉后我方出手翻倍，打队友要折回一半（我方血没翻）
	var lg2 := _start(s, 4, 5)
	var hurt: Dictionary = XDamage.calculate(_raw_item(), lg2.actors[0], lg2.actors[1], {"kind": "true", "variance": false, "critical": false, "rawValue": 1.0e6, "tianqi_logic": lg2})
	XTianqiNoX6.GAZE_FOLD_EQUIV = false
	var raw: Dictionary = XDamage.calculate(_raw_item(), lg2.actors[0], lg2.actors[1], {"kind": "true", "variance": false, "critical": false, "rawValue": 1.0e6, "tianqi_logic": lg2})
	XTianqiNoX6.GAZE_FOLD_EQUIV = true
	check("ENTRY_ally_half", absf(float(hurt.value) / float(raw.value) - 0.5) < 0.001, "%s/%s" % [hurt.value, raw.value])
	# 护盾：怪的盾按自己生命百分比给，跟着血条走；我方打盾、打血同一个数
	var lost := []
	for part in [0.0, 0.5]:
		var lg3 := _start(s, 4, 5)
		var e3: XEnemy = lg3.enemies[0]
		e3.add_param(0, 1.0e7)
		e3.param_refresh()
		e3.hp = e3.mhp
		check("ENTRY_shield_big_hp", e3.mhp > 1.0e6, str(e3.mhp))
		e3.shield = floorf(e3.mhp * part)
		var before := e3.hp + e3.shield
		var atk: Dictionary = (XDB.rec("Skills", 1) as Dictionary).duplicate(true)
		atk.hitType = 0  # 必中
		atk.damage.variance = 0
		atk.damage.critical = false
		lg3.apply(lg3.actors[0], atk, e3)
		lost.append(before - e3.hp - e3.shield)
	check("ENTRY_shield_plain", float(lost[0]) > 0.0 and absf(float(lost[0]) - float(lost[1])) <= 1.0, str(lost))


func _check_rows(s: XState) -> void:
	# 七印里副本五只首领、鸿钧借 horseman 口子，照折；慧印、默印里副本和白印普通场基线没有这层减伤，不折
	for row in [["bai", 52, 2.0], ["hong", 39, 2.0], ["hei", 8, 2.0], ["xun", 138, 2.0], ["zhen", 333, 2.0], ["hui", 296, 1.0], ["mo", 217, 1.0], ["hongjun", 469, 2.0]]:
		var lg := _start(s, row[1], 158 if row[0] == "hongjun" else 157, row[0])
		var e: XEnemy = lg.enemies[0]
		check("ROW_%s" % row[0], not e.horseman.is_empty() and XTianqiOpeningFold.hp_dr_mult(e) == float(row[2]), str(e.opening_fold))
	# 基线从不触发的三场没有折算；领域走别的技能的两场也关干净
	for tid in [22, 451, 2010]:
		check("ROW_none_%d" % tid, _start(s, tid, 99).enemies[0].opening_fold.is_empty())
	var r599 := _probe_troop(s, 599, 179)
	check("A5_599_no_domain", not (r599.e_states as Array).has(686) and not (r599.e_states as Array).has(1104) and not (r599.a_states as Array).has(698), str([r599.e_states, r599.a_states]))
	var r739 := _probe_troop(s, 739, 186)
	check("A5_739_no_domain", not (r739.e_states as Array).has(691) and not (r739.e_states as Array).has(1103) and not (r739.a_states as Array).has(696), str([r739.e_states, r739.a_states]))
	for row in [[747, 9038], [766, 9039]]:
		var ex: Array = _start(s, row[0], 46).enemies.filter(func(x): return int(x.enemy_id) == int(row[1]))
		check("ROW_helper_%d" % row[0], not ex.is_empty() and XTianqiOpeningFold.param_mult(ex[0], 3) > 1.6, str(row))
	# 领域给怪的攻防敏：125 时之恶魔（+40% 再 ×1.25）；公式读自己生命的招单独折（760 雪沓流星 5150）
	var e125: XEnemy = _start(s, 125, 148).enemies[0]
	check("A5_125_def_agi", absf(XTianqiOpeningFold.param_mult(e125, 3) - 1.75) < 0.002 and absf(XTianqiOpeningFold.param_mult(e125, 6) - 1.75) < 0.002, str(e125.opening_fold))
	var e760: XEnemy = _start(s, 760, 147).enemies[0]
	check("OUT_760_5150", absf(XTianqiOpeningFold.out_mult(e760, 5150) - 0.35) < 0.02 and XTianqiOpeningFold.out_mult(e760, 1) == 1.0, str(e760.opening_fold))
	# 直伤恒为 0、原来全靠附伤打人的招：表里 flat 补回（22 层 2022:2020 的 10503，满血一下该掉 12150 上下）
	var l2022 := _start(s, 2022, 99)
	var e2020: XEnemy = l2022.enemies[0]
	check("FLAT_2022_10503", XTianqiOpeningFold.flat_add(e2020, 10503) == 12150.0 and XTianqiOpeningFold.flat_add(e2020, 1) == 0.0, str(e2020.opening_fold))
	var sk: Dictionary = XDB.foe_skill(10503)
	var rz := XDamage.finish({"value": 0.0, "critical": false}, sk, e2020, l2022.actors[0])
	var kz: float = e2020.skill_scale(sk)
	check("FLAT_2022_finish", rz >= 12150.0 * kz * 0.5 and rz > 0.0, "%s %s" % [rz, kz])
	# 死亡骑士「圣水」：骑士血条拆 E5 前后没变（×40% ×2 ＝ ×80% ×1），加的血也不能变：上限 +3%、当前生命加原表数的 3%，不许再减半
	s.flags.tianqi["line"] = "death"
	XTianqiHorsemen.prepare("death", s, "body")
	s.map_id = 158
	var ld := XBattleLogic.new()
	ld.setup(30, s, XBattleRandom.create("0000000000000e60"))
	var kn: XEnemy = ld.enemies[0]
	var fd := XTianqiHorsemen.fight(ld)
	kn.hp = floorf(kn.mhp * 0.5)
	var hp0: float = kn.hp
	XTianqiHorsemen.perform(ld, kn, XTianqiHorsemen._skill("holy", "圣水", 11, 0, 0.0, false), null)
	var want_plus := float(fd.base.hp) * float(XTianqiHorsemen.knight("death").gems.holy)
	check("DEATH_HOLY_HP", want_plus > 0.0 and absf(kn.hp - hp0 - want_plus) <= 2.0, "%s → %s，该加 %s" % [hp0, kn.hp, want_plus])


## 扣掉 cut 倍双防（平直扣）、再加 layers 层后：[双防读数, 物抗, 法抗]
func _cut_def(e: XEnemy, cut: float, layers := 0) -> Array:
	var keep: Array = e.buffs.duplicate()
	var d := []
	for i in [3, 5]:
		d.append(roundf((e.param_base_unscaled(i) + e.param_plus(i)) * cut))
		e.add_param(i, -d[-1])
		e.buffs[i] += layers
	e.param_mark_dirty()
	e.param_refresh()
	var out := [e.param(3), XTianqiResist.resist_of(e, 3), XTianqiResist.resist_of(e, 5)]
	for k in 2:
		e.add_param([3, 5][k], d[k])
	e.buffs.assign(keep)
	e.param_mark_dirty()
	e.param_refresh()
	return out


## 状态 sid 挂在 to 身上、来源是 src，跑一次回合末，返回 [to 的血变了多少, src 的血变了多少]
func _regen(lg: XBattleLogic, sid: int, src: XBattler, to: XBattler) -> Array:
	src.hp = floorf(src.mhp * 0.5)
	to.hp = to.mhp
	var h0 := [to.hp, src.hp]
	to.state_ids.append(sid)
	to.state_origins[sid] = weakref(src)
	XActor.state_touch(sid)
	to.param_mark_dirty()
	var rc := lg._new_lifecycle_resources()
	XStateEffects.run_one("regenerate", to, XDB.rec("States", sid), {"random": lg._rule(), "variables": lg.vars(), "resources": rc, "emit": func(_x): pass})
	rc.publish()
	to.state_ids.erase(sid)
	to.state_origins.erase(sid)
	XActor.state_touch(sid)
	to.param_mark_dirty()
	return [to.hp - h0[0], src.hp - h0[1]]


## 返修2。期望值抄自折算前主线 6f9d4ba9b 的实跑，写死
func _check_fix2(s: XState) -> void:
	# 一、减防和负抗跟折算前一样（取整差 1）：[敌群, 扣 130%, 扣 200%, 两层减防]；747 折过双防和层数，599 只折 +40%，28、344 没折过
	for row in [[747, -450, -1500, 1214], [599, -1856, -6188, 5196], [28, -54, -180, 90], [344, -834, -2776, 1388]]:
		var lg := _start(s, row[0], 99)
		lg.run_turn({})
		var n := 0
		while lg.is_event_waiting() and n < 60:
			lg.resume_event(0, 0)
			n += 1
		var e: XEnemy = lg.enemies[0]
		for k in 2:
			var got := _cut_def(e, [1.3, 2.0][k])
			check("FIX2_neg_%d_%d" % [row[0], k], got[0] == 0.0 and absf(got[1] - row[1 + k]) <= 1.0 and absf(got[2] - row[1 + k]) <= 1.0, str(got))
		var weak := _cut_def(e, 0.0, -2)
		check("FIX2_layer_%d" % row[0], absf(weak[0] - row[3]) <= 1.0 and absf(weak[1] - row[3]) <= 1.0, str(weak))
	# 二、按生命算的。28 层守层者 28：折血前 28808，折后 57616（倍率 2）；我方生命 106904
	var lg := _start(s, 28, 13)
	var e: XEnemy = lg.enemies[0]
	var a: XActor = lg.actors[0]
	check("FIX2_28_hp", e.mhp == 57616.0 and XTianqiOpeningFold.hp_dr_mult(e) == 2.0 and a.mhp == 106904.0, "%s %s" % [e.mhp, a.mhp])
	# 吞云 566／577（来源最大生命 1%／5%）：[挂的人掉的, 来源回的]。怪挂我方＝基线原数；怪回自己、我方打怪跟着血条 ×2（基线回 0／3、掉 3691／18458）
	for row in [[566, e, a, -7650, 1], [577, e, a, -38251, 7], [566, a, e, -7383, 53452], [577, a, e, -36916, 53452]]:
		var got := _regen(lg, row[0], row[1], row[2])
		check("FIX2_tunyun_%d_%s" % [row[0], "foe" if row[1] == e else "ally"], got == [float(row[3]), float(row[4])], str(got))
	# 固定吸取 897／963、公式读目标生命的 8208／5557、雷道之威 2583：伤害跟基线同一个数（跟普通伤害一样，血折了、数不变）
	check("FIX2_drain", XTianqiBase.skill_abs_part(XDB.rec("Skills", 897), a, e) == 20741.0 and XTianqiBase.skill_abs_part(XDB.rec("Skills", 963), a, e) == 8354.0)
	for row in [[8208, 44619.0], [5557, 44173.0]]:
		var it := _raw_item()
		it.damage = (XDB.rec("Skills", row[0]).damage as Dictionary).duplicate(true)
		it.damage.elementId = 0
		it.damage.variance = 0
		it.damage.critical = false
		e.hp = e.mhp
		var v := float(XDamage.calculate(it, a, e, {"kind": "normal", "variance": false, "critical": false, "tianqi_logic": lg}).value)
		check("FIX2_by_life_%d" % row[0], v == row[1], str(v))
	a.state_ids.append(2583)
	XActor.state_touch(2583)
	a.effect_snapshot_valid = false
	a.effect_lists = {}
	a.hp = a.mhp
	e.hp = e.mhp
	var thunder := float(XDamage.finish({"value": 1.0e6, "critical": false}, _raw_item(), a, e, true, {}))
	check("FIX2_2583", thunder == 25665.0, str(thunder))
