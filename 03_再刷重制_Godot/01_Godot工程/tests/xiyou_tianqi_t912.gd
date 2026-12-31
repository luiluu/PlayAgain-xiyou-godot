extends "res://tests/xiyou_tianqi_attack_line.gd"
## T912：奈叶星煌 5694／5698、穹极 5691、凤霞·解放 5689 按设计稿改写（姿态二选一、不再挂原版计数器和旧领域）；爱莉代价 13%→5%。西游档照原版。

const OLD := [1763, 1771, 1772, 1775, 1781, 1782, 1783, 1784, 1785, 1786, 1792, 1793, 1794, 1795, 1796, 1797, 1798, 1799, 1800, 1801, 1802, 1803, 1804, 1805, 1806, 1807]


func _run() -> void:
	XMessageBox.auto = true
	for f in [_star, _phoenix, _clear, _free, _mean, _ai, _elysia, _leftovers, _hujie, _recover, _books, _locked, _no_domain, _fallen, _swap_sync, _bless, _dichen, _cards, _xiyou]:
		f.call()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(400)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _open(forget := []) -> Array:
	var s := _state(108)
	var a := s.actor(108)
	_dress(s, a, "")
	for id in [5682, 5689, 5691, 5694]:
		if not a.skill_ids.has(id):
			a.learn_skill(id)
	for id in forget + [5685, 5702]:  # 身经百战每次行动改双攻双抗，单独测；魔力强化（凤霞 ×1.2、穹极清队友）在 t927 测
		a.forget_skill(id)
	a.refresh_passive()
	var lg := _fight(s, 91, 2)
	a.mp = floorf(a.mmp * 0.4)  # T927 起魔法高于 50% 领域也是 +10%；这里量的是姿态本身，压到一半以下
	lg.start_turn()
	_flush(lg)
	return [s, a, lg]


func _flush(lg: XBattleLogic) -> void:
	for i in 6:
		lg.troop_events()
		if XBattleCommonEvent.reserved(lg) <= 0:
			return


func _cast(lg: XBattleLogic, a: XActor, id: int) -> void:
	lg.act(a, XDB.rec("Skills", id), a)
	_flush(lg)


static func _six(m) -> Array:
	return range(2, 8).map(func(i): return m.param(i))


## 每人六维都从 ×from 变成 ×to（取整和不吃百分比的那截，差 2 点或 0.4% 以内）
static func _ratio(p: Array, q: Array, k: float) -> bool:
	return range(6).all(func(i): return absf(q[i] - p[i] * k) <= maxf(2.0, p[i] * 0.004))


func _clean(lg: XBattleLogic) -> bool:
	return lg.actors.all(func(m): return not m.state_ids.any(func(x): return int(x) in OLD))


func _star() -> void:
	for id in [5694, 5698]:
		var p := _open([5699])
		var a: XActor = p[1]
		var lg: XBattleLogic = p[2]
		_check("star.domain_before_%d" % id, lg.actors.all(func(m): return m.state_ids.has(10818)), lg.actors.map(func(m): return m.state_ids))
		var before := lg.actors.map(_six)
		var hp := a.mhp
		var mp := lg.actors.map(func(m): return [m.mhp if m != a else 0.0, m.mmp])
		_cast(lg, a, id)
		_check("star.six_%d" % id, range(lg.actors.size()).all(func(i): return _ratio(before[i], _six(lg.actors[i]), 1.1 / 1.05)), [before, lg.actors.map(_six)])
		_check("star.cost_%d" % id, absf(a.mhp / hp - 0.7) < 0.001 and a.hp <= a.mhp, [hp, a.mhp])
		_check("star.nothing_else_%d" % id, _clean(lg) and mp == lg.actors.map(func(m): return [m.mhp if m != a else 0.0, m.mmp]), [mp, a.state_ids])
		_cast(lg, a, id)
		_check("star.no_stack_%d" % id, absf(a.mhp / hp - 0.7) < 0.001 and range(lg.actors.size()).all(func(i): return _ratio(before[i], _six(lg.actors[i]), 1.1 / 1.05)), a.state_ids)
		_check("star.cost_kept_%d" % id, not XSmartAI.harmful_state(1789) and not XTianqiRunewords.is_debuff_state(1789) and XTianqiSuits.cleanse_one_debuff(lg, a) == 0 and a.state_ids.has(1789))


