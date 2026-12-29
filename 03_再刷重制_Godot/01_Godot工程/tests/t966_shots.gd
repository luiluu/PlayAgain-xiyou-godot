extends Node
## T966 实机截图脚本（静默运行）：
##   占槽.py --label t966 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/t966_shots.tscn -- --out=<目录>
## 加 --r3 只截背包检索、新皮肤宝珠卡、仓库取出和原版界面的宝珠说明（老宝珠、水族各一张）。

const TestEnv := preload("res://tests/xiyou_test_env.gd")

var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 8) -> void:
	for i in range(n):
		await get_tree().process_frame


func _save(fname: String) -> void:
	XSkinNoticeLane.reset()
	for n in get_tree().root.get_children():
		if n is XToast or n is XAchievementPopup:
			n.queue_free()
	await _frames(8)
	RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var p := out_dir.path_join(fname)
	var err := get_viewport().get_texture().get_image().save_png(p)
	print("SHOT ", fname, " err=", err, " size=", get_viewport().get_texture().get_image().get_size())


func _make_state() -> XState:
	TestEnv.isolate("t966_shots")
	var s := XTianqi.start_new_game(3, "zhengdao", [21, 14, 55])
	XTianqi.take_pending()
	s.orb_seed = 966123
	s.set_variable(20, 31)
	s.party.clear()
	s.battle_slots = [0, 0, 0, 0, 0]
	var ids := [21, 14, 55]
	for i in ids.size():
		XTianqi._joining = true
		s.add_actor(ids[i])
		XTianqi._joining = false
		s.battle_slots[i] = ids[i]
		s.actor(ids[i])._lv = 80
		s.actor(ids[i]).recover_all()
	s.rearrange_actors()
	s.map_id = 0
	s.orb_state = {"n": {}, "returns": {}, "inbox": {}, "recent": []}
	s.items = {}
	s.gain_item(3031, 3)  # 神秘珠·原初
	s.gain_item(3030, 2)  # 神秘珠·圣封
	s.gain_item(3029, 4)  # 神秘珠·深藏
	s.gain_item(2531, 120) # 宝珠残片
	s.gain_item(2947, 1)  # 斩铁·裂纹
	s.gain_item(2948, 1)  # 斩铁·粗粝
	s.gain_item(2949, 1)  # 斩铁·明净
	s.gain_item(2950, 1)  # 斩铁·无瑕
	s.gain_item(2951, 2)  # 斩铁·神耀
	s.gain_item(2981, 2)  # 秘瞳·神耀
	s.gain_item(3026, 2)  # 棱镜·神耀
	s.gain_item(3303, 1)  # 深潮·明净
	s.gain_item(3310, 1)  # 暴风眼·神耀
	s.gain_item(2956, 1)  # 炼狱火·神耀
	s.gain_item(2996, 1)  # 慈悲露·神耀
	s.gain_item(3016, 1)  # 残影步·神耀
	XState._become_current(s)
	return s


