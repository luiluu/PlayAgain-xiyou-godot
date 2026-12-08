extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T721】D310／D316 #24 饮魔击杀回魔与 #135 黄金腰包（D316「黄金，黄金！」）D271 量数脚手架。
## 继承 T438 D271 脚手架与 T689 VP_TEST_MODE 护栏；只测不改游戏本体与数值表。
## 口径（来源 D310＋R2 P2-2 修订）：
## - 基准队 D271 A／C 档，32 层（守层者伏羲，Troop 468）；
## - 种子数 3（默认 1,2,3），对应 war／famine／death 三线；
## - 三组对照（同一构造种子，共 2×3×3＝18 场）：
##   1) yinmo_ctrl（同底材无固有特效对照）：清空 4 主力护手（etype 6）与腰带（etype 8）栏位后，护手栏穿去除了 suits[24] 的 A632 底材（八项属性、攻击速度+3 特性完全一致，仅差 #24 饮魔固有特效）；
##   2) yinmo_24（同底材含 #24 饮魔固有特效）：同上清栏后 4 主力护手栏穿完整 A632 麦克莱恩的饮魔手套；
##   3) belt_135（穿戴单件 #135 黄金腰包）：同上清栏后 4 主力腰带栏穿 A2543 黄金腰包（D316 掉率／金钱各 +5%，无 699／700 旧减益）；
## - 另在同队队长上测「纯空装 vs 单件穿 A2543」的八项属性、param_state 全 0（无 699／700 减益）与掉率／金钱各 +5% 单来源实测值；
## - 统计量：回合中位数、整场回魔量（理论回魔量 mp_raw 与计入蓝量上限的实回量 mp_actual、触发次数）、八项属性与掉率／金钱实测值；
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