func _phoenix() -> void:
	var p := _open([5699])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var hp := a.mhp
	var mp := a.mmp
	var six := _six(a)
	_cast(lg, a, 5689)
	var got := _six(a)
	_check("phoenix.mat", absf(got[2] - six[2] - mp * 0.1) <= 2.0 and a.mmp == mp and a.mhp == hp, [six, got, mp])
	got[2] = six[2]
	_check("phoenix.only_mat", got == six and _clean(lg), [six, got, a.state_ids])
	_cast(lg, a, 5694)
	_check("switch.to_star", a.state_ids.has(1776) and not a.state_ids.has(1769) and _ratio(six, _six(a), 1.1 / 1.05), [six, _six(a)])
	_cast(lg, a, 5689)
	_check("switch.to_phoenix", a.state_ids.has(1769) and not a.state_ids.has(1776) and not a.state_ids.has(1789) and a.mhp == hp, [hp, a.mhp, a.state_ids])
	_check("switch.domain_back", lg.actors.all(func(m): return m.state_ids.has(10818) and not m.state_ids.has(10882)), lg.actors.map(func(m): return m.state_ids))
	lg.end_battle(0)
	_check("phoenix.end", not a.state_ids.any(func(x): return int(x) in [1769, 1776, 1789, 10818, 10882]), a.state_ids)


func _clear() -> void:
	var p := _open([5699])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var before := lg.actors.map(func(m): return range(8).map(func(i): return m.param(i)))
	var mate: XActor = lg.actors.filter(func(m): return m != a)[0]
	mate.remove_state(10818)
	a.add_state(24)
	mate.add_state(24)
	_check("clear.setup", a.state_ids.has(24) and mate.state_ids.has(24))
	_cast(lg, a, 5691)
	_check("clear.self_only", not a.state_ids.has(24) and mate.state_ids.has(24), [a.state_ids, mate.state_ids])
	mate.remove_state(24)
	_check("clear.domain_back", mate.state_ids.has(10818) and before == lg.actors.map(func(m): return range(8).map(func(i): return m.param(i))), [before, lg.actors.map(func(m): return range(8).map(func(i): return m.param(i)))])
	_check("clear.no_old", _clean(lg) and not a.state_ids.has(1789), a.state_ids)
	_cast(lg, a, 5694)
	mate.remove_state(10882)
	lg.turn += 7
	_cast(lg, a, 5691)
	_check("clear.keeps_star", a.state_ids.has(1776) and mate.state_ids.has(10882) and not mate.state_ids.has(10818), [a.state_ids, mate.state_ids])


func _free() -> void:
	var p := _open()
	var a: XActor = p[1]
	if not a.skill_ids.has(5699):
		a.learn_skill(5699)
	a.refresh_passive()
	var hp := a.mhp
	_cast(p[2], a, 5694)
	_check("free.no_cost", a.state_ids.has(1776) and not a.state_ids.has(1789) and a.mhp == hp, [hp, a.mhp, a.state_ids])
	a.forget_skill(5699)
	a.refresh_passive()


func _mean() -> void:
	var p := _open()
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var six := _six(a)
	a.learn_skill(5685)
	a.refresh_passive()
	var got := _six(a)
	var want: float = (six[2] + six[3]) / 2.0
	_check("mean.both", six[2] > six[3] + 100.0 and absf(got[2] - want) <= 1.0 and absf(got[3] - want) <= 1.0, [six, got])
	_check("mean.others", [0, 1, 4, 5].all(func(i): return got[i] == six[i]), [six, got])
	lg = _fight(p[0], 91, 2)
	lg.start_turn()
	_flush(lg)
	var before := _six(a)
	_cast(lg, a, 5710)
	_check("mean.no_action_gain", _six(a) == before and not a.state_ids.has(1780) and _clean(lg), [before, _six(a), a.state_ids])
	_cast(lg, a, 5689)
	_check("mean.phoenix_full", absf(_six(a)[2] - before[2] - a.mmp * 0.1) <= 2.0 and _six(a)[3] == before[3], [before, _six(a), a.mmp])
	a.forget_skill(5685)
	a.refresh_passive()


