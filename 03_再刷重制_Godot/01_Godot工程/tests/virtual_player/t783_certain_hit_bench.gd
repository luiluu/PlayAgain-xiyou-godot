extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T783】启封必中稀有化 3 种子改前（8 开关全关）vs 改后（8 开关全开）D271 粗略对照脚手架。
## 继承 T438 D271 脚手架与 T689 VP_TEST_MODE 护栏；只测不改游戏本体与数值表。
## 正式五档复量归 T687，本脚手架仅在 T783 交付单提供 A/B/C 三档 × 32 层 × 3 种子粗略对照。


func _init() -> void:
	template_keys = ["C"]
	floors = [32]
	seeds = [1, 2, 3]
	lines = ["war", "famine", "death"]
	max_turns = 25


func _set_t783(enabled: bool) -> void:
	XTianqiBase.TUNE_T783 = enabled
	XTianqiBase.CODE_SURE_T783 = enabled
	XTianqiGeneralBooks.TUNE_T783 = enabled
	XTianqiSuitFixed.SUIT_113_T783 = enabled
	XTianqiCombat.ENEMY_CNT_MRF_CAP = enabled
	XTianqiCombat.COUNTER_ONCE_PER_ACTION = enabled
	XTianqiCombat.ACTOR_BASE_HIT_FIX = enabled
	XTianqiAffixTable.HIT_AFFIX_T783 = enabled
	XTianqiSkills.reload_table()
	XTianqiGeneralBooks.reload_table()


func _median_f(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var s := arr.duplicate()
	s.sort()
	var n := s.size()
	return snappedf((float(s[(n - 1) / 2]) + float(s[n / 2])) * 0.5, 0.01)


func _fight_arm(tpl: String, diff: String, tinfo: Dictionary, fi: int, lv: int, ln: String, build_seed: int, sd: int, tmp_crown: String, on_t783: bool) -> Dictionary:
	_set_t783(on_t783)
	_reset_crown_file(tmp_crown)
	var built := _build_state(tpl, diff, tinfo, fi, lv, ln, build_seed)
	var s: XState = built.state
	XState._become_current(s)
	for a in s.battle_members():
		a.recover_all()
	var logic := VPLogic.new()
	var rec := _fight_d271_floor(s, fi, ln, sd, logic)
	return {
		"won": bool(rec.get("won", false)),
		"lost": bool(rec.get("lost", false)),
		"timeout": bool(rec.get("timeout", false)),
		"aborted": bool(rec.get("aborted", false)),
		"turns": int(rec.get("turns", 0)),
		"deaths": int(rec.get("deaths", 0)),
	}


func _run() -> void:
	XMessageBox.auto = true
	var tmp_crown := OS.get_cache_dir().path_join("t783_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	var t0 := Time.get_ticks_msec()
	clear_pick_cache()

	var fi := int(floors[0]) if not floors.is_empty() else 32
	var lv := floor_level_cap(fi)
	var use_seeds: Array = seeds if not seeds.is_empty() else [1, 2, 3]
	var summary := {}

	for tpl in template_keys:
		var diff := force_diff if force_diff != "" else template_diff(str(tpl))
		var team_list := _pick_template_teams(str(tpl))
		var tinfo: Dictionary = team_list[0]
		var rows_before := []
		var rows_after := []
		for si in use_seeds.size():
			var sd := int(use_seeds[si])
			var ln := str(lines[si % lines.size()])
			var build_seed := base_seed + _tpl_offset(str(tpl)) + fi * 1000 + sd
			var r_bef := _fight_arm(str(tpl), diff, tinfo, fi, lv, ln, build_seed, sd, tmp_crown, false)
			var r_aft := _fight_arm(str(tpl), diff, tinfo, fi, lv, ln, build_seed, sd, tmp_crown, true)
			rows_before.append(r_bef)
			rows_after.append(r_aft)
			print("T783_BENCH|tpl=%s(%s)|sd=%d|ln=%s|before=%s/%dT/d%d|after=%s/%dT/d%d" % [
				str(tpl), diff, sd, ln,
				"W" if r_bef.won else ("T" if r_bef.timeout else ("A" if r_bef.aborted else "L")), int(r_bef.turns), int(r_bef.deaths),
				"W" if r_aft.won else ("T" if r_aft.timeout else ("A" if r_aft.aborted else "L")), int(r_aft.turns), int(r_aft.deaths),
			])
		var wb := rows_before.filter(func(r): return bool(r.won)).size()
		var wa := rows_after.filter(func(r): return bool(r.won)).size()
		var tb := _median_f(rows_before.map(func(r): return float(r.turns)))
		var ta := _median_f(rows_after.map(func(r): return float(r.turns)))
		summary[str(tpl)] = {"diff": diff, "before_win": wb, "after_win": wa, "n": use_seeds.size(), "before_med_turns": tb, "after_med_turns": ta}

	_set_t783(true)
	XDemonCrown.path_override = prev_crown_path
	_reset_crown_file(tmp_crown)
	var elapsed := snappedf(float(Time.get_ticks_msec() - t0) / 1000.0, 0.1)
	print("T783_BENCH_SUMMARY=" + JSON.stringify({"floor": fi, "elapsed_sec": elapsed, "summary": summary}))
	get_tree().quit(0)
