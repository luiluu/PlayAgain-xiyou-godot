class_name XTianqiWeakBadges
extends Node2D
## 【cc·T230·未经审查】天启篇弱者专属词条的战斗角标（设计稿 v0.3.1 第二节第 4 条「在对应角色或敌人身上有一个文字角标」；
## Kyo 11-19：角标只写状态不写词条名，如「蓄雷 2/3」「球×2」「受邀」）。只读 XTianqiWeakAffix.badges，不改结算。
## 画在战斗者头顶（加在 BattleScene.fx 层，坐标同 field）；专属模块没开、不在天启篇档时不建。文字交小A 审。
## T926（小A）：敌人角标在公用组件内统一避让其他敌人的名牌、血条、脸与已摆角标，放不下时往自己身边挪或收窄（字号不低于 MIN_FONT_SIZE），
## 布局按状态签名缓存，静止帧不重复计算；不加常驻动画。回退：AVOID_ENEMY_OVERLAP＝false 回到直绘头顶。

const POLL := 0.1
const FONT_SIZE := 18
const MIN_FONT_SIZE := 14
const GAP := 4.0
const HARD_PAD := 2.0
const MAX_OWNER_DIST := 40.0

## T926 可回退开关：false 回到原直绘头顶（不做敌人名牌／血条／脸避让与收窄）
static var AVOID_ENEMY_OVERLAP := true

## 敌人贴图可见像素边界缓存（按贴图键＋裁剪框只扫一次）
static var _tex_bounds := {}

var logic
## Callable：返回 {战斗者: XBattlerSprite}
var sprites_source: Callable
## Callable：返回指令环、选择窗的矩形（同本层坐标）；角标压到就往右让（T855：正在行动的人头顶角标原来压住「攻击」）
var blockers: Callable
## 当前显示：{战斗者: "文字"}（测试读它）
var shown := {}
## 当前拆分后的角标条目：{战斗者: ["词条1", ...]}
var _items := {}
## 缓存的最终布局：{战斗者: {rect, lines, font_size, line_h, pad_x, pad_y, anchor, enemy, base_p}}（测试可读）
var placed := {}
## 布局重算累计次数（静止帧不增，死亡／换位／角标变更才增；测试读它）
var layout_rebuilds := 0
var _layout_sig := ""
var _t := 0.0


static func make(battle_logic, sprites_fn: Callable) -> XTianqiWeakBadges:
	if battle_logic == null or not XTianqiWeakAffix.on(battle_logic.state):
		return null
	var n := XTianqiWeakBadges.new()
	n.logic = battle_logic
	n.sprites_source = sprites_fn
	n.z_index = 5
	return n


func badge_rect(b) -> Rect2:
	var item = placed.get(b)
	return item.rect if item is Dictionary and item.has("rect") else Rect2()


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
	_t += delta
	if _t < POLL:
		return
	_t = 0.0
	poll()


func _sync_layout(force_redraw := false) -> void:
	if shown.is_empty():
		var had := not placed.is_empty() or _layout_sig != ""
		placed.clear()
		_layout_sig = ""
		if had or force_redraw:
			queue_redraw()
		return
	if not sprites_source.is_valid():
		if not placed.is_empty():
			placed.clear()
			_layout_sig = ""
			queue_redraw()
		return
	var sprites: Dictionary = sprites_source.call()
	var ui_obs := _ui_obstacles()
	var win_rects: Array = blockers.call() if blockers.is_valid() else []
	var bounds := _play_bounds()
	var sig := _compute_sig(sprites, bounds, ui_obs, win_rects)
	if sig == _layout_sig:
		return
	_layout_sig = sig
	_rebuild_layout(sprites, bounds, ui_obs, win_rects)
	layout_rebuilds += 1
	queue_redraw()


func _battle_scene() -> XBattleScene:
	var p := get_parent()
	if p == null:
		return null
	var gp := p.get_parent()
	return gp as XBattleScene if gp is XBattleScene else null


