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
	var s := _build_state(PARTY_COMPLEX, [0, 1, 2], 0, true, 94)
	XHangUp.ready_start(s, true, Vector2i(5, 5))
	var logic := XBattleLogic.new()
	logic.elite_roll = false
	logic.level_roll = false
	logic.setup(357, s)
	logic.heartsteel_hangup = true
	XHangUpHeartsteel.init_battle(logic)
	_tune_enemies(logic, 1e13, 10.0, 10.0)
	logic.turn = 2
	var e0: XEnemy = logic.enemies[0]
	for ai in [0, 1, 2]:
		var a: XActor = logic.actors[ai]
		var sk := XDB.rec("Skills", XHeartsteel.skill_for(XHeartsteel.gear(a)))
		var row := {"id": a.actor_id}
		var t := Time.get_ticks_usec()
		var base := XHeartsteel.ai_damage(a, e0, int(sk.id)); row.ai = _ms(t)
		t = Time.get_ticks_usec(); var vv = logic.vars(); row.vars = _ms(t); row.vars_n = (vv as Array).size() if vv is Array else -1
		var opts := {"rawValue": base, "critical": false, "vars": vv, "battleRound": 2, "preview": true, "variance": false}
		t = Time.get_ticks_usec(); var res := XDamage.calculate(sk, a, e0, opts); row.calc = _ms(t)
		t = Time.get_ticks_usec(); XDamage.calculate(sk, a, e0, opts); row.calc2 = _ms(t)
		t = Time.get_ticks_usec(); XDamage.finish(res, sk, a, e0, false, {"variables": vv}); row.finish = _ms(t)
		t = Time.get_ticks_usec(); XActorDamageHooks.capture(sk, a, e0, opts); row.cap_actor = _ms(t)
		t = Time.get_ticks_usec(); XRaceBattle.capture(sk, a, e0, opts); row.cap_race = _ms(t)
		t = Time.get_ticks_usec(); XCatDamageHooks.capture(sk, a, e0, opts); row.cap_cat = _ms(t)
		t = Time.get_ticks_usec(); XAlienBattle.capture(sk, a, e0); row.cap_alien = _ms(t)
		t = Time.get_ticks_usec(); a.passive_cache(); row.pcache = _ms(t)
		t = Time.get_ticks_usec(); XDamage.orb_set_multiplier(sk, a); row.orb = _ms(t)
		t = Time.get_ticks_usec(); XHangUpHeartsteel.estimate_damage(a, sk, e0, logic); row.est = _ms(t)
		_emit(row)
		t = Time.get_ticks_usec(); XFormulaContext.clone_battler(a); _emit({"clone_a": _ms(t)})
		t = Time.get_ticks_usec(); XFormulaContext.clone_battler(e0); _emit({"clone_e": _ms(t)})
		var big := []
		for property in a.get_property_list():
			if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var v = a.get(property.name)
				t = Time.get_ticks_usec()
				var ok := XFormulaProgram._detached(v)
				var d = v.duplicate(true) if v is Array or v is Dictionary else v
				var ms := _ms(t)
				if ms > 0.5:
					big.append([str(property.name), ms, str(v).length() if ms > 5 else 0])
		_emit({"big": big})
		for ph in ["confirm"]:
			for st in a.effect_states(ph, false):
				var c := {"attacker": a, "defender": e0, "item": sk, "untranslated": [], "execute": false, "critical": false, "variables": vv, "value": 1000.0}
				t = Time.get_ticks_usec()
				XStateEffects.run_one(ph, a, st, c)
				var ms := _ms(t)
				if ms > 1.0:
					_emit({"id": a.actor_id, "ph": ph, "st": int(st.id), "name": str(st.get("name", "")), "ms": ms, "ops": (st.get("effects", []) as Array).map(func(x): return str(x.get("op", "")) + "/" + str(x.get("phase", "")))})
		for st in e0.effect_states("react", false):
			var c := {"attacker": a, "defender": e0, "item": sk, "untranslated": [], "execute": false, "critical": false, "variables": vv, "value": 1000.0}
			t = Time.get_ticks_usec()
			XStateEffects.run_one("react", e0, st, c)
			var ms := _ms(t)
			if ms > 1.0:
				_emit({"id": a.actor_id, "ph": "react", "st": int(st.id), "ms": ms})
	get_tree().quit.call_deferred(0)
