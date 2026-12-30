extends Node
## T979 专项：启封的行动速度、攻击速度、战技回响／魔法回响、再施放。改名对不对、整库有没有旧词冒出来、攻击速度按封顶写、没生效的回响不写；西游档原样。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const B := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")
## 名字、形容词里原有的字，留着
const KEEP := ["轻盈敏捷"]
## 带伤害但不能回响的招（每场一次、冷却 99、改写表写了不回响）：卡上不写回响几率
const NO_ECHO := [5625, 5662, 5696, 5761, 6039, 7318, 8048, 10146, 10231, 10233, 10263, 10544, 10642]
var _pass := 0
var _total := 0


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, got = "") -> void:
	_total += 1
	_pass += 1 if ok else 0
	if not ok:
		print("  FAIL ", name, "  ", got)


func _run() -> void:
	TestEnv.isolate("xiyou_t979_words")
	XUiSkin.FORCE = true
	XState.current = XState.new_game(2, 1, [8, 9])
	for t in ["敏捷 +5%", "攻击次数+1", "你的魔法有5%的几率再次释放", "物攻＋50%", "最大法力+3%", "再释放 +5%"]:
		_check("west " + t, XStatText.show(t) == t and XStatText.new_words(t) == [t])
	var s := XTianqi.start_new_game(3, "zhengdao", [8, 1])
	XTianqi.take_pending()
	for id in [8, 1]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	XState.current = s
	_words()
	_corpus()
	_caps()
	_echo(s)
	_cards(s)
	XUiSkin.FORCE = false
	print("xiyou_t979_words %d/%d" % [_pass, _total])
	print("TEST_RESULT=" + JSON.stringify({"passed": _pass, "total": _total}))
	get_tree().quit.call_deferred(0 if _pass == _total else 1)


func _words() -> void:
	for p in [["敏捷 +5%", "行动速度 +5%"], ["速度 ＋1000", "行动速度 +1000"], ["淬元丹·敏捷", "淬元丹·行动速度"],
			["通体碧绿,虽是大剑却轻盈敏捷", "通体碧绿,虽是大剑却轻盈敏捷"], ["敏捷护盾光环", "迅捷护盾光环"], ["终极敏捷", "终极迅捷"], ["终极再放", "终极回响"], ["狂风法杖敏捷", "狂风迅捷"], ["风怒 30% 再次释放", "风怒 30% 概率再施放 1 次"], ["冰冷II(使敌人减少7点敏捷，持续3回合)", "冰冷 II（目标行动速度 −7，持续 3 回合）"], ["出手速度快", "出手速度快"], ["行动速度 +5%", "行动速度 +5%"],
			["攻击次数+1", "攻击速度 +100%"], ["普通攻击次数 +3", "攻击速度 +100%"], ["攻击次数：3", "段数：3"], ["攻击速度 +50%", "攻击速度 +50%"],
			["你的魔法有5%的几率再次释放", "魔法回响 +5%"], ["你的战技有 10% 概率再次释放", "战技回响 +10%"], ["所有技能有 10% 概率再次释放", "战技、魔法回响 +10%"],
			["再释放 +5%", "战技、魔法回响 +5%"], ["再动，再释放 +9%", "再动 +9%，战技、魔法回响 +9%"], ["独特技能有 20% 概率再次释放", "独特技能 20% 概率再施放 1 次"],
			["如果该技能击杀敌人则再次释放", "此技能击倒敌人后再施放 1 次"], ["若该技能击杀敌人，则再次释放", "此技能击倒敌人后再施放 1 次"], ["有 20% 概率再次释放该技能", "20% 概率再施放 1 次"],
			["混乱剑气：每层每回合受到（敏捷＋物攻）*22.5伤害", "混乱剑气：每层每回合受到（行动速度＋物攻）×22.5 伤害"],
			["（敌·敏捷 - 狗·敏捷）", "（敌·行动速度 − 狗·行动速度）"], ["「幽光拔刀斩」×2，敏捷 +5%", "「幽光拔刀斩」 ×2，行动速度 +5%"],
			["乌鸦坐飞机·再释放", "乌鸦坐飞机·再施放"], ["最大法力+3%", "最大魔法 +3%"], ["物攻＋50%", "物攻+50%"], ["8 段合计 320%＋320%", "8 段合计 320%＋320%"]]:
		_check("show " + p[0], XStatText.show(p[0]) == p[1], XStatText.show(p[0]))
		_check("again " + p[0], XStatText.show(p[1]) == p[1], XStatText.show(p[1]))
	for w in ["攻击速度", "战技回响", "魔法回响", "行动速度"]:
		_check("color " + w, XStatText.color_of(w) != null)
	_check("color_same", XStatText.color_of("行动速度") == XStatText.color_of("敏捷") and XStatText.color_of("攻击速度") != XStatText.color_of("行动速度"))
	var hit := XTianqiStateTip.find_spans(XStatText.show("目标附加「敏捷降低（残废）」"), [75])   # 改了名的状态照样点得开
	_check("state_tip", hit.size() == 1 and int(hit[0].state_id) == 75, hit)
	_check("alias", XStatText.new_words("攻速").has("攻击速度") and XStatText.new_words("再释放").has("再施放") and XStatText.old_word("行动速度") == "敏捷")
	_check("radar", XSkinSixDimRadar.DIM_NAMES.speed == "速度")


