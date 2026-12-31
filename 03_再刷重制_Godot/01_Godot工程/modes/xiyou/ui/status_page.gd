class_name XStatusPage
extends XActorPage
## 主菜单「状态」：JAH_StatusMenuCore（Scene_Status＋JAH_Window_Status_*），按正式 v0.28 运行时读数逐像素复现
## （夹具 tests/fixtures/status_page_oracle.json：各窗口矩形与每页 contents 上的 drawText／blt／fillRect 调用；
##  参照截图 04_验证/本地结果/原版参照/bajie8_status_p0～p2）。
## - 选页窗 (0,0,1280,64)：4 列（项宽 304、间距 12），文字居中（内边距 6）；左右换页（按下时循环），上下滚动当前页，
##   Q/W 与 PageUp/PageDown 换角色，取消返回。页窗在下面，不活动，只显示。
## - 页窗原在 (0,72,1280,648)；开着战力时上面插战力条 XPowerStrip (24,72,1232,36)，页窗下移到 (0,108,1280,612)。
##   每页一个可滚动窗口（行高 36，可见 contents 高 ÷ 36 行），按角色重置滚动；超出时右下有翻页箭头。
## - 表头（drawVanillaHeader，ExtraVanillaBlank）：脸 (14,18)；名字 (204,0,168)＋昵称「, "昵称"」紧接其后；职业 (204,36)；
##   状态图标 (204,72)；「Lv」与等级 (204,144)；HP/MP/TP 量条 (780,0/36/72, 宽 458)；经验条 (780,144)：右「EXP」、
##   左「距离下一Lv」、剩余经验右对齐；分隔线 y 197（白 48/255，高 2）。表头 6 行，页内容从 y 216 起。
## - 第 1 页「状态」：两列各 13 项（名 160 系统色＋值 60 右对齐；列 x 82、466，空项留空行）；装备列 x 850，按部位逐行。
## - 第 2 页「加成与抗性」：元素／加成（CodexElements 元素伤害加成，两位小数）／穿透（百分比）／承伤（按档位着色），
##   武器类型加成，其他加成 13 项（爆伤、终伤、全队掉率、再次行动、攻击次数、技能档位、消耗、连击、元素转换）；元素名用元素色。
## - 第 3 页「掌握」：「角色可使用」，职业特性可装备的武器／防具类型（mpGaugeColor2），超出窗口高时换列。
## - 第 4 页「修行」（installNativeGuidanceRuntime JAH_Window_Status_Zhenqi，行由 XGuide.page_rows 给出）：
##   head 系统色「【…】」(6, 宽 1240)；text 按 drawTextEx 从 x 6 起画，\C[n] 换色；cols 四列宽 floor(1252×.16/.28/.26/.26)，
##   首列左对齐、其余右对齐（宽减 6），表头系统色、首列普通色、warn 行第 4 列红字 textColor(2)。五个乘区不移植（O-044）。
## - v0.62 起修行拆两页（XGuide.PANEL_V062，O-292）：第 4 页「修行」（G.panelRows），第 5 页「修行·详细」（G.detailRows，
##   真气＋难度对照；「战力构成」五乘区不移植）。选页窗按 maxCols＝页数排：项宽 floor((1280−28+12)/5−12)＝240、间距 12。
##   原版第 4 页按手机虚拟按键缩进（CodexV019.padRects，只在安卓宿主有）；重制版暂不缩进（桌面同原版，安卓待平台车道接虚拟键位）。
##   O-032（套装页）随之撤销：套装加成仍在物品说明卡与装备页显示。
## - 右上角「战力 N」按钮（XPowerPanel.make_button）打开角色战力面板（XPowerPanel）；关掉战力时没有按钮和战力条。
## 天启篇新界面（ui-skin-1c，XUiSkin.on() 时）：不建旧窗口，建 XSkinStatusPage（左角色牌、右页签＋页内容）；页、滚动、换人还是这一页的
## page／tops／actor_index，变了就 skin.sync()。新布局不放战力条和战力按钮（战力先藏）。关着时一行不变。

