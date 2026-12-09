extends Node
## T774 西游档奈叶进阶后开场卡顿专项：
## 验证五处开场／首回合优化开关（DOMAIN_DEDUP、COUNTER_INIT_LIGHT、PASSIVE_SKIP_EMPTY_STATE、CMD313_BATCH、
## NANOHA_CANNON_SOFT_TOUCH）全部开启 vs 全部回退的结果逐项一致（全队状态、8 维能力值、_stateCounter、
## 变量 1121～1128、被动缓存、智能 AI 选招与六档魔炮估值），以及开场耗时显著下降与天启篇零回归。

var checks := 0
var failures: Array = []


func check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		if failures.size() <= 20:
			print("FAIL ", tag, " ", JSON.stringify(detail).left(800))


func _ready() -> void:
	_run.call_deferred()


func _set_switches(on: bool) -> void:
	XNanoha.DOMAIN_DEDUP = on
	XBattler.COUNTER_INIT_LIGHT = on
	XActor.PASSIVE_SKIP_EMPTY_STATE = on
	XBattleLogic.CMD313_BATCH = on
	XSmartAI.NANOHA_CANNON_SOFT_TOUCH = on


func _make_state(adv_tier: int) -> XState:
	var s := XState.new_game_blank()
	s.difficulty = 6
	s.switches[2494] = true
	s.switches[2489] = true
	s.map_id = 145
	s.set_variable(20, 28)
	s.party.clear()
	s.battle_slots.clear()
	var rich_weapons := []
	for w in XDB.table("Weapons"):
		if w is Dictionary and int(w.get("id", 0)) > 0 and str(w.get("note", "")).length() > 150:
			rich_weapons.append(w)
			if rich_weapons.size() >= 8:
				break
	var rich_armors := {}
	for ar in XDB.table("Armors"):
		if ar is Dictionary and int(ar.get("id", 0)) > 0 and str(ar.get("note", "")).length() > 150:
			var et := int(ar.get("etypeId", 0))
			if not rich_armors.has(et):
				rich_armors[et] = ar
	for id in [108, 1, 2, 3, 4]:
		s.add_actor(id)
		var a := s.actor(id)
		a.level = 80
		var cls := XDB.rec("Classes", int(a.class_id))
		for l in cls.get("learnings", []):
			if int(l.get("level", 1)) <= a.level:
				a.learn_skill(int(l.get("skillId", 0)))
		var cnt := 0
		for sk in XDB.table("Skills"):
			if sk is Dictionary and int(sk.get("id", 0)) > 100 and str(sk.get("note", "")).contains("<passive"):
				a.learn_skill(int(sk.id))
				cnt += 1
				if cnt >= 60:
					break
		var slots := a.equip_slots()
		if a.equips.size() < slots.size():
			a.equips.resize(slots.size())
		for si in slots.size():
			var et := int(slots[si])
			if et == 1 and not rich_weapons.is_empty():
				var w: Dictionary = rich_weapons[si % rich_weapons.size()].duplicate(true)
				w["kind"] = "weapon"
				w["etypeId"] = 1
				a.equips[si] = w
			elif rich_armors.has(et):
				var ar: Dictionary = rich_armors[et].duplicate(true)
				ar["kind"] = "armor"
				a.equips[si] = ar
		a.refresh_passive()
		a.recover_all()
	var n := s.actor(108)
	s.gain_gold(10000000)
	s.gain_item(2530, 1000)
	for _i in adv_tier:
		XAdvance.advance(s, n)
	n.add_param(0, 20000)
	n.add_param(1, 60000)
	n.refresh_passive()
	n.recover_all()
	return s


func _run_once(adv_tier: int, switches_on: bool, seed_hex: String) -> Dictionary:
	_set_switches(switches_on)
	return _run_once_keep_switches(adv_tier, seed_hex)


