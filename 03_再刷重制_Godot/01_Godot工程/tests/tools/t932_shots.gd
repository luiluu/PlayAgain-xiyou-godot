extends "res://tests/tools/t931_shots.gd"
## 工具（不是专项）：T932 启封 28 层深渊武器截图（1280×720 与手机横屏 2340×1080）：换装页五把的卡、28 层两张深渊商人的货架列表。
## 用法同 t931_shots，场景换成 t932_shots.tscn。


## 完整装备池那一页，光标停在新上架的那把
func _shelf(m: int, tag: String) -> void:
	var page := XMerchant29Page.new()
	add_child(page)
	await _frames(10)
	page.preview()
	await _frames(6)
	for i in page.rows.size():
		if int(page.rows[i].item.id) == (8315 if m == 211 else 8316):
			page.tree.list.select(i)
			print("SHELF ", m, " rows=", page.rows.size(), " at=", i)
	await _frames(10)
	await _shot("%s_货架_%d" % [tag, m])
	page.queue_free()
	await _frames(4)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t932_shots")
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
		for id in [1861, 1862, 1866, 1867, 8315]:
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
		for m in [211, 210]:
			s.map_id = m
			s.flags[XAbyssMerchant.RUN_FLAG] = {"sequence": 1, "claimed": true, "appeared": true, "used": 0, "seed": 1,
				"identity": {"key": XAbyssMerchant.layer_key(m), "kind": "深渊商人", "map": m}}
			await _shelf(m, str(v[0]))
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
