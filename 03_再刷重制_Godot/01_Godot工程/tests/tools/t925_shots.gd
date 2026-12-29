extends "res://tests/tools/t915_shots.gd"
## 工具（不是专项）：T925 里德六道神环截图＋每帧开销。电脑 1280×720、手机 2340×1080：四个站位、六道各亮、整圈闪、倒下、地图四向与四人排队、状态栏图标。
## 用法：占槽.py --label T925 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t925_shots.tscn -- --out=<目录> [--only=1280|phone] [--part=battle|map|cost]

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


func _open(order: Array, back: String, pos := 0) -> XBattleScene:
	var s := _reid_state()
	s.party.assign(order)
	for i in s.battle_slots.size():
		s.set_battle_slot(i, int(order[i]) if i < order.size() else 0)
	var b := XBattleScene.new()
	b.setup(2, true, false, {})
	if back != "":
		b.snapshot = _back(back)
	add_child(b)
	if pos > 0:
		_put(b, pos)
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
	for row in [["front", [REID, 8, 9, 10], "Cobblestones4"], ["rear", [8, 9, REID, 10], "Cobblestones4"], ["low", [8, 9, 10, REID], "Dirt1"], ["mid", [8, REID, 9, 10], ""]]:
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
		b._refresh_status()
		await get_tree().create_timer(0.4).timeout
		await _shot("%s_%s_dead" % [tag, row[0]])
		await _close(b)


## 轮到里德：指令栏打开时一张，再真打一下（天道，走满一圈），出招途中连拍
func _act(tag: String) -> void:
	for row in [["front", [REID, 8, 9, 10]], ["back", [8, 9, REID, 10]]]:
		var b := await _open(row[1], "Cobblestones4", 5)  # 指令窗打开前就摆好「天」，指令栏的字和环一致
		for n in 12:
			for i in 1200:
				if b.cmd_win != null and b.cmd_win.active:
					break
				await get_tree().process_frame
			if _cmd_text(b).contains("英勇打击"):
				break
			b._picked.emit("guard")
			await _frames(4)
		await get_tree().create_timer(0.6).timeout
		await _shot("%s_act_%s_cmd" % [tag, row[0]])
		if row[0] == "back":
			await _close(b)
			continue
		b._picked.emit("attack")
		await _frames(6)
		b._picked.emit(b.logic.enemies[0])
		await _act_frames(b, "%s_act_%s" % [tag, row[0]])
		await _close(b)


## 出招途中：前冲（走步）、每段命中后几帧、收招闪圈、转到下一道，各一张
func _act_frames(b: XBattleScene, name: String) -> void:
	var a := XState.current.actor(REID)
	var sp: XBattlerSprite = b.sprites[a]
	var got := {}
	for i in 900:
		await get_tree().physics_frame
		var p := b.seq_player
		if p == null or not is_same(p.user, a):
			if got.has("walk"):
				break
			continue
		if sp.motion == "walk" and not got.has("walk"):
			got.walk = 1
			_snap(name + "_walk")
		var fx := p.cmds.filter(func(c): return str(c[1]).to_upper() == "ACTION EFFECT")
		if not fx.is_empty() and p.frame - int(fx[-1][0]) >= 5 and not got.has(fx.size()):
			got[fx.size()] = 1
			_snap("%s_hit%d" % [name, fx.size()])
	var h := XTianqiReidHalo.of(sp)
	for i in 300:
		if h.flash_left > 0.0 and h.flash_left < 0.45:
			_snap(name + "_flash")
			break
		await get_tree().physics_frame
	for i in 300:
		if h.flash_left <= 0.0 and h._turn >= 1.0 and h.target == 0:
			break
		await get_tree().physics_frame
	_snap(name + "_next")


## 不等帧，当场画一张
func _snap(name: String) -> void:
	XSkinNoticeLane.reset()
	RenderingServer.force_draw(false)
	get_viewport().get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.9)
	print("SHOT ", name)


func _open_map(x: int, y: int, order: Array) -> XMapScene:
	var s := _reid_state()
	s.set_variable(20, 1)
	s.party.assign(order)
	for i in s.battle_slots.size():
		s.set_battle_slot(i, int(order[i]) if i < order.size() else 0)
	s.followers_visible = order.size() > 1
	s.map_id = 4
	s.x = x
	s.y = y
	for k in ["rift1", "rift2", "rift3", "rift4"]:
		(XConfig._values.codexWhisperSeen as Array).append(k)
	XRift.clear_cache()
	XGuide.MILESTONE_ENABLED = false  # 进区段的说明对话不弹
	var map := XMapScene.new()
	add_child(map)
	for _f in 300:
		await get_tree().process_frame
		if map.player != null and not map.busy:
			break
	await get_tree().create_timer(4.0).timeout  # 等地图名横幅收走
	return map


## 地图：浅地砖、红毯各拍四向（单人）；四人排队往左右上下各走几步拍一张，里德排第二
func _map(tag: String) -> void:
	for m in [["light", 9, 16], ["carpet", 14, 14]]:
		var map := await _open_map(m[1], m[2], [REID])
		for d in [2, 4, 6, 8]:
			map.player.set_direction(d)
			await _frames(4)
			await _shot("%s_map_%s_dir%d" % [tag, m[0], d])
		if m[0] == "light":  # 正前方一格站着 NPC：环不盖人
			var npc := MVEvent.new()
			npc.tilemap = map.player.tilemap
			npc.set_image("Actor1", 0)
			map.events.append(npc)
			map.chars.add_child(npc)
			npc.process_mode = Node.PROCESS_MODE_DISABLED
			npc.locate(m[1], m[2] - 1)
			await _shot("%s_map_npc_dir8" % tag)
		map.queue_free()
		await _frames(8)
	var map := await _open_map(16, 15, [8, REID, 9, 10])
	for d in [6, 8, 4, 2]:
		for i in 4:
			map.player.move_straight(d)
			for w in 120:
				await get_tree().physics_frame
				if not map.player.is_moving() and map.followers.all(func(f): return not f.is_moving()):
					break
		var h := XTianqiReidHalo.of(map.followers[0])
		print("QUEUE ", d, " busy=", map.busy, " ", ([map.player] + map.followers).map(func(c): return [c.grid, c.direction, c.z_index]), " halo z=", h.z_index)
		await _shot("%s_map_queue_dir%d" % [tag, d])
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
