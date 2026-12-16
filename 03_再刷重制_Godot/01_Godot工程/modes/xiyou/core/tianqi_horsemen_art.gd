class_name XTianqiHorsemenArt
extends RefCounted
## 【小A·天启篇·未经审查】天启四骑士战斗美术接入（T818，源 新美术/Tianqi*_v1，导出 03_转换工具/天启四骑士美术导出.py）。
## 成品图在 res://content/tianqi/horsemen/（来源与规格见同目录 README.md）。
##
## 已接入 Kyo 确认定稿的部分（待看稿不接入，仍借 shell_enemy 占位）：
## - 战争骑士·莉co（T11 v3 粉紫洛丽塔定稿）：Tianqi_Horsemen_War.png（512×472，2×图，appearances.json 配 scale=0.5）。
## - 饥荒骑士·小镇做题家三阶悟道（T10 v4 定稿）：同画布原位 4 层拆件（照七首之龙 XTianqiQiyinArt 叠层格式）：
##   本体 Tianqi_Horsemen_Famine.png ＋ 倒悬铜钱剑 _sword ＋ 铜钱匕 _dagger ＋ 展开金书 _book。
##   36 层本体战三阶悟道（phase >= 3 / broke2）浮现三件法宝并独立相位悬浮；1～2 阶／影子／生存战暂仅显本体。
## - 瘟疫骑士·混子「盾之真身」（概念 v2 已确认，独立特效层 v1）：Tianqi_Horsemen_Plague_shield.png（512×512 透明），
##   36 层本体战 2 阶起开盾（shield_open 且未碎盾）在混子身前叠出半透明灵盾，碎盾窗口期隐藏、恢复嘲讽后重现。
##
## 只管启封档四骑士战（XTianqiHorsemen），发行构建自动换成空壳、图片位于 content/tianqi/* 排除名单内，西游档零改动。
## 回退开关 ENABLED：false＝四骑士全部回退借 shell_enemy 占位图，拆件与盾之真身不显示。

static var ENABLED := true

const DIR := "res://content/tianqi/horsemen/"
const BATTLER_PREFIX := "Tianqi_Horsemen_"
const WAR := "Tianqi_Horsemen_War"
const FAMINE := "Tianqi_Horsemen_Famine"
const PLAGUE_SHIELD := "Tianqi_Horsemen_Plague_shield"
## 饥荒三阶同画布原位拆件（剑、匕、书），与七首之龙头部分层同格式
const FAMINE_PARTS := ["sword", "dagger", "book"]
const FAMINE_PART_PHASES := {"sword": 0.0, "dagger": 2.1, "book": 4.2}
const FAMINE_FLOAT_PX := 8.0  # 2× 贴图坐标下 ±8 px ＝ 4 逻辑像素柔和悬浮

## 敌人身上的元数据标记（XEnemy meta）
const META_LINE := "xhorsemen_art_line"
const META_FAMINE_PARTS := "xhorsemen_famine_parts"
const META_PLAGUE_SHIELD := "xhorsemen_plague_shield"

## 盾之真身相对混子精灵根节点（脚底）的逻辑偏移与缩放（面向右侧我方一侧）
const SHIELD_OFFSET := Vector2(58.0, -118.0)
const SHIELD_SCALE := Vector2(0.42, 0.42)


## 哪条线已有定稿战斗图（待看稿返回空串，继续借 shell_enemy 占位）
static func battler_name_for(line: String) -> String:
	match line:
		"war":
			return WAR
		"famine":
			return FAMINE
	return ""


## XTianqiHorsemen._knight_rec 调：换成已定稿的战斗图（去掉原版侧视图与色相偏移）
static func dress_knight(rec: Dictionary, line: String) -> void:
	if not ENABLED:
		return
	var bn := battler_name_for(line)
	if bn == "" or XDB.img_path("sv_enemies", bn) == "":
		return
	rec.battlerName = bn
	rec.battlerHue = 0
	var meta: Dictionary = rec.get("meta", {}).duplicate()
	meta.erase("Sideview Battler")
	rec.meta = meta


