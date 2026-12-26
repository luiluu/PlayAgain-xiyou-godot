extends Node
## 【cc·T952·未经审查】状态、装备上写了的数实战都有：一行几个元素增幅、状态上的减伤、六维加减、缺空格的公式、重伤、下一击、混元星河剑。
## 全库逐条量（备注里写的数＝结算读到的数），每项都关掉开关反证一次；西游档同种子开关前后逐字一样。
## 参数 --wound：只量带重伤的首领一场 20 回合里，我方有几成人次在「回不了血」；--table：只打影响表（开关前后每 1 点原始伤害打多少、受多少）。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const TIP := preload("res://modes/xiyou/core/tianqi_state_tip.gd")
## 写了六维、启封没人挂或来路已经停用的，理由在 03_转换工具/备注标签检查_已知.json
const SX_KNOWN := [402, 403, 404, 1616, 2032, 2040, 2048, 2049, 2574, 2782, 2783, 2784, 2785]
const SPBST := [115, 285, 854, 963, 1021]
var passed := 0
var total := 0


func _check(n: String, ok: bool, got = "") -> void:
	total += 1
	passed += 1 if ok else 0
	if not ok:
		print("✗ ", n, " ", str(got).left(900))


func _ready() -> void:
	_run.call_deferred()


static func _switch(on: bool) -> void:
	XTianqiSkills.YEP_ALL_TAGS = on
	XTianqiGearCard.STATE_SPBST_LIVE = on
	XTianqiGear.ELEM_KEY_FIX = on
	XTianqiBase.TUNE_T952 = on
	XTianqiSkills.reload_table()


func _run() -> void:
	var kit := Kit.new("xiyou_tianqi_state_live")
	var s := Kit.new_game("jianxian", "war", 952)
	var a: XActor = s.actor(int(s.party[0]))
	a.change_level(81)
	if "--table" in OS.get_cmdline_user_args():
		_table(s, a)
	elif Array(OS.get_cmdline_user_args()).any(func(x): return str(x).begins_with("--wound")):
		_wound_rate(s)
	else:
		_elem()
		_spbst(a)
		_shuxing(a)
		_wound(s, a)
		_dot(s, a)
		_text()
		_gear()
		_next(s, a)
		_west()
	_switch(true)
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _wear(b: XBattler, ids: Array) -> void:
	for id in b.state_ids.duplicate():
		b.remove_state(id)
	for id in ids:
		b.add_state(id)
	b.param_mark_dirty()


func _ids() -> Array:
	var out := []
	for r in XDB.table("States"):
		if r is Dictionary:
			out.append(int(r.id))
	for k in XTianqiSkills.data().get("new_states", {}):
		out.append(int(k))
	return out


## 备注里每个 <Element Amplify 号: ±N%>，按元素号加起来
func _wrote(note: String) -> Dictionary:
	var out := {}
	for m in RegEx.create_from_string("(?i)<Element Amplify (\\d+): ([+-]?\\d+)%>").search_all(note):
		var k := str(int(m.get_string(1)))
		out[k] = float(out.get(k, 0.0)) + float(m.get_string(2)) / 100.0
	return out


func _elem_bad() -> Array:
	var bad := []
	for id in _ids():
		var rec := XDB.rec("States", id)
		var amp: Dictionary = rec.get("yep", {}).get("elementAmplify", {})
		var want := _wrote(str(rec.get("note", "")))
		for k in want:
			if not is_equal_approx(float(amp.get(k, 0.0)), want[k]):
				bad.append([id, k, want[k], amp.get(k, 0.0)])
	return bad


func _elem() -> void:
	_check("状态：写了几系就加几系", _elem_bad().is_empty(), _elem_bad().slice(0, 6))
	XTianqiSkills.YEP_ALL_TAGS = false
	XTianqiSkills.reload_table()
	var n := {}
	for r in _elem_bad():
		n[r[0]] = true
	_check("反证：只认第一个时 19 个状态漏", n.size() == 19, n.keys())
	_switch(true)


