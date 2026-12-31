extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T680 R1】符文之语招牌四批（2L～2O）T438 D271 五档基准队同种子消融对照（寻常／艰险／九死／炼狱／证道五档齐，3 种子，回合中位数＋胜率＋三态判剔除事件中止场＋逐场招牌判定证据）。
## T728：自动汇总（summary、T438_ROW、ablation_<mode>_summary.md）只算剔除中止后的有效场，按回合中位数出表；逐场 cases 保留全部并带 state。
## 队伍四名出战成员分别配备 2L／2M／2N／2O 四个批次的各 1 条招牌（全开 vs 全关招牌[仅 2K] vs 逐批关 2L／2M／2N／2O）：
##   位 0（2L）：坦克→187 庇护者（sanctuary），否则 140 战争呐喊（warcry）
##   位 1（2M）：有治疗招→169 治疗之神（divine_heal），否则 119 冻血（frost_blood）
##   位 2（2N）：163 祭礼（ritual）
##   位 3（2O）：106 丹书铁券（iron_oath，每场全队 1 次免死；若为 3 人队则位 0 留 2L、位 1 2M、位 2 2O）
##   其余出战位（若 >4）：177 疾风骤雨（chain_hit，2O）
## 参数：
##   --ablation=all_on|sig_off|no_2l|no_2m|no_2n|no_2o（单模式，配合 --out=<json>）
##   --modes=all_on,sig_off,no_2l,no_2m,no_2n,no_2o --out-dir=<dir>（同进程依次跑多模式，复用建池缓存，逐模式各写 ablation_<mode>.json）
##   --templates=X,A,B,C,D（默认五档齐：X=寻常、A=艰险、B=九死、C=炼狱、D=证道）
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑必带 --audio-driver Dummy。

var _ablation := "all_on"
var _modes: Array = []
var _out_dir := ""
var _role_map := {}


class AblationLogic extends VPLogic:
	var captured_sigs: Array = []
	var captured_stats: Dictionary = {}
	var captured_batches: Dictionary = {"2L": 0, "2M": 0, "2N": 0, "2O": 0}

	func end_battle(outcome := 0) -> void:
		if XTianqiRunewordSigs.on(state) and has_meta(XTianqiRunewordSigs.META_KEY):
			captured_stats = XTianqiRunewordSigs.stats(self)
			captured_batches = XTianqiRunewordSigs.batch_stats(captured_stats)
			var st := XTianqiRunewordSigs.debug_state(self)
			var amap: Dictionary = st.get("actor_sig", {})
			captured_sigs = []
			for a in actors:
				if a is XActor:
					var rec := XTianqiRunewords.active_of(a, state)
					var sig := str(amap.get(a, ""))
					captured_sigs.append({
						"actor_id": int(a.actor_id),
						"name": a.display_name(),
						"rw_id": int(rec.get("id", 0)),
						"rw_name": str(rec.get("name", "")),
						"sig": sig,
						"batch": XTianqiRunewordSigs.batch_of(sig),
					})
		else:
			captured_stats = {}
			captured_batches = {"2L": 0, "2M": 0, "2N": 0, "2O": 0}
			captured_sigs = []
			for a in actors:
				if a is XActor:
					var rec := XTianqiRunewords.active_of(a, state)
					var sig := str(rec.get("signature", ""))
					captured_sigs.append({
						"actor_id": int(a.actor_id),
						"name": a.display_name(),
						"rw_id": int(rec.get("id", 0)),
						"rw_name": str(rec.get("name", "")),
						"sig": sig,
						"batch": XTianqiRunewordSigs.batch_of(sig),
					})
		super.end_battle(outcome)


func _ready() -> void:
	var has_tpl_arg := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ablation="):
			_ablation = a.substr(11)
		elif a.begins_with("--modes="):
			_modes = Array(a.substr(8).split(",")).filter(func(x): return str(x).strip_edges() != "")
		elif a.begins_with("--out-dir="):
			_out_dir = a.substr(10)
		elif a.begins_with("--templates="):
			has_tpl_arg = true
	if not has_tpl_arg:
		template_keys = ["X", "A", "B", "C", "D"]
	var bl_path := "res://modes/xiyou/tianqi_data/base_line.json"
	if FileAccess.file_exists(bl_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(bl_path))
		if parsed is Dictionary:
			for k in parsed.get("actors", {}):
				_role_map[int(k)] = str((parsed.actors[k] as Dictionary).get("role", "输出"))
	super._ready()


