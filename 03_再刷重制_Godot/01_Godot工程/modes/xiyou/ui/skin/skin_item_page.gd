class_name XSkinItemPage
extends XSkinTemplatePage
## 【cc·天启篇·未经审查】物品页新布局（界面风格提案 v0.7「物品」；套 XSkinTemplatePage 的手动用法）。
## 只管「怎么摆、怎么画」：状态机、物品使用、升级、宝珠、批量服用、藏宝图、检索这些全部还是 XItemScene 原来的代码
## （同一套 _mode／_cat／_index…），这一页每次 _refresh 后 sync() 按状态重画，按键和点击翻译成同样的状态变化。
## - 左：分类小环（五类，名字带数量；环心写当前类的件数）。
## - 中：两列直列表，一屏 10 行×2＝20 项、行高 48；名字品质色、右侧「×数量」（装备写序号或穿戴者），新物品左上角「新」角标；
##   列表底下「第 a / b 页」。升级、镶嵌时列表换成材料／宝珠（不能用的变暗）。
## - 右：详情牌——图标、名字、「类别 · 持有 n」、说明；药物写「效果」「用法」；对队友用的写「给谁用」四人量条和预估回多少；
##   装备、技能书等照说明卡的行（XHelpCard）列在牌里。确定后在牌底弹操作菜单（使用、升级、镶嵌孔、置顶、出售锁定）；
##   选人在「给谁用」里选（全体对象整队选中）。
## - 批量服用、藏宝图数量窗、检索面板、遗忘页沿用旧窗口（新皮肤下也换了黑面板），宽屏时数量窗水平居中。
## 新皮肤关着时 XItemScene 不建这一页，旧页一行不变。

var scene: XItemScene
var _syncing := false
var _list_key := []
var _count_key := []
var _counts: Array = []
## 分类环的占位图标（物品、消耗品、武器、护甲、重要物品；美术出了再换）
const CAT_ICONS := {"item": 116, "consumable": 1725, "weapon": 160, "armor": 9, "keyItem": 384}
const OCCASION_TEXT := ["通用", "仅战斗", "仅菜单", "不可用"]
## T954：学习类物品（code 43）在背包选中时先完整展示所学技能说明（按技能面板口径，超长走 Y 详情折叠展开），
## 点「使用」后才展开选角色栏，选人时标明「已学会」或「不能学」及原因，学完退回列表。false＝回到旧布局（可回退）
static var BOOK_DEFER_TARGETS := true


func _init(s: XItemScene) -> void:
	scene = s
	name = "SkinItemPage"
	title = "物品"
	group_key = "items"
	columns = 2
	row_height = XUiSkin.ROW_H_ITEMS
	auto_nav = false
	hint_list = [["确定", "选择"], ["取消", "返回"], ["X", "检索排序"]]


func _ready() -> void:
	super()
	ring.changed.connect(_on_ring_changed)
	ring.activated.connect(_on_ring_clicked)
	list.index_changed.connect(_on_list_index)
	list.activated.connect(_on_list_click)
	menu.index_changed.connect(func(i):
		if not _syncing and scene._mode == "action":
			scene._act = i
			scene._refresh())
	menu.activated.connect(func(i):
		if scene._mode == "action":
			var mr := menu.cell_rect(i)
			var mg := Rect2(menu.get_global_transform() * mr.position, mr.size) if menu.is_inside_tree() else mr
			scene._click_ok()
			if scene._mode == "actor" and BOOK_DEFER_TARGETS and _defers(scene._item):
				targets.arm_click_guard(0.35, mg.grow(8.0)))
	targets.index_changed.connect(func(i):
		if not _syncing and scene._mode == "actor":
			scene._actor = i
			XSound.system(0)
			scene._refresh())
	targets.activated.connect(func(_i):
		if scene._mode == "actor":
			scene._click_ok())
	card.button_pressed.connect(_on_card_button)
	gui_input.connect(_on_gui)
	mouse_filter = Control.MOUSE_FILTER_PASS


## T366 R10：「给谁用」跟着说明往上贴（说明、效果、用法写完空一格就是它），不再沉在牌底留一大截空；按钮仍在牌底。
## 说明多到放不下时仍贴在牌底上方（同旧位置），所以只会比旧位置高、不会更低。T366_V1 关＝照旧贴牌底
func _place_targets() -> void:
	super()
	if card == null or targets == null or not targets.visible or card.size.x < 100.0:
		return
	var defer_actor := BOOK_DEFER_TARGETS and scene != null and scene._mode == "actor" and _is_book(scene._item)
	if defer_actor:
		# T954 P3-1：学习类物品展开选角色时让出牌底「使用」按钮原位，避免连点「使用」直接落在末位人名行上
		var btn_slot := card.button_h + XUiSkin.GRID
		var h := XSkinTargetList.height_for(targets.rows.size())
		card.reserve_bottom = h + btn_slot + XUiSkin.GRID
		var bottom := card.size.y - card.pad - btn_slot
		targets.position = Vector2(card.pad, maxf(bottom - h, 0.0))
		targets.size = Vector2(card.size.x - card.pad * 2, h)
		card.queue_redraw()
		return
	if not XSkinList.T366_V1:
		return
	var end_y := card.natural_height(card.size.x) - card.pad - (XSkinCard.BUTTON_H + XUiSkin.GRID if not card.buttons.is_empty() else 0.0) - card.reserve_bottom
	targets.position.y = minf(targets.position.y, maxf(end_y + XUiSkin.PAD, 0.0))


