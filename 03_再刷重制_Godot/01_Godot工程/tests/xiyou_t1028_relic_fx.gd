extends "res://tests/xiyou_t1027_relic_fx.gd"
## T1028 专属法宝特效第二批 D＋E 16 件（XTianqiRelicFx、tune.T1022）。台子沿用第一批：每件都跑戴着、不戴、别人穿、关开关四种；
## 另有首领、回响、换一场不残留、存读档、自动打一场、西游档原样、卡面。
## 只跑其中几件：-- --only=74,122；0＝卡面、换场、自动、西游档；1＝回响；2＝四骑士受击后的状态脚本

func _run() -> void:
	WHO = {74: 3832, 82: 3639, 109: 4573, 122: 4575, 148: 139, 149: 138, 176: 4047,
		85: 4515, 96: 4558, 101: 4560, 104: 3550, 115: 4561, 119: 4566, 127: 4562, 130: 4569}
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_t1028_relic_fx")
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
	if only.is_empty() or only.has(2):
		_knights()
	_sw(true)
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1028_relic_fx", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 放一招，前后 TP 的差（魔法给满、TP 先归零、冷却不动）
func _gain(lg: XBattleLogic, u, sid: int, t = null) -> float:
	u.mp = u.mmp
	u.tp = 0.0
	lg.act(u, _sk(sid), t)
	return snappedf(u.tp, 0.1)


func _tp_of(lg: XBattleLogic, u, sid: int) -> int:
	return int(lg.skill_cost(u, _sk(sid)).tp)


func _t74() -> void:
	for troop in [2, BOSS_TROOP]:
		_four("74_back_%d" % troop, 74, [2612, 2613], func(lg):
			var u = lg.state.actor(74)
			var out := [_gain(lg, u, 2613, lg.enemies[0]), u.is_state_affected(266)]  # 没有凝神：不返
			for i in 4:  # 第 1、3 回合返，第 2、4 回合不返
				lg.turn = 10 + i
				if not u.is_state_affected(266):
					u.add_state(266)
				out.append([_gain(lg, u, 2613, lg.enemies[0]), u.is_state_affected(266)])
			return out,
			func(a, b): return a[0] == b[0] and not a[1] and range(4).all(func(i): return b[2 + i][1] == false and a[2 + i][1] == (i % 2 == 0) and _near(a[2 + i][0] - b[2 + i][0], 10.0 if i % 2 == 0 else 0.0, 0.0)), troop)
	# 和弱者专属词条「醉步」一起：两份用光之后只返 1 份，多出来的那一段照打一次
	_four("74_drunk", 74, [2611, 2612, 2613, 2619], func(lg):
		var u = lg.state.actor(74)
		_weak(u, "w74")
		u.add_state(266)
		XTianqiWeakB5A._stock(lg, u, "w74").extra = 1
		var had := XTianqiWeakB5A.calm(lg, u)
		var logs: Array = lg.act(u, _sk(2613), lg.enemies[0])
		return [had, XTianqiWeakB5A.calm(lg, u), JSON.stringify(logs.map(func(x): return x.get("text", "") if x is Dictionary else "")).count("一并砸出")],
		func(a, b): return a == [2, 1, 1] and b == [2, 0, 1])


## 给一条弱者专属词条
func _weak(a: XActor, key: String) -> void:
	var e: Dictionary = XTianqiWeakAffix.data().get("entries", {}).get(key, {}).duplicate(true)
	e.enabled = true
	XTianqiWeakAffix.test_entries[key] = e
	a.keep_unequippable = true
	var inst: Dictionary = a.equips[0].duplicate(true) if a.equips[0] is Dictionary else {"kind": "weapon", "base": 1, "etypeId": 1, "name": "测试兵器", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "wtypeId": 1}
	inst[XTianqiWeakAffix.ITEM_KEY] = {"key": key}
	a.equips[0] = inst
	a.param_mark_dirty()
	a.param_refresh()


func _t82() -> void:
	_four("82_shift", 82, [4938, 4949], func(lg):
		var u = lg.state.actor(82)
		var has: bool = lg.battle_skills(u).any(func(k): return int(k.id) == 11715)
		var seen := func(rate: float) -> int:
			u.hp = u.mhp * rate
			return int(lg.change_to(u, _sk(4938)).id)
		var plain := [1.0, 0.7, 0.4, 0.2].map(seen)
		var next := []
		for r in [1.0, 0.7, 0.4, 0.2]:
			lg.turn += 1
			u.hp = u.mhp * r
			u.cooldowns.clear()
			lg.current_order.clear()
			lg.act(u, _sk(11715), u)
			u.cooldowns.clear()  # 冷却被别的效果刷掉，这回合也不能再放
			next.append([seen.call(r), lg.current_order.count(u), lg.can_use(u, _sk(11715)), u.is_state_affected(Fx.ST_SEASON)])
		u.hp = u.mhp
		var cast: Array = lg.act(u, _sk(4938), lg.enemies[0]).filter(func(x): return x is Dictionary and str(x.get("type", "")) == "action").map(func(x): return int(x.skill.id))
		lg.end_turn()
		lg.start_turn()
		return [has, plain, next, cast, seen.call(1.0), u.is_state_affected(Fx.ST_SEASON), lg.can_use(u, _sk(11715))],
		func(a, b): return a[0] and not b[0] and a[1] == [4938, 4939, 4940, 4941] and a[2] == [[4939, 1, false, true], [4940, 1, false, true], [4941, 1, false, true], [4938, 1, false, true]] \
			and a[4] == 4938 and not a[5] and a[6] and b[2].map(func(x): return x[0]) == b[1] and b[2].all(func(x): return not x[3]))


