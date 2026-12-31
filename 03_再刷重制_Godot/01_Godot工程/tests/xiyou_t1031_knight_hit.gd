extends "res://tests/xiyou_t1020_debuff_luck.gd"
## T1031：四骑士打人，扣血之前的减伤、免伤、反射、反击、反弹跟普通首领同一套。
## 一、没有减伤的人挨打，数和改之前的公式一样。二、名单里每个受击脚本、防御、受伤率：骑士打的折扣＝普通首领打的折扣。
## 三、反击、反射、反弹各真打；生存战锁血不被反弹打穿。四、识破、破产压反击；反弹、反击、反射时不死之躯仍只触发一次（跟 T1028 接在同一处）。五、西游档没有骑士。

const TROOP := 1
# 名单里的 1394 蛤蟆神功不比：反弹量按双方双防之差算，对谁都不一样；启封里 8035 已不挂它（skill_rework 改成真反击）
var sources := [105, 112, 414, 968, 992, 1039, 1060, 1061, 1072, 1103, 1104, 1107, 1108, 1112, 1115, 1187, 1302, 1311, 1341, 1375, 1451,
	1460, 1461, 1462, 1463, 1466, 1469, 1538, 1540, 1668, 1702, 1828, 2007, 2009, 2011, 2026, 2045, 2558, 2561, 2562, 2747, 2775, 2776]


func _run() -> void:
	_same_as_before()
	_compare()
	_counter_reflect()
	_undying_once()
	_marks()
	_same_move()
	_real_turns()
	var failed := results.filter(func(r): return not r.passed)
	for r in failed:
		print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1031_knight_hit", "passed": results.size() - failed.size(), "total": results.size()}))
	get_tree().quit(0 if failed.is_empty() else 1)


func _knight(line: String, mode := "body") -> XBattleLogic:
	var base := _logic(TROOP)
	var s: XState = base.state
	base.end_battle(0)
	for a in s.party:
		s.actor(int(a)).recover_all()
	XTianqiHorsemen.prepare(line, s, mode)
	var lg := XBattleLogic.new()
	lg.setup(0, s)
	lg.turn = 1
	_roll(lg, HIGH)
	return lg


func _skill(magical: bool, elem := 0, kind := "bash") -> Dictionary:
	return XTianqiHorsemen._skill(kind, "试", 1, 1, 1.0, magical, elem)


## 改之前 _strike 的公式
func _before(lg: XBattleLogic, u, t, sk: Dictionary, base: float) -> float:
	var mag := bool(sk.magical)
	var f := XTianqiHorsemen.fight(lg)
	var taken: float = float(XTianqiCombat.taken_parts(t, lg.state).mult) * XTianqiBrand.taken_mult(t, u) * XTianqiWeakB1C.taken_mult(t) * XTianqiSuits.taken_mult(t) * XTianqiSkills.state_taken_mult(t)
	var elem := int(sk.damage.elementId)
	if elem > 0:
		base *= XTianqiHorsemen.elem_calib_pct(f) / 100.0
	var v := XTianqiHorsemen.hit_value(u.mat if mag else u.atk, t.mdf if mag else t.def, base, taken, XTianqiResist.strike_rate(lg, u, t, mag))
	return floorf(v * XTianqiHorsemen.strike_element_rate(t, elem, lg.state)) if elem > 0 else v


func _hurt(lg: XBattleLogic, u, t, sk: Dictionary, base: float) -> float:
	t.recover_all()
	return float(XTianqiHorsemen._strike(lg, u, t, sk, base, false).state_value)  # 扣血前的数；扣血时的一次性减伤（每场第一下）本单没动


func _same_as_before() -> void:
	for line in ["war", "death", "famine", "plague"]:
		for mode in ["body", "shadow", "survival"]:
			var lg := _knight(line, mode)
			var kn = XTianqiHorsemen.fight(lg).knight
			for t in lg.actors:
				for mag in [false, true]:
					for elem in [0, 2, 6, 9]:
						var sk := _skill(mag, elem)
						var base := 3000.0
						t.recover_all()
						var want: float = _before(lg, kn, t, sk, base) * maxf(0.0, t.mdr if mag else t.pdr) * (1.0 / (2.0 * t.grd) if t.is_guard() else 1.0)
						var got := _hurt(lg, kn, t, sk, base)
						_check("same_%s_%s_%d_%s_%d" % [line, mode, t.actor_id, mag, elem], absf(got - want) <= maxf(2.0, want * 0.001), [got, want, t.pdr, t.mdr])
			lg.end_battle(0)


