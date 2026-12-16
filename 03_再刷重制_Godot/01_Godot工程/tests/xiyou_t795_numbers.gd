extends Node
## Godot 小样：普通运行验证格式、同屏口径和 options.json；真窗口带 -- --out=<目录> 拍游戏场景。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const GOLD := 1230000000000

var total := 0
var passed := 0
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", detail)


func _run() -> void:
	TestEnv.isolate("xiyou_t795_numbers")
	var state := XState.new_game(3, 1, [8, 9])
	XState.current = state
	state.gold = GOLD
	state.set_variable(XState.ECO_SCORE_VAR, GOLD)
	state.set_variable(20, GOLD)
	var a := state.actor(1)
	XParamPlus.add(state, a.actor_id, 0, GOLD)
	XParamPlus.add(state, a.actor_id, 1, 1.23e16)
	XParamPlus.add(state, a.actor_id, 2, 1.23e20)
	a.recover_all()
	check("default_scientific", XConfig.flag(XXiyouNumber.KEY))
	var cases := [[999999.0, ""], [-999999.0, ""], [999999.99, ""], [1e6, "1.00×10⁶"],
		[-1e6, "-1.00×10⁶"], [1005000.0, "1.01×10⁶"], [9994999.0, "9.99×10⁶"],
		[9995000.0, "1.00×10⁷"], [9999000.0, "1.00×10⁷"], [1e9, "1.00×10⁹"],
		[1.23e12, "1.23×10¹²"], [-1.23e16, "-1.23×10¹⁶"], [1.23e20, "1.23×10²⁰"],
		[1.234e45, "1.23×10⁴⁵"], [1.234e78, "1.23×10⁷⁸"], [1.7976931348623157e308, "1.80×10³⁰⁸"]]
	for row in cases:
		var got := XXiyouNumber.large(row[0])
		check("number_%s" % row[0], got == row[1], got)
	check("non_finite", XXiyouNumber.integer(INF) == str(INF) and XXiyouNumber.grouped(-INF) == str(-INF)
		and XDamagePopup.format_number(NAN) == str(NAN))
	check("under_threshold_formats", XDamagePopup.format_number(123456) == "12.35万"
		and XXiyouNumber.grouped(999999) == "999,999" and XXiyouNumber.integer(999999) == "999999")
	var popup := XDamagePopup.new()
	popup.setup(-GOLD)
	check("healing_popup", popup.text == "治疗  -1.23×10¹²", popup.text)
	check("damage_popup", XDamagePopup.format_number(GOLD) == "1.23×10¹²")
	check("boss_and_damage_record", XBossHpBar.format_number(GOLD) == "1.23×10¹²"
		and XDamageRecord.format_damage(GOLD) == "1.23×10¹²")
	for ch in "×⁰¹²³⁴⁵⁶⁷⁸⁹⁻":
		check("ui_and_popup_glyph_" + ch, XUI.font().has_char(ch.unicode_at(0)) and popup._font.has_char(ch.unicode_at(0)))
	popup.free()
	var gauge := XStatusPage._param_gauge("HP", GOLD, GOLD * 2.0, 0, 0, 400, "hp", XUI.TEXT)
	check("gauge", gauge.any(func(o): return o[0] == "text" and o[1] == "1.23×10¹²")
		and gauge.any(func(o): return o[0] == "text" and o[1] == "2.46×10¹²"), gauge)
	var gear := XDB.rec("Weapons", 1).duplicate(true)
	gear.params[2] = 1.23e20
	var rows := XHelpCard.desc_params(gear, 1)
	check("gear_card", rows.any(func(o): return str(o[0]).ends_with("1.23×10²⁰")), rows)
	check("equip_compare", XEquipScene.compare_text(0, 1.23e20) == "1.23×10²⁰ (+1.23×10²⁰)")
	check("currency", XMenu.currency_text(_make_canvas(), GOLD, 130.0) == "1.23×10¹²")
	check("points_escape", XMVText.convert_escapes("\\V[206] / \\V[20]") == "1.23×10¹² / 1230000000000")
	check("stack_exempt", XItemRow.right_text({"rec": {}, "count": 1000000}) == "×1,000,000")
	check("chest_currency", MVInterpreter._receipt_line({"key": "gold:0", "name": "精魂", "amount": GOLD}, false) == "精魂 1.23×10¹²")
	check("chest_item_exempt", MVInterpreter._receipt_line({"key": "item:1", "name": "物品", "amount": GOLD}, false) == "物品 ×1230000000000")
	var settings := XOptionsScene.new()
	add_child(settings)
	var option := settings.symbols().find(XXiyouNumber.KEY)
	check("option_visible_and_default", option >= 0 and settings.status_text(option) == "科学计数法")
	if option >= 0:
		settings._select(option)
		settings.ok()
	check("immediate_chinese", XDamagePopup.format_number(GOLD) == "1.23兆" and XXiyouNumber.grouped(GOLD) == "1.23兆"
		and option >= 0 and settings.status_text(option) == "中文单位")
	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _shot("05-切回中文单位")
	check("saved_option", FileAccess.get_file_as_string(XConfig.path()).contains(XXiyouNumber.KEY))
	XConfig._loaded_path = "<unloaded>"
	check("persisted_chinese", not XConfig.flag(XXiyouNumber.KEY))
	if option >= 0:
		settings._side(false)
	check("immediate_scientific", XXiyouNumber.grouped(GOLD) == "1.23×10¹²")
	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _shot("01-大数显示")
	settings.queue_free()
	state.flags["tianqi"] = {"rules": 1}
	settings = XOptionsScene.new()
	settings._build_list()
	check("option_hidden_tianqi", not settings.symbols().has(XXiyouNumber.KEY))
	settings.free()
	for enabled in [true, false]:
		XConfig.set_flag(XXiyouNumber.KEY, enabled)
		check("tianqi_%s" % enabled, XDamagePopup.format_number(GOLD) == "1.23兆"
			and XBossHpBar.format_number(GOLD) == "1.23兆" and XDamageRecord.format_damage(GOLD) == "1.23兆"
			and XXiyouNumber.grouped(GOLD) == "1,230,000,000,000"
			and XMVText.convert_escapes("\\V[206]") == "1230000000000")
	state.flags.erase("tianqi")
	XConfig.set_flag(XXiyouNumber.KEY, true)
	await _check_boss_arc()
	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _shots(state)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _make_canvas() -> XMVCanvas:
	var canvas := XMVCanvas.new()
	add_child(canvas)
	return canvas


