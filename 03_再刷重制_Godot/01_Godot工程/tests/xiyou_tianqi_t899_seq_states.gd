extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
## T899 动作脚本、公共事件里漏删的旧增益：每招真放一次（公共事件也跑完），读双方身上的状态和能力值。
## 开关关着（改前）旧状态要读得到，开着（改后）没了或变成设计数；卡面、西游档另查。

## [技能, 施放者, 还要学的, 目标 e敌 m队友 d倒下的队友 s自己, 放几次, 删掉的 {谁: [状态]}, 留下的 {谁: {状态: 回合}}]；谁：a自己 m队友 e敌
const ROWS := [
	[4507, 21, [], "e", 1, {"a": [471]}, {}], [4893, 21, [], "e", 1, {"a": [471]}, {}], [10707, 21, [], "e", 1, {"a": [471]}, {}],
	[5445, 46, [], "e", 1, {"e": [190, 192]}, {"e": {189: 2, 191: 2}}], [5906, 88, [], "e", 1, {"e": [190, 192]}, {"e": {189: 2, 191: 2}}],
	[1199, 47, [1202], "e", 1, {"a": [121]}, {}], [1200, 47, [1202], "e", 1, {"a": [121]}, {}], [1205, 47, [1202], "e", 1, {"a": [121]}, {}], [1206, 47, [1202], "e", 1, {"a": [121]}, {}],
	[2612, 74, [], "e", 1, {"a": [266]}, {}], [10719, 74, [], "e", 1, {"a": [266]}, {}], [3493, 76, [], "e", 1, {"e": [504]}, {"e": {502: 3}}],
	[5541, 84, [5538], "m", 1, {"a": [1027], "m": [1027]}, {"m": {1029: 2}}], [5567, 100, [5572], "m", 1, {"a": [1027], "m": [1027], "e": [1062]}, {"m": {1063: 2}}],
	[5571, 100, [5572], "m", 1, {"a": [1027], "m": [1027], "e": [1062]}, {"m": {1058: 2}}], [5574, 100, [5572], "m", 1, {"a": [1027], "m": [1027]}, {"m": {1063: 2}}],
	[7059, 97, [7053], "m", 1, {"a": [1599], "m": [1599]}, {"a": {1598: 3}, "m": {1598: 3}}], [5572, 100, [], "e", 1, {"e": [1062]}, {"e": {10816: 1}}],
	[5624, 120, [], "e", 1, {"a": [1142]}, {}],
	[6270, 124, [], "e", 1, {"e": [1663]}, {}], [6271, 124, [], "e", 1, {"e": [1672]}, {}], [6272, 124, [], "e", 1, {"e": [1673]}, {}], [6273, 124, [], "e", 1, {"e": [1674]}, {}],
	[6275, 124, [], "e", 1, {"a": [1676, 1677]}, {}], [6276, 124, [], "e", 1, {"a": [1676, 1679]}, {}], [6277, 124, [], "e", 1, {"a": [1676]}, {}],
	[2320, 63, [2319], "m", 1, {"a": [230], "m": [230]}, {"a": {229: 3}, "m": {229: 3}}],
	[1211, 48, [1210], "e", 1, {}, {"a": {122: 2}}], [1212, 48, [1210], "e", 1, {}, {"a": {122: 2}}], [1215, 48, [1210], "e", 1, {}, {"a": {122: 2}}], [1216, 48, [1210], "e", 1, {}, {"a": {122: 2}}],
	[1219, 48, [1210], "e", 1, {}, {"a": {122: 2}}], [1220, 48, [1210], "e", 1, {}, {"a": {122: 2}}], [5132, 48, [1210, 1212], "e", 1, {}, {"a": {122: 2}}], [10708, 48, [1210], "e", 1, {}, {"a": {122: 2}}],
	[615, 48, [1210], "e", 1, {}, {"a": {122: 2}}], [616, 48, [1210], "e", 1, {}, {"a": {122: 2}}], [1004, 48, [1210], "e", 1, {}, {"a": {122: 2}}],
	[1223, 49, [1230], "e", 1, {"a": [123]}, {}], [1226, 49, [1230], "e", 1, {"a": [123]}, {}], [1229, 49, [1230], "e", 1, {"a": [123]}, {}], [1232, 49, [1230], "e", 1, {"a": [950]}, {"a": {123: 2}}],
	[1094, 37, [1097], "e", 1, {}, {"a": {110: 1}, "m": {110: 1}}], [1095, 37, [1097], "e", 1, {}, {"a": {110: 1}, "m": {110: 1}}], [1098, 37, [1097], "e", 1, {}, {"a": {110: 1}, "m": {110: 1}}],
	[1102, 37, [1097], "e", 1, {}, {"a": {110: 1}, "m": {110: 1}}], [1103, 37, [1097], "e", 1, {}, {"a": {110: 1}, "m": {110: 1}}], [1104, 37, [1097], "e", 1, {}, {"a": {110: 1}, "m": {110: 1}}],
	[1118, 40, [1121], "m", 1, {}, {"m": {115: 3}}], [1120, 40, [1121], "d", 1, {}, {"m": {115: 3}}], [1122, 40, [1121], "m", 1, {}, {"m": {115: 3}}], [1123, 40, [1121], "m", 1, {}, {"m": {115: 3}}],
	[1170, 44, [1168], "m", 1, {}, {"m": {116: 3}}], [1172, 44, [1168], "m", 1, {}, {"m": {116: 3}}], [1173, 44, [1168], "m", 1, {}, {"m": {116: 3}}], [692, 29, [1260], "s", 1, {}, {"a": {125: 3}}],
	[2094, 56, [5495], "m", 1, {}, {"a": {956: 2}, "m": {956: 2}}], [5525, 61, [], "s", 1, {}, {"a": {971: 2}, "m": {971: 2}, "e": {972: 2}}],
	[5527, 61, [], "s", 1, {}, {"a": {976: 2}, "m": {976: 2}, "e": {972: 2}}], [5528, 61, [], "s", 1, {}, {"a": {977: 2}, "m": {977: 2}, "e": {972: 2}}], [10458, 162, [], "e", 1, {}, {"a": {2720: 2}}],
	[622, 31, [1269], "d", 1, {"m": [237]}, {}], [825, 31, [1269], "d", 1, {"m": [237]}, {}], [788, 48, [], "e", 1, {}, {"a": {76: 2}}],
	[7485, 104, [7520], "e", 3, {}, {"a": {1342: 1}}], [7508, 104, [7520], "e", 3, {}, {"a": {1342: 1}}],
	[5928, 89, [5934, 5938], "e", 1, {"a": [2027, 2032], "m": [2027, 2032]}, {"e": {2031: 1}}], [5935, 89, [5934, 5938], "e", 1, {"a": [2027, 2032], "m": [2027, 2032]}, {"e": {2031: 1}}],
	[4830, 81, [], "e", 1, {"e": [851]}, {}]]
