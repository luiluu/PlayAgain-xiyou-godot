extends Node
## 方桌执事实机截图。用窗口模式运行并在用户参数里传 --out=<目录>。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
var out_dir := ""
var plain := false
var map: XMapScene


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg == "--plain":
			plain = true
	_run.call_deferred()


func _run() -> void:
	if out_dir.is_empty() or DisplayServer.get_name() == "headless":
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit(0)
		return
	var kit := Kit.new("t968_shots")
	XSplashScreen.shown = true
	XMessageBox.auto = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	for mark in ["rift1", "rift2", "rift3", "rift4"]:
		XConfig.whisper_mark(mark)
	var state := XState.new_game_blank() if plain else Kit.new_game("jiusi")
	XState.current = state
	if plain:
		# 像素对照固定为西游常态大厅，活动覆盖另有专项。
		XGuide.MILESTONE_ENABLED = false
		XXmas.ENABLED = false
		XRift.STAGE2 = false
		XRift.STAGE3 = false
		XRift.STAGE4 = false
		XLobbyCorruption.ENABLED = false
		state.add_actor(1)
	seed(968)
	state.map_id = 4
	state.x = 17
	state.y = 10
	state.direction = 8
	await _window(Vector2i(1280, 720), false)
	map = XMapScene.new()
	add_child(map)
	if not await _until(func(): return map.player != null and not map.busy):
		return
	if plain:
		map.hud.find_child("MapNamePlate", true, false).hide()
		for event in map.events:
			if event.page.is_empty() or (int(event.page.moveType) == 0 and not event.step_anime):
				continue
			event.set_physics_process(false)
			event.locate(int(event.data.x), int(event.data.y))
			event.direction = int(event.page.image.direction)
			event.pattern = int(event.page.image.pattern)
			event.queue_redraw()
		await _shot("西游方桌大厅")
		kit.teardown()
		get_tree().quit(0)
		return
	await _shot("01_卡勒斯站位")

	map._on_action()
	if not await _choice():
		return
	await _shot("02_执事菜单")
	map.message._close_choice(0)
	if not await _choice():
		return
	await _shot("03_领取前")
	map.message._close_choice(0)
	if not await _until(func(): return map.message.win.pause):
		return
	await _shot("04_领取回执")
	map.message._terminate(0)
	await get_tree().process_frame

	map._on_action()
	if not await _choice():
		return
	map.message._close_choice(0)
	if not await _choice():
		return
	await _shot("05_领取后")
	map.message._close_choice(2)
	await get_tree().process_frame

	map._on_action()
	if not await _choice():
		return
	map.message._close_choice(1)
	await get_tree().process_frame
	var dialog := map.ui.get_node_or_null("RedeemDialog") as XRedeemDialog
	if dialog == null:
		push_error("T968 screenshot: redeem dialog missing")
		get_tree().quit(1)
		return
	await _shot("06_兑换码输入")
	dialog.close_dialog()
	await get_tree().process_frame

	# 补领两种回话：临时放开里德的资格，先难度不够，再本档已入队。
	XTianqiPlaceholders.unlock_override = {XTianqiReid.ACTOR: true}
	for row in [["08_补领难度不够", "xunchang"], ["09_补领已入队", "jiusi"]]:
		state.flags.tianqi.difficulty = row[1]
		if row[1] == "jiusi":
			state.saved_actors.append(XTianqiReid.ACTOR)
		map._on_action()
		if not await _choice():
			return
		map.message._close_choice(2)
		if not await _choice():
			return
		map.message._close_choice(0)
		if not await _until(func(): return map.message.win.pause):
			return
		await _shot(row[0])
		map.message._terminate(0)
		await get_tree().process_frame
	state.saved_actors.erase(XTianqiReid.ACTOR)
	XTianqiPlaceholders.unlock_override = {}

	map.queue_free()
	await get_tree().process_frame
	await _window(Vector2i(960, 432), true)
	state.x = 17
	state.y = 10
	state.direction = 8
	map = XMapScene.new()
	add_child(map)
	if not await _until(func(): return map.player != null and not map.busy):
		return
	map._on_touch_action(true)
	if not await _choice():
		return
	await _shot("07_手机版菜单")
	map.message._close_choice(5)
	await get_tree().process_frame
	kit.teardown()
	get_tree().quit(0)


func _choice() -> bool:
	return await _until(func(): return map.message._input_mode == "choice")


func _until(ready: Callable) -> bool:
	for _frame in 600:
		await get_tree().process_frame
		if ready.call():
			return true
	push_error("T968 screenshot: expected map or dialogue did not open")
	get_tree().quit(1)
	return false


func _window(size: Vector2i, mobile: bool) -> void:
	XPlatform.force_mobile = mobile
	XUiSkin.touch_override = int(mobile)
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if mobile else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = size
	await get_tree().create_timer(0.5).timeout


func _shot(label: String) -> void:
	await get_tree().create_timer(0.45).timeout
	XSkinNoticeLane.clear_kind("ach")
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var error := get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
	if error != OK:
		push_error("T968 screenshot: save_png failed")
		get_tree().quit(1)
