extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
## T1027 专属法宝特效第一批 18 件（XTianqiRelicFx、tune.T1022）。每件：本人戴着生效、不戴不生效、别人穿不生效、关开关不生效；
## 另有首领、回响、换一场不残留、存读档、自动打一场、西游档原样、卡面。
## 只跑其中几件：-- --only=93,158

var WHO := {93: 4528, 98: 4526, 120: 4567, 81: 3638, 117: 4556, 129: 4568, 131: 4570, 162: 123,
	88: 1905, 92: 4518, 95: 4522, 100: 4559, 103: 4527, 107: 4571, 123: 4576, 158: 119, 159: 120, 164: 125}
const MODES := ["on", "bare", "other", "off"]  # 戴着、没戴、别人穿着、关开关
const Fx := preload("res://modes/xiyou/core/tianqi_relic_fx.gd")
const BOSS_TROOP := 8
const ECHO_FROM := [5506, 10137]   # 梦寻秘境、魂海刻度：带一点战技、魔法回响几率，掷骰由 Dice 定


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_t1027_relic_fx")
	seed(20261231)
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(",")).map(func(x): return int(x))
	XTianqiSkills.reload_table()
	for id in WHO:
		if only.is_empty() or only.has(id):
			call("_t%d" % id)
			_sw(true)
	if only.is_empty() or only.has(0):
		_cards()
		_fresh()
		_auto()
		_raw()
	if only.is_empty() or only.has(1):
		_echo()
	_sw(true)
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1027_relic_fx", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _sw(on: bool) -> void:
	XTianqiBase.TUNE_T1022 = on
	XTianqiSkills.reload_table()


func _wear(s: XState, a: XActor, base: int) -> void:
	s.gain_gear("armor", base, 1)
	var it = s.gear.filter(func(g): return str(g.kind) == "armor" and int(g.base) == base).back()
	var slot := a.equip_slots().find(int(XDB.rec("Armors", base).etypeId))
	a.equips[slot] = it
	s.gear.erase(it)
	a.refresh_passive()
	a.param_mark_dirty()