const SELECT_RECT := Rect2(0, 0, 1280, 64)
const PAGE_Y := 72.0
const LH := 36.0
const PAD := 14.0
const PAGE_NAMES := ["状态", "加成与抗性", "掌握", "修行"]
const PAGE_NAMES_V062 := ["状态", "加成与抗性", "掌握", "修行", "修行·详细"]
## installEquipmentDetailV041Runtime 包 JAH_Window_Status_Resistances.calcWeaponBonus：武器类型加成后缀「 生效」（isWtypeEquipped）／「 未持有」。
## O-295（跟新源的显示改动，关＝v0.28 只写百分比）
static var WTYPE_HOLD_V041 := true
## T830-C5：启封档「全队掉率」显示递减后的有效倍率与封顶；false＝照西游的连乘写法
static var STATUS_SHOW_TQ := true
## 修行页四列（drawPageBlock：availableWidth＝contents 宽 1252）
const GUIDE_COLS := [200.0, 350.0, 325.0, 325.0]
## 4 页时的项宽、间距（Window_HorzCommand：itemWidth＝floor((宽−2×14＋12)/maxCols−12)，项距＝项宽＋12）
const ITEM_W := 304.0
const ITEM_STEP := 316.0
const HEADER_LINES := 6
## JAH 参数：每列项数、名宽、值宽、装备列（RequiredColumnWidth 440、EquipColumnWidth 320）
const PARAM_COLS := 2
const PARAM_ROWS := 13
const NAME_W := 160.0
const VALUE_W := 60.0
const PARAM_X := [82.0, 466.0]
const EQUIP_X := 850.0
## 承伤档位（ResistanceThresholds／ResistanceColors，textColor 编号；-1 不换色）
const RESIST_THRESHOLDS := [2.01, 1.01, 1.0, 0.5, 0.01, 0.0, -0.99, -10.0]
const RESIST_COLORS := [10, 2, -1, 5, 13, 14, 3, 11]

var page := 0
var tops := [0, 0, 0, 0, 0]
var select_win: XMVWindow
var page_win: XMVWindow
var power_strip: XPowerStrip
var power_button: Button
var power_panel: XPowerPanel
var _last_actor := -1
var skin: XSkinStatusPage


func rebuild() -> void:
	super.rebuild()
	var a := actor()
	if a.actor_id != _last_actor:
		tops = [0, 0, 0, 0, 0]
		_last_actor = a.actor_id
	if XUiSkin.on():
		if skin == null:
			skin = XSkinStatusPage.new(self)
			add_child(skin)
		_scroll(0)
		return
	# 战力条占页窗原位置的上 36，页窗下移；关掉战力时没有
	var page_y := PAGE_Y
	power_strip = XPowerStrip.make(content, a, PAGE_Y, 1280)
	if power_strip != null:
		page_y += XPowerStrip.HEIGHT
	page_win = XMVWindow.make(content, Rect2(0, page_y, 1280, 720 - page_y), XUI.MENU_WINDOW_OPACITY, _paint_page)
	select_win = XMVWindow.make(content, SELECT_RECT, XUI.MENU_WINDOW_OPACITY, _paint_select)
	select_win.canvas.blink = true
	power_button = XPowerPanel.make_button(a, open_power)
	if power_button != null:
		content.add_child(power_button)
	_scroll(0)


func open_power() -> void:
	if power_panel != null and is_instance_valid(power_panel):
		return
	power_panel = XPowerPanel.open(self, actor())
	power_panel.closed.connect(func(): power_panel = null)


## 可见行数（Window_Selectable.maxPageRows）
func page_rows() -> int:
	if skin != null:
		return skin.visible_rows()
	return floori((page_win.size.y - PAD * 2) / LH)


func max_top() -> int:
	if skin != null:
		return skin.max_top()
	return maxi(0, line_count(actor(), page) - page_rows())


func _scroll(d: int) -> void:
	tops[page] = clampi(tops[page] + d, 0, max_top())
	if skin != null:
		skin.sync()
		return
	page_win.up_arrow = tops[page] > 0
	page_win.down_arrow = tops[page] < max_top()
	select_win.refresh()
	page_win.refresh()


func set_page(i: int) -> void:
	if i == page:
		return
	page = i
	XSound.system(0)
	_scroll(0)


static func page_names() -> Array:
	return PAGE_NAMES_V062 if XGuide.PANEL_V062 else PAGE_NAMES


static func item_w() -> float:
	return floorf((1280.0 - PAD * 2 + 12) / page_names().size() - 12)


static func item_step() -> float:
	return item_w() + 12


## 当前页画出的全部文字（测试用）
func all_text() -> String:
	return "\n".join(page_names() + page_ops(actor(), page, page_win.size.y if page_win != null else 612.0).filter(func(op): return op[0] == "text").map(func(op): return str(op[1])))


# ---- 绘制 ----
func _paint_select(c: XMVCanvas) -> void:
	var names := page_names()
	var iw := item_w()
	for i in range(names.size()):
		var r := Rect2(i * item_step(), 0, iw, LH)
		if i == page:
			c.cursor(r, true)
		c.text(names[i], r.position.x + 6, 0, iw - 12, "center")


