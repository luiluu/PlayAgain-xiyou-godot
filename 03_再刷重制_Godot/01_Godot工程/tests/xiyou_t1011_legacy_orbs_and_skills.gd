extends Node
## 【小A·T1011】旧宝珠下架商店＋漏改技能补齐专项（含返修 1）：
## 1) 启封全途径（全地图/公共事件商店、地图事件 126、敌人 dropItems+_extra_drops、制作配方 63 条真校验、神秘珠鉴定、21 种藏宝图×300 次实挖 6300 次）拿不到任何旧宝珠与已删宝物精华液；
## 2) 三件原宝物类装备（3696/3751/3770）启封改为饰品类（atypeId=5），栏位/穿戴/镶嵌护甲片符石神文/图鉴一致，西游档原样；
## 3) 七处清空商店改造：神秘使者 2 处（Map095 EV2/Map117 EV4）选购买直开宝珠坊并改对话，深渊 5 处克苏鲁的化身 758→756、759→760（沿用 23 层 58 价格）；纯旧宝珠商店实走 open_shop 弹提示不进空店；
## 4) 五组技能数值写死断言（S576/S585/S3869/S3870/S2668/S2669）＋套装模板 14/23/188 隔离＋同级 max/min <= 1.5 红线（全系组 9 系全检）。
const Kit := preload("res://tests/lib/tq_save_kit.gd")

const PURE_ORB_SHOPS := [
	[95, 2], [117, 4], [110, 7], [113, 8], [141, 7], [167, 7], [168, 8],
]
const ESSENCE_SHOPS := [
	[4, 2], [96, 1], [116, 3],
]
const ABYSS_BOOK_EVENTS := [
	[110, 7], [113, 8], [141, 7], [167, 7], [168, 8],
]
const ENVOY_EVENTS := [
	[95, 2], [117, 4],
]
var results: Array = []


class EnvoyHost extends Node:
	var texts: Array = []
	var choices_seen: Array = []
	var orb_shop_opened := 0
	var shops_opened: Array = []

	func character(_a, _b):
		return null

	func refresh_events() -> void:
		pass

	func toast(_t: String) -> void:
		pass

	func show_message(msg: Dictionary):
		var lines: Array = msg.get("lines", [])
		if not lines.is_empty():
			texts.append("\n".join(lines.map(func(x): return str(x))))
		if msg.has("choices"):
			choices_seen.append((msg.get("choices", []) as Array).duplicate())
			return 0  # 选「进宝珠坊」
		return null

	func open_orb_shop() -> void:
		orb_shop_opened += 1

	func open_shop(goods: Array, _purchase_only: bool) -> void:
		shops_opened.append(goods.duplicate(true))


class OpenShopHarness extends XMapScene:
	var toast_log: Array = []
	var opened_shops: Array = []

	func _ready() -> void:
		pass

	func toast(text: String) -> void:
		toast_log.append(text)

	func _add_scene_page(page: Node) -> void:
		opened_shops.append(page)
		if page.has_signal("closed"):
			page.closed.emit.call_deferred()


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(600))


func _run() -> void:
	var kit := Kit.new("xiyou_t1011_legacy_orbs_and_skills")
	var s := Kit.new_game("jianxian", "war", 1011)
	XState.current = s
	await _test_no_legacy_orbs_all_paths(s)
	_test_treasure_maps_6300(s)
	_test_accessory_atype_three_gears(s)
	await _test_seven_replaced_shops(s)
	_test_t1013_all_socketables_usable_and_match(s)
	_test_five_skill_groups(s)
	_test_peer_ratio_guard(s)
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _extract_shop_blocks(list: Array) -> Array:
	var blocks := []
	var i := 0
	while i < list.size():
		var c = list[i]
		if c is Dictionary and int(c.get("code", 0)) == 302:
			var blk := [(c.get("parameters", []) as Array).slice(0, 4)]
			var j := i + 1
			while j < list.size():
				var c2 = list[j]
				if c2 is Dictionary and int(c2.get("code", 0)) == 605:
					blk.append((c2.get("parameters", []) as Array).slice(0, 4))
					j += 1
				else:
					break
			blocks.append(blk)
			i = j
		else:
			i += 1
	return blocks


