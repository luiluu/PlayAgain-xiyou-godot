extends Node
## 【小A·T796】圣诞活动 A 卡基础专项（XXmas / XXmasRecords / XDB 表外注册与大厅路由）。
## 覆盖接口审第六节 A 行与第五节天启篇零影响夹具：
## - 活动日期边界（12-19／12-20／12-23／12-24／01-02／01-03／01-05／01-06）、红袜小时级窗口（23:29／23:30／00:29／00:30）与非法日期防护；
## - 档身份守卫（西游／启封／空档／残留空 tianqi 表，不依赖全局开局开关）；
## - 只读空 flags 不建键、受守卫写入与存档往返；
## - 表外记录注册（静态＋provider）、永久与活动门控解耦、共享 XDB.table 长度不变、真实源冲突拒绝覆盖、冷启动读档兼容；
## - 大厅 Map004 覆盖路由与跨模式缓存失效（西游 ↔ 启封 ↔ 空档、跨日切段、开关关闭）；
## - 天启篇零影响夹具（真实 Kit.new_game 档：to_dict、Map004、表外查询、启封随机流零变化）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, detail = null) -> void:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(1000))


func _new_xiyou() -> XState:
	var s := XState.new_game(3, 1, [8])
	return s


func _test_calendar_and_window() -> void:
	var xy := _new_xiyou()
	XState.current = xy
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()

	# 12-19：活动前
	XXmas.TODAY_OVERRIDE = "2026-12-19"
	_check("date_12_19_before", XXmas.phase(xy) == XXmas.PHASE_BEFORE and not XXmas.active(xy)
		and not XXmas.trial_open(xy) and not XXmas.santa_arrived(xy) and not XXmas.shop_open(xy)
		and not XXmas.lobby_visible(xy) and not XXmas.stump_visible(xy) and XXmas.day_index() == 0,
		[XXmas.phase(xy), XXmas.day_index()])

	# 12-20：活动起，圣诞老人未到（预告期）
	XXmas.TODAY_OVERRIDE = "2026-12-20"
	_check("date_12_20_pre_santa", XXmas.phase(xy) == XXmas.PHASE_PRE_SANTA and XXmas.active(xy)
		and XXmas.trial_open(xy) and XXmas.pre_santa(xy) and XXmas.tree_alive(xy) and XXmas.lobby_visible(xy)
		and not XXmas.santa_arrived(xy) and not XXmas.welcome_gift_open(xy) and not XXmas.shop_open(xy)
		and not XXmas.stump_visible(xy) and not XXmas.craft_open(xy) and XXmas.day_index() == 1,
		[XXmas.phase(xy), XXmas.day_index()])

	# 12-23：预告期最后一天
	XXmas.TODAY_OVERRIDE = "2026-12-23"
	_check("date_12_23_pre_santa", XXmas.phase(xy) == XXmas.PHASE_PRE_SANTA and XXmas.day_index() == 4,
		[XXmas.phase(xy), XXmas.day_index()])

	# 12-24：圣诞老人到达，见面礼＋商店＋合成开
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	_check("date_12_24_santa", XXmas.phase(xy) == XXmas.PHASE_SANTA and XXmas.active(xy)
		and XXmas.trial_open(xy) and XXmas.santa_arrived(xy) and XXmas.welcome_gift_open(xy)
		and XXmas.shop_open(xy) and XXmas.tree_alive(xy) and XXmas.craft_open(xy)
		and XXmas.lobby_visible(xy) and not XXmas.in_grace(xy) and not XXmas.stump_visible(xy)
		and XXmas.day_index() == 5,
		[XXmas.phase(xy), XXmas.day_index()])

	# 2027-01-02：跨年活动主体最后一天
	XXmas.TODAY_OVERRIDE = "2027-01-02"
	_check("date_01_02_santa_last", XXmas.phase(xy) == XXmas.PHASE_SANTA and XXmas.active(xy)
		and XXmas.welcome_gift_open(xy) and XXmas.day_index() == 14,
		[XXmas.phase(xy), XXmas.day_index()])

	# 2027-01-03：活动主体结束、树枯萎留残树、收尾第 1 天（仅兑换＋合成）
	XXmas.TODAY_OVERRIDE = "2027-01-03"
	_check("date_01_03_grace_1", XXmas.phase(xy) == XXmas.PHASE_GRACE and not XXmas.active(xy)
		and not XXmas.trial_open(xy) and not XXmas.welcome_gift_open(xy) and not XXmas.tree_alive(xy)
		and XXmas.in_grace(xy) and XXmas.santa_arrived(xy) and XXmas.shop_open(xy)
		and XXmas.stump_visible(xy) and XXmas.craft_open(xy) and XXmas.lobby_visible(xy),
		XXmas.phase(xy))

	# 2027-01-05：收尾第 3 天（最后一天兑换）
	XXmas.TODAY_OVERRIDE = "2027-01-05"
	_check("date_01_05_grace_3", XXmas.phase(xy) == XXmas.PHASE_GRACE and XXmas.shop_open(xy) and XXmas.in_grace(xy),
		XXmas.phase(xy))

	# 2027-01-06：圣诞老人离开，商店关闭，仅残树常驻可合成
	XXmas.TODAY_OVERRIDE = "2027-01-06"
	_check("date_01_06_ended", XXmas.phase(xy) == XXmas.PHASE_ENDED and not XXmas.active(xy)
		and not XXmas.santa_arrived(xy) and not XXmas.shop_open(xy) and not XXmas.in_grace(xy)
		and not XXmas.tree_alive(xy) and XXmas.stump_visible(xy) and XXmas.craft_open(xy)
		and XXmas.lobby_visible(xy),
		XXmas.phase(xy))

	# 红袜子在线窗口（左闭右开 [2026-12-24 23:30, 2026-12-25 00:30)）
	XXmas.TODAY_OVERRIDE = ""
	XXmas.NOW_OVERRIDE = "2026-12-24 23:29:59"
	_check("sock_23_29_out", not XXmas.in_sock_window(xy) and XXmas.today() == "2026-12-24")
	XXmas.NOW_OVERRIDE = "2026-12-24 23:30:00"
	_check("sock_23_30_in", XXmas.in_sock_window(xy))
	XXmas.NOW_OVERRIDE = "2026-12-25 00:00:00"
	_check("sock_00_00_in", XXmas.in_sock_window(xy) and XXmas.today() == "2026-12-25")
	XXmas.NOW_OVERRIDE = "2026-12-25 00:29:59"
	_check("sock_00_29_in", XXmas.in_sock_window(xy))
	XXmas.NOW_OVERRIDE = "2026-12-25 00:30:00"
	_check("sock_00_30_out", not XXmas.in_sock_window(xy))

	# 非法日期／时间注入防护
	_check("invalid_dates", XXmas.day_number("2026-02-30") == -1 and XXmas.day_number("2026-13-01") == -1
		and XXmas.day_number("bad") == -1 and XXmas.parse_datetime("2026-12-24 25:00").is_empty())
	XXmas.NOW_OVERRIDE = "2026-02-30 23:45"
	_check("invalid_override_off", XXmas.phase(xy) == XXmas.PHASE_OFF and not XXmas.in_sock_window(xy))

	# 总开关关闭
	XXmas.reset_clock_overrides()
	XXmas.NOW_OVERRIDE = "2026-12-24 23:45"
	XXmas.ENABLED = false
	_check("disabled_off", XXmas.phase(xy) == XXmas.PHASE_OFF and not XXmas.active(xy)
		and not XXmas.lobby_visible(xy) and not XXmas.in_sock_window(xy))
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()
	XState.current = null


