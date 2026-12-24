extends "res://tests/virtual_player/t876_boss_bench.gd"
## T899：动作脚本漏删增益清掉前后，同种子单人各打一场守层者（台子照 T876：九死档 B 模板、75 级；--solo=0 时带固定队友 13／127／96）。
## 改前、改后分两个进程跑（--order=old／--order=new），免得静态缓存串数。
## 用法：… res://tests/virtual_player/t899_solo_bench.tscn -- --actors=21,46 --floors=12,16,20,24,28 --seeds=1,2,3,4,5 --out=<json>

var solo := true
var bench_floors: Array = [12, 16, 20, 24, 28]


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--floors="):
			bench_floors = Array(a.substr(9).split(",")).map(func(x): return int(x))
		elif a.begins_with("--solo="):
			solo = a.substr(7) != "0"
	super()


func _table(old: bool) -> void:
	XTianqiBase.TUNE_T899 = not old
	XTianqiSkills.reload_table()


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t899_bench_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var tmp_crown := OS.get_cache_dir().path_join("t899_crown_%d.json" % OS.get_process_id())
	var prev_crown := XDemonCrown.path_override
	XDemonCrown.path_override = tmp_crown
	max_turns = 10
	var rows := []
	for aid in bench_actors:
		var team: Array = [aid] + MATES.map(func(m): return m if m != aid else 12)
		for fl in bench_floors:
			for sd in bench_seeds:
				for old in order:
					var t0 := Time.get_ticks_msec()
					_reset_crown_file(tmp_crown)
					_table(old)
					var s0: int = 20261224 + int(fl) * 100 + int(sd)
					var built := _build_state("B", "jiusi", {"field": team.duplicate(), "roles": ROLES, "helper": 71}, fl, 75, "war", s0)
					if solo:  # 台子按四人配装，单人场配完再让队友下场
						for i in [1, 2, 3]:
							built.state.set_battle_slot(i, 0)
					var logic := BenchLogic.new()
					logic.focus_aid = aid
					var r := _fight_d271_floor(built.state, fl, "war", s0, logic)
					rows.append({"actor": aid, "floor": fl, "seed": sd, "old": old, "won": bool(r.won), "turns": int(r.turns), "focus": roundi(logic.focus_dmg), "team": roundi(logic.team_dmg), "died": logic.died, "ms": Time.get_ticks_msec() - t0})
					print("T899_SOLO " + JSON.stringify(rows.back()))
	XTianqiBase.TUNE_T899 = true
	_cleanup_crown(tmp_crown, prev_crown)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	print("T899_SOLO_DONE")
	get_tree().quit.call_deferred(0)