## 回响掷骰由这里定：echo 开着必中，关着必不中
class Dice extends XBattleLogic:
	static var echo := false
	static var crit := -1.0   # ≥0＝每一下的暴击率就是它（T1028）
	var seen := []   # 每一下打出去时，出手的人身上还挂着哪些加成
	func _apply(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
		if u is XActor:
			seen.append([int(skill.get("id", 0)), [Fx.ST_SUN, Fx.ST_CARE, Fx.ST_READ, Fx.ST_SAKURA].filter(func(x): return u.is_state_affected(x))])
		return super(u, skill, t)
	func item_cri(u: XBattler, skill: Dictionary, dt: XBattler) -> float:
		return super(u, skill, dt) if crit < 0.0 else crit
	func _float(reason: String) -> float:
		var v := super(reason)
		return (0.0 if echo else 1.0) if reason == "tianqi_affix_recast" else v


## 这个难度不让超强者（三笠、钟离…）上场；这里量的是法宝机制，直接把点名的人放到场上
func _logic(lineup: Array, learn := {}, troop := 2) -> XBattleLogic:
	var s: XState = super(lineup, learn, troop).state
	var lg := Dice.new()
	lg.setup(troop, s, XBattleRandom.create("0000000000000850"))
	for e in lg.enemies:
		e.add_param(0, 90000000.0)
		e.hp = 90000000.0
	lg.actors = lineup.map(func(id): return lg.state.actor(int(id)))
	return lg


func _strip(a: XActor) -> void:
	for i in a.equips.size():
		if a.equips[i] is Dictionary and str(a.equips[i].get("kind", "")) == "armor" and int(a.equips[i].get("base", 0)) == int(WHO.get(int(a.actor_id), -1)):
			a.equips[i] = null
	a.refresh_passive()
	a.param_mark_dirty()


## id 本人＋13（队友，别人穿时穿在他身上）
func _fight(id: int, mode: String, learn := [], troop := 2, more := []) -> XBattleLogic:
	_sw(mode != "off")
	var lg := _logic([id, 13] + more, {id: learn}, troop)
	_strip(lg.state.actor(id))  # 入队时自带本命法宝，先摘下
	if mode != "bare":
		_wear(lg.state, lg.state.actor(13 if mode == "other" else id), WHO[id])
	for a in lg.actors:
		a.add_param(0, 1000000.0)  # 首领一下就能打倒，血不够看不出后面几段
		a.recover_all()
		a.tp = 100.0
	for e in lg.enemies:
		e.measure_hp_mult = 1e6
		e.add_param(2, 20000.0)  # 新手怪一下只有 1 点，量不出倍率
	return lg


func _sk(id: int) -> Dictionary:
	return XDB.rec("Skills", id)


## 真出手一次，连同随后的公共事件
func _act(lg: XBattleLogic, u, sid: int, t = null) -> Array:
	if u is XActor:
		u.cooldowns.clear()
		u.mp = u.mmp
		u.tp = 100.0
	var logs := lg.act(u, _sk(sid), t)
	logs.append_array(lg.run_events(u))
	return logs


## 敌人的一招：普攻记录改范围、命中、段数；伤害大小靠敌人的物攻（_foe）
func _blow(scope := 1, hit := 1, times := 1) -> Dictionary:
	var k: Dictionary = _sk(1).duplicate(true)
	# 照原来的动作序列打（序列里挨打的人先不倒，收尾才倒，免死复活都按这个时序），多段＝多几次 ACTION EFFECT
	for part in k.yepSeq:
		var at: int = k.yepSeq[part].map(func(c): return str(c[0]).to_upper()).find("ACTION EFFECT")
		if at >= 0:
			for i in times - 1:
				k.yepSeq[part].insert(at, k.yepSeq[part][at].duplicate(true))
			break
	k.id = 9999
	k.scope = scope
	k.hitType = hit
	k.successRate = 100000
	k.repeats = 1
	k.damage.variance = 0
	k.damage.critical = false
	k.effects = []
	k.cooldown = 0
	return k


## big＝打得死人的一下
func _foe(lg: XBattleLogic, dmg: float, t, scope := 1, hit := 1, times := 1) -> Array:
	var e = lg.enemies[0]
	if dmg > 1e6:
		e.add_param(2, 1e9)
	var logs := lg.act(e, _blow(scope, hit, times), t)
	if dmg > 1e6:
		e.add_param(2, -1e9)
	return logs


## 四种穿法各跑一遍 f(lg) → 值，on 要满足 want(值, 没戴的值)，其余三种要和没戴的一样
func _four(name: String, id: int, learn: Array, f: Callable, want: Callable, troop := 2, more := []) -> void:
	var v := {}
	for m in MODES:
		v[m] = f.call(_fight(id, m, learn, troop, more))
	_check(name, want.call(v.on, v.bare) and v.other == v.bare and v.off == v.bare, v)


func _near(a: float, b: float, eps := 0.002) -> bool:
	return absf(a - b) <= maxf(1.5, absf(b) * eps)


## 某招对敌人的计算伤害（不掷骰）
func _dmg(lg: XBattleLogic, u, sid: int) -> float:
	var k := _sk(sid).duplicate(true)
	k.damage.variance = 0
	return float(lg._calculate_damage(u, k, lg.enemies[0], false).value)


func _ratio(lg: XBattleLogic, u, before: Array, sid: int) -> float:
	var base := _dmg(lg, u, sid)
	for b in before:
		_act(lg, u, b, lg.enemies[0])
	var got := _dmg(lg, u, sid)
	return snappedf(got / maxf(1.0, base), 0.001)


func _t93() -> void:
	for troop in [2, BOSS_TROOP]:
		_four("93_sun_water_%d" % troop, 93, [7097, 7115], func(lg): return _ratio(lg, lg.state.actor(93), [7097], 7115), func(a, b): return _near(a / b, 1.15), troop)
	_four("93_water_sun", 93, [7097, 7115], func(lg): return _ratio(lg, lg.state.actor(93), [7115], 7110), func(a, b): return _near(a / b, 1.15))
	_four("93_same_no", 93, [7097, 7098], func(lg): return _ratio(lg, lg.state.actor(93), [7097], 7098), func(a, b): return a == b)
	var lg := _fight(93, "on", [7097, 7115, 7100])
	var u := lg.state.actor(93)
	_act(lg, u, 7097, lg.enemies[0])
	_act(lg, u, 7100)
	_check("93_func_keeps", u.is_state_affected(Fx.ST_SUN) and not u.is_state_affected(Fx.ST_WATER), u.state_ids)
	_act(lg, u, 7115, lg.enemies[0])
	_check("93_swap", u.is_state_affected(Fx.ST_WATER) and not u.is_state_affected(Fx.ST_SUN), u.state_ids)


func _t98() -> void:
	var f := func(lg):
		var u = lg.state.actor(98)
		_act(lg, u, 7072)
		return [lg.item_cri(u, _sk(7074), lg.enemies[0]) >= 1.0, u.is_state_affected(Fx.ST_MOON)]
	_four("98_moon", 98, [7072, 7074], f, func(a, b): return a == [true, true] and b[1] == false)
	_four("98_moon_boss", 98, [7072, 7074], f, func(a, _b): return a[0], BOSS_TROOP)
	var lg := _fight(98, "on", [7072, 7074])
	var u := lg.state.actor(98)
	_act(lg, u, 7072)
	var logs := _act(lg, u, 7074, lg.enemies[0])
	var hits := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and int(x.skill.id) == 7074 and not x.missed)
	_check("98_used", not hits.is_empty() and hits.all(func(x): return x.critical) and not u.is_state_affected(Fx.ST_MOON), hits.size())


