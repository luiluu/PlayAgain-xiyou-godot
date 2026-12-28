class_name XRedeemDialog
extends Control
## 【小A·T786·未经审查】主菜单「兑换码」输入弹窗：同时适配旧界面（MV 窗口）与新界面（红乙暗黑面板），
## 支持桌面键盘与手机虚拟键盘（自动避让软键盘、关闭时收起键盘），弹窗内直接显示兑换结果与提示。

signal closed
signal redeemed(result: Dictionary)

var panel: PanelContainer
var edit: LineEdit
var status_label: Label
var ok_button: Button
var close_button: Button
var redeem_action: Callable
var _skin := false
var _last_kb_h := -1
## 测试钩子：>= 0 时模拟虚拟键盘弹出高度（像素），< 0 走 DisplayServer 实际值
static var virtual_keyboard_height_override := -1


func _ready() -> void:
	name = "RedeemDialog"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skin = XUiSkin.on()
	theme = XUiSkin.theme() if _skin else XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 20

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0, 0, 0, 0.72 if _skin else 0.68)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(_on_dim_input)
	add_child(dim)

	panel = PanelContainer.new()
	panel.name = "Panel"
	if _skin:
		var psb := XUiSkin.panel_style().duplicate()
		if psb is StyleBoxFlat:
			(psb as StyleBoxFlat).bg_color = Color(XUiSkin.panel_c(), 0.96)
		panel.add_theme_stylebox_override("panel", psb)
	else:
		var old_sb := StyleBoxFlat.new()
		old_sb.bg_color = Color(0.07, 0.09, 0.15, 0.95)
		old_sb.border_color = Color(0.86, 0.90, 0.96, 0.92)
		old_sb.set_border_width_all(2)
		old_sb.set_corner_radius_all(8)
		old_sb.content_margin_left = 20
		old_sb.content_margin_right = 20
		old_sb.content_margin_top = 18
		old_sb.content_margin_bottom = 18
		panel.add_theme_stylebox_override("panel", old_sb)
	panel.custom_minimum_size = Vector2(560, 0)
	add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)

	var title := Label.new()
	title.name = "Title"
	title.text = XRedeemCode.DIALOG_TITLE
	if _skin:
		title.add_theme_font_override("font", XUiSkin.font("title"))
		title.add_theme_font_size_override("font_size", 24)
		title.add_theme_color_override("font_color", XUiSkin.GOLD)
	else:
		title.add_theme_font_override("font", XUI.font())
		title.add_theme_font_size_override("font_size", 24)
		title.add_theme_color_override("font_color", XUI.SYSTEM)
	col.add_child(title)

	edit = LineEdit.new()
	edit.name = "CodeEdit"
	edit.placeholder_text = XRedeemCode.INPUT_PLACEHOLDER
	edit.virtual_keyboard_enabled = true
	edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	edit.clear_button_enabled = true
	edit.keep_editing_on_text_submit = true
	edit.custom_minimum_size = Vector2(0, 48)
	if _skin:
		for st in ["normal", "focus"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Color(1, 1, 1, 0.06)
			box.set_border_width_all(1)
			box.border_color = XUiSkin.SEL_LINE if st == "focus" else Color(XUiSkin.line_c(), 0.45)
			box.set_corner_radius_all(XUiSkin.ROW_RADIUS)
			box.content_margin_left = XUiSkin.PAD
			box.content_margin_right = XUiSkin.PAD
			edit.add_theme_stylebox_override(st, box)
		edit.add_theme_color_override("font_color", XUiSkin.TEXT)
		edit.add_theme_color_override("font_placeholder_color", XUiSkin.TEXT_3)
		edit.add_theme_color_override("caret_color", XUiSkin.SEL_LINE)
		edit.add_theme_font_size_override("font_size", XUiSkin.FS_LIST)
	else:
		edit.add_theme_font_override("font", XUI.font())
		edit.add_theme_font_size_override("font_size", 22)
	edit.text_submitted.connect(func(_t: String): submit())
	col.add_child(edit)

	status_label = Label.new()
	status_label.name = "StatusLabel"
	status_label.text = ""
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(520, 48)
	if _skin:
		status_label.add_theme_font_override("font", XUiSkin.font("body"))
		status_label.add_theme_font_size_override("font_size", XUiSkin.FS_AUX)
		status_label.add_theme_color_override("font_color", XUiSkin.text2_c())
	else:
		status_label.add_theme_font_override("font", XUI.font())
		status_label.add_theme_font_size_override("font_size", 18)
		status_label.add_theme_color_override("font_color", XUI.TEXT)
	col.add_child(status_label)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)

	close_button = _make_button(XRedeemCode.BTN_CLOSE, false)
	close_button.name = "CloseButton"
	close_button.pressed.connect(close_dialog)
	row.add_child(close_button)

	ok_button = _make_button(XRedeemCode.BTN_REDEEM, true)
	ok_button.name = "RedeemButton"
	ok_button.pressed.connect(submit)
	row.add_child(ok_button)

	panel.resized.connect(_center_panel)
	get_viewport().size_changed.connect(_center_panel)
	_center_panel.call_deferred()
	_focus_edit.call_deferred()


