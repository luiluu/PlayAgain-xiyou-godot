extends "res://tests/xiyou_tianqi_t912.gd"
## T927：奈叶魔法高于 50% 领域 +10%（和星煌任一满足，只有一份）；魔力强化 5702（凤霞 ×1.2、穹极给其他在场队友各清 1 个减益）；
## 瑞普全自动战斗 5498（自动放招、双攻 −10%、机器故障六维 −5% 1 回合）；半步圣人 5777 和奈叶四条旧说明的卡面。西游档照原版。
## 烙印「不合群」（T902）：超线队友在魔法过半时也只有开战那 +5%，穹极也不清他；奈叶自己超线照受照清。

const LOW := 0.4
const FULL := 1.0


func _run() -> void:
	XMessageBox.auto = true
	for f in [_mp_domain, _mp_star, _mp_fallen, _mp_swap, _mp_end, _power_phoenix, _power_clear, _brand_domain, _brand_cross, _brand_clear, _rip_auto, _rip_fault, _saint, _cards927, _xiyou927]:
		f.call()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(400)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _turn(lg: XBattleLogic, a: XActor, frac: float) -> void:
	a.mp = floorf(a.mmp * frac)
	lg.start_turn()
	_flush(lg)


func _all(lg: XBattleLogic, id: int) -> bool:
	return lg.actors.all(func(m): return _domain_of(m) == [id])


func _doms(lg: XBattleLogic) -> Array:
	return lg.actors.map(_domain_of)


func _mp_domain() -> void:
	var p := _open([5699])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	_check("mp.low", _all(lg, 10818), _doms(lg))
	var low := lg.actors.map(_six)
	_turn(lg, a, FULL)
	_check("mp.high", _all(lg, 10882) and range(lg.actors.size()).all(func(i): return _ratio(low[i], _six(lg.actors[i]), 1.1 / 1.05)), [_doms(lg), low, lg.actors.map(_six)])
	var high := lg.actors.map(_six)
	# 50% 上下来回：每次只有一份，数和第一次完全一样
	for i in 4:
		_turn(lg, a, LOW)
		_check("mp.back_low_%d" % i, _all(lg, 10818) and lg.actors.map(_six) == low, _doms(lg))
		_turn(lg, a, 0.51)
		_check("mp.back_high_%d" % i, _all(lg, 10882) and lg.actors.map(_six) == high, _doms(lg))
	# 正好一半不算；回合中途掉下去，下回合开始才降
	a.add_param(1, 0.0 if int(a.mmp) % 2 == 0 else 1.0)
	a.param_mark_dirty()
	a.param_refresh()
	a.mp = a.mmp / 2.0
	_check("mp.mid_turn_keeps", _all(lg, 10882), _doms(lg))
	lg.start_turn()
	_check("mp.half_is_low", _all(lg, 10818), [a.mp, a.mmp, _doms(lg)])
	# 没学魔法领域：满魔法也没有
	var q := _open([5699, 5682])
	_turn(q[2], q[1], FULL)
	_check("mp.no_domain", _doms(q[2]).all(func(d): return d.is_empty()), _doms(q[2]))
	q[1].learn_skill(5682)
	q[1].refresh_passive()


func _mp_star() -> void:
	var p := _open([5699])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	_turn(lg, a, FULL)
	var six := lg.actors.map(_six)
	_cast(lg, a, 5694)
	_check("star.high_no_stack", _all(lg, 10882) and lg.actors.map(_six) == six, [six, lg.actors.map(_six)])
	_turn(lg, a, LOW)
	_check("star.keeps_when_low", _all(lg, 10882) and lg.actors.map(_six) == six, _doms(lg))
	_cast(lg, a, 5689)
	_check("star.off_low", _all(lg, 10818), _doms(lg))
	a.mp = a.mmp
	_cast(lg, a, 5691)
	_check("clear.rejudge", _all(lg, 10882), _doms(lg))