func _paint_page(c: XMVCanvas) -> void:
	var dy: float = -tops[page] * LH
	for op in page_ops(actor(), page, page_win.size.y):
		match str(op[0]):
			"text":
				c.text(op[1], op[2], op[3] + dy, op[4], op[6], Color(op[8]), op[7], op[5])
			"face":
				c.face(op[1], op[2], op[3], op[4] + dy)
			"icon":
				c.icon(op[1], op[2], op[3] + dy)
			"gauge":
				var w: float = op[3]
				# 记录的是填充宽 floor(w×rate)−2；换回比例时加半格，floor(w×(k/w)) 有时会得 k−1（w=458 时 13 个宽度少画 1px）
				c.gauge(op[1], op[2] + dy, w, (op[4] + 2.5) / w if op[4] > 0 else 0.0, Color(op[5]), Color(op[6]))
			"line":
				c.draw_rect(Rect2(op[1], op[2] + LH / 2 - 1 + dy, op[3], 2), Color(1, 1, 1, 48 / 255.0))


## 各页行数（getLineCount：表头 6 行＋页内容）
static func line_count(a: XActor, p: int) -> int:
	match p:
		0:
			return HEADER_LINES + PARAM_ROWS
		1:
			return HEADER_LINES + 14
		2:
			return HEADER_LINES + 10
		3:
			return HEADER_LINES + XGuide.page_rows(XState.current, a).size()
		_:
			return HEADER_LINES + XGuide.detail_rows(XState.current, a).size()


# ---- 绘制调用（与正式版 contents 上的调用一一对应，测试直接比对） ----
## ["text", 文字, x, y, 宽, 行高, 对齐, 字号, 颜色] ["face", 文件, 序号, x, y] ["icon", 序号, x, y]
## ["gauge", x, y, 宽, 填充宽, 色1, 色2] ["line", x, y, 宽]（drawHorzLine 的 y：线画在 y+17）
static func page_ops(a: XActor, p: int, window_h := 612.0) -> Array:
	var ops := header_ops(a)
	match p:
		0:
			ops += _params_ops(a)
		1:
			ops += _resist_ops(a)
		2:
			ops += _mastery_ops(a, window_h)
		3:
			ops += _guide_ops(a)
		_:
			ops += _guide_ops(a, XGuide.detail_rows(XState.current, a))
	return ops


static func _t(s: String, x: float, y: float, w: float, align := "left", color := XUI.TEXT) -> Array:
	return ["text", s, x, y, w, LH, align, XUI.FONT_SIZE, "#" + color.to_html(false)]


static func _tw(s: String) -> float:
	return XUI.font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, XUI.FONT_SIZE).x


static func _term(i: int) -> String:
	return str(XDB.system().get("terms", {}).get("basic", [])[i])


static func header_ops(a: XActor) -> Array:
	var ops := []
	var d := a.data()
	ops.append(["face", str(d.get("faceName", "")), int(d.get("faceIndex", 0)), PAD, ceilf(LH / 2)])
	# drawBasicInfo：x 204，宽 max(367, 204 + 窗宽 × 0.45) = 780
	var x := 204.0
	var w := maxf(367.0, 204.0 + 1280 * 0.45)
	var name := a.display_name()
	var nick := a.display_nickname()
	if nick != "":
		var nw := _tw(name)
		ops.append(_t("，「%s」" % nick, x + nw, 0, w - nw - PAD))
	ops.append(_t(name, x, 0, 168, "left", XMenu._hp_color(a)))
	var cls := str(a.class_data().get("name", ""))
	if cls != "":
		ops.append(_t(cls, x, LH, 168))
	var n := 0
	for st in a.states():
		if int(st.get("iconIndex", 0)) > 0 and n < 4:
			ops.append(["icon", int(st.iconIndex), x + n * 32, LH * 2 + 2])
			n += 1
	var nat := XTianqiNature.line_of(a)   # T482 返修 R2（小o P1-3）：原版界面状态页补「角色属性」，放在状态图标与等级之间的空行；西游档为空
	if nat != "":
		var np := XTianqiNature.split_line(nat)
		var lbw := _tw(str(np[0]) + "  ")
		ops.append(_t(str(np[0]), x, LH * 3, lbw, "left", XUI.SYSTEM))
		ops.append(_t(str(np[1]), x + lbw, LH * 3, 400.0))
	var lv := _term(1)
	var lw := _tw(lv)
	ops.append(_t(lv, x, LH * 4, lw, "left", XUI.SYSTEM))
	ops.append(_t(XMenu._group(a.level), x + lw, LH * 4, _tw(XMenu._group(a.max_level())), "right"))
	# drawGauges：x max(571, 780)，宽 contents 1252 − x − 14 = 458
	var gx := maxf(571.0, w)
	var gw := 1252.0 - gx - PAD
	ops += _param_gauge(_term(3), a.hp, a.mhp, gx, 0, gw, "hp", XMenu._hp_color(a))
	ops += _param_gauge(_term(5), a.mp, a.mmp, gx, LH, gw, "mp", XUI.TEXT)
	var tp_rate := a.tp / a.max_tp() if a.max_tp() > 0 else 0.0
	ops.append(_gauge(gx, LH * 2, gw, tp_rate, "tp"))
	ops.append(_t(_term(7), gx, LH * 2, 44, "left", XUI.SYSTEM))
	ops.append(_t(str(int(a.tp)), gx + gw - 64, LH * 2, 64, "right"))
	# drawActorXp（只显示剩余）：经验条宽 max(458, 320)
	var max_lv := a.level >= a.max_level()
	var v1 := float(a.exp_total - a.exp_for_level(a.level))
	var need := float(a.exp_for_level(a.level + 1) - a.exp_total)
	var v2 := need + v1
	var rate := 1.0 if max_lv else (v1 / v2 if v2 > 0 else 0.0)
	var v3 := 0.0 if max_lv else v2 - v1
	ops.append(_gauge(gx, LH * 4, gw, rate, "xp"))
	var exp_a := _term(9)
	var ew := _tw(exp_a)
	ops.append(_t(exp_a, gx + gw - ew, LH * 4, ew, "right", XUI.SYSTEM))
	var next := str(XDB.system().get("terms", {}).get("messages", {}).get("expNext", "")).replace("%1", lv)
	ops.append(_t(next, gx, LH * 4, _tw(next), "left", XUI.SYSTEM))
	ops.append(_t(XMenu._group(v3), gx, LH * 4, gw - ew - _tw(" "), "right"))
	ops.append(["line", 0.0, LH * 5, 1252.0])
	return ops


