class_name XTianqiFreePick
extends Control
## 【小A·本机开发】天启启封开局自选角色弹窗（方案 A＋选 (a)：仅限本机开发，未来发行版硬隔离禁用）。
##
## 双重硬守卫：
## - 本脚本类名以 XTianqi 开头，当前发行包由 发行空壳.py 自动替换为空壳；
## - 即使未来天启篇正式开放不再换空壳，open() 与 _apply() 入口均强制校验 XTianqi.local_free_pick()
##   （要求非发行构建 not ReleaseEntry.is_release()、不含 tianqi_release 特性、非测试／非截图、
##    且本机存在 user://modes/xiyou/free_pick_unlock），在任何发行包中恒为 false，无法打开也无法应用。
## - 严格遵守当前难度候选池（XTianqi.pool）、超强者上限（super_cap）与助力位规则（XTianqi.lineup_ok），不放宽出战限制。

const BOX_SIZE := Vector2(1180.0, 650.0)
const TIER_FILTERS := [
	{"key": "all", "label": "全部"},
	{"key": "super", "label": XTier.SUPER},
	{"key": "strong", "label": XTier.STRONG},
	{"key": "weak", "label": XTier.WEAK},
]

var _key := ""
var _picked: Array = []
var _active_slot := 0
var _tier_filter := "all"
var _query := ""
var _on_apply := Callable()
var _on_cancel := Callable()

var _box: Panel
var _slot_btns: Array = []
var _tier_btns: Dictionary = {}
var _search: LineEdit
var _rnd_btn: Button
var _grid: GridContainer
var _status_lbl: Label
var _apply_btn: Button
var _cancel_btn: Button
var _closing := false


## 入口硬闸门：非本机开发自选环境直接返回 null，不创建节点。
static func open(parent: Control, key: String, lineup: Array, focus_slot: int, on_apply: Callable, on_cancel: Callable) -> XTianqiFreePick:
	if parent == null or not XTianqi.local_free_pick():
		return null
	var dlg := XTianqiFreePick.new()
	dlg._setup(key, lineup, focus_slot, on_apply, on_cancel)
	parent.add_child(dlg)
	return dlg


func _init() -> void:
	name = "TianqiFreePickModal"
	mouse_filter = Control.MOUSE_FILTER_STOP
	z_index = 40


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = XUiSkin.theme()
	var vp := get_viewport()
	if vp != null:
		vp.size_changed.connect(_relayout)
		vp.gui_focus_changed.connect(_on_focus_changed)
	_build()
	_relayout()
	_refresh_all()
	_focus_active_slot()
	_focus_active_slot.call_deferred()


func _exit_tree() -> void:
	_closing = true
	var vp := get_viewport()
	if vp != null and vp.gui_focus_changed.is_connected(_on_focus_changed):
		vp.gui_focus_changed.disconnect(_on_focus_changed)


func _focus_active_slot() -> void:
	if _closing or not is_inside_tree():
		return
	if _active_slot >= 0 and _active_slot < _slot_btns.size():
		var b: Button = _slot_btns[_active_slot]
		if is_instance_valid(b):
			b.grab_focus()
			return
	if _cancel_btn != null and is_instance_valid(_cancel_btn):
		_cancel_btn.grab_focus()


## 焦点围栏：弹窗打开期间焦点绝不逃回背后页面按钮（键盘方向键／Tab／手柄均限制在弹窗内）
func _on_focus_changed(node: Control) -> void:
	if _closing or not is_inside_tree():
		return
	if node == null or not is_ancestor_of(node):
		_focus_active_slot.call_deferred()


func _setup(key: String, lineup: Array, focus_slot: int, on_apply: Callable, on_cancel: Callable) -> void:
	_key = key
	_picked = []
	for id in lineup:
		_picked.append(int(id))
	while _picked.size() < XTianqi.LINEUP_SIZE:
		_picked.append(0)
	_picked = _picked.slice(0, XTianqi.LINEUP_SIZE)
	_active_slot = clampi(focus_slot, 0, XTianqi.LINEUP_SIZE - 1)
	_on_apply = on_apply
	_on_cancel = on_cancel


