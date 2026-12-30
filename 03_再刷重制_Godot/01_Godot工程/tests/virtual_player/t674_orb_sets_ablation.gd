extends "res://tests/virtual_player/t680_runeword_ablation.gd"
## 【小A·T674】2H 宝珠共鸣停用旧终伤加成（XOrbs.TIANQI_NO_SET_DMG）T438 D271 五档基准队同种子消融对照。
## 口径对齐 D271 / D290 / T680 / T720：五档（X 寻常／A 艰险／B 九死／C 炼狱／D 证道）× 32～33 层 × 3 种子，
## 三态判显式剔除事件中止场，按回合中位数＋胜率出表，并记录每名队员真实镶嵌的共鸣套装与 orb_set_multiplier 证据。
## 合法镶嵌（不改任何 D271 合法队伍成员，全部经真实 XOrbs.apply 镶入武器/防具孔，每件同类≤1）：
##   - 坦克 → 坤岳 3 件五阶（厚土 2966 武器孔 ＋ 玄甲 3001、长生 3006 防具孔）
##   - 含治疗招辅助 → 春生 3 件五阶（青木 2976、春泽 2996 武器孔 ＋ 长生 3006 防具孔）
##   - 主物理输出（atk>=mat）→ 剑魄 3 件五阶（锋刃 2951、鹰眼 3021 武器孔 ＋ 玄甲 3001 防具孔）
##   - 主魔法输出（mat>atk）→ 焚雷 3 件五阶（烈焰 2956、雷霆 2971、灵慧 3026 武器孔）
## 四组同队同装同珠同种子对照模式（同时固定 XTianqiOrbs.TABLE=true, SMALL_ON=true, ATTR_CAP=true, XTianqiLedger.POOL_ORB=true）：
##   - legacy_uncap：CAP_NINE=false, SPLIT_CAPS=true, TIANQI_NO_SET_DMG=false（拆旧顶且保留旧共鸣 +50% 终伤）
##   - no_set_uncap：CAP_NINE=false, SPLIT_CAPS=true, TIANQI_NO_SET_DMG=true （拆旧顶＋本卡停用旧共鸣终伤）
##   - legacy_cap  ：CAP_NINE=true,  SPLIT_CAPS=true, TIANQI_NO_SET_DMG=false（现网保留旧共鸣）
##   - no_set_cap  ：CAP_NINE=true,  SPLIT_CAPS=true, TIANQI_NO_SET_DMG=true （现网＋本卡停用旧共鸣终伤）
## 归档数据复现参数（00_项目管理/归档/交付截图/luiluu_t674/ablation_*.json）：
##   - 档位：--templates=X,A,B,C,D（默认五档齐：X=寻常、A=艰险、B=九死、C=炼狱、D=证道）
##   - 层数／队数／种子／回合上限：--floors=33 --teams=1 --seeds=1,2,3 --max-turns=25（基础种子 base_seed=20261123；不传 --floors/--teams 时默认 31~36 层×4 队，单次易超 300s）
##   - 开关模式：--modes=legacy_uncap,no_set_uncap --out-dir=<dir>（或单模式 --ablation=legacy_uncap|no_set_uncap --out=<json>）
##   - 慢档分片：可加 --seed-only=1|2|3（须保留 --seeds=1,2,3 以维持 war/famine/death 路线循环与 build_seed 一致）
##   - 示例命令（临时 HOME、Dummy 音频）：
##     HOME=/tmp/t674_ablation <godot> --headless --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 res://tests/virtual_player/t674_orb_sets_ablation.tscn -- --templates=X,A,B,C,D --floors=33 --teams=1 --seeds=1,2,3 --max-turns=25 --modes=legacy_uncap,no_set_uncap --out-dir=/tmp/t674_ablation_out
## 不是专项（不在 tests/ 顶层，检查.sh 不跑）；单独跑必带 --audio-driver Dummy。

const ORB_SETS_LOADOUT := {
	"kunyue": {"index": 3, "wpn": [2966], "arm": [3001, 3006]},          # 黑岩 + 重铠 + 心脉
	"chunsheng": {"index": 4, "wpn": [2976, 2996], "arm": [3006]},       # 古藤 + 慈悲露 + 心脉
	"jianpo": {"index": 5, "wpn": [2951, 3021], "arm": [3001]},          # 斩铁 + 猎瞳 + 重铠
	"fenlei": {"index": 0, "wpn": [2956, 2971, 3026], "arm": []},        # 炼狱火 + 疾雷 + 棱镜
}

var _seed_only := -1


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed-only="):
			_seed_only = int(a.substr(12))
	super._ready()


