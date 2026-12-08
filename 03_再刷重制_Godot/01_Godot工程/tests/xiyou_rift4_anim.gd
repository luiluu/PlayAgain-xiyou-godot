extends Node
## 四阶利姆露现身漫画卡 5 全链路接线与端到端联测（T754；分镜 v0.3 §4/§8 卡 5、大厅 v0.5 §4.2/§4.7/§6.2、D322/D325）。
## 覆盖：
## 1) EV208 111/411/412 结构：成立支精确为 play → replayMissed → transformLobby（先 32.5s 漫画、再补播、后 9 秒变身）；
##    411 Else 支完整保留像素过场含 223 → transformLobby → 101/401；RIFT4_ANIM=false 回到顶层像素过场。
## 2) 三层开关、天启篇隔离、19 项 REQUIRED_ASSETS 逐项缺失守卫（含 #16 mid_end / #18 r5c / #19 r2b_lurk），
##    以及正式 rift4_comic_sfx.ogg 正向 audio_loaded==true 断言与缺 OGG 静音续播。
## 3) CodexRift4.replayMissed() 逐句参数对齐 rift.gd:540-585（含 D325「刚才的化形怪…」），播完清空且天启篇零弹窗。
## 4) T743 R1 P3-4（T753 P3-1）回归：非事件态挂凭据后开演前同图重定位触发 _drop_stage4_hold() 必须恢复 lobby_fx.set_process(true)。
## 5) 真开 Map004 端到端全链路：
##    - 同次进厅刚看完 rift3 挡住 EV208 → 离厅进 Map132 再回 Map004 隔次触发 EV208；
##    - 自然播满 32.5s（漫画全程三阶大厅、18.5s 只预载不热切、P10 露底仍三阶、零弹窗）→ 无缝进 9 秒变身 → 四阶大厅、凭据只释放一次、BGM 切四阶新曲、落自开关 A、再进不重播；
##    - 早跳 15.0s → 补播 4 句在三阶大厅上（位于变身之前）→ 9 秒变身只跑一次 → 四阶大厅；
##    - 晚跳 28.0s → 仅补播最后 2 句（stay/after）→ 9 秒变身 → 四阶大厅；
##    - 漫画中段离图（load_map(132)）→ 漫画与凭据干净回收、不续播旧曲、不弹补播、不跨图开演；
##    - 天启篇全隔离：available==false、play_rift4_anim 零节点零凭据、无 EV208。
## 6) 带窗口模式下传 --capture-dir <绝对目录> 可同步导出三阶进厅→漫画（含 7.8s P5 镰臂遮挡抽帧）→变身→四阶大厅及早跳补播关键帧截图。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const TIMEOUT_FRAMES := 900

var passed := 0
var total := 0
var _capture_dir := ""


class _MockHost:
	extends RefCounted
	var map_serial := 0
	var msgs: Array[Dictionary] = []

	func show_message(msg: Dictionary) -> int:
		msgs.append(msg.duplicate(true))
		return 0


class _NoSerialHost:
	extends RefCounted
	var msgs: Array[Dictionary] = []
	var played := 0
	var transformed := 0

	func show_message(msg: Dictionary) -> int:
		msgs.append(msg.duplicate(true))
		return 0

	func play_rift4_anim() -> void:
		played += 1

	func play_stage4_transform() -> void:
		transformed += 1


class _BareHost:
	extends RefCounted


class _MockInterp:
	extends RefCounted
	var host
	var cancelled := false

	func _init(h) -> void:
		host = h

	func host_alive() -> bool:
		return host != null

	func cancel() -> void:
		cancelled = true

	func is_cancelled() -> bool:
		return cancelled


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail))


func _ready() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _parse_capture_dir() -> String:
	var args := OS.get_cmdline_user_args()
	for i in range(args.size()):
		if args[i] == "--capture-dir" and i + 1 < args.size():
			return args[i + 1]
	return ""


func _seen() -> Array:
	XConfig.ensure_loaded()
	return XConfig._values.codexWhisperSeen as Array


