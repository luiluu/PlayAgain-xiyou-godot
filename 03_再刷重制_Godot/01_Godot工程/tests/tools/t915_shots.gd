extends "res://tests/tools/t913_shots.gd"
## 工具（不是专项）：T915 轮回者·里德实机截图（1280×720 与手机横屏 2340×1080）：战斗指令栏、技能页（英勇打击、决心换起手道）、图鉴、人物页、六道木剑卡。
## 用法：占槽.py --label T915 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t915_shots.tscn -- --out=<目录>

const REID := 183


func _reid_state() -> XState:
	XTianqiPlaceholders.unlock_override = {REID: true}
	var s := XTianqi.start_new_game(3, "lianyu", [8, 9, 10])
	XTianqi.take_pending()
	XState.current = s
	for id in [REID, 8, 9, 10]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	s.set_variable(20, 30)
	s.party.assign([REID, 8, 9, 10])
	for i in s.battle_slots.size():
		s.set_battle_slot(i, int(s.party[i]) if i < s.party.size() else 0)
	for aid in s.party:
		s.actor(aid).change_level(80)
		s.actor(aid).refresh_passive()
		s.actor(aid).recover_all()
	return s


func _shot(name: String) -> void:
	if not name.ends_with("_skill_resolve"):  # 那一张就是要看提示条，别的都先清掉
		XSkinNoticeLane.reset()
	await super(name)


func _page_done(page: Node) -> void:
	page.queue_free()
	await _frames(4)


func _shot_skill(tag: String) -> void:
	var page := XSkillScene.new()
	page.actor_index = 0
	add_child(page)
	await _frames(6)
	var go := func(id: int) -> void:
		for t in page.types().size():
			page.type_index = t
			var at: int = page.entries().find_custom(func(k): return int(k.id) == id)
			if at >= 0:
				page.index = at
				break
		page.mode = "list"
		page._refresh()
	go.call(11701)
	await _frames(10)
	await _shot(tag + "_skill_dao")
	go.call(XTianqiReid.RESOLVE)
	await _frames(6)
	page.ok()
	await _frames(10)
	await _shot(tag + "_skill_resolve")
	go.call(11702)
	await _frames(10)
	await _shot(tag + "_skill_dao_after")
	while XTianqiReid.start_of() != 0:
		XTianqiReid.cycle_start(XState.current)
	await _page_done(page)


func _shot_book(tag: String) -> void:
	var b := XActorBook.new()
	add_child(b)
	await _frames(6)
	b.select(XActorBook.index_ids().find(REID))
	await _frames(10)
	await _shot(tag + "_book")
	await _page_done(b)


func _shot_status(tag: String) -> void:
	var page := XStatusPage.new()
	add_child(page)
	await _frames(4)
	page.set_page(0)
	await _frames(10)
	await _shot(tag + "_status")
	await _page_done(page)


func _shot_battle(tag: String) -> void:
	var b := XBattleScene.new()
	b.setup(2, true, false, {})
	add_child(b)
	for e in b.logic.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
	var ready := func() -> bool: return b.cmd_win != null and b.cmd_win.active
	var me := XState.current.actor(REID)
	for n in 12:  # 轮到里德为止，别人都防御
		for i in 1200:
			if ready.call():
				break
			await get_tree().process_frame
		if _cmd_text(b).contains("英勇打击"):
			break
		b._picked.emit("guard")
		await _frames(4)
	print("CMD ", tag, " ", b.cmd_win.entries.map(func(e): return str(e.text)), " states=", me.state_ids)
	await get_tree().create_timer(0.6).timeout
	await _shot(tag + "_battle_cmd")
	b.cmd_win.select(b.cmd_win.entries.find_custom(func(e): return str(e.key) == "stype:1"))  # 先选中「战技」再打开，列表标题才是「战技」
	await _frames(2)
	b._picked.emit("stype:1")
	await get_tree().create_timer(0.6).timeout
	await _shot(tag + "_battle_list")
	b.bgm.stop()
	await _page_done(b)


func _cmd_text(b: XBattleScene) -> String:
	return str(b.cmd_win.entries if b.cmd_win != null else "")


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t915_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		_reid_state()
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		await _shot_skill(v[0])
		await _shot_book(v[0])
		await _shot_status(v[0])
		await _shot_battle(v[0])
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
