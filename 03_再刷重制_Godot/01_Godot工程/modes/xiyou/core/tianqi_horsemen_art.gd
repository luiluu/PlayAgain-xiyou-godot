class_name XTianqiHorsemenArt
extends RefCounted
## 【小A·天启篇·未经审查】天启四骑士与小怪／援军 18 动作像素战斗图集接入（T967／T999／T1004；源私密设计仓四骑士动作图集，导出 03_转换工具/天启四骑士美术导出.py）。
## 成品图在 res://content/tianqi/horsemen/：
## - 四位骑士（1728×1152，9 列×6 行，每格 192×192，朝右，脚底 y=191，最近邻 1:1 像素）：
##   - 死亡骑士·勇者：Tianqi_Horsemen_Death.png（随终末层数渐大，见 T997）
##   - 战争骑士·莉co：Tianqi_Horsemen_War.png
##   - 饥荒骑士·小镇做题家：
##     - 一阶身体层 Tianqi_Horsemen_Famine_p1.png（无法宝层；35 层影子与开场生存战照现有规则固定按一阶显示）
##     - 二阶身体层 Tianqi_Horsemen_Famine_p2.png ＋ 二阶法宝层 Tianqi_Horsemen_Famine_p2_treasures.png
##     - 三阶身体层 Tianqi_Horsemen_Famine.png ＋ 三阶法宝层 Tianqi_Horsemen_Famine_treasures.png
##     （法宝层垫在身体层下方、同格同步切帧，阶段切换时身体与法宝同一帧原子切换）
##   - 瘟疫骑士·混子：Tianqi_Horsemen_Plague.png ＋ 盾之真身特效 Tianqi_Horsemen_Plague_shield.png
## - 援军与小怪（1152×768，9 列×6 行，每格 128×128，朝右，脚底 y=127，最近邻 1:1 像素；开场生存战仍借原版 31／514 不换）：
##   - 战争援军·灯芯：Tianqi_Horsemen_War_Wick.png（普攻 → S06 thrust，受击 S04、濒死 S14、倒地 S17 停末帧）
##   - 饥荒小怪·塌团：Tianqi_Horsemen_Famine_Dough.png（被做题家吞食前 → S05 evade 后缩、吞完消失；被我方击倒 → S17 停末帧）
##   - 混子小弟 A·板砖：Tianqi_Horsemen_Plague_Brick.png（拍板砖 → S07 swing）
##   - 混子小弟 B·喷嚏：Tianqi_Horsemen_Plague_Sneeze.png（打喷嚏 → S10 spell）
##   - 混子小弟 C·喇叭：Tianqi_Horsemen_Plague_Horn.png（起哄 → S09 skill）
##
## 只管启封档四骑士战（XTianqiHorsemen），发行构建自动换成空壳、图片位于 content/tianqi/* 排除名单内，西游档零改动。
## 回退开关 ENABLED：false＝四骑士与小怪／援军全部回退借 shell_enemy 占位图，法宝层与盾之真身不显示，动作／受击回退原敌人演出。

static var ENABLED := true

const DIR := "res://content/tianqi/horsemen/"
const BATTLER_PREFIX := "Tianqi_Horsemen_"
const DEATH := "Tianqi_Horsemen_Death"
const WAR := "Tianqi_Horsemen_War"
const FAMINE_P1 := "Tianqi_Horsemen_Famine_p1"
const FAMINE_P2 := "Tianqi_Horsemen_Famine_p2"
const FAMINE_P2_TREASURES := "Tianqi_Horsemen_Famine_p2_treasures"
const FAMINE := "Tianqi_Horsemen_Famine"
const FAMINE_TREASURES := "Tianqi_Horsemen_Famine_treasures"
const PLAGUE := "Tianqi_Horsemen_Plague"
const PLAGUE_SHIELD := "Tianqi_Horsemen_Plague_shield"
const WAR_WICK := "Tianqi_Horsemen_War_Wick"
const FAMINE_DOUGH := "Tianqi_Horsemen_Famine_Dough"
const PLAGUE_BRICK := "Tianqi_Horsemen_Plague_Brick"
const PLAGUE_SNEEZE := "Tianqi_Horsemen_Plague_Sneeze"
const PLAGUE_HORN := "Tianqi_Horsemen_Plague_Horn"

