extends Node
## T766 探针：李逍遥（Actor 165）多段攻击卡顿测量（西游档 & 天启篇）
## 环境变量：T766_ONLY=logic|scene|all（默认 all），T766_TIMES="1,4,8,12,20"
const ACTOR_ID := 165
const WEAPON_LUXIAN := 78
const BIG_HP := 1e15


func _ready() -> void:
	_run.call_deferred()


func emit(row: Dictionary) -> void:
	print("T766 ", JSON.stringify(row))


func _run() -> void:
	XSave.dir_override = "user://test_t766_xiaoyao_lag"
	XConfig.path_override = XSave.dir().path_join("options.json")
	var only := OS.get_environment("T766_ONLY")
	if only == "":
		only = "all"
	var troop := _biggest_troop()
	var n_enemies := (XDB.rec("Troops", troop).get("members", []) as Array).size()
	emit({"kind": "env", "troop": troop, "enemies": n_enemies, "headless": DisplayServer.get_name() == "headless", "battle_speed": XConfig.battle_speed(), "skill_anim": XConfig.flag("CombatSkillAnimation"), "popup_show": XConfig.flag("CombatDamageShow")})
	_skills_dump()
	if only in ["all", "logic"]:
		var times_env := OS.get_environment("T766_TIMES")
		var times_list := [1, 4, 8, 12, 20] if times_env == "" else Array(times_env.split(",")).map(func(x): return int(x))
		for tm in times_list:
			_logic_case(false, troop, 9926, tm, tm > 1)
		_logic_micro(troop)
		# 天启篇全主动技能
		_logic_case(true, troop, 10753, 2, true)
		_logic_case(true, troop, 10753, 4, true)
		_logic_case(true, troop, 9926, 1, true)
		_logic_case(true, troop, 10752, 1, true)
		_logic_case(true, troop, 10751, 1, true)
	if only in ["all", "scene"]:
		for tm in [1, 4, 12]:
			await _scene_case(false, troop, 9926, tm, tm > 1, false, 4)
		await _scene_case(false, troop, 9926, 4, true, true, 4)   # 开技能动画对照
		await _scene_case(false, troop, 9926, 4, true, false, 1)  # 最高倍速(4x)对照
		await _scene_case(true, troop, 10753, 2, true, false, 4)
		await _scene_case(true, troop, 9926, 1, true, false, 4)
	if only == "scene_fast":
		await _scene_case(false, troop, 9926, 4, true, false, 1)  # 西游 4倍速对照
		await _scene_case(true, troop, 10753, 2, true, false, 4)  # 天启 10753
		await _scene_case(true, troop, 9926, 1, true, false, 4)   # 天启 9926
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1, "results": [{"name": "probe_ran", "passed": true}]}))
	get_tree().quit.call_deferred(0)


func _biggest_troop() -> int:
	var best := 2
	var n := 0
	var t = XDB.table("Troops")
	for r in (t if t is Array else []):
		if r is Dictionary and (r.get("members", []) as Array).size() > n:
			n = (r.members as Array).size()
			best = int(r.id)
	return best


func _reset_tianqi() -> void:
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()


func _seq_stats(rec: Dictionary) -> Dictionary:
	var ys = rec.get("yepSeq")
	if not ys is Dictionary:
		return {"has_seq": false}
	var out := {"has_seq": true}
	for ph in ["whole", "target", "follow"]:
		var list: Array = ys.get(ph, [])
		var eff := 0
		var waits := 0
		var wait_frames := 0
		var anims := 0
		for e in list:
			var nm := str(e[0]).to_upper()
			if nm == "ACTION EFFECT":
				eff += 1
			elif nm == "WAIT":
				waits += 1
				var args: Array = e[1] if e.size() > 1 else []
				if not args.is_empty():
					wait_frames += int(str(args[0]).to_int())
			elif nm.begins_with("ANIMATION ") or nm == "ACTION ANIMATION":
				anims += 1
		out[ph + "_eff"] = eff
		out[ph + "_waits"] = waits
		out[ph + "_wait_frames"] = wait_frames
		out[ph + "_anims"] = anims
	return out


