class_name XTianqiWeakBadges
extends Node2D
## 【cc·T230·未经审查】天启篇弱者专属词条的战斗角标（设计稿 v0.3.1 第二节第 4 条「在对应角色或敌人身上有一个文字角标」；
## Kyo 11-19：角标只写状态不写词条名，如「蓄雷 2/3」「球×2」「受邀」）。只读 XTianqiWeakAffix.badges，不改结算。
## 画在战斗者头顶（加在 BattleScene.fx 层，坐标同 field）；专属模块没开、不在天启篇档时不建。文字交小A 审。
## T926（小A）：
## - 敌人角标按站位原点（s.home）统一避让其他敌人的名牌、血条、脸与已摆角标，放不下时往自身名牌侧／身旁挪或收窄（最低 14px）；
## - 前踏、受击抖动、镜头推拉只平移跟随，不重排；敌人与我方角色布局分开缓存；只有角标增减、死亡、换位、窗口变化才重排；
## - 点中敌人角标（鼠标／触屏）优先选中其所属敌人（见 enemy_at_point）；不加常驻动画。
## 回退：AVOID_ENEMY_OVERLAP＝false 回到直绘头顶。

const POLL := 0.1
const FONT_SIZE := 18
const MIN_FONT_SIZE := 14
const GAP := 4.0
const HARD_PAD := 2.0
const MAX_OWNER_DIST := 40.0

## T926 可回退开关：false 回到原直绘头顶（不做敌人名牌／血条／脸避让与收窄）
static var AVOID_ENEMY_OVERLAP := true

## 静态缓存：敌人贴图可见像素边界、字宽、行高（减少重复测量开销）
static var _tex_bounds := {}
static var _str_w_cache := {}
static var _font_h_cache := {}

var logic
## Callable：返回 {战斗者: XBattlerSprite}
var sprites_source: Callable
## Callable：返回指令环、选择窗的矩形（同本层坐标）；角标压到就往右让（T855：正在行动的人头顶角标原来压住「攻击」）
var blockers: Callable
## 当前显示：{战斗者: "文字"}（测试读它）
var shown := {}
## 当前拆分后的角标条目：{战斗者: ["词条1", ...]}
var _items := {}
## 合并后的当前布局缓存（测试可读；敌人项的 rect 为站位原点基准框，实际绘制／命中请读 badge_rect）
var placed := {}
## 敌人与我方角色分开缓存（P3-2：我方走动与指令环变化不触发敌人重排）
var _enemy_placed := {}
var _actor_placed := {}
var _enemy_sig := ""
var _actor_sig := ""
## 兼容旧读写：总重排次数＝敌人重排＋角色重排；分别可查 enemy_layout_rebuilds / actor_layout_rebuilds
var layout_rebuilds := 0
var enemy_layout_rebuilds := 0
var actor_layout_rebuilds := 0
## 最近一次敌人重排的确定性工作量计数（P3-4：供专项按次数把关，不依赖墙钟）
var last_enemy_evals := 0
var last_enemy_variants := 0
## 上一次绘制时各带角标敌人的位移（s.position - anchor_home），用于前踏／抖动时只重绘不重排
var _last_enemy_offsets := {}
var _t := 0.0


static func make(battle_logic, sprites_fn: Callable) -> XTianqiWeakBadges:
	if battle_logic == null or not XTianqiWeakAffix.on(battle_logic.state):
		return null
	var n := XTianqiWeakBadges.new()
	n.logic = battle_logic
	n.sprites_source = sprites_fn
	# P3-3：fx 树序在 field 精灵之后、ui 窗口之前；z_index＝0 确保角标画在精灵之上，且画在指令环／技能列表／弹窗之下
	n.z_index = 0
	return n


## 敌人布局基准站位：有 home 用 home，否则回退当前 position（P2-2）
static func enemy_anchor_pos(s: XBattlerSprite) -> Vector2:
	if s == null:
		return Vector2.ZERO
	return s.home if s.home != Vector2.ZERO else s.position


## 把屏幕／UI 矩形换算到本层（field／fx）坐标：先减原点再除以缩放（P3-1）
static func screen_rect_to_field(r: Rect2, origin: Vector2, cam_scale := Vector2.ONE) -> Rect2:
	if not r.has_area():
		return Rect2()
	var sx := cam_scale.x if absf(cam_scale.x) > 0.0001 else 1.0
	var sy := cam_scale.y if absf(cam_scale.y) > 0.0001 else 1.0
	return Rect2(
		Vector2((r.position.x - origin.x) / sx, (r.position.y - origin.y) / sy),
		Vector2(r.size.x / sx, r.size.y / sy),
	)


## 战斗者当前实际绘制的角标矩形（field／fx 坐标；敌人含前踏／受击的实时平移）
func badge_rect(b) -> Rect2:
	if _enemy_placed.has(b):
		var sprites: Dictionary = sprites_source.call() if sprites_source.is_valid() else {}
		return _enemy_draw_rect(b, _enemy_placed[b], sprites)
	var item = _actor_placed.get(b)
	return item.rect if item is Dictionary and item.has("rect") else Rect2()


## 场景坐标 pos（同 BattleScene._gui_input 的 event.position，支持鼠标与触屏及镜头缩放）
## 若命中某只敌人的角标且该敌人在可选池 pool 内、且该点未被战斗窗口／弹窗盖住，返回该敌人，否则返回 null（T926 P2-1／P3-3）
func enemy_at_point(pos: Vector2, pool: Array) -> XEnemy:
	if _enemy_placed.is_empty() or pool.is_empty() or not sprites_source.is_valid():
		return null
	if _point_covered_by_window(pos):
		return null
	var local_p := _screen_to_local(pos)
	var sprites: Dictionary = sprites_source.call()
	for e in _enemy_placed:
		if not (e is XEnemy) or not pool.has(e):
			continue
		var r := _enemy_draw_rect(e, _enemy_placed[e], sprites)
		if r.has_area() and r.has_point(local_p):
			return e
	return null


