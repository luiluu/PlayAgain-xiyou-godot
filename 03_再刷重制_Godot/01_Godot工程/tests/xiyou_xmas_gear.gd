extends Node
## 【cc·T798】圣诞活动 C 卡专项（XXmasGear）：常驻定义、词池、发放绑定、全职业、D370、两武器互斥、三口拒收、读档、启封零影响。
## 接口审第六节 C 行：槽锁、所有职业、两武器互斥、解锁后仍禁售、三口拒收及永久实例读档。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, detail = null) -> bool:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(1000))
	return ok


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
				or (r.meta as Dictionary).has(XXmas.PUSH_DCT) or str(r.get("note", "")).contains("<" + XXmas.PUSH_DCT + ">") \
				or not str(r.get("note", "")).contains(XXmasGear.BIND_LINE) or str(r.get("note", "")).contains("不可存入星级仓库") \
				or int(r.customParams.levelCap) != XXmasGear.GROWTH_CAP \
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
		if not XXmasGear.is_bound(e) or XStarWarehouse.push_dct(e) or not XItemMarks.is_locked(xy, e) \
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
	# T844（D476）：西游档圣诞件正常入口可单件出售换锻造锤（不给金币），但一键／安全出售／多选仍按「圣诞限定」留住、法宝仍不可喂
	_check("sell_allowed_no_gold_safe_keeps", XItemMarks.can_sell(hat) and XItemMarks.selling_price(hat) == 0
		and XXmasGear.sell_hammers(hat) >= 2 and XSafeSell.reason(xy, hat) == "圣诞限定")
	XItemMarks.toggle_lock(xy, hat)
	_check("unlocked_still_safe_keeps", not XItemMarks.is_locked(xy, hat) and XItemMarks.can_sell(hat) and XSafeSell.reason(xy, hat) == "圣诞限定")
	hat["price"] = 99999  # 词缀合进来的价格也不给金币，关 SELL_ENABLED 回退仍完全禁售
	XXmasGear.SELL_ENABLED = false
	XItemMarks.sell(xy, hat, 1)
	_check("sell_rollback_blocked", xy.gear.has(hat) and xy.gold == gold0 and XItemMarks.selling_price(hat) == 0 and not XItemMarks.can_sell(hat))
	XXmasGear.SELL_ENABLED = true
	var all_legacy := []
	for q in 16:
		all_legacy.append(q)
	_check("onekey_hangup_skip", not XItemMarks.sellable_gear(xy, all_legacy, true).has(hat) and not XItemMarks.sellable_gear(xy, all_legacy).has(hat))
	var plan := XSafeSell.plan(xy, -1)
	_check("safe_plan_keeps", not (plan.sell as Array).has(hat))
	var res := XSafeSell.sell_plan(xy, {"sell": [hat], "frame": -1})
	_check("safe_sell_plan_forged_rejected", int(res[0]) == 0 and int(res[1]) == 0 and xy.gear.has(hat) and xy.gold == gold0, res)
	var old_wh_path := XStarWarehouse.path_override
	var old_wh_txn := XStarWarehouse.o_withdraw_txn
	XStarWarehouse.path_override = XSave.dir().path_join("xmas_gear_bind_wh.json")
	XStarWarehouse.o_withdraw_txn = false
	XStarWarehouse._loaded_path = "<unloaded>"
	DirAccess.remove_absolute(XStarWarehouse.path())
	var fabao := {}
	var adb: Array = XDB.table("Armors")
	for i in range(1, adb.size()):
		if adb[i] is Dictionary and str(adb[i].get("name", "")) != "" and XMagicWeapon.is_magic(adb[i]):
			fabao = XGear.create("armor", i)
			break
	var why := XFabaoFeed.reason(xy, fabao, hat)
	_check("fabao_feed_rejects", not fabao.is_empty() and why == "限定装备无法喂入", why)
	_check("warehouse_accepts_xmas", XStarWarehouse.deposit_gear(xy, hat) == "" and not xy.gear.has(hat) and XStarWarehouse.gear().size() == 1)
	# 兼容 T809 前旧档实例：即使实例 meta/note 上仍残存 PushDct，圣诞装备也能存进星级仓库、能单件出售换锻造锤，但依旧不能喂法宝
	var legacy_hat := XXmasGear.grant(xy, "armor", XXmas.ARMOR_HAT)
	XItemMarks.toggle_lock(xy, legacy_hat)
	(legacy_hat.meta as Dictionary)[XXmas.PUSH_DCT] = true
	legacy_hat["note"] = str(legacy_hat.get("note", "")) + "\n<PushDct>"
	_check("legacy_push_dct_xmas_still_depositable_and_cannot_feed", XStarWarehouse.deposit_gear(xy, legacy_hat) == ""
		and XItemMarks.can_sell(legacy_hat) and XFabaoFeed.reason(xy, fabao, legacy_hat) != "")
	DirAccess.remove_absolute(XStarWarehouse.path())
	XStarWarehouse.path_override = old_wh_path
	XStarWarehouse.o_withdraw_txn = old_wh_txn
	XStarWarehouse._loaded_path = "<unloaded>"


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
	_check("load_bag_bound", bag_spirit != null and XXmasGear.is_bound(bag_spirit) and not XStarWarehouse.push_dct(bag_spirit) and XItemMarks.can_sell(bag_spirit) and XXmasGear.sell_hammers(bag_spirit) == 5
		and (bag_spirit.affixIds as Array).size() == (spirit.affixIds as Array).size())
	b.release_unequippable()
	_check("load_release_noop", b.equips[hs] is Dictionary and int(b.equips[hs].base) == XXmas.ARMOR_HAT)
	# 关掉活动总开关、日期过了：已有的照样穿（永久）
	XXmas.ENABLED = false
	XXmas.TODAY_OVERRIDE = "2027-03-01"
	_check("permanent_after_event", not XDB.rec("Armors", XXmas.ARMOR_HAT).is_empty() and b.can_equip(worn))
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()


