extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【小A·T826 R1】重放修复后 10 种子首领复量与三项贡献拆账脚本（可重放、零剔除）。
## 运行方式（在仓库根目录执行，须经占槽.py）：
##   python3 03_再刷重制_Godot/07_开发环境/占槽.py --label "T826 R1 recheck" -- \
##     03_再刷重制_Godot/07_开发环境/godot --headless --audio-driver Dummy \
##     --path 03_再刷重制_Godot/01_Godot工程 -s res://tests/test_main_loop.gd \
##     res://tests/virtual_player/t826_r1_recheck.tscn -- \
##     --out=00_项目管理/归档/T826_R1_复量/recheck_results.json \
##     --log=00_项目管理/归档/T826_R1_复量/boss_logs.jsonl

var SEEDS := [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]  # --seeds=11-20 可换
var final_only := false  # --final：只跑现行规则那一组，不跑拆账
const MAX_TURNS := 8
const TROOP_28F := 464  # 【守层者】镇元子
const TROOP_31F := 467  # 【守层者】女娲
const SKILL_ORDER := {97: [7057, 7056], 150: [9973, 9972], 171: [10216], 174: [10273, 10272, 10270], 96: [8155, 8152], 127: [5726, 5725]}
const SUPPORT_TARGET := [8155, 5726, 10273]

var log_path := ""
var boss_log_lines: Array = []
var reference := ""
var fixtures := {}
var fixture_path := ""


func _ready() -> void:
	if not preload("res://tests/virtual_player/vp_test_mode_guard.gd").ensure_off(self, "t826_r1_recheck"):
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_path = a.substr(6)
		elif a.begins_with("--log="):
			log_path = a.substr(6)
		elif a.begins_with("--reference="):
			reference = a.substr(12)
		elif a.begins_with("--fixture="):
			fixture_path = a.substr(10)
		elif a.begins_with("--seeds="):
			var ab := a.substr(8).split("-")
			SEEDS = range(int(ab[0]), int(ab[1]) + 1)
		elif a == "--final":
			final_only = true
	_run.call_deferred()


func _seed_hex(tag: String, seed_id: int) -> String:
	return XRandomStream.derive("t826_r1_recheck_v1", "%s|%d" % [tag, seed_id])


func _setup_state(ids: Array, roles: Array, helper: int, floor_num: int, lv: int, case_name: String, action_affixes: bool) -> XState:
	var s: XState = _build_state("C", "jiusi", {"field": ids, "roles": roles, "helper": helper}, floor_num, lv, "war", 20261217).state
	for a in s.members():
		for e in a.raw_equip_list():
			var affixes: Array = e.get("tianqi_affixes", [])
			var kept := affixes.filter(func(f): return str(f.get("key", "")) not in ["reaction", "recast"])
			if action_affixes and a.actor_id == int(ids[0]):
				var slot := XTianqiAffixRoll.slot_key(e)
				if slot in ["weapon", "offhand"] and e.get("qiyin") is Dictionary:
					var lines: Array = e.qiyin.get("affixes", [])
					assert(not lines.is_empty())
					lines[0] = {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}
					XTianqiQiyinEquip.describe(e)
				elif slot in ["weapon", "offhand", "necklace", "ring"] and XTianqiAffixRoll.quality_key(e) == "shenhua":
					kept.append({"key": "recast" if slot in ["weapon", "offhand"] else "reaction", "tier": 4, "grade": "perfect", "extra": {}})
			if affixes != kept:
				XTianqiAffixRoll.set_affixes(e, kept)
		if case_name == "ex1" and a.actor_id in [150, 174]:
			var robe := XGear.template("armor", 7932 if a.actor_id == 150 else 7930).duplicate(true)
			robe["instanceId"] = "t826_robe_%d" % a.actor_id
			var slot: int = a.equip_slots().find(int(robe.get("etypeId", 4)))
			assert(slot >= 0)
			a.equips[slot] = robe
			a.keep_unequippable = true
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
	return s


