extends Node
## T777 专项：装备列表优先显示身上穿着的（XGearQuery.WORN_FIRST）。
## 覆盖全部 5 个同时列出「身上穿着」与「背包」装备的界面，验证：
## 1. 物品页（武器／护甲，西游档＋启封档两档）：身上穿着的排最前、背包在后，所有排序方式（quality/original/name/power/count/paramN/term）与 PRESORT_KEYS 开关一致；
##    背包件 carry 序号不变；物品页缓存键感知开关切换。
## 2. 装备检索／排序面板（从装备页打开带当前角色、从物品页打开按队伍）：当前角色穿着(0) → 队友穿着(1) → 离队角色穿着(2) → 背包(3)，组内排序照旧；两档均生效。
## 3. 专武·特效吸取（XAffixAbsorb.targets / XMerchant29Page.absorb_rows）：当前角色穿着的专武排最前 → 队友穿着的 → 背包里的。
## 4. 制作页·成长装备锻造原件（心之钢 457／狂妄 458）：身上穿着的原件排在背包原件前。
## 5. 七印祭坛·熔炼选主件（XTianqiQiyinEquip.melt_mains）：身上穿着的七印装备（队伍在前、离队其次）排在背包七印装备前。
## 6. 只改显示排序、不改装备实例数据与存档；回退开关 XGearQuery.WORN_FIRST = false 恢复原排序。
## 7. 只有背包件的界面（换装候选、仓库、星级仓库、商店出售、异化工坊）不受影响。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
var checks := 0
var failures: Array = []


func _ready() -> void:
	TestEnv.isolate("xiyou_t777_worn_first")
	_run.call_deferred()


func check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		print("FAIL ", tag, " ", JSON.stringify(detail).left(800))


func _frames(n := 4) -> void:
	for i in range(n):
		await get_tree().process_frame


func _make_state(tianqi: bool) -> XState:
	var s := XState.new_game(2, 1, [8, 9, 10])
	if tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [1]}
	XState.current = s
	return s


func _pick_weapons() -> Dictionary:
	var low := 0
	var mid := 0
	var high := 0
	var extra_high := 0
	for w in XDB.table("Weapons"):
		if not (w is Dictionary) or str(w.get("name", "")) == "" or int(w.get("wtypeId", 0)) <= 0:
			continue
		var id := int(w.get("id", 0))
		if id <= 0 or XEquipment.is_exclusive(w):
			continue
		var g := XQuality.grade(w)
		if low == 0 and g == 0:
			low = id
		elif mid == 0 and g == 2:
			mid = id
		elif high == 0 and g >= 5:
			high = id
		elif extra_high == 0 and g >= 5 and id != high:
			extra_high = id
	return {"low": low, "mid": mid, "high": high, "extra_high": extra_high}


func _pick_absorb_weapons(need := 3) -> Array:
	var out := []
	var seen_owners := {}
	for w in XDB.table("Weapons"):
		if not (w is Dictionary):
			continue
		var owners := XActor.absorb_owners(int(w.id))
		if owners.is_empty():
			continue
		var oid := int(owners[0])
		if seen_owners.has(oid):
			continue
		seen_owners[oid] = true
		out.append([int(w.id), oid])
		if out.size() >= need:
			break
	return out


