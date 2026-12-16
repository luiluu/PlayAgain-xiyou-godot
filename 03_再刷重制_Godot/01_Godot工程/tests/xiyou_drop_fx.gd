extends Node
## T823 稀有掉落特效专项测试（D450／D451／D453；设计稿 v0.2）。
## 覆盖：四档定名与文案纯度（零西游/启封/天启篇/概率数字、4档副标题仅类别）、全品类分档、
## 七印 9 借至臻底材误闪修复、dh 与至臻退场＋一键回退、6 处入口与多件合并、挂机零暂停只出小条、
## 手动 4 档停住待按状态机、音效验证、设置项与导入导出、手机减半粒子。
## 窗口模式加 -- --out=<目录>：依次输出 16:9（1280x720）、20:9（1600x720）、手机竖屏（720x1280）四档＋挂机条截图。

var results := []
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", detail)


func _frames(n := 3) -> void:
	for i in range(n):
		await get_tree().process_frame


func _clean_text(txt: String) -> bool:
	for bad in ["西游", "启封", "天启篇", "%", "1/"]:
		if txt.contains(bad):
			return false
	return true


func _run() -> void:
	XSave.dir_override = "user://test_xiyou_drop_fx"
	XConfig.path_override = XSave.dir().path_join("options.json")
	XConfig._loaded_path = "<unloaded>"
	XDropFx.ENABLED = true
	XDropFx.REPLACE_LEGACY = true
	XDropFx.CLASSIC_ENABLED = true
	XDropFx.TIANQI_ENABLED = true
	XDropFx.force_mobile_particles = false
	XDropFx.test_hold_enabled = false
	XDropFx.reset_runtime()
	XConfig.set_rare_drop_fx_mode(0)

	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _run_screenshots()
		_finish()
		return

	var s := XState.new_game(3, 1, [8, 9, 10])
	XState.current = s

	# 1. 四档名、文案纯度与第 4 档纯净类别副标题（D453）
	check("tier_names_d453", XDropFx.TIER_NAMES == ["", "珍稀", "秘宝", "神话", "绝世"], XDropFx.TIER_NAMES)
	var spirit := {"kind": "armor", "base": XXmas.ARMOR_MOUNT_SPIRIT, "id": XXmas.ARMOR_MOUNT_SPIRIT, "etypeId": 16, "name": "圣冬雪夜灵影", "iconIndex": XXmasGear.ICON_BASE + 35}
	var tree := {"kind": "weapon", "base": XXmas.WEAPON_TREE, "id": XXmas.WEAPON_TREE, "etypeId": 1, "wtypeId": 3, "name": "天灾圣诞树", "iconIndex": XXmasGear.ICON_BASE + 1}
	var elem_king := {"kind": "armor", "base": 8013, "id": 8013, "etypeId": 9, "name": "元素之王的赐福", "iconIndex": XElementalKing.ICON}
	var elk := {"kind": "armor", "base": XXmas.ARMOR_MOUNT_ELK, "id": XXmas.ARMOR_MOUNT_ELK, "etypeId": 16, "name": "圣冬麋鹿", "iconIndex": XXmasGear.ICON_BASE + 32}

	var t4_sub := XDropFx.item_subtitle(4, spirit)
	check("t4_subtitle_category_only", t4_sub == "坐骑" and not t4_sub.contains("神话"), t4_sub)
	check("t4_weapon_category_only", XDropFx.item_subtitle(4, tree) == "武器")
	check("t4_accessory_category_only", XDropFx.item_subtitle(4, elem_king) == "饰品")
	var all_subs_clean := true
	for pair in [[1, elk], [2, tree], [3, elem_king], [4, spirit]]:
		var sub := XDropFx.item_subtitle(int(pair[0]), pair[1])
		if not _clean_text(sub):
			all_subs_clean = false
	check("subtitles_clean_no_forbidden_words", all_subs_clean)
	check("options_desc_clean", _clean_text(str(XSkinOptionsPage.DESC.get(XDropFx.CONFIG_KEY, ""))))

	# 2. 全品类分档验证（圣诞／洪荒／利姆露／元素之王／原版 dh／普通物品 0 档／天启篇双轨）
	check("tier_xmas_elk_1", XDropFx.classify(elk, s) == 1)
	check("tier_xmas_tree_2", XDropFx.classify(tree, s) == 2)
	check("tier_elem_king_3", XDropFx.classify(elem_king, s) == 3)
	check("tier_xmas_spirit_4", XDropFx.classify(spirit, s) == 4)
	var white_horse := XDB.rec("Armors", 4483).duplicate()
	white_horse["kind"] = "armor"; white_horse["base"] = 4483
	check("tier_honghuang_white_horse_4", XDropFx.classify(white_horse, s) == 4, XDropFx.classify(white_horse, s))
	check("tier_rimuru_horn_3", XDropFx.classify(XDB.rec("Items", 494), s) == 3)
	check("tier_common_potion_0", XDropFx.classify(XDB.rec("Items", 7), s) == 0)
	var dh_item := {"id": 99901, "name": "旧金光样本", "meta": {"dh": "183"}}
	check("tier_legacy_dh183_2", XDropFx.classify(dh_item, s) == 2)

	# 天启篇双轨规则表（仅天启篇激活时生效）
	var tq_s := XState.new_game(3, 1, [8, 9, 10])
	tq_s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [1]}
	check("tier_tianqi_yiyuan_1", XDropFx.classify({"id": 3401, "name": "异源"}, tq_s) == 1)
	check("tier_tianqi_poyintie_2", XDropFx.classify({"id": 3411, "name": "破印铁"}, tq_s) == 2)
	check("tier_tianqi_orb_3", XDropFx.classify({"id": 3031, "name": "太初神秘珠"}, tq_s) == 3)
	XState.current = s

	# 3. 七印 9 借至臻底材误闪彻底修复
	var qiyin_borrowed := [
		["armor", 4384], ["weapon", 1889], ["weapon", 1892], ["weapon", 1900],
		["weapon", 1903], ["weapon", 1904], ["weapon", 1905], ["weapon", 1907], ["weapon", 1908],
	]
	var qiyin_all_blocked := true
	var serial_before := XTreasureBatch.serial
	XTreasureBatch.queue.clear()
	for pair in qiyin_borrowed:
		var q_inst := {"kind": pair[0], "base": pair[1], "id": pair[1], "name": "测试祭坛件", "iconIndex": 1, "qiyin": {"kind": "set", "seal": "bai"}}
		if XTreasureBatch.is_prestige(q_inst):
			qiyin_all_blocked = false
		if XDropFx.classify(q_inst, tq_s) != 0:
			qiyin_all_blocked = false
		XTreasureBatch.note_gain(s, pair[0], pair[1], "测试祭坛件", 1, 1, q_inst)
	check("qiyin_9_borrowed_never_prestige_or_double_fx", qiyin_all_blocked and XTreasureBatch.serial == serial_before and XTreasureBatch.queue.is_empty(),
		[qiyin_all_blocked, XTreasureBatch.serial - serial_before, XTreasureBatch.queue.size()])

	# 4. 原版 dh 与至臻全屏闪退场 ＋ 一键回退
	var prestige_w := XDB.rec("Weapons", 1889)
	XDropFx.reset_runtime()
	XTreasureBatch.queue.clear()
	var s0 := XTreasureBatch.serial
	s.gain_gear("weapon", 1889, 1)
	check("prestige_retired_serial_kept_queue_empty", XTreasureBatch.serial == s0 + 1 and XTreasureBatch.queue.is_empty(),
		[XTreasureBatch.serial - s0, XTreasureBatch.queue.size()])

	# 回退测试：REPLACE_LEGACY = false 恢复旧至臻队列与旧 dh 动画
	XDropFx.REPLACE_LEGACY = false
	XTreasureBatch.queue.clear()
	s.gain_gear("weapon", 1889, 1)
	check("prestige_rollback_restores_queue", not XTreasureBatch.queue.is_empty())
	var pop_old := XDropPopup.new()
	var dummy_t := Node2D.new()
	add_child(dummy_t)
	add_child(pop_old)
	pop_old.setup(dummy_t, 64.0, [dh_item])
	var old_dh_cnt := pop_old.get_children().filter(func(c): return c is XDropPopup.DhAnimation).size()
	pop_old.queue_free()
	XDropFx.REPLACE_LEGACY = true
	var pop_new := XDropPopup.new()
	add_child(pop_new)
	pop_new.setup(dummy_t, 64.0, [dh_item])
	var new_dh_cnt := pop_new.get_children().filter(func(c): return c is XDropPopup.DhAnimation).size()
	pop_new.queue_free()
	dummy_t.queue_free()
	check("dh_retired_and_rollback", old_dh_cnt == 1 and new_dh_cnt == 0, [old_dh_cnt, new_dh_cnt])

	# 5. 多件战斗出货合并、解绑旧默认关开关、挂机绝不阻塞且记战报
	XDropFx.reset_runtime()
	XConfig.set_flag("MOG_TrPopUpBattle_Key", false)
	XDropFx.battle_begin()
	XDropFx.on_battle_collapse_drops(s, [{"kind": 3, "id": XXmas.ARMOR_MOUNT_ELK}])
	var fake_logic := {"state": s, "rare_fx_drops": [tree, elem_king]}
	await XDropFx.on_battle_victory(self, fake_logic, {"drops": []}, false)
	check("battle_merged_single_tier3_even_when_old_toggle_off",
		XDropFx.history.size() >= 1 and int(XDropFx.history.back().tier) == 3 and int(XDropFx.history.back().count) == 2,
		XDropFx.history)

	# 挂机模式 + 第 4 档：绝不等按键、只出顶部小条、写入挂机战报
	XDropFx.reset_runtime()
	XDropFx.battle_begin()
	var fake_hu_logic := {"state": s, "rare_fx_drops": [spirit, tree]}
	await XDropFx.on_battle_victory(self, fake_hu_logic, {"drops": []}, true)
	var hu_rec: Dictionary = XDropFx.history.back() if not XDropFx.history.is_empty() else {}
	check("hangup_t4_ticker_only_never_holds_and_logs_report",
		bool(hu_rec.get("hangup", false)) and bool(hu_rec.get("ticker_only", false)) and not bool(hu_rec.get("held", true)) and XDropFx.hangup_report.size() == 1,
		[hu_rec, XDropFx.hangup_report])

	# 6. 批量开箱合并（藏宝图 / 赌场）
	XDropFx.reset_runtime()
	XDropFx.begin_batch("treasure")
	XDropFx.on_state_gear_gain(s, elk)
	XDropFx.on_state_gear_gain(s, tree)
	XDropFx.on_state_gear_gain(s, elem_king)
	check("batch_silent_during_run", XDropFx.history.is_empty())
	XDropFx.end_batch(s)
	check("batch_single_merged_summary", XDropFx.history.size() == 1 and int(XDropFx.history[0].tier) == 3 and int(XDropFx.history[0].count) == 3, XDropFx.history)

	# 7. 商店抑制防误触
	XDropFx.reset_runtime()
	XDropFx.suppress_push()
	XDropFx.on_state_gear_gain(s, tree)
	XDropFx.suppress_pop()
	check("shop_suppress_blocks_fx", XDropFx.history.is_empty())

	# 8. 手动第 4 档停住待按状态机 ＋ 音效播放验证
	XDropFx.reset_runtime()
	XDropFx.test_hold_enabled = true
	var fx := XDropFx.ensure()
	fx._start_presentation(4, spirit, [tree], 0, "craft")
	fx._t = 1.85
	fx._step_audio_cues()
	fx._waiting_input = true
	check("t4_manual_holds_for_input", fx._active and fx._waiting_input)
	var se_names := XDropFx.audio_log.map(func(r): return str(r.se))
	check("t4_audio_cues_played", se_names.has("Wind8") and se_names.has("Ice4") and se_names.has("Saint5") and se_names.has("Bell2"), se_names)
	fx.confirm_dismiss()
	check("t4_dismisses_on_confirm", not fx._active and not fx._waiting_input)
	XDropFx.test_hold_enabled = false

	# 9. 设置项、持久化、导出导入、手机粒子减半
	var opt := XOptionsScene.new()
	add_child(opt)
	await _frames(2)
	var idx := opt.symbols().find(XDropFx.CONFIG_KEY)
	check("options_has_rare_drop_fx", idx >= 0 and opt.status_text(idx) == "完整", [idx, opt.symbols()])
	opt.index = idx
	opt.ok()
	check("options_cycles_to_soft", XConfig.rare_drop_fx_mode() == 1 and opt.status_text(idx) == "柔和去闪")
	opt._side(true)
	check("options_right_to_banner", XConfig.rare_drop_fx_mode() == 2 and opt.status_text(idx) == "仅横幅")
	opt._side(true)
	check("options_right_to_off", XConfig.rare_drop_fx_mode() == 3 and opt.status_text(idx) == "关")
	opt.ok()
	check("options_wraps_to_full", XConfig.rare_drop_fx_mode() == 0 and opt.status_text(idx) == "完整")
	opt.queue_free()

	XConfig.set_rare_drop_fx_mode(1)
	var exported := XConfigTransfer.export_text()
	XConfig.set_rare_drop_fx_mode(0)
	var imp := XConfigTransfer.apply(exported)
	check("config_transfer_roundtrip", bool(imp.ok) and XConfig.rare_drop_fx_mode() == 1, [imp, XConfig.rare_drop_fx_mode()])
	XConfig.set_rare_drop_fx_mode(0)

	var q_orig := XConfig.quality()
	var q_low := q_orig.duplicate()
	q_low["low"] = true
	XConfig.set_quality(q_low)
	check("mobile_low_quality_halves_particles", XDropFx.reduced_particles())
	XConfig.set_quality(q_orig)

	# 清理全局单例状态
	if is_instance_valid(fx):
		fx.debug_clear()
	XDropFx.reset_runtime()
	_finish()