func _test_save_guard_and_flags() -> void:
	XXmas.ENABLED = true
	XXmas.NOW_OVERRIDE = "2026-12-24 23:45"
	var xy := _new_xiyou()
	var tq := Kit.new_game()

	# 即使 XState.current 指向西游档、且全局开局开关关着，显式传 null 或启封档也必须拦住
	XState.current = xy
	var saved_tq_enabled := XTianqi.ENABLED
	XTianqi.ENABLED = false
	_check("guard_null_rejected", not XXmas.is_xiyou_save(null) and XXmas.phase(null) == XXmas.PHASE_OFF
		and not XXmas.active(null) and not XXmas.in_sock_window(null) and XXmas.wine(null) == 0
		and XXmas.add_wine(null, 50) == 0 and not XXmas.spend_wine(null, 0) and not XXmas.set_flag(null, "k", true))
	_check("guard_tq_rejected_even_when_global_off", not XXmas.is_xiyou_save(tq) and XXmas.phase(tq) == XXmas.PHASE_OFF
		and not XXmas.active(tq) and not XXmas.in_sock_window(tq))
	XTianqi.ENABLED = saved_tq_enabled

	# 西游档残留空 tianqi 表（无 rules >= 1）仍算西游档
	var xy_empty_tq := _new_xiyou()
	xy_empty_tq.flags["tianqi"] = {}
	_check("guard_xiyou_empty_tq_allowed", XXmas.is_xiyou_save(xy_empty_tq) and XXmas.phase(xy_empty_tq) == XXmas.PHASE_SANTA)

	# 空当前档状态
	XState.current = null
	_check("guard_no_current", not XXmas.current_is_xiyou() and not XXmas.db_xiyou_allowed() and XXmas.save_mode_tag() == "none")

	# 西游档只读查询不建 flags 键
	var xy_ro := _new_xiyou()
	_check("ro_no_create", not XXmas.has_data(xy_ro) and XXmas.peek_data(xy_ro).is_empty()
		and XXmas.peek_section(xy_ro, "history") == null and XXmas.wine(xy_ro) == 0
		and not bool(XXmas.flag(xy_ro, "welcome_gift", false))
		and not XXmas.has_history(xy_ro, "mounts", XXmas.ARMOR_MOUNT_DOG)
		and XXmas.add_wine(xy_ro, 0) == 0 and not XXmas.spend_wine(xy_ro, 1)
		and not xy_ro.flags.has(XXmas.FLAG_KEY), xy_ro.flags.keys())

	# 启封档尝试全部写接口也不建 flags 键且序列化逐字不变
	var tq_before := JSON.stringify(tq.to_dict())
	var fake_d := XXmas.ensure_data(tq)
	fake_d["injected"] = 1
	var fake_sec = XXmas.ensure_section(tq, "pity", false)
	fake_sec["x"] = 2
	var fake_arr = XXmas.ensure_section(tq, "arr", true)
	fake_arr.append(3)
	_check("tq_writes_blocked", XXmas.add_wine(tq, 99) == 0 and not XXmas.spend_wine(tq, 0)
		and not XXmas.set_flag(tq, "sock_qualified", true) and not XXmas.record_history(tq, "mounts", XXmas.ARMOR_MOUNT_DOG)
		and not tq.flags.has(XXmas.FLAG_KEY) and JSON.stringify(tq.to_dict()) == tq_before)

	# 西游档落奖写 flags 并经 to_dict/from_dict 往返保真
	_check("xy_wine_ops", XXmas.add_wine(xy, 120) == 120 and XXmas.spend_wine(xy, 50)
		and XXmas.wine(xy) == 70 and not XXmas.spend_wine(xy, 71) and XXmas.wine(xy) == 70)
	_check("xy_flag_and_history", XXmas.set_flag(xy, "sock_qualified", true)
		and XXmas.record_history(xy, "mounts", XXmas.ARMOR_MOUNT_DOG)
		and not XXmas.record_history(xy, "mounts", XXmas.ARMOR_MOUNT_DOG)
		and XXmas.has_history(xy, "mounts", XXmas.ARMOR_MOUNT_DOG))
	var round := XState.from_dict(JSON.parse_string(JSON.stringify(xy.to_dict())))
	_check("xy_flags_roundtrip", XXmas.has_data(round) and XXmas.wine(round) == 70
		and bool(XXmas.flag(round, "sock_qualified", false))
		and XXmas.has_history(round, "mounts", XXmas.ARMOR_MOUNT_DOG)
		and not XXmas.record_history(round, "mounts", XXmas.ARMOR_MOUNT_DOG))

	XXmas.reset_clock_overrides()
	XState.current = null


