extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
## T902 不合群：动作脚本、公共事件点名全队给的好处，落不到烙印过 55% 的队友身上。
## 每招真放一次（公共事件跑完）：a 放招，b 烙印 55.01%，c 没有烙印。开关关（改前）b 收得到，开着 b 收不到、a 和 c 不变；a 自己过线自己放照收。

const OVER := 5501
## [技能, 施放者, 还要学的, 给全队的状态（空＝T899 已经不给全队，只查 b 收不到新增益）]
const ROWS := [
	[1094, 37, [1097], [110]], [1095, 37, [1097], [110]], [1098, 37, [1097], [110]], [1102, 37, [1097], [110]], [1103, 37, [1097], [110]], [1104, 37, [1097], [110]],
	[2066, 54, [], [194]], [2094, 56, [5495], [956]], [5525, 61, [], [971]], [5527, 61, [], [976]], [5528, 61, [], [977]],
	[2704, 72, [], [965]], [2709, 72, [], [967]], [8048, 99, [], [1391]], [2318, 63, [2319], [230]],
	[5541, 84, [5538], []], [7059, 97, [7053], []], [5567, 100, [5572], []], [5571, 100, [5572], []], [5574, 100, [5572], []],
	[2317, 63, [2319], [230]], [2320, 63, [2319], []], [2377, 67, [], []], [5928, 89, [5934, 5938], []], [5935, 89, [5934, 5938], []]]
## 没有改写卡、现在没人学得到的老招，同一个入口也该拦住
const OLD := [[2579, 31, [], [56]], [7062, 97, [7053], [1599]], [4254, 37, [1097], [110]], [4255, 37, [1097], [110]], [4306, 37, [1097], [110]], [4307, 37, [1097], [110]]]


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_tianqi_t902_team_help")
	for r in ROWS + OLD:
		_row(r)
	_sequences()
	_events()
	_items()
	XTianqiBrand.FILTER_TEAM = true
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t902_team_help", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _brand(a: XActor, v: int) -> void:
	XZhenqi.data(a)
	a.zhenqi["brand"] = v
	a.zhenqi["brand_realm"] = 4 if v > 5500 else 0
	a.zhenqi["brand_carved"] = 1


## 三人场：{lg, a, b, c, e}，都打到半血
func _team(id: int, learn: Array, over_a := false) -> Dictionary:
	seed(20261224)
	var mates := [28, 48, 31].filter(func(i): return i != id).slice(0, 2)
	var lg := _logic([id] + mates, {id: learn})
	var o := {"lg": lg, "a": lg.state.actor(id), "b": lg.state.actor(mates[0]), "c": lg.state.actor(mates[1]), "e": lg.enemies[0]}
	_brand(o.a, OVER if over_a else 0)
	_brand(o.b, OVER)
	_brand(o.c, 0)
	for k in ["a", "b", "c"]:
		o[k].hp = floorf(o[k].mhp * 0.5)
		o[k].mp = floorf(o[k].mmp * 0.6)
		o[k].tp = 40.0
	return o


func _play(r: Array, on: bool, over_a := false) -> Dictionary:
	XTianqiBrand.FILTER_TEAM = on
	var o := _team(r[1], [r[0]] + r[2], over_a)
	o.had = (o.b.state_ids as Array).duplicate()
	var sk := XDB.rec("Skills", r[0])
	var scope := int(sk.get("scope", 0))
	o.lg.act(o.a, sk, o.a if scope == 11 else (o.c if scope in [7, 8] else o.e))
	o.lg.run_events(o.a)
	return o


func _ids_of(b: XActor) -> Array:
	var out := (b.state_ids as Array).filter(func(i): return int(i) != XTianqiElementEffects.ST_HOLY)  # 光元素按几率挂的，少一个目标随机数就错开，不比
	out.sort()
	return out


func _row(r: Array) -> void:
	var off := _play(r, false)
	var on := _play(r, true)
	var me := _play(r, true, true)
	var d := {}
	for k in ["a", "b", "c"]:
		d[k] = [_ids_of(off[k]), _ids_of(on[k])]
	var gained := (on.b.state_ids as Array).filter(func(i): return not on.had.has(i) and XTianqiBrand.helps_state(int(i), true))
	print("ROW %d off_b=%s on_b_new=%s" % [r[0], str((off.b.state_ids as Array).filter(func(i): return not off.had.has(i))), str(gained)])
	if r[3].is_empty():
		_check("already_%d" % r[0], (off.b.state_ids as Array).all(func(i): return off.had.has(i) or not XTianqiBrand.helps_state(int(i), true)), d)
	else:
		_check("off_%d" % r[0], r[3].all(func(i): return off.b.is_state_affected(i) and off.c.is_state_affected(i)), d)
		_check("self_%d" % r[0], r[3].all(func(i): return me.a.is_state_affected(i) and not me.b.is_state_affected(i)), _ids_of(me.a))
	_check("on_%d" % r[0], gained.is_empty(), d)
	_check("others_%d" % r[0], d.a[0] == d.a[1] and d.c[0] == d.c[1], d)


