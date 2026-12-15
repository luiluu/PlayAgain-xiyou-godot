extends Node
## 【小A·T807】西游档圣诞美术全链路接线专项测试与实机截图脚本：
## 1. 校验 content/xiyou/img/christmas/ 全部 27 张 PNG 均有真实游戏路由并能取到非空贴图（零遗漏）：
##    - 大厅诡异圣诞树（336×816）、残树（240×192）及四阶西侧冰区摆位（锚点 (216,808)、左上角 (48,-4) / (96,621)）与西门 EV29 通行；
##    - 圣诞老人 3×4 行走图（$santa_walk.png，144×192，经 XDB.img_path("characters", "$santa_walk") 原生 MVEvent 渲染）；
##    - 试炼战斗图：噬冬古树（368×408）与冻枝（168×216），经 XDB.img_path("sv_enemies", ...) 与 XAppearance.for_battler 取图；
##    - 13 件装备＋5 个坐骑（32×32）＋4 个称号（128×128）＋9 项成就图标，经 XUI.icon_texture(32) 与 XItemStatusPainter.large_icon(128) 取图；
## 2. 校验天启篇零影响（行走图、战斗图、数据库记录、大厅事件均被挡下）；
## 3. 传 --capture-dir=<目录> 时在图形模式下实跑并输出 5 张验收截图（大厅活动中／活动后、试炼战斗、背包装备详情、称号牌）。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const Kit = preload("res://tests/lib/tq_save_kit.gd")
const ART_DIR := "res://content/xiyou/img/christmas/"
const TIMEOUT_FRAMES := 1200

var results: Array = []
var capture_dir := ""
var kit: Kit


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.substr(14)
	if capture_dir != "":
		_capture.call_deferred()
	else:
		_run.call_deferred()


func _check(label: String, ok: bool, detail = null) -> bool:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(800))
	return ok


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(file_name: String) -> void:
	if capture_dir == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(capture_dir)
	RenderingServer.force_draw()
	get_viewport().get_texture().get_image().save_png(capture_dir.path_join(file_name))


func _new_xiyou_stage4_save(x := 8, y := 18) -> XState:
	var s := XState.new_game(3, 1, [8, 9, 10])
	s.set_variable(206, -3000)
	s.set_variable(20, 3)
	s.set_variable(14, 1)
	s.set_self_switch(4, 1, "A", true)
	s.set_self_switch(4, 40, "A", true)
	s.map_id = XXmas.LOBBY_MAP_ID
	s.x = x
	s.y = y
	XState.current = s
	return s


func _open_stage4_lobby(date_str: String, x := 8, y := 18) -> XMapScene:
	XXmas.reset_clock_overrides()
	XXmas.TODAY_OVERRIDE = date_str
	XRift.STAGE2 = true
	XRift.STAGE3 = true
	XRift.STAGE4 = true
	for w in ["rift1", "rift2", "rift3", "rift4"]:
		XConfig.whisper_mark(w)
	XLobbyCorruption.STAGE_OVERRIDE = 0
	XLobbyCorruption.STAGE4_ENABLED = true
	XRift.clear_cache()
	XXmasRecords.reload_lobby_map()
	_new_xiyou_stage4_save(x, y)
	var m := XMapScene.new()
	add_child(m)
	for i in range(TIMEOUT_FRAMES):
		await _frames(1)
		if m.player != null and not m.busy and m.map_id == XXmas.LOBBY_MAP_ID:
			break
	var toast_layer := get_tree().root.get_node_or_null("XToast")
	if toast_layer != null:
		toast_layer.visible = false
	await _frames(8)
	return m


func _close_node(n: Node) -> void:
	if n != null and is_instance_valid(n):
		if n is XMapScene:
			for i in range(120):
				if not (n as XMapScene).busy:
					break
				await _frames(1)
		n.queue_free()
	await _frames(4)


func _disk_pngs() -> Array:
	var out := []
	var d := DirAccess.open(ART_DIR)
	if d == null:
		return out
	d.list_dir_begin()
	var fn := d.get_next()
	while fn != "":
		if not d.current_is_dir() and fn.ends_with(".png"):
			out.append(ART_DIR + fn)
		fn = d.get_next()
	d.list_dir_end()
	out.sort()
	return out


