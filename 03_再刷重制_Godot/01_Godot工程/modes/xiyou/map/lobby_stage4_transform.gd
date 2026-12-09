class_name XLobbyStage4Transform
extends Node2D
## 【cc·大厅四阶·未经审查】西游大厅三阶→四阶实机变身演出（T743，设计稿 v0.5 第 4 节，D321／D322）。
## 由 XMapScene.play_stage4_transform() 建在 lobby_fx 下，放完（自然、跳过、取消）走同一个收尾后发 finished。
## 9.0 真实秒：0.0–0.8 运镜并截两张快照（地表 z≤-8、旧前景 z=10）→ 0.8 热切帧（refresh_stage4 交出旧涡、盖快照、设起始值，画面不变）
## → ① 漩涡胀大 → ② 地面逐块崩成浮岛（快照按格撤）→ ③ 四色根茎爬满四角 → 回镜。关画面特效／省电走 2.5 秒简版。
## 快照没出帧（无头、读回为空、超时）就在 0.25 秒黑幕里瞬间热切（路径④），BGM 由入口按凭据交还。

signal finished(cancelled: bool)

const DURATION := 9.0
const HOT_CUT := 0.8
const SIMPLE_DURATION := 2.5
const SIMPLE_HOT_CUT := 0.5
const SNAP_EXTRA_WAIT := 1.0
const SKIP_GUARD := 0.5
const BLACK_FADE := 0.25
const RELEASE_WAIT := 1.0
const FIRST_FRAME_CLAMP := 0.25
const VORTEX_PX := Vector2(696, 936)
const VORTEX_CELL := Vector2(14.5, 19.5)
const OLD_VORTEX_FROM := Vector2(696, 920)
const OLD_VORTEX_SCALE := 2.0
const GRID := Vector2i(29, 33)
const MAP_PX := Vector2(1392, 1584)
const TS := 48
const GROUND_BIT := 19
const FRONT_BIT := 20
const GROUND_Z := -5
const LIVE_LIFT_Z := -4
const FRONT_Z := 10
## 撤格：抖 SHAKE 秒 → 下沉 SINK 像素、变暗、FADE 秒内淡掉。可走格同圈晚 WALK_DELAY 秒；噪声 ±NOISE
const SHAKE := 0.12
const FADE := 0.35
const SINK := 8.0
const DARKEN := 0.45
const WALK_DELAY := 0.5
const NOISE := 0.04
const FOOT_RADIUS := 5.5
const COLLAPSE_SEED := 0x743
const DEBRIS_MAX := 120
const ROOTS_GROWTH_PATH := "res://content/lobby/hall_stage4_roots_growth.png"
const INPUT_LAYER := 87   # 地图黑幕（80）之上、三阶漫画（88）之下
const SFX_BUS := "XiyouStage4Transform"
const SFX_LIMITER_CEILING_DB := -1.5
const SFX_LIMITER_RELEASE := 0.1

## 测试用：无头时用一张占位图当快照，让流程照完整版跑（不验像素）；关着时无头一律走路径④
static var TEST_FAKE_SNAPSHOT := false
## 测试用：快照永远不出帧（验超时降级）
static var TEST_SNAPSHOT_NEVER := false
## 测试用：镜头不动、不震（热切帧前后逐像素比对要同一机位）
static var TEST_STILL_CAMERA := false
## 测试用：像素路径新曲预载失败／末帧换曲失败（验 BGM 矩阵的坏流两行）
static var TEST_FAIL_BGM_PRELOAD := false
static var TEST_FAIL_BGM_REPLACE := false

static var _collapse_shader: Shader
static var _roots_shader: Shader

var host: XMapScene
var fx: XLobbyCorruption
var simple := false
var t := 0.0
var frozen := false          # 测试：冻结时间，用 seek() 定格
var hot_cut_done := false
var hot_cut_frame := -1
var skipped := false
var degraded := false        # 走了路径④（快照失败或热切那一刻 A 组失效）
var done := false
var cancelled := false
var debris_spawned := 0
var snapshot_ok := false
var peak_texture_mem := 0.0
var _snap_state := 0         # 0 未截／截中，1 成功，-1 失败
var _snap_waited := 0.0
var _ground_snap: ImageTexture
var _front_snap: ImageTexture
var _ground_image: Image
var _ground_sprite: Sprite2D
var _front_sprite: Sprite2D
var _ground_mat: ShaderMaterial
var _front_mat: ShaderMaterial
var _times_tex: ImageTexture
var _times := {}             # Vector2i → 撤格时刻
var _walk := {}              # Vector2i → true（可走格）
var _old_vortex: Sprite2D    # 交出来的三阶涡（B 成立时），演出持有、结束释放
var _s3_vortex: Sprite2D     # B 不成立时留在 lobby_fx 的三阶涡（临时提层）
var _s3_vortex_z := 0
var _lifted := []            # [[CanvasItem, z_index, z_as_relative]] 热切后会被地表快照盖住的活节点，临时提到 -4
var _marks := {}             # CanvasItem → 原 visibility_layer
var _viewports: Array[SubViewport] = []
var _roots: CanvasItem
var _roots_material: Material
var _roots_mat: ShaderMaterial
var _foreground: CanvasItem
var _veil: CanvasItem
var _debris_node: Node2D
var _debris := []            # [{p, v, c, life, size}]
var _debris_cells := {}
var _rng := RandomNumberGenerator.new()
var _shake_rng := RandomNumberGenerator.new()
var _cam_target := Vector2.ZERO
var _cam_shake := Vector2.ZERO
var _fx_frozen := false      # 截快照那一帧起到热切停住 lobby_fx 逐帧动画（光尘、角光呼吸、三阶涡帧），热切帧才能和快照逐像素一致
var _vortex_frame0 := 0
var _input_layer: CanvasLayer
var _black: ColorRect
var _black_phase := 0        # 0 无，1 变黑，2 亮回
var _black_t := 0.0
var _skip_pending := false
var _skip_hold := {}         # 跳过那一下按着的键：{kind, id, device}
var _held_released := true
var _echo_guard := false
var _sfx: Array[AudioStreamPlayer] = []
var _cues := []              # [[时刻, 名字, 音量 0..1, 音调 0..2]]
var _cue_index := 0
var sfx_played := 0          # 已实际发声的 cue 数（T761：全量发声，0 丢弃）
var sfx_dropped := 0         # 未能发声的 cue 数（应恒为 0）
var sfx_played_names: Array[String] = []
var _first_frame := true
var _finished_emitted := false
var _started_ms := 0
var _finished_ms := 0


