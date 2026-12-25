extends Node
## T828 装备候选列表数字叠字专项测试与前后实机截图：
## 1. 验证 XSkinEquipPage.right2_width_for 按实际内容留宽（四位数、五位数「▼35189」、七位数以上、科学计数法、中文大数）。
## 2. 验证 XSkinList.compute_right_columns 在 16:9 横屏、20:9 宽屏、竖屏（720×1280）与窄列表宽下均不叠字、不裁字、留出可读名字宽。
## 3. 验证空 right2 占位（如队伍血蓝条）行为不变，全空 right2 列表不白占右列宽。
## 真窗口带 -- --out=<目录> [--tag=before|after] [--shots-only] 通过 SubViewport + force_draw 出图。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var results := []
var out_dir := ""
var shot_tag := "after"
var shots_only := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--tag="):
			shot_tag = arg.substr(6)
		elif arg == "--shots-only":
			shots_only = true
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))
	return ok


func _frames(n := 3) -> void:
	for i in range(n):
		await get_tree().process_frame


func _pick_weapon_base(a: XActor) -> int:
	if a.equips.size() > 0 and a.equips[0] is Dictionary and int(a.equips[0].get("base", 0)) > 0:
		return int(a.equips[0].base)
	for rec in XDB.table("Weapons"):
		if rec is Dictionary and int(rec.get("id", 0)) > 0 and str(rec.get("name", "")) != "":
			var t := XGear.template("weapon", int(rec.id))
			if XEquipment.fits(a, 0, t):
				return int(rec.id)
	return 1


func _make_weapon(s: XState, base_id: int, title: String, atk: int) -> Dictionary:
	var rec := XGear.template("weapon", base_id)
	rec.name = title
	rec.baseName = title
	rec[XTianqiRewards.FIELD] = true  # 直读 params，启封与西游档都能精确展示目标大数值
	var p: Array = rec.params.duplicate()
	while p.size() < 8:
		p.append(0)
	p[2] = atk
	rec.params = p
	s.register_gear(rec)
	return rec


func _setup_scene(parent: Node, tianqi: bool, scientific: bool, view_sz: Vector2i) -> XEquipScene:
	var s := XState.new_game(3, 1, [8, 9, 10])
	if tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [1]}
	XState.current = s
	XConfig.set_flag(XXiyouNumber.KEY, scientific)
	s.gear.clear()
	var a: XActor = s.members()[0]
	var base_id := _pick_weapon_base(a)
	var cur := _make_weapon(s, base_id, "太初断界剑", 50000)
	s.gear.append(cur)
	XEquipment.change(s, a, 0, cur)
	var samples := [
		["玄铁短刃", 14811],                # diff = -35189 -> ▼35189
		["青冥破军长剑", 185189],            # diff = +135189
		["天穹裂星圣剑", 1250000 if tianqi else 12500000],   # 西游科学计数法 +1.25×10⁷ / 启封 +1,250,000（启封单件主属性最高七万多，留十几倍余量）
		["混沌终焉大剑", 3520000],           # 科学计数法 +3.52×10⁶
		["归元短剑", 50000],                 # diff = 0 -> right2 空
		["微光残剑", 49912],                 # diff = -88 -> 短数字
	]
	for item in samples:
		s.gear.append(_make_weapon(s, base_id, str(item[0]), int(item[1])))
	var eq := XEquipScene.new()
	parent.add_child(eq)
	await _frames(3)
	if eq.skin != null and eq.skin.layout != null:
		eq.skin.layout.view_override = Vector2(view_sz)
		eq.skin.relayout()
	eq._slot = 0
	eq._mode = "item"
	eq._item_index = 0
	eq._refresh()
	if eq.skin != null:
		eq.skin.relayout()
	await _frames(3)
	return eq


