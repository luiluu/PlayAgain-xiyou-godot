extends Node
## T928 第二段（第 7、8、9、12 条＋元素写错的；分节标号同派单）：
## 7 苍苍白骨改偏生存、评分和同货架戒指齐平；8 九件写了没生效的特效接上（真打一次数段数、按倍率算合计增量不超卡面）；
## 9 八倍镜＋教爷两件凑成一套，战魂剩下六件照旧；12 十五件传说升不朽、需求等级不变、掉落池跟着变；
## 元素：改过的件标签对得上文字，全部装备卡面写的元素百分比等于实际；西游档：同一套检查的件、招原样。

const Kit := preload("res://tests/lib/tq_save_kit.gd")

var results: Array = []

## [件, 招, 戴着的段数, 不戴（特效拿掉）的段数, 另要穿着的, 卡面写的总增量]
const HITS := [
	["weapon:1108", 793, 4, 1, [], 0.12],
	["weapon:1045", 463, 3, 3, [], 0.12],
	["armor:2534", 1956, 4, 1, [], 0.12],
	["armor:4141", 3890, 8, 5, ["weapon:1684"], 0.12],
	["armor:3750", 282, 5, 1, [], 0.09],
	["armor:3746", 282, 2, 1, [], 0.03],
	["armor:3746", 282, 6, 5, ["armor:3750"], 0.03],
	["armor:3750", 288, 7, 3, [], 0.09],
	["armor:3750", 288, 8, 4, ["armor:3746"], 0.09],
	["armor:1600", 949, 3, 1, [], 0.12],
	["armor:1578", 939, 3, 1, [], 0.12],
]
## 卡面定稿（T928 复核第六节），整行照抄
const TEXT := {
	"armor:3774": ["\\c[1]特效：伤害、爆伤 +25%", "\\c[1]特效：神圣伤害 +2%"],
	"weapon:1684": ["\\c[3]套装（2）：伤害 +5%"],
	"armor:4141": ["\\c[3]套装（2）：伤害 +5%", "\\c[1]特效：「死亡弹幕*灭」追加 3 段，总伤害 +12%"],
	"armor:1578": ["\\c[1]特效：「坍缩黑洞」追加 2 段，总伤害 +12%"],
	"armor:1600": ["\\c[1]特效：「星辰碎冰」追加 2 段，总伤害 +12%"],
	"armor:2534": ["\\c[1]特效：「死亡弹幕」追加 3 段，总伤害 +12%"],
	"armor:3746": ["\\c[1]特效：「奥术波动」追加 1 段，总伤害 +3%"],
	"armor:3750": ["\\c[1]特效：「奥术波动」追加 4 段，总伤害 +9%"],
	"weapon:1108": ["\\c[1]特效：「十字斩」追加 3 段，总伤害 +12%"],
	"weapon:1045": ["\\c[1]特效：习得「升龙拳」（3 段），总伤害 +12%"],
	"armor:2580": ["\\c[1]特效：开场身化流光，所有闪避 +50%，持续 1 回合"],
	"armor:157": ["\\c[1]特效:仙灵饰品(所有元素伤害+1%，魔法消耗率-5%)"],
	"armor:1837": ["\\c[1]特效:勇者导师(1-30级技能伤害+30%，所有伤害+2%)"],
	"armor:1196": ["\\c[1]特效:圣疗(治疗值+600，治疗效果+2%)"],
	"armor:2610": ["\\c[1]特效:黑耀魔能(所有伤害+2%)"],
}
const FLOW := 10890  # 流光
const UP := ["armor:3774", "armor:3775", "armor:3776", "armor:3777", "armor:3784", "armor:3785", "armor:3786",
	"weapon:1609", "weapon:1610", "weapon:1611", "weapon:1612", "weapon:1613", "weapon:1614", "weapon:1615", "weapon:1616"]
## 元素标签改过的件 → 改完的元素（1 物 2 火 3 冰 4 地 5 雷 6 自然 7 奥术 8 圣 9 暗 10 治疗）
const ELEM := {"weapon:679": [3], "weapon:724": [2, 6], "weapon:968": [6, 10], "weapon:1344": [1], "weapon:1378": [6], "weapon:1400": [2, 6],
	"weapon:1538": [1], "weapon:1755": [7], "weapon:1659": [1, 9], "weapon:1686": [1, 2, 3, 4, 5, 6, 7, 8, 9], "armor:919": [3], "armor:946": [7],
	"armor:988": [3], "armor:1009": [4, 6], "armor:1054": [2, 6], "armor:1595": [1], "armor:1596": [1], "armor:1597": [6], "armor:1598": [6],
	"armor:1638": [4], "armor:1651": [4], "armor:1745": [4, 6], "armor:1869": [3], "armor:2592": [5], "armor:2597": [1], "armor:2985": [1, 8],
	"armor:3786": [7], "armor:3940": [3], "armor:4073": [7, 8], "armor:4286": [4, 6], "armor:4287": [3, 5], "armor:4315": [1, 2, 9],
	"armor:1620": [2, 3, 4, 5, 6, 7, 8, 9], "armor:1621": [2, 3, 4, 5, 6, 7, 8, 9], "armor:1622": [2, 3, 4, 5, 6, 7, 8, 9], "armor:1851": [2, 3, 4, 5, 6, 7, 8, 9],
	"armor:496": [6], "armor:843": [6], "armor:996": [8], "armor:1538": [1, 2, 3, 4, 5, 6, 7, 8, 9], "armor:3936": [1, 2, 3, 4, 5, 6, 7, 8, 9],
	"armor:4025": [1, 2, 3, 4, 5, 6, 7, 8, 9], "armor:2611": [1, 2, 3, 4, 5, 6, 7, 8, 9], "armor:2976": [1], "armor:2978": [1]}