func _hide_stray_popups(map: XMapScene = null) -> void:
	var root := get_tree().root
	for ch in root.get_children():
		if ch is CanvasLayer and ch.layer >= 89:
			ch.visible = false
	for p in XAchievementPopup._stack.duplicate():
		if is_instance_valid(p):
			p.visible = false
			p.queue_free()
	XAchievementPopup._stack.clear()
	if map != null and is_instance_valid(map) and map.ui != null:
		for ch in map.ui.get_children():
			if ch is XAchievementPopup:
				ch.visible = false
				ch.queue_free()


func _shot(filename: String, map: XMapScene = null) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	_hide_stray_popups(map)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var out_path := _capture_dir.path_join(filename)
	var err := img.save_png(out_path)
	print("CAPTURE ", filename, " err=", err, " size=", img.get_size())


func _reset_to_stage3_next_visit() -> void:
	XState.new_game(3, 1, [8, 9, 10])   # 确保处于西游档（避免前序天启篇测试拦截 whisper_mark）
	var arr := _seen()
	arr.clear()
	XConfig.whisper_mark("rift1")
	XConfig.whisper_mark("rift2")
	XConfig.whisper_mark("rift3")
	XRift.on_map_setup(132)   # 模拟已离开大厅，清掉 rift3@thisvisit，下次进厅自动触发 EV208
	XMessageBox.transcript.clear()
	XRift4Anim.missed_lines.clear()
	XRift.clear_cache()


func _open_lobby(x := 14, y := 26, map_id := 4) -> XMapScene:
	var s := XState.new_game(3, 1, [8, 9, 10])
	s.map_id = map_id
	s.x = x
	s.y = y
	var map := XMapScene.new()
	add_child(map)
	return map


func _close_map(map: XMapScene) -> void:
	if map != null and is_instance_valid(map):
		map.queue_free()
	await frames(3)


func _wait_for_anim(map: XMapScene, max_frames := 240) -> XRift4Anim:
	for _i in range(max_frames):
		await frames(1)
		var node := map.get_node_or_null(XRift4Anim.NODE_NAME)
		if node is XRift4Anim:
			return node as XRift4Anim
	return null


func _wait_for_transform(map: XMapScene, max_frames := 240) -> XLobbyStage4Transform:
	for _i in range(max_frames):
		await frames(1)
		if is_instance_valid(map._s4_transform):
			return map._s4_transform
	return null


func _wait_not_busy(map: XMapScene, max_frames := 300) -> bool:
	for _i in range(max_frames):
		await frames(1)
		if not map.busy and map.get_node_or_null(XRift4Anim.NODE_NAME) == null and not map._s4_transform_running:
			return true
	return false


func _step_transform_to_end(node: XLobbyStage4Transform, capture_mid := false, map: XMapScene = null) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.set_process(false)
	# 在带窗口模式下等待真实双快照截帧完成（最多 20 帧）
	for _i in range(20):
		if not is_instance_valid(node) or node.done:
			return
		node.step(0.05)
		await frames(1)
		if node.t >= 0.85:
			break
	if capture_mid and is_instance_valid(node) and not node.done:
		node.step(maxf(0.0, 4.5 - node.t))
		await _shot("08_transform_mid_45s.png", map)
	if is_instance_valid(node) and not node.done:
		node.step(XLobbyStage4Transform.DURATION + 1.0)
	await frames(3)