## 在内存中临时切换某组拆账规则（跑完立即复原，不改磁盘文件）
func _apply_mode_patch(mode_cfg: Dictionary) -> Dictionary:
	var restore := {
		"uncap": XTianqiLedger.UNCAP_ACTIONS,
		"yishen": XYunshang.T826_YISHEN_ONCE,
		"human996": XRaceBattle.TIANQI_HUMAN_996,
		"reloaded": false,
	}
	XTianqiLedger.UNCAP_ACTIONS = bool(mode_cfg.get("uncap", true))
	XYunshang.T826_YISHEN_ONCE = bool(mode_cfg.get("yishen_once", true))
	XRaceBattle.TIANQI_HUMAN_996 = bool(mode_cfg.get("human996", false))
	var keep_body: Array = mode_cfg.get("keep_body_actors", [])
	var old_skills: Dictionary = mode_cfg.get("old_skills", {})
	if not keep_body.is_empty() or not old_skills.is_empty():
		XTianqiSkills.reload_table()
		var raw: Dictionary = XTianqiSkills.data()
		var actors_d: Dictionary = raw.get("actors", {})
		for aid in keep_body:
			var ks := str(aid)
			if actors_d.has(ks) and actors_d[ks] is Dictionary:
				(actors_d[ks] as Dictionary).erase("traits_remove")
		var sks_d: Dictionary = raw.get("skills", {})
		for sid_k in old_skills:
			var patch: Dictionary = old_skills[sid_k]
			if sks_d.has(sid_k) and sks_d[sid_k] is Dictionary:
				for pk in patch:
					sks_d[sid_k][pk] = patch[pk]
		XTianqiSkills._recs.clear()
		XTianqiSkills._actor_trait_cache.clear()
		XTianqiSkills._again.clear()
		XTianqiSkills._passive_elup.clear()
		XActor.skills_touch()
		restore["reloaded"] = true
	return restore


func _restore_mode_patch(restore: Dictionary) -> void:
	XTianqiLedger.UNCAP_ACTIONS = bool(restore.uncap)
	XYunshang.T826_YISHEN_ONCE = bool(restore.yishen)
	XRaceBattle.TIANQI_HUMAN_996 = bool(restore.human996)
	if bool(restore.reloaded):
		XTianqiSkills.reload_table()


## 固定施招优先级，按游戏的可用性检查回退。支援招明确给主核。
func _benchmark_command(logic: XBattleLogic, subj: XBattler, focus: XActor) -> Array:
	if not subj is XActor:
		return logic.decide(subj)
	var guard := [XDB.rec("Skills", XBattleLogic.GUARD_SKILL), subj]
	var order: Array = SKILL_ORDER.get(subj.actor_id, [])
	if order.is_empty():
		return guard
	var enemies := logic.alive(logic.enemies)
	for id in order:
		for skill in subj.skills():
			if int(skill.id) != id or not logic.can_use(subj, skill):
				continue
			if id == XYunshang.WAKE and XYunshang.awake(focus):
				continue
			var target = focus if id in SUPPORT_TARGET else enemies[0]
			return [skill, target]
	return [subj.attack_skill(), enemies[0]] if is_same(subj, focus) else guard


func _run_one_battle(case_name: String, mode_name: String, seed_id: int, troop_id: int, s: XState, focus_actor_id: int) -> Dictionary:
	var L := VPLogic.new()
	seed(seed_id + 55555)
	var battle_seed := _seed_hex(case_name, seed_id)
	L.setup(troop_id, s, XBattleRandom.create(battle_seed))
	L.auto = true
	_drain(L, L.troop_events())
	var foes: Array = L.enemies.map(func(e): return [e.enemy_id, e.mhp])
	var focus_actor: XActor = s.actor(focus_actor_id)
	var team_dmg := 0.0
	var focus_dmg := 0.0
	var focus_acts := 0
	var focus_recasts := 0
	var turns_played := 0
	var turn_summaries: Array = []
	for t_idx in range(1, MAX_TURNS + 1):
		if L.is_over():
			break
		turns_played = t_idx
		L.start_turn()
		L.take_turn_start_logs()
		var first := true
		var t_team := 0.0
		var t_focus := 0.0
		var t_acts := 0
		var t_recasts := 0
		var guard_steps := 0
		while not L.is_over() and guard_steps < 200:
			guard_steps += 1
			var sub: XBattler = L.next_subject()
			_drain(L, L.troop_events(sub if first else null))
			first = false
			if sub == null or L.is_over():
				break
			if sub is XActor and is_same(sub, focus_actor):
				focus_acts += 1
				t_acts += 1
			var cmd: Array = [null, null] if L.take_cleared(sub) else _benchmark_command(L, sub, focus_actor)
			var sk = cmd[0]
			var tgt = cmd[1]
			var logs: Array = L.act(sub, sk, tgt)
			for lg in logs:
				if not (lg is Dictionary):
					continue
				var ty := str(lg.get("type", ""))
				if ty == "action" and is_same(lg.get("user"), focus_actor):
					if bool(lg.get("recast", false)):
						focus_recasts += 1
						t_recasts += 1
				elif ty == "hit":
					var u = lg.get("user")
					var target = lg.get("target")
					if u is XActor and target is XEnemy:
						var dealt := maxf(0.0, float(lg.get("record_hp", lg.get("hp", 0.0))))
						team_dmg += dealt
						t_team += dealt
						if is_same(u, focus_actor):
							focus_dmg += dealt
							t_focus += dealt
		if not L.is_over():
			L.end_turn()
			_drain(L, L.troop_events(null, true))
		var foe_hp := 0.0
		for e in L.enemies:
			foe_hp += maxf(0.0, float(e.hp))
		turn_summaries.append({
			"turn": t_idx, "focus_dmg": roundi(t_focus), "team_dmg": roundi(t_team),
			"focus_acts": t_acts, "focus_recasts": t_recasts, "foe_hp_left": roundi(foe_hp),
		})
	var won := L.enemies.all(func(e): return e.is_dead())
	var cb_hits: int = L.get_meta("xtq_cb_log", []).size()
	L.end_battle(0 if won else 1)
	var denom := float(maxi(1, turns_played))
	var res := {
		"seed": seed_id,
		"turns": turns_played,
		"won": won,
		"focus_dpt": roundi(focus_dmg / denom),
		"team_dpt": roundi(team_dmg / denom),
		"focus_acts_pt": snappedf(float(focus_acts) / denom, 0.01),
		"focus_recasts_pt": snappedf(float(focus_recasts) / denom, 0.01),
		"cb_hits": cb_hits,
	}
	boss_log_lines.append(JSON.stringify({
		"case": case_name, "mode": mode_name, "seed": seed_id, "troop": troop_id,
		"turns": turns_played, "won": won, "focus_dpt": res.focus_dpt, "team_dpt": res.team_dpt,
		"cb_hits": cb_hits, "battle_seed": battle_seed, "enemies": foes, "turn_trace": turn_summaries,
	}))
	if log_path != "":
		var file := FileAccess.open(log_path, FileAccess.READ_WRITE)
		if file != null:
			file.seek_end()
			file.store_line(boss_log_lines.back())
	print("BATTLE %s/%s seed=%d focus=%d team=%d turns=%d" % [case_name, mode_name, seed_id, res.focus_dpt, res.team_dpt, turns_played])
	return res