## 旧窗口里还在用的（数量窗、藏宝图）在宽屏时往右挪的距离；点击坐标同样减回去
func legacy_offset() -> Vector2:
	return Vector2(roundf((layout.view_size().x - 1280.0) / 2.0), 0) if layout != null else Vector2.ZERO


# ---- 按状态重画 ----

func sync() -> void:
	if layout == null:
		return
	_syncing = true
	var sc := scene
	for w in [sc.cat_win, sc.status_win, sc.list_win, sc.info_win, sc.actor_win]:
		w.visible = false
	if sc.gear_detail != null:
		sc.gear_detail.set_visible(false)
	if sc.toolbar != null:
		sc.toolbar.visible = false
	sc.help_card.visible = false
	var off := legacy_offset()
	sc.bulk_win.position = XItemScene.BULK_RECT.position + off
	sc.treasure_win.position = XItemScene.TREASURE_RECT.position + off
	visible = sc.power_page == null and sc.search_panel == null
	var mode := sc._mode
	_sync_categories()
	_sync_list(mode)
	_sync_card(mode)
	match mode:
		"category":
			set_focus("ring")
		"list", "upgrade", "augment":
			set_focus("list")
		"action":
			_sync_menu()
		"actor":
			set_focus("targets")
	if mode != "action":
		close_menu()
	match mode:
		"category", "list":
			set_hint_list([["确定", "选择"], ["取消", "返回"], ["X", "检索宝珠" if sc.can_search_orbs() else "检索排序"]])
		_:
			set_hint_list([["确定", "选择"], ["取消", "返回"]])
	_syncing = false


func _cat_counts() -> Array:
	var s := XState.current
	var key := [s.get_instance_id(), s.items.size(), s.items.hash(), s.gear.size(), s.party.duplicate(), XAlienHide.active()]
	if key == _count_key:
		return _counts
	_count_key = key
	_counts = []
	for c in XShop.CATEGORIES:
		var sym: String = c[1]
		var n := 0
		if sym in ["item", "consumable", "keyItem"]:
			for k in s.items:
				var rec := XDB.rec("Items", int(k))
				if rec.is_empty() or s.item_count(int(k)) <= 0:
					continue
				var itype := int(rec.get("itypeId", 1))
				if (sym == "item" and itype == 1) or (sym == "keyItem" and itype == 2) or (sym == "consumable" and bool(rec.get("consumable", false))):
					n += 1
		else:
			n = XItemScene.bag_gear(sym).size()
			var seen := []
			for a in s.members():
				for e in a.raw_equip_list():
					if e.kind == sym and not seen.any(func(x): return is_same(x, e)):
						seen.append(e)
						n += 1
		_counts.append(n)
	return _counts


func _sync_categories() -> void:
	var counts := _cat_counts()
	var cats := []
	for i in XShop.CATEGORIES.size():
		var sym: String = XShop.CATEGORIES[i][1]
		cats.append({"key": sym, "name": XShop.CATEGORIES[i][0], "icon": CAT_ICONS.get(sym, 0), "count": counts[i]})
	if ring.items.size() != cats.size() or ring.items.map(func(x): return x.name) != cats.map(func(c): return "%s %d" % [c.name, c.count]):
		set_categories(cats, scene._cat)
	elif ring.index != scene._cat:
		ring.select(scene._cat)
	var sym: String = XShop.CATEGORIES[scene._cat][1]
	ring_center = [str(counts[scene._cat]), "件" if sym in ["weapon", "armor"] else "种"]
	ring.queue_redraw()


## 武器、护甲列表排几列：两列时一格放不下八个字的名字加「1/9,999」就改一列（16:9 的电脑屏；手机宽屏照旧两列）
func _gear_columns() -> int:
	if not XTianqiGearCard.on() or not XShop.CATEGORIES[scene._cat][1] in ["weapon", "armor"]:
		return 2
	var num := XUiSkin.font("num").get_string_size("1/9,999", HORIZONTAL_ALIGNMENT_LEFT, -1, list.right_size).x
	var need := 14.0 + list.icon_size + 10.0 + list.font_size * 8.0 + XSkinList.RIGHT_GAP + num + 14.0
	return 2 if list.size.x / 2.0 >= need else 1


func _sync_list(mode: String) -> void:
	columns = _gear_columns() if not mode in ["upgrade", "augment"] else 2
	if list.columns != columns:
		list.columns = columns
	var rows := []
	var idx := 0
	var sc := scene
	match mode:
		"upgrade":
			list_title = "升级材料"
			for d in sc.materials():
				var ok := XGearUpgrade.reason(sc._item, d.rec, int(d.count)) == ""
				rows.append(_row(d.rec, XItemRow.right_text(d), not ok))
			idx = sc._up_index
		"augment":
			list_title = "镶嵌宝珠"
			for d in sc.augments():
				if d.rec.is_empty():
					var t := str(XDB.plugin("YEP_X_AttachAugments").get("Remove Augment", "\\i[1348]取下镶嵌物"))
					rows.append({"text": _strip(t), "icon": _first_icon(t)})
				else:
					rows.append(_row(d.rec, XItemRow.right_text(d), not bool(d.enabled)))
			idx = sc._aug_index
		_:
			var filtered := (sc._symbol() == "item" and XTianqiOrbs.on() and sc.orb_query != "") or (not sc.gear_filter.is_empty() and sc._symbol() in ["weapon", "armor"])
			list_title = XShop.CATEGORIES[sc._cat][0] + ("（已筛选）" if filtered else "")
			for d in sc.entries():
				rows.append(_row(d.rec, XItemRow.right_text(d), false))
			idx = sc._index
	var key := [mode, sc._cat, rows.map(func(r): return [r.text, r.get("right", ""), r.get("color", XUiSkin.TEXT), r.get("disabled", false), r.has("badge"), r.get("icon_overlay"), r.get("tags", [])])]
	if key != _list_key:
		_list_key = key
		set_items(rows, clampi(idx, 0, maxi(rows.size() - 1, 0)))
	elif list.index != idx and idx < rows.size():
		list.select(idx)
	list_panel.queue_redraw()


