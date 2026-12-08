extends Node
## 【小A·未经审查】四阶利姆露现身漫画播放器专项（T746，卡 4；分镜 v0.3＋大厅 v0.5＋D325 定稿 32.5s 15 格）。
## 覆盖：19 项 REQUIRED_ASSETS 逐项守卫（含 #16 尾帧、#18 微笑像、#19 幕冠）、三层开关矩阵、XTianqi.active 天启篇零泄漏、
## OGG 缺失静音续播不回退、D325 12 处叠字（P7 留白＋跨格零重字）与 devour 台词定稿、显式语义断行、
## Engine.time_scale=1.6 真实秒计时、0.8s 保护期跳过与 missed_lines 阈值、lobby_transform_prepare 18.5s 预载信号与
## 进 P10／早跳防漏闸（幂等仅发一次）、全片 32.5s 状态机与 5 句台词直读 XRift.rift4_line 零硬编码。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var passed := 0
var total := 0


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail))


func _ready() -> void:
	_run.call_deferred()


func _make_dummy_tex(w: int, h: int, col: Color) -> Texture2D:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(col)
	return ImageTexture.create_from_image(img)


func _build_memory_assets() -> Dictionary:
	return {
		XRift4Anim.TEX_R1_1: _make_dummy_tex(880, 644, Color("341956")),
		XRift4Anim.TEX_R1_2: _make_dummy_tex(880, 644, Color("5a2d9c")),
		XRift4Anim.TEX_R1_3: _make_dummy_tex(1024, 256, Color("462078")),
		XRift4Anim.TEX_R1_4: _make_dummy_tex(1024, 256, Color("1a0d2e")),
		XRift4Anim.TEX_R2_MOB: _make_dummy_tex(1024, 1024, Color("2e1b4d")),
		XRift4Anim.TEX_R3_FLAME: _make_dummy_tex(960, 270, Color("101c28")),
		XRift4Anim.TEX_R4_CAGE: _make_dummy_tex(960, 360, Color("122234")),
		XRift4Anim.TEX_R7_P8A: _make_dummy_tex(920, 452, Color("162638")),
		XRift4Anim.TEX_R8_P8B: _make_dummy_tex(920, 446, Color("221c3c")),
		XRift4Anim.TEX_R5A_P9: _make_dummy_tex(1024, 512, Color("1c2434")),
		XRift4Anim.TEX_R5B_1: _make_dummy_tex(1024, 512, Color("1f293c")),
		XRift4Anim.TEX_R5B_2: _make_dummy_tex(1024, 512, Color("223048")),
		XRift4Anim.TEX_R5B_3: _make_dummy_tex(1024, 512, Color("182840")),
		XRift4Anim.TEX_R9_P9A: _make_dummy_tex(900, 450, Color("151d32")),
		XRift4Anim.TEX_R10_P9B: _make_dummy_tex(960, 424, Color("101528")),
		XRift4Anim.TEX_MID_END: _make_dummy_tex(1280, 720, Color("0d1220")),
		XRift4Anim.TEX_R6_SETTLE: _make_dummy_tex(880, 880, Color(0.2, 0.4, 0.5, 0.85)),
		XRift4Anim.TEX_R5C_PORTRAIT: _make_dummy_tex(640, 586, Color("1e283a")),
		XRift4Anim.TEX_R2B_LURK: _make_dummy_tex(768, 768, Color(0.32, 0.16, 0.48, 0.90)),
	}


func _install_memory_fixtures(bank: Dictionary) -> void:
	# 模拟全部 19 项视觉资产就绪、可选 OGG 音轨缺失（静音续播）
	XRift4Anim._asset_exists_override = func(p: String) -> bool: return bank.has(p)
	XRift4Anim._asset_load_override = func(p: String): return bank.get(p, null)


