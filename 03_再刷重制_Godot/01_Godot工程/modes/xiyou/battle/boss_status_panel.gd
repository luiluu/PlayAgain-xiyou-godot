class_name XBossStatusPanel
extends Control
## Boss 状态面板（Codex_BossStatusSummary v0.4.0，installGamePanelTheme 的 drawFrame）。只显示，不参与结算。
## - 只在有活着且已现身的 Boss 时出现。折叠栏 440×96，点它展开或收起；详情 480×400，异常／增益／全部三个标签，
##   点条目看完整说明，页脚翻页、回列表，× 或 Esc 关；点到面板的点击不会穿给战斗。
## - 位置（原版夹具读数）：折叠栏 (105,131.5)，紧贴原版 Boss 血条下方（血条框 (105,45.5) 高 78，再隔 8）；详情在折叠栏下 6 格，
##   画面底部留 12 格。说明卡挡住折叠栏时折叠栏上移，挡住详情时详情藏起。
## - 多个 Boss：选目标时选中的、上一个掉血的、之前显示的、第一个。原版「上一个被打的」连没掉血的命中也算，这里只看掉血。
## - 和原版的差别：没有「战力」（Kyo 定不做敌人战力，折叠栏与详情都不画）；详情标题右边的「敌人属性」照做。

## 折叠栏右上「战力 N」：已按原版做好，默认关（Kyo 2026-11-04：等重构战力系统后再开）。取数在 XPowerEnemy。回退开关写 static var，测试要开关两边都测。
static var SHOW_POWER := false
## 冻结后跟进 v0.56（Codex_BossStatusSummary「选项菜单 Boss状态面板」）：设置页多一行「Boss状态面板」（ConfigManager.codexBossStatusPanel，
## 默认开，旧配置视为开）；关掉后面板不显示、不拦截点击，Boss 血条（MOG_BossHP）照常。
## false＝v0.28 的样子（没有这一行、面板一直在）；换源（v0.62.12）集成分支已翻成 true（O-204，回退＝改回 false）。
static var TOGGLE := true


## 名字颜色：原版 drawText 被 EnemyNameColorByDifficulty 改过，折叠栏与详情标题里的 Boss 名（clean(name())，截断后的字样）
## 与数据库敌人原名相同时画成难度色（八戒 rules-battle-pixel 截图对照：难度 3 天蓝；重制原来白字）。
func name_ink(text: String) -> Color:
	if battler == null or not ("difficulty_id" in battler):
		return INK
	return XEnemy.name_color(text, int(battler.difficulty_id), INK)


static func panel_enabled() -> bool:
	return not TOGGLE or XConfig.flag("codexBossStatusPanel")

const BAR_HEIGHT := 96.0
const CARD_HEIGHT := 68.0
const BODY_Y := 82.0
const FOOTER_HEIGHT := 34.0
const WIDTH := 440.0
const DETAIL_W := 480.0
const DETAIL_H := 400.0
const BOX := Vector2(1280, 720)
const INK := Color("#ffffff")
const MUTED := Color("#c9ced8")
const EDGE := Color(1, 1, 1, 0.28)
const BLUE := Color("#84aaff")
const BAD := Color("#ff8f86")
const GOOD := Color("#98e598")
const DIM := Color(1, 1, 1, 0.3)
const FRAME_BACK := Color8(24, 24, 34, 230)

var enemies_source: Callable  # -> Array：本场敌人
var target_source: Callable  # -> 选目标时选中的战斗者，没在选为空
var help_source: Callable  # -> Rect2：正在显示的说明卡，没有时大小为 0
var logic_source: Callable  # -> 本场 BattleLogic：天启篇元素牌组按实际结算的模式（35 层影子／生存）显示
var top_offset_source: Callable  # () -> float：上方首领血条异化状态栏的额外高度（T781；无异化时为 0）
var battler = null
var open := false
var page := 0
var selected = null
var filter := "Debuff"
var description_page := 0
var bar: XMVCanvas
var detail: XMVCanvas
var _last_hit = null
var _hp := {}
var _stamp := ""
var _frame := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = BOX
	z_index = 11  # 原版是场景最后一个子节点，盖在说明卡（z 10）上
	bar = _canvas(Vector2(WIDTH, BAR_HEIGHT), _paint_bar, _on_bar_input)
	detail = _canvas(Vector2(DETAIL_W, DETAIL_H), _paint_detail, _on_detail_input)
	detail.visible = false
	visible = false