## 改后的状态给多少：能力值倍率 {能力号: 倍率}（用挂上、去掉两次读数之比）
const RATES := {122: {6: 1.05}, 116: {2: 1.05, 3: 1.05, 7: 1.05}, 956: {2: 1.05, 3: 1.05, 4: 1.05, 5: 1.05, 6: 1.05, 7: 1.05}, 76: {6: 1.04}, 1342: {2: 1.05, 6: 1.05}, 2031: {2: 0.95, 3: 0.95, 4: 0.95, 5: 0.95, 6: 0.95, 7: 0.95}, 2720: {0: 1.0, 2: 1.0, 3: 1.0}}

## 一场跑完要六分多钟，拆三场：1 改前逐招（本场景）、2 改后逐招（_2）、3 其余（_3）
@export var part := 1

## 写着几回合、实际整场不掉的（原版解除时机 0，改写行只写了回合数）：{状态: 回合}。BOOKS 在通用书表里，不归开关管
const TICKS := {125: 3, 500: 3, 535: 3, 536: 3, 61: 3, 62: 3, 1032: 3, 1033: 3, 60: 3, 942: 2, 196: 3, 859: 3, 860: 3, 1158: 2, 1172: 2, 602: 3, 10803: 3, 10804: 3, 10805: 3, 137: 1, 138: 1}
const BOOKS := {1004: 3, 1007: 3, 1241: 2, 1242: 2, 1243: 2, 1244: 2}


