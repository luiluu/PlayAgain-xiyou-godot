class_name XSkinBattleSkillList
extends XBattleList
## 【cc·天启篇·未经审查】新界面 2A：战斗里的战技／物品列表（样稿 battle：黑面板、标题＋右上现有 MP／TP、
## 每行图标＋名字＋右对齐消耗，能用是常态不写；用不了才在消耗左边写原因（橙）并变暗；底下说明栏写「目标 · 用完剩多少」）。
## 选中、确定、上下循环、翻页、滚轮、点选、右键都继承 XBattleList，XBattleScene 用法不变（rows／top／index 意思相同）。
## 摆放：列表右边贴在行动者左边 37（样稿 452～782 对角色 819），上下以角色为中心、收在画面里。
## 行：{text, icon, enabled, reason, skin_costs: [{text, color, icon}], target, left}（XSkinBattle.decorate 补）

const W := 330.0
const ROW_H := float(XUiSkin.ROW_H_SKILL)   # 44
const VISIBLE := 8                         # 一屏最多 8 行（样稿 8 招）
const HEAD_H := 40.0
const FOOT_H := 58.0   # T096：两行（一句话说明＋目标 · 用完剩多少），原 52 一行
const PAD_X := 8.0
## 列表右边离角色多远（样稿 819−782）
static var GAP_TO_ACTOR := 37.0
## 躲开左下行动顺序条（cc/ui-skin-p1fix，O-484，小A审 v0.7 P1-3：8 行满屏时说明栏被第 7、8 颗圆头像盖住）：
## true（默认）＝列表和行动条横向有重叠时，底边收到条顶上方 OTB_GAP；false＝照旧只收在画面里（可回退）。
static var AVOID_OTB := true
const OTB_GAP := 4.0
## T371：列表窗口压在敌人名牌／血条（XBattleScene._make_enemy_gauge，z 5）之上，名牌不再盖住说明栏第一行（行动条、消息窗 z 8、说明卡 z 10 仍在它上面）：
## true（默认）＝列表 z 6；false＝照旧 z 0（可回退）。
static var ABOVE_GAUGES := true
const GAUGE_Z := 6
## T821 复核补项：烟底之下垫一层柔边深炭实底，压在首领信息区（名字／血量／胶囊／弱抗行）上方时不透出底字，同时保留无框烟底柔和边缘；false＝退回原半透明烟底
static var OPAQUE_BACK := true

var title := ""
var header := ""
var bar: XSkinSelectBar
var back: Control
## T024 选中放大：选中行的图标、名字放大（行高、消耗列不变）
var sel_scale: XSkinSelScale


static func create_list(parent: Control, list: Array, list_title: String, header_text := "") -> XSkinBattleSkillList:
	var w := XSkinBattleSkillList.new()
	if ABOVE_GAUGES:
		w.z_index = GAUGE_Z
	w.entries = list
	w.align = "left"
	w.title = list_title
	w.header = header_text
	w.rows = clampi(list.size(), 1, VISIBLE)
	w.padding = 0.0
	w.canvas.visible = false
	w.size = Vector2(W, HEAD_H + w.rows * ROW_H + FOOT_H + 8.0)
	# 面板和选中条都画在字的后面：面板先、选中条后
	w.back = Control.new()
	w.back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.back.show_behind_parent = true
	w.back.size = w.size
	w.back.draw.connect(w._draw_back)
	w.add_child(w.back, false, Node.INTERNAL_MODE_FRONT)
	w.bar = XSkinSelectBar.new()
	w.bar.show_behind_parent = true
	w.add_child(w.bar, false, Node.INTERNAL_MODE_FRONT)
	w.sel_scale = XSkinSelScale.attach(w)
	parent.add_child(w)
	w.select(0)
	XSkinBattleMotion.list_in(w)   # T096：从环那边（右边中点）由小展开
	return w


func _draw_back() -> void:
	var r := Rect2(Vector2.ZERO, back.size)
	if OPAQUE_BACK and r.size.x > 12.0 and r.size.y > 12.0:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.055, 0.052, 0.056, 0.99)
		sb.set_corner_radius_all(12)
		sb.shadow_color = Color(0.04, 0.038, 0.042, 0.78)
		sb.shadow_size = 5
		sb.anti_aliasing = true
		back.draw_style_box(sb, r.grow(-4.0))
	XUiSkin.draw_panel(back.get_canvas_item(), r)


## 第 i 行在本节点里的矩形
func row_local(i: int) -> Rect2:
	return Rect2(PAD_X, HEAD_H + (i - top) * ROW_H, size.x - PAD_X * 2, ROW_H)


