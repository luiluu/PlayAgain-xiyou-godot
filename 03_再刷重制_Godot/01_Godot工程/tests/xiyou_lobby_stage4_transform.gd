extends Node
## 【cc·大厅四阶·未经审查】T743 卡 V2：西游大厅三阶→四阶实机变身演出（XLobbyStage4Transform，设计稿 v0.5 第 4 节）。
## 无头：TEST_FAKE_SNAPSHOT 用占位快照让完整流程照跑，验时间轴、热切帧、冻结、输入、跳过终态、镜头、BGM 矩阵、降级、简版、换图取消；
## 「脚下有石」按 D323 桥网判据逐帧验（纯函数）。带窗口（-- --v2-window）另验真快照：热切帧前后逐像素、着色器与纯函数对像素、
## 显存峰值、宽屏镜头；加 -- --out=<目录> 存关键帧，-- --record 只录 9 秒演出（配 --write-movie）；带窗口加 -- --real-art 用库里正式图。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const T = preload("res://modes/xiyou/map/lobby_stage4_transform.gd")
const TIMEOUT_FRAMES := 3000
const GROUND_PARTS := ["backdrop", "backdrop_fest", "foreground", "foreground_fest", "roots", "runoff"]
const BRIDGE_SOLID := 230
const BRIDGE_STAND := 12
const BRIDGE_GATE := 6

var results := []
var out_dir := ""
var window := false
var _fixtures: Array[Resource] = []
var only: PackedStringArray = []


func want(name: String) -> bool:
	return only.is_empty() or name in only


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		if arg.begins_with("--only="):
			only = arg.substr(7).split(",")
	window = DisplayServer.get_name() != "headless" and "--v2-window" in OS.get_cmdline_user_args()
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", detail)
	return ok


func frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _run() -> void:
	TestEnv.isolate("xiyou_lobby_stage4_transform")
	XRift.STAGE2 = true
	XRift.STAGE3 = true
	XRift.STAGE4 = true
	XMessageBox.auto = true
	XGuide.MILESTONE_ENABLED = false
	XFest.TODAY_OVERRIDE = "2026-12-20"
	XFestLobby.reload_map()
	XConfig.set_flag("codexScreenFx", true)
	# --real-art：带窗口／录像用库里的正式主厅图（T736 dev.1048 起已进 content/lobby），不装内存夹具；无头一律用夹具（D323 桥网判据按夹具铺）
	if "--real-art" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		print("[T743] real art from content/lobby: ", XLobbyCorruption.stage4_ground_textures().size(), " ground parts")
	else:
		_install_fixtures()
	if "--record" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await _record()
		_finish()
		return
	if window:
		await _test_window()
		_finish()
		return
	T.TEST_FAKE_SNAPSHOT = true
	_test_collapse_pure()
	if want("natural"):
		await _test_natural()
	if want("time_scale"):
		await _test_time_scale()
	if want("freeze"):
		await _test_freeze()
	if want("input"):
		await _test_input()
	if want("skip_end_states"):
		await _test_skip_end_states()
	if want("bgm_matrix"):
		await _test_bgm_matrix()
	if want("double_entry_and_map_change"):
		await _test_double_entry_and_map_change()
	if want("freed_lifted"):
		await _test_freed_lifted_items()
	if want("simple"):
		await _test_simple()
	if want("pixel_event"):
		await _test_pixel_event()
		await _test_pixel_event_same_map_cancel()
	if want("held_after"):
		await _test_pixel_held_after()
	T.TEST_FAKE_SNAPSHOT = false
	if want("degrade"):
		await _test_degrade()
	if want("tianqi"):
		await _test_tianqi()
	_finish()


# —— 夹具 ——

## 测试资源（同 T729／T737 做法）：A 组六件按 D323 桥网铺（可走格整格实心、足迹内非走格透空、挡路三格整格透空），巨涡两件纯色
func _install_fixtures(walk := {}) -> void:
	_fixtures.clear()
	var prefix := XLobbyCorruption.STAGE4_ART_PREFIX
	for part in GROUND_PARTS:
		var image := Image.create_empty(1392, 1584, false, Image.FORMAT_RGBA8)
		if part.begins_with("backdrop"):
			image.fill(Color("#454158"))
			for c in XLobbyCorruption.VORTEX_CELLS:
				image.fill_rect(Rect2i(c * 48, Vector2i(48, 48)), Color.TRANSPARENT)
			for y in range(14, 25):
				for x in range(9, 20):
					if not walk.is_empty() and not walk.has(Vector2i(x, y)):
						image.fill_rect(Rect2i(Vector2i(x, y) * 48, Vector2i(48, 48)), Color.TRANSPARENT)
		elif part == "roots":
			image.fill(Color(0.4, 0.7, 0.9, 0.0))
			for i in 4:
				image.fill_rect(Rect2i(Vector2i(120 + i * 300, 200), Vector2i(60, 1100)), Color("#3E9A5A"))
		var art := ImageTexture.create_from_image(image)
		art.take_over_path(prefix + part + ".png")
		_fixtures.append(art)
	for i in XLobbyCorruption.STAGE4_VORTEX_PARTS.size():
		var size := Vector2i(XLobbyCorruption.STAGE4_VORTEX_SIZES[i])
		var image := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
		image.fill(Color("#514975") if i == 0 else Color(0, 0, 0, 0))
		if i == 1:
			for frame in 16:
				var origin := Vector2i(frame % 4, floori(frame / 4.0)) * Vector2i(192, 96)
				image.fill_rect(Rect2i(origin + Vector2i(24, 24), Vector2i(144, 48)), Color("#80184A"))
		var atlas := ImageTexture.create_from_image(image)
		atlas.take_over_path(prefix + str(XLobbyCorruption.STAGE4_VORTEX_PARTS[i]) + ".png")
		_fixtures.append(atlas)


## 缺件占位要一直拿着：没人引用就立即释放、缓存空出来，库里已有正式图（T736 dev.1048 起）时会从盘上读回真图，「缺件」就不成立（T743 R1）
var _breakers: Array[Resource] = []


func _break_ground_fixture() -> Resource:
	var missing := Resource.new()
	missing.take_over_path(XLobbyCorruption.STAGE4_ART_PREFIX + "roots.png")
	_breakers.append(missing)
	return missing


func _restore_ground_fixture() -> void:
	(_fixtures[4] as Resource).take_over_path(XLobbyCorruption.STAGE4_ART_PREFIX + "roots.png")
	_breakers.clear()


func _break_vortex_fixture() -> void:
	var missing := Resource.new()
	missing.take_over_path(XLobbyCorruption.STAGE4_ART_PREFIX + "vortex_core.png")
	_breakers.append(missing)


func _restore_vortex_fixture() -> void:
	(_fixtures[7] as Resource).take_over_path(XLobbyCorruption.STAGE4_ART_PREFIX + "vortex_core.png")
	_breakers.clear()


## 开一张「阶段号已是 4、当前厅仍三阶」的大厅（同 T729 像素路径测试：先关四阶开厅，再打开）
func open_s3_lobby(x := 14, y := 25, tianqi := false) -> XMapScene:
	XLobbyCorruption.STAGE_OVERRIDE = 0
	XLobbyCorruption.STAGE4_ENABLED = false
	XConfig.whisper_mark("rift4")
	XRift.clear_cache()
	var s := XState.new_game(3, 1, [8, 9, 10])
	if tianqi:
		s.flags["tianqi"] = {"rules": 1}
	s.set_variable(206, -3000)
	s.set_variable(20, 3)
	s.set_variable(14, 1)
	s.set_self_switch(4, 1, "A", true)
	s.set_self_switch(4, 40, "A", true)
	s.map_id = 4
	s.x = x
	s.y = y
	var map := XMapScene.new()
	add_child(map)
	for i in TIMEOUT_FRAMES:
		await frames(1)
		if map.player != null and not map.busy and map.map_id == 4:
			break
	await frames(2)
	XLobbyCorruption.STAGE4_ENABLED = true
	XRift.clear_cache()
	return map


func close(map: XMapScene) -> void:
	map.queue_free()
	await frames(2)


## 不 await 地起演出，返回 [完成标记]
func start(map: XMapScene) -> Array:
	var flag := [false]
	var runner := func():
		await map.play_stage4_transform()
		flag[0] = true
	runner.call()
	return flag


func node_of(map: XMapScene) -> XLobbyStage4Transform:
	if map._s4_transform == null:
		print("[T743] no transform node: applied=", map.lobby_fx._s4_applied if map.lobby_fx else null, " running=", map._s4_transform_running,
			" ground=", XLobbyCorruption.stage4_ground_textures().size(), " active=", XLobbyCorruption.stage4_active(), " live=", XLobbyCorruption._stage4_lobby())
	return map._s4_transform


