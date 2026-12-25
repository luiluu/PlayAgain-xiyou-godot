extends Node
## T684：验证天启篇专属战斗图、MV 动作格顺序及切回西游档的隔离。
## T914：行走图（外观读取、队长与跟随者、换衣列表）和各形态用同一套图。

const SHEETS := {
	181: "TianqiFukong_SV",
	182: "TianqiMiemiezi_SV",
}
const ART_DIR := "res://content/tianqi/fukong_miemiezi_sv/"
const TEST_OPTIONS := "user://test_t684_battle_art_options.json"

var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func check(label: String, ok: bool) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", label)


func _texture_path(look: XAppearance) -> String:
	var tex: Texture2D = look.frame("walk", 0).get("tex")
	return tex.resource_path if tex != null else ""


func _run() -> void:
	XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
	var previous_options := XConfig.path_override
	XConfig.path_override = TEST_OPTIONS
	DirAccess.remove_absolute(TEST_OPTIONS)
	var s := XState.new_game_blank()
	XState.current = s
	for id in SHEETS:
		var a := s.actor(id)
		var key := str(SHEETS[id])
		var path := ART_DIR + key + ".png"
		s.flags["tianqi"] = {"rules": 1}
		var look := XAppearance.for_battler(a)
		check("%d.tianqi_uses_own_sheet" % id, _texture_path(look) == path and look.cell == Vector2(128, 128))
		check("%d.look_key_tracks_mode" % id, XAppearance.look_key(a) == key)
		for slot in range(XAppearance.MOTIONS.size()):
			var motion: String = XAppearance.MOTIONS[slot]
			var frame_order := [0, 1, 2, 1] if XAppearance.LOOP.has(motion) else [0, 1, 2]
			var ok := look.resolve(motion) == motion and look.frame_count(motion) == frame_order.size()
			for index in range(frame_order.size()):
				var rect := Rect2((floori(slot / 6.0) * 3 + frame_order[index]) * 128, (slot % 6) * 128, 128, 128)
				ok = ok and look.frame(motion, index).get("rect") == rect
			check("%d.%s_uses_expected_cells" % [id, motion], ok)
		a.set_looks({"battlerName": "Guyu"})
		check("%d.explicit_event_look_wins" % id, XAppearance.look_key(a) == "Guyu")
		a.set_looks({"battlerName": "Actor11_1"})
		s.flags.erase("tianqi")
		check("%d.xiyou_keeps_original_lookup" % id,
			XAppearance.look_key(a) == "Actor11_1"
			and _texture_path(XAppearance.for_battler(a)).ends_with("/Actor11_1.png"))
		check("%d.xiyou_rejects_stale_tianqi_look" % id, _texture_path(XAppearance.for_look(a, key)) != path)
	s.flags["tianqi"] = {"rules": 1}
	_check_walk(s)
	_check_forms(s)
	check("reid_keeps_original_sheet", _texture_path(XAppearance.for_battler(s.actor(11))).ends_with("/Actor11_1.png"))
	var shot_dir := OS.get_environment("T684_SHOT_DIR")
	if shot_dir != "" and DisplayServer.get_name() != "headless":
		await _capture_battle_poses(shot_dir)
	else:
		print("NOTE 没跑实机截图段：要带窗口并设 T684_SHOT_DIR，跑全是 210 条，这里只有前面 67 条")
	DirAccess.remove_absolute(TEST_OPTIONS)
	XConfig.path_override = previous_options
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _check_walk(s: XState) -> void:
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	for id in SHEETS:
		var a := s.actor(id)
		var cname: String = XTianqiFukong.WALK_NAMES[id]
		check("%d.walk_name" % id, str(a.data().characterName) == cname and int(a.data().characterIndex) == 0)
		var path := XDB.img_path("characters", cname)
		check("%d.walk_path" % id, path == XTianqiFukong.WALK_DIR + cname + ".png")
		var tex := load(path) as Texture2D
		check("%d.walk_size" % id, tex != null and tex.get_size() == Vector2(144, 192))
		var w := XAppearance.walk(cname, 0, tex)
		check("%d.walk_cell" % id, w.cell == Vector2(48, 48) and w.origin == Vector2.ZERO and w.stand == 1
			and w.rows == {2: 0, 4: 1, 6: 2, 8: 3})
		var img := tex.get_image()
		var feet := true
		for row in 4:
			for col in 3:
				var used := img.get_region(Rect2i(col * 48, row * 48, 48, 48)).get_used_rect()
				feet = feet and used.end.y == 48
		check("%d.walk_feet_on_cell_bottom" % id, feet)
		var listed := false
		for c in XChangeClothes.categories().size():
			for d in XChangeClothes.list(c):
				listed = listed or (int(d.get("id", 0)) == id and str(d.get("characterName", "")) == cname)
		check("%d.wardrobe_uses_walk" % id, listed)
		s.flags.erase("tianqi")
		check("%d.xiyou_walk_unchanged" % id, str(XDB.rec("Actors", id).get("characterName", "")) != cname)
		s.flags["tianqi"] = {"rules": 1}
	var run := _hell_party()
	var follower := MVFollower.new()
	follower.member_index = 1
	follower.refresh_image()
	var first := MVFollower.new()
	first.member_index = 0
	first.refresh_image()
	check("leader_and_follower_use_walk", run.battle_members().size() == 2
		and first.character_name == XTianqiFukong.WALK_NAMES[181] and follower.character_name == XTianqiFukong.WALK_NAMES[182]
		and first._tex != null and follower._tex != null)
	first.free()
	follower.free()
	XState.current = s
	XTianqiPlaceholders.unlock_override = {}


