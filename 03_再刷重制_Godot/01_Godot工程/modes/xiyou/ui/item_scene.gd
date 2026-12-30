class_name XItemScene
extends Control
## 物品页（Scene_Item：YEP_ItemCore＋YEP_X_ItemUpgradeSlots＋Galv_NewItemIndication＋HelpExtend＋Codex 装备排序），
## 按正式版运行时逐像素复现（参照截图 04_验证/本地结果/原版参照/70～74，绘制记录见 界面风格.md）。没有顶部说明栏：
## - 分类 (0,0,240,172)：物品／消耗品／武器／护甲／重要物品，居中，可见 4 行；分类阶段列表跟着显示该类物品（无光标）。
## - 状态 (240,1,1040,172)：YEP 物品状态（XItemStatusPainter）。
## - 列表 (0,172,640,548)：XItemRow；武器/护甲含队员身上的装备，按 Codex 装备检索条件筛选排序（XGearQuery；
##   默认品质名次高在前 → 名字拼音 → ID，排序选择存配置）。右上角「装备检索 / 排序」「清除筛选」与检索面板见 XGearSearch。
## - 信息 (640,172,640,548)：图标 (8,2)、名字 x 42（品质色）；装备另画「插槽可用 剩余/总数」（标签右移 215）
##   与「插入n: 材料」（缩小一级）。
## - 操作（占列表位置）：使用 \i[图标]名字、升级（装备）或道具置顶（物品）、出售锁定、取消；不能用的半透明。
## - 升级材料（占列表位置）：XItemRow；不能用的半透明；确定即镶嵌，留在材料列表。取消回到操作。
## - 选人 (0,0,1280,720)：Window_MenuActor，每行 173，头像居中、名字/Lv、HP/MP/TP 量条；使用后留在选人。
## - 说明卡（XHelpCard）跟着列表/材料列表的选中行；操作阶段保留；分类与选人阶段隐藏（v0.10 选人时隐藏）。
## - 跟到 v0.62.12（installPanelLayoutV043 的 Scene_Item 部分，O-233）：物品列表活动且选中的是装备时，信息窗换成
##   页签条＋详情＋翻页条（XGearDetail，页签「装备详情／插槽与镶嵌」，Tab 或点页签条左半／右半切换），说明卡不弹出；
##   别的时候照旧显示信息窗。DETAIL_V043 = false：回到 v0.28（装备也弹说明卡、信息窗一直在）。
## - 藏宝图直接／批量使用（installTreasureBatchRuntime 的 Scene_Item.useItem，规则见 XTreasureBatch）：表里的 21 种藏宝图「使用」时
##   开数量窗 Window_TreasureNumber (390,184,500,352)：「使用藏宝图」（系统色居中）、名字、× 数量（光标框）、「持有 N 张」（右）、
##   按键说明（居中）；五个触摸键（−10 −1 +1 +10 确定，y 194，一直显示）与 MAX 键 (206,258,88,40)；左右 ±1、上下 ±10、PageDown 取最大。
##   确定后当场逐张用（每帧最多 8 张，提示不弹），取消键可停；结束回列表、说明卡写结果（XTreasureBatch.notice）。不回地图。
## - 道具置顶（Star_ItemTop，只对物品）、出售锁定（Star_ShopOnekey，物品与装备）：见 XItemMarks；做完留在操作菜单。
## - 宝珠镶嵌（YEP_X_AttachAugments＋installNativeOrbRuntime，规则见 XOrbs）：装备的操作菜单在「升级」后每个孔一行
##   「\c[16]孔类型:\c[0] 宝珠／- 空 -」（Augment Slot Format），确定打开宝珠列表（占列表位置，XItemRow；不可选的半透明、
##   确定蜂鸣；孔里有宝珠时首行「取下镶嵌物」，选中它时不显示说明卡）；确定即镶嵌（装备音效），回到操作菜单原行。
##   信息窗在插槽信息之后画「镶嵌物」标题（x −32 居中，系统色）与每个孔一行（x 226）。读数见 tests/fixtures/orb_ui_oracle.json。
## - 批量服用（installBulkPillsRuntime，规则见 XBulkPills）：支持的丹药在原本「使用」的那一步（对队友的选人确定后、不对队友的直接）
##   改开数量窗（居中 456×8 行，「服用数量」、名字、× 数量、「持有：N 颗」、按键说明；左右 ±1、上下 ±10，1～库存），
##   确定后逐颗服用，结束提示「已服用 名字 × N；剩余 N 颗（原因）」；还有库存且对队友时留在选人，否则回列表；有预约的事件回地图。

signal closed
## 用了带公共事件的物品：关闭后菜单也要关，回地图执行预约（Scene_ItemBase.checkCommonEvent → goto(Scene_Map)）
var to_map := false

const CAT_RECT := Rect2(0, 0, 240, 172)
const STATUS_RECT := Rect2(240, 1, 1040, 172)
const LIST_RECT := Rect2(0, 172, 640, 548)
const INFO_RECT := Rect2(640, 172, 640, 548)
const ACTOR_RECT := Rect2(0, 0, 1280, 720)
const LH := 36.0
const CAT_ROWS := 4
const ACTOR_ROWS := 4
const ACTOR_ROW_H := 173.0          # (720 − 内边距×2) / 4
const SLOT_SHIFT := 215.0           # 正式版把插槽信息右移 215（drawSlotsInfo「居中对齐」改动）

var _mode := "category"             # category / list / action / upgrade / augment / actor
var _cat := 0
var _cat_top := 0
var _index := 0
var _top := 0
var _act := 0
var _actions: Array = []            # [{text, symbol, enabled}]
var _item: Dictionary = {}          # 操作中的物品/装备
var _up_index := 0
var _up_top := 0
var _aug_slot := -1                 # 宝珠列表对应的孔（操作行的 ext）
var _aug_index := 0
var _aug_top := 0
var _actor := 0
var _actor_top := 0
var _pending_seen: Dictionary = {}  # 光标停在上面的新物品：光标离开或换窗口时才记为看过（Galv 只重画前一行）
var cat_win: XMVWindow
var status_win: XMVWindow
var list_win: XMVWindow
var info_win: XMVWindow
var actor_win: XMVWindow
var help_card: XHelpCard
## 「应用到装备列表」的检索条件（Window_ItemList._cqFilter；空为未筛选），换分类仍保留，「清除筛选」清空
var gear_filter := {}
var toolbar: HBoxContainer
var search_panel: XGearSearch
var orb_search: XTextPrompt
var orb_query := ""
var power_page: XPowerForget
var gear_detail: XGearDetail
var _upgrade_confirm: XSkinConfirm
static var DETAIL_V043 := true
## O-382（同 XGearQuery.PRESORT_KEYS，玩家反馈 v0.01.07 物品页护甲卡）：物品页一次刷新要取六七遍列表（行数、详情、说明卡、状态、
## 列表、信息窗、工具条件数），武器／护甲每遍都筛选排序全部装备。开着：武器、护甲两类按（存档、分类、筛选条件、排序设置、
## 背包全部装备内容的哈希、队员与身上装备的哈希、异化隐藏）记住，同样就直接取；装备增减、强化镶嵌改了内容、换装、换队员都让哈希变，
## 所以结果与每次重算相同。物品类不缓存（本来就快）。false＝每次重算。
static var CACHE_GEAR_ENTRIES := true
var _gear_cache: Array = []
var _gear_key: Array = []
## O-697（T620，玩家反馈 v0.04.08 安卓物品页翻页卡）：物品类（物品／消耗品／贵重物品）也记住。一次翻页要取七八遍列表
## （翻页、行数、工具条、详情、说明卡、列表重画、信息窗），每遍遍历背包全部物品种类、逐个查置顶／锁定再复制，桌面约 1.3 ms／遍。
## 开着：按（存档、分类、背包物品与数量的哈希、置顶表、锁定表、异化隐藏、天启篇宠物隐藏）记住，同样就直接取；
## 得到／用掉物品、置顶、锁定都让键变，结果与每次重算相同。LIST_ONLY_NAMES 关（原版直接改数据库名字）时不缓存。false＝每次重算。
static var CACHE_ITEM_ENTRIES := true
var _item_cache: Array = []
var _item_key: Array = []
var bulk_win: XMVWindow
var _bulk: Dictionary = {}          # 批量服用数量窗：{item, available, number, targets, for_friend}；空＝没开
var _bulk_busy := false             # 正在逐颗服用（挡住输入）
## 藏宝图数量窗：{item, max, number, index, initial}；state "quantity"／"using"；空＝没开
var _treasure: Dictionary = {}
var _treasure_stop := false
var treasure_win: XMVWindow
var treasure_buttons: Control
var last_treasure: Dictionary = {}  # CodexTreasure.lastResult（测试核对用）
const TREASURE_RECT := Rect2(390, 184, 500, 352)
const TREASURE_BTN_Y := 194.0       # buttonY＝行高×5＋内边距 14
const TREASURE_MAX_RECT := Rect2(206, 258, 88, 40)
const TREASURE_MAX_COLOR := Color("#293e53")
const BULK_RECT := Rect2(412, 198, 456, 324)   # Window_BulkPillNumber：宽 456、fittingHeight(8)，居中
const BULK_BACKDROP := Color("#111827")        # _refreshBack：皮肤透明处垫的底色，窗体不透明度 255
const BULK_BTN_Y := 192.0                      # buttonY＝行高×5＋12（窗体坐标）
const BULK_BTN_SPACING := 16.0
## ButtonSet.png 五个键：减十、减一、加一、加十（各 48 宽）、确定（96 宽），高 48；按键上依次是 -10、-1、+1、+10、确定
const BULK_BTN_X := [0, 48, 96, 144, 192]
const BULK_BTN_W := [48, 48, 48, 48, 96]
var bulk_buttons: Control
var _touched := false               # TouchInput.date > Input.date：最近一次输入是鼠标／触摸才显示触摸键
## 新界面（天启篇，XUiSkin.on() 时）：同一套状态，换成模板页布局画（XSkinItemPage）；关着时为 null，旧页一行不变
var skin: XSkinItemPage


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	var op := XUI.MENU_WINDOW_OPACITY
	cat_win = XMVWindow.make(self, CAT_RECT, op, _paint_cat)
	status_win = XMVWindow.make(self, STATUS_RECT, op, _paint_status)
	list_win = XMVWindow.make(self, LIST_RECT, op, _paint_list)
	info_win = XMVWindow.make(self, INFO_RECT, op, _paint_info)
	actor_win = XMVWindow.make(self, ACTOR_RECT, op, _paint_actors)
	bulk_win = XMVWindow.make(self, BULK_RECT, 255, _paint_bulk)
	treasure_win = XMVWindow.make(self, TREASURE_RECT, 255, _paint_treasure)
	treasure_win.visible = false
	treasure_buttons = Control.new()
	treasure_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	treasure_buttons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	treasure_buttons.draw.connect(_draw_treasure_buttons)
	treasure_win.add_child(treasure_buttons)
	bulk_win.visible = false
	bulk_win.backdrop = BULK_BACKDROP
	bulk_buttons = Control.new()
	bulk_buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bulk_buttons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bulk_buttons.draw.connect(_draw_bulk_buttons)
	bulk_win.add_child(bulk_buttons)
	for w in [cat_win, list_win, actor_win, bulk_win]:
		w.canvas.blink = true
	help_card = XHelpCard.new()
	# 卡片不盖信息窗首行（名字行）：信息窗 y＋MV 标准内边距 18＋一行＝原版说明窗 y 226，再让出品质框外扩 10，本体 236（O-251，XHelpCard.NEAR_BELOW_HEADER）
	help_card.near_min_y = INFO_RECT.position.y + 18.0 + LH + 10.0
	add_child(help_card)
	if DETAIL_V043:
		gear_detail = XGearDetail.new(self, INFO_RECT, op, ["装备详情", "插槽与镶嵌"], [0, 2])
		gear_detail.set_visible(false)
	toolbar = XGearSearch.make_toolbar(open_search, clear_filter)
	add_child(toolbar)
	if XUiSkin.on():
		skin = XSkinItemPage.new(self)
		add_child(skin)
		move_child(bulk_win, -1)       # 数量窗、藏宝图窗留在新布局之上
		move_child(treasure_win, -1)
	_refresh()


