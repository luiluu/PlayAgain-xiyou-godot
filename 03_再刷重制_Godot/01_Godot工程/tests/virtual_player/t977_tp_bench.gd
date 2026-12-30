extends "res://tests/virtual_player/t863_attack_line_bench.gd"
## 【cc·T977】普攻回能口径（D567）：6 人 20 回合自动战斗，词条连击＋真形道法连击、75 级 31 层装备，TP 从 0 起、不计受击。
## 记总伤、普攻次数、技能次数、耗 TP 的技能次数、普攻平均回的 TP


func _go(id: int, gear: Dictionary, sd: int) -> Dictionary:
	var s: XState = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(id)
	a.keep_unequippable = true
	if a.equips[0] is Dictionary:
		var affixes: Array = a.equips[0].get("tianqi_affixes", [{}]).duplicate(true)
		if affixes.is_empty():
			affixes = [{}]
		affixes[0] = {"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}
		XTianqiAffixRoll.set_affixes(a.equips[0], affixes)
	var zq := XZhenqi.data(a)
	zq.daofa = {"lianji": 1}
	zq.daofaStages = {"lianji": 3}
	zq["brand_realm"] = 4
	zq["brand"] = XTianqiBrand.node_of(4)
	zq.erase(XTianqiBrandRealm.KEY)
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
	a.tp = 0.0
	var o := {"dmg": 0.0, "atk": 0, "skill": 0, "tp_skill": 0, "gain": 0.0}
	for _r in 20:
		K._pin_def(foe)
		foe.hp = foe.mhp
		a.hp = a.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		for _i in 40:
			var u = lg.next_subject()
			if u == null:
				break
			if not is_same(u, a):
				lg.act(u, null, null)
				continue
			var cmd: Array = lg.decide(u)
			var before := float(foe.hp)
			var tp := a.tp
			var cost := int(lg.skill_cost(a, cmd[0]).get("tp", 0)) if cmd[0] is Dictionary and not cmd[0].is_empty() else 0
			lg.act(u, cmd[0], cmd[1])
			o.dmg += maxf(0.0, before - float(foe.hp))
			if cmd[0] is Dictionary and not cmd[0].is_empty():
				if a.is_attack(cmd[0]):
					o.atk += 1
					o.gain += a.tp - tp
				else:
					o.skill += 1
					o.tp_skill += 1 if cost > 0 else 0
		if lg.is_over():
			break
		lg.end_turn()
	lg.end_battle(0)
	return o


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	for id in ids:
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
		for r in gear[id]:
			r.slot = int(r.slot)
		var rows := []
		for sd in [9770, 9871, 9972]:
			rows.append(_go(int(id), gear, sd))
		print("T977TP|%s" % JSON.stringify({"id": id, "name": XTextFix.actor_name(id, str(XDB.rec("Actors", id).name)), "rows": rows}))
	print("T977_DONE")
	get_tree().quit()