func _run() -> void:
	TestEnv.isolate("xiyou_xmas_art")
	kit = Kit.new("xiyou_xmas_art")
	var prev_s2 := XRift.STAGE2
	var prev_s3 := XRift.STAGE3
	var prev_s4 := XRift.STAGE4
	var prev_s4_en := XLobbyCorruption.STAGE4_ENABLED
	var prev_ov := XLobbyCorruption.STAGE_OVERRIDE
	var prev_fest := XFest.ENABLED
	var prev_fest_l := XFestLobby.ENABLED

	XMessageBox.auto = true
	XGuide.MILESTONE_ENABLED = false
	XFest.ENABLED = false
	XFestLobby.ENABLED = false
	XXmas.ENABLED = true
	XXmasLobby.ENABLED = true
	XXmasTrial.ENABLED = true
	XXmasGear.ENABLED = true
	XXmasGear.USE_ART_ICONS = true
	XXmas.reset_clock_overrides()
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	XXmasRecords.clear_cache()

	var routed := {}  # res://path -> true

	# 1. 大厅诡异圣诞树、残树、圣诞老人行走图（3 张）与西门 EV29 通行
	await _test_lobby_art(routed)
	# 2. 试炼战斗图：噬冬古树与冻枝（2 张）
	_test_trial_art(routed)
	# 3. 13 件装备＋5 个坐骑图标（18 张）＋9 项成就＋4 个称号（4 张）
	_test_icon_routes(routed)
	# 4. 27/27 全量覆盖无遗漏
	var disk := _disk_pngs()
	var missing := []
	for p in disk:
		if not routed.has(p):
			missing.append(p)
	var extra := []
	for p in routed.keys():
		if not disk.has(p):
			extra.append(p)
	_check("all_27_pngs_routed", disk.size() == 27 and missing.is_empty() and extra.is_empty(),
		{"disk": disk.size(), "routed": routed.size(), "missing": missing, "extra": extra})
	# 5. 天启篇零影响
	await _test_tianqi_isolated()

	# 还原全局态
	XRift.STAGE2 = prev_s2
	XRift.STAGE3 = prev_s3
	XRift.STAGE4 = prev_s4
	XLobbyCorruption.STAGE4_ENABLED = prev_s4_en
	XLobbyCorruption.STAGE_OVERRIDE = prev_ov
	XFest.ENABLED = prev_fest
	XFestLobby.ENABLED = prev_fest_l
	XXmas.reset_clock_overrides()
	XRift.clear_cache()
	XXmasRecords.clear_cache()
	XState.current = null
	kit.teardown()

	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _test_lobby_art(routed: Dictionary) -> void:
	# 活动中（四阶大厅）：诡异圣诞树＋圣诞老人行走图
	var m_act := await _open_stage4_lobby("2026-12-24", 8, 18)
	var fx := m_act.xmas_fx
	var alive_p := XXmasLobby.ART_DIR + XXmasLobby.TREE_ALIVE_FILE
	var stump_p := XXmasLobby.ART_DIR + XXmasLobby.TREE_STUMP_FILE
	var santa_p := XDB.img_path("characters", XXmasLobby.SANTA_CHAR_NAME)
	_check("lobby.alive_tex_loaded", fx != null and fx.tree_is_alive() and fx.tree_textured()
		and fx._tree_alive_tex != null and fx._tree_alive_tex.get_size() == Vector2(336, 816),
		fx._tree_alive_tex.get_size() if fx != null and fx._tree_alive_tex != null else null)
	_check("lobby.stump_tex_loaded", fx != null and fx._tree_stump_tex != null
		and fx._tree_stump_tex.get_size() == Vector2(240, 192),
		fx._tree_stump_tex.get_size() if fx != null and fx._tree_stump_tex != null else null)
	_check("lobby.t805_anchor_and_rect", fx != null and fx._tree_node != null
		and fx._tree_node.position == Vector2(0.0, 808.0)
		and XXmasLobby.TREE_ALIVE_TOPLEFT == Vector2(48.0, -4.0)
		and XXmasLobby.TREE_STUMP_TOPLEFT == Vector2(96.0, 621.0))
	var santa_ev: MVEvent = null
	for e in m_act.events:
		if is_instance_valid(e) and e.event_id == XXmasLobby.SANTA_EV:
			santa_ev = e
			break
	_check("lobby.santa_walk_sheet_native_event", santa_p == XXmasLobby.ART_DIR + XXmasLobby.SANTA_FILE
		and santa_ev != null and santa_ev.character_name == XXmasLobby.SANTA_CHAR_NAME
		and santa_ev._tex != null and santa_ev._tex.get_size() == Vector2(144, 192)
		and santa_ev._walk.cell == Vector2(48, 48)
		and fx != null and fx.santa_textured() and fx._santa_node == null,
		[santa_p, santa_ev.character_name if santa_ev else "", santa_ev._tex.get_size() if santa_ev and santa_ev._tex else null, fx._santa_node if fx else null])
	# 西门 EV29 (3,16) 通路 (6,16)->(5,16)->(4,16)->(3,16) 畅通，不被树阻挡
	m_act.player.locate(6, 16)
	var pass_6_5 := m_act.player.can_pass(4)
	m_act.player.locate(5, 16)
	var pass_5_4 := m_act.player.can_pass(4)
	m_act.player.locate(4, 16)
	var pass_4_3 := m_act.player.can_pass(4)
	_check("lobby.west_exit_ev29_passable", pass_6_5 and pass_5_4 and pass_4_3, [pass_6_5, pass_5_4, pass_4_3])
	routed[alive_p] = true
	routed[stump_p] = true
	if santa_p != "":
		routed[santa_p] = true
	await _close_node(m_act)

	# 活动后（四阶大厅）：枯萎残树，圣诞老人离开
	var m_end := await _open_stage4_lobby("2027-01-06", 8, 18)
	var fx_end := m_end.xmas_fx
	var has_santa := m_end.events.any(func(e): return is_instance_valid(e) and e.event_id == XXmasLobby.SANTA_EV)
	_check("lobby.ended_remnant_active", fx_end != null and not fx_end.tree_is_alive()
		and fx_end.tree_textured() and fx_end._tree_stump_tex != null and not has_santa)
	await _close_node(m_end)