## R1 P2-1：真实先天双持角色（紫霞 70）同时穿两把活动武器的旧档，走 XSave.save／load_slot 正式读档：
## 左右手两种顺序都只留前一把，另一把原实例号退回背包；再存再读不再变（幂等）；冷读与局中读都收敛
func _test_load_conflict() -> void:
	for order in [["tree", "bag"], ["bag", "tree"]]:
		var tag := "load_conflict_%s_first" % order[0]
		var xy := XState.new_game(3, 1, [70])
		XState.current = xy
		var a: XActor = xy.actor(70)
		a.change_level(99)
		var w := {"tree": XXmasGear.grant(xy, "weapon", XXmas.WEAPON_TREE), "bag": XXmasGear.grant(xy, "weapon", XXmas.WEAPON_GIFT_BAG)}
		var first: Dictionary = w[order[0]]
		var second: Dictionary = w[order[1]]
		var ws := []
		var slots := a.equip_slots()
		for i in slots.size():
			if int(slots[i]) == 1:
				ws.append(i)
		if not _check(tag + "_dual_actor", a.is_dual_wield() and ws.size() >= 2, [a.is_dual_wield(), ws]):
			continue
		# 造旧档：两把直接塞进两个武器栏（正常换装会被互斥拦，复现的是存档里已有的异常记录）
		for e in [first, second]:
			xy.gear.erase(e)
		a.equips[ws[0]] = first
		a.equips[ws[1]] = second
		var keep_id := str(first.instanceId)
		var drop_id := str(second.instanceId)
		var drop_affix := JSON.stringify(_wh_norm(second.affixIds))
		_check(tag + "_save", kit.save())
		for how in ["cold", "in_game"]:
			XState.current = null if how == "cold" else XState.new_game(3, 1, [8])
			var back := kit.reload()
			if not _check(tag + "_" + how + "_loaded", back != null):
				continue
			var b: XActor = back.actor(70)
			var worn := [b.equips[ws[0]], b.equips[ws[1]]]
			var in_bag := back.gear.filter(func(e): return str(e.get("instanceId", "")) == drop_id)
			var listed := b.equip_list().filter(func(e): return XXmas.EXCLUSIVE_WEAPON_PAIR.has(int(e.base)) and str(e.kind) == "weapon")
			_check(tag + "_" + how + "_keeps_first", worn[0] is Dictionary and str(worn[0].instanceId) == keep_id and worn[1] == null, worn)
			_check(tag + "_" + how + "_second_to_bag", in_bag.size() == 1 and JSON.stringify(_wh_norm(in_bag[0].affixIds)) == drop_affix
				and XXmasGear.is_bound(in_bag[0]), in_bag.size())
			_check(tag + "_" + how + "_panel_one", listed.size() == 1)
		# 再存再读：不再卸、背包不重复
		var n := XState.current.gear.size()
		var again := kit.roundtrip()
		var c: XActor = again.actor(70) if again != null else null
		_check(tag + "_idempotent", c != null and str(c.equips[ws[0]].instanceId) == keep_id and c.equips[ws[1]] == null
			and again.gear.size() == n and again.gear.filter(func(e): return str(e.get("instanceId", "")) == drop_id).size() == 1)
		# 单件、普通双持不动
		_check(tag + "_noop_after", XXmasGear.after_load(again).is_empty())


