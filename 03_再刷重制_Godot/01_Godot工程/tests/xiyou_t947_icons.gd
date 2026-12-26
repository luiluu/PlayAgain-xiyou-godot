extends Node
## T947 启封深渊 6 把新武器图标：各自取到新图（与 content/tianqi/abyss_icons 原图逐像素相同、32×32、最外一圈透明）、
## 放大图是最近邻、旧占位号不再用；其余 22 把图标号照旧；西游档零变化。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
## 号 → [新图序号, 原来的占位号]
const NEW := {8301: [1, 1985], 8305: [2, 5444], 8306: [3, 5208], 8313: [4, 4884], 8315: [5, 5216], 8316: [6, 5161]}
## 其余 22 把（改动前的号）
const OTHERS := {8302: 4837, 8303: 4951, 8304: 5593, 8307: 5633, 8308: 5413, 8309: 5426, 8310: 5186, 8311: 5265, 8312: 5065, 8314: 5558,
	1858: 2848, 1859: 5603, 1860: 4946, 1861: 2949, 1862: 5080, 1863: 5302, 1865: 5304, 1866: 5640, 1867: 2894, 1868: 5589, 1869: 4850, 1870: 4882}

var results: Array = []


func check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(600))


func _ready() -> void:
	_run.call_deferred()


static func _rgba(img: Image) -> Image:
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	return img


## 两张图看得见的像素一样（全透明处的颜色不比：导入时 fix_alpha_border 会改）
static func _same(a: Image, b: Image, scale := 1) -> bool:
	if a.get_size() != b.get_size() * scale:
		return false
	for y in a.get_height():
		for x in a.get_width():
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x / scale, y / scale)
			if p.a8 != q.a8 or (p.a8 > 0 and p.to_rgba32() != q.to_rgba32()):
				return false
	return true


func _run() -> void:
	var kit := Kit.new("xiyou_t947_icons")
	var s := Kit.new_game()
	check("ids_28", XTianqiAbyssWeapons.ids().size() == NEW.size() + OTHERS.size(), XTianqiAbyssWeapons.ids().size())
	var seen: Array = []
	for id in NEW:
		var want: int = XTianqiAbyssWeapons.ICON_BASE + int(NEW[id][0])
		var rec := XDB.rec("Weapons", id)
		var icon := int(rec.get("iconIndex", 0))
		check("rec.%d" % id, icon == want and icon != int(NEW[id][1]), [icon, want])
		var item := XGear.create("weapon", id, s)
		check("gear.%d" % id, int(item.get("iconIndex", 0)) == want, item.get("iconIndex"))
		var src := _rgba(Image.load_from_file(ProjectSettings.globalize_path("res://content/tianqi/abyss_icons/%02d.png" % int(NEW[id][0]))))
		var t := XUI.icon_texture(icon)
		if t == null:
			check("texture.%d" % id, false, "null")
			continue
		var img := _rgba(t.atlas.get_image().get_region(Rect2i(t.region)))
		check("texture.%d" % id, img.get_size() == Vector2i(32, 32) and _same(img, src), img.get_size())
		var edge := 0
		for i in 32:
			for p in [Vector2i(i, 0), Vector2i(i, 31), Vector2i(0, i), Vector2i(31, i)]:
				edge = maxi(edge, img.get_pixelv(p).a8)
		check("edge.%d" % id, edge == 0, edge)
		var big := XItemStatusPainter.large_icon(icon)
		check("large.%d" % id, big != null and _same(_rgba(big.get_image()), src, int(XItemStatusPainter.ICON_SIZE) / 32), big.get_size() if big else null)
		check("distinct.%d" % id, seen.all(func(o): return not _same(img, o)))
		seen.append(img)
	for id in OTHERS:
		var icon := int(XDB.rec("Weapons", id).get("iconIndex", 0))
		check("keep.%d" % id, icon == int(OTHERS[id]) and not XTianqiAbyssWeapons.is_icon(icon), icon)
	check("range", not XTianqiAbyssWeapons.is_icon(XTianqiAbyssWeapons.ICON_BASE) and not XTianqiAbyssWeapons.is_icon(XTianqiAbyssWeapons.ICON_BASE + 7))
	# 西游档：表外号没有记录，原表就有的那 12 把是原表的图标
	XState.current = XState.new_game_blank(false)
	check("xiyou.mode", not XTianqi.active(XState.current))
	for id in OTHERS:
		if id < 8000:
			var raw: Array = XDB.table("Weapons")
			check("xiyou.keep.%d" % id, int(XDB.rec("Weapons", id).iconIndex) == int(raw[id].iconIndex))
	check("xiyou.no_new", NEW.keys().all(func(id): return not XTianqiAbyssWeapons.has_new("Weapons", id)))
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