## YEP drawGauge：填充宽 floor(宽 × 比例) − 2
static func _gauge(x: float, y: float, w: float, rate: float, kind: String) -> Array:
	var cols: Array = XUI.GAUGES[kind]
	return ["gauge", x, y, w, maxf(floorf(w * clampf(rate, 0.0, 1.0)) - 2.0, 0.0), "#" + cols[0].to_html(false), "#" + cols[1].to_html(false)]


## drawActorHp/Mp：量条、标签（宽 44）、「当前 / 最大」（数值宽按最大值）
static func _param_gauge(label: String, cur: float, mx: float, x: float, y: float, w: float, kind: String, color: Color) -> Array:
	var ops := [_gauge(x, y, w, cur / maxf(mx, 1.0), kind), _t(label, x, y, 44, "left", XUI.SYSTEM)]
	var current := XXiyouNumber.grouped(cur)
	var maximum := XXiyouNumber.grouped(mx)
	var vw := _tw(maximum)
	if XXiyouNumber.large(cur) != "" or XXiyouNumber.large(mx) != "":
		vw = minf(maxf(vw, _tw(current)), maxf(w - _tw(label) - 4.0, 1.0))
	var sw := _tw("/")
	var x1 := x + w - vw
	var x2 := x1 - sw
	var x3 := x2 - vw
	if x3 >= x + _tw(label):
		ops.append(_t(current, x3, y, vw, "right", color))
		ops.append(_t("/", x2, y, sw, "right"))
		ops.append(_t(maximum, x1, y, vw, "right"))
	else:
		ops.append(_t(current, x1, y, vw, "right", color))
	return ops


static func _num(v: float) -> String:
	return str(int(v)) if v == floorf(v) and absf(v) < 1e15 else str(v)


# ---- 第 1 页：能力值与装备 ----
static func _params_ops(a: XActor) -> Array:
	var ops := []
	var params := XDB.plugin("JAH_StatusMenuCore")
	var y0 := LH * HEADER_LINES
	for col in range(PARAM_COLS):
		var value_w := VALUE_W
		var value_ops := []
		for row in range(PARAM_ROWS):
			var i := col * PARAM_ROWS + row + 1
			var symbol := str(params.get("Parameter %d Symbol" % i, ""))
			if symbol == "":
				continue
			var y := y0 + row * LH
			ops.append(_t(str(params.get("Parameter %d Name" % i, symbol)), PARAM_X[col], y, NAME_W, "left", XUI.SYSTEM))
			var v := float(a.get(symbol))
			var percent := str(params.get("Parameter %d as %%" % i, "true")) == "true"
			var large := "" if percent else XXiyouNumber.large(v)
			var s := "%d%%" % int(XPower.js_round(v * 100)) if percent else _num(v) if large == "" else large
			if large != "":
				value_w = maxf(value_w, _tw(large))
			var op := _t(s, PARAM_X[col] + NAME_W, y, VALUE_W, "right")
			value_ops.append(op)
			ops.append(op)
		var column_end: float = EQUIP_X if col == PARAM_COLS - 1 else PARAM_X[col + 1]
		for op in value_ops:
			op[4] = minf(value_w, column_end - PARAM_X[col] - NAME_W - PAD)
	# drawEquipments：每个部位一行（空部位留空），图标 (x+2, y+2)、名字 (x+36, 宽 276)
	var view := XTianqiGear.view(a)  # 天启篇：13 栏按天启篇排列；原版就是逐格
	for row in range(view.size()):
		var slot: int = view[row]
		var e = a.equips[slot] if slot < a.equips.size() else null
		if not e is Dictionary or e.is_empty():
			continue
		var y := y0 + row * LH
		ops.append(["icon", int(e.get("iconIndex", 0)), EQUIP_X + 2, y + 2])
		ops.append(_t(XQuality.list_name(e), EQUIP_X + 36, y, 276, "left", XGear.color(e)))
	return ops


