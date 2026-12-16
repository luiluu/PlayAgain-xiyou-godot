extends Node
## 【小A·T797·未经审查】圣诞活动 B 卡专项测试：大厅叠加层、在线红袜子、见面礼／圣诞商店、两实例原子合成与天启篇零影响。
## 依据：接口审 B 行、P1-1、P1-2、P1-9、P2-1、P2-5、§3.2、§3.5、§3.6、第五节。
## 覆盖：
## 1. 红袜窗口 23:29／23:30／00:29／00:30 边界、长战斗／主菜单／子页跨 00:30 不漏领、发放失败重试与成功幂等、跨档隔离与存档往返；
## 2. 大厅五阶段显隐（活动前／预告期／圣诞老人期／收尾期／结束后残树）、站位远离异化圈、碰撞阻挡、在图跨段自动刷新、关开关无痕；
## 3. 见面礼（50 级池、占商店限购与历史账、收尾期关闭、冬青棘环防重掷）、圣诞商店（每件限购 1、扣酒、冬青棘环四选一取消零扣、跨天关闭、熟客成就）；
## 4. 两实例原子合成（指定具体实例不扣错件、锁定保护、装备身上拒合、3 条不重复随机混沌神话、不继承父字段、造物／第二件消耗／入包三类失败全回滚、残树常驻合成）；
## 5. 西游 → 启封 → 西游同进程切换天启篇零影响。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const Kit = preload("res://tests/lib/tq_save_kit.gd")
const TIMEOUT_FRAMES := 1200
var _rng_serial := 0

var results: Array = []
var out_dir := ""
var kit: Kit


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	if OS.get_cmdline_user_args().has("--capture-only"):
		_capture.call_deferred()
	else:
		_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))
	return ok


func frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func shot(file_name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw()
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(file_name))


func _new_xiyou_save() -> XState:
	var s := XState.new_game(3, 1, [8, 9, 10])
	_fix_random(s, "xiyou")
	s.set_variable(206, -3000)
	s.map_id = XXmas.LOBBY_MAP_ID
	s.x = 20
	s.y = 17
	XState.current = s
	return s


## T806 R1：新开局的随机主种子每次随机（见面礼抽取、红袜首发种子、灵影模板随机行都从它派生），曾致本专项偶发失败／卡住；
## 测试存档按建档次序派生固定主种子，整份专项每次走同一条路径（档身份用 orb_seed，不受影响）
func _fix_random(s: XState, tag: String) -> void:
	_rng_serial += 1
	s.random_master = XRandomStream.derive("t806_r1_lobby", "%s:%d" % [tag, _rng_serial])
	s._equipment_random = null
	s._world_random = null


func _new_tianqi_save() -> XState:
	var s := XState.new_game(3, 1, [8, 9, 10])
	_fix_random(s, "tianqi")
	s.flags["tianqi"] = {"rules": 1}
	s.map_id = XXmas.LOBBY_MAP_ID
	s.x = 20
	s.y = 17
	XState.current = s
	return s


func _open_lobby(date_or_now: String, x := 20, y := 17, tianqi := false, use_now := false) -> XMapScene:
	XXmas.reset_clock_overrides()
	if use_now:
		XXmas.NOW_OVERRIDE = date_or_now
	else:
		XXmas.TODAY_OVERRIDE = date_or_now
	XXmasRecords.reload_lobby_map()
	if tianqi:
		_new_tianqi_save()
	else:
		_new_xiyou_save()
	XState.current.x = x
	XState.current.y = y
	var map := XMapScene.new()
	add_child(map)
	for i in range(TIMEOUT_FRAMES):
		await frames(1)
		if map.player != null and not map.busy and map.map_id == XXmas.LOBBY_MAP_ID:
			break
	await frames(2)
	return map


func _close_map(map: XMapScene) -> void:
	if map != null and is_instance_valid(map):
		map.queue_free()
	await frames(2)


func _ev(map: XMapScene, ev_id: int) -> MVEvent:
	for e in map.events:
		if is_instance_valid(e) and e.event_id == ev_id:
			return e
	return null


func _ev_ids(map: XMapScene) -> Array:
	var out: Array = []
	for e in map.events:
		if is_instance_valid(e):
			out.append(e.event_id)
	return out


func _talk(map: XMapScene, ev_id: int, answers: Array = []) -> Array:
	var e := _ev(map, ev_id)
	if e == null:
		return []
	map.player.locate(e.grid.x, e.grid.y + 1)
	map.player.direction = 8
	XMessageBox.transcript.clear()
	XMessageBox.auto_answers = answers.duplicate()
	await map._on_action()
	await frames(2)
	return XMessageBox.transcript.duplicate()


func _join(lines: Array) -> String:
	return "\n".join(PackedStringArray(lines.map(func(v): return str(v))))


func _make_test_mount(s: XState, base_id: int, tag: String, locked := true) -> Dictionary:
	var item := {
		"id": base_id,
		"kind": "armor",
		"base": float(base_id),
		"_xmas": true,
		"name": ("圣冬麋鹿王" if base_id == XXmas.ARMOR_MOUNT_ELK_KING else "圣诞老人的雪橇"),
		"baseName": ("圣冬麋鹿王" if base_id == XXmas.ARMOR_MOUNT_ELK_KING else "圣诞老人的雪橇"),
		"description": "测试父坐骑 " + tag,
		"iconIndex": 0,
		"price": 0,
		"params": [100, 0, 50, 50, 50, 50, 50, 0],
		"traits": [],
		"note": "<PushDct>\n<xmas_parent_tag:" + tag + ">",
		"meta": {"quality": 8, "ici": 8, XXmas.PUSH_DCT: true, "parent_secret": tag},
		"yep": {},
		"etypeId": 16,
		"atypeId": 11,
		"affixIds": [{"table": "Armors", "id": 99999, "kind": "prefix", "parent_tag": tag}],
		"upgradeSlots": 2,
		"originalUpgradeSlots": 6,
		"boostCount": 4,
		"upgrades": ["parent_inlay_" + tag],
		"equipment": {"slots": 6, "slotVariance": 0, "variance": 0, "affixes": [], "suits": []},
		"parent_gift_rain": true,
		"parent_winter_pressure": true,
	}
	if locked:
		XItemMarks.toggle_lock(s, item)
	s.register_gear(item)
	s.gear.append(item)
	return item


func _stocking_count(s: XState) -> int:
	return s.gear.filter(func(g): return XXmas.is_stocking(g)).size()


func _capture() -> void:
	TestEnv.isolate("xiyou_xmas_lobby_capture")
	XMessageBox.auto = true
	XGuide.MILESTONE_ENABLED = false
	XFest.ENABLED = false
	XFestLobby.ENABLED = false
	XRift.STAGE2 = false
	XLobbyCorruption.STAGE_OVERRIDE = 1
	XXmas.ENABLED = true
	XXmasLobby.ENABLED = true
	for item in [
		["2026-12-20", "xmas_lobby_pre_santa.png"],
		["2026-12-24", "xmas_lobby_santa.png"],
		["2027-01-06", "xmas_lobby_ended_stump.png"],
	]:
		var m := await _open_lobby(str(item[0]), 20, 17, false, false)
		var toast_layer := get_tree().root.get_node_or_null("XToast")
		if toast_layer != null:
			toast_layer.visible = false
		await frames(12)
		await shot(str(item[1]))
		await _close_map(m)
	XXmas.reset_clock_overrides()
	get_tree().quit()


func _run() -> void:
	TestEnv.isolate("xiyou_xmas_lobby")
	XMessageBox.auto = true
	XGuide.MILESTONE_ENABLED = false
	XFest.ENABLED = false
	XFestLobby.ENABLED = false
	XRift.STAGE2 = false
	XRift.clear_cache()
	XLobbyCorruption.STAGE_OVERRIDE = 1
	XXmas.ENABLED = true
	XXmasLobby.ENABLED = true
	XXmasShop.reset_test_hooks()
	XXmasClock.reset_test_hooks()
	XXmasLobby.TRIAL_CLASS = "NoSuchXmasTrial"
	XXmasClock.PERSIST_ON_QUALIFY = true

	await _test_stocking_boundaries_and_long_states()
	await _test_stocking_reload_persistence_and_isolation()
	await _test_stocking_ledger_auto_order_and_corruption()
	await _test_lobby_phases_and_in_map_rollover()
	await _test_santa_craft_midnight_rollover()
	await _test_stage4_lobby_coexistence()
	await _test_welcome_gift_and_shop()
	await _test_atomic_mount_craft_and_rollback()
	await _test_tianqi_zero_impact_switch()

	# 清理全局测试态
	XXmasShop.reset_test_hooks()
	XXmasClock.reset_test_hooks()
	XXmas.reset_clock_overrides()
	XXmas.ENABLED = true
	XXmasLobby.ENABLED = true
	XXmasLobby.TRIAL_CLASS = "XXmasTrial"
	XXmasClock.PERSIST_ON_QUALIFY = true
	XFest.ENABLED = true
	XFestLobby.ENABLED = true
	XXmasRecords.reload_lobby_map()

	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ==== 1. 红袜子窗口边界、长战／菜单／子页跨 00:30 不漏领、重试幂等与跨档隔离 ====

func _test_stocking_boundaries_and_long_states() -> void:
	var ach_events: Array = []
	XXmasShop._ach_listener_override = func(_s, key, payload): ach_events.append({"key": key, "payload": payload})

	# 1.1 23:29:59（窗前）：不得资格、不建 flags
	var m := await _open_lobby("2026-12-24 23:29:59", 20, 17, false, true)
	var s1 := XState.current
	check("sock.2329.not_eligible", not XXmasClock.stocking_eligible(s1) and not XXmas.has_data(s1) and _stocking_count(s1) == 0)

	# 1.2 23:30:00（窗首闭边界）：立即取样并空闲发红袜
	XXmas.NOW_OVERRIDE = "2026-12-24 23:30:00"
	await frames(2)
	check("sock.2330.delivered", XXmasClock.stocking_eligible(s1) and XXmasClock.stocking_delivered(s1) and _stocking_count(s1) == 1,
		[XXmasClock.stocking_eligible(s1), XXmasClock.stocking_delivered(s1), _stocking_count(s1)])
	var sock_item: Dictionary = s1.gear.filter(func(g): return XXmas.is_stocking(g))[0]
	check("sock.2330.binding_and_lock", XXmasGear.is_bound(sock_item) and not XStarWarehouse.push_dct(sock_item) and int(sock_item.get("price", -1)) == 0 and XItemMarks.is_locked(s1, sock_item))
	check("sock.2330.vigil_ach_and_history", XXmas.has_history(s1, "special", "stocking") and ach_events.any(func(e): return str(e.key) == "vigil"))
	check("sock.2330.toast_shown", m.toasts.any(func(t): return str(t).contains("红袜子")), m.toasts)
	await _close_map(m)

	# 1.3 00:29:59（窗尾内）：新档可得资格并落奖
	var m2 := await _open_lobby("2026-12-25 00:29:59", 20, 17, false, true)
	var s2 := XState.current
	check("sock.0029.delivered", XXmasClock.stocking_delivered(s2) and _stocking_count(s2) == 1)
	await _close_map(m2)

	# 1.4 00:30:00（窗尾开边界）：新档不得资格、不建 flags
	var m3 := await _open_lobby("2026-12-25 00:30:00", 20, 17, false, true)
	var s3 := XState.current
	check("sock.0030.excluded", not XXmasClock.stocking_eligible(s3) and not XXmas.has_data(s3) and _stocking_count(s3) == 0)
	await _close_map(m3)

	# 1.5 长战斗跨过 00:30：23:25 开战，chars 被禁用，23:45 战中取样，00:45 战毕回图照常补发
	var mb := await _open_lobby("2026-12-24 23:25:00", 20, 17, false, true)
	var sb := XState.current
	mb._in_battle = true
	mb._battle_active = true
	mb.chars.process_mode = Node.PROCESS_MODE_DISABLED
	XXmas.NOW_OVERRIDE = "2026-12-24 23:45:00"
	await frames(3)
	check("sock.long_battle.sampled_in_battle", XXmasClock.stocking_eligible(sb) and not XXmasClock.stocking_delivered(sb) and _stocking_count(sb) == 0,
		[XXmasClock.stocking_eligible(sb), XXmasClock.stocking_delivered(sb), _stocking_count(sb)])
	# 战斗跨过 00:30 到 00:45 才结束
	XXmas.NOW_OVERRIDE = "2026-12-25 00:45:00"
	await frames(2)
	check("sock.long_battle.still_held_until_end", _stocking_count(sb) == 0)
	mb._in_battle = false
	mb._battle_active = false
	mb.chars.process_mode = Node.PROCESS_MODE_INHERIT
	await frames(3)
	check("sock.long_battle.delivered_after_0030", XXmasClock.stocking_delivered(sb) and _stocking_count(sb) == 1)
	await _close_map(mb)

	# 1.6 菜单跨过 00:30：23:20 开菜单，00:15 菜单内取样，00:50 关菜单回图补发
	var mm := await _open_lobby("2026-12-24 23:20:00", 20, 17, false, true)
	var sm := XState.current
	mm._menu_open = true
	XXmas.NOW_OVERRIDE = "2026-12-25 00:15:00"
	await frames(3)
	check("sock.menu.sampled_in_menu", XXmasClock.stocking_eligible(sm) and not XXmasClock.stocking_delivered(sm) and _stocking_count(sm) == 0)
	XXmas.NOW_OVERRIDE = "2026-12-25 00:50:00"
	mm._menu_open = false
	await frames(3)
	check("sock.menu.delivered_after_0030", XXmasClock.stocking_delivered(sm) and _stocking_count(sm) == 1)
	await _close_map(mm)

	# 1.7 发放失败可重试、成功后重试绝不重送
	var mr := await _open_lobby("2026-12-24 23:40:00", 20, 17, false, true)
	var sr := XState.current
	await _close_map(mr)
	# 用新档专门测试失败→重试→幂等
	var mr2 := await _open_lobby("2026-12-24 23:20:00", 20, 17, false, true)
	var sr2 := XState.current
	XXmasShop._gear_creator_override = func(_s, _k, _b, _o): return {}  # 强制首次发放失败
	XXmas.NOW_OVERRIDE = "2026-12-24 23:40:00"
	await frames(2)
	check("sock.retry.fail_keeps_eligible", XXmasClock.stocking_eligible(sr2) and not XXmasClock.stocking_delivered(sr2) and _stocking_count(sr2) == 0)
	XXmasShop._gear_creator_override = Callable()
	XXmas.NOW_OVERRIDE = "2026-12-25 01:00:00"  # 窗外重试仍能发
	await frames(2)
	check("sock.retry.succeeds_once", XXmasClock.stocking_delivered(sr2) and _stocking_count(sr2) == 1)
	var dup_try := XXmasClock.try_deliver(mr2, sr2)
	check("sock.retry.no_double_send", not bool(dup_try.ok) and str(dup_try.why) == "already_delivered" and _stocking_count(sr2) == 1)
	await _close_map(mr2)

	# 1.8 跨档隔离与存档往返：档 A 在菜单取资格并保存；切到档 B（西游）和档 C（天启）均不串奖；读回 A 档照常补发
	var mx := await _open_lobby("2026-12-24 23:20:00", 20, 17, false, true)
	var save_a := XState.current
	mx._menu_open = true
	XXmas.NOW_OVERRIDE = "2026-12-24 23:50:00"
	await frames(2)
	check("sock.cross_save.a_qualified", XXmasClock.stocking_eligible(save_a) and not XXmasClock.stocking_delivered(save_a))
	var save_a_dict := save_a.to_dict()
	# 切到西游档 B（时间已过 00:30），放开空闲
	var save_b := _new_xiyou_save()
	XXmas.NOW_OVERRIDE = "2026-12-25 00:40:00"
	mx._menu_open = false
	await frames(3)
	check("sock.cross_save.b_unaffected", not XXmasClock.stocking_eligible(save_b) and not XXmas.has_data(save_b) and _stocking_count(save_b) == 0)
	# 切到天启档 C（时间调回窗口内 23:55）
	var save_c := _new_tianqi_save()
	XXmas.NOW_OVERRIDE = "2026-12-24 23:55:00"
	await frames(3)
	check("sock.cross_save.tianqi_zero", not XXmasClock.stocking_eligible(save_c) and not save_c.flags.has(XXmas.FLAG_KEY) and _stocking_count(save_c) == 0)
	# 读回 A 档（时间在窗外 01:10）→ A 档补发红袜
	var save_a_reloaded := XState.from_dict(save_a_dict)
	XState.current = save_a_reloaded
	XXmas.NOW_OVERRIDE = "2026-12-25 01:10:00"
	await frames(3)
	check("sock.cross_save.a_reloaded_delivered", XXmasClock.stocking_delivered(save_a_reloaded) and _stocking_count(save_a_reloaded) == 1)
	await _close_map(mx)

	XXmasShop._ach_listener_override = Callable()