## 做题家各阶段身体层图名（1 阶＝布袍散纸、2 阶＝中举纸卷、3 阶＝悟道华服）
const FAMINE_STAGE_BATTLERS := {
	1: FAMINE_P1,
	2: FAMINE_P2,
	3: FAMINE,
}
## 做题家各阶段法宝层图名（1 阶无；2 阶＝短剑层；3 阶＝三法宝层）
const FAMINE_STAGE_TREASURES := {
	2: FAMINE_P2_TREASURES,
	3: FAMINE_TREASURES,
}
## 援军与小怪图名（混子小弟 A／B／C、战争援军 war、饥荒小怪 famine）
const PLAGUE_MINIONS := {
	"A": PLAGUE_BRICK,
	"B": PLAGUE_SNEEZE,
	"C": PLAGUE_HORN,
}
const MINION_BATTLERS := {
	"A": PLAGUE_BRICK,
	"B": PLAGUE_SNEEZE,
	"C": PLAGUE_HORN,
	"war": WAR_WICK,
	"famine": FAMINE_DOUGH,
}

## T1015：四位骑士的地图行走图（单人 $ 图 144×192，3 列×4 行、48 格，行序下左右上，中列停步；源私密设计仓换皮成图）。
## 只在 36 层决战路上摆本线那一位（XTianqiSummit.knight_spot＋XMapScene.sync_tianqi_knight；Kyo 12-31 定，大厅／35 层／开场天外天都不放）。
## 发行空壳两个函数都给 ""、图也不进包（content/tianqi/* 排除）
const WALK_DIR := "res://content/tianqi/horsemen_walk/"
const WALK_PREFIX := "$Tianqi_Horsemen_"
const WALK_NAMES := {
	"death": "$Tianqi_Horsemen_Death_Walk",
	"war": "$Tianqi_Horsemen_War_Walk",
	"famine": "$Tianqi_Horsemen_Famine_Walk",
	"plague": "$Tianqi_Horsemen_Plague_Walk",
}

## 骑士与混子三小弟招式键 → 18 动作名映射（与 XAppearance.MOTIONS 一一对应）
const SKILL_MOTIONS := {
	# 死亡骑士·勇者
	"red": "chant",        # 红宝石（加攻蓄势）
	"blue": "guard",       # 蓝宝石（加防举盾）
	"holy": "item",        # 圣水（回血用道具）
	"follow": "thrust",    # 追加普攻（近身直刺）
	"holy_sword": "swing", # 神圣剑（多段重劈）
	"doom_cast": "spell",  # 影子·现在一切结束了（宣判死期施法）
	"finale": "skill",     # 现在一切结束了（终末展剑大招）
	# 战争骑士·莉co
	"crackle": "missile",  # 噼啪三响（投射爆竹）
	"wave": "spell",       # 焰浪轰击（双掌施法）
	"bomb": "missile",     # 雷火弹／碎甲（投掷雷火弹）
	"kindle": "chant",     # 添柴加火（蓄势添火）
	"fireworks": "skill",  # 漫天烟火（终极大招）
	# 饥荒骑士·小镇做题家
	"landing": "thrust",   # 上岸剑法（近身直刺）
	"sea": "spell",        # 题海战术（读册施法）
	"bankrupt": "swing",   # 混招·破产一剑（挥击重剑）
	"sword_rain": "skill", # 绝招·百亿剑雨（三阶悟道御剑大招）
	# 瘟疫骑士·混子
	"bash": "thrust",      # 盾击（近身直送盾）
	"defy_cry": "skill",   # 影子·不服来打我（挑衅压盾）
	# 战争援军·灯芯
	"add_attack": "thrust",    # 普攻：火尖刺击（S06）
	# 混子小弟 A／B／C（按三套图集重点出手帧对上）
	"minion_brick": "swing",   # A·板砖：拍板砖（S07 冲步抡砖）
	"minion_sneeze": "spell",  # B·喷嚏：打喷嚏（S10 仰头憋气喷雾）
	"minion_cheer": "skill",   # C·喇叭：起哄（S09 抬喇叭向前喊）
}

## 敌人身上的元数据标记（XEnemy meta）
const META_LINE := "xhorsemen_art_line"
const META_PHASE := "xhorsemen_art_phase"
const META_FAMINE_PARTS := "xhorsemen_famine_parts"
const META_PLAGUE_SHIELD := "xhorsemen_plague_shield"

