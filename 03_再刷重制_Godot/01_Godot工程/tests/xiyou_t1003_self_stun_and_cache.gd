extends Node
## 【小A·T1003·未经审查】吕布 164／惠惠 10008 与 10006/10007／南宫恨 6039 自晕与耗魔代价、选招追击缓存与 P3-2/P3-3 专项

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


func _setup_tq(aid: int, n_foes: int, seed_n: int, skills: Array, learn_all_cls := false, foe_hp := 5e7) -> Dictionary:
	var s: XState = Kit.new_game()
	if s.flags.get("tianqi") is Dictionary:
		s.flags.tianqi["difficulty"] = "lianyu"
	XState._become_current(s)
	var a := _join(s, aid, 75)
	s.actor_advance[aid] = 3
	if learn_all_cls:
		var cid := int(XDB.rec("Actors", aid).get("classId", 1))
		for l in XDB.rec("Classes", cid).get("learnings", []):
			if int(l.get("level", 1)) <= 75:
				a.learn_skill(int(l.get("skillId", 0)))
	for sid in skills:
		a.learn_skill(int(sid))
	var qstream := XRandomStream.create(XRandomStream.hex64(20261230 + aid), "rule")
	var w := Bench._make_legal_qiyin_weapon(a, "hui", 75, false, ["shangpin", "shangpin", "putong"], "lianyu", qstream, "t1003_w_%d" % aid)
	var ws := a.equip_slots().find(1)
	if ws >= 0 and not w.is_empty():
		a.equips[ws] = w
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	s.party.assign([aid])
	s.battle_slots.assign([aid, 0, 0, 0])
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(n_foes), s, XBattleRandom.create("%016x" % seed_n))
	var ds: Array = lg.alive(lg.enemies).slice(0, n_foes)
	for e in lg.enemies:
		if not ds.has(e):
			e.hp = 0.0
			e.add_state(1)
	for d in ds:
		d.add_param(0, foe_hp - float(d.param(0)))
		d.add_param(3, 1500.0 - float(d.param(3)))
		d.add_param(5, 1500.0 - float(d.param(5)))
		d.param_mark_dirty()
		d.param_refresh()
		d.hp = d.mhp
	lg.start_turn()
	lg.take_turn_start_logs()
	a.mp = a.mmp
	a.tp = 100.0
	return {"state": s, "logic": lg, "actor": a, "foes": ds}


func _drain_ce(lg: XBattleLogic) -> void:
	for _guard in 8:
		if XBattleCommonEvent.reserved(lg) <= 0:
			break
		lg.troop_events()


