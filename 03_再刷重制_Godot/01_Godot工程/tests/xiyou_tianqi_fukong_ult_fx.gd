extends Node
## T656 芙空与咩咩子大招全屏演出（XTianqiFukongUltFx）专项测试与实机截图：
## 1) 4 张可替换封面资源位与 16 张 4 段战斗特效图存在且均为 1280×720（验收 7、8、9）；
## 2) 西游存档隔离：不挂载演出层节点，ult_action 恒 false，西游档零改动（验收 3）；
## 3) 天启篇挂载与层级：严格位于战斗背景（含领域／压暗层）之上、角色（field）与界面（ui）之下（验收 1，参考无量空处）；
## 4) 一次性演出流程：封面停拍淡入淡出 → 回战斗画面播 4 段特效 → 干净退场清零，不做常驻领域（验收 1、2、4、5、6）；
## 5) 四个大招端到端 XBattleScene._play 实播验证，以及非大招普通技能不触发；
## 6) 回退开关 ENABLED = false 与 force_auto 保护验证；
## 7) 当环境变量 T656_SHOT_DIR 非空且非 headless 时，为 4 个大招各拍 3 张实机战斗截图（封面切入中、高潮特效中、结束后复原）。

const SK_RED := XTianqiFukongUltFx.SK_RED_COMET          # 11511 奥义·赤红彗星
const SK_FIN := XTianqiFukongUltFx.SK_COMET_FINALE       # 11523 奥义·彗星终焉
const SK_RUI := XTianqiFukongUltFx.SK_RUINER_DIVE        # 11534 破棘灭尽旋·天
const SK_KNG := XTianqiFukongUltFx.SK_KING_DIVE          # 11543 破棘灭尽旋·极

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
	var prev_speed := XConfig.battle_speed()
	var prev_force_auto := XBattleScene.force_auto
	var prev_auto_default := XBattleScene.AUTO_DEFAULT
	var prev_force_in_auto := XTianqiFukongUltFx.FORCE_IN_AUTO
	var prev_unlock := XTianqiPlaceholders.unlock_override.duplicate()
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	XConfig.set_battle_speed(1)  # 3× 速度加快端到端实播（单招仅 ~47 帧）
	XBattleScene.force_auto = false
	XBattleScene.AUTO_DEFAULT = false
	XTianqiFukongUltFx.FORCE_IN_AUTO = false

	_test_assets()
	await _test_xiyou_isolation()
	await _test_tianqi_layer_and_timeline()
	await _test_e2e_play_and_shots()
	_test_switches()

	XTianqiPlaceholders.unlock_override = prev_unlock
	XConfig.set_battle_speed(prev_speed)
	XBattleScene.force_auto = prev_force_auto
	XBattleScene.AUTO_DEFAULT = prev_auto_default
	XTianqiFukongUltFx.FORCE_IN_AUTO = prev_force_in_auto
	XMessageBox.auto = false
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
			if not ResourceLoader.exists(str(p)):
				ok_fx = false
				break
			var t: Texture2D = load(str(p))
			if t == null or t.get_size() != Vector2(1280, 720):
				ok_fx = false
				break
		check("assets.fx_load_%d" % sid, ok_fx, fxs)


func _test_xiyou_isolation() -> void:
	var sx := _new_xiyou_state()
	var b := XBattleScene.new()
	b.setup(2, true, false, XDB.map(5))
	add_child(b)
	for _i in range(4):
		await get_tree().process_frame
	check("xiyou.not_mounted", b.get("_fukong_ult") == null and b.get_node_or_null("TianqiFukongUltFx") == null)
	check("xiyou.should_mount_false", not XTianqiFukongUltFx.should_mount(b.logic))
	var fake_actor: XActor = sx.actor(sx.party[0])
	var fake_log := {"type": "action", "user": fake_actor, "skill": {"id": SK_RED, "name": "奥义·赤红彗星"}}
	check("xiyou.ult_action_false", not XTianqiFukongUltFx.ult_action(b.logic, fake_log))
	b.queue_free()
	for _i in range(3):
		await get_tree().process_frame


