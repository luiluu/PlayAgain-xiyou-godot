class_name XTianqiReidHalo
extends Node2D
## 【cc·天启篇·未经审查】轮回者·里德（183）背后的六道神环（T925）：战斗一套侧环，地图正、背、左、右各一套；另管六枚图标。
## - 素材：content/tianqi/reid_halo/（halo_atlas.png＋halo.json，由 03_转换工具/里德神环图集.py 从定稿打包；2 倍密度，画的时候 ×0.5）。
## - 亮哪颗、指哪颗：只读 XTianqiReid.wheel（next 是当前道，walked 是本轮走过的），这里不另记规则。
##   演出时实时状态已经是结算后的，所以先看读数里的快照（XBattleLogic.view_of 的 reid）和 reid_dao／reid_layer 事件带的 wheel。
## - 节点挂在战斗精灵或地图角色下面，跟着走；倒下、隐身、演出藏人时一起不见。人死后转世站起再亮。
## - 呼吸光、光点跟「画面特效」走（XGraphics.fx_on，省电模式也算关），关着时不建也不画。
## 只有 183 会挂（普通里德 11 号、西游档都不挂）。回退：ENABLED＝false（不画环，图标照旧）。

static var ENABLED := true

const DIR := "res://content/tianqi/reid_halo/"
const NODE := "reid_halo"
const ICON_BASE := 370000  # 370001～370006＝人、畜、鬼、修、地、天；370007～370009＝轮回·一～三（「天」加层数角标）
const ICONS := ["realm_ren", "realm_chu", "realm_gui", "realm_xiu", "realm_di", "realm_tian", "layer_1", "layer_2", "layer_3"]
const REALMS := ["ren", "chu", "gui", "xiu", "di", "tian"]  # 同 XTianqiReid 的 0～5
const DIR_KEYS := {2: "front", 4: "left", 6: "right", 8: "back"}
const SCALE := 0.5
const WALKED := 0.55  # 本轮走过的道：亮珠叠多浓
const TURN_SEC := 0.28  # 指针转一格
const LIGHT_SPEED := 5.0  # 珠子每秒亮暗多少
const FLASH_SEC := 0.7
const FADE_SEC := 0.2
const GLOW := 0.3  # 呼吸光平均浓度
const GLOW_SWING := 0.15
const DOTS := 6
const DROP_MAX := 40.0  # 后排靠上的站位环最多往下挪多少
const DROP_SIDE := 0.6  # 每往下挪 1，再往人后挪多少（只往下挪「地」珠会落到头后面）
const MATE_GAP := 40.0  # 地图：别人离这么远，身体就不跟里德叠
const NEAR := 240.0  # 地图：离得更远的不用细看（最大的行走图也够不着环）
const SINK := 1
const LOW := 2

static var _views := {}
static var _atlas: Texture2D = null
static var _icons := {}
static var _rings := {}
static var _add: CanvasItemMaterial = null

var host: Node2D  # XBattlerSprite 或 MVCharacter
var actor: XActor
var on_map := false
var key := "battle"
var target := 0  # 指针指着哪道（0～5）
var levels := PackedFloat32Array([0, 0, 0, 0, 0, 0])
var flash_left := 0.0

var _base: Node2D
var _glow: Node2D
var _top: Node2D
var _dots: CPUParticles2D
var _from := 0
var _turn := 1.0
var _fade := -1.0
var _flash_gain := 1.0
var _snap := {}
var _seen_view = null
var _fx := false
var _fx_wait := 0.0
var _clock := 0.0
var _poll := 0.0
var _live := {}
var _dirty := true
var _flip := false
var _home := Vector2.INF
var _drop := Vector2.ZERO


# ---- 素材 ----

static func views() -> Dictionary:
	if _views.is_empty() and ResourceLoader.exists(DIR + "halo_atlas.png"):
		var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + "halo.json"))
		if d is Dictionary:
			_atlas = load(DIR + "halo_atlas.png")
			_views = d.views
	return _views


