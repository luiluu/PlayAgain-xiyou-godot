extends Node
## T752：触屏走一步只开一战，菜单与退战释放旧触点，并发快照后按键可用。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const TROOP := 1

var map: XMapScene
var touch: XTouchControls
var edition := ""
var steps := 0
var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	print("PASS " if ok else "FAIL ", edition, ".", name, "" if ok else " " + str(detail))


func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame


func _physics(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _battles() -> Array[XBattleScene]:
	var battles: Array[XBattleScene] = []
	for child in map.ui.get_children():
		if child is XBattleScene and not child.is_queued_for_deletion():
			battles.append(child)
	return battles


func _stick_point() -> Vector2:
	return touch.stick_center + Vector2(touch.stick_radius * 0.8, 0)


func _stick(pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = get_viewport().get_final_transform() * _stick_point()
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _reset_position() -> void:
	touch.release_all()
	await map.load_map(5, 11, 13, 2)
	await _frames(3)
	steps = 0
	map.player.stepped.connect(func(): steps += 1)


func _finish_battles() -> void:
	for battle in _battles():
		battle.finished.emit(1)
	await _physics(40)
	await _frames(2)


func _run() -> void:
	TestEnv.isolate("xiyou_t752_step_encounter_stack")
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	XPlatform.force_mobile = true
	Input.emulate_mouse_from_touch = true
	XBattleTransition.IN_HEADLESS = true
	XConfig.set_flag("alwaysDash", true)
	XConfig.set_session("yd100", true)
	touch = XTouchControls.instance
	if touch == null:
		touch = XTouchControls.new()
		touch.name = "TouchControls"
		GameApp.platform.add_child(touch)
	for tianqi in [false, true]:
		await _run_edition(tianqi)
	Engine.max_fps = 0
	XSpeedGear.reset()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _run_edition(tianqi: bool) -> void:
	edition = "tianqi" if tianqi else "xiyou"
	ReleaseEntry.simulate_release = not tianqi
	seed(20261208)
	var state := XState.new_game(3, 1, [8, 10, 9])
	if tianqi:
		state.flags.tianqi = {"rules": 1}
	state.random_master = XRandomStream.hex64(20261208)
	state.map_id = 5
	state.x = 11
	state.y = 13
	state.flags.SaveGameId = 1
	map = XMapScene.new()
	touch.scene_override = map
	add_child(map)
	await _frames(5)
	XSpeedGear.set_engine(1.6, 1.06)

	map.player.touch_target = map.player.grid + Vector2i.RIGHT
	map._set_busy(true)
	_check("busy_disables_input_synchronously", not map.player.input_enabled)
	await _physics(2)
	_check("busy_during_map_update_clears_destination", map.player.touch_target.x < 0)
	map._set_busy(false)
	_check("busy_releases_input_synchronously", map.player.input_enabled)

	await _reset_position()
	Engine.max_fps = 20
	_stick(true)
	await _frames(2)
	var cleared_on_entry := touch._dir.is_empty() and touch._touches.is_empty()
	_stick(false)
	await _physics(85)
	var encounter_battles := _battles()
	var battles_stacked := encounter_battles.size()
	print("EXP1 ", edition, " steps=", steps, " battles_stacked=", battles_stacked)
	_check("one_step_one_battle_at_20fps", steps == 1 and battles_stacked == 1, [steps, battles_stacked])
	_check("battle_entry_releases_stick", cleared_on_entry)
	Engine.max_fps = 60
	if battles_stacked == 1:
		XBattleScene.reserve_battle_end_event(state, 1)
		encounter_battles[0].finished.emit(1)
		await map.busy_changed
		XConfig.set_session("yd100", false)
		map.encounter_count = 100
		await _walk_after_battle("step_encounter_keeps_first_walk_through_cleanup")
		XConfig.set_session("yd100", true)
	else:
		await _finish_battles()

	await _reset_position()
	map.open_menu()
	await _frames(3)
	var menu: XMenu
	for child in map.ui.get_children():
		if child is XMenu:
			menu = child
	if menu == null:
		_check("opened_menu", false)
	else:
		menu.run_command("options")
		await _frames(2)
		for child in menu.get_children():
			if child is XOptionsScene:
				child.cancel()
				break
		await _frames(2)
		menu._cancel()
		await _frames(2)
		_stick(true)
		OS.delay_msec(100)
		await _frames(2)
		_stick(false)
		await _physics(85)
		_check("one_step_one_battle_after_options_hitch", steps == 1 and _battles().size() == 1, [steps, _battles().size()])
		# 战斗里又按住摇杆，直到收场。旧触点不能继续在地图上走。
		_stick(true)
		var before_exit := [touch._dir, Input.is_action_pressed("ui_right"), map.player.touch_target]
		var on_unlock := []
		map.busy_changed.connect(func(b: bool):
			if not b:
				on_unlock.append([touch._dir, Input.is_action_pressed("ui_right"), map.player.touch_target, Engine.get_process_frames()]))
		await _finish_battles()
		await _physics(80)
		_check("no_extra_step_after_battle_end", steps == 1 and _battles().is_empty(),
			[steps, _battles().size(), before_exit, on_unlock])
		_stick(false)
		await _finish_battles()
		var before := steps
		_stick(true)
		await _frames(2)
		_stick(false)
		await _physics(85)
		_check("fresh_stick_still_encounters", steps == before + 1 and _battles().size() == 1, [steps, _battles().size()])
		await _finish_battles()
	await _reset_position()
	await _check_menu_touch()
	await _check_snapshot_touch(true)
	await _check_snapshot_touch(false)
	await _check_battle_reentry()
	await _check_event_battles()
	await _check_random_battle()
	map.queue_free()
	await _frames(2)


func _check_menu_touch() -> void:
	# 真开全屏菜单，摇杆所在位置没有虚拟键命中。
	map.open_menu()
	await _frames(3)
	if XTianqi.active(XState.current):
		_check("fullscreen_menu_hides_stick_hit", touch._menu_hidden and touch.hit(_stick_point()).is_empty(),
			[touch._menu_hidden, touch.hit(_stick_point())])
	for child in map.ui.get_children():
		if child is XMenu:
			child._cancel()
	await _frames(2)
	# 旧式触屏菜单保留虚拟键，在关闭时必须清掉其按住状态。
	XUiSkin.TOUCH_V2 = false
	map.open_menu()
	await _frames(3)
	_stick(true)
	var held := not touch._dir.is_empty() and touch._touches.has(0)
	for child in map.ui.get_children():
		if child is XMenu:
			child._cancel()
	_check("menu_close_releases_stick", held and touch._dir.is_empty() and touch._touches.is_empty())
	_stick(false)
	XUiSkin.TOUCH_V2 = true
	await _frames(2)


func _check_snapshot_touch(was_visible: bool) -> void:
	var name := "overlapping_snapshots_restore_stick" if was_visible else "overlapping_snapshots_keep_hidden_stick"
	touch.visible = was_visible
	if DisplayServer.get_name() == "headless":
		# 无头模式不读纹理，直接驱动实装在按键层的同一帧显隐。
		if not touch.has_method("hide_for_snapshot"):
			_check(name, false)
			return
		touch.call("hide_for_snapshot")
		touch.call("hide_for_snapshot")
	else:
		map._snapshot()
		map._snapshot()
	var hidden := not touch.visible and touch.hit(_stick_point()).is_empty()
	if DisplayServer.get_name() == "headless":
		RenderingServer.frame_post_draw.emit()
	await _frames(2)
	var expected_hit := "stick" if was_visible else ""
	_check(name, hidden and touch.visible == was_visible and touch.hit(_stick_point()) == expected_hit)
	touch.show()


func _check_battle_reentry() -> void:
	map.player.touch_target = map.player.grid + Vector2i.RIGHT
	map.start_battle(TROOP, true, true)
	var locked := map.busy and not map.player.input_enabled and map.player.touch_target.x < 0
	var encounters := map.encounter_count
	var party_steps := XState.current.steps
	map._on_player_step()
	map._encounter()
	map.start_battle(TROOP, true, true)
	await _physics(85)
	_check("battle_entry_single_owner", locked and map.encounter_count == encounters and
		XState.current.steps == party_steps and _battles().size() == 1,
		[locked, encounters, map.encounter_count, _battles().size()])
	for battle in _battles():
		battle.finished.emit(1)
	map._set_busy(false)
	_check("map_locked_during_battle_fadeout", map.busy and not map.player.input_enabled and
		map.chars.process_mode == Node.PROCESS_MODE_DISABLED)
	await _physics(40)
	_check("map_unlocks_after_last_battle", not map.busy and map.player.input_enabled and _battles().is_empty() and
		map.chars.process_mode == Node.PROCESS_MODE_INHERIT)


func _finish_next_battle() -> void:
	await _frames(3)
	var battles := _battles()
	if not battles.is_empty():
		XBattleScene.reserve_battle_end_event(XState.current, 1)
		battles[0].finished.emit(1)


func _walk_after_battle(name: String) -> void:
	var state := XState.current
	var reserved := state.peek_common_event()
	var goal := map.player.grid + Vector2i.RIGHT
	map.player.touch_target = goal
	await map.run_reserved_common_event(state)
	await _physics(8)
	_check(name, reserved > 0 and state.peek_common_event() == 0 and map.player.grid == goal and not map.busy,
		[reserved, map.player.grid, goal, map.busy])


func _check_event_battles() -> void:
	XBattleTransition.ENABLED = false
	map._set_busy(true)
	_finish_next_battle()
	var first := await map.start_battle(TROOP, true, true)
	# 两场事件战可相邻执行，第一场离树后开战调用才返回。
	var first_detached := not map.ui.get_children().any(func(child): return child is XBattleScene)
	_finish_next_battle()
	var second := await map.start_battle(TROOP, true, true)
	_check("consecutive_event_battles_preserve_event_lock", first == 1 and second == 1 and first_detached and
		map.busy and not map.player.input_enabled and map.chars.process_mode == Node.PROCESS_MODE_INHERIT)
	map._set_busy(false)
	XConfig.set_session("yd100", false)
	map.encounter_count = 100
	await _walk_after_battle("event_battle_keeps_first_walk_through_cleanup")
	XBattleTransition.ENABLED = true


func _check_random_battle() -> void:
	await _reset_position()
	XBattleTransition.ENABLED = false
	_finish_next_battle()
	await map._encounter()
	map.encounter_count = 100
	await _walk_after_battle("random_battle_keeps_first_walk_through_cleanup")
	XBattleTransition.ENABLED = true
	XConfig.set_session("yd100", true)