# ==== 1B. 红袜子按档持久化（R1 P2-1）：菜单／战斗中记资格不写中间态、窗外重进仍发、另一档不发、重复重进只发一次、写盘失败补存重试 ====

func _open_loaded_lobby(slot: int, now_text: String) -> XMapScene:
	XXmas.reset_clock_overrides()
	XXmas.NOW_OVERRIDE = now_text
	XXmasRecords.reload_lobby_map()
	var ok := XSave.load_slot(slot)
	check("sock_persist.load_slot_%d_%s" % [slot, now_text], ok)
	var map := XMapScene.new()
	add_child(map)
	for i in range(TIMEOUT_FRAMES):
		await frames(1)
		if map.player != null and not map.busy and map.map_id == XXmas.LOBBY_MAP_ID:
			break
	await frames(2)
	return map


func _test_stocking_reload_persistence_and_isolation() -> void:
	var counters := {"vigil": 0, "writes": 0}
	XXmasShop._ach_listener_override = func(_s, key, _payload):
		if str(key) == "vigil":
			counters.vigil = int(counters.vigil) + 1
	XXmasClock.reset_test_hooks()
	XXmasClock.PERSIST_ON_QUALIFY = true

	# 1.9 23:29 存两份独立西游档（slot 1 档 A、slot 2 档 B），开菜单跨 23:30:01 后不存盘退出，00:31 读回验证
	XXmas.reset_clock_overrides()
	XXmas.NOW_OVERRIDE = "2026-12-24 23:29:00"
	var sa := _new_xiyou_save()
	sa.gold = 1234
	var save_a_ok := XSave.save(1)
	var sb := _new_xiyou_save()
	sb.gold = 5678
	var save_b_ok := XSave.save(2)
	check("sock_persist.setup_two_slots", save_a_ok and save_b_ok and XXmasClock.save_identity(sa) != XXmasClock.save_identity(sb))

	# 读 slot 1 进大厅，开菜单并修改未存盘内存态，跨到 23:30:01
	var ma := await _open_loaded_lobby(1, "2026-12-24 23:29:30")
	var sa_live := XState.current
	ma._menu_open = true
	sa_live.gold = 99999  # 模拟菜单期间未保存的内存改动，不得写进 save_1
	XXmas.NOW_OVERRIDE = "2026-12-24 23:30:01"
	await frames(3)
	check("sock_persist.menu.qualified_in_mem_and_ledger", XXmasClock.stocking_pending(sa_live)
		and _stocking_count(sa_live) == 0 and FileAccess.file_exists(XXmasClock.ledger_path()))
	# 不手动保存直接关地图，并清空账本内存缓存模拟进程重启
	await _close_map(ma)
	XXmasClock.reload_ledger()

	# 00:31（窗口外）先读另一档 slot 2（档 B）→ 绝不发红袜、绝不建 flags
	XXmas.NOW_OVERRIDE = "2026-12-25 00:31:00"
	var load_b := XSave.load_slot(2)
	check("sock_persist.other_slot_not_eligible", load_b and not XXmasClock.stocking_eligible(XState.current)
		and not XXmasClock.stocking_pending(XState.current) and not XXmas.has_data(XState.current))
	var mb := await _open_loaded_lobby(2, "2026-12-25 00:31:00")
	check("sock_persist.other_slot_no_delivery", not XXmasClock.stocking_eligible(XState.current)
		and not XXmas.has_data(XState.current) and _stocking_count(XState.current) == 0 and int(counters.vigil) == 0)
	await _close_map(mb)

	# 00:31 读回本档 slot 1（档 A）：读档当下待领为真、未写菜单中间态（gold 仍 1234），进地图立即补发
	XXmasClock.reload_ledger()
	var load_a1 := XSave.load_slot(1)
	check("sock_persist.reload_a_pending_before_map", load_a1 and XState.current.gold == 1234
		and XXmasClock.stocking_eligible(XState.current) and XXmasClock.stocking_pending(XState.current))
	var ma_re1 := await _open_loaded_lobby(1, "2026-12-25 00:31:00")
	check("sock_persist.reload_a_delivered_once", XXmasClock.stocking_delivered(XState.current)
		and not XXmasClock.stocking_pending(XState.current) and _stocking_count(XState.current) == 1 and int(counters.vigil) == 1)
	var orig_sock_iid := str(XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0].get("instanceId", ""))
	# R2 P2-1：发奖后不存档退出 → 清账本缓存 → 冷读发奖前旧档（slot 1）→ 读档当下即恢复这同一件红袜与领讫状态（绝不丢件、不写菜单中间态）
	await _close_map(ma_re1)
	XXmasClock.reload_ledger()
	XXmas.NOW_OVERRIDE = "2026-12-25 00:35:00"
	var load_a2 := XSave.load_slot(1)
	var recovered_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
	check("sock_persist.unsaved_cold_load_recovers_item", load_a2
		and XState.current.gold == 1234
		and recovered_socks.size() == 1
		and str(recovered_socks[0].get("instanceId", "")) == orig_sock_iid
		and XXmasGear.is_bound(recovered_socks[0]) and not XStarWarehouse.push_dct(recovered_socks[0])
		and int(recovered_socks[0].get("price", -1)) == 0
		and XItemMarks.is_locked(XState.current, recovered_socks[0])
		and XXmasClock.stocking_delivered(XState.current)
		and not XXmasClock.stocking_pending(XState.current)
		and XXmas.has_history(XState.current, "special", "stocking"),
		[load_a2, XState.current.gold, recovered_socks.size(), XXmasClock.stocking_delivered(XState.current), XXmasClock.stocking_pending(XState.current)])
	# T806 R1 P2：冷读补回红袜时同时补登本档「守岁」（全局称号早已解锁，本档成就不能永久漏记）；补登不走商店事件、不重复发奖
	check("sock_persist.cold_restore_registers_vigil", XAchievement.party_has(XState.current, XXmas.ACH_VIGIL)
		and XXmas.has_history(XState.current, "ach_paid", "vigil") and int(counters.vigil) == 1,
		[XAchievement.party_has(XState.current, XXmas.ACH_VIGIL), XXmas.has_history(XState.current, "ach_paid", "vigil"), int(counters.vigil)])
	# 冷读后进大厅：已有 1 件且已记领讫，绝不重复发第二件，任何时点本档最多一件
	var ma_re2 := await _open_loaded_lobby(1, "2026-12-25 00:35:00")
	check("sock_persist.unsaved_reentry_exact_one", XXmasClock.stocking_delivered(XState.current)
		and not XXmasClock.stocking_pending(XState.current) and _stocking_count(XState.current) == 1 and int(counters.vigil) == 1,
		[XXmasClock.stocking_delivered(XState.current), XXmasClock.stocking_pending(XState.current), _stocking_count(XState.current), int(counters.vigil)])
	var dup_after_recover := XXmasClock.try_deliver(ma_re2, XState.current)
	check("sock_persist.unsaved_reentry_no_double", not bool(dup_after_recover.ok)
		and str(dup_after_recover.why) == "already_delivered" and _stocking_count(XState.current) == 1)
	# 再次不存档退出、清缓存、第三次重进旧档 → 仍有且仅有 1 件，绝不叠加成 2 件
	await _close_map(ma_re2)
	XXmasClock.reload_ledger()
	var ma_re3 := await _open_loaded_lobby(1, "2026-12-25 00:38:00")
	check("sock_persist.repeat_unsaved_still_one", XXmasClock.stocking_delivered(XState.current)
		and not XXmasClock.stocking_pending(XState.current) and _stocking_count(XState.current) == 1 and int(counters.vigil) == 1)
	# 这次正常存档落盘后再退出重进 → 快照保留但档内已有同实例号红袜，重进仍有且仅有 1 件，绝不重发
	check("sock_persist.save_after_recover", XSave.save(1))
	await _close_map(ma_re3)
	XXmasClock.reload_ledger()
	var ma_re4 := await _open_loaded_lobby(1, "2026-12-25 00:42:00")
	check("sock_persist.saved_after_recover_still_one", XXmasClock.stocking_delivered(XState.current)
		and not XXmasClock.stocking_pending(XState.current) and _stocking_count(XState.current) == 1 and int(counters.vigil) == 1
		and XAchievement.party_has(XState.current, XXmas.ACH_VIGIL))
	await _close_map(ma_re4)
	# T806 R1 P2：已带袜但缺本档「守岁」的旧档（R1 前冷读补发落盘的档）→ 读档补登一次，ach_paid 只一条，再读不重复
	var vigil_gold := XState.current.gold
	XState.current.achievements.erase(str(XXmas.ACH_VIGIL))
	var vigil_hist = XXmas.peek_section(XState.current, "history", null)
	if vigil_hist is Dictionary and vigil_hist.get("ach_paid") is Array:
		(vigil_hist["ach_paid"] as Array).erase("vigil")
	check("sock_persist.old_save_missing_vigil_prepared", not XAchievement.party_has(XState.current, XXmas.ACH_VIGIL)
		and not XXmas.has_history(XState.current, "ach_paid", "vigil") and XSave.save(1))
	var vigil_fix_load := _r3_cold(1)
	var vigil_paid_rows := (XXmas.peek_section(XState.current, "history", {}).get("ach_paid", []) as Array).filter(func(k): return str(k) == "vigil").size()
	check("sock_persist.old_save_with_sock_backfills_vigil", vigil_fix_load and _stocking_count(XState.current) == 1
		and XAchievement.party_has(XState.current, XXmas.ACH_VIGIL) and vigil_paid_rows == 1
		and XState.current.gold == vigil_gold and int(counters.vigil) == 1,
		[vigil_fix_load, _stocking_count(XState.current), XAchievement.party_has(XState.current, XXmas.ACH_VIGIL), vigil_paid_rows, int(counters.vigil)])
	check("sock_persist.vigil_backfill_saved_then_reload_idempotent", XSave.save(1) and _r3_cold(1)
		and XAchievement.party_has(XState.current, XXmas.ACH_VIGIL)
		and (XXmas.peek_section(XState.current, "history", {}).get("ach_paid", []) as Array).filter(func(k): return str(k) == "vigil").size() == 1
		and _stocking_count(XState.current) == 1 and int(counters.vigil) == 1)

	# 另测已领后存盘（含穿戴在角色身上）与自动存档再重进 → 任何时点本档最多 1 件，绝不重发
	XXmas.NOW_OVERRIDE = "2026-12-24 23:29:00"
	var sd := _new_xiyou_save()
	XSave.save(4)
	var md1 := await _open_loaded_lobby(4, "2026-12-24 23:31:00")
	check("sock_persist.saved_flow.first_deliver", XXmasClock.stocking_delivered(XState.current) and _stocking_count(XState.current) == 1 and int(counters.vigil) == 2)
	# 把红袜子穿在角色 8 神武栏（背包数变 0，但角色身上有 1 件），存盘与自动存档后冷读均不重发
	var sock_d: Dictionary = XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0]
	var a8: XActor = XState.current.actor(8)
	var eq_slot := a8.equip_slots().find(int(sock_d.get("etypeId", 17)))
	var equipped_ok := eq_slot >= 0 and XEquipment.change(XState.current, a8, eq_slot, sock_d)
	check("sock_persist.saved_flow.equip_and_save", equipped_ok and _stocking_count(XState.current) == 0
		and XXmasClock.has_stocking(XState.current) and XSave.save(4) and XSave.save_auto())
	await _close_map(md1)
	XXmasClock.reload_ledger()
	XState.current = null
	var auto_ok := XSave.load_auto()
	check("sock_persist.saved_flow.cold_load_auto_no_dup", auto_ok and _stocking_count(XState.current) == 0
		and XXmasClock.has_stocking(XState.current) and XXmasClock.stocking_delivered(XState.current))
	XSave.remove_auto()
	var md2 := await _open_loaded_lobby(4, "2026-12-25 00:40:00")
	check("sock_persist.saved_flow.reload_once_only", XXmasClock.stocking_delivered(XState.current)
		and _stocking_count(XState.current) == 0 and XXmasClock.has_stocking(XState.current) and int(counters.vigil) == 2)
	await _close_map(md2)

	# 1.10 战斗期间取资格＋瞬时写盘失败补存重试＋绝不写战斗中间态
	XXmas.NOW_OVERRIDE = "2026-12-24 23:29:00"
	var sc := _new_xiyou_save()
	sc.gold = 2222
	var orig_hp: int = sc.actor(8).hp
	XSave.save(3)
	var mc := await _open_loaded_lobby(3, "2026-12-24 23:29:30")
	var sc_live := XState.current
	mc._in_battle = true
	mc._battle_active = true
	mc.chars.process_mode = Node.PROCESS_MODE_DISABLED
	sc_live.gold = 88888
	sc_live.actor(8).hp = maxi(1, orig_hp / 2)  # 战斗中间态 HP 变更
	# 首次取样时模拟账本写盘失败
	XXmasClock._ledger_write_override = func(_p, _t):
		counters.writes = int(counters.writes) + 1
		return false
	XXmas.NOW_OVERRIDE = "2026-12-24 23:35:00"
	await frames(2)
	check("sock_persist.battle.mem_qualified_on_write_fail", XXmasClock.stocking_eligible(sc_live) and int(counters.writes) >= 1 and _stocking_count(sc_live) == 0)
	# 解除写盘失败，即使已跨过 00:30 且仍在战斗中，心跳也应自动补存资格到账本
	XXmasClock._ledger_write_override = Callable()
	XXmas.NOW_OVERRIDE = "2026-12-25 00:32:00"
	await frames(2)
	await _close_map(mc)
	XXmasClock.reload_ledger()
	# 00:45 读回 slot 3：战斗中间态（gold=88888、半血 HP）完全未落盘，但红袜资格保留并空闲补发
	var mc_re := await _open_loaded_lobby(3, "2026-12-25 00:45:00")
	check("sock_persist.battle.no_mid_state_and_delivered", XState.current.gold == 2222
		and XState.current.actor(8).hp == orig_hp
		and XXmasClock.stocking_delivered(XState.current) and _stocking_count(XState.current) == 1 and int(counters.vigil) == 3,
		[XState.current.gold, XState.current.actor(8).hp, orig_hp, _stocking_count(XState.current), int(counters.vigil)])
	await _close_map(mc_re)

	XXmasClock._ledger_write_override = Callable()
	XXmasShop._ach_listener_override = Callable()