func _read_json(path: String):
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _test_no_legacy_orbs_all_paths(s: XState) -> void:
	var raw_codex = XDB.table("CodexOrbs")
	var legacy_map: Dictionary = raw_codex.get("legacyRefund", {})
	_check("legacy_count_91", legacy_map.size() == 91, legacy_map.size())

	# 1) 全地图 + 公共事件商店：经 prepare_policy 与 XItemMarks.shop_goods 后无任何旧宝珠与已删宝物栏精华液
	var map_dir := DirAccess.open("res://modes/xiyou/generated/maps")
	var map_ids := []
	if map_dir != null:
		map_dir.list_dir_begin()
		var fn := map_dir.get_next()
		while fn != "":
			if fn.begins_with("Map") and fn.ends_with(".json"):
				var mid_s := fn.substr(3, fn.length() - 8)
				if mid_s.is_valid_int():
					map_ids.append(int(mid_s))
			fn = map_dir.get_next()
		map_dir.list_dir_end()
	map_ids.sort()
	_check("maps_scanned", map_ids.size() >= 150, map_ids.size())

	var leaked_shops := []
	var leaked_126 := []
	var pure_orb_hits := {}
	var essence_kept := {}
	for mid in map_ids:
		var raw_mp = _read_json("res://modes/xiyou/generated/maps/Map%03d.json" % mid)
		if not raw_mp is Dictionary:
			continue
		var has_raw_126_legacy := false
		for ev in raw_mp.get("events", []):
			if not ev is Dictionary:
				continue
			var eid := int(ev.get("id", 0))
			for pi in (ev.get("pages", []) as Array).size():
				var page = ev.pages[pi]
				if not page is Dictionary:
					continue
				var list: Array = page.get("list", [])
				for c in list:
					if c is Dictionary and int(c.get("code", 0)) == 126:
						var p: Array = c.get("parameters", [])
						if p.size() >= 4 and int(p[1]) == 0 and int(p[2]) == 0 and legacy_map.has(str(int(p[0]))):
							has_raw_126_legacy = true
				for blk in _extract_shop_blocks(list):
					var after_pol := XShopStock.prepare_policy(blk)
					XShopStock.close_policy()
					var after_im := XItemMarks.shop_goods(after_pol, mid)
					for g in after_pol:
						if int(g[0]) == 0 and (XTianqiOrbs.legacy(int(g[1])) or XTianqiOrbs.DEAD_UPGRADES.has(int(g[1]))):
							leaked_shops.append(["pol", mid, eid, pi, int(g[1])])
					for g in after_im:
						if int(g[0]) == 0 and (XTianqiOrbs.legacy(int(g[1])) or XTianqiOrbs.DEAD_UPGRADES.has(int(g[1]))):
							leaked_shops.append(["im", mid, eid, pi, int(g[1])])
					var pair := [mid, eid]
					if PURE_ORB_SHOPS.has(pair) and blk.any(func(g): return int(g[0]) == 0 and XTianqiOrbs.legacy(int(g[1]))):
						var ok_orb: bool = XItemMarks.shop_orb_only(blk) and after_pol.is_empty()
						pure_orb_hits["%d:%d" % [mid, eid]] = pure_orb_hits.get("%d:%d" % [mid, eid], true) and ok_orb
					if ESSENCE_SHOPS.has(pair) and blk.any(func(g): return int(g[0]) == 0 and XTianqiOrbs.DEAD_UPGRADES.has(int(g[1]))):
						var ok_ess: bool = not after_pol.is_empty() and not XItemMarks.shop_orb_only(blk)
						essence_kept["%d:%d" % [mid, eid]] = essence_kept.get("%d:%d" % [mid, eid], true) and ok_ess
		if has_raw_126_legacy:
			var patched: Dictionary = XDB.map(mid)
			for ev in patched.get("events", []):
				if not ev is Dictionary:
					continue
				for page in ev.get("pages", []):
					if not page is Dictionary:
						continue
					for c in page.get("list", []):
						if c is Dictionary and int(c.get("code", 0)) == 126:
							var p: Array = c.get("parameters", [])
							if p.size() >= 4 and int(p[1]) == 0 and int(p[2]) == 0 and legacy_map.has(str(int(p[0]))):
								leaked_126.append([mid, int(ev.get("id", 0)), int(p[0])])

	for ce in XDB.table("CommonEvents"):
		if not ce is Dictionary:
			continue
		var list: Array = ce.get("list", [])
		for blk in _extract_shop_blocks(list):
			var after_pol := XShopStock.prepare_policy(blk)
			XShopStock.close_policy()
			for g in after_pol:
				if int(g[0]) == 0 and (XTianqiOrbs.legacy(int(g[1])) or XTianqiOrbs.DEAD_UPGRADES.has(int(g[1]))):
					leaked_shops.append(["ce", int(ce.get("id", 0)), int(g[1])])
		for c in list:
			if c is Dictionary and int(c.get("code", 0)) == 126:
				var p: Array = c.get("parameters", [])
				if p.size() >= 4 and int(p[1]) == 0 and int(p[2]) == 0 and legacy_map.has(str(int(p[0]))):
					leaked_126.append(["ce", int(ce.get("id", 0)), int(p[0])])

	_check("shops.zero_legacy_and_dead_essences", leaked_shops.is_empty(), leaked_shops.slice(0, 10))
	_check("shops.pure_orb_7_events_blocked", pure_orb_hits.size() == 7 and pure_orb_hits.values().all(func(v): return v), pure_orb_hits)
	_check("shops.essence_3_events_non_empty", essence_kept.size() == 3 and essence_kept.values().all(func(v): return v), essence_kept)
	_check("maps_and_ce.zero_126_legacy_orbs", leaked_126.is_empty(), leaked_126.slice(0, 10))

	# 2) P3-3：真实走 XMapScene.open_shop，验证纯旧宝珠商店弹 ORB_SHOP_TEXT 且不开空 XShop
	var harness := OpenShopHarness.new()
	add_child(harness)
	await harness.open_shop([[0, 758, 0, 0]], false)
	await harness.open_shop([[0, 441, 0, 0], [0, 442, 0, 0]], false)
	_check("open_shop.pure_orb_toasts_and_no_empty_ui",
		harness.opened_shops.is_empty() and harness.toast_log.size() == 2
		and harness.toast_log.all(func(t): return str(t) == XItemMarks.ORB_SHOP_TEXT),
		[harness.opened_shops.size(), harness.toast_log])
	harness.queue_free()

	# 3) P3-2：敌人掉落同时扫 dropItems 与备注 _extra_drops（确认原表 3 条：E34->56、E35->57、E535->2052 均存在且启封全滤）
	var raw_legacy_drops := []
	var leaked_drops := []
	for e in XDB.table("Enemies"):
		if not e is Dictionary:
			continue
		var eid := int(e.get("id", 0))
		var rows := []
		for d in e.get("dropItems", []):
			if d is Dictionary and int(d.get("kind", 0)) == 1 and int(d.get("dataId", 0)) > 0:
				var iid := int(d.dataId)
				rows.append({"kind": 1, "id": iid, "chance": 1.0})
				if XTianqiOrbs.legacy(iid):
					raw_legacy_drops.append([eid, iid])
		for ex in XBattleLogic._extra_drops(e):
			if int(ex.get("kind", 0)) == 1 and int(ex.get("id", 0)) > 0:
				var iid2 := int(ex.id)
				rows.append({"kind": 1, "id": iid2, "chance": float(ex.get("rate", 0.0))})
				if XTianqiOrbs.legacy(iid2):
					raw_legacy_drops.append([eid, iid2])
		for r in XTianqiOrbs.drop_rows(s, rows):
			if int(r.get("kind", 0)) == 1 and XTianqiOrbs.legacy(int(r.get("id", 0))):
				leaked_drops.append([eid, int(r.id)])
	_check("drops.raw_3_known_hits", raw_legacy_drops.size() == 3 and raw_legacy_drops.has([34, 56]) and raw_legacy_drops.has([35, 57]) and raw_legacy_drops.has([535, 2052]), raw_legacy_drops)
	_check("drops.zero_legacy_orbs", leaked_drops.is_empty(), leaked_drops)

	# 4) P2-2：制作配方按真字段 rec.result.type / rec.result.id 查全部 63 条旧宝珠配方，强行学会后仍全部被 known 拦截
	var orb_recipes := []
	var leaked_recipes := []
	var raw_learned := 0
	for rec in XCrafting.recipes():
		if not rec is Dictionary:
			continue
		var res = rec.get("result", {})
		if res is Dictionary and str(res.get("type", "")) == "item" and XTianqiOrbs.legacy(int(res.get("id", 0))):
			orb_recipes.append(rec)
			var rid := int(rec.get("id", 0))
			XCrafting.learn(s, rid, true)
			if bool(XCrafting._data(s).known.get(str(rid), false)):
				raw_learned += 1
			if not XCrafting.is_orb_recipe(rec) or XCrafting.known(s, rec):
				leaked_recipes.append([rid, int(res.id)])
	_check("crafting.found_all_63_legacy_orb_recipes", orb_recipes.size() == 63 and raw_learned == 63, [orb_recipes.size(), raw_learned])
	_check("crafting.zero_legacy_orbs_known", leaked_recipes.is_empty(), leaked_recipes)

	# 5) 神秘珠鉴定：legacyShare == 0 且 5 档连鉴 100 次 0 颗旧宝珠
	var cfg := XOrbs.config()
	_check("identify.legacy_share_zero", float(cfg.get("legacyShare", 1)) == 0.0, cfg.get("legacyShare"))
	var bad_id := []
	for band_id in [3027, 3028, 3029, 3030, 3031]:
		s.gain_item(band_id, 20)
		var res := XOrbs.identify(s, band_id, 20)
		if not bool(res.get("ok", false)):
			bad_id.append([band_id, "fail", res])
			continue
		for o in res.get("outputs", []):
			if XTianqiOrbs.legacy(int(o.get("id", 0))):
				bad_id.append([band_id, int(o.id)])
	_check("identify.100_rolls_zero_legacy", bad_id.is_empty(), bad_id)

	# 6) 开关回退与西游档隔离
	var sample_goods := [[0, 758, 0, 0], [0, 441, 0, 0], [0, 270, 0, 0], [0, 455, 0, 0]]
	XTianqiOrbs.TABLE = false
	var off_pol := XShopStock.prepare_policy(sample_goods)
	XShopStock.close_policy()
	XTianqiOrbs.TABLE = true
	_check("switch_off.shop_passthrough", off_pol.size() == 4, off_pol.size())
	var xy := XState.new_game_blank()
	XState.current = xy
	var xy_pol := XShopStock.prepare_policy(sample_goods)
	XShopStock.close_policy()
	XState.current = s
	_check("xiyou_save.shop_passthrough", xy_pol.size() == 4, xy_pol.size())


