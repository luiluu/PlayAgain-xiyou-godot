class_name XLobbyStage3Adjacent
extends Node2D
## 相连地图的三、四阶换画。通行与事件仍由原地图驱动。

static var ENABLED := true
static var STAGE4_ENABLED := true

const ART_DIR := "res://content/lobby/adjacent_stage3/"
const ART_DIR_S4 := "res://content/lobby/adjacent_stage4/"
const STAGE4_MAP_SIZES := {
	18: Vector2(1104, 1632), 40: Vector2(1296, 624), 132: Vector2(816, 816),
	187: Vector2(1104, 816), 195: Vector2(2160, 1584), 224: Vector2(912, 1152), 225: Vector2(2160, 1680),
}
const EXCHANGE_MAP := 132
const EXCHANGE_DOOR := Vector2(8, 1)
const ICE_CITY_MAP := 225
const STAGE4_DUST_LIMIT := 24
const DEATH := 0
const WAR := 1
const FAMINE := 2
const PLAGUE := 3
const STAGE4_THEMES := {
	18: [DEATH], 40: [WAR], 132: [FAMINE, PLAGUE], 187: [PLAGUE],
	195: [DEATH, FAMINE], 224: [DEATH], 225: [WAR],
}
const TS := MVTilemap.TS
## 裁掉贴花周围的透明像素后，各贴图在地图像素坐标中的左上角。
const ROOT_ORIGINS := {
	18: Vector2i(206, 177),
	40: Vector2i(119, 169),
	132: Vector2i(52, 45),
	187: Vector2i(0, 192),
	195: Vector2i(105, 70),
	224: Vector2i(190, 209),
	225: Vector2i(68, 175),
}
const FOREGROUND_ORIGINS := {
	18: Vector2i(232, 455),
	40: Vector2i(252, 248),
	132: Vector2i(108, 488),
	195: Vector2i(386, 0),
	224: Vector2i(208, 192),
}
const ANIMATED_MAPS := [187, 195, 225]
const A1 := 0


var _host: XMapScene
var _map_id := 0
var _stage4_art := false
var _dust := PackedVector2Array()
var _dust_time := 0.0
var _dust_themes := PackedInt32Array()
var _door_hum: AudioStreamPlayer


static func attach(map_id: int, lower: MVTilemap, upper: MVTilemap, host: XMapScene = null) -> void:
	var stage4 := XLobbyCorruption.stage4_active()
	var stage4_art := false
	if ENABLED and ROOT_ORIGINS.has(map_id) and XLobbyCorruption.stage3_active():
		if stage4 and XLobbyCorruption.STAGE4_ADJACENT and STAGE4_ENABLED:
			stage4_art = _attach_art(map_id, lower, upper, true)
		if not stage4_art:
			_attach_art(map_id, lower, upper, false)
	if stage4 and (map_id == EXCHANGE_MAP or stage4_art) and is_instance_valid(host):
		if stage4_art and map_id == ICE_CITY_MAP:
			_tint_river_decals(host.events)
		var ambience := XLobbyStage3Adjacent.new()
		ambience.name = "Stage4ExchangeAmbience" if map_id == EXCHANGE_MAP else "Stage4AdjacentAmbience"
		ambience._host = host
		ambience._map_id = map_id
		ambience._stage4_art = stage4_art
		ambience.z_index = -5
		ambience.z_as_relative = false
		lower.add_child(ambience)


static func _attach_art(map_id: int, lower: MVTilemap, upper: MVTilemap, stage4: bool) -> bool:
	var directory := ART_DIR_S4 if stage4 else ART_DIR
	var prefix := directory + "Map%03d_" % map_id
	var size: Vector2 = STAGE4_MAP_SIZES[map_id] if stage4 else Vector2.ZERO
	var ground := _texture(prefix + "ground.png", size)
	var roots := _texture(prefix + "roots.png", size)
	if ground == null or roots == null:
		return false
	var foreground: Texture2D
	if FOREGROUND_ORIGINS.has(map_id):
		foreground = _texture(prefix + "foreground.png", size)
		if foreground == null:
			return false
	var a1: Texture2D
	if map_id in ANIMATED_MAPS:
		a1 = _texture(prefix + "a1.png", Vector2(768, 576) if stage4 else Vector2.ZERO)
		if a1 == null:
			return false

	# 校验全部完成之后，才能改瓦片和画层。
	if a1 != null:
		lower.sheets[A1] = a1
	if stage4 and map_id == ICE_CITY_MAP:
		lower.hide_a1_base_shadows = true
	var art := XLobbyStage3Adjacent.new()
	art.name = "Stage4Adjacent" if stage4 else "Stage3Adjacent"
	lower.add_child(art)
	if stage4:
		art._add_void(lower, map_id, size)
	art._add_sprite("Ground", ground, Vector2i.ZERO, -9)
	art._add_sprite("Roots", roots, Vector2i.ZERO if stage4 else ROOT_ORIGINS[map_id], -8)
	if foreground != null:
		upper.hide()
		art._add_sprite("Foreground", foreground, Vector2i.ZERO if stage4 else FOREGROUND_ORIGINS[map_id], upper.z_index)
	return true


