class_name XEquipScene
extends Control
## 装备页（Scene_Equip：YEP_EquipCore＋YEP_ItemCore 信息窗＋installCombatPowerRuntime 状态＋HelpExtend＋Codex 装备排序），
## 按正式版运行时复现（参照截图 04_验证/本地结果/原版参照/75～78，v0.10；绘制记录见 界面风格.md）。没有顶部说明栏：
## - 指令 (0,1,240,172)：装备／清空／返回，左对齐，可见 4 行（正式版没有「最强装备」）。
## - 状态 (240,1,1040,172)：Window_SkillStatus＝头像 (0,0) 144；名字/Lv/状态图标/「战力」在 x 158、宽 144；
##   称号与 HP/MP/TP 在 x 314、宽 686；行高 36（XMenu.paint_actor_status）。
## - 槽位 (0,173,640,547)：槽位名系统色，列宽 = 最长槽位名＋空格（setSlotNameWidth）；图标在其后 +2、名字 +36（品质色）；
##   空槽画图标 0 半透明；不能换的槽整行半透明。可见 14 行，19 个槽要滚动。天启篇只列 13 栏、按天启篇排列（XTianqiGear.view）。
## - 候选（Window_EquipItem，选槽后盖在槽位窗上）：背包里能装进该槽的装备（XItemRow，「序号/9,999」，按装备检索条件筛选排序）
##   ＋末行「卸载」（图标 1354，x 36、宽 570）。
## - 右下 (640,173,640,547)：物品信息窗（XItemScene.paint_info）与属性对比（Window_StatCompare）轮换，默认信息窗；
##   →／Tab／点击右下区域换下一个，← 换上一个（各响光标音，任何阶段都可以换）。
## - 属性对比（v0.28 installEquipmentStatusRuntime 改写的 Window_StatCompare.drawItem，各列都在内容区内）：8 行暗格
##   (1,y+1,610,34)；能力名全称 (6, 宽 137.21) 系统色；当前值 (151.21, 宽 200) 右对齐；「→」(359.21, 宽 38) 居中系统色；
##   选候选时新值 (405.21, 宽 200.79) 右对齐，有差值写「新值 (+差)」（增绿减红）。
## - 信息窗与对比的对象：指令阶段为空／只有当前值；槽位阶段为该槽装备／只有当前值；候选阶段为该候选／当前值→装上后的值。
## - 说明卡（XHelpCard）：指令阶段隐藏，槽位/候选跟着选中行；v0.28 起留在左侧列表区（不挡右下的信息/对比）：
##   x = max(12, 640 − 卡宽 − 12)，y = 选中行底 + 12，放不下改到行顶 − 卡高 − 12，再放不下贴画面底 12（运行时读数 228,235）。
## - 换角色只在指令阶段：Q/W、PageUp/PageDown（光标音），回到指令窗。装上/清空后 HP、MP 按原比例保留（YEP）。
## 战力：XPower.status_text（角色战力，关掉战力时不画）；装上／卸下／清空后右下角弹战力变化提示（XPowerNotice）。右上角「装备检索 / 排序」「清除筛选」见 XGearSearch：
## 候选阶段打开只检索该槽候选，应用后候选按条件筛选（「卸载」留在最后）。
## 跟到 v0.62.12（installEquipmentDetailV041＋installPanelLayoutV043，O-233）：右下换成页签条＋详情＋翻页条（XGearDetail），
## 三个页签「装备详情／属性对比／插槽与镶嵌」，默认装备详情；→／Tab 下一个、← 上一个（首尾相接，不响音效）、点页签条按横坐标选。
## 属性对比挪进详情的位置 (640,231,640,431)；物品信息窗不再出现；说明卡不再弹出（详情代替）。
## 详情页与插槽页：PageUp／PageDown 翻详情页（不再换角色；Q／E 照旧换角色）、点翻页条左半／右半翻页、滚轮滚动、按住拖动。
## DETAIL_V041 = false：回到 v0.28 的信息窗／属性对比轮换和说明卡。
## 天启篇新界面（ui-skin-1c，XUiSkin.on() 时）：建 XSkinEquipPage，旧窗口全藏、按新稿重画；没有指令窗（开页就在栏位上、
## 取消直接关页，Q／E 换人回栏位），状态机、换装、清空、检索、候选缓存都还是这一页的代码。关着时一行不变。