static func is_icon(index: int) -> bool:
	return index > ICON_BASE and index <= ICON_BASE + ICONS.size()


static func icon_texture(index: int) -> AtlasTexture:
	if _icons.has(index):
		return _icons[index]
	var p := DIR + "icons/icon_%s.png" % ICONS[index - ICON_BASE - 1]
	if not ResourceLoader.exists(p):
		return null
	var a := AtlasTexture.new()
	a.atlas = load(p)
	a.region = Rect2(Vector2.ZERO, a.atlas.get_size())
	_icons[index] = a
	return a


# ---- 挂上、摘下 ----

static func of(n: Node) -> XTianqiReidHalo:
	return n.get_node_or_null(NODE) as XTianqiReidHalo if n != null else null


static func _wants(a) -> bool:
	return a is XActor and int(a.actor_id) == XTianqiReid.ACTOR and ENABLED and XTianqiReid.own(a) and not views().is_empty()


static func _mount(n: Node2D, a: XActor, map: bool) -> XTianqiReidHalo:
	var h := XTianqiReidHalo.new()
	h.name = NODE
	h.host = n
	h.actor = a
	h.on_map = map
	n.add_child(h)
	if not map:
		n.move_child(h, 0)  # 压在影子、身体下面
	h._sync(0.0)
	return h


static func _unmount(n: Node) -> void:
	var h := of(n)
	if h != null:
		if h.on_map:
			h._sink(false)
		n.remove_child(h)
		h.queue_free()


## 战斗精灵每帧问一次（XBattlerSprite._process，只对我方）
static func update_sprite(sp) -> void:
	if int(sp.battler.actor_id) != XTianqiReid.ACTOR:
		return
	var h := of(sp)
	if _wants(sp.battler) and not sp._look_key.contains("|card"):  # 换装卡换了形象的不画（同地图更衣）
		if h == null:
			_mount(sp, sp.battler, false)
	elif h != null:
		_unmount(sp)


## 地图：队首、跟随的行走图定下来时问一次（XMapScene.refresh_party_sprites）。更衣换了形象的不画
static func update_map(ch) -> void:
	var a = ch.walking_actor()
	var want: bool = _wants(a) and str(ch.pose_original) == str(a.data().characterName) and int(ch.character_index) == int(a.data().characterIndex)
	var h := of(ch)
	if h != null and (not want or h.actor != a):
		_unmount(ch)
		h = null
	if want and h == null:
		_mount(ch, a, true)


## 演出播到 reid_dao／reid_layer（XBattleScene._play）：换成事件带的轮盘；走满六道闪一次
static func note(sp, l: Dictionary) -> void:
	var h := of(sp)
	if h == null:
		return
	h._sync(0.0)
	if str(l.type) == "reid_dao" and bool(l.get("skipped", false)) and (l.wheel.walked as Array).size() >= 6:
		return  # 「转」走满第六格：后面紧跟 reid_layer，等它来了先闪完再转指针
	h._snap = l.wheel
	if str(l.type) == "reid_layer":
		h.flash_left = FLASH_SEC
		h._flash_gain = XSkin4A.flash_gain(XSkin4A.battle_speed_mult())  # 变速高时闪得弱，不刺眼
	h._sync(0.0)


# ---- 状态 ----

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_base = _layer(_draw_base)
	_top = _layer(_draw_top)


func _layer(painter: Callable) -> Node2D:
	var n := Node2D.new()
	n.draw.connect(painter.bind(n))  # 画在触发的那个节点上：关特效时待删的旧光圈还可能再画一帧
	add_child(n)
	return n


