extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【小A·T984】全员重量 · 组 B 台子（首领实战＋生存底数＋T945 九死/银角/四骑士＋屠苏璇 13 级护盾＋T878 酒剑仙/金狐＋T978 吸血统计）。
## 复用 t867_boss_bench / t945_boss_bench 口径，不改游戏逻辑。
## 参数：
##   --suite=rep|t945|shield|t878（默认 rep）  --part=k-n  --actors=...  --floors=28,31,36  --seeds=1-5  --max-turns=25
##   --allow-pre-merge（未合 T977/T978/T718 时允许跑基线，缺字段记 null 不按 0 算）  --out=<json>

const PF := preload("res://tests/virtual_player/t984_preflight.gd")

## 36 位代表角色（覆盖三档与清账重点离群人）
const REP_ACTORS := [
	1, 9, 18, 21, 48, 49, 54, 60, 78, 89, 93, 95, 97, 98, 99, 102, 107, 108,
	147, 152, 156, 167, 168, 169, 170, 171, 172, 173, 174, 176, 177, 179, 180, 181, 182, 183,
]
const T945_TEAMS := [
	{"name": "t0", "field": [163, 122, 131, 100], "roles": ["输出", "输出", "坦克", "辅助"], "helper": 106},
	{"name": "t1", "field": [91, 25, 5, 100], "roles": ["输出", "输出", "输出", "辅助"], "helper": 131},
	{"name": "t2", "field": [60, 128, 123, 100], "roles": ["坦克", "输出", "输出", "辅助"], "helper": 131},
]

var suite := "rep"
var allow_pre_merge := false
var part := [0, 1]
var seed_single := 0


class BossBench extends Bench:
	var lifesteal_heal := 0.0
	var max_shield := 0.0
	var shield_turns := 0
	var back := 0.0
	var focus_actor: XActor = null

	func start_turn() -> void:
		super()
		if focus_actor != null and focus_actor.is_alive():
			var sh := XBattleEval.shield_points(focus_actor, true)
			if sh > 0.0:
				shield_turns += 1
				max_shield = maxf(max_shield, sh)

	func act(u: XBattler, skill, target) -> Array:
		var enemy_hp0 := float(u.hp) if u is XEnemy else 0.0
		var self_hp0 := float(u.hp) if (u is XActor and int(u.actor_id) == focus) else 0.0
		var is_offense := skill is Dictionary and XSmartAI.for_opponent(skill) and int(skill.get("damage", {}).get("type", 0)) in [1, 5]
		var logs: Array = super(u, skill, target)
		if u is XEnemy:
			back += maxf(0.0, enemy_hp0 - maxf(0.0, float(u.hp)))
		if u is XActor and int(u.actor_id) == focus and is_offense:
			lifesteal_heal += maxf(0.0, float(u.hp) - self_hp0)
		return logs


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--suite="):
			suite = a.substr(8)
		elif a == "--allow-pre-merge":
			allow_pre_merge = true
		elif a.begins_with("--part="):
			part = Array(a.substr(7).split("-")).map(func(x): return int(x))
		elif a.begins_with("--seed="):
			seed_single = int(a.substr(7))
	super()
	if seed_single > 0:
		seeds = [seed_single]


func _equip_actor(s: XState, a: XActor, tpl: String, diff: String, role: String, f: int, lv: int, rng: RandomNumberGenerator, qstream: XRandomStream, preferred_weapon := "") -> Array:
	var out: Array = super(s, a, tpl, diff, role, f, lv, rng, qstream, preferred_weapon)
	if int(a.actor_id) == 147:
		for sid in [10547, 10494, 10485, 10486, 10487, 10488, 10546, 10482, 10548]:
			a.learn_skill(sid)
		for v in range(1580, 1590):
			s.set_variable(v, 1)
	if suite == "shield" and int(a.actor_id) in [176, 177]:
		# 13 级护盾常驻专项：把主招等级拉至 13 级
		for sid in a.skill_ids:
			a.mastery_levels[int(sid)] = 13
	a.param_mark_dirty()
	a.refresh_passive()
	return out


