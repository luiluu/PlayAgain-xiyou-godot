class_name XSkinList
extends Control
## 【cc·天启篇·未经审查】直列表：一列／两列、行高可设、超出时右侧细滚动条，选中用红乙选中条（XSkinSelectBar）。
## 每项 {text, icon（图标号或 Texture2D）, badge（有就在名字后画一枚旧金小点＝「新」，T366 R16；T366_V1 关时仍是图标左上角贴图）, reason（T366 R12：用不了且被选中时行尾的原因小字）, sub（名字后的辅助小字）, right（右对齐数值，窄体数字字）, color, right_color, disabled}。
## 1C 加（可不给）：right2（right 再右边的第二列，正文字、右对齐，如装备候选的「▲23」）、right2_color；列宽 right2_w（整表一致，列才对得齐）。
## T283 加（可不给，不给就不画、和以前逐像素一样）：tags（名字后的小标 XSkinTag：["新"] 或 [{text, color}]，名字放不下先缩名字、小标不缩）、
## check（多选方框：0 空框、1 金色 ✓；没这个键的行不画框；要整表先设 check_column = true 才留出行首 28 的位置）；
## 表级 empty_center（空列表一句画在列表区正中、19 号 TEXT_3，T254 3.0「空列表」）。
## 按键：handle_input 认 ui_up／ui_down／ui_left／ui_right／ui_accept／ui_cancel（页面在自己的 _input／_unhandled_input 里转进来）；
## 鼠标、触屏：点非当前项＝选中，点当前项＝确定；滚轮滚一行。上下到头循环（同 MV 列表按一下时的行为）。

signal index_changed(index: int)
signal activated(index: int)
signal cancelled

var columns := 1:
	set(v):
		columns = clampi(v, 1, 4)
		_relayout()
var row_height := XUiSkin.ROW_H:
	set(v):
		row_height = maxi(v, 24)
		_relayout()
var col_gap := XUiSkin.GRID
## 收口批（FONT_V2，小A核 P2-3）：没单独设过时每次画都按 XUiSkin 现取，设置页改字号后当前列表也跟着变；设过（>0）就用设的
var _font_size := 0
var _sub_size := 0
var font_size: int:
	get: return _font_size if _font_size > 0 else XUiSkin.FS_LIST
	set(v): _font_size = v
var sub_size: int:
	get: return _sub_size if _sub_size > 0 else XUiSkin.FS_AUX
	set(v): _sub_size = v
## 名字太长时最小缩到几号（再放不下才加省略号）
var min_font_size := 16
var right_size := 21
var icon_size := 32
## 第二右列（right2）的宽：整表一样宽，各行的 right 才对齐成一列
var right2_w := 64.0
## T828：第二右列是否为纯文本可回收留白（false＝保留空 right2 占位，保护队伍／角色仓库自绘量条；true＝窄屏放不下时允许回收空 right2 留白）
var right2_flexible := false
## T828：右两列最小间距与极端大数／窄屏下的最低保护字号（正常短数字行完全不变）
const RIGHT_GAP := 10.0
const RIGHT2_MIN_GAP := 8.0
const RIGHT_MIN_FS := 12
var wrap := true
var empty_text := "空"
## T283：空列表一句居中（XSkinTag.draw_empty）；false＝照旧左上一行
var empty_center := false
## T283：行首留多选方框的位置（行键 check）；false＝不留
var check_column := false
const CHECK_W := 28.0
## 列表有没有焦点：没有时不画选中条（模板页里分类环有焦点时，列表只显示内容）
var active := true:
	set(v):
		active = v
		_relayout(true)
## T359 D256：列表仍亮着选中行、但焦点在右侧控件：选中条降静默（暗红减淡、不画箭头），同屏只留一个强焦点
var quiet := false:
	set(v):
		quiet = v
		if bar != null:
			bar.quiet = v
		queue_redraw()
var items: Array = []
var index := 0
var top_row := 0
var bar: XSkinSelectBar
## T024 选中放大：选中行的图标、名字放大（行高、选中条不变，名字仍按本行余宽缩字／省略，不压右列和邻行）
var sel_scale: XSkinSelScale
const SCROLL_W := 4.0
## T339 D3：像素级跟手。scroll_px＝top_row 整行起点＋_sub（手指拖到的行内零头，松手后留着，下一次按键／滚轮整行对齐）；
## 方向键／滚轮／翻页仍按整行跳并把零头清掉。DETAIL_V1 关时永远为 0＝旧的整行跳
var _sub := 0.0
var scroll_px: float:
	get: return top_row * row_height + _sub
	set(v): _set_scroll_px(v)
