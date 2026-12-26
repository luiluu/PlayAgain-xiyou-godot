class_name XSkinTargetList
extends Control
## 【cc·天启篇·未经审查】「给谁用」目标列表（界面风格提案 v0.7 物品页右下）：旧金小标题＋每人一行
## 圆头像、名字、一条量条（生命玫粉／魔法蓝／TP 青）、「当前/上限」窄体数字、右侧预估（「+138」提升绿，或「满」最暗字）。
## 不透明面板由外面的详情牌画，这里只画内容（透明底）。
## selectable 为真时可选人：红乙选中条（XSkinSelectBar）；all 为真时整队都画选中（全体对象的物品／技能）。
## 按键：handle_input 认上下与确定（页面转进来）；鼠标点非当前行＝选中、点当前行＝确定。

signal index_changed(index: int)
signal activated(index: int)

## [{name, face（Texture2D）, kind（hp/mp/tp）, cur, max, right（右侧预估字）, right_color, dim（不能用在他身上时变暗）}]
var rows: Array = []
var title := "选目标"
var index := 0
var selectable := false:
	set(v):
		selectable = v
		_place_bar(true)
var all := false:
	set(v):
		all = v
		_place_bar(true)
var bar: XSkinSelectBar
## D1c 测试用：最近一次 _draw 每行 [行号, 量条右缘 x]
var last_bars: Array = []
## T024 选中放大（单人可选时；全体对象整队都选中，不放大）：选中那人的圆头像和名字放大
var sel_scale: XSkinSelScale
## T954 P3-1：选人栏刚展开时，同一位置的点击在 0.35 秒内忽略，防止连点「使用」误学
var _guard_until_msec := 0
var _guard_rect := Rect2()
const ROW_H := 44.0
const TITLE_H := 32.0
const HEAD := 30.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	bar = XSkinSelectBar.new()
	add_child(bar, false, Node.INTERNAL_MODE_FRONT)
	bar.show_behind_parent = true
	bar.visible = false
	sel_scale = XSkinSelScale.attach(self)
	resized.connect(func(): _place_bar(true))


## 整块要多高（标题＋n 行）
static func height_for(n: int) -> float:
	return TITLE_H + ROW_H * n


func set_rows(arr: Array) -> void:
	rows = arr
	index = clampi(index, 0, maxi(rows.size() - 1, 0))
	_place_bar(true)
	queue_redraw()


func row_rect(i: int) -> Rect2:
	return Rect2(0, TITLE_H + i * ROW_H, size.x, ROW_H)


func select(i: int, animate := true) -> void:
	if rows.is_empty():
		return
	i = clampi(i, 0, rows.size() - 1)
	var changed := i != index
	index = i
	_place_bar(not animate)
	queue_redraw()
	if changed:
		index_changed.emit(index)


func _place_bar(instant: bool) -> void:
	if bar == null:
		return
	bar.visible = selectable and not all and index < rows.size()
	if bar.visible:
		bar.move_to(row_rect(index).grow_individual(0, -2, 0, -2), instant)
	queue_redraw()


func handle_input(event: InputEvent) -> bool:
	if not selectable or rows.is_empty():
		return false
	if event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		if not all:
			select(posmod(index + (-1 if event.is_action("ui_up") else 1), rows.size()))
		return true
	if event.is_action_pressed("ui_accept"):
		activated.emit(index)
		return true
	return false


func row_at(p: Vector2) -> int:
	for i in rows.size():
		if row_rect(i).has_point(p):
			return i
	return -1


func arm_click_guard(duration_sec := 0.35, global_rect := Rect2()) -> void:
	_guard_until_msec = Time.get_ticks_msec() + int(roundf(duration_sec * 1000.0))
	_guard_rect = global_rect


func _gui_input(event: InputEvent) -> void:
	if not selectable:
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Time.get_ticks_msec() < _guard_until_msec:
			var gp: Vector2 = (get_global_transform() * event.position) if is_inside_tree() else event.position
			if _guard_rect.size.x <= 0.0 or _guard_rect.has_point(gp):
				accept_event()
				return
		var i := row_at(event.position)
		if i < 0:
			return
		bar.press()
		if i == index or all:
			activated.emit(i)
		else:
			select(i)
		accept_event()