## 盾之真身相对混子精灵根节点（脚底）的逻辑偏移与缩放（面向右侧我方，居盾面外侧、不挡脸）
const SHIELD_OFFSET := Vector2(76.0, -70.0)
const SHIELD_SCALE := Vector2(0.28, 0.28)
## 骑士名牌相对默认脚底偏移（−27）的下移量：名牌落在脚底与地面影子正下方，不压脚和鞋
const NAMEPLATE_DROP := 34.0
## 混子三小弟名牌下移量与紧凑血条顶 y（画布坐标）：
## A(335)→B(470)→C(600) 竖排间最小净空 34px，C 下到行动条小圆顶 41px；
## drop=23 让名牌紧贴脚底之下（不压鞋），血条贴名牌下方 y=30（总占 32px），三只与行动条零互盖
const MINION_NAMEPLATE_DROP := 23.0
const MINION_HP_TOP := 30.0


## 骑士与小弟脚下自适应地面影子（按图集自动量出的身宽绘制，倒地时随 S17 末帧宽度变宽，不写死单套图集像素）
class GroundShadow extends Node2D:
	var rx := 48.0
	var ry := 12.0

	func set_radii(nx: float, ny: float) -> void:
		if not is_equal_approx(rx, nx) or not is_equal_approx(ry, ny):
			rx = nx
			ry = ny
			queue_redraw()

	func _draw() -> void:
		_ellipse(rx * 1.16, ry * 1.18, Color(0.0, 0.0, 0.0, 0.26))
		_ellipse(rx, ry, Color(0.0, 0.0, 0.0, 0.50))
		_ellipse(rx * 0.68, ry * 0.66, Color(0.0, 0.0, 0.0, 0.72))

	func _ellipse(a: float, b: float, col: Color) -> void:
		var pts := PackedVector2Array()
		const N := 28
		pts.resize(N)
		for i in range(N):
			var ang := TAU * float(i) / float(N)
			pts[i] = Vector2(cos(ang) * a, sin(ang) * b)
		draw_colored_polygon(pts, col)


## 做题家阶段身体层图名查询（目标图不存在时回退 FAMINE）
static func famine_battler_for_phase(phase: int) -> String:
	var candidate := str(FAMINE_STAGE_BATTLERS.get(phase, FAMINE))
	return candidate if battler_path(candidate) != "" else FAMINE


## 做题家阶段法宝层图名查询（一阶返回 ""，二阶返回短剑层，三阶返回三法宝层）
static func famine_treasures_for_phase(phase: int) -> String:
	var candidate := str(FAMINE_STAGE_TREASURES.get(phase, ""))
	if candidate == "":
		return ""
	return candidate if battler_path(candidate) != "" else ""


## 援军／小怪图名查询（"A"／"B"／"C"／"war"／"famine"）
static func minion_battler_for(mkey: String) -> String:
	var candidate := str(MINION_BATTLERS.get(mkey, ""))
	if candidate == "":
		return ""
	return candidate if battler_path(candidate) != "" else ""


## 哪条线对应哪张战斗图集（支持按阶段查询，做题家按 1／2／3 阶取对应身体层）
static func battler_name_for(line: String, phase := 1) -> String:
	match line:
		"death":
			return DEATH
		"war":
			return WAR
		"famine":
			return famine_battler_for_phase(phase)
		"plague":
			return PLAGUE
	return ""


## 开战前预载某条线的全部贴图（含做题家各阶身体+法宝层+塌团、莉co+灯芯、混子盾+三小弟；通过 XAppearance.kept_load 驻留缓存，换阶段零卡顿）
static func preload_paths(line: String) -> Array:
	var out := []
	if line == "famine":
		for phase in [1, 2, 3]:
			var bn := famine_battler_for_phase(phase)
			var p := battler_path(bn)
			if p != "" and not out.has(p):
				out.append(p)
			var tp := battler_path(famine_treasures_for_phase(phase))
			if tp != "" and not out.has(tp):
				out.append(tp)
		var dp := battler_path(FAMINE_DOUGH)
		if dp != "" and not out.has(dp):
			out.append(dp)
		return out
	var bn := battler_name_for(line)
	if bn != "":
		var p := battler_path(bn)
		if p != "":
			out.append(p)
	if line == "war":
		var wp := battler_path(WAR_WICK)
		if wp != "" and not out.has(wp):
			out.append(wp)
	if line == "plague":
		var sp := battler_path(PLAGUE_SHIELD)
		if sp != "":
			out.append(sp)
		for mkey in ["A", "B", "C"]:
			var mp := battler_path(minion_battler_for(mkey))
			if mp != "" and not out.has(mp):
				out.append(mp)
	return out


