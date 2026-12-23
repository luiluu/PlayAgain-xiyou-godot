extends "res://tests/virtual_player/t863_attack_line_bench.gd"
## 【cc·T874】替换普攻四件装备量数。台同 T863（证道、75 级、31 层中位装备、钉住的木桩、10 回合），伤害是全部木桩合计、每回合。
##   skill 技能流（本人武器） plain 普攻流（本人武器） old／new 普攻流换上这把真件，T874 关／开 ceil 本人武器＋这一招（同面板，看上沿）
##   普攻流都给词条连击＋悟连击（整下），即本体 1＋2。换上的真件抄本人武器的词条。
## 辅助件（--support）：每回合给队友多少 TP、治疗，ONE_SHARE 关／开。
## 跑法：godot … res://tests/virtual_player/t874_attack_gear_bench.tscn -- --weapon=1123 --ids=162,122,59 --seeds=10 --turns=10 [--support]
const FORM := {1123: [1278, 0], 1887: [2802, 0], 1505: [2802, 75], 1508: [2806, 75], 1614: [3651, 0]}
var weapon := 0
var foe_n := 1


func _ready() -> void:
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--weapon="):
			weapon = int(x.substr(9))
	super()


func _t874(on: bool) -> void:
	if XTianqiBase.TUNE_T874 != on:
		XTianqiBase.TUNE_T874 = on
		XTianqiSkills.reload_table()
	AL.FORMS = on
	AL.ONE_SHARE = on


func _prep(id: int, gear: Dictionary, mode: String, sd: int) -> Array:
	var s: XState = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(id)
	a.keep_unequippable = true
	if mode != "skill":
		var own: Dictionary = a.equips[0]
		var affixes: Array = own.get("tianqi_affixes", []).duplicate(true)
		if affixes.is_empty():
			affixes = [{}]
		affixes[0] = {"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}
		if mode in ["old", "new"]:
			seed(sd)
			own = XGear.create("weapon", weapon, s)
			s.register_gear(own)
			a.equips[0] = own
		elif mode == "ceil":
			var f: Array = FORM[weapon]
			own.note = str(own.get("note", "")) + ("\n<Weapon Unleash %d%%: %d>" % [f[1], f[0]] if int(f[1]) > 0 else "\n<Replace Attack: %d>" % f[0])
		XTianqiAffixRoll.set_affixes(own, affixes)
		var zq := XZhenqi.data(a)
		zq.daofa = {"lianji": 1}
		zq.daofaStages = {"lianji": 3}
		XZhenqi.learn_key(a, "daofa:lianji")
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	return [s, a]


func _shot2(id: int, gear: Dictionary, mode: String, sd: int) -> int:
	_t874(mode != "old")
	var p := _prep(id, gear, mode, sd)
	var a: XActor = p[1]
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(foe_n), p[0], XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var foes: Array = lg.alive(lg.enemies).slice(0, foe_n)
	for e in lg.enemies:
		if foes.any(func(x): return is_same(x, e)):
			_pin(e)
		else:
			e.hp = 0.0
			e.add_state(1)
	var total := 0.0
	a.tp = 0.0
	for _r in turns:
		for e in foes:
			K._pin_def(e)
			e.hp = e.mhp
		a.hp = a.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			var cmd: Array = [a.attack_skill(), foes[0]] if u is XActor and mode != "skill" else lg.decide(u)
			var before := 0.0
			for e in foes:
				before += float(e.hp)
			lg.act(u, cmd[0], cmd[1])
			if u is XActor:
				var after := 0.0
				for e in foes:
					after += float(e.hp)
				total += maxf(0.0, before - after)
		if lg.is_over():
			print("T874_WARN over ", id, mode)
			break
		lg.end_turn()
	lg.end_battle(0)
	_t874(true)
	return roundi(total / turns)


## 辅助件：三人队，每回合拿这把按一次普攻给同一个队友，量他得到的 TP、生命
func _support(id: int, gear: Dictionary, on: bool, sd: int) -> Array:
	_t874(on)
	var p := _prep(id, gear, "new", sd)
	var s: XState = p[0]
	var a: XActor = p[1]
	var lg := XBattleLogic.new()
	seed(sd)
	lg.setup(CT.dummy_troop(1), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	var tp := 0.0
	var hp := 0.0
	for _r in turns:
		a.tp = 0.0
		a.hp = 1.0
		lg.start_turn()
		a.tp = 0.0
		a.hp = 1.0
		lg.act(a, a.attack_skill(), a)
		tp += a.tp
		hp += (a.hp - 1.0) / a.mhp * 100.0
	lg.end_battle(0)
	_t874(true)
	return [snappedf(tp / turns, 0.1), snappedf(hp / turns, 0.1)]


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1
	var support := OS.get_cmdline_user_args().has("--support")
	for id in ids:
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
		for r in gear[id]:
			r.slot = int(r.slot)
		var nm := XTextFix.actor_name(id, str(XDB.rec("Actors", id).name))
		if support:
			print("T874S|%s" % JSON.stringify({"w": weapon, "id": id, "name": nm, "off": range(seeds).map(func(i): return _support(id, gear, false, 8740 + i * 101)), "on": range(seeds).map(func(i): return _support(id, gear, true, 8740 + i * 101))}))
			continue
		for n in [1, 3]:
			foe_n = n
			var m := {}
			var t0 := Time.get_ticks_msec()
			for mode in ["skill", "plain", "old", "new", "ceil"]:
				m[mode] = range(seeds).map(func(i): return _shot2(id, gear, mode, 8740 + i * 101))
			print("T874|%s" % JSON.stringify({"w": weapon, "id": id, "name": nm, "foes": n, "dpt": m, "ms": Time.get_ticks_msec() - t0}))
	get_tree().quit()
