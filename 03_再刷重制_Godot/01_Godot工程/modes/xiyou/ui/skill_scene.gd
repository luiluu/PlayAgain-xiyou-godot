class_name XSkillScene
extends Control
## 主菜单「技能」：Scene_Skill（YEP_SkillCore＋YEP_X_SkillCooldowns＋HelpExtend 说明卡），按正式 v0.24 运行时复现
## （参照 原版参照/claude_skill_00、claude_skill_01_list）。
## - 背景同主菜单，窗口不透明度 30。技能类型 (0,0,240,172)：角色的技能类型（特性 41，编号升序）居中，可见 4 行；
##   状态 (240,0,1040,172)：Window_SkillStatus（与装备页同一画法 XMenu.paint_actor_status，战力写 XPower.status_text「战力 N」）；
##   列表 (0,172,1280,548)：两列（宽 602、间距 48）、行高 36；图标＋名字（品质/ici 色）＋右侧 YEP 消耗（字号 20、TP/MP 图标），
##   冷却/预热写「nCD」「nWU」；不能用的（战斗专用、消耗不足）半透明。类型阶段列表只显示、无光标。
## - 说明卡（XHelpCard）跟着列表选中项：Sprite_ItemHelp.updatePos 用不含内边距的行矩形（行右 −4、行底 −4，再 x<900 右移 52、y<220 下移 32）。
## - 操作：类型确定 → 列表；列表确定：能用的打开选人（Window_MenuActor，全体技能全选），不能用蜂鸣；选人确定用技能（付消耗、
##   效果同物品，使用技能音），留在选人；Q/E（上一页/下一页）换角色；取消逐层返回主菜单。

signal closed

const TYPE_RECT := Rect2(0, 0, 240, 172)
const STATUS_RECT := Rect2(240, 0, 1040, 172)
const LIST_RECT := Rect2(0, 172, 1280, 548)
const ACTOR_RECT := Rect2(0, 0, 1280, 720)
const SECRET_RECT := Rect2(260, 200, 760, 310)
const LH := 36.0
const COL_W := 602.0
const SPACING := 48.0
const TYPE_ROWS := 4
const ACTOR_ROWS := 4
const ACTOR_ROW_H := 173.0
const COST_SIZE := 20

var actor_index := 0
var mode := "type"            # type / list / actor
var type_index := 0
var type_top := 0
var index := 0
var top := 0
var actor_pick := 0
## 用了带公共事件（效果 44）的技能：菜单整个关掉回地图执行（Scene_ItemBase.checkCommonEvent，主菜单读它）
var to_map := false
## 菜单里用了会回地图执行、但重制还没有对应画面的技能（先保持不可用、蜂鸣，免得点了关菜单却什么都不发生）。
## 璇「星谱」10349（CE9015 CodexXuan.openStarchart()）xuan1 起有了星谱页（ui/xuan_chart_page.gd），目前没有这样的技能
const MENU_UNBUILT := []
var actor_top := 0
var type_win: XMVWindow
var status_win: XMVWindow
var list_win: XMVWindow
var actor_win: XMVWindow
var secret_win: XMVWindow
var secret_spec: Dictionary = {}
var secret_pick := 0
var _free_pick_touched: Dictionary = {}
var help_card: XHelpCard
var logic: XBattleLogic
## T893：技能页类别筛选（""＝全部；D516 拆成档次 category_filter 与用途 role_filter，两组可叠加，西游档恒空）
var category_filter := ""
var role_filter := ""
## 新界面（天启篇，XUiSkin.on() 时）：同一套状态换成模板页布局画（XSkinSkillPage）；关着时为 null，旧页一行不变
var skin: XSkinSkillPage


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	logic = XBattleLogic.new()
	logic.state = XState.current
	type_win = XMVWindow.make(self, TYPE_RECT, XUI.MENU_WINDOW_OPACITY, _paint_types)
	status_win = XMVWindow.make(self, STATUS_RECT, XUI.MENU_WINDOW_OPACITY, _paint_status)
	list_win = XMVWindow.make(self, LIST_RECT, XUI.MENU_WINDOW_OPACITY, _paint_list)
	actor_win = XMVWindow.make(self, ACTOR_RECT, XUI.MENU_WINDOW_OPACITY, _paint_actors)
	secret_win = XMVWindow.make(self, SECRET_RECT, 235, _paint_secret_confirm)
	secret_win.visible = false
	for w in [type_win, list_win, actor_win, secret_win]:
		w.canvas.blink = true
	help_card = XHelpCard.new()
	add_child(help_card)
	move_child(secret_win, get_child_count() - 1)
	if XUiSkin.on():
		skin = XSkinSkillPage.new(self)
		add_child(skin)
	_refresh()


