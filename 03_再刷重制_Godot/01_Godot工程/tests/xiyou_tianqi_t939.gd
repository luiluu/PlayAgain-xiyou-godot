extends Node
## T939（D536）：装备等来源的技能增伤，启封按凡技／玄技／天技算（原表标签 A→凡、B→玄、C→天），不看技能的 A／B／C 标签。
## 1 取值：各档命中、普攻不吃；2 总账封顶同口径；3 再放号跟放它的招；4 估伤和实战一致；5 卡面、搜索、符文书叫法；6 开关和西游档。
const Kit := preload("res://tests/lib/tq_save_kit.gd")

## [角色, 招, 原表标签, 档次]：标签和档次故意挑对不上的
const CASES := [
	[1, 311, "A", "fanji"], [1, 502, "", "xuanji"], [1, 4750, "C", "tianji"], [2, 504, "A", "xuanji"],
	[7, 3518, "B", "tianji"], [73, 5121, "C", "fanji"], [69, 957, "B", "xuanji"], [32, 5430, "A", "tianji"],
]
const ORB_SEED := 939
const LETTER := {"fanji": "A", "xuanji": "B", "tianji": "C", "basic": ""}
## [件, 启封卡面里要有的字, 不许有的字]
const CARDS := [
	["weapon:145", "技能伤害 +40%", "1-45"], ["weapon:467", "凡技伤害 +10%", "1-30"], ["weapon:1431", "玄技、天技伤害 +30%", "三阶"],
	["weapon:1432", "玄技、天技伤害 +30%", "40-45"], ["weapon:1573", "玄技、天技伤害 +25%", "45级"], ["weapon:1223", "大师(技能伤害 +50%，无视", "40-45"],
	["armor:1875", "凡技伤害 +20%，玄技、天技伤害 +15%", "三阶"], ["armor:1874", "玄技、天技伤害 +25%", "40-45"],
	["skill:1795", "凡技、玄技伤害 +10%", "1～30"], ["skill:2669", "玄技、天技伤害 +12%", "40～45"], ["skill:4655", "玄技伤害 +8%", "40～45"],
	["skill:2404", "技能伤害 +20%", "1-45"], ["item:431", "凡技伤害 +10%", "1-30"], ["item:435", "玄技伤害 +10%", "40级"],
]
var results: Array = []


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
	var kit := Kit.new("xiyou_tianqi_t939")
	var s := Kit.new_game("jianxian", "war", ORB_SEED)  # 守层者的元素免疫跟着这个种子走，不钉住会偶尔免疫自然系、比不出倍率
	_values(s)
	_ledger(s)
	_follow(s)
	_battle(s)
	_derived(s)
	_as_fanji(s)
	_only_gear(s)
	_abyss(s)
	_text()
	_xiyou()
	XTianqiTierDvup.ENABLED = true
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


static func label_of(sid: int) -> String:
	var p = JSON.parse_string(str(XDB.rec("Skills", sid).get("meta", {}).get("SkillTypes", "[]")))
	return "".join(PackedStringArray(p.map(func(x): return str(x)))) if p is Array else ""


func _actor(s: XState, id: int, sid := 0) -> XActor:
	if s.actor(id) == null or not s.party.has(id):
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	var a: XActor = s.actor(id)
	a.change_level_mv(99)
	if sid > 0:
		a.learn_skill(sid)
	return a


## 只穿一件带这几个标签的空白兵器：{"A": 40}
func _wear(a: XActor, tags: Dictionary) -> void:
	a.keep_unequippable = true
	for i in a.equips.size():
		a.equips[i] = null
	var note := ""
	for l in tags:
		note += "<SkillTypesDvup%s: %d%%>\n" % [l, int(tags[l])]
	a.equips[0] = {"kind": "weapon", "base": 1, "etypeId": 1, "name": "测试兵器", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "wtypeId": 1, "note": note}
	a.param_mark_dirty()
	a.refresh_passive()


## 这一下全伤池的值（1.0＝没加成）
func _pool(a: XActor, sid: int) -> float:
	var e := XEnemy.new().setup(1, 3, 100.0)
	return float(XDamage.calculate(XDB.rec("Skills", sid), a, e, {"critical": false, "variance": false}).breakdown.row.normal)