func wait_until(cond: Callable, limit := TIMEOUT_FRAMES) -> bool:
	for i in limit:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


## 终态摘要：自然放完与各时刻跳过要逐节点一致
func end_digest(map: XMapScene) -> Array:
	var fx := map.lobby_fx
	var out := [fx._s4_applied, fx._s4_art_ready, fx._s4_vortex_ready, fx._s4_reveal, map.cine_offset, map.cine_hold,
		XLobbyCorruption.record(XState.current).maxStage, map._bgm_name, fx.take_old_vortex() == null]
	for layer_name in ["under", "void", "abyss", "core", "veil", "backdrop", "runoff", "roots", "foreground", "floats", "motes"]:
		var layer := fx.stage4_layer(layer_name)
		out.append([layer_name, layer != null, layer.visible if layer else null, layer.modulate.a if layer else null,
			layer.material if layer and layer_name in ["roots", "foreground"] else null, layer.z_index if layer else null])
	out.append(fx.stage4_layer("vortex_s3") == null)
	out.append(fx.find_children("Stage4Transform", "", false, false).size())
	out.append(fx.find_children("Stage4*Snapshot", "", true, false).size())
	out.append(fx.find_children("*", "SubViewport", true, false).size())
	return out


func _finish() -> void:
	T.TEST_FAKE_SNAPSHOT = false
	var passed := results.filter(func(r): return r.passed).size()
	print("[xiyou_lobby_stage4_transform] %d/%d passed" % [passed, results.size()])
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))  # 并行测试／云端选测只认这一行
	get_tree().quit(0 if passed == results.size() else 1)


# —— 纯函数：撤格时刻与「脚下有石」（D323 桥网判据）——

func _test_collapse_pure() -> void:
	var map_walk := {}
	# 只用几何：足迹 11×11 内 r≤5.5 在 2.5～3.2；方形四角 24 格 r>5.5 归节拍②开头；同圈可走格晚 0.5、大于噪声
	var foot_in := 0
	var foot_corner := 0
	var ok_range := true
	for y in range(14, 25):
		for x in range(9, 20):
			var c := Vector2i(x, y)
			var r := (Vector2(c) + Vector2(0.5, 0.5)).distance_to(T.VORTEX_CELL)
			var tc := T.collapse_time(c, false)
			if r <= T.FOOT_RADIUS:
				foot_in += 1
				ok_range = ok_range and tc >= 2.5 - T.NOISE and tc <= 3.2 + T.NOISE
			else:
				foot_corner += 1
				ok_range = ok_range and tc >= 3.2 - T.NOISE and tc < 3.6
	check("pure.footprint_split", foot_in == 97 and foot_corner == 24 and ok_range, [foot_in, foot_corner])
	var late := true
	for y in T.GRID.y:
		for x in T.GRID.x:
			var c := Vector2i(x, y)
			if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(T.VORTEX_CELL) > T.FOOT_RADIUS:
				late = late and is_equal_approx(T.collapse_time(c, true) - T.collapse_time(c, false), T.WALK_DELAY)
				late = late and T.collapse_time(c, false) <= 3.2 + 2.0 + T.NOISE
	check("pure.walk_later_same_ring", late and T.WALK_DELAY > 2.0 * T.NOISE)
	check("pure.alpha_shape", T.collapse_alpha(3.0, 2.9) == 1.0 and T.collapse_alpha(3.0, 3.11) == 1.0
		and absf(T.collapse_alpha(3.0, 3.295) - 0.5) < 0.001 and T.collapse_alpha(3.0, 3.48) == 0.0)
	check("pure.offset_shape", T.collapse_offset(3.0, 0.3, 2.9) == Vector2.ZERO and T.collapse_offset(3.0, 0.3, 3.6) == Vector2(0, 8)
		and absf(T.collapse_offset(3.0, 0.3, 3.05).x) <= 1.5)
	map_walk = map_walk  # 演出用的可走格在 _test_natural 里从真地图取


## D323：背板 α≥230、格心 12×12；相邻可走格四连通、共享边两侧逐像素对齐的连续实心段 ≥6px
static func bridge_ok(image: Image, c: Vector2i, walk: Dictionary) -> bool:
	var o := c * 48
	for y in range(18, 30):
		for x in range(18, 30):
			if image.get_pixel(o.x + x, o.y + y).a8 < BRIDGE_SOLID:
				return false
	for d in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]:
		var n: Vector2i = c + d
		if not walk.has(n):
			continue
		var run := 0
		var best := 0
		for i in 48:
			var a: Vector2i = o + (Vector2i(47, i) if d == Vector2i.RIGHT else Vector2i(0, i) if d == Vector2i.LEFT else Vector2i(i, 47) if d == Vector2i.DOWN else Vector2i(i, 0))
			var b: Vector2i = a + d
			if image.get_pixel(a.x, a.y).a8 >= BRIDGE_SOLID and image.get_pixel(b.x, b.y).a8 >= BRIDGE_SOLID:
				run += 1
				best = maxi(best, run)
			else:
				run = 0
		if best < BRIDGE_GATE:
			return false
	return true


## 逐帧：每个可走格要么旧快照还在（撤格 α≥0.9、下沉后格心 12×12 仍在本格内），要么新背板按桥网判据承重
func support_failures(node: XLobbyStage4Transform, image: Image, walk: Dictionary, step := 1.0 / 30.0) -> Array:
	var bridge := {}
	for c in walk:
		bridge[c] = bridge_ok(image, c, walk)
	var fails := []
	var at := 0.0
	while at <= T.DURATION + 0.001:
		for c in walk:
			var tc := node.cell_time(c)
			var old_ok := T.collapse_alpha(tc, at) >= 0.9 and T.collapse_offset(tc, T._phase01(c), at).y + 30 <= 48
			if not old_ok and not bridge[c]:
				fails.append([c, snappedf(at, 0.01)])
				break
		at += step
	return fails


# —— 自然放完：热切帧、镜头、时长、释放 ——

func _test_natural() -> void:
	var map := await open_s3_lobby()
	var fx := map.lobby_fx
	var start_center := map.camera.get_screen_center_position()
	var done := start(map)
	var node := node_of(map)
	check("natural.node_started", node != null and map.cine_hold and not fx._s4_applied)
	check("natural.no_ambient_during", not fx.quiet())  # 演出中氛围小字、名字闪字都不出（录像里曾在 4.5 秒冒出低语）
	if node == null:
		await close(map)
		return
	var walk := T.walk_cells(map.lower)
	check("natural.walk_cells", walk.size() == 442 and not walk.has(Vector2i(14, 19)), walk.size())
	var prev_applied := false
	var cut_t := -1.0
	var cut_max := 0
	var at_target := true
	var old_sprite: Sprite2D = null
	var had_old := false
	var seen_lift := false
	var ground_alpha_mid := -1.0
	var elapsed := -1.0
	var sfx_total := node._cues.size()
	var sfx_pool := node._sfx.size()
	var sfx_played := 0
	var sfx_dropped := 0
	var sfx_names: Array[String] = []
	while not done[0]:
		await get_tree().process_frame
		if not is_instance_valid(node):
			break
		sfx_played = node.sfx_played
		sfx_dropped = node.sfx_dropped
		sfx_names = node.sfx_played_names.duplicate()
		if fx._s4_applied and not prev_applied:
			cut_t = node.t
			cut_max = int(XLobbyCorruption.record(XState.current).maxStage)
			old_sprite = node._old_vortex
			had_old = old_sprite != null
			seen_lift = node._lifted.size() > 0
		prev_applied = fx._s4_applied
		if node.t > 1.0 and node.t < 8.1 and not node.done:
			var center := map.camera.get_screen_center_position() - node._cam_shake
			at_target = at_target and center.distance_to(T.VORTEX_PX) <= 1.0
		if node.t > 4.0 and node.t < 4.2 and ground_alpha_mid < 0:
			ground_alpha_mid = float(node._ground_mat.get_shader_parameter("at"))
	check("natural.hot_cut_at_0_8", cut_t >= 0.8 and cut_t < 0.85 and cut_max == 4, [cut_t, cut_max])
	check("natural.camera_at_vortex", at_target)
	# T761：9 秒演出 21 条 cue 独立播放器全部发声（含曾被 4 槽挤掉的 Crash / Earth4 / Darkness1 / Collapse / Break）＋子总线硬限幅 ≤ -1 dBFS
	var bus_idx := AudioServer.get_bus_index(T.SFX_BUS)
	var limiter_ok := false
	if bus_idx >= 0 and AudioServer.get_bus_send(bus_idx) == XAudio.bus("SE"):
		for e in AudioServer.get_bus_effect_count(bus_idx):
			var eff := AudioServer.get_bus_effect(bus_idx, e)
			if eff is AudioEffectHardLimiter and eff.ceiling_db <= -1.0:
				limiter_ok = true
				break
	check("natural.sfx_all_21_played", sfx_total == 21 and sfx_pool == 21 and sfx_played == 21 and sfx_dropped == 0
		and sfx_names.has("Crash") and sfx_names.has("Earth4") and sfx_names.has("Darkness1")
		and sfx_names.count("Break") == 3, [sfx_total, sfx_pool, sfx_played, sfx_dropped, sfx_names.size()])
	check("natural.sfx_limiter_bus", limiter_ok, [bus_idx, AudioServer.get_bus_send(bus_idx) if bus_idx >= 0 else ""])
	await frames(2)
	check("natural.old_vortex_handed_and_freed", had_old and not is_instance_valid(old_sprite))
	check("natural.camera_back", map.camera.get_screen_center_position().distance_to(start_center) <= 0.5 and map.cine_offset == Vector2.ZERO,
		[map.camera.get_screen_center_position(), start_center])
	elapsed = float(map.stage4_last_run.get("elapsed", -1.0))
	check("natural.length_9s", absf(elapsed - 9.0) <= 0.1, elapsed)
	check("natural.released", not is_instance_valid(map._s4_transform) and not map.cine_hold and not map._s4_transform_running
		and fx.find_children("*", "SubViewport", true, false).is_empty())
	check("natural.stage4_final", fx._s4_applied and fx._s4_reveal == 1.0 and fx.stage4_layer("roots").material == null
		and fx.stage4_layer("foreground").modulate.a == 1.0 and fx.stage4_layer("veil").modulate.a == 1.0)
	var image := (_fixtures[0] as ImageTexture).get_image()
	var probe := XLobbyStage4Transform.new()
	probe._build_times_for(walk)
	var fails := support_failures(probe, image, walk)
	check("D323.support_every_frame", fails.is_empty(), fails.slice(0, 5))
	# 反向：把一格可走格背板挖空，撤格后那一格必报失去支撑（判据咬得住）
	var holed := image.duplicate() as Image
	holed.fill_rect(Rect2i(Vector2i(14, 26) * 48 + Vector2i(18, 18), Vector2i(12, 12)), Color.TRANSPARENT)
	var bite := support_failures(probe, holed, walk)
	check("D323.support_bites", bite.size() > 0 and bite.all(func(b): return b[0] == Vector2i(14, 26))
		and bite[0][1] >= probe.cell_time(Vector2i(14, 26)) + 0.12 and bite[0][1] < probe.cell_time(Vector2i(14, 26)) + 0.2, bite.slice(0, 2))
	probe.free()
	natural_digest = end_digest(map)
	await close(map)