static func preload_line(line: String) -> void:
	if not ENABLED or (ReleaseEntry.is_release() and not XTianqi.RELEASE_OPEN):
		return
	for p in preload_paths(line):
		XAppearance.kept_load(str(p))


static func preload_all() -> void:
	for line in XTianqiHorsemen.LINES:
		preload_line(line)


## XTianqiHorsemen._knight_rec 调：换成 18 动作像素图集（去掉原版侧视图与色相偏移，关闭非 SV 缩放呼吸，藏小血条）
static func dress_knight(rec: Dictionary, line: String, phase := 1) -> void:
	if not ENABLED:
		return
	var bn := battler_name_for(line, phase)
	if bn == "" or XDB.img_path("sv_enemies", bn) == "":
		return
	rec.battlerName = bn
	rec.battlerHue = 0
	var meta: Dictionary = rec.get("meta", {}).duplicate()
	meta.erase("Sideview Battler")
	meta["No Breathing"] = true
	rec.meta = meta
	var note := str(rec.get("note", ""))
	if not note.to_lower().contains("<hide hp gauge>"):
		rec.note = (note + "\n<Hide HP Gauge>").strip_edges()


## XTianqiHorsemen._minion_rec／_add_rec 调：援军／小怪换成各自 128×128 18 动作像素图集（保留小血条显示，不加 Hide HP Gauge）
static func dress_minion(rec: Dictionary, mkey: String) -> void:
	if not ENABLED:
		return
	var bn := minion_battler_for(mkey)
	if bn == "" or XDB.img_path("sv_enemies", bn) == "":
		return
	rec.battlerName = bn
	rec.battlerHue = 0
	var meta: Dictionary = rec.get("meta", {}).duplicate()
	meta.erase("Sideview Battler")
	meta["No Breathing"] = true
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
	var phase := int(f.get("phase", 1)) if mode == "body" else 1
	var shield_on := line == "plague" and mode == "body" \
		and bool(f.get("shield_open", false)) and int(f.get("broken_turn", -1)) < 0
	var famine_parts := line == "famine" and mode == "body" and famine_treasures_for_phase(phase) != ""
	sync_enemy(kn, line, famine_parts, shield_on, phase)


static func sync_enemy(e, line: String, famine_parts: bool, plague_shield: bool, phase := 1) -> void:
	if e == null:
		return
	e.set_meta(META_LINE, line)
	e.set_meta(META_PHASE, phase)
	e.set_meta(META_FAMINE_PARTS, famine_parts)
	e.set_meta(META_PLAGUE_SHIELD, plague_shield)
	if ENABLED and line == "famine" and e is XEnemy and not (e as XEnemy).horseman.is_empty():
		var want := famine_battler_for_phase(phase)
		if want != "" and XDB.img_path("sv_enemies", want) != "":
			(e as XEnemy).horseman.rec.battlerName = want


## 按线（XTianqiHorsemen.LINES）取行走图名；关开关或缺图给 ""
static func walk_name(line: String) -> String:
	if not ENABLED or not WALK_NAMES.has(line):
		return ""
	var name: String = WALK_NAMES[line]
	return name if walk_path(name) != "" else ""


## XDB.img_path("characters", name) 问这里；不是这四张图返回 ""
static func walk_path(name: String) -> String:
	if not name.begins_with(WALK_PREFIX):
		return ""
	var p := WALK_DIR + name + ".png"
	return p if ResourceLoader.exists(p) else ""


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


## 是否是启用新 18 动作像素图集的四骑士成员（含四位骑士本体与混子三小弟；西游档／关闭开关／其余小怪均返回 false）
static func is_animated_battler(e) -> bool:
	if not ENABLED or not (e is XEnemy):
		return false
	var en := e as XEnemy
	if en.horseman.is_empty():
		return false
	return _art_name(en).begins_with(BATTLER_PREFIX)


## 是否是启用新 18 动作像素图集的骑士本体（不含小弟）
static func is_animated_knight(e) -> bool:
	return is_animated_battler(e) and bool((e as XEnemy).horseman.get("knight", false))


## 是否是启用新 18 动作像素图集的援军／小怪（灯芯、塌团、混子三小弟）
static func is_animated_minion(e) -> bool:
	return is_animated_battler(e) and not bool((e as XEnemy).horseman.get("knight", false))


