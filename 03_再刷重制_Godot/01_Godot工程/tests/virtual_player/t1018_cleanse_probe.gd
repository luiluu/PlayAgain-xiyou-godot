extends "res://tests/xiyou_t1012_self_cost.gd"
## 【cc·T1018】只读实测：四个能清控制的招对「梦魇 272／麻痹 274／伪死亡 1705」有没有效；1705 跟着即死一起挂，复活后还在不在


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1018c_%d" % OS.get_process_id(), false)
	for row in [[102, 5589], [63, 2318], [174, 10271], [177, 10335]]:
		for st in [272, 274, 1705, 29, 4, 7, 43]:
			var env := _setup_tq(row[0], 1, 7, [row[1]])
			env.logic.end_battle(0)
			_join(env.state, 13, 75)
			env.state.party.assign([row[0], 13])
			env.state.battle_slots.assign([row[0], 13, 0, 0])
			var lg := XBattleLogic.new()
			lg.setup(CT.dummy_troop(1), env.state, XBattleRandom.create("%016x" % 7))
			lg.start_turn()
			lg.take_turn_start_logs()
			env.actor.recover_all()
			env.actor.tp = 100.0
			var mate: XActor = env.state.actor(13)
			mate.hp = mate.mhp * 0.5
			lg._state_add(mate, st)
			if row[1] == 10271:  # 断锦要敌人身上有普通增益才清我方减益
				lg.alive(lg.enemies)[0].add_state(55)
			var had := mate.state_ids.has(st)
			var sk := XDB.rec("Skills", row[1])
			var can := lg.can_use(env.actor, sk)
			lg.act(env.actor, sk, lg.alive(lg.enemies)[0] if XSmartAI.for_opponent(sk) else mate)
			_drain_ce(lg)
			print("CLEANSE|%d %s|状态%d|挂上=%s|能放=%s|清掉=%s" % [row[1], sk.name, st, had, can, not mate.state_ids.has(st)])
	for st in [272, 274, 1705, 29]:
		print("IMMUNE|净衣 1130|状态%d|免疫=%s" % [st, XDB.rec("States", 1130).get("traits", []).any(func(t): return int(t.code) == 14 and int(t.dataId) == st)])
	for c in XDB.rec("CommonEvents", 328).get("list", []):
		print("CE328|", c.code, "|", str(c.parameters).left(160))
	var env := _setup_tq(13, 1, 7, [])
	var a: XActor = env.actor
	env.logic._state_add(a, 1705)
	env.logic._state_add(a, 1)
	var dead := a.is_dead()
	env.logic._state_remove(a, 1)
	a.hp = a.mhp * 0.5
	print("REVIVE|死=%s|复活后还带1705=%s|能动=%s" % [dead, a.state_ids.has(1705), env.logic.can_move(a)])
	print("T1018_DONE")
	get_tree().quit.call_deferred(0)
