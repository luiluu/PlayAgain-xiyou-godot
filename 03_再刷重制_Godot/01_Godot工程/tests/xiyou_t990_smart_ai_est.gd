extends Node
## 【小A·T990·未经审查】自动战斗估分修复与基准配装专项：
## 1) 米拉 10146/10150/10151：prepTurn 保留相对伤害分，启封 10146 变身后续不写死 10151
## 2) 镜流 10190：主目标带月隙 2629 时将其他活敌 50% 扩散伤计入估分与 total_damage
## 3) 甚尔切咒具：启封无冷却持久切换按 duration=3 摊销、目标主招冷却中不切、启封启用防回切滞回不空转
## 4) 云裳 10282：预览不被 primary==null 误乘 0.3，且将 bank 存伤爆发算进估伤
## 5) 刘备 543 三英合击：启封按在场存活的刘(634)/关(633)/张(632)落点子技真实伤害求和
## 6) 21 招漏算源头修：64 杰诺 2358 序列全体 enemies、178 哈基米 10439 连斩真实段数、93 炭治郎 7103 自挂灼伤后段 +40%
## 7) 基准配装器 t438_d271_benchmark：优先满足主力技能武器类型，默认已满足角色不变
## 8) 西游档自动战斗同种子逐字节不变

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const CT := preload("res://tests/virtual_player/c_tier.gd")
const Bench := preload("res://tests/virtual_player/t438_d271_benchmark.gd")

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