func _t120() -> void:
	for sid in Fx.HYDRO_HIT:
		_four("120_care_%d" % sid, 120, [5623, sid], func(lg): return _ratio(lg, lg.state.actor(120), [5623], sid), func(a, b): return _near(a / b, 1.15))
	_four("120_boss", 120, [5623, 5625], func(lg): return _ratio(lg, lg.state.actor(120), [5623], 5625), func(a, b): return _near(a / b, 1.15), BOSS_TROOP)
	var lg := _fight(120, "on", [5623, 5622])
	var u := lg.state.actor(120)
	_act(lg, u, 5623)
	_act(lg, u, 5622, lg.enemies[0])
	_check("120_used", not u.is_state_affected(Fx.ST_CARE), u.state_ids)


func _t81() -> void:
	for i in 4:  # 第 4 遍＝头一招对首领
		var sid: int = Fx.BLEED[i % 3]
		var troop := BOSS_TROOP if i == 3 else 2
		_four("81_shield_%d_%d" % [sid, troop], 81, [sid], func(lg):
			var t = lg.state.actor(13)
			var was: float = t.hp
			_act(lg, lg.state.actor(81), sid, t)
			return [was > t.hp, snappedf(t.shield / (was - t.hp), 0.001)], func(a, b): return a == [true, 0.5] and b == [true, 0.0], troop)
	var lg := _fight(81, "on", [4827])
	var t := lg.state.actor(13)
	t.hp = 5.0
	_act(lg, lg.state.actor(81), 4827, t)
	_check("81_floor", t.is_alive() and t.hp >= 1.0, t.hp)


func _t117() -> void:
	for i in 4:  # 第 4 遍＝头一招对首领
		var sid: int = Fx.DOMAINS[i % 3]
		var troop := BOSS_TROOP if i == 3 else 2
		_four("117_%d_%d" % [sid, troop], 117, [sid], func(lg):
			for a in lg.actors:
				a.tp = 0.0
			var u = lg.state.actor(117)
			u.mp = u.mmp
			lg.act(u, _sk(sid), null)
			return [lg.actors.map(func(a): return a.shield), lg.actors.map(func(a): return a.tp)],
			func(a, b): return a[0].all(func(x): return x > 0) and b[0].all(func(x): return x == 0) and range(a[1].size()).all(func(k): return a[1][k] > b[1][k]), troop)
	var lg := _fight(117, "on", [5781, 6257])
	var u := lg.state.actor(117)
	_act(lg, u, 6257)
	var once: float = u.shield
	_act(lg, u, 6259)
	_check("117_once_a_turn", u.shield == once and _near(once, floorf(u.mhp * 0.08), 0.01), [once, u.shield, u.mhp])
	# 长战斗里最多堆多厚：照真实冷却有得放就放、没人挨打
	lg = _fight(117, "on", Fx.DOMAINS)
	u = lg.state.actor(117)
	var casts := 0
	var peak := 0.0
	for i in 40:
		lg.start_turn()
		u.mp = u.mmp
		u.tp = 100.0
		for sid in Fx.DOMAINS:
			if int(u.cooldowns.get(sid, 0)) <= 0:
				lg.act(u, _sk(sid), null)
				casts += 1
				break
		peak = maxf(peak, lg.state.actor(13).shield / u.mhp)
		for a in lg.actors:
			a.decay_shield()
	_check("117_peak_report", casts < 40 and peak > 0.0, {"40 回合放了": casts, "队友护盾最厚占绯红生命": snappedf(peak, 0.001)})


func _t129() -> void:
	for i in 4:  # 第 4 遍＝头一招对首领
		var sid: int = Fx.SELF_CUT[i % 3]
		var troop := BOSS_TROOP if i == 3 else 2
		_four("129_%d_%d" % [sid, troop], 129, [sid], func(lg):
			var u = lg.state.actor(129)
			var was: float = u.hp
			u.mp = u.mmp
			lg.pay_skill_cost(u, _sk(sid))
			return [was > u.hp, snappedf(u.shield / (was - u.hp), 0.001)], func(a, b): return a == [true, 0.5] and b == [true, 0.0], troop)
	var lg := _fight(129, "on", [5633])
	var u := lg.state.actor(129)
	_act(lg, u, 5633, lg.enemies[0])
	_check("129_real", u.shield > 0.0, [u.hp, u.mhp, u.shield])


func _t131() -> void:
	var f := func(lg):
		var u = lg.state.actor(131)
		u.shield = 50.0
		u.tp = 0.0
		var logs := _foe(lg, 500.0, u, 1, 1, 3)
		var n := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and int(x.get("skill", {}).get("id", 0)) == 5646).size()
		return [n, u.shield]
	_four("131_drum", 131, [5646], f, func(a, b): return a[0] == 1 and b[0] == 0)
	_four("131_boss", 131, [5646], f, func(a, b): return a[0] == 1 and b[0] == 0, BOSS_TROOP)
	var lg := _fight(131, "on", [5646])
	var got := []
	for i in 3:
		lg.turn = i + 1
		got.append(f.call(lg)[0])
	_check("131_gap", got == [1, 0, 1], got)
	var lg2 := _fight(131, "on", [5646])
	var u := lg2.state.actor(131)
	u.shield = 50.0
	u.tp = 0.0
	u.decay_shield()
	u.shield = 0.0
	_act(lg2, lg2.state.actor(13), 1, lg2.enemies[0])
	_check("131_expire_no", not Fx.fx(lg2).has("drum_turn"), Fx.fx(lg2).keys())