## P3-3：检查场景坐标 pos 是否落在任意当前可见的战斗窗口／指令环／技能列表／弹窗内；
## 仅点击／悬停时按需只读判定，不进签名、不触发重排。
func _point_covered_by_window(pos: Vector2) -> bool:
	var sc := _battle_scene()
	var gpos := (sc.get_global_transform() * pos) if sc != null and is_instance_valid(sc) else pos
	if sc != null and is_instance_valid(sc):
		if sc.cmd_win != null and is_instance_valid(sc.cmd_win) and sc.cmd_win.is_visible_in_tree():
			if sc.cmd_win is XSkinBattleRing:
				var ring := sc.cmd_win as XSkinBattleRing
				var rlocal := ring.get_global_transform().affine_inverse() * gpos
				for ir: Rect2 in ring.item_rects():
					if ir.has_point(rlocal):
						return true
			elif sc.cmd_win.get_global_rect().has_point(gpos):
				return true
		for w in [sc.list_win, sc.help_card, sc.mimic_win, sc.yun_win, sc.transfer_win, sc.cmd_reason_tag, sc.book_page, sc.status_panel, sc.alien_detail]:
			if w != null and is_instance_valid(w) and w.is_visible_in_tree() and (w as Control).get_global_rect().has_point(gpos):
				return true
		if sc.message != null and is_instance_valid(sc.message) and sc.message.is_visible_in_tree() and sc.message.is_busy():
			if sc.message.get_global_rect().has_point(gpos):
				return true
	if blockers.is_valid():
		var org: Vector2 = sc._origin if sc != null and is_instance_valid(sc) else Vector2.ZERO
		var box_p := pos - org
		for r in blockers.call():
			if r is Rect2 and r.has_area() and (r as Rect2).has_point(box_p):
				return true
	return false


func _screen_to_local(pos: Vector2) -> Vector2:
	var p := get_parent()
	if p is Node2D:
		return (p as Node2D).get_transform().affine_inverse() * pos
	return pos


func _enemy_offset(e, item: Dictionary, sprites: Dictionary) -> Vector2:
	var s = sprites.get(e)
	if s == null or not is_instance_valid(s):
		return Vector2.ZERO
	var anchor: Vector2 = item.get("anchor_home", s.position)
	return s.position - anchor


func _enemy_draw_rect(e, item: Dictionary, sprites: Dictionary) -> Rect2:
	var base_r: Rect2 = item.rect
	var off := _enemy_offset(e, item, sprites)
	return Rect2(base_r.position + off, base_r.size)


func poll() -> void:
	var now := {}
	var items := {}
	if logic != null:
		for b in logic.actors + logic.enemies:
			if b == null or b.is_dead():
				continue
			if b is XEnemy and (b as XEnemy).hidden:
				continue
			var list: Array = XTianqiWeakAffix.badges(logic, b)
			if not list.is_empty():
				now[b] = "  ".join(list)
				items[b] = list
	var text_changed := (now != shown)
	if text_changed:
		shown = now
		_items = items
	_sync_layout(text_changed)


func refresh_layout() -> void:
	poll()


func _process(delta: float) -> void:
	# 敌人前踏／受击抖动时仅平移重绘，不触发重排（P2-2）
	if not _enemy_placed.is_empty() and sprites_source.is_valid():
		var sprites: Dictionary = sprites_source.call()
		var moved := false
		for e in _enemy_placed:
			var off := _enemy_offset(e, _enemy_placed[e], sprites)
			var prev = _last_enemy_offsets.get(e)
			if not (prev is Vector2) or not off.is_equal_approx(prev):
				_last_enemy_offsets[e] = off
				moved = true
		if moved:
			queue_redraw()
	_t += delta
	if _t < POLL:
		return
	_t = 0.0
	poll()


func _sync_layout(force_redraw := false) -> void:
	if shown.is_empty():
		var had := not placed.is_empty() or _enemy_sig != "" or _actor_sig != ""
		_enemy_placed.clear()
		_actor_placed.clear()
		placed.clear()
		_enemy_sig = ""
		_actor_sig = ""
		_last_enemy_offsets.clear()
		if had or force_redraw:
			queue_redraw()
		return
	if not sprites_source.is_valid():
		if not placed.is_empty():
			_enemy_placed.clear()
			_actor_placed.clear()
			placed.clear()
			_enemy_sig = ""
			_actor_sig = ""
			_last_enemy_offsets.clear()
			queue_redraw()
		return
	var sprites: Dictionary = sprites_source.call()
	var changed := false

	# 1. 我方角色侧独立签名与重排（不牵连敌人布局）
	var win_rects: Array = blockers.call() if blockers.is_valid() else []
	var asig := _compute_actor_sig(sprites, win_rects)
	if asig != _actor_sig:
		_actor_sig = asig
		_rebuild_actor_layout(sprites, win_rects)
		if asig != "":
			actor_layout_rebuilds += 1
		changed = true

	# 2. 敌人侧独立签名与重排（按站位原点 home、不受我方走动与镜头推拉影响）
	var ui_obs := _ui_obstacles()
	var bounds := _play_bounds()
	var esig := _compute_enemy_sig(sprites, bounds, ui_obs)
	if esig != _enemy_sig:
		_enemy_sig = esig
		_rebuild_enemy_layout(sprites, bounds, ui_obs)
		if esig != "":
			enemy_layout_rebuilds += 1
		_last_enemy_offsets.clear()
		for e in _enemy_placed:
			_last_enemy_offsets[e] = _enemy_offset(e, _enemy_placed[e], sprites)
		changed = true

	if changed:
		layout_rebuilds = enemy_layout_rebuilds + actor_layout_rebuilds
		placed.clear()
		for a in _actor_placed:
			placed[a] = _actor_placed[a]
		for e in _enemy_placed:
			placed[e] = _enemy_placed[e]
		queue_redraw()
	elif force_redraw:
		queue_redraw()


func _battle_scene() -> XBattleScene:
	var p := get_parent()
	if p == null:
		return null
	var gp := p.get_parent()
	return gp as XBattleScene if gp is XBattleScene else null


## 静态布局用的基准原点与缩放：
## 在 XBattleScene 内使用场景基准 _origin 与 1:1 缩放（镜头推拉时 fx 整体跟着缩放平移，不触发重排）；
## 挂在独立缩放容器下时按父节点 position 与 scale 换算（P3-1）。
func _layout_origin_and_scale() -> Array:
	var sc := _battle_scene()
	if sc != null and is_instance_valid(sc):
		return [sc._origin, Vector2.ONE]
	var p := get_parent()
	if p is Node2D:
		return [(p as Node2D).position, (p as Node2D).scale]
	return [Vector2.ZERO, Vector2.ONE]


func _play_bounds() -> Rect2:
	if is_inside_tree():
		var safe := XSkin4A.safe_rect(self)
		var os := _layout_origin_and_scale()
		var mapped := screen_rect_to_field(safe, os[0], os[1])
		var left := mapped.position.x
		var right := mapped.end.x
		var top := maxf(10.0, mapped.position.y)
		var btm := minf(XBattleScene.BOX.y - 10.0, mapped.end.y)
		if right > left + 100.0 and btm > top + 100.0:
			return Rect2(left, top, right - left, btm - top)
	return Rect2(12.0, 10.0, XBattleScene.BOX.x - 24.0, XBattleScene.BOX.y - 20.0)