func _build_cases() -> Array:
	var cases := []
	if suite == "rep":
		var list: Array = actors_arg if not actors_arg.is_empty() else REP_ACTORS.duplicate()
		list = range(list.size()).filter(func(i): return i % int(part[1]) == int(part[0])).map(func(i): return list[i])
		for id in list:
			var mates := MATES.map(func(m): return m if m != int(id) else 12)
			var helper := HELPER if int(id) != HELPER else 12
			cases.append({"case": "a%d" % int(id), "focus": int(id), "diff": "lianyu", "tpl": "C", "floors": floors, "tinfo": {"field": [int(id)] + mates, "roles": ROLES, "helper": helper}})
	elif suite == "t945":
		var t_list: Array = teams_arg if not teams_arg.is_empty() else [0, 1, 2]
		for ti in t_list:
			cases.append({"case": "t945_j_t%d" % int(ti), "focus": 0, "diff": "jiusi", "tpl": "B", "floors": [20, 28], "tinfo": T945_TEAMS[int(ti)].duplicate(true)})
			cases.append({"case": "t945_l_t%d" % int(ti), "focus": 0, "diff": "lianyu", "tpl": "C", "floors": [26, 36], "tinfo": T945_TEAMS[int(ti)].duplicate(true)})
	elif suite == "shield":
		var s_list: Array = actors_arg if not actors_arg.is_empty() else [176, 177]
		for id in s_list:
			var mates := [102, 13, 120]
			cases.append({"case": "sh%d" % int(id), "focus": int(id), "diff": "lianyu", "tpl": "C", "floors": floors, "tinfo": {"field": [int(id)] + mates, "roles": ROLES, "helper": HELPER}})
	elif suite == "t878":
		var a_list: Array = actors_arg if not actors_arg.is_empty() else [78, 98]
		for id in a_list:
			var mates := MATES.map(func(m): return m if m != int(id) else 12)
			cases.append({"case": "t878_a%d" % int(id), "focus": int(id), "diff": "lianyu", "tpl": "C", "floors": floors, "tinfo": {"field": [int(id)] + mates, "roles": ROLES, "helper": HELPER}})
	return cases


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t984_b_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t984_b_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown

	# 前置新字段检查（严格模式缺失直接报错退出 2）
	_reset_crown_file(crown)
	var probe_s: XState = _build_state("C", "lianyu", {"field": [1, 102, 13, 120], "roles": ROLES, "helper": HELPER}, 31, floor_level_cap(31), "war", 20261229).state
	XState._become_current(probe_s)
	var pf := PF.enforce(probe_s, allow_pre_merge, "group_b")
	if not bool(pf.ok) and not allow_pre_merge:
		_cleanup_crown(crown, prev)
		if out_path != "":
			var fh := FileAccess.open(out_path, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify({"group": "B", "suite": suite, "preflight": pf, "rows": [], "err": "preflight_failed"}, " "))
				fh.close()
		get_tree().quit.call_deferred(2)
		return

	var cases := _build_cases()
	var rows := []
	for c in cases:
		for fl in c.floors:
			for sd in seeds:
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(crown)
				var ln: String = lines[(int(sd) - 1) % 4]
				var bs := 20261229 + int(fl) * 1000 + int(sd)
				var built := _build_state(str(c.tpl), str(c.diff), c.tinfo.duplicate(true), int(fl), floor_level_cap(int(fl)), ln, bs)
				var s: XState = built.state
				var L := BossBench.new()
				L.focus = int(c.focus)
				if int(c.focus) > 0:
					L.focus_actor = s.actor(int(c.focus))
				var r := _fight_d271_floor(s, int(fl), ln, bs, L)
				var turns := maxi(1, int(r.turns))
				L.mark()
				var team := L.total()
				var ab_raw = r.get("aborted", "")
				var ab_str := "" if (ab_raw == null or (ab_raw is bool and not ab_raw)) else str(ab_raw)
				var row := {
					"suite": suite, "case": c.case, "focus": int(c.focus), "diff": c.diff, "floor": int(fl), "seed": int(sd), "line": ln,
					"won": bool(r.won), "lost": bool(r.get("lost", false)), "turns": int(r.turns),
					"aborted": ab_str, "err": str(r.get("error", "")),
					"hp0": r.get("enemy_hp0", 0), "left": r.get("enemy_hp_left_pct", 0), "deaths": int(r.deaths),
					"focus_dpt": roundi(float(L.dmg.get(int(c.focus), 0.0)) / turns),
					"team_dpt": roundi(team / turns),
					"heal_per_turn": roundi(L.heal / turns),
					"lifesteal_per_turn": roundi(L.lifesteal_heal / turns) if bool(pf.details.get("t978_lifesteal", false)) else null,
					"lifesteal_raw_per_turn": roundi(L.lifesteal_heal / turns),
					"max_shield": roundi(L.max_shield), "shield_turns": L.shield_turns,
					"back": roundi(L.back), "acts": L.acts, "casts": L.casts,
					"ms": Time.get_ticks_msec() - t0,
				}
				rows.append(row)
				print("T984_B|%s|f=%d|s=%d|won=%s|t=%d|fdpt=%d|tdpt=%d|sh=%d|ab=%s" % [c.case, int(fl), int(sd), str(row.won), row.turns, row.focus_dpt, row.team_dpt, row.shield_turns, row.aborted])
	_cleanup_crown(crown, prev)
	if out_path != "":
		var dir := out_path.get_base_dir()
		if dir != "":
			DirAccess.make_dir_recursive_absolute(dir)
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		if fh != null:
			fh.store_string(JSON.stringify({"group": "B", "suite": suite, "preflight": pf, "pre_merge_missing": pf.get("missing", []), "rows": rows}, " "))
			fh.close()
	print("T984_B_DONE|suite=%s|rows=%d" % [suite, rows.size()])
	get_tree().quit.call_deferred(0)
