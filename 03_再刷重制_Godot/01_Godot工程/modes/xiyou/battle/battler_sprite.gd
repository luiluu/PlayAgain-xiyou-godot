class_name XBattlerSprite
extends Node2D
## 战斗者图像。取图格式由 XAppearance 决定（默认照正式版：角色 MV 侧视图 9×6／Mx_SuperSV 逐帧，
## 敌人 sv_enemies 单图或 <Sideview Battler: 名> 指定的侧视图；appearances.json 可换成任意格子、逐帧或 Godot 场景）。
## 本节点只按动作名与帧号播放。像素图放大时用最近邻采样保持清晰。

const LOOP := XAppearance.LOOP
## 正式版运行时读数：Sprite_Actor.motionSpeed 6 帧一格，Sprite_Weapon.animationWait 3 帧一格
const MOTION_SPEED := 6
const WEAPON_WAIT := 3

var battler: XBattler
## 演出中的读数（XBattleScene.show_views 设、clear_views 清）；空时读实时状态
var view := {}
var look: XAppearance
var _look_key := ""   # 角色外观键（XAppearance.battler_key）：换装卡换图时变
## 身体：格子/逐帧/单图时是 Sprite2D，场景外观时是场景根节点
var sprite: Node2D
var shadow: Sprite2D
var cursor: Sprite2D
## MV Sprite_Weapon：武器挥动图，挂在角色下（不随身体缩放），(−16, 0) 底边居中
var weapon: Sprite2D
var _weapon_id := 0
var _weapon_pattern := 0
var _weapon_count := 0
var selected := false
## 优化 O-112（全体技能选目标全亮）：同组一起闪的是 selected＋show_cursor=false（不画箭头，箭头只在光标那只）；
## prey＝妖族群攻手选的猎物，闪红。
var show_cursor := true
var prey := false
var _selection_frame := 0
## 图像缩放只作用于身体（MV 缩放 _mainSprite），影子与位置不缩放
var body_scale := 1.0
## dsPassiveSkill SvPngFd：身体放大倍数（XSvPngFd.scale），乘在身体缩放上；v0.28 开战时算一次，v0.51 起装备／状态／技能变了就重算
var fd := 1.0
var _fd_sig := ""
## setup 给的缩放（旧式角色 0.75、敌人 1／精英 1.8）；新增角色有归一档时改用档里的缩放（_show_frame）
var _base_scale := 1.0
## Codex_MiraRavenMultiFrame 站姿归一档（XAppearance.profile，角色 ID ≥ 167 才有）：此刻这一帧的
var _profile := {}
## 渡鸦神话浮空（applyVisual 的 float：−14＋sin((帧＋角色 ID)／22)×1.5，阵亡时 0），加在身体的脚底位置上
var _float_px := 0.0
## 会逐帧播放动作（侧视图、逐帧、场景；敌人单图不播放）
var sv := false
var motion := "walk"
var _frame := 0
var _tick := 0
var home := Vector2.ZERO
var facing_left := true
## YEP_X_AnimatedSVEnemies 呼吸（Sprite_Enemy.updateBreathing：scale = 基础 + cos(帧 / Breathing Speed) × Rate；规则见 XSvEnemy.breathing）
var breathing := false
var breath_speed := 20.0
var breath_rx := 0.001
var breath_ry := 0.02
var _breath_t := 0.0
## 身体材质：hue 是神话敌人色相（载入时改图，先做），blend 是 Sprite.setBlendColor（技能动画目标闪光：rgb 向 blend.rgb 混合 blend.a）
const BODY_SHADER := """
shader_type canvas_item;
uniform float hue = 0.0;
uniform vec4 blend = vec4(0.0);
uniform vec4 rift = vec4(0.0);
uniform bool crisp = false;
varying vec4 tint;
void vertex() { tint = COLOR; }
// 像素柔边（XGraphics，O-370）：最近邻的图放大到非整数倍时，每个像素仍一样大，只在像素交界的一个屏幕像素里过渡。
// 取相邻四个像素自己混（按预乘透明度混，透明边不发黑），过渡宽度按屏幕像素算（fwidth）；采样器仍是最近邻。
void fragment() {
	vec4 c;
	if (crisp) {
		// 内置 TEXTURE 不能当参数传进函数（引擎报错），所以写在这里
		vec2 ps = TEXTURE_PIXEL_SIZE;
		vec2 px = UV / ps - 0.5;
		vec2 fw = max(fwidth(px), vec2(0.0001));
		vec2 i = floor(px);
		vec2 w = clamp((px - i - 0.5) / fw + 0.5, 0.0, 1.0);
		vec4 s00 = texture(TEXTURE, (i + vec2(0.5, 0.5)) * ps);
		vec4 s10 = texture(TEXTURE, (i + vec2(1.5, 0.5)) * ps);
		vec4 s01 = texture(TEXTURE, (i + vec2(0.5, 1.5)) * ps);
		vec4 s11 = texture(TEXTURE, (i + vec2(1.5, 1.5)) * ps);
		s00.rgb *= s00.a; s10.rgb *= s10.a; s01.rgb *= s01.a; s11.rgb *= s11.a;
		c = mix(mix(s00, s10, w.x), mix(s01, s11, w.x), w.y);
		if (c.a > 0.0) { c.rgb /= c.a; }
	} else {
		c = texture(TEXTURE, UV);
	}
	float a = hue * 6.28318;
	vec3 k = vec3(0.57735);
	float ca = cos(a);
	c.rgb = c.rgb * ca + cross(k, c.rgb) * sin(a) + k * dot(k, c.rgb) * (1.0 - ca);
	c.rgb = mix(c.rgb, rift.rgb, rift.a);
	c.rgb = mix(c.rgb, blend.rgb, blend.a);
	COLOR = c * tint;
}
"""
static var _body_shader: Shader


func _init() -> void:
	# 呼吸相位只属于画面：不能抽走战斗规则使用的全局随机数。
	var visual_rng := RandomNumberGenerator.new()
	visual_rng.randomize()
	_breath_t = visual_rng.randf() * TAU


func setup(b: XBattler, sprite_scale: float) -> void:
	battler = b
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	look = XAppearance.for_battler(b)
	_look_key = XAppearance.battler_key(b)
	sv = look.animated()
	if b is XEnemy and look.sideview:
		facing_left = false
	if (b is XActor or (b is XEnemy and XSvEnemy.shadow(b as XEnemy))) and not look.hide_shadow:
		_make_shadow()
	if look.kind == "scene" and look.scene:
		sprite = look.scene.instantiate() as Node2D
		_hook_scene_finished()
	else:
		var body := Sprite2D.new()
		body.centered = true
		body.region_enabled = look.sideview
		sprite = body
	if sprite == null:
		sprite = Sprite2D.new()
	add_child(sprite)
	_make_overlay()
	if b is XEnemy and look.sideview and not look.facing_right:
		_set_flip(true)
	_fixed = XBattleLayout.sheet_size(fixed_scale, look) if b is XActor else 0.0
	_measure_idle()
	_base_scale = _fit if _fixed > 0.0 else sprite_scale
	if b is XActor:
		fd = XSvPngFd.scale(b as XActor)
		_fd_sig = XSvPngFd.signature(b as XActor)
	body_scale = _base_scale * look.scale * fd
	_apply_scale()
	var cursor_name := str(XDB.plugin("YEP_BattleSelectCursor").get("Ally Cursor" if b is XActor else "Enemy Cursor", ""))
	var cp := XDB.img_path("pictures", cursor_name)
	if cp != "":
		cursor = Sprite2D.new()
		cursor.texture = XAppearance.kept_load(cp)
		cursor.offset.y = -cursor.texture.get_height() / 2.0
		cursor.position = Vector2(body_center_x(), _cursor_y())
		cursor.visible = false
		add_child(cursor)
	# EliteEnemyPlugins：神话敌人色相偏移（MV loadBitmap 的 hue）
	if b is XEnemy and (b as XEnemy).elite:
		_body_material().set_shader_parameter("hue", (b as XEnemy).elite_hue)
	sprite.self_modulate = XTianqiGojoTrial.tint(b)  # 天启篇五条悟专属试炼：甚尔／宿傩的影子压暗紫色调（别的战斗者白色）
	set_motion("walk" if b.is_alive() else "dead")
	if not sv:
		_show_frame(look.frame("walk", 0))
	if b is XEnemy:
		XTianqiHorsemenArt.update_sprite(self)


