extends Node
## 工具（不是专项）：T772 异化工坊「武器词条吸取」截图。要真窗口：
##   godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t772_shots.tscn -- --out=<目录>
## 拍：吸取页（没选条／选了条）、吸取确认弹窗、重铸吸取来的条的弹窗、七条词条的装备牌。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 20) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _tq_state(line := "plague") -> XState:
	var ids := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 4)
	var s := XTianqi.start_new_game(3, "jianxian", ids)
	XTianqi.take_pending()
	for id in ids:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 0
	XState.current = s
	if line != "":
		s.flags.tianqi["line"] = line
	return s


func _full_state() -> XState:
	var s := _tq_state()
	s.gain_item(XAlienation.stone_id(), 3)
	s.gain_item(XAlienation.energy_id(), 26)
	s.gold = 500000
	var i: Dictionary = XTianqiAlienGear.create(s, "armor", 52, "plague", "huaxing", "mimic").ok
	s.gear.append(i)
	var j: Dictionary = XTianqiAlienGear.create(s, "weapon", 5, "plague", "shigu", "insulation").ok
	if j.has("instanceId"):
		s.gear.append(j)
	XTianqiAlienGear.add_core(s, "plague", "insulation", "shigu", "test")
	s.gain_gear("armor", 53, 1)
	s.gain_gear("armor", 54, 1)
	var wid := 0
	for r in XDB.table("Weapons"):
		if wid == 0 and r is Dictionary and str(r.get("name", "")) != "":
			var tpl := XGear.template("weapon", int(r.id))
			if XQuality.grade(tpl) == 6 and XTianqiAffixRoll.tier_of(tpl) == 4 and not XEquipment.is_exclusive(tpl):
				wid = int(r.id)
	var it := XGear.create("weapon", wid, s)
	s.register_gear(it)
	s.gear.append(it)
	for i2 in 2:
		var m := XGear.create("weapon", wid, s)
		s.register_gear(m)
		s.gear.append(m)
	it.tianqi_affixes[1]["absorbed"] = true
	XTianqiAffixRoll.set_affixes(it, it.tianqi_affixes)
	return s


func _open() -> XAlienWorkshop:
	XAlienWorkshop.selected = ""
	var ws := XAlienWorkshop.new()
	ws.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ws)
	await _frames(10)
	return ws


func _press(ws: Node, prefix: String) -> void:
	for c in ws.find_children("*", "Button", true, false):
		if (c as Button).text.begins_with(prefix) and (c as Button).is_visible_in_tree():
			(c as Button).pressed.emit()
			break
	await _frames(10)


func _close(ws: Node) -> void:
	ws.queue_free()
	await _frames(3)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t772_shots")
	XSplashScreen.shown = true
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var win := get_window()
	win.size = Vector2i(800, 450)
	await _frames(10)
	win.size = Vector2i(1280, 720)
	await _frames(10)
	_full_state()
	var ws := await _open()
	for i in ws.skin_tabs.size():
		if str(ws.skin_tabs[i][0]) == "武器词条吸取":
			ws.skin_tab = i
			ws._skin_tab_name = "武器词条吸取"
	ws.render(true)
	await _frames(10)
	await _shot("1_吸取_选条")
	await _press(ws, "换掉第1条")
	await _shot("2_吸取_选材料")
	for sc in ws.find_children("*", "ScrollContainer", true, false):
		(sc as ScrollContainer).scroll_vertical = 9999
	await _shot("3_吸取_滚到底")
	for n in range(1, 8):
		if ws.confirming_tq.is_empty():
			await _press(ws, "吸取第%d条" % n)
	await _shot("4_吸取_确认")
	ws._cancel_confirm()
	await _frames(5)
	ws.skin_tab = 2
	ws._skin_tab_name = "装备重铸"
	ws.render(true)
	await _frames(10)
	ws.set_value("reforge", str(ws.cfg_vals.absorb))
	await _frames(10)
	await _shot("5_重铸")
	await _press(ws, "重铸第2条")
	await _shot("6_重铸吸取来的条_确认")
	_close(ws)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
