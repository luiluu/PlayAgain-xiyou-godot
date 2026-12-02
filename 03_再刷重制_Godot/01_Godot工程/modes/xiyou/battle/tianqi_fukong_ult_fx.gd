class_name XTianqiFukongUltFx
extends Control
## 【小A·天启篇·T656·未经审查】芙空（181）与咩咩子（182）四个大招全屏演出层。
## 依据：Kyo 12-01 定稿口径（只留封面停拍＋回战斗画面播 4 段特效，不做常驻领域，播完回原样），
## 素材取私密仓 T652 r5/r6 战斗特效关键帧（761012af、0f1901af）与封面定稿（赤红彗星 r5、其余三招 T659 r7 253540e8）。
## - 仅在天启篇存档（XTianqi.active）挂载并触发；西游档不建节点、零改动。
## - 双节点拆层（T656 R1 P2-1）：
##   1) 本节点（特效舞台 _stage 与战场压暗 _dim）挂在战斗背景／领域／压暗层之后、field 之前；
##   2) 第二节点（cover_layer，含封面 _cover 与封面压暗 _cover_dim）挂在 screen_fx 之后、record 与 ui 之前，
##      封面停拍期间覆盖角色／敌人／名牌／血条（不藏 field），同时保持队伍栏、行动条、自动／变速按钮与伤害统计在封面之上；
##      两个节点均纳入 XBattleScene._cam_base 随镜头震动，stop() 与 _exit_tree() 同步清理。
## - 特效位置（T656 R1）：按实际目标对齐（单体跟目标中心、全体跟敌群中心，起势段芙空跟施法者），不写死样稿站位。
## - 变速倍率复用 XSkin4A.battle_speed_mult()。
## - 跟设置「显示技能动画」（CombatSkillAnimation，默认关）走（T666，照宿傩演出口径）：关时不播全屏演出、技能照常结算；开时照旧播放。
## - 回退：ENABLED = false（四个大招不再播全屏演出，行为回到接入前）。

static var ENABLED := true
## 自动战斗测试（XBattleScene.force_auto）默认跳过阻塞等待，避免拖慢无关批测；专项测试可置 true 完整实测。
static var FORCE_IN_AUTO := false

const DIR := "res://content/tianqi/fukong_ult/"
const BOX := Vector2(1280, 720)
## T652 r5/r6 样稿（1280×720）里三敌阵中心与我方施法者中心，用于换算相对实际战斗目标的平移量
const REF_TARGET_POS := Vector2(355.0, 484.0)
const REF_CASTER_POS := Vector2(955.0, 472.0)
const TARGET_OFFSET_MIN := Vector2(-260.0, -220.0)
const TARGET_OFFSET_MAX := Vector2(380.0, 180.0)
const CASTER_OFFSET_MIN := Vector2(-220.0, -180.0)
const CASTER_OFFSET_MAX := Vector2(220.0, 180.0)

## 封面层 z_index：盖住 field 角色／敌人（z 0）、敌人名牌与血条／弱者角标（z 5）、turn_marker／turn_cue（z 6 且树序在前）；
## 封面显现期间临时把 ui／low_ui／record 提到 COVER_UI_Z（7），封面结束立即还原原 z_index
const COVER_Z := 6
const COVER_UI_Z := 7

const SK_RED_COMET := XTianqiFukong.FK_RED_COMET_ULT      # 11511 奥义·赤红彗星
const SK_COMET_FINALE := XTianqiFukong.FK_ALIEN_FINALE    # 11523 奥义·彗星终焉
const SK_RUINER_DIVE := XTianqiFukong.MM_RUINER_DIVE      # 11534 破棘灭尽旋·天
const SK_KING_DIVE := XTianqiFukong.MM_KING_DIVE          # 11543 破棘灭尽旋·极

const SKILL_IDS := [SK_RED_COMET, SK_COMET_FINALE, SK_RUINER_DIVE, SK_KING_DIVE]
## MV 单体技能 scope（1 敌单、7 友单、9 友单倒下）
const SINGLE_SCOPES := [1, 7, 9]