## 选中行在父节点里的矩形（说明卡贴它）
func row_rect(i := -1) -> Rect2:
	if i < 0:
		i = index
	var r := row_local(i)
	r.position += position
	return r


## 说明栏第一行：一句话说明（T096）
func desc_line(i := -1) -> String:
	if i < 0:
		i = index
	if i < 0 or i >= entries.size():
		return ""
	return str(entries[i].get("desc", ""))


## 「详情」小胶囊（标题右边；点了展开／收起旧说明卡，同键盘、手柄 Y）
func detail_rect() -> Rect2:
	var f := XUiSkin.font("title")
	var x := 16.0 + f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 10.0
	return Rect2(x, 9, 50, 26)


func toggle_detail() -> void:
	XSkinBattle.help_open = not XSkinBattle.help_open
	XSound.system(0)
	queue_redraw()
	if index >= 0:
		index_changed.emit(index)   # 战斗画面据此重摆说明卡（同换行）


## 说明栏第二行：目标、用完剩多少（用不了时只写原因）
func foot_text(i := -1) -> String:
	if i < 0:
		i = index
	if i < 0 or i >= entries.size():
		return ""
	var e: Dictionary = entries[i]
	if not bool(e.get("enabled", true)):
		return str(e.get("reason", ""))
	var parts := []
	for k in ["target", "left"]:
		if str(e.get(k, "")) != "":
			parts.append(str(e[k]))
	return " · ".join(parts)


## XBattleScene._place_near_actor 转来
func place_for_actor(feet: Vector2, box: Vector2) -> void:
	var x := feet.x - GAP_TO_ACTOR - size.x
	var y := feet.y - 32.0 - size.y / 2.0
	x = clampf(x, 8.0, maxf(8.0, box.x - size.x - 8.0))
	y = clampf(y, 8.0, maxf(8.0, box.y - size.y - 8.0))
	if AVOID_OTB and XSkinBattle.on():
		var otb := XSkinOTBBar.occupied_rect()
		if Rect2(x, y, size.x, size.y).intersects(otb):
			y = maxf(8.0, otb.position.y - OTB_GAP - size.y)
	position = Vector2(x, y)


## T208：最多 max_h 高——行数减到装得下（至少 1 行，多出的照常滚动），面板、选中行跟着改；返回有没有减
func fit_rows(max_h: float) -> bool:
	var want := clampi(floori((max_h - HEAD_H - FOOT_H - 8.0) / ROW_H), 1, rows)
	if want >= rows:
		return false
	set_rows(want)
	return true


## 行数改成 n（fit_rows 缩行、T215 回退摆法时恢复原行数共用）
func set_rows(n: int) -> void:
	if n == rows:
		return
	rows = n
	size = Vector2(W, HEAD_H + rows * ROW_H + FOOT_H + 8.0)
	if back != null:
		back.size = size
	pivot_offset = Vector2(size.x, size.y / 2.0) if pivot_offset != Vector2.ZERO else pivot_offset
	top = clampi(top, 0, maxi(0, entries.size() - rows))
	select(index)


func refresh() -> void:
	if bar != null and index >= 0 and index < entries.size():
		bar.visible = true
		bar.move_to(row_local(index), not is_inside_tree())
	elif bar != null:
		bar.visible = false
	queue_redraw()


func _paint(_c: XMVCanvas) -> void:
	pass


## 收口批（TOUCH_V2，小A核 P2-2）：按下不立刻选中／确定，上下拖过 SLOP 按行滚；松手没拖过才照旧当一次点（同 XBattleList）
var _drag := XSkinDrag.new()
var _press_event: InputEventMouseButton
## T339 D3：按下 0ms 反馈——按着的行画预按轻底、按着的「详情」胶囊微缩压暗；松手或拖起来就清
var _press_row := -1
var _press_chip := false