## 整库的名字、说明、卡面行，画出来不剩旧词
func _corpus() -> void:
	var old := RegEx.create_from_string("敏捷|再次?(?:释放|放)|攻击次数|攻速|最大法力")
	var aps := RegEx.create_from_string("<pos=APs text=(.*?) size=")
	var bad := []
	var n := 0
	for tb in ["Skills", "Items", "Weapons", "Armors", "States"]:
		for r in XDB.table(tb):
			if not r is Dictionary or r.is_empty() or str(r.get("name", "")) == "":
				continue
			var rec := XDB.rec(tb, int(r.id))
			var lines := [str(rec.name), str(rec.get("description", ""))]
			for m in aps.search_all(str(rec.get("note", ""))):
				lines.append(m.get_string(1))
			for t in lines:
				n += 1
				var shown := XStatText.show(t)
				for k in KEEP:
					shown = shown.replace(k, "")
				if old.search(shown) != null:
					bad.append("%s:%d %s" % [tb, int(r.id), shown.left(60)])
	_check("corpus_size", n > 10000, n)
	_check("corpus_clean", bad.is_empty(), "%d 处 %s" % [bad.size(), bad.slice(0, 12)])


## 攻击速度：我方自带、装备各最多 +100%，写实际数；挂在敌人身上的照数据写
func _caps() -> void:
	var st := XDB.rec("States", 2050)
	_check("cap_self", XTianqiGearCard.state_text(st, null, "self").contains("攻击速度 +100%"), XTianqiGearCard.state_text(st, null, "self"))
	_check("cap_enemy_raw", XTianqiGearCard.state_text(st, null, "enemy").contains("攻击速度 +200%"), XTianqiGearCard.state_text(st, null, "enemy"))
	_check("cap_gear", XTianqiGearCard.capped({"kind": "weapon"}, "hits", 3.0) == 1.0 and XTianqiGearCard.capped({"kind": "weapon"}, "hits", 0.5) == 0.5)


func _rows(id: int) -> String:
	return "\n".join(XHelpCard.content(XDB.rec("Skills", id), "skill", false, 300.0).map(func(r): return XStatText.show(str(r[0]))))


