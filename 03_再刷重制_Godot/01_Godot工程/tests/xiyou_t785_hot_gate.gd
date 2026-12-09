extends Node
## 【cc·T785·未经审查】0.05.01 开战／出招前变慢（玩家反馈）：XActor.GATE_HOIST 开关两态逐项相同＋改前改后耗时；XBattlePerf 开战耗时记录。
## - equip_list：W93 排除一次调用判一次（利姆露 <75 级带 W93、≥75 级、别的角色、天启篇四种）；
## - XBattler._states_memo_xiyou_tag：档位只判一次（西游档、天启篇、无当前档）；
## - XRimuru.param_rate／passive_cache：先比角色号（利姆露学了乌列尔、强化石点数）；
## - XDB._rec_xiyou：麒麟星、利姆露两层按号记下的位逐表逐号等于现算 touches()，开关两态取到的记录逐号相同；
## - 整场：流萤、三霄、嫦娥（玩家反馈的队伍）两种敌群三回合自动战斗＋收场，开关两态整份日志相同；
## - 耗时：同一角色热路径开关两态各量一次（只打印，不按时间断言）；
## - XBattlePerf：FORCE 下记点、长帧、收场写文件、只留 KEEP 场；天启篇不记；ENABLED＝false 不写。
var results := []
const PARTY := [179, 100, 101, 102, 156]


func _ready() -> void:
	_run.call_deferred()


func check(label: String, ok: bool, detail = null) -> void:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail))


func _run() -> void:
	XSave.dir_override = "user://test_xiyou_t785_hot_gate"
	XConfig.path_override = XSave.dir().path_join("options.json")
	_equip_list_cases()
	_memo_tag_cases()
	_rimuru_hooks()
	_rec_cases()
	_battle_same()
	_timings()
	_perf_log()
	XActor.GATE_HOIST = true
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size(), "results": results}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _state(diff := 9) -> XState:
	var s := XState.new_game(diff, 1, [8])
	XState.current = s
	s.actor_max_level = 99
	s.random_master = XRandomStream.hex64(20261209)
	return s


## 利姆露直接穿上 W93（绕过穿戴等级，模拟旧档没卸下的低级专武）
func _rimuru_w93(s: XState, level: int) -> XActor:
	var a := s.actor(XRimuru.ACTOR)
	a.change_level_mv(level)
	var before := s.gear.size()
	s.gain_gear("weapon", XRimuru.WPN_ETERNAL, 1)
	if s.gear.size() > before:
		var w: Dictionary = s.gear[-1]
		s.gear.erase(w)
		a.equips[0] = w
	a.param_mark_dirty()
	return a


func _views(a: XActor) -> Array:
	var out := []
	for on in [true, false]:
		XActor.GATE_HOIST = on
		out.append(a.equip_list().map(func(e): return [str(e.get("kind", "")), int(e.get("base", e.get("id", 0)))]))
	XActor.GATE_HOIST = true
	return out


func _equip_list_cases() -> void:
	var s := _state()
	var low := _rimuru_w93(s, 60)
	var v := _views(low)
	check("w93_low_same", v[0] == v[1], v)
	check("w93_low_excluded", not (v[0] as Array).any(func(x): return x[0] == "weapon" and x[1] == XRimuru.WPN_ETERNAL), v[0])
	var s2 := _state()
	var high := _rimuru_w93(s2, 99)
	var v2 := _views(high)
	check("w93_high_same", v2[0] == v2[1], v2)
	check("w93_high_kept", (v2[0] as Array).any(func(x): return x[0] == "weapon" and x[1] == XRimuru.WPN_ETERNAL), v2[0])
	var other := s2.actor(PARTY[0])
	var v3 := _views(other)
	check("other_actor_same", v3[0] == v3[1], v3)
	# 天启篇：低级 W93 不排除（xiyou_save_on 假），两态相同
	var s3 := _state()
	var low3 := _rimuru_w93(s3, 60)
	s3.flags["tianqi"] = {"rules": 1}
	var v4 := _views(low3)
	check("tianqi_same", v4[0] == v4[1] and (v4[0] as Array).any(func(x): return x[1] == XRimuru.WPN_ETERNAL), v4)
	XState.current = null


func _tags() -> Array:
	var out := []
	for on in [true, false]:
		XActor.GATE_HOIST = on
		out.append(XBattler._states_memo_xiyou_tag())
	XActor.GATE_HOIST = true
	return out


func _memo_tag_cases() -> void:
	XState.current = null
	var t0 := _tags()
	check("tag_no_state", t0[0] == t0[1] and t0[0] == 0, t0)
	var s := _state()
	var t1 := _tags()
	check("tag_xiyou", t1[0] == t1[1] and t1[0] == 15, t1)
	var keep := [XRimuru.REWORK, XQilinxing.ENABLED]
	XRimuru.REWORK = false
	XQilinxing.ENABLED = false
	var t2 := _tags()
	check("tag_switches_off", t2[0] == t2[1] and t2[0] == 3, t2)
	XRimuru.REWORK = keep[0]
	XQilinxing.ENABLED = keep[1]
	s.flags["tianqi"] = {"rules": 1}
	var t3 := _tags()
	check("tag_tianqi", t3[0] == t3[1] and t3[0] == 0, t3)
	XState.current = null