func _mp_fallen() -> void:
	var p := _open([5699])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var mate: XActor = lg.actors.filter(func(m): return m != a)[0]
	_turn(lg, a, FULL)
	mate.hp = 0.0
	mate.add_state(1)
	_turn(lg, a, LOW)
	mate.remove_state(1)
	_check("fallen.mate", mate.is_alive() and _all(lg, 10818), _doms(lg))
	a.hp = 0.0
	a.add_state(1)
	_turn(lg, a, FULL)
	a.remove_state(1)
	_turn(lg, a, LOW)
	_check("fallen.self", a.is_alive() and _all(lg, 10818), _doms(lg))


func _mp_swap() -> void:
	var s := _state(108)
	var old_cap = XTianqi.HELPER_RULES
	XTianqi.HELPER_RULES = false
	if s.helper() == null:
		var w: Array = XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not s.party.has(id))
		XTianqi._joining = true
		s.add_actor(int(w[0]))
		XTianqi._joining = false
		s.set_battle_slot(XTianqi.HELPER_SLOT, int(w[0]))
	var p := _open([5699])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var h := s.helper()
	var mate: XActor = lg.actors.filter(func(m): return m != a)[0]
	_turn(lg, a, FULL)
	_check("swap.out", lg.tianqi_swap(mate) == h and _domain_of(mate) == [10882], [mate.state_ids])
	_turn(lg, a, LOW)
	lg.tianqi_swap(h)
	_check("swap.mate_back", lg.actors.has(mate) and _domain_of(mate) == [10818], mate.state_ids)
	_turn(lg, a, FULL)
	var six := _six(a)
	lg.tianqi_swap(a)
	lg.tianqi_swap(h)
	_check("swap.self_back", lg.actors.has(a) and _all(lg, 10882) and _six(a) == six, [_doms(lg), six, _six(a)])
	XTianqi.HELPER_RULES = old_cap


func _mp_end() -> void:
	var p := _open([5699])
	_turn(p[2], p[1], FULL)
	p[2].end_battle(0)
	_check("end.clean", p[0].members().all(func(m): return _domain_of(m).is_empty()), p[0].members().map(_domain_of))


func _power_phoenix() -> void:
	var p := _open([5699])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var bare := float(a.param(4))
	_cast(lg, a, 5689)
	var plain := float(a.param(4)) - bare
	a.learn_skill(5702)
	a.param_mark_dirty()
	a.param_refresh()
	var strong := float(a.param(4)) - bare
	_check("power.phoenix", absf(plain - a.mmp * 0.1) <= 2.0 and absf(strong - a.mmp * 0.12) <= 2.0 and a.mmp > 1000.0, [plain, strong, a.mmp])
	_cast(lg, a, 5689)
	_check("power.no_stack", absf(float(a.param(4)) - bare - strong) <= 1.0, [strong, float(a.param(4)) - bare])
	_cast(lg, a, 5694)
	_check("power.gone_with_stance", not a.state_ids.has(1769) and XNanoha.param_flat(a, 4) == 0.0, a.state_ids)


func _debuffs(m) -> Array:
	return m.state_ids.filter(func(x): return int(x) in [24, 25, 959])