## 戴 A 10、B 20、C 40 比什么都不戴多的数，反推吃到哪几档
func _gain(a: XActor, sid: int, tags := {"A": 1, "B": 2, "C": 4}) -> int:
	_wear(a, {})
	var base := _pool(a, sid)
	_wear(a, tags)
	return roundi((_pool(a, sid) - base) * 100.0)


func _values(s: XState) -> void:
	var worth := {"": 0, "A": 1, "B": 2, "C": 4}
	for c in CASES:
		var a := _actor(s, c[0], c[1])
		var tag := "1.%d.%d" % [c[0], c[1]]
		check(tag + ".fixture", label_of(c[1]) == c[2] and XTianqiSkillCategory.tier_of(a, c[1]) == c[3], [label_of(c[1]), XTianqiSkillCategory.tier_of(a, c[1])])
		XTianqiTierDvup.ENABLED = true
		check(tag + ".by_tier", _gain(a, c[1]) == worth[LETTER[c[3]]], _gain(a, c[1]))
		XTianqiTierDvup.ENABLED = false
		check(tag + ".off_by_label", _gain(a, c[1]) == worth[c[2]], _gain(a, c[1]))
		XTianqiTierDvup.ENABLED = true
	# 普攻：带 A 标签的 2864 只在当普攻用时不吃
	var liu := _actor(s, 13)
	check("1.basic.fixture", label_of(2864) == "A" and XTianqiSkillCategory.tier_of(liu, 2864) == "basic", XTianqiSkillCategory.tier_of(liu, 2864))
	check("1.basic.none", _gain(liu, 2864) == 0 and _gain(liu, 1) == 0, [_gain(liu, 2864), _gain(liu, 1)])
	# 道具和技能共用编号，不能按同号技能的档次
	var one := _actor(s, 1, 311)
	check("1.item_not_skill", XTianqiTierDvup.types_of(one, {"id": 311, "itypeId": 1, "meta": {}}).is_empty() and XTianqiTierDvup.types_of(one, {"id": 311, "meta": {}}) == ["A"])


## 装备线的技能增伤有顶：戴 60 点，凡技扣到顶，普攻一点不扣（按旧标签扣就会多扣）
func _ledger(s: XState) -> void:
	var cap := XTianqiLedger.split_cap_line("equip", "skill_pct")
	check("2.cap.fixture", cap > 0.0 and cap < 0.6 and XTianqiLedger.split_caps_on(), cap)
	var a := _actor(s, 73, 5121)
	check("2.cap.fanji", _gain(a, 5121, {"A": 60}) == roundi(cap * 100.0), _gain(a, 5121, {"A": 60}))
	check("2.cap.not_c", _gain(a, 5121, {"C": 60}) == 0, _gain(a, 5121, {"C": 60}))
	var b := _actor(s, 1, 502)
	check("2.cap.no_label", _gain(b, 502, {"B": 60}) == roundi(cap * 100.0), _gain(b, 502, {"B": 60}))
	check("2.cap.basic", _gain(_actor(s, 13), 2864, {"A": 60, "B": 60, "C": 60}) == 0, _gain(_actor(s, 13), 2864, {"A": 60}))


## 公共事件放的另一个号：按放它的那一招
func _follow(s: XState) -> void:
	var a := _actor(s, 67, 2386)
	check("3.2388", XTianqiSkillCategory.tier_of(a, 2388) == "" and XTianqiSkillCategory.tier_of(a, 2386) == "xuanji" and XTianqiTierDvup.types_of(a, XDB.rec("Skills", 2388)) == ["B"], XTianqiTierDvup.types_of(a, XDB.rec("Skills", 2388)))
	check("3.2388.damage", _gain(a, 2388) == 2, _gain(a, 2388))
	var m := _actor(s, 99, 282)
	var got := []
	for p in [282, 288, 0]:
		m.set_meta(XTianqiTierDvup.LAST_META, p)
		got.append(XTianqiTierDvup.types_of(m, XDB.rec("Skills", 289)))
	check("3.289.last_skill", got == [["B"], [], ["B"]], got)
	# 主动出手会记下是哪一招；普攻记成换过的那个号
	var lg := _logic(s, m, 28)
	lg.act(m, XDB.rec("Skills", 282), lg.enemies[0])
	var noted := [int(m.get_meta(XTianqiTierDvup.LAST_META, 0))]
	lg.act(m, XDB.rec("Skills", 1), lg.enemies[0])
	noted.append(int(m.get_meta(XTianqiTierDvup.LAST_META, 0)))
	check("3.act_notes", noted == [282, m.attack_skill_id()], [noted, m.attack_skill_id()])
	# 换招之后才记：烙印发作的哑火换成普攻，不能还记着上一招；放弃行动记成普攻
	for c in [XTianqiBrand._cmd("misfire"), null]:
		m.set_meta(XTianqiTierDvup.LAST_META, 282)
		lg.act(m, c, lg.enemies[0])
		check("3.act_swapped.%s" % (c != null), int(m.get_meta(XTianqiTierDvup.LAST_META, 0)) == m.attack_skill_id(), m.get_meta(XTianqiTierDvup.LAST_META, 0))
	lg.end_battle(1)
	# 每个再放号自己都没有档次，放它的招都有
	var bad := []
	var from: Dictionary = XTianqiSkillCategory._ensure().follow_of
	for k in from:
		if from[k].is_empty() or from[k].any(func(p): return XDB.rec("Skills", int(p)).is_empty()):
			bad.append(k)
	check("3.table", from.size() > 50 and bad.is_empty(), bad)


