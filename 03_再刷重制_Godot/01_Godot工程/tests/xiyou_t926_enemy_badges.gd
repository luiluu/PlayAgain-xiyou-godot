extends Node
## T926 专项（可红）：
## 1. 敌人头顶角标不能压住其他敌人的名牌、血条和脸（1～6 敌、大小首领混排、同敌 1～4 角标、死亡／换位重排、电脑／手机、西游档不变）；
## 2. P2-1：名牌右侧角标鼠标与触屏点击均可选中所属敌人，且与别敌精灵重叠时优先以角标所属为准；
## 3. P2-2：按站位原点 home 布局，前踏／受击抖动／镜头推拉只平移不重排，六敌单次重排 < 4ms；
## 4. P3-1：安全区坐标除以镜头缩放；P3-2：我方带角标角色走动与指令环变化不触发敌人重排。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

const TEAM := [15, 18, 49, 55]
const TEAM_WITH_ACTOR_BADGE := [14, 15, 18, 49]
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


func _make_tianqi_scene(troop_id: int, reveal_all := false, team := TEAM) -> XBattleScene:
	seed(20261225)
	var s := XTianqi.start_new_game(3, "jianxian", team)
	XTianqi.take_pending()
	for id in team:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	s.map_id = 4
	XState._become_current(s)
	for id in team:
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
	if n >= 1 and s.actor(15) != null:
		XTianqiWeakAffix.mark_guide(lg, e, s.actor(15), "w15")
	if n >= 2 and s.actor(18) != null:
		XTianqiWeakMarks.put(lg, s.actor(18), "w18", e, 3)
	if n >= 3 and s.actor(49) != null:
		XTianqiWeakMarks.put(lg, s.actor(49), "w49", e, 2)
	if n >= 4 and s.actor(55) != null:
		XTianqiWeakMarks.put(lg, s.actor(55), "w55", e, 2)


