extends Node

const TestEnv := preload("res://tests/xiyou_test_env.gd")
const SaveKit := preload("res://tests/lib/tq_save_kit.gd")
const S4_SIZES := {
	18: Vector2i(1104, 1632), 40: Vector2i(1296, 624), 132: Vector2i(816, 816),
	187: Vector2i(1104, 816), 195: Vector2i(2160, 1584), 224: Vector2i(912, 1152), 225: Vector2i(2160, 1680),
}
const S4_WATER_COLOR := Color("#258A79")
const SCENE := "xiyou_lobby_stage3_adjacent"
const DOORS := {
	132: Vector2i(8, 4),
	187: Vector2i(2, 9),
	195: Vector2i(42, 14),
	18: Vector2i(18, 8),
	40: Vector2i(4, 7),
	224: Vector2i(9, 18),
	225: Vector2i(38, 32),
}
const ORIGINAL_A1 := {
	187: "fsm_C_Inside01_A1",
	195: "fsm_Town01_A1",
	225: "tgw_A1",
}

var _pass := 0
var _total := 0
var _out := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
	_run.call_deferred()


func _check(label: String, passed: bool) -> void:
	_total += 1
	_pass += int(passed)
	if not passed:
		push_error(label)


func _open(id: int, stage: int, tianqi := false, parent: Node = null) -> XMapScene:
	XLobbyCorruption.STAGE_OVERRIDE = stage
	XRift.STAGE4 = stage >= 4
	var state := SaveKit.new_game() if tianqi else XState.new_game(3, 1, [8, 9, 10])
	state.map_id = id
	var door: Vector2i = DOORS[id]
	state.x = door.x
	state.y = door.y
	state.set_variable(20, 33)
	# 截图按已走过前段楼层的存档准备，避开进图补发通知。
	if _out != "":
		state.flags[XStarburstBooks.FLAG] = {"8": 1, "18": 1}
	XState.current = state
	var map := XMapScene.new()
	(parent if parent != null else self).add_child(map)
	return map


func _snapshot(map: XMapScene) -> Dictionary:
	var passage := PackedByteArray()
	for y in map.lower.height:
		for x in map.lower.width:
			for direction in [2, 4, 6, 8]:
				passage.append(int(map.lower.is_passable(x, y, direction)))
	var events := []
	for event in map.events:
		events.append([event.event_id, event.grid, event.page_index, event.data])
	return {"passage": passage, "events": events, "tiles": map.lower.data, "flags": map.lower.flags}


func _sheets(map: XMapScene) -> Array:
	return [map.lower.sheets.duplicate(), map.upper.sheets.duplicate(), map.upper.visible]


func _art(map: XMapScene) -> XLobbyStage3Adjacent:
	return map.lower.get_node_or_null("Stage3Adjacent") as XLobbyStage3Adjacent


func _guarded_map(id: int, stage: int, expect_sheets: Array, tianqi := false) -> Array:
	var map := _open(id, stage, tianqi)
	var label := "Map%03d stage=%d tianqi=%s" % [id, stage, tianqi]
	_check(label + " no overlay", _art(map) == null)
	var sheets := _sheets(map)
	if not expect_sheets.is_empty():
		_check(label + " original sheets and layer visibility", sheets == expect_sheets)
	map.queue_free()
	await get_tree().process_frame
	return sheets


