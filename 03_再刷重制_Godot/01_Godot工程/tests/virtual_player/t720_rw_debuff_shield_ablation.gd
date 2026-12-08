extends "res://tests/virtual_player/t680_runeword_ablation.gd"
## 【小A·T720】符文之语 2K 减益命中（debuff_rate_add）与护盾量（shield_mult）实战接线同种子消融对照。
## 口径与 T680 R1（T728 汇总口径）完全对齐：D271 五档（X/A/B/C/D）× 32～33 层 × 3 种子，三态判剔除事件中止场，按回合中位数＋胜率出表。
## 换穿策略（不改任何 D271 合法队伍成员）：
##   - 含 skill_rework 护盾卡（shield）的角色 → 73 坚不可摧（护盾量 +10%）
##   - 含 skill_rework 减益标（tags 含「减益」）的角色 → 62 施咒者（减益命中 +15%）
##   - 其余坦克位 → 73 坚不可摧；其余位按治疗/输出配 169 治疗之神 / 119 冻血
## 消融对照：同队同装同种子仅切换 XTianqiRunewords.WIRE_DEBUFF_SHIELD（wire_on=true vs wire_off=false），
## 同时逐场记录 debuff_state / debuff_param / shield 触发与翻盘次数证据。
## T725 计数口径修正（不改游戏战斗代码，通过子类 T720Logic 覆写 sequence_buff 实现）：
##   效果 32（能力弱化）仅当层数加深或剩余回合续时才计入 debuff_param_applied 与 debuff_param_flipped；
##   目标已满层（buffs[pid] == buff_limit）且未续时（buff_turns[pid] >= turns）的空操作不虚报命中/翻盘，单记 debuff_param_capped_noop。
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑必带 --audio-driver Dummy。

var _selftest := false


class T720Logic extends AblationLogic:
	var param_capped_noop := 0

	func sequence_buff(t: XBattler, pid: int, add: bool, buff: bool, turns: int, alien_routed := false) -> void:
		var track := add and not buff and not alien_routed and pid >= 0 and pid < t.buffs.size()
		var before_lv := int(t.buffs[pid]) if track else 0
		var before_turns := int(t.buff_turns[pid]) if track else 0
		super.sequence_buff(t, pid, add, buff, turns, alien_routed)
		if track:
			var changed := int(t.buffs[pid]) != before_lv or int(t.buff_turns[pid]) != before_turns
			if not changed and XTianqiRunewords._wire_audit_active and is_same(t, XTianqiRunewords._wire_expect_target) and XTianqiRunewords._wire_landed:
				XTianqiRunewords._wire_landed = false
				param_capped_noop += 1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--selftest":
			_selftest = true
	super._ready()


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
	var lg := T720Logic.new()
	XTianqiRunewords.begin_wire_audit()
	var res := _fight_d271_floor(s, f, ln, sd, lg)
	var ws := XTianqiRunewords.end_wire_audit()
	ws["debuff_param_capped_noop"] = lg.param_capped_noop
	res["wire_stats"] = ws
	res["equipped_rws"] = equipped
	res["equipped_sigs"] = lg.captured_sigs
	res["sig_stats"] = lg.captured_stats
	return res


static func _empty_wire_sum() -> Dictionary:
	return {
		"debuff_state_eval": 0, "debuff_state_resisted": 0, "debuff_state_applied": 0, "debuff_state_flipped": 0,
		"debuff_param_eval": 0, "debuff_param_applied": 0, "debuff_param_flipped": 0, "debuff_param_capped_noop": 0,
		"shield_eval": 0, "shield_base_total": 0.0, "shield_final_total": 0.0, "shield_bonus_total": 0.0,
	}


static func _accum_wire(acc: Dictionary, ws: Dictionary) -> void:
	for k in ["debuff_state_eval", "debuff_state_resisted", "debuff_state_applied", "debuff_state_flipped",
			"debuff_param_eval", "debuff_param_applied", "debuff_param_flipped", "debuff_param_capped_noop", "shield_eval"]:
		acc[k] = int(acc.get(k, 0)) + int(ws.get(k, 0))
	for fk in ["shield_base_total", "shield_final_total", "shield_bonus_total"]:
		acc[fk] = float(acc.get(fk, 0.0)) + float(ws.get(fk, 0.0))


class _SelftestEnemy extends XEnemy:
	var fixed_debuff_rate := 0.6
	var fixed_luk := -1.0

	func debuff_rate(_pid: int) -> float:
		return fixed_debuff_rate

	func param(id: int) -> float:
		if id == 7 and fixed_luk >= 0.0:
			return fixed_luk
		return super.param(id)


