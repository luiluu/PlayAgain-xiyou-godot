extends Node
## T829 专项测试：编号（_yunUid）重复的云裳天衣卖一件少两件、按 _yunUid 找物误伤与老存档自然恢复独立。
## 全程使用 user:// 下的隔离测试目录，绝不触碰玩家真实存档。
## 覆盖：
## 1. 真实复现链路：做天衣 → 存档 → 存星级仓库 → 不存档读旧档 → 从星级仓库取出 → 卖掉其一（西游档＋启封档）；
## 2. 内存中已同 _yunUid 的两件天衣：卖第 2 件、卖第 1 件、穿 1 卖 1、存方桌仓库（WAREHOUSE_KEEP 开／关）、存星级仓库、穿脱、强化、云裳进阶消耗，均只动选中的那一件；
## 3. 已有重复 _yunUid 的老存档冷读（身上＋背包＋方桌仓库 3 件同号、无账本 profile 档、天启篇已带独立词条档、带未重放 remove 且指定 instance 档、再次存读幂等）：不删不吞，自然恢复各自独立。

var results := []
var _root_dir := ""
const SILK := 2942
const SHARD := 2530


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1600))
	return ok


func _ready() -> void:
	_run.call_deferred()


static func _drop_caches() -> void:
	XYunshangOrders._ledger = null
	XYunshangOrders._loaded_path = "<unloaded>"
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear = []
	XStarWarehouse._pets = []
	XStarWarehouse._pending = []
	XStarWarehouse._owners = {}


func _use_env(tag: String) -> String:
	var dir := _root_dir.path_join(tag)
	DirAccess.make_dir_recursive_absolute(dir)
	XSave.dir_override = dir
	XYunshangOrders.path_override = dir.path_join(XYunshangOrders.FILE)
	XStarWarehouse.path_override = dir.path_join("star_warehouse.json")
	XConfig.path_override = dir.path_join("options.json")
	XConfig._loaded_path = "<unloaded>"
	_drop_caches()
	return dir


func _make_state(tianqi: bool) -> XState:
	var s := XState.new_game(3, 1, [8])
	if tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [1]}
	XState.current = s
	s.actor_max_level = 99
	XYunshang.recruit(s)
	var ys: XActor = s.actor(XYunshang.ACTOR)
	ys.change_level_mv(55)
	XYunshang.sync(ys)
	return s


func _craft_robe(s: XState, seq_tag: String) -> Dictionary:
	s.gain_item(SILK, XYunshangOrders.COST)
	var e1 := XYunshangOrders.submit(s)
	check("craft.submit_" + seq_tag, e1 == "", e1)
	XYunshangOrders.start_battle()
	for t in XYunshangOrders.PROGRESS:
		XYunshangOrders.progress(s, "%s:%d" % [seq_tag, t])
	var before_ids := {}
	for e in s.gear:
		before_ids[str(e.get("instanceId", ""))] = true
	var e2 := XYunshangOrders.claim(s)
	check("craft.claim_" + seq_tag, e2 == "", e2)
	for e in s.gear:
		if not before_ids.has(str(e.get("instanceId", ""))):
			return e
	return {}


func _cold_load(slot := 1) -> XState:
	XState.current = null
	_drop_caches()
	if not XSave.load_slot(slot):
		return null
	return XState.current


func _find_upgrade_item_for_armor() -> int:
	for rec in XDB.table("Items"):
		if not (rec is Dictionary) or rec.is_empty():
			continue
		var up = rec.get("upgrade", {})
		if not (up is Dictionary) or up.is_empty() or not (up.get("issues", []) as Array).is_empty():
			continue
		var arr: Array = up.get("armor", [])
		if arr.is_empty():
			continue
		var types: Array = up.get("armorTypes", []).map(func(v): return int(v))
		if types.has(0) or types.has(1):
			if int(up.get("cost", 1)) <= 1 and int(up.get("boost", 0)) > 0 and arr.any(func(eff): return str(eff.get("op", "")) == "param"):
				return int(rec.id)
	return 0