func _t109() -> void:
	var learn := [5762, 5763, 5764]
	_four("109_chain", 109, learn, func(lg):
		var u = lg.state.actor(109)
		var e = lg.enemies[0]
		var out := []
		for sid in [5762, 5762, 5764, 5762, 5762, 5763, 5762, 5762, 2, 5762]:
			out.append(_gain(lg, u, sid, e))
		return out, func(a, b): return range(10).map(func(i): return snappedf(a[i] - b[i], 1.0)) == [0.0, 10.0, 0.0, 20.0, 20.0, 0.0, 0.0, 10.0, 0.0, 0.0])
	# 打空：算次数，不回 TP
	_four("109_miss", 109, learn, func(lg):
		var u = lg.state.actor(109)
		var e = lg.enemies[0]
		_gain(lg, u, 5762, e)
		var miss := _sk(5762).duplicate(true)
		miss.successRate = 0
		u.tp = 0.0
		lg.act(u, miss, e)
		var none: float = u.tp
		return [none, _gain(lg, u, 5762, e)], func(a, b): return a[0] == b[0] and _near(a[1] - b[1], 20.0, 0.0))


func _t122() -> void:
	var learn := [6021, 6022, 6023, 6024, 6025, 6026, 6027]
	for troop in [2, BOSS_TROOP]:
		_four("122_free_%d" % troop, 122, learn, func(lg):
			var u = lg.state.actor(122)
			var e = lg.enemies[0]
			var out := []
			for sid in [6022, 6023, 6024]:
				out.append(_tp_of(lg, u, 6025))
				_act(lg, u, sid, e)
			out.append([_tp_of(lg, u, 6025), _tp_of(lg, u, 6027), _tp_of(lg, u, 6022)])
			u.tp = 0.0
			out.append(lg.can_use(u, _sk(6025)))
			lg.act(u, _sk(6025), e)
			out.append(u.tp >= 0.0)
			out.append(_tp_of(lg, u, 6025))
			for sid in [6022, 6023, 6022, 6023]:  # 重复同一招从这招重新数
				_act(lg, u, sid, e)
			out.append(_tp_of(lg, u, 6025))
			_act(lg, u, 2)
			_act(lg, u, 6024, e)
			out.append(_tp_of(lg, u, 6025))
			return out, func(a, b): return a.slice(0, 3) == b.slice(0, 3) and a[3][0] == 0 and a[3][1] == 0 and a[3][2] == b[3][2] and b[3][2] > 0 and a[4] and not b[4] and a[6] == b[6] and a[6] > 0 and a[7] == b[7] and a[8] == 0 and b[8] > 0, troop)


func _t148() -> void:
	for troop in [2, BOSS_TROOP]:
		_four("148_cut_%d" % troop, 148, [10551, 10540, 10528, 10539], func(lg):
			var u = lg.state.actor(148)
			var out := [_tp_of(lg, u, 10540)]
			for i in 4:
				_act(lg, u, 10551, lg.enemies[0])
				out.append(_tp_of(lg, u, 10540))
			out.append_array([_tp_of(lg, u, 10528), _tp_of(lg, u, 10539), _tp_of(lg, u, 10551)])
			_act(lg, u, 10540, lg.enemies[0])
			out.append(_tp_of(lg, u, 10540))
			return out, func(a, b): return range(9).map(func(i): return b[i] - a[i]) == [0, 10, 20, 30, 30, 30, 30, 0, 0] and b[0] > 30, troop)


func _t149() -> void:
	var f := func(seq: Array) -> Callable:
		return func(lg):
			var u = lg.state.actor(149)
			var out := []
			for sid in seq:
				_act(lg, u, sid, lg.enemies[0])  # 会清冷却，下面当场量
				u.cooldowns[9959] = 3.0
				u.cooldowns[9960] = 6.0
				u.mp = u.mmp
				u.tp = 100.0
			u.cooldowns[9959] = 3.0
			lg.act(u, _sk(9956), lg.enemies[0])
			return [u.cooldown_left(9959), u.cooldown_left(9960)]
	var learn := [9954, 9956, 9957, 9959, 9960, 9961, 9964, 9965, 9966, 9967]
	for troop in [2, BOSS_TROOP]:
		_four("149_three_%d" % troop, 149, learn, f.call([9954, 9961]), func(a, b): return b == [3, 6] and a == [2, 5], troop)
	# 单放同一种法术，中间夹普攻、防御，都不算换（核查 P1-1 的那串出招）；最后换一种，也才第 2 次
	_four("149_between", 149, learn, func(lg):
		var u = lg.state.actor(149)
		var out := []
		for sid in [9954, 1, 9954, 2, 9954, 1, 9954, 9956]:
			u.cooldowns.clear()
			u.cooldowns[9959] = 3.0
			u.cooldowns[9960] = 6.0
			u.mp = u.mmp
			u.tp = 100.0
			lg.act(u, _sk(sid), lg.enemies[0])
			out.append([u.cooldown_left(9959), u.cooldown_left(9960)])
		return out, func(a, b): return a == b and a.all(func(x): return x == [3, 6]))
	_four("149_same", 149, learn, f.call([9954, 9954]), func(a, b): return a == b)
	_four("149_card", 149, learn, f.call([9967]), func(a, b): return a == b)  # 钢琴卡只算起手 1 次，加上飓风才 2 次
	_four("149_card3", 149, learn, f.call([9967, 9954]), func(a, b): return b == [3, 6] and a == [2, 5])