func _ui_obstacles() -> Array:
	var out: Array = []
	var os := _layout_origin_and_scale()
	var org: Vector2 = os[0]
	var sc_scale: Vector2 = os[1]
	if XUiSkin.on():
		out.append(XSkinOTBBar.occupied_rect())
	else:
		out.append(Rect2(XBattleScene.OTB_POS, Vector2(820.0, 102.0)))
	var sc := _battle_scene()
	if sc != null and is_instance_valid(sc):
		var bz := sc.boss_info_rect()
		if bz.has_area():
			out.append(screen_rect_to_field(bz, org, sc_scale))
		var top_left := Rect2()
		for btn in [sc.auto_btn, sc.speed_btn]:
			if btn != null and is_instance_valid(btn) and btn.is_visible_in_tree():
				var gr := Rect2(btn.global_position, btn.size)
				top_left = gr if not top_left.has_area() else top_left.merge(gr)
		if top_left.has_area():
			out.append(screen_rect_to_field(top_left, org, sc_scale).grow(4.0))
	return out


func _compute_actor_sig(sprites: Dictionary, win_rects: Array) -> String:
	if logic == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	for a in logic.actors:
		if not shown.has(a):
			continue
		var s = sprites.get(a)
		if s == null or not is_instance_valid(s) or not s.visible:
			parts.append("A%d:H" % a.get_instance_id())
		else:
			parts.append("A%d:%d,%d,%d|%s" % [a.get_instance_id(), roundi(s.position.x), roundi(s.position.y), roundi(s.height()), str(shown[a])])
	if parts.is_empty():
		return ""
	for r in win_rects:
		if r is Rect2 and r.has_area():
			parts.append("W:%d,%d,%d,%d" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)])
	return ";".join(parts)


func _compute_enemy_sig(sprites: Dictionary, bounds: Rect2, ui_obs: Array) -> String:
	if logic == null:
		return ""
	var has_enemy_badge := false
	for e in logic.enemies:
		if e != null and not e.is_dead() and not e.hidden and shown.has(e):
			has_enemy_badge = true
			break
	if not has_enemy_badge:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	parts.append("%d|%d|%d|%d|%d|%d" % [
		1 if AVOID_ENEMY_OVERLAP else 0,
		1 if XUiSkin.on() else 0,
		1 if XSkin2C.names_on() else 0,
		1 if XSkinEnemyHp.on() else 0,
		int(XSkinEnemyHp.STYLE),
		XFontScale.percent("global"),
	])
	parts.append("B:%d,%d,%d,%d" % [roundi(bounds.position.x), roundi(bounds.position.y), roundi(bounds.size.x), roundi(bounds.size.y)])
	for e in logic.enemies:
		if e == null or e.is_dead() or e.hidden:
			continue
		var s = sprites.get(e)
		if s == null or not is_instance_valid(s) or not s.visible:
			continue
		var anchor := enemy_anchor_pos(s)
		var icon_on := 1 if (XEnemyStateIcon.SHOW and not XEnemyStateIcon.group(e).is_empty()) else 0
		var hp_on := 1 if XBossHpBar.small_gauge_visible(e) else 0
		parts.append("E%d:%d,%d,%d,%d,%d,%d,%s|%s" % [
			e.get_instance_id(),
			roundi(anchor.x), roundi(anchor.y),
			roundi(s.width()), roundi(s.height()),
			hp_on, icon_on,
			e.display_name(),
			str(shown.get(e, "")),
		])
	for r in ui_obs:
		if r is Rect2 and r.has_area():
			parts.append("U:%d,%d,%d,%d" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)])
	return ";".join(parts)


func _rebuild_actor_layout(sprites: Dictionary, win_rects: Array) -> void:
	_actor_placed.clear()
	var font := XUI.font()
	if font == null or logic == null:
		return
	for a in logic.actors:
		if not shown.has(a):
			continue
		var s = sprites.get(a)
		if s == null or not is_instance_valid(s) or not s.visible:
			continue
		var text: String = shown[a]
		var w := _measure_width(font, text, FONT_SIZE)
		var p: Vector2 = s.position + Vector2(-w / 2.0, -s.height() - 10.0)
		var box := Rect2(p + Vector2(-6.0, -FONT_SIZE), Vector2(w + 12.0, FONT_SIZE + 8.0))
		if not win_rects.is_empty():
			var dx := clear_shift(box, win_rects)
			p.x += dx
			box.position.x += dx
		_actor_placed[a] = {
			"rect": box,
			"lines": [text],
			"font_size": FONT_SIZE,
			"line_h": float(FONT_SIZE + 8),
			"pad_x": 6.0,
			"pad_y": 4.0,
			"anchor": "actor_top",
			"enemy": false,
			"base_p": p,
		}


