extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T876：限时状态去掉永久标记前后，同种子各打一场守层者（台子照 T850：九死档 B 模板、75 级、队友 13／127／96、助力 71）。
## 「改前」在内存里把这批状态的 Permanent 从改写表 note_remove 里拿掉，别的一字不动。
## 用法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd \
##   res://tests/virtual_player/t876_boss_bench.tscn -- --actors=109,117 [--seeds=1,2,3] [--floor=28] --out=<json>

const IDS := [414, 968, 970, 974, 1020, 1021, 1043, 1096, 1121, 1124, 1129, 1130, 1131, 1133, 1134, 1135, 1139, 1140, 1141, 1145, 1148, 1160, 1182, 1183, 1184, 1187,
	1307, 1312, 1521, 1523, 1527, 1528, 1564, 1565, 1566, 1567, 1568, 1570, 1571, 1582, 1584, 1664, 1686, 1753, 1756, 1759, 1811, 1812, 1823, 1825, 1828, 1831,
	2015, 2016, 2031, 2032, 2033, 2036, 10821, 10823, 10825]
const MATES := [13, 127, 96]
const ROLES := ["输出", "坦克", "辅助", "辅助"]
var bench_actors: Array = []
var bench_teams: Array = []  # --teams=72-61-84-96,…：四个人都是带这批状态的，按各自定位配装；不给就用 --actors＋固定队友
var bench_seeds: Array = [1, 2, 3]
var bench_floor := 28
var order: Array = [true, false]  # --order=old,old,new：头一个之外再放一次「改前」就是空白对照
var trace_path := ""


class BenchLogic extends VPLogic:
	var focus_aid := 0
	var focus_dmg := 0.0
	var team_dmg := 0.0
	var by_actor := {}  # 每人伤害
	var trace: Array = []  # 每次行动：谁、放什么、打完全场血量
	var died := 0  # 我方被打倒几次
	var died_holding := 0  # 倒下那一刻身上带着这批状态（改前会留在身上，改后随倒下清掉）

	func execute(u: XBattler, skill: Dictionary, target: XBattler = null, forcing := false, streaming := false) -> Array:
		var held := actors.filter(func(a): return a.is_alive() and a.state_ids.any(func(x): return int(x) in IDS))
		var up := actors.filter(func(a): return a.is_alive())
		var res := super(u, skill, target, forcing, streaming)
		died += up.filter(func(a): return a.is_dead()).size()
		died_holding += held.filter(func(a): return a.is_dead()).size()
		trace.append("%s %s %s" % [u.display_name(), skill.get("id", 0), (actors + enemies).map(func(b): return [int(b.hp), b.state_ids.duplicate()])])
		return res

	func _note(u, t: XBattler, before: float) -> void:
		if t is XEnemy and u is XActor:
			var d := maxf(0.0, before - float(t.hp))
			team_dmg += d
			by_actor[int(u.actor_id)] = float(by_actor.get(int(u.actor_id), 0.0)) + d
			if int(u.actor_id) == focus_aid:
				focus_dmg += d

	func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
		var before := float(t.hp)
		var res := super(u, t, value, drain)
		_note(u, t, before)
		return res

	func gain_hp(b: XBattler, amount: float) -> void:
		var before := float(b.hp)
		super(b, amount)
		if amount < 0.0:
			_note(XImportedBalance.acting_battler(), b, before)

	func sequence_gain(t: XBattler, kind: String, value: float, subject: XBattler = null, resources: XResourceContext = null) -> float:
		var before := float(t.hp)
		var res := super(t, kind, value, subject, resources)
		if kind == "HP":
			_note(subject, t, before)
		return res


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t876_boss_bench"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--actors="):
			bench_actors = Array(a.substr(9).split(",")).map(func(x): return int(x))
		elif a.begins_with("--seeds="):
			bench_seeds = Array(a.substr(8).split(",")).map(func(x): return int(x))
		elif a.begins_with("--teams="):
			bench_teams = Array(a.substr(8).split(",")).map(func(x): return Array(x.split("-")).map(func(y): return int(y)))
		elif a.begins_with("--order="):
			order = Array(a.substr(8).split(",")).map(func(x): return x == "old")
		elif a.begins_with("--trace="):
			trace_path = a.substr(8)
		elif a.begins_with("--floor="):
			bench_floor = int(a.substr(8))
	_run.call_deferred()


func _table(old: bool) -> void:
	XTianqiSkills.reload_table()
	XTianqiSkills.data()
	if old:
		for id in IDS:
			(XTianqiSkills._states[id].note_remove as Array).erase("Permanent")
	assert(XDB.rec("States", 1096).meta.has("Permanent") == old or not XTianqiSkills.cards_on())


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t876_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t876_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 10
	var rows := []
	if bench_teams.is_empty():
		bench_teams = bench_actors.map(func(x): return [x] + MATES.map(func(m): return m if m != x else 12))
	for team in bench_teams:
		var aid: int = team[0]
		var roles: Array = ROLES if not bench_actors.is_empty() else team.map(func(x): return TB.role_of(x))
		for sd in bench_seeds:
			for old in order:
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(tmp_crown)
				_table(old)
				var s0 := 20261223 + bench_floor * 100 + int(sd)
				var built := _build_state("B", "jiusi", {"field": team.duplicate(), "roles": roles, "helper": 71}, bench_floor, 75, "war", s0)
				var tagged: bool = XDB.rec("States", 1096).meta.has("Permanent")
				var logic := BenchLogic.new()
				logic.focus_aid = aid
				var r := _fight_d271_floor(built.state, bench_floor, "war", s0, logic)
				var row := {"actor": aid, "seed": sd, "old": old, "tagged": tagged, "won": bool(r.won), "turns": int(r.turns), "focus": roundi(logic.focus_dmg),
					"team": roundi(logic.team_dmg), "by": logic.by_actor, "died": logic.died, "died_holding": logic.died_holding, "ms": Time.get_ticks_msec() - t0}
				rows.append(row)
				if trace_path != "":
					var tf := FileAccess.open("%s_%d_%d_%d.txt" % [trace_path, aid, sd, rows.size()], FileAccess.WRITE)
					tf.store_string("\n".join(logic.trace))
					tf.close()
				print("T876_BOSS " + JSON.stringify(row))
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	print("T876_BOSS_DONE")
	get_tree().quit.call_deferred(0)