func _power_clear() -> void:
	for power in [false, true]:
		var p := _open([5699])
		var a: XActor = p[1]
		var lg: XBattleLogic = p[2]
		if power:
			a.learn_skill(5702)
		var mates: Array = lg.actors.filter(func(m): return m != a)
		for m in lg.actors:
			for id in [24, 25, 959, 962]:  # 24/25/959 可净化减益；962 机器故障（T1020 不可净化代价）应留住
				m.add_state(id)
		var had := lg.actors.map(func(m): return _debuffs(m).size())
		var down: XActor = mates[0]
		down.hp = 0.0
		down.add_state(1)
		if not down.state_ids.has(24):
			down.state_ids.append(24)  # 倒下会清掉普通减益；直接放一条回去，看穹极动不动倒下的人
		var down_ids := down.state_ids.duplicate()
		var keep: Dictionary = {}
		for m in mates:
			keep[m] = m.state_ids.filter(func(x): return not int(x) in [24, 25, 959])
		_cast(lg, a, 5691)
		var tag := "clear.power" if power else "clear.plain"
		_check(tag + ".setup", had.all(func(n): return n == 3) and mates.size() >= 2, had)
		_check(tag + ".self", _debuffs(a).is_empty(), a.state_ids)
		_check(tag + ".self_keeps_962", a.state_ids.has(962), a.state_ids)
		_check(tag + ".mates", mates.slice(1).all(func(m): return _debuffs(m).size() == (2 if power else 3)), mates.map(_debuffs))
		_check(tag + ".only_debuff", mates.slice(1).all(func(m): return keep[m].all(func(x): return m.state_ids.has(x))), mates.map(func(m): return m.state_ids))
		_check(tag + ".down", down_ids.has(24) and _debuffs(down) == down_ids.filter(func(x): return int(x) in [24, 25, 959]), [down_ids, down.state_ids])
		_check(tag + ".cooldown", int(a.cooldowns.get(5691, 0)) >= 6, a.cooldowns)
		down.remove_state(24)
		down.remove_state(1)
		a.forget_skill(5702)


## 烙印过 55% 就不合群
func _brand(a: XActor, over: bool) -> void:
	XZhenqi.data(a)
	a.zhenqi["brand"] = 5501 if over else 0
	a.zhenqi["brand_realm"] = 4 if over else 0
	a.zhenqi["brand_carved"] = 1 if over else 0


## 第一个队友超线（over_self＝奈叶也超线），其余不超线
func _open_brand(over_self := false) -> Dictionary:
	var p := _open([5699])
	var lg: XBattleLogic = p[2]
	var mates: Array = lg.actors.filter(func(m): return m != p[1])
	_brand(p[1], over_self)
	for m in mates:
		_brand(m, m == mates[0])
	_check("brand.setup", mates.size() >= 2 and XTianqiBrand.has_cost(mates[0], "no_group", p[0]) and not XTianqiBrand.has_cost(mates[1], "no_group", p[0]) and XTianqiBrand.has_cost(p[1], "no_group", p[0]) == over_self, mates.size())
	return {"a": p[1], "lg": lg, "over": mates[0], "rest": mates.slice(1)}


func _close_brand(o: Dictionary) -> void:
	for m in o.lg.actors:
		_brand(m, false)


func _brand_domain() -> void:
	for over_self in [false, true]:
		var o := _open_brand(over_self)
		var a: XActor = o.a
		var lg: XBattleLogic = o.lg
		var over: XActor = o.over
		var tag := "brand_mp.self_over" if over_self else "brand_mp"
		lg.start_turn()
		_check(tag + ".low", _all(lg, 10818), _doms(lg))
		var six := _six(over)
		for i in 2:
			_turn(lg, a, FULL)
			_check(tag + ".high_%d" % i, _domain_of(over) == [10818] and _six(over) == six and _domain_of(a) == [10882] and o.rest.all(func(m): return _domain_of(m) == [10882]), [_doms(lg), six, _six(over)])
			_turn(lg, a, LOW)
			_check(tag + ".low_%d" % i, _all(lg, 10818) and _six(over) == six, _doms(lg))
		# 满魔法放穹极、放星煌都会重判，也升不上去
		a.mp = a.mmp
		_cast(lg, a, 5691)
		_check(tag + ".qiongji", _domain_of(over) == [10818] and _domain_of(a) == [10882], _doms(lg))
		_turn(lg, a, FULL)
		_cast(lg, a, 5694)
		_check(tag + ".star", _domain_of(over) == [10818] and _domain_of(a) == [10882], _doms(lg))
		# 身上没有领域的超线队友，满魔法也补不到
		over.remove_state(10818)
		_turn(lg, a, FULL)
		_check(tag + ".missing", _domain_of(over).is_empty(), _doms(lg))
		_close_brand(o)