func _rebuild_enemy_layout(sprites: Dictionary, bounds: Rect2, ui_obs: Array) -> void:
	_enemy_placed.clear()
	last_enemy_evals = 0
	last_enemy_variants = 0
	var font := XUI.font()
	if font == null or logic == null:
		return
	var sc := _battle_scene()
	var boss_hp_ref = sc.boss_hp if sc != null and is_instance_valid(sc) else null
	var enemies_info: Dictionary = {}
	var badged_enemies: Array = []
	for idx in range(logic.enemies.size()):
		var e = logic.enemies[idx]
		if e == null or e.is_dead() or e.hidden:
			continue
		var s = sprites.get(e)
		if s == null or not is_instance_valid(s) or not s.visible:
			continue
		var anchor := enemy_anchor_pos(s)
		var vis := sprite_visual_rect(s, anchor)
		var name_r := enemy_name_rect(e, s, font, anchor)
		var hp_r := enemy_hp_rect(e, s, boss_hp_ref, anchor)
		var feet_r := name_r.merge(hp_r) if hp_r.has_area() else name_r
		var face_r := enemy_face_rect(s, vis)
		enemies_info[e] = {
			"enemy": e,
			"index": idx,
			"sprite": s,
			"pos": anchor,
			"head_y": anchor.y - s.height(),
			"vis": vis,
			"face": face_r,
			"face_g": face_r.grow(1.0) if face_r.has_area() else Rect2(),
			"name_r": name_r,
			"name_g": name_r.grow(HARD_PAD) if name_r.has_area() else Rect2(),
			"hp_r": hp_r,
			"hp_g": hp_r.grow(HARD_PAD) if hp_r.has_area() else Rect2(),
			"feet_r": feet_r,
			"own_union": vis.merge(feet_r),
		}
		if shown.has(e):
			badged_enemies.append(e)
	if badged_enemies.is_empty():
		return
	if not AVOID_ENEMY_OVERLAP:
		for e in badged_enemies:
			var info: Dictionary = enemies_info[e]
			var s = info.sprite
			var anchor: Vector2 = info.pos
			var text: String = shown[e]
			var w := _measure_width(font, text, FONT_SIZE)
			var p: Vector2 = anchor + Vector2(-w / 2.0, -s.height() - 10.0)
			var box := Rect2(p + Vector2(-6.0, -FONT_SIZE), Vector2(w + 12.0, FONT_SIZE + 8.0))
			_enemy_placed[e] = {
				"rect": box,
				"anchor_home": anchor,
				"lines": [text],
				"font_size": FONT_SIZE,
				"line_h": float(FONT_SIZE + 8),
				"pad_x": 6.0,
				"pad_y": 4.0,
				"anchor": "legacy_top",
				"enemy": true,
				"base_p": p,
			}
		return
	# 前排优先（靠下、靠近中间的先挑位，再按索引确定性兜底）
	badged_enemies.sort_custom(func(a, b):
		var ia: Dictionary = enemies_info[a]
		var ib: Dictionary = enemies_info[b]
		if not is_equal_approx(ia.pos.y, ib.pos.y):
			return ia.pos.y > ib.pos.y
		var da := absf(ia.pos.x - 330.0)
		var db := absf(ib.pos.x - 330.0)
		if not is_equal_approx(da, db):
			return da < db
		return int(ia.index) < int(ib.index))
	var hard_ui_grown: Array = []
	for r in ui_obs:
		if r is Rect2 and r.has_area():
			hard_ui_grown.append((r as Rect2).grow(1.0))
	var placed_grown: Array = []
	var metrics := {"evals": 0, "variants": 0}
	for e in badged_enemies:
		var items: Array = _items.get(e, [str(shown[e])])
		var info: Dictionary = enemies_info[e]
		var res := _place_enemy_badge(info, enemies_info, items, font, bounds, hard_ui_grown, placed_grown, metrics)
		res["anchor_home"] = info.pos
		_enemy_placed[e] = res
		placed_grown.append((res.rect as Rect2).grow(HARD_PAD))
	last_enemy_evals = int(metrics.evals)
	last_enemy_variants = int(metrics.variants)


func _draw() -> void:
	if _actor_placed.is_empty() and _enemy_placed.is_empty():
		return
	var font := XUI.font()
	if font == null:
		return
	for a in _actor_placed:
		var item: Dictionary = _actor_placed[a]
		var rect: Rect2 = item.rect
		var p: Vector2 = item.base_p
		var text: String = str(item.lines[0])
		draw_rect(rect, Color(0, 0, 0, 0.55))
		draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(item.font_size), Color(1.0, 0.86, 0.45))
	if _enemy_placed.is_empty():
		return
	var sprites: Dictionary = sprites_source.call() if sprites_source.is_valid() else {}
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.025, 0.035, 0.76)
	sb.border_color = Color(0.88, 0.74, 0.36, 0.48)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.anti_aliasing = true
	for e in _enemy_placed:
		var item: Dictionary = _enemy_placed[e]
		var off := _enemy_offset(e, item, sprites)
		var rect := Rect2((item.rect as Rect2).position + off, (item.rect as Rect2).size)
		if item.get("anchor", "") == "legacy_top":
			var p: Vector2 = item.base_p + off
			var text: String = str(item.lines[0])
			draw_rect(rect, Color(0, 0, 0, 0.55))
			draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(item.font_size), Color(1.0, 0.86, 0.45))
			continue
		draw_style_box(sb, rect)
		var fs: int = int(item.font_size)
		var line_h: float = float(item.line_h)
		var pad_y: float = float(item.pad_y)
		var ascent := font.get_ascent(fs)
		var fh := _measure_height(font, fs)
		var lines: Array = item.lines
		for i in range(lines.size()):
			var line := str(lines[i])
			var lw := _measure_width(font, line, fs)
			var tx := roundf(rect.position.x + (rect.size.x - lw) * 0.5)
			var ty := roundf(rect.position.y + pad_y + float(i) * line_h + ascent + (line_h - fh) * 0.5)
			draw_string_outline(font, Vector2(tx, ty), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.85))
			draw_string(font, Vector2(tx, ty), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.86, 0.45))


# ---- 字体测量缓存 ----

static func _measure_width(font: Font, text: String, fs: int) -> float:
	var key := "%d|%s" % [fs, text]
	if _str_w_cache.has(key):
		return float(_str_w_cache[key])
	if _str_w_cache.size() > 512:
		_str_w_cache.clear()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_str_w_cache[key] = w
	return w


static func _measure_height(font: Font, fs: int) -> float:
	if _font_h_cache.has(fs):
		return float(_font_h_cache[fs])
	var h := font.get_height(fs)
	_font_h_cache[fs] = h
	return h


# ---- 几何测量（静态纯函数，方便专项测试核对） ----

## 精灵可见像素框（field 坐标，忽略呼吸缩放抖动；at_pos 缺省时取 s.position）
static func sprite_visual_rect(s: XBattlerSprite, at_pos := Vector2.INF) -> Rect2:
	if s == null:
		return Rect2()
	var pos := s.position if at_pos == Vector2.INF else at_pos
	var fallback := Rect2(pos - Vector2(s.width() / 2.0, s.height()), Vector2(s.width(), s.height()))
	if not (s.sprite is Sprite2D):
		return fallback
	var body := s.sprite as Sprite2D
	var tex := body.texture
	if tex == null:
		return fallback
	var reg := body.region_rect if body.region_enabled and body.region_rect.has_area() else Rect2(Vector2.ZERO, tex.get_size())
	if reg.size.x <= 0.0 or reg.size.y <= 0.0:
		return fallback
	var rel := _texture_visible_bounds(tex, reg)
	if not rel.has_area():
		return fallback
	var x0 := rel.position.x
	var x1 := rel.end.x
	if body.flip_h:
		var nx0 := reg.size.x - x1
		var nx1 := reg.size.x - x0
		x0 = nx0
		x1 = nx1
	var sc := maxf(s.body_scale, 0.0001)
	var origin_local := Vector2(-reg.size.x * 0.5, -reg.size.y)
	var p0 := pos + (origin_local + Vector2(x0, rel.position.y)) * sc
	var sz := Vector2(x1 - x0, rel.size.y) * sc
	return Rect2(p0, sz)


