class_name XRiftAlienStatusUI
extends RefCounted
## 【小A·T781】西游档异化怪血条下方状态栏与完整说明浮卡（只读显示，不参与战斗结算）。
## 首领顶部血条（XBossHpBar）与普通敌人血条（XBattleScene._paint_enemy）共用本模块的排版与画法。
## 仅西游档异化怪显示（由 XRiftAlien.enemy_status 兜底过滤：开关关、没异化、天启篇存档一律为空）。

const BG_COLOR := Color(0.08, 0.05, 0.14, 0.90)
const BORDER_COLOR := Color(0.68, 0.45, 0.98, 0.80)
const ACCENT_COLOR := Color(0.76, 0.52, 1.0, 0.95)
const TAG_COLOR := Color("#e4beff")
const TEXT_COLOR := Color("#f4f1fa")
const MUTED_COLOR := Color("#c4b2dc")
const CARD_BG := Color(0.07, 0.05, 0.12, 0.96)
const CARD_BORDER := Color(0.72, 0.50, 1.0, 0.90)
const DIVIDER_COLOR := Color(0.72, 0.50, 1.0, 0.30)

const PAD_X := 8.0
const PAD_Y := 3.0
const HINT_W := 14.0
const BOSS_BAR_W := 507.0
const ENEMY_BAR_MAX_W := 340.0
const CARD_W := 420.0
const BOX := Vector2(1280.0, 720.0)


static func measure_width(text: String, fs: int) -> float:
	if text == "":
		return 0.0
	var f := XUI.font()
	if f == null:
		return float(text.length() * fs)
	return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, XFontScale.size(fs)).x