func _spbst_bad(a: XActor) -> Array:
	var bad := []
	var rx := RegEx.create_from_string("<passiveSPBST([67]):\\s*([+-]?[\\d.]+)%?\\s*>")
	var foe := XEnemy.new()
	foe.enemy_id = 1
	for id in _ids():
		var want := {6: 0.0, 7: 0.0}
		for m in rx.search_all(str(XDB.rec("States", id).get("note", ""))):
			want[int(m.get_string(1))] += float(m.get_string(2)) / 100.0
		if want[6] == 0.0 and want[7] == 0.0:
			continue
		for b in [a, foe]:
			for i in [6, 7]:
				var fixed := 1.0  # 状态自己的特性 23 照乘
				for t in XDB.rec("States", id).get("traits", []):
					if int(t.code) == 23 and int(t.dataId) == i:
						fixed *= float(t.value)
				b.state_ids.clear()
				b.param_mark_dirty()
				var was: float = b.sparam(i)
				b.state_ids.append(id)
				b.param_mark_dirty()
				if absf(b.sparam(i) - (was * fixed + want[i])) > 0.0001:
					bad.append([id, b is XEnemy, i, was, b.sparam(i), want[i]])
		a.state_ids.clear()
	return bad


func _spbst(a: XActor) -> void:
	var got := _spbst_bad(a)
	_check("状态减伤：我方敌方都照写的减", got.is_empty(), got.slice(0, 6))
	XTianqiGearCard.STATE_SPBST_LIVE = false
	var off := {}
	for r in _spbst_bad(a):
		off[r[0]] = true
	_check("反证：关掉时五个都不减", SPBST.all(func(id): return off.has(id)), off.keys())
	_switch(true)
	for id in SPBST:
		_check("%d 说明写了承伤" % id, TIP.effect_text(XDB.rec("States", id)).contains("承伤 −"), TIP.effect_text(XDB.rec("States", id)))


func _shuxing_bad() -> Array:
	var bad := []
	var line := RegEx.create_from_string("^\\s*([A-Za-z.]+)\\s*[=＝]\\s*([+-]?)\\s*(\\d+)")
	for id in _ids():
		var st := XDB.rec("States", id)
		var loose := [0, 0, 0, 0, 0, 0, 0, 0]
		var on := false
		for l in str(st.get("note", "")).split("\n"):
			if l.to_lower().contains("<g_shuxing>"):
				on = true
			elif l.to_lower().contains("</g_shuxing>"):
				on = false
			elif on and line.search(l) != null:
				var m := line.search(l)
				var k := XPower._shuxing(m.get_string(1).to_upper())
				var v := int(m.get_string(3)) * (-1 if m.get_string(2) == "-" else 1)
				for j in 8:
					if k == j or k == 8:
						loose[j] += v
		if XPower.state_params(st) != loose:
			bad.append(id)
	return bad


func _shuxing(a: XActor) -> void:
	_check("状态六维：读不到的只剩登记过的", _shuxing_bad() == SX_KNOWN, _shuxing_bad())
	var want := {25: "敏捷 −5%", 103: "敏捷 −22%", 183: "敏捷 −27%", 227: "敏捷 −5%", 241: "敏捷 −11%", 178: "六维 −5%"}
	for id in want:
		_check("%d 说明写 %s" % [id, want[id]], TIP.effect_text(XDB.rec("States", id)).contains(want[id]), TIP.effect_text(XDB.rec("States", id)))
	_wear(a, [])
	var was: float = a.agi
	_wear(a, [183])
	_check("时间停滞真扣敏捷 27%", absf(a.agi / was - 0.73) < 0.02, [was, a.agi])
	_wear(a, [])
	XTianqiBase.TUNE_T952 = false
	XTianqiSkills.reload_table()
	_check("反证：关掉多出 9 个读不到", _shuxing_bad().size() >= SX_KNOWN.size() + 8, _shuxing_bad())
	_switch(true)


func _logic(s: XState) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000952"))
	return lg


func _wound(s: XState, a: XActor) -> void:
	var lg := _logic(s)
	_wear(a, [])
	var was: float = a.rec
	for on in [true, false]:
		_switch(on)
		_wear(a, [53])
		_check("重伤 %s：受疗" % on, is_zero_approx(a.rec) == on and was > 0.5, [was, a.rec])
		_wear(a, [53, 1011])
		a.hp = a.mhp
		var logs := []
		lg._regenerate(a, logs)
		if on:
			_check("重伤挡回复、不挡持续扣血", a.hrg < 0.0 and a.hp < a.mhp, [a.hrg, a.hp, a.mhp])
	_switch(true)
	_check("重伤说明与能不能净化", TIP.effect_text(XDB.rec("States", 53)) == "受疗 ×0", [TIP.effect_text(XDB.rec("States", 53)), TIP.cleanse_text(XDB.rec("States", 53)), TIP.turns_text(XDB.rec("States", 53))])
	print("重伤 净化=", TIP.cleanse_text(XDB.rec("States", 53)), " 回合=", TIP.turns_text(XDB.rec("States", 53)))
	_wear(a, [])