func actor() -> XActor:
	var s := XState.current
	actor_index = clampi(actor_index, 0, s.party.size() - 1)
	return s.actor(s.party[actor_index])


## Window_SkillType.makeCommandList：addedSkillTypes 升序；技能类型 3（呼吸法）一律不列（installNativeYomiJingliuRuntime 的 addCommand 包装）；167～177 与流萤 179 再补「功法」6（menu_page_types）
func types() -> Array:
	var forced = XActorModules.menu_skill_types(actor())  # 渡鸦／宿傩／饿狼 addedSkillTypes 包装
	if forced != null:
		forced.sort()
		return XActorModules.menu_page_types(int(actor().actor_id), XActorModules.visible_skill_types(forced))
	var ids := []
	for t in actor().all_traits():
		if int(t.code) == 41 and not ids.has(int(t.dataId)):
			ids.append(int(t.dataId))
	ids.sort()
	return XActorModules.menu_page_types(int(actor().actor_id), XActorModules.visible_skill_types(ids))


func type_name(id: int) -> String:
	var names: Array = XDB.system().get("skillTypes", [])
	return str(names[id]) if id >= 0 and id < names.size() else ""


func raw_entries() -> Array:
	var list := types()
	if list.is_empty():
		return []
	var st: int = list[clampi(type_index, 0, list.size() - 1)]
	var a := actor()
	var out: Array = a.skills().filter(func(s): return int(s.get("stypeId", 0)) == st and not XTianqiSkills.is_shell(int(s.get("id", 0))) and not XQilinxing.hide_in_skill_list(a, s))
	if XTianqiReid.own(a):
		out = out.map(func(s): return XTianqiReid.menu_skill(a, s))  # T915：那一行跟着起手道走
	if XTianqiSecrets.is_secret_stype(st):
		out.append_array(XTianqiSecrets.sealed_entries_for_stype(a, st))
	return out


func entries() -> Array:
	var out := raw_entries()
	if (category_filter != "" or role_filter != "") and skin != null and XTianqiSkillCategory.on():
		out = XTianqiSkillCategory.filter_skills(actor(), out, category_filter, role_filter)
	return out


func set_category_filter(cat: String) -> void:
	if cat == "":
		if category_filter == "" and role_filter == "":
			return
		category_filter = ""
		role_filter = ""
	elif cat in ["heal", "revive", "support"]:
		role_filter = cat
		category_filter = ""
	else:
		category_filter = cat
		role_filter = ""
	index = 0
	top = 0
	_refresh()


## D516：档次与用途两组各自独立切换并支持叠加筛选；传 "" 清空两组
func toggle_skill_filter(group: String, key: String) -> void:
	if key == "":
		category_filter = ""
		role_filter = ""
	elif group == "role":
		role_filter = "" if role_filter == key else key
	else:
		category_filter = "" if category_filter == key else key
	index = 0
	top = 0
	_refresh()


func current() -> Dictionary:
	var list := entries()
	return list[index] if index >= 0 and index < list.size() else {}


## Game_BattlerBase.canUse（地图上）：场合为「随时」或「菜单」，且满足消耗/武器/冷却
## （XBattleLogic.can_use 按战斗中只认场合 0、1；菜单场合 2 的技能如屠苏「器谱」照「随时」交给它判其余条件，tusu7）
func usable(skill: Dictionary) -> bool:
	if skill.is_empty() or not int(skill.get("occasion", 0)) in [0, 2]:
		return false
	if int(skill.get("id", 0)) in MENU_UNBUILT:
		return false
	var s := skill
	if int(skill.occasion) == 2:
		s = skill.duplicate()
		s.occasion = 0
	return logic.can_use(actor(), s)


func _list_rows() -> int:
	return floori((LIST_RECT.size.y - XMVWindow.PADDING * 2) / LH)


## 只读窗口（O-673，T545 安卓技能页卡顿；沿用 O-348 的机制）：列表每行算消耗要读 4 次左右能力值，每读一次都把角色整张技能表重建一遍
## （param_base → passive_values → skills()），学的被动越多越卡。刷新、画列表／状态／类型／选人、新皮肤 sync 都只读不写，
## 整段包一个窗口，技能表、能力值只算一次；窗口里一有写入照旧当场作废。回退：PAGE_READ_MEMO = false（每次现算，同原来）。
## 包法是「外壳开窗 → 调 *_now → 关窗」：里面中途出错返回，窗口照样关上。用技能、封印等写操作都在窗口外。
static var PAGE_READ_MEMO := true


static func read_only(f: Callable) -> void:
	if not PAGE_READ_MEMO:
		f.call()
		return
	XActor.read_begin()
	f.call()
	XActor.read_end()