static func _texture_visible_bounds(tex: Texture2D, reg: Rect2) -> Rect2:
	var key := "%s#%d,%d,%d,%d" % [
		tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id()),
		roundi(reg.position.x), roundi(reg.position.y), roundi(reg.size.x), roundi(reg.size.y),
	]
	if _tex_bounds.has(key):
		return _tex_bounds[key]
	var out := Rect2(Vector2.ZERO, reg.size)
	var img := tex.get_image()
	if img != null:
		if img.is_compressed():
			img.decompress()
		var area := Rect2i(reg).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		if area.size.x > 0 and area.size.y > 0:
			var step := maxi(1, mini(area.size.x, area.size.y) / 64)
			var min_x := area.end.x
			var min_y := area.end.y
			var max_x := area.position.x - 1
			var max_y := area.position.y - 1
			var y := area.position.y
			while y < area.end.y:
				var x := area.position.x
				while x < area.end.x:
					if img.get_pixel(x, y).a8 >= 12:
						if x < min_x: min_x = x
						if y < min_y: min_y = y
						if x > max_x: max_x = x
						if y > max_y: max_y = y
					x += step
				y += step
			if max_x >= min_x and max_y >= min_y:
				out = Rect2(
					float(min_x - area.position.x),
					float(min_y - area.position.y),
					float(mini(area.end.x, max_x + step) - min_x),
					float(mini(area.end.y, max_y + step) - min_y),
				)
	_tex_bounds[key] = out
	return out


## 敌人脸／头部矩形（可见身体框上半身核心区）
static func enemy_face_rect(s: XBattlerSprite, vis := Rect2()) -> Rect2:
	var v := vis if vis.has_area() else sprite_visual_rect(s)
	if not v.has_area():
		return Rect2()
	var fw := clampf(v.size.x * 0.72, minf(24.0, v.size.x), v.size.x)
	var fh := clampf(v.size.y * 0.56, minf(24.0, v.size.y), v.size.y)
	return Rect2(v.position.x + (v.size.x - fw) * 0.5, v.position.y, fw, fh)


## 敌人名牌矩形（与 XBattleScene._paint_enemy、XSkin2C.enemy_name、XSkin4A.draw_text_backing、XEnemyStateIcon 同步）
static func enemy_name_rect(e: XEnemy, s: XBattlerSprite, font: Font, at_pos := Vector2.INF) -> Rect2:
	if e == null or s == null or font == null:
		return Rect2()
	var pos := s.position if at_pos == Vector2.INF else at_pos
	var ox := pos.x - 320.0
	var oy := pos.y - 27.0
	var nm := e.display_name()
	var fs := XFontScale.size(XEnemyStateIcon.NAME_SIZE)
	var nw := _measure_width(font, nm, fs)
	var r: Rect2
	if XSkin2C.names_on():
		var w := XSkin2C.ENEMY_NAME_LEAD + nw
		var x0 := 320.0 - w * 0.5
		if XSkin4A.text_on():
			var pad := roundf(18.0 * 0.55)
			var top := minf(26.0 - 18.0 * 0.98, 26.0 - float(fs) * 0.85)
			var btm := maxf(26.0 - 18.0 * 0.98 + roundf(18.0 * 1.35), 26.0 + float(fs) * 0.25)
			r = Rect2(ox + x0 - pad, oy + top, w + pad * 2.0, btm - top)
		else:
			r = Rect2(ox + x0 - 2.0, oy + 4.0, w + 4.0, 30.0)
	else:
		var x0 := 320.0 - nw * 0.5
		if XSkin4A.text_on():
			var pad := roundf(18.0 * 0.55)
			var top := minf(26.0 - 18.0 * 0.98, 26.0 - float(fs) * 0.85)
			var btm := maxf(26.0 - 18.0 * 0.98 + roundf(18.0 * 1.35), 26.0 + float(fs) * 0.25)
			r = Rect2(ox + x0 - pad, oy + top, nw + pad * 2.0, btm - top)
		else:
			r = Rect2(ox + x0 - 2.0, oy + 4.0, nw + 4.0, 30.0)
	if XEnemyStateIcon.SHOW and not XEnemyStateIcon.group(e).is_empty():
		var ic := XEnemyStateIcon.icon_center(XSkin2C.enemy_name_width(nw))
		r = r.merge(Rect2(ox + ic.x - 16.0, oy + ic.y - 16.0, 32.0, 32.0))
	return r


## 敌人血条矩形（与 XBattleScene._paint_enemy、XSkinEnemyHp 同步）
static func enemy_hp_rect(e: XEnemy, s: XBattlerSprite, boss_hp = null, at_pos := Vector2.INF) -> Rect2:
	if e == null or s == null or not XBossHpBar.small_gauge_visible(e):
		return Rect2()
	var pos := s.position if at_pos == Vector2.INF else at_pos
	var ox := pos.x - 320.0
	var oy := pos.y - 27.0
	if XSkinEnemyHp.on():
		var is_meter: bool = (boss_hp != null and is_instance_valid(boss_hp) and boss_hp.is_meter(e)) \
			or (boss_hp == null and XBossHpBar.is_listed(int(e.enemy_id)))
		if is_meter:
			return Rect2()
		var w := XSkinEnemyHp.bar_width(s.width())
		var top_y := XSkinEnemyHp.bar_top(s.height())
		return Rect2(ox + roundf(320.0 - w * 0.5) - 2.0, oy + top_y - 2.0, w + 4.0, XSkinEnemyHp.H + 4.0)
	var w := maxf(XBattleScene.ENEMY_GAUGE_W, s.width())
	return Rect2(ox + 320.0 - w * 0.5, oy + 11.0, w, 36.0)


# ---- 排版变体与避让求解（预扩障碍＋快速剪枝，六敌重排 < 4ms） ----

static func _split_balanced(items: Array, font: Font, fs: int, max_lines: int) -> Array:
	var n := items.size()
	if n <= 1 or max_lines <= 1:
		return [" ".join(items)]
	if max_lines >= n:
		var out: Array = []
		for it in items:
			out.append(str(it))
		return out
	var best_lines: Array = []
	var best_w := INF
	for cut in range(1, n):
		var a := " ".join(items.slice(0, cut))
		var b := " ".join(items.slice(cut))
		var w := maxf(_measure_width(font, a, fs), _measure_width(font, b, fs))
		if w < best_w:
			best_w = w
			best_lines = [a, b]
	return best_lines


static func _make_variant(lines: Array, fs: int, pad_x: float, pad_y: float, style_cost: float, font: Font) -> Dictionary:
	var max_w := 0.0
	for line in lines:
		max_w = maxf(max_w, _measure_width(font, str(line), fs))
	var line_h := maxf(ceilf(float(fs) * 1.24), ceilf(_measure_height(font, fs)))
	var bw := ceilf(max_w) + pad_x * 2.0
	var bh := float(lines.size()) * line_h + pad_y * 2.0
	return {
		"lines": lines,
		"font_size": fs,
		"line_h": line_h,
		"pad_x": pad_x,
		"pad_y": pad_y,
		"size": Vector2(bw, bh),
		"style_cost": style_cost,
	}


