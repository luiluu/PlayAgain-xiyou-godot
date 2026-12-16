class_name XStarWarehouseScene
extends Control
## 星级仓库（Star_Warehouse 的 Scene_StarSaveWarehouse／Scene_StarWarehouse；黄金大厅通用仓库管理员 Map041 EV1「存放／取出」）。
## 一个画面两用：save_mode 真＝存放（列背包装备与宠物），假＝取出（列仓库）。数据与存取在 XStarWarehouse。
## 版面按冻结 v0.28 浏览器参照（tests/fixtures/star_warehouse_oracle.json，ui_reference/review_system_pages.js 的 star_warehouse）：
## - 说明窗被 HelpExtend 换成物品说明卡（Window_Help 只剩 400×1、不显示），所以分类窗在 (0,1,1280,64)：「装备／宠物」两列居中（格宽 620），
##   开场就激活、选第 1 项，列表跟着显示该类（无光标）；列表 (0,65,1280,655) 两列（格宽 602、间距 48）、行高 36、可见 17 行。
## - 列表一格：装备画图标 (x+2,y+2)＋名字 x+36（品质色，宽 = 596 − textWidth("000") − 36），不画数量、不画 NEW；
##   宠物只写名字（白字，x+0，宽 596 − textWidth("000")）：存放列 XPets.pet_name（出战的带「[出战]」），取出列原名（不去稀有度标签）。
## - 操作：分类确定 → 列表选第 1 项；列表确定 → 存入／取出一件，刷新后光标不动（取空了也停在原格）；取消逐级退回，分类取消关闭。
##   声音：只有普通确定音（Window_Selectable.processOk，isCurrentItemEnabled 恒真），存取成功也没有装备音效，出战宠物、空格、
##   不可存放都不蜂鸣（这与 PH 仓库 XWarehouseScene 不同，别「统一」）；不可存放另弹提示。
## - 说明卡：装备选中时显示（同物品页的说明卡）；宠物不显示——原版宠物是 Game_Enemy 没有 note，选中时 HelpExtend 读
##   item.note.split 抛错停机（O-125，优化登记），这里不画卡、照常存取。
## - 说明卡位置（O-255）：原版 Window_StarItemList.updateHelp 只 setHelpWindowItem、不调 updatePos，
##   卡的位置每次 setItem 都在上一次的位置上再做一遍修正（x<900 右移 52、y<220 下移 32…），从左上角 (0,0) 起一路漂移
##   （ui-pixel4 对照：存入前 (52,32)，存一件后 (104,64)）。重制照别的列表贴着选中格放（O-008）。
##   回退：STAR_HELP_DRIFT = true 照原版漂移（按重制 _update_help 的调用次数累加，与原版 updateHelp 次数大体一致）。
## T306 卡 N 新界面（天启篇，XUiSkin.on() 且 XSkinWarehousePage.ENABLED 时）：同一套状态，分类窗换成左环、列表一列／两列、说明卡并进右牌（XSkinStarWarehousePage）；
## 宠物隐藏时只剩装备一类：不画环、进页直接在列表上，取消直接离开。新皮肤关着时下面一行不变。
## T810 西游档优化（ENHANCED，可回退）：仅对西游档生效（天启篇 XSkinStarWarehousePage 保持不变），存放与取出共用：
## - 分类筛选（装备部位、七档品质，可叠加，一键清除；宠物分类隐藏部位与品质筛选）；
## - 排序（存入先后默认、品质、需求等级、名称；宠物支持存入先后、名称）与按名称搜索（支持中文、手机弹软键盘、打字不触发快捷键、无结果提示）；
## - 一次存取多件（按实例引用勾选、可全选当前筛选结果且跳过不可存放/出战宠物、执行前弹件数确认窗；未勾选时保留原有单件存取习惯）。

signal closed
signal batch_finished(result: Dictionary)

static var STAR_HELP_DRIFT := false
## T810 西游档星级仓库增强开关（默认开；false 回退至原版无工具栏画面与行为）
static var ENHANCED := true

const CAT_RECT := Rect2(0, 1, 1280, 64)
const LIST_RECT := Rect2(0, 65, 1280, 655)
const ENH_TOOL_RECT := Rect2(0, 65, 1280, 102)
const ENH_LIST_RECT := Rect2(0, 167, 1280, 553)
const ENH_ROWS := 14
const LH := 36.0
const CAT_W := 620.0
const COL_W := 602.0
const COL_STEP := 650.0
const ROWS := 17
const CATS := ["equip", "Pet"]
const CHECK_W := 28.0
const CHECK_BOX := 20.0
const MARK_KEY := KEY_C
const TOOLBAR_KEY := KEY_F
const SEARCH_KEY := KEY_SLASH

# ---- T810 玩家可见文字 ----
const T_SLOT_PREFIX := "部位："
const T_QUALITY_PREFIX := "品质："
const T_SORT_PREFIX := "排序："
const T_ALL := "全部"
const T_SEARCH_EQUIP := "搜索装备名称…"
const T_SEARCH_PET := "搜索宠物名称…"
const T_CLEAR_FILTER := "清除筛选"
const T_MULTI_OFF := "多选"
const T_MULTI_ON := "多选：开"
const T_SELECT_ALL := "全选当前"
const T_UNSELECT_ALL := "取消全选"
const T_CLEAR_SEL := "清空已选"
const T_BATCH_SAVE := "批量存放"
const T_BATCH_TAKE := "批量取出"
const T_NO_DEPOSIT_TAG := "不可存"
const T_EMPTY_FILTER_EQUIP := "没有符合条件的装备"
const T_EMPTY_FILTER_PET := "没有符合条件的宠物"
const T_EMPTY_FILTER_SUB_EQUIP := "可调整筛选或点「清除筛选」"
const T_EMPTY_FILTER_SUB_PET := "可修改搜索词或点「清除筛选」"
const T_EMPTY_SAVE_EQUIP := "背包里没有可存放的装备"
const T_EMPTY_SAVE_PET := "队伍里没有可存放的宠物"
const T_EMPTY_TAKE_EQUIP := "仓库里没有存放装备"
const T_EMPTY_TAKE_PET := "仓库里没有存放宠物"
const T_CONFIRM_SAVE_TITLE := "批量存放确认"
const T_CONFIRM_TAKE_TITLE := "批量取出确认"
const T_BUSY_SAVE_TITLE := "正在存放…"
const T_BUSY_TAKE_TITLE := "正在取出…"
const T_BUSY_HINT := "每件独立保存，请稍候"
const T_BTN_CANCEL := "取消"
const T_BTN_OK_SAVE := "确认存放"
const T_BTN_OK_TAKE := "确认取出"
const T_HINT_SAVE_DESKTOP := "确定:存放  C/手柄X:勾选  F:筛选  /:搜索"
const T_HINT_TAKE_DESKTOP := "确定:取出  C/手柄X:勾选  F:筛选  /:搜索"
const T_HINT_SAVE_TOUCH := "点□多选 · 点行存放"
const T_HINT_TAKE_TOUCH := "点□多选 · 点行取出"
const BATCH_FRAME_BUDGET_USEC := 25000
const BATCH_POST_GUARD_MS := 250
const T_NO_SELECTABLE_SAVE_EQUIP := "当前没有可存放的装备"
const T_NO_SELECTABLE_TAKE_EQUIP := "当前没有可取出的装备"
const T_NO_SELECTABLE_SAVE_PET := "当前没有可存放的宠物"
const T_NO_SELECTABLE_TAKE_PET := "当前没有可取出的宠物"
const T_CANNOT_WITHDRAW := "当前装备不可取出"

const _BTN_BG := Color(0.06, 0.09, 0.16, 0.78)
const _BTN_BG_HI := Color(0.16, 0.30, 0.44, 0.92)
const _BTN_BG_PRIMARY := Color(0.20, 0.34, 0.52, 0.95)
const _BTN_BG_PRIMARY_HI := Color(0.28, 0.46, 0.68, 1.0)
const _BTN_EDGE := Color(0.68, 0.78, 0.92, 0.58)
const _BTN_EDGE_FOCUS := Color(0.98, 0.84, 0.42, 0.98)
const _BTN_EDGE_ACTIVE := Color(0.45, 0.88, 0.96, 0.92)

var save_mode := true
var mode := "category"       # category / toolbar / picker / search / list / confirm
var category := 0
var index := -1
var top := 0
var raw_data: Array = []     # 原始列表（未筛选/未排序）
var data: Array = []         # 当前显示的列表（筛选/排序后）
var cat_win: XMVWindow
var tool_win: XMVWindow
var list_win: XMVWindow
var list_pager: XListPager   # T050 翻页件（新界面关着时为 null）
var skin: XSkinStarWarehousePage   # T306 新界面（关着时为 null）
var help_card: XHelpCard
var _drift := Vector2.ZERO

# ---- T810 增强态状态与控件（仅西游档启用）----
var filter_slot := 0             # 0＝全部部位，>0＝etypeId
var filter_quality := -1         # -1＝全部品质，0..6＝七档品质
var sort_mode := "order"         # order / quality / level / name
var search_query := ""
var multi_mode := false
var _selected: Array = []        # 按实例引用存放（is_same），绝不认列表行号
var _toolbar_index := 0
var _tool_return_mode := "list"
var _search_return_mode := "toolbar"
var _picker_kind := ""           # slot / quality / sort
var _picker_options: Array = []  # [[value, label], ...]
var _picker_index := 0
var _confirm_index := 2          # 0 取消 / 1 清空已选 / 2 确认存取
var _syncing_search := false
var _drag_active := false
var _drag_moved := false
var _drag_start_y := 0.0
var _drag_start_top := 0
var _batch_state: Dictionary = {}
var _batch_finish_block_until := 0
var _can_select_cache: Array = []          # 与 data 等长，O(1) 可选状态缓存
var _selected_flags: Array = []            # 与 data 等长，O(1) 已选状态缓存
var _cached_selectable_count := 0
var _cached_selected_in_data := 0
var _cached_live_selected_count := 0
var _sel_cache_dirty := true

