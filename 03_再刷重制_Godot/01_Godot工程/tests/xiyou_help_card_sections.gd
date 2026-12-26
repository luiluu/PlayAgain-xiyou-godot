extends Node
## 【cc·天启篇·未经审查】T288 卡 S 长说明卡分节专项：
## - 节标记覆盖全部行：全库技能、武器、防具、物品（约 1.28 万条，小A核 P2-3）、流萤 10622／10623 各阶、成长装备（参照全部例，带「这一场」），
##   XHelpCard.section_tags 与行等长、每个标记都在 SECTION_TAGS 里（没有落空的行）；content() 不因分节变（同一张卡开关前后行相同）；
## - skin_card_data 不丢行：每条非空、非名字行的字都进了牌（抬头小字／描述／格子／节里的行）；
## - 分节样子：渡鸦 10122 有 基本信息→伤害怎么算→成长→效果；普通技能没有成长节；成长装备有「这一场」（本场成长）；流萤 0 阶「解锁」行画暗字；
## - XSkinCard：fold 关时 Y 不展开（同旧）；fold 开且放不下时 Y 展开、再 Y 收回、取消收回；点牌底一条展开；展开后能滚到底；换牌自动收起；
##   展开时 Y、确定键被牌收下（不落到列表）；fold 由真切假时展开清掉；expand_wide 关（战斗详情）只往上下长、不加宽（小A核 P2-1、P2-2）；
## - 回退：SECTIONS 关时浮动说明卡照旧画（不建详情牌）、技能页右牌照旧一节无标题（行＝help_rows）；皮肤关时不分节。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const GEAR_ORDER := ["base", "gear_own", "gear_kv", "gear_affix", "gear_suit", "flavor", "compare"]
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1500))
	return ok


func frames(n := 2) -> void:
	for i in range(n):
		await get_tree().process_frame


func _key_y() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_Y
	e.physical_keycode = KEY_Y
	e.pressed = true
	return e


## 记下落到 _unhandled_input 的确定键与 Y（页面、战斗列表就在这一层收键）
class Spy extends Node:
	var accepts := 0
	var ys := 0
	func _unhandled_input(e: InputEvent) -> void:
		if e.is_action_pressed("ui_accept"):
			accepts += 1
		if e is InputEventKey and (e as InputEventKey).pressed and (e as InputEventKey).keycode == KEY_Y:
			ys += 1


func _texts(rows: Array) -> Array:
	return rows.map(func(r): return str(r[0]))


func _growth_cases() -> Array:
	var fx = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/growth_help_oracle.json"))
	var out := []
	for c in fx.cases:
		var base := XDB.rec("Armors", int(c.base))
		var meta: Dictionary = base.get("meta", {}).duplicate()
		meta.quality = str(int(c.quality))
		var o := {"kind": "armor", "base": int(c.base), "id": 9000 + int(c.base), "etypeId": int(base.get("etypeId", 0)), "atypeId": int(base.get("atypeId", 0)), "name": c.name,
			"note": c.note0, "description": c.description0, "params": c.params, "price": c.price, "traits": c.traits, "meta": meta, "yep": {}}
		for k in c.fields:
			o[k] = c.fields[k]
		out.append([o, int(c.pending)])
	return out