# ==== 1C. 红袜账本自动档次序、跨档删自动档、重新生成与坏标量严格校验（R4 P2-1，并入 R2/R3 全部探针与坏快照夹具） ====

func _r3_clean_dir(dir_path: String) -> void:
	var gdir := ProjectSettings.globalize_path(dir_path)
	if not DirAccess.dir_exists_absolute(gdir):
		return
	var da := DirAccess.open(gdir)
	if da == null:
		return
	da.list_dir_begin()
	var name := da.get_next()
	while name != "":
		if name != "." and name != "..":
			var p := gdir.path_join(name)
			if da.current_is_dir():
				DirAccess.remove_absolute(p)
			else:
				DirAccess.remove_absolute(p)
		name = da.get_next()
	da.list_dir_end()


func _r3_new_slot_save(slot: int, tianqi := false) -> XState:
	var s := XState.new_game(3, 1, [8, 9, 10])
	s.set_switch(160 + slot, true)
	_fix_random(s, "r3_slot%d" % slot)  # 红袜首发种子每次相同（词缀有无两种情形另由 r4_regen.amp_seed_* 固定覆盖）
	if tianqi:
		s.flags["tianqi"] = {"rules": 1}
	XState.current = s
	return s


func _r3_read_ledger() -> Dictionary:
	var p := XXmasClock.ledger_path()
	if not FileAccess.file_exists(p):
		return {}
	var data = JSON.parse_string(str(XSaveSeal.read(p).text))
	return data if data is Dictionary else {}


func _r3_put_ledger(text: String) -> void:
	var p := XXmasClock.ledger_path()
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(text)
	f.close()
	XXmasClock.reload_ledger()


func _r3_cold(slot: int) -> bool:
	XState.current = null
	XXmasClock.reload_ledger()
	return XSave.load_slot(slot)


func _r4_json_same(a: Variant, b: Variant) -> bool:
	if (a is int or a is float) and (b is int or b is float):
		return float(a) == float(b)
	if typeof(a) != typeof(b):
		return false
	if a is Dictionary:
		var da: Dictionary = a
		var db: Dictionary = b
		if da.size() != db.size():
			return false
		for k in da:
			if not db.has(k) or not _r4_json_same(da[k], db[k]):
				return false
		return true
	if a is Array:
		var aa: Array = a
		var ab: Array = b
		if aa.size() != ab.size():
			return false
		for i in range(aa.size()):
			if not _r4_json_same(aa[i], ab[i]):
				return false
		return true
	return a == b


