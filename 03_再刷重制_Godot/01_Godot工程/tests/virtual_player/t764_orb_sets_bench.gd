extends "res://tests/virtual_player/t674_orb_sets_ablation.gd"
## 【小A·T764】宝珠十套共鸣（D336 v0.3）D271 五档基准队×3 种子实测对照脚本：
## - 口径对齐 D271 / D334 / D336：五档（X 寻常／A 艰险／B 九死／C 炼狱／D 证道）× 33 层 × 1 队 × 3 种子（1, 2, 3，base_seed=20261123，max_turns=25）。
## - 严格同队同装同珠同种子 A/B 对照：每组配置（fenlei／mifeng／jianpo／yinglie／mixed）各跑 _off（XTianqiOrbSets.ENABLED=false，仅吃单颗 2G 宝珠）
##   与 _on（XTianqiOrbSets.ENABLED=true，开启对应 3 件五阶共鸣），剥离纯粹共鸣增量：
##   - fenlei  ：全队 3 件五阶焚雷（烈焰 2956、雷霆 2971、灵慧 3026）
##   - mifeng  ：全队 3 件五阶秘锋（秘法 2981、锋刃 2951、灵慧 3026）
##   - jianpo  ：全队 3 件五阶剑魄（锋刃 2951、鹰眼 3021、玄甲 3001）
##   - yinglie ：全队 3 件五阶影猎（鹰眼 3021、流风 3016、幽影 2991）
##   - mixed   ：按职责混配（坦克坤岳、治疗辅助春生、物攻剑魄、法攻焚雷）
## - 统计量：逐种子记录胜负、回合数、我方主段总伤、附伤总伤、每回合总伤（DPT）、XTianqiOrbSets 触发统计（含秘锋原始/有效无视防占额与触顶次数）。
## - 示例命令（临时 HOME、Dummy 音频）：
##   HOME=/tmp/t764_bench <godot> --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 res://tests/virtual_player/t764_orb_sets_bench.tscn -- --templates=X,A,B,C,D --floors=33 --teams=1 --seeds=1,2,3 --max-turns=25 --modes=fenlei_off,fenlei_on --out-dir=/tmp/t764_bench_out
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑必带 --audio-driver Dummy。

const T764_LOADOUT := {
	"fenlei": {"index": 0, "wpn": [2956, 2971, 3026], "arm": []},
	"mifeng": {"index": 1, "wpn": [2981, 2951, 3026], "arm": []},
	"jianpo": {"index": 5, "wpn": [2951, 3021], "arm": [3001]},
	"yinglie": {"index": 6, "wpn": [3021, 2991], "arm": [3016]},
	"kunyue": {"index": 3, "wpn": [2966], "arm": [3001, 3006]},
	"chunsheng": {"index": 4, "wpn": [2976, 2996], "arm": [3006]},
}

var _cur_loadout := "mixed"