## MV Sprite_Actor.createShadowSprite：Shadow2，中心锚点，y −2（YEP_BattleEngineCore Show Shadows）；Mx_SuperSV <YCyy:true> 隐藏
func _make_shadow() -> void:
	var sp := XDB.img_path("system", "Shadow2")
	if sp != "":
		shadow = Sprite2D.new()
		shadow.texture = XAppearance.kept_load(sp)
		shadow.position.y = -2
		if battler is XEnemy:  # Sprite_Enemy.adjustSVShadowSettings：Shadow Scale auto = 侧视图一格宽 / 64（x、y 同）
			shadow.scale = Vector2.ONE * (look.cell.x / 64.0)
		add_child(shadow)
		move_child(shadow, 0)


static func _load(folder: String, name: String) -> Texture2D:
	var p := XDB.img_path(folder, name)
	return XAppearance.kept_load(p) if p != "" else null


## Game_Actor.spriteWidth／spriteHeight：有归一档时按可见范围（选择光标、状态图标跟着看得见的身体），浮空另加高
func width() -> float:
	if not _profile.is_empty():
		return _profile.bounds.size.x * _prof_scale()
	if look != null and look.visible_size.x > 0.0:
		return look.visible_size.x * body_scale
	return (look.cell.x if look.cell.x > 0 else 64.0) * body_scale


func height() -> float:
	if not _profile.is_empty():
		return _profile.bounds.size.y * _prof_scale() + maxf(0.0, -_float_px)
	if look != null and look.visible_size.y > 0.0:
		return look.visible_size.y * body_scale
	return (look.cell.y if look.cell.y > 0 else 64.0) * body_scale


## T126 站位放大（XBattleLayout）：归一档角色（167 号起）的缩放不读 _base_scale，另乘战斗场景给的放大倍数（setup 前设 layout_mul）
var layout_mul := 1.0


func _layout_mul() -> float:
	return layout_mul


## T174 我方统一大小（XBattleLayout.actor_size，setup 前设）：>0 时所有我方身体（旧式、归一档都一样）＝fixed_scale 倍，
## 归一档只用来量可见范围（光标、状态图标），不再改大小；0＝照原来（旧式 _base_scale、归一档 归一缩放×layout_mul）
var fixed_scale := 0.0
## 按这张图的格子大小换算后的实际倍数（XBattleLayout.sheet_size：128 格＝1，64 格＝fixed_scale）；setup／换装时算
var _fixed := 0.0
## T188：没有归一档的帧（旧角色全部、新角色从 9×6 图切又没档的）按待机可见高算的倍数（XBattleLayout.fit_height；TARGET_H＝0 时＝_fixed）
var _fit := 0.0
## T188：这套外观待机动作的可见高（原图像素）与待机帧所属的图（逐帧图文件夹／侧视图名）；此刻显示的帧属于哪张图
var _idle_h := 0.0
var _idle_asset := ""
var _frame_asset := ""


## T189：停在 wait 第 0 帧的角色（_guyu_planted 的判据，不含 _moving）按 wait 第 0 帧量身高；测试也读这里
func _idle_planted() -> bool:
	if not battler is XActor:
		return false
	return (XGuyu.own(battler) and _look_key == "Guyu") or XAppearance.cat_visual(battler) or XXuanTusuArt.planted(battler, _look_key)


## T188：setup／换装时量一次待机身高，定这套外观的倍数
func _measure_idle() -> void:
	var planted := _idle_planted()
	_idle_h = XBattleLayout.idle_height(look, planted) if _fixed > 0.0 else 0.0
	_idle_asset = str(look.frame("wait" if planted else "walk", 0).get("asset", ""))
	_fit = XBattleLayout.fit_height(_fixed, _idle_h) if _fixed > 0.0 else 0.0


## 归一档此刻的缩放（不含外观 scale、SvPngFd）
func _prof_scale() -> float:
	if _fixed > 0.0:
		# 逐帧图（不从 9×6 图切）画布大小不一：渡鸦神话、米拉黑龙等大画布的人物可见高 150～180，原本靠归一档缩回 72 基准。
		# 统一大小时只缩不放：倍数＝_fixed×min(1, 归一缩放)，可见高 >72 的缩到约 72×1.6≈115，≤72 的（屠苏、璇、哈基米、五条悟）照 _fixed（小A 核 P1-1）
		var t174 := _fixed * minf(1.0, float(_profile.scale)) if _profile.get("multi", false) else _fixed
		# T188：屏幕待机身高算到 99。待机那套图的帧按实量的待机可见高（_idle_h）；别的动作另一套画布的帧、
		# 绑定形态（悬浮武具／透明，档里另给 targetHeight）按归一档：等效可见高＝72÷归一缩放（原生 64 格档缩放恒 1，用档里的可见高）
		var b: Rect2 = _profile.bounds
		var native: bool = _profile.get("native_pixels", false)
		var custom := not native and not is_equal_approx(float(_profile.scale), minf(XAppearance.PROFILE_H / b.size.y, XAppearance.PROFILE_W / b.size.x))
		var src_h := b.size.y if native else XAppearance.PROFILE_H / maxf(float(_profile.scale), 0.0001)
		if not custom and _idle_h > 0.0 and _frame_asset == _idle_asset:
			src_h = _idle_h
		return XBattleLayout.fit_height(t174, src_h, XBattleLayout.BIG_FORM_KEYS.any(func(k): return str(_look_key).contains(k)))
	return _profile.scale * _layout_mul()


## T126：setup 之后整体再放大 f 倍（敌人按显示高封顶，要先知道原版大小）
func rescale(f: float) -> void:
	if is_equal_approx(f, 1.0):
		return
	layout_mul *= f
	_base_scale *= f
	body_scale *= f
	_apply_scale()
	if cursor:
		cursor.position = Vector2(body_center_x(), _cursor_y())


## 待机身体中心相对脚底锚点的横向偏移，供骑士与小怪／援军的光标、点选、影子共用。
func body_center_x() -> float:
	return look.walk_cx_off * body_scale if look != null and XTianqiHorsemenArt.is_animated_battler(battler) else 0.0