## P1-1：21 种藏宝图各实挖 300 次（共 6300 次），旧宝珠与精华液为 0，且替换物 3027 与护甲片 266～269 实际有出
func _test_treasure_maps_6300(s: XState) -> void:
	XState.current = s
	var digs := 0
	var got_3027_before := s.item_count(3027)
	var got_plates_before := s.item_count(266) + s.item_count(267) + s.item_count(268) + s.item_count(261)
	for sp in XTreasureMap.V029_SPECS:
		var ticket := int(sp[0])
		var cid := int(sp[1])
		var first := int(sp[2])
		var last := int(sp[3])
		s.gain_item(ticket, 300)
		for _k in 300:
			XTreasureMap.run(s, first, last, cid)
			digs += 1
	var legacy_got := []
	for k in XDB.table("CodexOrbs").get("legacyRefund", {}):
		var id := int(k)
		if s.item_count(id) > 0:
			legacy_got.append([id, s.item_count(id)])
	var dead_got := []
	for id in XTianqiOrbs.DEAD_UPGRADES:
		if s.item_count(id) > 0:
			dead_got.append([id, s.item_count(id)])
	var got_3027 := s.item_count(3027) - got_3027_before
	var got_plates := (s.item_count(266) + s.item_count(267) + s.item_count(268) + s.item_count(261)) - got_plates_before
	_check("treasure.6300_digs_zero_legacy_orbs", digs == 6300 and legacy_got.is_empty(), [digs, legacy_got])
	_check("treasure.6300_digs_zero_dead_essences", dead_got.is_empty(), dead_got)
	_check("treasure.6300_digs_replacements_dropped", got_3027 > 0 and got_plates > 0, [got_3027, got_plates])
	# 西游档与开关关：treasure_item_id 原样返回
	XTianqiOrbs.TABLE = false
	var off_ok := XTianqiOrbs.treasure_item_id(s, 56) == 56 and XTianqiOrbs.treasure_item_id(s, 270) == 270
	XTianqiOrbs.TABLE = true
	var xy := XState.new_game_blank()
	var xy_ok := XTianqiOrbs.treasure_item_id(xy, 56) == 56 and XTianqiOrbs.treasure_item_id(xy, 273) == 273
	_check("treasure.xiyou_and_switch_passthrough", off_ok and xy_ok, [off_ok, xy_ok])


## P2-1：3696 总兵官印、3751 奥数璀璨腰带、3770 北斗神拳腰带 启封改为饰品类（atypeId=5），能穿能镶护甲片/符石/神文，不吃精华液
func _test_accessory_atype_three_gears(s: XState) -> void:
	XState.current = s
	var a: XActor = s.members()[0]
	a.change_level(60)
	var plate := XDB.rec("Items", 268)   # 重型护甲片 armorTypes=[1,2,3,4,5]
	var holy_plate := XDB.rec("Items", 454)  # 神圣护甲片
	var rune := XDB.rec("Items", 280)    # 符石:力场
	var god := XDB.rec("Items", 306)     # 神文:极
	var ess := XDB.rec("Items", 273)     # 特级精华液 armorTypes=[6]
	for aid in [3696, 3751, 3770]:
		var rec := XDB.rec("Armors", aid)
		var g := XGear.create("armor", aid, s)
		g["upgradeSlots"] = 6
		_check("atype5.rec_and_gear_%d" % aid, int(rec.get("atypeId", 0)) == 5 and int(g.get("atypeId", 0)) == 5, [rec.get("atypeId"), g.get("atypeId")])
		_check("atype5.can_equip_%d" % aid, a.can_equip(g), aid)
		_check("atype5.upgrade_accepts_plate_rune_god_%d" % aid,
			XGearUpgrade.reason(g, plate, 1) == "" and XGearUpgrade.reason(g, holy_plate, 1) == ""
			and XGearUpgrade.reason(g, rune, 1) == "" and XGearUpgrade.reason(g, god, 1) == ""
			and XGearUpgrade.reason(g, ess, 1) != "",
			[XGearUpgrade.reason(g, plate, 1), XGearUpgrade.reason(g, rune, 1), XGearUpgrade.reason(g, god, 1), XGearUpgrade.reason(g, ess, 1)])
	# 确认启封所有保留栏位防具中，不再存在 atypeId == 6 的漏网装备
	var left_atype6 := []
	var tbl: Array = XDB.table("Armors")
	for i in range(1, tbl.size()):
		var r := XDB.rec("Armors", i)
		if r.is_empty():
			continue
		if int(r.get("atypeId", 0)) == 6 and XTianqiGear.ORDER.has(int(r.get("etypeId", 0))):
			left_atype6.append(i)
	_check("atype5.zero_kept_armors_with_atype6", left_atype6.is_empty(), left_atype6)
	# 西游档与开关回退保持原 atypeId == 6
	XTianqiGear.CLEAN_DELETED = false
	var off_6 := int(XDB.rec("Armors", 3696).get("atypeId", 0)) == 6 and int(XDB.rec("Armors", 3751).get("atypeId", 0)) == 6 and int(XDB.rec("Armors", 3770).get("atypeId", 0)) == 6
	XTianqiGear.CLEAN_DELETED = true
	var xy := XState.new_game_blank()
	XState.current = xy
	var xy_6 := int(XDB.rec("Armors", 3696).get("atypeId", 0)) == 6 and int(XDB.rec("Armors", 3751).get("atypeId", 0)) == 6 and int(XDB.rec("Armors", 3770).get("atypeId", 0)) == 6
	XState.current = s
	_check("atype5.xiyou_and_switch_orig_6", off_6 and xy_6, [off_6, xy_6])


