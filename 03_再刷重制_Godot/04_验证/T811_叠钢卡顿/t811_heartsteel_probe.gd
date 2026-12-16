extends Node
## T811 挂机叠钢卡顿精准探针（总耗时控制在 1~2 分钟内）
## 覆盖：
## 1. micro_decide：拆解 decide_actor_action 每一行的真实耗时（gear / can_use / pick_target / estimate_damage / heal / revive / guard）
## 2. logic_long：1、100、500、1000 回合趋势（full_party_1hs / multi_hs_complex / summon_many_8e / high_stacks_500k）
## 3. scene_fg：真实 XBattleScene（单敌与 8 敌，量最慢一帧、节点、对象、内存、日志、飘字、动画、OTB）
## 4. bg_catchup：切后台 → 切回前台补跑（60s / 1800s / 14400s），量单帧最大耗时与每帧物理步数
## 5. save_resume：连续多场遇敌与落盘 + 切后台自动存档 + 断电读档续挂（存档大小、落盘耗时与次数）

const PARTY_STD := [179, 100, 101, 102, 156]     # 流萤、云霄、琼霄、碧霄、嫦娥
const PARTY_COMPLEX := [177, 176, 174, 166, 165] # 璇、屠苏、云裳、利姆露、李逍遥

var _frame_last_us := 0
var _frame_max_ms := 0.0
var _frame_sum_ms := 0.0
var _frame_cnt := 0
var _frame_gt16 := 0
var _frame_gt33 := 0
var _frame_gt100 := 0
var _phys_this_frame := 0
var _phys_max_per_frame := 0
var _tracking_frames := false


func _ready() -> void:
	_run.call_deferred()


func _emit(row: Dictionary) -> void:
	print("T811 ", JSON.stringify(row))


func _reset_frame_stats() -> void:
	_frame_last_us = 0
	_frame_max_ms = 0.0
	_frame_sum_ms = 0.0
	_frame_cnt = 0
	_frame_gt16 = 0
	_frame_gt33 = 0
	_frame_gt100 = 0
	_phys_this_frame = 0
	_phys_max_per_frame = 0


func _physics_process(_delta: float) -> void:
	if _tracking_frames:
		_phys_this_frame += 1


func _process(_delta: float) -> void:
	if not _tracking_frames:
		return
	var now := Time.get_ticks_usec()
	if _frame_last_us > 0:
		var ms := (now - _frame_last_us) / 1000.0
		_frame_sum_ms += ms
		_frame_cnt += 1
		if ms > _frame_max_ms:
			_frame_max_ms = ms
		if ms > 16.7:
			_frame_gt16 += 1
		if ms > 33.3:
			_frame_gt33 += 1
		if ms > 100.0:
			_frame_gt100 += 1
		if _phys_this_frame > _phys_max_per_frame:
			_phys_max_per_frame = _phys_this_frame
	_phys_this_frame = 0
	_frame_last_us = now


func _apply_off(spec: String) -> void:
	if spec == "":
		return
	var paths := {}
	for g in ProjectSettings.get_global_class_list():
		paths[str(g["class"])] = str(g.path)
	for item in spec.split(","):
		var kv := item.split("=")
		var cv := kv[0].split(".")
		if cv.size() != 2 or not paths.has(cv[0]):
			_emit({"kind": "off_skip", "item": item})
			continue
		var sc = load(paths[cv[0]])
		var v = kv[1] == "1" if kv.size() > 1 else false
		sc.set(cv[1], v)
		_emit({"kind": "off", "item": item, "now": sc.get(cv[1])})


func _mem_snap() -> Dictionary:
	return {
		"mem_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.01),
		"peak_mb": snappedf(OS.get_static_memory_peak_usage() / 1048576.0, 0.01),
		"objs": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
	}


func _ms(t0: int) -> float:
	return snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.02)