## 选择光标在头顶：侧视图按一格高（原版不乘缩放），T126 放大后跟着乘 layout_mul（height() 已含放大）
func _cursor_y() -> float:
	if _fixed > 0.0 and sv and look.kind != "scene":
		return -64.0 * layout_mul  # T174 统一大小：人一样高，光标都按 64 格算（128 格图人也是约 100 高）
	if look != null and look.visible_size.y > 0.0:
		return -height()
	return -look.cell.y * layout_mul if sv and look.kind != "scene" else -height()


func _set_flip(f: bool) -> void:
	if sprite is Sprite2D:
		(sprite as Sprite2D).flip_h = f
	else:
		sprite.set_meta("flip", f)
		_apply_scale()


## dsPassiveSkill v0.51：装备／状态／技能变了（原版置脏后下一次 refresh 重建 _passiveCache，updateFrame 每帧读）就重算放大倍数
func refresh_fd() -> void:
	var a := battler as XActor
	if a == null:
		return
	var sig := XSvPngFd.signature(a)
	if sig == _fd_sig:
		return
	_fd_sig = sig
	var next := XSvPngFd.scale(a)
	if next != fd:
		body_scale = body_scale / maxf(fd, 0.0001) * next
		fd = next
		_apply_scale()
		_apply_smooth()


## 身体缩放（场景外观用负的 x 表示翻转）
func _apply_scale() -> void:
	var fx := -1.0 if sprite.get_meta("flip", false) else 1.0
	sprite.scale = Vector2(body_scale * fx, body_scale)


## installNativeRavenRuntime Sprite_Actor.startMotion 包装（最外层）：渡鸦 167 受击改播 evade、濒死改播 wait（战斗缩放后受击／濒死帧
## 看着一直趴着）；只换显示，伤害与死亡判定不变。只换普通形态：神话形态（多帧 UserSV_RavenMythic）的受击／濒死照原样播自带的
## 4 号、14 号帧——Codex_MiraRavenMultiFrame 的 startMotion 包装在开机画面才装、包在最外层，神话的这两个动作直接调开机前的原生
## startMotion，绕过渡鸦替换（raven6：无头 Chrome 量具 real/raven_motion.json 实测；ravenfx 期参照引擎没走开机画面，量成了神话也换）。
## O-196（交付单「优化登记草稿」渡鸦受击濒死动作）：RAVEN_MOTION_REMAP = false 回到移植前。
static var RAVEN_MOTION_REMAP := true
const RAVEN_MOTIONS := {"damage": "evade", "dying": "wait"}

func raven_motion(m: String) -> String:
	if RAVEN_MOTION_REMAP and battler is XActor and int(battler.actor_id) == XRaven.ACTOR \
			and not (RAVEN_MOTIONS.has(m) and XAppearance.sv_form(battler) == "RavenMythic"):
		return str(RAVEN_MOTIONS.get(m, m))
	return m

## installNativeRavenMonsterVisual 的 Sprite_Actor.update 包装（最外层）：渡鸦 167 神话形态阵亡时主图透明度 0.35，其余时候 1。
## 它想换的静态大图 Raven_Mythic_Monster 实机被 Mx_SuperSV 多帧盖掉、从不出现（sprite_real 量具 raven_myth：最终画的是
## UserSV_RavenMythic 逐帧图、缩放 0.4615、藏武器和影子），只剩这条透明度留了下来。
## O-198（交付单「优化登记草稿」渡鸦神话阵亡半透明）：RAVEN_MYTH_DEAD_ALPHA = false 回到移植前（阵亡也不透明）。
static var RAVEN_MYTH_DEAD_ALPHA := true

func _raven_myth_alpha() -> void:
	if not RAVEN_MYTH_DEAD_ALPHA or not battler is XActor or int(battler.actor_id) != XRaven.ACTOR:
		return
	var dead: bool = view.dead if not view.is_empty() else battler.is_dead()
	sprite.modulate.a = 0.35 if dead and _look_key.contains("|form:RavenMythic") else 1.0

func set_motion(m: String) -> void:
	if m == "walk" and _guyu_planted():
		m = "wait"
	m = raven_motion(m)
	motion = m
	_frame = 0
	_tick = 0
	_apply()


## MV Sprite_Weapon.setup：第 id 张武器图在 Weapons{(id−1)/12+1}，每格 96×64，3 格。
func start_weapon(id: int) -> void:
	_weapon_id = id
	_weapon_pattern = 0
	_weapon_count = 0
	if weapon == null:
		weapon = Sprite2D.new()
		weapon.centered = true
		weapon.region_enabled = true
		weapon.position = Vector2(16 if battler is XEnemy else -16, 0)  # 敌人整体镜像（Sprite_Enemy.setMirror），武器挂在根上跟着翻
		weapon.flip_h = battler is XEnemy
		weapon.offset = Vector2(0, -32)
		add_child(weapon)
	var tex := _load("system", "Weapons%d" % (floori((id - 1) / 12.0) + 1)) if id > 0 else null
	weapon.texture = tex
	weapon.visible = tex != null and not _profile.get("multi", false)  # applyVisual：新增角色在逐帧图时藏武器
	_weapon_frame()


func _weapon_frame() -> void:
	if weapon == null or not weapon.visible:
		return
	var index := (_weapon_id - 1) % 12
	weapon.region_rect = Rect2((floori(index / 6.0) * 3 + _weapon_pattern) * 96, (index % 6) * 64, 96, 64)


## MV Sprite_Actor.updateMotionCount / Sprite_Weapon.updatePattern：按帧计数（60 帧/秒）。
## 行动序列演出时由 XSequencePlayer 在每帧固定位置调用（seq_driven），保证与正式版同一帧换动作。
func _physics_process(_delta: float) -> void:
	_moving = move_left > 0 or (_last_pos != Vector2.INF and position != _last_pos)
	_last_pos = position
	if not seq_driven:
		motion_tick()
	if _fx != null:
		_fx_tick()
	if _domain_circle != null and _domain_circle.visible:
		_domain_circle.step()


func motion_tick() -> void:
	overlay_tick()
	if weapon and weapon.visible:
		_weapon_count += 1
		if _weapon_count >= WEAPON_WAIT:
			_weapon_count = 0
			_weapon_pattern += 1
			if _weapon_pattern >= 3:
				weapon.visible = false
			else:
				_weapon_frame()
	if not sv:
		return
	if not_acting and not _is_current():
		not_acting = false
	var act := _input_walk()
	if act != _was_active:  # T206：轮到／轮完输入、行动时按 refreshMotion 重判一次
		_was_active = act
		refresh_idle()
	if look.kind == "scene":
		return
	if _guyu_planted():
		# 谷雨、小猫剑圣 planted（updateFrame／updateMotionCount 包装）：不在移动时「走」改「待机」，待机停在第 0 帧
		if motion == "walk":
			set_motion("wait")
		if motion == "wait":
			_tick = 0
			if _frame != 0:
				_frame = 0
				_apply()
			return
	_tick += 1
	var w := look.wait_of(motion)
	if _tick >= (w if w > 0 else MOTION_SPEED):
		_tick = 0
		var n := look.frame_count(motion)
		if look.is_loop(motion):
			_frame = (_frame + 1) % maxi(n, 1)
		elif _frame < n - 1:
			_frame += 1
		elif motion == "dead" and look.hold_dead:
			return
		else:
			set_motion(_idle_motion())
			return
		_apply()