func _switch(on: bool) -> void:
	XTianqiBase.TUNE_T899 = on
	XTianqiSkills.reload_table()


## 真放一次：{lg, a, m, e, 前后资源}
func _play(sid: int, id: int, learn: Array, tgt: String, times := 1, prep := Callable()) -> Dictionary:
	var mid := 28 if id != 28 else 31
	var lg := _logic([id, mid], {id: [sid] + learn})
	var o := {"lg": lg, "a": lg.state.actor(id), "m": lg.state.actor(mid), "e": lg.enemies[0]}
	if tgt == "d":
		o.m.hp = 0
		o.m.add_state(1)
	else:
		o.m.hp = floorf(o.m.mhp * 0.5)  # 1172 只挑受伤的队友
	if o.e.is_state_affected(190):
		o.e.remove_state(190)  # 46 号被动「魔渊之咒」开场挂的，卡面写着，先去掉才看得出招式挂没挂
	o.a.tp = 40.0
	o.a.mp = floorf(o.a.mmp * 0.6)
	if prep.is_valid():
		prep.call(o)
	o.tp = o.a.tp
	o.mp = o.a.mp
	o.mtp = o.m.tp
	o.ehp = float(o.e.hp)
	o.params = range(8).map(func(i): return [o.a.param(i), o.m.param(i)])
	for i in times:
		lg.act(o.a, XDB.rec("Skills", sid), {"e": o.e, "m": o.m, "d": o.m, "s": o.a}[tgt])
		lg.run_events(o.a)
	return o


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_tianqi_t899_seq_states")
	seed(20261224)
	if part < 3:
		_switch(part == 2)
		for r in ROWS:
			_row(r, part == 2)
	_switch(true)
	if part == 3:
		_rates()
		_numbers()
		_ticks()
		await _events()
		_cards()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t899_seq_states", "part": part, "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _row(r: Array, on: bool) -> void:
	var o := _play(r[0], r[1], r[2], r[3], r[4])
	var seen := {}
	for w in ["a", "m", "e"]:
		seen[w] = (o[w].state_ids as Array).map(func(i): return [i, int(o[w].state_turns.get(i, 0))])
	var ok := true
	for w in r[5]:
		ok = ok and r[5][w].all(func(i): return o[w].is_state_affected(i) != on)
	if on:
		for w in r[6]:
			ok = ok and r[6][w].keys().all(func(i): return o[w].is_state_affected(i) and int(o[w].state_turns.get(i, 0)) == int(r[6][w][i]) and int(XDB.rec("States", i).get("autoRemovalTiming", 0)) > 0)
	_check("%s_%d" % ["new" if on else "old", r[0]], ok, seen)


func _rates() -> void:
	for id in RATES:
		var lg := _logic([48, 28])
		var b = lg.enemies[0] if id == 2031 else lg.state.actor(48)
		for i in 8:
			b.add_param(i, 100000.0)  # 敌人的能力值太小，取整看不出 5%
		b.add_state(id)
		var had: bool = b.is_state_affected(id)
		var p := range(8).map(func(i): return float(b.param(i)))
		b.remove_state(id)  # 基准读去掉以后的：刚加完能力值时生命还没刷新
		var bad := []
		for i in RATES[id]:
			if absf(p[i] / float(b.param(i)) - float(RATES[id][i])) > 0.0005:
				bad.append([i, b.param(i), p[i]])
		_check("rate_%d" % id, had and bad.is_empty(), bad)