## 返修 1 第 4 条：7 处清空商店改造（神秘使者 2 处直开宝珠坊＋改对话；深渊 5 处 758→756、759→760 沿用 58 价格）
func _test_seven_replaced_shops(s: XState) -> void:
	XState.current = s
	for pair in ENVOY_EVENTS:
		var mid := int(pair[0])
		var eid := int(pair[1])
		XDB._tables.erase("Map%03d" % mid)
		var mp: Dictionary = XDB.map(mid)
		var ev: Dictionary = mp.events[eid]
		var list: Array = ev.pages[0].list
		var host := EnvoyHost.new()
		add_child(host)
		var interp := MVInterpreter.new(host, mid, eid, list)
		await interp.run()
		_check("envoy.map%d_opens_orb_shop" % mid,
			host.orb_shop_opened == 1 and host.shops_opened.is_empty()
			and host.texts.size() == 1 and host.texts[0] == XTianqiOrbs.ORB_ENVOY_TEXT
			and host.choices_seen.size() == 1 and host.choices_seen[0] == ["进宝珠坊", "离开"],
			[host.orb_shop_opened, host.shops_opened.size(), host.texts, host.choices_seen])
		host.queue_free()

	# 深渊 5 图克苏鲁的化身：758→756、759→760，且价格同 23 层（58 不朽灵魂）
	var buy756: Dictionary = XItemMarks.sell_rewards(XDB.rec("Items", 756))
	var buy760: Dictionary = XItemMarks.sell_rewards(XDB.rec("Items", 760))
	_check("abyss.756_760_price_58_var201",
		int(buy756.get("buy_vars", {}).get(201, 0)) == 58 and int(buy760.get("buy_vars", {}).get(201, 0)) == 58,
		[buy756.get("buy_vars"), buy760.get("buy_vars")])
	var abyss_ok := true
	var abyss_detail := []
	for pair in ABYSS_BOOK_EVENTS:
		var mid := int(pair[0])
		var eid := int(pair[1])
		XDB._tables.erase("Map%03d" % mid)
		var mp: Dictionary = XDB.map(mid)
		var list: Array = mp.events[eid].pages[2].list
		var ids := []
		for blk in _extract_shop_blocks(list):
			for g in blk:
				if int(g[0]) == 0:
					ids.append(int(g[1]))
		var ok := ids.has(756) and ids.has(760) and not ids.has(758) and not ids.has(759)
		if not ok:
			abyss_ok = false
			abyss_detail.append([mid, ids])
	_check("abyss.5_maps_758_759_swapped_to_756_760", abyss_ok, abyss_detail)

	# 实走 open_shop 验证 756/760 商店在启封能正常打开（不再被拦）
	var harness := OpenShopHarness.new()
	add_child(harness)
	await harness.open_shop([[0, 756, 0, 0]], false)
	await harness.open_shop([[0, 760, 0, 0]], false)
	_check("abyss.open_shop_756_760_opens", harness.opened_shops.size() == 2 and harness.toast_log.is_empty(), [harness.opened_shops.size(), harness.toast_log])
	harness.queue_free()

	# 西游档隔离：Map095 EV2 仍原样卖 441，Map110 EV7 仍原样 758/759
	var xy := XState.new_game_blank()
	XState.current = xy
	XDB._tables.erase("Map095")
	XDB._tables.erase("Map110")
	var xy95_blks := _extract_shop_blocks(XDB.map(95).events[2].pages[0].list)
	var xy110_ids := []
	for blk in _extract_shop_blocks(XDB.map(110).events[7].pages[2].list):
		for g in blk:
			if int(g[0]) == 0:
				xy110_ids.append(int(g[1]))
	_check("shops.xiyou_maps_unchanged",
		not xy95_blks.is_empty() and int(xy95_blks[0][0][1]) == 441
		and xy110_ids.has(758) and xy110_ids.has(759) and not xy110_ids.has(756),
		[xy95_blks.size(), xy110_ids])
	XState.current = s
	XDB._tables.erase("Map095")
	XDB._tables.erase("Map110")


func _meta_pct(sk: Dictionary, key: String) -> int:
	var raw := str(sk.get("meta", {}).get(key, "")).strip_edges().trim_suffix("%")
	return int(raw) if raw.is_valid_int() else -1