## 可替换封面资源位（1280×720 PNG）；后续换图直接替换对应文件即可
const COVERS := {
	SK_RED_COMET: DIR + "cover_red_comet.png",
	SK_COMET_FINALE: DIR + "cover_comet_finale.png",
	SK_RUINER_DIVE: DIR + "cover_ruiner_dive.png",
	SK_KING_DIVE: DIR + "cover_king_dive.png",
}

## 四招 4 段战斗特效图（T664 紧裁有效区 RGBA PNG，照 T652 r5/r6 关键帧顺序）
const FX_FRAMES := {
	SK_RED_COMET: [
		DIR + "fx_red_comet_01.png",
		DIR + "fx_red_comet_02.png",
		DIR + "fx_red_comet_03.png",
		DIR + "fx_red_comet_04.png",
	],
	SK_COMET_FINALE: [
		DIR + "fx_comet_finale_01.png",
		DIR + "fx_comet_finale_02.png",
		DIR + "fx_comet_finale_03.png",
		DIR + "fx_comet_finale_04.png",
	],
	SK_RUINER_DIVE: [
		DIR + "fx_ruiner_dive_01.png",
		DIR + "fx_ruiner_dive_02.png",
		DIR + "fx_ruiner_dive_03.png",
		DIR + "fx_ruiner_dive_04.png",
	],
	SK_KING_DIVE: [
		DIR + "fx_king_dive_01.png",
		DIR + "fx_king_dive_02.png",
		DIR + "fx_king_dive_03.png",
		DIR + "fx_king_dive_04.png",
	],
}

## T664 紧裁特效图在 1280×720 参考战斗画布上的精确落位矩形（来源：私密仓 T664_特效透明层/placement_1280x720.csv）
const FX_RECTS := {
	DIR + "fx_red_comet_01.png": Rect2(798, 137, 462, 431),
	DIR + "fx_red_comet_02.png": Rect2(166, 25, 957, 610),
	DIR + "fx_red_comet_03.png": Rect2(20, 212, 1126, 478),
	DIR + "fx_red_comet_04.png": Rect2(132, 468, 740, 172),
	DIR + "fx_comet_finale_01.png": Rect2(843, 90, 415, 527),
	DIR + "fx_comet_finale_02.png": Rect2(97, 104, 1070, 546),
	DIR + "fx_comet_finale_03.png": Rect2(100, 242, 788, 435),
	DIR + "fx_comet_finale_04.png": Rect2(105, 442, 690, 152),
	DIR + "fx_ruiner_dive_01.png": Rect2(177, 234, 973, 382),
	DIR + "fx_ruiner_dive_02.png": Rect2(35, 53, 1030, 612),
	DIR + "fx_ruiner_dive_03.png": Rect2(81, 70, 947, 588),
	DIR + "fx_ruiner_dive_04.png": Rect2(97, 423, 655, 234),
	DIR + "fx_king_dive_01.png": Rect2(158, 142, 1060, 538),
	DIR + "fx_king_dive_02.png": Rect2(87, 16, 987, 667),
	DIR + "fx_king_dive_03.png": Rect2(121, 38, 987, 630),
	DIR + "fx_king_dive_04.png": Rect2(143, 352, 970, 339),
}

## 1× 战斗速度下各段物理帧数（60 FPS）；实际每帧步进乘以 XSkin4A.battle_speed_mult()
## 封面停拍：淡入 9f + 定格 31f + 淡出 8f = 48f（0.80s）
## 4 段战斗特效：20f + 23f + 26f + 24f = 93f（1.55s，末尾 11f 平滑淡出至战场原样）
const COVER_FADE_IN := 9.0
const COVER_HOLD := 31.0
const COVER_FADE_OUT := 8.0
const COVER_FRAMES := COVER_FADE_IN + COVER_HOLD + COVER_FADE_OUT  # 48f
const STEP_FRAMES := [20.0, 23.0, 26.0, 24.0]
const TOTAL_BASE_FRAMES := 141.0  # 48 + 93 = 141f (2.35s @ 1x)
const STEP_XFER_FRAMES := 5.0     # 段间交叉淡化帧数
const TAIL_FADE_FRAMES := 11.0    # 第 4 段收尾淡出帧数

