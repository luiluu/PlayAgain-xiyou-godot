extends Node
## T811 挂机叠钢卡顿：XFormulaContext.CLONE_SKIP_STATES_KEY（影子不抄状态表记忆键 _states_key）。
## 1. 影子等价：开关两态克隆出的影子读到的状态表、确认阶段状态、预览伤害逐项相同，开时影子键为空；
## 2. 叠钢整场逐回合一致：同一存档同一种子开关两态各跑一场，逐回合比出招（角色／技能／目标）、敌我血量、待结算层数、随机数抽取数与日志值；
## 3. XHangUpHeartsteel.TRIM_RULE_JOURNAL（回合末清随机数抽取日志）两态逐回合一致；
## 4. 带「附加伤害」确认阶段小程序（状态 97 一类）的佩戴者估伤，开关开比关快（只比两态耗时比，不卡绝对毫秒）。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const PARTY := [177, 176, 174, 166, 165]
const TROOP := 357
const TURNS := 8

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1200))
	return ok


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


func _new_logic() -> Array:
	var s := _build_state(PARTY, [0, 1, 2], 0, false, 94)
	XHangUp.ready_start(s, true, Vector2i(5, 5))
	var logic := XBattleLogic.new()
	logic.elite_roll = false
	logic.level_roll = false
	logic.setup(TROOP, s)
	logic.heartsteel_hangup = true
	XHangUpHeartsteel.init_battle(logic)
	_tune_enemies(logic, 1e13, 20.0, 10.0)
	return [s, logic]


func _close(pair: Array) -> void:
	(pair[1] as XBattleLogic).end_battle(1)
	XHangUp.clear(pair[0])
	XState.current = null


func _wearer_with_confirm_program(logic: XBattleLogic) -> XActor:
	for a0 in logic.actors:
		var a: XActor = a0
		if XHeartsteel.gear(a).is_empty():
			continue
		for st in a.effect_states("confirm", false):
			if (st.get("effects", []) as Array).any(func(e): return str(e.get("op", "")) == "effect_program" and str(e.get("phase", "")) == "confirm"):
				return a
	return null


func _clone_view(b: XBattler, sk: Dictionary, e: XBattler) -> Dictionary:
	var c: XBattler = XFormulaContext.clone_battler(b)
	return {"null": c == null, "key": (c._states_key as Array).size() if c != null else -1,
		"states": c.states().map(func(st): return int(st.id)) if c != null else [],
		"confirm": c.effect_states("confirm", false).map(func(st): return int(st.id)) if c != null else [],
		"react": c.effect_states("react", false).map(func(st): return int(st.id)) if c != null else [],
		"params": range(8).map(func(i): return c.param(i)) if c != null else [],
		"preview": XDamage.preview_hit(sk, b, e, {"rawValue": 1000.0, "critical": false}) if b is XActor else 0.0}


func _test_clone_equivalence() -> void:
	var pair := _new_logic()
	var logic: XBattleLogic = pair[1]
	var a := _wearer_with_confirm_program(logic)
	check("fixture_has_wearer_with_confirm_program", a != null)
	if a == null:
		_close(pair)
		return
	var sk := XDB.rec("Skills", XHeartsteel.skill_for(XHeartsteel.gear(a)))
	var e0: XEnemy = logic.enemies[0]
	var all: Array = logic.actors.duplicate()
	all.append_array(logic.enemies)
	var same := true
	var bad := []
	for b0 in all:
		var b: XBattler = b0
		b.states()  # 先把真身的记忆键填上，影子才有东西可抄
		XFormulaContext.CLONE_SKIP_STATES_KEY = true
		var on := _clone_view(b, sk, e0)
		XFormulaContext.CLONE_SKIP_STATES_KEY = false
		var off := _clone_view(b, sk, e0)
		XFormulaContext.CLONE_SKIP_STATES_KEY = true
		var on_cmp := on.duplicate()
		var off_cmp := off.duplicate()
		on_cmp.erase("key")
		off_cmp.erase("key")
		if on_cmp != off_cmp or on.key != 0 or bool(on["null"]):
			same = false
			bad.append({"on": on, "off": off})
	check("clone_on_off_same_view", same, bad)
	_close(pair)