## 拖拽时按下的那一行（预按轻底，滑过死区立即撤销）；-1＝没有
var pre_press := -1
var _xd := XSkinDrag.new()
var _touch_drag := true
var _bar_hi := false
var _bar_hi_gen := 0
const BAR_ALPHA_HI := 0.92
const BAR_ALPHA_LO := 0.68
const BAR_HI_HOLD := 0.6
const PRE_PRESS_ALPHA := 0.35
## 左右各留的不裁剪边（D51 外置小箭头在行左 -22 处）
const CLIP_SIDE := 26.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	bar = XSkinSelectBar.new()
	add_child(bar, false, Node.INTERNAL_MODE_FRONT)
	bar.show_behind_parent = true
	sel_scale = XSkinSelScale.attach(self)
	resized.connect(_relayout)


func set_items(arr: Array, keep_index := false) -> void:
	items = arr
	if not keep_index:
		index = 0
		top_row = 0
		_sub = 0.0
	index = clampi(index, 0, maxi(items.size() - 1, 0))
	_ensure_visible()
	_relayout(true)


func rows_total() -> int:
	return ceili(items.size() / float(columns))


func visible_rows() -> int:
	return maxi(floori(size.y / row_height), 1)


func scrollable() -> bool:
	return rows_total() > visible_rows()


func content_width() -> float:
	return size.x - (scroll_w() + XUiSkin.GRID if scrollable() else 0.0)


## 第 i 项在列表里的矩形（已减去滚动；不在可见范围时也照算）
func cell_rect(i: int) -> Rect2:
	var g := gap()
	var cw := (content_width() - g * (columns - 1)) / columns
	var row := floori(i / float(columns)) - top_row
	var col := i % columns
	return Rect2(col * (cw + g), row * row_height - _sub, cw, row_height)


## 列间距：第一期正式美术的外置箭头（左探 22）要落在列缝里，不进左列（小A核 P2-1）：至少 26
func gap() -> float:
	return maxf(col_gap, 26.0) if columns > 1 and XSkinArt.select_on() else col_gap


func item_at(p: Vector2) -> int:
	if p.x < 0 or p.y < 0 or p.x > content_width() or p.y > visible_rows() * row_height:
		return -1
	var cw := (content_width() - gap() * (columns - 1)) / columns
	var col := clampi(floori(p.x / (cw + gap())), 0, columns - 1)
	var i := (floori((p.y + _sub) / row_height) + top_row) * columns + col
	if i < 0:
		return -1
	return i if i < items.size() else -1


## 选第 i 项（滚到看得见）
func select(i: int, animate := true) -> void:
	if items.is_empty():
		return
	i = clampi(i, 0, items.size() - 1)
	var changed := i != index
	index = i
	var scrolled := _ensure_visible()
	bar.move_to(cell_rect(index), not animate or scrolled)
	bar.visible = active
	queue_redraw()
	if changed:
		index_changed.emit(index)


## 方向键：dy 上下一行、dx 左右一格（两列时）
func move(dx: int, dy: int) -> bool:
	if items.is_empty():
		return false
	_snap_rows()   # 方向键按整行跳：手指拖出来的行内零头先对齐到最近的整行
	var n := items.size()
	var i := index
	if dy != 0:
		i += dy * columns
		if i < 0 or i >= n:
			if not wrap:
				return false
			i = (index % columns) + (0 if dy > 0 else (rows_total() - 1) * columns)
			if i >= n:
				i -= columns
	if dx != 0:
		var col := index % columns + dx
		if columns == 1 or col < 0 or col >= columns or i + dx >= n:
			return false
		i += dx
	if i == index:
		return false
	select(i)
	return true


## 把拖出来的行内零头对齐到最近的整行（scroll_px＝top_row*row_height）
func _snap_rows() -> void:
	if _sub == 0.0:
		return
	var maxrow := maxi(rows_total() - visible_rows(), 0)
	top_row = clampi(top_row + (1 if _sub >= row_height / 2.0 else 0), 0, maxrow)
	_sub = 0.0
	_relayout(true)


func handle_input(event: InputEvent) -> bool:
	# T049：键盘真正的 PageUp／PageDown 翻一页（ui_page_up/down 动作＝Q／E／肩键，页面拿它换角色，这里不认）
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_PAGEUP, KEY_PAGEDOWN]:
		return page(1 if event.physical_keycode == KEY_PAGEDOWN else -1)
	if event.is_action_pressed("ui_up", true):
		return move(0, -1)
	if event.is_action_pressed("ui_down", true):
		return move(0, 1)
	if event.is_action_pressed("ui_left", true):
		return move(-1, 0)
	if event.is_action_pressed("ui_right", true):
		return move(1, 0)
	if event.is_action_pressed("ui_accept"):
		if not items.is_empty() and not bool(items[index].get("disabled", false)):
			activated.emit(index)
		return true
	if event.is_action_pressed("ui_cancel"):
		cancelled.emit()
		return true
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll_to(top_row + (-1 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1))
			accept_event()
			return
	if XUiSkin.TOUCH_V2:
		_drag_input(event)
		return
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		_tap(mb.position)
		accept_event()