func _t176() -> void:
	_four("176_free", 176, [], func(lg):
		var u = lg.state.actor(176)
		for w in ["sword", "bow", "shield"]:
			for k in ["huawu.", "yiwu."]:
				var sid := XTusu.skill_id(k + w)
				if not u.skill_ids.has(sid):
					u.learn_skill(sid)
		lg.start_turn()
		lg.act(u, XDB.rec("Skills", XTusu.skill_id("huawu.sword")), lg.state.actor(13))
		var bound := XBinding.is_bound(u)
		var out := [bound]
		for i in 2:
			lg.turn += 1
			lg.current_order.clear()
			var want: String = ["bow", "shield"][i]
			var ok: bool = lg.can_use(u, XDB.rec("Skills", XTusu.skill_id("yiwu." + want)))
			lg.act(u, XDB.rec("Skills", XTusu.skill_id("yiwu." + want)), u)
			out.append([ok, lg.current_order.count(u), str(XTusu.data(u).reserve), lg.can_use(u, XDB.rec("Skills", XTusu.skill_id("yiwu.sword"))), lg.can_use(u, XDB.rec("Skills", XTusu.skill_id("yiwu.book")))])
			lg.current_order.clear()
			lg.act(u, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), u)
			out.append(lg.current_order.count(u))
		return out, func(a, b): return a[0] and b[0] and a[1] == [true, 1, "bow", false, false] and a[3] == [true, 1, "shield", false, false] and a[2] == 0 and b[1][1] == 0 and b[1][0] and b[1][3])


# ---- E 类 ----

## 记录里某一招放了几次
func _cast_n(logs: Array, sid: int) -> int:
	return logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "action" and int(x.get("skill", {}).get("id", 0)) == sid).size()


## 某一招每段打掉多少（平均）
func _each(logs: Array, sid: int, t) -> float:
	var h := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and int(x.get("skill", {}).get("id", 0)) == sid and is_same(x.get("target"), t)).map(func(x): return float(x.get("hp", 0.0)))
	return h.reduce(func(a, b): return a + b, 0.0) / maxf(1.0, h.size())


## 朵莉亚有两件，都摘
func _strip(a: XActor) -> void:
	super(a)
	if int(a.actor_id) == 96:
		for i in a.equips.size():
			if a.equips[i] is Dictionary and str(a.equips[i].get("kind", "")) == "armor" and int(a.equips[i].get("base", 0)) in [4558, 3834]:
				a.equips[i] = null
		a.refresh_passive()
		a.param_mark_dirty()


func _t85() -> void:
	_four("85_core", 85, [], func(lg):
		var u = lg.state.actor(85)
		var m = lg.state.actor(13)
		if not u.is_state_affected(1306):
			u.add_state(1306)
		var out := []
		for r in [0.5, 0.0]:  # 半血；只剩 1 点
			u.hp = maxf(1.0, floorf(u.mhp * r))
			m.hp = floorf(m.mhp * 0.5)
			var was := [float(u.hp), float(m.hp)]
			var cut := [0.0, 0.0]
			for row in lg.end_turn():
				if row is Dictionary and int(row.get("state", 0)) == 1306:
					cut[0 if is_same(row.get("target"), u) else 1] += 1.0
			out.append([snappedf((was[0] - u.hp) / was[0], 0.001), snappedf((was[1] - m.hp) / was[0], 0.001), u.hp >= 1.0, cut])
		return out, func(a, b): return b[0][1] > 0.03 and a[0][1] <= 0.0 and _near(a[0][0] - b[0][0], 0.05, 0.0) == true and absf(a[0][0] - b[0][0] - 0.05) < 0.003 and a[1][2] and b[1][2])


	# 自扣是代价：扣穿自己的护盾（原生盾、期限盾各一次）不算「被打破」，坚不可摧不触发；不戴时照原样触发。戴着被敌人打穿照样触发
	for kind in ["native", "ledger"]:
		_four("85_shield_%s" % kind, 85, [], func(lg):
			var u = lg.state.actor(85)
			var Sig := XTianqiRunewordSigs
			Sig._store(lg).actor_sig[u] = "shield_hold"
			if not u.is_state_affected(1306):
				u.add_state(1306)
			var give := func() -> void:
				if kind == "native":
					u.add_shield(500.0)
					Sig.on_shield_granted(u, u)
				else:
					XShieldLedger.grant(u, "t1028", 500.0, 9.0, 85)
			var broke := func() -> int: return int(Sig.stats(lg).get("shield_hold", 0))
			give.call()
			var was: float = u.hp
			lg.end_turn()
			var n: int = broke.call()
			var out := [n, u.hp < was, float(u.shield) + XShieldLedger.amount(u)]
			lg.start_turn()
			give.call()
			_foe(lg, 1e5, u)
			return out + [broke.call() - n], func(a, b): return a == [0, true, 0.0, 1] and b == [1, true, 0.0, 1])


func _t96() -> void:
	_four("96_pool", 96, [8152], func(lg):
		var u = lg.state.actor(96)
		var out := []
		for i in 2:
			_act(lg, u, 8152)
			out.append(lg.actors.map(func(x): return int(x.state_turns.get(1121, 0))))
		return out, func(a, b): return b == [[3, 3], [3, 3]] and a == [[4, 4], [4, 4]])
	WHO[96] = 3834
	# 不造成伤害的寒冰招不算
	_four("96_no_damage", 96, [8150, 8152], func(lg):
		var m = lg.state.actor(13)
		for a in lg.actors:
			lg._state_add(a, 1121)
		return [_cast_n(lg.act(m, _plain(3), lg.enemies[0]), 8151), _cast_n(lg.act(m, _plain(3, 1), lg.enemies[0]), 8151)],
		func(a, b): return a == [0, 1] and b == [0, 0])
	for troop in [2, BOSS_TROOP]:
		_four("96_song_%d" % troop, 96, [8150, 8152], func(lg):
			var u = lg.state.actor(96)
			var m = lg.state.actor(149)
			var e = lg.enemies[0]
			var out := [_cast_n(_act(lg, m, 9954, e), 8151)]  # 没有泳池
			u.add_state(1121)
			out.append(_cast_n(_act(lg, m, 9961, e), 8151))  # 火招
			out.append(_cast_n(_act(lg, m, 1, e), 8151))  # 普攻
			out.append(_cast_n(_act(lg, m, 9954, e), 8151))
			out.append(_cast_n(_act(lg, m, 9954, e), 8151))  # 同回合第二次
			out.append(_cast_n(_act(lg, u, 8150, e), 8151))  # 自己放的不算（欢歌本来就带一次）
			lg.turn += 1
			out.append(_cast_n(_act(lg, m, 9954, e), 8151))
			return out, func(a, b): return a.slice(0, 3) == [0, 0, 0] and a[3] == 1 and a[4] == 0 and a[5] == b[5] and a[6] == 1 and b[3] == 0 and b[6] == 0, troop, [149])
	WHO[96] = 4558


