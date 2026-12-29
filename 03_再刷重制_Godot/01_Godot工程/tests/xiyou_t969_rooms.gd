extends Node
## T969（D554／D560）启封关联房间整理、水栽培实跑（无极西瓜刀）与黑作坊投料加工专项。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"
const WaitBudget := preload("res://tests/wait_budget.gd")
const TIMEOUT_MS := 120000

var results: Array = []


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))
	return ok


func _scene() -> Node:
	return get_tree().current_scene


func _wait_map(map_id: int) -> bool:
	var t0 := WaitBudget.new(TIMEOUT_MS)
	while t0.waiting():
		var s = _scene()
		if s is XMapScene and s.map_id == map_id and s.player != null and not s.busy:
			return true
		await get_tree().process_frame
	return false


func _event(map: XMapScene, id: int) -> MVEvent:
	for e in map.events:
		if e.event_id == id:
			return e
	return null


func _run_ev(map: XMapScene, id: int, answers: Array) -> Dictionary:
	var e := _event(map, id)
	if not _check("m%d_ev%d_exists" % [map.map_id, id], e != null):
		return {"done": false, "said": []}
	XMessageBox.auto_answers = answers.duplicate()
	XMessageBox.transcript.clear()
	XShop.auto_log.clear()
	var st := {"done": false}
	(func():
		await map.run_event(e)
		st.done = true).call()
	var t0 := WaitBudget.new(TIMEOUT_MS)
	while not st.done and t0.waiting():
		await get_tree().process_frame
	return {"done": st.done, "said": XMessageBox.transcript.duplicate(), "shops": XShop.auto_log.duplicate(true)}


func _use_item_ce(map: XMapScene, s: XState, item_id: int) -> void:
	var rec: Dictionary = XDB.rec("Items", item_id)
	if s.item_count(item_id) <= 0:
		return
	if bool(rec.get("consumable", true)):
		s.gain_item(item_id, -1)
	for eff in rec.get("effects", []):
		if int(eff.get("code", 0)) == 44:
			var ce: Dictionary = XDB.rec("CommonEvents", int(eff.get("dataId", 0)))
			var interp := MVInterpreter.new(map, map.map_id, 0, ce.get("list", []))
			await interp.run()