signal closed

const CMD_RECT := Rect2(0, 1, 240, 172)
const STATUS_RECT := Rect2(240, 1, 1040, 172)
const LIST_RECT := Rect2(0, 173, 640, 547)
const LOWER_RECT := Rect2(640, 173, 640, 547)
const LH := 36.0
const CMD_ROWS := 4
## Window_StatCompare 能力名列宽（_paramNameWidth，运行时读数＝「最大生命值 」的字宽）
const COMPARE_NAME_W := 137.21
const COMPARE_GAP := 8.0
static var DETAIL_V041 := true
## O-374（玩家反馈 v0.01.06 换装备卡顿）：候选列表一次操作里要用六七遍（刷新、行数、详情、说明卡、绘制、工具条计数、对比预览），
## 原来每遍都把背包全部装备逐件判能不能装（装备多时一遍几十到上百毫秒，挪一下光标要半秒多）。
## 开着：候选按（角色、槽位、筛选条件、排序设置、背包件数、换装次数）记住，同样的条件直接取；逐件判定放进只读窗口（O-348），
## 角色的技能表、特性表只算一次。换装、清空、换角色、改筛选都会重算，结果与每次重算相同。false＝每次重算（原来的做法）。
static var CACHE_CANDIDATES := true
## T409：西游档先算排序键保留背包序号，只对当前槽位的装备做穿戴判定。
static var XIYOU_FAST_CANDIDATES := true

var actor_index := 0
var _mode := "command"              # command / slot / item
var _cmd := 0
var _slot := 0
var _slot_top := 0
var _item_index := 0
var _item_top := 0
var _compare := false               # 右下当前显示属性对比（否则物品信息）
var _pending_seen: Dictionary = {}  # 候选里光标停着的新装备：光标离开或换窗口时才记为看过（Galv）
var cmd_win: XMVWindow
var status_win: XMVWindow
var list_win: XMVWindow
var lower_win: XMVWindow
var help_card: XHelpCard
## 「应用到装备列表」的检索条件（Window_EquipItem._cqFilter；空为未筛选），换槽位、换角色都保留，「清除筛选」清空
var gear_filter := {}
var toolbar: HBoxContainer
var search_panel: XGearSearch
var gear_detail: XGearDetail
var _cand_cache: Array = []
var _cand_key: Array = []
var _cand_rev := 0  # 换装、清空后加一：背包件数不变（对换）时也让候选重算
var skin: XSkinEquipPage


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	var op := XUI.MENU_WINDOW_OPACITY
	cmd_win = XMVWindow.make(self, CMD_RECT, op, _paint_cmd)
	status_win = XMVWindow.make(self, STATUS_RECT, op, _paint_status)
	list_win = XMVWindow.make(self, LIST_RECT, op, _paint_list)
	lower_win = XMVWindow.make(self, LOWER_RECT, op, _paint_lower)
	if DETAIL_V041:
		lower_win.set_rect(XGearDetail.body_rect(LOWER_RECT))
		gear_detail = XGearDetail.new(self, LOWER_RECT, op)
	for w in [cmd_win, list_win]:
		w.canvas.blink = true
	help_card = XHelpCard.new()
	add_child(help_card)
	toolbar = XGearSearch.make_toolbar(open_search, clear_filter)
	add_child(toolbar)
	if XUiSkin.on():
		skin = XSkinEquipPage.new(self)
		add_child(skin)
		_mode = "slot"
		_slot = int(slot_view()[0]) if not slot_view().is_empty() else 0
	_refresh()


# ---- 装备检索（Codex 网页覆盖层）----
## 候选阶段打开时只检索该槽的候选（Window_EquipItem 的原始数据），否则检索背包与全部角色身上的装备
func open_search() -> void:
	if search_panel != null:
		return
	var src := []
	if _mode == "item":
		for e in _raw_candidates():
			if not (e.rec as Dictionary).is_empty():
				src.append({"item": e.rec, "owner": "", "key": str(e.rec.get("instanceId", ""))})
	else:
		src = XGearQuery.collection(XState.current, actor().actor_id)
	toolbar.visible = false
	help_card.visible = false
	search_panel = XGearSearch.open(self, src)
	search_panel.applied.connect(_apply_filter)
	search_panel.closed.connect(_search_closed)


func _search_closed() -> void:
	search_panel = null
	toolbar.visible = true
	_refresh()


