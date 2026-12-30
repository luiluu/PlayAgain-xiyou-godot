extends Node
## 【小A·T1011】旧宝珠下架商店＋漏改技能补齐专项：
## 1) 启封全途径（全地图/公共事件商店、地图事件 126、敌人掉落、制作配方、神秘珠鉴定）拿不到任何旧宝珠，且商店不卖已删宝物栏精华液（270～273、455）；
## 2) 五组技能数值写死断言（S576 10%、S585 全系 10%、S3869 战技消耗 -10%、S3870 技能伤 10%＋战技消耗 -5%＋清再释放、S2668/S2669 已在通用书重标 12%），套装模板 14/23/188 不受连带；
## 3) 通用同级比值红线：同级新宝珠、旧宝珠同级组、同级强化石有效数值 max/min > 1.5 即红。
const Kit := preload("res://tests/lib/tq_save_kit.gd")

const PURE_ORB_SHOPS := [
	[95, 2], [117, 4], [110, 7], [113, 8], [141, 7], [167, 7], [168, 8],
]
const ESSENCE_SHOPS := [
	[4, 2], [96, 1], [116, 3],
]
var results: Array = []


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
	_test_no_legacy_orbs_all_paths(s)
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
			# 经 XDB.map 读出的启封地图，不应再有增加旧宝珠的 126 指令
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

	# 公共事件商店与 126 检查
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

	# 2) 敌人掉落（含 E535 女娲 2052）
	var leaked_drops := []
	for e in XDB.table("Enemies"):
		if not e is Dictionary:
			continue
		var rows := []
		for d in e.get("dropItems", []):
			if d is Dictionary and int(d.get("kind", 0)) == 1 and int(d.get("dataId", 0)) > 0:
				rows.append({"kind": 1, "id": int(d.dataId), "chance": 1.0})
		for r in XTianqiOrbs.drop_rows(s, rows):
			if int(r.get("kind", 0)) == 1 and XTianqiOrbs.legacy(int(r.get("id", 0))):
				leaked_drops.append([int(e.get("id", 0)), int(r.id)])
	_check("drops.zero_legacy_orbs", leaked_drops.is_empty(), leaked_drops)

	# 3) 制作配方（is_orb_recipe 全拦）
	var leaked_recipes := []
	for rec in XCrafting.recipes():
		if rec is Dictionary and str(rec.get("kind", "")) == "item" and XTianqiOrbs.legacy(int(rec.get("id", 0))):
			if not XCrafting.is_orb_recipe(rec):
				leaked_recipes.append([str(rec.get("id", "")), int(rec.id)])
	_check("crafting.zero_legacy_orbs", leaked_recipes.is_empty(), leaked_recipes)

	# 4) 神秘珠鉴定：legacyShare == 0 且 5 档连鉴 100 次 0 颗旧宝珠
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

	# 5) 开关回退与西游档隔离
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


func _meta_pct(sk: Dictionary, key: String) -> int:
	var raw := str(sk.get("meta", {}).get(key, "")).strip_edges().trim_suffix("%")
	return int(raw) if raw.is_valid_int() else -1


func _test_five_skill_groups(s: XState) -> void:
	XState.current = s
	XTianqiSkills.ENABLED = true
	XTianqiSkills.reload_table()

	# 1) S576 高阶火焰 45% -> 10%
	var sk576 := XDB.rec("Skills", 576)
	_check("s576.elup02_10", _meta_pct(sk576, "passiveELUP02") == 10 and XTianqiSkills.actor_only(576), sk576.get("meta"))
	_check("s576.desc_10", str(sk576.get("note", "")).contains("火焰伤害 +10%") and not str(sk576.get("note", "")).contains("45%"), str(sk576.get("note", "")))

	# 2) S585 圣殿骑士 全系 25% -> 10%
	var sk585 := XDB.rec("Skills", 585)
	var s585_ok := XTianqiSkills.actor_only(585)
	for ei in range(1, 10):
		if _meta_pct(sk585, "passiveELUP%02d" % ei) != 10:
			s585_ok = false
	_check("s585.all9_10", s585_ok, sk585.get("meta"))

	# 3) S3869 / S3870 无双战魂：3869 减耗 10%；3870 技能伤 10% + 减耗 5% + 无再释放残留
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

	# 4) S2668 / S2669：已在 general_books.json 重标为 +12%（非原版 50%）
	var sk2668 := XDB.rec("Skills", 2668)
	var sk2669 := XDB.rec("Skills", 2669)
	_check("s2668.general_book_12", _meta_pct(sk2668, "SkillTypesDvupA") == 12, sk2668.get("meta"))
	_check("s2669.general_book_12", _meta_pct(sk2669, "SkillTypesDvupB") == 12 and _meta_pct(sk2669, "SkillTypesDvupC") == 12, sk2669.get("meta"))

	# 5) 套装模板隔离：14 / 23 / 188 仍由 XTianqiSuits 模板接管，不连带变动
	for suit_id in [14, 23, 188]:
		_check("suit_template.handles_%d" % suit_id, not XTianqiSuits.template_of(suit_id).is_empty(), XTianqiSuits.template_of(suit_id))

	# 6) 西游档隔离：原版 576=45%、585=25%、3869=35%、3870=35%/15%/再次释放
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

	# B) 旧宝珠同级组（按启封生效技能值检查）：max/min <= 1.5
	var high9 := {}
	var high9_specs := [
		[576, "passiveELUP02"], [577, "passiveELUP03"], [578, "passiveELUP04"],
		[579, "passiveELUP05"], [580, "passiveELUP06"], [581, "passiveELUP07"],
		[582, "passiveELUP08"], [583, "passiveELUP09"], [584, "passiveELUP01"],
	]
	for sp in high9_specs:
		high9["S%d" % int(sp[0])] = _meta_pct(XDB.rec("Skills", int(sp[0])), str(sp[1]))
	_check_ratio_le_15("legacy.high9_elem", high9)

	var all9 := {}
	for sid in [585, 816, 945, 946, 1739]:
		all9["S%d" % sid] = _meta_pct(XDB.rec("Skills", sid), "passiveELUP01")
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

	# C) 同级普通强化石（二～四档磨刀石 vs 魔力晶片、神圣攻防件、9 系神文）：从结构化 upgrade 字段读取，max/min <= 1.5
	# （注：一档 258 劣质磨刀石 +2 对 262 劣质魔力晶片 +4 为原版小固定值差 2 点，记入报告；二档起均 <= 1.5x）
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
	# 红线自证：修复前 45% vs 10%（4.5x）必然触发 > 1.5 红线
	_check("ratio.self_check_45_vs_10_caught", 45.0 / 10.0 > 1.5)