func _refresh() -> void:
	read_only(_refresh_now)


func _refresh_now() -> void:
	var n_types := types().size()
	type_win.up_arrow = type_top > 0
	type_win.down_arrow = type_top < n_types - TYPE_ROWS
	var rows_total := ceili(entries().size() / 2.0)
	list_win.up_arrow = top > 0
	list_win.down_arrow = top < rows_total - _list_rows()
	var actor_mode := mode == "actor"
	for w in [type_win, status_win, list_win]:
		w.visible = not actor_mode
	actor_win.visible = actor_mode
	actor_win.up_arrow = actor_top > 0
	actor_win.down_arrow = actor_top + ACTOR_ROWS < XState.current.members().size()
	secret_win.visible = mode == "secret_confirm" and skin == null
	for w in [type_win, status_win, list_win, actor_win, secret_win]:
		w.refresh()
	_update_help()
	if skin != null:
		skin.sync()


func _update_help() -> void:
	if mode != "list" or current().is_empty():
		help_card.show_for({})
		return
	XHelpCard.scene_actor = actor()  # 黑闪说明卡读 scene._actor
	help_card.show_for(XGrowthHelp.skill_view(current(), actor()))  # 心钢 Window_SkillList.updateHelp 包装（巨人吞噬）
	var soul := XRaven.ledger_help(actor(), current())
	if not soul.is_empty():
		_paint_text(soul)
	var row := index / 2 - top
	var col := index % 2
	# 两列列表：O-008 的贴边放法会盖住另一列，这里一律用正式位置
	help_card.place_original(Rect2(LIST_RECT.position.x + col * (COL_W + SPACING), LIST_RECT.position.y + row * LH, COL_W, LH))


## 说明卡整个换成几行字（原版 _helpWindow.setText），字号同本项目说明卡的其它行（O-007）
func _paint_text(lines: Array) -> void:
	var card := help_card
	card.rows = lines.map(func(t): return [str(t), XHelpCard.OTHER_SIZE, "#ffffff", false, 0])
	card.quality = 0
	var layout := XHelpCard.layout(card.rows, card.min_font, card.card_width)
	card._lines = layout.lines
	card.size = Vector2(card.card_width, layout.height)
	card.frame.position = Vector2(-10, -10)
	card.frame.size = card.size + Vector2(20, 20)
	card.canvas.size = card.size
	card.visible = true
	card.frame.queue_redraw()
	card.canvas.queue_redraw()


# ---- 绘制 ----
func _paint_types(c: XMVCanvas) -> void:
	read_only(_paint_types_now.bind(c))


func _paint_types_now(c: XMVCanvas) -> void:
	var list := types()
	for i in range(type_top, mini(type_top + TYPE_ROWS, list.size())):
		var y := (i - type_top) * LH
		if i == type_index:
			c.cursor(Rect2(0, y, c.size.x, LH), mode == "type")
		c.text(type_name(list[i]), 6, y, c.size.x - 12, "center")


func _paint_status(c: XMVCanvas) -> void:
	read_only(_paint_status_now.bind(c))


func _paint_status_now(c: XMVCanvas) -> void:
	var a := actor()
	c.face(str(a.data().get("faceName", "")), int(a.data().get("faceIndex", 0)), 0, 0, 144, c.size.y)
	XMenu.paint_actor_status(c, a, 158, 0, c.size.x - 158 - 6, LH, XPower.status_text(a))
	var slot_txt := XTianqiSecrets.ui_slot_text(a)
	if not slot_txt.is_empty():
		c.text(slot_txt, 314, 0, c.size.x - 320, "right", XUI.text_color(17), 22, LH)


func _paint_list(c: XMVCanvas) -> void:
	read_only(_paint_list_now.bind(c))