func _rimuru_hooks() -> void:
	var s := _state()
	var r := s.actor(XRimuru.ACTOR)
	if not r.skill_ids.has(XRimuru.SK_URIEL):
		r.learn_skill(XRimuru.SK_URIEL)
	s.flags[XRimuru.FLAG_STONE_PTS] = 40
	var other := s.actor(PARTY[0])
	var rows := []
	for on in [true, false]:
		XActor.GATE_HOIST = on
		var row := []
		for a in [r, other]:
			for i in 8:
				row.append(XRimuru.param_rate(a, i))
			var c := {"skillPass": {}}
			XRimuru.passive_cache(a, c)
			row.append(JSON.stringify(c))
		rows.append(row)
	XActor.GATE_HOIST = true
	check("rimuru_hooks_same", rows[0] == rows[1], rows)
	check("rimuru_uriel_applies", float(rows[0][3]) > 1.0 and float(rows[0][8 + 1 + 3]) == 1.0, rows[0])
	XState.current = null


const REC_TABLES := ["Actors", "Classes", "Skills", "Weapons", "Armors", "Enemies", "States", "Troops"]


func _rec_cases() -> void:
	_state()
	XDB._new_touch.clear()
	var bad := []
	var touched := 0
	var applied := 0
	for name in REC_TABLES:
		var t: Array = XDB.table(name)
		for id in range(1, t.size()):
			XActor.GATE_HOIST = false
			var off: Dictionary = XDB.rec(name, id)
			XActor.GATE_HOIST = true
			var on: Dictionary = XDB.rec(name, id)
			var want := (1 if XQilinxing.touches(name, id) else 0) | (2 if XRimuru.touches(name, id) else 0) | (8 if XRaven.touches(name, id) else 0)
			var pb: PackedByteArray = XDB._new_touch.get(name, PackedByteArray())
			var got := (pb[id] & 11) if id < pb.size() and pb[id] & 4 else -1
			if t[id] != null and got != want:
				bad.append(["bits", name, id, got, want])
			if on != off:
				bad.append(["rec", name, id])
			if want != 0:
				touched += 1
				if t[id] != null and not is_same(on, t[id]):
					applied += 1
	check("rec_bits_and_same", bad.is_empty(), bad.slice(0, 10))
	# 防再犯：GATE_HOIST 开／关与慢路（XIYOU_REC_FAST = false）对全部技能记录经 _rec_xiyou／rec 的结果逐条相同
	var skill_bad := []
	var skills: Array = XDB.table("Skills")
	for id in range(1, skills.size()):
		if skills[id] == null:
			continue
		XDB.XIYOU_REC_FAST = false
		var slow: Dictionary = XDB.rec("Skills", id)
		XDB.XIYOU_REC_FAST = true
		XActor.GATE_HOIST = false
		var fast_off: Dictionary = XDB._rec_xiyou("Skills", id, skills)
		XActor.GATE_HOIST = true
		var fast_on: Dictionary = XDB._rec_xiyou("Skills", id, skills)
		if fast_on != fast_off or fast_on != slow:
			skill_bad.append(id)
	XDB.XIYOU_REC_FAST = true
	XActor.GATE_HOIST = true
	check("rec_skills_hoist_and_slow_same", skill_bad.is_empty(), skill_bad.slice(0, 10))
	# 三家都有快路会改的记录（麒麟星技能／状态／武器／护甲／敌人，利姆露职业／技能／武器／护甲，渡鸦技能 10122／10137），改写确实生效
	check("rec_touched_applied", touched >= 20 and applied >= 10, [touched, applied])
	XState.current = null


func _plain(v, logic: XBattleLogic):
	if v is XBattler:
		return logic.stable_id(v)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[str(_plain(k, logic))] = _plain(v[k], logic)
		return out
	if v is Array:
		return v.map(func(x): return _plain(x, logic))
	if v is Object:
		return "<%s>" % v.get_class()
	if v is Callable:
		return "<callable>"
	return v


func _battle_party() -> XState:
	var s := _state()
	s.party.clear()
	s.battle_slots.clear()
	for id in PARTY:
		s.add_actor(id)
	for id in s.party:
		var a := s.actor(id)
		a.change_level_mv(99)
		a.refresh_passive()
		a.recover_all()
	return s