func _process(delta: float) -> void:
	if battler is XEnemy:
		XRiftAlienParts.sync(self)  # T505 异化三级附加件（先挂件，偏色才知道用 parts_tier_glow）
		_rift_tint(delta)
		XTianqiQiyinArt.update_sprite(self)  # 七印祭坛首领新画：七首之龙断首藏头、守默者香炉两态
		XTianqiHorsemenArt.update_sprite(self)  # 天启四骑士新画：饥荒三阶法宝拆件、瘟疫盾之真身特效
	if battler is XActor:
		XTianqiQiyinLook.update_sprite(self)  # 天启篇七印外观：脚下法阵
		var k := str(view.get("look", _look_key)) if not view.is_empty() else XAppearance.battler_key(battler)
		if k != _look_key:
			swap_look(k)
		XTianqiReidHalo.update_sprite(self)  # 天启篇轮回者·里德：背后的六道神环（T925）；换完图再问，换装卡一亮环就不在
		XXuanTusuArt.update(self)  # 璇、屠苏：绑定形态、持武、星魂
		if XSvPngFd.REFRESH_V051:
			refresh_fd()
	if cursor:
		cursor.visible = selected and show_cursor
	if selected:
		_selection_frame += 1
		var lit := Color(1.7, 0.7, 0.7) if prey else Color(1.5, 1.5, 1.5)
		sprite.modulate = lit if _selection_frame % 30 < 15 else (Color(1.3, 0.85, 0.85) if prey else Color.WHITE)
	else:
		_selection_frame = 0
	if not _profile.is_empty():
		var raven := _look_key.contains("|form:RavenMythic")
		var f := -14.0 + sin((Engine.get_process_frames() + int((battler as XActor).actor_id)) / 22.0) * 1.5 \
			if raven and not (view.dead if not view.is_empty() else battler.is_dead()) else 0.0
		if f != _float_px:
			_float_px = f
			_place_body()
	_raven_myth_alpha()
	if breathing and not (view.dead if not view.is_empty() else battler.is_dead()):
		_breath_t += delta * 60.0 / breath_speed  # 每帧相位 +1/Breathing Speed
		sprite.scale.y = body_scale * (1.0 + cos(_breath_t) * breath_ry)
		var fx := -1.0 if sprite.get_meta("flip", false) else 1.0
		sprite.scale.x = body_scale * fx * (1.0 + cos(_breath_t) * breath_rx)
		sprite.position.y = -_lift_px
	_update_indicators()


# ---- 角色形象 CodexBattleIndicators：宿傩领域法阵、黑闪觉醒描边（XBattleIndicators） ----
var _domain_circle: XBattleIndicators.DomainCircle
var _outline: Node2D


## updateIndicators：回放行动时按命中记录的读数（view），平时按当前状态；第一次要显示时才建
func _update_indicators() -> void:
	if not battler is XActor:
		return
	var body := sprite as Sprite2D
	var shown: bool = not bool(view.get("dead", battler.is_dead())) and sprite.visible and sprite.modulate.a > 0.0 \
		and (body == null or body.texture != null)
	var domain: bool = shown and bool(view["domain"] if view.has("domain") else XBattleIndicators.domain_shown(battler))
	var awake: bool = shown and body != null and bool(view["flash_awake"] if view.has("flash_awake") else XBattleIndicators.outline_shown(battler))
	if domain:
		if _domain_circle == null:
			_domain_circle = XBattleIndicators.DomainCircle.new()
			add_child(_domain_circle)
			move_child(_domain_circle, 0)  # addChildAt(root, 0)：影子之下
		# 可见脚底：身体以脚底为原点（有归一档时是可见范围的底边中点），跟着身体的位置
		_domain_circle.position = sprite.position
	if _domain_circle != null:
		_domain_circle.visible = domain
	if awake:
		if _outline == null:
			_outline = XBattleIndicators.make_outline()
			add_child(_outline)
			move_child(_outline, sprite.get_index())  # 插在身体之下：身体盖住剪影内部，只露出边
		XBattleIndicators.sync_outline(_outline, body)
	if _outline != null:
		_outline.visible = awake


## 换装卡（卡状态 Custom Apply／Remove Effect 的 setBattlerImage）：按外观键换图，动作与帧接着播。
## 只换 Sprite2D 身体；场景外观（appearances.json 的 scene）不换（目前没有角色登记场景外观）。
func swap_look(key: String) -> void:
	var old_key := _look_key
	var old_scale := body_scale
	_look_key = key
	if look.kind == "scene" or not sprite is Sprite2D:
		return
	var next := XAppearance.for_look(battler as XActor, key)
	if next.kind == "scene":
		return
	body_scale = body_scale / maxf(look.scale, 0.0001) * next.scale
	look = next
	if fixed_scale > 0.0:  # T174：换的图格子大小不同时倍数跟着换（64 格↔128 格）
		_fixed = XBattleLayout.sheet_size(fixed_scale, look)
		_measure_idle()
		_base_scale = _fit
		body_scale = _fit * look.scale * fd
	sv = look.animated()
	(sprite as Sprite2D).region_enabled = look.sideview
	_apply_scale()
	if shadow == null and not look.hide_shadow:
		_make_shadow()
	if shadow:
		shadow.visible = not look.hide_shadow  # Mx_SuperSV updateShadow：<YCyy:true> 每帧藏影子（渡鸦神话那套带它）
	_frame = mini(_frame, maxi(look.frame_count(motion) - 1, 0))
	if sv:
		_apply()
	else:
		_show_frame(look.frame("walk", 0))
	XMiraLiftFx.on_swap(self, old_key, key, old_scale)  # 米拉人形→黑龙：升空变身演出（XMira.LIFT_ART；技能动画关着时直接是黑龙）


## T206：YEP_BattleEngineCore Sprite_Actor.refreshMotion 第一条——输入中（OTB changeActor 给轮到的人设 inputting）或行动中（acting）
## 的角色播 idleMotion（walk），排在睡眠／咏唱／防御／异常／濒死之前；防御指令不设 acting（performActionStart 判 !action.isGuard()），
## actionPerformFinish（PERFORM FINISH）先 performActionEnd 清掉 acting，这两种照旧往下判（not_acting）。
## 阵亡优先：原版 Game_Battler.requestMotionRefresh（YEP_BattleEngineCore:4144）在 isDead() 且已是 dead 动作时不再刷新，
## 行动中被反击／反射／自伤打死也锁在 dead，所以阵亡（有演出读数时看 view.dead）不算输入／行动中。
## 原先漏了这条：生命低于 1/4 的角色轮到输入时仍趴在濒死帧（米拉黑龙解放后生命上限 ×2，满血也只剩一半，掉一点就趴下，
## Kyo 11-18 看成「待机像吃异常」）。false＝回到原先（输入、行动中也按濒死／防御判）。
static var INPUT_WALK := true
## 轮到这人但按原版不算 acting：这次行动是防御指令（XBattleScene 设 _active 前按技能设），或序列已过 PERFORM FINISH（XSequencePlayer._perform_finish）；
## 不再是 _active 时清掉
var not_acting := false
var _scene_ref: Node = null
var _was_active := false


