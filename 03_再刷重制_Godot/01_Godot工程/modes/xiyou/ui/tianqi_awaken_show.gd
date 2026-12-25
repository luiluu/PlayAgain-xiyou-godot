class_name XTianqiAwakenShow
extends Control
## 【cc·天启篇·T920·未经审查】进阶演出（设计 v0.2 第五节）：画面压暗，约 1.5 秒动画，接一张卡列出新技能。
## 到这里时结果早已结算、存过（调用方先结算再开这一层），跳过、关窗口、切后台都不影响。
## 按任意键／点一下：没演完＝直接出卡；出卡后再按＝收起（done）。界面动效不是「全部」时直接出卡。
## kind：red 外壳烧穿、火尾往下坠；alien 黑脉从缝里爬满全壳；king 荒魂扑向咩咩子被一口吞掉，黑刺竖起亮成金属色（T921）。

signal done

const JUMPS := 0.75        # 居中跳三下
const END := 1.5
const ICON := 128.0
const CARD_W := 620.0

var kind := "red"
var from_icon: Texture2D
var to_icon: Texture2D
var title := ""
var sub := ""
var skills: Array = []     # 技能号
var spike_h := 0.0         # 上一帧棘刺按多高画的（专项核对用）
var battler := ""          # king：咩咩子的战斗图
var t := 0.0
var _closed := false
static var _vis_cache := {}  # battler -> {ch, vis_h, pad_b}（第 1 格可见像素边界缓存）


func _init() -> void:
	name = "AwakenShow"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## d：{kind, from, to（图标号）, title, sub, skills}
func setup(d: Dictionary) -> void:
	kind = str(d.get("kind", "red"))
	from_icon = XUiSkin.icon(int(d.get("from", 0)))
	to_icon = XUiSkin.icon(int(d.get("to", 0)))
	title = str(d.get("title", ""))
	sub = str(d.get("sub", ""))
	skills = d.get("skills", [])
	battler = str(d.get("battler", ""))
	if XUiSkin.motion() != XUiSkin.Motion.FULL:
		t = END
	queue_redraw()


func finished() -> bool:
	return t >= END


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
		if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			press()


func _process(delta: float) -> void:
	if finished():
		return
	t = minf(t + delta, END)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.015, 0.02, 0.84))
	if finished():
		_draw_card()
	elif kind == "king":
		_draw_king()
	else:
		_draw_core()


func _icon(tex: Texture2D, c: Vector2, px: float, col := Color.WHITE) -> void:
	if tex != null and col.a > 0.0:
		draw_texture_rect(tex, Rect2((c - Vector2(px, px) / 2.0).round(), Vector2(px, px)), false, col)


func _draw_core() -> void:
	var c := (size / 2.0).round()
	if t < JUMPS:   # 跳三下：每下涨一圈、亮一圈
		var beat := absf(sin(t / JUMPS * 3.0 * PI))
		var glow := Color(0.95, 0.24, 0.14) if kind == "red" else Color(0.55, 0.1, 0.2)
		for i in 4:
			draw_circle(c, 70.0 + 16.0 * i + 12.0 * beat, Color(glow, 0.08 * beat))
		_icon(from_icon, c, ICON * (1.0 + 0.14 * beat))
		return
	var k := (t - JUMPS) / (END - JUMPS)
	if kind == "red":
		_draw_red(c, k)
	else:
		_draw_vein(c, k)


## 外壳烧穿：整颗往下坠，后面拖火尾
func _draw_red(c: Vector2, k: float) -> void:
	var at := c + Vector2(0, lerpf(0.0, size.y * 0.16, k * k))
	var tail := size.y * 0.55 * k
	for i in 26:
		var f := i / 26.0
		var sway := sin(f * 9.0 + t * 24.0) * 9.0 * f
		var r := lerpf(54.0, 5.0, f)
		draw_circle(at + Vector2(sway, -tail * f), r, Color(1.0, lerpf(0.5, 0.12, f), 0.08, 0.34 * (1.0 - f) * minf(k * 3.0, 1.0)))
	_icon(from_icon, at, ICON, Color(1, 1, 1, 1.0 - k))
	_icon(to_icon, at, ICON * (1.0 + 0.12 * k), Color(1, 1, 1, k))


## 黑脉从正中的缝里往外爬，爬满后外壳换成炭黑
func _draw_vein(c: Vector2, k: float) -> void:
	_icon(from_icon, c, ICON, Color(1, 1, 1, 1.0 - k * k))
	_icon(to_icon, c, ICON, Color(1, 1, 1, k * k))
	for i in 11:
		var ang := TAU * i / 11.0 + 0.3
		var pts := PackedVector2Array([c])
		for j in range(1, 7):
			var f := j / 6.0
			if f > k * 1.2:
				break
			pts.append(c + Vector2.from_angle(ang + sin(i * 2.7 + j * 1.9) * 0.34) * f * 86.0)
		if pts.size() >= 2:
			draw_polyline(pts, Color(0.5, 0.05, 0.14, 0.7), 7.0)
			draw_polyline(pts, Color(0.05, 0.03, 0.05), 4.0)


