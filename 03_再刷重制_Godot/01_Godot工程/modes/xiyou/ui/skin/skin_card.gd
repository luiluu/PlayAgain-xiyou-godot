class_name XSkinCard
extends Control
## 【cc·天启篇·未经审查】详情牌：黑面板上从上往下排 图标＋名字（思源宋体，品质色）、一行辅助小字、说明（自动换行）、
## 若干分节（旧金小标题＋左名右值的行，或一段文字）、底部一排按钮（主按钮绯红渐变，焦点按钮带红乙选中条）。
## 内容太长时从下往上裁（说明、分节被按钮挡住的部分不画）；按钮总在底部。
## T288 卡 S（长说明卡分节）：分节多两种写法——cells（两列「名 值」格子）、行的 dim（还没到的分支画暗字），节可带 size（字号，行距 1.6 倍）；
## fold 开时放不下不再硬裁：牌底 56 高渐隐＋「Y 看完整说明 ▾」，按 Y 或点这一条，牌向左展开成 2 倍宽、整高（expand_bounds），
## 再按 Y／点一下／取消收回；展开后还放不下就能滚（手指拖、滚轮、上下键）。fold 关（默认）时画法与之前一样。

signal button_pressed(index: int)
signal expanded_changed(on: bool)

var icon: Texture2D
var icon_overlay: Texture2D
var title := ""
## T886：名字前不截的一段（「极限·」，金色）；每次 setup 不给就清掉
var title_prefix := ""
var title_color := XUiSkin.TEXT
var title_size := XUiSkin.FS_CARD
## T893：技能名下一行合成标签（XTianqiSkillCategory.tag_parts 返回值，含 key/name/color/badge/tip/parts/line）；每次 setup 不给就清掉
var category_tag: Dictionary = {}
var subtitle := ""
var notice := ""
var desc := ""
## [{title, lines: [{left, right, color, right_color}]}] 或 [{title, text}] 或 [{title, rows: [{text, color, spans, dim}]}]（每行自动换行、各自颜色；title 可空）
## 或 [{title, cells: [[名, 值], …]}]（T288：两列格子，名次要字、值正文；一格放不下半宽就独占一行）；各节可带 size（rows／cells 的字号）
var sections: Array = []
## 底部按钮之上给别的控件（如「给谁用」目标列表）留的高度：说明、分节画到这里为止
var reserve_bottom := 0.0
## [{text, primary, disabled}]（disabled：变暗、不触发）
var buttons: Array = []
var button_index := -1
var pad := XUiSkin.PAD_LG
## T024 选中放大：焦点按钮的字放大（按钮框不变，字放不下就不放大）
var sel_scale: XSkinSelScale
const BUTTON_H := 46.0
## 按钮高（T603：手机上要大一点的页面自己改，默认照旧）
var button_h := BUTTON_H
const LINE_H := 30.0
const SECTION_H := 36.0

## ---- T288 长说明卡 ----
## 牌边描边色（透明＝不画；说明卡按品质上色）
var border_color := Color(0, 0, 0, 0)
## 放不下时渐隐＋「看完整说明」可展开；false＝照旧从下面裁
var fold := false
## 展开后牌的上下沿（画布坐标）
var expand_bounds := Vector2(XUiSkin.TOP, XUiSkin.BOTTOM)
## 展开时向左展开成 2 倍宽；false＝宽度不变、只往上下长（战斗详情卡：不盖住战技列表和角色，小A核 P2-1）
var expand_wide := true
var expanded := false
## T360 F-11：浮层说明卡（XHelpCard 按节画的那张）：XUiSkin.detail_on() 开时底画 S3 暖炭实底＋柔投影，不画烟底亮雾边；常规右牌不设
var floating_s3 := false
var scroll := 0.0
## 仅展开态（Y 详情）才显示的补充规则节，收起时隐藏但会触发「Y 详情 ▾」入口
var detail_sections: Array = []
const FADE_H := 56.0
const STRIP_H := 40.0
const SCROLL_STEP := 54.0
var _overflow := false
var _max_scroll := 0.0
var _content_key := ""
var _sheet: Control
## 画的时候：_top_cut 以上、_cut_y 以下的行不画；_fade_y 往下的行渐淡（牌底渐隐）
var _top_cut := -INF
var _cut_y := INF
var _fade_y := INF
var _drag := XSkinDrag.new()
var _press := -1   # T339 D3：按着的按钮（按下 0ms 微缩压暗，松手清）
var _cat_tip_open := false
var _cat_tag_rect := Rect2()
var _sheet_cat_tag_rect := Rect2()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	sel_scale = XSkinSelScale.attach(self)
	resized.connect(queue_redraw)