func _t162() -> void:
	for troop in [2, BOSS_TROOP]:
		_four("162_burn_%d" % troop, 162, [10458], func(lg):
			var u = lg.state.actor(162)
			lg.act(u, _sk(10458), lg.enemies[0])
			return [u.hp, snappedf(u.shield / u.mhp, 0.001)], func(a, b): return a == [1.0, 0.12] and b == [1.0, 0.0], troop)


func _t88() -> void:
	var f := func(lg):
		var u = lg.state.actor(88)
		u.mp = 0.0
		Fx._cast_done(lg, u, 5888, [])
		for sid in [5891, 5894]:
			lg._force_action([1, 88, sid, 0], u, true)
		return [u.is_state_affected(Fx.ST_READ), snappedf(u.mp / u.mmp, 0.01)]
	_four("88_copied", 88, [5888], f, func(a, b): return a == [true, 0.1] and b == [false, 0.0])
	# 真放：拷贝之眼的公共事件带出复制版
	_four("88_real", 88, [5888, 5839, 5892, 5893], func(lg):
		var u = lg.state.actor(88)
		var n := 0
		for i in 12:
			_act(lg, u, 5888, lg.enemies[0])
			n += int(u.is_state_affected(Fx.ST_READ))
		return n, func(a, b): return a > 0 and b == 0)
	_cut("88_cut", 88, Fx.ST_READ, 0.75)
	_one_turn("88", 88, Fx.ST_READ)


## 减伤状态：戴着才减；三段都减、打完解除；没打中不解除；反弹灼伤不解除
func _cut(name: String, id: int, st: int, want: float) -> void:
	for troop in [2, BOSS_TROOP]:
		_four("%s_%d" % [name, troop], id, [], func(lg):
			var u = lg.state.actor(id)
			var k := _blow()
			var a := float(lg._calculate_damage(lg.enemies[0], k, u, false).value)
			lg._state_add(u, st)
			return snappedf(float(lg._calculate_damage(lg.enemies[0], k, u, false).value) / a, 0.001), func(a, b): return _near(a, want, 0.003) and absf(a - want) < 0.01 and b == 1.0, troop)
	var lg := _fight(id, "on")
	var u := lg.state.actor(id)
	u.shield = 100000.0
	lg._state_add(u, st)
	Fx.after_hp(lg, lg.enemies[0], u, 10.0, 0.0, false)  # 反弹、灼伤
	_act(lg, lg.state.actor(13), 1, lg.enemies[0])
	var kept := u.is_state_affected(st)
	var logs := _foe(lg, 1000.0, u, 1, 1, 3)
	var hits := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and int(x.skill.id) == 9999).map(func(x): return floorf(x.get("state_value", 0.0)))
	_check(name + "_once", kept and hits.size() == 3 and hits[0] > 0.0 and hits[0] == hits[2] and not u.is_state_affected(st), [kept, hits, u.state_ids])


func _t92() -> void:
	for troop in [2, BOSS_TROOP]:
		_four("92_state_%d" % troop, 92, [7006], func(lg):
			var u = lg.state.actor(92)
			_act(lg, u, 7006, lg.enemies[0])
			return [u.is_state_affected(Fx.ST_SAKURA), snappedf(u.eva, 0.001)], func(a, b): return a[0] and not b[0] and _near(a[1] * 100, b[1] * 100 + 10, 0.0), troop)
	var lg := _fight(92, "on", [7006])
	var u := lg.state.actor(92)
	_act(lg, u, 7006, lg.enemies[0])
	u.tp = 0.0
	var miss := _blow(1, 1, 3)
	miss.successRate = 0
	lg.act(lg.enemies[0], miss, u)
	var one: float = u.tp
	lg.act(lg.enemies[0], miss, u)
	_check("92_tp_once", one > 0.0 and u.tp == one and u.is_state_affected(Fx.ST_SAKURA), [one, u.tp])
	_act(lg, u, 1, lg.enemies[0])
	_check("92_until_next_act", not u.is_state_affected(Fx.ST_SAKURA), u.state_ids)
	_one_turn("92", 92, Fx.ST_SAKURA)


