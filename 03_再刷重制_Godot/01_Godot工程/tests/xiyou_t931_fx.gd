extends Node
## T931 启封深渊新武器：特效专项。全部走真实出手（lg.act／end_turn／start_turn），用固定底数的测试招。
## 第一节 184 图 7 条；第二节 223 图 7 条；第三节共用规则（不连锁、不给 TP、倒下与换武器清零、副手不生效、再次释放不算、西游档没有）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const W := preload("res://modes/xiyou/core/tianqi_abyss_weapons.gd")

var results: Array = []
var kit: Kit
var s: XState
var lg: XBattleLogic
var a: XActor
var b: XActor
var t: XEnemy
var t2: XEnemy
var _no := 0
var _troop := 0


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", str(detail).left(900))


func _run() -> void:
	XMessageBox.auto = true
	XTianqiJinran.ENABLED = false  # 器灵随击会混进直接命中里
	kit = Kit.new("xiyou_t931_fx")
	_first_strike()
	_mirror()
	_stalk()
	_rampart()
	_prayer()
	_iron_guard()
	_record()
	_stagger()
	_thunderfall()
	_skewer()
	_chain_blast()
	_last_rite()
	_no_return()
	_butterfly()
	_spent_only_if_landed()
	_common()
	_shielded()
	_ledger_entries()
	_attack_forms()
	_xiyou()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 场子 ----

## 新开一场：a 主手拿 id 这把，两名以上敌人，敌人血极厚、不反击不闪避，角色没有词条
func _arena(id: int, tianqi := true) -> void:
	if tianqi:
		s = Kit.new_game()
	else:
		s = XState.new()
		XState.current = s
		for i in XTier.ids(XTier.WEAK).filter(func(i): return not XImportedBalance.is_disabled_actor(i) and not XActorModules.IDS.has(i)).slice(0, 5):
			s.add_actor(int(i))
	s.map_id = 4
	for m in s.members():
		m.keep_unequippable = true
		m.change_level_mv(80)
		m.add_param(0, 10000000.0)
		m.add_param(1, 10000.0)
		m.recover_all()
	a = s.members()[0]
	b = s.members()[1]
	_put(a, 0, _make(id) if id > 0 else null)
	_put(a, 1, null)
	_battle()


func _battle() -> void:
	if _troop == 0:
		for i in range(2, 60):
			var probe := XBattleLogic.new()
			probe.setup(i, s)
			if probe.alive(probe.enemies).size() >= 3:
				_troop = i
				break
	_no += 1
	lg = XBattleLogic.new()
	lg.setup(_troop, s, XBattleRandom.create(XRandomStream.hex64(9310000 + _no)))
	for e in lg.enemies:
		e.horseman = {}
		e._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
		e.add_param(0, 1e11)
		e.param_mark_dirty()
		e.refresh_passive()
		e.param_refresh()
		e.recover_all()
	XAlienBattle.start(lg)
	lg.turn = 1
	t = lg.enemies[0]
	t2 = lg.enemies[1]
	for m in lg.actors:
		m.recover_all()


func _make(id: int) -> Dictionary:
	var it := XGear.create("weapon", id, s)
	s.register_gear(it)
	XTianqiAffixRoll.set_affixes(it, [])
	return it


func _put(who: XActor, slot: int, it) -> void:
	who.equips[slot] = it
	who.param_mark_dirty()
	who.refresh_passive()
	who.read_touch()


## 固定底数、必中、不浮动、不暴击
func _skill(id := 98931, type := 1, scope := 1, rep := 1) -> Dictionary:
	return {"id": id, "name": "T931_%d" % id, "scope": scope, "hitType": 0, "successRate": 100, "repeats": rep, "stypeId": 1, "mpCost": 0, "tpCost": 0, "tpGain": 0,
		"effects": [], "note": "", "meta": {}, "speed": 0, "occasion": 1, "animationId": 0, "requiredWtypeId1": 0, "requiredWtypeId2": 0,
		"damage": {"type": type, "elementId": 1, "critical": false, "variance": 0, "formula": "100000",
			"formulaProgram": {"version": 1, "status": "pure", "locals": ["value"], "source": {"sha256": "t931_%d" % id},
				"steps": [{"op": "set", "name": "value", "value": {"op": "literal", "value": 100000.0}}], "result": "value"}}}


func _turn() -> void:
	lg.turn += 1
	lg._acted.clear()


## 追加的几下：[目标, 数]
func _extra(logs: Array) -> Array:
	return logs.filter(func(x): return x is Dictionary and x.get("abyss_weapon", false)).map(func(x): return [x.target, float(x.hp)])


func _direct(logs: Array, who, target) -> Array:
	return logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and not x.get("abyss_weapon", false) and is_same(x.user, who) and is_same(x.target, target)).map(func(x): return float(x.hp))


func _sum(list: Array) -> float:
	return list.reduce(func(m, x): return m + x, 0.0)


## 追加恰好是：want 里每名目标 pct%，别的没有
func _is(logs: Array, who, want: Dictionary) -> bool:
	var ex := _extra(logs)
	if ex.size() != want.size():
		return false
	for target in want:
		var d := _sum(_direct(logs, who, target))
		if d <= 0.0 or not ex.any(func(x): return is_same(x[0], target) and x[1] == floorf(d * float(want[target]) / 100.0)):
			return false
	return true


func _why(logs: Array) -> Array:
	return logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) in ["hit", "skip", "regen"]).map(func(x): return [x.type, x.get("skill", {}).get("name", ""), x.get("hp", 0), x.get("missed", false), x.get("abyss_weapon", false), x.target.name() if x.has("target") and x.target.has_method("name") else ""])


func _hit(sk: Dictionary = {}, target = null, who = null) -> Array:
	return lg.act(who if who != null else a, sk if not sk.is_empty() else _skill(), target if target != null else t)


# ---- 第一节：184 图 ----

func _first_strike() -> void:
	_arena(8301)
	var l := _hit()
	check("first.fires", _is(l, a, {t: 15}), _why(l))
	l = _hit()
	check("first.once_a_turn", _is(l, a, {}), _why(l))
	_turn()
	l = _hit(_skill(98932, 1, 2))
	var all := {}
	for e in lg.alive(lg.enemies):
		all[e] = 15
	check("first.all_fresh_in_one_go", all.size() >= 2 and _is(l, a, all), _why(l))
	_turn()
	lg.act(t, null, null)  # 敌人先动过
	l = _hit()
	check("first.acted_none", _is(l, a, {}), _why(l))
	l = _hit(_skill(), t2)
	check("first.unused_kept", _is(l, a, {t2: 15}), _why(l))  # 上一下没触发，次数还在
	_turn()
	l = _hit(a.attack_skill())
	var tries := 0
	while _direct(l, a, t).all(func(x): return x == 0.0) and tries < 10:
		tries += 1
		l = _hit(a.attack_skill())
	check("first.attack_counts", _is(l, a, {t: 15}), _why(l))
	_turn()
	l = _hit(_skill(98933, 1, 1, 3))
	check("first.multi_hit_one_extra", _direct(l, a, t).size() == 3 and _is(l, a, {t: 15}), _why(l))


