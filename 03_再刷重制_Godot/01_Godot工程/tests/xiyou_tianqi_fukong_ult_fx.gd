extends Node
## T656 芙空与咩咩子大招全屏演出（XTianqiFukongUltFx）专项测试与实机截图（含 R1 返修项）：
## 1) 4 张可替换封面资源位与 16 张 4 段战斗特效图存在且均为 1280×720（验收 7、8、9）；
## 2) 西游存档隔离：不挂载特效节点与封面节点，ult_action 恒 false，西游档零改动（验收 3）；
## 3) R1 P2-1 双节点拆层：
##    - 特效节点（_fukong_ult）在背景／领域／压暗层之后、field 之前；
##    - 封面节点（_fukong_ult_cover）在 screen_fx 之后、record 与 ui 之前；
##    - 两节点均入 _cam_base 跟镜头震动；绝不用 visible=false 藏 field；
##    - 封面停拍期间覆盖角色／敌人／名牌／血条，同时保持队伍栏／行动条／自动变速按钮／伤害统计在封面之上，退场后全数复原；
## 4) R1 特效目标对齐：单体跟目标中心、全体跟敌群中心，换一种敌群站位（troop 4 单首领）特效位置随实际目标中心平移并实拍证明；
## 5) R1 P3-1 变速倍率复用 XSkin4A.battle_speed_mult()；
## 6) R1 P3-3 隔离本机 options.json（XConfig.path_override）；
## 7) 四招端到端 XBattleScene._play 实播、普通技能不触发、回退开关 ENABLED 与 force_auto 保护；
## 8) T666「显示技能动画」（CombatSkillAnimation，默认关）开关：关时不播全屏演出、技能照常结算；开时照旧触发播放；
## 9) 当环境变量 T656_SHOT_DIR 非空且非 headless 时，重拍 4 招封面／特效／结束后（12 张）＋换敌群站位（1 张）共 13 张实机截图。

const SK_RED := XTianqiFukongUltFx.SK_RED_COMET          # 11511 奥义·赤红彗星
const SK_FIN := XTianqiFukongUltFx.SK_COMET_FINALE       # 11523 奥义·彗星终焉
const SK_RUI := XTianqiFukongUltFx.SK_RUINER_DIVE        # 11534 破棘灭尽旋·天
const SK_KNG := XTianqiFukongUltFx.SK_KING_DIVE          # 11543 破棘灭尽旋·极

const TEST_CFG_PATH := "user://test_xiyou_tianqi_fukong_ult_fx_options.json"

var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _new_tianqi_state() -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	s.party.clear()
	s.battle_slots.clear()
	for id in [XTianqiFukong.ACTOR_FUKONG, XTianqiFukong.ACTOR_MIEMIEZI]:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	var fk := s.actor(XTianqiFukong.ACTOR_FUKONG)
	fk.change_level(65)
	fk.refresh_passive()
	fk.recover_all()
	var mm := s.actor(XTianqiFukong.ACTOR_MIEMIEZI)
	mm.change_level(65)
	mm.refresh_passive()
	mm.recover_all()
	return s


func _new_xiyou_state() -> XState:
	var s := XState.new_game(0, 1, [])
	XState.current = s
	return s