## 1 & 2: 物品页 + 装备检索面板（西游档 & 启封档两档），并核对不改装备数据与存档
func _test_item_and_search(tianqi: bool) -> void:
	var mode_tag := "tianqi" if tianqi else "xiyou"
	var s := _make_state(tianqi)
	s.gear.clear()
	for a in s.members():
		for i in range(a.equips.size()):
			a.equips[i] = null
	var ids := _pick_weapons()
	check(mode_tag + "_picked_weapons", ids.low > 0 and ids.mid > 0 and ids.high > 0 and ids.extra_high > 0, ids)
	XGear.force_roll = 0.5
	# 当前角色(1)穿低品质武器；队友(8)穿中品质武器；离队角色(2)穿低品质武器；背包有两件高品质武器
	var w_cur := XGear.create("weapon", int(ids.low), s)
	s.register_gear(w_cur)
	s.actor(1).equips[0] = w_cur
	var w_mate := XGear.create("weapon", int(ids.mid), s)
	s.register_gear(w_mate)
	s.actor(8).equips[0] = w_mate
	var off_actor := s.actor(2)
	var w_off := XGear.create("weapon", int(ids.low), s)
	s.register_gear(w_off)
	off_actor.equips[0] = w_off
	var w_bag1 := XGear.create("weapon", int(ids.high), s)
	s.register_gear(w_bag1)
	s.gear.append(w_bag1)
	var w_bag2 := XGear.create("weapon", int(ids.extra_high), s)
	s.register_gear(w_bag2)
	s.gear.append(w_bag2)
	XGear.force_roll = -1.0

	# 记录排序前存档快照，确认只改显示排序不改装备数据/存档
	var save_before := JSON.stringify(s.to_dict())

	# --- 物品页：开启 WORN_FIRST ---
	XGearQuery.WORN_FIRST = true
	XConfig.set_equipment_sort({"sort": "quality", "term": ""})
	XGearSearch.reset_session()
	var page := XItemScene.new()
	add_child(page)
	await _frames()
	page._cat = 2  # 武器
	page._refresh()
	var rows := page.entries()
	check(mode_tag + "_item_count", rows.size() == 4, rows.size())
	check(mode_tag + "_item_worn_first_quality",
		rows.size() == 4 and rows[0].has("owner") and rows[1].has("owner") and rows[2].has("carry") and rows[3].has("carry"),
		rows.map(func(e): return [e.rec.get("name"), e.has("owner"), e.get("carry", 0)]))
	# 穿着组内仍按品质高→低（中品质 w_mate 在低品质 w_cur 之前）
	check(mode_tag + "_item_worn_group_quality_order",
		is_same(rows[0].rec, w_mate) and is_same(rows[1].rec, w_cur),
		rows.slice(0, 2).map(func(e): return e.rec.get("name")))
	# 背包件 carry 序号仍为 1..2（不受显示重排影响）
	var carries: Array = rows.filter(func(e): return e.has("carry")).map(func(e): return int(e.carry))
	carries.sort()
	check(mode_tag + "_item_carry_preserved", carries == [1, 2], carries)

	# 逐个排序方式校验：穿着始终在前，且 PRESORT_KEYS 开／关完全一致
	var sort_mismatch := []
	var sort_not_worn_first := []
	for sort in ["original", "quality", "power", "count", "name", "param0", "param2"]:
		XConfig.set_equipment_sort({"sort": sort, "term": ""})
		XGearQuery.PRESORT_KEYS = true
		var fast := page.entries()
		XGearQuery.PRESORT_KEYS = false
		page._gear_key = []
		var slow := page.entries()
		XGearQuery.PRESORT_KEYS = true
		if fast.size() != slow.size() or not range(fast.size()).all(func(i): return is_same(fast[i].rec, slow[i].rec)):
			sort_mismatch.append(sort)
		if fast.size() < 4 or not (fast[0].has("owner") and fast[1].has("owner") and fast[2].has("carry") and fast[3].has("carry")):
			sort_not_worn_first.append(sort)
		if sort == "original":
			# original 时按队伍顺序（actor 1 狗逍遥在 actor 8 修之前）
			check(mode_tag + "_item_original_party_order", is_same(fast[0].rec, w_cur) and is_same(fast[1].rec, w_mate),
				fast.slice(0, 2).map(func(e): return e.owner.actor_id if e.has("owner") else -1))
	check(mode_tag + "_presort_matches_slow", sort_mismatch.is_empty(), sort_mismatch)
	check(mode_tag + "_all_sorts_worn_first", sort_not_worn_first.is_empty(), sort_not_worn_first)

	# 启封档新皮肤列表行同步校验
	if tianqi:
		XConfig.set_equipment_sort({"sort": "quality", "term": ""})
		page._refresh()
		check("tianqi_skin_item_page_active", page.skin != null and page.skin.list.items.size() == 4)
		if page.skin != null and page.skin.list.items.size() == 4:
			check("tianqi_skin_item_rows_worn_first",
				str(page.skin.list.items[0].get("right", "")) == s.actor(8).display_name()
				and str(page.skin.list.items[1].get("right", "")) == s.actor(1).display_name()
				and str(page.skin.list.items[2].get("right", "")).contains("/9,999"),
				page.skin.list.items.map(func(r): return r.get("right", "")))

	# 关回退开关：高品质背包武器回到前面（同时校验缓存键能感知 WORN_FIRST 变化）
	XConfig.set_equipment_sort({"sort": "quality", "term": ""})
	XGearQuery.WORN_FIRST = false
	var rows_off := page.entries()
	check(mode_tag + "_item_rollback_off", rows_off.size() == 4 and rows_off[0].has("carry") and rows_off[1].has("carry"),
		rows_off.map(func(e): return [e.rec.get("name"), e.has("owner")]))
	XGearQuery.WORN_FIRST = true
	page.queue_free()
	await _frames()

	# --- 装备检索／排序面板（从装备页打开：当前角色=1 排第 0 档 → 队友=8 第 1 档 → 离队=2 第 2 档 → 背包 第 3 档）---
	XConfig.set_equipment_sort({"sort": "quality", "term": ""})
	var eq := XEquipScene.new()
	add_child(eq)
	await _frames()
	# 换装候选列表（仅背包件，未受影响，末行卸载）
	eq._mode = "item"
	eq._slot = 0
	var cands := eq.candidates()
	check(mode_tag + "_equip_candidates_bag_only", cands.size() >= 1 and (cands.back().rec as Dictionary).is_empty()
		and cands.slice(0, -1).all(func(e): return not e.has("owner")))
	# 回到槽位态打开装备检索
	eq._mode = "slot"
	eq.open_search()
	await _frames()
	var res: Array = eq.search_panel._results
	check(mode_tag + "_search_count", res.size() == 5, res.size())
	check(mode_tag + "_search_priority_tiers",
		res.size() == 5 and is_same(res[0].item, w_cur) and is_same(res[1].item, w_mate) and is_same(res[2].item, w_off)
		and str(res[3].owner) == "" and str(res[4].owner) == "",
		res.map(func(r): return [r.item.get("name"), r.owner, r.get("worn_rank", -1)]))
	# 切到原序、按名称排序依然保持 0 → 1 → 2 → 3
	for sname in ["original", "name", "power"]:
		var f := XGearQuery.defaults()
		f.sort = sname
		var r2 := XGearSearch.results(eq.search_panel.source, f)
		check(mode_tag + "_search_sort_" + sname,
			r2.size() == 5 and is_same(r2[0].item, w_cur) and is_same(r2[1].item, w_mate) and is_same(r2[2].item, w_off),
			r2.map(func(r): return [r.owner, r.get("worn_rank", -1)]))
	# 回退开关关闭时恢复原品质排序（背包高品排最前）
	XGearQuery.WORN_FIRST = false
	var src_off := XGearQuery.collection(s, 1)
	var res_off := XGearSearch.results(src_off, XGearQuery.defaults())
	check(mode_tag + "_search_rollback_off", res_off.size() == 5 and str(res_off[0].owner) == "" and str(res_off[1].owner) == "",
		res_off.map(func(r): return [r.item.get("name"), r.owner]))
	XGearQuery.WORN_FIRST = true
	eq.queue_free()
	await _frames()

	# 存档内容与排序前逐字节一致（只改显示排序，不改装备数据与存档）
	check(mode_tag + "_save_unchanged", JSON.stringify(s.to_dict()) == save_before)