func _test_trial_art(routed: Dictionary) -> void:
	var s := _new_xiyou_stage4_save()
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	XXmasRecords.clear_cache()
	var n_root := XXmasTrial.battler_name(XXmasTrial.KIND_ROOT)
	var n_top := XXmasTrial.battler_name(XXmasTrial.KIND_TOP)
	var n_br := XXmasTrial.battler_name(XXmasTrial.KIND_BRANCH)
	var p_root := XDB.img_path("sv_enemies", n_root)
	var p_top := XDB.img_path("sv_enemies", n_top)
	var p_br := XDB.img_path("sv_enemies", n_br)
	var t_top := load(p_top) as Texture2D if p_top != "" else null
	var t_br := load(p_br) as Texture2D if p_br != "" else null
	_check("trial.battler_paths_and_sizes", n_root == "battle_winter_maw_tree" and n_top == "battle_winter_maw_tree"
		and n_br == "battle_winter_maw_frozen_branch" and p_root == p_top
		and t_top != null and t_top.get_size() == Vector2(368, 408)
		and t_br != null and t_br.get_size() == Vector2(168, 216),
		[n_root, n_top, n_br, p_top, p_br])
	# 经真实 XBattleLogic + XAppearance.for_battler 验证贴图可加载
	var lg := XBattleLogic.new()
	lg.setup(XXmasTrial.troop_id(XXmasTrial.KIND_TOP, 0), s)
	var look_boss := XAppearance.for_battler(lg.enemies[0])
	var look_br := XAppearance.for_battler(lg.enemies[1])
	var boss_tex: Texture2D = look_boss.frame("walk", 0).get("tex") if look_boss != null else null
	var br_tex: Texture2D = look_br.frame("walk", 0).get("tex") if look_br != null else null
	_check("trial.appearance_loads_textures", boss_tex != null
		and boss_tex.get_size() == Vector2(368, 408)
		and br_tex != null
		and br_tex.get_size() == Vector2(168, 216),
		[boss_tex.get_size() if boss_tex != null else null, br_tex.get_size() if br_tex != null else null])
	lg.end_battle(1)
	if p_top != "":
		routed[p_top] = true
	if p_br != "":
		routed[p_br] = true