# ---- 第 2 页：加成与抗性 ----
static func _resist_ops(a: XActor) -> Array:
	var ops := []
	var sys := XDB.system()
	var elements: Array = sys.elements
	var wtypes: Array = sys.weaponTypes
	var name_w := 0.0
	for i in range(1, elements.size()):
		name_w = maxf(name_w, _tw(str(elements[i])))
	var wt_w := 0.0
	for i in range(1, wtypes.size()):
		if str(wtypes[i]) != "":
			wt_w = maxf(wt_w, _tw(str(wtypes[i])))
	var passive_w := _tw("-999%") + PAD
	var pen_w := _tw("9999%") + PAD
	var resist_w := _tw("-999%") + PAD
	# 新界面：带「 生效／ 未持有」后缀时列宽按最长的那种算（T095，Kyo 11-16：新界面放不下时不压窄字、往两边溢出，「0% 未持有」贴住右边「爆伤加成」）。
	# 旧界面照原版 drawText 把字压窄塞进列宽，不改
	var wbonus_w := maxf(_tw("9999%"), _tw("999% 未持有") if WTYPE_HOLD_V041 and XUiSkin.on() else 0.0) + PAD
	name_w += PAD
	wt_w += PAD
	var left := PAD * 2
	var gap := PAD
	var col7 := 170 + left + name_w + passive_w + pen_w + resist_w + wt_w + wbonus_w + gap * 6
	var col8 := col7 + 100 + gap + 15
	var y := LH * HEADER_LINES
	var tx := left + 120
	ops.append(_t("元素", tx, y, name_w, "left", XUI.SYSTEM))
	tx += name_w + gap
	ops.append(_t("加成", tx, y, passive_w, "center", XUI.SYSTEM))
	tx += passive_w + gap
	ops.append(_t("穿透", tx, y, pen_w, "center", XUI.SYSTEM))
	tx += pen_w + gap
	ops.append(_t("承伤", tx, y, resist_w, "center", XUI.SYSTEM))
	tx += resist_w + gap
	ops.append(_t("武器", tx + 50, y, wt_w, "center", XUI.SYSTEM))
	tx += wt_w + gap
	ops.append(_t("加成", tx + 50, y, wbonus_w, "center", XUI.SYSTEM))
	ops.append(_t("其他加成", col7 + 65, y, 100, "left", XUI.SYSTEM))
	y += LH
	var cache := a.passive_cache()
	var equip_cut := XTianqiLedger.equip_element_panel_cut(a, cache)
	var tq := XTianqi.active(XState.current)
	for e in range(1, elements.size()):
		var x := left + 120
		var el_label := "无属性" if (e == 1 and XTianqiElements.deck_on()) else (str(elements[e]) if str(elements[e]) != "" else "元素%d" % e)
		var bonus_v := XDamage.element_bonus(a, e) - float(equip_cut.get(e, 0.0))
		var pen_v := float(cache.get("penetratePercent", {}).get(e, 0.0))
		var rate := a.element_rate(e)
		var neutral := tq and is_zero_approx(bonus_v) and is_zero_approx(pen_v) and is_equal_approx(rate, 1.0)
		var el_c := Color(0.55, 0.55, 0.55) if neutral else _element_color(0 if (e == 1 and XTianqiElements.deck_on()) else e)
		var val_c := Color(0.55, 0.55, 0.55) if neutral else XUI.TEXT
		ops.append(_t(el_label, x, y, name_w, "left", el_c))
		x += name_w + gap
		ops.append(_t(_pct2(bonus_v), x, y, passive_w, "center", val_c))
		x += passive_w + gap
		var pen_str := "—" if (tq and is_zero_approx(pen_v)) else (_num(pen_v) + "%")
		ops.append(_t(pen_str, x, y, pen_w, "center", val_c))
		x += pen_w + gap
		var color := val_c
		for k in range(RESIST_THRESHOLDS.size()):
			if rate >= RESIST_THRESHOLDS[k]:
				if RESIST_COLORS[k] >= 0:
					color = XUI.text_color(RESIST_COLORS[k])
				break
		ops.append(_t("%d%%" % int(XPower.js_round(rate * 100)), x, y, resist_w, "center", color))
		y += LH
	var wy := LH * (HEADER_LINES + 1)
	for i in range(1, wtypes.size()):
		var wb := float(cache.get("SkETypeHarmRi", {}).get(i, 0.0)) * 100.0
		var held := XBattleLogic.wtype_equipped(a, i)
		if tq and is_zero_approx(wb) and not held:
			continue
		var x := left + name_w + passive_w + pen_w + resist_w + gap * 4 + 170
		ops.append(_t(str(wtypes[i]) if str(wtypes[i]) != "" else "武器类型%d" % i, x, wy, wt_w, "center", XUI.SYSTEM))
		x += wt_w + gap
		var wtext := _num(wb) + "%"
		if WTYPE_HOLD_V041:
			wtext += " 生效" if held else " 未持有"
		ops.append(_t(wtext, x, wy, wbonus_w, "center"))
		wy += LH
	var qy := LH * (HEADER_LINES + 1)
	for row in global_bonuses(a):
		ops.append(_t(row[0], col7, qy, 100, "center", XUI.SYSTEM))
		# T501 R2 小A 核 P3-4：「伤害压制 50%」比数字长，放不下时放宽这一格，不压窄字；只动启封档这两行，其余（含西游档）照原版宽度
		var gaze := str(row[0]) == XTianqiBase.GAZE_NAME
		var wide := gaze or (str(row[0]) in ["全队掉率", "全队掉宝率"] and _show_tq(XState.current))
		var vw := maxf(80.0, _tw(str(row[1])) + PAD) if wide else 80.0
		# T830-C5：放宽的格左沿不动、往右伸，不压到左边的名字；关开关＝照旧以原中线往两边溢出
		var vx := col8 if wide and STATUS_SHOW_TQ and XTianqiDrop.REDESIGN_V10 else col8 + 40.0 - vw / 2.0
		ops.append(_t(row[1], vx, qy, vw, "center", _element_color(_element_index(row[1]))))
		qy += LH
	var heal_n := XTianqiCombat.flat_heal_total(a, XState.current)
	if heal_n > 0.0:  # T1034：几件加起来的合计
		var heal_note := "每次主动治疗 +%s" % _num(heal_n)
		ops.append(_t(heal_note, col7, qy, _tw(heal_note) + PAD, "left", XUI.SYSTEM))
		qy += LH
	var crit_cap := XTianqiLedger.split_cap_line("equip", "crit_pct") if tq and XTianqiLedger.split_caps_on() else -1.0
	if crit_cap >= 0.0:  # T1032：每件卡上都写 +20%，多件同穿不叠过上限，只在这里说一次
		var note := "装备固有爆伤合计上限 +%s%%" % _num(crit_cap * 100.0)
		ops.append(_t(note, col7, qy, _tw(note) + PAD, "left", XUI.SYSTEM))
	return ops


