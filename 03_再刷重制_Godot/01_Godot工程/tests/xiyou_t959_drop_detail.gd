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
	# 1. 全库启封可掉落物逐件巡检 & 与背包装备卡数字逐项一致 & P2-2 极小掉率
	# ----------------------------------------------------------
	var s := XTianqi.start_new_game(3, "jianxian", [9])
	XTianqi.take_pending()
	XState.current = s
	var seen := {}
	var drops := []
	var all_drop_rows := []
	var true_zero_rows := []
	var tiny_lt001_rows := []
	for m in XMapTransfer.maps():
		var mid := int(m.id)
		s.unlocked_maps[mid] = true
		for e in XMapTransfer.preview_enemies(mid):
			for d in XMapTransfer.drops(s, e):
				all_drop_rows.append({"map_id": mid, "enemy_id": int(e.id), "drop": d})
				var raw_r := float(d.get("raw_rate", float(d.rate)))
				var fmt_r := XMapTransfer.format_drop_rate(d)
				if raw_r <= 0.0:
					true_zero_rows.append([mid, int(e.id), int(d.kind), int(d.id), str(d.item.get("name", "")), d.rate, raw_r])
				elif float(d.rate) < 0.005:
					tiny_lt001_rows.append([mid, int(e.id), int(d.kind), int(d.id), str(d.item.get("name", "")), d.rate, raw_r, fmt_r])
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
		# 掉率走共用格式化函数（大于 0 但两位小数舍成 0.00% 时显示 <0.01%）
		var expect_rate := XMapTransfer.format_drop_rate(d)
		if str(m.get("rate_text", "")) != expect_rate or (float(d.get("raw_rate", float(d.rate))) > 0.0 and str(m.get("rate_text", "")) == "0.00%"):
			bad_rate.append([d.kind, d.id, m.rate_text, expect_rate, d.rate, d.get("raw_rate", -1.0)])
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
	# P2-2：全库（未去重）每条掉落的列表与详情掉率文字完全一致，且 raw_rate > 0 永不显示 0.00%
	var bad_all_rate := []
	for row in all_drop_rows:
		var dr: Dictionary = row.drop
		var it2: Dictionary = dr.item
		if it2.is_empty() or str(it2.get("name", "")).strip_edges() == "":
			continue
		var fmt := XMapTransfer.format_drop_rate(dr)
		var m2 := XSkinDropDetail.build_model(dr)
		var cell_lay := XMapTransferScene.fit_drop_cell(it2, dr, 280.0)
		if fmt != str(m2.rate_text) or fmt != str(cell_lay.rate) or (float(dr.get("raw_rate", float(dr.rate))) > 0.0 and fmt == "0.00%"):
			bad_all_rate.append([row.map_id, row.enemy_id, dr.kind, dr.id, fmt, m2.rate_text, cell_lay.rate])
	check("p2_2_all_rows_rate_unified_and_no_zero_str", bad_all_rate.is_empty() and true_zero_rows.is_empty() and tiny_lt001_rows.size() > 0,
		[bad_all_rate.slice(0, 5), true_zero_rows.slice(0, 5), tiny_lt001_rows.size()])
	# 返修 2-1：启封全库面板没有空名行，打敌人 960 不进包空名物品（西游档不动见第 4 节）
	var empty_panel_rows := []
	for row in all_drop_rows:
		var dr0: Dictionary = row.drop
		if str(dr0.item.get("name", "")).strip_edges() == "":
			empty_panel_rows.append([row.map_id, row.enemy_id, dr0.kind, dr0.id])
	var e960_rec := XDB.rec("Enemies", 960)
	var tq_960_drops := XMapTransfer.drops(s, e960_rec)
	var tq_960_has_empty := tq_960_drops.any(func(d): return str(d.item.get("name", "")).strip_edges() == "" or (int(d.kind) == 1 and int(d.id) == 2878))
	check("r2_1_panel_no_empty_name_drops", empty_panel_rows.is_empty() and not tq_960_has_empty,
		[empty_panel_rows.slice(0, 5), tq_960_has_empty])
	var logic960 := XBattleLogic.new()
	logic960.state = s
	var e960 := XEnemy.new().setup(960, s.difficulty)
	var ch960 := logic960.drop_chances(e960)
	var ch960_all := logic960.drop_chances(e960, true)
	var bad_ch960 := (ch960 + ch960_all).filter(func(c):
		var tbl := "Items" if int(c.kind) == 1 else ("Weapons" if int(c.kind) == 2 else "Armors")
		return str(XDB.rec(tbl, int(c.id)).get("name", "")).strip_edges() == "" or (int(c.kind) == 1 and int(c.id) == 2878))
	var rolled960 := logic960._roll_drops(e960)
	logic960.gain_drops(rolled960)
	var bag_empty_items := s.items.keys().filter(func(k): return int(s.items[k]) > 0 and str(XDB.rec("Items", int(k)).get("name", "")).strip_edges() == "")
	check("r2_1_battle_960_no_empty_drop_in_bag",
		bad_ch960.is_empty() and not XTianqiDrop.row_open(s, 1, 2878, 0.00001, true, 960)
		and s.item_count(2878) == 0 and bag_empty_items.is_empty(),
		[bad_ch960, s.item_count(2878), bag_empty_items])
	# 返修 2-2：技能 1014（弯引号“防御”）、2767（直引号"必中"）、2358/2430（无引号防御效果）可点词恢复；5343/5344「暴击率」与 2358「防御按攻防比例结算」不误标
	var r2_skill_missing := []
	var sp1014 := XTianqiStateTip.find_spans("复活队友，并为该队友施加一回合的“防御”状态", XTianqiStateTip.extract_hints(XDB.rec("Skills", 1014)))
	if not sp1014.any(func(sp): return int(sp.state_id) == 2 and str(sp.name) == "防御"):
		r2_skill_missing.append([1014, 2, "防御"])
	for pair in [[2767, 527, "必中"], [2358, 235, "防御"], [2430, 235, "防御"]]:
		var sk := XDB.rec("Skills", int(pair[0]))
		var sk_cd := XHelpCard.skin_card_data(XHelpCard.content(sk, "skill"), sk, null)
		var sk_hints := XTianqiStateTip.extract_hints(sk)
		var matched := false
		for ln in _collect_texts(sk_cd):
			for sp in XTianqiStateTip.find_spans(XStatText.show(ln), sk_hints):
				if int(sp.state_id) == int(pair[1]) and str(sp.name) == str(pair[2]):
					matched = true
					break
			if matched:
				break
		if not matched:
			r2_skill_missing.append(pair)
	var no_5343 := XTianqiStateTip.find_spans("使用：进入战斗后所有敌人暴击率-50%，持续 3 回合", XTianqiStateTip.extract_hints(XDB.rec("Skills", 5343))).is_empty()
	var no_5344 := XTianqiStateTip.find_spans("使用：进入战斗后所有队友暴击率 +100%，持续 3 回合", XTianqiStateTip.extract_hints(XDB.rec("Skills", 5344))).is_empty()
	var no_def_formula := XTianqiStateTip.find_spans("基础伤害：700+己·物理攻击x7；防御按攻防比例结算", XTianqiStateTip.extract_hints(XDB.rec("Skills", 2358))).is_empty()
	check("r2_2_skills_restored_and_no_false_hits", r2_skill_missing.is_empty() and no_5343 and no_5344 and no_def_formula,
		[r2_skill_missing, no_5343, no_5344, no_def_formula])
	# P2-2 反证：旧格式 "%.2f%%" 会把极小正掉率显示成 "0.00%"，共用函数返回 "<0.01%"；真 0 才返回 "0.00%"
	var cp2_tiny0 := {"rate": 0.0, "raw_rate": 0.00011}
	var cp2_tiny2 := {"rate": 0.002, "raw_rate": 0.002}
	var cp2_zero := {"rate": 0.0, "raw_rate": 0.0}
	check("p2_2_counterproof_tiny_vs_old_fmt",
		("%.2f%%" % float(cp2_tiny0.rate)) == "0.00%" and ("%.2f%%" % float(cp2_tiny2.rate)) == "0.00%"
		and XMapTransfer.format_drop_rate(cp2_tiny0) == "<0.01%" and XMapTransfer.format_drop_rate(cp2_tiny2) == "<0.01%"
		and XMapTransfer.format_drop_rate(cp2_zero) == "0.00%",
		[XMapTransfer.format_drop_rate(cp2_tiny0), XMapTransfer.format_drop_rate(cp2_tiny2), XMapTransfer.format_drop_rate(cp2_zero)])
	# 特别检查游侠将军护手 480（Kyo 附图用例）与全库掉落列表名字不压掉率（电脑 1280 与手机 1560）
	var ranger_drop := {"kind": 3, "id": 480, "type": "Armor", "rate": 5.551, "raw_rate": 5.551, "item": XDB.rec("Armors", 480)}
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
			var lay := XMapTransferScene.fit_drop_cell(it, d, dw)
			if float(lay.name_x) + float(lay.name_w) > float(lay.rate_x) - 6.0 or float(lay.rate_x) + float(lay.rate_w) > dw - 3.5:
				list_overlap.append([vw, it.name, lay, dw])
	check("drop_list_no_overlap_pc_mobile", list_overlap.is_empty(), list_overlap.slice(0, 6))
	# 极光剑一状态 hints 包含 770 陨星与 774 无轩（PushsubState）
	var w4002_hints := XTianqiStateTip.extract_hints(XGear.template("weapon", 4002))
	check("aurora_hints_include_770_774", w4002_hints.has(770) and w4002_hints.has(774), w4002_hints)
	# P3-1：魔刀-地域烙印(1659) 普攻「必中」不误标（加引号的「必中」仍可标）；格拉墨,神怒宝剑(1415/1498) 背景故事「神怒」不误标
	var w1659_tpl := XGear.template("weapon", 1659)
	var w1659_hints := XTianqiStateTip.extract_hints(w1659_tpl)
	var w1659_atk_spans := XTianqiStateTip.find_spans("每次 3 段物理伤害，必中", w1659_hints)
	var w1659_quoted_spans := XTianqiStateTip.find_spans("随机一名敌人附加「必中」", w1659_hints)
	check("p3_1_w1659_no_bare_bizhong",
		w1659_hints.has(527) and w1659_atk_spans.is_empty() and w1659_quoted_spans.size() == 1 and int(w1659_quoted_spans[0].state_id) == 527,
		[w1659_hints, w1659_atk_spans, w1659_quoted_spans])
	# P3-1 反证：若背景故事不跳过扫描，find_spans("这把宝剑所指之处便会降下神怒！", [248]) 确实会命中 248；跳过后卡片和展开页均零误标
	var cp4_flavor_raw := XTianqiStateTip.find_spans("这把宝剑所指之处便会降下神怒！", [248])
	check("p3_1_counterproof_flavor_would_hit", cp4_flavor_raw.size() == 1 and int(cp4_flavor_raw[0].state_id) == 248, cp4_flavor_raw)
	for wid in [1415, 1498]:
		var wtpl := XGear.template("weapon", wid)
		var gdet := XSkinGearDetail.new()
		gdet.position = Vector2(200, 60)
		gdet.size = Vector2(860, 600)
		add_child(gdet)
		await frames(1)
		gdet.size = Vector2(860, 601)
		await frames(1)
		gdet.set_data(wtpl, null, null, false)
		await frames(3)
		var g_hits := gdet.state_hits().filter(func(h): return int(h.state_id) == 248)
		var frows := XTianqiGearCard.flat_rows(wtpl, null).filter(func(r): return bool(r.get("flavor", false)))
		check("p3_1_w%d_gear_detail_no_flavor_hit" % wid, g_hits.size() == 1 and frows.size() >= 1, [g_hits, frows])
		gdet.queue_free()
		await frames(1)
		var c1415 := XSkinCard.new()
		c1415.embed = true
		c1415.size = Vector2(560, 800)
		add_child(c1415)
		c1415.setup(XSkinDropDetail.build_model({"kind": 2, "id": wid, "type": "Weapon", "rate": 1.0, "raw_rate": 1.0, "item": XDB.rec("Weapons", wid)}).card_data)
		c1415.refresh_embed()
		await frames(3)
		var c_hits := c1415.state_hits().filter(func(h): return int(h.state_id) == 248)
		check("p3_1_w%d_drop_card_no_flavor_hit" % wid, c_hits.size() == 1, c_hits)
		c1415.queue_free()
		await frames(1)
	var c1659 := XSkinCard.new()
	c1659.embed = true
	c1659.size = Vector2(560, 800)
	add_child(c1659)
	c1659.setup(XSkinDropDetail.build_model({"kind": 2, "id": 1659, "type": "Weapon", "rate": 1.0, "raw_rate": 1.0, "item": XDB.rec("Weapons", 1659)}).card_data)
	c1659.refresh_embed()
	await frames(3)
	var c1659_hits := c1659.state_hits().filter(func(h): return int(h.state_id) == 527)
	# 魔刀-地域烙印：仅「开场」带引号的「必中」命中 1 次，普攻行裸词「必中」不再误标（修前为 2 次）
	check("p3_1_w1659_card_only_quoted_hit", c1659_hits.size() == 1, c1659_hits)
	c1659.queue_free()
	await frames(1)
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
	# 2a-2. P2-3：在顶部 scroll==0 时按 I 进入状态焦点并步进到最底部的「无轩」(774)，自动滚进可视区且确定可弹出说明，再回到首项滚回可视区
	dp.scroll_by(-99999.0)
	await frames(3)
	var all_hits := dp.card.state_hits()
	var idx_774 := all_hits.find_custom(func(x): return int(x.state_id) == 774)
	check("p2_3_all_state_hits_collected", all_hits.size() >= 2 and idx_774 >= 0 and dp.card.scroll <= 0.5, [all_hits.size(), idx_774, dp.card.scroll])
	_send_key(KEY_I)
	await frames(2)
	check("p2_3_enter_state_focus", dp.card.state_focus() == 0, dp.card.state_focus())
	for _step in idx_774:
		_send_action("ui_down")
		await frames(2)
	await frames(2)
	var cur_hits := dp.card.state_hits()
	var f_idx := dp.card.state_focus()
	var f_rect: Rect2 = cur_hits[f_idx].rect if (f_idx >= 0 and f_idx < cur_hits.size()) else Rect2()
	check("p2_3_kb_focus_scrolls_bottom_into_view",
		f_idx == idx_774 and dp.card.scroll > 50.0 and f_rect.position.y >= 0.0 and f_rect.end.y <= dp.card.size.y,
		[f_idx, idx_774, dp.card.scroll, f_rect, dp.card.size])
	_send_action("ui_accept")
	await frames(3)
	var pop_r774 := dp.card.state_popup_rect()
	check("p2_3_kb_accept_opens_focused_state",
		dp.card.open_state_id() == 774 and pop_r774.size.x > 100.0 and pop_r774.position.y >= 0.0 and pop_r774.end.y <= vs.y,
		[dp.card.open_state_id(), pop_r774, vs])
	_send_action("ui_cancel")
	await frames(2)
	check("p2_3_cancel_closes_popup_keeps_detail", dp.card.open_state_id() == 0 and page.mode == "detail" and dp.visible, [dp.card.open_state_id(), page.mode])
	# 继续按 ui_down 绕回第 0 项，确认自动滚回上方可视区
	for _step2 in (cur_hits.size() - idx_774):
		_send_action("ui_down")
		await frames(2)
	await frames(2)
	var f0_hits := dp.card.state_hits()
	var f0_rect: Rect2 = f0_hits[0].rect if not f0_hits.is_empty() else Rect2()
	check("p2_3_kb_focus_wraps_and_scrolls_back",
		dp.card.state_focus() == 0 and f0_rect.position.y >= 0.0 and f0_rect.end.y <= dp.card.size.y,
		[dp.card.state_focus(), dp.card.scroll, f0_rect, dp.card.size])
	_send_action("ui_cancel")
	await frames(2)
	check("p2_3_cancel_exits_focus_keeps_detail", dp.card.state_focus() == -1 and page.mode == "detail" and dp.visible, [dp.card.state_focus(), page.mode])
	# 手柄 R3 进入状态焦点并步进
	var r3 := InputEventJoypadButton.new()
	r3.button_index = JOY_BUTTON_RIGHT_STICK
	r3.pressed = true
	Input.parse_input_event(r3)
	var r3u := InputEventJoypadButton.new()
	r3u.button_index = JOY_BUTTON_RIGHT_STICK
	r3u.pressed = false
	Input.parse_input_event(r3u)
	await frames(2)
	var pad_entered := dp.card.state_focus() == 0
	dp.card.step_state_focus(-1)  # 反向一步跳到末尾状态（同样滚进可视区）
	await frames(2)
	var p_hits := dp.card.state_hits()
	var p_idx := dp.card.state_focus()
	var p_rect: Rect2 = p_hits[p_idx].rect if (p_idx >= 0 and p_idx < p_hits.size()) else Rect2()
	check("p2_3_gamepad_focus_scrolls_into_view",
		pad_entered and p_idx == p_hits.size() - 1 and dp.card.scroll > 50.0 and p_rect.position.y >= 0.0 and p_rect.end.y <= dp.card.size.y,
		[pad_entered, p_idx, dp.card.scroll, p_rect, dp.card.size])
	dp.card.focus_state(-1)
	await frames(2)
	# 2a-3. 滚到底后验证「陨星」「无轩」均进入 state_hits 且真实点击可弹出说明小弹窗，按取消先只关小弹窗不关掉落详情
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
	# 3. 实机截图（电脑 1280×720 & 手机横屏 2340×1080 + 改前改后并排 + 背包/战斗状态弹窗 + 极小掉率）
	#    & 启封状态弹窗不透明断言 / 西游档保持半透 & P2-1 非嵌入卡边缘断言
	# ----------------------------------------------------------
	if windowed():
		await _check_state_popup_opacity(s)
		await _check_p2_1_xiyou_card_boundary()
		await _shoot_all(s)
		await _shoot_bag_and_battle_popups(s)
	# ----------------------------------------------------------
	# 4. 西游档零变动验证（headless 查状态，windowed 逐像素比对 diff==0）
	# ----------------------------------------------------------
	XUiSkin.FORCE = false
	var xs := XState.new_game(3, 1, [8, 10, 9])
	xs.map_id = 4
	xs.unlocked_maps[5] = true
	xs.unlocked_maps[10] = true
	XState.current = xs
	# 返修 2-1 西游档不动确认：敌人 960 原表行在西游档不被启封空名过滤拦截
	var xy_960_keeps_2878 := XMapTransfer.drops(xs, XDB.rec("Enemies", 960)).any(func(d): return int(d.kind) == 1 and int(d.id) == 2878)
	check("r2_1_xiyou_unchanged_960", xy_960_keeps_2878 and XTianqiDrop.row_open(xs, 1, 2878, 0.00001, true, 960))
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
		# 电脑端再截：极小掉率 <0.01% 实拍 + 两张改前改后并排对比
		if str(env[0]) == "pc":
			if _select_drop_on_map(pg, 185, 1, 2530):
				var img_tiny_list := await _capture()
				_save_img(img_tiny_list, "pc_10a_极小掉率列表_肝帝之地.jpg")
				pg.open_detail()
				await frames(4)
				var img_tiny := await _capture()
				_save_img(img_tiny, "pc_10_极小掉率_人道意志碎片.jpg")
				pg.close_detail()
				await frames(2)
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


