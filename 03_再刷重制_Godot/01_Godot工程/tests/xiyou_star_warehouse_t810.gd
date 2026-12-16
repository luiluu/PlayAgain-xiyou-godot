extends Node
## T810 西游档星级仓库优化专项（筛选、排序、搜索、批量存取、防丢不重、输入隔离、天启篇隔离）
## - 全部使用临时存档目录 user://test_xiyou_star_warehouse_t810，不碰真实存档与仓库。
## - 带 -- --out=<目录> 且有窗口时输出 5 张实机截图：
##   01_deposit.png / 02_withdraw.png / 03_filtering.png / 04_multi_confirm.png / 05_empty_result.png

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const DIR := "user://test_xiyou_star_warehouse_t810"

var results := []
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func check(tag: String, ok: bool, detail = null) -> bool:
	results.append({"name": tag, "passed": ok})
	if not ok:
		print("FAIL ", tag, " ", JSON.stringify(detail).left(1200))
	return ok


func frames(n := 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func windowed() -> bool:
	return out_dir != "" and DisplayServer.get_name() != "headless"


func shot(name: String) -> void:
	if not windowed():
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	await frames(6)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	check("shot_" + name, img.save_png(out_dir.path_join(name + ".png")) == OK)


func _fresh_store() -> void:
	XSave.dir_override = DIR
	XStarWarehouse.path_override = ""
	XStarWarehouse.bag_gear_limit = 0
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in ["star_warehouse.json", "star_warehouse.json.tmp", "star_warehouse.ksv", "star_warehouse.ksv.tmp"]:
		DirAccess.remove_absolute(DIR.path_join(f))
	for slot in [1, 2, 3]:
		DirAccess.remove_absolute(XSave.path(slot))
	DirAccess.remove_absolute(XSave.auto_path())
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	XStarWarehouse._dirty = false
	XStarWarehouse.seal_failed = false
	XStarWarehouse.last_error = ""
	XStarWarehouse.o_save_now = true
	XStarWarehouse.o_alien_reset = true
	XStarWarehouse.o_block_bound = true
	XStarWarehouse.o_withdraw_txn = true
	XStarWarehouseScene.ENHANCED = true


func _make_gear(s: XState, kind: String, base: int, custom_name := "", quality := -1, req_lv := -1, locked := false, push_dct := false) -> Dictionary:
	var item := XGear.template(kind, base)
	s.register_gear(item)
	if custom_name != "":
		item["name"] = custom_name
	if not (item.get("meta") is Dictionary):
		item["meta"] = {}
	if quality >= 0:
		item.meta["quality"] = str(quality)
	if req_lv >= 0:
		item.meta["req_level"] = str(req_lv)
	if push_dct:
		item.meta[XStarWarehouse.PUSH_DCT] = true
	if locked:
		item["name"] = str(item.get("name", "")) + XItemMarks.LOCK
	s.gear.append(item)
	return item


func _pet(enemy: int, letter := "") -> Dictionary:
	return {"enemy": enemy, "elite": false, "letter": letter, "push": [0, 0, 0, 0, 0, 0, 0, 0], "skills": [], "lv_skills": {}, "exp": 0, "ls": 0, "ls_max": 1}


func _new_xiyou_state() -> XState:
	var s := XState.new_game_blank()
	for id in [1, 8, 9, 10]:
		s.add_actor(id)
	s.gear.clear()
	XState.current = s
	return s


func _key_ev(code: Key, unicode := 0) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.unicode = unicode
	ev.pressed = true
	return ev


func _action_ev(action: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	return ev


func _run() -> void:
	TestEnv.isolate("xiyou_star_warehouse_t810")
	_fresh_store()
	await _test_filter_sort_search()
	await _test_instance_selection_and_rules()
	await _test_mid_batch_failures()
	await _test_batch_save_reload_txn()
	await _test_input_isolation_and_cancel_chain()
	await _test_pet_category_and_single_compat()
	await _test_tianqi_and_rollback_unchanged()
	await _test_t809_seam_integration()
	await _test_gamepad_x_and_xk_typing_and_cursor_clamp()
	await _test_async_batch_busy_and_double_accept_guard()
	if windowed():
		await _capture_screenshots()
	_fresh_store()
	XSave.dir_override = ""
	XState.current = null
	for pl in XSound._players:
		if is_instance_valid(pl):
			pl.stop()
			pl.stream = null
	await get_tree().create_timer(0.2, true, false, true).timeout
	await frames(2)
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 1. 筛选（部位、品质、叠加、一键清除）、排序（存入先后/品质/需求等级/名称）、搜索（中文/多词/空结果）
func _test_filter_sort_search() -> void:
	_fresh_store()
	var s := _new_xiyou_state()
	var g_w_myth := _make_gear(s, "weapon", 2, "赤霄神剑", 14, 70)          # 武器(1) 神话(6) Lv70
	var g_w_epic := _make_gear(s, "weapon", 3, "青霜长剑", 4, 30)           # 武器(1) 史诗(3) Lv30
	var g_hat_myth := _make_gear(s, "armor", 4, "苍穹战盔", 12, 85)         # 头部(3) 神话(6) Lv85
	var g_coat_leg := _make_gear(s, "armor", 2, "赤霄法袍", 6, 50)          # 盔甲(4) 传说(4) Lv50
	var g_ring_com := _make_gear(s, "armor", 111, "玄铁指环", 1, 10)        # 戒指(10) 普通(0) Lv10

	var page := XStarWarehouseScene.new()
	page.save_mode = true
	add_child(page)
	await frames(2)

	check("ui.enhanced_active", page._enhanced() and page.tool_win != null and page.slot_btn.visible and page.quality_btn.visible)
	check("ui.virtual_keyboard_enabled", page.search_edit != null and page.search_edit.virtual_keyboard_enabled)

	# 默认排序＝存入先后（同 carried_gear：防具在前，武器在后）
	var default_order := XStarWarehouse.carried_gear()
	check("sort.default_order", page.data.size() == default_order.size() and is_same(page.data[0], default_order[0]) and is_same(page.data.back(), default_order.back()))

	# 部位筛选：武器(1)
	page.set_filter(1, -1, "", "order")
	check("filter.slot_weapon", page.data.size() == 2 and page.data.all(func(e): return XStarWarehouse.slot_id(e) == 1), page.data.size())

	# 品质筛选：神话(6)
	page.set_filter(0, 6, "", "order")
	check("filter.quality_myth", page.data.size() == 2 and page.data.all(func(e): return XQuality.grade(e) == 6), page.data.size())

	# 叠加筛选：武器(1) + 神话(6)
	page.set_filter(1, 6, "", "order")
	check("filter.combined_slot_quality", page.data.size() == 1 and is_same(page.data[0], g_w_myth))

	# 中文搜索（单词与多词 AND）
	page.set_filter(0, -1, "赤霄", "order")
	check("search.zh_single", page.data.size() == 2 and page.data.any(func(e): return is_same(e, g_w_myth)) and page.data.any(func(e): return is_same(e, g_coat_leg)))
	page.set_filter(0, -1, "赤霄 法袍", "order")
	check("search.zh_multi_and", page.data.size() == 1 and is_same(page.data[0], g_coat_leg))

	# 空结果状态
	page.set_filter(0, -1, "不存在的装备名称", "order")
	check("search.empty_result", page.data.is_empty() and page._has_active_filter() and page.count_label.text == "显示 0 / 5 件", page.count_label.text)

	# 一键清除筛选
	page.clear_filters()
	check("filter.clear_all", page.filter_slot == 0 and page.filter_quality == -1 and page.search_query == "" and page.data.size() == 5)

	# 排序：品质（高→低，14 ★★ > 12 ★ > 6 > 4 > 1）
	page.set_filter(0, -1, "", "quality")
	check("sort.quality", is_same(page.data[0], g_w_myth) and is_same(page.data[1], g_hat_myth) and is_same(page.data[2], g_coat_leg) and is_same(page.data[3], g_w_epic) and is_same(page.data[4], g_ring_com),
		page.data.map(func(e): return e.name))

	# 排序：需求等级（高→低，85 > 70 > 50 > 30 > 10）
	page.set_filter(0, -1, "", "level")
	check("sort.level", is_same(page.data[0], g_hat_myth) and is_same(page.data[1], g_w_myth) and is_same(page.data[2], g_coat_leg) and is_same(page.data[3], g_w_epic) and is_same(page.data[4], g_ring_com),
		page.data.map(func(e): return [e.name, XStarWarehouse.req_level(e)]))

	# 排序：名称（中文拼音序）
	page.set_filter(0, -1, "", "name")
	var names := page.data.map(func(e): return XStarWarehouse.gear_sort_name(e))
	var sorted_ok := true
	for i in range(names.size() - 1):
		if XZhCollation.compare(names[i], names[i + 1]) > 0:
			sorted_ok = false
	check("sort.name", sorted_ok and names.size() == 5, names)

	# 取出画面同样支持筛选、排序、搜索
	XStarWarehouse.deposit_gear_batch(s, [g_w_myth, g_w_epic, g_hat_myth, g_coat_leg, g_ring_com])
	page.queue_free()
	await frames()

	var load := XStarWarehouseScene.new()
	load.save_mode = false
	add_child(load)
	await frames(2)
	check("withdraw.default_deposit_order", load.data.size() == 5 and is_same(load.data[0], g_w_myth) and is_same(load.data[4], g_ring_com))
	load.set_filter(1, 6, "赤霄", "level")
	check("withdraw.combined_filter_search", load.data.size() == 1 and is_same(load.data[0], g_w_myth))
	load.set_filter(0, -1, "", "level")
	check("withdraw.sort_level", is_same(load.data[0], g_hat_myth) and is_same(load.data[4], g_ring_com))
	load.queue_free()
	await frames()


## 2. 实例识别（筛选/排序/刷新后不存错不取错）+ 锁定/已穿戴/不可存放规则守卫（全选不绕过）
func _test_instance_selection_and_rules() -> void:
	_fresh_store()
	var s := _new_xiyou_state()
	var g_a := _make_gear(s, "weapon", 2, "试锋剑·甲", 2, 10)
	var g_b := _make_gear(s, "weapon", 2, "试锋剑·乙", 6, 60)
	var g_locked := _make_gear(s, "weapon", 3, "珍藏长刀", 8, 50, true, false)        # 锁定：照旧规则允许存
	var g_push := _make_gear(s, "weapon", 52, "绑定神刃", 6, 40, false, true)         # PushDct：不可存
	var g_worn := _make_gear(s, "armor", 4, "身上战盔", 6, 1)                         # 穿在身上：不在背包，不可存
	s.gear.erase(g_worn)
	s.actors[1].equips[2] = g_worn

	# 制造吞器供体：被异化装备占用，不可存
	var g_donor := _make_gear(s, "weapon", 2, "供体之剑", 4, 20)
	var alien_res := XAlienation.create(s, "w", 2, "boss", "swallow")
	var g_alien: Dictionary = alien_res.get("ok", {})
	if not g_alien.is_empty():
		s.gear.append(g_alien)
		XAlienation.mark(g_alien).config = {"actorId": 1, "donorId": str(g_donor.instanceId)}

	var page := XStarWarehouseScene.new()
	page.save_mode = true
	add_child(page)
	await frames(2)

	# 勾选 g_b，然后切换排序与搜索把列表顺序完全打乱
	page.toggle_select_item(g_b)
	check("sel.initially_gb", page.is_selected(g_b) and not page.is_selected(g_a) and page.selected_count() == 1)
	page.set_filter(1, -1, "试锋剑", "level")   # g_b 排第 0，g_a 排第 1
	check("sel.kept_after_sort_level", page.is_selected(g_b) and not page.is_selected(g_a))
	page.set_filter(1, -1, "", "name")          # 顺序再变
	check("sel.kept_after_sort_name", page.is_selected(g_b) and not page.is_selected(g_a))

	# 尝试手动勾选不可存放件与供体：必须被拒绝
	check("rule.push_blocked_select", not page.toggle_select_item(g_push) and not page.is_selected(g_push))
	if not g_alien.is_empty():
		check("rule.donor_blocked_select", not page.toggle_select_item(g_donor) and not page.is_selected(g_donor))

	# 执行批量存入：必须只存 g_b，g_a 原地不动
	page.open_batch_confirm()
	check("confirm.shows_count", page.mode == "confirm" and page.confirm_overlay.visible and page.confirm_body.text.contains("1 件"), page.confirm_body.text)
	var r1 := page.execute_batch()
	check("batch.instance_exact_deposit", int(r1.ok) == 1 and int(r1.fail) == 0 and not s.gear.has(g_b) and s.gear.has(g_a)
		and XStarWarehouse.gear().any(func(e): return is_same(e, g_b)) and not XStarWarehouse.gear().any(func(e): return is_same(e, g_a)))

	# 全选当前筛选结果：必须包含 g_a 和 g_locked，跳过 g_push 和 g_donor，绝不包含已穿戴 g_worn
	page.clear_filters()
	page.toggle_select_all_filtered()
	check("rule.select_all_keeps_locked", page.is_selected(g_locked) and page.is_selected(g_a))
	check("rule.select_all_skips_push_and_worn", not page.is_selected(g_push) and not page.is_selected(g_worn))
	if not g_alien.is_empty():
		check("rule.select_all_skips_donor", not page.is_selected(g_donor))

	# 再按一次全选＝取消全选当前筛选结果
	page.toggle_select_all_filtered()
	check("sel.toggle_unselect_all", page.selected_count() == 0)

	# 筛选武器并全选存入，验证锁定件成功存入且保留 [锁定]，不可存与供体留在背包，身上装备不动
	page.set_filter(1, -1, "", "order")
	page.toggle_select_all_filtered()
	var r2 := page.execute_batch()
	check("batch.filtered_select_all_deposit", int(r2.fail) == 0 and not s.gear.has(g_locked) and not s.gear.has(g_a)
		and s.gear.has(g_push) and is_same(s.actors[1].equips[2], g_worn)
		and XStarWarehouse.gear().any(func(e): return is_same(e, g_locked) and str(e.name).contains(XItemMarks.LOCK)))
	if not g_alien.is_empty():
		check("batch.donor_still_in_bag", s.gear.has(g_donor))
	page.queue_free()
	await frames()

	# 取出侧：模拟跨档同 instanceId（xg:1）两件不同装备，筛选/排序后只取中选定的实例
	var dup1 := XGear.template("weapon", 2)
	dup1["instanceId"] = "xg:1"
	dup1["name"] = "跨档长剑·一"
	dup1["meta"] = {"quality": "2", "req_level": "15"}
	var dup2 := XGear.template("weapon", 2)
	dup2["instanceId"] = "xg:1"
	dup2["name"] = "跨档长剑·二"
	dup2["meta"] = {"quality": "8", "req_level": "80"}
	XStarWarehouse._gear.append(dup1)
	XStarWarehouse._gear.append(dup2)
	XStarWarehouse._save()

	var load := XStarWarehouseScene.new()
	load.save_mode = false
	add_child(load)
	await frames(2)
	load.set_filter(1, -1, "跨档长剑", "order")
	load.toggle_select_item(dup2)
	load.set_filter(1, -1, "跨档长剑", "name")   # 打乱顺序
	var r3 := load.execute_batch()
	check("batch.withdraw_same_instanceid_exact", int(r3.ok) == 1 and int(r3.fail) == 0
		and s.gear.any(func(e): return str(e.name) == "跨档长剑·二")
		and not s.gear.any(func(e): return str(e.name) == "跨档长剑·一")
		and XStarWarehouse.gear().any(func(e): return is_same(e, dup1))
		and not XStarWarehouse.gear().any(func(e): return is_same(e, dup2)))
	load.queue_free()
	await frames()


## 3. 批量中途失败：不可存放、背包满、写盘失败——成功的保持成功，失败的留在原处，汇报清楚
func _test_mid_batch_failures() -> void:
	_fresh_store()
	var s := _new_xiyou_state()
	var ok1 := _make_gear(s, "weapon", 2, "正常剑一", 4, 20)
	var bad_push := _make_gear(s, "weapon", 52, "不可存剑", 6, 30, false, true)
	var ok2 := _make_gear(s, "armor", 2, "正常甲二", 4, 25)
	var bad_worn := _make_gear(s, "armor", 4, "已穿头盔", 4, 1)
	s.gear.erase(bad_worn)
	s.actors[1].equips[2] = bad_worn

	# 3A 批量存入中途夹杂不可存放和不在背包的装备
	var r_dep := XStarWarehouse.deposit_gear_batch(s, [ok1, bad_push, ok2, bad_worn])
	check("fail.deposit_partial_counts", int(r_dep.ok) == 2 and int(r_dep.fail) == 2 and str(r_dep.summary).contains("2 件") and str(r_dep.summary).contains("2 件未成功"), r_dep)
	check("fail.deposit_partial_state", not s.gear.has(ok1) and not s.gear.has(ok2) and s.gear.has(bad_push)
		and XStarWarehouse.gear().any(func(e): return is_same(e, ok1))
		and XStarWarehouse.gear().any(func(e): return is_same(e, ok2))
		and not XStarWarehouse.gear().any(func(e): return is_same(e, bad_push)))

	# 3B 批量取出中途背包满：再存 2 件进仓库，共 4 件，设背包上限只容再放 2 件
	var ok3 := _make_gear(s, "weapon", 3, "正常棒三", 4, 30)
	var ok4 := _make_gear(s, "armor", 6, "正常裤四", 4, 35)
	XStarWarehouse.deposit_gear_batch(s, [ok3, ok4])
	check("fail.bag_full_setup", XStarWarehouse.gear().size() == 4)
	XStarWarehouse.bag_gear_limit = s.gear.size() + 2
	var r_bag := XStarWarehouse.withdraw_gear_batch(s, [ok1, ok2, ok3, ok4])
	XStarWarehouse.bag_gear_limit = 0
	check("fail.withdraw_bag_full_counts", int(r_bag.ok) == 2 and int(r_bag.fail) == 2
		and str(r_bag.summary).contains("2 件") and str(r_bag.summary).contains("背包已满"), r_bag)
	check("fail.withdraw_bag_full_state", s.gear.has(ok1) and s.gear.has(ok2) and not s.gear.has(ok3) and not s.gear.has(ok4)
		and XStarWarehouse.gear().size() == 2 and XStarWarehouse.gear().any(func(e): return is_same(e, ok3)) and XStarWarehouse.gear().any(func(e): return is_same(e, ok4)))

	# 3C 写盘失败（用目录占住仓库路径）
	var blocker := XStarWarehouse.path()
	DirAccess.remove_absolute(blocker)
	DirAccess.make_dir_recursive_absolute(blocker)
	var w_fail_1 := _make_gear(s, "weapon", 4, "写盘失败甲", 2, 10)
	var w_fail_2 := _make_gear(s, "weapon", 5, "写盘失败乙", 2, 10)
	var r_wf_dep := XStarWarehouse.deposit_gear_batch(s, [w_fail_1, w_fail_2])
	check("fail.write_deposit_rollback", int(r_wf_dep.ok) == 0 and int(r_wf_dep.fail) == 2
		and str(r_wf_dep.summary).contains(XStarWarehouse.WRITE_FAILED)
		and s.gear.has(w_fail_1) and s.gear.has(w_fail_2)
		and not XStarWarehouse.gear().any(func(e): return is_same(e, w_fail_1)), r_wf_dep)
	var pend_before := XStarWarehouse._pending.size()
	var r_wf_wd := XStarWarehouse.withdraw_gear_batch(s, [ok3, ok4])
	check("fail.write_withdraw_rollback", int(r_wf_wd.ok) == 0 and int(r_wf_wd.fail) == 2
		and str(r_wf_wd.summary).contains(XStarWarehouse.WRITE_FAILED)
		and XStarWarehouse.gear().any(func(e): return is_same(e, ok3))
		and XStarWarehouse.gear().any(func(e): return is_same(e, ok4))
		and not s.gear.has(ok3) and XStarWarehouse._pending.size() == pend_before, r_wf_wd)
	DirAccess.remove_absolute(blocker)


## 4. 批量后存档重进不丢不重（pending 令牌：存档保留 / 未存档退回）
func _test_batch_save_reload_txn() -> void:
	_fresh_store()
	var s := _new_xiyou_state()
	var g1 := _make_gear(s, "weapon", 2, "事务剑一", 6, 40)
	var g2 := _make_gear(s, "armor", 4, "事务盔二", 6, 45)
	var g3 := _make_gear(s, "armor", 111, "事务戒三", 8, 50)
	# 批量存入 3 件并存档 1 号槽
	var dep := XStarWarehouse.deposit_gear_batch(s, [g1, g2, g3])
	check("txn.batch_deposit_ok", int(dep.ok) == 3 and int(dep.fail) == 0 and s.gear.is_empty() and XStarWarehouse.gear().size() == 3)
	check("txn.save_slot1_after_deposit", XSave.save(1))

	# 场景 A：批量取出 3 件 → 不存档 → 模拟重启冷读 1 号旧档 → 3 件全部退回仓库，不丢不重
	var wd_unsaved := XStarWarehouse.withdraw_gear_batch(s, XStarWarehouse.gear().duplicate())
	check("txn.unsaved_withdraw_pending", int(wd_unsaved.ok) == 3 and s.gear.size() == 3 and XStarWarehouse.gear().is_empty() and XStarWarehouse._pending.size() == 3,
		[wd_unsaved.ok, XStarWarehouse._pending.size()])
	# 清空内存态模拟重启
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	XState.current = null
	check("txn.unsaved_cold_load", XSave.load_slot(1))
	check("txn.unsaved_restored_exactly", XState.current.gear.size() == 0 and XStarWarehouse.gear().size() == 3 and XStarWarehouse._pending.is_empty(),
		[XState.current.gear.size(), XStarWarehouse.gear().size(), XStarWarehouse._pending.size()])

	# 场景 B：再次批量取出 3 件 → 存档 1 号槽 → 模拟重启冷读 1 号档 → 3 件全在背包且不撞号、仓库空、无残留 pending/whToken
	var s2 := XState.current
	var wd_saved := XStarWarehouse.withdraw_gear_batch(s2, XStarWarehouse.gear().duplicate())
	check("txn.saved_withdraw_ok", int(wd_saved.ok) == 3 and s2.gear.size() == 3 and XStarWarehouse.gear().is_empty())
	check("txn.save_slot1_after_withdraw", XSave.save(1))
	check("txn.pending_cleared_after_save", XStarWarehouse._pending.is_empty())
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}
	XState.current = null
	check("txn.saved_cold_load", XSave.load_slot(1))
	var ids := XState.current.gear.map(func(e): return str(e.get("instanceId", "")))
	var unique_ids := ids.filter(func(x): return x != "" and ids.count(x) == 1)
	check("txn.saved_exactly_once_no_dup", XState.current.gear.size() == 3 and XStarWarehouse.gear().is_empty()
		and XStarWarehouse._pending.is_empty() and unique_ids.size() == 3
		and not JSON.stringify(XState.current.gear).contains("whToken"), [ids, XStarWarehouse.gear().size()])


## 5. 搜索框打字不触发游戏快捷键 + 取消键逐级退回
func _test_input_isolation_and_cancel_chain() -> void:
	_fresh_store()
	var s := _new_xiyou_state()
	_make_gear(s, "weapon", 2, "木剑一", 1, 1)
	_make_gear(s, "weapon", 3, "铁剑二", 2, 10)

	var closed_count := [0]
	var page := XStarWarehouseScene.new()
	page.save_mode = true
	page.closed.connect(func(): closed_count[0] += 1)
	add_child(page)
	await frames(2)

	# 进列表 → 按 / 进入搜索框
	page.ok()
	check("nav.enter_list", page.mode == "list" and page.index == 0)
	page._unhandled_input(_key_ev(KEY_SLASH))
	await frames()
	check("nav.enter_search", page.mode == "search" and page._is_typing())

	# 打字态发送各种快捷键（C/F/W/S/Z/J/X/K/Q/E）：绝不触发勾选、存取、移动或退出搜索
	var bag_before := s.gear.size()
	for pair in [[KEY_C, ord("c")], [KEY_F, ord("f")], [KEY_W, ord("w")], [KEY_S, ord("s")], [KEY_Z, ord("z")], [KEY_J, ord("j")], [KEY_X, ord("x")], [KEY_K, ord("k")], [KEY_Q, ord("q")], [KEY_E, ord("e")]]:
		var ev := _key_ev(pair[0], pair[1])
		page._input(ev)
		page._unhandled_input(ev)
	check("typing.no_shortcuts_fired", page.mode == "search" and page.selected_count() == 0 and s.gear.size() == bag_before and closed_count[0] == 0,
		[page.mode, page.selected_count(), s.gear.size(), closed_count[0]])

	# Esc 退出搜索框回到 list，不关闭页面（刚才打进来的 x/k 清空后再测后续导航链）
	page._input(_key_ev(KEY_ESCAPE))
	check("cancel.search_to_list", page.mode == "list" and closed_count[0] == 0, [page.mode, closed_count[0]])
	page.clear_filters()

	# F 进工具栏 → 打开部位选择弹层 → 取消退回工具栏 → 再取消退回列表
	page._unhandled_input(_key_ev(KEY_F))
	check("nav.f_to_toolbar", page.mode == "toolbar")
	page.ok()
	check("nav.toolbar_open_picker", page.mode == "picker" and page.picker_overlay.visible)
	page.cancel()
	check("cancel.picker_to_toolbar", page.mode == "toolbar" and not page.picker_overlay.visible)
	page.cancel()
	check("cancel.toolbar_to_list", page.mode == "list" and closed_count[0] == 0)

	# 多选模式开 → 取消先关多选模式 → 再取消回分类 → 再取消关闭页面
	page.toggle_multi_mode()
	check("nav.multi_on", page.multi_mode and page.mode == "list")
	page.cancel()
	check("cancel.multi_off_stays_list", not page.multi_mode and page.mode == "list" and closed_count[0] == 0)

	# 勾选一件 → 打开确认框 → 取消回列表（保留已选）→ 再取消回分类 → 再取消关闭
	page.toggle_select_item(page.data[0])
	page.open_batch_confirm()
	check("nav.confirm_open", page.mode == "confirm" and page.confirm_overlay.visible)
	page.cancel()
	check("cancel.confirm_to_list_keeps_sel", page.mode == "list" and not page.confirm_overlay.visible and page.selected_count() == 1)
	page.cancel()
	check("cancel.list_to_category", page.mode == "category" and closed_count[0] == 0)
	page.cancel()
	check("cancel.category_closes", closed_count[0] == 1)

	page.queue_free()
	await frames()


## 6. 宠物分类（隐藏部位/品质筛选，保留原有功能，全选跳过出战）+ 单件存取老操作习惯
func _test_pet_category_and_single_compat() -> void:
	_fresh_store()
	var s := _new_xiyou_state()
	var g1 := _make_gear(s, "weapon", 2, "老习惯剑", 2, 10)
	var g2 := _make_gear(s, "weapon", 3, "老习惯棒", 2, 10)
	s.pets = {"list": [_pet(1, "A"), _pet(2, "B"), _pet(3, "C")], "war": 1, "team_a": 0}

	var page := XStarWarehouseScene.new()
	page.save_mode = true
	add_child(page)
	await frames(2)

	# 单件存取老习惯：未勾选时按 ok() 直接进列表、再按 ok() 直接存一件，不弹确认框
	page.ok()
	page.ok()
	check("compat.single_deposit_direct", page.mode == "list" and not page.confirm_overlay.visible and s.gear.size() == 1 and XStarWarehouse.gear().size() == 1)

	# 切到宠物分类：部位和品质筛选按钮必须隐藏
	page.cancel()
	page._move(1, 0, true)
	check("pet.hides_slot_and_quality", page.category == 1 and not page.slot_btn.visible and not page.quality_btn.visible)

	# 宠物全选：跳过出战宠物（index 1）
	page.toggle_select_all_filtered()
	check("pet.select_all_skips_war", page.selected_count() == 2 and not page.is_selected(s.pets.list[1]))
	var rp := page.execute_batch()
	check("pet.batch_deposit_ok", int(rp.ok) == 2 and int(rp.fail) == 0 and XPets.list(s).size() == 1 and int(XPets.war_pet(s).enemy) == 2 and XStarWarehouse.pets().size() == 2)
	page.queue_free()
	await frames()


## 7. 天启篇 XSkinStarWarehousePage 与回退开关 ENHANCED=false 不受影响
func _test_tianqi_and_rollback_unchanged() -> void:
	_fresh_store()
	var s := _new_xiyou_state()
	_make_gear(s, "weapon", 2, "测试剑", 4, 20)

	# 回退开关
	XStarWarehouseScene.ENHANCED = false
	var rb := XStarWarehouseScene.new()
	add_child(rb)
	await frames(2)
	check("rollback.enhanced_false", not rb._enhanced() and rb.tool_win == null and rb.list_win.position == XStarWarehouseScene.LIST_RECT.position and rb.list_rows() == XStarWarehouseScene.ROWS)
	rb.queue_free()
	await frames()
	XStarWarehouseScene.ENHANCED = true

	# 天启篇存档
	s.flags["tianqi"] = {"rules": 1, "difficulty": "jianxian"}
	var tq := XStarWarehouseScene.new()
	add_child(tq)
	await frames(2)
	check("tianqi.skin_unchanged", tq.skin != null and not tq._enhanced() and tq.tool_win == null and not tq.list_win.visible)
	tq.queue_free()
	await frames()


## 7B. T809 接缝融合：见面礼拒存与原因提示、商店圣诞件可存、启封档拒取圣诞件
func _test_t809_seam_integration() -> void:
	_fresh_store()
	var s := _new_xiyou_state()
	var normal := _make_gear(s, "weapon", 2, "普通铁剑", 2, 10)
	var shop_hat := XXmasGear.create(s, "armor", 8201)
	s.gear.append(shop_hat)
	var gift_hat := XXmasGear.create(s, "armor", 8201)
	XXmasGear.mark_welcome_gift(gift_hat)
	s.gear.append(gift_hat)
	var worn_xmas := XXmasGear.create(s, "armor", 8201)
	s.actors[1].equips[2] = worn_xmas

	check("seam.can_deposit_rules",
		XStarWarehouse.can_deposit_gear(s, normal)
		and XStarWarehouse.can_deposit_gear(s, shop_hat)
		and not XStarWarehouse.can_deposit_gear(s, gift_hat)
		and not XStarWarehouse.can_deposit_gear(s, worn_xmas))

	var page := XStarWarehouseScene.new()
	page.save_mode = true
	add_child(page)
	await frames(2)

	# 单独勾选见面礼：被拒并给出 deposit_block_reason 的明确提示
	var toast_before := XToast.shown.size()
	check("seam.select_welcome_gift_blocked", not page.toggle_select_item(gift_hat) and not page.is_selected(gift_hat))
	var toasts := XToast.shown.slice(toast_before)
	check("seam.select_welcome_gift_reason", toasts.has(XStarWarehouse.WELCOME_GIFT_BLOCKED), toasts)

	# 全选当前：跳过见面礼，选中商店圣诞帽与普通铁剑
	page.toggle_select_all_filtered()
	check("seam.select_all_skips_gift_keeps_shop_xmas",
		page.is_selected(normal) and page.is_selected(shop_hat) and not page.is_selected(gift_hat))
	var dep := page.execute_batch()
	check("seam.batch_deposit_ok", int(dep.ok) == 2 and int(dep.fail) == 0 and s.gear.has(gift_hat)
		and XStarWarehouse.gear().any(func(e): return is_same(e, shop_hat)))
	page.queue_free()
	await frames()

	# 启封档：can_withdraw_gear 对仓库里的圣诞装备必须返回 false
	var tq := XState.new_game_blank()
	tq.flags["tianqi"] = {"rules": 1, "difficulty": "jianxian"}
	XState.current = tq
	check("seam.tianqi_cannot_withdraw_xmas",
		not XStarWarehouse.can_withdraw_gear(tq, shop_hat) and XStarWarehouse.can_withdraw_gear(tq, normal))


func _parse_key(code: Key, unicode := 0) -> void:
	var down := InputEventKey.new()
	down.keycode = code
	down.physical_keycode = code
	down.unicode = unicode
	down.pressed = true
	Input.parse_input_event(down)
	await frames(2)
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.unicode = unicode
	up.pressed = false
	Input.parse_input_event(up)
	await frames(2)


func _parse_joy_btn(btn: JoyButton) -> void:
	var down := InputEventJoypadButton.new()
	down.button_index = btn
	down.pressed = true
	Input.parse_input_event(down)
	await frames(2)
	var up := InputEventJoypadButton.new()
	up.button_index = btn
	up.pressed = false
	Input.parse_input_event(up)
	await frames(2)


## 7C. 真实事件测试：P3-1 手柄 X 勾选、P3-2 搜索框打 x/k 不中断、P3-3 搜索后取消光标不落出列表
func _test_gamepad_x_and_xk_typing_and_cursor_clamp() -> void:
	_fresh_store()
	XKeyMap.apply()
	var s := _new_xiyou_state()
	for i in range(60):
		var nm := "孤品青锋剑" if i == 2 else ("普通铁剑%02d" % i)
		_make_gear(s, "weapon", 2, nm, 2, 10)

	# 挂载真实 XKeyRepeat（复现手柄 X → KEY_SHIFT 转换链路）
	var rep := XKeyRepeat.new()
	add_child(rep)
	var page := XStarWarehouseScene.new()
	page.save_mode = true
	add_child(page)
	await frames(3)

	# P3-1：真实手柄 X 勾选与取消勾选
	page.ok()
	check("pad_x.in_list", page.mode == "list" and page.index == 0)
	await _parse_joy_btn(JOY_BUTTON_X)
	check("pad_x.selects_item", page.selected_count() == 1 and page.is_selected(page.data[0]), [page.selected_count(), page.index])
	await _parse_joy_btn(JOY_BUTTON_X)
	check("pad_x.unselects_item", page.selected_count() == 0, page.selected_count())

	# P3-3 + P3-2 联合：先停在第 51 件 → 进搜索框 → 走真实按键输入 k、x、a（不中断编辑）→ 再搜孤品青锋 → Esc 回列表
	page._select(51)
	check("clamp.cursor_at_51", page.index == 51 and page.top > 0, [page.index, page.top])
	page._enter_search("list")
	await frames(2)
	check("xk.editing_start", page.mode == "search" and page.search_edit.has_focus() and page.search_edit.is_editing())
	await _parse_key(KEY_K, ord("k"))
	await _parse_key(KEY_X, ord("x"))
	await _parse_key(KEY_A, ord("a"))
	check("xk.typing_uninterrupted",
		page.search_edit.text == "kxa" and page.search_query == "kxa"
		and page.mode == "search" and page.search_edit.has_focus() and page.search_edit.is_editing(),
		[page.search_edit.text, page.search_query, page.mode, page.search_edit.has_focus(), page.search_edit.is_editing()])

	# 改成搜「孤品青锋」（只剩 1 件）再按真实 Esc 取消回列表
	page.search_edit.text = "孤品青锋"
	page._on_search_text_changed("孤品青锋")
	await frames(2)
	check("clamp.filtered_to_1", page.data.size() == 1, page.data.size())
	await _parse_key(KEY_ESCAPE, 0)
	check("clamp.escape_back_in_bounds", page.mode == "list" and page.index == 0 and page.top == 0, [page.mode, page.index, page.top])
	await _parse_key(KEY_UP, 0)
	check("clamp.up_key_stays_valid", page.mode == "list" and page.index == 0 and page.top == 0, [page.mode, page.index, page.top])

	page.queue_free()
	rep.queue_free()
	await frames(2)


## 7D. P3-4 / P3-5：UI 分帧批量处理中提示＋输入锁定防连点＋连按确定不多存＋JSON 片段缓存等价性
func _test_async_batch_busy_and_double_accept_guard() -> void:
	_fresh_store()
	var s := _new_xiyou_state()
	var all_items := []
	for i in range(25):
		all_items.append(_make_gear(s, "weapon" if i % 2 == 0 else "armor", 2 if i % 2 == 0 else 4, "批量测试件%02d" % i, 4, 30))
	var dep := XStarWarehouse.deposit_gear_batch(s, all_items)
	check("async.setup_deposit_25", int(dep.ok) == 25 and XStarWarehouse.gear().size() == 25)

	# 校验缓存模式与关闭缓存模式写出的仓库文件结构等价
	var cached_parsed = JSON.parse_string(XSaveSeal.read_text(XStarWarehouse.path()))
	XStarWarehouse.BATCH_SAVE_JSON_CACHE = false
	XStarWarehouse._save()
	var plain_parsed = JSON.parse_string(XSaveSeal.read_text(XStarWarehouse.path()))
	XStarWarehouse.BATCH_SAVE_JSON_CACHE = true
	check("async.json_cache_equivalent", cached_parsed == plain_parsed)

	# 打开取出画面全选 → 打开确认窗 → 按确定启动分帧批量取出
	var load := XStarWarehouseScene.new()
	load.save_mode = false
	add_child(load)
	await frames(2)
	load.ok()
	load.toggle_select_all_filtered()
	load.open_batch_confirm()
	check("async.confirm_visible", load.mode == "confirm" and load.confirm_overlay.visible and load.confirm_btn_row.visible)

	var done_res := []
	load.batch_finished.connect(func(r): done_res.append(r))
	load.ok()
	check("async.busy_state_and_prompt",
		load.is_batch_busy()
		and load.confirm_overlay.visible
		and not load.confirm_btn_row.visible
		and load.confirm_title.text == XStarWarehouseScene.T_BUSY_TAKE_TITLE
		and load.confirm_body.text.contains("处理中"),
		[load.is_batch_busy(), load.confirm_title.text, load.confirm_body.text])

	# 忙碌期间连发确定/取消：全部被拦截，不关闭确认窗也不误操作
	load._input(_action_ev("ui_accept"))
	load._unhandled_input(_action_ev("ui_accept"))
	load._input(_action_ev("ui_cancel"))
	load._unhandled_input(_action_ev("ui_cancel"))
	check("async.busy_blocks_inputs", load.is_batch_busy() and load.confirm_overlay.visible)

	for _step in range(180):
		if not load.is_batch_busy():
			break
		await frames(1)
	check("async.withdraw_25_finished",
		not load.is_batch_busy()
		and done_res.size() == 1
		and int(done_res[0].ok) == 25
		and int(done_res[0].fail) == 0
		and s.gear.size() == 25
		and XStarWarehouse.gear().is_empty()
		and XStarWarehouse._pending.size() == 25
		and not load.confirm_overlay.visible
		and load.confirm_btn_row.visible,
		[load.is_batch_busy(), done_res, s.gear.size(), XStarWarehouse._pending.size()])
	load.queue_free()
	await frames(2)

	# P3-5：确认时连按两下确定，不能多存一件没选的装备
	_fresh_store()
	var s2 := _new_xiyou_state()
	var five := []
	for i in range(5):
		five.append(_make_gear(s2, "weapon", 2, "连按件%d" % i, 2, 10))
	var page := XStarWarehouseScene.new()
	page.save_mode = true
	add_child(page)
	await frames(2)
	page.ok()
	for i in range(3):
		page.toggle_select_item(five[i])
	page.open_batch_confirm()
	page.ok()
	for _step in range(60):
		if not page.is_batch_busy():
			break
		await frames(1)
	# 刚结束立刻再发一次 ui_accept（模拟连按两下确定）
	page._unhandled_input(_action_ev("ui_accept"))
	await frames(2)
	check("guard.double_accept_no_extra_deposit",
		XStarWarehouse.gear().size() == 3 and s2.gear.size() == 2,
		[XStarWarehouse.gear().size(), s2.gear.size()])
	page.queue_free()
	await frames(2)


## 8. 实机截图（5 张：存放、取出、筛选中、多选确认、空结果）
func _capture_screenshots() -> void:
	var old_toast := get_tree().root.get_node_or_null("XToast")
	if old_toast != null:
		old_toast.free()
	_fresh_store()
	var s := _new_xiyou_state()
	var items := [
		_make_gear(s, "weapon", 2, "赤霄斩魔剑", 14, 75),
		_make_gear(s, "weapon", 3, "青霜破军枪", 8, 60),
		_make_gear(s, "weapon", 20, "碎星重斧", 6, 50, true),
		_make_gear(s, "weapon", 52, "解放前的斩月", 6, 40, false, true),
		_make_gear(s, "armor", 4, "紫微星冠", 12, 70),
		_make_gear(s, "armor", 2, "太虚玄甲", 8, 65),
		_make_gear(s, "armor", 6, "流云护腿", 4, 45),
		_make_gear(s, "armor", 11, "踏雪战靴", 3, 30),
		_make_gear(s, "armor", 151, "赤霄灵坠", 6, 55),
		_make_gear(s, "armor", 111, "寒冰指环", 4, 35),
		_make_gear(s, "armor", 13, "大罗剑胎", 8, 80),
		_make_gear(s, "armor", 4472, "追风白马", 6, 45),
	]
	s.pets = {"list": [_pet(1), _pet(2)], "war": 0, "team_a": 0}

	# 截图 1：存放画面（进入列表，停在第 0 项，展示工具栏、两列装备、勾选框与说明卡）
	var dep := XStarWarehouseScene.new()
	dep.save_mode = true
	add_child(dep)
	await frames(3)
	dep.ok()
	await shot("01_deposit")

	# 截图 3：筛选中（部位：武器 + 排序：品质，焦点停在工具栏，清晰展示筛选条与全部 4 件武器及「不可存」标记）
	dep.set_filter(1, -1, "", "quality")
	dep.mode = "toolbar"
	dep._toolbar_index = 0
	dep._refresh()
	await shot("03_filtering")

	# 截图 4：多选确认（勾选 3 件装备并弹出批量确认框）
	dep.clear_filters()
	dep.mode = "list"
	dep.toggle_select_item(items[0])
	dep.toggle_select_item(items[1])
	dep.toggle_select_item(items[4])
	dep.open_batch_confirm()
	await shot("04_multi_confirm")

	# 截图 5：空结果（关闭确认框，输入无匹配关键词）
	dep.cancel()
	dep.clear_selection()
	dep.set_filter(1, 6, "无此神兵", "order")
	await shot("05_empty_result")
	dep.queue_free()
	await frames(2)

	# 截图 2：取出画面（先存一批装备到仓库再打开取出画面，进入列表）
	XStarWarehouse.deposit_gear_batch(s, [items[0], items[1], items[2], items[4], items[5], items[8], items[9], items[10]])
	var wd := XStarWarehouseScene.new()
	wd.save_mode = false
	add_child(wd)
	await frames(3)
	wd.ok()
	await shot("02_withdraw")
	wd.queue_free()
	await frames(2)
