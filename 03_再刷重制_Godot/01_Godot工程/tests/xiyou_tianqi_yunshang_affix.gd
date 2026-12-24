extends Node
## T827（D460）云裳天衣接入装备随机词条专项：
## 1. 天启篇裁制：品质沿用神话表（7 槽、特≤3、传≤2）、开工按 max(req_level, 云裳等级) 定阶并锁定（不随升级涨）、确定性流防 SL、织神天梭不接、白板照现有规则。
## 2. 重铸与异化：允许重铸（同阶不重、不出稀有、支持锁洗），禁止刻印异化（老已刻印件不销毁、仍可净化），回退开关有效。
## 3. 老天衣迁移：背包（含锁定＋宝珠、旧二阶件）、身上、方桌仓库、未领订单、星级仓库全部按 _yunUid 确定性重出一次，前后件数与编号一致、多次冷读结果不变、幂等。
## 4. 星级仓库跨模式隔离：西游天衣与天启天衣互不可见、互不可取。
## 5. 界面数据：详情牌四节（自带/神纹/随机词条/说明）、旧说明卡、装备对比、天衣铺文案、进阶选材显示词条并拦锁定件。
## 6. 西游档零改动：开关开／关逐字段比对裁制、天衣铺、说明卡、进阶完全一致。

const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")
const DIR := "user://test_xiyou_tianqi_yunshang_affix"
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _frames(n := 2) -> void:
	for _i in n:
		await get_tree().process_frame


func _clean_dir() -> void:
	var d := ProjectSettings.globalize_path(DIR)
	DirAccess.make_dir_recursive_absolute(d)
	var da := DirAccess.open(d)
	if da != null:
		da.list_dir_begin()
		var f := da.get_next()
		while f != "":
			if not da.current_is_dir():
				DirAccess.remove_absolute(d.path_join(f))
			f = da.get_next()
		da.list_dir_end()


func _setup_paths() -> void:
	_clean_dir()
	XSave.dir_override = ProjectSettings.globalize_path(DIR)
	XConfig.path_override = XSave.dir().path_join("options.json")
	XYunshangOrders.path_override = XSave.dir().path_join(XYunshangOrders.FILE)
	XYunshangOrders.reload()
	XStarWarehouse.path_override = XSave.dir().path_join("star_warehouse.json")
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear.clear()
	XStarWarehouse._pets.clear()
	XStarWarehouse._pending.clear()
	XStarWarehouse._owners.clear()


func _tq_state(diff := "lianyu", cloud_lv := 75, cloud_stage := 2) -> XState:
	var lineup := [1, 2, 3, 4, 5]
	var s := XTianqi.start_new_game(3, diff, lineup)
	XTianqi.take_pending()
	s.actor_max_level = 99
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	XYunshang.recruit(s)
	var c := s.actor(XYunshang.ACTOR)
	c.change_level_mv(cloud_lv)
	s.actor_advance[XYunshang.ACTOR] = cloud_stage
	XYunshang.sync(c)
	s.actor(1).change_level_mv(cloud_lv)
	s.gain_item(XYunshangOrders.SILK, 200)
	s.gain_item(XYunshangOrders.SHARD, 500)
	s.gold = 9999999
	s.map_id = 0
	XState.current = s
	return s


func _craft_and_claim(s: XState, seed_roll := 0.0) -> Dictionary:
	var old_force := XGear.force_roll
	if seed_roll >= 0.0:
		XGear.force_roll = seed_roll
	var err := XYunshangOrders.submit(s)
	XGear.force_roll = old_force
	if err != "":
		return {"error": err}
	var p = XYunshangOrders.profile(s)
	var uid := str(p.order.spec._yunUid)
	for i in range(XYunshangOrders.PROGRESS):
		XYunshangOrders.progress(s, "t827:%s:%d" % [uid, i])
	err = XYunshangOrders.claim(s)
	if err != "":
		return {"error": err}
	return XYunshangOrders.find_uid(s, uid)


func _affix_sig(list) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(list if list is Array else [])))


func _layer_count(list: Array, layer: String) -> int:
	return list.filter(func(a): return str(T.affix(str(a.key)).get("layer", "")) == layer).size()


