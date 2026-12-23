extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T760】炭治郎（93 号）日之呼吸／水之呼吸 33 招重构：Boss 实战对标同档强者（28F 镇元子、31F 女娲，5 种子零剔除）。
## 仅量数，不入顶层 tests/。运行（走 占槽.py）：
##   python3 03_再刷重制_Godot/07_开发环境/占槽.py --label "T760 boss bench" -- \
##     03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 \
##     -s res://tests/test_main_loop.gd res://tests/virtual_player/t760_tanjiro_boss_bench.tscn -- --out=<json>

const SUN_SKILLS := [7113, 7097, 7098, 7099, 7100, 7101, 7102, 7103, 7104, 7105, 7106, 7107, 7108, 7110]
const WATER_SKILLS := [7112, 7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129]
const ALL_33 := [7113, 7097, 7098, 7099, 7100, 7101, 7102, 7103, 7104, 7105, 7106, 7107, 7108, 7110,
	7112, 7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129, 7130, 7131, 7132]
const T760_STATES := [10835, 10836, 10837, 1619, 1620, 1621, 2421]
const BENCH_SEEDS := [1, 2, 3, 4, 5]
const BENCH_FLOORS := [28, 31]
const BENCH_MAX_TURNS := 10
const FIXED_MATES := [13, 127, 96]
const FIXED_ROLES := ["输出", "坦克", "辅助", "辅助"]
const FIXED_HELPER := 71

var _branch_to_teach: Array = []
var only_keys: Array = []
var bench_seeds: Array = BENCH_SEEDS.duplicate()
var bench_floors: Array = BENCH_FLOORS.duplicate()
var bench_max_turns := BENCH_MAX_TURNS
var trace_steps := false


class BenchLogic extends VPLogic:
	var focus_aid := 0
	var focus_dmg := 0.0
	var cur_turn_dmg := 0.0
	var turn_dmgs: Array = []
	var casts: Dictionary = {}
	var hits_by_skill: Dictionary = {}
	var trace_hits := false

	func start_turn() -> void:
		super()
		cur_turn_dmg = 0.0

	func end_turn() -> Array:
		turn_dmgs.append(cur_turn_dmg)
		return super()

	func execute(u: XBattler, skill: Dictionary, target: XBattler = null, forcing := false, streaming := false) -> Array:
		var is_focus := u is XActor and int((u as XActor).actor_id) == focus_aid and not skill.is_empty()
		if is_focus:
			var sid := str(int(skill.get("id", 0)))
			casts[sid] = int(casts.get(sid, 0)) + 1
		var logs := super(u, skill, target, forcing, streaming)
		if is_focus and trace_hits:
			for x in logs:
				if x is Dictionary and str(x.get("type", "")) in ["hit", "miss", "evade"]:
					var tt = x.get("target")
					print("    [hit] t=%d sid=%d type=%s hp=%s res=%s sh=%s hp_after=%s" % [turn, int(skill.get("id", 0)), str(x.get("type", "")), str(x.get("hp", "?")), str(x.get("result", {})), str(tt.shield if tt != null else -1), str(tt.hp if tt != null else -1)])
					if tt is XEnemy and float(x.get("hp", 0)) == 0.0:
						var dbg := XDamage.calculate(skill, u, tt, {"preview": true, "tianqi_logic": self})
						print("      [calc_dbg] sid=%d val=%s row=%s" % [int(skill.get("id", 0)), str(dbg.get("value")), JSON.stringify(dbg.get("breakdown", {}).get("row", {}))])
		return logs

	func _execute_hp_damage(u: XBattler, t: XBattler, value: float, drain: bool) -> float:
		var before := float(t.hp)
		var res := super(u, t, value, drain)
		if t is XEnemy and u is XActor and int((u as XActor).actor_id) == focus_aid:
			var delta := maxf(0.0, before - float(t.hp))
			focus_dmg += delta
			cur_turn_dmg += delta
		return res

	func gain_hp(b: XBattler, amount: float) -> void:
		var before := float(b.hp)
		super(b, amount)
		if b is XEnemy and amount < 0.0:
			var act := XImportedBalance.acting_battler()
			if act is XActor and int((act as XActor).actor_id) == focus_aid:
				var delta := maxf(0.0, before - float(b.hp))
				focus_dmg += delta
				cur_turn_dmg += delta

	func sequence_gain(t: XBattler, kind: String, value: float, subject: XBattler = null, resources: XResourceContext = null) -> float:
		var before := float(t.hp)
		var res := super(t, kind, value, subject, resources)
		if kind == "HP" and t is XEnemy and subject is XActor and int((subject as XActor).actor_id) == focus_aid:
			var delta := maxf(0.0, before - float(t.hp))
			focus_dmg += delta
			cur_turn_dmg += delta
		return res


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t760_tanjiro_boss_bench"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--only="):
			only_keys = Array(a.substr(7).split(","))
		elif a.begins_with("--seeds="):
			bench_seeds = Array(a.substr(8).split(",")).map(func(x): return int(x))
		elif a.begins_with("--floors="):
			bench_floors = Array(a.substr(9).split(",")).map(func(x): return int(x))
		elif a == "--trace":
			trace_steps = true
		elif a.begins_with("--max-turns="):
			bench_max_turns = maxi(1, int(a.substr(12)))
	_run.call_deferred()


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, forced_set := "") -> Array:
	if int(a.actor_id) == 93 and not _branch_to_teach.is_empty():
		for sid in _branch_to_teach:
			if not a.skill_ids.has(int(sid)):
				a.learn_skill(int(sid))
		a.param_mark_dirty()
		a.refresh_passive()
	return super(s, a, tpl, diff, role, f, lv, rng, qstream, forced_set)


