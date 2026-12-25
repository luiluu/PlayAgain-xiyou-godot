extends Node
## T934：芙空（181）、咩咩子（182）专属头像与 battlerName 接入全页验证。
## 覆盖：
## 1) 专属头像 144×144 单格规范、.import 存在，不回落里德（ld）；
## 2) 队伍栏、整队名单与右牌、通用名单、战斗队伍框、行动顺序条（与全员一致走 T914 战斗图头部，不落里德）、
##    人物图鉴（解锁全貌＋未解锁剪影不露头像）、状态页、存档页（含冷启动／跨档视角）、开局抽取与自选页、
##    进阶页（旧＋新界面）、修炼场（旧＋新界面）、大厅入场过场；
## 3) 里德 11 与轮回者·里德 183 保持原样；西游档零变化；正常玩家（未解锁）照旧看不到；
## 4) 缺图／撤掉登记兜底（返回空／null，不退回里德，且正向检查会红）；
## 5) 带窗口且传 -- --out=<目录> 时额外截取电脑 1280×720 与手机 2340×1080 实机图。

const TestEnv = preload("res://tests/xiyou_test_env.gd")


class FaceRecCanvas extends XMVCanvas:
	var faces: Array = []
	func face(face_name: String, index: int, x: float, y: float, w := 144.0, h := 144.0, alpha := 1.0) -> void:
		faces.append([face_name, index])
		super.face(face_name, index, x, y, w, h, alpha)

const FACE_PATHS := {
	181: "res://content/tianqi/fukong_miemiezi_face/TianqiFukong_Face.png",
	182: "res://content/tianqi/fukong_miemiezi_face/TianqiMiemiezi_Face.png",
}
const SV_PATHS := {
	181: "res://content/tianqi/fukong_miemiezi_sv/TianqiFukong_SV.png",
	182: "res://content/tianqi/fukong_miemiezi_sv/TianqiMiemiezi_SV.png",
}