## 每招 4 段的战场氛围压暗色、微动效与对齐基准：
## [dim_color, offset_from, offset_to, scale_from, scale_to, anchor_mode("caster"|"target")]
const STEP_STYLE := {
	SK_RED_COMET: [
		[Color(0.02, 0.01, 0.01, 0.18), Vector2(-10, 12), Vector2(18, -16), 0.98, 1.02, "caster"],
		[Color(0.28, 0.03, 0.04, 0.44), Vector2(54, -34), Vector2(0, 0), 1.04, 1.00, "target"],
		[Color(0.35, 0.06, 0.06, 0.42), Vector2(0, 0), Vector2(0, 0), 0.92, 1.03, "target"],
		[Color(0.06, 0.01, 0.01, 0.06), Vector2(0, 0), Vector2(0, 0), 1.00, 1.00, "target"],
	],
	SK_COMET_FINALE: [
		[Color(0.12, 0.02, 0.16, 0.31), Vector2(-8, 12), Vector2(16, -14), 0.98, 1.02, "caster"],
		[Color(0.15, 0.03, 0.20, 0.51), Vector2(52, -32), Vector2(0, 0), 1.04, 1.00, "target"],
		[Color(0.22, 0.03, 0.15, 0.47), Vector2(0, 0), Vector2(0, 0), 0.92, 1.04, "target"],
		[Color(0.08, 0.02, 0.10, 0.06), Vector2(0, 0), Vector2(0, 0), 1.00, 1.00, "target"],
	],
	SK_RUINER_DIVE: [
		[Color(0.04, 0.03, 0.01, 0.16), Vector2(18, 12), Vector2(-10, -4), 0.98, 1.01, "target"],
		[Color(0.28, 0.20, 0.09, 0.39), Vector2(8, -28), Vector2(0, 0), 0.95, 1.02, "target"],
		[Color(0.06, 0.05, 0.02, 0.22), Vector2(36, -24), Vector2(0, 0), 1.02, 1.00, "target"],
		[Color(0.04, 0.03, 0.02, 0.05), Vector2(0, 0), Vector2(0, 0), 1.00, 1.00, "target"],
	],
	SK_KING_DIVE: [
		[Color(0.10, 0.13, 0.18, 0.24), Vector2(18, 12), Vector2(-10, -4), 0.98, 1.01, "target"],
		[Color(0.11, 0.15, 0.21, 0.43), Vector2(8, -28), Vector2(0, 0), 0.95, 1.03, "target"],
		[Color(0.18, 0.06, 0.10, 0.35), Vector2(36, -24), Vector2(0, 0), 0.97, 1.02, "target"],
		[Color(0.03, 0.06, 0.05, 0.04), Vector2(0, 0), Vector2(0, 0), 1.00, 1.00, "target"],
	],
}

static var _tex_cache := {}

## 底层特效节点（挂在 field 之前）
var _dim: ColorRect
var _stage: Control       # 居中 1280×720 盒，与 field 战斗坐标 1:1 对齐
var _fx_prev: TextureRect
var _fx_cur: TextureRect

## 上层封面节点（独立第二节点，挂在 screen_fx 之后、record 与 ui 之前）
var cover_layer: Control = null
var _cover_dim: ColorRect = null
var _cover: TextureRect = null

## 所属战斗场景弱引用（用于在封面显示期间保持 ui／low_ui／record 在封面之上，结束后立刻复原）
var _scene_ref: WeakRef = null
var _ui_z_saved := {}
var _ui_elevated := false

