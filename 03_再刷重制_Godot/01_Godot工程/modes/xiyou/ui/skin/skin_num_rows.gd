class_name XSkinNumRows
extends RefCounted
## 【cc·天启篇·未经审查】T907：装备卡的「数字在前、名目在后」行（D535）。数字亮白加粗，名目按属性色。
## item＝{num, name, spans?, tag?, tag_color?, tip?, dim?}；num 空＝整句。cols 2＝两个一排，放不下半宽的独占一行，再长就折行，不截断。
## 装备页的牌（XSkinCard）和展开页（XSkinGearDetail）共用；layout 只排，draw 只画。

const GAP := 12.0
const PAIR_MAX := 34.0   # 两个一排时整排最宽几个字：展开的宽牌上两列不拉太远
static var _bold := {}


static func bold(f: Font) -> Font:
	var k := f.get_instance_id()
	if not _bold.has(k):
		var v := FontVariation.new()
		v.base_font = f
		v.variation_embolden = 0.55
		_bold[k] = v
	return _bold[k]


static func _w(f: Font, s: String, fs: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## 两个一排时第二列从哪开始
static func col2(w: float, fs: int) -> float:
	return (minf(w, fs * PAIR_MAX) + GAP) / 2.0


## → [[片…], …]，一层是一行。片＝{item, x, num, nx, spans, from, to, first}
static func layout(items: Array, cols: int, w: float, fs: int, f: Font) -> Array:
	var b := bold(f)
	var tagged := items.any(func(q): return str(q.get("tag", "")) != "")
	var tx := ceilf(fs * 1.75) if tagged else 0.0
	var nw := fs * 3.2
	for q in items:
		if str(q.get("num", "")).length() <= 7:
			nw = maxf(nw, _w(b, str(q.get("num", "")), fs))
	nw = ceilf(nw + fs * 0.45)
	var half := (minf(w, fs * PAIR_MAX) - GAP) / 2.0
	var out := []
	var open := false
	for q in items:
		var num := str(q.get("num", ""))
		var name := XStatText.show(str(q.get("name", "")))
		var nx := tx + (maxf(nw, ceilf(_w(b, num, fs) + fs * 0.45)) if num != "" else 0.0)
		var spans: Array = q.get("spans", [])
		if spans.is_empty() or "".join(PackedStringArray(spans.map(func(s): return str(s[0])))) != name:
			spans = [[name, XUiSkin.TEXT]]
		if q.get("dim", false):
			spans = [[name, XUiSkin.TEXT_3]]
		if cols == 2 and nx + _w(f, name, fs) <= half:
			var piece := {"item": q, "x": 0.0, "num": num, "nx": nx, "spans": spans, "from": 0, "to": name.length(), "first": true, "tx": tx}
			if open:
				piece.x = half + GAP
				out[-1].append(piece)
				open = false
			else:
				out.append([piece])
				open = true
			continue
		open = false
		var first := true
		for r in XSkinText.wrap_ranges(name, f, fs, maxf(w - nx, fs * 4.0)):
			out.append([{"item": q, "x": 0.0, "num": num if first else "", "nx": nx, "spans": spans, "from": r.x, "to": r.y, "first": first, "tx": tx}])
			first = false
	return out


## 从第 i 行起，同一条占了几行（长词条折行）：能点的地方和高亮框要盖住整条
static func span(lines: Array, i: int) -> int:
	var n := 1
	while i + n < lines.size() and is_same(lines[i + n][0].item, lines[i][0].item) and not lines[i + n][0].first:
		n += 1
	return n


## 能点的词条被选中（手柄焦点）或点开时的框：详情牌和装备详情页同一个样子
static var last_focus := Rect2()   # 最近一次画在哪（专项用）
static func draw_focus(t: Control, r: Rect2, a := 1.0) -> void:
	last_focus = r
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(XUiSkin.GOLD, 0.14 * a)
	sb.border_color = Color(XUiSkin.GOLD, 0.6 * a)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.draw(t.get_canvas_item(), r)


## 画一行；base＝这一行字的基线。返回这一行里能点的项 [[item, 相对 x, 宽]]
static func draw_line(t: Control, line: Array, x0: float, base: float, w: float, fs: int, f: Font, a := 1.0) -> Array:
	var hits := []
	for p in line:
		var q: Dictionary = p.item
		var x: float = x0 + p.x
		var tag := str(q.get("tag", ""))
		var dim: bool = q.get("dim", false)
		if tag != "" and p.first:
			draw_tag(t, x, base, fs, f, tag, XUiSkin.TEXT_3 if dim else q.get("tag_color", XUiSkin.TEXT_2), float(q.get("tag_fill", 0.13)), a)
		if p.num != "":
			XUiSkin.ds(t, bold(f), Vector2(x + p.tx, base), p.num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(XUiSkin.TEXT_3 if dim else Color.WHITE, a))
		var at := 0
		var px: float = x + p.nx
		for s in p.spans:
			var st := str(s[0])
			var from := maxi(int(p.from), at)
			var to := mini(int(p.to), at + st.length())
			if to > from:
				var part := st.substr(from - at, to - from)
				XUiSkin.ds(t, f, Vector2(px, base), part, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(s[1], (s[1] as Color).a * a))
				px += _w(f, part, fs)
			at += st.length()
		if q.has("tip"):
			hits.append([q, x - x0, w])
	return hits


## 行首的小方块（天、玄、凡）
static func draw_tag(t: Control, x: float, base: float, fs: int, f: Font, tag: String, color: Color, fill: float, a := 1.0) -> void:
	var side := roundf(fs * 1.2)
	var r := Rect2(x, roundf(base - fs * 0.36 - side / 2.0), side, side)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(color, fill * a)
	sb.border_color = Color(color, 0.8 * a)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.draw(t.get_canvas_item(), r)
	var ts := roundi(fs * 0.8)
	XUiSkin.ds(t, f, Vector2(r.position.x + (side - _w(f, tag, ts)) / 2.0, r.position.y + side / 2.0 + ts * 0.36), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, Color(color, a))


## 摆进容器里的一行（洗词条、吸取的词条列表）：宽度由容器给，折行时自己长高
class Line extends Control:
	var item := {}
	var fs := 17
	var _lines := []

	func _init(q := {}, size_px := 17) -> void:
		item = q
		fs = size_px
		mouse_filter = Control.MOUSE_FILTER_PASS
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(fs * 8.0, fs * 1.6)
		resized.connect(_fit)

	func _fit() -> void:
		_lines = XSkinNumRows.layout([item], 1, size.x, fs, XUiSkin.font("body"))
		custom_minimum_size.y = maxi(1, _lines.size()) * roundf(fs * 1.6)
		queue_redraw()

	func _draw() -> void:
		var f := XUiSkin.font("body")
		var lh := roundf(fs * 1.6)
		var y := (size.y - _lines.size() * lh) / 2.0
		for ln in _lines:
			XSkinNumRows.draw_line(self, ln, 0.0, y + lh / 2.0 + fs * 0.36, size.x, fs, f)
			y += lh