func _ai() -> void:
	var p := _open()
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	_check("ai.may_open", not XNanoha.ai_skip(a, XDB.rec("Skills", 5694)) and not XNanoha.ai_skip(a, XDB.rec("Skills", 5689)))
	_cast(lg, a, 5689)
	_check("ai.no_flip", XNanoha.ai_skip(a, XDB.rec("Skills", 5694)) and XNanoha.ai_skip(a, XDB.rec("Skills", 5689)) and not XNanoha.ai_skip(a, XDB.rec("Skills", 5710)))


func _elysia() -> void:
	var s := _state(85)
	var a := s.actor(85)
	_dress(s, a, "")
	var lg := _fight(s, 91, 2)
	for m in lg.actors:
		m.recover_all()
	for i in a.equips.size():  # 自带的「水晶花」会把队友这份改扣她自己（T1028），这里量没戴的
		if a.equips[i] is Dictionary and int(a.equips[i].get("base", 0)) == 4515:
			a.equips[i] = null
	a.refresh_passive()
	a.hp = 1000.0
	var mates := lg.actors.filter(func(m): return m != a)
	var before := mates.map(func(m): return m.hp)
	lg.turn_end_battler(a, [])
	_check("elysia.5pct", range(mates.size()).all(func(i): return mates[i].hp == before[i] - 50.0), [before, mates.map(func(m): return m.hp)])
	a.hp = 10000.0
	for m in mates:
		m.hp = 100.0
	lg.turn_end_battler(a, [])
	_check("elysia.floor", mates.all(func(m): return m.hp == 1.0), mates.map(func(m): return m.hp))


## 结果扫描扫出来的同类漏写：动作序列里挂的原版状态，设计稿都没有。放完全队八项属性不变（瑞普学了模式融合是六维 +5%）
func _leftovers() -> void:
	for row in [[56, 2094, [], []], [56, 2094, [5495], []], [97, 7059, [7053], [1599]], [120, 5624, [], [1142]], [124, 6275, [], [1676, 1677, 1678]], [124, 6275, [6082], [1676, 1677, 1678]], [124, 6276, [], [1676, 1679]], [124, 6277, [], [1676]], [124, 6271, [], [1672]], [124, 6272, [], [1673]]]:
		var s := _state(int(row[0]))
		var a := s.actor(int(row[0]))
		_dress(s, a, "")
		for id in [row[1]] + row[2]:
			if not a.skill_ids.has(id):
				a.learn_skill(id)
		if (row[2] as Array).is_empty():
			a.forget_skill(5495)
		a.refresh_passive()
		var lg := _fight(s, 91, 2)
		lg.start_turn()
		_flush(lg)
		var tag := "%d%s" % [row[1], "".join((row[2] as Array).map(func(x): return "+%d" % x))]
		var six := lg.actors.map(_six)
		var hp := lg.actors.map(func(m): return [m.mhp, m.mmp])
		var rec := XDB.rec("Skills", int(row[1]))
		lg.act(a, rec, lg.enemies[0] if int(rec.scope) in [1, 2] else a)
		_flush(lg)
		var units: Array = lg.actors + lg.enemies
		_check("left.no_old_state_%s" % tag, not units.any(func(m): return m.state_ids.any(func(x): return int(x) in row[3])), units.map(func(m): return m.state_ids))
		_check("left.hp_same_%s" % tag, hp == lg.actors.map(func(m): return [m.mhp, m.mmp]), [hp, lg.actors.map(func(m): return [m.mhp, m.mmp])])
		if int(row[1]) == 7059:
			_check("left.six_%s" % tag, range(lg.actors.size()).all(func(i): return range(6).all(func(k): return absf(lg.actors[i].param(k + 2) - six[i][k] * (1.05 if k == 4 else 1.0)) <= maxf(2.0, six[i][k] * 0.002))), [six, lg.actors.map(_six)])
		else:
			var k := 1.05 if (row[2] as Array).has(5495) else 1.0
			_check("left.six_%s" % tag, range(lg.actors.size()).all(func(i): return _ratio(six[i], _six(lg.actors[i]), k)), [six, lg.actors.map(_six)])
			if k > 1.0:
				_check("left.956_turns", lg.actors.all(func(m): return m.state_ids.has(956)) and int(XDB.rec("States", 956).maxTurns) == 2 and not str(XDB.rec("States", 956).note).contains("passiveCrHarmRi"))


