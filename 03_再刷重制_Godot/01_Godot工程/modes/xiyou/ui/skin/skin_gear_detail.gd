class_name XSkinGearDetail
extends Control
## 【cc·天启篇·未经审查】装备详情部件新皮肤（盘点清册 #24；旧的是 XGearDetail 三个旧窗口）：装备页按 Y 展开「全部属性与词条」时用，
## 盖在中、右两块上。黑面板里从上往下：图标＋名字（品质色）＋品质 · 类型；三个页签「装备详情／属性对比／插槽与镶嵌」（当前页红乙选中条）；
## 下面是可滚动的内容（超出时右侧细滚动条）：
## - 装备详情：说明卡的全部行（XHelpCard.detail_rows，同旧详情页；去转义码、颜色照说明卡）；
## - 属性对比：八项能力值「当前 → 换上后 ▲差」（没选候选时只写当前值；同旧属性对比页的数）；
## - 插槽与镶嵌：同旧插槽页（XGearDetail.socket_rows）。
## 按键：左右换页签（首尾相接）、上下滚动；鼠标点页签、滚轮滚动。数据只读，不改装备。

signal tab_changed(index: int)

const TABS := ["装备详情", "属性对比", "插槽与镶嵌"]
const HEAD_H := 64.0
const TAB_H := 40.0
const STEP := 48.0
const ROW_H := 36.0

var tab := 0
var item: Dictionary = {}
var cur_item: Dictionary = {}
var actor: XActor
var temp: XActor
var compare := false
var scroll := 0.0
var _key := []
var _rows: Array = []        # [{text, color}]（装备详情、插槽）
var _cmp: Array = []         # [[名, 当前, 换上后（-1＝不写）]]
var _cmp_extra: Array = []   # [{text, color}]（T827：属性对比下的天衣神纹与随机词条变化）
var _head := {}
var _cmp_title := "词条与神纹变化"
const SEP_H := 13.0   # T907：段与段之间的细线占的高
var body: Control
## D1c 测试用：最近一次 _draw_body 每行 [行号, 当前值右缘, 箭头中, 新值右缘, 差值右缘]（四列锚点每行都记（没箭头的行只画当前值））
var last_cols: Array = []
var _content_h := 0.0
## T024 选中放大：当前页签的字放大（页签宽不变，放不下先缩字）
var tab_scale: XSkinSelScale


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	body = Control.new()
	body.clip_contents = true
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.draw.connect(_draw_body)
	add_child(body)
	tab_scale = XSkinSelScale.attach(self)
	resized.connect(_place)


func _place() -> void:
	var pad := float(XUiSkin.PAD_LG)
	body.position = Vector2(pad, pad + HEAD_H + TAB_H + XUiSkin.GRID)
	body.size = Vector2(maxf(size.x - pad * 2, 1.0), maxf(size.y - body.position.y - pad, 1.0))
	if _state_card_host != null:
		_state_card_host.position = body.position
		_state_card_host.size = body.size
	queue_redraw()
	body.queue_redraw()


func reset() -> void:
	tab = 0
	scroll = 0.0


## rec：要看的装备（{}＝卸下）；a：角色；t：换上后的角色（null＝不比）；cmp：是不是在选候选；cur：当前该槽装备（可选）
func set_data(rec: Dictionary, a: XActor, t: XActor, cmp: bool, cur: Dictionary = {}) -> void:
	var key := [rec.get("instanceId", rec.get("id", -1)), rec.hash(), cur.get("instanceId", cur.get("id", -1)), cur.hash(), XSkinItemPage.actor_key(a), XSkinItemPage.actor_key(t), XSkinItemPage.env_key(), cmp, tab]
	if key == _key:
		return
	_key = key
	item = rec
	cur_item = cur
	actor = a
	temp = t
	compare = cmp
	_state_hints = XTianqiStateTip.extract_hints(rec) if XTianqiStateTip.on() else []
	if XTianqiStateTip.on():
		_ensure_state_host()
	close_state_popup()
	_build()