func _test_records_and_collisions() -> void:
	XXmasRecords.reset_all()
	XXmas.ENABLED = true
	XXmas.TODAY_OVERRIDE = "2026-12-24"

	# 1. 全号段与真实源零碰撞审计
	var collisions := XXmasRecords.audit_collisions()
	_check("audit_zero_collisions", collisions.is_empty(), collisions)

	# 2. 记录各共享表初始长度
	var sizes_before := {}
	for tname in XXmas.DB_RANGES:
		sizes_before[tname] = (XDB.table(tname) as Array).size()

	# 3. 注册静态条目与 provider 条目
	var ok_w := XXmasRecords.register_rec("Weapons", XXmas.WEAPON_TREE, {"name": "天灾圣诞树", "wtypeId": 1, "price": 0})
	var ok_a := XXmasRecords.register_rec("Armors", XXmas.ARMOR_STOCKING, {"name": "圣诞老人的红袜子", "atypeId": 12, "etypeId": 17, "price": 0})
	var ok_suit := XXmasRecords.register_rec("EquipSuits", XXmas.SUIT_ID, {"name": "圣诞老人套装", "bonuses": []})
	var ok_p_st := XXmasRecords.register_provider("States", "test_states", func(id: int, _t: Array) -> Dictionary:
		if id == XXmas.STATE_LANTERN:
			return {"name": "挂灯", "restriction": 0}
		return {})
	var ok_p_en := XXmasRecords.register_provider("Enemies", "test_enemies", func(id: int, _t: Array) -> Dictionary:
		if id == XXmas.ENEMY_ROOT_T1:
			return {"name": "树根试炼·一档", "params": [100, 0, 10, 10, 10, 10, 10, 10]}
		return {})
	var ok_p_tr := XXmasRecords.register_provider("Troops", "test_troops", func(id: int, _t: Array) -> Dictionary:
		if id == XXmas.TROOP_ROOT_T1:
			return {"name": "树根试炼敌群·一档", "members": [{"enemyId": XXmas.ENEMY_ROOT_T1, "x": 380, "y": 380, "hidden": false}], "pages": []}
		return {})
	_check("register_ok", ok_w and ok_a and ok_suit and ok_p_st and ok_p_en and ok_p_tr)

	# 4. 共享 XDB.table 长度完全不变
	var sizes_same := true
	for tname in sizes_before:
		if (XDB.table(tname) as Array).size() != int(sizes_before[tname]):
			sizes_same = false
	_check("shared_table_sizes_unchanged", sizes_same)

	# 5. 按档过滤：西游档可读，空档／启封档返回 {}
	var xy := _new_xiyou()
	var tq := Kit.new_game()
	XState.current = xy
	_check("xiyou_rec_hit", str(XDB.rec("Weapons", XXmas.WEAPON_TREE).get("name", "")) == "天灾圣诞树"
		and str(XDB.rec("Armors", XXmas.ARMOR_STOCKING).get("name", "")) == "圣诞老人的红袜子"
		and str(XDB.rec("EquipSuits", XXmas.SUIT_ID).get("name", "")) == "圣诞老人套装"
		and str(XDB.rec("States", XXmas.STATE_LANTERN).get("name", "")) == "挂灯"
		and str(XDB.rec("Enemies", XXmas.ENEMY_ROOT_T1).get("name", "")) == "树根试炼·一档"
		and str(XDB.rec("Troops", XXmas.TROOP_ROOT_T1).get("name", "")) == "树根试炼敌群·一档")

	XState.current = null
	_check("null_rec_blocked", XDB.rec("Weapons", XXmas.WEAPON_TREE).is_empty()
		and XDB.rec("Armors", XXmas.ARMOR_STOCKING).is_empty()
		and XDB.rec("States", XXmas.STATE_LANTERN).is_empty()
		and XDB.rec("Enemies", XXmas.ENEMY_ROOT_T1).is_empty())

	XState.current = tq
	_check("tq_rec_blocked", XDB.rec("Weapons", XXmas.WEAPON_TREE).is_empty()
		and XDB.rec("Armors", XXmas.ARMOR_STOCKING).is_empty()
		and XDB.rec("EquipSuits", XXmas.SUIT_ID).is_empty()
		and XDB.rec("States", XXmas.STATE_LANTERN).is_empty()
		and XDB.rec("Enemies", XXmas.ENEMY_ROOT_T1).is_empty()
		and XDB.rec("Troops", XXmas.TROOP_ROOT_T1).is_empty())

	# 6. 永久条目与日期／开关解耦，非永久条目（敌人／敌群）受 ENABLED 门控
	XState.current = xy
	XXmas.TODAY_OVERRIDE = "2027-03-01"
	XXmas.ENABLED = false
	_check("permanent_decoupled_from_date_and_switch",
		not XDB.rec("Weapons", XXmas.WEAPON_TREE).is_empty()
		and not XDB.rec("Armors", XXmas.ARMOR_STOCKING).is_empty()
		and not XDB.rec("EquipSuits", XXmas.SUIT_ID).is_empty()
		and not XDB.rec("States", XXmas.STATE_LANTERN).is_empty()
		and XDB.rec("Enemies", XXmas.ENEMY_ROOT_T1).is_empty()
		and XDB.rec("Troops", XXmas.TROOP_ROOT_T1).is_empty())
	XXmas.ENABLED = true

	# 7. 真实源冲突与越界拒收
	_check("reject_out_of_range_and_source",
		not XXmasRecords.register_rec("Weapons", 1, {"name": "冲突"})
		and not XXmasRecords.register_rec("Armors", 8010, {"name": "撞冠军戒指"})
		and not XXmasRecords.register_rec("UnknownTable", 8201, {"name": "非法表"}))
	# 模拟正式源未来扩表占了 8216
	var fake_armors: Array = []
	fake_armors.resize(XXmas.ARMOR_STOCKING + 2)
	fake_armors[XXmas.ARMOR_STOCKING] = {"id": XXmas.ARMOR_STOCKING, "name": "正式源占位"}
	XXmasRecords.last_conflict = ""
	_check("source_conflict_blocks_override",
		not XXmasRecords.has_out_rec("Armors", XXmas.ARMOR_STOCKING, fake_armors)
		and XXmasRecords.out_rec("Armors", XXmas.ARMOR_STOCKING, fake_armors).is_empty()
		and XXmasRecords.last_conflict != "",
		XXmasRecords.last_conflict)

	# 8. 冷启动／跨模式读档兼容（XTextFix.begin_load 期间按目标档模式判定）
	XState.current = null
	XTextFix.begin_load(false)
	var cold_xy := XDB.rec("Armors", XXmas.ARMOR_STOCKING)
	XTextFix.end_load()
	XState.current = xy
	XTextFix.begin_load(true)
	var cross_tq := XDB.rec("Armors", XXmas.ARMOR_STOCKING)
	XTextFix.end_load()
	_check("cold_load_mode_aware", not cold_xy.is_empty() and cross_tq.is_empty())

	# 9. P2-2 回归：混用 XDB.rec 与省略 base_table 的公开入口（out_rec / has_out_rec），
	#    构造器须始终收到同一份共享原表，绝不把基于空表构造的记录写入缓存
	XXmasRecords.unregister_provider("Enemies", "test_enemies")
	XXmasRecords.clear_cache()
	XState.current = xy
	var shared_enemies: Array = XDB.table("Enemies")
	var expected_527 := str(shared_enemies[527].get("name", ""))
	var expected_531 := str(shared_enemies[531].get("name", ""))
	var seen_lens: Array = []
	var ok_ref_prov := XXmasRecords.register_provider("Enemies", "test_ref_enemies", func(id: int, t: Array) -> Dictionary:
		seen_lens.append(t.size())
		if id == XXmas.ENEMY_ROOT_T1:
			var r1 = t[527] if 527 < t.size() and t[527] is Dictionary else {}
			return {"name": "XmasRef:" + str(r1.get("name", "EMPTY")), "ref_len": t.size()}
		if id == XXmas.ENEMY_ROOT_T2:
			var r2 = t[531] if 531 < t.size() and t[531] is Dictionary else {}
			return {"name": "XmasRef:" + str(r2.get("name", "EMPTY")), "ref_len": t.size()}
		return {})
	# 9a) 先走 XDB.rec 建立真表引用 → 再用默认参数 out_rec 读第二条 → 再走 XDB.rec 读第二条
	var rec_e1 := XDB.rec("Enemies", XXmas.ENEMY_ROOT_T1)
	var rec_e2_default := XXmasRecords.out_rec("Enemies", XXmas.ENEMY_ROOT_T2)
	var rec_e2_xdb := XDB.rec("Enemies", XXmas.ENEMY_ROOT_T2)
	_check("provider_mixed_entry_shared_table",
		ok_ref_prov
		and str(rec_e1.get("name", "")) == "XmasRef:" + expected_527
		and str(rec_e2_default.get("name", "")) == "XmasRef:" + expected_531
		and str(rec_e2_xdb.get("name", "")) == "XmasRef:" + expected_531
		and int(rec_e2_default.get("ref_len", 0)) == shared_enemies.size()
		and seen_lens == [shared_enemies.size(), shared_enemies.size()],
		[rec_e1, rec_e2_default, rec_e2_xdb, seen_lens])
	# 9b) 先省略 base_table 调 has_out_rec → 再走 XDB.rec
	XXmasRecords.clear_cache()
	seen_lens.clear()
	var has_e1_default := XXmasRecords.has_out_rec("Enemies", XXmas.ENEMY_ROOT_T1)
	var rec_e1_after := XDB.rec("Enemies", XXmas.ENEMY_ROOT_T1)
	_check("provider_default_first_no_empty_pollution",
		has_e1_default
		and str(rec_e1_after.get("name", "")) == "XmasRef:" + expected_527
		and seen_lens == [shared_enemies.size()],
		[has_e1_default, rec_e1_after, seen_lens])
	# 9c) 显式传入自定义表后切回 XDB.rec 真表，表引用变化应自动作废自定义表缓存
	var custom_enemies: Array = []
	custom_enemies.resize(532)
	custom_enemies[527] = {"id": 527, "name": "MockGuardian527"}
	var rec_e1_custom := XXmasRecords.out_rec("Enemies", XXmas.ENEMY_ROOT_T1, custom_enemies)
	var rec_e1_real := XDB.rec("Enemies", XXmas.ENEMY_ROOT_T1)
	_check("provider_custom_vs_real_isolated",
		str(rec_e1_custom.get("name", "")) == "XmasRef:MockGuardian527"
		and str(rec_e1_real.get("name", "")) == "XmasRef:" + expected_527,
		[rec_e1_custom, rec_e1_real])

	XXmasRecords.reset_all()
	XXmas.reset_clock_overrides()
	XState.current = null