func _paint_list_now(c: XMVCanvas) -> void:
	var list := entries()
	var a := actor()
	for i in range(top * 2, mini((top + _list_rows()) * 2, list.size())):
		var x := (i % 2) * (COL_W + SPACING)
		var y := (i / 2 - top) * LH
		if mode == "list" and i == index:
			c.cursor(Rect2(x, y, COL_W, LH))
		var s: Dictionary = list[i]
		var sm := XTianqiSecrets.ui_row_meta(a, s)
		var sealed := bool(sm.get("sealed", false))
		var alpha := XUI.DIM.a if sealed else (1.0 if usable(s) else XUI.DIM.a)
		var w := COL_W - 6.0
		var name_w := w - c.text_width("000")
		_paint_mastery_gauge(c, a, s, x, y, name_w, alpha)
		if int(s.get("iconIndex", 0)) > 0:
			c.icon(int(s.iconIndex), x + 2, y + 2, alpha)
		c.text(XTianqiSkillText.prefix(a, int(s.id), str(s.name)) + str(s.name), x + 36, y, name_w - 36, "left", XQuality.list_color(s), XUI.FONT_SIZE, LH, alpha)
		_paint_mastery_level(c, a, s, x, y, alpha)
		var dw := w
		var costs := _costs(a, s)
		if costs.is_empty() and sm.has("old_badge"):
			var bc := XUI.text_color(18) if sealed else XUI.text_color(17)
			c.text(str(sm.old_badge), x, y, dw, "right", bc, COST_SIZE, LH, 1.0 if sealed else 0.9)
		for cost in costs:
			if int(cost.get("icon", 0)) > 0:
				c.icon(int(cost.icon), x + dw - 32, y + 2, alpha)
				dw -= 34
			var fs := int(cost.get("size", COST_SIZE))  # 自定义消耗文字是窗口标准字号
			c.text(str(cost.text), x, y, dw, "right", cost.get("color", XUI.TEXT), fs, LH, alpha)
			dw -= c.text_width(str(cost.text), fs) + 5


## YEP_SkillMasteryLevels 包过的 Window_Base.drawItemName（菜单技能窗有 _actor；战斗技能窗被 Olivia_SideBattleUI 整个换掉，不画）：
## 量条在名字之前画——上限 >0 且等级 >0（Show Level 0 关）才画；x 从图标后 (x+36) 起、宽 名字宽−36，高 10、贴行底上 2（y+24）；
## 底 gaugeBackColor（字色 19）铺满，再按 本级已用÷本级所需（满级 1）从字色 6 到 10 渐变（Gauge Outline 关）
func _paint_mastery_gauge(c: XMVCanvas, a: XActor, s: Dictionary, x: float, y: float, width: float, alpha: float) -> void:
	var id := int(s.get("id", 0))
	if a == null or id <= 0 or XSkillMastery.max_level(id) <= 0 or a.skillMasteryLevelOf(id) <= 0:  # 原版 skillMasteryLevel(skill) 读包装后的
		return
	var gh := float(XDB.plugin("YEP_SkillMasteryLevels").get("Gauge Height", "10"))
	var gx := x + 36.0
	var gw := width - 36.0
	var gy := y + LH - gh - 2.0
	c.fill_rect(Rect2(gx, gy, gw, gh), Color(XUI.text_color(19), alpha))
	var fw := floorf(gw * XSkillMastery.rate(a, id))
	if fw > 0.0:
		c.gradient(Rect2(gx, gy, fw, gh), Color(XUI.text_color(6), alpha), Color(XUI.text_color(10), alpha))


## Yanfly.Util.toGroup(level)：正式版 Digit Grouping 开着，1000 级起带千位逗号（LV.1,000；审查第 22 期 P3-2）
static func mastery_level_text(lv: int) -> String:
	return XMenu._group(lv)


## 名字之后在图标格里写「LV.n」：(x+2, y−8)、宽 32、右对齐、15 号、字色 29；0 级不写
func _paint_mastery_level(c: XMVCanvas, a: XActor, s: Dictionary, x: float, y: float, alpha: float) -> void:
	var id := int(s.get("id", 0))
	var lv := a.skillMasteryLevelOf(id) if a != null and id > 0 else 0
	if lv <= 0:
		return
	c.text(str(XDB.plugin("YEP_SkillMasteryLevels").get("Text Format", "LV.%1")).replace("%1", mastery_level_text(lv)), x + 2, y - 8, 32, "right",
		XUI.text_color(29), 15, LH, alpha)


## YEP_SkillCore drawSkillCost / YEP_X_SkillCooldowns：预热、冷却优先，否则 TP、MP、HP 由右往左（HP 色 18、图标 1266）
func _costs(a: XActor, s: Dictionary) -> Array:
	var wu := int(ceilf(float(a.warmups.get(int(s.id), 0))))
	var cd := int(ceilf(float(a.cooldowns.get(int(s.id), 0))))
	if wu > 0:
		return [{"text": "%dWU" % wu, "color": XUI.text_color(4), "icon": 1045}]
	if cd > 0:
		return [{"text": "%dCD" % cd, "color": XUI.text_color(6), "icon": 1045}]
	var out := XBattleLogic.item_cost_rows(s)
	var c := logic.skill_cost(a, s)
	if c.tp > 0:
		out.append({"text": "%sTP" % XMenu._group(c.tp), "color": XUI.text_color(29), "icon": 1268})
	if c.mp > 0:
		out.append({"text": "%sMP" % XXiyouNumber.grouped(c.mp), "color": XUI.text_color(23), "icon": 1269})
	var hp := XBattleLogic.skill_hp_cost(a, s)
	if hp > 0:
		out.append({"text": "%sHP" % XXiyouNumber.grouped(hp), "color": XUI.text_color(18), "icon": 1266})
	var custom := custom_cost_row(s, XUI.FONT_SIZE)
	if not custom.is_empty():
		out.append(custom)
	return out


