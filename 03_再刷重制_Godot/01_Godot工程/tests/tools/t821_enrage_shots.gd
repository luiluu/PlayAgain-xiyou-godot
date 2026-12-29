extends Node
## 工具（不是专项）：T821 启封秒杀首领战前一回合醒目警告与状态栏倒计时实机截图（恶魔城主 218、神·金之巨人 960，各一张电脑 1280×720、一张手机 1600×720）。
## 用法：godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t821_enrage_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const TEAM := [1, 2, 8, 9]
const SIZES := [
	{"tag": "pc_1280x720", "w": 1280, "h": 720, "mobile": false},
	{"tag": "mobile_1600x720", "w": 1600, "h": 720, "mobile": true},
]
const BOSSES := [
	{"tag": "boss218", "troop": 203, "warn_turn": 9},
	{"tag": "boss960", "troop": 830, "warn_turn": 19},
	{"tag": "boss935", "troop": 825, "warn_turn": 29},
	{"tag": "boss6", "troop": 4, "warn_turn": 0},
]
var out_dir := ""
var only_tag := ""
var skill_list_mode := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			only_tag = arg.substr(7)
		elif arg == "--skill-list":
			skill_list_mode = true
	_run.call_deferred()


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _setup_window(w: int, h: int, mobile: bool) -> void:
	XPlatform.force_mobile = mobile
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if float(w) / float(h) > 1.8 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.4).timeout
	await _frames(8)


func _make_tianqi_battle(troop_id: int) -> XBattleScene:
	seed(20261226)
	XUiSkin.FORCE = true
	var s := XTianqi.start_new_game(3, "jianxian", TEAM)
	XTianqi.take_pending()
	for id in TEAM:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	s.map_id = 4
	s.set_variable(842, 1)  # 跳过 31F 开场旧霸者领域 4 连动画，确保瞬间进入我方出手回合
	XState._become_current(s)
	for id in TEAM:
		s.actor(id).change_level(99)
		s.actor(id).param_refresh()
		s.actor(id).recover_all()
	var sc := XBattleScene.new()
	sc.setup(troop_id, true, false, XDB.map(5))
	for e in sc.logic.enemies if sc.logic != null else []:
		e.add_param(2, 1.0 - float(e.param(2)))
		e.add_param(4, 1.0 - float(e.param(4)))
	var was_spd := XConfig.battle_speed()
	if troop_id == 825:
		XConfig.set_battle_speed(4)
	add_child(sc)
	for _i in 1800:
		if sc.inputting or sc.logic.is_over():
			break
		await get_tree().physics_frame
	if troop_id == 825:
		XConfig.set_battle_speed(was_spd)
		sc.speed_btn.text = "变速 " + XConfig.battle_speed_text()
		XSkinBattle.style_toggles(sc.speed_btn.get_parent() as Control, [sc.auto_btn, sc.speed_btn], sc._origin)
	return sc


func _snap() -> Image:
	await _frames(6)
	RenderingServer.force_draw(false)  # 窗口被盖住时系统不出帧，避免等 frame_post_draw 死等
	return get_viewport().get_texture().get_image()


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t821_enrage_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XMessageBox.auto = true
	XSkinNoticeLane.auto_tick = false

	for cfg in SIZES:
		await _setup_window(int(cfg.w), int(cfg.h), bool(cfg.mobile))
		var stag := str(cfg.tag)
		for b in BOSSES:
			if only_tag != "" and str(b.tag) != only_tag:
				continue
			if skill_list_mode:
				if str(b.tag) == "boss935":
					continue
				if bool(cfg.mobile) and str(b.tag) != "boss218":
					continue
			elif str(b.tag) == "boss6":
				continue
			XSkinNoticeLane.reset()
			var sc := await _make_tianqi_battle(int(b.troop))
			# 等首领血弧淡入完成且指令环就绪
			await _frames(20)
			if skill_list_mode:
				# 让最上面那位角色（actors[0]）打开 8 行技能列表（指令环已收起）
				if sc.cmd_win != null and is_instance_valid(sc.cmd_win):
					sc.cmd_win.visible = false
					sc.cmd_win.active = false
				var entries := []
				for si in range(8):
					entries.append({"text": ["破空剑诀", "流云连斩", "凝霜护体", "焚天一击", "灵风步", "星陨落", "回春诀", "绝影闪"][si], "icon": 76 + si, "enabled": true, "reason": "", "skin_costs": [{"text": "MP %d" % (10 + si * 5), "color": XUiSkin.MP, "icon": 0}], "target": "敌方单体", "left": "", "desc": "释放一道凝练剑气打击目标。"})
				var slist := XSkinBattleSkillList.create_list(sc.ui, entries, "技能", "MP 50,000　TP 0")
				sc.list_win = slist
				sc._place_near_actor(slist, sc.logic.actors[0], Vector2(16, 16))
				await _frames(18)  # 等展开动画完全就位
			if str(b.tag) == "boss6" and not sc.logic.enemies.is_empty():
				var be: XEnemy = sc.logic.enemies[0]
				be.add_state(4)
				be.state_turns[4] = 4
				be.add_state(5)
				be.state_turns[5] = 3
			if int(b.warn_turn) > 0:
				sc.logic.turn = int(b.warn_turn) - 1
				sc.logic.start_turn()
				var logs := sc.logic.take_turn_start_logs()
				for l in logs:
					if str(l.get("type", "")) == "enrage_warning":
						sc._show_enrage_warning(l)
			var lane := XSkinNoticeLane.existing()
			if lane != null:
				lane.step(0.35)  # 淡入完成、满不透明度定格
			if sc.boss_panel != null and is_instance_valid(sc.boss_panel):
				sc.boss_panel.battler = sc.boss_panel.locate() if XBossStatusPanel.panel_enabled() else null
				sc.boss_panel.visible = sc.boss_panel.battler != null
				sc.boss_panel.refresh(true)
				sc.boss_panel._layout()
			if lane != null:
				lane._place()
			var img := await _snap()
			var fname := "%s_%s%s.png" % [str(b.tag), "skill_list_" if skill_list_mode else "", stag]
			img.save_png(out_dir.path_join(fname))
			var chip_r := Rect2(lane.chip.position, lane.chip.size) if lane != null else Rect2()
			var boss_r := sc.boss_info_rect()
			var cmd_r := Rect2(sc.cmd_win.global_position, sc.cmd_win.size) if sc.cmd_win != null and is_instance_valid(sc.cmd_win) and sc.cmd_win.visible else Rect2()
			var list_r := sc.list_win.get_global_rect() if sc.list_win != null and is_instance_valid(sc.list_win) and sc.list_win.visible else Rect2()
			print("SHOT %s chip_vis=%s paused=%s chip=%s boss=%s list=%s overlap_cmd=%s overlap_list=%s" % [
				fname, str(lane.chip.visible if lane != null else false), str(lane._menu_paused if lane != null else false),
				chip_r, boss_r, list_r,
				str(cmd_r.has_area() and lane != null and lane.chip.visible and chip_r.intersects(cmd_r)),
				str(list_r.has_area() and lane != null and lane.chip.visible and chip_r.intersects(list_r))])
			sc.queue_free()
			await _frames(6)

	XSkinNoticeLane.auto_tick = true
	XSkinNoticeLane.reset()
	XPlatform.force_mobile = null
	XUiSkin.FORCE = false
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