var _origin_offset := Vector2.ZERO
var _playing := false
var _skill_id := 0
var _frame := 0.0         # 当前已推进到的基础帧数（0..TOTAL_BASE_FRAMES）
var _speed := 1.0         # 每物理帧推进的基础帧数（来自 XSkin4A.battle_speed_mult()）
var _phase := "idle"      # "idle" / "cover" / "fx"
var _step := 0            # 0（非特效段）或 1..4（当前展示的特效段号）
var _active_cover := ""
var _active_fx := ""
var _target_anchor := REF_TARGET_POS
var _caster_anchor := REF_CASTER_POS
var _target_offset := Vector2.ZERO
var _caster_offset := Vector2.ZERO
var _last_fx_offset := Vector2.ZERO
## 最近一次演出的简要记录（供测试核验完整经历封面→1→2→3→4→退场）
var played_history: Array = []


## 是否应在当前战斗挂载本层（只管天启篇，西游档不挂载）
static func should_mount(logic) -> bool:
	if not ENABLED or logic == null or logic.state == null:
		return false
	return XTianqi.active(logic.state)


## 创建并挂载底层特效节点（由 XBattleScene._ready 在背景／领域／dim 之后、field 之前调用）
static func mount(scene: Control, logic, origin: Vector2) -> XTianqiFukongUltFx:
	if not should_mount(logic) or scene == null:
		return null
	var node := XTianqiFukongUltFx.new()
	node.name = "TianqiFukongUltFx"
	node._origin_offset = origin
	node._scene_ref = weakref(scene)
	scene.add_child(node)
	return node


## 创建并挂载第二节点：封面层（由 XBattleScene._ready 在 screen_fx 之后、record 与 ui 之前调用）
static func mount_cover(scene: Control, ult: XTianqiFukongUltFx, logic) -> Control:
	if not should_mount(logic) or scene == null or ult == null:
		return null
	var layer := Control.new()
	layer.name = "TianqiFukongUltCover"
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.z_index = COVER_Z
	layer.visible = false

	var cdim := ColorRect.new()
	cdim.name = "CoverDim"
	cdim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cdim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cdim.color = Color(0, 0, 0, 0)
	cdim.visible = false
	layer.add_child(cdim)

	var cov := TextureRect.new()
	cov.name = "Cover"
	cov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cov.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cov.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cov.modulate = Color(1, 1, 1, 0)
	cov.visible = false
	layer.add_child(cov)

	scene.add_child(layer)
	ult.cover_layer = layer
	ult._cover_dim = cdim
	ult._cover = cov
	return layer


## 这次行动是否触发芙空／咩咩子大招全屏演出
## 照宿傩演出（XBattleScene._sukuna_fx）跟「显示技能动画」开关（CombatSkillAnimation，默认关）走：
## 开关关时不播全屏演出，技能照常结算；开时照旧播放。
static func ult_action(logic, l: Dictionary) -> bool:
	if not ENABLED or logic == null or logic.state == null or not XTianqi.active(logic.state):
		return false
	if not XConfig.flag("CombatSkillAnimation"):
		return false
	if XHangUp.fast_fighting(logic.state):
		return false
	if XBattleScene.force_auto and not FORCE_IN_AUTO:
		return false
	var user = l.get("user")
	if not (user is XActor):
		return false
	if not XTianqiFukong.ACTORS.has(int(user.actor_id)):
		return false
	var skill: Dictionary = l.get("skill", {})
	var sid := int(skill.get("id", 0))
	return COVERS.has(sid)