func _test_icon_routes(routed: Dictionary) -> void:
	var s := _new_xiyou_stage4_save()
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	XXmasRecords.clear_cache()

	# 13 件装备＋5 个坐骑＝18 件
	var gear_bad := []
	var gear_list := []
	for wid in XXmas.ALL_WEAPON_IDS:
		gear_list.append(["weapon", int(wid)])
	for aid in XXmas.ALL_ARMOR_IDS:
		gear_list.append(["armor", int(aid)])
	for kb in gear_list:
		var kind := str(kb[0])
		var id := int(kb[1])
		var tbl := "Weapons" if kind == "weapon" else "Armors"
		var rec := XDB.rec(tbl, id)
		var inst := XXmasGear.create(s, kind, id)
		var icon_id := int(rec.get("iconIndex", 0))
		var inst_icon := int(inst.get("iconIndex", 0))
		var p := XXmasGear.icon_path(icon_id)
		var t32 := XUI.icon_texture(icon_id)
		var t128 := XItemStatusPainter.large_icon(icon_id)
		var ok := icon_id >= 350000 and icon_id <= 350099 and inst_icon == icon_id \
			and p == XXmasGear.art_path(kind, id) and ResourceLoader.exists(p) \
			and t32 != null and t32.get_size() == Vector2(32, 32) and t32.atlas != null \
			and t128 != null and t128.get_size() == Vector2(128, 128)
		if not ok:
			gear_bad.append([kind, id, icon_id, inst_icon, p, t32 != null, t128 != null])
		elif p != "":
			routed[p] = true
	_check("icons.all_18_gear_and_mounts", gear_list.size() == 18 and gear_bad.is_empty(), gear_bad)

	# 商店目录 art 文件名与 T805 全部对得上
	var shop_bad := []
	for row in XXmasShop.SHOP_ITEMS:
		var sp := XXmasShop.item_art_path(str(row.get("art", "")))
		if sp == "" or not ResourceLoader.exists(sp):
			shop_bad.append([row.key, sp])
	for k in XXmasShop.SPECIAL_GEAR_META:
		var sp := XXmasShop.item_art_path(str(XXmasShop.SPECIAL_GEAR_META[k].get("art", "")))
		if sp == "" or not ResourceLoader.exists(sp):
			shop_bad.append([k, sp])
	_check("icons.shop_art_paths_exist", shop_bad.is_empty(), shop_bad)

	# 4 个称号图标（350081～350084，原图 128×128，XUI 缩成 32×32）
	var title_bad := []
	for row in XXmas.TITLES:
		var ic := int(row.icon)
		var p := XXmasGear.icon_path(ic)
		var t32 := XUI.icon_texture(ic)
		var t128 := XXmasGear.icon_texture(ic, 128)
		var ok := p != "" and ResourceLoader.exists(p) \
			and t32 != null and t32.get_size() == Vector2(32, 32) \
			and t128 != null and t128.get_size() == Vector2(128, 128)
		if not ok:
			title_bad.append([row.id, ic, p, t32 != null, t128 != null])
		elif p != "":
			routed[p] = true
	_check("icons.all_4_titles", XXmas.TITLES.size() == 4 and title_bad.is_empty(), title_bad)

	# 9 项成就图标（350071～350079，全部返回非空 32×32）
	var ach_bad := []
	var ach_defs := XXmasAchievements.achievement_defs()
	for aid in ach_defs:
		var ic := int(ach_defs[aid].get("AcIconId", 0))
		var t32 := XUI.icon_texture(ic)
		if t32 == null or t32.get_size() != Vector2(32, 32):
			ach_bad.append([aid, ic, t32 != null])
	_check("icons.all_9_achievements", ach_defs.size() == 9 and ach_bad.is_empty(), ach_bad)


