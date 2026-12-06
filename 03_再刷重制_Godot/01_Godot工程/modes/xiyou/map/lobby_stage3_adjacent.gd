class_name XLobbyStage3Adjacent
extends Node2D
## 相连地图的三阶换画。沿用大厅的地面／根脉／前景顺序；通行与事件仍由原地图驱动。

static var ENABLED := true
static var STAGE4_ENABLED := true

const ART_DIR := "res://content/lobby/adjacent_stage3/"
const ART_DIR_S4 := "res://content/lobby/adjacent_stage4/"
const ROOT_ORIGINS_S4 := {132: Vector2i.ZERO}
const FOREGROUND_ORIGINS_S4 := {132: Vector2i.ZERO}
const EXCHANGE_MAP := 132
const EXCHANGE_DOOR := Vector2(8, 1)
const EXCHANGE_DUST_COUNT := 18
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
var _exchange_stage4_art := false
var _dust := PackedVector2Array()
var _dust_time := 0.0
var _door_hum: AudioStreamPlayer


static func attach(map_id: int, lower: MVTilemap, upper: MVTilemap, host: XMapScene = null) -> void:
	var stage4 := XLobbyCorruption.stage4_active()
	var stage4_art := false
	if ENABLED and ROOT_ORIGINS.has(map_id) and XLobbyCorruption.stage3_active():
		if stage4 and XLobbyCorruption.STAGE4_ADJACENT and STAGE4_ENABLED and ROOT_ORIGINS_S4.has(map_id):
			stage4_art = _attach_art(map_id, lower, upper, ART_DIR_S4, ROOT_ORIGINS_S4, FOREGROUND_ORIGINS_S4)
		if not stage4_art:
			_attach_art(map_id, lower, upper, ART_DIR, ROOT_ORIGINS, FOREGROUND_ORIGINS)
	if map_id == EXCHANGE_MAP and stage4 and is_instance_valid(host):
		var ambience := XLobbyStage3Adjacent.new()
		ambience.name = "Stage4ExchangeAmbience"
		ambience._host = host
		ambience._exchange_stage4_art = stage4_art
		ambience.z_index = 1
		ambience.z_as_relative = false
		lower.add_child(ambience)


static func _attach_art(map_id: int, lower: MVTilemap, upper: MVTilemap, directory: String,
		root_origins: Dictionary, front_origins: Dictionary) -> bool:
	var prefix := directory + "Map%03d_" % map_id
	var ground := _texture(prefix + "ground.png")
	var roots := _texture(prefix + "roots.png")
	if ground == null or roots == null:
		return false
	var foreground: Texture2D
	if front_origins.has(map_id):
		foreground = _texture(prefix + "foreground.png")
		if foreground == null:
			return false
	if directory == ART_DIR_S4 and map_id == EXCHANGE_MAP:
		if ground.get_size() != Vector2(816, 816) or roots.get_size() != Vector2(816, 816) \
				or foreground == null or foreground.get_size() != Vector2(816, 816):
			return false
	var animated := map_id in ANIMATED_MAPS
	var a1: Texture2D
	if animated:
		a1 = _texture(prefix + "a1.png")
		if a1 == null:
			return false

	# 四阶任一件缺失时，保留下层 A1 和上层可见性，由调用方整图退回。
	if animated:
		lower.sheets[A1] = a1
	var art := XLobbyStage3Adjacent.new()
	art.name = "Stage4Adjacent" if directory == ART_DIR_S4 else "Stage3Adjacent"
	lower.add_child(art)
	art._add_sprite("Ground", ground, Vector2i.ZERO, -9)
	art._add_sprite("Roots", roots, root_origins[map_id], -8)
	if foreground != null:
		upper.hide()
		art._add_sprite("Foreground", foreground, front_origins[map_id], upper.z_index)
	return true


func _ready() -> void:
	set_process(is_instance_valid(_host))


func _process(dt: float) -> void:
	if not is_instance_valid(_host):
		return
	var dust_on := _exchange_stage4_art and XLobbyCorruption.stage4_active() \
		and XLobbyCorruption.STAGE4_ADJACENT and STAGE4_ENABLED and XLobbyCorruption.fx_on()
	if dust_on and _dust.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 132
		for i in EXCHANGE_DUST_COUNT:
			_dust.append(Vector2(rng.randf_range(3.0, 14.0), rng.randf_range(7.0, 15.0)) * XLobbyCorruption.TS)
	elif not dust_on and not _dust.is_empty():
		_dust.clear()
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


func _draw() -> void:
	for i in _dust.size():
		var phase := _dust_time * 0.8 + i * 1.7
		var point := _dust[i] + Vector2(sin(phase) * 7.0, cos(phase * 0.72) * 5.0)
		var alpha := 0.16 + 0.12 * sin(phase)
		draw_circle(point, 3.0, Color(0.35, 0.80, 1.0, alpha * 0.28))
		draw_circle(point, 1.4, Color(0.49, 0.86, 1.0, alpha))


static func _texture(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path, "Texture2D") else null


func _add_sprite(label: String, texture: Texture2D, origin: Vector2i, depth: int) -> void:
	var sprite := Sprite2D.new()
	sprite.name = label
	sprite.texture = texture
	sprite.centered = false
	sprite.position = origin
	sprite.z_as_relative = false
	sprite.z_index = depth
	add_child(sprite)