func _run() -> void:
	TestEnv.isolate("xiyou_rift4_anim", false)
	XTestMode.set_enabled(false)
	check("env.test_mode_off", not XTestMode.enabled())
	_capture_dir = _parse_capture_dir()

	var old_fest := XFestLobby.ENABLED
	var old_guide := XGuide.MILESTONE_ENABLED
	var old_auto := XMessageBox.auto
	var old_s2 := XRift.STAGE2
	var old_s3 := XRift.STAGE3
	var old_s4 := XRift.STAGE4
	var old_r4_anim := XRift.RIFT4_ANIM
	var old_anim_en := XRift4Anim.ENABLED
	var old_s4_lobby := XLobbyCorruption.STAGE4_ENABLED
	var old_s4_tf := XLobbyCorruption.STAGE4_TRANSFORM
	var old_fake_snap := XLobbyStage4Transform.TEST_FAKE_SNAPSHOT

	XFestLobby.ENABLED = false
	XGuide.MILESTONE_ENABLED = false
	XMessageBox.auto = true
	XConfig.set_flag("codexScreenFx", true)
	XRift.STAGE2 = true
	XRift.STAGE3 = true
	XRift.STAGE4 = true
	XRift.RIFT4_ANIM = true
	XRift4Anim.ENABLED = true
	XLobbyCorruption.STAGE4_ENABLED = true
	XLobbyCorruption.STAGE4_TRANSFORM = true
	XLobbyStage4Transform.TEST_FAKE_SNAPSHOT = DisplayServer.get_name() == "headless"

	_test_ev208_structure()
	await _test_available_19_assets_and_audio()
	await _test_replay_missed_unit()
	await _test_p3_1_drop_hold_restores_fx()
	await _test_e2e_next_visit_full_chain()
	await _test_e2e_early_skip_15s()
	await _test_e2e_late_skip_28s()
	await _test_e2e_mid_comic_map_change()
	await _test_tianqi_isolation()

	XRift4Anim._asset_exists_override = Callable()
	XRift4Anim._asset_load_override = Callable()
	XRift4Anim.missed_lines.clear()
	XFestLobby.ENABLED = old_fest
	XGuide.MILESTONE_ENABLED = old_guide
	XMessageBox.auto = old_auto
	XRift.STAGE2 = old_s2
	XRift.STAGE3 = old_s3
	XRift.STAGE4 = old_s4
	XRift.RIFT4_ANIM = old_r4_anim
	XRift4Anim.ENABLED = old_anim_en
	XLobbyCorruption.STAGE4_ENABLED = old_s4_lobby
	XLobbyCorruption.STAGE4_TRANSFORM = old_s4_tf
	XLobbyStage4Transform.TEST_FAKE_SNAPSHOT = old_fake_snap
	XRift.clear_cache()

	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _test_ev208_structure() -> void:
	XState.new_game(3, 1, [8, 9, 10])
	XRift.RIFT4_ANIM = true
	var ev := XRift._rift4_event()
	var list: Array = ev.pages[1].list
	check("ev208.first_mark", int(list[0].code) == 355 and str(list[0].parameters[0]) == "CodexWhisper.mark('rift4');")
	var i111 := list.find_custom(func(c): return int(c.code) == 111 and str(c.parameters[1]) == "CodexRift4.available()")
	var i411 := list.find_custom(func(c): return int(c.code) == 411)
	var i412 := list.find_custom(func(c): return int(c.code) == 412)
	check("ev208.has_branch_bounds", i111 == 1 and i411 > i111 and i412 > i411, [i111, i411, i412])
	# 成立支严格 3 条 355：先 play → 再 replayMissed → 后 transformLobby（绝不反序，不含像素指令）
	var then_branch: Array = list.slice(i111 + 1, i411)
	var then_scripts: Array[String] = []
	for c in then_branch:
		if int(c.code) == 355:
			then_scripts.append(str(c.parameters[0]))
	check("ev208.then_exact_3_355_order", then_scripts == [
		"CodexRift4.play();",
		"CodexRift4.replayMissed();",
		"CodexRift4.transformLobby();",
	] and then_branch.all(func(c): return int(c.indent) == 1 and int(c.code) in [355, 0]), then_scripts)
	# Else 支保留完整像素过场：205 → 223 → 355 transformLobby → 101/401
	var else_branch: Array = list.slice(i411 + 1, i412)
	var else_tf := else_branch.find_custom(func(c): return int(c.code) == 355 and str(c.parameters[0]) == "CodexRift4.transformLobby();")
	check("ev208.else_keeps_pixel_transform", else_tf > 1
		and int(else_branch[else_tf - 1].code) == 223
		and int(else_branch[else_tf + 1].code) == 101
		and int(else_branch[else_tf].indent) == 1, else_tf)
	check("ev208.ends_self_switch_a", int(list[list.size() - 2].code) == 123 and str(list[list.size() - 2].parameters[0]) == "A")

	# RIFT4_ANIM=false：直接顶层像素体，不含 111 / CodexRift4.play()
	XRift.RIFT4_ANIM = false
	var ev_px := XRift._rift4_event()
	var list_px: Array = ev_px.pages[1].list
	check("ev208.anim_off_direct_pixel", not list_px.any(func(c): return int(c.code) == 111 or (int(c.code) == 355 and str(c.parameters[0]) == "CodexRift4.play();"))
		and list_px.any(func(c): return int(c.code) == 355 and str(c.parameters[0]) == "CodexRift4.transformLobby();"))
	XRift.RIFT4_ANIM = true