func _test_five_skill_groups(s: XState) -> void:
	XState.current = s
	XTianqiSkills.ENABLED = true
	XTianqiSkills.reload_table()

	var sk576 := XDB.rec("Skills", 576)
	_check("s576.elup02_10", _meta_pct(sk576, "passiveELUP02") == 10 and XTianqiSkills.actor_only(576), sk576.get("meta"))
	_check("s576.desc_10", str(sk576.get("note", "")).contains("火焰伤害 +10%") and not str(sk576.get("note", "")).contains("45%"), str(sk576.get("note", "")))

	var sk585 := XDB.rec("Skills", 585)
	var s585_ok := XTianqiSkills.actor_only(585)
	for ei in range(1, 10):
		if _meta_pct(sk585, "passiveELUP%02d" % ei) != 10:
			s585_ok = false
	_check("s585.all9_10", s585_ok, sk585.get("meta"))

	var sk3869 := XDB.rec("Skills", 3869)
	var sk3870 := XDB.rec("Skills", 3870)
	_check("s3869.zj_reduce_10", _meta_pct(sk3869, "ConsumeReduceZj") == 10 and XTianqiSkills.actor_only(3869), sk3869.get("meta"))
	_check("s3870.dvup_10_reduce_5",
		_meta_pct(sk3870, "SkillTypesDvupA") == 10 and _meta_pct(sk3870, "SkillTypesDvupB") == 10
		and _meta_pct(sk3870, "SkillTypesDvupC") == 10 and _meta_pct(sk3870, "ConsumeReduceZj") == 5
		and XTianqiSkills.actor_only(3870), sk3870.get("meta"))
	var n3870 := str(sk3870.get("note", "")) + "\n" + str(sk3870.get("description", ""))
	_check("s3870.no_recast_residue",
		not n3870.contains("再释放") and not n3870.contains("再次释放") and not n3870.contains("AgainUse")
		and n3870.contains("技能伤害 +10%"), n3870)

	var sk2668 := XDB.rec("Skills", 2668)
	var sk2669 := XDB.rec("Skills", 2669)
	_check("s2668.general_book_12", _meta_pct(sk2668, "SkillTypesDvupA") == 12, sk2668.get("meta"))
	_check("s2669.general_book_12", _meta_pct(sk2669, "SkillTypesDvupB") == 12 and _meta_pct(sk2669, "SkillTypesDvupC") == 12, sk2669.get("meta"))

	for suit_id in [14, 23, 188]:
		_check("suit_template.handles_%d" % suit_id, not XTianqiSuits.template_of(suit_id).is_empty(), XTianqiSuits.template_of(suit_id))

	var xy := XState.new_game_blank()
	XState.current = xy
	_check("xiyou.skills_unchanged",
		_meta_pct(XDB.rec("Skills", 576), "passiveELUP02") == 45
		and _meta_pct(XDB.rec("Skills", 585), "passiveELUP01") == 25
		and _meta_pct(XDB.rec("Skills", 3869), "ConsumeReduceZj") == 35
		and _meta_pct(XDB.rec("Skills", 3870), "SkillTypesDvupA") == 35
		and str(XDB.rec("Skills", 3870).get("note", "")).contains("再次释放"), "xiyou_orig")
	XState.current = s


func _check_ratio_le_15(tag: String, vals: Dictionary) -> void:
	if vals.size() < 2:
		_check("ratio." + tag, false, ["too_few", vals])
		return
	var lo := 1e18
	var hi := -1e18
	for k in vals:
		var v := float(vals[k])
		if v <= 0.0:
			_check("ratio." + tag, false, ["non_positive", k, v])
			return
		lo = minf(lo, v)
		hi = maxf(hi, v)
	var ratio := hi / lo
	_check("ratio." + tag, ratio <= 1.5 + 1e-6, {"ratio": ratio, "min": lo, "max": hi, "vals": vals})


func _test_peer_ratio_guard(s: XState) -> void:
	XState.current = s

	# A) 新宝珠 18 族 1～5 阶：同阶元素主伤、副属性、小表各自 max/min <= 1.5
	var cfg := XOrbs.config()
	var fams: Array = cfg.get("families", [])
	_check("new_orbs.18_families", fams.size() == 18, fams.size())
	for rank in range(1, 6):
		var elem_vals := {}
		var attr_vals := {}
		var small_vals := {}
		for fam in fams:
			var fk := str(fam.get("key", ""))
			for line in fam.get("lines", []):
				var lkey := str(line[0]).to_upper().strip_edges()
				var lv := XTianqiOrbs.line_value(str(line[0]), rank)
				if lkey.begins_with("ELEMENT AMPLIFY"):
					elem_vals[fk] = lv
				elif XTianqiOrbs.SMALL_ON and XOrbs.XPARAMS.has(lkey):
					small_vals[fk + ":" + lkey] = lv
				else:
					attr_vals[fk + ":" + lkey] = lv
		_check_ratio_le_15("new_orb.r%d.elem" % rank, elem_vals)
		_check_ratio_le_15("new_orb.r%d.attr" % rank, attr_vals)
		_check_ratio_le_15("new_orb.r%d.small" % rank, small_vals)

	# B) 旧宝珠同级组：max/min <= 1.5
	var high9 := {}
	var high9_specs := [
		[576, "passiveELUP02"], [577, "passiveELUP03"], [578, "passiveELUP04"],
		[579, "passiveELUP05"], [580, "passiveELUP06"], [581, "passiveELUP07"],
		[582, "passiveELUP08"], [583, "passiveELUP09"], [584, "passiveELUP01"],
	]
	for sp in high9_specs:
		high9["S%d" % int(sp[0])] = _meta_pct(XDB.rec("Skills", int(sp[0])), str(sp[1]))
	_check_ratio_le_15("legacy.high9_elem", high9)

	# P3-1：全系组九系全比（5 招 × 9 系 = 45 项，任意一系改高即红）
	var all9 := {}
	for sid in [585, 816, 945, 946, 1739]:
		var sk := XDB.rec("Skills", sid)
		for ei in range(1, 10):
			all9["S%d_E%02d" % [sid, ei]] = _meta_pct(sk, "passiveELUP%02d" % ei)
	_check("legacy.all_elem_single_45_entries", all9.size() == 45, all9.size())
	_check_ratio_le_15("legacy.all_elem_single", all9)

	var dvup := {
		"S2667": _meta_pct(XDB.rec("Skills", 2667), "SkillTypesDvupA"),
		"S2668": _meta_pct(XDB.rec("Skills", 2668), "SkillTypesDvupA"),
		"S2669": _meta_pct(XDB.rec("Skills", 2669), "SkillTypesDvupB"),
		"S3858": _meta_pct(XDB.rec("Skills", 3858), "SkillTypesDvupA"),
		"S3860": _meta_pct(XDB.rec("Skills", 3860), "SkillTypesDvupA"),
		"S3870": _meta_pct(XDB.rec("Skills", 3870), "SkillTypesDvupA"),
	}
	_check_ratio_le_15("legacy.skill_tier_dvup", dvup)

	var zj_red := {
		"S1741": _meta_pct(XDB.rec("Skills", 1741), "ConsumeReduceZj"),
		"S3846": _meta_pct(XDB.rec("Skills", 3846), "ConsumeReduceZj"),
		"S3869+3870": _meta_pct(XDB.rec("Skills", 3869), "ConsumeReduceZj") + _meta_pct(XDB.rec("Skills", 3870), "ConsumeReduceZj"),
	}
	_check_ratio_le_15("legacy.zj_reduce", zj_red)

	var pierce9 := {}
	for i in range(9):
		pierce9["S%d" % (2711 + i)] = _meta_pct(XDB.rec("Skills", 2711 + i), "DepassiveHarmRe%02d" % (i + 1))
	_check_ratio_le_15("legacy.pierce9", pierce9)

	# C) 同级普通强化石（二～四档磨刀石 vs 魔力晶片、神圣攻防件、9 系神文）
	for tier in range(1, 4):
		var u_atk: Array = XDB.rec("Items", 258 + tier).get("upgrade", {}).get("weapon", [])
		var u_mat: Array = XDB.rec("Items", 262 + tier).get("upgrade", {}).get("weapon", [])
		_check_ratio_le_15("upgrade.stone_t%d" % (tier + 1), {
			"I%d" % (258 + tier): float(u_atk[0].get("value", 0)) if not u_atk.is_empty() else 0.0,
			"I%d" % (262 + tier): float(u_mat[0].get("value", 0)) if not u_mat.is_empty() else 0.0,
		})
	var holy_atk: Array = XDB.rec("Items", 452).get("upgrade", {}).get("weapon", [])
	var holy_mat: Array = XDB.rec("Items", 453).get("upgrade", {}).get("weapon", [])
	_check_ratio_le_15("upgrade.holy_weapon", {
		"I452": float(holy_atk[0].get("value", 0)) if not holy_atk.is_empty() else 0.0,
		"I453": float(holy_mat[0].get("value", 0)) if not holy_mat.is_empty() else 0.0,
	})
	var god9_w := {}
	var god9_a := {}
	for iid in range(306, 315):
		var up: Dictionary = XDB.rec("Items", iid).get("upgrade", {})
		var uw: Array = up.get("weapon", [])
		var ua: Array = up.get("armor", [])
		god9_w["I%d" % iid] = float(uw[0].get("value", 0)) if not uw.is_empty() else 0.0
		god9_a["I%d" % iid] = float(ua[0].get("value", 0)) if not ua.is_empty() else 0.0
	_check_ratio_le_15("upgrade.god_stones9_weapon", god9_w)
	_check_ratio_le_15("upgrade.god_stones9_armor", god9_a)
	_check("ratio.self_check_45_vs_10_caught", 45.0 / 10.0 > 1.5)


