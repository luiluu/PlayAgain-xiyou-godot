extends "res://tests/xiyou_tianqi_weak_b3b.gd"
## 【cc·T1029·未经审查】卡面写了、原来没人读的：按类型净化（<Remove BuffType>）、按类型免疫（<ImmunityBuff>）、迪昂击倒后再放一次、
## 虎姐整回合没唱过回合末补唱

const PLAIN := 1580  # 随便一个没有类型的状态，对照用


func _put(b, ids: Array) -> void:
	for id in ids:
		b.state_ids.append(id)
		b.state_turns[id] = 3
	b.param_mark_dirty()


func _left(b, ids: Array) -> Array:
	return ids.filter(func(id): return b.state_ids.has(id))


func _switch(on: bool) -> void:
	XTianqiBase.TUNE_T1029 = on
	XTianqiSkills.reload_table()


func _cleanse() -> void:
	var bad := [35, 99, 8, 37, 5]  # 中毒、恶魔诅咒、混乱、致盲、黑暗
	for on in [true, false]:
		_switch(on)
		var r := _setup(63, [2318], "")
		var lg = r[0]
		var a: XActor = r[1]
		var m: XActor = r[2][0]
		_put(m, bad + [6, 33])
		_act(lg, a, 2318, m)
		_check("cleanse_2318_%s" % on, _left(m, bad + [33]).size() == (0 if on else 6) and m.state_ids.has(6), _left(m, bad + [33, 6]))
		lg.end_battle(0)
	_switch(true)
	# 自己放招换来的代价去不掉
	var r := _setup(63, [2318], "")
	var lg = r[0]
	var m: XActor = r[2][0]
	_put(m, [8, 35])
	m.self_costs[8] = 3
	_act(lg, r[1], 2318, m)
	_check("cleanse_keeps_cost", _left(m, [8, 35]) == [8], _left(m, [8, 35]))
	# 自动战斗认得按类型净化
	_put(m, [35])
	var rec := XDB.rec("Skills", 2318)
	_check("cleansable", XTianqiBuffType.cleansable(rec, m).has(35), XTianqiBuffType.cleansable(rec, m))
	# 状态栏写着不可净化的常驻、标错类型的增益（生门 1062、辅助专精 1524）：不洗；只剩洗不掉的，自动战斗不给分
	var keep := [1053, 583, 2003, 1062, 1524]
	m.remove_state(8)
	m.self_costs.erase(8)
	_put(m, keep + [35])
	_act(lg, r[1], 2318, m)
	_check("cleanse_keeps_mech", _left(m, keep + [35]) == keep, _left(m, keep + [35]))
	_put(m, [8])
	m.self_costs[8] = 3
	_check("cleansable_none", XTianqiBuffType.cleansable(rec, m).is_empty(), XTianqiBuffType.cleansable(rec, m))
	for id in [1062, 1524]:
		_check("type_fixed_%d" % id, XTianqiBuffType.type_of(id) == "祝福", XTianqiBuffType.type_of(id))
	# 敌人用同一招不变
	var e: XEnemy = lg.enemies[0]
	_put(e, [35])
	lg.act(e, rec, e)
	_check("foe_same", e.state_ids.has(35))
	lg.end_battle(0)