func _make_tianqi_battle() -> XBattleScene:
	var s := _new_tianqi_state()
	var b := XBattleScene.new()
	var battle_map := {"specifyBattleback": true, "battleback1Name": "DemonCastle1", "battleback2Name": "DemonCastle1"}
	b.setup(2, true, false, battle_map)
	add_child(b)
	for _i in range(240):
		if b.cmd_win != null:
			break
		await get_tree().process_frame
	for _i in range(30):
		await get_tree().process_frame
	return b


func _test_tianqi_layer_and_timeline() -> void:
	var b := await _make_tianqi_battle()
	var ult: XTianqiFukongUltFx = b.get("_fukong_ult")
	check("tianqi.mounted", ult != null)
	if ult == null:
		b.queue_free()
		return

	# 1. 层级验证（验收 1，参考五条悟无量空处：背景上、角色和界面下）
	var ult_idx := ult.get_index()
	var field_idx := b.field.get_index()
	var fx_idx := b.fx.get_index()
	var ui_idx := b.ui.get_index()
	var gojo_bg: Node = b.get("_gojo_domain") as Node
	var gojo_idx: int = gojo_bg.get_index() if gojo_bg != null else 0
	check("layer.above_bg_below_field_ui", ult_idx > gojo_idx and ult_idx < field_idx and field_idx < fx_idx and fx_idx < ui_idx,
		[gojo_idx, ult_idx, field_idx, fx_idx, ui_idx])
	check("layer.mouse_ignore", ult.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	check("layer.initial_hidden", not ult.visible and not ult.is_playing() and ult.current_phase() == "idle" and ult.current_step() == 0)

	# 2. 精确时间轴验证（验收 5、6：封面停拍淡入淡出 → 回战斗画面 4 段特效 → 干净退场不残留）
	var wf := ult.start(SK_RED, 4)
	check("timeline.wait_frames_1x", wf == int(ceilf(XTianqiFukongUltFx.TOTAL_BASE_FRAMES)), wf)
	check("timeline.cover_start", ult.is_playing() and ult.visible and ult.current_phase() == "cover" and ult.active_cover_path() == XTianqiFukongUltFx.cover_path_for(SK_RED))

	ult.seek_base_frame(4.5)
	check("timeline.cover_fade_in", ult.current_phase() == "cover" and ult.cover_alpha() > 0.1 and ult.cover_alpha() < 0.99, ult.cover_alpha())
	ult.seek_base_frame(24.0)
	check("timeline.cover_hold", ult.current_phase() == "cover" and ult.cover_alpha() >= 0.99 and ult.fx_alpha() == 0.0, [ult.cover_alpha(), ult.fx_alpha()])
	ult.seek_base_frame(44.0)
	check("timeline.cover_fade_out", ult.current_phase() == "cover" and ult.cover_alpha() > 0.01 and ult.cover_alpha() < 0.99, ult.cover_alpha())

	# 4 段特效帧：48..68 (1), 68..91 (2), 91..117 (3), 117..141 (4)
	var sample_frames := [58.0, 80.0, 104.0, 124.0]
	var fx_paths := XTianqiFukongUltFx.fx_paths_for(SK_RED)
	for k in range(4):
		ult.seek_base_frame(sample_frames[k])
		check("timeline.fx_step_%d" % (k + 1),
			ult.current_phase() == "fx" and ult.current_step() == (k + 1)
			and ult.cover_alpha() == 0.0 and ult.fx_alpha() >= 0.95
			and ult.active_fx_path() == str(fx_paths[k]),
			[ult.current_phase(), ult.current_step(), ult.cover_alpha(), ult.fx_alpha(), ult.active_fx_path()])

	# 第 4 段收尾淡出
	ult.seek_base_frame(136.0)
	check("timeline.tail_fade_out", ult.current_phase() == "fx" and ult.current_step() == 4 and ult.fx_alpha() > 0.01 and ult.fx_alpha() < 0.95, ult.fx_alpha())

	# 退场清零，无残留、无常驻领域（验收 2、4）
	ult.seek_base_frame(XTianqiFukongUltFx.TOTAL_BASE_FRAMES)
	check("timeline.clean_exit",
		not ult.is_playing() and not ult.visible
		and ult.current_phase() == "idle" and ult.current_step() == 0
		and ult.cover_alpha() == 0.0 and ult.fx_alpha() == 0.0 and ult.dim_alpha() == 0.0)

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
	var shot_dir := OS.get_environment("T656_SHOT_DIR")
	var b := await _make_tianqi_battle()
	var ult: XTianqiFukongUltFx = b.get("_fukong_ult")
	if ult == null:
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

	# 1. 普通技能不触发大招演出
	var norm_log := {"type": "action", "user": fk, "skill": {"id": XTianqiFukong.FK_WING_SWEEP, "name": "翼刃横扫"}}
	check("e2e.normal_skill_not_ult", not XTianqiFukongUltFx.ult_action(b.logic, norm_log))
	var norm_mm := {"type": "action", "user": mm, "skill": {"id": XTianqiFukong.MM_FLYING_SPIKE, "name": "飞刺重砸"}}
	check("e2e.normal_mm_not_ult", not XTianqiFukongUltFx.ult_action(b.logic, norm_mm))

	# 2. 四个大招逐一走真实 XBattleScene._play 端到端实播（验证封面→4段→干净退场）
	# [skill_id, actor, shot_prefix, fx_peak_frame]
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
			sk = {"id": sid, "name": prefix, "animationId": 0, "stypeId": 1}

		# 若需要截图，先在真实战场画布下定格抓拍封面停拍＋高潮特效中
		if shot_dir != "" and DisplayServer.get_name() != "headless":
			ult.set_physics_process(false)
			ult.start(sid, 4)
			ult.seek_base_frame(24.0)  # 封面清晰定格
			await _capture(shot_dir, prefix + "_cover.png")
			ult.seek_base_frame(peak_f)  # 战斗特效高潮段
			await _capture(shot_dir, prefix + "_fx.png")
			ult.stop()
			ult.set_physics_process(true)

		# 真实走 XBattleScene._play（封面 → 4 段特效 → 退场 → 伤害结算）
		var act_log := {"type": "action", "user": actor, "skill": sk}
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
			not ult.is_playing() and not ult.visible
			and ult.current_phase() == "idle" and ult.current_step() == 0
			and ult.cover_alpha() == 0.0 and ult.fx_alpha() == 0.0 and ult.dim_alpha() == 0.0)

		if shot_dir != "" and DisplayServer.get_name() != "headless":
			await _capture(shot_dir, prefix + "_after.png")

	b.queue_free()
	for _i in range(3):
		await get_tree().process_frame