func _mirror() -> void:
	_arena(8302)
	var l := _hit()
	check("mirror.none_yet", _is(l, a, {}), _why(l))
	for n in [1, 2, 3, 4]:
		for i in n:
			_hit(_skill(98934), a, t)
		l = _hit()
		check("mirror.hits_%d" % n, _is(l, a, {t: mini(n * 6, 18)}), _why(l))
		l = _hit()
		check("mirror.cleared_%d" % n, _is(l, a, {}), _why(l))
	_hit(_skill(98935, 1, 1, 3), a, t)
	l = _hit()
	check("mirror.multi_hit_once", _is(l, a, {t: 6}), _why(l))
	var miss := _skill(98936)
	miss.successRate = 0
	_hit(miss, a, t)
	l = _hit()
	check("mirror.missed_none", _is(l, a, {}), _why(l))
	# 敌人反击不算直接命中
	XTianqiBreaker.act_begin(lg, a, _skill())
	W.act_begin(lg, a, _skill())
	lg._counter_attack(a, t)
	W.main_end(lg)
	W.act_end(lg, false, false)
	XTianqiBreaker.act_end(lg)
	check("mirror.counter_none", int(W._unit(W._st(lg), a).mirror) == 0)
	# 治疗不消耗；四骑士主技能打中也算
	var hm := {"id": 0, "name": "骑", "tianqi_horseman": "t", "animationId": 0, "damage": {"type": 1, "elementId": 0}}
	W.act_begin(lg, t, hm)
	lg.horseman_strike(t, a, hm, 100.0, false)
	W.main_end(lg)
	W.act_end(lg, true, false)
	_hit(_skill(98937, 3, 7), b)
	l = _hit()
	check("mirror.horseman_and_heal_keeps", _is(l, a, {t: 6}), _why(l))
	# 换武器、倒下清零
	_hit(_skill(98934), a, t)
	var it: Dictionary = a.equips[0]
	_put(a, 0, _make(8301))
	_hit(_skill(98938, 3, 7), b)
	_put(a, 0, it)
	l = _hit()
	check("mirror.swap_clears", _is(l, a, {}), _why(l))
	_hit(_skill(98934), a, t)
	lg.gain_hp(a, -a.hp)
	lg._die(a)
	a.recover_all()
	l = _hit()
	check("mirror.death_clears", a.is_alive() and _is(l, a, {}), _why(l))


func _stalk() -> void:
	_arena(8303)
	var l := _hit()
	check("stalk.first", _is(l, a, {t: 15}), _why(l))
	l = _hit()
	check("stalk.second_none", _is(l, a, {}), _why(l))
	_turn()
	_hit(_skill(98934), a, t)
	l = _hit()
	check("stalk.hurt_none", _is(l, a, {}), _why(l))
	_turn()
	l = _hit()
	check("stalk.next_turn_back", _is(l, a, {t: 15}), _why(l))
	_turn()
	lg.gain_hp(a, -100.0)  # 自己付的血不算
	l = _hit()
	check("stalk.self_paid_ok", _is(l, a, {t: 15}), _why(l))
	_turn()
	_hit(_skill(98937, 3, 7), b)
	l = _hit()
	check("stalk.heal_uses_first", _is(l, a, {}), _why(l))
	# 出手之后才挨的反击不倒扣；同回合下一次照样不是首次
	t.add_state(_state_of(6, 1.0))
	t.param_mark_dirty()
	_turn()
	var phys := _skill(98944)
	phys.hitType = 1
	var countered := 0
	for k in 20:
		_turn()
		var hp := a.hp
		l = _hit(phys)
		if a.hp < hp and _sum(_direct(l, a, t)) > 0.0:
			countered += 1
			check("stalk.counter_after_%d" % countered, _is(l, a, {t: 15}), _why(l))
			if countered >= 3:
				break
	check("stalk.counter_happened", countered >= 3, _why(l))


func _rampart() -> void:
	_arena(8304)
	for e in lg.enemies:
		e.add_param(3, 3000.0)
		e.add_param(5, 3000.0)
	var sk := _skill()
	var prev := func(item: Dictionary) -> float: return float(XDamage.preview_detail(item, a, t, {"tianqi_logic": lg}).value)
	var with: float = prev.call(sk)
	var l := _hit()
	var real := _sum(_direct(l, a, t))
	W.ENABLED = false
	var without: float = prev.call(sk)
	var real0 := _sum(_direct(_hit(), a, t))
	W.ENABLED = true
	check("rampart.pierce", with > without and real > real0 and real0 > 0.0, [with, without, real, real0])
	check("rampart.preview_same_as_real", is_equal_approx(with, real) and is_equal_approx(without, real0), [with, real, without, real0])
	var atk := a.attack_skill()
	var a1: float = prev.call(atk)
	W.ENABLED = false
	var a0: float = prev.call(atk)
	W.ENABLED = true
	check("rampart.attack_none", a1 == a0 and a1 > 0.0, [a1, a0])
	# 合计封顶 40%：参数放大到 60 和 40 一样
	var row: Dictionary = W.row(8304).effect
	row.def_ignore = 40
	var c40: float = prev.call(sk)
	row.def_ignore = 60
	var c60: float = prev.call(sk)
	row.def_ignore = 20
	check("rampart.cap_40", c40 > with and c40 == c60, [with, c40, c60])
	# 护盾：没打穿，扣 1.5 倍；普攻、别的武器 1 倍
	t.shield = real * 10.0
	var hp := t.hp
	_hit()
	check("rampart.shield_150", absf((real * 10.0 - t.shield) - real * 1.5) <= 1.0 and t.hp == hp, [real, real * 10.0 - t.shield])
	t.shield = real * 10.0
	_hit(_skill(98939, 1, 1, 2))
	check("rampart.shield_each_hit", absf((real * 10.0 - t.shield) - real * 3.0) <= 2.0, [real, real * 10.0 - t.shield])
	t.shield = 1e9
	var got := _sum(_direct(_hit(atk), a, t))
	check("rampart.shield_attack_100", absf((1e9 - t.shield) - got) <= 1.0 or got == 0.0, [got, 1e9 - t.shield])
	# 打穿：盾＝0.9 份伤害，1.5 倍下只用掉 0.6 份，余下 0.4 份照旧减半
	t.shield = real * 0.9
	hp = t.hp
	_hit()
	check("rampart.break_rest", t.shield == 0.0 and absf((hp - t.hp) - floorf(real * 0.4 * (1.0 - XShieldLedger.reduction()))) <= 2.0, [real, hp - t.hp])
	t.shield = 0.0


