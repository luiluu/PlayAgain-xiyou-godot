extends Node
## 工具（不是专项）：T885 弱者专属卡 5A 的头顶角标截图（冻疮 N、图腾 X、刀剑／长兵／重兵、凝神 N、魂环 N）。要真窗口：
##   godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t885_badge_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const SIZES := [[1280, 720], [1600, 720]]
const TEAMS := [[5, 25, 69, 74], [105, 69, 25, 74]]
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wear(a: XActor, key: String) -> void:
	a.keep_unequippable = true
	var inst := {"kind": "weapon", "base": 1, "etypeId": 1, "name": "测试兵器", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "wtypeId": 11 if key == "w69" else 1}
	inst[XTianqiWeakAffix.ITEM_KEY] = {"key": key}
	a.equips[0] = inst
	a.param_mark_dirty()
	a.param_refresh()
	var e: Dictionary = XTianqiWeakAffix.data().entries[key].duplicate(true)
	e.enabled = true
	XTianqiWeakAffix.test_entries[key] = e


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t885_badge_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XMessageBox.auto = true
	XUiSkin.FORCE = true
	for wh in SIZES:
		var win := get_window()
		win.unresizable = false
		win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if float(wh[0]) / wh[1] > 1.8 else Window.CONTENT_SCALE_ASPECT_KEEP
		win.size = Vector2i(wh[0], wh[1])
		await get_tree().create_timer(0.6).timeout
		for team in TEAMS:
			seed(20261222)
			var s := XTianqi.start_new_game(3, "jianxian", team)
			XTianqi.take_pending()
			for id in team:
				XTianqi._joining = true
				s.add_actor(id)
				XTianqi._joining = false
			s.map_id = 4
			XState._become_current(s)
			for id in team:
				_wear(s.actor(id), "w%d" % id)
			for id in team:  # 1 级开场就被打倒，角标画不出来
				s.actor(id).change_level(99)
				s.actor(id).param_refresh()
				s.actor(id).recover_all()
			var scene := XBattleScene.new()
			scene.setup(144, true, false, XDB.map(5))
			for e in scene.logic.enemies if scene.logic != null else []:
				e.add_param(2, 1.0 - float(e.param(2)))
				e.add_param(4, 1.0 - float(e.param(4)))
			add_child(scene)
			for i in 900:
				if scene.inputting:
					break
				await get_tree().physics_frame
			var lg: XBattleLogic = scene.logic
			var foes: Array = lg.alive(lg.enemies)
			if team.has(5):
				XTianqiWeakB5A._freeze(lg, s.actor(5), foes[0], 3)
			if team.has(105):
				XTianqiWeakAffix.stock(lg, s.actor(105), "w105").step = 2
			XTianqiWeakAffix.stock(lg, s.actor(25), "w25").got = ["龟"]
			lg._state_add(s.actor(74), XTianqiWeakB5A.CALM)
			XTianqiWeakAffix.stock(lg, s.actor(74), "w74").extra = 1
			await _frames(20)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.save_png(out_dir.path_join("badges_%s_%dx%d.png" % [str(team[0]), wh[0], wh[1]]))
			print("SHOT %s input=%s foes=%d size=%s shown=%s" % [str(wh), scene.inputting, foes.size(), str(img.get_size()), str(scene.tianqi_weak_badges.shown.values() if scene.tianqi_weak_badges != null else "无")])
			scene.queue_free()
			await _frames(5)
	XTianqiWeakAffix.test_entries.clear()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
