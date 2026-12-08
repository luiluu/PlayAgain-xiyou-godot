extends Node
## T757 西游档锻造书修复回归测试（Kyo 12-08 D330 及补充）：
## 1. Item 3047（非天）用后珠宝列表出现 461 极光剑一*剑道并可打造；老档 known["461"] 读档直接生效；掉率未改。
## 2. Item 3045（光明独角兽）用后珠宝列表出现 463 光明独角兽并可打造，打造列表不出现麒麟对剑*极；掉率未改。
## 3. Item 3058（极光剑一残卷）用后不消耗、不点亮 458、打造列表不出现杰作无我；西游档说明改为纪念收藏品口吻；
##    老档已点亮的 known["458"] 不收回；掉落未改。
## 4. 麒麟 3055/3056（460/462）与专武图纸 3501/3502（466/467）仍可用且互不串号。
## 5. 老档 known["463"/"464"] 一次性幂等迁移（宁多给、不收回、带版本标记、干净档不污染 flags）。
## 6. 回退开关 XXiyouForgeBooks.ENABLED、XCanglong.original_data()、共享原表未污染、天启篇零改动。

const Kit := preload("res://tests/lib/tq_save_kit.gd")

class FakeHost extends Node:
	var state: XState
	var toasts: Array = []
	func toast(msg: String) -> void:
		toasts.append(msg)
		XToast.show_text(msg)
	func say(_face: String, _fi: int, _text: String, _name := "") -> void:
		pass
	func wait_frames(_n: int) -> void:
		pass

var results := []


func _ready() -> void:
	_run.call_deferred()


func check(label: String, ok: bool, detail = null) -> bool:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(600))
	return ok


func _frames(n := 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _make_xiyou(level := 60, party := [1, 142, 147]) -> XState:
	var s := XState.new_game_blank()
	s.party.clear()
	for id in party:
		s.add_actor(int(id))
		s.actor(int(id)).change_level(level)
	s.map_id = 4
	XState.current = s
	return s


func _use_item_via_scene(s: XState, item_id: int) -> Dictionary:
	XState.current = s
	var t0 := XToast.shown.size()
	var item_scene := XItemScene.new()
	add_child(item_scene)
	await _frames(2)
	var rec := XDB.rec("Items", item_id)
	var want_sym := "keyItem" if int(rec.get("itypeId", 1)) == 2 else "item"
	var cat := 0
	for ci in XShop.CATEGORIES.size():
		if str(XShop.CATEGORIES[ci][1]) == want_sym:
			cat = ci
			break
	item_scene._cat = cat
	item_scene._refresh()
	var list := item_scene.entries()
	var idx := -1
	for i in list.size():
		if int(list[i].rec.get("id", 0)) == item_id:
			idx = i
			break
	var usable := false
	if idx >= 0:
		item_scene._index = idx
		item_scene._item = list[idx].rec
		usable = item_scene._usable(item_scene._item)
		if usable:
			item_scene._use_direct()
	var reserved := s.peek_common_event()
	item_scene.queue_free()
	await _frames(1)
	if reserved > 0:
		s.clear_common_event()
		await _run_ce(s, reserved)
	return {"found": idx >= 0, "usable": usable, "reserved": reserved, "toasts": XToast.shown.slice(t0)}


func _run_ce(s: XState, ce_id: int) -> Array:
	XState.current = s
	var host := FakeHost.new()
	host.state = s
	add_child(host)
	var ce := XDB.rec("CommonEvents", ce_id)
	var interp := MVInterpreter.new(host, 4, 0, ce.get("list", []))
	await interp.run()
	var out := host.toasts.duplicate()
	host.queue_free()
	await _frames(1)
	return out


func _crafting_cat_ids(s: XState, cat_index: int) -> Array:
	XState.current = s
	var page := XCraftingScene.new()
	add_child(page)
	await _frames(2)
	page.select_category(cat_index)
	page.ok()
	var ids: Array = page.list.map(func(r): return int(r.id))
	page.queue_free()
	await _frames(1)
	return ids


func _run() -> void:
	XSave.dir_override = "user://test_xiyou_t757_forge_books"
	XConfig.path_override = XSave.dir().path_join("options.json")
	XMessageBox.auto = true
	var was_ql := XQilinxing.ENABLED
	var was_bf := XQilinxing.GAP_BACKFILL
	var was_fb := XXiyouForgeBooks.ENABLED
	XQilinxing.ENABLED = true
	XQilinxing.GAP_BACKFILL = true
	XXiyouForgeBooks.ENABLED = true
	XQilinxing.clear_cache()
	XXiyouForgeBooks.clear_cache()

	check("test_mode_off", not XTestMode.unlocked() and not XTestMode.enabled())
	await _check_3047_feitian()
	await _check_3045_unicorn()
	await _check_3058_relic()
	await _check_qilin_3055_3056_and_bps()
	await _check_old_save_migration()
	await _check_rollback_and_tianqi()

	XQilinxing.ENABLED = was_ql
	XQilinxing.GAP_BACKFILL = was_bf
	XXiyouForgeBooks.ENABLED = was_fb
	XQilinxing.clear_cache()
	XXiyouForgeBooks.clear_cache()

	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size(), "results": results}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 1. 非天 Item 3047 → 配方 461 ----