func _test_tianqi_isolated() -> void:
	var tq := XState.new_game(3, 1, [8, 9, 10])
	tq.flags["tianqi"] = {"rules": 1}
	tq.set_variable(206, -3000)
	XState.current = tq
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	XXmasRecords.clear_cache()
	_check("tianqi.no_char_or_battler_route",
		XXmasLobby.character_path(XXmasLobby.SANTA_CHAR_NAME) == ""
		and XDB.img_path("characters", XXmasLobby.SANTA_CHAR_NAME) == ""
		and XXmasTrial.battler_path("battle_winter_maw_tree") == ""
		and XDB.img_path("sv_enemies", "battle_winter_maw_tree") == ""
		and XDB.img_path("sv_enemies", "battle_winter_maw_frozen_branch") == ""
		and XDB.rec("Weapons", XXmas.WEAPON_TREE).is_empty()
		and XDB.rec("Armors", XXmas.ARMOR_HAT).is_empty())
	tq.map_id = XXmas.LOBBY_MAP_ID
	tq.x = 8
	tq.y = 18
	var mtq := XMapScene.new()
	add_child(mtq)
	for i in range(TIMEOUT_FRAMES):
		await _frames(1)
		if mtq.player != null and not mtq.busy and mtq.map_id == XXmas.LOBBY_MAP_ID:
			break
	await _frames(4)
	var has_xmas_ev := mtq.events.any(func(e): return is_instance_valid(e) and XXmas.is_lobby_event_id(e.event_id))
	_check("tianqi.no_lobby_xmas_nodes", mtq.xmas_fx == null and not has_xmas_ev)
	await _close_node(mtq)


# ==== 实机截图（图形模式 --capture-dir=<目录>） ====

func _hide_overlays() -> void:
	for nm in ["XToast", "XAchievementPopup"]:
		var n := get_tree().root.get_node_or_null(nm)
		if n != null:
			n.visible = false
	for c in get_tree().root.get_children():
		if c is CanvasLayer and c != self and c.get_script() != null:
			var sp := str(c.get_script().resource_path)
			if sp.contains("achievement_popup") or sp.contains("toast"):
				c.visible = false