func _field_origin() -> Vector2:
	var p := get_parent()
	return (p as Node2D).position if p is Node2D else Vector2.ZERO


func _play_bounds() -> Rect2:
	if is_inside_tree():
		var safe := XSkin4A.safe_rect(self)
		var org := _field_origin()
		var left := safe.position.x - org.x
		var right := safe.end.x - org.x
		var top := maxf(10.0, safe.position.y - org.y)
		var btm := minf(XBattleScene.BOX.y - 10.0, safe.end.y - org.y)
		if right > left + 100.0 and btm > top + 100.0:
			return Rect2(left, top, right - left, btm - top)
	return Rect2(12.0, 10.0, XBattleScene.BOX.x - 24.0, XBattleScene.BOX.y - 20.0)


func _ui_obstacles() -> Array:
	var out: Array = []
	var org := _field_origin()
	if XUiSkin.on():
		out.append(XSkinOTBBar.occupied_rect())
	else:
		out.append(Rect2(XBattleScene.OTB_POS, Vector2(820.0, 102.0)))
	var sc := _battle_scene()
	if sc != null and is_instance_valid(sc):
		var bz := sc.boss_info_rect()
		if bz.has_area():
			out.append(Rect2(bz.position - org, bz.size))
		var top_left := Rect2()
		for btn in [sc.auto_btn, sc.speed_btn]:
			if btn != null and is_instance_valid(btn) and btn.is_visible_in_tree():
				var gr := Rect2(btn.global_position - org, btn.size)
				top_left = gr if not top_left.has_area() else top_left.merge(gr)
		if top_left.has_area():
			out.append(top_left.grow(4.0))
	return out


func _compute_sig(sprites: Dictionary, bounds: Rect2, ui_obs: Array, win_rects: Array) -> String:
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
	var has_actor_badge := false
	if logic != null:
		for a in logic.actors:
			if not shown.has(a):
				continue
			has_actor_badge = true
			var s = sprites.get(a)
			if s == null or not is_instance_valid(s) or not s.visible:
				parts.append("A%d:H" % a.get_instance_id())
			else:
				parts.append("A%d:%d,%d,%d|%s" % [a.get_instance_id(), roundi(s.position.x), roundi(s.position.y), roundi(s.height()), str(shown[a])])
		for e in logic.enemies:
			if e == null or e.is_dead() or e.hidden:
				continue
			var s = sprites.get(e)
			if s == null or not is_instance_valid(s) or not s.visible:
				continue
			var icon_on := 1 if (XEnemyStateIcon.SHOW and not XEnemyStateIcon.group(e).is_empty()) else 0
			var hp_on := 1 if XBossHpBar.small_gauge_visible(e) else 0
			parts.append("E%d:%d,%d,%d,%d,%d,%d,%s|%s" % [
				e.get_instance_id(),
				roundi(s.position.x), roundi(s.position.y),
				roundi(s.width()), roundi(s.height()),
				hp_on, icon_on,
				e.display_name(),
				str(shown.get(e, "")),
			])
	for r in ui_obs:
		if r is Rect2 and r.has_area():
			parts.append("U:%d,%d,%d,%d" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)])
	if has_actor_badge or not win_rects.is_empty():
		for r in win_rects:
			if r is Rect2 and r.has_area():
				parts.append("W:%d,%d,%d,%d" % [roundi(r.position.x), roundi(r.position.y), roundi(r.size.x), roundi(r.size.y)])
	return ";".join(parts)