## 按实际战斗站位计算本次演出的目标与施法者中心（单体跟目标、全体跟敌群中心）
static func resolve_anchors(scene, l: Dictionary, hits: Array = []) -> Dictionary:
	if not ENABLED or scene == null:
		return {"target": REF_TARGET_POS, "caster": REF_CASTER_POS, "is_single": false}
	var sprites: Dictionary = scene.sprites if scene.get("sprites") is Dictionary else {}
	var logic = scene.get("logic")
	var skill: Dictionary = l.get("skill", {}) if l.get("skill") is Dictionary else {}
	var scope := int(skill.get("scope", 2))
	var is_single := SINGLE_SCOPES.has(scope)

	var targets: Array = []
	if is_single:
		var t = l.get("target")
		if t != null and sprites.has(t):
			targets.append(t)
		elif not hits.is_empty():
			for h in hits:
				var ht = h.get("target") if h is Dictionary else h
				if ht != null and sprites.has(ht):
					targets.append(ht)
					break
	if targets.is_empty() and logic != null:
		var alive_foes: Array = []
		var any_foes: Array = []
		for e in logic.enemies:
			if sprites.has(e):
				any_foes.append(e)
				if e.is_alive():
					alive_foes.append(e)
		targets = alive_foes if not alive_foes.is_empty() else any_foes

	var target_pos := REF_TARGET_POS
	if not targets.is_empty():
		var sum := Vector2.ZERO
		for e in targets:
			var sp = sprites[e]
			sum += sp.position - Vector2(0.0, float(sp.height()) * 0.5)
		target_pos = sum / float(targets.size())

	var caster_pos := REF_CASTER_POS
	var user = l.get("user")
	if user != null and sprites.has(user):
		var usp = sprites[user]
		caster_pos = usp.position - Vector2(0.0, float(usp.height()) * 0.5)

	return {"target": target_pos, "caster": caster_pos, "is_single": is_single}


static func cover_path_for(skill_id: int) -> String:
	return str(COVERS.get(skill_id, ""))


static func fx_paths_for(skill_id: int) -> Array:
	return FX_FRAMES.get(skill_id, []).duplicate()


static func fx_rect_for(path: String) -> Rect2:
	if not ENABLED:
		return Rect2(Vector2.ZERO, BOX)
	return FX_RECTS.get(path, Rect2(Vector2.ZERO, BOX))


## 复用项目统一的战斗变速倍率（XSkin4A.battle_speed_mult()）
static func speed_scale() -> float:
	if not ENABLED:
		return 1.0
	return maxf(1.0, XSkin4A.battle_speed_mult())


static func total_wait_frames() -> int:
	if not ENABLED:
		return 0
	return int(ceilf(TOTAL_BASE_FRAMES / speed_scale()))


static func _load_tex(path: String) -> Texture2D:
	if path == "":
		return null
	if _tex_cache.has(path):
		return _tex_cache[path]
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_tex_cache[path] = tex
	return tex


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

	_dim = ColorRect.new()
	_dim.name = "Dim"
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim.color = Color(0, 0, 0, 0)
	_dim.visible = false
	add_child(_dim)

	_stage = Control.new()
	_stage.name = "FxStage"
	_stage.position = _origin_offset
	_stage.size = BOX
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.clip_contents = false
	add_child(_stage)

	_fx_prev = _make_fx_rect("FxPrev")
	_stage.add_child(_fx_prev)
	_fx_cur = _make_fx_rect("FxCur")
	_stage.add_child(_fx_cur)


func _exit_tree() -> void:
	stop()


func _make_fx_rect(node_name: String) -> TextureRect:
	var r := TextureRect.new()
	r.name = node_name
	r.position = Vector2.ZERO
	r.size = BOX
	r.pivot_offset = BOX / 2.0
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.modulate = Color(1, 1, 1, 0)
	r.visible = false
	return r


## 封面停拍期间临时将战斗界面（ui／low_ui／record）保持在封面层（COVER_Z）之上；封面退场或 stop() 时立即还原
func _set_cover_ui_elevated(on: bool) -> void:
	if on == _ui_elevated:
		return
	var sc = _scene_ref.get_ref() if _scene_ref != null else null
	if on:
		_ui_z_saved.clear()
		if sc != null and is_instance_valid(sc):
			for key in ["ui", "low_ui", "record"]:
				var n = sc.get(key)
				if n is CanvasItem and is_instance_valid(n):
					_ui_z_saved[n] = n.z_index
					if n.z_index < COVER_UI_Z:
						n.z_index = COVER_UI_Z
		_ui_elevated = true
	else:
		for n in _ui_z_saved:
			if n is CanvasItem and is_instance_valid(n):
				n.z_index = int(_ui_z_saved[n])
		_ui_z_saved.clear()
		_ui_elevated = false


