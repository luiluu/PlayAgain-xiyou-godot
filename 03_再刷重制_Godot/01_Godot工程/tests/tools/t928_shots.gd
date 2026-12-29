extends Node
## 工具（不是专项）：T928 复核后重拍的两张卡面（1280×720 换装页）：八倍镜、烁能护腿；另拍一张战斗里点开的「流光」状态页。要真窗口：
##   占槽.py --label T928 -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t928_shots.tscn -- --out=<目录>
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
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t928_shots")
	XSplashScreen.shown = true
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.size = Vector2i(1280, 720)
	await _frames(10)
	var s := Kit.new_game()
	var a: XActor = s.actor(int(s.party[0]))
	a.change_level(80)
	a.keep_unequippable = true
	for k in [[4141, "八倍镜"], [2580, "烁能护腿"]]:
		for i in a.equips.size():
			a.equips[i] = null
		var it := XGear.template("armor", k[0])
		var slot := a.equip_slots().find(int(it.etypeId))
		print("SLOT ", k, " ", it.etypeId, " ", slot)
		a.equips[maxi(0, slot)] = it
		a.param_mark_dirty()
		a.refresh_passive()
		var eq := XEquipScene.new()
		eq.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(eq)
		await _frames(10)
		eq.actor_index = 0
		eq._slot = maxi(0, slot)
		eq._refresh()
		await _frames(10)
		await _shot(str(k[1]))
		eq.queue_free()
		await _frames(4)
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000928"))
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := XPartyStatusPanel.open(layer, lg.actors, a)
	await _frames(10)
	await _shot("流光状态页")
	panel.queue_free()
	lg.end_battle(1)
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