## 记下每次结算时：招号、记着的上一招、吃哪几档
class Spy extends XBattleLogic:
	var seen := []

	func _apply_core(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
		if u is XActor:
			seen.append([int(skill.get("id", 0)), int(u.get_meta(XTianqiTierDvup.LAST_META, 0)), XTianqiTierDvup.types_of(u, skill)])
		return super(u, skill, t)

	func of(sid: int) -> Array:
		var out := []
		for x in seen:
			if x[0] == sid and not out.has(x[2]):
				out.append(x[2])
		return out


func _logic(s: XState, a: XActor, floor: int, lg: XBattleLogic = null) -> XBattleLogic:
	for i in 5:
		s.set_battle_slot(i, a.actor_id if i == 0 else 0)
	if lg == null:
		lg = XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[floor]), s, XBattleRandom.create("0000000000000939"))
	a.recover_all()
	a.tp = 100
	a.cooldowns.clear()
	return lg


## 反击、内部隐藏招（芙空、咩咩子）：按带出它的那一招
func _derived(s: XState) -> void:
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}  # 两人还没开放，不解锁入不了队、打不了人
	var m := _actor(s, 99, 282)
	m.set_meta(XTianqiTierDvup.LAST_META, 282)
	var spy: Spy = _logic(s, m, 28, Spy.new())
	m.set_meta(XTianqiTierDvup.LAST_META, 282)
	spy._counter_attack(spy.enemies[0], m)
	check("7.counter_isolated", not spy.seen.is_empty() and spy.seen[0][1] == m.attack_skill_id() and int(m.get_meta(XTianqiTierDvup.LAST_META)) == 282, [spy.seen, m.get_meta(XTianqiTierDvup.LAST_META)])
	spy.end_battle(1)
	# 号 → [[刚出手的招, 吃哪档]…]；刚出手的不在名单里＝持续伤害、反击，认固定来源
	var want := {
		11551: [[11508, "A"], [11507, ""], [11510, "B"], [11511, "C"]], 11552: [[11508, "A"]], 11553: [[11511, "C"], [11507, "C"]], 11559: [[0, "A"], [11510, "A"]],
		11560: [[0, "B"], [11531, ""], [11534, "C"], [11540, ""], [11543, "C"], [11544, "B"]], 11561: [[0, "B"], [11543, "B"]], 11562: [[11541, "B"], [11543, "C"]],
		11570: [[11519, "B"]], 11571: [[0, "B"], [11523, "B"]], 11572: [[11520, "B"]], 11573: [[11523, "C"]],
	}
	var bad := []
	for sid in want:
		var a := _actor(s, 182 if sid in [11560, 11561, 11562] else 181)
		for c in want[sid]:
			a.set_meta(XTianqiTierDvup.LAST_META, c[0])
			var got := XTianqiTierDvup.types_of(a, XDB.rec("Skills", sid))
			if got != ([c[1]] if c[1] != "" else []):
				bad.append([sid, c, got, XTianqiSkillCategory.tier_of(a, c[0])])
	check("7.hidden_table", bad.is_empty(), bad)
	# 实战：连斩剥落的飞刺按玄技、冲撞的引爆按玄技、砸地的溅射按普攻；挨打时的剥落反击、追击不跟上一招
	var keep := XState.current
	s = Kit.new_game("lianyu", "war", ORB_SEED)  # 剑仙难度超强者上不了场
	var mm := s.actor(182)
	mm.change_level(60)
	XTianqiFukong.set_miemiezi_king(mm, true)
	s.party.clear()
	s.battle_slots.clear()
	XTianqi._joining = true
	s.add_actor(182)
	XTianqi._joining = false
	spy = Spy.new()
	spy.setup(2, s)
	spy.turn = 1
	var foe: XEnemy = spy.enemies.filter(func(e): return not e.hidden)[0]
	for e in spy.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
	var hits := []
	for sid in [XTianqiMiemiezi.MM_KING_SPIKE, XTianqiMiemiezi.MM_KING_SLASH, XTianqiMiemiezi.MM_KING_DIVE]:
		spy.seen.clear()
		mm.recover_all()
		mm.tp = 100
		mm.cooldowns.clear()
		spy.act(mm, XDB.rec("Skills", sid), foe)
		hits.append(spy.of(11562 if sid == XTianqiMiemiezi.MM_KING_DIVE else 11560))
	check("7.king_live", hits[1] == [["B"]] and hits[2] == [["C"]] and hits[0] in [[], [[]]], [hits, spy.seen])
	mm.set_meta(XTianqiTierDvup.LAST_META, XTianqiMiemiezi.MM_KING_DIVE)
	spy.seen.clear()
	XTianqiMiemiezi._pending.append({"user": mm, "target": foe, "kind": "counter"})
	XTianqiMiemiezi.flush(spy)
	check("7.king_counter", spy.of(11560) == [["B"]] and int(mm.get_meta(XTianqiTierDvup.LAST_META)) == XTianqiMiemiezi.MM_KING_DIVE, spy.seen)
	spy.end_battle(1)
	XTianqiPlaceholders.unlock_override = {}
	XState.current = keep