func _canvas(s: Vector2, painter: Callable, input: Callable) -> XMVCanvas:
	var c := XMVCanvas.new()
	c.size = s
	c.painter = painter
	c.clip_contents = false
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.gui_input.connect(input)
	add_child(c)
	return c


func bosses() -> Array:
	if not enemies_source.is_valid():
		return []
	var lg = logic_source.call() if logic_source.is_valid() else null
	return enemies_source.call().filter(func(e): return XBossStatus.is_panel_boss(e) or (e is XEnemy and not e.hidden and not e.is_dead() and not XTianqiBossEnrage.status_for(lg, e).is_empty()))


## locateBoss
func locate():
	var list := bosses()
	_track_hits(list)
	if list.is_empty():
		return null
	var target = target_source.call() if target_source.is_valid() else null
	for b in [target, _last_hit, battler]:
		if list.has(b):
			return b
	return list[0]


func _track_hits(list: Array) -> void:
	for b in list:
		var id: int = b.get_instance_id()
		if _hp.has(id) and b.hp < _hp[id]:
			_last_hit = b
		_hp[id] = b.hp


func page_size() -> int:
	return maxi(1, floori((DETAIL_H - BODY_Y - FOOTER_HEIGHT) / CARD_HEIGHT))


## 【T279】天启篇才有的第四个页签「六维」：详情页签行 异常／增益／全部／六维。西游档与关开关时只有前三个，行为同改前
func six_tab_on() -> bool:
	return battler != null and XTianqiSixDim.active()


func tab_keys() -> Array:
	return ["Debuff", "Buff", "All", "Six"] if six_tab_on() else ["Debuff", "Buff", "All"]


func six_summary() -> Dictionary:
	return XBossStatus.six_summary(battler, logic_source.call() if logic_source.is_valid() else null)


func rows() -> Array:
	return XBossStatus.entries(battler).filter(func(r): return filter == "All" or r.kind == filter)


func _process(_delta: float) -> void:
	_frame += 1
	var found = locate() if panel_enabled() else null  # enabled()&&scene instanceof Scene_Battle?locateBoss:null
	var changed: bool = found != battler
	battler = found
	visible = battler != null
	if battler == null:
		open = false
		selected = null
		detail.visible = false
		return
	if changed:
		page = 0
		open = false
		filter = "Debuff"
		selected = null
		description_page = 0
	if changed or _frame % 8 == 0:
		refresh(changed)
	_layout()


func _tq_profile() -> Dictionary:
	if battler == null or not XTianqiElements.deck_on():
		return {}
	var p := XTianqiElements.enemy_profile(battler, logic_source.call() if logic_source.is_valid() else null, XState.current)
	if (p.get("weak", []) as Array).is_empty() and (p.get("resist", []) as Array).is_empty() and (p.get("immune", []) as Array).is_empty():
		return {}
	return p


func _tq_enrage() -> Array:
	if battler == null or not logic_source.is_valid():
		return []
	return XTianqiBossEnrage.status_for(logic_source.call(), battler)


func _bar_height() -> float:
	var h := 124.0 if not _tq_profile().is_empty() else BAR_HEIGHT
	if not _tq_enrage().is_empty():
		h += 24.0
	return h


func _layout() -> void:
	var bh := _bar_height()
	bar.size.y = bh
	var help: Rect2 = help_source.call() if help_source.is_valid() else Rect2()
	var top_extra := float(top_offset_source.call()) if top_offset_source.is_valid() else 0.0
	var y := XBossHpBar.layout_bottom() + 8.0 + top_extra  # 贴在 Boss 血条框（及异化状态条）下方，隔 8
	var bar_rect := Rect2(XBossHpBar.layout_pos().x, y, WIDTH, bh)
	if help.has_area() and bar_rect.intersects(help):
		y = maxf(12.0, minf(y, help.position.y - bh - 8.0))
	bar.position = Vector2(XBossHpBar.layout_pos().x, y)
	var dx := maxf(12.0, minf(XBossHpBar.layout_pos().x, BOX.x - DETAIL_W - 12.0))
	var dy := maxf(12.0, minf(y + bh + 6.0, BOX.y - DETAIL_H - 12.0))
	detail.position = Vector2(dx, dy)
	detail.visible = open and not (help.has_area() and Rect2(dx, dy, DETAIL_W, DETAIL_H).intersects(help))


