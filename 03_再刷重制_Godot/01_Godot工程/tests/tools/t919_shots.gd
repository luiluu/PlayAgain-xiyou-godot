extends Node
## 工具（不是专项）：T919 芙空、咩咩子的料、零件、配方页和专属法宝卡面实机截图（1280×720 与手机横屏 2340×1080）。
## 用法：占槽.py --label T919 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t919_shots.tscn -- --out=<目录>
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
const L := preload("res://modes/xiyou/core/tianqi_fukong_relic.gd")


func _tq_state() -> XState:
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	for id in [181, 182]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		XTianqi.wear_left(s, id)
	s.set_variable(20, 13)
	s.party.assign([181, 182, w[0]])
	for aid in s.party:
		s.actor(aid).change_level(36)
		s.actor(aid).recover_all()
	s.gain_item(P.PRISM_FIRE, 5)
	s.gain_item(P.PRISM_DARK, 5)
	s.gain_item(XTianqiJinran.material_id(), 24)
	return s


func _page() -> XItemScene:
	var page := XItemScene.new()
	add_child(page)
	await _frames(6)
	return page


func _shot_item(tag: String, id: int, name: String) -> void:
	XState.current.gain_item(id, 3 if P.PART_OF.has(id) else 1)
	var page: XItemScene = await _page()
	for i in XShop.CATEGORIES.size():
		if str(XShop.CATEGORIES[i][1]) == "item":
			page._cat = i
	page._ok()
	await _frames(4)
	for i in page.entries().size():
		if int(page.entries()[i].rec.get("id", 0)) == id:
			page._index = i
	page._refresh()
	await _frames(6)
	await _shot("%s_item_%s" % [tag, name])
	page.queue_free()
	XState.current.gain_item(id, -9)
	await _frames(3)


func _shot_relic(tag: String, aid: int, name: String) -> void:
	var s := XState.current
	var relic: Dictionary = XTianqiJinran._bound_source(s, aid)
	var a := s.actor(aid)
	for i in a.equips.size():
		if a.equips[i] is Dictionary and is_same(a.equips[i], relic):
			XEquipment.change(s, a, i, null)
	var page: XItemScene = await _page()
	for i in XShop.CATEGORIES.size():
		if str(XShop.CATEGORIES[i][1]) == "armor":
			page._cat = i
	page._ok()
	await _frames(4)
	for i in page.entries().size():
		if int(page.entries()[i].rec.get("base", 0)) == int(relic.base):
			page._index = i
	page._refresh()
	await _frames(6)
	await _shot("%s_relic_%s" % [tag, name])
	page.queue_free()
	await _frames(3)


func _shot_craft(tag: String, recipe: int, name: String) -> void:
	var page := XCraftingScene.new()
	add_child(page)
	await _frames(6)
	page.select_category(1)
	page.ok()
	await _frames(4)
	page.select(page.list.find_custom(func(r): return int(r.id) == recipe))
	await _frames(8)
	await _shot("%s_craft_%s" % [tag, name])
	page.queue_free()
	await _frames(3)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t919_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		var s := _tq_state()
		var tag: String = v[0]
		await _shot_craft(tag, P.RECIPE_STAR, "short")
		await _shot_item(tag, P.RED_SOURCE, "red")
		await _shot_item(tag, P.ALIEN_SOURCE, "alien")
		await _shot_item(tag, P.STAR_FIRE, "star")
		await _shot_item(tag, P.VEIN_BONE, "vein")
		s.gain_item(P.RED_SOURCE, 3)
		s.gain_item(P.ALIEN_SOURCE, 3)
		await _shot_craft(tag, P.RECIPE_STAR, "ready")
		XCrafting.craft(s, XCrafting.recipe(P.RECIPE_STAR))
		await _shot_craft(tag, P.RECIPE_VEIN, "second")
		await _shot_relic(tag, 181, "core")
		var core: Dictionary = XTianqiJinran._bound_source(s, 181)
		L.set_form(core, "red")
		await _shot_relic(tag, 181, "core_star")
		L.set_form(core, "alien")
		await _shot_relic(tag, 181, "core_vein")
		await _shot_relic(tag, 182, "skull")
		XTianqiFukong.set_miemiezi_king(s.actor(182), true)
		await _shot_relic(tag, 182, "skull_king")
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
