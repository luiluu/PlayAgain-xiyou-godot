class_name XSkinDropDetail
extends Control
## 【小A·T959】传送页掉落物详情弹窗（不透明实底＋暗幕压背、固定顶栏含醒目掉率、中间嵌入 XSkinCard 复用背包卡片渲染并支持滚轮／手指拖动／键盘／手柄滚动、固定底栏提示与关闭按钮）。

signal closed

const PAD := 22.0
const HEAD_TOP := 18.0
const HEAD_H := 64.0
const FOOT_H_DESK := 50.0
const FOOT_H_TOUCH := 60.0
const SCROLL_STEP := 56.0
const WHEEL_STEP := 72.0
const STICK_SPEED := 520.0
const STICK_DEAD := 0.25
const RATE_MIN_W := 98.0
const RATE_H := 50.0
const SCROLLBAR_GUTTER := 14.0
const PANEL_BG := Color(0.095, 0.088, 0.086, 0.985)
const PANEL_HI := Color(0.145, 0.132, 0.126, 0.985)
const BACKDROP_COL := Color(0.025, 0.022, 0.022, 0.76)

var model: Dictionary = {}
var card: XSkinCard
var _panel := Rect2()
var _body_rect := Rect2()
var _close_rect := Rect2()
var _drag := XSkinDrag.new()
var _close_press := false
var _stick_y := 0.0
var _opened_frame := -1
var _content_h := 0.0


func _init() -> void:
	name = "SkinDropDetail"
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 30
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = XSkinCard.new()
	card.name = "DropDetailCard"
	card.embed = true
	card.fold = false
	card.pad = 0.0
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	resized.connect(_relayout)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_relayout()


## 打开并显示一条掉落记录（XMapTransfer.drops 单项）
func open_for(drop: Dictionary) -> void:
	model = build_model(drop)
	if model.is_empty():
		return
	_opened_frame = Engine.get_process_frames()
	_close_press = false
	_stick_y = 0.0
	_drag.release()
	card.scroll = 0.0
	card.close_state_popup()
	card.setup(model.card_data)
	visible = true
	_relayout()
	queue_redraw()


func close() -> void:
	if not visible:
		return
	card.close_state_popup()
	_drag.release()
	_close_press = false
	_stick_y = 0.0
	visible = false


func is_open() -> bool:
	return visible


func has_scroll() -> bool:
	return card != null and card.max_scroll() > 0.5


func scroll_by(dy: float) -> void:
	if card == null or not visible:
		return
	var before := card.scroll
	card.scroll_by(dy)
	if not is_equal_approx(before, card.scroll):
		queue_redraw()


func panel_rect() -> Rect2:
	return _panel


func body_rect() -> Rect2:
	return _body_rect


func close_rect() -> Rect2:
	return _close_rect


func _process(delta: float) -> void:
	if not visible or absf(_stick_y) < STICK_DEAD:
		return
	if card != null and card.open_state_id() > 0:
		return
	var mag := (absf(_stick_y) - STICK_DEAD) / (1.0 - STICK_DEAD)
	scroll_by(signf(_stick_y) * mag * STICK_SPEED * delta)