func _test_stocking_ledger_auto_order_and_corruption() -> void:
	var prev_dir := XSave.dir_override
	var probe_dir := "user://test_xiyou_xmas_lobby_r3_probe"
	_r3_clean_dir(probe_dir)
	XSave.dir_override = probe_dir
	XXmasClock.reset_test_hooks()
	XXmasClock.PERSIST_ON_QUALIFY = true
	XXmas.reset_clock_overrides()
	XXmas.NOW_OVERRIDE = "2026-12-25 01:00:00"

	# 1. 基线固定档、普通档无账本、空档旁路、天启篇旁路（原 R2 probe 1～4）
	var a := _r3_new_slot_save(1)
	var identity := XXmasClock.save_identity(a)
	a.gold = 101
	check("r3_probe.manual_baseline", XSave.save(1))
	var ordinary := _r3_new_slot_save(2)
	ordinary.gold = 202
	check("r3_probe.missing_ledger_ordinary", XSave.save(2) and _r3_cold(2) and XState.current.gold == 202
		and not XXmas.has_data(XState.current) and not FileAccess.file_exists(XXmasClock.ledger_path()))
	check("r3_probe.empty_slot", not _r3_cold(30) and XXmasClock._ledger_loaded_path == "<unloaded>")
	var tq := _r3_new_slot_save(3, true)
	tq.gold = 303
	check("r3_probe.tianqi_bypasses_ledger", XSave.save(3) and _r3_cold(3) and XState.current.gold == 303
		and XTianqi.active(XState.current) and not XXmas.has_data(XState.current)
		and XXmasClock._ledger_loaded_path == "<unloaded>" and not FileAccess.file_exists(XXmasClock.ledger_path())
		and not XAchievement.party_has(XState.current, XXmas.ACH_VIGIL))

	# 2. 发奖落纯标量账本（不再存整份装备快照），测试自动档存盘失败/成功与旧固定手动档重新生成恢复（原 R2 probe 5～12）
	check("r3_probe.load_for_pending", _r3_cold(1))
	var grant_res := XXmasShop.grant_stocking(XState.current)
	var first: Dictionary = (grant_res.get("item", {}) as Dictionary).duplicate(true)
	var first_iid := str(first.get("instanceId", ""))
	XXmas.set_flag(XState.current, XXmasClock.FLAG_SOCK_ELIGIBLE, true)
	XXmas.set_flag(XState.current, XXmasClock.FLAG_SOCK_DELIVERED, true)
	XXmas.set_flag(XState.current, XXmasClock.FLAG_SOCK_INSTANCE_ID, first_iid)
	check("r3_probe.grant_pending", bool(grant_res.ok) and XXmasClock.sync_persistence(XState.current))

	var pending := _r3_read_ledger()
	var row: Dictionary = pending.get("entries", {}).get(identity, {})
	var base_bytes := FileAccess.get_file_as_string(XSave.path(1))
	check("r3_probe.pending_before_disk_commit", bool(row.get("delivered", false))
		and str(row.get("save_id", "")) == identity
		and str(row.get("instance_id", "")) == first_iid
		and XXmasShop.stocking_seed_of(first) >= 0 and int(row.get("gen_seed", -1)) == XXmasShop.stocking_seed_of(first)
		and not row.has("item") and not row.has("saved"), row)

	XState.current.gold = 909
	XXmasClock._ledger_write_override = func(_path, _text): return false
	check("r3_probe.main_save_ok_when_ledger_confirmation_fails", XSave.save_auto()
		and bool(_r3_read_ledger().entries[identity].get("delivered", false))
		and str(_r3_read_ledger().entries[identity].get("instance_id", "")) == first_iid
		and FileAccess.get_file_as_string(XSave.path(1)) == base_bytes)
	XXmasClock._ledger_write_override = Callable()

	XState.current = null
	XXmasClock.reload_ledger()
	check("r3_probe.cold_auto_keeps_scalar_record", XSave.load_auto() and _stocking_count(XState.current) == 1
		and str(XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0].get("instanceId", "")) == first_iid
		and XState.current.gold == 909
		and bool(_r3_read_ledger().entries[identity].get("delivered", false))
		and str(_r3_read_ledger().entries[identity].get("instance_id", "")) == first_iid
		and not _r3_read_ledger().entries[identity].has("item"))

	# 次序一（经自动档读回后读旧固定档）：旧固定档按标量重新生成同实例号红袜且与正常发放字段完全一致
	var load_after_auto := _r3_cold(1)
	var socks_after_auto := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
	check("r3_probe.same_journey_manual_after_auto_retains_item", load_after_auto and XState.current.gold == 101
		and socks_after_auto.size() == 1
		and str(socks_after_auto[0].get("instanceId", "")) == first_iid
		and _r4_json_same(socks_after_auto[0], first)
		and XXmasClock.stocking_delivered(XState.current),
		[socks_after_auto.size(), XXmasClock.stocking_delivered(XState.current), XSave.exists_auto()])

	# 次序二：另一档 slot 2 手动保存删除自动档，再冷读原固定档 slot 1 仍能重新生成同实例号红袜
	check("r3_probe.other_slot_autofile_removed_by_real_save", _r3_cold(2) and XSave.save(2) and not XSave.exists_auto())
	var load_after_rm := _r3_cold(1)
	var socks_after_rm := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
	check("r3_probe.same_journey_item_survives_autofile_removal", load_after_rm and socks_after_rm.size() == 1
		and str(socks_after_rm[0].get("instanceId", "")) == first_iid
		and _r4_json_same(socks_after_rm[0], first)
		and XXmasClock.stocking_delivered(XState.current),
		[socks_after_rm.size(), XXmasClock.stocking_delivered(XState.current), XSave.exists_auto()])

	# 3. 次序三：只写自动档不读自动档，直接冷读旧固定手动档（原 R2 probe 13～15）
	_r3_put_ledger(JSON.stringify(pending))
	check("r3_probe.cold_before_direct_auto_commit", _r3_cold(1) and _stocking_count(XState.current) == 1)
	check("r3_probe.auto_commit_alone_keeps_scalar_record", XSave.save_auto()
		and bool(_r3_read_ledger().entries[identity].get("delivered", false))
		and str(_r3_read_ledger().entries[identity].get("instance_id", "")) == first_iid
		and not _r3_read_ledger().entries[identity].has("item"))
	check("r3_probe.manual_slot_after_direct_auto_commit_retains_item", _r3_cold(1) and _stocking_count(XState.current) == 1
		and str(XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0].get("instanceId", "")) == first_iid
		and XXmasClock.stocking_delivered(XState.current),
		[_stocking_count(XState.current), XXmasClock.stocking_delivered(XState.current), XSave.exists_auto()])
	XSave.remove_auto()

	# 4. 重放同实例号幂等、活动末日恢复与自动档写盘失败（原 R2 probe 16～18 + R3 末日用例）
	_r3_put_ledger(JSON.stringify(pending))
	check("r3_probe.pending_replay_same_id", _r3_cold(1) and _stocking_count(XState.current) == 1
		and str(XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0].get("instanceId", "")) == first_iid)
	DirAccess.make_dir_absolute(XSave.auto_path())
	check("r3_probe.failed_save_does_not_confirm_pending", not XSave.save_auto()
		and bool(_r3_read_ledger().entries[identity].get("delivered", false))
		and FileAccess.get_file_as_string(XSave.path(1)) == base_bytes)
	DirAccess.remove_absolute(XSave.auto_path())
	check("r3_probe.cold_after_failed_save_is_one", _r3_cold(1) and _stocking_count(XState.current) == 1)
	XXmas.NOW_OVERRIDE = "2027-01-05 23:59:59"
	XXmas.TODAY_OVERRIDE = "2027-01-05"
	check("r3_probe.last_day_still_recovers_same_id", _r3_cold(1) and _stocking_count(XState.current) == 1
		and str(XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0].get("instanceId", "")) == first_iid)
	XXmas.reset_clock_overrides()
	XXmas.NOW_OVERRIDE = "2026-12-25 01:00:00"

	# 4B. 发奖当下账本写盘失败 → 只写自动档成功 → 解除写失败冷读自动档自动补写标量 → 再读旧固定档仍恢复同实例号红袜
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	XXmasClock.reload_ledger()
	_r3_cold(1)
	XXmasClock._ledger_write_override = func(_path, _text): return false
	var g2 := XXmasShop.grant_stocking(XState.current)
	var g2_iid := str(g2.get("item", {}).get("instanceId", ""))
	XXmas.set_flag(XState.current, XXmasClock.FLAG_SOCK_ELIGIBLE, true)
	XXmas.set_flag(XState.current, XXmasClock.FLAG_SOCK_DELIVERED, true)
	XXmas.set_flag(XState.current, XXmasClock.FLAG_SOCK_INSTANCE_ID, g2_iid)
	var sync_fail := XXmasClock.sync_persistence(XState.current)
	var auto_ok_fail := XSave.save_auto()
	XXmasClock._ledger_write_override = Callable()
	XState.current = null
	XXmasClock.reload_ledger()
	var auto_loaded := XSave.load_auto()
	var repaired_row: Dictionary = _r3_read_ledger().get("entries", {}).get(identity, {})
	var manual_after_repair := _r3_cold(1)
	var manual_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
	check("r3_probe.write_fail_then_auto_load_repairs_ledger", not sync_fail and auto_ok_fail and auto_loaded
		and bool(repaired_row.get("delivered", false)) and not repaired_row.has("item")
		and str(repaired_row.get("instance_id", "")) == g2_iid
		and manual_after_repair and manual_socks.size() == 1 and str(manual_socks[0].get("instanceId", "")) == g2_iid,
		[sync_fail, auto_ok_fail, auto_loaded, repaired_row, manual_socks.size()])
	XSave.remove_auto()

	# 5. R4 坏快照彻底免疫验证（并入 R3 补充夹具三种坏快照 + R2 坏快照）：
	#    先用正常发放存盘并冷读一次拿到主档落盘基线 expected_after_save（含 XSaveSlim 常规瘦身结果）；
	#    账本里即便塞入坏 item 快照，因补发不读快照而走正常造物入口重新生成，
	#    内存补发件与正常发放字段完全一致，另存主档 slot 5 后删账本冷读与正常存读档基线完全一致、伤害计算与试穿零脚本错误
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	_r3_cold(1)
	# xmas-integ：T798 起红袜带随机词缀，基线须用与 first 相同的生成种子与实例号重生成，才可与补发件逐项比对
	var baseline_inst := XXmasShop._create_and_add_stocking(XState.current, first_iid, XXmasShop.stocking_seed_of(first))
	check("r4_regen.same_seed_baseline_equals_first", not baseline_inst.is_empty() and _r4_json_same(baseline_inst, first))
	var baseline_saved := not baseline_inst.is_empty() and XSave.save(6)
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	var baseline_reloaded := baseline_saved and _r3_cold(6)
	var baseline_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
	var expected_after_save: Dictionary = (baseline_socks[0] as Dictionary).duplicate(true) if baseline_reloaded and baseline_socks.size() == 1 else {}

	var bad_snapshot_cases := [
		["equipment_requirements_actors", func(it): it.equipment["requirements"] = {"actors": {}}],
		["yep_element_amplify_array", func(it): it["yep"] = {"elementAmplify": []}],
		["missing_atype_id", func(it): it.erase("atypeId")],
		["bad_augment_slots_and_params0", func(it):
			it["augmentSlots"] = {}
			it["params"][0] = {}],
	]
	for pair in bad_snapshot_cases:
		var label := str(pair[0])
		var damage_fn: Callable = pair[1]
		var poisoned := pending.duplicate(true)
		var bad_item: Dictionary = first.duplicate(true)
		damage_fn.call(bad_item)
		poisoned.entries[identity]["item"] = bad_item
		_r3_put_ledger(JSON.stringify(poisoned))
		var loaded_clean := _r3_cold(1)
		var regen_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
		var fields_match := regen_socks.size() == 1 and _r4_json_same(regen_socks[0], first)
		var orig_untouched := FileAccess.get_file_as_string(XSave.path(1)) == base_bytes
		var saved_slot5 := XSave.save(5)
		DirAccess.remove_absolute(XXmasClock.ledger_path())
		var cold_slot5 := _r3_cold(5)
		var slot5_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
		var slot5_clean := false
		var amp_val := -1.0
		var amp_base := -2.0
		var diff_keys: Array = []
		var can_eq := false
		if slot5_socks.size() == 1 and not expected_after_save.is_empty():
			var s5: Dictionary = slot5_socks[0]
			# T806 R1 P3-1：以同种子正常存读档基线为准逐项比较；字段有无与类型跟基线走，不再硬写「必须有某词缀／某结构」
			var clauses := {
				"json_same": _r4_json_same(s5, expected_after_save),
				"atype": s5.has("atypeId") == first.has("atypeId") and int(s5.get("atypeId", -1)) == int(first.get("atypeId", -1)),
				"yep": typeof(s5.get("yep")) == typeof(expected_after_save.get("yep")) and _r4_json_same(s5.get("yep"), expected_after_save.get("yep")),
				"equipment": typeof(s5.get("equipment")) == typeof(expected_after_save.get("equipment")) and _r4_json_same(s5.get("equipment"), expected_after_save.get("equipment")),
				"augment": typeof(s5.get("augmentSlots")) == typeof(expected_after_save.get("augmentSlots")) and _r4_json_same(s5.get("augmentSlots"), expected_after_save.get("augmentSlots")),
			}
			slot5_clean = clauses.values().all(func(v): return v)
			if not slot5_clean:
				for ck in clauses:
					if not clauses[ck]:
						diff_keys.append("clause:" + ck)
				print("R4_CLAUSE ", label, " ", JSON.stringify([s5.size(), expected_after_save.size(), first.has("atypeId"), s5.get("atypeId"), first.get("atypeId")]))
			amp_val = XDamage._sum_yep(null, "elementAmplify", 1, slot5_socks)
			amp_base = XDamage._sum_yep(null, "elementAmplify", 1, [expected_after_save])
			if not slot5_clean:
				for k in s5.keys() + expected_after_save.keys():
					if not _r4_json_same(s5.get(k), expected_after_save.get(k)) and not diff_keys.has(k):
						diff_keys.append(k)
						print("R4_FIELD_DIFF ", label, " ", k, " ", JSON.stringify([s5.get(k), expected_after_save.get(k)]).left(600))
			var a8: XActor = XState.current.actor(8)
			can_eq = a8.can_equip(s5)
		check("r4_regen." + label, loaded_clean and XState.current.gold == 101 and fields_match
			and orig_untouched and saved_slot5 and cold_slot5 and slot5_clean
			and amp_val == amp_base and can_eq,
			[loaded_clean, fields_match, orig_untouched, saved_slot5, cold_slot5, slot5_clean, amp_val, amp_base, can_eq, diff_keys])

	# T806 R1 P3-1：红袜用真实词缀池，elementAmplify 是合法词缀；固定覆盖「有」与「无」该词缀两种种子，同种子重生成与原件逐项相等、存读档后取伤害一致
	var amp_seed := {"with": -1, "without": -1}
	for sd in range(512):
		var probe := XXmasShop._build_stocking_with_seed(XState.current, sd)
		var has_amp := (probe.get("yep", {}) as Dictionary).get("elementAmplify") is Dictionary
		if has_amp and int(amp_seed.with) < 0:
			amp_seed.with = sd
		elif not has_amp and int(amp_seed.without) < 0:
			amp_seed.without = sd
		if int(amp_seed.with) >= 0 and int(amp_seed.without) >= 0:
			break
	for case_key in ["with", "without"]:
		var sd2 := int(amp_seed[case_key])
		var regen_a := XXmasShop._build_stocking_with_seed(XState.current, sd2) if sd2 >= 0 else {}
		var regen_b := XXmasShop._build_stocking_with_seed(XState.current, sd2) if sd2 >= 0 else {}
		DirAccess.remove_absolute(XXmasClock.ledger_path())
		var amp_loaded := sd2 >= 0 and _r3_cold(1)
		var amp_inst := XXmasShop._create_and_add_stocking(XState.current, "", sd2) if amp_loaded else {}
		var amp_saved := not amp_inst.is_empty() and XSave.save(6)
		DirAccess.remove_absolute(XXmasClock.ledger_path())
		var amp_reloaded := amp_saved and _r3_cold(6)
		var amp_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g) and str(g.get("instanceId", "")) == str(amp_inst.get("instanceId", "")))
		var amp_round := amp_reloaded and amp_socks.size() == 1
		var amp_has := amp_round and (amp_socks[0].get("yep", {}) as Dictionary).get("elementAmplify") is Dictionary
		check("r4_regen.amp_seed_" + case_key, sd2 >= 0 and _r4_json_same(regen_a, regen_b)
			and XXmasShop.stocking_seed_of(amp_inst) == sd2
			and amp_round and _r4_json_same(amp_socks[0].get("yep"), amp_inst.get("yep"))
			and XDamage._sum_yep(null, "elementAmplify", 1, amp_socks) == XDamage._sum_yep(null, "elementAmplify", 1, [amp_inst])
			and amp_has == (case_key == "with") and XState.current.actor(8).can_equip(amp_socks[0]),
			[sd2, amp_round, amp_has])

	# 5B. 确认冷读补发走与正常发放完全相同的造物入口（如 C 卡 XXmasGear.create_gear / _gear_creator_override）
	var creator_calls := {"n": 0}
	XXmasShop._gear_creator_override = func(_st, kind, base_id, opts):
		creator_calls.n = int(creator_calls.n) + 1
		var custom := XXmasShop._fallback_template(kind, base_id)
		custom["description"] = "creator_entry_tag:" + str(opts.get("source", ""))
		return custom
	_r3_put_ledger(JSON.stringify(pending))
	var loaded_via_creator := _r3_cold(1)
	XXmasShop._gear_creator_override = Callable()
	var creator_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
	check("r4_regen.uses_same_creator_entry", loaded_via_creator and int(creator_calls.n) == 1
		and creator_socks.size() == 1
		and str(creator_socks[0].get("instanceId", "")) == first_iid
		and str(creator_socks[0].get("description", "")) == "creator_entry_tag:xmas_stocking",
		[loaded_via_creator, int(creator_calls.n), creator_socks.size()])

	# 6. 截断 JSON 与坏标量严格校验：任一标量不合格即整行忽略、记 WARNING、不补发、不写旗标、不改原槽、不污染主档
	_r3_put_ledger("{")
	check("r3_probe.corrupt_json_leaves_ordinary_slot", _r3_cold(2) and XState.current.gold == 202
		and not XXmas.has_data(XState.current) and FileAccess.get_file_as_string(XXmasClock.ledger_path()) == "{")
	check("r3_probe.corrupt_json_leaves_target_save_readable", _r3_cold(1) and XState.current.gold == 101
		and _stocking_count(XState.current) == 0 and FileAccess.get_file_as_string(XSave.path(1)) == base_bytes)

	var bad_scalars := [
		["qualified_at_dict", func(d): d.entries[identity]["qualified_at"] = {}, "bad_row:bad_qualified_at"],
		["qualified_at_negative", func(d): d.entries[identity]["qualified_at"] = -1, "bad_row:bad_qualified_at"],
		["qualified_at_float", func(d): d.entries[identity]["qualified_at"] = 12.5, "bad_row:bad_qualified_at"],
		["qualified_at_string", func(d): d.entries[identity]["qualified_at"] = "123", "bad_row:bad_qualified_at"],
		["instance_id_int", func(d): d.entries[identity]["instance_id"] = 123, "bad_row:bad_instance_id"],
		["instance_id_zero", func(d): d.entries[identity]["instance_id"] = "xg:0", "bad_row:delivered_bad_instance_id"],
		["instance_id_negative", func(d): d.entries[identity]["instance_id"] = "xg:-5", "bad_row:delivered_bad_instance_id"],
		["instance_id_leading_zero", func(d): d.entries[identity]["instance_id"] = "xg:01", "bad_row:delivered_bad_instance_id"],
		["instance_id_bad_prefix", func(d): d.entries[identity]["instance_id"] = "bad:1", "bad_row:delivered_bad_instance_id"],
		["instance_id_empty_delivered", func(d): d.entries[identity]["instance_id"] = "", "bad_row:delivered_bad_instance_id"],
		["save_id_dict", func(d): d.entries[identity]["save_id"] = {}, "bad_row:bad_save_id"],
		["save_id_bad_format", func(d): d.entries[identity]["save_id"] = "tianqi:1:1", "bad_row:bad_save_id"],
		["save_id_mismatch", func(d): d.entries[identity]["save_id"] = "xiyou:999999:9", "bad_row:save_id_mismatch"],
		["delivered_string", func(d): d.entries[identity]["delivered"] = "yes", "bad_row:bad_delivered"],
		["eligible_string", func(d): d.entries[identity]["eligible"] = "yes", "bad_row:bad_eligible"],
		["delivered_without_eligible", func(d): d.entries[identity]["eligible"] = false, "bad_row:delivered_without_eligible"],
		["undelivered_with_iid", func(d): d.entries[identity]["delivered"] = false, "bad_row:unexpected_instance_id_before_delivery"],
		# xmas-integ：生成种子 gen_seed 严格校验（已发必须有、0～上限整数；未发不许有）
		["gen_seed_missing", func(d): d.entries[identity].erase("gen_seed"), "bad_row:delivered_bad_gen_seed"],
		["gen_seed_negative", func(d): d.entries[identity]["gen_seed"] = -1, "bad_row:delivered_bad_gen_seed"],
		["gen_seed_over_max", func(d): d.entries[identity]["gen_seed"] = XXmasShop.MAX_STOCKING_GEN_SEED + 1, "bad_row:delivered_bad_gen_seed"],
		["gen_seed_float", func(d): d.entries[identity]["gen_seed"] = 12.5, "bad_row:delivered_bad_gen_seed"],
		["gen_seed_string", func(d): d.entries[identity]["gen_seed"] = "123", "bad_row:delivered_bad_gen_seed"],
		["gen_seed_bool", func(d): d.entries[identity]["gen_seed"] = true, "bad_row:delivered_bad_gen_seed"],
		["undelivered_with_gen_seed", func(d):
			d.entries[identity]["delivered"] = false
			d.entries[identity]["instance_id"] = "", "bad_row:unexpected_gen_seed_before_delivery"],
		# T809：departed 字段严格校验（旧版缺 departed、非布尔、未发带 departed 均安全降级为不补发）
		["departed_missing_legacy", func(d): d.entries[identity].erase("departed"), "bad_row:delivered_bad_departed"],
		["departed_string", func(d): d.entries[identity]["departed"] = "false", "bad_row:delivered_bad_departed"],
		["departed_int", func(d): d.entries[identity]["departed"] = 0, "bad_row:delivered_bad_departed"],
		["undelivered_with_departed", func(d):
			d.entries[identity]["delivered"] = false
			d.entries[identity]["instance_id"] = ""
			d.entries[identity].erase("gen_seed")
			d.entries[identity]["departed"] = true, "bad_row:unexpected_departed_before_delivery"],
		["top_version_dict", func(d): d["version"] = {}, "bad_schema"],
		["top_entries_array", func(d): d["entries"] = [], "bad_schema"],
	]
	var bad_scalars_ok := true
	var bad_scalars_detail: Array = []
	for triple in bad_scalars:
		var cname := str(triple[0])
		var fn: Callable = triple[1]
		var exp_err := str(triple[2])
		var copy := pending.duplicate(true)
		fn.call(copy)
		var bad_bytes := JSON.stringify(copy)
		_r3_put_ledger(bad_bytes)
		var loaded := _r3_cold(1)
		var warned := not XXmasClock._logged_bad_rows.is_empty()
		var err_ok := XXmasClock._ledger_error == exp_err
		var saved_clean := XSave.save(5)
		var persisted = JSON.parse_string(XSave.read_file(XSave.path(5)).text) if saved_clean else {}
		var persisted_socks: Array = persisted.get("gear", []).filter(func(g): return XXmas.is_stocking(g))
		var ok_one := loaded and XState.current.gold == 101 and _stocking_count(XState.current) == 0 \
			and not XXmas.has_data(XState.current) and warned and err_ok and saved_clean and persisted_socks.is_empty() \
			and FileAccess.get_file_as_string(XSave.path(1)) == base_bytes \
			and FileAccess.get_file_as_string(XXmasClock.ledger_path()) == bad_bytes
		if not ok_one:
			bad_scalars_ok = false
			bad_scalars_detail.append([cname, loaded, _stocking_count(XState.current), XXmas.has_data(XState.current), warned, XXmasClock._ledger_error, exp_err, persisted_socks.size()])
	check("r4_scalars.all_bad_scalars_ignored_with_warning", bad_scalars_ok, bad_scalars_detail)

	# 6B. R5 实例号安全范围边界（上限、上限+1、超大值、负数）与补发抬分配器上限保护
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	var base_next_loaded := _r3_cold(1)
	var next_normal: int = XState.current.next_gear_id
	var max_iid := "xg:%d" % XXmasClock.MAX_INSTANCE_NUM
	var max_row := pending.duplicate(true)
	max_row.entries[identity]["instance_id"] = max_iid
	_r3_put_ledger(JSON.stringify(max_row))
	var max_loaded := _r3_cold(1)
	var max_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
	var max_next_after_load: int = XState.current.next_gear_id
	var max_saved := XSave.save(5)
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	var max_reloaded := _r3_cold(5)
	var max_w1 := XGear.template("weapon", 1)
	var max_w2 := max_w1.duplicate(true)
	XState.current.register_gear(max_w1)
	XState.current.register_gear(max_w2)
	var max_n1 := int(str(max_w1.get("instanceId", "xg:0")).get_slice(":", 1))
	var max_n2 := int(str(max_w2.get("instanceId", "xg:0")).get_slice(":", 1))
	check("r5_instance_range.at_max_recovers_and_keeps_positive_increasing", base_next_loaded and max_loaded
		and XXmasClock._ledger_error == "" and XXmasClock._logged_bad_rows.is_empty()
		and max_socks.size() == 1 and str(max_socks[0].get("instanceId", "")) == max_iid
		and max_next_after_load == XXmasClock.MAX_NEXT_GEAR_ID
		and FileAccess.get_file_as_string(XSave.path(1)) == base_bytes
		and max_saved and max_reloaded
		and str(max_w1.get("instanceId", "")) == "xg:%d" % XXmasClock.MAX_NEXT_GEAR_ID
		and str(max_w2.get("instanceId", "")) == "xg:%d" % (XXmasClock.MAX_NEXT_GEAR_ID + 1)
		and max_n1 > 0 and max_n2 > max_n1 and XState.current.next_gear_id == XXmasClock.MAX_NEXT_GEAR_ID + 2,
		[max_loaded, max_socks.size(), max_next_after_load, max_w1.get("instanceId"), max_w2.get("instanceId"), XState.current.next_gear_id])

	var range_reject_groups := [
		["max_plus_one_rejected", ["xg:%d" % (XXmasClock.MAX_INSTANCE_NUM + 1), "xg:%d" % (XXmasClock.MAX_NEXT_GEAR_ID + 1)]],
		["huge_values_rejected", ["xg:9223372036854775806", "xg:9223372036854775807", "xg:99999999999999999999"]],
		["negative_values_rejected", ["xg:-1", "xg:-5", "xg:-9223372036854775808"]],
	]
	for grp in range_reject_groups:
		var gname := str(grp[0])
		var bad_ids: Array = grp[1]
		var grp_ok := true
		var grp_detail: Array = []
		for bad_iid in bad_ids:
			var bad_row := pending.duplicate(true)
			bad_row.entries[identity]["instance_id"] = str(bad_iid)
			var bad_text := JSON.stringify(bad_row)
			_r3_put_ledger(bad_text)
			var loaded_bad := _r3_cold(1)
			var warned_bad := not XXmasClock._logged_bad_rows.is_empty()
			var err_bad := XXmasClock._ledger_error == "bad_row:delivered_bad_instance_id"
			var alloc_untouched := XState.current.next_gear_id == next_normal
			var socks_empty := _stocking_count(XState.current) == 0
			var no_flags := not XXmas.has_data(XState.current)
			var orig_same := FileAccess.get_file_as_string(XSave.path(1)) == base_bytes
			var ledger_same := FileAccess.get_file_as_string(XXmasClock.ledger_path()) == bad_text
			var saved_5 := XSave.save(5)
			DirAccess.remove_absolute(XXmasClock.ledger_path())
			var reloaded_5 := _r3_cold(5)
			var rg1 := XGear.template("weapon", 1)
			var rg2 := rg1.duplicate(true)
			XState.current.register_gear(rg1)
			XState.current.register_gear(rg2)
			var rn1 := int(str(rg1.get("instanceId", "xg:0")).get_slice(":", 1))
			var rn2 := int(str(rg2.get("instanceId", "xg:0")).get_slice(":", 1))
			var one_ok := loaded_bad and warned_bad and err_bad and alloc_untouched and socks_empty and no_flags \
				and orig_same and ledger_same and saved_5 and reloaded_5 \
				and _stocking_count(XState.current) == 0 \
				and str(rg1.get("instanceId", "")) == "xg:%d" % next_normal \
				and str(rg2.get("instanceId", "")) == "xg:%d" % (next_normal + 1) \
				and rn1 > 0 and rn2 > rn1 and XState.current.next_gear_id == next_normal + 2
			if not one_ok:
				grp_ok = false
				grp_detail.append([bad_iid, loaded_bad, warned_bad, XXmasClock._ledger_error, alloc_untouched, rg1.get("instanceId"), rg2.get("instanceId"), XState.current.next_gear_id])
		check("r5_instance_range." + gname, grp_ok, grp_detail)

	# 补发底层入口 _create_and_add_stocking 同样守安全范围，直调超限／负数绝不抬分配器
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	_r3_cold(1)
	var direct_guard_ok := true
	var direct_detail: Array = []
	for bad_iid in ["xg:%d" % (XXmasClock.MAX_INSTANCE_NUM + 1), "xg:9223372036854775806", "xg:9223372036854775807", "xg:-5", "xg:0"]:
		var r_bad := XXmasShop._create_and_add_stocking(XState.current, str(bad_iid))
		if not r_bad.is_empty() or _stocking_count(XState.current) != 0 or XState.current.next_gear_id != next_normal:
			direct_guard_ok = false
			direct_detail.append([bad_iid, not r_bad.is_empty(), _stocking_count(XState.current), XState.current.next_gear_id])
	var r_max := XXmasShop._create_and_add_stocking(XState.current, max_iid)
	var direct_max_ok := not r_max.is_empty() and str(r_max.get("instanceId", "")) == max_iid \
		and XState.current.next_gear_id == XXmasClock.MAX_NEXT_GEAR_ID
	check("r5_instance_range.direct_create_guards_allocator", direct_guard_ok and direct_max_ok,
		[direct_detail, r_max.get("instanceId", ""), XState.current.next_gear_id])

	# 7. T809 红袜子星级仓库防复制与其它离档路径验证
	await _test_stocking_star_warehouse_anti_dup(probe_dir)

	# 还原测试目录与全局钩子
	_r3_clean_dir(probe_dir)
	XSave.dir_override = prev_dir
	XXmasClock.reset_test_hooks()
	XXmas.reset_clock_overrides()


