class_name XGearSearch
extends XWebPanel
## 装备词条检索面板（正式西游 v0.28 Codex installEquipmentStatusRuntime 的网页覆盖层＋installGamePanelTheme 外观）。
## 正式版是画布上面的 DOM：物品页/装备页右上角「装备检索 / 排序」「清除筛选」两个按钮（toolbar），点开后整页面板；
## 这里用 Godot 控件照运行时读数（参照浏览器 1280×720，04_验证/本地结果/原版参照/bajie_equip_search/）复现：
## - 工具条：右上 (−8, 8)，按钮间距 6，字号 17、内边距 5/9、高 39.2；筛选中时第一个按钮写「词条筛选中 · N件」。
## - 面板 (8,8,1264,704)：底色 #16161f、圆角 8、Window 皮肤边框（96,0,96,96 切 24，画进 12px 边）、内边距 16/20。
##   标题「装备词条检索」23 号粗体 (40,36)，说明 13 号；「关闭 · Esc」靠右；标题区下 1px 分隔线，下距 12。
##   筛选：搜索框整行 (40,116.6,1200,41.2)；其后 分类／部位／品质／位置／指定词条／排序 下拉（标签 13 号系统色、间距 5，
##   下拉高 36、宽按最长项、最多 260）与「清空条件」按钮，间距 8 自动换行。「找到 N / M 件装备」13 号。
##   结果列表占 43%（516）、详情其余（间距 12），高度到底部栏上 9；底部栏左说明、右「应用到装备列表」(1099,642.8,141,41.2)。
##   列表行：内边距 8/12，名字 17 号（行高 27.2）、摘要 12 号（19.2），行高 63.4、行距 5；选中行光标色。
##   详情：名字 23 号、品质与位置、装备战力（金色）与三项、说明，能力胶囊（金色），描述，按分类排列的词条卡（左边 3px 系统色）。
## - 操作：搜索/下拉即时刷新；Esc 或「关闭」关掉；Tab 在控件间移动。打开时游戏窗口不响应输入（页面判断 is_open）。
## - 「应用到装备列表」：保存排序、把条件交给页面（applied 信号），关闭；「清除筛选」由页面清空条件。
## 条件 filter 与选中项在本次运行内保留（正式版是模块变量），读配置时排序回到配置值。

signal applied(filter: Dictionary)

const NOTE_TEXT := "按当前属性、法宝等级和已识别战斗词条估算；品质与刷宝收益不直接加分。"

static var filter := {}
static var selected_key := ""
## T361（F-06）回退开关：新皮肤下检索页走模板页版式（页名＋搜索条＋「筛选」面板＋按键提示）；false＝回到 XWebPanel 换皮版
static var SKIN_PAGE_V2 := true
## T368 卡 G（T254 R9，O-632）回退开关：新皮肤下检索页改成「筛选小块」模板页（XSkinGearSearch：左筛选小块、中通用列表、右详情牌，搜词条点了才弹键盘）；
## false＝回到上面 T361 的版式（SKIN_PAGE_V2 照旧管它和网页换皮版）
static var SKIN_PAGE_R9 := true
## T409：西游触屏使用可拖动的指定词条列表。桌面沿用 OptionButton。
static var XIYOU_DRAG_TERM_PICKER := true
## T621（Kyo 11-28「装备检索显示不全还不能滑动」，安卓横屏「部位」下拉从屏顶伸到屏底、下半截切掉、滑不动）：西游档六个下拉
## （分类、部位、品质、位置、指定词条、排序）都放进可见区域。触屏一律用上面那种可拖动列表（原只有指定词条），下面／上面放不下就限高、
## 拖动或滚轮滚；桌面 OptionButton 弹出时限高到窗口内（菜单自带滚动条，滚轮滚），下面放不下就翻到按钮上面。
## false＝回到 T409：只有指定词条可拖，其余菜单不限高。启封档（天启篇）不走这里，照旧。
static var XIYOU_SELECT_FIT := true
## 新皮肤版式：筛选面板开着没有（重建页面时保留）
static var filters_open := false

var source: Array = []            # [{item, owner, key}]
var _results: Array = []
var _search: LineEdit
var _count: Label
var _list_box: VBoxContainer
var _list_scroll: ScrollContainer
var _detail_box: VBoxContainer
var _detail_scroll: ScrollContainer
var _fields: Control
var _sort_select: OptionButton
var _filter_panel: Panel
var _filter_btn: Button
var _hints: XSkinKeyHints
var _sort_note: Label
## R9 新页（XSkinGearSearch）
var page: XSkinGearSearch


class TermPickerList extends XSkinList:
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			super._gui_input(event)
		else:
			_drag_input(event)

	func _tap(p: Vector2) -> void:
		var row := item_at(p)
		if row >= 0:
			activated.emit(row)


static func reset_session() -> void:
	filter = XGearQuery.default_view()
	selected_key = ""
	filters_open = false


## T361 P2-1：关页（按此筛选、取消）时收起筛选面板，下次打开默认收起；页内重建（重置、点词条）照旧保留展开态
func close() -> void:
	filters_open = false
	super.close()


