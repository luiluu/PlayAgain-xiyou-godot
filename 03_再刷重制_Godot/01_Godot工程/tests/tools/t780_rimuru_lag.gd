extends Node
## T780 探针：西游档 166 利姆露 6 招战斗卡顿测量（逻辑耗时／画面耗时／最大帧间隔／AI估伤／说明卡／动画元数据）
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const ACTOR_ID := 166
const BIG_HP := 1e15
const SKILLS := [9952, 19611, 19612, 19613, 19614, 19615]


func _ready() -> void:
	_run.call_deferred()


func emit(row: Dictionary) -> void:
	print("T780 ", JSON.stringify(row))


func _biggest_troop() -> int:
	var best := 2
	var n := 0
	var t = XDB.table("Troops")
	for r in (t if t is Array else []):
		if r is Dictionary and (r.get("members", []) as Array).size() > n:
			n = (r.members as Array).size()
			best = int(r.id)
	return best


func _reset_seen() -> void:
	XConfig.ensure_loaded()
	var seen: Array = XConfig._values.codexWhisperSeen as Array
	seen.clear()
	for k in ["rift1", "rift2", "rift3", "rift4"]:
		seen.append(k)
	XRift._mark_visit.clear()


func _equip_in_slot(a: XActor, eq: Dictionary) -> void:
	var etype := int(eq.get("etypeId", 0))
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			a.equips[i] = eq
			return


func _state(extra_atk_times := 0, full_party := false) -> XState:
	seed(780001 + extra_atk_times)
	var s := XState.new_game_blank()
	s.actor_max_level = 99
	s.set_switch(2494, true)
	s.flags[XRimuru.FLAG_STONE_PTS] = 100
	XState.current = s
	_reset_seen()
	XRift.clear_cache()
	XRimuru.clear_cache()
	s.add_actor(ACTOR_ID)
	var a: XActor = s.actor(ACTOR_ID)
	a.change_level(99)
	var w93: Dictionary = a.make_equip("weapon", 93)
	if extra_atk_times > 0:
		var traits: Array = (w93.get("traits", []) as Array).duplicate(true)
		traits.append({"code": 34, "dataId": 0, "value": float(extra_atk_times)})
		w93["traits"] = traits
	var f127: Dictionary = a.make_equip("armor", 127)
	f127["level"] = 99
	a.equips[0] = w93
	_equip_in_slot(a, f127)
	a.param_mark_dirty()
	a.refresh_passive()
	for sid in SKILLS:
		a.mastery_levels[sid] = 5
	a.add_param(0, 1e12)
	a.param_mark_dirty()
	a.param_refresh()
	a.recover_all()
	if full_party:
		for pid in [1, 2, 3, 4]:
			s.add_actor(pid)
			s.actor(pid).change_level(99)
			s.actor(pid).recover_all()
		var ids := [ACTOR_ID, 1, 2, 3, 4]
		for i in 5:
			s.set_battle_slot(i, ids[i])
	else:
		for i in 5:
			s.set_battle_slot(i, ACTOR_ID if i == 0 else 0)
	return s


func _rig_enemies(logic: XBattleLogic) -> void:
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()