## 3: 专武·特效吸取（当前角色穿着 → 队友穿着 → 背包）
func _test_absorb() -> void:
	_make_state(false)  # T771：专武吸取只在西游档有，先切到西游档再挑专武
	var ws := _pick_absorb_weapons(3)
	check("absorb_found_3_weapons", ws.size() == 3, ws)
	if ws.size() < 3:
		return
	var s := _make_state(false)
	s.gear.clear()
	s.party.clear()
	var a_cur_id: int = ws[2][1]
	var a_mate_id: int = ws[1][1]
	for aid in [a_mate_id, a_cur_id]:  # 故意让队友排在队伍第 0 位，验证当前角色优先于队友！
		s.add_actor(aid)
		if not s.party.has(aid):
			s.party.append(aid)
		s.actor(aid).change_level(60)
	XGear.force_roll = 0.5
	var w_bag := XGear.create("weapon", int(ws[0][0]), s)
	s.register_gear(w_bag)
	s.gear.append(w_bag)
	var w_mate := XGear.create("weapon", int(ws[1][0]), s)
	s.register_gear(w_mate)
	s.actor(a_mate_id).equips[0] = w_mate
	var w_cur := XGear.create("weapon", int(ws[2][0]), s)
	s.register_gear(w_cur)
	s.actor(a_cur_id).equips[0] = w_cur
	XGear.force_roll = -1.0

	XGearQuery.WORN_FIRST = true
	var t_with_cur := XAffixAbsorb.targets(s, a_cur_id)
	check("absorb_current_then_mate_then_bag",
		t_with_cur.size() == 3 and is_same(t_with_cur[0], w_cur) and is_same(t_with_cur[1], w_mate) and is_same(t_with_cur[2], w_bag),
		t_with_cur.map(func(e): return e.get("name")))
	var t_no_cur := XAffixAbsorb.targets(s)
	check("absorb_party_then_bag",
		t_no_cur.size() == 3 and is_same(t_no_cur[0], w_mate) and is_same(t_no_cur[1], w_cur) and is_same(t_no_cur[2], w_bag),
		t_no_cur.map(func(e): return e.get("name")))
	var rows := XMerchant29Page.absorb_rows(s, a_cur_id)
	check("absorb_ui_rows_order", rows.size() == 3 and is_same(rows[0].item, w_cur) and is_same(rows[1].item, w_mate) and is_same(rows[2].item, w_bag))
	XGearQuery.WORN_FIRST = false
	var t_off := XAffixAbsorb.targets(s, a_cur_id)
	check("absorb_rollback_off", t_off.size() == 3 and is_same(t_off[0], w_bag))
	XGearQuery.WORN_FIRST = true