func _rebuild_layout(sprites: Dictionary, bounds: Rect2, ui_obs: Array, win_rects: Array) -> void:
	placed.clear()
	var font := XUI.font()
	if font == null or logic == null:
		return
	# 1. 我方角色角标：沿用原有头顶排布与指令环右让
	for a in logic.actors:
		if not shown.has(a):
			continue
		var s = sprites.get(a)
		if s == null or not is_instance_valid(s) or not s.visible:
			continue
		var text: String = shown[a]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
		var p: Vector2 = s.position + Vector2(-w / 2.0, -s.height() - 10.0)
		var box := Rect2(p + Vector2(-6.0, -FONT_SIZE), Vector2(w + 12.0, FONT_SIZE + 8.0))
		if not win_rects.is_empty():
			var dx := clear_shift(box, win_rects)
			p.x += dx
			box.position.x += dx
		placed[a] = {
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
	# 2. 敌人角标：汇总场上所有活着可见敌人的名牌／血条／脸／身体矩形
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
		var vis := sprite_visual_rect(s)
		var name_r := enemy_name_rect(e, s, font)
		var hp_r := enemy_hp_rect(e, s, boss_hp_ref)
		var feet_r := name_r.merge(hp_r) if hp_r.has_area() else name_r
		var face_r := enemy_face_rect(s, vis)
		enemies_info[e] = {
			"enemy": e,
			"index": idx,
			"sprite": s,
			"pos": s.position,
			"head_y": s.position.y - s.height(),
			"vis": vis,
			"face": face_r,
			"name_r": name_r,
			"hp_r": hp_r,
			"feet_r": feet_r,
			"own_union": vis.merge(feet_r),
		}
		if shown.has(e):
			badged_enemies.append(e)
	if badged_enemies.is_empty():
		return
	if not AVOID_ENEMY_OVERLAP:
		for e in badged_enemies:
			var s = sprites[e]
			var text: String = shown[e]
			var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
			var p: Vector2 = s.position + Vector2(-w / 2.0, -s.height() - 10.0)
			var box := Rect2(p + Vector2(-6.0, -FONT_SIZE), Vector2(w + 12.0, FONT_SIZE + 8.0))
			placed[e] = {
				"rect": box,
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
	var placed_rects: Array = []
	for b in placed:
		placed_rects.append(placed[b].rect)
	var hard_ui: Array = []
	for r in ui_obs:
		if r is Rect2 and r.has_area():
			hard_ui.append(r)
	for r in win_rects:
		if r is Rect2 and r.has_area():
			hard_ui.append(r)
	for e in badged_enemies:
		var items: Array = _items.get(e, [str(shown[e])])
		var res := _place_enemy_badge(enemies_info[e], enemies_info, items, font, bounds, hard_ui, placed_rects)
		placed[e] = res
		placed_rects.append(res.rect)


func _draw() -> void:
	if placed.is_empty():
		return
	var font := XUI.font()
	if font == null:
		return
	for b in placed:
		var item: Dictionary = placed[b]
		var rect: Rect2 = item.rect
		if not item.get("enemy", false) or item.get("anchor", "") == "legacy_top":
			var p: Vector2 = item.base_p
			var text: String = str(item.lines[0])
			draw_rect(rect, Color(0, 0, 0, 0.55))
			draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(item.font_size), Color(1.0, 0.86, 0.45))
			continue
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.03, 0.025, 0.035, 0.76)
		sb.border_color = Color(0.88, 0.74, 0.36, 0.48)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.anti_aliasing = true
		draw_style_box(sb, rect)
		var fs: int = int(item.font_size)
		var line_h: float = float(item.line_h)
		var pad_y: float = float(item.pad_y)
		var ascent := font.get_ascent(fs)
		var fh := font.get_height(fs)
		var lines: Array = item.lines
		for i in range(lines.size()):
			var line := str(lines[i])
			var lw := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var tx := roundf(rect.position.x + (rect.size.x - lw) * 0.5)
			var ty := roundf(rect.position.y + pad_y + float(i) * line_h + ascent + (line_h - fh) * 0.5)
			draw_string_outline(font, Vector2(tx, ty), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.85))
			draw_string(font, Vector2(tx, ty), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.86, 0.45))


# ---- 几何测量（静态纯函数，方便专项测试核对） ----