## 一张卡：标记等长、全在表里；牌里不丢字
func _cover(tag: String, obj: Dictionary, rows: Array) -> bool:
	var tags := XHelpCard.section_tags(rows, obj)
	var ok := tags.size() == rows.size() and tags.all(func(t): return XHelpCard.SECTION_TAGS.has(t))
	if not ok:
		return check("cover." + tag, false, {"tags": tags, "rows": _texts(rows)})
	var d := XHelpCard.skin_card_data(rows, obj)
	if XHelpCard.kind_of(obj) == "skill" and XTianqiSkillCategory.panel_v2_on():
		# T893 第四步：启封技能卡走 kv_rows 重排并去大白话与标签重复行，核验无旧节标题、每条 kv_row 合法
		for sec in d.sections:
			if str(sec.get("title", "")) in ["技能等级", "基本信息", "效果", "伤害怎么算"]:
				return check("keep." + tag, false, {"old_title": sec.title})
		return true
	if XTianqiGearCard.on() and XHelpCard.kind_of(obj) in ["weapon", "armor"]:
		return _gear_face(tag, d, rows)
	var bag := str(d.subtitle) + "\n" + str(d.desc)
	for sec in d.sections:
		for r in sec.get("rows", []):
			bag += "\n" + str(r.text)
		for c in sec.get("cells", []):
			bag += "\n" + str(c[0]) + "：" + str(c[1])
	var plain := RegEx.create_from_string("(?i)(?:\\\\|\u001b)(?:[a-z]+\\[[^\\]]*\\]|[{}.|!><^$])")
	var col := RegEx.create_from_string("(?i)(?:\\\\|\u001b)col\\[\\d+\\]")
	for i in range(1, rows.size()):
		if tags[i] == "gap":
			continue
		for part in col.sub(XMVText.convert_escapes(str(rows[i][0])), "\u0001", true).split("\u0001"):
			for ln in plain.sub(part, "", true).split("\n", false):
				var t := ln.strip_edges()
				if t == "":
					continue
				if XTianqi.active(XState.current) and (t == "暴击：可" or t == "暴击:可" or t == "暴击：不可" or t == "暴击:不可"):
					continue
				# 节里去掉了和小标题重复的字头（效果：／成长：／伤害：），比字头后面的部分
				var core := RegEx.create_from_string("^(?:效果|成长|伤害)[：:]\\s*").sub(t, "")
				core = RegEx.create_from_string("^([^：:]{1,12})[：:]\\s*").sub(core, "")   # 格子里「名：值」拆开了，比值
				if core != "" and not bag.contains(core.strip_edges()):
					return check("keep." + tag, false, {"row": t, "bag": bag})
	return true


## 启封装备卡（T907）：数照能力重写，不逐行抄旧说明（数对不对由 装备卡核数.py 全库核）。这里核每一节都有内容、没有旧小标题，
## 成长装备的层数、倍率、本场几层一句不少
func _gear_face(tag: String, d: Dictionary, rows: Array) -> bool:
	var bag := ""
	for sec in d.sections:
		var n := 0
		for k in ["cells", "nums", "kv_rows", "rows"]:
			n += (sec.get(k, []) as Array).size()
			for r in sec.get(k, []):
				bag += "\n" + (str(r[0]) + str(r[1]) if r is Array else str(r.get("name", "")) + str(r.get("num", "")) + str(r.get("text", "")))
		if n == 0 or str(sec.title) != "":
			return check("keep." + tag, false, {"empty_or_titled": sec})
	bag = _squash(bag)
	for r in rows:
		for ln in str(XHelpCard.plain(str(r[0]))).split("\n", false):
			var t := ln.replace("\\lock[1]", "").strip_edges()
			if not (t.begins_with("成长：") or t.begins_with("本场成长")) or not (t.contains("心钢") or t.contains("盛名")):
				continue
			for part in t.split("；", false):
				if not part.ends_with("×1") and not bag.contains(_squash(part)):
					return check("keep." + tag, false, {"row": part, "bag": bag})
	return true


## 比字用：去空格和千分位，全角加号、属性长短名统一
func _squash(t: String) -> String:
	return t.replace(" ", "").replace(",", "").replace("＋", "+").replace("物理攻击", "物攻")


