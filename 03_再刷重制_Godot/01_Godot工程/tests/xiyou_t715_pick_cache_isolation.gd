extends Node
## T715 回归：t438_d271_benchmark._pick_cache 按线路／主攻倾向与可穿戴特征隔离，并在切线前清空。
## 验证同一组合在冷跑、热跑、跨线路顺序（war→death vs death→war）与同线换种子顺序下，
## 装备散列、开场血量及实打战斗结果逐场完全一致。

const T438 := preload("res://tests/virtual_player/t438_d271_benchmark.gd")

## T992：T438 本场景改走正式建档器，不再用 _pick_cache。这里测的是旧配装器（继承 T438 的旧台子还在用），所以也用继承的
class LegacyBench extends "res://tests/virtual_player/t438_d271_benchmark.gd":
	pass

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

	var bench := LegacyBench.new()
	bench.teams_n = 1
	bench.max_turns = 6
	# 显式构造含小明 99 的 B 模板队伍，不靠随机抽队碰巧抽中 99（如 T815 移出 146 导致强者池变化）
	var tinfo := {
		"shape": "A",
		"field": [99, 109, 102, 130],
		"roles": ["输出", "输出", "坦克", "辅助"],
		"helper": 59,
	}
	check("team_has_xiaoming_99", (tinfo.field as Array).has(99), tinfo.field)

	# 1. 缓存键纯逻辑：线路、主攻倾向、权重键序、清空
	T438._reset_crown_file(tmp_crown)
	var b_war1: Dictionary = bench._build_state("B", "jiusi", tinfo, 36, 81, "war", _build_seed("B", 36, "war", 0, 1))
	var xm: XActor = b_war1.state.actor(99)
	if xm.level != 81:
		xm.change_level_mv(81)
	check("xm_level_81", xm.level == 81, xm.level)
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

	# 显式覆盖同一角色（小明 99）一物一法两种主攻倾向，不靠特定种子碰巧偏向：
	# 确认物理倾向（atk）与法系倾向（mat）在冷跑与不手动清缓存的双向热跑（atk→mat、mat→atk）下各自命中不同装备且互不串台
	XState._become_current(b_war1.state)
	var et_off := int(xm.equip_slots()[1])
	var et_acc := int(xm.equip_slots()[9])
	T438.clear_pick_cache()
	var cold_phys_off := int(T438._pick_db_item(xm, et_off, "输出", {"atk": 1.0}, 70, 75, 5, 6, "t715_cp1").get("base", 0))
	var cold_phys_acc := int(T438._pick_db_item(xm, et_acc, "输出", {"atk": 1.0}, 70, 75, 5, 6, "t715_cp9").get("base", 0))
	T438.clear_pick_cache()
	var cold_mag_off := int(T438._pick_db_item(xm, et_off, "输出", {"mat": 1.0}, 70, 75, 5, 6, "t715_cm1").get("base", 0))
	var cold_mag_acc := int(T438._pick_db_item(xm, et_acc, "输出", {"mat": 1.0}, 70, 75, 5, 6, "t715_cm9").get("base", 0))
	check("anchor.explicit_phys_slots", cold_phys_off == 4075 and cold_phys_acc == 4115, [cold_phys_off, cold_phys_acc])
	check("anchor.explicit_mag_slots", cold_mag_off == 4285 and cold_mag_acc == 4116, [cold_mag_off, cold_mag_acc])
	# 热跑 atk→mat 与 mat→atk 均不清缓存，断言双向均走各自倾向
	T438.clear_pick_cache()
	var _warm_p1 := int(T438._pick_db_item(xm, et_off, "输出", {"atk": 1.0}, 70, 75, 5, 6, "t715_wp1").get("base", 0))
	var _warm_p9 := int(T438._pick_db_item(xm, et_acc, "输出", {"atk": 1.0}, 70, 75, 5, 6, "t715_wp9").get("base", 0))
	var hot_mag_off := int(T438._pick_db_item(xm, et_off, "输出", {"mat": 1.0}, 70, 75, 5, 6, "t715_hm1").get("base", 0))
	var hot_mag_acc := int(T438._pick_db_item(xm, et_acc, "输出", {"mat": 1.0}, 70, 75, 5, 6, "t715_hm9").get("base", 0))
	T438.clear_pick_cache()
	var _warm_m1 := int(T438._pick_db_item(xm, et_off, "输出", {"mat": 1.0}, 70, 75, 5, 6, "t715_wm1").get("base", 0))
	var _warm_m9 := int(T438._pick_db_item(xm, et_acc, "输出", {"mat": 1.0}, 70, 75, 5, 6, "t715_wm9").get("base", 0))
	var hot_phys_off := int(T438._pick_db_item(xm, et_off, "输出", {"atk": 1.0}, 70, 75, 5, 6, "t715_hp1").get("base", 0))
	var hot_phys_acc := int(T438._pick_db_item(xm, et_acc, "输出", {"atk": 1.0}, 70, 75, 5, 6, "t715_hp9").get("base", 0))
	check("anchor.hot_phys_to_mag_isolated", hot_mag_off == 4285 and hot_mag_acc == 4116 and hot_phys_off == 4075 and hot_phys_acc == 4115, [hot_mag_off, hot_mag_acc, hot_phys_off, hot_phys_acc])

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
