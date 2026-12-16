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
	# 冷读领取前存档（账本已记 grant，重放直接发出同一件）
	_check("craft.load_pre_claim", XSave.load_slot(1))
	var r75_b := XYunshangOrders.find_uid(XState.current, str(order_spec._yunUid))
	_check("craft.75_after_reload_same", not r75_b.is_empty() and JSON.stringify(r75_b.get("tianqi_affixes", [])) == JSON.stringify(order_aff))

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
	# 天启档取出旧天启天衣时自动按 _yunUid 重出到新版本四阶 7 槽
	_check("star.tq_withdraw_old_migrates", XStarWarehouse.withdraw_gear(st, trobe_old))
	var got_old := XYunshangOrders.find_uid(st, "uid-tq-star-old")
	_check("star.tq_old_now_v1_tier4", int(got_old.get("tq_robe_affix_v", 0)) == XTianqiAffixRoll.ROBE_AFFIX_VER \
		and (got_old.get("tianqi_affixes", []) as Array).size() == T.slot_count("shenhua") \
		and (got_old.get("tianqi_affixes", []) as Array).all(func(a): return int(a.tier) == 4))

	# 切回西游档：只看得到西游天衣，看不到也取不到天启天衣
	XState.current = sx
	var xy_list := XStarWarehouse.withdrawable_gear()
	_check("star.xiyou_sees_only_xiyou", xy_list.size() == 1 and str(xy_list[0].get("_yunUid", "")) == "uid-xiyou-star", xy_list.size())
	_check("star.xiyou_cannot_withdraw_tq", not XStarWarehouse.withdraw_gear(sx, trobe))
	_check("star.xiyou_withdraw_own_ok", XStarWarehouse.withdraw_gear(sx, xrobe))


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