## T936：卡面写着、原来没能力的件，补完的 [元素, 百分比]（卡面也写这个数）
const T936_ADD := {"armor:328": [[3], 1], "armor:634": [[4], 2], "armor:642": [[8], 2], "armor:985": [[1], 1], "armor:1086": [[4], 2], "armor:1096": [[3], 2],
	"armor:1562": [[1], 1], "armor:1743": [[1], 2], "armor:1764": [[2, 3, 4, 5, 6, 7, 8, 9], 2], "armor:1845": [[1], 2], "armor:1846": [[1], 2], "armor:1854": [[3], 2],
	"armor:2318": [[7], 2], "armor:2564": [[3], 2], "armor:2595": [[1], 1], "armor:2939": [[8, 10], 2], "armor:3601": [[5], 1],
	"armor:3607": [[1, 2, 3, 4, 5, 6, 7, 8, 9], 1], "armor:4079": [[1], 3],
	"weapon:1077": [[1], 10], "weapon:1146": [[1], 2], "weapon:1154": [[1], 10], "weapon:1155": [[1], 10], "weapon:1392": [[1], 15], "weapon:1510": [[4], 8],
	"weapon:1504": [[3], 5], "weapon:1507": [[1], 5], "weapon:1521": [[1], 15], "weapon:1523": [[9], 10],
	# T1032：这两件启封里拿得到（13 层守层者商店、17 层宝箱怪），T936 删的那句补回能力
	"armor:833": [[8], 2], "armor:4381": [[1], 2]}
## 启封没投放、删掉那句的（7997 是坐骑：启封坐骑只给敏捷和先制，本体加成不算）→ 卡面剩下的特效行里不许再有的字
const T936_CUT := ["armor:122", "armor:127", "armor:632", "armor:3610", "armor:4035", "armor:4036", "armor:4037", "armor:4039", "armor:4040", "armor:4041",
	"armor:4043", "armor:4044", "armor:4045", "armor:4368", "armor:7997"]
## 有能力、原来没写字的 → 补上的那行
const T936_SAY := {"armor:261": "\\c[1]特效：寒冰伤害 +1%", "armor:489": "\\c[1]特效：神圣伤害 +1%", "armor:498": "\\c[1]特效：雷电伤害 +1%", "armor:1668": "\\c[1]特效：所有元素伤害 +1%",
	"armor:1736": "\\c[1]特效：大地伤害 +2%", "armor:3650": "\\c[1]特效：大地伤害 +2%", "weapon:1563": "\\c[1]特效：物理伤害 +20%", "armor:4014": "\\c[1]特效:全伤+2%，伤害 +15%，40-45技能伤+15%",
	"armor:4325": "\\c[1]特效：物理、奥术伤害 +3%"}
const NAMES := {"所有元素": 2, "所有": 2, "全": 2, "治疗": 10, "物理": 1, "火焰": 2, "寒冰": 3, "冰霜": 3, "大地": 4, "雷电": 5, "自然": 6, "奥术": 7, "神圣": 8, "黑暗": 9}


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _run() -> void:
	var kit := Kit.new("xiyou_t928_gear")
	var s := Kit.new_game()
	_bone()
	_hits(s)
	_others(s)
	_flow(s)
	_gear_tp(s)
	_text()
	_suits(s)
	_quality()
	_elements()
	_t936(s)
	_xiyou()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


static func gear(k: String) -> Dictionary:
	return XGear.template(k.get_slice(":", 0), int(k.get_slice(":", 1)))


static func lines(k: String) -> Array:
	var out := []
	for m in RegEx.create_from_string("text=([^>]*?)\\s*size=").search_all(str(XHelpCard.gear_note_views(gear(k)).note)):
		out.append(m.get_string(1))
	return out


func wear(a: XActor, keys: Array) -> void:
	a.keep_unequippable = true
	for i in a.equips.size():
		a.equips[i] = null
	var at := 0
	for k in keys:
		a.equips[at] = gear(k)
		at += 1
	a.param_mark_dirty()
	a.refresh_passive()