## 「1 回合」：自己下次行动出手时已经没了；被控跳过那次也算
func _one_turn(name: String, id: int, st: int) -> void:
	var lg := _fight(id, "on")
	var u := lg.state.actor(id)
	lg._state_add(u, st)
	(lg as Dice).seen.clear()
	_act(lg, u, 1, lg.enemies[0])
	var during: Array = (lg as Dice).seen.map(func(x): return x[1])
	lg._state_add(u, st)
	Fx.fx(lg).leiqie = true
	lg._state_add(u, 10)
	var stunned := not lg.can_move(u)
	lg.act(u, _sk(1), lg.enemies[0])
	_check(name + "_gone_before_act", not during.is_empty() and during.all(func(x): return x.is_empty()) and stunned and not u.is_state_affected(st) and (id != 88 or not Fx.fx(lg).has("leiqie")), [during, stunned, u.state_ids])


func _down(lg: XBattleLogic) -> void:
	lg.state.actor(13).hp = 0.0
	lg._die(lg.state.actor(13))


func _t95() -> void:
	var f := func(lg):
		var u = lg.state.actor(95)
		_down(lg)
		_foe(lg, 1e9, u, 1, 1, 3)
		return [u.is_alive(), u.hp]
	_four("95_scarf", 95, [], f, func(a, b): return a == [true, 1.0] and b[0] == false)
	_four("95_scarf_boss", 95, [], f, func(a, b): return a == [true, 1.0] and b[0] == false, BOSS_TROOP)
	var lg := _fight(95, "on")
	var u := lg.state.actor(95)
	_down(lg)
	u.shield = 500.0
	_foe(lg, 1e9, u)
	var one := [u.is_alive(), u.hp, u.shield]
	_foe(lg, 1e9, u)
	_check("95_shield_then_once", one == [true, 1.0, 0.0] and u.is_dead(), [one, u.hp])
	# 一次攻击只用一条：号卷四号先挡，后面几段不掉血，围巾留到下一次攻击
	lg = _fight(95, "on")
	u = lg.state.actor(95)
	_down(lg)
	XTianqiTrumpet._store(lg).holders[4] = [u]
	var two := []
	for i in 3:
		_foe(lg, 1e9, u, 1, 1, 3)
		two.append([u.is_alive(), u.hp, int(XTianqiTrumpet._unit(lg, u).saves), bool(Fx.fx(lg).get("scarf", false))])
	_check("95_one_save_per_attack", two == [[true, 1.0, 1, false], [true, 1.0, 1, true], [false, 0.0, 1, true]], two)
	# 有盾：打得死才触发，打不死的跟没戴一样（击穿护盾后剩下的伤害减半）
	var with := _fight(95, "on")
	var bare := _fight(95, "bare")
	var bad := []
	var kinds := {}
	for v in range(400, 6000, 100):
		var got := []
		for x in [bare, with]:
			var m = x.state.actor(95)
			lg = x
			m.state_ids.erase(1)
			m.hp = 1000.0
			m.shield = 500.0
			x.set_meta("relic_fx", {})
			_knight(x, m, float(v))
			got.append(m.hp)
		var lethal: bool = got[0] <= 0.0
		kinds[lethal] = int(kinds.get(lethal, 0)) + 1
		if got[1] != (1.0 if lethal else got[0]) or bool(Fx.fx(with).get("scarf", false)) != lethal:
			bad.append([v, got])
	_check("95_only_when_lethal", bad.is_empty() and kinds.size() == 2, [kinds, bad])


## 四骑士的一段：主招直伤，scope 1 单体、2 全体；derived＝机制追加的
func _knight(lg: XBattleLogic, t, v: float, scope := 1, derived := false) -> void:
	var sk := XTianqiHorsemen._skill("bash", "盾击", scope, 1, 1.0, false)
	if derived:
		sk["tianqi_horseman_derived"] = true
	lg.horseman_strike(lg.enemies[0], t, sk, v, false)


func _t100() -> void:
	var f := func(lg):
		var e = lg.enemies[0]
		var out := []
		for scope in [2, 1]:
			var k := _blow(scope)
			for t in lg.actors:
				var a := float(lg._calculate_damage(e, k, t, false).value)
				if not e.is_state_affected(Fx.ST_LIFE_GATE):
					e.state_ids.append(Fx.ST_LIFE_GATE)
				var b := float(lg._calculate_damage(e, k, t, false).value)
				e.state_ids.erase(Fx.ST_LIFE_GATE)
				out.append(snappedf(b / a, 0.01))
		return out
	_four("100_gate", 100, [], f, func(a, b): return _near(a[0] / b[0] * 100, 85, 0.01) and _near(a[1] / b[1] * 100, 85, 0.01) and a[2] == b[2] and a[3] == b[3])
	_four("100_gate_boss", 100, [], f, func(a, b): return _near(a[0] / b[0] * 100, 85, 0.01), BOSS_TROOP)