## 精灵可见像素框（field 坐标，忽略呼吸缩放抖动以保持稳定）
static func sprite_visual_rect(s: XBattlerSprite) -> Rect2:
	var fallback := XBattleScene.body_rect(s)
	if s == null or not (s.sprite is Sprite2D):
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
	var p0 := s.position + (origin_local + Vector2(x0, rel.position.y)) * sc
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
static func enemy_name_rect(e: XEnemy, s: XBattlerSprite, font: Font) -> Rect2:
	if e == null or s == null or font == null:
		return Rect2()
	var ox := s.position.x - 320.0
	var oy := s.position.y - 27.0
	var nm := e.display_name()
	var fs := XFontScale.size(XEnemyStateIcon.NAME_SIZE)
	var nw := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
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
static func enemy_hp_rect(e: XEnemy, s: XBattlerSprite, boss_hp = null) -> Rect2:
	if e == null or s == null or not XBossHpBar.small_gauge_visible(e):
		return Rect2()
	var ox := s.position.x - 320.0
	var oy := s.position.y - 27.0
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


# ---- 排版变体与避让求解 ----

static func _split_balanced(items: Array, font: Font, fs: int, max_lines: int) -> Array:
	var n := items.size()
	if n <= 1 or max_lines <= 1:
		return [" ".join(items)]
	if max_lines >= n:
		var out: Array = []
		for it in items:
			out.append(str(it))
		return out
	# max_lines == 2：枚举断点使两行最大宽度最小
	var best_lines: Array = []
	var best_w := INF
	for cut in range(1, n):
		var a := " ".join(items.slice(0, cut))
		var b := " ".join(items.slice(cut))
		var w := maxf(
			font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x,
			font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x,
		)
		if w < best_w:
			best_w = w
			best_lines = [a, b]
	return best_lines


static func _make_variant(lines: Array, fs: int, pad_x: float, pad_y: float, style_cost: float, font: Font) -> Dictionary:
	var max_w := 0.0
	for line in lines:
		max_w = maxf(max_w, font.get_string_size(str(line), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	var line_h := maxf(ceilf(float(fs) * 1.24), ceilf(font.get_height(fs)))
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


static func _build_variants(items: Array, font: Font) -> Array:
	var out: Array = []
	var n := items.size()
	out.append(_make_variant(["  ".join(items)], FONT_SIZE, 6.0, 4.0, 0.0, font))
	if n >= 2:
		out.append(_make_variant([" ".join(items)], FONT_SIZE, 5.0, 3.0, 3.0, font))
		out.append(_make_variant(_split_balanced(items, font, 16, 2), 16, 5.0, 3.0, 8.0, font))
	out.append(_make_variant([" ".join(items)], 16, 5.0, 3.0, 10.0, font))
	out.append(_make_variant([" ".join(items)], 15, 4.0, 2.0, 14.0, font))
	if n >= 2:
		out.append(_make_variant(_split_balanced(items, font, MIN_FONT_SIZE, 2), MIN_FONT_SIZE, 4.0, 2.0, 18.0, font))
	out.append(_make_variant([" ".join(items)], MIN_FONT_SIZE, 4.0, 2.0, 21.0, font))
	if n >= 3:
		out.append(_make_variant(_split_balanced(items, font, MIN_FONT_SIZE, n), MIN_FONT_SIZE, 4.0, 2.0, 26.0, font))
	return out


static func _rect_dist(a: Rect2, b: Rect2) -> float:
	var dx := maxf(0.0, maxf(b.position.x - a.end.x, a.position.x - b.end.x))
	var dy := maxf(0.0, maxf(b.position.y - a.end.y, a.position.y - b.end.y))
	return sqrt(dx * dx + dy * dy)


static func _overlap_area(a: Rect2, b: Rect2) -> float:
	if not a.intersects(b):
		return 0.0
	var inter := a.intersection(b)
	return maxf(0.0, inter.size.x) * maxf(0.0, inter.size.y)


static func _oob_area(r: Rect2, bounds: Rect2) -> float:
	var total := maxf(0.0, r.size.x) * maxf(0.0, r.size.y)
	if total <= 0.0:
		return 0.0
	return maxf(0.0, total - _overlap_area(r, bounds))


static func _add_cand(cands: Array, seen: Dictionary, p: Vector2, pref: float, anchor: String, bounds: Rect2, sz: Vector2, own_union: Rect2) -> void:
	var rp := Vector2(roundf(p.x), roundf(p.y))
	var key := "%d,%d" % [int(rp.x), int(rp.y)]
	if not seen.has(key):
		seen[key] = true
		cands.append({"pos": rp, "pref": pref, "anchor": anchor})
	# 若仅轻度越界，补充一个拉回可视区边界的候选（仍须靠近自己）
	var cx := clampf(rp.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - sz.x))
	var cy := clampf(rp.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - sz.y))
	if not is_equal_approx(cx, rp.x) or not is_equal_approx(cy, rp.y):
		var cp := Vector2(roundf(cx), roundf(cy))
		if _rect_dist(Rect2(cp, sz), own_union) <= MAX_OWNER_DIST:
			var ckey := "%d,%d" % [int(cp.x), int(cp.y)]
			if not seen.has(ckey):
				seen[ckey] = true
				cands.append({"pos": cp, "pref": pref + 2.5, "anchor": anchor + "_clamp"})