func _strip_t760_in_memory() -> void:
	XTianqiSkills.reload_table()
	var d := XTianqiSkills.data()
	var sk: Dictionary = d.get("skills", {})
	for sid in ALL_33:
		sk.erase(str(sid))
		XTianqiSkills._skills.erase(int(sid))
	var st: Dictionary = d.get("states", {})
	for stid in T760_STATES:
		st.erase(str(stid))
		XTianqiSkills._states.erase(int(stid))
	XTianqiSkills._recs.clear()
	XTianqiSkills._state_recs.clear()
	XActor.skills_touch()


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t760_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t760_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = bench_max_turns

	var candidates := [
		{"key": "93_sun_after", "aid": 93, "branch": SUN_SKILLS, "before": false},
		{"key": "93_water_after", "aid": 93, "branch": WATER_SKILLS, "before": false},
		{"key": "93_sun_before", "aid": 93, "branch": SUN_SKILLS, "before": true},
		{"key": "93_water_before", "aid": 93, "branch": WATER_SKILLS, "before": true},
		{"key": "1_gou", "aid": 1, "branch": [], "before": false},
		{"key": "92_yae", "aid": 92, "branch": [], "before": false},
		{"key": "148_ichigo", "aid": 148, "branch": [], "before": false},
		{"key": "150_kirito", "aid": 150, "branch": [], "before": false},
		{"key": "154_shana", "aid": 154, "branch": [], "before": false},
	]

	var summary := {}
	for fl in bench_floors:
		summary[str(fl)] = {}
		print("\n=== FLOOR %d (jiusi / template B / Lv75 / %d seeds) ===" % [fl, bench_seeds.size()])
		for cand in candidates:
			if not only_keys.is_empty() and not only_keys.has(str(cand.key)):
				continue
			if bool(cand.before):
				_strip_t760_in_memory()
			else:
				XTianqiSkills.reload_table()
			_branch_to_teach = cand.branch
			var rows := []
			for sd in bench_seeds:
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(tmp_crown)
				var tinfo := {"field": [int(cand.aid)] + FIXED_MATES, "roles": FIXED_ROLES, "helper": FIXED_HELPER}
				var built := _build_state("B", "jiusi", tinfo, fl, 75, "war", 20261222 + fl * 100 + sd)
				var t1 := Time.get_ticks_msec()
				if trace_steps:
					print("  [trace] fl=%d %s s=%d build=%dms" % [fl, str(cand.key), sd, t1 - t0])
				var s: XState = built.state
				var a0 := s.actor(int(cand.aid))
				var stats_snap := {"atk": roundi(a0.param(2)), "mat": roundi(a0.param(4)), "agi": roundi(a0.param(6)), "mhp": roundi(a0.mhp)}
				var logic := BenchLogic.new()
				logic.focus_aid = int(cand.aid)
				logic.trace_hits = trace_steps
				var r := _fight_d271_floor(s, fl, "war", 20261222 + fl * 100 + sd, logic)
				var t2 := Time.get_ticks_msec()
				if trace_steps:
					print("  [trace] fl=%d %s s=%d fight=%dms turns=%d won=%s casts=%s" % [fl, str(cand.key), sd, t2 - t1, int(r.turns), str(r.won), JSON.stringify(logic.casts)])
				if logic.cur_turn_dmg > 0.0 and logic.turn_dmgs.size() < int(r.turns):
					logic.turn_dmgs.append(logic.cur_turn_dmg)
				var t_played := maxi(1, int(r.turns))
				var max_t := 0.0
				for v in logic.turn_dmgs:
					max_t = maxf(max_t, float(v))
				rows.append({
					"seed": sd,
					"won": bool(r.won),
					"turns": int(r.turns),
					"slot0_dmg": roundi(logic.focus_dmg),
					"dmg_per_turn": roundi(logic.focus_dmg / float(t_played)),
					"max_turn_dmg": roundi(max_t),
					"casts": logic.casts,
					"stats": stats_snap,
				})
			var dpts := rows.map(func(x): return float(x.dmg_per_turn))
			dpts.sort()
			var maxs := rows.map(func(x): return float(x.max_turn_dmg))
			maxs.sort()
			var wins := rows.filter(func(x): return bool(x.won)).size()
			var avg_dpt := 0.0
			for v in dpts:
				avg_dpt += v
			avg_dpt /= float(dpts.size())
			var avg_turns := 0.0
			for x in rows:
				avg_turns += float(x.turns)
			avg_turns /= float(rows.size())
			var cast_sum := {}
			for x in rows:
				for k in x.casts:
					cast_sum[k] = int(cast_sum.get(k, 0)) + int(x.casts[k])
			var agg := {
				"wins": wins,
				"n": rows.size(),
				"avg_turns": snappedf(avg_turns, 0.1),
				"dpt_mean": roundi(avg_dpt),
				"dpt_median": roundi(dpts[dpts.size() / 2]),
				"dpt_min": roundi(dpts[0]),
				"dpt_max": roundi(dpts[-1]),
				"max_turn_median": roundi(maxs[maxs.size() / 2]),
				"stats_s1": rows[0].stats,
				"casts_total": cast_sum,
				"seeds": rows,
			}
			summary[str(fl)][str(cand.key)] = agg
			print("  %-16s | win=%d/%d turns=%.1f | DPT med=%8d mean=%8d [%d..%d] | maxT=%8d | atk=%d mat=%d agi=%d | casts=%s" % [
				str(cand.key), wins, rows.size(), avg_turns, agg.dpt_median, agg.dpt_mean, agg.dpt_min, agg.dpt_max,
				agg.max_turn_median, rows[0].stats.atk, rows[0].stats.mat, rows[0].stats.agi, JSON.stringify(cast_sum)
			])

	XTianqiSkills.reload_table()
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify(summary, "  "))
			fh.close()
	print("T760_BENCH_DONE")
	get_tree().quit.call_deferred(0)