# ---- 背包检索 ----
func can_search_orbs() -> bool:
	return _mode in ["category", "list"] and _symbol() == "item" and XTianqiOrbs.on()


func open_search() -> void:
	if search_panel != null or orb_search != null or power_page != null:
		return
	toolbar.visible = false
	help_card.visible = false
	# 从简：装备检索的词条、部位和排序只适合装备，宝珠只用现有单行输入框。
	if can_search_orbs():
		orb_search = XTextPrompt.new()
		orb_search.setup("检索宝珠（输入本名或品阶）", orb_query)
		orb_search.closed.connect(_orb_search_closed)
		add_child(orb_search)
		return
	search_panel = XGearSearch.open(self, XGearQuery.collection(XState.current))
	search_panel.applied.connect(_apply_filter)
	search_panel.closed.connect(_search_closed)


func _orb_search_closed(text: String) -> void:
	if orb_search == null:
		return
	if orb_search.submitted:
		orb_query = text.strip_edges()
		_index = 0
		_top = 0
	orb_search.queue_free()
	orb_search = null
	toolbar.visible = true
	_refresh()


func _search_closed() -> void:
	search_panel = null
	toolbar.visible = true
	_refresh()


## applyFilter：换上新条件后选回原来那件，没有就选第一行
func _apply_filter(f: Dictionary) -> void:
	var old := _current()
	gear_filter = f
	var d := entries()
	_index = maxi(0, d.find_custom(func(e): return is_same(e.rec, old)))
	_top = XMenu._scroll_to(_index, _top, _rows())
	_refresh()


func clear_filter() -> void:
	gear_filter = {}
	orb_query = ""
	XGearSearch.filter = XGearQuery.default_view()
	_index = 0
	_top = 0
	_refresh()


# ---- 数据 ----
func _symbol() -> String:
	return XShop.CATEGORIES[_cat][1]


## Window_ItemList.makeItemList：物品按 ID；装备 = 背包（按实例先后）＋队员身上（YEP List Equipped Items），再按 Codex 默认排序。
## 每项 {rec, count | carry | owner}
func entries() -> Array:
	var s := XState.current
	var sym := _symbol()
	var out := []
	if sym in ["item", "consumable", "keyItem"]:
		var query := orb_query if sym == "item" and XTianqiOrbs.on(s) else ""
		var ikey := []
		if CACHE_ITEM_ENTRIES and XItemMarks.LIST_ONLY_NAMES:
			ikey = [s.get_instance_id(), sym, s.items.size(), s.items.hash(), str(s.flags.get("TopItem", [])), str(s.flags.get("ItemSpLock", [])),
				XAlienHide.active(), XTianqiPetHide.active(s), query]
			if ikey == _item_key:
				return _item_cache
		var ids := s.items.keys().map(func(k): return int(k))
		XOrbs.sort_item_ids(ids, s)
		for id in ids:
			var rec := XDB.rec("Items", id)
			if rec.is_empty() or s.item_count(id) <= 0:
				continue
			if query != "" and (XOrbs.spec_of(rec).is_empty() or not XOrbs.plain_name(id, s).contains(query)):
				continue
			var itype := int(rec.get("itypeId", 1))
			if (sym == "item" and itype == 1) or (sym == "keyItem" and itype == 2) or (sym == "consumable" and bool(rec.get("consumable", false))):
				out.append({"rec": rec, "count": s.item_count(id)})
		if not ikey.is_empty():
			_item_cache = XItemMarks.apply_list(s, out)
			_item_key = ikey
			return _item_cache
		return XItemMarks.apply_list(s, out)
	var key := []
	if CACHE_GEAR_ENTRIES:
		key = [s.get_instance_id(), sym, gear_filter.duplicate(true), XConfig.equipment_sort(), s.gear.size(), s.gear.hash(),
			s.party.duplicate(), s.members().map(func(a): return a.equips).hash(), XAlienHide.active(), XGearQuery.WORN_FIRST]
		if key == _gear_key:
			return _gear_cache
	var bag := bag_gear(sym)
	for i in range(bag.size()):
		out.append({"rec": bag[i], "carry": i + 1})
	for a in s.members():
		for e in a.raw_equip_list():
			if e.kind == sym and not out.any(func(x): return is_same(x.rec, e)):
				out.append({"rec": e, "owner": a})
	if CACHE_GEAR_ENTRIES:
		_gear_cache = filter_gear(out)
		_gear_key = key
		return _gear_cache
	return filter_gear(out)


static func instance_no(e: Dictionary) -> int:
	return int(str(e.get("instanceId", "xg:0")).get_slice(":", 1))


## $gameParty.weapons()/armors()：YEP independentItemSort 按基础 ID 排，同基础保持实例先后（正式版运行时读数）；
## 「序号/9,999」的序号即在这里的位置，物品页、装备页、商店出售共用，筛选与排序后不重编
static func bag_gear(kind: String, presort_keys := false) -> Array:
	# installAlienationHide 包 Game_Party.weapons／armors：隐藏生效时不列残响（O-283；读档迁移已移走，这里兜底）
	var list := XAlienHide.filter_gear(XState.current.gear.filter(func(e): return e.kind == kind))
	if presort_keys:
		var keyed := list.map(func(e): return [[int(e.base), instance_no(e)], e])
		keyed.sort_custom(func(a, b): return a[0] < b[0])
		return keyed.map(func(row): return row[1])
	list.sort_custom(func(a, b): return [int(a.base), instance_no(a)] < [int(b.base), instance_no(b)])
	return list


## Codex installEquipmentStatusRuntime 的 makeItemList：装备按检索条件（gear_filter，没有时用默认条件）筛选并排序，
## 排序选择取配置；「位置」只在物品页生效（仅背包＝carry、仅已装备＝owner）。
func filter_gear(list: Array) -> Array:
	var f: Dictionary = (gear_filter if not gear_filter.is_empty() else XGearQuery.default_view()).duplicate()
	var stored := XGearQuery.sort_settings(XConfig.equipment_sort())
	f.sort = stored.sort
	f.sortTerm = stored.term
	var out := XGearQuery.filter_entries(list, f)
	match str(f.scope):
		"bag":
			out = out.filter(func(e): return e.has("carry"))
		"worn":
			out = out.filter(func(e): return e.has("owner"))
	return out


func _rows() -> int:
	return floori((LIST_RECT.size.y - XMVWindow.PADDING * 2) / LH)


func _current() -> Dictionary:
	var d := entries()
	return d[_index].rec if _index >= 0 and _index < d.size() else {}


## 升级材料：持有的、带升级效果且适用于这类装备的物品（Window_UpgradeItemList）
func materials() -> Array:
	var s := XState.current
	var out := []
	var ids := s.items.keys().map(func(k): return int(k))
	ids.sort()
	for id in ids:
		var rec := XDB.rec("Items", id)
		var data := XGearUpgrade.rule(rec)
		if data.is_empty() or data.get(str(_item.get("kind", "")), []).is_empty():
			continue
		var types: Array = data.get(str(_item.kind) + "Types", []).map(func(v): return int(v))
		if not types.has(0) and not types.has(int(_item.get("wtypeId" if _item.kind == "weapon" else "atypeId", 0))):
			continue
		out.append({"rec": rec, "count": s.item_count(id)})
	return out


func _material() -> Dictionary:
	var d := materials()
	return d[_up_index].rec if _up_index >= 0 and _up_index < d.size() else {}


## 宝珠列表（Window_AugmentItemList）：[{rec（取下行为 {}）, count, enabled}]
func augments() -> Array:
	return XOrbs.list(_item, _aug_slot, XState.current)


func _augment_row() -> Dictionary:
	var d := augments()
	return d[_aug_index] if _aug_index >= 0 and _aug_index < d.size() else {}