func _run() -> void:
	TestEnv.isolate("xiyou_rift4_anim_player", false)
	XTestMode.set_enabled(false)
	check("env.test_mode_off", not XTestMode.enabled())
	var old_enabled := XRift4Anim.ENABLED
	var old_s2 := XRift.STAGE2
	var old_s3 := XRift.STAGE3
	var old_s4 := XRift.STAGE4
	var old_r4_anim := XRift.RIFT4_ANIM
	var old_ts := Engine.time_scale
	var old_state := XState.current
	XRift4Anim.ENABLED = true
	XRift.STAGE2 = true
	XRift.STAGE3 = true
	XRift.STAGE4 = true
	XRift.RIFT4_ANIM = true
	XRift4Anim._asset_exists_override = Callable()
	XRift4Anim._asset_load_override = Callable()

	var bank := _build_memory_assets()
	_test_available_guard_and_tianqi(bank)
	_test_source_d325_and_rift3_untouched()
	_install_memory_fixtures(bank)
	await _test_ogg_missing_silent_play()
	await _test_time_scale_real_seconds()
	await _test_skip_guard_missed_and_prepare_gates()
	await _test_full_play_and_cues()

	XRift4Anim._asset_exists_override = Callable()
	XRift4Anim._asset_load_override = Callable()
	XRift4Anim.missed_lines.clear()
	XRift4Anim.ENABLED = old_enabled
	XRift.STAGE2 = old_s2
	XRift.STAGE3 = old_s3
	XRift.STAGE4 = old_s4
	XRift.RIFT4_ANIM = old_r4_anim
	Engine.time_scale = old_ts
	XState.current = old_state
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _test_available_guard_and_tianqi(bank: Dictionary) -> void:
	var xy := XState.new_game_blank()
	XState.current = xy

	# 1) 缺全件隔离夹具（不依赖仓内尚未入资产，卡 5 加齐 19 图后依然成立）＋真实文件一致性检查
	XRift4Anim._asset_exists_override = func(_p: String) -> bool: return false
	XRift4Anim._asset_load_override = func(_p: String): return null
	check("avail.missing_all_assets_false", not XRift4Anim.available())
	check("avail.play_null_without_assets", XRift4Anim.play(self) == null)
	XRift4Anim._asset_exists_override = Callable()
	XRift4Anim._asset_load_override = Callable()
	var real_all_present := true
	for p in XRift4Anim.REQUIRED_ASSETS:
		if not ResourceLoader.exists(p):
			real_all_present = false
			break
	check("avail.matches_real_assets", XRift4Anim.available() == real_all_present, {"avail": XRift4Anim.available(), "real_all": real_all_present})
	if not real_all_present:
		check("avail.play_null_when_real_missing", XRift4Anim.play(self) == null)

	# 2) 精确 19 项 REQUIRED_ASSETS（含 #16 尾帧、#18 微笑像、#19 幕冠，不含可选 OGG）
	check("avail.required_count_19", XRift4Anim.REQUIRED_ASSETS.size() == 19, XRift4Anim.REQUIRED_ASSETS.size())
	check("avail.has_16_18_19_no_ogg",
		XRift4Anim.REQUIRED_ASSETS[15] == XRift4Anim.TEX_MID_END
		and XRift4Anim.REQUIRED_ASSETS[17] == XRift4Anim.TEX_R5C_PORTRAIT
		and XRift4Anim.REQUIRED_ASSETS[18] == XRift4Anim.TEX_R2B_LURK
		and not XRift4Anim.REQUIRED_ASSETS.has(XRift4Anim.AUDIO_SFX))

	# 3) 全部 19 项就绪（无 OGG）→ available() 为 true
	_install_memory_fixtures(bank)
	check("avail.all_19_ready_true", XRift4Anim.available())

	# 4) 逐个模拟缺失 19 项中的任一项 → 必须返回 false
	for i in XRift4Anim.REQUIRED_ASSETS.size():
		var missing := XRift4Anim.REQUIRED_ASSETS[i]
		XRift4Anim._asset_exists_override = func(p: String) -> bool: return bank.has(p) and p != missing
		check("avail.missing_one_%d" % i, not XRift4Anim.available(), missing)

	# 5) 三层开关矩阵逐项关闭 → 全部返回 false
	_install_memory_fixtures(bank)
	XRift4Anim.ENABLED = false
	check("avail.switch_enabled_off", not XRift4Anim.available())
	XRift4Anim.ENABLED = true
	XRift.STAGE2 = false
	check("avail.switch_stage2_off", not XRift4Anim.available())
	XRift.STAGE2 = true
	XRift.STAGE3 = false
	check("avail.switch_stage3_off", not XRift4Anim.available())
	XRift.STAGE3 = true
	XRift.STAGE4 = false
	check("avail.switch_stage4_off", not XRift4Anim.available())
	XRift.STAGE4 = true
	XRift.RIFT4_ANIM = false
	check("avail.switch_rift4_anim_off", not XRift4Anim.available())
	XRift.RIFT4_ANIM = true

	# 6) XTianqi.active 天启篇零泄漏：资产全齐＋开关全开，甚至 allow_placeholder=true 均严格拦截
	var tq := XState.new_game_blank()
	tq.flags["tianqi"] = {"rules": 1}
	XState.current = tq
	check("tianqi.available_false", not XRift4Anim.available())
	check("tianqi.play_blocked", XRift4Anim.play(self, null, false) == null)
	check("tianqi.play_placeholder_blocked", XRift4Anim.play(self, null, true) == null)
	XState.current = xy