func _row(rec: Dictionary, right: String, disabled: bool) -> Dictionary:
	var r := {"text": XQuality.list_name(rec), "icon": int(rec.get("iconIndex", 0)), "color": XGear.color(rec), "right": right, "disabled": disabled}
	var tags := XTianqiAffixText.item_summary_tags(rec)
	if not tags.is_empty():
		r["tags"] = tags
	var overlay := XTianqiJinranArt.overlay(rec, XState.current)
	if overlay != null:
		r.icon_overlay = overlay
	if XItemRow.shows_new(XState.current, rec) and not is_same(rec, scene._pending_seen):
		var tex := XItemRow.new_icon()
		if tex != null:
			r.badge = tex
	return r


static func _strip(t: String) -> String:
	return RegEx.create_from_string("(?i)(?:\\\\|\u001b)(?:[a-z]+\\[[^\\]]*\\]|[{}.|!><^$])").sub(XMVText.convert_escapes(t), "", true).strip_edges()


static func _first_icon(t: String) -> int:
	var m := RegEx.create_from_string("(?i)\\\\i\\[(\\d+)\\]").search(t)
	return int(m.get_string(1)) if m != null else 0


func _sync_menu() -> void:
	var rows := []
	var tq_orb := XTianqiOrbs.on()
	for a in scene._actions:
		var t := str(a.text)
		var r := {"text": _strip(t), "icon": _first_icon(t) if str(a.symbol) == "augment" else 0, "disabled": not bool(a.enabled)}
		if tq_orb and str(a.symbol) == "augment":
			var gem := XOrbs.gem_in_slot(scene._item, int(a.get("ext", -1)))
			var orb_col := XOrbs.orb_name_color(gem)
			if orb_col.a > 0.0:
				var slot_lbl := str(scene._item.augmentSlots[int(a.ext)]).replace("宝珠", "孔")
				r["prefix"] = slot_lbl + "："
				r["text"] = str(gem.get("name", ""))
				r["color"] = orb_col
		rows.append(r)
	var row_sig := func(arr: Array) -> Array:
		return arr.map(func(x): return [x.get("prefix", ""), x.text, x.get("color", XUiSkin.TEXT), x.get("icon", 0), x.get("disabled", false)])
	if focus != "menu" or row_sig.call(menu.items) != row_sig.call(rows):
		open_menu(rows, scene._act)
	elif menu.index != scene._act:
		menu.select(scene._act)


# ---- 详情牌 ----

var _cards := CardCache.new()


func _sync_card(mode: String) -> void:
	var sc := scene
	var rec := {}
	match mode:
		"list":
			rec = sc._current()
		"action", "actor":
			rec = sc._item
		"upgrade":
			rec = sc._material()
		"augment":
			rec = sc._augment_row().get("rec", {})
	if rec.is_empty() and mode == "augment" and not sc._augment_row().is_empty():
		# 停在「取下镶嵌物」那一行
		var t := str(XDB.plugin("YEP_X_AttachAugments").get("Remove Augment", "\\i[1348]取下镶嵌物"))
		var gem := XOrbs.gem_in_slot(sc._item, sc._aug_slot)
		var sub_txt := XOrbs.plain_name(int(gem.get("id", 0))) if XTianqiOrbs.on() and not XOrbs.spec_of(gem).is_empty() else _strip(XItemScene.augment_name(sc._item, sc._aug_slot))
		var orb_col := XOrbs.orb_name_color(gem)
		var sub_spans := [[sub_txt, orb_col]] if orb_col.a > 0.0 else []
		set_card({"icon": XUiSkin.icon(_first_icon(t)), "title": _strip(t), "subtitle": sub_txt, "subtitle_spans": sub_spans, "notice": ""})   # 孔里现在镶的（空孔写「- 空 -」）
		show_targets([])
		return
	if rec.is_empty():
		var n: int = _cat_counts()[sc._cat]
		set_card({"title": XShop.CATEGORIES[sc._cat][0], "subtitle": "%d %s" % [n, ring_center[1]] if n > 0 else "", "desc": "" if n > 0 else list.empty_text, "notice": ""})
		show_targets([])
		return
	var wearer = null   # 列表里穿在身上的那件：套装件数按穿着它的人数（T907）
	if mode == "list" and XTianqiGearCard.on():
		for e in sc.entries():
			if e.get("owner") != null and is_same(e.rec, rec):
				wearer = e.owner
	var d := _cards.card(rec, false, wearer)
	if mode in ["upgrade", "augment"]:
		XTianqiGemPower.dress_card(sc._item, rec, mode, sc._aug_slot, d)  # T164 镶嵌预览（期四开着才有）
	# 用完的提示（notifyBag）：光标没离开那一行就一直写在牌上（含动作菜单返回）
	d.notice = str(sc._notice.text) if (not sc._notice.is_empty() and mode in ["list", "action"] and sc._index == int(sc._notice.get("index", -1))) else ""
	var usable := mode in ["list", "action", "actor"] and not XItemMarks.is_gear(rec) and sc._usable(rec)
	if mode == "list" and usable:
		d.buttons = [{"text": "使用", "primary": true}]
	set_card(d)
	var learn := _is_book(rec)
	var defer := BOOK_DEFER_TARGETS and _defers(rec)
	var friend := usable and (mode == "actor" if defer else mode in ["list", "actor"])   # 操作菜单开着时牌底让给菜单；学习类物品点「使用」后才展开选角色栏
	if friend:
		show_targets(target_rows(rec), mode == "actor", mode == "actor" and int(rec.get("scope", 0)) in [8, 10], sc._actor if mode == "actor" else -1)
		targets.title = "选角色" if learn else "选目标"
	else:
		show_targets([])


