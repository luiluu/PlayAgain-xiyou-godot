extends "res://tests/tools/t855_shots.gd"
## 工具（不是专项）：T945 首领状态栏截图：四骑士、银角双首领、哮天犬双首领、替身守层者；收起、展开各一张，1280×720 和 1600×720。
## 用法：godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t945_shots.tscn -- --out=<目录>
const CASES := [["war", 0], ["famine", 0], ["death", 0], ["plague", 0], ["silver", 462], ["hound", 720], ["standin", 761]]
const SecondBar := preload("res://tests/t945_second_bar.gd")
const MARKS := [26, 48, 70, 89, 91, 243]


func _boss_shot(kind: String, troop: int, tag: String, second := false) -> void:
	var s := _state([163, 122, 131, 100])
	if troop == 0:
		if not XTianqiHorsemen.prepare(kind, s, "body"):
			print("T945 没开成 ", kind)
			return
		troop = int(XTianqiLine.data(kind).shell_troop)
	var b := XBattleScene.new()
	b.setup(troop, true, false, {})
	add_child(b)
	await _cmd_ready(b)
	for e in b.logic.enemies:
		if XBossStatus.is_panel_boss(e):
			for id in MARKS:
				b.logic._state_add(e, id)
	print("T945 SHOT ", kind, " 首领 ", b.boss_panel.bosses().map(func(e): return [e.enemy_id, e.display_name(), e.state_ids.size()]))
	if second:  # 双首领：刚打到第二只，状态栏跟过去
		b.boss_panel._last_hit = b.boss_panel.bosses()[1]
		tag = "second_" + tag
	await _secs(1.2)
	await _shot("%s_%s" % [kind, tag])
	b.boss_panel.click_bar()
	await _secs(0.6)
	await _shot("%s_open_%s" % [kind, tag])
	b.queue_free()
	await _frames(6)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t945_shots")
	XSplashScreen.shown = true
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var part := "all"  # --part=a：1280 宽逐只；b：1600 宽和「刚打到第二只」；cd：第二只带倒计时胶囊、开技能列表
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = a.substr(7)
	for sz in [Vector2i(1280, 720), Vector2i(1600, 720)]:
		if part == ("a" if sz.x == 1600 else "b"):
			continue
		var win := get_window()
		win.content_scale_size = sz
		win.size = sz
		await _frames(12)
		if part == "cd":  # 双首领第二只＋倒计时胶囊，收起和开着技能列表
			var o := await SecondBar.open(self)
			await _secs(1.0)
			await _shot("cd_%dx%d" % [sz.x, sz.y])
			await SecondBar.open_list(self, o[0])
			await _shot("cd_list_%dx%d" % [sz.x, sz.y])
			SecondBar.close(o[0])
			await _frames(6)
			continue
		for c in CASES:
			if sz.x == 1280 or c[0] in ["war", "silver"]:
				await _boss_shot(c[0], c[1], "%dx%d" % [sz.x, sz.y])
			if sz.x == 1600 and c[0] in ["silver", "hound"]:
				await _boss_shot(c[0], c[1], "%dx%d" % [sz.x, sz.y], true)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