## $gameParty.canUse：菜单里能用（occasion 0／2）且持有；不看效果范围——没有目标的（范围 0 等）在 determineItem 里直接用。
## 导入角色平衡包了 canUse：禁用号角全否（「使用」灰）。
func _usable(item: Dictionary) -> bool:
	var s := XState.current
	return not item.has("instanceId") and [0, 2].has(int(item.get("occasion", 0))) and not XImportedBalance.is_disabled_horn(item, s) and not XCat.horn_blocked(s, item) \
		and (not XRimuru.is_rimuru_horn(item) or XImportedBalance.rimuru_horn_on_sale(s)) \
		and s.item_count(int(item.get("id", 0))) > 0 and XItemMarks.can_acquire_item(s, item) \
		and not XFabaoFeed.is_pill(int(item.get("id", 0)))  # 法宝经验丹不能用（O-401）


func _make_actions() -> void:
	var label := "\\i[%d]\\c[0]%s" % [int(_item.get("iconIndex", 0)), str(_item.get("name", ""))]
	var use_text := str(XDB.plugin("YEP_ItemCore").get("Use Command", "使用 %1")).replace("%1", label)
	if XTianqiLedger.pill_delisted(int(_item.get("id", 0))) and not _item.has("instanceId"):
		use_text += "（%s）" % XTianqiLedger.PILL_NOTICE  # 天启篇丹药下架（伤害加成总账期三）：不可用并提示
	_actions = [{"text": use_text, "symbol": "use", "enabled": _usable(_item)}]
	if _item.has("instanceId"):
		_actions.append({"text": str(XDB.plugin("YEP_X_ItemUpgradeSlots").get("Upgrade Command", "升级 %1")).replace("%1", label), "symbol": "upgrade", "enabled": true})
		_actions.append_array(augment_actions(_item))
		_actions.append_array(XFabaoFeed.actions(XState.current, _item))  # 法宝吃装备（O-401）
	else:
		_actions.append({"text": "道具置顶", "symbol": "top", "enabled": true})
	_actions.append({"text": "出售锁定", "symbol": "lock", "enabled": true})
	_actions.append({"text": "取消", "symbol": "cancel", "enabled": true})


## Window_ItemActionCommand.addAugmentSlots：每个孔一行（ext＝孔号；不能卸下的孔 augmentSlotEnable 为假时灰显）
static func augment_actions(item: Dictionary) -> Array:
	var out := []
	if str(XDB.plugin("YEP_X_AttachAugments").get("Enable Augments", "true")) != "true":
		return out
	XOrbs.ensure(item)
	var tq := XTianqiOrbs.on()
	var fmt := "\\c[16]%1：\\c[0]%2" if tq else str(XDB.plugin("YEP_X_AttachAugments").get("Augment Slot Format", "\\c[16]%1:\\c[0] %2"))
	for i in range(item.augmentSlots.size()):
		var slot_lbl := str(item.augmentSlots[i]).replace("宝珠", "孔") if tq else str(item.augmentSlots[i])
		var text := fmt.replace("%1", slot_lbl).replace("%2", augment_name(item, i))
		out.append({"text": text, "symbol": "augment", "enabled": item.augmentSlotEnable[i] != false, "ext": i})
	return out


## getAugmentSlotItemName／drawAugmentData：\\i[图标]名字，空孔（或宝珠已不存在）为 No Augment Text
static func augment_name(item: Dictionary, slot: int) -> String:
	var gem := XOrbs.gem_in_slot(item, slot)
	if gem.is_empty():
		return str(XDB.plugin("YEP_X_AttachAugments").get("No Augment Text", "\\c[7]- 空 -"))
	return "\\i[%d]%s" % [int(gem.get("iconIndex", 0)), str(gem.get("name", ""))]


# ---- 刷新 ----
func _refresh() -> void:
	var n_cat: int = XShop.CATEGORIES.size()
	cat_win.up_arrow = _cat_top > 0
	cat_win.down_arrow = _cat_top < n_cat - CAT_ROWS
	var n := entries().size() if _mode in ["category", "list"] else (materials().size() if _mode == "upgrade" else (augments().size() if _mode == "augment" else 0))
	var top := _up_top if _mode == "upgrade" else (_aug_top if _mode == "augment" else _top)
	list_win.up_arrow = _mode in ["list", "category", "upgrade", "augment"] and top > 0
	list_win.down_arrow = _mode in ["list", "category", "upgrade", "augment"] and top < n - _rows()
	var actor_mode := _mode == "actor"
	for w in [cat_win, status_win, list_win, info_win]:
		w.visible = not actor_mode
	actor_win.visible = actor_mode
	bulk_win.visible = not _bulk.is_empty() and not _bulk_busy
	treasure_win.visible = str(_treasure.get("state", "")) == "quantity"
	treasure_win.refresh()
	treasure_buttons.queue_redraw()
	_sync_gear()
	for w in [cat_win, status_win, list_win, info_win, actor_win, bulk_win]:
		w.refresh()
	bulk_buttons.queue_redraw()
	if toolbar != null:
		var gear := entries().filter(func(e): return XItemMarks.is_gear(e.rec)).size()
		(toolbar.get_child(0) as Button).text = "检索宝珠" if can_search_orbs() else XGearSearch.toolbar_label(not gear_filter.is_empty(), gear)
	_update_help()
	if skin != null:
		skin.sync()


## gearShown43：物品列表活动、选中的是装备
func gear_shown() -> bool:
	return gear_detail != null and skin == null and _mode == "list" and XItemMarks.is_gear(_current())


## refreshGear43：详情三块与信息窗二选一
func _sync_gear() -> void:
	if gear_detail == null:
		return
	var on := gear_shown()
	gear_detail.set_visible(on)
	if on:
		info_win.visible = false
		gear_detail.set_item(_current())


## gearTab43：Tab 在两个页签间切换
func _gear_tab() -> void:
	gear_detail.choose(gear_detail.tab_index() + 1)


## updateHelp：列表/材料列表的选中行；新物品停上去即记为看过（光标离开后不再画 NEW）
func _update_help() -> void:
	if power_page != null or not _treasure.is_empty():
		help_card.visible = false
		return
	var rec := {}
	var row := -1
	match _mode:
		"list":
			rec = _current()
			row = _index - _top
		"upgrade":
			rec = _material()
			row = _up_index - _up_top
		"augment":
			rec = _augment_row().get("rec", {})
			row = _aug_index - _aug_top
		"action":
			return
	if rec != _pending_seen:
		_commit_seen()
		if _mode in ["list", "upgrade", "augment"] and XItemRow.shows_new(XState.current, rec):
			_pending_seen = rec
	if skin != null and skin.layout != null:   # 新界面右边另有详情牌，旧说明卡一直藏着：不排版（T907，一次十来毫秒）
		help_card.visible = false
	else:
		help_card.show_for(rec if row >= 0 and not gear_shown() else {})
	if help_card.visible and _mode in ["upgrade", "augment"]:
		help_card.append_rows(XTianqiGemPower.preview_rows(_item, rec, _mode, _aug_slot))  # T164 镶嵌预览：镶在这件装备上的实际值（期四开着才有）
	if help_card.visible:
		help_card.place_for_row(Rect2(LIST_RECT.position + Vector2(0, XMVWindow.PADDING + row * LH), Vector2(LIST_RECT.size.x, LH)))
	# 用道具的结果提示：光标换了行（或回到分类、进了升级／宝珠列表）才被说明盖掉；选人阶段只是暂时隐藏
	if not _notice.is_empty():
		if _mode == "list" and _index == int(_notice.index):
			if skin == null:
				_paint_notice()
		elif _mode != "actor":
			_notice = {}


func _commit_seen() -> void:
	if not _pending_seen.is_empty():
		XState.current.mark_seen(_pending_seen)
	_pending_seen = {}


func _is_new_drawn(rec: Dictionary) -> bool:
	return XItemRow.shows_new(XState.current, rec)


# ---- 绘制 ----
func _paint_cat(c: XMVCanvas) -> void:
	for i in range(XShop.CATEGORIES.size()):
		var y := (i - _cat_top) * LH
		if y < 0 or y >= c.size.y:
			continue
		if i == _cat:
			c.cursor(Rect2(0, y, c.size.x, LH), _mode == "category")
		c.text(XShop.CATEGORIES[i][0], 6, y, c.size.x - 12, "center")


func _paint_status(c: XMVCanvas) -> void:
	var item := {}
	match _mode:
		"list":
			item = _current()
		"action", "upgrade", "augment", "actor":
			item = _item
	XItemStatusPainter.paint(c, item)


func _paint_list(c: XMVCanvas) -> void:
	match _mode:
		"category", "list":
			var d := entries()
			for i in range(_top, mini(d.size(), _top + _rows())):
				var y := (i - _top) * LH
				if _mode == "list" and i == _index:
					c.cursor(Rect2(0, y, c.size.x, LH))
				XItemRow.paint(c, d[i].rec, y, XItemRow.right_text(d[i]), 1.0, _is_new_drawn(d[i].rec))
			# Native refresh retains the inactive cursor until the forget flow returns,
			# including the empty row left by consuming the last selected token.
			if power_page != null and _index >= d.size() and _index >= _top and _index < _top + _rows():
				c.cursor(Rect2(0,(_index-_top)*LH,c.size.x,LH),false)
		"action":
			for i in range(_actions.size()):
				var y := i * LH
				if i == _act:
					c.cursor(Rect2(0, y, c.size.x, LH))
				var t := XMVText.new(XMVText.convert_escapes(str(_actions[i].text)), 6, y, c.size.x - 12)
				t.run()
				XMVText.paint(c, t.glyphs, 0, 0, 1.0 if _actions[i].enabled else XUI.DIM.a)
		"upgrade":
			var d := materials()
			for i in range(_up_top, mini(d.size(), _up_top + _rows())):
				var y := (i - _up_top) * LH
				if i == _up_index:
					c.cursor(Rect2(0, y, c.size.x, LH))
				var ok := XGearUpgrade.reason(_item, d[i].rec, int(d[i].count)) == ""
				XItemRow.paint(c, d[i].rec, y, XItemRow.right_text(d[i]), 1.0 if ok else XUI.DIM.a, _is_new_drawn(d[i].rec))
		"augment":
			var d := augments()
			for i in range(_aug_top, mini(d.size(), _aug_top + _rows())):
				var y := (i - _aug_top) * LH
				if i == _aug_index:
					c.cursor(Rect2(0, y, c.size.x, LH))
				if d[i].rec.is_empty():
					# drawEmptyIcon：Remove Augment 文字从行首画（图标 x 2、文字 x 36）
					var t := XMVText.new(XMVText.convert_escapes(str(XDB.plugin("YEP_X_AttachAugments").get("Remove Augment", "\\i[1348]取下镶嵌物"))), 0, y, c.size.x)
					t.run()
					XMVText.paint(c, t.glyphs)
				else:
					XItemRow.paint(c, d[i].rec, y, XItemRow.right_text(d[i]), 1.0 if d[i].enabled else XUI.DIM.a, _is_new_drawn(d[i].rec))