## 从战斗场景行动记录启动（自动按实际目标对齐特效位置）
func start_for_scene(scene, l: Dictionary, hits: Array = []) -> int:
	if not ENABLED:
		return 0
	var sid := int((l.get("skill", {}) as Dictionary).get("id", 0))
	var anchors := resolve_anchors(scene, l, hits)
	return start(sid, anchors)


## 开始一次性演出；返回应等待的物理帧数（0 表示未开演）
func start(skill_id: int, anchors := {}) -> int:
	if not ENABLED or not COVERS.has(skill_id):
		return 0
	stop()
	_skill_id = skill_id
	_speed = speed_scale()
	_frame = 0.0
	_playing = true
	_phase = "cover"
	_step = 0
	_active_cover = cover_path_for(skill_id)
	_active_fx = ""
	_target_anchor = anchors.get("target", REF_TARGET_POS) if anchors is Dictionary else REF_TARGET_POS
	_caster_anchor = anchors.get("caster", REF_CASTER_POS) if anchors is Dictionary else REF_CASTER_POS
	_target_offset = (_target_anchor - REF_TARGET_POS).clamp(TARGET_OFFSET_MIN, TARGET_OFFSET_MAX)
	_caster_offset = (_caster_anchor - REF_CASTER_POS).clamp(CASTER_OFFSET_MIN, CASTER_OFFSET_MAX)
	_last_fx_offset = Vector2.ZERO
	visible = true
	if cover_layer != null and is_instance_valid(cover_layer):
		cover_layer.visible = true
	if _cover != null and is_instance_valid(_cover):
		var csize := cover_layer.size if cover_layer != null and cover_layer.size.x > 0.0 else (size if size.x > 0.0 else BOX)
		_cover.pivot_offset = csize / 2.0
		_cover.texture = _load_tex(_active_cover)
	played_history.append({
		"skill_id": skill_id,
		"cover": _active_cover,
		"target_anchor": _target_anchor,
		"target_offset": _target_offset,
		"steps_seen": [],
		"ended": false,
	})
	_apply_frame(0.0)
	return total_wait_frames()


## 立刻停止并彻底清理两个节点，恢复战斗画面原样（不残留）
func stop() -> void:
	if _playing and not played_history.is_empty():
		played_history[played_history.size() - 1]["ended"] = true
	_playing = false
	_skill_id = 0
	_frame = 0.0
	_phase = "idle"
	_step = 0
	_active_cover = ""
	_active_fx = ""
	_last_fx_offset = Vector2.ZERO
	_set_cover_ui_elevated(false)
	visible = false
	if _dim != null and is_instance_valid(_dim):
		_dim.visible = false
		_dim.color = Color(0, 0, 0, 0)
	if cover_layer != null and is_instance_valid(cover_layer):
		cover_layer.visible = false
	if _cover_dim != null and is_instance_valid(_cover_dim):
		_cover_dim.visible = false
		_cover_dim.color = Color(0, 0, 0, 0)
	if _cover != null and is_instance_valid(_cover):
		_cover.visible = false
		_cover.modulate = Color(1, 1, 1, 0)
		_cover.scale = Vector2.ONE
		_cover.texture = null
	if _fx_prev != null and is_instance_valid(_fx_prev):
		_fx_prev.visible = false
		_fx_prev.modulate = Color(1, 1, 1, 0)
		_fx_prev.position = Vector2.ZERO
		_fx_prev.scale = Vector2.ONE
		_fx_prev.texture = null
	if _fx_cur != null and is_instance_valid(_fx_cur):
		_fx_cur.visible = false
		_fx_cur.modulate = Color(1, 1, 1, 0)
		_fx_cur.position = Vector2.ZERO
		_fx_cur.scale = Vector2.ONE
		_fx_cur.texture = null


func _physics_process(_delta: float) -> void:
	if not _playing:
		return
	advance_frames(1.0)


## 推进 n 个物理帧（也可由测试确定性调用）
func advance_frames(n: float) -> void:
	if not _playing:
		return
	_frame += maxf(n, 0.0) * _speed
	if _frame >= TOTAL_BASE_FRAMES:
		stop()
		return
	_apply_frame(_frame)


