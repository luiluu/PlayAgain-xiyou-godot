extends Node
## T684：验证天启篇专属战斗图、MV 动作格顺序及切回西游档的隔离。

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
	check("reid_keeps_original_sheet", _texture_path(XAppearance.for_battler(s.actor(11))).ends_with("/Actor11_1.png"))
	var shot_dir := OS.get_environment("T684_SHOT_DIR")
	if shot_dir != "" and DisplayServer.get_name() != "headless":
		await _capture_battle_poses(shot_dir)
	DirAccess.remove_absolute(TEST_OPTIONS)
	XConfig.path_override = previous_options
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


func _capture_battle_poses(shot_dir: String) -> void:
	seed(684)
	XBattleScene.AUTO_DEFAULT = false
	XBattleScene.force_auto = false
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	XConfig.set_battle_speed(4)
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	var starters := XTianqiSkills.ids(XTier.WEAK, true).filter(
		func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", starters.slice(0, 3))
	XTianqi.take_pending()
	XState.current = s
	s.party.clear()
	s.battle_slots.clear()
	XTianqi._joining = true
	for id in SHEETS:
		s.add_actor(id)
	XTianqi._joining = false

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
	battle.queue_free()
	await get_tree().process_frame