func _dump_skills_and_anims() -> void:
	_state()
	for sid in SKILLS:
		var sk := XDB.rec("Skills", sid)
		var aid := int(sk.get("animationId", 0))
		var anim := XDB.rec("Animations", aid)
		var frames: Array = anim.get("frames", [])
		var cells := 0
		var max_cells := 0
		for fr in frames:
			if fr is Array:
				cells += fr.size()
				max_cells = maxi(max_cells, fr.size())
		var a1 := str(anim.get("animation1Name", ""))
		var a2 := str(anim.get("animation2Name", ""))
		var ys: Dictionary = sk.get("yepSeq", {})
		var target_cmds: Array = ys.get("target", [])
		var t0 := Time.get_ticks_usec()
		var p1 := XDB.img_path("animations", a1) if a1 != "" else ""
		var tex1: Texture2D = MVAnimation.cached_load(p1) if p1 != "" else null
		var t1 := Time.get_ticks_usec()
		var p2 := XDB.img_path("animations", a2) if a2 != "" else ""
		var tex2: Texture2D = MVAnimation.cached_load(p2) if p2 != "" else null
		var t2 := Time.get_ticks_usec()
		emit({
			"kind": "meta",
			"skill": sid,
			"name": str(sk.get("name", "")),
			"scope": int(sk.get("scope", 0)),
			"repeats": int(sk.get("repeats", 1)),
			"yepEffects": int(sk.get("yepEffects", 1)),
			"target_cmds": target_cmds.size(),
			"anim_id": aid,
			"anim_name": str(anim.get("name", "")),
			"anim_frames": frames.size(),
			"anim_cells": cells,
			"anim_max_cells": max_cells,
			"anim_pos": int(anim.get("position", -1)),
			"anim1": a1,
			"anim1_size": [tex1.get_width(), tex1.get_height()] if tex1 != null else [0, 0],
			"anim1_load_ms": (t1 - t0) / 1000.0,
			"anim2": a2,
			"anim2_size": [tex2.get_width(), tex2.get_height()] if tex2 != null else [0, 0],
			"anim2_load_ms": (t2 - t1) / 1000.0,
			"mv_anim_ok": MVAnimation.usable(anim),
		})


func _count_logs(logs: Array) -> Dictionary:
	var hits := 0
	var seqs := 0
	var anims := 0
	var waits := 0
	var wait_sum := 0
	var popups := 0
	var per_target := {}
	for l in logs:
		if not l is Dictionary:
			continue
		var ty := str(l.get("type", ""))
		if ty == "hit":
			var ch := int(l.get("combo_hits", 1))
			hits += ch
			var tid := (l.target as Object).get_instance_id()
			per_target[tid] = int(per_target.get(tid, 0)) + ch
			var pq: Array = l.get("popupQueue", [])
			var extra_n := (l.get("extra", []) as Array).size() + (l.get("extra_popups", []) as Array).size()
			var main_n := 0 if bool(l.get("suppress_main_popup", false)) else pq.size()
			popups += main_n + extra_n
		elif ty == "seq":
			seqs += 1
			var nm := str(l.get("name", ""))
			if nm.begins_with("ANIMATION ") or nm == "ACTION ANIMATION":
				anims += 1
			elif nm == "WAIT":
				waits += 1
				var args: Array = l.get("args", [])
				if not args.is_empty():
					wait_sum += int(str(args[0]).to_int())
	var max_per_target := 0
	for v in per_target.values():
		max_per_target = maxi(max_per_target, int(v))
	return {"log_rows": logs.size(), "hits": hits, "hits_per_target": max_per_target, "seq_entries": seqs, "anim_cmds": anims, "wait_cmds": waits, "wait_sum": wait_sum, "est_popups": popups}


func _logic_case(troop: int, sid: int, extra_atk_times := 0, stacks := 3) -> void:
	var s := _state(extra_atk_times)
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create("0000000000000780"))
	_rig_enemies(logic)
	logic.troop_events()
	var a: XActor = s.actor(ACTOR_ID)
	XRimuru.set_predation(logic, a, stacks)
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	a.warmups.clear()
	var sk := XDB.rec("Skills", sid)
	var hp0: float = logic.enemies.reduce(func(acc, e): return acc + e.hp, 0.0)
	var t0 := Time.get_ticks_usec()
	var logs := logic.act(a, sk, logic.enemies[0])
	var us := Time.get_ticks_usec() - t0
	var hp1: float = logic.enemies.reduce(func(acc, e): return acc + e.hp, 0.0)
	var row := {
		"kind": "logic",
		"troop": troop,
		"enemies": logic.enemies.size(),
		"skill": sid,
		"name": str(sk.get("name", "")),
		"extra_atk_times": extra_atk_times,
		"act_ms": us / 1000.0,
		"dmg": hp0 - hp1,
		"stacks_after": XRimuru.predation_stacks(a),
	}
	row.merge(_count_logs(logs))
	if row.hits > 0:
		row["us_per_hit"] = float(us) / float(row.hits)
	emit(row)