var natural_digest := []


func _test_time_scale() -> void:
	var map := await open_s3_lobby()
	await frames(10)
	var vol := map.bgm.volume_db
	Engine.time_scale = 2.0
	var done := start(map)
	var node := node_of(map)
	# R1 P3-1：旧曲淡出按真实秒 0.8→1.6（线性增益，1.3 秒处约 −9.9 dB；随 time_scale 时 2 倍速 1.2 秒已静音）
	var vol_mid := 0.0
	var vol_late := 0.0
	while not done[0]:
		await get_tree().process_frame
		if not is_instance_valid(node) or node.done:
			continue
		if node.t >= 1.3 and vol_mid == 0.0:
			vol_mid = map.bgm.volume_db
		if node.t >= 1.7 and vol_late == 0.0:
			vol_late = map.bgm.volume_db
	var elapsed := float(map.stage4_last_run.get("elapsed", -1.0))
	# 末帧后 1.2 秒淡入也按真实秒：0.6 秒时约半程（低于目标 ≥3 dB），1.4 秒时到目标
	var t0 := Time.get_ticks_msec()
	await wait_until(func(): return Time.get_ticks_msec() - t0 >= 600, 4000)
	var vol_in_half := map.bgm.volume_db
	await wait_until(func(): return Time.get_ticks_msec() - t0 >= 1400, 4000)
	var vol_in_end := map.bgm.volume_db
	Engine.time_scale = 1.0
	check("time_scale2.real_length_9s", absf(elapsed - 9.0) <= 0.1, elapsed)
	check("time_scale2.old_fade_real_seconds", vol_mid > vol - 13.0 and vol_mid < vol - 7.0 and vol_late <= -60.0, [vol_mid, vol_late, vol])
	check("time_scale2.end_fade_in_real_seconds", map._bgm_name != XLobbyCorruption.STAGE3_BGM_TRACK and vol_in_half < _fade_target(map) - 3.0
		and absf(vol_in_end - _fade_target(map)) < 0.01, [vol_in_half, vol_in_end, _fade_target(map)])
	await close(map)


# —— 冻结：游走鸟走完这一步不再动，其余 NPC 不动，玩家、事件坐标与页不变 ——

func _test_freeze() -> void:
	var map := await open_s3_lobby()
	var bird := _event(map, 63)
	var idle := [_event(map, 59), _event(map, 61)]
	var stepped := false
	if bird != null:
		for i in 600:
			await get_tree().physics_frame
			if bird.is_moving():
				stepped = true
				break
		if not stepped:
			for d in [2, 4, 6, 8]:
				bird.move_straight(d)
				if bird.is_moving():
					stepped = true
					break
	var target := bird.grid if bird != null else Vector2i.ZERO
	var digest := map.events.map(func(e): return [e.event_id, e.page_index])
	var idle_grid := idle.map(func(e): return e.grid if e else null)
	var player_grid := map.player.grid
	var done := start(map)
	var moved_after := false
	var finished_step := false
	for i in 900:
		await get_tree().physics_frame
		if bird != null:
			if not bird.is_moving() and bird.grid == target:
				finished_step = true
			elif finished_step and bird.grid != target:
				moved_after = true
		if done[0]:
			break
	check("freeze.bird_finishes_step_then_stops", bird != null and stepped and finished_step and not moved_after, [stepped, finished_step, moved_after])
	check("freeze.npcs_still", idle.map(func(e): return e.grid if e else null) == idle_grid)
	check("freeze.player_and_pages", map.player.grid == player_grid and map.events.map(func(e): return [e.event_id, e.page_index]) == digest)
	await wait_until(func(): return done[0])
	check("freeze.released", not map.cine_hold)
	await close(map)


func _event(map: XMapScene, id: int) -> MVEvent:
	for e in map.events:
		if e.event_id == id:
			return e
	return null


# —— 输入 ——

func _key(code: Key, pressed: bool, echo := false) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = pressed
	e.echo = echo
	return e


func _test_input() -> void:
	# 漫画里按住的键：演出开始前按下，之后只有 echo，不跳过
	var map := await open_s3_lobby()
	Input.parse_input_event(_key(KEY_Z, true))
	await frames(1)
	var done := start(map)
	var node := node_of(map)
	await wait_until(func(): return node.t >= 0.3)
	Input.parse_input_event(_key(KEY_X, true))
	Input.parse_input_event(_key(KEY_X, false))
	await wait_until(func(): return node.t >= 0.7)
	for i in 3:
		Input.parse_input_event(_key(KEY_Z, true, true))
		await frames(1)
	check("input.held_and_early_no_skip", not node.skipped)
	Input.parse_input_event(_key(KEY_Z, false))
	await wait_until(func(): return node.t >= 1.0)
	Input.parse_input_event(_key(KEY_X, true))
	await wait_until(func(): return node.done)
	check("input.key_skip_after_guard", node.skipped)
	# 跳过那一下按着：演出画完后仍吃输入直到松开（最多 1 秒）
	await frames(5)
	check("input.held_skip_waits_release", not done[0] and map._s4_transform_running)
	Input.parse_input_event(_key(KEY_X, false))
	await wait_until(func(): return done[0], 120)
	check("input.released_returns", done[0])
	await close(map)
	for kind in ["pad", "touch", "mouse"]:
		map = await open_s3_lobby()
		done = start(map)
		node = node_of(map)
		await wait_until(func(): return node.t >= 0.6)
		var press: InputEvent
		var release: InputEvent
		match kind:
			"pad":
				press = InputEventJoypadButton.new()
				press.button_index = JOY_BUTTON_A
				press.pressed = true
				release = press.duplicate()
				release.pressed = false
			"touch":
				press = InputEventScreenTouch.new()
				press.index = 0
				press.position = Vector2(400, 300)
				press.pressed = true
				release = press.duplicate()
				release.pressed = false
			"mouse":
				press = InputEventMouseButton.new()
				press.button_index = MOUSE_BUTTON_LEFT
				press.position = Vector2(400, 300)
				press.pressed = true
				release = press.duplicate()
				release.pressed = false
		Input.parse_input_event(press)
		await frames(2)
		Input.parse_input_event(release)
		await wait_until(func(): return done[0])
		check("input.skip_%s" % kind, bool(map.stage4_last_run.get("skipped")) and done[0])
		await close(map)