func _test_lobby_route_and_cross_mode_cache() -> void:
	XXmasRecords.reset_all()
	XXmas.ENABLED = true
	XXmasRecords.reload_lobby_map()

	# 注册一个模拟 B 卡大厅覆盖层：仅把 EV_TREE(84) 写入当前 Map004 副本并标注阶段；
	# keep_event 严格按入参 s 校验西游档（验证 P2-3），cache_extra 计数（验证 P2-1）
	var keep_seen_saves: Array = []
	var extra_calls := [0]
	XXmasRecords.register_lobby_overlay("test_lobby", {
		"patch_map": func(_map_id: int, data: Dictionary, ph: String) -> void:
			var events: Array = data.get("events", [])
			if not XXmasRecords.lobby_event_slot_free(events, XXmas.EV_TREE):
				return
			while events.size() <= XXmas.EV_TREE:
				events.append(null)
			events[XXmas.EV_TREE] = {"id": XXmas.EV_TREE, "name": "XmasTree:" + ph, "pages": []},
		"keep_event": func(map_id: int, ev_id: int, s) -> bool:
			keep_seen_saves.append(s)
			return XXmas.is_xiyou_save(s) and map_id == XXmas.LOBBY_MAP_ID and ev_id == XXmas.EV_TREE,
		"cache_extra": func() -> String:
			extra_calls[0] += 1
			return "ok",
	})

	var xy := _new_xiyou()
	var tq := Kit.new_game()

	# Step 1：启封档读 Map004，建立干净基线（即使日期在圣诞节当天），且不触发 cache_extra／keep_event
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	XState.current = tq
	var m_tq_0 := XDB.map(XXmas.LOBBY_MAP_ID)
	var m_tq_0_again := XDB.map(XXmas.LOBBY_MAP_ID)
	var has_ev84_tq0: bool = XXmas.EV_TREE < (m_tq_0.events as Array).size() and m_tq_0.events[XXmas.EV_TREE] != null
	_check("lobby_tq_clean_initial", not has_ev84_tq0 and is_same(m_tq_0, m_tq_0_again)
		and extra_calls[0] == 0
		and not XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, tq)
		and not XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE)
		and keep_seen_saves.is_empty(),
		[has_ev84_tq0, extra_calls[0], keep_seen_saves.size()])

	# Step 2：同进程切西游档（12-20 pre_santa）→ 缓存失效并打补丁；验证 lobby_keep_event 省略 s 与显式传 s 一致（P2-3）
	XXmas.TODAY_OVERRIDE = "2026-12-20"
	XState.current = xy
	var m_xy_pre := XDB.map(XXmas.LOBBY_MAP_ID)
	var ev_pre = m_xy_pre.events[XXmas.EV_TREE] if XXmas.EV_TREE < (m_xy_pre.events as Array).size() else null
	keep_seen_saves.clear()
	var keep_explicit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, xy)
	var keep_omitted := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE)
	var keep_tq_explicit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, tq)
	_check("lobby_xy_pre_santa", ev_pre is Dictionary and str(ev_pre.name) == "XmasTree:pre_santa"
		and keep_explicit and keep_omitted and not keep_tq_explicit
		and keep_seen_saves.size() == 2
		and is_same(keep_seen_saves[0], xy) and is_same(keep_seen_saves[1], xy),
		[keep_explicit, keep_omitted, keep_tq_explicit, keep_seen_saves.size()])

	# Step 3：同西游档跨日 12-24 → 阶段更新为 santa
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	var m_xy_santa := XDB.map(XXmas.LOBBY_MAP_ID)
	var ev_santa = m_xy_santa.events[XXmas.EV_TREE] if XXmas.EV_TREE < (m_xy_santa.events as Array).size() else null
	_check("lobby_xy_santa", ev_santa is Dictionary and str(ev_santa.name) == "XmasTree:santa")

	# Step 4：跨日 01-03 收尾与 01-06 残树
	XXmas.TODAY_OVERRIDE = "2027-01-03"
	var m_xy_grace := XDB.map(XXmas.LOBBY_MAP_ID)
	_check("lobby_xy_grace", str(m_xy_grace.events[XXmas.EV_TREE].name) == "XmasTree:grace")
	XXmas.TODAY_OVERRIDE = "2027-01-06"
	var m_xy_ended := XDB.map(XXmas.LOBBY_MAP_ID)
	_check("lobby_xy_ended", str(m_xy_ended.events[XXmas.EV_TREE].name) == "XmasTree:ended")

	# Step 5：西游 → 启封切换 → Map004 缓存立刻失效、彻底恢复无圣诞事件，且不执行 cache_extra
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	var extra_before_tq1 := int(extra_calls[0])
	XState.current = tq
	var m_tq_1 := XDB.map(XXmas.LOBBY_MAP_ID)
	var m_tq_2 := XDB.map(XXmas.LOBBY_MAP_ID)
	var has_ev84_tq1: bool = XXmas.EV_TREE < (m_tq_1.events as Array).size() and m_tq_1.events[XXmas.EV_TREE] != null
	_check("lobby_xy_to_tq_purged", not has_ev84_tq1 and is_same(m_tq_1, m_tq_2)
		and extra_calls[0] == extra_before_tq1
		and not XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, tq))

	# Step 6：启封 → 空档 → 西游 → 关开关
	XState.current = null
	var m_null := XDB.map(XXmas.LOBBY_MAP_ID)
	var has_ev84_null: bool = XXmas.EV_TREE < (m_null.events as Array).size() and m_null.events[XXmas.EV_TREE] != null
	_check("lobby_null_clean", not has_ev84_null
		and not XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, null)
		and not XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE))

	XState.current = xy
	var m_xy_back := XDB.map(XXmas.LOBBY_MAP_ID)
	_check("lobby_null_to_xy_restored", XXmas.EV_TREE < (m_xy_back.events as Array).size()
		and m_xy_back.events[XXmas.EV_TREE] is Dictionary and str(m_xy_back.events[XXmas.EV_TREE].name) == "XmasTree:santa")

	# Step 7：P2-1 回归：西游活动日读过 Map004 后，切到开始前并仅调 clear_cache()（不调 reload_lobby_map），旧覆盖须彻底作废
	XXmas.TODAY_OVERRIDE = "2026-12-19"
	XXmasRecords.clear_cache()
	var extra_before_clear := int(extra_calls[0])
	var m_xy_before := XDB.map(XXmas.LOBBY_MAP_ID)
	var has_ev84_before: bool = XXmas.EV_TREE < (m_xy_before.events as Array).size() and m_xy_before.events[XXmas.EV_TREE] != null
	_check("lobby_clear_cache_before_start_purged", not has_ev84_before and extra_calls[0] == extra_before_clear,
		[has_ev84_before, extra_calls[0], extra_before_clear])

	# Step 8：恢复活动日读一次 → 关开关 → 缓存自动失效清补丁
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	var m_xy_reopen := XDB.map(XXmas.LOBBY_MAP_ID)
	var has_ev84_reopen: bool = XXmas.EV_TREE < (m_xy_reopen.events as Array).size() and m_xy_reopen.events[XXmas.EV_TREE] != null
	XXmas.ENABLED = false
	var m_xy_off := XDB.map(XXmas.LOBBY_MAP_ID)
	var has_ev84_off: bool = XXmas.EV_TREE < (m_xy_off.events as Array).size() and m_xy_off.events[XXmas.EV_TREE] != null
	_check("lobby_disabled_clean", has_ev84_reopen and not has_ev84_off
		and not XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, xy)
		and not XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE))

	# Step 9：R2 回归（小o R1 夹具）：XState.from_dict → _become_current 读档过渡期，
	# 省略 s 必须走目标档守卫，绝不能把上一份档（西游或启封）传给 keep_event 回调
	XXmas.ENABLED = true
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	# 9a) 当前是西游档、正在读启封档（begin_load(true)）：省略 s 与显式传启封均拒绝，回调 0 次且不触发自动发现
	XXmasRecords._auto_lobby_loaded = false
	keep_seen_saves.clear()
	XState.current = xy
	XTextFix.begin_load(true)
	var load_tq_vis := XXmas.current_lobby_visible()
	var load_tq_omit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE)
	var load_tq_explicit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, tq)
	var load_tq_auto := XXmasRecords._auto_lobby_loaded
	XTextFix.end_load()
	_check("lobby_keep_load_xy_to_tq_guard",
		not load_tq_vis and not load_tq_omit and not load_tq_explicit
		and not load_tq_auto and keep_seen_saves.is_empty(),
		[load_tq_vis, load_tq_omit, load_tq_explicit, load_tq_auto, keep_seen_saves.size()])

	# 9b) 反向：当前是启封档、正在读西游档（begin_load(false)）：
	#     目标可见性为 true；省略 s 因读档期拿不到目标档对象而拒绝且回调收不到上一份启封档；显式传目标西游档通过
	keep_seen_saves.clear()
	XState.current = tq
	XTextFix.begin_load(false)
	var load_xy_vis := XXmas.current_lobby_visible()
	var load_xy_omit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE)
	var load_xy_omit_calls := keep_seen_saves.size()
	var load_xy_explicit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, xy)
	XTextFix.end_load()
	_check("lobby_keep_load_tq_to_xy_guard",
		load_xy_vis and not load_xy_omit and load_xy_omit_calls == 0
		and load_xy_explicit and keep_seen_saves.size() == 1 and is_same(keep_seen_saves[0], xy),
		[load_xy_vis, load_xy_omit, load_xy_omit_calls, load_xy_explicit, keep_seen_saves.size()])

	# 9c) 同模式切换（旧西游 → 新西游）与冷启动（null → 西游）：
	#     读档期省略 s 同样拒绝，回调绝不收到上一份旧西游档或 null；显式传目标西游档正常通过
	var xy_old := _new_xiyou()
	keep_seen_saves.clear()
	XState.current = xy_old
	XTextFix.begin_load(false)
	var load_xy2xy_omit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE)
	var load_xy2xy_omit_calls := keep_seen_saves.size()
	var load_xy2xy_explicit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, xy)
	XTextFix.end_load()
	XState.current = null
	XTextFix.begin_load(false)
	var load_cold_omit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE)
	var load_cold_omit_calls := keep_seen_saves.size()
	var load_cold_explicit := XXmasRecords.lobby_keep_event(4, XXmas.EV_TREE, xy)
	XTextFix.end_load()
	_check("lobby_keep_load_no_stale_xiyou_or_null",
		not load_xy2xy_omit and load_xy2xy_omit_calls == 0
		and load_xy2xy_explicit and not load_cold_omit and load_cold_omit_calls == 1
		and load_cold_explicit and keep_seen_saves.size() == 2
		and is_same(keep_seen_saves[0], xy) and is_same(keep_seen_saves[1], xy)
		and not is_same(keep_seen_saves[0], xy_old),
		[load_xy2xy_omit, load_xy2xy_omit_calls, load_xy2xy_explicit, load_cold_omit, load_cold_omit_calls, load_cold_explicit, keep_seen_saves.size()])

	XXmas.ENABLED = true
	XXmasRecords.reset_all()
	XXmasRecords.reload_lobby_map()
	XXmas.reset_clock_overrides()
	XState.current = null


