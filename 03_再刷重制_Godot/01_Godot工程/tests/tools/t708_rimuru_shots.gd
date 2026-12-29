extends Node
## 工具（不是专项）：T708 西游档利姆露重做与四阶解封实机截图。要真窗口：
##   godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t708_rimuru_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 15) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(4)
	for n in XAchievementPopup._stack:
		if is_instance_valid(n):
			n.visible = false
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())


func _bg() -> Control:
	var bg := ColorRect.new()
	bg.color = XUiSkin.BG
	bg.size = Vector2(1280, 720)
	add_child(bg)
	return bg


func _card_on(parent: Control, pos: Vector2, sz: Vector2, obj: Dictionary, kind: String) -> void:
	var rows := XHelpCard.content(obj, kind, false, sz.x - 40.0)
	var c := XSkinCard.new()
	c.position = pos
	c.size = sz
	parent.add_child(c)
	c.setup(XHelpCard.skin_card_data(rows, obj))


func _hall_shot(s: XState, name: String) -> void:
	s.map_id = 4
	s.x = 14
	s.y = 18
	XState.current = s
	XRift.clear_cache()
	var map := XMapScene.new()
	add_child(map)
	for _f in 240:
		await get_tree().process_frame
		if map.player != null and map.map_id == 4 and not map.busy:
			break
	await _frames(30)
	for n in XAchievementPopup._stack:
		if is_instance_valid(n):
			n.visible = false
	await _shot(name)
	map.queue_free()
	await _frames(8)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t708_rimuru_shots", false)
	XTestMode.set_enabled(false)
	XSplashScreen.shown = true
	XUiSkin.FORCE = true
	XRift.STAGE2 = true
	XRift.STAGE3 = true
	XRift.STAGE4 = true
	XRimuru.REWORK = true
	XImportedBalance.RELEASE_RIMURU = true
	XConfig.ensure_loaded()

	# 1) 西游档方桌大厅 Map4（四阶开启，展示漩涡四阶与利姆露 NPC）
	(XConfig._values.codexWhisperSeen as Array).clear()
	for k in ["rift1", "rift2", "rift3", "rift4"]:
		(XConfig._values.codexWhisperSeen as Array).append(k)
	var s_xy := XState.new_game_blank()
	s_xy.actor_max_level = 99
	s_xy.set_switch(2494, true)
	s_xy.set_self_switch(4, XRift.RIFT4, "A", true)
	await _hall_shot(s_xy, "01_hall_rift4_xy")

	# 2) 天启篇方桌大厅 Map4（全局已有 rift3，验证天启篇无四阶事件）
	(XConfig._values.codexWhisperSeen as Array).clear()
	for k in ["rift1", "rift2", "rift3"]:
		(XConfig._values.codexWhisperSeen as Array).append(k)
	var s_tq := XState.new_game_blank()
	s_tq.flags["tianqi"] = {"rules": 1}
	await _hall_shot(s_tq, "02_hall_rift4_tq")

	# 3) 西游档利姆露（166）核心技能卡面（19614 别西卜、19625 乌列尔、19615 吞噬吧黑炎）
	XState.current = s_xy
	XRimuru.clear_cache()
	s_xy.flags[XRimuru.FLAG_STONE_PTS] = 100
	s_xy.add_actor(166)
	var rm: XActor = s_xy.actor(166)
	rm.change_level(99)
	var w93: Dictionary = XGear.create("weapon", 93, s_xy)
	var f127: Dictionary = XGear.create("armor", 127, s_xy)
	f127["level"] = 99
	rm.equips[0] = w93
	var fslot := XRimuru._fabao_slot(rm)
	if fslot >= 0:
		rm.equips[fslot] = f127
	rm.param_mark_dirty()
	rm.refresh_passive()
	rm.recover_all()

	var bg1 := _bg()
	_card_on(bg1, Vector2(28, 40), Vector2(392, 640), XDB.rec("Skills", 19614), "skill")
	_card_on(bg1, Vector2(444, 40), Vector2(392, 640), XDB.rec("Skills", 19625), "skill")
	_card_on(bg1, Vector2(860, 40), Vector2(392, 640), XDB.rec("Skills", 19615), "skill")
	await _shot("03_rimuru_skills_cards")
	bg1.queue_free()
	await _frames(4)

	# 4) 专武 W93、法宝 A127、强化石 151 卡面
	var bg2 := _bg()
	_card_on(bg2, Vector2(28, 40), Vector2(392, 640), w93, "equip")
	_card_on(bg2, Vector2(444, 40), Vector2(392, 640), f127, "equip")
	_card_on(bg2, Vector2(860, 40), Vector2(392, 640), XDB.rec("Items", 151), "item")
	await _shot("04_rimuru_gear_stones_cards")
	bg2.queue_free()
	await _frames(4)

	# 5) 西游档利姆露状态页
	s_xy.party.assign([166])
	var st_page := XStatusPage.new()
	add_child(st_page)
	await _frames(15)
	st_page.actor_index = 0
	if st_page.skin != null:
		st_page.skin.sync()
	await _shot("05_rimuru_status_xiyou")
	st_page.queue_free()
	await _frames(4)

	XUiSkin.FORCE = false
	get_tree().quit.call_deferred(0)