## installDamageElementRuntime：页上画到元素名时用元素色（物理及以后；不是元素名用系统色/原色由调用方给）
static func _element_color(e: int) -> Color:
	if e > 0 and e < XHelpCard.ELEMENT_COLORS.size():
		return Color(XHelpCard.ELEMENT_COLORS[e])
	return XUI.TEXT


static func _element_index(s: String) -> int:
	return XDB.system().elements.find(s)


## Math.round(x × 10000) / 100 + "%"
static func _pct2(v: float) -> String:
	return _num(XPower.js_round(v * 10000) / 100.0) + "%"


## 其他加成 13 项 [名, 值]（dsPassiveSkill refreshPassiveCache 的字段＋JAH 的写法）
static func global_bonuses(a: XActor) -> Array:
	var cache := a.passive_cache()
	var again_action := 0.0
	var again_atk := 0.0
	for t in a.all_traits():
		if int(t.code) == 34:
			again_atk += float(t.value)
		elif int(t.code) == 61:
			again_action += float(t.value)
	var consume := {"All": 0, "Zj": 0, "Mf": 0}
	var again_use := {"All": 0, "Zj": 0, "Mf": 0}
	var element := 0
	for o in a.equip_list() + a.skills() + a.states():
		var note := str(o.get("note", ""))
		for m in RegEx.create_from_string("<passiveAPLUS:\\s*([^>]*)>").search_all(note):
			again_action += m.get_string(1).replace("%", "").strip_edges().to_float() / 100.0
		for m in RegEx.create_from_string("<(ConsumeReduce|AgainUse)(All|Zj|Mf):\\s*([^>]*)>").search_all(note):
			var pool := consume if m.get_string(1) == "ConsumeReduce" else again_use
			pool[m.get_string(2)] += m.get_string(3).strip_edges().to_int()
		var de := RegEx.create_from_string("<DamageElements:\\s*(\\d+)>").search(note)
		if de:
			element = int(de.get_string(1))
	if XTianqiSkills.cards_on():
		element = int(cache.get("damageElement", 0))  # T1018：和结算读同一个（学了转换书以书为准）
	var dvup: Dictionary = cache.get("skillTypeDvup", {})
	var pct := func(v: float) -> String: return "%d%%" % int(XPower.js_round(v * 100))
	var gaze := XTianqiBase.gaze_row()  # 「天启注视」启封已去掉（T996，K＝1 时返回空、没有这一行）；只在把 base_damage 调回 K＜1 时写「伤害压制 N%」
	if XTianqi.active(XState.current):
		var tq_rows := ([] if gaze.is_empty() else [gaze]) + [
			["爆伤加成", pct.call(float(cache.get("critHarmRi", 0.0)) - XTianqiLedger.panel_crit_cut(a, cache))],
			["伤害加成", pct.call(float(cache.get("globalHarmRi", 0.0)))],
			["全队掉宝率", drop_rate_text()],
		]
		if not is_zero_approx(again_action):
			tq_rows.append(["再次行动", pct.call(again_action)])
		tq_rows.append(["攻击速度", XTianqiAttackLine.speed_text(a)])
		tq_rows.append(["战技消耗", "%d%%" % maxi(1, 100 - (consume.All + consume.Zj))])
		for kind in ["zhan", "mo"]:
			var echo := XTianqiEcho.chance(a, kind)
			if echo > 0.0:
				tq_rows.append([XTianqiEcho.name_of(kind), "%d%%" % roundi(echo)])
		tq_rows.append(["魔法类消耗", "%d%%" % maxi(1, 100 - (consume.All + consume.Mf))])
		if element > 0 and element < XDB.system().elements.size():
			tq_rows.append(["元素转换", str(XDB.system().elements[element])])
		return tq_rows
	return ([gaze] if not gaze.is_empty() else []) + [["爆伤加成", pct.call(float(cache.get("critHarmRi", 0.0)))],
		["伤害加成", pct.call(float(cache.get("globalHarmRi", 0.0)))],
		["全队掉率", drop_rate_text()],
		["再次行动", pct.call(again_action)],
		["攻击次数", _num(again_atk + 1)],
		["1-30技能", pct.call(float(dvup.get("A", 0.0)))],
		["40级技能", pct.call(float(dvup.get("B", 0.0)))],
		["45级技能", pct.call(float(dvup.get("C", 0.0)))],
		["战技消耗", "%d%%" % maxi(1, 100 - (consume.All + consume.Zj))],
		["战技连击", "%d%%" % (again_use.All + again_use.Zj)],
		["魔法消耗", "%d%%" % maxi(1, 100 - (consume.All + consume.Mf))],
		["魔法连击", "%d%%" % (again_use.All + again_use.Mf)],
		["元素转换", str(XDB.system().elements[element]) if element > 0 and element < XDB.system().elements.size() else "无"]]