static func _apply_ablation_switches(mode: String) -> void:
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiRunewords.STONE_TRANSITION = true
	XTianqiRunewordSigs.ENABLED = (mode != "sig_off")
	XTianqiRunewordSigs.BATCH_2L = (mode != "sig_off" and mode != "no_2l")
	XTianqiRunewordSigs.BATCH_2M = (mode != "sig_off" and mode != "no_2m")
	XTianqiRunewordSigs.BATCH_2N = (mode != "sig_off" and mode != "no_2n")
	XTianqiRunewordSigs.BATCH_2O = (mode != "sig_off" and mode != "no_2o")
	print("T680_ABLATION|mode=%s|en=%s|2L=%s|2M=%s|2N=%s|2O=%s" % [
		mode, str(XTianqiRunewordSigs.ENABLED), str(XTianqiRunewordSigs.BATCH_2L),
		str(XTianqiRunewordSigs.BATCH_2M), str(XTianqiRunewordSigs.BATCH_2N), str(XTianqiRunewordSigs.BATCH_2O)])


static func _ab_diff(tpl: String) -> String:
	if tpl == "X":
		return "xunchang"
	return template_diff(tpl)


static func _ab_build_tpl(tpl: String) -> String:
	return "A" if tpl == "X" else tpl


static func _ab_label(tpl: String) -> String:
	if tpl == "X":
		return "X_寻常顺推混搭对照(均req≈58)"
	return template_label(tpl)


static func _ab_offset(tpl: String) -> int:
	if tpl == "X":
		return 50000
	return _tpl_offset(tpl)


func _pick_ablation_teams(tpl: String) -> Array:
	if tpl != "X":
		return _pick_template_teams(tpl)
	var pools := _tier_role_pools("xunchang")
	var rng := RandomNumberGenerator.new()
	rng.seed = base_seed + _ab_offset("X") + 777
	var out := []
	var seen := {}
	var tries := 0
	while out.size() < teams_n and tries < teams_n * 300:
		tries += 1
		var shape := "A" if out.size() % 2 == 0 else "D"
		var used := {}
		var d1 := _pick_one(pools[XTier.STRONG]["输出"], used, rng)
		var d2 := _pick_one(pools[XTier.WEAK]["输出"], used, rng)
		var s3 := 0
		var r3 := ""
		if shape == "A":
			s3 = _pick_one(pools[XTier.WEAK]["坦克"] if not pools[XTier.WEAK]["坦克"].is_empty() else pools[XTier.STRONG]["坦克"], used, rng)
			r3 = "坦克"
		else:
			s3 = _pick_one(pools[XTier.WEAK]["辅助"], used, rng)
			r3 = "辅助"
		var rev_pool: Array = pools[XTier.STRONG]["复活辅助"] if not pools[XTier.STRONG]["复活辅助"].is_empty() else pools[XTier.STRONG]["辅助"]
		var s4 := _pick_one(rev_pool, used, rng)
		var field := [d1, d2, s3, s4]
		var roles := ["输出", "输出", r3, "辅助"]
		var helper := _pick_one(pools[XTier.WEAK]["全部"], used, rng)
		if field.any(func(x): return int(x) <= 0) or helper <= 0:
			continue
		var sk := field.duplicate()
		sk.sort()
		var key := str(sk) + "|" + str(helper)
		if seen.has(key):
			continue
		seen[key] = true
		out.append({
			"shape": shape,
			"field": field,
			"roles": roles,
			"helper": helper,
			"names": field.map(func(id): return str(XDB.rec("Actors", int(id)).get("name", str(id)))),
			"helper_name": str(XDB.rec("Actors", helper).get("name", str(helper))),
			"tiers": field.map(func(id): return XTianqiSkills.tier_of(int(id), true)),
			"helper_tier": XTianqiSkills.tier_of(helper, true),
		})
	return out


func _has_heal_skill(a: XActor) -> bool:
	for sid in a.skill_ids:
		var sk := XDB.rec("Skills", int(sid))
		if int((sk.get("damage", {}) as Dictionary).get("type", 0)) == 3:
			return true
	return false


func _pick_slot_rw(a: XActor, slot_idx: int) -> int:
	var role := str(_role_map.get(int(a.actor_id), "输出"))
	match slot_idx:
		0:
			return 187 if role == "坦克" else 140  # 2L：庇护者 / 战争呐喊
		1:
			return 169 if _has_heal_skill(a) else 119  # 2M：治疗之神 / 冻血
		2:
			return 163  # 2N：祭礼
		3:
			return 106  # 2O：丹书铁券（免死每场全队 1 次）
		_:
			return 177  # 2O：疾风骤雨（连携）


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	if use_ladder:
		strip_runes(s)
	var members := s.battle_members()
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
			var fallback_id: int = [140, 119, 163, 106][mini(idx, 3)]
			var frec := XTianqiRunewords.recipe_by_id(fallback_id)
			for eq in a.equips:
				if eq is Dictionary and str(eq.get("kind", "")) == str(frec.slot):
					eq["runewords"] = [fallback_id]
					eq["runewordName"] = str(frec.name)
					eq["_rw_clean"] = true
					break
		a.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
		a.refresh_passive()
	var lg := AblationLogic.new()
	var res := _fight_d271_floor(s, f, ln, sd, lg)
	res["equipped_sigs"] = lg.captured_sigs
	res["sig_stats"] = lg.captured_stats
	res["batch_triggers"] = lg.captured_batches
	return res