## 「普攻视为凡技」三件：装备的技能、凡技增伤都吃，玄技、天技的不吃；指虎、清净杖只认主动出手，无字印所有普攻
func _as_fanji(s: XState) -> void:
	var a := _actor(s, 1)
	var e := XEnemy.new().setup(1, 3, 100.0)
	for key in ["zhihu", "qingjingzhang", "wuzi"]:
		var gain := func(tags: Dictionary) -> int:
			var v := []
			for w in [{}, tags]:
				_wear(a, w)
				if key == "wuzi":
					a.equips[0]["qiyin"] = {"kind": "weapon", "seal": "mo", "key": "", "unique": ""}
				else:
					a.equips[1] = XTianqiBreaker.make(key, "seal", s, func(): return 0.5)
					XTianqiAffixRoll.set_affixes(a.equips[1], [])
				a.param_mark_dirty()
				a.refresh_passive()
				a.read_touch()
				v.append(float(XDamage.calculate(a.attack_skill(), a, e, {"critical": false, "variance": false}).breakdown.row.normal))
			return roundi((v[1] - v[0]) * 100.0)
		check("8.%s.fanji" % key, gain.call({"A": 5}) == 5 and gain.call({"A": 5, "B": 5, "C": 5}) == 5, [gain.call({"A": 5}), gain.call({"A": 5, "B": 5, "C": 5})])
		check("8.%s.not_others" % key, gain.call({"B": 5}) == 0 and gain.call({"C": 5}) == 0, [gain.call({"B": 5}), gain.call({"C": 5})])
		_wear(a, {"A": 5})
		check("8.%s.off_again" % key, _pool(a, a.attack_skill_id()) > 0.0 and _gain(a, a.attack_skill_id(), {"A": 5}) == 0)
	# 实战里反击：指虎不吃，无字印吃
	for key in ["zhihu", "wuzi"]:
		_wear(a, {"A": 5})
		if key == "wuzi":
			a.equips[0]["qiyin"] = {"kind": "weapon", "seal": "mo", "key": "", "unique": ""}
		else:
			a.equips[1] = XTianqiBreaker.make(key, "seal", s, func(): return 0.5)
		a.param_mark_dirty()
		a.refresh_passive()
		var spy: Spy = _logic(s, a, 28, Spy.new())
		var foe: XEnemy = spy.enemies.filter(func(e): return not e.hidden)[0]
		XTianqiBreaker.act_begin(spy, foe, foe.attack_skill())
		spy._counter_attack(foe, a)
		XTianqiBreaker.act_end(spy)
		spy.act(a, a.attack_skill(), foe)
		var got := spy.seen.map(func(x): return x[2])
		check("8.%s.counter" % key, got.size() >= 2 and got[0] == (["A"] if key == "wuzi" else []) and got[1] == ["A"], got)
		spy.end_battle(1)
	_wear(a, {})