func _rect_pixel_diff(a: Image, b: Image, r: Rect2i) -> int:
	var n := 0
	var x0 := clampi(r.position.x, 0, mini(a.get_width(), b.get_width()))
	var y0 := clampi(r.position.y, 0, mini(a.get_height(), b.get_height()))
	var x1 := clampi(r.end.x, 0, mini(a.get_width(), b.get_width()))
	var y1 := clampi(r.end.y, 0, mini(a.get_height(), b.get_height()))
	for y in range(y0, y1):
		for x in range(x0, x1):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				n += 1
	return n


## 验收 5：启封状态说明弹窗底完全不透明（背后黑/白切换，弹窗内 0 像素变化）；西游档保持原样半透（>0 像素变化）
func _check_state_popup_opacity(s: XState) -> void:
	XUiSkin.touch_override = 0
	await _set_win(1280, 720)
	XState.current = s
	XUiSkin.FORCE = true
	var root := Control.new()
	root.size = Vector2(1280, 720)
	add_child(root)
	var card := XSkinCard.new()
	card.position = Vector2(420, 120)
	card.size = Vector2(420, 360)
	root.add_child(card)
	card.setup({"title": "测试", "sections": []})
	await frames(2)
	var opened := card.open_state_popup(770, Rect2(20, 40, 80, 24), false)
	await frames(3)
	var pr := card.state_popup_rect()
	var back := ColorRect.new()
	back.position = pr.position - Vector2(20, 20)
	back.size = pr.size + Vector2(40, 40)
	back.z_index = 35
	back.color = Color.BLACK
	root.add_child(back)
	await frames(3)
	var img_tq_dark := await _capture()
	back.color = Color.WHITE
	await frames(3)
	var img_tq_light := await _capture()
	var inner := Rect2i(int(pr.position.x + 12), int(pr.position.y + 12), int(pr.size.x - 24), int(pr.size.y - 24))
	var diff_tq := _rect_pixel_diff(img_tq_dark, img_tq_light, inner)
	check("p5_tianqi_state_popup_opaque", opened and inner.size.x > 80 and diff_tq == 0, [opened, inner, diff_tq])
	# 西游档（XTianqi.active == false）重绘同一弹窗：保持原 94% draw_float_s3 半透，不做实底覆盖
	var xs := XState.new_game(3, 1, [8, 10, 9])
	XState.current = xs
	back.color = Color.BLACK
	card._state_popup.queue_redraw()
	await frames(3)
	var img_xy_dark := await _capture()
	back.color = Color.WHITE
	card._state_popup.queue_redraw()
	await frames(3)
	var img_xy_light := await _capture()
	var diff_xy := _rect_pixel_diff(img_xy_dark, img_xy_light, inner)
	check("p5_xiyou_state_popup_unchanged", diff_xy > 500, [inner, diff_xy])
	XState.current = s
	root.queue_free()
	await frames(3)