static func _lobby_events_digest(map_data: Dictionary) -> Array:
	var out: Array = []
	var evs = map_data.get("events", [])
	if not (evs is Array):
		return out
	for i in range((evs as Array).size()):
		var ev = evs[i]
		if ev is Dictionary:
			var pages = ev.get("pages", [])
			out.append({
				"slot": i,
				"id": int(ev.get("id", -1)),
				"name": str(ev.get("name", "")),
				"x": int(ev.get("x", -1)),
				"y": int(ev.get("y", -1)),
				"note": str(ev.get("note", "")),
				"pages": (pages as Array).size() if pages is Array else -1,
			})
	return out


func _test_tianqi_zero_impact_fixture() -> void:
	# 接口审第五节＋R1 P3-2 加强：同进程「启封连续读 → 西游 → 启封连续读 → 清缓存退出活动」全链比对
	# 启封 to_dict、完整 Map004 内容与关键事件字段、缓存对象复用、cache_extra 零触发、表外查询与随机流零变化
	XXmasRecords.reset_all()
	XXmasRecords.reload_lobby_map()
	XXmas.ENABLED = true
	XXmas.NOW_OVERRIDE = "2026-12-24 23:45"

	var tq := Kit.new_game("jianxian", "war", 20261224)
	XState.current = tq
	var tq_dict_before := JSON.stringify(tq.to_dict())
	var tq_map_init := XDB.map(XXmas.LOBBY_MAP_ID)
	var tq_map_full_before := JSON.stringify(tq_map_init)
	var tq_events_before := JSON.stringify(_lobby_events_digest(tq_map_init))
	var rng0 := XTianqiRandom.save_stream(tq, "xmas_zero_impact_probe")
	var seq_before := [rng0.next_float("probe"), rng0.next_float("probe"), rng0.next_float("probe")]

	# 注册圣诞记录与带计数型 cache_extra 的大厅覆盖层
	var extra_ticks := [0]
	XXmasRecords.register_rec("Weapons", XXmas.WEAPON_TREE, {"name": "天灾圣诞树", "wtypeId": 1})
	XXmasRecords.register_rec("Armors", XXmas.ARMOR_MOUNT_SPIRIT, {"name": "圣冬雪夜灵影", "atypeId": 11, "etypeId": 16})
	XXmasRecords.register_lobby_overlay("fixture_lobby", {
		"patch_map": func(_mid: int, data: Dictionary, ph: String) -> void:
			var evs: Array = data.get("events", [])
			while evs.size() <= XXmas.EV_TREE:
				evs.append(null)
			evs[XXmas.EV_TREE] = {"id": XXmas.EV_TREE, "name": "Fixture:" + ph, "pages": []},
		"cache_extra": func() -> String:
			extra_ticks[0] += 1
			return "tick_%d" % extra_ticks[0],
	})

	# P2-1／P3-2：注册计数型 cache_extra 后，启封档连续两次读 Map004：
	# 1) 不触发自动发现也不调用 cache_extra（extra_ticks 保持 0）；
	# 2) 两次返回同一缓存对象且地图完整内容与关键事件字段零变化。
	XState.current = tq
	var tq_read_1 := XDB.map(XXmas.LOBBY_MAP_ID)
	var tq_read_2 := XDB.map(XXmas.LOBBY_MAP_ID)
	_check("fixture_tq_double_read_no_extra_and_same_cache",
		extra_ticks[0] == 0
		and not XXmasRecords._auto_lobby_loaded
		and is_same(tq_read_1, tq_read_2)
		and JSON.stringify(tq_read_1) == tq_map_full_before
		and JSON.stringify(_lobby_events_digest(tq_read_1)) == tq_events_before,
		[extra_ticks[0], XXmasRecords._auto_lobby_loaded, is_same(tq_read_1, tq_read_2)])

	# 切西游档触发完整读取与落奖
	var xy := _new_xiyou()
	XState.current = xy
	XXmas.add_wine(xy, 300)
	XXmas.set_flag(xy, "sock_qualified", true)
	var xy_w := XDB.rec("Weapons", XXmas.WEAPON_TREE)
	var xy_m := XDB.map(XXmas.LOBBY_MAP_ID)
	_check("fixture_xy_active", not xy_w.is_empty() and XXmas.EV_TREE < (xy_m.events as Array).size()
		and xy_m.events[XXmas.EV_TREE] != null and XXmas.wine(xy) == 300 and extra_ticks[0] > 0)

	# 切回启封档连续两次读 Map004，校验完整地图内容、关键事件字段、同缓存对象、零新增 cache_extra 与随机流零变化
	var ticks_before_back := int(extra_ticks[0])
	XState.current = tq
	var tq_w := XDB.rec("Weapons", XXmas.WEAPON_TREE)
	var tq_a := XDB.rec("Armors", XXmas.ARMOR_MOUNT_SPIRIT)
	var tq_map_1 := XDB.map(XXmas.LOBBY_MAP_ID)
	var tq_map_2 := XDB.map(XXmas.LOBBY_MAP_ID)
	var rng1 := XTianqiRandom.save_stream(tq, "xmas_zero_impact_probe")
	var seq_after := [rng1.next_float("probe"), rng1.next_float("probe"), rng1.next_float("probe")]
	_check("fixture_tq_zero_impact",
		tq_w.is_empty() and tq_a.is_empty()
		and extra_ticks[0] == ticks_before_back
		and is_same(tq_map_1, tq_map_2)
		and JSON.stringify(tq.to_dict()) == tq_dict_before
		and JSON.stringify(tq_map_1) == tq_map_full_before
		and JSON.stringify(_lobby_events_digest(tq_map_1)) == tq_events_before
		and seq_after == seq_before,
		[tq_w, tq_a, extra_ticks[0], ticks_before_back, is_same(tq_map_1, tq_map_2), seq_before, seq_after])

	# P2-1／P3-2：西游档先拍 12-19（活动前）干净基线 → 切 12-24 活动日读完 Map004
	# → 切回 12-19 并仅调 clear_cache()（不调 reload_lobby_map）→ 旧覆盖彻底清除且与干净基线一致
	XState.current = xy
	XXmas.reset_clock_overrides()
	XXmas.TODAY_OVERRIDE = "2026-12-19"
	XXmasRecords.reload_lobby_map()
	var xy_clean_base := XDB.map(XXmas.LOBBY_MAP_ID)
	var xy_clean_full := JSON.stringify(xy_clean_base)
	var xy_clean_events := JSON.stringify(_lobby_events_digest(xy_clean_base))
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	var xy_m_live := XDB.map(XXmas.LOBBY_MAP_ID)
	var had_ev84_live: bool = XXmas.EV_TREE < (xy_m_live.events as Array).size() and xy_m_live.events[XXmas.EV_TREE] != null
	XXmas.TODAY_OVERRIDE = "2026-12-19"
	XXmasRecords.clear_cache()
	var xy_m_before := XDB.map(XXmas.LOBBY_MAP_ID)
	var has_ev84_after_clear: bool = XXmas.EV_TREE < (xy_m_before.events as Array).size() and xy_m_before.events[XXmas.EV_TREE] != null
	_check("fixture_clear_cache_exit_phase_clean",
		had_ev84_live and not has_ev84_after_clear
		and JSON.stringify(xy_m_before) == xy_clean_full
		and JSON.stringify(_lobby_events_digest(xy_m_before)) == xy_clean_events,
		[had_ev84_live, has_ev84_after_clear])

	# 再切西游（活动日）→ 启封，确认可逆且无脏缓存
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	XState.current = xy
	var xy_w2 := XDB.rec("Weapons", XXmas.WEAPON_TREE)
	XState.current = tq
	var tq_w2 := XDB.rec("Weapons", XXmas.WEAPON_TREE)
	_check("fixture_round_switch_clean", not xy_w2.is_empty() and tq_w2.is_empty())

	XXmasRecords.reset_all()
	XXmasRecords.reload_lobby_map()
	XXmas.reset_clock_overrides()
	XState.current = null