func _active_map(id: int) -> void:
	var map := _open(id, 3)
	var art := _art(map)
	var label := "Map%03d" % id
	_check(label + " mounted", art != null)
	if art == null:
		map.queue_free()
		await get_tree().process_frame
		return
	var ground := art.get_node("Ground") as Sprite2D
	var roots := art.get_node("Roots") as Sprite2D
	var front := art.get_node_or_null("Foreground") as Sprite2D
	_check(label + " full-size ground", ground.texture.get_size() == Vector2(map.lower.width, map.lower.height) * MVTiles.TILE_SIZE)
	_check(label + " roots above ground and below events", ground.z_index < roots.z_index and roots.z_index < 0)
	_check(label + " upper tile order", front.z_index == map.upper.z_index and not map.upper.visible if front else map.upper.visible)
	if ORIGINAL_A1.has(id):
		_check(label + " replacement A1 for native animation",
			map.lower.sheets[0].resource_path.ends_with("%s_a1.png" % label)
			and map.upper.sheets[0].resource_path.ends_with("%s.png" % ORIGINAL_A1[id]))
	var former := _snapshot(map)
	XLobbyStage3Adjacent.ENABLED = false
	var door: Vector2i = DOORS[id]
	await map.load_map(4, 14, 25, 2)
	await get_tree().process_frame
	_check(label + " released after transfer", not is_instance_valid(art))
	await map.load_map(id, door.x, door.y, 2)
	_check(label + " switch restores originals", _art(map) == null and map.upper.visible)
	var originals := _sheets(map)
	if ORIGINAL_A1.has(id):
		_check(label + " original A1 restored", map.lower.sheets[0].resource_path.ends_with("%s.png" % ORIGINAL_A1[id]))
	_check(label + " every passage direction and event position preserved", _snapshot(map) == former)
	map.queue_free()
	await get_tree().process_frame
	XLobbyStage3Adjacent.ENABLED = true

	await _guarded_map(id, 1, originals)
	await _guarded_map(id, 2, originals)
	var tianqi_sheets := await _guarded_map(id, 1, [], true)
	await _guarded_map(id, 3, tianqi_sheets, true)


func _screenshots() -> void:
	DirAccess.make_dir_recursive_absolute(_out)
	XMessageBox.auto = true
	for id in DOORS:
		var map := _open(id, 3)
		for frame in 36:
			await get_tree().process_frame
		map.message.hide()
		for popup in XAchievementPopup._stack:
			if is_instance_valid(popup):
				popup.hide()
		await RenderingServer.frame_post_draw
		var name := "Map%03d_stage3.png" % id
		var error := get_viewport().get_texture().get_image().save_png(_out.path_join(name))
		_check(name, error == OK and _art(map) != null)
		map.queue_free()
		await get_tree().process_frame


func _stage4_fixture(id: int, piece: String, resource: Resource) -> Resource:
	resource.take_over_path(XLobbyStage3Adjacent.ART_DIR_S4 + "Map%03d_%s.png" % [id, piece])
	return resource


func _stage4_art_fixture(size := Vector2i(816, 816), color := Color.TRANSPARENT) -> Texture2D:
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.set_color(0, color)
	texture.gradient.set_color(1, color)
	texture.width = size.x
	texture.height = size.y
	return texture