func _build_state(party_ids: Array, hs_indices: Array, hs_stacks := 0, use_lev := false, map_id := 94) -> XState:
	var s := XState.new_game(9, 1, [8])
	XState.current = s
	s.actor_max_level = 99
	s.random_master = XRandomStream.hex64(20261216)
	s.party.clear()
	s.battle_slots.clear()
	for i in party_ids.size():
		var id: int = int(party_ids[i])
		s.add_actor(id)
		if s.battle_slots.find(id) != i:
			s.set_battle_slot(i, id)
	s.map_id = map_id
	s.flags["SaveGameId"] = 1
	s.flags["HangUpProhibited"] = false
	XHangUp.set_heartsteel_mode(s, true)
	var picks := [["weapon", 37], ["armor", 53], ["armor", 71], ["armor", 113], ["armor", 157]]
	for idx in s.party.size():
		var id: int = int(s.party[idx])
		var a := s.actor(id)
		a.change_level_mv(99)
		for pick in picks:
			var table: Array = XDB.table("Weapons" if pick[0] == "weapon" else "Armors")
			for step in 40:
				var gid := 1 + (int(pick[1]) * (step + 1) + id * 7) % (table.size() - 1)
				if table[gid] == null or str(table[gid].get("name", "")) == "":
					continue
				var before := s.gear.size()
				s.gain_gear(str(pick[0]), gid, 1)
				if s.gear.size() == before:
					continue
				var item: Dictionary = s.gear[-1]
				var slot := a.equip_slots().find(1 if pick[0] == "weapon" else int(item.etypeId))
				if slot >= 0 and a.equips[slot] == null and a.can_equip(item) and XEquipment.change(s, a, slot, item):
					break
		if hs_indices.has(idx):
			var base_id := XHeartsteel.LEVIATHAN if use_lev else XHeartsteel.ARMOR
			var tpl := XGear.template("armor", base_id)
			tpl.equipment = (tpl.equipment as Dictionary).duplicate(true)
			tpl.equipment.affixes = []
			var it := XGear.roll_item(tpl, s)
			if hs_stacks > 0:
				it[XHeartsteel.STACKS] = hs_stacks
			s.register_gear(it)
			s.gear.append(it)
			var etype := int(it.get("etypeId", 17))
			var slot := a.equip_slots().find(etype)
			if slot < 0:
				slot = a.equip_slots().find(17)
			XEquipment.change(s, a, slot, it)
		a.refresh_passive()
		a.param_mark_dirty()
		a.recover_all()
	return s


func _tune_enemies(logic: XBattleLogic, target_hp: float, target_atk := 10.0, target_def := 10.0) -> void:
	for e0 in logic.enemies:
		var e: XEnemy = e0
		var was_cached: bool = e.param_cache_on
		e.param_cache_end()
		e.zq_ref = {}
		e.added_params.clear()
		e.param_mark_dirty()
		e.param_refresh()
		var note_hp: float = e.param_plus(0)
		if note_hp != 0.0:
			e.add_param(0, -note_hp)
		e.param_mark_dirty()
		e.param_refresh()
		var base_p: Array = (e.data().params as Array).map(func(v): return float(v))
		var p := base_p.duplicate()
		var cur_hp := maxf(1.0, e.mhp)
		var cur_atk := maxf(1.0, e.atk)
		var cur_def := maxf(1.0, e.def)
		p[0] = maxf(1.0, float(base_p[0]) * (target_hp / cur_hp))
		p[2] = maxf(1.0, float(base_p[2]) * (target_atk / cur_atk))
		p[3] = maxf(1.0, float(base_p[3]) * (target_def / cur_def))
		p[4] = 1.0
		e.zq_ref = {"p": p, "k": 1.0}
		if was_cached:
			e.param_cache_begin()
		e.param_mark_dirty()
		e.param_refresh()
		e.hp = e.mhp