func _micro_and_ai(troop: int) -> void:
	var s := _state(0, true)
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create("0000000000000780"))
	_rig_enemies(logic)
	logic.troop_events()
	var a: XActor = s.actor(ACTOR_ID)
	var e: XEnemy = logic.enemies[0]
	a.mp = a.mmp
	a.tp = 100.0
	var N := 100

	var micro := {"kind": "micro", "N": N, "enemies": logic.enemies.size()}
	for sid in SKILLS:
		var sk := XDB.rec("Skills", sid)
		XRimuru.begin_action(a, sk)
		var t0 := Time.get_ticks_usec()
		for i in N:
			XRimuru.formula(a, sk)
		micro["formula_%d_us" % sid] = (Time.get_ticks_usec() - t0) / float(N)

		t0 = Time.get_ticks_usec()
		for i in N:
			logic._invoke(a, sk, e)
		micro["invoke_%d_us" % sid] = (Time.get_ticks_usec() - t0) / float(N)
		XRimuru.finish_action(logic, a, sk)

		t0 = Time.get_ticks_usec()
		for i in 20:
			XHelpCard.content(sk, "skill", false, 380.0)
		micro["helpcard_%d_ms" % sid] = (Time.get_ticks_usec() - t0) / 20000.0

	# AI 选择耗时
	var t_ai := Time.get_ticks_usec()
	for i in 20:
		XSmartAI.choose(logic, a)
	micro["smart_ai_choose_ms"] = (Time.get_ticks_usec() - t_ai) / 20000.0

	# views 与 snapshot
	var t_v := Time.get_ticks_usec()
	for i in N:
		logic.views([e, a])
	micro["views_2_us"] = (Time.get_ticks_usec() - t_v) / float(N)

	t_v = Time.get_ticks_usec()
	for i in N:
		logic.views()
	micro["views_all_us"] = (Time.get_ticks_usec() - t_v) / float(N)

	emit(micro)


func _new_scene(troop: int, extra_atk_times := 0) -> XBattleScene:
	_state(extra_atk_times, false)
	var scene := XBattleScene.new()
	scene.setup(troop, true, false, XDB.map(5))
	add_child(scene)
	for i in 30:
		await get_tree().physics_frame
	for i in 1200:
		if scene.inputting:
			break
		await get_tree().physics_frame
	_rig_enemies(scene.logic)
	return scene