func _prayer() -> void:
	_arena(8305)
	var heal := _skill(98940, 3, 7)
	for m in lg.actors:
		m.hp = floorf(m.mhp * 0.2)
	var regen := func(l: Array) -> Array: return l.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "regen")
	for i in 2:
		check("prayer.not_yet_%d" % i, regen.call(_hit(heal, b)).is_empty())
	_hit()
	_hit(a.attack_skill())
	for m in lg.actors:
		m.hp = floorf(m.mhp * 0.2)
	var before: Array = lg.actors.map(func(m): return m.hp)
	var l := _hit(heal, b)
	var amount := -_sum(_direct(l, a, b))
	var want := floorf(amount * 0.3)
	var ok: bool = amount > 0.0 and regen.call(l).size() == lg.alive(lg.actors).size()
	for i in lg.actors.size():
		var m = lg.actors[i]
		ok = ok and m.hp - before[i] == want + (amount if is_same(m, b) else 0.0)
	check("prayer.third", ok, [amount, want, before, lg.actors.map(func(m): return m.hp)])
	check("prayer.reset", regen.call(_hit(heal, b)).is_empty())
	# 群疗按平均值；不合群的队友吃不到
	_hit(heal, b)
	for m in lg.actors:
		m.hp = floorf(m.mhp * 0.2)
	var c = lg.actors[2]
	_brand(c, 5501)
	check("prayer.no_group_fixture", XTianqiBrand.has_cost(c, "no_group", s), XTianqiBrand.value(c))
	l = _hit(_skill(98941, 3, 8))
	var each := []
	for m in lg.actors:
		each.append_array(_direct(l, a, m))
	var avg := floorf(-_sum(each) / float(each.size()) * 0.3)
	var rs: Array = regen.call(l)
	check("prayer.group_avg", each.size() >= 3 and rs.size() == lg.alive(lg.actors).size() - 1 and rs.all(func(x): return -float(x.hp) == avg), [each, avg, rs.map(func(x): return x.hp)])
	check("prayer.no_group_out", not rs.any(func(x): return is_same(x.target, c)))
	_brand(c, 0)


func _iron_guard() -> void:
	_arena(8306)
	var guard: Dictionary = XDB.rec("Skills", 2)
	var amt := func(m) -> float: return XShieldLedger.amount(m, "abyss.iron_guard")
	for m in lg.actors:
		m.hp = floorf(m.mhp * 0.9)
	a.hp = floorf(a.mhp * 0.1)
	b.hp = floorf(b.mhp * 0.3)
	_hit()
	check("guard.attack_none", lg.actors.all(func(m): return amt.call(m) == 0.0))
	_hit(guard, a)
	var want := floorf(floorf(a.mhp * 0.08) * (1.0 + b.shield_effect_bonus()))
	check("guard.lowest_mate", amt.call(b) == want and want > 0.0 and lg.actors.all(func(m): return is_same(m, b) or amt.call(m) == 0.0), lg.actors.map(amt))
	lg.end_turn()
	check("guard.second_turn_full", amt.call(b) == want, amt.call(b))
	lg.start_turn()
	var c = lg.actors[2]
	c.hp = floorf(c.mhp * 0.1)
	b.hp = b.mhp
	_hit(guard, a)
	check("guard.every_two_turns", amt.call(c) == 0.0 and lg.turn == 2, [amt.call(c), lg.turn])
	lg.end_turn()
	check("guard.expires", amt.call(b) == 0.0, amt.call(b))
	lg.start_turn()
	c.hp = floorf(c.mhp * 0.1)
	_brand(c, 5501)
	b.hp = floorf(b.mhp * 0.3)
	for m in lg.actors.slice(2):
		if not is_same(m, c):
			m.hp = m.mhp
	_hit(guard, a)
	check("guard.third_turn_skips_no_group", amt.call(c) == 0.0 and amt.call(b) > 0.0, lg.actors.map(amt))
	_brand(c, 0)
	_arena(8306)
	for m in lg.actors.slice(1):
		lg.gain_hp(m, -m.hp)
		lg._die(m)
	_hit(guard, a)
	check("guard.alone_none", lg.actors.all(func(m): return amt.call(m) == 0.0))
	b.recover_all()
	_hit(guard, a)
	check("guard.alone_not_used_up", amt.call(b) > 0.0)
	# 承伤 −5%：同一下打在身上少 5%
	_arena(8306)
	var l1 := _sum(_direct(_hit(_skill(98934), a, t), t, a))
	W.ENABLED = false  # 减伤是开战时取的，重开一场
	_battle()
	var l0 := _sum(_direct(_hit(_skill(98934), a, t), t, a))
	W.ENABLED = true
	check("guard.taken_95", l0 > 0.0 and absf(l1 / l0 - 0.95) < 0.001, [l1, l0])
	# 和词条减伤相乘以后一起封顶 25%（小A P2-3）：没到顶照乘，到顶停在 0.75，真挨打也是
	var dr := {"key": "damage_reduction", "tier": 4, "grade": "normal", "extra": {}}
	for n in [1, 10]:
		var it := _make(8306)
		var list := []
		for i in n:
			list.append(dr.duplicate(true))
		XTianqiAffixRoll.set_affixes(it, list)
		_put(a, 0, it)
		_battle()
		var got := float(XTianqiAffixBattle.personal(a).get("damage_reduction", 1.0))
		var l2 := _sum(_direct(_hit(_skill(98934), a, t), t, a))
		W.ENABLED = false
		var affix_only := float(XTianqiAffixBattle.fold(list).damage_reduction)
		W.ENABLED = true
		var want2 := maxf(0.75, affix_only * 0.95)
		check("guard.cap_25_%d" % n, (affix_only * 0.95 < 0.75) == (n == 10) and is_equal_approx(got, want2) and absf(l2 / l0 - want2) < 0.001, [got, want2, l2, l0])


