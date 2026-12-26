extends Node
## T954 背包里的技能书看不到这招有什么用：专项测试。
## 覆盖：
## 1. 12 本书（深渊主动/被动、常规主动/被动、功法）在 1280×720 和 2340×1080（视口 1560×720）选中时不显示选角色栏、
##    显示「使用」按钮、完整显示技能面板口径的技能说明且无裁切；
## 2. 长说明 / detail_sections 走装备卡同款 Y 详情折叠展开（键盘 Y、手柄 Y、触屏点条、展开拦截与取消收回）；
## 3. 选角色时标明「已学会」「已学会 · 已封印」「不能学 · 秘籍格已满」「不能学 · 已有同系」「不能学 · 倒下」等，
##    隐藏无关血条，点不可学角色不扣书不误学；
## 4. 键盘、手柄、触屏三种完整流程（选中→使用→选人→学会→回到列表；取消逐级退回，只扣一本、只学一次；最后一本学完安全回列表）；
## 5. 药水、魔力药水、复活秘药、装备盒、藏宝图 5 种非学习类物品界面与流程前后一致；
## 6. 西游档零改动 + 回退开关 BOOK_DEFER_TARGETS = false。
const TestEnv := preload("res://tests/xiyou_test_env.gd")

const BOOKS_12 := [2461, 2457, 2463, 2492, 15, 16, 17, 104, 105, 106, 2231, 2232]
const ACTIVE_BOOKS := [2461, 2457, 15, 16, 17]

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))
	return ok


func frames(n := 3) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _act(action: String) -> InputEventAction:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	return e


