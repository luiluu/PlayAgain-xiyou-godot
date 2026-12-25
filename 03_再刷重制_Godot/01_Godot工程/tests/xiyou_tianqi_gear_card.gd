extends Node
## 【cc·T907·未经审查】启封装备卡专项（D535）：按来源分段、数字在前、成色凡玄天、列表和卡同一个数、商人分页不丢行；西游档一字不变。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const C := preload("res://modes/xiyou/core/tianqi_gear_card.gd")
var passed := 0
var total := 0


func _check(n: String, ok: bool, got = "") -> void:
	total += 1
	passed += 1 if ok else 0
	if not ok:
		print("✗ ", n, " ", str(got).left(600))


func _ready() -> void:
	_run.call_deferred()


func _item(s: XState, kind: String, id: int, aff := []) -> Dictionary:
	var it := XGear.create(kind, id, s)
	it["instanceId"] = "gc_%s%d" % [kind, id]
	it["tianqi_affixes"] = aff.map(func(x): return {"key": x[0], "tier": 4, "grade": x[1], "extra": {}})
	return it


func _sec(d: Dictionary, tag: String) -> Dictionary:
	for q in d.sections:
		if str(q.get("tag", "")) == tag:
			return q
	return {}


func _run() -> void:
	var kit := Kit.new("tianqi_gear_card")
	XConfig.ensure_loaded()
	XUiSkin.FORCE = true
	var s := Kit.new_game()
	XState.current = s
	_card(s)
	_rename()
	var rs := XStatText.runs("〔吸〕天·生命 +12%")
	_check("洗词条里的成色字同色", rs.size() == 2 and rs[0] == [3, 4, XTianqiAffixText.grade_color("perfect")] and XStatText.runs("玄·魔抗 +10%")[0][2] == XTianqiAffixText.grade_color("fine"), rs)
	_check("列表小标", XTianqiAffixText.item_summary_tags(_item(s, "armor", XYunshang.ROBE_FIRST, AFF)).has("天"), XTianqiAffixText.item_summary_tags(_item(s, "armor", 4012, AFF)))
	_code_fx()
	_numbers()
	_layout()
	_pages(s)
	await _fold()
	await _list(s)
	_qiyin(s)
	_robe(s)
	await _slots(s)
	await _bag(s)
	_xiyou()
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


## 技能动作、公共事件里写着「装着这件就……」的，原句带多一段、再次释放这类话时，卡上必须有这句（从数据库反查，漏登记会红）
func _code_fx() -> void:
	var used := {}
	var rx := RegEx.create_from_string("has(Armor|Weapon)\\(\\$data\\w+\\[(\\d+)\\]")
	for table in ["Skills", "CommonEvents"]:
		for r in XDB.table(table):
			if r is Dictionary:
				for m in rx.search_all(JSON.stringify(r)):
					used["%s:%s" % [m.get_string(1).to_lower(), m.get_string(2)]] = true
	for kind in C.CODE_FX:
		for id in C.CODE_FX[kind]:
			used["%s:%d" % [kind, id]] = true
	var fx := RegEx.create_from_string(C.CODE_FX_RX)
	var strip := RegEx.create_from_string("[^\\x{4e00}-\\x{9fff}0-9]")
	var txt := RegEx.create_from_string("text=(.*?) size")
	var col := RegEx.create_from_string("\\\\c\\[\\d+\\]")
	var bad := []
	var hit := 0
	for k in used:
		var kind := str(k).get_slice(":", 0)
		var rec: Dictionary = XGear.template(kind, int(str(k).get_slice(":", 1)))
		if rec.is_empty():
			continue
		var bag := ""
		for sec in XHelpCard.skin_card_data(XHelpCard.content(rec, kind), rec).sections:
			for r in sec.get("kv_rows", []):
				bag += str(r.text)
		bag = strip.sub(bag, "", true)
		for t in txt.search_all(str(XTianqiGear.stat_list([rec])[0].get("note", ""))):
			var ln := col.sub(t.get_string(1), "", true)
			var m := fx.search(ln)
			if m == null or ln.begins_with("套装"):
				continue
			hit += 1
			if not bag.contains(strip.sub(m.get_string(0), "", true)):
				bad.append([k, ln])
	_check("按装备判断的效果一句不少", bad.is_empty() and hit >= 17, [hit, bad])