func _tap(p: Vector2) -> void:
	var i := item_at(p)
	if i < 0:
		return
	bar.press()
	if i == index:
		if not bool(items[i].get("disabled", false)):
			activated.emit(i)
	else:
		select(i)


## 收口批（TOUCH_V2）手指拖动：按下只记位置，上下拖过 DRAG_SLOP 就按行滚（不选中、不触发）；松手时没拖过才算一次点（选中／再点打开）。
## 触屏会被引擎模拟成鼠标左键，所以只接鼠标事件。
const DRAG_SLOP := 10.0
var _drag_from := Vector2.INF
var _drag_row0 := 0
var _dragging := false


func _drag_input(event: InputEvent) -> void:
	if XUiSkin.detail_on():
		_drag_input_px(event)
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		accept_event()
		if mb.pressed:
			_drag_from = mb.position
			_drag_row0 = top_row
			_dragging = false
			return
		var was := _dragging
		var from := _drag_from
		_drag_from = Vector2.INF
		_dragging = false
		if not was and from != Vector2.INF:
			_tap(mb.position)
		return
	if event is InputEventMouseMotion and _drag_from != Vector2.INF:
		var dy := _drag_from.y - (event as InputEventMouseMotion).position.y
		if not _dragging and absf(dy) >= DRAG_SLOP and scrollable():
			_dragging = true
		if _dragging:
			scroll_to(_drag_row0 + roundi(dy / row_height))
			accept_event()