func _record() -> void:
	_arena(8307)
	var l := _hit()
	check("record.none", _is(l, a, {}), _why(l))
	var down := func(n: int, scope := 1) -> Dictionary:
		var sk := _skill(98950 + n, 1, scope)
		for i in n:
			sk.effects.append({"code": 32, "dataId": 2 + i, "value1": 5.0, "value2": 0.0})
		return sk
	var lands := func(sk: Dictionary, target) -> Array:  # 掷中为止（每次先清掉），返回 [新中的种数, 记录]
		var n: int = sk.effects.size()
		for k in 30:
			for e in lg.enemies:
				e.buffs.fill(0)
			var out := _hit(sk, target)
			if W.debuff_kinds(lg, target).size() == n:
				return [n, out]
		return [0, []]
	for n in [1, 2, 3]:
		var r: Array = lands.call(down.call(n), t)
		check("record.new_%d" % n, int(r[0]) == n and _is(r[1], a, {t: mini(n * 8, 16)}), _why(r[1]))
	var sk1: Dictionary = down.call(1)
	t.buffs.fill(0)
	t.buffs[2] = -1
	l = _hit(sk1)
	check("record.old_kind_none", _is(l, a, {}), _why(l))
	_record_extra()
	_arena(8307)
	# 状态类：按状态号认一种
	t.buffs.fill(0)
	var sid := 0
	for i in range(2, 60):
		if W.debuff_kinds(lg, _with_state(i)).size() == 1:
			sid = i
			break
	var sk2 := _skill(98960)
	sk2.effects.append({"code": 21, "dataId": sid, "value1": 100.0, "value2": 0.0})
	t.state_ids.clear()
	l = _hit(sk2)
	check("record.state_kind", sid > 0 and t.state_ids.has(sid) and _is(l, a, {t: 8}), [sid, t.state_ids, _why(l)])
	# 群攻：每人各数各的
	for e in lg.enemies:
		e.buffs.fill(0)
	t2.buffs[2] = -1
	l = []
	var sk3: Dictionary = down.call(1, 2)
	for k in 30:
		t.buffs.fill(0)
		l = _hit(sk3)
		if int(t.buffs[2]) < 0:
			break
	check("record.per_target", _extra(l).any(func(x): return is_same(x[0], t)) and not _extra(l).any(func(x): return is_same(x[0], t2)), _why(l))


## 只认主段：再次释放挂上的不算（小A P1-1 的场景）；主段里夹着的派生、反击挂上的也不算
func _record_extra() -> void:
	var it := _make(8307)
	XTianqiAffixRoll.set_affixes(it, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}])
	_put(a, 0, it)
	_battle()
	var sk := _skill(98961)
	sk.effects.append({"code": 21, "dataId": 4, "value1": 0.3, "value2": 0.0})
	var only := 0
	var first := 0
	var bad := []
	for k in 400:
		t.state_ids.clear()
		var l := _hit(sk)
		var hs := l.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and not x.get("abyss_weapon", false) and is_same(x.user, a))
		var at := hs.map(func(x): return JSON.stringify(x.get("added", [])).contains("4"))
		var main: bool = not at.is_empty() and at[0]
		if main:
			first += 1
		elif at.has(true):
			only += 1
		if _extra(l).size() != (1 if main else 0):
			bad.append([at, _why(l)])
		if only >= 5 and first >= 5:
			break
	check("record.recast_not_counted", only >= 5 and first >= 5 and bad.is_empty(), [only, first, bad.slice(0, 2)])
	var sure := _skill(98962)
	sure.effects.append({"code": 21, "dataId": 4, "value1": 100.0, "value2": 0.0})
	for own in [false, true]:
		_arena(8307)
		t.state_ids.clear()
		var plain := _skill()
		W.act_begin(lg, a, plain)
		lg._exec_depth = 1
		W.note_exec(lg, a, plain)
		lg._exec_depth = 0
		W._st(lg).frames[-1].hits[t] = {"n": 1, "dmg": 1000.0, "fresh": true}
		if own:
			t.add_state(4)
		else:
			lg.apply(b, sure, t)  # 别人的一下，夹在 a 的主段里
		W.main_end(lg)
		var l := W.act_end(lg, true, false)
		check("record.nested_%s" % ("own" if own else "foreign"), t.state_ids.has(4) and _extra(l).size() == (1 if own else 0), _why(l))


func _brand(who: XActor, v: int) -> void:
	var r := 0
	while r < XTianqiBrand.last_realm() and XTianqiBrand.node_of(r) <= v:
		r += 1
	XZhenqi.data(who)
	who.zhenqi["brand"] = v
	who.zhenqi["brand_realm"] = r
	who.zhenqi["brand_carved"] = 1


func _with_state(id: int):
	t.state_ids.clear()
	t.state_ids.append(id)
	return t


# ---- 第二节：223 图 ----

func _stagger() -> void:
	_arena(8308)
	var fan := _skill(126)
	var xuan := _skill(282)
	var tian := _skill(6160)
	check("stagger.fixture", XTianqiSkillCategory.tier_of(a, 126) == "fanji" and XTianqiSkillCategory.tier_of(a, 282) == "xuanji" and XTianqiSkillCategory.tier_of(a, 6160) == "tianji")
	for step in [["first_none", fan, 0], ["same_none", fan, 0], ["fan_to_xuan", xuan, 12], ["same_none2", xuan, 0], ["xuan_to_tian", tian, 12], ["tian_to_fan", fan, 12]]:
		var l := _hit(step[1])
		check("stagger." + step[0], _is(l, a, {t: 12} if int(step[2]) > 0 else {}), _why(l))
	_hit(a.attack_skill())
	var l := _hit(fan)
	check("stagger.attack_keeps", _is(l, a, {}), _why(l))  # 普攻不重置也不换档
	_hit(a.attack_skill())
	l = _hit(xuan)
	check("stagger.attack_keeps_tier", _is(l, a, {t: 12}), _why(l))  # 普攻要是清了档，这里会当第一次、不触发
	_hit(fan)
	# 变招：按打出来的那一招算。凡技变成玄技 951，之后再放凡技算换档、放玄技不算
	var turned := _skill(126)
	turned.note = "<ChangeTo[0951]: Math.random() < 2>"
	l = _hit(turned)
	check("stagger.form_after_change", XTianqiSkillCategory.tier_of(a, 951) == "xuanji" and _is(l, a, {t: 12}), _why(l))
	l = _hit(xuan)
	check("stagger.form_same", _is(l, a, {}), _why(l))


func _thunderfall() -> void:
	_arena(8309)
	var foes := lg.alive(lg.enemies)
	for i in 2:
		check("thunder.not_yet_%d" % i, _is(_hit(), a, {}))
		_hit(a.attack_skill())  # 普攻不计
		_hit(_skill(98937, 3, 7), b)  # 治疗不计
	var l := _hit()
	var d := _sum(_direct(l, a, t))
	var ex := _extra(l)
	check("thunder.third_all", foes.size() >= 3 and ex.size() == foes.size() and foes.all(func(e): return ex.any(func(x): return is_same(x[0], e) and x[1] == floorf(d * 0.25))), _why(l))
	check("thunder.reset", _is(_hit(), a, {}))
	_hit()
	t2.add_param(3, 3000.0)  # 两人防御不同：各按自己受的伤害算
	t2.param_mark_dirty()
	t2.param_refresh()
	l = _hit(_skill(98932, 1, 2))
	var all := {}
	for e in foes:
		all[e] = 25
	check("thunder.aoe_own_damage", _sum(_direct(l, a, t2)) < _sum(_direct(l, a, t)) and _is(l, a, all), _why(l))
	_hit()
	_hit()
	var miss := _skill(98936)
	miss.successRate = 0
	l = _hit(miss)
	check("thunder.all_missed_none", _is(l, a, {}), _why(l))
	check("thunder.all_missed_reset", _is(_hit(), a, {}) and _is(_hit(), a, {}) and _extra(_hit()).size() == foes.size())