func _run() -> void:
	TestEnv.isolate("xiyou_help_card_sections")
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var s := XState.new_game(3, 1, [8, 9, 10])
	XState.current = s
	s.flags["tianqi"] = {"rules": 1}
	XUiSkin.FORCE = true
	_coverage(s)
	_shapes(s)
	await _card_input()
	await _rollback(s)
	XUiSkin.FORCE = false
	XUiSkin.motion_override = -1
	XState.current = null
	await frames(3)
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _coverage(s: XState) -> void:
	# 全库（小A核 P2-3）：技能、武器、防具、物品每一条有名字的都跑；技能另看 content() 开关前后不变
	var counts := {}
	var bad := []
	for table in ["Skills", "Weapons", "Armors", "Items"]:
		var kind: String = {"Skills": "skill", "Weapons": "weapon", "Armors": "armor", "Items": "item"}[table]
		var arr = XDB.table(table)
		var n := 0
		for id in range(1, arr.size() if arr is Array else 0):
			var rec := XDB.rec(table, id)
			if rec.is_empty() or str(rec.get("name", "")) == "":
				continue
			n += 1
			var rows := XHelpCard.content(rec, kind, false, 300.0) if kind == "skill" else XHelpCard.content(rec, kind)
			if not _cover("%s.%d" % [kind, id], rec, rows):
				bad.append("%s.%d" % [kind, id])
			if kind == "skill" and _texts(XHelpCard.content(rec, "skill", false, 300.0)) != _texts(rows):
				bad.append("stable.%d" % id)
		counts[table] = n
	# 新卡面关掉时还是旧说明行，一行不许丢
	XTianqiGearCard.ENABLED = false
	for table in ["Weapons", "Armors"]:
		var kind := "weapon" if table == "Weapons" else "armor"
		for id in range(1, XDB.table(table).size()):
			var rec := XDB.rec(table, id)
			if not rec.is_empty() and str(rec.get("name", "")) != "" and not _cover("%s_old.%d" % [kind, id], rec, XHelpCard.content(rec, kind)):
				bad.append("%s_old.%d" % [kind, id])
	XTianqiGearCard.ENABLED = true
	print("cover counts ", counts)
	check("cover.all_tables", bad.is_empty() and counts.get("Skills", 0) > 1000 and counts.get("Weapons", 0) > 100 and counts.get("Armors", 0) > 100 and counts.get("Items", 0) > 100, [counts, bad.slice(0, 20)])
	for r in range(0, 5):
		s.actor_advance[XLiuying.ACTOR] = r
		for id in [10622, 10623]:
			_cover("liuying.%d.r%d" % [id, r], XDB.rec("Skills", id), XHelpCard.content(XDB.rec("Skills", id), "skill", false, 300.0))
	s.actor_advance[XLiuying.ACTOR] = 0
	var gn := 0
	for pair in _growth_cases():
		var o: Dictionary = pair[0]
		if pair[1] > 0:
			(XHeartsteel._ledger if XHeartsteel.is_gear(o) else XHubris._ledger).append({"item": o, "gain": pair[1]})
		_cover("growth.%d" % gn, o, XHelpCard.content(o, "armor"))
		_cover("growth_detail.%d" % gn, o, XHelpCard.detail_rows(o, 300.0))
		XHeartsteel._ledger.clear()
		XHubris._ledger.clear()
		gn += 1
	check("cover.growth_cases", gn > 0, gn)


func _sec(d: Dictionary, tag: String) -> Dictionary:
	for sec in d.sections:
		if str(sec.get("tag", "")) == tag:
			return sec
	return {}