## 虎姐：公共事件 1619 不再给自己人挂 2027（双抗 −1000、生命 −30%）和 2032（全属性 +233、暴击 +50%）；敌方 2031 改六维 −5%
func _hujie() -> void:
	for id in [5928, 5935]:
		var s := _state(89)
		var a := s.actor(89)
		_dress(s, a, "")
		for x in [5928, 5935, 5934, 5938]:
			if not a.skill_ids.has(x):
				a.learn_skill(x)
		a.refresh_passive()
		var lg := _fight(s, 91, 2)
		lg.start_turn()
		_flush(lg)
		var six := lg.actors.map(_six)
		var hp := lg.actors.map(func(m): return m.mhp)
		var foe: Array = _six(lg.enemies[0])
		lg.act(a, XDB.rec("Skills", id), lg.enemies[0])
		_flush(lg)
		_check("hujie.team_%d" % id, hp == lg.actors.map(func(m): return m.mhp) and range(lg.actors.size()).all(func(i): return _ratio(six[i], _six(lg.actors[i]), 1.0)) and not lg.actors.any(func(m): return m.state_ids.has(2027) or m.state_ids.has(2032)), [hp, six, lg.actors.map(_six)])
		_check("hujie.foe_%d" % id, lg.enemies[0].state_ids.has(2031) and _ratio(foe, _six(lg.enemies[0]), 0.95), [foe, _six(lg.enemies[0]), lg.enemies[0].state_ids])


## 荒天弟 5996、艾琳 7452：开场真的回 20%／20%／20 TP，不再挂原版 294（生命、魔法上限 +10000）
func _recover() -> void:
	for row in [[83, 5996], [90, 7452]]:
		var got := []
		for learned in [true, false]:
			var s := _state(int(row[0]))
			var a := s.actor(int(row[0]))
			_dress(s, a, "")
			if learned and not a.skill_ids.has(row[1]):
				a.learn_skill(row[1])
			elif not learned:
				a.forget_skill(row[1])
			a.refresh_passive()
			var lg := _fight(s, 91, 2)
			a.hp = floorf(a.mhp * 0.5)
			a.mp = floorf(a.mmp * 0.3)
			a.tp = 0.0
			XTianqiSkills.start_turns([a], lg.enemies)
			got.append([a.hp / a.mhp, a.mp / a.mmp, a.tp, a.state_ids.has(294)])
		_check("recover.%d" % row[0], absf(got[0][0] - got[1][0] - 0.2) < 0.001 and absf(got[0][1] - got[1][1] - 0.2) < 0.001 and got[0][2] - got[1][2] == 20.0 and not got[0][3], got)


## 抽奖书：激励之歌 6507 六维 +5%、PUA 6620 六维 +10%（均 2 回合，爆伤去掉）
func _books() -> void:
	for row in [[6507, 994, 1.05], [6620, 993, 1.1]]:
		var s := _state(1)
		var a := s.actor(1)
		_dress(s, a, "")
		a.learn_skill(row[0])
		a.refresh_passive()
		var lg := _fight(s, 91, 2)
		lg.start_turn()
		_flush(lg)
		var six := lg.actors.map(_six)
		_cast(lg, a, row[0])
		var st := XDB.rec("States", int(row[1]))
		_check("book.six_%d" % row[0], lg.actors.all(func(m): return m.state_ids.has(int(row[1]))) and range(lg.actors.size()).all(func(i): return _ratio(six[i], _six(lg.actors[i]), row[2])), [six, lg.actors.map(_six)])
		_check("book.state_%d" % row[0], int(st.maxTurns) == 2 and int(st.minTurns) == 2 and not str(st.note).contains("passiveCrHarmRi") and str(st.note).contains("六维 +%d%%" % roundi((row[2] - 1.0) * 100.0)), st.note)
		_check("book.card_%d" % row[0], _card(row[0]).contains("六维 +%d%%，2 回合" % roundi((row[2] - 1.0) * 100.0)), _card(row[0]))