func _apply_filter(f: Dictionary) -> void:
	var old := _candidate() if _mode == "item" else {}
	gear_filter = f
	if _mode == "item":
		var d := candidates()
		_item_index = maxi(0, d.find_custom(func(e): return is_same(e.rec, old)))
		_item_top = XMenu._scroll_to(_item_index, _item_top, _rows())
	_refresh()


func clear_filter() -> void:
	gear_filter = {}
	XGearSearch.filter = XGearQuery.default_view()
	if _mode == "item":
		_item_index = 0
		_item_top = 0
	_refresh()


# ---- 数据 ----
func actor() -> XActor:
	var s := XState.current
	actor_index = posmod(actor_index, s.party.size())
	return s.actor(s.party[actor_index])


func commands() -> Array:
	var terms: Array = XDB.system().get("terms", {}).get("commands", [])
	return [
		{"text": str(terms[15]) if terms.size() > 15 else "装备", "symbol": "equip"},
		{"text": str(terms[17]) if terms.size() > 17 else "清空", "symbol": "clear"},
		{"text": str(XDB.plugin("YEP_EquipCore").get("Finish Command", "返回")), "symbol": "cancel"},
	]


func slot_name(i: int) -> String:
	return XTianqiGear.type_name(int(actor().equip_slots()[i]))


## 显示的槽位（槽位序号，按显示顺序）：原版是全部 19 格；天启篇 13 栏、按天启篇排列（XTianqiGear.view）。
## _slot 始终是槽位序号，_slot_top 与光标移动按显示行算。
func slot_view() -> Array:
	return XTianqiGear.view(actor())


func _slot_row() -> int:
	return maxi(0, slot_view().find(_slot))


## setSlotNameWidth：各槽位名加一个空格的最大字宽
func slot_name_width(c: XMVCanvas) -> float:
	var w := 0.0
	for i in slot_view():
		w = maxf(w, c.text_width(slot_name(i) + " "))
	return w


## Window_EquipItem.makeItemList：背包里能装进该槽的装备（Codex 默认排序）＋末行「卸载」（{}）
func candidates() -> Array:
	if not CACHE_CANDIDATES:
		return XGearQuery.filter_entries(_raw_candidates(), _filter_view())
	var s := XState.current
	var key := [s.get_instance_id() if s != null else 0, actor().get_instance_id(), _slot, _cand_rev, s.gear.size() if s != null else 0,
		gear_filter.duplicate(true), XConfig.equipment_sort()]
	if key != _cand_key:
		_cand_cache = XGearQuery.filter_entries(_raw_candidates(), _filter_view())
		_cand_key = key
	return _cand_cache


func _raw_candidates() -> Array:
	var a := actor()
	var out := []
	if CACHE_CANDIDATES:
		XActor.read_begin()  # 只读窗口（O-348）：逐件判能不能装只读角色的特性、被动
	var fast := XIYOU_FAST_CANDIDATES and not XTianqi.active(XState.current)
	var etype := 0
	if fast:
		var slots := a.equip_slots()
		if _slot >= 0 and _slot < slots.size():
			etype = int(slots[_slot])
	for kind in ["weapon", "armor"]:
		var bag := XItemScene.bag_gear(kind, fast)
		for i in range(bag.size()):
			if etype != 0 and int(bag[i].get("etypeId", 0)) != etype:
				continue
			if XEquipment.fits(a, _slot, bag[i]):
				out.append({"rec": bag[i], "carry": i + 1})
	if CACHE_CANDIDATES:
		XActor.read_end()
	out.append({"rec": {}})
	return out


## makeItemList：候选按检索条件筛选排序（排序选择取配置；位置条件在装备页不用）
func _filter_view() -> Dictionary:
	var f: Dictionary = (gear_filter if not gear_filter.is_empty() else XGearQuery.default_view()).duplicate()
	var stored := XGearQuery.sort_settings(XConfig.equipment_sort())
	f.sort = stored.sort
	f.sortTerm = stored.term
	return f


func _candidate() -> Dictionary:
	var d := candidates()
	return d[_item_index].rec if _item_index >= 0 and _item_index < d.size() else {}


func _slot_item() -> Dictionary:
	var e = actor().equips[_slot] if _slot >= 0 and _slot < actor().equips.size() else null
	return e if e is Dictionary else {}