func _build() -> void:
	var dim := ColorRect.new()
	dim.name = "Backdrop"
	dim.color = Color(0.0, 0.0, 0.0, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	_box = Panel.new()
	_box.name = "Box"
	_box.size = BOX_SIZE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.095, 0.125, 0.97)
	sb.border_color = Color(XUiSkin.GOLD, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(XUiSkin.RADIUS)
	_box.add_theme_stylebox_override("panel", sb)
	add_child(_box)

	var d := XTianqi.difficulty(_key)
	var diff_name := str(d.get("name", _key))
	var super_cap := int(d.get("super_cap", 0))
	var rule_brief := "无法获得超强者" if super_cap <= 0 else "最多上阵 %d 名超强者%s" % [
		super_cap, "，助力位可再放 1 名" if XTianqi.HELPER_RULES and bool(d.get("helper_super", false)) else "，助力位不可放超强者"]
	var title := _lbl("本机开发 · 自选启封阵容（%s · %s）" % [diff_name, rule_brief], "title", XUiSkin.fs(22), XUiSkin.GOLD)
	_put(_box, title, Vector2(24, 14), Vector2(820, 36))
	var dev_note := _lbl("仅限本机开发 · 未来发行版硬禁用", "body", XUiSkin.fs(14), XUiSkin.TEXT_2)
	dev_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_put(_box, dev_note, Vector2(BOX_SIZE.x - 320, 22), Vector2(296, 24))

	# 5 个出战槽位条（点击切换当前编辑的槽位）
	_slot_btns.clear()
	var sw := 214.0
	var sgap := 14.0
	var sx0 := 24.0
	for i in XTianqi.LINEUP_SIZE:
		var b := Button.new()
		b.name = "FreePickSlot%d" % i
		b.focus_mode = Control.FOCUS_ALL
		b.clip_contents = true
		b.set_meta("slot_index", i)
		var sx := sx0 + i * (sw + sgap)
		_put(_box, b, Vector2(sx, 58), Vector2(sw, 84))
		b.pressed.connect(func():
			_active_slot = i
			_refresh_slots())
		_slot_btns.append(b)

	# 筛选栏：搜索 + 档位按钮 + 随机填满
	var fy := 154.0
	_search = LineEdit.new()
	_search.name = "FreePickSearch"
	_search.placeholder_text = "搜索角色名 / 称号 / 编号…"
	_search.clear_button_enabled = true
	_search.add_theme_font_override("font", XUiSkin.font("body"))
	_search.add_theme_font_size_override("font_size", XUiSkin.fs(16))
	_put(_box, _search, Vector2(24, fy), Vector2(320, 38))
	_search.text_changed.connect(func(txt: String):
		_query = txt.strip_edges()
		_refresh_grid())

	var tx := 360.0
	_tier_btns.clear()
	for tf in TIER_FILTERS:
		var k := str(tf.key)
		var tb := Button.new()
		tb.name = "FreePickTier_" + k
		tb.text = str(tf.label)
		tb.focus_mode = Control.FOCUS_ALL
		XSkinButton.apply(tb, "", XUiSkin.fs(15))
		_put(_box, tb, Vector2(tx, fy), Vector2(114, 38))
		tb.pressed.connect(func():
			_tier_filter = k
			_refresh_tier_buttons()
			_refresh_grid())
		_tier_btns[k] = tb
		tx += 122.0

	_rnd_btn = Button.new()
	_rnd_btn.name = "FreePickRandom"
	_rnd_btn.text = "随机填满"
	_rnd_btn.focus_mode = Control.FOCUS_ALL
	XSkinButton.apply(_rnd_btn, "", XUiSkin.fs(15))
	_put(_box, _rnd_btn, Vector2(BOX_SIZE.x - 24 - 140, fy), Vector2(140, 38))
	_rnd_btn.pressed.connect(_roll_random)

	# 角色候选网格
	var sc := ScrollContainer.new()
	sc.name = "FreePickScroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_put(_box, sc, Vector2(24, 204), Vector2(BOX_SIZE.x - 48, 368))
	_grid = GridContainer.new()
	_grid.name = "FreePickGrid"
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_grid)

	# 底部状态与按钮
	_status_lbl = _lbl("", "body", XUiSkin.fs(16), XUiSkin.TEXT)
	_status_lbl.name = "FreePickStatus"
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_put(_box, _status_lbl, Vector2(24, 586), Vector2(760, 48))

	_apply_btn = XTianqiStartPage._button("应用阵容", "FreePickApply", true, 18)
	_put(_box, _apply_btn, Vector2(BOX_SIZE.x - 24 - 140 - 12 - 180, 584), Vector2(180, 48))
	_apply_btn.pressed.connect(_apply)

	_cancel_btn = XTianqiStartPage._button("取消", "FreePickCancel", false, 18)
	_put(_box, _cancel_btn, Vector2(BOX_SIZE.x - 24 - 140, 584), Vector2(140, 48))
	_cancel_btn.pressed.connect(cancel)