func _shapes(s: XState) -> void:
	var raven := XDB.rec("Skills", 10122)
	var d := XHelpCard.skin_card_data(XHelpCard.content(raven, "skill", false, 300.0), raven)
	var pv2 := XTianqiSkillCategory.panel_v2_on()
	if pv2:
		var kvs: Array = _sec(d, "skill_kv").get("kv_rows", [])
		var ct: Dictionary = d.get("category_tag", {})
		check("raven.order", not kvs.is_empty() and kvs.any(func(r): return str(r.get("label", "")) == "伤害"), kvs)
		check("raven.titles", d.sections.all(func(x): return str(x.title) == ""), d.sections.map(func(x): return x.title))
		check("raven.info_cells", str(ct.get("scope", "")) == "单体" and not kvs.any(func(r): return str(r.get("label", "")) in ["目标", "伤害属性", "命中", "效果"]), [ct, kvs])
		var grown := 0
		var bad_g := []
		for id in range(10122, 10300):
			var sk := XDB.rec("Skills", id)
			if sk.is_empty():
				continue
			var dd := XHelpCard.skin_card_data(XHelpCard.content(sk, "skill", false, 300.0), sk)
			for kv in _sec(dd, "skill_kv").get("kv_rows", []):
				if str(kv.get("label", "")) == "成长":
					grown += 1
					if kv.get("color") != XUiSkin.UP:
						bad_g.append(id)
		check("exclusive.order_and_growth_up", bad_g.is_empty() and grown > 10, [grown, bad_g])
		check("raven.label_stripped", kvs.all(func(r): return not str(r.get("text", "")).begins_with("效果：")), kvs)
		var plain := XDB.rec("Skills", 3760)
		var dp := XHelpCard.skin_card_data(XHelpCard.content(plain, "skill", false, 300.0), plain)
		var pkvs: Array = _sec(dp, "skill_kv").get("kv_rows", [])
		check("plain.no_growth", not pkvs.any(func(r): return str(r.get("label", "")) == "成长") and not pkvs.is_empty(), pkvs)
		check("plain.flavor_desc", str(dp.desc) != "", dp.desc)
		s.actor_advance[XLiuying.ACTOR] = 0
		var lb := XDB.rec("Skills", 10623)
		var dl := XHelpCard.skin_card_data(XHelpCard.content(lb, "skill", false, 300.0), lb)
		var locked: Array = _sec(dl, "skill_kv").get("kv_rows", []).filter(func(r): return str(r.get("label", "")) == "解锁" or str(r.get("text", "")).begins_with("解锁"))
		check("liuying.locked_dim", locked.size() == 1 and bool(locked[0].get("dim", false)), locked)
	else:
		var order: Array = d.sections.map(func(x): return str(x.tag))
		check("raven.order", order.slice(0, 2) == ["info", "formula"] and order.has("effect"), [order, _texts(XHelpCard.content(raven, "skill", false, 300.0))])
		check("raven.titles", d.sections.all(func(x): return str(x.title) == str(XHelpCard.section_title(x.tag))), d.sections.map(func(x): return x.title))
		var cat_on := XTianqiSkillCategory.on()
		if cat_on:
			var ct: Dictionary = d.get("category_tag", {})
			var info_cells: Array = _sec(d, "info").get("cells", [])
			check("raven.info_cells", str(ct.get("scope", "")) == "单体" and not info_cells.any(func(c): return str(c[0]) in ["目标", "伤害属性", "命中"]), [ct, info_cells])
		else:
			check("raven.info_cells", (_sec(d, "info").get("cells", []) as Array).has(["目标", "敌方单体"]), _sec(d, "info"))
		# 专属技能里带成长行的：成长节在效果节前、字是 UP 绿；全段节次序都照 SECTION_ORDER
		var grown := 0
		var bad_order := []
		for id in range(10122, 10300):
			var sk := XDB.rec("Skills", id)
			if sk.is_empty():
				continue
			var dd := XHelpCard.skin_card_data(XHelpCard.content(sk, "skill", false, 300.0), sk)
			var idx: Array = dd.sections.map(func(x): return XHelpCard.SECTION_ORDER.find(str(x.tag)))
			var sorted := idx.duplicate()
			sorted.sort()
			if idx != sorted:
				bad_order.append(id)
			var g := _sec(dd, "growth")
			if not g.is_empty():
				grown += 1
				if not g.rows.all(func(r): return r.color == XUiSkin.UP):
					bad_order.append(-id)
		check("exclusive.order_and_growth_up", bad_order.is_empty() and grown > 10, [grown, bad_order])
		check("raven.label_stripped", not _sec(d, "effect").is_empty() and not str(_sec(d, "effect").rows[0].text).begins_with("效果："), _sec(d, "effect"))
		var plain := XDB.rec("Skills", 3760)
		var dp := XHelpCard.skin_card_data(XHelpCard.content(plain, "skill", false, 300.0), plain)
		check("plain.no_growth", _sec(dp, "growth").is_empty() and not _sec(dp, "info").is_empty(), dp.sections.map(func(x): return x.tag))
		check("plain.flavor_desc", str(dp.desc) != "", dp.desc)
		s.actor_advance[XLiuying.ACTOR] = 0
		var lb := XDB.rec("Skills", 10623)
		var dl := XHelpCard.skin_card_data(XHelpCard.content(lb, "skill", false, 300.0), lb)
		var locked: Array = _sec(dl, "effect").get("rows", []).filter(func(r): return str(r.text).begins_with("解锁"))
		check("liuying.locked_dim", locked.size() == 1 and bool(locked[0].dim), locked)
	# T889：伤害类型跟结算读的是同一个。新面板写在合成标签里，不再另占一格；老面板自己占一格，不跟「目标」挤在一起
	var typed := 0
	var bad_type := []
	for rec in XDB.table("Skills"):
		if not rec is Dictionary or not XTianqiResist.kinds_on():
			continue
		var sk := XDB.rec("Skills", int(rec.id))
		if not str(sk.get("note", "")).contains("<pos=APs text=伤害类型："):
			continue
		var td := XHelpCard.skin_card_data(XHelpCard.content(sk, "skill", false, 300.0), sk)
		var want := XTianqiResist.type_name(XTianqiResist.type_of(sk))
		var tag_d: Dictionary = td.get("category_tag", {})
		if XTianqiSkillCategory.on() and not tag_d.is_empty():
			if XTianqiSkillCategory.shows_damage_tags(str(tag_d.role)):
				typed += 1
				# 归成混合、公式却只吃物攻或只吃魔攻的，结算按占比只过一种抗性，标签照实写那一种
				if str(tag_d.damage_type) != want.replace("＋", "/") and not (want == "物理＋魔法" and str(tag_d.damage_type) in ["物理", "魔法"]):
					bad_type.append([int(rec.id), str(tag_d.damage_type), want])
			if JSON.stringify(td.get("sections", [])).contains("伤害类型"):
				bad_type.append([int(rec.id), "面板又写了一遍"])
			continue
		if pv2:
			continue
		var cells: Array = _sec(td, "info").get("cells", [])
		var own := cells.filter(func(c): return str(c[0]) == "伤害类型")
		typed += 1
		if own.size() != 1 or str(own[0][1]) != want or cells.any(func(c): return str(c[1]).contains("伤害类型")):
			bad_type.append([int(rec.id), cells])
	check("type_cell.own", bad_type.is_empty() and (typed > 700 or not XTianqiResist.kinds_on()), [typed, bad_type.size(), bad_type.slice(0, 12)])
	var cases := _growth_cases().filter(func(p): return p[1] > 0)
	if check("growth.has_pending_case", not cases.is_empty()):
		var o: Dictionary = cases[0][0]
		(XHeartsteel._ledger if XHeartsteel.is_gear(o) else XHubris._ledger).append({"item": o, "gain": cases[0][1]})
		var dg := XHelpCard.skin_card_data(XHelpCard.detail_rows(o, 300.0), o)
		var now := _sec(dg, "now")
		if not _sec(dg, "gear_kv").is_empty():
			# T907：成长装备并进固有之后那一段，本场成长排最前、紧跟着是总层数
			var kvs: Array = _sec(dg, "gear_kv").kv_rows.map(func(r): return str(r.text))
			var at := kvs.find_custom(func(t): return str(t).begins_with("本场成长"))
			check("growth.now_section", at >= 0 and at + 1 < kvs.size() and str(kvs[at + 1]).begins_with("成长"), kvs)
			var g_tags: Array = dg.sections.map(func(x): return str(x.tag))
			var g_want := g_tags.duplicate()
			g_want.sort_custom(func(a, b): return GEAR_ORDER.find(a) < GEAR_ORDER.find(b))
			check("growth.order", g_tags == g_want and g_tags.all(func(t): return GEAR_ORDER.has(t)), g_tags)
		else:
			check("growth.now_section", not now.is_empty() and str(now.title) == ("本场" if XTianqi.active(s) else "这一场") and str(now.rows[0].text).begins_with("本场成长") and now.rows[0].color == XUiSkin.GOLD_LIGHT, now)
			var g_tags: Array = dg.sections.map(func(x): return str(x.tag))
			var g_head: Array = ["growth", "now"] if XTianqiGear.cap_on() and XTianqiGear.is_growth_artifact(o) and XTianqiGear.effective_params(o).all(func(v): return float(v) == 0.0) else ["base", "growth", "now"]
			check("growth.order", g_tags.slice(0, g_head.size()) == g_head, g_tags)  # T678：天启篇成长神器白板归零、没有词条时不出八项那一节
		XHeartsteel._ledger.clear()
		XHubris._ledger.clear()


