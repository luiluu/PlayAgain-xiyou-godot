extends "res://tests/xiyou_t1028_relic_fx.gd"
## T1037 自动战斗跟上专属法宝（XTianqiRelicFx.ai_*、XSmartAI、XTianqiAutoPlan）。台子沿用 T1028。
## 伤害：同一招估多少、真打多少（平均 REPS 次，连同队友法宝补的那一下）；TP、冷却：往后排几动的账和真放一遍逐招对；移时、逐浪：该放才放。
## 只跑其中几件：-- --only=82,101；0＝开关、异常值；1＝回 TP 按打中几个人算、换招算上减益

const REPS := 24
const LINE := 0.15


func _run() -> void:
	WHO = {74: 3832, 82: 3639, 109: 4573, 122: 4575, 148: 139, 149: 138, 96: 4558, 101: 4560, 104: 3550, 127: 4562}
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_t1037_relic_ai")
	seed(20261231)
	var only := []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(",")).map(func(x): return int(x))
	XTianqiSkills.reload_table()
	for id in [101, 104, 96, 127, 109, 122, 148, 149, 82, 0, 1]:
		if only.is_empty() or only.has(id):
			call("_a%d" % id)
			Fx.AI = true
			Dice.crit = -1.0
			_sw(true)
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1037_relic_ai", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 同一招估的和真打的：[补上后估／实, 补之前估／实]。prep(lg)＝每次出手前把条件摆好
func _ratio2(lg: XBattleLogic, u, sid: int, prep: Callable) -> Array:
	var est := [0.0, 0.0]
	var real := 0.0
	for i in REPS:
		lg.turn = 10 + i * 10
		lg.current_order.clear()
		if lg.has_meta("relic_fx"):
			Fx.fx(lg).clear()
		for e in lg.enemies:
			e.hp = e.mhp
			e.remove_state(1067)
		u.cooldowns.clear()
		u.mp = u.mmp
		u.tp = 100.0
		prep.call(lg)
		for k in 2:
			Fx.AI = k == 0
			est[k] += XSmartAI.new(lg, u).total_damage(_sk(sid), lg.alive(lg.enemies))
		Fx.AI = true
		var was: float = lg.enemies.reduce(func(s, e): return s + e.hp, 0.0)
		lg.act(u, _sk(sid), lg.enemies[0])
		real += was - lg.enemies.reduce(func(s, e): return s + e.hp, 0.0)
	return [snappedf(est[0] / maxf(1.0, real), 0.01), snappedf(est[1] / maxf(1.0, real), 0.01), int(real / REPS)]


## 戴着误差在线内、补之前确实估漏；没戴时开不开都一样
func _est(name: String, wearer: int, who: int, sid: int, learn: Array, prep: Callable, more := []) -> void:
	for troop in [2, BOSS_TROOP]:
		var v := {}
		for m in ["on", "bare"]:
			var lg := _fight(wearer, m, learn, troop, more)
			v[m] = _ratio2(lg, lg.state.actor(who), sid, prep)
		_check("%s_%d" % [name, troop], absf(v.on[0] - 1.0) <= LINE and v.on[1] <= 0.9 and v.bare[0] == v.bare[1], v)


func _a101() -> void:
	_est("101_twin", 101, 101, 5576, [5576, 5577, 5579], func(_lg): pass)
	var lg := _fight(101, "on", [5576, 5577, 5579])
	var u = lg.state.actor(101)
	var count := func() -> int: return Fx.ai_casts(lg, u, _sk(5576), lg.enemies[0], lg.enemies, func(_r): return 4.0).size()
	lg.turn = 5
	var out := [count.call()]
	Dice.crit = 1.0
	_act(lg, u, 5576, lg.enemies[0])
	for t in [5, 7, 8]:
		lg.turn = t
		out.append(count.call())
	_check("101_gap", out == [1, 0, 0, 1], out)


func _a104() -> void:
	for sid in [7485, 7508]:
		_est("104_chain_%d" % sid, 104, 104, sid, [7485, 7508], func(lg): lg.state.set_variable(1165, 10))


func _a127() -> void:
	_est("127_fox", 127, 13, 1, [5724, 5725, 5735], func(lg):
		for e in lg.enemies:
			if not e.state_ids.has(1527):
				e.state_ids.append(1527)
			e.state_turns[1527] = 9)