## 只加天技的 39 件玄技、天技都给（D538，skill_categories.json 的 dvup.only_gear＝BC）；换回 C 就只给天技，取值和文字一起变，别的件不动
func _only_gear(s: XState) -> void:
	var map: Dictionary = XTianqiSkillCategory._ensure().dvup.only_gear
	check("9.now", map == {"C": "BC"}, map)
	var a := _actor(s, 1, 502)
	_actor(s, 1, 4750)
	for to in ["C", "BC"]:
		map["C"] = to
		XActor._note_scan_memo.clear()
		var wide: bool = to == "BC"
		check("9.%s.value" % to, _gain(a, 4750, {"C": 5}) == 5 and _gain(a, 502, {"C": 5}) == (5 if wide else 0) and _gain(a, 502, {"A": 5, "B": 5, "C": 5}) == 5 and _gain(a, 502, {"B": 5, "C": 5}) == 5, _gain(a, 502, {"C": 5}))
		check("9.%s.cap" % to, _gain(a, 502, {"C": 60}) == (roundi(XTianqiLedger.split_cap_line("equip", "skill_pct") * 100.0) if wide else 0), _gain(a, 502, {"C": 60}))
		var says := "玄技、天技伤害" if wide else "天技伤害"
		check("9.%s.card" % to, card("weapon:1431").contains("\n" + says + " +30%") or card("weapon:1431").begins_with(says) or (card("weapon:1431").contains(says) and (wide or not card("weapon:1431").contains("玄技"))), card("weapon:1431"))
		check("9.%s.others" % to, card("weapon:145").contains("技能伤害 +40%") and card("weapon:467").contains("凡技伤害 +10%"))
		var row := XTianqiGearCard.stat_rows(XTianqiGearCard.stats(rec_of("weapon:1573")).cap).filter(func(x): return JSON.stringify(x).contains("技"))
		check("9.%s.gear_card" % to, row.size() == 1 and JSON.stringify(row).contains("\"" + says + " +"), row)
	map["C"] = "BC"
	XActor._note_scan_memo.clear()


## 深渊武器 28 把（26、28 层，dev.1108）：技能伤害那项凡、玄、天各给一样多，普攻不吃；没写的一档都不给；卡面没有旧说法
func _abyss(s: XState) -> void:
	var a := _actor(s, 1, 311)
	for sid in [502, 4750]:
		a.learn_skill(sid)
	var bad := []
	var with := 0
	for id in XTianqiAbyssWeapons.ids():
		var w := XTianqiAbyssWeapons.row(int(id))
		var pct := int(w.get("skill_pct", 0))
		with += int(pct > 0)
		_wear(a, {})
		var it := XGear.create("weapon", int(id), s)
		var v: Dictionary = a.passive_cache().get("skillTypeDvup", {}).duplicate()
		a.equips[0] = it
		a.param_mark_dirty()
		a.refresh_passive()
		a.read_touch()
		var now: Dictionary = a.passive_cache().get("skillTypeDvup", {})
		var up := []
		for sid in [311, 502, 4750, a.attack_skill_id()]:
			var sum := 0.0
			for l in XTianqiTierDvup.types_of(a, XDB.rec("Skills", sid)):
				sum += float(now.get(l, 0.0)) - float(v.get(l, 0.0))
			up.append(roundi(sum * 100.0))
		var t := card("weapon:%d" % int(id))
		if up != [pct, pct, pct, 0] or t.contains("级技能") or t.contains("三阶") or (pct > 0) != t.contains("技能伤害 +%d%%" % pct):
			bad.append([id, w.get("name"), pct, up, t.left(200)])
	check("10.abyss", XTianqiAbyssWeapons.ids().size() == 28 and with >= 10 and bad.is_empty(), [XTianqiAbyssWeapons.ids().size(), with, bad])
	_wear(a, {})