func _battle_scene() -> Node:
	if _scene_ref != null and is_instance_valid(_scene_ref):
		return _scene_ref
	var n := get_parent()
	while n != null and not n is XBattleScene:
		n = n.get_parent()
	_scene_ref = n
	return n


## XBattleScene._active 是不是这人（等指令和角色行动演出期间）
func _is_current() -> bool:
	var sc := _battle_scene()
	return sc != null and sc._active == battler


## 此刻按 MV 算「输入中或行动中」且没阵亡
func _input_walk() -> bool:
	if not INPUT_WALK or not battler is XActor or not _is_current():
		return false
	if bool(view.get("dead", false)) if not view.is_empty() else battler.is_dead():
		return false
	return _battle_scene().inputting or not not_acting


## T210：原版 refreshMotion（YEP_BattleEngineCore:3197）防御排在濒死之前；false＝回到原先（濒死压过防御）。
static var GUARD_FIRST := true
## T210：原版 refreshMotion 的状态动作（stateMotionIndex＝按优先级第一个 motion 非 0 的状态）：3 倒地 dead、2 sleep 排在防御前，
## 1 abnormal 排在防御后、濒死前。咏唱 chant、未决定 walk／否则 wait 没做（OTB 下基本走不到）。
## VisualStateFX 的 stateMotion≥4（<State Motion:x>）数据里没有标签，不做。false＝回到原先（不看状态动作）。
static var STATE_MOTION := true


func _idle_motion() -> String:
	if _input_walk():
		return "walk"
	var dead: bool = view.dead if not view.is_empty() else battler.is_dead()
	var dying: bool = (view.hp / maxf(view.mhp, 1.0) if not view.is_empty() else battler.hp_rate()) < 0.25
	var guard: bool = view.guarding if not view.is_empty() else battler.is_guard()
	var sm: int = 0
	if STATE_MOTION:
		sm = int(view.get("state_motion", 0)) if not view.is_empty() else battler.state_motion_index()  # T215：非空旧快照缺键按 0，不串读实时
	if dead or sm == 3:
		return "dead"
	if sm == 2:
		return "sleep"
	if guard and (GUARD_FIRST or not dying):
		return "guard"
	if sm == 1:
		return "abnormal"
	if dying:
		return "dying"
	return "walk"


func refresh_idle() -> void:
	var idle := raven_motion(_idle_motion())  # 渡鸦濒死照 wait，不然每次刷新都重设动作、帧卡在 0
	if (LOOP.has(motion) or (motion == "dead" and look != null and look.hold_dead)) and motion != idle:
		set_motion(idle)


func _apply() -> void:
	if not sv:
		return
	if look.kind == "scene":
		_play_scene(look.resolve(motion) if not look.motions.is_empty() else motion)
		return
	_show_frame(look.frame(motion, _frame))


## 显示一帧（MV 侧视图的循环动作已在外观里展开成 0,1,2,1）；身体以脚底为原点
func _show_frame(f: Dictionary) -> void:
	var body := sprite as Sprite2D
	if body == null or f.is_empty():
		return
	body.texture = f.tex
	var r: Rect2 = f.get("rect", Rect2())
	body.region_enabled = r.has_area()
	if r.has_area():
		body.region_rect = r
	_frame_h = r.size.y if r.has_area() else float((f.tex as Texture2D).get_height())
	_frame_asset = str(f.get("asset", ""))
	_profile = XAppearance.profile(f, motion) if battler is XActor and int((battler as XActor).actor_id) >= 167 else {}
	body_scale = (_prof_scale() if not _profile.is_empty() else _base_scale) * look.scale * fd
	_apply_scale()
	_apply_smooth()
	if weapon and _profile.get("multi", false):
		weapon.visible = false
	_place_body()
	if battler is XEnemy:
		XTianqiHorsemenArt.sync_frame(self)


var _frame_h := 0.0


## Codex_MiraRavenMultiFrame v1.06 applyVisual：有归一档（167 号以后）的角色，归一缩放（含 SvPngFd 变大）小于 1 时主图改平滑采样，
## 放大或原尺寸仍最近邻（CrispScaling 默认开：bitmap.smooth = scale < 1）。v0.62 量具：168、174、175、179 平滑，其余 NEAREST。
## O-298（v0.62 SV 归一平滑）：SV_NORM_SMOOTH = false 回到 v0.28（归一角色一律最近邻）。
static var SV_NORM_SMOOTH := true

func _apply_smooth() -> void:
	var body := sprite as Sprite2D
	if body == null:
		return
	if _profile.get("native_pixels", false) or (look != null and look.native_pixels):
		body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_apply_crisp(battler is XEnemy and not is_equal_approx(layout_mul, 1.0))  # 保持原生像素边界，不套可选柔边着色器；勇者终末变大（非整数倍，T997）才套
		return
	# T174：统一大小时按实际倍数判（大画布逐帧图缩到 <1 照旧平滑；64 格 1.6、大格 1 倍照最近邻），小A 核 P2-1
	var smooth := SV_NORM_SMOOTH and not _profile.is_empty() and (_prof_scale() if _fixed > 0.0 else float(_profile.scale)) * fd < 1.0
	body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if smooth else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	_apply_crisp(not smooth)


## 像素柔边（XGraphics.crisp_on，O-370）：最近邻的主图挂上身体材质并打开 crisp；平滑采样的图（归一缩小）不用。
## 关着且本来没有材质时不建材质（同色相、闪光的约定）。过滤方式不改，仍是最近邻。
func _apply_crisp(nearest: bool) -> void:
	var on := nearest and XGraphics.crisp_on()
	if not on and not sprite.material is ShaderMaterial:
		return
	_body_material().set_shader_parameter("crisp", on)


## 身体以脚底为原点；有归一档时可见范围的底边中点落在原点（anchor 0.5,1 再挪 ((宽／2−可见中线), (高−可见底边))×缩放），浮空往上
func _place_body() -> void:
	var body := sprite as Sprite2D
	if body == null:
		return
	if _profile.is_empty():
		body.offset = Vector2(0, -_frame_h / 2.0)
		return
	var size: Vector2 = _profile.size
	var b: Rect2 = _profile.bounds
	body.offset = Vector2(size.x / 2.0 - b.get_center().x, size.y / 2.0 - b.end.y) + Vector2(0, _float_px / maxf(body_scale, 0.0001))


# ---- 场景外观：根节点有 play_motion(名) 就调用，否则找 AnimationPlayer / AnimatedSprite2D 播同名动画 ----
func _play_scene(m: String) -> void:
	if sprite.has_method("play_motion"):
		sprite.call("play_motion", m)
		return
	var aps := sprite.find_children("*", "AnimationPlayer", true, false)
	if not aps.is_empty():
		var ap := aps[0] as AnimationPlayer
		var name := _scene_anim(m, func(n): return ap.has_animation(n))
		if name != "":
			ap.play(name)
		return
	var list := sprite.find_children("*", "AnimatedSprite2D", true, false)
	if sprite is AnimatedSprite2D:
		list.insert(0, sprite)
	if not list.is_empty():
		var a := list[0] as AnimatedSprite2D
		var name := _scene_anim(m, func(n): return a.sprite_frames != null and a.sprite_frames.has_animation(n))
		if name != "":
			a.play(name)