func _focus_edit() -> void:
	if edit == null or not is_inside_tree():
		return
	edit.grab_focus()
	if not edit.is_editing():
		edit.edit()


func _make_button(label_text: String, primary: bool) -> Button:
	if not _skin:
		var b := XUI.button(label_text, 44)
		b.custom_minimum_size = Vector2(108, 44)
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(6)
			sb.set_border_width_all(1)
			sb.content_margin_left = 14
			sb.content_margin_right = 14
			if primary:
				sb.bg_color = Color(0.18, 0.36, 0.56, 0.95) if st == "normal" else Color(0.24, 0.48, 0.72, 1.0)
				sb.border_color = Color(0.75, 0.88, 1.0, 0.9)
			else:
				sb.bg_color = Color(0.14, 0.17, 0.24, 0.9) if st == "normal" else Color(0.22, 0.26, 0.34, 0.95)
				sb.border_color = Color(0.62, 0.68, 0.78, 0.7)
			b.add_theme_stylebox_override(st, sb)
		return b
	var b := Button.new()
	b.text = label_text
	b.custom_minimum_size = Vector2(112, 44)
	b.add_theme_font_override("font", XUiSkin.font("body"))
	b.add_theme_font_size_override("font_size", XUiSkin.FS_LIST)
	b.add_theme_color_override("font_color", XUiSkin.TEXT_HI if primary else XUiSkin.TEXT)
	for st in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(XUiSkin.btn_radius(44.0))
		sb.content_margin_left = 16
		sb.content_margin_right = 16
		if primary:
			XUiSkin.primary_button_style(sb, st != "normal")
		else:
			sb.bg_color = Color(1, 1, 1, 0.10 if st != "normal" else 0.05)
			sb.border_color = XUiSkin.SEL_LINE if st == "focus" else Color(XUiSkin.line_c(), 0.42)
			sb.set_border_width_all(1)
		b.add_theme_stylebox_override(st, sb)
	return b


func _virtual_keyboard_height() -> int:
	if virtual_keyboard_height_override >= 0:
		return virtual_keyboard_height_override
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return DisplayServer.virtual_keyboard_get_height()
	return 0


func _process(_delta: float) -> void:
	if virtual_keyboard_height_override < 0 and not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return
	var kh := _virtual_keyboard_height()
	if kh != _last_kb_h:
		_last_kb_h = kh
		_center_panel()


func _center_panel() -> void:
	if panel == null or not is_inside_tree():
		return
	var vr := get_viewport_rect().size
	var avail_h := vr.y
	var kh := _virtual_keyboard_height()
	if kh > 0:
		var win_h := float(DisplayServer.window_get_size().y)
		if win_h <= 1.0:
			win_h = maxf(1.0, vr.y)
		avail_h = maxf(panel.size.y + 32.0, vr.y - float(kh) * (vr.y / win_h))
	var y := clampf((avail_h - panel.size.y) * 0.5, 24.0, maxf(24.0, vr.y - panel.size.y - 24.0))
	panel.position = Vector2(roundf((vr.x - panel.size.x) * 0.5), roundf(y))