func _stats(arr: Array) -> Dictionary:
	var n := arr.size()
	if n == 0:
		return {"n": 0, "mean": 0.0, "median": 0.0, "min": 0, "max": 0, "sd": 0.0, "values": []}
	var s := 0.0
	var sorted := arr.duplicate()
	sorted.sort()
	for v in arr:
		s += float(v)
	var mean := s / float(n)
	var med := float(sorted[n / 2]) if n % 2 == 1 else (float(sorted[n / 2 - 1]) + float(sorted[n / 2])) / 2.0
	var var_sum := 0.0
	for v in arr:
		var d := float(v) - mean
		var_sum += d * d
	var sd := sqrt(var_sum / float(n))
	return {
		"n": n, "mean": snappedf(mean, 0.1), "median": snappedf(med, 0.1),
		"min": int(sorted[0]), "max": int(sorted[-1]), "sd": snappedf(sd, 0.1), "values": arr,
	}


func _run_group(case_name: String, mode_name: String, mode_cfg: Dictionary, builder: Callable, troop_id: int, focus_actor_id: int) -> Dictionary:
	if not fixtures.has(case_name):
		var built: XState = builder.call(1)
		fixtures[case_name] = built.to_dict()
	var restore := _apply_mode_patch(mode_cfg) if reference == "" else {}
	var f_arr := []
	var t_arr := []
	var acts_sum := 0.0
	var rc_sum := 0.0
	var wins := 0
	var cb_total := 0
	for sd in SEEDS:
		var s := XState.from_dict(fixtures[case_name].duplicate(true))
		XState._become_current(s)
		var r := _run_one_battle(case_name, mode_name, sd, troop_id, s, focus_actor_id)
		f_arr.append(int(r.focus_dpt))
		t_arr.append(int(r.team_dpt))
		acts_sum += float(r.focus_acts_pt)
		rc_sum += float(r.focus_recasts_pt)
		if bool(r.won):
			wins += 1
		cb_total += int(r.cb_hits)
	if not restore.is_empty():
		_restore_mode_patch(restore)
	var fs := _stats(f_arr)
	var ts := _stats(t_arr)
	print("GROUP %s/%s focus_mean=%.1f team_mean=%.1f wins=%d/%d acts=%.2f rc=%.2f cb=%d" % [
		case_name, mode_name, fs.mean, ts.mean, wins, SEEDS.size(),
		acts_sum / float(SEEDS.size()), rc_sum / float(SEEDS.size()), cb_total])
	return {
		"focus": fs, "team": ts, "wins": wins, "n": SEEDS.size(),
		"acts_per_turn": snappedf(acts_sum / float(SEEDS.size()), 0.02),
		"recasts_per_turn": snappedf(rc_sum / float(SEEDS.size()), 0.02),
		"cb_hits": cb_total,
	}