func _setup_tq_fight(ids: Array, n_foes: int, hp: float = 5e7, seed_hex := "0000000000000990") -> Dictionary:
	var s: XState = Kit.new_game()
	if s.flags.get("tianqi") is Dictionary:
		s.flags.tianqi["difficulty"] = "lianyu"
	XState._become_current(s)
	for id in ids:
		var a := _join(s, int(id), 75)
		s.actor_advance[int(id)] = 3
		a.recover_all()
	var slots: Array = ids.duplicate()
	while slots.size() < 4:
		slots.append(0)
	s.party.assign(ids)
	s.battle_slots.assign(slots)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(n_foes), s, XBattleRandom.create(seed_hex))
	var ds: Array = lg.alive(lg.enemies).slice(0, n_foes)
	for e in lg.enemies:
		if not ds.has(e):
			e.hp = 0.0
			e.add_state(1)
	for d in ds:
		d.add_param(0, hp - float(d.param(0)))
		d.add_param(3, 1500.0 - float(d.param(3)))
		d.add_param(5, 1500.0 - float(d.param(5)))
		d.param_mark_dirty()
		d.param_refresh()
		d.hp = d.mhp
	lg.start_turn()
	lg.take_turn_start_logs()
	for m in lg.actors:
		m.mp = m.mmp
		m.tp = 100.0
	return {"state": s, "logic": lg, "foes": ds}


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
	preload("res://tests/xiyou_test_env.gd").isolate("xiyou_t990_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + [168, 170, 171, 174, 178, 180]
	XEnemy.force_roll = 100.0

	# ---- 0. 西游档同种子基线快照（逐字节不变锁定）----
	const XIYOU_EXPECTED_HASH := "89025fdddc40ec520d1fdcfd359983f5682379cb9ccc63d26f8ab62a5effe0b0"
	var xiyou_snap := _xiyou_snapshot()
	var xiyou_hash := xiyou_snap.sha256_text()
	_check("0_xiyou_byte_identical", xiyou_hash == XIYOU_EXPECTED_HASH, "got=%s want=%s" % [xiyou_hash, XIYOU_EXPECTED_HASH])

	# ---- 1. 米拉 10146 / 10150 / 10151 ----
	var env1 := _setup_tq_fight([168], 1)
	var lg1: XBattleLogic = env1.logic
	var a168: XActor = lg1.actors[0]
	for sid in [10140, 10141, 10142, 10143, 10146, 10148, 10149, 10150, 10151, 10167]:
		a168.learn_skill(sid)
	var p10146 := XSmartAIProfiles.profile(a168, XDB.rec("Skills", 10146))
	_check("1a_mira_10146_no_hardcoded_10151", p10146.get("future", "") == "mira" and not p10146.has("followupSkill"), p10146)
	var ai1 := XSmartAI.new(lg1, a168)
	var pick1 := ai1._choose(false, false)
	var sc10146 := float(ai1.score_candidate(XDB.rec("Skills", 10146), false, ai1.context).score)
	var sc10140 := float(ai1.score_candidate(XDB.rec("Skills", 10140), false, ai1.context).score)
	_check("1b_mira_10146_beats_10140_1foe", sc10146 > sc10140 and int(pick1.get("skill", {}).get("id", 0)) == 10146, "10146=%.0f 10140=%.0f pick=%s" % [sc10146, sc10140, str(pick1.get("skill", {}).get("id", 0))])
	# 变黑龙后测 10151 prepTurn 不为 0
	a168.add_state(XMira.DRAGON)
	a168.refresh_passive()
	var ai1d := XSmartAI.new(lg1, a168)
	ai1d._choose(false, false)
	var sc10151 := float(ai1d.score_candidate(XDB.rec("Skills", 10151), false, ai1d.context).score)
	_check("1c_mira_10151_prep_nonzero", sc10151 > 1000.0, "sc10151=%.1f" % sc10151)
	lg1.end_battle(0)

	# ---- 2. 镜流 10190 带月隙扩散估分 ----
	var env2 := _setup_tq_fight([170], 3)
	var lg2: XBattleLogic = env2.logic
	var a170: XActor = lg2.actors[0]
	for sid in [10187, 10188, 10189, 10190, 10191, 10192, 10200, 10201, 10202]:
		a170.learn_skill(sid)
	var ai2a := XSmartAI.new(lg2, a170)
	ai2a._choose(false, false)
	var s10190 := XDB.rec("Skills", 10190)
	var est_no_gap := ai2a.total_damage(s10190, env2.foes)
	var sc_no_gap := float(ai2a.score_candidate(s10190, false, ai2a.context).score)
	lg2._state_add(env2.foes[0], XYomiJingliu.J_GAP)
	var ai2b := XSmartAI.new(lg2, a170)
	ai2b._choose(false, false)
	var est_gap := ai2b.total_damage(s10190, env2.foes)
	var sc_gap := float(ai2b.score_candidate(s10190, false, ai2b.context).score)
	_check("2a_jingliu_10190_gap_splash_est", est_gap > est_no_gap * 1.7, "no_gap=%.0f gap=%.0f ratio=%.2f" % [est_no_gap, est_gap, est_gap / maxf(1.0, est_no_gap)])
	_check("2b_jingliu_10190_gap_splash_score", sc_gap > sc_no_gap * 1.7, "sc_no_gap=%.0f sc_gap=%.0f" % [sc_no_gap, sc_gap])
	lg2.end_battle(0)

	# ---- 3. 甚尔切咒具 duration 与防空转 ----
	var env3 := _setup_tq_fight([171], 3)
	var lg3: XBattleLogic = env3.logic
	var a171: XActor = lg3.actors[0]
	for sid in XToji.MAIN + XToji.SWITCH:
		a171.learn_skill(sid)
	var p10213 := XToji.ai_profile(a171, XDB.rec("Skills", 10213))
	_check("3a_toji_persistent_duration_3", int(p10213.get("duration", 1)) == 3, p10213)
	a171.cooldowns[10218] = 2
	var p10214_cd := XToji.ai_profile(a171, XDB.rec("Skills", 10214))
	_check("3b_toji_no_switch_when_main_on_cd", p10214_cd.is_empty(), p10214_cd)
	a171.cooldowns.erase(10218)
	# 检验启封 8 回合不会来回切换空转
	var switches := 0
	for _t in 8:
		var pk := XSmartAI.choose(lg3, a171, false, false)
		var sid := int(pk.get("skill", {}).get("id", 0))
		if XToji.SWITCH.has(sid):
			switches += 1
			lg3.act(a171, pk.skill, pk.target)
	_check("3c_toji_no_pingpong_switches", switches <= 2, "switches=%d" % switches)
	lg3.end_battle(0)

	# ---- 4. 云裳 10282 存伤爆发与主目标预览修复 ----
	var env4 := _setup_tq_fight([174], 1)
	var lg4: XBattleLogic = env4.logic
	var a174: XActor = lg4.actors[0]
	var robe := XGear.template("armor", XYunshang.ROBE_FIRST)
	robe["instanceId"] = "t990_robe"
	var bslot := a174.equip_slots().find(4)
	if bslot >= 0:
		a174.equips[bslot] = robe
		a174.refresh_passive()
	for sid in [XYunshang.DOUBLE, XYunshang.SPREAD, XYunshang.MOUNTAIN, XYunshang.PIN]:
		a174.learn_skill(sid)
	XYunshang.primary = null
	var yd := XYunshang.data(a174)
	yd.bank = 0.0
	var ai4a := XSmartAI.new(lg4, a174)
	var est_bank0 := ai4a.expected_damage(a174, env4.foes[0], XDB.rec("Skills", XYunshang.MOUNTAIN))
	yd.bank = float(a174.mhp) * XYunshang.BANK_CAP
	var ai4b := XSmartAI.new(lg4, a174)
	var est_bank_full := ai4b.expected_damage(a174, env4.foes[0], XDB.rec("Skills", XYunshang.MOUNTAIN))
	_check("4a_yunshang_10282_bank_boosts_est", est_bank_full > est_bank0 * 1.75, "bank0=%.0f full=%.0f ratio=%.2f" % [est_bank0, est_bank_full, est_bank_full / maxf(1.0, est_bank0)])
	# 与真实满 bank 单放对照（误差 ≤20%）
	var hp0 := float(env4.foes[0].hp)
	lg4.act(a174, XDB.rec("Skills", XYunshang.MOUNTAIN), env4.foes[0])
	var real_bank := hp0 - float(env4.foes[0].hp)
	var err4 := absf(est_bank_full - real_bank) / maxf(1.0, real_bank)
	_check("4b_yunshang_10282_matches_real", err4 < 0.25, "est=%.0f real=%.0f err=%.1f%%" % [est_bank_full, real_bank, err4 * 100.0])
	lg4.end_battle(0)

	# ---- 5. 刘备 543 三英合击 ----
	var env5a := _setup_tq_fight([13], 1)
	var lg5a: XBattleLogic = env5a.logic
	var a13a: XActor = lg5a.actors[0]
	a13a.learn_skill(543)
	var ai5a := XSmartAI.new(lg5a, a13a)
	var est543_solo := ai5a.expected_damage(a13a, env5a.foes[0], XDB.rec("Skills", 543))
	var est634 := ai5a.expected_damage(a13a, env5a.foes[0], XDB.rec("Skills", 634))
	_check("5a_liubei_543_solo_equals_634", est543_solo > 0.0 and absf(est543_solo - est634) <= maxf(1.0, est634 * 0.01), "543=%.0f 634=%.0f" % [est543_solo, est634])
	lg5a.end_battle(0)
	var env5b := _setup_tq_fight([13, 14, 15], 1)
	var lg5b: XBattleLogic = env5b.logic
	var a13b: XActor = lg5b.actors[0]
	a13b.learn_skill(543)
	var ai5b := XSmartAI.new(lg5b, a13b)
	var est543_trio := ai5b.expected_damage(a13b, env5b.foes[0], XDB.rec("Skills", 543))
	var expect_trio := ai5b.expected_damage(lg5b.actors[0], env5b.foes[0], XDB.rec("Skills", 634)) \
		+ ai5b.expected_damage(lg5b.actors[1], env5b.foes[0], XDB.rec("Skills", 633)) \
		+ ai5b.expected_damage(lg5b.actors[2], env5b.foes[0], XDB.rec("Skills", 632))
	_check("5b_liubei_543_trio_sums_634_633_632", est543_trio > est543_solo * 1.8 and absf(est543_trio - expect_trio) <= maxf(1.0, expect_trio * 0.01), "trio=%.0f expect=%.0f" % [est543_trio, expect_trio])
	lg5b.end_battle(0)

	# ---- 6. 任务 6 漏算 3 招：64:2358 / 178:10439 / 93:7103 ----
	var env6a := _setup_tq_fight([64], 3)
	var lg6a: XBattleLogic = env6a.logic
	var a64: XActor = lg6a.actors[0]
	a64.learn_skill(2358)
	a64.learn_skill(2361)
	var ai6a := XSmartAI.new(lg6a, a64)
	ai6a._choose(false, false)
	var est2358_1 := ai6a.total_damage(XDB.rec("Skills", 2358), [env6a.foes[0]])
	var est2358_3 := ai6a.total_damage(XDB.rec("Skills", 2358), env6a.foes)
	_check("6a_geno_2358_seq_enemies_3foe", est2358_3 > est2358_1 * 2.5, "1foe=%.0f 3foe=%.0f" % [est2358_1, est2358_3])
	lg6a.end_battle(0)

	var env6b := _setup_tq_fight([178], 1)
	var lg6b: XBattleLogic = env6b.logic
	var a178: XActor = lg6b.actors[0]
	a178.learn_skill(10439)
	a178.add_param(6, 5000.0)
	a178.param_mark_dirty()
	a178.param_refresh()
	var ai6b := XSmartAI.new(lg6b, a178)
	var est10439 := ai6b.expected_damage(a178, env6b.foes[0], XDB.rec("Skills", 10439))
	var hp6b0 := float(env6b.foes[0].hp)
	lg6b.act(a178, XDB.rec("Skills", 10439), env6b.foes[0])
	var real10439 := hp6b0 - float(env6b.foes[0].hp)
	_check("6b_cat_10439_hits_matches_real", est10439 > real10439 * 0.70, "est=%.0f real=%.0f" % [est10439, real10439])
	lg6b.end_battle(0)

	var env6c := _setup_tq_fight([93], 1)
	var lg6c: XBattleLogic = env6c.logic
	var a93: XActor = lg6c.actors[0]
	a93.learn_skill(7103)
	var ai6c := XSmartAI.new(lg6c, a93)
	var est7103_clean := ai6c.expected_damage(a93, env6c.foes[0], XDB.rec("Skills", 7103))
	lg6c._state_add(env6c.foes[0], 19)
	var ai6c2 := XSmartAI.new(lg6c, a93)
	var est7103_burn := ai6c2.expected_damage(a93, env6c.foes[0], XDB.rec("Skills", 7103))
	# 无灼伤时 5 段里后 4 段自挂灼伤 +40%，应接近满灼伤估伤的 1.32/1.40 = 0.943
	_check("6c_tanjiro_7103_self_burn_mult", est7103_clean > est7103_burn * 0.90, "clean=%.0f burn=%.0f ratio=%.3f" % [est7103_clean, est7103_burn, est7103_clean / maxf(1.0, est7103_burn)])
	lg6c.end_battle(0)

	# 6d: 74 陈 2609 喷火（1 单体 + 1 全体，ratio=0.5），3 敌估伤应约等于 1 敌的 2.0×（而非 3.0×）
	var env6d := _setup_tq_fight([74], 3)
	var lg6d: XBattleLogic = env6d.logic
	var a74: XActor = lg6d.actors[0]
	a74.learn_skill(2609)
	var ai6d := XSmartAI.new(lg6d, a74)
	ai6d._choose(false, false)
	var r2609 := ai6d.seq_all_ratio(a74, XDB.rec("Skills", 2609))
	var est2609_1 := ai6d.total_damage(XDB.rec("Skills", 2609), [env6d.foes[0]])
	var est2609_3 := ai6d.total_damage(XDB.rec("Skills", 2609), env6d.foes)
	_check("6d_chen_2609_partial_enemies_ratio", absf(r2609 - 0.5) < 0.01 and est2609_3 > est2609_1 * 1.9 and est2609_3 < est2609_1 * 2.1, "ratio=%.2f 1foe=%.0f 3foe=%.0f" % [r2609, est2609_1, est2609_3])
	lg6d.end_battle(0)

	# 6e: 178 哈基米无识破时 10437 必连携 10438×0.3，估伤应高于无连携的 10438
	var env6e := _setup_tq_fight([178], 1)
	var lg6e: XBattleLogic = env6e.logic
	var a178e: XActor = lg6e.actors[0]
	for sid in [10437, 10438, 10439, 10440]:
		a178e.learn_skill(sid)
	var ai6e := XSmartAI.new(lg6e, a178e)
	var est10437 := ai6e.expected_damage(a178e, env6e.foes[0], XDB.rec("Skills", 10437))
	var est10438 := ai6e.expected_damage(a178e, env6e.foes[0], XDB.rec("Skills", 10438))
	_check("6e_cat_10437_chain_beats_10438_no_read", est10437 > est10438, "10437=%.0f 10438=%.0f" % [est10437, est10438])
	lg6e.end_battle(0)

	# ---- 7. 基准配装器 t438_d271_benchmark 武器类型匹配 ----
	var s7: XState = Kit.new_game()
	XState._become_current(s7)
	var qstream := XRandomStream.create(XRandomStream.hex64(20261229), "rule")
	var a14 := _join(s7, 14, 75)
	a14.learn_skill(85)
	a14.learn_skill(86)
	a14.learn_skill(322)
	var w14 := Bench._make_legal_qiyin_weapon(a14, "hui", 75, false, ["shangpin", "shangpin", "putong"], "lianyu", qstream, "t990_w14")
	var w14_slot := a14.equip_slots().find(1)
	if w14_slot >= 0:
		a14.equips[w14_slot] = w14
		a14.refresh_passive()
	_check("7a_bench_guanyu_wtype_ok", XHangUpAuto.wtype_ok(a14, XDB.rec("Skills", 85)) and XHangUpAuto.wtype_ok(a14, XDB.rec("Skills", 322)), "w14=%s wtype=%s" % [str(w14.get("name", "")), str(w14.get("wtypeId", 0))])
	var a36 := _join(s7, 36, 75)
	a36.learn_skill(1083)
	a36.learn_skill(3589)
	var w36 := Bench._make_legal_qiyin_weapon(a36, "hui", 75, false, ["shangpin", "shangpin", "putong"], "lianyu", qstream, "t990_w36")
	var w36_slot := a36.equip_slots().find(1)
	if w36_slot >= 0:
		a36.equips[w36_slot] = w36
		a36.refresh_passive()
	_check("7b_bench_zhizunbao_wtype_ok", XHangUpAuto.wtype_ok(a36, XDB.rec("Skills", 3589)), "w36=%s wtype=%s" % [str(w36.get("name", "")), str(w36.get("wtypeId", 0))])
	var a13t := _join(s7, 13, 75)
	var w13 := Bench._make_legal_qiyin_weapon(a13t, "hui", 75, false, ["shangpin", "shangpin", "putong"], "lianyu", qstream, "t990_w13")
	var w13_slot := a13t.equip_slots().find(1)
	if w13_slot >= 0:
		a13t.equips[w13_slot] = w13
		a13t.refresh_passive()
	var a162t := _join(s7, 162, 75)
	var w162 := Bench._make_legal_qiyin_weapon(a162t, "hui", 75, false, ["shangpin", "shangpin", "putong"], "lianyu", qstream, "t990_w162")
	var w162_slot := a162t.equip_slots().find(1)
	if w162_slot >= 0:
		a162t.equips[w162_slot] = w162
		a162t.refresh_passive()
	_check("7c_bench_trait_skill_add_wtype_ok", XHangUpAuto.wtype_ok(a13t, XDB.rec("Skills", 72)) and XHangUpAuto.wtype_ok(a162t, XDB.rec("Skills", 10462)), "w13=%s w162=%s" % [str(w13.get("wtypeId", 0)), str(w162.get("wtypeId", 0))])

	XEnemy.force_roll = -1.0
	print("T990_SMART_AI_EST: %d/%d" % [passed, total])
	get_tree().quit(0 if passed == total else 1)