func _t101() -> void:
	for troop in [2, BOSS_TROOP]:
		_four("101_twin_%d" % troop, 101, [5576, 5577, 5579], func(lg):
			var u = lg.state.actor(101)
			var e = lg.enemies[0]
			Dice.crit = 0.0
			lg.turn = 5
			var out := [_cast_n(_act(lg, u, 5576, e), 5577)]
			Dice.crit = 1.0
			for t in [5, 5, 7, 8]:
				lg.turn = t
				out.append(_cast_n(_act(lg, u, 5576, e), 5577))
			Dice.crit = -1.0
			return out, func(a, b): return a == [0, 1, 0, 0, 1] and b == [0, 0, 0, 0, 0], troop)


func _t104() -> void:
	for sid in [7485, 7508]:
		for troop in [2, BOSS_TROOP]:
			_four("104_chain_%d_%d" % [sid, troop], 104, [7485, 7508], func(lg):
				var u = lg.state.actor(104)
				var e = lg.enemies[0]
				Dice.crit = 0.0
				var out := []
				for v in [9, 10]:
					lg.state.set_variable(1165, v)
					var logs := _act(lg, u, sid, e)
					out.append([_cast_n(logs, 7486), _cast_n(logs, 7487), int(lg.state.variable(1165)), snappedf(_each(logs, 7486, e) / maxf(1.0, _each(logs, sid, e)), 0.01)])
				Dice.crit = -1.0
				return out, func(a, b): return a[0] == b[0] and a[0][0] == 0 and a[0][2] > 9 and a[1].slice(0, 3) == [1, 1, 5] and absf(a[1][3] - 0.5) < 0.05 and b[1][0] == 0 and b[1][2] > 10, troop)


func _t115() -> void:
	_four("115_star", 115, [5757, 5758], func(lg):
		var u = lg.state.actor(115)
		var e = lg.enemies[0]
		var o = lg.enemies[1]
		var rate := func(t): return snappedf(lg.item_cri_raw(u, _sk(5757), t), 0.001)
		var base := [rate.call(e), rate.call(o)]
		lg.turn = 5
		_act(lg, u, 5758, e)
		var out := [snappedf(rate.call(e) - base[0], 0.001), snappedf(rate.call(o) - base[1], 0.001), int(u.state_turns.get(Fx.ST_STAR, 0))]
		_act(lg, u, 5757, o)
		out.append(u.is_state_affected(Fx.ST_STAR))
		_act(lg, u, 5757, e)
		out.append(u.is_state_affected(Fx.ST_STAR))
		for t in [8, 9]:
			lg.turn = t
			_act(lg, u, 5758, e)
			out.append(u.is_state_affected(Fx.ST_STAR))
		return out, func(a, b): return a == [0.5, 0.0, 2, true, false, false, true] and b == [0.0, 0.0, 0, false, false, false, false])
	_four("115_miss", 115, [5757, 5758], func(lg):  # 流星锤打空：不挂星锤印
		var u = lg.state.actor(115)
		var k := _sk(5758).duplicate(true)
		k.successRate = 0
		lg.act(u, k, lg.enemies[0])
		return u.is_state_affected(Fx.ST_STAR), func(a, b): return not a and not b)
	_four("115_boss", 115, [5757, 5758], func(lg):
		var u = lg.state.actor(115)
		var was: float = lg.item_cri_raw(u, _sk(5757), lg.enemies[0])
		_act(lg, u, 5758, lg.enemies[0])
		return snappedf(lg.item_cri_raw(u, _sk(5757), lg.enemies[0]) - was, 0.001), func(a, b): return a == 0.5 and b == 0.0, BOSS_TROOP)


func _t119() -> void:
	for troop in [2, BOSS_TROOP]:
		_four("119_tp_%d" % troop, 119, [], func(lg):
			var u = lg.state.actor(119)
			var m = lg.state.actor(13)
			var out := []
			var hit := func(t, scope: int) -> void:
				m.tp = 0.0
				_foe(lg, 500.0, t, scope, 1, 3)
				out.append(snappedf(m.tp, 0.1))
			lg.turn = 5
			hit.call(u, 1)
			u.shield = 1e9  # 只掉护盾
			hit.call(u, 1)
			hit.call(u, 1)  # 本回合第三次
			lg.turn = 6
			hit.call(m, 1)  # 打的不是她
			hit.call(u, 2)
			return out, func(a, b): return range(5).map(func(i): return snappedf(a[i] - b[i], 1.0)) == [5.0, 5.0, 0.0, 0.0, 5.0], troop)
	var lg := _fight(119, "on")
	Fx.after_hp(lg, lg.enemies[0], lg.state.actor(119), 100.0, 0.0, false)
	_check("119_burn_no", not Fx.fx(lg).has("anon"))
	_knight(lg, lg.state.actor(119), 100.0)  # 四骑士打的也算挨打
	_check("119_knight", Fx.fx(lg).has("anon"))