## 验收 1（P2-1）：非嵌入西游卡的带标题小节，va 仍在 +4 之前的分隔线高度取值
func _check_p2_1_xiyou_card_boundary() -> void:
	var xs := XState.new_game(3, 1, [8, 10, 9])
	XState.current = xs
	XUiSkin.FORCE = true
	var root := Control.new()
	root.size = Vector2(1280, 720)
	add_child(root)
	var card := XSkinCard.new()
	card.position = Vector2(120, 80)
	card.size = Vector2(360, 260)
	card.fold = true
	root.add_child(card)
	var rows := []
	for i in 48:
		rows.append({"text": "第 %d 行说明内容用于触发展开滚动测试" % (i + 1)})
	card.setup({
		"title": "西游边界测试卡",
		"subtitle": "防具 · 护手",
		"sections": [
			{"title": "第一小节", "rows": rows.slice(0, 4)},
			{"title": "第二小节标题", "rows": rows},
		],
	})
	await frames(3)
	card.set_expanded(true)
	await frames(3)
	# 量出「第二小节标题」在未滚动时的分隔线起始 y_div（dry 模式不画）
	var y_before_sec2 := card._body(card._sheet, card.pad, card.pad, card._sheet.size.x - card.pad * 2.0, INF, true)
	# 用只含第一小节的 dry 测量算出第二小节分隔线精确位置
	var saved_secs := card.sections
	card.sections = [saved_secs[0]]
	var y_end_sec1 := card._body(card._sheet, card.pad, card.pad, card._sheet.size.x - card.pad * 2.0, INF, true)
	card.sections = saved_secs
	var y_div2 := y_end_sec1 + 6.0  # 第二小节的分隔线 y（在 y += 6 之后、y += 4 之前）
	# 把 scroll 设到让 y_div2 - scroll == pad - 3.5（即 _top_cut - 3.5）：
	# 原版/修后：va = _vis(_top_cut - 3.5) == 0.0（不画金色竖条和标题）
	# 坏版（挪到 +4 后）：va = _vis(_top_cut + 0.5) == 1.0（会画金色竖条和标题）
	var target_scroll := y_div2 - (card.pad - 3.5)
	card.scroll = clampf(target_scroll, 0.0, card._max_scroll)
	card._sheet.queue_redraw()
	await frames(3)
	var img_hidden := await _capture()
	# 往回滚 5px 让 y_div2 - scroll == pad + 1.5：va == 1.0，此时应当画出金色竖条和标题
	card.scroll = clampf(target_scroll - 5.0, 0.0, card._max_scroll)
	card._sheet.queue_redraw()
	await frames(3)
	var img_shown := await _capture()
	var sr := card._sheet.get_global_rect()
	var band := Rect2i(int(sr.position.x + card.pad - 2), int(sr.position.y + card.pad - 2), 140, 28)
	var gold_hidden := 0
	var gold_shown := 0
	for py in range(band.position.y, band.end.y):
		for px in range(band.position.x, band.end.x):
			var c0 := img_hidden.get_pixel(px, py)
			if c0.r > 0.55 and c0.g > 0.42 and c0.b < 0.40:
				gold_hidden += 1
			var c1 := img_shown.get_pixel(px, py)
			if c1.r > 0.55 and c1.g > 0.42 and c1.b < 0.40:
				gold_shown += 1
	check("p2_1_xiyou_card_va_at_divider_y", y_before_sec2 > y_end_sec1 and card._max_scroll > target_scroll and gold_hidden == 0 and gold_shown > 25,
		[y_div2, target_scroll, card._max_scroll, gold_hidden, gold_shown])
	root.queue_free()
	await frames(3)