# —— 跳过终态 ——

func _test_skip_end_states() -> void:
	for at in [0.6, 4.5, 8.9]:
		var map := await open_s3_lobby()
		var done := start(map)
		var node := node_of(map)
		var handed: Array = [null]
		await wait_until(func():
			if is_instance_valid(node) and node._old_vortex != null:
				handed[0] = node._old_vortex
			return not is_instance_valid(node) or node.t >= at)
		Input.parse_input_event(_key(KEY_ENTER, true))
		Input.parse_input_event(_key(KEY_ENTER, false))
		await wait_until(func(): return done[0])
		await frames(2)
		var digest := end_digest(map)
		check("skip.%s_end_state_equals_natural" % at, bool(map.stage4_last_run.get("skipped")) and digest == natural_digest, [digest, natural_digest])
		check("skip.%s_freed" % at, map.cine_offset == Vector2.ZERO and (handed[0] == null or not is_instance_valid(handed[0]))
			and digest[-1] == 0 and digest[-2] == 0)
		await close(map)


# —— BGM 矩阵（合成凭据＋像素路径）——

func _bgm_case(label: String, hold: bool, fest := false, fail_preload := false, fail_replace := false) -> void:
	XFest.TODAY_OVERRIDE = "2026-11-20" if fest else "2026-12-20"
	XFestLobby.reload_map()
	var map := await open_s3_lobby()
	await frames(10)
	var old_stream := map.bgm.stream
	var old_name := map._bgm_name
	var vol := map.bgm.volume_db
	if hold:
		await get_tree().create_timer(0.5).timeout
		map.begin_stage4_hold()
	var pos := map.bgm.get_playback_position()
	T.TEST_FAIL_BGM_PRELOAD = fail_preload
	T.TEST_FAIL_BGM_REPLACE = fail_replace
	var done := start(map)
	var node := node_of(map)
	var paused_all := true
	var vol_at_cut := 0.0
	var vol_late := 0.0
	var vol_min := 200.0
	var vol_max := -200.0
	var early_change := false
	while not done[0]:
		await get_tree().process_frame
		if not is_instance_valid(node) or node.done:
			continue
		early_change = early_change or map.bgm.stream != old_stream
		if hold:
			paused_all = paused_all and map.bgm.stream_paused
		if node.t >= 0.85 and vol_at_cut == 0.0:
			vol_at_cut = map.bgm.volume_db
		if node.t >= 1.7 and node.t < 8.9:
			vol_late = map.bgm.volume_db
		vol_min = minf(vol_min, map.bgm.volume_db)
		vol_max = maxf(vol_max, map.bgm.volume_db)
	var stream_during_end := old_stream if not early_change else null
	var expect_new := not fest and not fail_replace and not fail_preload
	match label:
		"hold":
			check("bgm.hold_paused_then_new_from_0", paused_all and stream_during_end == old_stream and map.bgm.stream != old_stream
				and not map.bgm.stream_paused and map.bgm.get_playback_position() < 0.5 and map.bgm.has_meta("fade_tween"), [paused_all, map.bgm.get_playback_position()])
		"hold_fest", "hold_bad":
			check("bgm.%s_old_resumes_at_pos" % label, paused_all and map.bgm.stream == old_stream and not map.bgm.stream_paused
				and absf(map.bgm.get_playback_position() - pos) < 0.5 and _fade_target(map) == vol, [map.bgm.get_playback_position(), pos, _fade_target(map), vol])
		"pixel":
			check("bgm.pixel_fades_then_new", vol_at_cut > -20.0 and vol_late <= -60.0 and map.bgm.stream != old_stream
				and _fade_target(map) == vol, [vol_at_cut, vol_late, _fade_target(map), vol])
		"pixel_fest", "pixel_bad":
			check("bgm.%s_old_untouched" % label, map.bgm.stream == old_stream and vol_min == vol and vol_max == vol and map._bgm_name == old_name,
				[vol_min, vol_max, vol, map._bgm_name, old_name])
		"pixel_replace_fail":
			# 预载成功但末帧换曲失败：旧曲已淡到静音，收尾要先复原原音量再淡回（P3-12：过期 tween 的 stop_fade 不复原）
			check("bgm.pixel_replace_fail_restores_volume", map.bgm.stream == old_stream and vol_late <= -60.0 and _fade_target(map) == vol,
				[vol_late, _fade_target(map), vol])
	check("bgm.%s_released_once" % label, map.stage4_hold_releases == (1 if hold else 0) and map._stage4_hold.is_empty() and map._s4_bgm_plan.is_empty())
	T.TEST_FAIL_BGM_PRELOAD = false
	T.TEST_FAIL_BGM_REPLACE = false
	await close(map)
	expect_new = expect_new


func _fade_target(map: XMapScene) -> float:
	return float(map.bgm.get_meta("fade_target", map.bgm.volume_db)) if map.bgm.has_meta("fade_tween") else map.bgm.volume_db


func _test_bgm_matrix() -> void:
	await _bgm_case("hold", true)
	await _bgm_case("hold_fest", true, true)
	await _bgm_case("hold_bad", true, false, false, true)
	await _bgm_case("pixel", false)
	await _bgm_case("pixel_fest", false, true)
	await _bgm_case("pixel_bad", false, false, true)
	await _bgm_case("pixel_replace_fail", false, false, false, true)
	await _bgm_keeps_foreign_fade("fest", true, false)
	await _bgm_keeps_foreign_fade("bad", false, true)
	await _bgm_keeps_foreign_fade("fest_same_map_cancel", true, false, true)
	XFest.TODAY_OVERRIDE = "2026-12-20"
	XFestLobby.reload_map()


## R1 P3-2：像素路径没发起淡出（庆典不换曲／新曲读不到）时，开演前别人登记的淡入不被收尾或取消掐掉、音量不被直接写到目标
func _bgm_keeps_foreign_fade(label: String, fest: bool, fail_preload: bool, cancel_same_map := false) -> void:
	XFest.TODAY_OVERRIDE = "2026-11-20" if fest else "2026-12-20"
	XFestLobby.reload_map()
	var map := await open_s3_lobby()
	await frames(10)
	XAudio.fade_in(map.bgm, 30.0)
	var foreign: Tween = map.bgm.get_meta("fade_tween")
	T.TEST_FAIL_BGM_PRELOAD = fail_preload
	var done := start(map)
	var node := node_of(map)
	if cancel_same_map:
		await wait_until(func(): return node.t >= 0.25)
		map.load_map(4, 14, 27, 2)
	else:
		await wait_until(func(): return node._snap_state != 0)
		node.step(T.DURATION + 1.0)
	await wait_until(func(): return done[0])
	await frames(3)
	var live = map.bgm.get_meta("fade_tween") if map.bgm.has_meta("fade_tween") else null
	check("bgm.foreign_fade_kept_%s" % label, live == foreign and foreign.is_valid() and map.bgm.volume_db < _fade_target(map) - 1.0
		and map._s4_bgm_plan.is_empty(), [live == foreign, foreign.is_valid(), map.bgm.volume_db, _fade_target(map)])
	T.TEST_FAIL_BGM_PRELOAD = false
	await close(map)


# —— 连调两次、演出中途换图 ——