func _rows() -> int:
	return floori((LIST_RECT.size.y - XMVWindow.PADDING * 2) / LH)


## 右下两个窗口的对象：信息窗的物品，属性对比的「装上后」角色（null 表示只画当前值）
func _shown_item() -> Dictionary:
	match _mode:
		"slot":
			return _slot_item()
		"item":
			return _candidate()
	return {}


func _temp_actor() -> XActor:
	if _mode != "item":
		return null
	var e := _candidate()
	return XEquipment.preview(actor(), _slot, e if not e.is_empty() else null)


# ---- 刷新 ----
func _refresh() -> void:
	var n := candidates().size() if _mode == "item" else slot_view().size()
	var top := _item_top if _mode == "item" else _slot_top
	list_win.up_arrow = top > 0
	list_win.down_arrow = top < n - _rows()
	cmd_win.up_arrow = false
	cmd_win.down_arrow = commands().size() > CMD_ROWS
	for w in [cmd_win, status_win, list_win, lower_win]:
		w.refresh()
	if gear_detail != null and skin == null:   # 新界面不显示旧详情：不排版
		gear_detail.set_item(_shown_item())
		_sync_lower()
	if toolbar != null:
		var gear := candidates().filter(func(e): return not (e.rec as Dictionary).is_empty()).size() if _slot >= 0 else 0
		(toolbar.get_child(0) as Button).text = XGearSearch.toolbar_label(not gear_filter.is_empty(), gear)
	_update_help()
	if skin != null:
		skin.sync()


func _update_help() -> void:
	var rec := {}
	var row := -1
	match _mode:
		"slot":
			rec = _slot_item()
			row = _slot_row() - _slot_top
		"item":
			rec = _candidate()
			row = _item_index - _item_top
	if rec != _pending_seen:
		_commit_seen()
		if _mode == "item" and XItemRow.shows_new(XState.current, rec):
			_pending_seen = rec
	help_card.show_for(rec if row >= 0 and gear_detail == null else {})
	if help_card.visible:
		place_help(help_card, row)


## v0.28 Sprite_ItemHelp.setItem（Scene_Equip）：卡在左侧列表区内，选中行下方，放不下到上方，再不行贴底
static func place_help(card: XHelpCard, row: int) -> void:
	var edge := minf(LIST_RECT.end.x, LOWER_RECT.position.x)
	var row_y := LIST_RECT.position.y + XMVWindow.PADDING + maxi(0, row) * LH
	var top := LIST_RECT.position.y + 12
	var bottom := 720.0 - 12
	var below := row_y + LH + 12
	var above := row_y - card.size.y - 12
	var x := maxf(LIST_RECT.position.x + 12, edge - card.size.x - 12)
	var y := below if below + card.size.y <= bottom else (above if above >= top else maxf(top, bottom - card.size.y))
	card.position = Vector2(x, y)
	# 技能书附卡照 XHelpCard 的排法，避开选中行
	card._anchor = Rect2(LIST_RECT.position.x, row_y, LIST_RECT.size.x, LH)
	card._layout_extras()


func _commit_seen() -> void:
	if not _pending_seen.is_empty():
		XState.current.mark_seen(_pending_seen)
	_pending_seen = {}


# ---- 绘制 ----
func _paint_cmd(c: XMVCanvas) -> void:
	var list := commands()
	for i in range(mini(list.size(), CMD_ROWS)):
		var y := i * LH
		if i == _cmd:
			c.cursor(Rect2(0, y, c.size.x, LH), _mode == "command")
		c.text(str(list[i].text), 6, y, c.size.x - 12, "left")


func _paint_status(c: XMVCanvas) -> void:
	var a := actor()
	c.face(str(a.data().get("faceName", "")), int(a.data().get("faceIndex", 0)), 0, 0, 144, c.size.y)
	XMenu.paint_actor_status(c, a, 158, 0, c.size.x - 158 - 6, LH, XPower.status_text(a))