func _run() -> void:
	var kit = Kit.new("xiyou_t969_rooms")
	for mark in ["rift1", "rift2", "rift3", "rift4"]:
		XConfig.whisper_mark(mark)
	XMessageBox.auto = true
	XShop.auto_close = true
	XGuide.MILESTONE_ENABLED = false
	await _test_hydroponics_watermelon_blade(kit)
	XShop.auto_close = false
	XMessageBox.auto_answers = []
	var cur = _scene()
	if cur != null and cur != self:
		cur.queue_free()
	for _f in 30:
		await get_tree().process_frame
	var passed := results.filter(func(r): return r.passed).size()
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 大项五：水栽培保留（含大麻叶／精神叶／成瘾品配方）、撤青霞、清状态挪给卖种子的小姑娘、实跑买种子→种→收→买配方→打出无极西瓜刀
func _test_hydroponics_watermelon_blade(kit) -> void:
	var s := Kit.new_game("jiusi")
	s.set_variable(20, 16)
	s.set_variable(206, 20000)
	s.gain_gold(100000)
	s.map_id = 4
	s.x = 25
	s.y = 16
	get_tree().change_scene_to_file(MAP_SCENE)
	if not _check("g_enter_hall", await _wait_map(4)):
		return
	var map: XMapScene = _scene()
	# 1. 从大厅东门进水栽培 Map187
	await _run_ev(map, 37, [])
	if not _check("g_enter_187", await _wait_map(187) and _scene().player.grid == Vector2i(1, 9)):
		return
	map = _scene()
	# 青霞 EV002 在启封隐藏，卖种子的小姑娘 EV006 可见
	var ev2 := _event(map, 2)
	var ev6 := _event(map, 6)
	_check("g_qingxia_hidden", ev2 != null and ev2.page.is_empty())
	_check("g_seed_girl_visible", ev6 != null and not ev6.page.is_empty())

	# 2. 经卖种子的小姑娘（先选 0「种子、配方与种收」）查三间商店：资格 903、种子 899/901/935、配方 1797~1800 全保留
	var r_qual := await _run_ev(map, 6, [0, 0])
	var qual_goods: Array = r_qual.shops.back().goods if not r_qual.shops.is_empty() else []
	_check("g_shop_qual_903", qual_goods.any(func(g): return int(g[0]) == 0 and int(g[1]) == 903), qual_goods)
	var r_seed := await _run_ev(map, 6, [0, 1])
	var seed_goods: Array = r_seed.shops.back().goods if not r_seed.shops.is_empty() else []
	var seed_ids := seed_goods.map(func(g): return int(g[1]))
	_check("g_shop_seeds_kept", seed_ids.has(899) and seed_ids.has(901) and seed_ids.has(935), seed_ids)
	var r_rec := await _run_ev(map, 6, [0, 4])
	var rec_goods: Array = r_rec.shops.back().goods if not r_rec.shops.is_empty() else []
	var rec_ids := rec_goods.map(func(g): return int(g[1]))
	_check("g_shop_recipes_kept", [1797, 1798, 1799, 1800].all(func(id): return rec_ids.has(id)), rec_ids)

	# 3. 购买水栽培使用资格 903 并开启菜地；购买西瓜种子 935、配方:果兵 1800
	var rec_903 := XItemMarks.shop_rec(0, 903)
	_check("g_buy_903", XItemMarks.can_buy(s, rec_903, 0))
	XItemMarks.buy(s, rec_903, 0)
	_check("g_has_903", s.item_count(903) == 1)
	await _use_item_ce(map, s, 903)
	map.refresh_events()
	_check("g_plots_opened", s.switch(382) and s.switch(402) and s.switch(522))

	var rec_935 := XItemMarks.shop_rec(0, 935)
	for _i in 30:
		XItemMarks.buy(s, rec_935, 0)
	_check("g_bought_seeds", s.item_count(935) == 30, s.item_count(935))

	# 4. 单块菜地 EV003 种西瓜 → 未熟不收 → 30秒后收获；再测一键种西瓜（CE 797）+ 一键收菜（CE 793）
	var ev3 := _event(map, 3)
	_check("g_ev3_ready", ev3 != null and not ev3.page.is_empty())
	await _run_ev(map, 3, [2])
	map.refresh_events()
	_check("g_ev3_planted", not s.switch(382) and s.switch(385) and s.item_count(935) == 29, [s.switch(382), s.switch(385), s.item_count(935)])
	s.set_variable(321, s.play_seconds + 100.0)
	await _run_ev(map, 3, [])
	_check("g_ev3_not_ripe", s.switch(385) and s.item_count(934) == 0)
	s.play_seconds += 150.0
	await _run_ev(map, 3, [0])
	map.refresh_events()
	_check("g_ev3_harvested", s.switch(382) and not s.switch(385) and s.item_count(934) > 0, [s.item_count(934)])

	# 一键种西瓜（小姑娘→0→3→2）与一键收菜（小姑娘→0→2）
	var melons_before := s.item_count(934)
	await _run_ev(map, 6, [0, 3, 2])
	map.refresh_events()
	_check("g_batch_planted", not s.switch(382) and s.switch(385) and s.switch(405))
	s.play_seconds += 40.0
	await _run_ev(map, 6, [0, 2])
	map.refresh_events()
	_check("g_batch_harvested", s.switch(382) and s.switch(402) and s.item_count(934) > melons_before, [melons_before, s.item_count(934)])

	# 5. 青霞的清状态功能挪给小姑娘：分别挂水果(655)/果汁(666)/鸡尾酒(677)后逐项清除
	var a0 := s.actor(s.party[0])
	a0.add_state(655)
	a0.add_state(666)
	a0.add_state(677)
	await _run_ev(map, 6, [1, 0])  # 清水果
	_check("g_clear_fruit", not a0.state_ids.has(655) and a0.state_ids.has(666) and a0.state_ids.has(677))
	await _run_ev(map, 6, [1, 1])  # 清果汁
	_check("g_clear_juice", not a0.state_ids.has(666) and a0.state_ids.has(677))
	await _run_ev(map, 6, [1, 2])  # 清鸡尾酒
	_check("g_clear_cocktail", not a0.state_ids.has(677))
	a0.add_state(655)
	a0.add_state(666)
	a0.add_state(677)
	await _run_ev(map, 6, [1, 3])  # 全部清除
	_check("g_clear_all", not a0.state_ids.has(655) and not a0.state_ids.has(666) and not a0.state_ids.has(677))

	# 6. 买配方:果兵 1800 并使用，学会 R231 无极西瓜刀
	var rec_1800 := XItemMarks.shop_rec(0, 1800)
	_check("g_buy_1800", XItemMarks.can_buy(s, rec_1800, 0))
	XItemMarks.buy(s, rec_1800, 0)
	await _use_item_ce(map, s, 1800)
	var r231 := XCrafting.recipe(231)
	_check("g_recipe_231_known", not r231.is_empty() and XCrafting.known(s, r231), [r231.get("id"), XCrafting.known(s, r231)])

	# 7. 回大厅买新手水果刀 W1595，凑够 200 西瓜与 100 地底黝石，实打无极西瓜刀 W1706
	await _run_ev(map, 1, [])
	if not _check("g_back_hall", await _wait_map(4)):
		return
	map = _scene()
	var w1595_rec := XItemMarks.shop_rec(1, 1595)
	_check("g_buy_w1595", XItemMarks.can_buy(s, w1595_rec, 0))
	XItemMarks.buy(s, w1595_rec, 0)
	if s.item_count(934) < 200:
		s.gain_item(934, 200 - s.item_count(934))
	s.gain_item(108, 100)
	_check("g_r231_craftable", XCrafting.craftable(s, r231), [XCrafting.has_materials(s, r231), XCrafting.has_level(s, r231), XCrafting.has_gold(s, r231)])
	var crafted := XCrafting.craft(s, r231, 0.0)
	var blade_arr := s.gear.filter(func(g): return str(g.get("kind", "")) == "weapon" and int(g.get("base", 0)) == 1706)
	_check("g_crafted_w1706", not crafted.is_empty() and int(crafted.get("id", 0)) == 1706 and blade_arr.size() == 1, [crafted.get("id"), blade_arr.size()])
	_check("g_w1706_materials_spent", s.item_count(934) == 0 and s.item_count(108) == 0)
	if blade_arr.size() == 1:
		var blade: Dictionary = blade_arr[0]
		s.add_actor(1)  # 狗逍遥可装备剑（wtypeId 2）
		var a1 := s.actor(1)
		_check("g_w1706_equippable", a1.can_equip(blade), [blade.get("name"), blade.get("wtypeId")])

	# 8. 西游档零变动：青霞仍显示，小姑娘不拦截
	var plain := XState.new_game_blank()
	XState.current = plain
	_check("g_plain_untouched", not XTianqiHall.hides(187, 2) and not XTianqiHall.intercepts(map, plain, 187, 6))
	XState.current = s
	# 9. 回退开关：关闭后青霞恢复、小姑娘不拦截
	XTianqiHall.ENABLED = false
	_check("g_rollback_untouched", not XTianqiHall.hides(187, 2) and not XTianqiHall.intercepts(map, s, 187, 6))
	XTianqiHall.ENABLED = true