func _test_catalog_and_helpers() -> void:
	# 核对设计稿名册数量与识别助手
	_check("catalog_counts",
		XXmas.ALL_WEAPON_IDS.size() == 2
		and XXmas.ALL_ARMOR_IDS.size() == 16
		and XXmas.SHOP_EQUIP_BASES.size() == 12
		and XXmas.SHOP_LV50_EQUIP_BASES.size() == 10
		and XXmas.SEAL_1691_EXEMPT_ARMOR_IDS.size() == 6
		and XXmas.MOUNT_DROP_IDS.size() == 4
		and XXmas.MOUNT_ALL_IDS.size() == 5
		and XXmas.TIERS.size() == 3
		and XXmas.ACHIEVEMENT_IDS.size() == 9
		and XXmas.TITLES.size() == 4)

	# 核对三档守层者参照（接口审 3.1：24 层 527、27 层 531、30 层 534＋二阶段 538）
	_check("tier_refs",
		int(XXmas.tier_info(0).ref_enemy) == 527
		and int(XXmas.tier_info(1).ref_enemy) == 531
		and int(XXmas.tier_info(2).ref_enemy) == 534
		and int(XXmas.tier_info(2).ref_enemy_phase2) == 538
		and XXmas.tier_info(9).is_empty())

	# 装备识别与 D370／武器互斥／红袜／灵影判定
	var tree := {"kind": "weapon", "base": XXmas.WEAPON_TREE}
	var bag := {"kind": "weapon", "base": XXmas.WEAPON_GIFT_BAG}
	var shadow := {"kind": "armor", "base": XXmas.ARMOR_SHADOW}
	var stocking := {"kind": "armor", "base": XXmas.ARMOR_STOCKING}
	var spirit := {"kind": "armor", "base": XXmas.ARMOR_MOUNT_SPIRIT}
	var plain := {"kind": "armor", "base": 1}
	_check("gear_helpers",
		XXmas.is_xmas_gear(tree) and XXmas.is_xmas_gear(bag) and XXmas.is_xmas_gear(shadow)
		and XXmas.is_xmas_gear(stocking) and XXmas.is_xmas_gear(spirit) and not XXmas.is_xmas_gear(plain)
		and XXmas.is_xmas_weapon_conflict(tree, bag) and XXmas.is_xmas_weapon_conflict(bag, tree)
		and not XXmas.is_xmas_weapon_conflict(tree, tree)
		and XXmas.is_seal_1691_exempt(shadow) and XXmas.is_seal_1691_exempt(spirit) and not XXmas.is_seal_1691_exempt(stocking)
		and XXmas.is_stocking(stocking) and not XXmas.is_stocking(spirit)
		and XXmas.is_spirit_mount(spirit) and XXmas.is_xmas_mount(spirit) and not XXmas.is_xmas_mount(shadow)
		and XXmas.is_xmas_troop(XXmas.TROOP_ROOT_T1) and XXmas.is_xmas_troop(XXmas.TROOP_TOP_T3) and not XXmas.is_xmas_troop(1)
		and str(XXmas.title_def(XXmas.TITLE_VIGIL).name) == "守岁人")


func _run() -> void:
	kit = Kit.new("xiyou_xmas_core")
	_test_calendar_and_window()
	_test_save_guard_and_flags()
	_test_records_and_collisions()
	_test_lobby_route_and_cross_mode_cache()
	_test_tianqi_zero_impact_fixture()
	_test_catalog_and_helpers()
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()
	XXmasRecords.reset_all()
	XXmasRecords.reload_lobby_map()
	XState.current = null
	kit.teardown()
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