var tool_box: Control
var slot_btn: Button
var quality_btn: Button
var sort_btn: Button
var search_edit: LineEdit
var clear_btn: Button
var count_label: Label
var multi_btn: Button
var select_all_btn: Button
var clear_sel_btn: Button
var batch_btn: Button
var hint_label: Label

var picker_overlay: Control
var picker_panel: PanelContainer
var picker_scroll: ScrollContainer
var picker_box: VBoxContainer
var _picker_buttons: Array = []

var confirm_overlay: Control
var confirm_panel: PanelContainer
var confirm_title: Label
var confirm_body: Label
var confirm_preview: Label
var confirm_btn_row: HBoxContainer
var confirm_cancel_btn: Button
var confirm_clear_btn: Button
var confirm_ok_btn: Button


func _enhanced() -> bool:
	return ENHANCED and skin == null and not XUiSkin.on() and not XTianqi.active(XState.current)


func _list_rect() -> Rect2:
	return ENH_LIST_RECT if _enhanced() else LIST_RECT


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_to_group(XAchievementPopup.MBACK_GROUP)
	theme = XUI.theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	var op := XUI.MENU_WINDOW_OPACITY
	cat_win = XMVWindow.make(self, CAT_RECT, op, _paint_cat)
	list_win = XMVWindow.make(self, LIST_RECT, op, _paint_list)
	for w in [cat_win, list_win]:
		w.canvas.blink = true
	list_pager = XListPager.attach(list_win, _pager_step)
	help_card = XHelpCard.new()
	add_child(help_card)
	help_card.show_for({})
	XStarWarehouse.ensure_loaded()
	XStarWarehouse.resolve_pending()   # 别的局取出、没存档的退回仓库（O-222·仓库取出事务）
	if XUiSkin.on() and XSkinWarehousePage.ENABLED:
		skin = XSkinStarWarehousePage.new(self)
		add_child(skin)
		if not skin.show_ring:   # 只剩装备一类：没有分类这一层，进页就在列表上（先改 mode 再 _reload，同步时焦点才落在列表）
			mode = "list"
	if _enhanced():
		_build_enhanced_ui(op)
	_reload()
	if mode == "list" and not data.is_empty():
		_select(0)


func _symbol() -> String:
	return CATS[category]


func _is_equip() -> bool:
	return _symbol() == "equip"


## makeItemList：存放＝背包（防具在前）／宠物列表，取出＝仓库
## reanchor＝true 时（筛选、排序、搜索、批量存取后）光标跟随原实例或夹回合法格；默认 false 保持原版单件存取后光标停原格习惯
func _reload(reanchor := false) -> void:
	var prev_item = data[index] if index >= 0 and index < data.size() else null
	var s := XState.current
	if _is_equip():
		raw_data = XStarWarehouse.carried_gear() if save_mode else XStarWarehouse.withdrawable_gear()
	else:
		raw_data = XPets.list(s).duplicate() if save_mode else XStarWarehouse.pets().duplicate()
	if _enhanced():
		_prune_selection()
		if _is_equip():
			data = XStarWarehouse.filter_and_sort_gear(raw_data, filter_slot, filter_quality, search_query, sort_mode)
		else:
			if sort_mode not in XStarWarehouse.PET_SORT_MODES:
				sort_mode = "order"
			data = XStarWarehouse.filter_and_sort_pets(raw_data, Callable(self, "pet_label"), search_query, sort_mode)
		_rebuild_can_select_cache()
		_sel_cache_dirty = true
		if reanchor and (mode == "list" or index >= 0):
			if data.is_empty():
				index = -1
				top = 0
			elif prev_item != null:
				var found := data.find_custom(func(e): return is_same(e, prev_item))
				if found >= 0:
					index = found
				else:
					index = clampi(index, 0, data.size() - 1)
				top = XMenu._scroll_to(floori(index / 2.0), top, list_rows())
			elif index >= data.size():
				index = data.size() - 1
				top = XMenu._scroll_to(floori(maxi(index, 0) / 2.0), top, list_rows())
		var max_top := maxi(0, ceili(data.size() / 2.0) - list_rows())
		top = clampi(top, 0, max_top)
	else:
		data = raw_data
	_refresh()


func _clamp_list_cursor() -> void:
	if data.is_empty():
		index = -1
		top = 0
		return
	if index < 0 or index >= data.size():
		index = clampi(index, 0, data.size() - 1)
	var max_top := maxi(0, ceili(data.size() / 2.0) - list_rows())
	top = clampi(XMenu._scroll_to(floori(index / 2.0), top, list_rows()), 0, max_top)


func _rebuild_can_select_cache() -> void:
	var n := data.size()
	_can_select_cache.resize(n)
	_cached_selectable_count = 0
	var s := XState.current
	if _is_equip():
		if save_mode:
			XAlienation.begin_batch(s)
			for i in range(n):
				var ok_flag := s != null and XStarWarehouse.deposit_block_reason(s, data[i]) == ""
				_can_select_cache[i] = ok_flag
				if ok_flag:
					_cached_selectable_count += 1
			XAlienation.end_batch()
		else:
			for i in range(n):
				var rec: Dictionary = data[i]
				var ok_flag := s != null and not XAlienHide.blocks_gear(rec) and not XStarWarehouse._retired_gear(s, rec) and not XStarWarehouse._xmas_blocked(s, rec) and XDemonCrown.star_withdraw_blocked(s, rec) == ""
				_can_select_cache[i] = ok_flag
				if ok_flag:
					_cached_selectable_count += 1
	else:
		var war_pet = XPets.war_pet(s) if (save_mode and s != null) else null
		for i in range(n):
			var ok_flag := true if not save_mode else (war_pet == null or not is_same(war_pet, data[i]))
			_can_select_cache[i] = ok_flag
			if ok_flag:
				_cached_selectable_count += 1


func _ensure_selection_cache() -> void:
	if not _sel_cache_dirty and _selected_flags.size() == data.size():
		return
	var n := data.size()
	_selected_flags.resize(n)
	_cached_selected_in_data = 0
	if _selected.is_empty():
		for i in range(n):
			_selected_flags[i] = false
		_cached_live_selected_count = 0
		_sel_cache_dirty = false
		return
	for i in range(n):
		var rec: Dictionary = data[i]
		var hit := false
		for sel in _selected:
			if is_same(sel, rec):
				hit = true
				break
		_selected_flags[i] = hit
		if hit and i < _can_select_cache.size() and bool(_can_select_cache[i]):
			_cached_selected_in_data += 1
	_cached_live_selected_count = _selected.size()
	_sel_cache_dirty = false


# ---- T810 增强工具栏、选择弹层、确认弹窗 ----

func _build_enhanced_ui(op: int) -> void:
	list_win.set_rect(ENH_LIST_RECT)
	tool_win = XMVWindow.make(self, ENH_TOOL_RECT, op, func(_c): pass)
	move_child(tool_win, cat_win.get_index() + 1)

	tool_box = Control.new()
	tool_box.name = "StarWarehouseToolbar"
	tool_box.position = ENH_TOOL_RECT.position + Vector2(18.0, 10.0)
	tool_box.size = Vector2(1244.0, 82.0)
	tool_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tool_box)
	move_child(tool_box, tool_win.get_index() + 1)

	slot_btn = _make_tool_btn("SlotFilterBtn", "", 166.0, 38.0, _open_picker.bind("slot"))
	quality_btn = _make_tool_btn("QualityFilterBtn", "", 156.0, 38.0, _open_picker.bind("quality"))
	sort_btn = _make_tool_btn("SortBtn", "", 196.0, 38.0, _open_picker.bind("sort"))

	search_edit = LineEdit.new()
	search_edit.name = "SearchEdit"
	search_edit.placeholder_text = T_SEARCH_EQUIP
	search_edit.virtual_keyboard_enabled = true
	search_edit.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_DEFAULT
	search_edit.clear_button_enabled = true
	search_edit.focus_mode = Control.FOCUS_CLICK
	search_edit.size = Vector2(324.0, 38.0)
	search_edit.add_theme_font_override("font", XUI.font())
	search_edit.add_theme_font_size_override("font_size", 18)
	search_edit.add_theme_color_override("font_color", XUI.TEXT)
	search_edit.add_theme_color_override("font_placeholder_color", Color(0.82, 0.86, 0.94, 0.58))
	search_edit.add_theme_color_override("caret_color", Color("#ffd373"))
	search_edit.add_theme_stylebox_override("normal", _box_style(_BTN_BG, _BTN_EDGE, 6, 1, Vector2(10, 4)))
	search_edit.add_theme_stylebox_override("focus", _box_style(Color(0.08, 0.13, 0.22, 0.92), _BTN_EDGE_FOCUS, 6, 2, Vector2(10, 4)))
	search_edit.focus_entered.connect(_on_search_focus_entered)
	search_edit.text_changed.connect(_on_search_text_changed)
	search_edit.text_submitted.connect(_on_search_submitted)
	tool_box.add_child(search_edit)

	clear_btn = _make_tool_btn("ClearFilterBtn", T_CLEAR_FILTER, 110.0, 38.0, clear_filters)

	count_label = Label.new()
	count_label.name = "CountLabel"
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_label.size = Vector2(252.0, 38.0)
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	count_label.add_theme_font_override("font", XUI.font())
	count_label.add_theme_font_size_override("font_size", 18)
	count_label.add_theme_color_override("font_color", XUI.SYSTEM)
	count_label.add_theme_constant_override("outline_size", 1)
	count_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	tool_box.add_child(count_label)

	multi_btn = _make_tool_btn("MultiModeBtn", T_MULTI_OFF, 118.0, 36.0, toggle_multi_mode)
	select_all_btn = _make_tool_btn("SelectAllBtn", T_SELECT_ALL, 118.0, 36.0, toggle_select_all_filtered)
	clear_sel_btn = _make_tool_btn("ClearSelectionBtn", T_CLEAR_SEL, 104.0, 36.0, clear_selection)
	batch_btn = _make_tool_btn("BatchExecBtn", T_BATCH_SAVE if save_mode else T_BATCH_TAKE, 174.0, 36.0, open_batch_confirm)

	hint_label = Label.new()
	hint_label.name = "HintLabel"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.size = Vector2(696.0, 36.0)
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.add_theme_font_override("font", XUI.font())
	hint_label.add_theme_font_size_override("font_size", 15)
	hint_label.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96, 0.82))
	hint_label.add_theme_constant_override("outline_size", 1)
	hint_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	tool_box.add_child(hint_label)

	_build_picker_overlay()
	_build_confirm_overlay()
	_layout_toolbar()