func _key(kc: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = kc
	e.physical_keycode = kc
	e.pressed = true
	return e


func _joy(btn: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = btn
	e.pressed = true
	return e


func _click(p: Vector2, pressed := true) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = p
	return e


func _state(tianqi := true) -> XState:
	var s := XState.new_game(3, 1, [8, 9, 10, 11])
	XState.current = s
	if tianqi:
		s.flags["tianqi"] = {"rules": 1, "difficulty": "jianxian", "line": "plague"}
	for m in s.members():
		m.change_level_mv(40)
		m.recover_all()
	return s


func _cat_index(sym: String) -> int:
	for i in XShop.CATEGORIES.size():
		if str(XShop.CATEGORIES[i][1]) == sym:
			return i
	return 0


func _select_item(page: XItemScene, item_id: int) -> bool:
	var rec := XDB.rec("Items", item_id)
	var sym := "keyItem" if int(rec.get("itypeId", 1)) == 2 else "item"
	page._cat = _cat_index(sym)
	page._mode = "list"
	var entries := page.entries()
	var idx := entries.find_custom(func(e): return int(e.rec.get("id", 0)) == item_id)
	if idx < 0:
		return false
	page._index = idx
	page._refresh()
	return true


func _card_skill_text(d: Dictionary) -> String:
	var parts := []
	for sec in d.get("sections", []):
		if str(sec.get("title", "")) == "":
			continue
		for kv in sec.get("kv_rows", []):
			parts.append("%s:%s" % [str(kv.get("label", "")), str(kv.get("text", ""))])
		for r in sec.get("rows", []):
			parts.append(str(r.get("text", "")))
	return "|".join(parts)


## 1. 12 本书在 1280×720 和 2340×1080（视口 1560×720）完整可见、无裁切
func _test_12_books() -> void:
	var s := _state(true)
	for id in BOOKS_12:
		s.gain_item(id, 1)
	var page := XItemScene.new()
	add_child(page)
	await frames(4)
	var sk := page.skin
	check("t12_skin_ready", sk != null)
	if sk == null:
		page.queue_free()
		return
	for vp in [["1280", Vector2(1280, 720), 0], ["phone_2340", Vector2(1560, 720), 1]]:
		var tag: String = vp[0]
		XUiSkin.touch_override = int(vp[2])
		sk.layout.view_override = vp[1]
		sk.relayout()
		await frames(2)
		var bad := []
		for id in BOOKS_12:
			if not _select_item(page, id):
				bad.append([id, "not_in_entries"])
				continue
			await frames(2)
			var c := sk.card
			var nh := c.natural_height(c.size.x)
			var cb := c.content_bottom()
			var txt := _card_skill_text(XSkinItemPage.card_data(XDB.rec("Items", id), false))
			var has_use := c.buttons.size() == 1 and str(c.buttons[0].get("text", "")) == "使用"
			var has_kv: bool = c.sections.size() >= 2 and not (c.sections[1].get("kv_rows", []) as Array).is_empty()
			var has_cat := (not ACTIVE_BOOKS.has(id)) or (not c.category_tag.is_empty())
			var fits := nh <= c.size.y + 0.5
			var no_raw := not txt.contains("伤害公式：")
			if sk.targets.visible or c.reserve_bottom != 0.0 or not has_use or not c.fold or not has_kv or not has_cat or not fits or not no_raw or txt == "":
				bad.append([id, sk.targets.visible, c.reserve_bottom, has_use, c.fold, has_kv, has_cat, nh, c.size.y, cb, no_raw])
		check("t12_all_visible_" + tag, bad.is_empty(), bad)
	XUiSkin.touch_override = -1
	page.queue_free()
	await frames(2)


## 2. 长说明 / detail_sections：Y 详情展开与滚动（键盘、手柄、触屏）
func _test_fold_and_scroll() -> void:
	var s := _state(true)
	s.gain_item(15, 2)    # 寒冰箭：带 detail_sections（冰冷I）
	s.gain_item(2461, 2)  # 深渊崩裂
	var page := XItemScene.new()
	add_child(page)
	await frames(4)
	var sk := page.skin
	check("fold_select_15", _select_item(page, 15))
	await frames(2)
	var c := sk.card
	check("fold_detail_can_expand", c.fold and c.can_expand() and not c.detail_sections.is_empty(), [c.fold, c.can_expand(), c.detail_sections.size()])
	# 键盘 Y 展开 -> 确定与左右键被拦，不误开菜单也不切行 -> 取消收回
	var idx0 := page._index
	c._input(_key(KEY_Y))
	await frames(2)
	check("fold_key_y_opens", c.expanded)
	page._unhandled_input(_act("ui_right"))
	check("fold_blocks_list_move", page._index == idx0 and page._mode == "list")
	c._input(_act("ui_accept"))
	check("fold_accept_stays_expanded", c.expanded and page._mode == "list")
	c._input(_act("ui_cancel"))
	await frames(2)
	check("fold_cancel_closes_stays_list", not c.expanded and page._mode == "list")
	# 手柄 Y 展开与收回
	c._input(_joy(JOY_BUTTON_Y))
	await frames(2)
	check("fold_joy_y_opens", c.expanded)
	c._input(_joy(JOY_BUTTON_Y))
	await frames(2)
	check("fold_joy_y_closes", not c.expanded)
	# 触屏点击详情条展开、点击展开页收回
	XUiSkin.touch_override = 1
	await frames(2)
	var sr := c.strip_rect()
	c._gui_input(_click(sr.get_center(), true))
	await frames(2)
	check("fold_touch_strip_opens", c.expanded)
	# 构造超长多行技能节测试滚动
	c.set_expanded(false)
	var long_rows := []
	for k in 35:
		long_rows.append({"label": "附加" if k == 0 else "", "text": "超长说明测试行 %d：造成额外效果并持续数回合。" % k, "color": XUiSkin.TEXT})
	c.setup({"title": "长书测试", "fold": true, "sections": [{"title": "「长招」", "kv_rows": long_rows}], "buttons": [{"text": "使用", "primary": true}]})
	await frames(2)
	check("fold_long_overflow", c.can_expand())
	c._input(_key(KEY_Y))
	await frames(3)
	check("fold_long_scrollable", c.expanded and c._max_scroll > 0.0, c._max_scroll)
	c._input(_act("ui_down"))
	check("fold_scroll_moves", c.scroll > 0.0, c.scroll)
	c._input(_act("ui_up"))
	check("fold_scroll_back", is_equal_approx(c.scroll, 0.0), c.scroll)
	c._input(_act("ui_cancel"))
	check("fold_long_closed", not c.expanded)
	XUiSkin.touch_override = -1
	page.queue_free()
	await frames(2)


## 3. 选角色状态标注：已学会、已封印、秘籍格已满、已有同系、倒下、号卷、点击不可学不扣书
func _test_target_labels() -> void:
	var s := _state(true)
	var members := s.members()
	check("lbl_five_members", members.size() >= 5, members.size())
	var m0: XActor = members[0]  # 可学
	var m1: XActor = members[1]  # 已学会
	var m2: XActor = members[2]  # 已学会 · 已封印
	var m3: XActor = members[3]  # 秘籍格已满
	var m4: XActor = members[4]  # 倒下
	# 1) 被动书 2463（冷血追命，skill 6192，占秘籍格）
	m1.learn_skill(6192)
	m2.learn_skill(6192)
	s.gold = 999999
	var seal_res := XTianqiSecrets.seal(s, m2, 6192)
	check("lbl_seal_setup", bool(seal_res.get("ok", false)), seal_res)
	# 把 m3 的秘籍格塞满
	var fill_sids := [6194, 6196, 6198, 6200, 6202, 6206, 6207, 6208, 6209, 6210, 6211]
	var cap3 := XTianqiSecrets.limit(m3, s)
	for sid in fill_sids:
		if XTianqiSecrets.used_slots(m3, s) >= cap3:
			break
		m3.learn_skill(sid)
	check("lbl_m3_full_setup", XTianqiSecrets.used_slots(m3, s) >= cap3, [XTianqiSecrets.used_slots(m3, s), cap3])
	m4.hp = 0
	m4.add_state(1)
	s.gain_item(2463, 2)
	s.gain_item(2461, 2)
	s.gain_item(2231, 2)
	var page := XItemScene.new()
	add_child(page)
	await frames(4)
	var sk := page.skin
	_select_item(page, 2463)
	await frames(2)
	check("lbl_list_no_targets", not sk.targets.visible)
	sk._on_card_button(0)  # 点「使用」展开选角色
	await frames(2)
	check("lbl_actor_targets_open", page._mode == "actor" and sk.targets.visible and sk.targets.selectable and sk.targets.title == "选角色")
	var rows := sk.targets.rows
	check("lbl_all_no_bar", rows.all(func(r): return bool(r.get("no_bar", false))))
	check("lbl_m0_ok", not bool(rows[0].dim) and str(rows[0].right).begins_with("秘籍格 "), rows[0])
	check("lbl_m1_learned", bool(rows[1].dim) and str(rows[1].right) == "已学会", rows[1])
	check("lbl_m2_sealed", bool(rows[2].dim) and str(rows[2].right) == "已学会 · 已封印", rows[2])
	check("lbl_m3_full", bool(rows[3].dim) and str(rows[3].right) == "不能学 · 秘籍格已满", rows[3])
	check("lbl_m4_dead", bool(rows[4].dim) and str(rows[4].right) == "不能学 · 倒下", rows[4])
	# 确认点不可学角色（m1/m3/m4）不扣书、不误学、留在选角色
	for bad_i in [1, 2, 3, 4]:
		page._actor = bad_i
		page._refresh()
		page._unhandled_input(_act("ui_accept"))
		await frames(1)
	check("lbl_blocked_no_consume", s.item_count(2463) == 2 and not m3.skill_ids.has(6192) and not m4.skill_ids.has(6192) and page._mode == "actor", [s.item_count(2463), page._mode])
	page._unhandled_input(_act("ui_cancel"))
	# 2) 功法同系高阶拦截：m0 学会玄天功·小成(7137)，看玄天功·入门(2231 / 7136)
	m0.learn_skill(7137)
	_select_item(page, 2231)
	sk._on_card_button(0)
	await frames(2)
	check("lbl_gongfa_same_school", bool(sk.targets.rows[0].dim) and str(sk.targets.rows[0].right) == "不能学 · 已有同系", sk.targets.rows[0])
	page._unhandled_input(_act("ui_cancel"))
	# 3) 主动书 2461（不占秘籍格）：m3 即使秘籍格满了也能学主动书；m1 已学会则标已学会
	m1.learn_skill(6190)
	_select_item(page, 2461)
	sk._on_card_button(0)
	await frames(2)
	check("lbl_active_m0_clean", not bool(sk.targets.rows[0].dim) and str(sk.targets.rows[0].right) == "", sk.targets.rows[0])
	check("lbl_active_m1_learned", bool(sk.targets.rows[1].dim) and str(sk.targets.rows[1].right) == "已学会", sk.targets.rows[1])
	check("lbl_active_m3_can_learn_even_full", not bool(sk.targets.rows[3].dim) and str(sk.targets.rows[3].right) == "", sk.targets.rows[3])
	check("lbl_active_m4_dead", bool(sk.targets.rows[4].dim) and str(sk.targets.rows[4].right) == "不能学 · 倒下", sk.targets.rows[4])
	page._unhandled_input(_act("ui_cancel"))
	# 4) 号卷保持既有「已学 X / Y」「已学会」
	var tid := int(XTianqiTrumpet.scroll(1).item)
	var tsk := int(XTianqiTrumpet.scroll(1).skill)
	m1.skill_ids.append(tsk)
	s.gain_item(tid, 1)
	_select_item(page, tid)
	sk._on_card_button(0)
	await frames(2)
	check("lbl_trumpet_ok", str(sk.targets.rows[0].right).begins_with("已学 0 / ") and str(sk.targets.rows[1].right) == "已学会", [sk.targets.rows[0].right, sk.targets.rows[1].right])
	page.queue_free()
	await frames(2)


## 4. 三种操作完整走通：键盘、手柄、触屏（含逐级取消、只扣一本、只学一次、最后一本退回列表）
func _test_three_inputs() -> void:
	var s := _state(true)
	var members := s.members()
	s.gain_item(2461, 2)  # 键盘测
	s.gain_item(2457, 2)  # 手柄测
	s.gain_item(2463, 2)  # 触屏测
	s.gain_item(15, 1)    # 最后一本扣完测
	var page := XItemScene.new()
	add_child(page)
	await frames(4)
	var sk := page.skin

	# --- A. 键盘流程 ---
	_select_item(page, 2461)
	await frames(2)
	check("kbd_list_ready", page._mode == "list" and not sk.targets.visible)
	page._unhandled_input(_act("ui_accept"))
	check("kbd_action_open", page._mode == "action" and sk.menu_panel.visible)
	page._unhandled_input(_act("ui_cancel"))
	check("kbd_cancel_action_to_list", page._mode == "list" and not sk.targets.visible and s.item_count(2461) == 2 and not members[0].skill_ids.has(6190))
	page._unhandled_input(_act("ui_accept"))
	page._unhandled_input(_act("ui_accept"))
	check("kbd_actor_open", page._mode == "actor" and sk.targets.visible and sk.targets.selectable)
	page._unhandled_input(_act("ui_cancel"))
	check("kbd_cancel_actor_to_list", page._mode == "list" and not sk.targets.visible and s.item_count(2461) == 2 and not members[0].skill_ids.has(6190))
	page._unhandled_input(_act("ui_accept"))
	page._unhandled_input(_act("ui_accept"))
	page._unhandled_input(_act("ui_down"))
	check("kbd_actor_moved", page._actor == 1 and sk.targets.index == 1)
	page._unhandled_input(_act("ui_accept"))
	await frames(2)
	check("kbd_learned_once_back_to_list",
		s.item_count(2461) == 1
		and members[1].skill_ids.has(6190)
		and members[1].skill_ids.count(6190) == 1
		and not members[0].skill_ids.has(6190)
		and page._mode == "list" and sk.focus == "list" and not sk.targets.visible,
		[s.item_count(2461), members[1].skill_ids.has(6190), page._mode, sk.focus, sk.targets.visible])

	# --- B. 手柄流程（按钮事件 + 逐级取消）---
	_select_item(page, 2457)
	await frames(2)
	page._unhandled_input(_act("ui_accept"))
	page._unhandled_input(_act("ui_accept"))
	check("pad_actor_open", page._mode == "actor" and sk.targets.visible)
	page._unhandled_input(_act("ui_cancel"))
	check("pad_cancel_no_learn", page._mode == "list" and not sk.targets.visible and s.item_count(2457) == 2 and not members[2].skill_ids.has(6186))
	page._unhandled_input(_act("ui_accept"))
	page._unhandled_input(_act("ui_accept"))
	page._unhandled_input(_act("ui_down"))
	page._unhandled_input(_act("ui_down"))
	check("pad_actor_moved_2", page._actor == 2)
	page._unhandled_input(_act("ui_accept"))
	await frames(2)
	check("pad_learned_once_back_to_list",
		s.item_count(2457) == 1
		and members[2].skill_ids.has(6186)
		and members[2].skill_ids.count(6186) == 1
		and page._mode == "list" and sk.focus == "list" and not sk.targets.visible,
		[s.item_count(2457), members[2].skill_ids.has(6186), page._mode, sk.targets.visible])

	# --- C. 触屏流程（点列表→点「使用」钮→取消退回→再点「使用」→先选中再点确认）---
	XUiSkin.touch_override = 1
	await frames(2)
	var idx2463 := page.entries().find_custom(func(e): return int(e.rec.get("id", 0)) == 2463)
	check("touch_found_2463", idx2463 >= 0)
	var cell := sk.list.cell_rect(idx2463)
	sk.list._gui_input(_click(cell.get_center(), true))
	sk.list._gui_input(_click(cell.get_center(), false))
	await frames(2)
	check("touch_selected_list", page._mode == "list" and page._index == idx2463 and not sk.targets.visible)
	# 点「使用」按钮
	var btn_pt := sk.card.button_rect(0).get_center()
	sk.card._gui_input(_click(btn_pt, true))
	sk.card._gui_input(_click(btn_pt, false))
	await frames(2)
	check("touch_use_opens_targets", page._mode == "actor" and sk.targets.visible and sk.targets.selectable)
	# 触屏返回取消（模拟 ‹ 返回钮发送 ui_cancel）
	page._unhandled_input(_act("ui_cancel"))
	await frames(2)
	check("touch_cancel_no_learn", page._mode == "list" and not sk.targets.visible and s.item_count(2463) == 2 and not members[1].skill_ids.has(6192))
	# 再点「使用」按钮
	sk.card._gui_input(_click(btn_pt, true))
	sk.card._gui_input(_click(btn_pt, false))
	await frames(2)
	# 第一次点第 1 人（非当前索引 0）：只选中、不学
	var row1_pt := sk.targets.row_rect(1).get_center()
	sk.targets._gui_input(_click(row1_pt, true))
	await frames(2)
	check("touch_first_tap_only_selects", page._mode == "actor" and page._actor == 1 and s.item_count(2463) == 2 and not members[1].skill_ids.has(6192))
	# 第二次点第 1 人（已选中）：学会并回列表
	sk.targets._gui_input(_click(row1_pt, true))
	await frames(2)
	check("touch_second_tap_learns_once_back_to_list",
		s.item_count(2463) == 1
		and members[1].skill_ids.has(6192)
		and members[1].skill_ids.count(6192) == 1
		and page._mode == "list" and sk.focus == "list" and not sk.targets.visible,
		[s.item_count(2463), members[1].skill_ids.has(6192), page._mode, sk.targets.visible])

	# --- D. 最后一本学完扣至 0：自动回列表、光标夹紧、不卡在隐形选人态 ---
	_select_item(page, 15)
	sk._on_card_button(0)
	await frames(2)
	page._unhandled_input(_act("ui_accept"))
	await frames(2)
	check("last_book_consumed_clean_list",
		s.item_count(15) == 0
		and members[0].skill_ids.has(125)
		and page._mode == "list" and sk.focus == "list"
		and page._index >= 0 and page._index < maxi(page.entries().size(), 1),
		[s.item_count(15), members[0].skill_ids.has(125), page._mode, page._index, page.entries().size()])
	XUiSkin.touch_override = -1
	page.queue_free()
	await frames(2)


## 5. 5 种非学习类物品界面与操作前后一致（HP 药水、MP 药水、复活秘药、装备盒、藏宝图）
func _test_other_5_items() -> void:
	var s := _state(true)
	var m0: XActor = s.members()[0]
	var m1: XActor = s.members()[1]
	var m2: XActor = s.members()[2]
	m1.hp = maxf(m1.mhp - 200.0, 1.0)
	m1.mp = maxf(m1.mmp - 100.0, 0.0)
	m2.hp = 0
	m2.add_state(1)
	s.gain_item(26, 3)    # 1. 治疗药水(中)
	s.gain_item(27, 3)    # 2. 魔力药水(中)
	s.gain_item(183, 2)   # 3. 复活秘药
	s.gain_item(732, 2)   # 4. 装备盒:泰瑞雨的力量
	s.gain_item(212, 2)   # 5. 特级藏宝图
	var page := XItemScene.new()
	add_child(page)
	await frames(4)
	var sk := page.skin

	# 1) 治疗药水：常驻选目标栏、保留血条与 +n/满、用后留在选人态
	_select_item(page, 26)
	await frames(2)
	check("other_hp_potion_targets_always_on",
		sk.targets.visible and not sk.targets.selectable and sk.targets.title == "选目标"
		and not bool(sk.targets.rows[0].get("no_bar", false))
		and str(sk.targets.rows[0].right) == "满"
		and str(sk.targets.rows[1].right).begins_with("+"),
		[sk.targets.visible, sk.targets.title, sk.targets.rows[0].right, sk.targets.rows[1].right])
	var hp_before := m1.hp
	sk._on_card_button(0)
	page._unhandled_input(_act("ui_down"))
	page._unhandled_input(_act("ui_accept"))
	await frames(2)
	check("other_hp_potion_stays_actor", page._mode == "actor" and m1.hp > hp_before and s.item_count(26) == 2, [page._mode, m1.hp, hp_before, s.item_count(26)])
	page._unhandled_input(_act("ui_cancel"))

	# 2) 魔力药水：常驻选目标栏、显示 MP 条
	_select_item(page, 27)
	await frames(2)
	check("other_mp_potion_targets_mp",
		sk.targets.visible and not bool(sk.targets.rows[1].get("no_bar", false))
		and str(sk.targets.rows[1].kind) == "mp"
		and str(sk.targets.rows[1].right).begins_with("+"),
		sk.targets.rows[1])

	# 3) 复活秘药：常驻选目标栏、活人置灰、倒下高亮
	_select_item(page, 183)
	await frames(2)
	check("other_revive_targets",
		sk.targets.visible and not bool(sk.targets.rows[0].get("no_bar", false))
		and bool(sk.targets.rows[0].dim) and not bool(sk.targets.rows[2].dim),
		[sk.targets.rows[0].dim, sk.targets.rows[2].dim])

	# 4) 装备盒：非学习类，界面照旧常驻选目标栏、不走 fold、点使用直用（不进 actor）
	_select_item(page, 732)
	await frames(2)
	check("other_gear_box_unchanged",
		sk.targets.visible and not sk.card.fold and not bool(sk.targets.rows[0].get("no_bar", false))
		and sk.card.buttons.size() == 1 and str(sk.card.buttons[0].text) == "使用",
		[sk.targets.visible, sk.card.fold, sk.card.buttons])

	# 5) 藏宝图：非学习类，界面照旧、点使用开藏宝图数量窗
	_select_item(page, 212)
	await frames(2)
	check("other_treasure_card_unchanged", sk.targets.visible and not sk.card.fold)
	sk._on_card_button(0)
	await frames(2)
	check("other_treasure_opens_qty", not page._treasure.is_empty() and page.treasure_win.visible)
	page._unhandled_input(_act("ui_cancel"))
	await frames(2)
	page.queue_free()
	await frames(2)


## 6. 西游档零改动 + 回退开关 BOOK_DEFER_TARGETS = false
func _test_xiyou_and_rollback() -> void:
	# 西游档：不建新皮肤，且技能书走原版流程
	var x := _state(false)
	x.gain_item(15, 2)
	var old := XItemScene.new()
	add_child(old)
	await frames(3)
	check("xiyou_no_skin", old.skin == null and old.cat_win.visible and old.list_win.visible)
	old.queue_free()
	await frames(2)

	# 启封关掉回退开关：回到旧行为（选中即显示选角色栏且无 no_bar）
	var s := _state(true)
	s.gain_item(2461, 1)
	XSkinItemPage.BOOK_DEFER_TARGETS = false
	var page := XItemScene.new()
	add_child(page)
	await frames(4)
	_select_item(page, 2461)
	await frames(2)
	check("rollback_restores_old", page.skin.targets.visible and not page.skin.card.fold and not bool(page.skin.targets.rows[0].get("no_bar", false)))
	XSkinItemPage.BOOK_DEFER_TARGETS = true
	page.queue_free()
	await frames(2)


func _run() -> void:
	TestEnv.isolate("xiyou_t954_skill_book_bag")
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	await _test_12_books()
	await _test_fold_and_scroll()
	await _test_target_labels()
	await _test_three_inputs()
	await _test_other_5_items()
	await _test_xiyou_and_rollback()
	XUiSkin.motion_override = -1
	XUiSkin.touch_override = -1
	XState.current = null
	for pl in XSound._players:
		if is_instance_valid(pl):
			pl.stop()
			pl.stream = null
	await frames(3)
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
