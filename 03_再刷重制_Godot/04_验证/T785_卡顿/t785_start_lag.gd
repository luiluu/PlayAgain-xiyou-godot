extends Node
## 【cc·T785 探针，只量不断言】西游档 0.05.01 后「进战斗、放技能前卡一会儿」排查（Kyo 12-09 玩家反馈，队伍流萤＋三霄＋嫦娥）。
## 放在 04_验证（跟 T574 的量数脚本一样不进 tests/，云端选测不跑）。跑法：复制到 <工程>/tests/，配一个根节点挂本脚本的 t785_start_lag.tscn，
## godot --headless --audio-driver Dummy --path <工程> res://tests/t785_start_lag.tscn（看窗口量去掉 --headless）。
## 环境变量：T785_REPS（默认 3）、T785_ONLY=logic,scene,skills,round,micro,floor,batch 任选几项（默认 all）、T785_TROOPS="2,22,..."、
## T785_RIFT=2|3|4（默认 4）、T785_OFF="类.开关=0,…"（量开关两态）、T785_FLOORS／T785_PER（floor 模式取哪几层、每层几群）、T785_NSTATES（batch 每人几个开战状态）。
## 输出一行一条 T785 {...} JSON，最后 TEST_RESULT。只用 0.04.10 补丁线就有的接口，三个版本都能跑。
const PARTY := [179, 100, 101, 102, 156]  # 流萤、云霄、琼霄、碧霄、嫦娥
var out := []
var _phase := "idle"
var _last_us := 0
var _frames := []  # 长帧 [phase, ms]


func _ready() -> void:
	_run.call_deferred()


func emit(row: Dictionary) -> void:
	out.append(row)
	print("T785 ", JSON.stringify(row))


func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if _last_us > 0:
		var ms := (now - _last_us) / 1000.0
		if ms > 30.0:
			_frames.append([_phase, snappedf(ms, 0.1)])
	_last_us = now


func _run() -> void:
	XSave.dir_override = "user://test_t785_start_lag"
	XConfig.path_override = XSave.dir().path_join("options.json")
	XConfig.set_flag("CombatSkillAnimation", OS.get_environment("T785_ANIM") == "1")
	var rift := int(OS.get_environment("T785_RIFT")) if OS.get_environment("T785_RIFT") != "" else 4
	for k in ["rift2", "rift3", "rift4"]:
		if (k == "rift2" and rift >= 2) or (k == "rift3" and rift >= 3) or (k == "rift4" and rift >= 4):
			XConfig.whisper_mark(k)
	_apply_off(OS.get_environment("T785_OFF"))
	var reps := int(OS.get_environment("T785_REPS")) if OS.get_environment("T785_REPS") != "" else 3
	var only := OS.get_environment("T785_ONLY") if OS.get_environment("T785_ONLY") != "" else "all"
	var troops := [2, 26, 22, 38, 145] if OS.get_environment("T785_TROOPS") == "" else Array(OS.get_environment("T785_TROOPS").split(",")).map(func(x): return int(x))
	emit({"kind": "env", "rift_stage": XRift.stage(), "alien_stage": XRiftAlien.stage(), "headless": DisplayServer.get_name() == "headless", "troops": troops})
	if only == "all" or only.contains("logic"):
		for t in troops:
			for r in reps:
				_logic_case(int(t), r)
	if only.contains("batch"):
		for r in reps:
			_batch_case(r)
	if only.contains("floor"):
		_floor_cases(reps)
	if only.contains("micro"):
		for r in reps:
			_micro()
	if only.contains("round"):
		for t in troops:
			for r in reps:
				_round_case(int(t), r)
	if only == "all" or only.contains("skills"):
		_skill_sweep()
	if only == "all" or only.contains("scene"):
		for t in troops:
			for r in reps:
				await _scene_case(int(t), r)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1, "results": [{"name": "probe_ran", "passed": true}]}))
	get_tree().quit.call_deferred(0)


var _floor_map := -1

func _dungeon_map(floor_no: int) -> int:
	for m in range(1, 600):
		if XDungeon.map_floor(m) == floor_no:
			return m
	return 4