func refresh(force := false) -> void:
	var list := rows()
	var pages := maxi(1, ceili(list.size() / float(page_size())))
	page = clampi(page, 0, pages - 1)
	if selected != null and not list.any(func(r): return str(r.id) == str(selected)):
		selected = null
	if filter == "Six" and not six_tab_on():
		filter = "Debuff"
	var prof := _tq_profile()
	var tip := XTianqiElements.profile_tooltip(prof)
	if bar != null:
		bar.tooltip_text = tip
	var enrage := _tq_enrage()
	var enrage_sig := []
	for er in enrage:
		enrage_sig.append(str(er.get("badge", "")))
	var stamp := JSON.stringify([XBossStatus.clean(battler.display_name()) if battler else "", power_total(), XBossStatus.entries(battler), page, filter, open, selected, description_page, tip, six_tab_on(), battler.enemy_id if battler is XEnemy else 0, enrage_sig])
	if not force and stamp == _stamp:
		return
	_stamp = stamp
	bar.queue_redraw()
	detail.queue_redraw()


# ---- 输入 ----
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_ESCAPE and visible and open:
		open = false
		detail.visible = false
		refresh(true)
		XKeyMap.handled(self)


func _on_bar_input(event: InputEvent) -> void:
	if _left_press(event):
		bar.accept_event()
		click_bar()


func _on_detail_input(event: InputEvent) -> void:
	if _left_press(event):
		detail.accept_event()
		click_detail(event.position)


func _left_press(event: InputEvent) -> bool:
	var m := event as InputEventMouseButton
	return m != null and m.pressed and m.button_index == MOUSE_BUTTON_LEFT


func click_bar() -> void:
	open = not open
	refresh(true)
	_layout()


func click_detail(p: Vector2) -> void:
	var x := p.x
	var y := p.y
	var w := DETAIL_W
	if y < 37.0 and x > w - 48.0:
		open = false
		refresh(true)
		_layout()
		return
	if y >= 43.0 and y < 73.0:
		var keys := tab_keys()
		filter = keys[clampi(floori((x - 12.0) / ((w - 24.0) / keys.size())), 0, keys.size() - 1)]
		selected = null
		page = 0
		refresh(true)
		return
	if y >= DETAIL_H - FOOTER_HEIGHT:
		if selected != null:
			if x >= w * 0.3 and x <= w * 0.7:
				selected = null
			else:
				description_page += -1 if x < w * 0.3 else 1
		else:
			page += -1 if x < w * 0.3 else (1 if x > w * 0.7 else 0)
		refresh(true)
		return
	var item := floori((y - BODY_Y) / CARD_HEIGHT)
	var list := rows()
	var at := page * page_size() + item
	if selected == null and y >= BODY_Y and item >= 0 and item < page_size() and at < list.size():
		selected = list[at].id
		description_page = 0
		refresh(true)


# ---- 绘制 ----
static func _round(c: XMVCanvas, r: Rect2, color: Color, radius := 8) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	c.draw_style_box(s, r)


## CodexGamePanels.drawFrame：深灰半透明底＋Window 皮肤边框压成细框
static func _frame_box(c: XMVCanvas, w: float, h: float, compact: bool) -> void:
	c.draw_rect(Rect2(2, 2, w - 4, h - 4), FRAME_BACK)
	var skin := XUI.skin()
	if skin == null:
		return
	var corner := 10.0 if compact else 14.0
	for ix in 3:
		for iy in 3:
			if ix == 1 and iy == 1:
				continue
			var sx: float = 96.0 + [0.0, 24.0, 72.0][ix]
			var sy: float = [0.0, 24.0, 72.0][iy]
			var dx: float = [0.0, corner, w - corner][ix]
			var dy: float = [0.0, corner, h - corner][iy]
			var dw: float = w - corner * 2.0 if ix == 1 else corner
			var dh: float = h - corner * 2.0 if iy == 1 else corner
			c.draw_texture_rect_region(skin, Rect2(dx, dy, dw, dh), Rect2(sx, sy, 48.0 if ix == 1 else 24.0, 48.0 if iy == 1 else 24.0))


static func fit(c: XMVCanvas, text: String, width: float, size: int) -> String:
	if c.text_width(text, size) <= width:
		return text
	while text != "" and c.text_width(text + "…", size) > width:
		text = text.left(-1)
	return text + "…"