## 普通首领：同样的公式值走正常 apply
func _boss_hurt(lg: XBattleLogic, u, t, magical: bool, base: float) -> float:
	t.recover_all()
	var sk := XTianqiHorsemen.cast_of(_skill(magical))
	sk.erase("tianqi_horseman")
	sk["_raw"] = base
	sk["name"] = "普通首领试招"
	return float(lg.apply(u, sk, t).get("state_value", 0.0))


func _with(t, id: int, on: bool) -> void:
	if on:
		t.state_ids.append(id)
	else:
		t.state_ids.erase(id)
	t.effect_lists.clear()
	t.effect_snapshot_valid = false
	t.param_refresh()


func _compare() -> void:
	var boss := _logic(TROOP)
	boss.turn = 1
	_roll(boss, 0.5)
	var kl := _knight("death")
	_roll(kl, 0.5)
	var kn = XTianqiHorsemen.fight(kl).knight
	var b: XEnemy = boss.enemies[0]
	var idx := 0
	var bt = boss.actors[idx]
	var kt = kl.actors[idx]
	for x in [bt, kt]:
		x.add_param(0, 200000.0)  # 血够厚，取整误差才不混进折扣里
		x.param_refresh()
	var live := []
	boss.set_meta(XTianqiResist.META_FLOOR, 36)
	b.remove_meta(XTianqiResist.META_OUT)
	for id in [0] + sources:
		for mag in [false, true]:
			var rates := []
			var target := 0.0  # 两边先校成挨一样多，再比打折
			for pair in [[boss, b, bt], [kl, kn, kt]]:
				var lg: XBattleLogic = pair[0]
				XState.current = lg.state
				var u = pair[1]
				var t = pair[2]
				u.recover_all()
				XStateEffects.clear_queues()
				var raw := 4000.0
				var plain := _boss_hurt(lg, u, t, mag, raw) if lg == boss else _hurt(lg, u, t, _skill(mag), raw)
				if lg == boss:
					target = plain
				else:
					raw *= target / plain
					plain = target
				if id == 0:
					t.guarding = true
				else:
					_with(t, id, true)
				u.recover_all()
				t.hp = t.mhp
				t.mp = t.mmp
				var was: float = u.hp
				var now := _boss_hurt2(lg, u, t, mag, raw) if lg == boss else _knight_hurt2(lg, u, t, mag, raw)
				var queued := XStateEffects.take_reserves()
				rates.append([snappedf(now / maxf(1.0, plain), 0.01), was > u.hp, queued])
				if id == 0:
					t.guarding = false
				elif t.state_ids.has(id):
					_with(t, id, false)
				for x in t.state_ids.duplicate():
					_with(t, x, false)
			var same: bool = absf(float(rates[0][0]) - float(rates[1][0])) <= 0.02 and rates[0][1] == rates[1][1] and rates[0][2] == rates[1][2]
			_check("source_%d_%s" % [id, "魔" if mag else "物"], same, rates)
			if rates[1] != [1.0, false, []]:
				live.append("%d%s %s" % [id, "魔" if mag else "物", rates[1]])
	print("真改了结算的来源：", live)
	boss.end_battle(0)
	kl.end_battle(0)


func _boss_hurt2(lg, u, t, mag, raw: float) -> float:
	var sk := XTianqiHorsemen.cast_of(_skill(mag))
	sk.erase("tianqi_horseman")
	sk["_raw"] = raw
	return float(lg.apply(u, sk, t).get("state_value", 0.0))


func _knight_hurt2(lg, u, t, mag, raw: float) -> float:
	return float(XTianqiHorsemen._strike(lg, u, t, _skill(mag), raw, false).state_value)