static func _variant_specs(n: int) -> Array:
	var out: Array = [[0, FONT_SIZE, 6.0, 4.0, 0.0]]
	if n >= 2:
		out.append([1, FONT_SIZE, 5.0, 3.0, 3.0])
		out.append([2, 16, 5.0, 3.0, 8.0])
	out.append([1, 16, 5.0, 3.0, 10.0])
	out.append([1, 15, 4.0, 2.0, 14.0])
	if n >= 2:
		out.append([2, MIN_FONT_SIZE, 4.0, 2.0, 18.0])
	out.append([1, MIN_FONT_SIZE, 4.0, 2.0, 21.0])
	if n >= 3:
		out.append([3, MIN_FONT_SIZE, 4.0, 2.0, 26.0])
	return out


static func _build_variant_from_spec(spec: Array, items: Array, font: Font) -> Dictionary:
	var mode: int = int(spec[0])
	var fs: int = int(spec[1])
	var lines: Array
	if mode == 0:
		lines = ["  ".join(items)]
	elif mode == 1:
		lines = [" ".join(items)]
	elif mode == 2:
		lines = _split_balanced(items, font, fs, 2)
	else:
		lines = _split_balanced(items, font, fs, items.size())
	return _make_variant(lines, fs, float(spec[2]), float(spec[3]), float(spec[4]), font)


static func _rect_dist(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x))
	var dy := maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))
	if dx == 0.0:
		return dy
	if dy == 0.0:
		return dx
	return sqrt(dx * dx + dy * dy)


static func _overlap_area(a: Rect2, b: Rect2) -> float:
	if not a.intersects(b):
		return 0.0
	var x0 := maxf(a.position.x, b.position.x)
	var y0 := maxf(a.position.y, b.position.y)
	var x1 := minf(a.end.x, b.end.x)
	var y1 := minf(a.end.y, b.end.y)
	return maxf(0.0, x1 - x0) * maxf(0.0, y1 - y0)


static func _oob_area(r: Rect2, bounds: Rect2) -> float:
	if bounds.encloses(r):
		return 0.0
	var total := maxf(0.0, r.size.x) * maxf(0.0, r.size.y)
	if total <= 0.0:
		return 0.0
	return maxf(0.0, total - _overlap_area(r, bounds))


static func _add_cand(cands: Array, seen: Dictionary, p: Vector2, pref: float, anchor: String, bounds: Rect2, sz: Vector2, own_union: Rect2) -> void:
	var rx := int(roundf(p.x))
	var ry := int(roundf(p.y))
	var key := (rx + 10000) * 100000 + (ry + 10000)
	if not seen.has(key):
		seen[key] = true
		cands.append([Vector2(rx, ry), pref, anchor])
	var cx := clampf(float(rx), bounds.position.x, maxf(bounds.position.x, bounds.end.x - sz.x))
	var cy := clampf(float(ry), bounds.position.y, maxf(bounds.position.y, bounds.end.y - sz.y))
	var icx := int(roundf(cx))
	var icy := int(roundf(cy))
	if icx != rx or icy != ry:
		var cp := Vector2(icx, icy)
		if _rect_dist(Rect2(cp, sz), own_union) <= MAX_OWNER_DIST:
			var ckey := (icx + 10000) * 100000 + (icy + 10000)
			if not seen.has(ckey):
				seen[ckey] = true
				cands.append([cp, pref + 2.5, anchor + "_clamp"])


## 阶段 A：最常命中的核心锚点（头顶、血条下、名牌左右侧）
static func _core_candidates(info: Dictionary, sz: Vector2, bounds: Rect2, seen: Dictionary) -> Array:
	var cands: Array = []
	var pos: Vector2 = info.pos
	var vis: Rect2 = info.vis
	var name_r: Rect2 = info.name_r
	var feet_r: Rect2 = info.feet_r
	var own_union: Rect2 = info.own_union
	var head_y: float = float(info.head_y)
	var bw := sz.x
	var bh := sz.y
	var cx := pos.x

	var y_top_def := head_y - 10.0 - bh
	var y_top_vis := vis.position.y - 6.0 - bh
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, y_top_def), 0.0, "top", bounds, sz, own_union)
	if absf(y_top_vis - y_top_def) > 3.0:
		_add_cand(cands, seen, Vector2(cx - bw * 0.5, y_top_vis), 1.5, "top_vis", bounds, sz, own_union)
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, vis.position.y - 2.0 - bh), 3.0, "top_tight", bounds, sz, own_union)
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, feet_r.end.y + GAP), 7.0, "below_feet", bounds, sz, own_union)
	var y_name_mid := feet_r.get_center().y - bh * 0.5
	_add_cand(cands, seen, Vector2(feet_r.end.x + GAP, y_name_mid), 8.5, "right_name", bounds, sz, own_union)
	_add_cand(cands, seen, Vector2(feet_r.position.x - GAP - bw, y_name_mid), 9.0, "left_name", bounds, sz, own_union)
	_add_cand(cands, seen, Vector2(feet_r.end.x + GAP, name_r.position.y), 8.8, "right_name", bounds, sz, own_union)
	_add_cand(cands, seen, Vector2(feet_r.position.x - GAP - bw, name_r.position.y), 9.3, "left_name", bounds, sz, own_union)
	return cands


