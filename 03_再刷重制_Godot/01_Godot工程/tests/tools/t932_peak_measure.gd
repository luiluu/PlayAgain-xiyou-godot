extends "res://tests/tools/t928_gear_measure.gd"
## T932 量数（不是测试）：默风之戾、升龙之怒、苍穹不灭的单招峰值，和同级不朽武器比倍数。
## 用法：XIYOU_MEASURE=1 T932_W=1870（只量治疗加 T932_HEAL=1）T932_SEEDS="0932,0933,0934" 跑 t932_peak_measure.tscn；一次量一把。
## 同一个人、同一批队友、同一只中性靶子（血厚、物防魔防各加 3000、属性抗性全 1、没有被动，免得首领换阶段把数搅乱）；
## 每回合两招轮换出一次，回合末结算龙咬；队友只在量升龙之怒时每人也出一次。每把 N 回合。
## peak＝一次出手（含它引出的追加、龙咬）最多打多少／奶多少；turn＝整回合合计的平均（默风的再动算在里面）。
## none＝同一把去掉特效；同类＝同类型同主攻、等级差 5 以内的不朽武器；同层＝28 层别的同主攻武器（借类型穿上）。

const W := preload("res://modes/xiyou/core/tianqi_abyss_weapons.gd")
var seed_n := "0932"
var N := maxi(24, int(OS.get_environment("T932_N")))
var mate_weapon := {}
var heal_id := 0


func _wear(m: XActor, it) -> void:
	for i in m.equips.size():
		m.equips[i] = null
	m.equips[0] = it
	m.param_mark_dirty()
	m.refresh_passive()
	m.read_touch()


func _amount(logs: Array, who, heal: bool) -> float:
	var sum := 0.0
	for r in logs:
		if r is Dictionary and str(r.get("type", "")) == "hit" and is_same(r.get("user"), who):
			sum += maxf(0.0, -float(r.get("hp", 0.0)) if heal else float(r.get("hp", 0.0)))
	return sum


var _tid := 0

func _troop(s: XState) -> int:
	for i in range(2, 60) if _tid == 0 else []:
		var probe := XBattleLogic.new()
		probe.setup(i, s)
		if probe.alive(probe.enemies).size() >= 3:
			_tid = i
			break
	return _tid


func _go(s: XState, a: XActor, it: Dictionary, skills: Array, heal := false) -> Dictionary:
	for m in s.members():
		_wear(m, it if m == a else mate_weapon.duplicate(true))
	var lg := XBattleLogic.new()
	lg.setup(_troop(s), s, XBattleRandom.create("000000000000" + seed_n))
	XAlienBattle.start(lg)
	lg.turn = 1
	for e in lg.enemies:
		e.horseman = {}
		e._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
		e.add_param(0, 1e11)
		e.add_param(3, 3000.0)
		e.add_param(5, 3000.0)
		e.param_mark_dirty()
		e.refresh_passive()
		e.param_refresh()
		e.recover_all()
	var t = lg.enemies.filter(func(x): return not x.hidden)[0]
	var mate: XActor = lg.actors[1]
	if heal:
		mate.add_param(0, 6e4 - mate.mhp)  # 垫高血量，免得治疗被满血截住；别垫太高，治疗里按目标生命算的那点会盖过魔攻
		mate.param_mark_dirty()
	var peak := 0.0
	var total := 0.0
	var again := 0
	for i in N:
		for m in lg.actors:
			m.recover_all()
			m.tp = 50
			m.cooldowns.clear()
		mate.hp = floorf(mate.mhp * 0.01) if heal else mate.hp
		t.hp = t.mhp
		lg.current_order.clear()
		var one := _amount(lg.act(a, skills[i % skills.size()], mate if heal else t), a, heal)
		var sum := one
		if lg.current_order.any(func(x): return is_same(x, a)):
			again += 1
			mate.hp = floorf(mate.mhp * 0.01) if heal else mate.hp
			var two := _amount(lg.act(a, skills[(i + 1) % skills.size()], mate if heal else t), a, heal)
			peak = maxf(peak, two)
			sum += two
		for m in lg.actors.slice(1) if int(it.get("base", it.id)) == 1860 else []:
			lg.act(m, skills[i % skills.size()] if not heal else m.attack_skill(), t)
		var tail: Array = lg.end_turn()
		var bite := 0.0 if heal else _amount(tail.filter(func(r): return r is Dictionary and r.get("abyss_weapon", false)), a, false)
		peak = maxf(peak, one + bite)
		total += sum + bite
		if lg.is_over():
			print("OVER ", it.name, " ", i)
			break
		lg.start_turn()
	lg.end_battle(1)
	return {"peak": peak, "turn": total / N, "again": again}