func _check_3047_feitian() -> void:
	var s := _make_xiyou()
	s.gain_item(3047, 1)
	var u := await _use_item_via_scene(s, 3047)
	check("feitian_3047_used_ce9021",
		u.found and u.usable and int(u.reserved) == 9021 and s.item_count(3047) == 0
		and bool(s.crafting.get("known", {}).get("461", false))
		and (u.toasts as Array).any(func(t): return str(t).contains("极光剑一*剑道")), u)
	var jewelry := await _crafting_cat_ids(s, 3)
	var forge := await _crafting_cat_ids(s, 1)
	check("feitian_461_in_jewelry_ui", jewelry.has(461) and not forge.has(461), [jewelry, forge])
	var r461 := XCrafting.recipe(461)
	check("feitian_461_schema",
		not r461.is_empty() and str(r461.category) == "珠宝" and int(r461.craftLevel) == 1
		and int(r461.goldCost) == 0 and str(r461.result.type) == "weapon" and int(r461.result.id) == 4003
		and (r461.materials as Array).size() == 3, r461)
	s.gain_gear("weapon", 4002, 1)
	s.gain_item(2530, 200)
	s.gain_item(2867, 5)
	check("feitian_461_craftable", XCrafting.craftable(s, r461))
	var out := XCrafting.craft(s, r461, 0.0)
	check("feitian_461_crafted_4003",
		int(out.get("id", 0)) == 4003 and s.gear_count("weapon", 4002) == 0
		and s.gear_count("weapon", 4003) == 1 and s.item_count(2530) == 0 and s.item_count(2867) == 0)

	# 老档 known["461"] 已为 true 读档自动生效
	var old_s := _make_xiyou()
	old_s.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	old_s.crafting["known"] = {"461": true}
	var loaded := XState.from_dict(JSON.parse_string(JSON.stringify(old_s.to_dict())))
	var old_jewelry := await _crafting_cat_ids(loaded, 3)
	check("feitian_old_save_auto_active",
		old_jewelry.has(461) and XCrafting.known(loaded, XCrafting.recipe(461))
		and not loaded.flags.has(XXiyouForgeBooks.MIGRATE_FLAG), [old_jewelry, loaded.flags])

	# 掉落率未改
	var e2003 := XDB.rec("Enemies", 2003)
	var d0: Dictionary = (e2003.get("dropItems", []) as Array)[0]
	check("feitian_3047_drop_unchanged", int(d0.kind) == 1 and int(d0.dataId) == 3047 and int(d0.denominator) == 500, d0)


# ---- 2. 光明独角兽 Item 3045 → 配方 463，不串麒麟对剑*极 ----
func _check_3045_unicorn() -> void:
	var s := _make_xiyou()
	s.gain_item(3045, 1)
	var u := await _use_item_via_scene(s, 3045)
	check("unicorn_3045_used_ce9019",
		u.found and u.usable and int(u.reserved) == 9019 and s.item_count(3045) == 0
		and bool(s.crafting.get("known", {}).get("463", false))
		and not bool(s.crafting.get("known", {}).get(str(XQilinxing.RECIPE_W74), false))
		and (u.toasts as Array).any(func(t): return str(t).contains("光明独角兽")), u)
	var jewelry := await _crafting_cat_ids(s, 3)
	var forge := await _crafting_cat_ids(s, 1)
	check("unicorn_463_in_jewelry_no_w74_in_forge",
		jewelry.has(463) and not forge.has(XQilinxing.RECIPE_W74) and not forge.has(463), [jewelry, forge])
	var r463 := XCrafting.recipe(463)
	check("unicorn_463_schema",
		not r463.is_empty() and str(r463.category) == "珠宝" and int(r463.craftLevel) == 1
		and str(r463.result.type) == "armor" and int(r463.result.id) == 7997
		and (r463.materials as Array).size() == 3, r463)
	s.gain_gear("armor", 4472, 1)
	s.gain_item(2530, 200)
	s.gain_item(2867, 5)
	check("unicorn_463_craftable", XCrafting.craftable(s, r463))
	var out := XCrafting.craft(s, r463, 0.0)
	check("unicorn_463_crafted_7997",
		int(out.get("id", 0)) == 7997 and s.gear_count("armor", 4472) == 0
		and s.gear_count("armor", 7997) == 1 and s.item_count(2530) == 0 and s.item_count(2867) == 0)

	# 掉落率未改
	var e2001 := XDB.rec("Enemies", 2001)
	var drops: Array = e2001.get("dropItems", [])
	check("unicorn_3045_drop_unchanged",
		drops.any(func(d): return int(d.kind) == 1 and int(d.dataId) == 3045 and int(d.denominator) == 700), drops)