func _run() -> void:
	seed(20261202)
	XEnemy.force_roll = 100.0
	XMessageBox.auto = true

	# R1 P3-3：设置 XConfig.path_override，绝不读写本机真实 options.json
	var prev_cfg_path := XConfig.path_override
	XConfig.path_override = TEST_CFG_PATH
	DirAccess.remove_absolute(TEST_CFG_PATH)
	XConfig.ensure_loaded()
	check("config.path_overridden", XConfig.path() == TEST_CFG_PATH, XConfig.path())
	check("config.skill_anim_default_off", not XConfig.flag("CombatSkillAnimation"), XConfig.flag("CombatSkillAnimation"))
	XConfig.set_flag("CombatDamageRecordKey", true)  # 顺便构造 record 节点以核验 cover 在 record 之前

	var prev_force_auto := XBattleScene.force_auto
	var prev_auto_default := XBattleScene.AUTO_DEFAULT
	var prev_force_in_auto := XTianqiFukongUltFx.FORCE_IN_AUTO
	var prev_unlock := XTianqiPlaceholders.unlock_override.duplicate()
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	XBattleScene.force_auto = false
	XBattleScene.AUTO_DEFAULT = false
	XTianqiFukongUltFx.FORCE_IN_AUTO = false

	_test_assets()
	_test_speed_mult()
	await _test_xiyou_isolation()
	await _test_tianqi_layers_and_timeline()
	await _test_e2e_play_and_shots()
	await _test_target_alignment_and_alt_formation()
	_test_switches()

	XTianqiPlaceholders.unlock_override = prev_unlock
	XBattleScene.force_auto = prev_force_auto
	XBattleScene.AUTO_DEFAULT = prev_auto_default
	XTianqiFukongUltFx.FORCE_IN_AUTO = prev_force_in_auto
	XMessageBox.auto = false
	DirAccess.remove_absolute(TEST_CFG_PATH)
	XConfig.path_override = prev_cfg_path
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _test_assets() -> void:
	check("assets.skill_count", XTianqiFukongUltFx.SKILL_IDS.size() == 4, XTianqiFukongUltFx.SKILL_IDS)
	var expected_covers := {
		SK_RED: "res://content/tianqi/fukong_ult/cover_red_comet.png",
		SK_FIN: "res://content/tianqi/fukong_ult/cover_comet_finale.png",
		SK_RUI: "res://content/tianqi/fukong_ult/cover_ruiner_dive.png",
		SK_KNG: "res://content/tianqi/fukong_ult/cover_king_dive.png",
	}
	for sid in XTianqiFukongUltFx.SKILL_IDS:
		var cp := XTianqiFukongUltFx.cover_path_for(sid)
		check("assets.cover_slot_%d" % sid, cp == str(expected_covers[sid]) and ResourceLoader.exists(cp), cp)
		var ctex: Texture2D = load(cp) if ResourceLoader.exists(cp) else null
		check("assets.cover_size_%d" % sid, ctex != null and ctex.get_size() == Vector2(1280, 720), ctex.get_size() if ctex else null)
		var fxs := XTianqiFukongUltFx.fx_paths_for(sid)
		check("assets.fx_4steps_%d" % sid, fxs.size() == 4, fxs.size())
		var ok_fx := true
		for p in fxs:
			var sp := str(p)
			if not ResourceLoader.exists(sp):
				ok_fx = false
				break
			var t: Texture2D = load(sp)
			var exp_rect := XTianqiFukongUltFx.fx_rect_for(sp)
			if t == null or t.get_size() != exp_rect.size or exp_rect.size.x <= 0.0 or exp_rect.size.y <= 0.0:
				ok_fx = false
				break
		check("assets.fx_load_%d" % sid, ok_fx, fxs)


func _test_speed_mult() -> void:
	# R1 P3-1：变速改用 XSkin4A.battle_speed_mult()
	var prev_ts := Engine.time_scale
	Engine.time_scale = 1.0
	XConfig.set_battle_speed(4)  # 1×
	check("speed.1x_matches_skin4a", is_equal_approx(XTianqiFukongUltFx.speed_scale(), XSkin4A.battle_speed_mult()) and is_equal_approx(XTianqiFukongUltFx.speed_scale(), 1.0),
		[XTianqiFukongUltFx.speed_scale(), XSkin4A.battle_speed_mult()])
	check("speed.1x_frames", XTianqiFukongUltFx.total_wait_frames() == int(ceilf(XTianqiFukongUltFx.TOTAL_BASE_FRAMES)), XTianqiFukongUltFx.total_wait_frames())
	XConfig.set_battle_speed(1)  # 4×
	check("speed.4x_matches_skin4a", is_equal_approx(XTianqiFukongUltFx.speed_scale(), XSkin4A.battle_speed_mult()) and is_equal_approx(XTianqiFukongUltFx.speed_scale(), 4.0),
		[XTianqiFukongUltFx.speed_scale(), XSkin4A.battle_speed_mult()])
	check("speed.4x_frames", XTianqiFukongUltFx.total_wait_frames() == int(ceilf(XTianqiFukongUltFx.TOTAL_BASE_FRAMES / 4.0)), XTianqiFukongUltFx.total_wait_frames())
	Engine.time_scale = prev_ts