## T809 红袜子防复制专项：
## 1) 存入星级仓库（不存本档）→ 窗外与窗内重进本档 → 均不会多出一只；
## 2) 换档取出 → 原档重进 → 也不会多出一只，且新档不误建补发账本；
## 3) 原档取回再存回 → departed 永久单调锁仍不补发；
## 4) 其它离档方式（lose_gear／重置本档方桌仓库）同样记 departed 永不补发；
## 5) 旧版缺 departed 账本冷读不补发、原档存仓可平滑升级；账本损坏／写失败拒存；仓库写失败回滚账本。
func _test_stocking_star_warehouse_anti_dup(probe_dir: String) -> void:
	var old_wh_path := XStarWarehouse.path_override
	var old_wh_txn := XStarWarehouse.o_withdraw_txn
	XStarWarehouse.path_override = probe_dir.path_join("t809_anti_dup_wh.json")
	XStarWarehouse.o_withdraw_txn = true
	XStarWarehouse._loaded_path = "<unloaded>"
	DirAccess.remove_absolute(XStarWarehouse.path())
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	XXmasClock.reload_ledger()

	# 准备 A 档（slot 11）与 B 档（slot 12），均为窗口前干净西游档
	XXmas.reset_clock_overrides()
	XXmas.NOW_OVERRIDE = "2026-12-24 23:20:00"
	var sa := _new_xiyou_save()
	sa.orb_seed = 710001
	sa.gold = 701
	sa.set_switch(161, true)
	XState.current = sa
	var save_a0 := XSave.save(11)
	var sid_a := XXmasClock.save_identity(sa)

	var sb := _new_xiyou_save()
	sb.orb_seed = 720002
	sb.gold = 702
	sb.set_switch(162, true)
	XState.current = sb
	var save_b0 := XSave.save(12)
	var sid_b := XXmasClock.save_identity(sb)
	check("t809_antidup.setup", save_a0 and save_b0 and sid_a != sid_b)

	# A 档在平安夜窗口拿到红袜子（不保存 slot 11，直接存入星级仓库）
	var ma := await _open_loaded_lobby(11, "2026-12-24 23:35:00")
	var sa_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
	var sock_a: Dictionary = sa_socks[0] if sa_socks.size() == 1 else {}
	var sock_a_seed := XXmasShop.stocking_seed_of(sock_a)
	var ledger_before_dep: Dictionary = _r3_read_ledger().get("entries", {}).get(sid_a, {})
	check("t809_antidup.a_delivered", sa_socks.size() == 1 and sock_a_seed >= 0
		and bool(ledger_before_dep.get("delivered", false)) and not bool(ledger_before_dep.get("departed", true)),
		[sa_socks.size(), ledger_before_dep])

	# 模拟仓库写盘失败：账本 departed 应回滚为 false，红袜仍留在背包
	XStarWarehouse.seal_failed = true
	var dep_wh_fail := XStarWarehouse.deposit_gear(XState.current, sock_a)
	XStarWarehouse.seal_failed = false
	var ledger_after_rollback: Dictionary = _r3_read_ledger().get("entries", {}).get(sid_a, {})
	check("t809_antidup.wh_write_fail_rolls_back_ledger", dep_wh_fail != ""
		and _stocking_count(XState.current) == 1
		and not bool(ledger_after_rollback.get("departed", true))
		and not bool(XXmas.flag(XState.current, XXmasClock.FLAG_SOCK_DEPARTED, false)),
		[dep_wh_fail, ledger_after_rollback])

	# 模拟账本写盘失败：必须拒绝存入星级仓库，防出现「仓里有袜、账本未记离档」的复制窗口
	XXmasClock._ledger_write_override = func(_p, _t): return false
	var dep_ledger_fail := XStarWarehouse.deposit_gear(XState.current, sock_a)
	XXmasClock._ledger_write_override = Callable()
	check("t809_antidup.ledger_write_fail_blocks_deposit", dep_ledger_fail == XStarWarehouse.STOCKING_LEDGER_BLOCKED
		and _stocking_count(XState.current) == 1 and XStarWarehouse.gear().is_empty(), [dep_ledger_fail])

	# 正式存入星级仓库（不存 A 档！）→ 账本立即落盘 departed=true
	var dep_ok := XStarWarehouse.deposit_gear(XState.current, sock_a)
	var ledger_after_dep: Dictionary = _r3_read_ledger().get("entries", {}).get(sid_a, {})
	check("t809_antidup.deposit_marks_departed", dep_ok == "" and _stocking_count(XState.current) == 0
		and XStarWarehouse.gear().size() == 1 and bool(ledger_after_dep.get("departed", false)),
		[dep_ok, ledger_after_dep])
	await _close_map(ma)

	# 必测 1：存入 → 重进本档（窗外与窗内均测）→ 不会多出一只
	XXmas.NOW_OVERRIDE = "2026-12-25 00:40:00"
	var reload_a_out := _r3_cold(11)
	check("t809_antidup.deposit_reload_outside_window_no_dup", reload_a_out
		and _stocking_count(XState.current) == 0
		and XXmasClock.stocking_delivered(XState.current)
		and not XXmasClock.stocking_pending(XState.current)
		and XStarWarehouse.gear().size() == 1,
		[reload_a_out, _stocking_count(XState.current), XXmasClock.stocking_delivered(XState.current)])

	var ma_in := await _open_loaded_lobby(11, "2026-12-24 23:45:00")
	var retry_in := XXmasClock.try_deliver(ma_in, XState.current)
	check("t809_antidup.deposit_reload_inside_window_no_dup", _stocking_count(XState.current) == 0
		and not bool(retry_in.get("ok", true)) and XStarWarehouse.gear().size() == 1,
		[_stocking_count(XState.current), retry_in])
	await _close_map(ma_in)

	# 必测 2：换档（B 档）取出 → B 档存盘 → 原档（A 档）重进 → 也不会多出一只；且 B 档不误建补发账本
	XXmas.NOW_OVERRIDE = "2026-12-25 00:50:00"
	var load_b := _r3_cold(12)
	XStarWarehouse._loaded_path = "<unloaded>"
	var b_list := XStarWarehouse.withdrawable_gear()
	var b_wd := load_b and b_list.size() == 1 and XStarWarehouse.withdraw_gear(XState.current, b_list[0])
	var b_saved := b_wd and XSave.save(12)
	var b_socks := XState.current.gear.filter(func(g): return XXmas.is_stocking(g))
	var ledger_b_entries: Dictionary = _r3_read_ledger().get("entries", {})
	check("t809_antidup.b_withdraw_and_no_spurious_ledger", b_saved and b_socks.size() == 1
		and XXmasShop.stocking_seed_of(b_socks[0]) == sock_a_seed
		and XStarWarehouse.gear().is_empty() and not ledger_b_entries.has(sid_b),
		[b_saved, b_socks.size(), ledger_b_entries.keys()])

	var reload_a_after_b := _r3_cold(11)
	var ma_after_b := await _open_loaded_lobby(11, "2026-12-24 23:50:00")
	check("t809_antidup.other_save_withdraw_then_orig_reload_no_dup", reload_a_after_b
		and _stocking_count(XState.current) == 0 and XXmasClock.stocking_delivered(XState.current),
		[reload_a_after_b, _stocking_count(XState.current)])
	await _close_map(ma_after_b)

	# B 档把红袜存回星级仓库 → A 档取回存盘 → 再存走重进：departed 永久单调，绝不恢复补发
	_r3_cold(12)
	var b_sock_now: Dictionary = XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0]
	var b_dep_back := XStarWarehouse.deposit_gear(XState.current, b_sock_now)
	var a_re := _r3_cold(11)
	XStarWarehouse._loaded_path = "<unloaded>"
	var a_back := a_re and XStarWarehouse.gear().size() == 1 and XStarWarehouse.withdraw_gear(XState.current, XStarWarehouse.gear()[0]) and XSave.save(13)
	var a_sock_again: Dictionary = XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0]
	var a_dep_again := XStarWarehouse.deposit_gear(XState.current, a_sock_again)
	var a_re2 := _r3_cold(11)
	check("t809_antidup.roundtrip_stays_permanently_departed", b_dep_back == "" and a_back and a_dep_again == ""
		and a_re2 and _stocking_count(XState.current) == 0
		and bool(_r3_read_ledger().get("entries", {}).get(sid_a, {}).get("departed", false)))

	# 其它离档方式：lose_gear(record=true) 离档 → 重进不补发；本档方桌仓库存入不离档，重置方桌仓库视为离档 → 重进不补发
	var sc := _new_xiyou_save()
	sc.orb_seed = 730003
	sc.set_switch(163, true)
	XState.current = sc
	XSave.save(14)
	var mc := await _open_loaded_lobby(14, "2026-12-24 23:36:00")
	var sc_sock: Dictionary = XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0]
	XState.current.lose_gear(sc_sock, true)
	await frames(2)
	await _close_map(mc)
	var reload_c := _r3_cold(14)
	check("t809_antidup.lose_gear_marks_departed", reload_c and _stocking_count(XState.current) == 0)

	var sd := _new_xiyou_save()
	sd.orb_seed = 740004
	sd.set_switch(164, true)
	XState.current = sd
	XSave.save(15)
	var md := await _open_loaded_lobby(15, "2026-12-24 23:37:00")
	var sd_sock: Dictionary = XState.current.gear.filter(func(g): return XXmas.is_stocking(g))[0]
	XWarehouse.create(XState.current, "<仓库:50>")
	var in_local_wh := XWarehouse.deposit(XState.current, "armor", sd_sock)
	var not_dep_in_local := not bool(_r3_read_ledger().get("entries", {}).get(XXmasClock.save_identity(XState.current), {}).get("departed", true))
	XWarehouse.remove(XState.current, "<仓库>")
	await _close_map(md)
	var reload_d := _r3_cold(15)
	check("t809_antidup.local_wh_keep_and_remove_marks_departed", in_local_wh and not_dep_in_local
		and reload_d and _stocking_count(XState.current) == 0)

	# 旧版缺 departed 账本行：冷读安全降级不补发；但原档仍拿着红袜子时可正常存入星级仓库并平滑升级为 departed=true
	var se := _new_xiyou_save()
	se.orb_seed = 750005
	se.set_switch(165, true)
	XState.current = se
	var sid_e := XXmasClock.save_identity(se)
	XSave.save(16)
	var legacy_l := _r3_read_ledger()
	legacy_l["entries"][sid_e] = {
		"save_id": sid_e, "eligible": true, "delivered": true,
		"qualified_at": 1798155000, "instance_id": "xg:99", "gen_seed": 12345,
	}
	_r3_put_ledger(JSON.stringify(legacy_l))
	var legacy_cold := _r3_cold(16)
	check("t809_antidup.legacy_row_cold_load_no_recovery", legacy_cold and _stocking_count(XState.current) == 0)
	var se_sock := XXmasShop._create_and_add_stocking(XState.current, "xg:99", 12345)
	var legacy_dep := XStarWarehouse.deposit_gear(XState.current, se_sock)
	var upgraded_row: Dictionary = _r3_read_ledger().get("entries", {}).get(sid_e, {})
	check("t809_antidup.legacy_row_upgrades_on_deposit", legacy_dep == "" and bool(upgraded_row.get("departed", false)),
		[legacy_dep, upgraded_row])

	DirAccess.remove_absolute(XStarWarehouse.path())
	XStarWarehouse.path_override = old_wh_path
	XStarWarehouse.o_withdraw_txn = old_wh_txn
	XStarWarehouse._loaded_path = "<unloaded>"