## 撤格时刻（纯函数，测试同用）：格心到涡心 (14.5,19.5) 的格距 r；足迹内 2.5＋0.7·r/5.5，足迹外 3.2＋2.0·(r−5.5)/(r_max−5.5)，
## 足迹外可走格再晚 0.5；n 是固定种子噪声 ±0.04。方形足迹四角的 24 格 r>5.5，归节拍②开头（P3-11）。
static func collapse_time(cell: Vector2i, walkable: bool) -> float:
	var r := (Vector2(cell) + Vector2(0.5, 0.5)).distance_to(VORTEX_CELL)
	var n := (_hash01(cell) * 2.0 - 1.0) * NOISE
	if r <= FOOT_RADIUS:
		return 2.5 + 0.7 * r / FOOT_RADIUS + n
	return 3.2 + 2.0 * (r - FOOT_RADIUS) / (r_max() - FOOT_RADIUS) + n + (WALK_DELAY if walkable else 0.0)


static func r_max() -> float:
	var best := 0.0
	for corner in [Vector2(0, 0), Vector2(GRID.x - 1, 0), Vector2(0, GRID.y - 1), Vector2(GRID.x - 1, GRID.y - 1)]:
		best = maxf(best, (corner + Vector2(0.5, 0.5)).distance_to(VORTEX_CELL))
	return best


## 这一格的快照在 t 时刻还剩多少不透明度（1 完整，0 撤完）；简版不按格撤
static func collapse_alpha(cell_time: float, at: float) -> float:
	return 1.0 - clampf((at - cell_time - SHAKE) / FADE, 0.0, 1.0)


## 这一格快照的位移（像素）：抖动期横向 ±1.5，之后下沉到 8
static func collapse_offset(cell_time: float, phase: float, at: float) -> Vector2:
	var u := clampf((at - cell_time - SHAKE) / FADE, 0.0, 1.0)
	var s := at - cell_time
	var x := 0.0
	if s >= 0.0 and s < SHAKE:
		x = roundf(sin(s * 90.0 + phase * TAU) * 1.5)
	return Vector2(x, SINK * u)


static func _hash01(cell: Vector2i) -> float:
	var h := (cell.x * 73856093) ^ (cell.y * 19349663) ^ COLLAPSE_SEED
	h = (h ^ (h >> 13)) * 1274126177
	return float((h ^ (h >> 16)) & 0xFFFF) / 65535.0


static func _phase01(cell: Vector2i) -> float:
	return _hash01(cell + Vector2i(101, 37))


## 可走格：从南门 (14,29) 按四向通行连通的格，扣掉挡路三格
static func walk_cells(lower: MVTilemap) -> Dictionary:
	var south := Vector2i(14, 29)
	var visited := {south: true}
	var queue: Array[Vector2i] = [south]
	var steps := {2: Vector2i.DOWN, 4: Vector2i.LEFT, 6: Vector2i.RIGHT, 8: Vector2i.UP}
	var i := 0
	while i < queue.size():
		var here := queue[i]
		i += 1
		for dir in steps:
			var there: Vector2i = here + steps[dir]
			if not visited.has(there) and lower.is_valid(there) and lower.is_passable(here.x, here.y, dir) \
					and lower.is_passable(there.x, there.y, 10 - dir):
				visited[there] = true
				queue.append(there)
	for c in XLobbyCorruption.VORTEX_CELLS:
		visited.erase(c)
	return visited


## 漫画 18.5 秒的预载（lobby_transform_prepare）：A 组、巨涡两件走 V1b 同一读取入口，着色器建好；不截图、不改画面，可重复调
static func preload_assets() -> void:
	var ground := XLobbyCorruption.stage4_ground_textures()
	XLobbyCorruption._stage4_vortex_textures(ground)
	_shaders()


