extends "res://tests/virtual_player/t876_boss_bench.gd"
## T1020：减益挂得上以后，首领战前后对比。同种子同队，关开 XTianqiCombat.DEBUFF_LUCK 各打一场守层者（九死档 B 模板、75 级、助力 71）。
## 用法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/t1020_boss_bench.tscn -- \
##   --teams=100-119-25-127,… [--seeds=1,2,3] [--floor=28] --out=<json>


class Logic1020 extends BenchLogic:
	var taken := 0.0  # 敌人每次行动前后我方掉的血合计（含脚本扣血）
	var taken_end := 0.0  # 回合末我方掉的血（持续伤害、自己扣的都在内）
	var landed := {"boss": 0, "us": 0}  # 往对面挂成功的状态次数
	var tried := {"boss": 0, "us": 0}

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

	func _apply_effect(u: XBattler, t: XBattler, eff: Dictionary, r: Dictionary) -> void:
		var foe := (u is XActor) != (t is XActor)
		var side := "us" if t is XActor else "boss"
		var n: int = r.get("added", []).size()
		var b: int = t.buffs[int(eff.dataId)] if int(eff.code) == 32 else 0
		super(u, t, eff, r)
		if foe and (int(eff.code) == 32 or int(eff.code) == 21 and (int(eff.dataId) > 0 or r.get("added", []).size() > n)):
			tried[side] += 1
			landed[side] += int(r.get("added", []).size() > n) if int(eff.code) == 21 else int(t.buffs[int(eff.dataId)] < b)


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
			for luck in [false, true]:
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(tmp_crown)
				XTianqiCombat.DEBUFF_LUCK = luck
				var s0 := 20261231 + bench_floor * 100 + int(sd)
				var built := _build_state("B", "jiusi", {"field": team.duplicate(), "roles": team.map(func(x): return TB.role_of(x)), "helper": 71}, bench_floor, 75, "war", s0)
				var logic := Logic1020.new()
				var r := _fight_d271_floor(built.state, bench_floor, "war", s0, logic)
				rows.append({"floor": bench_floor, "team": team, "seed": sd, "new": luck, "won": bool(r.won), "turns": int(r.turns), "dmg": roundi(logic.team_dmg), "taken": roundi(logic.taken), "taken_end": roundi(logic.taken_end),
					"falls": int(r.falls_total), "tried": logic.tried, "landed": logic.landed, "ms": Time.get_ticks_msec() - t0})
				print("T1020_BOSS " + JSON.stringify(rows[-1]))
	XTianqiCombat.DEBUFF_LUCK = true
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	print("T1020_DONE")
	get_tree().quit.call_deferred(0)
