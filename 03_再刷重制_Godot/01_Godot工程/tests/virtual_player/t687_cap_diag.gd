extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T687】拆顶木桩诊断：对指定角色（--ids）按叠满配装，把每招在旧顶开／关下各算一次（不暴击、不随机），打印旧顶扣掉了哪些池（nineCap）和分池（splitCap）。
## 另外跑一遍木桩，记 AI 每次出手用的招，看两边选招是否不同。只读诊断，不进量数。


func _one(id: int, gear: Dictionary, key: String, which: String, rule: String, sd: int) -> Dictionary:
	B.ENABLED = true
	var s: XState = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(id)
	a.keep_unequippable = true
	var w := _weapon(which, key, s, sd)
	s.register_gear(w)
	a.equips[0] = w
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()
	seed(sd)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), s, XBattleRandom.create(XRandomStream.hex64(sd)))
	lg.auto = true
	var d = lg.alive(lg.enemies)[0]
	d._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
	d.horseman = {}
	d.param_mark_dirty()
	d.refresh_passive()
	for e in lg.enemies.filter(func(x): return x != d):
		e.hp = 0.0
		e.add_state(1)
	d.add_param(0, 1.0e10)
	d.add_param(2, 1.0 - float(d.param(2)))
	d.add_param(4, 1.0 - float(d.param(4)))
	d.param_mark_dirty()
	XTianqiLedger.DETAIL = true
	print("T687DIAG|cap=%s|atk=%.0f|mat=%.0f|cri=%.3f" % [str(XTianqiLedger.CAP_NINE), a.atk, a.mat, a.cri])
	for sk in a.skills():
		if not (sk is Dictionary) or int((sk.get("damage", {}) as Dictionary).get("type", 0)) == 0:
			continue
		var res := XDamage.calculate(sk, a, d, {"tianqi_logic": lg, "variance": false, "critical": false})
		var row: Dictionary = res.get("breakdown", {}).get("row", {})
		print("T687DIAG_SK|%d %s|settled=%.0f|nine=%s|split=%s|pools=%s" % [int(sk.id), str(sk.name), float(res.get("settled", 0.0)), JSON.stringify(row.get("nineCap", {})), JSON.stringify(row.get("splitCap", {})), JSON.stringify(row.get("pools", {}))])
	var by: Dictionary = a.passive_cache().get("bySource", {})
	if not by.is_empty():
		print("T687DIAG_ELEM_AMP|" + JSON.stringify(by.get("elementAmplify", {})))
		print("T687DIAG_ELEM_ELUP|" + JSON.stringify(by.get("passiveELUP", {})))
	print("T687DIAG_EQUIPS|" + JSON.stringify(a.equip_list().map(func(e): return [e.get("kind", ""), e.get("name", ""), e.get("id", 0), e.get("tianqi_affixes", []).map(func(x): return x.get("key", "")) if e.get("tianqi_affixes") is Array else []])))
	var used := {}
	var total := 0.0
	for _r in turns:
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
			var before := float(d.hp)
			lg.act(u, cmd[0], cmd[1])
			if u is XActor:
				var nmk := str(cmd[0].get("name", "?")) if cmd[0] is Dictionary else "?"
				var dv := maxf(0.0, before - float(d.hp))
				total += dv
				used[nmk] = used.get(nmk, []) + [int(dv)]
		if lg.is_over():
			break
		lg.end_turn()
	print("T687DIAG_USE|cap=%s|dpt=%.0f|%s" % [str(XTianqiLedger.CAP_NINE), total / turns, JSON.stringify(used)])
	lg.end_battle(0)
	XTianqiLedger.DETAIL = false
	return {"dpt": total / turns, "acts": 0}