## 同步骑士本体的渲染元数据（开战、换阶段、碎盾／恢复嘲讽时由 XTianqiHorsemen 调）
static func sync_fight(logic) -> void:
	if logic == null or not XTianqiHorsemen.active(logic):
		return
	var f := XTianqiHorsemen.fight(logic)
	var kn = f.get("knight")
	if kn == null:
		return
	var line := str(f.get("line", ""))
	var mode := str(f.get("mode", "body"))
	var phase := int(f.get("phase", 1))
	var shield_on := line == "plague" and mode == "body" \
		and bool(f.get("shield_open", false)) and int(f.get("broken_turn", -1)) < 0
	var famine_parts := line == "famine" and mode == "body" and (phase >= 3 or bool(f.get("broke2", false)))
	sync_enemy(kn, line, famine_parts, shield_on)


static func sync_enemy(e, line: String, famine_parts: bool, plague_shield: bool) -> void:
	if e == null:
		return
	e.set_meta(META_LINE, line)
	e.set_meta(META_FAMINE_PARTS, famine_parts)
	e.set_meta(META_PLAGUE_SHIELD, plague_shield)


## XDB.img_path 的新美术分流：sv_enemies/Tianqi_Horsemen_*
static func battler_path(name: String) -> String:
	if not name.begins_with(BATTLER_PREFIX):
		return ""
	var p := DIR + name + ".png"
	return p if ResourceLoader.exists(p) else ""


static func _art_name(e) -> String:
	if not e is XEnemy or (e as XEnemy).horseman.is_empty():
		return ""
	return str((e as XEnemy).horseman.rec.get("battlerName", ""))


## XBattlerSprite._process（敌人分支）：饥荒三阶拆件叠层与悬浮、瘟疫盾之真身特效
static func update_sprite(sp) -> void:
	if sp == null or not sp.battler is XEnemy or (sp.battler as XEnemy).horseman.is_empty():
		return
	var e := sp.battler as XEnemy
	var name := _art_name(e)
	var line := str(e.get_meta(META_LINE, ""))
	if not name.begins_with(BATTLER_PREFIX) and line != "plague":
		return
	var body := sp.sprite as Sprite2D
	if body == null:
		return
	if not ENABLED:
		_hide_extras(sp, body)
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	var alive := e.is_alive()
	if name.begins_with(BATTLER_PREFIX):
		if not body.has_meta("xhorsemen_art"):
			body.set_meta("xhorsemen_art", true)
			body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			if body.material is ShaderMaterial:
				(body.material as ShaderMaterial).set_shader_parameter("hue", 0.0)
				(body.material as ShaderMaterial).set_shader_parameter("crisp", false)
			if name == FAMINE:
				for pk in FAMINE_PARTS:
					var p := XDB.img_path("sv_enemies", "%s_%s" % [FAMINE, pk])
					if p == "":
						continue
					var part := Sprite2D.new()
					part.name = "horsemen_part_" + pk
					part.texture = XAppearance.kept_load(p)
					part.centered = true
					part.use_parent_material = true
					part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
					body.add_child(part)
		if name == FAMINE:
			var show_parts := bool(e.get_meta(META_FAMINE_PARTS, false))
			for pk in FAMINE_PARTS:
				var part := body.get_node_or_null("horsemen_part_" + pk) as Sprite2D
				if part != null:
					part.visible = show_parts
					var dy := sin(t * 2.4 + float(FAMINE_PART_PHASES.get(pk, 0.0))) * FAMINE_FLOAT_PX if (show_parts and alive) else 0.0
					part.offset = body.offset + Vector2(0.0, dy)
	if line == "plague":
		var show_shield := alive and bool(e.get_meta(META_PLAGUE_SHIELD, false))
		var sh := sp.get_node_or_null("horsemen_plague_shield") as Sprite2D
		if show_shield and sh == null:
			var spath := XDB.img_path("sv_enemies", PLAGUE_SHIELD)
			if spath != "":
				sh = Sprite2D.new()
				sh.name = "horsemen_plague_shield"
				sh.texture = XAppearance.kept_load(spath)
				sh.centered = true
				sh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				sh.scale = SHIELD_SCALE
				sh.z_index = 2
				sp.add_child(sh)
		if sh != null:
			sh.visible = show_shield
			if show_shield:
				sh.position = SHIELD_OFFSET + Vector2(0.0, sin(t * 2.0) * 3.0)
				sh.modulate = Color(1.0, 1.0, 1.0, 0.84 + 0.12 * sin(t * 2.4))


static func _hide_extras(sp, body: Sprite2D) -> void:
	for pk in FAMINE_PARTS:
		var part := body.get_node_or_null("horsemen_part_" + pk) as Sprite2D
		if part != null:
			part.visible = false
	var sh := sp.get_node_or_null("horsemen_plague_shield") as Sprite2D
	if sh != null:
		sh.visible = false
