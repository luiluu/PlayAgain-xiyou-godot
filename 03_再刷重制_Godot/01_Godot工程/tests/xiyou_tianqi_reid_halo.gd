extends "res://tests/xiyou_tianqi_reid.gd"
## T925 里德六道神环专项：图标、战斗层（摆位、跟随、亮暗、演出快照、整圈闪、倒下与站起、层次）、地图层（四向前后、跟随、换向不挪、隐身、更衣）、
## 关特效省掉、普通里德和西游档没有环。规则本身由 xiyou_tianqi_reid 管，这里只查显示。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const H := preload("res://modes/xiyou/core/tianqi_reid_halo.gd")


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_reid_halo")
	XSplashScreen.shown = true
	XConfig.ensure_loaded()
	XTianqiPlaceholders.unlock_override = {183: true}
	_icons_test()
	await _battle()
	await _map()
	await _west()
	XTianqiPlaceholders.unlock_override = {}
	print("TEST_RESULT=", JSON.stringify({"name": "xiyou_tianqi_reid_halo", "passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _icons_test() -> void:
	XState.current = _state()
	var st := range(11701, 11712).map(func(i): return int(XDB.rec("States", i).iconIndex))
	check("state_icons", st == [370001, 370002, 370003, 370004, 370005, 370006, 370007, 370008, 370009, int(XDB.rec("Skills", 11708).iconIndex), 370005], st)
	var sk := range(11701, 11708).map(func(i): return int(XDB.rec("Skills", i).iconIndex))
	check("skill_icons", sk == [370001, 370002, 370003, 370004, 370005, 370006, 370006], sk)
	var seen := {}
	for i in range(370001, 370010):
		var t := XUI.icon_texture(i)
		check("icon_%d" % i, t != null and t.get_size() == Vector2(32, 32))
		if t != null:
			seen[t.atlas.get_image().get_data().hex_encode().md5_text()] = true
	check("icons_differ", seen.size() == 9, seen.size())
	check("icon_range", not H.is_icon(370000) and not H.is_icon(370010))
	check("eye_kept", int(XDB.rec("States", 2640).iconIndex) == XSukunaFx.ICON_BASE + 5)


func _party(ids: Array) -> XState:
	var s := _state()
	for id in ids:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	s.party.assign(ids)
	for i in s.battle_slots.size():
		s.set_battle_slot(i, int(ids[i]) if i < ids.size() else 0)
	for id in ids:
		s.actor(id).change_level(60)
		s.actor(id).recover_all()
	return s


## 等显示稳下来（指针转完、亮暗到位）
func _settle(h: XTianqiReidHalo) -> void:
	for i in 40:
		h._sync(0.05)


func _lv(h: XTianqiReidHalo) -> Array:
	return Array(h.levels).map(func(v): return snappedf(v, 0.01))


func _battle() -> void:
	var fx0: bool = XConfig.flag("codexScreenFx")
	XConfig._values["codexScreenFx"] = true
	var s := _party([183, 11, 13, 8])
	var b := XBattleScene.new()
	b.setup(2, true, false, {})
	add_child(b)
	await _frames(5)
	var a := s.actor(183)
	var sp: XBattlerSprite = b.sprites[a]
	var h := H.of(sp)
	check("mounted", h != null)
	if h == null:
		return
	check("only_183", b.sprites.keys().all(func(x): return is_same(x, a) or H.of(b.sprites[x]) == null))
	check("behind_body", h.get_index() < sp.sprite.get_index() and (sp.shadow == null or h.get_index() < sp.shadow.get_index()) and h.z_index == 0)
	# 定稿的比例：环高是人身的 1.3 倍，2 倍图按 0.5 画，跟身体同一个放大倍数
	check("scale", is_equal_approx(h.scale.x, 0.5 * sp.body_scale) and is_equal_approx(h.scale.y, h.scale.x), [h.scale, sp.body_scale])
	var lay: Dictionary = H.views().battle
	var top := 0.0
	var right := 0.0
	for p in lay.parts.values():
		top = minf(top, (p[5] - lay.foot[1]) * h.scale.y)
		right = maxf(right, (p[4] + p[2] - lay.foot[0]) * h.scale.x)
	for x in b.logic.actors:
		var home: Vector2 = b.sprites[x].home
		check("in_screen_%d" % x.actor_id, home.y + top > 0 and home.x + right < XBattleScene.BOX.x, [home, top, right])
	_station_test(b, sp, h, lay)
	# 每道：指针、珠子、走过的
	var d := XTianqiReid.data(a)
	for i in 6:
		d.pos = i
		d.steps = i
		d.walked = range(i)
		_settle(h)
		check("dao_%d" % i, h.target == i and h._turn == 1.0 and _lv(h) == range(6).map(func(k): return 1.0 if k == i else (snappedf(H.WALKED, 0.01) if k < i else 0.0)), _lv(h))
	# 转的途中不跳：一格要好几帧
	d.pos = 0
	d.steps = 0
	d.walked = []
	h._sync(0.05)
	check("turning", h.target == 0 and h._from == 5 and h._turn > 0.0 and h._turn < 1.0, h._turn)
	_settle(h)
	# 演出中照快照，不照已经结算完的实时状态
	d.pos = 3
	d.walked = [0, 1, 2]
	var v := b.logic.view_of(a)
	check("view_has_wheel", v.reid == XTianqiReid.wheel(a))
	b.show_views({a: v})
	d.pos = 4
	d.walked = [0, 1, 2, 3]
	_settle(h)
	check("view_first", h.target == 3 and _lv(h)[3] == 1.0, h.target)
	b.clear_views()
	_settle(h)
	check("live_after_views", h.target == 4)
	# 走满一圈：真走 _play 的事件，六颗全亮一下，再清空
	d.pos = 5
	d.walked = [0, 1, 2, 3, 4]
	d.steps = 5
	b.show_views({a: b.logic.view_of(a)})
	_settle(h)
	var logs := []
	XTianqiReid._step(a, false, logs)
	check("layer_event", logs.size() == 1 and logs[0].type == "reid_layer")
	b._play(logs)  # 没有要等的，一口气播完
	check("flash_on", h.flash_left > 0.0 and h.target == 5, [h.flash_left, h.target])
	for i in 6:
		h._sync(0.05)
	check("flash_all_lit", _lv(h) == [1.0, 1.0, 1.0, 1.0, 1.0, 1.0], _lv(h))
	_settle(h)
	check("flash_cleared", h.flash_left == 0.0 and h.target == 0 and _lv(h) == [1.0, 0.0, 0.0, 0.0, 0.0, 0.0], _lv(h))
	# 跟着走位、浮起、藏人
	sp.position += Vector2(-80, 12)
	sp.sprite.position.y = -30.0
	h._sync(0.0)
	check("follows", h.global_position.is_equal_approx(sp.sprite.global_position), [h.global_position, sp.sprite.global_position])
	sp.sprite.position.y = 0.0
	sp.set_anim_hidden(true)
	h._sync(0.0)
	check("hidden_with_body", not h.visible)
	sp.set_anim_hidden(false)
	h._sync(0.0)
	check("back_with_body", h.visible)
	sp.set_mirror(true)
	h._sync(0.0)
	check("mirror_flips_words", h._flip)
	sp.set_mirror(false)
	# 倒下隐去；演出读数说还没倒就先不隐；转世站起再亮
	var alive_view := b.logic.view_of(a)
	d.layers = 0
	a.add_state(1)
	b.show_views({a: alive_view})
	_settle(h)
	check("dead_waits_view", h.visible)
	b.clear_views()
	_settle(h)
	check("dead_hidden", not h.visible)
	a.remove_state(1)
	a.hp = a.mhp
	_settle(h)
	check("alive_shown", h.visible and h.modulate.a == 1.0)
	# 关特效、省电：呼吸光和光点都不留
	check("fx_made", h._glow != null and h._dots != null and h._dots.amount <= 6)
	XConfig._values["codexScreenFx"] = false
	h._sync(1.0)
	check("fx_off", h._glow == null and h._dots == null and h.visible)
	XConfig._values["codexScreenFx"] = true
	h._sync(1.0)
	check("fx_back", h._glow != null)
	H.ENABLED = false
	H.update_sprite(sp)
	check("switch_off", H.of(sp) == null)
	H.ENABLED = true
	await _frames(2)
	check("switch_on", H.of(sp) != null)
	XConfig._values["codexScreenFx"] = fx0
	b.queue_free()
	await _frames(3)


## 四个站位：只有「后上」往下挪，挪完「天」珠（亮着的整颗）在队伍栏下面，别的站位一点不动
func _station_test(b: XBattleScene, sp: XBattlerSprite, h: XTianqiReidHalo, lay: Dictionary) -> void:
	var skin0 = XUiSkin.FORCE
	var home0: Vector2 = sp.home
	XUiSkin.FORCE = true
	var points := XBattleLayout.actor_points(XPartyFormation.points(XPartyFormation.ROWS, 4), false)
	var panel := Rect2(XSkinSideStatus.panel_x(), 0, XSkinSideStatus.ROW_W, XSkinSideStatus.row_pos(b.logic.actors.size()).y + XSkinSideStatus.PAD_Y)
	var orb: Array = lay.parts.orb_tian_lit
	var drops := []
	for p in points:
		sp.home = p
		h._sync(0.0)
		drops.append(h.position - sp.sprite.position)
		var r := Rect2(p + h.position + (Vector2(orb[4], orb[5]) - Vector2(lay.foot[0], lay.foot[1])) * h.scale.x, Vector2(orb[2], orb[3]) * h.scale.x)
		check("orb_clear_%d" % drops.size(), not r.intersects(panel), [p, r, panel])
	check("only_back_top_drops", drops[0] == Vector2.ZERO and drops[1] == Vector2.ZERO and drops[2].y > 0.0 and drops[2].y < XTianqiReidHalo.DROP_MAX and drops[3] == Vector2.ZERO, drops)
	check("back_top_side", drops[2].x >= 15.0 and drops[2].x <= 20.0, drops)  # 「地」珠不落到头后面
	XUiSkin.FORCE = skin0
	sp.home = home0
	h._sync(0.0)
	check("drop_back", h.position == sp.sprite.position, h.position)


func _open_map(s: XState) -> XMapScene:
	for k in ["rift1", "rift2", "rift3", "rift4"]:
		(XConfig._values.codexWhisperSeen as Array).append(k)
	s.map_id = 4
	s.x = 14
	s.y = 14
	XState.current = s
	var map := XMapScene.new()
	add_child(map)
	for i in 300:
		await get_tree().process_frame
		if map.player != null and map.map_id == 4:
			break
	await _frames(5)
	return map


func _map() -> void:
	var s := _party([183, 11, 13])
	XTianqiReid.cycle_start(s)
	var map := await _open_map(s)
	var ch: MVCharacter = map.player
	var h := H.of(ch)
	check("map_leader", h != null and map.followers.all(func(f): return H.of(f) == null))
	if h == null:
		return
	_settle(h)
	check("map_start_dao", h.target == 1 and _lv(h) == [0.0, 1.0, 0.0, 0.0, 0.0, 0.0], h.target)
	var at := h.position
	for r in [[2, "front", -1], [4, "left", -1], [6, "right", -1], [8, "back", 0]]:
		ch.set_direction(r[0])
		h._sync(0.016)
		check("map_dir_%d" % r[0], h.key == r[1] and h.z_index == r[2] and h.position == at and h.scale == Vector2(0.5, 0.5), [h.key, h.z_index, h.position])
	check("map_stacked_top", ch.z_index == 0)  # 刚进图全队叠在一格：队首不沉到队友下面
	check("map_foot", at == Vector2(0, -6))
	# 走一格、换跑步姿势：环相对人一点不动
	var moved := false
	ch.move_straight(4)
	for i in 20:
		await get_tree().physics_frame
		moved = moved or ch.is_moving()
		if h.position != at:
			break
	check("map_steady", moved and h.position == at)
	ch.transparent = true
	h._sync(0.0)
	check("map_transparent", not h.visible)
	ch.transparent = false
	ch.opacity = 128
	h._sync(0.0)
	check("map_opacity", h.visible and is_equal_approx(h.modulate.a, 128 / 255.0))
	ch.opacity = 255
	# 更衣换成别人的样子：不画；换回来再画
	s.player_costume = {"characterName": "Actor2", "characterIndex": 0}
	map.refresh_party_sprites()
	check("map_costume", str(ch.pose_original) != str(s.actor(183).data().characterName) and H.of(ch) == null, ch.pose_original)
	s.player_costume = {}
	map.refresh_party_sprites()
	check("map_costume_back", H.of(ch) != null)
	# 换到跟随队列、离队
	s.party.assign([11, 183, 13])
	s.set_battle_slot(0, 11)
	s.set_battle_slot(1, 183)
	map.refresh_party_sprites()
	check("map_follower", H.of(map.player) == null and H.of(map.followers[0]) != null and H.of(map.followers[1]) == null)
	_queue_test(map)
	s.party.assign([11, 13])
	s.set_battle_slot(1, 13)
	s.set_battle_slot(2, 0)
	map.refresh_party_sprites()
	check("map_gone", ([map.player] + map.followers).all(func(c): return H.of(c) == null))
	map.queue_free()
	await _frames(3)


## 排队：前后左右都有队友时，环画在全队人物下面；背面在里德身上、仍在队友下面
func _queue_test(map: XMapScene) -> void:
	var reid: MVCharacter = map.followers[0]
	var h := H.of(reid)
	var mates := [map.player, map.followers[1]]
	var under := func() -> bool: return h.z_as_relative and mates.all(func(m): return m.visible and m.z_index > reid.z_index + h.z_index)
	for r in [[2, Vector2i(0, 1)], [4, Vector2i(-1, 0)], [6, Vector2i(1, 0)], [8, Vector2i(0, -1)]]:
		reid.locate(14, 14)
		mates[0].locate(14 + r[1].x, 14 + r[1].y)
		mates[1].locate(14 - r[1].x, 14 - r[1].y)
		reid.set_direction(r[0])
		h._sync(0.0)
		check("queue_under_%d" % r[0], under.call(), [reid.z_index, h.z_index])
		check("queue_reid_%d" % r[0], (h.z_index < 0 and reid.z_index == 0) if r[0] != 8 else h.z_index == 0)
	# 面朝上、队友在左右同一行（原地转身）也不盖
	mates[0].locate(13, 14)
	mates[1].locate(15, 14)
	h._sync(0.0)
	check("queue_back_side", under.call(), reid.z_index)
	# 队友都在下面、或叠在一格：不沉
	mates[0].locate(14, 15)
	mates[1].locate(14, 14)
	h._sync(0.0)
	check("queue_back_alone", reid.z_index == 0)
	mates[0].locate(14, 13)
	h._sync(0.0)
	check("queue_sunk", reid.z_index == -1)
	reid.set_direction(2)
	h._sync(0.0)
	check("queue_turn_back", reid.z_index == 0)
	reid.set_direction(8)
	h._sync(0.0)
	H.ENABLED = false
	H.update_map(reid)
	check("queue_unmount", H.of(reid) == null and reid.z_index == 0)
	H.ENABLED = true
	H.update_map(reid)
	mates[0].locate(14, 14)


func _west() -> void:
	var s := XState.new_game(0, 1, [])
	XState.current = s
	var b := XBattleScene.new()
	b.setup(2, true, false, {})
	add_child(b)
	await _frames(5)
	check("west_no_halo", b.sprites.values().all(func(x): return H.of(x) == null))
	check("west_view_same", b.logic.actors.all(func(x): return not b.logic.view_of(x).has("reid")))
	b.queue_free()
	await _frames(3)
	var map := await _open_map(s)
	check("west_map_none", ([map.player] + map.followers).all(func(c): return H.of(c) == null))
	map.queue_free()
	await _frames(3)