## T339 D3：统一走 XSkinDrag（死区触屏 8／鼠标 5、起拖扣死区），列表 1:1 像素跟手；按下 0ms 给那一行预按轻底，滑过死区立即撤销；
## 松手没拖过才算一次点。惯性与回弹挂 XSkinDrag.INERTIA_ENABLED（默认开）。
func _drag_input_px(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		accept_event()
		if mb.pressed:
			_xd.press(mb.position, scroll_px)
			_touch_drag = XSkinDrag.is_touch_event(mb)
			pre_press = item_at(mb.position)
			queue_redraw()
			return
		var from := _xd.from
		var was := _xd.dragging
		var tap := _xd.release()
		pre_press = -1
		if was:
			_bar_hi_release()
			if _xd.begin_inertia(scroll_px):
				set_process(true)
		queue_redraw()
		if tap and from != Vector2.INF:
			_tap(mb.position)
		return
	if event is InputEventMouseMotion and _xd.active():
		if not scrollable():
			return
		var to := _xd.motion((event as InputEventMouseMotion).position, _touch_drag)
		if not is_nan(to):
			if pre_press >= 0:
				pre_press = -1   # 拖起来了：预按立刻撤销
			_bar_hi = true
			_bar_hi_gen += 1
			_set_scroll_px(to)
			accept_event()


func _process(delta: float) -> void:
	if not _xd.inertia_active():
		set_process(false)
		return
	_set_scroll_px(_xd.tick_inertia(delta, 0.0, max_scroll_px()), true)
	if not _xd.inertia_active():
		set_process(false)


func max_scroll_px() -> float:
	return maxf(rows_total() - visible_rows(), 0) * row_height


## 把滚动位置设到 v 像素。over＝允许在两端越出（惯性回弹时），否则截断到 [0, max_scroll_px]
func _set_scroll_px(v: float, over := false) -> void:
	var mx := max_scroll_px()
	if not over:
		v = clampf(v, 0.0, mx)
	var maxrow := maxi(rows_total() - visible_rows(), 0)
	var r := clampi(floori(v / row_height), 0, maxrow)
	var sub := v - r * row_height
	if r == top_row and is_equal_approx(sub, _sub):
		return
	top_row = r
	_sub = sub
	_relayout(true)


## 松手后滚动条高亮再保持 BAR_HI_HOLD 秒才回常态
func _bar_hi_release() -> void:
	_bar_hi_gen += 1
	var gen := _bar_hi_gen
	if not is_inside_tree():
		_bar_hi = false
		return
	get_tree().create_timer(BAR_HI_HOLD).timeout.connect(func() -> void:
		if is_instance_valid(self) and gen == _bar_hi_gen:
			_bar_hi = false
			queue_redraw())


## 滚动条拇指现在该多亮：拖拽中 0.92，松手 0.6s 后回 0.68
func scroll_alpha() -> float:
	return BAR_ALPHA_HI if _bar_hi else BAR_ALPHA_LO


## T283 多选方框（行键 check）：14×14 圆角框，标上是金色 ✓（不画框）；pos＝左缘、竖直中线
func _draw_check(pos: Vector2, on: bool, dis: bool) -> void:
	if XUiSkin.detail_on():   # T338 D2：勾选框也接行内图标下移量
		pos.y += roundf(float(font_size) * XUiSkin.ICON_DY_K)
	if on:
		var c := XUiSkin.GOLD if not dis else XUiSkin.TEXT_3
		draw_polyline(PackedVector2Array([pos + Vector2(1, 0), pos + Vector2(6, 5), pos + Vector2(15, -6)]), c, 2.5, true)
		return
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(XUiSkin.text2_c() if not dis else XUiSkin.TEXT_3, 0.8)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(2)
	sb.draw(get_canvas_item(), Rect2(pos.x, pos.y - 7.0, 14.0, 14.0))


## T366 卡 H（R10～R12、R16～R20 零碎返修，O-633）总开关：false＝全部回到改前画法（图标角标、选线卡、标题角钮、主菜单子项、祭坛按钮、物品页、状态页、行尾原因都走旧样）
static var T366_V1 := true
## T254 3.0「用不了的行」：字 TEXT_3，被选中时提到 #c9cbd0（T300 小A核 P2-3）。DIS_SEL_ON＝false 回到选中也是 TEXT_3
static var DIS_SEL_ON := true
const DIS_SEL := Color("c9cbd0")


func dis_color(i: int) -> Color:
	return DIS_SEL if DIS_SEL_ON and i == index and active else XUiSkin.TEXT_3


## 滚动条宽：触屏版 8（手指找得到），旧 4
func scroll_w() -> float:
	return 8.0 if XUiSkin.TOUCH_V2 else SCROLL_W


## 选中放大后名字最大几号：行高的 0.6（46 行→27），130% 字号时不顶到行边
func sel_font_cap() -> int:
	return floori(row_height * 0.6)


## 名字放不下时先缩字（最小 min_fs），还放不下就截断加「…」（1B：两列物品名不再被硬裁成「治疗药水(」）。返回 [文字, 字号]
static func fit_text(f: Font, text: String, max_w: float, fs: int, min_fs: int) -> Array:
	if max_w <= 0.0 or text == "":
		return [text, fs]
	var s := fs
	while s > min_fs and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > max_w:
		s -= 1
	if f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x <= max_w:
		return [text, s]
	var n := text.length()
	while n > 1 and f.get_string_size(text.substr(0, n) + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > max_w:
		n -= 1
	return [text.substr(0, n) + "…", s]


## T886：名字前有不能截的一段（行键 prefix，「极限·」）：一起缩字，还放不下只截名字。返回 [名字, 字号, 前一段的宽]
static func fit_prefixed(f: Font, pre: String, text: String, max_w: float, fs: int, min_fs: int) -> Array:
	if pre == "":
		return fit_text(f, text, max_w, fs, min_fs) + [0.0]
	var s := int(fit_text(f, pre + text, max_w, fs, min_fs)[1])
	var pw := f.get_string_size(pre, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	return [fit_text(f, text, maxf(1.0, max_w - pw), s, s)[0], s, pw]


## T049 翻页：往后（d>0）或往前（d<0）整整一页（visible_rows 行）；到头不动返回 false。
## move_index＝选中项跟着挪一页（光标留在同一屏位置）；列表没焦点（active＝false）时只翻不挪，免得悄悄换了选中项。
func page(d: int, move_index := true) -> bool:
	var vis := visible_rows()
	var r := clampi(top_row + (vis if d > 0 else -vis), 0, maxi(rows_total() - vis, 0))
	var delta := r - top_row
	if delta == 0:
		return false
	if move_index and not items.is_empty():
		select(clampi(index + delta * columns, 0, items.size() - 1))
		scroll_to(r)   # select 已滚到看得见；再对齐成整页
	else:
		scroll_to(r)
	return true


func scroll_to(row: int) -> void:
	var r := clampi(row, 0, maxi(rows_total() - visible_rows(), 0))
	if r == top_row and _sub == 0.0:
		return
	top_row = r
	_sub = 0.0
	_relayout(true)


func _ensure_visible() -> bool:
	var row := floori(index / float(columns))
	var old := top_row
	var was_sub := _sub != 0.0
	if was_sub:
		var y := (row - top_row) * row_height - _sub
		if y >= 0.0 and y + row_height <= visible_rows() * row_height + 0.5:
			return false   # 拖出来的半行位置上这一行已完整可见：点选不动画面
	_sub = 0.0   # 要滚了：把拖出来的行内零头对齐成整行
	if row < top_row:
		top_row = row
	elif row >= top_row + visible_rows():
		top_row = row - visible_rows() + 1
	top_row = clampi(top_row, 0, maxi(rows_total() - visible_rows(), 0))
	return old != top_row or was_sub


func _relayout(instant := false) -> void:
	if bar == null:
		return
	bar.visible = active and not items.is_empty()
	if not items.is_empty():
		var r := cell_rect(index)
		if _sub != 0.0:   # 像素跟手：选中条跟着行半截滑进滑出（上下由列表的纵向裁剪切掉）
			bar.visible = active and r.end.y > 0.0 and r.position.y < visible_rows() * row_height
		else:
			bar.visible = active and r.position.y >= 0 and r.end.y <= visible_rows() * row_height + 0.5
		bar.move_to(r, instant or _sub != 0.0)
	queue_redraw()


## T886：名字下面另起一行的几段小字（行键 sub_spans：[{text, color}]），名字上移、宽度不受影响；这一行也放不下时从后往前省，第一段总留着。
## 用不了的行里这几段照原色画（菜单里多数招都「用不了」，等级不该跟着变暗）
const SPAN_GAP := 10.0
const SPAN_UP := 0.19     # 名字上移、小字下移（占行高的比例）
const SPAN_DOWN := 0.27


func sub_spans_w(f: Font, spans: Array, fs := -1) -> float:
	var sfs := sub_size if fs <= 0 else fs
	var w := 0.0
	for i in spans.size():
		var sp: Dictionary = spans[i]
		var bw := 14.0 if str(sp.get("badge_cat", "")) != "" else 0.0
		var gap := 6.0 if (i > 0 and bool(sp.get("keep", false))) else SPAN_GAP
		w += (gap if i > 0 else 0.0) + bw + f.get_string_size(str(sp.text) + str(sp.get("tail", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
	return w


func sub_spans_fit(f: Font, it: Dictionary, w: float) -> Array:
	var out: Array = (it.get("sub_spans", []) as Array).duplicate()
	while out.size() > 1 and sub_spans_w(f, out) > w:
		if bool(out[out.size() - 1].get("keep", false)):
			break   # P3-4：档次＋用途标始终保留，后续绘制按需微缩 1～2px
		out.pop_back()
	return out


## T828：按本行可用宽度与内容宽度计算右两列（right2、right）的实际字号与占位，保证不叠字、不裁字、左侧名字保留可读宽。
## 当 right2 为空串（例如血蓝条占位或差值为 0）时完整保留 r2_col_w，不破坏既有页面布局。
static func compute_right_columns(avail_w: float, right_text: String, right2_text: String, has_right2: bool,
		r2_col_w: float, num_font: Font, body_font: Font, base_r1_fs: int, base_r2_fs: int, r2_flexible := false) -> Dictionary:
	var r1_fs := base_r1_fs
	var r2_fs := maxi(base_r2_fs, 11)
	var has_r2_txt := has_right2 and right2_text != ""
	var has_r1_txt := right_text != ""
	var r2_w := body_font.get_string_size(right2_text, HORIZONTAL_ALIGNMENT_LEFT, -1, r2_fs).x if has_r2_txt else 0.0
	# T828 R1（P3-3/P3-4）：equip 页等可变右列先微缩过宽 right2 字号贴合列宽 r2_col_w，保持各行右对齐基准一致
	if has_r2_txt and r2_flexible and r2_col_w > 0.0:
		while r2_fs > RIGHT_MIN_FS - 1 and ceilf(r2_w) + (6.0 if r2_fs < base_r2_fs else RIGHT2_MIN_GAP) > r2_col_w:
			r2_fs -= 1
			r2_w = body_font.get_string_size(right2_text, HORIZONTAL_ALIGNMENT_LEFT, -1, r2_fs).x
	var r2_gap := 6.0 if (has_r2_txt and r2_fs < base_r2_fs) else RIGHT2_MIN_GAP
	var r2_slot := 0.0
	if has_right2:
		r2_slot = maxf(r2_col_w, ceilf(r2_w) + r2_gap) if has_r2_txt else r2_col_w
	var r1_w := num_font.get_string_size(right_text, HORIZONTAL_ALIGNMENT_LEFT, -1, r1_fs).x if has_r1_txt else 0.0
	# T828 R1（P3-5）：非 flexible 页（法宝浸染／角色名册等）在 right 为空时保持 name_gap = 0，与改前逐像素一致
	var name_gap := RIGHT_GAP if has_r1_txt else (RIGHT2_MIN_GAP if (has_r2_txt and r2_flexible) else 0.0)
	if (has_r1_txt or has_r2_txt) and avail_w > 0.0:
		var min_name_w := clampf(avail_w * 0.28, 44.0, 72.0)
		var budget := maxf(0.0, avail_w - min_name_w)
		# 先在保持 r2_col_w 右对齐基准的前提下缩小 right 字号；仍放不下时才回收 r2_slot 多余留白并继续缩字
		while r2_slot + r1_w + name_gap > budget and r1_fs > RIGHT_MIN_FS:
			r1_fs -= 1
			r1_w = num_font.get_string_size(right_text, HORIZONTAL_ALIGNMENT_LEFT, -1, r1_fs).x if has_r1_txt else 0.0
			name_gap = (8.0 if has_r1_txt else (6.0 if (has_r2_txt and r2_flexible) else 0.0))
		if r2_slot + r1_w + name_gap > budget:
			if has_r2_txt:
				while r2_slot + r1_w + name_gap > budget and r2_fs > RIGHT_MIN_FS - 1:
					r2_fs -= 1
					r2_w = body_font.get_string_size(right2_text, HORIZONTAL_ALIGNMENT_LEFT, -1, r2_fs).x
					r2_slot = maxf(ceilf(r2_w) + 6.0, budget - r1_w - name_gap)
					r2_slot = minf(r2_slot, maxf(r2_col_w, ceilf(r2_w) + 6.0))
				if r2_slot + r1_w + name_gap > budget:
					r2_slot = maxf(ceilf(r2_w) + 6.0, budget - r1_w - name_gap)
			elif has_right2 and r2_flexible:
				r2_slot = maxf(0.0, budget - r1_w - name_gap)
	var max_w := maxf(0.0, avail_w - r2_slot - r1_w - name_gap)
	return {
		"r1_fs": r1_fs,
		"r2_fs": r2_fs,
		"r1_w": r1_w,
		"r2_w": r2_w,
		"r2_slot": r2_slot,
		"name_gap": name_gap,
		"max_w": max_w,
	}


func _draw() -> void:
	var body := XUiSkin.font("body")
	var num := XUiSkin.font("num")
	var pol := XUiSkin.polish_on()
	if items.is_empty():
		if empty_center:
			XSkinTag.draw_empty(self, Rect2(0, 0, size.x, size.y), empty_text)
			return
		XUiSkin.ds(self, body, Vector2(XUiSkin.PAD, row_height / 2.0 + font_size * 0.35), empty_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, XUiSkin.TEXT_3)
		return
	var first := top_row * columns
	var last := mini(items.size(), (top_row + visible_rows() + (1 if _sub != 0.0 else 0)) * columns)
	_apply_clip()
	sel_scale.sel(index if active else null)
	if pre_press >= 0 and pre_press >= first and pre_press < last and not (pre_press == index and active):
		draw_rect(cell_rect(pre_press).grow_individual(-2.0, -1.0, -2.0, -1.0), Color(XUiSkin.SEL_FILL.darkened(0.35), PRE_PRESS_ALPHA))
	for i in range(first, last):
		var it: Dictionary = items[i]
		var r := cell_rect(i)
		if pol and not (i == index and active) and (floori(i / float(columns)) % 2) == 1:
			draw_rect(r.grow_individual(-2.0, -1.0, -2.0, -1.0), XUiSkin.zebra_c() if XUiSkin.detail_on() else Color(0.95, 0.90, 0.82, 0.026))   # T349 D1b：S2z 0.08
		var x := r.position.x + 14.0
		var base := r.position.y + r.size.y / 2.0
		var dis := bool(it.get("disabled", false))
		var sk := sel_scale.k(i)
		if check_column:
			if it.has("check"):
				_draw_check(Vector2(x + 2.0, base), int(it.check) == 1, dis)
			x += CHECK_W
		var icon = it.get("icon")
		var tex: Texture2D = icon if icon is Texture2D else (XUiSkin.icon(int(icon)) if (icon is int or icon is float) and int(icon) > 0 else null)
		if tex != null:
			var ir0 := Rect2(x, base - icon_size / 2.0, icon_size, icon_size)
			if XUiSkin.detail_on():   # T338 D2：统一图标出口（取整＋ICON_DY_K）
				ir0 = XUiSkin.inline_icon_rect(x, base, icon_size, font_size)
			var ir := XSkinSelScale.grow(ir0, sk)
			draw_texture_rect(tex, ir, false, Color(1, 1, 1, 0.45 if dis else 1.0))
			var overlay = it.get("icon_overlay")
			if overlay is Texture2D:
				draw_texture_rect(overlay, ir, false, Color(1, 1, 1, 0.45 if dis else 1.0))
			var badge = it.get("badge")
			if badge is Texture2D and not T366_V1:   # T366 R16：新标记改画成名字后的旧金小点（见下），不再在图标角上贴图
				var bs: Vector2 = (badge as Texture2D).get_size()
				var bk := 14.0 / maxf(bs.y, 1.0)
				draw_texture_rect(badge, Rect2(ir.position.x - 4, ir.position.y - 4, bs.x * bk, bs.y * bk), false)
			x = ir.end.x + 10.0
		var right := str(it.get("right", ""))
		var has_r2 := it.has("right2")
		var r2 := str(it.right2) if has_r2 else ""
		var end_x := r.end.x - 14.0
		# T366 R12：用不了的行被选中时行尾（right 左边）写一句原因小字（行键 reason）；名字让出这段宽。窄格（两列表）放不下名字＋原因＋数值时，原因顶掉数值
		var why := str(it.get("reason", "")) if (T366_V1 and dis and i == index and active) else ""
		var why_w := 0.0
		var col_lay := compute_right_columns(end_x - x, right, r2, has_r2, right2_w, num, body, right_size, right_size - 3, right2_flexible)
		if why != "":
			why_w = body.get_string_size(why, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size).x
			if right != "" and body.get_string_size(str(it.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + why_w + 24.0 + float(col_lay.r1_w) + float(col_lay.name_gap) > end_x - float(col_lay.r2_slot) - x:
				right = ""
				col_lay = compute_right_columns(end_x - x, right, r2, has_r2, right2_w, num, body, right_size, right_size - 3, right2_flexible)
		if has_r2:
			if r2 != "":
				var r2_fs: int = int(col_lay.r2_fs)
				var r2w: float = float(col_lay.r2_w)
				XUiSkin.ds(self, body, Vector2(end_x - r2w, base + r2_fs * 0.36), r2, HORIZONTAL_ALIGNMENT_LEFT, -1, r2_fs,
					dis_color(i) if dis else it.get("right2_color", XUiSkin.TEXT_2))
			end_x -= float(col_lay.r2_slot)
		var right_w: float = float(col_lay.r1_w)
		if right != "":
			var r1_fs: int = int(col_lay.r1_fs)
			var rc: Color = it.get("right_color", XUiSkin.TEXT)
			XUiSkin.ds(self, num, Vector2(end_x - right_w, base + r1_fs * 0.36), right, HORIZONTAL_ALIGNMENT_LEFT, -1, r1_fs,
				dis_color(i) if dis else rc)
		if why != "":
			XUiSkin.ds(self, body, Vector2(end_x - right_w - (float(col_lay.name_gap) if right_w > 0 else 0.0) - why_w, base + sub_size * 0.36), why, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size, DIS_SEL)
			why_w += 12.0
		var max_w := maxf(0.0, float(col_lay.max_w) - why_w)
		var col: Color = it.get("color", XUiSkin.TEXT)
		if i == index and active:
			col = XUiSkin.sel_text(col)
		var tags: Array = it.get("tags", [])
		var badge_w := 14.0 if (T366_V1 and it.get("badge") is Texture2D) else 0.0   # R16 旧金小点留宽，长名字先省略
		var shown_tags := []
		var tags_w := 0.0
		if not tags.is_empty():
			var min_name_w := minf(max_w * 0.45, 76.0)
			var tag_budget := maxf(0.0, max_w - badge_w - min_name_w)
			var used := 0.0
			for t in tags:
				var p := XSkinTag.parse(t)
				if str(p[0]) == "":
					continue
				var tw0 := XSkinTag.width(str(p[0]))
				var add := (XSkinTag.GAP * 2.0 if shown_tags.is_empty() else XSkinTag.GAP) + tw0
				if used + add <= tag_budget:
					shown_tags.append(t)
					used += add
				else:
					break
			tags_w = used
		var spans := sub_spans_fit(body, it, max_w)
		if not spans.is_empty():
			var sfs := sub_size
			while sfs > 11 and sub_spans_w(body, spans, sfs) > max_w + 6.0:
				sfs -= 1
			var py := base + r.size.y * SPAN_DOWN + sfs * 0.36
			var px := x
			for si in spans.size():
				var sp: Dictionary = spans[si]
				if si > 0:
					px += 6.0 if bool(sp.get("keep", false)) else SPAN_GAP
				var bc := str(sp.get("badge_cat", ""))
				var sc: Color = sp.get("color", XUiSkin.TEXT_2)
				if bc != "":
					XTianqiSkillCategory.draw_badge(self, bc, Vector2(px + 5.5, py - sfs * 0.34), 5.5, 1.0, sc)
					px += 14.0
				XUiSkin.ds(self, body, Vector2(px, py), str(sp.text), HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, sc)
				px += body.get_string_size(str(sp.text), HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
				if str(sp.get("tail", "")) != "":   # 紧跟着换一种颜色的一截（「10 +4」的 +4）
					XUiSkin.ds(self, body, Vector2(px, py), str(sp.tail), HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, sp.get("tail_color", XUiSkin.TEXT_2))
					px += body.get_string_size(str(sp.tail), HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x
			base -= r.size.y * SPAN_UP
		var pre := str(it.get("prefix", ""))
		var lead := str(it.get("lead", ""))   # 前缀再往前的一截（挂机顺序的序号），同名字一色，也不截
		var fit := fit_prefixed(body, lead + pre, str(it.get("text", "")), maxf(16.0, max_w - tags_w - badge_w), XSkinSelScale.fs(font_size, sk, sel_font_cap()), min_font_size)
		var text: String = fit[0]
		var fs: int = fit[1]
		if lead + pre != "":
			var lw := 0.0
			if lead != "":
				XUiSkin.ds(self, body, Vector2(x, base + fs * 0.36), lead, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, dis_color(i) if dis else col)
				lw = body.get_string_size(lead, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			XUiSkin.ds(self, body, Vector2(x + lw, base + fs * 0.36), pre, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, XUiSkin.GOLD)
			x += fit[2]
			max_w -= fit[2]
		XUiSkin.ds(self, body, Vector2(x, base + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, dis_color(i) if dis else col)
		var after := 0.0   # 小标占掉的宽（sub 接在小标后面）
		if not shown_tags.is_empty():
			var tx := x + body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + XSkinTag.GAP * 2.0
			for t in shown_tags:
				var p := XSkinTag.parse(t)
				if str(p[0]) == "":
					continue
				var tw_need := XSkinTag.width(str(p[0]))
				if tx + tw_need > x + max_w + 1.0:
					break
				var tw2 := XSkinTag.draw(self, Vector2(tx, base), str(p[0]), dis_color(i) if dis else p[1])
				tx += tw2 + XSkinTag.GAP
				after += tw2 + XSkinTag.GAP
			after += XSkinTag.GAP
		if T366_V1 and it.get("badge") is Texture2D:   # T366 R16：名字（和小标）后一枚旧金小点
			var dx := x + body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + after + 9.0
			if dx + 4.0 < x + max_w:
				draw_circle(Vector2(dx, base), 4.0, Color(XUiSkin.GOLD, 0.45 if dis else 1.0))
				after += 14.0
		var sub := str(it.get("sub", ""))
		if sub != "":
			var tw := body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + after
			var sx := x + tw + 10.0
			if sx < x + max_w - 20.0:
				XUiSkin.ds(self, body, Vector2(sx, base + sub_size * 0.36), sub, HORIZONTAL_ALIGNMENT_LEFT, x + max_w - sx, sub_size, XUiSkin.TEXT_2)
	if scrollable():
		var track := Rect2(size.x - scroll_w(), 0, scroll_w(), visible_rows() * row_height)
		var h := maxf(track.size.y * visible_rows() / float(rows_total()), 16.0)
		var y := (track.size.y - h) * top_row / float(maxi(rows_total() - visible_rows(), 1))
		if _sub != 0.0 or _bar_hi:
			y = (track.size.y - h) * clampf(scroll_px / maxf(max_scroll_px(), 1.0), 0.0, 1.0)
		XUiSkin.draw_scrollbar(self, track, y, h, Color(1, 1, 1, 0.06), Color(XUiSkin.LINE, 0.55))
		if _bar_hi and pol:   # 拖拽中高亮：在常态 0.68 的拇指上再叠一层，合成 0.92
			var gsb := StyleBoxFlat.new()
			gsb.bg_color = Color(0.78, 0.69, 0.54, 1.0 - (1.0 - BAR_ALPHA_HI) / (1.0 - BAR_ALPHA_LO))
			gsb.set_corner_radius_all(maxi(2, int(track.size.x * 0.5)))
			gsb.draw(get_canvas_item(), Rect2(track.position.x + 0.5, y, maxf(2.0, track.size.x - 1.0), maxf(8.0, h)))


## 像素跟手时只裁上下、不裁左右：D51 外置小箭头在行左 -22，整控件 clip_contents 会把它裁掉，
## 所以只在行有半截位移时给画布项开剪裁，并把自定义矩形左右各放宽 CLIP_SIDE。静止（零头为 0）时关掉，和旧画法逐像素相同
func _apply_clip() -> void:
	var ci := get_canvas_item()
	var on := _sub != 0.0 and XUiSkin.detail_on()
	RenderingServer.canvas_item_set_clip(ci, on)
	if on:
		RenderingServer.canvas_item_set_custom_rect(ci, true, clip_rect())
	else:
		RenderingServer.canvas_item_set_custom_rect(ci, false)


func clip_rect() -> Rect2:
	return Rect2(-CLIP_SIDE, 0.0, size.x + CLIP_SIDE * 2.0, visible_rows() * row_height)