func _relayout() -> void:
	if _box == null or not is_inside_tree():
		return
	var view := get_viewport_rect().size
	_box.position = ((view - BOX_SIZE) / 2.0).round()


func _refresh_all() -> void:
	_refresh_slots()
	_refresh_tier_buttons()
	_refresh_grid()
	_refresh_status()
	_wire_focus()


func _refresh_slots() -> void:
	for i in _slot_btns.size():
		var b: Button = _slot_btns[i]
		for c in b.get_children():
			b.remove_child(c)
			c.queue_free()
		var aid := int(_picked[i])
		b.set_meta("actor_id", aid)
		var active := i == _active_slot
		var slot_tier := XTianqiSkills.tier_of(aid, true) if aid > 0 else ""
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.22, 0.18, 0.14, 0.96) if active else Color(0.14, 0.135, 0.17, 0.92)
		sb.border_color = XUiSkin.GOLD if active else (Color(_tier_color(slot_tier), 0.65) if aid > 0 and XTianqiActorQuality.on(null, true) else Color(XUiSkin.LINE, 0.55))
		sb.set_border_width_all(2 if active else 1)
		sb.set_corner_radius_all(8)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		var slot_tag := "1 号位" if i == 0 else ("助力位" if i == XTianqi.HELPER_SLOT else "%d 号位" % (i + 1))
		var tag_col := XUiSkin.GOLD if active else XUiSkin.TEXT_2
		_put(b, _lbl(slot_tag + (" ◀" if active else ""), "body", XUiSkin.fs(13), tag_col), Vector2(10, 6), Vector2(194, 20))
		if aid > 0:
			var face := XTianqiStartPage._face(aid)
			if face != null:
				_put(b, XTianqiStartPage._tex(face, Vector2(46, 46)), Vector2(10, 30), Vector2(46, 46))
			var rec := XTianqiFukong.actor_rec_for(aid, true, XDB.rec("Actors", aid))
			var nm := XTextFix.actor_name_in(aid, true, str(rec.get("name", "")))
			var tier := XTianqiSkills.tier_of(aid, true)
			var tc := _tier_color(tier)
			var nl := _lbl(nm, "body", XUiSkin.fs(16), XUiSkin.TEXT)
			nl.clip_text = true
			nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_put(b, nl, Vector2(64, 30), Vector2(140, 24))
			_put(b, _lbl("%s · #%d" % [tier, aid], "body", XUiSkin.fs(13), tc), Vector2(64, 56), Vector2(140, 20))
		else:
			_put(b, _lbl("（未选）", "body", XUiSkin.fs(16), XUiSkin.TEXT_3), Vector2(12, 40), Vector2(180, 24))


func _refresh_tier_buttons() -> void:
	var p := XTianqi.free_pick_pool(_key)
	var counts := {
		"weak": (p.get(XTier.WEAK, []) as Array).size(),
		"strong": (p.get(XTier.STRONG, []) as Array).size(),
		"super": (p.get(XTier.SUPER, []) as Array).size(),
	}
	counts["all"] = int(counts.weak) + int(counts.strong) + int(counts.super)
	if int(counts.super) == 0 and _tier_filter == "super":
		_tier_filter = "all"
	for tf in TIER_FILTERS:
		var k := str(tf.key)
		var tb: Button = _tier_btns.get(k)
		if tb == null:
			continue
		var cnt := int(counts.get(k, 0))
		tb.text = "%s(%d)" % [str(tf.label), cnt]
		tb.disabled = k != "all" and cnt == 0
		var active := k == _tier_filter
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.26, 0.20, 0.14, 0.96) if active else Color(0.14, 0.14, 0.18, 0.92)
		sb.border_color = XUiSkin.GOLD if active else Color(XUiSkin.LINE, 0.45)
		sb.set_border_width_all(2 if active else 1)
		sb.set_corner_radius_all(8)
		for st in ["normal", "hover", "pressed", "focus", "disabled"]:
			tb.add_theme_stylebox_override(st, sb)