static func _shaders() -> void:
	if _collapse_shader == null:
		_collapse_shader = Shader.new()
		_collapse_shader.code = """shader_type canvas_item;
render_mode blend_premul_alpha;
uniform sampler2D times : filter_nearest;
uniform float at = 0.0;
uniform float fade = 1.0;
uniform bool cells = true;
uniform vec2 drop = vec2(0.0);
const vec2 MAP = vec2(1392.0, 1584.0);
void fragment() {
	vec2 px = UV * MAP - drop;
	vec4 c = vec4(0.0);
	if (!cells) {
		if (px.x >= 0.0 && px.y >= 0.0 && px.x < MAP.x && px.y < MAP.y) {
			c = texelFetch(TEXTURE, ivec2(floor(px)), 0);
		}
	} else {
		ivec2 cell = ivec2(floor(px / 48.0));
		vec4 e = texelFetch(times, cell, 0);
		float tc = (e.r * 255.0 * 256.0 + e.g * 255.0) / 1000.0 - 1.0;
		float u = clamp((at - tc - 0.12) / 0.35, 0.0, 1.0);
		float s = at - tc;
		vec2 off = vec2(0.0, 8.0 * u);
		if (s >= 0.0 && s < 0.12) {
			off.x = round(sin(s * 90.0 + e.b * 6.2831853) * 1.5);
		}
		vec2 src = floor(px - off);
		if (ivec2(floor(src / 48.0)) == cell && u < 1.0) {
			c = texelFetch(TEXTURE, ivec2(src), 0);
			c.rgb *= 1.0 - 0.45 * u;
			c *= 1.0 - u;
		}
	}
	COLOR = c * fade;
}"""
	if _roots_shader == null:
		_roots_shader = Shader.new()
		_roots_shader.code = """shader_type canvas_item;
uniform float growth = 0.0;
uniform bool has_map = false;
uniform sampler2D growth_map : filter_linear;
const vec2 MAP = vec2(1392.0, 1584.0);
const vec2 CENTER = vec2(696.0, 936.0);
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 px = UV * MAP;
	float g;
	if (has_map) {
		g = texture(growth_map, UV).r;
	} else {
		g = clamp(length(px - CENTER) / 1050.0 * 0.88 + hash(floor(px / 24.0)) * 0.12, 0.0, 1.0);
	}
	float edge = 0.04;
	float lim = growth * (1.0 + edge);
	COLOR.a *= 1.0 - smoothstep(lim - edge, lim, g);
}"""


func setup(map: XMapScene, lobby: XLobbyCorruption) -> void:
	host = map
	fx = lobby
	name = "Stage4Transform"
	simple = not XLobbyCorruption.fx_on()
	_rng.seed = COLLAPSE_SEED
	_shake_rng.seed = COLLAPSE_SEED + 1
	_shaders()
	_walk = walk_cells(host.lower)
	_build_input_layer()
	_build_sfx()
	_started_ms = Time.get_ticks_msec()
	_cam_target = VORTEX_PX - host.camera.get_screen_center_position() + host.cine_offset
	host.cine_hold = true
	host.cine_offset = Vector2.ZERO
	_capture()


func total() -> float:
	return SIMPLE_DURATION if simple else DURATION


func hot_cut_time() -> float:
	return SIMPLE_HOT_CUT if simple else HOT_CUT


# —— 快照 ——

func _capture() -> void:
	if TEST_SNAPSHOT_NEVER:
		return
	if DisplayServer.get_name() == "headless":
		if TEST_FAKE_SNAPSHOT:
			var image := Image.create_empty(int(MAP_PX.x), int(MAP_PX.y), false, Image.FORMAT_RGBA8)
			image.fill(Color(0.35, 0.33, 0.40))
			_ground_image = image
			_ground_snap = ImageTexture.create_from_image(image)
			var front := Image.create_empty(int(MAP_PX.x), int(MAP_PX.y), false, Image.FORMAT_RGBA8)
			_front_snap = ImageTexture.create_from_image(front)
			_collect_live_only()
			_snap_state = 1
		else:
			_snap_state = -1
		return
	for tm in [host.lower, host.upper]:
		_reveal_all_chunks(tm)
	var ground: Array[CanvasItem] = []
	var front: Array[CanvasItem] = []
	_collect(host, 0, [], ground, front)
	for item in ground:
		_mark(item, GROUND_BIT)
	for item in front:
		_mark(item, FRONT_BIT)
	_freeze_fx(true)
	var vg := _snap_viewport(GROUND_BIT, false)
	var vf := _snap_viewport(FRONT_BIT, true)
	await RenderingServer.frame_post_draw
	if not is_instance_valid(self) or done:
		_unmark()
		_free_viewports()
		return
	peak_texture_mem = maxf(peak_texture_mem, Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED))
	_unmark()
	var gi := vg.get_texture().get_image()
	var fi := vf.get_texture().get_image()
	_free_viewports()
	if not _valid_snapshot(gi, true) or not _valid_snapshot(fi, false):
		_snap_state = -1
		return
	_ground_image = gi
	_ground_snap = ImageTexture.create_from_image(gi)
	_front_snap = ImageTexture.create_from_image(fi)
	_snap_state = 1


## 主视口还没显示过的图块块先全部显示（全图截图要它们；显示后本来就一直留着）
static func _reveal_all_chunks(tm: MVTilemap) -> void:
	if tm == null or not is_instance_valid(tm) or tm._hidden_left == 0:
		return
	for c in tm._chunks:
		var part: CanvasItem = c.static
		if not part.visible:
			part.visible = true
			if c.water != null:
				(c.water as CanvasItem).visible = true
				c.dirty = false
			tm._hidden_left -= 1