## 地狱难度开局（低难度出战栏会清掉超强者），队里只有芙空、咩咩子
func _hell_party() -> XState:
	var starters := XTianqiSkills.ids(XTier.WEAK, true).filter(
		func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var run := XTianqi.start_new_game(3, "lianyu", starters.slice(0, 3))
	XTianqi.take_pending()
	XState.current = run
	run.party.clear()
	run.battle_slots.clear()
	XTianqi._joining = true
	for id in SHEETS:
		run.add_actor(id)
	XTianqi._joining = false
	return run


func _check_forms(s: XState) -> void:
	var fk := s.actor(181)
	var mm := s.actor(182)
	fk.change_level(50)
	mm.change_level(50)
	for route in ["base", "red", "alien"]:
		XTianqiFukong.set_fukong_route(fk, route)
		check("181.form_%s_art" % route, XTianqiFukong.form_of(fk) == "fukong_" + route
			and _texture_path(XAppearance.for_battler(fk)) == ART_DIR + SHEETS[181] + ".png")
	for king in [false, true]:
		XTianqiFukong.set_miemiezi_king(mm, king)
		check("182.king_%s_art" % king, XTianqiFukong.form_of(mm) == ("miemiezi_king" if king else "miemiezi_base")
			and _texture_path(XAppearance.for_battler(mm)) == ART_DIR + SHEETS[182] + ".png")


func _capture_battle_poses(shot_dir: String) -> void:
	seed(684)
	XBattleScene.AUTO_DEFAULT = false
	XBattleScene.force_auto = false
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	XConfig.set_battle_speed(4)
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	var s := _hell_party()

	var battle := XBattleScene.new()
	battle.setup(2, true, false, {
		"specifyBattleback": true,
		"battleback1Name": "DemonCastle1",
		"battleback2Name": "DemonCastle1",
	})
	add_child(battle)
	for _i in range(240):
		if battle.cmd_win != null:
			break
		await get_tree().process_frame
	for _i in range(30):
		await get_tree().process_frame

	var sprites: Array[XBattlerSprite] = []
	for id in SHEETS:
		var sprite: XBattlerSprite = battle.sprites.get(s.actor(id))
		check("%d.live_battle_uses_own_art" % id, sprite != null and _texture_path(sprite.look).ends_with(SHEETS[id] + ".png"))
		if sprite == null:
			return
		sprite.set_physics_process(false)
		sprites.append(sprite)
	DirAccess.make_dir_recursive_absolute(shot_dir)
	var shots := {"walk": "01_idle", "damage": "02_damage", "skill": "03_skill", "victory": "04_victory", "dead": "05_dead"}
	for action in shots:
		if action != "walk" and battle.cmd_win != null:
			battle.cmd_win.hide()
		for sprite in sprites:
			sprite.set_motion(action)
			sprite._frame = 1
			sprite._apply()
			var body := sprite.sprite as Sprite2D
			var expected: Rect2 = sprite.look.frame(action, 1).get("rect", Rect2())
			check("%d.live_%s" % [sprite.battler.actor_id, action], sprite.motion == action
				and body.region_rect == expected and body.offset == Vector2(0, -64)
				and is_equal_approx(sprite.body_scale, 99.0 / 104.0)
				and sprite.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
				and body.texture_filter != CanvasItem.TEXTURE_FILTER_LINEAR)
		# 先退出上一张的绘制信号回调，再等下一次实际绘制。
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var file := shot_dir.path_join(shots[action] + ".png")
		check("shot." + action, get_viewport().get_texture().get_image().save_png(file) == OK)
	for action in XAppearance.MOTIONS:
		for i in sprites.size():
			sprites[i].set_motion(action)
			var frames: int = sprites[i].look.frame_count(action)
			for f in frames:
				sprites[i]._frame = f
				sprites[i]._apply()
				check("%d.live_all.%s%d" % [sprites[i].battler.actor_id, action, f],
					(sprites[i].sprite as Sprite2D).region_rect == sprites[i].look.frame(action, f).get("rect"))
	battle.queue_free()
	await get_tree().process_frame