func _filtered_ids() -> Array:
	var p := XTianqi.free_pick_pool(_key)
	var tiers: Array = []
	match _tier_filter:
		"super": tiers = [XTier.SUPER]
		"strong": tiers = [XTier.STRONG]
		"weak": tiers = [XTier.WEAK]
		_: tiers = [XTier.SUPER, XTier.STRONG, XTier.WEAK]
	var out: Array = []
	var q := _query.to_lower()
	for t in tiers:
		var ids: Array = (p.get(t, []) as Array).duplicate()
		ids.sort()
		for raw_id in ids:
			var aid := int(raw_id)
			if q != "":
				var rec := XTianqiFukong.actor_rec_for(aid, true, XDB.rec("Actors", aid))
				var nm := XTextFix.actor_name_in(aid, true, str(rec.get("name", ""))).to_lower()
				var nick := XTextFix.actor_nickname_in(aid, true, str(rec.get("nickname", ""))).to_lower()
				if not (nm.contains(q) or nick.contains(q) or str(aid).contains(q)):
					continue
			out.append(aid)
	return out


func _refresh_grid() -> void:
	if _grid == null:
		return
	var refocus_aid := 0
	var vp := get_viewport()
	if vp != null:
		var fo := vp.gui_get_focus_owner()
		if fo != null and _grid.is_ancestor_of(fo):
			refocus_aid = int(fo.get_meta("actor_id", 0))
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	var ids := _filtered_ids()
	if ids.is_empty():
		var empty := _lbl("当前筛选条件下没有可选角色（可清空搜索条件）", "body", XUiSkin.fs(16), XUiSkin.TEXT_2)
		_grid.add_child(empty)
		_wire_focus()
		if refocus_aid > 0:
			_focus_active_slot()
		return
	var refocus_btn: Button = null
	for aid in ids:
		var ab := _actor_button(int(aid))
		_grid.add_child(ab)
		if refocus_aid > 0 and int(aid) == refocus_aid:
			refocus_btn = ab
	_wire_focus()
	if refocus_btn != null:
		refocus_btn.grab_focus()
	elif refocus_aid > 0:
		_focus_active_slot()


## 把键盘方向键、手柄与 Tab/Shift+Tab 的焦点环完全闭合在弹窗内部，防止焦距逸出到背后页面
func _wire_focus() -> void:
	if _slot_btns.is_empty() or _cancel_btn == null:
		return
	var filter_row: Array = []
	if _search != null:
		filter_row.append(_search)
	for tf in TIER_FILTERS:
		var tb: Button = _tier_btns.get(str(tf.key))
		if tb != null and not tb.disabled:
			filter_row.append(tb)
	if _rnd_btn != null:
		filter_row.append(_rnd_btn)
	var grid_btns: Array = []
	if _grid != null:
		for c in _grid.get_children():
			if c is Button and not (c as Button).disabled:
				grid_btns.append(c)
	var bottom_row: Array = []
	if _apply_btn != null and not _apply_btn.disabled:
		bottom_row.append(_apply_btn)
	bottom_row.append(_cancel_btn)

	var first_filter: Control = filter_row[0] if not filter_row.is_empty() else bottom_row[0]
	var first_grid: Control = grid_btns[0] if not grid_btns.is_empty() else bottom_row[0]
	var last_grid: Control = grid_btns[grid_btns.size() - 1] if not grid_btns.is_empty() else first_filter
	var active_slot_btn: Control = _slot_btns[clampi(_active_slot, 0, _slot_btns.size() - 1)]

	# 槽位行
	for i in _slot_btns.size():
		var b: Control = _slot_btns[i]
		b.focus_neighbor_left = b.get_path_to(_slot_btns[posmod(i - 1, _slot_btns.size())])
		b.focus_neighbor_right = b.get_path_to(_slot_btns[posmod(i + 1, _slot_btns.size())])
		b.focus_neighbor_top = b.get_path_to(bottom_row[0])
		b.focus_neighbor_bottom = b.get_path_to(first_filter)

	# 筛选行
	for i in filter_row.size():
		var c: Control = filter_row[i]
		c.focus_neighbor_left = c.get_path_to(filter_row[posmod(i - 1, filter_row.size())])
		c.focus_neighbor_right = c.get_path_to(filter_row[posmod(i + 1, filter_row.size())])
		c.focus_neighbor_top = c.get_path_to(active_slot_btn)
		c.focus_neighbor_bottom = c.get_path_to(first_grid)

	# 候选网格（4 列）
	var cols := maxi(_grid.columns if _grid != null else 4, 1)
	for i in grid_btns.size():
		var c: Control = grid_btns[i]
		var prev_x: Control = grid_btns[i - 1] if i > 0 else grid_btns[grid_btns.size() - 1]
		var next_x: Control = grid_btns[i + 1] if i + 1 < grid_btns.size() else grid_btns[0]
		var up: Control = grid_btns[i - cols] if i >= cols else first_filter
		var down: Control = grid_btns[i + cols] if i + cols < grid_btns.size() else bottom_row[0]
		c.focus_neighbor_left = c.get_path_to(prev_x)
		c.focus_neighbor_right = c.get_path_to(next_x)
		c.focus_neighbor_top = c.get_path_to(up)
		c.focus_neighbor_bottom = c.get_path_to(down)

	# 底部按钮行
	for i in bottom_row.size():
		var c: Control = bottom_row[i]
		c.focus_neighbor_left = c.get_path_to(bottom_row[posmod(i - 1, bottom_row.size())])
		c.focus_neighbor_right = c.get_path_to(bottom_row[posmod(i + 1, bottom_row.size())])
		c.focus_neighbor_top = c.get_path_to(last_grid)
		c.focus_neighbor_bottom = c.get_path_to(active_slot_btn)

	# Tab / Shift+Tab 闭合循环
	var all: Array = []
	all.append_array(_slot_btns)
	all.append_array(filter_row)
	all.append_array(grid_btns)
	all.append_array(bottom_row)
	for i in all.size():
		var c: Control = all[i]
		c.focus_previous = c.get_path_to(all[posmod(i - 1, all.size())])
		c.focus_next = c.get_path_to(all[posmod(i + 1, all.size())])