## 键盘／手柄输入（页面 _unhandled_input 在 mode == "detail" 时优先转入；用掉返回 true）
func handle_input(event: InputEvent) -> bool:
	if not visible:
		return false
	if card != null and card.open_state_id() > 0:
		return true
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis == JOY_AXIS_RIGHT_Y:
			_stick_y = jm.axis_value if absf(jm.axis_value) >= STICK_DEAD else 0.0
			return absf(jm.axis_value) >= STICK_DEAD
		return false
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		if not event.is_echo() and Engine.get_process_frames() > _opened_frame:
			closed.emit()
		return true
	if event.is_action_pressed("ui_up", true):
		scroll_by(-SCROLL_STEP)
		return true
	if event.is_action_pressed("ui_down", true):
		scroll_by(SCROLL_STEP)
		return true
	var key := event as InputEventKey
	var pressed_key := key != null and key.pressed
	if event.is_action_pressed("ui_page_up", true) or (pressed_key and key.physical_keycode == KEY_Q):
		scroll_by(-maxf(SCROLL_STEP * 2.0, _body_rect.size.y * 0.8))
		return true
	if event.is_action_pressed("ui_page_down", true) or (pressed_key and key.physical_keycode == KEY_E):
		scroll_by(maxf(SCROLL_STEP * 2.0, _body_rect.size.y * 0.8))
		return true
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		return true
	return false


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	if card != null and card.open_state_id() > 0:
		accept_event()
		return
	if event is InputEventMouseMotion:
		if _drag.active():
			var to := _drag.motion((event as InputEventMouseMotion).position, XSkinDrag.is_touch_event(event))
			if not is_nan(to):
				scroll_by(to - card.scroll)
			accept_event()
		return
	var mb := event as InputEventMouseButton
	if mb == null:
		return
	accept_event()
	if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		closed.emit()
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
		scroll_by(-WHEEL_STEP * (mb.factor if mb.factor > 0.0 else 1.0))
		return
	if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
		scroll_by(WHEEL_STEP * (mb.factor if mb.factor > 0.0 else 1.0))
		return
	if mb.button_index != MOUSE_BUTTON_LEFT:
		return
	if mb.pressed:
		_close_press = _close_rect.has_point(mb.position)
		if _close_press:
			queue_redraw()
			return
		if not _panel.has_point(mb.position):
			if Engine.get_process_frames() > _opened_frame:
				closed.emit()
			return
		if _body_rect.has_point(mb.position):
			_drag.press(mb.position, card.scroll)
		return
	# 松手
	if _close_press:
		_close_press = false
		queue_redraw()
		if _close_rect.has_point(mb.position):
			closed.emit()
		return
	if _drag.active():
		var was_tap := _drag.release()
		if was_tap and _body_rect.has_point(mb.position):
			if card.try_tap_at(mb.position - card.position):
				_relayout()
				queue_redraw()


# ---- 布局 ----

func _is_touch_ui() -> bool:
	return XSkinKeyHints.touch_mode() or XPlatform.is_touch()


func _relayout() -> void:
	var vp := get_viewport()
	var vs := size
	if vs.x < 100.0 or vs.y < 100.0:
		vs = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var touch := _is_touch_ui()
	var foot_h := FOOT_H_TOUCH if touch else FOOT_H_DESK
	var head_block := HEAD_TOP + HEAD_H + 14.0
	var max_w := minf(680.0 if touch else 640.0, vs.x - 32.0)
	var pw := maxf(minf(460.0, vs.x - 24.0), max_w)
	var inner_w := maxf(240.0, pw - PAD * 2.0)
	var max_h := maxf(220.0, vs.y - (44.0 if touch else 64.0))
	var avail_body := maxf(60.0, max_h - head_block - foot_h - 14.0)
	var raw_h := 0.0
	var has_body := not model.is_empty() and _has_card_body(model.card_data)
	if has_body and card != null:
		raw_h = card.natural_height(inner_w)
		if raw_h > avail_body + 0.5:
			# 需要滚动条时右侧让出轨道宽，重算精确内容高
			raw_h = card.natural_height(maxf(200.0, inner_w - SCROLLBAR_GUTTER))
	_content_h = raw_h
	var need_scroll := raw_h > avail_body + 0.5
	var body_h := avail_body if need_scroll else (maxf(36.0, raw_h + 6.0) if has_body else 12.0)
	var ph := clampf(head_block + body_h + foot_h + 14.0, minf(210.0, max_h), max_h)
	_panel = Rect2(roundf((vs.x - pw) / 2.0), roundf((vs.y - ph) / 2.0), roundf(pw), roundf(ph))
	var card_w := inner_w - (SCROLLBAR_GUTTER if need_scroll else 0.0)
	_body_rect = Rect2(_panel.position.x + PAD, _panel.position.y + head_block, inner_w, maxf(10.0, ph - head_block - foot_h - 10.0))
	if card != null:
		card.visible = has_body
		card.position = _body_rect.position
		card.size = Vector2(card_w, _body_rect.size.y)
		if has_body:
			card.refresh_embed()
	var btn_w := 108.0 if touch else 84.0
	var btn_h := 44.0 if touch else 34.0
	var foot_top := _panel.end.y - foot_h
	_close_rect = Rect2(_panel.end.x - PAD - btn_w, roundf(foot_top + (foot_h - btn_h) / 2.0), btn_w, btn_h)
	queue_redraw()