func _paint_list(c: XMVCanvas) -> void:
	if _mode == "item":
		var d := candidates()
		for i in range(_item_top, mini(d.size(), _item_top + _rows())):
			var y := (i - _item_top) * LH
			if i == _item_index:
				c.cursor(Rect2(0, y, c.size.x, LH))
			if d[i].rec.is_empty():
				_paint_remove(c, y)
			else:
				var alpha := XUI.DIM.a if XEquipment.dual_blocked(actor(), _slot, d[i].rec) else 1.0  # Window_EquipItem.isEnabled：双持专武变灰
				XItemRow.paint(c, d[i].rec, y, XItemRow.right_text(d[i]), alpha, XItemRow.shows_new(XState.current, d[i].rec))
		return
	var a := actor()
	var nw := slot_name_width(c)
	var view := slot_view()
	for row in range(_slot_top, mini(view.size(), _slot_top + _rows())):
		var i: int = view[row]
		var y := (row - _slot_top) * LH
		if _mode == "slot" and i == _slot:
			c.cursor(Rect2(0, y, c.size.x, LH))
		_paint_slot(c, a, i, y, nw)


## Window_EquipSlot.drawItem：itemRectForText（x 6、宽 内容宽−12）；槽位名、drawItemName 或 drawEmptySlot
func _paint_slot(c: XMVCanvas, a: XActor, i: int, y: float, nw: float) -> void:
	var alpha := 1.0 if XEquipment.can_change(a, i) else XUI.DIM.a
	var x := 6.0
	var w := c.size.x - 12.0
	c.text(slot_name(i), x, y, nw, "left", XUI.SYSTEM, XUI.FONT_SIZE, LH, alpha)
	var e = a.equips[i]
	if e is Dictionary and not e.is_empty():
		c.icon(int(e.get("iconIndex", 0)), x + nw + 2, y + 2, alpha)
		c.text(XQuality.list_name(e), x + nw + 36, y, w - nw - 36, "left", XGear.color(e), XUI.FONT_SIZE, LH, alpha)
		XItemRow.paint_magic_level(c, e, x + nw, y)
	else:
		c.icon(int(XDB.plugin("YEP_EquipCore").get("Empty Icon", 0)), x + nw + 2, y + 2, XUI.DIM.a)
		c.text(str(XDB.plugin("YEP_EquipCore").get("Empty Text", "")), x + nw + 36, y, w - nw - 36, "left", XUI.TEXT, XUI.FONT_SIZE, LH, XUI.DIM.a)


## drawRemoveEquip：图标 (2, y+2)，文字 x 36、宽 = 行宽 − 文字边距 − 36
func _paint_remove(c: XMVCanvas, y: float) -> void:
	var eq := XDB.plugin("YEP_EquipCore")
	c.icon(int(eq.get("Remove Icon", 1354)), 2, y + 2)
	c.text(str(eq.get("Remove Text", "卸载")), 36, y, c.size.x - 6 - 36, "left")


## 详情模式：属性对比只在第 2 个页签显示
func _sync_lower() -> void:
	gear_detail.set_visible(true)
	lower_win.visible = gear_detail.mode == 1


func _paint_lower(c: XMVCanvas) -> void:
	if _compare or gear_detail != null:
		if CACHE_CANDIDATES:
			XActor.read_begin()  # 只读窗口（O-348）：两名角色各读 8 项能力值
		paint_compare(c, actor(), _temp_actor())
		if CACHE_CANDIDATES:
			XActor.read_end()
	else:
		XItemScene.paint_info(c, _shown_item())


## v0.28 Window_StatCompare.drawItem 的列：[能力名 x, 当前值 x, 数值宽, 箭头 x, 箭头宽, 新值 x, 新值宽]（内容宽 cw）
static func compare_columns(c: XMVCanvas) -> Array:
	var cw := c.size.x
	var pad := 6.0
	var right := cw - pad
	var name_w := minf(floorf(cw * 0.28), COMPARE_NAME_W)
	var cur_x := pad + name_w + COMPARE_GAP
	var arrow_w := c.text_width("→") + 12
	var value_w := maxf(1.0, floorf((right - cur_x - arrow_w - COMPARE_GAP * 2) / 2))
	var arrow_x := cur_x + value_w + COMPARE_GAP
	var next_x := arrow_x + arrow_w + COMPARE_GAP
	return [pad, cur_x, value_w, arrow_x, arrow_w, next_x, maxf(1.0, right - next_x)]


static func compare_text(before: float, after: float) -> String:
	var diff := after - before
	return XXiyouNumber.grouped(after) + (" (%s%s)" % ["+" if diff > 0 else "", XXiyouNumber.grouped(diff)] if diff != 0 else "")