func _t103() -> void:
	var f := func(lg):
		var u = lg.state.actor(103)
		var t = lg.state.actor(13)
		t.hp = floorf(t.mhp * 0.5)
		_act(lg, u, 7089)
		var got: bool = t.is_state_affected(Fx.ST_FLASH)
		var was: float = t.hp
		_foe(lg, 1000.0, t, 2)
		var aoe: bool = t.hp < was
		was = t.hp
		_foe(lg, 1000.0, t, 1, 0)
		var sure: bool = t.hp < was
		was = t.hp
		_foe(lg, 1000.0, t, 1, 1, 3)
		return [got, aoe, sure, t.hp == was, t.is_state_affected(Fx.ST_FLASH)]
	_four("103_flash", 103, [7089], f, func(a, b): return a == [true, true, true, true, false] and b == [false, true, true, false, false])
	_four("103_flash_boss", 103, [7089], f, func(a, _b): return a == [true, true, true, true, false], BOSS_TROOP)
	var lg := _fight(103, "on", [7089])
	var got := []
	for i in 4:
		lg.turn = i + 1
		lg.state.actor(13).remove_state(Fx.ST_FLASH)
		_act(lg, lg.state.actor(103), 7089)
		got.append(lg.state.actor(13).is_state_affected(Fx.ST_FLASH))
	_check("103_gap", got == [true, false, false, true], got)


func _t107() -> void:
	var f := func(lg):
		var z = lg.state.actor(107)
		var t = lg.state.actor(13)
		z.shield = 100000.0
		var was: float = t.hp
		var hp: float = z.hp
		_foe(lg, 1000.0, t)
		var one := was - float(t.hp)
		var cost := 100000.0 - float(z.shield)
		was = t.hp
		_foe(lg, 1000.0, t, 2)
		return [one, cost, was - float(t.hp) > one, z.hp == hp]
	_four("107_share", 107, [], f, func(a, b): return _near(a[1], b[0] * 0.3) and _near(a[0] + a[1], b[0]) and b[1] == 0.0 and a[3])
	_four("107_share_boss", 107, [], f, func(a, b): return _near(a[1], b[0] * 0.3), BOSS_TROOP)
	var lg := _fight(107, "on")
	var z := lg.state.actor(107)
	z.shield = 3.0
	_foe(lg, 1000.0, lg.state.actor(13))
	_check("107_thin", z.shield == 0.0 and z.hp == z.mhp, [z.shield, z.hp, z.mhp])
	# 四骑士：单体直伤照样替，全体和机制追加的不替
	_four("107_knight", 107, [], func(lg):
		var me = lg.state.actor(107)
		var out := []
		for k in [[1, false], [2, false], [1, true]]:
			me.shield = 100000.0
			_knight(lg, lg.state.actor(13), 1000.0, k[0], k[1])
			out.append(100000.0 - float(me.shield))
		return out, func(a, b): return a[0] > 0.0 and a[1] == 0.0 and a[2] == 0.0 and b == [0.0, 0.0, 0.0])


func _t123() -> void:
	var f := func(lg):
		var u = lg.state.actor(123)
		var k := _blow()
		var g := _blow(2)
		var a := [float(lg._calculate_damage(lg.enemies[0], k, u, false).value), float(lg._calculate_damage(lg.enemies[0], g, u, false).value)]
		lg._state_add(u, Fx.ST_FIVE)
		var b := [float(lg._calculate_damage(lg.enemies[0], k, u, false).value), float(lg._calculate_damage(lg.enemies[0], g, u, false).value)]
		return [snappedf(b[0] / a[0], 0.01), snappedf(b[1] / a[1], 0.01), snappedf(XBattleLogic.skill_hp_cost(u, _sk(6037)) / float(u.mhp), 0.01)]
	for troop in [2, BOSS_TROOP]:
		_four("123_five_%d" % troop, 123, [6037], f, func(a, b): return a == [0.85, 1.0, 0.1] and b == [1.0, 1.0, 0.2], troop)


func _t158() -> void:
	_four("158_coin", 158, [10750], func(lg):
		var u = lg.state.actor(158)
		_act(lg, u, 10750, lg.enemies[0])
		return u.is_state_affected(Fx.ST_COIL), func(a, b): return a and not b)
	_cut("158_cut", 158, Fx.ST_COIL, 0.6)