## T725 自检（--selftest）：验证效果 32 满层且未续时不计入 applied/flipped（记入 capped_noop），满层续时仍正常计入
func _run_selftest() -> void:
	_apply_t720_switches("wire_on")
	clear_pick_cache()
	var teams := _pick_ablation_teams("C")
	if teams.is_empty():
		push_error("T720_SELFTEST: 抽不出 C 档阵容")
		get_tree().quit(2)
		return
	var built := _build_state("C", "lianyu", teams[0], 32, floor_level_cap(32), "war", base_seed + 725)
	var s: XState = built.state
	XState._become_current(s)
	var a: XActor = s.battle_members()[0]
	var rec62 := XTianqiRunewords.recipe_by_id(62)
	for eq in a.equips:
		if eq is Dictionary:
			eq.erase("runewords")
			eq.erase("runewordName")
			if str(eq.get("kind", "")) == str(rec62.slot):
				eq["runewords"] = [62]
				eq["runewordName"] = str(rec62.name)
				eq["_rw_clean"] = true
	a.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
	a.refresh_passive()
	var lg := T720Logic.new()
	lg.setup(2, s, XBattleRandom.create("0000000000000725"))
	var e := _SelftestEnemy.new()
	e.setup(int(lg.enemies[0].enemy_id), 1, 100.0)
	e.fixed_debuff_rate = 0.6
	e.fixed_luk = float(a.luk)
	e.param_mark_dirty()
	e.param_refresh()
	var item := XDB.rec("Skills", 2078)  # 坏死光线（skill_rework 标了 ["减益"]，可触发 62 施咒者 debuff_rate_add=+15%）
	# 预置目标为满层（-2）、剩 4 回合：打 40 次 turns=3（满层且未续时）→ applied 与 flipped 必全为 0，capped_noop 必 > 0
	e.buffs[3] = e.buff_limit(3, false)
	e.buff_turns[3] = 4
	XTianqiRunewords.begin_wire_audit()
	for _i in 40:
		lg.add_debuff_effect(a, e, 3, 3, item)
	var ws_noop := XTianqiRunewords.end_wire_audit()
	var noop_cnt := lg.param_capped_noop
	# 再打 turns=6（满层但续时 4→6）→ 命中那次应正常计入 applied >= 1，且 buff_turns 更新为 6
	lg.param_capped_noop = 0
	e.buffs[3] = e.buff_limit(3, false)
	e.buff_turns[3] = 4
	XTianqiRunewords.begin_wire_audit()
	var renewed_ok := false
	for _i in 20:
		if lg.add_debuff_effect(a, e, 3, 6, item) and int(e.buff_turns[3]) == 6:
			renewed_ok = true
			break
	var ws_renew := XTianqiRunewords.end_wire_audit()
	lg.end_battle(1)
	var checks := {
		"rw_add_positive": XTianqiRunewords.battle_debuff_rate_add(a, item) > 0.0,
		"capped_noop_not_applied": int(ws_noop.get("debuff_param_applied", -1)) == 0,
		"capped_noop_not_flipped": int(ws_noop.get("debuff_param_flipped", -1)) == 0,
		"capped_noop_recorded": noop_cnt > 0 and int(ws_noop.get("debuff_param_eval", 0)) == 40,
		"capped_renew_still_applied": renewed_ok and int(ws_renew.get("debuff_param_applied", 0)) >= 1,
	}
	var ok := checks.values().all(func(v): return bool(v))
	print("T720_SELFTEST ok=%s checks=%s noop_cnt=%d noop=%s renew=%s" % [str(ok), JSON.stringify(checks), noop_cnt, JSON.stringify(ws_noop), JSON.stringify(ws_renew)])
	get_tree().quit.call_deferred(0 if ok else 1)


func _run() -> void:
	if _selftest:
		_run_selftest()
		return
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
			"| 档 | 层 | 胜/有效场 | 胜率 | 中止剔除 | 超时 | 回合中位数 | 胜场回合中位数 | 减益状态评/中/翻/免 | 减益弱化评/中/翻/满层空 | 护盾评/额外盾量 |",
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
						cases.append(rec)
				var kept := []
				for c in cases:
					c["state"] = _case_state(c, max_turns)
					if str(c.state) != "aborted":
						kept.append(c)
						_accum_wire(wire_sum, c.get("wire_stats", {}))
						_accum_wire(total_wire, c.get("wire_stats", {}))
				var agg := _aggregate(kept)
				agg.merge(_kept_medians(cases, kept), true)
				var gagg := _aggregate_gear(gear_samples)
				tpl_out.floors[str(fi)] = {"level": lv, "summary": agg, "gear": gagg, "wire_stats_sum": wire_sum, "cases": cases}
				tpl_out.gear_summary[str(fi)] = gagg
				var row_line := "T720_ROW tpl=%s diff=%s floor=%d lv=%d win=%d/%d(%.1f%%) aborted=%d timeouts=%d turns_med=%s won_turns_med=%s deb21=%d/%d/%d/%d deb32=%d/%d/%d/%d sh=%d/+%.0f" % [
					tpl, diff, fi, lv, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0, int(agg.aborted), int(agg.timeouts),
					_fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median),
					int(wire_sum.debuff_state_eval), int(wire_sum.debuff_state_applied), int(wire_sum.debuff_state_flipped), int(wire_sum.debuff_state_resisted),
					int(wire_sum.debuff_param_eval), int(wire_sum.debuff_param_applied), int(wire_sum.debuff_param_flipped), int(wire_sum.debuff_param_capped_noop),
					int(wire_sum.shield_eval), float(wire_sum.shield_bonus_total)]
				print(row_line)
				mode_lines.append(row_line)
				table_rows.append("| %s | %d | %d/%d | %.1f%% | %d | %d | %s | %s | %d/%d/%d/%d | %d/%d/%d/%d | %d/+%.0f |" % [
					_ab_label(tpl), fi, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0, int(agg.aborted), int(agg.timeouts),
					_fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median),
					int(wire_sum.debuff_state_eval), int(wire_sum.debuff_state_applied), int(wire_sum.debuff_state_flipped), int(wire_sum.debuff_state_resisted),
					int(wire_sum.debuff_param_eval), int(wire_sum.debuff_param_applied), int(wire_sum.debuff_param_flipped), int(wire_sum.debuff_param_capped_noop),
					int(wire_sum.shield_eval), float(wire_sum.shield_bonus_total)])
			results[tpl] = tpl_out

		var table_md := "### T720 2K 减益命中＋护盾量接线消融汇总 mode=%s（三态判剔除事件中止场，回合中位数；效果 32 满层且未续时记入「满层空」不计命中/翻盘）\n\n%s\n" % [mode, "\n".join(table_rows)]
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