## 异化锁着的减益移不掉：穹极跳过它，别的照清，不卡死
func _locked() -> void:
	var p := _open([5699])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var keep = XAlienBattle._logic_ref
	XAlienBattle._store(lg).status = true
	XAlienBattle._logic_ref = weakref(lg)
	for order in [[24, 22], [22, 24]]:  # 锁着的排在前、排在后都要行
		a.set_meta("xalien_jail", {order[0]: true})
		for id in order:
			a.add_state(id)
		_check("lock.setup_%d" % order[0], a.state_ids.has(24) and a.state_ids.has(22), a.state_ids)
		_check("lock.skips_%d" % order[0], XTianqiSuits.cleanse_one_debuff(lg, a) == order[1] and a.state_ids.has(order[0]) and XTianqiSuits.cleanse_one_debuff(lg, a) == 0, a.state_ids)
		a.add_state(order[1])
		XNanoha.stance(lg, a, XDB.rec("Skills", 5691))
		_check("lock.stance_%d" % order[0], a.state_ids.has(order[0]) and not a.state_ids.has(order[1]), a.state_ids)
		a.remove_meta("xalien_jail")
		a.remove_state(order[0])
	XAlienBattle._store(lg).status = false
	XAlienBattle._logic_ref = keep


## 没学魔法领域 5682：开星煌不白得六维 +10%
func _no_domain() -> void:
	var p := _open([5699, 5682])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var six := lg.actors.map(_six)
	_cast(lg, a, 5694)
	_check("nodomain.star", a.state_ids.has(1776) and six == lg.actors.map(_six) and not lg.actors.any(func(m): return m.state_ids.has(10818) or m.state_ids.has(10882)), [six, lg.actors.map(_six)])
	a.learn_skill(5682)
	a.refresh_passive()


func _domain_of(m) -> Array:
	return m.state_ids.filter(func(x): return int(x) in [10818, 10882])


## 倒下的队友：姿态切换时身上的领域一样要换，复活后和全队一致；战斗结束都清掉
func _fallen() -> void:
	for row in [[5694, 5689, 10818], [5689, 5694, 10882]]:
		var p := _open([5699])
		var a: XActor = p[1]
		var lg: XBattleLogic = p[2]
		var mate: XActor = lg.actors.filter(func(m): return m != a)[0]
		_cast(lg, a, row[0])
		mate.hp = 0.0
		mate.add_state(1)
		_check("fallen.down_%d" % row[1], mate.is_dead() and _domain_of(mate).size() == 1, mate.state_ids)
		_cast(lg, a, row[1])
		mate.remove_state(1)
		_check("fallen.revived_%d" % row[1], mate.is_alive() and lg.actors.all(func(m): return _domain_of(m) == [row[2]]), lg.actors.map(func(m): return m.state_ids))
		# 倒下又没有领域的不补
		mate.remove_state(row[2])
		mate.hp = 0.0
		mate.add_state(1)
		_cast(lg, a, row[0])
		_check("fallen.no_gift_%d" % row[1], _domain_of(mate).is_empty(), mate.state_ids)
		mate.add_state(10882)
		# 奈叶自己倒下再起：姿态和领域还是同一套
		a.hp = 0.0
		a.add_state(1)
		a.remove_state(1)
		_check("fallen.self_%d" % row[1], (a.state_ids.has(1776) and not a.state_ids.has(1769) and _domain_of(a) == [10882]) if row[0] == 5694 else (a.state_ids.has(1769) and not a.state_ids.has(1776) and _domain_of(a) == [10818]), a.state_ids)
		a.hp = 0.0
		a.add_state(1)
		lg.end_battle(2)
		_check("fallen.end_%d" % row[1], p[0].members().all(func(m): return not m.state_ids.any(func(x): return int(x) in [1769, 1776, 1789, 10818, 10882])), p[0].members().map(func(m): return m.state_ids))
		for m in p[0].members():
			m.remove_state(1)