## 验收 5 截图：启封背包状态弹窗 + 启封战斗状态弹窗（1280×720）
func _shoot_bag_and_battle_popups(s: XState) -> void:
	XUiSkin.touch_override = 0
	await _set_win(1280, 720)
	XState.current = s
	XUiSkin.FORCE = true
	# 1) 背包状态弹窗（XItemScene -> 武器 -> 格拉墨,神怒宝剑 1415，同时展示不透弹窗＋背景故事不误标）
	var saved_gear := s.gear.duplicate(true)
	var saved_party := s.party.duplicate()
	if s.party.is_empty():
		s.party = [9]
	s.gear.clear()
	for wid in [1415, 4002, 1659]:
		var g := XGear.create("weapon", wid, s)
		g["instanceId"] = "t959_bag_%d" % wid
		s.gear.append(g)
	var bag := XItemScene.new()
	add_child(bag)
	await frames(5)
	bag._cat = 2  # 武器页
	bag._refresh()
	bag._ok()
	await frames(4)
	var bag_card: XSkinCard = bag.skin.card if (bag.skin != null and bag.skin.card != null) else null
	if bag_card != null:
		for _step in 6:
			if bag_card.title.contains("格拉墨"):
				break
			_send_action("ui_down")
			await frames(3)
	var bag_opened := false
	if bag_card != null:
		var bhits := bag_card.state_hits()
		if not bhits.is_empty():
			var bh: Dictionary = bhits[0]
			bag_opened = bag_card.open_state_popup(int(bh.state_id), bh.rect, false, str(bh.get("turns_override", "")))
			await frames(4)
	check("p5_bag_state_popup_shot", bag_opened and bag_card != null and bag_card.open_state_id() > 0, [bag_opened, bag_card.title if bag_card != null else "", bag_card.state_hits() if bag_card != null else []])
	var img_bag := await _capture()
	_save_img(img_bag, "pc_08_背包状态弹窗.jpg")
	bag.queue_free()
	s.gear = saved_gear
	s.party = saved_party
	await frames(4)
	# 2) 战斗状态弹窗（XBattleScene -> 技能说明卡 -> 打开状态说明弹窗）
	var bs := XTianqi.start_new_game(3, "jianxian", [9])
	XTianqi.take_pending()
	bs.party = [2]
	var a2 := bs.actor(2)
	a2.change_level(60)
	if not a2.skill_ids.has(504):
		a2.skill_ids.append(504)
	a2.mp = a2.mmp
	XState.current = bs
	XMessageBox.auto = true
	var b := XBattleScene.new()
	b.setup(2, true, false, XDB.map(5))
	add_child(b)
	for _i in 600:
		if b.cmd_win != null:
			break
		await get_tree().process_frame
	XMessageBox.auto = false
	await frames(6)
	if b.cmd_win != null:
		b.cmd_win.active = false
		b.cmd_win.visible = false
	XSkinBattle.help_open = true
	var blist: Array = b.logic.battle_skills(a2).filter(func(x): return int(x.stypeId) == int(XDB.rec("Skills", 504).stypeId))
	b._active = a2
	b._pick_from_list(a2, blist, false, maxi(0, blist.find_custom(func(x): return int(x.id) == 504)))
	await frames(6)
	var bcard: XSkinCard = b.help_card.skin_card if b.help_card != null else null
	var bat_opened := false
	if bcard != null and not bcard.state_hits().is_empty():
		var h0: Dictionary = bcard.state_hits()[0]
		bat_opened = bcard.open_state_popup(int(h0.state_id), h0.rect, false, str(h0.get("turns_override", "")))
		await frames(4)
	check("p5_battle_state_popup_shot", bat_opened and bcard != null and bcard.open_state_id() > 0, [bat_opened, bcard.state_hits() if bcard != null else []])
	var img_bat := await _capture()
	_save_img(img_bat, "pc_09_战斗状态弹窗.jpg")
	b.queue_free()
	XState.current = s
	await frames(4)