## 「全队掉率」是不是按启封的倍率与封顶写
static func _show_tq(s) -> bool:
	return STATUS_SHOW_TQ and XTianqiDrop.REDESIGN_V10 and XTianqiDrop.bonus_on(s)


## calcDropBonus：(1＋套装加成) × 套装倍率 × 出战成员每个 passiveIRUP 依次 ×(1＋v%)
## 启封档（STATUS_SHOW_TQ）：递减后的有效倍率／封顶，和实际掉落同一个数；到顶后标「满」
static func drop_rate_text() -> String:
	var s := XState.current
	if _show_tq(s):
		return XTianqiDrop.party_mult_text(s)
	var gt := XEquipSuits.reward(s.members(), 1, 2)
	var ds := 1.0
	for m in s.battle_members():
		for v in m.passive_values("passiveIRUP"):
			ds += XActor._num(v) * 0.01 * ds
	return "%d%%" % int(XPower.js_round(gt * ds * 100))


# ---- 第 3 页：掌握 ----
static func _mastery_ops(a: XActor, window_h: float) -> Array:
	var ops := []
	var avail := 1252.0
	var name_w := maxf(_tw("武器"), _tw("防具")) + PAD
	var value_w := 120.0
	var even := (avail - (name_w + value_w) * 2) / 4.0
	var header := "角色可使用"
	var hw := _tw(header)
	var y := LH * HEADER_LINES
	ops.append(_t(header, (avail - hw) / 2, y, hw))
	y += LH * 2
	var weapons := []
	var armors := []
	var sys := XDB.system()
	for t in XTianqiSkills.mastery_traits(a, a.class_data().get("traits", [])):
		if int(t.code) == 51:
			weapons.append(str(sys.weaponTypes[int(t.dataId)]))
		elif int(t.code) == 52:
			armors.append(str(sys.armorTypes[int(t.dataId)]))
	var x := even
	ops += _section("武器", weapons, x, y, name_w, value_w, window_h)
	x += name_w + value_w + 1.3 * even
	ops += _section("防具", armors, x, y, name_w, value_w, window_h)
	return ops