## 牌面缓存（T907，每页一份）：来回切行不重排。只存启封装备的牌；钥匙是装备内容、看的人和存档里会改牌面的那几块，
## 换装、升级、镶嵌、洗词条都会让其中一样变，自然重排，不用谁来通知。取出来的是副本，页面随便改
class CardCache extends RefCounted:
	const CAP := 96
	var _env := []
	var _cards := {}
	var made := 0   # 实际排了几次（专项、计时用）

	func _init() -> void:
		XTianqiGearCard.warm()

	func card(rec: Dictionary, show_count := true, viewer = null, env := []) -> Dictionary:
		if not XTianqiGearCard.applies(rec):
			return XSkinItemPage.card_data(rec, show_count, viewer)
		if env.is_empty():
			env = XSkinItemPage.env_key()
		if env != _env or _cards.size() >= CAP:
			_env = env
			_cards.clear()
		var key := [rec.get("instanceId", rec.get("id", -1)), rec.hash(), show_count, XSkinItemPage.actor_key(viewer), XSkinItemPage.actor_key(XTianqiWeakCard.viewer)]
		if not _cards.has(key):
			made += 1
			_cards[key] = XSkinItemPage.card_data(rec, show_count, viewer)
		return (_cards[key] as Dictionary).duplicate(true)


## 这个人身上会改牌面的东西（技能等级、属性、套装件数都从这些来）
static func actor_key(a) -> Array:
	return [] if not (a is XActor) else [a.actor_id, a.class_id, a._lv, a.equips.hash(), a.skill_ids.hash(), a.state_ids.hash(), a.buffs.hash(), a.zhenqi.hash(), a.mastery_levels.hash()]


## 存档和设置里会改牌面的东西：变量（养成、层数）、开关、标记、队伍和每个人穿的
static func env_key() -> Array:
	XConfig.ensure_loaded()
	var s := XState.current
	if s == null:
		return [0, XConfig._values.hash()]
	return [s.get_instance_id(), s.variables.hash(), s.switches.hash(), s.flags.hash(), s.party.hash(), s.battle_slots.hash(), s.actor_advance.hash(), s.mv_param_plus.hash(),
		s.members().map(func(a): return a.equips.hash()), XHelpCard.scene_actor.get_instance_id() if XHelpCard.scene_actor != null else 0, XConfig._values.hash()]