func _skills_dump() -> void:
	for tq in [false, true]:
		var s := _state(tq, true)
		var a := s.actor(ACTOR_ID)
		var rows := []
		var seen := {}
		var ids := a.skill_ids.duplicate()
		var atk_id := a.attack_skill_id()
		if not ids.has(atk_id):
			ids.append(atk_id)
		for id in ids:
			if seen.has(int(id)):
				continue
			seen[int(id)] = true
			var r := XDB.rec("Skills", int(id))
			if r.is_empty():
				continue
			var dmg_type := int(r.get("damage", {}).get("type", 0))
			if dmg_type == 0 and int(r.get("stypeId", 0)) == 4:
				continue
			var row := {
				"id": int(id),
				"name": str(r.get("name", "")),
				"scope": int(r.get("scope", 0)),
				"repeats": int(r.get("repeats", 1)),
				"dmg_type": dmg_type,
				"is_attack": a.is_attack(r),
			}
			row.merge(_seq_stats(r))
			rows.append(row)
		emit({"kind": "skills", "tianqi": tq, "attack_skill_id": atk_id, "base_attack_times_add": a.attack_times_add(), "rows": rows})
	_reset_tianqi()


func _state(tq: bool, equip_luxian: bool) -> XState:
	var s: XState
	if tq:
		s = XTianqi.start_new_game(3, "jiusi", [ACTOR_ID])
		XTianqi.take_pending()
		XTianqi._joining = true
		s.add_actor(ACTOR_ID)
		XTianqi._joining = false
		s.map_id = 4
		if not s.battle_slots.has(ACTOR_ID) and s.battle_slots.size() > 0:
			s.battle_slots[0] = ACTOR_ID
	else:
		_reset_tianqi()
		s = XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
		s.switches[2494] = true
		s.party.clear()
		s.battle_slots.clear()
		s.add_actor(ACTOR_ID)
	XState.current = s
	s.actor_max_level = 99
	var a := s.actor(ACTOR_ID)
	a.change_level_mv(99)
	if equip_luxian:
		var inst := XDB.rec("Weapons", WEAPON_LUXIAN).duplicate(true)
		inst["kind"] = "weapon"
		inst["base"] = WEAPON_LUXIAN
		a.equips[0] = inst
		a.keep_unequippable = true
	a.add_param(0, 1e12)
	a.param_mark_dirty()
	a.param_refresh()
	a.recover_all()
	return s


func _rig_enemies(logic: XBattleLogic) -> void:
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()


func _set_extra_times(a: XActor, target_times: int) -> void:
	# 用武器实例的 traits 追加特性 34（攻击次数+）把 attack_repeats 抬到 target_times（不改装备数组长度、不改数据库）
	var cur := 1 + floori(a.attack_times_add())
	var need := target_times - cur
	if need > 0 and a.equips.size() > 0 and a.equips[0] is Dictionary:
		var traits: Array = (a.equips[0].get("traits", []) as Array).duplicate(true)
		traits.append({"code": 34, "dataId": 0, "value": float(need)})
		a.equips[0]["traits"] = traits
		a.param_mark_dirty()
		a.param_refresh()


func _logic(tq: bool, troop: int, equip_luxian: bool) -> Array:
	var s := _state(tq, equip_luxian)
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create("0000000000000766"))
	_rig_enemies(logic)
	logic.troop_events()
	return [logic, s.actor(ACTOR_ID)]


func _count_logs(logs: Array) -> Dictionary:
	var hits := 0
	var seqs := 0
	var anims := 0
	var waits := 0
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
	var max_per_target := 0
	for v in per_target.values():
		max_per_target = maxi(max_per_target, int(v))
	return {"log_rows": logs.size(), "hits": hits, "hits_per_target": max_per_target, "seq_entries": seqs, "anim_cmds": anims, "wait_cmds": waits, "est_popups": popups}