const AFF := [["mmp", "normal"], ["mdf", "fine"], ["mhp", "perfect"], ["luk", "normal"], ["hrg", "fine"], ["reaction", "fine"], ["cri", "normal"]]


func _card(s: XState) -> void:
	var it := _item(s, "armor", 4012, AFF)
	var d := XSkinItemPage.card_data(it)
	var tags: Array = d.sections.map(func(q): return str(q.get("tag", "")))
	_check("四段次序", tags.slice(0, 4) == ["base", "gear_own", "gear_affix", "gear_suit"], tags)
	_check("不写段名", d.sections.all(func(q): return str(q.get("title", "")) == ""))
	var own: Array = _sec(d, "gear_own").nums.map(func(q): return str(q.num) + " " + str(q.name))
	_check("固有加成次序和写法", own == ["+35% 暴击率", "+20% 爆伤", "+35% 命中", "+35% 反击", "+2% 全系伤害", "+12% 1～45 级、三阶技能"], own)
	var af: Array = _sec(d, "gear_affix").nums
	_check("词条按天玄凡排，同成色照原次序", af.map(func(q): return str(q.key)) == ["mhp", "mdf", "hrg", "reaction", "mmp", "luk", "cri"], af.map(func(q): return q.key))
	_check("小方块写成色字", af.map(func(q): return str(q.tag)) == ["天", "玄", "玄", "玄", "凡", "凡", "凡"])
	_check("数字提前，没写号的补加号", str(af[2].num).begins_with("+") and str(af[2].name) == "每回合回复最大生命", af[2])
	_check("没有数字打头的照原句", str(af[3].num) == "" and str(af[3].name).contains("每回合有") and str(af[3].name).contains("概率多行动一次"), af[3])
	_check("卡上不再写成色前缀", af.all(func(q): return not str(q.name).contains("玄·") and not str(q.name).contains("天·")))
	_check("词条的暴击率和固有同名", str(af[6].name) == "暴击率", af[6].name)
	var tip: Dictionary = af[0].tip
	_check("点词条看三种成色的数", tip.kv_rows.map(func(q): return str(q.label)) == ["凡", "玄", "天"] and tip.kv_rows.map(func(q): return q.text).size() == 3 and tip.kv_rows[0].text != tip.kv_rows[2].text and str(tip.kind).contains("四阶") and str(tip.kind).contains("天"), tip)
	_check("成色色同技能档次", af[0].tag_color == Color(str(XTianqiSkillCategory._ensure().tiers.tianji.color)) and af[1].tag_color == Color(str(XTianqiSkillCategory._ensure().tiers.xuanji.color)), af[0].tag_color)
	_check("弹窗走牌上的小弹窗", XSkinCard.tips.get(XSkinCard.tip_id(tip)) == tip)
	_check("名目按属性色", af[0].spans[0][1] == XStatText.COLORS.hp and _sec(d, "gear_own").nums[0].spans[0][1] == XStatText.COLORS.cri)
	var groups := {}
	for q in d.sections:
		for r in q.get("nums", []) + q.get("kv_rows", []):
			groups[str(r.group)] = true
	_check("每项带来源", groups.keys().all(func(g): return C.GROUPS.has(g)) and groups.has("固有加成") and groups.has("随机词条") and groups.has("套装"), groups.keys())
	var flat := C.flat_rows(it)
	_check("展开页也分段（属性、固有、词条、套装、背景、完整规则）", flat[0].has("cells") and flat.filter(func(r): return r.has("sep")).size() == 5 and not flat[-1].has("sep"), flat.map(func(r): return r.keys()))
	C.ENABLED = false
	_check("开关能退回", not XSkinItemPage.card_data(it).sections.any(func(q): return str(q.get("tag", "")).begins_with("gear_")))
	C.ENABLED = true