func _run() -> void:
	XSave.dir_override = "user://test_t811_probe"
	XConfig.path_override = XSave.dir().path_join("options.json")
	XConfig.set_flag("CombatSkillAnimation", false)
	XConfig.set_flag("CombatDamageShow", true)
	XConfig.set_battle_speed(1)
	_apply_off(OS.get_environment("T811_OFF"))

	var mode := OS.get_environment("T811_MODE")
	if mode == "":
		mode = "all"
	var max_turn := int(OS.get_environment("T811_MAX_TURN")) if OS.get_environment("T811_MAX_TURN") != "" else 1000

	_emit({"kind": "env", "mode": mode, "max_turn": max_turn, "headless": DisplayServer.get_name() == "headless"})

	if mode == "all" or mode.contains("micro"):
		_run_micro_decide()

	if mode == "all" or mode.contains("logic_long"):
		_run_logic_long("full_party_1hs_t545", PARTY_STD, [0], 0, false, 545, 1e12, max_turn, 25.0)
		_run_logic_long("multi_hs_5p_t545", PARTY_COMPLEX, [0, 1, 2, 3, 4], 0, true, 545, 1e13, max_turn, 25.0)
		_run_logic_long("summon_many_8e_t357", PARTY_COMPLEX, [0, 1, 2], 0, false, 357, 1e13, max_turn, 25.0)
		_run_logic_long("high_stacks_500k_t545", PARTY_STD, [0, 1, 2], 500000, true, 545, 1e14, max_turn, 25.0)

	if mode.contains("long_summon"):
		_run_logic_long("summon_many_8e_t357_long", PARTY_COMPLEX, [0, 1, 2], 0, false, 357, 1e13, max_turn, float(OS.get_environment("T811_CAP")))
	if mode.contains("long_stacks"):
		_run_logic_long("high_stacks_500k_8e_t357_long", PARTY_COMPLEX, [0, 1, 2], 500000, true, 357, 1e16, max_turn, float(OS.get_environment("T811_CAP")))
	if mode == "all" or mode.contains("scene_fg"):
		await _run_scene_fg("scene_1e_pace", PARTY_COMPLEX, [0, 1, 2], 545, 1e13, 12, true, false, 1)
		await _run_scene_fg("scene_8e_nopace", PARTY_COMPLEX, [0, 1, 2], 357, 1e13, 20, false, false, 4)

	if mode == "all" or mode.contains("bg_catchup"):
		await _run_bg_catchup()

	if mode == "all" or mode.contains("save_resume"):
		await _run_save_resume()

	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1, "results": [{"name": "t811_probe", "passed": true}]}))
	get_tree().quit.call_deferred(0)


