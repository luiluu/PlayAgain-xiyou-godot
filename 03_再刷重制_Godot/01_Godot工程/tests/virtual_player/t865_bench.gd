extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T865】改招前后的单人木桩对照（T687 满养成口径：证道、75 级、31 层、12 回合）：同一套装备、同一种子，只切 XTianqiBase.TUNE_T865。
## --ids=<号,…> --foes=1|3 --seeds=3 [--learn=<技能号,…>]；每人打印 T865B|号|敌数|改前|改后|逐种子比
var learn := []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--learn="):
			learn = Array(a.substr(8).split(",")).map(func(x): return int(x))
	super()


func _weapon(which: String, key: String, s: XState, sd: int) -> Dictionary:
	var a: XActor = s.battle_members()[0]
	for k in learn:
		if not a.skill_ids.has(k):
			a.learn_skill(k)
	return super(which, key, s, sd)


## 同 t773 的 _one，但伤害按整回合算（回合末自动放的招也算进去：宿傩领域结束的神灶：开），并记单次行动对一个目标的最大伤害、各招放了几次
func _one(id: int, gear: Dictionary, key: String, which: String, rule: String, sd: int) -> Dictionary:
	B.ENABLED = true
	var s: XState = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(id)
	a.keep_unequippable = true
	var w := _weapon(which, key, s, sd)
	s.register_gear(w)
	a.equips[0] = w
	B.ENABLED = which != "seal_off"
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	seed(sd)
	if rule != "":
		XTianqiQiyinRule.prepare(rule)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	if lg.actors.size() != 1 or int(lg.actors[0].actor_id) != id:
		print("T773_WARN party ", lg.actors.map(func(x): return x.actor_id))
	var ds: Array = lg.alive(lg.enemies).slice(0, foes)
	if ds.size() != foes:
		print("T773_WARN foes ", ds.size())
	for d in ds:
		_pin(d)
	for e in lg.enemies.filter(func(x): return not ds.has(x)):  # 这个敌群不止一只：另外几只开场就倒，只留木桩
		e.hp = 0.0
		e.add_state(1)
	var total := 0.0
	var acts := 0
	var used := {}
	var tail := 0.0
	var big := [0.0, ""]
	var normals := 0
	a.tp = 0.0
	for _r in turns:
		for d in ds:
			K._pin_def(d)
			d.hp = d.mhp
		a.hp = a.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			var cmd := lg.decide(u)
			var before: Array = ds.map(func(d): return float(d.hp))
			lg.act(u, cmd[0], cmd[1])
			if u is XActor:
				var one := 0.0
				for i in ds.size():
					one = maxf(one, before[i] - float(ds[i].hp))
					total += maxf(0.0, before[i] - float(ds[i].hp))
				var nm := str(cmd[0].get("name", "")) if cmd[0] is Dictionary else ""
				used[nm] = int(used.get(nm, 0)) + 1
				if one > float(big[0]):
					big = [one, nm]
				acts += 1
				if cmd[0] is Dictionary and a.is_attack(cmd[0]):
					normals += 1
		if lg.is_over():
			print("T773_WARN over ", id, which, rule, " r", _r, " d.hp ", ds[0].hp, " a.hp ", a.hp)
			break
		for x in lg.end_turn():  # 只收角色自己打出的命中；按生命上限扣的持续伤害不算（木桩血量是假的）
			if x is Dictionary and str(x.get("type", "")) == "hit" and x.get("user") is XActor and ds.has(x.get("target")):
				var v := absf(float(x.get("shown", {}).get("hp", 0.0)))
				total += v
				tail += v
	var out := {"tail": tail, "used": used, "big": big, "dpt": total / turns, "atk": a.atk, "mat": a.mat, "cri": a.cri, "acts": acts, "normals": normals, "rule": XTianqiQiyinRule.rule_of(lg)}
	lg.end_battle(0)
	B.ENABLED = true
	return out


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	rb = RB.new()
	XTianqiLedger.CAP_NINE = false
	for id in ids:
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao").get(30, {})
		if not gear.has(id):
			print("T865B_SKIP|%d" % id)
			continue
		for r in gear[id]:
			r.slot = int(r.slot)
		var m := {false: [], true: []}
		for i in seeds:
			for on in [false, true]:
				XTianqiBase.TUNE_T865 = on
				XTianqiSkills.reload_table()
				XTianqiOrbs.clear_cache()
				var o := _one(int(id), gear, "zhanfeng", "full", "", 7730 + i * 101)
				m[on].append(float(o.dpt))
				print("T865B_USE|%d|on=%s|seed%d|tail=%d|big=%d %s|%s" % [id, on, i, roundi(o.tail), roundi(o.big[0]), o.big[1], str(o.used)])
		var r := []
		for i in seeds:
			r.append(snappedf(m[true][i] / maxf(1.0, m[false][i]), 0.001))
		print("T865B|%d %s|foes=%d|before=%s|after=%s|ratio=%s" % [id, XDB.rec("Actors", id).name, foes, str(m[false].map(roundi)), str(m[true].map(roundi)), str(r)])
	rb.free()
	print("T865B_DONE")
	get_tree().quit()