func _bone() -> void:
	var it := gear("armor:4115")
	var rest := []
	for m in XDB.table("CodexMerchants").routes:
		var pool: Array = XAbyssMerchant.route(int(m)).pool
		if pool.any(func(d): return str(d.db) == "Armors" and int(d.id) == 4115):
			rest = pool.filter(func(d): return str(d.db) == "Armors" and int(d.id) != 4115).map(func(d): return gear("armor:%d" % int(d.id))).filter(func(o): return int(o.etypeId) == int(it.etypeId))
	var pw := rest.map(func(o): return float(XPower.equipment(XHelpCard.gear_note_views(o)).total))
	pw.sort()
	var me := float(XPower.equipment(XHelpCard.gear_note_views(it)).total)
	check("7.score_is_median", pw.size() >= 5 and absf(me / float(pw[pw.size() / 2]) - 1.0) < 0.02, [me, pw])
	var note := str(it.note)
	check("7.tags", note.contains("<passiveCrHarmRi:10>") and not note.contains("passiveHarmRi") and not note.contains("Element Amplify") and (it.get("yep", {}).get("elementAmplify", {}) as Dictionary).is_empty())
	check("7.brackets", note.count("<") == note.count(">"), [note.count("<"), note.count(">")])
	var s := XState.current
	var a: XActor = s.actor(int(s.party[0]))
	a.change_level(70)
	wear(a, [])
	var was := [a.param(0), a.param(3), a.param(5), a.xparam(1)]
	wear(a, ["armor:4115"])
	var now := [a.param(0), a.param(3), a.param(5), a.xparam(1)]
	check("7.survives", now[0] >= was[0] * 1.15 and now[1] >= was[1] * 1.2 and now[2] >= was[2] * 1.2 and is_equal_approx(now[3] - was[3], 0.25), [was, now])
	check("7.card", lines("armor:4115").slice(1) == ["暴击、命中 +30%", "所有闪避 +25%", "\\c[1]特效：生命 +15%", "\\c[1]特效：物抗、魔抗 +20%", "\\c[1]特效：爆伤 +10%"], lines("armor:4115"))


## 真打一次，数这招落了几段；倍率用表里 conds 的积
func _count(s: XState, a: XActor, sid: int) -> int:
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[20]), s, XBattleRandom.create("0000000000000928"))
	a.recover_all()
	a.tp = 100
	a.cooldowns.clear()
	var t = lg.enemies.filter(func(e): return not e.hidden)[0]
	t.hp = t.mhp
	var n := 0
	for r in lg.act(a, XDB.rec("Skills", sid), t):
		if r is Dictionary and r.get("type") == "hit" and int((r.get("skill", {}) as Dictionary).get("id", 0)) == sid:
			n += 1
	lg.end_battle(1)
	return n


static func mult_of(a: XActor, sid: int) -> float:
	var tab: Dictionary = XTianqiGeneralBooks.data().skills if XTianqiGeneralBooks.has(sid) else XTianqiSkills.data().skills
	var row: Dictionary = tab[str(sid) if tab.has(str(sid)) else sid] if tab.has(str(sid)) or tab.has(sid) else XTianqiSkills._skills[sid]
	var m := 1.0
	for c in row.damage.get("conds", []):
		if not (str(c.get("need", "")).contains(":")):
			continue
		if XTianqiSkills.owns(a, c.need) and (not c.has("need_skill") or XTianqiSkills.owns(a, c.need_skill)):
			m *= float(c.mult)
	return m


func _hits(s: XState) -> void:
	var a: XActor = s.actor(int(s.party[0]))
	a.change_level(70)
	for r in HITS:
		var tag := "8.%s.%d%s" % [r[0], r[1], "+" if not r[4].is_empty() else ""]
		wear(a, r[4])
		var n0 := _count(s, a, r[1])
		var m0 := mult_of(a, r[1])
		var est0 := int(XDB.rec("Skills", r[1]).yepEffects) - XTianqiSkills.gear_if_off(a, XDB.rec("Skills", r[1]))
		wear(a, r[4] + [r[0]])
		var n1 := _count(s, a, r[1])
		var m1 := mult_of(a, r[1])
		var est1 := int(XDB.rec("Skills", r[1]).yepEffects) - XTianqiSkills.gear_if_off(a, XDB.rec("Skills", r[1]))
		check(tag + ".estimate", est0 == n0 and est1 == n1, [est0, n0, est1, n1])
		check(tag + ".hits", n1 == r[2] and n0 == r[3], [n0, n1])
		# 463 只有戴龙拳才会：段数写死 3 段，每段系数已是 2 倍的 1/3，增量全在倍率里
		var gain := (m1 if r[1] == 463 else float(n1) * m1 / (float(n0) * m0)) - 1.0
		check(tag + ".total", gain > 0.0 and gain <= r[5] + 0.005, [gain, n0, m0, n1, m1])
		check(tag + ".card", lines(r[0]).any(func(l): return l.contains("总伤害 +%d%%" % roundi(r[5] * 100))), lines(r[0]))


func _others(s: XState) -> void:
	var a: XActor = s.actor(int(s.party[0]))
	# 1045 习得升龙拳
	wear(a, [])
	var had := a.skills().any(func(k): return int(k.id if k is Dictionary else k) == 463)
	wear(a, ["weapon:1045"])
	check("8.1045.learns", not had and a.skills().any(func(k): return int(k.id if k is Dictionary else k) == 463))
	# 1684 把普攻换成 3890，八倍镜那条有人用得到
	wear(a, ["weapon:1684", "armor:4141"])
	check("8.4141.attack", a.attack_skill_id() == 3890, a.attack_skill_id())
	# 2580 开场上流光，状态到期就没
	wear(a, ["armor:2580"])
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000928"))
	check("8.2580.opening", a.state_ids.has(FLOW) and not a.state_ids.has(222), a.state_ids)
	lg.end_battle(1)
	# 4110 敏捷 +10%、再次释放 +5% 真认
	check("8.4110.source", XTianqiSkills.again_sources().has("armor:4110"), XTianqiSkills.again_sources().keys().filter(func(k): return k is String))
	wear(a, ["armor:4110"])
	var agi := a.param(6)
	var bare := gear("armor:4110")
	bare.traits = bare.traits.filter(func(t): return int(t.code) != 21)
	a.equips[0] = bare
	a.param_mark_dirty()
	check("8.4110.agi", absf(agi / a.param(6) - 1.1) < 0.01, [agi, a.param(6)])