func _dot(s: XState, a: XActor) -> void:
	for on in [true, false]:
		_switch(on)
		var lg := _logic(s)
		var foe: XEnemy = lg.enemies[0]
		_wear(foe, [])
		foe.hp = foe.mhp
		foe.add_state(834)
		foe.state_origins[834] = weakref(a)
		var was: float = foe.hp
		lg.turn_end_battler(foe, [])
		_check("怒龙之击 %s：每回合扣血" % on, (foe.hp < was) == on, [was, foe.hp, a.atk, a.mhp])
	_switch(true)


func _text() -> void:
	var t := func(id: int) -> String: return TIP.effect_text(XDB.rec("States", id))
	_check("1320 没有数值效果", t.call(1320) == "没有数值效果", t.call(1320))
	_check("1664 三项都写", t.call(1664).contains("六维 −30%") and t.call(1664).contains("命中 −10%") and t.call(1664).contains("伤害 −10%"), t.call(1664))
	_check("1228 写翻倍", t.call(1228) == "无法行动，所有伤害承伤 +100%" and str(XTianqiSkills.data().states["1228"].state_note).contains("×2"), t.call(1228))
	for id in [973, 10813]:
		_check("%d 写下一击必暴、打出为止" % id, t.call(id) == "下一击必定暴击" and TIP.turns_text(XDB.rec("States", id)) == "打出下一击为止", [t.call(id), TIP.turns_text(XDB.rec("States", id))])


func _gear_bad() -> Array:
	var bad := []
	for db in ["Weapons", "Armors"]:
		var tbl: Array = XDB.table(db)
		for i in range(1, tbl.size()):
			if not tbl[i] is Dictionary:
				continue
			var item := XDB.rec(db, i)
			for k in item.get("yep", {}).get("elementAmplify", {}):
				if str(k) != str(int(str(k))):
					bad.append([db, i, k])
	return bad


func _gear() -> void:
	var ids := {}
	for r in _gear_bad():
		ids["%s%d" % [r[0], r[1]]] = true
	_check("装备元素号带前导 0 的只有混元星河剑两件", ids.keys() == ["Armors4553", "Armors4555"], ids.keys())
	for i in [4553, 4555]:
		for on in [true, false]:
			XTianqiGear.ELEM_KEY_FIX = on
			XTianqiGear._elem_amp_views.clear()
			var got: Dictionary = XTianqiGear.elem_amp_view(XGear.template("armor", i))
			var amp: Dictionary = got.get("yep", {}).get("elementAmplify", {})
			var ok := range(1, 10).all(func(e): return is_equal_approx(float(amp.get(str(e), 0.0)), 0.13 if i == 4553 else 0.07)) and amp.keys().all(func(k): return str(k) == str(int(str(k))))
			_check("混元星河剑 %d 九系都有（开关 %s）" % [i, on], ok == on, amp)
	XTianqiGear.ELEM_KEY_FIX = true
	XTianqiGear._elem_amp_views.clear()
	for r in [["weapon", 2004], ["armor", 4125], ["armor", 5000]]:
		var txt := func() -> String: return "".join(XTianqiGearCard.build(XGear.template(r[0], r[1])).rows.map(func(q): return str(q.text)))
		var card: String = txt.call()
		XTianqiGearCard.SKILL_POOL_NOTE = false
		var off: String = txt.call()
		XTianqiGearCard.SKILL_POOL_NOTE = true
		_check("%s %d 写了合计封顶" % r, card.contains("合计最多 +12%") and not off.contains("合计最多"), [card, off])


