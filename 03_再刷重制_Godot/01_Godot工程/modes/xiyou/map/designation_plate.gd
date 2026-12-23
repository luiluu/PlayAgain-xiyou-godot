class_name XDesignationPlate
extends XMVCanvas
## 【cc·悟空·未经审查】玩家头顶名牌（Star_Designation Sprite_Character.initialize／updateOther，单机分支）：
## 玩家与载具的精灵各挂一张 180×78 画布，anchor (0.5, 1)、在精灵原点上方 offsetY（48）处；字号 16、粗体、黑色描边。
## 画布内：图标 drawIcon(icon, 58, 0)（Star 版 drawIcon 再右移半格 16 → x 74，32×32）、称号名 y 32 行高 22 居中（称号颜色）、
## 开局名字 $gamePlayer.SaveActorName y 54 行高 22 居中（白色）。玩家精灵透明时随精灵隐藏；载具的那张只在玩家坐着它、位置重合时显示。
## installDisplayPreferencesRuntime 另有一张名牌，只在精灵没有 _nameSpriteOL 时画，单机玩家与载具都有，所以不出现。
## 参照为读码（参照引擎里 Sprite 是桩，量不了画面）；常量见下。ui-pixel4 起与原版浏览器里的名牌位图逐像素比（tests/xiyou_designation_plate）。
const W := 180.0
const H := 78.0
const FONT_SIZE := 16
const ICON_X := 74.0   # drawIcon(…, 58, 0)：Star 版 blt 到 x + pw/2
const TITLE_Y := 32.0
const NAME_Y := 54.0
const LINE := 22.0
## 新界面名牌字的描边（无底框后靠它压住浅色地面）
const PLATE_OUTLINE := Color(0, 0, 0, 0.85)
const PLATE_OUTLINE_SIZE := 4
const PLATE_FONT_SIZE := 15

var _sig := ""
var _bold_font: FontVariation


static func offset_y() -> float:
	return absf(float(str(XDesignation.params().get("offsetY", "48"))))


func _init() -> void:
	super()
	_bold_font = FontVariation.new()
	_bold_font.base_font = XUI.font()
	_bold_font.variation_embolden = 0.3  # Bitmap.fontBold（ui-pixel4 与原版位图比：0.7 平均差 6.2、0.3 为 4.0、0 为 4.0，墨迹框都在 1 像素内）
	font = _bold_font
	size = Vector2(W, H)
	painter = _paint
	clip_contents = false


## shift：行走图上移 6（物件图 0），名牌跟着精灵画的位置走
func place(shift: float) -> void:
	position = Vector2(-W / 2.0, -shift - offset_y() - H)


static func _flow_style_of(d_name: String, s: XState) -> String:
	var st := XHonghuangTitles.flow_style(d_name)
	if st != "":
		return st
	return XTianqiTitles.flow_style(d_name, s)


static func _flow_color(style: String, i: int, n: int, t: float) -> Color:
	if style == XTianqiTitles.FLOW_ZHENGDAO:
		return XTianqiTitles.flow_color(style, i, n, t)
	return XHonghuangTitles.flow_color(style, i, n, t)


static func _flow_outline(style: String, t: float):
	if style == XTianqiTitles.FLOW_ZHENGDAO:
		return XTianqiTitles.flow_outline(style, t)
	return XHonghuangTitles.flow_outline(style, t)


func refresh(s: XState) -> void:
	var d := s.designation if s != null else {}
	var d_name := str(d.get("name", ""))
	var flow := _flow_style_of(d_name, s)
	var sig := "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [XUiSkin.on(), s.actor_name if s != null else "", d_name, d.get("icon", 0), d.get("color", ""),
		XHonghuangTitles.ENABLED, XTianqiTitles.ENABLED, flow, XGraphics.fx_on(), XHonghuangTitles.worn_ok(s)]
	if sig != _sig:
		_sig = sig
		queue_redraw()
	elif flow != "" and XGraphics.fx_on():
		queue_redraw()  # T493／T845 流光称号：画面特效开着才每帧重画，关着停在一帧


