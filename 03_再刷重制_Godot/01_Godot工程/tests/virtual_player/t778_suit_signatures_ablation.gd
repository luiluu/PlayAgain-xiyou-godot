extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T778】2D 十二套招牌套正式玩法（D340）D271 五档三种子消融脚手架。
## 口径：D271 五档基准队（X 寻常／A 艰险／B 九死／C 炼狱／D 证道）× 33 层 × 1 队 × 3 种子（1,2,3 依次对应 war/famine/death），
## max_turns=25，artifact=none，三态判显式剔除事件中止场，逐种子列结果＋回合中位数＋胜率，来源 D290／D340。
##
## 对比模式（--modes=base_uncap,sig_pack_a,sig_pack_b）：
##   base_uncap   无套装基线（剥去原版与七印套装，保留随机词条与白板）
##   sig_pack_a   招牌实装 A 组（全队覆盖 6 套）：
##                输出1：#201 红魔(3)+#210 云压(2)（红魔易伤对冲＋云压暗队增幅）
##                输出2：#220 龙人传说(3)+#182 古代遗迹(2)（龙人满层＋古代遗迹开局 TP 节奏）
##                坦辅 ：#187 不死蚩尤(6)+#217 至臻幸运女神(2)（蚩尤反伤占比＋幸运女神回能）
##   sig_pack_b   招牌实装 B 组（全队覆盖另 6 套）：
##                输出1：#164 奥数璀璨(6)+#12 幸运女神(2)（奥数波动回蓝＋20% 余波）
##                输出2：#196 冰冷(3)+#160 剑来(2)（冰冷叠层减速＋剑来 3574 爆发）
##                坦   ：#200 蓝染(3)+#182 古代遗迹(2)（蓝染 25% 魔法代伤长线生存）
##                辅   ：#181 九天玄女(5)+#6 秘术绸缎(4，按2套上限仅出5件玄女或2件小套，改搭#12幸运女神2件，另在单套档验#6秘术4件)
##   sig_mishu    #6 秘术绸缎(4)+#182 古代遗迹(2)（主输出全元素＋省蓝回魔专项对照）
##
## 复现示例（严格单进程前台、加 --audio-driver Dummy 与临时 HOME）：
##   HOME=/tmp/t778_home 03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy \
##     --path 03_再刷重制_Godot/01_Godot工程 res://tests/virtual_player/t778_suit_signatures_ablation.tscn -- \
##     --templates=X,A,B,C,D --floors=33 --teams=1 --seeds=1,2,3 --max-turns=25 \
##     --modes=base_uncap,sig_pack_a,sig_pack_b --out-dir=/tmp/t778_ablation

var _modes: Array = ["base_uncap", "sig_pack_a", "sig_pack_b"]
var _out_dir := ""
var _seed_only := 0
var _cur_mode := "sig_pack_a"
var _cur_tpl := ""


func _ready() -> void:
	var has_tpl_arg := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modes="):
			_modes = Array(a.substr(8).split(",")).filter(func(x): return str(x).strip_edges() != "")
		elif a.begins_with("--out-dir="):
			_out_dir = a.substr(10)
		elif a.begins_with("--seed-only="):
			_seed_only = int(a.substr(12))
		elif a.begins_with("--templates="):
			has_tpl_arg = true
	if not has_tpl_arg:
		template_keys = ["X", "A", "B", "C", "D"]
	super._ready()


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
			"shape": shape, "field": field, "roles": roles, "helper": helper,
			"names": field.map(func(id): return str(XDB.rec("Actors", int(id)).get("name", str(id)))),
			"helper_name": str(XDB.rec("Actors", helper).get("name", str(helper))),
			"tiers": field.map(func(id): return XTianqiSkills.tier_of(int(id), true)),
			"helper_tier": XTianqiSkills.tier_of(helper, true),
		})
	return out


static func _apply_mode_switches(mode: String) -> void:
	XTianqiLedger.CAP_NINE = false
	XTianqiLedger.SPLIT_CAPS = true
	XTianqiLedger.POOL_SUIT = true
	XTianqiSuits.ENABLED = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiSuits.PER_TIER = true
	XTianqiSuits.SIGNATURES = (mode != "legacy_2d_uncap")
	XTianqiBrandRealm.LINKS_ENABLED = true
	print("T778_ABLATION|mode=%s|cap_nine=%s|split_caps=%s|signatures=%s" % [
		mode, str(XTianqiLedger.CAP_NINE), str(XTianqiLedger.SPLIT_CAPS), str(XTianqiSuits.SIGNATURES)])