## 挂上以后真走回合结束，数第几回合掉（12 回合还在算整场，记 0）
func _ticks() -> void:
	for on in [false, true]:
		_switch(on)
		for id in TICKS.keys() + (BOOKS.keys() if on else []):
			var lg := _logic([48, 28])
			var b: XBattler = lg.state.actor(48)
			b.add_state(id)
			var had := b.is_state_affected(id)
			var gone := 0
			for t in 12:
				b.hp = b.mhp
				lg._turn_end_battler_body(b, [])
				if not b.is_state_affected(id):
					gone = t + 1
					break
			_check("%s_ticks_%d" % ["new" if on else "old", id], had and gone == (int(TICKS.get(id, BOOKS.get(id, 0))) if on else 0), [had, gone])


func _numbers() -> void:
	for on in [false, true]:
		_switch(on)
		var tag := "new" if on else "old"
		for r in [[5586, [], 1], [5588, [5592], 2]]:  # 原来每次另扣目标 1%（会伏龙击再 1%）生命上限
			var o := _play(r[0], 102, r[1], "e")
			var pct: float = (o.ehp - float(o.e.hp)) / float(o.e.mhp)
			_check("%s_%d_foe_pct" % [tag, r[0]], pct < 0.001 if on else pct > 0.0099 * r[2], pct)
		var h := _play(2443, 48, [], "e")
		_check(tag + "_2443", (h.a.tp == h.tp and h.a.mp == h.mp) if on else (h.a.tp == h.tp + 20.0 and h.a.mp == h.mp + 2000.0), [h.tp, h.a.tp, h.mp, h.a.mp])
		var z := _play(2377, 67, [2376, 2379], "e", 1, func(o): o.m.tp = 0.0)
		_check(tag + "_2377_tp", z.m.tp == (10.0 if on else 30.0), z.m.tp)
		var k := _play(2611, 74, [2614], "e")
		_check(tag + "_2611_tp", k.a.tp == (120.0 if on else 155.0), k.a.tp)
		var g := _play(521, 14, [4526], "e", 8)
		_check(tag + "_521_atk", (g.a.param(2) == g.params[2][0]) == on, [g.params[2][0], g.a.param(2)])
		var q := _play(5691, 108, [], "s")
		for id in [10818, 10882]:  # T927：满魔法时领域是 10882
			q.m.remove_state(id)  # 5691 由 T912 整招改写（不随本开关）：队友只多自然领域这一条，去掉以后能力值要和放之前一样
		_check(tag + "_5691_ally", range(8).all(func(i): return q.m.param(i) == q.params[i][1]) and not [1771, 1782, 1783, 1784, 1789, 1792, 1793, 1794, 1798, 1799].any(func(i): return q.a.is_state_affected(i) or q.m.is_state_affected(i)), [q.a.state_ids, q.m.state_ids])
		var hp := _play(5622, 120, [], "e", 2)
		_check(tag + "_5622_mhp", (hp.a.param(0) == hp.params[0][0]) == on, [hp.params[0][0], hp.a.param(0)])
	_check("crit_1232", is_equal_approx(XTianqiSkills.item_cri(_logic([49]).state.actor(49), XDB.rec("Skills", 1232), null, 0.1), 0.3))
	for id in [402, 1805]:
		_check("no_467_%d" % id, not str(XDB.rec("Skills", id).yepSeq).contains("State 467"))
	for r in [[5542, 1030], [7071, 1597]]:  # 倒下时挂不上，改前也读不到，只查脚本
		_check("no_%d" % r[1], not str(XDB.rec("Skills", r[0]).yepSeq).contains("State %d" % r[1]))
	var c := _play(1200, 47, [1202], "e", 1, func(o): o.a.add_state(120))
	_check("1200_extend", int(c.a.state_turns.get(120, 0)) == 4, c.a.state_turns)
	c = _play(1205, 47, [1202], "e", 1, func(o): o.a.add_state(120))
	_check("1205_no_extend", int(c.a.state_turns.get(120, 0)) == 3, c.a.state_turns)
	c = _play(2612, 74, [], "e", 1, func(o): o.a.add_state(266))
	_check("2612_consume", not c.a.is_state_affected(266), c.a.state_ids)
	c = _play(10458, 162, [], "e")
	_check("10458_hp1", int(c.a.hp) == 1 and is_equal_approx(c.a.sparam(6), 1.0) and is_equal_approx(c.a.sparam(7), 1.0) and is_equal_approx(XTianqiSkills.state_taken_mult(c.a), 1.5) and c.a.param(0) == c.params[0][0], [c.a.hp, c.a.sparam(6)])
	c.a.remove_state(2720)
	_check("10458_no_backlash", int(c.a.hp) == 1 and c.a.is_alive(), c.a.hp)
	c = _play(1232, 49, [1230], "e")
	var atk := XDB.rec("Skills", 1)
	_check("1232_next_attack_twice", _hits(c.lg.act(c.a, atk, c.e), 1) == 2)
	c.a.remove_state(123)
	_check("attack_once", _hits(c.lg.act(c.a, atk, c.e), 1) == 1)
	# 希格雯：第 100 次涨 1%，2000 次封顶 20%
	c = _play(5622, 120, [], "e", 1, func(_o): XTianqiSave.section(XState.current, "skill_grow")["sigewen"] = 98)
	var base: float = c.params[0][0]
	c.lg.act(c.a, XDB.rec("Skills", 5622), c.e)
	_check("5622_100", absf(c.a.param(0) / base - 1.01) < 0.0002, [base, c.a.param(0)])
	XTianqiSave.section(XState.current, "skill_grow")["sigewen"] = 2000
	c.lg.act(c.a, XDB.rec("Skills", 5622), c.e)
	_check("5622_cap", XTianqiSkills.grow_count("sigewen") == 2000 and absf(c.a.param(0) / base - 1.2) < 0.0002, [XTianqiSkills.grow_count("sigewen"), c.a.param(0)])