static func _enemy_candidates(info: Dictionary, sz: Vector2, all_hard: Array, bounds: Rect2) -> Array:
	var cands: Array = []
	var seen := {}
	var pos: Vector2 = info.pos
	var vis: Rect2 = info.vis
	var name_r: Rect2 = info.name_r
	var feet_r: Rect2 = info.feet_r
	var own_union: Rect2 = info.own_union
	var head_y: float = float(info.head_y)
	var bw := sz.x
	var bh := sz.y
	var cx := pos.x

	# 1. 头顶正中（首选，不遮挡别人时保持原位）
	var y_top_def := head_y - 10.0 - bh
	var y_top_vis := vis.position.y - 6.0 - bh
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, y_top_def), 0.0, "top", bounds, sz, own_union)
	if absf(y_top_vis - y_top_def) > 3.0:
		_add_cand(cands, seen, Vector2(cx - bw * 0.5, y_top_vis), 1.5, "top_vis", bounds, sz, own_union)
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, vis.position.y - 2.0 - bh), 3.0, "top_tight", bounds, sz, own_union)
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, vis.position.y - 14.0 - bh), 3.5, "top_high", bounds, sz, own_union)

	# 2. 自己血条／名牌正下方居中（归属极清晰）
	var y_below := feet_r.end.y + GAP
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, y_below), 7.0, "below_feet", bounds, sz, own_union)
	for dx in [-24.0, 24.0, -48.0, 48.0]:
		_add_cand(cands, seen, Vector2(cx - bw * 0.5 + dx, y_below), 10.0 + absf(dx) * 0.12, "below_feet_shift", bounds, sz, own_union)

	# 3. 紧贴自己名牌左右侧（一眼看出是谁的）
	var y_name_mid := feet_r.get_center().y - bh * 0.5
	var y_name_top := name_r.position.y
	var y_name_btm := feet_r.end.y - bh
	for yn in [y_name_mid, y_name_top, y_name_btm]:
		_add_cand(cands, seen, Vector2(feet_r.end.x + GAP, yn), 8.5, "right_name", bounds, sz, own_union)
		_add_cand(cands, seen, Vector2(feet_r.position.x - GAP - bw, yn), 9.0, "left_name", bounds, sz, own_union)

	# 4. 头顶微偏左／右（限幅度，绝不飘到别人头顶）
	var max_dx := clampf(maxf(vis.size.x, feet_r.size.x) * 0.55 + bw * 0.25, 42.0, 96.0)
	var top_ys := [y_top_vis, y_top_def]
	for yt in top_ys:
		for dx in [-24.0, 24.0, -48.0, 48.0, -72.0, 72.0]:
			if absf(dx) <= max_dx:
				_add_cand(cands, seen, Vector2(cx - bw * 0.5 + dx, yt), 12.0 + absf(dx) * 0.12, "top_shift", bounds, sz, own_union)
		var base_r := Rect2(Vector2(cx - bw * 0.5, yt), sz)
		for obs in all_hard:
			if not (obs is Rect2) or not base_r.intersects(obs.grow(HARD_PAD)):
				continue
			var lx: float = obs.position.x - GAP - bw
			var rx: float = obs.end.x + GAP
			if absf((lx + bw * 0.5) - cx) <= max_dx:
				_add_cand(cands, seen, Vector2(lx, yt), 12.5 + absf((lx + bw * 0.5) - cx) * 0.12, "top_clear_l", bounds, sz, own_union)
			if absf((rx + bw * 0.5) - cx) <= max_dx:
				_add_cand(cands, seen, Vector2(rx, yt), 12.5 + absf((rx + bw * 0.5) - cx) * 0.12, "top_clear_r", bounds, sz, own_union)
			var dy_below: float = obs.end.y + GAP
			if dy_below <= vis.position.y + 18.0:
				_add_cand(cands, seen, Vector2(cx - bw * 0.5, dy_below), 13.0, "top_clear_down", bounds, sz, own_union)

	# 5. 紧贴自己身体左右侧（头侧、肩侧、腰侧）
	var x_left := vis.position.x - GAP - bw
	var x_right := vis.end.x + GAP
	var side_ys := [
		[vis.position.y, 14.0],
		[vis.position.y + vis.size.y * 0.25, 16.0],
		[vis.position.y + vis.size.y * 0.55, 18.0],
		[vis.end.y - bh - 4.0, 19.0],
	]
	for pair in side_ys:
		var sy: float = pair[0]
		var spref: float = pair[1]
		_add_cand(cands, seen, Vector2(x_right, sy), spref, "side_r", bounds, sz, own_union)
		_add_cand(cands, seen, Vector2(x_left, sy), spref + 0.5, "side_l", bounds, sz, own_union)
		for sx in [x_right, x_left]:
			var sr := Rect2(Vector2(sx, sy), sz)
			for obs in all_hard:
				if not (obs is Rect2) or not sr.intersects(obs.grow(HARD_PAD)):
					continue
				var uy: float = obs.position.y - GAP - bh
				var dy: float = obs.end.y + GAP
				if uy >= vis.position.y - bh - 12.0 and uy <= feet_r.end.y + 8.0:
					_add_cand(cands, seen, Vector2(sx, uy), spref + 2.0, "side_clear_u", bounds, sz, own_union)
				if dy >= vis.position.y - bh - 12.0 and dy <= feet_r.end.y + 8.0:
					_add_cand(cands, seen, Vector2(sx, dy), spref + 2.0, "side_clear_d", bounds, sz, own_union)

	# 6. 自己脚前（名牌正上方，避开自己脸与名牌；极密阵型兜底）
	var y_above_name := name_r.position.y - GAP - bh
	_add_cand(cands, seen, Vector2(cx - bw * 0.5, y_above_name), 22.0, "above_name", bounds, sz, own_union)
	for dx in [-28.0, 28.0]:
		_add_cand(cands, seen, Vector2(cx - bw * 0.5 + dx, y_above_name), 25.0, "above_name_shift", bounds, sz, own_union)
	return cands