## 逐行拆解 decide_actor_action 在 8 敌 × 复杂满编队下每一步的耗时
func _run_micro_decide() -> void:
	var s := _build_state(PARTY_COMPLEX, [0, 1, 2], 0, true, 94)
	XHangUp.ready_start(s, true, Vector2i(5, 5))
	var logic := XBattleLogic.new()
	logic.elite_roll = false
	logic.level_roll = false
	logic.setup(357, s)
	logic.heartsteel_hangup = true
	XHangUpHeartsteel.init_battle(logic)
	_tune_enemies(logic, 1e13, 10.0, 10.0)
	# 推到第 2 回合让心钢就绪，且让 1 名佩戴者血量低于 60% 触发治疗扫描路径
	logic.turn = 2
	var a0: XActor = logic.actors[0]
	var a3: XActor = logic.actors[3] # 利姆露（非佩戴者）
	var g0 := XHeartsteel.gear(a0)
	var sk := XDB.rec("Skills", XHeartsteel.skill_for(g0))
	var e0: XEnemy = logic.enemies[0]

	var t := Time.get_ticks_usec()
	for _i in 20:
		XHeartsteel.gear(a0)
	var gear_ms := _ms(t) / 20.0

	t = Time.get_ticks_usec()
	var can_use_ok := logic.can_use(a0, sk)
	var can_use_ms := _ms(t)

	t = Time.get_ticks_usec()
	var est_single := XHangUpHeartsteel.estimate_damage(a0, sk, e0, logic)
	var est_single_ms := _ms(t)

	# 对比包 XActor.read_begin() 后的单次 estimate_damage
	t = Time.get_ticks_usec()
	XActor.read_begin()
	var est_win := XHangUpHeartsteel.estimate_damage(a0, sk, e0, logic)
	XActor.read_end()
	var est_win_ms := _ms(t)

	# 8 敌完整 pick_target
	t = Time.get_ticks_usec()
	var tgt := XHangUpHeartsteel.pick_target(logic, a0, sk)
	var pick8_ms := _ms(t)

	# 测佩戴者受损 (<60% HP) 时队友扫描 _safe_heal_action 的耗时
	a0.hp = a0.mhp * 0.5
	t = Time.get_ticks_usec()
	var heal_act := XHangUpHeartsteel.decide_actor_action(logic, a3)
	var heal_scan_ms := _ms(t)
	a0.hp = a0.mhp

	# 测佩戴者阵亡时队友扫描 _safe_revive_action + has_recoverable_wearer 的耗时
	a0.hp = 0
	a0.add_state(1)
	t = Time.get_ticks_usec()
	var rev_act := XHangUpHeartsteel.decide_actor_action(logic, a3)
	var rev_scan_ms := _ms(t)
	a0.remove_state(1)
	a0.hp = a0.mhp

	# 测 5 人中每人单独 decide_actor_action 的耗时
	var per_actor := []
	for act0 in logic.actors:
		var act: XActor = act0
		t = Time.get_ticks_usec()
		var cmd := XHangUpHeartsteel.decide_actor_action(logic, act)
		var sid := int(cmd[0].get("id", 0)) if cmd.size() > 0 and cmd[0] is Dictionary else 0
		per_actor.append({"id": act.actor_id, "skill": sid, "ms": _ms(t)})

	# 测 XHeartsteel.start_action + effective_hp
	t = Time.get_ticks_usec()
	var eff := XHeartsteel.effective_hp(a0)
	var eff_ms := _ms(t)

	# 测逻辑层单次巨人吞噬 act 耗时（含 XBattleLogic.act 全链路）
	t = Time.get_ticks_usec()
	var alogs := logic.act(a0, sk, tgt)
	var act_hs_ms := _ms(t)

	# 测单次防御 act 耗时
	var grd := XDB.rec("Skills", XBattleLogic.GUARD_SKILL)
	t = Time.get_ticks_usec()
	logic.act(a3, grd, null)
	var act_grd_ms := _ms(t)

	_emit({
		"kind": "micro_decide",
		"can_use_ok": can_use_ok,
		"gear_ms": snappedf(gear_ms, 0.02),
		"can_use_ms": can_use_ms,
		"est_single": est_single,
		"est_single_ms": est_single_ms,
		"est_win": est_win,
		"est_win_ms": est_win_ms,
		"pick8_ms": pick8_ms,
		"heal_scan_ms": heal_scan_ms,
		"heal_skill": int(heal_act[0].get("id", 0)) if heal_act.size() > 0 and heal_act[0] is Dictionary else 0,
		"rev_scan_ms": rev_scan_ms,
		"rev_skill": int(rev_act[0].get("id", 0)) if rev_act.size() > 0 and rev_act[0] is Dictionary else 0,
		"per_actor": per_actor,
		"eff_hp": eff,
		"eff_hp_ms": eff_ms,
		"act_hs_ms": act_hs_ms,
		"act_hs_logs": alogs.size(),
		"act_grd_ms": act_grd_ms,
	})
	logic.end_battle(1)
	XHangUp.clear(s)
	XState.current = null


