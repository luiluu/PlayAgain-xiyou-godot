extends "res://tests/t1027_shots.gd"
## 工具（不是专项）：T1028 实机图：战斗里打开状态详情（走真入口 _open_status）、队伍栏护盾数、法宝详情、移时。要真窗口：
##   godot --audio-driver Dummy --path 01_Godot工程 res://tests/t1028_shots.tscn -- --out=<目录>
const TEAM_B := [117, 82, 115, 13]


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var kit := Kit.new("t1028_shots")
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XTianqiSkills.reload_table()
	var s := XTianqi.start_new_game(3, "jianxian", [13])
	XTianqi.take_pending()
	for id in TEAM_B:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		if not s.party.has(id):
			s.party.append(id)
		s.actor(id).change_level(80)
	s.map_id = 4
	XState._become_current(s)
	for row in [[117, 4556], [82, 3639], [115, 4561]]:
		_wear(s, s.actor(row[0]), row[1])
	for id in TEAM_B:
		s.actor(id).recover_all()

	var equip := XEquipScene.new()
	add_child(equip)
	await _frames()
	equip.actor_index = s.party.find(82)
	equip._slot = _wear(s, s.actor(82), 3639)
	equip._mode = "slot"
	equip._refresh()
	await _frames(20)
	await _shot("1_法宝详情_乱时")
	equip.queue_free()
	await _frames()

	var sc := XBattleScene.new()
	sc.setup(8, true, false, XDB.map(5))
	add_child(sc)
	for i in 1800:
		if sc.inputting or sc.logic.is_over():
			break
		await get_tree().physics_frame
	var lg := sc.logic
	print("ACTORS ", lg.actors.map(func(a): return a.actor_id), " inputting ", sc.inputting)
	for a in lg.actors:
		a.hp = a.mhp
		a.shield = 3510.0
		for st in [11721, 11722, 11724, 11723, 11726].slice(0, 5 if a.actor_id != 13 else 1):  # 状态格越多，名字那一行越窄
			lg._state_add(a, st)
	sc.show_views(lg.views())
	await _frames(20)
	await _shot("2_队伍栏护盾")
	lg.act(s.actor(82), XDB.rec("Skills", 11715), s.actor(82))
	lg.act(s.actor(115), XDB.rec("Skills", 5758), lg.enemies[0])
	print("STATES ", s.actor(82).state_ids, " ", s.actor(115).state_ids)
	for id in [115, 82]:
		sc._open_status(s.actor(id))
		await _frames(20)
		print("PANEL ", sc.status_panel != null)
		await _shot("3_状态详情_%d" % id)
		if id == 115 and sc.status_panel != null:  # 下一条：水息
			for down in [true, false]:
				var ev := InputEventKey.new()
				ev.keycode = KEY_DOWN
				ev.physical_keycode = KEY_DOWN
				ev.pressed = down
				Input.parse_input_event(ev)
				await _frames(10)
			await _shot("4_状态详情_水息")
		if sc.status_panel != null:
			sc.status_panel.close()
		await _frames()
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