static func _is_ascii_word(ch: String) -> bool:
	if ch.length() != 1:
		return false
	var c := ch.unicode_at(0)
	return (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or ch == "." or ch == "%" or ch == "+" or ch == "-" or ch == "−" or ch == "/" or ch == "×"


## 是否为有效点按（桌面鼠标左键或触屏按下；不含 emulate_mouse_from_touch 模拟出的鼠标左键，避免手机端同帧二次触发）
static func is_tap_press(event: InputEvent) -> bool:
	if event is InputEventScreenTouch:
		return event.pressed
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION
	return false


## 是否为触屏模拟出的鼠标左键按下（手机端与 ScreenTouch 同帧成对到达，命中异化条或刚处理过触屏点按时应吞掉防重／防穿透）
static func is_emulated_mouse_press(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device == InputEvent.DEVICE_ID_EMULATION


const NO_LINE_START := "，。、：；！？）》】」』,.!?:;)]"
const NO_LINE_END := "（《【「『(["


## 按像素宽折行，不把数字／百分比拆断，且避免中文标点落到行首或左括号落到行尾
static func wrap_lines(text: String, max_w: float, fs: int) -> Array[String]:
	var out: Array[String] = []
	if text == "" or max_w <= 8.0:
		return out
	for para in text.split("\n"):
		if para == "":
			continue
		var tokens: Array[String] = []
		var buf := ""
		var prefix := ""
		for i in para.length():
			var ch := para.substr(i, 1)
			if _is_ascii_word(ch):
				buf += ch
			else:
				if buf != "":
					tokens.append(prefix + buf)
					prefix = ""
					buf = ""
				if NO_LINE_END.contains(ch):
					prefix += ch
				elif NO_LINE_START.contains(ch) and not tokens.is_empty():
					tokens[tokens.size() - 1] += prefix + ch
					prefix = ""
				else:
					tokens.append(prefix + ch)
					prefix = ""
		if buf != "":
			tokens.append(prefix + buf)
		elif prefix != "":
			tokens.append(prefix)
		var line := ""
		for tk in tokens:
			if line != "" and measure_width(line + tk, fs) > max_w:
				out.append(line.strip_edges(false, true))
				line = tk.strip_edges(true, false)
			else:
				line += tk
		if line != "":
			out.append(line)
	return out


static func _fit_line(text: String, max_w: float, fs: int) -> String:
	if measure_width(text, fs) <= max_w:
		return text
	var s := text
	while s.length() > 1 and measure_width(s + "…", fs) > max_w:
		s = s.left(-1)
	return s + "…"


## 计算血条下方异化状态条的排版（1～max_lines 行；放不下时保底短标签常显＋省略号）
static func layout_bar(st: Dictionary, max_w: float, fs := 13, max_lines := 2, fixed_w := 0.0) -> Dictionary:
	if st.is_empty():
		return {}
	var tag := str(st.get("tag", ""))
	var short_tag := str(st.get("short", tag))
	var eff := str(st.get("effect", ""))
	if tag == "" or eff == "":
		return {}
	var full := "%s：%s" % [tag, eff]
	var lh := float(XFontScale.size(fs)) + 5.0
	var avail_w := maxf(60.0, (fixed_w if fixed_w > 0.0 else max_w) - PAD_X * 2.0 - HINT_W - 4.0)
	var lines: Array[String] = []
	var truncated := false
	if measure_width(full, fs) <= avail_w:
		lines = [full]
	elif max_lines <= 1:
		truncated = true
		if measure_width(tag + "：…", fs) <= avail_w:
			lines = [_fit_line(full, avail_w, fs)]
		elif measure_width(tag, fs) <= avail_w:
			lines = [tag]
		else:
			lines = [short_tag]
	else:
		var wrapped := wrap_lines(full, avail_w, fs)
		if wrapped.size() <= max_lines:
			lines = wrapped
		else:
			truncated = true
			lines = wrapped.slice(0, max_lines)
			lines[max_lines - 1] = _fit_line(lines[max_lines - 1], avail_w, fs)
			if not lines[0].begins_with(short_tag):
				lines[0] = short_tag
	var max_line_w := 0.0
	for ln in lines:
		max_line_w = maxf(max_line_w, measure_width(ln, fs))
	var width := fixed_w if fixed_w > 0.0 else clampf(ceilf(max_line_w + PAD_X * 2.0 + HINT_W + 6.0), minf(max_w, 120.0), max_w)
	var height := ceilf(PAD_Y * 2.0 + lh * lines.size())
	return {
		"width": width,
		"height": height,
		"lines": lines,
		"tag": tag,
		"short": short_tag,
		"truncated": truncated,
		"fs": fs,
		"lh": lh,
	}


## 在指定 XMVCanvas 上绘制异化状态条
static func paint_bar(c: XMVCanvas, rect: Rect2, layout: Dictionary, alpha := 1.0, expanded := false) -> void:
	if layout.is_empty() or alpha <= 0.0:
		return
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(BG_COLOR, BG_COLOR.a * alpha)
	sb.border_color = Color(BORDER_COLOR, BORDER_COLOR.a * alpha)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.anti_aliasing = true
	c.draw_style_box(sb, rect)
	c.draw_rect(Rect2(rect.position.x + 1.0, rect.position.y + 3.0, 3.0, maxf(2.0, rect.size.y - 6.0)), Color(ACCENT_COLOR, ACCENT_COLOR.a * alpha))
	var fs := int(layout.fs)
	var lh := float(layout.lh)
	var lines: Array = layout.lines
	var tag := str(layout.tag)
	var tx := rect.position.x + PAD_X + 3.0
	var inner_w := maxf(20.0, rect.size.x - PAD_X * 2.0 - HINT_W - 4.0)
	for i in lines.size():
		var ln := str(lines[i])
		var y := rect.position.y + PAD_Y + i * lh
		if i == 0 and tag != "" and ln.begins_with(tag):
			var tw := minf(measure_width(tag, fs), inner_w)
			c.text(tag, tx, y, tw, "left", TAG_COLOR, fs, lh, alpha)
			var rest := ln.substr(tag.length())
			if rest != "":
				c.text(rest, tx + tw, y, maxf(10.0, inner_w - tw), "left", TEXT_COLOR, fs, lh, alpha)
		else:
			c.text(ln, tx, y, inner_w, "left", TEXT_COLOR, fs, lh, alpha)
	var arrow := "▴" if expanded else "▾"
	c.text(arrow, rect.end.x - PAD_X - HINT_W + 2.0, rect.position.y + PAD_Y, HINT_W, "right", MUTED_COLOR, fs, lh, alpha)


## 悬停／点按展开的异化完整说明浮卡（支持鼠标悬停预览、鼠标左键／触屏点按开关）
class DetailCard extends Control:
	var target_enemy = null
	var pinned := false
	var status: Dictionary = {}
	var anchor_rect := Rect2()
	var origin_offset := Vector2.ZERO
	var _canvas: XMVCanvas
	var _lines: Array[String] = []
	var _title := ""
	var _body_fs := 15
	var _body_lh := 22.0
	var _last_touch_frame := -999


	func mark_touch_handled() -> void:
		_last_touch_frame = Engine.get_process_frames()


	func touch_handled_recently() -> bool:
		return _last_touch_frame >= 0 and Engine.get_process_frames() - _last_touch_frame <= XKeyMap.TAP_FRAMES


	func _ready() -> void:
		z_index = 25
		mouse_filter = Control.MOUSE_FILTER_STOP
		visible = false
		_canvas = XMVCanvas.new()
		_canvas.clip_contents = false
		_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_canvas.painter = _paint
		add_child(_canvas)


	func show_for(enemy, st: Dictionary, anchor: Rect2, pin: bool, origin := Vector2.ZERO) -> void:
		if enemy == null or st.is_empty():
			hide_card()
			return
		target_enemy = enemy
		status = st
		anchor_rect = anchor
		pinned = pin
		origin_offset = origin
		_rebuild()
		visible = true


	func sync_status(st: Dictionary) -> void:
		if not visible or st.is_empty():
			return
		if str(st.get("line", "")) == str(status.get("line", "")):
			return
		status = st
		_rebuild()


	func hide_card() -> void:
		visible = false
		pinned = false
		target_enemy = null
		status = {}


	func _rebuild() -> void:
		var details: Array = status.get("details", [])
		_title = str(details[0]) if not details.is_empty() else str(status.get("tag", ""))
		_body_lh = float(XFontScale.size(_body_fs)) + 7.0
		var inner_w := CARD_W - 28.0
		_lines = []
		for i in range(1, details.size()):
			var wrapped := XRiftAlienStatusUI.wrap_lines(str(details[i]), inner_w, _body_fs)
			for ln in wrapped:
				_lines.append(ln)
		var header_h := 34.0
		var foot_h := 22.0 if pinned else 10.0
		var h := ceilf(header_h + 10.0 + _lines.size() * _body_lh + foot_h)
		size = Vector2(CARD_W, h)
		_canvas.size = size
		_place()
		_canvas.queue_redraw()


	func _place() -> void:
		var min_x := origin_offset.x + 12.0
		var max_x := origin_offset.x + BOX.x - size.x - 12.0
		var min_y := origin_offset.y + 12.0
		var max_y := origin_offset.y + BOX.y - size.y - 12.0
		var x := clampf(anchor_rect.position.x + (anchor_rect.size.x - size.x) / 2.0, min_x, maxf(min_x, max_x))
		var y := anchor_rect.end.y + 6.0
		if y > max_y:
			y = anchor_rect.position.y - size.y - 6.0
		y = clampf(y, min_y, maxf(min_y, max_y))
		position = Vector2(roundf(x), roundf(y))


	func _gui_input(event: InputEvent) -> void:
		if not visible:
			return
		if XRiftAlienStatusUI.is_emulated_mouse_press(event):
			accept_event()
			return
		if XRiftAlienStatusUI.is_tap_press(event):
			if event is InputEventScreenTouch:
				if not XKeyMap.first_press(self):
					accept_event()
					return
				mark_touch_handled()
			accept_event()
			hide_card()


	func _paint(c: XMVCanvas) -> void:
		if status.is_empty():
			return
		var r := Rect2(Vector2.ZERO, size)
		var sb := StyleBoxFlat.new()
		sb.bg_color = CARD_BG
		sb.border_color = CARD_BORDER
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.shadow_color = Color(0, 0, 0, 0.55)
		sb.shadow_size = 6
		sb.anti_aliasing = true
		c.draw_style_box(sb, r)
		c.text(_title, 14.0, 6.0, size.x - 48.0, "left", TAG_COLOR, 17, 26.0)
		c.text("×", size.x - 34.0, 6.0, 22.0, "center", MUTED_COLOR, 17, 26.0)
		c.draw_rect(Rect2(12.0, 35.0, size.x - 24.0, 1.0), DIVIDER_COLOR)
		var y := 42.0
		for ln in _lines:
			c.text(ln, 14.0, y, size.x - 28.0, "left", TEXT_COLOR, _body_fs, _body_lh)
			y += _body_lh
		if pinned:
			c.text("点按任意处关闭", 14.0, size.y - 22.0, size.x - 28.0, "right", MUTED_COLOR, 12, 18.0)