## 七印装备跟别的装备一个排法；头上那行「成色」不写；每一件毕业武器、神器的句子都要在卡上
func _qiyin(s: XState) -> void:
	var rng := XRandomStream.create("0123012301230123", "qiyin")
	var g3 := ["putong", "ji", "shangpin"]
	var mk := func(part: String) -> Dictionary: return XTianqiQiyinEquip.make({"kind": "set", "seal": "bai", "part": part, "true_seal": part == "head", "grades": g3}, "jianxian", rng)
	var a := s.actor(1)
	var keep := a.equips.duplicate()
	for part in ["body", "hands"]:
		var w: Dictionary = mk.call(part)
		a.equips[a.equip_slots().find(int(w.etypeId))] = w
	var head: Dictionary = mk.call("head")
	var d := XSkinItemPage.card_data(head, true, a)
	var tags: Array = d.sections.map(func(q): return str(q.get("tag", "")))
	_check("七印套装件分段", tags == ["base", "gear_affix", "gear_suit"], tags)
	_check("七印小字", str(d.subtitle).begins_with("白印 · 七印套装 · 真印 · 神话 · ") and str(d.subtitle).ends_with("级"), d.subtitle)
	var all := JSON.stringify(d.sections.map(func(q): return [q.get("nums", []).map(func(r): return str(r.num) + str(r.name)), q.get("kv_rows", q.get("rows", [])).map(func(r): return r.text)]))
	_check("七印不写成色行、不带成色前缀", not all.contains("成色") and not all.contains("天·") and not all.contains("玄·"), all)
	var af: Array = _sec(d, "gear_affix").nums
	_check("七印词条有方块、按天玄凡", af.map(func(q): return str(q.get("tag", ""))) == ["天", "玄", "凡"], af.map(func(q): return q.get("tag")))
	var su: Array = _sec(d, "gear_suit").kv_rows
	_check("七印套装写已穿几件", str(su[0].text).ends_with("3/6") and str(su[1].text) == "腰、裤、鞋" and su.slice(2).map(func(r): return bool(r.dim)) == [false, false, true], su)
	a.equips[a.equip_slots().find(int(head.etypeId))] = mk.call("head")
	_check("换同一部位不多算一件", str(C.qiyin_suit_rows(head, a)[0].text).ends_with("3/6"))
	_check("没有穿的人只写共几件", str(C.qiyin_suit_rows(head, null)[0].text).ends_with("共 6 件"))
	a.equips = keep
	var bad := []
	var n := [0]
	var put := func(it: Dictionary, want: Array) -> void:
		var got := "".join(PackedStringArray(C.build(it).rows.map(func(r): return C._bare(str(r.text)))))
		for fx in want:
			n[0] += 1
			if not got.contains(C._bare(C.group_nums(C._clean(str(fx.text))))):
				bad.append([it.name, fx.text, got])
	for w in XTianqiQiyinGear.weapons():
		for t in [w.get("type")] if w.get("type") != null else ["sword"]:
			var tn := str(XTianqiQiyinEquip.weapon_type(str(t)).get("name", "剑"))
			var it: Dictionary = XTianqiQiyinEquip.make({"kind": "weapon", "seal": w.seal, "wtype": tn, "true_seal": true, "grades": g3}, "jianxian", rng)
			if it.is_empty():
				bad.append([w.key, "造不出来"])
				continue
			var zg := str(it.qiyin.key) == XTianqiQiyinEffects.ZHIGE_KEY
			var eff: Array = (XTianqiQiyinGear.school(w.seal).mark + XTianqiQiyinGear.weapon(str(it.qiyin.key)).effects).filter(func(x): return str(x.code) != "random_unique").map(func(x): return XTianqiQiyinEffects.zhige_fx(x) if zg else x)
			put.call(it, eff.filter(func(x): return not x.is_empty()) + XTianqiQiyinGear.school(w.seal).true_extra)
	for af2 in XTianqiQiyinGear.artifacts():
		put.call(XTianqiQiyinEquip.make_artifact(str(af2.key)), af2.effects + af2.get("costs", []))
	_check("毕业武器、神器一句不少", bad.is_empty() and n[0] >= 40, [n, bad])


## 天衣：常驻在前、唤醒在后，词条是方块行
func _robe(s: XState) -> void:
	var bad := []
	for id in range(XYunshang.ROBE_FIRST, XYunshang.ROBE_END):
		var it := _item(s, "armor", id, AFF)
		var d := XSkinItemPage.card_data(it)
		var rows: Array = _sec(d, "gear_kv").get("kv_rows", [])
		var heads := rows.map(func(r): return str(r.head)).filter(func(x): return x in ["常驻", "唤醒"])
		if heads != ["常驻", "唤醒"] or _sec(d, "gear_affix").get("nums", []).size() != 7 or rows.any(func(r): return str(r.text).contains("特效")):
			bad.append([id, heads, rows.map(func(r): return r.text)])
	_check("天衣常驻、唤醒、七条词条", bad.is_empty(), bad.slice(0, 2))
	var g := XSkinGearDetail.new()
	add_child(g)
	g.set_data(_item(s, "armor", XYunshang.ROBE_FIRST, AFF), null, null, false)
	_check("天衣展开页词条不写两遍", not g._rows.any(func(r): return str(r.get("text", "")).contains("随机词条")), g._rows.map(func(r): return r.get("text")))
	g.queue_free()