static func paint_compare(c: XMVCanvas, a: XActor, temp: XActor) -> void:
	var names: Array = XDB.system().get("terms", {}).get("params", [])
	var col := compare_columns(c)
	for i in range(8):
		var y := i * LH
		c.draw_rect(Rect2(1, y + 1, c.size.x - 2, LH - 2), Color(XUI.GAUGE_BACK, XUI.DIM.a))
		var pname: String = str(names[i]) if i < names.size() else XMenu.PARAM_NAMES[i]
		c.text(pname, col[0], y, minf(floorf(c.size.x * 0.28), COMPARE_NAME_W), "left", XUI.SYSTEM, XUI.FONT_SIZE, LH)
		var before := XXiyouNumber.display_int(a.param(i))
		c.text(XXiyouNumber.grouped(before), col[1], y, col[2], "right", XUI.TEXT, XUI.FONT_SIZE, LH)
		c.text("→", col[3], y, col[4], "center", XUI.SYSTEM, XUI.FONT_SIZE, LH)
		if temp == null:
			continue
		var after := XXiyouNumber.display_int(temp.param(i))
		var color := XUI.POWER_UP if after > before else (XUI.POWER_DOWN if after < before else XUI.TEXT)
		c.text(compare_text(before, after), col[5], y, col[6], "right", color, XUI.FONT_SIZE, LH)


# ---- 操作 ----
func _unhandled_input(event: InputEvent) -> void:
	if search_panel != null:
		return
	if skin != null:
		if skin.input(event):
			XKeyMap.handled(self)
		return
	var handled := true
	var key := event as InputEventKey
	if event.is_action_pressed("ui_cancel"):
		_cancel()
	elif event.is_action_pressed("ui_accept"):
		_ok()
	elif event.is_action_pressed("ui_down", true):
		_move(1, not event.is_echo())
	elif event.is_action_pressed("ui_up", true):
		_move(-1, not event.is_echo())
	elif gear_detail != null and (event.is_action_pressed("ui_right", true) or (key and key.pressed and key.keycode == KEY_TAB)):
		_choose_detail(1)
	elif gear_detail != null and event.is_action_pressed("ui_left", true):
		_choose_detail(-1)
	elif gear_detail != null and gear_detail.mode != 1 and key and key.pressed and (key.physical_keycode == KEY_PAGEUP or key.physical_keycode == KEY_PAGEDOWN):
		gear_detail.turn(1 if key.physical_keycode == KEY_PAGEDOWN else -1)
	elif event.is_action_pressed("ui_right", true) or (key and key.pressed and key.keycode == KEY_TAB):
		shift_lower()
	elif event.is_action_pressed("ui_left", true):
		shift_lower()
	elif _mode == "command" and (event.is_action_pressed("ui_page_up") or XMenu.actor_key(key, KEY_Q)):
		switch_actor(-1)
	elif _mode == "command" and (event.is_action_pressed("ui_page_down") or XMenu.actor_key(key, KEY_E)):
		switch_actor(1)
	else:
		handled = false
	if handled:
		XKeyMap.handled(self)


## shiftLowerRightWindows / unshiftLowerRightWindows：两个窗口时前后换都是对调
func shift_lower() -> void:
	_compare = not _compare
	XSound.system(0)
	lower_win.refresh()


## chooseDetail41(当前 ± 1)：首尾相接，不响音效
func _choose_detail(d: int) -> void:
	gear_detail.choose(gear_detail.tab_index() + d)
	_sync_lower()
	lower_win.refresh()


## Scene_Equip.nextActor/previousActor → onActorChange：回到指令窗，右下两个窗口清空对象
func switch_actor(d: int) -> void:
	XSound.system(0)
	_commit_seen()
	actor_index += d
	actor()
	_mode = "command"
	_slot = 0
	_slot_top = 0
	if skin != null:   # 新界面没有指令窗：回到栏位环第一栏
		_mode = "slot"
		_slot = int(slot_view()[0]) if not slot_view().is_empty() else 0
	_refresh()


func _move(d: int, wrap: bool) -> void:
	var before := [_cmd, _slot, _item_index]
	match _mode:
		"command":
			_cmd = XMenu._move(_cmd, d, commands().size(), wrap)
		"slot":
			var view := slot_view()
			var row := XMenu._move(_slot_row(), d, view.size(), wrap)
			_slot = view[row]
			_slot_top = XMenu._scroll_to(row, _slot_top, _rows())
		"item":
			_item_index = XMenu._move(_item_index, d, candidates().size(), wrap)
			_item_top = XMenu._scroll_to(_item_index, _item_top, _rows())
	if before != [_cmd, _slot, _item_index]:
		XSound.system(0)
	_refresh()


