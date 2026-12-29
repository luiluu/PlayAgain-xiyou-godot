extends "res://tests/tools/t586_shots.gd"
## 工具（不是专项）：T857 弱者专属词条卡 1C 截图：战斗里四人的角标（真火、余气、缠意、欠杀气），1280×720 和 1600×720。
## 用法：godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t857_shots.tscn -- --out=<目录>
const KEYS := {36: "w36", 37: "w37", 78: "w78", 80: "w80"}
const LEARN := {36: [1083, 1086, 1089], 37: [1094, 1098], 78: [3742, 3743], 80: [4448, 4450], 71: [2511]}


func _state(lineup: Array) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
		var a: XActor = s.actor(id)
		a.change_level(75)
		for k in LEARN.get(id, [1083]):
			if not a.skill_ids.has(k):
				a.learn_skill(k)
		a.keep_unequippable = true
		if KEYS.has(id):
			var w: Dictionary = XGear.create("weapon", 1842, s)
			w[XTianqiWeakAffix.ITEM_KEY] = {"key": KEYS[id]}
			s.register_gear(w)
			a.equips[0] = w
		a.param_mark_dirty()
		a.refresh_passive()
		a.recover_all()
	s.map_id = 0
	XState.current = s
	XSkinNoticeLane.clear_kind("toast")
	return s


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t857_shots")
	XSplashScreen.shown = true
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	for k in KEYS.values():
		var e: Dictionary = XTianqiWeakAffix.data().entries[k].duplicate(true)
		e.enabled = true
		XTianqiWeakAffix.test_entries[k] = e
	for sz in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		var win := get_window()
		win.content_scale_size = sz
		win.size = sz
		await _frames(12)
		_state([36, 37, 78, 80])
		var b := XBattleScene.new()
		b.setup(2, true, false, {})
		add_child(b)
		await _cmd_ready(b)
		var lg = b.logic
		for a in lg.actors:
			match int(a.actor_id):
				36: XTianqiWeakB1C.pick_bearer(lg, a)
				37: XTianqiWeakAffix.stock(lg, a, "w37").tp = 50
				78: XTianqiWeakB1C.set_layers(a, 6)
				80: XTianqiWeakAffix.stock(lg, a, "w80").debt = 2
		await _secs(1.2)
		await _shot("battle_%dx%d" % [sz.x, sz.y])
		b.queue_free()
		await _frames(6)
		_state([36, 71, 78, 80])  # 带会火招的队友：真火角标
		b = XBattleScene.new()
		b.setup(2, true, false, {})
		add_child(b)
		await _cmd_ready(b)
		for a in b.logic.actors:
			if int(a.actor_id) == 36:
				XTianqiWeakB1C.pick_bearer(b.logic, a)
		await _secs(1.2)
		await _shot("fire_%dx%d" % [sz.x, sz.y])
		b.queue_free()
		await _frames(6)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