## P2-2：流光只有闪避，不带无光黑雾的暴击回避和物理伤；1 回合、能驱散、能点开看说明
func _flow(s: XState) -> void:
	var st := XDB.rec("States", FLOW)
	var tr: Array = st.traits
	check("flow.traits", tr.map(func(t): return [int(t.code), int(t.dataId), float(t.value)]) == [[22, 1, 0.5], [22, 4, 0.5]], tr)
	check("flow.record", str(st.name) == "流光" and int(st.maxTurns) == 1 and int(st.minTurns) == 1 and int(st.autoRemovalTiming) == 2 and (st.get("yep", {}).get("elementAmplify", {}) as Dictionary).is_empty(), st)
	check("flow.card", str(st.note).contains("<StateNote>\n所有闪避 +50%\n</StateNote>") and not str(st.note).contains("黑雾") and int(st.iconIndex) > 0, st.note)
	var fog := XDB.rec("States", 222)
	check("flow.like_fog", str(st.meta.get("BuffType", "")) == str(fog.meta.get("BuffType", "")) and str(st.meta.get("BuffType", "")) != "", [st.meta, fog.meta])
	var a: XActor = s.actor(int(s.party[0]))
	wear(a, [])
	a.clear_states()
	var was := [a.xparam(1), a.xparam(4), a.xparam(3), a.xparam(2)]
	wear(a, ["armor:2580"])
	var worn := [a.xparam(1), a.xparam(4), a.xparam(3), a.xparam(2)]
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000928"))
	var now := [a.xparam(1), a.xparam(4), a.xparam(3), a.xparam(2)]
	check("flow.evade_only", is_equal_approx(now[0] - worn[0], 0.5) and is_equal_approx(now[1] - worn[1], 0.5) and is_equal_approx(now[2], worn[2]) and is_equal_approx(now[3], worn[3]), [was, worn, now])
	check("flow.badge", XSideStatus.cell_rows(a).any(func(r): return int(r.icon) == int(st.iconIndex)), XSideStatus.cell_rows(a))
	var page: Array = XPartyStatusPanel.rows_for(a).filter(func(r): return JSON.stringify(r).contains("流光"))
	check("flow.page", page.size() == 1 and JSON.stringify(page[0]).contains("闪避 +50%，魔法闪避 +50%") and XSideStatus.state_kind(st, false) == "增益", page)
	XYunshang._dispel(lg, a)
	check("flow.dispel", not a.state_ids.has(FLOW), a.state_ids)
	a.add_state(FLOW)
	lg.turn_end_battler(a, [])
	check("flow.one_turn", not a.state_ids.has(FLOW), a.state_ids)
	lg.end_battle(1)