func _test_xiyou_isolation() -> void:
	var sx := _new_xiyou_state()
	var b := XBattleScene.new()
	b.setup(2, true, false, XDB.map(5))
	add_child(b)
	for _i in range(4):
		await get_tree().process_frame
	check("xiyou.not_mounted",
		b.get("_fukong_ult") == null
		and b.get("_fukong_ult_cover") == null
		and b.get_node_or_null("TianqiFukongUltFx") == null
		and b.get_node_or_null("TianqiFukongUltCover") == null)
	check("xiyou.should_mount_false", not XTianqiFukongUltFx.should_mount(b.logic))
	var fake_actor: XActor = sx.actor(sx.party[0])
	var fake_log := {"type": "action", "user": fake_actor, "skill": {"id": SK_RED, "name": "奥义·赤红彗星"}}
	var prev_anim := XConfig.flag("CombatSkillAnimation")
	XConfig.set_flag("CombatSkillAnimation", true)  # 开着技能动画也绝不在西游档触发
	check("xiyou.ult_action_false", not XTianqiFukongUltFx.ult_action(b.logic, fake_log))
	XConfig.set_flag("CombatSkillAnimation", prev_anim)
	b.queue_free()
	for _i in range(3):
		await get_tree().process_frame


func _make_tianqi_battle(troop_id := 2) -> XBattleScene:
	var _s := _new_tianqi_state()
	var b := XBattleScene.new()
	var battle_map := {"specifyBattleback": true, "battleback1Name": "DemonCastle1", "battleback2Name": "DemonCastle1"}
	b.setup(troop_id, true, false, battle_map)
	add_child(b)
	for _i in range(240):
		if b.cmd_win != null:
			break
		await get_tree().process_frame
	for _i in range(90):
		await get_tree().process_frame
		if _i >= 30 and not b.ui.get_children().any(func(c): return c is XSkinTurnCue):
			break
	return b