func _skewer() -> void:
	_arena(8310)
	var foes := lg.alive(lg.enemies)
	var l := _hit()
	var ex := _extra(l)
	var d := _sum(_direct(l, a, t))
	check("skewer.next", ex.size() == 1 and is_same(ex[0][0], foes[1]) and ex[0][1] == floorf(d * 0.3), _why(l))
	l = _hit(_skill(), foes[-1])
	ex = _extra(l)
	check("skewer.wraps", ex.size() == 1 and is_same(ex[0][0], foes[0]), _why(l))
	check("skewer.aoe_none", _is(_hit(_skill(98932, 1, 2)), a, {}))
	l = _hit(a.attack_skill())
	check("skewer.attack_none", _is(l, a, {}), _why(l))
	lg.gain_hp(foes[1], -foes[1].hp)
	lg._die(foes[1])
	l = _hit()
	ex = _extra(l)
	check("skewer.skips_dead", ex.size() == 1 and is_same(ex[0][0], foes[2]), _why(l))
	for e in foes.slice(1):
		if e.is_alive():
			lg.gain_hp(e, -e.hp)
			lg._die(e)
	l = _hit()
	check("skewer.solo", _is(l, a, {t: 9}), _why(l))


func _chain_blast() -> void:
	_arena(8311)
	check("chain.two_none", _is(_hit(_skill(98933, 1, 1, 2)), a, {}))
	var l := _hit(_skill(98933, 1, 1, 3))
	check("chain.three", _is(l, a, {t: 10}), _why(l))
	l = _hit(_skill(98933, 1, 1, 5))
	check("chain.five_once", _is(l, a, {t: 10}), _why(l))
	l = _hit(_skill(98942, 1, 2, 2))
	check("chain.aoe_two_each_none", _direct(l, a, t).size() == 2 and _is(l, a, {}), _why(l))  # 段数按人算，不按合计


func _last_rite() -> void:
	_arena(8312)
	var l := _hit()
	check("rite.mates_waiting", _is(l, a, {}), _why(l))
	for m in lg.actors.slice(1):
		lg._acted[m] = 1
	lg._acted.erase(lg.actors[-1])
	check("rite.one_waiting", _is(_hit(), a, {}))
	var guard: Dictionary = XDB.rec("Skills", 2)
	lg.act(lg.actors[-1], guard, lg.actors[-1])
	l = _hit()
	check("rite.all_acted", _is(l, a, {t: 15}), _why(l))
	check("rite.once_a_turn", _is(_hit(), a, {}))
	_turn()
	for m in lg.actors.slice(1):
		lg._acted[m] = 1
	lg._acted.erase(b)
	lg.gain_hp(b, -b.hp)
	lg._die(b)
	l = _hit(a.attack_skill())
	for k in 10:
		if not _direct(l, a, t).all(func(x): return x == 0.0):
			break
		l = _hit(a.attack_skill())
	check("rite.dead_ignored_and_attack", _is(l, a, {t: 15}), _why(l))
	_turn()
	for m in lg.actors.slice(1):
		if m.is_alive():
			lg.gain_hp(m, -m.hp)
			lg._die(m)
	check("rite.alone_none", _is(_hit(), a, {}))


func _no_return() -> void:
	_arena(8313)
	var one := _skill(126)
	var two := _skill(282)
	for step in [["first", one, 0], ["second", one, 6], ["third", one, 12], ["fourth_capped", one, 12], ["switch", two, 0], ["switch_second", two, 6]]:
		var l := _hit(step[1])
		check("noreturn." + step[0], _is(l, a, {t: int(step[2])} if int(step[2]) > 0 else {}), _why(l))
	_hit(XDB.rec("Skills", 2), a)
	check("noreturn.guard_keeps", _is(_hit(two), a, {t: 12}))
	_hit(a.attack_skill())
	check("noreturn.attack_resets", _is(_hit(two), a, {}))
	_hit(_skill(98937, 3, 7), b)
	check("noreturn.heal_resets", _is(_hit(two), a, {}))
	# 变招：按选的那一招连续
	var turned := _skill(126)
	turned.note = "<ChangeTo[0951]: Math.random() < 2>"
	_hit(turned)
	var l := _hit(one)
	check("noreturn.form_counts_chosen", _is(l, a, {t: 6}), _why(l))


func _butterfly() -> void:
	_arena(8314)
	var fx: Dictionary = W.row(8314).effect
	var un: Dictionary = W._unit(W._st(lg), a)
	var hits := 0
	var worst := 0
	var run := 0
	var bad := []
	for k in 80:
		var l := _hit()
		if _extra(l).is_empty():
			run += 1
			worst = maxi(worst, run)
		else:
			run = 0
			hits += 1
			if not _is(l, a, {t: 20}):
				bad.append(_why(l))
		if int(un.misses) != run:
			bad.append([k, un.misses, run])
	check("butterfly.pity", bad.is_empty() and worst in [2, 3] and hits > 20 and hits < 80, [hits, worst, bad.slice(0, 2)])
	un.misses = 3
	check("butterfly.fourth_sure", _is(_hit(), a, {t: 20}) and int(un.misses) == 0)
	var miss := _skill(98936)
	miss.successRate = 0
	_hit(miss)
	check("butterfly.missed_not_counted", int(un.misses) == 0)
	fx.chance = 100
	var l := _hit(_skill(98943, 1, 2, 3))
	var all := {}
	for e in lg.alive(lg.enemies):
		all[e] = 20
	check("butterfly.one_roll_all_targets", _is(l, a, all), _why(l))
	fx.chance = 0
	fx.step = 0
	check("butterfly.zero_never", _is(_hit(), a, {}))
	fx.chance = 25
	fx.step = 25