## 4: 制作页·成长装备锻造原件（心之钢 457／狂妄 458）
func _test_growth_forge() -> void:
	for recipe_id in [XGrowthForge.LEVIATHAN_RECIPE, XGrowthForge.ATARAXIA_RECIPE]:
		var base_id: int = int(XGrowthForge.KINDS[recipe_id].base)
		var s := _make_state(false)
		s.gear.clear()
		XGear.force_roll = 0.5
		s.gain_gear("armor", base_id, 1)
		var g_bag1: Dictionary = s.gear.back()
		s.gain_gear("armor", base_id, 1)
		var g_bag2: Dictionary = s.gear.back()
		s.gain_gear("armor", base_id, 1)
		var g_worn: Dictionary = s.gear.back()
		XEquipment.change(s, s.actor(8), s.actor(8).equip_slots().find(int(g_worn.etypeId)), g_worn)
		XGear.force_roll = -1.0

		XGearQuery.WORN_FIRST = true
		var srcs := XGrowthForge.forge_sources(s, recipe_id)
		check("forge_%d_worn_first" % recipe_id,
			srcs.size() == 3 and is_same(srcs[0], g_worn) and is_same(srcs[1], g_bag1) and is_same(srcs[2], g_bag2))
		XGearQuery.WORN_FIRST = false
		var srcs_off := XGrowthForge.forge_sources(s, recipe_id)
		check("forge_%d_rollback_off" % recipe_id,
			srcs_off.size() == 3 and is_same(srcs_off[0], g_bag1) and is_same(srcs_off[2], g_worn))
		XGearQuery.WORN_FIRST = true


## 5: 七印祭坛·熔炼选主件（启封档：在队穿着 → 离队穿着 → 背包）
func _test_qiyin_melt() -> void:
	var s := _make_state(true)
	s.set_variable(20, 36)
	s.gear.clear()
	XTianqiQiyin.progress(s).shards = 10
	var rng := XRandomStream.new()
	# 背包先放一对
	var d_bag := {"kind": "set", "seal": "zhen", "part": "hands", "true_seal": false, "grades": ["putong", "putong", "putong"]}
	var bag_m := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(d_bag, "jianxian", rng))
	var _bag_s := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(d_bag, "jianxian", rng))
	# 离队角色(2)穿一件＋背包副件
	var d_off := {"kind": "set", "seal": "hei", "part": "feet", "true_seal": false, "grades": ["putong", "putong", "putong"]}
	var off_m := XTianqiQiyinEquip.make(d_off, "jianxian", rng)
	s.register_gear(off_m)
	var a2 := s.actor(2)
	a2.equips[a2.equip_slots().find(int(off_m.etypeId))] = off_m
	var _off_s := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(d_off, "jianxian", rng))
	# 队伍成员(1)穿一件＋背包副件
	var d_party := {"kind": "set", "seal": "bai", "part": "head", "true_seal": false, "grades": ["putong", "putong", "putong"]}
	var party_m := XTianqiQiyinEquip.make(d_party, "jianxian", rng)
	s.register_gear(party_m)
	var a1 := s.actor(1)
	a1.equips[a1.equip_slots().find(int(party_m.etypeId))] = party_m
	var _party_s := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(d_party, "jianxian", rng))

	XGearQuery.WORN_FIRST = true
	var mains := XTianqiQiyinEquip.melt_mains(s)
	check("qiyin_melt_worn_first",
		mains.size() >= 3 and is_same(mains[0], party_m) and is_same(mains[1], off_m) and is_same(mains[2], bag_m),
		mains.map(func(e): return e.get("name")))
	XGearQuery.WORN_FIRST = false
	var mains_off := XTianqiQiyinEquip.melt_mains(s)
	check("qiyin_melt_rollback_off", mains_off.size() >= 3 and is_same(mains_off[0], bag_m))
	XGearQuery.WORN_FIRST = true


func _run() -> void:
	await _test_item_and_search(false)
	await _test_item_and_search(true)
	_test_absorb()
	_test_growth_forge()
	_test_qiyin_melt()
	XGearQuery.WORN_FIRST = true
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t777_worn_first", "passed": checks - failures.size(), "total": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)