func _test_source_d325_and_rift3_untouched() -> void:
	var src := FileAccess.get_file_as_string("res://modes/xiyou/ui/rift4_anim.gd")
	check("src.readable", src.length() > 200)
	# 5 句台词正文直读 XRift.rift4_line，源码零硬编码
	var snippets := [
		"有魔素正往这边涌",
		"这边可比我家热闹多了",
		"顺手收进了胃袋",
		"我先在兑换大厅落脚",
		"好像又多了一位新伙伴",
	]
	for i in snippets.size():
		check("src.no_hardcoded_line_%d" % i, not src.contains(snippets[i]), snippets[i])
	# 禁止直调 set_input_as_handled（必须走 XKeyMap.handled）
	check("src.uses_xkeymap_handled", src.contains("XKeyMap.handled(self)") and not src.contains("set_input_as_handled"))
	# 零改 rift3_anim.gd 独立校验
	check("src.rift3_duration_untouched", is_equal_approx(XRift3Anim.TOTAL_DURATION, 30.5) and is_equal_approx(XRift4Anim.TOTAL_DURATION, 32.5))

	# D325：rift.gd devour 句定稿为「刚才的化形怪……」（不含旧「那只」）
	var devour_raw := XRift.rift4_line("devour")
	check("d325.devour_updated_in_rift_gd",
		devour_raw.contains("刚才的化形怪我已经顺手收进了胃袋。这片漩涡的魔素还在翻涌，放着不管可不行。")
		and not devour_raw.contains("刚才那只化形怪"),
		devour_raw)

	# D325：12 处叠字逐字核对（11 拟声＋1 唯一意境字「吞」，P7 留白，跨格零重字）
	var sfx_count := 0
	var devour_texts: Array[String] = []
	var texts: Array[String] = []
	var has_p7 := false
	for cue in XRift4Anim.SFX_CUES:
		texts.append(str(cue.text))
		if str(cue.panel) == "P7":
			has_p7 = true
		if str(cue.kind) == "sfx":
			sfx_count += 1
		elif str(cue.kind) == "devour":
			devour_texts.append(str(cue.text))
	check("d325.sfx_11_plus_devour_1_p7_blank", sfx_count == 11 and devour_texts == ["吞"] and not has_p7, {"sfx": sfx_count, "devour": devour_texts, "p7": has_p7})
	check("d325.sfx_exact_texts", texts == ["嗡——", "滋啦！", "崩！", "吼——！", "唰！", "呼——！", "嗤！", "嘎吱！", "隆隆——！", "轰——！", "咻！", "吞"], texts)
	# 跨格汉字去重核验（14 个独立汉字跨格零重复；单格叠词如「隆隆——！」按本格去重后核对）
	var seen_chars := {}
	var dup_chars: Array[String] = []
	for t in texts:
		var cue_chars := {}
		for ci in t.length():
			var ch := t.substr(ci, 1)
			if ch == "—" or ch == "！":
				continue
			cue_chars[ch] = true
		for ch in cue_chars.keys():
			if seen_chars.has(ch):
				dup_chars.append(ch)
			else:
				seen_chars[ch] = true
	check("d325.sfx_zero_duplicate_kanji", dup_chars.is_empty() and seen_chars.size() == 14, {"dups": dup_chars, "unique": seen_chars.size()})

	# D325：显式语义断行无损核对（2 / 2 / 3 行）
	var f_sense := XRift4Anim.format_bubble_text("sense", str(XRift4Anim.parse_rift_line("sense").text))
	var f_devour := XRift4Anim.format_bubble_text("devour", str(XRift4Anim.parse_rift_line("devour").text))
	var f_stay := XRift4Anim.format_bubble_text("stay", str(XRift4Anim.parse_rift_line("stay").text))
	check("d325.explicit_breaks_counts",
		f_sense.split("\n").size() == 2
		and f_devour.split("\n").size() == 2
		and f_stay.split("\n").size() == 3
		and f_sense.replace("\n", "") == str(XRift4Anim.parse_rift_line("sense").text)
		and f_devour.replace("\n", "") == str(XRift4Anim.parse_rift_line("devour").text)
		and f_stay.replace("\n", "") == str(XRift4Anim.parse_rift_line("stay").text),
		{"sense": f_sense, "devour": f_devour, "stay": f_stay})


