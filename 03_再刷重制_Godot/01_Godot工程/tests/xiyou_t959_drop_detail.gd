extends Node
## 【小A·T959】掉落物详情面板重做专项验收测试：
## 1) 全库启封可掉落物逐件扫描：无英文类型、无裸数字品质、无原始标记、无标签重复、掉率两位小数一致、不显示空随机词条栏、无重叠/溢出；
## 2) 装备卡与本面板同一件装备数字逐项一致（全库全部武器/防具 0 差异）；
## 3) 键盘、手柄、触屏/鼠标均能开、能滚、能关，关掉后光标回到原来那一格；
## 4) 西游档严格走旧窗、同画面逐像素零变动；DETAIL_V2 回退开关生效；
## 5) 窗口模式加 -- --shots=<目录> 产出电脑 1280×720 与手机横屏 2340×1080 实机截图 + 改前改后并排图。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var results := []
var shots_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots_dir = arg.substr(8)
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", str(detail).left(500))


func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func physics(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func windowed() -> bool:
	return shots_dir != "" and DisplayServer.get_name() != "headless"


func _capture() -> Image:
	await frames(4)
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _save_img(img: Image, fname: String) -> void:
	if img == null or shots_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var out := img
	if out.get_width() > 1600:
		out = img.duplicate()
		out.resize(1600, roundi(out.get_height() * 1600.0 / out.get_width()), Image.INTERPOLATE_LANCZOS)
	if fname.ends_with(".jpg"):
		out.save_jpg(shots_dir.path_join(fname), 0.90)
	else:
		out.save_png(shots_dir.path_join(fname))
	print("SHOT ", fname)


func _save_side_by_side(left: Image, right: Image, fname: String) -> void:
	if left == null or right == null or shots_dir == "":
		return
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var gap := 6
	var w := left.get_width() + gap + right.get_width()
	var h := maxi(left.get_height(), right.get_height())
	var out := Image.create(w, h, false, Image.FORMAT_RGBA8)
	out.fill(Color(0.06, 0.055, 0.055, 1.0))
	out.blit_rect(left, Rect2i(Vector2i.ZERO, left.get_size()), Vector2i(0, 0))
	out.fill_rect(Rect2i(left.get_width(), 0, gap, h), Color(0.85, 0.68, 0.36, 1.0))
	out.blit_rect(right, Rect2i(Vector2i.ZERO, right.get_size()), Vector2i(left.get_width() + gap, 0))
	if out.get_width() > 2200:
		out.resize(2200, roundi(out.get_height() * 2200.0 / out.get_width()), Image.INTERPOLATE_LANCZOS)
	if fname.ends_with(".jpg"):
		out.save_jpg(shots_dir.path_join(fname), 0.90)
	else:
		out.save_png(shots_dir.path_join(fname))
	print("SHOT ", fname)


func _set_win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.4).timeout
	await frames(8)


func _send_key(code: int) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)


func _send_action(act: String) -> void:
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = act
		ev.pressed = pressed
		Input.parse_input_event(ev)


func _send_click(pt: Vector2, btn: int = MOUSE_BUTTON_LEFT) -> void:
	var xform := get_viewport().get_final_transform()
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = btn
		ev.position = xform * pt
		ev.global_position = ev.position
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await frames(2)


func _send_drag(from: Vector2, to: Vector2) -> void:
	var xform := get_viewport().get_final_transform()
	var p0 := xform * from
	var p1 := xform * to
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.position = p0
	down.global_position = p0
	down.pressed = true
	Input.parse_input_event(down)
	await frames(2)
	for step in range(1, 7):
		var m := InputEventMouseMotion.new()
		m.position = p0.lerp(p1, float(step) / 6.0)
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		Input.parse_input_event(m)
		await frames(1)
	var up := InputEventMouseButton.new()
	up.button_index = MOUSE_BUTTON_LEFT
	up.position = p1
	up.global_position = p1
	up.pressed = false
	Input.parse_input_event(up)
	await frames(2)