func _immune() -> void:
	for row in [[46, 2026, [99, 128], 35], [80, 4453, [7, 8, 9], 35], [1, 3853, [99, 128], 35]]:
		for on in [true, false]:
			_switch(on)
			var r := _setup(row[0], [row[1]], "")
			var lg = r[0]
			var a: XActor = r[1]
			for id in row[2]:
				a.remove_state(id)
			lg._state_add(a, 1062)  # 队友给的增益，原版类型误标成诅咒：照样挂得上
			_check("immune_keeps_buff_%d_%s" % [row[1], on], a.state_ids.has(1062))
			_foe_act(lg, lg.enemies[0], a, row[2] + [row[3]])
			_check("immune_%d_%s" % [row[1], on], _left(a, row[2]).size() == (0 if on else row[2].size()) and a.state_ids.has(row[3]), _left(a, row[2] + [row[3]]))
			lg.end_battle(0)
	_switch(true)
	# 不走敌人技能、直接挂上来的（持续效果、事件、机制）也挡得住
	var d := _setup(46, [2026], "")
	d[1].remove_state(99)
	d[0]._state_add(d[1], 99)
	_check("immune_direct", not d[1].state_ids.has(99), d[1].state_ids)
	d[0].end_battle(0)
	# 装备卡没写的免疫不生效
	var r := _setup(1, [], "")
	r[1].equips[1] = XGear.template("armor", 2939)
	r[1].param_mark_dirty()
	_check("gear_not", not r[1].traits_set(XBattler.TRAIT_STATE_RESIST).has(99))
	r[0].end_battle(0)


func _dion_again() -> void:
	for on in [true, false]:
		_switch(on)
		for kill in [true, false]:
			var r := _setup(54, [2064], "")
			var lg = r[0]
			var a: XActor = r[1]
			var foes: Array = lg.enemies
			if kill:
				foes[0].hp = 1.0
			var logs := _act(lg, a, 2064, foes[0], false)
			var n := _user_acts(logs, a, 2064)
			_check("again_%s_%s" % [on, kill], foes.size() > 1 and foes[0].is_alive() != kill and n == (2 if on and kill else 1), [foes.size(), foes[0].hp, n, _acts(logs)])
			lg.end_battle(0)
	_switch(true)


## 真走一遍回合末和下回合开始，返回回合末的战报
func _end(lg) -> Array:
	var logs: Array = lg.end_turn()
	lg.start_turn()
	return logs


func _encore() -> void:
	for on in [true, false]:
		XTianqiWeakB3B.ENCORE = on
		var ended := []
		var r := _setup(89, [5929, 5935], "w89")
		var lg = r[0]
		var a: XActor = r[1]
		var m: XActor = r[2][0]
		_end(lg)
		# 没挨打：回合末唱一次
		m.hp = m.mhp * 0.5
		var logs := _end(lg)
		var pct: float = (m.hp / m.mhp - 0.5) * 100.0
		_check("encore_%s" % on, _user_acts(logs, a, 5930) == (1 if on else 0) and absf(pct - (3.0 if on else 0.0)) < 0.2, [pct, _acts(logs)])
		var left_encore := int(m.state_turns.get(2018, 0))
		# 挨过打唱过了：回合末不再唱
		for x in lg.actors:
			x.remove_state(2018)
		_foe_act(lg, lg.enemies[0], a)
		ended = _end(lg)
		_check("encore_buff_same_%s" % on, int(m.state_turns.get(2018, 0)) == left_encore or not on, [m.state_turns.get(2018, 0), left_encore])  # 补唱给的增益和受击时唱的剩一样长
		logs = ended
		_check("encore_hit_%s" % on, _user_acts(logs, a, 5930) == 0, _acts(logs))
		# 挨打时被沉默没唱成，回合末能唱了就补；回合末还沉默着，不唱
		a.add_state(6)
		_foe_act(lg, lg.enemies[0], a)
		a.remove_state(6)
		ended = _end(lg)
		_check("encore_struck_mute_%s" % on, _user_acts(ended, a, 5930) == (1 if on else 0))
		# 只有 1 回合的麻痹、梦魇的最后 1 回合：到这回合末才到期，整回合唱不了就不补
		for st in [274, 272]:
			a.add_state(st)
			a.state_turns[st] = 1
			ended = _end(lg)
			_check("encore_last_turn_%d_%s" % [st, on], not a.state_ids.has(st) and _user_acts(ended, a, 5930) == 0, a.state_ids)
		a.add_state(6)
		ended = _end(lg)
		_check("encore_mute_%s" % on, _user_acts(ended, a, 5930) == 0)
		a.remove_state(6)
		# 防御着但没挨打：补唱按平时那一档（3%），不按防御 5%
		m.hp = m.mhp * 0.5
		a.guarding = true
		ended = _end(lg)
		_check("encore_guard_%s" % on, absf((m.hp / m.mhp - 0.5) * 100.0 - (3.0 if on else 0.0)) < 0.2, m.hp / m.mhp)
		# 虎姐倒下了不唱
		_fell(lg, a)
		ended = _end(lg)
		_check("encore_fallen_%s" % on, _user_acts(ended, a, 5930) == 0, _acts(ended))
		a.remove_state(1)
		a.hp = a.mhp
		# 敌人都倒了不唱
		for e in lg.enemies:
			_fell(lg, e)
		ended = _end(lg)
		_check("encore_over_%s" % on, _user_acts(ended, a, 5930) == 0)
		lg.end_battle(0)
	XTianqiWeakB3B.ENCORE = true
	# 5929 卡面照启封实际写（3% 生命、伤害 +5%），原版的数不再出现；回退开关关掉回原文
	for on in [true, false]:
		_switch(on)
		var v := str(XDB.rec("Skills", 5929).get("note", ""))
		_check("card5929_%s" % on, v.contains("为全队回复 3% 最大生命") == on and v.contains("全队伤害 +5%") == on and v.contains("5点特技值") != on, v)
	_switch(true)


