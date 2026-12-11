class_name XTianqiJinranShow
extends Control
## 浸染演出。黑池与水花用定稿帧，法宝和品阶取本次结算。
## 到这里时结果早已写进存档数据（XTianqiJinranPage 先结算、先存档再开这一层），所以跳过、关窗口都不影响结果。
## 按任意键／点一下：没演完＝直接出结果；结果出来后再按＝收起（done）。不震屏、不顿帧。界面动效设「关」时直接出结果。

signal done

const SINK := 0.85
const END := 1.65
const ICON := 96.0
var icon: Texture2D
var ok := false
var from_tier := 1
var to_tier := 1
var head := ""
var lines: Array = []
var t := 0.0
var _closed := false


func _init() -> void:
	name = "JinranShow"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## d：{icon, ok, head, lines}
func setup(d: Dictionary) -> void:
	icon = d.get("icon")
	ok = bool(d.get("ok", false))
	from_tier = int(d.get("from", 1))
	to_tier = int(d.get("to", 1))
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
	var origin := Vector2((size.x - 460.0) / 2.0, size.y * 0.13).round()
	if finished():
		_draw_water(4 if ok else 3, origin)
		_draw_relic(origin, 44.0 if ok else 28.0, to_tier, 1.0)
	elif t < SINK * 0.65:
		_draw_water(1, origin)
		_draw_relic(origin, lerpf(25.0, 68.0, t / (SINK * 0.65)), from_tier, 1.0)
	else:
		var k := clampf((t - SINK * 0.65) / (END - SINK * 0.65), 0.0, 1.0)
		_draw_relic(origin, lerpf(68.0, 117.0, k), from_tier, 1.0 - k)
		_draw_water(2, origin)
	if not finished():
		return
	var f := XUiSkin.font("title")
	var body := XUiSkin.font("body")
	var y := origin.y + 322.0
	_mid(f, head, y, 40, XUiSkin.GOLD if ok else XUiSkin.DOWN)
	y += 40.0
	for l in lines:
		_mid(body, str(l), y, XUiSkin.FS_LIST, XUiSkin.TEXT)
		y += XUiSkin.FS_LIST * 1.6


func _draw_water(frame: int, origin: Vector2) -> void:
	var texture := XTianqiJinranArt.texture("show_%d" % frame)
	if texture != null:
		draw_texture(texture, origin)


func _draw_relic(origin: Vector2, y: float, tier: int, alpha: float) -> void:
	if icon == null:
		return
	var ir := Rect2(origin + Vector2(182.0, roundf(y)), Vector2(ICON, ICON))
	var modulate_icon := Color(1, 1, 1, alpha)
	draw_texture_rect(icon, ir, false, modulate_icon)
	var overlay := XTianqiJinranArt.tier(tier)
	if overlay != null:
		draw_texture_rect(overlay, ir, false, modulate_icon)


func _mid(f: Font, text: String, y: float, fs: int, col: Color) -> void:
	var fit := XSkinList.fit_text(f, text, size.x - 120.0, fs, 14)
	var w := f.get_string_size(fit[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fit[1]).x
	XUiSkin.ds(self, f, Vector2((size.x - w) / 2.0, y), fit[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fit[1], col)