## T493 流光的时间（画面特效关着时停在 0）
static func flow_time() -> float:
	return Time.get_ticks_msec() / 1000.0 if XGraphics.fx_on() else 0.0


func _paint(c: XMVCanvas) -> void:
	var s := XState.current
	if s == null:
		return
	var d := s.designation if XHonghuangTitles.worn_ok(s) else {}  # T493 返修 P1-1：没兑换记号的 52／53 不显示
	var col := Color.from_string(str(d.get("color", "#ffffff")), Color.WHITE)
	var d_name := str(d.get("name", ""))
	var flow := _flow_style_of(d_name, s)
	if XUiSkin.on():
		# 新界面：称号（标题字体）＋名字（正文字体），不再垫底框（T095，Kyo 11-16「玩家名怎么有个框」）；
		# 地面颜色深浅都有，字带一圈黑描边保证看得清
		c.clean_text = true
		var ft := XUiSkin.font("title")
		var fb := XUiSkin.font("body")
		var py := 26.0
		var tex := XUI.icon_texture(int(d.get("icon", 0)))
		if tex != null:
			c._keep.append(tex)
			c.draw_texture_rect(tex, Rect2((W - 28.0) / 2.0, 0.0, 28.0, 28.0), false)
		if flow != "":
			_flow_line(c, ft, d_name, py + 4.0, XFontScale.size(PLATE_FONT_SIZE), flow)
		else:
			_outlined(c, ft, d_name, py + 4.0, col)
		_outlined(c, fb, s.actor_name, py + 26.0, Color.WHITE)
		return
	c.clean_text = false
	c.font = _bold_font
	c.icon(int(d.get("icon", 0)), ICON_X, 0.0)
	if flow != "":
		_flow_line(c, _bold_font, d_name, TITLE_Y, FONT_SIZE, flow)
	else:
		c.text(d_name, 0.0, TITLE_Y, W, "center", col, FONT_SIZE, LINE, 1.0, 1.0, Vector2.ZERO, Color.BLACK)
	c.text(s.actor_name, 0.0, NAME_Y, W, "center", Color.WHITE, FONT_SIZE, LINE, 1.0, 1.0, Vector2.ZERO, Color.BLACK)


## 新界面名牌一行字：居中、黑描边（太长按画布宽压窄）
func _outlined(c: XMVCanvas, f: Font, s: String, y: float, col: Color) -> void:
	if s == "":
		return
	var size := XFontScale.size(PLATE_FONT_SIZE)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var sx := minf(1.0, (W - 8.0) / maxf(w, 1.0))
	var base := y + LINE - (LINE - size * 0.7) / 2.0
	c.draw_set_transform(Vector2(roundf((W - w * sx) / 2.0), roundf(base)), 0.0, Vector2(sx, 1.0))
	c.draw_string_outline(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, PLATE_OUTLINE_SIZE, PLATE_OUTLINE)
	c.draw_string(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	c.draw_set_transform(Vector2.ZERO)


## T493／T845 流光称号一行：居中、逐字按流光函数上色（时间流动）；描边黑色，洪荒首证／天启证道换成明暗起伏的暖色光晕
func _flow_line(c: XMVCanvas, f: Font, s: String, y: float, size: int, style: String) -> void:
	var t := flow_time()
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var sx := minf(1.0, (W - 8.0) / maxf(w, 1.0))
	var base := y + LINE - (LINE - size * 0.7) / 2.0
	var ol = _flow_outline(style, t)
	var outline: Color = ol if ol is Color else PLATE_OUTLINE
	var ol_size := PLATE_OUTLINE_SIZE + (1 if style == XTianqiTitles.FLOW_ZHENGDAO else 0)
	c.draw_set_transform(Vector2(roundf((W - w * sx) / 2.0), roundf(base)), 0.0, Vector2(sx, 1.0))
	c.draw_string_outline(f, Vector2.ZERO, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ol_size, outline)
	var x := 0.0
	var n := s.length()
	for i in range(n):
		var ch := s.substr(i, 1)
		XUiSkin.ds(c, f, Vector2(x, 0.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, _flow_color(style, i, n, t))
		x += f.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	c.draw_set_transform(Vector2.ZERO)