func _scene_case(troop: int, sid: int, extra_atk_times: int, skill_anim: bool, speed: int) -> void:
	XConfig.set_flag("CombatSkillAnimation", skill_anim)
	XConfig.set_battle_speed(speed)
	var scene := await _new_scene(troop, extra_atk_times)
	var logic := scene.logic
	var a: XActor = null
	for x in logic.actors:
		if x is XActor and x.actor_id == ACTOR_ID:
			a = x
			break
	XRimuru.set_predation(logic, a, 3)
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	a.warmups.clear()
	var skill := XDB.rec("Skills", sid)
	var done := [false]
	var holder := [null]
	var play := func():
		if XBattleStream.PER_SEGMENT:
			scene._stream = XBattleStream.start(logic, a, skill, logic.enemies[0])
			holder[0] = scene._stream
			await scene._play(scene._stream.out)
			scene._stream_finish()
		else:
			var lg := logic.act(a, skill, logic.enemies[0])
			holder[0] = lg
			await scene._play(lg)
		done[0] = true

	var f0 := Engine.get_physics_frames()
	var w0 := Time.get_ticks_usec()
	var gaps := []
	var gap_max := 0.0
	var popup_peak := 0
	var anim_peak := 0
	var last := Time.get_ticks_usec()
	play.call()
	var start_ms := (Time.get_ticks_usec() - w0) / 1000.0
	var st = holder[0]
	var max_frames := 15000
	for i in max_frames:
		if done[0]:
			break
		await get_tree().physics_frame
		var now := Time.get_ticks_usec()
		var g := (now - last) / 1000.0
		gaps.append(g)
		gap_max = maxf(gap_max, g)
		last = now
		var pc := 0
		var ac := 0
		for ch in scene.fx.get_children():
			if ch is XDamagePopup:
				pc += 1
			elif ch is MVAnimation:
				ac += 1
		popup_peak = maxi(popup_peak, pc)
		anim_peak = maxi(anim_peak, ac)

	var play_frames := Engine.get_physics_frames() - f0
	var play_wall_ms := (Time.get_ticks_usec() - w0) / 1000.0

	var d0 := Time.get_ticks_usec()
	var dframes := 0
	for i in 5000:
		if not (scene.popups_pending() or scene._popups.values().any(func(l): return l.any(func(p): return is_instance_valid(p) and not p.is_queued_for_deletion()))):
			break
		await get_tree().physics_frame
		dframes += 1
	var drain_wall_ms := (Time.get_ticks_usec() - d0) / 1000.0

	gaps.sort()
	var row := {
		"kind": "scene",
		"troop": troop,
		"enemies": logic.enemies.size(),
		"skill": sid,
		"name": str(skill.get("name", "")),
		"extra_atk_times": extra_atk_times,
		"skill_anim": skill_anim,
		"battle_speed": speed,
		"done": done[0],
		"start_ms": start_ms,
		"play_frames": play_frames,
		"play_wall_ms": play_wall_ms,
		"drain_frames": dframes,
		"drain_wall_ms": drain_wall_ms,
		"frame_gap_max_ms": gap_max,
		"gap_p50_ms": gaps[gaps.size() / 2] if not gaps.is_empty() else 0.0,
		"gap_p95_ms": gaps[int(gaps.size() * 0.95)] if not gaps.is_empty() else 0.0,
		"frames_over_33ms": gaps.filter(func(x): return x > 33.4).size(),
		"frames_over_100ms": gaps.filter(func(x): return x > 100.0).size(),
		"popup_peak": popup_peak,
		"anim_peak": anim_peak,
	}
	if st is XBattleStream:
		var pull_sum := 0.0
		var first_pull: float = float(st.pull_usecs[0]) / 1000.0 if not st.pull_usecs.is_empty() else 0.0
		for pu in st.pull_usecs:
			pull_sum += float(pu) / 1000.0
		row["stream_start_ms"] = st.start_usec / 1000.0
		row["stream_first_pull_ms"] = first_pull
		row["stream_max_pull_ms"] = st.max_pull_usec / 1000.0
		row["stream_pull_sum_ms"] = pull_sum
		row["stream_pulls"] = st.pulls
		row.merge(_count_logs(st.out))
	emit(row)
	scene.queue_free()
	for i in 3:
		await get_tree().physics_frame


func _run() -> void:
	TestEnv.isolate("t780_rimuru_lag", false)
	XTestMode.set_enabled(false)
	var opt_off := OS.get_environment("T780_OFF") == "1"
	XRimuru.COMPACT_SEQ = not opt_off
	XRimuru.DAMAGE_CACHE = not opt_off
	XRimuru.FAST_AI_PREVIEW = not opt_off
	XDamage.SELF_RATE_FAST = not opt_off
	var troop := _biggest_troop()
	var n_enemies := (XDB.rec("Troops", troop).get("members", []) as Array).size()
	emit({"kind": "env", "troop": troop, "enemies": n_enemies, "headless": DisplayServer.get_name() == "headless", "stream_on": XBattleStream.PER_SEGMENT, "opt_on": not opt_off})
	_dump_skills_and_anims()

	var only := OS.get_environment("T780_ONLY")
	if only == "":
		only = "all"

	if only in ["all", "logic"]:
		for sid in SKILLS:
			_logic_case(troop, sid, 0)
		# 单敌对照
		for sid in SKILLS:
			_logic_case(70, sid, 0)
		# 连击普攻对照
		for ex in [3, 7]:
			_logic_case(troop, 19615, ex)
		_micro_and_ai(troop)

	if only == "deep":
		_deep_diag(troop)
		await _scene_full_turn_ai(troop, true, 4)
		await _scene_full_turn_ai(troop, false, 4)
		await _scene_full_turn_ai(troop, false, 1)

	if only in ["all", "scene"]:
		# 8 敌：6 招全测（开动画默认速 4、关动画默认速 4、关动画 4x 速 1）
		for sid in SKILLS:
			await _scene_case(troop, sid, 0, true, 4)
		for sid in SKILLS:
			await _scene_case(troop, sid, 0, false, 4)
		# 4 倍速（关动画）测全体两招和别西卜、黑炎
		for sid in [19611, 19613, 19614, 19615]:
			await _scene_case(troop, sid, 0, false, 1)
		# 普攻叠连击 (+3 → 4次共16段) 对照
		await _scene_case(troop, 19615, 3, true, 4)
		await _scene_case(troop, 19615, 3, false, 4)

	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)