func _test_tianqi_layers_and_timeline() -> void:
	XConfig.set_battle_speed(4)  # 1× 检验精确帧轴
	var b := await _make_tianqi_battle(2)
	var ult: XTianqiFukongUltFx = b.get("_fukong_ult")
	var cov: Control = b.get("_fukong_ult_cover")
	check("tianqi.mounted_both", ult != null and cov != null and ult.cover_layer == cov)
	if ult == null or cov == null:
		b.queue_free()
		return

	# 1. R1 P2-1 双节点层级验证
	var gojo_bg: Node = b.get("_gojo_domain") as Node
	var gojo_idx: int = gojo_bg.get_index() if gojo_bg != null else 0
	var ult_idx := ult.get_index()
	var field_idx := b.field.get_index()
	var fx_idx := b.fx.get_index()
	var sfx_idx := b.screen_fx.get_index()
	var cov_idx := cov.get_index()
	var ui_idx := b.ui.get_index()
	var rec_idx: int = b.record.get_index() if b.record != null else ui_idx
	check("layer.fx_below_field", ult_idx > gojo_idx and ult_idx < field_idx and field_idx < fx_idx, [gojo_idx, ult_idx, field_idx, fx_idx])
	check("layer.cover_after_screen_fx_before_record_ui", cov_idx > sfx_idx and cov_idx < rec_idx and rec_idx <= ui_idx and cov_idx < ui_idx,
		[sfx_idx, cov_idx, rec_idx, ui_idx])
	check("layer.mouse_ignore_both", ult.mouse_filter == Control.MOUSE_FILTER_IGNORE and cov.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	check("layer.both_in_cam_base", b._cam_base.has(ult) and b._cam_base.has(cov), [b._cam_base.has(ult), b._cam_base.has(cov)])
	check("layer.initial_hidden_both", not ult.visible and not cov.visible and not ult.is_playing() and ult.current_phase() == "idle" and ult.current_step() == 0)

	# 2. 精确时间轴与封面 UI 置顶验证（绝不藏 field）
	var wf := ult.start(SK_RED)
	check("timeline.wait_frames_1x", wf == int(ceilf(XTianqiFukongUltFx.TOTAL_BASE_FRAMES)), wf)
	check("timeline.cover_start", ult.is_playing() and ult.visible and cov.visible and ult.current_phase() == "cover" and ult.active_cover_path() == XTianqiFukongUltFx.cover_path_for(SK_RED))
	check("timeline.field_never_hidden", b.field.visible)
	check("timeline.cover_above_gauges_below_ui",
		cov.z_index == XTianqiFukongUltFx.COVER_Z
		and b.ui.z_index >= XTianqiFukongUltFx.COVER_UI_Z
		and b.low_ui.z_index >= XTianqiFukongUltFx.COVER_UI_Z
		and (b.record == null or b.record.z_index >= XTianqiFukongUltFx.COVER_UI_Z),
		[cov.z_index, b.ui.z_index, b.low_ui.z_index, b.record.z_index if b.record else -1])

	ult.seek_base_frame(4.5)
	check("timeline.cover_fade_in", ult.current_phase() == "cover" and ult.cover_alpha() > 0.1 and ult.cover_alpha() < 0.99, ult.cover_alpha())
	ult.seek_base_frame(24.0)
	check("timeline.cover_hold", ult.current_phase() == "cover" and ult.cover_alpha() >= 0.99 and ult.fx_alpha() == 0.0 and cov.visible and b.field.visible,
		[ult.cover_alpha(), ult.fx_alpha(), cov.visible, b.field.visible])
	ult.seek_base_frame(44.0)
	check("timeline.cover_fade_out", ult.current_phase() == "cover" and ult.cover_alpha() > 0.01 and ult.cover_alpha() < 0.99, ult.cover_alpha())

	# 进入第 1 段特效：封面节点隐藏、UI z_index 立刻还原、4 段依次播放
	var sample_frames := [58.0, 80.0, 104.0, 124.0]
	var fx_paths := XTianqiFukongUltFx.fx_paths_for(SK_RED)
	for k in range(4):
		ult.seek_base_frame(sample_frames[k])
		check("timeline.fx_step_%d" % (k + 1),
			ult.current_phase() == "fx" and ult.current_step() == (k + 1)
			and not cov.visible and ult.cover_alpha() == 0.0 and ult.fx_alpha() >= 0.95
			and ult.active_fx_path() == str(fx_paths[k])
			and b.ui.z_index == 0 and b.low_ui.z_index == 0,
			[ult.current_phase(), ult.current_step(), cov.visible, ult.fx_alpha(), b.ui.z_index, b.low_ui.z_index])

	# 第 4 段收尾淡出
	ult.seek_base_frame(136.0)
	check("timeline.tail_fade_out", ult.current_phase() == "fx" and ult.current_step() == 4 and ult.fx_alpha() > 0.01 and ult.fx_alpha() < 0.95, ult.fx_alpha())

	# 退场清零，两节点同步清理、无残留（验收 2、4）
	ult.seek_base_frame(XTianqiFukongUltFx.TOTAL_BASE_FRAMES)
	check("timeline.clean_exit_both",
		not ult.is_playing() and not ult.visible and not cov.visible
		and ult.current_phase() == "idle" and ult.current_step() == 0
		and ult.cover_alpha() == 0.0 and ult.cover_dim_alpha() == 0.0
		and ult.fx_alpha() == 0.0 and ult.dim_alpha() == 0.0
		and b.ui.z_index == 0 and b.low_ui.z_index == 0 and (b.record == null or b.record.z_index == 0))

	b.queue_free()
	for _i in range(3):
		await get_tree().process_frame


func _capture(shot_dir: String, file_name: String) -> void:
	if shot_dir == "" or DisplayServer.get_name() == "headless":
		return
	for _i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var ok := get_viewport().get_texture().get_image().save_png(shot_dir.path_join(file_name)) == OK
	check("shot." + file_name, ok, shot_dir.path_join(file_name))


func _test_e2e_play_and_shots() -> void:
	XConfig.set_battle_speed(1)  # 4× 速度加快端到端实播（单招 36 帧）
	var shot_dir := OS.get_environment("T656_SHOT_DIR")
	var b := await _make_tianqi_battle(2)
	var ult: XTianqiFukongUltFx = b.get("_fukong_ult")
	var cov: Control = b.get("_fukong_ult_cover")
	if ult == null or cov == null:
		check("e2e.ult_exists", false)
		b.queue_free()
		return
	if b.cmd_win != null:
		b.cmd_win.visible = false
	for e in b.logic.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
	var fk: XActor = b.logic.state.actor(XTianqiFukong.ACTOR_FUKONG)
	var mm: XActor = b.logic.state.actor(XTianqiFukong.ACTOR_MIEMIEZI)

	# 0. T666：「显示技能动画」开关关时不播全屏演出、技能照常结算；开时照旧播放并结算
	var sk_red := XDB.rec("Skills", SK_RED)
	var red_act_log := {"type": "action", "user": fk, "skill": sk_red}
	XConfig.set_flag("CombatSkillAnimation", false)
	check("e2e.skill_anim_off_ult_action_false", not XTianqiFukongUltFx.ult_action(b.logic, red_act_log))
	fk.mp = fk.mmp
	var hp_before_off := 0.0
	for e in b.logic.enemies:
		hp_before_off += float(e.hp)
	ult.played_history.clear()
	var off_logs := b.logic.execute(fk, sk_red, b.logic.enemies[0])
	await b._play(off_logs)
	var hp_after_off := 0.0
	for e in b.logic.enemies:
		hp_after_off += float(e.hp)
	var off_hits := off_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit")
	check("e2e.skill_anim_off_skips_fx_and_resolves",
		ult.played_history.is_empty()
		and not ult.is_playing() and not ult.visible and not cov.visible
		and not off_hits.is_empty() and hp_after_off < hp_before_off,
		{"hist": ult.played_history.size(), "hits": off_hits.size(), "hp_before": hp_before_off, "hp_after": hp_after_off})

	XConfig.set_flag("CombatSkillAnimation", true)
	check("e2e.skill_anim_on_ult_action_true", XTianqiFukongUltFx.ult_action(b.logic, red_act_log))
	fk.mp = fk.mmp
	var hp_before_on := 0.0
	for e in b.logic.enemies:
		hp_before_on += float(e.hp)
	ult.played_history.clear()
	var on_logs := b.logic.execute(fk, sk_red, b.logic.enemies[0])
	await b._play(on_logs)
	var hp_after_on := 0.0
	for e in b.logic.enemies:
		hp_after_on += float(e.hp)
	var on_hits := on_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit")
	check("e2e.skill_anim_on_plays_fx_and_resolves",
		ult.played_history.size() == 1
		and int(ult.played_history[0].skill_id) == SK_RED
		and ult.played_history[0].steps_seen == [1, 2, 3, 4]
		and bool(ult.played_history[0].ended)
		and not on_hits.is_empty() and hp_after_on < hp_before_on,
		{"hist": ult.played_history, "hits": on_hits.size(), "hp_before": hp_before_on, "hp_after": hp_after_on})

	# 1. 普通技能不触发大招演出（即使显示技能动画开启）
	var norm_log := {"type": "action", "user": fk, "skill": {"id": XTianqiFukong.FK_WING_SWEEP, "name": "翼刃横扫"}}
	check("e2e.normal_skill_not_ult", not XTianqiFukongUltFx.ult_action(b.logic, norm_log))
	var norm_mm := {"type": "action", "user": mm, "skill": {"id": XTianqiFukong.MM_FLYING_SPIKE, "name": "飞刺重砸"}}
	check("e2e.normal_mm_not_ult", not XTianqiFukongUltFx.ult_action(b.logic, norm_mm))

	# 2. 四个大招逐一走真实 XBattleScene._play 端到端实播并重拍 12 张实机截图
	var cases := [
		[SK_RED, fk, "01_red_comet", 104.0],     # 奥义·赤红彗星：段 3 音爆命中
		[SK_FIN, fk, "02_comet_finale", 104.0],  # 奥义·彗星终焉：段 3 侵蚀五连爆
		[SK_RUI, mm, "03_ruiner_dive", 80.0],    # 破棘灭尽旋·天：段 2 破棘旋砸
		[SK_KNG, mm, "04_king_dive", 104.0],     # 破棘灭尽旋·极：段 3 五棘引爆裂伤
	]
	for item in cases:
		var sid: int = int(item[0])
		var actor: XActor = item[1]
		var prefix: String = str(item[2])
		var peak_f: float = float(item[3])
		var sk := XDB.rec("Skills", sid)
		if sk.is_empty():
			sk = {"id": sid, "name": prefix, "animationId": 0, "stypeId": 1, "scope": 2}
		var act_log := {"type": "action", "user": actor, "skill": sk}

		if shot_dir != "" and DisplayServer.get_name() != "headless":
			ult.set_physics_process(false)
			ult.start_for_scene(b, act_log)
			ult.seek_base_frame(24.0)  # 封面清晰定格（角色／敌人／血条在下，UI 在上）
			await _capture(shot_dir, prefix + "_cover.png")
			ult.seek_base_frame(peak_f)  # 战斗特效高潮段（按敌群中心对齐）
			await _capture(shot_dir, prefix + "_fx.png")
			ult.stop()
			ult.set_physics_process(true)

		check("e2e.ult_action_%d" % sid, XTianqiFukongUltFx.ult_action(b.logic, act_log))
		ult.played_history.clear()
		await b._play([act_log])
		var hist := ult.played_history
		check("e2e.played_all_phases_%d" % sid,
			hist.size() == 1
			and int(hist[0].skill_id) == sid
			and str(hist[0].cover) == XTianqiFukongUltFx.cover_path_for(sid)
			and hist[0].steps_seen == [1, 2, 3, 4]
			and bool(hist[0].ended),
			hist)
		check("e2e.clean_after_play_%d" % sid,
			not ult.is_playing() and not ult.visible and not cov.visible
			and ult.current_phase() == "idle" and ult.current_step() == 0
			and ult.cover_alpha() == 0.0 and ult.fx_alpha() == 0.0 and ult.dim_alpha() == 0.0
			and b.ui.z_index == 0 and b.low_ui.z_index == 0)

		if shot_dir != "" and DisplayServer.get_name() != "headless":
			await _capture(shot_dir, prefix + "_after.png")

	XConfig.set_flag("CombatSkillAnimation", false)
	b.queue_free()
	for _i in range(3):
		await get_tree().process_frame


func _enemy_center(b: XBattleScene, e) -> Vector2:
	var sp = b.sprites[e]
	return sp.position - Vector2(0.0, float(sp.height()) * 0.5)


func _test_target_alignment_and_alt_formation() -> void:
	# R1 第 2 条：验证单体跟目标、全体跟敌群中心，且换一种敌群站位（troop 4 单首领）特效位置随目标平移并实拍证明
	var shot_dir := OS.get_environment("T656_SHOT_DIR")
	var b3 := await _make_tianqi_battle(2)  # 3 敌站位
	var fk3: XActor = b3.logic.state.actor(XTianqiFukong.ACTOR_FUKONG)
	var e0 = b3.logic.enemies[0]
	var e2 = b3.logic.enemies[b3.logic.enemies.size() - 1]
	var c0 := _enemy_center(b3, e0)
	var c2 := _enemy_center(b3, e2)
	var single_a := XTianqiFukongUltFx.resolve_anchors(b3, {"user": fk3, "target": e0, "skill": {"id": SK_RED, "scope": 1}})
	var single_b := XTianqiFukongUltFx.resolve_anchors(b3, {"user": fk3, "target": e2, "skill": {"id": SK_RED, "scope": 1}})
	check("align.single_follows_target_0", (single_a.target as Vector2).distance_to(c0) < 0.5, [single_a.target, c0])
	check("align.single_follows_target_2", (single_b.target as Vector2).distance_to(c2) < 0.5 and (single_a.target as Vector2).distance_to(single_b.target as Vector2) > 20.0,
		[single_a.target, single_b.target, c2])
	var all_sum := Vector2.ZERO
	for e in b3.logic.enemies:
		all_sum += _enemy_center(b3, e)
	var all_center := all_sum / float(b3.logic.enemies.size())
	var aoe_3 := XTianqiFukongUltFx.resolve_anchors(b3, {"user": fk3, "skill": {"id": SK_RED, "scope": 2}})
	check("align.aoe_3_follows_group_center", (aoe_3.target as Vector2).distance_to(all_center) < 0.5, [aoe_3.target, all_center])
	b3.queue_free()
	for _i in range(3):
		await get_tree().process_frame

	# 换一种完全不同的敌群站位：troop 4（【守层者】里德，单首领独立站位）
	var b1 := await _make_tianqi_battle(4)
	var ult1: XTianqiFukongUltFx = b1.get("_fukong_ult")
	if b1.cmd_win != null:
		b1.cmd_win.visible = false
	var fk1: XActor = b1.logic.state.actor(XTianqiFukong.ACTOR_FUKONG)
	var boss_center := _enemy_center(b1, b1.logic.enemies[0])
	var boss_log := {"type": "action", "user": fk1, "skill": {"id": SK_RED, "name": "奥义·赤红彗星", "scope": 2}}
	ult1.set_physics_process(false)
	ult1.start_for_scene(b1, boss_log)
	ult1.seek_base_frame(104.0)  # 段 3 音爆命中（pos_from = pos_to = ZERO，当前偏移直接等于 target_offset）
	var expected_off := (boss_center - XTianqiFukongUltFx.REF_TARGET_POS).clamp(
		XTianqiFukongUltFx.TARGET_OFFSET_MIN, XTianqiFukongUltFx.TARGET_OFFSET_MAX)
	var red03_rect := XTianqiFukongUltFx.fx_rect_for(XTianqiFukongUltFx.DIR + "fx_red_comet_03.png")
	var fx_cur_node: Control = ult1.get_node("FxStage/FxCur") as Control
	check("align.alt_formation_distinct", boss_center.distance_to(all_center) > 25.0, [boss_center, all_center])
	var ok_a := ult1.target_anchor().distance_to(boss_center) < 0.5
	var ok_b := ult1.target_offset().distance_to(expected_off) < 0.5
	var ok_c := ult1.current_fx_offset().distance_to(expected_off) < 0.5
	var ok_d := fx_cur_node != null and fx_cur_node.size.distance_to(red03_rect.size) < 0.5
	var ok_e := fx_cur_node != null and fx_cur_node.position.distance_to(red03_rect.position + expected_off) < 0.5
	check("align.alt_formation_tracks_boss", ok_a and ok_b and ok_c and ok_d and ok_e,
		[ok_a, ok_b, ok_c, ok_d, ok_e, fx_cur_node.size if fx_cur_node else null, fx_cur_node.position if fx_cur_node else null, red03_rect])

	if shot_dir != "" and DisplayServer.get_name() != "headless":
		await _capture(shot_dir, "05_alt_formation_fx.png")

	ult1.stop()
	ult1.set_physics_process(true)
	b1.queue_free()
	for _i in range(3):
		await get_tree().process_frame


func _test_switches() -> void:
	var s := _new_tianqi_state()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var fk: XActor = s.actor(XTianqiFukong.ACTOR_FUKONG)
	var act_log := {"type": "action", "user": fk, "skill": {"id": SK_RED, "name": "奥义·赤红彗星"}}

	# T666：显示技能动画（CombatSkillAnimation）开关开／关断言
	XConfig.set_flag("CombatSkillAnimation", false)
	check("switch.skill_anim_off_no_action", not XTianqiFukongUltFx.ult_action(lg, act_log))
	XConfig.set_flag("CombatSkillAnimation", true)
	check("switch.skill_anim_on_allows", XTianqiFukongUltFx.ult_action(lg, act_log))

	XTianqiFukongUltFx.ENABLED = false
	check("switch.disabled_no_mount", not XTianqiFukongUltFx.should_mount(lg))
	check("switch.disabled_no_action", not XTianqiFukongUltFx.ult_action(lg, act_log))
	check("switch.disabled_wait_zero", XTianqiFukongUltFx.total_wait_frames() == 0)
	XTianqiFukongUltFx.ENABLED = true
	check("switch.reenabled_ok", XTianqiFukongUltFx.should_mount(lg) and XTianqiFukongUltFx.ult_action(lg, act_log))

	XBattleScene.force_auto = true
	XTianqiFukongUltFx.FORCE_IN_AUTO = false
	check("switch.force_auto_skips", not XTianqiFukongUltFx.ult_action(lg, act_log))
	XTianqiFukongUltFx.FORCE_IN_AUTO = true
	check("switch.force_in_auto_allows", XTianqiFukongUltFx.ult_action(lg, act_log))
	XBattleScene.force_auto = false
	XTianqiFukongUltFx.FORCE_IN_AUTO = false
	XConfig.set_flag("CombatSkillAnimation", false)
