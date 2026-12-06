extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T721】D310 #24 饮魔击杀回魔与 #135 黄金腰包八项属性生效 D271 量数脚手架。
## 继承 T438 D271 脚手架与 T689 VP_TEST_MODE 护栏；只测不改游戏本体与数值表。
## 口径（来源 D310）：
## - 基准队 D271 A／C 档，32 层（守层者伏羲，Troop 468）；
## - 种子数 3（默认 1,2,3），对应 war／famine／death 三线；
## - 三组对照（同一构造种子）：
##   1) bare_slot（空对应栏对照）：清空 4 主力护手（etype 6）与腰带（etype 8）栏位；
##   2) yinmo_24（穿戴单件 #24 饮魔）：同上清栏后 4 主力护手栏穿 A632 麦克莱恩的饮魔手套；
##   3) belt_135（穿戴单件 #135 黄金腰包）：同上清栏后 4 主力腰带栏穿 A2543 黄金腰包；
## - 另在同队队长上测「纯空装 vs 单件穿 A2543」的八项属性与 param_state 实测值（逐项对照 abs_rescale 名义值）；
## - 统计量：回合中位数、整场回魔量（理论回魔量 mp_raw 与计入蓝量上限的实回量 mp_actual、触发次数）、八项属性实测值；
## - 剔除：事件中止（aborted == true）场次从汇总统计剔除并逐场写明原因。


func _init() -> void:
	template_keys = ["A", "C"]
	floors = [32]
	seeds = [1, 2, 3]
	lines = ["war", "famine", "death"]


func _db_gear(kind: String, id: int) -> Dictionary:
	var rec := XDB.rec("Weapons" if kind == "weapon" else "Armors", id).duplicate(true)
	rec["kind"] = kind
	return rec


func _equip_only(a: XActor, recs: Array) -> void:
	a.keep_unequippable = true
	for i in range(a.equips.size()):
		a.equips[i] = {}
	for i in range(recs.size()):
		var item: Dictionary = (recs[i] as Dictionary).duplicate(true)
		if i + 1 < a.equips.size():
			a.equips[i + 1] = item
		else:
			a.equips.append(item)
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _clear_slots(a: XActor, etypes: Array) -> void:
	a.keep_unequippable = true
	var sl: Array = a.equip_slots()
	for i in range(mini(sl.size(), a.equips.size())):
		if etypes.has(int(sl[i])):
			a.equips[i] = {}
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _put_in_etype(a: XActor, etype: int, rec: Dictionary) -> void:
	a.keep_unequippable = true
	var sl: Array = a.equip_slots()
	for i in range(mini(sl.size(), a.equips.size())):
		if int(sl[i]) == etype:
			a.equips[i] = rec.duplicate(true)
			break
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _param_snapshot(a: XActor) -> Dictionary:
	var params := []
	var pre := []
	var ps := []
	var ps_1000 := []
	var ps_exp := []
	for i in range(8):
		var pre_i := (a.param_base(i) + a.param_plus(i)) * a.param_rate(i) * a.param_buff_rate(i)
		var raw699 := float(XPower.state_params(XDB.rec("States", 699))[i])
		var raw700 := float(XPower.state_params(XDB.rec("States", 700))[i])
		var exp_i := XTianqiBase.shuxing_value(699, i, raw699, pre_i, 1.0) + XTianqiBase.shuxing_value(700, i, raw700, pre_i, 1.0)
		params.append(int(a.param(i)))
		pre.append(snappedf(pre_i, 0.01))
		ps.append(a.param_state(i, pre_i))
		ps_1000.append(a.param_state(i, 1000.0))
		ps_exp.append(exp_i)
	return {
		"params": params,
		"pre": pre,
		"param_state": ps,
		"param_state_1000": ps_1000,
		"param_state_expected": ps_exp,
		"exact_match": ps == ps_exp,
	}


func _median_f(arr: Array) -> float:
	if arr.is_empty():
		return 0.0
	var s := arr.duplicate()
	s.sort()
	var n := s.size()
	return snappedf((float(s[(n - 1) / 2]) + float(s[n / 2])) * 0.5, 0.01)