func _actor_button(aid: int) -> Button:
	var b := Button.new()
	b.name = "FreePickActor_%d" % aid
	b.custom_minimum_size = Vector2(272, 68)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.clip_contents = true
	b.set_meta("actor_id", aid)
	var at := _picked.find(aid)
	var tier := XTianqiSkills.tier_of(aid, true)
	var tc := _tier_color(tier)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.20, 0.13, 0.96) if at >= 0 else Color(0.14, 0.14, 0.18, 0.92)
	sb.border_color = XUiSkin.GOLD if at >= 0 else Color(tc, 0.62 if XTianqiActorQuality.on(null, true) else 0.45)
	sb.set_border_width_all(2 if at >= 0 else 1)
	sb.set_corner_radius_all(8)
	var sb_hover := sb.duplicate() as StyleBoxFlat
	sb_hover.border_color = XUiSkin.GOLD_LIGHT
	sb_hover.set_border_width_all(2)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_hover)
	b.add_theme_stylebox_override("focus", sb_hover)
	b.add_theme_stylebox_override("pressed", sb_hover)

	var face := XTianqiStartPage._face(aid)
	if face != null:
		_put(b, XTianqiStartPage._tex(face, Vector2(48, 48)), Vector2(10, 10), Vector2(48, 48))
	var rec := XTianqiFukong.actor_rec_for(aid, true, XDB.rec("Actors", aid))
	var nm := XTextFix.actor_name_in(aid, true, str(rec.get("name", "")))
	var nl := _lbl(nm, "body", XUiSkin.fs(17), XUiSkin.TEXT)
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_put(b, nl, Vector2(66, 10), Vector2(194, 24))
	var sub := "%s · #%d" % [tier, aid]
	if at >= 0:
		var slot_tag := "1 号位" if at == 0 else ("助力位" if at == XTianqi.HELPER_SLOT else "%d 号位" % (at + 1))
		sub += "  [已选 %s]" % slot_tag
	_put(b, _lbl(sub, "body", XUiSkin.fs(13), XUiSkin.GOLD_LIGHT if at >= 0 else tc), Vector2(66, 38), Vector2(198, 22))
	b.pressed.connect(func(): _pick_actor(aid))
	return b


func _pick_actor(aid: int) -> void:
	if not XTianqi.local_free_pick():
		cancel()
		return
	var at := _picked.find(aid)
	if at >= 0:
		if at != _active_slot:
			var prev := int(_picked[_active_slot])
			_picked[_active_slot] = aid
			_picked[at] = prev
	else:
		_picked[_active_slot] = aid
		_active_slot = (_active_slot + 1) % XTianqi.LINEUP_SIZE
	_refresh_slots()
	_refresh_grid()
	_refresh_status()