func _test_double_entry_and_map_change() -> void:
	var map := await open_s3_lobby()
	await frames(10)
	map.begin_stage4_hold()
	var done := start(map)
	var second := start(map)
	await frames(1)
	check("double.second_returns_immediately", second[0] and not done[0] and map.has_stage4_hold())
	await wait_until(func(): return done[0])
	check("double.released_once", map.stage4_hold_releases == 1)
	var again := start(map)
	await frames(1)
	check("double.after_applied_no_replay", again[0] and map._s4_transform == null and map.stage4_hold_releases == 1)
	await close(map)
	# 中途换图／同图重定位：凭据丢弃、旧流不续播、新地图曲照常；镜头与自走复原。合成凭据与像素两路 × 热切前（0.25）后（3.0）各测一遍。
	# R1 P2-1：同图不重建大厅，热切前被撤也要落到四阶，画面、maxStage 与四阶曲配套（不再用 same_map 放行曲目断言）
	for hold in [true, false]:
		for at in [0.25, 3.0]:
			for same_map in [false, true]:
				var tag := "%s_%s_%s" % ["hold" if hold else "pixel", at, "same" if same_map else "other"]
				map = await open_s3_lobby()
				await frames(10)
				var vol := map.bgm.volume_db
				if hold:
					map.begin_stage4_hold()
				var old_stream := map.bgm.stream
				done = start(map)
				var node := node_of(map)
				await wait_until(func(): return node.t >= at)
				var cut_before := not node.hot_cut_done
				if same_map:
					map.load_map(4, 14, 27, 2)
				else:
					await map.load_map(132, 8, 12, 8)
				await frames(3)
				check("mapchange.%s_cancelled" % tag, done[0] and bool(map.stage4_last_run.get("cancelled")) and not map.has_stage4_hold()
					and map.stage4_hold_releases == 0 and map._s4_bgm_plan.is_empty() and map.cine_offset == Vector2.ZERO and not map.cine_hold
					and cut_before == (at < T.HOT_CUT), [cut_before])
				if same_map:
					var fx := map.lobby_fx
					var song := XLobbyCorruption.stage4_bgm_override(4, XLobbyCorruption.STAGE3_BGM_TRACK)
					check("mapchange.%s_lobby_and_song_match" % tag, fx._s4_applied and int(XLobbyCorruption.record(XState.current).maxStage) == 4
						and fx._s4_reveal == 1.0 and fx.stage4_layer("backdrop") != null and fx.stage4_layer("backdrop").visible
						and fx.find_children("Stage4*Snapshot", "", true, false).is_empty() and song != XLobbyCorruption.STAGE3_BGM_TRACK
						and map._bgm_name == song and map.bgm.stream != old_stream and map.bgm.playing and not map.bgm.stream_paused
						and map.bgm.get_playback_position() < 1.0 and absf(_fade_target(map) - vol) < 0.01,
						[fx._s4_applied, XLobbyCorruption.record(XState.current).maxStage, fx._s4_reveal, map._bgm_name, song, map.bgm.get_playback_position(), _fade_target(map), vol])
				else:
					check("mapchange.%s_old_stream_not_resumed" % tag, map.bgm.stream != old_stream or not map.bgm.playing
						or map.bgm.get_playback_position() < 1.0, [map._bgm_name])
				await close(map)


## T761 R1：被提层的活节点在热切前／演出中途被释放（随后跳过或离图），_apply_lifts / _restore_lifts 均不报 SCRIPT ERROR，且其余存活节点照常提层与复原
func _test_freed_lifted_items() -> void:
	# 1. 热切前释放一个节点，热切后中途再释放一个节点，然后按键跳过
	var map := await open_s3_lobby()
	var doomed_before := Node2D.new()
	doomed_before.name = "T761DoomedBefore"
	doomed_before.z_index = -6
	map.add_child(doomed_before)
	var doomed_mid := Node2D.new()
	doomed_mid.name = "T761DoomedMid"
	doomed_mid.z_index = -6
	map.add_child(doomed_mid)
	var survivor := Node2D.new()
	survivor.name = "T761Survivor"
	survivor.z_index = -6
	survivor.z_as_relative = true
	map.add_child(survivor)
	var done := start(map)
	var node := node_of(map)
	var has_all := node != null and node._lifted.any(func(r): return is_instance_valid(r[0]) and r[0] == doomed_before) \
		and node._lifted.any(func(r): return is_instance_valid(r[0]) and r[0] == doomed_mid) \
		and node._lifted.any(func(r): return is_instance_valid(r[0]) and r[0] == survivor)
	doomed_before.free()
	await wait_until(func(): return node.hot_cut_done)
	var lifted_ok := doomed_mid.z_index == T.LIVE_LIFT_Z and not doomed_mid.z_as_relative \
		and survivor.z_index == T.LIVE_LIFT_Z and not survivor.z_as_relative
	doomed_mid.free()
	Input.parse_input_event(_key(KEY_ENTER, true))
	Input.parse_input_event(_key(KEY_ENTER, false))
	await wait_until(func(): return done[0])
	await frames(2)
	check("freed_lifted.skip_after_freed", has_all and lifted_ok and bool(map.stage4_last_run.get("skipped"))
		and survivor.z_index == -6 and survivor.z_as_relative,
		[has_all, lifted_ok, map.stage4_last_run, survivor.z_index, survivor.z_as_relative])
	await close(map)

	# 2. 热切后释放一个节点，随后同图重定位取消：存活节点照常复原，无 SCRIPT ERROR
	map = await open_s3_lobby()
	var doomed_same := Node2D.new()
	doomed_same.name = "T761DoomedSame"
	doomed_same.z_index = -6
	map.add_child(doomed_same)
	var survivor_same := Node2D.new()
	survivor_same.name = "T761SurvivorSame"
	survivor_same.z_index = -6
	survivor_same.z_as_relative = true
	map.add_child(survivor_same)
	done = start(map)
	node = node_of(map)
	await wait_until(func(): return node.hot_cut_done)
	var lifted_same := survivor_same.z_index == T.LIVE_LIFT_Z and not survivor_same.z_as_relative
	doomed_same.free()
	map.load_map(4, 14, 27, 2)
	await frames(3)
	check("freed_lifted.same_map_cancel", done[0] and lifted_same and bool(map.stage4_last_run.get("cancelled"))
		and survivor_same.z_index == -6 and survivor_same.z_as_relative,
		[done[0], lifted_same, map.stage4_last_run, survivor_same.z_index, survivor_same.z_as_relative])
	await close(map)

	# 3. 热切后释放一个节点，随后跨图离图取消：正常切图收尾，无 SCRIPT ERROR
	map = await open_s3_lobby()
	var doomed_leave := Node2D.new()
	doomed_leave.name = "T761DoomedLeave"
	doomed_leave.z_index = -6
	map.add_child(doomed_leave)
	done = start(map)
	node = node_of(map)
	await wait_until(func(): return node.hot_cut_done)
	doomed_leave.free()
	await map.load_map(132, 8, 12, 8)
	await frames(3)
	check("freed_lifted.other_map_leave", done[0] and bool(map.stage4_last_run.get("cancelled"))
		and map.map_id == 132 and map._s4_transform == null,
		[done[0], map.stage4_last_run, map.map_id, map._s4_transform])
	await close(map)


## R1 P2-1：真事件（像素支）热切前同图重定位：旧解释器收掉（不往下跑 after）、凭据不续播，大厅立即落到四阶、放四阶曲。
## 该页是自动执行、A 开关在页尾才写，旧解释器被收掉后这页会再跑一遍（换图后回厅同样如此）：重放走到 transformLobby 时大厅已是四阶，
## 只交还（无）凭据、不再开演；after 旁白只出一次，A 开关写上，曲目始终是四阶曲
func _test_pixel_event_same_map_cancel() -> void:
	XRift.RIFT4_ANIM = false
	var map := await open_s3_lobby(14, 29)
	var fx := map.lobby_fx
	var ev := fx._event_by_id(XRift.RIFT4)
	XState.current.set_self_switch(4, XRift.RIFT4, "A", false)
	XState.current.set_self_switch(4, XRift.RIFT4, "B", true)
	map.refresh_events()
	(XConfig._values.codexWhisperSeen as Array).erase("rift4")
	XMessageBox.transcript.clear()
	map.run_event(ev)
	await wait_until(func(): return map._s4_transform != null)
	var node := map._s4_transform
	await wait_until(func(): return node.t >= 0.25)
	var cut_before := not node.hot_cut_done
	map.load_map(4, 14, 27, 2)
	await frames(3)
	var song := XLobbyCorruption.stage4_bgm_override(4, XLobbyCorruption.STAGE3_BGM_TRACK)
	var landed_now := fx._s4_applied and int(XLobbyCorruption.record(XState.current).maxStage) == 4 and map._bgm_name == song and map.bgm.playing \
		and not map.has_stage4_hold() and map._s4_bgm_plan.is_empty() and bool(map.stage4_last_run.get("cancelled"))
	var replay_show := [false]
	var song_kept := [true]
	var t0 := Time.get_ticks_msec()
	await wait_until(func():
		replay_show[0] = replay_show[0] or map._s4_transform != null
		song_kept[0] = song_kept[0] and map._bgm_name == song
		return XState.current.self_switch(4, XRift.RIFT4, "A") and not map.busy or Time.get_ticks_msec() - t0 > 90000, 100000)
	var lines := XMessageBox.transcript.map(func(m): return str(m))
	var count := func(key: String) -> int:
		var probe := XRift.rift4_line(key).right(10)  # 文字记录里名牌已拆掉，取句尾
		return lines.filter(func(l): return l.contains(probe)).size()
	var after_n := lines.filter(func(l): return l.contains("新伙伴")).size()
	check("pixel_event.same_map_before_cut_lands_now", cut_before and landed_now,
		[cut_before, fx._s4_applied, map._bgm_name, song, map.bgm.playing, map.stage4_last_run])
	check("pixel_event.same_map_old_interp_ends_replay_once", count.call("sense") == 2 and after_n == 1 and not replay_show[0] and song_kept[0]
		and XState.current.self_switch(4, XRift.RIFT4, "A") and not map.busy and map.stage4_hold_releases == 0 and fx._s4_applied,
		[count.call("sense"), after_n, replay_show[0], song_kept[0], map.busy, map.stage4_hold_releases])
	XRift.RIFT4_ANIM = true
	await close(map)