func _t159() -> void:
	var f := func(lg):
		var u = lg.state.actor(159)
		lg.state.set_variable(1510, 600)
		if not u.is_state_affected(Fx.ST_UNDYING):
			lg._state_add(u, Fx.ST_UNDYING)
		var out := []
		for i in 3:
			_foe(lg, 1e9, u)
			out.append([u.is_alive(), snappedf(u.hp / u.mhp, 0.01), int(lg.state.variable(1510))])
		return out
	for troop in [2, BOSS_TROOP]:
		_four("159_fire_%d" % troop, 159, [10052], f, func(a, b): return a[0][0] and a[0][2] == 600 and a[1] == [true, 0.3, 0] and not a[2][0] and b[0][0] and not b[1][0], troop)
	var lg := _fight(159, "on", [10052])
	lg.state.set_variable(1510, 499)
	var u := lg.state.actor(159)
	_foe(lg, 1e9, u)
	_foe(lg, 1e9, u)
	_check("159_need_500", u.is_dead(), lg.state.variable(1510))
	# 「不死之躯」被自己人打掉，之后倒在敌人手里
	_four("159_ally_hit", 159, [10052], func(lg):
		var me = lg.state.actor(159)
		lg.state.set_variable(1510, 600)
		if not me.is_state_affected(Fx.ST_UNDYING):
			lg._state_add(me, Fx.ST_UNDYING)
		var mate = lg.state.actor(13)
		mate.add_param(2, 1e9)
		lg.act(mate, _blow(7), me)
		mate.add_param(2, -1e9)
		var one: bool = me.is_alive() and not me.is_state_affected(Fx.ST_UNDYING)
		_foe(lg, 1e9, me)
		return [one, me.is_alive()], func(a, b): return a == [true, true] and b == [true, false])


func _t164() -> void:
	var f := func(lg):
		var u = lg.state.actor(164)
		lg._state_add(u, 2567)
		_foe(lg, 1e9, u)
		var one := [u.is_alive(), snappedf(u.hp / u.mhp, 0.01), Fx.FORM_STATES.filter(func(x): return u.is_state_affected(x))]
		_foe(lg, 1e9, u)
		return one + [u.is_alive()]
	_four("164_form2", 164, [10563, 10564], f, func(a, b): return a == [true, 0.3, [2772], false] and not b[0])
	_four("164_boss", 164, [10563, 10564, 10565], f, func(a, b): return a == [true, 0.3, [2773], false] and not b[0], BOSS_TROOP)
	var lg := _fight(164, "on")
	for sid in [10563, 10564, 10565]:
		lg.state.actor(164).skill_ids.erase(sid)
	_check("164_no_form", f.call(lg) == [true, 0.3, [], false])
	# 学会超蓝时前三招已经忘掉：按超赛3站起来
	lg = _fight(164, "on", [10566])
	for sid in [10563, 10564, 10565]:
		lg.state.actor(164).skill_ids.erase(sid)
	_check("164_blue_only", f.call(lg) == [true, 0.3, [2773], false])
	# 全队只剩他：不判全灭
	var lg2 := _fight(164, "on")
	lg2.state.actor(13).hp = 0.0
	lg2._die(lg2.state.actor(13))
	_foe(lg2, 1e9, lg2.state.actor(164), 2)
	_check("164_last_man", not lg2.is_lost() and lg2.state.actor(164).is_alive())


func _cards() -> void:
	for on in [true, false]:
		_sw(on)
		_state([13])
		var bad := []
		for id in WHO:
			var note := str(XTianqiSkills.gear_view(XDB.rec("Armors", WHO[id]).merged({"kind": "armor", "base": WHO[id]})).note)
			var want: Array = XTianqiSkills.data().tune.T1022.gear["armor:%d" % WHO[id]].desc
			if want.all(func(x): return note.contains(x)) != on or note.contains("暂未实装"):
				bad.append(id)
		_check("cards_%s" % on, bad.is_empty(), bad)
	_sw(true)
	for st in range(11721, 11729):
		var r := XDB.rec("States", st)
		_check("state_%d" % st, str(r.name) != "" and str(r.note).contains(str(XTianqiSkills.data().states[str(st)].state_note)) and bool(r.removeAtBattleEnd), [r.name, r.iconIndex])


## 换一场不残留；存读档以后照样生效
func _fresh() -> void:
	var lg := _fight(158, "on", [10750])
	var u := lg.state.actor(158)
	_act(lg, u, 10750, lg.enemies[0])
	var had := u.is_state_affected(Fx.ST_COIL)
	var again := XBattleLogic.new()
	again.setup(2, lg.state, XBattleRandom.create("0000000000000851"))
	_check("fresh_fight", had and not u.is_state_affected(Fx.ST_COIL) and Fx.fx(again).is_empty(), u.state_ids)
	var s2 := XState.from_dict(JSON.parse_string(JSON.stringify(lg.state.to_dict())))
	XState._become_current(s2)
	_strip(s2.actor(13))
	_check("save_load", Fx.worn(s2.actor(158), 158) and not Fx.worn(s2.actor(13), 158))


## 自动打一场：18 人分批，不报错、打得完
func _auto() -> void:
	var ids: Array = WHO.keys()
	for i in range(0, ids.size(), 5):
		var team := ids.slice(i, i + 5)
		_sw(true)
		var lg := _logic(team, {})
		for id in team:
			_wear(lg.state, lg.state.actor(id), WHO[id])
		for t in 6:
			lg.run_turn({})
		_check("auto_%s" % str(team), lg.turn > 1, [lg.turn, Fx.fx(lg).keys()])


## 西游档：一条都不动
func _raw() -> void:
	_sw(true)
	var s := XState.new_game_blank(false)
	XState._become_current(s)
	_check("xiyou_off", not Fx.on(s))