## 上一次画信息窗时正文的底边、给底部提示留出的高度（专项核不重叠用）
var info_bottom := 0.0
var info_reserve := 0.0


func _paint_info(c: XMVCanvas) -> void:
	var item := _current() if _mode == "list" else (_item if _mode in ["action", "upgrade", "augment"] else {})
	var lines := XHelpCard.fabao_feed_lines(item) if _mode == "action" and not item.is_empty() else []
	info_reserve = LH * lines.size()
	info_bottom = paint_info(c, item, info_reserve)
	_paint_fabao_feed(c, lines)


## T588：打开法宝操作菜单（吞噬升级的「喂入」几行）时，信息窗底部写当前法宝等级与这一级的最低装备品级（西游档；其他情形没有行）
static func _paint_fabao_feed(c: XMVCanvas, lines: Array) -> void:
	var y := c.size.y - LH * lines.size()
	for r in lines:
		c.text(str(r[0]), 6.0, y, c.size.x - 12.0, "left", XQuality.parse_rgba(str(r[2])), XUI.FONT_SIZE, LH)
		y += LH


## 底部要留 reserve 高度给提示时（核查 P2-3），强化记录多到放不下就分栏排（2～4 栏，一条不少）；reserve 为 0 照原版一栏
static func history_columns(item: Dictionary, reserve: float, height: float) -> int:
	if reserve <= 0.0 or not item.has("instanceId"):
		return 1
	var base := XGear.template(str(item.kind), int(item.base))
	var count: int = (item.get("upgrades", []) as Array).size() if int(base.get("upgradeSlots", 0)) > 0 else 0
	var other := 1 + (1 if int(base.get("upgradeSlots", 0)) >= 0 else 0)  # 名字行、剩余插槽行
	var aug := XDB.plugin("YEP_X_AttachAugments")
	if str(aug.get("Show Augment Info", "true")) == "true":
		XOrbs.ensure(item)
		other += (1 if str(aug.get("Info Title", "镶嵌物")) != "" else 0) + item.augmentSlots.size()
	var cols := 1
	while cols < 4 and (other + ceili(count / float(cols))) * LH > height - reserve:
		cols += 1
	return cols


## Window_ItemInfo（YEP_ItemCore＋YEP_X_ItemUpgradeSlots，正式版把插槽行右移 215）；返回画到的底边
static func paint_info(c: XMVCanvas, item: Dictionary, reserve := 0.0) -> float:
	if item.is_empty():
		return 0.0
	var dx := 6.0
	var dw := c.size.x - dx * 2
	c.icon(int(item.get("iconIndex", 0)), dx + 2, 2)
	c.text(XQuality.list_name(item), dx + 36, 0, dw - 36, "left", XGear.color(item), XUI.FONT_SIZE, LH)
	XItemRow.paint_magic_level(c, item, dx, 0)
	if not item.has("instanceId"):
		return LH
	var dy := LH
	var base := XGear.template(str(item.kind), int(item.base))
	if int(base.get("upgradeSlots", 0)) >= 0:
		c.text(str(XDB.plugin("YEP_X_ItemUpgradeSlots").get("Slots Available", "插槽可用")), dx + SLOT_SHIFT, dy, dw, "left", XUI.SYSTEM, XUI.FONT_SIZE, LH)
		var total := "/" + XMenu._group(int(item.get("originalUpgradeSlots", base.get("upgradeSlots", 0))))
		c.text(total, dx, dy, dw, "right", XUI.TEXT, XUI.FONT_SIZE, LH)
		var left := int(item.get("upgradeSlots", 0))
		c.text(XMenu._group(left), dx, dy, dw - c.text_width(total), "right", XUI.POWER_DOWN if left <= 0 else XUI.TEXT, XUI.FONT_SIZE, LH)
		dy += LH
	if int(base.get("upgradeSlots", 0)) > 0:
		var fmt := str(XDB.plugin("YEP_X_ItemUpgradeSlots").get("Slot Format", "\\}插入%1: %2\\{"))
		var history: Array = item.get("upgrades", [])
		var cols := history_columns(item, reserve, c.size.y)
		for i in range(history.size()):
			var mat := XDB.rec("Items", int(history[i].get("item", 0)))
			var applied := "\\i[%d]%s" % [int(mat.get("iconIndex", 0)), str(history[i].get("name", mat.get("name", "")))]
			var x := dx + SLOT_SHIFT if cols == 1 else dx + dw / cols * (i % cols)
			var t := XMVText.new(XMVText.convert_escapes(fmt.replace("%1", str(i + 1)).replace("%2", applied)), x, dy, dw if cols == 1 else 0.0)  # 分栏不自动换行（换行按整窗宽比绝对 x，传栏宽会一直换行）
			t.run()
			XMVText.paint(c, t.glyphs)
			if i % cols == cols - 1 or i == history.size() - 1:
				dy += LH
	# YEP_X_AttachAugments drawAugmentInfo（正式版标题左移 38、宝珠行右移 220）
	var aug := XDB.plugin("YEP_X_AttachAugments")
	if str(aug.get("Show Augment Info", "true")) != "true":
		return dy
	var title := str(aug.get("Info Title", "镶嵌物"))
	if title != "":
		c.text(title, dx - 38, dy, dw, str(aug.get("Title Alignment", "center")), XUI.SYSTEM, XUI.FONT_SIZE, LH)
		dy += LH
	XOrbs.ensure(item)
	for i in range(item.augmentSlots.size()):
		var t := XMVText.new(XMVText.convert_escapes(augment_name(item, i)), dx + 220, dy, dw)
		t.run()
		XMVText.paint(c, t.glyphs)
		dy += LH
	return dy


## Window_MenuActor：每行 173；头像 144 竖直居中 (x+1)；名字 (158,0)、Lv (158,36)；HP/MP/TP 在 x 314、宽 = 内容宽 − 326
func _paint_actors(c: XMVCanvas) -> void:
	var members := XState.current.members()
	var all := _for_all()
	for i in range(_actor_top, mini(members.size(), _actor_top + ACTOR_ROWS)):
		var y := (i - _actor_top) * ACTOR_ROW_H
		if all or i == _actor:
			c.cursor(Rect2(0, y, c.size.x, ACTOR_ROW_H))
		var a: XActor = members[i]
		c.face(str(a.data().get("faceName", "")), int(a.data().get("faceIndex", 0)), 1, y + floorf((ACTOR_ROW_H - 144.0) / 2.0))
		c.text(a.display_name(), 158, y, 168, "left", XUI.TEXT, XUI.FONT_SIZE, LH)
		var lv_w := c.text_width("Lv")
		c.text("Lv", 158, y + LH, lv_w, "left", XUI.SYSTEM, XUI.FONT_SIZE, LH)
		c.text(XMenu._group(a.level), 158 + lv_w, y + LH, c.text_width(XMenu._group(a.max_level())), "right", XUI.TEXT, XUI.FONT_SIZE, LH)
		var gx := 314.0
		var gw := c.size.x - gx - 12.0
		_current_max(c, "HP", a.hp, a.mhp, gx, y + LH, gw, "hp")
		_current_max(c, "MP", a.mp, a.mmp, gx, y + LH * 2, gw, "mp")
		var tp: Array = XUI.GAUGES.tp
		c.gauge(gx, y + LH * 3, gw, a.tp / a.max_tp(), tp[0], tp[1], LH)
		c.text("TP", gx, y + LH * 3, 44, "left", XUI.SYSTEM, XUI.FONT_SIZE, LH)
		c.text(str(int(a.tp)), gx + gw - 64, y + LH * 3, 64, "right", XUI.TEXT, XUI.FONT_SIZE, LH)


static func _current_max(c: XMVCanvas, label: String, cur: float, mx: float, x: float, y: float, w: float, kind: String) -> void:
	var cols: Array = XUI.GAUGES[kind]
	c.gauge(x, y, w, cur / maxf(mx, 1.0), cols[0], cols[1], LH)
	c.text(label, x, y, 44, "left", XUI.SYSTEM, XUI.FONT_SIZE, LH)
	var current := XXiyouNumber.grouped(cur)
	var maximum := XXiyouNumber.grouped(mx)
	var vw := c.text_width(maximum)
	var sw := c.text_width("/")
	if XXiyouNumber.large(cur) != "" or XXiyouNumber.large(mx) != "":
		var available := maxf(w - c.text_width(label) - 4.0, 1.0)
		vw = maxf(vw, c.text_width(current))
		if vw * 2.0 + sw > available:
			c.text(current, x + w - available, y, available, "right", XUI.TEXT, XUI.FONT_SIZE, LH)
			return
	c.text(current, x + w - vw * 2 - sw, y, vw, "right", XUI.TEXT, XUI.FONT_SIZE, LH)
	c.text("/", x + w - vw - sw, y, sw, "right", XUI.TEXT, XUI.FONT_SIZE, LH)
	c.text(maximum, x + w - vw, y, vw, "right", XUI.TEXT, XUI.FONT_SIZE, LH)


# ---- 操作 ----
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		_touched = false
	if _upgrade_confirm != null and is_instance_valid(_upgrade_confirm):
		if _upgrade_confirm.handle_input(event):
			XKeyMap.handled(self)
		return
	if search_panel != null or orb_search != null or power_page != null:
		return
	if not _treasure.is_empty():
		_treasure_input(event)
		return
	if _bulk_busy or not _bulk.is_empty():
		_bulk_input(event)
		return
	if skin != null and skin.input(event):
		XKeyMap.handled(self)
		return
	var handled := true
	if event.is_action_pressed("ui_cancel"):
		_cancel()
	elif event.is_action_pressed("ui_accept"):
		_ok()
	elif event.is_action_pressed("ui_down", true):
		_move(1, not event.is_echo())
		_refresh()
	elif event.is_action_pressed("ui_up", true):
		_move(-1, not event.is_echo())
		_refresh()
	elif gear_shown() and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		_gear_tab()
	elif XMenu.page_dir(event) != 0 and _mode in ["category", "list", "upgrade", "augment"]:
		_page(XMenu.page_dir(event))
		_refresh()
	else:
		handled = false
	if handled:
		XKeyMap.handled(self)