static func wrap_text(c: XMVCanvas, text: String, width: float, size: int) -> Array:
	var lines := []
	var line := ""
	for ch in text:
		if ch == "\n":
			lines.append(line)
			line = ""
			continue
		if line != "" and c.text_width(line + ch, size) > width:
			lines.append(line)
			line = ""
		line += ch
	if line != "":
		lines.append(line)
	return lines


static func _meta(row: Dictionary) -> String:
	return " · ".join([row.stack, row.turns].filter(func(s): return s != ""))


## 战力（原版：展开时现算，折叠时只读缓存）；开关关着或战力显示关掉时为空
func power_of() -> Dictionary:
	if not SHOW_POWER or not XPower.SHOW_POWER_UI or battler == null:
		return {}
	return XPowerEnemy.enemy(battler) if open else XPowerEnemy.cached(battler)


func power_total() -> float:
	var p := power_of()
	return float(p.total) if not p.is_empty() else -1.0


func _paint_bar(c: XMVCanvas) -> void:
	if battler == null:
		return
	var all := XBossStatus.entries(battler)
	_frame_box(c, WIDTH, _bar_height(), true)
	c.text("首领", 12, 3, 44, "left", BLUE, 14, 24)
	var name_text := XBossStatus.clean(battler.display_name())
	var power := power_of()
	var pw := 118.0 if not power.is_empty() else 0.0
	var bar_name := fit(c, name_text, WIDTH - 148.0 - pw, 14)
	c.text(bar_name, 63, 3, WIDTH - 148.0 - pw, "left", name_ink(bar_name), 14, 24)
	if not power.is_empty():
		c.text("战力 " + XPower.format(float(power.total)), WIDTH - 80.0 - pw, 3, pw, "right", Color8(255, 211, 115), 14, 24)
	c.text("收起 ▴" if open else "详情 ▾", WIDTH - 76.0, 3, 62, "right", BLUE, 13, 24)
	c.draw_rect(Rect2(12, 28, WIDTH - 24.0, 1), EDGE)
	_preview(c, all.filter(func(r): return r.kind == "Debuff"), "Debuff", 32.0)
	_preview(c, all.filter(func(r): return r.kind == "Buff"), "Buff", 64.0)
	var prof := _tq_profile()
	var extra_y := 96.0
	if not prof.is_empty():
		var head := "[P%d] " % int(prof.phase) if str(prof.get("source", "")) == "knight" and int(prof.get("phase", 0)) > 0 else ""
		var line := head + XTianqiElements.format_profile_line(prof)
		c.text(fit(c, line, WIDTH - 24.0, 12), 12, extra_y, WIDTH - 24.0, "left", Color("#9be4ff"), 12, 22)
		extra_y += 28.0
	var enrage := _tq_enrage()
	if not enrage.is_empty():
		var parts: Array = []
		for er in enrage:
			parts.append(str(er.get("badge", "")))
		var warn_line := "！ " + " ／ ".join(parts)
		_round(c, Rect2(12, extra_y - 1.0, WIDTH - 24.0, 22.0), Color(0.55, 0.12, 0.12, 0.72), 4)
		c.text(fit(c, warn_line, WIDTH - 36.0, 13), 18, extra_y - 1.0, WIDTH - 36.0, "left", Color("#ffd59e"), 13, 22)


func _preview(c: XMVCanvas, list: Array, kind: String, y: float) -> void:
	var color := BAD if kind == "Debuff" else GOOD
	var bad_lbl := "减益" if (XTianqi.active(XState.current) and XSideStatus.TIANQI_DEBUFF_TAB) else "异常"
	var label := bad_lbl if kind == "Debuff" else "增益"
	c.text("%s %d" % [label, list.size()], 12, y + 3, 58, "left", color, 14, 26)
	if list.is_empty():
		c.text("无", 78, y + 3, WIDTH - 90.0, "left", MUTED, 14, 26)
		return
	var count := mini(list.size(), 2)
	var more := list.size() - count
	var area := WIDTH - 82.0 - (34.0 if more > 0 else 0.0)
	var cw := floorf(area / count)
	for i in count:
		var x := 76.0 + i * cw
		var row: Dictionary = list[i]
		var has_icon: bool = row.icon != 0
		var name_x := x + (28.0 if has_icon else 7.0)
		var text_w := cw - (36.0 if has_icon else 15.0)
		_round(c, Rect2(x, y, cw - 5.0, 29), Color(1, 1, 1, 0.07), 5)
		if has_icon:
			c.icon(row.icon, x + 4.0, y + 3.0, 1.0, 23.0)
		c.text(fit(c, row.name, text_w, 13), name_x, y - 2.0, text_w, "left", INK, 13, 19)
		c.text(fit(c, _meta(row), text_w, 11), name_x, y + 13.0, text_w, "left", color, 11, 15)
	if more > 0:
		c.text("+%d" % more, WIDTH - 37.0, y + 3.0, 28, "right", color, 13, 24)