## YEP_SkillCore <Custom Cost Display>：两行标签之间的各行直接相连成 customCostText（v0.28 起插件就开着，重制原先漏了，补缺不设开关）；
## 流萤 10623 完全燃烧三阶起清空（installLiuyingRuntime L.refreshText，新源行为，随流萤）
static func custom_cost_text(s: Dictionary) -> String:
	if int(s.get("id", 0)) == XLiuying.RANSHAO and XLiuyingHelp.rank_now() >= 3:
		return ""
	var out := ""
	var on := false
	var open := RegEx.create_from_string("(?i)<(?:CUSTOM COST DISPLAY|custom display cost)>")
	var close := RegEx.create_from_string("(?i)</(?:CUSTOM COST DISPLAY|custom display cost)>")
	for line in str(s.get("note", "")).split("\n"):
		if open.search(line) != null:
			on = true
		elif close.search(line) != null:
			on = false
		elif on:
			out += line
	return out


## drawCustomDisplayCost：TP／MP／HP 之后、ItemCost 等其它消耗之前，drawTextEx（resetFontSettings：窗口标准字号，颜色按 \c[n]），
## 右对齐，之后留 SCCCostPadding 5。数据里只有整段一种颜色的写法，按第一段有字的颜色画一整段（别的转义码去掉）。
static func custom_cost_row(s: Dictionary, size: int) -> Dictionary:
	var raw := custom_cost_text(s)
	if raw == "":
		return {}
	var color := XUI.text_color(0)
	var plain := ""
	var code := RegEx.create_from_string("(?i)\\\\c\\[(\\d+)\\]|\\\\[A-Za-z]+(?:\\[[^\\]]*\\])?")
	var at := 0
	var cur := color
	var picked := false
	for m in code.search_all(raw):
		var seg := raw.substr(at, m.get_start() - at)
		if seg != "" and not picked:
			color = cur
			picked = true
		plain += seg
		if m.get_string(1) != "":
			cur = XUI.text_color(int(m.get_string(1)))
		at = m.get_end()
	var tail := raw.substr(at)
	if tail != "" and not picked:
		color = cur
	plain += tail
	return {} if plain == "" else {"text": plain, "color": color, "size": size}


func _paint_actors(c: XMVCanvas) -> void:
	read_only(_paint_actors_now.bind(c))


func _paint_actors_now(c: XMVCanvas) -> void:
	var members := XState.current.members()
	var all := int(current().get("scope", 0)) in [8, 10]
	for i in range(actor_top, mini(actor_top + ACTOR_ROWS, members.size())):
		var y := (i - actor_top) * ACTOR_ROW_H
		if all or i == actor_pick:
			c.cursor(Rect2(0, y, c.size.x, ACTOR_ROW_H))
		var m: XActor = members[i]
		c.face(str(m.data().get("faceName", "")), int(m.data().get("faceIndex", 0)), 1, y + floorf((ACTOR_ROW_H - 144.0) / 2.0))
		c.text(m.display_name(), 158, y, 168)
		var lv_w := c.text_width("Lv")
		c.text("Lv", 158, y + LH, lv_w, "left", XUI.SYSTEM)
		c.text(XMenu._group(m.level), 158 + lv_w, y + LH, c.text_width(XMenu._group(m.max_level())), "right")
		var gx := 314.0
		var gw := c.size.x - gx - 12.0
		XItemScene._current_max(c, "HP", m.hp, m.mhp, gx, y + LH, gw, "hp")
		XItemScene._current_max(c, "MP", m.mp, m.mmp, gx, y + LH * 2, gw, "mp")


func _paint_secret_confirm(c: XMVCanvas) -> void:
	if secret_spec.is_empty():
		return
	var w := c.size.x - 16.0
	c.text(str(secret_spec.get("title", "")), 8, 4, w, "left", XUI.text_color(17), 26, LH)
	var body := str(secret_spec.get("body", ""))
	var y := LH + 12.0
	var line := ""
	for ch in body:
		if c.text_width(line + ch, 21) > w and not line.is_empty():
			c.text(line, 8, y, w, "left", XUI.TEXT, 21, 30.0)
			y += 30.0
			line = ch
		else:
			line += ch
	if not line.is_empty():
		c.text(line, 8, y, w, "left", XUI.TEXT, 21, 30.0)
	var btns: Array = secret_spec.get("buttons", [])
	var by := c.size.y - LH - 8.0
	var n := maxi(btns.size(), 1)
	var bw := (c.size.x - 16.0 - (n - 1) * 12.0) / float(n)
	for i in btns.size():
		var bx := 8.0 + i * (bw + 12.0)
		var b: Dictionary = btns[i]
		if i == secret_pick:
			c.cursor(Rect2(bx, by, bw, LH))
		var alpha := XUI.DIM.a if bool(b.get("disabled", false)) else 1.0
		c.text(str(b.get("text", "")), bx, by, bw, "center", XUI.TEXT, 22, LH, alpha)