static func _scene_anim(m: String, has: Callable) -> String:
	var seen := {}
	var cur := m
	while cur != "" and not seen.has(cur):
		if has.call(cur):
			return cur
		seen[cur] = true
		cur = XAppearance.FALLBACK.get(cur, "")
	return "walk" if has.call("walk") else ""


## 场景播完非循环动作时回到待机（根节点发 motion_finished，或 AnimationPlayer/AnimatedSprite2D 播完）
func _hook_scene_finished() -> void:
	if sprite == null:
		return
	var done := func(_a = null):
		if not LOOP.has(motion):
			set_motion(_idle_motion())
	if sprite.has_signal("motion_finished"):
		sprite.connect("motion_finished", done)
	for ap in sprite.find_children("*", "AnimationPlayer", true, false):
		(ap as AnimationPlayer).animation_finished.connect(done)
	for a in sprite.find_children("*", "AnimatedSprite2D", true, false) + ([sprite] if sprite is AnimatedSprite2D else []):
		(a as AnimatedSprite2D).animation_finished.connect(done)


static func body_shader() -> Shader:
	if _body_shader == null:
		_body_shader = Shader.new()
		_body_shader.code = BODY_SHADER
	return _body_shader


## 漩涡阶段异化（XRiftAlien.tint）：幽紫偏色，二阶守层者一明一暗、稀有以上进场一闪、异化怪按级常亮；没有时不建材质
var _rift_t := 0.0
## T505：挂着的异化附加件（XRiftAlienParts.sync 建、拆）
var rift_parts: XRiftAlienParts = null
func _rift_tint(delta: float) -> void:
	_rift_t += delta
	var c := XRiftAlien.tint(battler, _rift_t)
	if c.a <= 0.0 and not sprite.material is ShaderMaterial:
		return
	_body_material().set_shader_parameter("rift", c)


## 身体的 BODY_SHADER 材质（用到时才建）。场景外观里没有自己材质的子节点跟着用；
## 自带材质的子节点（外观作者的特效、描边等）保留自己的材质，不被色相/闪光盖掉。
func _body_material() -> ShaderMaterial:
	if not sprite.material is ShaderMaterial:
		var mat := ShaderMaterial.new()
		mat.shader = body_shader()
		sprite.material = mat
		for n in sprite.find_children("*", "CanvasItem", true, false):
			if (n as CanvasItem).material == null:
				(n as CanvasItem).use_parent_material = true
	return sprite.material


## 技能动画目标（Sprite_Animation._target）：角色是 _mainSprite、敌人是 Sprite_Enemy，这里都作用在身体上
func set_anim_blend(c: Color) -> void:
	if c.a <= 0.0 and not sprite.material is ShaderMaterial:
		return
	_body_material().set_shader_parameter("blend", c)


func anim_blend() -> Color:
	# 材质在、但 blend 从没设过时取到的是 null（像素柔边让身体材质常在，dev.532 后 xiyou_mv_animation 挂在这里）
	var c = sprite.material.get_shader_parameter("blend") if sprite.material is ShaderMaterial else null
	return c if c is Color else Color(0, 0, 0, 0)


## Sprite_Base.hide/show（技能动画 flashScope 3）
var anim_hidden := false  # 升空变身层（XMiraLiftFx）也改 sprite.visible，两边都认这个标志，互不覆盖


func set_anim_hidden(h: bool) -> void:
	anim_hidden = h
	var lift := XMiraLiftFx.layer_of(self)
	if lift != null:
		lift.visible = not h
		sprite.visible = not h and not lift.body_shown()
	else:
		sprite.visible = not h


func flash(color := Color(1, 1, 1)) -> void:
	var t := create_tween()
	var g := XSkin4A.flash_gain(XSkin4A.battle_speed_mult())  # 新界面 4A（C7）：变速高时闪白减弱（3 倍及以上不闪），时长不变
	sprite.modulate = color * 2.0 if g == 1.0 else Color.WHITE.lerp(color * 2.0, g)
	t.tween_property(sprite, "modulate", Color.WHITE, 0.25)


## MV Sprite_Enemy.updateBlink：20 帧，每 10 帧里前 5 帧显示、后 5 帧隐藏
func blink() -> void:
	effect_left = maxi(effect_left, 20)
	for f in range(20, 0, -1):
		sprite.visible = f % 10 < 5
		await get_tree().physics_frame
	sprite.visible = true


# ---- 谷雨（installNativeGuyuRuntime 565～680 installVisualHooks，v0.28 谷雨原素材待机稳定修复）----
## OTB 等输入时用「走」，谷雨本人的素材（battlerName Guyu、没有换装卡）走与待机帧都带步子：不在移动时改「待机」并定在第 0 帧。
var _moving := false
var _last_pos := Vector2.INF


## 谷雨（installNativeGuyuRuntime）与小猫剑圣（installNativeCharacterVisualRuntime planted）同一套：不在移动时「走」改「待机」，待机停在第 0 帧
func _guyu_planted() -> bool:
	return not _moving and _idle_planted()


## queueVisual 的画面反馈（只属于精灵，不进存档、不用战斗随机数）：归根 root 48 帧——脚下落八片金边瓷片、五片枯叶，
## 透明度 sin(π×进度)。原版另画了「再生」的抽芽开花（64 帧），但只排过 root，那段画不到，没移植。
var _fx: Node2D
var _fx_kind := ""
var _fx_time := 0
const FX_ROOT_FRAMES := 48


func guyu_visual(kind: String) -> void:
	if not (battler is XActor and XGuyu.own(battler)):
		return
	if _fx == null:
		_fx = Node2D.new()
		_fx.draw.connect(_fx_draw)
		add_child(_fx)
	_fx_kind = kind
	_fx_time = 0
	_fx.visible = true
	# 原版画在可见的脚底中点（按 CodexSV 档）：站姿归一后正是身体原点（_place_body），没有档时是图底边中点，也是原点
	_fx.position = Vector2.ZERO


func _fx_tick() -> void:
	if _fx_kind == "":
		return
	_fx_time += 1
	if _fx_time > FX_ROOT_FRAMES or not XGuyu.active_battle:
		_fx_kind = ""
		_fx_time = 0
		_fx.visible = false
	_fx.queue_redraw()


func _fx_draw() -> void:
	if _fx_kind != "root":
		return
	var life := float(_fx_time) / FX_ROOT_FRAMES
	var alpha := sin(PI * life)
	var edge := Color8(0xe1, 0xb8, 0x58)
	edge.a = alpha * 0.8
	var chip := Color8(0xe7, 0xdc, 0xc1)
	chip.a = alpha * 0.85
	for i in 8:
		var side := 1.0 if i % 2 else -1.0
		var x := side * (7.0 + i * 2.4 + life * 13.0)
		var y := -22.0 + life * 26.0 + sin(i * 2.1) * 7.0
		var pts := PackedVector2Array([Vector2(x - 2, y - 2), Vector2(x + 3, y - 1), Vector2(x + 1, y + 3), Vector2(x - 3, y + 1)])
		_fx.draw_colored_polygon(pts, chip)
		var ring := pts.duplicate()
		ring.append(pts[0])
		_fx.draw_polyline(ring, edge, 1.0)
	var leaf := Color8(0x89, 0x9a, 0x56)
	leaf.a = alpha * 0.7
	for j in 5:
		_fx_petal(Vector2(cos(j * 2.1) * (8.0 + life * 20.0), -34.0 + life * 36.0 + j * 3.0), 2.4, leaf)


