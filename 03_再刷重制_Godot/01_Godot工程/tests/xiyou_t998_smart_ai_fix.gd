extends Node
## 【小A·T998·未经审查】自动战斗估伤补三处与 64:2358 眩晕修复专项：
## 1) 镜流 10192 寒川映月全体各 2.0 追加段（含主目标）：3 敌、主目标带月隙时选 10192
## 2) 64 杰诺 2358 破血狂攻眩晕 234 修复为 turns=2（下回合真眩晕跳过、第三回合解除），并计自晕回合摊薄
## 3) 182 咩咩子（11543~11545 等）、101 琼霄（5576/5577）、47 酒剑仙（1200）、92 八重樱（7006/7007）单放估伤误差 ≤15%
## 4) 西游档逐字节不变（T990 基线哈希 + 64/101/47/92/170 同种子校验）

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const CT := preload("res://tests/virtual_player/c_tier.gd")
const Bench := preload("res://tests/virtual_player/t438_d271_benchmark.gd")
const WEAR := preload("res://tests/virtual_player/t918_wear.gd")

var passed := 0
var total := 0


func _check(name: String, ok: bool, detail = "") -> void:
	total += 1
	if ok:
		passed += 1
		print("✓ ", name)
	else:
		print("✗ ", name, " :: ", str(detail).left(600))


func _ready() -> void:
	_run.call_deferred()


func _join(s: XState, id: int, lv: int) -> XActor:
	if not s.actors.has(id):
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	var a: XActor = s.actor(id)
	a.keep_unequippable = true
	a.change_level(lv)
	return a


func _build_tq_snap(aid: int, skills: Array, mm_form := "", extra_armor := 0, extra_mhp := 0.0) -> Dictionary:
	var s: XState = Kit.new_game()
	if s.flags.get("tianqi") is Dictionary:
		s.flags.tianqi["difficulty"] = "lianyu"
	XState._become_current(s)
	var a := _join(s, aid, 75)
	s.actor_advance[aid] = 3
	if aid == 182 and mm_form != "":
		WEAR.apply(s, 182, mm_form, "none")
	for sid in skills:
		a.learn_skill(int(sid))
	var qstream := XRandomStream.create(XRandomStream.hex64(20261230 + aid), "rule")
	var w := Bench._make_legal_qiyin_weapon(a, "hui", 75, false, ["shangpin", "shangpin", "putong"], "lianyu", qstream, "t998_w_%d" % aid)
	var ws := a.equip_slots().find(1)
	if ws >= 0 and not w.is_empty():
		a.equips[ws] = w
	if extra_armor > 0:
		var ar := XGear.template("armor", extra_armor)
		ar["instanceId"] = "t998_ar_%d" % extra_armor
		var et := int(XDB.rec("Armors", extra_armor).get("etypeId", 0))
		var sl := a.equip_slots().find(et)
		if sl >= 0:
			a.equips[sl] = ar
	# T1028：101 琼霄启封自带专属法宝 4560 金蛟剪（5576 暴击满 3 段追加双蛟逐月）；本测试专注 5576 本体估伤，先摘法宝（自动战斗估追加记后续单）
	if aid == 101:
		for i in a.equips.size():
			var eq = a.equips[i]
			if eq is Dictionary and int(eq.get("base", eq.get("id", 0))) == 4560:
				a.equips[i] = null
	if extra_mhp > 0.0:
		a.add_param(0, extra_mhp)
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	s.party.assign([aid])
	s.battle_slots.assign([aid, 0, 0, 0])
	return s.to_dict().duplicate(true)


func _setup_from_snap(snap: Dictionary, aid: int, n_foes: int, seed_n: int, gap_first := false, tp_init := 100.0) -> Dictionary:
	var s := XState.from_dict(snap.duplicate(true))
	XState._become_current(s)
	var a: XActor = s.actor(aid)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(n_foes), s, XBattleRandom.create("%016x" % seed_n))
	var ds: Array = lg.alive(lg.enemies).slice(0, n_foes)
	for e in lg.enemies:
		if not ds.has(e):
			e.hp = 0.0
			e.add_state(1)
	for d in ds:
		d.add_param(0, 5e7 - float(d.param(0)))
		d.add_param(3, 1500.0 - float(d.param(3)))
		d.add_param(5, 1500.0 - float(d.param(5)))
		d.param_mark_dirty()
		d.param_refresh()
		d.hp = d.mhp
	lg.start_turn()
	lg.take_turn_start_logs()
	a.mp = a.mmp
	a.tp = tp_init
	if gap_first and not ds.is_empty():
		lg._state_add(ds[0], XYomiJingliu.J_GAP)
	return {"state": s, "logic": lg, "actor": a, "foes": ds}