func _test_stage4_group(map_id: int, chunked := true) -> void:
	var old_chunked := MVTilemap.CHUNKED
	MVTilemap.CHUNKED = chunked
	var size: Vector2i = S4_SIZES[map_id]
	var parts := {"ground": size, "roots": size}
	var has_front := map_id not in [187, 225]
	if has_front:
		parts["foreground"] = size
	if ORIGINAL_A1.has(map_id):
		parts["a1"] = Vector2i(768, 576)
	var tag := "s4.C.%03d.chunked_%s" % [map_id, chunked]

	XLobbyCorruption.STAGE4_ADJACENT = false
	var stage3 := _open(map_id, 4)
	var baseline_sheets := _sheets(stage3)
	var baseline := _snapshot(stage3)
	stage3.queue_free()
	await get_tree().process_frame
	XLobbyCorruption.STAGE4_ADJACENT = true
	var pieces := {}
	for part in parts:
		pieces[part] = _stage4_fixture(map_id, part,
			_stage4_art_fixture(parts[part], S4_WATER_COLOR if part == "a1" else Color.TRANSPARENT))

	for defect: Resource in [Resource.new(), _stage4_art_fixture(Vector2i(32, 32))]:
		var broken_part := "a1" if ORIGINAL_A1.has(map_id) else "roots"
		_stage4_fixture(map_id, broken_part, defect)
		var fallback := _open(map_id, 4)
		_check(tag + ".fallback_" + defect.get_class(),
			_art(fallback) != null and not fallback.lower.has_node("Stage4Adjacent") and _sheets(fallback) == baseline_sheets)
		fallback.queue_free()
		await get_tree().process_frame
		_stage4_fixture(map_id, broken_part, pieces[broken_part])

	var viewport: SubViewport
	if DisplayServer.get_name() != "headless":
		viewport = SubViewport.new()
		viewport.size = size
		viewport.disable_3d = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(viewport)
	var map := _open(map_id, 4, false, viewport)
	var layer := map.lower.get_node_or_null("Stage4Adjacent")
	_check(tag + ".all_layers_and_geometry", layer != null and _art(map) == null and _snapshot(map) == baseline
		and map.upper.visible == (not has_front) and map.upper.sheets == baseline_sheets[1]
		and (not pieces.has("a1") or map.lower.sheets[0] == pieces["a1"]))
	if layer != null:
		var sky := layer.get_child(0) as Node2D
		_check(tag + ".sky_above_lower_first", sky.name == "Stage4AdjVoid" and sky.z_index == -10
			and sky.z_index == map.lower.z_index and not sky.z_as_relative and layer.get_index() == map.lower.get_child_count() - 2
			and layer.get_node("Ground").position == Vector2.ZERO and layer.get_node("Roots").position == Vector2.ZERO
			and (not has_front or layer.get_node("Foreground").position == Vector2.ZERO))
		var ambience_name := "Stage4ExchangeAmbience" if map_id == 132 else "Stage4AdjacentAmbience"
		var ambience := map.lower.get_node(ambience_name) as XLobbyStage3Adjacent
		ambience._process(0.0)
		_check(tag + ".particles_capped", ambience._dust.size() in range(1, 25) and ambience.z_index == -5
			and ambience._dust.size() == ambience._dust_themes.size())
		if viewport != null:
			await _stage4_group_pixels(map, layer, viewport, tag)
		if map_id == 187:
			ambience._dust.clear()
			map.map_id = 204
			ambience._process(0.0)
			_check(tag + ".old_particles_ignore_new_map", ambience._dust.is_empty())
			map.map_id = map_id
	map.queue_free()
	await get_tree().process_frame
	if viewport != null:
		viewport.queue_free()

	var tianqi := _open(map_id, 4, true)
	var current := _sheets(tianqi)
	_check(tag + ".Tianqi_unchanged", not XLobbyCorruption.stage4_active() and _art(tianqi) == null
		and not tianqi.lower.has_node("Stage4Adjacent") and not tianqi.lower.has_node("Stage4AdjacentAmbience")
		and not tianqi.lower.has_node("Stage4ExchangeAmbience") and tianqi.upper.visible
		and (not ORIGINAL_A1.has(map_id) or current[0][0].resource_path.ends_with(ORIGINAL_A1[map_id] + ".png")))
	tianqi.queue_free()
	await get_tree().process_frame
	for part in pieces:
		pieces[part].take_over_path("user://t737-Map%03d-%s.res" % [map_id, part])
	MVTilemap.CHUNKED = old_chunked