func _make_tool_btn(btn_name: String, text: String, w: float, h: float, cb: Callable) -> Button:
	var b := Button.new()
	b.name = btn_name
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.clip_text = true
	b.size = Vector2(w, h)
	b.add_theme_font_override("font", XUI.font())
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_constant_override("outline_size", 1)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	b.pressed.connect(func():
		if not XKeyMap.first_press(b):
			return
		cb.call())
	tool_box.add_child(b)
	return b


static func _box_style(bg: Color, edge: Color, radius := 6, border := 1, pad := Vector2(8, 3)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(border)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y
	s.content_margin_bottom = pad.y
	return s


func _style_btn(b: Button, focused: bool, active := false, primary := false, disabled_flag := false, text_color := XUI.TEXT) -> void:
	b.disabled = disabled_flag
	var bg := _BTN_BG_PRIMARY if primary else _BTN_BG
	var hi := _BTN_BG_PRIMARY_HI if primary else _BTN_BG_HI
	var edge := _BTN_EDGE_FOCUS if focused else (_BTN_EDGE_ACTIVE if active or primary else _BTN_EDGE)
	var bw := 2 if focused or active else 1
	if disabled_flag:
		bg = Color(0.06, 0.08, 0.13, 0.45)
		edge = Color(0.55, 0.60, 0.70, 0.30)
		bw = 1
	elif active and not primary:
		bg = Color(0.14, 0.28, 0.42, 0.88)
	b.add_theme_stylebox_override("normal", _box_style(bg, edge, 6, bw))
	b.add_theme_stylebox_override("hover", _box_style(hi, _BTN_EDGE_FOCUS if focused else _BTN_EDGE_ACTIVE, 6, bw))
	b.add_theme_stylebox_override("pressed", _box_style(hi, _BTN_EDGE_FOCUS, 6, 2))
	b.add_theme_stylebox_override("disabled", _box_style(bg, edge, 6, 1))
	var col := Color(0.65, 0.70, 0.78, 0.55) if disabled_flag else text_color
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, col)
	b.add_theme_color_override("font_disabled_color", col)


func _layout_toolbar() -> void:
	if tool_box == null:
		return
	var equip := _is_equip()
	slot_btn.visible = equip
	quality_btn.visible = equip
	if equip:
		slot_btn.position = Vector2(0.0, 0.0)
		slot_btn.size = Vector2(166.0, 38.0)
		quality_btn.position = Vector2(174.0, 0.0)
		quality_btn.size = Vector2(156.0, 38.0)
		sort_btn.position = Vector2(338.0, 0.0)
		sort_btn.size = Vector2(196.0, 38.0)
		search_edit.position = Vector2(542.0, 0.0)
		search_edit.size = Vector2(324.0, 38.0)
		clear_btn.position = Vector2(874.0, 0.0)
		clear_btn.size = Vector2(110.0, 38.0)
		count_label.position = Vector2(992.0, 0.0)
		count_label.size = Vector2(252.0, 38.0)
		search_edit.placeholder_text = T_SEARCH_EQUIP
	else:
		sort_btn.position = Vector2(0.0, 0.0)
		sort_btn.size = Vector2(196.0, 38.0)
		search_edit.position = Vector2(204.0, 0.0)
		search_edit.size = Vector2(462.0, 38.0)
		clear_btn.position = Vector2(674.0, 0.0)
		clear_btn.size = Vector2(110.0, 38.0)
		count_label.position = Vector2(796.0, 0.0)
		count_label.size = Vector2(448.0, 38.0)
		search_edit.placeholder_text = T_SEARCH_PET

	multi_btn.position = Vector2(0.0, 44.0)
	select_all_btn.position = Vector2(126.0, 44.0)
	clear_sel_btn.position = Vector2(252.0, 44.0)
	batch_btn.position = Vector2(364.0, 44.0)
	hint_label.position = Vector2(548.0, 44.0)


func _toolbar_controls() -> Array:
	var list := []
	if _is_equip():
		list.append("slot")
		list.append("quality")
	list.append("sort")
	list.append("search")
	list.append("clear_filter")
	list.append("multi")
	list.append("select_all")
	list.append("clear_sel")
	list.append("batch")
	return list


func _has_active_filter() -> bool:
	return (_is_equip() and (filter_slot > 0 or filter_quality >= 0)) or search_query.strip_edges() != ""


func _update_toolbar_ui() -> void:
	if tool_box == null:
		return
	_layout_toolbar()
	var ctrls := _toolbar_controls()
	_toolbar_index = clampi(_toolbar_index, 0, maxi(0, ctrls.size() - 1))
	var focus_key: String = ctrls[_toolbar_index] if mode == "toolbar" and not ctrls.is_empty() else ""

	if _is_equip():
		var slot_text := XStarWarehouse.slot_name(filter_slot) if filter_slot > 0 else T_ALL
		slot_btn.text = "%s%s ▾" % [T_SLOT_PREFIX, slot_text]
		_style_btn(slot_btn, focus_key == "slot", filter_slot > 0)

		var q_names: Array = XQuality.config().get("names", [])
		var q_text := str(q_names[filter_quality]) if filter_quality >= 0 and filter_quality < q_names.size() else T_ALL
		var q_col := XUI.TEXT
		var q_colors: Array = XQuality.config().get("colors", [])
		if filter_quality >= 0 and filter_quality < q_colors.size():
			q_col = XQuality.parse_rgba(str(q_colors[filter_quality]))
		quality_btn.text = "%s%s ▾" % [T_QUALITY_PREFIX, q_text]
		_style_btn(quality_btn, focus_key == "quality", filter_quality >= 0, false, false, q_col)

	var sort_label := str(XStarWarehouse.SORT_LABELS.get(sort_mode, "存入先后"))
	sort_btn.text = "%s%s ▾" % [T_SORT_PREFIX, sort_label]
	_style_btn(sort_btn, focus_key == "sort", sort_mode != "order")

	var search_focused := mode == "search" or focus_key == "search"
	search_edit.add_theme_stylebox_override("normal", _box_style(
		Color(0.08, 0.13, 0.22, 0.90) if search_focused else _BTN_BG,
		_BTN_EDGE_FOCUS if search_focused else (_BTN_EDGE_ACTIVE if search_query.strip_edges() != "" else _BTN_EDGE),
		6, 2 if search_focused else 1, Vector2(10, 4)))

	var has_filter := _has_active_filter()
	_style_btn(clear_btn, focus_key == "clear_filter", false, false, not has_filter)

	var unit := "件" if _is_equip() else "只"
	if has_filter:
		count_label.text = "显示 %d / %d %s" % [data.size(), raw_data.size(), unit]
	else:
		count_label.text = "共 %d %s" % [data.size(), unit]

	multi_btn.text = T_MULTI_ON if multi_mode else T_MULTI_OFF
	_style_btn(multi_btn, focus_key == "multi", multi_mode)

	_ensure_selection_cache()
	var can_any := _cached_selectable_count > 0
	var sel_all_on := can_any and _cached_selected_in_data >= _cached_selectable_count
	select_all_btn.text = T_UNSELECT_ALL if sel_all_on else T_SELECT_ALL
	_style_btn(select_all_btn, focus_key == "select_all", sel_all_on, false, not can_any)

	var sel_n := _cached_live_selected_count
	_style_btn(clear_sel_btn, focus_key == "clear_sel", false, false, sel_n <= 0)

	var batch_base := T_BATCH_SAVE if save_mode else T_BATCH_TAKE
	batch_btn.text = "%s (%d)" % [batch_base, sel_n] if sel_n > 0 else batch_base
	_style_btn(batch_btn, focus_key == "batch", sel_n > 0, sel_n > 0, sel_n <= 0, Color("#fff3c4") if sel_n > 0 else XUI.TEXT)

	if XPlatform.is_touch():
		hint_label.text = T_HINT_SAVE_TOUCH if save_mode else T_HINT_TAKE_TOUCH
	else:
		hint_label.text = T_HINT_SAVE_DESKTOP if save_mode else T_HINT_TAKE_DESKTOP


func _build_picker_overlay() -> void:
	picker_overlay = Control.new()
	picker_overlay.name = "PickerOverlay"
	picker_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picker_overlay.z_index = 15
	picker_overlay.visible = false
	picker_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	picker_overlay.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			XKeyMap.handled(self)
			_close_picker())
	add_child(picker_overlay)

	picker_panel = PanelContainer.new()
	picker_panel.name = "PickerPanel"
	picker_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	picker_panel.add_theme_stylebox_override("panel", _box_style(Color(0.08, 0.11, 0.19, 0.96), _BTN_EDGE_ACTIVE, 8, 2, Vector2(6, 6)))
	picker_overlay.add_child(picker_panel)

	picker_scroll = ScrollContainer.new()
	picker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	picker_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	picker_panel.add_child(picker_scroll)

	picker_box = VBoxContainer.new()
	picker_box.add_theme_constant_override("separation", 4)
	picker_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picker_scroll.add_child(picker_box)


