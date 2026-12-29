extends Node
## 工具（不是专项）：T946 返修截图（1280×720 与手机横屏 2340×1080 触屏）：我方状态页、首领状态面板、状态弹窗三处看同一个状态。要真窗口：
##   占槽.py --label T946 -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t946_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const STATES := [776, 768, 769, 67, 790]
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(4)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	if img.get_width() > 1600:
		img.resize(1600, roundi(img.get_height() * 1600.0 / img.get_width()), Image.INTERPOLATE_LANCZOS)
	img.save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
	print("SHOT ", name)


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.5).timeout
	await _frames(10)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t946_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	for v in [["电脑", 1280, 720, 0], ["手机", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		var s := XTianqi.start_new_game(3, "jianxian", [9])
		XTianqi.take_pending()
		XState.current = s
		s.party.assign([9])
		s.actor(9).change_level_mv(80)
		XTianqiHorsemen.prepare("death", s)
		var sc := XBattleScene.new()
		sc.setup(2, true, false, XDB.map(5))
		add_child(sc)
		await _frames(40)
		var me: XBattler = sc.logic.actors[0]
		var panel: XBossStatusPanel = sc.boss_panel
		for id in STATES:
			me.add_state(id)
			panel.battler.add_state(id)
		# 首领面板：展开、异常页签，选中 776
		panel.click_bar()
		panel.filter = "Debuff"
		panel.refresh(true)
		await _shot("返修_首领面板_" + v[0])
		panel.click_bar()
		# 我方状态页
		sc.inputting = true
		sc._open_status(me)
		var page = sc.status_panel
		await _frames(6)
		if page is XSkinPartyStatusPanel:
			page._set_tab("全部")
			var shown: Array = page.filtered()
			for i in shown.size():
				if str(shown[i].name) == str(XDB.rec("States", 776).name):
					page.list.select(i, false)
					page._fill_card()
		await _shot("返修_我方状态页_" + v[0])
		# 状态弹窗
		page.state_card.open_state_popup(776, Rect2(page.state_card.global_position + Vector2(20, 90), Vector2(60, 24)))
		await _shot("返修_状态弹窗_" + v[0])
		for id in STATES:
			print("TEXT ", id, " 我方=", XTianqiGearCard.state_text(XDB.rec("States", id), me).replace("\n", "｜"), " 首领=", XTianqiGearCard.state_text(XDB.rec("States", id), panel.battler).replace("\n", "｜"))
		sc.queue_free()
		await _frames(6)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