## drawSection：标题系统色；各项 mpGaugeColor2 右对齐，y＋40 超过窗口高时换到下一列（右移名宽）
static func _section(title: String, types: Array, x: float, y: float, name_w: float, value_w: float, window_h: float) -> Array:
	var ops := [_t(title, x, y, name_w, "left", XUI.SYSTEM)]
	var top := y
	for t in types:
		if y + 40 > window_h:
			y = top
			x += name_w
		ops.append(_t(t, x + name_w - 30, y, value_w, "right", XUI.MP_COST))
		y += LH
	return ops


# ---- 第 4／5 页：修行、修行·详细（JAH_Window_Status_Zhenqi／ZhenqiDetail 共用 drawPanelRows） ----
static func _guide_ops(a: XActor, rows = null) -> Array:
	var ops := []
	var pad := 6.0
	var w := 1252.0
	var y := LH * HEADER_LINES
	var re := RegEx.create_from_string("\\\\C\\[(\\d+)\\]")
	for r in (XGuide.page_rows(XState.current, a) if rows == null else rows):
		match str(r.type):
			"head":
				ops.append(_t("【" + str(r.text) + "】", pad, y, w - pad * 2, "left", XUI.SYSTEM))
			"text":
				# drawTextEx：\C[n] 换色，其余文字接着往右画
				var x := pad
				var color := XUI.TEXT
				var raw := str(r.text)
				var at := 0
				for m in re.search_all(raw):
					var seg := raw.substr(at, m.get_start() - at)
					if seg != "":
						ops.append(_t(seg, x, y, _tw(seg) + 1, "left", color))
						x += _tw(seg)
					color = XUI.text_color(int(m.get_string(1)))
					at = m.get_end()
				var rest := raw.substr(at)
				if rest != "":
					ops.append(_t(rest, x, y, _tw(rest) + 1, "left", color))
			"cols":
				var x := pad
				for j in range(r.cells.size()):
					var color := XUI.TEXT
					if r.system:
						color = XUI.SYSTEM
					elif j != 0 and r.warn and j == 3:
						color = XUI.text_color(2)
					ops.append(_t(str(r.cells[j]), x, y, GUIDE_COLS[j] - pad, "left" if j == 0 else "right", color))
					x += GUIDE_COLS[j]
		y += LH
	return ops


# ---- 操作 ----
func _unhandled_input(event: InputEvent) -> void:
	if power_panel != null and is_instance_valid(power_panel):
		return
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		XKeyMap.handled(self)
		var d := -1 if event.is_action("ui_left") else 1
		var n := page_names().size()
		# 按下时循环，按住连发不越过两端（Window_Selectable.cursorLeft/Right 的 wrap）
		var next := page + d
		if event.is_echo():
			next = clampi(next, 0, n - 1)
		set_page(posmod(next, n))
	elif event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_down", true):
		XKeyMap.handled(self)
		_scroll(-1 if event.is_action("ui_up") else 1)
	elif event.is_action_pressed("ui_cancel"):
		XKeyMap.handled(self)
		cancel()
	else:
		super._unhandled_input(event)


## 页签窗 processCancel：播取消音后 popScene（键盘取消与右键同一条路）
func cancel() -> void:
	XSound.system(2)
	closed.emit()


## 点选页签（Window_Selectable 触摸选中）
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		# TouchInput.isCancelled：页签窗是唯一的活动窗口，右键与取消键一样返回；战力面板开着时由面板处理
		if power_panel == null or not is_instance_valid(power_panel):
			accept_event()
			cancel()
	elif skin != null:
		return   # 新布局点页签、滚轮由 XSkinStatusPage 接
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = event.position - SELECT_RECT.position - Vector2(PAD, PAD)
		if p.y >= 0 and p.y < LH and p.x >= 0:
			var i := int(p.x / item_step())
			if i < page_names().size() and p.x - i * item_step() < item_w():
				accept_event()
				set_page(i)