## P3-1：装备追加的段数只加伤害，出手的人每次回的 TP、血、魔和不戴时一样
func _gear_tp(s: XState) -> void:
	var a: XActor = s.actor(int(s.party[0]))
	a.change_level(70)
	for r in HITS:
		if r[1] == 463:
			continue
		wear(a, r[4])
		var g0 := _gain(s, a, r[1])
		wear(a, r[4] + [r[0]])
		var g1 := _gain(s, a, r[1])
		print("GEAR_GAIN ", r[0], " ", r[1], " ", g0, " -> ", g1)
		check("tp.%s.%d%s" % [r[0], r[1], "+" if not r[4].is_empty() else ""], g0 == g1, [g0, g1])
	wear(a, ["weapon:1684", "armor:4141"])
	var on := _gain(s, a, 3890)
	check("tp.scope_25", is_equal_approx(on[0], 25.0 * a.tcr), on)
	XActionSequence.GEAR_SEG_NO_TP = false
	var off := _gain(s, a, 3890)
	XActionSequence.GEAR_SEG_NO_TP = true
	check("tp.switch_off_40", is_equal_approx(off[0], 40.0 * a.tcr), off)
	# 血月三件套那招是定过的：穿齐多打 6 段、每段照回 10 TP（事项 87），不受这条影响
	wear(a, [])
	var b0 := _gain(s, a, 3647)
	wear(a, ["armor:1568", "armor:1569", "armor:1570"])
	var b1 := _gain(s, a, 3647)
	check("tp.blood_moon_kept", b0[0] > 0.0 and b1[0] > b0[0], [b0, b1])
	# T960 新增 6 招（321/448/449/794/944/1108）同口径：不戴装回原值，戴装追加段不额外回 TP（仍回同一个原值）；关开关才多回
	var t960_tp_cases := [
		["t960.448", 448, [], ["armor:491"], 15.0, 30.0],
		["t960.449", 449, [], ["weapon:673"], 15.0, 45.0],
		["t960.794", 794, [], ["weapon:1024"], 20.0, 60.0],
		["t960.944", 944, ["weapon:1089"], ["weapon:1089", "weapon:1024"], 25.0, 75.0],
		["t960.1108.673", 1108, [], ["weapon:673"], 20.0, 60.0],
		["t960.1108.dual", 1108, [], ["weapon:673", "weapon:1024"], 20.0, 100.0],
		["t960.321.673", 321, [], ["weapon:673"], 60.0, 180.0],
		["t960.321.dual", 321, [], ["weapon:673", "weapon:1024"], 60.0, 300.0],
	]
	for tc in t960_tp_cases:
		var lbl: String = tc[0]
		var sid: int = tc[1]
		var base_eq: Array = tc[2]
		var on_eq: Array = tc[3]
		var want_base: float = tc[4]
		var want_off: float = tc[5]
		wear(a, base_eq)
		var tp0 := _tp_gain_exact(s, a, sid)
		wear(a, on_eq)
		var tp1 := _tp_gain_exact(s, a, sid)
		XActionSequence.GEAR_SEG_NO_TP = false
		var tp_off := _tp_gain_exact(s, a, sid)
		XActionSequence.GEAR_SEG_NO_TP = true
		check("tp.%s.base_and_worn" % lbl, is_equal_approx(tp0, want_base * a.tcr) and is_equal_approx(tp1, want_base * a.tcr),
			{"tp0": tp0, "tp1": tp1, "want": want_base * a.tcr})
		check("tp.%s.switch_off" % lbl, is_equal_approx(tp_off, minf(a.max_tp(), want_off * a.tcr)) and tp_off > tp1,
			{"tp_off": tp_off, "tp1": tp1, "want_off": minf(a.max_tp(), want_off * a.tcr)})
	# 启封里「装备条件段＋每段回 TP」的招：454 没有来源会给，3647 血月照旧，3890（T928）及 321/448/449/794/944/1108（T960）均已纳入 GEAR_SEG_SKILLS；多出新的要来看
	var left := []
	var t: Array = XDB.table("Skills")
	for id in range(1, t.size()):
		if t[id] == null:
			continue
		var rec := XDB.rec("Skills", id)
		if float(rec.get("tpGain", 0)) > 0.0 and rec.get("yepSeq") is Dictionary and JSON.stringify(rec.yepSeq).to_lower().contains("if user.has"):
			left.append(id)
	check("tp.list", left == [321, 448, 449, 454, 794, 944, 1108, 3647, 3890], left)


## 精确量出手者放一次招净得的 TP（起手给足技能耗 TP，目标加厚血且零闪避／零反击，保证全部段数命中）
func _tp_gain_exact(s: XState, a: XActor, sid: int, troop_id := 0) -> float:
	var lg := XBattleLogic.new()
	var t = null
	if troop_id > 0:
		lg.setup(troop_id, s, XBattleRandom.create("0000000000000928"))
		t = lg.enemies.filter(func(e): return not e.hidden)[0]
	else:
		for k in XGuardianRework.TROOPS:
			lg = XBattleLogic.new()
			lg.setup(int(XGuardianRework.TROOPS[k]), s, XBattleRandom.create("0000000000000928"))
			t = lg.enemies.filter(func(e): return not e.hidden)[0]
			if t.cnt == 0.0 and t.mrf == 0.0:
				break
			lg.end_battle(1)
	for e in lg.enemies:
		e.add_param(0, 1e9)
		e.param_refresh()
		e.hp = e.mhp
		e.eva = 0.0
		e.cnt = 0.0
		e.mrf = 0.0
	a.recover_all()
	a.cooldowns.clear()
	var sk := XDB.rec("Skills", sid)
	var cost_tp := float(lg.skill_cost(a, sk).tp)
	a.tp = cost_tp
	lg.act(a, sk, t)
	var gained := float(a.tp)
	lg.end_battle(1)
	return gained


## 用一次招：出手的人 [回的 TP, 血, 魔]，消耗的魔加回来
func _gain(s: XState, a: XActor, sid: int) -> Array:
	var lg := XBattleLogic.new()
	var t = null
	for k in XGuardianRework.TROOPS:  # 挑一个不反击、不反射的，挨打回的 TP 和掉的血不混进来
		lg = XBattleLogic.new()
		lg.setup(int(XGuardianRework.TROOPS[k]), s, XBattleRandom.create("0000000000000928"))
		t = lg.enemies.filter(func(e): return not e.hidden)[0]
		if t.cnt == 0.0 and t.mrf == 0.0:
			break
		lg.end_battle(1)
	check("tp.quiet_enemy", t.cnt == 0.0 and t.mrf == 0.0, [t.cnt, t.mrf])
	a.recover_all()
	a.cooldowns.clear()
	a.hp = floorf(a.mhp * 0.5)
	a.mp = floorf(a.mmp * 0.5)
	a.tp = 0
	t.hp = t.mhp
	var paid := float(lg.skill_cost(a, XDB.rec("Skills", sid)).mp)
	var was := [a.hp, a.mp]
	lg.act(a, XDB.rec("Skills", sid), t)
	var out := [float(a.tp), float(a.hp) - was[0], float(a.mp) - was[1] + paid]
	lg.end_battle(1)
	return out