func _yinmo_plain() -> Dictionary:
	var rec := _db_gear("armor", 632)
	var eq: Dictionary = (rec.get("equipment", {}) as Dictionary).duplicate(true)
	eq["suits"] = []
	rec["equipment"] = eq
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
	for i in range(8):
		var pre_i := (a.param_base(i) + a.param_plus(i)) * a.param_rate(i) * a.param_buff_rate(i)
		params.append(int(a.param(i)))
		pre.append(snappedf(pre_i, 0.01))
		ps.append(a.param_state(i, pre_i))
		ps_1000.append(a.param_state(i, 1000.0))
	var st_ids := a.states().map(func(x): return int(x.get("id", 0)))
	var zero_ps := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	return {
		"params": params,
		"pre": pre,
		"param_state": ps,
		"param_state_1000": ps_1000,
		"states": st_ids,
		"no_debuff": ps == zero_ps and ps_1000 == zero_ps and not st_ids.has(699) and not st_ids.has(700),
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
	var yinmo_ctrl := _yinmo_plain()
	var yinmo := _db_gear("armor", 632)
	var belt := _db_gear("armor", 2543)
	for a in bms:
		_clear_slots(a, [6, 8])
		if arm == "yinmo_ctrl":
			_put_in_etype(a, 6, yinmo_ctrl)
		elif arm == "yinmo_24":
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
		"lead_no_debuff": lead_snap.no_debuff if arm == "belt_135" else true,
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


func _validate_fights(all_arms: Dictionary, max_t: int) -> Array:
	var fails: Array = []
	for arm in ["yinmo_ctrl", "yinmo_24", "belt_135"]:
		var rows: Array = all_arms.get(arm, [])
		if rows.is_empty():
			fails.append("%s: 无战斗样本" % arm)
			continue
		for r in rows:
			var tag := "%s/%s/sd=%d" % [arm, str(r.get("tpl", "")), int(r.get("seed", 0))]
			var won := bool(r.get("won", false))
			var lost := bool(r.get("lost", false))
			var to := bool(r.get("timeout", false))
			var ab := bool(r.get("aborted", false))
			var turns := int(r.get("turns", 0))
			var trigs := int(r.get("kill_mp_triggers", 0))
			var mp_raw := float(r.get("kill_mp_raw", 0.0))
			var mp_act := float(r.get("kill_mp_actual", 0.0))
			if ab:
				fails.append("%s: 事件中止(aborted=true)" % tag)
			var flags_sum := (1 if won else 0) + (1 if lost else 0) + (1 if to else 0)
			if flags_sum != 1:
				fails.append("%s: 胜负状态异常(won=%s,lost=%s,timeout=%s)" % [tag, str(won), str(lost), str(to)])
			if turns < 1 or turns > max_t:
				fails.append("%s: 回合越界(turns=%d,max=%d)" % [tag, turns, max_t])
			elif to and turns != max_t:
				fails.append("%s: 超时回合未满上限(turns=%d,max=%d)" % [tag, turns, max_t])
			if arm == "belt_135" and not bool(r.get("lead_no_debuff", false)):
				fails.append("%s: 黄金腰包实打队长出现旧减益" % tag)
			if arm == "yinmo_ctrl" or arm == "belt_135":
				if trigs != 0 or not is_zero_approx(mp_raw) or not is_zero_approx(mp_act):
					fails.append("%s: 非饮魔臂误触发回魔(trig=%d,raw=%.2f,act=%.2f)" % [tag, trigs, mp_raw, mp_act])
			else:
				if trigs < 0 or mp_raw < 0.0 or mp_act < 0.0 or mp_act > mp_raw + 0.01:
					fails.append("%s: 饮魔回魔量非法(trig=%d,raw=%.2f,act=%.2f)" % [tag, trigs, mp_raw, mp_act])
				if (trigs > 0) != (mp_raw > 0.0):
					fails.append("%s: 饮魔触发次数与理论回魔不一致(trig=%d,raw=%.2f)" % [tag, trigs, mp_raw])
				if won and (trigs < 1 or mp_raw <= 0.0):
					fails.append("%s: 饮魔胜场未触发击杀回魔(trig=%d,raw=%.2f)" % [tag, trigs, mp_raw])
	var y_rows: Array = all_arms.get("yinmo_24", [])
	var y_wins := y_rows.filter(func(r): return bool(r.get("won", false))).size()
	var y_trig_sum := 0
	var y_raw_sum := 0.0
	var y_act_sum := 0.0
	for r in y_rows:
		y_trig_sum += int(r.get("kill_mp_triggers", 0))
		y_raw_sum += float(r.get("kill_mp_raw", 0.0))
		y_act_sum += float(r.get("kill_mp_actual", 0.0))
	if template_keys.has("C") and y_wins < 1:
		fails.append("yinmo_24: 含 C 档样本却 0 胜，无法验证实战击杀回魔")
	if y_wins > 0 and (y_trig_sum < y_wins or y_raw_sum <= 0.0 or y_act_sum <= 0.0):
		fails.append("yinmo_24: 胜场汇总回魔异常(wins=%d,trig=%d,raw=%.2f,act=%.2f)" % [y_wins, y_trig_sum, y_raw_sum, y_act_sum])
	return fails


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
	var all_arms := {"yinmo_ctrl": [], "yinmo_24": [], "belt_135": []}
	var belt_single_all_ok := true
	var ctrl_params_all_equal := true

	for tpl in template_keys:
		var diff := force_diff if force_diff != "" else template_diff(str(tpl))
		var team_list := _pick_template_teams(str(tpl))
		var tinfo: Dictionary = team_list[0]
		var seed_rows := []
		var tpl_arms := {"yinmo_ctrl": [], "yinmo_24": [], "belt_135": []}
		for si in use_seeds.size():
			var sd := int(use_seeds[si])
			var ln := str(lines[si % lines.size()])
			var build_seed := base_seed + _tpl_offset(str(tpl)) + fi * 1000 + sd

			# 一、纯空装 vs 单件穿黄金腰包（A2543，D315 撤旧减益＋D316 掉率／金钱各 +5%）实测对照
			_reset_crown_file(tmp_crown)
			var built0 := _build_state(str(tpl), diff, tinfo, fi, lv, ln, build_seed)
			var s0: XState = built0.state
			XState._become_current(s0)
			var lead0: XActor = s0.battle_members()[0]
			_equip_only(lead0, [])
			var bare_snap := _param_snapshot(lead0)
			var bare_drop := XTianqiDrop.party_bonus(s0, [lead0])
			var bare_money := XTianqiMoney.income_bonus([lead0], s0)
			var bare_src_n := XTianqiDrop.sources_of(lead0).size()
			_equip_only(lead0, [_db_gear("armor", 2543)])
			var belt_only_snap := _param_snapshot(lead0)
			var belt_drop_gain := snappedf(XTianqiDrop.party_bonus(s0, [lead0]) - bare_drop, 0.01)
			var belt_money_gain := snappedf(XTianqiMoney.income_bonus([lead0], s0) - bare_money, 0.01)
			var belt_src_all := XTianqiDrop.sources_of(lead0)
			var belt_fixed_src := belt_src_all.filter(func(x): return str(x.name) == XTianqiSuitFixed.LABEL_DROP_SRC)
			var belt_src_gain := belt_src_all.size() - bare_src_n
			var belt_d316_ok := bool(belt_only_snap.no_debuff) and is_equal_approx(belt_drop_gain, 5.0) \
				and is_equal_approx(belt_money_gain, 5.0) and belt_src_gain == 1 \
				and belt_fixed_src.size() == 1 and is_equal_approx(float(belt_fixed_src[0].value), 5.0)
			if not belt_d316_ok:
				belt_single_all_ok = false

			# 二、32 层实打三臂对照（同底材无固有特效 vs 同底材含 #24 饮魔 vs 单穿 #135 黄金腰包）
			var r_ctrl := _fight_arm(str(tpl), diff, tinfo, fi, lv, ln, build_seed, sd, tmp_crown, "yinmo_ctrl")
			var r_yinmo := _fight_arm(str(tpl), diff, tinfo, fi, lv, ln, build_seed, sd, tmp_crown, "yinmo_24")
			var r_belt := _fight_arm(str(tpl), diff, tinfo, fi, lv, ln, build_seed, sd, tmp_crown, "belt_135")
			if r_ctrl.lead_params != r_yinmo.lead_params:
				ctrl_params_all_equal = false
			for r in [r_ctrl, r_yinmo, r_belt]:
				r["tpl"] = str(tpl)
				r["seed"] = sd
				r["line"] = ln
			tpl_arms["yinmo_ctrl"].append(r_ctrl)
			tpl_arms["yinmo_24"].append(r_yinmo)
			tpl_arms["belt_135"].append(r_belt)
			all_arms["yinmo_ctrl"].append(r_ctrl)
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
					"belt_param_state_1000": belt_only_snap.param_state_1000,
					"belt_no_debuff": belt_only_snap.no_debuff,
					"drop_gain": belt_drop_gain,
					"money_gain": belt_money_gain,
					"drop_src_gain": belt_src_gain,
					"d316_ok": belt_d316_ok,
				},
				"fights": {
					"yinmo_ctrl": r_ctrl,
					"yinmo_24": r_yinmo,
					"belt_135": r_belt,
				},
			})
			print("T721_SEED|tpl=%s|sd=%d|ln=%s|ctrl=%s/%dT|yinmo=%s/%dT(trig=%d,mp_raw=%.0f,mp_act=%.0f)|belt=%s/%dT(d316_ok=%s,drop=+%.0f,money=+%.0f)" % [
				str(tpl), sd, ln,
				"W" if r_ctrl.won else ("A" if r_ctrl.aborted else "L"), int(r_ctrl.turns),
				"W" if r_yinmo.won else ("A" if r_yinmo.aborted else "L"), int(r_yinmo.turns), int(r_yinmo.kill_mp_triggers), float(r_yinmo.kill_mp_raw), float(r_yinmo.kill_mp_actual),
				"W" if r_belt.won else ("A" if r_belt.aborted else "L"), int(r_belt.turns), str(belt_d316_ok), belt_drop_gain, belt_money_gain,
			])
		per_tpl[str(tpl)] = {
			"diff": diff,
			"floor": fi,
			"level": lv,
			"seeds": seed_rows,
			"summary": {
				"yinmo_ctrl": _summarize_arm(tpl_arms["yinmo_ctrl"]),
				"yinmo_24": _summarize_arm(tpl_arms["yinmo_24"]),
				"belt_135": _summarize_arm(tpl_arms["belt_135"]),
			},
		}

	var fight_failures := _validate_fights(all_arms, max_turns)
	var fight_checks_ok := fight_failures.is_empty()
	var report := {
		"task": "T721",
		"source": "D310+D316+R2",
		"kill_mp_pct": XTianqiSuitFixed.KILL_MP_PCT,
		"floor": fi,
		"troop": int(GUARDIAN[fi]),
		"templates": template_keys,
		"seeds": use_seeds,
		"lines": lines,
		"elapsed_sec": snappedf(float(Time.get_ticks_msec() - t0) / 1000.0, 0.1),
		"ctrl_params_all_equal": ctrl_params_all_equal,
		"belt_single_all_ok": belt_single_all_ok,
		"fight_checks_ok": fight_checks_ok,
		"fight_failures": fight_failures,
		"per_template": per_tpl,
		"overall": {
			"yinmo_ctrl": _summarize_arm(all_arms["yinmo_ctrl"]),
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
	var ok_all := belt_single_all_ok and ctrl_params_all_equal and fight_checks_ok
	if not fight_checks_ok:
		push_error("T721 逐场断言失败：%s" % JSON.stringify(fight_failures))
	print("T721_DONE|belt_d316_ok=%s|ctrl_eq=%s|fight_ok=%s|fails=%d|elapsed=%.1fs" % [
		str(belt_single_all_ok), str(ctrl_params_all_equal), str(fight_checks_ok), fight_failures.size(), float(report.elapsed_sec)])
	get_tree().quit(0 if ok_all else 1)
