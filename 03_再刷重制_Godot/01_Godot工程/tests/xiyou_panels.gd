extends Node
const Z := preload("res://tests/lib/zh_fwd.gd")
## 状态/装备/胜利页面验收；全部用内存新游戏，不触及任何保存。
var results := []
var out_dir := ""
func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out_dir = arg.substr(6)
	_run.call_deferred()
func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name":name,"passed":ok,"detail":detail})
func _frames(n := 5) -> void:
	for i in range(n): await get_tree().process_frame
func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	_check("screenshot_" + name, get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png")) == OK)
func _all_text(node: Node) -> String:
	var text := str(node.text) + "\n" if node is Label or node is Button else ""
	for c in node.get_children(): text += _all_text(c)
	return text
func _run() -> void:
	# 这里核的是 v0.28 版面（原版参照 75～78 等），装备页／物品页右侧详情（v0.62.12）关掉，新版面见 xiyou_gear_detail
	XEquipScene.DETAIL_V041 = false
	XItemScene.DETAIL_V043 = false
	XEnemy.force_roll = 100
	_check("current_xiyou_font_loaded", GameFont.current() is FontFile and GameFont.current().has_char("游".unicode_at(0)))
	var entry_font := preload("res://core/menu_ui.gd").make_theme().default_font
	var xiyou_font := XUI.theme().default_font
	_check("font_same_metrics_with_entry", entry_font == GameFont.current() and xiyou_font == GameFont.xiyou()
		and xiyou_font.get_string_size("再刷西游 123") == entry_font.get_string_size("再刷西游 123")
		and xiyou_font.has_char("⁶".unicode_at(0)))
	var s := XState.new_game(3,1,[8,9,10])
	var a := s.actor(1)
	s.gain_gear("weapon",2,2)
	var item: Dictionary = s.gear.back()
	item.params[2] += 17
	item.traits.append({"code":21,"dataId":2,"value":1.25})
	var before := JSON.stringify(s.to_dict())
	var preview := XEquipment.preview(a,0,item)
	_check("preview_keeps_state", JSON.stringify(s.to_dict()) == before)
	_check("preview_changes_clone", preview != a and preview.equips[0] == item)
	var total := s.gear.size() + a.equip_list().size()
	_check("equip_valid", XEquipment.change(s,a,0,item))
	_check("trade_conserves_gear", s.gear.size() + a.equip_list().size() == total)
	_check("compare_matches_equipped", range(8).all(func(i):return a.param(i)==preview.param(i)))
	_check("unequip_valid", XEquipment.change(s,a,0,null))
	_check("unequip_conserves_gear", s.gear.size() + a.equip_list().size() == total)
	var invalid := XActor.make_equip("weapon",2); invalid.meta.req_level = 99999; s.gear.append(invalid)
	before = JSON.stringify(s.to_dict())
	_check("level_rejected", not XEquipment.change(s,a,0,invalid) and JSON.stringify(s.to_dict()) == before)
	_check("slot_rejected", not XEquipment.change(s,a,1,item))
	XEquipment.optimize(s,a)
	_check("optimize_conserves_gear", s.gear.size() + a.equip_list().size() == total + 1)
	var status := XStatusPage.new()
	add_child(status)
	await _frames()
	_check("status_params", status.all_text().contains("命中率") and status.all_text().contains("物理攻击"))
	await _shot("01_状态")
	status.page = 1; status.rebuild(); await _frames()
	_check("status_resistances", status.all_text().contains("承伤") and status.all_text().contains("伤害加成"))
	await _shot("02_加成与抗性")
	status.page = 2; status.rebuild(); await _frames()
	_check("status_mastery", status.all_text().contains("角色可使用"))
	await _shot("03_掌握")
	status.switch_actor(1)
	_check("actor_switch", status.actor().actor_id == 8)
	status.queue_free(); await _frames()
	var equip := XEquipScene.new()
	add_child(equip); await _frames()
	_check("all_slots", equip.actor().equip_slots().size() == XDB.system().equipTypes.size() - 1 and equip.list_win.down_arrow)
	await _shot("04_装备槽")
	equip._ok(); equip._ok(); await _frames()
	equip.shift_lower(); await _frames()
	_check("candidate_compare", equip._mode == "item" and equip._compare and equip._temp_actor() != null and equip.candidates().back().rec.is_empty())
	await _shot("05_装备对比")
	equip.shift_lower(); await _frames()
	_check("candidate_info", not equip._compare and equip._shown_item() == equip.candidates()[0].rec)
	await _shot("06_装备详情")
	equip.queue_free(); await _frames()
	var snapshot := {}
	for member in s.battle_members(): snapshot[member] = {"level":member.level,"exp":member.exp_total}
	var drops := [{"kind":1,"id":1},{"kind":1,"id":1},{"kind":2,"id":1}]
	var grouped := XVictoryScreen.grouped_drops(drops)
	_check("drop_groups", grouped.size() == 2 and int(grouped[0].count) == 2)
	a.gain_exp(a.exp_for_level(3))
	var victory := XVictoryScreen.new()
	victory.setup({"exp":100,"gold":40,"drops":drops},snapshot,s.battle_members(),false)
	add_child(victory); await _frames()
	before = JSON.stringify(s.to_dict())
	victory._update_exp(1)
	_check("victory_no_double_grant", JSON.stringify(s.to_dict()) == before)
	_check("victory_level_up", victory.rows[0].notified and victory.rows[0].display_level == 3)
	victory._elapsed=3.1; victory._process(0.1)
	await _frames(40); await _shot("07_胜利结算")
	victory.queue_free(); await _frames()
	var menu := XMenu.new(); add_child(menu); await _frames()
	menu._show_status(); await _frames()
	var pages := menu.get_children().filter(func(n): return n is XStatusPage)
	var focused := get_viewport().gui_get_focus_owner()
	# 状态页是 MV 窗口画法（与装备页相同），按键走 _unhandled_input：页外不能有控件占着焦点
	_check("detail_keyboard_focus", pages.size() == 1 and (focused == null or pages[0].is_ancestor_of(focused)))
	if pages.size() == 1: pages[0].closed.emit()
	await _frames()
	_check("detail_returns_to_menu", menu.get_children().all(func(n): return not n is XStatusPage))
	# 一键存档：还没有存档格（新游戏后未存过）时打开选格存档页，不直接存
	XSave.current_slot = 0
	# 正式 v0.24 没有快存菜单项；单独验证保留的后端选格规则。
	menu._quick_save(); await _frames()
	_check("quick_save_asks_slot", menu.get_children().any(func(n): return n is XSaveScene))
	for n in menu.get_children():
		if n is XSaveScene: n.closed.emit()
	await _frames()
	# 主菜单灰显（冻结 v0.28 主菜单运行时／空队运行时）：有队员时已重制的指令全可用；空队时物品／技能／装备／状态／真气／整队灰显，存档／设置等不变
	var cmd_ok := func() -> Array: return range(menu.COMMANDS.size()).map(func(i): return menu.command_enabled(i))
	var full: Array = cmd_ok.call()
	var wanted := menu.COMMANDS.map(func(c): return c[2])
	_check("menu_enabled_with_party", full == wanted, full)
	# 有队员时正式版 18 项全可用；Godot 只灰显还没接入系统的 1 项（八戒_46 2026-10-22 按 dev.126 复核；人物图鉴八戒_52、怪物图鉴八戒_54、制作八戒_55、宠物八戒_56、种族祝福、异化工坊八戒_59 接入；接入时改这里）
	var unmade := []
	for i in menu.COMMANDS.size():
		if not full[i]: unmade.append(menu.COMMANDS[i][0])
	_check("menu_gray_unmade_only", unmade == ["反馈"], unmade)
	var saved_party: Array = s.party.duplicate()
	s.party.clear()
	var empty: Array = cmd_ok.call()
	var gray := []
	for i in menu.COMMANDS.size():
		if full[i] and not empty[i]: gray.append(menu.COMMANDS[i][0])
	_check("menu_gray_without_members", gray == ["物品", "技能", "装备", "状态", "真气", "整队"], gray)
	menu._cmd_index = 0; menu._ok(); await _frames()
	_check("menu_gray_item_not_opened", menu._mode == "command" and menu.get_children().all(func(n): return not n is XItemScene))
	s.party.assign([saved_party[0]])
	var solo: Array = cmd_ok.call()
	gray = []
	for i in menu.COMMANDS.size():
		if full[i] and not solo[i]: gray.append(menu.COMMANDS[i][0])
	_check("menu_formation_gray_single_member", gray == ["整队"], gray)
	s.party.assign(saved_party)
	menu.queue_free(); await _frames()
	# 非自动场景截图：轮到角色时停在指令窗，验证顺序条实际接入。
	var battle := XBattleScene.new()
	battle.setup(2,true,false,XDB.map(5)); add_child(battle)
	await get_tree().create_timer(1.4).timeout
	_check("otb_visible", battle.otb != null and not battle.logic.next_order.is_empty())
	await _shot("08_OTB战斗")
	battle.queue_free(); await _frames()
	# 从真实战斗胜利路径验收镜头、结算和关闭；不进入任何存档。
	battle = XBattleScene.new()
	battle.setup(2,true,false,XDB.map(5))
	for enemy in battle.logic.enemies: enemy.hp = 0
	var done := []
	battle.finished.connect(func(result): done.append(result))
	add_child(battle)
	await get_tree().create_timer(2.0).timeout
	var screens := battle.ui.get_children().filter(func(n): return n is XVictoryScreen)
	_check("battle_victory_screen", screens.size() == 1)
	# 胜利镜头照 YEP 战斗镜头 300 帧线性放大到 2 倍、镜头点 (700,460)；此时仍在放大途中
	_check("victory_zoom", battle.field.scale.x > 1.0 and battle.field.scale.x < 2.0 and battle._camera.get("to") == Vector2(700, 460), battle.field.scale.x)
	if screens.size() == 1:
		var screen: XVictoryScreen = screens[0]
		var cmd_enter := InputEventKey.new(); cmd_enter.keycode = KEY_ENTER; cmd_enter.meta_pressed = WindowFit.fullscreen_uses_meta; cmd_enter.alt_pressed = not WindowFit.fullscreen_uses_meta; cmd_enter.pressed = true
		var closing_before: bool = screen._ready_to_close
		screen._input(cmd_enter)
		_check("victory_ignores_fullscreen_key", screen._ready_to_close == closing_before and done.is_empty())
		var event := InputEventAction.new(); event.action = "ui_cancel"; event.pressed = true
		screen._input(event)
		await _frames(40); await _shot("09_战斗胜利镜头")
		screen._input(event)
		await _frames()
		_check("victory_can_exit", done == [0])
	battle.queue_free(); await _frames()
	if DisplayServer.get_name() != "headless":
		WindowFit.apply(get_window())
		await _frames(8)
		var usable := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
		_check("native_window_fit", get_window().size == WindowFit.rectangle(usable).size)
		var large := XStatusPage.new(); add_child(large)
		await _frames(); await _shot("10_Mac自适应窗口")
		large.queue_free(); await _frames()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed: print("FAIL ",r.name," ",JSON.stringify(r.detail))
	print("TEST_RESULT="+JSON.stringify({"passed":passed,"total":results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