func _run_logic_long(label: String, party_ids: Array, hs_idx: Array, stacks: int, lev: bool, troop: int, hp: float, max_turn: int, cap_sec: float) -> void:
	var s := _build_state(party_ids, hs_idx, stacks, lev, 94)
	XHangUp.ready_start(s, true, Vector2i(5, 5))
	var logic := XBattleLogic.new()
	logic.elite_roll = false
	logic.level_roll = false
	var t_setup := Time.get_ticks_usec()
	logic.setup(troop, s)
	logic.heartsteel_hangup = true
	XHangUpHeartsteel.init_battle(logic)
	_tune_enemies(logic, hp, 20.0, 10.0)
	var setup_ms := _ms(t_setup)
	logic.troop_events()

	var checkpoints := [1, 2, 10, 50, 100, 250, 500, 1000, 1500, 2000, 3000, 5000]
	var total_t0 := Time.get_ticks_usec()
	var turn_sum := 0.0
	var turn_cnt := 0
	var max_turn_ms := 0.0
	var recent := []  # 最近 10 回合耗时；取最小值，机器上有别的车道抢 CPU 时也能看出是否越挂越慢
	var last_turn := 0
	var exit_reason := "max_turn"

	for _step in max_turn:
		if logic.is_over():
			exit_reason = "won" if logic.is_won() else ("lost" if logic.is_lost() else ("hs_exit:" + logic.heartsteel_exit_reason))
			break
		var ref_before := XResourceContext.refresh_total
		var t0 := Time.get_ticks_usec()

		var ts := Time.get_ticks_usec()
		logic.start_turn()
		var ts_logs := logic.take_turn_start_logs()
		var start_ms := _ms(ts)

		var dec_us := 0
		var act_us := 0
		var ev_us := 0
		var act_cnt := 0
		var act_log_cnt := ts_logs.size()
		var turn_first := true
		while not logic.is_over():
			var u := logic.next_subject()
			var tev := Time.get_ticks_usec()
			var evl := logic.troop_events(u if turn_first else null)
			ev_us += Time.get_ticks_usec() - tev
			act_log_cnt += evl.size()
			turn_first = false
			if u == null or logic.is_over():
				break
			var td := Time.get_ticks_usec()
			var cmd := logic.decide(u) if not (u is XActor) else (logic.auto_battle_action(u) if logic.can_move(u) else [null, null])
			dec_us += Time.get_ticks_usec() - td
			var ta := Time.get_ticks_usec()
			var alogs := logic.act(u, cmd[0], cmd[1])
			act_us += Time.get_ticks_usec() - ta
			act_cnt += 1
			act_log_cnt += alogs.size()

		var te := Time.get_ticks_usec()
		var elogs := logic.end_turn()
		var end_ms := _ms(te)
		act_log_cnt += elogs.size()

		var tev2 := Time.get_ticks_usec()
		logic.troop_events(null, true)
		ev_us += Time.get_ticks_usec() - tev2

		var ths := Time.get_ticks_usec()
		XHangUpHeartsteel.on_turn_end(logic)
		var hs_end_ms := _ms(ths)
		if OS.get_environment("T811_KEEP") == "1":  # 长挂量数专用：回合末补满血，免得打到两百多回合就全灭
			for k0 in logic.actors:
				if k0.hp > 0:
					k0.hp = k0.mhp

		var turn_ms := _ms(t0)
		var ref_delta := XResourceContext.refresh_total - ref_before
		last_turn = logic.turn
		turn_sum += turn_ms
		recent.append(turn_ms)
		if recent.size() > 10:
			recent.pop_front()
		turn_cnt += 1
		if turn_ms > max_turn_ms:
			max_turn_ms = turn_ms

		var elapsed_s := (Time.get_ticks_usec() - total_t0) / 1e6
		var hit_cap := elapsed_s >= cap_sec
		if checkpoints.has(logic.turn) or logic.is_over() or hit_cap:
			var a_states := 0
			for a in logic.actors:
				a_states += a.state_ids.size()
			var e_states := 0
			for e in logic.enemies:
				e_states += e.state_ids.size()
			var hs_pend := 0
			for a in logic.actors:
				var g := XHeartsteel.gear(a)
				if not g.is_empty():
					hs_pend += XHeartsteel.pending(g)
			var m := _mem_snap()
			_emit({
				"kind": "logic_long",
				"case": label,
				"turn": logic.turn,
				"setup_ms": setup_ms if logic.turn == 1 else -1.0,
				"turn_ms": turn_ms,
				"min10_ms": recent.min(),
				"start_ms": start_ms,
				"decide_ms": snappedf(dec_us / 1000.0, 0.02),
				"act_ms": snappedf(act_us / 1000.0, 0.02),
				"end_ms": end_ms,
				"ev_ms": snappedf(ev_us / 1000.0, 0.02),
				"hs_end_ms": hs_end_ms,
				"acts": act_cnt,
				"turn_logs": act_log_cnt,
				"refresh_delta": ref_delta,
				"rule_j": logic.random.rule.journal.size(),
				"rule_j_kb": snappedf(var_to_bytes(logic.random.rule.journal).size() / 1024.0, 0.1),
				"a_states": a_states,
				"e_states": e_states,
				"hs_pending": hs_pend,
				"mem_mb": m.mem_mb,
				"objs": m.objs,
				"nodes": m.nodes,
				"orphans": m.orphans,
				"elapsed_s": snappedf(elapsed_s, 0.02),
			})
			if hit_cap:
				exit_reason = "time_cap_%.0fs" % cap_sec
				break

	_emit({
		"kind": "logic_long_summary",
		"case": label,
		"turns_done": last_turn,
		"exit": exit_reason,
		"avg_turn_ms": snappedf(turn_sum / maxf(1.0, float(turn_cnt)), 0.02),
		"max_turn_ms": snappedf(max_turn_ms, 0.02),
		"total_s": snappedf((Time.get_ticks_usec() - total_t0) / 1e6, 0.02),
	})
	logic.end_battle(1)
	XHangUp.clear(s)
	XState.current = null