func _run() -> void:
	var out := {"seeds": SEEDS, "max_turns": MAX_TURNS, "cases": {}}
	if log_path != "":
		var file := FileAccess.open(log_path, FileAccess.WRITE)
		if file == null:
			push_error("T826 首领日志无法写入")
			get_tree().quit(1)
			return
		file.close()

	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var crown := OS.get_cache_dir().path_join("t826_r1_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	verbose = false
	var rf := func(_sd): return _setup_state([97, 102, 13, 120], ["输出", "坦克", "辅助", "辅助"], 6, 28, 75, "redfox", false)
	var ex1 := func(_sd): return _setup_state([150, 174, 96, 127], ["输出", "辅助", "辅助", "辅助"], 6, 31, 80, "ex1", true)
	if fixture_path != "" and FileAccess.file_exists(fixture_path):
		var saved = JSON.parse_string(FileAccess.get_file_as_string(fixture_path))
		if not saved is Dictionary or not saved.has("redfox_bare_28f") or not saved.has("ex1_kirito_31f"):
			push_error("T826 复量夹具读取失败")
			get_tree().quit(1)
			return
		fixtures = saved
	elif fixture_path != "":
		fixtures["redfox_bare_28f"] = rf.call(1).to_dict()
		fixtures["ex1_kirito_31f"] = ex1.call(1).to_dict()
		var file := FileAccess.open(fixture_path, FileAccess.WRITE)
		if file == null:
			push_error("T826 复量夹具写入失败")
			get_tree().quit(1)
			return
		var text := JSON.stringify(fixtures)
		file.store_string(text)
		file.close()
		fixtures = JSON.parse_string(text)
	if reference != "":
		out.cases["redfox_bare_28f"] = {reference: _run_group("redfox_bare_28f", reference, {}, rf, TROOP_28F, 97)}
		out.cases["ex1_kirito_31f"] = {reference: _run_group("ex1_kirito_31f", reference, {}, ex1, TROOP_31F, 150)}
	elif final_only:
		out.cases["redfox_bare_28f"] = {"now": _run_group("redfox_bare_28f", "now", {}, rf, TROOP_28F, 97)}
		out.cases["ex1_kirito_31f"] = {"now": _run_group("ex1_kirito_31f", "now", {}, ex1, TROOP_31F, 150)}
	else:
		var rf_old := {"7054": {"note_add": "<AgainUseAll: 10%>"}}
		var ex1_old := {"9970": {"note_add": "<passiveAPLUS: 10%><passiveIRUP:10>"}}
		out.cases["redfox_bare_28f"] = {
			"A_restore_body_and_passive": _run_group("redfox_bare_28f", "A_restore_body_and_passive", {"keep_body_actors": [97], "old_skills": rf_old}, rf, TROOP_28F, 97),
			"B_clean_body": _run_group("redfox_bare_28f", "B_clean_body", {"old_skills": rf_old}, rf, TROOP_28F, 97),
			"C_R1": _run_group("redfox_bare_28f", "C_R1", {}, rf, TROOP_28F, 97),
		}
		out.cases["ex1_kirito_31f"] = {
			"A_restore_body_passive_robe": _run_group("ex1_kirito_31f", "A_restore_body_passive_robe", {"keep_body_actors": [150], "old_skills": ex1_old, "yishen_once": false}, ex1, TROOP_31F, 150),
			"B_clean_body": _run_group("ex1_kirito_31f", "B_clean_body", {"old_skills": ex1_old, "yishen_once": false}, ex1, TROOP_31F, 150),
			"C_replace_passive": _run_group("ex1_kirito_31f", "C_replace_passive", {"yishen_once": false}, ex1, TROOP_31F, 150),
			"D_R1_robe": _run_group("ex1_kirito_31f", "D_R1_robe", {}, ex1, TROOP_31F, 150),
		}
		var human := func(_sd) -> XState:
			var s := _setup_state([171, 102, 13, 120], ["输出", "坦克", "辅助", "辅助"], 6, 28, 75, "human", false)
			var a := s.actor(171)
			var rd: Dictionary = XRace.data(s, a)
			rd["race"] = 2
			rd["rank"] = 7
			XRace.sync(s, a)
			a.refresh_passive()
			return s
		out.cases["human7_28f"] = {
			"996": _run_group("human7_28f", "996", {"human996": true}, human, TROOP_28F, 171),
			"damage": _run_group("human7_28f", "damage", {}, human, TROOP_28F, 171),
		}
	_cleanup_crown(crown, prev_crown)

	if out_path != "":
		DirAccess.make_dir_recursive_absolute(out_path.get_base_dir())
		var f := FileAccess.open(out_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "  "))
		f.close()
	print("T826_R1_RECHECK_DONE out=%s logs=%d" % [out_path, boss_log_lines.size()])
	get_tree().quit.call_deferred(0)