var passed := 0
var total := 0
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func check(label: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", label, " ", JSON.stringify(detail))


static func _tex_path(tex: Texture2D) -> String:
	if tex == null:
		return ""
	if tex is AtlasTexture and (tex as AtlasTexture).atlas != null:
		return (tex as AtlasTexture).atlas.resource_path
	return tex.resource_path


func _frames(n := 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _tq_party() -> XState:
	var starters := XTianqiSkills.ids(XTier.WEAK, true).filter(
		func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", starters.slice(0, 3))
	XTianqi.take_pending()
	XState.current = s
	s.party.clear()
	s.battle_slots.clear()
	XTianqi._joining = true
	for id in [181, 182, 11, starters[0], starters[1]]:
		s.add_actor(int(id))
	XTianqi._joining = false
	for id in s.party:
		var a := s.actor(int(id))
		a.change_level(20)
		a.recover_all()
	return s


func _clear_face_caches() -> void:
	XUiSkin._icon_cache.clear()
	XSkinBookPage._avatar_cache.clear()
	XSkinRosterPage._tex_keep.clear()
	XTianqiFukong.clear_cache()


func _run() -> void:
	var env_dir := TestEnv.isolate("t934_fukong_face")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XMessageBox.auto = true
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XTianqiPlaceholders.unlock_override = {}
	_clear_face_caches()

	# ---- 1. 西游档零变化 & 未解锁隔离 ----
	var sx := XState.new_game_blank()
	XState.current = sx
	check("xiyou.reid_face_path", XDB.img_path("faces", "ld").ends_with("/ld.png"), XDB.img_path("faces", "ld"))
	check("xiyou.reid_sv_path", XDB.img_path("sv_actors", "Actor11_1").ends_with("/Actor11_1.png"))
	for id in [181, 182]:
		var rx := XDB.rec("Actors", id)
		check("xiyou.%d.placeholder_unchanged" % id,
			str(rx.get("faceName", "")) == "ld" and str(rx.get("battlerName", "")) == "Actor11_1", rx)
		check("xiyou.%d.hidden" % id, XTianqiPlaceholders.hidden(id) and not XActorBook.index_ids().has(id))

	# ---- 2. 启封未解锁：正常玩家照旧看不到（图鉴剪影不露头像） ----
	var s_lock := _tq_party()
	for id in [181, 182]:
		check("locked.%d.hidden" % id, XTianqiPlaceholders.hidden(id) and not s_lock.party.has(id))
		check("locked.%d.book_silhouette" % id, XTianqiPlaceholders.book_silhouette(id))
		var brow := XSkinBookPage.actor_row(id, 0)
		check("locked.%d.book_row_no_avatar" % id, bool(brow.get("unknown", false)) and brow.get("icon") == XSkinBookPage.blank_icon(), brow)

	# ---- 3. 启封已解锁：素材规格与全页核查 ----
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	_clear_face_caches()
	var s := _tq_party()
	check("party.has_both", s.party.has(181) and s.party.has(182) and s.party.has(11), s.party)

	# 3.1 素材规格、导入文件、记录字段
	for id in [181, 182]:
		var fp: String = FACE_PATHS[id]
		var sp: String = SV_PATHS[id]
		var fname: String = XTianqiFukong.FACE_NAMES[id]
		var bname: String = XTianqiFukong.BATTLER_NAMES[id]
		var rec := XDB.rec("Actors", id)
		check("asset.%d.face_import" % id, ResourceLoader.exists(fp) and FileAccess.file_exists(fp + ".import"))
		check("asset.%d.face_path" % id, XDB.img_path("faces", fname) == fp, XDB.img_path("faces", fname))
		check("asset.%d.sv_path" % id, XDB.img_path("sv_actors", bname) == sp, XDB.img_path("sv_actors", bname))
		check("asset.%d.rec_fields" % id,
			str(rec.get("faceName", "")) == fname and int(rec.get("faceIndex", -1)) == 0
			and str(rec.get("battlerName", "")) == bname, rec)
		var ftex := XUI.face_texture(fname, 0)
		check("asset.%d.face_atlas_144" % id,
			ftex != null and _tex_path(ftex) == fp and ftex.region == Rect2(0, 0, 144, 144)
			and ftex.atlas.get_size() == Vector2(144, 144),
			null if ftex == null else [_tex_path(ftex), ftex.region, ftex.atlas.get_size()])

	# 3.2 里德 11 与 轮回者·里德 183 不动
	for rid in [11, 183]:
		var rr := XDB.rec("Actors", rid)
		check("reid.%d.untouched" % rid,
			str(rr.get("faceName", "")) == "ld" and int(rr.get("faceIndex", -1)) == 0
			and str(rr.get("battlerName", "")) == "Actor11_1", rr)
	check("reid.183.book_spec_untouched", str(XActorBook.sprite_spec(183).get("key", "")) == "Actor11_1")

	# 3.3 队伍栏（XSkinPartyStrip）与主菜单环心（XSkinMainMenu）
	for id in [181, 182]:
		var a := s.actor(id)
		var strip_row := XSkinPartyStrip.from_actor(a)
		check("party_strip.%d.face" % id, _tex_path(strip_row.get("face")) == FACE_PATHS[id], _tex_path(strip_row.get("face")))
		var rrow := XSkinRosterPage.roster_row(a)
		check("roster_row.%d.face" % id, _tex_path(rrow.get("icon")) == FACE_PATHS[id], _tex_path(rrow.get("icon")))
	var menu := XMenu.new()
	add_child(menu)
	await _frames(4)
	check("menu.skin_built", menu.skin != null and menu.skin.party != null)
	if menu.skin != null and menu.skin.party != null:
		check("menu.party_strip.181", _tex_path(menu.skin.party.members[0].get("face")) == FACE_PATHS[181])
		check("menu.party_strip.182", _tex_path(menu.skin.party.members[1].get("face")) == FACE_PATHS[182])
		check("menu.party_strip.11_reid", _tex_path(menu.skin.party.members[2].get("face")).ends_with("/ld.png"))
	menu.queue_free()
	await _frames(2)

	# 3.4 整队页（名单 + 右侧大牌）
	var party_sc := XPartyScene.new()
	add_child(party_sc)
	await _frames(4)
	check("party_page.skin_built", party_sc.skin != null)
	if party_sc.skin != null:
		for id in [181, 182]:
			var prow := XSkinPartyPage.roster_row(s.actor(id))
			check("party_page.roster.%d" % id, _tex_path(prow.get("icon")) == FACE_PATHS[id], _tex_path(prow.get("icon")))
		party_sc.slot_index = 0
		party_sc._refresh()
		check("party_page.card.181", _tex_path(party_sc.skin.card_info().get("face")) == FACE_PATHS[181])
		party_sc.slot_index = 1
		party_sc._refresh()
		check("party_page.card.182", _tex_path(party_sc.skin.card_info().get("face")) == FACE_PATHS[182])
	party_sc.queue_free()
	await _frames(2)

	# 3.5 战斗队伍框（XSkinSideStatus / XSkinPartyStatusPanel）+ 行动顺序条（XSkinOTBBar，与全员一致用战斗图头部、不落里德）
	XBattleScene.AUTO_DEFAULT = false
	XBattleScene.force_auto = false
	XEnemy.force_roll = 100.0
	var battle := XBattleScene.new()
	battle.setup(2, true, false, {"specifyBattleback": true, "battleback1Name": "DemonCastle1", "battleback2Name": "DemonCastle1"})
	add_child(battle)
	for _i in range(180):
		if battle.cmd_win != null:
			break
		await get_tree().process_frame
	await _frames(6)
	for id in [181, 182]:
		var a := s.actor(id)
		var minfo := XSkinPartyStatusPanel.member_info(a)
		check("battle.status_panel.%d" % id, _tex_path(minfo.get("face")) == FACE_PATHS[id])
		var row_node = battle.status_rows.get(a)
		check("battle.side_status.%d" % id, row_node is XSkinSideStatus and _tex_path(row_node.face_tex) == FACE_PATHS[id],
			null if row_node == null else [row_node.get_class(), _tex_path(row_node.face_tex)])
		var otb_icon := XOTBBar.Icon.new(a)
		var otb_path := _tex_path(otb_icon.face.texture)
		check("battle.otb_own_sv.%d" % id, otb_path == SV_PATHS[id] and not otb_path.ends_with("/Actor11_1.png"), otb_path)
		otb_icon.free()
	battle.queue_free()
	await _frames(2)

	# 3.6 人物图鉴（目录圆头像 + 右大牌 SV 图）
	var book := XActorBook.new()
	add_child(book)
	await _frames(4)
	var reid_avatar := XSkinBookPage.round_avatar("ld", 0)
	var reid_bytes := reid_avatar.get_image().get_data() if reid_avatar != null else PackedByteArray()
	for id in [181, 182]:
		var brow := XSkinBookPage.actor_row(id, 0)
		var btex: Texture2D = brow.get("icon")
		var bbytes := btex.get_image().get_data() if btex != null else PackedByteArray()
		check("book.row_avatar.%d" % id,
			not bool(brow.get("unknown", true)) and btex != null and btex != XSkinBookPage.blank_icon()
			and not bbytes.is_empty() and bbytes != reid_bytes,
			[brow.get("unknown"), bbytes.size()])
		var spec := XActorBook.sprite_spec(id)
		check("book.sprite_spec.%d" % id, str(spec.get("path", "")) == SV_PATHS[id], spec)
	book.queue_free()
	await _frames(2)

	# 3.7 状态页（旧 ops + 新皮肤）
	for id in [181, 182]:
		var a := s.actor(id)
		var sops := XStatusPage.header_ops(a)
		var face_op := []
		for op in sops:
			if op is Array and op.size() >= 3 and str(op[0]) == "face":
				face_op = op
				break
		check("status.ops.%d" % id,
			face_op.size() >= 3 and str(face_op[1]) == XTianqiFukong.FACE_NAMES[id] and int(face_op[2]) == 0
			and XDB.img_path("faces", str(face_op[1])) == FACE_PATHS[id], face_op)

	# 3.8 进阶页（旧 UI + 新皮肤名单与正中战斗图）
	var adv := XActorAdvancedScene.new()
	add_child(adv)
	await _frames(4)
	for id in [181, 182]:
		var idx := adv.members.find(s.actor(id))
		check("advance.member_found.%d" % id, idx >= 0, idx)
		if idx >= 0:
			adv.index = idx
			adv._draw_status()
			var sp_path := _tex_path(adv.sprite.texture)
			var cd := adv.skin_center_data()
			check("advance.old_sprite.%d" % id, sp_path == SV_PATHS[id], sp_path)
			check("advance.skin_battler.%d" % id,
				str(cd.get("battler", "")) == XTianqiFukong.BATTLER_NAMES[id]
				and XDB.img_path("sv_actors", str(cd.get("battler", ""))) == SV_PATHS[id], cd)
			if adv.skin != null and idx < adv.skin.roster.items.size():
				check("advance.skin_roster_face.%d" % id, _tex_path(adv.skin.roster.items[idx].get("icon")) == FACE_PATHS[id])
	adv.queue_free()
	await _frames(2)

	# 3.9 修炼场（旧 UI 战斗图 + 新皮肤名单头像）
	var train := XTrainingScene.new()
	add_child(train)
	await _frames(4)
	for id in [181, 182]:
		var idx := train.members().find(s.actor(id))
		check("training.member_found.%d" % id, idx >= 0, idx)
		if idx >= 0:
			train.index = idx
			train._select_actor()
			check("training.old_sprite.%d" % id, _tex_path(train._sprite_tex) == SV_PATHS[id], _tex_path(train._sprite_tex))
			if train.skin != null and idx < train.skin.roster.items.size():
				check("training.skin_roster_face.%d" % id, _tex_path(train.skin.roster.items[idx].get("icon")) == FACE_PATHS[id])
	train.queue_free()
	await _frames(2)

	# 3.10 存档页（存档落盘后切冷启动 XState.current = null 与切西游档，核右牌头像仍正确）
	check("save.write_slot1", XSave.save(1))
	XState.current = null
	var save_sc := XSaveScene.new()
	save_sc.mode = "load"
	save_sc.use_skin = true
	add_child(save_sc)
	await _frames(4)
	save_sc.index = 0
	save_sc._refresh()
	var scard: Dictionary = save_sc.skin.card_info() if save_sc.skin != null else {}
	var sparty: Array = scard.get("party", [])
	check("save.cold_start.party_size", sparty.size() >= 3, sparty.size())
	if sparty.size() >= 3:
		check("save.cold_start.181", _tex_path(sparty[0].get("face")) == FACE_PATHS[181], _tex_path(sparty[0].get("face")))
		check("save.cold_start.182", _tex_path(sparty[1].get("face")) == FACE_PATHS[182], _tex_path(sparty[1].get("face")))
		check("save.cold_start.11_reid", _tex_path(sparty[2].get("face")).ends_with("/ld.png"), _tex_path(sparty[2].get("face")))
	# 切西游档看天启存档格：也不退回里德
	XState.current = sx
	var scard_xy: Dictionary = save_sc.skin.card_info() if save_sc.skin != null else {}
	var sparty_xy: Array = scard_xy.get("party", [])
	check("save.from_xiyou.181", sparty_xy.size() >= 2 and _tex_path(sparty_xy[0].get("face")) == FACE_PATHS[181])
	check("save.from_xiyou.182", sparty_xy.size() >= 2 and _tex_path(sparty_xy[1].get("face")) == FACE_PATHS[182])
	save_sc.queue_free()
	await _frames(2)

	# 3.10b P2-1：旧版存档页（save_scene.gd:_paint_info）在冷启动下走 actor_rec_for
	XState.current = null
	var old_save := XSaveScene.new()
	old_save.mode = "load"
	old_save.use_skin = false
	old_save.index = 0
	var rec_c := FaceRecCanvas.new()
	rec_c.size = Vector2(760, 560)
	rec_c.painter = old_save._paint_info
	add_child(rec_c)
	rec_c.queue_redraw()
	await _frames(3)
	check("save.old_ui_cold.faces", rec_c.faces.size() >= 3
		and rec_c.faces[0] == [XTianqiFukong.FACE_NAMES[181], 0]
		and rec_c.faces[1] == [XTianqiFukong.FACE_NAMES[182], 0]
		and rec_c.faces[2] == ["ld", 0], rec_c.faces.slice(0, 3))
	rec_c.queue_free()
	old_save.free()
	await _frames(2)

	# 3.11 开局／抽取页（XTianqiStartPage、XTianqiHallIntro）在冷启动 XState.current = null 下取新头像与 T914 战斗图
	XState.current = null
	for id in [181, 182]:
		var sface := XTianqiStartPage._face(id)
		check("start_page.cold_face.%d" % id, _tex_path(sface) == FACE_PATHS[id], _tex_path(sface))
		var srec := XTianqiFukong.actor_rec_for(id, true, XDB.rec("Actors", id))
		var sframes := XTianqiStartPage._sv_frames(srec)
		check("start_page.cold_sv.%d" % id, not sframes.is_empty() and _tex_path(sframes[0]) == SV_PATHS[id],
			"" if sframes.is_empty() else _tex_path(sframes[0]))
	check("start_page.cold_face.183_reid", _tex_path(XTianqiStartPage._face(183)).ends_with("/ld.png"))
	var start_pg := XTianqiStartPage.new()
	add_child(start_pg)
	start_pg.build_lineup(1, "lianyu", [181, 182, 11, s.party[3], s.party[4]], func(): pass)
	await _frames(4)
	check("start_page.card_sprites", start_pg._sprites.size() == 5
		and _tex_path(start_pg._sprites[0].frames[0]) == SV_PATHS[181]
		and _tex_path(start_pg._sprites[1].frames[0]) == SV_PATHS[182]
		and _tex_path(start_pg._sprites[2].frames[0]).ends_with("/Actor11_1.png"))
	start_pg.queue_free()
	await _frames(2)

	# 3.11b P2-1：entry.gd 阵容行 _tq_actor_row 在冷启动下走 actor_rec_for
	XState.current = null
	var entry_node = load("res://modes/xiyou/entry.gd").new()
	for id in [181, 182]:
		var erow: Control = entry_node._tq_actor_row(id, id == 181)
		var ef_list := erow.find_children("*", "TextureRect", true, false)
		var etex: Texture2D = (ef_list[0] as TextureRect).texture if not ef_list.is_empty() else null
		check("entry.tq_row_cold.%d" % id, _tex_path(etex) == FACE_PATHS[id], _tex_path(etex))
		erow.free()
	var erow11: Control = entry_node._tq_actor_row(11, false)
	var ef11 := erow11.find_children("*", "TextureRect", true, false)
	var etex11: Texture2D = (ef11[0] as TextureRect).texture if not ef11.is_empty() else null
	check("entry.tq_row_cold.11_reid", _tex_path(etex11).ends_with("/ld.png"), _tex_path(etex11))
	erow11.free()
	entry_node.free()

	# 3.11c P2-1：大厅过场 XTianqiHallIntro._build_stage 在冷启动下走 actor_rec_for
	XState.current = null
	var old_lineup = s.flags.tianqi.get("lineup", [])
	s.flags.tianqi["lineup"] = [181, 182, 11]
	var intro := XTianqiHallIntro.new()
	intro._build_stage(s)
	check("hall_intro.cold_walkers", intro._walkers.size() == 3
		and _tex_path(intro._walkers[0].frames[0]) == SV_PATHS[181]
		and _tex_path(intro._walkers[1].frames[0]) == SV_PATHS[182]
		and _tex_path(intro._walkers[2].frames[0]).ends_with("/Actor11_1.png"),
		intro._walkers.map(func(w): return _tex_path(w.frames[0])))
	intro.free()
	s.flags.tianqi["lineup"] = old_lineup

	# ---- 4. 缺图／撤掉登记兜底：不退回里德的脸或占位图 ----
	XState.current = s
	XTianqiFukong.FACE_ART = false
	XTianqiFukong.BATTLER_ART = false
	_clear_face_caches()
	for id in [181, 182]:
		var fn: String = XTianqiFukong.FACE_NAMES[id]
		var bn: String = XTianqiFukong.BATTLER_NAMES[id]
		check("fallback.%d.face_missing_no_reid" % id,
			XDB.img_path("faces", fn) == "" and XUI.face_texture(fn, 0) == null
			and XTianqiStartPage._face(id) == null and XUiSkin.face(fn, 0) == null)
		check("fallback.%d.sv_missing_no_reid" % id,
			XDB.img_path("sv_actors", bn) == "" and XTianqiStartPage._sv_frames(XDB.rec("Actors", id)).is_empty())
	# 里德 11 仍正常读到自己的脸和战斗图
	check("fallback.reid_11_intact", XDB.img_path("faces", "ld").ends_with("/ld.png") and XDB.img_path("sv_actors", "Actor11_1").ends_with("/Actor11_1.png"))
	XTianqiFukong.FACE_ART = true
	XTianqiFukong.BATTLER_ART = true
	_clear_face_caches()

	# ---- 5. 实机截图（仅传 -- --out=<目录> 且有窗口时） ----
	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _capture_all_shots(s, env_dir)

	XTianqiPlaceholders.unlock_override = {}
	XUiSkin.touch_override = -1
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.45).timeout
	await _frames(10)


func _shot(tag: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var file := out_dir.path_join(tag + ".jpg")
	check("shot." + tag, get_viewport().get_texture().get_image().save_jpg(file, 0.92) == OK, file)
	print("SHOT ", tag)


func _capture_all_shots(s: XState, env_dir: String) -> void:
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	_clear_face_caches()
	XState.current = s
	# 开启本机自选弹窗以截招募／自选页
	var fp_flag := env_dir.path_join("free_pick_unlock")
	var f := FileAccess.open(fp_flag, FileAccess.WRITE)
	if f != null:
		f.store_string("1")
		f.close()
	XTianqi.local_free_pick_override = fp_flag

	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		var pfx: String = v[0]
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])

		# 1) 主菜单（队伍栏 + 环心头像）
		XState.current = s
		var menu := XMenu.new()
		add_child(menu)
		await _frames(8)
		await _shot(pfx + "_01_menu")
		menu.queue_free()
		await _frames(3)

		# 2) 整队（名单 + 右侧大牌 + 出战位）
		var party_sc := XPartyScene.new()
		add_child(party_sc)
		await _frames(8)
		party_sc.slot_index = 0
		party_sc._refresh()
		await _shot(pfx + "_02_party_fk")
		party_sc.slot_index = 1
		party_sc._refresh()
		await _shot(pfx + "_02_party_mm")
		party_sc.queue_free()
		await _frames(3)

		# 3) 战斗（右上战斗队伍框 + 左下行动顺序条）
		var battle := XBattleScene.new()
		battle.setup(2, true, false, {"specifyBattleback": true, "battleback1Name": "DemonCastle1", "battleback2Name": "DemonCastle1"})
		add_child(battle)
		for _i in range(180):
			if battle.cmd_win != null:
				break
			await get_tree().process_frame
		await _frames(12)
		await _shot(pfx + "_03_battle")
		battle.queue_free()
		await _frames(3)

		# 4) 人物图鉴（目录圆头像 + 右侧大牌）
		var book := XActorBook.new()
		add_child(book)
		await _frames(6)
		book.select(XActorBook.index_ids().find(181))
		await _frames(8)
		await _shot(pfx + "_04_book_fk")
		book.select(XActorBook.index_ids().find(182))
		await _frames(8)
		await _shot(pfx + "_04_book_mm")
		book.queue_free()
		await _frames(3)

		# 5) 状态页（左牌圆头像）
		var st_fk := XStatusPage.new()
		st_fk.actor_index = s.party.find(181)
		add_child(st_fk)
		await _frames(8)
		await _shot(pfx + "_05_status_fk")
		st_fk.queue_free()
		await _frames(3)
		var st_mm := XStatusPage.new()
		st_mm.actor_index = s.party.find(182)
		add_child(st_mm)
		await _frames(8)
		await _shot(pfx + "_05_status_mm")
		st_mm.queue_free()
		await _frames(3)

		# 6) 存档页（冷启动视角）
		XState.current = null
		var save_sc := XSaveScene.new()
		save_sc.mode = "load"
		save_sc.use_skin = true
		add_child(save_sc)
		await _frames(8)
		save_sc.index = 0
		save_sc._refresh()
		await _shot(pfx + "_06_save")
		save_sc.queue_free()
		await _frames(3)

		# 7) 开局／抽取页（冷启动视角：5人卡头像 + T914 战斗图）
		var start_pg := XTianqiStartPage.new()
		add_child(start_pg)
		start_pg.build_lineup(1, "lianyu", [181, 182, 11, s.party[3], s.party[4]], func(): pass)
		await _frames(10)
		await _shot(pfx + "_07_start")
		# 8) 自选／招募弹窗（带 181/182 在槽位里）
		var dlg := XTianqiFreePick.open(start_pg, "lianyu", [181, 182, 11, s.party[3], s.party[4]], 0, func(_a): pass, func(): pass)
		if dlg != null:
			await _frames(8)
			await _shot(pfx + "_08_freepick")
			dlg.queue_free()
		start_pg.queue_free()
		await _frames(3)

		# 9) 进阶页（名单头像 + 正中法阵 T914 战斗图）
		XState.current = s
		var adv := XActorAdvancedScene.new()
		add_child(adv)
		await _frames(6)
		adv.index = adv.members.find(s.actor(181))
		adv._draw_status()
		await _frames(8)
		await _shot(pfx + "_09_advance_fk")
		adv.index = adv.members.find(s.actor(182))
		adv._draw_status()
		await _frames(8)
		await _shot(pfx + "_09_advance_mm")
		adv.queue_free()
		await _frames(3)

		# 10) 修炼场（新界面名单头像）
		var train := XTrainingScene.new()
		add_child(train)
		await _frames(8)
		await _shot(pfx + "_10_training")
		train.queue_free()
		await _frames(3)

	XTianqi.local_free_pick_override = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(fp_flag))
