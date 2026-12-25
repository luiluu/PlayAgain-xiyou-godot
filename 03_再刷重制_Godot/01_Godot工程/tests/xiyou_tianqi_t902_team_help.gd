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

## 1＝逐招实打；2＝各种写法与返修各条（xiyou_tianqi_t902_team_help_2）
var part := 1


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_tianqi_t902_team_help")
	if part == 1:
		for r in ROWS + OLD:
			_row(r)
	else:
		_sequences()
		_events()
		_items()
		XTianqiBrand.FILTER_TEAM = true
		_revives()
		_auto_picks()
		_yunshang()
		_scripts()
		_spirits()
	XTianqiBrand.FILTER_TEAM = true
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t902_team_help", "part": part, "passed": passed, "total": results.size()}))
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


## 指定四人场：b 过线，c、d 没有
func _four(id: int, learn: Array, mates: Array) -> Dictionary:
	seed(20261224)
	var lg := _logic([id] + mates, {id: learn})
	var o := {"lg": lg, "a": lg.state.actor(id), "b": lg.state.actor(mates[0]), "c": lg.state.actor(mates[1]), "e": lg.enemies[0]}
	if mates.size() > 2:
		o.d = lg.state.actor(mates[2])
		_brand(o.d, 0)
	_brand(o.a, 0)
	_brand(o.b, OVER)
	_brand(o.c, 0)
	return o


func _kill(lg: XBattleLogic, b: XActor) -> void:
	b.hp = 0.0
	lg._die(b)


## P1-1：复活不拦；全体复活带的回血，救起来的人照给，没倒下的过线者不给
func _revives() -> void:
	var sk := XDB.rec("Skills", 7303)
	var o := _four(85, [7303], [28, 48, 31])
	_kill(o.lg, o.b)
	_kill(o.lg, o.c)
	o.lg.act(o.a, sk, o.a)
	_check("revive_7303_over", o.b.is_alive() and o.b.hp > o.b.mhp * 0.2 and o.c.is_alive(), [o.b.hp / o.b.mhp, o.c.hp / o.c.mhp])
	o = _four(85, [7303], [28, 48, 31])
	_kill(o.lg, o.c)
	o.b.hp = floorf(o.b.mhp * 0.4)
	o.d.hp = floorf(o.d.mhp * 0.4)
	var was: float = o.b.hp
	o.lg.act(o.a, sk, o.a)
	_check("revive_7303_standing", o.b.hp == was and o.c.is_alive() and o.d.hp > floorf(o.d.mhp * 0.4), [was, o.b.hp, o.c.hp, o.d.hp])
	_check("revive_state", not XTianqiBrand.helps_state(1, false) and XTianqiBrand.helps_state(4, false) and not XTianqiBrand.helps_state(4, true))
	# 公共事件：全队解「无法战斗」、全队完全恢复
	for c in [[313, [0, 0, 1, 1]], [314, [0, 0]]]:
		o = _four(37, [], [28, 48, 31])
		_kill(o.lg, o.b)
		o.d.hp = 100.0
		_ce_run(o, c[0], c[1])
		_check("revive_ce_%d" % c[0], o.b.is_alive(), [o.b.hp, o.b.state_ids])
	# P2-1：完全恢复点名单体（启封档认参数；P1-4 西游档保持改前全队恢复）
	for who in [[28, "b", "c"], [48, "c", "b"]]:
		o = _four(37, [], [28, 48, 31])
		for k in ["b", "c", "d"]:
			o[k].hp = 100.0
		_ce_run(o, 314, [0, who[0]])
		_check("recover_one_%d" % who[0], o[who[1]].hp == o[who[1]].mhp and o[who[2]].hp == 100.0 and o.d.hp == 100.0, [o.b.hp, o.c.hp, o.d.hp])
	var prev_state := XState.current
	var xs := XState.new_game(0, 1, [28, 48, 31])
	XState.current = xs
	var xlg := XBattleLogic.new()
	xlg.setup(2, xs)
	for m in xs.battle_members():
		m.change_level(20)
		m.recover_all()
		m.hp = 50.0
	var xr := XBattleEventRunner.new(xlg, [{"code": 314, "indent": 0, "parameters": [0, 164]}, {"code": 0, "indent": 0, "parameters": []}])
	xr.giver = xs.actor(1)
	for _i in 8:
		if str(xr.advance().get("kind", "done")) == "done":
			break
	_check("recover_xiyou_314_164", xs.battle_members().size() == 4 and xs.battle_members().all(func(m): return m.hp == m.mhp), xs.battle_members().map(func(m): return [m.actor_id, m.hp, m.mhp]))
	XState.current = prev_state
	o = _four(37, [], [28, 48, 31])
	for k in ["b", "c", "d"]:
		o[k].hp = 100.0
	_ce_run(o, 314, [0, 28])
	_check("recover_tq_314_named", o.b.hp == o.b.mhp and o.c.hp == 100.0 and o.d.hp == 100.0, [o.b.hp, o.c.hp, o.d.hp])


