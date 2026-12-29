extends Node
## 工具（不是专项）：T913 五条悟眼罩实机截图（1280×720 与手机横屏 2340×1080）：人物图鉴本命栏、背包眼罩卡（收起／展开）、换装预览（收起／展开），另拍一张神武解卡作同档对照。
## 用法：占槽.py --label T913 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t913_shots.tscn -- --out=<目录>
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


func _tq_state() -> XState:
	XGojo.unlock_override = 1
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	for id in [w[0], XGojo.ACTOR, 172]:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.set_variable(20, 30)
	s.party.assign([XGojo.ACTOR, 172, w[0]])
	for aid in s.party:
		var a := s.actor(aid)
		a.change_level(80)
		a.recover_all()
	return s


func _armor_in_bag(s: XState, base: int) -> Dictionary:
	for e in s.gear:
		if str(e.get("kind", "")) == "armor" and int(e.get("base", 0)) == base:
			return e
	return {}


func _unequip(s: XState, aid: int, base: int) -> void:
	var a := s.actor(aid)
	for i in a.equips.size():
		var e = a.equips[i]
		if e is Dictionary and int(e.get("base", 0)) == base:
			XEquipment.change(s, a, i, null)


func _shot_book(tag: String) -> void:
	var ab := XActorBook.new()
	add_child(ab)
	await _frames(6)
	ab.select(XActorBook.index_ids().find(XGojo.ACTOR))
	await _frames(10)
	await _shot(tag + "_book")
	ab.queue_free()
	await _frames(3)


func _shot_bag(tag: String, base: int, name: String) -> void:
	var page := XItemScene.new()
	add_child(page)
	await _frames(6)
	for i in XShop.CATEGORIES.size():
		if str(XShop.CATEGORIES[i][1]) == "armor":
			page._cat = i
	page._ok()
	await _frames(6)
	for i in page.entries().size():
		if int(page.entries()[i].rec.get("base", 0)) == base and page.entries()[i].rec.has("instanceId"):
			page._index = i
			break
	page._refresh()
	await _frames(8)
	await _shot(tag + "_bag_" + name)
	if page.skin != null and page.skin.get("card") != null:
		page.skin.card.set_expanded(true)
		await _frames(6)
		await _shot(tag + "_bag_" + name + "_full")
		page.skin.card.scroll_by(9999.0)
		await _frames(4)
		await _shot(tag + "_bag_" + name + "_tail")
	page.queue_free()
	await _frames(3)


func _shot_equip(tag: String, base: int) -> void:
	var s := XState.current
	var page := XEquipScene.new()
	page.actor_index = s.party.find(XGojo.ACTOR)
	add_child(page)
	await _frames(6)
	page._slot = s.actor(XGojo.ACTOR).equip_slots().find(XGojo.ARMOR_SLOT_TYPE)
	page._mode = "item"
	page._cand_rev += 1
	var cands := page.candidates()
	for i in cands.size():
		if cands[i] is Dictionary and int(cands[i].get("base", 0)) == base:
			page._item_index = i
	page._refresh()
	await _frames(8)
	await _shot(tag + "_equip")
	if page.skin != null and page.skin.card != null:
		page.skin.card.set_expanded(true)
		await _frames(6)
		await _shot(tag + "_equip_full")
	page.queue_free()
	await _frames(3)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t913_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	var s := _tq_state()
	var mask = XTianqiJinran.bound_item(s, XGojo.ACTOR)
	mask.level = 12.0
	mask.exp = 40.0
	s.actor(XGojo.ACTOR).refresh_passive()
	_unequip(s, XGojo.ACTOR, XGojo.ARMOR)
	_unequip(s, 172, 4581)
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		await _shot_book(v[0])
		await _shot_bag(v[0], XGojo.ARMOR, "mask")
		await _shot_bag(v[0], 4581, "peer")
		await _shot_equip(v[0], XGojo.ARMOR)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