class T764BenchLogic extends VPLogic:
	var actor_main_dmg := 0.0
	var actor_extra_dmg := 0.0
	var actor_hits := 0
	var captured_orb_stats: Dictionary = {}

	func apply(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
		var r := super.apply(u, skill, t)
		if u is XActor and t is XEnemy and not bool(r.get("missed", false)) and not bool(r.get("evaded", false)):
			var hp := float(r.get("hp", 0.0))
			if hp > 0.0:
				actor_main_dmg += hp
				actor_hits += 1
			var ex := float(r.get("orb_extra_dmg", 0.0))
			if ex > 0.0:
				actor_extra_dmg += ex
		return r

	func end_battle(outcome := 0) -> void:
		if XTianqiOrbSets.on(state) and has_meta(XTianqiOrbSets.META_KEY):
			captured_orb_stats = XTianqiOrbSets.stats(self)
		super.end_battle(outcome)


func _pick_t764_key(a: XActor) -> String:
	if _cur_loadout != "mixed" and T764_LOADOUT.has(_cur_loadout):
		return _cur_loadout
	return _pick_orb_set_key(a)


static func _apply_t764_mode(mode: String) -> String:
	var parts := mode.split("_")
	var loadout := str(parts[0]) if parts.size() >= 1 else "mixed"
	var enabled := mode.ends_with("_on")
	XOrbs.TIANQI_NO_SET_DMG = true
	XTianqiOrbSets.ENABLED = enabled
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.SMALL_ON = true
	XTianqiOrbs.ATTR_CAP = true
	XTianqiOrbs.clear_cache()
	XTianqiLedger.POOL_ORB = true
	XTianqiLedger.SPLIT_CAPS = true
	print("T764_BENCH|mode=%s|loadout=%s|orb_sets=%s|cap_nine=%s|split_caps=%s" % [
		mode, loadout, str(XTianqiOrbSets.ENABLED), str(XTianqiLedger.CAP_NINE), str(XTianqiLedger.SPLIT_CAPS)])
	return loadout


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	var members := s.battle_members()
	var orb_evidence := []
	var active_cnt := 0
	for a in members:
		var key := _pick_t764_key(a)
		var spec: Dictionary = T764_LOADOUT[key]
		var w_placed := _inlay_batch(s, a.equips, spec.wpn, XOrbs.WEAPON_TYPE)
		var a_placed := _inlay_batch(s, a.equips, spec.arm, XOrbs.ARMOR_TYPE)
		a.refresh_passive()
		a.param_mark_dirty()
		a.param_refresh()
		a.hp = a.mhp
		a.mp = a.mmp
		var chosen := XTianqiOrbSets.active_of(a, s)
		if not chosen.is_empty():
			active_cnt += 1
		orb_evidence.append({
			"actor_id": int(a.actor_id),
			"name": a.display_name(),
			"target_set": XTianqiOrbSets.orb_set_name(int(spec.index)),
			"placed_wpn": w_placed,
			"placed_arm": a_placed,
			"active_set": str(chosen.get("name", "")),
			"pieces": int(chosen.get("pieces", 0)),
			"rank": int(chosen.get("rank", 0)),
			"pct": int(chosen.get("pct", 0)),
		})
	var lg := T764BenchLogic.new()
	var res := _fight_d271_floor(s, f, ln, sd, lg)
	var turns_i := maxi(1, int(res.get("turns", 1)))
	var total_dmg := lg.actor_main_dmg + lg.actor_extra_dmg
	res["orb_evidence"] = orb_evidence
	res["orb_active_members"] = active_cnt
	res["orb_members"] = members.size()
	res["main_dmg"] = lg.actor_main_dmg
	res["extra_dmg"] = lg.actor_extra_dmg
	res["total_dmg"] = total_dmg
	res["dpt"] = total_dmg / float(turns_i)
	res["actor_hits"] = lg.actor_hits
	res["orb_stats"] = lg.captured_orb_stats
	return res


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t764_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	var run_modes: Array = _modes if not _modes.is_empty() else [
		"fenlei_off", "fenlei_on",
		"mifeng_off", "mifeng_on",
		"jianpo_off", "jianpo_on",
		"yinglie_off", "yinglie_on",
		"mixed_off", "mixed_on",
	]
	clear_pick_cache()

	var teams_by_tpl := {}
	for tpl_raw in template_keys:
		var tpl := str(tpl_raw)
		var team_list := _pick_ablation_teams(tpl)
		if team_list.is_empty():
			push_error("T764_BENCH: 模板 %s 抽不出合法阵容" % tpl)
			_cleanup_crown(tmp_crown, prev_crown_path)
			get_tree().quit(2)
			return
		teams_by_tpl[tpl] = team_list

	for mode_raw in run_modes:
		var mode := str(mode_raw)
		_cur_loadout = _apply_t764_mode(mode)
		var t0 := Time.get_ticks_msec()
		var results := {}
		var mode_lines := ["T764_BENCH|mode=%s|loadout=%s|orb_sets=%s" % [mode, _cur_loadout, str(XTianqiOrbSets.ENABLED)]]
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
			for f in floors:
				var fi := int(f)
				var lv := floor_level_cap(fi)
				var cases := []
				for ti in team_list.size():
					var tinfo: Dictionary = team_list[ti]
					for si in seeds.size():
						var sd := int(seeds[si])
						if _seed_only >= 0 and sd != _seed_only:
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
						rec["state"] = _case_state(rec, max_turns)
						cases.append(rec)
				var kept := cases.filter(func(c): return str(c.state) != "aborted")
				var agg := _aggregate(kept)
				agg.merge(_kept_medians(cases, kept), true)
				var dmg_sum := 0.0
				var ex_sum := 0.0
				var dpt_sum := 0.0
				var mf_hits := 0
				var mf_raw := 0.0
				var mf_eff := 0.0
				var mf_cap := 0
				for c in kept:
					dmg_sum += float(c.get("total_dmg", 0.0))
					ex_sum += float(c.get("extra_dmg", 0.0))
					dpt_sum += float(c.get("dpt", 0.0))
					var os: Dictionary = c.get("orb_stats", {})
					mf_hits += int(os.get("mifeng_hits", 0))
					mf_raw += float(os.get("mifeng_raw_sum", 0.0))
					mf_eff += float(os.get("mifeng_eff_sum", 0.0))
					mf_cap += int(os.get("mifeng_capped", 0))
				agg["total_dmg_mean"] = dmg_sum / float(maxi(1, kept.size()))
				agg["extra_dmg_mean"] = ex_sum / float(maxi(1, kept.size()))
				agg["dpt_mean"] = dpt_sum / float(maxi(1, kept.size()))
				agg["mifeng_hits"] = mf_hits
				agg["mifeng_raw_mean"] = mf_raw / float(maxi(1, mf_hits)) if mf_hits > 0 else 0.0
				agg["mifeng_eff_mean"] = mf_eff / float(maxi(1, mf_hits)) if mf_hits > 0 else 0.0
				agg["mifeng_capped"] = mf_cap
				tpl_out.floors[str(fi)] = {"level": lv, "summary": agg, "cases": cases}
				var row_line := "T764_ROW mode=%s tpl=%s f=%d win=%d/%d turns_med=%s dpt=%.1f total=%.1f extra=%.1f mf_hits=%d mf_eff=%.3f mf_cap=%d" % [
					mode, tpl, fi, int(agg.wins), int(agg.n), _fmt_med(agg.turns_median),
					float(agg.dpt_mean), float(agg.total_dmg_mean), float(agg.extra_dmg_mean),
					mf_hits, float(agg.mifeng_eff_mean), mf_cap]
				print(row_line)
				mode_lines.append(row_line)
			results[tpl] = tpl_out

		var elapsed := (Time.get_ticks_msec() - t0) / 1000.0
		var done_line := "T764_DONE mode=%s seconds=%.2f" % [mode, elapsed]
		print(done_line)
		mode_lines.append(done_line)
		var out := {
			"version": 1,
			"task": "T764",
			"basis": "D271/D334/D336",
			"mode": mode,
			"loadout": _cur_loadout,
			"switches": {
				"ORB_SETS": XTianqiOrbSets.ENABLED,
				"TIANQI_NO_SET_DMG": XOrbs.TIANQI_NO_SET_DMG,
				"CAP_NINE": XTianqiLedger.CAP_NINE,
				"SPLIT_CAPS": XTianqiLedger.SPLIT_CAPS,
				"POOL_ORB": XTianqiLedger.POOL_ORB,
				"ORB_TABLE": XTianqiOrbs.TABLE,
			},
			"floors": floors,
			"lines": lines,
			"teams_per_template": teams_n,
			"seeds": seeds,
			"max_turns": max_turns,
			"base_seed": base_seed,
			"seconds": elapsed,
			"templates": results,
		}
		var target_json := out_path
		if _out_dir != "":
			target_json = _out_dir.path_join("bench_%s.json" % mode)
		if target_json != "":
			var dir := target_json.get_base_dir()
			if dir != "":
				DirAccess.make_dir_recursive_absolute(dir)
			var fh := FileAccess.open(target_json, FileAccess.WRITE)
			if fh != null:
				fh.store_string(JSON.stringify(out, "  "))
				fh.close()
	XEnemy.force_roll = -1.0
	_cleanup_crown(tmp_crown, prev_crown_path)
	get_tree().quit.call_deferred(0)
