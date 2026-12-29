extends "res://tests/tools/t586_shots.gd"
## 工具（不是专项）：T855 弱者专属词条批 1A 截图：战斗里六人的角标、装备页（本人／别人变灰）、图鉴，1280×720 和 1600×720。
## 用法：godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t855_shots.tscn -- --out=<目录>
const KEYS := {34: "w34", 57: "w57", 61: "w61", 62: "w62", 73: "w73", 75: "w75"}
const LEARN := {34: [1016, 1017], 57: [5311], 61: [5522, 5526], 62: [10715, 5448, 4506], 73: [5120, 2731], 75: [5123, 2684]}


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
	for a in b.logic.actors:
		var key: String = KEYS.get(int(a.actor_id), "")
		if key == "w62":
			var m := {}
			for i in b.logic.enemies.size():
				m[b.logic.enemies[i]] = mini(3, i + 1)
			XTianqiWeakAffix.stock(b.logic, a, key).nails = m
		elif key != "":
			XTianqiWeakAffix.stock(b.logic, a, key).n = XTianqiWeakStock.cap_of(a, key) - 1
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
	TestEnv.isolate("t855_shots")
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
		await _battle_shot([34, 57, 61, 73], "battle_a_" + tag)
		await _battle_shot([62, 75, 34, 57], "battle_b_" + tag)
		var s := _state([73, 1, 57])
		await _equip_shot(73, false, "equip_owner_" + tag)
		var loose: Dictionary = s.actor(73).equips[0]
		s.actor(73).equips[0] = null
		s.gear.append(loose)
		await _equip_shot(1, true, "equip_other_gray_" + tag)
		var ab := XActorBook.new()
		add_child(ab)
		await _frames(10)
		ab.select(XActorBook.index_ids().find(73))
		await _frames(8)
		await _shot("book_" + tag)
		ab.queue_free()
		await _frames(4)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
