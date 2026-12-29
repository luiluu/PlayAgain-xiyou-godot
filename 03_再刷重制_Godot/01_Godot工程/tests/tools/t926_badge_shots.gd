extends Node
## 工具（不是专项）：T926 敌人角标前后对比图（电脑 1280×720、手机 1600×720、多敌／首领混排／1～4 角标／死亡换位／西游档对照）。
## 用法：godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t926_badge_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const TEAM := [15, 18, 49, 55]
const SIZES := [
	{"tag": "pc_1280x720", "w": 1280, "h": 720, "mobile": false},
	{"tag": "mobile_1600x720", "w": 1600, "h": 720, "mobile": true},
]
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wear(a: XActor, key: String) -> void:
	a.keep_unequippable = true
	var inst := {
		"kind": "weapon", "base": 1, "etypeId": 1, "name": "测试兵器",
		"params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "wtypeId": 1,
	}
	inst[XTianqiWeakAffix.ITEM_KEY] = {"key": key}
	a.equips[0] = inst
	a.param_mark_dirty()
	a.param_refresh()
	var e: Dictionary = XTianqiWeakAffix.data().entries[key].duplicate(true)
	e.enabled = true
	XTianqiWeakAffix.test_entries[key] = e


func _setup_window(w: int, h: int, mobile: bool) -> void:
	XPlatform.force_mobile = mobile
	var win := get_window()
	win.unresizable = false
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if float(w) / float(h) > 1.8 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	await get_tree().create_timer(0.5).timeout


func _make_tianqi_battle(troop_id: int, reveal_all := false) -> XBattleScene:
	seed(20261225)
	XUiSkin.FORCE = true
	var s := XTianqi.start_new_game(3, "jianxian", TEAM)
	XTianqi.take_pending()
	for id in TEAM:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	s.map_id = 4
	XState._become_current(s)
	for id in TEAM:
		_wear(s.actor(id), "w%d" % id)
		s.actor(id).change_level(99)
		s.actor(id).param_refresh()
		s.actor(id).recover_all()
	var scene := XBattleScene.new()
	scene.setup(troop_id, true, false, XDB.map(5))
	if reveal_all and scene.logic != null:
		for e in scene.logic.enemies:
			e.hidden = false
	for e in scene.logic.enemies if scene.logic != null else []:
		e.add_param(2, 1.0 - float(e.param(2)))
		e.add_param(4, 1.0 - float(e.param(4)))
	add_child(scene)
	for i in 900:
		if scene.inputting:
			break
		await get_tree().physics_frame
	# 确保敌人名牌全部亮起，便于核对是否压名牌
	for e in scene.gauges:
		scene.gauges[e].name_timer = 3.0
		scene.gauges[e].name_alpha = 255.0
	return scene


func _apply_n(lg: XBattleLogic, e: XEnemy, n: int) -> void:
	var s: XState = lg.state
	if n >= 1:
		XTianqiWeakAffix.mark_guide(lg, e, s.actor(15), "w15")
	if n >= 2:
		XTianqiWeakMarks.put(lg, s.actor(18), "w18", e, 3)
	if n >= 3:
		XTianqiWeakMarks.put(lg, s.actor(49), "w49", e, 2)
	if n >= 4:
		XTianqiWeakMarks.put(lg, s.actor(55), "w55", e, 2)


func _snap() -> Image:
	await _frames(8)
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


func _stitch_side_by_side(left_img: Image, right_img: Image) -> Image:
	var w := left_img.get_width()
	var h := left_img.get_height()
	var gap := 4
	var out := Image.create(w * 2 + gap, h, false, left_img.get_format())
	out.fill(Color(0.85, 0.72, 0.35, 1.0))
	out.blit_rect(left_img, Rect2i(0, 0, w, h), Vector2i(0, 0))
	out.blit_rect(right_img, Rect2i(0, 0, w, h), Vector2i(w + gap, 0))
	return out


func _pixel_diff(a: Image, b: Image) -> int:
	if a.get_size() != b.get_size():
		return -1
	var da := a.get_data()
	var db := b.get_data()
	var n := 0
	for i in range(da.size()):
		if da[i] != db[i]:
			n += 1
	return n