func submit() -> Dictionary:
	var code := edit.text if edit != null else ""
	var r: Dictionary = redeem_action.call(code) if redeem_action.is_valid() else XRedeemCode.redeem(XState.current, code)
	var ok := bool(r.get("ok", false))
	XSound.system(1 if ok else 3)
	if status_label != null:
		status_label.text = str(r.get("text", ""))
		if _skin:
			status_label.add_theme_color_override("font_color", XUiSkin.UP if ok else XUiSkin.down_c())
		else:
			status_label.add_theme_color_override("font_color", Color("#7dff9b") if ok else Color("#ff8f73"))
	if ok and edit != null:
		edit.text = ""
	_center_panel.call_deferred()
	redeemed.emit(r)
	return r


func close_dialog() -> void:
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	XSound.system(2)
	closed.emit()


func _on_dim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_LEFT:
			XKeyMap.handled(self)
			close_dialog()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		XKeyMap.handled(self)
		close_dialog()


## 解析普通文字键（无 Ctrl/Alt/Meta）：优先取 unicode（含软键盘纯 unicode 事件），无 unicode 时回退到 A～Z、0～9、小键盘 0～9、横线、空格。
static func _typed_char(k: InputEventKey) -> String:
	if k.ctrl_pressed or k.alt_pressed or k.meta_pressed:
		return ""
	if k.unicode >= 32 and k.unicode != 127:
		return char(k.unicode)
	var code: Key = k.keycode if k.keycode != KEY_NONE else k.physical_keycode
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		return char(48 + (int(code) - int(KEY_KP_0)))
	if code >= KEY_0 and code <= KEY_9 and not k.shift_pressed:
		return char(48 + (int(code) - int(KEY_0)))
	if code >= KEY_A and code <= KEY_Z:
		var base := 65 if k.shift_pressed else 97
		return char(base + (int(code) - int(KEY_A)))
	if code == KEY_MINUS or code == KEY_KP_SUBTRACT:
		return "-"
	if code == KEY_SPACE:
		return " "
	return ""


## 在 _input（先于 LineEdit._gui_input）接管键位：
## 1) Esc 始终一次关闭弹窗（不被 LineEdit 吞成只退出编辑）；
## 2) 输入框聚焦时，字母、数字、小键盘数字与可打印字符直接写入输入框并标已处理，防止 XKeyMap 绑在 ui_cancel/ui_accept/方向上的 X、K、小键盘 0 等被 LineEdit 吞掉或结束编辑；只有回车提交、Esc 关闭；
## 3) 非键盘的 ui_cancel（虚拟取消键、安卓返回键、手柄 B）及输入框未聚焦时的取消键仍走 XKeyMap.popup_cancel 关闭弹窗。
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var editing_focus := edit != null and edit.editable and edit.has_focus()
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed:
			return
		var code: Key = k.keycode if k.keycode != KEY_NONE else k.physical_keycode
		var phys: Key = k.physical_keycode if k.physical_keycode != KEY_NONE else k.keycode
		if code == KEY_ESCAPE or phys == KEY_ESCAPE:
			XKeyMap.handled(self)
			close_dialog()
			return
		if editing_focus:
			if (code == KEY_ENTER or code == KEY_KP_ENTER or phys == KEY_ENTER or phys == KEY_KP_ENTER) \
					and not k.ctrl_pressed and not k.alt_pressed and not k.meta_pressed:
				XKeyMap.handled(self)
				submit()
				return
			var ch := _typed_char(k)
			if ch != "":
				if not edit.is_editing():
					edit.edit()
				if edit.has_selection():
					var from_c := edit.get_selection_from_column()
					var to_c := edit.get_selection_to_column()
					edit.delete_text(from_c, to_c)
					edit.deselect()
					edit.caret_column = from_c
				edit.insert_text_at_caret(ch)
				XKeyMap.handled(self)
				return
			if code == KEY_INSERT or phys == KEY_INSERT:
				XKeyMap.handled(self)
				return
			return
		if XKeyMap.popup_cancel(event, self):
			XKeyMap.handled(self)
			close_dialog()
		return
	if XKeyMap.popup_cancel(event, self):
		XKeyMap.handled(self)
		close_dialog()