## 战斗中换人：换回来的队友不带旧领域；开着星煌的奈叶换下再换上，开战标签补挂的普通领域不和星煌叠
func _swap_sync() -> void:
	var s := _state(108)
	if s.helper() == null:
		var w: Array = XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not s.party.has(id))
		XTianqi._joining = true
		s.add_actor(int(w[0]))
		XTianqi._joining = false
		s.set_battle_slot(XTianqi.HELPER_SLOT, int(w[0]))
	var old_cap = XTianqi.HELPER_RULES
	XTianqi.HELPER_RULES = false  # 难度档的助力位名额另有专项，这里只看领域
	var p := _open([5699])
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var h := s.helper()
	var mate: XActor = lg.actors.filter(func(m): return m != a)[0]
	_check("swap.setup", h != null and not lg.actors.has(h), s.battle_slots)
	_cast(lg, a, 5694)
	_check("swap.out", lg.tianqi_swap(mate) == h and _domain_of(mate) == [10882] and _domain_of(h).is_empty(), [mate.state_ids, h.state_ids])
	_cast(lg, a, 5689)
	lg.tianqi_swap(h)
	_check("swap.mate_back", lg.actors.has(mate) and _domain_of(mate) == [10818], mate.state_ids)
	_cast(lg, a, 5694)
	var six := _six(a)
	var got := lg.tianqi_swap(a)
	_check("swap.nanoha_out", got == h and a.state_ids.has(1776), a.state_ids)
	if got != null:
		lg.tianqi_swap(h)
	_check("swap.nanoha_back", lg.actors.has(a) and lg.actors.all(func(m): return _domain_of(m) == [10882]) and _six(a) == six, lg.actors.map(func(m): return m.state_ids))
	lg.tianqi_swap(mate)
	lg.end_battle(0)
	_check("swap.end", s.members().all(func(m): return _domain_of(m).is_empty() and not m.state_ids.has(1776)), s.members().map(func(m): return m.state_ids))
	XTianqi.HELPER_RULES = old_cap


## 凤霞加的就是面板最大魔法的一成：人族（八项 +3%）不再放大它，鬼族（只加最大魔法）跟着面板涨
func _bless() -> void:
	var p := _open([5699])
	var s: XState = p[0]
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var races: Dictionary = XRace.state(s).actors
	for race in [2, 4]:
		races[str(XNanoha.ACTOR)] = {"race": race, "rank": 7}
		a.remove_state(1769)
		a.param_mark_dirty()
		a.param_refresh()
		var bare := float(a.param(4))
		_cast(lg, a, 5689)
		a.param_mark_dirty()
		a.param_refresh()
		_check("bless.%d" % race, absf(float(a.param(4)) - bare - floorf(a.mmp * 0.1)) <= 1.0 and a.mmp > 1000.0, [bare, a.param(4), a.mmp])
	races.erase(str(XNanoha.ACTOR))
	a.param_mark_dirty()
	a.param_refresh()