## R1 P2-2：启封档穿戴栏里预先放着西游活动件复制件（异常记录），正式读档后不参与面板、退回背包；西游切启封与空档冷读两种入口
func _test_tq_load_copy() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var hat_src := XXmasGear.create(xy, "armor", XXmas.ARMOR_HAT)
	xy.register_gear(hat_src)
	var hat: Dictionary = JSON.parse_string(JSON.stringify(hat_src))
	var tq := Kit.new_game()
	var ta: XActor = tq.members()[0]
	ta.change_level(99)
	var aid := ta.actor_id
	var hs := _slot_of(ta, 3)
	if not _check("tq_copy_head_slot", hs >= 0 and ta.equips[hs] == null, [hs, ta.equips[hs] if hs >= 0 else null]):
		return
	if not _check("tq_copy_save", kit.save()):
		return
	XState.current = null
	var base := kit.reload()
	var want := []
	for i in 8:
		want.append(base.actor(aid).param_plus(i))
	var bag_n := base.gear.size()
	kit.edit_raw(func(d): d.actors[str(aid)].equips[hs] = hat)
	for how in ["from_xiyou", "cold"]:
		XState.current = XState.new_game(3, 1, [8]) if how == "from_xiyou" else null
		var back := kit.reload()
		if not _check("tq_copy_" + how + "_loaded", back != null and XTianqi.active(back)):
			continue
		var b: XActor = back.actor(aid)
		var got := []
		for i in 8:
			got.append(b.param_plus(i))
		var in_bag := back.gear.filter(func(e): return XXmas.is_xmas_gear(e))
		_check("tq_copy_" + how + "_unequipped", b.equips[hs] == null and b.equip_list().filter(func(e): return XXmas.is_xmas_gear(e)).is_empty(), b.equips[hs])
		_check("tq_copy_" + how + "_panel_same", got == want, [got, want])
		_check("tq_copy_" + how + "_to_bag", in_bag.size() == 1 and str(in_bag[0].instanceId) == str(hat.instanceId)
			and back.gear.size() == bag_n + 1 and not b.can_equip(in_bag[0]) and not XItemMarks.can_sell(in_bag[0]), in_bag.size())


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


## 规范化装备字典以便跨星级仓库存取逐字段比较（去掉合法重编号的 instanceId、暂态 whToken、以及 XSaveSlim 瘦身的选项表 equipment.affixes）
static func _wh_norm(v):
	if v is Dictionary:
		var keys: Array = v.keys()
		keys.sort()
		var out := {}
		for k in keys:
			out[str(k)] = _wh_norm(v[k])
		return out
	if v is Array:
		var arr := []
		for x in v:
			arr.append(_wh_norm(x))
		return arr
	if v is int or v is float:
		return float(v)
	return v


static func _wh_strip_expected(rec: Dictionary) -> Dictionary:
	var c: Dictionary = rec.duplicate(true)
	c.erase("instanceId")
	c.erase("whToken")
	if c.get("equipment") is Dictionary:
		(c["equipment"] as Dictionary).erase("affixes")
	return _wh_norm(c)