# ---- 工具条（物品页、装备页右上角） ----
## 返回 HBox，第一个按钮是「装备检索 / 排序」
static func make_toolbar(on_open: Callable, on_clear: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	for spec in [["装备检索 / 排序", on_open], ["清除筛选", on_clear]]:
		var b := Button.new()
		b.text = spec[0]
		b.focus_mode = Control.FOCUS_NONE
		style_button(b, Vector2(9, 5))
		b.custom_minimum_size.y = 39.2
		b.pressed.connect(spec[1])
		h.add_child(b)
	h.resized.connect(func(): h.position = Vector2(1280 - 8 - h.size.x, 8))
	h.position = Vector2(1280 - 8 - h.get_combined_minimum_size().x, 8)
	return h


static func toolbar_label(active: bool, count: int) -> String:
	return "词条筛选中 · %d件" % count if active else "装备检索 / 排序"


# ---- 数据 ----
static func grade_text(q: int) -> String:
	return str(XQuality.config().names[XQuality.grade_of(q)])


static func star_name(item: Dictionary) -> String:
	return XQuality.stars(item) + XGearQuery.text(str(item.get("name", "")))


## 列表行的摘要（cq-row small）
static func row_small(r: Dictionary) -> String:
	var rec := XGearQuery.record(r.item)
	var power := " · 战力 " + XPower.format(float(XPower.equipment(r.item).get("total", 0.0))) if XPower.ui_enabled() else ""
	return "%s%s · %d条 · %s · %s" % [grade_text(rec.quality), power, rec.rows.size(),
		"已装备：" + str(r.owner) if str(r.owner) != "" else "背包", " / ".join(rec.categories)]


## 详情各块：{tag: h2/meta/h3/power/note/pills/effect/empty, text, small, pills}
static func detail_blocks(r: Dictionary) -> Array:
	var item: Dictionary = r.item
	var out := [{"tag": "h2", "text": star_name(item)},
		{"tag": "meta", "text": grade_text(XGearQuery.quality(item)) + " · " + ("已装备：" + str(r.owner) if str(r.owner) != "" else "背包")}]
	if XPower.ui_enabled():
		var score := XPower.equipment(item)
		out.append({"tag": "power", "text": "装备战力 " + XPower.format(float(score.get("total", 0.0)))})
		var parts: Array = score.get("parts", [0, 0, 0])
		var lines := []
		for i in range(XPower.LABELS.size()):
			lines.append(XPower.LABELS[i] + " " + XPower.format(float(parts[i]) if i < parts.size() else 0.0))
		out.append({"tag": "note", "text": " · ".join(lines)})
		out.append({"tag": "note", "text": NOTE_TEXT})
	var pills := []
	var params: Array = XTianqiGear.effective_params(item)  # 期四装备八项（T104）：关着同 item.params
	for i in range(mini(8, params.size())):
		if float(params[i]) != 0.0:
			pills.append(XGearQuery.PARAMS[i] + " " + _num(float(params[i])))
	out.append({"tag": "pills", "pills": pills})
	var rec := XGearQuery.record(item)
	if rec.description != "":
		out.append({"tag": "note", "text": rec.description})
	for cat in XGearQuery.CATEGORIES:
		var rows: Array = rec.rows.filter(func(row): return row.categories[0] == cat)
		if rows.is_empty():
			continue
		out.append({"tag": "h3", "text": cat})
		rows.sort_custom(func(a, b):
			var c := XZhCollation.compare(a.key, b.key)
			if c != 0:
				return c < 0
			return float(a.number if a.number != null else 0.0) > float(b.number if b.number != null else 0.0))
		for row in rows:
			out.append({"tag": "effect", "text": row.text, "small": row.source + " · " + " / ".join(row.categories)})
	if rec.rows.is_empty():
		out.append({"tag": "empty", "text": "无附加词条。基础属性见上方。"})
	return out


static func _num(v: float) -> String:
	return str(int(v)) if v == floorf(v) else str(v)


## 与参照相同的写法（测试用）：H2|… DIV|… H3|… DIV|词条|摘要
static func oracle_lines(blocks: Array) -> Array:
	return blocks.map(_oracle_line)


static func _oracle_line(b: Dictionary) -> String:
	match str(b.tag):
		"h2":
			return "H2|" + b.text
		"h3", "power":
			return "H3|" + b.text
		"pills":
			return "DIV|" + "".join(b.pills)
		"effect":
			return "DIV|" + b.text + "|" + b.small
	return "DIV|" + b.text


static func results(src: Array, f: Dictionary) -> Array:
	var scope := str(f.get("scope", "all"))
	var data := src.filter(func(r): return XGearQuery.matches(r.item, f) and (scope == "all" or (r.owner != "" if scope == "worn" else r.owner == "")))
	var keyed := []
	for i in range(data.size()):
		keyed.append([data[i], i, XGearQuery.worn_rank_of(data[i], f)])
	keyed.sort_custom(func(a, b):
		if a[2] != b[2]:
			return a[2] < b[2]
		var c := XGearQuery.compare(a[0].item, b[0].item, f)
		return c < 0 if c != 0 else a[1] < b[1])
	return keyed.map(func(x): return x[0])


## 下拉选项 [[值, 文字]]
static func type_options(src: Array) -> Array:
	var out := [["", "全部装备"]]
	var seen := {}
	var sys := XDB.system()
	for r in src:
		var i: Dictionary = r.item
		var key := XGearQuery.type_key(i)
		if seen.has(key):
			continue
		seen[key] = true
		if str(i.get("kind", "")) == "weapon":
			var id := int(i.get("wtypeId", 0))
			var n := str(sys.weaponTypes[id]) if id >= 0 and id < sys.weaponTypes.size() else ""
			out.append([key, "武器 · " + (n if n != "" else str(id))])
		else:
			var id := int(i.get("etypeId", 0))
			var n := XTianqiGear.type_name(id)  # 天启篇类型 17 叫神器
			out.append([key, n if n != "" else "防具"])
	return out


static func quality_options() -> Array:
	var cfg := XQuality.config()
	var out := [["", "全部品质"]]
	for i in range(cfg.names.size()):
		out.append([str(i), str(cfg.names[i])])
	var legacy: Array = cfg.get("starMarks", {}).keys().map(func(k): return int(k))
	legacy.sort()
	for q in legacy:
		out.append(["L%d" % q, "%s：%s%s" % [cfg.names[XQuality.grade_of(q)], cfg.starMarks[str(q)], cfg.gearTags.get(str(q), "")]])
	return out


static func term_options(src: Array) -> Array:
	var terms := {}
	for r in src:
		for row in XGearQuery.record(r.item).rows:
			if not terms.has(row.key):
				terms[row.key] = XGearQuery._rx("[+\\-＋－]?\\d+(?:\\.\\d+)?").sub(row.text, "…", true)
	var keys := terms.keys()
	keys.sort_custom(func(a, b): return XZhCollation.compare(terms[a], terms[b]) < 0)
	return [["", "不限词条"]] + keys.map(func(k): return [k, terms[k]])


static func _has_number_term(src: Array, key: String) -> bool:
	return src.any(func(r): return XGearQuery.record(r.item).rows.any(func(row): return row.key == key and row.number != null))


static func sort_options(src: Array, f: Dictionary) -> Array:
	var out := []
	for k in ["original", "power", "quality", "count", "name"]:
		if k == "power" and not XPower.ui_enabled():  # 战力先藏：排序里没有「战力高 → 低」
			continue
		out.append([k, XGearQuery.SORT_NAMES[k]])
	for i in range(8):
		out.append(["param%d" % i, XGearQuery.PARAMS[i] + "数值高 → 低"])
	var t := str(f.term) if str(f.term) != "" else str(f.get("sortTerm", ""))
	if t != "" and _has_number_term(src, t):
		out.append(["term", XGearQuery.SORT_NAMES.term])
	return out


# ---- 面板 ----
static func open(parent: Control, src: Array) -> XGearSearch:
	if filter.is_empty():
		reset_session()
	var p := XGearSearch.new()
	p.source = src
	if XUiSkin.on():
		p.add_to_group(XUiSkin.FULLSCREEN_GROUP)   # 收口批：检索页盖住整页时虚拟键也收起（小A核 P2-2）
	parent.add_child(p)
	return p


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if not skin_r9():   # R9 新页自己按横屏锚点铺满（XSkinLayout），不整块挪
		skin_center()
	_render_gear()


func _draw() -> void:
	if not skin_r9():
		draw_frame()


static func skin_v2() -> bool:
	return SKIN_PAGE_V2 and XUiSkin.on() and not SKIN_PAGE_R9


static func skin_r9() -> bool:
	return SKIN_PAGE_R9 and XUiSkin.on()


func _render_gear() -> void:
	if skin_r9():
		if page == null or not is_instance_valid(page):
			page = XSkinGearSearch.new()
			page.host = self
			add_child(page)
		_render_results()
		return
	for c in get_children():
		c.queue_free()
	if skin_v2():
		_render_gear_skin()
		return
	var head := _fixed(_label("装备词条检索", 23, TEXT, true), 36.8)
	head.position = Vector2(CONTENT_X, 36)
	add_child(head)
	var sub := _fixed(_label("多个关键词用空格分开，将同时匹配；读取当前装备的真实效果。", 13, MUTED), 20.8)
	sub.position = Vector2(CONTENT_X, 72.8)
	add_child(sub)
	var close_b := _button("关闭 · Esc", close)
	add_child(close_b)
	_right_align(close_b, CONTENT_X + CONTENT_W, 44.2)
	# 搜索框
	_search = LineEdit.new()
	_search.placeholder_text = "搜索装备 / 词条，例如：暴击 掉宝"
	_search.text = str(filter.query)
	_search.add_theme_font_override("font", _font())
	_search.add_theme_font_size_override("font_size", 17)
	_search.add_theme_color_override("font_color", skin_color(TEXT))
	_search.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.5))
	_search.add_theme_stylebox_override("normal", _box(FIELD_BG, BUTTON_EDGE))
	var sf := _box(FIELD_BG, CURSOR_EDGE, 6, 2)
	_search.add_theme_stylebox_override("focus", sf)
	_search.position = Vector2(CONTENT_X, 116.6)
	_search.size = Vector2(CONTENT_W, 41.2)
	_search.text_changed.connect(_on_field.bind("query"))
	add_child(_search)
	# 下拉与按钮：间距 8 换行
	var items := []
	items.append(_select("分类", [["", "全部分类"]] + XGearQuery.CATEGORIES.map(func(c): return [c, c]), str(filter.category),
		_on_field.bind("category")))
	items.append(_select("部位", type_options(source), str(filter.type), _on_field.bind("type")))
	items.append(_select("品质", quality_options(), str(filter.quality), _on_field.bind("quality")))
	items.append(_select("位置", XGearQuery.SCOPES, str(filter.scope), _on_field.bind("scope")))
	items.append(_select("指定词条", term_options(source), str(filter.term), _on_term, true))
	var sort_field := _select("排序", sort_options(source, filter), str(filter.sort), _on_sort)
	_sort_select = sort_field.get_child(1) as OptionButton   # T621 触屏时是可拖动列表按钮，排序字由 _sort_text 照条件现取
	items.append(sort_field)
	items.append(_button("清空条件", _on_reset))
	var y := 165.8
	var x := CONTENT_X
	var row: Array = []
	var bottom := y
	for it in items:
		var c: Control = it
		if x > CONTENT_X and x + c.size.x > CONTENT_X + CONTENT_W:
			y = _place_row(row, y) + 8
			x = CONTENT_X
			row = []
		c.position.x = x
		row.append(c)
		add_child(c)
		x += c.size.x + 8
	bottom = _place_row(row, y)
	_count = _fixed(_label("", 13, MUTED), 20.8)
	_count.position = Vector2(CONTENT_X, bottom + 8)
	add_child(_count)
	# 结果与详情
	var body_y := bottom + 8 + 20.8 + 6
	var footer_y := PANEL.end.y - BORDER - PAD.y - 41.2
	var body_h := footer_y - 9 - body_y
	var list_w := floorf(CONTENT_W * 0.43)
	_list_scroll = _panel_scroll(Rect2(CONTENT_X, body_y, list_w, body_h), 5)
	_list_box = _list_scroll.get_child(0)
	_list_box.add_theme_constant_override("separation", 5)
	_detail_scroll = _panel_scroll(Rect2(CONTENT_X + list_w + 12, body_y, CONTENT_W - list_w - 12, body_h), 13)
	_detail_box = _detail_scroll.get_child(0)
	_detail_box.add_theme_constant_override("separation", 0)
	# 底部栏
	var note := _fixed(_label("详情按分类排列；数值排序读取装备当前属性，不改变装备。", 13, MUTED), 20.8)
	note.position = Vector2(CONTENT_X, footer_y + (41.2 - 20.8) / 2)
	add_child(note)
	var apply_b := _button("应用到装备列表", apply_filter)
	add_child(apply_b)
	_right_align(apply_b, CONTENT_X + CONTENT_W, footer_y)
	queue_redraw()
	_render_results()
	_search.grab_focus.call_deferred()