func _a96() -> void:
	WHO[96] = 3834
	_est("96_song", 96, 149, 9954, [8150, 8152], func(lg):
		for a in lg.actors:
			if not a.is_state_affected(1121):
				a.add_state(1121)
			a.state_turns[1121] = 9, [149])
	WHO[96] = 4558
	# 逐浪：没开泳池会开，开着不重复；补之前从不主动放
	for troop in [2, BOSS_TROOP]:
		var lg := _fight(96, "on", [], troop)
		var u = lg.state.actor(96)
		var out := []
		for step in ["dry", "old", "pool"]:
			Fx.AI = step != "old"
			for a in lg.actors:
				a.hp = a.mhp
				a.mp = a.mmp
				if step == "pool":
					lg._state_add(a, 1121)
			u.cooldowns.clear()
			lg.turn += 1
			out.append(int(XSmartAI.choose(lg, u, false, false).get("skill", {}).get("id", 0)))
		_check("96_tide_%d" % troop, out[0] == 8152 and out[1] != 8152 and out[2] != 8152, out)


## 账和真放一遍逐招对：每一步的 [实花 TP, 比不戴多回的 TP]
func _book(name: String, id: int, learn: Array, seq: Array) -> void:
	var rows := {}
	for m in ["on", "bare"]:
		var lg := _fight(id, m, learn)
		var u = lg.state.actor(id)
		rows[m] = seq.map(func(sid):
			u.cooldowns.clear()
			u.mp = u.mmp
			u.tp = 0.0
			var cost := _tp_of(lg, u, sid)
			u.tp = float(cost)
			lg.act(u, _sk(sid), lg.enemies[0])
			return [cost, u.tp])
	var lg2 := _fight(id, "on", learn)
	var a = lg2.state.actor(id)
	var book: Array = Fx.ai_book(lg2, a)
	var st = book[1]
	var bad := []
	for i in seq.size():
		var rec := _sk(seq[i])
		var act := {"id": seq[i], "c": Fx.ai_full_tp(lg2, a, rec), "deal": int(rec.damage.type) in [1, 5], "atk": a.is_attack(rec), "big": Fx.ai_big(a, rec)}
		var s: Array = Fx.ai_step(book[0], st, act)
		st = s[0]
		var real := [float(rows.on[i][0]), snappedf(rows.on[i][1] - rows.bare[i][1], 1.0)]
		if absf(real[0] - s[1]) > 0.5 or absf(real[1] - s[2]) > 0.5:
			bad.append([i, seq[i], "真", real, "账", s])
	_check(name, bad.is_empty() and rows.on != rows.bare, bad if not bad.is_empty() else rows)
	var bare := _fight(id, "bare", learn)
	_check(name + "_bare", Fx.ai_book(bare, bare.state.actor(id)).is_empty())


func _a109() -> void:
	_book("109_chain", 109, [5762, 5763, 5764], [5762, 5762, 5764, 5762, 5762, 5763, 5762, 5762, 1, 5762])


	# 连肘多回的 TP 不当成行动外的进账（不然账里算两遍）
	var lg := _fight(109, "on", [5762, 5763])
	var u = lg.state.actor(109)
	for i in 4:
		lg.turn += 1
		u.tp = 0.0
		u.mp = u.mmp
		var ai := XSmartAI.new(lg, u)
		ai._choose(false, false)
		XTianqiAutoPlan.watch(ai)
		var w: Dictionary = lg.auto_seen[u]
		w.uses_tp = true
		w.net = 0.0
		w.tp = u.tp
		XTianqiAutoPlan.chosen(ai, _sk(5762))
		lg.act(u, _sk(5762), lg.enemies[0])
		_check("109_no_double_%d" % i, is_equal_approx(w.net, u.tp), [w.net, u.tp])


func _a122() -> void:
	_book("122_free", 122, [6021, 6022, 6023, 6024, 6025, 6026, 6027], [6022, 6023, 6022, 6023, 6024, 1, 6022, 6025, 6025, 6023, 6024, 6027, 6022])
	# 免费只免一次：账里免掉这一招，往后照付
	var lg := _fight(122, "on", [6022, 6023, 6024, 6025])
	var u = lg.state.actor(122)
	for sid in [6022, 6023, 6024]:
		_act(lg, u, sid, lg.enemies[0])
	_check("122_full_tp", _tp_of(lg, u, 6025) == 0 and Fx.ai_full_tp(lg, u, _sk(6025)) > 0.0 and _tp_of(lg, u, 6025) == 0, Fx.ai_full_tp(lg, u, _sk(6025)))


func _a148() -> void:
	_book("148_fang", 148, [10551, 10540, 10528, 10539], [10551, 10540, 10540, 10551, 10551, 10528, 10551, 10551, 10551, 10551, 10539, 10540])