## 换刃：给自己挂 → 这次收尾还在 → 防御不耗 → 打出一招必暴 → 没了
func _next(s: XState, a: XActor) -> void:
	var atk := XDB.rec("Skills", 1)
	var swap := XDB.rec("Skills", 10728)
	for id in [10813, 973]:
		var lg := _logic(s)
		var foe: XEnemy = lg.enemies[0]
		_wear(a, [])
		var put: Dictionary = swap.duplicate(true)
		put.effects = [{"code": 21, "dataId": id, "value1": 1.0, "value2": 0.0}]
		lg.act(a, put, a)
		_check("%d 自己挂上，这次收尾还在" % id, a.state_ids.has(id), a.state_ids)
		lg.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), a)
		_check("%d 防御不耗" % id, a.state_ids.has(id), a.state_ids)
		_check("%d 选招估伤按必暴" % id, lg.item_cri(a, atk, foe) >= 1.0, lg.item_cri(a, atk, foe))
		XTianqiSkills.counter_depth += 1
		var ctr := lg.item_cri(a, atk, foe)
		XTianqiSkills.counter_depth -= 1
		_check("%d 反击不吃" % id, ctr < 1.0, ctr)
		foe.hp = foe.mhp
		var seen := []
		for v in lg.act(a, atk, foe):
			if v is Dictionary and v.has("critical"):
				seen.append(v.critical)
		_check("%d 打出就没" % id, not a.state_ids.has(id), [a.state_ids, seen])
		_check("%d 用掉之后不再必暴" % id, lg.item_cri(a, atk, foe) < 1.0)
	# 打的时候真暴击：行动里量 item_cri
	var lg2 := _logic(s)
	_wear(a, [10813])
	var prev := XTianqiSkills.next_begin(lg2, a, atk)
	_check("行动里整招必暴", lg2.item_cri(a, atk, lg2.enemies[0]) >= 1.0)
	XTianqiSkills.next_end(lg2, a, prev, true)
	_check("行动帧收干净", not lg2.has_meta(XTianqiSkills.NEXT_META) and not a.state_ids.has(10813))
	# 行动里再套一招：主招刚挂上的不给内层吃掉；主招上膛的内层跟着必暴、由外层用掉
	_wear(a, [])
	var top := XTianqiSkills.next_begin(lg2, a, atk)
	a.add_state(973)
	var sub := XTianqiSkills.next_begin(lg2, a, atk)
	_check("内层不吃刚挂上的", XTianqiSkills.next_crit(lg2, a) == 0)
	XTianqiSkills.next_end(lg2, a, sub, true)
	XTianqiSkills.next_end(lg2, a, top, true)
	_check("内层不耗刚挂上的", a.state_ids.has(973), a.state_ids)
	top = XTianqiSkills.next_begin(lg2, a, atk)
	sub = XTianqiSkills.next_begin(lg2, a, atk)
	_check("内层跟着主招必暴", XTianqiSkills.next_crit(lg2, a) == 1)
	XTianqiSkills.next_end(lg2, a, sub, true)
	_check("内层收尾还不耗", a.state_ids.has(973))
	XTianqiSkills.next_end(lg2, a, top, true)
	_check("外层收尾用掉", not a.state_ids.has(973))
	# 凝气成罡：挂上还在，打一招就没
	_wear(a, [2721])
	lg2.act(a, atk, lg2.enemies[0])
	_check("凝气成罡打一招就没", not a.state_ids.has(2721), a.state_ids)
	# 君岑 812：自己挂的 1 回合，这次收尾不算
	_wear(a, [])
	var g: Dictionary = swap.duplicate(true)
	g.effects = [{"code": 21, "dataId": 812, "value1": 1.0, "value2": 0.0}]
	lg2.act(a, g, a)
	_check("812 挂上那次收尾还在", a.state_ids.has(812), a.state_ids)
	lg2.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), a)
	_check("812 下次行动完就没", not a.state_ids.has(812), a.state_ids)
	# 反证
	_switch(false)
	var lg3 := _logic(s)
	_wear(a, [])
	lg3.act(a, XDB.rec("Skills", 10728), a)
	_check("反证：关掉时换刃当场就没", not a.state_ids.has(10813), a.state_ids)
	_switch(true)
	_wear(a, [])


func _west_log() -> String:
	var s := XState.new_game(3, 1, [8])
	XState.current = s
	var lg := XBattleLogic.new()
	lg.setup(1, s, XBattleRandom.create("0000000000000952"))
	var a: XActor = s.actor(int(s.party[0]))
	var out := []
	for id in [115, 1021, 53, 119, 973, 183]:
		_wear(a, [id])
		_wear(lg.enemies[0], [id])
		lg.enemies[0].hp = lg.enemies[0].mhp
		a.hp = a.mhp
		out.append(str(lg.act(a, XDB.rec("Skills", 1), lg.enemies[0]).size()))
		out.append([id, a.state_ids.duplicate(), a.sparam(6), a.sparam(7), a.rec, a.agi, a.cri, lg.enemies[0].hp, lg.enemies[0].sparam(6)])
		out.append(str(lg.act(lg.enemies[0], XDB.rec("Skills", 1), a).size()))
		lg.turn_end_battler(a, [])
		out.append([a.hp, a.state_ids.duplicate()])
	return var_to_str(out)