func _test_star_dup_repro(tianqi: bool) -> void:
	var tag := "repro_tq" if tianqi else "repro_xy"
	_use_env(tag)
	var s := _make_state(tianqi)
	var r0 := _craft_robe(s, tag + "_0")
	r0["price"] = 1000
	var orig_uid := str(r0.get("_yunUid", ""))
	check(tag + ".orig_uid", orig_uid != "", orig_uid)
	check(tag + ".save1", XSave.save(1))

	# 存入星级仓库后不存档，直接冷读旧档，再从星级仓库取出 → 经典复现链路
	var dep_err := XStarWarehouse.deposit_gear(s, r0)
	check(tag + ".star_deposit", dep_err == "", dep_err)
	var s2 := _cold_load(1)
	check(tag + ".cold_load_has_1", s2 != null and XYunshangOrders.owned(s2).size() == 1)
	var wh_list := XStarWarehouse.withdrawable_gear()
	check(tag + ".star_has_1", wh_list.size() == 1, wh_list.size())
	var wd_ok := XStarWarehouse.withdraw_gear(s2, wh_list[0])
	check(tag + ".star_withdraw", wd_ok)
	var robes := XYunshangOrders.owned(s2)
	check(tag + ".two_robes_in_bag", robes.size() == 2, robes.size())
	var u0 := str(robes[0].get("_yunUid", ""))
	var u1 := str(robes[1].get("_yunUid", ""))
	check(tag + ".uids_distinct_after_withdraw", u0 != "" and u1 != "" and u0 != u1, [u0, u1])

	# 卖掉第 2 件：必须只少这一件，第 1 件完好保留
	var keep_id := str(robes[0].get("instanceId", ""))
	XItemMarks.sell(s2, robes[1])
	var after := XYunshangOrders.owned(s2)
	check(tag + ".sell_second_keeps_first", after.size() == 1 and str(after[0].get("instanceId", "")) == keep_id,
		[after.size(), after.map(func(e): return [e.get("instanceId"), e.get("_yunUid")])])
	check(tag + ".save2_and_reload", XSave.save(2) and _cold_load(2) != null and XYunshangOrders.owned(XState.current).size() == 1)


