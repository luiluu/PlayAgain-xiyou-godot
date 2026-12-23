extends "res://tests/virtual_player/t773_breaker_bench.gd"
## 【cc·T863】普攻流第一张量数：单人木桩（口径同 T773 台：证道、75 级、31 层、逐层掷的中位装备），同一个人同一种子打五遍，每回合伤害：
##   skill  智能选招、普通不朽武器（技能流基准）          zh_off／zh_on  技能流只换赤铜指虎，T863 关／开（同一把、同词条，不悟连击）
##   lj_off／lj_on  技能流普通武器＋悟连击，T863 关／开     atk_off／atk_on  普攻流（只按普攻）：装备 +1 下＋悟连击（整下），T863 关／开
## 装备 +1 下：--fist 里的人戴赤铜指虎，其余普通武器加词条连击。--skill-only 时技能流把普攻换成跳过（智能选招没招可放时会出普攻）。
## --book=<技能号>：普攻流和技能流都带上换成这个普攻的秘籍（3931 核桃、6181 不息神风）
## 跑法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/t863_attack_line_bench.tscn -- --ids=3,97 --fist=97 --seeds=10 [--book=3931]
const AL := preload("res://modes/xiyou/core/tianqi_attack_line.gd")
var ids := []
var fist := []
var book := 0
var modes := ["skill", "zh_off", "zh_on", "lj_off", "lj_on", "atk_off", "atk_on"]
var pure := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ids="):
			ids = Array(a.substr(6).split(",")).map(func(x): return int(x))
		elif a.begins_with("--fist="):
			fist = Array(a.substr(7).split(",")).map(func(x): return int(x))
		elif a.begins_with("--book="):
			book = int(a.substr(7))
		elif a.begins_with("--modes="):
			modes = Array(a.substr(8).split(","))
	super()


static func switches(on: bool) -> void:
	AL.LIANJI = on
	AL.ZHIHU = on
	AL.DISCOUNT = on
	AL.TOJI_WHOLE = on
	AL.OWN_CAP = on
	AL.BOOK_DISCOUNT = on
	AL.BLADE_RAIN = on
	AL.MASTERY_CLAMP = on
	AL.REDIRECT = on
	AL.POJIA_ALL = on


func _shot(id: int, gear: Dictionary, mode: String, sd: int) -> Array:
	switches(not mode.ends_with("_off"))
	var atk := mode.begins_with("atk")
	var s: XState = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(id)
	a.keep_unequippable = true
	var zh: bool = mode.begins_with("zh") or atk and fist.has(id)
	var w := B.make("zhihu", "seal", s, _rng(sd))
	var affixes: Array = w.tianqi_affixes.duplicate(true)
	if not zh:
		w = XGear.template("weapon", 1840)
		if atk:
			affixes[0] = {"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}
	XTianqiAffixRoll.set_affixes(w, affixes)
	s.register_gear(w)
	a.equips[0] = w
	if book > 0:
		for rec in XDB.table("Armors"):
			if rec is Dictionary and XBattler.replace_attack_of(rec) == book:
				var slot := a.equip_slots().find(int(rec.etypeId))
				a.equips[slot] = XGear.create("armor", int(rec.id), s)
				break
	if atk or mode.begins_with("lj"):
		var d := XZhenqi.data(a)
		d.daofa = {"lianji": 1}
		d.daofaStages = {"lianji": 3}
		XZhenqi.learn_key(a, "daofa:lianji")
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var foe: XEnemy = lg.alive(lg.enemies)[0]
	_pin(foe)
	for e in lg.enemies:
		if not is_same(e, foe):
			e.hp = 0.0
			e.add_state(1)
	var total := 0.0
	var n := 0
	a.tp = 0.0
	for _r in turns:
		K._pin_def(foe)
		foe.hp = foe.mhp
		a.hp = a.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			var cmd := lg.decide(u)
			if u is XActor and atk:
				cmd = [a.attack_skill(), foe]
			var before := float(foe.hp)
			lg.act(u, cmd[0], cmd[1])
			if u is XActor:
				total += maxf(0.0, before - float(foe.hp))
				if cmd[0] is Dictionary and a.is_attack(cmd[0]):
					n += 1
		if lg.is_over():
			print("T863_WARN over ", id, mode)
			break
		lg.end_turn()
	if book > 0 and atk and a.attack_skill_id() != book:
		print("T863_WARN book ", a.attack_skill_id())
	lg.end_battle(0)
	switches(true)
	return [total / turns, n]


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1
	for id in ids:
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
		for r in gear[id]:
			r.slot = int(r.slot)
		gear[id] = gear[id].filter(func(r): return int(r.slot) != 0)
		var m := {}
		var nn := {}
		var t0 := Time.get_ticks_msec()
		for mode in modes:
			m[mode] = []
			nn[mode] = 0
			for i in seeds:
				var o := _shot(int(id), gear, mode, 8630 + i * 101)
				m[mode].append(roundi(o[0]))
				nn[mode] += o[1]
		print("T863|%s" % JSON.stringify({"id": id, "name": XTextFix.actor_name(id, str(XDB.rec("Actors", id).name)), "book": book, "dpt": m, "normals": nn, "ms": Time.get_ticks_msec() - t0}))
	print("T863_DONE")
	get_tree().quit()