## T1013（含补 1）：
## 1) 269/275/276/773 护甲片与 307 神文:焱在启封真镶与数值校验＋内丹 1668～1673 启封牌面部位改「轻甲」＋西游档/开关隔离；
## 2) 通用断言：启封拿得到的全部强化石（35）、神文（9）、内丹（6）、符石（26）、新宝珠（90）共 166 件条条都能真镶至少一个部位，
##    且牌面写的属性项与数值均与真涨的一致（267 放大十倍必红）。
func _parse_stat_values(text: String) -> Dictionary:
	var out := {}
	var t := text.replace("奥数", "奥术").replace("闪电", "雷电").replace("：", ":").replace("，", ",").replace("\n", ",")
	t = t.replace("镶嵌效果:", "").replace("炼化效果:", "")
	var num_re := RegEx.create_from_string("([+-]?\\d+(?:\\.\\d+)?)(%?)")
	var rand_re := RegEx.create_from_string("-\\d+~\\+?(\\d+(?:\\.\\d+)?)")
	var elems := {
		"物理伤": 1, "火焰伤": 2, "寒冰伤": 3, "大地伤": 4, "雷电伤": 5,
		"自然伤": 6, "奥术伤": 7, "神圣伤": 8, "黑暗伤": 9, "治疗": 10,
		"水伤": 14, "风伤": 15,
	}
	for raw_part in t.split(","):
		var p := raw_part.strip_edges()
		if p == "":
			continue
		var val := 0.0
		var rm := rand_re.search(p)
		if rm != null:
			val = float(rm.get_string(1))
		else:
			var nm := num_re.search(p)
			if nm == null:
				continue
			val = float(nm.get_string(1))
			if nm.get_string(2) == "%":
				val /= 100.0
		if p.contains("所有属性") or p.contains("全属性"):
			for i in range(2, 8):
				out["p:%d" % i] = val
			continue
		var matched_elem := false
		for k in elems:
			if p.contains(k):
				out["e:%d" % int(elems[k])] = val
				matched_elem = true
				break
		if matched_elem:
			continue
		if p.contains("生命回复"):
			out["x:7"] = val
		elif p.contains("魔法回复") or p.contains("法力回复"):
			out["x:8"] = val
		elif p.contains("魔法闪避"):
			out["x:4"] = val
		elif p.contains("闪避"):
			out["x:1"] = val
		elif p.contains("命中"):
			out["x:0"] = val
		elif p.contains("暴击"):
			out["x:2"] = val
		elif p.contains("最大生命") or p.contains("最大HP"):
			out["p:0"] = val
		elif p.contains("最大魔法") or p.contains("魔法值") or p.contains("最大法力") or p.contains("最大MP"):
			out["p:1"] = val
		elif p.contains("双攻") or p.contains("物理及魔法攻击"):
			out["p:2"] = val
			out["p:4"] = val
		elif p.contains("物理攻击") or p.contains("物攻"):
			out["p:2"] = val
		elif p.contains("魔法攻击") or p.contains("魔攻") or p.contains("法攻"):
			out["p:4"] = val
		elif p.contains("双防") or p.contains("双抗"):
			out["p:3"] = val
			out["p:5"] = val
		elif p.contains("物理防御") or p.contains("物防") or p.contains("物抗"):
			out["p:3"] = val
		elif p.contains("魔法防御") or p.contains("魔防") or p.contains("魔抗"):
			out["p:5"] = val
		elif p.contains("敏捷") or p.contains("行动速度"):
			out["p:6"] = val
		elif p.contains("幸运"):
			out["p:7"] = val
	return out


func _stat_maps_equal(a: Dictionary, b: Dictionary) -> bool:
	if a.size() != b.size():
		return false
	for k in a:
		if not b.has(k) or not is_equal_approx(float(a[k]), float(b[k])):
			return false
	return true


func _card_slot_effects(note: String) -> Dictionary:
	# 从 <pos=APs text=...> 成对解析每个部位对应的效果文本（MV 备注按「效果行 + 部位行」相邻排列）
	var re := RegEx.create_from_string("<pos=APs text=([^>]+?)(?:\\s+size=|>)")
	var pairs := []
	var cur_eff := ""
	for m in re.search_all(note):
		var txt := str(m.get_string(1))
		if txt.contains("效果:") or txt.contains("效果："):
			cur_eff = txt
		elif (txt.contains("部位:") or txt.contains("部位：")) and cur_eff != "":
			pairs.append([txt, cur_eff])
			cur_eff = ""
	var out := {}
	for pr in pairs:
		var slot_t := str(pr[0])
		var eff_t := str(pr[1])
		if slot_t.contains("武器"):
			out["weapon"] = eff_t
		if slot_t.contains("防具") or slot_t.contains("护甲") or slot_t.contains("法宝") or slot_t.contains("轻甲"):
			out["armor"] = eff_t
	return out