func _setup_tq(aid: int, n_foes: int, seed_n: int, skills: Array, gap_first := false, tp_init := 100.0, mm_form := "", extra_armor := 0, extra_mhp := 0.0) -> Dictionary:
	return _setup_from_snap(_build_tq_snap(aid, skills, mm_form, extra_armor, extra_mhp), aid, n_foes, seed_n, gap_first, tp_init)


func _check_est_err(label: String, snap: Dictionary, aid: int, sid: int, n_foes: int, runs := 16, gap_first := false, max_err := 0.15) -> void:
	var est_sum := 0.0
	var real_sum := 0.0
	for i in runs:
		var env := _setup_from_snap(snap, aid, n_foes, 9981000 + sid * 31 + n_foes * 13 + i, gap_first, 100.0)
		var lg: XBattleLogic = env.logic
		var a: XActor = env.actor
		var foes: Array = env.foes
		var rec := XDB.rec("Skills", sid)
		var ai := XSmartAI.new(lg, a)
		ai._choose(false, false)
		est_sum += ai.total_damage(rec, foes)
		var hp0 := 0.0
		for f in foes:
			hp0 += float(f.hp)
		lg.act(a, rec, foes[0])
		var hp1 := 0.0
		for f in foes:
			hp1 += float(f.hp)
		real_sum += (hp0 - hp1)
		lg.end_battle(0)
	var est_avg := est_sum / float(runs)
	var real_avg := real_sum / float(runs)
	var err := absf(est_avg - real_avg) / maxf(1.0, real_avg)
	_check(label, real_avg > 0.0 and err <= max_err, "est=%.0f real=%.0f err=%.1f%%" % [est_avg, real_avg, (est_avg - real_avg) / maxf(1.0, real_avg) * 100.0])


