extends Node
## 工具（不是专项）：T892 启封文字优化 8 屏截图（1280×720 与手机横屏 2340×1080）。
## 用法：占槽.py --label T892 -- perl -e "alarm 600; exec @ARGV" -- 03_再刷重制_Godot/07_开发环境/godot --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 res://tests/t892_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 8) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
	print("SHOT ", name)


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.45).timeout
	await _frames(10)


func _tq_state() -> XState:
	var s := XState.new_game_blank()
	s.flags["tianqi"] = {"rules": 1, "difficulty": "jianxian", "line": "plague"}
	s.party = [2, 10, 14, 21]
	for aid in s.party:
		var a := s.actor(aid)
		a.level = 80
		a.recover_all()
	s.gold = 500000
	s.gain_item(XAlienation.stone_id(), 5)
	for wid in [1, 2, 3, 50]:
		s.gain_gear("weapon", wid, 1)
	for aid2 in [52, 53]:
		s.gain_gear("armor", aid2, 1)
	var alien_eq: Dictionary = XTianqiAlienGear.create(s, "armor", 52, "plague", "huaxing", "mimic").get("ok", {})
	if not alien_eq.is_empty():
		s.gear.append(alien_eq)
	XTianqiAlienGear.add_core(s, "plague", "insulation", "shigu", "test")
	s.actor(2).learn_skill(331)
	XEnemyBook.add(s, 1)
	XEnemyBook.add(s, 2)
	XEnemyBook.add(s, 10)
	XState.current = s
	return s


func _shot_skill(tag: String, s: XState) -> void:
	var page := XSkillScene.new()
	page.actor_index = 0
	add_child(page)
	await _frames(6)
	var types := page.types()
	var sk := XDB.rec("Skills", 331)
	if not sk.is_empty():
		page.type_index = maxi(0, types.find(int(sk.get("stypeId", 0))))
	page.mode = "list"
	var idx := page.entries().find_custom(func(x): return int(x.get("id", 0)) == 331)
	page.index = maxi(0, idx)
	page._refresh()
	await _shot(tag + "_01_skill")
	page.queue_free()
	await _frames(3)


func _shot_equip(tag: String) -> void:
	var page := XEquipScene.new()
	page.actor_index = 0
	add_child(page)
	await _frames(6)
	page._slot = 0
	page._mode = "item"
	page._item_index = 0
	page._cand_rev += 1
	page._refresh()
	await _frames(4)
	await _shot(tag + "_02_equip")
	page.queue_free()
	await _frames(3)


func _shot_status(tag: String) -> void:
	var page := XStatusPage.new()
	page.actor_index = 0
	add_child(page)
	await _frames(6)
	page.set_page(1)
	await _frames(4)
	await _shot(tag + "_03_status")
	page.queue_free()
	await _frames(3)


func _shot_shop(tag: String) -> void:
	var shop := XShop.new()
	shop.setup([[0, 1, 0, 0], [1, 1, 0, 0]], false, "")
	add_child(shop)
	await _frames(6)
	if shop.skin != null:
		shop._mode = "onekey"
		shop._refresh()
		await _frames(4)
	await _shot(tag + "_04_shop")
	shop.queue_free()
	await _frames(3)


func _shot_workshop(tag: String) -> void:
	XAlienWorkshop.selected = ""
	var ws := XAlienWorkshop.new()
	ws.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ws)
	await _frames(8)
	await _shot(tag + "_05_workshop")
	ws.queue_free()
	await _frames(3)


func _shot_altar(tag: String, s: XState) -> void:
	var opts := XTianqiQiyin.altar_options(s)
	var page := XTianqiSkinAltar.new()
	page.setup(s, opts)
	add_child(page)
	await _frames(8)
	await _shot(tag + "_06_altar")
	page.queue_free()
	await _frames(3)


func _shot_book(tag: String) -> void:
	var book := XEnemyBookPage.new()
	add_child(book)
	await _frames(8)
	await _shot(tag + "_07_book")
	book.queue_free()
	await _frames(3)


func _shot_battle(tag: String) -> void:
	seed(20261223)
	XState.current.random_master = "2026122300000001"
	XEnemy.force_roll = 100.0
	XMessageBox.auto = true
	var b := XBattleScene.new()
	b.setup(2, true, false, XDB.map(5))
	add_child(b)
	for i in range(400):
		if b.cmd_win != null:
			break
		await get_tree().process_frame
	XMessageBox.auto = false
	if b.cmd_win != null:
		await _frames(30)
	await _shot(tag + "_08_battle")
	b.queue_free()
	await _frames(4)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t892_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	var s := _tq_state()
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		await _shot_skill(v[0], s)
		await _shot_equip(v[0])
		await _shot_status(v[0])
		await _shot_shop(v[0])
		await _shot_workshop(v[0])
		await _shot_altar(v[0], s)
		await _shot_book(v[0])
		await _shot_battle(v[0])
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