func _paint_detail(c: XMVCanvas) -> void:
	if battler == null:
		return
	var w := DETAIL_W
	var all := XBossStatus.entries(battler)
	var bad := all.filter(func(r): return r.kind == "Debuff").size()
	var good := all.filter(func(r): return r.kind == "Buff").size()
	_frame_box(c, w, DETAIL_H, false)
	var title_w := maxf(80.0, w - 256.0)
	var title := fit(c, XBossStatus.clean(battler.display_name()), title_w, 18)
	c.text(title, 16, 7, title_w, "left", name_ink(title), 18, 28)
	_attributes(c, w - 231.0, 7.0, 178.0, 28.0)
	c.text("×", w - 42.0, 7, 27, "center", BLUE, 17, 28)
	var bad_lbl := "减益" if (XTianqi.active(XState.current) and XSideStatus.TIANQI_DEBUFF_TAB) else "异常"
	var tabs := [["Debuff", "%s %d" % [bad_lbl, bad], BAD], ["Buff", "增益 %d" % good, GOOD], ["All", "全部 %d" % all.size(), BLUE]]
	if six_tab_on():
		tabs.append(["Six", "六维", BLUE])
	var tw := (w - 24.0) / tabs.size()
	for i in tabs.size():
		var x := 12.0 + i * tw
		var on: bool = filter == tabs[i][0]
		if on:
			_round(c, Rect2(x, 43, tw - 4.0, 28), Color(160 / 255.0, 230 / 255.0, 235 / 255.0, 0.25), 5)
		c.text(tabs[i][1], x, 43, tw - 4.0, "center", tabs[i][2] if on else MUTED, 14, 28)
	if filter == "Six" and six_tab_on():
		_paint_six(c)
		return
	var list := rows()
	var picked = null
	for r in list:
		if selected != null and str(r.id) == str(selected):
			picked = r
	if picked != null:
		_paint_selected(c, picked)
		return
	if list.is_empty():
		var tip := ("当前没有减益" if (XTianqi.active(XState.current) and XSideStatus.TIANQI_DEBUFF_TAB) else "当前没有异常状态") if filter == "Debuff" else ("当前没有增益状态" if filter == "Buff" else "当前没有状态")
		c.text(tip, 16, BODY_Y + 28.0, w - 32.0, "center", MUTED, 16, 28)
	var start := page * page_size()
	for i in page_size():
		if start + i >= list.size():
			break
		var row: Dictionary = list[start + i]
		var y := BODY_Y + i * CARD_HEIGHT
		var color := BAD if row.kind == "Debuff" else GOOD
		_round(c, Rect2(12, y, w - 24.0, CARD_HEIGHT - 6.0), Color(1, 1, 1, 0.05), 7)
		c.draw_rect(Rect2(12, y + 8.0, 2, CARD_HEIGHT - 22.0), color)
		if row.icon != 0:
			c.icon(row.icon, 22, y + 9.0, 1.0, 27.0)
		var x := 58.0 if row.icon != 0 else 24.0
		c.text(fit(c, row.name, w - x - 122.0, 16), x, y + 2.0, w - x - 122.0, "left", INK, 16, 26)
		c.text(fit(c, _meta(row), 110.0, 12), w - 125.0, y + 2.0, 109, "right", color, 12, 22)
		c.text(fit(c, str(row.description).replace("\n", " "), w - 48.0, 14), 24, y + 29.0, w - 48.0, "left", MUTED, 14, 25)
	_footer(c, page, maxi(1, ceili(list.size() / float(page_size()))), "")


## 【T279】「六维」页签：左边雷达（六角名＋档位），右边战商档名与一句话、控制抗性或「免疫停手控制」。不画战力
const SIX_CENTER := Vector2(150, 222)
const SIX_R := 78.0
const SIX_TEXT_X := 272.0