## 洗词条、吸取、熔炼：每条行首一个方块（凡也有），次序就是槽位次序
func _slots(s: XState) -> void:
	s.party = [1]
	s.gold = 9999999
	s.gear.clear()
	var it := _item(s, "armor", 4012, AFF)
	s.gear.append(it)
	var ws := XAlienWorkshop.new()
	ws.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ws)
	for k in 4:
		await get_tree().process_frame
	for i in ws.skin_tabs.size():
		if str(ws.skin_tabs[i][0]).begins_with("装备重铸"):
			ws.skin_tab = i
			ws._skin_tab_name = str(ws.skin_tabs[i][0])
	ws.render(true)
	for k in 4:
		await get_tree().process_frame
	var lines: Array = ws.find_children("*", "", true, false).filter(func(c): return c is XSkinNumRows.Line and not c.is_queued_for_deletion())
	_check("洗词条每条有方块、按槽位", lines.map(func(c): return str(c.item.tag)) == ["凡", "玄", "天", "凡", "玄", "玄", "凡"] and lines.map(func(c): return str(c.item.key)) == AFF.map(func(x): return x[0]), lines.map(func(c): return c.item.get("tag")))
	_check("洗词条行有高度、不带文字前缀", not lines.is_empty() and lines.all(func(c): return c.size.y >= 20.0 and not str(c.item.name).contains("·")), lines.map(func(c): return c.size))
	ws.queue_free()
	await get_tree().process_frame
	var lb := XTianqiQiyinEquip.melt_label({"key": "mhp", "grade": "normal"})
	var t := XMVText.new(XMVText.convert_escapes(lb))
	t.run()
	_check("熔炼选条行首是方块", t.glyphs[0].get("grade", "") == "normal" and XMVText.plain(lb).ends_with("生命") and XMVText.plain(lb).begins_with("+"), [lb, XMVText.plain(lb)])