## 此刻该照哪份轮盘：演出中照快照，平时读实时
func wheel() -> Dictionary:
	if not on_map:
		var v: Dictionary = host.view
		if _seen_view == null or not is_same(v, _seen_view):
			_seen_view = v
			if v.has("reid"):
				_snap = v.reid
			elif v.is_empty():
				_snap = {}
		return _snap if not _snap.is_empty() else XTianqiReid.wheel(actor)
	if _live.is_empty() or _poll <= 0.0:  # 地图上只有起手道会变，不用每帧查
		_poll = 0.25
		_live = XTianqiReid.wheel(actor)
	return _live


func _shown() -> bool:
	if on_map:
		return not host.transparent and host.opacity > 0 and not host._anim_hidden and host.tile_id <= 0
	var dead: bool = host.view.dead if not host.view.is_empty() else actor.is_dead()
	return not dead


func _process(delta: float) -> void:
	_sync(delta)


func _sync(delta: float) -> void:
	_place()
	var show := _shown()
	if _fade < 0.0 or on_map:  # 地图透明当场跟着；战斗里倒下、站起淡出淡入
		_fade = 1.0 if show else 0.0
	else:
		_fade = move_toward(_fade, 1.0 if show else 0.0, delta / FADE_SEC)
	visible = _fade > 0.0 and (on_map or host.sprite.visible)  # 演出藏人、闪烁当场跟着
	modulate.a = _fade * (host.opacity / 255.0 if on_map else minf(1.0, host.sprite.modulate.a))
	if not show:
		flash_left = 0.0
	_poll -= delta
	_clock += delta
	_lights(delta)
	_effects(delta)
	if _dirty:
		_dirty = false
		_top.queue_redraw()


func _place() -> void:
	var at: Vector2
	var k: float
	var next_key := key
	if on_map:
		at = host.frames_shift() - Vector2(0, 0 if host.is_object() else 6)  # 行走图底边，同 MVCharacter._draw_body
		k = SCALE
		next_key = DIR_KEYS.get(host.direction, "front")
	else:
		k = SCALE * host.body_scale
		if _home != host.home:
			_home = host.home
			_drop = drop_at(_home, k)
		at = host.sprite.position + _drop
		if _flip != host.mirrored:
			_flip = host.mirrored
			_dirty = true
	if position != at:
		position = at
	if scale.x != k:
		scale = Vector2(k, k)
	if next_key != key or _views.is_empty():
		key = next_key
		_base.queue_redraw()
		if _glow != null:
			_glow.queue_redraw()
		_dirty = true
	if on_map:
		var front := bool(views()[key].front)
		var under := _under(front)
		z_index = -2 if under == LOW else (0 if front else -1)  # 正、左、右：在同层人物下面一层；背面：在里德人前
		_sink(front and under == SINK)


## 战斗：后排靠上的站位（两排错开 4 人的「后上」）环顶伸进右上队伍栏，往下挪到「天」珠亮着时也露全，
## 同时往人后挪一点，「地」珠不被头挡住；别的站位是 0。
## 队伍栏按展开的高度算，收起、展开时环不动
static func drop_at(home: Vector2, k: float) -> Vector2:
	if not XUiSkin.on() or home.x < XSkinSideStatus.panel_x() or XState.current == null:
		return Vector2.ZERO
	var v: Dictionary = views().battle
	var bottom := XSkinSideStatus.row_pos(XState.current.battle_members().size()).y + XSkinSideStatus.PAD_Y
	var y := clampf(ceilf(bottom - home.y - (v.parts.orb_tian_lit[5] - v.foot[1]) * k), 0.0, DROP_MAX)
	return Vector2(roundf(y * DROP_SIDE), y)


## 地图背面：环在里德人前，前面（画面上方）的人本来先画，会被环盖住。这时里德连环一起沉一层，那个人画在环上面。
func _sink(on: bool) -> void:
	if host.priority_type == 1:  # 别的优先级由 MVCharacter 自己定
		host.z_index = -1 if on else 0