# ==== 2. 大厅五阶段显隐、碰撞、互动与在图跨段自动刷新 ====

func _test_lobby_phases_and_in_map_rollover() -> void:
	var ach_events: Array = []
	XXmasShop._ach_listener_override = func(_s, key, _p): ach_events.append(key)

	# 2.1 活动前 12-19：零事件、零叠加层、图块与 BGM 完全未改
	var m0 := await _open_lobby("2026-12-19", 20, 17, false, false)
	var base_ids := _ev_ids(m0)
	var base_tiles: Array = m0.map_data.data.duplicate()
	var base_bgm := str(m0.map_data.get("bgm", {}).get("name", ""))
	check("lobby.before.no_fx_no_evs", m0.xmas_fx == null and not base_ids.has(XXmasLobby.TREE_EV) and not base_ids.has(XXmasLobby.SANTA_EV) and not base_ids.has(XXmasLobby.NOTICE_EV))
	await _close_map(m0)

	# 2.2 预告期 12-20（PHASE_PRE_SANTA）：树（84、87）＋木牌（86），无圣诞老人（85）
	var m1 := await _open_lobby("2026-12-20", 20, 17, false, false)
	var ids1 := _ev_ids(m1)
	check("lobby.pre_santa.fx_and_evs", m1.xmas_fx != null and m1.xmas_fx.tree_is_alive()
		and ids1.has(XXmasLobby.TREE_EV) and ids1.has(XXmasLobby.TREE_EV_R) and ids1.has(XXmasLobby.NOTICE_EV) and not ids1.has(XXmasLobby.SANTA_EV), ids1)
	check("lobby.pre_santa.tiles_bgm_untouched", m1.map_data.data == base_tiles and str(m1.map_data.get("bgm", {}).get("name", "")) == base_bgm)
	# 四个站位都在异化中心 (14,19) 6 格圈外
	var outside_ok := true
	for c in [XXmasLobby.TREE_CELL, XXmasLobby.TREE_CELL_R, XXmasLobby.SANTA_CELL, XXmasLobby.NOTICE_CELL]:
		if Vector2(c - XLobbyCorruption.CENTER).length() <= float(XLobbyCorruption.RADIUS):
			outside_ok = false
	check("lobby.cells.outside_corruption_circle", outside_ok)
	# 树底座双格挡路
	m1.player.locate(XXmasLobby.TREE_CELL.x, XXmasLobby.TREE_CELL.y + 1)
	m1.player.direction = 8
	check("lobby.tree.blocks_left", not m1.player.can_pass(8))
	m1.player.locate(XXmasLobby.TREE_CELL_R.x, XXmasLobby.TREE_CELL_R.y + 1)
	check("lobby.tree.blocks_right", not m1.player.can_pass(8))
	# 木牌预告对话
	var notice_txt := _join(await _talk(m1, XXmasLobby.NOTICE_EV))
	check("lobby.notice.dialogue", notice_txt.contains("12 月 24 日"), notice_txt)
	# 诡异圣诞树对话：首次记 tree_entered ＋ 触发 enter_tree 成就，选树根无 D 卡时给占位提示
	var tree_txt := _join(await _talk(m1, XXmasLobby.TREE_EV, [0]))
	check("lobby.tree.first_visit_and_placeholder", bool(XXmas.flag(XState.current, "tree_entered", false))
		and ach_events.has("enter_tree") and tree_txt.contains("暂未开启"), tree_txt)

	# 2.3 在图跨段自动刷新：不换图，直接跨到 12-24 → 木牌 86 消失、圣诞老人 85 出现
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	await frames(3)
	var ids_santa := _ev_ids(m1)
	check("lobby.rollover.pre_to_santa", ids_santa.has(XXmasLobby.TREE_EV) and ids_santa.has(XXmasLobby.SANTA_EV) and not ids_santa.has(XXmasLobby.NOTICE_EV)
		and m1.xmas_fx != null and m1.xmas_fx.tree_is_alive(), ids_santa)
	# 与圣诞老人首次对话：含红袜提醒＋发见面礼（离开菜单选项按菜单末尾）
	var s_santa := XState.current
	# xmas-integ：进树成就「树下来客」真发奖（热红酒少量）；见面礼按增量比
	var wine_before_santa := XXmas.wine(s_santa)
	check("lobby.tree.enter_tree_ach_really_granted", wine_before_santa == int(XXmasAchievements.ROWS.enter_tree.wine)
		and XAchievement.party_has(s_santa, int(XXmas.ACHIEVEMENT_IDS.enter_tree)), wine_before_santa)
	var santa_t1 := _join(await _talk(m1, XXmasLobby.SANTA_EV, [3]))  # 若抽到冬青棘环，下面也会兼容处理
	if not XXmasShop.welcome_gift_claimed(s_santa):
		# 万一抽到冬青棘环，首答选了 3（第四条特效），下一答退出菜单
		santa_t1 += "\n" + _join(await _talk(m1, XXmasLobby.SANTA_EV, [3]))
	check("lobby.santa.first_gift_and_reminder", XXmasShop.welcome_gift_claimed(s_santa)
		and santa_t1.contains("23:30") and santa_t1.contains("红袜子") and XXmas.wine(s_santa) - wine_before_santa == XXmasShop.WELCOME_WINE, santa_t1)

	# 2.4 在图跨段到收尾期 01-03：树变枯萎残树，圣诞老人仍在；老人只留兑换和离开（不含合成），合成留在残树（R1 P3-2）
	XXmas.TODAY_OVERRIDE = "2027-01-03"
	await frames(3)
	var ids_grace := _ev_ids(m1)
	check("lobby.rollover.santa_to_grace", ids_grace.has(XXmasLobby.TREE_EV) and ids_grace.has(XXmasLobby.SANTA_EV)
		and m1.xmas_fx != null and not m1.xmas_fx.tree_is_alive(), ids_grace)
	# 收尾期圣诞老人菜单：选 0 进商店 → 选 12 返回 → 选 1 直接离开（若还挂着合成，索引 1 会进合成而非离开）
	var grace_santa_log := await _talk(m1, XXmasLobby.SANTA_EV, [0, 12, 1])
	var grace_santa_txt := _join(grace_santa_log)
	check("lobby.grace.santa_exchange_and_leave_only", grace_santa_txt.contains("选择：圣诞商店")
		and grace_santa_txt.contains("选择：离开")
		and not grace_santa_txt.contains("选择：合成")
		and not grace_santa_txt.contains("选择：平安夜"), grace_santa_log)
	# 收尾期在残树处可以正常合成圣冬雪夜灵影
	var s_grace_craft := XState.current
	var g_elk := _make_test_mount(s_grace_craft, XXmas.ARMOR_MOUNT_ELK_KING, "grace_elk", false)
	var g_sleigh := _make_test_mount(s_grace_craft, XXmas.ARMOR_MOUNT_SLEIGH, "grace_sleigh", false)
	var grace_stump_txt := _join(await _talk(m1, XXmasLobby.TREE_EV, [0, 0, 1]))
	check("lobby.grace.stump_handles_craft", grace_stump_txt.contains("圣冬雪夜灵影")
		and not s_grace_craft.gear.any(func(g): return is_same(g, g_elk))
		and not s_grace_craft.gear.any(func(g): return is_same(g, g_sleigh))
		and s_grace_craft.gear.filter(func(g): return XXmas.is_spirit_mount(g)).size() == 1, grace_stump_txt)
	# 2.5 在图跨段到结束后 01-06：圣诞老人离开，残树常驻
	XXmas.TODAY_OVERRIDE = "2027-01-06"
	await frames(3)
	var ids_end := _ev_ids(m1)
	check("lobby.rollover.grace_to_ended", ids_end.has(XXmasLobby.TREE_EV) and ids_end.has(XXmasLobby.TREE_EV_R)
		and not ids_end.has(XXmasLobby.SANTA_EV) and m1.xmas_fx != null and not m1.xmas_fx.tree_is_alive(), ids_end)
	# 2.6 关总开关无痕：所有圣诞事件与叠加层撤除
	XXmas.ENABLED = false
	await frames(3)
	var ids_off := _ev_ids(m1)
	check("lobby.disabled.clean_teardown", m1.xmas_fx == null and not ids_off.has(XXmasLobby.TREE_EV) and not ids_off.has(XXmasLobby.SANTA_EV), ids_off)
	XXmas.ENABLED = true
	await _close_map(m1)
	XXmasShop._ach_listener_override = Callable()


# ==== 2A. 老人处合成跨零点入收尾期重验回归（R2 P3-2） ====

func _wait_choice_open(map: XMapScene, done_flag: Array) -> Array:
	for i in range(TIMEOUT_FRAMES):
		if done_flag[0]:
			return []
		var msg := map.message
		if msg != null:
			if msg._input_mode == "choice" and msg.choice_win.is_open():
				return msg._choices.duplicate()
			if msg.win.pause and msg._input_mode == "":
				msg._terminate(0)
		await frames(1)
	return []


func _finish_interactive_dialog(map: XMapScene, done_flag: Array) -> void:
	for i in range(TIMEOUT_FRAMES):
		if done_flag[0]:
			return
		var msg := map.message
		if msg != null:
			if msg._input_mode == "choice" and msg.choice_win.is_open():
				msg._close_choice(msg._choices.size() - 1)
			elif msg.win.pause and msg._input_mode == "":
				msg._terminate(0)
		await frames(1)


func _test_santa_craft_midnight_rollover() -> void:
	# 场景 A：01-02 23:59:59 打开老人主菜单（已挂合成项），推进至 01-03 00:00:01（收尾期）后点旧菜单「合成」→ 立即拒绝且零消耗
	var m := await _open_lobby("2027-01-02 23:59:59", 20, 17, false, true)
	var s := XState.current
	XXmas.set_flag(s, "welcome_claimed", true)
	var elk_a := _make_test_mount(s, XXmas.ARMOR_MOUNT_ELK_KING, "midnight_elk", false)
	var sleigh_a := _make_test_mount(s, XXmas.ARMOR_MOUNT_SLEIGH, "midnight_sleigh", false)
	var santa_ev := _ev(m, XXmasLobby.SANTA_EV)
	check("craft_midnight.setup_santa_ev", santa_ev != null)
	if santa_ev != null:
		m.player.locate(santa_ev.grid.x, santa_ev.grid.y + 1)
		m.player.direction = 8
		XMessageBox.auto = false
		var done_a := [false]
		var run_a := func():
			await m._on_action()
			done_a[0] = true
		run_a.call()
		var menu_before := await _wait_choice_open(m, done_a)
		var craft_idx := -1
		for idx in range(menu_before.size()):
			if str(menu_before[idx]).contains("合成"):
				craft_idx = idx
				break
		check("craft_midnight.old_menu_has_craft", craft_idx >= 0, menu_before)
		# 跨零点进入 01-03 收尾期后点选旧菜单里的「合成」项
		XXmas.NOW_OVERRIDE = "2027-01-03 00:00:01"
		if craft_idx >= 0:
			m.message._close_choice(craft_idx)
		var menu_after := await _wait_choice_open(m, done_a)
		# 应该被拒后回到刷新后的收尾期菜单（只剩圣诞商店和离开，绝不进确认合成窗）
		var after_has_craft := menu_after.any(func(c): return str(c).contains("合成"))
		var after_has_confirm := menu_after.any(func(c): return str(c).contains("确认合成"))
		check("craft_midnight.old_menu_pick_rejected_in_grace", not after_has_craft and not after_has_confirm
			and menu_after.any(func(c): return str(c).contains("圣诞商店"))
			and menu_after.any(func(c): return str(c) == "离开")
			and s.owns_gear(elk_a) and s.owns_gear(sleigh_a)
			and s.gear.filter(func(g): return XXmas.is_spirit_mount(g)).is_empty(), menu_after)
		await _finish_interactive_dialog(m, done_a)
		XMessageBox.auto = true
	await _close_map(m)

	# 场景 B：01-02 23:59:59 点进老人合成并停在「确认合成」弹窗，推进至 01-03 00:00:01 再点「确认合成」→ 最终成交重验拒绝且零消耗、随机流不推进
	var m2 := await _open_lobby("2027-01-02 23:59:59", 20, 17, false, true)
	var s2 := XState.current
	XXmas.set_flag(s2, "welcome_claimed", true)
	var elk_b := _make_test_mount(s2, XXmas.ARMOR_MOUNT_ELK_KING, "midnight_confirm_elk", false)
	var sleigh_b := _make_test_mount(s2, XXmas.ARMOR_MOUNT_SLEIGH, "midnight_confirm_sleigh", false)
	var eq_snap_before: Dictionary = s2.equipment_random().snapshot()
	var santa_ev2 := _ev(m2, XXmasLobby.SANTA_EV)
	if santa_ev2 != null:
		m2.player.locate(santa_ev2.grid.x, santa_ev2.grid.y + 1)
		m2.player.direction = 8
		XMessageBox.auto = false
		var done_b := [false]
		var run_b := func():
			await m2._on_action()
			done_b[0] = true
		run_b.call()
		var menu_b := await _wait_choice_open(m2, done_b)
		var craft_idx_b := -1
		for idx in range(menu_b.size()):
			if str(menu_b[idx]).contains("合成"):
				craft_idx_b = idx
				break
		if craft_idx_b >= 0:
			m2.message._close_choice(craft_idx_b)
		var confirm_choices := await _wait_choice_open(m2, done_b)
		check("craft_midnight.confirm_prompt_opened", confirm_choices.size() == 2 and str(confirm_choices[0]) == "确认合成", confirm_choices)
		# 在确认窗等待期间跨零点进入 01-03 收尾期，再点击「确认合成」
		XXmas.NOW_OVERRIDE = "2027-01-03 00:00:01"
		if confirm_choices.size() >= 1:
			m2.message._close_choice(0)
		await _finish_interactive_dialog(m2, done_b)
		XMessageBox.auto = true
	check("craft_midnight.confirm_rejected_in_grace", XXmas.phase(s2) == XXmas.PHASE_GRACE
		and s2.owns_gear(elk_b) and s2.owns_gear(sleigh_b)
		and s2.gear.filter(func(g): return XXmas.is_spirit_mount(g)).is_empty()
		and not XXmas.has_history(s2, "mounts", XXmas.ARMOR_MOUNT_SPIRIT)
		and JSON.stringify(s2.equipment_random().snapshot()) == JSON.stringify(eq_snap_before),
		[XXmas.phase(s2), s2.owns_gear(elk_b), s2.owns_gear(sleigh_b), s2.gear.filter(func(g): return XXmas.is_spirit_mount(g)).size()])

	# 场景 C：同一档留在 2027-01-03 00:00:01 收尾期，大厅自动刷新为枯萎残树后，在残树处合成照常成交
	await frames(4)
	check("craft_midnight.stump_refreshed_in_grace", m2.xmas_fx != null and not m2.xmas_fx.tree_is_alive())
	var stump_res_txt := _join(await _talk(m2, XXmasLobby.TREE_EV, [0, 0, 1]))
	check("craft_midnight.stump_craft_succeeds_in_grace", stump_res_txt.contains("圣冬雪夜灵影")
		and not s2.owns_gear(elk_b) and not s2.owns_gear(sleigh_b)
		and s2.gear.filter(func(g): return XXmas.is_spirit_mount(g)).size() == 1
		and XXmas.has_history(s2, "mounts", XXmas.ARMOR_MOUNT_SPIRIT), stump_res_txt)
	await _close_map(m2)


