extends Node
## T1020：启封附加状态、能力下降几率里的幸运（XTianqiCombat.debuff_luck）专项。
## 一、标准幸运取表、倍数公式和上下限。二、守门：1～33 层每个守层者，写「必定」的减益（状态、能力下降、普攻附带）没免疫就必须挂上，写 50% 的在 37.5%～62.5% 之间。
## 三、敌人对我方：抗性 0／50%／100%，必中的招也吃。四、我方打首领：抗性、免疫照旧，普攻附带同一条；自己先掷过几率的（心魔战颤）看幸运。五、友方、自身不看幸运。六、关开关、西游档照原式。

class FixStream extends XRandomStream:
	var roll := 0.99
	func next_float(_reason: String, _event_key := "") -> float:
		draws += 1
		return roll
	func next_uint(_reason: String, _event_key := "") -> int:
		draws += 1
		return 0
	func next_index_mod(_n: int, _reason: String, _event_key := "") -> int:
		draws += 1
		return 0
	func next_int_inclusive(lo: int, _hi: int, _reason: String, _event_key := "") -> int:
		draws += 1
		return lo

const POISON := 4  # 中毒：不是控制，进减益抵抗
const HIGH := 0.9999999

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _logic(troop: int, tianqi := true) -> XBattleLogic:
	var w := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var lineup := [w[0], w[1], w[2], w[3], w[5]]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	for id in lineup:
		s.actor(id).recover_all()
	var lg := XBattleLogic.new()
	lg.setup(troop, s)
	return lg


func _roll(lg: XBattleLogic, roll: float) -> void:
	var fs := FixStream.new()
	fs.domain = "rule"
	fs.roll = roll
	lg.random.rule = fs


## 效果 21：挂得上吗
func _state(lg: XBattleLogic, u: XBattler, t: XBattler, id: int, v1: float, roll: float, hit := 1, sid := -1) -> bool:
	if t.state_ids.has(id):
		t.remove_state(id)
	_roll(lg, roll)
	lg._apply_effect(u, t, {"code": 21, "dataId": id if sid < 0 else sid, "value1": v1, "value2": 0.0}, {"skill": {"id": 99999, "hitType": hit}, "added": []})
	var got := t.state_ids.has(id)
	if got:
		t.remove_state(id)
	return got


## 效果 32：降得下去吗
func _down(lg: XBattleLogic, u: XBattler, t: XBattler, pid: int, roll: float, certain := true) -> bool:
	t.buffs[pid] = 0
	_roll(lg, roll)
	var got := lg.add_debuff_effect(u, t, pid, 3, {}, certain) and t.buffs[pid] < 0
	t.buffs[pid] = 0
	return got


func _with_trait(b: XBattler, rec: Dictionary, code: int, id: int, value: float, body: Callable) -> void:
	var tr := {"code": code, "dataId": id, "value": value}
	rec.traits.append(tr)
	b.param_mark_dirty()
	body.call()
	rec.traits.erase(tr)
	b.param_mark_dirty()


func _luk(a: XActor, target: float) -> void:
	a.add_param(7, target - a.luk)
	a.param_mark_dirty()


func _run() -> void:
	XMessageBox.auto = true
	XTianqiJinran.ENABLED = false  # 器灵「吞咽」会吞掉开场头几次减益
	seed(20261231)
	_table()
	_floors()
	_foe_to_us()
	_same_side()
	_old()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _table() -> void:
	for p in [[0, 231.0], [1, 231.0], [5, 359.0], [18, 1361.0], [28, 2578.2], [30, 2995.0], [36, 2995.0]]:
		_check("std_%d" % p[0], is_equal_approx(XTianqiCombat.std_luck_at(p[0]), p[1]), XTianqiCombat.std_luck_at(p[0]))
	var lg := _logic(464)
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var std := XTianqiCombat.std_luck(lg)
	_check("std_floor28", is_equal_approx(std, 2578.2), std)
	for m in [1.0, 1.4, 0.6, 9.0, 0.0]:
		_luk(a, roundf(std * m))
		var d := clampf((a.luk - 2578.2) / 2578.2 * 0.25, -0.25, 0.25)
		_check("mult_%.1f" % m, absf(a.luk / std - m) < 0.1 * maxf(1.0, m) and is_equal_approx(lg._luk_rate(a, e), 1.0 + d) and is_equal_approx(lg._luk_rate(e, a), 1.0 - d), [a.luk, lg._luk_rate(a, e), lg._luk_rate(e, a)])
		_check("certain_%.1f" % m, lg._luk_rate(a, e, true) == 1.0 and lg._luk_rate(e, a, true) == 1.0)
	lg.end_battle()


# 守门：任何楼层写「必定」的减益对没免疫的首领必须挂上
func _floors() -> void:
	for f in XGuardianRework.TROOPS:
		var lg := _logic(int(XGuardianRework.TROOPS[f]))
		var a: XActor = lg.actors[0]
		for e in lg.enemies:
			if e.hidden or not XTianqiCombat.is_boss(e):
				continue
			var k := "f%d_%d_" % [f, e.enemy_id]
			var immune: bool = e.traits_set(XBattler.TRAIT_STATE_RESIST).has(POISON) or lg.state_rate(e, POISON) < 1.0
			_check(k + "state", immune or _state(lg, a, e, POISON, 1.0, HIGH), [lg.state_rate(e, POISON), e.luk])
			_check(k + "pct", immune or _state(lg, a, e, POISON, 0.5, 0.37) and not _state(lg, a, e, POISON, 0.5, 0.63))
			for pid in range(2, 8):
				_check(k + "down%d" % pid, e.debuff_rate(pid) < 1.0 or _down(lg, a, e, pid, HIGH), e.debuff_rate(pid))
		lg.end_battle()