## 环不盖地图上的任何人（里德自己除外）。队友、别的角色都看，图案真挨着环才算：
## - SINK：背面，同层的人在前面——里德连环沉一层；
## - LOW：沉了也不对的（人离得太近，里德会被压在下面；或那个人本来就在「角色下方」一层）——环单独放到最下面，里德不动。
## 跟队友正好叠在一格（刚进图）时看不见队友，照常画
func _under(front: bool) -> int:
	var map = host._map_scene()
	if not map is XMapScene:
		return 0
	var ring := ring_rect(key)
	var out := 0
	for list in [map.events, map.followers, [map.player]]:
		for c in list:
			if c == null or c == host or c.priority_type == 2 or (not front and c.priority_type == 1):
				continue
			var gap: Vector2 = c.position - host.position
			if absf(gap.x) > NEAR or absf(gap.y) > NEAR or not _is_person(c):
				continue
			if c.priority_type == 1 and (gap.y > 0.0 or (gap.length() < 1.0 and not c is MVEvent)):
				continue
			if not _body(c).intersects(Rect2(ring.position - gap, ring.size)):
				continue
			if c.priority_type == 0 or (gap.y > -MATE_GAP and absf(gap.x) < MATE_GAP):
				return LOW
			out = SINK
	return out


## 看得见的角色图。「角色下方」一层里带「!」的是地上的物件（地毯、法阵），不算人
static func _is_person(c) -> bool:
	if not c.visible or c.character_name == "" or c.tile_id > 0 or c.transparent or c.opacity <= 0 or c._anim_hidden:
		return false
	return c.priority_type != 0 or not c.is_object()


## 行走图占的框（相对那个角色自己，同 MVCharacter._draw_body）
static func _body(c) -> Rect2:
	var cell: Vector2 = Vector2(c._walk.cell.x, c._walk.cell.y) if c._tex != null else Vector2.ZERO
	return Rect2(c.frames_shift() - Vector2(cell.x / 2.0, cell.y + (0.0 if c.is_object() else 6.0)), cell)


## 一个朝向的环（连珠子、指针）占的框，相对里德的站位点
static func ring_rect(k: String) -> Rect2:
	if not _rings.has(k):
		var v: Dictionary = views()[k]
		var r := Rect2()
		for p in v.parts.values():
			var one := Rect2((Vector2(p[4], p[5]) - _vec(v.foot)) * SCALE - Vector2(0, 6), Vector2(p[2], p[3]) * SCALE)
			r = one if r.size == Vector2.ZERO else r.merge(one)
		_rings[k] = r
	return _rings[k]


func _lights(delta: float) -> void:
	var w := wheel()
	var first := _from == 0 and _turn >= 1.0 and levels == PackedFloat32Array([0, 0, 0, 0, 0, 0])
	var flashing := flash_left > 0.0
	flash_left = maxf(0.0, flash_left - delta)
	if not flashing and int(w.next) != target:  # 闪完才转去新一轮
		_from = target
		target = int(w.next)
		_turn = 1.0 if first else 0.0
		_dirty = true
	if _turn < 1.0:
		_turn = minf(1.0, _turn + delta / TURN_SEC)
		_dirty = true
	var walked: Array = w.walked
	for i in 6:
		var want := 1.0 if flashing or i == target else (WALKED if walked.has(i) else 0.0)
		if levels[i] != want:
			levels[i] = want if first else move_toward(levels[i], want, delta * LIGHT_SPEED * (2.0 if flashing else 1.0))
			_dirty = true


# ---- 呼吸光、光点 ----

func _effects(delta: float) -> void:
	_fx_wait -= delta
	if _fx_wait <= 0.0:
		_fx_wait = 0.5
		var want := XGraphics.fx_on()
		if want != _fx:
			_fx = want
			if want:
				_make_fx()
			else:
				_drop_fx()
	if _glow == null:
		return
	var a := GLOW + GLOW_SWING * sin(_clock * 2.2)
	if flash_left > 0.0:
		a += _flash_gain * sin(PI * flash_left / FLASH_SEC)
	_glow.modulate.a = minf(a, 1.0)
	if _dots != null:
		_dots.emitting = visible
		_dots.color = Color(REALM_COLORS[target], 0.8)