func _state() -> XState:
	var s := XState.new_game(9, 1, [8])  # 地狱难度：超强者（流萤、三霄、嫦娥）才能上阵
	XState.current = s
	s.actor_max_level = 99
	s.random_master = XRandomStream.hex64(20261209)
	s.party.clear()
	s.battle_slots.clear()
	for i in PARTY.size():
		var id: int = PARTY[i]
		s.add_actor(id)
		if s.battle_slots.find(id) != i:
			s.set_battle_slot(i, id)
	if _floor_map < 0:
		_floor_map = _dungeon_map(20)
	s.map_id = _floor_map
	var picks := [["weapon", 37], ["armor", 53], ["armor", 71], ["armor", 113], ["armor", 157], ["armor", 211]]
	for id in s.party:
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
		a.refresh_passive()
		a.recover_all()
	return s


func _ms(t0: int) -> float:
	return snappedf((Time.get_ticks_usec() - t0) / 1000.0, 0.01)


func _logic_case(troop: int, rep: int) -> void:
	var s := _state()
	var row := {"kind": "logic", "troop": troop, "rep": rep}
	var t := Time.get_ticks_usec()
	var logic := XBattleLogic.new()
	logic.setup(troop, s)
	row.setup = _ms(t)
	row.aliens = logic.enemies.filter(func(e): return XRiftAlien.is_alien(logic, e)).size()
	row.n_act = logic.actors.size()
	row.n_en = logic.enemies.size()
	row.party = s.party.duplicate()
	row.slots = s.battle_slots.duplicate()
	t = Time.get_ticks_usec()
	logic.troop_events()
	row.troop_ev0 = _ms(t)
	t = Time.get_ticks_usec()
	logic.start_turn()
	logic.take_turn_start_logs()
	row.start_turn = _ms(t)
	row.order = logic.current_order.size()
	var pre_acts := []
	var guard := 0
	while guard < 20:
		guard += 1
		t = Time.get_ticks_usec()
		var u := logic.next_subject()
		logic.troop_events(u if guard == 1 else null)
		var ns := _ms(t)
		if u == null or logic.is_over():
			break
		if u is XActor:
			t = Time.get_ticks_usec()
			logic.battle_skills(u)
			row.battle_skills = _ms(t)
			t = Time.get_ticks_usec()
			var cmd := logic.decide(u)
			row.decide = _ms(t)
			row.first_actor = u.actor_id
			row.first_skill = int(cmd[0].id) if cmd[0] != null else 0
			t = Time.get_ticks_usec()
			logic.act(u, cmd[0], cmd[1])
			row.first_act = _ms(t)
			row.next_subject_ms = ns
			break
		t = Time.get_ticks_usec()
		var c2 := logic.decide(u)
		logic.act(u, c2[0], c2[1])
		pre_acts.append(_ms(t) + ns)
	row.enemy_acts_before = pre_acts
	logic.end_battle(0)
	emit(row)
	XState.current = null


class P extends XBattleScene:
	var probe
	var t_add := 0
	var stamps := {}
	var done := false
	func _command(u: XBattler):
		if done:
			await get_tree().create_timer(100).timeout
			return [null, null]
		if u is XActor and not stamps.has("cmd"):
			stamps["cmd"] = (Time.get_ticks_usec() - t_add) / 1000.0
			var t := Time.get_ticks_usec()
			_command_entries(u)
			stamps["entries"] = (Time.get_ticks_usec() - t) / 1000.0
			t = Time.get_ticks_usec()
			logic.battle_skills(u)
			stamps["battle_skills"] = (Time.get_ticks_usec() - t) / 1000.0
			probe._phase = "first_act"
			var r = logic.auto_battle_action(u) if OS.get_environment("T785_AI") == "1" else logic.decide(u)
			stamps["skill"] = int(r[0].id) if r[0] != null else 0
			stamps["act_t0"] = Time.get_ticks_usec()
			return r
		return logic.decide(u)
	func _play(logs: Array) -> void:
		var t := Time.get_ticks_usec()
		await super._play(logs)
		if stamps.has("act_t0") and not stamps.has("act_done"):
			stamps["act_done"] = (Time.get_ticks_usec() - int(stamps.act_t0)) / 1000.0
			done = true


