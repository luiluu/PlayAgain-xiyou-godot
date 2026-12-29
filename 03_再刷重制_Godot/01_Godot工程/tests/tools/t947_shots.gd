extends Node
## 工具（不是专项）：T947 启封深渊 6 个新图标截图（1280×720 与手机横屏 2340×1080）：深渊商人货架（184、223、211、210）、6 把的卡面。
## 用法：占槽.py --label T947 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t947_shots.tscn -- --out=<目录>
const Kit := preload("res://tests/lib/tq_save_kit.gd")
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


## 完整装备池那一页，光标停在这张图的第一把新武器上
func _shelf(m: int, tag: String) -> void:
	var page := XMerchant29Page.new()
	add_child(page)
	await _frames(10)
	page.preview()
	await _frames(6)
	var at := -1
	for i in page.rows.size():
		if at < 0 and XTianqiAbyssWeapons.is_icon(int(page.rows[i].item.get("iconIndex", 0))):
			at = i
	page.tree.list.select(at)
	await _frames(10)
	print("SHELF ", m, " rows=", page.rows.size(), " first_new=", at)
	await _shot("%s_货架_%d" % [tag, m])
	page.queue_free()
	await _frames(4)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t947_shots")
	XSplashScreen.shown = true
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var s := Kit.new_game()
	var a: XActor = s.actor(int(s.party[0]))
	a.change_level(80)
	a.keep_unequippable = true
	for v in [["pc", 1280, 720], ["phone", 2340, 1080]]:
		await _win(v[1], v[2])
		for id in [8301, 8305, 8306, 8313, 8315, 8316]:
			a.equips[0] = XGear.create("weapon", id, s)
			a.param_mark_dirty()
			a.refresh_passive()
			var eq := XEquipScene.new()
			eq.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			add_child(eq)
			await _frames(10)
			eq.actor_index = 0
			eq._slot = 0
			eq._refresh()
			await _frames(10)
			await _shot("%s_卡_%d" % [v[0], id])
			eq.queue_free()
			await _frames(4)
		for m in [184, 223, 211, 210]:
			s.map_id = m
			s.flags[XAbyssMerchant.RUN_FLAG] = {"sequence": 1, "claimed": true, "appeared": true, "used": 0, "seed": 1,
				"identity": {"key": XAbyssMerchant.layer_key(m), "kind": "深渊商人", "map": m}}
			await _shelf(m, str(v[0]))
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