func _open_picker(kind: String) -> void:
	if not _enhanced():
		return
	if mode == "search":
		_exit_search(false)
	_picker_kind = kind
	var current_val = null
	var anchor: Control = sort_btn
	if kind == "slot":
		_picker_options = XStarWarehouse.slot_options(raw_data, filter_slot)
		current_val = filter_slot
		anchor = slot_btn
	elif kind == "quality":
		_picker_options = XStarWarehouse.quality_options()
		current_val = filter_quality
		anchor = quality_btn
	else:
		var modes := XStarWarehouse.SORT_MODES if _is_equip() else XStarWarehouse.PET_SORT_MODES
		_picker_options = modes.map(func(k): return [k, str(XStarWarehouse.SORT_LABELS.get(k, k))])
		current_val = sort_mode
		anchor = sort_btn

	_picker_index = 0
	for i in range(_picker_options.size()):
		if _picker_options[i][0] == current_val:
			_picker_index = i
			break

	for c in picker_box.get_children():
		c.queue_free()
	_picker_buttons.clear()

	var q_colors: Array = XQuality.config().get("colors", [])
	for i in range(_picker_options.size()):
		var opt: Array = _picker_options[i]
		var b := Button.new()
		b.text = str(opt[1])
		b.focus_mode = Control.FOCUS_NONE
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(180.0, 36.0)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", XUI.font())
		b.add_theme_font_size_override("font_size", 18)
		b.add_theme_constant_override("outline_size", 1)
		b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
		var col := XUI.TEXT
		if kind == "quality" and int(opt[0]) >= 0 and int(opt[0]) < q_colors.size():
			col = XQuality.parse_rgba(str(q_colors[int(opt[0])]))
		b.set_meta("opt_color", col)
		var idx := i
		b.pressed.connect(func():
			if not XKeyMap.first_press(b):
				return
			_choose_picker(idx))
		picker_box.add_child(b)
		_picker_buttons.append(b)

	var row_h := 40.0
	var vis_rows := mini(_picker_options.size(), 9)
	var panel_w := maxf(anchor.size.x + 28.0, 200.0)
	var panel_h := vis_rows * row_h + 16.0
	var gx := clampf(tool_box.position.x + anchor.position.x, 12.0, 1280.0 - panel_w - 12.0)
	var gy := tool_box.position.y + anchor.position.y + anchor.size.y + 4.0
	if gy + panel_h > 708.0:
		gy = maxf(12.0, 708.0 - panel_h)
	picker_panel.position = Vector2(gx, gy)
	picker_panel.size = Vector2(panel_w, panel_h)
	picker_scroll.custom_minimum_size = Vector2(panel_w - 16.0, panel_h - 16.0)

	mode = "picker"
	picker_overlay.visible = true
	XSound.system(1)
	_refresh_picker_styles()
	_refresh()


func _refresh_picker_styles() -> void:
	for i in range(_picker_buttons.size()):
		var b: Button = _picker_buttons[i]
		var col: Color = b.get_meta("opt_color", XUI.TEXT)
		var sel := i == _picker_index
		_style_btn(b, sel, sel, false, false, col)
	if picker_scroll != null and _picker_index >= 0 and _picker_index < _picker_buttons.size():
		var target_y := _picker_index * 40
		var view_h := int(picker_scroll.size.y)
		if view_h > 0:
			if target_y < picker_scroll.scroll_vertical:
				picker_scroll.scroll_vertical = target_y
			elif target_y + 40 > picker_scroll.scroll_vertical + view_h:
				picker_scroll.scroll_vertical = target_y + 40 - view_h


func _choose_picker(i: int) -> void:
	if i < 0 or i >= _picker_options.size():
		_close_picker()
		return
	var val = _picker_options[i][0]
	match _picker_kind:
		"slot":
			filter_slot = int(val)
		"quality":
			filter_quality = int(val)
		"sort":
			sort_mode = str(val)
	XSound.system(1)
	_close_picker(false)
	top = 0
	_reload(true)


func _close_picker(play_cancel := true) -> void:
	if picker_overlay != null:
		picker_overlay.visible = false
	_picker_kind = ""
	if mode == "picker":
		mode = "toolbar"
	if play_cancel:
		XSound.system(2)
	_refresh()