## 阶段 B：核心锚点放不下时的展开候选（偏移、精确贴障碍避让、身侧、脚前）
static func _extra_candidates(info: Dictionary, sz: Vector2, all_hard_grown: Array, bounds: Rect2, seen: Dictionary) -> Array:
	var cands: Array = []
	var pos: Vector2 = info.pos
	var vis: Rect2 = info.vis
	var name_r: Rect2 = info.name_r
	var feet_r: Rect2 = info.feet_r
	var own_union: Rect2 = info.own_union
	var head_y: float = float(info.head_y)
	var bw := sz.x
	var bh := sz.y
	var cx := pos.x

	var y_top_def := head_y - 10.0 - bh
	var y_top_vis := vis.position.y - 6.0 - bh
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, vis.position.y - 14.0 - bh), 3.5, "top_high", bounds, sz, own_union)

	var y_below := feet_r.end.y + GAP
	for dx in [-24.0, 24.0, -48.0, 48.0]:
		_add_cand(cands, seen, Vector2(cx - bw * 0.5 + dx, y_below), 10.0 + absf(dx) * 0.12, "below_feet_shift", bounds, sz, own_union)

	var y_name_btm := feet_r.end.y - bh
	_add_cand(cands, seen, Vector2(feet_r.end.x + GAP, y_name_btm), 9.0, "right_name", bounds, sz, own_union)
	_add_cand(cands, seen, Vector2(feet_r.position.x - GAP - bw, y_name_btm), 9.5, "left_name", bounds, sz, own_union)

	var max_dx := clampf(maxf(vis.size.x, feet_r.size.x) * 0.55 + bw * 0.25, 42.0, 96.0)
	var top_ys := [y_top_vis] if absf(y_top_vis - y_top_def) <= 4.0 else [y_top_vis, y_top_def]
	for yt in top_ys:
		for dx in [-24.0, 24.0, -48.0, 48.0, -72.0, 72.0]:
			if absf(dx) <= max_dx:
				_add_cand(cands, seen, Vector2(cx - bw * 0.5 + dx, yt), 12.0 + absf(dx) * 0.12, "top_shift", bounds, sz, own_union)
		var base_r := Rect2(Vector2(cx - bw * 0.5, yt), sz)
		for obs in all_hard_grown:
			var orr: Rect2 = obs
			if not base_r.intersects(orr):
				continue
			var lx: float = orr.position.x - (GAP - HARD_PAD) - bw
			var rx: float = orr.end.x + (GAP - HARD_PAD)
			if absf((lx + bw * 0.5) - cx) <= max_dx:
				_add_cand(cands, seen, Vector2(lx, yt), 12.5 + absf((lx + bw * 0.5) - cx) * 0.12, "top_clear_l", bounds, sz, own_union)
			if absf((rx + bw * 0.5) - cx) <= max_dx:
				_add_cand(cands, seen, Vector2(rx, yt), 12.5 + absf((rx + bw * 0.5) - cx) * 0.12, "top_clear_r", bounds, sz, own_union)
			var dy_below: float = orr.end.y + (GAP - HARD_PAD)
			if dy_below <= vis.position.y + 18.0:
				_add_cand(cands, seen, Vector2(cx - bw * 0.5, dy_below), 13.0, "top_clear_down", bounds, sz, own_union)

	var x_left := vis.position.x - GAP - bw
	var x_right := vis.end.x + GAP
	var side_ys := [
		[vis.position.y, 14.0],
		[vis.position.y + vis.size.y * 0.35, 16.5],
		[vis.end.y - bh - 4.0, 19.0],
	]
	for pair in side_ys:
		var sy: float = pair[0]
		var spref: float = pair[1]
		_add_cand(cands, seen, Vector2(x_right, sy), spref, "side_r", bounds, sz, own_union)
		_add_cand(cands, seen, Vector2(x_left, sy), spref + 0.5, "side_l", bounds, sz, own_union)
	for sx in [x_right, x_left]:
		var sr := Rect2(Vector2(sx, vis.position.y), sz)
		for obs in all_hard_grown:
			var orr: Rect2 = obs
			if not sr.intersects(orr):
				continue
			var uy: float = orr.position.y - (GAP - HARD_PAD) - bh
			var dy: float = orr.end.y + (GAP - HARD_PAD)
			if uy >= vis.position.y - bh - 12.0 and uy <= feet_r.end.y + 8.0:
				_add_cand(cands, seen, Vector2(sx, uy), 16.0, "side_clear_u", bounds, sz, own_union)
			if dy >= vis.position.y - bh - 12.0 and dy <= feet_r.end.y + 8.0:
				_add_cand(cands, seen, Vector2(sx, dy), 16.0, "side_clear_d", bounds, sz, own_union)

	var y_above_name := name_r.position.y - GAP - bh
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, y_above_name), 22.0, "above_name", bounds, sz, own_union)
	for dx in [-28.0, 28.0]:
		_add_cand(cands, seen, Vector2(cx - bw * 0.5 + dx, y_above_name), 25.0, "above_name_shift", bounds, sz, own_union)
	return cands


static func _eval_candidates(
	cands: Array,
	v: Dictionary,
	info: Dictionary,
	bounds: Rect2,
	all_hard_grown: Array,
	other_name_hp_g: Array,
	other_name_hp_raw: Array,
	other_faces_g: Array,
	self_name_hp_g: Array,
	placed_grown: Array,
	hard_ui_grown: Array,
	other_bodies: Array,
	state: Dictionary,
) -> void:
	var sz: Vector2 = v.size
	var style_cost: float = float(v.style_cost)
	var own_union: Rect2 = info.own_union
	var feet_r: Rect2 = info.feet_r
	var own_face: Rect2 = info.face
	var own_vis: Rect2 = info.vis
	var has_clean: bool = bool(state.has_clean)
	var best_clean_score: float = float(state.best_clean_score)
	var best_any_hard: float = float(state.best_any_hard)
	var best_any_soft: float = float(state.best_any_soft)

	var evals := int(state.evals)
	for c in cands:
		evals += 1
		var r := Rect2(c[0], sz)
		var d_self := _rect_dist(r, own_union)
		if d_self > MAX_OWNER_DIST + 16.0:
			continue
		var pref: float = float(c[1])
		# 已有干净解且仅样式+基础偏好已不优，直接跳过
		if has_clean and style_cost + pref >= best_clean_score:
			continue
		# 快路径：已有干净解时，一旦越界或碰任意一个硬障碍立即剪枝
		if has_clean:
			if not bounds.encloses(r):
				continue
			var blocked := false
			for hr in all_hard_grown:
				if r.intersects(hr):
					blocked = true
					break
			if blocked:
				continue
			var soft_base := style_cost + pref + d_self * 0.45
			if d_self > MAX_OWNER_DIST:
				soft_base += (d_self - MAX_OWNER_DIST) * 6.0
			if soft_base >= best_clean_score:
				continue
			var anchor: String = c[2]
			var affinity := 0.0
			var d_own_feet := _rect_dist(r, feet_r)
			if d_own_feet > 12.0:
				for nr in other_name_hp_raw:
					var dn := _rect_dist(r, nr)
					if dn < 16.0:
						affinity += (16.0 - dn) * 2.5
			var soft := soft_base + affinity
			if soft >= best_clean_score:
				continue
			for ob in other_bodies:
				if r.intersects(ob):
					soft += _overlap_area(r, ob) * 0.08
			if r.intersects(own_face):
				soft += _overlap_area(r, own_face) * 0.30
			if not (anchor.begins_with("right_name") or anchor.begins_with("left_name")):
				if r.intersects(own_vis):
					soft += _overlap_area(r, own_vis) * 0.025
			if soft < best_clean_score:
				best_clean_score = soft
				state.best_clean = _pack_result(r, v, anchor)
				state.best_clean_score = best_clean_score
			continue

		# 尚未找到干净解：先检查是否 0 硬碰撞，有碰撞再算精确权重
		var hard := 0.0
		if not bounds.encloses(r):
			hard += _oob_area(r, bounds) * 25000.0
		for nr in other_name_hp_g:
			if r.intersects(nr):
				hard += _overlap_area(r, nr) * 100000.0
		for fr in other_faces_g:
			if r.intersects(fr):
				hard += _overlap_area(r, fr) * 50000.0
		for sr in self_name_hp_g:
			if r.intersects(sr):
				hard += _overlap_area(r, sr) * 40000.0
		for pr in placed_grown:
			if r.intersects(pr):
				hard += _overlap_area(r, pr) * 30000.0
		for ur in hard_ui_grown:
			if r.intersects(ur):
				hard += _overlap_area(r, ur) * 20000.0
		if hard > best_any_hard:
			continue

		var anchor2: String = c[2]
		var affinity2 := 0.0
		var d_own_feet2 := _rect_dist(r, feet_r)
		if d_self > MAX_OWNER_DIST:
			affinity2 += (d_self - MAX_OWNER_DIST) * 6.0
		for nr in other_name_hp_raw:
			var dn := _rect_dist(r, nr)
			if dn < 16.0 and d_own_feet2 > 12.0:
				affinity2 += (16.0 - dn) * 2.5
		var soft2 := style_cost + pref + affinity2 + d_self * 0.45
		for ob in other_bodies:
			if r.intersects(ob):
				soft2 += _overlap_area(r, ob) * 0.08
		if r.intersects(own_face):
			soft2 += _overlap_area(r, own_face) * 0.30
		if not (anchor2.begins_with("right_name") or anchor2.begins_with("left_name")):
			if r.intersects(own_vis):
				soft2 += _overlap_area(r, own_vis) * 0.025

		if hard == 0.0:
			has_clean = true
			state.has_clean = true
			if soft2 < best_clean_score:
				best_clean_score = soft2
				state.best_clean = _pack_result(r, v, anchor2)
				state.best_clean_score = best_clean_score
		if hard < best_any_hard or (is_equal_approx(hard, best_any_hard) and soft2 < best_any_soft):
			best_any_hard = hard
			best_any_soft = soft2
			state.best_any_hard = best_any_hard
			state.best_any_soft = best_any_soft
			state.best_any = _pack_result(r, v, anchor2)
	state.evals = evals