func _battle(troop: int) -> String:
	var s := _battle_party()
	var logic := XBattleLogic.new()
	logic.setup(troop, s)
	for e in logic.enemies:
		e._rates[0] *= 1000
		e.recover_all()
	logic.auto = true
	var journal := [_plain(logic.views(), logic)]
	for round_index in 3:
		logic.start_turn()
		journal.append(_plain(logic.take_turn_start_logs(), logic))
		var count := 0
		while count < 40:
			var u := logic.next_subject()
			if u == null:
				break
			count += 1
			var cmd := logic.decide(u)
			journal.append([logic.stable_id(u), int(cmd[0].id) if cmd[0] != null else 0, _plain(logic.act(u, cmd[0], cmd[1]), logic)])
		journal.append(_plain(logic.end_turn(), logic))
		if logic.is_over():
			break
	logic.end_battle(0)
	journal.append([logic.random.snapshot(), s.members().map(func(a): return [a.hp, a.mp, a.tp, a.mhp, a.mmp, a.state_ids.duplicate()])])
	XState.current = null
	return JSON.stringify(journal)


func _battle_same() -> void:
	for troop in [2, 22]:
		XActor.GATE_HOIST = true
		var on := _battle(troop)
		XActor.GATE_HOIST = false
		var off := _battle(troop)
		XActor.GATE_HOIST = true
		check("battle_same_%d" % troop, on == off and on.length() > 1000, [on.length(), off.length(), on.sha256_text(), off.sha256_text()])


func _hot(a: XActor) -> Dictionary:
	var row := {}
	var t := Time.get_ticks_usec()
	for i in 20000:
		a.equip_list()
	row.equip_list_20k = (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	for i in 20000:
		a.states()
	row.states_20k = (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	for i in 5000:
		a.skills()
	row.skills_5k = (Time.get_ticks_usec() - t) / 1000.0
	t = Time.get_ticks_usec()
	for i in 300:
		a.param_mark_dirty()
		a.param_refresh()
	row.param_refresh_300 = (Time.get_ticks_usec() - t) / 1000.0
	return row


func _timings() -> void:
	var s := _battle_party()
	var a := s.actor(102)
	var rows := {}
	for on in [false, true, false, true]:
		XActor.GATE_HOIST = on
		rows["on" if on else "off"] = _hot(a)
	XActor.GATE_HOIST = true
	print("T785 timings ", JSON.stringify(rows))
	check("timings_ran", rows.size() == 2)
	XState.current = null


func _perf_log() -> void:
	var path := XSave.dir().path_join(XBattlePerf.FILE)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var s := _state()
	XBattlePerf.FORCE = true
	XBattlePerf.begin(2)
	check("perf_active", XBattlePerf.active())
	XBattlePerf.mark("snapshot")
	XBattlePerf.begin(2, true)  # 战斗画面补开：已在记就接着记
	XBattlePerf.mark("logic_setup")
	XBattlePerf.frame()
	OS.delay_msec(60)
	XBattlePerf.frame()
	for i in 5:
		XBattlePerf.mark_act("cmd", "a%d" % i)
		XBattlePerf.act_done()
	XBattlePerf.finish()
	check("perf_inactive_after", not XBattlePerf.active())
	var j := JSON.new()
	var ok := FileAccess.file_exists(path) and j.parse(FileAccess.get_file_as_string(path)) == OK and j.data is Array and (j.data as Array).size() == 1
	check("perf_file", ok)
	if ok:
		var rec: Dictionary = j.data[0]
		var names: Array = (rec.marks as Array).map(func(m): return str(m[0]))
		check("perf_marks", names.has("snapshot") and names.has("logic_setup") and str(rec.from) == "map" and names.filter(func(n): return n.begins_with("cmd:")).size() == XBattlePerf.MAX_ACTS, names)
		check("perf_long_frame", (rec.long as Array).size() == 1 and float(rec.long[0][1]) >= XBattlePerf.LONG_MS, rec.long)
	for i in XBattlePerf.KEEP + 3:
		XBattlePerf.begin(3)
		XBattlePerf.finish()
	j = JSON.new()
	check("perf_keep", j.parse(FileAccess.get_file_as_string(path)) == OK and (j.data as Array).size() == XBattlePerf.KEEP)
	# 天启篇不记
	s.flags["tianqi"] = {"rules": 1}
	XBattlePerf.begin(2)
	check("perf_tianqi_off", not XBattlePerf.active())
	s.flags.erase("tianqi")
	# 回退：不记不写
	XBattlePerf.ENABLED = false
	DirAccess.remove_absolute(path)
	XBattlePerf.begin(2)
	XBattlePerf.finish()
	check("perf_rollback", not XBattlePerf.active() and not FileAccess.file_exists(path))
	XBattlePerf.ENABLED = true
	# 不开 FORCE（本机工程、测试）不记
	XBattlePerf.FORCE = false
	XBattlePerf.begin(2)
	check("perf_dev_off", not XBattlePerf.active() or OS.get_environment("XIYOU_BATTLE_PERF") == "1")
	XBattlePerf.finish()
	XState.current = null