func _roll_random() -> void:
	if not XTianqi.local_free_pick():
		cancel()
		return
	var rng := RandomNumberGenerator.new()  # 随机守卫：开局前本机开发自选界面临时随机，尚未建档
	rng.randomize()  # 随机守卫：开局前本机开发自选界面临时随机，尚未建档
	_picked = XTianqi.roll_lineup(_key, rng)
	_active_slot = 0
	_refresh_slots()
	_refresh_grid()
	_refresh_status()


func _refresh_status() -> void:
	if _status_lbl == null or _apply_btn == null:
		return
	var d := XTianqi.difficulty(_key)
	var ok := XTianqi.lineup_ok(_key, _picked)
	var n_super := _picked.filter(func(id): return int(id) > 0 and XTianqiSkills.tier_of(int(id), true) == XTier.SUPER).size()
	var n_strong := _picked.filter(func(id): return int(id) > 0 and XTianqiSkills.tier_of(int(id), true) == XTier.STRONG).size()
	var n_weak := _picked.filter(func(id): return int(id) > 0 and XTianqiSkills.tier_of(int(id), true) == XTier.WEAK).size()
	var cap := int(d.get("super_cap", 0))
	_apply_btn.disabled = not ok
	_wire_focus()
	if ok:
		_status_lbl.add_theme_color_override("font_color", XUiSkin.UP)
		if cap <= 0:
			_status_lbl.text = "阵容合规（%s）：强者 %d · 弱者 %d。点击「应用阵容」生效。" % [str(d.get("name", "")), n_strong, n_weak]
		else:
			_status_lbl.text = "阵容合规（%s）：超强者 %d / %d · 强者 %d · 弱者 %d。点击「应用阵容」生效。" % [
				str(d.get("name", "")), n_super, XTianqi.lineup_super_max(_key), n_strong, n_weak]
		return
	_status_lbl.add_theme_color_override("font_color", XUiSkin.DOWN)
	var front := _picked.slice(0, XTianqi.FIGHTERS).filter(func(id): return int(id) > 0 and XTianqiSkills.is_super(int(id), true)).size()
	var helper_super := int(_picked[XTianqi.HELPER_SLOT]) > 0 and XTianqiSkills.is_super(int(_picked[XTianqi.HELPER_SLOT]), true)
	if cap <= 0 and n_super > 0:
		_status_lbl.text = "%s不可选超强者（当前 %d 名），请更换角色。" % [str(d.get("name", "")), n_super]
	elif front > cap:
		_status_lbl.text = "%s上场前 4 位最多 %d 名超强者（当前 %d 名），请调整阵容。" % [str(d.get("name", "")), cap, front]
	elif helper_super and not XTianqi.helper_super_key(_key):
		_status_lbl.text = "%s助力位不可放超强者，请换到前 4 位或更换非超强者。" % str(d.get("name", ""))
	else:
		_status_lbl.text = "请按当前难度规则选满 5 名不重复角色后再应用。"


func _detach_focus_fence() -> void:
	_closing = true
	var vp := get_viewport()
	if vp != null and vp.gui_focus_changed.is_connected(_on_focus_changed):
		vp.gui_focus_changed.disconnect(_on_focus_changed)


func _apply() -> void:
	if not XTianqi.local_free_pick():
		cancel()
		return
	if not XTianqi.lineup_ok(_key, _picked):
		_refresh_status()
		return
	_detach_focus_fence()
	var res := _picked.duplicate()
	var fn := _on_apply
	queue_free()
	if fn.is_valid():
		fn.call(res)


func cancel() -> void:
	_detach_focus_fence()
	var fn := _on_cancel
	queue_free()
	if fn.is_valid():
		fn.call()


static func _tier_color(tier: String) -> Color:
	var fallback := XUiSkin.GOLD if tier == XTier.SUPER else (XUiSkin.MP if tier == XTier.STRONG else XUiSkin.TEXT_2)
	return XTianqiActorQuality.skin_color_for_tier(tier, fallback, true)


static func _lbl(text: String, kind := "body", fs := 16, color := XUiSkin.TEXT) -> Label:
	return XTianqiStartPage._label(text, kind, fs, color)


static func _put(parent: Control, c: Control, pos: Vector2, sz: Vector2) -> Control:
	c.position = pos
	c.size = sz
	parent.add_child(c)
	return c