## 对列表每一行按与 XSkinList._draw() 完全一致的坐标公式校验：不叠字、不裁字、留出名字可读宽
func _verify_list_geometry(tag: String, list: XSkinList, min_name_px := 36.0) -> void:
	var body := XUiSkin.font("body")
	var num := XUiSkin.font("num")
	var bad := []
	for i in range(list.items.size()):
		var it: Dictionary = list.items[i]
		var r := list.cell_rect(i)
		var x := r.position.x + 14.0
		if int(it.get("icon", 0)) > 0:
			x += float(list.icon_size) + 10.0
		var end_x0 := r.end.x - 14.0
		var avail := end_x0 - x
		var right := str(it.get("right", ""))
		var has_r2 := it.has("right2")
		var r2 := str(it.right2) if has_r2 else ""
		var lay := XSkinList.compute_right_columns(avail, right, r2, has_r2, list.right2_w, num, body, list.right_size, list.right_size - 3, list.right2_flexible)
		var r2_w := float(lay.r2_w)
		var r1_w := float(lay.r1_w)
		var r2_slot := float(lay.r2_slot)
		var r2_left := end_x0 - r2_w
		var r1_right := end_x0 - r2_slot
		var r1_left := r1_right - r1_w
		# 1) 若同时有 right 和非空 right2，必须严格不重叠且保留 ≥ 6px 间隙
		if right != "" and r2 != "" and r1_right > r2_left - 6.0 + 0.01:
			bad.append(["overlap_r1_r2", i, right, r2, r1_right, r2_left])
		# 2) right2 不超出右内边且不越过左起点
		if r2 != "" and (r2_left < x - 0.01 or r2_left + r2_w > end_x0 + 0.01):
			bad.append(["clip_r2", i, r2, r2_left, r2_w, x, end_x0])
		# 3) right 不越过图标/左起点，且与名字区不重叠（max_w >= min_name_px）
		if right != "":
			if r1_left < x + min_name_px - 0.01:
				bad.append(["squeeze_name", i, right, r2, r1_left - x, lay])
			if float(lay.max_w) < min_name_px - 0.01:
				bad.append(["max_w_small", i, right, r2, lay.max_w, avail])
			# 验证缩字后的名字宽度 + name_gap 严格不碰 right
			var fit := XSkinList.fit_text(body, str(it.get("text", "")), maxf(16.0, float(lay.max_w)), list.font_size, list.min_font_size)
			var name_w := body.get_string_size(str(fit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit[1])).x
			if x + name_w > r1_left - 4.0:
				bad.append(["overlap_name_r1", i, fit, name_w, r1_left - x])
	check(tag + ".no_overlap_or_clip", bad.is_empty(), bad)