## 背包：16:9 一列、名字写全；宽屏两列也写全
func _bag(s: XState) -> void:
	for w in [Vector2i(1280, 720), Vector2i(1560, 720)]:
		get_window().content_scale_size = w
		get_window().size = w
		var p := XItemScene.new()
		add_child(p)
		for k in 4:
			await get_tree().process_frame
		p._cat = 3
		p._refresh()
		await get_tree().process_frame
		var l: XSkinList = p.skin.list
		var cell := l.cell_rect(0).size.x
		var f := XUiSkin.font("body")
		var room := cell - 28.0 - l.icon_size - 10.0 - XSkinList.RIGHT_GAP - XUiSkin.font("num").get_string_size("1/9,999", HORIZONTAL_ALIGNMENT_LEFT, -1, l.right_size).x
		_check("背包 %d 宽放得下八个字" % w.x, room >= f.get_string_size("不死蚩尤盔甲甲甲", HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x, [room, l.columns, l.size])
		_check("背包 %d 数量照旧" % w.x, l.items.size() > 0 and str(l.items[0].right) == "1/9,999" and l.columns == p.skin.columns, l.items.size())
		if w.x == 1280:  # 穿在身上的那件：套装写穿着它的人穿了几件
			var a := s.actor(1)
			var keep := a.equips.duplicate()
			var on := XTianqiQiyinEquip.make({"kind": "set", "seal": "bai", "part": "body", "grades": ["ji", "ji", "ji"]}, "jianxian", XRandomStream.create("0123012301230123", "qiyin"))
			a.equips[a.equip_slots().find(int(on.etypeId))] = on
			p._index = maxi(0, p.entries().find_custom(func(e): return e.get("owner") != null and XTianqiQiyinEquip.is_qiyin(e.rec)))
			p._mode = "list"
			p._refresh()
			_check("背包里穿着的写已穿几件", _sec({"sections": p.skin.card.sections}, "gear_suit").get("kv_rows", [{"text": ""}])[0].text == "胜而又胜　1/6", _sec({"sections": p.skin.card.sections}, "gear_suit"))
			a.equips = keep
			p._mode = "category"
		p._cat = 0
		p._refresh()
		_check("物品页签还是两列 %d" % w.x, l.columns == 2)
		p.queue_free()
		await get_tree().process_frame


func _rename() -> void:
	_check("成色三个名字", ["normal", "fine", "perfect"].map(func(g): return XTianqiAffixText.grade_name(g)) == ["凡", "玄", "天"])
	_check("七印成色", ["putong", "shangpin", "ji"].map(func(g): return XTianqiQiyin.grade_name(g)) == ["凡", "玄", "天"])
	_check("长句前缀", XTianqiAffixText.line("mhp", 4, "perfect").begins_with("天·") and XTianqiAffixText.line("mhp", 4, "fine").begins_with("玄·") and not XTianqiAffixText.line("mhp", 4, "normal").contains("·"))
	var bad := []
	for e in XTianqiAffixText.data().affixes:
		if RegEx.create_from_string("暴击(?![率时伤])|命中率").search(str(e.line).replace("暴击闪避", "").replace("被暴击时", "")) != null:
			bad.append(e.line)
	_check("词条行名目统一", bad.is_empty(), bad)
	_check("品质的普通没改", str(XUiSkin.QUALITY_NAMES[0]) == "普通")


func _numbers() -> void:
	var one := C.num_item({"label": "承伤", "text": "每段 −1500", "key": "flat"})
	_check("数字千分位", one.num == "−1,500" and one.name == "每段承伤", one)
	_check("相同破防标签只算一次", is_equal_approx(float(C._collect({"traits": [], "note": "<DepassiveHarmRe01:8%><DepassiveHarmRe01:8%>", "meta": {}})["pen:1"]), 0.08))
	var rows := C.stat_rows({"el:1": 0.1, "el:2": 0.1, "el:3": 0.1, "el:4": 0.1, "el:5": 0.1, "el:6": 0.1, "el:7": 0.1, "el:8": 0.1, "el:9": 0.1, "el:10": 0.05})
	_check("全系不吞掉治疗", rows.any(func(r): return r.label == "治疗" and r.text == "+5%") and rows.any(func(r): return r.text == "全系 +10%"), rows)


func _layout() -> void:
	var f := XUiSkin.font("body")
	var items := [{"num": "+35%", "name": "暴击率"}, {"num": "+20%", "name": "爆伤"}, {"num": "+12%", "name": "1～45 级、三阶技能"}, {"num": "+8%", "name": "火焰、寒冰、雷电、大地、自然伤害无视双抗，再长也要折行写完"}]
	for w in [150.0, 220.0, 360.0, 900.0]:
		var got := {}
		var over := []
		for line in XSkinNumRows.layout(items, 2, w, 17, f):
			for p in line:
				var t := "".join(PackedStringArray(p.spans.map(func(q): return str(q[0])))).substr(p.from, p.to - p.from)
				got[p.item.name] = str(got.get(p.item.name, "")) + t
				if p.x + p.nx + f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x > w + 17.0:
					over.append(t)
		_check("宽 %d 不截断" % w, items.all(func(q): return str(got.get(q.name, "")).replace(" ", "") == str(q.name).replace(" ", "")), got)
		_check("宽 %d 不出界" % w, over.is_empty(), over)
	_check("宽的两个一排", XSkinNumRows.layout(items.slice(0, 2), 2, 360.0, 17, f).size() == 1)
	_check("窄的一排一个", XSkinNumRows.layout(items.slice(0, 2), 2, 150.0, 17, f).size() == 2)


func _pages(s: XState) -> void:
	var d := XSkinItemPage.card_data(_item(s, "armor", 4012, AFF))
	var probe := XSkinCard.new()
	probe.pad = 0.0
	var measure := func(secs):
		probe.sections = secs
		return probe.natural_height(320.0)
	var all := func(secs: Array) -> Array:
		var out := []
		for q in secs:
			out.append_array(q.get("cells", []).map(func(c): return str(c)))
			out.append_array(q.get("nums", []).map(func(c): return str(c.num) + str(c.name)))
			out.append_array(q.get("kv_rows", q.get("rows", [])).map(func(c): return str(c.text)))
		return out
	var pages := C.pack_pages(d.sections, 200.0, measure)
	var joined := []
	for p in pages:
		joined.append_array(all.call(p))
	_check("分页不丢不重", joined == all.call(d.sections) and pages.size() > 2, [pages.size(), joined.size()])
	_check("每页不超高", pages.all(func(p): return float(measure.call(p)) <= 200.0 or all.call(p).size() <= 2))
	probe.free()


## 商店、仓库、打造这类页：装备卡放不下时能展开看全；换成别的牌就还原
func _fold() -> void:
	var page := XSkinTemplatePage.new()
	add_child(page)
	await get_tree().process_frame
	page.set_card(XSkinItemPage.card_data(XGear.template("armor", 4012)))
	page.card.size = Vector2(320, 300)
	page.card.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("装备卡开折叠", page.card.fold)
	page.set_card({"title": "别的"})
	_check("换别的牌还原", not page.card.fold)
	page.card.fold = true
	page.set_card(XSkinItemPage.card_data(XGear.template("armor", 4012)))
	page.set_card({"title": "别的"})
	_check("页面自己开的折叠不动", page.card.fold)
	page.queue_free()
	await get_tree().process_frame


func _list(s: XState) -> void:
	s.gear.clear()
	s.party = [9]
	var a := s.actor(9)
	a.change_level(80)
	var ids := []
	for i in range(1, XDB.table("Armors").size()):
		var t := XGear.template("armor", i)
		if not t.is_empty() and int(t.get("etypeId", 0)) in a.equip_slots() and int(t.get("etypeId", 0)) == 4 and a.can_equip(t) and not C.base_params(t).is_empty() and float(C.base_params(t)[0]) > 1000.0:
			ids.append(i)
	for i in ids.slice(0, 30):
		s.gear.append(_item(s, "armor", i, [["mhp", "perfect"]]))
	var page := XEquipScene.new()
	add_child(page)
	for k in 6:
		await get_tree().process_frame
	page._slot = a.equip_slots().find(4)
	page._mode = "item"
	page._cand_rev += 1
	page._item_index = 0
	page._refresh()
	await get_tree().process_frame
	var bad := []
	var n := 0
	for i in mini(5, page.candidates().size() - 1):
		page._item_index = i
		page._refresh()
		var row: Dictionary = page.skin.list.items[i + 1]
		var rec: Dictionary = page.candidates()[i].rec
		var mp := XSkinEquipPage.main_param(rec)
		var cmp := {}
		for q in page.skin.card.sections:
			for r in q.get("cmp", []):
				cmp[str(r[0])] = r
		var r: Array = cmp.get(C.PARAM[mp], ["", "", 0])
		n += 1
		if row.right != "+" + str(r[1]) or row.right2.trim_prefix("▲").trim_prefix("▼") != (XMenu._group(absi(int(r[2]))) if int(r[2]) != 0 else ""):
			bad.append([rec.name, row.right, row.right2, r])
	_check("列表和卡同一个数、带千分位", n >= 3 and bad.is_empty(), [n, bad])
	var list: XSkinList = page.skin.list
	if list.items.size() > list.visible_rows() + 2:
		list.scroll_to(list.items.size())
		await get_tree().process_frame
		await get_tree().process_frame
		_check("滚到底也补上变化", not list.items[-1].has("delta_param"), list.items[-1].keys())
	else:
		_check("滚到底也补上变化（候选不够一屏）", false, list.items.size())
	page.queue_free()
	await get_tree().process_frame


func _xiyou() -> void:
	XState.current = XState.new_game_blank()
	_check("西游档不走", not C.on() and not XTianqi.active(XState.current))
	var diff := []
	for i in range(1, 400, 7):
		var t := XGear.template("armor", i)
		if t.is_empty():
			continue
		C.ENABLED = true
		var x := str(XSkinItemPage.card_data(t).sections)
		C.ENABLED = false
		if x != str(XSkinItemPage.card_data(t).sections) or x.contains("nums"):
			diff.append(i)
	C.ENABLED = true
	_check("西游档卡面不变", diff.is_empty(), diff)
	_check("西游档属性名不变", C.param_names() == XDB.system().terms.params)