func _test_available_19_assets_and_audio() -> void:
	XState.new_game(3, 1, [8, 9, 10])
	XRift4Anim._asset_exists_override = Callable()
	XRift4Anim._asset_load_override = Callable()
	check("assets.required_count_19", XRift4Anim.REQUIRED_ASSETS.size() == 19, XRift4Anim.REQUIRED_ASSETS.size())
	check("assets.all_19_real_exist", XRift4Anim.REQUIRED_ASSETS.all(func(p): return ResourceLoader.exists(p)))
	check("assets.available_true_real", XRift4Anim.available() and bool(MVScript.eval_expr("CodexRift4.available()")))

	# 逐项模拟 19 张必填素材缺任意 1 项 → available()==false（覆盖 #16 mid_end / #18 r5c / #19 r2b_lurk）
	var all_missing_blocked := true
	var failed_paths: Array[String] = []
	for miss_p in XRift4Anim.REQUIRED_ASSETS:
		XRift4Anim._asset_exists_override = func(p: String) -> bool: return p != miss_p
		if XRift4Anim.available() or bool(MVScript.eval_expr("CodexRift4.available()")):
			all_missing_blocked = false
			failed_paths.append(miss_p)
	XRift4Anim._asset_exists_override = Callable()
	check("assets.each_of_19_missing_blocks", all_missing_blocked, failed_paths)

	# 正式 OGG 正向断言（回应 T746 R1 观察 #2）
	var sfx_stream := XRift4Anim._load_optional_audio_safe(XRift4Anim.AUDIO_SFX)
	check("audio.real_ogg_safe_loaded", sfx_stream != null and sfx_stream is AudioStreamOggVorbis, sfx_stream)
	var anim_real := XRift4Anim.play(self, null, false)
	check("audio.real_player_audio_loaded_true", anim_real != null and bool(anim_real.state().audio_loaded)
		and bool(anim_real.state().mid_assets_ready) and not bool(anim_real.state().placeholder_mode),
		anim_real.state() if anim_real != null else null)
	if anim_real != null:
		anim_real.set_process(false)
		anim_real.queue_free()
		await frames(1)

	# 缺失 OGG 不影响 available()，静音续播不回退
	XRift4Anim._asset_load_override = func(p: String):
		if p == XRift4Anim.AUDIO_SFX:
			return null
		return ResourceLoader.load(p)
	var anim_silent := XRift4Anim.play(self, null, false)
	check("audio.missing_ogg_silent_not_fallback", XRift4Anim.available() and anim_silent != null
		and not bool(anim_silent.state().audio_loaded) and not bool(anim_silent.state().placeholder_mode))
	if anim_silent != null:
		anim_silent.set_process(false)
		anim_silent.queue_free()
		await frames(1)
	XRift4Anim._asset_load_override = Callable()