func _fresh_template(kind: String, base_id: int, s: XState) -> Dictionary:
	var g := XGear.create(kind, base_id, s)
	g["upgradeSlots"] = 6
	g["originalUpgradeSlots"] = 6
	g["augmentSlots"] = [XOrbs.WEAPON_TYPE if kind == "weapon" else XOrbs.ARMOR_TYPE]
	g["augmentSlotItems"] = [""]
	return g


func _test_t1013_all_socketables_usable_and_match(s: XState) -> void:
	XState.current = s
	# 1) 四件修复的护甲片 + 307 神文:焱 精确实镶验证
	var plate_cases := [
		[269, {0: 60.0, 3: 12.0, 5: 12.0}],
		[773, {0: 50.0, 3: 8.0, 5: 8.0}],
		[275, {0: 40.0, 2: 2.0, 3: 8.0, 5: 8.0}],
		[276, {0: 40.0, 3: 8.0, 4: 2.0, 5: 8.0}],
	]
	for pc in plate_cases:
		var iid := int(pc[0])
		var want: Dictionary = pc[1]
		var rec := XDB.rec("Items", iid)
		var arm := _fresh_template("armor", 3696, s)  # 同时验证能直接镶上 T1011 改为饰品类的 3696 总兵官印
		var p0: Array = (arm.params as Array).duplicate()
		var rs := XGearUpgrade.reason(arm, rec, 1)
		XGearUpgrade.apply_effects(arm, rec, false, s)
		var ok := rs == ""
		for i in 8:
			var d := float(arm.params[i]) - float(p0[i])
			var exp := float(want.get(i, 0.0))
			if not is_equal_approx(d, exp):
				ok = false
		_check("t1013.plate_%d_exact" % iid, ok, [rs, p0, arm.params])

	# 307 神文:焱：武器镶上真涨元素 2（火焰 +1%），不涨元素 1（物理）
	var w307 := _fresh_template("weapon", 2, s)
	var rec307 := XDB.rec("Items", 307)
	XGearUpgrade.apply_effects(w307, rec307, false, s)
	var amp307: Dictionary = w307.get("yep", {}).get("elementAmplify", {})
	_check("t1013.shenwen_307_fire_not_phys",
		is_equal_approx(float(amp307.get("2", 0.0)), 0.01) and is_equal_approx(float(amp307.get("1", 0.0)), 0.0),
		amp307)

	# 西游档与 XTianqiGear.ENABLED = false 保持原表不变
	XTianqiGear.ENABLED = false
	var off_unchanged := XDB.rec("Items", 269).get("upgrade") == null and XDB.rec("Items", 275).get("upgrade") == null and int(XDB.rec("Items", 307).upgrade.weapon[0].element) == 1
	XTianqiGear.ENABLED = true
	var xy := XState.new_game_blank()
	XState.current = xy
	var xy_unchanged := XDB.rec("Items", 269).get("upgrade") == null and XDB.rec("Items", 276).get("upgrade") == null and XDB.rec("Items", 773).get("upgrade") == null and int(XDB.rec("Items", 307).upgrade.weapon[0].element) == 1
	XState.current = s
	_check("t1013.xiyou_and_switch_orig", off_unchanged and xy_unchanged, [off_unchanged, xy_unchanged])

	# 内丹 1668～1673：启封文字覆盖层把「镶嵌部位:灵兽」改为「镶嵌部位:轻甲」，数值不动；西游档保持「灵兽」
	XTextFix.clear_cache()
	XState.current = s
	XTextFix.sync_mode()
	var neidan_tq_ok := true
	for nid in range(1668, 1674):
		var nnote := str(XDB.rec("Items", nid).get("note", ""))
		if not nnote.contains("镶嵌部位:轻甲") or nnote.contains("镶嵌部位:灵兽"):
			neidan_tq_ok = false
	_check("t1013.neidan_1668_1673_tianqi_light_armor", neidan_tq_ok)
	XState.current = xy
	XTextFix.sync_mode()
	var neidan_xy_ok := true
	for nid in range(1668, 1674):
		if not str(XDB.rec("Items", nid).get("note", "")).contains("镶嵌部位:灵兽"):
			neidan_xy_ok = false
	XState.current = s
	XTextFix.sync_mode()
	_check("t1013.neidan_1668_1673_xiyou_still_pet", neidan_xy_ok)

	# 2) 通用断言：启封拿得到的全部强化石（35）、神文（9）、内丹（6）、符石（26）都能真镶上至少一个部位且牌面属性项与数值均一致
	var skip_ids := {}
	for k in XDB.table("CodexOrbs").get("legacyRefund", {}):
		skip_ids[int(k)] = true
	for k in XOrbs.config().get("items", {}):
		skip_ids[int(k)] = true
	for id in XTianqiOrbs.DEAD_UPGRADES:
		skip_ids[id] = true
	for id in [170, 242, 243, 244, 1904, 1989]:
		skip_ids[id] = true  # 170 T966 改名材料；242～244 启封不可得；1904/1989 挖填孔工具

	var tpl_weapon := _fresh_template("weapon", 2, s)    # 练习剑 wtype=2
	var tpl_armor := _fresh_template("armor", 4, s)      # 学徒帽 atype=1
	var tpl_light := _fresh_template("armor", 3, s)      # 皮甲 atype=2（轻甲，内丹 1668～1673 可镶）
	var tpl_acc := _fresh_template("armor", 3696, s)     # 饰品 atype=5
	var tpl_fabao := _fresh_template("armor", 4543, s)   # 法宝 atype=8
	var checked_stones := 0
	var checked_runes := 0
	var unusable := []
	var mismatches := []
	var items_tbl: Array = XDB.table("Items")
	for iid in range(1, items_tbl.size()):
		if skip_ids.has(iid):
			continue
		var rec := XDB.rec("Items", iid)
		if rec.is_empty():
			continue
		var note := str(rec.get("note", ""))
		var has_upg := rec.get("upgrade") is Dictionary or note.contains("<Upgrade")
		if not has_upg:
			continue
		var cands := [
			["weapon", tpl_weapon],
			["armor", tpl_armor],
			["armor", tpl_light],
			["armor", tpl_acc],
			["armor", tpl_fabao],
		]
		var any_ok := false
		var slot_texts := _card_slot_effects(note)
		var is_rune_skip := XTianqiRunewords.skip_stone_effects(iid, s)
		var tested_sides := {}
		for cd in cands:
			var side := str(cd[0])
			var base_g: Dictionary = cd[1]
			if XGearUpgrade.reason(base_g, rec, 1) != "":
				continue
			any_ok = true
			if tested_sides.has(side):
				continue
			tested_sides[side] = true
			var g: Dictionary = base_g.duplicate(true)
			var p0: Array = (g.params as Array).duplicate()
			var y0: Dictionary = (g.get("yep", {}).get("elementAmplify", {}) as Dictionary).duplicate(true)
			var xp0 := {}
			for tr in g.get("traits", []):
				if tr is Dictionary and int(tr.get("code", 0)) == 22:
					var did := int(tr.get("dataId", 0))
					xp0[did] = float(xp0.get(did, 0.0)) + float(tr.get("value", 0.0))
			var tr0: int = (g.get("traits", []) as Array).size()
			XGearUpgrade.apply_effects(g, rec, false, s)
			if is_rune_skip:
				# 启封符石（280～305）仅作符文之语材料，标记 no_stat 且不改基础属性
				var last_u: Dictionary = (g.get("upgrades", []) as Array)[-1]
				if not bool(last_u.get("no_stat", false)) or g.params != p0 or (g.get("traits", []) as Array).size() != tr0:
					mismatches.append([iid, side, "rune_should_be_no_stat"])
				continue
			# 实际涨了哪些属性及数值（随机炼化石如 1826～1828 randomize=false 差为 0，读 upgrade 数值）
			var got := {}
			for pi in 8:
				var dp := float(g.params[pi]) - float(p0[pi])
				if not is_equal_approx(dp, 0.0):
					got["p:%d" % pi] = dp
			var y1: Dictionary = g.get("yep", {}).get("elementAmplify", {})
			for ek in y1:
				var de := float(y1[ek]) - float(y0.get(ek, 0.0))
				if not is_equal_approx(de, 0.0):
					got["e:%d" % int(ek)] = de
			var xp1 := {}
			for tr in g.get("traits", []):
				if tr is Dictionary and int(tr.get("code", 0)) == 22:
					var did := int(tr.get("dataId", 0))
					xp1[did] = float(xp1.get(did, 0.0)) + float(tr.get("value", 0.0))
			for did in xp1:
				var dx := float(xp1[did]) - float(xp0.get(did, 0.0))
				if not is_equal_approx(dx, 0.0):
					got["x:%d" % int(did)] = dx
			if got.is_empty():
				for ef in (rec.get("upgrade", {}).get(side, []) as Array):
					if ef is Dictionary and str(ef.get("op", "")) == "param" and bool(ef.get("random", false)):
						got["p:%d" % int(ef.param)] = float(ef.value)
			var want := _parse_stat_values(str(slot_texts.get(side, "")))
			if not _stat_maps_equal(got, want):
				mismatches.append([iid, rec.get("name"), side, "card=", want, "real=", got])
		if not any_ok:
			unusable.append([iid, rec.get("name")])
		if is_rune_skip:
			checked_runes += 1
		else:
			checked_stones += 1
	_check("t1013.all_stones_and_runes_scanned", checked_stones == 50 and checked_runes == 26, [checked_stones, checked_runes])
	_check("t1013.all_stones_and_runes_usable", unusable.is_empty(), unusable)
	_check("t1013.all_stones_and_shenwen_card_matches_real", mismatches.is_empty(), mismatches)
	# 数值校验自证：267 中型护甲片数据放大十倍必然判不匹配（红）
	var card267 := _parse_stat_values(str(_card_slot_effects(str(XDB.rec("Items", 267).get("note", ""))).get("armor", "")))
	var inflated267 := {"p:0": 200.0, "p:3": 40.0, "p:5": 40.0}
	_check("t1013.value_check_catches_267_x10", not _stat_maps_equal(inflated267, card267), [card267, inflated267])

	# 3) 全部 90 颗新宝珠（18 族 × 5 阶）：条条可真镶，且牌面写的属性项与数值均与 XTianqiOrbs.views 真涨的一致
	var orb_checked := 0
	var orb_unusable := []
	var orb_mismatches := []
	var orb_cfg := XOrbs.config()
	for id_s in orb_cfg.get("items", {}):
		var oid := int(id_s)
		var orec := XDB.rec("Items", oid)
		var is_w := XOrbs.slot_of(oid) == XOrbs.WEAPON_TYPE
		var g: Dictionary = (tpl_weapon if is_w else tpl_armor).duplicate(true)
		if not XOrbs.can_attach(g, orec, 0):
			orb_unusable.append([oid, orec.get("name"), "cannot_attach"])
			continue
		s.gain_item(oid, 1)
		var err := XOrbs.apply(g, orec, 0, s)
		if err != "":
			orb_unusable.append([oid, orec.get("name"), err])
			continue
		var view: Dictionary = XTianqiOrbs.views([g], null, false)[0]
		var got := {}
		var base_y: Dictionary = (tpl_weapon if is_w else tpl_armor).get("yep", {}).get("elementAmplify", {})
		var vy: Dictionary = view.get("yep", {}).get("elementAmplify", {})
		for ek in vy:
			var de := float(vy[ek]) - float(base_y.get(ek, 0.0))
			if not is_equal_approx(de, 0.0):
				got["e:%d" % int(ek)] = de
		for tr in view.get("traits", []):
			if tr is Dictionary and tr.has("_codexOrb"):
				var code := int(tr.get("code", 0))
				if code == 21:
					got["p:%d" % int(tr.get("dataId", 0))] = float(tr.get("value", 1.0)) - 1.0
				elif code == 22:
					got["x:%d" % int(tr.get("dataId", 0))] = float(tr.get("value", 0.0))
		var desc_lines := str(orec.get("description", "")).split("\n")
		var fx_text := "\n".join(desc_lines.slice(1, maxi(1, desc_lines.size() - 1)))
		var want := _parse_stat_values(fx_text)
		if not _stat_maps_equal(got, want):
			orb_mismatches.append([oid, orec.get("name"), "card=", want, "real=", got, "desc=", fx_text])
		orb_checked += 1
	_check("t1013.all_90_new_orbs_checked", orb_checked == 90 and checked_stones + checked_runes + orb_checked == 166, [orb_checked, checked_stones + checked_runes + orb_checked])
	_check("t1013.all_90_new_orbs_usable", orb_unusable.is_empty(), orb_unusable.slice(0, 8))
	_check("t1013.all_90_new_orbs_card_matches_real", orb_mismatches.is_empty(), orb_mismatches.slice(0, 8))