func _test_switches() -> void:
	var s := _new_tianqi_state()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var fk: XActor = s.actor(XTianqiFukong.ACTOR_FUKONG)
	var act_log := {"type": "action", "user": fk, "skill": {"id": SK_RED, "name": "奥义·赤红彗星"}}

	# 回退开关 ENABLED = false
	XTianqiFukongUltFx.ENABLED = false
	check("switch.disabled_no_mount", not XTianqiFukongUltFx.should_mount(lg))
	check("switch.disabled_no_action", not XTianqiFukongUltFx.ult_action(lg, act_log))
	check("switch.disabled_wait_zero", XTianqiFukongUltFx.total_wait_frames(4) == 0)
	XTianqiFukongUltFx.ENABLED = true
	check("switch.reenabled_ok", XTianqiFukongUltFx.should_mount(lg) and XTianqiFukongUltFx.ult_action(lg, act_log))

	# force_auto 保护（避免无关自动战斗测试被演出阻塞）
	XBattleScene.force_auto = true
	XTianqiFukongUltFx.FORCE_IN_AUTO = false
	check("switch.force_auto_skips", not XTianqiFukongUltFx.ult_action(lg, act_log))
	XTianqiFukongUltFx.FORCE_IN_AUTO = true
	check("switch.force_in_auto_allows", XTianqiFukongUltFx.ult_action(lg, act_log))
	XBattleScene.force_auto = false
	XTianqiFukongUltFx.FORCE_IN_AUTO = false
