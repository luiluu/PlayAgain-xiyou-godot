extends Node
## 工具（不是专项）：T921 灭龙之荒魂掉落与咩咩子棘王进阶实机截图（1280×720 与手机横屏 2340×1080）：
## 掉荒魂雾火、荒魂物品卡、咩咩子进阶页（齐备／缺项＋仓库／已进阶）、危险确认框、演出两帧、新技能卡。
## 用法：占槽.py --label T921 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t921_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const S := preload("res://modes/xiyou/core/tianqi_miemiezi_soul.gd")
const M := preload("res://modes/xiyou/core/tianqi_miemiezi.gd")
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 8) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(name: String, keep_toast := false) -> void:
	if not keep_toast:
		XSkinNoticeLane.reset()
		XDropFx.reset_runtime()
		for n in get_tree().root.get_children():
			if n is XToast:
				n.queue_free()
	await _frames(6)
	RenderingServer.force_draw(false)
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


func _tq_state(level := 50) -> XState:
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	XTianqi._joining = true
	s.add_actor(182)
	XTianqi._joining = false
	XTianqi.wear_left(s, 182)
	s.set_variable(20, 20)
	s.party.assign([182, w[0], w[1]])
	for aid in s.party:
		s.actor(aid).change_level(level)
		s.actor(aid).recover_all()
	s.gold = 250000
	return s


func _shot_drop_wisp(tag: String) -> void:
	var s := _tq_state(50)
	s.map_id = S.MAP
	s.x = 15
	s.y = 14
	var map := XMapScene.new()
	add_child(map)
	for _f in 240:
		await get_tree().process_frame
		if map.player != null and map.map_id == S.MAP:
			break
	await _frames(20)
	XSkinNoticeLane.reset()
	var wisp := XTianqiSoulWisp.new()
	get_tree().root.add_child(wisp)
	wisp.set_process(false)
	wisp.t = 0.62
	wisp.view.queue_redraw()
	XToast.show_text("获得「灭龙之荒魂」。")
	await _shot("%s_drop_wisp" % tag, true)
	wisp.queue_free()
	map.queue_free()
	await _frames(6)


func _shot_item_soul(tag: String) -> void:
	var s := _tq_state(50)
	s.gain_item(S.SOUL, 1)
	var page := XItemScene.new()
	add_child(page)
	await _frames(8)
	for i in XShop.CATEGORIES.size():
		if str(XShop.CATEGORIES[i][1]) == "item":
			page._cat = i
	page._ok()
	await _frames(4)
	for i in page.entries().size():
		if int(page.entries()[i].rec.get("id", 0)) == S.SOUL:
			page._index = i
	page._refresh()
	await _frames(6)
	await _shot("%s_item_soul" % tag)
	page.queue_free()
	await _frames(4)


func _shot_advance_flow(tag: String) -> void:
	# 1) 缺项：49 级 + 荒魂在仓库
	var sl := _tq_state(49)
	sl.gain_item(S.SOUL, 1)
	XWarehouse.create(sl, "<仓库:999>")
	XWarehouse.deposit(sl, "item", XDB.rec("Items", S.SOUL))
	var pg_l := XActorAdvancedScene.new()
	add_child(pg_l)
	await _frames(10)
	await _shot("%s_advance_lack" % tag)
	pg_l.queue_free()
	await _frames(4)

	# 2) 条件齐备 → 危险确认框 → 演出两帧 → 新技能卡 → 已达最大
	var s := _tq_state(50)
	s.gain_item(S.SOUL, 1)
	var pg := XActorAdvancedScene.new()
	add_child(pg)
	await _frames(10)
	await _shot("%s_advance_ready" % tag)
	pg._skin_card_ok()
	await _frames(8)
	await _shot("%s_confirm" % tag)
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	pg.skin.dialog.select(0)
	pg.skin.dialog.activate(0)
	await _frames(4)
	pg.show_layer.set_process(false)
	for frame in [["show_1_gulp", 0.42], ["show_2_spikes", 1.22]]:
		pg.show_layer.t = frame[1]
		pg.show_layer.queue_redraw()
		await _shot("%s_%s" % [tag, frame[0]])
	pg.show_layer.t = pg.show_layer.END
	pg.show_layer.queue_redraw()
	await _shot("%s_show_3_card" % tag)
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	pg.show_layer.press()
	await _frames(8)
	await _shot("%s_advance_done" % tag)
	pg.queue_free()
	await _frames(6)

	# 3) 原版界面风格下的启封棘王确认框（P2-3）
	XUiSkin.FORCE = false
	XConfig._values["codexUiSkin"] = false
	var sc := _tq_state(50)
	sc.gain_item(S.SOUL, 1)
	var pg_c := XActorAdvancedScene.new()
	add_child(pg_c)
	await _frames(8)
	pg_c.ok()
	pg_c.ok()
	await _frames(8)
	await _shot("%s_confirm_classic" % tag)
	pg_c.queue_free()
	await _frames(6)
	XUiSkin.FORCE = true
	XConfig._values["codexUiSkin"] = true

	# 4) 芙空升阶演出中段（红光／异化，合并 T934 后复看）
	var sf := _tq_state(50)
	XTianqi._joining = true
	sf.add_actor(181)
	XTianqi._joining = false
	XTianqi.wear_left(sf, 181)
	XUiSkin.motion_override = XUiSkin.Motion.FULL
	for pair in [["red", XTianqiFukongRelic.ICONS[XTianqiFukongRelic.CORE_STAR]], ["alien", XTianqiFukongRelic.ICONS[XTianqiFukongRelic.CORE_VEIN]]]:
		var sh := XTianqiAwakenShow.new()
		add_child(sh)
		sh.setup({"kind": pair[0], "from": XTianqiFukongRelic.icon(XTianqiFukongRelic.ICONS[XTianqiFukongRelic.CORE]),
			"to": XTianqiFukongRelic.icon(int(pair[1])), "title": "天赫龙核", "sub": "", "skills": []})
		sh.set_process(false)
		sh.t = 1.18
		sh.queue_redraw()
		await _shot("%s_fukong_%s_mid" % [tag, pair[0]])
		sh.queue_free()
		await _frames(4)
	XUiSkin.motion_override = XUiSkin.Motion.OFF


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t921_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XDropFx.suppress_push()
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		await _shot_drop_wisp(v[0])
		await _shot_item_soul(v[0])
		await _shot_advance_flow(v[0])
	XTianqiPlaceholders.unlock_override = {}
	XDropFx.suppress_pop()
	XState.current = null
	for sp in XSound._players:
		if is_instance_valid(sp):
			sp.stop()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