## 升到 +10% 之后才超线：魔法一直过半，下回合开始也退回 +5%；烙印退到线下，下回合开始再升
func _brand_cross() -> void:
	var o := _open_brand()
	var a: XActor = o.a
	var lg: XBattleLogic = o.lg
	var m: XActor = o.rest[0]
	_turn(lg, a, FULL)
	_check("brand_cross.before", _domain_of(m) == [10882], _doms(lg))
	_brand(m, true)
	_turn(lg, a, FULL)
	_check("brand_cross.over", _domain_of(m) == [10818] and _domain_of(a) == [10882], _doms(lg))
	_brand(m, false)
	_turn(lg, a, FULL)
	_check("brand_cross.back", _domain_of(m) == [10882], _doms(lg))
	_close_brand(o)


func _brand_clear() -> void:
	for over_self in [false, true]:
		var o := _open_brand(over_self)
		var a: XActor = o.a
		var lg: XBattleLogic = o.lg
		a.learn_skill(5702)
		for m in lg.actors:
			for id in [24, 25, 959, 962]:
				m.add_state(id)
		var tag := "brand_clear.self_over" if over_self else "brand_clear"
		_check(tag + ".setup", lg.actors.all(func(m): return _debuffs(m).size() == 3), lg.actors.map(_debuffs))
		_cast(lg, a, 5691)
		_check(tag + ".over_kept", _debuffs(o.over).size() == 3, _debuffs(o.over))
		_check(tag + ".rest", o.rest.all(func(m): return _debuffs(m).size() == 2), o.rest.map(_debuffs))
		_check(tag + ".self", _debuffs(a).is_empty() and a.state_ids.has(962), a.state_ids)
		a.forget_skill(5702)
		_close_brand(o)


func _rip(learn: Array, sid: int) -> Dictionary:
	var s := _state(56)
	var a := s.actor(56)
	_dress(s, a, "")
	for id in [5498, 5499, 5495, 5494, 5497, 5496, 2094]:
		a.forget_skill(id)
	for id in learn:
		a.learn_skill(id)
	a.refresh_passive()
	var lg := _fight(s, 92, 2)
	lg.start_turn()
	_flush(lg)
	for m in lg.actors:
		m.hp = floorf(m.mhp * 0.5)
	var logs: Array = lg.act(a, XDB.rec("Skills", sid), a)
	for i in 6:
		logs.append_array(lg.troop_events())
		logs.append_array(lg.take_forced_logs() if lg.has_method("take_forced_logs") else [])
		if XBattleCommonEvent.reserved(lg) <= 0:
			break
	var ids := {}
	for x in logs:
		if x is Dictionary and x.get("skill") is Dictionary:
			ids[int(x.skill.get("id", 0))] = true
	return {"a": a, "lg": lg, "ids": ids, "logs": logs, "foe": lg.enemies.any(func(e): return e.hp < e.mhp), "heal": lg.actors.all(func(m): return m.hp > floorf(m.mhp * 0.5))}


func _rip_auto() -> void:
	var r := _rip([5497, 5498, 2094], 5497)
	_check("rip.bomb", r.ids.has(5494) and r.foe and r.a.skill_ids.has(5496) and not r.a.skill_ids.has(5497), [r.ids.keys(), r.foe])
	var h := _rip([5496, 5498, 5494], 5496)
	_check("rip.repair", h.ids.has(2094) and h.heal and h.a.skill_ids.has(5497) and not h.a.skill_ids.has(5496), [h.ids.keys(), h.lg.actors.map(func(m): return [m.hp, m.mhp])])
	var n := _rip([5497, 2094], 5497)
	_check("rip.off_bomb", not n.ids.has(5494) and not n.foe and n.a.skill_ids.has(5496), n.ids.keys())
	var m := _rip([5496, 5494], 5496)
	_check("rip.off_repair", not m.ids.has(2094) and not m.heal, m.ids.keys())


