extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T681】T013 3C 天启篇道法本体＋剩余境支联动 D271 五档基准队同种子消融对照
## （寻常 X／艰险 A／九死 B／炼狱 C／证道 D 五档齐，3 种子，三态判显式剔除事件中止场，报回合中位数＋胜率＋逐种子记录）。
## 三种模式共用同队、同配装、同境支／道法配置、同种子，只切换开关：
##   - all_on    ：DAOFA_ENABLED=true,  LINKS_ENABLED=true （完整 3C：9 种道法＋18 条境支全开）
##   - daofa_off ：DAOFA_ENABLED=false, LINKS_ENABLED=true （关 3C 道法本体，保留境支联动，隔离道法贡献）
##   - all_off   ：DAOFA_ENABLED=false, LINKS_ENABLED=false（退回 3A 境底＋换伤支基线）
## 参数：
##   --modes=all_on,daofa_off,all_off --out-dir=<dir> --templates=X,A,B,C,D --floors=33 --teams=1 --seeds=1,2,3 --max-turns=30
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑必带 --audio-driver Dummy 与临时 HOME。

var _modes: Array = ["all_on", "daofa_off", "all_off"]
var _out_dir := ""
var _tag := ""
var _seed_only := -1
var _role_map := {}
var _floor_map := {}
var _all_lines_per_seed := false
var _trace_turns := false


func _ready() -> void:
	var has_tpl := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modes="):
			_modes = Array(a.substr(8).split(",")).filter(func(x): return str(x).strip_edges() != "")
		elif a.begins_with("--out-dir="):
			_out_dir = a.substr(10)
		elif a.begins_with("--tag="):
			_tag = a.substr(6)
		elif a.begins_with("--seed-only="):
			_seed_only = int(a.substr(12))
		elif a.begins_with("--templates="):
			has_tpl = true
		elif a.begins_with("--floor-map="):
			for pair in a.substr(12).split(","):
				var kv := pair.split(":")
				if kv.size() == 2:
					_floor_map[str(kv[0]).strip_edges()] = Array(kv[1].split("+")).map(func(x): return int(x))
		elif a == "--all-lines":
			_all_lines_per_seed = true
		elif a == "--trace-turns":
			_trace_turns = true
	if not has_tpl:
		template_keys = ["X", "A", "B", "C", "D"]
	var bl_path := "res://modes/xiyou/tianqi_data/base_line.json"
	if FileAccess.file_exists(bl_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(bl_path))
		if parsed is Dictionary:
			for k in parsed.get("actors", {}):
				_role_map[int(k)] = str((parsed.actors[k] as Dictionary).get("role", "输出"))
	super._ready()


static func _apply_mode(mode: String) -> void:
	XTianqiBrandRealm.ENABLED = true
	if mode == "all_on" or mode.begins_with("only_daofa:") or mode.begins_with("skip_daofa:") or mode.begins_with("skip_branch:"):
		XTianqiBrandRealm.DAOFA_ENABLED = true
		XTianqiBrandRealm.LINKS_ENABLED = true
	elif mode == "daofa_only" or mode.begins_with("only_daofa_nolinks:"):
		XTianqiBrandRealm.DAOFA_ENABLED = true
		XTianqiBrandRealm.LINKS_ENABLED = false
	elif mode == "daofa_off" or mode.begins_with("only_branch:"):
		XTianqiBrandRealm.DAOFA_ENABLED = false
		XTianqiBrandRealm.LINKS_ENABLED = true
	elif mode == "all_off":
		XTianqiBrandRealm.DAOFA_ENABLED = false
		XTianqiBrandRealm.LINKS_ENABLED = false
	else:
		XTianqiBrandRealm.DAOFA_ENABLED = true
		XTianqiBrandRealm.LINKS_ENABLED = true
	XActor.skills_touch()
	print("T681_ABLATION|mode=%s|daofa=%s|links=%s" % [mode, str(XTianqiBrandRealm.DAOFA_ENABLED), str(XTianqiBrandRealm.LINKS_ENABLED)])


static func _ab_diff(tpl: String) -> String:
	return "xunchang" if tpl == "X" else template_diff(tpl)


static func _ab_build_tpl(tpl: String) -> String:
	return "A" if tpl == "X" else tpl


static func _ab_label(tpl: String) -> String:
	return "X_寻常顺推混搭对照(均req≈58)" if tpl == "X" else template_label(tpl)


static func _ab_offset(tpl: String) -> int:
	return 50000 if tpl == "X" else _tpl_offset(tpl)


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


static func _weapon_type_of(a: XActor) -> int:
	for eq in a.equip_list():
		if eq is Dictionary and str(eq.get("kind", "")) == "weapon" and int(eq.get("wtypeId", 0)) > 0:
			return int(eq.wtypeId)
	return 1


