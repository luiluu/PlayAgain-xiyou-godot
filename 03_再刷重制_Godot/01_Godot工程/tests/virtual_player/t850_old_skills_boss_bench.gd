extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T850：老招改写后的守层者实战（28 层、九死档 B 模板、75 级；台子照 T760 炭治郎那份）。每人两组：学了事件招／没学，看有没有离谱。
## 用法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd \
##   res://tests/virtual_player/t850_old_skills_boss_bench.tscn -- --seeds=1,2,3 [--floors=28] [--only=87,91] --out=<json>

const LEARN := {87: [5844, 5843, 5847, 5848, 5849, 5852, 5853, 5854], 91: [7470, 7480], 103: [7088, 7091], 58: [6140, 6132, 6128, 6129, 6130, 6131],
	12: [2839, 2840], 88: [5889, 5890, 5882], 41: [3705, 3700, 2843], 42: [2841, 3700], 43: [3704, 3700], 44: [3701, 3700]}
## --focus：拿掉同类的老主招，逼 AI 用改写的招（平时它多半挑旧招，看不出新招有没有离谱）；鼬直接按已觉醒摆
const FOCUS_DROP := {12: [318], 41: [1153, 1154, 1155], 42: [1158, 1159], 88: [10725, 5888], 103: [7090, 10735], 91: [7465, 7466, 7467, 7472, 7473], 58: [2108, 2115, 10711]}
const FOCUS_ADD := {91: [7481, 7471, 7476]}
const MATES := [13, 127, 96]
const ROLES := ["输出", "坦克", "辅助", "辅助"]
var only: Array = []
var bench_seeds: Array = [1, 2, 3]
var bench_floors: Array = [28]
var _teach: Array = []
var focus := false


class BenchLogic extends VPLogic:
	var focus_aid := 0
	var focus_dmg := 0.0
	var cur_turn_dmg := 0.0
	var turn_dmgs: Array = []
	var casts: Dictionary = {}
	var hits_by_skill: Dictionary = {}

	func start_turn() -> void:
		super()
		cur_turn_dmg = 0.0

	func end_turn() -> Array:
		turn_dmgs.append(cur_turn_dmg)
		return super()

	func execute(u: XBattler, skill: Dictionary, target: XBattler = null, forcing := false, streaming := false) -> Array:
		if u is XActor and int((u as XActor).actor_id) == focus_aid and not skill.is_empty():
			var sid := str(int(skill.get("id", 0)))
			casts[sid] = int(casts.get(sid, 0)) + 1
		return super(u, skill, target, forcing, streaming)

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
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t850_old_skills_boss_bench"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(",")).map(func(x): return int(x))
		elif a == "--focus":
			focus = true
		elif a.begins_with("--seeds="):
			bench_seeds = Array(a.substr(8).split(",")).map(func(x): return int(x))
		elif a.begins_with("--floors="):
			bench_floors = Array(a.substr(9).split(",")).map(func(x): return int(x))
	_run.call_deferred()


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, forced_set := "") -> Array:
	if LEARN.has(int(a.actor_id)) and not _teach.is_empty():
		for sid in _teach:
			if not a.skill_ids.has(int(sid)):
				a.learn_skill(int(sid))
		if _teach.has(5882):
			a.forget_skill(5877)
		if focus:
			for sid in FOCUS_ADD.get(int(a.actor_id), []):
				a.learn_skill(sid)
			for sid in FOCUS_DROP.get(int(a.actor_id), []):
				a.forget_skill(sid)
		if int(a.actor_id) == 58:
			s.set_variable(375, 20)
		a.param_mark_dirty()
		a.refresh_passive()
	return super(s, a, tpl, diff, role, f, lv, rng, qstream, forced_set)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t850_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t850_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 10
	var rows := []
	for fl in bench_floors:
		for aid in LEARN:
			if not only.is_empty() and not only.has(aid):
				continue
			if focus and not FOCUS_DROP.has(aid):
				continue
			for learned in ([true] if focus else [true, false]):
				_teach = LEARN[aid] if learned else []
				for sd in bench_seeds:
					_reset_crown_file(tmp_crown)
					var built := _build_state("B", "jiusi", {"field": [aid] + MATES, "roles": ROLES, "helper": 71}, fl, 75, "war", 20261222 + fl * 100 + sd)
					var logic := BenchLogic.new()
					logic.focus_aid = aid
					var r := _fight_d271_floor(built.state, fl, "war", 20261222 + fl * 100 + sd, logic)
					var row := {"floor": fl, "actor": aid, "learned": learned, "seed": sd, "won": bool(r.won), "turns": int(r.turns),
						"dpt": roundi(logic.focus_dmg / float(maxi(1, int(r.turns)))), "casts": logic.casts}
					rows.append(row)
					print("T850_BOSS " + JSON.stringify(row))
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify(rows, " "))
			fh.close()
	print("T850_BOSS_DONE")
	get_tree().quit.call_deferred(0)