func _scene_case(troop: int, rep: int) -> void:
	XConfig.set_battle_speed(1)
	seed(20261209)
	var s := _state()
	_frames.clear()
	_phase = "setup"
	var scene := P.new()
	scene.probe = self
	var t := Time.get_ticks_usec()
	scene.setup(troop, true, true, {})
	var setup_ms := _ms(t)
	_phase = "ready"
	scene.t_add = Time.get_ticks_usec()
	t = Time.get_ticks_usec()
	add_child(scene)
	var ready_ms := _ms(t)
	_phase = "to_command"
	_last_us = 0
	var f0 := Engine.get_process_frames()
	while not scene.done and Engine.get_process_frames() - f0 < 3000:
		await get_tree().process_frame
	emit({"kind": "scene", "troop": troop, "rep": rep, "setup": setup_ms, "ready": ready_ms, "to_cmd": snappedf(float(scene.stamps.get("cmd", -1)), 0.1),
		"entries": snappedf(float(scene.stamps.get("entries", -1)), 0.01), "battle_skills": snappedf(float(scene.stamps.get("battle_skills", -1)), 0.01),
		"act_play": snappedf(float(scene.stamps.get("act_done", -1)), 0.1), "skill": scene.stamps.get("skill", 0), "frames": Engine.get_process_frames() - f0, "long_frames": _frames.duplicate()})
	_phase = "idle"
	scene.queue_free()
	await get_tree().process_frame
	XState.current = null


## 每人每招第一次出手（逻辑层）的耗时：同一状态、每招一场新战斗（敌人抬血不死）
func _skill_sweep() -> void:
	var s := _state()
	var warm := XBattleLogic.new()
	warm.setup(2, s)
	warm.end_battle(0)
	for id in PARTY:
		var a := s.actor(id)
		var rows := []
		for sid0 in a.skill_ids.duplicate():
			var sid := int(sid0)
			var rec := XDB.rec("Skills", sid)
			if rec.is_empty() or int(rec.get("occasion", 0)) in [2, 3]:
				continue
			var logic := XBattleLogic.new()
			logic.setup(2, s)
			for e in logic.enemies:
				var p: Array = (e.data().params as Array).map(func(v): return float(v))
				p[0] += 1e15
				e.zq_ref = {"p": p, "k": 1.0}
				e.param_mark_dirty()
				e.param_refresh()
				e.recover_all()
			logic.troop_events()
			logic.start_turn()
			logic.take_turn_start_logs()
			var u: XActor = null
			for b in logic.actors:
				if b.actor_id == id:
					u = b
			if u == null:
				logic.end_battle(0)
				continue
			u.mp = u.mmp
			u.tp = u.max_tp()
			var scope := int(rec.get("scope", 0))
			var tgt = logic.enemies[0] if scope in [1, 2, 3, 4, 5, 6] else u
			var t := Time.get_ticks_usec()
			var logs := logic.act(u, rec, tgt)
			var ms := _ms(t)
			rows.append([sid, str(rec.get("name", "")), ms, logs.size()])
			logic.end_battle(0)
		emit({"kind": "skills", "actor": id, "rows": rows})