## 整棵地图树按有效 z 分拣：z≤-8 进地表快照、z=10 进前景快照（庆典横幅 11、粒子 20 是活节点不截）。
## 只给要截的项和它的祖先追加遮罩位；某个祖先自己会画（如 NPC 事件）就不截它，改成活节点临时提层，免得把人物画进地面。
func _collect(node: Node, parent_z: int, chain: Array, ground: Array[CanvasItem], front: Array[CanvasItem]) -> void:
	var old_vortex := fx.stage4_layer("vortex_s3")
	for child in node.get_children():
		if child == self or child is CanvasLayer or child is Viewport or not child is CanvasItem:
			continue
		var item := child as CanvasItem
		if not item.visible or item == old_vortex:
			continue
		var z := item.z_index + (parent_z if item.z_as_relative else 0)
		var kind := 1 if z <= -8 else (2 if z == FRONT_Z else 0)
		var clean := chain.all(func(a): return a[1] == kind or not _draws_self(a[0]))
		if kind != 0 and clean:
			(ground if kind == 1 else front).append(item)
		elif kind == 1 or (kind == 0 and z <= GROUND_Z):
			# 地表层里挂在会自己画的节点下（NPC 脚影）、或夹在 -7～-5 的活节点：热切后会被地表快照盖住，临时提到 -4
			_lift(item)
			continue
		var next := chain.duplicate()
		next.append([item, kind])
		_collect(item, z, next, ground, front)


## 无头占位快照时只做提层，不打遮罩位
func _collect_live_only() -> void:
	var ground: Array[CanvasItem] = []
	var front: Array[CanvasItem] = []
	_collect(host, 0, [], ground, front)


static func _draws_self(item: CanvasItem) -> bool:
	if item is MVTilemap:
		return (item as MVTilemap)._chunks.is_empty()
	if item.get_class() != "Node2D":
		return true
	if not item.draw.get_connections().is_empty():
		return true
	var scr: Script = item.get_script()
	while scr != null:
		for m in scr.get_script_method_list():
			if str(m.name) == "_draw":
				return true
		scr = scr.get_base_script()
	return false


func _lift(item: CanvasItem) -> void:
	for row in _lifted:
		if is_instance_valid(row[0]) and row[0] == item:
			return
	_lifted.append([item, item.z_index, item.z_as_relative])


func _apply_lifts() -> void:
	for row in _lifted:
		if not is_instance_valid(row[0]):
			continue
		var item: CanvasItem = row[0]
		item.z_as_relative = false
		item.z_index = LIVE_LIFT_Z


func _restore_lifts() -> void:
	for row in _lifted:
		if not is_instance_valid(row[0]):
			continue
		var item: CanvasItem = row[0]
		item.z_index = row[1]
		item.z_as_relative = row[2]
	_lifted.clear()


func _mark(item: CanvasItem, bit: int) -> void:
	var n: Node = item
	while n != null and n is CanvasItem:
		var ci := n as CanvasItem
		if not _marks.has(ci):
			_marks[ci] = ci.visibility_layer
		ci.visibility_layer |= 1 << bit
		if n == host:
			break
		n = n.get_parent()


func _unmark() -> void:
	for ci in _marks:
		if is_instance_valid(ci):
			ci.visibility_layer = _marks[ci]
	_marks.clear()


func _snap_viewport(bit: int, transparent: bool) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = "Stage4Snap%d" % bit
	vp.size = Vector2i(MAP_PX)
	vp.transparent_bg = transparent
	vp.world_2d = host.get_viewport().world_2d
	vp.canvas_cull_mask = 1 << bit
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(vp)
	_viewports.append(vp)
	return vp


func _free_viewports() -> void:
	for vp in _viewports:
		if is_instance_valid(vp):
			remove_child(vp)
			vp.free()
	_viewports.clear()


func viewport_count() -> int:
	var n := 0
	for vp in _viewports:
		if is_instance_valid(vp):
			n += 1
	return n


static func _valid_snapshot(image: Image, opaque: bool) -> bool:
	if image == null or image.is_empty() or image.get_size() != Vector2i(MAP_PX):
		return false
	if not opaque:
		return true
	var first := image.get_pixel(0, 0)
	for y in range(0, int(MAP_PX.y), 99):
		for x in range(0, int(MAP_PX.x), 87):
			if not image.get_pixel(x, y).is_equal_approx(first):
				return true
	return false


# —— 热切 ——