func _ok() -> void:
	match _mode:
		"command":
			XSound.system(1)
			match str(commands()[_cmd].symbol):
				"equip":
					_mode = "slot"
					_slot = 0
					_slot_top = 0
				"clear":
					XSound.system(4)
					_keep_rates(func(): XEquipment.clear(XState.current, actor()))
				"cancel":
					closed.emit()
					return
		"slot":
			if not XEquipment.can_change(actor(), _slot):
				XSound.system(3)
				return
			XSound.system(1)
			_mode = "item"
			_item_index = 0
			_item_top = 0
		"item":
			var e := _candidate()
			if XEquipment.dual_blocked(actor(), _slot, e):
				XSound.system(3)  # 不可用的项：蜂鸣、不换（双持专武）
				return
			XSound.system(1)
			XSound.system(4)
			_commit_seen()
			_keep_rates(func(): XEquipment.change(XState.current, actor(), _slot, e if not e.is_empty() else null))
			_mode = "slot"
	_refresh()


func _cancel() -> void:
	XSound.system(2)
	match _mode:
		"command":
			closed.emit()
			return
		"slot":
			if skin != null:   # 新界面没有指令窗：栏位上取消就关页
				_commit_seen()
				closed.emit()
				return
			_mode = "command"
		"item":
			_commit_seen()
			_mode = "slot"
	_refresh()


## YEP onItemOk / commandClear：换装后 HP、MP 按换装前的比例（活着至少 1）；装备确实变了弹战力提示（XPowerNotice）
func _keep_rates(change: Callable) -> void:
	var a := actor()
	var hp_rate := a.hp / maxf(1.0, a.mhp)
	var mp_rate := a.mp / maxf(1.0, a.mmp)
	XPowerNotice.around(a, change)
	_cand_rev += 1
	a.hp = maxf(0.0 if a.is_dead() else 1.0, floorf(a.mhp * hp_rate))
	a.mp = floorf(a.mmp * mp_rate)


# ---- 鼠标：只有活动窗口响应（选中行再点＝确定）；右键取消；滚轮滚动活动列表；点右下区域换窗口 ----
func _gui_input(event: InputEvent) -> void:
	if search_panel != null:
		return
	if skin != null:
		return   # 新布局的点击由各组件自己接（XSkinEquipPage）
	if gear_detail != null and gear_detail.mouse(event):
		_sync_lower()
		lower_win.refresh()
		accept_event()
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	var p: Vector2 = event.position
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			_cancel()
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP:
			var d := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			if _mode == "slot":
				_slot_top = clampi(_slot_top + d, 0, maxi(0, slot_view().size() - _rows()))
			elif _mode == "item":
				_item_top = clampi(_item_top + d, 0, maxi(0, candidates().size() - _rows()))
			_refresh()
		MOUSE_BUTTON_LEFT:
			if LOWER_RECT.has_point(p):
				if gear_detail == null:
					shift_lower()
			else:
				_click(p)


func _click(p: Vector2) -> void:
	var pad := Vector2(XMVWindow.PADDING, XMVWindow.PADDING)
	match _mode:
		"command":
			if CMD_RECT.has_point(p):
				_click_row(floori((p - CMD_RECT.position - pad).y / LH), commands().size(), "_cmd")
		"slot":
			if LIST_RECT.has_point(p):
				_click_slot_row(_slot_top + floori((p - LIST_RECT.position - pad).y / LH))
		"item":
			if LIST_RECT.has_point(p):
				_click_row(_item_top + floori((p - LIST_RECT.position - pad).y / LH), candidates().size(), "_item_index")


## 槽位窗按显示行点：行换成槽位序号再走 _click_row
func _click_slot_row(row: int) -> void:
	var view := slot_view()
	if row >= 0 and row < view.size():
		_click_row(int(view[row]), actor().equip_slots().size(), "_slot")


func _click_row(i: int, n: int, field: String) -> void:
	if i < 0 or i >= n:
		return
	if i == int(get(field)):
		_ok()
	else:
		XSound.system(0)
		set(field, i)
		_refresh()