## 直接定格到指定基础帧（测试／截图用，0 <= base_frame < TOTAL_BASE_FRAMES）
func seek_base_frame(base_frame: float) -> void:
	if not _playing:
		return
	_frame = clampf(base_frame, 0.0, TOTAL_BASE_FRAMES)
	if _frame >= TOTAL_BASE_FRAMES:
		stop()
		return
	_apply_frame(_frame)


static func _smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


func _step_align_offset(st: Array) -> Vector2:
	return _caster_offset if str(st[5]) == "caster" else _target_offset


func _apply_frame(f: float) -> void:
	# 阶段 0：上层节点 cover_layer 播放全屏封面切入停拍（0 .. COVER_FRAMES）
	if f < COVER_FRAMES:
		_phase = "cover"
		_step = 0
		_active_fx = ""
		_set_cover_ui_elevated(true)
		_dim.visible = false
		_dim.color = Color(0, 0, 0, 0)
		_fx_prev.visible = false
		_fx_cur.visible = false
		var a := 1.0
		var sc := 1.0
		if f < COVER_FADE_IN:
			var p := _smooth(f / COVER_FADE_IN)
			a = p
			sc = lerpf(1.06, 1.00, p)
		elif f < COVER_FADE_IN + COVER_HOLD:
			var p := (f - COVER_FADE_IN) / COVER_HOLD
			a = 1.0
			sc = lerpf(1.00, 1.02, p)
		else:
			var p := _smooth((f - COVER_FADE_IN - COVER_HOLD) / COVER_FADE_OUT)
			a = 1.0 - p
			sc = lerpf(1.02, 1.06, p)
		if cover_layer != null and is_instance_valid(cover_layer):
			cover_layer.visible = true
		if _cover != null and is_instance_valid(_cover):
			var csize := cover_layer.size if cover_layer != null and cover_layer.size.x > 0.0 else (size if size.x > 0.0 else BOX)
			_cover.pivot_offset = csize / 2.0
			_cover.scale = Vector2(sc, sc)
			_cover.modulate = Color(1, 1, 1, a)
			_cover.visible = a > 0.001 and _cover.texture != null
		if _cover_dim != null and is_instance_valid(_cover_dim):
			var dim_a := 0.35 * a
			_cover_dim.color = Color(0.02, 0.02, 0.04, dim_a)
			_cover_dim.visible = dim_a > 0.001
		return

	# 阶段 1～4：封面退场，底层节点在战斗画面（field 之下）播 4 段手绘特效
	_phase = "fx"
	_set_cover_ui_elevated(false)
	if cover_layer != null and is_instance_valid(cover_layer):
		cover_layer.visible = false
	if _cover != null and is_instance_valid(_cover):
		_cover.visible = false
		_cover.modulate = Color(1, 1, 1, 0)
	if _cover_dim != null and is_instance_valid(_cover_dim):
		_cover_dim.visible = false
		_cover_dim.color = Color(0, 0, 0, 0)

	var fx_f := f - COVER_FRAMES
	var idx := 0
	var acc := 0.0
	for k in range(STEP_FRAMES.size()):
		var dur: float = STEP_FRAMES[k]
		if fx_f < acc + dur or k == STEP_FRAMES.size() - 1:
			idx = k
			break
		acc += dur

	var local_f := fx_f - acc
	var dur: float = STEP_FRAMES[idx]
	var prog := clampf(local_f / maxf(dur, 1.0), 0.0, 1.0)
	_step = idx + 1
	if not played_history.is_empty():
		var seen: Array = played_history[played_history.size() - 1]["steps_seen"]
		if not seen.has(_step):
			seen.append(_step)

	var paths: Array = FX_FRAMES.get(_skill_id, [])
	var styles: Array = STEP_STYLE.get(_skill_id, [])
	if paths.size() < 4 or styles.size() < 4:
		stop()
		return

	_active_fx = str(paths[idx])
	var st: Array = styles[idx]
	var dim_col: Color = st[0]
	var pos_from: Vector2 = st[1]
	var pos_to: Vector2 = st[2]
	var sc_from: float = float(st[3])
	var sc_to: float = float(st[4])
	var align_cur := _step_align_offset(st)

	var alpha_cur := 1.0
	var alpha_prev := 0.0
	if idx == 0 and local_f < STEP_XFER_FRAMES:
		alpha_cur = _smooth(local_f / STEP_XFER_FRAMES)
	elif idx > 0 and local_f < STEP_XFER_FRAMES:
		var blend := _smooth(local_f / STEP_XFER_FRAMES)
		alpha_cur = blend
		alpha_prev = 1.0 - blend
		var prev_path := str(paths[idx - 1])
		var prev_rect := fx_rect_for(prev_path)
		var prev_st: Array = styles[idx - 1]
		var prev_dim: Color = prev_st[0]
		dim_col = prev_dim.lerp(dim_col, blend)
		_fx_prev.texture = _load_tex(prev_path)
		_fx_prev.size = prev_rect.size
		_fx_prev.pivot_offset = prev_rect.size / 2.0
		_fx_prev.position = prev_rect.position + _step_align_offset(prev_st) + prev_st[2]
		_fx_prev.scale = Vector2(float(prev_st[4]), float(prev_st[4]))
		_fx_prev.modulate = Color(1, 1, 1, alpha_prev)
		_fx_prev.visible = alpha_prev > 0.001 and _fx_prev.texture != null
	else:
		_fx_prev.visible = false

	# 第 4 段收尾平滑淡出至战场原样（不做常驻领域）
	if idx == 3:
		var remain := dur - local_f
		if remain < TAIL_FADE_FRAMES:
			var tail := _smooth(remain / TAIL_FADE_FRAMES)
			alpha_cur *= tail
			dim_col.a *= tail

	_dim.color = dim_col
	_dim.visible = dim_col.a > 0.001

	var ep := _smooth(prog)
	var cur_rect := fx_rect_for(_active_fx)
	_fx_cur.texture = _load_tex(_active_fx)
	_fx_cur.size = cur_rect.size
	_fx_cur.pivot_offset = cur_rect.size / 2.0
	_last_fx_offset = align_cur + pos_from.lerp(pos_to, ep)
	_fx_cur.position = cur_rect.position + _last_fx_offset
	var sc := lerpf(sc_from, sc_to, ep)
	_fx_cur.scale = Vector2(sc, sc)
	_fx_cur.modulate = Color(1, 1, 1, alpha_cur)
	_fx_cur.visible = alpha_cur > 0.001 and _fx_cur.texture != null


