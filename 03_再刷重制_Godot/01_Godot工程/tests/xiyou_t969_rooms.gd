extends Node
## T969（D554／D560）启封关联房间整理、水栽培实跑（无极西瓜刀）与黑作坊投料加工专项。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"
const WaitBudget := preload("res://tests/wait_budget.gd")
const TIMEOUT_MS := 30000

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
	await _test_workshop(kit)
	await _test_all_doors(kit)
	XTianqiWorkshop.reset_clock()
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
	s.flags.tianqi.draws = 6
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
	var crafted: Dictionary = XGearSpend.run_with_exclusive(func(): return XCrafting.craft(s, r231, 0.0))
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


## 大项六：黑作坊（217 晶石／218 药丸／219 零件）改投料加工、存读换层重开时间照走、防白扣、不踢人不用旧开关
func _test_workshop(kit) -> void:
	var s := Kit.new_game("jiusi")
	s.flags.tianqi.draws = 6
	s.set_variable(20, 16)
	var party_before := s.party.duplicate()
	var saved_before := s.saved_actors.duplicate()
	XTianqiWorkshop.clock_override = 1700000000
	s.map_id = 187
	s.x = 11
	s.y = 15
	get_tree().change_scene_to_file(MAP_SCENE)
	if not _check("w_in_187", await _wait_map(187)):
		return
	# 1. 从水栽培南门进晶石作坊 Map217（不依赖任何旧打工位开关）
	await _run_ev(_scene(), 102, [])
	if not _check("w_enter_217", await _wait_map(217)):
		return
	var map: XMapScene = _scene()
	# 打工魂 EV002..010 与隐藏测试 EV020 全部隐藏；9 座工作台全部可见；管事 EV011 可见
	var hidden_workers := XTianqiWorkshop.WORKER_EVENTS.all(func(id): var e := _event(map, id); return e != null and e.page.is_empty())
	var hidden_ev20 := _event(map, 20) != null and _event(map, 20).page.is_empty()
	var ev14 := _event(map, 14)
	var ev11 := _event(map, 11)
	_check("w_217_layout", hidden_workers and hidden_ev20 and ev14 != null and not ev14.page.is_empty() and ev11 != null and not ev11.page.is_empty())

	# 2. 原料不足绝不白扣（只有 9 个西瓜）
	s.gain_item(934, 9)
	await _run_ev(map, 14, [0])  # 选 0 西瓜晶石
	_check("w_short_no_deduct", s.item_count(934) == 9 and XTianqiWorkshop.job_of(s, 217, 1).is_empty(), [s.item_count(934), XTianqiWorkshop.job_of(s, 217, 1)])

	# 3. 补够 10 个西瓜投 1 份 → 扣 10 个西瓜，建炉 217:1（total=1, collected=0），不动队员与旧开关
	s.gain_item(934, 1)
	await _run_ev(map, 14, [0, 0])  # 选 0 西瓜晶石 → 选 0 投 1 份
	var j1 := XTianqiWorkshop.job_of(s, 217, 1)
	_check("w_217_started", s.item_count(934) == 0 and str(j1.get("recipe", "")) == "watermelon" and int(j1.get("started_at", 0)) == 1700000000 and int(j1.get("total", 0)) == 1 and int(j1.get("collected", -1)) == 0, [s.item_count(934), j1])
	_check("w_no_party_kick", s.party == party_before and s.saved_actors == saved_before)
	_check("w_no_legacy_switches", not s.switch(1793) and not s.switch(1796) and not s.switch(1820) and not s.switch(1981))

	# 4. 单炉多份排队（5 份）、炼好一份先收一份、保留下一份已烧进度、撤回余料保留已成品（用 2 号炉 EV021）
	s.gain_item(936, 50)
	await _run_ev(map, 21, [1, 1])  # 选 1 辣椒晶石 → 选 1 投 5 份
	var j2 := XTianqiWorkshop.job_of(s, 217, 2)
	_check("w_batch5_started", s.item_count(936) == 0 and int(j2.get("total", 0)) == 5 and XTianqiWorkshop.remaining_sec(j2) == 300 and XTianqiWorkshop.next_ready_sec(j2) == 60, [s.item_count(936), j2])

	# 时钟回拨保护（不负、不丢炉）
	XTianqiWorkshop.clock_override = 1699999900
	_check("w_clock_rollback_safe", XTianqiWorkshop.remaining_sec(XTianqiWorkshop.job_of(s, 217, 1)) == 60 and XTianqiWorkshop.remaining_sec(XTianqiWorkshop.job_of(s, 217, 2)) == 300)

	# P1-1 专项：投 5 份→推进 185 秒收 3 份→时钟拨回 185 秒→停炉，只能退余下 2 份（20 西瓜），绝不多退
	s.gain_item(934, 50)
	XTianqiWorkshop.clock_override = 1700005000
	XTianqiWorkshop.start_job(s, 217, 4, "watermelon", 5)
	XTianqiWorkshop.clock_override = 1700005185
	var p1_col := XTianqiWorkshop.collect_job(s, 217, 4)
	XTianqiWorkshop.clock_override = 1700005000  # 往回拨 185 秒
	var p1_can := XTianqiWorkshop.cancel_job(s, 217, 4)
	_check("w_p1_rollback_refund_only_2", bool(p1_col.get("ok", false)) and int(p1_col.get("batches", 0)) == 3 and bool(p1_can.get("ok", false)) and int(p1_can.get("cancelled_batches", 0)) == 2 and s.item_count(934) == 20 and XTianqiWorkshop.job_of(s, 217, 4).is_empty(), [p1_col, p1_can, s.item_count(934)])
	s.gain_item(934, -s.item_count(934))
	s.gain_item(1025, -s.item_count(1025))

	# P2-1 专项：时钟拨快时投料，拨回正常（30 天前）后打开炉子/检查时重置起点，再过 60 秒能出一份
	s.gain_item(934, 20)
	XTianqiWorkshop.clock_override = 1703000000
	XTianqiWorkshop.start_job(s, 217, 5, "watermelon", 2)
	XTianqiWorkshop.clock_override = 1700000000  # 往回拨约 35 天
	await _run_ev(map, 40, [0])  # EV040 位于 5 号炉 (10,8)，点「再等等」触发开炉重置 started_at
	XTianqiWorkshop.clock_override = 1700000060  # 再过 60 秒
	var p2_job := XTianqiWorkshop.job_of(s, 217, 5)
	_check("w_p2_rollback_resumes_60s", XTianqiWorkshop.ready_batches(p2_job) == 1 and XTianqiWorkshop.pending_batches(p2_job) == 1, [p2_job, XTianqiWorkshop.ready_batches(p2_job), XTianqiWorkshop.pending_batches(p2_job)])
	# P3-2 专项：停炉时整炉刚好炼完，给出明确提示且不丢成品
	XTianqiWorkshop.clock_override = 1700000120
	XMessageBox.transcript.clear()
	await XTianqiWorkshop._do_cancel_msg(map, s, 217, 5, "5号晶石炉")
	_check("w_p3_cancel_all_ready_hint", "\n".join(XMessageBox.transcript).contains("这一炉刚好炼完，直接收货吧。") and XTianqiWorkshop.ready_batches(XTianqiWorkshop.job_of(s, 217, 5)) == 2, XMessageBox.transcript.duplicate())
	XTianqiWorkshop.collect_job(s, 217, 5)
	s.gain_item(934, -s.item_count(934))
	s.gain_item(1025, -s.item_count(1025))

	# 推进 90 秒：2 号炉第 1 份完工、第 2 份已烧 30 秒（next_ready_sec == 30）
	XTianqiWorkshop.clock_override = 1700000090
	j2 = XTianqiWorkshop.job_of(s, 217, 2)
	_check("w_batch5_at_90s", XTianqiWorkshop.ready_batches(j2) == 1 and XTianqiWorkshop.pending_batches(j2) == 4 and XTianqiWorkshop.next_ready_sec(j2) == 30, [XTianqiWorkshop.ready_batches(j2), XTianqiWorkshop.pending_batches(j2), XTianqiWorkshop.next_ready_sec(j2)])
	# 先收已炼好的 1 份（选项 0）→ 得 2 个辣椒晶石 1026，炉子不清继续烧
	await _run_ev(map, 21, [0])
	j2 = XTianqiWorkshop.job_of(s, 217, 2)
	_check("w_batch5_partial_collect", s.item_count(1026) == 2 and not j2.is_empty() and int(j2.get("collected", 0)) == 1 and XTianqiWorkshop.ready_batches(j2) == 0 and XTianqiWorkshop.pending_batches(j2) == 4, [s.item_count(1026), j2])
	# 再过 30 秒（总 120 秒）：第 2 份立刻出炉，不丢之前已烧的 30 秒
	XTianqiWorkshop.clock_override = 1700000120
	j2 = XTianqiWorkshop.job_of(s, 217, 2)
	_check("w_batch5_second_ready_at_120s", XTianqiWorkshop.ready_batches(j2) == 1 and XTianqiWorkshop.pending_batches(j2) == 3)
	# 此时 1 份烧好未取 + 3 份未烧完：停炉撤回余料（选项 1）→ 退回 30 个辣椒，炉里保留已炼好的 1 份待取
	await _run_ev(map, 21, [1])
	j2 = XTianqiWorkshop.job_of(s, 217, 2)
	_check("w_batch5_cancel_remaining", s.item_count(936) == 30 and not j2.is_empty() and int(j2.get("total", 0)) == 2 and int(j2.get("collected", 0)) == 1 and XTianqiWorkshop.ready_batches(j2) == 1 and XTianqiWorkshop.pending_batches(j2) == 0, [s.item_count(936), j2])
	# 再把炉里留着的那 1 份收走（选项 0）→ 再得 2 个辣椒晶石，炉子清空
	await _run_ev(map, 21, [0])
	_check("w_batch5_collect_kept_and_clear", s.item_count(1026) == 4 and XTianqiWorkshop.job_of(s, 217, 2).is_empty())

	# 4b. 单炉「全投」（能投多少投多少）：75 个辣椒 → 扣 70 留 5，排 7 份，随后整炉撤料退回 70
	s.gain_item(936, 45)  # 现有 30 + 45 = 75
	await _run_ev(map, 21, [1, 2])  # 选 1 辣椒晶石 → 选 2 全投
	var j2_all := XTianqiWorkshop.job_of(s, 217, 2)
	_check("w_all_in_7", s.item_count(936) == 5 and int(j2_all.get("total", 0)) == 7, [s.item_count(936), j2_all])
	await _run_ev(map, 21, [1])  # 停炉撤料（如数退回 70）
	_check("w_all_in_refunded", s.item_count(936) == 75 and XTianqiWorkshop.job_of(s, 217, 2).is_empty(), s.item_count(936))

	# 4c. 管事「一键投料」：此时 1 号炉占着、2..9 共 8 座空炉；包里放 200 椰子（够 20 份）→ 8 座空炉均匀分满（4 座 3 份 + 4 座 2 份）
	s.gain_item(938, 200)
	await _run_ev(map, 11, [1, 2])  # 管事 → 选项 1 一键投料 → 选项 2 椰子晶石
	var bulk_counts := []
	var bulk_sum := 0
	for sl in range(2, 10):
		var jb := XTianqiWorkshop.job_of(s, 217, sl)
		bulk_counts.append(int(jb.get("total", 0)))
		bulk_sum += int(jb.get("total", 0))
	_check("w_manager_bulk_split", s.item_count(938) == 0 and bulk_sum == 20 and bulk_counts == [3, 3, 3, 3, 2, 2, 2, 2], [s.item_count(938), bulk_counts])
	# 先清掉 2..9 方便后文统计，同时验证 1 号炉未受一键投料影响
	_check("w_bulk_keeps_slot1", str(XTianqiWorkshop.job_of(s, 217, 1).get("recipe", "")) == "watermelon")
	for sl in range(2, 10):
		XTianqiWorkshop.cancel_job(s, 217, sl)
	_check("w_bulk_cancelled_all", s.item_count(938) == 200 and XTianqiWorkshop.empty_slots(s, 217).size() == 8)

	# 回调时钟到 1700000020 供后续 218/219 与跨关重开测试
	XTianqiWorkshop.clock_override = 1700000020

	# 5. 找管事切去药丸作坊 Map218，投料红色小药丸（大麻叶50+精神叶50）；先测缺一味不扣另一味
	await _run_ev(map, 11, [2])  # 去药丸作坊
	if not _check("w_enter_218", await _wait_map(218)):
		return
	map = _scene()
	_check("w_218_manager_present", _event(map, 101) != null and not _event(map, 101).page.is_empty())
	s.gain_item(898, 50)
	s.gain_item(900, 49)
	await _run_ev(map, 14, [0])  # 红色小药丸：缺 1 精神叶直接提示不足
	_check("w_218_partial_short_no_deduct", s.item_count(898) == 50 and s.item_count(900) == 49 and XTianqiWorkshop.job_of(s, 218, 1).is_empty())
	s.gain_item(900, 1)
	await _run_ev(map, 14, [0, 0])  # 选 0 红色小药丸 → 选 0 投 1 份
	_check("w_218_started", s.item_count(898) == 0 and s.item_count(900) == 0 and str(XTianqiWorkshop.job_of(s, 218, 1).get("recipe", "")) == "pill_red")

	# 6. 找管事切去零件作坊 Map219，投料螺丝（铁锭10+铜锭10）
	await _run_ev(map, 101, [3])  # 去零件作坊
	if not _check("w_enter_219", await _wait_map(219)):
		return
	map = _scene()
	_check("w_219_manager_present", _event(map, 101) != null and not _event(map, 101).page.is_empty())
	s.gain_item(1810, 10)
	s.gain_item(1811, 10)
	await _run_ev(map, 14, [0, 0])  # 选 0 螺丝 → 选 0 投 1 份
	_check("w_219_started", s.item_count(1810) == 0 and s.item_count(1811) == 0 and str(XTianqiWorkshop.job_of(s, 219, 1).get("recipe", "")) == "part_screw")

	# 7. 换层（回水栽培→大厅）＋ 存盘 ＋ 模拟关游戏过 70 秒再读档
	await _run_ev(map, 1, [])
	if not _check("w_back_187", await _wait_map(187)):
		return
	await _run_ev(_scene(), 1, [])
	if not _check("w_back_4", await _wait_map(4)):
		return
	var loaded: XState = kit.roundtrip()
	_check("w_roundtrip_saved", loaded != null and kit.raw().flags.tianqi.workshop.slots.size() == 3, kit.raw().flags.tianqi.get("workshop"))
	if loaded == null:
		return
	s = loaded
	XState.current = s
	# 模拟关游戏过了 70 秒后重开
	XTianqiWorkshop.clock_override = 1700000090
	_check("w_ready_after_reopen", XTianqiWorkshop.ready_count(s) == 3, XTianqiWorkshop.ready_count(s))

	# 8. 满包不吞成品测试（全满不收 + 半满部分收）
	s.gain_item(1025, XState.item_max(1025))
	var full_res := XTianqiWorkshop.collect_job(s, 217, 1)
	_check("w_bag_full_keeps_slot", not bool(full_res.get("ok", false)) and str(full_res.get("reason", "")) == "bag_full" and not XTianqiWorkshop.job_of(s, 217, 1).is_empty())
	s.gain_item(1025, -XState.item_max(1025))

	# 9. 一键收取三间作坊全部成品：西瓜晶石×2、红色小药丸×2、螺丝×2
	var all_res := XTianqiWorkshop.collect_all_ready(s)
	_check("w_collect_all_3", int(all_res.get("collected", 0)) == 3 and s.item_count(1025) == 2 and s.item_count(1043) == 2 and s.item_count(1047) == 2 and XTianqiWorkshop.ready_count(s) == 0,
		[all_res, s.item_count(1025), s.item_count(1043), s.item_count(1047)])

	# 9b. 满包部分收取（5 份已完工=10 件，行囊只留 5 格空间 → 先收 2 份=4 件，炉里留 3 份）
	s.gain_item(934, 50)
	XTianqiWorkshop.clock_override = 1700001000
	XTianqiWorkshop.start_job(s, 217, 3, "watermelon", 5)
	XTianqiWorkshop.clock_override = 1700001400
	var max_1025 := XState.item_max(1025)
	s.gain_item(1025, max_1025 - s.item_count(1025) - 5)  # 剩 5 个空位
	var part_res := XTianqiWorkshop.collect_job(s, 217, 3)
	var j3_left := XTianqiWorkshop.job_of(s, 217, 3)
	_check("w_bag_partial_collect", bool(part_res.get("ok", false)) and int(part_res.get("batches", 0)) == 2 and int(part_res.get("count", 0)) == 4 and bool(part_res.get("partial_full", false)) and XTianqiWorkshop.ready_batches(j3_left) == 3, [part_res, j3_left])
	s.gain_item(1025, -s.item_count(1025))
	XTianqiWorkshop.collect_job(s, 217, 3)

	# 9c. 存读档兼容与坏数据拦截：老结构单份槽读进来当 1 份算；负数/零/超大份数/越界已收/坏时间/跨房配方全部拦住
	var raw_slots: Dictionary = XTianqiSave.section(s, XTianqiWorkshop.SECTION).slots
	raw_slots.clear()
	raw_slots["217:1"] = {"recipe": "watermelon", "started_at": 1700001000, "duration": 60}  # 老结构无 total/collected
	raw_slots["217:2"] = {"recipe": "watermelon", "started_at": 1700001000, "duration": 60, "total": -5, "collected": 0}
	raw_slots["217:3"] = {"recipe": "watermelon", "started_at": 1700001000, "duration": 60, "total": 0, "collected": 0}
	raw_slots["217:4"] = {"recipe": "watermelon", "started_at": 1700001000, "duration": 60, "total": 999999, "collected": 0}
	raw_slots["217:5"] = {"recipe": "watermelon", "started_at": 1700001000, "duration": 60, "total": "5", "collected": 0}
	raw_slots["217:6"] = {"recipe": "watermelon", "started_at": 1700001000, "duration": 60, "total": 5, "collected": -1}
	raw_slots["217:7"] = {"recipe": "watermelon", "started_at": 1700001000, "duration": 60, "total": 5, "collected": 5}
	raw_slots["217:8"] = {"recipe": "watermelon", "started_at": -100, "duration": 60, "total": 2, "collected": 0}
	raw_slots["217:9"] = {"recipe": "pill_red", "started_at": 1700001000, "duration": 60, "total": 2, "collected": 0}
	raw_slots["218:1"] = {"recipe": "pill_red", "started_at": 1700001000, "duration": 0, "total": 2, "collected": 0}
	# 内存中直接读：仅 217:1 老结构合法（total=1），其余 9 个坏槽全拦住
	var mem_leg := XTianqiWorkshop.job_of(s, 217, 1)
	var mem_bad_blocked := [2, 3, 4, 5, 6, 7, 8, 9].all(func(sl): return XTianqiWorkshop.job_of(s, 217, sl).is_empty()) and XTianqiWorkshop.job_of(s, 218, 1).is_empty()
	_check("w_legacy_and_bad_in_memory", int(mem_leg.get("total", 0)) == 1 and int(mem_leg.get("collected", -1)) == 0 and mem_bad_blocked, [mem_leg, mem_bad_blocked])
	# 存盘再读档：fill 自动洗掉坏槽，只留老结构 217:1 且可正常收货 2 件
	var s_clean: XState = kit.roundtrip()
	_check("w_bad_sanitized_on_load", s_clean != null and XTianqiSave.section(s_clean, XTianqiWorkshop.SECTION).slots.size() == 1, XTianqiSave.section(s_clean, XTianqiWorkshop.SECTION).slots if s_clean != null else null)
	if s_clean != null:
		s = s_clean
		XState.current = s
		var leg_job := XTianqiWorkshop.job_of(s, 217, 1)
		var leg_res := XTianqiWorkshop.collect_job(s, 217, 1)
		_check("w_legacy_slot_collects_one", int(leg_job.get("total", 0)) == 1 and bool(leg_res.get("ok", false)) and int(leg_res.get("count", 0)) == 2, [leg_job, leg_res])

	# 10. 西游档与回退开关零变动
	var plain := XState.new_game_blank()
	XState.current = plain
	var plain_217 := XDB.map(217)
	var plain_218 := XDB.map(218)
	_check("w_plain_untouched", not bool(plain_217.get(XTianqiWorkshop.PATCH_MARK, false)) and not bool(plain_218.get(XTianqiWorkshop.PATCH_MARK, false)) and not XTianqiWorkshop.hides(217, 2))
	XState.current = s
	XTianqiWorkshop.ENABLED = false
	var off_217 := XDB.map(217)
	_check("w_rollback_untouched", not bool(off_217.get(XTianqiWorkshop.PATCH_MARK, false)) and not XTianqiWorkshop.hides(217, 2))
	XTianqiWorkshop.ENABLED = true
	XTianqiWorkshop.reset_clock()