const REALM_COLORS := [Color("ffdc6e"), Color("5cf094"), Color("c488ff"), Color("ff72ac"), Color("ff9c4e"), Color("56d6ff")]


func _make_fx() -> void:
	if _add == null:
		_add = CanvasItemMaterial.new()
		_add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow = _layer(_draw_glow)
	_glow.material = _add
	move_child(_glow, 1)  # 环身之上、珠子和指针之下
	if on_map:
		return
	var v: Dictionary = views().battle
	_dots = CPUParticles2D.new()
	_dots.amount = DOTS
	_dots.lifetime = 1.8
	_dots.local_coords = true
	_dots.position = _vec(v.center) - _vec(v.foot)
	_dots.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_dots.emission_rect_extents = _vec(v.size) * 0.45
	_dots.direction = Vector2(0, -1)
	_dots.spread = 15.0
	_dots.gravity = Vector2.ZERO
	_dots.initial_velocity_min = 8.0
	_dots.initial_velocity_max = 20.0
	_dots.scale_amount_min = 1.5
	_dots.scale_amount_max = 3.0
	_dots.use_fixed_seed = true  # 不抽全局随机数
	_dots.seed = 925
	_dots.material = _add
	add_child(_dots)


func _drop_fx() -> void:
	for n in [_glow, _dots]:
		if n != null:
			n.queue_free()
	_glow = null
	_dots = null


# ---- 画 ----

static func _vec(a: Array) -> Vector2:
	return Vector2(a[0], a[1])


## 画一件：按定稿画布的位置摆，脚底在原点
func _part(n: Node2D, part: String, alpha := 1.0, flip := false, pivot := Vector2.ZERO) -> void:
	if alpha <= 0.0:
		return
	var v: Dictionary = _views[key]
	var p: Array = v.parts[part]
	var r := Rect2(Vector2(p[4], p[5]) - _vec(v.foot) - pivot, Vector2(p[2], p[3]))
	if flip:
		r.size.x = -r.size.x  # 引擎约定：宽为负＝原地左右翻
	n.draw_texture_rect_region(_atlas, r, Rect2(p[0], p[1], p[2], p[3]), Color(1, 1, 1, alpha))


func _draw_base(n: Node2D) -> void:
	_part(n, "ring_empty")


func _draw_glow(n: Node2D) -> void:
	_part(n, "ring_glow_add")


func _draw_top(_n: Node2D) -> void:
	var e := ease(_turn, -2.0)
	for i in 6:
		if i == target or i == _from or flash_left > 0.0:
			_part(_top, "arc_tint_" + REALMS[i], levels[i] if i != target or _turn >= 1.0 else maxf(levels[i], e))
	_pointer(e)
	for i in 6:
		if levels[i] < 1.0:
			_part(_top, "orb_%s_dim" % REALMS[i], 1.0, _flip)
	for i in 6:
		_part(_top, "orb_%s_lit" % REALMS[i], levels[i], _flip)


## 定稿每道一张指针（侧环有透视，长短不同）：转的时候旧的往新的转并淡出、新的从旧的位置转来并淡入，停下来就是定稿那张
func _pointer(e: float) -> void:
	if _turn >= 1.0:
		_part(_top, "pointer_" + REALMS[target])
		return
	var v: Dictionary = _views[key]
	var pivot := _vec(v.center) - _vec(v.foot)
	var gap := wrapf(deg_to_rad(float(v.angles[target]) - float(v.angles[_from])), -PI, PI)
	_top.draw_set_transform(pivot, gap * e)
	_part(_top, "pointer_" + REALMS[_from], 1.0 - e, false, pivot)
	_top.draw_set_transform(pivot, gap * (e - 1.0))
	_part(_top, "pointer_" + REALMS[target], e, false, pivot)
	_top.draw_set_transform(Vector2.ZERO)