func _pick_orb_set_key(a: XActor) -> String:
	var role := str(_role_map.get(int(a.actor_id), "输出"))
	if role == "坦克":
		return "kunyue"
	if role == "辅助" and _has_heal_skill(a):
		return "chunsheng"
	return "jianpo" if float(a.atk) >= float(a.mat) else "fenlei"


func _ensure_sockets(eq: Dictionary, need: int, sock_type: String) -> void:
	XOrbs.ensure(eq)
	var slots: Array = eq.get("augmentSlots", [])
	var max_n := 3 if sock_type == XOrbs.WEAPON_TYPE else 2
	var target := mini(need, max_n)
	while slots.size() < target:
		slots.append(sock_type)
		(eq.augmentSlotEnable as Array).append(true)
		(eq.augmentSlotItems as Array).append(XOrbs.NONE)
	eq["augmentSlots"] = slots


func _inlay_batch(s: XState, equips: Array, gem_ids: Array, sock_type: String) -> int:
	if gem_ids.is_empty():
		return 0
	var cands := []
	for eq in equips:
		if not (eq is Dictionary) or (eq as Dictionary).is_empty():
			continue
		if XOrbs.socket_type(eq) == sock_type:
			cands.append(eq)
	if cands.is_empty():
		return 0
	var placed := 0
	for gid_raw in gem_ids:
		var gid := int(gid_raw)
		var gem := XDB.rec("Items", gid)
		if gem.is_empty():
			continue
		var done := false
		for eq in cands:
			_ensure_sockets(eq, 3 if sock_type == XOrbs.WEAPON_TYPE else 2, sock_type)
			var held: Array = eq.get("augmentSlotItems", [])
			for si in held.size():
				if str(held[si]) == XOrbs.NONE and XOrbs.can_attach(eq, gem, si):
					s.gain_item(gid, 1)
					var err := XOrbs.apply(eq, gem, si, s)
					if err == "":
						placed += 1
						done = true
						break
			if done:
				break
	return placed


static func _apply_t674_switches(mode: String) -> void:
	var no_set := mode.begins_with("no_set_")
	var cap_nine := mode.ends_with("_cap")
	XOrbs.TIANQI_NO_SET_DMG = no_set
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.SMALL_ON = true
	XTianqiOrbs.ATTR_CAP = true
	XTianqiOrbs.clear_cache()
	XTianqiLedger.POOL_ORB = true
	XTianqiLedger.CAP_NINE = cap_nine
	XTianqiLedger.SPLIT_CAPS = true
	print("T674_ABLATION|mode=%s|no_set=%s|cap_nine=%s|split_caps=%s|pool_orb=%s" % [
		mode, str(XOrbs.TIANQI_NO_SET_DMG), str(XTianqiLedger.CAP_NINE),
		str(XTianqiLedger.SPLIT_CAPS), str(XTianqiLedger.POOL_ORB)])