# —— 简版（关画面特效）——

func _test_simple() -> void:
	XConfig.set_flag("codexScreenFx", false)
	var map := await open_s3_lobby()
	var done := start(map)
	var node := node_of(map)
	var jitter := false
	var prev := Vector2.ZERO
	var was_simple := node.simple
	while not done[0]:
		await get_tree().process_frame
		if is_instance_valid(node) and node._cam_shake != Vector2.ZERO:
			jitter = true
	var elapsed := float(map.stage4_last_run.get("elapsed", -1.0))
	var debris := int(map.stage4_last_run.get("debris", -1))
	check("simple.length_2_5", was_simple and absf(elapsed - 2.5) <= 0.1, elapsed)
	check("simple.no_shake_no_debris", not jitter and debris == 0)
	check("simple.end_state", end_digest(map).slice(0, 7) == natural_digest.slice(0, 7))
	prev = prev
	XConfig.set_flag("codexScreenFx", true)
	await close(map)


# —— 像素路径真跑（T729 改写：205 → 223 → 355 transformLobby → 101）——

func _test_pixel_event() -> void:
	var old_r4_enabled := XRift4Anim.ENABLED
	for comic in [false, true]:
		XRift.RIFT4_ANIM = comic
		XRift4Anim.ENABLED = false   # 本段测双像素路径（RIFT4_ANIM=false 顶层 / RIFT4_ANIM=true 运行时 411 Else 回退）
		var map := await open_s3_lobby(4 if comic else 14, 16 if comic else 29)
		var fx := map.lobby_fx
		var ev := fx._event_by_id(XRift.RIFT4)
		var commands: Array = XRift._rift4_event().pages[1].list
		var search_from := commands.find_custom(func(c): return c.code == 411) if comic else 0
		var hook := -1
		for idx in range(maxi(search_from, 0), commands.size()):
			if commands[idx].code == 355 and commands[idx].parameters[0] == "CodexRift4.transformLobby();":
				hook = idx
				break
		check("pixel.order_%s" % comic, hook > 1 and commands[hook - 1].code == 223 and commands[hook - 2].code == 205
			and commands[hook + 1].code == 101 and commands[hook].indent == int(comic)
			and commands.filter(func(c): return c.code == 355 and str(c.parameters[0]).begins_with("CodexRift4.refreshLobby")).is_empty())
		XState.current.set_self_switch(4, XRift.RIFT4, "A", false)
		XState.current.set_self_switch(4, XRift.RIFT4, "B", true)
		map.refresh_events()
		(XConfig._values.codexWhisperSeen as Array).erase("rift4")
		XMessageBox.transcript.clear()
		map.run_event(ev)
		var node: XLobbyStage4Transform = null
		await wait_until(func():
			node = map._s4_transform
			return node != null)
		var applied_before := fx._s4_applied
		await wait_until(func(): return not map._s4_transform_running and fx._s4_applied)
		await wait_until(func(): return not map.busy)
		var lines := XMessageBox.transcript.map(func(m): return str(m))
		check("pixel.event_runs_transform_then_after_%s" % comic, not applied_before and fx._s4_applied
			and XLobbyCorruption.record(XState.current).maxStage == 4 and str(lines).contains("新伙伴")
			and XState.current.self_switch(4, XRift.RIFT4, "A"), lines.slice(-2))
		await close(map)
	XRift4Anim.ENABLED = old_r4_enabled
	XRift.RIFT4_ANIM = true


## 真事件续跑：跳过那一下按住 2 秒（超过 1 秒等待），后面的 after 旁白不被 echo 翻掉、也不触发大厅调查；松开后再按一次才翻
func _test_pixel_held_after() -> void:
	XRift.RIFT4_ANIM = false
	var map := await open_s3_lobby(14, 29)
	var fx := map.lobby_fx
	var ev := fx._event_by_id(XRift.RIFT4)
	XState.current.set_self_switch(4, XRift.RIFT4, "A", false)
	XState.current.set_self_switch(4, XRift.RIFT4, "B", true)
	map.refresh_events()
	(XConfig._values.codexWhisperSeen as Array).erase("rift4")
	map.run_event(ev)
	await wait_until(func(): return map._s4_transform != null)
	var node := map._s4_transform
	XMessageBox.auto = false
	await wait_until(func(): return node.t >= 0.7)
	Input.parse_input_event(_key(KEY_ENTER, true))
	var showing := false
	for i in 120:
		await frames(1)
		Input.parse_input_event(_key(KEY_ENTER, true, true))
	var msg := map.message
	showing = msg._busy and str(msg._msg.lines).contains("新伙伴") if msg._msg != null else false
	check("held.after_not_consumed_past_timeout", bool(map.stage4_last_run.get("skipped")) and showing and map.busy, [msg._busy])
	Input.parse_input_event(_key(KEY_ENTER, false))
	await frames(10)
	check("held.after_still_showing_after_release", msg._busy and map.busy)
	Input.parse_input_event(_key(KEY_ENTER, true))
	await frames(2)
	Input.parse_input_event(_key(KEY_ENTER, false))
	await wait_until(func(): return not map.busy, 600)
	check("held.new_press_advances", not map.busy and XState.current.self_switch(4, XRift.RIFT4, "A"))
	XMessageBox.auto = true
	XRift.RIFT4_ANIM = true
	await close(map)


# —— 降级与天启篇 ——

func _instant_digest(map: XMapScene) -> Array:
	var fx := map.lobby_fx
	return [fx._s4_applied, fx._s4_art_ready, fx._s4_vortex_ready, XLobbyCorruption.record(XState.current).maxStage, map._bgm_name,
		map.cine_offset, map.cine_hold, fx._s4_reveal]


func _test_degrade() -> void:
	# 参照：T729 瞬间热切
	var map := await open_s3_lobby()
	map.refresh_stage4_lobby(true)
	await frames(2)
	var reference := _instant_digest(map)
	await close(map)
	for mode in ["switch_off", "group_a_missing", "headless_snapshot"]:
		if mode == "switch_off":
			XLobbyCorruption.STAGE4_TRANSFORM = false
		elif mode == "group_a_missing":
			_break_ground_fixture()
		map = await open_s3_lobby()
		var done := start(map)
		var made := map._s4_transform != null
		await wait_until(func(): return done[0])
		await frames(2)
		var got := _instant_digest(map)
		if mode == "group_a_missing":
			check("degrade.%s_instant" % mode, done[0] and not made and got[0] and not got[1] and got[3] == 4 and got[5] == Vector2.ZERO, got)
		else:
			check("degrade.%s_equals_t729" % mode, done[0] and got == reference and (made == (mode == "headless_snapshot")), [got, reference])
		XLobbyCorruption.STAGE4_TRANSFORM = true
		_restore_ground_fixture()
		await close(map)
	# A 成 B 败：演出照放，旧涡不交出、不放大，结束仍在 lobby_fx
	T.TEST_FAKE_SNAPSHOT = true
	_break_vortex_fixture()
	map = await open_s3_lobby()
	var done2 := start(map)
	var node := node_of(map)
	var s3 := map.lobby_fx.stage4_layer("vortex_s3")
	var lifted := [false]
	# 演出节点放完当帧自释放：拿弱引用，免得 lambda 捕获到已释放对象报错（云端把 ERROR 行判失败）
	var node_ref: WeakRef = weakref(node)
	var s3_ref: WeakRef = weakref(s3)
	var probe := func():
		var n = node_ref.get_ref()
		var v = s3_ref.get_ref()
		if n != null and n.hot_cut_done and v != null and v.z_index == T.LIVE_LIFT_Z:
			lifted[0] = true
		return done2[0]
	await wait_until(probe)
	check("degrade.b_missing_keeps_s3_vortex", s3 != null and is_instance_valid(s3) and lifted[0]
		and s3.z_index == -7 and s3.scale == Vector2.ONE and not map.lobby_fx._s4_vortex_ready)
	_restore_vortex_fixture()
	T.TEST_FAKE_SNAPSHOT = false
	await close(map)


func _test_tianqi() -> void:
	var map := await open_s3_lobby(14, 25, true)
	var s := XState.current
	var cfg_before := JSON.stringify(XConfig._values)
	var flags_before := JSON.stringify(s.flags)
	map.begin_stage4_hold()
	var done := start(map)
	await frames(1)
	check("tianqi.returns_immediately", done[0] and map._s4_transform == null and not map.has_stage4_hold()
		and get_tree().root.find_children("*", "SubViewport", true, false).is_empty())
	check("tianqi.no_keys", JSON.stringify(XConfig._values) == cfg_before and JSON.stringify(s.flags) == flags_before
		and not cfg_before.contains("s4_show") and not JSON.stringify(s.flags).contains("s4_show"))
	await close(map)