## 必中、单体的一招（借「三魔术」的壳，不带公共事件）；kind 0＝不造成伤害
func _plain(elem := 0, kind := 0) -> Dictionary:
	var k: Dictionary = _sk(206).duplicate(true)
	k.effects = []
	k.hitType = 0
	k.mpCost = 0
	k.damage.type = kind
	k.damage.elementId = elem
	return k


func _t127() -> void:
	# 打出伤害的招才算：纯减益、功能招打中带狐火的目标不追加，也不占这回合的一次
	_four("127_no_damage", 127, [5724, 5725, 5735], func(lg):
		var m = lg.state.actor(13)
		var e = lg.enemies[0]
		e.state_ids.append(1527)
		e.state_turns[1527] = 9
		return [_cast_n(lg.act(m, _plain(), e), 5725), _cast_n(lg.act(m, _plain(0, 1), e), 5725)],
		func(a, b): return a == [0, 1] and b == [0, 0])
	for troop in [2, BOSS_TROOP]:
		_four("127_all_in_%d" % troop, 127, [5724, 5725, 5735], func(lg):
			var u = lg.state.actor(127)
			var m = lg.state.actor(13)
			var e = lg.enemies[0]
			var one := func(who, sid: int) -> int:
				return _cast_n(_act(lg, who, sid, e), 5725)
			var out := [one.call(m, 1)]
			if not e.state_ids.has(1527):
				e.state_ids.append(1527)
			e.state_turns[1527] = 1
			u.tp = 0.0
			var logs := _act(lg, m, 1, e)
			out.append_array([_cast_n(logs, 5725), _cast_n(logs, 5735), u.tp, e.state_turns.get(1527, 0), one.call(m, 1)])
			lg.turn += 1
			out.append(one.call(u, 5724))
			out.append(one.call(m, 1))
			return out, func(a, b): return a == [0, 1, 0, 0.0, 1, 0, 1, 1] and b == [0, 0, 0, 0.0, 1, 0, 1, 0], troop)  # 第 7 个是她自己放狐火本来就带的那一次


## 三个可净化、2 种回合以上、不封行动的减益
func _debuffs() -> Array:
	var ids := []
	for i in range(2, 2000):
		if XTianqiSuits.cleanseable_debuff(i) and int(XDB.rec("States", i).get("autoRemovalTiming", 0)) == 2 and int(XDB.rec("States", i).get("restriction", 0)) == 0:
			ids.append(i)
		if ids.size() >= 3:
			break
	return ids


func _t130() -> void:
	var ids := _debuffs()
	_four("130_clean", 130, [5658], func(lg):
		var u = lg.state.actor(130)
		var m = lg.state.actor(13)
		for x in [u, m]:
			for i in 3:
				x.add_state(ids[i])
				x.state_turns[ids[i]] = [2, 5, 5][i]
		var had := [u, m].map(func(x): return ids.filter(func(i): return x.is_state_affected(i)).size())
		_act(lg, u, 5658)
		return [had, [u, m].map(func(x): return ids.filter(func(i): return x.is_state_affected(i)))],
		func(a, b): return a[0] == [3, 3] and b[1] == [ids, ids] and a[1] == [ids, [ids[0], ids[2]]])