func open_secret_confirm() -> bool:
	var sk := current()
	var spec := XTianqiSecrets.ui_confirm_spec(XState.current, actor(), sk)
	if spec.is_empty():
		return false
	secret_spec = spec
	var btns: Array = spec.get("buttons", [])
	secret_pick = maxi(btns.size() - 1, 0) if bool(spec.get("danger", false)) else 0
	mode = "secret_confirm"
	help_card.show_for({})
	XSound.system(1)
	_refresh()
	return true


func close_secret_confirm() -> void:
	secret_spec = {}
	mode = "list"
	_refresh()


func confirm_secret_choice(choice: int) -> void:
	var btns: Array = secret_spec.get("buttons", [])
	if choice < 0 or choice >= btns.size():
		close_secret_confirm()
		return
	var btn: Dictionary = btns[choice]
	var action := str(btn.get("action", "cancel"))
	if action == "cancel":
		XSound.system(2)
		close_secret_confirm()
		return
	var a := actor()
	var had_free := action in ["seal", "unseal"] and XTianqiSecrets.has_free_pick(a, XState.current)
	var sid := int(secret_spec.get("skill_id", 0))
	if not XTianqiSecrets.ui_exec_action(XState.current, a, action, sid):
		return
	if had_free:
		_free_pick_touched[a.actor_id] = true
	elif action == "finish_free":
		_free_pick_touched.erase(a.actor_id)
	secret_spec = {}
	mode = "list"
	index = clampi(index, 0, maxi(0, entries().size() - 1))
	_refresh()


func _finish_touched_free_picks(only_actor_id := 0) -> void:
	var s := XState.current
	if s == null or _free_pick_touched.is_empty():
		return
	if only_actor_id > 0:
		if _free_pick_touched.has(only_actor_id):
			_free_pick_touched.erase(only_actor_id)
			var a := s.actor(only_actor_id)
			if a != null:
				XTianqiSecrets.finish_free_pick(s, a)
		return
	for aid in _free_pick_touched.keys():
		var a := s.actor(int(aid))
		if a != null:
			XTianqiSecrets.finish_free_pick(s, a)
	_free_pick_touched.clear()


# ---- 操作 ----
func ok() -> void:
	match mode:
		"type":
			if types().is_empty():
				XSound.system(3)
				return
			XSound.system(1)
			mode = "list"
			index = clampi(index, 0, maxi(0, entries().size() - 1))
		"list":
			if not usable(current()):
				if XTianqiSecrets.is_entry_manageable(actor(), current()):
					open_secret_confirm()
					return
				XSound.system(3)
				return
			XSound.system(1)
			if not _for_friend(current()):
				use_skill()  # Scene_Skill.determineItem：不是对我方的（器谱这类 scope 0）不选人，直接用、留在列表
				_refresh()  # Scene_Skill.useItem 之后刷新状态窗（MP）与列表可用灰显
				return
			mode = "actor"
			actor_pick = 0
			actor_top = 0
		"actor":
			use_skill()
		"secret_confirm":
			confirm_secret_choice(secret_pick)
			return
	_refresh()


func cancel() -> void:
	XSound.system(2)
	match mode:
		"type":
			_finish_touched_free_picks()
			help_card.show_for({})
			closed.emit()
			return
		"list":
			mode = "type"
		"actor":
			mode = "list"
		"secret_confirm":
			secret_spec = {}
			mode = "list"
	_refresh()