## 说明卡写了回响几率的，得真有那么多
func _echo(s: XState) -> void:
	var a: XActor = s.members()[0]
	for id in [2298, 1904, 2625, 3870]:   # 原版备注写了，启封不算
		_check("echo_dead %d" % id, not _rows(id).contains("回响 +") and not _rows(id).contains("回响各"), _rows(id))
	_check("echo_dead_keeps_rest", _rows(1904).contains("再动") and _rows(3870).contains("技能伤害"), _rows(1904))
	_check("bond_2043", _rows(2043).contains("羁绊（2）：咒术师\n") and _rows(2043).contains("羁绊（4）：咒术师\n"), _rows(2043))
	# 去掉回响那半句以后，不留空括号、孤零零的逗号（整库带这类句子的招都看一遍）
	var bad := []
	var n := 0
	var again := RegEx.create_from_string("AgainUse|再次?释放")
	var husk := RegEx.create_from_string("[（(]\\s*[）)]|[：:（(]\\s*[，,；;]|[，,；;]\\s*[）)]|[，,；;]\\s*$")
	for r in XDB.table("Skills"):
		if r is Dictionary and str(r.get("name", "")) != "" and again.search(str(r.get("note", ""))) != null:
			n += 1
			for t in _rows(int(r.id)).split("\n"):
				if husk.search(t) != null:
					bad.append("%d %s" % [int(r.id), t])
	_check("no_husk", n > 50 and bad.is_empty(), [n, bad])
	for e in [[10137, "mo", 5], [5162, "mo", 5], [4924, "zhan", 10], [5506, "zhan", 5]]:
		var before := XTianqiEcho.chance(a, e[1])
		a.skill_ids.append(e[0])
		a.refresh_passive()
		a.read_touch()
		_check("echo_real %d" % e[0], is_equal_approx(XTianqiEcho.chance(a, e[1]) - before, e[2]) and _rows(e[0]).contains("+%d%%" % e[2]), [XTianqiEcho.chance(a, e[1]), _rows(e[0])])
		a.skill_ids.erase(e[0])
	_check("echo_one_line", not _rows(10137).contains("15%（追加"), _rows(10137))
	_check("lianji", _rows(10396).contains(XTianqiAttackLine.LIANJI_DESC), _rows(10396))
	a.refresh_passive()
	a.read_touch()


## 武器卡、普攻提示、技能卡
func _cards(s: XState) -> void:
	var a: XActor = s.members()[0]
	var it := B.make("zhihu", "seal", s)
	s.register_gear(it)
	XTianqiAffixRoll.set_affixes(it, [{"key": "combo", "tier": 4, "grade": "perfect", "extra": {}},
		{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}])
	var rules := XTianqiAffixText.detail_rule_rows(it).filter(func(t): return str(t).contains("回响"))
	_check("rule_merged", rules.size() == 1 and str(rules[0]).count("不推进冷却") == 1 and not str(rules[0]).contains("获得时") and str(rules[0]).contains("战技回响 +") and str(rules[0]).contains("魔法回响 +"), rules)
	var sk := a.attack_skill()
	_check("plain_no_row", XTianqiAttackLine.card_rows(a, sk).is_empty())
	XHelpCard.cost_actor = a
	a.keep_unequippable = true
	a.equips[0] = it
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()
	var pct := roundi(XTianqiAttackLine.speed(a, sk) / 100.0)
	var row := XTianqiAttackLine.card_rows(a, sk)
	_check("attack_row", pct == 200 and row.size() == 1 and str(row[0][0]) == "普攻 2 次", [pct, row])
	var hit: Dictionary = {}
	for id in range(1, 400):
		if hit.is_empty() and XTianqiEcho.kind_of(XDB.rec("Skills", id)) == "zhan" and not a.is_attack(XDB.rec("Skills", id)):
			hit = XDB.rec("Skills", id)
	row = XTianqiAttackLine.card_rows(a, hit)
	_check("echo_row", row.size() == 1 and str(row[0][0]) == "战技回响 %d%%" % roundi(XTianqiEcho.chance(a, "zhan")), row)
	# 不能回响的招：身上两种回响都有，说明卡、面板也都不写
	for id in NO_ECHO:
		var rec := XDB.rec("Skills", id)
		var kind := XTianqiEcho.kind_of(rec)
		var card := XHelpCard.skin_card_data(XHelpCard.content(rec, "skill", false, 300.0), rec)
		_check("no_echo_row %d" % id, kind != "" and XTianqiEcho.chance(a, kind) > 0.0 and not XTianqiAffixBattle.can_recast_skill(null, a, rec)
			and XTianqiAttackLine.card_rows(a, rec).is_empty() and not JSON.stringify(card).contains("回响"), [kind, card.get("sections")])
	var shown := JSON.stringify(XHelpCard.skin_card_data(XHelpCard.content(hit, "skill", false, 300.0), hit))
	_check("echo_row_card", shown.contains("战技回响"), shown)
	XHelpCard.cost_actor = null