## 三态判（同 T527 胜率三态.py）：胜／负／超时（打满 max_turns 没分胜负）／中止（被事件结束、准备失败，或没分胜负且没打满）
static func _case_state(c: Dictionary, mt: int) -> String:
	if bool(c.get("won", false)):
		return "won"
	if bool(c.get("lost", false)):
		return "lost"
	if bool(c.get("aborted", false)) or c.has("error") or int(c.get("turns", 0)) < mt:
		return "aborted"
	return "timeout"


static func _median(xs: Array) -> float:
	if xs.is_empty():
		return -1.0
	var v := xs.duplicate()
	v.sort()
	var m := v.size() >> 1
	return float(v[m]) if v.size() % 2 == 1 else (float(v[m - 1]) + float(v[m])) / 2.0


## 有效场（剔中止）回合中位数、胜场回合中位数、中止数、总场数；_aggregate 的 timeouts 改按三态判重算
static func _kept_medians(all_cases: Array, kept: Array) -> Dictionary:
	var turns := []
	var won_turns := []
	var to := 0
	for c in kept:
		turns.append(int(c.turns))
		if str(c.state) == "won":
			won_turns.append(int(c.turns))
		elif str(c.state) == "timeout":
			to += 1
	return {"n_total": all_cases.size(), "aborted": all_cases.size() - kept.size(), "timeouts": to,
		"turns_median": _median(turns), "turns_won_median": _median(won_turns)}