func _ce_run(o: Dictionary, code: int, p: Array) -> void:
	var r := XBattleEventRunner.new(o.lg, [{"code": code, "indent": 0, "parameters": p}, {"code": 0, "indent": 0, "parameters": []}])
	r.giver = o.a
	for i in 8:
		if str(r.advance().get("kind", "done")) == "done":
			break


## 代码自动挑人：过线的跳过、往下挑
func _auto_picks() -> void:
	# P1-2 回春术：过线的人伤得最重也不挑，点名他也没用；治疗和 117 都不给
	var o := _four(44, [1172], [28, 48, 31])
	for k in ["a", "b", "c", "d"]:
		o[k].hp = floorf(o[k].mhp * (0.2 if k == "b" else 0.6))
	var was := {"b": o.b.hp, "c": o.c.hp, "d": o.d.hp}
	var sk := XDB.rec("Skills", 1172)
	_check("wounded_filter_ai", not XTianqiBrand.filter_group(o.lg, o.a, sk, o.lg.actors).has(o.b))
	o.lg.act(o.a, sk, o.b)
	_check("wounded_over", o.b.hp == was.b and not o.b.is_state_affected(117), [was, o.b.hp, o.b.state_ids])
	_check("wounded_next", o.c.hp > was.c and o.d.hp > was.d and o.c.is_state_affected(117) and o.d.is_state_affected(117), [was, o.c.hp, o.d.hp])
	_check("wounded_self", o.lg.targets_for(o.b, sk).has(o.b))
	XTianqiBrand.FILTER_TEAM = false
	_check("wounded_off", o.lg.targets_for(o.a, sk).has(o.b))
	XTianqiBrand.FILTER_TEAM = true
	# 点的人倒下了，改挑血最少的：跳过过线的；点名他照收
	var one := {"id": 0, "scope": 7, "note": "", "damage": {"type": 3}, "effects": []}
	_check("fallback_skip", not o.lg.targets_for(o.a, one).has(o.b) and o.lg.targets_for(o.a, one).size() == 1 and o.lg.targets_for(o.a, one, o.b) == [o.b])
	# 异化逆祷：随机挑队友
	var pray := {"id": 0, "scope": 8, "note": "", "_alienMode": "prayer", "_alienOriginalScope": 6, "damage": {"type": 3}, "effects": []}
	var hit := []
	for i in 20:
		hit.append_array(o.lg.targets_for(o.a, pray))
	_check("prayer_skip", hit.size() == 80 and not hit.has(o.b) and hit.has(o.c), hit.size())
	# P2-4 七星续命：给血最少的队友，过线的跳过往下挑；都过线就不挂
	o = _four(71, [2516, 2547], [28, 48, 31])
	o.b.hp = 10.0
	o.c.hp = floorf(o.c.mhp * 0.5)
	o.lg.act(o.a, XDB.rec("Skills", 2516), o.a)
	_check("star_next", o.a.is_state_affected(252) and not o.b.is_state_affected(252) and o.c.is_state_affected(252) and not o.d.is_state_affected(252), [o.b.state_ids, o.c.state_ids])
	o = _four(71, [2516, 2547], [28, 48, 31])
	_brand(o.c, OVER)
	_brand(o.d, OVER)
	o.lg.act(o.a, XDB.rec("Skills", 2516), o.a)
	_check("star_none", o.a.is_state_affected(252) and [o.b, o.c, o.d].all(func(x): return not x.is_state_affected(252)))
	# 追加释放的全体治疗（生命之水 1118 点名一个人，学了生命之泉再给全体放 1123）
	for on in [false, true]:
		XTianqiBrand.FILTER_TEAM = on
		o = _four(40, [1118, 1119], [28, 48, 31])
		for k in ["b", "c", "d"]:
			o[k].hp = floorf(o[k].mhp * 0.3)
		var b0: float = o.b.hp
		var d0: float = o.d.hp
		o.lg.act(o.a, XDB.rec("Skills", 1118), o.c)
		_check("follow_all_%s" % on, (o.b.hp == b0) == on and o.d.hp > d0, [b0, o.b.hp, d0, o.d.hp])