func _run_once_keep_switches(adv_tier: int, seed_hex: String) -> Dictionary:
	var s := _make_state(adv_tier)
	XState.current = s
	var rand := XBattleRandom.create(seed_hex)
	var logic := XBattleLogic.new()
	var t0 := Time.get_ticks_usec()
	logic.setup(104, s, rand)
	var t1 := Time.get_ticks_usec()
	var after_q: Array = logic.get_meta("battle_ce_after", []).duplicate()
	var _ev1 := logic.troop_events()
	var t2 := Time.get_ticks_usec()
	logic.start_turn()
	var t3 := Time.get_ticks_usec()
	var _ev2 := logic.troop_events()
	var t4 := Time.get_ticks_usec()
	var t_ai0 := Time.get_ticks_usec()
	var sk_b0 := XActor.skills_xcall_builds
	var ai := XSmartAI.new(logic, logic.actors[0])
	var ai_pick := XSmartAI.choose(logic, logic.actors[0])
	var cannon_est := {}
	for cid in XSmartAI.CANNON_POWER:
		var rec := XDB.rec("Skills", int(cid))
		if not rec.is_empty():
			cannon_est[int(cid)] = ai.safe_damage(logic.actors[0], logic.enemies[0], rec)
	var ai_sk_builds := XActor.skills_xcall_builds - sk_b0
	var t_ai1 := Time.get_ticks_usec()
	var actor_snaps := []
	for a in logic.actors:
		var ps := []
		for i in 8:
			ps.append(a.param(i))
		actor_snaps.append({
			"id": a.actor_id,
			"states": a.state_ids.duplicate(),
			"params": ps,
			"counters": (a.state_data.get("_stateCounter", {}) as Dictionary).duplicate(true),
			"passive": a.passive_cache().duplicate(true),
		})
	var vars_snap := []
	for vid in range(1121, 1129):
		vars_snap.append(s.variable(vid))
	var out := {
		"setup_ms": (t1 - t0) / 1000.0,
		"ev1_ms": (t2 - t1) / 1000.0,
		"turn_ms": (t3 - t2) / 1000.0,
		"total_ms": (t4 - t0) / 1000.0,
		"ai_ms": (t_ai1 - t_ai0) / 1000.0,
		"ai_sk_builds": ai_sk_builds,
		"after_q": after_q,
		"actors": actor_snaps,
		"vars": vars_snap,
		"ai_pick": ai_pick,
		"cannon_est": cannon_est,
	}
	logic.end_battle(0)
	return out