func _collect_texts(cd: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var d := str(cd.get("desc", "")).strip_edges()
	if d != "":
		out.append(d)
	var ct: Dictionary = cd.get("category_tag", {})
	if not ct.is_empty():
		out.append(str(ct.get("line", "")))
	for sec in cd.get("sections", []):
		if not (sec is Dictionary):
			continue
		if str(sec.get("title", "")) != "":
			out.append(str(sec.title))
		for c in sec.get("cells", []):
			out.append(str(c[0]) + " " + str(c[1]))
		for n in sec.get("nums", []):
			out.append(str(n.get("num", "")) + " " + str(n.get("name", "")))
		for r in sec.get("kv_rows", []):
			out.append(str(r.get("label", "")) + " " + str(r.get("text", "")))
		for r in sec.get("rows", []):
			out.append(str(r.get("text", "")))
	return out


func _find_map_index(map_id: int) -> int:
	var maps := XMapTransfer.maps()
	for i in maps.size():
		if int(maps[i].id) == map_id:
			return i
	return -1


func _select_drop_on_map(page: XMapTransferScene, map_id: int, kind: int, item_id: int) -> bool:
	var mi := _find_map_index(map_id)
	if mi < 0:
		return false
	page.mode = "list"
	page.map_id = -1
	page._select(mi)
	page.confirm_map()
	for pg_idx in page.pages.size():
		page.page = pg_idx
		page._refresh_info()
		for di in page.current_drops.size():
			var d: Dictionary = page.current_drops[di]
			if int(d.kind) == kind and int(d.id) == item_id:
				page.drop_index = di
				page._refresh_info()
				return true
	return false


func _run() -> void:
	TestEnv.isolate("xiyou_t959_drop_detail")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XConfig.ensure_loaded()
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	# ----------------------------------------------------------
	# 1. 全库启封可掉落物逐件巡检 & 与背包装备卡数字逐项一致
	# ----------------------------------------------------------
	var s := XTianqi.start_new_game(3, "jianxian", [9])
	XTianqi.take_pending()
	XState.current = s
	var seen := {}
	var drops := []
	for m in XMapTransfer.maps():
		var mid := int(m.id)
		s.unlocked_maps[mid] = true
		for e in XMapTransfer.preview_enemies(mid):
			for d in XMapTransfer.drops(s, e):
				var k := "%d:%d" % [int(d.kind), int(d.id)]
				if not seen.has(k):
					seen[k] = true
					drops.append(d)
	var bad_type := []
	var bad_quality := []
	var bad_raw := []
	var bad_dup := []
	var bad_rate := []
	var bad_affix := []
	var bad_stat_name := []
	var bad_sync := []
	var raw_rx := RegEx.create_from_string("(?i)(?:\\\\[ci]\\[\\d+\\]|<pos=|\\\\lock\\[|\\\\rgb\\[|\\\\col\\[)")
	var num_only_rx := RegEx.create_from_string("^\\d+$")
	var valid_q := ["普通", "优秀", "精良", "史诗", "传说", "不朽", "神话"]
	var checked_count := 0
	var gear_checked := 0
	for d in drops:
		var it: Dictionary = d.item
		if it.is_empty() or str(it.get("name", "")).strip_edges() == "":
			continue
		checked_count += 1
		var m := XSkinDropDetail.build_model(d)
		# 无英文类型，无「神器·神武」重复拼接
		var tt := str(m.get("type_text", ""))
		if tt == "" or tt in ["Item", "Weapon", "Armor"] or tt.contains("Armor") or tt.contains("Weapon") or tt.contains("Item") or tt.contains("神器·神武"):
			bad_type.append([d.kind, d.id, it.name, tt])
		# 无裸数字品质，无「神器·神器」重复，品质色有效
		var qt := str(m.get("quality_text", ""))
		if qt != "":
			if num_only_rx.search(qt) != null or not valid_q.any(func(q): return qt.begins_with(q)) or qt.contains("神器·神器"):
				bad_quality.append([d.kind, d.id, it.name, qt])
		# 掉率两位小数一致
		var expect_rate := "%.2f%%" % float(d.rate)
		if str(m.get("rate_text", "")) != expect_rate:
			bad_rate.append([d.kind, d.id, m.rate_text, expect_rate])
		# 无原始标记、无裸「特效:xxx(yyy)」
		var all_txt := _collect_texts(m.card_data)
		for txt in all_txt:
			if raw_rx.search(txt) != null or txt.contains("特效:"):
				bad_raw.append([d.kind, d.id, it.name, txt.left(80)])
				break
		# 没随机词条不显示空栏
		for sec in m.card_data.sections:
			if sec is Dictionary and str(sec.get("tag", "")) == "gear_affix":
				bad_affix.append([d.kind, d.id, it.name])
			if sec is Dictionary and str(sec.get("tag", "")) == "base":
				for c in sec.get("cells", []):
					if str(c[0]) in ["物防", "魔防"]:
						bad_stat_name.append([d.kind, d.id, it.name, c])
			if sec is Dictionary and str(sec.get("tag", "")) in ["flavor", "desc_only"]:
				var rows: Array = sec.get("rows", [])
				if not rows.is_empty() and str(rows[0].get("text", "")).strip_edges() == tt:
					bad_dup.append([d.kind, d.id, it.name, tt])
		# 装备卡和本面板同一件装备数字逐项一致
		if m.is_gear:
			gear_checked += 1
			var tpl := XGear.template(m.kind, int(d.id))
			var bag_card := XSkinItemPage.card_data(tpl, false, null)
			var panel_base := []
			var bag_base := []
			var panel_own := []
			var bag_own := []
			for sec in m.card_data.sections:
				if str(sec.get("tag", "")) == "base":
					panel_base = sec.get("cells", [])
				elif str(sec.get("tag", "")) == "gear_own":
					panel_own = (sec.get("nums", []) as Array).map(func(x): return [str(x.get("num", "")), str(x.get("name", ""))])
			for sec in bag_card.sections:
				if str(sec.get("tag", "")) == "base":
					bag_base = sec.get("cells", [])
				elif str(sec.get("tag", "")) == "gear_own":
					bag_own = (sec.get("nums", []) as Array).map(func(x): return [str(x.get("num", "")), str(x.get("name", ""))])
			if str(panel_base) != str(bag_base) or str(panel_own) != str(bag_own):
				bad_sync.append([m.kind, d.id, it.name, panel_base, bag_base, panel_own, bag_own])
	check("all_drops_scanned", checked_count >= 1400 and gear_checked >= 1200, [checked_count, gear_checked])
	check("no_english_type", bad_type.is_empty(), bad_type.slice(0, 8))
	check("no_raw_numeric_quality", bad_quality.is_empty(), bad_quality.slice(0, 8))
	check("rate_two_decimals_match", bad_rate.is_empty(), bad_rate.slice(0, 8))
	check("no_raw_markup", bad_raw.is_empty(), bad_raw.slice(0, 8))
	check("no_empty_affix_section", bad_affix.is_empty(), bad_affix.slice(0, 8))
	check("consistent_stat_names", bad_stat_name.is_empty(), bad_stat_name.slice(0, 8))
	check("no_duplicate_type_in_desc", bad_dup.is_empty(), bad_dup.slice(0, 8))
	check("gear_numbers_match_bag_card", bad_sync.is_empty(), bad_sync.slice(0, 5))
	# 特别检查游侠将军护手 480（Kyo 附图用例）与全库掉落列表名字不压掉率（电脑 1280 与手机 1560）
	var ranger_drop := {"kind": 3, "id": 480, "type": "Armor", "rate": 5.551, "item": XDB.rec("Armors", 480)}
	var rm := XSkinDropDetail.build_model(ranger_drop)
	check("ranger_480_header", rm.type_text == "护手·轻甲" and rm.quality_text == "传说" and rm.req_level_text == "需 15 级" and rm.rate_text == "5.55%",
		[rm.type_text, rm.quality_text, rm.req_level_text, rm.rate_text])
	var list_overlap := []
	for vw in [1280.0, 1560.0]:
		var m_pad := XSkinLayout.margin_for(vw)
		var info_w := maxf(400.0, vw - m_pad * 2.0 - 240.0 - float(XUiSkin.PANEL_GAP))
		var inner_w := maxf(320.0, info_w - XMVWindow.PADDING * 2.0)
		var right_w := inner_w - XMapTransferScene.ENEMY_COL - XMapTransferScene.PAD * 3.0
		var dw := (right_w - XMapTransferScene.PAD * (XMapTransferScene.DROP_COLS - 1)) / XMapTransferScene.DROP_COLS
		for d in drops:
			var it: Dictionary = d.item
			if it.is_empty() or str(it.get("name", "")).strip_edges() == "":
				continue
			var lay := XMapTransferScene.fit_drop_cell(it, float(d.rate), dw)
			if float(lay.name_x) + float(lay.name_w) > float(lay.rate_x) - 6.0 or float(lay.rate_x) + float(lay.rate_w) > dw - 3.5:
				list_overlap.append([vw, it.name, lay, dw])
	check("drop_list_no_overlap_pc_mobile", list_overlap.is_empty(), list_overlap.slice(0, 6))
	# 极光剑一状态 hints 包含 770 陨星与 774 无轩（PushsubState）
	var w4002_hints := XTianqiStateTip.extract_hints(XGear.template("weapon", 4002))
	check("aurora_hints_include_770_774", w4002_hints.has(770) and w4002_hints.has(774), w4002_hints)
	# ----------------------------------------------------------
	# 2. 排版不重叠/不溢出（电脑 1280×720 & 手机横屏 1560×720）+ 多端交互
	# ----------------------------------------------------------
	var page := XMapTransferScene.new()
	add_child(page)
	await frames(6)
	# 定位到 31层 德颜天（map 148）的 极光剑一（weapon 4002，全库最长）
	check("locate_longest_gear", _select_drop_on_map(page, 148, 2, 4002))
	var saved_idx := page.drop_index
	var saved_page := page.page
	# 2a. 键盘开、滚、关，光标回原格
	await frames(2)
	_send_action("ui_accept")
	await frames(4)
	var dp: XSkinDropDetail = page.detail_panel
	check("kb_open_detail", page.mode == "detail" and dp != null and dp.visible and not page.detail_win.visible and not page._hints.visible)
	check("longest_scrollable", dp.has_scroll(), [dp.card.max_scroll(), dp.body_rect()])
	# 检查顶栏、内容区、底栏互不重叠且在视口内
	var pr := dp.panel_rect()
	var br := dp.body_rect()
	var cr := dp.close_rect()
	var vs := page._view_size()
	check("layout_no_overlap_desk", pr.position.x >= 0.0 and pr.position.y >= 0.0 and pr.end.x <= vs.x and pr.end.y <= vs.y
		and br.position.y >= pr.position.y + XSkinDropDetail.HEAD_TOP + XSkinDropDetail.HEAD_H
		and br.end.y <= cr.position.y + 1.0, [pr, br, cr, vs])
	var s0 := dp.card.scroll
	_send_action("ui_down")
	await frames(2)
	var s1 := dp.card.scroll
	_send_key(KEY_E)
	await frames(2)
	var s2 := dp.card.scroll
	_send_action("ui_up")
	await frames(2)
	var s3 := dp.card.scroll
	check("kb_scroll_works", s1 > s0 and s2 > s1 and s3 < s2, [s0, s1, s2, s3])
	check("kb_scroll_locks_drops", page.drop_index == saved_idx and page.page == saved_page, [page.drop_index, saved_idx])
	# 2a-2. 滚到底后验证「陨星」「无轩」均进入 state_hits 且真实点击可弹出说明小弹窗，按取消先只关小弹窗不关掉落详情
	dp.scroll_by(99999.0)
	await frames(4)
	var hits := dp.card.state_hits()
	var hit_770 := {}
	var hit_774 := {}
	for h in hits:
		if int(h.state_id) == 770:
			hit_770 = h
		elif int(h.state_id) == 774:
			hit_774 = h
	check("aurora_state_hits_770_774", not hit_770.is_empty() and not hit_774.is_empty(), hits.map(func(x): return [x.state_id, x.name]))
	if not hit_770.is_empty():
		var tap_pt: Vector2 = dp.card.position + (hit_770.rect as Rect2).get_center()
		await _send_click(tap_pt)
		await frames(3)
		var pop_r := dp.card.state_popup_rect()
		check("state_popup_opens_in_drop_detail", dp.card.open_state_id() == 770 and pop_r.size.x > 100.0 and pop_r.position.x >= 0.0 and pop_r.end.x <= vs.x and pop_r.position.y >= 0.0 and pop_r.end.y <= vs.y, [dp.card.open_state_id(), pop_r, vs])
		_send_action("ui_cancel")
		await frames(3)
		check("state_popup_cancel_keeps_detail_open", dp.card.open_state_id() == 0 and page.mode == "detail" and dp.visible, [dp.card.open_state_id(), page.mode, dp.visible])
	_send_action("ui_cancel")
	await frames(3)
	check("kb_close_restores_cursor", page.mode == "drops" and not dp.visible and page.drop_index == saved_idx and page.page == saved_page, [page.mode, page.drop_index, saved_idx])
	# 2b. 手柄开（ui_accept）、右摇杆滚（JOY_AXIS_RIGHT_Y）、手柄取消关
	await frames(2)
	_send_action("ui_accept")
	await frames(4)
	check("pad_open_detail", page.mode == "detail" and dp.visible)
	var jm := InputEventJoypadMotion.new()
	jm.axis = JOY_AXIS_RIGHT_Y
	jm.axis_value = 0.9
	Input.parse_input_event(jm)
	await frames(8)
	var jm0 := InputEventJoypadMotion.new()
	jm0.axis = JOY_AXIS_RIGHT_Y
	jm0.axis_value = 0.0
	Input.parse_input_event(jm0)
	await frames(2)
	check("pad_stick_scroll", dp.card.scroll > 10.0, dp.card.scroll)
	_send_action("ui_accept")
	await frames(3)
	check("pad_close_restores_cursor", page.mode == "drops" and not dp.visible and page.drop_index == saved_idx)
	# 2c. 触屏/鼠标：点掉落格打开、滚轮+手指拖动滚动、点关闭钮关闭、点暗幕关闭
	var tap_idx := maxi(0, mini(saved_idx, page.drop_rects.size() - 1))
	var cell_global := page.info_win.position + Vector2(XMVWindow.PADDING, XMVWindow.PADDING) + (page.drop_rects[tap_idx] as Rect2).get_center()
	await _send_click(cell_global)
	await frames(3)
	check("touch_tap_drop_opens", page.mode == "detail" and dp.visible and page.drop_index == tap_idx, [page.mode, page.drop_index, tap_idx])
	var drag_c := dp.body_rect().get_center()
	await _send_drag(drag_c + Vector2(0, 60), drag_c - Vector2(0, 80))
	await frames(2)
	check("touch_drag_scroll", dp.card.scroll > 20.0, dp.card.scroll)
	# 滚轮也能滚
	var before_wh := dp.card.scroll
	var wh := InputEventMouseButton.new()
	wh.button_index = MOUSE_BUTTON_WHEEL_UP
	wh.pressed = true
	wh.position = get_viewport().get_final_transform() * drag_c
	Input.parse_input_event(wh)
	await frames(2)
	check("wheel_scroll", dp.card.scroll < before_wh, [before_wh, dp.card.scroll])
	# 点底栏关闭按钮
	await _send_click(dp.close_rect().get_center())
	await frames(3)
	check("touch_close_btn_restores", page.mode == "drops" and not dp.visible and page.drop_index == tap_idx, [page.mode, page.drop_index, tap_idx])
	# 再打开，点暗幕关闭
	await _send_click(cell_global)
	await frames(3)
	check("reopen_for_backdrop", page.mode == "detail" and dp.visible)
	await _send_click(Vector2(10.0, 10.0))
	await frames(3)
	check("backdrop_tap_closes", page.mode == "drops" and not dp.visible and page.drop_index == tap_idx)
	# 2d. 回退开关 DETAIL_V2 = false 走旧窗
	XMapTransferScene.DETAIL_V2 = false
	page.open_detail()
	await physics(10)
	check("rollback_detail_v2_off", page.mode == "detail" and page.detail_win.visible and not dp.visible)
	page.close_detail()
	XMapTransferScene.DETAIL_V2 = true
	page.queue_free()
	await frames(4)
	# ----------------------------------------------------------
	# 3. 实机截图（电脑 1280×720 & 手机横屏 2340×1080 + 改前改后并排）
	# ----------------------------------------------------------
	if windowed():
		await _shoot_all(s)
	# ----------------------------------------------------------
	# 4. 西游档零变动验证（headless 查状态，windowed 逐像素比对 diff==0）
	# ----------------------------------------------------------
	XUiSkin.FORCE = false
	var xs := XState.new_game(3, 1, [8, 10, 9])
	xs.map_id = 4
	xs.unlocked_maps[5] = true
	xs.unlocked_maps[10] = true
	XState.current = xs
	var xpage := XMapTransferScene.new()
	add_child(xpage)
	await frames(5)
	check("xiyou_select_drop", _select_drop_on_map(xpage, 10, 3, 480) or _select_drop_on_map(xpage, 5, 3, 53))
	XMapTransferScene.DETAIL_V2 = true
	xpage.open_detail()
	await physics(12)
	check("xiyou_uses_legacy_window", xpage.detail_panel == null and xpage.detail_win.visible and not xpage._detail_v2_on())
	var x_img_v2: Image = await _capture() if windowed() else null
	xpage.close_detail()
	await frames(3)
	XMapTransferScene.DETAIL_V2 = false
	xpage.open_detail()
	await physics(12)
	var x_img_v1: Image = await _capture() if windowed() else null
	xpage.close_detail()
	XMapTransferScene.DETAIL_V2 = true
	if windowed() and x_img_v1 != null and x_img_v2 != null:
		var diff := _pixel_diff(x_img_v1, x_img_v2)
		check("xiyou_pixel_identical", diff == 0, diff)
		_save_img(x_img_v2, "xiyou_unchanged_1280x720.jpg")
	xpage.queue_free()
	await frames(3)
	XUiSkin.motion_override = -1
	XUiSkin.touch_override = -1
	XUiSkin.FORCE = false
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _pixel_diff(a: Image, b: Image) -> int:
	if a.get_size() != b.get_size():
		return -1
	var da := a.get_data()
	var db := b.get_data()
	var n := 0
	for i in range(0, da.size(), 4):
		if da[i] != db[i] or da[i + 1] != db[i + 1] or da[i + 2] != db[i + 2] or da[i + 3] != db[i + 3]:
			n += 1
	return n


func _select_drop_any_map(page: XMapTransferScene, kind: int, item_id: int, prefer_map := -1) -> bool:
	if prefer_map > 0 and _select_drop_on_map(page, prefer_map, kind, item_id):
		return true
	for m in XMapTransfer.maps():
		var mid := int(m.id)
		if mid == prefer_map:
			continue
		for e in XMapTransfer.preview_enemies(mid):
			for d in XMapTransfer.drops(XState.current, e):
				if int(d.kind) == kind and int(d.id) == item_id:
					return _select_drop_on_map(page, mid, kind, item_id)
	return false


func _shoot_all(s: XState) -> void:
	XState.current = s
	XUiSkin.FORCE = true
	# 要截的用例：[文件名后缀, 优先地图, kind, item_id, 是否多截滚动后]
	var cases := [
		["01_短内容_掩面帽", 10, 3, 163, false],
		["02_最长内容_极光剑一", 148, 2, 4002, true],
		["03_武器_风后奇门", 121, 2, 1666, false],
		["04_防具_游侠将军护手", 10, 3, 480, false],
		["04b_防具特效_游戏王的嘴炮", 211, 3, 4538, false],
		["05_材料_狼神毛皮", 10, 1, 47, false],
		["06_物品_止血草", 5, 1, 5, false],
		["07_技能书_暴风雪", 8, 1, 25, false],
	]
	for env in [["pc", 1280, 720, 0], ["mobile", 2340, 1080, 1]]:
		XUiSkin.touch_override = int(env[3])
		await _set_win(int(env[1]), int(env[2]))
		var pg := XMapTransferScene.new()
		add_child(pg)
		await frames(6)
		# 先截掉落列表页（验证设计图:狼神爪、游侠将军护手、宠物口粮、初级副本挑战符文等不再压掉率）
		if _select_drop_any_map(pg, 3, 480, 10):
			var img_list5 := await _capture()
			_save_img(img_list5, "%s_00_列表_五层防重叠.jpg" % env[0])
		if str(env[0]) == "pc" and _select_drop_any_map(pg, 1, 25, 8):
			var img_list4 := await _capture()
			_save_img(img_list4, "pc_00b_列表_四层防重叠.jpg")
		for c in cases:
			var ok := _select_drop_any_map(pg, int(c[2]), int(c[3]), int(c[1]))
			if not ok:
				print("WARN case not found ", c)
				continue
			pg.open_detail()
			await frames(4)
			var img := await _capture()
			_save_img(img, "%s_%s.jpg" % [env[0], c[0]])
			if bool(c[4]) and pg.detail_panel != null and pg.detail_panel.has_scroll():
				pg.detail_panel.scroll_by(99999.0)
				await frames(4)
				var img_bot := await _capture()
				_save_img(img_bot, "%s_%s_滚到底.jpg" % [env[0], c[0]])
				# 点开「陨星」状态说明小弹窗实拍
				for h in pg.detail_panel.card.state_hits():
					if int(h.state_id) == 770:
						pg.detail_panel.card.open_state_popup(770, h.rect, false)
						await frames(4)
						var img_pop := await _capture()
						_save_img(img_pop, "%s_02b_状态弹窗_陨星.jpg" % env[0])
						pg.detail_panel.card.close_state_popup()
						break
			pg.close_detail()
			await frames(2)
		# 电脑端再截两张改前改后并排对比：游侠将军护手（Kyo 原图用例）+ 极光剑一（最长内容）
		if str(env[0]) == "pc":
			for cmp in [["对比_改前改后_游侠将军护手.jpg", 10, 3, 480], ["对比_改前改后_极光剑一.jpg", 148, 2, 4002]]:
				if _select_drop_any_map(pg, int(cmp[2]), int(cmp[3]), int(cmp[1])):
					XMapTransferScene.DETAIL_V2 = false
					pg.open_detail()
					await physics(12)
					var before := await _capture()
					pg.close_detail()
					await frames(2)
					XMapTransferScene.DETAIL_V2 = true
					pg.open_detail()
					await frames(4)
					var after := await _capture()
					pg.close_detail()
					await frames(2)
					_save_side_by_side(before, after, str(cmp[0]))
		pg.queue_free()
		await frames(4)
	# 还原 1280×720 给后续西游像素对照
	XUiSkin.touch_override = 0
	await _set_win(1280, 720)