# —— 带窗口：真快照 ——

func _test_window() -> void:
	XLobbyCorruption.STAGE4_LIGHT_FX = false   # 热切那一刻灯光层按设计直接跳四阶值，像素连续只比地表与前景
	T.TEST_STILL_CAMERA = true
	await _window_hot_cut_pixels()
	await _window_hot_cut_full_pixel()
	await _window_shader_matches_pure()
	T.TEST_STILL_CAMERA = false
	await _window_camera(Vector2i(1280, 720))
	await _window_camera(Vector2i(1600, 720))
	XLobbyCorruption.STAGE4_LIGHT_FX = true


## 热切帧前后各 1 帧，地表与前景区域逐像素一致（遮掉人物与灯光层）；再冻结 3 个时刻 × 5 格，把着色器像素和纯函数对上
func _window_hot_cut_pixels() -> void:
	var map := await open_s3_lobby(14, 25)
	await frames(30)
	var fx := map.lobby_fx
	await RenderingServer.frame_post_draw
	var mem_before := Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	var done := start(map)
	var node := node_of(map)
	var before: Image = null
	var after: Image = null
	var mem_peak := 0.0
	while not node.hot_cut_done:
		await RenderingServer.frame_post_draw
		mem_peak = maxf(mem_peak, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
		if not node.hot_cut_done:
			before = get_viewport().get_texture().get_image()
	await RenderingServer.frame_post_draw
	after = get_viewport().get_texture().get_image()
	check("window.snapshot_ok", node._snap_state == 1 and not node.degraded)
	var diff := _image_diff(before, after, map)
	if out_dir != "":
		before.save_png(out_dir.path_join("t743_cut_before.png"))
		after.save_png(out_dir.path_join("t743_cut_after.png"))
		var d := Image.create_empty(before.get_width(), before.get_height(), false, Image.FORMAT_RGB8)
		for y in before.get_height():
			for x in before.get_width():
				var ca := before.get_pixel(x, y)
				var cb := after.get_pixel(x, y)
				var v := maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b)))
				d.set_pixel(x, y, Color(v * 4.0, v * 4.0, v * 4.0) if v > 24.0 / 255.0 else Color.BLACK)
		d.save_png(out_dir.path_join("t743_cut_diff.png"))
		if node._ground_snap != null:
			node._ground_snap.get_image().save_png(out_dir.path_join("t743_snap_ground.png"))
		if node._front_snap != null:
			node._front_snap.get_image().save_png(out_dir.path_join("t743_snap_front.png"))
	check("window.hot_cut_continuity", diff[0] <= 0.02, diff)
	print("[T743] hot_cut diff ratio=", diff[0], " max=", diff[1], " lifted=", node._lifted.size(), " mem_before=", mem_before, " mem_peak=", mem_peak, " snap_peak=", node.peak_texture_mem)

	await wait_until(func(): return done[0])
	await frames(10)
	print("[T743] mem_after=", Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	await close(map)


## R1 P3-3：热切那一刻的全像素比对。上面那条是跟着真实帧走的抽样（每帧读回会卡 0.1 秒上下，「后一帧」其实已在热切后 0.1 秒多，
## 旧涡已按节拍①多走一帧、放大约 1%），这里把演出定格：快照到手后停在热切前，读回「前」；再一步走到 t=0.8 正好热切，读回「后」，
## 两张逐像素比（不抽样、不设比例容差）。排除：界面层整层藏掉再读回（不靠框）；人物框见 _image_diff_full；灯光层本测关掉（STAGE4_LIGHT_FX=false），不另排除。
## 判据：排除区外通道差 >2/255 的像素为 0（≤2/255 是快照 RGBA8 再合成的取整，照实计数打印）
func _window_hot_cut_full_pixel() -> void:
	var map := await open_s3_lobby(14, 25)
	await frames(30)
	var done := start(map)
	var node := node_of(map)
	await wait_until(func(): return node._snap_state != 0)
	node.frozen = true
	# UI 排除：两张都把界面层（地图世界之上 layer>0 的 CanvasLayer：HUD、地名牌、成就／提示条、演出输入层、版本号等）整层藏起来再读回，界面不进比较
	var ui_layers: Array[CanvasLayer] = []
	for layer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		var cl := layer as CanvasLayer
		if cl.visible and cl.layer > 0 and not cl.is_ancestor_of(map.lower):
			cl.visible = false
			ui_layers.append(cl)
	await frames(2)
	await RenderingServer.frame_post_draw
	var before := get_viewport().get_texture().get_image()
	var t_before := node.t
	node.step(node.hot_cut_time() - node.t + 0.000001)
	await RenderingServer.frame_post_draw
	var after := get_viewport().get_texture().get_image()
	for cl in ui_layers:
		cl.visible = true
	var full := _image_diff_full(before, after, map, false)
	var shown := float(full.compared) / maxf(full.compared + full.excluded, 1.0)
	print("[T743] hot_cut full-pixel hidden UI layers: ", ui_layers.map(func(cl): return "%s(%d)" % [cl.name, cl.layer]))
	print("[T743] hot_cut full-pixel t_before=", t_before, " t_after=", node.t, " hot_cut=", node.hot_cut_done, " compared=", full.compared,
		" (", snappedf(shown * 100.0, 0.1), "%) differ=", full.differ, " over2=", full.over2, " max=", full.max, "/255 zones=", full.zones)
	if out_dir != "":
		before.save_png(out_dir.path_join("t743_cut_exact_before.png"))
		after.save_png(out_dir.path_join("t743_cut_exact_after.png"))
		(full.mask_image as Image).save_png(out_dir.path_join("t743_cut_exact_diff.png"))
	check("window.hot_cut_full_pixel", node.hot_cut_done and not node.degraded and absf(node.t - node.hot_cut_time()) < 0.0001 and full.compared > 0
		and full.over2 == 0, [full.compared, full.excluded, full.differ, full.over2, full.max])
	node.frozen = false
	await wait_until(func(): return done[0])
	await close(map)


## 冻结在 3 个时刻，各取 5 格格内一点，屏幕像素＝快照按纯函数（位移、变暗、透明度）预乘合成到「撤掉快照后的画面」上
func _window_shader_matches_pure() -> void:
	var map := await open_s3_lobby(14, 25)
	await frames(10)
	var done := start(map)
	var node := node_of(map)
	await wait_until(func(): return node.hot_cut_done and node.t >= 2.0)
	node.frozen = true
	# 只比快照层：旧涡、碎屑、四阶灯层（z=15 整厅压暗）先藏起来
	for n in [node._old_vortex, node._debris_node, map.lobby_fx._s4_lamp_layer]:
		if is_instance_valid(n):
			n.visible = false
	var ct := get_viewport().get_canvas_transform()
	var cells := [Vector2i(12, 20), Vector2i(17, 22), Vector2i(10, 23), Vector2i(16, 24), Vector2i(19, 21)]
	var worst := 0.0
	var partial := 0
	for at in [2.98, 3.4, 3.62]:
		node.seek(at)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var shown := get_viewport().get_texture().get_image()
		node._ground_sprite.visible = false
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var under := get_viewport().get_texture().get_image()
		node._ground_sprite.visible = true
		for c: Vector2i in cells:
			var tc := node.cell_time(c)
			var a := T.collapse_alpha(tc, at)
			var off := T.collapse_offset(tc, T._phase01(c), at)
			var u := 1.0 - a
			if u > 0.05 and u < 0.95:
				partial += 1
			var world := Vector2(c * 48) + Vector2(24.5, 36.5)
			var sp: Vector2 = ct * world
			var dst := under.get_pixel(int(sp.x), int(sp.y))
			var got := shown.get_pixel(int(sp.x), int(sp.y))
			var k := (1.0 - 0.45 * u) * (1.0 - u)
			# 下沉量是小数，着色器与 CPU 取整可能差一行：取 ±1 行里最接近的（验到 1 像素量化）
			var best := 9.0
			for dy in [-1, 0, 1]:
				var src := (world - off).floor() + Vector2(0, dy)
				var inside := Vector2i((src / 48.0).floor()) == c and u < 1.0
				var snap := node._ground_image.get_pixel(int(src.x), int(src.y)) if inside else Color(0, 0, 0, 0)
				var cover := snap.a * (1.0 - u)
				var expect := Color(snap.r * k + dst.r * (1.0 - cover), snap.g * k + dst.g * (1.0 - cover), snap.b * k + dst.b * (1.0 - cover))
				best = minf(best, maxf(absf(expect.r - got.r), maxf(absf(expect.g - got.g), absf(expect.b - got.b))))
			worst = maxf(worst, best)
	print("[T743] shader_vs_pure worst=", worst * 255.0, " partial=", partial)
	check("window.shader_matches_pure", worst <= 10.0 / 255.0 and partial >= 3, [worst * 255.0, partial])
	node.frozen = false
	await wait_until(func(): return done[0])
	await close(map)


## 镜头：到位误差 ≤1px，结束回到原值 ±0.5px（西游档 1280×720 视口；更宽的窗口按 canvas_items 留黑边，视口不变）
func _window_camera(size: Vector2i) -> void:
	get_window().size = size
	await frames(5)
	var map := await open_s3_lobby(4, 16)
	var start_center := map.camera.get_screen_center_position()
	var done := start(map)
	var node := node_of(map)
	var worst := 0.0
	while not done[0]:
		await get_tree().process_frame
		if is_instance_valid(node) and not node.done and node.t > 1.0 and node.t < 8.1:
			worst = maxf(worst, (map.camera.get_screen_center_position() - node._cam_shake).distance_to(T.VORTEX_PX))
	await frames(2)
	var back := map.camera.get_screen_center_position().distance_to(start_center)
	print("[T743] camera ", size, " vp=", get_viewport().get_visible_rect().size, " worst=", worst, " back=", back)
	check("window.camera_%dx%d" % [size.x, size.y], worst <= 1.0 and back <= 0.5, [worst, back])
	await close(map)
	get_window().size = Vector2i(1280, 720)
	await frames(5)


func _image_diff(a: Image, b: Image, map: XMapScene) -> Array:
	if a == null or b == null or a.get_size() != b.get_size():
		return [1.0, -1]
	var mask := {}
	var ct := map.get_viewport().get_canvas_transform()
	for c in [map.player] + map.events.filter(func(e): return e.visible and not e.erased):
		var p: Vector2 = ct * (c as Node2D).global_position
		mask[Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))] = true
	var bad := 0
	var total := 0
	var worst := 0.0
	for y in range(0, a.get_height(), 3):
		for x in range(0, a.get_width(), 3):
			var near := false
			for dy in range(-8, 3):
				for dx in range(-4, 5):
					if mask.has(Vector2i(floori(x / 8.0) + dx, floori(y / 8.0) + dy)):
						near = true
						break
				if near:
					break
			if near:
				continue
			total += 1
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			var d := maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b)))
			worst = maxf(worst, d)
			if d > 24.0 / 255.0:
				bad += 1
	return [float(bad) / maxf(total, 1), worst]