func _check_boss_arc() -> void:
	var old_force := XUiSkin.FORCE
	var old_ink := XSkinBossArc.INK_TEXT
	var old_names := XSkin2C.NAMES
	XUiSkin.FORCE = true
	XSkinBossArc.INK_TEXT = false
	XSkin2C.NAMES = false
	var arc := XSkinBossArc.new()
	arc.battler = XEnemy.new().setup(6, 3, 0.0)
	arc.hp_number = GOLD
	arc.layout_alpha = 255
	arc._refresh_number()
	add_child(arc)
	arc.set_physics_process(false)
	arc.queue_redraw()
	for i in 3:
		await get_tree().process_frame
	check("boss_arc_scientific_backing", arc._last_backing_draws == 2, arc._last_backing_draws)
	arc.free()
	XUiSkin.FORCE = old_force
	XSkinBossArc.INK_TEXT = old_ink
	XSkin2C.NAMES = old_names


func _shot(name: String) -> void:
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	check("shot_" + name, get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png")) == OK)


func _shots(state: XState) -> void:
	var page := XStatusPage.new()
	add_child(page)
	await _shot("02-角色属性")
	page.queue_free()
	var shop := XShop.new()
	shop.setup([[1, 1, 1, 1230000]], false)
	add_child(shop)
	shop._ok()
	await _shot("03-商店金币")
	shop.queue_free()
	await get_tree().process_frame
	await _fabao_shot(state)
	await _battle_shot(state)


func _fabao_shot(state: XState) -> void:
	var item := XGear.template("armor", 123)
	item["level"] = 5
	item.params[0] = 1.23e16
	item.params[4] = 1.23e20
	state.register_gear(item)
	state.gear.append(item)
	var page := XItemScene.new()
	add_child(page)
	page._cat = XShop.CATEGORIES.find_custom(func(c): return str(c[1]) == "armor")
	page._ok()
	page._index = maxi(0, page.entries().find_custom(func(e): return e.rec.get("instanceId") == item.instanceId))
	page._refresh()
	await _shot("06-法宝属性")
	page.queue_free()
	await get_tree().process_frame


func _battle_shot(state: XState) -> void:
	state.random_master = XRandomStream.hex64(795)
	XEnemy.force_roll = 100.0
	XMessageBox.auto = true
	var b := XBattleScene.new()
	b.setup(2, true, false, XDB.map(5))
	add_child(b)
	for i in 30:
		await get_tree().process_frame
	var target: XEnemy = b.logic.enemies[0]
	target.enemy_id = 6
	var enemy_view := b.view(target).duplicate()
	enemy_view.hp = 1.23e20
	enemy_view.mhp = 2e20
	b.shown[target] = enemy_view
	b.gauges[target].disp = enemy_view.hp
	b.gauges[target].cur = enemy_view.hp
	b.gauges[target].timer = 60.0
	b.boss_hp.setup(b.logic.enemies)
	b.boss_hp.hp_number = enemy_view.hp
	b.boss_hp._refresh_number()
	b._spawn_popup(target, [1.23e20, false, "", false, false])
	b._spawn_popup(b.logic.actors[0], [-GOLD, false, "", false, false])
	for battler in [target, b.logic.actors[0]]:
		var pop: XDamagePopup = b._popups[battler].back()
		pop._crit = 0
		for i in 8:
			pop._update()
		pop.set_physics_process(false)
		pop.queue_redraw()
	await _shot("04-战斗飘字与血条")
	b.queue_free()