func _fight_arm(tpl: String, diff: String, tinfo: Dictionary, fi: int, lv: int, ln: String, build_seed: int, sd: int, tmp_crown: String, arm: String) -> Dictionary:
	_reset_crown_file(tmp_crown)
	var built := _build_state(tpl, diff, tinfo, fi, lv, ln, build_seed)
	var s: XState = built.state
	XState._become_current(s)
	var bms := s.battle_members()
	var yinmo := _db_gear("armor", 632)
	var belt := _db_gear("armor", 2543)
	for a in bms:
		_clear_slots(a, [6, 8])
		if arm == "yinmo_24":
			_put_in_etype(a, 6, yinmo)
		elif arm == "belt_135":
			_put_in_etype(a, 8, belt)
		a.recover_all()
	var lead_snap := _param_snapshot(bms[0])
	var logic := VPLogic.new()
	var rec := _fight_d271_floor(s, fi, ln, sd, logic)
	var kstats := XTianqiSuitFixed.battle_stats(logic)
	return {
		"arm": arm,
		"won": bool(rec.get("won", false)),
		"lost": bool(rec.get("lost", false)),
		"timeout": bool(rec.get("timeout", false)),
		"aborted": bool(rec.get("aborted", false)),
		"turns": int(rec.get("turns", 0)),
		"deaths": int(rec.get("deaths", 0)),
		"kill_mp_triggers": int(kstats.get("triggers", 0)),
		"kill_mp_raw": snappedf(float(kstats.get("mp_raw", 0.0)), 0.01),
		"kill_mp_actual": snappedf(float(kstats.get("mp_actual", 0.0)), 0.01),
		"lead_params": lead_snap.params,
		"lead_param_state": lead_snap.param_state,
		"lead_param_state_exact": lead_snap.exact_match if arm == "belt_135" else true,
	}


func _summarize_arm(rows: Array) -> Dictionary:
	var valid := []
	var excluded := []
	for r in rows:
		if bool(r.get("aborted", false)):
			excluded.append({"tpl": r.tpl, "seed": r.seed, "line": r.line, "reason": "事件中止(aborted=true)"})
		else:
			valid.append(r)
	var turns := valid.map(func(r): return float(r.turns))
	var mp_raws := valid.map(func(r): return float(r.kill_mp_raw))
	var mp_acts := valid.map(func(r): return float(r.kill_mp_actual))
	var wins := valid.filter(func(r): return bool(r.won)).size()
	var trigs := 0
	var raw_sum := 0.0
	var act_sum := 0.0
	for r in valid:
		trigs += int(r.kill_mp_triggers)
		raw_sum += float(r.kill_mp_raw)
		act_sum += float(r.kill_mp_actual)
	return {
		"n_total": rows.size(),
		"n_valid": valid.size(),
		"n_excluded": excluded.size(),
		"excluded": excluded,
		"wins": wins,
		"turns_median": _median_f(turns),
		"turns_per_seed": valid.map(func(r): return int(r.turns)),
		"kill_mp_triggers_sum": trigs,
		"kill_mp_raw_sum": snappedf(raw_sum, 0.01),
		"kill_mp_raw_median": _median_f(mp_raws),
		"kill_mp_actual_sum": snappedf(act_sum, 0.01),
		"kill_mp_actual_median": _median_f(mp_acts),
	}