static func _grant_daofa_safe(a: XActor, key: String, slot_r: int, spec_val: int = 0) -> void:
	var d := XZhenqi.data(a)
	d.daofa[key] = 1
	if not d.get("daofaStages") is Dictionary:
		d.daofaStages = {}
	d.daofaStages[key] = slot_r
	if not d.get("spec") is Dictionary:
		d.spec = {}
	var special := key == "benming" or key == "linggen"
	if special:
		d.spec[key] = spec_val
	var sk_key := "daofa:" + key + (":%d" % spec_val if special else "")
	if XZhenqi.skill_key(sk_key) > 0:
		XZhenqi.learn_key(a, sk_key)


## 按每位成员已立到的 brand_realm 合法配置 3C 境支与槽位 [1, 3, 5] 道法（支持单道法／单境支过滤，不改基础队列与配装）
func _equip_3c_build(s: XState, mode: String = "all_on") -> Array:
	var only_df := ""
	var skip_df := ""
	var skip_br := ""
	if mode.begins_with("only_daofa:"):
		only_df = mode.substr(11)
	elif mode.begins_with("only_daofa_nolinks:"):
		only_df = mode.substr(19)
	elif mode.begins_with("skip_daofa:"):
		skip_df = mode.substr(11)
	elif mode.begins_with("skip_branch:"):
		skip_br = mode.substr(12)
	var snap := []
	var members := s.battle_members()
	for idx in members.size():
		var a: XActor = members[idx]
		var r := XTianqiBrand.realm(a)
		var role := str(_role_map.get(int(a.actor_id), "输出"))
		var is_dps := role == "输出"
		var d := XZhenqi.data(a)
		var bb := {}
		if r >= 1:
			bb["1"] = "yingyuan" if is_dps else "dichen"
		if r >= 2:
			bb["2"] = "fenggu" if is_dps else "jingu"
		if r >= 3:
			bb["3"] = "jisha" if is_dps else "huilan"
		if r >= 4:
			bb["4"] = "huaren" if is_dps else "dingxing"
		if r >= 5:
			bb["5"] = "jieyin" if is_dps else "yingfeng"
		if r >= 6:
			bb["6"] = "wentian"
		if skip_br != "":
			for rk in bb.keys():
				if str(bb[rk]) == skip_br:
					# 换成同境不影响道法/输出的对照组
					var alt := {"fenggu": "jingu", "wentian": "nilin", "yingyuan": "qingxin", "jisha": "buyi", "huaren": "dingxing", "jieyin": "yingfeng", "dichen": "qingxin", "huilan": "buyi"}
					if alt.has(skip_br):
						bb[rk] = alt[skip_br]
		d[XTianqiBrandRealm.KEY] = bb
		# 槽位 1(不染) / 3(砥柱) / 5(迎劫) 合法悟道法
		d.daofa = {}
		d.daofaStages = {}
		var planned := []
		if r >= 1:
			if is_dps:
				planned.append({"k": "benming", "slot": 1, "spec": _weapon_type_of(a)})
			else:
				planned.append({"k": "hufa" if role == "坦克" else "huichun", "slot": 1, "spec": 0})
		if r >= 3:
			planned.append({"k": ("pojia" if idx % 2 == 0 else "lianji") if is_dps else "jinshen", "slot": 3, "spec": 0})
		if r >= 5:
			var k5 := "fenshen" if is_dps else "hufa"
			if planned.any(func(x): return str(x.k) == k5):
				k5 = "fenshen"
			planned.append({"k": k5, "slot": 5, "spec": 0})
		var daofas := []
		for item in planned:
			var k := str(item.k)
			if only_df != "" and k != only_df:
				continue
			if skip_df != "" and k == skip_df:
				continue
			_grant_daofa_safe(a, k, int(item.slot), int(item.spec))
			daofas.append("%s:%d" % [k, int(item.spec)] if int(item.spec) > 0 else k)
		a.param_mark_dirty()
		a.refresh_passive()
		snap.append({"actor_id": int(a.actor_id), "name": a.display_name(), "role": role, "realm": r, "branches": bb, "daofas": daofas})
	return snap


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