## 头像刷新键（非新图成员返回 ""，做题家换阶段时随图名变）
static func face_key(e) -> String:
	return _art_name(e) if is_animated_battler(e) else ""


## 名牌下移量：骑士本体下移 34（乘 layout_mul 随勇者变大让开），混子三小弟下移 23；其余敌人与发行空壳恒返 0.0
static func nameplate_drop(e, layout_mul := 1.0) -> float:
	if not is_animated_battler(e):
		return 0.0
	return (NAMEPLATE_DROP if is_animated_knight(e) else MINION_NAMEPLATE_DROP) * layout_mul  # 勇者变大时影子也变大，名牌跟着让开（T997）


## 混子三小弟小血条在名牌画布内的紧凑顶 y（非小弟与发行空壳恒返 -1.0，走原 XSkinEnemyHp.bar_top）
static func minion_hp_top(e) -> float:
	if not is_animated_minion(e):
		return -1.0
	return MINION_HP_TOP


## 骑士与混子三小弟放招对应的 18 动作名；其余敌人或关闭开关返回 ""（走原敌人闪白）
static func action_motion(e, skill: Dictionary) -> String:
	if not is_animated_battler(e):
		return ""
	var kind := str(skill.get("tianqi_horseman", ""))
	if kind != "" and SKILL_MOTIONS.has(kind):
		return str(SKILL_MOTIONS[kind])
	if int(skill.get("id", 0)) == XBattleLogic.GUARD_SKILL:
		return "guard"
	if bool(skill.get("magical", false)):
		return "spell"
	return "swing"


## XBattleLogic.view_of：勇者的终末层数记进读数，身形跟着演出变（放完「现在一切结束了」才缩回去）
static func view_into(v: Dictionary, b) -> void:
	if b is XEnemy and str(b.get_meta(META_LINE, "")) == "death":
		var f := XTianqiHorsemen.fight(XTianqiHorsemen.active_logic())
		if not f.is_empty() and is_same(f.knight, b):
			v["finale"] = int(f.finale)


## 勇者身形倍数（T997）：终末每层 +finale_step%，封顶 finale_cap%（horsemen.json 的 layout.death）；只是画面
static func finale_scale(layers: int) -> float:
	var d: Dictionary = XTianqiHorsemen.data().get("layout", {}).get("death", {})
	return 1.0 + mini(layers * int(d.get("finale_step", 0)), int(d.get("finale_cap", 0))) / 100.0


## 身形往目标倍数慢慢长（一层约 0.4 秒），脚底不动
static func _sync_finale(sp, e: XEnemy) -> void:
	var now := {}
	if sp.view.has("finale"):
		now = sp.view
	else:
		view_into(now, e)
	if not now.has("finale"):
		return  # 战斗已收场：停在当时的大小
	var next: float = move_toward(sp.layout_mul, finale_scale(int(now.finale)), 0.002 * 60.0 * sp.get_process_delta_time())
	if next != sp.layout_mul:
		sp.rescale(next / sp.layout_mul)
		sp._apply_smooth()


static func _sync_treasures_frame(body: Sprite2D, layer: Sprite2D) -> void:
	layer.region_enabled = body.region_enabled
	layer.region_rect = body.region_rect
	layer.offset = body.offset
	layer.flip_h = body.flip_h


## XBattlerSprite._show_frame 末尾调用：确保物理帧切格瞬间法宝层同帧对齐、零错帧
static func sync_frame(sp) -> void:
	if sp == null or not (sp.sprite is Sprite2D):
		return
	var body := sp.sprite as Sprite2D
	var layer := body.get_node_or_null("horsemen_famine_treasures") as Sprite2D
	if layer != null and layer.visible:
		_sync_treasures_frame(body, layer)