func _verify_stun_1turn(lg: XBattleLogic, a: XActor, sid: int, st_id: int, foe: XBattler) -> Dictionary:
	var rec := XDB.rec("Skills", sid)
	var mp0 := float(a.mp)
	lg.act(a, rec, foe)
	_drain_ce(lg)
	var mp1 := float(a.mp)
	var t1_has: bool = a.state_ids.has(st_id) and int(a.state_turns.get(st_id, 0)) == 2 and not lg.can_move(a)
	lg.end_turn()
	lg.start_turn()
	var t2_stun: bool = a.state_ids.has(st_id) and int(a.state_turns.get(st_id, 0)) == 1 and not lg.can_move(a)
	var t2_logs: Array = lg.act(a, a.attack_skill(), foe)
	var t2_skip: bool = t2_logs.any(func(x): return x is Dictionary and str(x.get("type", "")) == "skip")
	lg.end_turn()
	lg.start_turn()
	var t3_free: bool = not a.state_ids.has(st_id) and lg.can_move(a)
	return {"mp0": mp0, "mp1": mp1, "t1": t1_has, "t2_stun": t2_stun, "t2_skip": t2_skip, "t3_free": t3_free}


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
	preload("res://tests/xiyou_test_env.gd").isolate("xiyou_t1003_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + [168, 170, 171, 174, 178, 180]
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0

	# ---- 0. 西游档逐字节不变 + 公共状态 29 未被改动 ----
	const XIYOU_EXPECTED_HASH := "89025fdddc40ec520d1fdcfd359983f5682379cb9ccc63d26f8ab62a5effe0b0"
	var xh := _xiyou_snapshot().sha256_text()
	_check("0a_xiyou_byte_identical", xh == XIYOU_EXPECTED_HASH, "got=%s" % xh)
	var st29 := XDB.rec("States", 29)
	_check("0b_state29_untouched", int(st29.get("maxTurns", 0)) == 1 and int(st29.get("autoRemovalTiming", 0)) == 2, st29)

	# ---- 2. 吕布 6:164 没学 512 下回合真的不能动；学了 512 免疫照旧；AI 自晕代价 ----
	var env_lb0 := _setup_tq(6, 1, 100301, [164])
	var lg_lb0: XBattleLogic = env_lb0.logic
	var a_lb0: XActor = env_lb0.actor
	a_lb0.forget_skill(512)
	a_lb0.refresh_passive()
	var ai_lb0 := XSmartAI.new(lg_lb0, a_lb0)
	ai_lb0._choose(false, false)
	var stun_lb0 := ai_lb0._self_stun_turns(a_lb0, XDB.rec("Skills", 164))
	var sc_lb0 := float(ai_lb0.score_candidate(XDB.rec("Skills", 164), false, ai_lb0.context).score)
	var res_lb0 := _verify_stun_1turn(lg_lb0, a_lb0, 164, 30, env_lb0.foes[0])
	_check("2a_lubu_164_no512_stuns_next_turn", res_lb0.t1 and res_lb0.t2_stun and res_lb0.t2_skip and res_lb0.t3_free, res_lb0)
	lg_lb0.end_battle(0)

	var env_lb1 := _setup_tq(6, 1, 100302, [164, 512])
	var lg_lb1: XBattleLogic = env_lb1.logic
	var a_lb1: XActor = env_lb1.actor
	var ai_lb1 := XSmartAI.new(lg_lb1, a_lb1)
	ai_lb1._choose(false, false)
	var stun_lb1 := ai_lb1._self_stun_turns(a_lb1, XDB.rec("Skills", 164))
	var sc_lb1 := float(ai_lb1.score_candidate(XDB.rec("Skills", 164), false, ai_lb1.context).score)
	lg_lb1.act(a_lb1, XDB.rec("Skills", 164), env_lb1.foes[0])
	var imm_ok: bool = not a_lb1.state_ids.has(30) and lg_lb1.can_move(a_lb1)
	lg_lb1.end_turn()
	lg_lb1.start_turn()
	var t2_free_lb1: bool = lg_lb1.can_move(a_lb1)
	_check("2b_lubu_164_with512_immune", imm_ok and t2_free_lb1, [imm_ok, t2_free_lb1])
	_check("2c_lubu_164_ai_self_stun_cost", stun_lb0 == 1 and stun_lb1 == 0 and sc_lb0 < sc_lb1 * 0.6, [stun_lb0, stun_lb1, sc_lb0, sc_lb1])
	lg_lb1.end_battle(0)

	# ---- 3. 惠惠 153:10008 放完魔法归零＋下回合不能动（即便强行学 5746 也不带回旧 1% 条件）＋ AI 自晕代价 ----
	var env_hh8 := _setup_tq(153, 1, 100303, [10001, 10002, 10006, 10008, 5746])
	var lg_hh8: XBattleLogic = env_hh8.logic
	var a_hh8: XActor = env_hh8.actor
	var ai_hh8 := XSmartAI.new(lg_hh8, a_hh8)
	ai_hh8._choose(false, false)
	var stun_hh8 := ai_hh8._self_stun_turns(a_hh8, XDB.rec("Skills", 10008))
	var sc_hh8 := float(ai_hh8.score_candidate(XDB.rec("Skills", 10008), false, ai_hh8.context).score)
	var res_hh8 := _verify_stun_1turn(lg_hh8, a_hh8, 10008, 10896, env_hh8.foes[0])
	_check("3a_megumin_10008_mp_zero_and_stun_1turn", res_hh8.mp0 > 0.0 and is_zero_approx(res_hh8.mp1) and res_hh8.t1 and res_hh8.t2_stun and res_hh8.t2_skip and res_hh8.t3_free, res_hh8)
	lg_hh8.end_battle(0)

	var env_hh8_low := _setup_tq(153, 1, 100304, [10001, 10002, 10006, 10008], false, 100.0)
	var lg_hh8_low: XBattleLogic = env_hh8_low.logic
	var ai_hh8_low := XSmartAI.new(lg_hh8_low, env_hh8_low.actor)
	ai_hh8_low._choose(false, false)
	var sc_hh8_low := float(ai_hh8_low.score_candidate(XDB.rec("Skills", 10008), false, ai_hh8_low.context).score)
	_check("3b_megumin_10008_ai_cost", stun_hh8 == 1 and sc_hh8 > 0.0 and sc_hh8_low > sc_hh8 * 1.8, [stun_hh8, sc_hh8, sc_hh8_low])
	lg_hh8_low.end_battle(0)

	# ---- 4. 全库同类顺修：惠惠 10006（1 回合）、惠惠 10007（2 回合）、南宫恨 6039（1 回合＋免死） ----
	var env_hh6 := _setup_tq(153, 1, 100305, [10001, 10002, 10006])
	var lg_hh6: XBattleLogic = env_hh6.logic
	var ai_hh6 := XSmartAI.new(lg_hh6, env_hh6.actor)
	var stun_hh6 := ai_hh6._self_stun_turns(env_hh6.actor, XDB.rec("Skills", 10006))
	var res_hh6 := _verify_stun_1turn(lg_hh6, env_hh6.actor, 10006, 10896, env_hh6.foes[0])
	_check("4a_megumin_10006_mp_zero_and_stun_1turn", stun_hh6 == 1 and res_hh6.mp0 > 0.0 and is_zero_approx(res_hh6.mp1) and res_hh6.t1 and res_hh6.t2_stun and res_hh6.t2_skip and res_hh6.t3_free, [stun_hh6, res_hh6])
	lg_hh6.end_battle(0)

	var env_hh7 := _setup_tq(153, 1, 100306, [10001, 10002, 10007])
	var lg_hh7: XBattleLogic = env_hh7.logic
	var a_hh7: XActor = env_hh7.actor
	var ai_hh7 := XSmartAI.new(lg_hh7, a_hh7)
	var stun_hh7 := ai_hh7._self_stun_turns(a_hh7, XDB.rec("Skills", 10007))
	lg_hh7.act(a_hh7, XDB.rec("Skills", 10007), env_hh7.foes[0])
	var hh7_mp0: bool = is_zero_approx(float(a_hh7.mp))
	var hh7_t1: bool = a_hh7.state_ids.has(10826) and not lg_hh7.can_move(a_hh7)
	lg_hh7.end_turn()
	lg_hh7.start_turn()
	var hh7_t2_skip: bool = lg_hh7.act(a_hh7, a_hh7.attack_skill(), env_hh7.foes[0]).any(func(x): return x is Dictionary and str(x.get("type", "")) == "skip")
	lg_hh7.end_turn()
	lg_hh7.start_turn()
	var hh7_t3_skip: bool = lg_hh7.act(a_hh7, a_hh7.attack_skill(), env_hh7.foes[0]).any(func(x): return x is Dictionary and str(x.get("type", "")) == "skip")
	lg_hh7.end_turn()
	lg_hh7.start_turn()
	var hh7_t4_free: bool = not a_hh7.state_ids.has(10826) and lg_hh7.can_move(a_hh7)
	_check("4b_megumin_10007_mp_zero_and_stun_2turns", stun_hh7 == 2 and hh7_mp0 and hh7_t1 and hh7_t2_skip and hh7_t3_skip and hh7_t4_free, [stun_hh7, hh7_mp0, hh7_t1, hh7_t2_skip, hh7_t3_skip, hh7_t4_free])
	lg_hh7.end_battle(0)

	var env_ng := _setup_tq(122, 1, 100307, [6039])
	var lg_ng: XBattleLogic = env_ng.logic
	var a_ng: XActor = env_ng.actor
	var ai_ng := XSmartAI.new(lg_ng, a_ng)
	var stun_ng := ai_ng._self_stun_turns(a_ng, XDB.rec("Skills", 6039))
	var res_ng := _verify_stun_1turn(lg_ng, a_ng, 6039, 1833, env_ng.foes[0])
	_check("4c_nangong_6039_stun_1turn", stun_ng == 1 and res_ng.t1 and res_ng.t2_stun and res_ng.t2_skip and res_ng.t3_free, [stun_ng, res_ng])
	lg_ng.end_battle(0)

	# ---- 5. 选招缓存命中与逐位一致（25 号四敌）----
	var env25 := _setup_tq(25, 4, 100325, [224, 225, 226, 227, 228, 329, 545, 729, 1770, 5134, 5139], true)
	var lg25: XBattleLogic = env25.logic
	var a25: XActor = env25.actor
	var ai25 := XSmartAI.new(lg25, a25)
	var pk25_a := ai25._choose(false, false)
	var cache_size := ai25._tq_extra_cache.size()
	var follow_size := ai25._tq_follow_cache.size()
	# 验证同一组参数清空缓存再算与带缓存完全一致
	var sc228_cached := float(ai25.score_candidate(XDB.rec("Skills", 228), false, ai25.context).score)
	ai25._tq_extra_cache.clear()
	ai25._tq_follow_cache.clear()
	var sc228_fresh := float(ai25.score_candidate(XDB.rec("Skills", 228), false, ai25.context).score)
	_check("5_follow_cache_hit_and_exact", cache_size >= 8 and follow_size >= 2 and sc228_cached == sc228_fresh and int(pk25_a.get("skill", {}).get("id", 0)) > 0, [cache_size, follow_size, sc228_cached, sc228_fresh])
	lg25.end_battle(0)

	# ---- 6a. P3-2 断言：全体（18:689→814）与随机（69:2415→2420）追击合并总伤再折分，主招已打死时不重复拿击杀分 ----
	var env_p32a := _setup_tq(18, 2, 100361, [689, 814], false, 100.0)
	var lg_p32a: XBattleLogic = env_p32a.logic
	var a_p32a: XActor = env_p32a.actor
	var ai_p32a := XSmartAI.new(lg_p32a, a_p32a)
	ai_p32a._choose(false, false)
	var r689 := XDB.rec("Skills", 689)
	var ex689 := ai_p32a._tq_extra_per_foe(r689, env_p32a.foes[0], env_p32a.foes)
	var sc689 := float(ai_p32a.score_candidate(r689, false, ai_p32a.context).score)
	var cap689 := 0.0
	for f in env_p32a.foes:
		cap689 += ai_p32a.damage_utility(f, 1e12, env_p32a.foes, ai_p32a.context) + ai_p32a.benefit(f, r689, ai_p32a.context)
	cap689 *= ai_p32a.cost_multiplier(r689, false)
	if not bool(ai_p32a.context.longFight) and XSmartAI.has_cooldown(r689):
		cap689 *= 0.94
	_check("6a1_p3_2_aoe_follow_no_double_kill_score", not ex689.is_empty() and sc689 <= cap689 + 1.0, "sc=%.1f cap=%.1f ex=%s" % [sc689, cap689, str(ex689)])
	lg_p32a.end_battle(0)

	var env_p32b := _setup_tq(69, 2, 100362, [2415, 2420], false, 100.0)
	var lg_p32b: XBattleLogic = env_p32b.logic
	var a_p32b: XActor = env_p32b.actor
	var ai_p32b := XSmartAI.new(lg_p32b, a_p32b)
	ai_p32b._choose(false, false)
	var r2415 := XDB.rec("Skills", 2415)
	var ex2415 := ai_p32b._tq_extra_per_foe(r2415, env_p32b.foes[0], env_p32b.foes)
	var sc2415 := float(ai_p32b.score_candidate(r2415, false, ai_p32b.context).score)
	var cap2415 := 0.0
	for f in env_p32b.foes:
		cap2415 += ai_p32b.damage_utility(f, 1e12, env_p32b.foes, ai_p32b.context) + ai_p32b.benefit(f, r2415, ai_p32b.context)
	cap2415 = cap2415 * 0.9 * ai_p32b.cost_multiplier(r2415, false)
	if not bool(ai_p32b.context.longFight) and XSmartAI.has_cooldown(r2415):
		cap2415 *= 0.94
	_check("6a2_p3_2_random_follow_no_double_kill_score", not ex2415.is_empty() and sc2415 <= cap2415 + 1.0, "sc=%.1f cap=%.1f ex=%s" % [sc2415, cap2415, str(ex2415)])
	lg_p32b.end_battle(0)

	# ---- 6b. P3-3 断言：血量悬殊两敌（总估伤 > 两敌总血，但单体只能打死一只、另一只存活），未清场仍照常 ÷2 摊薄 ----
	var env_p33 := _setup_tq(153, 2, 100363, [10001, 10002, 10008], false, 5e7)
	var lg_p33: XBattleLogic = env_p33.logic
	var a_p33: XActor = env_p33.actor
	var r10008 := XDB.rec("Skills", 10008)
	var ai_p33 := XSmartAI.new(lg_p33, a_p33)
	ai_p33._choose(false, false)
	var single_est := ai_p33.expected_damage(a_p33, env_p33.foes[0], r10008)
	var f0: XBattler = env_p33.foes[0]
	var f1: XBattler = env_p33.foes[1]
	f0.hp = 100.0
	f1.hp = maxf(200.0, floorf(single_est * 0.5))
	var fixed_ctx := {"friends": lg_p33.actors, "foes": env_p33.foes, "urgent": false, "longFight": true, "damageScale": single_est, "noSetup": true}
	var sum_exceeds_hp: bool = ai_p33.total_damage(r10008, env_p33.foes) >= float(f0.hp) + float(f1.hp)
	var sc_uneven := float(ai_p33.score_candidate(r10008, false, fixed_ctx).score)
	var undiluted_best := maxf(ai_p33.damage_utility(f0, single_est, env_p33.foes, fixed_ctx), ai_p33.damage_utility(f1, single_est, env_p33.foes, fixed_ctx)) * ai_p33.cost_multiplier(r10008, false)
	_check("6b_p3_3_uneven_foes_not_treated_as_clear", sum_exceeds_hp and undiluted_best > 0.0 and absf(sc_uneven - undiluted_best * 0.5) <= 1.0, "single=%.0f f1_hp=%.0f sum_ge=%s sc=%.1f undil=%.1f" % [single_est, float(f1.hp), str(sum_exceeds_hp), sc_uneven, undiluted_best])
	lg_p33.end_battle(0)

	# ---- 7. 复核补修断言：P2-2（鼬 7481/7482 血不足 20% 禁放且 AI 不选，满血只扣一次 20%）、P3-8（10456 消耗栏 2%）、P3-7（10008/10006 与状态 10896 统一「眩晕」） ----
	var env91 := _setup_tq(91, 2, 100391, [7481, 7482, 7471], false, 5e7)
	var lg91: XBattleLogic = env91.logic
	var a91: XActor = env91.actor
	var r7481 := XDB.rec("Skills", 7481)
	var r7482 := XDB.rec("Skills", 7482)
	var hp_cost_81 := XBattleLogic.skill_hp_cost(a91, r7481)
	var hp_cost_71 := XBattleLogic.skill_hp_cost(a91, XDB.rec("Skills", 7471))
	a91.hp = float(hp_cost_81)  # 刚好等于 20% 上限（不足以留 1 点）
	var ai91_eq := XSmartAI.new(lg91, a91)
	var eq_blocked: bool = not lg91.can_use(a91, r7481) and not lg91.can_use(a91, r7482) and not ai91_eq.legal(r7481, false) and not ai91_eq.legal(r7482, false)
	var eq_pick_id := int(XSmartAI.choose(lg91, a91, false, false).get("skill", {}).get("id", 0))
	a91.hp = maxf(1.0, floorf(float(a91.mhp) * 0.15))  # 15% 残血
	var low_blocked: bool = not lg91.can_use(a91, r7481) and not lg91.can_use(a91, r7482)
	var low_pick_id := int(XSmartAI.choose(lg91, a91, false, false).get("skill", {}).get("id", 0))
	a91.hp = float(a91.mhp)
	var ai91_full := XSmartAI.new(lg91, a91)
	ai91_full._choose(false, false)
	var sc91_full := float(ai91_full.score_candidate(r7482, false, ai91_full.context).score)
	a91.hp = floorf(float(a91.mhp) * 0.30)
	var ai91_30 := XSmartAI.new(lg91, a91)
	ai91_30._choose(false, false)
	var sc91_30 := float(ai91_30.score_candidate(r7482, false, ai91_30.context).score)
	a91.hp = float(a91.mhp)
	a91.mp = float(a91.mmp)
	var hp_before := float(a91.hp)
	lg91.act(a91, r7482, env91.foes[0])
	_drain_ce(lg91)
	var hp_spent := hp_before - float(a91.hp)
	_check("7a_itachi_7481_7482_hp_cost_guard_and_ai",
		hp_cost_81 > 0 and hp_cost_71 == 0 and eq_blocked and low_blocked
		and eq_pick_id != 7481 and eq_pick_id != 7482 and low_pick_id != 7481 and low_pick_id != 7482
		and sc91_full > 0.0 and sc91_30 < sc91_full
		and absf(hp_spent - float(hp_cost_81)) <= 1.0 and a91.is_alive(),
		{"c81": hp_cost_81, "c71": hp_cost_71, "eq_blk": eq_blocked, "low_blk": low_blocked, "eq_pk": eq_pick_id, "low_pk": low_pick_id, "sc_full": sc91_full, "sc_30": sc91_30, "spent": hp_spent})
	lg91.end_battle(0)

	var env_ui := _setup_tq(162, 1, 100392, [10456])
	var old_ca = XHelpCard.cost_actor
	var old_sa = XHelpCard.scene_actor
	XHelpCard.cost_actor = null
	XHelpCard.scene_actor = null
	var card_secs := func(sid: int) -> String:
		var rec := XDB.rec("Skills", sid)
		return JSON.stringify(XHelpCard.skin_card_data(XHelpCard.content(rec, "skill", false, 300.0), rec, null).get("sections", []))
	var c10456: String = card_secs.call(10456)
	var c10006: String = card_secs.call(10006)
	var c10008: String = card_secs.call(10008)
	var c7481: String = card_secs.call(7481)
	XHelpCard.cost_actor = old_ca
	XHelpCard.scene_actor = old_sa
	var st10896_name := str(XDB.rec("States", 10896).get("name", ""))
	_check("7b_p3_8_10456_cost_2pct", c10456.contains("2%") and not c10456.contains("2.5%"), c10456)
	_check("7c_p3_7_10008_10006_state10896_unified_stun",
		st10896_name.contains("眩晕") and not st10896_name.contains("趴下")
		and c10008.contains("自身眩晕 1 回合") and c10006.contains("自身眩晕 1 回合") and not c10006.contains("趴下")
		and c7481.count("生命 20%") == 1,
		{"st": st10896_name, "c10006": c10006, "c10008": c10008, "c7481": c7481})
	(env_ui.logic as XBattleLogic).end_battle(0)

	XEnemy.force_roll = -1.0
	print("TEST_RESULT=%s" % JSON.stringify({"name": "xiyou_t1003_self_stun_and_cache", "passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