## 物品／装备 → 详情牌数据（静态：别的页、测试直接用；背包列表已有 ×数量，传 show_count=false 省略重复）
static func card_data(rec: Dictionary, show_count := true, viewer = null) -> Dictionary:
	var s := XState.current
	var gear := XItemMarks.is_gear(rec)
	var kind := XHelpCard.kind_of(rec)
	var sub := []
	var sub_spans := []
	if gear:
		var q := XQuality.label(rec, kind) if XQuality.has_quality(rec) else ""
		if q != "":
			sub.append(q)
		var tname := _type_name(rec)
		if tname != "":
			sub.append(tname)
	else:
		var it := int(rec.get("itypeId", 1))
		var id := int(rec.get("id", 0))
		var orb_sp := XOrbs.spec_of(rec) if XTianqiOrbs.on() else {}
		var is_seal := XTianqiOrbs.on() and not XOrbs.seal_of(rec).is_empty()
		if not orb_sp.is_empty():
			var tname := XOrbs.tier_name(int(orb_sp.get("rank", 1)))
			var tcol := XOrbs.tier_color(int(orb_sp.get("rank", 1)))
			sub.append("宝珠")
			sub.append(tname)
			sub_spans = [["宝珠 · ", XUiSkin.TEXT_2], [tname, tcol]]
		else:
			sub.append("宝珠" if is_seal else ("重要物品" if it == 2 else ("消耗品" if bool(rec.get("consumable", false)) else "物品")))
		if show_count and s != null and id > 0:
			var cnt_txt := "持有 %d" % s.item_count(id)
			sub.append(cnt_txt)
			if not sub_spans.is_empty():
				sub_spans.append([" · " + cnt_txt, XUiSkin.TEXT_2])
	var d := {"icon": XUiSkin.icon(int(rec.get("iconIndex", 0))), "title": XQuality.list_name(rec), "title_color": XGear.color(rec),
		"subtitle": " · ".join(sub), "subtitle_spans": sub_spans, "desc": str(rec.get("description", "")).strip_edges(), "sections": []}
	if gear:
		d.desc = ""
		var overlay := XTianqiJinranArt.overlay(rec, s)
		if overlay != null:
			d.icon_overlay = overlay
		if XTianqiGearCard.applies(rec):  # T907：启封装备卡照技能面板排
			XTianqiGearCard.dress(d, rec, viewer)
			return d
		d.sections = XSkinTemplatePage.help_sections(XSkinTemplatePage.help_rows(XHelpCard.detail_rows(rec, 300.0)), rec)
		XTianqiSkinShow.dress_card(rec, d)   # 天启篇七印装备（3A，#82）：印、类别、真印
		var extra_rules := XTianqiAffixText.detail_rule_rows(rec) + XTianqiQiyinGear.detail_rule_rows(rec)
		if not extra_rules.is_empty():
			d["detail_sections"] = [{"title": "完整规则", "rows": extra_rules.map(func(t): return {"text": str(t), "color": XUiSkin.TEXT_2})}]
		return d
	var fx := effect_lines(rec)
	var lines := []
	if not fx.is_empty():
		lines.append({"left": "效果", "right_text": "、".join(fx)})
	var occ := int(rec.get("occasion", 0))
	if occ > 0 and occ < OCCASION_TEXT.size() and int(rec.get("itypeId", 1)) != 2 and not (occ == 3 and XTianqi.active(s)):  # T919 复核：启封的材料卡不写「不能使用」
		lines.append({"left": "用法", "right_text": OCCASION_TEXT[occ]})
	if not lines.is_empty():
		d.sections.append({"title": "", "rows": lines.map(func(l): return {"text": "%s　%s" % [l.left, l.right_text], "color": XUiSkin.TEXT})})
	# 技能书：所学技能的说明（启封新皮肤按技能面板口径排 kv_rows＋Y 详情折叠展开，不另造一套）
	var learn_ids: Array[int] = []
	for ef in rec.get("effects", []):
		if int(ef.get("code", 0)) == 43:
			var sid := int(ef.get("dataId", 0))
			if sid > 0 and not learn_ids.has(sid):
				learn_ids.append(sid)
	var tq_book := BOOK_DEFER_TARGETS and not learn_ids.is_empty() and XTianqi.active(s)
	var use_skill_panel := tq_book and XHelpCard.SECTIONS and XTianqiSkillCategory.on() and XTianqiSkillCategory.panel_v2_on()
	if tq_book:
		d["fold"] = true
	var book_details := []
	var book_hints := []
	for sid in learn_ids:
		var built := build_skill_section(sid, "", str(d.get("desc", "")), use_skill_panel, learn_ids.size() == 1, true)
		if built.is_empty():
			continue
		if not (built.get("cat_tag", {}) as Dictionary).is_empty() and learn_ids.size() == 1:
			d["category_tag"] = built.cat_tag
		var sec: Dictionary = built.get("sec", {})
		if sec.has("kv_rows") or sec.has("rows"):
			d.sections.append(sec)
		for ds in built.get("detail_sections", []):
			book_details.append(ds)
		for sh in built.get("state_hints", []):
			if not book_hints.has(sh):
				book_hints.append(sh)
	if not book_details.is_empty():
		d["detail_sections"] = book_details
	if not book_hints.is_empty():
		d["state_hints"] = book_hints
	# T956：走公共事件的非 code 43 秘籍（心法、元素转换书、小药丸、精通、前置技能书等 87 件）复用同一套技能面板与折叠展开
	if BOOK_DEFER_TARGETS and learn_ids.is_empty() and XTianqi.active(s):
		XTianqiSkinShow.dress_ce_book_card(rec, d)
	XTianqiSkinShow.dress_inlay_card(rec, d)   # T1009：宝珠、符石一类镶嵌物按部位写实际效果
	var st_secs := XTianqiSkinShow.item_state_secs(rec)   # T1009：药酒挂的状态给什么
	if not st_secs.is_empty():
		d.sections.append_array(st_secs)
		d["fold"] = true
	XTianqiSkinShow.dress_card(rec, d)   # 天启篇号卷（3A，#82）：效果、代价、获得、限制
	return d