func _hot_cut() -> void:
	hot_cut_done = true
	hot_cut_frame = Engine.get_process_frames()
	var b_ready := not XLobbyCorruption._stage4_vortex_textures(XLobbyCorruption.stage4_ground_textures()).is_empty()
	fx.set_stage4_reveal(0.0)
	fx.refresh_stage4(b_ready)
	if not fx._s4_art_ready or not fx._s4_applied:
		# 热切这一刻 A 组失效：同一帧撤快照、按路径④收尾（画面即 T729 三阶退回）
		degraded = true
		fx.set_stage4_reveal(1.0)
		_restore_lifts()
		return
	fx.set_stage4_reveal(0.0)
	_freeze_fx(false)
	_old_vortex = fx.take_old_vortex() if fx._s4_vortex_ready else null
	if _old_vortex != null:
		_vortex_frame0 = _old_vortex.frame
		add_child(_old_vortex)
		_old_vortex.z_as_relative = false
		_old_vortex.z_index = LIVE_LIFT_Z
		_old_vortex.visible = true
	else:
		_s3_vortex = fx.stage4_layer("vortex_s3") as Sprite2D
		if _s3_vortex != null:
			_s3_vortex_z = _s3_vortex.z_index
			_s3_vortex.z_index = LIVE_LIFT_Z
	_apply_lifts()
	_build_times()
	_ground_mat = ShaderMaterial.new()
	_ground_mat.shader = _collapse_shader
	_ground_mat.set_shader_parameter("times", _times_tex)
	_ground_mat.set_shader_parameter("at", 0.0)
	_ground_mat.set_shader_parameter("cells", not simple)
	_ground_sprite = _snap_sprite("Stage4GroundSnapshot", _ground_snap, GROUND_Z, _ground_mat)
	_debris_node = Node2D.new()
	_debris_node.name = "Stage4Debris"
	_debris_node.z_as_relative = false
	_debris_node.z_index = GROUND_Z
	_debris_node.draw.connect(_draw_debris)
	add_child(_debris_node)
	_front_mat = ShaderMaterial.new()
	_front_mat.shader = _collapse_shader
	_front_mat.set_shader_parameter("times", _times_tex)
	_front_mat.set_shader_parameter("cells", false)
	_front_sprite = _snap_sprite("Stage4FrontSnapshot", _front_snap, FRONT_Z, _front_mat)
	_roots = fx.stage4_layer("roots")
	if _roots != null:
		_roots_material = _roots.material
		_roots_mat = ShaderMaterial.new()
		_roots_mat.shader = _roots_shader
		var growth_map := XLobbyCorruption._load_stage4_texture(ROOTS_GROWTH_PATH, MAP_PX)
		_roots_mat.set_shader_parameter("has_map", growth_map != null)
		if growth_map != null:
			_roots_mat.set_shader_parameter("growth_map", growth_map)
		_roots_mat.set_shader_parameter("growth", 0.0)
		_roots.material = _roots_mat
	_foreground = fx.stage4_layer("foreground")
	if _foreground != null:
		_foreground.modulate.a = 0.0
	_veil = fx.stage4_layer("veil")
	if _veil != null:
		_veil.modulate.a = 0.0
	host._stage4_fade_old_bgm()


func _freeze_fx(on: bool) -> void:
	if on == _fx_frozen or not is_instance_valid(fx):
		return
	if on and not fx.is_processing():
		return
	_fx_frozen = on
	fx.set_process(not on)


func _snap_sprite(label: String, tex: Texture2D, z: int, mat: Material) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = label
	sprite.texture = tex
	sprite.centered = false
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.z_as_relative = false
	sprite.z_index = z
	sprite.material = mat
	add_child(sprite)
	return sprite


func _build_times() -> void:
	var image := Image.create_empty(GRID.x, GRID.y, false, Image.FORMAT_RGBA8)
	for y in GRID.y:
		for x in GRID.x:
			var c := Vector2i(x, y)
			var tc := collapse_time(c, _walk.has(c))
			_times[c] = tc
			var ms := clampi(int(roundf((tc + 1.0) * 1000.0)), 0, 65535)
			image.set_pixel(x, y, Color8(ms >> 8, ms & 0xFF, int(_phase01(c) * 255.0), 255))
	_times_tex = ImageTexture.create_from_image(image)


## 测试用：不挂地图，按给定可走格算撤格时刻表
func _build_times_for(walk: Dictionary) -> void:
	_walk = walk
	_build_times()


func cell_time(c: Vector2i) -> float:
	return float(_times.get(c, 0.0))


func is_walk(c: Vector2i) -> bool:
	return _walk.has(c)


# —— 逐帧 ——

func _process(delta: float) -> void:
	if done:
		return
	var real_dt := delta / maxf(Engine.time_scale, 0.001)
	if _first_frame:
		_first_frame = false
		real_dt = minf(real_dt, FIRST_FRAME_CLAMP)
	if not frozen:
		step(real_dt)


## 推进 dt 真实秒（测试可直接调）
func step(dt: float) -> void:
	if done:
		return
	if _black_phase != 0:
		_step_black(dt)
		return
	if _skip_pending:
		_skip_pending = false
		_begin_black(true)
		return
	var hc := hot_cut_time()
	var next := t + dt
	if not hot_cut_done and next >= hc:
		t = hc
		if _snap_state == 1:
			_hot_cut()
			if degraded:
				_finish_now()
				return
		elif _snap_state == -1 or _snap_waited >= SNAP_EXTRA_WAIT:
			_begin_black(false)
			return
		else:
			# 到点还没出帧：画面保持三阶、镜头停在机位，最多再等 1 秒（演出总长跟着顺延）
			_snap_waited += next - maxf(hc, t)
			_apply_time()
			return
	t = next
	if t >= total():
		t = total()
		_apply_time()
		_finish_now()
		return
	_apply_time()


## 把画面摆到时刻 t（测试 seek 用；只在热切后有意义）
func seek(at: float) -> void:
	t = at
	_apply_time()