## 16:9（1280x720）、20:9（1600x720）、手机竖屏（720x1280）各档与挂机小条真渲染截图
func _run_screenshots() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var bg := Control.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t1 := TextureRect.new()
	t1.texture = load("res://modes/xiyou/generated/img/battlebacks1/Castle2.png") as Texture2D
	t1.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t1.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t1.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t2 := TextureRect.new()
	t2.texture = load("res://modes/xiyou/generated/img/battlebacks2/Castle2.png") as Texture2D
	t2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_child(t1)
	bg.add_child(t2)
	add_child(bg)

	var fx := XDropFx.ensure()
	var items := {
		1: {"kind": "armor", "base": XXmas.ARMOR_MOUNT_ELK, "id": XXmas.ARMOR_MOUNT_ELK, "etypeId": 16, "name": "圣冬麋鹿", "iconIndex": XXmasGear.ICON_BASE + 32},
		2: {"kind": "weapon", "base": XXmas.WEAPON_TREE, "id": XXmas.WEAPON_TREE, "etypeId": 1, "wtypeId": 3, "name": "天灾圣诞树", "iconIndex": XXmasGear.ICON_BASE + 1},
		3: {"kind": "armor", "base": 8013, "id": 8013, "etypeId": 9, "name": "元素之王的赐福", "iconIndex": XElementalKing.ICON},
		4: {"kind": "armor", "base": XXmas.ARMOR_MOUNT_SPIRIT, "id": XXmas.ARMOR_MOUNT_SPIRIT, "etypeId": 16, "name": "圣冬雪夜灵影", "iconIndex": XXmasGear.ICON_BASE + 35},
	}

	var ratios := [
		["16x9", Vector2i(1280, 720), false],
		["20x9", Vector2i(1600, 720), false],
		["portrait", Vector2i(720, 1280), true],
	]
	var shots := [
		["t1", 1, 0.36, false],
		["t2", 2, 0.78, false],
		["t3", 3, 1.12, false],
		["t4", 4, 2.25, false],
		["hangup", 4, 0.52, true],
	]

	for rinfo in ratios:
		var rname: String = rinfo[0]
		var rsz: Vector2i = rinfo[1]
		XDropFx.force_mobile_particles = bool(rinfo[2])
		get_window().size = rsz
		get_window().content_scale_size = rsz
		await _frames(4)
		for sh in shots:
			var sname: String = sh[0]
			var tier: int = sh[1]
			var ts: float = sh[2]
			var hu: bool = sh[3]
			var extras := [items[2], items[1]] if (tier == 3 and rname == "16x9") else []
			fx.debug_seek(tier, items[tier], ts, extras, hu, 0)
			await _frames(3)
			await RenderingServer.frame_post_draw
			var fname := "%s_%s.png" % [rname, sname]
			var err := get_viewport().get_texture().get_image().save_png(out_dir.path_join(fname))
			check("shot_" + fname, err == OK)

	XDropFx.force_mobile_particles = false
	fx.debug_clear()


func _finish() -> void:
	var players: Array = get_tree().root.find_children("*", "AudioStreamPlayer", true, false)
	players.append_array(XSound._players)
	for sp in players:
		if is_instance_valid(sp):
			(sp as AudioStreamPlayer).stop()
			(sp as AudioStreamPlayer).stream = null
	var passed := 0
	for r in results:
		if r.passed:
			passed += 1
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