func _build() -> void:
	_rows = []
	_cmp = []
	_cmp_extra = []
	_laid.clear()
	_head = {}
	if not item.is_empty():   # 牌头（图标、名字、小字）：_draw 每帧都画，不能在那里现排整张牌
		var d := XSkinItemPage.card_data(item)
		_head = {"icon": d.get("icon"), "title": d.title, "title_color": d.title_color, "subtitle": d.subtitle}
	match tab:
		0:
			if not item.is_empty():
				XTianqiWeakCard.viewer = actor   # T855：专属词条按正在看的角色判断变灰
				var by_card := XTianqiGearCard.applies(item)   # T907：启封装备照技能面板排
				_rows = XTianqiGearCard.flat_rows(absorb_view(item), actor) if by_card else XSkinTemplatePage.help_rows(XHelpCard.detail_rows(absorb_view(item), 300.0))
				XTianqiWeakCard.viewer = null
				XTianqiSkinShow.dress_detail_rows(item, _rows)  # T827（D460）：天衣随机词条着色行
				XTianqiSkillText.dim_rows(actor, item, _rows)  # T886：对这个人不起作用的技能等级词条变灰
				var crowd := "" if compare else XTianqiSuits.note(actor, item)  # 天启篇一人最多两套（T513）
				if crowd != "":
					_rows.push_front({"text": crowd, "color": XUiSkin.GOLD})
				var extra_rules := XTianqiAffixText.detail_rule_rows(item) + XTianqiQiyinGear.detail_rule_rows(item)
				if not extra_rules.is_empty() and not by_card:
					_rows.append({"text": "── 完整规则 ──", "color": XUiSkin.GOLD})
					for er in extra_rules:
						_rows.append({"text": str(er), "color": XUiSkin.TEXT_2})
		1:
			var names: Array = XTianqiGearCard.param_names()
			if actor != null:
				if XEquipScene.CACHE_CANDIDATES:
					XActor.read_begin()
				for i in range(8):
					_cmp.append([str(names[i]) if i < names.size() else XMenu.PARAM_NAMES[i], int(actor.param(i)), int(temp.param(i)) if temp != null else -1])
				if XEquipScene.CACHE_CANDIDATES:
					XActor.read_end()
			if compare:
				_cmp_extra = XTianqiSkinShow.compare_affix_lines(cur_item, item)
				var weak_cmp := XTianqiWeakCard.compare_rows(cur_item, item, actor)
				var lv_cmp := XTianqiSkillText.change_rows(actor, temp)  # T886
				_cmp_title = "词条与神纹变化" if not _cmp_extra.is_empty() else ("专属词条" if not weak_cmp.is_empty() and lv_cmp.is_empty() else "技能等级")
				if not _cmp_extra.is_empty() and not weak_cmp.is_empty():
					_cmp_title = "词条变化"
				elif not weak_cmp.is_empty() and not lv_cmp.is_empty():
					_cmp_title = "专属与技能等级"
				_cmp_extra = _cmp_extra + weak_cmp + lv_cmp
		2:
			if not item.is_empty():
				_rows = XSkinTemplatePage.help_rows(XGearDetail.socket_rows(item, temp if compare and temp != null else actor), false)
	_content_h = _measure()
	scroll = clampf(scroll, 0.0, max_scroll())
	queue_redraw()
	body.queue_redraw()


## 吸取过特效的专武：照说明卡（XHelpCard.show_for）用效果视图，详情里带上吸取的特效行（小A核查 P3-3）
static func absorb_view(rec: Dictionary) -> Dictionary:
	return XAffixAbsorb.view(rec) if rec.has(XAffixAbsorb.KEY) else rec


func choose(i: int) -> void:
	close_state_popup()
	var n := TABS.size()
	tab = posmod(i, n)
	scroll = 0.0
	_key = []
	_build()
	tab_changed.emit(tab)


func max_scroll() -> float:
	return maxf(0.0, _content_h - body.size.y)