## 主段把目标打死、追加没处可打：次数、层数、几率都留着，下一招照样触发；群体技里还有活着的就照常打、照常用掉
func _spent_only_if_landed() -> void:
	for row in [[8301, 15, "first", "used_turn"], [8302, 6, "mirror", "mirror"], [8312, 15, "rite", "used_turn"], [8314, 20, "butterfly", "misses"]]:
		for aoe in [false, true]:
			_arena(row[0])
			var un: Dictionary = W._unit(W._st(lg), a)
			match row[2]:
				"mirror":
					_hit(_skill(98934), a, t)
				"rite":
					for m in lg.actors.slice(1):
						lg._acted[m] = 1
				"butterfly":
					un.misses = 3  # 这一下必中；基础几率临时改 0，重置了下一招就一定不中，不靠运气
					W.row(8314).effect.chance = 0
					W.row(8314).effect.step = 40
			var was := int(un[row[3]])
			t.hp = 1.0
			if aoe:
				var l := _hit(_skill(98932, 1, 2))
				var want := {}
				for e in lg.alive(lg.enemies):
					want[e] = row[1]
				check(row[2] + ".aoe_lands_on_living", t.is_dead() and not want.is_empty() and _is(l, a, want) and int(un[row[3]]) == (lg.turn if row[3] == "used_turn" else 0), [un[row[3]], _why(l)])
				check(row[2] + ".aoe_spent", _is(_hit(_skill(), t2), a, {}) if row[2] != "butterfly" else int(un.misses) == 0)
			else:
				var l := _hit()
				check(row[2] + ".kill_not_spent", t.is_dead() and _extra(l).is_empty() and int(un[row[3]]) == was, [was, un[row[3]], _why(l)])
				l = _hit(_skill(), t2)
				check(row[2] + ".kill_next_fires", _is(l, a, {t2: row[1]}), _why(l))
	W.row(8314).effect.chance = 25
	W.row(8314).effect.step = 25


# ---- 第三节：共用规则 ----

func _common() -> void:
	# 同种子开关对照：直接伤害、行动者的 TP、随机数都不变，敌人多掉的正好是追加
	var seen := []
	for on in [true, false]:
		W.ENABLED = on
		_no = 500
		_arena(8301)
		a.tp = 0.0
		var hp := t.hp
		var l := _hit(a.attack_skill())
		_hit(_skill())
		seen.append([_direct(l, a, t), a.tp, hp - t.hp, _sum(_extra(l).map(func(x): return x[1])), lg._float("t931_probe")])
	W.ENABLED = true
	check("common.no_tp_no_rng", seen[0][0] == seen[1][0] and seen[0][1] == seen[1][1] and seen[0][4] == seen[1][4], seen)
	check("common.extra_is_all", seen[0][3] > 0.0 and seen[1][3] == 0.0 and seen[0][2] - seen[1][2] == seen[0][3], seen)
	# 追加的那一下自己也先扣目标的护盾
	_arena(8310)
	t2.shield = 1e9
	var hp1 := t2.hp
	var d := _sum(_direct(_hit(), a, t))
	check("common.extra_hits_shield", d > 0.0 and t2.hp == hp1 and 1e9 - t2.shield == floorf(d * 0.3), [d, 1e9 - t2.shield])
	# 三段里头一段被护盾挡掉，照样算命中 3 段，三段都按扣盾前算
	_arena(8311)
	var one := _sum(_direct(_hit(), a, t))
	t.shield = one
	var l1 := _hit(_skill(98933, 1, 1, 3))
	var ds1 := _direct(l1, a, t)
	check("common.shielded_seg_counts", ds1.size() == 3 and ds1[0] == 0.0 and _extra(l1).size() == 1 and _extra(l1)[0][1] == floorf(one * 3.0 * 0.1), _why(l1))
	t.shield = 0.0
	_arena(8301)
	# 副手那把不生效，主手那把照常
	_put(a, 0, null)
	_put(a, 1, _make(8301))
	_turn()
	check("common.offhand_none", _is(_hit(), a, {}))
	_put(a, 0, _make(8313))
	_turn()
	_hit()
	check("common.only_mainhand", _is(_hit(), a, {t: 6}))
	_put(a, 1, null)
	# 自己倒下就不追加
	_put(a, 0, _make(8301))
	_turn()
	var sk := _skill()
	W.act_begin(lg, a, sk)
	var f: Dictionary = W._st(lg).frames[-1]
	f.ran = true
	f.hits[t] = {"n": 1, "dmg": 1000.0, "fresh": true}
	a.hp = 0.0
	a.refresh_resources()
	check("common.dead_no_extra", a.is_dead() and W.act_end(lg, true, false).is_empty(), a.hp)
	a.recover_all()
	# 再次释放：重放那一次不算出手，也不吃特效
	var it := _make(8301)
	XTianqiAffixRoll.set_affixes(it, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}])
	_put(a, 0, it)
	_battle()
	var replayed := 0
	var bad := []
	for k in 60:
		_turn()
		var l := _hit()
		var ds := _direct(l, a, t)
		if ds.size() >= 2:
			replayed += 1
		var ex := _extra(l)
		if ex.size() != 1 or ex[0][1] != floorf(ds[0] * 0.15):
			bad.append(_why(l))
	check("common.recast_not_counted", replayed > 0 and bad.is_empty(), [replayed, bad.slice(0, 2)])
	it = _make(8309)
	XTianqiAffixRoll.set_affixes(it, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}])
	_put(a, 0, it)
	_battle()
	bad = []
	replayed = 0
	for k in 60:
		var l := _hit()
		if _direct(l, a, t).size() >= 2:
			replayed += 1
		if (not _extra(l).is_empty()) != (k % 3 == 2):
			bad.append([k, _why(l)])
	check("common.recast_no_stack", replayed > 0 and bad.is_empty(), [replayed, bad.slice(0, 2)])
	# 追加打倒：记倒下，目标不再吃第二下
	_arena(8301)
	var need := _sum(_direct(_hit(), a, t))
	_turn()
	t.hp = need + 10.0
	var l2 := _hit()
	check("common.extra_kills", t.is_dead() and _extra(l2).size() == 1 and not lg.alive(lg.enemies).has(t), _why(l2))
	lg.end_battle(0)
	check("common.finish_clears", not lg.has_meta(W.META))


## 往状态表尾加一条只带一项特性的测试状态，返回编号
func _state_of(xparam: int, value: float) -> int:
	var tab: Array = XDB.table("States")
	tab.append({"id": tab.size(), "name": "T931_%d" % xparam, "traits": [{"code": 22, "dataId": xparam, "value": value}],
		"note": "", "meta": {}, "iconIndex": 0, "restriction": 0, "autoRemovalTiming": 0, "removeAtBattleEnd": true})
	return tab.size() - 1


## 不带特效时这一下打 t 多少（固定底数，每次一样）
func _plain(sk := {}) -> float:
	W.ENABLED = false
	var d := _sum(_direct(_hit(sk), a, t))
	W.ENABLED = true
	return d