func _card_input() -> void:
	var lb := XDB.rec("Skills", 10622)
	var d := XHelpCard.skin_card_data(XHelpCard.content(lb, "skill", false, 300.0), lb)
	# fold 关：同旧，Y 不展开
	var old := XSkinCard.new()
	old.size = Vector2(392, 300)
	add_child(old)
	old.setup(d)
	await frames(2)
	old._input(_key_y())
	check("fold_off.no_expand", not old.expanded and not old.can_expand())
	old.queue_free()
	var c := XSkinCard.new()
	c.fold = true
	c.position = Vector2(856, 72)
	var test_h := 240.0 if XTianqiSkillCategory.panel_v2_on() else 400.0
	c.size = Vector2(392, test_h)
	add_child(c)
	c.setup(d)
	await frames(2)
	check("fold.overflow", c.can_expand() and c.natural_height(392) > test_h, c.natural_height(392))
	c._input(_key_y())
	check("fold.y_expand", c.expanded)
	var r := c.expanded_rect()
	check("fold.rect_2x_left", is_equal_approx(r.size.x, 784.0) and is_equal_approx(r.end.x, 392.0) and is_equal_approx(r.position.y + c.position.y, XUiSkin.TOP), r)
	# 页面（_unhandled_input）收不到：展开时的确定键、收回用的 Y
	var spy := Spy.new()
	add_child(spy)
	var acc := InputEventAction.new()
	acc.action = "ui_accept"
	acc.pressed = true
	get_viewport().push_input(acc)
	await frames(1)
	check("fold.accept_swallowed", c.expanded and spy.accepts == 0, [c.expanded, spy.accepts])
	get_viewport().push_input(_key_y())
	await frames(1)
	check("fold.y_collapse", not c.expanded)
	check("fold.y_not_passed", spy.ys == 0, spy.ys)
	get_viewport().push_input(acc)
	await frames(1)
	check("fold.accept_passes_when_collapsed", spy.accepts == 1, spy.accepts)
	spy.queue_free()
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = c.strip_rect().get_center()
	c._gui_input(mb)
	check("fold.tap_expand", c.expanded)
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	c._input(cancel)
	check("fold.cancel_collapse", not c.expanded)
	# fold 由真切假（技能页切到渡鸦账本）：展开的牌清掉，Y 不再被牌收
	c.set_expanded(true)
	c.fold = false
	c.setup({"sections": [{"title": "", "rows": [{"text": "账本", "color": XUiSkin.TEXT_2}]}]})
	check("fold_off.clears_expanded", not c.expanded and (c._sheet == null or not c._sheet.visible) and not c.can_expand())
	c.fold = true
	c.setup(d)
	await frames(2)
	# 战斗详情：只往上下长，宽度不变、右沿不动
	c.expand_wide = false
	var rn := c.expanded_rect()
	check("battle.no_widen", is_equal_approx(rn.size.x, 392.0) and is_equal_approx(rn.position.x, 0.0), rn)
	c.expand_wide = true
	# 130% 字：展开后还放不下，能滚到底
	XFontScale.set_value("global", 130)
	var lb2 := XDB.rec("Skills", 10623)
	c.setup(XHelpCard.skin_card_data(XHelpCard.content(lb2, "skill", false, 300.0), lb2))
	c.size = Vector2(392, 596)
	c.set_expanded(true)
	await frames(3)
	c.scroll_by(99999)
	await frames(2)
	check("fold.scroll_bottom", c._max_scroll > 0.0 and is_equal_approx(c.scroll, c._max_scroll), [c._max_scroll, c.scroll])
	# 换一张牌：收起、回到顶
	c.setup(d)
	check("fold.new_card_collapses", not c.expanded and c.scroll == 0.0)
	XFontScale.set_value("global", 100)
	c.queue_free()
	await frames(2)