func _capture() -> void:
	TestEnv.isolate("xiyou_xmas_art_capture")
	XMessageBox.auto = true
	XGuide.MILESTONE_ENABLED = false
	XFest.ENABLED = false
	XFestLobby.ENABLED = false
	XXmas.ENABLED = true
	XXmasLobby.ENABLED = true
	XXmasTrial.ENABLED = true
	XXmasGear.ENABLED = true
	XXmasGear.USE_ART_ICONS = true
	XUiSkin.ENABLED = false
	# 预置成就已领，避免开档弹「1W预约量达成 / 西游MOD」遮挡实机截图
	for aid in [1, 2, 3, 4, 5, 141, 142, 143]:
		XConfig.achievements()[str(aid)] = "2026-12-24"

	# 1. 四阶大厅（活动中 2026-12-24）：诡异圣诞树＋圣诞老人行走图（镜头兼顾树顶睁眼之星与圣诞老人全身）
	var m_act := await _open_stage4_lobby("2026-12-24", 9, 16)
	m_act.player.direction = 4
	if m_act.camera != null:
		m_act.camera.position_smoothing_enabled = false
		m_act.camera.global_position = Vector2(360, 480)
	_hide_overlays()
	await _frames(10)
	_hide_overlays()
	_shot("01_lobby_active_stage4.png")
	await _close_node(m_act)

	# 2. 四阶大厅（活动后 2027-01-06）：枯萎残树（同位置对照）
	var m_end := await _open_stage4_lobby("2027-01-06", 8, 16)
	m_end.player.direction = 4
	if m_end.camera != null:
		m_end.camera.position_smoothing_enabled = false
		m_end.camera.global_position = Vector2(360, 620)
	_hide_overlays()
	await _frames(10)
	_hide_overlays()
	_shot("02_lobby_ended_stage4.png")
	await _close_node(m_end)

	# 3. 试炼战斗（树顶特殊挑战）：噬冬古树（368×408）＋冻枝（168×216）同框，我方满血站姿
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	XXmasRecords.clear_cache()
	var sb := _new_xiyou_stage4_save()
	sb.party.clear()
	for id in [1, 2, 3, 4, 5]:
		sb.add_actor(id)
	sb.init_battle_slots()
	for i in 5:
		sb.set_battle_slot(i, [1, 2, 3, 4, 5][i])
	for a in sb.battle_members():
		a.change_level(99)
		a.recover_all()
	var b := XBattleScene.new()
	b.setup(XXmasTrial.troop_id(XXmasTrial.KIND_TOP, 0), true, true, XDB.map(4))
	add_child(b)
	for i in range(TIMEOUT_FRAMES):
		await _frames(1)
		if b.cmd_win != null and b.logic != null:
			break
	await _frames(15)
	# 在首领右侧显式现身两根冻枝（槽 2、3 位于首领状态栏下方，无遮挡）
	if b.logic != null and b.logic.enemies.size() >= 4:
		for idx in [2, 3]:
			var br: XEnemy = b.logic.enemies[idx]
			br.hidden = false
			br.recover_all()
			if b.sprites.has(br):
				var sp = b.sprites[br]
				sp.appeared = true
				sp.modulate = Color.WHITE
				if sp.sprite != null:
					sp.sprite.modulate = Color.WHITE
			b._set_enemy_shown(br)
	_hide_overlays()
	await _frames(10)
	_shot("03_trial_battle.png")
	await _close_node(b)

	# 4. 背包装备详情：护甲分类展示圣诞套装／散件／5 坐骑／红袜子小图标＋选中「圣冬雪夜灵影」128px 大图标
	var si := _new_xiyou_stage4_save()
	si.gear.clear()
	for a in si.members():
		for k in range(a.equips.size()):
			a.equips[k] = null
	for wid in XXmas.ALL_WEAPON_IDS:
		XXmasGear.grant(si, "weapon", int(wid))
	for aid in XXmas.ALL_ARMOR_IDS:
		XXmasGear.grant(si, "armor", int(aid), {"holly": 0})
	XConfig.set_equipment_sort({"sort": "quality", "term": ""})
	var item_page := XItemScene.new()
	add_child(item_page)
	await _frames(8)
	item_page._cat = 3  # 护甲（圣诞套装、散件、五坐骑、红袜子共 16 件）
	item_page._refresh()
	item_page._ok()
	item_page._index = 0
	item_page._refresh()
	_hide_overlays()
	await _frames(8)
	_shot("04_bag_gear_detail.png")
	await _close_node(item_page)

	# 5. 称号牌：在四阶大厅佩戴圣诞称号「守岁人」（350081）＋右上角四称号 32px 图标实测对照
	var m_title := await _open_stage4_lobby("2026-12-24", 8, 17)
	XDesignation.unlock(XXmas.TITLE_VIGIL)
	XDesignation.unlock(XXmas.TITLE_WINTER_LORD)
	XDesignation.unlock(XXmas.TITLE_HOLY_RIDER)
	XDesignation.unlock(XXmas.TITLE_REGULAR)
	XState.current.actor_name = "西游旅人"
	var tbl := XDesignation.table()
	var vigil_idx := tbl.map(func(d): return int(d.id)).find(XXmas.TITLE_VIGIL)
	XDesignation.apply_choice(XState.current, vigil_idx)
	m_title.player.direction = 2
	var showcase := CanvasLayer.new()
	showcase.layer = 50
	var panel := PanelContainer.new()
	panel.position = Vector2(840, 90)
	var vbox := VBoxContainer.new()
	panel.add_child(vbox)
	vbox.add_child(XUI.label("圣诞四称号图标实测（350081～350084）", 18, XUI.SYSTEM))
	for row in XXmas.TITLES:
		var hbox := HBoxContainer.new()
		var tr := TextureRect.new()
		tr.texture = XUI.icon_texture(int(row.icon))
		tr.custom_minimum_size = Vector2(32, 32)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		hbox.add_child(tr)
		hbox.add_child(XUI.label("  %s（#%d）" % [str(row.name), int(row.icon)], 18, Color.from_string(str(row.color), Color.WHITE)))
		vbox.add_child(hbox)
	showcase.add_child(panel)
	m_title.add_child(showcase)
	_hide_overlays()
	await _frames(12)
	_hide_overlays()
	_shot("05_designation_plate.png")
	await _close_node(m_title)

	XXmas.reset_clock_overrides()
	XUiSkin.ENABLED = true
	get_tree().quit()