func _rip_fault() -> void:
	var off := _rip([2094], 2094)
	var base := _six(off.a)
	_check("rip.fault_never_off", off.lg.actors.all(func(m): return not m.state_ids.has(962)))
	var on := _rip([2094, 5498], 2094)
	var a: XActor = on.a
	var six := _six(a)
	if a.state_ids.has(962):
		a.remove_state(962)
		six = _six(a)
	_check("rip.atk_mat", absf(six[0] / base[0] - 0.9) < 0.005 and absf(six[2] / base[2] - 0.9) < 0.005 and six[1] == base[1], [base, six])
	# 20%：治疗 60 次，每次全队各掷一次；数在 10%～30% 之间
	var lg: XBattleLogic = on.lg
	var got := 0
	var tries := 0
	for i in 60:
		for m in lg.actors:
			m.remove_state(962)
			m.hp = floorf(m.mhp * 0.5)
		a.mp = a.mmp
		lg.act(a, XDB.rec("Skills", 2094), a)
		tries += lg.actors.size()
		got += lg.actors.filter(func(m): return m.state_ids.has(962)).size()
	_check("rip.fault_rate", got > tries * 0.1 and got < tries * 0.3, [got, tries])
	var mate: XActor = lg.actors.filter(func(m): return m != a)[0]
	mate.remove_state(962)
	var before := _six(mate)
	var hp := [mate.mhp, mate.mmp]
	mate.add_state(962)
	_check("rip.fault_six", _ratio(before, _six(mate), 0.95) and hp == [mate.mhp, mate.mmp], [before, _six(mate)])
	lg.end_turn()
	_check("rip.fault_one_turn", not mate.state_ids.has(962) and _six(mate) == before, mate.state_ids)


func _saint() -> void:
	for id in [117, 127, 128]:
		var s := _state(id)
		var a := s.actor(id)
		_dress(s, a, "")
		var vals := []
		for know in [false, true]:
			if know:
				a.learn_skill(5777)
			else:
				a.forget_skill(5777)
			a.refresh_passive()
			var lg := _fight(s, 93, 2)
			vals.append([range(8).map(func(i): return a.param(i)), a.state_ids.has(1556)])
			lg.end_battle(0)
		_check("saint.same_%d" % id, vals[0] == vals[1] and not vals[1][1], vals)
		_check("saint.card_%d" % id, _card(5777).contains("原效果已移除") and not _card(5777).contains("1000") and not _card(5777).contains("再动"), _card(5777))


func _cards927() -> void:
	XState.current = _state(108)
	var dom := _card(5682)
	_check("card.5682", not dom.contains("{") and dom.contains("六维 +5%") and dom.contains("当前魔法超 50% 时 +10%") and dom.contains("不叠加") and not dom.contains("等级*1%"), dom)
	for id in [5694, 5698]:
		_check("card.%d" % id, _card(id).contains("当前魔法高于 50% 时「魔法领域」已是 +10%"), _card(id))
	for r in [[5688, "魔法领域"], [5693, "穹极"], [5695, "魔法领域"], [5701, "魔法领域"]]:
		var c := _card(r[0])
		_check("card.%d" % r[0], c.contains("已并入「%s」" % r[1]) and not c.contains("1阶") and not c.contains("刷新领域"), c)
	_check("card.5702", _card(5702).contains("×1.2") and _card(5702).contains("各 1 个减益") and not _card(5702).contains("100%"), _card(5702))
	XState.current = _state(56)
	var rip := _card(5498)
	_check("card.5498", rip.contains("六维 −5%") and rip.contains("20% 概率") and rip.contains("−10%") and not rip.contains("300"), rip)


func _xiyou927() -> void:
	XState.current = null
	var s := XState.new_game(0, 108, [1])
	XState.current = s
	_check("xiyou.rows", str(XDB.rec("Skills", 5777).note).contains("再动+1") and str(XDB.rec("Skills", 5498).note).contains("-300") and str(XDB.rec("Skills", 5702).note).contains("100%") and str(XDB.rec("States", 962).note).contains("-300") and (XDB.rec("States", 962).traits as Array).is_empty())
	var lg := XBattleLogic.new()
	lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(7)))
	var a := s.actor(108)
	a.learn_skill(5682)
	a.mp = a.mmp
	a.add_state(10818)
	var had := a.state_ids.duplicate()
	XNanoha.turn_begin(lg)
	_check("xiyou.turn_begin", a.state_ids == had, a.state_ids)