func _xiyou_snapshot() -> String:
	var test_ids := [168, 170, 171, 174, 13, 64, 93, 178]
	var lines := []
	for aid in test_ids:
		var s2 := XState.new_game(1, aid, [])
		XState._become_current(s2)
		var a: XActor = s2.actor(aid)
		a.keep_unequippable = true
		a.change_level(75)
		if aid == 170:
			for sid in [10187, 10188, 10189, 10190, 10191, 10192]: a.learn_skill(sid)
		elif aid == 13:
			a.learn_skill(543)
		elif aid == 64:
			a.learn_skill(2358); a.learn_skill(2361)
		elif aid == 93:
			for sid in [7103, 7105, 7107, 7110]: a.learn_skill(sid)
		elif aid == 178:
			for sid in [10437, 10438, 10439, 10440]: a.learn_skill(sid)
		s2.party.assign([aid])
		s2.battle_slots.assign([aid])
		var lg := XBattleLogic.new()
		lg.setup(CT.dummy_troop(3), s2, XBattleRandom.create("0000000000000990"))
		for e in lg.enemies:
			e.add_param(0, 5e7 - float(e.param(0)))
			e.param_mark_dirty()
			e.param_refresh()
			e.hp = e.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		a.mp = a.mmp
		a.tp = 100.0
		var pick := XSmartAI.choose(lg, a, false, false)
		var sid := int(pick.get("skill", {}).get("id", 0))
		var sc := int(round(float(pick.get("score", 0.0))))
		var cands := []
		for c in pick.get("candidates", []):
			cands.append("%d:%d" % [int(c.id), int(round(float(c.score)))])
		lines.append("a=%d|pick=%d|sc=%d|cands=%s" % [aid, sid, sc, ",".join(cands)])
		lg.end_battle(0)
	return "\n".join(lines)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("xiyou_t998_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + [168, 170, 171, 174, 178, 180]
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0

	# ---- 0. 西游档逐字节不变（复用 T990 8 角色锁 + 西游档 234 原版 turns=2 不受改写影响）----
	const XIYOU_EXPECTED_HASH := "89025fdddc40ec520d1fdcfd359983f5682379cb9ccc63d26f8ab62a5effe0b0"
	var xh := _xiyou_snapshot().sha256_text()
	_check("0_xiyou_byte_identical", xh == XIYOU_EXPECTED_HASH, "got=%s" % xh)

	# ---- 1. 镜流 10192 全体各 2.0：3 敌、主目标带月隙时选 10192 ----
	var jl_skills := [10187, 10188, 10189, 10190, 10191, 10192, 10200, 10201, 10202]
	var snap170 := _build_tq_snap(170, jl_skills)
	_check_est_err("1a_jingliu_10192_1foe", snap170, 170, 10192, 1, 10, false)
	_check_est_err("1b_jingliu_10192_3foe_gap", snap170, 170, 10192, 3, 10, true)
	var env1 := _setup_from_snap(snap170, 170, 3, 99801, true, 0.0)
	var lg1: XBattleLogic = env1.logic
	var a170: XActor = env1.actor
	var ai1 := XSmartAI.new(lg1, a170)
	var pk1 := ai1._choose(false, false)
	var sc10192 := float(ai1.score_candidate(XDB.rec("Skills", 10192), false, ai1.context).score)
	var sc10190 := float(ai1.score_candidate(XDB.rec("Skills", 10190), false, ai1.context).score)
	_check("1c_jingliu_3foe_gap_picks_10192", int(pk1.get("skill", {}).get("id", 0)) == 10192 and sc10192 > sc10190, "pick=%s 10192=%.0f 10190=%.0f" % [str(pk1.get("skill", {}).get("id", 0)), sc10192, sc10190])
	lg1.end_battle(0)

	# ---- 2. 64 杰诺 2358 眩晕生效（T1 挂 2 回合 → T2 眩晕跳过 → T3 恢复）与自晕估分 ----
	var g_skills := [2355, 2356, 2357, 2358, 2361, 2363, 2366, 5471]
	var snap64 := _build_tq_snap(64, g_skills, "", 0, 800000.0)
	var env2 := _setup_from_snap(snap64, 64, 3, 99864, false, 100.0)
	var lg2: XBattleLogic = env2.logic
	var a64: XActor = env2.actor
	lg2.act(a64, XDB.rec("Skills", 2358), env2.foes[0])
	var t1_ok := a64.state_ids.has(234) and int(a64.state_turns.get(234, 0)) == 2 and not lg2.can_move(a64)
	lg2.end_turn()
	lg2.start_turn()
	var t2_stun := a64.state_ids.has(234) and int(a64.state_turns.get(234, 0)) == 1 and not lg2.can_move(a64)
	var t2_logs: Array = lg2.act(a64, XDB.rec("Skills", 2357), env2.foes[0])
	var t2_skip := t2_logs.any(func(x): return x is Dictionary and str(x.get("type", "")) == "skip")
	lg2.end_turn()
	lg2.start_turn()
	var t3_free := not a64.state_ids.has(234) and lg2.can_move(a64)
	_check("2a_geno_2358_stun_lifecycle", t1_ok and t2_stun and t2_skip and t3_free, "t1=%s t2_stun=%s t2_skip=%s t3=%s" % [str(t1_ok), str(t2_stun), str(t2_skip), str(t3_free)])
	lg2.end_battle(0)
	var env2_1 := _setup_from_snap(snap64, 64, 1, 99865, false, 100.0)
	var pk2_1 := XSmartAI.choose(env2_1.logic, env2_1.actor, false, false)
	_check("2b_geno_1foe_avoids_self_stun_2358", int(pk2_1.get("skill", {}).get("id", 0)) == 2357, "pick=%s cands=%s" % [str(pk2_1.get("skill", {}).get("id", 0)), str(pk2_1.get("candidates", []))])
	env2_1.logic.end_battle(0)
	var env2_3 := _setup_from_snap(snap64, 64, 3, 99866, false, 100.0)
	var pk2_3 := XSmartAI.choose(env2_3.logic, env2_3.actor, false, false)
	_check("2c_geno_3foe_still_picks_2358", int(pk2_3.get("skill", {}).get("id", 0)) == 2358, "pick=%s cands=%s" % [str(pk2_3.get("skill", {}).get("id", 0)), str(pk2_3.get("candidates", []))])
	env2_3.logic.end_battle(0)

	# ---- 3. 182 / 101 / 47 / 92 单放估伤误差 ≤15% ----
	var snap182k := _build_tq_snap(182, [], "miemiezi_king")
	for sid in [11540, 11541, 11543, 11544, 11545]:
		for nf in [1, 3]:
			_check_est_err("3a_mm_king_%d_%dfoe" % [sid, nf], snap182k, 182, sid, nf, 16 if sid == 11540 else 10)
	var snap182b := _build_tq_snap(182, [], "miemiezi_base")
	for sid in [11531, 11532, 11534]:
		for nf in [1, 3]:
			_check_est_err("3a_mm_base_%d_%dfoe" % [sid, nf], snap182b, 182, sid, nf, 16 if sid == 11531 else 10)

	var snap101 := _build_tq_snap(101, [5576, 5577, 5578, 5579, 5580, 6711, 10733])
	for sid in [5576, 5577]:
		for nf in [1, 3]:
			_check_est_err("3b_qiongxiao_%d_%dfoe" % [sid, nf], snap101, 101, sid, nf, 10)

	var snap47 := _build_tq_snap(47, [1197, 1198, 1199, 1200, 1203, 1204, 1267])
	for nf in [1, 3]:
		_check_est_err("3c_jiujianxian_1200_%dfoe" % nf, snap47, 47, 1200, nf, 10)

	var snap92 := _build_tq_snap(92, [7001, 7002, 7003, 7004, 7005, 7006, 7007, 7008], "", 4288)
	for sid in [7006, 7007]:
		for nf in [1, 3]:
			_check_est_err("3d_yae_%d_%dfoe" % [sid, nf], snap92, 92, sid, nf, 10)

	XEnemy.force_roll = -1.0
	print("T998_SMART_AI_FIX: %d/%d" % [passed, total])
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
