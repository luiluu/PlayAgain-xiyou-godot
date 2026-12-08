extends "res://tests/virtual_player/t680_runeword_ablation.gd"
## 【小A·T720】符文之语 2K 减益命中（debuff_rate_add）与护盾量（shield_mult）实战接线同种子消融对照。
## 口径与 T680 R1（T728 汇总口径）完全对齐：D271 五档（X/A/B/C/D）× 32～33 层 × 3 种子，三态判剔除事件中止场，按回合中位数＋胜率出表。
## 换穿策略（不改任何 D271 合法队伍成员）：
##   - 含 skill_rework 护盾卡（shield）的角色 → 73 坚不可摧（护盾量 +10%）
##   - 含 skill_rework 减益标（tags 含「减益」）的角色 → 62 施咒者（减益命中 +15%）
##   - 其余坦克位 → 73 坚不可摧；其余位按治疗/输出配 169 治疗之神 / 119 冻血
## 消融对照：同队同装同种子仅切换 XTianqiRunewords.WIRE_DEBUFF_SHIELD（wire_on=true vs wire_off=false），
## 同时逐场记录 debuff_state / debuff_param / shield 触发与翻盘次数证据。
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑必带 --audio-driver Dummy。


func _has_shield_card(a: XActor) -> bool:
	for sid in a.skill_ids:
		if XTianqiSkills.spec(int(sid)).has("shield"):
			return true
	return false


func _has_debuff_skill(a: XActor) -> bool:
	for sid in a.skill_ids:
		var tags: Array = XTianqiSkills.spec(int(sid)).get("tags", [])
		if tags.has("减益"):
			return true
	return false


var _cur_mode := ""


func _pick_slot_rw(a: XActor, slot_idx: int) -> int:
	if _cur_mode == "t680_wire_off":
		return super._pick_slot_rw(a, slot_idx)
	if _has_shield_card(a):
		return 73   # 坚不可摧（armor，shield +10%）
	if _has_debuff_skill(a):
		return 62   # 施咒者（weapon，debuff +15%）
	var role := str(_role_map.get(int(a.actor_id), "输出"))
	if role == "坦克":
		return 73   # 坚不可摧
	return 169 if _has_heal_skill(a) else 119


static func _apply_t720_switches(mode: String) -> void:
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiRunewords.STONE_TRANSITION = true
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = (mode == "wire_on")
	XTianqiRunewordSigs.ENABLED = true
	XTianqiRunewordSigs.BATCH_2L = true
	XTianqiRunewordSigs.BATCH_2M = true
	XTianqiRunewordSigs.BATCH_2N = true
	XTianqiRunewordSigs.BATCH_2O = true
	print("T720_ABLATION|mode=%s|wire=%s|rw_en=%s|rw_sa=%s|sig_en=%s" % [
		mode, str(XTianqiRunewords.WIRE_DEBUFF_SHIELD), str(XTianqiRunewords.ENABLED),
		str(XTianqiRunewords.STANDALONE), str(XTianqiRunewordSigs.ENABLED)])


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	if _cur_mode == "t680_wire_off":
		XTianqiRunewords.begin_wire_audit()
		var t680_res := super._fight_floor(s, f, ln, sd)
		t680_res["wire_stats"] = XTianqiRunewords.end_wire_audit()
		return t680_res
	XState._become_current(s)
	var members := s.battle_members()
	var equipped := []
	for idx in members.size():
		var a: XActor = members[idx]
		var rid := _pick_slot_rw(a, idx)
		var rec := XTianqiRunewords.recipe_by_id(rid)
		if rec.is_empty():
			continue
		var want_kind := str(rec.slot)
		var placed := false
		for eq in a.equips:
			if eq is Dictionary and str(eq.get("kind", "")) == want_kind:
				eq["runewords"] = [rid]
				eq["runewordName"] = str(rec.name)
				eq["_rw_clean"] = true
				placed = true
				break
		if not placed:
			var fallback_id := 62 if want_kind == "armor" else 73
			var frec := XTianqiRunewords.recipe_by_id(fallback_id)
			for eq in a.equips:
				if eq is Dictionary and str(eq.get("kind", "")) == str(frec.slot):
					eq["runewords"] = [fallback_id]
					eq["runewordName"] = str(frec.name)
					eq["_rw_clean"] = true
					break
		a.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
		a.refresh_passive()
		var act_rw := XTianqiRunewords.active_of(a, s)
		equipped.append({
			"actor_id": int(a.actor_id),
			"name": a.display_name(),
			"rw_id": int(act_rw.get("id", 0)),
			"rw_name": str(act_rw.get("name", "")),
			"stat_kind": str(act_rw.get("stat_kind", "")),
			"pct": int(act_rw.get("pct", 0)),
			"has_debuff_skill": _has_debuff_skill(a),
			"has_shield_card": _has_shield_card(a),
		})
	var lg := AblationLogic.new()
	XTianqiRunewords.begin_wire_audit()
	var res := _fight_d271_floor(s, f, ln, sd, lg)
	res["wire_stats"] = XTianqiRunewords.end_wire_audit()
	res["equipped_rws"] = equipped
	res["equipped_sigs"] = lg.captured_sigs
	res["sig_stats"] = lg.captured_stats
	return res