func _stage4_group_pixels(map: XMapScene, layer: CanvasItem, view: SubViewport, tag: String) -> void:
	map.camera.enabled = false
	view.canvas_transform = Transform2D.IDENTITY
	map.set_process(false)
	for node in map.get_children():
		if (node is CanvasItem or node is CanvasLayer) and node != map.lower:
			node.hide()
	for child in map.lower.get_children():
		if child is XLobbyStage3Adjacent and child != layer:
			child.hide()
	map.lower._reveal_chunks()
	map.lower.set_process(false)
	layer.hide()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var native := view.get_texture().get_image()
	layer.show()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var rendered := view.get_texture().get_image()

	var lower := map.lower
	var events := {}
	for event in map.events:
		events[event.grid] = true
	var reachable_water := 0
	var event_water := 0
	var map_water := {}
	var non_water := Vector2i(-1, -1)
	for y in lower.height:
		for x in lower.width:
			var cell := Vector2i(x, y)
			var water := lower.water_at(x, y)
			var point := cell * 48 + Vector2i(24, 24)
			var walk := _two_way_passable(lower, cell)
			if not water:
				if not walk and not events.has(cell) and non_water.x < 0 and not _near_color(native.get_pixelv(point), rendered.get_pixelv(point)) \
						and _near_color(rendered.get_pixelv(point), Color("#100C1C")):
					non_water = cell
				continue
			reachable_water += int(walk)
			event_water += int(events.has(cell))
			if not ORIGINAL_A1.has(map.map_id):
				continue
			var key := "walk_or_event_A1" if walk or events.has(cell) else "pure_A1"
			if map_water.has(key):
				continue
			# B～E 可踩饰物可能盖住格心。另取边侧像素证明 A1 仍露出。
			for offset in [Vector2i(24, 24), Vector2i(6, 6), Vector2i(42, 42), Vector2i(6, 42), Vector2i(42, 6)]:
				point = cell * 48 + offset
				if _near_color(native.get_pixelv(point), S4_WATER_COLOR) and _near_color(rendered.get_pixelv(point), native.get_pixelv(point)):
					map_water[key] = point
					break
	_check(tag + ".P3-8_nonwater_abyss", non_water.x >= 0)
	if ORIGINAL_A1.has(map.map_id):
		print("[T737 P3-8] Map", map.map_id, " two_way_A1=", reachable_water, " event_A1=", event_water,
			" water_probes=", map_water, " abyss_cell=", non_water)
	if map.map_id == 187:
		_check(tag + ".P3-8_map187_A1_preserved", reachable_water == 96 and event_water == 96 and map_water.has("walk_or_event_A1"))
	if map.map_id == 195:
		_check(tag + ".P3-8_map195_A1_preserved", reachable_water == 0 and event_water == 0 and map_water.has("pure_A1"))
	if map.map_id == 225:
		_check(tag + ".P3-8_map225_A1_preserved", reachable_water == 3 and event_water == 18
			and map_water.has("pure_A1") and map_water.has("walk_or_event_A1"))


func _two_way_passable(lower: MVTilemap, cell: Vector2i) -> bool:
	for direction: int in [2, 4, 6, 8]:
		var next := cell + MVCharacter.dir_offset(direction)
		if lower.is_valid(next) and lower.is_passable(cell.x, cell.y, direction) \
				and lower.is_passable(next.x, next.y, MVCharacter.reverse_dir(direction)):
			return true
	return false


func _near_color(a: Color, b: Color) -> bool:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b)) <= 8.0 / 255.0


func check_fixture_refs(resources: Array) -> void:
	# ResourceLoader 的路径接管只在资源仍有引用时有效。
	assert(resources.all(func(resource): return is_instance_valid(resource)))


