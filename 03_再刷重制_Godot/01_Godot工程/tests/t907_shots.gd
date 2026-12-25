extends Node
## 工具（不是专项）：T907 启封装备卡实机图（装备页候选牌＋展开）。
## 用法：godot --audio-driver Dummy --path 01_Godot工程 res://tests/t907_shots.tscn -- --out=<目录> [--only=W:1107,A:2522]
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const SAMPLE := ["W:1107", "A:2522", "A:4012", "A:1628", "A:4543", "A:7998", "W:1104"]
var out_dir := ""
var keys: Array = SAMPLE


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			keys = Array(arg.substr(7).split(","))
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


func _gear(s: XState, k: String) -> void:
	var it := XGear.create("weapon" if k.begins_with("W") else "armor", int(k.get_slice(":", 1)), s)
	it["instanceId"] = "t907_" + k
	s.gear.append(it)
	for id in range(1, 180):  # 找一个穿得上的人
		if XDB.rec("Actors", id).is_empty() or XImportedBalance.is_disabled_actor(id):
			continue
		var a := s.actor(id)
		if a == null:
			continue
		if a.level < 80:
			a.change_level(80)
		var slots := a.equip_slots()
		var at := -1
		for i in slots.size():
			if int(slots[i]) == int(it.etypeId):
				at = i
				break
		if at < 0 or not a.can_equip(it):
			continue
		s.party = [id]
		var page := XEquipScene.new()
		page.actor_index = 0
		add_child(page)
		await _frames(6)
		page._slot = at
		page._mode = "item"
		page._cand_rev += 1
		var cands := page.candidates()
		for i in cands.size():
			if str(cands[i].get("instanceId", "")) == str(it.instanceId):
				page._item_index = i
		page._refresh()
		await _frames(6)
		var nm := k.replace(":", "")
		await _shot(tag + "_" + nm)
		if page.skin != null and page.skin.card != null:
			page.skin.card.set_expanded(true)
			await _frames(6)
			await _shot(tag + "_" + nm + "_y")
			if page.skin.card._max_scroll > 0.0:  # 长卡再拍一张滚到底的
				page.skin.card.scroll_by(99999.0)
				page.skin.card.queue_redraw()
				await _shot(tag + "_" + nm + "_z")
		page.queue_free()
		await _frames(3)
		s.gear.erase(it)
		return
	print("没人能穿 ", k)


var tag := ""


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t907_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	var s := XState.new_game_blank()
	s.flags["tianqi"] = {"rules": 1, "difficulty": "jianxian", "line": "plague"}
	XState.current = s
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		tag = v[0]
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		for k in keys:
			await _gear(s, k)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
