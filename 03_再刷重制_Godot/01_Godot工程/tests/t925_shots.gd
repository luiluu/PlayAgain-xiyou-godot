extends "res://tests/t915_shots.gd"
## 工具（不是专项）：T925 里德六道神环截图＋每帧开销。电脑 1280×720、手机 2340×1080：六道各亮、整圈闪、上下排、倒下、地图四向、状态栏图标。
## 用法：占槽.py --label T925 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/t925_shots.tscn -- --out=<目录> [--only=1280|phone] [--part=battle|map|cost]

var only := ""
var part := ""


func _opts() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.substr(7)
		if arg.begins_with("--part="):
			part = arg.substr(7)


## 窗口被别的窗口盖住时引擎停画，等 frame_post_draw 会卡死：直接强制画一帧
func _shot(name: String) -> void:
	XSkinNoticeLane.reset()
	await _frames(4)
	RenderingServer.force_draw(false)
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.9)
	print("SHOT ", name)


func _back(name: String) -> Texture2D:
	return load(XDB.img_path("battlebacks1", name))


func _open(order: Array, back: String) -> XBattleScene:
	var s := _reid_state()
	s.party.assign(order)
	for i in s.battle_slots.size():
		s.set_battle_slot(i, int(order[i]) if i < order.size() else 0)
	var b := XBattleScene.new()
	b.setup(2, true, false, {})
	if back != "":
		b.snapshot = _back(back)
	add_child(b)
	for e in b.logic.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
	for i in 1200:
		if b.cmd_win != null and b.cmd_win.active:
			break
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	return b


func _put(b: XBattleScene, pos: int, layers := 0) -> void:
	var a := XState.current.actor(REID)
	var d := XTianqiReid.data(a)
	d.pos = pos
	d.steps = pos
	d.walked = range(pos)
	d.layers = layers
	XTianqiReid._sync(b.logic, a)
	b._refresh_status()


func _close(b: XBattleScene) -> void:
	b.bgm.stop()
	await _page_done(b)


func _battle(tag: String) -> void:
	for row in [["up", [REID, 8, 9, 10], "Cobblestones4"], ["low", [8, 9, 10, REID], "Dirt1"], ["mid", [8, REID, 9, 10], ""]]:
		var b := await _open(row[1], row[2])
		var a := XState.current.actor(REID)
		var sp: XBattlerSprite = b.sprites[a]
		print("ROW ", row[0], " home=", sp.home, " all=", b.logic.actors.map(func(x): return [x.actor_id, b.sprites[x].home, b.sprites[x].z_index]))
		if row[0] == "mid":
			_put(b, 5, 3)
			await get_tree().create_timer(0.5).timeout
			await _shot("%s_%s_icons" % [tag, row[0]])
			await _close(b)
			continue
		for i in 6:
			_put(b, i)
			await get_tree().create_timer(0.5).timeout
			await _shot("%s_%s_dao%d" % [tag, row[0], i])
		XTianqiReidHalo.note(sp, {"type": "reid_layer", "wheel": {"start": 0, "walked": [], "last": 5, "next": 0, "layers": 1, "hold": false}})
		await get_tree().create_timer(0.25).timeout
		await _shot("%s_%s_flash" % [tag, row[0]])
		sp.set_motion("dead")
		a.hp = 0.0
		a.add_state(1)
		await get_tree().create_timer(0.4).timeout
		await _shot("%s_%s_dead" % [tag, row[0]])
		await _close(b)


## 轮到里德：指令栏打开时一张，再真打一下（天道，走满一圈），出招途中连拍
func _act(tag: String) -> void:
	for row in [["front", [REID, 8, 9, 10]], ["back", [8, 9, REID, 10]]]:
		var b := await _open(row[1], "Cobblestones4")
		for n in 12:
			for i in 1200:
				if b.cmd_win != null and b.cmd_win.active:
					break
				await get_tree().process_frame
			if _cmd_text(b).contains("英勇打击"):
				break
			b._picked.emit("guard")
			await _frames(4)
		_put(b, 5)
		await get_tree().create_timer(0.6).timeout
		await _shot("%s_act_%s_cmd" % [tag, row[0]])
		if row[0] == "back":
			await _close(b)
			continue
		b._picked.emit("attack")
		await _frames(6)
		b._picked.emit(b.logic.enemies[0])
		for i in 9:
			await get_tree().create_timer(0.22).timeout
			await _shot("%s_act_%s_%d" % [tag, row[0], i])
		await _close(b)


func _map(tag: String) -> void:
	for m in [["light", 4, 18, 15, 0], ["dark", 4, 14, 13, 0], ["queue", 4, 9, 16, 1]]:
		var s := _reid_state()
		s.set_variable(20, 1)
		if m[4] == 1:
			s.party.assign([8, REID, 9, 10])
			for i in s.battle_slots.size():
				s.set_battle_slot(i, int(s.party[i]) if i < s.party.size() else 0)
			s.followers_visible = true
		s.map_id = m[1]
		s.x = m[2]
		s.y = m[3]
		for k in ["rift1", "rift2", "rift3", "rift4"]:
			(XConfig._values.codexWhisperSeen as Array).append(k)
		XRift.clear_cache()
		var map := XMapScene.new()
		add_child(map)
		for _f in 300:
			await get_tree().process_frame
			if map.player != null and map.map_id == int(m[1]) and not map.busy:
				break
		await _frames(60)
		if m[4] == 1:
			for i in 7:  # 真走几步，跟随者拉开
				for w in 60:
					if not map.player.is_moving():
						break
					await get_tree().physics_frame
				map.player.move_speed = 5
				map.player.move_straight(6 if i < 4 else 8)
				await _frames(3)
				if i in [3, 6]:
					await _shot("%s_map_queue_%d" % [tag, i])
			map.queue_free()
			await _frames(8)
			continue
		for d in [2, 4, 6, 8]:
			map.player.set_direction(d)
			for f in map.followers:
				f.set_direction(d)
			await _frames(4)
			await _shot("%s_map_%s_dir%d" % [tag, m[0], d])
		map.queue_free()
		await _frames(8)


## 每帧开销：同一个画面神环开、关各量 150 帧的渲染时间，另单量脚本
func _cost() -> void:
	var b := await _open([REID, 8, 9, 10], "")
	var h := XTianqiReidHalo.of(b.sprites[XState.current.actor(REID)])
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for k in ["on", "off", "on", "off"]:
		h.process_mode = Node.PROCESS_MODE_INHERIT if k == "on" else Node.PROCESS_MODE_DISABLED
		h.visible = k == "on"
		await _frames(20)
		var cpu := []
		var gpu := []
		for i in 150:
			await get_tree().process_frame
			RenderingServer.force_draw(false)
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(vp))
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		cpu.sort()
		gpu.sort()
		print("COST halo=%s 渲染 CPU 中位 %.3f ms GPU 中位 %.3f ms 绘制次数 %d" % [k, cpu[75], gpu[75], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	h.process_mode = Node.PROCESS_MODE_INHERIT
	var t := Time.get_ticks_usec()
	for i in 2000:
		h._sync(0.016)
	print("COST 脚本每帧 %.1f us（停着）" % [(Time.get_ticks_usec() - t) / 2000.0])
	await _close(b)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	_opts()
	TestEnv.isolate("t925_shots_" + only + part)
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		if only != "" and only != v[0]:
			continue
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		if part in ["", "battle"]:
			await _battle(v[0])
		if part in ["", "act"]:
			await _act(v[0])
		if part in ["", "map"]:
			await _map(v[0])
		if part in ["", "cost"]:
			await _cost()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