func _turn_trace(logic: XBattleLogic, jlen_end := []) -> Array:
	var rows := []
	for _t in TURNS:
		if logic.is_over():
			break
		var j0: int = logic.random.rule.journal.size()
		logic.start_turn()
		logic.take_turn_start_logs()
		var cmds := []
		var first := true
		while not logic.is_over():
			var u := logic.next_subject()
			logic.troop_events(u if first else null)
			first = false
			if u == null or logic.is_over():
				break
			var cmd := logic.decide(u) if not (u is XActor) else (logic.auto_battle_action(u) if logic.can_move(u) else [null, null])
			var tgt = cmd[1]
			cmds.append([u.actor_id if u is XActor else -int(logic.enemies.find(u)) - 1,
				int(cmd[0].get("id", 0)) if cmd[0] is Dictionary else 0,
				(logic.enemies.find(tgt) if tgt is XEnemy else (100 + logic.actors.find(tgt) if tgt is XActor else -1))])
			logic.act(u, cmd[0], cmd[1])
		logic.end_turn()
		logic.troop_events(null, true)
		var jnew: Array = logic.random.rule.journal.slice(j0)
		XHangUpHeartsteel.on_turn_end(logic)
		jlen_end.append(logic.random.rule.journal.size())
		var pend := []
		for a in logic.actors:
			var g := XHeartsteel.gear(a)
			pend.append(XHeartsteel.pending(g) if not g.is_empty() else -1)
		rows.append({"turn": logic.turn, "cmds": cmds,
			"ehp": logic.enemies.map(func(e): return e.hp), "ahp": logic.actors.map(func(a): return a.hp),
			"pending": pend, "draws": logic.random.rule.draws, "jn": jnew.size(),
			"jvals": jnew.map(func(r): return [r.reason, r.value]).hash(), "over": logic.is_over(), "exit": logic.heartsteel_exit_reason})
	return rows


func _test_battle_same() -> void:
	XFormulaContext.CLONE_SKIP_STATES_KEY = false
	var p_off := _new_logic()
	var off := _turn_trace(p_off[1])
	_close(p_off)
	XFormulaContext.CLONE_SKIP_STATES_KEY = true
	var p_on := _new_logic()
	var on := _turn_trace(p_on[1])
	_close(p_on)
	check("battle_ran_turns", on.size() >= 3, on.size())
	var gained := on.any(func(r): return (r.pending as Array).any(func(v): return int(v) > 0))
	check("battle_stacks_gained", gained, on.back() if not on.is_empty() else null)
	var first_diff := -1
	for i in maxi(on.size(), off.size()):
		if i >= on.size() or i >= off.size() or on[i] != off[i]:
			first_diff = i
			break
	check("battle_turn_by_turn_same", first_diff < 0, {"turn": first_diff, "on": on[first_diff] if first_diff >= 0 and first_diff < on.size() else null, "off": off[first_diff] if first_diff >= 0 and first_diff < off.size() else null})


## 回合末清随机数日志（XHangUpHeartsteel.TRIM_RULE_JOURNAL）：两态逐回合出招、血量、层数、抽数与本回合新抽的每一个数相同，开时回合末日志为空
func _test_trim_journal_same() -> void:
	XHangUpHeartsteel.TRIM_RULE_JOURNAL = false
	var end_off := []
	var p_off := _new_logic()
	var off := _turn_trace(p_off[1], end_off)
	_close(p_off)
	XHangUpHeartsteel.TRIM_RULE_JOURNAL = true
	var end_on := []
	var p_on := _new_logic()
	var on := _turn_trace(p_on[1], end_on)
	_close(p_on)
	check("trim_turn_by_turn_same", on == off and on.size() >= 3, {"on": on.size(), "off": off.size()})
	check("trim_journal_empty_at_turn_end", end_on.all(func(n): return int(n) == 0) and int(end_off.back()) > 0, {"on": end_on, "off": end_off})


func _test_estimate_faster() -> void:
	var pair := _new_logic()
	var logic: XBattleLogic = pair[1]
	logic.turn = 2
	var a := _wearer_with_confirm_program(logic)
	if a == null:
		check("estimate_fixture", false)
		_close(pair)
		return
	var sk := XDB.rec("Skills", XHeartsteel.skill_for(XHeartsteel.gear(a)))
	var e0: XEnemy = logic.enemies[0]
	XHangUpHeartsteel.estimate_damage(a, sk, e0, logic)  # 预热
	var us := {}
	var vals := {}
	for on in [true, false, true]:
		XFormulaContext.CLONE_SKIP_STATES_KEY = on
		var t := Time.get_ticks_usec()
		var v := 0.0
		for _i in 3:
			v = XHangUpHeartsteel.estimate_damage(a, sk, e0, logic)
		us[on] = Time.get_ticks_usec() - t
		vals[on] = v
	XFormulaContext.CLONE_SKIP_STATES_KEY = true
	check("estimate_same_value", vals[true] == vals[false], vals)
	check("estimate_faster_with_switch", us[true] * 3 < us[false], us)
	_close(pair)


func _run() -> void:
	TestEnv.isolate("xiyou_t811_heartsteel_lag")
	XMessageBox.auto = true
	_test_clone_equivalence()
	_test_battle_same()
	_test_trim_journal_same()
	_test_estimate_faster()
	XFormulaContext.CLONE_SKIP_STATES_KEY = true
	XHangUpHeartsteel.TRIM_RULE_JOURNAL = true
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"test": "xiyou_t811_heartsteel_lag", "passed": passed, "total": results.size()}))
	get_tree().quit(0 if passed == results.size() else 1)