func _run() -> void:
	XMessageBox.auto = true
	var tmp_crown := OS.get_cache_dir().path_join("t721_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	var t0 := Time.get_ticks_msec()
	clear_pick_cache()

	XTianqiSuits.ENABLED = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiSuits.PER_TIER = true
	XTianqiSuitFixed.ENABLED = true
	XTianqiSuitFixed.reload_table()

	var fi := int(floors[0]) if not floors.is_empty() else 32
	var lv := floor_level_cap(fi)
	var use_seeds: Array = seeds if not seeds.is_empty() else [1, 2, 3]
	var per_tpl := {}
	var all_arms := {"bare_slot": [], "yinmo_24": [], "belt_135": []}
	var belt_single_all_exact := true

	for tpl in template_keys:
		var diff := force_diff if force_diff != "" else template_diff(str(tpl))
		var team_list := _pick_template_teams(str(tpl))
		var tinfo: Dictionary = team_list[0]
		var seed_rows := []
		var tpl_arms := {"bare_slot": [], "yinmo_24": [], "belt_135": []}
		for si in use_seeds.size():
			var sd := int(use_seeds[si])
			var ln := str(lines[si % lines.size()])
			var build_seed := base_seed + _tpl_offset(str(tpl)) + fi * 1000 + sd

			# 一、纯空装 vs 单件穿黄金腰包（A2543）八项属性实测对照
			_reset_crown_file(tmp_crown)
			var built0 := _build_state(str(tpl), diff, tinfo, fi, lv, ln, build_seed)
			var s0: XState = built0.state
			XState._become_current(s0)
			var lead0: XActor = s0.battle_members()[0]
			_equip_only(lead0, [])
			var bare_snap := _param_snapshot(lead0)
			_equip_only(lead0, [_db_gear("armor", 2543)])
			var belt_only_snap := _param_snapshot(lead0)
			if not bool(belt_only_snap.exact_match):
				belt_single_all_exact = false

			# 二、32 层实打三臂对照
			var r_bare := _fight_arm(str(tpl), diff, tinfo, fi, lv, ln, build_seed, sd, tmp_crown, "bare_slot")
			var r_yinmo := _fight_arm(str(tpl), diff, tinfo, fi, lv, ln, build_seed, sd, tmp_crown, "yinmo_24")
			var r_belt := _fight_arm(str(tpl), diff, tinfo, fi, lv, ln, build_seed, sd, tmp_crown, "belt_135")
			for r in [r_bare, r_yinmo, r_belt]:
				r["tpl"] = str(tpl)
				r["seed"] = sd
				r["line"] = ln
			tpl_arms["bare_slot"].append(r_bare)
			tpl_arms["yinmo_24"].append(r_yinmo)
			tpl_arms["belt_135"].append(r_belt)
			all_arms["bare_slot"].append(r_bare)
			all_arms["yinmo_24"].append(r_yinmo)
			all_arms["belt_135"].append(r_belt)

			seed_rows.append({
				"seed": sd,
				"line": ln,
				"lead_actor": int(lead0.actor_id),
				"lead_name": lead0.display_name(),
				"bare_vs_belt_single": {
					"bare_params": bare_snap.params,
					"bare_param_state": bare_snap.param_state,
					"belt_params": belt_only_snap.params,
					"belt_param_state": belt_only_snap.param_state,
					"belt_param_state_expected": belt_only_snap.param_state_expected,
					"belt_param_state_1000": belt_only_snap.param_state_1000,
					"exact_match": belt_only_snap.exact_match,
				},
				"fights": {
					"bare_slot": r_bare,
					"yinmo_24": r_yinmo,
					"belt_135": r_belt,
				},
			})
			print("T721_SEED|tpl=%s|sd=%d|ln=%s|bare=%s/%dT|yinmo=%s/%dT(trig=%d,mp_raw=%.0f,mp_act=%.0f)|belt=%s/%dT(ps_ok=%s)" % [
				str(tpl), sd, ln,
				"W" if r_bare.won else ("A" if r_bare.aborted else "L"), int(r_bare.turns),
				"W" if r_yinmo.won else ("A" if r_yinmo.aborted else "L"), int(r_yinmo.turns), int(r_yinmo.kill_mp_triggers), float(r_yinmo.kill_mp_raw), float(r_yinmo.kill_mp_actual),
				"W" if r_belt.won else ("A" if r_belt.aborted else "L"), int(r_belt.turns), str(belt_only_snap.exact_match),
			])
		per_tpl[str(tpl)] = {
			"diff": diff,
			"floor": fi,
			"level": lv,
			"seeds": seed_rows,
			"summary": {
				"bare_slot": _summarize_arm(tpl_arms["bare_slot"]),
				"yinmo_24": _summarize_arm(tpl_arms["yinmo_24"]),
				"belt_135": _summarize_arm(tpl_arms["belt_135"]),
			},
		}

	var report := {
		"task": "T721",
		"source": "D310",
		"kill_mp_pct": XTianqiSuitFixed.KILL_MP_PCT,
		"floor": fi,
		"troop": int(GUARDIAN[fi]),
		"templates": template_keys,
		"seeds": use_seeds,
		"lines": lines,
		"elapsed_sec": snappedf(float(Time.get_ticks_msec() - t0) / 1000.0, 0.1),
		"belt_single_all_exact": belt_single_all_exact,
		"per_template": per_tpl,
		"overall": {
			"bare_slot": _summarize_arm(all_arms["bare_slot"]),
			"yinmo_24": _summarize_arm(all_arms["yinmo_24"]),
			"belt_135": _summarize_arm(all_arms["belt_135"]),
		},
	}

	if out_path != "":
		var abs_out := out_path if out_path.is_absolute_path() else ProjectSettings.globalize_path(out_path)
		DirAccess.make_dir_recursive_absolute(abs_out.get_base_dir())
		var f := FileAccess.open(abs_out, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(report, "  "))
			f.close()
			print("T721_OUT=", abs_out)

	XDemonCrown.path_override = prev_crown_path
	_reset_crown_file(tmp_crown)
	print("T721_SUMMARY=" + JSON.stringify(report.overall))
	print("T721_DONE|belt_exact=%s|elapsed=%.1fs" % [str(belt_single_all_exact), float(report.elapsed_sec)])
	get_tree().quit(0 if belt_single_all_exact else 1)