func _text() -> void:
	for k in TEXT:
		check("text.%s" % k, TEXT[k].all(func(x): return lines(k).has(x)), lines(k))
	check("text.old_words", TEXT.keys().all(func(k): return not lines(k).any(func(x): return x.contains("多打"))) and not lines("armor:3774").any(func(x): return x.contains("终伤")))
	check("text.arcane_suit", str(XTianqiSuits.template_table().signatures["164"].name) == "奥术璀璨" and not lines("armor:3750").any(func(x): return x.contains("奥数")), lines("armor:3750"))
	check("text.arcane_skills", [3607, 3608, 3609].all(func(i): return str(XDB.rec("Skills", i).name).contains("奥术璀璨")), XDB.rec("Skills", 3607).name)


func _suits(s: XState) -> void:
	var a: XActor = s.actor(int(s.party[0]))
	wear(a, ["weapon:1684"])
	check("9.one_piece", is_equal_approx(XTianqiSuits.attack_mult(a, null, 1), 1.0), XTianqiSuits.attack_mult(a, null, 1))
	wear(a, ["weapon:1684", "armor:4141"])
	check("9.two_pieces", is_equal_approx(XTianqiSuits.attack_mult(a, null, 1), 1.05), XTianqiSuits.attack_mult(a, null, 1))
	check("9.cards", ["weapon:1684", "armor:4141"].all(func(k): return lines(k).has("\\c[3]套装（2）：伤害 +5%") and gear(k).equipment.suits == [189.0]), [gear("weapon:1684").equipment, lines("weapon:1684")])
	# 战魂剩下六件：登记、部位、3 件和 5 件两档原样
	var raw: Array = XDB.table("Armors")
	var left := []
	for id in range(4002, 4008):
		if XDB.rec("Armors", id).traits == raw[id].traits and XDB.rec("Armors", id).equipment == raw[id].equipment and (raw[id].equipment.suits as Array).has(188.0):
			left.append(int(raw[id].etypeId))
	left.sort()
	check("9.188_left", left == [3, 4, 5, 6, 7, 8], left)
	for n in [3, 5]:
		wear(a, range(4002, 4002 + n).map(func(i): return "armor:%d" % i))
		var on := XEquipSuits.active(a).filter(func(b): return not (b as Dictionary).is_empty())
		check("9.188_works.%d" % n, not on.is_empty(), on)


func _quality() -> void:
	var pool := {}
	for r in XTianqiGear.drop_pool():
		pool["%s:%d" % ["weapon" if int(r[0]) == 2 else "armor", int(r[1])]] = true
	var ref := gear("armor:4115")
	for k in UP:
		var it := gear(k)
		var raw: Dictionary = XDB.table("Weapons" if k.begins_with("weapon") else "Armors")[int(k.get_slice(":", 1))]
		check("12.%s" % k, XQuality.grade(it) == XQuality.grade(ref) and str(it.meta.ici) == str(ref.meta.ici) and str(it.meta.dh) == str(ref.meta.dh) and int(it.meta.req_level) == int(raw.meta.req_level) and int(raw.meta.quality) != 8 and XTianqiAffixRoll.quality_key(it) == XTianqiAffixRoll.quality_key(ref), [it.meta, raw.meta])
	check("12.crown_text", str(XDB.rec("Armors", 3774).description).contains("三眼神将") and lines("armor:3774").size() > 1, XDB.rec("Armors", 3774).description)
	# 图鉴、掉落池、自动卖读的都是 XDB.rec：池里的件品质也跟着
	check("12.pool", UP.filter(func(k): return pool.has(k)).size() > 0, UP.filter(func(k): return not pool.has(k)))
	print("POOL_UP=", UP.filter(func(k): return pool.has(k)).size())


func _elements() -> void:
	for k in ELEM:
		var amp: Dictionary = XHelpCard.gear_note_views(gear(k)).get("yep", {}).get("elementAmplify", {})
		var got := amp.keys().filter(func(e): return float(amp[e]) != 0.0).map(func(e): return int(e))
		got.sort()
		check("elem.%s" % k, got == ELEM[k], got)
	check("elem.pen", str(gear("armor:3786").note).contains("DepassiveHarmRe07") and str(gear("armor:3940").note).contains("DepassiveHarmRe03") and str(gear("armor:2938").note).contains("DepassiveHarmRe05"))
	# 卡面写的元素百分比＝实际；条件生效的（目标标记、限时状态、符石、套装）不是常驻增幅，不算
	var re := RegEx.create_from_string("(物理|火焰|寒冰|冰霜|大地|雷电|自然|奥术|神圣|黑暗|所有元素|所有|全|治疗)(?:伤害|伤|效果) ?[+＋](\\d+)%")
	var bad := []
	var n := 0
	for sec in ["Weapons", "Armors"]:
		var t: Array = XDB.table(sec)
		for id in range(1, t.size()):
			if t[id] == null or str(t[id].get("name", "")) == "" or XTianqiAbyss.dead(sec, id) or (sec == "Armors" and XTianqiGear.deleted_armor(id)):
				continue
			var k := "%s:%d" % ["weapon" if sec == "Weapons" else "armor", id]
			if gear(k).is_empty():
				continue
			var amp: Dictionary = XHelpCard.gear_note_views(gear(k)).get("yep", {}).get("elementAmplify", {})
			for l in lines(k):
				if l.contains("套装") or l.contains("回合") or l.contains("符石") or l.contains("光环") or l.contains("％") or l.contains("～") or l.contains("持续"):
					continue
				for m in re.search_all(l):
					var e := str(NAMES[m.get_string(1)])
					if amp.has(e):
						n += 1
						if roundi(float(amp[e]) * 100.0) != int(m.get_string(2)):
							bad.append([k, l, amp[e]])
	check("elem.card_percent", bad.is_empty() and n > 500, [n, bad])


