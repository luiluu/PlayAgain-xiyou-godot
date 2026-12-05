extends Node
## T715 回归：t438_d271_benchmark._pick_cache 按线路／主攻倾向与可穿戴特征隔离，并在切线前清空。
## 验证同一组合在冷跑、热跑、跨线路顺序（war→death vs death→war）与同线换种子顺序下，
## 装备散列、开场血量及实打战斗结果逐场完全一致。

const T438 := preload("res://tests/virtual_player/t438_d271_benchmark.gd")

var passed := 0
var total := 0


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail))


func _ready() -> void:
	_run.call_deferred()


static func _build_seed(tpl: String, fi: int, ln: String, ti: int, sd: int) -> int:
	return 20261123 + T438._tpl_offset(tpl) + fi * 1000 + T438._line_offset(ln) + ti * 100 + sd


static func _gear_hash(s: XState) -> String:
	var rows := []
	for a in s.battle_members():
		var slots := []
		for i in a.equips.size():
			var e = a.equips[i]
			if e is Dictionary and not e.is_empty():
				slots.append("%d:%d:%d:%s" % [
					i, int(e.get("etypeId", -1)), int(e.get("base", e.get("id", 0))), str(e.get("name", ""))
				])
		rows.append("%d[%s]" % [int(a.actor_id), ",".join(slots)])
	return "|".join(rows).sha256_text()


static func _state_sig(s: XState) -> Dictionary:
	var hp0 := 0.0
	var members := {}
	for a in s.battle_members():
		hp0 += float(a.mhp)
		var slot_ids := {}
		for i in a.equips.size():
			var e = a.equips[i]
			if e is Dictionary and not e.is_empty():
				slot_ids[i] = int(e.get("base", e.get("id", 0)))
		members[int(a.actor_id)] = {
			"mhp": roundi(a.mhp),
			"atk": roundi(a.param(2)),
			"mat": roundi(a.param(4)),
			"slots": slot_ids,
		}
	return {"party_hp0": roundi(hp0), "gear_hash": _gear_hash(s), "members": members}


static func _fight_sig(rec: Dictionary) -> Dictionary:
	return {
		"won": bool(rec.get("won", false)),
		"lost": bool(rec.get("lost", false)),
		"timeout": bool(rec.get("timeout", false)),
		"turns": int(rec.get("turns", -1)),
		"deaths": int(rec.get("deaths", -1)),
		"falls_total": int(rec.get("falls_total", -1)),
		"party_hp0": int(rec.get("party_hp0", -1)),
		"enemy_hp0": int(rec.get("enemy_hp0", -1)),
		"enemy_hp_left_pct": float(rec.get("enemy_hp_left_pct", -1.0)),
	}