## 同种子打两次，戴和不戴的实打比值＝估伤比值
func _battle(s: XState) -> void:
	for c in [[73, 5121, {"A": 10}, true], [73, 5121, {"C": 10}, false], [2, 504, {"B": 10}, true], [2, 504, {"A": 10}, false]]:
		var a := _actor(s, c[0], c[1])
		var sk: Dictionary = XDB.rec("Skills", c[1]).duplicate(true)
		sk.damage.variance = 0  # 浮动每场各掷各的，去掉才比得出倍率
		if a.param(2) < 1e6:  # 伤害垫大，取整误差才不碍比值
			a.add_param(2, 1e6)
			a.add_param(4, 1e6)
		var real := []
		var est := []
		for w in [{}, c[2]]:
			_wear(a, w)
			var lg := _logic(s, a, 28)
			var t: XEnemy = lg.enemies.filter(func(e): return not e.hidden)[0]
			t.hp = t.mhp
			est.append(XDamage.preview_hit(sk, a, t, {"critical": false}))
			var sum := 0.0
			for r in lg.act(a, sk, t):
				if r is Dictionary and r.get("type") == "hit" and int((r.get("skill", {}) as Dictionary).get("id", 0)) == c[1]:
					sum += float(r.hp)
			real.append(sum)
			lg.end_battle(1)
		var tag := "4.%d.%s" % [c[1], "".join(c[2].keys())]
		var re := float(real[1]) / maxf(1.0, float(real[0]))
		var ee := float(est[1]) / maxf(1.0, float(est[0]))
		check(tag + ".same_ratio", real[0] > 0.0 and absf(re - ee) < 0.002, [real, est, re, ee])
		check(tag + ".hit_or_not", (re > 1.01) == c[3], [real, re])


static func rec_of(k: String) -> Dictionary:
	var kind := k.get_slice(":", 0)
	var id := int(k.get_slice(":", 1))
	return XGear.template(kind, id) if kind in ["weapon", "armor"] else XDB.rec("Skills" if kind == "skill" else "Items", id)


static func card(k: String) -> String:
	var r := rec_of(k)
	if k.get_slice(":", 0) in ["weapon", "armor"]:
		r = XHelpCard.gear_note_views(r)
	return "\n".join(PackedStringArray(XHelpCard.content(r, k.get_slice(":", 0), false, 4000.0).map(func(x): return XHelpCard.plain(str(x[0])))))