## drawPetal：横向椭圆（半径 r×1.6、r×0.65）
func _fx_petal(c: Vector2, r: float, color: Color) -> void:
	_fx.draw_set_transform(c, 0.0, Vector2(r * 1.6, r * 0.65))
	_fx.draw_circle(Vector2.ZERO, 1.0, color)
	_fx.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func step(forward: bool) -> void:
	var dir := -1.0 if (battler is XActor) else 1.0
	var t := create_tween()
	t.tween_property(self, "position", home + Vector2(dir * 48.0 if forward else 0.0, 0), XBattleTiming.move_frames(12) / 60.0)
	await t.finished


func collapse() -> void:
	if battler is XActor:
		set_motion("dead")
		return
	appeared = false
	_clear_collapse_fx()
	if look != null and look.hold_dead:
		set_motion("dead")
		effect_left = maxi(effect_left, 32)
		_fade = create_tween()
		_fade.tween_interval(32 / 60.0)
		await _fade.finished
		return
	var body := sprite as Sprite2D
	var fx: XCollapseFx = null
	if body != null and body.texture != null and not (look and look.kind == "scene"):
		# MOG_CollapseEffects 默认死亡效果 0：粉碎（身体马上藏起来，碎块向左上飘散逐块淡出，最久 102 帧）
		fx = XCollapseFx.start(self, body, _visual_rng(), XCollapseFx.shatter_left())
	if fx != null:
		_collapse_fx = fx
		sprite.modulate = Color(1, 1, 1, 0)
		effect_left = maxi(effect_left, fx.frames)
		_fade = create_tween()
		_fade.tween_interval(32 / 60.0)  # 调用方等的还是 MV startCollapse 的 32 帧，碎块自己继续飘
		await _fade.finished
		return
	effect_left = maxi(effect_left, 32)  # MV Sprite_Enemy.startCollapse：32 帧
	_fade = create_tween()
	_fade.tween_property(sprite, "modulate", Color(1, 0.3, 0.3, 0.0), 0.5)
	await _fade.finished


## 天启篇饥荒小怪（塌团）被做题家吞食致死：停在 S05 后缩末帧，朝做题家方向收拢并淡出消失（不进 S17 倒地停尸）
func devour_vanish(toward := Vector2.ZERO) -> void:
	appeared = false
	_clear_collapse_fx()
	var prev_seq := seq_driven
	if sv and look != null and look.frame_count("evade") > 0:
		set_motion("evade")
		_frame = maxi(0, look.frame_count("evade") - 1)
		_tick = 0
		_apply()
		seq_driven = true
	var pull := Vector2.ZERO
	if toward != Vector2.ZERO:
		var diff := toward - position
		if diff.length() > 1.0:
			pull = diff.normalized() * minf(28.0, diff.length() * 0.22)
	var base_pos := Vector2(0.0, -_lift_px)
	var fx := -1.0 if sprite.get_meta("flip", false) else 1.0
	const FRAMES := 12
	effect_left = maxi(effect_left, FRAMES)
	for k in range(1, FRAMES + 1):
		await get_tree().physics_frame
		if not is_instance_valid(self) or appeared:
			break
		var p := float(k) / float(FRAMES)
		var s := lerpf(1.0, 0.78, p)
		sprite.position = base_pos + pull * p
		sprite.scale = Vector2(body_scale * fx * s, body_scale * s)
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0 - p)
	if is_instance_valid(self):
		sprite.position = base_pos
		_apply_scale()
		seq_driven = prev_seq
		if not appeared:
			sprite.modulate = Color(1.0, 1.0, 1.0, 0.0)


var _collapse_fx: XCollapseFx
static var _vrng: RandomNumberGenerator


## 画面随机数（碎块速度）：不抽战斗规则的全局随机数
static func _visual_rng() -> RandomNumberGenerator:
	if _vrng == null:
		_vrng = RandomNumberGenerator.new()
		_vrng.randomize()
	return _vrng


func _clear_collapse_fx() -> void:
	if _collapse_fx != null and is_instance_valid(_collapse_fx):
		_collapse_fx.clear()
	_collapse_fx = null


## MV Sprite_Enemy._appeared：开战时没出现的隐藏成员（initVisibility）与倒下后（startCollapse）为 false
var appeared := true
var _fade: Tween

## MV Sprite_Enemy.startAppear：没出现的敌人又活着时（335 出现、334 复活倒下的成员）恢复正常色后 16 帧淡入；
## 不等淡入（原版事件照常往下走，行动序列等效果时看 effect_left）
func appear() -> void:
	appeared = true
	effect_left = maxi(effect_left, 16)
	if _fade and _fade.is_running():
		_fade.custom_step(3600.0)  # 收掉还在播的倒下淡出（照样发 finished，等它的演出不会卡住）
	_clear_collapse_fx()
	if sv and look != null and look.hold_dead and motion != "walk":
		set_motion("walk")
	sprite.modulate = Color(1, 1, 1, 0)
	_fade = create_tween()
	_fade.tween_property(sprite, "modulate", Color.WHITE, 16 / 60.0)


func revive_visual() -> void:
	_clear_collapse_fx()
	sprite.modulate = Color.WHITE
	set_motion(_idle_motion())


# ---- YEP 行动序列的画面状态（XSequencePlayer 每帧调 seq_update；YEP_X_ActSeqPack2 Sprite_Battler） ----
## 正式版 WY 插件在输入阶段后把战斗者坐标锁死，移动指令只剩计时（_movementDuration 照样倒数）；这里只记剩余帧。
var move_left := 0
var float_height := 0.0
var _float_target := 0.0
var _float_dur := 0
var _float_rate := 0.0
var _jump_height := 0.0
var _jump_dur := 0
var _jump_full := 0
var seq_opacity := 255.0
var _opacity_target := 255.0
var _opacity_dur := 0
var _opacity_rate := 0.0
var _opacity_changing := false
## 精灵效果（Sprite_Enemy._effectDuration：闪烁、变白、倒下），WAIT FOR EFFECT 等它
var effect_left := 0
var mirrored := false
var _lift_px := 0.0
var seq_driven := false


## spriteWidth/spriteHeight：未缩放的帧大小（角色 _mainSprite 一格，敌人整图）
func frame_size() -> Vector2:
	var body := sprite as Sprite2D
	if body and body.texture:
		return body.region_rect.size if body.region_enabled else Vector2(body.texture.get_size())
	return Vector2(width(), height()) / maxf(body_scale, 0.0001)


func setup_float(h: float, dur: int) -> void:
	dur = maxi(1, dur)
	_float_target = h
	_float_dur = dur
	_float_rate = absf(float_height - h) / dur


func setup_jump(h: float, dur: int) -> void:
	_jump_height = h
	_jump_dur = dur
	_jump_full = dur


func setup_opacity(target: float, dur: int) -> void:
	dur = maxi(1, dur)
	_opacity_target = target
	_opacity_dur = dur
	_opacity_rate = absf(seq_opacity - target) / dur
	_opacity_changing = true


## getFloatHeight：每取一次就向目标走一步（正式版每帧至少取两次）
func float_step() -> float:
	if _float_dur <= 0:
		float_height = _float_target
	elif float_height >= _float_target:
		float_height = maxf(_float_target, float_height - _float_rate)
	else:
		float_height = minf(_float_target, float_height + _float_rate)
	return float_height