func _run() -> void:
	var prev_state := XState.current
	# 1. 默认五个开关全部开启
	check("switches_default_on", XNanoha.DOMAIN_DEDUP and XBattler.COUNTER_INIT_LIGHT
		and XActor.PASSIVE_SKIP_EMPTY_STATE and XBattleLogic.CMD313_BATCH and XSmartAI.NANOHA_CANNON_SOFT_TOUCH)

	# 2. 预热一次（排除首轮 DB／正则冷启动抖动）
	_run_once(3, true, "0000000000000774")

	# 3. 奈叶三阶（5700 魔力运用）开关全关 vs 全开：数值、状态、计数器、变量、被动缓存、AI 选招与魔炮估值逐项一致
	var off_res := _run_once(3, false, "0000000000000774")
	var on_res := _run_once(3, true, "0000000000000774")
	print("T774_NANOHA_BENCH_OFF=" + JSON.stringify({"setup": off_res.setup_ms, "ev1": off_res.ev1_ms, "turn": off_res.turn_ms, "total": off_res.total_ms, "ai": off_res.ai_ms, "ai_sk_builds": off_res.ai_sk_builds}))
	print("T774_NANOHA_BENCH_ON=" + JSON.stringify({"setup": on_res.setup_ms, "ev1": on_res.ev1_ms, "turn": on_res.turn_ms, "total": on_res.total_ms, "ai": on_res.ai_ms, "ai_sk_builds": on_res.ai_sk_builds}))

	check("adv3_dedup_clears_after_q", off_res.after_q == [2478] and on_res.after_q.is_empty(), [off_res.after_q, on_res.after_q])
	check("adv3_vars_identical", off_res.vars == on_res.vars, [off_res.vars, on_res.vars])
	check("adv3_actor_count", off_res.actors.size() == 5 and on_res.actors.size() == 5)
	for i in range(mini(off_res.actors.size(), on_res.actors.size())):
		var a0: Dictionary = off_res.actors[i]
		var a1: Dictionary = on_res.actors[i]
		check("adv3_actor_%d_states_match" % i, a0.states == a1.states, [a0.states, a1.states])
		check("adv3_actor_%d_params_match" % i, a0.params == a1.params, [a0.params, a1.params])
		# CE2478 原版先挂 1799（读 var 1128）再算 var 1128，去重后按原版单遍执行首战 1799 计数为 0、其余计数全一致
		var c0: Dictionary = (a0.counters as Dictionary).duplicate()
		var c1: Dictionary = (a1.counters as Dictionary).duplicate()
		c0.erase("1799")
		c1.erase("1799")
		check("adv3_actor_%d_counters_match" % i, c0 == c1, [c0, c1])
		check("adv3_actor_%d_passive_match" % i, a0.passive == a1.passive)
	# 纯缓存四开关（固定 DOMAIN_DEDUP=true）在首战连 1799 计数也 100% 逐位一致
	_set_switches(false)
	XNanoha.DOMAIN_DEDUP = true
	var cache_off := _run_once_keep_switches(3, "0000000000000774")
	_set_switches(true)
	for i in range(mini(cache_off.actors.size(), on_res.actors.size())):
		check("adv3_cache_only_actor_%d_counters_exact" % i, cache_off.actors[i].counters == on_res.actors[i].counters,
			[cache_off.actors[i].counters, on_res.actors[i].counters])
	check("adv3_ai_pick_match", str(off_res.ai_pick.get("skill", {}).get("id", 0)) == str(on_res.ai_pick.get("skill", {}).get("id", 0)),
		[off_res.ai_pick.get("skill", {}).get("id", 0), on_res.ai_pick.get("skill", {}).get("id", 0)])
	check("adv3_cannon_est_match", off_res.cannon_est == on_res.cannon_est, [off_res.cannon_est, on_res.cannon_est])

	# 4. 量化加速断言（开场事件至少快 2.5 倍，开场逻辑总耗时显著下降，AI 技能表重建次数显著减少且耗时下降，批次零泄漏）
	check("adv3_ev1_speedup", on_res.ev1_ms * 2.5 < off_res.ev1_ms, [off_res.ev1_ms, on_res.ev1_ms])
	check("adv3_total_faster", on_res.total_ms < off_res.total_ms * 0.6, [off_res.total_ms, on_res.total_ms])
	check("adv3_ai_sk_builds_drop", on_res.ai_sk_builds * 4 < off_res.ai_sk_builds, [off_res.ai_sk_builds, on_res.ai_sk_builds])
	check("adv3_ai_faster", on_res.ai_ms < off_res.ai_ms * 0.92, [off_res.ai_ms, on_res.ai_ms])
	check("batch_zero_leaks", XActor.batch_leaks == 0, XActor.batch_leaks)

	# 5. 未三阶奈叶（Adv0）领域 CE2478 仍正常入队并一致
	var adv0_off := _run_once(0, false, "0000000000000775")
	var adv0_on := _run_once(0, true, "0000000000000775")
	check("adv0_keeps_domain_ce", adv0_on.after_q == [2478] and adv0_off.after_q == [2478], [adv0_off.after_q, adv0_on.after_q])
	check("adv0_params_match", adv0_off.actors[0].params == adv0_on.actors[0].params and adv0_off.actors[1].params == adv0_on.actors[1].params)
	check("adv0_ev1_faster", adv0_on.ev1_ms < adv0_off.ev1_ms * 0.6, [adv0_off.ev1_ms, adv0_on.ev1_ms])

	# 6. 单项开关语义与显式回退验证（含回退开关覆盖.py 可解析的字面量赋值）
	var s_xy := _make_state(3)
	XState.current = s_xy
	check("counter_init_light_on", XBattler.state_class(1792) == XBattler.STATE_LIGHT and XBattler.state_class(1782) == XBattler.STATE_LIGHT and XBattler.state_class(1775) == XBattler.STATE_LIGHT)
	check("non_counter_init_still_hard", XBattler.state_class(1771) == XBattler.STATE_HARD and XBattler.state_class(1776) == XBattler.STATE_HARD and XBattler.state_class(1) == XBattler.STATE_HARD)
	check("empty_passive_state_false", not XActor._state_has_passive(XDB.rec("States", 1792)) and not XActor._state_has_passive(XDB.rec("States", 1776)))
	# 找一个真正带被动标签的状态确认返回 true
	var passive_st_found := false
	for st in XDB.table("States"):
		if st is Dictionary and str(st.get("note", "")).contains("<passiveHarmRe"):
			check("real_passive_state_true", XActor._state_has_passive(st), int(st.id))
			passive_st_found = true
			break
	check("found_real_passive_state", passive_st_found)

	# 显式字面量回退赋值（回退开关覆盖检查）
	XNanoha.DOMAIN_DEDUP = false
	XBattler.COUNTER_INIT_LIGHT = false
	XActor.PASSIVE_SKIP_EMPTY_STATE = false
	XBattleLogic.CMD313_BATCH = false
	XSmartAI.NANOHA_CANNON_SOFT_TOUCH = false
	check("counter_init_light_off_hard", XBattler.state_class(1792) == XBattler.STATE_HARD and XBattler.state_class(1782) == XBattler.STATE_HARD)
	XNanoha.DOMAIN_DEDUP = true
	XBattler.COUNTER_INIT_LIGHT = true
	XActor.PASSIVE_SKIP_EMPTY_STATE = true
	XBattleLogic.CMD313_BATCH = true
	XSmartAI.NANOHA_CANNON_SOFT_TOUCH = true

	# 7. 天启篇零改动：XTianqi.active 为真时 counter_init 状态仍按 STATE_HARD
	var tq := XState.new_game_blank()
	tq.flags["tianqi"] = {"rules": 1}
	XState.current = tq
	check("tianqi_counter_init_unchanged", XBattler.state_class(1792) == XBattler.STATE_HARD and XBattler.state_class(1782) == XBattler.STATE_HARD)

	# 8. P1-1 专项：带 MPUP 被动（技能 298 装备:溢满，<passivePBSTEX4:50,MPUP,100>）的奈叶满蓝估六档魔炮
	# 覆盖两种情况：① 开只读窗口先读魔攻再估六档；② 开只读窗口直接估六档再读魔攻。
	# 要求：开关开 vs 开关关的六档估值逐位相同，估值后窗口内魔攻与实际魔攻一致（不留降蓝旧值）。
	var s_mpup := _make_state(3)
	var n_mpup := s_mpup.actor(108)
	n_mpup.learn_skill(298)
	n_mpup.refresh_passive()
	n_mpup.recover_all()
	XState.current = s_mpup
	var logic_mpup := XBattleLogic.new()
	logic_mpup.setup(104, s_mpup, XBattleRandom.create("0000000000000776"))
	logic_mpup.troop_events()
	logic_mpup.start_turn()
	var na: XActor = logic_mpup.actors[0]
	var en: XBattler = logic_mpup.enemies[0]
	na.mp = na.mmp
	var mat_full := na.param(4)
	na.mp = na.mmp * 0.5
	var mat_half := na.param(4)
	na.mp = na.mmp
	check("p1_mpup_298_changes_mat", mat_full > mat_half, [mat_full, mat_half])

	var ai_mpup := XSmartAI.new(logic_mpup, na)
	var eval_mpup := func(soft_on: bool, pre_read_mat: bool) -> Dictionary:
		XSmartAI.NANOHA_CANNON_SOFT_TOUCH = soft_on
		na.mp = na.mmp
		XActor.read_begin()
		var mat_before := na.param(4) if pre_read_mat else -1.0
		var est := {}
		for cid in XSmartAI.CANNON_POWER:
			var rec := XDB.rec("Skills", int(cid))
			if not rec.is_empty():
				est[int(cid)] = ai_mpup.safe_damage(na, en, rec)
		var mat_after := na.param(4)
		XActor.read_end()
		return {"est": est, "mat_before": mat_before, "mat_after": mat_after, "mat_actual": na.param(4)}

	var pre_off: Dictionary = eval_mpup.call(false, true)
	var pre_on: Dictionary = eval_mpup.call(true, true)
	var nopre_off: Dictionary = eval_mpup.call(false, false)
	var nopre_on: Dictionary = eval_mpup.call(true, false)
	XSmartAI.NANOHA_CANNON_SOFT_TOUCH = false
	na.mp = na.mmp
	var pick_off := XSmartAI.choose(logic_mpup, na)
	XSmartAI.NANOHA_CANNON_SOFT_TOUCH = true
	na.mp = na.mmp
	var pick_on := XSmartAI.choose(logic_mpup, na)
	check("p1_mpup_preread_est_exact", pre_on.est == pre_off.est, [pre_off.est, pre_on.est])
	check("p1_mpup_preread_mat_fresh", pre_on.mat_after == pre_on.mat_actual and pre_on.mat_after == pre_off.mat_after and pre_on.mat_after == pre_on.mat_before,
		[pre_off.mat_after, pre_on.mat_after, pre_on.mat_actual, pre_on.mat_before])
	check("p1_mpup_nopre_est_exact", nopre_on.est == nopre_off.est, [nopre_off.est, nopre_on.est])
	check("p1_mpup_nopre_mat_fresh", nopre_on.mat_after == nopre_on.mat_actual and nopre_on.mat_after == nopre_off.mat_after,
		[nopre_off.mat_after, nopre_on.mat_after, nopre_on.mat_actual])
	check("p1_mpup_choose_exact", pick_on.get("skill", {}).get("id", 0) == pick_off.get("skill", {}).get("id", 0)
		and is_equal_approx(float(pick_on.get("score", 0.0)), float(pick_off.get("score", 0.0))),
		[[pick_off.get("skill", {}).get("id", 0), pick_off.get("score", 0.0)], [pick_on.get("skill", {}).get("id", 0), pick_on.get("score", 0.0)]])
	logic_mpup.end_battle(0)

	XState.current = prev_state
	print("TEST_RESULT=" + JSON.stringify({"passed": checks - failures.size(), "total": checks}))
	get_tree().quit.call_deferred(0 if failures.is_empty() else 1)