func _cards() -> void:
	for on in [true, false]:
		_sw(on)
		_state([13])
		var bad := []
		for id in WHO:
			var note := str(XTianqiSkills.gear_view(XDB.rec("Armors", WHO[id]).merged({"kind": "armor", "base": WHO[id]})).note)
			var want: Array = XTianqiSkills.data().tune.T1022.gear["armor:%d" % WHO[id]].desc
			if want.all(func(x): return note.contains(x)) != on or note.contains("暂未实装"):
				bad.append([id, note.right(200)])
		_check("cards_%s" % on, bad.is_empty(), bad)
	_sw(true)
	for st in [Fx.ST_SEASON, Fx.ST_STAR]:
		var r := XDB.rec("States", st)
		_check("state_%d" % st, str(r.name) != "" and str(r.note).contains(str(XTianqiSkills.data().states[str(st)].state_note)) and bool(r.removeAtBattleEnd), [r.name, r.iconIndex])
	# 全 34 件 T1022 实装专属法宝实机卡面逐件核对（含日轮刀 4528、般若 3834、止戈环 4047 未进化与 60 级进化双态；第 35 件存护的坚墙 4973 启封不装）
	var s_card := _state([13, 82, 176])
	var gear_map: Dictionary = XTianqiSkills.data().tune.T1022.gear
	var card_text := func(it: Dictionary) -> String:
		return JSON.stringify(XTianqiGearCard.build(it))
	var card_bad := []
	var probes := {
		4528: "交替施放「日之呼吸」与「水之呼吸」主动伤害技能时，此技能伤害 +15%",
		4526: "下次「灵狐之箭」必定暴击",
		4567: "施放「弹跳水疗法·治」后",
		3638: "按目标实际扣除生命的 50% 为其施加护盾",
		4556: "全队额外获得自身最大生命 8% 护盾并回复 5 TP",
		4568: "按实际扣除生命的 50% 获得护盾",
		4570: "对击破者反击 1 次「基础重鼓」",
		123: "获得最大生命 12% 的护盾",
		1905: "下次受击承伤 −25%",
		4518: "闪避攻击时回复 15 TP",
		4522: "受致命伤时保留 1 点生命",
		4559: "我方全队此次承伤 −15%",
		4527: "闪避下次非必中单体攻击",
		4571: "所受单体直接伤害的 30% 转由",
		4576: "所受单体伤害 −15%",
		119: "下次受敌方攻击承伤 −40%",
		120: "耗尽全部火力值复活并回复最大生命 30%",
		125: "本场首次倒下时复活并回复最大生命 30%",
		3832: "回复 1 份「凝神」与 10 TP",
		3639: "战斗中习得「移时」：切换至下一季节直至回合末",
		4573: "第 3 次起额外回复 20 TP",
		4575: "下次 50 TP 以上的刀招不消耗 TP",
		139: "TP 消耗 −10（上限 −30",
		138: "剩余冷却 −1 回合",
		4047: "武具态下，每回合首次「易武」不消耗行动（武相仍于下回合切换）",
		4515: "不再扣除队友生命，改为仅扣除",
		4558: "开启的「泳池」持续回合 +1",
		3834: "「泳池」期间，队友主动施放寒冰技能后，追加 1 次「欢歌·再施放」（每回合限 1 次，不触发其他追加）",
		4560: "追加 1 次「双蛟逐月」",
		3550: "依次追加「红尘一步·红尘轮回」与「红尘一步·回旋天地」",
		4561: "暴击率 +50%（持续 2 回合",
		4566: "全队回复 5 TP",
		4562: "追加 1 次「全力以赴」",
		4569: "额外为每名队友清除 1 个剩余回合最长的可净化减益",
	}
	for gk in gear_map:
		var aid := int(str(gk).get_slice(":", 1))
		var txt: String = card_text.call(XGear.template("armor", aid))
		var want_s: String = str(probes.get(aid, ""))
		if want_s == "" or not txt.contains(want_s):
			card_bad.append([aid, want_s, txt.left(260)])
	# 止戈环 4047：60 级进化成「太初五兵环」后同样保留 T1022 易武特效
	s_card.actor(176).change_level(60)
	var evo_txt: String = card_text.call(XGear.template("armor", 4047))
	if not evo_txt.contains(probes[4047]) or not evo_txt.contains("剑气纵横"):
		card_bad.append(["4047_evolved", evo_txt.left(260)])
	_check("all_34_real_cards", gear_map.size() == 34 and probes.size() == 34 and card_bad.is_empty(), card_bad)
	# 关 TUNE_T1022 后日轮刀、般若、止戈环实机卡面干净回退
	_sw(false)
	var off_bad := []
	for aid in [4528, 3834, 4047]:
		var txt_off: String = card_text.call(XGear.template("armor", aid))
		if txt_off.contains(probes[aid]):
			off_bad.append([aid, txt_off.left(200)])
	_sw(true)
	_check("real_cards_t1022_off", off_bad.is_empty(), off_bad)
	# 11715「移时」进 82 号分组后：等级分类、两轴类别、技能卡片正常，且不会进技能等级随机词条池
	var a82 := s_card.actor(82)
	var sk11715 := XDB.rec("Skills", 11715)
	XHelpCard.cost_actor = a82
	var sk_card := XHelpCard.skin_card_data(XHelpCard.content(sk11715, "skill", false, 300.0), sk11715, a82)
	XHelpCard.cost_actor = null
	var tag11715 := XTianqiSkillCategory.tag_parts(a82, sk11715)
	var p82 := XTianqiSkillAffix.pool(82).map(func(r): return int(r[0]))
	_check("shift_11715_level_cat_affix",
		XTianqiSkillLevel.type_of(a82, 11715) == "功能"
		and XTianqiSkillCategory.tier_of(a82, 11715) == "fanji"
		and XTianqiSkillCategory.role_of(a82, 11715) == "support"
		and str(tag11715.get("line", "")) == "凡技 · 辅助 · 自身"
		and JSON.stringify(sk_card).contains("切换至下一季节")
		and not p82.has(11715),
		[XTianqiSkillLevel.type_of(a82, 11715), XTianqiSkillCategory.tier_of(a82, 11715), XTianqiSkillCategory.role_of(a82, 11715), tag11715.get("line", ""), p82])


func _fresh() -> void:
	var lg := _fight(148, "on", [10551, 10540])
	var u := lg.state.actor(148)
	var full := _tp_of(lg, u, 10540)
	_act(lg, u, 10551, lg.enemies[0])
	var less := _tp_of(lg, u, 10540)
	var again := XBattleLogic.new()
	again.setup(2, lg.state, XBattleRandom.create("0000000000000851"))
	_check("fresh_fight", less == full - 10 and _tp_of(again, u, 10540) == full, [full, less])
	var s2 := XState.from_dict(JSON.parse_string(JSON.stringify(lg.state.to_dict())))
	XState._become_current(s2)
	_check("save_load", Fx.worn(s2.actor(148), 148) and not Fx.worn(s2.actor(13), 148))