func _test_star_warehouse_transfer_and_welcome_gift() -> void:
	var old_wh_path := XStarWarehouse.path_override
	var old_wh_txn := XStarWarehouse.o_withdraw_txn
	var old_ledger_path := XXmasClock.ledger_path_override
	XStarWarehouse.path_override = XSave.dir().path_join("t809_xmas_star_wh.json")
	XStarWarehouse.o_withdraw_txn = false
	XStarWarehouse._loaded_path = "<unloaded>"
	XXmasClock.ledger_path_override = XSave.dir().path_join("t809_gear_ledger.json")
	XXmasClock.reload_ledger()
	DirAccess.remove_absolute(XStarWarehouse.path())
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	XXmas.TODAY_OVERRIDE = "2026-12-24"

	# 1. 全部 18 件圣诞装备（含冬青棘环 meta.xmas_holly、灵影三条混沌神话、红袜子 gen_seed 与已吸特效）跨档存取逐字段一致
	var s_a := XState.new_game(3, 1, [8])
	s_a.orb_seed = 111111
	XState.current = s_a
	var a8: XActor = s_a.actor(8)
	a8.change_level(99)
	var before_map := {}
	var items_a := []
	for kb in _all_bases():
		var kind := str(kb[0])
		var base_id := int(kb[1])
		var inst := {}
		if kind == "armor" and base_id == XXmas.ARMOR_HOLLY_RING:
			inst = XXmasGear.grant(s_a, kind, base_id, {"holly": 2})
		elif kind == "armor" and base_id == XXmas.ARMOR_STOCKING:
			inst = XXmasShop._create_and_add_stocking(s_a, "", 20261224)
			# 给红袜子写入 2 条已吸特效（1 条混沌＋1 条普通）以验证跨档完整保留
			var chaos_list: Array = XAbyssMerchant.config().get("affixes", {}).get("chaos", [])
			var mod_list: Array = XAbyssMerchant.config().get("affixes", {}).get("mod", [])
			if not chaos_list.is_empty() and not mod_list.is_empty():
				inst[XAffixAbsorb.KEY] = [
					{"db": str(chaos_list[0].get("db", "Armors")), "id": int(chaos_list[0].id)},
					{"db": str(mod_list[0].get("db", "Armors")), "id": int(mod_list[0].id)},
					null,
				]
		else:
			inst = XXmasGear.grant(s_a, kind, base_id)
		items_a.append(inst)
		before_map["%s:%d" % [kind, base_id]] = _wh_strip_expected(inst)

	var dep_errs := []
	for inst in items_a:
		var err := XStarWarehouse.deposit_gear(s_a, inst)
		if err != "":
			dep_errs.append([inst.get("kind"), inst.get("base"), err])
	_check("t809_all_18_deposit_ok", dep_errs.is_empty() and XStarWarehouse.gear().size() == 18, dep_errs)

	# 启封档不可见也不可取西游圣诞装备，原物留在仓库
	var tq := Kit.new_game()
	XState.current = tq
	XStarWarehouse._loaded_path = "<unloaded>"
	var tq_list := XStarWarehouse.withdrawable_gear()
	var tq_try := XStarWarehouse.withdraw_gear(tq, XStarWarehouse.gear()[0])
	_check("t809_tianqi_cannot_see_or_withdraw_xmas", tq_list.is_empty() and not tq_try and XStarWarehouse.gear().size() == 18)

	# 换另一个西游档 s_b（不同 orb_seed）冷读仓库并全部取出，逐字段比对
	var s_b := XState.new_game(3, 1, [8])
	s_b.orb_seed = 999999
	XState.current = s_b
	XStarWarehouse._loaded_path = "<unloaded>"
	var list_b := XStarWarehouse.withdrawable_gear()
	_check("t809_xiyou_b_sees_all_18", list_b.size() == 18, list_b.size())
	var wd_fail := []
	var pulled := {}
	for rec in list_b:
		if not XStarWarehouse.withdraw_gear(s_b, rec):
			wd_fail.append([rec.get("kind"), rec.get("base")])
		else:
			pulled["%s:%d" % [str(rec.get("kind", "")), int(rec.get("base", 0))]] = rec
	_check("t809_xiyou_b_withdraw_all_18", wd_fail.is_empty() and pulled.size() == 18 and XStarWarehouse.gear().is_empty(), [wd_fail, pulled.size()])

	var diff_items := []
	for k in before_map:
		var got_rec: Dictionary = pulled.get(k, {})
		if got_rec.is_empty():
			diff_items.append([k, "missing"])
			continue
		var norm_got := _wh_strip_expected(got_rec)
		if JSON.stringify(norm_got) != JSON.stringify(before_map[k]):
			diff_items.append([k, "mismatch"])
	_check("t809_all_18_exact_field_match", diff_items.is_empty(), diff_items)

	var holly_b: Dictionary = pulled.get("armor:%d" % XXmas.ARMOR_HOLLY_RING, {})
	var stock_b: Dictionary = pulled.get("armor:%d" % XXmas.ARMOR_STOCKING, {})
	var spirit_b: Dictionary = pulled.get("armor:%d" % XXmas.ARMOR_MOUNT_SPIRIT, {})
	var chaos_ids: Array = (XAbyssMerchant.config().get("affixes", {}).get("chaos", []) as Array).map(func(a): return int(a.id))
	var spirit_chaos_got := {}
	for f in spirit_b.get("affixIds", []):
		if f is Dictionary and str(f.get("table", "")) == "Armors" and chaos_ids.has(int(f.get("id", 0))):
			spirit_chaos_got[int(f.get("id", 0))] = true
	var b8: XActor = s_b.actor(8)
	b8.change_level(99)
	var b8_sock_slot := _slot_of(b8, 17)
	var b8_equipped := b8_sock_slot >= 0 and XEquipment.change(s_b, b8, b8_sock_slot, stock_b)
	var stock_b_view := XAffixAbsorb.view(stock_b, s_b, b8)
	_check("t809_special_meta_preserved", XXmasGear.holly_choice(holly_b) == 2
		and XXmasShop.stocking_seed_of(stock_b) == 20261224
		and XAffixAbsorb.absorptions(stock_b).filter(func(d): return d != null).size() == 2
		and b8_equipped and bool(stock_b_view.get(XAffixAbsorb.VIEW_FLAG, false))
		and spirit_chaos_got.size() >= 3,
		[XXmasGear.holly_choice(holly_b), XXmasShop.stocking_seed_of(stock_b), XAffixAbsorb.absorptions(stock_b), b8_equipped, spirit_chaos_got.size()])

	# 2. 见面礼装备不可存星级仓库：存不进／解锁改词条镶嵌后仍存不进／同款商店件能存／存档冷读后仍存不进
	var s_w := XState.new_game(3, 1, [8])
	s_w.orb_seed = 222222
	XState.current = s_w
	var wg_res := XXmasShop.claim_welcome_gift(s_w, 1, false)
	var wg_item: Dictionary = wg_res.get("item", {})
	var wg_key := str(wg_res.get("key", ""))
	var wg_kind := str(wg_item.get("kind", ""))
	var wg_base := int(wg_item.get("base", 0))
	_check("t809_welcome_gift_marked_and_card_note", bool(wg_res.ok) and not wg_item.is_empty()
		and XXmasGear.is_welcome_gift(wg_item)
		and bool((wg_item.get("meta", {}) as Dictionary).get(XXmasGear.META_WELCOME_GIFT, false))
		and str(wg_item.get("note", "")).contains(XXmasGear.WELCOME_BIND_LINE),
		[wg_res.get("ok"), wg_key, wg_item.get("meta", {}).get(XXmasGear.META_WELCOME_GIFT)])

	var wg_reason := XStarWarehouse.deposit_block_reason(s_w, wg_item)
	var wg_dep := XStarWarehouse.deposit_gear(s_w, wg_item)
	_check("t809_welcome_gift_cannot_deposit", wg_reason == XStarWarehouse.WELCOME_GIFT_BLOCKED
		and wg_dep == XStarWarehouse.WELCOME_GIFT_BLOCKED
		and not XStarWarehouse.can_deposit_gear(s_w, wg_item)
		and not XStarWarehouse.depositable_gear(s_w).any(func(e): return is_same(e, wg_item))
		and s_w.gear.any(func(e): return is_same(e, wg_item))
		and XStarWarehouse.gear().is_empty(), [wg_reason, wg_dep])

	# 解锁、改词条、镶嵌宝珠后标记不丢，依然存不进
	XItemMarks.toggle_lock(s_w, wg_item)
	var unlocked_ok := not XItemMarks.is_locked(s_w, wg_item)
	var aff_tbl := "Weapons" if wg_kind == "weapon" else "Armors"
	var sample_affix := {}
	for entry in (XDB.table(aff_tbl) as Array):
		if entry is Dictionary and int(entry.get("id", 0)) > 0 and XXmasGear.pool_ok(entry):
			sample_affix = entry
			break
	if not sample_affix.is_empty():
		XGear.combine(wg_item, sample_affix, "suffix")
		(wg_item.affixIds as Array).append({"table": aff_tbl, "id": int(sample_affix.id), "kind": "suffix"})
	XOrbs.ensure(wg_item)
	if (wg_item.augmentSlots as Array).is_empty():
		wg_item.augmentSlots = ["防具宝珠"]
		wg_item.augmentSlotEnable = [true]
		wg_item.augmentSlotItems = [XOrbs.NONE]
	wg_item.augmentSlotItems[0] = "item 1"
	_check("t809_welcome_gift_persists_after_unlock_affix_orb", unlocked_ok
		and XXmasGear.is_welcome_gift(wg_item)
		and XStarWarehouse.deposit_gear(s_w, wg_item) == XStarWarehouse.WELCOME_GIFT_BLOCKED
		and not XStarWarehouse.depositable_gear(s_w).any(func(e): return is_same(e, wg_item)))

	# 同款商店购买件能正常存入并换档取出
	var s_shop := XState.new_game(3, 1, [8])
	s_shop.orb_seed = 333333
	XState.current = s_shop
	XXmas.add_wine(s_shop, 500)
	var buy_res := XXmasShop.buy(s_shop, wg_key, 1 if wg_base == XXmas.ARMOR_HOLLY_RING else -1)
	var bought_item: Dictionary = buy_res.get("item", {})
	_check("t809_same_base_shop_item_can_deposit", bool(buy_res.ok)
		and str(bought_item.get("kind", "")) == wg_kind and int(bought_item.get("base", 0)) == wg_base
		and not XXmasGear.is_welcome_gift(bought_item)
		and str(bought_item.get("note", "")).contains(XXmasGear.BIND_LINE)
		and not str(bought_item.get("note", "")).contains("不可存入星级仓库")
		and XStarWarehouse.can_deposit_gear(s_shop, bought_item)
		and XStarWarehouse.depositable_gear(s_shop).any(func(e): return is_same(e, bought_item))
		and XStarWarehouse.deposit_gear(s_shop, bought_item) == ""
		and XStarWarehouse.gear().size() == 1, [buy_res.get("ok"), wg_key])

	# 存档冷读后见面礼装备仍存不进
	XState.current = s_w
	var saved_w := XSave.save(7)
	XState.current = null
	var loaded_w := saved_w and XSave.load_slot(7)
	var reloaded_wg: Array = XState.current.gear.filter(func(e): return str(e.get("kind", "")) == wg_kind and int(e.get("base", 0)) == wg_base) if loaded_w else []
	_check("t809_welcome_gift_still_blocked_after_cold_load", loaded_w and reloaded_wg.size() == 1
		and XXmasGear.is_welcome_gift(reloaded_wg[0])
		and str(reloaded_wg[0].get("note", "")).contains(XXmasGear.WELCOME_BIND_LINE)
		and XStarWarehouse.deposit_gear(XState.current, reloaded_wg[0]) == XStarWarehouse.WELCOME_GIFT_BLOCKED
		and not XStarWarehouse.depositable_gear(XState.current).any(func(e): return is_same(e, reloaded_wg[0])),
		[saved_w, loaded_w, reloaded_wg.size()])

	DirAccess.remove_absolute(XStarWarehouse.path())
	DirAccess.remove_absolute(XXmasClock.ledger_path())
	XStarWarehouse.path_override = old_wh_path
	XStarWarehouse.o_withdraw_txn = old_wh_txn
	XStarWarehouse._loaded_path = "<unloaded>"
	XXmasClock.ledger_path_override = old_ledger_path
	XXmasClock.reload_ledger()
	XXmas.reset_clock_overrides()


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
	_test_load_conflict()
	_test_tq_load_copy()
	_test_tianqi_zero_impact()
	_test_star_warehouse_transfer_and_welcome_gift()
	XXmas.ENABLED = true
	XXmas.reset_clock_overrides()
	XState.current = null
	kit.teardown()
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
