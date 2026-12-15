extends Node
## 【cc·T798】圣诞活动 C 卡专项（XXmasGear）：常驻定义、词池、发放绑定、全职业、D370、两武器互斥、三口拒收、读档、启封零影响。
## 接口审第六节 C 行：槽锁、所有职业、两武器互斥、解锁后仍禁售、三口拒收及永久实例读档。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, detail = null) -> void:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(1000))


func _all_bases() -> Array:
	var out := []
	for b in XXmas.ALL_WEAPON_IDS:
		out.append(["weapon", int(b)])
	for b in XXmas.ALL_ARMOR_IDS:
		out.append(["armor", int(b)])
	return out


func _slot_of(a: XActor, etype: int) -> int:
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			return i
	return -1


## 假角色：只给 only_seal_1691／weapon_conflict 用（鸭子类型）
class FakeActor:
	extends RefCounted
	var objs: Array = []
	var slots: Array = []
	var equips: Array = []
	func trait_objects() -> Array:
		return objs
	func equip_slots() -> Array:
		return slots


func _test_records() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var na := (XDB.table("Armors") as Array).size()
	var nw := (XDB.table("Weapons") as Array).size()
	var bad := []
	for kb in _all_bases():
		var r := XDB.rec("Weapons" if kb[0] == "weapon" else "Armors", int(kb[1]))
		var d := XXmasGear.def_of(kb[0], int(kb[1]))
		if r.is_empty() or str(r.get("name", "")) != str(d.name) or int(r.etypeId) != int(d.etype) \
				or not (r.meta as Dictionary).has(XXmas.PUSH_DCT) or int(r.customParams.levelCap) != XXmasGear.GROWTH_CAP \
				or int(r.price) != 0 or not (r.equipment.requirements.actors as Array).is_empty() or r.has("yep"):
			bad.append(kb)
	_check("records_all_18_resolve", bad.is_empty() and _all_bases().size() == 18, bad)
	_check("records_table_size_unchanged", (XDB.table("Armors") as Array).size() == na and (XDB.table("Weapons") as Array).size() == nw)
	var stock := XDB.rec("Armors", XXmas.ARMOR_STOCKING)
	var spirit := XDB.rec("Armors", XXmas.ARMOR_MOUNT_SPIRIT)
	var tree := XDB.rec("Weapons", XXmas.WEAPON_TREE)
	_check("records_slots_and_levels", int(stock.etypeId) == 17 and int(spirit.etypeId) == 16 and int(XDB.rec("Armors", XXmas.ARMOR_SHADOW).etypeId) == 19
		and str(tree.meta.req_level) == "70" and str(stock.meta.req_level) == "0" and str(XDB.rec("Armors", XXmas.ARMOR_HAT).meta.req_level) == "50"
		and int(tree.meta.quality) == XXmasGear.Q_IMMORTAL and int(spirit.meta.quality) == XXmasGear.Q_MYTH)
	_check("records_suit_tags", XDB.rec("Weapons", XXmas.WEAPON_GIFT_BAG).equipment.suits == [XXmas.SUIT_ID]
		and XDB.rec("Armors", XXmas.ARMOR_SHADOW).equipment.suits == [XXmas.SUIT_ID] and tree.equipment.suits.is_empty())
	# 词池：每件都有随机行，池里没有改坏身份的词缀；形态模板的放大备注不带进来
	var pool_bad := []
	var no_rows := []
	for kb in _all_bases():
		var tbl := "Weapons" if kb[0] == "weapon" else "Armors"
		var r := XDB.rec(tbl, int(kb[1]))
		if (r.equipment.affixes as Array).is_empty():
			no_rows.append(kb)
		for row in r.equipment.affixes:
			for c in row.choices:
				for n in c.ids:
					if not XXmasGear.pool_ok(XDB.rec(tbl, int(n))):
						pool_bad.append([kb, n])
	_check("pool_rows_present", no_rows.is_empty(), no_rows)
	_check("pool_no_identity_breakers", pool_bad.is_empty(), pool_bad.slice(0, 5))
	_check("shadow_no_svpngfd", not (XDB.rec("Armors", XXmas.ARMOR_SHADOW).meta as Dictionary).has("SvPngFd"))


