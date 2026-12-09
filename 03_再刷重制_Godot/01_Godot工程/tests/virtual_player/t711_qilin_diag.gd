extends "res://tests/virtual_player/t711_qilin_bench.gd"
## T711 诊断：打印 142／狂刀面板、Boss 防御与元素率、各主招单段 preview（不暴击）。只跑 --cases 指定的档。


func _run() -> void:
	XRiftAlien.ENABLED = false
	XQilinxing.clear_cache()
	for key in case_keys:
		var c: Array = CASES[key]
		for aid in [122, 142]:
			var s := _state(aid, c, false, 1)
			var logic := XBattleLogic.new()
			logic.setup(int(c[2]), s, XBattleRandom.create(str(s.random_master)))
			var a: XActor = logic.actors[0]
			var foe: XEnemy = logic.enemies[0]
			var info := {"case": key, "aid": aid, "atk": a.atk, "mat": a.mat, "mmp": a.mmp, "mhp": a.mhp,
				"foe": int(foe.enemy_id) if "enemy_id" in foe else 0, "foe_mhp": foe.mhp, "foe_def": foe.def, "foe_mdf": foe.mdf,
				"foe_el": range(1, 16).map(func(e): return snappedf(foe.element_rate(e), 0.001)),
				"crit": a.cri, "demon": s.variable(1540), "skills": a.skill_ids.filter(func(x): return x >= 6000)}
			print("T711_DIAG ", JSON.stringify(info))
			for sid in ([6039, 6028, 6026, 6024] if aid == 122 else [10098, 10099, 10100]):
				var sk := XDB.rec("Skills", sid)
				var raw := XDamage.eval_formula(sk, a, foe, logic.vars())
				var pv := XDamage.preview_detail(sk, a, foe, {"vars": logic.vars()})
				var pc := XDamage.preview_detail(sk, a, foe, {"vars": logic.vars(), "critical": true})
				print("T711_HIT ", JSON.stringify({"case": key, "aid": aid, "sid": sid, "formula": str(sk.damage.formula), "raw": raw, "preview": pv, "crit": pc.value, "hits": int(sk.get("repeats", 1))}))
			logic.end_battle(0)
	print("T711_DONE")
	get_tree().quit(0)