## 独立照 XBattleScene._paint_enemy / XSkin2C / XSkinEnemyHp 算出的名牌与血条矩形（避免只信组件自己的算法）
func _independent_name_rect(e: XEnemy, s: XBattlerSprite, font: Font) -> Rect2:
	var pos := XTianqiWeakBadges.enemy_anchor_pos(s)
	var ox := pos.x - 320.0
	var oy := pos.y - 27.0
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
	var pos := XTianqiWeakBadges.enemy_anchor_pos(s)
	var ox := pos.x - 320.0
	var oy := pos.y - 27.0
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
		face_rects[e] = XTianqiWeakBadges.enemy_face_rect(s, XTianqiWeakBadges.sprite_visual_rect(s, XTianqiWeakBadges.enemy_anchor_pos(s)))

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
		var own_union := XTianqiWeakBadges.sprite_visual_rect(s, XTianqiWeakBadges.enemy_anchor_pos(s)).merge(name_rects[e])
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
	var e_c: XEnemy = sc144.logic.enemies[2]
	_apply_n_badges(sc144.logic, e_a, 1)
	_verify_layout("t144_repro_fixed", sc144)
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

	# 3. P2-1：点名牌右侧角标选中所属敌人（鼠标＋触屏＋与别敌图重叠时以角标所属为准）
	var br_a := sc144.tianqi_weak_badges.badge_rect(e_a)
	var click_pt: Vector2 = sc144.fx.get_transform() * br_a.get_center()
	sc144._target_mode = "enemy"
	sc144._target_pool = sc144.logic.alive(sc144.logic.enemies)
	var picked_list: Array = []
	sc144._picked.connect(func(v): picked_list.append(v))
	# 3a 鼠标悬停 + 鼠标左键点击角标右侧（原 _nearest_target 距离超上限返回 null）
	var mv := InputEventMouseMotion.new()
	mv.position = click_pt
	sc144._gui_input(mv)
	_check("p2_1_mouse_hover_right_badge", sc144._hover == e_a, [sc144._hover, e_a, br_a, click_pt])
	picked_list.clear()
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = click_pt
	sc144._gui_input(mb)
	_check("p2_1_mouse_click_right_badge", not picked_list.is_empty() and picked_list[-1] == e_a, [picked_list, br_a, click_pt])
	# 3b 触屏点击角标右侧
	picked_list.clear()
	XPlatform.force_mobile = true
	var te := InputEventScreenTouch.new()
	te.pressed = true
	te.position = click_pt
	sc144._gui_input(te)
	_check("p2_1_touch_click_right_badge", not picked_list.is_empty() and picked_list[-1] == e_a, [picked_list, br_a, click_pt])
	# 3c 和别的敌人图重叠时（把枯骨 C 的精灵中心挪到正好压在枯骨 A 角标点击点后面），以角标所属枯骨 A 为准
	var keep_c_pos: Vector2 = sc144.sprites[e_c].position
	var sp_c: XBattlerSprite = sc144.sprites[e_c]
	sp_c.position = br_a.get_center() + Vector2(0.0, sp_c.height() * 0.5)
	picked_list.clear()
	sc144._gui_input(mb)
	var mouse_overlap_ok: bool = not picked_list.is_empty() and picked_list[-1] == e_a
	picked_list.clear()
	sc144._gui_input(te)
	var touch_overlap_ok: bool = not picked_list.is_empty() and picked_list[-1] == e_a
	_check("p2_1_overlap_badge_owner_wins_mouse", mouse_overlap_ok, picked_list)
	_check("p2_1_overlap_badge_owner_wins_touch", touch_overlap_ok, picked_list)
	sp_c.position = keep_c_pos
	# 3d P3-3：角标画在指令环／技能列表／弹窗之下，且被窗口盖住时不抢点选、也不触发敌人重排
	var erb_win0 := sc144.tianqi_weak_badges.enemy_layout_rebuilds
	var fake_entries := [
		{"text": "重斩", "icon": 76, "enabled": true, "reason": "", "skin_costs": [{"text": "10", "color": XUiSkin.MP, "icon": 0}], "target": "敌单体", "left": "", "desc": "强力劈砍一名敌人"},
		{"text": "横扫", "icon": 77, "enabled": true, "reason": "", "skin_costs": [{"text": "20", "color": XUiSkin.MP, "icon": 0}], "target": "敌全体", "left": "", "desc": "横扫场上的全部敌人"},
		{"text": "破甲", "icon": 78, "enabled": true, "reason": "", "skin_costs": [{"text": "15", "color": XUiSkin.MP, "icon": 0}], "target": "敌单体", "left": "", "desc": "削弱敌人的防御"},
	]
	var slist := XSkinBattleSkillList.create_list(sc144.ui, fake_entries, "战技", "MP 50000")
	slist.position = Vector2(click_pt.x - 40.0, click_pt.y - 60.0)
	sc144.list_win = slist
	await _frames(2)
	sc144.tianqi_weak_badges.refresh_layout()
	var erb_win1 := sc144.tianqi_weak_badges.enemy_layout_rebuilds
	var fx_before_ui := sc144.fx.get_index() < sc144.ui.get_index()
	var z_below_ui := sc144.tianqi_weak_badges.z_index <= 0 and sc144.tianqi_weak_badges.z_index < slist.z_index
	_check("p3_3_badge_below_ui_windows", fx_before_ui and z_below_ui, [sc144.fx.get_index(), sc144.ui.get_index(), sc144.tianqi_weak_badges.z_index, slist.z_index])
	_check("p3_3_window_open_zero_enemy_rebuild", erb_win1 == erb_win0, [erb_win0, erb_win1])
	var hit_covered := sc144.tianqi_weak_badges.enemy_at_point(click_pt, sc144._target_pool)
	_check("p3_3_covered_by_list_no_steal_click", hit_covered == null, [hit_covered, click_pt, slist.get_global_rect()])
	# 也测弹窗（help_card）盖住时同样不抢点选，关掉后立刻恢复点选
	slist.visible = false
	sc144.list_win = null
	slist.queue_free()
	var pop := XHelpCard.new()
	pop.visible = true
	pop.size = Vector2(200.0, 120.0)
	pop.position = Vector2(click_pt.x - 40.0, click_pt.y - 40.0)
	sc144.ui.add_child(pop)
	var old_help := sc144.help_card
	sc144.help_card = pop
	await _frames(1)
	var hit_pop := sc144.tianqi_weak_badges.enemy_at_point(click_pt, sc144._target_pool)
	_check("p3_3_covered_by_popup_no_steal_click", hit_pop == null, [hit_pop, click_pt, pop.get_global_rect()])
	sc144.help_card = old_help
	pop.queue_free()
	await _frames(1)
	_check("p3_3_uncovered_restores_click", sc144.tianqi_weak_badges.enemy_at_point(click_pt, sc144._target_pool) == e_a)
	XPlatform.force_mobile = null
	sc144._target_mode = ""

	# 4. P2-2：静止帧不重算 + 前踏／受击抖动／镜头推拉只平移不重排（不跳位）
	sc144.tianqi_weak_badges.refresh_layout()
	var rb_before := sc144.tianqi_weak_badges.enemy_layout_rebuilds
	for i in 60:
		sc144.tianqi_weak_badges._process(1.0 / 60.0)
	_check("no_per_frame_relayout", sc144.tianqi_weak_badges.enemy_layout_rebuilds == rb_before, [rb_before, sc144.tianqi_weak_badges.enemy_layout_rebuilds])
	_check("no_badge_child_anim", sc144.tianqi_weak_badges.get_child_count() == 0, sc144.tianqi_weak_badges.get_child_count())

	# 4a 前踏途中（真 step + 轮询）：0 次重排、角标精确跟随平移、邻居纹丝不动
	var rect_a0 := sc144.tianqi_weak_badges.badge_rect(e_a)
	var rect_b0 := sc144.tianqi_weak_badges.badge_rect(e_b)
	var sp_a: XBattlerSprite = sc144.sprites[e_a]
	var rb_step := sc144.tianqi_weak_badges.enemy_layout_rebuilds
	for dx in [16.0, 32.0, 48.0, 24.0, 0.0]:
		sp_a.position = sp_a.home + Vector2(dx, 0.0)
		sc144.tianqi_weak_badges._process(XTianqiWeakBadges.POLL + 0.01)
		var cur_a := sc144.tianqi_weak_badges.badge_rect(e_a)
		var expected_a := Rect2(rect_a0.position + Vector2(dx, 0.0), rect_a0.size)
		if not cur_a.position.is_equal_approx(expected_a.position):
			_check("p2_2_step_follow_exact_dx%d" % int(dx), false, [cur_a, expected_a])
	_check("p2_2_step_zero_relayout", sc144.tianqi_weak_badges.enemy_layout_rebuilds == rb_step, [rb_step, sc144.tianqi_weak_badges.enemy_layout_rebuilds])
	_check("p2_2_step_neighbor_still", sc144.tianqi_weak_badges.badge_rect(e_b).is_equal_approx(rect_b0), [sc144.tianqi_weak_badges.badge_rect(e_b), rect_b0])
	# 真实调用 sprite.step(true) 与 step(false) 走完整个 tween 动画并反复 poll
	var rb_real_step := sc144.tianqi_weak_badges.enemy_layout_rebuilds
	sp_a.step(true)
	for i in 16:
		sc144.tianqi_weak_badges._process(0.05)
		await get_tree().process_frame
	sp_a.step(false)
	for i in 16:
		sc144.tianqi_weak_badges._process(0.05)
		await get_tree().process_frame
	sp_a.position = sp_a.home
	_check("p2_2_real_step_zero_relayout", sc144.tianqi_weak_badges.enemy_layout_rebuilds == rb_real_step, [rb_real_step, sc144.tianqi_weak_badges.enemy_layout_rebuilds])

	# 4b 受击抖动：0 次重排且同步平移
	var rb_shake := sc144.tianqi_weak_badges.enemy_layout_rebuilds
	var shake_follow_ok := true
	for off in [Vector2(-10.0, 3.0), Vector2(8.0, -4.0), Vector2(-6.0, 2.0), Vector2.ZERO]:
		sp_a.position = sp_a.home + off
		sc144.tianqi_weak_badges._process(XTianqiWeakBadges.POLL + 0.01)
		if not sc144.tianqi_weak_badges.badge_rect(e_a).position.is_equal_approx(rect_a0.position + off):
			shake_follow_ok = false
	_check("p2_2_shake_zero_relayout_and_follow", sc144.tianqi_weak_badges.enemy_layout_rebuilds == rb_shake and shake_follow_ok, [rb_shake, sc144.tianqi_weak_badges.enemy_layout_rebuilds, shake_follow_ok])

	# 4c 镜头推拉缩放：0 次重排
	var rb_cam := sc144.tianqi_weak_badges.enemy_layout_rebuilds
	var keep_fx_pos := sc144.fx.position
	var keep_fx_scale := sc144.fx.scale
	sc144.fx.scale = Vector2(1.35, 1.35)
	sc144.fx.position = sc144._origin + Vector2(-90.0, -45.0)
	sc144.tianqi_weak_badges.refresh_layout()
	_check("p2_2_camera_zoom_zero_relayout", sc144.tianqi_weak_badges.enemy_layout_rebuilds == rb_cam, [rb_cam, sc144.tianqi_weak_badges.enemy_layout_rebuilds])
	# 镜头缩放下点击角标依然精准命中
	var zoomed_click: Vector2 = sc144.fx.get_transform() * sc144.tianqi_weak_badges.badge_rect(e_a).get_center()
	_check("p2_1_camera_zoom_hit", sc144.tianqi_weak_badges.enemy_at_point(zoomed_click, sc144.logic.enemies) == e_a, [zoomed_click])
	sc144.fx.position = keep_fx_pos
	sc144.fx.scale = keep_fx_scale

	# 5. 真正换位（home 改变）后重排
	var pos_a: Vector2 = sc144.sprites[e_a].home
	var pos_b: Vector2 = sc144.sprites[e_b].home
	var rb_swap := sc144.tianqi_weak_badges.enemy_layout_rebuilds
	sc144.sprites[e_a].home = pos_b
	sc144.sprites[e_a].position = pos_b
	sc144.sprites[e_b].home = pos_a
	sc144.sprites[e_b].position = pos_a
	sc144.tianqi_weak_badges.refresh_layout()
	_check("swap_triggers_relayout", sc144.tianqi_weak_badges.enemy_layout_rebuilds > rb_swap, [rb_swap, sc144.tianqi_weak_badges.enemy_layout_rebuilds])
	_verify_layout("t144_after_swap", sc144)
	sc144.sprites[e_a].home = pos_a
	sc144.sprites[e_a].position = pos_a
	sc144.sprites[e_b].home = pos_b
	sc144.sprites[e_b].position = pos_b
	sc144.tianqi_weak_badges.refresh_layout()

	# 6. 敌人死亡后重排（枯骨 B 阵亡后，枯骨 A 空间释放并重排；再让枯骨 A 阵亡，其角标消失）
	var rb_die := sc144.tianqi_weak_badges.enemy_layout_rebuilds
	e_b.hp = 0
	e_b.add_state(1)
	sc144.tianqi_weak_badges.refresh_layout()
	_check("death_triggers_relayout", sc144.tianqi_weak_badges.enemy_layout_rebuilds > rb_die, [rb_die, sc144.tianqi_weak_badges.enemy_layout_rebuilds])
	_check("dead_enemy_badge_gone", not sc144.tianqi_weak_badges.shown.has(e_b) and not sc144.tianqi_weak_badges.badge_rect(e_b).has_area())
	_verify_layout("t144_after_b_death", sc144)
	e_a.hp = 0
	e_a.add_state(1)
	sc144.tianqi_weak_badges.refresh_layout()
	_check("dead_a_badge_gone", not sc144.tianqi_weak_badges.shown.has(e_a) and not sc144.tianqi_weak_badges.badge_rect(e_a).has_area())
	await _cleanup_scene(sc144)

	# 7. P3-1：安全区坐标除以镜头缩放（纯换算 + 缩放父节点实测）
	var mapped := XTianqiWeakBadges.screen_rect_to_field(Rect2(160.0, 80.0, 1280.0, 640.0), Vector2(160.0, 0.0), Vector2(2.0, 2.0))
	_check("p3_1_screen_rect_div_scale", mapped.is_equal_approx(Rect2(0.0, 40.0, 640.0, 320.0)), mapped)
	var zoom_holder := Node2D.new()
	zoom_holder.position = Vector2(100.0, 40.0)
	zoom_holder.scale = Vector2(2.0, 2.0)
	add_child(zoom_holder)
	var probe_badges := XTianqiWeakBadges.new()
	zoom_holder.add_child(probe_badges)
	var zbounds := probe_badges._play_bounds()
	var safe_ref := XSkin4A.safe_rect(probe_badges)
	var exp_w := safe_ref.size.x / 2.0
	_check("p3_1_play_bounds_div_scale", absf(zbounds.size.x - exp_w) <= 1.0, [zbounds, exp_w])
	zoom_holder.queue_free()
	await _frames(2)

	# 8. P3-2：我方带角标角色走动与指令环变化不触发敌人重排
	var sc_p32 := _make_tianqi_scene(144, false, TEAM_WITH_ACTOR_BADGE)
	await _frames(4)
	var a14: XActor = sc_p32.logic.state.actor(14)
	XTianqiWeakAffix.stock(sc_p32.logic, a14, "w14").left = 2  # 拖刀（我方头顶角标）
	_apply_n_badges(sc_p32.logic, sc_p32.logic.enemies[0], 3)
	sc_p32.tianqi_weak_badges.refresh_layout()
	var erb0 := sc_p32.tianqi_weak_badges.enemy_layout_rebuilds
	var arb0 := sc_p32.tianqi_weak_badges.actor_layout_rebuilds
	var sp_a14: XBattlerSprite = sc_p32.sprites[a14]
	sp_a14.position += Vector2(-48.0, 0.0)
	sc_p32.tianqi_weak_badges.refresh_layout()
	var arb1 := sc_p32.tianqi_weak_badges.actor_layout_rebuilds
	var erb1 := sc_p32.tianqi_weak_badges.enemy_layout_rebuilds
	sc_p32.tianqi_weak_badges.blockers = func(): return [Rect2(sp_a14.position.x - 40.0, sp_a14.position.y - 120.0, 60.0, 32.0)]
	sc_p32.tianqi_weak_badges.refresh_layout()
	var arb2 := sc_p32.tianqi_weak_badges.actor_layout_rebuilds
	var erb2 := sc_p32.tianqi_weak_badges.enemy_layout_rebuilds
	_check("p3_2_actor_move_only_rebuilds_actor", arb1 > arb0 and arb2 > arb1, [arb0, arb1, arb2])
	_check("p3_2_actor_move_zero_enemy_rebuild", erb1 == erb0 and erb2 == erb0, [erb0, erb1, erb2])
	await _cleanup_scene(sc_p32)

	# 9. 1、2、3、5、6 个敌人 + 大小首领混排全覆盖 + P2-2 六敌单次重排 < 4ms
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
		if str(fm[0]) == "foes_6_mob":
			# P3-4：墙钟耗时仅打印参考（避免云端慢机偶发红），改用确定性次数断言把关（重排次数、试排次数、变体次数）
			var rb_2b_0 := sc.tianqi_weak_badges.enemy_layout_rebuilds
			sc.tianqi_weak_badges._enemy_sig = ""
			sc.tianqi_weak_badges.refresh_layout()
			var rb_2b_delta := sc.tianqi_weak_badges.enemy_layout_rebuilds - rb_2b_0
			var evals_2b := sc.tianqi_weak_badges.last_enemy_evals
			var vars_2b := sc.tianqi_weak_badges.last_enemy_variants
			var bt: Array = []
			for k in 15:
				sc.tianqi_weak_badges._enemy_sig = ""
				var t0 := Time.get_ticks_usec()
				sc.tianqi_weak_badges.refresh_layout()
				bt.append(float(Time.get_ticks_usec() - t0) / 1000.0)
			bt.sort()
			print("BENCH_6FOES_2B min=%.2fms med=%.2fms max=%.2fms evals=%d variants=%d" % [bt[0], bt[7], bt[-1], evals_2b, vars_2b])
			_check("p3_4_6foes_2b_rebuild_once", rb_2b_delta == 1, rb_2b_delta)
			_check("p3_4_6foes_2b_eval_budget", evals_2b > 0 and evals_2b <= 200 and vars_2b <= 12, [evals_2b, vars_2b])
			for i in range(sc.logic.enemies.size()):
				_apply_n_badges(sc.logic, sc.logic.enemies[i], 4 if i % 2 == 0 else 2)
			sc.tianqi_weak_badges.refresh_layout()
			var rb_4b_0 := sc.tianqi_weak_badges.enemy_layout_rebuilds
			sc.tianqi_weak_badges._enemy_sig = ""
			sc.tianqi_weak_badges.refresh_layout()
			var rb_4b_delta := sc.tianqi_weak_badges.enemy_layout_rebuilds - rb_4b_0
			var evals_4b := sc.tianqi_weak_badges.last_enemy_evals
			var vars_4b := sc.tianqi_weak_badges.last_enemy_variants
			var bt4: Array = []
			for k in 15:
				sc.tianqi_weak_badges._enemy_sig = ""
				var t0 := Time.get_ticks_usec()
				sc.tianqi_weak_badges.refresh_layout()
				bt4.append(float(Time.get_ticks_usec() - t0) / 1000.0)
			bt4.sort()
			print("BENCH_6FOES_4B min=%.2fms med=%.2fms max=%.2fms evals=%d variants=%d" % [bt4[0], bt4[7], bt4[-1], evals_4b, vars_4b])
			_check("p3_4_6foes_4b_rebuild_once", rb_4b_delta == 1, rb_4b_delta)
			_check("p3_4_6foes_4b_eval_budget", evals_4b > 0 and evals_4b <= 360 and vars_4b <= 16, [evals_4b, vars_4b])
		await _cleanup_scene(sc)

	# 10. 手机模式（XPlatform.force_mobile = true）验证
	XPlatform.force_mobile = true
	var sc_mob := _make_tianqi_scene(144)
	await _frames(4)
	for i in range(sc_mob.logic.enemies.size()):
		_apply_n_badges(sc_mob.logic, sc_mob.logic.enemies[i], mini(4, i + 1))
	_verify_layout("mobile_t144", sc_mob)
	await _cleanup_scene(sc_mob)
	XPlatform.force_mobile = null

	# 11. 西游档不受影响：不创建 XTianqiWeakBadges
	XUiSkin.FORCE = false
	var xs := XState.new_game(3, 8, [9, 10])
	XState._become_current(xs)
	var xsc := XBattleScene.new()
	xsc.setup(144, true, false, XDB.map(5))
	add_child(xsc)
	await _frames(4)
	_check("xiyou_save_no_badges", xsc.tianqi_weak_badges == null and XTianqiWeakBadges.make(xsc.logic, func(): return xsc.sprites) == null)
	await _cleanup_scene(xsc)

	# 12. 原有 clear_shift 行为兼容
	var bx := Rect2(100, 100, 80, 26)
	_check("clear_shift_compat", XTianqiWeakBadges.clear_shift(bx, [Rect2(60, 95, 60, 32)]) == 24.0 and XTianqiWeakBadges.clear_shift(bx, [Rect2(0, 0, 500, 500)]) == 0.0)

	XTianqiWeakAffix.test_entries.clear()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", "" if r.passed else JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