func _test_gain_and_bind() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var n0 := xy.gear.size()
	for kb in _all_bases():
		xy.gain_gear(kb[0], int(kb[1]), 1)
	_check("gain_all_18", xy.gear.size() == n0 + 18, xy.gear.size() - n0)
	var bad := []
	for e in xy.gear.slice(n0):
		var d := XXmasGear.def_of(str(e.kind), int(e.base))
		if not XXmasGear.is_bound(e) or not XStarWarehouse.push_dct(e) or not XItemMarks.is_locked(xy, e) \
				or str(e.meta.req_level) != str(int(d.req)) or not (e.equipment.requirements.actors as Array).is_empty() \
				or not str(e.get("instanceId", "")).begins_with("xg:"):
			bad.append([e.kind, e.base])
	_check("gain_bound_locked_lv", bad.is_empty(), bad)
	var spirit: Dictionary = xy.gear[xy.gear.find_custom(func(e): return int(e.base) == XXmas.ARMOR_MOUNT_SPIRIT and e.kind == "armor")]
	var chaos_ids := []
	for a in XAbyssMerchant.config().affixes.chaos:
		chaos_ids.append(int(a.id))
	var got := []
	for f in spirit.affixIds:
		if chaos_ids.has(int(f.id)) and str(f.table) == "Armors" and not got.has(int(f.id)):
			got.append(int(f.id))
	_check("spirit_three_distinct_chaos", got.size() >= 3, spirit.affixIds)
	var holly := XXmasGear.grant(xy, "armor", XXmas.ARMOR_HOLLY_RING, {"holly": 2})
	var holly_none := XXmasGear.grant(xy, "armor", XXmas.ARMOR_HOLLY_RING)
	_check("holly_choice_fixed", XXmasGear.holly_choice(holly) == 2 and XXmasGear.holly_choice(holly_none) == -1 and xy.gear.has(holly))
	# 非活动件不受影响
	xy.gain_gear("armor", 4472, 1)
	var horse: Dictionary = xy.gear.back()
	_check("normal_gear_untouched", not XXmasGear.is_bound(horse) and int(horse.base) == 4472)


func _test_sell_warehouse_feed() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var hat := XXmasGear.grant(xy, "armor", XXmas.ARMOR_HAT)
	var gold0 := xy.gold
	_check("sell_locked_blocked", not XItemMarks.can_sell(hat) and XItemMarks.selling_price(hat) == 0 and XSafeSell.reason(xy, hat) == "圣诞限定")
	XItemMarks.toggle_lock(xy, hat)
	_check("unlocked_still_bound", not XItemMarks.is_locked(xy, hat) and not XItemMarks.can_sell(hat) and XSafeSell.reason(xy, hat) == "圣诞限定")
	hat["price"] = 99999  # 词缀合进来的价格也不让卖
	XItemMarks.sell(xy, hat, 1)
	_check("sell_writer_blocked", xy.gear.has(hat) and xy.gold == gold0 and XItemMarks.selling_price(hat) == 0)
	var all_legacy := []
	for q in 16:
		all_legacy.append(q)
	_check("onekey_hangup_skip", not XItemMarks.sellable_gear(xy, all_legacy, true).has(hat) and not XItemMarks.sellable_gear(xy, all_legacy).has(hat))
	var plan := XSafeSell.plan(xy, -1)
	_check("safe_plan_keeps", not (plan.sell as Array).has(hat))
	var res := XSafeSell.sell_plan(xy, {"sell": [hat], "frame": -1})
	_check("safe_sell_plan_forged_rejected", int(res[0]) == 0 and int(res[1]) == 0 and xy.gear.has(hat) and xy.gold == gold0, res)
	_check("warehouse_rejects", XStarWarehouse.deposit_gear(xy, hat) == "不可存放" and xy.gear.has(hat))
	var fabao := {}
	var adb: Array = XDB.table("Armors")
	for i in range(1, adb.size()):
		if adb[i] is Dictionary and str(adb[i].get("name", "")) != "" and XMagicWeapon.is_magic(adb[i]):
			fabao = XGear.create("armor", i)
			break
	var why := XFabaoFeed.reason(xy, fabao, hat)
	_check("fabao_feed_rejects", not fabao.is_empty() and why == "限定装备无法喂入", why)