static func _has_card_body(cd: Dictionary) -> bool:
	if not (cd.get("category_tag", {}) as Dictionary).is_empty():
		return true
	if str(cd.get("desc", "")).strip_edges() != "":
		return true
	return not (cd.get("sections", []) as Array).is_empty()


# ---- 绘制 ----

func _draw() -> void:
	if not visible or model.is_empty():
		return
	var ci := get_canvas_item()
	# 1. 全屏暗幕，彻底压暗底层掉落列表
	draw_rect(Rect2(Vector2.ZERO, size), BACKDROP_COL)
	# 2. 不透明实底面板 + 柔投影 + 品质色细边框
	var sh := StyleBoxFlat.new()
	sh.draw_center = false
	sh.shadow_color = Color(0, 0, 0, 0.68)
	sh.shadow_size = 18
	sh.shadow_offset = Vector2(0, 10)
	sh.set_corner_radius_all(XUiSkin.RADIUS + 2)
	sh.draw(ci, _panel)
	var bg := StyleBoxFlat.new()
	bg.bg_color = PANEL_BG
	bg.border_color = model.get("border_color", Color(XUiSkin.LINE, 0.48))
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(XUiSkin.RADIUS + 2)
	bg.draw(ci, _panel)
	# 顶部微暖底色带（增加顶栏与正文的层次感）
	var top_band := StyleBoxFlat.new()
	top_band.bg_color = PANEL_HI
	top_band.corner_radius_top_left = XUiSkin.RADIUS + 2
	top_band.corner_radius_top_right = XUiSkin.RADIUS + 2
	top_band.draw(ci, Rect2(_panel.position.x + 1.0, _panel.position.y + 1.0, _panel.size.x - 2.0, HEAD_TOP + HEAD_H + 8.0))
	# 3. 固定顶栏：左图标 + 名字 + 分色标签行（品质 · 类型 · 需求等级）；右独立掉率徽章
	_draw_header(ci)
	# 4. 滚动条与底部渐隐提示
	if has_scroll():
		var sw := 8.0 if _is_touch_ui() else 5.0
		var track := Rect2(_body_rect.end.x - sw, _body_rect.position.y + 2.0, sw, maxf(24.0, _body_rect.size.y - 4.0))
		var total_h := _body_rect.size.y + card.max_scroll()
		var th := clampf(track.size.y * _body_rect.size.y / maxf(total_h, 1.0), 22.0, track.size.y)
		var ty := track.position.y + (track.size.y - th) * (card.scroll / maxf(card.max_scroll(), 1.0))
		XUiSkin.draw_scrollbar(self, track, ty, th)
		if card.scroll < card.max_scroll() - 2.0:
			var fh := 22.0
			var fy := _body_rect.end.y - fh
			var fw := _body_rect.size.x - SCROLLBAR_GUTTER
			var cols := PackedColorArray([Color(PANEL_BG, 0.0), Color(PANEL_BG, 0.0), Color(PANEL_BG, 0.85), Color(PANEL_BG, 0.85)])
			draw_polygon(PackedVector2Array([Vector2(_body_rect.position.x, fy), Vector2(_body_rect.position.x + fw, fy), Vector2(_body_rect.position.x + fw, _body_rect.end.y), Vector2(_body_rect.position.x, _body_rect.end.y)]), cols)
	# 5. 固定底栏：分隔线 + 操作提示 + 关闭按钮
	_draw_footer(ci)


