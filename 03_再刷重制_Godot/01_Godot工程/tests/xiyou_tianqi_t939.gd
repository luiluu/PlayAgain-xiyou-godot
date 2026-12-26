extends Node
## T939（D536）：装备等来源的技能增伤，启封按凡技／玄技／天技算（原表标签 A→凡、B→玄、C→天），不看技能的 A／B／C 标签。
## 1 取值：各档命中、普攻不吃；2 总账封顶同口径；3 再放号跟放它的招；4 估伤和实战一致；5 卡面、搜索、符文书叫法；6 开关和西游档。
const Kit := preload("res://tests/lib/tq_save_kit.gd")

## [角色, 招, 原表标签, 档次]：标签和档次故意挑对不上的
const CASES := [
	[1, 311, "A", "fanji"], [1, 502, "", "xuanji"], [1, 4750, "C", "tianji"], [2, 504, "A", "xuanji"],
	[7, 3518, "B", "tianji"], [73, 5121, "C", "fanji"], [69, 957, "B", "xuanji"], [32, 5430, "A", "tianji"],
]
const LETTER := {"fanji": "A", "xuanji": "B", "tianji": "C", "basic": ""}
## [件, 启封卡面里要有的字, 不许有的字]
const CARDS := [
	["weapon:145", "技能伤害 +40%", "1-45"], ["weapon:467", "凡技伤害 +10%", "1-30"], ["weapon:1431", "天技伤害 +30%", "三阶"],
	["weapon:1432", "玄技、天技伤害 +30%", "40-45"], ["weapon:1573", "天技伤害 +25%", "45级"], ["weapon:1223", "大师(技能伤害 +50%，无视", "40-45"],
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
	var s := Kit.new_game()
	_values(s)
	_ledger(s)
	_follow(s)
	_battle(s)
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
	lg.end_battle(1)
	# 每个再放号自己都没有档次，放它的招都有
	var bad := []
	var from: Dictionary = XTianqiSkillCategory._ensure().follow_of
	for k in from:
		if from[k].is_empty() or from[k].any(func(p): return XDB.rec("Skills", int(p)).is_empty()):
			bad.append(k)
	check("3.table", from.size() > 50 and bad.is_empty(), bad)


func _logic(s: XState, a: XActor, floor: int) -> XBattleLogic:
	for i in 5:
		s.set_battle_slot(i, a.actor_id if i == 0 else 0)
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[floor]), s, XBattleRandom.create("0000000000000939"))
	a.recover_all()
	a.tp = 100
	a.cooldowns.clear()
	return lg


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
	for c in [["weapon:467", "凡技伤害"], ["weapon:1573", "天技伤害"], ["weapon:1432", "玄技、天技伤害"], ["armor:2523", "技能伤害"]]:
		var row := XTianqiGearCard.stat_rows(XTianqiGearCard.stats(rec_of(c[0])).cap).filter(func(x): return JSON.stringify(x).contains("技"))
		check("5.gear_card.%s" % c[0], row.size() == 1 and JSON.stringify(row).contains("\"" + c[1] + " +"), row)
	# 全表扫一遍：启封卡面不剩旧说法
	var old := RegEx.create_from_string("(30|40|45)\\s*级?(及|、|和)?(三阶)?(独特)?技能?伤|三阶技能")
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