## 临时特性：xparam 5 魔法反射、6 反击
func _trait(t, id: int, v: float) -> void:
	t.set_meta("t1031", true)
	XDB.rec("Classes", int(t.data().classId)).traits.append({"code": 22, "dataId": id, "value": v})
	t.param_refresh()


func _untrait(t) -> void:
	XDB.rec("Classes", int(t.data().classId)).traits.pop_back()
	t.param_refresh()


func _counter_reflect() -> void:
	for mode in ["body", "survival"]:
		for line in ["war", "death", "famine", "plague"]:
			var lg := _knight(line, mode)
			_roll(lg, 0.001)
			var kn = XTianqiHorsemen.fight(lg).knight
			var t = lg.actors[0]
			_trait(t, 6, 1.0)
			var hp: float = kn.hp
			var rows := XTianqiHorsemen._hit(lg, kn, t, _skill(false), 300.0, false)
			_check("counter_%s_%s" % [line, mode], rows.any(func(r): return r.get("type") == "counter") and not XTianqiHorsemen._landed(rows, kn, t) and kn.hp <= hp and kn.hp >= 1.0, [t.cnt, hp, kn.hp])
			_untrait(t)
			_trait(t, 5, 1.0)
			t.hp = t.mhp
			hp = kn.hp
			rows = XTianqiHorsemen._hit(lg, kn, t, _skill(true), 300.0, false)
			_check("reflect_%s_%s" % [line, mode], rows.any(func(r): return r.get("type") == "reflect") and t.hp == t.mhp and kn.hp < hp and kn.hp >= 1.0, [t.mrf, hp, kn.hp])
			_untrait(t)
			# 状态行反弹（五绝神功 1828）：首领减半；生存战留 1 点
			for x in [1828, 1061, 1538]:
				_with(t, x, true)
				t.hp = t.mhp
				if mode == "survival":
					kn.hp = 2.0
				hp = kn.hp
				var r: Dictionary = XTianqiHorsemen._strike(lg, kn, t, _skill(false), 300.0, false)
				var lost: float = hp - kn.hp
				if mode == "survival":
					_check("bounce_lock_%s_%d" % [line, x], kn.hp >= 1.0, kn.hp)
				else:
					_check("bounce_%s_%d" % [line, x], lost > 0.0 and lost <= float(r.hp), [lost, r.hp, r.state_value, t.state_ids, t.shield])
				_with(t, x, false)
				kn.hp = kn.mhp
			lg.end_battle(0)


## 不死之躯（1580 伊莉雅、2554 琴里）遇上打得死人的一下：带反弹时跑一次、站起来、骑士也吃到反弹；
## 反击、反射掉的那下没挨到，不跑，状态留着，下一下真挨到才用掉；用掉以后再挨一下就倒，不再跑
func _undying_once() -> void:
	for line in ["war", "death", "famine", "plague"]:
		for pair in [[1580, "bash"], [2554, "bash"], [1580, "follow"], [2554, "follow"]]:  # 主招、追加普攻
			var sid: int = pair[0]
			var lg := _knight(line)
			_roll(lg, 0.001)
			var kn = XTianqiHorsemen.fight(lg).knight
			var t = lg.actors[0]
			_with(t, 1828, true)
			_with(t, sid, true)
			var runs := [0]
			XStateEffects.observer = func(phase, id, holder, _c):
				if phase == "respond" and id == sid and is_same(holder, t):
					runs[0] += 1
			var out := []
			for row in [["counter", 6, false], ["reflect", 5, true], ["hit", 0, false], ["dead", 0, false]]:
				if int(row[1]) > 0:
					_trait(t, row[1], 1.0)
				if t.is_alive():
					t.hp = t.mhp
				kn.hp = kn.mhp
				XTianqiHorsemen._hit(lg, kn, t, _skill(row[2], 0, pair[1]), 1e5, false)  # 打得死人、弹回去打不死骑士
				if int(row[1]) > 0:
					_untrait(t)
				out.append([row[0], runs[0], t.is_alive(), t.state_ids.has(sid), kn.hp < kn.mhp, t.immortal])
			XStateEffects.observer = Callable()
			var ok: bool = out[0].slice(1, 4) == [0, true, true] and out[1].slice(1, 5) == [0, true, true, true] \
				and out[2].slice(1, 5) == [1, true, false, true] and out[3].slice(1, 3) == [1, false] and out.all(func(r): return not r[5])
			_check("undying_once_%s_%d_%s" % [line, sid, pair[1]], ok, out)
			lg.end_battle(0)