## 被护盾整段挡下也算打中：各条特效都按扣盾前的伤害追加，追加那一下照样扣盾
func _shielded() -> void:
	for row in [[8301, 15, "first"], [8302, 6, "mirror"], [8303, 15, "stalk"], [8308, 12, "stagger"], [8311, 10, "chain"], [8312, 15, "rite"], [8313, 6, "noreturn"], [8314, 20, "butterfly"]]:
		_arena(row[0])
		var sk := _skill(282) if row[2] == "stagger" else _skill()
		var d := _plain(sk)
		_turn()
		match row[2]:
			"mirror": _hit(_skill(98934), a, t)
			"stagger":
				_hit(_skill(126))
			"chain": sk = _skill(98933, 1, 1, 3)
			"rite":
				for m in lg.actors.slice(1):
					lg._acted[m] = 1
			"noreturn": _hit()
			"butterfly": W._unit(W._st(lg), a).misses = 3
		var n := 3.0 if row[2] == "chain" else 1.0
		t.shield = 1e12
		var hp := t.hp
		var l := _hit(sk)
		var used := 1e12 - t.shield
		check("shielded.%s" % row[2], d > 0.0 and t.hp == hp and _extra(l).size() == 1 and used == d * n + floorf(d * n * row[1] / 100.0), [d, used, _why(l)])
		if row[2] in ["first", "rite"]:  # 打在护盾上也算用掉：同回合再打一个没动过的，不再触发；下一回合又有
			t2.shield = 1e12
			l = _hit(_skill(), t2)
			check("shielded.%s_used_up" % row[2], _extra(l).is_empty() and 1e12 - t2.shield == d, _why(l))
			_turn()
			for m in lg.actors.slice(1):
				lg._acted[m] = 1
			check("shielded.%s_next_turn" % row[2], _extra(_hit(_skill(), t2)).size() == 1)
	# 挡了一半：按整下算，不按漏过来的那点血算
	_arena(8301)
	var d := _plain()
	_turn()
	t.shield = floorf(d / 2.0)
	var l := _hit()
	check("shielded.half", _extra(l).size() == 1 and _extra(l)[0][1] == floorf(d * 0.15) and _sum(_direct(l, a, t)) < d, _why(l))
	# 录罪：被挡下、异常照样挂上
	_arena(8307)
	d = _plain()
	t.shield = 1e12
	var sk := _skill(98960)
	sk.effects.append({"code": 21, "dataId": 4, "value1": 100.0, "value2": 0.0})
	t.state_ids.clear()
	l = _hit(sk)
	check("shielded.record", t.state_ids.has(4) and _extra(l).size() == 1 and 1e12 - t.shield == d + floorf(d * 0.08), [d, 1e12 - t.shield, _why(l)])
	# 贯阵：主目标被挡下，贯出去的照扣盾前算
	_arena(8310)
	d = _plain()
	t.shield = 1e12
	l = _hit()
	check("shielded.skewer", _extra(l).size() == 1 and is_same(_extra(l)[0][0], t2) and _extra(l)[0][1] == floorf(d * 0.3), _why(l))
	# 落雷第 3 次群攻（小A P2-1 的场景）：一个掉血、一个被挡下、一个没打中，三个都吃到追加
	_arena(8309)
	d = _plain()
	var t3: XEnemy = lg.enemies[2]
	var aoe := _skill(98932, 1, 2)
	# 必中类技能的命中底数极高，成功率一直压到算出来大约六成半，才掷得出「只有一个没打中」
	aoe.successRate = 100.0
	while aoe.successRate > 0.000001 and lg.item_hit(a, aoe, t3) > 0.7:
		aoe.successRate *= 0.9
	var ok := false
	for k in 200:
		W._unit(W._st(lg), a).casts = 2
		t2.shield = 1e12
		var hp3 := t3.hp
		l = _hit(aoe)
		var rows := l.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and not x.get("abyss_weapon", false))
		var missed: Array = rows.filter(func(x): return x.get("missed", false) or x.get("evaded", false)).map(func(x): return x.target)
		if not (missed.size() == 1 and is_same(missed[0], t3)):
			continue
		var add := floorf(d * 0.25)
		ok = _extra(l).any(func(x): return is_same(x[0], t) and x[1] == add) and 1e12 - t2.shield == d + add and hp3 - t3.hp == add
		break
	check("shielded.thunder_hit_blocked_missed", ok, [d, aoe.successRate, lg.item_hit(a, aoe, t3), 1e12 - t2.shield, _why(l)])
	# 只打中一个、还被挡下：全体照它扣盾前的数
	_arena(8309)
	d = _plain()
	W._unit(W._st(lg), a).casts = 2
	t.shield = 1e12
	l = _hit()
	check("shielded.thunder_single", _extra(l).size() == lg.alive(lg.enemies).size() and 1e12 - t.shield == d + floorf(d * 0.25) and _extra(l).filter(func(x): return not is_same(x[0], t)).all(func(x): return x[1] == floorf(d * 0.25)), _why(l))


## 副手戴一把破印兵器（不封副手的单手新武器才戴得上）
func _offhand(key: String) -> void:
	var it := XTianqiBreaker.make(key, "seal", s)
	s.register_gear(it)
	XTianqiAffixRoll.set_affixes(it, [])
	_put(a, 1, it)
	_battle()


## 开一个 a 的主段，里面跑 fn，返回这段时间记下的账 {目标: {n, dmg}}
func _book(fn: Callable, sk: Dictionary, depth := 1) -> Dictionary:
	W.act_begin(lg, a, sk)
	lg._exec_depth = 1
	W.note_exec(lg, a, sk)
	lg._direct_target = t
	lg._exec_depth = depth
	fn.call()
	lg._exec_depth = 0
	lg._direct_target = null
	W.main_end(lg)
	return W._st(lg).frames.pop_back().hits


