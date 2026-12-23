extends "res://tests/virtual_player/baseline_dps.gd"
## 【cc·T889】新旧公式单人对照（D503：强度线只按单人口径）：一个人带本层中位装备（c_tier.floor_gears）对本层守层者打 turns 回合，
## 敌人血量放大一百万倍打不死、本人每次行动前补满血且不倒，量每回合打出多少、守层者每回合打他多少。同种子换四套口径各打一遍：
##   main＝没有 T870 折算的旧公式；fold＝1223c（旧公式＋T870）；res＝只换公式（D508）；kinds＝再加结算归类（D511）
## 参数：--actors=号,号 --floors=1,10,20,28,31 --seeds=1-10（或 --seed=N 只跑一个）--turns=6 --cfg=main,fold,res,kinds --out=<json>
## 不是专项，单独跑带 --audio-driver Dummy。

var _actors: Array = []
var _seeds: Array = [1]
var _cfgs: Array = ["main", "fold", "res", "kinds"]


func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--actors="):
			_actors = Array(x.substr(9).split(",")).map(func(v): return int(v))
		elif x.begins_with("--seeds="):
			var p := x.substr(8).split("-")
			_seeds = range(int(p[0]), int(p[p.size() - 1]) + 1)
		elif x.begins_with("--seed="):
			_seeds = [int(x.substr(7))]
		elif x.begins_with("--cfg="):
			_cfgs = Array(x.substr(6).split(","))
	super._ready()


static func use(cfg: String) -> void:
	XTianqiBase.STAT_FOLD = cfg != "main"
	XTianqiResist.ON = cfg in ["res", "kinds"]
	XTianqiResist.KINDS = cfg == "kinds"
	XTianqiSkills.reload_table()


func _run() -> void:
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	CT.JOIN_ALL = true
	var rows := []
	for id in _actors:
		CT.clear_cache()
		use("fold")
		var gears := CT.floor_gears([id], floors, 9, 6, 20261223, func(x): return level_cap(int(x)), "lianyu")
		for f in floors:
			for sd in _seeds:
				var row := {"actor": id, "floor": f, "seed": sd}
				for cfg in _cfgs:
					use(cfg)
					row[cfg] = _solo(id, f, gears[f], int(sd))
				rows.append(row)
	use("kinds")
	if out_path != "":
		FileAccess.open(out_path, FileAccess.WRITE).store_string(JSON.stringify({"rows": rows}))
	print("T889_COMPARE_DONE rows=%d" % rows.size())
	get_tree().quit()


func _solo(id: int, f: int, gear: Dictionary, sd: int) -> Array:
	var s := CT.build_state([id], gear, f, level_cap(f), fabao_cap(f), 20261223, 0.75, true, "lianyu")
	XEnemy.measure_hp_mult = 1e6
	seed(sd * 7919 + id)
	var logic := XBattleLogic.new()
	logic.setup(_troop_for(s, f), s, XBattleRandom.create(XRandomStream.hex64(sd * 104729 + id * 31 + f)))
	logic.auto = true
	var a = logic.actors[0]
	var out := 0.0
	var n := 0
	for r in turns:
		logic.start_turn()
		logic.take_turn_start_logs()
		var guard := 0
		while guard < 60:
			guard += 1
			var u := logic.next_subject()
			if u == null:
				break
			a.hp = a.mhp
			a.immortal = true
			var before := _enemy_hp(logic)
			var cmd := logic.decide(u)
			logic.act(u, cmd[0], cmd[1])
			out += maxf(0.0, before - _enemy_hp(logic))
		if logic.is_over():
			n = r + 1
			break
		a.hp = a.mhp
		a.immortal = true
		var b2 := _enemy_hp(logic)
		logic.end_turn()
		out += maxf(0.0, b2 - _enemy_hp(logic))
		n = r + 1
	var taken := 0.0
	for e in logic.enemies:
		taken += float(e.dealt)
	XEnemy.measure_hp_mult = 1.0
	return [roundi(out / maxf(1.0, n)), roundi(taken / maxf(1.0, n)), n]
