extends "res://tests/virtual_player/t984_group_c_team.gd"
## 【cc·T1017】天平货（仙酿出伤 +10%、圣油承伤 −10%）对不同出伤方式涨多少：28 层同种子货开、货关各打一场。只量数，不是专项。
##   … t1017_goods_ab.tscn -- --seeds=1-4 [--actors=…] [--floors=28] [--max-turns=12] --out=<json>
## 两种量法：fight＝守层者实战（敌我都动，走向会岔开，看趋势）；dummy＝固定木桩、敌人不动、每回合补满（C 组的木桩战，两边走向基本一样，看真实倍率）。
const KIND := {168: "direct", 96: "dot", 107: "life", 177: "shield", 120: "heal", 108: "growth"}


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1017_ab_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t1017_ab_%d.json" % OS.get_process_id())
	XDemonCrown.path_override = crown
	var rows := []
	for id in (actors_arg if not actors_arg.is_empty() else KIND.keys()):
		var tinfo := {"field": [int(id)] + MATES.map(func(m): return m if m != int(id) else 12), "roles": ROLES, "helper": HELPER}
		for f in floors:
			for sd in seeds:
				var bs := 20261229 + int(f) * 1000 + int(sd)
				var row := {"actor": int(id), "kind": KIND.get(int(id), ""), "floor": int(f), "seed": int(sd)}
				for on in [false, true]:
					RF.goods = on
					var tag := "on" if on else "off"
					var made := func() -> XState:
						_reset_crown_file(crown)
						return _build_state("C", "lianyu", tinfo.duplicate(true), int(f), floor_level_cap(int(f)), "war", bs).state
					var L := TeamBench.new()
					L.focus = int(id)
					var r := _fight_d271_floor(made.call(), int(f), "war", bs, L)
					var t := maxi(1, int(r.turns))
					row[tag] = {"dpt": roundi(float(L.dmg.get(int(id), 0.0)) / t), "team": roundi(L.total() / t), "heal": roundi(L.heal / t), "turns": t, "won": r.won, "stand": r.stand}
					var d := _dummy_fight(made.call(), 1, bs, c_turns, false, int(id))
					row["dummy_" + tag] = {"dpt": d.focus_dpt, "team": d.team_dpt}
				rows.append(row)
				print("GAB|", JSON.stringify(row))
	var fh := FileAccess.open(out_path, FileAccess.WRITE)
	fh.store_string(JSON.stringify({"rows": rows}, " "))
	fh.close()
	get_tree().quit()
