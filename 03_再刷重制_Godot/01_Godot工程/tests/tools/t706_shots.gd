extends Node
## 工具（不是专项）：T706 图鉴占位角色截图（剪影态、测试模式全貌；新界面＋旧界面）。要真窗口：
##   godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t706_shots.tscn -- --out=<目录> [--suffix=_old]（旧界面加启动参数 --ui-skin=old）
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var out_dir := ""
var suffix := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--suffix="):
			suffix = arg.substr(9)
	_run.call_deferred()


func _frames(n := 20) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(2)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name, " ", img.get_width(), "x", img.get_height())


func _book(id: int, name: String) -> void:
	var ab := XActorBook.new()
	add_child(ab)
	await _frames(5)
	ab.select(XActorBook.index_ids().find(id))
	await _frames(12)
	await _shot(name + suffix)
	ab.queue_free()
	await _frames(3)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	var dir := TestEnv.isolate("t706_shots")
	for p in [XTestMode.unlock_override, XTestMode.state_override]:
		DirAccess.remove_absolute(p)   # 上一轮留下的测试模式文件要清掉，否则剪影态截成全貌
	XSplashScreen.shown = true
	XUiSkin.FORCE = XUiSkin.cli_mode() != 0
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	await _book(181, "01_剪影态_181芙空")
	await _book(182, "02_剪影态_182咩咩子")
	# 测试模式开：全貌
	var f := FileAccess.open(XTestMode.unlock_override, FileAccess.WRITE)
	f.store_string("1")
	f.close()
	var g := FileAccess.open(XTestMode.state_override, FileAccess.WRITE)
	g.store_string("1")
	g.close()
	XTestMode._on_loaded_from = "<unloaded>"
	await _book(181, "03_测试模式全貌_181芙空")
	await _book(182, "04_测试模式全貌_182咩咩子")
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit(0)