func _test_all_class_and_seal() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var insts := []
	for kb in _all_bases():
		insts.append(XXmasGear.create(xy, kb[0], int(kb[1])))
	# 所有职业：每个已建角色 99 级都能穿每一件（不看特性 51／52）
	var bad := []
	var classes := {}
	var adb: Array = XDB.table("Actors")
	for id in range(1, adb.size()):
		if not adb[id] is Dictionary or str(adb[id].get("name", "")) == "":
			continue
		var a: XActor = xy.actor(id)
		if a == null:
			continue
		classes[a.class_id] = true
		a.change_level(99)
		for it in insts:
			if not a.can_equip(it):
				bad.append([id, it.kind, it.base])
	_check("all_class_lv99", bad.is_empty() and classes.size() > 5, [bad.slice(0, 6), classes.size()])
	var a: XActor = xy.members()[0]
	a.change_level(30)
	var hat: Dictionary = insts[2]
	var stock: Dictionary = insts[17]
	var shadow: Dictionary = insts[6]
	_check("req_level_kept", not a.can_equip(hat) and a.can_equip(stock) and a.can_equip(shadow))
	a.change_level(99)
	# D370：1691 封住坐骑／形态格，之影与活动坐骑照穿；普通坐骑、宝宝格仍封
	a.add_state(XXmasGear.SEAL_STATE)
	var sealed := a.traits_set(54)
	var normal_mount := XGear.create("armor", 4472)
	var mount_slot := _slot_of(a, 16)
	var form_slot := _slot_of(a, 19)
	var pet_slot := _slot_of(a, 18)
	_check("seal_1691_on", sealed.has(16) and sealed.has(19), sealed)
	_check("d370_exempt_wear", a.can_equip(insts[12]) and a.can_equip(insts[16]) and a.can_equip(shadow) and not a.can_equip(normal_mount))
	_check("d370_slots_closed_without_exempt", (mount_slot < 0 or not XEquipment.can_change(a, mount_slot)) and (form_slot < 0 or not XEquipment.can_change(a, form_slot)))
	xy.gear.append(insts[12])
	xy.gear.append(shadow)
	_check("d370_slots_open_only_16_19", (mount_slot < 0 or XEquipment.can_change(a, mount_slot)) and (form_slot < 0 or XEquipment.can_change(a, form_slot))
		and (pet_slot < 0 or not XEquipment.can_change(a, pet_slot)), [mount_slot, form_slot, pet_slot])
	if mount_slot >= 0:
		_check("d370_change_mount", XEquipment.change(xy, a, mount_slot, insts[12]) and is_same(a.equips[mount_slot], insts[12]))
		a.release_unequippable()
		_check("d370_release_keeps", is_same(a.equips[mount_slot], insts[12]))
		_check("d370_normal_mount_not_fits", not XEquipment.fits(a, mount_slot, normal_mount))
	a.remove_state(XXmasGear.SEAL_STATE)
	# 别的来源的同槽封印照旧（假角色：一份 1691，一份别的状态／装备也封 16）
	var st1691 := XDB.rec("States", XXmasGear.SEAL_STATE)
	var fa := FakeActor.new()
	fa.objs = [st1691]
	var only := XXmasGear.only_seal_1691(fa, 16)
	fa.objs = [st1691, {"id": 77, "autoRemovalTiming": 0, "traits": [{"code": 54, "dataId": 16, "value": 1}]}]
	var mixed := XXmasGear.only_seal_1691(fa, 16)
	fa.objs = [st1691, {"id": 1691, "kind": "armor", "traits": [{"code": 54, "dataId": 16, "value": 1}]}]
	var fake_equip := XXmasGear.only_seal_1691(fa, 16)
	_check("seal_other_source_kept", only and not mixed and not fake_equip, [only, mixed, fake_equip])