func _marks() -> void:
	var lg := _knight("famine")
	var t = lg.actors[0]
	var m := XTianqiHorsemen._mark(XTianqiHorsemen.fight(lg), t)
	_check("mark_none", XTianqiHorsemen.counter_mult(lg, t) == 1.0)
	m.seen = 2
	_check("mark_seen", is_equal_approx(XTianqiHorsemen.counter_mult(lg, t), 0.67), XTianqiHorsemen.counter_mult(lg, t))
	m.bankrupt = true
	_check("mark_bankrupt", XTianqiHorsemen.counter_mult(lg, t) == 0.0)
	lg.end_battle(0)
	var x := _logic(TROOP, false)
	_check("xiyou_none", not XTianqiHorsemen.active(x) and XTianqiHorsemen.counter_mult(x, x.actors[0]) == 1.0)
	x.end_battle(0)


## 全知全能（2747）：记住的那招（状态 2748 自然消失时记）下回合免疫，换一招照打；暴击只乘一次 1.5
func _same_move() -> void:
	var lg := _knight("war")
	var kn = XTianqiHorsemen.fight(lg).knight
	var t = lg.actors[0]
	t.add_param(0, 200000.0)
	t.param_refresh()
	var a: float = _hurt(lg, kn, t, _skill(false), 3000.0)
	t.recover_all()
	var c: float = float(XTianqiHorsemen._strike(lg, kn, t, _skill(false), 3000.0, true).state_value)
	_check("crit_once", absf(c / a - 1.5) < 0.01, [a, c])
	_with(t, 2747, true)
	var hits := []
	for kind in ["bash", "bash", "crackle"]:
		if hits.size() == 1:
			lg.state.set_variable(1565, lg.state.variable(1566))
		hits.append(float(XTianqiHorsemen._strike(lg, kn, t, _skill(false, 0, kind), 3000.0, false).state_value))
	_check("same_move", hits[0] > 0.0 and hits[1] == 0.0 and hits[2] > 0.0, hits)
	print("全知全能 同招、同招、换招：", hits)
	lg.end_battle(0)


## 整回合真打：满反击、满反射、满反弹都不把骑士的机制打断（阶段、终焉、死期、混子之盾照走，生存战骑士不倒）
func _real_turns() -> void:
	for line in ["war", "death", "famine", "plague"]:
		for mode in ["body", "shadow", "survival"]:
			var lg := _knight(line, mode)
			lg.random.rule = XRandomStream.new()
			var f := XTianqiHorsemen.fight(lg)
			var kn = f.knight
			for a in lg.actors:
				a.add_param(0, 5000000.0)
				a.param_refresh()
				a.recover_all()
				_with(a, 1828, true)
				_trait(a, 6, 0.9)
				_trait(a, 5, 0.5)
			lg.turn = 0
			var kinds := {}
			for _n in range(5):
				if lg.is_won() or lg.is_lost():
					break
				lg.start_turn()
				for _k in range(int(XTianqiHorsemen.action_times(lg, kn))):
					var d := XTianqiHorsemen.decide(lg, kn)
					if d.is_empty() or (d[0] as Dictionary).is_empty():
						continue
					for r in lg.act(kn, d[0], d[1]):
						kinds[str(r.get("type", ""))] = int(kinds.get(str(r.get("type", "")), 0)) + 1
				lg.end_turn()
			_check("turns_%s_%s" % [line, mode], kn.is_alive() and kinds.has("hit") and (kinds.has("counter") or kinds.has("reflect")), [kinds, kn.hp / kn.mhp, lg.turn])
			for a in lg.actors:
				_untrait(a)
				_untrait(a)
			lg.end_battle(0)