func _test_same_uid_ops() -> void:
	_use_env("ops_direct")
	var s := _make_state(false)
	var rA := _craft_robe(s, "ops_a")
	rA["price"] = 1000
	var dup_uid := str(rA.get("_yunUid", ""))
	var rB: Dictionary = rA.duplicate(true)
	rB.erase("instanceId")
	s.register_gear(rB)
	rB["_yunUid"] = dup_uid
	rB["name"] = str(rB.get("name", "")) + "_B"
	s.gear.append(rB)
	var idA := str(rA.instanceId)
	var idB := str(rB.instanceId)
	check("ops.setup_same_uid", idA != idB and str(rA._yunUid) == dup_uid and str(rB._yunUid) == dup_uid)

	# 1) 穿脱：只动选中的那一件（先穿 rB，再换 rA，再卸下）
	var ys: XActor = s.actor(XYunshang.ACTOR)
	var body_slot := ys.equip_slots().find(int(rA.etypeId))
	check("ops.equip_rB", XEquipment.change(s, ys, body_slot, rB) and is_same(ys.equips[body_slot], rB) and XYunshangOrders.owned(s).size() == 1 and is_same(XYunshangOrders.owned(s)[0], rA))
	check("ops.swap_rA", XEquipment.change(s, ys, body_slot, rA) and is_same(ys.equips[body_slot], rA) and XYunshangOrders.owned(s).size() == 1 and is_same(XYunshangOrders.owned(s)[0], rB))
	# 穿着 rA 时卖背包里的 rB：不能伤到穿着的 rA
	var rB_copy: Dictionary = rB.duplicate(true)
	rB_copy.erase("instanceId")
	s.register_gear(rB_copy)
	rB_copy["_yunUid"] = dup_uid
	s.gear.append(rB_copy)
	XItemMarks.sell(s, rB_copy)
	check("ops.sell_bag_keeps_worn_and_other", is_same(ys.equips[body_slot], rA) and XYunshangOrders.owned(s).size() == 1 and is_same(XYunshangOrders.owned(s)[0], rB),
		[ys.equips[body_slot] != null, XYunshangOrders.owned(s).size()])
	check("ops.unequip_rA", XEquipment.change(s, ys, body_slot, null) and XYunshangOrders.owned(s).size() == 2)

	# 2) 强化：只强化 rB，rA 的 boostCount 和属性不动
	var up_id := _find_upgrade_item_for_armor()
	check("ops.found_upgrade_item", up_id > 0, up_id)
	if up_id > 0:
		s.gain_item(up_id, 2)
		rA["upgradeSlots"] = maxi(int(rA.get("upgradeSlots", 0)), 4)
		rB["upgradeSlots"] = maxi(int(rB.get("upgradeSlots", 0)), 4)
		var bA0 := int(rA.get("boostCount", 0))
		var bB0 := int(rB.get("boostCount", 0))
		var pA0 := str(rA.get("params", []))
		rA["_yunUid"] = dup_uid
		rB["_yunUid"] = dup_uid
		var up_ok := XGearUpgrade.apply(s, rB, up_id)
		check("ops.upgrade_only_selected", up_ok and int(rB.get("boostCount", 0)) > bB0 and int(rA.get("boostCount", 0)) == bA0 and str(rA.get("params", [])) == pA0,
			[up_ok, rA.get("boostCount", 0), rB.get("boostCount", 0), XGearUpgrade.reason(rB, XDB.rec("Items", up_id), s.item_count(up_id))])

	# 3) 方桌仓库（WAREHOUSE_KEEP 开／关均只动选中的那一件）
	rA["_yunUid"] = dup_uid
	rB["_yunUid"] = dup_uid
	XWarehouse.create(s, "<测试仓库:50>")
	var prev_wk := XYunshangOrders.WAREHOUSE_KEEP
	for wk in [true, false]:
		XYunshangOrders.WAREHOUSE_KEEP = wk
		rA["_yunUid"] = dup_uid
		rB["_yunUid"] = dup_uid
		var dep_ok := XWarehouse.deposit(s, "armor", rB)
		var bag_left := XYunshangOrders.owned(s)
		var wh_armors: Array = XWarehouse.current(s).items["armor"]
		check("ops.warehouse_deposit_wk_%s" % str(wk), dep_ok and bag_left.size() == 1 and is_same(bag_left[0], rA) and wh_armors.size() == 1 and is_same(wh_armors[0], rB),
			[dep_ok, bag_left.size(), wh_armors.size()])
		check("ops.warehouse_withdraw_wk_%s" % str(wk), XWarehouse.withdraw(s, "armor", rB) and XYunshangOrders.owned(s).size() == 2)
	XYunshangOrders.WAREHOUSE_KEEP = prev_wk

	# 4) 直接卖第 2 件（同 _yunUid 下）：不能把第 1 件一起吞掉！
	rA["_yunUid"] = dup_uid
	rB["_yunUid"] = dup_uid
	XItemMarks.sell(s, rB)
	var left1 := XYunshangOrders.owned(s)
	check("ops.direct_sell_second_keeps_first", left1.size() == 1 and is_same(left1[0], rA),
		[left1.size(), left1.map(func(e): return [e.get("instanceId"), e.get("_yunUid")])])

	# 再造一件同号，直接卖第 1 件：第 2 件必须保留！
	var rC: Dictionary = rA.duplicate(true)
	rC.erase("instanceId")
	s.register_gear(rC)
	rA["_yunUid"] = dup_uid
	rC["_yunUid"] = dup_uid
	s.gear.append(rC)
	XItemMarks.sell(s, rA)
	var left2 := XYunshangOrders.owned(s)
	check("ops.direct_sell_first_keeps_second", left2.size() == 1 and is_same(left2[0], rC),
		[left2.size(), left2.map(func(e): return [e.get("instanceId"), e.get("_yunUid")])])

	# 最后把剩下的 rC 也卖掉，能干净卖出
	XItemMarks.sell(s, rC)
	check("ops.sell_remaining_clean", XYunshangOrders.owned(s).is_empty(), XYunshangOrders.owned(s).size())


func _test_advance_with_dup_uid() -> void:
	_use_env("advance_dup")
	var s := _make_state(false)
	var r1 := _craft_robe(s, "adv1")
	var r2 := _craft_robe(s, "adv2")
	var r3 := _craft_robe(s, "adv3")
	var shared_uid := str(r1._yunUid)
	# r4 与 r1 共享 _yunUid；r1 是玩家想保留的，选 [r4, r2, r3] 进阶
	var r4: Dictionary = r1.duplicate(true)
	r4.erase("instanceId")
	s.register_gear(r4)
	r4["_yunUid"] = shared_uid
	s.gear.append(r4)
	s.gain_item(SHARD, 60)
	var err := XYunshangOrders.advance(s, [r4, r2, r3])
	var left := XYunshangOrders.owned(s)
	check("adv.dup_keeps_unselected", err == "" and left.size() == 1 and is_same(left[0], r1),
		[err, left.size(), left.map(func(e): return [e.get("instanceId"), e.get("_yunUid")])])
	check("adv.save_and_reload_keeps_r1", XSave.save(1) and _cold_load(1) != null and XYunshangOrders.owned(XState.current).size() == 1)