func _run() -> void:
	XMessageBox.auto = true
	seed(20261216)
	_setup_paths()
	await _test_craft_and_tiers()
	_setup_paths()
	_test_reforge_and_alien()
	_setup_paths()
	_test_migration_and_antisl()
	_setup_paths()
	_test_star_warehouse_isolation()
	_setup_paths()
	await _test_p2_1_old_order_lock()
	_setup_paths()
	_test_p2_2_star_old_cross_save()
	_setup_paths()
	_test_p2_3_star_isolation_legacy()
	_setup_paths()
	await _test_p3_fixes()
	_setup_paths()
	await _test_ui_views()
	_setup_paths()
	await _test_xiyou_zero_change()
	_clean_dir()
	XSave.dir_override = ""
	XConfig.path_override = ""
	XYunshangOrders.path_override = ""
	XYunshangOrders.reload()
	XStarWarehouse.path_override = ""
	XStarWarehouse._loaded_path = "<unloaded>"
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 1. 天启裁制：品质表 7 槽、按云裳等级定阶锁定、防 SL、织神天梭不接、白板不变 ----
func _test_craft_and_tiers() -> void:
	var s := _tq_state("lianyu", 45, 1)
	var relic_list := s.gear.filter(func(e): return XYunshang.relic_item(e))
	_check("craft.relic_no_affix", not relic_list.is_empty() and not relic_list[0].has("tianqi_affixes"), relic_list)

	# 45 级裁制 → 二阶
	var r45 := _craft_and_claim(s, -1.0)
	_check("craft.45_ok", XYunshang.is_robe(r45), r45.get("error", ""))
	var aff45: Array = r45.get("tianqi_affixes", [])
	_check("craft.45_slots_mythic", aff45.size() == T.slot_count("shenhua"), [aff45.size(), T.slot_count("shenhua")])
	_check("craft.45_tier2", not aff45.is_empty() and aff45.all(func(a): return int(a.tier) == 2), aff45)
	_check("craft.45_ver", int(r45.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER, r45.get("tq_robe_affix_v"))
	var fangju_keys := T.candidates("base", "fangju") + T.candidates("special", "fangju") + T.candidates("legendary", "fangju")
	_check("craft.45_fangju_only", aff45.all(func(a): return fangju_keys.has(str(a.key))), aff45)
	_check("craft.45_special_cap", _layer_count(aff45, "special") <= T.per_item_max("special", "shenhua"), _layer_count(aff45, "special"))
	_check("craft.45_legendary_cap", _layer_count(aff45, "legendary") <= T.per_item_max("legendary", "shenhua"), _layer_count(aff45, "legendary"))
	_check("craft.45_no_4282_affixids", (r45.get("affixIds", []) as Array).is_empty(), r45.get("affixIds"))

	# 云裳升到 65 级：旧件保持二阶不涨，新裁变三阶
	var c := s.actor(XYunshang.ACTOR)
	c.change_level_mv(65)
	XYunshang.sync(c)
	_check("craft.45_locked_after_levelup", aff45.all(func(a): return int(a.tier) == 2), aff45)
	var r65 := _craft_and_claim(s, -1.0)
	var aff65: Array = r65.get("tianqi_affixes", [])
	_check("craft.65_tier3", aff65.size() == T.slot_count("shenhua") and aff65.all(func(a): return int(a.tier) == 3), aff65)

	# 云裳升到 75 级：开工即定好四阶写进 order.spec，领取前读档不重出
	c.change_level_mv(75)
	XYunshangOrders.transaction(s, func(p): p.stage = 2)
	XYunshang.sync(c)
	_check("craft.submit_75_ok", XYunshangOrders.submit(s) == "")
	var order_spec: Dictionary = XYunshangOrders.profile(s).order.spec.duplicate(true)
	var order_aff: Array = order_spec.get("tianqi_affixes", [])
	_check("craft.order_spec_tier4", order_aff.size() == T.slot_count("shenhua") and order_aff.all(func(a): return int(a.tier) == 4), order_aff)
	for i in range(XYunshangOrders.PROGRESS):
		XYunshangOrders.progress(s, "t827:75:%d" % i)
	# 存盘在领取前，领取后再冷读并重领：词条一字不差
	_check("craft.save_pre_claim", XSave.save(1))
	_check("craft.claim_75_first", XYunshangOrders.claim(s) == "")
	var r75_a := XYunshangOrders.find_uid(s, str(order_spec._yunUid))
	_check("craft.75_matches_order", JSON.stringify(r75_a.get("tianqi_affixes", [])) == JSON.stringify(order_aff))
	# T903：启封订单改存本档（不写外部账本），冷读领取前存档需重新领取，且词条与首次领取一字不差、不重出不多得
	_check("craft.load_pre_claim", XSave.load_slot(1))
	_check("craft.reclaim_after_reload", XYunshangOrders.claim(XState.current) == "")
	var r75_b := XYunshangOrders.find_uid(XState.current, str(order_spec._yunUid))
	_check("craft.75_after_reload_same", not r75_b.is_empty() and _affix_sig(r75_b.get("tianqi_affixes", [])) == _affix_sig(order_aff))

	# 白板仍按神话 2.0 系数（未改 1.8）
	var p75 := XTianqiGear.effective_params(r75_b)
	var base_tpl := XGear.template("armor", int(r75_b.base))
	var p_base := XTianqiGear.effective_params(base_tpl)
	_check("craft.whiteboard_unchanged", p75 == p_base and float(p75[0]) > 35000.0, [p75, p_base])

	# 穿上天衣，XTianqiAffixBattle 汇总识别随机词条
	XState.current.actor(1).change_level_mv(75)
	var slot := XState.current.actor(1).equip_slots().find(4)
	_check("craft.equip_ok", XEquipment.change(XState.current, XState.current.actor(1), slot, r75_b))
	var personal := XTianqiAffixBattle.personal(XState.current.actor(1))
	_check("craft.battle_recognizes_affix", not personal.is_empty(), personal)
	await _frames(1)


# ---- 2. 重铸允许＋异化禁刻印（旧异化件不销毁、可净化）----
func _test_reforge_and_alien() -> void:
	var s := _tq_state("zhengdao", 75, 2)
	var r := _craft_and_claim(s, -1.0)
	_check("reforge.in_targets", XTianqiReforge.targets(s).any(func(e): return is_same(e, r)))
	var old_tier := int(r.tianqi_affixes[0].tier)
	var res := XTianqiReforge.reforge(s, r, 0)
	_check("reforge.single_ok", res.has("ok"), res)
	_check("reforge.keeps_tier", int(r.tianqi_affixes[0].tier) == old_tier, r.tianqi_affixes[0])
	var lock_res := XTianqiReforge.reforge_locked(s, r, 0)
	_check("reforge.lock_ok", lock_res.has("ok"), lock_res)

	# 禁止刻印异化
	s.gain_item(XAlienation.stone_id(), 10)
	var war_key := str(XTianqiAlienGear.line_keys("war")[0])
	XTianqiAlienGear.add_core(s, "war", war_key, "huaxing", "test")
	_check("alien.body_ok_false", not XTianqiAlienGear.body_ok(r))
	_check("alien.not_in_engrave_targets", not XTianqiAlienGear.engrave_targets(s).any(func(e): return is_same(e, r)))
	var eng := XTianqiAlienGear.engrave(s, 0, r)
	_check("alien.engrave_blocked", eng.has("error"), eng)

	# 回退开关关掉时恢复允许
	XTianqiAlienGear.BLOCK_YUNSHANG_ROBE = false
	_check("alien.rollback_allows", XTianqiAlienGear.body_ok(r))
	XTianqiAlienGear.BLOCK_YUNSHANG_ROBE = true

	# 老已刻印天衣：不销毁，可净化
	var old_alien := _craft_and_claim(s, -1.0)
	var plain_before := str(old_alien.name)
	var att := XTianqiAlienGear.attach(s, old_alien, "war", "huaxing", war_key)
	_check("alien.legacy_attached", att.has("ok") and not XAlienation.mark(old_alien).is_empty(), att)
	old_alien.erase("tq_robe_affix_v")  # 模拟老档未迁移的已异化天衣
	var st := XTianqiAffixRoll.backfill_yunshang_robes(s)
	_check("alien.legacy_migrated_not_destroyed", st.migrated == 1 and not XAlienation.mark(old_alien).is_empty() and str(old_alien.name).contains(plain_before), [st, old_alien.name])
	var pur := XTianqiAlienGear.purify(s, old_alien)
	_check("alien.legacy_purify_ok", pur.has("ok") and XAlienation.mark(old_alien).is_empty() and str(old_alien.name) == plain_before, [pur, old_alien.name])


# ---- 3. 老档 5 处位置全量确定性迁移（件数与编号一致、防 SL、幂等）----
func _test_migration_and_antisl() -> void:
	var s := _tq_state("lianyu", 75, 2)
	# 造 4 件旧天衣放 3 处（背包锁定＋宝珠件、背包旧二阶件、身上件、方桌仓库件）
	var make_old_robe := func(base_id: int, uid: String, locked: bool, old_tier2: bool) -> Dictionary:
		var item := XGear.template("armor", base_id)
		item._yunUid = uid
		item._yunRobeKey = base_id - XYunshang.ROBE_FIRST
		item._yunEquipmentCap = 75
		if locked:
			item.name = XItemMarks.LOCK + str(item.name)
		if old_tier2:
			XTianqiAffixRoll.set_affixes(item, [{"key": "mhp", "tier": 2, "grade": "normal", "extra": {}}])
			item["tq_reforges"] = 4
		s.register_gear(item)
		item["augmentSlotItems"] = ["item:100"]
		return item

	var bag_locked: Dictionary = make_old_robe.call(7920, "uid-old-bag-lock", true, false)
	var bag_tier2: Dictionary = make_old_robe.call(7921, "uid-old-bag-t2", false, true)
	var worn_robe: Dictionary = make_old_robe.call(7922, "uid-old-worn", false, false)
	var wh_robe: Dictionary = make_old_robe.call(7923, "uid-old-wh", false, false)
	s.gear.append(bag_locked)
	s.gear.append(bag_tier2)
	s.gear.append(worn_robe)
	s.gear.append(wh_robe)
	var body_slot := s.actor(1).equip_slots().find(4)
	_check("mig.wear_old", XEquipment.change(s, s.actor(1), body_slot, worn_robe))
	XWarehouse.create(s, "<t827_wh:50>")
	_check("mig.deposit_wh_old", XWarehouse.deposit(s, "armor", wh_robe))

	# 再造 1 笔旧未领订单（order.spec 无词条无版本标记）
	var order_spec := XGear.template("armor", 7924)
	order_spec._yunUid = "uid-old-order"
	order_spec._yunRobeKey = 4
	order_spec._yunEquipmentCap = 75
	XYunshangOrders.transaction(s, func(p):
		p.order = {"id": "ord-old-1", "spec": order_spec, "progress": XYunshangOrders.PROGRESS, "roundTokens": []})

	# 记录迁移前件数和全部编号
	var collect_ids := func(st: XState) -> Dictionary:
		var uids := []
		var iids := []
		for e in XTianqiRandom.all_gear(st):
			if XYunshang.is_robe(e):
				uids.append(str(e.get("_yunUid", "")))
				iids.append(str(e.get("instanceId", "")))
		uids.sort()
		iids.sort()
		return {"count": uids.size(), "uids": uids, "iids": iids}
	var before: Dictionary = collect_ids.call(s)
	_check("mig.before_count_4", before.count == 4, before)

	# 存成未迁移老档（直接写槽 2，跳过内存迁移）
	_check("mig.save_old", XSave.save(2))

	# 第一次冷读：4 件全部重出到四阶 7 槽
	_check("mig.load_1", XSave.load_slot(2))
	var s1 := XState.current
	var after1: Dictionary = collect_ids.call(s1)
	_check("mig.count_and_ids_unchanged", after1 == before, [before, after1])

	var snap1 := {}
	for e in XTianqiRandom.all_gear(s1):
		if XYunshang.is_robe(e):
			var u := str(e.get("_yunUid", ""))
			snap1[u] = JSON.stringify(e.get("tianqi_affixes", []))
			var aff: Array = e.get("tianqi_affixes", [])
			_check("mig.ver_" + u, int(e.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER)
			_check("mig.tier4_slots7_" + u, aff.size() == T.slot_count("shenhua") and aff.all(func(a): return int(a.tier) == 4), [u, aff.size()])
	var lk := XYunshangOrders.find_uid(s1, "uid-old-bag-lock")
	_check("mig.keep_lock_and_orb", XAlienation.locked(lk) and lk.get("augmentSlotItems") == ["item:100"], [lk.get("name"), lk.get("augmentSlotItems")])
	var t2 := XYunshangOrders.find_uid(s1, "uid-old-bag-t2")
	_check("mig.reset_reforges", not t2.has("tq_reforges"), t2.get("tq_reforges"))

	# 第二次冷读同一老档（模拟反复 SL）：重出结果逐字一致
	_check("mig.load_2", XSave.load_slot(2))
	var s2 := XState.current
	var snap2 := {}
	for e in XTianqiRandom.all_gear(s2):
		if XYunshang.is_robe(e):
			snap2[str(e.get("_yunUid", ""))] = JSON.stringify(e.get("tianqi_affixes", []))
	_check("mig.antisl_identical", snap1 == snap2, [snap1, snap2])

	# 存档后再读（幂等：不再重出）
	_check("mig.save_after", XSave.save(3))
	_check("mig.load_after", XSave.load_slot(3))
	var idemp := XTianqiAffixRoll.backfill_yunshang_robes(XState.current)
	_check("mig.idempotent", idemp.migrated == 0 and idemp.skipped == 4, idemp)

	# 旧未领订单领取：自动按 _yunUid 重出四阶 7 槽，且读档重领一致
	_check("mig.claim_old_order", XYunshangOrders.claim(XState.current) == "")
	var claimed := XYunshangOrders.find_uid(XState.current, "uid-old-order")
	_check("mig.claimed_order_migrated", int(claimed.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER \
		and (claimed.get("tianqi_affixes", []) as Array).size() == T.slot_count("shenhua") \
		and (claimed.get("tianqi_affixes", []) as Array).all(func(a): return int(a.tier) == 4), claimed.get("tianqi_affixes"))


# ---- 4. 星级仓库跨模式隔离（西游↔天启互不可见、互不可取）----
func _test_star_warehouse_isolation() -> void:
	# 先在西游档存一件西游天衣
	var sx := XState.new_game_blank()
	sx.actor_max_level = 99
	XState.current = sx
	var xrobe := XGear.template("armor", 7920)
	xrobe._yunUid = "uid-xiyou-star"
	sx.register_gear(xrobe)
	sx.gear.append(xrobe)
	_check("star.xiyou_deposit_ok", XStarWarehouse.deposit_gear(sx, xrobe) == "")
	_check("star.xiyou_no_tq_key", not xrobe.has("tq_robe_star_tq"))

	# 切到天启档存 1 件新天启天衣 ＋ 1 件旧天启天衣（无版本号，带旧 tianqi_affixes）
	var st := _tq_state("lianyu", 75, 2)
	var trobe := _craft_and_claim(st, -1.0)
	var trobe_old := XGear.template("armor", 7925)
	trobe_old._yunUid = "uid-tq-star-old"
	XTianqiAffixRoll.set_affixes(trobe_old, [{"key": "mhp", "tier": 2, "grade": "normal", "extra": {}}])
	st.register_gear(trobe_old)
	st.gear.append(trobe_old)
	_check("star.tq_deposit_new_ok", XStarWarehouse.deposit_gear(st, trobe) == "")
	_check("star.tq_deposit_old_ok", XStarWarehouse.deposit_gear(st, trobe_old) == "")

	# 天启档只看得到 2 件天启天衣，看不到也取不到西游天衣
	var tq_list := XStarWarehouse.withdrawable_gear()
	_check("star.tq_sees_only_tq", tq_list.size() == 2 and not tq_list.any(func(e): return str(e.get("_yunUid", "")) == "uid-xiyou-star"), tq_list.size())
	_check("star.tq_cannot_withdraw_xiyou", not XStarWarehouse.withdraw_gear(st, xrobe))
	# 天启档取出旧天启天衣时自动按装备自身确定性重出到新版本（7925 旧二阶→二阶 7 槽，不依赖取件档等级）
	_check("star.tq_withdraw_old_migrates", XStarWarehouse.withdraw_gear(st, trobe_old))
	var got_old := XYunshangOrders.find_uid(st, "uid-tq-star-old")
	_check("star.tq_old_now_v1_tier2", int(got_old.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER \
		and (got_old.get("tianqi_affixes", []) as Array).size() == T.slot_count("shenhua") \
		and (got_old.get("tianqi_affixes", []) as Array).all(func(a): return int(a.tier) == 2), got_old.get("tianqi_affixes"))
	_check("star.tq_can_withdraw_false_for_xiyou", not XStarWarehouse.can_withdraw_gear(st, xrobe))

	# 切回西游档：只看得到西游天衣，看不到也取不到天启天衣
	XState.current = sx
	var xy_list := XStarWarehouse.withdrawable_gear()
	_check("star.xiyou_sees_only_xiyou", xy_list.size() == 1 and str(xy_list[0].get("_yunUid", "")) == "uid-xiyou-star", xy_list.size())
	_check("star.xiyou_cannot_withdraw_tq", not XStarWarehouse.withdraw_gear(sx, trobe))
	_check("star.xiyou_withdraw_own_ok", XStarWarehouse.withdraw_gear(sx, xrobe))


# ---- 4B. R1 P2-1：旧未领订单锁阶写回账本、铺面一致、旧 grant 迁移与写盘失败保护 ----
func _test_p2_1_old_order_lock() -> void:
	# 场景 A：40 级老档读档迁移锁定二阶 → 升到 80 级铺面仍显示二阶 → 领取仍得二阶 → 读 1 号档重放一致
	var s := _tq_state("lianyu", 40, 1)
	var old_spec := XGear.template("armor", 7920)
	old_spec._yunUid = "uid-p2-1-a"
	old_spec._yunRobeKey = 0
	old_spec._yunEquipmentCap = 75
	XTianqiAffixRoll.set_affixes(old_spec, [{"key": "mhp", "tier": 2, "grade": "normal", "extra": {}}])
	old_spec.erase("tq_robe_affix_v")
	XYunshangOrders.transaction(s, func(p):
		p.order = {"id": "ord-p2-1-a", "spec": old_spec, "progress": XYunshangOrders.PROGRESS, "roundTokens": []})
	_check("p2_1.a_save_lv40", XSave.save(1))

	# 40 级冷读 1 号档：after_load 将旧订单迁移为二阶 7 槽并写回账本锁死
	_check("p2_1.a_load_lv40", XSave.load_slot(1))
	var s1 := XState.current
	XYunshangOrders.reload()
	var locked_spec: Dictionary = XYunshangOrders.profile(s1).order.spec.duplicate(true)
	var locked_aff: Array = locked_spec.get("tianqi_affixes", [])
	_check("p2_1.a_ledger_locked_v1_tier2", int(locked_spec.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER \
		and locked_aff.size() == T.slot_count("shenhua") and locked_aff.all(func(a): return int(a.tier) == 2), locked_aff)

	# 升到 80 级：铺面显示的阶位仍是二阶，领取到的也是同一套二阶
	var c1 := s1.actor(XYunshang.ACTOR)
	c1.change_level_mv(80)
	XYunshang.sync(c1)
	var shop_a := XYunshangShop.new()
	add_child(shop_a)
	await _frames(3)
	_check("p2_1.a_shop_lv80_still_tier2", str(shop_a.win.info[1]).contains("（二阶）"), shop_a.win.info)
	shop_a.queue_free()
	await _frames(2)

	_check("p2_1.a_claim_lv80_ok", XYunshangOrders.claim(s1) == "")
	var got_a := XYunshangOrders.find_uid(s1, "uid-p2-1-a")
	_check("p2_1.a_claim_lv80_still_tier2", JSON.stringify(got_a.get("tianqi_affixes", [])) == JSON.stringify(locked_aff) \
		and (got_a.get("tianqi_affixes", []) as Array).all(func(a): return int(a.tier) == 2), got_a.get("tianqi_affixes"))

	# T903：启封订单存本档不写外部账本；保存后冷读领完后的档，件数与词条逐字一致；冷读领取前 1 号档仍是未领状态不跨档重放
	_check("p2_1.a_save_after_claim", XSave.save(2) and XSave.load_slot(2))
	var replayed_a := XYunshangOrders.find_uid(XState.current, "uid-p2-1-a")
	_check("p2_1.a_replay_same_as_claim", _affix_sig(replayed_a.get("tianqi_affixes", [])) == _affix_sig(locked_aff), [replayed_a.get("tianqi_affixes"), locked_aff])
	_check("p2_1.a_reload_slot1", XSave.load_slot(1) and XYunshangOrders.find_uid(XState.current, "uid-p2-1-a").is_empty())

	# 场景 B（复核报告原复现路径）：不经 40 级读档，直接 40 级存 4 号档 → 升 80 级直接领取 → 再冷读 4 号档（40 级）
	_setup_paths()
	var sb := _tq_state("lianyu", 40, 1)
	var old_spec_b := XGear.template("armor", 7920)
	old_spec_b._yunUid = "uid-p2-1-b"
	old_spec_b._yunRobeKey = 0
	old_spec_b._yunEquipmentCap = 75
	XTianqiAffixRoll.set_affixes(old_spec_b, [{"key": "mhp", "tier": 2, "grade": "normal", "extra": {}}])
	old_spec_b.erase("tq_robe_affix_v")
	XYunshangOrders.transaction(sb, func(p):
		p.order = {"id": "ord-p2-1-b", "spec": old_spec_b, "progress": XYunshangOrders.PROGRESS, "roundTokens": []})
	_check("p2_1.b_save_lv40", XSave.save(4))
	sb.actor(XYunshang.ACTOR).change_level_mv(80)
	XYunshang.sync(sb.actor(XYunshang.ACTOR))
	# 80 级时铺面尾缀显示四阶（与即将迁移领取的一致，不误报旧二阶）
	var ord_b = XYunshangOrders.order(sb)
	_check("p2_1.b_suffix_matches_claim", XTianqiAffixText.order_tier_suffix(ord_b, sb) == "（四阶）", XTianqiAffixText.order_tier_suffix(ord_b, sb))
	_check("p2_1.b_claim_lv80_ok", XYunshangOrders.claim(sb) == "")
	var got_b := XYunshangOrders.find_uid(sb, "uid-p2-1-b")
	var aff_b_str := JSON.stringify(got_b.get("tianqi_affixes", []))
	_check("p2_1.b_claim_lv80_tier4", (got_b.get("tianqi_affixes", []) as Array).all(func(a): return int(a.tier) == 4))
	# T903：启封订单存本档；存盘后冷读已领档仍是同一套四阶，冷读领取前 4 号档仍是未领订单不跨档重放
	_check("p2_1.b_save_after_claim", XSave.save(6) and XSave.load_slot(6))
	var rep_b := XYunshangOrders.find_uid(XState.current, "uid-p2-1-b")
	_check("p2_1.b_replay_identical", _affix_sig(rep_b.get("tianqi_affixes", [])) == _affix_sig(got_b.get("tianqi_affixes", [])), [rep_b.get("tianqi_affixes"), aff_b_str])
	_check("p2_1.b_reload_lv40_same", XSave.load_slot(4) and XYunshangOrders.find_uid(XState.current, "uid-p2-1-b").is_empty())

	# 场景 C（T903＋P3-3）：启封本地模式下旧 journal.grant 重放即发出并迁移锁定 v1，已结清流水自动裁空，不写外部账本；
	# 写盘失败保护仅在回退开关 TIANQI_LOCAL=false（外部账本模式）下适用
	_setup_paths()
	var sc := _tq_state("lianyu", 40, 1)
	var old_g := XGear.template("armor", 7921)
	old_g._yunUid = "uid-p2-1-c"
	old_g._yunRobeKey = 1
	old_g._yunEquipmentCap = 75
	XTianqiAffixRoll.set_affixes(old_g, [{"key": "mhp", "tier": 2, "grade": "normal", "extra": {}}])
	old_g.erase("tq_robe_affix_v")
	XYunshangOrders.transaction(sc, func(p):
		p.journal.append({"grant": old_g, "order": "ord-old-g"}))
	_check("p2_1.c_save_slot5", XSave.save(5))
	_check("p2_1.c_load_slot5", XSave.load_slot(5))
	var p_c = XYunshangOrders.profile(XState.current)
	var g_locked: Dictionary = XYunshangOrders.find_uid(XState.current, "uid-p2-1-c")
	_check("p2_1.c_journal_grant_migrated", int(g_locked.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER \
		and (g_locked.get("tianqi_affixes", []) as Array).size() == T.slot_count("shenhua")
		and (p_c.journal as Array).is_empty()
		and not FileAccess.file_exists(XYunshangOrders.path()), [g_locked.get("tianqi_affixes"), p_c.journal])
	# 回退开关 TIANQI_LOCAL = false 下验证外部账本写盘失败保护照常
	XYunshangOrders.TIANQI_LOCAL = false
	var sc_off := _tq_state("lianyu", 40, 1)
	XYunshangOrders.transaction(sc_off, func(p):
		p.journal.append({"grant": old_g.duplicate(true), "order": "ord-old-g-off"}))
	var orig_path := XYunshangOrders.path_override
	XYunshangOrders.path_override = ProjectSettings.globalize_path(DIR)
	XYunshangOrders._loaded_path = XYunshangOrders.path()
	var fail_ok := XYunshangOrders.migrate_tianqi_ledger(sc_off)
	_check("p2_1.c_write_fail_no_corrupt", not fail_ok and XYunshangOrders.storage_error == "", [fail_ok, XYunshangOrders.storage_error])
	XYunshangOrders.path_override = orig_path
	XYunshangOrders.reload()
	XYunshangOrders.TIANQI_LOCAL = true


# ---- 4C. R1 P2-2：星级仓库旧件跨档取出确定性（不同等级、不同种子、不同难度完全相同）----
func _test_p2_2_star_old_cross_save() -> void:
	# 造两件旧天启天衣直接塞进星级仓库文件（冷加载模拟旧版仓库）：
	# 1) 有 _yunUid、带旧二阶词条、无版本标记；2) 无 _yunUid、带 tq_seed_id、无词条无版本标记
	var r_uid := XGear.template("armor", 7920)
	r_uid._yunUid = "uid-p2-2-cross"
	r_uid._yunRobeKey = 0
	r_uid["tq_seed_id"] = "0123456789abcdef"
	XTianqiAffixRoll.set_affixes(r_uid, [{"key": "mhp", "tier": 2, "grade": "normal", "extra": {}}])
	r_uid.erase("tq_robe_affix_v")

	var r_anon := XGear.template("armor", 7929)  # req_level 50 → 二阶（30～59）
	r_anon._yunRobeKey = 9
	r_anon["tq_seed_id"] = "fedcba9876543210"
	r_anon.erase("_yunUid")
	r_anon.erase("tq_robe_affix_v")

	var raw_wh := {"version": 1, "mode": "xiyou", "gear": [r_uid, r_anon], "pets": []}
	_check("p2_2.write_raw_wh", XSaveSeal.write_file(XStarWarehouse.path(), JSON.stringify(raw_wh)))

	var profiles := [
		["lv40_s1_jx", "jianxian", 40, 1001],
		["lv80_s1_jx", "jianxian", 80, 1001],
		["lv80_s2_ly", "lianyu", 80, 2002],
		["lv80_s3_zd", "zhengdao", 80, 3003],
	]
	var snaps_uid := []
	var snaps_anon := []
	for prof in profiles:
		# 冷重载星级仓库（未存档退出的 pending 自动退回原件）
		XStarWarehouse._loaded_path = "<unloaded>"
		XStarWarehouse._gear.clear()
		XStarWarehouse._pending.clear()
		XStarWarehouse._owners.clear()
		var st := _tq_state(str(prof[1]), int(prof[2]), 2)
		st.orb_seed = int(prof[3])
		var list := XStarWarehouse.withdrawable_gear()
		_check("p2_2.list_has_2_" + str(prof[0]), list.size() == 2, list.size())
		var g0_arr := list.filter(func(e): return int(e.get("base", 0)) == 7920)
		var g1_arr := list.filter(func(e): return int(e.get("base", 0)) == 7929)
		var g0: Dictionary = g0_arr[0] if not g0_arr.is_empty() else {}
		var g1: Dictionary = g1_arr[0] if not g1_arr.is_empty() else {}
		_check("p2_2.withdraw_uid_" + str(prof[0]), not g0.is_empty() and XStarWarehouse.withdraw_gear(st, g0))
		_check("p2_2.withdraw_anon_" + str(prof[0]), not g1.is_empty() and XStarWarehouse.withdraw_gear(st, g1))
		snaps_uid.append(JSON.stringify(g0.get("tianqi_affixes", [])))
		snaps_anon.append(JSON.stringify(g1.get("tianqi_affixes", [])))
		_check("p2_2.uid_v1_tier2_" + str(prof[0]), int(g0.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER \
			and (g0.get("tianqi_affixes", []) as Array).size() == T.slot_count("shenhua") \
			and (g0.get("tianqi_affixes", []) as Array).all(func(a): return int(a.tier) == 2))
		_check("p2_2.anon_v1_tier2_" + str(prof[0]), int(g1.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER \
			and (g1.get("tianqi_affixes", []) as Array).size() == T.slot_count("shenhua") \
			and (g1.get("tianqi_affixes", []) as Array).all(func(a): return int(a.tier) == 2))
	_check("p2_2.uid_all_4_saves_identical", snaps_uid.all(func(x): return x == snaps_uid[0]), snaps_uid)
	_check("p2_2.anon_all_4_saves_identical", snaps_anon.all(func(x): return x == snaps_anon[0]), snaps_anon)


# ---- 4D. R1 P2-3：星级仓库两档隔离（西游残留天启件剥离取回、天启旧无词条件可取、无标记老件确定归属）----
func _test_p2_3_star_isolation_legacy() -> void:
	# 1. 西游档背包里带着天启词条残留的旧天衣：写盘失败完整回滚；成功存入后西游档能取回且不带天启词条和词条说明行
	var sx := XState.new_game_blank()
	sx.actor_max_level = 99
	XState.current = sx
	var leak_robe := XGear.template("armor", 7920)
	var orig_desc := str(leak_robe.get("description", ""))
	leak_robe._yunUid = "uid-p2-3-xiyou-leak"
	XTianqiAffixRoll.set_affixes(leak_robe, [{"key": "mhp", "tier": 4, "grade": "perfect", "extra": {}}])
	leak_robe["tq_robe_affix_v"] = 1
	leak_robe["tq_robe_star_tq"] = true
	leak_robe["tq_seed_id"] = "1122334455667788"
	leak_robe["tq_reforges"] = 3
	sx.register_gear(leak_robe)
	sx.gear.append(leak_robe)
	var snap_before := JSON.stringify(leak_robe)

	# 写盘失败：完整回滚，残留件丝毫不损
	XStarWarehouse.ensure_loaded()
	XStarWarehouse.seal_failed = true
	_check("p2_3.leak_write_fail_blocked", XStarWarehouse.deposit_gear(sx, leak_robe) != "")
	_check("p2_3.leak_write_fail_rollback_exact", JSON.stringify(leak_robe) == snap_before)
	XStarWarehouse.seal_failed = false

	# 正常存入：剥离天启残留，西游档看得到、can_withdraw_gear 为真、能取回且无天启词条与说明行
	_check("p2_3.leak_deposit_ok", XStarWarehouse.deposit_gear(sx, leak_robe) == "")
	var xy_list := XStarWarehouse.withdrawable_gear()
	_check("p2_3.leak_xiyou_sees", xy_list.size() == 1 and str(xy_list[0].get("_yunUid", "")) == "uid-p2-3-xiyou-leak", xy_list.size())
	_check("p2_3.leak_xiyou_can_withdraw", XStarWarehouse.can_withdraw_gear(sx, xy_list[0]))
	var st_check := _tq_state("lianyu", 75, 2)
	_check("p2_3.leak_tq_cannot_see_or_withdraw", XStarWarehouse.withdrawable_gear().is_empty() and not XStarWarehouse.withdraw_gear(st_check, xy_list[0]))
	XState.current = sx
	_check("p2_3.leak_xiyou_withdraw_ok", XStarWarehouse.withdraw_gear(sx, xy_list[0]))
	var got_leak := XYunshangOrders.find_uid(sx, "uid-p2-3-xiyou-leak")
	_check("p2_3.leak_stripped_clean", not got_leak.has("tianqi_affixes") and not got_leak.has("tianqi_desc_base") \
		and not got_leak.has("tq_seed_id") and not got_leak.has("tq_robe_affix_v") and not got_leak.has("tq_robe_star_tq") \
		and str(got_leak.get("description", "")) == orig_desc, [got_leak.keys(), got_leak.get("description")])

	# 2 & 3. 往星级仓库文件直接写入：a) 天启旧版无词条天衣（无 tq_robe_star_tq、无 tianqi_affixes、有 tq_seed_id）；b) 无任何标记的老件
	var tq_no_affix := XGear.template("armor", 7923)
	tq_no_affix._yunUid = "uid-p2-3-tq-old-noaffix"
	tq_no_affix["tq_seed_id"] = "aabbccddeeff0011"
	var pure_legacy := XGear.template("armor", 7924)
	pure_legacy._yunUid = "uid-p2-3-pure-legacy"
	_check("p2_3.write_legacy_wh", XSaveSeal.write_file(XStarWarehouse.path(), JSON.stringify({
		"version": 1, "mode": "xiyou", "gear": [tq_no_affix, pure_legacy], "pets": []
	})))
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear.clear()
	XStarWarehouse._pending.clear()
	XStarWarehouse._owners.clear()

	# 两档互斥：每件老件都有确定唯一归属，不会两边都取不到
	var raw_gear := XStarWarehouse.gear()
	for rec in raw_gear:
		_check("p2_3.exclusive_owner_" + str(rec._yunUid), XTianqiAffixRoll.star_robe_blocked(sx, rec) != XTianqiAffixRoll.star_robe_blocked(st_check, rec))

	# 天启档只看得到并能取出 tq_no_affix（且重出新词条），看不到 pure_legacy
	XState.current = st_check
	var tq_seen := XStarWarehouse.withdrawable_gear()
	_check("p2_3.tq_sees_old_noaffix_only", tq_seen.size() == 1 and str(tq_seen[0].get("_yunUid", "")) == "uid-p2-3-tq-old-noaffix", tq_seen.size())
	_check("p2_3.tq_withdraw_old_noaffix_ok", XStarWarehouse.withdraw_gear(st_check, tq_seen[0]))
	var got_tq_old := XYunshangOrders.find_uid(st_check, "uid-p2-3-tq-old-noaffix")
	_check("p2_3.tq_old_noaffix_rolled_v1", int(got_tq_old.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER \
		and (got_tq_old.get("tianqi_affixes", []) as Array).size() == T.slot_count("shenhua"))

	# 西游档只看得到并能取出 pure_legacy
	XState.current = sx
	var xy_seen := XStarWarehouse.withdrawable_gear()
	_check("p2_3.xiyou_sees_pure_legacy_only", xy_seen.size() == 1 and str(xy_seen[0].get("_yunUid", "")) == "uid-p2-3-pure-legacy", xy_seen.size())
	_check("p2_3.xiyou_withdraw_pure_legacy_ok", XStarWarehouse.withdraw_gear(sx, xy_seen[0]))


# ---- 4E. R1 P3-1 / P3-3 / P3-4 顺手修复验证 ----
func _test_p3_fixes() -> void:
	# P3-1：不经天衣铺直接发三件无 _yunUid 同底子天衣，tq_seed_id 互异、词条不全相同、重铸不撞车
	var s := _tq_state("lianyu", 75, 2)
	var direct := []
	for _i in range(3):
		var g := XGear.create("armor", 7920, s)
		s.register_gear(g)
		s.gear.append(g)
		direct.append(g)
	var sids := direct.map(func(g): return str(g.get("tq_seed_id", "")))
	_check("p3_1.direct_3_distinct_seed_ids", sids[0] != "" and sids[0] != sids[1] and sids[1] != sids[2] and sids[0] != sids[2], sids)
	var affs := direct.map(func(g): return JSON.stringify(g.get("tianqi_affixes", [])))
	_check("p3_1.direct_3_not_all_identical", not (affs[0] == affs[1] and affs[1] == affs[2]), affs)
	var rf := []
	for g in direct:
		XTianqiReforge.reforge(s, g, 0)
		rf.append(JSON.stringify(g.tianqi_affixes[0]))
	_check("p3_1.direct_3_reforge_independent", not (rf[0] == rf[1] and rf[1] == rf[2]), rf)

	# P3-3：装备对比右牌的词条与神纹变化带 overflow_hint，矮卡超限时显示「还有 N 条（Y 查看全部）」
	var plain := XGear.create("armor", 4282, s)
	var cmp := XTianqiSkinShow.compare_affix_section(plain, direct[0])
	_check("p3_3.compare_has_overflow_hint", str(cmp.get("overflow_hint", "")).contains("还有 %d 条"), cmp)
	var card := XSkinCard.new()
	card.size = Vector2(360.0, 180.0)
	card.setup({"title": "山河作骨", "sections": [cmp]})
	add_child(card)
	await _frames(2)
	_check("p3_3.card_natural_gt_compact", card.natural_height(360.0) > 180.0)
	card.queue_free()
	await _frames(1)

	# P3-4：天衣铺第 4 行文案简洁玩家口吻
	_check("p3_4.shop_rule_concise", XTianqiAffixText.shop_rule_line(s) == "天衣自带随机词条，云裳等级越高，词条越强", XTianqiAffixText.shop_rule_line(s))


# ---- 5. 界面数据：详情牌四节、旧说明卡、对比、天衣铺、进阶选材 ----
func _test_ui_views() -> void:
	var s := _tq_state("lianyu", 75, 0)
	var r1 := _craft_and_claim(s, -1.0)
	var r2 := _craft_and_claim(s, -1.0)
	var r3 := _craft_and_claim(s, -1.0)
	var r_locked := _craft_and_claim(s, -1.0)
	r_locked.name = XItemMarks.LOCK + str(r_locked.name)

	# 详情牌四节：自带 / 神纹 / 随机词条（含 spans）/ 说明
	var cd := XSkinItemPage.card_data(r1)
	var titles: Array = (cd.get("sections", []) as Array).map(func(sec): return str(sec.get("title", "")))
	var has_shenwen := titles.has("神纹")
	var affix_idx := titles.find_custom(func(t): return str(t).begins_with("随机词条"))
	var desc_idx := titles.find("说明")
	_check("ui.card_sections_order", has_shenwen and affix_idx > titles.find("神纹") and (desc_idx < 0 or affix_idx < desc_idx), titles)
	var affix_sec: Dictionary = cd.sections[affix_idx] if affix_idx >= 0 else {}
	_check("ui.card_affix_rows_7_with_spans", (affix_sec.get("rows", []) as Array).size() == T.slot_count("shenhua") \
		and (affix_sec.rows[0] as Dictionary).has("spans"), affix_sec)
	if desc_idx >= 0:
		var desc_rows: Array = cd.sections[desc_idx].get("rows", [])
		var first_line := XTianqiAffixText.entry_line(r1.tianqi_affixes[0], int(r1.tianqi_affixes[0].tier))
		_check("ui.card_desc_no_affix_leak", not desc_rows.any(func(row): return str(row.get("text", "")).contains(first_line)), desc_rows)

	# 旧说明卡：抬头纯净，末尾有独立随机词条段
	var hc := XHelpCard.content(r1, "armor")
	var hc_texts: Array = hc.map(func(row): return str(row[0]))
	_check("ui.help_card_has_affix_header", hc_texts.any(func(t): return t.contains("随机词条（7条·四阶")), hc_texts)

	# 装备对比：普通盔甲 → 天衣
	var plain := XGear.create("armor", 4282, s)
	var cmp := XTianqiSkinShow.compare_affix_section(plain, r1)
	_check("ui.compare_has_shenwen_and_affix", not cmp.is_empty() and (cmp.rows as Array).any(func(row): return str(row.text).begins_with("+ 神纹：")), cmp)

	# 天衣铺首页文案与订单阶位
	_check("ui.shop_submit_for_view", XYunshangOrders.submit(s) == "")
	var shop := XYunshangShop.new()
	add_child(shop)
	await _frames(3)
	var info: Array = shop.win.info
	_check("ui.shop_order_tier_suffix", str(info[1]).contains("（四阶）"), info)
	_check("ui.shop_rule_tq", str(info[3]).contains("随机词条"), info)
	shop.queue_free()
	await _frames(2)

	# 进阶选材：锁定天衣被拦、未锁定可进阶、新皮肤右牌显示词条
	_check("ui.adv_blocks_locked_in_api", XYunshangOrders.advance(s, [r_locked, r1, r2]) != "")
	var adv := XActorAdvancedScene.new()
	add_child(adv)
	await _frames(3)
	var y_idx := adv.members.find_custom(func(m): return XYunshang.own(m))
	adv._select(y_idx)
	await _frames(2)
	adv._yun_pick(s.actor(XYunshang.ACTOR), [])
	await _frames(2)
	var locked_rows := adv.yun_rows.filter(func(row): return bool(row.get("locked", false)))
	_check("ui.adv_locked_row_disabled", locked_rows.size() == 1 and not bool(locked_rows[0].get("enabled", true)), locked_rows)
	var unlocked_rows := adv.yun_rows.filter(func(row): return row.has("item") and not bool(row.get("locked", false)))
	_check("ui.adv_unlocked_has_badge", not unlocked_rows.is_empty() and str(unlocked_rows[0].text).contains("[四阶"), unlocked_rows[0] if not unlocked_rows.is_empty() else {})
	if adv.skin != null:
		var rcard := adv.skin_card()
		var rtitles: Array = (rcard.get("sections", []) as Array).map(func(sec): return str(sec.get("title", "")))
		_check("ui.adv_skin_card_shows_affixes", rtitles.any(func(t): return str(t).begins_with("随机词条")), rtitles)
	adv.queue_free()
	await _frames(2)
	# 真正用 3 件未锁定天衣进阶成功，锁定件仍完好留在背包
	_check("ui.adv_unlocked_succeeds", XYunshangOrders.advance(s, [r1, r2, r3]) == "")
	_check("ui.adv_locked_survives", not XYunshangOrders.find_uid(s, str(r_locked._yunUid)).is_empty())


# ---- 6. 西游档零改动比对（开关开 vs 关逐字段完全一致）----
func _test_xiyou_zero_change() -> void:
	var run_xiyou := func(flag_on: bool) -> Dictionary:
		_setup_paths()
		XTianqiAffixRoll.YUNSHANG_ROBE_V1 = flag_on
		XTianqiAlienGear.BLOCK_YUNSHANG_ROBE = flag_on
		var sx := XState.new_game_blank()
		sx.orb_seed = 20261216
		sx.actor_max_level = 99
		XState.current = sx
		XYunshang.recruit(sx)
		var c := sx.actor(XYunshang.ACTOR)
		c.change_level_mv(45)
		sx.actor_advance[XYunshang.ACTOR] = 0
		XYunshang.sync(c)
		sx.gain_item(XYunshangOrders.SILK, 100)
		sx.gain_item(XYunshangOrders.SHARD, 100)
		XGear.force_roll = 0.5
		XGear.reset_pool()
		var err := XYunshangOrders.submit(sx)
		var order_info := {}
		var shop := XYunshangShop.new()
		add_child(shop)
		await _frames(3)
		var shop_info := shop.win.info.duplicate()
		shop.queue_free()
		await _frames(2)
		var spec: Dictionary = XYunshangOrders.profile(sx).order.spec.duplicate(true)
		spec.erase("_yunUid")
		order_info = {"err": err, "shop_info": shop_info, "name": spec.name, "params": spec.params,
			"affixIds": spec.affixIds, "meta": spec.meta, "desc": spec.description, "traits": spec.traits,
			"has_tq_aff": spec.has("tianqi_affixes"), "has_tq_ver": spec.has("tq_robe_affix_v")}
		var hc := XHelpCard.content(spec, "armor")
		order_info["help_card"] = hc
		# 顺带验证普通西游天衣进出星级仓库逐字段零改动
		var xy_robe := XGear.template("armor", 7920)
		xy_robe._yunUid = "uid-xiyou-zero-star"
		sx.register_gear(xy_robe)
		sx.gear.append(xy_robe)
		var dep_err := XStarWarehouse.deposit_gear(sx, xy_robe)
		var wh_list := XStarWarehouse.withdrawable_gear()
		var wd_ok := XStarWarehouse.withdraw_gear(sx, wh_list[0]) if not wh_list.is_empty() else false
		var back := XYunshangOrders.find_uid(sx, "uid-xiyou-zero-star").duplicate(true)
		back.erase("whToken")
		order_info["star_dep_err"] = dep_err
		order_info["star_wd_ok"] = wd_ok
		order_info["star_back"] = back
		XGear.force_roll = -1.0
		return order_info

	var a: Dictionary = await run_xiyou.call(true)
	var b: Dictionary = await run_xiyou.call(false)
	XTianqiAffixRoll.YUNSHANG_ROBE_V1 = true
	XTianqiAlienGear.BLOCK_YUNSHANG_ROBE = true
	var diff_keys := []
	for k in a.keys():
		if JSON.stringify(a[k]) != JSON.stringify(b[k]):
			diff_keys.append([k, a[k], b[k]])
	_check("xiyou.no_tq_fields", not a.has_tq_aff and not a.has_tq_ver, [a.has_tq_aff, a.has_tq_ver])
	_check("xiyou.exact_identical_spec", diff_keys.is_empty(), diff_keys)