## XBattlerSprite._process（敌人分支）：像素最近邻锁、做题家一二三阶身体＋法宝层原子切换、混子盾之真身特效、地面影子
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
	var is_knight := bool(e.horseman.get("knight", false))
	if name.begins_with(BATTLER_PREFIX):
		if is_knight and line == "death":
			_sync_finale(sp, e)
		if not body.has_meta("xhorsemen_art"):
			body.set_meta("xhorsemen_art", true)
			body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if body.material is ShaderMaterial:
				(body.material as ShaderMaterial).set_shader_parameter("hue", 0.0)
				(body.material as ShaderMaterial).set_shader_parameter("crisp", false)
			if is_knight and (line == "famine" or name.begins_with(FAMINE)):
				var layer := Sprite2D.new()
				layer.name = "horsemen_famine_treasures"
				layer.centered = body.centered
				layer.region_enabled = true
				layer.show_behind_parent = true  # 身体层盖在法宝层上，逐像素复现二阶／三阶合成图集
				layer.use_parent_material = true
				layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				layer.visible = false
				body.add_child(layer)
		if is_knight and (line == "famine" or name.begins_with(FAMINE)):
			# 阶段切换时身体层与法宝层在同一帧原子替换，不闪、不错帧
			var phase := int(e.get_meta(META_PHASE, 1))
			var want_bn := famine_battler_for_phase(phase)
			var wp := XDB.img_path("sv_enemies", want_bn)
			if wp != "":
				var wtex := XAppearance.kept_load(wp) as Texture2D
				if wtex != null and body.texture != wtex:
					e.horseman.rec.battlerName = want_bn
					sp.look = XAppearance.for_battler(e)
					body.texture = wtex
					sp._apply()
					if sp.cursor != null:
						sp.cursor.position = Vector2(sp.body_center_x(), sp._cursor_y())
			var show_parts := bool(e.get_meta(META_FAMINE_PARTS, false))
			var want_tp := famine_treasures_for_phase(phase) if show_parts else ""
			var layer := body.get_node_or_null("horsemen_famine_treasures") as Sprite2D
			if layer != null:
				if want_tp != "":
					var tp := XDB.img_path("sv_enemies", want_tp)
					var ttex := XAppearance.kept_load(tp) as Texture2D if tp != "" else null
					if ttex != null:
						if layer.texture != ttex:
							layer.texture = ttex
						_sync_treasures_frame(body, layer)
						layer.visible = true
					else:
						layer.visible = false
				else:
					layer.visible = false
		_sync_ground_shadow(sp, alive)
	if line == "plague" and bool(e.horseman.get("knight", false)):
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
				sh.position = SHIELD_OFFSET + Vector2(0.0, sin(t * 2.0) * 2.5)
				sh.modulate = Color(1.0, 1.0, 1.0, 0.80 + 0.10 * sin(t * 2.4))


static func _sync_ground_shadow(sp, alive: bool) -> void:
	var gsh := sp.get_node_or_null("horsemen_ground_shadow") as GroundShadow
	if gsh == null:
		gsh = GroundShadow.new()
		gsh.name = "horsemen_ground_shadow"
		sp.add_child(gsh)
		sp.move_child(gsh, 0)
	if sp.shadow != null:
		sp.shadow.visible = false
	var look: XAppearance = sp.look
	var sc := maxf(float(sp.body_scale), 0.001)
	var stand_w := look.visible_size.x if (look != null and look.visible_size.x > 0.0) else 100.0
	var is_down := (not alive) or str(sp.motion) == "dead"
	var dead_w := look.dead_size.x if (look != null and look.dead_size.x > 0.0) else (stand_w * 1.5)
	var is_knight := is_animated_knight(sp.battler)
	var min_stand := 36.0 if is_knight else 22.0
	var min_dead := 54.0 if is_knight else 34.0
	var rx := (clampf(maxf(dead_w * 0.48, stand_w * 0.66), min_dead, 108.0) if is_down else clampf(stand_w * 0.48, min_stand, 90.0)) * sc
	var ry := rx * (0.22 if is_down else 0.25)
	var cx: float = look.dead_cx_off * sc if is_down and look != null else sp.body_center_x()
	var body_a := (sp.sprite as Sprite2D).modulate.a if sp.sprite is Sprite2D else 1.0
	gsh.position = Vector2(cx, 1.0)
	gsh.set_radii(rx, ry)
	gsh.modulate.a = body_a
	gsh.visible = body_a > 0.02


static func _hide_extras(sp, body: Sprite2D) -> void:
	var gsh := sp.get_node_or_null("horsemen_ground_shadow") as Node2D
	if gsh != null:
		gsh.visible = false
	var layer := body.get_node_or_null("horsemen_famine_treasures") as Sprite2D
	if layer != null:
		layer.visible = false
	var sh := sp.get_node_or_null("horsemen_plague_shield") as Sprite2D
	if sh != null:
		sh.visible = false