## Scene_Skill.useItem：付消耗、使用技能音，效果同物品（Game_Action.apply 的效果栏）；对象无效时蜂鸣
func use_skill() -> void:
	var s := current()
	if int(s.get("id", 0)) == XActor.AFFIX_ABSORB_SKILL:
		open_absorb()  # installIntegratedV029Runtime 的 Scene_Skill.useItem 包装：不付消耗，打开专武·特效吸取
		return
	if int(s.get("id", 0)) == XTianqiReid.RESOLVE and XTianqiReid.own(actor()):  # T915：点「决心」换起手道，不付消耗
		XToast.show_text("起手之道已切为「%s」" % XTianqiReid.cycle_start(XState.current), true)
		XSound.system(23)
		_refresh()
		return
	var a := actor()
	var members := XState.current.members()
	var friend := _for_friend(s)
	var targets: Array = members if int(s.get("scope", 0)) in [8, 10] else ([a] if int(s.get("scope", 0)) == 11 else [members[clampi(actor_pick, 0, members.size() - 1)]])
	var dead_ok := int(s.get("scope", 0)) in [9, 10]
	targets = targets.filter(func(t): return t.is_dead() == dead_ok) if friend else []
	if not usable(s) or (friend and targets.is_empty()):
		XSound.system(3)
		return
	XSound.system(23)
	var c := logic.skill_cost(a, s)
	a.mp -= c.mp
	a.tp -= c.tp
	logic.pay_hp(a, s)
	logic.pay_items(a, s)
	for t in targets:
		for e in s.get("effects", []):
			logic._effect(a, t, e, {"skill": s, "hp": 0.0, "mp": 0.0, "added": [], "removed": []})
	# Game_Action.applyGlobal 预约公共事件（效果 44），checkCommonEvent 有预约就回地图
	for e in s.get("effects", []):
		if int(e.code) == 44:
			XState.current.reserve_common_event(int(e.dataId))
	if XState.current.peek_common_event() > 0:
		_finish_touched_free_picks()
		to_map = true
		closed.emit()


## CodexAbyssMerchant.openAbsorb：商人界面开着时不开；吸取页盖在技能页上，关掉回到技能列表
var absorb_page: Control = null
func open_absorb() -> void:
	if XAbyssMerchant.active or absorb_page != null:
		return
	XAbyssMerchant.active = true
	help_card.show_for({})
	var page := XMerchant29Page.new()
	page.mode = "absorb"
	page.absorb_actor_id = actor().actor_id
	absorb_page = page
	add_child(page)
	await page.closed
	page.queue_free()
	absorb_page = null
	XAbyssMerchant.active = false
	_refresh()


## Game_Action.isForFriend：scope 7～11
static func _for_friend(s: Dictionary) -> bool:
	return int(s.get("scope", 0)) in [7, 8, 9, 10, 11]


## Scene_MenuBase.nextActor/previousActor：换角色后回到类型窗
func change_actor(d: int) -> void:
	if mode in ["actor", "secret_confirm"]:
		return
	_finish_touched_free_picks(actor().actor_id)
	var n := XState.current.party.size()
	actor_index = (actor_index + d + n) % n
	XSound.system(0)
	mode = "type"
	type_index = 0
	type_top = 0
	category_filter = ""
	role_filter = ""
	index = 0
	top = 0
	_refresh()


func _move(d: int, horizontal: bool, wrap: bool) -> void:
	var before := [type_index, index, actor_pick, secret_pick]
	match mode:
		"type":
			if horizontal:
				return
			type_index = XMenu._move(type_index, d, types().size(), wrap)
			type_top = XMenu._scroll_to(type_index, type_top, TYPE_ROWS)
			category_filter = ""
			role_filter = ""
			index = 0
			top = 0
		"list":
			var n := entries().size()
			if n == 0:
				return
			if horizontal:
				# Window_Selectable.cursorRight/Left：两列时左右各移一格（首按可在行尾/行首换行）
				if d > 0 and (index < n - 1 or wrap):
					index = (index + 1) % n
				elif d < 0 and (index > 0 or wrap):
					index = (index - 1 + n) % n
			else:
				var j := index + d * 2
				if j < 0 or j >= n:
					if wrap:
						j = (j + n * 2) % (ceili(n / 2.0) * 2)
						if j >= n:
							j = n - 1
					else:
						j = index
				index = j
			top = XMenu._scroll_to(index / 2, top, _list_rows())
		"actor":
			if horizontal or int(current().get("scope", 0)) in [8, 10]:
				return
			actor_pick = XMenu._move(actor_pick, d, XState.current.members().size(), wrap)
			actor_top = XMenu._scroll_to(actor_pick, actor_top, ACTOR_ROWS)
		"secret_confirm":
			var bn: int = (secret_spec.get("buttons", []) as Array).size()
			if bn > 0:
				secret_pick = XMenu._move(secret_pick, d, bn, wrap)
	if before != [type_index, index, actor_pick, secret_pick]:
		XSound.system(0)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if absorb_page != null:
		return
	if skin != null and skin.input(event):
		XKeyMap.handled(self)
		return
	var key := event as InputEventKey
	var pressed := key != null and key.pressed and not key.echo
	if event.is_action_pressed("ui_cancel"):
		XKeyMap.handled(self)
		cancel()
	elif event.is_action_pressed("ui_accept"):
		XKeyMap.handled(self)
		ok()
	elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true):
		XKeyMap.handled(self)
		_move(1 if event.is_action_pressed("ui_down", true) else -1, false, not event.is_echo())
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_left", true):
		XKeyMap.handled(self)
		_move(1 if event.is_action_pressed("ui_right", true) else -1, true, not event.is_echo())
	elif mode in ["list", "actor"] and XMenu.page_dir(event) != 0:
		# 技能列表、选人窗不接管 pageup／pagedown（原版只有技能类型窗设了换角色）：走通用翻页
		XKeyMap.handled(self)
		_page(XMenu.page_dir(event))
	elif event.is_action_pressed("ui_page_up") or event.is_action_pressed("ui_page_down") or (pressed and key.physical_keycode in [KEY_Q, KEY_E]):
		XKeyMap.handled(self)
		change_actor(-1 if event.is_action_pressed("ui_page_up") or (pressed and key.physical_keycode == KEY_Q) else 1)