func _test_ogg_missing_silent_play() -> void:
	# 1) AUDIO_SFX 缺失：available() 仍为真，play() 静音续播不回退、不报错
	var anim := XRift4Anim.play(self, null, false)
	check("ogg.missing_still_plays_silently", anim != null and not bool(anim.state().placeholder_mode) and bool(anim.state().mid_assets_ready) and not bool(anim.state().audio_loaded), anim.state() if anim != null else null)
	if anim != null:
		anim.set_process(false)
		anim.step(5.0)
		check("ogg.missing_steps_cleanly", not bool(anim.state().done) and str(anim.state().active_panel) == "P3")
		anim.queue_free()
		await get_tree().process_frame

	# 2) P3-2：坏 OGG 与坏 .import/.oggvorbisstr 缓存均静默返 null、零 Godot 报错；正常 OGG 照常加载
	check("ogg.safe_missing_null", XRift4Anim._load_optional_audio_safe("user://nonexistent_rift4_sfx.ogg") == null)
	var bad_raw_path := "user://t746_bad_raw.ogg"
	var fw := FileAccess.open(bad_raw_path, FileAccess.WRITE)
	fw.store_buffer("NOT_AN_OGG_FILE_CORRUPTED_BYTES_0123456789".to_utf8_buffer())
	fw.close()
	check("ogg.safe_corrupt_raw_null", XRift4Anim._load_optional_audio_safe(bad_raw_path) == null)

	var bad_cache_path := "user://t746_bad_cache.oggvorbisstr"
	var fc := FileAccess.open(bad_cache_path, FileAccess.WRITE)
	fc.store_buffer("BAD_RSRC_CORRUPTED_IMPORT_CACHE_DATA".to_utf8_buffer())
	fc.close()
	var bad_imp_ogg := "user://t746_bad_imported.ogg"
	var fi := FileAccess.open(bad_imp_ogg + ".import", FileAccess.WRITE)
	fi.store_string("[remap]\n\nimporter=\"oggvorbisstr\"\ntype=\"AudioStreamOggVorbis\"\npath=\"%s\"\n" % bad_cache_path)
	fi.close()
	check("ogg.safe_corrupt_import_cache_null", XRift4Anim._load_optional_audio_safe(bad_imp_ogg) == null)

	var trunc_cache_path := "user://t746_trunc_cache.oggvorbisstr"
	var ft := FileAccess.open(trunc_cache_path, FileAccess.WRITE)
	var fake_head := "RSRC".to_ascii_buffer()
	fake_head.resize(96)
	ft.store_buffer(fake_head)
	ft.close()
	var trunc_imp_ogg := "user://t746_trunc_imported.ogg"
	var fti := FileAccess.open(trunc_imp_ogg + ".import", FileAccess.WRITE)
	fti.store_string("[remap]\n\nimporter=\"oggvorbisstr\"\ntype=\"AudioStreamOggVorbis\"\npath=\"%s\"\n" % trunc_cache_path)
	fti.close()
	check("ogg.safe_truncated_rsrc_null", XRift4Anim._load_optional_audio_safe(trunc_imp_ogg) == null)

	if ResourceLoader.exists("res://content/rift3/rift3_comic_sfx.ogg"):
		var ok_audio := XRift4Anim._load_optional_audio_safe("res://content/rift3/rift3_comic_sfx.ogg")
		check("ogg.safe_valid_rift3_loaded", ok_audio != null and ok_audio is AudioStream, ok_audio)

	# T754 卡 5（回应 T746 R1 观察 #2）：正式 rift4_comic_sfx.ogg 安全加载与播放器 audio_loaded 正向断言
	if ResourceLoader.exists(XRift4Anim.AUDIO_SFX):
		var r4_audio := XRift4Anim._load_optional_audio_safe(XRift4Anim.AUDIO_SFX)
		check("ogg.safe_valid_rift4_loaded", r4_audio != null and r4_audio is AudioStreamOggVorbis, r4_audio)
		var saved_ex := XRift4Anim._asset_exists_override
		var saved_ld := XRift4Anim._asset_load_override
		XRift4Anim._asset_exists_override = Callable()
		XRift4Anim._asset_load_override = Callable()
		var real_anim := XRift4Anim.play(self, null, false)
		check("ogg.real_rift4_audio_loaded_true", real_anim != null and not bool(real_anim.state().placeholder_mode)
			and bool(real_anim.state().mid_assets_ready) and bool(real_anim.state().audio_loaded),
			real_anim.state() if real_anim != null else null)
		if real_anim != null:
			real_anim.set_process(false)
			real_anim.queue_free()
			await get_tree().process_frame
		XRift4Anim._asset_exists_override = saved_ex
		XRift4Anim._asset_load_override = saved_ld

	DirAccess.remove_absolute(ProjectSettings.globalize_path(bad_raw_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bad_cache_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(bad_imp_ogg + ".import"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(trunc_cache_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(trunc_imp_ogg + ".import"))


func _test_time_scale_real_seconds() -> void:
	var img := Image.create(64, 36, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.2, 0.25, 1.0))
	var tex := ImageTexture.create_from_image(img)
	var anim := XRift4Anim.play(self, tex, false)
	check("ts.created", anim != null)
	if anim == null:
		return
	check("ts.layer_88", anim.layer == 88 and anim is CanvasLayer, anim.layer)
	check("ts.viewport_tex_bound", anim._p1_tex_rect.texture == tex)

	anim.set_process(false)
	Engine.time_scale = 1.6
	anim._process(0.16)
	check("ts.process_real_sec", absf(float(anim.state().t) - 0.10) < 0.001, anim.state().t)
	check("ts.video_speed_scale", absf(anim._video_player.speed_scale - (1.0 / 1.6)) < 0.001, anim._video_player.speed_scale)

	for _i in range(10):
		anim._process(0.08)
	check("ts.process_accum_real_sec", absf(float(anim.state().t) - 0.60) < 0.002, anim.state().t)

	await get_tree().process_frame
	var t_before := float(anim.state().t)
	var raw_delta_sum := 0.0
	anim.set_process(true)
	for _i in range(6):
		raw_delta_sum += get_process_delta_time()
		await get_tree().process_frame
	anim.set_process(false)
	var anim_delta := float(anim.state().t) - t_before
	check("ts.live_frame_not_accelerated", raw_delta_sum > 0.0 and absf(anim_delta - raw_delta_sum / 1.6) < 0.001, {"anim_delta": anim_delta, "expected": raw_delta_sum / 1.6})

	Engine.time_scale = 1.0
	anim.queue_free()
	await get_tree().process_frame


func _make_key_event(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = true
	ev.echo = false
	return ev


func _run_skip_case(skip_at: float) -> Dictionary:
	var anim := XRift4Anim.play(self, null, false)
	anim.set_process(false)
	var done_flag := [false]
	var prep_hits: Array[Dictionary] = []
	anim.finished.connect(func(): done_flag[0] = true)
	anim.lobby_transform_prepare.connect(func():
		prep_hits.append({"t": anim._t, "fade": anim._fade, "mid_vis": anim._mid_layer.visible, "p10_vis": anim._p10_layer.visible})
	)
	anim.step(skip_at, true)
	var mid_state := anim.state()
	var finished_immediately: bool = done_flag[0]
	anim.step(XRift4Anim.SKIP_FADE_SEC * 0.5)
	var half_done: bool = done_flag[0]
	anim.step(XRift4Anim.SKIP_FADE_SEC)
	var end_done: bool = done_flag[0]
	var end_fade := float(anim.state().fade)
	var prep_count := int(anim.state().prepare_emit_count)
	var missed := XRift4Anim.missed_lines.duplicate()
	await get_tree().process_frame
	return {
		"mid_skipping": bool(mid_state.skipping),
		"skip_time": float(mid_state.skip_time),
		"finished_immediately": finished_immediately,
		"half_done": half_done,
		"end_done": end_done,
		"end_fade": end_fade,
		"prep_count": prep_count,
		"prep_hits": prep_hits,
		"missed": missed,
	}


func _test_skip_guard_missed_and_prepare_gates() -> void:
	# 1) <0.8s 保护期忽略跳过且不延迟触发；>=0.8s 真实 _input 触发跳过
	var guard := XRift4Anim.play(self, null, false)
	guard.set_process(false)
	guard.step(0.3, true)
	check("guard.ignore_0_3s", not guard.state().skipping and XRift4Anim.missed_lines.is_empty())
	guard._input(_make_key_event(KEY_SPACE))
	guard.step(0.49, true)
	check("guard.ignore_0_79s", not guard.state().skipping and not guard._pressed)
	guard.step(0.10, false)
	check("guard.no_delayed_skip", not guard.state().skipping and XRift4Anim.missed_lines.is_empty())
	guard._input(_make_key_event(KEY_SPACE))
	check("guard.input_accepted_after_0_8s", guard._pressed)
	guard.step(0.01, guard._pressed)
	guard._pressed = false
	check("guard.skip_started_after_0_8s", guard.state().skipping and XRift4Anim.missed_lines.size() == 5, XRift4Anim.missed_lines)
	guard.step(XRift4Anim.SKIP_FADE_SEC)
	await get_tree().process_frame

	# 2) 分镜 v0.3 / v0.5 / D325 代表跳过点 + 预载防漏闸（早跳黑幕满时补发、晚跳仅发一次不重发）
	var c1 := await _run_skip_case(1.0)
	check("skip.1_0s_missed_5_and_prep_once",
		c1.mid_skipping and not c1.finished_immediately and not c1.half_done and c1.end_done
		and c1.missed == ["whisper", "sense", "devour", "stay", "after"]
		and c1.prep_count == 1 and c1.prep_hits.size() == 1 and float(c1.prep_hits[0].fade) >= 0.999,
		c1)

	var c15 := await _run_skip_case(15.0)
	check("skip.15_0s_missed_4_and_prep_once",
		c15.end_done and c15.missed == ["sense", "devour", "stay", "after"]
		and c15.prep_count == 1 and float(c15.prep_hits[0].fade) >= 0.999,
		c15)

	var c18 := await _run_skip_case(18.0)
	check("skip.18_0s_early_skip_prep_gate",
		c18.end_done and c18.missed == ["sense", "devour", "stay", "after"]
		and c18.prep_count == 1 and float(c18.prep_hits[0].fade) >= 0.999,
		c18)

	# 18.5s：先到 18.55s 触发正常预载，再跳过 → 预载计数仍严格为 1（绝不重发）
	var anim185 := XRift4Anim.play(self, null, false)
	anim185.set_process(false)
	var prep185 := [0]
	anim185.lobby_transform_prepare.connect(func(): prep185[0] += 1)
	anim185.step(18.55, false)
	check("skip.18_55s_prep_already_fired", prep185[0] == 1 and bool(anim185.state().prepare_emitted))
	anim185.step(0.05, true)
	anim185.step(XRift4Anim.SKIP_FADE_SEC + 0.05)
	check("skip.18_55s_no_duplicate_prep", prep185[0] == 1 and XRift4Anim.missed_lines == ["sense", "devour", "stay", "after"], [prep185[0], XRift4Anim.missed_lines])
	await get_tree().process_frame

	var c28 := await _run_skip_case(28.0)
	check("skip.28_0s_missed_2_prep_once",
		c28.end_done and c28.missed == ["stay", "after"] and c28.prep_count == 1,
		c28)

	# 3) 临界阈值校验（D325 32.5s：whisper 2.20s，after 32.20s）
	var c219 := await _run_skip_case(2.19)
	check("skip.2_19s_whisper_missed", c219.missed == ["whisper", "sense", "devour", "stay", "after"], c219)
	var c220 := await _run_skip_case(2.20)
	check("skip.2_20s_whisper_seen", c220.missed == ["sense", "devour", "stay", "after"], c220)
	var c3219 := await _run_skip_case(32.19)
	check("skip.32_19s_only_after", c3219.missed == ["after"], c3219)
	var c3220 := await _run_skip_case(32.20)
	check("skip.32_20s_all_seen", c3220.missed.is_empty(), c3220)

	# 4) 进 P10 前防漏闸：从 t=10.0s 直接大步跳至 t=19.6s → 必在隐藏 _mid_layer 与显露 _p10_layer 之前同步补发一次
	var jump_anim := XRift4Anim.play(self, null, false)
	jump_anim.set_process(false)
	var jump_snap := {}
	var jump_count := [0]
	jump_anim.lobby_transform_prepare.connect(func():
		jump_count[0] += 1
		jump_snap["mid_vis"] = jump_anim._mid_layer.visible
		jump_snap["p10_vis"] = jump_anim._p10_layer.visible
	)
	jump_anim.step(10.0)
	check("prep_gate.not_emitted_at_10s", jump_count[0] == 0 and jump_anim._mid_layer.visible)
	jump_anim.step(9.6)  # 直接跨进 Phase.P10 (19.6s)
	check("prep_gate.fired_before_p10_reveal",
		jump_count[0] == 1 and bool(jump_snap.get("mid_vis", false)) and not bool(jump_snap.get("p10_vis", true))
		and jump_anim.state().phase == XRift4Anim.Phase.P10,
		{"count": jump_count[0], "snap": jump_snap, "phase": jump_anim.state().phase_name})
	jump_anim.queue_free()
	await get_tree().process_frame


func _test_full_play_and_cues() -> void:
	XRift4Anim.missed_lines = ["whisper"]
	var anim := XRift4Anim.play(self, null, false)
	check("full.clears_prev_missed", XRift4Anim.missed_lines.is_empty())
	anim.set_process(false)
	var done_flag := [false]
	var prep_count := [0]
	anim.finished.connect(func(): done_flag[0] = true)
	anim.lobby_transform_prepare.connect(func(): prep_count[0] += 1)

	var expected_whisper := XRift4Anim.parse_rift_line("whisper")
	var expected_sense := XRift4Anim.parse_rift_line("sense")
	var expected_devour := XRift4Anim.parse_rift_line("devour")
	var expected_stay := XRift4Anim.parse_rift_line("stay")
	var expected_after := XRift4Anim.parse_rift_line("after")
	check("parse.whisper_clean", expected_whisper.speaker == "??????" and not str(expected_whisper.text).contains("??????"))
	check("parse.sense_speaker_dynamic", expected_sense.speaker == XTextFix.actor_name(166, "利姆露") and not str(expected_sense.text).contains("\\n<"), expected_sense)
	check("parse.after_clean", expected_after.speaker == "" and not str(expected_after.text).contains("\\c["), expected_after)

	# P1
	anim.step(0.2)
	check("phase.p1_before_whisper", anim.state().phase == XRift4Anim.Phase.P1 and not anim._narration_p1_box.visible)
	anim.step(0.8)  # t = 1.0s
	check("cue.whisper_shown", anim._narration_p1_box.visible and anim._narration_p1_label.text == expected_whisper.text and anim._narration_p1_label.visible_ratio == 1.0)

	# 逐格采样全部 12 处叠字＋P7 留白＋P9 末 0.3s 静音收隐＋18.5s 预载信号
	var sfx_probes := [
		[3.2,   XRift4Anim.Phase.MID, "P2",  "p2_hum"],
		[5.0,   XRift4Anim.Phase.MID, "P3",  "p3_sizzle"],
		[6.6,   XRift4Anim.Phase.MID, "P4",  "p4_shatter"],
		[8.2,   XRift4Anim.Phase.MID, "P5",  "p5_roar"],
		[9.6,   XRift4Anim.Phase.MID, "P6",  "p6_whoosh"],
		[10.5,  XRift4Anim.Phase.MID, "P7",  ""],            # P7 留白无字
		[11.5,  XRift4Anim.Phase.MID, "P8",  "p8_blaze"],
		[12.7,  XRift4Anim.Phase.MID, "P8a", "p8a_corrode"],
		[13.9,  XRift4Anim.Phase.MID, "P8b", "p8b_crunch"],
		[15.8,  XRift4Anim.Phase.MID, "P9",  "p9_rumble"],
		[16.85, XRift4Anim.Phase.MID, "P9",  ""],            # P9 末 0.3s 静音蓄力，隆隆——！已提前收隐
		[17.6,  XRift4Anim.Phase.MID, "P9a", "p9a_boom"],
		[18.4,  XRift4Anim.Phase.MID, "P9b", "p9b_zip"],
		[18.8,  XRift4Anim.Phase.MID, "P9b", "p9b_zip"],
		[19.7,  XRift4Anim.Phase.P10, "P10", "p10_devour"],
	]
	for probe in sfx_probes:
		var target_t := float(probe[0])
		anim.step(target_t - float(anim.state().t))
		var st := anim.state()
		var expected_sfx := str(probe[3])
		var sfx_ok := (st.active_sfx_ids as Array).is_empty() if expected_sfx == "" else (st.active_sfx_ids as Array).has(expected_sfx)
		check("sfx.%s_at_%.2f" % [expected_sfx if expected_sfx != "" else str(probe[2]), target_t],
			int(st.phase) == int(probe[1]) and str(st.active_panel) == str(probe[2]) and sfx_ok, st)
		if is_equal_approx(target_t, 18.4):
			check("prep.not_before_18_5", prep_count[0] == 0 and not bool(st.prepare_emitted))
		elif is_equal_approx(target_t, 18.8):
			check("prep.fired_after_18_5", prep_count[0] == 1 and bool(st.prepare_emitted))

	# P10 末段（20.5s）：唯一意境字「吞」0.5s 后已吸入散尽
	anim.step(20.5 - float(anim.state().t))
	check("sfx.p10_devour_gone", not (anim.state().active_sfx_ids as Array).has("p10_devour") and anim.state().phase == XRift4Anim.Phase.P10)

	# P11a (22.6s)：sense，26px 显式 2 行
	anim.step(22.6 - float(anim.state().t))
	check("cue.sense_shown",
		anim.state().phase == XRift4Anim.Phase.P11 and anim._p11_portrait_box.visible
		and anim.state().nameplate_visible and anim._speech_bubble_box.visible
		and anim._speech_speaker_label.text == expected_sense.speaker
		and anim._speech_text_label.text.replace("\n", "") == expected_sense.text
		and anim._speech_text_label.text.split("\n").size() == 2,
		anim.state())

	# P11a→P11b 句间空隙 (24.3s)：名签常驻不闪
	anim.step(24.3 - float(anim.state().t))
	check("cue.p11_nameplate_persists_in_gap", anim.state().nameplate_visible and not anim._speech_bubble_box.visible)

	# P11b (25.6s)：D325 devour 句，显式 2 行
	anim.step(25.6 - float(anim.state().t))
	check("cue.devour_shown",
		anim.state().nameplate_visible and anim._speech_bubble_box.visible
		and anim._speech_text_label.text.replace("\n", "") == expected_devour.text
		and anim._speech_text_label.text.split("\n").size() == 2
		and anim.state().active_panel == "P11b",
		anim.state())

	# P11c (28.5s)：stay 句，显式 3 行
	anim.step(28.5 - float(anim.state().t))
	check("cue.stay_shown",
		anim.state().nameplate_visible and anim._speech_bubble_box.visible
		and anim._speech_text_label.text.replace("\n", "") == expected_stay.text
		and anim._speech_text_label.text.split("\n").size() == 3
		and anim.state().active_panel == "P11c",
		anim.state())

	# P11d (31.5s)：after 句，#DCDCE0 浅银白字
	anim.step(31.5 - float(anim.state().t))
	var after_color: Color = anim._narration_end_label.get_theme_color("font_color")
	check("cue.after_shown_and_color",
		not anim._p11_portrait_box.visible and not anim.state().nameplate_visible
		and anim._narration_end_box.visible and anim._narration_end_label.text == expected_after.text
		and after_color.is_equal_approx(Color("dcdce0")) and anim.state().active_panel == "P11d",
		{"color": after_color.to_html(false), "state": anim.state()})

	# 自然播满 32.5s：finished、missed_lines 为空、prepare 仅发过一次
	anim.step(32.5 - float(anim.state().t))
	check("full.done_at_32_5s", done_flag[0] and anim.state().done and not anim.state().skipped and XRift4Anim.missed_lines.is_empty() and prep_count[0] == 1, [anim.state(), prep_count[0]])
	await get_tree().process_frame