## P1-3 云裳：御风不给过线的；逆命换锦不替他转走减益，夺来的增益也不给他
func _yunshang() -> void:
	for on in [false, true]:
		XTianqiBrand.FILTER_TEAM = on
		var o := _four(XYunshang.ACTOR, [XYunshang.WIND], [28, 48, 31])
		o.lg.start_turn()
		o.lg.act(o.a, XDB.rec("Skills", XYunshang.WIND), o.a)
		_check("wind_%s" % on, XYunshang.wind_until.has(o.b) != on and XYunshang.wind_until.has(o.a) and XYunshang.wind_until.has(o.c), XYunshang.wind_until.size())
	for on in [false, true]:
		XTianqiBrand.FILTER_TEAM = on
		var o := _four(XYunshang.ACTOR, [], [28, 48, 31])
		var s: XState = o.lg.state
		s.gain_gear("armor", XYunshang.ROBE_FIRST + 4, 1)
		XEquipment.change(s, o.a, o.a.equip_slots().find(int(XDB.rec("Armors", XYunshang.ROBE_FIRST + 4).etypeId)), s.gear[s.gear.size() - 1])
		XYunshang.wake(o.lg, o.a)
		XYunshang.data(o.a).exchange_charge = true
		for k in ["b", "c"]:
			o.lg._state_add(o[k], 5)
		o.lg._state_add(o.e, 55)
		var ready: bool = XYunshang.awake(o.a) and o.b.is_state_affected(5) and o.c.is_state_affected(5) and o.e.is_state_affected(55)
		XYunshang._exchange(o.lg, o.a, o.e)
		_check("exchange_ready_%s" % on, ready, [XYunshang.awake(o.a), o.b.state_ids, o.e.state_ids])
		_check("exchange_%s" % on, o.b.is_state_affected(5) == on and o.b.is_state_affected(55) != on and not o.c.is_state_affected(5) and o.c.is_state_affected(55), [o.b.state_ids, o.c.state_ids])