func _draw_header(ci: RID) -> void:
	var head := XUiSkin.font("title")
	var body := XUiSkin.font("body")
	var num := XUiSkin.font("num")
	var x0 := _panel.position.x + PAD
	var y0 := _panel.position.y + HEAD_TOP
	# 右侧独立掉率块
	var rate_str := str(model.get("rate_text", ""))
	var rate_num_fs := 20
	var rate_lbl_fs := 12
	var nw := num.get_string_size(rate_str, HORIZONTAL_ALIGNMENT_LEFT, -1, rate_num_fs).x
	var rw := maxf(RATE_MIN_W, ceilf(nw + 24.0))
	var rate_rect := Rect2(_panel.end.x - PAD - rw, y0 + 2.0, rw, RATE_H)
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = Color(0.165, 0.125, 0.072, 0.96)
	rsb.border_color = Color(XUiSkin.GOLD, 0.62)
	rsb.set_border_width_all(1)
	rsb.set_corner_radius_all(8)
	rsb.draw(ci, rate_rect)
	var rlw := body.get_string_size("掉率", HORIZONTAL_ALIGNMENT_LEFT, -1, rate_lbl_fs).x
	XUiSkin.ds(self, body, Vector2(rate_rect.position.x + (rw - rlw) / 2.0, rate_rect.position.y + 15.0), "掉率", HORIZONTAL_ALIGNMENT_LEFT, -1, rate_lbl_fs, XUiSkin.GOLD)
	XUiSkin.ds(self, num, Vector2(rate_rect.position.x + (rw - nw) / 2.0, rate_rect.position.y + 40.0), rate_str, HORIZONTAL_ALIGNMENT_LEFT, -1, rate_num_fs, XUiSkin.GOLD_LIGHT)
	# 左侧图标
	var tx := x0
	var ic: Texture2D = model.get("icon")
	if ic != null:
		var ir := Rect2(tx, y0 + 4.0, 48.0, 48.0)
		draw_texture_rect(ic, ir, false)
		var ov: Texture2D = model.get("icon_overlay")
		if ov != null:
			draw_texture_rect(ov, ir, false)
		tx += 60.0
	var left_w := maxf(120.0, rate_rect.position.x - 14.0 - tx)
	# 名字（品质色）
	var title_txt := str(model.get("title", ""))
	var tfit := XSkinList.fit_text(head, title_txt, left_w, XUiSkin.FS_CARD, 18)
	XUiSkin.ds(self, head, Vector2(tx, y0 + 25.0), str(tfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(tfit[1]), model.get("title_color", XUiSkin.TEXT))
	# 标签行（品质用品质色 · 类型 · 需求等级）
	var tags: Array = model.get("tag_spans", [])
	if not tags.is_empty():
		var full_plain := ""
		for sp in tags:
			full_plain += str(sp[0])
		var tfs := XUiSkin.FS_AUX
		while tfs > 12 and body.get_string_size(full_plain, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x > left_w:
			tfs -= 1
		var cx := tx
		var by := y0 + 50.0
		for sp in tags:
			var seg := str(sp[0])
			var seg_w := body.get_string_size(seg, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs).x
			if cx + seg_w > tx + left_w + 1.0:
				var rem := maxf(0.0, tx + left_w - cx)
				if rem >= float(tfs):
					var sfit := XSkinList.fit_text(body, seg, rem, tfs, tfs)
					XUiSkin.ds(self, body, Vector2(cx, by), str(sfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, sp[1])
				break
			XUiSkin.ds(self, body, Vector2(cx, by), seg, HORIZONTAL_ALIGNMENT_LEFT, -1, tfs, sp[1])
			cx += seg_w
	# 顶栏底部分隔线
	XUiSkin.draw_divider(self, x0, _panel.end.x - PAD, _panel.position.y + HEAD_TOP + HEAD_H + 8.0, true, 0.9)


func _draw_footer(ci: RID) -> void:
	var touch := _is_touch_ui()
	var foot_h := FOOT_H_TOUCH if touch else FOOT_H_DESK
	var foot_top := _panel.end.y - foot_h
	var x0 := _panel.position.x + PAD
	var x1 := _panel.end.x - PAD
	XUiSkin.draw_divider(self, x0, x1, foot_top, false, 0.85)
	var body := XUiSkin.font("body")
	var mid_y := foot_top + foot_h / 2.0
	var hint_max_w := maxf(80.0, _close_rect.position.x - 12.0 - x0)
	if touch:
		if has_scroll():
			var ht := "上下滑动查看更多"
			var hfit := XSkinList.fit_text(body, ht, hint_max_w, 15, 13)
			XUiSkin.ds(self, body, Vector2(x0, mid_y + int(hfit[1]) * 0.36), str(hfit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(hfit[1]), XUiSkin.TEXT_2)
	else:
		var ht2 := "↑↓ / 滚轮 滚动　·　确定 / 取消 返回" if has_scroll() else "确定 / 取消 返回"
		var hfit2 := XSkinList.fit_text(body, ht2, hint_max_w, 15, 13)
		XUiSkin.ds(self, body, Vector2(x0, mid_y + int(hfit2[1]) * 0.36), str(hfit2[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(hfit2[1]), XUiSkin.TEXT_2)
	# 关闭按钮
	var br := XSkinButton.press_rect(_close_rect, _close_press)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = XSkinButton.press_color(Color(0.16, 0.145, 0.14, 0.92), _close_press)
	bsb.border_color = Color(XUiSkin.GOLD if _close_press else XUiSkin.line_c(), 0.65)
	bsb.set_border_width_all(1)
	bsb.set_corner_radius_all(XUiSkin.btn_radius(br.size.y))
	bsb.draw(ci, br)
	var bfs := 17 if touch else 15
	var btxt := "关闭"
	var btw := body.get_string_size(btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs).x
	XUiSkin.ds(self, body, Vector2(br.position.x + (br.size.x - btw) / 2.0, br.position.y + br.size.y / 2.0 + bfs * 0.36), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, bfs, XUiSkin.TEXT)


# ======================================================================
# 掉落展示模型构造（静态：UI 与全库验收测试共用）
# ======================================================================

static var _esc_rx: RegEx
static var _tag_punct_rx: RegEx
static var _qiyin_paren_rx: RegEx


static func _strip_codes(s: String) -> String:
	if _esc_rx == null:
		_esc_rx = RegEx.create_from_string("(?i)(?:\\\\|\u001b)(?:[a-z]+\\[[^\\]]*\\]|[{}.|!><^$])")
	return _esc_rx.sub(XMVText.convert_escapes(s), "", true).strip_edges()


## 从一条 XMapTransfer.drops 记录构造弹窗展示模型（复用背包 XSkinItemPage.card_data 渲染数据）
static func build_model(drop: Dictionary) -> Dictionary:
	var raw: Dictionary = drop.get("item", {})
	if raw.is_empty():
		return {}
	var kind_int := int(drop.get("kind", 0))
	var kind := "weapon" if (kind_int == 2 or raw.has("wtypeId")) else ("armor" if (kind_int == 3 or raw.has("atypeId")) else "item")
	var is_gear := kind == "weapon" or kind == "armor"
	var id := int(drop.get("id", int(raw.get("id", 0))))
	var rec := raw
	if is_gear:
		var tpl := XGear.template(kind, id) if id > 0 else {}
		if not tpl.is_empty():
			rec = tpl
		else:
			rec = raw.duplicate(true)
			rec["kind"] = kind
			rec["base"] = float(id)
	var title_txt := XQuality.list_name(rec).strip_edges()
	if title_txt == "":
		title_txt = "未知物品"
	var title_col := XGear.color(rec)
	var has_q := XQuality.has_quality(rec) or is_gear
	var q_text := ""
	var q_col := XUiSkin.TEXT
	if has_q:
		if is_gear:
			if kind == "armor" and int(rec.get("etypeId", 0)) == 17:
				var gt = XQuality.config().get("gearTags", {}).get(str(XQuality.legacy(rec)))
				q_text = XQuality.grade_name(rec) + ("（%s）" % str(gt) if gt != null and str(gt) != "" else "")
			else:
				q_text = XQuality.label(rec, kind)
		else:
			var orb_sp := XOrbs.spec(id) if XTianqiOrbs.on() else {}
			if not orb_sp.is_empty():
				q_text = XOrbs.tier_name(int(orb_sp.get("rank", 1)))
			else:
				q_text = XQuality.grade_name(rec)
		if is_gear and XTianqiQiyinEquip.is_qiyin(rec):
			if _qiyin_paren_rx == null:
				_qiyin_paren_rx = RegEx.create_from_string("（[^（）]*）")
			q_text = _qiyin_paren_rx.sub(q_text, "", true)
		var orb_col := XOrbs.orb_name_color(rec) if not is_gear and XTianqiOrbs.on() else Color(0, 0, 0, 0)
		q_col = orb_col if orb_col.a > 0.0 else (XUiSkin.ROBE if XYunshang.is_robe(rec) else XUiSkin.quality_color(XQuality.show_grade(rec)))
	var type_info := _type_label(rec, kind)
	var type_txt: String = type_info[0]
	var stripped_tag: String = type_info[1]
	var req_lv := int(rec.get("meta", {}).get("req_level", 0)) if is_gear else 0
	var req_txt := "需 %d 级" % req_lv if req_lv > 1 else ""
	var rate_txt := XMapTransfer.format_drop_rate(drop)
	var icon_idx := int(rec.get("iconIndex", 0))
	var icon_tex: Texture2D = XUiSkin.icon(icon_idx) if icon_idx > 0 else null
	var overlay: Texture2D = XTianqiJinranArt.overlay(rec, XState.current) if is_gear else null
	# 复用背包现有卡片数据
	var cd := XSkinItemPage.card_data(rec, false, null)
	var qiyin_tags := []
	if is_gear and XTianqiQiyinEquip.is_qiyin(rec):
		for seg in str(cd.get("subtitle", "")).split(" · ", false):
			var s_seg := str(seg).strip_edges()
			if s_seg == "" or s_seg == q_text or s_seg == type_txt or s_seg.ends_with("级"):
				break
			qiyin_tags.append(s_seg)
	var tag_spans := []
	var add_tag := func(txt: String, col: Color) -> void:
		if txt == "":
			return
		if not tag_spans.is_empty():
			tag_spans.append([" · ", XUiSkin.TEXT_3])
		tag_spans.append([txt, col])
	for qt in qiyin_tags:
		add_tag.call(str(qt), XUiSkin.GOLD_LIGHT)
	add_tag.call(q_text, q_col)
	add_tag.call(type_txt, XUiSkin.TEXT)
	add_tag.call(req_txt, XUiSkin.TEXT_2)
	var secs: Array = (cd.get("sections", []) as Array).duplicate(true)
	var extra_secs: Array = (cd.get("detail_sections", []) as Array).duplicate(true)
	if is_gear:
		_clean_gear_flavor(secs, rec, type_txt)
		if not extra_secs.is_empty():
			var flavor_idx := -1
			for si in secs.size():
				if secs[si] is Dictionary and str(secs[si].get("tag", "")) == "flavor":
					flavor_idx = si
					break
			if flavor_idx >= 0:
				for es in extra_secs:
					secs.insert(flavor_idx, es)
					flavor_idx += 1
			else:
				secs.append_array(extra_secs)
		cd["desc"] = ""
	else:
		var desc_clean := _clean_item_desc(str(cd.get("desc", "")), stripped_tag, type_txt)
		_clean_item_sections(secs)
		if not extra_secs.is_empty():
			_clean_item_sections(extra_secs)
			secs.append_array(extra_secs)
		if desc_clean != "":
			var lines := Array(desc_clean.split("\n", false))
			if secs.is_empty():
				secs.append({"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "desc_only", "rows": lines.map(func(l): return {"text": str(l), "color": XUiSkin.TEXT_2})})
			else:
				secs.append({"title": "", "size": XUiSkin.FS_AUX_MAX, "tag": "flavor", "rows": lines.map(func(l): return {"text": str(l), "color": XUiSkin.TEXT_3})})
		cd["desc"] = ""
	cd["title"] = ""
	cd["title_prefix"] = ""
	cd["subtitle"] = ""
	cd["notice"] = ""
	cd["icon"] = null
	cd["icon_overlay"] = null
	cd["buttons"] = []
	cd["fold"] = false
	cd["pad"] = 0.0
	cd["detail_sections"] = []
	cd["sections"] = secs
	var border_col := Color(q_col, 0.56) if has_q else Color(XUiSkin.LINE, 0.42)
	return {
		"title": title_txt,
		"title_color": title_col,
		"icon": icon_tex,
		"icon_overlay": overlay,
		"quality_text": q_text,
		"quality_color": q_col,
		"type_text": type_txt,
		"req_level_text": req_txt,
		"tag_spans": tag_spans,
		"rate_text": rate_txt,
		"border_color": border_col,
		"is_gear": is_gear,
		"kind": kind,
		"rec": rec,
		"card_data": cd,
	}


## 游戏内中文类型名：返回 [类型名, 从说明首行剥掉的重复短标签]
static func _type_label(rec: Dictionary, kind: String) -> Array:
	var sys := XDB.system()
	if kind == "weapon":
		var wtypes: Array = sys.get("weaponTypes", [])
		var wid := int(rec.get("wtypeId", 0))
		var wn := str(wtypes[wid]).strip_edges() if wid > 0 and wid < wtypes.size() else ""
		return [wn if wn != "" else "武器", ""]
	if kind == "armor":
		var etype := int(rec.get("etypeId", 0))
		var et := XTianqiGear.type_name(etype).strip_edges()
		if etype == 17:
			return [et if et != "" else "神器", ""]
		var atypes: Array = sys.get("armorTypes", [])
		var aid := int(rec.get("atypeId", 0))
		var at := str(atypes[aid]).strip_edges() if aid > 0 and aid < atypes.size() else ""
		if et != "" and at != "" and et != at:
			return ["%s·%s" % [et, at], ""]
		var single := et if et != "" else (at if at != "" else "防具")
		return [single, ""]
	# 物品类：先识别技能书、宝珠，再取说明首行短类别标签（去重），最后回退重要物品／消耗品／物品
	var desc_raw := str(rec.get("description", "")).replace("\r\n", "\n").strip_edges()
	var lines := Array(desc_raw.split("\n")).map(func(x): return str(x).strip_edges()).filter(func(x): return x != "")
	var first := str(lines[0]) if not lines.is_empty() else ""
	var is_book: bool = rec.get("effects", []).any(func(e): return int(e.get("code", 0)) == 43)
	if is_book:
		return ["技能书", first if first in ["技能书", "秘籍", "宝典"] else ""]
	var rec_id := int(rec.get("id", 0))
	if str(rec.get("note", "")).contains("<Augment:") or first == "宝珠" or (XTianqiOrbs.on() and (not XOrbs.spec(rec_id).is_empty() or not XOrbs.seal(rec_id).is_empty())):
		return ["宝珠", first if first == "宝珠" else ""]
	if _tag_punct_rx == null:
		_tag_punct_rx = RegEx.create_from_string("[。，！？,.!?：:；;~～\\d]")
	if lines.size() > 1 and first.length() >= 2 and first.length() <= 6 and _tag_punct_rx.search(first) == null and not first.begins_with("已并入"):
		return [first, first]
	var it := int(rec.get("itypeId", 1))
	var fallback := "重要物品" if it == 2 else ("消耗品" if bool(rec.get("consumable", false)) else "物品")
	return [fallback, first if first == fallback else ""]


## 清除装备 flavor 里与顶栏类型重复的首行或前缀（如单行「护手·轻甲」），空节一并移除
static func _clean_gear_flavor(secs: Array, rec: Dictionary, type_txt: String) -> void:
	var et := XTianqiGear.type_name(int(rec.get("etypeId", 0))).strip_edges()
	var atypes: Array = XDB.system().get("armorTypes", [])
	var aid := int(rec.get("atypeId", 0))
	var at := str(atypes[aid]).strip_edges() if aid > 0 and aid < atypes.size() else ""
	var prefixes := []
	for p in [type_txt, ("%s·%s" % [et, at]) if (et != "" and at != "") else "", ("%s · %s" % [et, at]) if (et != "" and at != "") else "", et, at]:
		if p != "" and not prefixes.has(p):
			prefixes.append(p)
	for i in range(secs.size() - 1, -1, -1):
		var sec = secs[i]
		if not (sec is Dictionary) or str(sec.get("tag", "")) != "flavor":
			continue
		var kept := []
		for r in sec.get("rows", []):
			if not (r is Dictionary):
				continue
			var t := _strip_codes(str(r.get("text", "")))
			for p in prefixes:
				if t == p:
					t = ""
					break
				if t.begins_with(p + " ") or t.begins_with(p + "　"):
					t = t.substr(p.length()).strip_edges()
					break
			if t != "":
				var nr: Dictionary = r.duplicate()
				nr["text"] = t
				kept.append(nr)
		if kept.is_empty():
			secs.remove_at(i)
		else:
			sec["rows"] = kept


static func _clean_item_desc(desc_raw: String, stripped_tag: String, type_txt: String) -> String:
	var raw := desc_raw.replace("\r\n", "\n").strip_edges()
	if raw == "":
		return ""
	var lines := Array(raw.split("\n")).map(func(x): return _strip_codes(str(x))).filter(func(x): return x != "")
	if not lines.is_empty() and (lines[0] == stripped_tag or lines[0] == type_txt):
		lines.pop_front()
	return "\n".join(PackedStringArray(lines))


static func _clean_item_sections(secs: Array) -> void:
	for sec in secs:
		if not (sec is Dictionary):
			continue
		for key in ["rows", "kv_rows"]:
			if not sec.has(key):
				continue
			for r in sec[key]:
				if r is Dictionary and r.has("text"):
					r["text"] = _strip_codes(str(r["text"]))