func _events() -> void:
	for on in [false, true]:
		_switch(on)
		var s := _state([142])
		var a := s.actor(142)
		a.learn_skill(10110)
		var p := range(8).map(func(i): return a.param(i))
		await _ce(9039, [111, 411, 412, 0, 122, 317])
		_check("%s_9039" % ("new" if on else "old"), (range(8).all(func(i): return a.param(i) == p[i])) == on and int(s.variable(1540)) == 1, s.variable(1540))
	XTianqiBase.TUNE_T899 = true
	XTianqiSkills.reload_table()


func _cards() -> void:
	var want := {2612: "并消耗「凝神」", 1232: "此技能暴击率 +20%", 1230: "普攻 2 次", 1168: "「野性印记」（全属性 +5%，3 回合）", 2094: "全属性 +5%，2 回合", 5525: "暴击伤害 +10%，2 回合", 10458: "承伤 +50%",
		788: "行动速度 +4%，持续 2 回合", 7520: "伤害 +10%", 5622: "每放 100 次", 5938: "全属性 −5%", 401: "暴击率 +20%", 1804: "附加恶拳", 1805: "附加恶拳", 5421: "附加恶拳", 7226: "更易被选为目标（×10）"}
	for id in want:
		_check("card_%d" % id, str(XDB.rec("Skills", id).note).contains(want[id]), str(XTianqiSkills.spec(id).get("desc")))
	for r in [[5928, "−500"], [5935, "−500"], [5938, "+233"], [2379, "TP"], [5934, "易碎"], [6240, "天道诅咒"], [7520, "150%"]]:
		_check("card_old_%d" % r[0], not str(XDB.rec("Skills", r[0]).note).contains(r[1]))