func _logic_case(tq: bool, troop: int, sid: int, target_times: int, equip_luxian: bool) -> void:
	var b := _logic(tq, troop, equip_luxian)
	var logic: XBattleLogic = b[0]
	var a: XActor = b[1]
	if equip_luxian and target_times > 1:
		_set_extra_times(a, target_times)
	var skill := XDB.rec("Skills", sid)
	var hp0: float = logic.enemies.reduce(func(acc, e): return acc + e.hp, 0.0)
	var t0 := Time.get_ticks_usec()
	var logs := logic.act(a, skill, logic.enemies[0])
	var us := Time.get_ticks_usec() - t0
	var hp1: float = logic.enemies.reduce(func(acc, e): return acc + e.hp, 0.0)
	var row := {
		"kind": "logic",
		"tianqi": tq,
		"skill": sid,
		"equip_luxian": equip_luxian,
		"is_attack": a.is_attack(skill),
		"attack_times_add": a.attack_times_add(),
		"target_times": target_times,
		"act_ms": us / 1000.0,
		"dmg": hp0 - hp1,
	}
	row.merge(_count_logs(logs))
	if row.hits > 0:
		row["us_per_hit"] = float(us) / float(row.hits)
	emit(row)
	_reset_tianqi()


func _logic_micro(troop: int) -> void:
	var b := _logic(false, troop, true)
	var logic: XBattleLogic = b[0]
	var a: XActor = b[1]
	var e: XEnemy = logic.enemies[0]
	var skill := XDB.rec("Skills", 9926)
	var N := 500
	var row := {"kind": "micro", "N": N}

	var t0 := Time.get_ticks_usec()
	for i in N:
		logic._invoke(a, skill, e)
	row["invoke_us"] = (Time.get_ticks_usec() - t0) / float(N)

	t0 = Time.get_ticks_usec()
	for i in N:
		logic.views([e, a])
	row["views_2_us"] = (Time.get_ticks_usec() - t0) / float(N)

	t0 = Time.get_ticks_usec()
	for i in N:
		logic.move_flags()
	row["move_flags_us"] = (Time.get_ticks_usec() - t0) / float(N)

	var rc: XResourceContext = logic._new_lifecycle_resources()
	rc.labels = {a: "a", e: "b"}
	t0 = Time.get_ticks_usec()
	for i in N:
		rc.snapshot(e)
	row["snapshot_us"] = (Time.get_ticks_usec() - t0) / float(N)

	t0 = Time.get_ticks_usec()
	for i in N:
		rc.gain(e, "hp", -1000.0)
	row["gain_full_us"] = (Time.get_ticks_usec() - t0) / float(N)

	rc.light = true
	t0 = Time.get_ticks_usec()
	for i in N:
		rc.gain(e, "hp", -1000.0)
	row["gain_light_us"] = (Time.get_ticks_usec() - t0) / float(N)

	# 测 _damage_value 单价
	logic._action_resources = rc
	t0 = Time.get_ticks_usec()
	for i in N:
		logic._damage_value(a, skill, e, true, true)
	row["damage_value_us"] = (Time.get_ticks_usec() - t0) / float(N)
	logic._action_resources = null

	# 测 _visual_entry 单价
	var seq := XActionSequence.create(logic, a, skill, [e])
	seq.targets = [e]
	t0 = Time.get_ticks_usec()
	for i in N:
		seq._visual_entry("ACTION EFFECT", [])
	row["visual_entry_us"] = (Time.get_ticks_usec() - t0) / float(N)

	emit(row)
	_reset_tianqi()


func _new_scene(tq: bool, troop: int, equip_luxian: bool) -> XBattleScene:
	_state(tq, equip_luxian)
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


func _scene_case(tq: bool, troop: int, sid: int, target_times: int, equip_luxian: bool, skill_anim: bool, speed: int) -> void:
	XConfig.set_flag("CombatSkillAnimation", skill_anim)
	XConfig.set_battle_speed(speed)
	var scene := await _new_scene(tq, troop, equip_luxian)
	var logic := scene.logic
	var a: XActor = null
	for x in logic.actors:
		if x is XActor and x.actor_id == ACTOR_ID:
			a = x
			break
	if equip_luxian and target_times > 1:
		_set_extra_times(a, target_times)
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

	# 量 drain（等弹字全部消失）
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
		"tianqi": tq,
		"skill": sid,
		"target_times": target_times,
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
	_reset_tianqi()
