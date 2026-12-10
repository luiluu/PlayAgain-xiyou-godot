class_name XTianqiJinranShow
extends Control
## 【cc·天启篇·未经审查】再浸一次的演出占位（T603 J5；正式演出归 T604）：法宝图标沉进黑池，池面一暗，再显结果字。
## 到这里时结果早已写进存档数据（XTianqiJinranPage 先结算、先存档再开这一层），所以跳过、关窗口都不影响结果。
## 按任意键／点一下：没演完＝直接出结果；结果出来后再按＝收起（done）。不震屏、不顿帧。界面动效设「关」时直接出结果。

signal done

const SINK := 1.1     # 图标沉下去
const END := 1.5      # 结果字出齐
const ICON := 96.0

var icon: Texture2D
var ok := false
var head := ""
var lines: Array = []
var t := 0.0
var _closed := false


func _init() -> void:
	name = "JinranShow"
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## d：{icon, ok, head, lines}
func setup(d: Dictionary) -> void:
	icon = d.get("icon")
	ok = bool(d.get("ok", false))
	head = str(d.get("head", ""))
	lines = d.get("lines", [])
	if XUiSkin.motion() == XUiSkin.Motion.OFF:
		t = END
	queue_redraw()


func finished() -> bool:
	return t >= END


## 跳过／收起
func press() -> void:
	if _closed:
		return
	if not finished():
		t = END
		queue_redraw()
		return
	_closed = true
	done.emit()


func handle_input(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventAction:
		if event.is_pressed() and not event.is_echo():
			press()
		return true
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		accept_event()
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			press()


func _process(delta: float) -> void:
	if finished():
		return
	t = minf(t + delta, END)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.78))
	var c := Vector2(size.x / 2.0, size.y * 0.46)
	var k := clampf(t / SINK, 0.0, 1.0)
	XTianqiJinranPage.draw_pool(self, c + Vector2(0, 40), 230.0)
	if icon != null:
		var up := 0.0
		var a := 1.0 - k
		if finished():   # 出结果：浸成了整件浮上来，没成只浮出半透明的影子
			up = -70.0
			a = 1.0 if ok else 0.4
		else:
			up = -110.0 + 150.0 * k * k
		draw_texture_rect(icon, Rect2(c + Vector2(-ICON / 2.0, up - ICON / 2.0), Vector2(ICON, ICON)), false, Color(1, 1, 1, a))
	if not finished():
		return
	var f := XUiSkin.font("title")
	var body := XUiSkin.font("body")
	var y := c.y + 170.0
	_mid(f, head, y, 40, XUiSkin.GOLD if ok else XUiSkin.DOWN)
	y += 40.0
	for l in lines:
		_mid(body, str(l), y, XUiSkin.FS_LIST, XUiSkin.TEXT)
		y += XUiSkin.FS_LIST * 1.6


func _mid(f: Font, text: String, y: float, fs: int, col: Color) -> void:
	var fit := XSkinList.fit_text(f, text, size.x - 120.0, fs, 14)
	var w := f.get_string_size(fit[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fit[1]).x
	XUiSkin.ds(self, f, Vector2((size.x - w) / 2.0, y), fit[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fit[1], col)