func _set_size(sz: Vector2i) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.size = sz
	DisplayServer.window_set_size(sz)
	await _frames(10)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	XMessageBox.auto = true
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XSkinMenuTreePage.ENABLED = true
	await _set_size(Vector2i(1280, 720))

	var s := _make_state()
	if "--r3" in OS.get_cmdline_user_args():
		await _r3_shots(s)
		get_tree().quit.call_deferred(0)
		return

	# 1) 宝珠坊首页
	var shop := XOrbShop.new()
	add_child(shop)
	await _frames(8)
	await _save("01_orb_shop_home.png")

	# 2) 共鸣图谱（铁岩盾详情页 ＋ 十套里文字最长的一套：圣岩重誓）
	var t := shop.tree
	t.index = t.rows.find_custom(func(r): return r.label == "共鸣图谱与当前配装")
	t.ok()
	await _frames(6)
	t.index = 3  # 铁岩盾（index 3）
	t.ok()
	await _frames(6)
	await _save("02_orb_set_guide.png")
	t.cancel()
	await _frames(4)
	t.index = 8  # 圣岩重誓（十套里文字最长的一套）
	t.ok()
	await _frames(6)
	await _save("08_longest_set.png")
	shop.queue_free()
	await _frames(4)

	# 3) 神秘珠鉴定结果（鉴定 3031 神秘珠·原初）
	shop = XOrbShop.new()
	add_child(shop)
	await _frames(6)
	t = shop.tree
	t.index = t.rows.find_custom(func(r): return r.label == "鉴定神秘珠")
	t.ok()
	await _frames(4)
	var id_label := XOrbs.item_name(3031) + " ×3"
	t.index = t.rows.find_custom(func(r): return r.label == id_label)
	t.ok()
	await _frames(4)
	t.index = 0  # 鉴定 1 枚
	t.ok()
	await _frames(4)
	t.index = 0  # 确认鉴定 1 枚
	t.ok()
	await _frames(6)
	await _save("05_identify_result.png")
	shop.queue_free()
	await _frames(4)

	# 4) 背包宝珠说明（2951 斩铁·神耀 ＋ 最长名字 3310 暴风眼·神耀 两列无省略号）
	var bag := XItemScene.new()
	add_child(bag)
	await _frames(8)
	bag._cat = 0  # 物品
	bag._mode = "list"
	bag._refresh()
	await _frames(6)
	var entries := bag.entries()
	for idx in entries.size():
		if int(entries[idx].rec.get("id", 0)) == 2951:
			bag._index = idx
			break
	bag._refresh()
	await _frames(8)
	await _save("03_bag_orb_card.png")
	for idx in entries.size():
		if int(entries[idx].rec.get("id", 0)) == 3310:
			bag._index = idx
			break
	bag._refresh()
	await _frames(8)
	await _save("07_bag_longest_orb.png")
	bag.queue_free()
	await _frames(4)

	# 5) 装备镶孔（3孔武器镶入 2951/2981/3026 触发 裂魔刃 3件·神耀，打开动作菜单显示插槽行）
	var w := XGear.create("weapon", 1415, s)
	s.register_gear(w, "t966_shot")
	w["augmentSlots"] = [XOrbs.WEAPON_TYPE, XOrbs.WEAPON_TYPE, XOrbs.WEAPON_TYPE]
	w["augmentSlotEnable"] = [true, true, true]
	w["augmentSlotItems"] = [XOrbs.NONE, XOrbs.NONE, XOrbs.NONE]
	for gid in [2951, 2981, 3026]:
		XOrbs.apply(w, XDB.rec("Items", gid), [2951, 2981, 3026].find(gid), s)
	s.actor(21).equips[0] = w
	s.actor(21).refresh_passive()

	var bag2 := XItemScene.new()
	add_child(bag2)
	await _frames(8)
	bag2._cat = 2  # 武器
	bag2._mode = "list"
	bag2._refresh()
	await _frames(6)
	var w_entries := bag2.entries()
	for idx in w_entries.size():
		if is_same(w_entries[idx].rec, w):
			bag2._index = idx
			break
	bag2._refresh()
	await _frames(6)
	bag2._click_ok()  # 进入 action 菜单显示 武器宝珠: 宝珠·...
	await _frames(8)
	await _save("04_equip_sockets.png")
	bag2.queue_free()
	await _frames(4)

	# 6) 手机宽度（1000×450，20:9）共鸣图谱：确保字不挤出框
	await _set_size(Vector2i(1000, 450))
	shop = XOrbShop.new()
	add_child(shop)
	await _frames(8)
	t = shop.tree
	t.index = t.rows.find_custom(func(r): return r.label == "共鸣图谱与当前配装")
	t.ok()
	await _frames(6)
	t.index = 3
	t.ok()
	await _frames(8)
	await _save("06_mobile_orb_set.png")
	shop.queue_free()
	await _frames(4)

	# 7) 五阶五色黑底并排展示图（QUALITY[1..5]：裂纹/粗粝/明净/无瑕/神耀）
	await _set_size(Vector2i(1280, 720))
	var board := ColorRect.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.color = XUiSkin.bg_c()
	var sw_panel := _make_five_color_panel()
	board.add_child(sw_panel)
	add_child(board)
	await _frames(6)
	await _save("09_five_tier_colors.png")
	board.queue_free()
	await _frames(4)

	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)