static func _fmt_med(v) -> String:
	var f := float(v)
	if f < 0.0:
		return "—"
	return str(int(f)) if is_equal_approx(f, floorf(f)) else "%.1f" % f


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t681_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	clear_pick_cache()

	var teams_by_tpl := {}
	for tpl_raw in template_keys:
		var tpl := str(tpl_raw)
		var team_list := _pick_ablation_teams(tpl)
		if team_list.is_empty():
			push_error("T681_ABLATION: 模板 %s 抽不出合法阵容" % tpl)
			_cleanup_crown(tmp_crown, prev_crown_path)
			get_tree().quit(2)
			return
		teams_by_tpl[tpl] = team_list

	var summary_all := {}
	for mode_raw in _modes:
		var mode := str(mode_raw)
		_apply_mode(mode)
		var t0 := Time.get_ticks_msec()
		var results := {}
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
				"teams": team_list,
				"floors": {},
			}
			var tpl_floors: Array = _floor_map.get(tpl, floors)
			for f in tpl_floors:
				var fi := int(f)
				var lv := floor_level_cap(fi)
				var cases := []
				for ti in team_list.size():
					var tinfo: Dictionary = team_list[ti]
					for si in seeds.size():
						var sd := int(seeds[si])
						if _seed_only > 0 and sd != _seed_only:
							continue
						var run_lines: Array = lines if _all_lines_per_seed else [str(lines[(ti * seeds.size() + si) % lines.size()])]
						for li in run_lines.size():
							var ln := str(run_lines[li])
							var build_seed := base_seed + _ab_offset(tpl) + fi * 1000 + ti * 100 + sd
							_reset_crown_file(tmp_crown)
							var built := _build_state(build_tpl, diff, tinfo, fi, lv, ln, build_seed)
							XState._become_current(built.state)
							var cfg := _equip_3c_build(built.state, mode)
							var lg := VPLogic.new()
							var rec := _fight_d271_floor(built.state, fi, ln, build_seed, lg)
							rec["team_idx"] = ti
							rec["team"] = tinfo.field
							rec["helper"] = int(tinfo.helper)
							rec["seed"] = sd
							rec["line"] = ln
							rec["build_3c"] = cfg
							rec["state"] = _case_state(rec, max_turns)
							if _trace_turns:
								print("T681_CASE|mode=%s|tpl=%s|f=%d|s=%d|line=%s|state=%s|turns=%d|deaths=%d|hp0=%s|left=%.3f" % [
									mode, tpl, fi, sd, ln, str(rec.state), int(rec.turns), int(rec.deaths), str(rec.get("enemy_hp0", 0)), float(rec.get("enemy_hp_left_pct", 0.0))])
							cases.append(rec)
				var kept := []
				var turns := []
				var won_turns := []
				var timeouts := 0
				for c in cases:
					if str(c.state) != "aborted":
						kept.append(c)
						turns.append(int(c.turns))
						if str(c.state) == "won":
							won_turns.append(int(c.turns))
						elif str(c.state) == "timeout":
							timeouts += 1
				var agg := _aggregate(kept)
				agg["n_total"] = cases.size()
				agg["aborted"] = cases.size() - kept.size()
				agg["timeouts"] = timeouts
				agg["turns_median"] = _median(turns)
				agg["turns_won_median"] = _median(won_turns)
				tpl_out.floors[str(fi)] = {"level": lv, "summary": agg, "cases": cases}
				print("T681_ROW|mode=%s|tpl=%s|diff=%s|floor=%d|win=%d/%d(%.1f%%)|aborted=%d|to=%d|turns_med=%s|won_med=%s" % [
					mode, tpl, diff, fi, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0,
					int(agg.aborted), timeouts, _fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median)])
			results[tpl] = tpl_out
		var elapsed := (Time.get_ticks_msec() - t0) / 1000.0
		var payload := {
			"meta": {
				"script": "t681_3c_ablation.gd",
				"mode": mode,
				"daofa_enabled": XTianqiBrandRealm.DAOFA_ENABLED,
				"links_enabled": XTianqiBrandRealm.LINKS_ENABLED,
				"templates": template_keys,
				"floors": floors,
				"lines": lines,
				"teams_per_template": teams_n,
				"seeds": seeds,
				"max_turns": max_turns,
				"elapsed_sec": elapsed,
			},
			"results": results,
		}
		summary_all[mode] = payload
		if _out_dir != "":
			DirAccess.make_dir_recursive_absolute(_out_dir)
			var safe_mode := mode.replace(":", "_")
			var fname := "ablation_%s_%s.json" % [safe_mode, _tag] if _tag != "" else "ablation_%s.json" % safe_mode
			var p := _out_dir.path_join(fname)
			var fh := FileAccess.open(p, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify(payload, "  "))
				fh.close()
				print("WROTE %s (%.1fs)" % [p, elapsed])

	XTianqiBrandRealm.DAOFA_ENABLED = true
	XTianqiBrandRealm.LINKS_ENABLED = true
	_cleanup_crown(tmp_crown, prev_crown_path)
	get_tree().quit(0)
