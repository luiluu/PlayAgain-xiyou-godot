extends Node
## 【小A·未经审查】四阶利姆露现身漫画实时特效与几何硬线专项（T746，卡 4；分镜 v0.3＋大厅 v0.5＋D325 定稿）。
## 覆盖：comic_halftone.gdshader 复用、P1 实机 Map004 缩入左格与网点缓推、P3 格框蚀融扭曲、
## P4 程序矢量深渊底与 (160,250,960×220) 限定裂隙窗、P4／P5 幕冠深渊层 11 眼逐只点亮且峰值 <1.00×、
## P7 1.10× 急推上限与裂颅七横眼裁区 ≥480×108、P9 4 拍递进＋暴食黑涡＋金瞳锐芒、
## P10 无不透明遮挡底板＋8 块径向残页向心吞页露真实 Map004＋全树粒子 ≤120 硬上限、
## P11 26px 显式 2/2/3 行气泡防遮挡＋25.7s 紫蓝框边微闪不染正文＋南向微尘＋播完与跳过零节点泄漏。
## 截图：带窗口跑加 --audio-driver Dummy ++ --shot=<目录> [--fixture-dir=<临时缩图目录>]（无头时不截）。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var passed := 0
var total := 0
var out_dir := ""
var fixture_dir := ""


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail))


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			out_dir = arg.substr(7)
		elif arg.begins_with("--fixture-dir="):
			fixture_dir = arg.substr(14)
	_run.call_deferred()


func frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func shot(filename: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw()
	var err := get_viewport().get_texture().get_image().save_png(out_dir.path_join(filename))
	check("shot." + filename.get_basename(), err == OK, err)


func _load_fixture_tex(filename: String, w: int, h: int, fill_col: Color) -> Texture2D:
	if fixture_dir != "":
		var full_path := fixture_dir.path_join(filename)
		if FileAccess.file_exists(full_path):
			var img := Image.load_from_file(full_path)
			if img != null and not img.is_empty():
				return ImageTexture.create_from_image(img)
	var synth := Image.create(w, h, false, Image.FORMAT_RGBA8)
	synth.fill(fill_col)
	# 在 R2a/R2b 合成纹理上还原定妆透明外缘并点出醒目紫瞳，便于无夹具 CI 也验证眼带裁切与 P5 逐拍遮挡
	if filename == "rift4_r2_mob.webp":
		synth.fill(Color(0, 0, 0, 0))
		synth.fill_rect(Rect2i(80, 170, 740, 560), fill_col)
		synth.fill_rect(Rect2i(256, 224, 512, 114), Color("7a3ee0"))
	elif filename == "rift4_r2b_lurk.webp":
		for er in XRift4Anim.MUGUAN_EYE_RECTS_768:
			synth.fill_rect(Rect2i(int(er.position.x), int(er.position.y), int(er.size.x), int(er.size.y)), Color("c89eff"))
	return ImageTexture.create_from_image(synth)


func _build_fixture_bank() -> Dictionary:
	return {
		XRift4Anim.TEX_R1_1: _load_fixture_tex("rift4_r1_1.webp", 880, 644, Color("2e164a")),
		XRift4Anim.TEX_R1_2: _load_fixture_tex("rift4_r1_2.webp", 880, 644, Color("48227a")),
		XRift4Anim.TEX_R1_3: _load_fixture_tex("rift4_r1_3.webp", 1024, 256, Color("3c1c66")),
		XRift4Anim.TEX_R1_4: _load_fixture_tex("rift4_r1_4.webp", 1024, 256, Color("24103e")),
		XRift4Anim.TEX_R2_MOB: _load_fixture_tex("rift4_r2_mob.webp", 1024, 1024, Color(0.18, 0.12, 0.30, 0.92)),
		XRift4Anim.TEX_R3_FLAME: _load_fixture_tex("rift4_r3_flame.webp", 960, 270, Color("101c28")),
		XRift4Anim.TEX_R4_CAGE: _load_fixture_tex("rift4_r4_cage.webp", 960, 360, Color("142436")),
		XRift4Anim.TEX_R7_P8A: _load_fixture_tex("rift4_r7_p8a.webp", 920, 452, Color("16283a")),
		XRift4Anim.TEX_R8_P8B: _load_fixture_tex("rift4_r8_p8b.webp", 920, 446, Color("201a38")),
		XRift4Anim.TEX_R5A_P9: _load_fixture_tex("rift4_r5a_p9.webp", 1024, 512, Color("182230")),
		XRift4Anim.TEX_R5B_1: _load_fixture_tex("rift4_r5b_1.webp", 1024, 512, Color("1b2738")),
		XRift4Anim.TEX_R5B_2: _load_fixture_tex("rift4_r5b_2.webp", 1024, 512, Color("202f44")),
		XRift4Anim.TEX_R5B_3: _load_fixture_tex("rift4_r5b_3.webp", 1024, 512, Color("16263c")),
		XRift4Anim.TEX_R9_P9A: _load_fixture_tex("rift4_r9_p9a.webp", 900, 450, Color("151d32")),
		XRift4Anim.TEX_R10_P9B: _load_fixture_tex("rift4_r10_p9b.webp", 960, 424, Color("101528")),
		XRift4Anim.TEX_MID_END: _load_fixture_tex("rift4_mid_end.webp", 1280, 720, Color("0d1220")),
		XRift4Anim.TEX_R6_SETTLE: _load_fixture_tex("rift4_r6_settle.webp", 880, 880, Color(0.18, 0.36, 0.48, 0.85)),
		XRift4Anim.TEX_R5C_PORTRAIT: _load_fixture_tex("rift4_r5c_portrait.webp", 640, 586, Color("1e283a")),
		XRift4Anim.TEX_R2B_LURK: _load_fixture_tex("rift4_r2b_lurk.webp", 768, 768, Color(0.28, 0.14, 0.44, 0.90)),
	}


func _open_map004() -> XMapScene:
	# P3-3：严格保持三阶大厅底图（只记 rift1/rift2/rift3，不记 rift4；建图期暂关 XRift.STAGE4 避开 EV208 自动抢镜，
	# 建图完成后立刻恢复 XRift.STAGE4=true），对齐大厅四阶 v0.5「漫画播放期始终以三阶大厅留底、结束后再进 T743 九秒变身」契约
	XConfig.whisper_mark("rift1")
	XConfig.whisper_mark("rift2")
	XConfig.whisper_mark("rift3")
	XRift.STAGE2 = true
	XRift.STAGE3 = true
	XRift.STAGE4 = false
	XRift.RIFT4_ANIM = true
	XFestLobby.ENABLED = false
	XGuide.MILESTONE_ENABLED = false
	XRift.clear_cache()
	var s := XState.new_game(3, 1, [8, 9, 10])
	s.map_id = 4
	s.x = XRift.CELL.x
	s.y = XRift.CELL.y + 3
	var map := XMapScene.new()
	add_child(map)
	return map


func _hide_stray_popups() -> void:
	var root := get_tree().root
	for ch in root.get_children():
		if ch is CanvasLayer and ch.layer >= 89:
			ch.visible = false
	for p in XAchievementPopup._stack.duplicate():
		if is_instance_valid(p):
			p.visible = false
			p.queue_free()
	XAchievementPopup._stack.clear()


func _sum_particle_amounts(node: Node) -> Dictionary:
	var total_amt := 0
	var count := 0
	var detail := {}
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is CPUParticles2D or cur is GPUParticles2D:
			var amt := int(cur.amount)
			total_amt += amt
			count += 1
			detail[cur.name] = amt
		for ch in cur.get_children():
			stack.append(ch)
	return {"total": total_amt, "count": count, "detail": detail}


func _sample_patch_stats(img: Image, rect: Rect2i) -> Dictionary:
	var min_l := 1.0
	var max_l := 0.0
	var sat_sum := 0.0
	var n := 0
	var x0 := clampi(rect.position.x, 0, img.get_width() - 1)
	var y0 := clampi(rect.position.y, 0, img.get_height() - 1)
	var x1 := clampi(rect.position.x + rect.size.x, x0 + 1, img.get_width())
	var y1 := clampi(rect.position.y + rect.size.y, y0 + 1, img.get_height())
	for y in range(y0, y1, 4):
		for x in range(x0, x1, 4):
			var c := img.get_pixel(x, y)
			var l := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			min_l = minf(min_l, l)
			max_l = maxf(max_l, l)
			var mx := maxf(c.r, maxf(c.g, c.b))
			var mn := minf(c.r, minf(c.g, c.b))
			sat_sum += (mx - mn)
			n += 1
	return {"min_l": min_l, "max_l": max_l, "contrast": max_l - min_l, "avg_sat": sat_sum / maxf(float(n), 1.0), "samples": n}


func _patch_diff(a: Image, b: Image, rect: Rect2i) -> float:
	var diff := 0.0
	var n := 0
	for y in range(rect.position.y, rect.position.y + rect.size.y, 6):
		for x in range(rect.position.x, rect.position.x + rect.size.x, 6):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			diff += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			n += 1
	return diff / maxf(float(n) * 3.0, 1.0)


func _run() -> void:
	TestEnv.isolate("xiyou_rift4_anim_fx", false)
	XTestMode.set_enabled(false)
	check("env.test_mode_off", not XTestMode.enabled())
	var old_enabled := XRift4Anim.ENABLED
	var old_s2 := XRift.STAGE2
	var old_s3 := XRift.STAGE3
	var old_s4 := XRift.STAGE4
	var old_r4_anim := XRift.RIFT4_ANIM
	XRift4Anim.ENABLED = true
	XRift.STAGE2 = true
	XRift.STAGE3 = true
	XRift.STAGE4 = true
	XRift.RIFT4_ANIM = true

	var bank := _build_fixture_bank()
	XRift4Anim._asset_exists_override = func(p: String) -> bool: return bank.has(p)
	XRift4Anim._asset_load_override = func(p: String): return bank.get(p, null)

	_test_shader_and_budget()
	await _test_fx_over_real_map004()
	await _test_skip_cleanup_no_leak()

	XRift4Anim._asset_exists_override = Callable()
	XRift4Anim._asset_load_override = Callable()
	XRift4Anim.ENABLED = old_enabled
	XRift.STAGE2 = old_s2
	XRift.STAGE3 = old_s3
	XRift.STAGE4 = old_s4
	XRift.RIFT4_ANIM = old_r4_anim
	XRift4Anim.missed_lines.clear()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _test_shader_and_budget() -> void:
	check("shader.reuses_halftone", XRift4Anim.SHADER_HALFTONE == XRift3Anim.SHADER_HALFTONE and ResourceLoader.exists(XRift4Anim.SHADER_HALFTONE))
	var sh = load(XRift4Anim.SHADER_HALFTONE)
	check("shader.is_shader", sh is Shader, sh)
	var code := FileAccess.get_file_as_string(XRift4Anim.SHADER_HALFTONE)
	check("shader.canvas_item_no_screen_tex", code.contains("shader_type canvas_item;") and not code.contains("hint_screen_texture") and not code.contains("SCREEN_TEXTURE"))
	check("particles.budget_const", XRift4Anim.total_shard_budget() <= XRift4Anim.MAX_TOTAL_SHARDS and XRift4Anim.MAX_TOTAL_SHARDS == 120, XRift4Anim.total_shard_budget())
	check("assets.fixture_available", XRift4Anim.available())


func _count_visible_muguan_eyes_gui(anim: XRift4Anim) -> int:
	# 逐只隐藏 P5 幕冠眼层并比对窗口像素（同小o 核查口径：单通道最大差 > 0.06 计可见眼）
	RenderingServer.force_draw()
	var base_img := get_viewport().get_texture().get_image()
	var w := base_img.get_width()
	var h := base_img.get_height()
	var vis_cnt := 0
	for eye in anim._pg2_p5_muguan_eyes:
		var gr := eye.get_global_rect()
		eye.visible = false
		RenderingServer.force_draw()
		var alt_img := get_viewport().get_texture().get_image()
		eye.visible = true
		var x0 := clampi(int(floor(gr.position.x)) - 2, 0, w - 1)
		var y0 := clampi(int(floor(gr.position.y)) - 2, 0, h - 1)
		var x1 := clampi(int(ceil(gr.end.x)) + 2, x0 + 1, w)
		var y1 := clampi(int(ceil(gr.end.y)) + 2, y0 + 1, h)
		var hit_px := 0
		for y in range(y0, y1, 2):
			for x in range(x0, x1, 2):
				var ca := base_img.get_pixel(x, y)
				var cb := alt_img.get_pixel(x, y)
				var md := maxf(absf(ca.r - cb.r), maxf(absf(ca.g - cb.g), absf(ca.b - cb.b)))
				if md > 0.06:
					hit_px += 1
		if hit_px >= 2:
			vis_cnt += 1
	RenderingServer.force_draw()
	return vis_cnt


func _test_fx_over_real_map004() -> void:
	var map := _open_map004()
	await frames(6)
	XRift.STAGE4 = true
	_hide_stray_popups()
	await frames(1)
	check("lobby.stage3_backdrop", XRift.stage() == 3 and not XLobbyCorruption.stage4_active() and map.lobby_fx != null and map.lobby_fx.stage3_on(), {"stage": XRift.stage(), "s4": XLobbyCorruption.stage4_active()})
	var is_gui := DisplayServer.get_name() != "headless"
	var lobby_baseline: Image = null
	var lobby_tex: Texture2D = null
	if is_gui:
		RenderingServer.force_draw()
		lobby_baseline = get_viewport().get_texture().get_image()
		lobby_tex = ImageTexture.create_from_image(lobby_baseline)
	else:
		var img := Image.create(320, 180, false, Image.FORMAT_RGBA8)
		img.fill(Color(0.55, 0.52, 0.48, 1.0))
		img.fill_rect(Rect2i(136, 66, 48, 48), XRift4Anim.COLOR_ABYSS_PURPLE)
		lobby_tex = ImageTexture.create_from_image(img)

	var base_children := get_child_count()
	var anim := XRift4Anim.play(self, lobby_tex, false)
	check("fx.created_with_fixtures", anim != null and not bool(anim.state().placeholder_mode) and bool(anim.state().mid_assets_ready))
	if anim == null:
		map.queue_free()
		await frames(2)
		return
	anim.set_process(false)
	var done_flag := [false]
	var prep_count := [0]
	anim.finished.connect(func(): done_flag[0] = true)
	anim.lobby_transform_prepare.connect(func(): prep_count[0] += 1)

	# 1) 全树粒子硬上限审计（96 + 20 = 116 <= 120）
	var pinfo := _sum_particle_amounts(anim)
	check("particles.tree_sum_le_120", int(pinfo.total) > 0 and int(pinfo.total) <= 120 and int(pinfo.count) == 2, pinfo)
	check("particles.p10_96_p11_20", int(anim.state().p10_shards_amount) == 96 and int(anim.state().p11_shards_amount) == 20 and int(anim.state().total_shard_particles) == 116, anim.state())

	# 2) P1 实时入格 Shader 与 0.0–0.30s 收束、0.30–2.60s 缓推
	check("p1.shader_attached", bool(anim.state().p1_shader_ready) and anim._p1_tex_rect.material is ShaderMaterial)
	anim.step(0.06)
	var st_p1_early := anim.state()
	var early_rect: Rect2 = st_p1_early.p1_frame_rect
	check("p1.shrinking_at_0_06s", early_rect.size.x > XRift4Anim.P1_TARGET_RECT.size.x + 20.0 and float(st_p1_early.p1_mix_amount) > 0.05 and float(st_p1_early.p1_mix_amount) < 0.95, st_p1_early)

	anim.step(1.20 - float(anim.state().t))
	await frames(2)
	var settle_rect: Rect2 = anim.state().p1_frame_rect
	check("p1.settled_target_rect", settle_rect.position.distance_to(XRift4Anim.P1_TARGET_RECT.position) < 1.5 and settle_rect.size.distance_to(XRift4Anim.P1_TARGET_RECT.size) < 1.5 and absf(float(anim.state().p1_mix_amount) - 1.0) < 0.001, settle_rect)
	check("p1.narration_below_frame", anim._narration_p1_box.visible and anim._narration_p1_box.position.y >= settle_rect.end.y + 10.0)
	if is_gui:
		RenderingServer.force_draw()
		var p1_img := get_viewport().get_texture().get_image()
		var p1_stats := _sample_patch_stats(p1_img, Rect2i(64, 72, 220, 220))
		check("p1.gpu_halftone_contrast_and_bw", p1_stats.contrast > 0.45 and p1_stats.avg_sat < 0.16, p1_stats)
	await shot("01_p1_halftone_whisper.png")

	anim.step(2.40 - float(anim.state().t))
	check("p1.slow_push_zoom", float(anim.state().p1_zoom) > 1.03 and float(anim.state().p1_zoom) <= 1.041, anim.state().p1_zoom)

	# 3) P3 格框蚀融扭曲（主题①）
	anim.step(5.40 - float(anim.state().t))
	await frames(2)
	check("mid.p3_melt_visible", anim._page1.visible and anim._pg1_melt_layer.visible and anim._pg1_p2_frame.position.y > 60.0 and anim.state().active_panel == "P3")
	await shot("02_p3_frame_melt.png")

	# 4) P4 程序矢量深渊底＋(160,250,960×220) 限定裂隙窗＋幕冠 11 眼逐只点亮（6.2–6.8s）
	anim.step(6.10 - float(anim.state().t))
	await frames(1)
	var rw: Rect2 = anim.state().p4_rift_window_rect
	check("p4.vector_abyss_and_rift_window",
		anim._page2.visible and anim._pg2_p4_abyss_bg.visible and anim._pg2_p4_rift_window.clip_contents
		and rw == Rect2(160, 250, 960, 220) and anim._pg2_p4_muguan_wrap.get_parent() == anim._pg2_p4_rift_window,
		rw)
	check("p4.muguan_eyes_0_at_6_10s", int(anim.state().p4_muguan_lit_eyes) == 0, anim.state().p4_muguan_lit_eyes)

	anim.step(6.50 - float(anim.state().t))
	var mid_lit := int(anim.state().p4_muguan_lit_eyes)
	check("p4.muguan_eyes_progressive_at_6_50s", mid_lit >= 4 and mid_lit <= 8, mid_lit)

	anim.step(6.95 - float(anim.state().t))
	await frames(2)
	var p4_peak_scale := (600.0 / 768.0) * float(anim.state().p4_muguan_zoom)
	check("p4.muguan_all_11_lit_and_downsampled", int(anim.state().p4_muguan_lit_eyes) == 11 and p4_peak_scale < 1.0, {"lit": anim.state().p4_muguan_lit_eyes, "peak": p4_peak_scale})
	await shot("03_p4_abyss_muguan_eyes.png")

	# 5) P5 裂颅破框出格＋幕冠背景层（入场先露出清晰 11 眼与独立举起的镰臂，随后被扑近的裂颅逐拍遮挡大半）
	anim.step(7.35 - float(anim.state().t))
	await frames(2)
	var scythe_entry_deg := float(anim.state().p5_muguan_scythe_deg)
	var p5_entry_eyes := -1
	if is_gui:
		p5_entry_eyes = _count_visible_muguan_eyes_gui(anim)
		check("p5.entry_muguan_eyes_clear", p5_entry_eyes >= 8, {"entry_eyes": p5_entry_eyes})
	await shot("04a_p5_entry_muguan_clear.png")

	anim.step(8.60 - float(anim.state().t))
	await frames(2)
	var p5_peak_scale := (400.0 / 768.0) * float(anim.state().p5_muguan_zoom)
	var scythe_mid_deg := float(anim.state().p5_muguan_scythe_deg)
	check("p5.breakout_and_muguan_bg",
		anim._page2.visible and anim._pg2_p5_root.visible and anim._pg2_p5_inner.clip_contents
		and anim._pg2_p5_muguan_wrap.get_parent() == anim._pg2_p5_inner
		and anim._pg2_p5_muguan_scythe_pivot != null and anim._pg2_p5_muguan_scythe_pivot.get_parent() == anim._pg2_p5_muguan_wrap
		and anim._pg2_p5_mob.get_parent() == anim._pg2_p5_root
		and p5_peak_scale < 1.0 and float(anim.state().p5_muguan_zoom) <= 1.051
		and scythe_mid_deg < scythe_entry_deg - 10.0,
		{"peak": p5_peak_scale, "zoom": anim.state().p5_muguan_zoom, "scythe_entry": scythe_entry_deg, "scythe_mid": scythe_mid_deg})
	await shot("04_p5_breakout_muguan_bg.png")

	anim.step(9.18 - float(anim.state().t))
	await frames(2)
	var scythe_end_deg := float(anim.state().p5_muguan_scythe_deg)
	check("p5.scythe_arm_raised", scythe_end_deg <= -25.0 and scythe_end_deg < scythe_entry_deg - 20.0, {"entry": scythe_entry_deg, "end": scythe_end_deg})
	if is_gui:
		var p5_late_eyes := _count_visible_muguan_eyes_gui(anim)
		check("p5.progressive_occlusion_by_lielu", p5_late_eyes < p5_entry_eyes and p5_late_eyes >= 1 and p5_late_eyes <= 6, {"entry_eyes": p5_entry_eyes, "late_eyes": p5_late_eyes})

	# 6) P7 裂颅七横眼反打：60 Hz 精确首 2 帧纯黑白反色闪、留白无字、急推上限严格锁定 ≤1.10×、裁区 ≥480×108
	check("p7.bw_invert_mode_enabled", absf(float(anim._pg3_p7_mat.get_shader_parameter("bw_mode")) - 1.0) < 0.001)
	var p7_flash_seq: Array[float] = []
	for f_i in range(6):
		var target_t := 10.1001 + float(f_i) / 60.0
		anim.step(target_t - float(anim.state().t))
		p7_flash_seq.append(float(anim._pg3_p7_mat.get_shader_parameter("invert_amount")))
		if f_i == 0 and is_gui:
			await frames(1)
			RenderingServer.force_draw()
			var flash_img := get_viewport().get_texture().get_image()
			var flash_stats := _sample_patch_stats(flash_img, Rect2i(390, 290, 480, 90))
			check("p7.gpu_flash_is_pure_bw", flash_stats.avg_sat < 0.03, flash_stats)
	check("p7.exact_2frame_flash_and_blank_sfx",
		anim._page3.visible and anim._pg3_p7_frame.visible
		and p7_flash_seq[0] > 0.95 and p7_flash_seq[1] > 0.95
		and p7_flash_seq[2] < 0.05 and p7_flash_seq[3] < 0.05 and p7_flash_seq[4] < 0.05 and p7_flash_seq[5] < 0.05
		and (anim.state().active_sfx_ids as Array).is_empty(),
		p7_flash_seq)
	anim.step(10.65 - float(anim.state().t))
	await frames(2)
	await shot("05_p7_eyes_zoom_cap.png")
	anim.step(10.89 - float(anim.state().t))
	var eye_reg: Rect2 = anim.state().p7_eye_region
	check("p7.zoom_strictly_le_1_10_and_region_ok",
		float(anim.state().p7_zoom) <= 1.1001 and float(anim.state().p7_zoom) >= 1.09
		and eye_reg.size.x >= 480.0 and eye_reg.size.y >= 108.0,
		{"zoom": anim.state().p7_zoom, "reg": eye_reg})

	# 7) P9 4 张递进特写＋暴食黑蓝旋涡＋唯一金瞳锐芒
	anim.step(15.95 - float(anim.state().t))
	await frames(2)
	check("p9.beelzebub_vortex_and_gold_eye",
		anim._page5.visible and anim._pg5_vortex_root.visible and anim._pg5_gold_root.visible
		and int(anim.state().p9_step_index) >= 1 and (anim.state().active_sfx_ids as Array).has("p9_rumble"),
		anim.state())
	await shot("06_p9_beelzebub_gold_eye.png")

	# 8) P9b 奇点收束＋格框向心吸弯＋18.5s 预载信号已发＋与 P10 同奇点零跳位衔接
	anim.step(18.85 - float(anim.state().t))
	await frames(2)
	var p9b_c: Vector2 = anim.state().p9b_singularity
	var p10_c: Vector2 = anim.state().p10_singularity
	check("p9b.singularity_and_prepare_sent",
		anim._page6.visible and anim._pg6_p9b_frame.visible and prep_count[0] == 1
		and (anim.state().active_sfx_ids as Array).has("p9b_zip")
		and anim._pg6_p9b_warp.visible and float(anim.state().p9b_frame_bend) > 0.4,
		anim.state())
	await shot("07_p9b_singularity_prepare.png")

	anim.step(19.45 - float(anim.state().t))
	await frames(2)
	var p9b_top_mid_y := 326.0
	if anim._pg6_p9b_warp_border.points.size() > 6:
		p9b_top_mid_y = anim._pg6_p9b_warp_border.points[6].y
	check("p9b_to_p10.same_singularity_and_bent_frame",
		p9b_c.distance_to(p10_c) < 0.01
		and anim._pg6_p9b_pull.position.distance_to(anim._p10_vortex_root.position) < 0.01
		and anim._pg6_p9b_pull.position.distance_to(anim._p10_shards.position) < 0.01
		and absf(float(anim.state().p9b_frame_bend) - 1.0) < 0.001
		and p9b_top_mid_y >= 342.0,
		{"p9b_c": p9b_c, "p10_c": p10_c, "top_mid_y": p9b_top_mid_y, "bend": anim.state().p9b_frame_bend})
	await shot("07b_p9b_settle_bent_frame.png")

	# 9) P10 径向暴食吞页（无不透明遮挡底板，8 块径向残页向心坍缩，≤96 粒子，R6 收势，实时露真实 Map004）
	var p10_opaque_bg := false
	for ch in anim._p10_layer.get_children():
		if ch is ColorRect and ch.visible and ch.size.x >= 1200.0 and ch.size.y >= 700.0 and ch.color.a > 0.5:
			p10_opaque_bg = true
	check("p10.no_opaque_backdrop", not p10_opaque_bg)

	anim.step(19.55 - float(anim.state().t))
	await frames(1)
	check("p10.impact_invert_and_devour_kanji",
		anim.state().phase == XRift4Anim.Phase.P10 and int(anim.state().p10_wedges_visible) == 8
		and float(anim._p10_wedge_mat.get_shader_parameter("invert_amount")) > 0.95
		and (anim.state().active_sfx_ids as Array).has("p10_devour"),
		anim.state())

	anim.step(20.15 - float(anim.state().t))
	await frames(3)
	check("p10.radial_collapse_shards_and_r6",
		float(anim.state().p10_collapse_u) > 0.30 and float(anim.state().p10_collapse_u) < 0.85
		and bool(anim.state().p10_shards_fired) and anim._p10_settle_rect.visible,
		anim.state())
	await shot("08_p10_radial_devour.png")

	anim.step(21.79 - float(anim.state().t))
	await frames(3)
	check("p10.wedges_cleared_reveals_lobby", int(anim.state().p10_wedges_visible) == 0 and not anim._p10_vortex_root.visible and not anim._p10_settle_rect.visible)
	if is_gui:
		RenderingServer.force_draw()
		var reveal_img := get_viewport().get_texture().get_image()
		# 同帧隐藏动画层取真大厅参照（避开动态漩涡与成就弹窗漂移）；带飘散碎屑 <0.12，隐藏碎屑后应逐像素一致 (<0.005)
		anim._p10_shards.visible = false
		RenderingServer.force_draw()
		var reveal_no_shards := get_viewport().get_texture().get_image()
		anim.visible = false
		RenderingServer.force_draw()
		var live_lobby_img := get_viewport().get_texture().get_image()
		anim._p10_shards.visible = true
		anim.visible = true
		RenderingServer.force_draw()
		var center_diff := _patch_diff(live_lobby_img, reveal_img, Rect2i(420, 200, 440, 320))
		var clean_diff := _patch_diff(live_lobby_img, reveal_no_shards, Rect2i(420, 200, 440, 320))
		check("p10.gpu_real_map004_visible", center_diff < 0.12 and clean_diff < 0.005, {"with_shards": center_diff, "clean": clean_diff})

	# 10) P11a~c：26px 字号＋显式 2/2/3 行语义断行＋防遮挡＋25.7s 框边紫蓝微闪不染正文＋P11c 南向微尘
	check("p11.bubble_font_size_26", anim._speech_text_label.get_theme_font_size("font_size") == 26)
	anim.step(22.60 - float(anim.state().t))
	await frames(2)
	var shard_r := anim._p11_portrait_box.get_global_rect()
	var bubble_r := anim._speech_bubble_box.get_global_rect()
	var name_r := anim._speech_nameplate.get_global_rect()
	var text_r := anim._speech_text_label.get_global_rect()
	check("p11a.no_overlap_and_2line_fit",
		shard_r.end.x < bubble_r.position.x and name_r.end.y <= text_r.position.y + 4.0
		and anim._speech_tail_white.visible and anim._speech_text_label.get_line_count() == 2
		and bubble_r.end.x <= 1280.0 and bubble_r.end.y <= 720.0,
		{"lines": anim._speech_text_label.get_line_count(), "shard": shard_r, "bubble": bubble_r})
	await shot("09_p11a_smile_slime_sense.png")

	# P11b 25.75s：2 行 devour＋框边紫蓝微闪严禁染正文
	anim.step(25.75 - float(anim.state().t))
	await frames(2)
	var body_col: Color = anim._speech_text_label.get_theme_color("font_color")
	check("p11b.flash_edge_only_not_text",
		bool(anim.state().p11_flash_edge_active) and anim._speech_flash_corner.visible
		and body_col.is_equal_approx(XRift4Anim.COLOR_INK)
		and anim._speech_text_label.get_line_count() == 2,
		{"color": body_col.to_html(false), "lines": anim._speech_text_label.get_line_count()})

	# P11c 28.40s：3 行 stay＋框边微闪退尽＋南向青蓝微尘可见
	anim.step(28.40 - float(anim.state().t))
	await frames(2)
	var any_mote_vis := false
	for m in anim._p11_south_motes:
		if m.visible:
			any_mote_vis = true
			break
	check("p11c.stay_3line_and_south_motes",
		not bool(anim.state().p11_flash_edge_active) and not anim._speech_flash_corner.visible
		and anim._speech_text_label.get_line_count() == 3 and any_mote_vis,
		{"lines": anim._speech_text_label.get_line_count(), "motes": any_mote_vis})
	await shot("10_p11c_stay_3line_motes.png")

	# P11d 31.40s：残格退场、20 片碎纸发射、底部 after 条 #DCDCE0
	anim.step(31.40 - float(anim.state().t))
	await frames(3)
	var end_r := anim._narration_end_box.get_global_rect()
	check("p11d.shards_fired_and_after_bar",
		not anim._p11_portrait_box.visible and not anim._speech_group.visible
		and bool(anim.state().p11_shards_fired) and anim._narration_end_box.visible
		and end_r.position.y >= 580.0 and end_r.end.y <= 710.0,
		{"fired": anim.state().p11_shards_fired, "end_rect": end_r})

	# 自然播满 32.5s：清理干净零泄漏、预载信号总计严格 1 次
	anim.step(32.5 - float(anim.state().t))
	await frames(2)
	check("cleanup.natural_finish_freed", done_flag[0] and not is_instance_valid(anim) and get_child_count() == base_children and prep_count[0] == 1 and XRift4Anim.missed_lines.is_empty())

	map.queue_free()
	await frames(2)


func _test_skip_cleanup_no_leak() -> void:
	var base_children := get_child_count()
	var anim := XRift4Anim.play(self, null, false)
	anim.set_process(false)
	var done_flag := [false]
	anim.finished.connect(func(): done_flag[0] = true)
	anim.step(20.20)
	check("skip_leak.shards_active_mid_p10", bool(anim.state().p10_shards_fired))
	anim.step(0.05, true)
	anim.step(XRift4Anim.SKIP_FADE_SEC + 0.05)
	await frames(2)
	check("skip_leak.freed_cleanly", done_flag[0] and not is_instance_valid(anim) and get_child_count() == base_children)
