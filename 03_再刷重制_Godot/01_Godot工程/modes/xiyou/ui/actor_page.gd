class_name XActorPage
extends Control
## 状态/装备共用全屏页面：原版菜单背景、窗口皮肤、角色切换与键盘返回。
signal closed
var actor_index := 0
var content: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	content = Control.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(content)
	rebuild()

func actor() -> XActor:
	var s := XState.current
	actor_index = posmod(actor_index, s.party.size())
	return s.actor(s.party[actor_index])

func rebuild() -> void:
	for n in content.get_children():
		content.remove_child(n)
		n.queue_free()

func switch_actor(delta: int) -> void:
	actor_index += delta
	rebuild()

func window_at(rect: Rect2) -> PanelContainer:
	var w := PanelContainer.new()
	w.position = rect.position
	w.size = rect.size
	w.add_theme_stylebox_override("panel", XUI.panel(XUI.MENU_WINDOW_OPACITY))
	content.add_child(w)
	return w

func selector(parent: Control) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	for spec in [["◀", -1], ["▶", 1]]:
		var b := XUI.button(spec[0], 36)
		var d: int = spec[1]
		b.pressed.connect(func(): switch_actor(d))
		row.add_child(b)
	var a := actor()
	var nick := a.display_nickname()
	row.add_child(XUI.label(a.display_name() + ("，「%s」" % nick if nick != "" else "")))

func pair(parent: Control, caption: String, value: String, color := XUI.TEXT, width := 180.0) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 36
	parent.add_child(row)
	var key := XUI.label(caption, 22, XUI.SYSTEM)
	key.custom_minimum_size.x = width
	row.add_child(key)
	var v := XUI.label(value, 22, color)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		XKeyMap.handled(self)
		closed.emit()
	elif XMenu.actor_key(event as InputEventKey, KEY_Q) or XMenu.actor_key(event as InputEventKey, KEY_E):
		# 状态页 pageup／pagedown 换角色（JAH_StatusMenuCore）；正式版键位 Q＝pageup、E＝pagedown，W 是「上」（party.json keys）
		XKeyMap.handled(self)
		switch_actor(-1 if XMenu.actor_key(event as InputEventKey, KEY_Q) else 1)
	elif event.is_action_pressed("ui_page_up") or event.is_action_pressed("ui_page_down"):
		XKeyMap.handled(self)
		switch_actor(-1 if event.is_action_pressed("ui_page_up") else 1)