func _level(it: Dictionary) -> int:
	return int(it.get("meta", {}).get("req_level", 0))


func _mid(v: Array) -> float:
	v.sort()
	return 0.0 if v.is_empty() else (float(v[v.size() / 2]) if v.size() % 2 == 1 else (float(v[v.size() / 2 - 1]) + float(v[v.size() / 2])) / 2.0)


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没设 XIYOU_MEASURE，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t932_peak_measure")
	XTianqiJinran.ENABLED = false
	var id := int(OS.get_environment("T932_W"))
	var s := Kit.new_game()
	s.map_id = 211
	for m in s.members():
		m.keep_unequippable = true
		m.change_level_mv(80)
	var a: XActor = s.members()[0]
	var me := XGear.template("weapon", id)
	var hi := 2 if str(W.row(id).main) == "atk" else 4
	var same := {}
	for r in XTianqiGear.drop_pool():
		if int(r[0]) != 2 or int(r[1]) == id:
			continue
		var it := XGear.template("weapon", int(r[1]))
		if not it.is_empty() and int(it.wtypeId) == int(me.wtypeId) and absi(_level(it) - 75) <= 5 and XQuality.grade(it) >= 5 and float(it.params[hi]) >= float(it.params[6 - hi]):
			same[int(r[1])] = it
	var floor28 := {}
	for i in W.ids():
		if int(W.row(i).get("level", 70)) == 75 and i != id and str(W.row(i).main) == str(W.row(id).main):
			var it := XGear.template("weapon", i)
			it.wtypeId = me.wtypeId
			floor28[i] = it
	mate_weapon = (floor28.values()[0] as Dictionary)
	var skills: Array = [793, 463] if hi == 2 else [282, 288]
	var recs := skills.map(func(x):
		var sk: Dictionary = XDB.rec("Skills", x).duplicate(true)
		sk.damage.elementId = 1 if hi == 2 else 9
		return sk)
	var modes := [false]
	if W.row(id).has("heal_pct"):
		modes = [true] if OS.get_environment("T932_HEAL") != "" else [false, true]
		heal_id = 166  # 治疗术：治疗系、吃魔攻
	var fx: Dictionary = W.row(id).effect
	_go(s, a, mate_weapon, recs)  # 头一场空跑，免得第一把吃亏
	for heal in modes:
		var use: Array = [XDB.rec("Skills", heal_id)] if heal else recs
		var ratios := {"peak_same": [], "turn_same": [], "peak_28": [], "turn_28": [], "peak_none": [], "turn_none": []}
		for sd in (OS.get_environment("T932_SEEDS") if OS.get_environment("T932_SEEDS") != "" else "0932,0933,0934").split(","):
			seed_n = sd
			var mine := _go(s, a, me, use, heal)
			W.row(id).effect = {}
			var none := _go(s, a, me, use, heal)
			W.row(id).effect = fx
			var got := {"same": {}, "28": {}}
			for k in same:
				got.same[k] = _go(s, a, same[k], use, heal)
			for k in floor28:
				got["28"][k] = _go(s, a, floor28[k], use, heal)
			for key in ["peak", "turn"]:
				ratios[key + "_none"].append(snappedf(mine[key] / maxf(1.0, none[key]), 0.001))
				for g in got:
					ratios["%s_%s" % [key, g]].append(snappedf(mine[key] / maxf(1.0, _mid(got[g].values().map(func(x): return x[key]))), 0.001))
			print("PEAK=", JSON.stringify({"w": id, "heal": heal, "seed": sd, "mine": mine, "none": none, "same": got.same, "floor28": got["28"]}))
		print("RATIO=", JSON.stringify({"w": id, "name": me.name, "heal": heal, "skill": heal_id if heal else skills, "same_n": same.size(), "floor28_n": floor28.size(), "ratios": ratios}))
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)