func _apply_time() -> void:
	_update_camera()
	_play_cues()
	if not hot_cut_done:
		return
	if simple:
		var k := clampf((t - SIMPLE_HOT_CUT) / 1.5, 0.0, 1.0)
		_ground_mat.set_shader_parameter("fade", 1.0 - k)
		_front_mat.set_shader_parameter("fade", 1.0 - k)
		if _old_vortex != null:
			_old_vortex.modulate.a = 1.0 - k
		_set_growth(1.0)
		if _roots != null:
			_roots.modulate.a = k
		fx.set_stage4_reveal(k)
		if _foreground != null:
			_foreground.modulate.a = k
		if _veil != null:
			_veil.modulate.a = k
		return
	_ground_mat.set_shader_parameter("at", t)
	# ① 旧涡胀大淡出
	if _old_vortex != null:
		var g := _ease((t - 0.8) / 2.0)
		_old_vortex.scale = Vector2.ONE * lerpf(1.0, OLD_VORTEX_SCALE, g)
		_old_vortex.position = OLD_VORTEX_FROM.lerp(VORTEX_PX, g)
		_old_vortex.modulate.a = 1.0 - clampf((t - 2.6) / 0.6, 0.0, 1.0)
		_old_vortex.frame = (_vortex_frame0 + int((t - hot_cut_time()) * 12.0)) % 32 if XLobbyCorruption.fx_on() else 8
	if _veil != null:
		_veil.modulate.a = clampf((t - 3.0) / 1.0, 0.0, 1.0)
	# ② 前景快照碎落、新前景淡入
	var fu := clampf((t - 4.6) / 0.8, 0.0, 1.0)
	_front_mat.set_shader_parameter("fade", 1.0 - fu)
	_front_mat.set_shader_parameter("drop", Vector2(0.0, roundf(14.0 * fu * fu)))
	if _foreground != null:
		_foreground.modulate.a = clampf((t - 4.8) / 0.8, 0.0, 1.0)
	_update_debris()
	# ③ 根茎、角光、粒子、浮砖
	var r := clampf((t - 6.0) / 2.2, 0.0, 1.0)
	_set_growth(_ease_out(r))
	fx.set_stage4_reveal(r)


func _set_growth(v: float) -> void:
	if _roots_mat != null:
		_roots_mat.set_shader_parameter("growth", v)


static func _ease(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func _ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)


## 镜头：0→热切 缓动到涡心机位，最后 0.8（简版 0.5）秒缓动回到原位，末帧精确归零；震动叠在偏移里（不调 shake_screen）
func _update_camera() -> void:
	var back := 0.5 if simple else 0.8
	var k := 0.0
	if t <= hot_cut_time():
		k = _ease(t / hot_cut_time())
	elif t >= total() - back:
		k = 1.0 - _ease((t - (total() - back)) / back)
	else:
		k = 1.0
	var amp := 0.0 if simple or not XLobbyCorruption.fx_on() else shake_amp(t)
	_cam_shake = Vector2.ZERO
	if amp > 0.0 and not frozen:
		_cam_shake = Vector2(roundf(_shake_rng.randf_range(-amp, amp)), roundf(_shake_rng.randf_range(-amp, amp) * 0.6))
	if TEST_STILL_CAMERA:
		k = 0.0
		_cam_shake = Vector2.ZERO
	host.cine_offset = _cam_target * k + _cam_shake
	if t >= total():
		host.cine_offset = Vector2.ZERO
	host._apply_camera_offset()


static func shake_amp(at: float) -> float:
	if at < 0.8:
		return 0.0
	if at < 3.2:
		return lerpf(2.0, 4.0, (at - 0.8) / 2.4)
	if at < 6.0:
		if absf(at - 4.5) < 0.12:
			return 8.0
		return lerpf(4.0, 6.0, (at - 3.2) / 2.8)
	if at < 8.2:
		return lerpf(4.0, 0.0, clampf((at - 6.0) / 1.2, 0.0, 1.0))
	return 0.0


# —— 碎屑（只给非走格，每格 ≤3 粒；关画面特效不出）——

func _update_debris() -> void:
	if not XLobbyCorruption.fx_on() or frozen:
		return
	if _ground_image != null:
		for c in _times:
			if _walk.has(c) or _debris_cells.has(c) or t < float(_times[c]) + SHAKE:
				continue
			_debris_cells[c] = true
			if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(VORTEX_CELL) <= FOOT_RADIUS:
				continue
			var base := _ground_image.get_pixel(c.x * TS + TS / 2, c.y * TS + TS / 2)
			for i in _rng.randi_range(1, 3):
				if _debris.size() >= DEBRIS_MAX:
					break
				var p := Vector2(c * TS) + Vector2(_rng.randf_range(8, 40), _rng.randf_range(8, 40))
				_debris.append({"p": p, "v": Vector2(_rng.randf_range(-20, 20), _rng.randf_range(10, 40)),
					"c": base.darkened(_rng.randf_range(0.1, 0.4)), "life": 0.6, "size": _rng.randf_range(3.0, 6.0)})
				debris_spawned += 1
	var dt := 1.0 / 60.0
	for d in _debris:
		d.v.y += 220.0 * dt
		d.p += d.v * dt
		d.life -= dt
	_debris = _debris.filter(func(d): return d.life > 0.0)
	_debris_node.queue_redraw()


