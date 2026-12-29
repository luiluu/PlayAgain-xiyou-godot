extends Node
## 工具（不是专项）：T886 技能等级界面截图。要真窗口：
##   07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t886_shots.tscn -- --out=<目录>
## 两套：1280×720、手机横屏（2340×1080，触屏）。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const T := preload("res://tests/xiyou_tianqi_skill_text.gd")
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 10) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.6).timeout
	await _frames(12)


func _skill(tag: String, s: XState, actor: int, id: int) -> void:
	var page := XSkillScene.new()
	page.actor_index = s.party.find(actor)
	add_child(page)
	await _frames(4)
	var types := page.types()
	page.type_index = maxi(0, types.find(int(XDB.rec("Skills", id).stypeId)))
	page.mode = "list"
	page.index = maxi(0, page.entries().find_custom(func(x): return int(x.id) == id))
	page._refresh()
	await _shot(tag)
	page.queue_free()
	await _frames(3)


func _equip(tag: String, s: XState, actor: int, slot: int, detail_tab := -1) -> void:
	var page := XEquipScene.new()
	page.actor_index = s.party.find(actor)
	add_child(page)
	await _frames(4)
	page._slot = slot
	page._mode = "item"
	page._item_index = 0
	page._cand_rev += 1
	page._refresh()
	await _frames(3)
	if detail_tab >= 0:
		page.skin.toggle_detail()
		page.skin.detail.choose(detail_tab)
		page.skin.detail.scroll_by(9999.0)
	await _shot(tag)
	page.queue_free()
	await _frames(3)


## 挂机设置的技能顺序，连同一条技能升级提示
func _hang(tag: String, a: XActor) -> void:
	var page := XHangUpSubPage.new()
	page.kind = "order"
	page.actor = a
	add_child(page)
	XSkinNoticeLane.push(XSkillNotice.lane_item({"actorId": 2, "skillId": 504, "actorName": a.display_name(), "skillName": "绿光普照", "from": 9, "to": 10}))
	await _frames(30)
	await _shot(tag)
	page.queue_free()
	await get_tree().create_timer(6.0).timeout


## 战斗：技能列表（带说明卡）和跳出的技能名
func _battle(tag: String, s: XState, a: XActor) -> void:
	XMessageBox.auto = true
	var b := XBattleScene.new()
	b.setup(2, true, false, XDB.map(5))
	add_child(b)
	for i in 900:
		if b.cmd_win != null:
			break
		await get_tree().process_frame
	XMessageBox.auto = false
	await _frames(60)
	XSkinBattle.help_open = true
	var list: Array = b.logic.battle_skills(a).filter(func(x): return int(x.stypeId) == int(XDB.rec("Skills", 504).stypeId))
	a.mp = a.max_mp() if a.has_method("max_mp") else float(a.mmp)
	b._active = a   # 说明卡按行动者算
	b._pick_from_list(a, list, false, maxi(0, list.find_custom(func(x): return int(x.id) == 504)))
	b._log_action(XDB.rec("Skills", 504), a)
	await _frames(40)
	await _shot(tag)
	b.queue_free()
	await _frames(5)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t886_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	T.switches(true)
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		var s := T.state(30)
		for m in s.members():
			m.change_level(80)
		var a := s.actor(2)
		T.learn(a, 504, 10)
		XSkillMastery._write(a, 102, 10, 0)
		XSkillMastery._write(a, 161, 7, 3)
		T.wear(a, 2, 504)
		a.equips[3] = T.gear("测试", [T.entry(2, 102)])
		await _skill("%s_1_twelve" % v[0], s, 2, 504)
		await _skill("%s_2_not_full" % v[0], s, 2, 161)
		T.wear(a, 4, 504)
		await _skill("%s_3_over" % v[0], s, 2, 504)
		var b := s.actor(56)
		T.learn(b, 5497, 10)
		T.wear(b, 3, 5497)
		await _skill("%s_4_long_name" % v[0], s, 56, 5497)
		XSkillMastery._write(a, 161, 10, 0)
		T.wear(a, 3, 161)
		await _skill("%s_8_dot_name" % v[0], s, 2, 161)
		T.wear(a, 3, 504)
		await _battle("%s_9_battle" % v[0], s, a)
		await _hang("%s_10_hangup" % v[0], a)
		XSkillMastery._write(a, 161, 7, 3)
		# 装备：身上那件点的是自己，候选点的是别人；换上去从 13 掉到 12
		a.change_level(90)
		var slot: int = T.dress(s, a, 3, 504)[0]
		var other := T.piece(s, a, slot, [T.entry(3, 506), {"key": "cri", "tier": 4, "grade": "normal", "extra": {}}])
		s.gear.clear()
		s.gear.append(other)
		print("GEAR ", other.get("name", "?"), " slot ", slot, " lv ", XSkillMastery.actual(a, 504))
		await _equip("%s_5_equip_idle" % v[0], s, 2, slot)
		await _equip("%s_5b_idle_detail" % v[0], s, 2, slot, 0)
		await _equip("%s_6_equip_compare" % v[0], s, 2, slot, 1)
		T.learn(a, 504, 7)
		T.wear(a, 0, 504)
		s.set_variable(20, 15)
		XTianqiSkillText.hall_toast(4)   # 清掉摆场景时记下的
		s.set_variable(20, 16)
		XToast.show_text(XTianqiSkillText.hall_toast(4))
		await _skill("%s_7_capped" % v[0], s, 2, 504)
		await get_tree().create_timer(5.0).timeout   # 等提示收掉，别带进下一套
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
