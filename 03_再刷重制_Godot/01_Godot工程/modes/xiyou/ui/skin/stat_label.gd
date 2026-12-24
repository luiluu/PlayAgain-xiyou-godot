class_name XStatLabel
extends Label
## 行内属性上色的 Label（T888）：自带的字变透明（描边照画），按同样的折行位置自己逐段画。没有可上色的词、关着开关、西游档就是普通 Label。

var base := Color.WHITE
var active := false


## 字的颜色交给它定：返回该写进 font_color 的颜色（要自己画时是透明）
func setup(color: Color) -> Color:
	base = color
	active = XStatText.on() and XStatText.neutral(color) and not XStatText.runs(text).is_empty()
	return Color(color, 0.0) if active else color


func _draw() -> void:
	if not active:
		return
	var f: Font = label_settings.font if label_settings != null and label_settings.font != null else get_theme_font("font")
	var fs := label_settings.font_size if label_settings != null else get_theme_font_size("font_size")
	var up := f.get_ascent(fs)
	var t := text
	var rs := XStatText.runs(t)
	var k := 0
	var from := -1          # 正在攒的一段：同一行、同一种颜色
	var pos := Vector2.ZERO
	var col := base
	for i in t.length():
		while k < rs.size() and i >= int(rs[k][1]):
			k += 1
		var c: Color = Color(rs[k][2], base.a) if k < rs.size() and i >= int(rs[k][0]) else base
		var r := get_character_bounds(i)
		if from >= 0 and (c != col or r.size == Vector2.ZERO or not is_equal_approx(r.position.y, pos.y)):
			draw_string(f, pos + Vector2(0, up), t.substr(from, i - from), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			from = -1
		if from < 0 and r.size != Vector2.ZERO:
			from = i
			pos = r.position
			col = c
	if from >= 0:
		draw_string(f, pos + Vector2(0, up), t.substr(from), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