static func _empty_wire_sum() -> Dictionary:
	return {
		"debuff_state_eval": 0, "debuff_state_resisted": 0, "debuff_state_applied": 0, "debuff_state_flipped": 0,
		"debuff_param_eval": 0, "debuff_param_applied": 0, "debuff_param_flipped": 0,
		"shield_eval": 0, "shield_base_total": 0.0, "shield_final_total": 0.0, "shield_bonus_total": 0.0,
	}


static func _accum_wire(acc: Dictionary, ws: Dictionary) -> void:
	for k in ["debuff_state_eval", "debuff_state_resisted", "debuff_state_applied", "debuff_state_flipped",
			"debuff_param_eval", "debuff_param_applied", "debuff_param_flipped", "shield_eval"]:
		acc[k] = int(acc.get(k, 0)) + int(ws.get(k, 0))
	for fk in ["shield_base_total", "shield_final_total", "shield_bonus_total"]:
		acc[fk] = float(acc.get(fk, 0.0)) + float(ws.get(fk, 0.0))


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t720_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	var run_modes: Array = _modes if not _modes.is_empty() else (["wire_off", "wire_on"] if _ablation == "all_on" else [_ablation])
	clear_pick_cache()

	var teams_by_tpl := {}
	for tpl_raw in template_keys:
		var tpl := str(tpl_raw)
		var team_list := _pick_ablation_teams(tpl)
		if team_list.is_empty():
			push_error("T720_ABLATION: 模板 %s 抽不出合法阵容" % tpl)
			_cleanup_crown(tmp_crown, prev_crown_path)
			get_tree().quit(2)
			return
		teams_by_tpl[tpl] = team_list

	for mode_raw in run_modes:
		var mode := str(mode_raw)
		_cur_mode = mode
		_apply_t720_switches(mode)
		var t0 := Time.get_ticks_msec()
		var results := {}
		var total_wire := _empty_wire_sum()
		var mode_lines := ["T720_ABLATION|mode=%s|wire=%s" % [mode, str(XTianqiRunewords.WIRE_DEBUFF_SHIELD)]]
		var table_rows := [
			"| 档 | 层 | 胜/有效场 | 胜率 | 中止剔除 | 超时 | 回合中位数 | 胜场回合中位数 | 减益状态评/中/翻/免 | 减益弱化评/中/翻 | 护盾评/额外盾量 |",
			"|---|---|---|---|---|---|---|---|---|---|---|",
		]
		for tpl_raw in template_keys:
			var tpl := str(tpl_raw)
			var diff := force_diff if force_diff != "" else _ab_diff(tpl)
			var build_tpl := _ab_build_tpl(tpl)
			var team_list: Array = teams_by_tpl[tpl]
			var tpl_out := {
				"template": tpl,
				"build_template": build_tpl,
				"label": _ab_label(tpl),
				"difficulty": diff,
				"artifact_mode": artifact_mode,
				"teams": team_list,
				"floors": {},
				"gear_summary": {},
			}
			var hdr := "=== T720 TEMPLATE %s (%s) diff=%s artifact=%s teams=%d ===" % [
				tpl, _ab_label(tpl), diff, artifact_mode, team_list.size()]
			print(hdr)
			mode_lines.append(hdr)
			for f in floors:
				var fi := int(f)
				var lv := floor_level_cap(fi)
				var cases := []
				var gear_samples := []
				var wire_sum := _empty_wire_sum()
				for ti in team_list.size():
					var tinfo: Dictionary = team_list[ti]
					for si in seeds.size():
						var sd := int(seeds[si])
						var ln := str(lines[(ti * seeds.size() + si) % lines.size()])
						var build_seed := base_seed + _ab_offset(tpl) + fi * 1000 + ti * 100 + sd
						_reset_crown_file(tmp_crown)
						var built := _build_state(build_tpl, diff, tinfo, fi, lv, ln, build_seed)
						if si == 0:
							gear_samples.append(built.gear_stats)
						var rec := _fight_floor(built.state, fi, ln, build_seed)
						rec["team_idx"] = ti
						rec["team"] = tinfo.field
						rec["helper"] = int(tinfo.helper)
						rec["seed"] = sd
						rec["line"] = ln
						rec["artifacts"] = built.artifacts
						_accum_wire(wire_sum, rec.get("wire_stats", {}))
						_accum_wire(total_wire, rec.get("wire_stats", {}))
						cases.append(rec)
				var kept := []
				for c in cases:
					c["state"] = _case_state(c, max_turns)
					if str(c.state) != "aborted":
						kept.append(c)
				var agg := _aggregate(kept)
				agg.merge(_kept_medians(cases, kept), true)
				var gagg := _aggregate_gear(gear_samples)
				tpl_out.floors[str(fi)] = {"level": lv, "summary": agg, "gear": gagg, "wire_stats_sum": wire_sum, "cases": cases}
				tpl_out.gear_summary[str(fi)] = gagg
				var row_line := "T720_ROW tpl=%s diff=%s floor=%d lv=%d win=%d/%d(%.1f%%) aborted=%d timeouts=%d turns_med=%s won_turns_med=%s deb21=%d/%d/%d/%d deb32=%d/%d/%d sh=%d/+%.0f" % [
					tpl, diff, fi, lv, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0, int(agg.aborted), int(agg.timeouts),
					_fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median),
					int(wire_sum.debuff_state_eval), int(wire_sum.debuff_state_applied), int(wire_sum.debuff_state_flipped), int(wire_sum.debuff_state_resisted),
					int(wire_sum.debuff_param_eval), int(wire_sum.debuff_param_applied), int(wire_sum.debuff_param_flipped),
					int(wire_sum.shield_eval), float(wire_sum.shield_bonus_total)]
				print(row_line)
				mode_lines.append(row_line)
				table_rows.append("| %s | %d | %d/%d | %.1f%% | %d | %d | %s | %s | %d/%d/%d/%d | %d/%d/%d | %d/+%.0f |" % [
					_ab_label(tpl), fi, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0, int(agg.aborted), int(agg.timeouts),
					_fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median),
					int(wire_sum.debuff_state_eval), int(wire_sum.debuff_state_applied), int(wire_sum.debuff_state_flipped), int(wire_sum.debuff_state_resisted),
					int(wire_sum.debuff_param_eval), int(wire_sum.debuff_param_applied), int(wire_sum.debuff_param_flipped),
					int(wire_sum.shield_eval), float(wire_sum.shield_bonus_total)])
			results[tpl] = tpl_out

		var table_md := "### T720 2K 减益命中＋护盾量接线消融汇总 mode=%s（三态判剔除事件中止场，回合中位数）\n\n%s\n" % [mode, "\n".join(table_rows)]
		print(table_md)
		var elapsed := (Time.get_ticks_msec() - t0) / 1000.0
		var done_line := "T720_DONE mode=%s seconds=%.2f total_wire=%s" % [mode, elapsed, JSON.stringify(total_wire)]
		print(done_line)
		mode_lines.append(done_line)
		var out := {
			"version": 1,
			"task": "T720",
			"basis": "D271",
			"ablation_mode": mode,
			"switches": {
				"RW_ENABLED": XTianqiRunewords.ENABLED,
				"RW_STANDALONE": XTianqiRunewords.STANDALONE,
				"RW_STONE_TRANSITION": XTianqiRunewords.STONE_TRANSITION,
				"RW_WIRE_DEBUFF_SHIELD": XTianqiRunewords.WIRE_DEBUFF_SHIELD,
				"SIG_ENABLED": XTianqiRunewordSigs.ENABLED,
			},
			"floors": floors,
			"lines": lines,
			"teams_per_template": teams_n,
			"seeds": seeds,
			"max_turns": max_turns,
			"base_seed": base_seed,
			"force_diff": force_diff,
			"artifact_mode": artifact_mode,
			"wire_stats_total": total_wire,
			"seconds": elapsed,
			"templates": results,
		}
		var target_json := out_path
		if _out_dir != "":
			target_json = _out_dir.path_join("ablation_%s.json" % mode)
		if target_json != "":
			var dir := target_json.get_base_dir()
			if dir != "":
				DirAccess.make_dir_recursive_absolute(dir)
			var fh := FileAccess.open(target_json, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify(out, "  "))
				fh.close()
			else:
				push_error("T720_ABLATION: 无法写入 " + target_json)
			if _out_dir != "":
				var log_path := _out_dir.path_join("ablation_%s.log" % mode)
				var lfh := FileAccess.open(log_path, FileAccess.WRITE)
				if lfh != null:
					lfh.store_string("\n".join(mode_lines) + "\n")
					lfh.close()
				var tfh := FileAccess.open(_out_dir.path_join("ablation_%s_summary.md" % mode), FileAccess.WRITE)
				if tfh != null:
					tfh.store_string(table_md)
					tfh.close()

	XEnemy.force_roll = -1.0
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	_cleanup_crown(tmp_crown, prev_crown_path)
	get_tree().quit.call_deferred(0)