static func amp_of(it: Dictionary) -> Dictionary:
	var amp: Dictionary = XHelpCard.gear_note_views(it).get("yep", {}).get("elementAmplify", {})
	var out := {}
	for e in amp:
		if absf(float(amp[e])) > 1e-9:
			out[int(e)] = roundi(float(amp[e]) * 100.0)
	return out


func _t936(s: XState) -> void:
	var a: XActor = s.actor(int(s.party[0]))
	for k in T936_ADD:
		var want := {}
		for e in T936_ADD[k][0]:
			want[e] = T936_ADD[k][1]
		var got := amp_of(gear(k))
		check("t936.amp.%s" % k, got.size() == want.size() and want.keys().all(func(e): return got.get(e) == want[e]), [got, want])
		check("t936.card.%s" % k, lines(k).any(func(l): return l.contains("+%d%%" % T936_ADD[k][1]) and l.contains("伤")), lines(k))
		check("t936.no_flat.%s" % k, (gear(k).get("yep", {}).get("elementAmplifyN", {}) as Dictionary).is_empty(), gear(k).get("yep"))
		# 真穿上，人身上这一系的增幅就多这么多
		wear(a, [])
		var was := {}
		for e in want:
			was[e] = XDamage.own_bonus(a, e)
		wear(a, [k])
		for e in want:
			check("t936.worn.%s.%d" % [k, e], absf(XDamage.own_bonus(a, e) - was[e] - want[e] / 100.0) < 1e-6, [was[e], XDamage.own_bonus(a, e)])
	var pat := RegEx.create_from_string("(物理|火焰|寒冰|大地|雷电|黑暗|神圣|元素|全|火)(?:伤害|伤)+[+＋]")
	for k in T936_CUT:
		check("t936.cut.%s" % k, amp_of(gear(k)).is_empty() and lines(k).size() >= 1 and not lines(k).any(func(l): return pat.search(l) != null) and not lines(k).any(func(l): return l.strip_edges() in ["", "\\c[1]", "\\c[1]特效:"]), lines(k))
	for k in T936_SAY:
		check("t936.say.%s" % k, lines(k).count(T936_SAY[k]) == 1, lines(k))
	check("t936.4014_phys", amp_of(gear("armor:4014")).get(1) == 2 and amp_of(gear("weapon:1833")).get(1) == 12 and amp_of(gear("weapon:1833")).get(2) == 28 and lines("weapon:1833").any(func(l): return l.contains("特效：所有元素伤害 +28%，物理伤害 +12%")), [amp_of(gear("armor:4014")), amp_of(gear("weapon:1833"))])
	# 流光和星煌各用各的号
	check("t936.state_ids", str(XDB.rec("States", 10890).name) == "流光" and str(XDB.rec("States", 10882).name) == "魔法领域", [XDB.rec("States", 10890).get("name"), XDB.rec("States", 10882).get("name")])