func setup(d: Dictionary) -> XSkinCard:
	icon_overlay = d.get("icon_overlay")
	title_prefix = ""
	category_tag = {}
	detail_sections = []
	for k in d:
		set(k, d[k])
	var cat_key := str([title_prefix + title, category_tag.get("line", ""), subtitle, desc, sections, detail_sections])
	if cat_key != _content_key:
		_cat_tip_open = false
	if not fold:   # fold 由真切假（如技能页切到渡鸦账本说明）：展开的牌收掉，Y／取消回到页面（小A核 P2-2）
		_overflow = false
		_content_key = cat_key
		if expanded:
			set_expanded(false)
	else:
		if cat_key != _content_key:   # 换了一张牌：收起、回到顶
			_content_key = cat_key
			scroll = 0.0
			if expanded:
				set_expanded(false)
	queue_redraw()
	if _sheet != null and _sheet.visible:
		_sheet.queue_redraw()
	return self


## T893：点击类别合成标签，切换显示／收起一句短解释（从唯一数据源 XTianqiSkillCategory.tip 读）
func toggle_category_tip() -> void:
	if category_tag.is_empty():
		return
	_cat_tip_open = not _cat_tip_open
	queue_redraw()
	if _sheet != null and _sheet.visible:
		_sheet.queue_redraw()


func is_category_tip_open() -> bool:
	return _cat_tip_open and not category_tag.is_empty()


## 说明、分节能画到的最低处（按钮和 reserve_bottom 之上）
func content_bottom() -> float:
	return size.y - pad - (button_h + XUiSkin.GRID if not buttons.is_empty() else 0.0) - reserve_bottom


func button_rect(i: int) -> Rect2:
	var n := buttons.size()
	if n == 0:
		return Rect2()
	var gap := XSkinConfirm.btn_gap()   # T349 D1b：钮距 12px
	var w := (size.x - pad * 2 - gap * (n - 1)) / n
	return Rect2(pad + i * (w + gap), size.y - pad - button_h, w, button_h)


## 牌宽 width 时内容（不裁）要多高：牌头＋各节＋上下内边距＋按钮
func natural_height(width: float) -> float:
	var y := _body(self, pad, pad, width - pad * 2, INF, true)
	return y + pad + (button_h + XUiSkin.GRID if not buttons.is_empty() else 0.0) + reserve_bottom


## 收起时牌底「看完整说明」这一条（整条可点）
func strip_rect() -> Rect2:
	var cb := content_bottom()
	return Rect2(0, cb - FADE_H + 8.0, size.x, FADE_H + pad - 8.0)


func can_expand() -> bool:
	return fold and _overflow


func set_expanded(on: bool) -> void:
	if on == expanded:
		return
	expanded = on
	scroll = 0.0
	if on:
		if _sheet == null:
			_sheet = Control.new()
			_sheet.clip_contents = true
			_sheet.z_index = 20
			_sheet.mouse_filter = Control.MOUSE_FILTER_STOP
			_sheet.draw.connect(_draw_sheet)
			_sheet.gui_input.connect(_sheet_input)
			add_child(_sheet)
		var r := expanded_rect()
		_sheet.position = r.position
		_sheet.size = r.size
		_sheet.visible = true
		_sheet.queue_redraw()
	elif _sheet != null:
		_sheet.visible = false
	_drag.release()
	queue_redraw()
	expanded_changed.emit(on)


## 展开后的牌（本牌坐标）：右沿不动向左展开成 2 倍宽（画面放不下就贴左边 16），上下取 expand_bounds
func expanded_rect() -> Rect2:
	var g := get_global_rect().position if is_inside_tree() else position
	var vw := get_viewport_rect().size.x if is_inside_tree() else 1280.0
	var w2 := minf(size.x * (2.0 if expand_wide else 1.0), vw - 32.0)
	var x := clampf(g.x + size.x - w2, 16.0, maxf(16.0, vw - 16.0 - w2))
	return Rect2(Vector2(x, expand_bounds.x) - g, Vector2(w2, maxf(0.0, expand_bounds.y - expand_bounds.x)))


func scroll_by(dy: float) -> void:
	scroll = clampf(scroll + dy, 0.0, _max_scroll)
	if _sheet != null:
		_sheet.queue_redraw()