## 回响多放一遍：计数、返还都只算一次
func _echo() -> void:
	Dice.echo = true
	_four("echo_148", 148, [10551, 10540], func(lg):
		var u = lg.state.actor(148)
		var full := _tp_of(lg, u, 10540)
		var n: int = _echo_cast(lg, 148, 10551)[0]
		return [n, full - _tp_of(lg, u, 10540)], func(a, b): return a == [1, 10] and b == [1, 0])
	_four("echo_122", 122, [6022, 6023, 6025], func(lg):
		var u = lg.state.actor(122)
		var n: int = _echo_cast(lg, 122, 6022)[0] + _echo_cast(lg, 122, 6023)[0]
		return [n, (lg.get_meta("relic_fx") as Dictionary).get("blades", []) if lg.has_meta("relic_fx") else []], func(a, b): return a == [2, [6022, 6023]] and b == [2, []])
	_four("echo_109", 109, [5762], func(lg):
		var u = lg.state.actor(109)
		var n: int = _echo_cast(lg, 109, 5762)[0]
		_echo_on(u)
		u.tp = 0.0
		lg.act(u, _sk(5762), lg.enemies[0])
		return [n, snappedf(u.tp, 1.0)], func(a, b): return a[0] == 0 and b[0] == 0 and a[1] - b[1] == 10.0)  # 铁肘带回能，本来就不回响
	_four("echo_74", 74, [2613], func(lg):
		var u = lg.state.actor(74)
		u.add_state(266)
		var n: int = _echo_cast(lg, 74, 2613)[0]
		return [n, u.state_ids.count(266)], func(a, b): return a == [1, 1] and b == [1, 0])
	_four("echo_149", 149, [9954, 9956, 9959, 9961], func(lg):
		var n: int = _echo_cast(lg, 149, 9954)[0] + _echo_cast(lg, 149, 9961)[0]
		return [n, int(Fx.fx(lg).get("spells", 0))], func(a, b): return a == [2, 2] and b == [2, 0])
	Dice.crit = 1.0
	_four("echo_101", 101, [5576, 5577, 5579], func(lg):
		var u = lg.state.actor(101)
		_echo_on(u)
		var logs := _act(lg, u, 5576, lg.enemies[0])
		return [_cast_n(logs, 5576), _cast_n(logs, 5577)], func(a, b): return a[1] == 1 and b[1] == 0 and a[0] == b[0])
	Dice.crit = -1.0
	_four("echo_104", 104, [7485], func(lg):
		var u = lg.state.actor(104)
		_echo_on(u)
		lg.state.set_variable(1165, 10)
		var logs := _act(lg, u, 7485, lg.enemies[0])
		return [_cast_n(logs, 7486), _cast_n(logs, 7487), int(lg.state.variable(1165))], func(a, b): return a == [1, 1, 5] and b[0] == 0)
	_four("echo_127", 127, [5725], func(lg):
		var u = lg.state.actor(127)
		var m = lg.state.actor(13)
		var e = lg.enemies[0]
		_echo_on(u)
		_echo_on(m)
		e.state_ids.append(1527)
		e.state_turns[1527] = 2
		return _cast_n(_act(lg, m, 1, e), 5725), func(a, b): return a == 1 and b == 0)
	_four("echo_96", 96, [], func(lg):
		lg.state.actor(96).add_state(1121)
		_echo_on(lg.state.actor(149))
		var logs := _act(lg, lg.state.actor(149), 9954, lg.enemies[0])
		return [_cast_n(logs, 9954), _cast_n(logs, 8151)], func(a, b): return a == [2, 0] and b == [2, 0], 2, [149])  # 戴的是奇迹朵朵：不跟唱
	WHO[96] = 3834
	_four("echo_96_song", 96, [], func(lg):
		lg.state.actor(96).add_state(1121)
		_echo_on(lg.state.actor(149))
		var logs := _act(lg, lg.state.actor(149), 9954, lg.enemies[0])
		return [_cast_n(logs, 9954), _cast_n(logs, 8151)], func(a, b): return a == [2, 1] and b == [2, 0], 2, [149])
	WHO[96] = 4558
	_four("echo_115", 115, [5757, 5758], func(lg):
		var u = lg.state.actor(115)
		_echo_on(u)
		_act(lg, u, 5758, lg.enemies[0])
		var had: bool = u.is_state_affected(Fx.ST_STAR)
		var logs := _act(lg, u, 5757, lg.enemies[0])
		return [had, _cast_n(logs, 5757), u.is_state_affected(Fx.ST_STAR)], func(a, b): return a[0] and not b[0] and a[1] == b[1] and not a[2])
	var ids := _debuffs()
	_four("echo_130", 130, [5658], func(lg):
		var u = lg.state.actor(130)
		var m = lg.state.actor(13)
		_echo_on(u)
		for x in ids:
			m.add_state(x)
		var logs := _act(lg, u, 5658)
		return [_cast_n(logs, 5658), ids.filter(func(i): return m.is_state_affected(i)).size()], func(a, b): return a[1] == 2 and b[1] == 3)
	Dice.echo = false


# ---- 四骑士打人也跑挨打方「受击后」的状态脚本（甲类） ----

const KNIGHT_CAST := {"death": ["holy_sword", 1, 3], "war": ["crackle", 1, 3], "famine": ["landing", 1, 1], "plague": ["bash", 1, 1]}


## 真的四骑士战：本人＋曹操那位队友，血给足
func _knight_fight(line: String, id: int, learn := [], line_up := [], relic := 0) -> XBattleLogic:
	var s: XState = _logic([id, 13] + line_up, {id: learn}).state
	XState.current = s
	var me := s.actor(id)
	for i in me.equips.size():  # 自带的本命法宝先摘下
		if me.equips[i] is Dictionary and Fx.RELIC.values().has(int(me.equips[i].get("base", 0))):
			me.equips[i] = null
	me.refresh_passive()
	if relic > 0:
		_wear(s, me, relic)
	XTianqiHorsemen.prepare(line, s)
	var lg := Dice.new()
	lg.setup(0, s, XBattleRandom.create("0000000000000850"))
	lg.actors = ([id, 13] + line_up).map(func(x): return s.actor(int(x)))
	for a in lg.actors:  # 不用 recover_all：开战时真挂上的「不死之躯」要留着
		a.add_param(0, 1000000.0)
		a.refresh_resources()
		a.hp = a.mhp
	return lg


## 骑士真放一招。big＝打得死人
func _kcast(lg: XBattleLogic, kind: String, t, big := true, hits := 1, scope := 1) -> Array:
	var kn = lg.enemies[0]
	if big:
		kn.add_param(2, 1e9)
		kn.add_param(4, 1e9)
	var logs := lg.act(kn, XTianqiHorsemen._skill(kind, kind, scope, hits, 1.0, kind == "crackle"), t)
	if big:
		kn.add_param(2, -1e9)
		kn.add_param(4, -1e9)
	return logs