func _test_stage4_exchange() -> void:
	var root := _stage4_fixture(132, "roots", _stage4_art_fixture())
	var ground := _stage4_fixture(132, "ground", _stage4_art_fixture())
	var absent := _stage4_fixture(132, "foreground", Resource.new())
	var fallback := _open(132, 4)
	var fallback_hum := fallback.lower.get_node("Stage4ExchangeAmbience") as XLobbyStage3Adjacent
	fallback.player.locate(8, 2)
	fallback_hum._process(0.0)
	_check("s4.C missing front falls back as a group", _art(fallback) != null and not fallback.lower.has_node("Stage4Adjacent")
		and fallback_hum._dust.is_empty() and fallback_hum._door_hum.playing)
	var original := _snapshot(fallback)
	fallback.queue_free()
	await get_tree().process_frame

	var front := _stage4_fixture(132, "foreground", _stage4_art_fixture())
	var map := _open(132, 4)
	var ambience := map.lower.get_node("Stage4ExchangeAmbience") as XLobbyStage3Adjacent
	var layer := map.lower.get_node("Stage4Adjacent")
	var main_track := map.bgm.stream
	_check("s4.C all three layers at original map origin", layer.has_node("Stage4AdjVoid") and layer.get_child(0).name == "Stage4AdjVoid"
		and layer.get_node("Ground").position == Vector2.ZERO
		and layer.get_node("Roots").position == Vector2.ZERO and layer.get_node("Foreground").position == Vector2.ZERO)
	_check("s4.C passage and events unchanged", _snapshot(map) == original)
	map.player.locate(8, 2)
	XLobbyCorruption.STAGE4_AUDIO_ENV = false
	ambience._process(0.0)
	_check("s4.P3-2-adjacent-only", ambience._dust.size() == 24 and ambience._dust_themes.count(XLobbyStage3Adjacent.FAMINE) == 12
		and ambience._dust_themes.count(XLobbyStage3Adjacent.PLAGUE) == 12 and ambience._door_hum_level() == 0.0)
	XLobbyCorruption.STAGE4_AUDIO_ENV = true
	var old_fx := XConfig.flag("codexScreenFx")
	XConfig._values.codexScreenFx = false
	ambience._process(0.0)
	_check("s4.P3-2-fx-off", ambience._dust.is_empty() and ambience._door_hum.playing and map.bgm.stream == main_track
		and map._bgm_name == "TCLH-47" and map.bgm.pitch_scale == 1.0)
	map.player.locate(8, 5)
	ambience._process(0.0)
	_check("s4.P3-2-hum-limited-to-three-cells", not ambience._door_hum.playing)
	XConfig._values.codexScreenFx = old_fx
	map.queue_free()
	await get_tree().process_frame

	for adjacent_switch in [false, true]:
		XLobbyCorruption.STAGE4_ADJACENT = adjacent_switch
		XLobbyStage3Adjacent.STAGE4_ENABLED = not adjacent_switch
		var old_art := _open(132, 4)
		old_art.player.locate(8, 2)
		var effect := old_art.lower.get_node("Stage4ExchangeAmbience") as XLobbyStage3Adjacent
		effect._process(0.0)
		_check("s4.P3-2-audio-only_%s" % adjacent_switch, _art(old_art) != null and effect._dust.is_empty() and effect._door_hum.playing)
		old_art.queue_free()
		await get_tree().process_frame
	XLobbyCorruption.STAGE4_ADJACENT = true
	XLobbyStage3Adjacent.STAGE4_ENABLED = true
	var tianqi := _open(132, 4, true)
	_check("s4.Map132-Tianqi-no-stage4", not XLobbyCorruption.stage4_active() and not tianqi.refresh_stage4_lobby(true)
		and tianqi.upper.visible and _art(tianqi) == null and not tianqi.lower.has_node("Stage4Adjacent")
		and not tianqi.lower.has_node("Stage4ExchangeAmbience") and tianqi._bgm_name == "TCLH-47")
	check_fixture_refs([root, ground, absent, front])
	tianqi.queue_free()
	await get_tree().process_frame


func _run() -> void:
	TestEnv.isolate(SCENE)
	if _out != "" and DisplayServer.get_name() != "headless":
		await _screenshots()
	else:
		for id in DOORS:
			await _active_map(id)
		await _test_stage4_exchange()
		for id in DOORS:
			await _test_stage4_group(id)
		if DisplayServer.get_name() != "headless":
			await _test_stage4_group(187, false)
		var map := _open(187, 4)
		_check("stage four stays active", _art(map) != null or map.lower.has_node("Stage4Adjacent"))
		await map.load_map(204, 1, 1, 2)
		_check("second-hop map is excluded", _art(map) == null and map.upper.visible)
		map.queue_free()
		await get_tree().process_frame
	XLobbyCorruption.STAGE_OVERRIDE = 0
	print("TEST_RESULT=" + JSON.stringify({"passed": _pass, "total": _total}))
	get_tree().quit.call_deferred(0 if _pass == _total else 1)