func _test_replay_missed_unit() -> void:
	XState.new_game(3, 1, [8, 9, 10])
	var host := _MockHost.new()
	var interp := _MockInterp.new(host)
	XRift4Anim.missed_lines = ["whisper", "sense", "devour", "stay", "after"]
	await MVScript.run("CodexRift4.replayMissed();", interp)
	var actor := XDB.rec("Actors", XRift.RIMURU_ACTOR)
	var fn := str(actor.get("faceName", "利姆鲁"))
	var fi := int(actor.get("faceIndex", 0))
	check("replay.5_lines_cleared", host.msgs.size() == 5 and XRift4Anim.missed_lines.is_empty(), host.msgs.size())
	if host.msgs.size() == 5:
		check("replay.whisper_params", host.msgs[0].face == "" and int(host.msgs[0].background) == 1 and int(host.msgs[0].position) == 1
			and str(host.msgs[0].lines[0]) == XRift.rift4_line("whisper"), host.msgs[0])
		check("replay.devour_d325_params", host.msgs[2].face == fn and int(host.msgs[2].index) == fi
			and int(host.msgs[2].background) == 0 and int(host.msgs[2].position) == 2
			and str(host.msgs[2].lines[0]).contains("刚才的化形怪") and not str(host.msgs[2].lines[0]).contains("刚才那只"), host.msgs[2])
		check("replay.after_params", host.msgs[4].face == "" and int(host.msgs[4].background) == 2 and int(host.msgs[4].position) == 1
			and str(host.msgs[4].lines[0]) == XRift.rift4_line("after"), host.msgs[4])

	# 天启篇调 replayMissed 零弹窗且清空
	var tq := XState.new_game(3, 1, [8, 9, 10])
	tq.flags["tianqi"] = {"rules": 1}
	XState.current = tq
	var host_tq := _MockHost.new()
	XRift4Anim.missed_lines = ["sense", "devour"]
	await MVScript.run("CodexRift4.replayMissed();", _MockInterp.new(host_tq))
	check("replay.tianqi_blocked", host_tq.msgs.is_empty() and XRift4Anim.missed_lines.is_empty(), host_tq.msgs)

	# R1 回归：无 map_serial 的替身宿主（如 xiyou_script_census 的 CensusHost）跑三条 CodexRift4 路由不报 int(null) 且不误 cancel
	XState.new_game(3, 1, [8, 9, 10])
	var no_serial := _NoSerialHost.new()
	var it_ns := _MockInterp.new(no_serial)
	XRift4Anim.missed_lines = ["stay"]
	var u1: Array = await MVScript.run("CodexRift4.play();", it_ns)
	var u2: Array = await MVScript.run("CodexRift4.replayMissed();", it_ns)
	var u3: Array = await MVScript.run("CodexRift4.transformLobby();", it_ns)
	check("replay.no_serial_host_safe", u1.is_empty() and u2.is_empty() and u3.is_empty()
		and no_serial.played == 1 and no_serial.msgs.size() == 1 and no_serial.transformed == 1
		and XRift4Anim.missed_lines.is_empty() and not it_ns.cancelled,
		[u1, u2, u3, no_serial.played, no_serial.msgs.size(), no_serial.transformed, it_ns.cancelled])
	var bare := _BareHost.new()
	var it_bare := _MockInterp.new(bare)
	XRift4Anim.missed_lines = ["after"]
	var ub: Array = await MVScript.run("CodexRift4.replayMissed();", it_bare)
	check("replay.bare_host_clears_without_crash", ub.is_empty() and XRift4Anim.missed_lines.is_empty() and not it_bare.cancelled,
		[ub, XRift4Anim.missed_lines, it_bare.cancelled])


func _test_p3_1_drop_hold_restores_fx() -> void:
	# T743 R1 P3-4（T753 P3-1）：非事件态挂 begin_stage4_hold() 暂停 lobby_fx，开演前同图重定位触发 _drop_stage4_hold() 后恢复处理
	_reset_to_stage3_next_visit()
	XConfig.whisper_mark("rift4")   # 防止 EV208 自动启动，保持非事件态
	XLobbyCorruption.STAGE4_ENABLED = false
	var map := _open_lobby(14, 26)
	await frames(8)
	var fx := map.lobby_fx
	var proc_before := is_instance_valid(fx) and fx.is_processing()
	map.begin_stage4_hold()
	var paused_during_hold := map.has_stage4_hold() and bool(map._stage4_hold.get("fx_paused", false)) and not fx.is_processing()
	map.load_map(4, 14, 27, 2)
	await frames(2)
	check("p3_1.drop_hold_restores_fx_process", proc_before and paused_during_hold and not map.has_stage4_hold() and fx.is_processing(),
		[proc_before, paused_during_hold, map.has_stage4_hold(), fx.is_processing()])
	XLobbyCorruption.STAGE4_ENABLED = true
	await _close_map(map)