static func _is_y(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k := event as InputEventKey
		return k.pressed and not k.echo and k.keycode == KEY_Y
	if event is InputEventJoypadButton:
		var j := event as InputEventJoypadButton
		return j.pressed and j.button_index == JOY_BUTTON_Y
	return false


## Y 展开／收起、展开时上下键滚动、取消收回：在页面收键之前先看（只在可展开或已展开时管）
func _input(event: InputEvent) -> void:
	if not fold or not is_visible_in_tree() or not (expanded or _overflow):
		return
	if _is_y(event):   # Y 只管展开／收回这张牌，不放行给页面（战斗里不再顺带关详情，小A核 P2-1）
		set_expanded(not expanded)
		XSound.system(0)
		XKeyMap.handled(self)
		return
	if not expanded:
		return
	if event.is_action_pressed("ui_accept"):   # 展开时确定键不落到下面的列表（防误放技能、误用物品）
		XKeyMap.handled(self)
	elif event.is_action_pressed("ui_cancel"):
		set_expanded(false)
		XKeyMap.handled(self)
	elif event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		scroll_by(-SCROLL_STEP if event.is_action("ui_up") else SCROLL_STEP)
		XKeyMap.handled(self)


## 处理按钮的方向键／确定（页面焦点在牌上时转进来）
func handle_input(event: InputEvent) -> bool:
	if buttons.is_empty():
		return false
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		var d := -1 if event.is_action("ui_left") else 1
		button_index = 0 if button_index < 0 else posmod(button_index + d, buttons.size())   # 第一次按左右先落到第一个按钮
		queue_redraw()
		return true
	if event.is_action_pressed("ui_accept") and button_index >= 0:
		if not bool(buttons[button_index].get("disabled", false)):
			button_pressed.emit(button_index)
		return true
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed and event.button_index == MOUSE_BUTTON_LEFT and _press >= 0:
		_press = -1
		queue_redraw()
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		for i in buttons.size():
			if button_rect(i).has_point(event.position):
				button_index = i
				_press = i if not bool(buttons[i].get("disabled", false)) else -1
				queue_redraw()
				if not bool(buttons[i].get("disabled", false)):
					button_pressed.emit(i)
				accept_event()
				return
		if not category_tag.is_empty() and _cat_tag_rect.has_point(event.position):
			toggle_category_tip()
			XSound.system(0)
			accept_event()
			return
		if can_expand() and not expanded and strip_rect().has_point(event.position):
			set_expanded(true)
			XSound.system(0)
			accept_event()


## 展开的牌：滚轮、手指拖滚动；点一下（没拖）收回
func _sheet_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			scroll_by(-SCROLL_STEP if mb.button_index == MOUSE_BUTTON_WHEEL_UP else SCROLL_STEP)
			_sheet.accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag.press(mb.position, scroll)
			elif _drag.release():
				if not category_tag.is_empty() and _sheet_cat_tag_rect.has_point(mb.position):
					toggle_category_tip()
					XSound.system(0)
				else:
					set_expanded(false)
					XSound.system(0)
			_sheet.accept_event()
	elif event is InputEventMouseMotion and _drag.active():
		var to := _drag.motion((event as InputEventMouseMotion).position, XSkinDrag.is_touch_event(event))
		if not is_nan(to):
			scroll_by(to - scroll)
		_sheet.accept_event()


func _draw() -> void:
	if expanded:
		return   # 展开时由 _sheet 画整张
	var ci := get_canvas_item()
	var pol := XUiSkin.polish_on()
	if floating_s3 and XUiSkin.detail_on():
		draw_float_s3(ci, Rect2(Vector2.ZERO, size))
	else:
		XUiSkin.shadow_style().draw(ci, Rect2(Vector2.ZERO, size))
		XUiSkin.panel_style().draw(ci, Rect2(Vector2.ZERO, size))
	_draw_border(ci, Rect2(Vector2.ZERO, size))
	if pol and size.x >= 260.0 and size.y >= 240.0:
		var seal := XSkinArt.part("seven_seal_128x128")
		if seal != null:
			var bottom_y := content_bottom()
			var sr := Rect2(Vector2(size.x - 108.0 - pad * 0.5, maxf(pad, bottom_y - 104.0)).round(), Vector2(108.0, 108.0))
			draw_texture_rect(seal, sr, false, Color(0.95, 0.84, 0.62, 0.055))
	var bottom := content_bottom()
	_overflow = false
	if fold:
		_overflow = not detail_sections.is_empty() or natural_height(size.x) > size.y + 0.5
	if _overflow:
		_fade_y = bottom - FADE_H
		_body(self, pad, pad, size.x - pad * 2, bottom - 20.0, false)
		_fade_y = INF
		_draw_strip(self, Rect2(0, bottom - 24.0, size.x, 24.0), _strip_text(false))
	else:
		_body(self, pad, pad, size.x - pad * 2, bottom, false)
	sel_scale.sel(button_index if button_index >= 0 and button_index < buttons.size() else null)
	var body := XUiSkin.font("body")
	for i in buttons.size():
		var r := button_rect(i)
		var b: Dictionary = buttons[i]
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(XUiSkin.btn_radius(button_h))
		if bool(b.get("primary", false)) and not bool(b.get("disabled", false)):
			XUiSkin.primary_button_style(sb, i == button_index)
		else:
			sb.bg_color = Color(0.06, 0.05, 0.048, 0.38) if pol else Color(0, 0, 0, 0)
			sb.border_color = Color(XUiSkin.line_c(), 0.52) if pol else Color(XUiSkin.LINE, 0.55)
			sb.set_border_width_all(1)
		sb.bg_color = XSkinButton.press_color(sb.bg_color, _press == i)
		r = XSkinButton.press_rect(r, _press == i)
		if i == button_index and XUiSkin.detail_on():
			sb.shadow_size = 0   # T349 D1b：焦点由双环表达，不再垫红晕
		sb.draw(ci, r)
		if i == button_index:
			if not XUiSkin.detail_on():
				XUiSkin.draw_select(ci, r.grow(3), XUiSkin.breath_alpha())
			elif XUiSkin.show_focus_ring():
				XUiSkin.draw_focus_ring(ci, r, XUiSkin.btn_radius(button_h))   # T349 D1b
		var t := str(b.get("text", ""))
		var bfs := XSkinSelScale.fs(XUiSkin.FS_LIST, sel_scale.k(i), floori(r.size.y * 0.66))
		var tw := body.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
		if bfs != XUiSkin.FS_LIST and tw > r.size.x - 12.0:
			bfs = XUiSkin.FS_LIST
			tw = body.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
		XUiSkin.ds(self, body, Vector2(r.position.x + (r.size.x - tw) / 2.0, r.position.y + r.size.y / 2.0 + bfs * 0.36), t,
			HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, XUiSkin.TEXT_3 if bool(b.get("disabled", false)) else XUiSkin.TEXT)


## 浮层实底（T360 F-11）：柔投影＋S3 暖炭九宫（94% 不透明），没有亮雾边
static func draw_float_s3(ci: RID, r: Rect2) -> void:
	var sh := StyleBoxFlat.new()
	sh.draw_center = false
	sh.shadow_color = Color(0, 0, 0, 0.55)
	sh.shadow_size = 12
	sh.shadow_offset = Vector2(0, 8)
	sh.set_corner_radius_all(XUiSkin.RADIUS)
	sh.draw(ci, r)
	RenderingServer.canvas_item_add_nine_patch(ci, r, Rect2(0, 0, 96, 96), XSkinConfirm.s3_panel_tex().get_rid(), Vector2(24, 24), Vector2(24, 24),
		RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, Color.WHITE)


func _draw_border(ci: RID, r: Rect2) -> void:
	if border_color.a <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = border_color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(XUiSkin.RADIUS)
	sb.draw(ci, r)


## 展开的牌：整张面板＋内容（往上滚 scroll）＋牌底「收起」一条；_sheet 自己裁掉出界的部分
func _draw_sheet() -> void:
	var s := _sheet
	var r := Rect2(Vector2.ZERO, s.size)
	var ci := s.get_canvas_item()
	var pol := XUiSkin.polish_on()
	XUiSkin.panel_style().draw(ci, r)
	if XUiSkin.detail_on():   # T349 D1b：展开面是浮层，底用 S3
		RenderingServer.canvas_item_add_nine_patch(ci, r, Rect2(0, 0, 96, 96), XSkinConfirm.s3_panel_tex().get_rid(), Vector2(24, 24), Vector2(24, 24),
			RenderingServer.NINE_PATCH_STRETCH, RenderingServer.NINE_PATCH_STRETCH, true, Color.WHITE)
	else:
		s.draw_rect(r, Color(XUiSkin.panel_low_c(), 0.62 if pol else 0.55))   # 压在下面的列表上，面板要不透明些
	_draw_border(ci, r)
	var bottom := s.size.y - pad - STRIP_H
	_top_cut = pad
	_cut_y = bottom
	_fade_y = bottom - 28.0 if scroll < _max_scroll - 0.5 else INF
	var end := 0.0
	if detail_sections.is_empty():
		end = _body(s, pad, pad - scroll, s.size.x - pad * 2, INF, false)
	else:
		var saved_secs := sections
		sections = saved_secs + detail_sections
		end = _body(s, pad, pad - scroll, s.size.x - pad * 2, INF, false)
		sections = saved_secs
	_top_cut = -INF
	_cut_y = INF
	_fade_y = INF
	_max_scroll = maxf(0.0, end + scroll - bottom)
	scroll = clampf(scroll, 0.0, _max_scroll)
	if _max_scroll > 0.0:   # 右边一条细滚动条（美化态拓宽至 6px 圆角暖金）
		var track := bottom - pad
		var th := maxf(24.0, track * track / (track + _max_scroll))
		var ty := pad + (track - th) * (scroll / _max_scroll)
		if pol:
			XUiSkin.draw_scrollbar(s, Rect2(s.size.x - 10.0, pad, 6.0, track), ty, th)
		else:
			s.draw_rect(Rect2(s.size.x - 6.0, ty, 3.0, th), Color(XUiSkin.LINE, 0.45))
	XUiSkin.draw_divider(s, pad, s.size.x - pad, bottom + 6.0, false, 1.0)
	_draw_strip(s, Rect2(0, bottom + 6.0, s.size.x, s.size.y - pad * 0.5 - bottom - 6.0), _strip_text(true))


func _strip_text(open: bool) -> String:
	var touch := XSkinKeyHints.touch_mode()
	if open:
		return "收起 ▴" if touch else "Y 收起 ▴"
	return "详情 ▾" if touch else "Y 详情 ▾"


## 牌底居中一行提示（「看完整说明 ▾」「收起 ▴」），r 是这一条
func _draw_strip(t: Control, r: Rect2, text: String) -> void:
	var body := XUiSkin.font("body")
	var fs := XUiSkin.FS_AUX
	var tw := body.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	XUiSkin.ds(t, body, Vector2(r.position.x + (r.size.x - tw) / 2.0, r.position.y + r.size.y / 2.0 + fs * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, XUiSkin.TEXT_2)


## 这一行（y 起、高 lh）画多亮：0＝不画（在 _top_cut 之上或 _cut_y 之下）；_fade_y 往下渐淡
func _vis(y: float, lh: float) -> float:
	if y < _top_cut - 2.0 or y + lh > _cut_y + 0.5:
		return 0.0
	if y + lh > _fade_y:
		return clampf(1.0 - (y + lh - _fade_y) / FADE_H, 0.12, 1.0)
	return 1.0


func _fa(c: Color, a: float) -> Color:
	return Color(c, c.a * a) if a < 1.0 else c


## 牌头＋各节，从 (x0, y) 往下排，宽 w；画在 t 上（dry：只量不画）。bottom 以下的不画（行、节放不下就停）；
## 展开滚动、渐隐时按 _vis 定每行画不画、多亮。返回排完的 y。
func _body(t: Control, x0: float, y: float, w: float, bottom: float, dry: bool) -> float:
	var body := XUiSkin.font("body")
	var head := XUiSkin.font("title")
	var num := XUiSkin.font("num")
	var pol := XUiSkin.polish_on()
	var x := x0
	if icon != null:
		if not dry and _vis(y, 48.0) > 0.0:
			var ir := XUiSkin.inline_icon_rect(x, y + 24.0, 48.0, title_size) if XUiSkin.detail_on() else Rect2(x, y, 48, 48)
			t.draw_texture_rect(icon, ir, false)
			if icon_overlay != null:
				t.draw_texture_rect(icon_overlay, ir, false)
		x += 48 + 12
	if title != "":
		if not dry and _vis(y, 48.0) > 0.0:
			var ty := y + (48 - title_size) / 2.0 + title_size * 0.86 if icon != null else y + title_size * 0.86
			var fit := XSkinList.fit_prefixed(head, title_prefix, title, x0 + w - x, title_size, 20)   # 长名字先缩到 20 号，再放不下加省略号
			if title_prefix != "":
				XUiSkin.ds(t, head, Vector2(x, ty), title_prefix, HORIZONTAL_ALIGNMENT_LEFT, -1, fit[1], XUiSkin.GOLD)
				x += fit[2]
			XUiSkin.ds(t, head, Vector2(x, ty), fit[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fit[1], title_color)
		y += maxf(48.0 if icon != null else 0.0, title_size * 1.25)
	if not dry:
		if t == self:
			_cat_tag_rect = Rect2()
		else:
			_sheet_cat_tag_rect = Rect2()
	if not category_tag.is_empty():
		y = _draw_category_tag(t, body, x0, y, w, bottom, dry)
	if subtitle != "":
		y += 4
		if not dry and _vis(y, XUiSkin.FS_AUX_MAX) > 0.0:
			if XUiSkin.detail_on():
				var sfit := XSkinList.fit_text(body, subtitle, w, XUiSkin.FS_AUX, XUiSkin.FS_AUX)   # T360 F-10：超长加省略号，不被右缘硬截断
				XUiSkin.ds(t, body, Vector2(x0, y + XUiSkin.FS_AUX_MAX * 0.86), str(sfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX, XUiSkin.TEXT_2)
			else:
				XUiSkin.ds(t, body, Vector2(x0, y + XUiSkin.FS_AUX_MAX * 0.86), subtitle, HORIZONTAL_ALIGNMENT_LEFT, w, XUiSkin.FS_AUX, XUiSkin.TEXT_2)
		y += XUiSkin.FS_AUX_MAX + 6
	if notice != "":
		y += 6
		var nranges := XSkinText.wrap_ranges(notice, body, XUiSkin.FS_AUX, w - 20.0)   # T338 D2：避头尾＋防孤字
		var nlh := roundf(XUiSkin.FS_AUX * 1.45)
		var ncnt := maxi(1, nranges.size())
		var nh := float(ncnt) * nlh + 10.0
		if y + nh <= bottom:
			if not dry and _vis(y, nh) > 0.0:
				var nsb := StyleBoxFlat.new()
				nsb.bg_color = Color(0.14, 0.105, 0.068, 0.72) if pol else Color(XUiSkin.GOLD, 0.14)
				nsb.border_color = Color(XUiSkin.GOLD, 0.55)
				nsb.set_border_width_all(1)
				nsb.set_corner_radius_all(XUiSkin.ROW_RADIUS)
				nsb.draw(t.get_canvas_item(), Rect2(x0, y, w, nh))
				if pol:
					t.draw_rect(Rect2(x0 + 1.0, y + 4.0, 2.5, maxf(4.0, nh - 8.0)), Color(XUiSkin.GOLD, 0.85))
				for li in nranges.size():
					var r := nranges[li]
					XUiSkin.ds(t, body, Vector2(x0 + 10.0, y + 5.0 + float(li) * nlh + XUiSkin.FS_AUX * 0.96), notice.substr(r.x, r.y - r.x), HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX, XUiSkin.GOLD_LIGHT)   # -1：XSkinText 允许行尾挂出标点，不能按 w 裁
			y += nh + 4
	if desc != "":
		y += 8
		for part in (desc.split("\n", false) if fold else PackedStringArray([desc])):
			y = _paragraph(t, body, part, y, x0, w, XUiSkin.FS_AUX_MAX, XUiSkin.TEXT_2 if fold else XUiSkin.TEXT, bottom, [], dry)
	for sec in sections:
		var has_title := str(sec.get("title", "")) != ""
		var min_sec_h := (SECTION_H if has_title else 14.0) + (roundf(float(int(sec.get("size", XUiSkin.FS_AUX))) * 1.5) if (not dry and has_title) else 0.0)
		if y + min_sec_h > bottom:
			break
		var big: bool = sec.has("size")
		var fs := int(sec.get("size", XUiSkin.FS_AUX))
		var lh := roundf(fs * 1.6) if big else -1.0
		y += 6
		var va := _vis(y, SECTION_H if has_title else 12.0)
		if not dry and va > 0.0:
			XUiSkin.draw_divider(t, x0, x0 + w, y, false, va)
		y += 6 if not has_title else 4
		if has_title:
			if not dry and va > 0.0:
				var sx := x0
				if pol:
					t.draw_rect(Rect2(x0, y + XUiSkin.FS_AUX_MAX * 1.1 - 12.0, 2.0, 12.0), _fa(Color(XUiSkin.GOLD, 0.88), va))
					sx += 7.0
				XUiSkin.ds(t, body, Vector2(sx, y + XUiSkin.FS_AUX_MAX * 1.1), str(sec.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, w - (sx - x0), XUiSkin.FS_AUX_MAX, _fa(XUiSkin.GOLD, va))
			y += SECTION_H - 10
		if sec.has("kv_rows"):
			y = _kv_rows(t, body, sec.kv_rows, y, x0, w, fs, lh, bottom, dry)
		var sec_rows: Array = sec.get("rows", [])
		var ov_fmt := str(sec.get("overflow_hint", ""))
		for ri in sec_rows.size():
			var row: Dictionary = sec_rows[ri]
			var col: Color = XUiSkin.TEXT_3 if bool(row.get("dim", false)) else row.get("color", XUiSkin.TEXT_2)
			var line := str(row.get("text", ""))
			var row_fs := fs
			if bool(row.get("fit_width", false)):
				while row_fs > 1 and body.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, row_fs).x > w:
					row_fs -= 1
			if not dry and ov_fmt != "":
				var row_lh := lh if lh >= 0.0 else roundf(float(row_fs) * (1.56 if XUiSkin.polish_on() and XUiSkin.font_mult() <= 1.05 else 1.5))
				var row_h := float(XSkinText.wrap_ranges(line, body, row_fs, w).size()) * row_lh
				var rem := sec_rows.size() - ri
				if (rem > 1 and y + row_h + row_lh > bottom) or (rem == 1 and y + row_h > bottom):
					if y + row_lh <= bottom:
						y = _paragraph(t, body, ov_fmt % rem, y, x0, w, row_fs, XUiSkin.TEXT_3, bottom, [], false, lh)
					break
			y = _paragraph(t, body, line, y, x0, w, row_fs, col, bottom, row.get("spans", []), dry, lh)
		if sec.has("cells"):
			y = _cells(t, body, sec.cells, y, x0, w, fs, roundf(fs * 1.6), bottom, dry)
		if sec.has("text"):
			y = _paragraph(t, body, str(sec.text), y, x0, w, XUiSkin.FS_AUX, XUiSkin.TEXT_2, bottom, [], dry)
		var lfs := XUiSkin.FS_AUX if LINES_V2 else 15
		var nfs := XUiSkin.fs(21) if LINES_V2 else 21
		var llh := line_h()
		for ln in sec.get("lines", []):
			if y + llh > bottom:
				break
			if not dry and _vis(y, llh) > 0.0:
				var base := y + llh / 2.0
				XUiSkin.ds(t, body, Vector2(x0, base + lfs * 0.36), str(ln.get("left", "")), HORIZONTAL_ALIGNMENT_LEFT, w * 0.6, lfs, ln.get("color", XUiSkin.TEXT_2))
				var rt := str(ln.get("right", ""))
				if rt != "":
					# 右标签：带汉字（「现在」「默认」）走正文字、同左边字号（T300 小A核 P2-4）；数字和符号（→▲▼✓✗）照旧窄体数字字（T304 小A核 P2-1）
					var rf: Font = body if LINES_V2 and _has_cjk(rt) else num
					var rfs := lfs if rf == body and LINES_V2 else nfs
					var rw := rf.get_string_size(rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x
					XUiSkin.ds(t, rf, Vector2(x0 + w - rw, base + rfs * 0.36), rt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs, ln.get("right_color", XUiSkin.TEXT))
			y += llh
	return y


## T300 小A核 P2-4：「可选」这类 lines 节的字号跟字体大小设置（左 FS_AUX、右数字 fs(21)），行高随字号撑开（130% 时 30→34）。
## false＝写死 15／21、行高 30（旧）
static var LINES_V2 := true


## lines 节的行高：不小于 LINE_H，字号放大时按数字字号×1.25 撑开
static func line_h() -> float:
	return maxf(LINE_H, roundf(XUiSkin.fs(21) * 1.25)) if LINES_V2 else LINE_H


static func _has_cjk(t: String) -> bool:
	for k in t.length():
		var c := t.unicode_at(k)
		if (c >= 0x4e00 and c <= 0x9fff) or (c >= 0x3400 and c <= 0x4dbf) or (c >= 0xf900 and c <= 0xfaff):
			return true
	return false


## T893 第四步：一项一行两字名目键值清单（左列固定对齐两字名目，右列正文/spans 自动避头尾换行）
func _kv_rows(t: Control, f: Font, rows: Array, y: float, x0: float, w: float, fs: int, lh: float, bottom: float, dry: bool) -> float:
	var row_lh := lh if lh >= 0.0 else roundf(float(fs) * (1.56 if XUiSkin.polish_on() and XUiSkin.font_mult() <= 1.05 else 1.5))
	var label_w := ceilf(f.get_string_size("消耗", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + float(fs) * 0.8)
	var val_w := maxf(40.0, w - label_w)
	var off := (row_lh - roundf(float(fs) * 1.5)) / 2.0
	for kv in rows:
		if y + row_lh > bottom:
			break
		var lbl := str(kv.get("label", ""))
		var txt := str(kv.get("text", ""))
		var is_dim := bool(kv.get("dim", false))
		var lcol: Color = XUiSkin.TEXT_3 if is_dim else kv.get("label_color", XUiSkin.TEXT_2)
		var vcol: Color = XUiSkin.TEXT_3 if is_dim else kv.get("color", XUiSkin.TEXT)
		if lbl != "" and not dry:
			var a := _vis(y, row_lh)
			if a > 0.0:
				XUiSkin.ds(t, f, Vector2(x0, y + off + float(fs) * 1.1), lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(lcol, a))
		var spans: Array = kv.get("spans", [])
		if txt == "" and spans.is_empty():
			y += row_lh
		else:
			y = _paragraph(t, f, txt, y, x0 + label_w, val_w, fs, vcol, bottom, spans, dry, row_lh)
	return y


## 两列「名 值」格子：名次要字、值正文，两格一行；一格比半宽还宽就独占一行（再长自动换行）
func _cells(t: Control, f: Font, cells: Array, y: float, x0: float, w: float, fs: int, lh: float, bottom: float, dry: bool) -> float:
	var half := w / 2.0
	var col := 0
	for c in cells:
		var nm := str(c[0])
		var val := str(c[1]) if c.size() > 1 else ""
		var nw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cw := nw + (8.0 + f.get_string_size(val, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if val != "" else 0.0)
		if cw > half - 8.0:
			if col == 1:
				y += lh
				col = 0
			var spans := [[nm + ("　" if val != "" else ""), XUiSkin.TEXT_2], [val, XUiSkin.TEXT]]
			y = _paragraph(t, f, nm + ("　" if val != "" else "") + val, y, x0, w, fs, XUiSkin.TEXT, bottom, spans, dry, lh)
			continue
		if col == 0 and y + lh > bottom:
			return y
		var a := _vis(y, lh)
		if not dry and a > 0.0:
			var cx := x0 + half * col
			var by := y + fs * 1.1 + (lh - roundf(fs * 1.5)) / 2.0
			XUiSkin.ds(t, f, Vector2(cx, by), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(XUiSkin.TEXT_2, a))
			if val != "":
				XUiSkin.ds(t, f, Vector2(cx + nw + 8.0, by), val, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(XUiSkin.TEXT, a))
		col += 1
		if col == 2:
			col = 0
			y += lh
	if col == 1:
		y += lh
	return y


## spans（可选）：[[字, 颜色], …] 拼起来＝text，逐段上色（装备「自带」属性分色，T095）
## lh：行距（<0＝字号×1.5，同旧；美化态 100% 字号下略舒展至 1.56，130% 保持 1.5 防溢出）；展开滚动、渐隐按 _vis
func _paragraph(t: Control, f: Font, text: String, y: float, x0: float, w: float, fs: int, col: Color, bottom: float, spans := [], dry := false, lh := -1.0) -> float:
	if lh < 0.0:
		var mult := 1.56 if XUiSkin.polish_on() and XUiSkin.font_mult() <= 1.05 else 1.5
		lh = roundf(fs * mult)
	var ranges := XSkinText.wrap_ranges(text, f, fs, w)   # T338 D2：避头尾＋防孤字（返回字符区间，spans 分色照用）
	var off := (lh - roundf(fs * 1.5)) / 2.0
	for li in ranges.size():
		if y + lh > bottom:
			break
		var a := _vis(y, lh)
		if not dry and a > 0.0:
			var line_text_range := ranges[li]
			if spans.is_empty():
				XUiSkin.ds(t, f, Vector2(x0, y + off + fs * 1.1), text.substr(line_text_range.x, line_text_range.y - line_text_range.x), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(col, a))
			else:
				_span_line(t, f, spans, line_text_range.x, line_text_range.y, Vector2(x0, y + off + fs * 1.1), fs, a)
		y += lh
	return y


## T893：技能名下一行合成标签「[角标] 类别 · 范围 · 伤害 · 元素」；点击可展开／收起一句短解释
func _draw_category_tag(t: Control, f: Font, x0: float, y: float, w: float, bottom: float, dry: bool) -> float:
	var key := str(category_tag.get("key", ""))
	var cname := str(category_tag.get("name", ""))
	if key == "" or cname == "":
		return y
	var col: Color = category_tag.get("color", XUiSkin.TEXT_2)
	var parts: Array = category_tag.get("parts", [cname])
	var rest := ""
	if parts.size() > 1:
		rest = " · " + " · ".join(PackedStringArray(parts.slice(1).map(func(p): return str(p))))
	var fs := mini(XUiSkin.FS_AUX, 16)
	var pad_x := 8.0
	var badge_r := 6.5
	var badge_w := badge_r * 2.0 + 6.0
	var hint_w := 18.0
	var full_txt := cname + rest
	while fs > 11 and pad_x * 2.0 + badge_w + f.get_string_size(full_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + hint_w > w:
		fs -= 1
	var pill_h := maxf(26.0, float(fs) + 10.0)
	y += 4.0
	if y + pill_h > bottom:
		return y
	var text_w := f.get_string_size(full_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var pill_w := minf(w, pad_x * 2.0 + badge_w + text_w + hint_w)
	var pill_rect := Rect2(x0, y, pill_w, pill_h)
	var hit_rect := Rect2(x0, y - 3.0, w, pill_h + 6.0)
	if not dry:
		if t == self:
			_cat_tag_rect = hit_rect
		else:
			_sheet_cat_tag_rect = hit_rect
		var va := _vis(y, pill_h)
		if va > 0.0:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(col.r, col.g, col.b, (0.16 if _cat_tip_open else 0.08) * va)
			sb.border_color = Color(col.r, col.g, col.b, (0.65 if _cat_tip_open else 0.32) * va)
			sb.set_border_width_all(1)
			sb.set_corner_radius_all(6)
			sb.draw(t.get_canvas_item(), pill_rect)
			var cy := y + pill_h / 2.0
			var bx := x0 + pad_x + badge_r
			XTianqiSkillCategory.draw_badge(t, key, Vector2(bx, cy), badge_r, va, col)
			var tx := x0 + pad_x + badge_w
			var ty := cy + fs * 0.36
			XUiSkin.ds(t, f, Vector2(tx, ty), cname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(col, va))
			var cw := f.get_string_size(cname, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			if rest != "":
				var max_rw := maxf(8.0, pill_w - pad_x * 2.0 - badge_w - cw - hint_w + 4.0)
				var rfit := XSkinList.fit_text(f, rest, max_rw, fs, fs)
				XUiSkin.ds(t, f, Vector2(tx + cw, ty), str(rfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(XUiSkin.TEXT_2, va))
			var hx := pill_rect.end.x - pad_x - 5.0
			var hfs := maxi(11, fs - 2)
			if _cat_tip_open:
				var tri := PackedVector2Array([Vector2(hx, cy - 2.5), Vector2(hx + 3.8, cy + 2.3), Vector2(hx - 3.8, cy + 2.3)])
				t.draw_colored_polygon(tri, _fa(Color(col, 0.85), va))
			else:
				XUiSkin.ds(t, f, Vector2(hx - 4.0, cy + hfs * 0.35), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, hfs, _fa(Color(col, 0.78), va))
	y += pill_h + 2.0
	if _cat_tip_open:
		var tip_txt := str(category_tag.get("tip", ""))
		if tip_txt != "":
			y += 4.0
			var tfs := mini(XUiSkin.FS_AUX, 15)
			var tlh := roundf(tfs * 1.45)
			var tranges := XSkinText.wrap_ranges(tip_txt, f, tfs, w - 22.0)
			var th := float(maxi(1, tranges.size())) * tlh + 10.0
			if y + th <= bottom:
				var va2 := _vis(y, th)
				if not dry and va2 > 0.0:
					var tsb := StyleBoxFlat.new()
					tsb.bg_color = Color(0.11, 0.10, 0.095, 0.92 * va2)
					tsb.border_color = Color(col.r, col.g, col.b, 0.50 * va2)
					tsb.set_border_width_all(1)
					tsb.set_corner_radius_all(6)
					tsb.draw(t.get_canvas_item(), Rect2(x0, y, w, th))
					t.draw_rect(Rect2(x0 + 1.0, y + 4.0, 2.5, maxf(4.0, th - 8.0)), Color(col.r, col.g, col.b, 0.85 * va2))
					for li in tranges.size():
						var rg := tranges[li]
						XUiSkin.ds(t, f, Vector2(x0 + 11.0, y + 5.0 + float(li) * tlh + tfs * 0.94), tip_txt.substr(rg.x, rg.y - rg.x), HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, _fa(XUiSkin.TEXT, va2))
				y += th + 2.0
	return y


## 画一行里 [from, to) 这段字，按 spans 换色
func _span_line(t: Control, f: Font, spans: Array, from: int, to: int, at: Vector2, fs: int, alpha := 1.0) -> void:
	var off := 0
	var x := at.x
	for sp in spans:
		var s := str(sp[0])
		var a := maxi(from, off)
		var b := mini(to, off + s.length())
		if b > a:
			var piece := s.substr(a - off, b - a)
			XUiSkin.ds(t, f, Vector2(x, at.y), piece, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, _fa(sp[1], alpha))
			x += f.get_string_size(piece, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		off += s.length()