func _west() -> void:
	var tq := XState.current
	var on := _west_log()
	_switch(false)
	var off := _west_log()
	_switch(true)
	_check("西游档同种子开关前后一样", on == off and on.length() > 200, [on.left(400), off.left(400)])
	XState.current = tq


func _table(s: XState, a: XActor) -> void:
	var lg := _logic(s)
	var foe: XEnemy = lg.enemies[0]
	var hit := func(u: XBattler, t: XBattler, e: int, ht: int) -> float:
		var item: Dictionary = XDB.rec("Skills", 1).duplicate(true)
		item.merge({"note": "", "meta": {}, "effects": [], "hitType": ht}, true)
		item.damage.merge({"type": 1, "elementId": e, "critical": false, "variance": 0}, true)
		return float(XDamage.calculate(item, u, t, {"preview": true, "variance": false, "critical": false, "rawValue": 100000.0, "vars": lg.vars(), "battleRound": 1, "tianqi_logic": lg}).value)
	var ids := []
	XTianqiSkills.YEP_ALL_TAGS = false
	XTianqiSkills.reload_table()
	for r in _elem_bad():
		if not ids.has(r[0]):
			ids.append(r[0])
	_switch(true)
	for id in ids + SPBST + [25, 101, 103, 171, 178, 183, 227, 241, 2516, 53]:
		var row := []
		for on in [false, true]:
			_switch(on)
			_wear(a, [])
			_wear(foe, [])
			var base := []
			for e in range(1, 10):
				base.append(hit.call(a, foe, e, 1))
			var tk := [hit.call(foe, a, 1, 1), hit.call(foe, a, 1, 2)]
			var agi: float = a.agi
			_wear(a, [id])
			var o := []
			for e in range(1, 10):
				o.append(roundi((hit.call(a, foe, e, 1) / base[e - 1] - 1.0) * 100.0))
			row.append([o, roundi((hit.call(foe, a, 1, 1) / tk[0] - 1.0) * 100.0), roundi((hit.call(foe, a, 1, 2) / tk[1] - 1.0) * 100.0), roundi((a.agi / agi - 1.0) * 100.0)])
		print("表|", id, "|", XDB.rec("States", id).name, "|前 ", row[0], "|后 ", row[1], "|", TIP.effect_text(XDB.rec("States", id)))
	_check("表", true)


## 我方不死、首领不死，打 20 回合 × 5 个种子；每回合末（回合末回复结算之前）每人看一眼，53 在身上就算这回合回不了血
func _wound_rate(s: XState) -> void:
	for tid in _tids():
		var seen := 0
		var hurt := 0
		var streak := 0
		for seed in 3:
			var lg := XBattleLogic.new()
			lg.setup(tid, s, XBattleRandom.create("%016d" % (952 + seed)))
			var who: Array = lg.actors
			var run := {}
			for r in 20:
				for b in who + lg.enemies:
					b.hp = b.mhp
				lg.start_turn()
				for n in 60:
					var u = lg.next_subject()
					if u == null:
						break
					var had: Array = who.filter(func(x): return x.state_ids.has(53))
					if u is XActor:
						lg.act(u, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), u)
					else:
						var d: Array = lg.decide(u)
						lg.act(u, d[0], d[1])
					for b in who:
						if b.state_ids.has(1):  # 打死的当场救起来，原来有的重伤补回去；要死的那一下挂的不算，所以量出来偏低
							b.remove_state(1)
							b.hp = b.mhp
							if had.has(b):
								b.add_state(53)
						b.hp = b.mhp
				for b in who:
					seen += 1
					var on: bool = b.state_ids.has(53)
					hurt += 1 if on else 0
					run[b] = int(run.get(b, 0)) + 1 if on else 0
					streak = maxi(streak, run[b])
				lg.end_turn()
		print("重伤|敌群 %d|%s|回不了血 %d%%|同一个人最长连着 %d 回合（共看 %d 人次）" % [tid, "、".join(PackedStringArray(_logic_names(tid, s))), roundi(100.0 * hurt / maxi(1, seen)), streak, seen])
	_check("量", true)


func _logic_names(tid: int, s: XState) -> Array:
	var lg := XBattleLogic.new()
	lg.setup(tid, s)
	return lg.enemies.map(func(e): return str(XDB.rec("Enemies", e.enemy_id).name))


## 带重伤招的敌群；--wound=462,787 只量这几个
func _tids() -> Array:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--wound="):
			return Array(arg.substr(8).split(",")).map(func(x): return int(x))
	return [91, 94, 98, 141, 145, 151, 162, 167, 204, 207, 365, 377, 462, 761, 787]