## 取侧视战斗图第 1 格在屏幕上的实际可见身高与脚底留白（按 XSkinRosterPage.draw_battler 同缩放，不写死高度）
static func _battler_metrics(name: String, max_h: float) -> Dictionary:
	var tex := XSkinRosterPage.keep_tex(XDB.img_path("sv_actors", name) if name != "" else "")
	if tex == null:
		return {"h": 110.0, "pad_b": 0.0}
	var cw := tex.get_width() / 9.0
	var ch := tex.get_height() / 6.0
	var k := maxf(floorf(max_h / ch) if ch <= max_h else max_h / ch, 0.01)
	var cached: Dictionary = _vis_cache.get(name, {})
	if cached.is_empty():
		var vis_h := ch * 0.8
		var pad_b := 0.0
		var img := tex.get_image()
		if img != null:
			var x0 := int(roundf(cw))
			var x1 := mini(img.get_width(), int(roundf(cw * 2.0)))
			var y1_lim := mini(img.get_height(), int(roundf(ch)))
			var top := y1_lim
			var bot := -1
			for y in range(y1_lim):
				for x in range(x0, x1):
					if img.get_pixel(x, y).a > 0.05:
						if y < top:
							top = y
						if y > bot:
							bot = y
			if bot >= top:
				vis_h = float(bot - top + 1)
				pad_b = maxf(0.0, ch - 1.0 - float(bot))
		cached = {"vis_h": vis_h, "pad_b": pad_b}
		_vis_cache[name] = cached
	return {"h": float(cached.vis_h) * k, "pad_b": float(cached.pad_b) * k}


## 前一半荒魂从左上扑过来、越来越小（吞掉），后一半刺从她身后一根根竖起，由黑变亮
func _draw_king() -> void:
	var m := _battler_metrics(battler, 220.0)
	var h := float(m.h)
	spike_h = h
	var foot := Vector2(size.x * 0.5, size.y * 0.5 + h * 0.5 + float(m.pad_b)).round()
	var base_y := foot.y - float(m.pad_b)
	var mouth := Vector2(foot.x, base_y - h * 0.60)
	if t >= JUMPS:
		var k := (t - JUMPS) / (END - JUMPS)
		var origin := Vector2(foot.x, base_y - h * 0.48)
		var rad := h * 0.21
		var half_w := h * 0.068
		for i in 13:
			var g := clampf(k * 2.2 - absf(i - 6.0) * 0.12, 0.0, 1.0)
			if g <= 0.0:
				continue
			var dir := Vector2.from_angle(lerpf(-PI * 0.96, -PI * 0.04, i / 12.0))
			var base := origin + dir * rad
			var tip := base + dir * h * (1.16 + 0.17 * (i % 2)) * g
			var side := dir.orthogonal() * half_w
			var shine := clampf(k * 2.0 - 0.9, 0.0, 1.0)
			draw_colored_polygon(PackedVector2Array([base - side, tip, base + side]), Color(0.09, 0.07, 0.11).lerp(Color(0.66, 0.7, 0.8), shine))
			draw_line(base, tip, Color(0.3, 0.2, 0.36).lerp(Color(0.97, 0.98, 1.0), shine), 3.0)
	XSkinRosterPage.draw_battler(self, battler, 1, foot, 220.0)
	if t < JUMPS:
		var f := t / JUMPS
		var from := size * Vector2(0.18, 0.2)
		var path := func(back: float) -> Vector2: return from.lerp(mouth, pow(maxf(f - back, 0.0), 1.6))
		XTianqiSoulWisp.paint_soul(self, path, t, clampf((1.0 - f) * 6.0, 0.0, 1.0))


func card_rect() -> Rect2:
	var w := minf(CARD_W, size.x - 40.0)
	var rows := ceili(skills.size() / 2.0)
	var h := 250.0 + rows * 42.0 + 52.0
	return Rect2(((size - Vector2(w, h)) / 2.0).round(), Vector2(w, h))


func _draw_card() -> void:
	var p := card_rect()
	var tex := XSkinConfirm.s3_panel_tex()
	RenderingServer.canvas_item_add_nine_patch(get_canvas_item(), p, Rect2(0, 0, 96, 96), tex.get_rid(), Vector2(24, 24), Vector2(24, 24))
	_icon(to_icon, Vector2(p.get_center().x, p.position.y + 72.0), 96.0)
	var y := p.position.y + 156.0
	_mid(XUiSkin.font("title"), title, y, 30, XUiSkin.GOLD_LIGHT)
	_mid(XUiSkin.font("body"), sub, y + 32.0, 18, XUiSkin.TEXT_2)
	XUiSkin.draw_divider(self, p.position.x + 24.0, p.end.x - 24.0, y + 50.0, true, 0.8)
	y += 66.0
	var f := XUiSkin.font("body")
	var col_w := (p.size.x - 64.0) / 2.0
	for i in skills.size():
		var sk := XDB.rec("Skills", int(skills[i]))
		var at := Vector2(p.position.x + 32.0 + (i % 2) * col_w, y + (i / 2) * 42.0)
		var ic := XUiSkin.icon(int(sk.get("iconIndex", 0)))
		if ic != null:
			draw_texture_rect(ic, Rect2(at, Vector2(32, 32)), false)
		var fit := XSkinList.fit_text(f, str(sk.get("name", "")), col_w - 52.0, 19, 14)
		XUiSkin.ds(self, f, at + Vector2(42.0, 23.0), str(fit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit[1]), XSkinSkillPage.name_color(sk))
	_mid(f, "点击屏幕或按确定继续", p.end.y - 20.0, 16, XUiSkin.TEXT_3)


func _mid(f: Font, text: String, y: float, fs: int, col: Color) -> void:
	var fit := XSkinList.fit_text(f, text, minf(CARD_W, size.x - 40.0) - 40.0, fs, 14)
	var w := f.get_string_size(str(fit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit[1])).x
	XUiSkin.ds(self, f, Vector2(roundf((size.x - w) / 2.0), y), str(fit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit[1]), col)