func _foe_to_us() -> void:
	var lg := _logic(469)
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var base := lg.state_rate(a, POISON)
	_check("us_base_rate", base == 1.0, base)
	var rec := XDB.rec("Actors", a.actor_id)
	for hit in [0, 1, 2]:
		_check("us_r0_h%d" % hit, _state(lg, e, a, POISON, 1.0, HIGH, hit))
		_with_trait(a, rec, XBattler.TRAIT_STATE_RATE, POISON, 0.5, func():
			_check("us_r50_h%d" % hit, _state(lg, e, a, POISON, 1.0, 0.499, hit) and not _state(lg, e, a, POISON, 1.0, 0.501, hit), lg.state_rate(a, POISON)))
		_with_trait(a, rec, XBattler.TRAIT_STATE_RATE, POISON, 0.0, func():
			_check("us_r100_h%d" % hit, not _state(lg, e, a, POISON, 1.0, 0.0, hit)))
	# 写明几率：50% × 幸运倍数 × 抗性 50%
	_luk(a, roundf(XTianqiCombat.std_luck(lg) * 9.0))
	_with_trait(a, rec, XBattler.TRAIT_STATE_RATE, POISON, 0.5, func():
		_check("us_pct_lucky", _state(lg, e, a, POISON, 0.5, 0.187, 0) and not _state(lg, e, a, POISON, 0.5, 0.188, 0)))
	_with_trait(a, rec, XBattler.TRAIT_DEBUFF_RATE, 3, 0.5, func():
		_check("us_down_r50", _down(lg, e, a, 3, 0.499) and not _down(lg, e, a, 3, 0.501)))
	_with_trait(a, rec, XBattler.TRAIT_DEBUFF_RATE, 3, 0.0, func():
		_check("us_down_r100", not _down(lg, e, a, 3, 0.0)))
	# 自己先掷过几率的（心魔战颤）仍看幸运
	_check("us_down_pct", _down(lg, e, a, 3, 0.749, false) and not _down(lg, e, a, 3, 0.751, false))
	# 我方打首领：抗性 50%／100%、免疫、普攻附带
	var er := e.data()
	_with_trait(e, er, XBattler.TRAIT_STATE_RATE, POISON, 0.5, func():
		_check("foe_r50", _state(lg, a, e, POISON, 1.0, 0.499) and not _state(lg, a, e, POISON, 1.0, 0.501)))
	_with_trait(e, er, XBattler.TRAIT_STATE_RATE, POISON, 0.0, func():
		_check("foe_r100", not _state(lg, a, e, POISON, 1.0, 0.0)))
	_with_trait(e, er, XBattler.TRAIT_STATE_RESIST, POISON, 1.0, func():
		_check("foe_immune", not _state(lg, a, e, POISON, 1.0, 0.0)))
	_with_trait(a, rec, XBattler.TRAIT_ATTACK_STATE, POISON, 1.0, func():
		_check("attack_state_certain", _state(lg, a, e, POISON, 1.0, HIGH, 1, 0)))
	_with_trait(a, rec, XBattler.TRAIT_ATTACK_STATE, POISON, 0.4, func():
		_check("attack_state_pct", _state(lg, a, e, POISON, 1.0, 0.499, 1, 0) and not _state(lg, a, e, POISON, 1.0, 0.501, 1, 0)))  # 0.4 × 幸运顶格 1.25
	lg.end_battle()


# 友方、自身：不看幸运（朵莉亚「天籁」给幸运比她高的队友）
func _same_side() -> void:
	var lg := _logic(464)
	var a: XActor = lg.actors[0]
	var b: XActor = lg.actors[1]
	_luk(a, 100.0)
	_luk(b, 9000.0)
	_check("ally_high_luck", lg._luk_rate(a, b) == 1.0 and lg._luk_rate(b, a) == 1.0 and _state(lg, a, b, POISON, 1.0, HIGH, 2))
	_check("self", _state(lg, a, a, POISON, 1.0, HIGH, 2))
	XTianqiCombat.DEBUFF_LUCK = false
	_check("ally_old_rule_misses", not _state(lg, a, b, POISON, 1.0, 0.0, 2))
	XTianqiCombat.DEBUFF_LUCK = true
	lg.end_battle()


# 关开关、西游档：原式逐位一致，必中的招不看抗性
func _old() -> void:
	for tianqi in [true, false]:
		XTianqiCombat.DEBUFF_LUCK = not tianqi
		var k := "off_" if tianqi else "xiyou_"
		var lg := _logic(464, tianqi)
		var a: XActor = lg.actors[0]
		var e: XEnemy = lg.enemies[0]
		for c in [false, true]:
			_check(k + "formula_%s" % c, lg._luk_rate(a, e, c) == maxf(1.0 + (a.luk - e.luk) * 0.001, 0.0) and lg._luk_rate(e, a, c) == maxf(1.0 + (e.luk - a.luk) * 0.001, 0.0), [lg._luk_rate(a, e), lg._luk_rate(e, a)])
		_with_trait(a, XDB.rec("Actors", a.actor_id), XBattler.TRAIT_STATE_RATE, POISON, 0.0, func():
			_check(k + "sure_ignores_rate", _state(lg, e, a, POISON, 1.0, HIGH, 0)))
		lg.end_battle()
	XTianqiCombat.DEBUFF_LUCK = true