# ---- 新皮肤版式（T361 F-06：去网页味）----
## 版式（1280 坐标，面板 8..1272）：
##   页名「装备检索」34 号（左上）；分隔线下一行：搜索条（1px 线、聚焦 1px 旧金）＋右侧「筛选」钮（有条件时写「筛选 · N」）；
##   下一行左「符合 a / b 件」、右当前排序；其下列表 43%＋详情；底行左按键提示、右主按钮「按此筛选」。
##   分类／部位／品质／位置／指定词条／排序六个下拉收进「筛选」面板（盖在列表上，三列两行＋「清空条件」），取消先关面板。
const SK_TOP := 120.0
const SK_ROW_H := 40.0
const SK_FILTER_W := 136.0

func _render_gear_skin() -> void:
	var head := Label.new()
	head.text = "装备检索"
	head.add_theme_font_override("font", XUiSkin.font("title"))
	head.add_theme_font_size_override("font_size", XUiSkin.FS_PAGE)
	head.add_theme_color_override("font_color", XUiSkin.TEXT)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = Vector2(CONTENT_X, 40)
	var back := XSkinBackButton.attach(self)   # T361 P2-3：页名前「‹」返回（点＝取消），同异化工坊等模板页
	if back != null:
		head.position.x = XSkinBackButton.place(back, CONTENT_X)
		back.position.y = 38
	add_child(head)
	# 搜索条：1px 线，聚焦换 1px 旧金（不用 2px 朱红粗框）
	_search = LineEdit.new()
	_search.placeholder_text = "输入装备名或词条，空格隔开可同时找，如：暴击 掉宝"
	_search.text = str(filter.query)
	_search.add_theme_font_override("font", _font())
	_search.add_theme_font_size_override("font_size", XUiSkin.FS_AUX_MAX)
	_search.add_theme_color_override("font_color", XUiSkin.TEXT)
	_search.add_theme_color_override("font_placeholder_color", XUiSkin.TEXT_3)
	_search.add_theme_color_override("caret_color", XUiSkin.GOLD)
	var sn := _sk_box(Color(0, 0, 0, 0.35), Color(XUiSkin.LINE, 0.35), Vector2(14, 6))
	var sfo := _sk_box(Color(0, 0, 0, 0.35), Color(XUiSkin.GOLD, 0.7), Vector2(14, 6))
	_search.add_theme_stylebox_override("normal", sn)
	_search.add_theme_stylebox_override("focus", sfo)
	_search.position = Vector2(CONTENT_X, SK_TOP)
	_search.size = Vector2(CONTENT_W - SK_FILTER_W - XUiSkin.GRID * 2, SK_ROW_H)
	_search.text_changed.connect(_on_field.bind("query"))
	add_child(_search)
	_filter_btn = _button(_filter_label(), _toggle_filters)
	_filter_btn.size = Vector2(SK_FILTER_W, SK_ROW_H)
	_filter_btn.position = Vector2(CONTENT_X + CONTENT_W - SK_FILTER_W, SK_TOP)
	add_child(_filter_btn)
	_count = _fixed(_label("", 14, MUTED), 24.0)
	_count.position = Vector2(CONTENT_X, SK_TOP + SK_ROW_H + XUiSkin.GRID)
	add_child(_count)
	var sort_l := _fixed(_label(_sort_text(), 14, MUTED), 24.0)
	_sort_note = sort_l
	sort_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sort_l.size.x = 400
	sort_l.position = Vector2(CONTENT_X + CONTENT_W - 400, SK_TOP + SK_ROW_H + XUiSkin.GRID)
	add_child(sort_l)
	# 结果与详情
	var body_y := SK_TOP + SK_ROW_H + XUiSkin.GRID * 5
	var footer_y := PANEL.end.y - BORDER - PAD.y - SK_ROW_H
	var body_h := footer_y - XUiSkin.GRID * 2 - body_y
	var list_w := floorf(CONTENT_W * 0.43)
	_list_scroll = _panel_scroll(Rect2(CONTENT_X, body_y, list_w, body_h), 4)
	_list_box = _list_scroll.get_child(0)
	_list_box.add_theme_constant_override("separation", 4)
	_detail_scroll = _panel_scroll(Rect2(CONTENT_X + list_w + XUiSkin.PANEL_GAP, body_y, CONTENT_W - list_w - XUiSkin.PANEL_GAP, body_h), XUiSkin.PAD)
	_detail_box = _detail_scroll.get_child(0)
	_detail_box.add_theme_constant_override("separation", 0)
	# 底行：左按键提示、右主按钮
	_hints = XSkinKeyHints.new()
	add_child(_hints)
	_hints.set_hints([["确定", "选择"], ["取消", "返回"]])
	_hints.position = Vector2(CONTENT_X, footer_y + (SK_ROW_H - _hints.height()) / 2.0)
	var apply_b := _button("按此筛选", apply_filter)
	apply_b.add_theme_stylebox_override("normal", _sk_box(Color(XUiSkin.BTN_IDLE_FILL, 0.95), Color(XUiSkin.GOLD, 0.6), Vector2(20, 6)))
	apply_b.add_theme_color_override("font_color", XUiSkin.GOLD_LIGHT)
	apply_b.size = Vector2(maxf(168.0, apply_b.get_combined_minimum_size().x), SK_ROW_H)
	apply_b.position = Vector2(CONTENT_X + CONTENT_W - apply_b.size.x, footer_y)
	add_child(apply_b)
	# 筛选面板（盖在列表与详情上）
	_filter_panel = Panel.new()
	var fp := StyleBoxFlat.new()   # 盖在列表上：实心暖炭底（规范 8 U-03 ≥ 94%），1px 旧金细线
	fp.bg_color = Color(XSkinConfirm.DLG_LOW, 0.97)
	fp.border_color = Color(XUiSkin.GOLD, 0.4)
	fp.set_border_width_all(1)
	fp.set_corner_radius_all(XUiSkin.RADIUS)
	fp.anti_aliasing = true
	fp.shadow_color = Color(0, 0, 0, 0.55)
	fp.shadow_size = 14
	fp.shadow_offset = Vector2(0, 6)
	_filter_panel.add_theme_stylebox_override("panel", fp)
	_filter_panel.position = Vector2(CONTENT_X, body_y)
	_filter_panel.size = Vector2(CONTENT_W, 3 * 56.0 + XUiSkin.PAD_LG * 2 - XUiSkin.GRID * 2)
	_filter_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_filter_panel)
	var fields := []
	fields.append(_select("分类", [["", "全部分类"]] + XGearQuery.CATEGORIES.map(func(c): return [c, c]), str(filter.category), _on_field.bind("category")))
	fields.append(_select("部位", type_options(source), str(filter.type), _on_field.bind("type")))
	fields.append(_select("品质", quality_options(), str(filter.quality), _on_field.bind("quality")))
	fields.append(_select("位置", XGearQuery.SCOPES, str(filter.scope), _on_field.bind("scope")))
	fields.append(_select("指定词条", term_options(source), str(filter.term), _on_term, true))
	var sort_field := _select("排序", sort_options(source, filter), str(filter.sort), _on_sort)
	_sort_select = sort_field.get_child(1) as OptionButton   # T621 触屏时是可拖动列表按钮，排序字由 _sort_text 照条件现取
	fields.append(sort_field)
	var col_w := floorf((CONTENT_W - XUiSkin.PAD_LG * 2 - XUiSkin.PAD_LG * 2) / 3.0)
	for i in fields.size():
		var f: Control = fields[i]
		var lab: Label = f.get_child(0)
		var opt: Button = f.get_child(1)
		lab.size.x = 80
		lab.position = Vector2(0, (SK_ROW_H - lab.size.y) / 2.0)
		opt.position = Vector2(80, 0)
		opt.size = Vector2(col_w - 80, SK_ROW_H)
		f.size = Vector2(col_w, SK_ROW_H)
		f.position = Vector2(XUiSkin.PAD_LG + (i % 3) * (col_w + XUiSkin.PAD_LG), XUiSkin.PAD_LG + floori(i / 3.0) * 56.0)
		_filter_panel.add_child(f)
	var reset_b := _button("清空条件", _on_reset)
	reset_b.size = Vector2(maxf(120.0, reset_b.get_combined_minimum_size().x), SK_ROW_H)
	reset_b.position = Vector2(_filter_panel.size.x - XUiSkin.PAD_LG - reset_b.size.x, XUiSkin.PAD_LG + 2 * 56.0)
	_filter_panel.add_child(reset_b)
	_filter_panel.visible = filters_open
	queue_redraw()
	_render_results()
	_search.grab_focus.call_deferred()