## 全房间走门测试（大厅与全部关联房间能进能出，含不封门的训练室／符石大厅／地下室）
func _test_all_doors(_kit) -> void:
	var s := Kit.new_game("jiusi")
	s.flags.tianqi.draws = 6
	s.set_variable(20, 16)
	s.map_id = 4
	s.x = 14
	s.y = 15
	get_tree().change_scene_to_file(MAP_SCENE)
	if not _check("d_start_4", await _wait_map(4)):
		return
	# 1. 大厅(4) <-> 知识厅堂(18) <-> 训练室(19) & 传送室(31)
	_scene().player.direction = 4
	await _run_ev(_scene(), 12, [])
	_check("d_4_to_18", await _wait_map(18))
	await _run_ev(_scene(), 1, [])
	_check("d_18_to_19", await _wait_map(19))
	await _run_ev(_scene(), 1, [])
	_check("d_19_to_18", await _wait_map(18))
	await _run_ev(_scene(), 6, [])
	_check("d_18_to_31", await _wait_map(31))
	await _run_ev(_scene(), 2, [])
	_check("d_31_to_18", await _wait_map(18))
	_scene().player.direction = 6
	await _run_ev(_scene(), 10, [])
	_check("d_18_to_4", await _wait_map(4))
	# 2. 大厅(4) <-> 地下甬道(40) <-> 超越大厅(42) / 符石大厅(66) / 地下室(133)
	_scene().player.direction = 6
	await _run_ev(_scene(), 13, [])
	_check("d_4_to_40", await _wait_map(40))
	await _run_ev(_scene(), 2, [])
	_check("d_40_to_42", await _wait_map(42))
	await _run_ev(_scene(), 1, [])
	_check("d_42_to_40", await _wait_map(40))
	await _run_ev(_scene(), 3, [])
	_check("d_40_to_66", await _wait_map(66))
	await _run_ev(_scene(), 1, [])
	_check("d_66_to_40", await _wait_map(40))
	await _run_ev(_scene(), 1, [])
	_check("d_40_to_133", await _wait_map(133))
	await _run_ev(_scene(), 2, [])
	_check("d_133_to_40", await _wait_map(40))
	await _run_ev(_scene(), 6, [])
	_check("d_40_to_4", await _wait_map(4))
	# 3. 大厅(4) <-> 兑换大厅(132) <-> 8号当铺(204)
	_scene().player.direction = 2
	await _run_ev(_scene(), 27, [])
	_check("d_4_to_132", await _wait_map(132))
	await _run_ev(_scene(), 7, [])
	_check("d_132_to_204", await _wait_map(204))
	await _run_ev(_scene(), 2, [])
	_check("d_204_to_132", await _wait_map(132))
	_scene().player.direction = 8
	await _run_ev(_scene(), 2, [])
	_check("d_132_to_4", await _wait_map(4))
	# 4. 大厅(4) <-> 魔塔外围(195) <-> 无尽矿洞(149)
	await _run_ev(_scene(), 29, [])
	_check("d_4_to_195", await _wait_map(195))
	await _run_ev(_scene(), 7, [])
	_check("d_195_to_149", await _wait_map(149))
	await _run_ev(_scene(), 1, [0])  # 出矿洞梯子选「是」
	_check("d_149_to_195", await _wait_map(195))
	await _run_ev(_scene(), 6, [])
	_check("d_195_to_4", await _wait_map(4))
	# 5. 大厅(4) <-> 水栽培(187) <-> 黑作坊(217/218/219)
	await _run_ev(_scene(), 37, [])
	_check("d_4_to_187", await _wait_map(187))
	await _run_ev(_scene(), 102, [])
	_check("d_187_to_217", await _wait_map(217))
	await _run_ev(_scene(), 11, [2])
	_check("d_217_to_218", await _wait_map(218))
	await _run_ev(_scene(), 101, [3])
	_check("d_218_to_219", await _wait_map(219))
	await _run_ev(_scene(), 1, [])
	_check("d_219_to_187", await _wait_map(187))
	await _run_ev(_scene(), 1, [])
	_check("d_187_to_4", await _wait_map(4))