## 通用翻页（Scene_Item 的分类、物品列表与升级、强化材料窗都不接管 pageup／pagedown）
func _page(d: int) -> void:
	var before := _cursor_state()
	_page_inner(d)
	_cursor_se(before)


func _page_inner(d: int) -> void:
	match _mode:
		"category":
			var before := _cat
			var r := XMenu.page(_cat_top, _cat, XShop.CATEGORIES.size(), CAT_ROWS, d)
			_cat_top = r[0]
			_cat = r[1]
			if _cat != before:
				_top = 0
		"list":
			var r := XMenu.page(_top, _index, entries().size(), _rows(), d)
			_top = r[0]
			_index = r[1]
		"upgrade":
			var r := XMenu.page(_up_top, _up_index, materials().size(), _rows(), d)
			_up_top = r[0]
			_up_index = r[1]
		"augment":
			var r := XMenu.page(_aug_top, _aug_index, augments().size(), _rows(), d)
			_aug_top = r[0]
			_aug_index = r[1]


## Window_Selectable.processCursorMove／onTouch：同一窗口里光标换了行才响光标音（ui14；原来物品页移动、翻页、点选都不响）
var _clicked_ok := false


func _cursor_state() -> Array:
	return [_mode, _cat, _index, _act, _up_index, _aug_index, _actor]


func _cursor_se(before: Array) -> void:
	if before[0] == _mode and before != _cursor_state():
		XSound.system(0)


func _move(d: int, wrap: bool) -> void:
	var before := _cursor_state()
	_move_inner(d, wrap)
	_cursor_se(before)


func _move_inner(d: int, wrap: bool) -> void:
	match _mode:
		"category":
			_cat = XMenu._move(_cat, d, XShop.CATEGORIES.size(), wrap)
			_cat_top = XMenu._scroll_to(_cat, _cat_top, CAT_ROWS)
			_top = 0
			if XUiSkin.on():   # T050：键盘在分类态切分类也回第 1 页（与翻页件的环切换一致，西游档不变）
				_index = 0
		"list":
			var n := entries().size()
			if n > 0:
				_index = XMenu._move(_index, d, n, wrap)
				_top = XMenu._scroll_to(_index, _top, _rows())
		"action":
			_act = XMenu._move(_act, d, _actions.size(), wrap)
		"upgrade":
			var n := materials().size()
			if n > 0:
				_up_index = XMenu._move(_up_index, d, n, wrap)
				_up_top = XMenu._scroll_to(_up_index, _up_top, _rows())
		"augment":
			var n := augments().size()
			if n > 0:
				_aug_index = XMenu._move(_aug_index, d, n, wrap)
				_aug_top = XMenu._scroll_to(_aug_index, _aug_top, _rows())
		"actor":
			if not _for_all() and _scope() != 11:
				_actor = XMenu._move(_actor, d, XState.current.members().size(), wrap)
				_actor_top = XMenu._scroll_to(_actor, _actor_top, ACTOR_ROWS)


func _ok() -> void:
	_ok_inner()
	_refresh()


func _ok_inner() -> void:
	match _mode:
		"category":
			XSound.system(1)
			_mode = "list"
			_index = clampi(_index, 0, maxi(0, entries().size() - 1))
			_top = XMenu._scroll_to(_index, _top, _rows())
		"list":
			var rec := _current()
			if rec.is_empty():
				XSound.system(3)
				return
			XSound.system(1)
			_commit_seen()
			_item = rec
			_make_actions()
			_act = 0
			_mode = "action"
		"action":
			var a: Dictionary = _actions[_act]
			if not a.enabled:
				XSound.system(3)
				return
			XSound.system(1)
			match str(a.symbol):
				"use":
					# Scene_ItemBase.determineItem：对队友的先选人，否则直接用
					if _scope() in [7, 8, 9, 10, 11]:
						_open_actor()
					else:
						_use_direct()
				"upgrade":
					_mode = "upgrade"
					_up_index = 0
					_up_top = 0
				"augment":
					_open_augment(int(a.ext))
				"feed":
					XToast.show_text(XFabaoFeed.feed_grade(XState.current, _item, int(a.ext)), true)
					_make_actions()
					_act = clampi(_act, 0, _actions.size() - 1)
				"top", "lock":
					# 物品的 _item 是列表里加了标记名的副本，改的是原记录；做完换成新的显示副本，操作菜单随之重画
					var s := XState.current
					var orig := _item if XItemMarks.is_gear(_item) else XDB.rec("Items", int(_item.id))
					var msg := XItemMarks.toggle_top(s, orig) if a.symbol == "top" else XItemMarks.toggle_lock(s, orig)
					if msg != "":
						XToast.show_text(msg, true)
					_item = XItemMarks.decorate(s, orig)
					_make_actions()
				"cancel":
					_mode = "list"
		"upgrade":
			var rec := _material()
			if rec.is_empty() or not XState.current.owns_gear(_item) or XGearUpgrade.reason(_item, rec, XState.current.item_count(int(rec.id))) != "":
				XSound.system(3)
				return
			var locked_rw := XTianqiRunewords.locked_recipe_if_inlay(_item, int(rec.id), XState.current)
			if not locked_rw.is_empty():
				_open_locked_rw_confirm(rec, locked_rw)
				return
			_apply_upgrade(rec)
		"augment":
			var row := _augment_row()
			if row.is_empty() or not row.enabled:
				XSound.system(3)
				return
			# onAugmentListOk：镶嵌（Codex 外层不通过时蜂鸣并提示），刷新后回到操作菜单原行；确定音是装备音效
			XSound.system(4)
			var reason := XOrbs.apply(_item, row.rec, _aug_slot, XState.current)
			if reason != "":
				XSound.system(3)
				XToast.show_text(reason, true)
			_close_augment()
		"actor":
			_use()


## T1010 P2-2：执行符文／强化材料镶嵌（扣材料与插槽并刷新列表）
func _apply_upgrade(rec: Dictionary) -> void:
	if rec.is_empty() or not XGearUpgrade.apply(XState.current, _item, int(rec.id)):
		XSound.system(3)
		return
	XSound.system(1)
	_up_index = clampi(_up_index, 0, maxi(0, materials().size() - 1))


## T1010 P2-2：镶嵌凑成当前层数尚未解锁的启封符文之语时，扣材料前复用现成统一确认弹窗 XSkinConfirm 提示
func _open_locked_rw_confirm(rec: Dictionary, locked_rw: Dictionary) -> void:
	if _upgrade_confirm != null and is_instance_valid(_upgrade_confirm):
		_upgrade_confirm.close()
	var fl := XTianqiRunewords.unlock_floor(int(locked_rw.get("tier", 1)))
	var cur := XTianqiRunewords.top_floor(XState.current)
	var rw_name := str(locked_rw.get("name", ""))
	XSound.system(3)
	_upgrade_confirm = XSkinConfirm.open(self, {
		"title": "符文之语尚未解锁",
		"body": "「%s」第 %d 层解锁（当前第 %d 层）。\n现在镶嵌不会触发该符文之语，材料与插槽仍会消耗，达到层数后也不会自动补成。仍要继续镶嵌吗？" % [rw_name, fl, cur],
		"buttons": ["仍要镶嵌", "取消"],
		"danger": true,
	})
	_upgrade_confirm.chosen.connect(func(i: int):
		var d := _upgrade_confirm
		_upgrade_confirm = null
		if d != null and is_instance_valid(d):
			d.close()
		if i == 0:
			_apply_upgrade(rec)
			_refresh()
		else:
			XSound.system(2))
	_upgrade_confirm.cancelled.connect(func():
		var d := _upgrade_confirm
		_upgrade_confirm = null
		if d != null and is_instance_valid(d):
			d.close()
		XSound.system(2))


## onActionAugment：孔已失效时（孔位变化）提示并留在操作菜单
func _open_augment(slot: int) -> void:
	XOrbs.ensure(_item)
	if not XOrbs.valid_slot(_item, slot):
		XSound.system(3)
		XToast.show_text(XOrbs.TOAST_SLOT, true)
		_make_actions()
		return
	_mode = "augment"
	_aug_slot = slot
	_aug_index = 0
	_aug_top = 0


## onAugmentListCancel：回到操作菜单（停在原行），下次打开列表从第一行起
func _close_augment() -> void:
	_commit_seen()
	_make_actions()
	_act = clampi(_act, 0, _actions.size() - 1)
	_mode = "action"
	_aug_index = 0
	_aug_top = 0


func _cancel() -> void:
	_cancel_inner()
	_refresh()


func _cancel_inner() -> void:
	XSound.system(2)
	match _mode:
		"category":
			_commit_seen()
			closed.emit()
		"list":
			_commit_seen()
			_mode = "category"
		"action":
			_mode = "list"
		"upgrade":
			_commit_seen()
			_mode = "action"
		"augment":
			_close_augment()
		"actor":
			_mode = "list"


# ---- 使用物品（Scene_ItemBase）----
func _scope() -> int:
	return int(_item.get("scope", 0))


func _for_all() -> bool:
	return _scope() in [8, 10]


## determineItem：对队友的物品打开选人窗（全体时光标全选，对使用者时固定在使用者）
func _open_actor() -> void:
	_mode = "actor"
	_actor = 0
	_actor_top = 0


func _targets() -> Array:
	var members := XState.current.members()
	if _for_all():
		return members
	return [members[clampi(_actor, 0, members.size() - 1)]]


## 新界面「给谁用」：rec 用在 t 身上有没有效（同 _effective，不改 _item）
func _effective_for(rec: Dictionary, t: XActor) -> bool:
	var keep := _item
	_item = rec
	var ok := _effective(t)
	_item = keep
	return ok