## 首回合全员（自动战斗）：开战状态 T785_STATES 个／人，逐次记选招与出手耗时
func _round_case(troop: int, rep: int) -> void:
	var s := _state()
	var n_states := int(OS.get_environment("T785_STATES")) if OS.get_environment("T785_STATES") != "" else 14
	var row := {"kind": "round", "troop": troop, "rep": rep}
	var t := Time.get_ticks_usec()
	var logic := XBattleLogic.new()
	logic.setup(troop, s)
	row.setup = _ms(t)
	var ids := []
	for id in range(10, 4000):
		var r := XDB.rec("States", id)
		if r.is_empty() or int(r.get("restriction", 0)) != 0 or not bool(r.get("removeAtBattleEnd", false)):
			continue
		ids.append(id)
		if ids.size() >= n_states:
			break
	t = Time.get_ticks_usec()
	for a in logic.actors:
		for id in ids:
			logic._state_add(a, id)
	row.add_states = _ms(t)
	for e in logic.enemies:
		e._rates[0] *= 1000
		e.recover_all()
	logic.auto = true
	t = Time.get_ticks_usec()
	logic.troop_events()
	logic.start_turn()
	logic.take_turn_start_logs()
	row.start = _ms(t)
	var acts := []
	var dec_total := 0.0
	var act_total := 0.0
	var guard := 0
	while guard < 30:
		guard += 1
		var u := logic.next_subject()
		if u == null or logic.is_over():
			break
		t = Time.get_ticks_usec()
		var cmd := logic.decide(u)
		var d := _ms(t)
		t = Time.get_ticks_usec()
		logic.act(u, cmd[0], cmd[1])
		var a2 := _ms(t)
		dec_total += d
		act_total += a2
		acts.append([logic.stable_id(u), int(cmd[0].id) if cmd[0] != null else 0, d, a2])
	row.acts = acts
	row.decide_total = snappedf(dec_total, 0.1)
	row.act_total = snappedf(act_total, 0.1)
	t = Time.get_ticks_usec()
	logic.end_turn()
	row.end_turn = _ms(t)
	logic.end_battle(0)
	emit(row)
	XState.current = null


## 对照用：按「类名.静态变量=值」逐项改开关（类不存在就跳过，旧版也能跑）。例：T785_OFF="XRimuru.REWORK=0,XQilinxing.ENABLED=0"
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
			emit({"kind": "off_skip", "item": item})
			continue
		var sc = load(paths[cv[0]])
		var v = kv[1] == "1" if kv.size() > 1 else false
		sc.set(cv[1], v)
		emit({"kind": "off", "item": item, "now": sc.get(cv[1])})


## 微基准：同一出战角色反复跑热路径，两版对照找普遍变慢出在哪
func _micro() -> void:
	var s := _state()
	var logic := XBattleLogic.new()
	logic.setup(2, s)
	var a: XActor = null
	for b in logic.actors:
		if b.actor_id == 102:
			a = b
	var sid := 0
	for id in range(10, 4000):
		var r := XDB.rec("States", id)
		if not r.is_empty() and int(r.get("restriction", 0)) == 0 and bool(r.get("removeAtBattleEnd", false)):
			sid = id
			break
	var row := {"kind": "micro"}
	var t := Time.get_ticks_usec()
	for i in 200:
		logic._state_add(a, sid)
		logic._state_remove(a, sid)
	row.state_add_remove_200 = _ms(t)
	t = Time.get_ticks_usec()
	for i in 20000:
		a.equip_list()
	row.equip_list_20k = _ms(t)
	t = Time.get_ticks_usec()
	for i in 500:
		a.param_mark_dirty()
		a.param_refresh()
	row.param_refresh_500 = _ms(t)
	t = Time.get_ticks_usec()
	for i in 20000:
		a.skills()
	row.skills_20k = _ms(t)
	t = Time.get_ticks_usec()
	for i in 20000:
		a.states()
	row.states_20k = _ms(t)
	t = Time.get_ticks_usec()
	for i in 200:
		a.refresh_passive()
	row.refresh_passive_200 = _ms(t)
	t = Time.get_ticks_usec()
	for i in 20000:
		a.all_traits()
	row.all_traits_20k = _ms(t)
	t = Time.get_ticks_usec()
	for i in 20000:
		for k in 8:
			a.param(k)
	row.param_read_160k = _ms(t)
	logic.end_battle(0)
	emit(row)
	XState.current = null