func _draw_debris() -> void:
	for d in _debris:
		var k: float = clampf(d.life / 0.6, 0.0, 1.0)
		var s: float = d.size * k
		var c: Color = d.c
		c.a = k
		_debris_node.draw_rect(Rect2(d.p - Vector2(s, s) * 0.5, Vector2(s, s)), c)


# —— 音效（复用库内 SE，按 cue 独立播放器零丢弃＋子总线硬限幅防削波，跳过或结束立即停）——

## 专属子总线（挂在 XiyouSE 前，受玩家 SE 音量与静音控制；加一道 -1.5 dBFS 硬限幅保证 True Peak <= -1 dBFS）
static func ensure_sfx_bus() -> String:
	XConfig.ensure_loaded()
	XAudio.ensure_buses()
	var idx := AudioServer.get_bus_index(SFX_BUS)
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, SFX_BUS)
		AudioServer.set_bus_send(idx, XAudio.bus("SE"))
	var has_limiter := false
	for e in AudioServer.get_bus_effect_count(idx):
		if AudioServer.get_bus_effect(idx, e) is AudioEffectHardLimiter:
			has_limiter = true
			break
	if not has_limiter:
		var lim := AudioEffectHardLimiter.new()
		lim.pre_gain_db = 0.0
		lim.ceiling_db = SFX_LIMITER_CEILING_DB
		lim.release = SFX_LIMITER_RELEASE
		AudioServer.add_bus_effect(idx, lim)
	return SFX_BUS


func _build_sfx() -> void:
	var bus_name := ensure_sfx_bus()
	if simple:
		_cues = [[0.0, "Darkness3", 0.45, 0.8], [0.5, "Earth4", 0.55, 1.0]]
	else:
		_cues = [[0.0, "Darkness3", 0.45, 0.8], [0.8, "Earth2", 0.45, 1.0], [0.8, "Absorb2", 0.48, 0.6], [2.0, "Earth2", 0.58, 1.0]]
		var at := 3.2
		var i := 0
		while at < 6.0:
			_cues.append([at, "Collapse%d" % (i % 4 + 1), 0.24, 1.0])
			at += _rng.randf_range(0.25, 0.4)
			i += 1
		_cues.append([4.5, "Crash", 0.55, 1.0])
		for b in [3.7, 4.9, 5.6]:
			_cues.append([b, "Break", 0.34, 1.0])
		_cues.append_array([[6.0, "Earth4", 0.48, 1.0], [6.0, "Darkness1", 0.22, 1.0], [6.4, "Absorb1", 0.45, 0.5], [7.3, "Absorb1", 0.45, 0.5]])
		_cues.sort_custom(func(a, b): return a[0] < b[0])
	for k in _cues.size():
		var p := AudioStreamPlayer.new()
		p.name = "Stage4Sfx%d" % k
		p.bus = bus_name
		add_child(p)
		_sfx.append(p)


func _play_cues() -> void:
	while _cue_index < _cues.size() and float(_cues[_cue_index][0]) <= t:
		var idx := _cue_index
		var cue: Array = _cues[idx]
		_cue_index += 1
		if frozen or t - float(cue[0]) > 0.3:
			continue
		var path := XDB.audio_path("se", str(cue[1]))
		if path == "" or idx >= _sfx.size():
			sfx_dropped += 1
			continue
		var p := _sfx[idx]
		p.stream = load(path)
		p.volume_db = linear_to_db(float(cue[2]))
		p.pitch_scale = float(cue[3])
		p.play()
		sfx_played += 1
		sfx_played_names.append(str(cue[1]))


func _stop_sfx() -> void:
	for p in _sfx:
		if is_instance_valid(p):
			p.stop()


# —— 输入（全屏吃掉，不加按钮与提示字；0.5 秒后的新按下才算跳过）——

func _build_input_layer() -> void:
	_input_layer = CanvasLayer.new()
	_input_layer.name = "Stage4Input"
	_input_layer.layer = INPUT_LAYER
	add_child(_input_layer)
	var catcher := Control.new()
	catcher.name = "Catcher"
	catcher.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	_input_layer.add_child(catcher)
	_black = ColorRect.new()
	_black.name = "Black"
	_black.color = Color.BLACK
	_black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_black.modulate.a = 0.0
	_input_layer.add_child(_black)


func _input(e: InputEvent) -> void:
	if _echo_guard:
		# 演出已交还：只吃跳过那一下的按住重复（echo），松开就走；别的输入照常给后面的旁白与地图
		var id := _press_id(e)
		if not id.is_empty() and id == _skip_hold:
			if _is_press(e):
				return
			if e is InputEventKey and e.echo or e.is_pressed():
				XKeyMap.handled(self)
			elif not e.is_pressed():
				_held_released = true
				queue_free()
		return
	if not (e is InputEventKey or e is InputEventJoypadButton or e is InputEventScreenTouch \
			or e is InputEventMouseButton or e is InputEventJoypadMotion or e is InputEventMouseMotion \
			or e is InputEventScreenDrag or e is InputEventAction):
		return
	var hold := _press_id(e)
	if not hold.is_empty():
		var pressed := _is_press(e)
		if pressed and not done and not skipped and _black_phase == 0 and t >= SKIP_GUARD and not frozen:
			_skip_hold = hold
			_held_released = false
			_skip_pending = true
			skipped = true
		elif not pressed and hold == _skip_hold:
			_held_released = true
	XKeyMap.handled(self)