## 西西卡血轮眼 2014 是给自己的常驻加成，境支「涤尘」回合末不洗；普通减益照洗。反噬数和 5877 卡面一致
func _dichen() -> void:
	var s := _state(88)
	var a := s.actor(88)
	_dress(s, a, "")
	XZhenqi.data(a)[XTianqiBrandRealm.KEY] = {"1": "dichen"}
	if not a.skill_ids.has(5877):
		a.learn_skill(5877)
	a.refresh_passive()
	var lg := _fight(s, 91, 2)
	_check("dichen.setup", XTianqiBrandRealm.turn_end_cleanse_pct(a) > 0 and a.state_ids.has(2014), [XTianqiBrandRealm.turn_end_cleanse_pct(a), a.state_ids])
	var hp := a.mhp
	for i in 80:
		XTianqiBrandRealm.end_turn_cleanse(lg)
	_check("dichen.keeps_own", a.state_ids.has(2014) and a.mhp == hp, [hp, a.mhp, a.state_ids])
	a.add_state(24)
	for i in 80:
		XTianqiBrandRealm.end_turn_cleanse(lg)
	_check("dichen.still_works", not a.state_ids.has(24) and a.state_ids.has(2014), a.state_ids)
	var sp: Dictionary = XTianqiSkills.data().states.get("2014", {})
	var regen: Array = (XDB.rec("States", 2014).traits as Array).filter(func(t): return int(t.code) == 22).map(func(t): return float(t.value))
	_check("dichen.2014_row", str(sp.get("name", "")) == "血轮眼" and regen == [-0.4, -0.2] and _card(5877).contains("40%") and _card(5877).contains("20%"), [sp, regen])


func _card(id: int) -> String:
	return XHelpCard.plain("\n".join(XHelpCard.content(XDB.rec("Skills", id), "skill").map(func(r): return str(r[0]))))


func _cards() -> void:
	XState.current = _state(108)
	for id in [5694, 5698]:
		var c := _card(id)
		_check("card.%d" % id, c.contains("升至六维 +10%") and c.contains("互斥") and c.contains("最大生命 −30%") and not c.contains("双防") and not c.contains("80"), c)
	_check("card.5691", _card(5691).contains("净化自身减益") and _card(5691).contains("重新展开「魔法领域」") and not _card(5691).contains("属性加成"), _card(5691))
	_check("card.5689", _card(5689).contains("魔法攻击提高最大魔法的 10%") and not _card(5689).contains("70%"), _card(5689))
	_check("card.5685", _card(5685).contains("取两者的平均值") and not _card(5685).contains("50%"), _card(5685))
	_check("card.5687", _card(5687).contains("凤霞姿态") and not _card(5687).contains("一成"), _card(5687))
	XState.current = _state(89)
	_check("card.5934", not _card(5934).contains("易碎") and _card(5934).contains("狠活值"), _card(5934))
	_check("card.5938", _card(5938).contains("−5%") and not _card(5938).contains("233"), _card(5938))
	XState.current = _state(85)
	for id in [7305, 7326]:
		_check("card.%d" % id, _card(id).contains("当前生命的 5%（最低留 1 点）"), _card(id))


func _xiyou() -> void:
	XState.current = null
	var s := XState.new_game(0, 108, [1])
	XState.current = s
	var raw: Array = [XDB.rec("Skills", 5694), XDB.rec("Skills", 5691), XDB.rec("Skills", 5689)]
	_check("xiyou.skills", not XTianqi.active(s) and str(raw[0].note).contains("80%") and (raw[2].effects as Array).is_empty() and (raw[1].effects as Array).any(func(e): return int(e.dataId) == 1770), raw.map(func(r): return r.effects))
	_check("xiyou.states", float(XDB.rec("States", 1789).traits[0].value) == 0.2 and XDB.rec("States", 1776).has("effects") and str(XDB.rec("States", 1306).effects).contains("0.13"))
	_check("xiyou.leftovers", str(XDB.rec("Skills", 5624).yepSeq).contains("Add State 1142") and str(XDB.rec("Skills", 6275).yepSeq).contains("Add State 1677") and str(XDB.rec("States", 956).note).contains("+300") and str(XDB.rec("States", 2031).note).contains("-500") and XTianqiOldSkills.edit(1619, XDB.rec("CommonEvents", 1619).list).size() == XDB.rec("CommonEvents", 1619).list.size())
	var a := s.actor(108)
	a.state_ids.append(1769)
	a.learn_skill(5685)
	_check("xiyou.mean", XNanoha.param_mean(a, 4, 77.0) == 77.0 and str(XDB.rec("Skills", 5685).note).contains("StartPushState1780"))
	_check("xiyou.flat", XNanoha.param_flat(a, 4) == 0.0 and not XNanoha.ai_skip(a, raw[0]))