func _draw() -> void:
	var ci := get_canvas_item()
	var body := XUiSkin.font("body")
	var num := XUiSkin.font("num")
	if title != "":
		XUiSkin.ds(self, body, Vector2(0, XUiSkin.FS_AUX_MAX + 4), title, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX_MAX, XUiSkin.GOLD)
		XUiSkin.draw_divider(self, 0.0, size.x, TITLE_H - 4)
	sel_scale.sel(index if selectable and not all and index >= 0 else null)
	last_bars = []
	for i in rows.size():
		var m: Dictionary = rows[i]
		var r := row_rect(i)
		var sk := sel_scale.k(i)
		if selectable and all:
			XUiSkin.draw_select(ci, r.grow_individual(0, -2, 0, -2), XUiSkin.breath_alpha())
		var a := 0.45 if bool(m.get("dim", false)) else 1.0
		var hc := Vector2(r.position.x + 10 + HEAD / 2.0, r.position.y + r.size.y / 2.0)
		var hr := HEAD / 2.0 * sk
		draw_circle(hc, hr, XUiSkin.orb_low_c())
		var face = m.get("face")
		if face is Texture2D:
			XSkinPartyStrip.draw_round_texture(self, face, hc, hr - 1.5)
		draw_circle(hc, hr, Color(XUiSkin.line_c(), 0.65 * a), false, 1.2, true)
		var x := r.position.x + 10 + HEAD + 10
		var base := r.position.y + r.size.y / 2.0
		if bool(m.get("no_bar", false)):
			var rt0 := str(m.get("right", ""))
			var rw0 := 0.0
			if rt0 != "":
				var rmax := maxf(r.size.x * 0.56, 110.0)
				var rfit := XSkinList.fit_text(body, rt0, rmax, XUiSkin.FS_AUX, 13)
				var rfs := int(rfit[1])
				rw0 = body.get_string_size(str(rfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x
				XUiSkin.ds(self, body, Vector2(r.end.x - 10 - rw0, base + rfs * 0.36), str(rfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, m.get("right_color", XUiSkin.TEXT_3))
			var name_w0 := maxf(r.end.x - 10.0 - rw0 - (10.0 if rw0 > 0.0 else 0.0) - x, 48.0)
			var nf0 := XSkinList.fit_text(body, str(m.get("name", "")), name_w0, XSkinSelScale.fs(17, sk), 14)
			XUiSkin.ds(self, body, Vector2(x, base + int(nf0[1]) * 0.36), nf0[0], HORIZONTAL_ALIGNMENT_LEFT, -1, nf0[1], Color(XUiSkin.TEXT, a))
			continue
		var right_w := 56.0
		var kind := str(m.get("kind", "hp"))
		var col: Color = XUiSkin.HP if kind == "hp" else (XUiSkin.MP if kind == "mp" else XUiSkin.TP)
		var txt_col: Color = XUiSkin.HP_TEXT if kind == "hp" else (XUiSkin.MP_TEXT if kind == "mp" else XUiSkin.TP_TEXT)
		var cur := float(m.get("cur", 0))
		var mx := float(m.get("max", 0))
		var vt := "%d/%d" % [int(cur), int(mx)]
		var vw := num.get_string_size(vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var vr := r.end.x - 10 - right_w - 8   # 数值右缘
		if XUiSkin.detail_on():   # D1c：数值栏定宽（整列按最大位数），量条右缘齐平，数值右对齐
			vw = value_col_w(num, 16, rows)
		# T357（F-01）：名字栏默认 72，剩余给量条不足 40 时缩名字栏（最小 40），数字栏永远不让
		var name_w := clampf(72.0 - (40.0 - (r.end.x - 10 - right_w - 8 - vw - 8 - (x + 72.0 + 6.0))), 40.0, 72.0)
		var nf := XSkinList.fit_text(body, str(m.get("name", "")), name_w, XSkinSelScale.fs(17, sk), 14)   # 长名字先缩字再加省略号
		XUiSkin.ds(self, body, Vector2(x, base + int(nf[1]) * 0.36), nf[0], HORIZONTAL_ALIGNMENT_LEFT, -1, nf[1], Color(XUiSkin.TEXT, a))
		x += name_w + 6
		var bar_w := maxf(r.end.x - 10 - right_w - 8 - vw - 8 - x, 0.0)
		var track := Rect2(x, base - 2.5, bar_w, 5)
		var ratio := clampf(cur / mx, 0.0, 1.0) if mx > 0.0 and cur > 0.0 else 0.0
		if bar_w >= 4.0:
			XUiSkin.draw_gauge(ci, track, ratio, col, a)
		last_bars.append([i, track.end.x])
		if XUiSkin.detail_on():
			XUiSkin.draw_num_right(self, num, vr, base + 16 * 0.36, vt, 16, Color(txt_col, a))
		else:
			XUiSkin.ds(self, num, Vector2(x + bar_w + 8, base + 16 * 0.36), vt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(txt_col, a))
		var rt := str(m.get("right", ""))
		if rt != "":
			var fs := 20 if rt.begins_with("+") else XUiSkin.FS_AUX
			var f := num if rt.begins_with("+") else body
			var rw := f.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			XUiSkin.ds(self, f, Vector2(r.end.x - 10 - rw, base + fs * 0.36), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, m.get("right_color", XUiSkin.TEXT_3))


## D1c：「当前/最大」数值栏宽＝整列最大位数的逐位定宽格宽（数字格＋斜杠），每行同宽
static func value_col_w(num: Font, fs: int, rs: Array) -> float:
	var dc := 1
	var dm := 1
	for m in rs:
		dc = maxi(dc, maxi(str(int(m.get("cur", 0))).length(), 1))
		dm = maxi(dm, str(int(m.get("max", 0))).length())
	return XUiSkin.mono_digit_cell(num, fs) * (dc + dm) + num.get_string_size("/", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