func _shoot_pair(scene: XBattleScene, prefix: String, size_tag: String) -> void:
	for e in scene.gauges:
		scene.gauges[e].name_timer = 3.0
		scene.gauges[e].name_alpha = 255.0
	XTianqiWeakBadges.AVOID_ENEMY_OVERLAP = false
	scene.tianqi_weak_badges.refresh_layout()
	var before := await _snap()
	before.save_png(out_dir.path_join("%s_before_%s.png" % [prefix, size_tag]))

	for e in scene.gauges:
		scene.gauges[e].name_timer = 3.0
		scene.gauges[e].name_alpha = 255.0
	XTianqiWeakBadges.AVOID_ENEMY_OVERLAP = true
	scene.tianqi_weak_badges.refresh_layout()
	var after := await _snap()
	after.save_png(out_dir.path_join("%s_after_%s.png" % [prefix, size_tag]))
	var anchors := {}
	for e in scene.tianqi_weak_badges.placed:
		if e is XEnemy:
			var it: Dictionary = scene.tianqi_weak_badges.placed[e]
			anchors[e.display_name()] = "%s(%dpx)" % [str(it.anchor), int(it.font_size)]
	print("SHOT %s_%s diff=%d anchors=%s" % [prefix, size_tag, _pixel_diff(before, after), JSON.stringify(anchors)])


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t926_badge_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XMessageBox.auto = true

	for cfg in SIZES:
		await _setup_window(int(cfg.w), int(cfg.h), bool(cfg.mobile))
		var tag := str(cfg.tag)

		# 1. T905 原现象：枯骨×4，枯骨 A 挂「受慑」
		var sc1 := await _make_tianqi_battle(144)
		_apply_n(sc1.logic, sc1.logic.enemies[0], 1)
		await _shoot_pair(sc1, "t144_repro", tag)

		# 2. 同敌 1～4 个角标（枯骨 A 挂 4 个，B/C/D 分别挂 1/2/3 个）
		_apply_n(sc1.logic, sc1.logic.enemies[0], 4)
		_apply_n(sc1.logic, sc1.logic.enemies[1], 1)
		_apply_n(sc1.logic, sc1.logic.enemies[2], 2)
		_apply_n(sc1.logic, sc1.logic.enemies[3], 3)
		await _shoot_pair(sc1, "t144_1to4", tag)

		# 3. 前踏途中不跳位对比 + 死亡与换位重排（仅在 PC 截，手机同样受同一算法控制）
		if not bool(cfg.mobile):
			var e_a: XEnemy = sc1.logic.enemies[0]
			var sp_a: XBattlerSprite = sc1.sprites[e_a]
			var img_still := await _snap()
			var rb_mid := sc1.tianqi_weak_badges.enemy_layout_rebuilds
			sp_a.position = sp_a.home + Vector2(36.0, 0.0)
			for e in sc1.gauges:
				sc1.gauges[e].name_timer = 3.0
				sc1.gauges[e].name_alpha = 255.0
			sc1.tianqi_weak_badges.refresh_layout()
			var img_step := await _snap()
			var rb_mid_after := sc1.tianqi_weak_badges.enemy_layout_rebuilds
			var cmp_step := _stitch_side_by_side(img_still, img_step)
			cmp_step.save_png(out_dir.path_join("t144_step_mid_%s.png" % tag))
			print("SHOT step_mid_%s rebuilds=%d->%d" % [tag, rb_mid, rb_mid_after])
			sp_a.position = sp_a.home
			sc1.tianqi_weak_badges.refresh_layout()

			# P3-3：技能列表开着并与角标重叠时，角标画在技能列表下面、不盖住窗口文字，且不触发重排
			var br_a := sc1.tianqi_weak_badges.badge_rect(e_a)
			var rb_list0 := sc1.tianqi_weak_badges.enemy_layout_rebuilds
			var list_entries := [
				{"text": "一夫当关", "icon": 76, "enabled": true, "reason": "", "skin_costs": [{"text": "15", "color": XUiSkin.MP, "icon": 0}], "target": "敌全体", "left": "", "desc": "怒吼震慑敌群，引导单体攻击"},
				{"text": "踏雪寻梅", "icon": 77, "enabled": true, "reason": "", "skin_costs": [{"text": "20", "color": XUiSkin.MP, "icon": 0}], "target": "敌单体", "left": "", "desc": "留下雪痕标记并造成冰属性伤害"},
				{"text": "疾风连斩", "icon": 78, "enabled": true, "reason": "", "skin_costs": [{"text": "18", "color": XUiSkin.MP, "icon": 0}], "target": "敌单体", "left": "", "desc": "连续斩击目标并附加致残"},
				{"text": "裂伤突刺", "icon": 79, "enabled": true, "reason": "", "skin_costs": [{"text": "12", "color": XUiSkin.MP, "icon": 0}], "target": "敌单体", "left": "", "desc": "撕开伤口持续流血"},
			]
			var slist := XSkinBattleSkillList.create_list(sc1.ui, list_entries, "战技", "MP 50,000")
			# 摆在与枯骨 A 右侧四角标、枯骨 C 附近明显重叠的位置，实证窗口压在角标之上
			slist.position = Vector2(br_a.position.x + 28.0, br_a.position.y - 160.0)
			sc1.list_win = slist
			for e in sc1.gauges:
				sc1.gauges[e].name_timer = 3.0
				sc1.gauges[e].name_alpha = 255.0
			sc1.tianqi_weak_badges.refresh_layout()
			var rb_list1 := sc1.tianqi_weak_badges.enemy_layout_rebuilds
			await _frames(10)
			var img_list := await _snap()
			img_list.save_png(out_dir.path_join("t144_skill_list_overlap_%s.png" % tag))
			print("SHOT skill_list_overlap_%s rebuilds=%d->%d badge_z=%d list_z=%d" % [tag, rb_list0, rb_list1, sc1.tianqi_weak_badges.z_index, slist.z_index])
			sc1.list_win = null
			slist.queue_free()
			await _frames(3)

			var e_b: XEnemy = sc1.logic.enemies[1]
			e_b.hp = 0
			e_b.add_state(1)
			sc1.sprites[e_b].visible = false
			sc1.gauges[e_b].box.visible = false
			for e in sc1.gauges:
				sc1.gauges[e].name_timer = 3.0
				sc1.gauges[e].name_alpha = 255.0
			sc1.tianqi_weak_badges.refresh_layout()
			var img_die := await _snap()
			img_die.save_png(out_dir.path_join("t144_after_death_%s.png" % tag))
			# 真换位：把 C 挪到 A 正上方（同步改 home 与 position）
			var e_c: XEnemy = sc1.logic.enemies[2]
			var new_c := sp_a.home + Vector2(30.0, -195.0)
			sc1.sprites[e_c].home = new_c
			sc1.sprites[e_c].position = new_c
			for e in sc1.gauges:
				sc1.gauges[e].name_timer = 3.0
				sc1.gauges[e].name_alpha = 255.0
			sc1.tianqi_weak_badges.refresh_layout()
			var img_swap := await _snap()
			img_swap.save_png(out_dir.path_join("t144_after_swap_%s.png" % tag))
			print("SHOT death_swap_%s diff=%d" % [tag, _pixel_diff(img_die, img_swap)])
		sc1.queue_free()
		await _frames(5)

		# 4. 大小首领混排（Troop 37 首领首席法师 + 3 护卫）
		var sc2 := await _make_tianqi_battle(37)
		for i in range(sc2.logic.enemies.size()):
			_apply_n(sc2.logic, sc2.logic.enemies[i], 2 if i == 1 else 1)
		await _shoot_pair(sc2, "t37_bossmix", tag)
		sc2.queue_free()
		await _frames(5)

		# 5. 6 敌人满员（Troop 824 神劫使×6 全部现身）
		var sc3 := await _make_tianqi_battle(824, true)
		for i in range(sc3.logic.enemies.size()):
			_apply_n(sc3.logic, sc3.logic.enemies[i], 2 if i % 2 == 0 else 1)
		await _shoot_pair(sc3, "t824_6foes", tag)
		sc3.queue_free()
		await _frames(5)

		# 6. 西游档前后画面对照（拼接左右对比图，并打印像素差与 badges 为 null）
		XUiSkin.FORCE = false
		seed(20261225)
		var xs := XState.new_game(3, 8, [9, 10])
		XState._become_current(xs)
		for a in xs.battle_members():
			a.change_level(99)
			a.param_refresh()
			a.recover_all()
		var xsc := XBattleScene.new()
		xsc.setup(144, true, false, XDB.map(5))
		for e in xsc.logic.enemies if xsc.logic != null else []:
			e.add_param(2, 1.0 - float(e.param(2)))
			e.add_param(4, 1.0 - float(e.param(4)))
		add_child(xsc)
		for i in 900:
			if xsc.inputting:
				break
			await get_tree().physics_frame
		for e in xsc.gauges:
			xsc.gauges[e].name_timer = 3.0
			xsc.gauges[e].name_alpha = 255.0
		XTianqiWeakBadges.AVOID_ENEMY_OVERLAP = false
		var x_before := await _snap()
		XTianqiWeakBadges.AVOID_ENEMY_OVERLAP = true
		var x_after := await _snap()
		var x_diff := _pixel_diff(x_before, x_after)
		var x_cmp := _stitch_side_by_side(x_before, x_after)
		x_cmp.save_png(out_dir.path_join("xiyou_compare_%s.png" % tag))
		print("SHOT xiyou_%s badges=%s pixel_diff=%d" % [tag, str(xsc.tianqi_weak_badges), x_diff])
		xsc.queue_free()
		await _frames(5)

	XPlatform.force_mobile = null
	XTianqiWeakAffix.test_entries.clear()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
