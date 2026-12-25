extends "res://tests/virtual_player/t912_boss_bench.gd"
## T927：奈叶补两条（魔法过半领域 +10%、魔力强化 5702）前后同种子打守层者；台子同 T912（九死档 B 模板、75 级、28 层、最多 10 回合）。
## --modes=：old 补之前（魔法过半不算、忘掉 5702）；new 现在，自己选招；star 现在、忘掉凤霞；phx 现在、忘掉星煌；none 现在、两个姿态都忘掉
## high＝回合开头奈叶活着且当前魔法高于 50% 的回合数，alive＝回合开头她活着的回合数，hit＝每回合本人伤害，mp＝每回合开头魔法百分比
## 用法：t927_boss_bench.tscn -- --actors=108 --seeds=1,2 --modes=old,new,star,none,phx --out=<json>


class Logic927 extends Logic912:
	var high := 0
	var alive_turns := 0
	var mp_pct := []
	var dom := []

	func start_turn() -> void:
		super()
		for a in actors:
			if int(a.actor_id) == focus_aid and a.is_alive():
				alive_turns += 1
				high += int(a.mp > a.mmp * 0.5)
				mp_pct.append(roundi(100.0 * a.mp / a.mmp))
				dom.append(10 if a.state_ids.has(10882) else 5 if a.state_ids.has(10818) else 0)


func _run() -> void:
	bench_modes = ["old", "new", "star", "none", "phx"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--modes="):
			bench_modes = Array(a.substr(8).split(","))
	preload("res://tests/xiyou_test_env.gd").isolate("t927_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t927_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 10
	var rows := []
	for sd in bench_seeds:
		for mode: String in bench_modes:
			var t0 := Time.get_ticks_msec()
			_reset_crown_file(tmp_crown)
			XTianqiSkills.reload_table()
			XTianqiSkills.data()
			XNanoha.DOMAIN_MP = 2.0 if mode == "old" else 0.5
			var s0 := 20261224 + bench_floor * 100 + int(sd)
			var built := _build_state("B", "jiusi", {"field": [108] + MATES, "roles": ROLES, "helper": 71}, bench_floor, bench_level, "war", s0)
			var f: XActor = built.state.actor(108)
			var had := f.skill_ids.has(5702)
			for id in {"old": [5702], "star": [5689], "phx": [5694, 5698], "none": [5689, 5694, 5698]}.get(mode, []):
				f.forget_skill(id)
			f.param_mark_dirty()
			f.refresh_passive()
			var logic := Logic927.new()
			logic.focus_aid = 108
			logic.mode = "t927"
			var r := _fight_d271_floor(built.state, bench_floor, "war", s0, logic)
			var row := {"actor": 108, "seed": int(sd), "mode": mode, "won": bool(r.won), "turns": int(r.turns), "focus": roundi(logic.focus_dmg), "team": roundi(logic.team_dmg),
				"high": logic.high, "alive": logic.alive_turns, "mp": logic.mp_pct, "dom": logic.dom, "power": had, "down": logic.downs.act + logic.downs.end, "casts": logic.casts, "ms": Time.get_ticks_msec() - t0}
			rows.append(row)
			print("T927_BOSS " + JSON.stringify(row))
	XNanoha.DOMAIN_MP = 0.5
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	get_tree().quit.call_deferred(0)