## 全像素比对（R1 P3-3）：逐个像素比 RGB，排除区只有两类并逐个列出——
## 人物框：玩家、跟随者、可见未消除事件，脚底点往左右各 40px、往上 80px、往下 24px（行走图 48×48 及大号立绘头顶都包住）；
## UI 框：各 CanvasLayer 下可见、不透明度 >0、自己会画东西且不是全屏的 Control 的屏幕矩形（HUD、地名牌、成就／提示条等）。
## 返回比较／排除像素数、差异像素数、>2/255 的数、最大通道差、排除框，和一张标图（灰＝排除，黄＝≤2，红＝>2，其余为原图压暗）
func _image_diff_full(a: Image, b: Image, map: XMapScene, ui_zones := true) -> Dictionary:
	var out := {"compared": 0, "excluded": 0, "differ": 0, "over2": 0, "max": -1, "zones": []}
	if a == null or b == null or a.get_size() != b.get_size():
		return out
	a = a.duplicate() as Image
	b = b.duplicate() as Image
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	var w := a.get_width()
	var h := a.get_height()
	var screen := Rect2i(0, 0, w, h)
	var zones: Array[Rect2i] = []
	var ct := map.get_viewport().get_canvas_transform()
	var people: Array = [map.player] + map.followers.filter(func(f): return is_instance_valid(f) and f.visible) \
		+ map.events.filter(func(e): return e.visible and not e.erased)
	for c in people:
		var p: Vector2 = ct * (c as Node2D).global_position
		zones.append(Rect2i(Vector2i(p) + Vector2i(-40, -80), Vector2i(80, 104)).intersection(screen))
	for layer in map.find_children("*", "CanvasLayer", true, false) if ui_zones else []:
		if not (layer as CanvasLayer).visible:
			continue
		for ctl in layer.find_children("*", "Control", true, false):
			var c := ctl as Control
			if not c.is_visible_in_tree() or c.get_global_rect().size.x <= 0.0 or c.get_global_rect().size.y <= 0.0:
				continue
			if not _draws_ui(c):
				continue   # 纯布局件（Control、各种 Container）自己不画东西，框不算
			var alpha := c.modulate.a * c.self_modulate.a
			var up := c.get_parent()
			while up is CanvasItem:
				alpha *= (up as CanvasItem).modulate.a
				up = up.get_parent()
			if c is ColorRect:
				alpha *= (c as ColorRect).color.a
			if alpha <= 0.0:
				continue
			var r := Rect2i((layer as CanvasLayer).get_final_transform() * c.get_global_rect()).intersection(screen)
			if r.size.x <= 0 or r.size.y <= 0 or r.size == screen.size:
				continue
			zones.append(r)
	var mask := PackedByteArray()
	mask.resize(w * h)
	for z in zones:
		for y in range(z.position.y, z.end.y):
			for x in range(z.position.x, z.end.x):
				mask[y * w + x] = 1
	var da := a.get_data()
	var db := b.get_data()
	var vis := PackedByteArray()
	vis.resize(w * h * 3)
	for i in w * h:
		var o := i * 4
		var q := i * 3
		if mask[i] == 1:
			out.excluded += 1
			vis[q] = 90
			vis[q + 1] = 90
			vis[q + 2] = 110
			continue
		out.compared += 1
		var d := maxi(absi(da[o] - db[o]), maxi(absi(da[o + 1] - db[o + 1]), absi(da[o + 2] - db[o + 2])))
		var g := (da[o] + da[o + 1] + da[o + 2]) / 9
		vis[q] = g
		vis[q + 1] = g
		vis[q + 2] = g
		if d > 0:
			out.differ += 1
			vis[q] = 255
			vis[q + 1] = 0 if d > 2 else 255
			vis[q + 2] = 0
			if d > 2:
				out.over2 += 1
		out.max = maxi(out.max, d)
	out.zones = zones.filter(func(z): return z.size.x > 0 and z.size.y > 0).map(func(z): return [z.position.x, z.position.y, z.size.x, z.size.y])
	out.mask_image = Image.create_from_data(w, h, false, Image.FORMAT_RGB8, vis)
	return out


static func _draws_ui(c: Control) -> bool:
	if c is Label or c is RichTextLabel or c is TextureRect or c is ColorRect or c is Panel or c is PanelContainer \
			or c is NinePatchRect or c is BaseButton or c is Range or c is LineEdit or c is TextEdit:
		return true
	var sc = c.get_script()
	return sc != null and (sc as Script).get_script_method_list().any(func(m): return m.name == "_draw")


## 第 11 条：录 9 秒演出给 Kyo 看。配 --write-movie 出视频；--out= 存六张关键帧；--art=<目录> 用真图（目录里的 hall_stage4_*.png 顶替同名资源，不进库）
func _record() -> void:
	var art_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--art="):
			art_dir = arg.substr(6)
	if art_dir != "":
		_install_real_art(art_dir)
	var map := await open_s3_lobby()
	await frames(240)  # 等新档的成就提示收掉再开演
	var marks := [0.0, 0.8, 3.0, 4.5, 7.0]
	print("[T743] record start frame ", Engine.get_frames_drawn())
	var flag := start(map)
	var node := node_of(map)
	var next := 0
	while not flag[0] and node != null and is_instance_valid(node):
		if next < marks.size() and node.t >= marks[next]:
			await RenderingServer.frame_post_draw
			_save_key(marks[next])
			next += 1
			continue
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	_save_key(9.0)
	print("[T743] record end frame ", Engine.get_frames_drawn())
	await frames(30)
	check("record_finished", flag[0] and map.stage4_last_run.get("cancelled", true) == false, map.stage4_last_run)
	await close(map)


func _save_key(at: float) -> void:
	if out_dir == "":
		return
	var image := get_viewport().get_texture().get_image()
	image.save_png(out_dir.path_join("t743_key_%04.1fs.png" % at))
	print("[T743] key ", at)


func _install_real_art(dir: String) -> void:
	var files := DirAccess.get_files_at(dir)
	for file in files:
		if not (file.begins_with("hall_stage4_") and file.ends_with(".png")):
			continue
		var image := Image.load_from_file(dir.path_join(file))
		if image == null:
			continue
		var texture := ImageTexture.create_from_image(image)
		texture.take_over_path("res://content/lobby/" + file)
		_fixtures.append(texture)
		print("[T743] real art ", file, " ", image.get_size())