static func _tag_slots(a: XActor, by_et: Dictionary, etypes: Array, suit_id: int) -> void:
	for et in etypes:
		if not by_et.has(int(et)):
			continue
		var idx := int(by_et[int(et)])
		var c: Dictionary = a.equips[idx]
		var eq: Dictionary = c.get("equipment", {})
		var arr: Array = eq.get("suits", [])
		if not arr.has(suit_id):
			arr.append(suit_id)
		eq["suits"] = arr
		c["equipment"] = eq
		a.equips[idx] = c


func _inject_2d_suits(a: XActor, mode: String, slot_idx: int) -> String:
	var by_et := {}
	for i in a.equips.size():
		var e = a.equips[i]
		if not (e is Dictionary) or e.is_empty():
			continue
		var c: Dictionary = e.duplicate(true)
		var eq: Dictionary = c.get("equipment", {}).duplicate(true) if c.get("equipment") is Dictionary else {}
		eq["suits"] = []
		c["equipment"] = eq
		if c.get("qiyin") is Dictionary and str(c.qiyin.get("kind", "")) == "set":
			var qa: Array = c.qiyin.get("affixes", []) if c.qiyin.get("affixes") is Array else []
			var ta: Array = c.get("tianqi_affixes", []) if c.get("tianqi_affixes") is Array else []
			for x in qa:
				if x is Dictionary:
					var xd: Dictionary = x.duplicate(true)
					if not xd.has("tier"):
						xd["tier"] = 4
					ta.append(xd)
			c["tianqi_affixes"] = ta
			c.erase("qiyin")
		a.equips[i] = c
		var et := int(c.get("etypeId", 0))
		if et > 0 and not by_et.has(et):
			by_et[et] = i
	var role := TB.role_of(int(a.actor_id))
	var pack := "none"
	if mode == "sig_pack_a":
		if role in ["坦克", "辅助"]:
			_tag_slots(a, by_et, [3, 4, 5, 6, 7, 8], 187)
			_tag_slots(a, by_et, [9, 10], 217)
			pack = "187(6)+217(2)"
		elif slot_idx % 2 == 0:
			_tag_slots(a, by_et, [3, 4, 7], 201)
			_tag_slots(a, by_et, [9, 10], 210)
			pack = "201(3)+210(2)"
		else:
			_tag_slots(a, by_et, [3, 4, 5], 220)
			_tag_slots(a, by_et, [6, 7], 182)
			pack = "220(3)+182(2)"
	elif mode == "sig_pack_b":
		if role == "坦克":
			_tag_slots(a, by_et, [3, 4, 7], 200)
			_tag_slots(a, by_et, [6, 8], 182)
			pack = "200(3)+182(2)"
		elif role == "辅助":
			_tag_slots(a, by_et, [3, 4, 5, 6, 7], 181)
			_tag_slots(a, by_et, [9, 10], 12)
			pack = "181(5)+12(2)"
		elif slot_idx % 2 == 0:
			_tag_slots(a, by_et, [3, 4, 5, 6, 7, 8], 164)
			_tag_slots(a, by_et, [9, 10], 12)
			pack = "164(6)+12(2)"
		else:
			_tag_slots(a, by_et, [3, 4, 7], 196)
			_tag_slots(a, by_et, [1, 2], 160)
			pack = "196(3)+160(2)"
	elif mode == "sig_mishu":
		if role in ["坦克", "辅助"]:
			_tag_slots(a, by_et, [3, 4, 7], 200)
			_tag_slots(a, by_et, [9, 10], 217)
			pack = "200(3)+217(2)"
		else:
			_tag_slots(a, by_et, [3, 5, 6, 7], 6)
			_tag_slots(a, by_et, [9, 10], 210)
			pack = "6(4)+210(2)"
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()
	a.recover_all()
	return pack


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	var snap := []
	var idx := 0
	for a in s.battle_members():
		var pack := _inject_2d_suits(a, _cur_mode, idx)
		idx += 1
		snap.append({"actor": int(a.actor_id), "role": TB.role_of(int(a.actor_id)), "pack": pack})
	XTianqiSuits.last_sig_stats = {}
	var rec := super._fight_floor(s, f, ln, sd)
	rec["ablation_mode"] = _cur_mode
	rec["sig_snapshot"] = snap
	rec["sig_stats"] = XTianqiSuits.last_sig_stats.duplicate(true)
	return rec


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
	var tmp_crown := OS.get_cache_dir().path_join("t778_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	clear_pick_cache()

	var teams_by_tpl := {}
	for tpl_raw in template_keys:
		var tpl := str(tpl_raw)
		var team_list := _pick_ablation_teams(tpl)
		if team_list.is_empty():
			push_error("T778_ABLATION: 模板 %s 抽不出合法阵容" % tpl)
			_cleanup_crown(tmp_crown, prev_crown_path)
			get_tree().quit(2)
			return
		teams_by_tpl[tpl] = team_list

	for mode_raw in _modes:
		var mode := str(mode_raw)
		_cur_mode = mode
		_apply_mode_switches(mode)
		var t0 := Time.get_ticks_msec()
		var results := {}
		var mode_lines := ["T778_ABLATION|mode=%s|cap_nine=false|split_caps=true|signatures=%s" % [mode, str(XTianqiSuits.SIGNATURES)]]
		for tpl_raw in template_keys:
			var tpl := str(tpl_raw)
			_cur_tpl = tpl
			var diff := force_diff if force_diff != "" else _ab_diff(tpl)
			var build_tpl := _ab_build_tpl(tpl)
			var team_list: Array = teams_by_tpl[tpl]
			var tpl_out := {
				"template": tpl, "build_template": build_tpl, "label": _ab_label(tpl),
				"difficulty": diff, "artifact_mode": artifact_mode, "teams": team_list, "floors": {},
			}
			for f in floors:
				var fi := int(f)
				var lv := floor_level_cap(fi)
				var cases := []
				for ti in team_list.size():
					var tinfo: Dictionary = team_list[ti]
					for si in seeds.size():
						var sd := int(seeds[si])
						if _seed_only > 0 and sd != _seed_only:
							continue
						var ln := str(lines[(ti * seeds.size() + si) % lines.size()])
						var build_seed := base_seed + _ab_offset(tpl) + fi * 1000 + ti * 100 + sd
						_reset_crown_file(tmp_crown)
						var built := _build_state(build_tpl, diff, tinfo, fi, lv, ln, build_seed)
						var rec := _fight_floor(built.state, fi, ln, build_seed)
						rec["team_idx"] = ti
						rec["team"] = tinfo.field
						rec["helper"] = int(tinfo.helper)
						rec["seed"] = sd
						rec["line"] = ln
						cases.append(rec)
						print("T778_SEED mode=%s tpl=%s seed=%d line=%s state=%s turns=%d stats=%s" % [
							mode, tpl, sd, ln, _case_state(rec, max_turns), int(rec.get("turns", 0)), JSON.stringify(rec.get("sig_stats", {}))])
				var kept := []
				for c in cases:
					c["state"] = _case_state(c, max_turns)
					if str(c.state) != "aborted":
						kept.append(c)
				var agg := _aggregate(kept)
				agg.merge(_kept_medians(cases, kept), true)
				tpl_out.floors[str(fi)] = {"level": lv, "summary": agg, "cases": cases}
				var row_line := "T778_ROW mode=%s tpl=%s diff=%s floor=%d win=%d/%d(%.1f%%) aborted=%d timeouts=%d turns_med=%s won_turns_med=%s" % [
					mode, tpl, diff, fi, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0,
					int(agg.aborted), int(agg.timeouts), _fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median)]
				print(row_line)
				mode_lines.append(row_line)
			results[tpl] = tpl_out
		var elapsed := (Time.get_ticks_msec() - t0) / 1000.0
		var done_line := "T778_DONE mode=%s seconds=%.2f" % [mode, elapsed]
		print(done_line)
		mode_lines.append(done_line)
		var out := {
			"version": 1, "task": "T778", "basis": "D271", "ablation_mode": mode,
			"switches": {
				"CAP_NINE": XTianqiLedger.CAP_NINE, "SPLIT_CAPS": XTianqiLedger.SPLIT_CAPS,
				"POOL_SUIT": XTianqiLedger.POOL_SUIT, "TEMPLATE": XTianqiSuits.TEMPLATE,
				"SIGNATURES": XTianqiSuits.SIGNATURES, "LINKS_ENABLED": XTianqiBrandRealm.LINKS_ENABLED,
			},
			"floors": floors, "lines": lines, "teams_per_template": teams_n, "seeds": seeds,
			"seed_only": _seed_only, "max_turns": max_turns, "base_seed": base_seed,
			"artifact_mode": artifact_mode, "seconds": elapsed, "templates": results,
		}
		if _out_dir != "":
			DirAccess.make_dir_recursive_absolute(_out_dir)
			var suffix := "" if _seed_only <= 0 else ("_s%d" % _seed_only)
			var fh := FileAccess.open(_out_dir.path_join("ablation_%s%s.json" % [mode, suffix]), FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify(out, "  "))
				fh.close()
			var lfh := FileAccess.open(_out_dir.path_join("ablation_%s%s.log" % [mode, suffix]), FileAccess.WRITE)
			if lfh != null:
				lfh.store_string("\n".join(mode_lines) + "\n")
				lfh.close()

	XEnemy.force_roll = -1.0
	_cleanup_crown(tmp_crown, prev_crown_path)
	get_tree().quit.call_deferred(0)