static func _place_enemy_badge(info: Dictionary, all_enemies: Dictionary, items: Array, font: Font, bounds: Rect2, hard_ui: Array, placed_rects: Array) -> Dictionary:
	var me = info.enemy
	var other_name_hp: Array = []
	var other_faces: Array = []
	var other_bodies: Array = []
	var all_hard: Array = []
	for o in all_enemies:
		if o == me:
			continue
		var oi: Dictionary = all_enemies[o]
		if oi.name_r.has_area():
			other_name_hp.append(oi.name_r)
			all_hard.append(oi.name_r)
		if oi.hp_r.has_area():
			other_name_hp.append(oi.hp_r)
			all_hard.append(oi.hp_r)
		if oi.face.has_area():
			other_faces.append(oi.face)
			all_hard.append(oi.face)
		if oi.vis.has_area():
			other_bodies.append(oi.vis)
	var self_name_hp: Array = []
	if info.name_r.has_area():
		self_name_hp.append(info.name_r)
		all_hard.append(info.name_r)
	if info.hp_r.has_area():
		self_name_hp.append(info.hp_r)
		all_hard.append(info.hp_r)
	for pr in placed_rects:
		if pr is Rect2 and pr.has_area():
			all_hard.append(pr)
	for ur in hard_ui:
		all_hard.append(ur)

	var variants := _build_variants(items, font)
	var best_clean := {}
	var best_clean_score := INF
	var best_any := {}
	var best_any_hard := INF
	var best_any_soft := INF

	for v in variants:
		var sz: Vector2 = v.size
		var cands := _enemy_candidates(info, sz, all_hard, bounds)
		for c in cands:
			var r := Rect2(c.pos, sz)
			var d_self := _rect_dist(r, info.own_union)
			if d_self > MAX_OWNER_DIST + 16.0:
				continue
			var hard := 0.0
			for nr in other_name_hp:
				hard += _overlap_area(r, (nr as Rect2).grow(HARD_PAD)) * 100000.0
			for fr in other_faces:
				hard += _overlap_area(r, (fr as Rect2).grow(1.0)) * 50000.0
			for sr in self_name_hp:
				hard += _overlap_area(r, (sr as Rect2).grow(HARD_PAD)) * 40000.0
			for pr in placed_rects:
				if pr is Rect2 and pr.has_area():
					hard += _overlap_area(r, (pr as Rect2).grow(HARD_PAD)) * 30000.0
			for ur in hard_ui:
				hard += _overlap_area(r, (ur as Rect2).grow(1.0)) * 20000.0
			hard += _oob_area(r, bounds) * 25000.0

			# 归属清晰度：避免贴到别人的名牌边上让人误认
			var affinity := 0.0
			var d_own_feet := _rect_dist(r, info.feet_r)
			if d_self > MAX_OWNER_DIST:
				affinity += (d_self - MAX_OWNER_DIST) * 6.0
			for nr in other_name_hp:
				var dn := _rect_dist(r, nr)
				if dn < 16.0 and d_own_feet > 12.0:
					affinity += (16.0 - dn) * 2.5
			var soft: float = float(v.style_cost) + float(c.pref) + affinity + d_self * 0.45
			for ob in other_bodies:
				soft += _overlap_area(r, ob) * 0.08
			soft += _overlap_area(r, info.face) * 0.30
			var is_name_side: bool = str(c.anchor).begins_with("right_name") or str(c.anchor).begins_with("left_name")
			if not is_name_side:
				soft += _overlap_area(r, info.vis) * 0.025

			if hard == 0.0:
				if soft < best_clean_score:
					best_clean_score = soft
					best_clean = _pack_result(r, v, str(c.anchor))
			if hard < best_any_hard or (is_equal_approx(hard, best_any_hard) and soft < best_any_soft):
				best_any_hard = hard
				best_any_soft = soft
				best_any = _pack_result(r, v, str(c.anchor))
		# 标准 18 号字在理想位无碰撞时直接早停，不再试小字号
		if not best_clean.is_empty() and best_clean_score <= 6.0:
			break
	return best_clean if not best_clean.is_empty() else best_any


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