## Game_Action.testApply：至少一个对象有效才能用，否则蜂鸣
func _effective(t: XActor) -> bool:
	if t.is_dead() != (_scope() in [9, 10]):
		return false
	var pill := XPercentPills.valid(_item, t)  # 淬元丹（Codex_PercentPills 的 hasItemAnyValidEffects 包装）：没满 20 颗才有效
	if pill >= 0:
		return pill == 1
	var sec := XTianqiSecrets.item_effective(t, _item)  # 天启篇秘籍格：满格或已学不可用
	if sec >= 0:
		return sec == 1
	for e in _item.get("effects", []):
		match int(e.code):
			11:
				if t.hp < t.mhp or float(e.value1) < 0.0 or float(e.value2) < 0.0:
					return true
			12:
				if t.mp < t.mmp or float(e.value1) < 0.0 or float(e.value2) < 0.0:
					return true
			21:
				if not t.is_state_affected(int(e.dataId)):
					return true
			22:
				if t.state_ids.has(int(e.dataId)):
					return true
			43:
				var sid43 := int(e.dataId)
				if XPowerBooks.is_power(sid43):
					if XPowerBooks.can_learn(t, sid43):
						return true
				elif not t.skill_ids.has(sid43):
					if XTianqi.active(XState.current) and int(XDB.rec("Skills", sid43).get("stypeId", 0)) == 5 and XPassiveBooks.learned(t).size() >= float(XState.current.variable(9)):
						continue   # T954 P3-3：启封下抽奖被动已达上限不标可用、不误扣再退书回地图
					return true
			44:
				if int(e.dataId) == 1510 and XTianqi.active(XState.current):
					continue   # T954 P3-2：血脉书 CE1510 仅清固定 90 号角色，对已学会本血脉的目标无用，启封下不白扣书
				return true
			31, 32:
				if t.buffs[int(e.dataId)] != t.buff_limit(int(e.dataId), int(e.code) == 31):
					return true
			33, 34:
				if (int(e.code) == 33 and t.buffs[int(e.dataId)] > 0) or (int(e.code) == 34 and t.buffs[int(e.dataId)] < 0):
					return true
			_:
				return true
	return false


## T954 P3-3：启封下目标未学会该抽奖被动但已达上限（不扣书、不弹回地图）
static func _lottery_limit_hit(t: XActor, item: Dictionary, s: XState) -> bool:
	for e in item.get("effects", []):
		if int(e.get("code", 0)) != 43:
			continue
		var sid := int(e.get("dataId", 0))
		if int(XDB.rec("Skills", sid).get("stypeId", 0)) == 5:
			if not t.skill_ids.has(sid) and XPassiveBooks.learned(t).size() >= float(s.variable(9)):
				return true
	return false


func _use() -> void:
	var s := XState.current
	var targets := _targets()
	var power := XPowerBooks.book_skill(_item)
	if power > 0 and targets.size() == 1:
		var reason := XPowerBooks.learn_reason(targets[0],power)
		if not reason.is_empty():
			XSound.system(3)
			XToast.show_text(reason,true)
			return
	if targets.size() == 1:
		var sec_reason := XTianqiSecrets.item_learn_reason(targets[0], _item)
		if not sec_reason.is_empty():
			XSound.system(3)
			XToast.show_text(sec_reason, true)
			return
		if XTianqi.active(s) and _lottery_limit_hit(targets[0], _item, s):
			XSound.system(3)
			s.item_target_actor_id = targets[0].actor_id
			XToast.show_text(XPassiveBooks.limit_message(s), true)
			return
		if XRimuru.is_stone_item(_item) and XRimuru.xiyou_save_on(s):
			var st_res := XRimuru.use_stone(s, targets[0], int(_item.get("id", 0)))
			XSound.system(22 if bool(st_res.ok) else 3)
			show_notice(str(st_res.msg))
			return
	if s.item_count(int(_item.get("id", 0))) <= 0 or not targets.any(func(t): return _effective(t)):
		XSound.system(3)
		return
	if _open_bulk(targets, true):
		return
	XSound.system(22)   # SoundManager.playUseItem
	# Scene_Item.user：可行动角色中药物知识 pha 最大者；与战斗共用效果栏实现。
	var logic := XBattleLogic.new()
	logic.state = s
	var movable := s.members().filter(func(a): return logic.can_move(a))
	if movable.is_empty():
		XSound.system(3)
		return
	var user: XActor = movable[0]
	for a in movable:
		if a.pha > user.pha:
			user = a
	if targets.size() == 1:
		s.item_target_actor_id = targets[0].actor_id
	var ctx := XItemBagReturn.begin(s, XDB.rec("Items", int(_item.id)), _cat, _index)
	# Native useItem consumes first; a full-capacity effect refunds afterward (also at max stack).
	if bool(_item.get("consumable", true)):
		s.gain_item(int(_item.id), -1)
	for t in targets:
		if t.is_dead() != (_scope() in [9, 10]):
			continue
		for e in _item.get("effects", []):
			logic._effect(user, t, e, {"skill": _item, "hp": 0.0, "mp": 0.0, "added": [], "removed": []})
		XPercentPills.apply(_item, t)  # 淬元丹 applyItemUserEffect 包装：计数 +1
	_after_use(ctx)


## 不对队友的物品（determineItem 的 else）：useItem 不经选人、没有对象，消耗后只做全局效果
func _use_direct() -> void:
	var s := XState.current
	if s.item_count(int(_item.get("id", 0))) <= 0:
		XSound.system(3)
		return
	var sec_reason := XTianqiSecrets.item_learn_reason(null, _item, s)
	if not sec_reason.is_empty():
		XSound.system(3)
		XToast.show_text(sec_reason, true)
		return
	var rimuru_reason := XRimuru.horn_use_block_reason(s, _item)
	if not rimuru_reason.is_empty():
		XSound.system(3)
		XToast.show_text(rimuru_reason, true)
		return
	if int(_item.get("id",0)) == XPowerBooks.FORGET_ITEM:
		_open_power_forget()
		return
	if _open_treasure():
		return
	if _open_bulk([], false):
		return
	XSound.system(22)   # SoundManager.playUseItem
	var ctx := XItemBagReturn.begin(s, XDB.rec("Items", int(_item.id)), _cat, _index)
	var is_rm_horn := XRimuru.is_rimuru_horn(_item)
	var rm_legacy := is_rm_horn and not XImportedBalance.rimuru_gate_met() and XImportedBalance.rimuru_horn_on_sale(s)
	if bool(_item.get("consumable", true)):
		s.gain_item(int(_item.id), -1)
	if XFleeSpirit.is_feedback_item(_item):
		XFleeSpirit.apply_feedback_use(s)  # T787：使用「一份反馈」获得 250 金币
		_index = clampi(_index, 0, maxi(0, entries().size() - 1))
		_top = XMenu._scroll_to(_index, _top, _rows())
	if is_rm_horn:
		XRimuru.arm_horn_use(s, rm_legacy)  # T708（R2 P2-3/P2-4）：扣件后记录一次性资格与退还事务
	_after_use(ctx)


# ---- 批量服用（installBulkPillsRuntime：Scene_Item.useItem 换成数量窗）----
## 支持的丹药开数量窗并返回 true；不支持的返回 false，照原来单颗使用。库存不足或已有预约的事件时蜂鸣、不开（仍返回 true）
func _open_bulk(targets: Array, for_friend: bool) -> bool:
	var rec := XDB.rec("Items", int(_item.get("id", 0)))
	if not XBulkPills.supports(rec):
		return false
	var s := XState.current
	var available := XBulkPills.stock(s, rec)
	if available < 1 or s.peek_common_event() > 0:
		XSound.system(3)
		XToast.show_text("丹药库存不足" if available < 1 else "请先完成当前道具事件", true)
		return true
	_bulk = {"item": rec, "available": available, "number": 1, "targets": targets, "for_friend": for_friend}
	return true


## Window_ShopNumber：左右 ±1、上下 ±10，范围 1～持有数
func _bulk_change(d: int) -> void:
	var n := clampi(int(_bulk.number) + d, 1, int(_bulk.available))
	if n != int(_bulk.number):
		XSound.system(0)
	_bulk.number = n


func _bulk_input(event: InputEvent) -> void:
	if _bulk_busy:
		XKeyMap.handled(self)
		return
	var handled := true
	if event.is_action_pressed("ui_cancel"):
		_bulk_cancel()
	elif event.is_action_pressed("ui_accept"):
		_bulk_ok()
	elif event.is_action_pressed("ui_right", true):
		_bulk_change(1)
	elif event.is_action_pressed("ui_left", true):
		_bulk_change(-1)
	elif event.is_action_pressed("ui_up", true):
		_bulk_change(10)
	elif event.is_action_pressed("ui_down", true):
		_bulk_change(-10)
	else:
		handled = false
	if handled:
		XKeyMap.handled(self)
		_refresh()


## 鼠标：Window_ShopNumber 只认触摸键（减十、减一、加一、加十、确定）和右键取消；窗内其它位置的左键与滚轮不起作用
func _bulk_click(event: InputEventMouseButton) -> void:
	if _bulk_busy:
		return
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			_bulk_cancel()
		MOUSE_BUTTON_LEFT:
			var hit := _bulk_button_at(event.position - BULK_RECT.position)
			match hit:
				0: _bulk_change(-10)
				1: _bulk_change(-1)
				2: _bulk_change(1)
				3: _bulk_change(10)
				4: _bulk_ok()
	_refresh()


## 触摸键的窗体坐标矩形：Window_ShopNumber.placeButtons（间距 16，整排在窗内居中，y＝buttonY）；没显示（最近一次输入不是触摸）时没有
func _bulk_button_rects() -> Array:
	var total := -BULK_BTN_SPACING
	for w in BULK_BTN_W:
		total += w + BULK_BTN_SPACING
	var x := (BULK_RECT.size.x - total) / 2.0
	var out := []
	for i in 5:
		out.append(Rect2(x, BULK_BTN_Y, BULK_BTN_W[i], 48))
		x += BULK_BTN_W[i] + BULK_BTN_SPACING
	return out


func _bulk_button_at(p: Vector2) -> int:
	if not _touched:
		return -1
	var rs := _bulk_button_rects()
	for i in rs.size():
		if rs[i].has_point(p):
			return i
	return -1