## 通用翻页：技能列表两列（页项数＝行数×2），选人窗一列；全体对象的技能（光标盖全队）不动
func _page(d: int) -> void:
	var before := [index, actor_pick]
	if mode == "list":
		var r := XMenu.page(top, index, entries().size(), _list_rows(), d, 2)
		top = r[0]
		index = r[1]
	elif mode == "actor" and not int(current().get("scope", 0)) in [8, 10]:
		var r := XMenu.page(actor_top, actor_pick, XState.current.members().size(), ACTOR_ROWS, d)
		actor_top = r[0]
		actor_pick = r[1]
	if before != [index, actor_pick]:
		XSound.system(0)
	_refresh()


## 滚轮（Window_Selectable.processWheel）：只滚当前活动窗口，光标不动
func _wheel(d: int) -> void:
	match mode:
		"type":
			type_top = XMenu.wheel(type_top, types().size(), TYPE_ROWS, d)
		"list":
			top = XMenu.wheel(top, entries().size(), _list_rows(), d, 2)
		"actor":
			actor_top = XMenu.wheel(actor_top, XState.current.members().size(), ACTOR_ROWS, d)
	_refresh()


func _gui_input(event: InputEvent) -> void:
	if absorb_page != null or not (event is InputEventMouseButton and event.pressed):
		return
	if skin != null:
		return   # 新布局的点击由各组件自己接（XSkinSkillPage）
	var wd := XMenu.wheel_dir(event)
	if wd != 0:
		accept_event()
		_wheel(wd)
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		cancel()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p: Vector2 = event.position
	var pad := Vector2(XMVWindow.PADDING, XMVWindow.PADDING)
	match mode:
		"type":
			if TYPE_RECT.grow(-XMVWindow.PADDING).has_point(p):
				var i := type_top + floori((p - TYPE_RECT.position - pad).y / LH)
				if i < types().size():
					if i == type_index:
						ok()
					else:
						type_index = i
						index = 0
						top = 0
						XSound.system(0)
						_refresh()
		"list":
			if LIST_RECT.grow(-XMVWindow.PADDING).has_point(p):
				var q: Vector2 = p - LIST_RECT.position - pad
				var col := 1 if q.x >= COL_W + SPACING / 2.0 else 0
				var i := (top + floori(q.y / LH)) * 2 + col
				if i < entries().size():
					if i == index:
						ok()
					else:
						index = i
						XSound.system(0)
						_refresh()
		"actor":
			if not ACTOR_RECT.grow(-XMVWindow.PADDING).has_point(p):
				return
			var row := floori((p - pad).y / ACTOR_ROW_H)
			var i := actor_top + row
			if row < ACTOR_ROWS and i < XState.current.members().size():
				if i == actor_pick:
					ok()
				else:
					actor_pick = i
					XSound.system(0)
					_refresh()
		"secret_confirm":
			if not SECRET_RECT.grow(-XMVWindow.PADDING).has_point(p):
				return
			var q: Vector2 = p - SECRET_RECT.position - pad
			var btns: Array = secret_spec.get("buttons", [])
			var inner_w := SECRET_RECT.size.x - XMVWindow.PADDING * 2.0
			var inner_h := SECRET_RECT.size.y - XMVWindow.PADDING * 2.0
			var by := inner_h - LH - 8.0
			if q.y >= by and q.y <= by + LH and not btns.is_empty():
				var bw := (inner_w - 16.0 - (btns.size() - 1) * 12.0) / float(btns.size())
				for bi in btns.size():
					var bx := 8.0 + bi * (bw + 12.0)
					if q.x >= bx and q.x <= bx + bw:
						if bi == secret_pick:
							confirm_secret_choice(bi)
						else:
							secret_pick = bi
							XSound.system(0)
							_refresh()
						break