func _test_e2e_next_visit_full_chain() -> void:
	# 1) 同次进厅刚看完 rift3：在厅内刚标 rift3（带 rift3@thisvisit），挡住 EV208 不触发
	XState.new_game(3, 1, [8, 9, 10])
	var arr := _seen()
	arr.clear()
	XConfig.whisper_mark("rift1")
	XConfig.whisper_mark("rift2")
	XConfig.whisper_mark("rift3")
	XRift.clear_cache()
	var map := _open_lobby(14, 26)
	# 模拟刚在本次进厅里看完 rift3（写 rift3@thisvisit），刷新事件表确认 EV208 不触发
	XConfig.whisper_mark("rift3")
	map.refresh_events()
	await frames(12)
	var same_visit_blocked := map.get_node_or_null(XRift4Anim.NODE_NAME) == null and not map.busy and not _seen().has("rift4")
	check("e2e.same_visit_does_not_trigger", same_visit_blocked, [_seen(), map.busy])
	await _shot("01_s3_lobby_entry.png", map)

	# 2) 离厅进 Map132 再回 Map004：隔次进厅自动触发 EV208 → 32.5s 漫画 → 9 秒实机变身 → 四阶大厅
	await map.load_map(132, 8, 3, 2)
	await frames(4)
	XMessageBox.transcript.clear()
	await map.load_map(4, 14, 29, 8)
	var anim := await _wait_for_anim(map, 240)
	var fx := map.lobby_fx
	var s3_bgm := map._bgm_name
	check("e2e.next_visit_starts_comic", anim != null and map.running_event_id == XRift.RIFT4
		and map.has_stage4_hold() and map.bgm.stream_paused and not fx._s4_applied
		and bool(anim.state().audio_loaded) and bool(anim.state().mid_assets_ready),
		[anim != null, map.running_event_id, map.has_stage4_hold(), fx._s4_applied])
	if anim == null:
		await _close_map(map)
		return

	anim.set_process(false)
	# 推进到 P1 (1.2s) 核对 & 截帧
	anim.step(1.2, false)
	await _shot("02_comic_p1_whisper.png", map)
	# 推进到 P5 (7.8s) 重点核对 T746 R1 观察 #1 镰臂与裂颅遮挡
	anim.step(7.8 - anim._t, false)
	await _shot("03_comic_p5_78s_scythe_check.png", map)
	# 推进到 P9 (16.2s) 金瞳＋暴食黑涡特写稳态拍
	anim.step(16.2 - anim._t, false)
	await _shot("04_comic_p9_beelzebub.png", map)
	# 跨过 18.5s 预载信号到 19.45s 锁帧态：断言预载只发一次、仍未热切大厅（全程三阶！）
	anim.step(19.45 - anim._t, false)
	check("e2e.p9b_1945s_prepare_only_still_s3", int(anim.state().prepare_emit_count) == 1
		and not fx._s4_applied and map.has_stage4_hold() and map.bgm.stream_paused,
		[anim.state().prepare_emit_count, fx._s4_applied, map.has_stage4_hold()])
	await _shot("05_comic_p9b_1945s_bent.png", map)
	# 推进到 P10 (20.15s)：吞页露出三阶大厅
	anim.step(20.15 - anim._t, false)
	check("e2e.p10_reveals_s3_lobby", str(anim.state().phase_name) == "P10" and not fx._s4_applied, [anim.state().phase_name, fx._s4_applied])
	await _shot("06_comic_p10_devour_s3.png", map)
	# 推进到 P11c (28.5s)：微笑立绘＋唯一史莱姆彩蛋＋26px 三行断行
	anim.step(28.5 - anim._t, false)
	await _shot("07_comic_p11c_stay_3line.png", map)
	# 自然播满 32.5s：零弹窗、不释放凭据、立刻进入 9 秒实机变身
	anim.step(XRift4Anim.TOTAL_DURATION - anim._t + 0.05, false)
	await frames(2)
	check("e2e.comic_natural_end_no_missed_keeps_hold", XRift4Anim.missed_lines.is_empty()
		and XMessageBox.transcript.is_empty() and map.has_stage4_hold() and not fx._s4_applied,
		[XRift4Anim.missed_lines, XMessageBox.transcript.size(), map.has_stage4_hold(), fx._s4_applied])

	var tf := await _wait_for_transform(map, 180)
	check("e2e.transform_starts_after_comic", tf != null and map.has_stage4_hold() and map.stage4_hold_releases == 0,
		[tf != null, map.has_stage4_hold(), map.stage4_hold_releases])
	await _step_transform_to_end(tf, true, map)
	var settled := await _wait_not_busy(map, 240)
	var expected_s4_bgm := XLobbyCorruption.stage4_bgm_override(4, s3_bgm)
	check("e2e.final_s4_lobby_ready", settled and fx._s4_applied
		and int(XLobbyCorruption.record(XState.current).maxStage) == 4
		and not map.has_stage4_hold() and map.stage4_hold_releases == 1
		and map._bgm_name == expected_s4_bgm and not map.bgm.stream_paused
		and XState.current.self_switch(4, XRift.RIFT4, "A")
		and XMessageBox.transcript.is_empty(),
		[settled, fx._s4_applied, map.stage4_hold_releases, map._bgm_name, expected_s4_bgm, XState.current.self_switch(4, XRift.RIFT4, "A"), XMessageBox.transcript.size()])
	await _shot("09_s4_lobby_final.png", map)

	# 3) 再离厅重进：绝不重播漫画也不重演变身
	await map.load_map(132, 8, 3, 2)
	await frames(2)
	await map.load_map(4, 14, 29, 8)
	await frames(12)
	check("e2e.reenter_no_replay", map.get_node_or_null(XRift4Anim.NODE_NAME) == null
		and map._s4_transform == null and not map.busy and map.lobby_fx._s4_applied)
	await _close_map(map)