# ==== 2B. 四阶段大厅（T729／T743）与圣诞叠加层共存验证 ====

func _test_stage4_lobby_coexistence() -> void:
	var prev_s2 := XRift.STAGE2
	var prev_s3 := XRift.STAGE3
	var prev_s4 := XRift.STAGE4
	var prev_s4_en := XLobbyCorruption.STAGE4_ENABLED
	var prev_override := XLobbyCorruption.STAGE_OVERRIDE
	var prev_fake := XLobbyStage4Transform.TEST_FAKE_SNAPSHOT

	XRift.STAGE2 = true
	XRift.STAGE3 = true
	XRift.STAGE4 = true
	XConfig.whisper_mark("rift4")
	XLobbyCorruption.STAGE_OVERRIDE = 0
	XLobbyCorruption.STAGE4_ENABLED = true
	XRift.clear_cache()

	# 2B.1 直接进入四阶段大厅（加载正式七图格罩）：圣诞树与圣诞老人均正常叠加、坐标全落四阶实心石板且不与四阶事件冲突
	XXmas.reset_clock_overrides()
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	XXmasRecords.reload_lobby_map()
	var s4 := _new_xiyou_save()
	s4.set_variable(20, 3)
	s4.set_variable(14, 1)
	s4.set_self_switch(4, 1, "A", true)
	s4.set_self_switch(4, 40, "A", true)
	var m4 := XMapScene.new()
	add_child(m4)
	for i in range(TIMEOUT_FRAMES):
		await frames(1)
		if m4.player != null and not m4.busy and m4.map_id == XXmas.LOBBY_MAP_ID:
			break
	await frames(3)
	var ids4 := _ev_ids(m4)
	check("lobby.stage4.active_and_xmas_present", m4.lobby_fx != null and m4.lobby_fx._s4_applied
		and m4.xmas_fx != null and m4.xmas_fx.tree_is_alive()
		and ids4.has(XXmasLobby.TREE_EV) and ids4.has(XXmasLobby.TREE_EV_R) and ids4.has(XXmasLobby.SANTA_EV),
		[m4.lobby_fx._s4_applied if m4.lobby_fx else null, m4.xmas_fx != null, ids4])
	# 核对四个圣诞站位均不在四阶漩涡禁区、不与任何其他事件重格，且在四阶实心底图（hall_stage4_backdrop.png）上支撑率 >= 90%
	var xmas_cells := [XXmasLobby.TREE_CELL, XXmasLobby.TREE_CELL_R, XXmasLobby.SANTA_CELL, XXmasLobby.NOTICE_CELL]
	var no_overlap := true
	for e in m4.events:
		if not is_instance_valid(e) or XXmas.is_lobby_event_id(e.event_id):
			continue
		if xmas_cells.has(e.grid):
			no_overlap = false
	for vc in XLobbyCorruption.VORTEX_CELLS:
		if xmas_cells.has(vc):
			no_overlap = false
	check("lobby.stage4.no_cell_conflict", no_overlap)
	var bd_tex := load(XLobbyCorruption.STAGE4_ART_PREFIX + "backdrop.png") as Texture2D
	var solid_ok := bd_tex != null
	var min_ratio := 1.0
	if bd_tex != null:
		var img := bd_tex.get_image()
		for c in xmas_cells:
			var solid := 0
			for dy in range(48):
				for dx in range(48):
					if img.get_pixel(c.x * 48 + dx, c.y * 48 + dy).a >= 0.9:
						solid += 1
			var ratio := float(solid) / 2304.0
			min_ratio = minf(min_ratio, ratio)
			if ratio < 0.90:
				solid_ok = false
	check("lobby.stage4.xmas_cells_on_solid_floor", solid_ok, min_ratio)
	# 在四阶段大厅下可正常与圣诞老人对话
	var s4_talk := _join(await _talk(m4, XXmasLobby.SANTA_EV, [3, 3]))
	check("lobby.stage4.santa_interactable", XXmasShop.welcome_gift_claimed(XState.current) and s4_talk.contains("圣诞老人"))
	await _close_map(m4)

	# 2B.2 三阶→四阶热切变身演出（play_stage4_transform）期间与变身后：圣诞叠加层与事件保持完好
	XLobbyCorruption.STAGE4_ENABLED = false
	XRift.clear_cache()
	XXmasRecords.reload_lobby_map()
	var s_tr := _new_xiyou_save()
	s_tr.set_variable(20, 3)
	s_tr.set_variable(14, 1)
	s_tr.set_self_switch(4, 1, "A", true)
	s_tr.set_self_switch(4, 40, "A", true)
	var m_tr := XMapScene.new()
	add_child(m_tr)
	for i in range(TIMEOUT_FRAMES):
		await frames(1)
		if m_tr.player != null and not m_tr.busy and m_tr.map_id == XXmas.LOBBY_MAP_ID:
			break
	await frames(2)
	XLobbyCorruption.STAGE4_ENABLED = true
	XRift.clear_cache()
	XLobbyStage4Transform.TEST_FAKE_SNAPSHOT = true
	var tr_done := [false]
	var runner := func():
		await m_tr.play_stage4_transform()
		tr_done[0] = true
	runner.call()
	for i in range(TIMEOUT_FRAMES):
		await frames(1)
		if m_tr._s4_transform != null and not m_tr._s4_transform.done:
			m_tr._s4_transform.seek(XLobbyStage4Transform.DURATION + 0.1)
		if tr_done[0]:
			break
	await frames(2)
	var ids_after := _ev_ids(m_tr)
	check("lobby.stage4.transform_keeps_xmas", tr_done[0] and m_tr.lobby_fx != null and m_tr.lobby_fx._s4_applied
		and m_tr.xmas_fx != null and m_tr.xmas_fx.tree_is_alive()
		and ids_after.has(XXmasLobby.TREE_EV) and ids_after.has(XXmasLobby.TREE_EV_R) and ids_after.has(XXmasLobby.SANTA_EV),
		[tr_done[0], m_tr.lobby_fx._s4_applied if m_tr.lobby_fx else null, m_tr.xmas_fx != null, ids_after])
	await _close_map(m_tr)

	# 还原四阶测试开关
	XLobbyStage4Transform.TEST_FAKE_SNAPSHOT = prev_fake
	XRift.STAGE2 = prev_s2
	XRift.STAGE3 = prev_s3
	XRift.STAGE4 = prev_s4
	XLobbyCorruption.STAGE4_ENABLED = prev_s4_en
	XLobbyCorruption.STAGE_OVERRIDE = prev_override
	XRift.clear_cache()
	XXmasRecords.reload_lobby_map()


# ==== 3. 见面礼占限购、圣诞商店、冬青棘环四选一与跨天门控 ====

func _test_welcome_gift_and_shop() -> void:
	var ach_events: Array = []
	XXmasShop._ach_listener_override = func(_s, key, _p): ach_events.append(key)

	# 3.1 12-23 未到：见面礼和商店均关且不建 flags
	XXmas.reset_clock_overrides()
	XXmas.TODAY_OVERRIDE = "2026-12-23"
	var s := _new_xiyou_save()
	var g_early := XXmasShop.claim_welcome_gift(s)
	var b_early := XXmasShop.buy(s, "armor:8201")
	check("shop.pre_santa.closed_no_flags", not bool(g_early.ok) and str(g_early.why) == "closed"
		and not bool(b_early.ok) and str(b_early.why) == "closed" and not XXmas.has_data(s))

	# 3.2 12-24 见面礼：落在 50 级清单内，占同一份商店限购与历史账
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	var g1 := XXmasShop.claim_welcome_gift(s)
	var lv50_keys: Array = XXmas.SHOP_LV50_EQUIP_BASES.map(func(x): return XXmasShop.item_key(str(x.kind), int(x.base)))
	var picked_key := str(g1.get("key", ""))
	check("shop.welcome.ok_in_lv50", bool(g1.ok) and lv50_keys.has(picked_key) and XXmas.wine(s) == XXmasShop.WELCOME_WINE, g1)
	check("shop.welcome.occupies_stock_and_history", XXmasShop.bought(s, picked_key) == 1 and XXmasShop.left(s, picked_key) == 0
		and XXmas.has_history(s, "shop", picked_key))
	var g_dup := XXmasShop.claim_welcome_gift(s)
	check("shop.welcome.once_only", not bool(g_dup.ok) and str(g_dup.why) == "already_claimed")
	# 尝试在商店再买见面礼送出的那件 → sold_out 且零扣酒
	XXmas.add_wine(s, 5000)
	var wine_before := XXmas.wine(s)
	var b_dup := XXmasShop.buy(s, picked_key, "coal_toss")
	check("shop.welcome_item.cannot_rebuy", not bool(b_dup.ok) and str(b_dup.why) == "sold_out" and XXmas.wine(s) == wine_before)

	# 3.3 冬青棘环（8206）四选一：未选返回 need_holly_choice 零扣酒；选定后定死写入 meta
	var s_holly := _new_xiyou_save()
	XXmas.add_wine(s_holly, 100)
	var bh_cancel := XXmasShop.buy(s_holly, "armor:8206", -1)
	check("shop.holly.cancel_zero_cost", not bool(bh_cancel.ok) and str(bh_cancel.why) == "need_holly_choice"
		and XXmas.wine(s_holly) == 100 and XXmasShop.left(s_holly, "armor:8206") == 1)
	var bh_ok := XXmasShop.buy(s_holly, "armor:8206", 3)
	# xmas-integ：统一 T798／T801 口径 meta.xmas_holly＝0～3 整数（漩涡触角＝3），不再写 xmas_holly_trait
	check("shop.holly.selected_saved", bool(bh_ok.ok) and XXmas.wine(s_holly) == 0
		and bh_ok.item.meta.get(XXmasGear.META_HOLLY) is int and int(bh_ok.item.meta.get(XXmasGear.META_HOLLY)) == 3
		and XXmasGear.holly_choice(bh_ok.item) == 3 and not bh_ok.item.meta.has("xmas_holly_trait")
		and int(bh_ok.holly_choice) == 3
		and XXmasGear.is_bound(bh_ok.item) and not XStarWarehouse.push_dct(bh_ok.item) and int(bh_ok.item.price) == 0, bh_ok)
	# 旧口径兼容：英文键／中文名入参与旧 meta 字符串都映射到同一下标；坏值不算选定
	check("shop.holly.legacy_string_compat", XXmasShop.holly_index("vortex_tentacle") == 3 and XXmasShop.holly_index("暖炉余温") == 1
		and XXmasShop.holly_index(4) == -1 and XXmasShop.holly_index(-1) == -1 and XXmasShop.holly_index("bogus") == -1
		and XXmasGear.holly_choice({"meta": {"xmas_holly_trait": "candy_stash"}}) == 2
		and XXmasGear.holly_choice({"meta": {"xmas_holly": "coal_toss"}}) == 0
		and XXmasGear.holly_choice({"meta": {"xmas_holly": 9}}) == -1)

	# 3.4 余额不足不扣酒、不占库存
	var b_poor := XXmasShop.buy(s_holly, "weapon:4101")
	check("shop.poor.rejected", not bool(b_poor.ok) and str(b_poor.why) == "wine" and XXmasShop.left(s_holly, "weapon:4101") == 1)

	# 3.5 收尾期 01-03：见面礼关闭，但商店照常可兑换
	XXmas.TODAY_OVERRIDE = "2027-01-03"
	var s_grace := _new_xiyou_save()
	XXmas.add_wine(s_grace, 500)
	var g_grace := XXmasShop.claim_welcome_gift(s_grace)
	var b_grace := XXmasShop.buy(s_grace, "weapon:4101")
	check("shop.grace.no_welcome_yes_buy", not bool(g_grace.ok) and str(g_grace.why) == "closed" and bool(b_grace.ok) and XXmas.wine(s_grace) == 200)

	# 3.6 结束后 01-06：商店成交函数重验阶段拒绝（防旧菜单跨天绕过）
	XXmas.TODAY_OVERRIDE = "2027-01-06"
	var b_ended := XXmasShop.buy(s_grace, "armor:8201")
	check("shop.ended.closed_blocks_buy", not bool(b_ended.ok) and str(b_ended.why) == "closed" and XXmas.wine(s_grace) == 200)

	# 3.7 买齐全部 12 件（含见面礼那件）触发熟客成就事件
	XXmas.TODAY_OVERRIDE = "2026-12-25"
	ach_events.clear()
	for row in XXmasShop.SHOP_ITEMS:
		var k := str(row.key)
		if XXmasShop.left(s, k) > 0:
			var r := XXmasShop.buy(s, k, "coal_toss" if int(row.base) == XXmas.ARMOR_HOLLY_RING else "")
			if not bool(r.ok):
				check("shop.buy_all.%s" % k, false, r)
	check("shop.regular_ach_fired", XXmasShop.all_shop_collected(s) and ach_events.has("regular"), ach_events)

	XXmasShop._ach_listener_override = Callable()


# ==== 4. 两实例原子合成与回滚 ====

