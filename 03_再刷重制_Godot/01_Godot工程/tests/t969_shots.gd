extends Node
## T969 启封大厅、关联房间与黑作坊实机截图。窗口模式运行并传 --out=<目录>。
const Kit := preload("res://tests/lib/tq_save_kit.gd")

var out_dir := ""
var map: XMapScene


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _run() -> void:
	if out_dir.is_empty() or DisplayServer.get_name() == "headless":
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit(0)
		return
	var kit := Kit.new("t969_shots")
	XSplashScreen.shown = true
	XMessageBox.auto = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XGuide.MILESTONE_ENABLED = false
	for mark in ["rift1", "rift2", "rift3", "rift4"]:
		XConfig.whisper_mark(mark)
	var s := Kit.new_game("jiusi")
	s.flags.tianqi.draws = 6
	s.set_variable(20, 31)
	s.set_variable(14, 1)
	s.set_variable(12, 1)
	for sw in [43, 45, 97, 141, 941, 1701, 1705, 1713]:
		s.set_switch(sw, true)
	XState.current = s
	seed(969)
	await _window(Vector2i(1280, 720))

	var rooms := [
		["01_Map004_方桌大厅", 4, 14, 14],
		["02_Map018_知识厅堂", 18, 11, 18],
		["03_Map031_传送室", 31, 9, 7],
		["04_Map132_兑换大厅", 132, 8, 8],
		["05_Map204_8号当铺", 204, 8, 8],
		["06_Map195_魔塔外围", 195, 29, 13],
		["07_Map149_无尽矿洞", 149, 11, 8],
		["08_Map187_水栽培", 187, 11, 9],
		["09_Map217_晶石作坊", 217, 11, 6],
		["10_Map218_药丸作坊", 218, 11, 6],
		["11_Map219_零件作坊", 219, 11, 6],
	]
	for row in rooms:
		if not await _load_room(s, int(row[1]), int(row[2]), int(row[3])):
			return
		await _shot(str(row[0]))

	# 12. 传送室 EV006（副本工会错名已修）实机对话图
	if not await _load_room(s, 31, 14, 6):
		return
	var ev_guild := _ev(6)
	if ev_guild == null:
		push_error("T969 screenshot: Map031 EV006 missing")
		get_tree().quit(1)
		return
	map.run_event(ev_guild)
	if not await _choice():
		return
	await _shot("12_Map031_副本工会对话")
	map.message._close_choice(2)
	await _until(func(): return not map.busy)

	# 13 & 14. 晶石作坊 1 号晶石炉投料菜单 + 选份数菜单实机图
	s.gain_item(934, 80)  # 80 西瓜：可同时展示 1 份 / 5 份 / 全投（8 份）
	if not await _load_room(s, 217, 5, 6):
		return
	var ev_slot := _ev(14)
	if ev_slot == null:
		push_error("T969 screenshot: Map217 EV014 missing")
		get_tree().quit(1)
		return
	map.run_event(ev_slot)
	if not await _choice():
		return
	await _shot("13_Map217_投料加工菜单")
	# 选 0（西瓜晶石）进入选份数菜单
	map.message._close_choice(0)
	await get_tree().process_frame
	if not await _choice():
		return
	await _shot("14_Map217_选份数菜单")
	map.message._close_choice(3)  # 换一种
	await get_tree().process_frame
	if not await _choice():
		return
	map.message._close_choice(6)  # 离开
	await _until(func(): return not map.busy)

	# 15. 晶石作坊管事菜单实机图（含一键收货／一键投料／切房与新口吻开场白）
	if not await _load_room(s, 217, 2, 2):
		return
	var ev_mgr := _ev(11)
	if ev_mgr == null:
		push_error("T969 screenshot: Map217 EV011 missing")
		get_tree().quit(1)
		return
	map.run_event(ev_mgr)
	if not await _choice():
		return
	await _shot("15_Map217_作坊管事菜单")
	map.message._close_choice(4)  # 告辞
	await _until(func(): return not map.busy)

	if is_instance_valid(map):
		map.queue_free()
	await get_tree().process_frame
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 15, "total": 15}))
	get_tree().quit(0)


func _ev(id: int) -> MVEvent:
	for e in map.events:
		if e.event_id == id:
			return e
	return null


func _load_room(s: XState, mid: int, x: int, y: int) -> bool:
	if is_instance_valid(map):
		map.queue_free()
		await get_tree().process_frame
	s.map_id = mid
	s.x = x
	s.y = y
	s.direction = 2
	map = XMapScene.new()
	add_child(map)
	return await _until(func(): return map.player != null and map.map_id == mid and not map.busy)


func _choice() -> bool:
	return await _until(func(): return map.message._input_mode == "choice")


func _until(ready: Callable) -> bool:
	for _frame in 600:
		await get_tree().process_frame
		if ready.call():
			return true
	push_error("T969 screenshot: timeout")
	get_tree().quit(1)
	return false


func _window(size: Vector2i) -> void:
	XPlatform.force_mobile = false
	XUiSkin.touch_override = 0
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = size
	await get_tree().create_timer(0.4).timeout


func _shot(label: String) -> void:
	await get_tree().create_timer(0.35).timeout
	XSkinNoticeLane.clear_kind("ach")
	XSkinNoticeLane.clear_kind("toast")
	XSkinNoticeLane.clear_kind("skill")
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var error := get_viewport().get_texture().get_image().save_png(out_dir.path_join(label + ".png"))
	if error != OK:
		push_error("T969 screenshot: save_png failed for " + label)
		get_tree().quit(1)