static func _fmt_med(v) -> String:
	var f := float(v)
	if f < 0.0:
		return "—"
	return str(int(f)) if is_equal_approx(f, floorf(f)) else "%.1f" % f


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t680_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	var run_modes: Array = _modes if not _modes.is_empty() else [_ablation]
	clear_pick_cache()

	# 预先抽好五档阵容（同进程多模式共用同队、同种子）
	var teams_by_tpl := {}
	for tpl_raw in template_keys:
		var tpl := str(tpl_raw)
		var team_list := _pick_ablation_teams(tpl)
		if team_list.is_empty():
			push_error("T680_ABLATION: 模板 %s 抽不出合法阵容" % tpl)
			_cleanup_crown(tmp_crown, prev_crown_path)
			get_tree().quit(2)
			return
		teams_by_tpl[tpl] = team_list

	for mode_raw in run_modes:
		var mode := str(mode_raw)
		_apply_ablation_switches(mode)
		var t0 := Time.get_ticks_msec()
		var results := {}
		var mode_lines := ["T680_ABLATION|mode=%s|en=%s|2L=%s|2M=%s|2N=%s|2O=%s" % [
			mode, str(XTianqiRunewordSigs.ENABLED), str(XTianqiRunewordSigs.BATCH_2L),
			str(XTianqiRunewordSigs.BATCH_2M), str(XTianqiRunewordSigs.BATCH_2N), str(XTianqiRunewordSigs.BATCH_2O)]]
		var table_rows := ["| 档 | 层 | 胜/有效场 | 胜率 | 中止剔除 | 超时 | 回合中位数 | 胜场回合中位数 |", "|---|---|---|---|---|---|---|---|"]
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
			var hdr := "=== T438 TEMPLATE %s (%s) diff=%s artifact=%s teams=%d ===" % [
				tpl, _ab_label(tpl), diff, artifact_mode, team_list.size()]
			print(hdr)
			mode_lines.append(hdr)
			for f in floors:
				var fi := int(f)
				var lv := floor_level_cap(fi)
				var cases := []
				var gear_samples := []
				for ti in team_list.size():
					var tinfo: Dictionary = team_list[ti]
					for si in seeds.size():
						var sd := int(seeds[si])
						var ln := str(lines[(ti * seeds.size() + si) % lines.size()])
						var build_seed := base_seed + _ab_offset(tpl) + fi * 1000 + ti * 100 + sd
						_reset_crown_file(tmp_crown)
						var tb0 := Time.get_ticks_msec()
						var built := _build_state(build_tpl, diff, tinfo, fi, lv, ln, build_seed)
						var tb1 := Time.get_ticks_msec()
						if si == 0:
							gear_samples.append(built.gear_stats)
						var rec := _fight_floor(built.state, fi, ln, build_seed)
						var tf1 := Time.get_ticks_msec()
						rec["team_idx"] = ti
						rec["team"] = tinfo.field
						rec["helper"] = int(tinfo.helper)
						rec["seed"] = sd
						rec["line"] = ln
						rec["artifacts"] = built.artifacts
						var bt: Dictionary = rec.get("batch_triggers", {})
						cases.append(rec)
						if verbose:
							print("  [%s %s f=%d %s t%d s%d] won=%s turns=%d build=%dms fight=%dms batches=%s stats=%s" % [
								mode, tpl, fi, ln, ti, sd, str(rec.won), int(rec.turns), tb1 - tb0, tf1 - tb1,
								JSON.stringify(bt), JSON.stringify(rec.get("sig_stats", {}))])
				# T728（T680 复核 P3-3）＋T725：三态判显式剔除事件中止场，汇总与 batch_sum 均只算有效场（kept）
				var kept := []
				var batch_sum := {"2L": 0, "2M": 0, "2N": 0, "2O": 0}
				for c in cases:
					c["state"] = _case_state(c, max_turns)
					if str(c.state) != "aborted":
						kept.append(c)
						var cbt: Dictionary = c.get("batch_triggers", {})
						for bk in batch_sum:
							batch_sum[bk] = int(batch_sum[bk]) + int(cbt.get(bk, 0))
				var agg := _aggregate(kept)
				agg.merge(_kept_medians(cases, kept), true)
				var gagg := _aggregate_gear(gear_samples)
				tpl_out.floors[str(fi)] = {"level": lv, "summary": agg, "gear": gagg, "batch_triggers_sum": batch_sum, "cases": cases}
				tpl_out.gear_summary[str(fi)] = gagg
				var row_line := "T438_ROW tpl=%s diff=%s art=%s floor=%d line=ALL lv=%d win=%d/%d(%.1f%%) aborted=%d timeouts=%d inst=%d turns_med=%s won_turns_med=%s dead=%.2f falls=%.2f req=%.1f(med=%.0f,%d..%d) myth=%.1f%% batches=2L:%d,2M:%d,2N:%d,2O:%d" % [
					tpl, diff, artifact_mode, fi, lv, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0, int(agg.aborted), int(agg.timeouts),
					int(agg.instant_losses), _fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median), float(agg.deaths_mean), float(agg.falls_mean),
					float(gagg.req_mean), float(gagg.req_median), int(gagg.req_min), int(gagg.req_max), float(gagg.myth_ratio) * 100.0,
					int(batch_sum["2L"]), int(batch_sum["2M"]), int(batch_sum["2N"]), int(batch_sum["2O"])]
				print(row_line)
				mode_lines.append(row_line)
				table_rows.append("| %s | %d | %d/%d | %.1f%% | %d | %d | %s | %s |" % [
					_ab_label(tpl), fi, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0, int(agg.aborted), int(agg.timeouts),
					_fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median)])
			results[tpl] = tpl_out

		var table_md := "### T680 消融汇总 mode=%s（三态判剔除事件中止场，回合中位数）\n\n%s\n" % [mode, "\n".join(table_rows)]
		print(table_md)
		var elapsed := (Time.get_ticks_msec() - t0) / 1000.0
		var done_line := "T438_DONE mode=%s seconds=%.2f" % [mode, elapsed]
		print(done_line)
		mode_lines.append(done_line)
		var out := {
			"version": 3,
			"task": "T680_R1",
			"basis": "D271",
			"ablation_mode": mode,
			"switches": {
				"ENABLED": XTianqiRunewordSigs.ENABLED,
				"BATCH_2L": XTianqiRunewordSigs.BATCH_2L,
				"BATCH_2M": XTianqiRunewordSigs.BATCH_2M,
				"BATCH_2N": XTianqiRunewordSigs.BATCH_2N,
				"BATCH_2O": XTianqiRunewordSigs.BATCH_2O,
			},
			"floors": floors,
			"lines": lines,
			"teams_per_template": teams_n,
			"seeds": seeds,
			"max_turns": max_turns,
			"base_seed": base_seed,
			"force_diff": force_diff,
			"artifact_mode": artifact_mode,
			"artifact_cap_table": XTianqiGear.table().get("artifact_cap", {}),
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
				push_error("T680_ABLATION: 无法写入 " + target_json)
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
	_cleanup_crown(tmp_crown, prev_crown_path)
	get_tree().quit.call_deferred(0)