func _test_atomic_mount_craft_and_rollback() -> void:
	var ach_events: Array = []
	XXmasShop._ach_listener_override = func(_s, key, _p): ach_events.append(key)

	XXmas.reset_clock_overrides()
	XXmas.TODAY_OVERRIDE = "2026-12-25"
	var s := _new_xiyou_save()
	var elk_keep := _make_test_mount(s, XXmas.ARMOR_MOUNT_ELK_KING, "keep_elk", true)
	var elk_use := _make_test_mount(s, XXmas.ARMOR_MOUNT_ELK_KING, "use_elk", true)
	var sleigh_use := _make_test_mount(s, XXmas.ARMOR_MOUNT_SLEIGH, "use_sleigh", true)

	# 4.1 锁定保护（allow_locked=false 拒绝且零消耗）
	var r_lock := XXmasShop.craft_spirit_mount(s, elk_use, sleigh_use, false)
	check("craft.locked_blocks", not bool(r_lock.ok) and str(r_lock.why) == "locked" and s.owns_gear(elk_use) and s.owns_gear(sleigh_use))

	# 4.2 非背包实例（如穿在身上未进 s.gear）拒绝
	var fake_equipped := elk_use.duplicate(true)
	var r_not_bag := XXmasShop.craft_spirit_mount(s, fake_equipped, sleigh_use, true)
	check("craft.not_in_bag_blocks", not bool(r_not_bag.ok) and str(r_not_bag.why) == "not_in_bag")

	# 建立确定的装备随机流与预掷词缀池起点，并准备一份零失败对照档以校验回滚后重试一致（R1 P2-2）
	var eq_snap_before: Dictionary = s.equipment_random().snapshot()
	var rom_before: Dictionary = s.rom.duplicate(true)
	var next_id_before: int = s.next_gear_id
	var s_clean := _new_xiyou_save()
	var clean_elk := _make_test_mount(s_clean, XXmas.ARMOR_MOUNT_ELK_KING, "clean_elk", true)
	var clean_sleigh := _make_test_mount(s_clean, XXmas.ARMOR_MOUNT_SLEIGH, "clean_sleigh", true)
	s_clean.restore_runtime_random(s.runtime_random_snapshot())
	s_clean.rom = rom_before.duplicate(true)
	XState.current = s

	# 4.3 造物失败：不扣两父件、不记历史与成就，且装备随机流与 rom 快照完整恢复
	XXmasShop._gear_creator_override = func(st, _k, _b, _o):
		st.equipment_random().next_float("inject_fail_advance")
		return {}
	var r_cfail := XXmasShop.craft_spirit_mount(s, elk_use, sleigh_use, true)
	XXmasShop._gear_creator_override = Callable()
	check("craft.create_fail_zero_loss", not bool(r_cfail.ok) and str(r_cfail.why) == "create_failed"
		and s.owns_gear(elk_use) and s.owns_gear(sleigh_use) and not XXmas.has_history(s, "mounts", XXmas.ARMOR_MOUNT_SPIRIT))
	check("craft.create_fail_rng_restored", JSON.stringify(s.equipment_random().snapshot()) == JSON.stringify(eq_snap_before)
		and JSON.stringify(s.rom) == JSON.stringify(rom_before) and s.next_gear_id == next_id_before,
		[s.equipment_random().snapshot(), eq_snap_before])

	# 4.3b 第一件消耗失败：同样恢复装备随机流与 rom
	XXmasShop._craft_consume_override = func(_st, _inst, _step_idx): return false
	var r_s1fail := XXmasShop.craft_spirit_mount(s, elk_use, sleigh_use, true)
	XXmasShop._craft_consume_override = Callable()
	check("craft.first_consume_fail_rng_restored", not bool(r_s1fail.ok) and str(r_s1fail.why) == "consume_first_failed"
		and JSON.stringify(s.equipment_random().snapshot()) == JSON.stringify(eq_snap_before)
		and JSON.stringify(s.rom) == JSON.stringify(rom_before) and s.next_gear_id == next_id_before)

	# 4.4 第二件消耗失败：原子回滚第一件与全部随机状态，两父件位置与引用完整恢复、无历史无成就
	XXmasShop._craft_consume_override = func(st, inst, step_idx):
		if step_idx == 0:
			return st.lose_gear(inst, true)
		return false
	var r_s2fail := XXmasShop.craft_spirit_mount(s, elk_use, sleigh_use, true)
	XXmasShop._craft_consume_override = Callable()
	check("craft.second_consume_fail_rollback", not bool(r_s2fail.ok) and str(r_s2fail.why) == "consume_second_failed"
		and bool(r_s2fail.get("rolled_back", false))
		and s.gear.any(func(g): return is_same(g, elk_use))
		and s.gear.any(func(g): return is_same(g, sleigh_use))
		and not XXmas.has_history(s, "mounts", XXmas.ARMOR_MOUNT_SPIRIT) and ach_events.is_empty(), r_s2fail)
	check("craft.second_consume_fail_rng_restored", JSON.stringify(s.equipment_random().snapshot()) == JSON.stringify(eq_snap_before)
		and JSON.stringify(s.rom) == JSON.stringify(rom_before) and s.next_gear_id == next_id_before)

	# 4.5 产物入包失败：原子回滚两件父坐骑与全部随机状态，无历史无成就
	XXmasShop._craft_deliver_override = func(_st, _inst): return false
	var r_dfail := XXmasShop.craft_spirit_mount(s, elk_use, sleigh_use, true)
	XXmasShop._craft_deliver_override = Callable()
	check("craft.deliver_fail_rollback", not bool(r_dfail.ok) and str(r_dfail.why) == "deliver_failed"
		and bool(r_dfail.get("rolled_back", false))
		and s.gear.any(func(g): return is_same(g, elk_use))
		and s.gear.any(func(g): return is_same(g, sleigh_use))
		and not XXmas.has_history(s, "mounts", XXmas.ARMOR_MOUNT_SPIRIT) and ach_events.is_empty(), r_dfail)
	check("craft.deliver_fail_rng_restored", JSON.stringify(s.equipment_random().snapshot()) == JSON.stringify(eq_snap_before)
		and JSON.stringify(s.rom) == JSON.stringify(rom_before) and s.next_gear_id == next_id_before,
		[s.equipment_random().snapshot(), eq_snap_before])

	# 4.6 正常合成：消耗指定 elk_use + sleigh_use，保留未选中的 elk_keep；重试结果与零失败对照档完全一致
	var r_ok := XXmasShop.craft_spirit_mount(s, elk_use, sleigh_use, true)
	var r_clean := XXmasShop.craft_spirit_mount(s_clean, clean_elk, clean_sleigh, true)
	var spirit: Dictionary = r_ok.get("item", {})
	check("craft.retry_matches_clean_rng", bool(r_ok.ok) and bool(r_clean.ok)
		and r_ok.get("chaos_ids", []) == r_clean.get("chaos_ids", [])
		and spirit.get("params", []) == r_clean.get("item", {}).get("params", [])
		and JSON.stringify(s.equipment_random().snapshot()) == JSON.stringify(s_clean.equipment_random().snapshot()),
		[r_ok.get("chaos_ids", []), r_clean.get("chaos_ids", [])])
	check("craft.ok.exact_instance_consumed", bool(r_ok.ok)
		and s.gear.any(func(g): return is_same(g, elk_keep))
		and not s.gear.any(func(g): return is_same(g, elk_use))
		and not s.gear.any(func(g): return is_same(g, sleigh_use))
		and s.gear.any(func(g): return is_same(g, spirit)), r_ok)
	var chaos_pool_ids: Array = XAbyssMerchant.config().get("affixes", {}).get("chaos", []).map(func(c): return int(c.id))
	# T806 R1：以合成回报的三条强制混沌为准（不同、都在混沌池、都写进实物词缀记录）；模板自身随机行合法地也可能掷到池里的词缀，不能按池内条数硬数 3
	var spirit_affix_ids: Array = spirit.get("affixIds", []).filter(func(a): return a is Dictionary).map(func(a): return int(a.get("id", 0)))
	var reported_chaos: Array = r_ok.get("chaos_ids", [])
	var uniq_chaos := {}
	for cid in reported_chaos:
		uniq_chaos[int(cid)] = true
	check("craft.ok.three_distinct_chaos", reported_chaos.size() == 3 and uniq_chaos.size() == 3
		and reported_chaos.all(func(cid): return chaos_pool_ids.has(int(cid)) and spirit_affix_ids.has(int(cid))),
		[reported_chaos, spirit_affix_ids])
	check("craft.ok.no_parent_inheritance", int(spirit.get("boostCount", -1)) == 0
		and (spirit.get("upgrades", []) as Array).is_empty()
		and not spirit.has("parent_gift_rain") and not spirit.has("parent_winter_pressure")
		and not (spirit.get("meta", {}) as Dictionary).has("parent_secret")
		and int(spirit.get("meta", {}).get("quality", 0)) == 15
		and XXmasGear.is_bound(spirit) and not XStarWarehouse.push_dct(spirit)
		and int(spirit.get("price", -1)) == 0)
	check("craft.ok.history_and_ach", XXmas.has_history(s, "mounts", XXmas.ARMOR_MOUNT_SPIRIT) and ach_events.has("holy_rider"))

	# 4.7 活动结束后 2027-01-06：玩家手动解锁 elk_keep 后，通过残树仍可正常合成（allow_locked=false）
	XXmas.TODAY_OVERRIDE = "2027-01-06"
	XItemMarks.toggle_lock(s, elk_keep)
	var sleigh2 := _make_test_mount(s, XXmas.ARMOR_MOUNT_SLEIGH, "after_sleigh", false)
	var r_after := XXmasShop.craft_spirit_mount(s, elk_keep, sleigh2, false)
	check("craft.ended_stump_still_works", bool(r_after.ok) and s.gear.filter(func(g): return XXmas.is_spirit_mount(g)).size() == 2, r_after)

	# 4.8 交互菜单联调：2027-01-06 通过残树对话完成多件实例选择与确认合成
	var ms := await _open_lobby("2027-01-06", 20, 17, false, false)
	var ss := XState.current
	var e1 := _make_test_mount(ss, XXmas.ARMOR_MOUNT_ELK_KING, "dlg_elk_1", false)
	var e2 := _make_test_mount(ss, XXmas.ARMOR_MOUNT_ELK_KING, "dlg_elk_2", true)
	var sl1 := _make_test_mount(ss, XXmas.ARMOR_MOUNT_SLEIGH, "dlg_sleigh_1", true)
	# 残树菜单：0(合成) → 选第 2 只麋鹿王(1) → 确认合成(0) → 退出残树菜单(1)
	var stump_txt := _join(await _talk(ms, XXmasLobby.TREE_EV, [0, 1, 0, 1]))
	check("craft.stump_dialogue_exact_pick", stump_txt.contains("圣冬雪夜灵影")
		and ss.gear.any(func(g): return is_same(g, e1))
		and not ss.gear.any(func(g): return is_same(g, e2))
		and not ss.gear.any(func(g): return is_same(g, sl1))
		and ss.gear.filter(func(g): return XXmas.is_spirit_mount(g)).size() == 1, stump_txt)
	await _close_map(ms)

	# 4.9 交互商店联调：冬青棘环在圣诞老人对话里取消四选一零扣酒，选定后成功兑换
	var mshop := await _open_lobby("2026-12-26", 20, 17, false, false)
	var sshop := XState.current
	XXmas.set_flag(sshop, "welcome_claimed", true)
	XXmas.add_wine(sshop, 150)
	# 菜单：0(商店) → 7(冬青棘环，第8项索引7) → 4(四选一取消) → 7(冬青棘环) → 1(暖炉余温) → 12(返回) → 3(离开)
	var shop_txt := _join(await _talk(mshop, XXmasLobby.SANTA_EV, [0, 7, 4, 7, 1, 12, 3]))
	var holly_items := sshop.gear.filter(func(g): return int(g.get("base", 0)) == XXmas.ARMOR_HOLLY_RING)
	check("shop.dialogue_holly_cancel_then_buy", holly_items.size() == 1
		and XXmasGear.holly_choice(holly_items[0]) == 1
		and XXmas.wine(sshop) == 50 and XXmasShop.left(sshop, "armor:8206") == 0, [shop_txt, XXmas.wine(sshop)])
	await _close_map(mshop)

	XXmasShop._ach_listener_override = Callable()


# ==== 5. 天启篇同进程切换零影响（西游 → 启封 → 西游） ====

func _test_tianqi_zero_impact_switch() -> void:
	XXmas.reset_clock_overrides()
	XXmas.NOW_OVERRIDE = "2026-12-24 23:45:00"
	# 先打开西游大厅确认圣诞存在
	var mx := await _open_lobby("2026-12-24 23:45:00", 20, 17, false, true)
	check("tq_switch.xiyou_active", mx.xmas_fx != null and _ev_ids(mx).has(XXmasLobby.SANTA_EV) and XXmasClock.stocking_delivered(XState.current))
	await _close_map(mx)

	# 切到天启篇档进同一大厅 Map004：零事件、零叠加层、零红袜、零 flags、接口全拒
	var mt := await _open_lobby("2026-12-24 23:45:00", 20, 17, true, true)
	var st := XState.current
	var snap_before := st.to_dict()
	var t_welcome := XXmasShop.claim_welcome_gift(st)
	var t_buy := XXmasShop.buy(st, "armor:8201")
	var t_sock := XXmasClock.try_deliver(mt, st)
	var t_craft := XXmasShop.craft_spirit_mount(st, {}, {}, true)
	var snap_after := st.to_dict()
	check("tq_switch.tianqi_lobby_zero", mt.xmas_fx == null
		and not _ev_ids(mt).has(XXmasLobby.TREE_EV) and not _ev_ids(mt).has(XXmasLobby.SANTA_EV) and not _ev_ids(mt).has(XXmasLobby.NOTICE_EV)
		and not XXmasLobby.intercepts(st, XXmas.LOBBY_MAP_ID, XXmasLobby.TREE_EV))
	check("tq_switch.tianqi_apis_rejected", not bool(t_welcome.ok) and not bool(t_buy.ok) and not bool(t_sock.ok) and not bool(t_craft.ok))
	check("tq_switch.tianqi_save_unchanged", not st.flags.has(XXmas.FLAG_KEY) and JSON.stringify(snap_before) == JSON.stringify(snap_after))
	await _close_map(mt)

	# 切回西游档：圣诞活动恢复正常
	var mx2 := await _open_lobby("2026-12-24 23:45:00", 20, 17, false, true)
	check("tq_switch.xiyou_restored", mx2.xmas_fx != null and _ev_ids(mx2).has(XXmasLobby.TREE_EV) and _ev_ids(mx2).has(XXmasLobby.SANTA_EV))
	# R1 P3-1：保留同一大厅场景在忙态（开菜单）切到启封档，解忙后必须撤掉旧圣诞事件与装饰；再忙态切回西游解忙后恢复
	mx2._menu_open = true
	var st_busy := _new_tianqi_save()
	await frames(2)
	mx2._menu_open = false
	await frames(3)
	var ids_after_busy_tq := _ev_ids(mx2)
	check("tq_switch.busy_same_scene_clears_xmas", mx2.xmas_fx == null
		and not ids_after_busy_tq.has(XXmasLobby.TREE_EV)
		and not ids_after_busy_tq.has(XXmasLobby.TREE_EV_R)
		and not ids_after_busy_tq.has(XXmasLobby.SANTA_EV)
		and not ids_after_busy_tq.has(XXmasLobby.NOTICE_EV)
		and not st_busy.flags.has(XXmas.FLAG_KEY), ids_after_busy_tq)
	mx2._menu_open = true
	_new_xiyou_save()
	await frames(2)
	mx2._menu_open = false
	await frames(3)
	var ids_after_busy_xy := _ev_ids(mx2)
	check("tq_switch.busy_same_scene_restores_xmas", mx2.xmas_fx != null
		and ids_after_busy_xy.has(XXmasLobby.TREE_EV) and ids_after_busy_xy.has(XXmasLobby.SANTA_EV), ids_after_busy_xy)
	# 与 T796 R1 联调：省略档参数调用 lobby_keep_event 在西游档通过、启封档拒绝；clear_cache 后退出活动阶段旧覆盖失效
	check("t796_r1.keep_event_default_state_xiyou", XXmasRecords.lobby_keep_event(XXmas.LOBBY_MAP_ID, XXmasLobby.TREE_EV)
		and XXmasRecords.lobby_keep_event(XXmas.LOBBY_MAP_ID, XXmasLobby.SANTA_EV))
	await _close_map(mx2)
	XXmas.TODAY_OVERRIDE = "2026-12-19"
	XXmas.NOW_OVERRIDE = ""
	XXmasRecords.clear_cache()
	var map_before_after_clear := XDB.map(XXmas.LOBBY_MAP_ID)
	var has_xmas_after_clear := (map_before_after_clear.get("events", []) as Array).any(func(ev): return ev is Dictionary and XXmas.is_lobby_event_id(int(ev.get("id", 0))))
	check("t796_r1.clear_cache_drops_stale_overlay", not has_xmas_after_clear and not XXmasRecords.lobby_keep_event(XXmas.LOBBY_MAP_ID, XXmasLobby.TREE_EV))