# ---- 3. 极光剑一残卷 Item 3058：无害化 + 纪念收藏品说明 + 老档 458 不收回 ----
func _check_3058_relic() -> void:
	var s := _make_xiyou()
	var rec := XDB.rec("Items", 3058)
	var raw: Dictionary = XDB.table("Items")[3058]
	check("relic_3058_text_and_non_consumable",
		str(rec.get("description", "")) == XXiyouForgeBooks.ITEM_3058_DESC
		and not bool(rec.get("consumable", true))
		and not str(rec.get("note", "")).contains("学习需求:珠宝等级1")
		and str(rec.get("note", "")).contains(XXiyouForgeBooks.ITEM_3058_APS_NEW), [rec.get("description"), rec.get("note")])
	check("relic_3058_raw_table_untouched",
		str(raw.get("description", "")).contains("上面记载着一些制作的技巧") and bool(raw.get("consumable", false)))

	s.gain_item(3058, 1)
	var u := await _use_item_via_scene(s, 3058)
	check("relic_3058_harmless_no_458",
		u.found and u.usable and int(u.reserved) == 9037 and s.item_count(3058) == 1
		and not bool(s.crafting.get("known", {}).get("458", false))
		and (u.toasts as Array).any(func(t): return str(t).contains("收藏价值")), u)
	var forge := await _crafting_cat_ids(s, 1)
	var jewelry := await _crafting_cat_ids(s, 3)
	check("relic_3058_no_hubris_in_forge", not forge.has(458) and jewelry.is_empty(), [forge, jewelry])

	# 老档已因 3058 误点亮 known["458"]：不收回，杰作无我仍可用
	var old458 := _make_xiyou()
	old458.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	old458.crafting["known"] = {"458": true}
	var loaded458 := XState.from_dict(JSON.parse_string(JSON.stringify(old458.to_dict())))
	check("relic_old_save_keeps_458",
		bool(loaded458.crafting.get("known", {}).get("458", false))
		and XCrafting.known(loaded458, XCrafting.recipe(458)))
	loaded458.gain_item(3058, 1)
	await _use_item_via_scene(loaded458, 3058)
	check("relic_reuse_still_keeps_458", bool(loaded458.crafting.get("known", {}).get("458", false)))

	# 掉落未改
	var e2020 := XDB.rec("Enemies", 2020)
	var drops: Array = e2020.get("dropItems", [])
	check("relic_3058_drop_unchanged",
		drops.any(func(d): return int(d.kind) == 1 and int(d.dataId) == 3058 and int(d.denominator) == 1000), drops)


# ---- 4. 麒麟 3055/3056 与专武图纸 3501/3502（466/467）仍可用 ----
func _check_qilin_3055_3056_and_bps() -> void:
	var s := _make_xiyou()
	s.gain_item(3055, 1)
	s.gain_item(3056, 1)
	await _use_item_via_scene(s, 3055)
	await _use_item_via_scene(s, 3056)
	var jewelry := await _crafting_cat_ids(s, 3)
	check("qilin_3055_3056_jewelry_visible", jewelry.has(460) and jewelry.has(462) and not jewelry.has(463), jewelry)
	s.gain_gear("armor", 7989, 2)
	s.gain_item(2530, 400)
	s.gain_item(2867, 10)
	var a134 := XCrafting.craft(s, XCrafting.recipe(460), 0.0)
	var a135 := XCrafting.craft(s, XCrafting.recipe(462), 0.0)
	check("qilin_3055_3056_craft_ok", int(a134.get("id", 0)) == 134 and int(a135.get("id", 0)) == 135)

	# 专武图纸 3501/3502 → CE 1298/1299 → 打造 466/467（不点亮 463）
	await _run_ce(s, XQilinxing.CE_BP_W74)
	await _run_ce(s, XQilinxing.CE_BP_W75)
	var forge := await _crafting_cat_ids(s, 1)
	var jewelry2 := await _crafting_cat_ids(s, 3)
	check("qilin_bps_learn_466_467_not_463",
		XQilinxing.RECIPE_W74 == 466 and XQilinxing.RECIPE_W75 == 467
		and forge.has(466) and forge.has(467)
		and not bool(s.crafting.get("known", {}).get("463", false)) and not jewelry2.has(463), [forge, jewelry2])


