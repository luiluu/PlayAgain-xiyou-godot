extends "res://tests/tools/t586_shots.gd"
## 工具（不是专项）：T882 弱者专属词条卡 2A 截图：战斗里的角标（下一幕、可重掷、伤口、三色剑意、待水龙）、七人的装备页、图鉴，1280×720 和 1600×720。
## 用法：godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t882_shots.tscn -- --out=<目录>
const KEYS := {6: "w6", 19: "w19", 30: "w30", 55: "w55", 66: "w66", 90: "w90", 91: "w91"}
const LEARN := {6: [164], 19: [6929, 731], 30: [596, 597], 55: [2076, 2078], 66: [4508], 90: [7451, 10726], 91: [7472, 7473]}


func _state(lineup: Array) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
		var a: XActor = s.actor(id)
		a.change_level(75)
		for k in LEARN.get(id, []):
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


func _battle_shot(lineup: Array, name: String) -> void:
	_state(lineup)
	var b := XBattleScene.new()
	b.setup(2, true, false, {})
	add_child(b)
	await _cmd_ready(b)
	var lg = b.logic
	for a in lg.actors:
		var st := XTianqiWeakAffix.stock(lg, a, KEYS.get(int(a.actor_id), ""))
		match int(a.actor_id):
			19: st.merge({"act": 1, "finale": true})
			30: st.last = 596
			55: XTianqiWeakMarks.put(lg, a, "w55", lg.enemies[0], 5)
			90: st.tri = true
			91: st.merge({"id": 7472, "turn": lg.turn})
	await _secs(1.2)
	await _shot(name)
	b.queue_free()
	await _frames(6)


func _equip_shot(who: int, item_mode: bool, name: String) -> void:
	var s := XState.current
	var eq := XEquipScene.new()
	eq.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(eq)
	await _frames(10)
	eq.actor_index = s.party.find(who)
	eq._slot = 0
	if item_mode:
		eq._mode = "item"
		eq._refresh()
		var c := eq.candidates()
		for i in c.size():
			if XTianqiWeakAffix.item_key(c[i].rec) != "":
				eq._item_index = i
	eq._refresh()
	await _frames(8)
	await _shot(name)
	if item_mode:   # 「全部属性与词条」详情里的变灰
		eq.skin.expanded = true
		eq._refresh()
		await _frames(8)
		await _shot(name.replace("gray", "gray_detail"))
	eq.queue_free()
	await _frames(4)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t882_shots")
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
		var tag := "%dx%d" % [sz.x, sz.y]
		await _battle_shot([19, 30, 90, 91], "battle_a_" + tag)
		await _battle_shot([55, 6, 66, 91], "battle_b_" + tag)
		for id in KEYS:
			if sz.x != 1280 and not [30, 55].has(id):
				continue  # 1600 只抽字最长的两张
			_state([id, 1])
			await _equip_shot(id, false, "equip_%s_%s" % [KEYS[id], tag])
			var ab := XActorBook.new()
			add_child(ab)
			await _frames(10)
			ab.select(XActorBook.index_ids().find(id))
			await _frames(8)
			await _shot("book_%s_%s" % [KEYS[id], tag])
			ab.queue_free()
			await _frames(4)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