## 真实楼层遇敌：每层取地图遇敌表前几个敌群，量「开战到第一个我方指令」（setup／开场事件／首回合／我方前的敌人出手）
func _floor_cases(reps: int) -> void:
	var floors := [5, 10, 12, 13, 14, 15, 18, 20, 25, 30] if OS.get_environment("T785_FLOORS") == "" else Array(OS.get_environment("T785_FLOORS").split(",")).map(func(x): return int(x))
	var per := int(OS.get_environment("T785_PER")) if OS.get_environment("T785_PER") != "" else 2
	var found := {}
	for m in range(1, 400):
		var f := XDungeon.map_floor(m)
		if f <= 0 or not floors.has(f) or found.has(f):
			continue
		var p := "res://modes/xiyou/generated/maps/Map%03d.json" % m
		if not FileAccess.file_exists(p):
			continue
		var j := JSON.new()
		if j.parse(FileAccess.get_file_as_string(p)) != OK or not j.data is Dictionary:
			continue
		var enc: Array = (j.data.get("encounterList", []) as Array).map(func(e): return int(e.troopId))
		if enc.is_empty():
			continue
		found[f] = [m, enc.slice(0, per)]
	for f in floors:
		if not found.has(f):
			emit({"kind": "floor_missing", "floor": f})
			continue
		for troop in found[f][1]:
			for r in reps:
				_floor_one(int(f), int(found[f][0]), int(troop), r)


func _floor_one(f: int, map_id: int, troop: int, rep: int) -> void:
	var s := _state()
	s.map_id = map_id
	var row := {"kind": "floor", "floor": f, "map": map_id, "troop": troop, "rep": rep}
	var t0 := Time.get_ticks_usec()
	var t := t0
	var logic := XBattleLogic.new()
	logic.setup(troop, s)
	row.setup = _ms(t)
	row.n_en = logic.enemies.size()
	row.aliens = logic.enemies.filter(func(e): return XRiftAlien.is_alien(logic, e)).size()
	row.en_states = logic.enemies.reduce(func(acc, e): return acc + e.state_ids.size(), 0)
	row.act_states = logic.actors.reduce(func(acc, a): return acc + a.state_ids.size(), 0)
	t = Time.get_ticks_usec()
	logic.troop_events()
	row.ev0 = _ms(t)
	t = Time.get_ticks_usec()
	logic.start_turn()
	logic.take_turn_start_logs()
	row.start_turn = _ms(t)
	var pre := []
	var guard := 0
	while guard < 30:
		guard += 1
		var u := logic.next_subject()
		logic.troop_events(u if guard == 1 else null)
		if u == null or logic.is_over() or u is XActor:
			break
		t = Time.get_ticks_usec()
		var c := logic.decide(u)
		logic.act(u, c[0], c[1])
		pre.append(_ms(t))
	row.enemy_pre = pre
	row.to_cmd = _ms(t0)
	logic.end_battle(0)
	emit(row)
	XState.current = null


## 开战状态整批（同 _battle_start_states：XActor.batch_begin/end 包住），每人 T785_NSTATES 个带特性的开战状态
func _batch_case(rep: int) -> void:
	var n := int(OS.get_environment("T785_NSTATES")) if OS.get_environment("T785_NSTATES") != "" else 25
	var s := _state()
	var logic := XBattleLogic.new()
	logic.setup(22, s)
	var ids := []
	for id in range(10, 6000):
		var r := XDB.rec("States", id)
		if r.is_empty() or int(r.get("restriction", 0)) != 0 or not bool(r.get("removeAtBattleEnd", false)) or (r.get("traits", []) as Array).is_empty():
			continue
		ids.append(id)
		if ids.size() >= n:
			break
	var t := Time.get_ticks_usec()
	XActor.batch_begin()
	for a in logic.actors:
		for id in ids:
			logic._state_add(a, id)
	XActor.batch_end()
	var add_ms := _ms(t)
	t = Time.get_ticks_usec()
	for a in logic.actors:
		a.param_mark_dirty()
		for k in 8:
			a.param(k)
	var read_ms := _ms(t)
	t = Time.get_ticks_usec()
	logic.start_turn()
	logic.take_turn_start_logs()
	var st_ms := _ms(t)
	emit({"kind": "batch", "rep": rep, "n": ids.size(), "add": add_ms, "read": read_ms, "start_turn": st_ms, "states": logic.actors.map(func(a): return a.state_ids.size())})
	logic.end_battle(0)
	XState.current = null