# ---- 5. 老档 known["463"/"464"] 一次性幂等迁移 ----
func _check_old_save_migration() -> void:
	# 隔离星级仓库，避免污染本机或测试间状态
	var tmp_sw := "user://test_xiyou_t757_star_wh.json"
	if FileAccess.file_exists(tmp_sw):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_sw))
	var prev_sw_path := XStarWarehouse.path_override
	XStarWarehouse.path_override = tmp_sw
	XStarWarehouse._loaded_path = "<unloaded>"

	# Case A: 纯 3045 老档（未打 584、无 464、无 W74/W75）→ 不补 466，保留 463，打版本标记；之后打 584 重读仍不补 466
	var sa := _make_xiyou()
	sa.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	sa.crafting["known"] = {"463": true}
	var la := XState.from_dict(JSON.parse_string(JSON.stringify(sa.to_dict())))
	var ka: Dictionary = la.crafting.get("known", {})
	check("mig_case_a_3045_only_no_466",
		bool(ka.get("463", false)) and not bool(ka.get("466", false)) and not bool(ka.get("467", false))
		and int(la.flags.get(XXiyouForgeBooks.MIGRATE_FLAG, 0)) == XXiyouForgeBooks.MIGRATE_REV, [ka, la.flags])
	XEnemyBook.add_defeat(la, 584)
	var la2 := XState.from_dict(JSON.parse_string(JSON.stringify(la.to_dict())))
	check("mig_case_a_idempotent_after_584",
		bool(la2.crafting.get("known", {}).get("463", false)) and not bool(la2.crafting.get("known", {}).get("466", false)))

	# Case B: 打过 584 + known["463"] → 补 466，同时保留 463（宁多给、不收回）
	var sb := _make_xiyou()
	sb.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	sb.crafting["known"] = {"463": true}
	XEnemyBook.add_defeat(sb, 584)
	var lb := XState.from_dict(JSON.parse_string(JSON.stringify(sb.to_dict())))
	var kb: Dictionary = lb.crafting.get("known", {})
	check("mig_case_b_defeat_584_grants_466_keeps_463",
		bool(kb.get("466", false)) and bool(kb.get("463", false)) and not bool(kb.get("467", false))
		and int(lb.flags.get(XXiyouForgeBooks.MIGRATE_FLAG, 0)) == XXiyouForgeBooks.MIGRATE_REV, kb)

	# Case C1: known["463"] + known["464"]（未打 584）→ 补 466 和 467，463/464 均不清
	var sc1 := _make_xiyou()
	sc1.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	sc1.crafting["known"] = {"463": true, "464": true}
	var lc1 := XState.from_dict(JSON.parse_string(JSON.stringify(sc1.to_dict())))
	var kc1: Dictionary = lc1.crafting.get("known", {})
	check("mig_case_c1_463_and_464_grants_466_467",
		bool(kc1.get("466", false)) and bool(kc1.get("467", false))
		and bool(kc1.get("463", false)) and bool(kc1.get("464", false)), kc1)

	# Case C2: 只有 known["464"] → 只补 467，不补 466
	var sc2 := _make_xiyou()
	sc2.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	sc2.crafting["known"] = {"464": true}
	var lc2 := XState.from_dict(JSON.parse_string(JSON.stringify(sc2.to_dict())))
	var kc2: Dictionary = lc2.crafting.get("known", {})
	check("mig_case_c2_only_464_grants_467",
		bool(kc2.get("467", false)) and bool(kc2.get("464", false)) and not bool(kc2.get("466", false)), kc2)

	# Case D: 包 / 装备 / 普通仓库持有 W74 或 W75 + known["463"] → 补 466 且保留 463
	var sd_bag := _make_xiyou()
	sd_bag.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	sd_bag.crafting["known"] = {"463": true}
	sd_bag.gain_gear("weapon", 74, 1)
	var ld_bag := XState.from_dict(JSON.parse_string(JSON.stringify(sd_bag.to_dict())))
	check("mig_case_d_bag_w74", bool(ld_bag.crafting.get("known", {}).get("466", false)) and bool(ld_bag.crafting.get("known", {}).get("463", false)))

	var sd_eq := _make_xiyou()
	sd_eq.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	sd_eq.crafting["known"] = {"463": true}
	sd_eq.gain_gear("weapon", 75, 1)
	var w75_inst: Dictionary = sd_eq.gear.filter(func(e): return e.kind == "weapon" and int(e.base) == 75)[0]
	sd_eq.gear.erase(w75_inst)
	sd_eq.actor(142).equips[0] = w75_inst
	var ld_eq := XState.from_dict(JSON.parse_string(JSON.stringify(sd_eq.to_dict())))
	check("mig_case_d_equip_w75", bool(ld_eq.crafting.get("known", {}).get("466", false)) and bool(ld_eq.crafting.get("known", {}).get("463", false)))

	var sd_wh := _make_xiyou()
	sd_wh.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	sd_wh.crafting["known"] = {"463": true}
	sd_wh.warehouses["main"] = {"items": {"weapon": [{"kind": "weapon", "base": 74, "id": 74}]}}
	var ld_wh := XState.from_dict(JSON.parse_string(JSON.stringify(sd_wh.to_dict())))
	check("mig_case_d_warehouse_w74", bool(ld_wh.crafting.get("known", {}).get("466", false)) and bool(ld_wh.crafting.get("known", {}).get("463", false)))

	# Case D4: 星级仓库中已有 W74 记录 + known["463"] → 补 466 且保留 463
	var sd_sw := _make_xiyou()
	sd_sw.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	sd_sw.crafting["known"] = {"463": true}
	XStarWarehouse.gear().append({"kind": "weapon", "base": 74, "id": 74})
	var ld_sw := XState.from_dict(JSON.parse_string(JSON.stringify(sd_sw.to_dict())))
	check("mig_case_d_star_warehouse_w74",
		ld_sw.gear_count("weapon", 74) == 0
		and bool(ld_sw.crafting.get("known", {}).get("466", false)) and bool(ld_sw.crafting.get("known", {}).get("463", false)),
		ld_sw.crafting)
	# 清空临时星级仓库，避免影响后续 Case E/F
	XStarWarehouse.gear().clear()
	XStarWarehouse._loaded_path = "<unloaded>"

	# Case E: 无 463/464 的干净旧档读档不写 flags（保护 save_roundtrip）
	var se := _make_xiyou()
	se.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	var raw_e: Dictionary = JSON.parse_string(JSON.stringify(se.to_dict()))
	var le := XState.from_dict(raw_e.duplicate(true))
	check("mig_case_e_clean_old_save_no_flag", not le.flags.has(XXiyouForgeBooks.MIGRATE_FLAG), le.flags)

	# Case F: 无 463/464 的旧档升版读入后吃 3045，再打 584 存读档 → 不误迁 466
	XEnemyBook.add_defeat(le, 584)
	le.gain_item(3045, 1)
	await _use_item_via_scene(le, 3045)
	var le2 := XState.from_dict(JSON.parse_string(JSON.stringify(le.to_dict())))
	check("mig_case_f_post_upgrade_3045_no_false_466",
		int(le.flags.get(XXiyouForgeBooks.MIGRATE_FLAG, 0)) == XXiyouForgeBooks.MIGRATE_REV
		and bool(le2.crafting.get("known", {}).get("463", false))
		and not bool(le2.crafting.get("known", {}).get("466", false)), le2.crafting)

	# Case G: 幂等性（已迁移档手动忘掉 466 再读档不重复点亮）
	lb.crafting["known"]["466"] = false
	var lb2 := XState.from_dict(JSON.parse_string(JSON.stringify(lb.to_dict())))
	check("mig_case_g_one_shot_idempotent", not bool(lb2.crafting.get("known", {}).get("466", false)))

	# 还原星级仓库
	if FileAccess.file_exists(tmp_sw):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_sw))
	XStarWarehouse.path_override = prev_sw_path
	XStarWarehouse._loaded_path = "<unloaded>"