func _knights() -> void:
	# 琴里、伊莉雅的「不死之躯」（胡桃是停用角色）：四条线各打一次，跟普通首领站起来的血一样；第二次就倒下
	for row in [[159, 10052, 2554], [124, 5825, 1580]]:
		var id: int = row[0]
		var base := _fight(id, "bare", [row[1]], BOSS_TROOP)
		var b := base.state.actor(id)
		for x in [1667, 1668]:  # 伊莉雅还有一条「扣血前留 1 点」（react，归 T1031），两边都先拿掉
			base._state_remove(b, x, true)
		if not b.is_state_affected(row[2]):
			base._state_add(b, row[2])
		b.refresh_resources()
		_foe(base, 1e9, b)
		var want := [b.is_alive(), snappedf(b.hp / b.mhp, 0.01), b.is_state_affected(row[2])]
		var got := {}
		for line in KNIGHT_CAST:
			var lg := _knight_fight(line, id, [row[1]])
			var u := lg.state.actor(id)
			for x in [1667, 1668]:
				lg._state_remove(u, x, true)
			u.refresh_resources()
			var had: bool = u.is_state_affected(row[2])  # 开战就带着，不是测试挂的
			if line == "death":
				XTianqiHorsemen.fight(lg).mode = "shadow"  # 神圣剑后面的追加普攻另验，这里不让它掺进来
			var runs := [0]
			XStateEffects.observer = func(phase, sid, holder, _c):
				if phase == "respond" and sid == row[2] and is_same(holder, u):
					runs[0] += 1
			var logs := _kcast(lg, KNIGHT_CAST[line][0], u)
			XStateEffects.observer = Callable()
			var hits := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), u) and str(x.skill.get("tianqi_horseman", "")) == KNIGHT_CAST[line][0]).size()
			var one := [u.is_alive(), snappedf(u.hp / u.mhp, 0.01), u.is_state_affected(row[2])]
			var harmed: bool = not bool(XTianqiHorsemen.fight(lg).get("no_damage", true))
			if id == 159:
				lg.state.set_variable(1510, 0)
			if u.is_alive():
				_kcast(lg, KNIGHT_CAST[line][0], u)
			got[line] = [one, runs[0], hits, harmed, u.is_alive(), had]
		_check("knight_undying_%d" % id, want[0] and got.values().all(func(g): return g[0] == want and g[1] == 1 and g[2] == 1 and g[3] and not g[4] and g[5]), [want, got])
	# 琴里：不死之躯用掉后再倒，火力值复活接得上；没戴法宝就倒
	var fire := []
	for on in [true, false]:
		var lg := _knight_fight("plague", 159, [10052], [], 120 if on else 0)
		var u := lg.state.actor(159)
		lg.state.set_variable(1510, 600)
		var out := []
		for i in 3:
			if u.is_alive():
				_kcast(lg, "bash", u)
			out.append([u.is_alive(), int(lg.state.variable(1510))])
		fire.append(out)
	_check("knight_159_fire", fire == [[[true, 600], [true, 0], [false, 0]], [[true, 600], [false, 600], [false, 600]]], fire)
	# 追加的普攻打倒人：普通首领的强制追加（_force_action）会跑这段脚本，骑士的追加普攻也跑，各跑一遍；第二下就倒
	var follows := []
	for k in [true, false]:
		var lf: XBattleLogic = _knight_fight("death", 124, [5825]) if k else _fight(124, "bare", [5825], BOSS_TROOP)
		var f := lf.state.actor(124)
		for x in [1667, 1668]:
			lf._state_remove(f, x, true)
		if not f.is_state_affected(1580):
			lf._state_add(f, 1580)
		f.refresh_resources()
		var runs := [0]
		XStateEffects.observer = func(phase, sid, holder, _c):
			if phase == "respond" and sid == 1580 and is_same(holder, f):
				runs[0] += 1
		var out := []
		for i in 2:
			if k:
				lf.horseman_strike(lf.enemies[0], f, XTianqiHorsemen._skill("follow", "追加普攻", 1, 1, 1.0, false), 1e9, false)
			else:
				lf.enemies[0].add_param(2, 1e9)
				for n in 20:  # 普攻会打空，打空就再来
					if lf._force_action([0, 0, 1, lf.actors.find(f)], null).any(func(x): return str(x.get("type", "")) == "hit" and not x.missed and not x.evaded):
						break
				lf.enemies[0].add_param(2, -1e9)
			out.append([f.is_alive(), snappedf(f.hp / f.mhp, 0.01), f.is_state_affected(1580), runs[0]])
		XStateEffects.observer = Callable()
		follows.append(out)
	_check("knight_follow_same_as_boss", follows[0] == follows[1] and follows[0][0][0] and not follows[0][0][2] and follows[0][0][3] == 1 and not follows[0][1][0], follows)
	# 存护的坚墙：戴的人倒下后，跟普通首领一个结果
	var wall := []
	for k in [true, false]:
		var lw: XBattleLogic = _knight_fight("plague", 13, [], [14]) if k else _fight(13, "bare", [], BOSS_TROOP, [14])
		var w := lw.state.actor(13)
		var m := lw.state.actor(14)
		lw._state_add(w, 1452)
		for x in [w, m]:
			lw._state_add(x, 1451)
		if k:
			_kcast(lw, "bash", w)
		else:
			_foe(lw, 1e9, w)
		wall.append([w.is_dead(), m.is_state_affected(1451)])
	_check("knight_wall_same_as_boss", wall[0] == wall[1] and wall[0][0], wall)
	# 启封拿不到也穿不上这件（护符栏没有，发的时候换成别的），所以那段脚本不在启封里改
	_check("wall_not_in_tianqi", not XTianqiGear.allows(XDB.rec("Armors", 4973)) and XTianqiSlotSwap.swap(_fight(13, "bare", [], BOSS_TROOP).state, 4973).size() == 3, XDB.rec("Armors", 4973).get("etypeId"))