func _unhandled_input(event: InputEvent) -> void:
	if (_press_row >= 0 or _press_chip) and event is InputEventMouseButton and not (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_press_row = -1
		_press_chip = false
		queue_redraw()
	if active and is_visible_in_tree() and XSkinBattle.HELP_COLLAPSE:   # T096：详情（键盘 Y、手柄 Y、点「详情」）
		var hit_chip := event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and detail_rect().has_point((event as InputEventMouseButton).position - position)
		var key := event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_Y
		var pad := event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_Y
		if hit_chip and XUiSkin.detail_on():
			_press_chip = true
			queue_redraw()
		if hit_chip or key or pad:
			toggle_detail()
			XKeyMap.handled(self)
			return
	if XUiSkin.TOUCH_V2 and active and is_visible_in_tree():
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				if _hit(mb.position) < 0:
					super._unhandled_input(event)
					return
				_press_event = mb.duplicate() as InputEventMouseButton
				_drag.press(mb.position, float(top) * ROW_H)
				if XUiSkin.detail_on():
					_press_row = _hit(mb.position)
					queue_redraw()
				XKeyMap.handled(self)
				return
			if _drag.active():
				var tap := _drag.release()
				XKeyMap.handled(self)
				if tap and _press_event != null and _hit(mb.position) == _hit(_press_event.position):
					super._unhandled_input(_press_event)
				_press_event = null
				return
		elif event is InputEventMouseMotion and _drag.active():
			var to := _drag.motion((event as InputEventMouseMotion).position, XSkinDrag.is_touch_event(event))
			if not is_nan(to):
				if _press_row >= 0:
					_press_row = -1   # 拖起来了：预按立刻撤销
					queue_redraw()
				var want := clampi(roundi(to / ROW_H), 0, maxi(entries.size() - rows, 0))
				if want != top:
					_scroll(want - top)
				XKeyMap.handled(self)
			return
	super._unhandled_input(event)


func _hit(p: Vector2) -> int:
	var local := p - position
	if local.x < PAD_X or local.x >= size.x - PAD_X or local.y < HEAD_H or local.y >= HEAD_H + rows * ROW_H:
		return -1
	var i := top + floori((local.y - HEAD_H) / ROW_H)
	return i if i < entries.size() else -1


func _draw() -> void:
	var title_font := XUiSkin.font("title")
	var body := XUiSkin.font("body")
	var num := XUiSkin.font("num")
	# 标题＋右上
	XUiSkin.ds(self, title_font, Vector2(16, 28), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, XUiSkin.GOLD)
	if XSkinBattle.HELP_COLLAPSE:   # T096「详情」胶囊：展开时红乙选中色
		var cr := XSkinButton.press_rect(detail_rect(), _press_chip)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(13)
		sb.bg_color = Color(XUiSkin.SEL_FILL, 0.28) if XSkinBattle.help_open else Color(XUiSkin.bg_c(), 0.6)
		sb.border_color = XUiSkin.SEL_LINE if XSkinBattle.help_open else Color(XUiSkin.line_c(), 0.5)
		sb.set_border_width_all(1)
		sb.bg_color = XSkinButton.press_color(sb.bg_color, _press_chip)
		sb.draw(get_canvas_item(), cr)
		var tw := body.get_string_size("详情", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		XUiSkin.ds(self, body, Vector2(cr.position.x + (cr.size.x - tw) / 2.0, cr.position.y + 18), "详情", HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
			Color.WHITE if XSkinBattle.help_open else XUiSkin.GOLD)
	if header != "":
		XUiSkin.ds(self, num, Vector2(16, 28), header, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 32, 16, XUiSkin.TEXT_2)
	# 行
	if entries.is_empty():
		XUiSkin.ds(self, body, Vector2(16, HEAD_H + ROW_H * 0.64), "空", HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_LIST, XUiSkin.TEXT_3)
	if sel_scale != null:
		sel_scale.sel(index if index >= 0 else null)
	for i in range(top, mini(top + rows, entries.size())):
		_draw_row(i, body, num)
	# 滚动条
	if entries.size() > rows:
		var bw := 6.0 if XUiSkin.TOUCH_V2 else 2.0   # 收口批：滚动条手指找得到
		var track := Rect2(size.x - bw - 3.0, HEAD_H + 4, bw, rows * ROW_H - 8)
		var h := maxf(16.0, track.size.y * rows / entries.size())
		var y := track.position.y + (track.size.y - h) * top / maxf(1.0, entries.size() - rows)
		XUiSkin.draw_scrollbar(self, track, y, h, Color(XUiSkin.LINE, 0.18), Color(XUiSkin.LINE, 0.7))
	# 说明栏
	var fy := HEAD_H + rows * ROW_H + 4.0
	XUiSkin.draw_divider(self, 16.0, size.x - 16.0, fy, false, 1.0, 0.3)
	var ft := foot_text()
	var dl := desc_line()
	var en := index >= 0 and index < entries.size() and bool(entries[index].get("enabled", true))
	if dl != "":   # T096：同样稿两行——上行一句话说明（正文色 15），下行目标 · 用完剩（次要色 14；用不了时写原因，橙）
		XUiSkin.ds(self, body, Vector2(16, fy + 22), XSkinOTBBar.fit(body, dl, size.x - 32, 15), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, XUiSkin.TEXT)
		if ft != "":
			XUiSkin.ds(self, body, Vector2(16, fy + 44), XSkinOTBBar.fit(body, ft, size.x - 32, 14), HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
				XUiSkin.TEXT_2 if en else XUiSkin.DOWN)
	elif ft != "":
		draw_multiline_string(body, Vector2(16, fy + 21), ft, HORIZONTAL_ALIGNMENT_LEFT, size.x - 32, 15, 2,
			XUiSkin.text2_c() if en else XUiSkin.down_c())


func _draw_row(i: int, body: Font, num: Font) -> void:
	var e: Dictionary = entries[i]
	var r := row_local(i)
	if i == _press_row and XUiSkin.detail_on():
		draw_rect(r.grow_individual(-2.0, -1.0, -2.0, -1.0), Color(XUiSkin.SEL_FILL.darkened(0.35), XSkinList.PRE_PRESS_ALPHA))
	if XUiSkin.polish_on() and i != index and (i % 2) == 1:
		draw_rect(r.grow_individual(-2.0, -1.0, -2.0, -1.0), Color(0.95, 0.90, 0.82, 0.026))
	var en := bool(e.get("enabled", true))
	var a := 1.0 if en else 0.5
	var cy := r.position.y + r.size.y / 2.0
	var sk := sel_scale.k(i) if sel_scale != null else 1.0
	var tex := XSkinBattle.icon(int(e.get("icon", 0)))
	if tex != null:
		draw_texture_rect(tex, XSkinSelScale.grow(Rect2(r.position.x + 8, cy - 16, 32, 32), sk), false, Color(1, 1, 1, a))
	# 右侧消耗（从右往左）
	var x := r.end.x - 10.0
	for k in range((e.get("skin_costs", []) as Array).size() - 1, -1, -1):
		var c: Dictionary = e.skin_costs[k]
		var t := str(c.get("text", ""))
		var col: Color = c.get("color", XUiSkin.TEXT)
		col.a = a
		var tw := num.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		XUiSkin.ds(self, num, Vector2(x - tw, cy + 8), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
		x -= tw
		var ic := XSkinBattle.icon(int(c.get("icon", 0)))
		if ic != null:
			x -= 26
			draw_texture_rect(ic, Rect2(x, cy - 12, 24, 24), false, Color(1, 1, 1, a))
		x -= 10
	# 用不了的原因（橙、小字）
	var reason := str(e.get("reason", "")) if not en else ""
	if reason != "":
		if XUiSkin.detail_on():
			reason = "不可用"   # T360 F-16：行尾只标「不可用」，真实原因写在说明栏底行（foot_text）；关着照旧写原因
		var rw := body.get_string_size(reason, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX).x
		XUiSkin.ds(self, body, Vector2(x - rw, cy + 5), reason, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX, Color(XUiSkin.DOWN, 0.9))
		x -= rw + 10
	# 名字（放不下就截短）；T893：启封主动技在名字前画类别角标（淡色、形状可辨）
	var nx := r.position.x + 50 + 16.0 * (sk - 1.0)
	var cat_key := str(e.get("cat_key", ""))
	if cat_key != "" and XTianqiSkillCategory.on():
		XTianqiSkillCategory.draw_badge(self, cat_key, Vector2(nx + 5.5, cy), 5.5, a)
		nx += 16.0
	var nfs := XSkinSelScale.fs(XUiSkin.FS_LIST, sk, floori(ROW_H * 0.6))
	var name_col: Color = e.get("color", XUiSkin.TEXT) if e.get("color") is Color else XUiSkin.TEXT
	if i == index:
		name_col = Color.WHITE
	name_col.a = a
	if XUiSkin.FONT_V2:   # 收口批（小A核 P2-3）：大字号时先缩字到 15，还放不下加「…」，不再硬裁
		var pre := str(e.get("prefix", ""))   # T886：「极限·」
		var fit := XSkinList.fit_prefixed(body, pre, str(e.get("text", "")), maxf(20.0, x - nx), nfs, XUiSkin.FS_MIN)
		if pre != "":
			XUiSkin.ds(self, body, Vector2(nx, cy + int(fit[1]) * 0.36), pre, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit[1]), Color(XUiSkin.GOLD, a))
			nx += fit[2]
		XUiSkin.ds(self, body, Vector2(nx, cy + int(fit[1]) * 0.36), str(fit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit[1]), name_col)
	else:
		XUiSkin.ds(self, body, Vector2(nx, cy + 7), str(e.get("prefix", "")) + str(e.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, maxf(20.0, x - nx), XUiSkin.FS_LIST, name_col,
			TextServer.JUSTIFICATION_NONE)