static func _place_enemy_badge(info: Dictionary, all_enemies: Dictionary, items: Array, font: Font, bounds: Rect2, hard_ui_grown: Array, placed_grown: Array, metrics := {}) -> Dictionary:
	var me = info.enemy
	var other_name_hp_raw: Array = []
	var other_name_hp_g: Array = []
	var other_faces_g: Array = []
	var other_bodies: Array = []
	var all_hard_grown: Array = []
	for o in all_enemies:
		if o == me:
			continue
		var oi: Dictionary = all_enemies[o]
		if oi.name_g.has_area():
			other_name_hp_raw.append(oi.name_r)
			other_name_hp_g.append(oi.name_g)
			all_hard_grown.append(oi.name_g)
		if oi.hp_g.has_area():
			other_name_hp_raw.append(oi.hp_r)
			other_name_hp_g.append(oi.hp_g)
			all_hard_grown.append(oi.hp_g)
		if oi.face_g.has_area():
			other_faces_g.append(oi.face_g)
			all_hard_grown.append(oi.face_g)
		if oi.vis.has_area():
			other_bodies.append(oi.vis)
	var self_name_hp_g: Array = []
	if info.name_g.has_area():
		self_name_hp_g.append(info.name_g)
		all_hard_grown.append(info.name_g)
	if info.hp_g.has_area():
		self_name_hp_g.append(info.hp_g)
		all_hard_grown.append(info.hp_g)
	for pr in placed_grown:
		all_hard_grown.append(pr)
	for ur in hard_ui_grown:
		all_hard_grown.append(ur)

	var specs := _variant_specs(items.size())
	var state := {
		"has_clean": false,
		"best_clean": {},
		"best_clean_score": INF,
		"best_any": {},
		"best_any_hard": INF,
		"best_any_soft": INF,
		"evals": 0,
	}
	var used_variants := 0

	for spec in specs:
		var scost: float = float(spec[4])
		# 数学下界剪枝：后续变体样式代价已高于当前最优干净解（连变体本身都不用构建）
		if bool(state.has_clean) and scost >= float(state.best_clean_score):
			break
		used_variants += 1
		var v := _build_variant_from_spec(spec, items, font)
		var seen := {}
		var core := _core_candidates(info, v.size, bounds, seen)
		_eval_candidates(
			core, v, info, bounds, all_hard_grown,
			other_name_hp_g, other_name_hp_raw, other_faces_g, self_name_hp_g,
			placed_grown, hard_ui_grown, other_bodies, state,
		)
		if bool(state.has_clean) and float(state.best_clean_score) <= scost + 12.0:
			if float(state.best_clean_score) <= 12.0:
				break
			continue
		var extra := _extra_candidates(info, v.size, all_hard_grown, bounds, seen)
		_eval_candidates(
			extra, v, info, bounds, all_hard_grown,
			other_name_hp_g, other_name_hp_raw, other_faces_g, self_name_hp_g,
			placed_grown, hard_ui_grown, other_bodies, state,
		)
		if bool(state.has_clean) and float(state.best_clean_score) <= 12.0:
			break
	if not metrics.is_empty():
		metrics.evals = int(metrics.evals) + int(state.evals)
		metrics.variants = int(metrics.variants) + used_variants
	return state.best_clean if bool(state.has_clean) else state.best_any


static func _pack_result(r: Rect2, v: Dictionary, anchor: String) -> Dictionary:
	return {
		"rect": r,
		"lines": v.lines,
		"font_size": int(v.font_size),
		"line_h": float(v.line_h),
		"pad_x": float(v.pad_x),
		"pad_y": float(v.pad_y),
		"anchor": anchor,
		"enemy": true,
		"base_p": Vector2.ZERO,
	}


## 往右挪多少才不压这些矩形；要挪超过自己一个宽就不挪（那是整块盖住的大窗，跟着躲没有意义）
static func clear_shift(box: Rect2, rects: Array) -> float:
	var dx := 0.0
	for r in rects:
		if r is Rect2 and box.intersects(r):
			dx = maxf(dx, r.end.x + 4.0 - box.position.x)
	return dx if dx <= box.size.x else 0.0