## 原瀑布事件保留帧序与绘制次序。只给四阶的水花调色，让有苔的底色透出下方焦岩与水面。
static func _tint_river_decals(events: Array[MVEvent]) -> void:
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform vec4 blend = vec4(0.0);
varying vec4 tint;
void vertex() { tint = COLOR; }
void fragment() {
	vec4 decal = texture(TEXTURE, UV);
	float light = dot(decal.rgb, vec3(0.299, 0.587, 0.114));
	float saturation = max(max(decal.r, decal.g), decal.b) - min(min(decal.r, decal.g), decal.b);
	float foam = smoothstep(0.32, 0.78, light) * (1.0 - smoothstep(0.12, 0.28, saturation));
	vec3 ember = mix(vec3(0.29, 0.083, 0.089), vec3(0.94, 0.53, 0.28), foam);
	COLOR = vec4(mix(ember, blend.rgb, blend.a), decal.a * mix(0.05, 0.78, foam)) * tint;
}"""
	for event in events:
		if event.character_name == "!fsm_Waterobject01":
			var palette := ShaderMaterial.new()
			palette.shader = shader
			event.material = palette


func _add_void(lower: MVTilemap, map_id: int, size: Vector2) -> void:
	var sky := Node2D.new()
	sky.name = "Stage4AdjVoid"
	sky.z_as_relative = false
	sky.z_index = -10
	# 遮罩按格采样，同时裁掉越过格线的星点和圆晕，桥和 A1 水面完整保留。
	var mask := Image.create_empty(lower.width, lower.height, false, Image.FORMAT_L8)
	mask.fill(Color.WHITE)
	for y in lower.height:
		for x in lower.width:
			if lower.water_at(x, y):
				mask.set_pixel(x, y, Color.BLACK)
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
render_mode unshaded;
uniform sampler2D non_water : filter_nearest, repeat_disable;
varying vec2 tile_px;
void vertex() {
	tile_px = VERTEX;
}
void fragment() {
	vec2 cell = (floor(tile_px / 48.0) + vec2(0.5)) / vec2(textureSize(non_water, 0));
	COLOR.a *= texture(non_water, cell).r;
}"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("non_water", ImageTexture.create_from_image(mask))
	sky.material = material
	sky.draw.connect(_draw_void.bind(sky, map_id, size))
	add_child(sky)


func _draw_void(sky: Node2D, map_id: int, size: Vector2) -> void:
	sky.draw_rect(Rect2(Vector2.ZERO, size), Color("#100C1C"))
	var themes: Array = STAGE4_THEMES[map_id]
	for i in themes.size():
		var origin := size * Vector2(0.5, 0.5)
		if map_id == EXCHANGE_MAP:
			origin.x = size.x * (0.25 + 0.5 * i)
		elif map_id == 195:
			origin.y = size.y * (0.25 + 0.5 * i)
		var ink: Color = XLobbyCorruption.STAGE4_CORNER_COLORS[themes[i]]
		for ring in range(5, 0, -1):
			sky.draw_circle(origin, minf(size.x, size.y) * ring * 0.065, Color(ink, 0.007))
	var stars := RandomNumberGenerator.new()
	stars.seed = map_id
	for i in 160:
		var point := Vector2(stars.randf(), stars.randf()) * size
		sky.draw_circle(point, stars.randf_range(0.7, 1.8), Color(0.60, 0.53, 0.78, stars.randf_range(0.15, 0.45)))


func _ready() -> void:
	set_process(is_instance_valid(_host))


func _process(dt: float) -> void:
	if not is_instance_valid(_host) or _host.map_id != _map_id or get_parent() != _host.lower:
		if _door_hum != null and _door_hum.playing:
			_door_hum.stop()
		return
	var dust_on := _stage4_art and ENABLED and XLobbyCorruption.stage4_active() \
		and XLobbyCorruption.STAGE4_ADJACENT and STAGE4_ENABLED and XLobbyCorruption.fx_on()
	if dust_on and _dust.is_empty():
		_seed_dust()
	elif not dust_on and not _dust.is_empty():
		_dust.clear()
		_dust_themes.clear()
		queue_redraw()
	if dust_on:
		_dust_time += dt
		queue_redraw()

	var level := _door_hum_level()
	if level <= 0.001:
		if _door_hum != null and _door_hum.playing:
			_door_hum.stop()
		return
	if _door_hum == null:
		_door_hum = AudioStreamPlayer.new()
		XAudio.bind(_door_hum, "BGS")
		var path := XDB.audio_path("bgs", "Darkness")
		if not path.is_empty():
			var loop := load(path) as AudioStreamOggVorbis
			if loop != null:
				loop = loop.duplicate()
				loop.loop = true
				_door_hum.stream = loop
		_door_hum.pitch_scale = 0.60
		add_child(_door_hum)
	_door_hum.volume_db = linear_to_db(level)
	if _door_hum.stream != null and not _door_hum.playing:
		_door_hum.play()


func _door_hum_level() -> float:
	if _host.map_id != EXCHANGE_MAP or _host.player == null or _host._in_battle or _host.busy \
			or _host.bgm.stream_paused or not XLobbyCorruption.stage4_active() or not XLobbyCorruption.STAGE4_AUDIO_ENV:
		return 0.0
	return 0.08 * clampf(1.0 - _host.player.real.distance_to(EXCHANGE_DOOR) / 3.0, 0.0, 1.0)


func _seed_dust() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _map_id
	var size: Vector2 = STAGE4_MAP_SIZES[_map_id]
	var themes: Array = STAGE4_THEMES[_map_id]
	var occupied := {}
	for event in _host.events:
		if is_instance_valid(event):
			occupied[event.grid] = true
	for theme_index in themes.size():
		var area := Rect2(Vector2.ZERO, size)
		if _map_id == EXCHANGE_MAP:
			area = Rect2(0.0 if theme_index == 0 else 9.0 * TS, 0.0, 8.0 * TS, size.y)
		elif _map_id == 195:
			area = Rect2(0.0, size.y * 0.5 * theme_index, size.x, size.y * 0.5)
		# 只在格心附近起粒，摆动也留在同一格；NPC、交互格和结界留空。
		for i in range(floori(float(STAGE4_DUST_LIMIT) / themes.size())):
			for attempt in 8:
				var pos := area.position + area.size * Vector2(rng.randf(), rng.randf())
				var cell := Vector2i(pos / TS)
				if occupied.has(cell) or (_map_id == EXCHANGE_MAP and Rect2i(7, 7, 3, 3).has_point(cell)):
					continue
				_dust.append(XLobbyCorruption.cell_px(cell))
				_dust_themes.append(themes[theme_index])
				break


func _draw() -> void:
	for i in _dust.size():
		var phase := _dust_time * 0.8 + i * 1.7
		var point := _dust[i] + Vector2(sin(phase) * 7.0, cos(phase * 0.72) * 5.0)
		var ink := Color(XLobbyCorruption.STAGE4_CORNER_COLORS[_dust_themes[i]], 0.16 + 0.12 * sin(phase))
		match _dust_themes[i]:
			DEATH:
				draw_line(point - Vector2(2, 0), point + Vector2(2, 0), ink)
				draw_line(point - Vector2(0, 2), point + Vector2(0, 2), ink)
			WAR:
				draw_line(point + Vector2(1, 4), point, ink, 1.5)
			FAMINE:
				draw_rect(Rect2(point, Vector2(3, 1)), ink)
			PLAGUE:
				draw_circle(point, 3.0, Color(ink, ink.a * 0.28))
				draw_circle(point, 1.4, ink)


static func _texture(path: String, size: Vector2) -> Texture2D:
	var texture := load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null
	return texture if texture != null and (size == Vector2.ZERO or texture.get_size() == size) else null


func _add_sprite(label: String, texture: Texture2D, origin: Vector2i, depth: int) -> void:
	var sprite := Sprite2D.new()
	sprite.name = label
	sprite.texture = texture
	sprite.centered = false
	sprite.position = origin
	sprite.z_as_relative = false
	sprite.z_index = depth
	add_child(sprite)