## 记账入口逐个过：哪些算进「这次出手打出的伤害」，哪些不算。敌人有护盾、没护盾各来一遍，两遍记的数要一样
func _ledger_entries() -> void:
	for sh in [0.0, 1e12]:
		var tag := "shield" if sh > 0.0 else "bare"
		_arena(8301)
		var d := _plain()
		_battle()
		var fill := func() -> void:
			for e in lg.enemies:
				e.shield = sh
		var lost := func(e) -> float: return (e.mhp - e.hp) if sh == 0.0 else (sh - e.shield)
		# 主段：记
		fill.call()
		var l := _hit()
		check("book.main_%s" % tag, _extra(l).size() == 1 and lost.call(t) == d + floorf(d * 0.15), [d, lost.call(t), _why(l)])
		# 多段：每段都记，合起来折一次
		_battle()
		fill.call()
		l = _hit(_skill(98933, 1, 1, 3))
		check("book.multi_%s" % tag, _extra(l).size() == 1 and lost.call(t) == d * 3.0 + floorf(d * 3.0 * 0.15), [d, lost.call(t), _why(l)])
		# 群体：每名目标记自己的
		_battle()
		fill.call()
		var each := []
		W.ENABLED = false
		_hit(_skill(98932, 1, 2))
		for e in lg.enemies:
			each.append(lost.call(e))
		W.ENABLED = true
		var alive_n := lg.enemies.size()
		_battle()
		fill.call()
		l = _hit(_skill(98932, 1, 2))
		var ok := _extra(l).size() == alive_n
		for i in alive_n:
			var e: XEnemy = lg.enemies[i]
			var own: float = each[i]
			ok = ok and own > 0.0 and lost.call(e) == own + floorf(own * 0.15)
		check("book.group_%s" % tag, ok, [each, _why(l)])
		# 溅射：不记。同一招带到别人身上的那一下、破印轰雷筒溅出去的都不算
		_battle()
		fill.call()
		var sk := _skill()
		var pair := func() -> void:
			lg.apply(a, sk, t)
			lg.apply(a, sk, t2)
		var book := _book(pair, sk)
		check("book.splash_same_skill_%s" % tag, book.size() == 1 and book.has(t) and book[t].n == 1 and book[t].dmg == d and lost.call(t2) > 0.0, book.values())
		_offhand("hongleitong")
		var runs := []
		for on in [false, true]:  # 主目标不给护盾：破印全被挡下时本来就不溅；溅到的那名照 sh 给
			W.ENABLED = on
			_battle()
			fill.call()
			t.shield = 0.0
			l = _hit()
			runs.append([t.mhp - t.hp, lg.enemies.slice(1).reduce(func(m, e): return m + lost.call(e), 0.0)])
		check("book.splash_breaker_%s" % tag, runs[0][1] > 0.0 and runs[1] == [runs[0][0] + floorf(runs[0][0] * 0.15), runs[0][1]], [runs, _why(l)])
		# 派生：不记。副手穿云弩的附伤夹在直接命中收尾之前（小A P1-2 的场景）
		_arena(8301)
		_offhand("chuanyunnu")
		a.shield = 100000.0
		fill.call()
		W.ENABLED = false
		_hit()
		var both: float = lost.call(t)
		W.ENABLED = true
		_battle()
		a.shield = 100000.0
		fill.call()
		l = _hit()
		check("book.derived_%s" % tag, both > d and _extra(l).size() == 1 and lost.call(t) == both + floorf(d * 0.15), [d, both, lost.call(t), _why(l)])
		# 主段伤害为 0、只有附伤：不触发，次数也不用掉
		_battle()
		a.shield = 100000.0
		fill.call()
		var zero := _skill(98971)
		zero.damage.formula = "0"
		zero.damage.formulaProgram.source.sha256 = "t931_zero"
		zero.damage.formulaProgram.steps[0].value.value = 0.0
		l = _hit(zero)
		check("book.derived_zero_main_%s" % tag, lost.call(t) > 0.0 and _extra(l).is_empty(), [lost.call(t), _why(l)])
		check("book.derived_zero_keeps_count_%s" % tag, _extra(_hit()).size() == 1)
		# 反击：不记。夹在自己主段里、拿同一招反击也不算
		_arena(8301)
		fill.call()
		book = _book(func(): lg._counter_attack(t, a, sk), sk)
		check("book.counter_%s" % tag, book.is_empty() and lost.call(t) > 0.0, [book.values(), lost.call(t)])
		# 再次释放：不记。真的再放出来那次，追加仍只按第一下折
		_arena(8301)
		XTianqiAffixRoll.set_affixes(a.equips[0], [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}])
		_battle()
		var seen := false
		for k in 200:
			fill.call()
			for e in lg.enemies:
				e.hp = e.mhp
			l = _hit()
			if _direct(l, a, t).size() == 2:
				seen = true
				check("book.recast_%s" % tag, _extra(l).size() == 1 and lost.call(t) == d * 2.0 + floorf(d * 0.15), [d, lost.call(t), _why(l)])
				break
			_turn()
		check("book.recast_seen_%s" % tag, seen)
		# 召唤：不记。启封里我方没有召唤物，唯一会「召唤」补一下的圣诞老人之影只有西游档能造；真有了也是另一个出手者，走下一行
		check("book.summon_none_in_tianqi_%s" % tag, XXmasGear.create(s, "armor", XXmas.ARMOR_SHADOW).is_empty())
		# 别人出手、自己的招里又放出一次同一招：都不算主段
		_arena(8301)
		book = _book(func(): lg.apply(b, sk, t), sk)
		check("book.other_user_%s" % tag, book.is_empty(), book.values())
		book = _book(func(): lg.apply(a, sk, t), sk, 2)
		check("book.nested_cast_%s" % tag, book.is_empty(), book.values())


## 选普攻、变招打出伤害技：按打出来的那一招算（小A P2-2 的场景）
func _attack_forms() -> void:
	var form := func() -> Dictionary:
		var sk: Dictionary = a.attack_skill().duplicate(true)
		sk.note = "<ChangeTo[0951]: Math.random() < 2>"
		return sk
	_arena(8308)
	_hit(_skill(126))
	var l := _hit(form.call())
	check("form.stagger", not _direct(l, a, t).is_empty() and _is(l, a, {t: 12}), _why(l))
	_arena(8309)
	_hit(form.call())
	_hit(form.call())
	l = _hit(form.call())
	check("form.thunder", _extra(l).size() == lg.alive(lg.enemies).size(), _why(l))
	_arena(8313)
	_hit(form.call())
	l = _hit(form.call())
	check("form.noreturn", _is(l, a, {t: 6}), _why(l))
	l = _hit(_skill(951))
	check("form.noreturn_same_skill", _extra(l).size() == 1, _why(l))
	_hit(a.attack_skill())
	check("form.plain_attack_still_resets", _is(_hit(_skill(951)), a, {}))


## 西游档：表外号认不出；就算把启封的武器塞到手上，也没有本场数据、没有追加，开关两边同种子逐项相同
func _xiyou() -> void:
	_arena(8301)
	var it: Dictionary = a.equips[0].duplicate(true)
	var seen := []
	for on in [true, false]:
		W.ENABLED = on
		_no = 900
		_arena(0, false)
		_put(a, 0, it.duplicate(true))
		check("xiyou.no_store_%s" % on, not lg.has_meta(W.META) and W.held(a).is_empty() and W.damage_taken_rate(a) == 1.0)
		t.shield = 50000.0
		var out := []
		for k in 12:
			var l := _hit(_skill() if k % 2 == 0 else a.attack_skill())
			l.append_array(_hit(_skill(98934), a, t))
			out.append([_why(l), t.hp, t.shield, a.hp, a.tp])
			_turn()
		out.append(lg._float("t931_probe"))
		seen.append(JSON.stringify(out))
	W.ENABLED = true
	check("xiyou.same_seed", seen[0] == seen[1] and not str(seen[0]).contains("先手"))