func _run_scene_fg(label: String, party_ids: Array, hs_idx: Array, troop: int, hp: float, target_turns: int, pace_gaps: bool, anim_on: bool, speed: int) -> void:
	XConfig.set_flag("CombatSkillAnimation", anim_on)
	XConfig.set_battle_speed(speed)
	var old_pace := XBattleScene.PACE_GAPS
	XBattleScene.PACE_GAPS = pace_gaps
	var s := _build_state(party_ids, hs_idx, 0, true, 94)
	XHangUp.ready_start(s, true, Vector2i(5, 5))
	var overlay := XHangUpOverlay.new()
	add_child(overlay)
	var scene := XBattleScene.new()
	scene.setup(troop, true, true, {}, null, true, true)
	_tune_enemies(scene.logic, hp, 20.0, 10.0)
	add_child(scene)

	var last_t := 0
	var turn_t0 := Time.get_ticks_usec()
	_reset_frame_stats()
	_tracking_frames = true
	var start_us := Time.get_ticks_usec()
	var ref_prev := XResourceContext.refresh_total

	while is_instance_valid(scene) and not scene.logic.is_over() and scene.logic.turn < target_turns:
		overlay.refresh()
		await get_tree().process_frame
		if scene.logic.turn != last_t and scene.logic.turn > 0:
			var cur_t := scene.logic.turn
			var dt_ms := _ms(turn_t0)
			turn_t0 = Time.get_ticks_usec()
			last_t = cur_t
			if cur_t in [1, 2, 4, 10, 20] or cur_t == target_turns:
				var pq := 0
				for q in scene._popup_queue.values():
					pq += (q as Array).size()
				var pl := 0
				for arr in scene._popups.values():
					for p in arr:
						if is_instance_valid(p):
							pl += 1
				var anim_cnt := 0
				for c in scene.fx.get_children():
					if c is MVAnimation:
						anim_cnt += 1
				var m := _mem_snap()
				_emit({
					"kind": "scene_fg",
					"case": label,
					"turn": cur_t,
					"turn_wall_ms": dt_ms,
					"avg_frame_ms": snappedf(_frame_sum_ms / maxf(1.0, float(_frame_cnt)), 0.02),
					"max_frame_ms": snappedf(_frame_max_ms, 0.02),
					"gt16": _frame_gt16,
					"gt33": _frame_gt33,
					"gt100": _frame_gt100,
					"refresh_delta": XResourceContext.refresh_total - ref_prev,
					"log_lines": scene._log_lines.size(),
					"rule_j": scene.logic.random.rule.journal.size(),
					"popup_q": pq,
					"popup_live": pl,
					"fx_children": scene.fx.get_child_count(),
					"anims": anim_cnt,
					"otb_nodes": scene.otb._nodes.size() if scene.otb != null else 0,
					"otb_children": scene.otb.get_child_count() if scene.otb != null else 0,
					"mem_mb": m.mem_mb,
					"objs": m.objs,
					"nodes": m.nodes,
					"orphans": m.orphans,
				})
				ref_prev = XResourceContext.refresh_total
				_reset_frame_stats()
		if (Time.get_ticks_usec() - start_us) / 1e6 > maxf(25.0, float(OS.get_environment("T811_CAP"))):
			_emit({"kind": "scene_fg_cap", "case": label, "turn": scene.logic.turn})
			break

	_tracking_frames = false
	XHangUp.stop(s)
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scene):
		scene.queue_free()
	if is_instance_valid(overlay):
		overlay.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	XBattleScene.PACE_GAPS = old_pace
	XState.current = null