# ---- 状态查询（供测试与核验） ----

func is_playing() -> bool:
	return _playing


func current_skill_id() -> int:
	if not ENABLED:
		return 0
	return _skill_id


func current_phase() -> String:
	return _phase


func current_step() -> int:
	if not ENABLED:
		return 0
	return _step


func active_cover_path() -> String:
	return _active_cover


func active_fx_path() -> String:
	return _active_fx


func cover_alpha() -> float:
	if not ENABLED:
		return 0.0
	return _cover.modulate.a if _cover != null and is_instance_valid(_cover) and _cover.visible else 0.0


func cover_dim_alpha() -> float:
	if not ENABLED:
		return 0.0
	return _cover_dim.color.a if _cover_dim != null and is_instance_valid(_cover_dim) and _cover_dim.visible else 0.0


func fx_alpha() -> float:
	if not ENABLED:
		return 0.0
	return _fx_cur.modulate.a if _fx_cur != null and is_instance_valid(_fx_cur) and _fx_cur.visible else 0.0


func dim_alpha() -> float:
	if not ENABLED:
		return 0.0
	return _dim.color.a if _dim != null and is_instance_valid(_dim) and _dim.visible else 0.0


func target_anchor() -> Vector2:
	if not ENABLED:
		return Vector2.ZERO
	return _target_anchor


func target_offset() -> Vector2:
	if not ENABLED:
		return Vector2.ZERO
	return _target_offset


func current_fx_offset() -> Vector2:
	if not ENABLED:
		return Vector2.ZERO
	return _last_fx_offset