func _test_weapon_conflict() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var tree := XXmasGear.create(xy, "weapon", XXmas.WEAPON_TREE)
	var bag := XXmasGear.create(xy, "weapon", XXmas.WEAPON_GIFT_BAG)
	var other := XGear.create("weapon", 1093)
	var fa := FakeActor.new()
	fa.slots = [1, 1, 3]
	fa.equips = [tree, null, null]
	_check("conflict_dual_blocked", XXmasGear.weapon_conflict(fa, 1, bag) and not XXmasGear.weapon_conflict(fa, 1, other)
		and not XXmasGear.weapon_conflict(fa, 0, bag) and not XXmasGear.weapon_conflict(fa, 1, XXmasGear.create(xy, "weapon", XXmas.WEAPON_TREE)))
	fa.equips = [tree, bag, null]
	var removed := XXmasGear.release_conflict(fa)
	_check("conflict_release_second", removed.size() == 1 and is_same(removed[0], bag) and fa.equips[1] == null and is_same(fa.equips[0], tree))
	fa.slots = [1, 2, 3]
	fa.equips = [tree, null, null]
	_check("conflict_single_wield_replace", not XXmasGear.weapon_conflict(fa, 0, bag))


func _test_save_roundtrip() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var a: XActor = xy.members()[0]
	a.change_level(99)
	var hat := XXmasGear.grant(xy, "armor", XXmas.ARMOR_HAT)
	var spirit := XXmasGear.grant(xy, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	var hs := _slot_of(a, 3)
	var ok_eq := XEquipment.change(xy, a, hs, hat)
	var d: Dictionary = JSON.parse_string(JSON.stringify(xy.to_dict()))
	var back := XState.from_dict(d)
	XState.current = back
	var b: XActor = back.members()[0]
	var worn = b.equips[hs]
	var bag_spirit = null
	for e in back.gear:
		if int(e.base) == XXmas.ARMOR_MOUNT_SPIRIT and str(e.kind) == "armor":
			bag_spirit = e
	_check("load_equipped_kept", ok_eq and worn is Dictionary and int(worn.base) == XXmas.ARMOR_HAT and b.can_equip(worn) and XXmasGear.is_bound(worn))
	_check("load_bag_bound", bag_spirit != null and XStarWarehouse.push_dct(bag_spirit) and not XItemMarks.can_sell(bag_spirit)
		and (bag_spirit.affixIds as Array).size() == (spirit.affixIds as Array).size())
	b.release_unequippable()
	_check("load_release_noop", b.equips[hs] is Dictionary and int(b.equips[hs].base) == XXmas.ARMOR_HAT)
	# 关掉活动总开关、日期过了：已有的照样穿（永久）
	XXmas.ENABLED = false
	XXmas.TODAY_OVERRIDE = "2027-03-01"
	_check("permanent_after_event", not XDB.rec("Armors", XXmas.ARMOR_HAT).is_empty() and b.can_equip(worn))
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()


func _test_tianqi_zero_impact() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var hat := XXmasGear.create(xy, "armor", XXmas.ARMOR_HAT)
	var tq := Kit.new_game()
	XState.current = tq
	var ta: XActor = tq.members()[0]
	ta.change_level(99)
	var before := JSON.stringify(tq.to_dict())
	var n := tq.gear.size()
	for kb in _all_bases():
		tq.gain_gear(kb[0], int(kb[1]), 1)
	var g := XXmasGear.grant(tq, "armor", XXmas.ARMOR_HAT)
	_check("tq_no_gain", tq.gear.size() == n and g.is_empty() and XXmasGear.create(tq, "armor", XXmas.ARMOR_HAT).is_empty())
	_check("tq_no_records", XDB.rec("Armors", XXmas.ARMOR_HAT).is_empty() and XDB.rec("Weapons", XXmas.WEAPON_TREE).is_empty())
	_check("tq_cannot_wear_copied", not ta.can_equip(hat.duplicate(true)))
	_check("tq_to_dict_unchanged", JSON.stringify(tq.to_dict()) == before)
	XState.current = null
	_check("null_save_no_gain", XXmasGear.create(null, "armor", XXmas.ARMOR_HAT).is_empty() and XXmasGear.blocks_gain(null, "armor", XXmas.ARMOR_HAT))


func _run() -> void:
	kit = Kit.new("xiyou_xmas_gear")
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()
	_test_records()
	_test_gain_and_bind()
	_test_sell_warehouse_feed()
	_test_all_class_and_seal()
	_test_weapon_conflict()
	_test_save_roundtrip()
	_test_tianqi_zero_impact()
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()
	XState.current = null
	kit.teardown()
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