func _run_bg_catchup() -> void:
	var plat: XPlatform = GameApp.get_node_or_null("Platform") if GameApp != null else null
	if plat == null:
		plat = XPlatform.new()
		add_child(plat)
	var old_mobile = XPlatform.force_mobile
	XPlatform.force_mobile = true
	var old_probe := XPlatform.idle_probe
	XPlatform.idle_probe = Callable(XHangUp, "current_active")
	XConfig.set_flag("CombatSkillAnimation", false)
	XConfig.set_battle_speed(1)

	for away_sec in [60.0, 1800.0]:
		var s := _build_state(PARTY_COMPLEX, [0, 1, 2], 0, true, 94)
		XHangUp.ready_start(s, true, Vector2i(5, 5))
		var scene := XBattleScene.new()
		scene.setup(357, true, true, {}, null, true, true)
		_tune_enemies(scene.logic, 1e13, 20.0, 10.0)
		add_child(scene)
		for _i in 20:
			await get_tree().process_frame

		var t0_turn := scene.logic.turn
		plat.on_paused(1000)
		var got_sec := plat.on_resumed(1000 + int(away_sec * 1000.0))
		var tps_during := Engine.physics_ticks_per_second
		var steps_during := Engine.max_physics_steps_per_frame
		var scale_during := Engine.time_scale

		_reset_frame_stats()
		_tracking_frames = true
		var wall0 := Time.get_ticks_usec()
		var cap := maxf(15.0, float(OS.get_environment("T811_CAP")))
		while plat.is_catching_up() and not scene.logic.is_over():
			await get_tree().process_frame
			if (Time.get_ticks_usec() - wall0) / 1e6 > cap:
				break
		var wall_ms := _ms(wall0)
		_tracking_frames = false
		var m := _mem_snap()
		_emit({
			"kind": "bg_catchup",
			"away_sec": away_sec,
			"catchup_sec": got_sec,
			"tps": tps_during,
			"max_steps": steps_during,
			"time_scale": scale_during,
			"frames_ran": _frame_cnt,
			"wall_ms": wall_ms,
			"avg_frame_ms": snappedf(_frame_sum_ms / maxf(1.0, float(_frame_cnt)), 0.02),
			"max_frame_ms": snappedf(_frame_max_ms, 0.02),
			"max_phys_per_frame": _phys_max_per_frame,
			"gt16": _frame_gt16,
			"gt33": _frame_gt33,
			"gt100": _frame_gt100,
			"turns_gained": scene.logic.turn - t0_turn,
			"still_catching": plat.is_catching_up(),
			"catch_left_s": snappedf(plat.catch_up_left(), 0.1),
			"rule_j": scene.logic.random.rule.journal.size(),
			"mem_mb": m.mem_mb,
			"objs": m.objs,
			"nodes": m.nodes,
		})
		plat.stop_catch_up()
		XHangUp.stop(s)
		await get_tree().process_frame
		scene.queue_free()
		await get_tree().process_frame
		XState.current = null

	XPlatform.idle_probe = old_probe
	XPlatform.force_mobile = old_mobile


