extends Node
## 工具（不是专项）：T956 走公共事件秘籍（心法、转换书、小药丸、教多招、固定角色专属心法）实机截图。
## 电脑 1280×720 与手机横屏 2340×1080（触屏；本工程 window/handheld/orientation=4 仅横屏）各一套。
## 用法：占槽.py --label t956 -- perl -e "alarm 300; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/virtual_player/t956_shots.tscn -- --out=<目录>
const Kit := preload("res://tests/lib/tq_save_kit.gd")
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 8) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(8)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(out_dir.path_join(name + ".jpg"), 0.9)
	print("SHOT ", name, " ", img.get_size())


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.45).timeout
	await _frames(10)


func _cat_index(sym: String) -> int:
	for i in XShop.CATEGORIES.size():
		if str(XShop.CATEGORIES[i][1]) == sym:
			return i
	return 0


func _select(page: XItemScene, item_id: int) -> void:
	var rec := XDB.rec("Items", item_id)
	var sym := "keyItem" if int(rec.get("itypeId", 1)) == 2 else "item"
	page._cat = _cat_index(sym)
	page._mode = "list"
	page._index = maxi(0, page.entries().find_custom(func(e): return int(e.rec.get("id", 0)) == item_id))
	page._refresh()


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t956_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var s := Kit.new_game("jianxian")
	s.actor_max_level = 80
	for m in s.members():
		m.change_level_mv(60)
		m.recover_all()
	s.gold = 999999
	for id in [1351, 1035, 1043, 1209, 1368, 1876, 3103]:
		s.gain_item(id, 1)
	for spec in [["电脑", 1280, 720, 0], ["手机", 2340, 1080, 1]]:
		var prefix: String = spec[0]
		XUiSkin.touch_override = int(spec[3])
		await _win(int(spec[1]), int(spec[2]))
		var page := XItemScene.new()
		add_child(page)
		await _frames(8)
		# 1. 心法（1351 心法:嘤元经）
		_select(page, 1351)
		await _shot(prefix + "_心法")
		# 2. 转换书（1035 元素转换:火）
		_select(page, 1035)
		await _shot(prefix + "_转换书")
		# 3. 小药丸（1043 红色小药丸）
		_select(page, 1043)
		await _shot(prefix + "_小药丸")
		# 4. 教多招（1209 技能书:莫等闲：同时教主动「噬阳」+ 被动「莫等闲」）
		_select(page, 1209)
		await _shot(prefix + "_教多招")
		# 5. 固定角色专属多招心法（1368 心法:醉梦逍遥：限定狗逍遥 + 三路多招 + Y 详情折叠）
		_select(page, 1368)
		await _shot(prefix + "_专属心法")
		page.queue_free()
		await _frames(6)
	XUiSkin.touch_override = -1
	XUiSkin.motion_override = -1
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
