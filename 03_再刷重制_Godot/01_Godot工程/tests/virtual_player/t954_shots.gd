extends Node
## 工具（不是专项）：T954 背包技能书实机截图（主动书、被动书、功法书、选角色；电脑 1280×720 与手机 2340×1080 各一套）。
## 用法：占槽.py --label T954 -- perl -e "alarm 300; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/virtual_player/t954_shots.tscn -- --out=<目录>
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
	var kit := Kit.new("t954_shots")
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
	# 准备 5 名队员的多种状态以便「选角色」和「倒下心法」截图展示清晰：
	# 0 可学、1 已学会、2 已学会·已封印、3 秘籍格已满、4 倒下
	var ms := s.members()
	ms[1].learn_skill(6192)
	ms[2].learn_skill(6192)
	XTianqiSecrets.seal(s, ms[2], 6192)
	for sid in [4654, 4655, 4656]:
		ms[1].learn_skill(sid)
		ms[2].learn_skill(sid)
	XTianqiSecrets.seal(s, ms[2], 4654)
	var cap3 := XTianqiSecrets.limit(ms[3], s)
	for sid in [6194, 6196, 6198, 6200, 6202, 6206, 6207, 6208, 6209, 6210, 6211]:
		if XTianqiSecrets.used_slots(ms[3], s) >= cap3:
			break
		ms[3].learn_skill(sid)
	ms[4].hp = 0
	ms[4].add_state(1)
	for id in [2461, 2457, 2463, 2492, 15, 1351, 2231, 2232]:
		s.gain_item(id, 1)
	for spec in [["电脑", 1280, 720, 0], ["手机", 2340, 1080, 1]]:
		var prefix: String = spec[0]
		XUiSkin.touch_override = int(spec[3])
		await _win(int(spec[1]), int(spec[2]))
		var page := XItemScene.new()
		add_child(page)
		await _frames(8)
		# 1. 主动书（深渊崩裂）
		_select(page, 2461)
		await _shot(prefix + "_主动书")
		# 2. 被动书（冷血追命）
		_select(page, 2463)
		await _shot(prefix + "_被动书")
		# 3. 功法书（《玄天功》入门）
		_select(page, 2231)
		await _shot(prefix + "_功法书")
		# 4. 选角色（被动书:冷血追命 点「使用」展开 5 人状态，让出按钮原位）
		_select(page, 2463)
		page.skin._on_card_button(0)
		await _shot(prefix + "_选角色")
		page._cancel()
		# 5. 倒下角色用心法（1351 心法:嘤元经，非 code 43 秘籍，含倒下／秘籍格已满／已学会／已封印）
		_select(page, 1351)
		page.skin._on_card_button(0)
		page._actor = 4
		page._refresh()
		await _shot(prefix + "_倒下心法")
		page._cancel()
		page.queue_free()
		await _frames(6)
	XUiSkin.touch_override = -1
	XUiSkin.motion_override = -1
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
