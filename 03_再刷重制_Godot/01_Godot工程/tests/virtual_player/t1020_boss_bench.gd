extends "res://tests/virtual_player/t876_boss_bench.gd"
## T1020：减益挂得上以后，首领战前后对比。同种子同队，关开 XTianqiCombat.DEBUFF_LUCK＋XSideStatus.KIND_UNIFIED 各打一场（--new-only 只打开着的）守层者（九死档 B 模板、75 级、助力 71）。
## 用法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/t1020_boss_bench.tscn -- \
##   --teams=100-119-25-127,… [--seeds=1,2,3] [--floor=28] --out=<json>


class Logic1020 extends BenchLogic:
	var taken := 0.0  # 敌人每次行动前后我方掉的血合计（含脚本扣血）
	var taken_end := 0.0  # 回合末我方掉的血（持续伤害、自己扣的都在内）
	var count := {"boss": {"新增": 0, "刷新": 0, "拦": 0}, "us": {"新增": 0, "刷新": 0, "拦": 0}}

	func execute(u: XBattler, skill: Dictionary, target: XBattler = null, forcing := false, streaming := false) -> Array:
		var hp0 := actors.map(func(m): return float(m.hp))
		var res := super(u, skill, target, forcing, streaming)
		if u is XEnemy:
			for i in actors.size():
				taken += maxf(0.0, hp0[i] - float(actors[i].hp))
		return res

	func turn_end_battler(b: XBattler, logs: Array) -> void:
		var hp0 := actors.map(func(m): return float(m.hp))
		super(b, logs)
		for i in actors.size():
			taken_end += maxf(0.0, hp0[i] - float(actors[i].hp))

	## 往对面挂的每一次尝试只归一类：真正新增／刷新已有的／被拦（免疫、抗性、几率、减半成 0 都在内）。武器和被动的普攻附着没挂上也算尝试
	func _apply_effect(u: XBattler, t: XBattler, eff: Dictionary, r: Dictionary) -> void:
		var code := int(eff.code)
		if (u is XActor) == (t is XActor) or not code in [21, 32] or t.is_dead():
			super(u, t, eff, r)
			return
		var ids: Array = [int(eff.dataId)] if code == 32 or int(eff.dataId) > 0 else u.attack_states()
		var had := ids.map(func(id): return t.buffs[int(id)] < 0 if code == 32 else t.state_ids.has(int(id)))
		var lv := ids.map(func(id): return t.buffs[int(id)] if code == 32 else 0)
		var n: int = r.get("added", []).size()
		super(u, t, eff, r)
		var d: Dictionary = count["us" if t is XActor else "boss"]
		var added: Array = r.get("added", []).slice(n)
		for i in ids.size():
			var id := int(ids[i])
			var ok: bool = (t.buffs[id] < int(lv[i]) or bool(had[i]) and t.buff_turns[id] > 0 and bool(r.success)) if code == 32 else added.has(id) and (t.state_ids.has(id) or t.is_dead())
			d["拦" if not ok else ("刷新" if had[i] and (code == 21 or t.buffs[id] == int(lv[i])) else "新增")] += 1


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1020_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t1020b_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 15
	var rows := []
	for team in bench_teams:
		for sd in bench_seeds:
			for luck in ([true] if "--new-only" in OS.get_cmdline_user_args() else [false, true]):
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(tmp_crown)
				XTianqiCombat.DEBUFF_LUCK = luck
				XSideStatus.KIND_UNIFIED = luck
				var s0 := 20261231 + bench_floor * 100 + int(sd)
				var built := _build_state("B", "jiusi", {"field": team.duplicate(), "roles": team.map(func(x): return TB.role_of(x)), "helper": 71}, bench_floor, 75, "war", s0)
				var logic := Logic1020.new()
				var r := _fight_d271_floor(built.state, bench_floor, "war", s0, logic)
				rows.append({"floor": bench_floor, "team": team, "seed": sd, "new": luck, "won": bool(r.won), "turns": int(r.turns), "dmg": roundi(logic.team_dmg), "taken": roundi(logic.taken), "taken_end": roundi(logic.taken_end),
					"falls": int(r.falls_total), "count": logic.count, "ms": Time.get_ticks_msec() - t0})
				print("T1020_BOSS " + JSON.stringify(rows[-1]))
	XTianqiCombat.DEBUFF_LUCK = true
	XSideStatus.KIND_UNIFIED = true
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	print("T1020_DONE")
	get_tree().quit.call_deferred(0)