func _fight_floor(s: XState, f: int, ln: String, sd: int) -> Dictionary:
	XState._become_current(s)
	var members := s.battle_members()
	var orb_evidence := []
	var sk1 := XDB.rec("Skills", 1)
	var mult_sum := 0.0
	var set_3pc_count := 0
	for a in members:
		var key := _pick_orb_set_key(a)
		var spec: Dictionary = ORB_SETS_LOADOUT[key]
		var w_placed := _inlay_batch(s, a.equips, spec.wpn, XOrbs.WEAPON_TYPE)
		var a_placed := _inlay_batch(s, a.equips, spec.arm, XOrbs.ARMOR_TYPE)
		a.refresh_passive()
		a.param_mark_dirty()
		a.param_refresh()
		a.hp = a.mhp
		a.mp = a.mmp
		var active := XOrbs.active_sets(a.equips)
		var gset := XOrbs.general_set(a.equips)
		var om := XDamage.orb_set_multiplier(sk1, a)
		mult_sum += om
		var matched := active.filter(func(x): return int(x.index) == int(spec.index))
		var pieces := int(matched[0].pieces) if not matched.is_empty() else 0
		var rank := int(matched[0].rank) if not matched.is_empty() else 0
		var gen := int(matched[0].general) if not matched.is_empty() else 0
		if pieces >= 3:
			set_3pc_count += 1
		orb_evidence.append({
			"actor_id": int(a.actor_id),
			"name": a.display_name(),
			"target_set": XTianqiOrbSets.orb_set_name(int(spec.index)),
			"placed_wpn": w_placed,
			"placed_arm": a_placed,
			"pieces": pieces,
			"rank": rank,
			"active_general": gen,
			"general_set_pct": int(gset.get("general", 0)),
			"orb_mult": om,
		})
	var lg := VPLogic.new()
	var res := _fight_d271_floor(s, f, ln, sd, lg)
	res["orb_evidence"] = orb_evidence
	res["orb_3pc_members"] = set_3pc_count
	res["orb_members"] = members.size()
	res["orb_mult_mean"] = mult_sum / float(maxi(1, members.size()))
	return res


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t674_crown_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_msec()])
	var prev_crown_path := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	var run_modes: Array = _modes if not _modes.is_empty() else ["legacy_uncap", "no_set_uncap", "legacy_cap", "no_set_cap"]
	clear_pick_cache()

	var teams_by_tpl := {}
	for tpl_raw in template_keys:
		var tpl := str(tpl_raw)
		var team_list := _pick_ablation_teams(tpl)
		if team_list.is_empty():
			push_error("T674_ABLATION: 模板 %s 抽不出合法阵容" % tpl)
			_cleanup_crown(tmp_crown, prev_crown_path)
			get_tree().quit(2)
			return
		teams_by_tpl[tpl] = team_list

	for mode_raw in run_modes:
		var mode := str(mode_raw)
		_apply_t674_switches(mode)
		var t0 := Time.get_ticks_msec()
		var results := {}
		var mode_lines := ["T674_ABLATION|mode=%s|no_set=%s|cap_nine=%s|split_caps=%s" % [
			mode, str(XOrbs.TIANQI_NO_SET_DMG), str(XTianqiLedger.CAP_NINE), str(XTianqiLedger.SPLIT_CAPS)]]
		var table_rows := ["| 档 | 层 | 胜/有效场 | 胜率 | 中止剔除 | 超时 | 回合中位数 | 胜场回合中位数 | 3件共鸣人次 | 均值orb_mult |", "|---|---|---|---|---|---|---|---|---|---|"]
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
			var hdr := "=== T674 TEMPLATE %s (%s) diff=%s artifact=%s teams=%d ===" % [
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
						if _seed_only >= 0 and sd != _seed_only:
							continue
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
				var set3_sum := 0
				var mem_sum := 0
				var om_sum := 0.0
				for c in cases:
					c["state"] = _case_state(c, max_turns)
					if str(c.state) != "aborted":
						kept.append(c)
						set3_sum += int(c.get("orb_3pc_members", 0))
						mem_sum += int(c.get("orb_members", 0))
						om_sum += float(c.get("orb_mult_mean", 1.0))
				var agg := _aggregate(kept)
				agg.merge(_kept_medians(cases, kept), true)
				agg["orb_3pc_sum"] = set3_sum
				agg["orb_members_sum"] = mem_sum
				agg["orb_mult_mean"] = om_sum / float(maxi(1, kept.size()))
				var gagg := _aggregate_gear(gear_samples)
				tpl_out.floors[str(fi)] = {"level": lv, "summary": agg, "gear": gagg, "cases": cases}
				tpl_out.gear_summary[str(fi)] = gagg
				var row_line := "T674_ROW tpl=%s diff=%s floor=%d lv=%d win=%d/%d(%.1f%%) aborted=%d timeouts=%d turns_med=%s won_turns_med=%s orb3pc=%d/%d orb_mult=%.3f" % [
					tpl, diff, fi, lv, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0,
					int(agg.aborted), int(agg.timeouts), _fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median),
					set3_sum, mem_sum, float(agg.orb_mult_mean)]
				print(row_line)
				mode_lines.append(row_line)
				table_rows.append("| %s | %d | %d/%d | %.1f%% | %d | %d | %s | %s | %d/%d | %.3f |" % [
					_ab_label(tpl), fi, int(agg.wins), int(agg.n), float(agg.win_rate) * 100.0,
					int(agg.aborted), int(agg.timeouts), _fmt_med(agg.turns_median), _fmt_med(agg.turns_won_median),
					set3_sum, mem_sum, float(agg.orb_mult_mean)])
			results[tpl] = tpl_out

		var table_md := "### T674 2H 宝珠共鸣去旧终伤消融汇总 mode=%s（三态判剔除事件中止场，回合中位数）\n\n%s\n" % [mode, "\n".join(table_rows)]
		print(table_md)
		var elapsed := (Time.get_ticks_msec() - t0) / 1000.0
		var done_line := "T674_DONE mode=%s seconds=%.2f" % [mode, elapsed]
		print(done_line)
		mode_lines.append(done_line)
		var out := {
			"version": 1,
			"task": "T674",
			"basis": "D271/D290",
			"ablation_mode": mode,
			"switches": {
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
			"force_diff": force_diff,
			"artifact_mode": artifact_mode,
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
				push_error("T674_ABLATION: 无法写入 " + target_json)
			if _out_dir != "":
				var lfh := FileAccess.open(_out_dir.path_join("ablation_%s.log" % mode), FileAccess.WRITE)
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