func _deep_diag(troop: int) -> void:
	var s := _state(0, true)
	# 加狂刀 122、苍龙 164 对比 AI 选招耗时
	for aid in [122, 164]:
		s.add_actor(aid)
		s.actor(aid).change_level(99)
		s.actor(aid).recover_all()
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create("0000000000000780"))
	_rig_enemies(logic)
	logic.troop_events()
	var rm: XActor = s.actor(ACTOR_ID)
	var foe: XEnemy = logic.enemies[0]
	rm.mp = rm.mmp
	rm.tp = 100.0
	rm.cooldowns.clear()
	rm.warmups.clear()

	# 1) 对比不同角色的 XSmartAI.choose 耗时
	var ai_cmp := {"kind": "ai_compare", "enemies": logic.enemies.size()}
	for aid in [ACTOR_ID, 1, 122, 164]:
		var act := s.actor(aid)
		act.mp = act.mmp
		act.tp = 100.0
		var t0 := Time.get_ticks_usec()
		var pick := {}
		for i in 10:
			pick = XSmartAI.choose(logic, act)
		ai_cmp["actor_%d_ms" % aid] = (Time.get_ticks_usec() - t0) / 10000.0
		ai_cmp["actor_%d_pick" % aid] = int(pick.get("skill", {}).get("id", 0))
	emit(ai_cmp)

	# 2) 拆解利姆露 XSmartAI.choose 每一项：开 vs 关 rimuru_preview（只读测 XDamage.preview_detail 单价）
	var eval_core := XBattleEval.create_for(logic, rm)
	var pd := {"kind": "preview_breakdown"}
	var lvars := logic.vars()
	for sid in SKILLS:
		var sk := XDB.rec("Skills", sid)
		var raw := eval_core.raw_value(rm, foe, sk)
		var t0 := Time.get_ticks_usec()
		for i in 20:
			XDamage.preview_detail(sk, rm, foe, {"critical": false, "vars": lvars, "rawValue": raw, "battleRound": 1, "tianqi_logic": logic})
		pd["preview_detail_%d_ms" % sid] = (Time.get_ticks_usec() - t0) / 20000.0
	emit(pd)

	# 3) 拆解 _invoke(rm, 19613, foe) 内部开销
	var sk13 := XDB.rec("Skills", 19613)
	var N := 100
	var rc: XResourceContext = logic._new_lifecycle_resources()
	rc.labels = {rm: "a", foe: "b"}
	logic._action_resources = rc
	var brk := {"kind": "invoke_breakdown", "N": N}
	var t0 := Time.get_ticks_usec()
	for i in N:
		XDamage.calculate(sk13, rm, foe, {"critical": true, "variance": false, "vars": lvars, "battleRound": 1, "tianqi_logic": logic})
	brk["xdamage_calc_us"] = (Time.get_ticks_usec() - t0) / float(N)

	var c := XDamage.calculate(sk13, rm, foe, {"critical": true, "variance": false, "vars": lvars, "battleRound": 1, "tianqi_logic": logic})
	t0 = Time.get_ticks_usec()
	for i in N:
		XDamage.finish(c, sk13, rm, foe, false)
	brk["xdamage_finish_us"] = (Time.get_ticks_usec() - t0) / float(N)

	t0 = Time.get_ticks_usec()
	for i in N:
		logic._damage_value(rm, sk13, foe, true, true)
	brk["damage_value_us"] = (Time.get_ticks_usec() - t0) / float(N)

	t0 = Time.get_ticks_usec()
	for i in N:
		rc.gain(foe, "hp", -1000.0)
	brk["rc_gain_full_us"] = (Time.get_ticks_usec() - t0) / float(N)

	rc.light = true
	t0 = Time.get_ticks_usec()
	for i in N:
		rc.gain(foe, "hp", -1000.0)
	brk["rc_gain_light_us"] = (Time.get_ticks_usec() - t0) / float(N)
	rc.light = false
	logic._action_resources = null

	t0 = Time.get_ticks_usec()
	for i in N:
		logic.views([foe, rm])
	brk["views_2_us"] = (Time.get_ticks_usec() - t0) / float(N)

	# 4) 检查利姆露精灵图与状态动画
	var adata := XDB.rec("Actors", ACTOR_ID)
	brk["battler_name"] = str(adata.get("battlerName", ""))
	brk["char_name"] = str(adata.get("characterName", ""))
	brk["rm_states"] = rm.state_ids.duplicate()
	brk["rm_state_anim"] = XVisualStateFx.animation_id(rm)
	brk["rm_action_plus"] = rm.action_plus_set()
	emit(brk)