## T954 / T956 共用：按技能面板口径把单招排成一个 XSkinCard 分节（kv_rows、比例消耗、类别标签、detail_sections、state_hints）
static func build_skill_section(sid: int, title_override := "", item_desc := "", use_panel := true, single := false, include_desc := true) -> Dictionary:
	var sk := XDB.rec("Skills", sid)
	if sk.is_empty():
		return {}
	var snm := str(sk.get("name", ""))
	var title_s := title_override if title_override != "" else (snm if snm.begins_with("《") else ("「%s」" % snm))
	var help := XHelpCard.content(sk, "skill", false, 300.0)
	if not use_panel:
		return {"name": snm, "sec": {"title": title_s, "rows": XSkinTemplatePage.help_rows(help)}, "cat_tag": {}, "detail_sections": [], "state_hints": []}
	var sd := XHelpCard.skin_card_data(help, sk, null)
	var cat_tag: Dictionary = sd.get("category_tag", {})
	var sec_kv := []
	var sec_rows := []
	if not cat_tag.is_empty() and not single:
		sec_kv.append({"label": "类型", "text": str(cat_tag.get("line", "")), "color": XUiSkin.TEXT_2})
	for ss in sd.get("sections", []):
		if ss is Dictionary and ss.has("kv_rows"):
			sec_kv.append_array(ss.kv_rows)
		elif ss is Dictionary and ss.has("rows"):
			sec_rows.append_array(ss.rows)
	if not sec_kv.any(func(k): return str(k.get("label", "")) == "消耗"):
		var cost_t := _skill_cost_text(sk)
		if cost_t != "":
			if not sec_kv.is_empty() and str(sec_kv[0].get("label", "")) == "冷却":
				sec_kv[0] = {"label": "消耗", "text": "%s　冷却 %s" % [cost_t, str(sec_kv[0].get("text", ""))], "color": XUiSkin.TEXT}
			else:
				sec_kv.push_front({"label": "消耗", "text": cost_t, "color": XUiSkin.TEXT})
	var sdesc := str(sd.get("desc", "")).strip_edges()
	if sdesc != "" and sdesc != item_desc and (include_desc or (sec_kv.is_empty() and sec_rows.is_empty())):
		sec_rows.append({"text": sdesc, "color": XUiSkin.TEXT_2})
	var sec := {"title": title_s}
	if not sec_kv.is_empty():
		sec["kv_rows"] = sec_kv
	if not sec_rows.is_empty():
		sec["rows"] = sec_rows
	return {"name": snm, "sec": sec, "cat_tag": cat_tag, "detail_sections": sd.get("detail_sections", []), "state_hints": sd.get("state_hints", [])}


static func _type_name(rec: Dictionary) -> String:
	var sys := XDB.system()
	if str(rec.get("kind", "")) == "weapon" or rec.has("wtypeId"):
		var arr: Array = sys.get("weaponTypes", [])
		var w := int(rec.get("wtypeId", 0))
		return str(arr[w]) if w > 0 and w < arr.size() else ""
	var arr2: Array = sys.get("armorTypes", [])
	var t := int(rec.get("atypeId", 0))
	return str(arr2[t]) if t > 0 and t < arr2.size() else ""


static func _learns(rec: Dictionary) -> bool:
	return rec.get("effects", []).any(func(e): return int(e.get("code", 0)) == 43)


static func _is_book(rec: Dictionary) -> bool:
	return _learns(rec) or (XTianqi.active(XState.current) and XTianqiSkinShow.is_ce_book(rec))


## 牌上字多、选角色栏要等点了「使用」才展开的：学习类，和写了效果的药酒、漆油（T1009，不然效果被名单盖住）
static func _defers(rec: Dictionary) -> bool:
	return _is_book(rec) or not XTianqiSkinShow.item_state_secs(rec).is_empty() or (XTianqi.active(XState.current) and not XGearUpgrade.rule(rec).is_empty())


## T954 P3-4：书牌不带角色时按数据库与备注补齐技能消耗（含比例耗蓝如 <MP Cost: 5%> →「最大魔法 5%」）
static func _skill_cost_text(sk: Dictionary) -> String:
	var nc := XBattleLogic.note_costs(sk)
	var parts := []
	var mp_flat := int(nc.get("mpCost", int(sk.get("mpCost", 0))))
	var mp_per := float(nc.get("mpCostPer", 0.0))
	if mp_flat > 0:
		parts.append("%d MP" % mp_flat)
	if mp_per > 0.0:
		parts.append("最大魔法 %s%%" % _trim_num(mp_per * 100.0))
	var tp_flat := int(nc.get("tpCost", int(sk.get("tpCost", 0))))
	var tp_per := float(nc.get("tpCostPer", 0.0))
	if tp_flat > 0:
		parts.append("%d TP" % tp_flat)
	if tp_per > 0.0:
		parts.append("最大 TP %s%%" % _trim_num(tp_per * 100.0))
	var hp_flat := int(nc.get("hpCost", 0))
	var hp_per := float(nc.get("hpCostPer", 0.0))
	if hp_flat > 0:
		parts.append("%d HP" % hp_flat)
	if hp_per > 0.0:
		parts.append("最大生命 %s%%" % _trim_num(hp_per * 100.0))
	return "、".join(PackedStringArray(parts))


## 效果一句话：回复生命 500、回复魔法 30%、学会技能「割裂」、附加／解除「状态」（别的效果不写，详情看说明）
static func effect_lines(rec: Dictionary) -> Array:
	var out := []
	for e in rec.get("effects", []):
		var v1 := float(e.get("value1", 0))
		var v2 := float(e.get("value2", 0))
		match int(e.get("code", 0)):
			11:
				out.append(_recover("生命", v1, v2))
			12:
				out.append(_recover("魔法", v1, v2))
			13:
				out.append("回复 TP %d" % int(v1))
			21:
				var st := XDB.rec("States", int(e.get("dataId", 0)))
				if int(e.get("dataId", 0)) > 0 and str(st.get("name", "")) != "":
					out.append("附加「%s」" % st.name)
			22:
				var st2 := XDB.rec("States", int(e.get("dataId", 0)))
				if str(st2.get("name", "")) != "":
					out.append("解除「%s」" % st2.name)
			43:
				var sk := XDB.rec("Skills", int(e.get("dataId", 0)))
				var snm := str(sk.get("name", ""))
				if snm != "":
					out.append("学会技能%s" % (snm if snm.begins_with("《") else ("「%s」" % snm)))
	return out