# ---- 6. 回退开关、XCanglong.original_data()、天启篇零改动 ----
func _ce_has_plugin_cmd(ce: Dictionary, exact_cmd: String) -> bool:
	for c in ce.get("list", []):
		if c is Dictionary and int(c.get("code", 0)) == 356 \
				and c.get("parameters") is Array and not c.parameters.is_empty() \
				and str(c.parameters[0]).strip_edges() == exact_cmd:
			return true
	return false


func _check_rollback_and_tianqi() -> void:
	var s := _make_xiyou()
	check("xiyou_total_recipes_464", XCrafting.recipes().size() == 464)

	# 独立回退开关 XXiyouForgeBooks.ENABLED = false：麒麟对剑配方查找、列表、CE 1298/1299 同步回到 T702 的 463/464
	XXiyouForgeBooks.ENABLED = false
	XXiyouForgeBooks.clear_cache()
	var list_off_ids: Array = XCrafting.recipes().map(func(r): return int(r.id))
	var r463_off := XCrafting.recipe(463)
	var r464_off := XCrafting.recipe(464)
	check("rollback_fb_off_recipes",
		list_off_ids.size() == 462
		and list_off_ids.has(460) and list_off_ids.has(462) and list_off_ids.has(463) and list_off_ids.has(464)
		and not list_off_ids.has(461) and not list_off_ids.has(466) and not list_off_ids.has(467)
		and XCrafting.recipe(461).is_empty() and XCrafting.recipe(466).is_empty() and XCrafting.recipe(467).is_empty()
		and not XCrafting.recipe(460).is_empty() and not XCrafting.recipe(462).is_empty()
		and str(r463_off.get("category", "")) == "打造" and str(r463_off.get("result", {}).get("type", "")) == "weapon" and int(r463_off.get("result", {}).get("id", 0)) == 74
		and str(r464_off.get("category", "")) == "打造" and str(r464_off.get("result", {}).get("type", "")) == "weapon" and int(r464_off.get("result", {}).get("id", 0)) == 75,
		[list_off_ids.size(), r463_off, r464_off])
	var ce1298_off := XDB.rec("CommonEvents", XQilinxing.CE_BP_W74)
	var ce1299_off := XDB.rec("CommonEvents", XQilinxing.CE_BP_W75)
	check("rollback_fb_off_ce_1298_1299_back_to_463_464",
		_ce_has_plugin_cmd(ce1298_off, "crafting learn 463") and not _ce_has_plugin_cmd(ce1298_off, "crafting learn 466")
		and _ce_has_plugin_cmd(ce1299_off, "crafting learn 464") and not _ce_has_plugin_cmd(ce1299_off, "crafting learn 467"))
	var s_bp_off := _make_xiyou()
	await _run_ce(s_bp_off, XQilinxing.CE_BP_W74)
	await _run_ce(s_bp_off, XQilinxing.CE_BP_W75)
	var k_bp_off: Dictionary = s_bp_off.crafting.get("known", {})
	check("rollback_fb_off_ce_runs_learn_463_464",
		bool(k_bp_off.get("463", false)) and bool(k_bp_off.get("464", false))
		and not bool(k_bp_off.get("466", false)) and not bool(k_bp_off.get("467", false))
		and not s_bp_off.flags.has(XXiyouForgeBooks.MIGRATE_FLAG), [k_bp_off, s_bp_off.flags])
	var rec3058_off := XDB.rec("Items", 3058)
	var ce9037_off := XDB.rec("CommonEvents", 9037)
	check("rollback_fb_off_3058_restored",
		str(rec3058_off.get("description", "")).contains("上面记载着一些制作的技巧")
		and bool(rec3058_off.get("consumable", false))
		and _ce_has_plugin_cmd(ce9037_off, "crafting learn 458"))

	# 关闭开关读入 T702 老档（known 含 463/464、击败 584、无版本标记）：制作页可见麒麟对剑*极／星，查 463/464 得到它们
	var t702_old := _make_xiyou()
	t702_old.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	t702_old.crafting["known"] = {"463": true, "464": true}
	XEnemyBook.add_defeat(t702_old, 584)
	var loaded_off := XState.from_dict(JSON.parse_string(JSON.stringify(t702_old.to_dict())))
	var k_off: Dictionary = loaded_off.crafting.get("known", {})
	var forge_off := await _crafting_cat_ids(loaded_off, 1)
	var jewelry_off := await _crafting_cat_ids(loaded_off, 3)
	check("rollback_off_t702_old_save_visible_463_464",
		bool(k_off.get("463", false)) and bool(k_off.get("464", false))
		and not bool(k_off.get("466", false)) and not bool(k_off.get("467", false))
		and not loaded_off.flags.has(XXiyouForgeBooks.MIGRATE_FLAG)
		and forge_off.has(463) and forge_off.has(464) and not forge_off.has(466) and not forge_off.has(467)
		and not jewelry_off.has(463), [k_off, forge_off, jewelry_off])
	loaded_off.gain_gear("weapon", 73, 1)
	loaded_off.gain_item(236, 50)
	loaded_off.gain_item(640, 50)
	var off_w74 := XCrafting.craft(loaded_off, XCrafting.recipe(463), 0.0)
	var off_w75 := XCrafting.craft(loaded_off, XCrafting.recipe(464), 0.0)
	check("rollback_off_t702_old_save_craft_w74_w75",
		int(off_w74.get("id", 0)) == 74 and int(off_w75.get("id", 0)) == 75 and loaded_off.gear_count("weapon", 75) == 1)

	# 关闭 → 重开：读档触发迁移补 466/467 且保留 463/464，两代记录齐全，开启态 463 光明独角兽 + 466/467 麒麟对剑均可用
	XXiyouForgeBooks.ENABLED = true
	XXiyouForgeBooks.clear_cache()
	var loaded_on := XState.from_dict(JSON.parse_string(JSON.stringify(loaded_off.to_dict())))
	var k_on: Dictionary = loaded_on.crafting.get("known", {})
	var forge_on := await _crafting_cat_ids(loaded_on, 1)
	var jewelry_on := await _crafting_cat_ids(loaded_on, 3)
	var ce1298_on := XDB.rec("CommonEvents", XQilinxing.CE_BP_W74)
	var ce1299_on := XDB.rec("CommonEvents", XQilinxing.CE_BP_W75)
	check("rollback_cycle_reopen_keeps_both_gens_and_usable",
		bool(k_on.get("463", false)) and bool(k_on.get("464", false))
		and bool(k_on.get("466", false)) and bool(k_on.get("467", false))
		and int(loaded_on.flags.get(XXiyouForgeBooks.MIGRATE_FLAG, 0)) == XXiyouForgeBooks.MIGRATE_REV
		and forge_on.has(466) and forge_on.has(467) and not forge_on.has(463) and not forge_on.has(464)
		and jewelry_on.has(463)
		and int(XCrafting.recipe(463).get("result", {}).get("id", 0)) == 7997
		and XCrafting.recipe(464).is_empty()
		and int(XCrafting.recipe(466).get("result", {}).get("id", 0)) == 74
		and int(XCrafting.recipe(467).get("result", {}).get("id", 0)) == 75
		and _ce_has_plugin_cmd(ce1298_on, "crafting learn 466") and _ce_has_plugin_cmd(ce1299_on, "crafting learn 467"),
		[k_on, forge_on, jewelry_on])
	loaded_on.gain_gear("armor", 4472, 1)
	loaded_on.gain_item(2530, 200)
	loaded_on.gain_item(2867, 5)
	loaded_on.gain_gear("weapon", 73, 1)
	loaded_on.gain_item(236, 50)
	var on_uni := XCrafting.craft(loaded_on, XCrafting.recipe(463), 0.0)
	var on_w74 := XCrafting.craft(loaded_on, XCrafting.recipe(466), 0.0)
	check("rollback_cycle_reopen_craft_ok", int(on_uni.get("id", 0)) == 7997 and int(on_w74.get("id", 0)) == 74)

	# 重开 → 再关闭：存档 463/464/466/467 一律保留不删，关闭态 463/464 麒麟对剑恢复可见且可造，CE 1298/1299 回到 463/464
	XXiyouForgeBooks.ENABLED = false
	XXiyouForgeBooks.clear_cache()
	var loaded_off2 := XState.from_dict(JSON.parse_string(JSON.stringify(loaded_on.to_dict())))
	var k_off2: Dictionary = loaded_off2.crafting.get("known", {})
	var forge_off2 := await _crafting_cat_ids(loaded_off2, 1)
	var jewelry_off2 := await _crafting_cat_ids(loaded_off2, 3)
	var ce1298_off2 := XDB.rec("CommonEvents", XQilinxing.CE_BP_W74)
	var ce1299_off2 := XDB.rec("CommonEvents", XQilinxing.CE_BP_W75)
	check("rollback_cycle_reclose_keeps_keys_and_463_464_usable",
		bool(k_off2.get("463", false)) and bool(k_off2.get("464", false))
		and bool(k_off2.get("466", false)) and bool(k_off2.get("467", false))
		and forge_off2.has(463) and forge_off2.has(464) and not forge_off2.has(466) and not forge_off2.has(467)
		and not jewelry_off2.has(463)
		and int(XCrafting.recipe(463).get("result", {}).get("id", 0)) == 74
		and int(XCrafting.recipe(464).get("result", {}).get("id", 0)) == 75
		and XCrafting.recipe(466).is_empty() and XCrafting.recipe(467).is_empty()
		and _ce_has_plugin_cmd(ce1298_off2, "crafting learn 463") and _ce_has_plugin_cmd(ce1299_off2, "crafting learn 464"),
		[k_off2, forge_off2, jewelry_off2])
	loaded_off2.gain_gear("weapon", 73, 1)
	loaded_off2.gain_item(236, 50)
	loaded_off2.gain_item(640, 50)
	var off2_w74 := XCrafting.craft(loaded_off2, XCrafting.recipe(463), 0.0)
	var off2_w75 := XCrafting.craft(loaded_off2, XCrafting.recipe(464), 0.0)
	check("rollback_cycle_reclose_craft_ok", int(off2_w74.get("id", 0)) == 74 and int(off2_w75.get("id", 0)) == 75)

	# 再次开启确认两代记录仍完整可用
	XXiyouForgeBooks.ENABLED = true
	XXiyouForgeBooks.clear_cache()
	var forge_on2 := await _crafting_cat_ids(loaded_off2, 1)
	var jewelry_on2 := await _crafting_cat_ids(loaded_off2, 3)
	check("rollback_cycle_on_again_both_usable",
		forge_on2.has(466) and forge_on2.has(467) and jewelry_on2.has(463), [forge_on2, jewelry_on2])

	# XCanglong.original_data() 一并关闭
	XState.current = s
	var snap := [XRift.STAGE2, XRift.STAGE4, XCanglong.REWORK, XCanglong.FIX_10091_DESC,
		XXufeng.REWORK, XRimuru.REWORK, XRimuru.CE5_CLEANUP, XRimuru.STONE_CAP_DELIST, XRimuru.FABAO_127_DELIST,
		XXiyouNerf.ENABLED, XQilinxing.ENABLED, XQilinxing.GAP_BACKFILL,
		XQilinxing.ANCHOR_T711, XSmartAI.FIX_IMPORTED_AI_BALANCE, XZhenqi.APPLY_TO_DAMAGE, XMagicWeapon.SCALE_99_TO_888,
		XImportedBalance.RELEASE_CANGLONG, XImportedBalance.RELEASE_XUFENG, XImportedBalance.RELEASE_RIMURU,
		XStateEffects.FIX_ERUDITION_1450, XStateEffects.FIX_MYSTERY_1446_1448, XDamage.FIX_CONFIRM_NEG_CLAMP]
	XCanglong.original_data()
	check("original_data_turns_off_fb_and_recipes_458",
		not XXiyouForgeBooks.ENABLED and XCrafting.recipes().size() == 458
		and XCrafting.recipe(461).is_empty() and XCrafting.recipe(463).is_empty() and XCrafting.recipe(466).is_empty())
	# 恢复快照
	XRift.STAGE2 = snap[0]; XRift.STAGE4 = snap[1]; XRift.clear_cache()
	XCanglong.REWORK = snap[2]; XCanglong.FIX_10091_DESC = snap[3]; XCanglong.clear_cache()
	XXufeng.REWORK = snap[4]; XXufeng.clear_cache()
	XRimuru.REWORK = snap[5]; XRimuru.CE5_CLEANUP = snap[6]; XRimuru.STONE_CAP_DELIST = snap[7]; XRimuru.FABAO_127_DELIST = snap[8]; XRimuru.clear_cache()
	XXiyouNerf.ENABLED = snap[9]; XXiyouNerf.clear_cache()
	XQilinxing.ENABLED = snap[10]; XQilinxing.GAP_BACKFILL = snap[11]; XQilinxing.ANCHOR_T711 = snap[12]; XQilinxing.clear_cache()
	XSmartAI.FIX_IMPORTED_AI_BALANCE = snap[13]
	XZhenqi.APPLY_TO_DAMAGE = snap[14]; XMagicWeapon.SCALE_99_TO_888 = snap[15]
	XImportedBalance.RELEASE_CANGLONG = snap[16]; XImportedBalance.RELEASE_XUFENG = snap[17]; XImportedBalance.RELEASE_RIMURU = snap[18]
	XStateEffects.FIX_ERUDITION_1450 = snap[19]; XStateEffects.FIX_MYSTERY_1446_1448 = snap[20]; XDamage.FIX_CONFIRM_NEG_CLAMP = snap[21]
	XXiyouForgeBooks.ENABLED = true
	XXiyouForgeBooks.clear_cache()

	# 天启篇零改动
	var tq: XState = Kit.new_game()
	check("tq_new_game_no_flag", not tq.flags.has(XXiyouForgeBooks.MIGRATE_FLAG), tq.flags.keys())
	check("tq_recipes_458_only",
		XCrafting.recipes().size() == 458 and XCrafting.recipe(461).is_empty()
		and XCrafting.recipe(463).is_empty() and XCrafting.recipe(466).is_empty())
	var tq_3058 := XDB.rec("Items", 3058)
	var tq_9037 := XDB.rec("CommonEvents", 9037)
	check("tq_3058_and_9037_untouched",
		str(tq_3058.get("description", "")).contains("上面记载着一些制作的技巧") and bool(tq_3058.get("consumable", false))
		and (tq_9037.get("list", []) as Array).any(func(c): return int(c.get("code", 0)) == 356 and str(c.parameters[0]).contains("crafting learn 458")))
	# 读入带 463/464 的天启篇档也不触发西游迁移
	tq.crafting["known"] = {"463": true, "464": true}
	XEnemyBook.add_defeat(tq, 584)
	var tq_loaded := XState.from_dict(JSON.parse_string(JSON.stringify(tq.to_dict())))
	check("tq_load_no_migration",
		not tq_loaded.flags.has(XXiyouForgeBooks.MIGRATE_FLAG)
		and not bool(tq_loaded.crafting.get("known", {}).get("466", false))
		and not bool(tq_loaded.crafting.get("known", {}).get("467", false)))
	await _frames(1)