func _test_e2e_early_skip_15s() -> void:
	_reset_to_stage3_next_visit()
	var map := _open_lobby(14, 26)
	var anim := await _wait_for_anim(map, 240)
	var fx := map.lobby_fx
	check("skip15.started", anim != null)
	if anim == null:
		await _close_map(map)
		return
	anim.set_process(false)
	anim.step(15.0, false)
	# 15.0s 触发跳过：走 0.25s 黑幕淡出完成
	anim.step(0.01, true)
	anim.step(XRift4Anim.SKIP_FADE_SEC + 0.05, false)
	var expected_missed := ["sense", "devour", "stay", "after"]
	check("skip15.missed_4_lines_and_prepare_fired", XRift4Anim.missed_lines == expected_missed
		and int(anim.state().prepare_emit_count) == 1 and not fx._s4_applied,
		[XRift4Anim.missed_lines, anim.state().prepare_emit_count, fx._s4_applied])

	# 若需要截早跳补播叠在三阶大厅上的实拍，先关自动翻页、等对话框展开与字打完截一张，再开回自动翻页并推进该句
	var manual_replayed: Array[String] = []
	if not _capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		XMessageBox.auto = false
		for _i in range(60):
			await frames(1)
			if map.message.is_busy():
				break
		await frames(16)   # 等展开动画完成
		var ev_fast := InputEventKey.new()
		ev_fast.keycode = KEY_ENTER
		ev_fast.pressed = true
		Input.parse_input_event(ev_fast)
		await frames(1)
		ev_fast = InputEventKey.new()
		ev_fast.keycode = KEY_ENTER
		ev_fast.pressed = false
		Input.parse_input_event(ev_fast)
		await frames(6)
		if map.message._msg != null:
			manual_replayed.append(str(map.message._msg.lines))
		check("skip15.replay_before_transform_on_s3", map.message.is_busy() and not fx._s4_applied and map._s4_transform == null and map.has_stage4_hold())
		await _shot("10_early_skip_replay_on_s3.png", map)
		XMessageBox.auto = true
		for _k in range(3):
			if not map.message.is_busy():
				break
			var ev_enter := InputEventKey.new()
			ev_enter.keycode = KEY_ENTER
			ev_enter.pressed = true
			Input.parse_input_event(ev_enter)
			await frames(1)
			var ev_up := InputEventKey.new()
			ev_up.keycode = KEY_ENTER
			ev_up.pressed = false
			Input.parse_input_event(ev_up)
			await frames(4)

	# 等补播结束、进入 9 秒变身（只跑一次！）
	var tf := await _wait_for_transform(map, 240)
	var lines := XMessageBox.transcript.map(func(m): return str(m))
	for ml in manual_replayed:
		lines.append(ml)
	var joined := "\n".join(lines)
	check("skip15.replayed_4_before_transform", tf != null and lines.size() == 4
		and joined.contains("热闹多了") and joined.contains("刚才的化形怪")
		and joined.contains("兑换大厅落脚") and joined.contains("新伙伴")
		and not joined.contains("魔素正往这边涌")
		and XRift4Anim.missed_lines.is_empty() and not fx._s4_applied,
		[tf != null, lines.size(), joined, fx._s4_applied])
	await _step_transform_to_end(tf, false, map)
	var settled := await _wait_not_busy(map, 240)
	check("skip15.transform_finishes_once", settled and fx._s4_applied
		and map.stage4_hold_releases == 1 and XState.current.self_switch(4, XRift.RIFT4, "A"),
		[settled, fx._s4_applied, map.stage4_hold_releases, XState.current.self_switch(4, XRift.RIFT4, "A")])
	await _close_map(map)