static func _recover(what: String, v1: float, v2: float) -> String:
	var parts := []
	if v1 != 0.0:
		parts.append("%s%%" % _trim_num(absf(v1) * 100.0))
	if v2 != 0.0:
		parts.append(_trim_num(absf(v2)))
	return ("回复" if v1 >= 0.0 and v2 >= 0.0 else "减少") + what + " " + " + ".join(parts)


static func _trim_num(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else ("%.1f" % v)


## 「给谁用」每人一行：量条看物品回的是什么（只回魔法的看魔法、只加 TP 的看 TP，其余看生命），右侧预估「+n」或「满」
func target_rows(rec: Dictionary) -> Array:
	var s := XState.current
	var members := s.members()
	var kind := "hp"
	var codes: Array = rec.get("effects", []).map(func(e): return int(e.get("code", 0)))
	if codes.has(12) and not codes.has(11):
		kind = "mp"
	elif codes.has(13) and not codes.has(11) and not codes.has(12):
		kind = "tp"
	var user := _user(s)
	var learn := BOOK_DEFER_TARGETS and _is_book(rec)
	var out := []
	for a: XActor in members:
		var cur := a.hp if kind == "hp" else (a.mp if kind == "mp" else a.tp)
		var mx := a.mhp if kind == "hp" else (a.mmp if kind == "mp" else a.max_tp())
		var gain := preview_gain(rec, a, user, kind)
		var right := ""
		var rc := XUiSkin.TEXT_3
		var recovers: bool = codes.has(11) or codes.has(12) or codes.has(13)
		if recovers:
			if cur >= mx:
				right = "满"
			elif gain > 0:
				right = "+%d" % gain
				rc = XUiSkin.UP
		var eff := scene._effective_for(rec, a)
		var row := {"name": a.display_name(), "face": XUiSkin.face(str(a.data().get("faceName", "")), int(a.data().get("faceIndex", 0))),
			"kind": kind, "cur": cur, "max": mx, "right": right, "right_color": rc, "dim": not eff}
		if learn:
			_dress_learn_target(rec, a, row, eff)
		else:
			XTianqiSkinShow.dress_target(rec, a, row)   # 天启篇号卷（3A，#82）：已学几卷
		out.append(row)
	return out


## T954：学习类物品「选角色」每行严格按实际可用性 eff 置灰（row.dim 恒为 not eff，不互相打架），
## 并标明「已学会」或「不能学」及既有原因（天启篇秘籍格／号卷由 XTianqiSkinShow 填），隐藏无关血条让全名与状态都看清
static func _dress_learn_target(rec: Dictionary, a: XActor, row: Dictionary, eff: bool) -> void:
	row["no_bar"] = true
	row.dim = not eff
	row.right = ""
	row.right_color = XUiSkin.TEXT_3
	var scope := int(rec.get("scope", 0))
	if not eff and a.is_dead() != (scope in [9, 10]):
		row.right = "不能学 · 倒下"
		row.right_color = XUiSkin.TEXT_3
		return
	XTianqiSkinShow.dress_target(rec, a, row)
	if str(row.get("right", "")) != "":
		return
	if eff:
		return
	var sids: Array[int] = []
	for e in rec.get("effects", []):
		if int(e.get("code", 0)) == 43 and int(e.get("dataId", 0)) > 0:
			var sid := int(e.get("dataId", 0))
			if not sids.has(sid):
				sids.append(sid)
	if not sids.is_empty() and sids.all(func(id): return a.skill_ids.has(id)):
		row.right = "已学会"
		row.right_color = XUiSkin.TEXT_3
		return
	var s := XState.current
	if s != null and sids.any(func(id): return not a.skill_ids.has(id) and int(XDB.rec("Skills", id).get("stypeId", 0)) == 5 and XPassiveBooks.learned(a).size() >= float(s.variable(9))):
		row.right = "不能学 · 已达上限"
		row.right_color = XUiSkin.DOWN
		return
	var pskill := XPowerBooks.book_skill(rec)
	if pskill > 0:
		if XPowerBooks.learned(a).has(pskill):
			row.right = "已学会"
			row.right_color = XUiSkin.TEXT_3
		else:
			row.right = "不能学"
			row.right_color = XUiSkin.DOWN
		return
	row.right = "不能学"
	row.right_color = XUiSkin.DOWN


## Scene_Item.user：可行动角色里药物知识 pha 最大的（同 XItemScene._use）
static func _user(s: XState) -> XActor:
	var logic := XBattleLogic.new()
	logic.state = s
	var best: XActor = null
	for a in s.members():
		if logic.can_move(a) and (best == null or a.pha > best.pha):
			best = a
	return best


## 预估回多少（只算效果 11／12／13 的直接回复：(上限×比例＋定值)×受恢复效果 rec×使用者药物知识 pha，夹到缺的那么多；显示用，不改数值）
static func preview_gain(rec: Dictionary, t: XActor, user: XActor, kind: String) -> int:
	var total := 0.0
	for e in rec.get("effects", []):
		var code := int(e.get("code", 0))
		var v1 := float(e.get("value1", 0))
		var v2 := float(e.get("value2", 0))
		if kind == "hp" and code == 11:
			total += (t.mhp * v1 + v2) * t.rec * (user.pha if user != null else 1.0)
		elif kind == "mp" and code == 12:
			total += (t.mmp * v1 + v2) * t.rec * (user.pha if user != null else 1.0)
		elif kind == "tp" and code == 13:
			total += v1
	var miss := (t.mhp - t.hp) if kind == "hp" else ((t.mmp - t.mp) if kind == "mp" else (t.max_tp() - t.tp))
	return int(clampf(floorf(total), 0.0, maxf(miss, 0.0)))


# ---- 点击 → 同样的状态变化 ----

func _on_ring_changed(i: int) -> void:
	if _syncing or i == scene._cat:
		return
	if not scene._mode in ["category", "list"]:   # 操作、选人、升级、镶嵌时点环不跨态（同旧页：分类窗那时点了没反应）
		ring.select(scene._cat, false)
		return
	scene._commit_seen()
	scene._cat = i
	scene._mode = "category"
	scene._top = 0
	scene._index = 0   # T049：切分类回第 1 页（同切页签），不留在上一类的第 2 页
	XSound.system(0)
	scene._refresh()


func _on_ring_clicked(_i: int) -> void:
	if _syncing:
		return
	if scene._mode == "category":
		scene._click_ok()
	elif scene._mode == "list":
		scene._commit_seen()
		scene._mode = "category"
		XSound.system(0)
		scene._refresh()


func _on_list_index(i: int) -> void:
	if _syncing:
		return
	var sc := scene
	match sc._mode:
		"category", "list":
			sc._mode = "list"
			sc._index = i
		"upgrade":
			sc._up_index = i
		"augment":
			sc._aug_index = i
		_:
			return
	XSound.system(0)
	sc._refresh()


func _on_list_click(i: int) -> void:
	var sc := scene
	if sc._mode == "category":
		sc._mode = "list"
		sc._index = i
		sc._refresh()
		return
	var cur: int = sc._index if sc._mode == "list" else (sc._up_index if sc._mode == "upgrade" else sc._aug_index)
	if sc._mode in ["list", "upgrade", "augment"] and i == cur:
		sc._click_ok()


func _on_card_button(_i: int) -> void:
	# 「使用」＝确定（开操作）＋第一项「使用」
	if scene._mode == "list" and scene._usable(scene._current()):
		var btn_local := card.button_rect(_i)
		var btn_global := Rect2(card.get_global_transform() * btn_local.position, btn_local.size) if card.is_inside_tree() else btn_local
		scene._ok()
		if scene._mode == "action":
			scene._act = 0
			scene._ok()
		if scene._mode == "actor" and BOOK_DEFER_TARGETS and _defers(scene._item):
			targets.arm_click_guard(0.35, btn_global.grow(8.0))


func _on_gui(event: InputEvent) -> void:
	if scene._upgrade_confirm != null and is_instance_valid(scene._upgrade_confirm):
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		scene._cancel()
		accept_event()


# ---- 按键：方向键按新布局走（两列、环），其余（确定、取消、翻页、批量窗……）交回旧代码 ----

## 用掉了返回 true
func input(event: InputEvent) -> bool:
	if card != null and card.expanded and BOOK_DEFER_TARGETS and _defers(scene._current()):
		return true
	var sc := scene
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_X and sc._mode in ["category", "list"]:
		sc.open_search()
		return true
	var dx := 0
	var dy := 0
	if event.is_action_pressed("ui_up", true):
		dy = -1
	elif event.is_action_pressed("ui_down", true):
		dy = 1
	elif event.is_action_pressed("ui_left", true):
		dx = -1
	elif event.is_action_pressed("ui_right", true):
		dx = 1
	if dx == 0 and dy == 0:
		return false
	var wrap := not event.is_echo()
	match sc._mode:
		"category":
			sc._move(dx + dy, wrap)
		"list", "upgrade", "augment":
			var before := sc._cursor_state()
			var n: int = sc.entries().size() if sc._mode == "list" else (sc.materials().size() if sc._mode == "upgrade" else sc.augments().size())
			var cur: int = sc._index if sc._mode == "list" else (sc._up_index if sc._mode == "upgrade" else sc._aug_index)
			var j := grid_move(cur, n, columns, dx, dy, wrap)
			match sc._mode:
				"list":
					sc._index = j
				"upgrade":
					sc._up_index = j
				"augment":
					sc._aug_index = j
			sc._cursor_se(before)
		"action", "actor":
			if dy == 0:
				return true
			sc._move(dy, wrap)
		_:
			return false
	sc._refresh()
	return true


## 两列网格里走一步（同 XSkillScene 两列：左右一格、行尾行首可换行；上下一行、首按到头循环）
static func grid_move(i: int, n: int, cols: int, dx: int, dy: int, wrap: bool) -> int:
	if n <= 0:
		return 0
	if dx != 0:
		if dx > 0 and (i < n - 1 or wrap):
			return (i + 1) % n
		if dx < 0 and (i > 0 or wrap):
			return (i - 1 + n) % n
		return i
	var j := i + dy * cols
	if j < 0 or j >= n:
		if not wrap:
			return i
		var rows := ceili(n / float(cols))
		j = (i % cols) + (0 if dy > 0 else (rows - 1) * cols)
		if j >= n:
			j -= cols
	return clampi(j, 0, n - 1)
