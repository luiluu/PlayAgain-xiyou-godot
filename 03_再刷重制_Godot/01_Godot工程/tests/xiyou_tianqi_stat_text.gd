extends Node
## T888 专项：启封属性标色、改名（XStatText）。颜色表齐不齐、看不看得清、同名同色；改名对不对、有没有漏网；西游档一点不变；搜索新旧词都认；减伤接口默认不显示。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
var _pass := 0
var _total := 0


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, got = "") -> void:
	_total += 1
	_pass += 1 if ok else 0
	if not ok:
		print("  FAIL ", name, "  ", got)


static func _lum(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


static func _contrast(a: Color, b: Color) -> float:
	var x := maxf(_lum(a), _lum(b))
	var y := minf(_lum(a), _lum(b))
	return (x + 0.05) / (y + 0.05)


static func _dist(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_stat_text")
	XUiSkin.FORCE = true
	_west()
	XState.current = XTianqi.start_new_game(3, "zhengdao", [1, 2, 3, 4, 5])
	XTianqi.take_pending()
	_palette()
	_rename()
	_color()
	_corpus()
	_search()
	_mitigation()
	XStatText.ENABLED = false
	_check("switch_off", XStatText.show("物防+5") == "物防+5" and XStatText.runs("物防+5").is_empty())
	XStatText.ENABLED = true
	XUiSkin.FORCE = false
	print("xiyou_tianqi_stat_text %d/%d" % [_pass, _total])
	print("TEST_RESULT=" + JSON.stringify({"passed": _pass, "total": _total}))
	get_tree().quit.call_deferred(0 if _pass == _total else 1)


## 西游档：字、颜色、搜索词都原样
func _west() -> void:
	XState.current = XState.new_game(2, 1, [8, 9])
	for t in ["物理防御", "魔防+5%", "双防 −10%", "防御 −20%", "无视物理抗性+1%", "生命 +20%",
			"消耗「灭龙之荒魂」×1，不可恢复。", "恢复 10% 最大生命。"]:
		_check("west_same " + t, XStatText.show(t) == t and XStatText.label(t) == t and XStatText.source(t) == t and XStatText.old_word(t) == t)
		_check("west_no_color " + t, XStatText.runs(t).is_empty())
	_check("west_tint", XStatText.tint("生命", XUiSkin.TEXT) == XUiSkin.TEXT)
	_check("west_refine", XStatText.refine([["生命 +20%", XUiSkin.TEXT]]) == [["生命 +20%", XUiSkin.TEXT]])


func _palette() -> void:
	for k in XStatText.COLORS:
		var c: Color = XStatText.COLORS[k]
		for bg in [XUiSkin.panel_c(), XUiSkin.panel_low_c(), XUiSkin.bg_c(), XUiSkin.PANEL]:
			_check("contrast_%s" % k, _contrast(c, bg) >= 4.5, _contrast(c, bg))
	for n in XStatText.NAMES:
		_check("name_has_color " + n, XStatText.COLORS.has(XStatText.NAMES[n]))
	# 能力值、人物面板、装备「自带」会出现的属性名全都有颜色
	var names: Array = (XDB.system().terms.params as Array).filter(func(x): return x != null and str(x) != "")
	names += XMenu.PARAM_NAMES + XGearQuery.PARAMS + XTraining.PARAM_NAMES + XActorBook.PARAM_LABELS + XSideStatus.PARAM_NAMES + XBossStatus.LABELS
	for n in names:
		_check("param_colored " + str(n), XStatText.color_of(str(n)) != null)
		_check("param_renamed " + str(n), not XStatText.label(str(n)).contains("防"), XStatText.label(str(n)))
		_check("param_same_after_rename " + str(n), XStatText.color_of(XStatText.label(str(n))) == XStatText.color_of(str(n)))
	# Kyo 点名的四个
	var hp: Color = XStatText.COLORS.hp
	_check("hp_red", hp.r > hp.g * 1.5 and hp.r > hp.b * 1.5)
	_check("heal_green", XStatText.COLORS.heal.g > XStatText.COLORS.heal.r and XStatText.COLORS.heal.g > XStatText.COLORS.heal.b)
	_check("mp_blue", XStatText.COLORS.mp.b > XStatText.COLORS.mp.g and XStatText.COLORS.mp.g > XStatText.COLORS.mp.r)
	_check("mat_purple", XStatText.COLORS.mat.b > XStatText.COLORS.mat.r and XStatText.COLORS.mat.r > XStatText.COLORS.mat.g)
	for w in [XUiSkin.down_c(), XUiSkin.mythic_c(), XUiSkin.quality_color(6), XUiSkin.SEL_LINE]:
		_check("hp_apart_from_warning", _dist(hp, w) > 0.12, _dist(hp, w))


func _rename() -> void:
	for p in [["物理防御", "物理抗性"], ["防御力", "物理抗性"], ["魔法防御力 −10%", "魔法抗性 −10%"], ["物防、魔防各 +5%", "物抗、魔抗各 +5%"], ["双防 −10%", "双抗 −10%"],
			["防御 −20%（2回合）", "物抗 −20%（2回合）"], ["防御:+12", "物抗:+12"], ["无视目标20%防御", "无视目标20%双抗"], ["偏重生命与防御。", "偏重生命与物抗。"],
			["角色双防御", "角色双防御"], ["防御", "防御"], ["进入防御状态", "进入防御状态"], ["获得「防御形态」", "获得「防御形态」"], ["只能普攻、防御、用物品", "只能普攻、防御、用物品"],
			["普通的攻击和防御不用", "普通的攻击和防御不用"],
			["特效：无视奥术防御+1%", "特效：无视奥术抗性+1%"], ["特效：无视奥数防御+1%", "特效：无视奥术抗性+1%"], ["无视敌人火焰防御+1%", "无视敌人火焰抗性+1%"],
			["每层无视物防5%，最多3层（防御最多按七成计算）", "每层无视物抗5%，最多3层（物抗最多按七成计算）"], ["无视闪避并压制防御与爆闪", "无视闪避并压制双抗与爆闪"], ["破坏敌人50%防御", "破坏敌人50%双抗"],
			["被动效果:魔攻+10% 防御+15%", "被动效果:魔攻+10% 双抗+15%"], ["全防御+300，全闪避+30%", "双抗+300，全闪避+30%"], ["破防，降防", "破防，降防"],
			# 单写「防御」：按代码实际动的写（T888 返修逐条对过）
			["生命、魔法、防御随使用者等级提升", "生命、魔法、双抗随使用者等级提升"], ["防御、幸运、敏捷随使用者等级提升", "双抗、幸运、行动速度随使用者等级提升"],
			["敏捷幸运防御提升500", "行动速度幸运双抗提升 500"], ["魔攻和防御提升500", "魔攻和双抗提升500"], ["魔攻防御敏捷幸运提升700", "魔攻双抗行动速度幸运提升 700"], ["魔攻防御500", "魔攻双抗500"],
			["与自身防御敏捷幸运有关", "与自身双抗行动速度幸运有关"], ["与自身和敌人防御有关", "与自身和敌人双抗有关"], ["双攻总值的50%变为防御", "双攻总值的50%变为双抗"],
			["全体减伤+5000,全体防御+10%", "全体减伤+5000,全体双抗+10%"], ["所有闪避-60%,所有防御-750", "所有闪避-60%,所有双抗-750"], ["敌人-500双攻，+500防御", "敌人-500双攻，+500双抗"],
			["敌人防御减少30%", "敌人双抗减少30%"], ["并且防御下降30%", "并且双抗下降30%"], ["削弱敌方敏捷与防御。", "削弱敌方行动速度与双抗。"],
			["敏捷、防御-300", "行动速度、物抗 −300"], ["特效:防御+100", "特效:物抗+100"], ["食用后防御+5", "食用后物抗+5"], ["最大生命*2-防御x0.5", "最大生命*2-物抗x0.5"], ["偏重防御与魔防。", "偏重物抗与魔抗。"], ["神圣防御者", "神圣防御者"], ["2 回合自动防御，最大生命 +5%", "2 回合自动防御，最大生命 +5%"]]:
		_check("show " + p[0], XStatText.show(p[0]) == p[1], XStatText.show(p[0]))
		_check("show_twice " + p[0], XStatText.show(XStatText.show(p[0])) == p[1])
	_check("label_def", XStatText.label("防御") == "物抗")
	_check("source_elem", XStatText.source("无视敌人物理抗性 +2%") == "无视敌人物理系抗性 +2%" and XStatText.source("无视敌人物抗+1%") == "无视敌人物理系抗性+1%")


func _spans(s: String) -> Dictionary:
	var out := {}
	for sp in XStatText.spans(s, XUiSkin.TEXT):
		if sp[1] != XUiSkin.TEXT:
			out[str(sp[0])] = sp[1]
	return out


func _color() -> void:
	var c := XStatText.COLORS
	for p in [["攻击 +20%，物防 +5%", {"攻击 +20%": c.atk, "物抗 +5%": c.def}], ["回复自身15%最大生命", {"回复": c.heal, "15%最大生命": c.hp}],
			["伤害：魔攻×3＋双防各×0.8", {"魔攻×3": c.mat, "双抗各×0.8": c.def}], ["效果：获得护盾2回合", {"护盾": c.shield}],
			["最大生命值：379  敏捷：12", {"最大生命值：379": c.hp, "行动速度：12": c.agi}], ["效果：放完「生命之泉」回复 5%", {"回复 5%": c.heal}],
			["造成真实伤害，无视25%防御。", {"真实伤害": c["true"], "25%双抗": c.def}], ["普通攻击+1次，命中后", {}], ["暴击率+5% 暴击伤害+30%", {"暴击率+5%": c.cri, "暴击伤害+30%": c.cdm}],
			["火焰伤害 +10%", {"火焰伤害 +10%": Color(XHelpCard.ELEMENT_COLORS[2])}], ["生命链接", {}],
			["无视敌人火焰防御+1%", {"火焰抗性+1%": Color(XHelpCard.ELEMENT_COLORS[2])}], ["无视奥数防御+1%", {"奥术抗性+1%": Color(XHelpCard.ELEMENT_COLORS[7])}],
			["碎空霸体：物伤+350%", {"物伤+350%": c.atk}], ["法伤+20%，魔伤+5%", {"法伤+20%": c.mat, "魔伤+5%": c.mat}], ["火伤、物伤+50%", {"火伤": Color(XHelpCard.ELEMENT_COLORS[2]), "物伤+50%": c.atk}],
			["每回合首次见其以火伤敌，便随之横扫敌人（上限 2 名），伤害降低。", {}],
			["怪物伤害+20%，对猎物伤害+5%", {}], ["破军枪法伤害+50%，受心魔伤害 +8%", {}], ["mod特效：最大物防+20%", {"最大物抗+20%": c.def}], ["特效：双防x115%", {"双抗x115%": c.def}], ["HP 380 / 482", {"HP 380 / 482": c.hp}],
			# T921 P2-1：非治疗语境的「恢复」不标绿，真正治疗／回复照旧标绿
			["消耗「灭龙之荒魂」×1，不可恢复。", {}], ["死亡删档，无法恢复。", {}], ["MP 与 TP 均无法恢复。", {"MP": c.mp, "TP": c.tp}],
			["魔法、TP 不恢复。", {"TP": c.tp}], ["TP 不能恢复。", {"TP": c.tp}], ["咩咩子已倒下，恢复后再来。", {}], ["点击恢复默认。", {}],
			["请恢复成长记录后再导入。", {}], ["恢复 10% 最大生命。", {"恢复 10%": c.heal, "最大生命": c.hp}],
			["药剂恢复率 +15%，恢复量 +20%", {"恢复": c.heal, "恢复量 +20%": c.heal}]]:
		_check("spans " + p[0], _spans(p[0]) == p[1], _spans(p[0]))
	for base in [XUiSkin.GOLD, XUiSkin.UP, XUiSkin.DOWN, XUiSkin.TEXT_3, XUiSkin.quality_color(6)]:   # 标题、涨跌、停用、品质名不碰
		_check("keep_base", XStatText.spans("生命 +20%", base) == [["生命 +20%", base]] and XStatText.tint("生命", base) == base)
	var s := "效果：目标双防 −10%（2回合），自己最大生命 +5%。"
	_check("hp_bar", XUiSkin.HP == c.hp and XSkinArcGauge.color_of("boss") == c.hp)
	for o in [Color(XHelpCard.ELEMENT_COLORS[5]), XUiSkin.GOLD]:   # 物抗的黄跟雷电、标题金同屏要分得开
		_check("def_apart", absf(c.def.r - o.r) + absf(c.def.g - o.g) + absf(c.def.b - o.b) > 0.35, o)
	# 单格名字表里的词都要有颜色
	_check("names_have_color", XStatText.NAMES.values().all(func(k): return XStatText.COLORS.has(k)))
	# 只能放一种颜色的 Label：换成自己逐段画的，透明底、原色留在 base；没有属性词的和普通 Label 一样
	var l := XWebPanel._label("进入睡眠状态，闪避率−100%，受到伤害醒来", 13, Color.WHITE)
	_check("label_inline", l is XStatLabel and l.active and l.get_theme_color("font_color").a == 0.0 and l.base.a == 1.0)
	l.free()
	l = XWebPanel._label("受到伤害醒来", 13, Color.WHITE)
	_check("label_plain", not l.active and l.get_theme_color("font_color").a == 1.0)
	l.free()
	XStatText.ENABLED = false
	l = XWebPanel._label("闪避率−100%，敏捷 +5%", 13, Color.WHITE)
	_check("label_off", not l.active and l.get_theme_color("font_color").a == 1.0)
	l.free()
	XStatText.ENABLED = true
	_check("lead", XStatText.lead("TP 17", XUiSkin.GOLD) == c.tp and XStatText.lead("本线异化 3", XUiSkin.GOLD) == XUiSkin.GOLD)
	_check("join", "".join(XStatText.spans(s, XUiSkin.TEXT).map(func(x): return x[0])) == XStatText.show(s))


## 全部启封文案过一遍：改名后不许再剩「物防／魔防／防御力／双防／物理防御／魔法防御」；同一个词处处同色
func _corpus() -> void:
	var old := RegEx.create_from_string("物防|魔防|防御力|双防(?!御)|物理防御|魔法防御")
	var stat := RegEx.create_from_string("(?<![「架式])防御\\s*[：:]?\\s*[＋+\\-−－×]\\s*\\d")
	var elem := RegEx.create_from_string("(火焰|寒冰|大地|雷电|自然|奥术|奥数|神圣|黑暗|虚空|混沌|空间|水|风|全)(系|属性)?(双抗|物抗|魔抗)")
	var mixed := []   # 元素名后面接物抗、双抗＝改错了
	var bad := []
	var n := 0
	var seen := {}
	for t in _texts():
		n += 1
		var show := XStatText.show(XStatText.source(t))
		if elem.search(show) != null:
			mixed.append(show.left(60))
		if old.search(show) != null or stat.search(show) != null:
			bad.append(show.left(60))
		for r in XStatText.runs(show):
			var w := RegEx.create_from_string("[\\d.,%％＋+\\-−－×*→～~：:\\s各的]|目标|自身|自己").sub(show.substr(r[0], r[1] - r[0]), "", true)
			if not seen.has(w):
				seen[w] = {}
			seen[w][(r[2] as Color).to_html()] = 1
	_check("corpus_size", n > 5000, n)
	_check("corpus_no_old_words", bad.is_empty(), [bad.size(), bad.slice(0, 8)])
	_check("corpus_no_elem_mixed", mixed.is_empty(), mixed.slice(0, 8))
	for w in seen:
		_check("one_color " + w, seen[w].size() == 1, seen[w])
	print("  文案 %d 段，认出属性词 %d 种：%s" % [n, seen.size(), "、".join(seen.keys())])


func _texts() -> Array:
	var out := []
	for f in DirAccess.get_files_at("res://modes/xiyou/tianqi_data"):
		if f.ends_with(".json"):
			_walk(JSON.parse_string(FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/" + f)), out)
	for table in ["Skills", "States", "Armors", "Weapons", "Items"]:
		for id in range(1, 12000):
			var r := XDB.rec(table, id)
			if r.is_empty():
				continue
			for k in ["name", "description"]:
				if str(r.get(k, "")) != "":
					out.append(str(r[k]))
			if table == "Skills" and id % 12 == 0:   # 说明卡一张要几毫秒，抽样；启封卡面的原文上面已从数据表走全
				for row in XSkinTemplatePage.help_rows(XHelpCard.content(r, "skill", false, 300.0)):
					out.append(str(row.text))
	return out


static func _walk(v, out: Array) -> void:
	if v is String:
		if v.length() > 1:
			out.append(v)
	elif v is Array:
		for x in v:
			_walk(x, out)
	elif v is Dictionary:
		for k in v:
			_walk(v[k], out)


func _search() -> void:
	var item := {"id": 1, "kind": "armor", "etypeId": 2, "name": "试", "note": "<pos=APs text=物防+5% size=20>\n<pos=APs text=魔法防御+3% size=20>", "params": [0, 0, 0, 0, 0, 0, 0, 0]}
	for q in ["物防", "物抗", "物理抗性", "物理防御", "魔防", "魔抗", "魔法抗性"]:
		var f := XGearQuery.defaults()
		f.query = q
		_check("search " + q, XGearQuery.matches(item, f), XGearQuery.record(item).search)


func _mitigation() -> void:
	var a: XActor = XState.current.actor(1)
	_check("mitigation_default_hidden", XStatText.mitigation(a, 3) == "")
	XStatText.mitigation_fn = func(_a, p): return 0.43 if p == 3 else 0.21
	_check("mitigation_shown", XStatText.mitigation(a, 3) == "减伤 43%" and XStatText.mitigation(a, 5) == "减伤 21%" and XStatText.mitigation(a, 2) == "")
	XStatText.mitigation_fn = Callable()