func _run_unit_and_layout_checks() -> void:
	var body := XUiSkin.font("body")
	var num := XUiSkin.font("num")
	# 1. 基础宽度实测：「▼35189」在 18 号字下宽于旧固定 58px，动态留宽必须严格大于其文本宽 + 12px 间距
	var w35189 := body.get_string_size("▼35189", HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	var dyn_w := XSkinEquipPage.right2_width_for([{"right2": ""}, {"right2": "▼35189"}], 18)
	check("unit.35189_exceeds_old_58", w35189 > 58.0, w35189)
	check("unit.right2_width_covers_35189", dyn_w >= ceilf(w35189) + XSkinEquipPage.RIGHT2_GAP, [w35189, dyn_w])
	# 全空 right2 返回 0，不白占宽；短数字保底 RIGHT2_MIN_W
	check("unit.empty_right2_zero", XSkinEquipPage.right2_width_for([{"right2": ""}, {"right2": ""}], 18) == 0.0)
	check("unit.short_right2_min_w", XSkinEquipPage.right2_width_for([{"right2": "▲5"}], 18) == XSkinEquipPage.RIGHT2_MIN_W)

	# 2. 血蓝条空 right2 占位保护（如 XSkinPartyPage / XSkinActorWarehousePage）与非 flexible 页无 right 时逐像素不变（P3-5）
	var bar_lay := XSkinList.compute_right_columns(280.0, "Lv 99", "", true, 180.0, num, body, 21, 18)
	check("unit.bar_placeholder_preserved", is_equal_approx(float(bar_lay.r2_slot), 180.0), bar_lay)
	var other_lay := XSkinList.compute_right_columns(280.0, "", "周三 · 窃格瓦拉", true, 144.0, num, body, 21, 18, false)
	check("unit.non_flexible_no_right_zero_gap", is_equal_approx(float(other_lay.name_gap), 0.0) and is_equal_approx(float(other_lay.max_w), 136.0), other_lay)

	# 3. 启封档：16:9 横屏、20:9 宽屏、竖屏（720×1280 → KEEP 1280×720）实装装备页逐行几何断言
	var eq_tq := await _setup_scene(self, true, true, Vector2i(1280, 720))
	var sk_tq: XSkinEquipPage = eq_tq.skin
	var row_35189 := _find_row_by_name(sk_tq.list.items, "玄铁短刃")
	var row_1250w := _find_row_by_name(sk_tq.list.items, "天穹裂星圣剑")
	check("tq.signed_with_commas", str(row_1250w.get("right", "")) == "+1,250,000" and str(row_35189.get("right2", "")) == "▼35,189",
		[row_35189, row_1250w])
	check("tq.right2_w_expanded", sk_tq.list.right2_w > 58.0, sk_tq.list.right2_w)
	_verify_list_geometry("tq_16x9", sk_tq.list)
	_verify_p3_3_and_p3_4("tq_16x9", sk_tq.list)

	sk_tq.layout.view_override = Vector2(1600, 720)
	sk_tq.relayout()
	await _frames(2)
	_verify_list_geometry("tq_20x9", sk_tq.list, 120.0)
	_verify_p3_3_and_p3_4("tq_20x9", sk_tq.list)

	# 竖屏 720×1280 下 XSkinLayout.view_for 为 1280×720（KEEP）；再额外测一次极端窄视口/窄列表宽度 256px
	var portrait_view := XSkinLayout.view_for(Vector2(720, 1280))
	sk_tq.layout.view_override = portrait_view
	sk_tq.relayout()
	await _frames(2)
	_verify_list_geometry("tq_portrait_keep", sk_tq.list)
	_verify_p3_3_and_p3_4("tq_portrait_keep", sk_tq.list)
	sk_tq.list.size = Vector2(256.0, sk_tq.list.size.y)
	_verify_list_geometry("tq_narrow_256", sk_tq.list, 36.0)
	eq_tq.queue_free()
	await _frames(2)

	# 4. 西游档大数：科学计数法（+1.25×10⁷ / ▲1.25×10⁷）与中文单位（+1250.00万 / ▲1245.00万）
	var eq_xy := await _setup_scene(self, false, true, Vector2i(1280, 720))
	var sk_xy: XSkinEquipPage = eq_xy.skin
	var xy_35189 := _find_row_by_name(sk_xy.list.items, "玄铁短刃")
	var xy_1250w := _find_row_by_name(sk_xy.list.items, "天穹裂星圣剑")
	check("xy_sci.format_scientific", str(xy_1250w.get("right", "")).contains("×10") and str(xy_1250w.get("right2", "")).contains("×10"),
		[xy_1250w.get("right", ""), xy_1250w.get("right2", "")])
	check("xy_sci.five_digits_exact", str(xy_35189.get("right", "")) == "+14811" and str(xy_35189.get("right2", "")) == "▼35189",
		[xy_35189.get("right", ""), xy_35189.get("right2", "")])
	_verify_list_geometry("xy_sci_16x9", sk_xy.list)
	_verify_p3_3_and_p3_4("xy_sci_16x9", sk_xy.list)
	sk_xy.layout.view_override = Vector2(1600, 720)
	sk_xy.relayout()
	await _frames(2)
	_verify_list_geometry("xy_sci_20x9", sk_xy.list, 120.0)
	_verify_p3_3_and_p3_4("xy_sci_20x9", sk_xy.list)
	sk_xy.layout.view_override = XSkinLayout.view_for(Vector2(720, 1280))
	sk_xy.relayout()
	await _frames(2)
	_verify_list_geometry("xy_sci_portrait", sk_xy.list)
	_verify_p3_3_and_p3_4("xy_sci_portrait", sk_xy.list)

	# 切到中文大数并刷新，验证同样不叠不裁
	XConfig.set_flag(XXiyouNumber.KEY, false)
	eq_xy._refresh()
	await _frames(2)
	var xy_cn_1250w := _find_row_by_name(sk_xy.list.items, "天穹裂星圣剑")
	check("xy_cn.format_chinese", str(xy_cn_1250w.get("right", "")).contains("万") and str(xy_cn_1250w.get("right2", "")).contains("万"),
		[xy_cn_1250w.get("right", ""), xy_cn_1250w.get("right2", "")])
	_verify_list_geometry("xy_cn_16x9", sk_xy.list)
	_verify_p3_3_and_p3_4("xy_cn_16x9", sk_xy.list)
	eq_xy.queue_free()
	await _frames(2)


func _verify_p3_3_and_p3_4(tag: String, list: XSkinList) -> void:
	var body := XUiSkin.font("body")
	var num := XUiSkin.font("num")
	var r1_rights := []
	var short_bad := []
	var min_r1_fs := 99
	for i in range(list.items.size()):
		var it: Dictionary = list.items[i]
		var right := str(it.get("right", ""))
		if right == "":
			continue
		var r := list.cell_rect(i)
		var x := r.position.x + 14.0 + (float(list.icon_size) + 10.0 if int(it.get("icon", 0)) > 0 else 0.0)
		var end_x0 := r.end.x - 14.0
		var has_r2 := it.has("right2")
		var r2 := str(it.right2) if has_r2 else ""
		var lay := XSkinList.compute_right_columns(end_x0 - x, right, r2, has_r2, list.right2_w, num, body, list.right_size, list.right_size - 3, list.right2_flexible)
		r1_rights.append(end_x0 - float(lay.r2_slot))
		min_r1_fs = mini(min_r1_fs, int(lay.r1_fs))
		var title := str(it.get("text", ""))
		if title in ["微光残剑", "玄铁短刃", "归元短剑"]:
			var badge_w := 14.0 if (XSkinList.T366_V1 and it.get("badge") is Texture2D) else 0.0
			var fit := XSkinList.fit_text(body, title, maxf(16.0, float(lay.max_w) - badge_w), list.font_size, list.min_font_size)
			if str(fit[0]) != title:
				short_bad.append([title, fit, lay.max_w, badge_w, lay.r2_slot, lay.r1_w, end_x0 - x, body.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x])
	var aligned := true
	if r1_rights.size() >= 2:
		var mn := float(r1_rights.min())
		var mx := float(r1_rights.max())
		aligned = (mx - mn) <= 1.0
	check(tag + ".p3_3_short_names_untruncated", short_bad.is_empty(), short_bad)
	check(tag + ".p3_4_right_col_aligned", aligned and min_r1_fs >= 16, [r1_rights, min_r1_fs])


func _find_row_by_name(rows: Array, key: String) -> Dictionary:
	for r in rows:
		if r is Dictionary and str(r.get("text", "")).contains(key):
			return r
	return {}


func _capture_subviewport(fname: String, tianqi: bool, scientific: bool, render_sz: Vector2i, out_sz: Vector2i) -> void:
	var vp := SubViewport.new()
	vp.size = render_sz
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	vp.gui_snap_controls_to_pixels = true
	add_child(vp)
	var eq := await _setup_scene(vp, tianqi, scientific, render_sz)
	for _k in range(4):
		RenderingServer.force_draw(false)
		await _frames(1)
	var img := vp.get_texture().get_image()
	eq.queue_free()
	vp.queue_free()
	await _frames(2)
	if img == null or img.is_empty():
		check("shot_" + fname, false, "empty_image")
		return
	if out_sz != render_sz:
		var canvas := Image.create(out_sz.x, out_sz.y, false, Image.FORMAT_RGBA8)
		canvas.fill(Color(0.035, 0.031, 0.031, 1.0))
		var scale := minf(float(out_sz.x) / float(img.get_width()), float(out_sz.y) / float(img.get_height()))
		var tw := roundi(img.get_width() * scale)
		var th := roundi(img.get_height() * scale)
		img.resize(tw, th, Image.INTERPOLATE_BILINEAR)
		canvas.blit_rect(img, Rect2i(0, 0, tw, th), Vector2i((out_sz.x - tw) / 2, (out_sz.y - th) / 2))
		img = canvas
	var err := img.save_png(out_dir.path_join(fname))
	check("shot_" + fname, err == OK, [fname, err, img.get_width(), img.get_height()])


func _run_shots() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _capture_subviewport("t828_%s_16x9.png" % shot_tag, true, true, Vector2i(1280, 720), Vector2i(1280, 720))
	await _capture_subviewport("t828_%s_20x9.png" % shot_tag, true, true, Vector2i(1600, 720), Vector2i(1600, 720))
	await _capture_subviewport("t828_%s_sci_16x9.png" % shot_tag, false, true, Vector2i(1280, 720), Vector2i(1280, 720))
	await _capture_subviewport("t828_%s_portrait.png" % shot_tag, false, true, Vector2i(1280, 720), Vector2i(720, 1280))


func _run() -> void:
	TestEnv.isolate("xiyou_t828_equip_list_width")
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XUiSkin.touch_override = 0
	if not shots_only:
		await _run_unit_and_layout_checks()
	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _run_shots()
	XUiSkin.FORCE = false
	XUiSkin.motion_override = -1
	XUiSkin.touch_override = -1
	XState.current = null
	await _frames(2)
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