func _test_e2e_late_skip_28s() -> void:
	_reset_to_stage3_next_visit()
	var map := _open_lobby(14, 26)
	var anim := await _wait_for_anim(map, 240)
	var fx := map.lobby_fx
	check("skip28.started", anim != null)
	if anim == null:
		await _close_map(map)
		return
	anim.set_process(false)
	anim.step(28.0, false)
	anim.step(0.01, true)
	anim.step(XRift4Anim.SKIP_FADE_SEC + 0.05, false)
	check("skip28.missed_last_2", XRift4Anim.missed_lines == ["stay", "after"], XRift4Anim.missed_lines)
	var tf := await _wait_for_transform(map, 240)
	var lines := XMessageBox.transcript.map(func(m): return str(m))
	var joined := "\n".join(lines)
	check("skip28.replayed_2_before_transform", tf != null and lines.size() == 2
		and joined.contains("兑换大厅落脚") and joined.contains("新伙伴")
		and not joined.contains("刚才的化形怪"), [tf != null, lines.size(), joined])
	await _step_transform_to_end(tf, false, map)
	var settled := await _wait_not_busy(map, 240)
	check("skip28.finishes_cleanly", settled and fx._s4_applied and map.stage4_hold_releases == 1
		and XState.current.self_switch(4, XRift.RIFT4, "A"))
	await _close_map(map)


func _test_e2e_mid_comic_map_change() -> void:
	_reset_to_stage3_next_visit()
	var map := _open_lobby(14, 26)
	var anim := await _wait_for_anim(map, 240)
	check("leave.started", anim != null)
	if anim == null:
		await _close_map(map)
		return
	var old_stream := map.bgm.stream
	anim.set_process(false)
	anim.step(10.0, false)
	await map.load_map(132, 8, 3, 2)
	await frames(6)
	check("leave.cleaned_no_leak", map.map_id == 132
		and map.get_node_or_null(XRift4Anim.NODE_NAME) == null
		and not map.has_stage4_hold() and map.stage4_hold_releases == 0
		and map._s4_transform == null and XRift4Anim.missed_lines.is_empty()
		and XMessageBox.transcript.is_empty()
		and (map.bgm.stream != old_stream or not map.bgm.playing or map.bgm.get_playback_position() < 1.0),
		[map.map_id, map.has_stage4_hold(), map.stage4_hold_releases, XMessageBox.transcript.size()])
	await _close_map(map)


func _test_tianqi_isolation() -> void:
	_reset_to_stage3_next_visit()
	var s := XState.new_game(3, 1, [8, 9, 10])
	s.flags["tianqi"] = {"rules": 1}
	XState.current = s
	s.map_id = 4
	s.x = 14
	s.y = 26
	XRift.clear_cache()
	var map := XMapScene.new()
	add_child(map)
	await frames(10)
	check("tq.available_false", not XRift4Anim.available() and not bool(MVScript.eval_expr("CodexRift4.available()")))
	await map.play_rift4_anim(true)
	check("tq.play_noop", map.get_node_or_null(XRift4Anim.NODE_NAME) == null
		and not map.has_stage4_hold() and not map.lobby_fx._s4_applied
		and not XRift.keep_event(4, XRift.RIFT4, s))
	await _close_map(map)