func _text() -> void:
	for c in CARDS:
		var t := card(c[0])
		check("5.%s" % c[0], t.contains(c[1]) and not t.contains(c[2]), t)
	XTianqiTierDvup.ENABLED = false
	check("5.off_original", card("weapon:145").contains("1-45技能伤+40%"), card("weapon:145"))
	XTianqiTierDvup.ENABLED = true
	var line := func(t: String, note := "") -> String: return XTianqiTierDvup.line(t, note)
	check("5.label", ["A", "B", "C", "AB", "BC", "ABC"].map(func(x): return XTianqiTierDvup.label(x)) == ["凡技伤害", "玄技伤害", "天技伤害", "凡技、玄技伤害", "玄技、天技伤害", "技能伤害"])
	# 卡面和标签对不上时以标签为准；套装行说的是整套，不看这一件的标签
	check("5.tag_wins", line.call("40级技能伤害+20%", "<SkillTypesDvupA: 20%>") == "凡技伤害 +20%", line.call("40级技能伤害+20%", "<SkillTypesDvupA: 20%>"))
	check("5.suit_literal", line.call("套装(2)：1-45级技能伤害+20%", "<SkillTypesDvupA: 5%>") == "套装(2)：技能伤害 +20%", line.call("套装(2)：1-45级技能伤害+20%", "<SkillTypesDvupA: 5%>"))
	# 「该技能视为 N 级技能」启封不再有意义；独特技能是自己那几招的加成，跟三档无关
	check("5.belongs", line.call("该技能视为45级技能") == "" and line.call("伤害+10%，该技能视为40级技能") == "伤害+10%", line.call("伤害+10%，该技能视为40级技能"))
	check("5.belongs_short", line.call("此技能视为45级") == "" and line.call("效果：伤害+10%，此技能视为40级") == "效果：伤害+10%" and not card("skill:3574").contains("视为") and not card("skill:3580").contains("视为"), card("skill:3574"))
	check("5.third_alone", line.call("三阶技能伤害+30%") == "天技伤害 +30%" and line.call("三阶技能+30%") == "天技伤害 +30%" and line.call("习得三阶技能") == "习得三阶技能", line.call("三阶技能伤害+30%"))
	check("5.unique", line.call("45级独特技能伤害+35%", "<SkillPass12: 35%>") == "独特技能伤害 +35%" and line.call("45级独特技能伤害+35%", "") == "", line.call("45级独特技能伤害+35%", "<SkillPass12: 35%>"))
	check("5.keep_other", line.call("需要等级45，技能冷却-1") == "需要等级45，技能冷却-1" and line.call("所有伤害+45%") == "所有伤害+45%", line.call("需要等级45，技能冷却-1"))
	# 别的出口：搜装备（换叫法后搜得到、缓存跟着开关走）
	var w := rec_of("weapon:467")
	var on_lines := "\n".join(PackedStringArray(XGearQuery.raw_lines(str(w.note)).map(func(x): return str(x))))
	check("5.query", on_lines.contains("凡技伤害 +10%") and not on_lines.contains("1-30"), on_lines)
	# 符文书、宝珠店、传送说明、特效吸取：各自拼字的出口
	var n431 := str(XDB.rec("Items", 431).note)
	check("5.exit.inlay_book", "\n".join(PackedStringArray(XInlayBook.pos_texts(n431))).contains("凡技伤害 +10%"), XInlayBook.pos_texts(n431))
	var shop = load("res://modes/xiyou/ui/orb_shop.gd").new()
	check("5.exit.orb_shop", "\n".join(PackedStringArray(shop.desc(431))).contains("凡技伤害 +10%"), shop.desc(431))
	shop.free()
	var tr: Array = load("res://modes/xiyou/ui/map_transfer.gd").fixed_traits(w)
	check("5.exit.map_transfer", "\n".join(PackedStringArray(tr)).contains("凡技伤害 +10%"), tr)
	var ab := XAffixAbsorb.label({"db": "Items", "id": 431})
	check("5.exit.affix_absorb", ab.contains("凡技伤害 +10%"), ab)
	# 装备卡新排版（T907）：固有加成那一格写封顶后的数，叫法同一套
	for c in [["weapon:467", "凡技伤害"], ["weapon:1573", "玄技、天技伤害"], ["weapon:1432", "玄技、天技伤害"], ["armor:2523", "技能伤害"]]:
		var row := XTianqiGearCard.stat_rows(XTianqiGearCard.stats(rec_of(c[0])).cap).filter(func(x): return JSON.stringify(x).contains("技"))
		check("5.gear_card.%s" % c[0], row.size() == 1 and JSON.stringify(row).contains("\"" + c[1] + " +"), row)
	# 全表扫一遍：启封卡面不剩旧说法
	var old := RegEx.create_from_string("(30|40|45)\\s*级?(及|、|和)?(三阶)?(独特)?技能?伤|三阶技能|视为\\s*(1\\s*[-～~]\\s*)?(30|40|45)")
	var left := []
	for tab in [["Weapons", "weapon"], ["Armors", "armor"], ["Skills", "skill"], ["Items", "item"]]:
		for i in range(1, XDB.table(tab[0]).size()):
			var r := XDB.rec(tab[0], i)
			var src := str(r.get("note", "")) + str(r.get("description", ""))
			if old.search(src) == null and not src.contains("三阶"):
				continue
			var k := "%s:%d" % [tab[1], i]
			var m := old.search(card(k))
			if m != null:
				left.append([k, m.get_string()])
	check("5.no_old_wording", left.is_empty(), left)


## 西游档：开关开着也照旧，取值、伤害、卡面都一样
func _xiyou() -> void:
	var s := XState.new_game_blank()
	XState.current = s
	XTextFix.sync_mode()
	check("6.fixture", not XTianqi.active(s))
	for c in CASES:
		if s.actor(c[0]) == null:
			s.add_actor(c[0])
		var a: XActor = s.actor(c[0])
		a.change_level(99)
		var got := []
		for sw in [true, false]:
			XTianqiTierDvup.ENABLED = sw
			got.append([_gain(a, c[1]), XTianqiTierDvup.types_of(a, XDB.rec("Skills", c[1]))])
		XTianqiTierDvup.ENABLED = true
		check("6.%d.%d" % [c[0], c[1]], got[0] == got[1] and got[0][0] == {"": 0, "A": 1, "B": 2, "C": 4}[c[2]], got)
	for c in CARDS:
		var t := card(c[0])
		XTianqiTierDvup.ENABLED = false
		check("6.card.%s" % c[0], t == card(c[0]) and not t.contains("凡技") and not t.contains("玄技") and not t.contains("天技"), t)
		XTianqiTierDvup.ENABLED = true