## 学两个带回响几率的被动
func _echo_on(u: XActor) -> void:
	for x in ECHO_FROM:
		if not u.skill_ids.has(x):
			u.learn_skill(x)
	u.refresh_passive()


## 真放一次：[回响几遍, 敌人掉血, 自己掉血, 这一招暴击的段数占比]
func _echo_cast(lg: XBattleLogic, id: int, sid: int) -> Array:
	var u := lg.state.actor(id)
	_echo_on(u)
	u.hp = u.mhp
	u.shield = 0.0
	var foe: float = lg.enemies[0].hp
	var logs := _act(lg, u, sid, lg.enemies[0]).filter(func(x): return x is Dictionary)
	var hits := logs.filter(func(x): return str(x.get("type", "")) == "hit" and int(x.get("skill", {}).get("id", 0)) == sid)
	var again := logs.filter(func(x): return str(x.get("type", "")) == "action" and bool(x.get("recast", false)))
	return [again.size(), foe - float(lg.enemies[0].hp), u.mhp - float(u.hp), hits.filter(func(x): return bool(x.get("critical", false))).size() / maxf(1.0, hits.size())]


## 回响必中：整招多放一遍，特效只算一次；这一招的加成（日水交替、心弦、月华）两遍都吃，打完才清
func _echo() -> void:
	Dice.echo = true
	for row in [[93, 7097, 7115, [Fx.ST_WATER], Fx.ST_SUN], [120, 5623, 5622, [], Fx.ST_CARE]]:
		_four("echo_%d" % row[0], row[0], [row[1], row[2]], func(lg):
			var u = lg.state.actor(row[0])
			_act(lg, u, row[1])
			var r := _echo_cast(lg, row[0], row[2])
			var each: Array = lg.seen.filter(func(x): return x[0] == row[2]).map(func(x): return x[1])
			return [r[0], each, [Fx.ST_SUN, Fx.ST_WATER, Fx.ST_CARE].filter(func(x): return u.is_state_affected(x))],
			func(a, b): return a[0] == 1 and b[0] == 1 and a[1].size() >= 2 and a[1].all(func(x): return x == [row[4]]) and a[2] == row[3] and b[1].all(func(x): return x == []) and b[2] == [])
	_four("echo_98", 98, [7072, 7074], func(lg):
		var u = lg.state.actor(98)
		_act(lg, u, 7072)
		var r := _echo_cast(lg, 98, 7074)
		return [r[0], r[3], u.is_state_affected(Fx.ST_MOON)], func(a, b): return a[0] == 1 and a[1] == 1.0 and b[1] < 1.0 and not a[2])
	_four("echo_129", 129, [5633], func(lg):
		var r := _echo_cast(lg, 129, 5633)
		return [r[0], snappedf(lg.state.actor(129).shield / maxf(1.0, r[2]), 0.001)], func(a, b): return a == [1, 0.5] and b == [1, 0.0])
	_four("echo_162", 162, [10458], func(lg):
		var r := _echo_cast(lg, 162, 10458)
		var u = lg.state.actor(162)
		return [r[0], u.hp, snappedf(u.shield / u.mhp, 0.001)], func(a, b): return a == [1, 1.0, 0.12] and b == [1, 1.0, 0.0])
	for row in [[92, 7006, Fx.ST_SAKURA], [158, 10750, Fx.ST_COIL], [103, 7089, Fx.ST_FLASH]]:
		_four("echo_%d" % row[0], row[0], [row[1]], func(lg):
			var r := _echo_cast(lg, row[0], row[1])
			return [r[0], lg.actors.map(func(x): return x.state_ids.count(row[2]))], func(a, b): return a[0] == 1 and a[1].count(1) == 1 and a[1].max() == 1 and b[1].max() == 0)
	# 西西卡：回响不多回魔法，一次出手最多回 10%
	_four("echo_88", 88, [5888, 5839, 5892, 5893], func(lg):
		var u = lg.state.actor(88)
		var out := []
		var n := 0
		for i in 12:
			n += int(_echo_cast(lg, 88, 5888)[0])
			out.append(snappedf(u.mp / u.mmp, 0.01))
		return [n, out], func(a, b): return a[0] > 0 and a[1].max() > b[1].max() and a[1].max() - b[1].min() < 0.11)
	# 扣血给盾、领域、自损这些招不回响
	for row in [[81, 4825], [117, 5781], [123, 6037]]:
		_four("echo_none_%d" % row[0], row[0], [row[1]], func(lg): return _echo_cast(lg, row[0], row[1])[0], func(a, b): return a == 0 and b == 0)
	# 立希反击不引出回响
	_four("echo_131", 131, [5646], func(lg):
		var u = lg.state.actor(131)
		_echo_on(u)
		u.shield = 50.0
		u.tp = 0.0
		return _hits(_foe(lg, 500.0, u, 1, 1, 3), 5646), func(a, b): return a == 1 and b == 0)
	Dice.echo = false
