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
	s.set_variable(206, -3000)
	s.map_id = XXmas.LOBBY_MAP_ID
	s.x = 20
	s.y = 17
	XState.current = s
	return s


func _new_tianqi_save() -> XState:
	var s := XState.new_game(3, 1, [8, 9, 10])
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
	XXmasLobby.TRIAL_CLASS = "NoSuchXmasTrial"
	XXmasClock.PERSIST_ON_QUALIFY = false

	await _test_stocking_boundaries_and_long_states()
	await _test_lobby_phases_and_in_map_rollover()
	await _test_welcome_gift_and_shop()
	await _test_atomic_mount_craft_and_rollback()
	await _test_tianqi_zero_impact_switch()

	# 清理全局测试态
	XXmasShop.reset_test_hooks()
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
	check("sock.2330.binding_and_lock", bool(sock_item.get("meta", {}).get(XXmas.PUSH_DCT, false)) and int(sock_item.get("price", -1)) == 0 and XItemMarks.is_locked(s1, sock_item))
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
		and ach_events.has("enter_tree") and tree_txt.contains("敬请期待"), tree_txt)

	# 2.3 在图跨段自动刷新：不换图，直接跨到 12-24 → 木牌 86 消失、圣诞老人 85 出现
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	await frames(3)
	var ids_santa := _ev_ids(m1)
	check("lobby.rollover.pre_to_santa", ids_santa.has(XXmasLobby.TREE_EV) and ids_santa.has(XXmasLobby.SANTA_EV) and not ids_santa.has(XXmasLobby.NOTICE_EV)
		and m1.xmas_fx != null and m1.xmas_fx.tree_is_alive(), ids_santa)
	# 与圣诞老人首次对话：含红袜提醒＋发见面礼（离开菜单选项按菜单末尾）
	var s_santa := XState.current
	var santa_t1 := _join(await _talk(m1, XXmasLobby.SANTA_EV, [3]))  # 若抽到冬青棘环，下面也会兼容处理
	if not XXmasShop.welcome_gift_claimed(s_santa):
		# 万一抽到冬青棘环，首答选了 3（第四条特效），下一答退出菜单
		santa_t1 += "\n" + _join(await _talk(m1, XXmasLobby.SANTA_EV, [3]))
	check("lobby.santa.first_gift_and_reminder", XXmasShop.welcome_gift_claimed(s_santa)
		and santa_t1.contains("23:30") and santa_t1.contains("红袜子") and XXmas.wine(s_santa) == XXmasShop.WELCOME_WINE, santa_t1)

	# 2.4 在图跨段到收尾期 01-03：树变枯萎残树，圣诞老人仍在
	XXmas.TODAY_OVERRIDE = "2027-01-03"
	await frames(3)
	var ids_grace := _ev_ids(m1)
	check("lobby.rollover.santa_to_grace", ids_grace.has(XXmasLobby.TREE_EV) and ids_grace.has(XXmasLobby.SANTA_EV)
		and m1.xmas_fx != null and not m1.xmas_fx.tree_is_alive(), ids_grace)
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
	var bh_cancel := XXmasShop.buy(s_holly, "armor:8206", "")
	check("shop.holly.cancel_zero_cost", not bool(bh_cancel.ok) and str(bh_cancel.why) == "need_holly_choice"
		and XXmas.wine(s_holly) == 100 and XXmasShop.left(s_holly, "armor:8206") == 1)
	var bh_ok := XXmasShop.buy(s_holly, "armor:8206", "vortex_tentacle")
	check("shop.holly.selected_saved", bool(bh_ok.ok) and XXmas.wine(s_holly) == 0
		and str(bh_ok.item.meta.get("xmas_holly_trait", "")) == "vortex_tentacle"
		and int(bh_ok.item.meta.get("xmas_holly_state", 0)) == XXmas.STATE_HOLLY_BASE + 3
		and bool(bh_ok.item.meta.get(XXmas.PUSH_DCT, false)) and int(bh_ok.item.price) == 0, bh_ok)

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

	# 4.3 造物失败：不扣两父件、不记历史与成就
	XXmasShop._gear_creator_override = func(_s, _k, _b, _o): return {}
	var r_cfail := XXmasShop.craft_spirit_mount(s, elk_use, sleigh_use, true)
	XXmasShop._gear_creator_override = Callable()
	check("craft.create_fail_zero_loss", not bool(r_cfail.ok) and str(r_cfail.why) == "create_failed"
		and s.owns_gear(elk_use) and s.owns_gear(sleigh_use) and not XXmas.has_history(s, "mounts", XXmas.ARMOR_MOUNT_SPIRIT))

	# 4.4 第二件消耗失败：原子回滚第一件，两父件位置与引用完整恢复、无历史无成就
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

	# 4.5 产物入包失败：原子回滚两件父坐骑，无历史无成就
	XXmasShop._craft_deliver_override = func(_st, _inst): return false
	var r_dfail := XXmasShop.craft_spirit_mount(s, elk_use, sleigh_use, true)
	XXmasShop._craft_deliver_override = Callable()
	check("craft.deliver_fail_rollback", not bool(r_dfail.ok) and str(r_dfail.why) == "deliver_failed"
		and bool(r_dfail.get("rolled_back", false))
		and s.gear.any(func(g): return is_same(g, elk_use))
		and s.gear.any(func(g): return is_same(g, sleigh_use))
		and not XXmas.has_history(s, "mounts", XXmas.ARMOR_MOUNT_SPIRIT) and ach_events.is_empty(), r_dfail)

	# 4.6 正常合成：消耗指定 elk_use + sleigh_use，保留未选中的 elk_keep；灵影带 3 条不重复混沌神话且零继承父字段
	var r_ok := XXmasShop.craft_spirit_mount(s, elk_use, sleigh_use, true)
	var spirit: Dictionary = r_ok.get("item", {})
	check("craft.ok.exact_instance_consumed", bool(r_ok.ok)
		and s.gear.any(func(g): return is_same(g, elk_keep))
		and not s.gear.any(func(g): return is_same(g, elk_use))
		and not s.gear.any(func(g): return is_same(g, sleigh_use))
		and s.gear.any(func(g): return is_same(g, spirit)), r_ok)
	var chaos_pool_ids: Array = XAbyssMerchant.config().get("affixes", {}).get("chaos", []).map(func(c): return int(c.id))
	var spirit_chaos: Array = []
	for a in spirit.get("affixIds", []):
		if a is Dictionary and chaos_pool_ids.has(int(a.get("id", 0))):
			spirit_chaos.append(int(a.get("id", 0)))
	var uniq_chaos := {}
	for cid in spirit_chaos:
		uniq_chaos[cid] = true
	check("craft.ok.three_distinct_chaos", spirit_chaos.size() == 3 and uniq_chaos.size() == 3, spirit_chaos)
	check("craft.ok.no_parent_inheritance", int(spirit.get("boostCount", -1)) == 0
		and (spirit.get("upgrades", []) as Array).is_empty()
		and not spirit.has("parent_gift_rain") and not spirit.has("parent_winter_pressure")
		and not (spirit.get("meta", {}) as Dictionary).has("parent_secret")
		and int(spirit.get("meta", {}).get("quality", 0)) == 15
		and bool(spirit.get("meta", {}).get(XXmas.PUSH_DCT, false))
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
		and str(holly_items[0].meta.get("xmas_holly_trait", "")) == "hearth_warmth"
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
	await _close_map(mx2)