func jump_height() -> float:
	if _jump_dur <= 0:
		return 0.0
	var x := float(_jump_full - _jump_dur)
	var h := _jump_full / 2.0
	return -_jump_height / (h * h) * (x - h) * (x - h) + _jump_height


## YEP_X_ActSeqPack2 Sprite_Animation.updateBattlerPosition：头上／中心的动画每帧再抬高（浮空率＋跳跃率）× 战斗者精灵的图高
## （敌人：单图是原图，侧视是取整后的一格；角色：YEP_BattleEngineCore updateFrame 给 Sprite_Actor 建的一格大小 Bitmap）。
## 原版这里取浮空率（getFloatHeight）也会让浮空再向目标走一步，所以身上有动画时浮空变快，照原样。
func anim_lift() -> float:
	return (float_step() + jump_height()) * floorf(look.cell.y if look.cell.y > 0 else 64.0)


func is_floating() -> bool:
	return _float_dur > 0


func is_jumping() -> bool:
	return _jump_dur > 0


func is_changing_opacity() -> bool:
	return _opacity_dur > 0


func set_mirror(m: bool) -> void:
	mirrored = m
	scale.x = -absf(scale.x) if m else absf(scale.x)


## Sprite_Battler.update 里与序列有关的部分（updateMove 的计时、updateFloat、updateStateSprites、updateOpacity），
## 再加 Sprite_Enemy.updateEffect 的计时
func seq_update() -> void:
	if move_left > 0:
		move_left -= 1
	if _float_dur > 0:
		_float_dur -= 1
	if _jump_dur > 0:
		_jump_dur -= 1
	_lift_px = (float_step() + jump_height()) * frame_size().y * body_scale
	sprite.position.y = -_lift_px
	if weapon:
		weapon.position.y = -_lift_px
	float_step()
	if _opacity_changing:
		_opacity_dur -= 1
		if _opacity_dur <= 0:
			seq_opacity = _opacity_target
			_opacity_changing = false
		elif seq_opacity >= _opacity_target:
			seq_opacity = maxf(_opacity_target, seq_opacity - _opacity_rate)
		else:
			seq_opacity = minf(_opacity_target, seq_opacity + _opacity_rate)
	modulate.a = seq_opacity / 255.0
	if effect_left > 0:
		effect_left -= 1
	motion_tick()


# ---- 状态 overlay（rpg_sprites Sprite_StateOverlay＋YEP_X_VisualStateFX＋YEP_X_ActSeqPack2 updateStateSprites，ui11） ----
## 原版读数见 tests/fixtures/state_overlay_oracle.json（冻结 v0.28 战斗夹具，2026-11-05）。
## 回退开关：false＝不画 overlay（回到重制原来没有这一层的样子）
static var STATE_OVERLAY := true
const OVERLAY_CELL := 96
var overlay: Sprite2D
var _ov_count := 0
var _ov_pattern := 0
var _ov_index := 0


## Sprite_StateOverlay.animationWait（SSEP_BattleSpeedUp_v2 覆写）：StateOverlay ÷ BattleSpeed (Default)＝8÷2＝4 帧换一格
static var _ov_wait := -1.0
static func overlay_wait() -> float:
	if _ov_wait < 0.0:
		var p := XDB.plugin("SSEP_BattleSpeedUp_v2")
		var d := float(str(p.get("BattleSpeed (Default)", "1")))
		_ov_wait = float(str(p.get("StateOverlay", "8"))) / (d if d > 0.0 else 1.0)
	return _ov_wait


## Game_BattlerBase.stateOverlayIndex（VisualStateFX）：states() 顺序里第一个 overlay>0 的
static func overlay_index_of(b: XBattler) -> int:
	for st in b.states():
		var o := int(st.get("overlay", 0))
		if o > 0:
			return o
	return 0


## VisualStateFX initChildStateSprites：插在主体精灵之后；锚点 (0.5, 1)，States.png 每格 96×96，初始空帧
func _make_overlay() -> void:
	var t := _load("system", "States")
	if t == null:
		return
	overlay = Sprite2D.new()
	overlay.texture = t
	overlay.centered = true
	overlay.offset = Vector2(0, -OVERLAY_CELL / 2.0)
	overlay.region_enabled = true
	overlay.region_rect = Rect2(0, 0, OVERLAY_CELL, OVERLAY_CELL)
	overlay.visible = false
	add_child(overlay)
	move_child(overlay, sprite.get_index() + 1)


## 原版 Sprite_Battler（敌人）的缩放：精英 1.8、备注倍率、呼吸都在 Sprite_Enemy 本身上，overlay 是它的子精灵所以跟着缩；
## 角色 Sprite_Actor 本身不缩（0.75 只缩 _mainSprite），overlay 恒 1
func overlay_scale() -> Vector2:
	if battler is XActor:
		return Vector2.ONE
	return Vector2(absf(sprite.scale.x), absf(sprite.scale.y)) if sprite else Vector2.ONE


## Sprite_StateOverlay.update：每帧计数，到 animationWait 换下一格（0～7 循环）并重读 overlay 号；位置每帧照 updateStateSprites
func overlay_tick() -> void:
	if overlay == null:
		return
	_ov_count += 1
	if _ov_count >= overlay_wait():
		_ov_pattern = (_ov_pattern + 1) % 8
		_ov_index = overlay_index_of(battler) if battler else 0
		_ov_count = 0
	var sc := overlay_scale()
	overlay.scale = sc
	# 原版 updateStateSprites 在 updateScale（复位成备注倍率）之后、updateBreathing 之前算 y，所以 y 用不含呼吸的倍率，
	# 画的时候再乘含呼吸的缩放（读数：父缩放 0.98 时 y 仍是 4）
	var base_y := 1.0 if battler is XActor else _base_scale * look.scale
	overlay.position = Vector2(0, overlay_local_y(base_y) * sc.y)
	var shown := STATE_OVERLAY and _ov_index > 0
	if shown and battler is XEnemy and XSvEnemy.is_sv(battler as XEnemy):
		shown = XSvEnemy.state_overlay(battler as XEnemy)
	overlay.visible = shown
	if shown:
		overlay.region_rect = Rect2(_ov_pattern * OVERLAY_CELL, (_ov_index - 1) * OVERLAY_CELL, OVERLAY_CELL, OVERLAY_CELL)


## YEP_X_ActSeqPack2 updateStateSprites：y＝−(spriteHeight − 64×scale.y) − ceil((浮空＋跳跃)×spriteHeight)（Sprite_Battler 本地坐标）；
## spriteHeight 同 anim_lift（敌人单图原图高、侧视取整一格；角色一格）。SV 敌人浮动（addFloatingHeight）在 ActSeqPack2
## 里加上、又被 AnimatedSVEnemies updateFloatingStateSprite 减回去，净为 0，所以不算。
func overlay_local_y(scale_y: float) -> float:
	var base_h := look.visible_size.y if look != null and look.visible_size.y > 0.0 else (look.cell.y if look != null and look.cell.y > 0 else 64.0)
	var h := floorf(base_h)
	return -(h - 64.0 * scale_y) + float(ceili((float_height + jump_height()) * -h))