func _draw_bulk_buttons() -> void:
	if _bulk.is_empty() or not _touched:
		return
	var path := XDB.img_path("system", "ButtonSet")
	var tex: Texture2D = load(path) if path != "" else null
	if tex == null:
		return
	var rs := _bulk_button_rects()
	for i in rs.size():
		bulk_buttons.draw_texture_rect_region(tex, rs[i], Rect2(BULK_BTN_X[i], 0, BULK_BTN_W[i], 48))


## onCodexBulkNumberCancel：关窗，回到选人（对队友）或列表
func _bulk_cancel() -> void:
	XSound.system(2)
	var ctx := _bulk
	_bulk = {}
	_bulk_restore(ctx)


## restoreSelection：还有库存且对队友时留在选人，否则回列表（光标夹在列表内）
func _bulk_restore(ctx: Dictionary) -> void:
	if XBulkPills.stock(XState.current, ctx.item) > 0 and bool(ctx.for_friend):
		_mode = "actor"
	else:
		_mode = "list"
		_index = clampi(_index, 0, maxi(0, entries().size() - 1))
		_top = XMenu._scroll_to(_index, _top, _rows())


## onCodexBulkNumberOk：数量夹在持有数内，播一次使用音效，逐颗服用；结束提示，有预约的事件就回地图
func _bulk_ok() -> void:
	var ctx := _bulk
	var s := XState.current
	var requested := mini(int(ctx.number), mini(int(ctx.available), XBulkPills.stock(s, ctx.item)))
	if requested < 1:
		_bulk_cancel()
		return
	_bulk_busy = true
	_refresh()
	XSound.system(22)   # playSeForItem
	var host := XBulkPills.EventHost.new()
	add_child(host)
	var result: Dictionary = await XBulkPills.run(host, s, ctx.item, requested, ctx.targets, bool(ctx.for_friend), _effective)
	host.queue_free()
	_bulk_busy = false
	_bulk = {}
	last_bulk = result
	_bulk_restore(ctx)
	_refresh()
	XToast.show_text(XBulkPills.notice(ctx.item, result), true)
	if s.peek_common_event() > 0:
		to_map = true
		closed.emit()


var last_bulk: Dictionary = {}      # 上一批的结果（CodexBulkPills.lastResult；测试核对用）


## Window_BulkPillNumber.refresh：「服用数量」（系统色居中）、名字、× 数量（光标框）、「持有：N 颗」（右）、按键说明（居中）
func _paint_bulk(c: XMVCanvas) -> void:
	if _bulk.is_empty():
		return
	var w := c.size.x
	var rec: Dictionary = _bulk.item
	var lh := LH
	c.text("服用数量", 0, 0, w, "center", XUI.SYSTEM)
	c.icon(int(rec.get("iconIndex", 0)), 2, lh + 2)
	c.text(XQuality.list_name(rec), 36, lh, w - 36, "left", XGear.color(rec))
	var digits := str(int(_bulk.available))
	var cw := c.text_width(digits) + 12
	var cx := w - cw - 6
	var sign_w := c.text_width("×")
	c.text("×", cx - sign_w * 2, lh * 2, sign_w)
	c.cursor(Rect2(cx, lh * 2, cw, lh))
	c.text(str(int(_bulk.number)), cx, lh * 2, cw - 6, "right")
	c.text("持有：%d 颗" % int(_bulk.available), 0, lh * 3, w, "right")
	c.text("← / → ±1    ↑ / ↓ ±10", 0, lh * 4, w, "center")


## The native item action opens a child chooser without using/consuming the item.
func _open_power_forget() -> void:
	if power_page != null:
		return
	_mode = "list"
	power_page = XPowerForget.new()
	power_page.closed.connect(_close_power_forget)
	add_child(power_page)
	_refresh()

func _close_power_forget() -> void:
	power_page.queue_free()
	power_page = null
	_mode = "list"
	_index = clampi(_index,0,maxi(0,entries().size()-1))
	_top = XMenu._scroll_to(_index,_top,_rows())
	_refresh()

## Game_Action.applyGlobal：效果里的公共事件（44）逐条 reserveCommonEvent（单槽，后一条盖前一条）；
## Scene_ItemBase.checkCommonEvent：有预约就回地图执行——物品页与菜单一起关掉（to_map 由菜单接着关）。
## installItemBagContinuationRuntime（XItemBagReturn）：换装卡 CE1343 当场跑完、留在物品页；回地图的记下，事件跑完回物品页；
## 没回地图的当场提示结果（主说明卡＋toaster）
func _after_use(ctx: Dictionary) -> void:
	var s := XState.current
	s.last_item = int(_item.get("id", 0))  # Scene_Item.useItem：$gameParty.setLastItem（魔兽要诀失败时按它退还）
	var reserved := s.peek_common_event() > 0
	for e in _item.get("effects", []):
		if int(e.code) == 44:
			s.reserve_common_event(int(e.dataId))
			reserved = true
	if reserved and _run_wardrobe_inline(s, ctx):
		reserved = false
	if reserved:
		XItemBagReturn.hold(s, ctx)
		to_map = true
		closed.emit()
		return
	if skin != null and XSkinItemPage.BOOK_DEFER_TARGETS and XSkinItemPage._learns(_item):
		_mode = "list"
		_index = clampi(_index, 0, maxi(0, entries().size() - 1))
		_top = XMenu._scroll_to(_index, _top, _rows())
	show_notice(XFleeSpirit.USE_NOTICE if int(_item.get("id", 0)) == XFleeSpirit.ITEM_ID and XFleeSpirit.is_feedback_item(_item) else XItemBagReturn.result_text(s, ctx))


## checkCommonEvent 包装：预约的是这件道具自己的换装卡 CE1343（只有变量与脚本）时，在物品页用地图解释器当场跑完
func _run_wardrobe_inline(s: XState, ctx: Dictionary) -> bool:
	var ev := s.peek_common_event()
	var ce := XDB.rec("CommonEvents", ev)
	var host := get_parent()
	while host != null and not host is XMapScene:
		host = host.get_parent()
	if host == null or not XItemBagReturn.item_calls(ctx.item, ev) or not XItemBagReturn.inline_wardrobe(ce):
		return false
	var interp := MVInterpreter.new(host, s.map_id, 0, ce.list)
	s.clear_common_event()
	var done := [false]
	interp.finished.connect(func(): done[0] = true)
	interp.run()
	if not done[0]:
		push_warning("CE1343 没有当场跑完")  # 只含 0/122/355/655，正常不会挂起；挂起时让它自己跑完，不再回地图重跑
	if not interp.skipped.is_empty():
		host.skipped_log.append_array(interp.skipped)
	ctx.inline = true
	return true


## notifyBag：主说明卡换成这句（附卡保留），同时 toaster；列表光标不动就一直显示，选人阶段说明卡照旧隐藏
var _notice := {}

func show_notice(text: String) -> void:
	_notice = {"text": text, "index": _index}
	if skin != null:
		skin.sync()
	elif _mode in ["list", "action"]:
		_paint_notice()
	XToast.show_text(text, true)


## 沿用本项目说明卡的最小字号（O-007／O-008）与贴着选中行的摆位
func _paint_notice() -> void:
	var card := help_card
	card.rows = [[str(_notice.text), XHelpCard.OTHER_SIZE, "#ffffff", false, 0]]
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
	card.place_for_row(Rect2(LIST_RECT.position + Vector2(0, XMVWindow.PADDING + (_index - _top) * LH), Vector2(LIST_RECT.size.x, LH)))


# ---- 鼠标：先选中再点确定；右键取消；滚轮滚动 ----
func _gui_input(event: InputEvent) -> void:
	if _upgrade_confirm != null and is_instance_valid(_upgrade_confirm):
		return
	if search_panel != null or orb_search != null or power_page != null:
		return
	if _bulk.is_empty() and not _bulk_busy and gear_shown() and gear_detail.mouse(event):
		accept_event()
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	_touched = true
	if skin != null and (not _treasure.is_empty() or _bulk_busy or not _bulk.is_empty()):
		event = event.duplicate()
		event.position -= skin.legacy_offset()   # 宽屏时数量窗居中挪过，点击坐标挪回旧坐标
	if not _treasure.is_empty():
		_treasure_click(event)
		return
	if _bulk_busy or not _bulk.is_empty():
		_bulk_click(event)
		return
	if skin != null:
		return   # 新布局的点击由各组件自己接（XSkinItemPage）
	var p: Vector2 = event.position
	var pad := Vector2(XMVWindow.PADDING, XMVWindow.PADDING)
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			_cancel()
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP:
			var d := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			if LIST_RECT.has_point(p) and _mode in ["category", "list"]:
				_top = clampi(_top + d, 0, maxi(0, entries().size() - _rows()))
			elif LIST_RECT.has_point(p) and _mode == "upgrade":
				_up_top = clampi(_up_top + d, 0, maxi(0, materials().size() - _rows()))
			elif LIST_RECT.has_point(p) and _mode == "augment":
				_aug_top = clampi(_aug_top + d, 0, maxi(0, augments().size() - _rows()))
			elif CAT_RECT.has_point(p):
				_cat_top = clampi(_cat_top + d, 0, maxi(0, XShop.CATEGORIES.size() - CAT_ROWS))
		MOUSE_BUTTON_LEFT:
			_click(p, pad)
		_:
			return
	_refresh()


func _click(p: Vector2, pad: Vector2) -> void:
	var before := _cursor_state()
	_clicked_ok = false
	_click_inner(p, pad)
	if not _clicked_ok:
		_cursor_se(before)


## 点已选中的行＝确定（响确定音，不再算光标移动）
func _click_ok() -> void:
	_clicked_ok = true
	_ok()