func _test_legacy_save_recovery() -> void:
	# 3a) 老存档：身上 1 件 + 背包 1 件 + 方桌仓库 1 件，三件同 _yunUid
	_use_env("legacy_3copies")
	var s := _make_state(false)
	var r_worn := _craft_robe(s, "leg_w")
	r_worn["price"] = 1000
	var dup_uid := str(r_worn._yunUid)
	var ys: XActor = s.actor(XYunshang.ACTOR)
	var body_slot := ys.equip_slots().find(int(r_worn.etypeId))
	XEquipment.change(s, ys, body_slot, r_worn)

	var r_bag: Dictionary = r_worn.duplicate(true)
	r_bag.erase("instanceId")
	s.register_gear(r_bag)
	r_bag["_yunUid"] = dup_uid
	s.gear.append(r_bag)

	var r_wh: Dictionary = r_worn.duplicate(true)
	r_wh.erase("instanceId")
	s.register_gear(r_wh)
	r_wh["_yunUid"] = dup_uid
	XWarehouse.create(s, "<老仓库:50>")
	XWarehouse.current(s).items["armor"].append(r_wh)
	XWarehouse.current(s).currentCapacity = 1

	check("leg3.save", XSave.save(1))
	var s2 := _cold_load(1)
	check("leg3.loaded", s2 != null)
	var ys2: XActor = s2.actor(XYunshang.ACTOR)
	var w2 = ys2.equips[body_slot]
	var bag2 := XYunshangOrders.owned(s2)
	var wh2: Array = s2.warehouses["老仓库"].items["armor"]
	check("leg3.all_three_preserved", w2 is Dictionary and bag2.size() == 1 and wh2.size() == 1,
		[w2 is Dictionary, bag2.size(), wh2.size()])
	var u_w := str(w2.get("_yunUid", ""))
	var u_b := str(bag2[0].get("_yunUid", ""))
	var u_h := str(wh2[0].get("_yunUid", ""))
	check("leg3.worn_keeps_orig_and_all_distinct", u_w == dup_uid and u_b != "" and u_h != "" and u_w != u_b and u_w != u_h and u_b != u_h,
		[dup_uid, u_w, u_b, u_h])

	# 卖掉背包那件，取出仓库那件再卖掉，身上穿着的那件纹丝不动
	XItemMarks.sell(s2, bag2[0])
	check("leg3.sell_bag_keeps_worn_and_wh", ys2.equips[body_slot] is Dictionary and XYunshangOrders.owned(s2).is_empty() and s2.warehouses["老仓库"].items["armor"].size() == 1)
	XWarehouse.open(s2, "<老仓库>")
	XWarehouse.withdraw(s2, "armor", s2.warehouses["老仓库"].items["armor"][0])
	XItemMarks.sell(s2, XYunshangOrders.owned(s2)[0])
	check("leg3.sell_wh_keeps_worn", ys2.equips[body_slot] is Dictionary and str(ys2.equips[body_slot].get("_yunUid", "")) == dup_uid)

	# 存盘再冷读一次验证稳定幂等
	check("leg3.resave_idempotent", XSave.save(2) and _cold_load(2) != null and XState.current.actor(XYunshang.ACTOR).equips[body_slot] is Dictionary)

	# 3b) 老存档无 _yunProfile（从未建账本的档里带两件同 _yunUid 天衣）
	_use_env("legacy_no_profile")
	var sn := _make_state(false)
	var n1 := XGear.template("armor", XYunshang.ROBE_FIRST)
	n1["price"] = 1000
	n1["_yunUid"] = "orphan-dup-uid"
	sn.register_gear(n1)
	sn.gear.append(n1)
	var n2 := XGear.template("armor", XYunshang.ROBE_FIRST)
	n2["price"] = 1000
	n2["_yunUid"] = "orphan-dup-uid"
	sn.register_gear(n2)
	sn.gear.append(n2)
	check("leg_noprof.save", XSave.save(1))
	var sn2 := _cold_load(1)
	var nrobes := XYunshangOrders.owned(sn2)
	check("leg_noprof.both_kept_and_distinct", nrobes.size() == 2 and str(nrobes[0]._yunUid) != str(nrobes[1]._yunUid),
		nrobes.map(func(e): return str(e.get("_yunUid", ""))))
	XItemMarks.sell(sn2, nrobes[1])
	check("leg_noprof.sell_one_keeps_one", XYunshangOrders.owned(sn2).size() == 1)

	# 3c) 天启篇老存档：两件已迁移词条且词条不同的同 _yunUid 天衣，冷读后保住各自词条且 _yunUid 独立
	_use_env("legacy_tianqi_affix")
	var st := _make_state(true)
	var t1 := _craft_robe(st, "tq_1")
	var t2: Dictionary = t1.duplicate(true)
	t2.erase("instanceId")
	st.register_gear(t2)
	t2["_yunUid"] = str(t1._yunUid)
	var aff1 := _affix_sig(t1.get("tianqi_affixes", []))
	# 给 t2 打上不同词条（模拟玩家洗过其中一件）
	var custom_aff: Array = (t2.get("tianqi_affixes", []) as Array).duplicate(true)
	if not custom_aff.is_empty() and custom_aff[0] is Dictionary:
		custom_aff[0]["val"] = int(custom_aff[0].get("val", 1)) + 99
	t2["tianqi_affixes"] = custom_aff
	var aff2 := _affix_sig(t2.get("tianqi_affixes", []))
	st.gear.append(t2)
	check("leg_tq.save", XSave.save(1))
	var st2 := _cold_load(1)
	var trobes := XYunshangOrders.owned(st2)
	check("leg_tq.both_kept_affixes_intact_and_distinct",
		trobes.size() == 2 and str(trobes[0]._yunUid) != str(trobes[1]._yunUid)
		and _affix_sig(trobes[0].get("tianqi_affixes", [])) == aff1
		and _affix_sig(trobes[1].get("tianqi_affixes", [])) == aff2,
		[trobes.size(), trobes.map(func(e): return str(e.get("_yunUid", ""))), aff1, aff2,
		 _affix_sig(trobes[0].get("tianqi_affixes", [])), _affix_sig(trobes[1].get("tianqi_affixes", []))])
	# 再次存档冷读，独立编号不再漂移
	var uid_pair_1 := [str(trobes[0]._yunUid), str(trobes[1]._yunUid)]
	check("leg_tq.save2", XSave.save(2))
	var st3 := _cold_load(2)
	var trobes3 := XYunshangOrders.owned(st3)
	check("leg_tq.idempotent_after_resave",
		trobes3.size() == 2 and [str(trobes3[0]._yunUid), str(trobes3[1]._yunUid)] == uid_pair_1,
		[uid_pair_1, trobes3.map(func(e): return str(e.get("_yunUid", "")))])

	# 3d) 账本里已有未重放的 remove（指定 instance = 第 2 件），冷读含两件同 _yunUid 的旧档：只删指定 instance，保住第 1 件
	_use_env("legacy_pending_remove")
	var sp := _make_state(false)
	var p1 := _craft_robe(sp, "pend_1")
	var p_uid := str(p1._yunUid)
	var p2: Dictionary = p1.duplicate(true)
	p2.erase("instanceId")
	sp.register_gear(p2)
	p2["_yunUid"] = p_uid
	sp.gear.append(p2)
	var p1_id := str(p1.instanceId)
	var p2_id := str(p2.instanceId)
	check("leg_pend.save", XSave.save(1))
	# 手动往账本追加一条移除 p2 的记录（模拟曾卖掉 p2 后未存档读旧档）
	var raw_led: Dictionary = JSON.parse_string(XSaveSeal.read_text(XYunshangOrders.path()))
	var pid := str(sp.flags[XYunshangOrders.PROFILE_FLAG])
	(raw_led.profiles[pid].journal as Array).append({"remove": p_uid, "instance": p2_id, "baseId": int(p2.base), "src": "lose"})
	XSaveSeal.store(XYunshangOrders.path(), JSON.stringify(raw_led))
	var sp2 := _cold_load(1)
	var probes := XYunshangOrders.owned(sp2)
	check("leg_pend.removes_only_matching_instance", probes.size() == 1 and str(probes[0].instanceId) == p1_id,
		[probes.size(), probes.map(func(e): return [e.get("instanceId"), e.get("_yunUid")])])


static func _affix_sig(arr) -> Array:
	var out := []
	if not (arr is Array):
		return out
	for a in arr:
		if a is Dictionary:
			out.append([str(a.get("id", "")), snappedf(float(a.get("val", 0.0)), 0.0001)])
	return out


func _run() -> void:
	_root_dir = OS.get_user_data_dir().path_join("test_t829_yunshang_dup_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_root_dir)
	var prev_dir := XSave.dir_override
	var prev_yun := XYunshangOrders.path_override
	var prev_star := XStarWarehouse.path_override
	var prev_cfg := XConfig.path_override

	_test_star_dup_repro(false)
	_test_star_dup_repro(true)
	_test_same_uid_ops()
	_test_advance_with_dup_uid()
	_test_legacy_save_recovery()

	XSave.dir_override = prev_dir
	XYunshangOrders.path_override = prev_yun
	XStarWarehouse.path_override = prev_star
	XConfig.path_override = prev_cfg
	_drop_caches()
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