func _a149() -> void:
	var lg := _fight(149, "on", [9954, 9956, 9957, 9959, 9960, 9961])
	var u = lg.state.actor(149)
	var book: Array = Fx.ai_book(lg, u)
	var st = book[1]
	var bad := []
	for sid in [9954, 9954, 9956, 9957, 1, 9961, 9956, 9956, 9954]:
		u.cooldowns.clear()
		u.cooldowns[9959] = 6.0
		u.mp = u.mmp
		lg.act(u, _sk(sid), lg.enemies[0])
		var s: Array = Fx.ai_step(book[0], st, {"id": sid, "c": 0.0, "deal": true, "atk": sid == 1, "big": false})
		st = s[0]
		if 6 - u.cooldown_left(9959) != s[3]:
			bad.append([sid, u.cooldown_left(9959), s])
	_check("149_swap", bad.is_empty(), bad)


## 移时：借各层守层者的弱抗表，下一季更克的才换，更不克的不换；换完接着放换过的那一招
func _a82() -> void:
	var lg := _fight(82, "on")
	var u = lg.state.actor(82)
	var e = lg.enemies[0]
	for o in lg.enemies.slice(1):
		o.hp = 0.0
		o.add_state(1)
	_check("82_by_level", not u.skill_ids.has(4938) and u.skills().any(func(s): return int(s.id) == 4938))  # 实战里这招是按等级给的，专项不手动学
	var seen := {"up": 0, "down": 0, "full_hp": []}
	var bad := []
	for hp in [1.0, 0.7, 0.4, 0.2]:
		for f in range(1, 34):
			e.spar_floor = f
			lg.turn += 1
			lg.current_order.clear()
			u.cooldowns.clear()
			u.hp = u.mhp * hp
			u.mp = u.mmp
			var now := int(lg.change_to(u, _sk(4938)).id)
			var next: int = Fx.SEASONS[(Fx.SEASONS.find(now) + 1) % 4]
			var rate := func(id: int) -> float: return float(XTianqiElements.element_rate_for(e, int(_sk(id).damage.elementId), false, lg, {"preview": true}).rate)
			var r := [rate.call(now), rate.call(next)]
			var pick := XSmartAI.choose(lg, u, false, false)
			var id := int(pick.get("skill", {}).get("id", 0))
			if r[0] == r[1] and id != 11715:
				continue
			if r[1] > r[0]:
				seen.up += 1
				if hp == 1.0:
					seen.full_hp.append(f)
				lg.act(u, pick.skill, pick.target)
				var again := int(XSmartAI.choose(lg, u, false, false).get("skill", {}).get("id", 0))
				if id != 11715 or again != 4938 or int(lg.change_to(u, _sk(4938)).id) != next:
					bad.append([hp, f, r, id, again])
			elif r[1] < r[0]:
				seen.down += 1
				if id == 11715:
					bad.append([hp, f, r, id])
	_check("82_shift", bad.is_empty() and seen.up > 5 and seen.down > 5, [seen, bad.slice(0, 6)])
	e.spar_floor = 0
	for m in ["bare", "off"]:
		var l2 := _fight(82, m)
		_check("82_%s" % m, int(XSmartAI.choose(l2, l2.state.actor(82), false, false).get("skill", {}).get("id", 0)) != 11715)
	# 估的是真放出去的那一季，问一遍不留痕迹
	var had = Fx.fx(lg).get("season")
	Fx.ai_free(lg, u, _sk(11715), func(_r): return 1.0)
	_check("82_no_trace", Fx.fx(lg).get("season") == had and not (had == null and Fx.fx(lg).has("season")), had)


func _a0() -> void:
	# 异常值：没有敌人、不认识的招、负的和超大的账
	var lg := _fight(101, "on", [5576])
	var u = lg.state.actor(101)
	_check("odd_casts", Fx.ai_casts(lg, u, _sk(5576), null, [], func(_r): return 4.0).is_empty() and Fx.ai_casts(lg, u, {}, null, lg.enemies, func(_r): return 0.0).is_empty())
	_check("odd_least", Fx._at_least(0, 3, 1.0) == 0.0 and Fx._at_least(4, 3, 0.0) == 0.0 and is_equal_approx(Fx._at_least(4, 3, 1.0), 1.0) and is_equal_approx(Fx._at_least(4, 3, 0.75), 0.73828125), [Fx._at_least(0, 3, 1.0), Fx._at_least(4, 3, 0.75)])
	_check("odd_step", Fx.ai_step("chain", 99, {"id": 5762, "c": 0.0, "deal": true, "atk": false, "big": false})[2] == 20 and Fx.ai_step("fang", 9, {"id": 10540, "c": 50.0, "deal": true, "atk": false, "big": false})[1] == 0.0 and Fx.ai_step("", null, {"id": 1, "c": 3.0}) == [null, 3.0, 0, 0])
	# 开关关掉：没有账、没有追加、不问移时
	Fx.AI = false
	_check("switch", Fx.ai_casts(lg, u, _sk(5576), lg.enemies[0], lg.enemies, func(_r): return 4.0).is_empty() and Fx.ai_book(lg, u).is_empty() and Fx.ai_free(lg, u, _sk(11715), func(_r): return 1.0) == 0.0)
	Fx.AI = true
	# 看血量换招的估真放出去的那一招，不动随机；有随机条件的原样
	var l2 := _fight(82, "bare")
	var a = l2.state.actor(82)
	a.hp = a.mhp * 0.2
	_check("change_fixed", int(l2.change_to_fixed(a, _sk(4938)).id) == 4941 and int(XSmartAI.new(l2, a).valued(_sk(4938), false).id) == 4941)