## 动作脚本的各种写法：只换掉脚本那一段，真放
func _sequences() -> void:
	var cases := [["HP +10%", "actors", "hp", true], ["MP +10%", "party", "mp", true], ["TP +7", "friends", "tp", true], ["ADD ATK BUFF", "all actors", "buff", true],
		["ADD STATE 110", "alive actors", "s110", true], ["REMOVE STATE 4", "actors", "s4", true],
		["HP -10%", "actors", "hp", false], ["ADD STATE 4", "actors", "s4", false], ["ADD ATK DEBUFF", "actors", "buff", false], ["REMOVE STATE 110", "actors", "s110", false],
		["HP +10%", "target", "hp", false], ["ADD STATE 110", "target", "s110", false]]
	for c in cases:
		for on in [false, true]:
			XTianqiBrand.FILTER_TEAM = on
			var o := _team(37, [])
			if str(c[0]).begins_with("REMOVE"):
				for k in ["b", "c"]:
					o.lg._state_add(o[k], int(str(c[0]).get_slice(" ", 2)))
			var sk := XDB.rec("Skills", 4254).duplicate(true)
			sk.scope = 7
			sk.effects = []
			sk.damage = {"type": 0, "elementId": 0, "formula": "0", "variance": 0, "critical": false}
			sk.yepSeq = {"setup": [], "whole": [], "target": [[c[0], [c[1]]]], "follow": [], "finish": []}
			var before := [_read(o.b, c[2]), _read(o.c, c[2])]
			o.lg.act(o.a, sk, o.b)
			var got: bool = _read(o.b, c[2]) != before[0]
			var mate: bool = _read(o.c, c[2]) != before[1]
			_check("seq_%s_%s_%s" % [c[0], c[1], "on" if on else "off"], got == not (on and c[3]) and (mate or c[1] == "target"), [before, _read(o.b, c[2]), _read(o.c, c[2])])


func _read(a: XActor, k: String):
	match k:
		"hp":
			return a.hp
		"mp":
			return a.mp
		"tp":
			return a.tp
		"buff":
			return a.buffs[2]
	return a.is_state_affected(int(k.substr(1)))


## 公共事件的各种写法：放招的人给、没有放招的人（敌群、开场事件）给、事件里再套事件
func _events() -> void:
	var cases := [[311, [0, 0, 0, 0, 100, false], "hp", true], [312, [0, 0, 0, 0, 50], "mp", true], [326, [0, 0, 0, 0, 9], "tp", true], [314, [0, 0], "hp", true], [313, [0, 0, 0, 110], "s110", true],
		[311, [0, 0, 1, 0, 100, false], "hp", false], [313, [0, 0, 0, 4], "s4", false], [311, [0, 28, 0, 0, 100, false], "hp", false], [313, [0, 28, 0, 110], "s110", false]]
	for c in cases:
		for how in ["off", "on", "nobody", "enemy", "child"]:
			XTianqiBrand.FILTER_TEAM = how != "off"
			var o := _team(37, [])
			var cmd := [{"code": c[0], "indent": 0, "parameters": c[1]}, {"code": 0, "indent": 0, "parameters": []}]
			var r := XBattleEventRunner.new(o.lg, cmd)
			r.giver = {"nobody": null, "enemy": o.e}.get(how, o.a)
			if how == "child":
				r = r._make_child(cmd)
			var was = _read(o.b, c[2])
			var was_c = _read(o.c, c[2])
			for i in 8:
				if str(r.advance().get("kind", "done")) == "done":
					break
			var got: bool = _read(o.b, c[2]) != was
			_check("ce_%d_%s_%s" % [c[0], str(c[1]), how], got == not (c[3] and how in ["on", "child"]) and (_read(o.c, c[2]) != was_c or int(c[1][1]) == 28), [was, _read(o.b, c[2])])


## 道具：给全体的走技能目标那道过滤，道具带的公共事件走新入口；启封以外两道都不管
func _items() -> void:
	XTianqiBrand.FILTER_TEAM = true
	var o := _team(37, [])
	var item := {}
	var one := {}
	for rec in range(1, 3000).map(func(i): return XDB.rec("Items", i)):
		if rec is Dictionary and not rec.is_empty():
			if item.is_empty() and int(rec.get("scope", 0)) == 8:
				item = rec
			if one.is_empty() and int(rec.get("scope", 0)) == 7:
				one = rec
	_check("item_found", not item.is_empty() and not one.is_empty())
	_check("item_all", not o.lg.targets_for(o.a, item).has(o.b) and o.lg.targets_for(o.a, item).has(o.c) and o.lg.targets_for(o.b, item).has(o.b), item.get("id"))
	_check("item_one", o.lg.targets_for(o.a, one, o.b) == [o.b], one.get("id"))
	o = _team(63, [2319])  # 事件 328：在场的拉尔会 2319 时全队挂 230
	var fake := item.duplicate(true)
	fake.effects = [{"code": 44, "dataId": 328, "value1": 0, "value2": 0}]
	XBattleCommonEvent.reserve_action(o.lg, o.a, fake, [o.c])
	o.lg.run_events(o.a)
	_check("item_ce", not o.b.is_state_affected(230) and o.c.is_state_affected(230), [_ids_of(o.b), _ids_of(o.c)])
	o = _team(63, [2319])
	XBattleCommonEvent.run_or_reserve(o.lg, 328, o.a)
	o.lg.run_events(o.a)
	_check("seq_ce", not o.b.is_state_affected(230) and o.c.is_state_affected(230), [_ids_of(o.b), _ids_of(o.c)])
	XBattleCommonEvent.reserve(o.lg, 328)
	o.lg.run_events(o.a)
	_check("ce_no_giver", o.b.is_state_affected(230), _ids_of(o.b))
	o = _team(37, [1094, 1097])
	o.lg.remove_meta(XTianqiBrand.META)  # 西游档的战斗没有这份记录
	o.lg.act(o.a, XDB.rec("Skills", 1094), o.e)
	_check("no_brand_fight", o.b.is_state_affected(110) and o.lg.targets_for(o.a, item).has(o.b))