func scroll_by(d: float) -> void:
	scroll = clampf(scroll + d, 0.0, max_scroll())
	body.queue_redraw()


func handle_input(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		XSound.system(0)
		choose(tab + (-1 if event.is_action("ui_left") else 1))
		return true
	if event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		scroll_by(STEP * (-1.0 if event.is_action("ui_up") else 1.0))
		return true
	if event.is_action_pressed("ui_accept"):
		return true
	return false


func tab_rect(i: int) -> Rect2:
	var pad := float(XUiSkin.PAD_LG)
	var w := minf(160.0, (size.x - pad * 2) / TABS.size())
	if XSkinArt.select_on():   # 第一期正式美术：页签间留 20、第一个往右 16，外置箭头（1×，左探 15）不压前一个页签（小A核 P2-1）
		return Rect2(pad + 16.0 + i * w, pad + HEAD_H, w - 20.0, TAB_H)
	return Rect2(pad + i * w, pad + HEAD_H, w - XUiSkin.GRID, TAB_H)


var _drag := XSkinDrag.new()
var _state_hits: Array = []
var _state_hints: Array = []
var _state_card_host: XSkinCard


func _ensure_state_host() -> XSkinCard:
	if _state_card_host == null:
		_state_card_host = XSkinCard.new()
		_state_card_host.tip_only = true
		_state_card_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_state_card_host.position = body.position
		_state_card_host.size = body.size
		_state_card_host.draw.connect(body.queue_redraw)  # 焦点、弹窗一变，状态名的底框跟着重画
		add_child(_state_card_host)
	return _state_card_host


func state_hits() -> Array:
	return _state_hits


func close_state_popup() -> void:
	if _state_card_host != null:
		_state_card_host.focus_state(-1)
		_state_card_host.close_state_popup()


func _gui_input(event: InputEvent) -> void:
	if XUiSkin.TOUCH_V2 and _drag_input(event):
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed:
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		scroll_by(STEP * (-1.0 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0))
		accept_event()
	elif mb.button_index == MOUSE_BUTTON_LEFT:
		for i in TABS.size():
			if tab_rect(i).has_point(mb.position):
				XSound.system(0)
				choose(i)
				accept_event()
				return
		if not XUiSkin.TOUCH_V2 and _tap(mb.position):   # 按下就弹；触屏开着时等松手、没拖过才弹（_drag_input），不然一碰着词条就拖不动
			accept_event()


## 点在词条或状态名上：开说明小弹窗。返回有没有点中
func _tap(at: Vector2) -> bool:
	if _state_hits.is_empty() or not XTianqiStateTip.on() or not Rect2(body.position, body.size).has_point(at):
		return false
	var bpt := at - body.position
	var best := {}
	var best_d := INF
	for h in _state_hits:
		if (h.hit_rect as Rect2).has_point(bpt):
			var d := bpt.distance_squared_to((h.rect as Rect2).get_center())
			if d < best_d:
				best_d = d
				best = h
	if best.is_empty():
		return false
	_ensure_state_host().open_state_popup(int(best.state_id), best.rect, false, str(best.get("turns_override", "")), str(best.get("target", "")))
	XSound.system(0)
	return true

## 收口批（TOUCH_V2）：正文区手指上下拖＝像素滚动；拖过了就不再当点（页签点击照旧在按下时）
func _drag_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_drag.press(event.position, scroll)
			return false
		var was_drag := _drag.dragging
		var held := _drag.active()
		_drag.release()
		if was_drag or held and _tap(event.position):
			accept_event()
			return true
		return false
	if event is InputEventMouseMotion:
		var to := _drag.motion(event.position, XSkinDrag.is_touch_event(event))
		if not is_nan(to):
			scroll_by(clampf(to, 0.0, max_scroll()) - scroll)
			accept_event()
			return true
	return false


# ---- 画 ----

func _draw() -> void:
	var ci := get_canvas_item()
	XUiSkin.shadow_style().draw(ci, Rect2(Vector2.ZERO, size))
	XUiSkin.panel_style().draw(ci, Rect2(Vector2.ZERO, size))
	var pad := float(XUiSkin.PAD_LG)
	var head := XUiSkin.font("title")
	var font := XUiSkin.font("body")
	var x := pad
	if item.is_empty():
		XUiSkin.ds(self, head, Vector2(x, pad + 34), XSkinEquipPage.remove_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_CARD, XUiSkin.TEXT)
	else:
		var d := _head
		var tex: Texture2D = d.get("icon")
		if tex != null:
			draw_texture_rect(tex, XUiSkin.inline_icon_rect(x, pad + 24.0, 48.0, XUiSkin.FS_CARD) if XUiSkin.detail_on() else Rect2(x, pad, 48, 48), false)
			x += 60
		var fit := XSkinList.fit_text(head, str(d.title), size.x - pad - x, XUiSkin.FS_CARD, 20)
		XUiSkin.ds(self, head, Vector2(x, pad + 26), fit[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fit[1], d.title_color)
		if XUiSkin.detail_on():   # T360 核报告 P3-1：副标题超长加省略号（同 XSkinCard 牌头）
			var sfit := XSkinList.fit_text(font, str(d.subtitle), size.x - pad - x, XUiSkin.FS_AUX, XUiSkin.FS_AUX)
			XUiSkin.ds(self, font, Vector2(x, pad + 50), str(sfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX, XUiSkin.TEXT_2)
		else:
			XUiSkin.ds(self, font, Vector2(x, pad + 50), str(d.subtitle), HORIZONTAL_ALIGNMENT_LEFT, size.x - pad - x, XUiSkin.FS_AUX, XUiSkin.TEXT_2)
	tab_scale.sel(tab)
	for i in TABS.size():
		var r := tab_rect(i)
		if i == tab:
			if XSkinArt.select_on():
				XSkinArt.draw_tab(ci, r)
			else:
				XUiSkin.draw_select(ci, r, XUiSkin.breath_alpha())
		var fit := XSkinList.fit_text(font, TABS[i], r.size.x - 12, XSkinSelScale.fs(XUiSkin.FS_AUX_MAX, tab_scale.k(i), floori(r.size.y * 0.66)), XUiSkin.FS_AUX)
		var t: String = fit[0]
		var tfs: int = fit[1]
		var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
		XUiSkin.ds(self, font, Vector2(r.position.x + (r.size.x - tw) / 2.0, r.position.y + r.size.y / 2.0 + tfs * 0.36), t,
			HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, XUiSkin.TEXT if i == tab else XUiSkin.TEXT_2)
	var ly := pad + HEAD_H + TAB_H + 3
	XUiSkin.draw_divider(self, pad, size.x - pad, ly, true, 0.85 if XUiSkin.polish_on() else 1.0)


## T338 D2：走 XSkinText（避头尾＋防孤字），返回 [起, 止) 字符区间
## 折行和排版算一次留着（T907）：拖动时每一帧都要用，内容在 _build 换掉时清空，宽度、字号写在钥匙里
var _laid := {}


func _para(text: String, w: float, fs: int) -> Array[Vector2i]:
	var key := [text, w, fs]
	if not _laid.has(key):
		_laid[key] = XSkinText.wrap_ranges(text, XUiSkin.font("body"), fs, w)
	return _laid[key]


func _num_lines(r: Dictionary, w: float) -> Array:
	var key := [_rows.find(r), w, XUiSkin.FS_AUX_MAX]
	if not _laid.has(key):
		_laid[key] = XSkinNumRows.layout(r.nums, int(r.cols), w, XUiSkin.FS_AUX_MAX, XUiSkin.font("body"))
	return _laid[key]


## 一行的 [名目色, 正文色]：没凑够件数的套装档都压暗
static func row_colors(r: Dictionary) -> Array:
	if r.get("dim", false):
		return [XUiSkin.TEXT_3, XUiSkin.TEXT_3]
	return [XUiSkin.TEXT_2, r.get("color", XUiSkin.TEXT_2)]


## 名目那一列的宽（没有名目的行 0）
func _label_w(r: Dictionary) -> float:
	if not r.has("label") or r.get("wide", false):
		return 0.0
	if _laid.has("label"):
		return _laid.label
	var wide := "消耗"
	for q in _rows:
		if str(q.get("label", "")).length() > wide.length():
			wide = str(q.label)
	_laid["label"] = ceilf(XUiSkin.font("body").get_string_size(wide, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX_MAX).x + XUiSkin.FS_AUX_MAX * 0.8)
	return _laid.label


func _measure() -> float:
	var w := maxf(body.size.x - 12.0, 10.0)
	if tab == 1:
		var h1 := _cmp.size() * ROW_H
		if not _cmp_extra.is_empty():
			var efs := XUiSkin.FS_AUX_MAX
			var elh := roundf(efs * 1.6)
			h1 += 12.0 + elh
			for er in _cmp_extra:
				h1 += _para(XStatText.show(str(er.text)), w, efs).size() * elh
		return h1
	var h := 0.0
	for r in _rows:
		if r.has("nums"):
			h += _num_lines(r, w).size() * roundf(XUiSkin.FS_AUX_MAX * 1.6)
			continue
		if r.has("sep"):
			h += SEP_H
			continue
		h += _para(XStatText.show(str(r.text)), w - _label_w(r), XUiSkin.FS_AUX_MAX).size() * roundf(XUiSkin.FS_AUX_MAX * 1.6)
	return h


## D1c：属性对比四列锚点（测试和 _draw 共用）。从右往左：差值右缘＝w-12，新值右缘，箭头居中，当前值右缘（列间 12）；
## 列宽按八行里最宽的串（逐位定宽）定，同一字号下每行同列同 X。放不下属性名区（左 40%）时字号从 21 逐级缩到 14。
## 不在比较态（没选候选）时只有当前值一列，右缘＝w-12（同旧版）。返回 {fs, cur_r, arrow_c, new_r, delta_r}
static func cmp_cols(num: Font, w: float, cmp: Array, comparing: bool) -> Dictionary:
	var gap := 12.0
	var fs := 21
	while true:
		var cw := 0.0
		var nw := 0.0
		var dw := 0.0
		for r in cmp:
			var b: int = r[1]
			var a: int = r[2]
			cw = maxf(cw, XUiSkin.mono_digits_width(num, XMenu._group(b), fs))
			if comparing and a >= 0:
				nw = maxf(nw, XUiSkin.mono_digits_width(num, XMenu._group(a), fs))
				dw = maxf(dw, maxf(XUiSkin.mono_digits_width(num, "▲" + XMenu._group(absi(a - b)), fs), XUiSkin.mono_digits_width(num, "▼" + XMenu._group(absi(a - b)), fs)))
		var aw := num.get_string_size("→", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 6.0
		var out := {"fs": fs, "delta_r": w - 12.0, "new_r": 0.0, "arrow_c": 0.0, "cur_r": w - 12.0}
		if comparing:
			out.new_r = out.delta_r - dw - gap
			out.arrow_c = out.new_r - nw - gap - aw / 2.0
			out.cur_r = out.new_r - nw - gap - aw - gap
		if fs <= 14 or out.cur_r - cw >= 12.0 + w * 0.4 + 8.0:
			return out
		fs -= 1
	return {}


func _draw_body() -> void:
	var font := XUiSkin.font("body")
	var num := XUiSkin.font("num")
	var w := maxf(body.size.x - 12.0, 10.0)
	var y := -scroll
	last_cols = []
	_state_hits = []
	if tab == 1:
		var cols := cmp_cols(num, w, _cmp, compare) if XUiSkin.detail_on() else {}
		var stripe := Color(0.95, 0.90, 0.82, 0.045) if XUiSkin.polish_on() else Color(1, 1, 1, 0.04)
		if XUiSkin.detail_on():   # T349 D1b：斑马纹升 S2z（0.08）
			stripe = XUiSkin.zebra_c()
		for r in _cmp:
			if y + ROW_H >= 0 and y <= body.size.y:
				body.draw_rect(Rect2(0, y + 2, w, ROW_H - 4), stripe)
				var base := y + ROW_H / 2.0
				XUiSkin.ds(body, font, Vector2(12, base + 17 * 0.36), XStatText.label(str(r[0])), HORIZONTAL_ALIGNMENT_LEFT, w * 0.4, 17, XStatText.tint(str(r[0]), XUiSkin.TEXT_2))
				var mit := XStatText.mitigation(actor, _cmp.find(r))   # D508：减伤百分比写在名字后面，换上后有变就写「前 → 后」
				if mit != "":
					var mit2 := XStatText.mitigation(temp, _cmp.find(r)) if compare and temp != null else ""
					if mit2 != "" and mit2 != mit:
						mit += " → " + mit2.trim_prefix("减伤 ")
					var nw0 := font.get_string_size(XStatText.label(str(r[0])), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
					XUiSkin.ds(body, font, Vector2(12 + nw0 + 8.0, base + XUiSkin.FS_MIN * 0.36), mit, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_MIN, XStatText.tint(str(r[0]), XUiSkin.TEXT_2))
				var before: int = r[1]
				var after: int = r[2]
				var done := false
				if XUiSkin.detail_on():   # D1c：四列固定锚点（当前值右｜箭头中｜新值右｜差值右），不拼整串
					var cfs: int = cols.fs
					var by := base + cfs * 0.36
					last_cols.append([last_cols.size(), cols.cur_r, cols.arrow_c, cols.new_r, cols.delta_r])
					XUiSkin.draw_num_right(body, num, cols.cur_r, by, XMenu._group(before), cfs, XStatText.tint(str(r[0]), XUiSkin.TEXT))
					if compare and after >= 0 and after != before:
						var d := after - before
						var col2 := XUiSkin.UP if d > 0 else XUiSkin.DOWN
						var aw := num.get_string_size("→", HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
						XUiSkin.ds(body, num, Vector2(roundf(cols.arrow_c - aw / 2.0), roundf(by)), "→", HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, col2)
						XUiSkin.draw_num_right(body, num, cols.new_r, by, XMenu._group(after), cfs, col2)
						XUiSkin.draw_num_right(body, num, cols.delta_r, by, "%s%s" % ["▲" if d > 0 else "▼", XMenu._group(absi(d))], cfs, col2)
					done = true
				if not done:
					var t := XMenu._group(before)
					var col := XUiSkin.TEXT
					if compare and after >= 0 and after != before:
						var d := after - before
						t += " → %s %s%s" % [XMenu._group(after), "▲" if d > 0 else "▼", XMenu._group(absi(d))]
						col = XUiSkin.UP if d > 0 else XUiSkin.DOWN
					var tw := num.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
					XUiSkin.ds(body, num, Vector2(w - 12 - tw, base + 21 * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, col)
			y += ROW_H
		if not _cmp_extra.is_empty():
			y += 12.0
			var efs := XUiSkin.FS_AUX_MAX
			var elh := roundf(efs * 1.6)
			if y + elh >= 0 and y <= body.size.y:
				XUiSkin.ds(body, font, Vector2(0, y + efs * 1.15), _cmp_title, HORIZONTAL_ALIGNMENT_LEFT, -1, efs, XUiSkin.GOLD)
			y += elh
			for er in _cmp_extra:
				var etext := XStatText.show(str(er.text))
				var ep := _para(etext, w, efs)
				for li in ep.size():
					if y + elh >= 0 and y <= body.size.y:
						var erg := ep[li]
						var from: int = erg.x
						var ex := 0.0
						var epre := str(er.spans[0][0]) if li == 0 and not (er.get("spans", []) as Array).is_empty() else ""   # T886：「极限·」单独上金色，后面照 T888 标色
						if epre != "" and etext.substr(erg.x, erg.y - erg.x).begins_with(epre):
							XUiSkin.ds(body, font, Vector2(0, y + efs * 1.15), epre, HORIZONTAL_ALIGNMENT_LEFT, -1, efs, er.spans[0][1])
							ex = font.get_string_size(epre, HORIZONTAL_ALIGNMENT_LEFT, -1, efs).x
							from += epre.length()
						if not XStatText.paint(body, font, Vector2(ex, y + efs * 1.15), etext, from, erg.y, efs, XUiSkin.paint_color(er.get("color", XUiSkin.TEXT_2)), XUiSkin.outline_size(), XUiSkin.outline_color()):
							XUiSkin.ds(body, font, Vector2(ex, y + efs * 1.15), etext.substr(from, erg.y - from), HORIZONTAL_ALIGNMENT_LEFT, -1, efs, er.get("color", XUiSkin.TEXT_2))
					y += elh
	else:
		var fs := XUiSkin.FS_AUX_MAX
		var lh := roundf(fs * 1.6)
		var scan_st := XTianqiStateTip.on()
		for r in _rows:
			if r.has("sep"):
				if y >= 0 and y + SEP_H <= body.size.y:
					XUiSkin.draw_divider(body, 0, w, y + SEP_H / 2.0)
				y += SEP_H
				continue
			if r.has("cells"):   # 基础属性：两格一行，和下面的数字项对齐第二列
				if y + lh >= 0 and y <= body.size.y:
					for ci in r.cells.size():
						var cx: float = XSkinNumRows.col2(w, fs) * ci
						var nm := XStatText.label(str(r.cells[ci][0]))
						XUiSkin.ds(body, font, Vector2(cx, y + fs * 1.15), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, XStatText.tint(nm, XUiSkin.TEXT_2))
						XUiSkin.ds(body, font, Vector2(cx + font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 8.0, y + fs * 1.15), str(r.cells[ci][1]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, XStatText.tint(nm, XUiSkin.TEXT))
				y += lh
				continue
			if r.has("nums"):
				var lines := _num_lines(r, w)
				for i in lines.size():
					var line: Array = lines[i]
					var q: Dictionary = line[0].item
					if q.has("tip") and line[0].first:
						var whole := Rect2(0, y, w, lh * XSkinNumRows.span(lines, i))
						if whole.end.y > 0 and y < body.size.y:
							var id := XSkinCard.tip_id(q.tip)
							if _state_card_host != null and (_state_card_host.state_focus() == _state_hits.size() or _state_card_host.open_state_id() == id):
								XSkinNumRows.draw_focus(body, Rect2(0, y + 1.0, w, whole.size.y - 2.0))
							_state_hits.append({"rect": whole, "hit_rect": whole, "state_id": id, "name": str(q.tip.name), "turns_override": ""})
					if y + lh >= 0 and y <= body.size.y:
						XSkinNumRows.draw_line(body, line, 0.0, y + fs * 1.15, w, fs, font)
					y += lh
				continue
			var text := XStatText.show(str(r.text))
			var dim := bool(r.get("dim", false))   # 没凑够件数的套装档：名目和正文都压暗，不标状态（同右边详情牌）
			var base_col: Color = row_colors(r)[1]
			var row_target := str(r.get("state_target", ""))
			var row_hints: Array = ([int(r.sid)] + _state_hints) if int(r.get("sid", 0)) > 0 else _state_hints
			var st_spans := XTianqiStateTip.find_spans(text, row_hints) if scan_st and not dim and not bool(r.get("flavor", false)) and not r.has("spans") else []
			var lx := _label_w(r)
			if lx > 0.0:  # T907：左边两字名目，右边的字整体右移
				if str(r.label) != "" and y + lh >= 0 and y <= body.size.y:
					XUiSkin.ds(body, font, Vector2(0, y + fs * 1.15), str(r.label), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, row_colors(r)[0])
				body.draw_set_transform(Vector2(lx, 0))
			var p := _para(text, w - lx, fs)
			var st_color_spans: Array = XSkinCard._build_state_color_spans(text, base_col, st_spans) if not st_spans.is_empty() else (r.get("spans", []) if lx > 0.0 else [])   # T979：套装各件已穿亮、没穿灰
			for li in p.size():
				if y + lh >= 0 and y <= body.size.y:
					var rg := p[li]
					var by := y + fs * 1.15
					if st_color_spans.is_empty():
						if not XStatText.paint(body, font, Vector2(0, by), text, rg.x, rg.y, fs, XUiSkin.paint_color(base_col), XUiSkin.outline_size(), XUiSkin.outline_color()):
							XUiSkin.ds(body, font, Vector2(0, by), text.substr(rg.x, rg.y - rg.x), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, base_col)
					else:
						for sp in st_spans:
							var s0 := maxi(rg.x, int(sp.start))
							var e0 := mini(rg.y, int(sp.end))
							if e0 <= s0:
								continue
							var pre_w := font.get_string_size(text.substr(rg.x, s0 - rg.x), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if s0 > rg.x else 0.0
							var seg_w := font.get_string_size(text.substr(s0, e0 - s0), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
							var hh := maxf(lh + 8.0, XSkinCard.STATE_HIT_MIN_H)
							_state_hits.append({"rect": Rect2(lx + pre_w, y, seg_w, lh), "hit_rect": Rect2(lx + pre_w - 6.0, y + (lh - hh) / 2.0, seg_w + 12.0, hh), "state_id": int(sp.state_id), "name": str(sp.name), "turns_override": str(sp.get("turns_override", "")), "target": row_target})
							var scol: Color = sp.color
							if _state_card_host != null and (_state_card_host.state_focus() == _state_hits.size() - 1 or (_state_card_host.open_state_id() == int(sp.state_id) and _state_card_host.open_state_target() == row_target)):
								var sb := StyleBoxFlat.new()
								sb.bg_color = Color(scol, 0.2)
								sb.border_color = Color(scol, 0.7)
								sb.set_border_width_all(1)
								sb.set_corner_radius_all(4)
								sb.draw(body.get_canvas_item(), Rect2(pre_w - 3.0, y + 1.0, seg_w + 6.0, lh - 2.0))
							var dx := pre_w
							while dx < pre_w + seg_w - 0.5:
								body.draw_line(Vector2(dx, by + 3.0), Vector2(minf(dx + 3.0, pre_w + seg_w), by + 3.0), Color(scol.r, scol.g, scol.b, 0.68), 1.2, true)
								dx += 5.5
						var off := 0
						var px := 0.0
						var prev_plain := XStatText.plain
						XStatText.plain = true
						for sp2 in st_color_spans:
							var stxt := str(sp2[0])
							var a0 := maxi(rg.x, off)
							var b0 := mini(rg.y, off + stxt.length())
							if b0 > a0:
								var piece := stxt.substr(a0 - off, b0 - a0)
								XUiSkin.ds(body, font, Vector2(px, by), piece, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, sp2[1])
								px += font.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
							off += stxt.length()
						XStatText.plain = prev_plain
				y += lh
			if lx > 0.0:
				body.draw_set_transform(Vector2.ZERO)
		if _rows.is_empty():
			XUiSkin.ds(body, font, Vector2(0, fs * 1.15), "空" if tab == 2 or item.is_empty() else "", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, XUiSkin.TEXT_3)
	if _state_card_host != null:
		_state_card_host.set_tip_hits(_state_hits)
	if max_scroll() > 0.0:
		var sw := 8.0 if XUiSkin.TOUCH_V2 else 4.0   # 收口批：滚动条手指找得到
		var track := Rect2(body.size.x - sw, 0, sw, body.size.y)
		var h := maxf(track.size.y * body.size.y / maxf(_content_h, 1.0), 16.0)
		XUiSkin.draw_scrollbar(body, track, (track.size.y - h) * scroll / max_scroll(), h)