static func _sk_box(bg: Color, edge: Color, pad: Vector2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(XUiSkin.ROW_RADIUS)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


## 开着几个条件（搜索词不算，排序不算）
static func active_conditions(f: Dictionary) -> int:
	var dv := XGearQuery.default_view()
	var n := 0
	for k in ["category", "type", "quality", "scope", "term"]:
		if str(f.get(k, "")) != str(dv.get(k, "")):
			n += 1
	return n


func _filter_label() -> String:
	if filters_open:
		return "收起筛选"
	var n := active_conditions(filter)
	return "筛选 · %d" % n if n > 0 else "筛选"


func _sort_text() -> String:
	if _sort_select == null:
		for o in sort_options(source, filter):
			if str(o[0]) == str(filter.sort):
				return "排序：" + str(o[1]).replace("\n", " ")
		return ""
	var i := _sort_select.selected
	return "排序：" + _sort_select.get_item_text(i) if i >= 0 else ""


func _toggle_filters() -> void:
	filters_open = not filters_open
	if _filter_panel != null:
		_filter_panel.visible = filters_open
	if _filter_btn != null and is_instance_valid(_filter_btn):
		_filter_btn.text = _filter_label()


func _refresh_skin_bar() -> void:
	if _filter_btn != null and is_instance_valid(_filter_btn):
		_filter_btn.text = _filter_label()
	if _sort_note != null and is_instance_valid(_sort_note):
		_sort_note.text = _sort_text()


## 新皮肤：筛选面板开着时取消先关面板
## R9：取消先收输入框、挑选框、牌，再关页；方向键、确定、X 交给新页（输入框开着时只认取消）
## R1 返修（小A核 P1-1）：X 也绑在 ui_cancel 上（XKeyMap.EXTRA），没在输入时 X 先于取消判成「搜词条」；
## P1-2：输入时取消只走 XKeyMap.popup_cancel（输入框聚焦时放行能打字的 x／k／小键盘 0）；
## P2-1：输入时点到输入框外面先收起输入框（点击照常落到被点的小块／列表上）。
func _input(event: InputEvent) -> void:
	if skin_r9() and page != null and is_instance_valid(page):
		if page.typing() and page.tap_outside_edit(event):
			page.close_search()
		var key := event as InputEventKey
		if not page.typing() and key != null and key.pressed and not key.echo \
				and (key.physical_keycode if key.physical_keycode != 0 else key.keycode) == KEY_X:
			XKeyMap.handled(self)
			page.open_search()
			return
		if XKeyMap.popup_cancel(event, self):
			XKeyMap.handled(self)
			if not page.cancel_step():
				close()
			return
		if page.handle_key(event):
			XKeyMap.handled(self)
		return
	if skin_v2() and filters_open and _filter_panel != null and _filter_panel.visible and XKeyMap.popup_cancel(event, self):
		XKeyMap.handled(self)
		_toggle_filters()
		return
	super._input(event)


## 新皮肤的词条卡：不要左竖条，暖炭浅底＋1px 细线
static func skin_card(text: String, small: String) -> Control:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_bottom", XUiSkin.GRID)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sk_box(Color(1, 1, 1, 0.03), Color(XUiSkin.LINE, 0.18), Vector2(14, 10)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(_para(text, 18, TEXT, 28.8))
	if small != "":
		v.add_child(_para(small, 13, MUTED, 20.8))
	p.add_child(v)
	m.add_child(p)
	return m


## 一行控件纵向居中（行高取最高者），返回行底
func _place_row(row: Array, y: float) -> float:
	var h := 0.0
	for c in row:
		h = maxf(h, c.size.y)
	for c in row:
		c.position.y = y + (h - c.size.y) / 2
	return y + h


## label.cq-field：标签 13 号系统色、间距 5、下拉 36 高，宽按最长项（最多 260）
func _select(label: String, values: Array, value: String, cb: Callable, term_picker := false) -> Control:
	var box := Control.new()
	var l := _fixed(_label(label, 13, SYSTEM), 20.8)
	box.add_child(l)
	var fit := XIYOU_SELECT_FIT and not XTianqi.active(XState.current)
	var use_drag := (term_picker or fit) and XIYOU_DRAG_TERM_PICKER and XPlatform.is_touch() and not XTianqi.active(XState.current)
	var s: Button = Button.new() if use_drag else OptionButton.new()
	s.add_theme_font_override("font", _font())
	s.add_theme_font_size_override("font_size", 17)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		s.add_theme_color_override(k, skin_color(TEXT))
	_outline(s)
	s.add_theme_stylebox_override("normal", _box(FIELD_BG, BUTTON_EDGE))
	s.add_theme_stylebox_override("hover", _box(CURSOR, CURSOR_EDGE))
	s.add_theme_stylebox_override("pressed", _box(CURSOR, CURSOR_EDGE))
	var focus := _box(Color(0, 0, 0, 0), CURSOR_EDGE, 7, 2, Vector2.ZERO)
	focus.set_expand_margin_all(3)
	s.add_theme_stylebox_override("focus", focus)
	s.clip_text = true
	var widest := 0.0
	var font := _font()
	var selected := -1
	for i in range(values.size()):
		var t := str(values[i][1])
		widest = maxf(widest, font.get_string_size(t.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
		if str(values[i][0]) == value:
			selected = i
	if use_drag:
		_install_term_picker(s, values, selected, cb)
	else:
		var option := s as OptionButton
		option.fit_to_longest_item = false
		for i in values.size():
			option.add_item(XStatText.show(str(values[i][1]).replace("\n", " ")), i)
			option.set_item_metadata(i, str(values[i][0]))
		option.select(selected)
		var popup := option.get_popup()
		popup.add_theme_font_override("font", _font())
		popup.add_theme_font_size_override("font_size", 17)
		popup.add_theme_stylebox_override("panel", _box(Color("#1e1f2a"), BUTTON_EDGE, 4, 1, Vector2(4, 4)))
		option.item_selected.connect(func(i): cb.call(str(option.get_item_metadata(i))))
		if fit:
			popup.about_to_popup.connect(_fit_popup_height.bind(option))
	var lw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	s.size = Vector2(minf(260.0, ceilf(widest) + 42.0), 36)
	s.position = Vector2(ceilf(lw) + 5, 0)
	l.position = Vector2(0, (36 - 20.8) / 2)
	box.add_child(s)
	box.size = Vector2(s.position.x + s.size.x, 36)
	return box


## T621：弹出的下拉离窗口上下边留的空
const SELECT_MARGIN := 8.0


## T621：桌面 OptionButton 弹出前限高到按钮上下较空的一边（菜单超高时自带滚动条、滚轮滚），弹出后放不下就翻到按钮上面
func _fit_popup_height(option: OptionButton) -> void:
	var popup := option.get_popup()
	var view := option.get_viewport().get_visible_rect().size
	var target := option.get_global_rect()
	var room := maxf(view.y - target.end.y, target.position.y) - SELECT_MARGIN
	popup.max_size = Vector2i(int(view.x), maxi(int(room), 60))
	_place_popup.call_deferred(popup, target, view)


static func _place_popup(popup: PopupMenu, target: Rect2, view: Vector2) -> void:
	if not popup.visible:
		return
	if popup.size.y > popup.max_size.y:
		popup.size.y = popup.max_size.y
	if popup.position.y + popup.size.y > view.y:
		var below := target.end.y + popup.size.y <= view.y
		popup.position.y = int(target.end.y) if below else maxi(0, int(target.position.y) - popup.size.y)


func _install_term_picker(button: Button, values: Array, selected: int, cb: Callable) -> void:
	var rows := values.map(func(v): return {"text": XStatText.show(str(v[1]).replace("\n", " "))})
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.text = (rows[selected].text + " ▾") if selected >= 0 else "▾"
	var popup := PopupPanel.new()
	popup.add_theme_stylebox_override("panel", _box(Color("#1e1f2a"), BUTTON_EDGE, 4, 1, Vector2(4, 4)))
	button.add_child(popup)
	var list := TermPickerList.new()
	popup.add_child(list)
	list.set_items(rows)
	popup.window_input.connect(func(event: InputEvent):
		if (event is InputEventKey or event is InputEventAction or event is InputEventJoypadButton) and list.handle_input(event):
			XKeyMap.handled(list))
	list.cancelled.connect(popup.hide)
	list.activated.connect(func(i: int):
		popup.hide()
		cb.call(str(values[i][0])))
	button.pressed.connect(func():
		var view := button.get_viewport().get_visible_rect().size
		var target := button.get_global_rect()
		var width := minf(maxf(320, target.size.x), view.x)
		var height := mini(rows.size(), 9) * list.row_height + 8
		var y := target.end.y if target.end.y + height <= view.y else maxf(0, target.position.y - height)
		if XIYOU_SELECT_FIT and target.end.y + height > view.y and target.position.y < height:
			# T621：上下都放不下整 9 行：挑空的一边，限到整行数（至少一行），列表照旧能拖
			var below := view.y - target.end.y - SELECT_MARGIN
			var above := target.position.y - SELECT_MARGIN
			var room := maxf(below, above)
			height = maxi(floori((room - 8) / list.row_height), 1) * list.row_height + 8
			y = target.end.y if below >= above else target.position.y - height
		popup.popup(Rect2i(Rect2(Vector2(minf(target.position.x, view.x - width), y), Vector2(width, height))))
		list.position = Vector2(4, 4)
		list.size = Vector2(width - 8, height - 8)
		list.select(maxi(selected, 0), false))


func _on_field(v: String, key: String) -> void:
	filter[key] = v
	_render_results()


func _on_sort(v: String) -> void:
	XGearQuery.set_sort(filter, v, str(filter.term) if str(filter.term) != "" else str(filter.sortTerm))
	_render_results()


func _on_reset() -> void:
	filter = XGearQuery.default_view()
	selected_key = ""
	_render_gear()


func _on_term(v: String) -> void:
	filter.term = v
	if filter.sort == "term":
		XGearQuery.set_sort(filter, "term", v)
	if filter.sort == "term" and not _has_number_term(source, v):
		filter.sort = "quality"
	_render_gear()


func _render_results() -> void:
	_results = results(source, filter)
	if skin_r9():
		if not _results.any(func(r): return r.key == selected_key):
			selected_key = _results[0].key if not _results.is_empty() else ""
		if page != null and is_instance_valid(page) and page.is_inside_tree():
			page.refresh_results()
		return
	_count.text = ("符合 %d / %d 件" if skin_v2() else "找到 %d / %d 件装备") % [_results.size(), source.size()]
	if skin_v2():
		_refresh_skin_bar()
	if not _results.any(func(r): return r.key == selected_key):
		selected_key = _results[0].key if not _results.is_empty() else ""
	for c in _list_box.get_children():
		c.queue_free()
	for c in _detail_box.get_children():
		c.queue_free()
	if _results.is_empty():
		_list_box.add_child(_empty("没有符合的装备，放宽条件再找找。" if skin_v2() else "没有匹配装备。清空部分条件后重试。"))
	for r in _results:
		_list_box.add_child(_row(r))
	var cur: Array = _results.filter(func(x): return x.key == selected_key)
	if cur.is_empty():
		return
	for b in detail_blocks(cur[0]):
		_detail_box.add_child(_block(b))


## 列表行（button.cq-row）：内边距 8/12、底边 1px；选中为光标色
func _row(r: Dictionary) -> Button:
	var b := Button.new()
	var active: bool = r.key == selected_key
	var normal := _box(CURSOR if active else Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, Vector2(12, 8))
	normal.border_width_bottom = 1
	normal.border_color = skin_color(CURSOR_EDGE) if active else Color(1, 1, 1, 0.1)
	var hover := normal.duplicate()
	hover.bg_color = skin_color(CURSOR)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("hover_pressed", hover)
	var focus := _box(Color(0, 0, 0, 0), CURSOR_EDGE, 0, 2, Vector2.ZERO)
	b.add_theme_stylebox_override("focus", focus)
	b.custom_minimum_size = Vector2(0, 63.4)
	var name := _fixed(_label(star_name(r.item), 17, TEXT), 27.2)
	name.position = Vector2(12, 8)
	name.clip_text = true
	var small := _fixed(_label(row_small(r), 12, MUTED), 19.2)
	small.position = Vector2(12, 8 + 27.2)
	small.clip_text = true
	b.add_child(name)
	b.add_child(small)
	b.resized.connect(_fit_row.bind(b, name, small))
	b.pressed.connect(_pick.bind(str(r.key)))
	return b


func _fit_row(b: Button, name: Label, small: Label) -> void:
	name.size.x = b.size.x - 24
	small.size.x = b.size.x - 24


func _pick(key: String) -> void:
	selected_key = key
	_render_results()


func _block(b: Dictionary) -> Control:
	match str(b.tag):
		"h2":
			return _para(b.text, 23, TEXT, 36.8, true)
		"meta", "note":
			return _para(b.text, 13, MUTED, 20.8)
		"h3", "power":
			return h3(b.text, GOLD if b.tag == "power" else SYSTEM)
		"pills":
			return pills(b.pills)
		"effect":
			if skin_v2():
				return skin_card(str(b.text), str(b.small))
			return card([[b.text, 18, TEXT, 28.8], [b.small, 12, MUTED, 19.2]])
		_:
			return _empty(b.text)


## applyFilter：保存排序，把条件交给页面，关闭
func apply_filter() -> void:
	XGearQuery.set_sort(filter, str(filter.sort), str(filter.term) if str(filter.term) != "" else str(filter.sortTerm))
	applied.emit(filter.duplicate())
	close()
