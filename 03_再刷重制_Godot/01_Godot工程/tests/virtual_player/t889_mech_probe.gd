extends "res://tests/virtual_player/t889_compare.gd"
## 【cc·T889】敌人不走正式结算的扣血（叠毒 894、附骨之疽 260、轮回困难每段附加）打到真实配装的人身上，是原来的几成。
## 原来这些都不看抗性＝100%；现在＝过抗性×找平。物理、魔法各一个数，同类的机制都一样。
## 参数：--actors= --floors= --turns 不用；--out=<json>。装备和 t889_compare 同一套。


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	use("kinds")
	var rows := []
	for id in _actors:
		CT.clear_cache()
		var gears := CT.floor_gears([id], floors, 9, 6, 20261223, func(x): return level_cap(int(x)), "lianyu")
		for f in floors:
			var s := CT.build_state([id], gears[f], f, level_cap(f), fabao_cap(f), 20261223, 0.75, true, "lianyu")
			var logic := XBattleLogic.new()
			logic.setup(_troop_for(s, f), s, XBattleRandom.create(XRandomStream.hex64(1)))
			var a = logic.actors[0]
			var e = logic.enemies[0]
			var row := {"actor": id, "floor": f, "def": a.param(3), "mdf": a.param(5), "std": XTianqiResist.std_resist(f),
				"phys": XTianqiResist.mech_rate(logic, e, a, "state:894"), "mag": XTianqiResist.mech_rate(logic, e, a, "state:260"),
				"atk": e.param(2), "mat": e.param(4), "mhp": a.mhp}
			rows.append(row)
			print("MECH ", row)
	if out_path != "":
		FileAccess.open(out_path, FileAccess.WRITE).store_string(JSON.stringify({"rows": rows}))
	print("T889_MECH_DONE rows=%d" % rows.size())
	get_tree().quit()
