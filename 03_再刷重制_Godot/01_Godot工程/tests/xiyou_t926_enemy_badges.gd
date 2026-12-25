extends Node
## T926 专项（可红）：敌人头顶角标不能压住其他敌人的名牌、血条和脸；
## 覆盖：1～6 敌人、大小首领混排、同敌 1～4 个角标、敌人死亡与换位重排、静止帧不重算布局、电脑／手机安全区、西游档不受影响。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

const TEAM := [15, 18, 49, 55]
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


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


func _make_tianqi_scene(troop_id: int, reveal_all := false) -> XBattleScene:
	seed(20261225)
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
	return scene


func _apply_n_badges(lg: XBattleLogic, e: XEnemy, n: int) -> void:
	var s: XState = lg.state
	if n >= 1:
		XTianqiWeakAffix.mark_guide(lg, e, s.actor(15), "w15")
	if n >= 2:
		XTianqiWeakMarks.put(lg, s.actor(18), "w18", e, 3)
	if n >= 3:
		XTianqiWeakMarks.put(lg, s.actor(49), "w49", e, 2)
	if n >= 4:
		XTianqiWeakMarks.put(lg, s.actor(55), "w55", e, 2)


## 独立照 XBattleScene._paint_enemy / XSkin2C / XSkinEnemyHp 算出的名牌与血条矩形（避免只信组件自己的算法）
func _independent_name_rect(e: XEnemy, s: XBattlerSprite, font: Font) -> Rect2:
	var ox := s.position.x - 320.0
	var oy := s.position.y - 27.0
	var fs := XFontScale.size(XEnemyStateIcon.NAME_SIZE)
	var nw := font.get_string_size(e.display_name(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var w := (XSkin2C.ENEMY_NAME_LEAD + nw) if XSkin2C.names_on() else nw
	var x0 := 320.0 - w * 0.5
	var pad := roundf(18.0 * 0.55) if XSkin4A.text_on() else 2.0
	var top := 26.0 - 18.0 * 0.98 if XSkin4A.text_on() else 4.0
	var h := roundf(18.0 * 1.35) if XSkin4A.text_on() else 30.0
	return Rect2(ox + x0 - pad, oy + top, w + pad * 2.0, h)


func _independent_hp_rect(scene: XBattleScene, e: XEnemy, s: XBattlerSprite) -> Rect2:
	if not XBossHpBar.small_gauge_visible(e):
		return Rect2()
	var ox := s.position.x - 320.0
	var oy := s.position.y - 27.0
	if XSkinEnemyHp.on():
		if scene.boss_hp != null and scene.boss_hp.is_meter(e):
			return Rect2()
		var w := XSkinEnemyHp.bar_width(s.width())
		var top_y := XSkinEnemyHp.bar_top(s.height())
		return Rect2(ox + roundf(320.0 - w * 0.5), oy + top_y, w, XSkinEnemyHp.H)
	var w := maxf(XBattleScene.ENEMY_GAUGE_W, s.width())
	return Rect2(ox + 320.0 - w * 0.5, oy + 11.0, w, 36.0)


func _verify_layout(tag: String, scene: XBattleScene) -> void:
	var badges := scene.tianqi_weak_badges
	if badges == null:
		_check(tag + "_exists", false, "tianqi_weak_badges is null")
		return
	badges.refresh_layout()
	var font := XUI.font()
	var alive_enemies: Array = []
	var name_rects := {}
	var hp_rects := {}
	var face_rects := {}
	for e in scene.logic.enemies:
		if e == null or e.is_dead() or e.hidden:
			continue
		var s: XBattlerSprite = scene.sprites.get(e)
		if s == null or not is_instance_valid(s) or not s.visible:
			continue
		alive_enemies.append(e)
		name_rects[e] = _independent_name_rect(e, s, font)
		hp_rects[e] = _independent_hp_rect(scene, e, s)
		face_rects[e] = XTianqiWeakBadges.enemy_face_rect(s)

	var badged: Array = []
	for e in alive_enemies:
		if badges.shown.has(e):
			badged.append(e)

	var hits_other_name := []
	var hits_other_hp := []
	var hits_other_face := []
	var hits_self_ui := []
	var hits_peer_badge := []
	var too_small := []
	var too_far := []
	var empty_rect := []

	for e in badged:
		var br := badges.badge_rect(e)
		if not br.has_area():
			empty_rect.append(e.display_name())
			continue
		var item: Dictionary = badges.placed[e]
		if int(item.font_size) < XTianqiWeakBadges.MIN_FONT_SIZE:
			too_small.append([e.display_name(), item.font_size])
		var s: XBattlerSprite = scene.sprites[e]
		var own_union := XTianqiWeakBadges.sprite_visual_rect(s).merge(name_rects[e])
		if hp_rects[e].has_area():
			own_union = own_union.merge(hp_rects[e])
		var d_self := XTianqiWeakBadges._rect_dist(br, own_union)
		if d_self > XTianqiWeakBadges.MAX_OWNER_DIST + 0.5:
			too_far.append([e.display_name(), snappedf(d_self, 0.1), item.anchor])
		if br.intersects(name_rects[e]) or (hp_rects[e].has_area() and br.intersects(hp_rects[e])):
			hits_self_ui.append([e.display_name(), br, name_rects[e], hp_rects[e]])
		for o in alive_enemies:
			if o == e:
				continue
			if br.intersects(name_rects[o]):
				hits_other_name.append([e.display_name(), "->", o.display_name(), br, name_rects[o]])
			if hp_rects[o].has_area() and br.intersects(hp_rects[o]):
				hits_other_hp.append([e.display_name(), "->", o.display_name(), br, hp_rects[o]])
			if face_rects[o].has_area() and br.intersects(face_rects[o]):
				hits_other_face.append([e.display_name(), "->", o.display_name(), br, face_rects[o]])
		for o in badged:
			if o == e or o.get_instance_id() < e.get_instance_id():
				continue
			var obr := badges.badge_rect(o)
			if obr.has_area() and br.intersects(obr):
				hits_peer_badge.append([e.display_name(), "<->", o.display_name(), br, obr])

	_check(tag + "_non_empty", empty_rect.is_empty() and not badged.is_empty(), {"badged": badged.size(), "empty": empty_rect})
	_check(tag + "_no_other_name", hits_other_name.is_empty(), hits_other_name)
	_check(tag + "_no_other_hp", hits_other_hp.is_empty(), hits_other_hp)
	_check(tag + "_no_other_face", hits_other_face.is_empty(), hits_other_face)
	_check(tag + "_no_self_name_hp", hits_self_ui.is_empty(), hits_self_ui)
	_check(tag + "_no_peer_badge", hits_peer_badge.is_empty(), hits_peer_badge)
	_check(tag + "_readable_font", too_small.is_empty(), too_small)
	_check(tag + "_close_to_owner", too_far.is_empty(), too_far)


func _cleanup_scene(scene: XBattleScene) -> void:
	if scene != null and is_instance_valid(scene):
		scene.queue_free()
	await _frames(3)


func _run() -> void:
	TestEnv.isolate("xiyou_t926_enemy_badges")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XMessageBox.auto = true
	XUiSkin.FORCE = true

	# 1. T905 原现象复现（敌群 144 深渊枯骨×4，枯骨 A 挂「受慑」）：验证修复有效 + 撤掉修复确实相交（可红）
	var sc144 := _make_tianqi_scene(144)
	await _frames(4)
	var e_a: XEnemy = sc144.logic.enemies[0]
	var e_b: XEnemy = sc144.logic.enemies[1]
	_apply_n_badges(sc144.logic, e_a, 1)
	_verify_layout("t144_repro_fixed", sc144)
	# 验证关闭开关（撤掉修复）时确实会压住枯骨 B 名牌
	XTianqiWeakBadges.AVOID_ENEMY_OVERLAP = false
	sc144.tianqi_weak_badges.refresh_layout()
	var legacy_br := sc144.tianqi_weak_badges.badge_rect(e_a)
	var b_name := _independent_name_rect(e_b, sc144.sprites[e_b], XUI.font())
	var b_hp := _independent_hp_rect(sc144, e_b, sc144.sprites[e_b])
	_check("t144_legacy_would_overlap", legacy_br.intersects(b_name) or (b_hp.has_area() and legacy_br.intersects(b_hp)), [legacy_br, b_name, b_hp])
	XTianqiWeakBadges.AVOID_ENEMY_OVERLAP = true
	sc144.tianqi_weak_badges.refresh_layout()

	# 2. 同一敌人 1～4 个角标（逐步叠加到枯骨 A，以及 4 敌全部挂 1～4 个角标）
	for cnt in [2, 3, 4]:
		_apply_n_badges(sc144.logic, e_a, cnt)
		_verify_layout("t144_a_%d_badges" % cnt, sc144)
	for i in range(sc144.logic.enemies.size()):
		_apply_n_badges(sc144.logic, sc144.logic.enemies[i], mini(4, i + 1))
	_verify_layout("t144_all_1to4_badges", sc144)

	# 3. 静止帧不重复算布局（连续 60 帧 = 1 秒 = 10 次 POLL 周期）
	sc144.tianqi_weak_badges.refresh_layout()
	var rb_before := sc144.tianqi_weak_badges.layout_rebuilds
	for i in 60:
		sc144.tianqi_weak_badges._process(1.0 / 60.0)
	_check("no_per_frame_relayout", sc144.tianqi_weak_badges.layout_rebuilds == rb_before, [rb_before, sc144.tianqi_weak_badges.layout_rebuilds])
	_check("no_badge_child_anim", sc144.tianqi_weak_badges.get_child_count() == 0, sc144.tianqi_weak_badges.get_child_count())

	# 4. 换位后重排（互换前排枯骨 A 与后排枯骨 B 的位置）
	var pos_a: Vector2 = sc144.sprites[e_a].position
	var pos_b: Vector2 = sc144.sprites[e_b].position
	var rb_swap := sc144.tianqi_weak_badges.layout_rebuilds
	sc144.sprites[e_a].position = pos_b
	sc144.sprites[e_b].position = pos_a
	sc144.tianqi_weak_badges.refresh_layout()
	_check("swap_triggers_relayout", sc144.tianqi_weak_badges.layout_rebuilds > rb_swap, [rb_swap, sc144.tianqi_weak_badges.layout_rebuilds])
	_verify_layout("t144_after_swap", sc144)
	# 换回原位
	sc144.sprites[e_a].position = pos_a
	sc144.sprites[e_b].position = pos_b
	sc144.tianqi_weak_badges.refresh_layout()

	# 5. 敌人死亡后重排（枯骨 B 阵亡后，枯骨 A 空间释放并重排；再让枯骨 A 阵亡，其角标消失）
	var rb_die := sc144.tianqi_weak_badges.layout_rebuilds
	e_b.hp = 0
	e_b.add_state(1)
	sc144.tianqi_weak_badges.refresh_layout()
	_check("death_triggers_relayout", sc144.tianqi_weak_badges.layout_rebuilds > rb_die, [rb_die, sc144.tianqi_weak_badges.layout_rebuilds])
	_check("dead_enemy_badge_gone", not sc144.tianqi_weak_badges.shown.has(e_b) and not sc144.tianqi_weak_badges.badge_rect(e_b).has_area())
	_verify_layout("t144_after_b_death", sc144)
	e_a.hp = 0
	e_a.add_state(1)
	sc144.tianqi_weak_badges.refresh_layout()
	_check("dead_a_badge_gone", not sc144.tianqi_weak_badges.shown.has(e_a) and not sc144.tianqi_weak_badges.badge_rect(e_a).has_area())
	await _cleanup_scene(sc144)

	# 6. 1、2、3、5、6 个敌人 + 大小首领混排全覆盖
	var formations := [
		["foes_1_boss", 4, false, 2],
		["foes_2_stack", 345, false, 2],
		["foes_3_mob", 2, false, 2],
		["foes_5_mob", 394, false, 2],
		["foes_6_mob", 824, true, 2],
		["mix_boss_3", 20, false, 2],
		["mix_boss_4", 37, false, 2],
		["mix_boss_4b", 167, false, 3],
	]
	for fm in formations:
		var sc := _make_tianqi_scene(int(fm[1]), bool(fm[2]))
		await _frames(4)
		for i in range(sc.logic.enemies.size()):
			_apply_n_badges(sc.logic, sc.logic.enemies[i], mini(4, int(fm[3]) if i % 2 == 0 else 1))
		_verify_layout(str(fm[0]), sc)
		await _cleanup_scene(sc)

	# 7. 手机模式（XPlatform.force_mobile = true）验证
	XPlatform.force_mobile = true
	var sc_mob := _make_tianqi_scene(144)
	await _frames(4)
	for i in range(sc_mob.logic.enemies.size()):
		_apply_n_badges(sc_mob.logic, sc_mob.logic.enemies[i], mini(4, i + 1))
	_verify_layout("mobile_t144", sc_mob)
	await _cleanup_scene(sc_mob)
	XPlatform.force_mobile = null

	# 8. 西游档不受影响：不创建 XTianqiWeakBadges
	XUiSkin.FORCE = false
	var xs := XState.new_game(3, 8, [9, 10])
	XState._become_current(xs)
	var xsc := XBattleScene.new()
	xsc.setup(144, true, false, XDB.map(5))
	add_child(xsc)
	await _frames(4)
	_check("xiyou_save_no_badges", xsc.tianqi_weak_badges == null and XTianqiWeakBadges.make(xsc.logic, func(): return xsc.sprites) == null)
	await _cleanup_scene(xsc)

	# 9. 原有 clear_shift 行为兼容
	var bx := Rect2(100, 100, 80, 26)
	_check("clear_shift_compat", XTianqiWeakBadges.clear_shift(bx, [Rect2(60, 95, 60, 32)]) == 24.0 and XTianqiWeakBadges.clear_shift(bx, [Rect2(0, 0, 500, 500)]) == 0.0)

	XTianqiWeakAffix.test_entries.clear()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", "" if r.passed else JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