func _run_save_resume() -> void:
	var s := _build_state(PARTY_COMPLEX, [0, 1, 2], 50000, true, 94)
	for i in s.battle_slots.size():  # 166 进不了队（add_actor 不收），存档校验不许出战栏有队外的人
		if not s.party.has(s.battle_slots[i]):
			s.battle_slots[i] = 0
	# 模拟连续 20 场挂机遇敌走步 + 20 场胜利结算（不建 MapScene 避免自动遇敌撞车）
	for _b in 20:
		for _step in 30:
			s.world_random().next_int_inclusive(0, 3, "hang_up_direction")
		s.world_random().next_int_inclusive(0, 24, "heartsteel_encounter_troop")
	var world_j_before := s.world_random().journal.size()

	var dd = JSON.parse_string(JSON.stringify(s.to_dict()))
	_emit({"kind": "save_check", "valid": XSave.valid_data(dd), "slots": dd.get("battleSlots"), "party": dd.party, "max": XState.MAX_BATTLE_MEMBERS, "top": XSaveCheck.top(dd),
		"bad_gear": dd.gear.filter(func(g): return not XSave._valid_gear(g)).map(func(g): return [g.get("base"), g.get("name")]),
		"bad_actor": dd.actors.keys().filter(func(k): return not XSaveCheck.actor_row(dd.actors[k]) or not XSave.equips_size_ok(int(k), dd.actors[k].equips.size()) or not dd.actors[k].equips.all(func(e): return e == null or XSave._valid_gear(e)))})
	var t_save1 := Time.get_ticks_usec()
	var ok_slot := XSave.save(1)
	var save_slot_ms := _ms(t_save1)
	var slot_bytes := 0
	if ok_slot:
		var f := FileAccess.open(XSave.path(1), FileAccess.READ)
		if f != null:
			slot_bytes = f.get_length()
			f.close()

	var t_auto := Time.get_ticks_usec()
	var ok_auto := XSave.save_auto()
	var save_auto_ms := _ms(t_auto)
	var auto_bytes := 0
	if ok_auto:
		var f2 := FileAccess.open(XSave.auto_path(), FileAccess.READ)
		if f2 != null:
			auto_bytes = f2.get_length()
			f2.close()

	# 模拟断电重启后从 auto 续读
	XState.current = null
	var t_load := Time.get_ticks_usec()
	var ok_load := XSave.load_auto()
	var load_ms := _ms(t_load)
	var s2 := XState.current
	var hs_cfg := XHangUp.heartsteel_mode_configured(s2) if s2 != null else false
	var hs_act := XHangUp.is_active(s2) if s2 != null else false

	var resume_t1 := 0.0
	var resume_t2 := 0.0
	if ok_load and s2 != null:
		XHangUp.ready_start(s2, true, Vector2i(5, 5))
		var logic := XBattleLogic.new()
		logic.elite_roll = false
		logic.level_roll = false
		logic.setup(545, s2)
		logic.heartsteel_hangup = true
		XHangUpHeartsteel.init_battle(logic)
		_tune_enemies(logic, 1e13, 20.0, 10.0)
		logic.troop_events()
		for k in [1, 2]:
			var t0 := Time.get_ticks_usec()
			logic.start_turn()
			logic.take_turn_start_logs()
			while not logic.is_over():
				var u := logic.next_subject()
				if u == null or logic.is_over():
					break
				var cmd := logic.decide(u) if not (u is XActor) else (logic.auto_battle_action(u) if logic.can_move(u) else [null, null])
				logic.act(u, cmd[0], cmd[1])
			logic.end_turn()
			XHangUpHeartsteel.on_turn_end(logic)
			if k == 1:
				resume_t1 = _ms(t0)
			else:
				resume_t2 = _ms(t0)
		logic.end_battle(1)
		XHangUp.clear(s2)

	_emit({
		"kind": "save_resume",
		"world_j_before": world_j_before,
		"ok_slot": ok_slot,
		"save_slot_ms": save_slot_ms,
		"slot_bytes": slot_bytes,
		"ok_auto": ok_auto,
		"save_auto_ms": save_auto_ms,
		"auto_bytes": auto_bytes,
		"ok_load": ok_load,
		"load_ms": load_ms,
		"hs_configured_after_load": hs_cfg,
		"hs_active_after_load": hs_act,
		"resume_t1_ms": resume_t1,
		"resume_t2_ms": resume_t2,
	})
	XState.current = null