static func _press_id(e: InputEvent) -> Dictionary:
	if e is InputEventKey:
		return {"kind": "key", "id": int(e.physical_keycode) if e.physical_keycode != 0 else int(e.keycode)}
	if e is InputEventJoypadButton:
		return {"kind": "pad", "id": int(e.button_index), "device": e.device}
	if e is InputEventScreenTouch:
		return {"kind": "touch", "id": int(e.index)}
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		return {"kind": "mouse", "id": int(e.button_index)}
	return {}


static func _is_press(e: InputEvent) -> bool:
	if e is InputEventKey:
		return e.pressed and not e.echo
	return e.pressed


## 等满 1 秒还按着：节点留下来只吃这一键的 echo，直到松开（长按不翻掉后面的 after 旁白，P3-13）
func still_held() -> bool:
	return not _held_released and not _skip_hold.is_empty()


func enter_echo_guard() -> void:
	_echo_guard = true
	if is_instance_valid(_input_layer):
		_input_layer.queue_free()


## 演出画完后，跳过那一下若还按着，继续吃输入直到松开（最多 1 秒真实时间）
func hold_input_until_release() -> void:
	var waited := 0
	var limit := Time.get_ticks_msec() + int(RELEASE_WAIT * 1000.0)
	while not _held_released and not _skip_hold.is_empty() and Time.get_ticks_msec() < limit and is_inside_tree():
		await get_tree().process_frame
		waited += 1


# —— 黑幕（跳过、降级）——

func _begin_black(from_skip: bool) -> void:
	_black_phase = 1
	_black_t = 0.0
	if not from_skip:
		degraded = true
	_stop_sfx()


func _step_black(dt: float) -> void:
	_black_t += dt
	if _black_phase == 1:
		_black.modulate.a = clampf(_black_t / BLACK_FADE, 0.0, 1.0)
		if _black_t >= BLACK_FADE:
			_land_final()
			_black_phase = 2
			_black_t = 0.0
	elif _black_phase == 2:
		_black.modulate.a = 1.0 - clampf(_black_t / BLACK_FADE, 0.0, 1.0)
		if _black_t >= BLACK_FADE:
			_black.modulate.a = 0.0
			_finish_now()


## 黑幕里一次落到终态：还没热切就先热切（快照没好就瞬间热切），撤快照、释放旧涡、揭示到 1、镜头归零
func _land_final() -> void:
	if not hot_cut_done:
		if _snap_state == 1 and not degraded:
			_hot_cut()
		else:
			hot_cut_done = true
			hot_cut_frame = Engine.get_process_frames()
			degraded = true
			fx.refresh_stage4()
	_cleanup_visuals()


# —— 收尾（自然、跳过、取消共用）——

func _finish_now() -> void:
	if done:
		return
	if not hot_cut_done:
		hot_cut_done = true
		degraded = true
		fx.refresh_stage4()
	_cleanup_visuals()
	done = true
	_finished_ms = Time.get_ticks_msec()
	_emit_finished(false)


func elapsed_real() -> float:
	return (_finished_ms - _started_ms) / 1000.0


func _cleanup_visuals() -> void:
	_freeze_fx(false)
	_stop_sfx()
	_unmark()
	_free_viewports()
	for node in [_ground_sprite, _front_sprite, _debris_node]:
		if is_instance_valid(node):
			node.get_parent().remove_child(node)
			node.queue_free()
	_ground_sprite = null
	_front_sprite = null
	_debris_node = null
	_debris.clear()
	_ground_snap = null
	_front_snap = null
	_ground_image = null
	if is_instance_valid(_old_vortex):
		remove_child(_old_vortex)
		_old_vortex.queue_free()
	_old_vortex = null
	if is_instance_valid(_s3_vortex):
		_s3_vortex.z_index = _s3_vortex_z
	_s3_vortex = null
	_restore_lifts()
	if is_instance_valid(_roots):
		_roots.material = _roots_material
		_roots.modulate.a = 1.0
	if is_instance_valid(_foreground):
		_foreground.modulate.a = 1.0
	if is_instance_valid(_veil):
		_veil.modulate.a = 1.0
	if is_instance_valid(fx):
		fx.set_stage4_reveal(1.0)
	if is_instance_valid(host):
		host.cine_offset = Vector2.ZERO
		host.cine_hold = false
		host._apply_camera_offset()


## 取消（换图、场景释放）：同一清理，发一次 finished(true)
func cancel() -> void:
	if done:
		return
	done = true
	cancelled = true
	_cleanup_visuals()
	_emit_finished(true)


func _emit_finished(was_cancelled: bool) -> void:
	if _finished_emitted:
		return
	_finished_emitted = true
	finished.emit(was_cancelled)


func _exit_tree() -> void:
	if not done:
		cancel()
	else:
		_cleanup_visuals()


## 测试与调试读状态
func state() -> Dictionary:
	return {"t": t, "hot_cut": hot_cut_done, "skipped": skipped, "degraded": degraded, "done": done,
		"ground": is_instance_valid(_ground_sprite), "front": is_instance_valid(_front_sprite),
		"old_vortex": is_instance_valid(_old_vortex), "viewports": viewport_count(), "debris": debris_spawned,
		"lifted": _lifted.size(), "simple": simple, "sfx_total": _cues.size(), "sfx_played": sfx_played, "sfx_dropped": sfx_dropped}
