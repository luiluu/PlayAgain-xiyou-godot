extends "res://tests/virtual_player/t773_breaker_bench.gd"
## 【cc·T863】普攻流第一张量数：单人木桩（口径同 T773 台：证道、75 级、31 层、逐层掷的中位装备），同一个人同一种子打五遍，每回合伤害：
##   skill  智能选招、本人掷出来的武器（技能流基准） zh_off／zh_on  技能流只换赤铜指虎，T863 关／开（同一把、同词条，不悟连击；只量 --fist 里的人）
##   lj_off／lj_on  技能流普通武器＋悟连击，T863 关／开     atk_off／atk_on  普攻流（只按普攻）：装备 +1 下＋悟连击（整下），T863 关／开
## 装备 +1 下：--fist 里的人戴赤铜指虎，其余本人武器加词条连击。normals＝那一遍里出了几次普攻（没招可放时智能选招会出普攻）。
## --book=<技能号>：普攻流和技能流都带上换成这个普攻的秘籍（3931 核桃、6181 不息神风）
## 跑法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/t863_attack_line_bench.tscn -- --ids=3,97 --fist=97 --seeds=10 [--book=3931]
const AL := preload("res://modes/xiyou/core/tianqi_attack_line.gd")
const BOOKS := {3931: 6144, 6181: 6183}  # 换上的普攻 → 秘籍（功法，学了就生效）
var ids := []
var fist := []
var book := 0
var modes := ["skill", "zh_off", "zh_on", "lj_off", "lj_on", "atk_off", "atk_on"]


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
	if zh:
		var w := B.make("zhihu", "seal", s, _rng(sd))
		s.register_gear(w)
		a.equips[0] = w
	elif atk and a.equips[0] is Dictionary:  # 不戴指虎的：本人那把武器第一条词条换成连击
		var own: Dictionary = a.equips[0]
		var affixes: Array = own.get("tianqi_affixes", []).duplicate(true)
		if affixes.is_empty():
			affixes = [{}]
		affixes[0] = {"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}
		XTianqiAffixRoll.set_affixes(own, affixes)
	if book > 0:
		a.learn_skill(BOOKS[book])
	if atk or mode.begins_with("lj"):
		var zq := XZhenqi.data(a)
		zq.daofa = {"lianji": 1}
		zq.daofaStages = {"lianji": 3}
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
	var cast := 0.0  # 主动放技能（不是普攻）那几手的伤害
	var casts := 0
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
			var cmd: Array = [a.attack_skill(), foe] if u is XActor and atk else lg.decide(u)
			if u is XActor and OS.get_cmdline_user_args().has("--trace"):
				print("TRACE %s r%d %s mp=%d/%d tp=%d skills=%d usable=%s" % [mode, _r, str(cmd[0].get("name", "")) if cmd[0] is Dictionary else "-", a.mp, a.mmp, a.tp, a.skills().size(), str(a.skills().filter(func(k): return lg.can_use(a, k) and int(k.damage.type) in [1, 5]).map(func(k): return "%d%s" % [k.id, k.name]))])
			var before := float(foe.hp)
			lg.act(u, cmd[0], cmd[1])
			if u is XActor:
				var d := maxf(0.0, before - float(foe.hp))
				total += d
				if cmd[0] is Dictionary and a.is_attack(cmd[0]):
					n += 1
				else:
					cast += d
					casts += 1
		if lg.is_over():
			print("T863_WARN over ", id, mode)
			break
		lg.end_turn()
	if book > 0 and atk and a.attack_skill_id() != book:
		print("T863_WARN book ", a.attack_skill_id())
	lg.end_battle(0)
	switches(true)
	return [total / turns, n, cast, casts]


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1
	for id in ids:
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
		for r in gear[id]:
			r.slot = int(r.slot)
		var m := {}
		var nn := {}
		var cc := {}
		var t0 := Time.get_ticks_msec()
		for mode in modes.filter(func(x): return fist.has(id) or not str(x).begins_with("zh")):
			m[mode] = []
			nn[mode] = 0
			for i in (mini(3, seeds) if str(mode).begins_with("lj") else seeds):  # 连击对技能流只验零变化，3 个种子
				var o := _shot(int(id), gear, mode, 8630 + i * 101)
				m[mode].append(roundi(o[0]))
				nn[mode] += o[1]
				cc[mode] = [float(cc.get(mode, [0.0, 0])[0]) + o[2], int(cc.get(mode, [0.0, 0])[1]) + int(o[3])]
		print("T863|%s" % JSON.stringify({"id": id, "name": XTextFix.actor_name(id, str(XDB.rec("Actors", id).name)), "book": book, "dpt": m, "normals": nn, "casts": cc, "ms": Time.get_ticks_msec() - t0}))
	print("T863_DONE")
	get_tree().quit()