func _build_confirm_overlay() -> void:
	confirm_overlay = Control.new()
	confirm_overlay.name = "BatchConfirmOverlay"
	confirm_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	confirm_overlay.z_index = 20
	confirm_overlay.visible = false
	confirm_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(confirm_overlay)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0, 0, 0, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed:
			XKeyMap.handled(self)
			if not is_batch_busy():
				_close_confirm())
	confirm_overlay.add_child(dim)

	confirm_panel = PanelContainer.new()
	confirm_panel.name = "ConfirmPanel"
	confirm_panel.custom_minimum_size = Vector2(560.0, 0.0)
	confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_panel.add_theme_stylebox_override("panel", _box_style(Color(0.07, 0.10, 0.17, 0.97), Color(0.84, 0.90, 0.98, 0.90), 8, 2, Vector2(24, 20)))
	confirm_overlay.add_child(confirm_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	confirm_panel.add_child(col)

	confirm_title = Label.new()
	confirm_title.name = "ConfirmTitle"
	confirm_title.add_theme_font_override("font", XUI.font())
	confirm_title.add_theme_font_size_override("font_size", 24)
	confirm_title.add_theme_color_override("font_color", XUI.SYSTEM)
	col.add_child(confirm_title)

	confirm_body = Label.new()
	confirm_body.name = "ConfirmBody"
	confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_body.custom_minimum_size = Vector2(512.0, 0.0)
	confirm_body.add_theme_font_override("font", XUI.font())
	confirm_body.add_theme_font_size_override("font_size", 21)
	confirm_body.add_theme_color_override("font_color", XUI.TEXT)
	col.add_child(confirm_body)

	confirm_preview = Label.new()
	confirm_preview.name = "ConfirmPreview"
	confirm_preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	confirm_preview.custom_minimum_size = Vector2(512.0, 0.0)
	confirm_preview.add_theme_font_override("font", XUI.font())
	confirm_preview.add_theme_font_size_override("font_size", 16)
	confirm_preview.add_theme_color_override("font_color", Color(0.80, 0.85, 0.94, 0.9))
	col.add_child(confirm_preview)

	confirm_btn_row = HBoxContainer.new()
	confirm_btn_row.alignment = BoxContainer.ALIGNMENT_END
	confirm_btn_row.add_theme_constant_override("separation", 12)
	col.add_child(confirm_btn_row)

	confirm_cancel_btn = _make_confirm_btn("ConfirmCancelBtn", T_BTN_CANCEL, _close_confirm)
	confirm_clear_btn = _make_confirm_btn("ConfirmClearBtn", T_CLEAR_SEL, func():
		if is_batch_busy():
			return
		clear_selection()
		_close_confirm(false))
	confirm_ok_btn = _make_confirm_btn("ConfirmOkBtn", T_BTN_OK_SAVE if save_mode else T_BTN_OK_TAKE, start_batch_execution)
	confirm_btn_row.add_child(confirm_cancel_btn)
	confirm_btn_row.add_child(confirm_clear_btn)
	confirm_btn_row.add_child(confirm_ok_btn)

	confirm_panel.resized.connect(_center_confirm)


func _make_confirm_btn(btn_name: String, label_text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.name = btn_name
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(116.0, 42.0)
	b.add_theme_font_override("font", XUI.font())
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_constant_override("outline_size", 1)
	b.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	b.pressed.connect(func():
		if not XKeyMap.first_press(b):
			return
		cb.call())
	return b


func _center_confirm() -> void:
	if confirm_panel == null:
		return
	var vr := get_viewport_rect().size
	if vr.x <= 0 or vr.y <= 0:
		vr = Vector2(1280.0, 720.0)
	confirm_panel.position = Vector2(roundf((vr.x - confirm_panel.size.x) * 0.5), roundf((vr.y - confirm_panel.size.y) * 0.5))


func _refresh_confirm_buttons() -> void:
	if confirm_cancel_btn == null:
		return
	_style_btn(confirm_cancel_btn, _confirm_index == 0, false, false, false, XUI.TEXT)
	_style_btn(confirm_clear_btn, _confirm_index == 1, false, false, false, XUI.TEXT)
	_style_btn(confirm_ok_btn, _confirm_index == 2, true, true, false, Color("#fff3c4"))


func is_batch_busy() -> bool:
	return not _batch_state.is_empty()


func _exit_tree() -> void:
	if is_batch_busy():
		_batch_state.clear()
		XStarWarehouse.end_batch_save_cache()


func _process(_delta: float) -> void:
	if _batch_state.is_empty():
		return
	var s := XState.current
	var items: Array = _batch_state.items
	var is_equip: bool = bool(_batch_state.is_equip)
	var is_save: bool = bool(_batch_state.save_mode)
	var start_us := Time.get_ticks_usec()
	var processed_this_frame := 0
	while int(_batch_state.cursor) < items.size():
		if processed_this_frame > 0 and Time.get_ticks_usec() - start_us >= BATCH_FRAME_BUDGET_USEC:
			break
		var rec: Dictionary = items[int(_batch_state.cursor)]
		_batch_state.cursor = int(_batch_state.cursor) + 1
		processed_this_frame += 1
		var abort_reason := str(_batch_state.abort_reason)
		if abort_reason != "":
			_batch_state.fail = int(_batch_state.fail) + 1
			continue
		if is_equip:
			if is_save:
				var err := XStarWarehouse.deposit_gear(s, rec)
				if err == "":
					_batch_state.ok = int(_batch_state.ok) + 1
				else:
					if str(_batch_state.first_reason) == "":
						_batch_state.first_reason = err
					_batch_state.fail = int(_batch_state.fail) + 1
					if XStarWarehouse.seal_failed or err == XStarWarehouse.WRITE_FAILED or err == XStarWarehouse.SEAL_FAILED:
						_batch_state.abort_reason = err
			else:
				if XStarWarehouse.bag_gear_limit > 0 and s.gear.size() >= XStarWarehouse.bag_gear_limit:
					_batch_state.abort_reason = XStarWarehouse.BAG_FULL
					if str(_batch_state.first_reason) == "":
						_batch_state.first_reason = XStarWarehouse.BAG_FULL
					_batch_state.fail = int(_batch_state.fail) + 1
				elif XStarWarehouse.withdraw_gear(s, rec):
					_batch_state.ok = int(_batch_state.ok) + 1
				else:
					var err := XStarWarehouse.last_error if XStarWarehouse.last_error != "" else XStarWarehouse.REASON_CANNOT_WITHDRAW
					if str(_batch_state.first_reason) == "":
						_batch_state.first_reason = err
					_batch_state.fail = int(_batch_state.fail) + 1
					if XStarWarehouse.seal_failed or err == XStarWarehouse.WRITE_FAILED or err == XStarWarehouse.SEAL_FAILED:
						_batch_state.abort_reason = err
		else:
			if is_save:
				var idx := XPets.list(s).find_custom(func(p): return is_same(p, rec))
				if idx < 0:
					if str(_batch_state.first_reason) == "":
						_batch_state.first_reason = "不可存放"
					_batch_state.fail = int(_batch_state.fail) + 1
				elif idx == XPets.war_index(s):
					if str(_batch_state.first_reason) == "":
						_batch_state.first_reason = XStarWarehouse.REASON_WAR_PET
					_batch_state.fail = int(_batch_state.fail) + 1
				elif XStarWarehouse.deposit_pet(s, idx):
					_batch_state.ok = int(_batch_state.ok) + 1
				else:
					var err := XStarWarehouse.last_error if XStarWarehouse.last_error != "" else "不可存放"
					if str(_batch_state.first_reason) == "":
						_batch_state.first_reason = err
					_batch_state.fail = int(_batch_state.fail) + 1
					if XStarWarehouse.seal_failed or err == XStarWarehouse.WRITE_FAILED or err == XStarWarehouse.SEAL_FAILED:
						_batch_state.abort_reason = err
			else:
				if XStarWarehouse.withdraw_pet(s, rec):
					_batch_state.ok = int(_batch_state.ok) + 1
				else:
					var err := XStarWarehouse.last_error if XStarWarehouse.last_error != "" else XStarWarehouse.REASON_CANNOT_WITHDRAW
					if str(_batch_state.first_reason) == "":
						_batch_state.first_reason = err
					_batch_state.fail = int(_batch_state.fail) + 1
					if XStarWarehouse.seal_failed or err == XStarWarehouse.WRITE_FAILED or err == XStarWarehouse.SEAL_FAILED:
						_batch_state.abort_reason = err
	_update_batch_busy_ui()
	if int(_batch_state.cursor) >= items.size():
		_finish_batch_execution()


func _update_batch_busy_ui() -> void:
	if _batch_state.is_empty() or confirm_overlay == null:
		return
	var is_save: bool = bool(_batch_state.save_mode)
	var is_equip: bool = bool(_batch_state.is_equip)
	var unit := "件" if is_equip else "只"
	var done := int(_batch_state.cursor)
	var total := (_batch_state.items as Array).size()
	confirm_title.text = T_BUSY_SAVE_TITLE if is_save else T_BUSY_TAKE_TITLE
	confirm_body.text = "处理中：%d / %d %s" % [done, total, unit]
	confirm_preview.text = T_BUSY_HINT
	if confirm_btn_row != null:
		confirm_btn_row.visible = false
	confirm_overlay.visible = true
	_center_confirm()


func _finish_batch_execution() -> void:
	var ok_n := int(_batch_state.ok)
	var fail_n := int(_batch_state.fail)
	var first_reason := str(_batch_state.first_reason)
	var is_save: bool = bool(_batch_state.save_mode)
	var is_pet := not bool(_batch_state.is_equip)
	_batch_state.clear()
	XStarWarehouse.end_batch_save_cache()
	var summary := XStarWarehouse.batch_summary(is_save, is_pet, ok_n, fail_n, first_reason)
	var res := {"ok": ok_n, "fail": fail_n, "reason": first_reason, "summary": summary}
	_selected.clear()
	_sel_cache_dirty = true
	if confirm_btn_row != null:
		confirm_btn_row.visible = true
	if confirm_overlay != null:
		confirm_overlay.visible = false
	_batch_finish_block_until = Time.get_ticks_msec() + BATCH_POST_GUARD_MS
	XSound.system(1 if ok_n > 0 else 3)
	if summary != "":
		XToast.show_text(summary, fail_n > 0)
	mode = "list"
	_reload(true)
	if data.is_empty():
		index = -1
		_refresh()
	batch_finished.emit(res)


func open_batch_confirm() -> void:
	if not _enhanced() or is_batch_busy():
		return
	if mode == "search":
		_exit_search(false)
	if mode == "picker":
		_close_picker(false)
	var live := _live_selected()
	if live.is_empty():
		XSound.system(3)
		return
	var n := live.size()
	var unit := "件" if _is_equip() else "只"
	var noun := "装备" if _is_equip() else "宠物"
	var hidden_n := 0
	for item in live:
		if not data.any(func(d): return is_same(d, item)):
			hidden_n += 1
	confirm_title.text = T_CONFIRM_SAVE_TITLE if save_mode else T_CONFIRM_TAKE_TITLE
	var hidden_tip := "（其中 %d %s不在当前筛选中）" % [hidden_n, unit] if hidden_n > 0 else ""
	if save_mode:
		confirm_body.text = "确定将已选的 %d %s%s存入星级仓库？%s" % [n, unit, noun, hidden_tip]
	else:
		confirm_body.text = "确定从星级仓库取出已选的 %d %s%s？%s" % [n, unit, noun, hidden_tip]
	var preview_names := []
	for i in range(mini(3, n)):
		var item: Dictionary = live[i]
		preview_names.append(XQuality.list_name(item) if _is_equip() else pet_label(item))
	var suffix := " 等 %d %s" % [n, unit] if n > 3 else ""
	confirm_preview.text = "包含：" + "、".join(preview_names) + suffix
	confirm_ok_btn.text = T_BTN_OK_SAVE if save_mode else T_BTN_OK_TAKE
	if confirm_btn_row != null:
		confirm_btn_row.visible = true
	_confirm_index = 2
	mode = "confirm"
	confirm_overlay.visible = true
	_refresh_confirm_buttons()
	_center_confirm()
	_center_confirm.call_deferred()
	XSound.system(1)
	_refresh()


func _close_confirm(play_cancel := true) -> void:
	if is_batch_busy():
		return
	if confirm_overlay != null:
		confirm_overlay.visible = false
	if mode == "confirm":
		mode = "list" if not data.is_empty() else "toolbar"
		if mode == "list":
			_clamp_list_cursor()
	if play_cancel:
		XSound.system(2)
	_refresh()


## UI 触发的分帧批量执行：显示「处理中」进度并锁定全部输入防连点，逐件走原有落盘与 pending 事务
func start_batch_execution() -> void:
	if not _enhanced() or is_batch_busy():
		return
	var live := _live_selected()
	if live.is_empty():
		if confirm_overlay != null:
			confirm_overlay.visible = false
		mode = "list" if not data.is_empty() else "toolbar"
		if mode == "list":
			_clamp_list_cursor()
		_refresh()
		return
	XStarWarehouse.begin_batch_save_cache()
	_batch_state = {
		"items": live,
		"cursor": 0,
		"is_equip": _is_equip(),
		"save_mode": save_mode,
		"ok": 0,
		"fail": 0,
		"first_reason": "",
		"abort_reason": "",
	}
	mode = "confirm"
	_update_batch_busy_ui()
	_update_help()


func execute_batch() -> Dictionary:
	if is_batch_busy():
		return {"ok": 0, "fail": 0, "summary": ""}
	var live := _live_selected()
	if confirm_overlay != null:
		confirm_overlay.visible = false
	if live.is_empty():
		mode = "list" if not data.is_empty() else "toolbar"
		if mode == "list":
			_clamp_list_cursor()
		_refresh()
		return {"ok": 0, "fail": 0, "summary": ""}
	var s := XState.current
	var res: Dictionary
	if _is_equip():
		res = XStarWarehouse.deposit_gear_batch(s, live) if save_mode else XStarWarehouse.withdraw_gear_batch(s, live)
	else:
		res = XStarWarehouse.deposit_pet_batch(s, live) if save_mode else XStarWarehouse.withdraw_pet_batch(s, live)
	_selected.clear()
	_sel_cache_dirty = true
	_batch_finish_block_until = Time.get_ticks_msec() + BATCH_POST_GUARD_MS
	XSound.system(1 if int(res.get("ok", 0)) > 0 else 3)
	var msg := str(res.get("summary", ""))
	if msg != "":
		XToast.show_text(msg, int(res.get("fail", 0)) > 0)
	mode = "list"
	_reload(true)
	if data.is_empty():
		index = -1
		_refresh()
	return res


# ---- T810 选择逻辑（认实例引用 is_same，不认列表行号）----

func is_selected(rec: Dictionary) -> bool:
	return _selected.any(func(e): return is_same(e, rec))


func selected_count() -> int:
	return _live_selected().size()


func selected_items() -> Array:
	return _live_selected()


func _can_select(rec: Dictionary) -> bool:
	var s := XState.current
	if _is_equip():
		return XStarWarehouse.can_deposit_gear(s, rec) if save_mode else XStarWarehouse.can_withdraw_gear(s, rec)
	return XStarWarehouse.can_deposit_pet(s, rec) if save_mode else XStarWarehouse.can_withdraw_pet(rec)


func _prune_selection() -> void:
	if _selected.is_empty():
		return
	var before := _selected.size()
	_selected = _selected.filter(func(sel): return raw_data.any(func(e): return is_same(e, sel)))
	if _selected.size() != before:
		_sel_cache_dirty = true


func _live_selected() -> Array:
	_prune_selection()
	var s := XState.current
	if _is_equip() and save_mode:
		XAlienation.begin_batch(s)
		var out := _selected.filter(func(e): return _can_select(e))
		XAlienation.end_batch()
		return out
	return _selected.filter(func(e): return _can_select(e))


func _selectable_filtered() -> Array:
	var out := []
	if _can_select_cache.size() == data.size():
		for i in range(data.size()):
			if bool(_can_select_cache[i]):
				out.append(data[i])
		return out
	return data.filter(func(e): return _can_select(e))


func _all_filtered_selected() -> bool:
	_ensure_selection_cache()
	return _cached_selectable_count > 0 and _cached_selected_in_data >= _cached_selectable_count


func toggle_select_item(rec: Dictionary) -> bool:
	if rec.is_empty() or is_batch_busy():
		return false
	if is_selected(rec):
		_selected = _selected.filter(func(e): return not is_same(e, rec))
		_sel_cache_dirty = true
		XSound.system(0)
		_refresh()
		return false
	if not _can_select(rec):
		XSound.system(3)
		if _is_equip():
			if save_mode:
				var reason := XStarWarehouse.deposit_block_reason(XState.current, rec)
				XToast.show_text(reason if reason != "" else "不可存放", true)
			else:
				XToast.show_text(T_CANNOT_WITHDRAW, true)
		elif save_mode:
			XToast.show_text(XStarWarehouse.REASON_WAR_PET, true)
		return false
	_selected.append(rec)
	_sel_cache_dirty = true
	XSound.system(0)
	_refresh()
	return true


func toggle_multi_mode() -> void:
	if not _enhanced() or is_batch_busy():
		return
	multi_mode = not multi_mode
	XSound.system(1)
	if multi_mode and mode == "category" and not data.is_empty():
		mode = "list"
		if index < 0:
			index = 0
	_refresh()


func toggle_select_all_filtered() -> void:
	if not _enhanced() or is_batch_busy():
		return
	var items := _selectable_filtered()
	if items.is_empty():
		XSound.system(3)
		if _is_equip():
			XToast.show_text(T_NO_SELECTABLE_SAVE_EQUIP if save_mode else T_NO_SELECTABLE_TAKE_EQUIP, true)
		else:
			XToast.show_text(T_NO_SELECTABLE_SAVE_PET if save_mode else T_NO_SELECTABLE_TAKE_PET, true)
		return
	if _all_filtered_selected():
		_selected = _selected.filter(func(sel): return not items.any(func(e): return is_same(e, sel)))
	else:
		for e in items:
			if not is_selected(e):
				_selected.append(e)
	_sel_cache_dirty = true
	XSound.system(1)
	_refresh()


func clear_selection() -> void:
	if _selected.is_empty() or is_batch_busy():
		return
	_selected.clear()
	_sel_cache_dirty = true
	XSound.system(2)
	_refresh()


func clear_filters() -> void:
	filter_slot = 0
	filter_quality = -1
	search_query = ""
	if search_edit != null and search_edit.text != "":
		_syncing_search = true
		search_edit.text = ""
		_syncing_search = false
	top = 0
	XSound.system(1)
	_reload(true)


func set_filter(slot := 0, quality_grade := -1, query := "", sort := "order") -> void:
	filter_slot = slot
	filter_quality = quality_grade
	search_query = query
	sort_mode = sort
	if search_edit != null and search_edit.text != query:
		_syncing_search = true
		search_edit.text = query
		_syncing_search = false
	top = 0
	_reload(true)


# ---- T810 搜索框与软键盘 ----

func _is_typing() -> bool:
	return _enhanced() and (mode == "search" or (search_edit != null and search_edit.has_focus()))


func _enter_search(return_mode := "") -> void:
	if not _enhanced() or search_edit == null:
		return
	if return_mode != "":
		_search_return_mode = return_mode
	elif mode != "search":
		_search_return_mode = mode
	mode = "search"
	search_edit.grab_focus()
	if not search_edit.is_editing():
		search_edit.edit()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show(search_edit.text, search_edit.get_global_rect(), DisplayServer.KEYBOARD_TYPE_DEFAULT)
	_refresh()


func _exit_search(restore_mode := true) -> void:
	if search_edit != null and search_edit.has_focus():
		search_edit.release_focus()
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_hide()
	if restore_mode and mode == "search":
		mode = _search_return_mode if _search_return_mode in ["toolbar", "list", "category"] else "toolbar"
		if mode == "list":
			_clamp_list_cursor()
	_refresh()


func _on_search_focus_entered() -> void:
	if not _enhanced():
		return
	if mode == "picker":
		_close_picker(false)
	if mode != "search":
		_search_return_mode = mode if mode in ["toolbar", "list", "category"] else "toolbar"
		mode = "search"
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		DisplayServer.virtual_keyboard_show(search_edit.text, search_edit.get_global_rect(), DisplayServer.KEYBOARD_TYPE_DEFAULT)
	_refresh()


func _on_search_text_changed(new_text: String) -> void:
	if _syncing_search:
		return
	search_query = new_text
	top = 0
	_reload(true)


func _on_search_submitted(_text: String) -> void:
	_exit_search(false)
	if not data.is_empty():
		mode = "list"
		_select(0)
	else:
		mode = "toolbar"
		_refresh()


func _enter_toolbar(ctrl_key := "") -> void:
	if not _enhanced():
		return
	if mode in ["category", "list"]:
		_tool_return_mode = mode
	mode = "toolbar"
	var ctrls := _toolbar_controls()
	if ctrl_key != "":
		var idx := ctrls.find(ctrl_key)
		if idx >= 0:
			_toolbar_index = idx
	XSound.system(0)
	_refresh()


func _activate_toolbar_control() -> void:
	var ctrls := _toolbar_controls()
	if _toolbar_index < 0 or _toolbar_index >= ctrls.size():
		return
	match str(ctrls[_toolbar_index]):
		"slot":
			_open_picker("slot")
		"quality":
			_open_picker("quality")
		"sort":
			_open_picker("sort")
		"search":
			_enter_search("toolbar")
		"clear_filter":
			if _has_active_filter():
				clear_filters()
			else:
				XSound.system(3)
		"multi":
			toggle_multi_mode()
		"select_all":
			toggle_select_all_filtered()
		"clear_sel":
			if selected_count() > 0:
				clear_selection()
			else:
				XSound.system(3)
		"batch":
			open_batch_confirm()


# ---- 绘制（操作 ["t", 文字, x, y, 宽, 行高, 对齐, 字号, 颜色]／["i", 图标, x, y]，与参照同形） ----
static func _t(text: String, x: float, y: float, w: float, color := XUI.TEXT, align := "left") -> Array:
	return ["t", text, x, y, w, LH, align, XUI.FONT_SIZE, color]


static func cat_ops() -> Array:
	if XTianqiPetHide.active():  # 天启篇隐藏宠物：只剩「装备」
		return [_t("装备", 6, 0, CAT_W - 12, XUI.TEXT, "center")]
	return [_t("装备", 6, 0, CAT_W - 12, XUI.TEXT, "center"), _t("宠物", CAT_W + 12 + 6, 0, CAT_W - 12, XUI.TEXT, "center")]


static func cell(i: int, first_row := 0) -> Vector2:
	return Vector2((i % 2) * COL_STEP, (floori(i / 2.0) - first_row) * LH)


static func number_width() -> float:
	return XActorBook.js_width("000", XUI.FONT_SIZE)


## Window_StarItemList.drawItem
static func gear_ops(rec: Dictionary, p: Vector2) -> Array:
	var w := COL_W - 6.0 - number_width()
	return [["i", int(rec.get("iconIndex", 0)), p.x + 2.0, p.y + 2.0],
		_t(XQuality.list_name(rec), p.x + 36.0, p.y, w - 36.0, XGear.color(rec))]


static func pet_ops(text: String, p: Vector2) -> Array:
	return [_t(text, p.x, p.y, COL_W - 6.0 - number_width())]


func pet_label(pet: Dictionary) -> String:
	return XPets.pet_name(XState.current, pet) if save_mode else XStarWarehouse.stored_pet_name(pet)


func list_ops() -> Array:
	var ops := []
	for i in range(top * 2, mini((top + list_rows()) * 2, data.size())):
		ops += gear_ops(data[i], cell(i, top)) if _is_equip() else pet_ops(pet_label(data[i]), cell(i, top))
	return ops


func _paint_cat(c: XMVCanvas) -> void:
	c.cursor(Rect2(category * (CAT_W + 12), 0, CAT_W, LH), mode == "category")
	XActorBook.paint_ops(c, cat_ops())


func _paint_checkbox(c: XMVCanvas, p: Vector2, checked: bool, enabled: bool) -> void:
	var r := Rect2(p.x + 3.0, p.y + (LH - CHECK_BOX) * 0.5, CHECK_BOX, CHECK_BOX)
	if checked:
		c.draw_rect(r, Color(0.24, 0.56, 0.78, 0.92), true)
		c.draw_rect(r, Color(0.98, 0.86, 0.48, 0.98), false, 1.5)
		c.draw_line(Vector2(r.position.x + 4.0, r.position.y + 10.5), Vector2(r.position.x + 8.5, r.position.y + 15.0), Color.WHITE, 2.2, true)
		c.draw_line(Vector2(r.position.x + 8.5, r.position.y + 15.0), Vector2(r.position.x + 16.0, r.position.y + 5.5), Color.WHITE, 2.2, true)
	elif enabled:
		c.draw_rect(r, Color(0.05, 0.08, 0.14, 0.55), true)
		c.draw_rect(r, Color(0.76, 0.84, 0.96, 0.65), false, 1.2)
	else:
		c.draw_rect(r, Color(0.08, 0.08, 0.10, 0.30), true)
		c.draw_rect(r, Color(0.55, 0.58, 0.65, 0.35), false, 1.0)


func _paint_list(c: XMVCanvas) -> void:
	if not _enhanced():
		if index >= 0 and floori(index / 2.0) >= top and floori(index / 2.0) < top + list_rows():
			var p := cell(index, top)
			c.cursor(Rect2(p.x, p.y, COL_W, LH), mode == "list")
		XActorBook.paint_ops(c, list_ops())
		return

	if data.is_empty():
		var cy := maxf(120.0, c.size.y * 0.42)
		if _has_active_filter():
			var main_msg := T_EMPTY_FILTER_EQUIP if _is_equip() else T_EMPTY_FILTER_PET
			var sub_msg := T_EMPTY_FILTER_SUB_EQUIP if _is_equip() else T_EMPTY_FILTER_SUB_PET
			c.text(main_msg, 0.0, cy, c.size.x, "center", XUI.SYSTEM, 24, LH)
			c.text(sub_msg, 0.0, cy + 40.0, c.size.x, "center", Color(0.84, 0.88, 0.95, 0.85), 18, LH)
		else:
			var empty_msg := (T_EMPTY_SAVE_EQUIP if save_mode else T_EMPTY_TAKE_EQUIP) if _is_equip() else (T_EMPTY_SAVE_PET if save_mode else T_EMPTY_TAKE_PET)
			c.text(empty_msg, 0.0, cy, c.size.x, "center", Color(0.84, 0.88, 0.95, 0.85), 22, LH)
		return

	if index >= 0 and floori(index / 2.0) >= top and floori(index / 2.0) < top + list_rows():
		var cp := cell(index, top)
		c.cursor(Rect2(cp.x, cp.y, COL_W, LH), mode == "list")

	_ensure_selection_cache()
	var equip := _is_equip()
	for i in range(top * 2, mini((top + list_rows()) * 2, data.size())):
		var rec: Dictionary = data[i]
		var p := cell(i, top)
		var sel := bool(_selected_flags[i]) if i < _selected_flags.size() else is_selected(rec)
		var can := bool(_can_select_cache[i]) if i < _can_select_cache.size() else _can_select(rec)
		if sel:
			c.draw_rect(Rect2(p.x, p.y + 1.0, COL_W, LH - 2.0), Color(0.24, 0.56, 0.78, 0.22), true)
		_paint_checkbox(c, p, sel, can)
		if equip:
			c.icon(int(rec.get("iconIndex", 0)), p.x + CHECK_W + 2.0, p.y + 2.0, 1.0 if can else 0.58)
			var tag_w := 68.0 if (save_mode and not can) else 0.0
			var name_w := COL_W - 6.0 - number_width() - CHECK_W - 36.0 - tag_w
			var col := XGear.color(rec)
			if not can:
				col = Color(col.r, col.g, col.b, 0.62)
			c.text(XQuality.list_name(rec), p.x + CHECK_W + 36.0, p.y, name_w, "left", col, XUI.FONT_SIZE, LH)
			if save_mode and not can:
				c.text(T_NO_DEPOSIT_TAG, p.x + COL_W - 74.0, p.y, 70.0, "right", Color(0.86, 0.62, 0.58, 0.88), 16, LH)
		else:
			var text_col := XUI.TEXT if can else Color(0.78, 0.82, 0.88, 0.68)
			c.text(pet_label(rec), p.x + CHECK_W + 4.0, p.y, COL_W - 6.0 - number_width() - CHECK_W - 4.0, "left", text_col, XUI.FONT_SIZE, LH)


## T050：天启篇新界面开着且列表超一页时少放一行，给翻页件腾地方（见 XListPager.rows_for；总量按行算）
func list_rows() -> int:
	if _enhanced():
		return ENH_ROWS
	return XListPager.rows_for(ROWS, ceili(data.size() / 2.0))


func _pager_step(d: int) -> void:
	if data.is_empty():
		return
	if mode != "list" or index < 0:   # 没选中项（分类态）只翻不挪
		top = XListPager.top_of(XListPager.page_of(top, list_rows(), ceili(data.size() / 2.0)) + d, list_rows(), ceili(data.size() / 2.0))
		_refresh()
		return
	var r := XMenu.page(top, index, data.size(), list_rows(), d, 2)
	top = r[0]
	if r[1] != index:
		XSound.system(0)
		_select(r[1])
	else:
		_refresh()


func _refresh() -> void:
	list_win.up_arrow = top > 0
	list_win.down_arrow = (top + list_rows()) * 2 < data.size()
	if list_pager != null:   # 有翻页件时它自己画页码，底边的下箭头不要
		list_pager.set_state(top, list_rows(), ceili(data.size() / 2.0))
		list_win.down_arrow = list_win.down_arrow and not list_pager.visible
	for w in [cat_win, list_win]:
		w.refresh()
	if _enhanced():
		_update_toolbar_ui()
	_update_help()
	if skin != null:
		skin.sync()


## updateHelp：列表有光标且选中装备时出说明卡，贴着选中格
func _update_help() -> void:
	if skin != null:   # 新页：说明并进右牌，不画浮动说明卡
		help_card.show_for({})
		return
	if mode != "list" or not _is_equip() or index < 0 or index >= data.size():
		help_card.show_for({})
		return
	help_card.show_for(data[index])
	if STAR_HELP_DRIFT:
		_drift = drift_step(_drift, help_card.size)
		help_card.position = _drift
		return
	var p := cell(index, top)
	help_card.place_for_row(Rect2(_list_rect().position + Vector2(XMVWindow.PADDING, XMVWindow.PADDING) + p, Vector2(COL_W, LH)))


## 原版 Sprite_ItemHelp.setItem 的位置修正（HelpExtend 第 337～347 行），在上一次的位置上累加
static func drift_step(p: Vector2, card: Vector2) -> Vector2:
	p.x += 52 if p.x < 900 else -10
	if p.y < 220:
		p.y += 32
	if p.y > 400:
		p.y -= 100
	if p.y > 500:
		p.y -= 250
	if p.x + card.x > 1280:
		p.x = 1280 - card.x - 30
	if p.y + card.y > 720:
		p.y = 720 - card.y - 30
	return p


# ---- 操作 ----
func ok() -> void:
	if _enhanced():
		if is_batch_busy():
			return
		match mode:
			"picker":
				_choose_picker(_picker_index)
				return
			"confirm":
				match _confirm_index:
					0:
						_close_confirm()
					1:
						clear_selection()
						_close_confirm(false)
					2:
						start_batch_execution()
				return
			"toolbar":
				_activate_toolbar_control()
				return
			"list":
				if multi_mode:
					if index >= 0 and index < data.size():
						toggle_select_item(data[index])
					return
				if selected_count() > 0:
					open_batch_confirm()
					return
	XSound.system(1)  # 分类窗、列表的确定都只有普通确定音
	match mode:
		"category":
			mode = "list"
			_select(0)
		"list":
			_move_item()


## onItemOk：存入／取出一件；空格只刷新
func _move_item() -> void:
	var s := XState.current
	var e = data[index] if index >= 0 and index < data.size() else null
	if e != null:
		if _is_equip():
			if save_mode:
				var msg := XStarWarehouse.deposit_gear(s, e)
				if msg != "":
					XToast.show_text(msg, true)
			else:
				XStarWarehouse.withdraw_gear(s, e)
		elif save_mode:
			XStarWarehouse.deposit_pet(s, XPets.list(s).find_custom(func(p): return is_same(p, e)))
		else:
			XStarWarehouse.withdraw_pet(s, e)
		# 写盘失败（Codex 审查第 4 项）：这次存取已整个退回，提示玩家；存入装备的失败上面已经提示过
		if XStarWarehouse.last_error != "" and not (save_mode and _is_equip()):
			XToast.show_text(XStarWarehouse.last_error, true)
	_reload()


func cancel() -> void:
	if _enhanced():
		if is_batch_busy():
			return
		match mode:
			"confirm":
				_close_confirm()
				return
			"picker":
				_close_picker()
				return
			"search":
				XSound.system(2)
				_exit_search(true)
				return
			"toolbar":
				XSound.system(2)
				mode = _tool_return_mode if _tool_return_mode in ["category", "list"] else "category"
				if mode == "list":
					if data.is_empty():
						mode = "category"
						index = -1
					else:
						_clamp_list_cursor()
				_refresh()
				return
			"list":
				if multi_mode:
					XSound.system(2)
					multi_mode = false
					_refresh()
					return
	XSound.system(2)
	match mode:
		"list":
			if skin != null and not skin.show_ring:   # 新页只剩装备一类：没有分类这一层，直接离开
				help_card.show_for({})
				closed.emit()
				return
			mode = "category"
			index = -1
			_refresh()
		"category":
			if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
				DisplayServer.virtual_keyboard_hide()
			help_card.show_for({})
			closed.emit()


func _select(i: int) -> void:
	index = i
	top = XMenu._scroll_to(floori(maxi(i, 0) / 2.0), top, list_rows())
	_refresh()


func _set_category(i: int) -> void:
	if i == category or (XTianqiPetHide.active() and CATS[i] != "equip"):  # 天启篇隐藏宠物：选不到宠物那一格
		return
	category = i
	XSound.system(0)
	top = 0
	if _enhanced():
		_selected.clear()
		multi_mode = false
		filter_slot = 0
		filter_quality = -1
		search_query = ""
		if search_edit != null and search_edit.text != "":
			_syncing_search = true
			search_edit.text = ""
			_syncing_search = false
		if not _is_equip() and sort_mode not in XStarWarehouse.PET_SORT_MODES:
			sort_mode = "order"
	_reload()


func _move(dx: int, dy: int, wrap: bool) -> void:
	match mode:
		"confirm":
			if dx != 0:
				var next_ci := clampi(_confirm_index + (1 if dx > 0 else -1), 0, 2)
				if next_ci != _confirm_index:
					_confirm_index = next_ci
					XSound.system(0)
					_refresh_confirm_buttons()
		"picker":
			if dy != 0 and not _picker_options.is_empty():
				var next_pi := XMenu._move(_picker_index, dy, _picker_options.size(), wrap)
				if next_pi != _picker_index:
					_picker_index = next_pi
					XSound.system(0)
					_refresh_picker_styles()
		"toolbar":
			var ctrls := _toolbar_controls()
			if dy < 0:
				mode = "category"
				index = -1
				XSound.system(0)
				_refresh()
			elif dy > 0:
				if not data.is_empty():
					mode = "list"
					XSound.system(0)
					_select(clampi(index, 0, data.size() - 1) if index >= 0 else 0)
			elif dx != 0 and not ctrls.is_empty():
				var next_ti := XMenu._move(_toolbar_index, dx, ctrls.size(), wrap)
				if next_ti != _toolbar_index:
					_toolbar_index = next_ti
					XSound.system(0)
					_refresh()
		"category":
			# Window_HorzCommand：左右（按住不回绕），上下不动（新页的环是竖排：↑↓ 也换类）
			if skin != null and dx == 0:
				dx = dy
			if dx != 0:
				_set_category(XMenu._move(category, dx, 2, wrap))
		"list":
			# Window_Selectable（两列）：右／左逐格可跨行，首尾不回绕；上／下跳一行（±2），到边不动
			var n := data.size()
			var i := index
			var c := cols()
			if c == 1:   # 新页 16:9 一列：左右不动，上下逐行
				dx = 0
			if dx > 0 and index < n - 1:
				i = index + 1
			elif dx < 0 and index > 0:
				i = index - 1
			elif dy > 0 and index < n - c:
				i = index + c
			elif dy < 0 and index >= c:
				i = index - c
			if i != index:
				XSound.system(0)
				_select(i)


## 列表一行几格：旧页固定两列；新页 16:9 一列、20:9 两列（T306）
func cols() -> int:
	return skin.cols() if skin != null else 2


func _list_cell_at(p: Vector2) -> Dictionary:
	var lr := _list_rect()
	if not lr.has_point(p):
		return {"index": -1, "on_check": false}
	var pad := XMVWindow.PADDING
	var row := floori((p.y - lr.position.y - pad) / LH)
	if row < 0 or row >= list_rows():
		return {"index": -1, "on_check": false}
	var lx := p.x - lr.position.x - pad
	var col := 1 if lx >= COL_STEP else 0
	var local_x := lx - col * COL_STEP
	if local_x < 0.0 or local_x > COL_W:
		return {"index": -1, "on_check": false}
	var i := (top + row) * 2 + col
	if i < 0 or i >= data.size():
		return {"index": -1, "on_check": false}
	return {"index": i, "on_check": _enhanced() and local_x <= CHECK_W + 4.0}


func _input(event: InputEvent) -> void:
	if not _enhanced():
		return
	if is_batch_busy():
		XKeyMap.handled(self)
		return
	if _is_typing():
		if event is InputEventMouseButton and event.pressed:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and search_edit != null and not search_edit.get_global_rect().has_point(mb.global_position):
				_exit_search(true)
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				XKeyMap.handled(self)
				XSound.system(2)
				_exit_search(true)
			return
		# T810 P3-2：XKeyMap 把 x／k／小键盘 0 绑进了 ui_cancel，LineEdit 收到 ui_cancel 会自动退出编辑；
		# 编辑中拦截带可打印字符的 ui_cancel 键并代为插入，保持输入不中断（Esc／手柄 B 等 unicode=0 照常退出搜索）
		if event is InputEventKey and event.pressed:
			var k := event as InputEventKey
			if k.unicode != 0 and not k.ctrl_pressed and not k.meta_pressed and not k.alt_pressed and event.is_action_pressed("ui_cancel"):
				XKeyMap.handled(self)
				if search_edit != null and search_edit.editable:
					if search_edit.has_selection():
						search_edit.delete_text(search_edit.get_selection_from_column(), search_edit.get_selection_to_column())
					search_edit.insert_text_at_caret(String.chr(k.unicode))
					if not search_edit.is_editing():
						search_edit.edit()
					if search_query != search_edit.text:
						_on_search_text_changed(search_edit.text)
				return
		if XKeyMap.popup_cancel(event, self):
			XKeyMap.handled(self)
			XSound.system(2)
			_exit_search(true)
			return


func _gui_input(event: InputEvent) -> void:
	if skin != null:
		return   # 新布局的点击由各组件自己接（XSkinStarWarehousePage）
	if _enhanced() and is_batch_busy():
		return
	var lr := _list_rect()
	if _enhanced() and event is InputEventMouseMotion and _drag_active:
		var dy := (event as InputEventMouseMotion).position.y - _drag_start_y
		if absf(dy) >= 12.0:
			_drag_moved = true
		if _drag_moved:
			var max_top := maxi(0, ceili(data.size() / 2.0) - list_rows())
			var next_top := clampi(_drag_start_top - roundi(dy / LH), 0, max_top)
			if next_top != top:
				top = next_top
				_refresh()
		return
	if event is InputEventMouseButton and not event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if _drag_active:
			var was_moved := _drag_moved
			_drag_active = false
			_drag_moved = false
			if not was_moved and _enhanced() and mode in ["list", "category", "toolbar"] and lr.has_point((event as InputEventMouseButton).position):
				_handle_list_click((event as InputEventMouseButton).position)
		return
	if not (event is InputEventMouseButton and event.pressed):
		return
	var p: Vector2 = event.position
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			cancel()
		MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP:
			if lr.has_point(p):
				top = clampi(top + (1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1), 0, maxi(0, ceili(data.size() / 2.0) - list_rows()))
				_refresh()
		MOUSE_BUTTON_LEFT:
			var pad := XMVWindow.PADDING
			if CAT_RECT.has_point(p):
				if _enhanced() and mode in ["toolbar", "list"]:
					mode = "category"
					index = -1
				if mode == "category":
					var i := clampi(floori((p.x - pad) / (CAT_W + 12)), 0, 1)
					if i == category:
						ok()
					else:
						_set_category(i)
			elif lr.has_point(p):
				if _enhanced():
					_drag_active = true
					_drag_moved = false
					_drag_start_y = p.y
					_drag_start_top = top
				elif mode == "list":
					var hit := _list_cell_at(p)
					var i := int(hit.index)
					if i >= 0:
						if i == index:
							ok()
						else:
							XSound.system(0)
							_select(i)


func _handle_list_click(p: Vector2) -> void:
	var hit := _list_cell_at(p)
	var i := int(hit.index)
	if i < 0:
		return
	if mode != "list":
		mode = "list"
	if bool(hit.on_check) or multi_mode:
		_select(i)
		toggle_select_item(data[i])
	elif i == index:
		ok()
	else:
		XSound.system(0)
		_select(i)


func _unhandled_input(event: InputEvent) -> void:
	if skin != null and skin.input(event):
		XKeyMap.handled(self)
		return
	if _enhanced() and is_batch_busy():
		XKeyMap.handled(self)
		return
	if _is_typing():
		if XKeyMap.popup_cancel(event, self):
			XKeyMap.handled(self)
			XSound.system(2)
			_exit_search(true)
		return
	if _enhanced():
		if _batch_finish_block_until > 0 and Time.get_ticks_msec() < _batch_finish_block_until and event.is_action_pressed("ui_accept"):
			XKeyMap.handled(self)
			return
		if mode == "confirm":
			if event.is_action_pressed("ui_cancel"):
				XKeyMap.handled(self)
				cancel()
			elif event.is_action_pressed("ui_accept"):
				XKeyMap.handled(self)
				ok()
			elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_left", true):
				XKeyMap.handled(self)
				_move(1 if event.is_action_pressed("ui_right", true) else -1, 0, not event.is_echo())
			return
		if mode == "picker":
			if event.is_action_pressed("ui_cancel"):
				XKeyMap.handled(self)
				cancel()
			elif event.is_action_pressed("ui_accept"):
				XKeyMap.handled(self)
				ok()
			elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true):
				XKeyMap.handled(self)
				_move(0, 1 if event.is_action_pressed("ui_down", true) else -1, not event.is_echo())
			return
		var key := event as InputEventKey
		if key != null and key.pressed and not key.echo:
			var code := key.physical_keycode if key.physical_keycode != 0 else key.keycode
			# T810 P3-1：XKeyRepeat 会把手柄 X（JOY_BUTTON_X）换成 KEY_SHIFT，同时认 C 与 KEY_SHIFT
			if (code == MARK_KEY or code == KEY_SHIFT) and mode == "list" and index >= 0 and index < data.size():
				XKeyMap.handled(self)
				toggle_select_item(data[index])
				return
			if code == TOOLBAR_KEY and mode in ["category", "list"]:
				XKeyMap.handled(self)
				_enter_toolbar()
				return
			if code == SEARCH_KEY and mode in ["category", "list", "toolbar"]:
				XKeyMap.handled(self)
				_enter_search(mode)
				return
		if event.is_action_pressed("mv_dash") and mode == "list" and index >= 0 and index < data.size():
			XKeyMap.handled(self)
			toggle_select_item(data[index])
			return
		if event.is_action_pressed("mv_menu") and mode in ["category", "list"]:
			XKeyMap.handled(self)
			_enter_toolbar()
			return
	if event.is_action_pressed("ui_cancel"):
		XKeyMap.handled(self)
		cancel()
	elif event.is_action_pressed("ui_accept"):
		XKeyMap.handled(self)
		ok()
	elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_up", true):
		XKeyMap.handled(self)
		_move(0, 1 if event.is_action_pressed("ui_down", true) else -1, not event.is_echo())
	elif event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_left", true):
		XKeyMap.handled(self)
		_move(1 if event.is_action_pressed("ui_right", true) else -1, 0, not event.is_echo())
	elif mode == "list" and XMenu.page_dir(event) != 0:
		# 两列列表不接管 pageup／pagedown：走通用翻页（页项数＝行数×2）
		XKeyMap.handled(self)
		if not data.is_empty():
			var r := XMenu.page(top, index, data.size(), list_rows(), XMenu.page_dir(event), 2)
			top = r[0]
			if r[1] != index:
				XSound.system(0)
				_select(r[1])
			else:
				_refresh()