func _click_inner(p: Vector2, pad: Vector2) -> void:
	if _mode == "actor":
		if ACTOR_RECT.has_point(p):
			var i := _actor_top + floori((p - ACTOR_RECT.position - pad).y / ACTOR_ROW_H)
			if i == _actor or _for_all():
				_click_ok()
			elif i >= 0 and i < XState.current.members().size():
				_actor = i
		return
	if CAT_RECT.has_point(p) and _mode in ["category", "list"]:
		var i := _cat_top + floori((p - CAT_RECT.position - pad).y / LH)
		if i >= 0 and i < XShop.CATEGORIES.size():
			if _mode == "category" and i == _cat:
				_click_ok()
			else:
				_commit_seen()
				_cat = i
				_mode = "category"
				_top = 0
		return
	if not LIST_RECT.has_point(p):
		return
	var row := floori((p - LIST_RECT.position - pad).y / LH)
	match _mode:
		"category", "list":
			var i := _top + row
			if i >= 0 and i < entries().size():
				if _mode == "list" and i == _index:
					_click_ok()
				else:
					_mode = "list"
					_index = i
		"action":
			if row >= 0 and row < _actions.size():
				if row == _act:
					_click_ok()
				else:
					_act = row
		"upgrade":
			var i := _up_top + row
			if i >= 0 and i < materials().size():
				if i == _up_index:
					_click_ok()
				else:
					_up_index = i
		"augment":
			var i := _aug_top + row
			if i >= 0 and i < augments().size():
				if i == _aug_index:
					_click_ok()
				else:
					_aug_index = i


## Scene_Item.create／start 包装：回到物品页时选回原分类与那件道具（没了就同一格，夹在列表内），焦点在列表，提示跑完后的结果
static func restore_return(menu: XMenu, saved: Dictionary) -> void:
	menu._show_items()
	var pages := menu.get_children().filter(func(n): return n is XItemScene)
	if pages.is_empty():
		return
	var page: XItemScene = pages[0]
	page._cat = int(saved.category)
	page._mode = "list"
	var entries := page.entries()
	var index := entries.find_custom(func(e): return int(e.rec.id) == int(saved.item.id))
	page._index = index if index >= 0 else clampi(int(saved.index),0,maxi(0,entries.size()-1))
	page._top = XMenu._scroll_to(page._index,0,page._rows())
	page._notice = {"text": str(saved.message), "index": page._index}
	page._refresh()
	XToast.show_text(str(saved.message),true)



# ---- 藏宝图直接／批量使用（installTreasureBatchRuntime）----
## Scene_Item.useItem 包装：表里的藏宝图开数量窗并返回 true；不支持的返回 false 走原来的单张使用。
## 库存不足、已有预约的事件时蜂鸣、不开（仍返回 true）
func _open_treasure() -> bool:
	var rec := XDB.rec("Items", int(_item.get("id", 0)))
	if not XTreasureBatch.supports(rec):
		return false
	var s := XState.current
	var n := XTreasureBatch.stock(s, rec)
	if n < 1 or s.peek_common_event() > 0:
		XSound.system(3)
		return true
	_treasure = {"item": rec, "max": n, "number": 1, "index": _index, "state": "quantity", "used": 0, "requested": 0,
		"initial": XTreasureBatch.serial}
	_treasure_stop = false
	_refresh()
	return true


## Window_ShopNumber.changeNumber：夹在 1～持有数，变了响光标音
func _treasure_change(d: int) -> void:
	var n := clampi(int(_treasure.number) + d, 1, int(_treasure.max))
	if n != int(_treasure.number):
		XSound.system(0)
	_treasure.number = n


func _treasure_input(event: InputEvent) -> void:
	XKeyMap.handled(self)
	if str(_treasure.state) == "using":
		if event.is_action_pressed("ui_cancel"):
			_treasure_stop = true
		return
	var key := event as InputEventKey
	if event.is_action_pressed("ui_cancel"):
		XSound.system(2)
		_treasure_finish(XTreasureBatch.CANCELLED)
		return
	elif event.is_action_pressed("ui_accept"):
		_treasure_begin()
		return
	elif event.is_action_pressed("ui_right", true):
		_treasure_change(1)
	elif event.is_action_pressed("ui_left", true):
		_treasure_change(-1)
	elif event.is_action_pressed("ui_up", true):
		_treasure_change(10)
	elif event.is_action_pressed("ui_down", true):
		_treasure_change(-10)
	elif event.is_action_pressed("ui_page_down") or (key and key.pressed and key.physical_keycode == KEY_PAGEDOWN):
		_treasure.number = int(_treasure.max)
	else:
		return
	_refresh()


## 鼠标：五个触摸键、MAX 键、右键取消
func _treasure_click(event: InputEventMouseButton) -> void:
	if str(_treasure.state) == "using":
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_treasure_stop = true
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		XSound.system(2)
		_treasure_finish(XTreasureBatch.CANCELLED)
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p := event.position - TREASURE_RECT.position
	if TREASURE_MAX_RECT.has_point(p):
		_treasure.number = int(_treasure.max)
		_refresh()
		return
	var rs := _treasure_button_rects()
	for i in rs.size():
		if rs[i].has_point(p):
			match i:
				0: _treasure_change(-10)
				1: _treasure_change(-1)
				2: _treasure_change(1)
				3: _treasure_change(10)
				4:
					_treasure_begin()
					return
			_refresh()
			return


## placeButtons：五个键按 ButtonSet 宽排一排、间距 16、在窗内居中，y＝buttonY
func _treasure_button_rects() -> Array:
	var total := -BULK_BTN_SPACING
	for w in BULK_BTN_W:
		total += w + BULK_BTN_SPACING
	var x := (TREASURE_RECT.size.x - total) / 2.0
	var out := []
	for i in 5:
		out.append(Rect2(x, TREASURE_BTN_Y, BULK_BTN_W[i], 48))
		x += BULK_BTN_W[i] + BULK_BTN_SPACING
	return out


func _draw_treasure_buttons() -> void:
	if str(_treasure.get("state", "")) != "quantity":
		return
	var path := XDB.img_path("system", "ButtonSet")
	var tex: Texture2D = load(path) if path != "" else null
	if tex != null:
		var rs := _treasure_button_rects()
		for i in rs.size():
			treasure_buttons.draw_texture_rect_region(tex, rs[i], Rect2(BULK_BTN_X[i], 0, BULK_BTN_W[i], 48))
	treasure_buttons.draw_rect(TREASURE_MAX_RECT, TREASURE_MAX_COLOR)
	var font := XUI.font()
	var size := 28
	var tw := font.get_string_size("MAX", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	treasure_buttons.draw_string(font, Vector2(TREASURE_MAX_RECT.position.x + (TREASURE_MAX_RECT.size.x - tw) / 2.0,
		TREASURE_MAX_RECT.position.y + TREASURE_MAX_RECT.size.y / 2.0 + size * 0.35), "MAX", HORIZONTAL_ALIGNMENT_LEFT, -1, size, XUI.TEXT)


## Window_TreasureNumber.refresh
func _paint_treasure(c: XMVCanvas) -> void:
	if _treasure.is_empty():
		return
	var w := c.size.x
	var rec: Dictionary = _treasure.item
	var lh := LH
	c.text("使用藏宝图", 0, 0, w, "center", XUI.SYSTEM)
	c.icon(int(rec.get("iconIndex", 0)), 2, lh + 2)
	c.text(XQuality.list_name(rec), 36, lh, w - 36, "left", XGear.color(rec))
	var cw := c.text_width(str(int(_treasure.max))) + 12
	var cx := w - cw - 6
	var sign_w := c.text_width("×")
	c.text("×", cx - sign_w * 2, lh * 2, sign_w)
	c.cursor(Rect2(cx, lh * 2, cw, lh))
	c.text(str(int(_treasure.number)), cx, lh * 2, cw - 6, "right")
	c.text("持有 %d 张" % int(_treasure.max), 0, lh * 3, w, "right")
	c.text("← / → ±1    ↑ / ↓ ±10", 0, lh * 4, w, "center")


## begin：数量要在 1～现有库存，否则蜂鸣；关窗、播使用音效，逐帧用
func _treasure_begin() -> void:
	var s := XState.current
	var n := int(_treasure.number)
	if n < 1 or n > XTreasureBatch.stock(s, _treasure.item):
		XSound.system(3)
		return
	_treasure.requested = n
	_treasure.state = "using"
	_refresh()
	XSound.system(22)   # playSeForItem
	var host := XTreasureBatch.QuietHost.new()
	add_child(host)
	var batch_guard := func(): XDropFx.abort_batch("treasure")
	if not tree_exiting.is_connected(batch_guard):
		tree_exiting.connect(batch_guard, CONNECT_ONE_SHOT)
	XDropFx.begin_batch("treasure")
	var reason := XTreasureBatch.DONE
	while true:
		var budget := 0
		while budget < XTreasureBatch.FRAME_BUDGET:
			if _treasure_stop:
				reason = XTreasureBatch.STOPPED
				break
			if int(_treasure.used) >= n:
				break
			if XTreasureBatch.stock(s, _treasure.item) < 1:
				reason = XTreasureBatch.OUT_OF_STOCK
				break
			if s.peek_common_event() > 0:
				reason = XTreasureBatch.BUSY
				break
			var ok: bool = await XTreasureBatch.use_one(host, s, _treasure.item)
			if not ok:
				reason = XTreasureBatch.CANNOT
				break
			_treasure.used = int(_treasure.used) + 1
			budget += 1
		if reason != XTreasureBatch.DONE or int(_treasure.used) >= n or not is_inside_tree():
			break
		await get_tree().process_frame
	if is_instance_valid(host):
		host.queue_free()
	if tree_exiting.is_connected(batch_guard):
		tree_exiting.disconnect(batch_guard)
	_treasure_finish(reason)
	XDropFx.end_batch(s)


## finish：记结果、关窗，回列表（光标夹在列表内），说明卡写结果
func _treasure_finish(reason: String) -> void:
	if _treasure.is_empty():
		return
	var job := _treasure
	var s := XState.current
	last_treasure = {"itemId": int(job.item.id), "requested": int(job.requested), "used": int(job.used),
		"remaining": XTreasureBatch.stock(s, job.item), "prestige": XTreasureBatch.serial - int(job.initial), "reason": reason}
	_treasure = {}
	_treasure_stop = false
	_mode = "list"
	_index = clampi(int(job.index), 0, maxi(0, entries().size() - 1))
	_top = XMenu._scroll_to(_index, _top, _rows())
	_refresh()
	show_notice(XTreasureBatch.notice(job.item, last_treasure))