## 回 TP：各种范围的招真放一遍对数；减益：打分报得出占几成，已经挂着就不再给，关掉开关照旧只比伤害
func _a1() -> void:
	var lg := _fight(101, "bare")
	var u = lg.state.actor(101)
	var bad := []
	var low := 0
	for sid in [1199, 321, 322, 3190, 3713, 1189, 504, 7487, 5576, 5600]:  # 随机 3／2／4 个、全体、单体里带全体段、普通单体、tp_once 之类
		for k in [1, 3]:
			for e in lg.enemies:
				e.state_ids.clear()
				e.hp = e.mhp if lg.enemies.find(e) < k else 0.0
				if e.hp <= 0.0:
					e.add_state(1)
			u.cooldowns.clear()
			u.mp = u.mmp
			u.tp = 0.0
			lg.turn += 1
			var ai := XSmartAI.new(lg, u)
			var est := XTianqiAutoPlan._gain(ai, _sk(sid))
			XTianqiAutoPlan.AIMED = false
			low += int(XTianqiAutoPlan._gain(ai, _sk(sid)) < est)
			XTianqiAutoPlan.AIMED = true
			lg.act(u, _sk(sid), lg.enemies[0])
			if absf(est - u.tp) > 0.5:
				bad.append([sid, k, est, u.tp])
	_check("aimed_tp", bad.is_empty() and low >= 12, [low, bad])
	var l2 := _fight(101, "bare", [], BOSS_TROOP)
	var a = l2.state.actor(101)
	var aid := func(sid: int) -> float:
		var ai := XSmartAI.new(l2, a)
		ai._choose(false, false, true)
		return float(ai.score_candidate(ai.valued(_sk(sid), false), false, ai.context, ai.directed(_sk(sid), false)).aid)
	var v := [aid.call(80), aid.call(321), aid.call(1)]
	_act(l2, a, 80, l2.enemies[0])
	v.append(aid.call(80) if l2.enemies[0].is_state_affected(32) else -1.0)
	_check("debuff_aid", v[0] > 0.0 and v[0] <= 3.0 and v[1] == 0.0 and v[2] == 0.0 and v[3] < v[0], v)
	# 换招：带减益的原选不再被纯伤害招换掉；原选没带减益的，开不开都一样（不为减益换招）
	var l3 := _fight(101, "bare", [], BOSS_TROOP, [106, 123, 3])
	var kept := []
	var pushed := []
	for id in [106, 123, 3]:
		var w = l3.state.actor(id)
		for tp in range(0, 101, 20):
			for e in l3.enemies:
				e.state_ids.clear()
				e.hp = e.mhp
			l3.turn += 1
			l3.auto_seen.clear()
			w.cooldowns.clear()
			w.mp = w.mmp
			w.tp = float(tp)
			var got := {}
			for on in [true, false]:
				XTianqiAutoPlan.AID = on
				l3.auto_seen.clear()
				got[on] = int(XSmartAI.choose(l3, w, false, false).get("skill", {}).get("id", 0))
			XTianqiAutoPlan.ON = false
			XTianqiAutoPlan.AID = true
			var ai := XSmartAI.new(l3, w)
			var raw := int(ai._choose(false, false).get("skill", {}).get("id", 0))
			XTianqiAutoPlan.ON = true
			var has: bool = ai.scored.any(func(r): return int(r.c.rec.id) == raw and float(r.r.get("aid", 0.0)) > 0.0)
			if has and got[true] == raw and got[false] != raw:
				kept.append([id, tp, raw, got[false]])
			if not has and got[true] != got[false]:
				pushed.append([id, tp, raw, got])
	_check("aid_guard", not kept.is_empty() and pushed.is_empty(), [kept, pushed])
