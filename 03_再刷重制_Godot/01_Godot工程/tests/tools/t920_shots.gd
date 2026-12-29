extends Node
## 工具（不是专项）：T920 芙空升阶实机截图（1280×720 与手机横屏 2340×1080）：铁匠选单、选路、确认框、演出中段、新技能卡、进阶页。
## 用法：占槽.py --label T920 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t920_shots.tscn -- --out=<目录>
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
	for n in get_tree().root.get_children():
		if n is XToast:
			n.queue_free()
	await _frames(6)
	RenderingServer.force_draw(false)  # 窗口被盖住时系统不出帧，别等 frame_post_draw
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


const P := preload("res://modes/xiyou/core/tianqi_fukong_parts.gd")
const G := preload("res://modes/xiyou/core/tianqi_fukong_forge.gd")


func _tq_state(level: int) -> XState:
	XTianqiPlaceholders.unlock_override = {181: true}
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	XTianqi._joining = true
	s.add_actor(181)
	XTianqi._joining = false
	XTianqi.wear_left(s, 181)
	s.set_variable(20, 13)
	s.party.assign([181, w[0], w[1]])
	for aid in s.party:
		s.actor(aid).change_level(level)
		s.actor(aid).recover_all()
	return s


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(4)
	await _frames(20)


func _page(map: XMapScene) -> XTianqiAwakenPage:
	for i in 600:
		for p in map._scene_pages:
			if is_instance_valid(p) and p is XTianqiAwakenPage:
				return p
		await get_tree().process_frame
	return null


## 按到选单里出现这一项，并把光标移过去
func _menu(map: XMapScene, label: String) -> bool:
	var m := map.message
	for i in 40:
		if m._input_mode == "choice" and m._choices.has(label):
			while m._choice_index != m._choices.find(label):
				await _key(KEY_DOWN)
			await _frames(30)
			return true
		if m._busy and m._input_mode == "":
			await _key(KEY_ENTER)
		await _frames(10)
	return false


func _forge(tag: String, route: String) -> void:
	var s := _tq_state(50)
	s.gain_item(P.STAR_FIRE if route == "red" else P.VEIN_BONE, 1)
	var md := XDB.map(132)
	var ev: Dictionary = md.events.filter(func(e): return e != null and int(e.id) == 12)[0]
	s.map_id = 132
	s.x = int(ev.x)
	s.y = int(ev.y) + 1
	var map := XMapScene.new()
	add_child(map)
	for _f in 300:
		await get_tree().process_frame
		if map.player != null and map.map_id == 132 and not map.busy:
			break
	await _frames(60)
	for i in 20:   # 先按掉进图时的一次性提示
		if not map.message._busy:
			break
		await _key(KEY_ENTER)
	for e in map.events:
		if e.event_id == 12:
			map.run_event(e)
	if not await _menu(map, G.LABEL):
		print("FAIL 没到铁匠选单")
	await _shot("%s_%s_1_menu" % [tag, route])
	await _key(KEY_ENTER)
	if not await _menu(map, G.route_label(s, route)):
		print("FAIL 没到选路")
	await _shot("%s_%s_2_route" % [tag, route])
	await _key(KEY_ENTER)
	var pg: XTianqiAwakenPage = await _page(map)
	if pg == null:
		print("FAIL 没弹出确认框")
		map.queue_free()
		return
	await _shot("%s_%s_3_confirm" % [tag, route])
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	pg._chosen(0)
	pg.show_layer.set_process(false)
	for t in [["4_jump", 0.62], ["5_mid", 1.18]]:
		pg.show_layer.t = t[1]
		pg.show_layer.queue_redraw()
		await _shot("%s_%s_%s" % [tag, route, t[0]])
	pg.show_layer.t = pg.show_layer.END
	pg.show_layer.queue_redraw()
	await _shot("%s_%s_6_card" % [tag, route])
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	pg.close()
	await _frames(20)
	map.queue_free()
	await _frames(10)


func _advance(tag: String, name: String, level: int, route := "") -> void:
	var s := _tq_state(level)
	if route != "":
		s.gain_item(P.STAR_FIRE, 1)
		G.upgrade(s, route)
	var pg := XActorAdvancedScene.new()
	add_child(pg)
	await _frames(10)
	await _shot("%s_advance_%s" % [tag, name])
	pg.queue_free()
	await _frames(4)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t920_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		await _forge(v[0], "red")
		await _forge(v[0], "alien")
		await _advance(v[0], "guide", 20)
		await _advance(v[0], "done", 50, "red")
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