func _xiyou() -> void:
	var s := XState.new_game_blank()
	XState.current = s
	XTextFix.sync_mode()
	check("xiyou.mode", not XTianqi.active(s))
	var diff := []
	for sec in [["Armors", "armors"], ["Weapons", "weapons"]]:
		var raw: Array = XDB.table(sec[0])
		for id in XTianqiAbyss.data()[sec[1]]:
			if str(id) != "127" and not is_same(XDB.rec(sec[0], int(id)), raw[int(id)]):  # 127 见下
				diff.append([sec[0], id])
	var sk: Array = XDB.table("Skills")
	for r in HITS:
		if not is_same(XDB.rec("Skills", r[1]), sk[r[1]]):
			diff.append(["Skills", r[1]])
	check("xiyou.same_records", diff.is_empty(), diff)
	# 同种子两把：八倍镜＋教爷、奥法之链各打一次，开着启封表和拿掉表结果一样
	var a: XActor = s.actor(int(s.party[0]) if not s.party.is_empty() else 1)
	var runs := []
	for drop in [false, true]:
		var keep: Dictionary = XTianqiAbyss._data
		if drop:
			XTianqiAbyss._data = {"version": 1}
			XTianqiAbyss._recs.clear()
		wear(a, ["weapon:1684", "armor:4141", "armor:3786"])
		var raw_view: Dictionary = XHelpCard.gear_note_views(gear("armor:3786"))
		runs.append([a.param(0), a.param(2), a.param(6), a.xparam(2), str(raw_view.note), JSON.stringify(raw_view.get("yep", {}))])
		XTianqiAbyss._data = keep
	check("xiyou.same_worn", runs[0] == runs[1], runs)
	# 西游档零变动：GEAR_SEG_NO_TP 对西游档不生效，T960 6 招戴装时追加段照原版多回 TP，且开／关开关结果一致
	var xs_tp := XState.new_game_blank()
	xs_tp.add_actor(1)
	XState.current = xs_tp
	XTextFix.sync_mode()
	var xa: XActor = xs_tp.actor(1)
	xa.change_level(70)
	var xy_tp_bad := []
	for xc in [
		[448, [], ["armor:491"]],
		[449, [], ["weapon:673"]],
		[794, [], ["weapon:1024"]],
		[944, ["weapon:1089"], ["weapon:1089", "weapon:1024"]],
		[1108, [], ["weapon:673"]],
		[321, [], ["weapon:673"]],
	]:
		wear(xa, xc[1])
		var x0 := _tp_gain_exact(xs_tp, xa, int(xc[0]), 2)
		wear(xa, xc[2])
		XActionSequence.GEAR_SEG_NO_TP = true
		var x_on := _tp_gain_exact(xs_tp, xa, int(xc[0]), 2)
		XActionSequence.GEAR_SEG_NO_TP = false
		var x_off := _tp_gain_exact(xs_tp, xa, int(xc[0]), 2)
		XActionSequence.GEAR_SEG_NO_TP = true
		if not (is_equal_approx(x_on, x_off) and x_on > x0):
			xy_tp_bad.append([xc[0], x0, x_on, x_off])
	XState.current = s
	XTextFix.sync_mode()
	check("xiyou.gear_seg_tp_unchanged", xy_tp_bad.is_empty(), xy_tp_bad)
	# T936：补了能力、删了字的件在西游档原样；同种子三场，开着启封的表和拿掉表逐下一样
	var same := []
	for k in T936_ADD.keys() + T936_CUT + T936_SAY.keys():
		var sec := "Weapons" if str(k).begins_with("weapon") else "Armors"
		if k != "armor:127" and not is_same(XDB.rec(sec, int(str(k).get_slice(":", 1))), XDB.table(sec)[int(str(k).get_slice(":", 1))]):
			same.append(k)  # 127 在西游档本来就换成利姆露重做的副本（T708），不看启封的表
	check("xiyou.t936_records", same.is_empty(), same)
	var rimuru := XDB.rec("Armors", 127)
	check("xiyou.t936_127", str(rimuru.note).contains("特效：全伤") or XRimuru.touches("Armors", 127), rimuru.get("note"))
	for f in [[213, "0000000000009361", ["weapon:1077", "armor:328", "armor:3607", "armor:4079"]], [100, "0000000000009362", ["weapon:1521", "armor:1845", "armor:1846", "armor:7997"]],
			[584, "0000000000009363", ["weapon:1833", "armor:2939", "armor:2318", "armor:4014"]]]:
		var got := []
		for drop in [false, true, false]:
			var keep: Dictionary = XTianqiAbyss._data
			var amp: Dictionary = XTianqiGear.elem_amp_table()
			if drop:
				XTianqiAbyss._data = {"version": 1}
				XTianqiGear._elem_amp_table = {"version": 2}
			XTianqiAbyss._recs.clear()
			XTianqiGear._elem_amp_views.clear()
			got.append(_xiyou_fight(f))
			XTianqiAbyss._data = keep
			XTianqiGear._elem_amp_table = amp
		for j in [1, 2]:
			for i in got[0].size():
				if i >= got[j].size() or got[0][i] != got[j][i]:
					print("DIFF ", f[0], " 第 ", j, " 遍 ", i, " ", got[0].slice(maxi(0, i - 2), i + 2), " / ", got[j].slice(maxi(0, i - 2), i + 2))
					break
		check("xiyou.t936_fight.%d" % f[0], got[0].size() > 10 and got[0] == got[1] and got[0] == got[2], [got[0].size(), got[1].size(), got[0].slice(0, 4), got[1].slice(0, 4)])


## 每遍开一个新存档：普攻的熟练会一遍遍累积，用同一个存档比不出来
func _xiyou_fight(f: Array) -> Array:
	var s := XState.new_game_blank()
	XState.current = s
	XTextFix.sync_mode()
	s.add_actor(1)
	var a: XActor = s.actor(1)
	a.change_level(75)
	wear(a, f[2])
	a.recover_all()
	var out := []
	var lg := XBattleLogic.new()
	lg.setup(f[0], s, XBattleRandom.create(f[1]))
	for i in 12:
		for e in lg.enemies.filter(func(x): return not x.hidden):
			a.hp = a.mhp
			e.hp = e.mhp
			for r in lg.act(a, XDB.rec("Skills", 1), e) + lg.act(e, XDB.rec("Skills", 1), a):
				if r is Dictionary:
					out.append([r.get("type"), r.get("hp", 0), r.get("critical", false)])
	out.append([a.param(0), a.param(2), a.param(4), a.xparam(2)])
	lg.end_battle(1)
	return out
