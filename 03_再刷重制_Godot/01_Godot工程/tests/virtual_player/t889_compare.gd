extends "res://tests/virtual_player/baseline_dps.gd"
## 【cc·T889】新旧公式单人对照（D503：强度线只按单人口径）：一个人带本层中位装备（c_tier.floor_gears）对本层守层者打 turns 回合，
## 敌人血量放大一百万倍打不死、本人每次行动前补满血且不倒，量每回合打出多少、守层者每回合打他多少。同种子换四套口径各打一遍：
##   main＝没有 T870 折算的旧公式；fold＝1223c（旧公式＋T870）；res＝只换公式（D508）；kinds＝再加结算归类（D511）
## 每格 [每回合合计, 每回合挨打, 打了几回合, 是不是重打的]：血放大后「按目标生命百分比」的伤害也跟着放大，
## 所以数大得不对时改用真实血量重打一遍：首领不倒，每次行动、每回合结束后补满，百分比那份就是真实的数
## 参数：--trace 打印每次行动（查单个人用）；--events 跑敌群事件（默认不跑）；--ban=防具号 不穿这件、换次好的；--troop=N 换敌群；--actors=号,号 --floors=1,10,20,28,31 --seeds=1-10（或 --seed=N 只跑一个）--turns=6 --cfg=main,fold,res,kinds --out=<json>
## 不是专项，单独跑带 --audio-driver Dummy。

var _actors: Array = []
var _seeds: Array = [1]
var _trace := false
var _events := false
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
		elif x == "--events":
			_events = true   # 跑敌群事件：守层者开场给自己挂「轮回困难」（每段附加一份攻击和魔攻）等
		elif x.begins_with("--ban="):
			CT.BAN = Array(x.substr(6).split(",")).map(func(v): return int(v))
		elif x == "--trace":
			_trace = true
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
	var v := _play(id, f, gear, sd, 1e6)
	return v + [0] if v[0] < 1e8 else _play(id, f, gear, sd, 1.0) + [1]


func _play(id: int, f: int, gear: Dictionary, sd: int, mult: float) -> Array:
	var s := CT.build_state([id], gear, f, level_cap(f), fabao_cap(f), 20261223, 0.75, true, "lianyu")
	for k in range(9987, 9995):  # 徐凤年剑一～剑八在启封是被动，自动战斗却会当主动招放（原版写死的固定伤害，剑八 1 万亿）：另报，这里先封住才量得到他本人
		XDB.rec("Skills", k)["occasion"] = 3
	XEnemy.measure_hp_mult = mult
	seed(sd * 7919 + id)
	var logic := XBattleLogic.new()
	logic.setup(_troop_for(s, f), s, XBattleRandom.create(XRandomStream.hex64(sd * 104729 + id * 31 + f)))
	logic.auto = true
	if _events:
		_drain(logic, logic.troop_events())
	var a = logic.actors[0]
	var out := 0.0
	var n := 0
	var refill := mult == 1.0
	if refill:
		_fill(logic)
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
			if _trace:
				_why(logic, u, cmd[0], logic.enemies[0] if u is XActor else a, id, f, r + 1)
			logic.act(u, cmd[0], cmd[1])
			out += maxf(0.0, before - _enemy_hp(logic))
			var left := _enemy_hp(logic)
			if refill:
				_fill(logic)
			if _trace and before > left:
				print("TR %d t%d %s %s %s %.0f" % [id, r + 1, str(u), str(cmd[0].get("id", "")), str(cmd[0].get("name", "")), before - left])
		if logic.is_over():
			n = r + 1
			break
		a.hp = a.mhp
		a.immortal = true
		var b2 := _enemy_hp(logic)
		logic.end_turn()
		var b3 := _enemy_hp(logic)
		out += maxf(0.0, b2 - b3)
		if refill:
			_fill(logic)
		if _trace:
			print("TR %d t%d end %.0f %s" % [id, r + 1, b2 - b3, str(logic.enemies.map(func(e): return e.state_ids))])
		n = r + 1
	var taken := 0.0
	for e in logic.enemies:
		taken += float(e.dealt)
	XEnemy.measure_hp_mult = 1.0
	return [roundi(out / maxf(1.0, n)), roundi(taken / maxf(1.0, n)), n]


func _fill(logic) -> void:
	for e in logic.enemies:
		e.immortal = true
		e.hp = e.mhp


## 这一下的通过率（含找平）、出手人的属性、挨打人的抗性：给涨跌归因用
func _why(logic, u, item: Dictionary, t, id: int, f: int, turn: int) -> void:
	var c: Dictionary = XDamage.calculate(item, u, t, {"critical": false, "variance": false, "vars": logic.vars(), "tianqi_logic": logic})
	var row = c.get("breakdown", {}).get("row", {}) if c.get("breakdown") is Dictionary else {}
	print("WHY %d f%d t%d %s res=%s fold=%s %s pass=%.3f atk=%d mat=%d agi=%d luk=%d mhp=%d def=%d mdf=%d | def=%d mdf=%d" % [id, f, turn, "我" if u is XActor else "敌", XTianqiResist.ON, XTianqiBase.STAT_FOLD, str(item.get("name", "")), float(row.get("defense", -1.0)) if row is Dictionary else -1.0,
		u.param(2), u.param(4), u.param(6), u.param(7), u.param(0), u.param(3), u.param(5), t.param(3), t.param(5)])