func _paint_six(c: XMVCanvas) -> void:
	var sm := six_summary()
	if sm.is_empty():
		return
	XSkinSixDimRadar.paint(c, SIX_CENTER, SIX_R, sm.six, {"font": XUI.font(), "text": INK, "dim": MUTED, "line": EDGE, "gold": BLUE, "fs": 14})
	var tw := DETAIL_W - SIX_TEXT_X - 14.0
	c.text(str(sm.tier_line), SIX_TEXT_X, BODY_Y + 8.0, tw, "left", BLUE, 17, 26)
	var y := BODY_Y + 40.0
	for ln in wrap_text(c, str(sm.wit_hint), tw, 14):
		c.text(ln, SIX_TEXT_X, y, tw, "left", MUTED, 14, 22)
		y += 22.0
	c.text(str(sm.control_line), SIX_TEXT_X, y + 12.0, tw, "left", GOOD if sm.immune else INK, 15, 24)


## CodexElements.drawAttributes：「敌人属性：」＋元素名，总宽超出时字号按比例缩
func _attributes(c: XMVCanvas, x: float, y: float, width: float, height: float) -> void:
	var prof := _tq_profile()
	if not prof.is_empty():
		var head := "[P%d] " % int(prof.phase) if str(prof.get("source", "")) == "knight" and int(prof.get("phase", 0)) > 0 else ""
		var text := head + XTianqiElements.format_profile_line(prof)
		c.text(fit(c, text, width, 13), x, y, width, "left", Color("#9be4ff"), 13, height)
		return
	var names: Array = XDamage.elements_data().get("names", [])
	var parts := [["敌人属性：", INK]]
	var ids := XDamage.affinity(battler)
	if ids.is_empty():
		parts.append(["无属性", Color(XPowerStrip.ELEMENT_COLORS[0])])
	for i in ids.size():
		if i > 0:
			parts.append(["／", INK])
		var e: int = ids[i]
		parts.append([str(names[e]) if e < names.size() else "无属性", Color(XPowerStrip.ELEMENT_COLORS[e] if e < XPowerStrip.ELEMENT_COLORS.size() else XPowerStrip.ELEMENT_COLORS[0])])
	var total := 0.0
	for p in parts:
		total += c.text_width(p[0], 14)
	var fs := 14 if total <= width else int(roundf(14.0 * width / total))
	for p in parts:
		var pw := c.text_width(p[0], fs)
		c.text(p[0], x, y, pw + 1.0, "left", p[1], fs, height)
		x += pw


func _paint_selected(c: XMVCanvas, row: Dictionary) -> void:
	var w := DETAIL_W
	var color := BAD if row.kind == "Debuff" else GOOD
	_round(c, Rect2(12, BODY_Y, w - 24.0, 58), Color(1, 1, 1, 0.07), 7)
	if row.icon != 0:
		c.icon(row.icon, 22, BODY_Y + 12.0, 1.0, 30.0)
	var x := 63.0 if row.icon != 0 else 23.0
	var names := wrap_text(c, row.name, w - x - 20.0, 18)
	for i in mini(names.size(), 2):
		c.text(names[i], x, BODY_Y + 3.0 + i * 22.0, w - x - 20.0, "left", INK, 18, 23)
	c.text(_meta(row), 23, BODY_Y + 62.0, w - 46.0, "left", color, 13, 22)
	var lines := wrap_text(c, str(row.description), w - 44.0, 16)
	var start := BODY_Y + 94.0
	var per := maxi(1, floori((DETAIL_H - FOOTER_HEIGHT - start - 8.0) / 24.0))
	var pages := maxi(1, ceili(lines.size() / float(per)))
	description_page = clampi(description_page, 0, pages - 1)
	for i in per:
		var at := description_page * per + i
		if at >= lines.size():
			break
		c.text(lines[at], 22, start + i * 24.0, w - 44.0, "left", INK, 16, 24)
	_footer(c, description_page, pages, "返回列表")


func _footer(c: XMVCanvas, at: int, pages: int, middle: String) -> void:
	var w := DETAIL_W
	var y := DETAIL_H - FOOTER_HEIGHT
	c.draw_rect(Rect2(13, y, w - 26.0, 1), EDGE)
	c.text("‹ 上一页", 15, y + 3.0, 82, "left", BLUE if at > 0 else DIM, 13, 28)
	c.text(("%s  " % middle if middle != "" else "") + "%d / %d" % [at + 1, pages], 98, y + 3.0, w - 196.0, "center", MUTED, 13, 28)
	c.text("下一页 ›", w - 97.0, y + 3.0, 82, "right", BLUE if at < pages - 1 else DIM, 13, 28)