func _rollback(s: XState) -> void:
	var raven := XDB.rec("Skills", 10122)
	# 浮动说明卡：开＝详情牌，关＝旧画法
	var hc := XHelpCard.new()
	add_child(hc)
	hc.show_for(raven)
	await frames(2)
	check("float.sectioned", hc.sectioned() and hc.skin_card != null and hc.skin_card.visible and not hc.canvas.visible)
	XHelpCard.SECTIONS = false
	hc.show_for(raven)
	await frames(2)
	check("float.off_old", not hc.sectioned() and hc.canvas.visible and (hc.skin_card == null or not hc.skin_card.visible))
	XHelpCard.SECTIONS = true
	hc.show_text("毒鸡汤")
	check("float.text_old", not hc.sectioned() and hc.canvas.visible)
	XUiSkin.FORCE = false
	var was := XUiSkin.ENABLED
	XUiSkin.ENABLED = false
	hc.show_for(raven)
	check("float.skin_off_old", not hc.sectioned() and hc.canvas.visible)
	XUiSkin.ENABLED = was
	XUiSkin.FORCE = true
	hc.queue_free()
	# 技能页右牌：开＝分节＋fold，关＝一节无标题、行＝help_rows（一字不变）
	var a: XActor = s.actor(int(s.party[0]))
	a.learn_skill(10122)
	for on in [true, false]:
		XHelpCard.SECTIONS = on
		XTianqiSkillLevel.ENABLED = on   # T900：技能等级默认开，页面会按当前等级写倍率、补等级行；旧牌「一字不变」在它关着时核
		var page := XSkillScene.new()
		add_child(page)
		await frames(3)
		var found := false
		for ti in page.types().size():
			page.type_index = ti
			var k := page.entries().map(func(e): return int(e.get("id", 0))).find(10122)
			if k >= 0:
				page.mode = "list"
				page.index = k
				page._refresh()
				found = true
				break
		await frames(2)
		var card: XSkinCard = page.skin.card if page.skin != null else null
		if check("page.%s.found" % on, found and card != null):
			XHelpCard.scene_actor = a
			var view := XGrowthHelp.skill_view(raven, a)
			var want_rows := XSkinTemplatePage.help_rows(XHelpCard.content(view, "skill", bool(view.get("skill_copy", false)), 300.0))
			if on:
				if XTianqiSkillCategory.panel_v2_on():
					check("page.on.sections", card.fold and card.sections.size() == 1 and str(card.sections[0].get("tag", "")) == "skill_kv" and not (card.sections[0].get("kv_rows", []) as Array).is_empty(), card.sections)
				else:
					check("page.on.sections", card.fold and card.sections.size() >= 3 and str(card.sections[0].title) == "基本信息", card.sections.map(func(x): return x.title))
			else:
				check("page.off.unchanged", not card.fold and card.sections.size() == 1 and str(card.sections[0].title) == "" and str(card.sections[0].rows) == str(want_rows) and str(card.desc) == "",
					[card.sections, want_rows])
		page.queue_free()
		await frames(2)
	XHelpCard.SECTIONS = true
	XTianqiSkillLevel.ENABLED = true