func _r3_shots(s: XState) -> void:
	var bag := XItemScene.new()
	add_child(bag)
	bag._mode = "list"
	bag._refresh()
	await _frames()
	var search := InputEventKey.new()
	search.pressed = true
	search.physical_keycode = KEY_X
	bag._unhandled_input(search)
	await _frames()
	bag.orb_search.edit.text = "神耀"
	bag.orb_search.edit.text_submitted.emit(bag.orb_search.edit.text)
	await _save("10_bag_orb_search.png")
	bag.queue_free()
	await _frames()

	bag = XItemScene.new()
	add_child(bag)
	bag._mode = "list"
	bag._index = bag.entries().find_custom(func(e): return int(e.rec.id) == 2951)
	bag._refresh()
	await _save("03_bag_orb_card.png")
	bag.queue_free()
	await _frames()

	XWarehouse.create(s, "<装备道具仓库:30>")
	for id in [2947, 2956, 2951, 2949, 2948, 2950]:
		XWarehouse.deposit(s, "item", XDB.rec("Items", id))
	var warehouse := XWarehouseScene.new()
	add_child(warehouse)
	warehouse.mode = "list"
	warehouse.index = 0
	warehouse._refresh()
	await _save("11_warehouse_withdraw.png")
	warehouse.queue_free()
	await _frames()

	XUiSkin.ENABLED = false
	var legacy := XItemScene.new()
	add_child(legacy)
	legacy._mode = "list"
	legacy._index = legacy.entries().find_custom(func(e): return int(e.rec.id) == 2951)
	legacy._refresh()
	await _save("12_legacy_orb_hover.png")
	legacy._index = legacy.entries().find_custom(func(e): return int(e.rec.id) == 3303)
	legacy._refresh()
	await _save("13_legacy_water_hover.png")
	legacy.queue_free()


func _make_five_color_panel() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.draw.connect(func() -> void:
		var box := Rect2(120, 120, 1040, 480)
		var sb := StyleBoxFlat.new()
		sb.bg_color = XUiSkin.panel_c()
		sb.border_color = Color(XUiSkin.line_c(), 0.45)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(14)
		c.draw_style_box(sb, box)
		var title_f := XUiSkin.font("title")
		var body_f := XUiSkin.font("body")
		XUiSkin.ds(c, title_f, Vector2(160, 180), "启封宝珠五阶品质色并排对比（QUALITY[1..5]）", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, XUiSkin.GOLD)
		var cfg := XOrbs.config()
		var tiers := ["裂纹", "粗粝", "明净", "无瑕", "神耀"]
		for r in range(5):
			var col := XOrbs.tier_color(r + 1)
			var y := 240.0 + float(r) * 64.0
			var row_bg := Rect2(160, y - 8, 960, 48)
			var rsb := StyleBoxFlat.new()
			rsb.bg_color = XUiSkin.panel_low_c()
			rsb.set_corner_radius_all(8)
			c.draw_style_box(rsb, row_bg)
			var tex := XUiSkin.icon(2429)
			if tex != null:
				c.draw_texture_rect(tex, Rect2(176, y, 32, 32), false)
			var hex := "#" + col.to_html(false)
			XUiSkin.ds(c, body_f, Vector2(224, y + 24), "第 %d 阶 · %s" % [r + 1, tiers[r]], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)
			XUiSkin.ds(c, body_f, Vector2(420, y + 24), "斩铁　黑岩　秘瞳　炼狱火　暴风眼", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, col)
			XUiSkin.ds(c, body_f, Vector2(900, y + 24), "QUALITY[%d] %s" % [r + 1, hex], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, XUiSkin.TEXT_2)
	)
	return c