## 切档清理链：清掉 _types／_ids 缓存后，切到西游档与切回天启档均按当前档重新取值
func _cache_switch() -> void:
	var prev_state := XState.current
	var r2 := _setup(46, [2026], "")
	var a2: XActor = r2[1]
	var tq_ids := XTianqiBuffType.ids("诅咒")
	var tq_types := XTianqiBuffType.types(str(XDB.rec("Skills", 2026).get("note", "")), "ImmunityBuff")
	_check("cache_filled", not XTianqiBuffType._ids.is_empty() and not XTianqiBuffType._types.is_empty() and tq_ids.has(99) and XTianqiBuffType.type_of(1062) == "祝福" and tq_types == ["诅咒"], [tq_ids.size(), tq_types, XTianqiBuffType.type_of(1062)])
	r2[0].end_battle(0)
	var tq_state := XState.current
	XState.reset_save_caches()
	_check("cache_cleared", XTianqiBuffType._ids.is_empty() and XTianqiBuffType._types.is_empty(), [XTianqiBuffType._ids.size(), XTianqiBuffType._types.size()])
	var xy := XState.new_game_blank(false)
	XState.current = xy
	XState.reset_save_caches()
	var xy_ids := XTianqiBuffType.ids("诅咒")
	_check("cache_reloaded_xiyou", XTianqiBuffType._ids.has("诅咒") and xy_ids.has(99) and XTianqiBuffType.type_of(1062) == "诅咒" and XTianqiBuffType.resists(xy.actor(46)).is_empty(), [xy_ids.size(), XTianqiBuffType.type_of(1062)])
	XState.current = tq_state
	XState.reset_save_caches()
	var tq_ids2 := XTianqiBuffType.ids("诅咒")
	_check("cache_reloaded_tq", XTianqiBuffType._ids.has("诅咒") and tq_ids2.has(99) and XTianqiBuffType.type_of(1062) == "祝福" and XTianqiBuffType.resists(a2).has(99), [tq_ids2.size(), XTianqiBuffType.type_of(1062)])
	XState.current = prev_state


func _run() -> void:
	TestEnv.isolate("xiyou_t1029_%d" % OS.get_process_id())
	XMessageBox.auto = true
	seed(20261231)
	_cleanse()
	_immune()
	_dion_again()
	_encore()
	_cache_switch()
	XTianqiWeakAffix.test_entries.clear()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1029_unread", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