func _scene_full_turn_ai(troop: int, skill_anim: bool, speed: int) -> void:
	XConfig.set_flag("CombatSkillAnimation", skill_anim)
	XConfig.set_battle_speed(speed)
	var scene := await _new_scene(troop, 0)
	var logic := scene.logic
	var a: XActor = null
	for x in logic.actors:
		if x is XActor and x.actor_id == ACTOR_ID:
			a = x
			break
	a.mp = a.mmp
	a.tp = 100.0
	XRimuru.set_predation(logic, a, 3)

	# 模拟利姆露 1 回合 3 动自动战斗（含 XSmartAI.choose + 播放）
	var ai_times := []
	var picks := []
	var gaps := []
	var gap_max := 0.0
	var f0 := Engine.get_physics_frames()
	var w0 := Time.get_ticks_usec()
	for act_i in 3:
		a.mp = a.mmp
		a.tp = 100.0
		var ta := Time.get_ticks_usec()
		var pick := XSmartAI.choose(logic, a)
		ai_times.append((Time.get_ticks_usec() - ta) / 1000.0)
		var sk: Dictionary = pick.get("skill", {})
		picks.append(int(sk.get("id", 0)))
		var tgt = pick.get("target")
		if tgt == null:
			tgt = logic.enemies[0]
		var done := [false]
		var play := func():
			if XBattleStream.PER_SEGMENT:
				scene._stream = XBattleStream.start(logic, a, sk, tgt)
				await scene._play(scene._stream.out)
				scene._stream_finish()
			else:
				await scene._play(logic.act(a, sk, tgt))
			done[0] = true
		var last := Time.get_ticks_usec()
		play.call()
		for i in 15000:
			if done[0]:
				break
			await get_tree().physics_frame
			var now := Time.get_ticks_usec()
			var g := (now - last) / 1000.0
			gaps.append(g)
			gap_max = maxf(gap_max, g)
			last = now
	var total_frames := Engine.get_physics_frames() - f0
	var total_ms := (Time.get_ticks_usec() - w0) / 1000.0
	emit({
		"kind": "full_turn_3acts",
		"skill_anim": skill_anim,
		"battle_speed": speed,
		"picks": picks,
		"ai_times_ms": ai_times,
		"total_frames": total_frames,
		"total_wall_ms": total_ms,
		"frame_gap_max_ms": gap_max,
		"frames_over_33ms": gaps.filter(func(x): return x > 33.4).size(),
	})
	scene.queue_free()
	for i in 3:
		await get_tree().physics_frame