## P2-4 刘备 PUA 带的公共事件 43；P3-1、P3-2
func _scripts() -> void:
	for on in [false, true]:
		XTianqiBrand.FILTER_TEAM = on
		var o := _four(13, [73], [14, 15])
		XBattleCommonEvent.reserve(o.lg, 43, o.a)
		o.lg.run_events(o.a)
		_check("pua_%s" % on, o.a.is_state_affected(708) and o.b.is_state_affected(708) != on and o.c.is_state_affected(708), [o.a.state_ids, o.b.state_ids, o.c.state_ids])
	XTianqiBrand.FILTER_TEAM = true
	var o := _four(13, [73], [14, 15])
	_brand(o.c, OVER)
	XBattleCommonEvent.reserve(o.lg, 43, o.a)
	o.lg.run_events(o.a)
	_check("pua_both", o.a.is_state_affected(708) and not o.b.is_state_affected(708) and not o.c.is_state_affected(708))
	var r := XBattleEventRunner.new(o.lg, [])
	r.giver = o.a
	_check("script_one", r._actor_states_script("var a = $gameActors.actor(14); a.addState(110);") and o.b.is_state_affected(110), o.b.state_ids)
	o.lg._runner = r
	XBattleCommonEvent.run_or_reserve(o.lg, 328, o.a)
	var mine = r._child.giver
	XBattleCommonEvent.run_or_reserve(o.lg, 328)
	_check("child_giver", is_same(mine, o.a) and r._child.giver == null, r._child.giver)
	o.lg._runner = null
	var seq := XActionSequence.create(o.lg, o.a, XDB.rec("Skills", 1094), [o.e])
	_check("spec_strip", seq.make_team(" actors ", o.lg.actors).size() == 1 and seq.make_team(" target ", o.lg.actors).size() == 3)


## 附身的璇、屠苏放给几个人的护盾、治疗：过线的不收；璇只给宿主的照收
func _spirits() -> void:
	var o := _four(37, [], [28, 48, 31])
	var s: XState = o.lg.state
	var x := s.actor(177)
	x.change_level(99)
	for on in [false, true]:
		XTianqiBrand.FILTER_TEAM = on
		XXuanBattle.data = {"liexingUntil": XBinding.current_round() + 3, "shadows": [28, 48]}
		var list := XXuanBattle.extend_targets(x, XDB.rec("Skills", XTusuXuan.skill_id(177, "huiguang")), [o.d])
		_check("xuan_shadow_%s" % on, list.has(o.b) != on and list.has(o.c) and list.has(o.d), list.size())
	XXuanBattle.data = {}
	for on in [false, true]:
		XTianqiBrand.FILTER_TEAM = on
		o = _bound(177)
		XXuanBattle.data.auto = true
		XBinding.data(o.x).charges = 9
		for k in ["b", "c"]:
			o[k].hp = floorf(o[k].mhp * 0.3)
		var was := [o.b.hp, o.c.hp]
		var ok := XXuanBattle._cast(o.lg, o.x, "huiguang", [o.c, o.b], {}, true)
		_check("xuan_cast_%s" % on, ok and (o.b.hp == was[0]) == on and o.c.hp > was[1], [ok, was, o.b.hp, o.c.hp])
	_brand(o.c, OVER)  # 宿主自己过线：只给他一个算点名
	XBinding.data(o.x).charges = 9
	o.x.cooldowns.clear()
	var host_hp: float = o.c.hp
	_check("xuan_host_named", XXuanBattle._cast(o.lg, o.x, "huiguang", [o.c], {}, true) and o.c.hp > host_hp, [host_hp, o.c.hp])
	for on in [false, true]:
		XTianqiBrand.FILTER_TEAM = on
		o = _bound(176)
		var ok := XTusu.round_support(o.lg, o.x, "jintang", true)
		_check("tusu_jintang_%s" % on, ok and (XSmartAI.shield_points(o.b) == 0.0) == on and XSmartAI.shield_points(o.c) > 0.0, [ok, XSmartAI.shield_points(o.b), XSmartAI.shield_points(o.c)])


## 附身场：x（璇 177／屠苏 176）附在 c 身上，b 过线
func _bound(id: int) -> Dictionary:
	var s := _state([28, 48, 31])
	XTianqi._joining = true
	XTusuXuan.recruit(s, id)
	XTianqi._joining = false
	s.set_battle_slot(3, id)
	var x := s.actor(id)
	x.change_level(99)
	for sid in XTusuXuan.keys(id):
		x.learn_skill(int(sid))
	x.recover_all()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var o := {"lg": lg, "x": x, "b": s.actor(28), "c": s.actor(48)}
	_brand(o.b, OVER)
	_brand(o.c, 0)
	XBinding.bind(x, o.c)
	lg.start_turn()
	x.mp = x.mmp
	x.tp = x.max_tp()
	return o