func _run() -> void:
	var prev_auto := XMessageBox.auto
	var prev_roll := XEnemy.force_roll
	var prev_crown := XDemonCrown.path_override
	var tmp_crown := OS.get_cache_dir().path_join("t715_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	XDemonCrown.path_override = tmp_crown

	var bench := T438.new()
	bench.teams_n = 1
	bench.max_turns = 6
	var teams: Array = bench._pick_template_teams("B")
	check("team_picked", teams.size() == 1, teams.size())
	var tinfo: Dictionary = teams[0]
	check("team_has_xiaoming_99", (tinfo.field as Array).has(99), tinfo.field)

	# 1. 缓存键纯逻辑：线路、主攻倾向、权重键序、清空
	T438._reset_crown_file(tmp_crown)
	var b_war1: Dictionary = bench._build_state("B", "jiusi", tinfo, 36, 81, "war", _build_seed("B", 36, "war", 0, 1))
	var xm: XActor = b_war1.state.actor(99)
	XState._become_current(b_war1.state)
	var k_war_atk := T438._pick_cache_key(xm, 2, "输出", {"atk": 1.0}, 70, 75, 5, 6, false)
	var k_war_mat := T438._pick_cache_key(xm, 2, "输出", {"mat": 1.0}, 70, 75, 5, 6, false)
	var k_mix_a := T438._pick_cache_key(xm, 2, "输出", {"atk": 0.5, "mat": 0.5}, 70, 75, 5, 6, false)
	var k_mix_b := T438._pick_cache_key(xm, 2, "输出", {"mat": 0.5, "atk": 0.5}, 70, 75, 5, 6, false)
	b_war1.state.flags.tianqi["line"] = "death"
	var k_death_atk := T438._pick_cache_key(xm, 2, "输出", {"atk": 1.0}, 70, 75, 5, 6, false)
	check("key.diff_weights", k_war_atk != k_war_mat, [k_war_atk, k_war_mat])
	check("key.diff_line", k_war_atk != k_death_atk, [k_war_atk, k_death_atk])
	check("key.canonical_weight_order", k_mix_a == k_mix_b, [k_mix_a, k_mix_b])
	check("cache.non_empty_before_clear", not T438._pick_cache.is_empty(), T438._pick_cache.size())
	T438.clear_pick_cache()
	check("cache.empty_after_clear", T438._pick_cache.is_empty(), T438._pick_cache.size())

	# 2. 冷跑基线（每场前清空 _pick_cache）
	var cold_sigs := {}
	for ln in ["war", "death"]:
		for sd in [1, 2, 3]:
			T438.clear_pick_cache()
			T438._reset_crown_file(tmp_crown)
			var built: Dictionary = bench._build_state("B", "jiusi", tinfo, 36, 81, ln, _build_seed("B", 36, ln, 0, sd))
			cold_sigs["%s|%d" % [ln, sd]] = _state_sig(built.state)

	# 验证复现场景确为不同倾向：death s1（法系 4285/4116）vs war s1（物理 4075/4115）
	var xm_war1: Dictionary = cold_sigs["war|1"].members[99]
	var xm_death1: Dictionary = cold_sigs["death|1"].members[99]
	var xm_death2: Dictionary = cold_sigs["death|2"].members[99]
	check("anchor.war_s1_phys_slots", int(xm_war1.slots.get(1, 0)) == 4075 and int(xm_war1.slots.get(9, 0)) == 4115, xm_war1)
	check("anchor.death_s1_mag_slots", int(xm_death1.slots.get(1, 0)) == 4285 and int(xm_death1.slots.get(9, 0)) == 4116, xm_death1)
	check("anchor.death_s2_phys_slots", int(xm_death2.slots.get(1, 0)) == 4075 and int(xm_death2.slots.get(9, 0)) == 4115, xm_death2)

	# 3. 不手动清缓存：正序 war→death（热跑）vs 反序 death→war（热跑）vs 冷跑基线
	T438.clear_pick_cache()
	var fwd_sigs := {}
	for ln in ["war", "death"]:
		for sd in [1, 2, 3]:
			T438._reset_crown_file(tmp_crown)
			var built: Dictionary = bench._build_state("B", "jiusi", tinfo, 36, 81, ln, _build_seed("B", 36, ln, 0, sd))
			fwd_sigs["%s|%d" % [ln, sd]] = _state_sig(built.state)

	T438.clear_pick_cache()
	var rev_sigs := {}
	for ln in ["death", "war"]:
		for sd in [1, 2, 3]:
			T438._reset_crown_file(tmp_crown)
			var built: Dictionary = bench._build_state("B", "jiusi", tinfo, 36, 81, ln, _build_seed("B", 36, ln, 0, sd))
			rev_sigs["%s|%d" % [ln, sd]] = _state_sig(built.state)

	# 4. 同线换种子顺序（death: s2, s3, s1）且不手动清缓存
	T438.clear_pick_cache()
	var reseed_sigs := {}
	for sd in [2, 3, 1]:
		T438._reset_crown_file(tmp_crown)
		var built: Dictionary = bench._build_state("B", "jiusi", tinfo, 36, 81, "death", _build_seed("B", 36, "death", 0, sd))
		reseed_sigs["death|%d" % sd] = _state_sig(built.state)

	for ln in ["war", "death"]:
		for sd in [1, 2, 3]:
			var k := "%s|%d" % [ln, sd]
			var c: Dictionary = cold_sigs[k]
			var f: Dictionary = fwd_sigs[k]
			var r: Dictionary = rev_sigs[k]
			check("fwd_eq_cold.hash.%s" % k, str(f.gear_hash) == str(c.gear_hash), [f.gear_hash, c.gear_hash])
			check("fwd_eq_cold.hp0.%s" % k, int(f.party_hp0) == int(c.party_hp0), [f.party_hp0, c.party_hp0])
			check("rev_eq_cold.hash.%s" % k, str(r.gear_hash) == str(c.gear_hash), [r.gear_hash, c.gear_hash])
			check("rev_eq_cold.hp0.%s" % k, int(r.party_hp0) == int(c.party_hp0), [r.party_hp0, c.party_hp0])
			if ln == "death":
				var rs: Dictionary = reseed_sigs[k]
				check("reseed_eq_cold.hash.%s" % k, str(rs.gear_hash) == str(c.gear_hash), [rs.gear_hash, c.gear_hash])
				check("reseed_eq_cold.hp0.%s" % k, int(rs.party_hp0) == int(c.party_hp0), [rs.party_hp0, c.party_hp0])

	# 5. 实打战斗逐场相等：同一组合冷跑 vs 正序热跑（war→death）vs 反序热跑（death→war）
	var cold_fight := {}
	for ln in ["war", "death"]:
		T438.clear_pick_cache()
		T438._reset_crown_file(tmp_crown)
		var bsd := _build_seed("B", 36, ln, 0, 1)
		var built: Dictionary = bench._build_state("B", "jiusi", tinfo, 36, 81, ln, bsd)
		cold_fight[ln] = _fight_sig(bench._fight_floor(built.state, 36, ln, bsd))

	T438.clear_pick_cache()
	var fwd_fight := {}
	for ln in ["war", "death"]:
		T438._reset_crown_file(tmp_crown)
		var bsd := _build_seed("B", 36, ln, 0, 1)
		var built: Dictionary = bench._build_state("B", "jiusi", tinfo, 36, 81, ln, bsd)
		fwd_fight[ln] = _fight_sig(bench._fight_floor(built.state, 36, ln, bsd))

	T438.clear_pick_cache()
	var rev_fight := {}
	for ln in ["death", "war"]:
		T438._reset_crown_file(tmp_crown)
		var bsd := _build_seed("B", 36, ln, 0, 1)
		var built: Dictionary = bench._build_state("B", "jiusi", tinfo, 36, 81, ln, bsd)
		rev_fight[ln] = _fight_sig(bench._fight_floor(built.state, 36, ln, bsd))

	for ln in ["war", "death"]:
		check("fight.fwd_eq_cold.%s" % ln, fwd_fight[ln] == cold_fight[ln], [fwd_fight[ln], cold_fight[ln]])
		check("fight.rev_eq_cold.%s" % ln, rev_fight[ln] == cold_fight[ln], [rev_fight[ln], cold_fight[ln]])

	bench.free()
	T438.clear_pick_cache()
	T438._cleanup_crown(tmp_crown, prev_crown)
	XEnemy.force_roll = prev_roll
	XMessageBox.auto = prev_auto
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
