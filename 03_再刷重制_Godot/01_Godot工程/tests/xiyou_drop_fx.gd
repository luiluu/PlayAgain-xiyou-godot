extends Node
## T823 稀有掉落特效专项测试（D450／D451／D453；设计稿 v0.2；R1／R2 复核全项覆盖）。
## 覆盖：四档定名与文案纯度、标题状态前缀／后缀清洗（R2-1）、
## 道具纯白名单与 100% 掉落／货币／药水归零（P1-1／P2-5）、全表 100% 必掉装备不进 3/4 档（R2-3）、
## 天启表外归真宝珠 3305/3310 清理（R2-4）、
## 异化装备与破印兵器真字段分档＋甚尔／咒王进阶石＋7997／7998 定档（P2-6）、
## 七印 9 借至臻底材防误闪、dh 与至臻退场及一键回退零双闪（P2-8）、
## 真战斗掉落同件去重与双把计数（P2-4）、自动战斗／挂机／快进绝不停顿（P2-1）、
## 批量开箱过程不停且开完最多停一次、第 4 档停住保护队列（P2-2）、
## 第 2/3 档到时可跳＋未到时不拦＋尾事件吞吐仅第 4 档生效（R2-2）、
## BGM 压低后单次／连发／半路／退出／切场景必恢复（P2-3）、
## 小条无虚假挂机战报（P2-7）、触摸完整吞事件（P3-1）、图标缓存（P3-2）、批量异常退出兜底（P3-3）。
## 窗口模式加 -- --out=<目录>：依次输出 16:9（1280x720）、20:9（1600x720）、手机竖屏（720x1280）四档＋挂机条截图。

var results := []
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", detail)


func _frames(n := 3) -> void:
	for i in range(n):
		await get_tree().process_frame


func _clean_text(txt: String) -> bool:
	for bad in ["西游", "启封", "天启篇", "%", "1/"]:
		if txt.contains(bad):
			return false
	return true


func _run() -> void:
	XSave.dir_override = "user://test_xiyou_drop_fx"
	XConfig.path_override = XSave.dir().path_join("options.json")
	XConfig._loaded_path = "<unloaded>"
	XDropFx.ENABLED = true
	XDropFx.REPLACE_LEGACY = true
	XDropFx.CLASSIC_ENABLED = true
	XDropFx.TIANQI_ENABLED = true
	XDropFx.force_mobile_particles = false
	XDropFx.test_hold_enabled = false
	XDropFx.test_fast_forward = false
	XDropFx.reload_rules()
	XDropFx.reset_runtime()
	XConfig.set_rare_drop_fx_mode(0)

	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _run_screenshots()
		_finish()
		return

	var s := XState.new_game(3, 1, [8, 9, 10])
	XState.current = s

	# 1. 四档名、文案纯度与第 4 档纯净类别副标题（D453）
	check("tier_names_d453", XDropFx.TIER_NAMES == ["", "珍稀", "秘宝", "神话", "绝世"], XDropFx.TIER_NAMES)
	var spirit := {"kind": "armor", "base": XXmas.ARMOR_MOUNT_SPIRIT, "id": XXmas.ARMOR_MOUNT_SPIRIT, "etypeId": 16, "name": "圣冬雪夜灵影", "iconIndex": XXmasGear.ICON_BASE + 35}
	var tree := {"kind": "weapon", "base": XXmas.WEAPON_TREE, "id": XXmas.WEAPON_TREE, "etypeId": 1, "wtypeId": 3, "name": "天灾圣诞树", "iconIndex": XXmasGear.ICON_BASE + 1}
	var elem_king := {"kind": "armor", "base": 8013, "id": 8013, "etypeId": 9, "name": "元素之王的赐福", "iconIndex": XElementalKing.ICON}
	var elk := {"kind": "armor", "base": XXmas.ARMOR_MOUNT_ELK, "id": XXmas.ARMOR_MOUNT_ELK, "etypeId": 16, "name": "圣冬麋鹿", "iconIndex": XXmasGear.ICON_BASE + 32}

	var t4_sub := XDropFx.item_subtitle(4, spirit)
	check("t4_subtitle_category_only", t4_sub == "坐骑" and not t4_sub.contains("神话"), t4_sub)
	check("t4_weapon_category_only", XDropFx.item_subtitle(4, tree) == "武器")
	check("t4_accessory_category_only", XDropFx.item_subtitle(4, elem_king) == "饰品")
	var all_subs_clean := true
	for pair in [[1, elk], [2, tree], [3, elem_king], [4, spirit]]:
		var sub := XDropFx.item_subtitle(int(pair[0]), pair[1])
		if not _clean_text(sub):
			all_subs_clean = false
	check("subtitles_clean_no_forbidden_words", all_subs_clean)
	check("options_desc_clean", _clean_text(str(XSkinOptionsPage.DESC.get(XDropFx.CONFIG_KEY, ""))))
	# P2-7：确认源码不再在顶部小条输出「已记入挂机战报」
	var src_text := FileAccess.get_file_as_string("res://modes/xiyou/ui/drop_fx.gd")
	check("p2_7_ticker_no_fake_hangup_report_text", not src_text.contains("已记入挂机战报"))

	# R2-1：特效标题只显示纯净游戏名，去掉「[锁定]」等任何状态标记／转义码／开头星级，且不误伤游戏名内合法括号
	var locked_spirit: Dictionary = XXmasGear.create(s, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	var locked_elk: Dictionary = XXmasGear.create(s, "armor", XXmas.ARMOR_MOUNT_ELK)
	var raw_has_lock := str(locked_spirit.get("name", "")).contains(XItemMarks.LOCK) and str(locked_elk.get("name", "")).contains(XItemMarks.LOCK)
	var clean_locked_ok := XDropFx.item_display_name(locked_spirit) == "圣冬雪夜灵影" and XDropFx.item_display_name(locked_elk) == "圣冬麋鹿"
	check("r2_1_xmas_default_locked_title_clean", raw_has_lock and clean_locked_ok,
		[locked_spirit.get("name", ""), XDropFx.item_display_name(locked_spirit), locked_elk.get("name", ""), XDropFx.item_display_name(locked_elk)])
	var mark_cases := [
		["[锁定]圣冬雪夜灵影", "圣冬雪夜灵影"],
		["圣冬雪夜灵影[锁定]", "圣冬雪夜灵影"],
		["　【锁定】圣冬雪夜灵影[置顶]　", "圣冬雪夜灵影"],
		["★★★\\C[14]白马·洪荒[锁定][已装备]", "白马·洪荒"],
		["\u001bC[6]麒麟啸风甲[锁定]", "麒麟啸风甲"],
		["\\{元素之王的赐福\\}[绑定]", "元素之王的赐福"],
		["天道研究日志[典藏版]", "天道研究日志[典藏版]"],
		["特殊[变大]", "特殊[变大]"],
		["抽奖★", "抽奖★"],
		["终焉·夺舍·灭辰", "终焉·夺舍·灭辰"],
	]
	var bad_marks := []
	for mc in mark_cases:
		var got := XDropFx.item_display_name({"name": mc[0]})
		if got != mc[1]:
			bad_marks.append([mc[0], mc[1], got])
	check("r2_1_status_marks_and_codes_stripped_legit_kept", bad_marks.is_empty(), bad_marks)
	XDropFx.reset_runtime()
	XDropFx.emit_drop(s, locked_spirit, {"source": "craft"})
	var locked_hist_name := str(XDropFx.history.back().get("name", "")) if not XDropFx.history.is_empty() else ""
	check("r2_1_history_records_clean_title", locked_hist_name == "圣冬雪夜灵影", locked_hist_name)
	XDropFx.reset_runtime()

	# 2. P1-1 & P2-5：100% 掉落／货币／普通材料／药水不触发，道具纯白名单锁档
	check("p1_1_rendao_shard_2530_tier0", XDropFx.classify(XDB.rec("Items", 2530), s) == 0, XDropFx.classify(XDB.rec("Items", 2530), s))
	var zero_items := [7, 179, 195, 214, 590, 591, 1635, 1636, 1637, 1638, 1639, 2530, 2872, 2873]
	var bad_zero := []
	for iid in zero_items:
		var rec := XDB.rec("Items", iid)
		if not rec.is_empty():
			var ct := XDropFx.classify(rec, s)
			if ct != 0:
				bad_zero.append([iid, str(rec.get("name", "")), ct])
	check("p1_1_p2_5_currency_potion_100pct_all_tier0", bad_zero.is_empty(), bad_zero)

	# 扫描全 Items 表：任何未列入明确名单的道具必须为 0 档，杜绝品质兜底误抬普通道具
	XDropFx._ensure_rules()
	var classic_tiers: Dictionary = XDropFx._rules_classic.get("tiers", {})
	var items_tbl: Array = XDB.table("Items")
	var leaked_items := []
	for it in items_tbl:
		if not (it is Dictionary) or it.is_empty():
			continue
		var iid := int(it.get("id", 0))
		if iid <= 0 or classic_tiers.has("item:%d" % iid):
			continue
		var ct := XDropFx.classify(it, s)
		if ct != 0:
			leaked_items.append([iid, str(it.get("name", "")), ct])
			if leaked_items.size() >= 10:
				break
	check("p2_5_non_whitelisted_items_all_tier0", leaked_items.is_empty(), leaked_items)

	# 6 种角色进阶石／残核严格锁在 1 档，不被高 quality 抬成 2 档（含补齐的 2935 甚尔、2937 咒王）
	var stones_bad := []
	for sid in [2900, 2903, 2935, 2937, 2944, 3062]:
		var ct := XDropFx.classify(XDB.rec("Items", sid), s)
		if ct != 1:
			stones_bad.append([sid, ct])
	check("p2_5_p2_6_all_6_advance_stones_locked_tier1", stones_bad.is_empty(), stones_bad)

	# 3. 装备分档（圣诞／洪荒／7997／7998／元素之王／原版 dh 装备／显式锁档；T831 D462 最高档只留 4 件）
	check("tier_xmas_elk_1", XDropFx.classify(elk, s) == 1)
	check("tier_xmas_tree_2", XDropFx.classify(tree, s) == 2)
	check("tier_elem_king_4", XDropFx.classify(elem_king, s) == 4, XDropFx.classify(elem_king, s))
	check("tier_xmas_spirit_4", XDropFx.classify(spirit, s) == 4)
	var white_horse := XDB.rec("Armors", 4483).duplicate()
	white_horse["kind"] = "armor"; white_horse["base"] = 4483
	var angel_hh := XDB.rec("Armors", 4484).duplicate()
	angel_hh["kind"] = "armor"; angel_hh["base"] = 4484
	var starlight_hh := XDB.rec("Armors", 4485).duplicate()
	starlight_hh["kind"] = "armor"; starlight_hh["base"] = 4485
	var sifeng_hh := XDB.rec("Armors", 4486).duplicate()
	sifeng_hh["kind"] = "armor"; sifeng_hh["base"] = 4486
	check("tier_honghuang_white_horse_3", XDropFx.classify(white_horse, s) == 3, XDropFx.classify(white_horse, s))
	check("tier_honghuang_starlight_3", XDropFx.classify(starlight_hh, s) == 3, XDropFx.classify(starlight_hh, s))
	check("tier_honghuang_angel_4", XDropFx.classify(angel_hh, s) == 4, XDropFx.classify(angel_hh, s))
	check("tier_honghuang_sifeng_4", XDropFx.classify(sifeng_hh, s) == 4, XDropFx.classify(sifeng_hh, s))
	var t4_keys := []
	for k in classic_tiers:
		if int(classic_tiers[k]) >= 4:
			t4_keys.append(str(k))
	t4_keys.sort()
	check("t831_tier4_exact_four", t4_keys == ["armor:4484", "armor:4486", "armor:8013", "armor:8215"], t4_keys)
	var unicorn := XDB.rec("Armors", 7997).duplicate()
	unicorn["kind"] = "armor"; unicorn["base"] = 7997
	var sifeng := XDB.rec("Armors", 7998).duplicate()
	sifeng["kind"] = "armor"; sifeng["base"] = 7998
	check("p2_6_mounts_7997_7998_tier2", XDropFx.classify(unicorn, s) == 2 and XDropFx.classify(sifeng, s) == 2,
		[XDropFx.classify(unicorn, s), XDropFx.classify(sifeng, s)])
	check("tier_rimuru_horn_2", XDropFx.classify(XDB.rec("Items", 494), s) == 2)
	var dh_gear := {"kind": "armor", "base": 99901, "id": 99901, "atypeId": 1, "name": "旧金光样本甲", "meta": {"dh": "183"}}
	check("tier_legacy_dh183_gear_2", XDropFx.classify(dh_gear, s) == 2)
	# 道具带 <dh:183> 且不在白名单里：绝不触发（例如药水）
	var dh_potion := {"id": 99902, "name": "旧金光样本药水", "meta": {"dh": "183"}}
	check("p2_5_dh_non_gear_not_whitelisted_tier0", XDropFx.classify(dh_potion, s) == 0)

	# 4. P2-6：异化装备（天启／漩涡／原版）与破印兵器真实字段分档＋启封规则表
	var tq_s := XState.new_game(3, 1, [8, 9, 10])
	tq_s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [1]}
	check("tianqi_yiyuan_poyintie_material_tier0",
		XDropFx.classify({"id": 3401, "name": "异源"}, tq_s) == 0 and XDropFx.classify({"id": 3411, "name": "破印铁"}, tq_s) == 0)
	check("tianqi_orbs_tier1_tier2",
		XDropFx.classify({"id": 3030, "name": "神秘珠·天封"}, tq_s) == 1 and XDropFx.classify({"id": 3031, "name": "神秘珠·太初"}, tq_s) == 2)
	# R2-4：3305／3310 是天启篇表外动态物品（XTianqiOrbs 水／风归真宝珠），已从 drop_fx.json 移除以免与前 16 族不一致及拆孔误触
	XState.current = tq_s
	var orb_3305 := XDB.rec("Items", 3305)
	var orb_3310 := XDB.rec("Items", 3310)
	if orb_3305.is_empty() and orb_3310.is_empty():
		# 补丁线未摘启封宝珠新表（XTianqiOrbs 3305/3310），跳过存在性断言，仅确认缺此两件时产品代码安全归 0 不报错
		print("SKIP r2_4_out_of_table_orbs_3305_3310_exist_and_tier0: 补丁线无启封表外归真宝珠 3305/3310，跳过存在性断言")
		check("r2_4_missing_orbs_3305_3310_safe_tier0",
			XDropFx.classify(orb_3305, tq_s) == 0 and XDropFx.classify(orb_3310, tq_s) == 0
			and XDropFx.classify({"id": 3305, "name": "归真宝珠·水"}, tq_s) == 0
			and XDropFx.classify({"id": 3310, "name": "归真宝珠·风"}, tq_s) == 0)
	else:
		check("r2_4_out_of_table_orbs_3305_3310_exist_and_tier0",
			not orb_3305.is_empty() and not orb_3310.is_empty() and XDropFx.classify(orb_3305, tq_s) == 0 and XDropFx.classify(orb_3310, tq_s) == 0,
			[orb_3305.get("name", ""), orb_3310.get("name", ""), XDropFx.classify(orb_3305, tq_s), XDropFx.classify(orb_3310, tq_s)])
	XState.current = s

	# R2-3：天道制裁·混沌至高（weapon:2011）、麒麟啸风甲（armor:7989）及全表所有 100% 必掉装备一律不进第 3、4 档
	var w2011 := XDB.rec("Weapons", 2011).duplicate()
	w2011["kind"] = "weapon"; w2011["base"] = 2011
	var a7989 := XDB.rec("Armors", 7989).duplicate()
	a7989["kind"] = "armor"; a7989["base"] = 7989
	check("r2_3_guaranteed_mythic_w2011_a7989_downgraded_tier2",
		XDropFx.classify(w2011, s) == 2 and XDropFx.classify(a7989, s) == 2 and XDropFx.classify(w2011, tq_s) == 2 and XDropFx.classify(a7989, tq_s) == 2,
		[XDropFx.classify(w2011, s), XDropFx.classify(a7989, s), XDropFx.classify(w2011, tq_s), XDropFx.classify(a7989, tq_s)])
	var bad_guaranteed := []
	var seen_g := {}
	for e_rec in XDB.table("Enemies"):
		if not (e_rec is Dictionary) or e_rec.is_empty():
			continue
		for d in e_rec.get("dropItems", []):
			if not (d is Dictionary):
				continue
			var dk := int(d.get("kind", 0))
			var did := int(d.get("dataId", 0))
			var den := float(d.get("denominator", 0))
			if (dk == 2 or dk == 3) and did > 0 and den > 0.0 and den <= 1.0:
				var gk := "%d:%d" % [dk, did]
				if not seen_g.has(gk):
					seen_g[gk] = true
					var rec := XDropFx._resolve_drop_record({"kind": dk, "id": did})
					if not rec.is_empty():
						var tc := XDropFx.classify(rec, s)
						var tt := XDropFx.classify(rec, tq_s)
						if tc >= 3 or tt >= 3:
							bad_guaranteed.append([gk, str(rec.get("name", "")), tc, tt])
		for ex in XBattleLogic._extra_drops(e_rec):
			var ek := int(ex.get("kind", 0))
			var eid := int(ex.get("id", 0))
			var rate := float(ex.get("rate", 0.0))
			if (ek == 2 or ek == 3) and eid > 0 and rate >= 1.0:
				var gk2 := "%d:%d" % [ek, eid]
				if not seen_g.has(gk2):
					seen_g[gk2] = true
					var rec2 := XDropFx._resolve_drop_record({"kind": ek, "id": eid})
					if not rec2.is_empty():
						var tc2 := XDropFx.classify(rec2, s)
						var tt2 := XDropFx.classify(rec2, tq_s)
						if tc2 >= 3 or tt2 >= 3:
							bad_guaranteed.append([gk2, str(rec2.get("name", "")), tc2, tt2])
	check("r2_3_full_table_100pct_drop_gears_never_t3_or_t4", bad_guaranteed.is_empty(), bad_guaranteed)
	var base_w := {"kind": "weapon", "base": 1, "id": 1, "wtypeId": 1, "name": "测试剑", "meta": {"quality": "1"}}
	var tq_al_res := []
	for lv in ["qinran", "shigu", "huaxing", "zhongyan"]:
		var g := base_w.duplicate(true)
		g["alien"] = {"uid": "a1", "affix": "bleed", "tq": {"line": "war", "level": lv}}
		tq_al_res.append(XDropFx.classify(g, tq_s))
	check("p2_6_tianqi_alien_real_field_tiers", tq_al_res == [1, 2, 2, 3], tq_al_res)

	var rift_al_res := []
	for lv in ["qinran", "shigu", "huaxing", "zhongyan"]:
		var g := base_w.duplicate(true)
		g["alien"] = {"uid": "a2", "affix": "bleed", "rift": lv}
		rift_al_res.append(XDropFx.classify(g, s))
	check("p2_6_rift_alien_real_field_tiers", rift_al_res == [1, 2, 2, 3], rift_al_res)

	var mob_al := base_w.duplicate(true); mob_al["alien"] = {"uid": "a3", "affix": "bleed", "origin": "mob"}
	var boss_al := base_w.duplicate(true); boss_al["alien"] = {"uid": "a4", "affix": "bleed", "origin": "boss"}
	check("p2_6_classic_alien_origin_tiers", XDropFx.classify(mob_al, s) == 1 and XDropFx.classify(boss_al, s) == 2,
		[XDropFx.classify(mob_al, s), XDropFx.classify(boss_al, s)])

	var brk_trial := base_w.duplicate(true); brk_trial["breaker"] = {"key": "k1", "stage": "trial"}
	var brk_seal := base_w.duplicate(true); brk_seal["breaker"] = {"key": "k1", "stage": "seal"}
	check("p2_6_breaker_real_field_tiers", XDropFx.classify(brk_trial, tq_s) == 1 and XDropFx.classify(brk_seal, tq_s) == 2,
		[XDropFx.classify(brk_trial, tq_s), XDropFx.classify(brk_seal, tq_s)])
	XState.current = s

	# 5. 七印 9 借至臻底材误闪彻底修复
	var qiyin_borrowed := [
		["armor", 4384], ["weapon", 1889], ["weapon", 1892], ["weapon", 1900],
		["weapon", 1903], ["weapon", 1904], ["weapon", 1905], ["weapon", 1907], ["weapon", 1908],
	]
	var qiyin_all_blocked := true
	var serial_before := XTreasureBatch.serial
	XTreasureBatch.queue.clear()
	for pair in qiyin_borrowed:
		var q_inst := {"kind": pair[0], "base": pair[1], "id": pair[1], "name": "测试祭坛件", "iconIndex": 1, "qiyin": {"kind": "set", "seal": "bai"}}
		if XTreasureBatch.is_prestige(q_inst):
			qiyin_all_blocked = false
		if XDropFx.classify(q_inst, tq_s) != 0:
			qiyin_all_blocked = false
		XTreasureBatch.note_gain(s, pair[0], pair[1], "测试祭坛件", 1, 1, q_inst)
	check("qiyin_9_borrowed_never_prestige_or_double_fx", qiyin_all_blocked and XTreasureBatch.serial == serial_before and XTreasureBatch.queue.is_empty(),
		[qiyin_all_blocked, XTreasureBatch.serial - serial_before, XTreasureBatch.queue.size()])

	# 6. 原版 dh 与至臻退场 ＋ P2-8 一键回退零双闪
	XDropFx.reset_runtime()
	XTreasureBatch.queue.clear()
	var s0 := XTreasureBatch.serial
	s.gain_gear("weapon", 1889, 1)
	check("prestige_retired_serial_kept_queue_empty", XTreasureBatch.serial == s0 + 1 and XTreasureBatch.queue.is_empty(),
		[XTreasureBatch.serial - s0, XTreasureBatch.queue.size()])

	XDropFx.reset_runtime()
	XDropFx.REPLACE_LEGACY = false
	XTreasureBatch.queue.clear()
	s.gain_gear("weapon", 1889, 1)
	var prestige_inst: Dictionary = s.gear.back() if not s.gear.is_empty() else {"kind": "weapon", "base": 1889, "id": 1889}
	var prestige_cls_off := XDropFx.classify(prestige_inst, s)
	var dh_cls_off := XDropFx.classify(dh_gear, s)
	check("p2_8_rollback_no_double_flash",
		not XTreasureBatch.queue.is_empty() and prestige_cls_off == 0 and dh_cls_off == 0 and XDropFx.history.is_empty() and XDropFx._direct_items.is_empty(),
		[XTreasureBatch.queue.size(), prestige_cls_off, dh_cls_off, XDropFx.history.size(), XDropFx._direct_items.size()])

	var pop_old := XDropPopup.new()
	var dummy_t := Node2D.new()
	add_child(dummy_t)
	add_child(pop_old)
	pop_old.setup(dummy_t, 64.0, [dh_gear])
	var old_dh_cnt := pop_old.get_children().filter(func(c): return c is XDropPopup.DhAnimation).size()
	pop_old.queue_free()
	XDropFx.REPLACE_LEGACY = true
	var pop_new := XDropPopup.new()
	add_child(pop_new)
	pop_new.setup(dummy_t, 64.0, [dh_gear])
	var new_dh_cnt := pop_new.get_children().filter(func(c): return c is XDropPopup.DhAnimation).size()
	pop_new.queue_free()
	dummy_t.queue_free()
	check("dh_retired_and_rollback", old_dh_cnt == 1 and new_dh_cnt == 0, [old_dh_cnt, new_dh_cnt])

	# 7. P2-4 真战斗掉落去重：单把天灾圣诞树（倒下快照＋grant真入包＋r.drops）严格算 1 件；真掉 2 把算 2 件
	XDropFx.reset_runtime()
	XConfig.set_flag("MOG_TrPopUpBattle_Key", false)
	var bl := XBattleLogic.new()
	bl.setup(1, s)
	XDropFx.battle_begin()
	XDropFx.on_battle_collapse_drops(s, [{"kind": 2, "id": XXmas.WEAPON_TREE}], false)
	var r1 := {"exp": 0, "gold": 0, "drops": [{"kind": 2, "id": XXmas.WEAPON_TREE}]}
	bl.grant(r1)
	await XDropFx.on_battle_victory(self, bl, r1, false)
	check("p2_4_real_battle_single_tree_counts_1",
		XDropFx.history.size() == 1 and int(XDropFx.history[0].tier) == 2 and int(XDropFx.history[0].count) == 1,
		XDropFx.history)

	XDropFx.reset_runtime()
	var bl2 := XBattleLogic.new()
	bl2.setup(1, s)
	XDropFx.battle_begin()
	XDropFx.on_battle_collapse_drops(s, [{"kind": 2, "id": XXmas.WEAPON_TREE}, {"kind": 2, "id": XXmas.WEAPON_TREE}], false)
	var r2 := {"exp": 0, "gold": 0, "drops": [{"kind": 2, "id": XXmas.WEAPON_TREE}, {"kind": 2, "id": XXmas.WEAPON_TREE}]}
	bl2.grant(r2)
	await XDropFx.on_battle_victory(self, bl2, r2, false)
	check("p2_4_real_battle_two_trees_counts_2",
		XDropFx.history.size() == 1 and int(XDropFx.history[0].count) == 2,
		XDropFx.history)

	# 8. P2-1：自动战斗、挂机、快进下第 4 档均不停顿、不阻塞，改走顶部小条
	XDropFx.reset_runtime()
	XDropFx.test_hold_enabled = true
	var fx := XDropFx.ensure()

	# 自动战斗 auto = true + 4 档
	var bl_auto := XBattleLogic.new()
	bl_auto.setup(1, s)
	bl_auto.auto = true
	XDropFx.battle_begin()
	bl_auto.rare_fx_drops.append(spirit.duplicate())
	await XDropFx.on_battle_victory(self, bl_auto, {"drops": []}, false)
	var auto_rec: Dictionary = XDropFx.history.back() if not XDropFx.history.is_empty() else {}
	check("p2_1_auto_battle_t4_never_holds_uses_ticker",
		not fx._active and fx._ticker_active and bool(auto_rec.get("ticker_only", false)) and not bool(auto_rec.get("held", true)),
		[fx._active, fx._ticker_active, auto_rec])

	# 挂机模式 + 4 档
	XDropFx.reset_runtime()
	var bl_hu := XBattleLogic.new()
	bl_hu.setup(1, s)
	XDropFx.battle_begin()
	bl_hu.rare_fx_drops.append(spirit.duplicate())
	await XDropFx.on_battle_victory(self, bl_hu, {"drops": []}, true)
	var hu_rec: Dictionary = XDropFx.history.back() if not XDropFx.history.is_empty() else {}
	check("p2_1_hangup_t4_never_holds_uses_ticker",
		not fx._active and fx._ticker_active and bool(hu_rec.get("hangup", false)) and bool(hu_rec.get("ticker_only", false)) and not bool(hu_rec.get("held", true)),
		[fx._active, fx._ticker_active, hu_rec])

	# 快进模式 + 4 档（手动非挂机非自动，但在快进中）
	XDropFx.reset_runtime()
	XDropFx.test_fast_forward = true
	var bl_ff := XBattleLogic.new()
	bl_ff.setup(1, s)
	bl_ff.auto = false
	XDropFx.battle_begin()
	bl_ff.rare_fx_drops.append(spirit.duplicate())
	await XDropFx.on_battle_victory(self, bl_ff, {"drops": []}, false)
	var ff_rec: Dictionary = XDropFx.history.back() if not XDropFx.history.is_empty() else {}
	XDropFx.test_fast_forward = false
	check("p2_1_fast_forward_t4_never_holds_uses_ticker",
		not fx._active and fx._ticker_active and bool(ff_rec.get("ticker_only", false)) and not bool(ff_rec.get("held", true)),
		[fx._active, fx._ticker_active, ff_rec])

	# 9. 批量开箱过程不停，全部开完后最多停一次且只展最高档（哪怕出了两件 4 档）＋ P3-3 异常退出兜底
	XDropFx.reset_runtime()
	XDropFx.begin_batch("treasure")
	var sp1 := spirit.duplicate(); sp1["instanceId"] = "xg:9001"
	var sf1 := sifeng_hh.duplicate(); sf1["instanceId"] = "xg:9002"
	var tr1 := tree.duplicate(); tr1["instanceId"] = "xg:9003"
	XDropFx.on_state_gear_gain(s, tr1)
	XDropFx.on_state_gear_gain(s, sp1)
	XDropFx.on_state_gear_gain(s, sf1)
	check("batch_silent_during_run", XDropFx.history.is_empty() and not fx._active)
	XDropFx.end_batch(s)
	check("batch_ends_single_best_hold_once",
		XDropFx.history.size() == 1 and int(XDropFx.history[0].tier) == 4 and int(XDropFx.history[0].count) == 3 and fx._active and fx._tier == 4 and fx._pending_t4_queue.is_empty(),
		[XDropFx.history, fx._active, fx._tier, fx._pending_t4_queue.size()])
	fx.confirm_dismiss()

	# P3-3：abort_batch 清理残留批量态，后续直得不再被吞
	XDropFx.reset_runtime()
	XDropFx.begin_batch("treasure")
	XDropFx.on_state_gear_gain(s, tr1)
	XDropFx.abort_batch("treasure")
	check("p3_3_abort_batch_clears_state", XDropFx._batch_depth == 0 and XDropFx._batch_items.is_empty())
	XDropFx.on_state_gear_gain(s, tr1)
	check("p3_3_direct_gain_works_after_abort", XDropFx._direct_items.size() == 1)

	# 10. 商店抑制防误触
	XDropFx.reset_runtime()
	XDropFx.suppress_push()
	XDropFx.on_state_gear_gain(s, tree)
	XDropFx.suppress_pop()
	check("shop_suppress_blocks_fx", XDropFx.history.is_empty() and XDropFx._direct_items.is_empty())

	# 11. P2-2 第 4 档停住不能被低档顶掉 ＋ P3-1 触摸整次点按吞掉
	XDropFx.reset_runtime()
	fx._start_presentation(4, spirit, [], 0, "craft")
	fx._t = 1.85
	fx._step_audio_cues()
	fx._waiting_input = true
	check("t4_manual_holds_for_input", fx._active and fx._waiting_input)
	var se_names := XDropFx.audio_log.map(func(r): return str(r.se))
	check("t4_audio_cues_played", se_names.has("Wind8") and se_names.has("Ice4") and se_names.has("Saint5") and se_names.has("Bell2"), se_names)
	# 停住期间再来一件 2 档天灾圣诞树：绝不能顶掉第 4 档
	fx._start_presentation(2, tree, [], 0, "direct")
	check("p2_2_t4_hold_not_replaced_by_low_tier",
		fx._active and fx._tier == 4 and XDropFx.item_display_name(fx._item) == "圣冬雪夜灵影" and fx._pending_low_entries.size() == 1,
		[fx._active, fx._tier, XDropFx.item_display_name(fx._item), fx._pending_low_entries.size()])
	# 用真实触摸事件按掉第 4 档，并检验抬起与模拟鼠标事件均被吃掉（P3-1）
	var touch_down := InputEventScreenTouch.new()
	touch_down.pressed = true
	touch_down.position = Vector2(320, 320)
	fx._input(touch_down)
	check("t4_dismisses_on_touch_and_queues_low_ticker",
		not fx._active and fx._ticker_active and fx._ticker_tier == 2 and XDropFx.item_display_name(fx._ticker_item) == "天灾圣诞树",
		[fx._active, fx._ticker_active, fx._ticker_tier, XDropFx.item_display_name(fx._ticker_item)])
	var touch_up := InputEventScreenTouch.new()
	touch_up.pressed = false
	touch_up.position = Vector2(320, 320)
	var vp := get_viewport()
	vp.push_input(touch_up)
	await _frames(1)
	check("p3_1_touch_swallow_window_active_after_t4_dismiss", fx._dismiss_swallow_until_ms > 0)

	# 11b. R2／R3（P2-R1-2／P2-R2-1／P2-R2-2）：
	# - 第 2、3 档跳过仅在手动战斗胜利（battle_victory）且到可跳时刻后生效；
	# - 地图、菜单、仓库、开箱、合成等非 battle_victory 来源一律不拦任何输入，让它自己播完；
	# - ESC 永远归下层（即使在 battle_victory 第 2、3 档到可跳时刻也不拦 ESC）；
	# - 触屏模拟鼠标下第 2、3 档吃净模拟鼠标左键＋同指触屏按下那一对事件，不开 180ms 窗口，后续新按压正常透传；
	# - 第 4 档行为不变（含 180ms 尾事件吞吐）。
	var probe := _InputProbe.new()
	add_child(probe)
	await _frames(1)

	# 11b-1) 第 2 档（battle_victory）：未到 0.25s 时，ESC 和 ENTER 均透传给下层，不跳过
	XDropFx.reset_runtime()
	probe.reset()
	fx._start_presentation(2, tree, [], 0, "battle_victory")
	fx._t = 0.05
	var ev_esc := InputEventKey.new()
	ev_esc.keycode = KEY_ESCAPE
	ev_esc.pressed = true
	vp.push_input(ev_esc)
	var ev_enter := InputEventKey.new()
	ev_enter.keycode = KEY_ENTER
	ev_enter.pressed = true
	vp.push_input(ev_enter)
	await _frames(1)
	check("r2_2_t2_before_skip_time_no_intercept", fx._active and fx._tier == 2 and probe.keys.has(KEY_ESCAPE) and probe.keys.has(KEY_ENTER),
		[fx._active, fx._tier, probe.keys])

	# 11b-2) 第 2 档（battle_victory）：到 0.25s 后，方向键与 ESC 永远归下层（不跳过、不拦截）；按 ENTER 立刻跳过并只吃掉这一次
	probe.reset()
	fx._t = 0.30
	var ev_right := InputEventKey.new()
	ev_right.keycode = KEY_RIGHT
	ev_right.pressed = true
	vp.push_input(ev_right)
	var ev_esc_late := InputEventKey.new()
	ev_esc_late.keycode = KEY_ESCAPE
	ev_esc_late.pressed = true
	Input.parse_input_event(ev_esc_late)
	await _frames(1)
	var non_skip_passed := fx._active and probe.keys.has(KEY_RIGHT) and probe.input_keys.has(KEY_ESCAPE) and probe.keys.has(KEY_ESCAPE)
	probe.reset()
	var ev_enter2 := InputEventKey.new()
	ev_enter2.keycode = KEY_ENTER
	ev_enter2.pressed = true
	vp.push_input(ev_enter2)
	await _frames(1)
	check("r3_t2_victory_esc_passes_and_accept_skips_once",
		non_skip_passed and not fx._active and not probe.keys.has(KEY_ENTER) and fx._dismiss_swallow_until_ms == 0,
		[non_skip_passed, fx._active, probe.input_keys, probe.keys, fx._dismiss_swallow_until_ms])

	# 11b-3) 第 3 档（battle_victory）：到 0.40s 后 ESC 依然归下层；未到 0.40s 不拦点屏
	XDropFx.reset_runtime()
	probe.reset()
	fx._start_presentation(3, white_horse, [], 0, "battle_victory")
	fx._t = 0.10
	var t3_early := InputEventScreenTouch.new()
	t3_early.pressed = true
	t3_early.position = Vector2(200, 200)
	vp.push_input(t3_early)
	await _frames(1)
	var t3_early_ok := fx._active and probe.touch_downs == 1
	probe.reset()
	fx._t = 0.50
	var ev_esc_t3 := InputEventKey.new()
	ev_esc_t3.keycode = KEY_ESCAPE
	ev_esc_t3.pressed = true
	Input.parse_input_event(ev_esc_t3)
	await _frames(1)
	check("r3_t3_victory_early_touch_and_late_esc_pass_through",
		t3_early_ok and fx._active and probe.input_keys.has(KEY_ESCAPE) and probe.keys.has(KEY_ESCAPE),
		[t3_early_ok, fx._active, probe.input_keys, probe.keys])
	fx.debug_clear()

	# 11b-4) R3（P2-R2-1）：非 battle_victory 来源（direct／treasure／craft）拿到第 2、3 档，一律不拦任何输入，自己播完
	var non_victory_ok := true
	var non_victory_detail := []
	for nv_case in [[2, tree, "direct"], [3, white_horse, "direct"], [2, tree, "treasure"], [3, white_horse, "craft"]]:
		XDropFx.reset_runtime()
		probe.reset()
		fx._start_presentation(int(nv_case[0]), nv_case[1], [], 0, str(nv_case[2]))
		fx._t = 0.60  # 超过 0.25s／0.40s
		var nv_esc := InputEventKey.new()
		nv_esc.keycode = KEY_ESCAPE
		nv_esc.pressed = true
		Input.parse_input_event(nv_esc)
		var nv_ent := InputEventKey.new()
		nv_ent.keycode = KEY_ENTER
		nv_ent.pressed = true
		Input.parse_input_event(nv_ent)
		var nv_mb := InputEventMouseButton.new()
		nv_mb.button_index = MOUSE_BUTTON_LEFT
		nv_mb.pressed = true
		nv_mb.position = Vector2(240, 240)
		Input.parse_input_event(nv_mb)
		var nv_st := InputEventScreenTouch.new()
		nv_st.index = 0
		nv_st.pressed = true
		nv_st.position = Vector2(240, 240)
		Input.parse_input_event(nv_st)
		var nv_st_up := InputEventScreenTouch.new()
		nv_st_up.index = 0
		nv_st_up.pressed = false
		nv_st_up.position = Vector2(240, 240)
		Input.parse_input_event(nv_st_up)
		await _frames(1)
		var case_ok := fx._active and not fx.is_processing_input() \
			and probe.input_keys.has(KEY_ESCAPE) and probe.input_keys.has(KEY_ENTER) \
			and probe.input_real_mouse_downs >= 1 and probe.input_touch_downs >= 1
		if not case_ok:
			non_victory_ok = false
			non_victory_detail.append([nv_case[0], nv_case[2], fx._active, fx.is_processing_input(), probe.input_keys, probe.input_real_mouse_downs, probe.input_touch_downs])
	check("r3_t23_non_victory_never_intercepts_any_input", non_victory_ok, non_victory_detail)
	fx.debug_clear()

	# 11b-5) R3（P2-R2-1）：真实复现 xiyou_gear_search 的 escape_closes 场景（先 gain_gear 拿到神话装备触发第 3 档，超过 0.40s 后按 ESC 关检索面板）
	XDropFx.reset_runtime()
	XGearSearch.reset_session()
	var gs_state := XState.new_game(3, 1, [8, 9, 10])
	gs_state.gear.clear()
	gs_state.gain_gear("armor", 4483, 1)  # 第 3 档白马·洪荒 → _queue_direct → direct 演出
	var gs_page := XItemScene.new()
	add_child(gs_page)
	await _frames(2)
	# 推进直接入包合并窗口，确保第 3 档演出已经启动并超过 0.40s
	if not XDropFx._direct_items.is_empty():
		XDropFx._direct_timer = 0.0
		fx._process(0.016)
	fx._t = 0.65
	var gs_fx_running := fx._active and fx._tier == 3 and fx._source == "direct"
	gs_page.open_search()
	await _frames(2)
	var gs_opened := gs_page.search_panel != null
	var gs_esc := InputEventKey.new()
	gs_esc.keycode = KEY_ESCAPE
	gs_esc.pressed = true
	Input.parse_input_event(gs_esc)
	await _frames(2)
	check("r3_escape_closes_gear_search_during_direct_t3",
		gs_fx_running and gs_opened and gs_page.search_panel == null and fx._active,
		[gs_fx_running, gs_opened, gs_page.search_panel == null, fx._active])
	gs_page.queue_free()
	await _frames(2)
	fx.debug_clear()
	XState.current = s

	# 11b-6) R3（P2-R2-2）：开启触屏模拟鼠标下，通过 Input.parse_input_event 发送真实点按，逐档检测第 2、3、4 档漏事件探针
	var prev_emu := bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true))
	ProjectSettings.set_setting("input_devices/pointing/emulate_mouse_from_touch", true)
	Input.set_emulate_mouse_from_touch(true)

	# 第 2 档（battle_victory）：真实点按跳过时，模拟鼠标左键＋index 0 触屏按下这一对都吃干净（下层 _input 均收 0），不开 180ms 窗口，后续第二次新点按正常透传
	XDropFx.reset_runtime()
	probe.reset()
	fx._start_presentation(2, tree, [], 0, "battle_victory")
	fx._t = 0.35
	var emu_t2_down := InputEventScreenTouch.new()
	emu_t2_down.index = 0
	emu_t2_down.pressed = true
	emu_t2_down.position = Vector2(260, 260)
	Input.parse_input_event(emu_t2_down)
	Input.flush_buffered_events()
	var t2_pair_detail := [fx._active, fx._dismiss_swallow_until_ms, fx._has_t23_pair_swallow(), probe.input_emu_mouse_downs, probe.input_touch_downs, probe.emu_mouse_downs, probe.touch_downs]
	var t2_pair_clean := (not fx._active) and fx._dismiss_swallow_until_ms == 0 and (not fx._has_t23_pair_swallow()) \
		and probe.input_emu_mouse_downs == 0 and probe.input_touch_downs == 0 \
		and probe.emu_mouse_downs == 0 and probe.touch_downs == 0
	var emu_t2_up := InputEventScreenTouch.new()
	emu_t2_up.index = 0
	emu_t2_up.pressed = false
	emu_t2_up.position = Vector2(260, 260)
	Input.parse_input_event(emu_t2_up)
	Input.flush_buffered_events()
	await _frames(1)
	# 第二次新点按必须 100% 透传给下层（验证没开 180ms 吞吐也没有残留拦截）
	probe.reset()
	var emu_t2_next := InputEventScreenTouch.new()
	emu_t2_next.index = 0
	emu_t2_next.pressed = true
	emu_t2_next.position = Vector2(260, 260)
	Input.parse_input_event(emu_t2_next)
	var emu_t2_next_up := InputEventScreenTouch.new()
	emu_t2_next_up.index = 0
	emu_t2_next_up.pressed = false
	emu_t2_next_up.position = Vector2(260, 260)
	Input.parse_input_event(emu_t2_next_up)
	Input.flush_buffered_events()
	await _frames(1)
	check("r3_emulated_touch_t2_eats_pair_cleanly_and_passes_next_tap",
		t2_pair_clean and probe.input_emu_mouse_downs == 1 and probe.input_touch_downs == 1,
		[t2_pair_clean, t2_pair_detail, probe.input_emu_mouse_downs, probe.input_touch_downs, fx._dismiss_swallow_until_ms])

	# 第 3 档（battle_victory）：同上，真实点按跳过吃净模拟鼠标左键＋index 0 触屏按下，不开 180ms 窗口，后续第二次新点按正常透传
	XDropFx.reset_runtime()
	probe.reset()
	fx._start_presentation(3, white_horse, [], 0, "battle_victory")
	fx._t = 0.50
	var emu_t3_down := InputEventScreenTouch.new()
	emu_t3_down.index = 0
	emu_t3_down.pressed = true
	emu_t3_down.position = Vector2(280, 280)
	Input.parse_input_event(emu_t3_down)
	Input.flush_buffered_events()
	var t3_pair_detail := [fx._active, fx._dismiss_swallow_until_ms, fx._has_t23_pair_swallow(), probe.input_emu_mouse_downs, probe.input_touch_downs, probe.emu_mouse_downs, probe.touch_downs]
	var t3_pair_clean := (not fx._active) and fx._dismiss_swallow_until_ms == 0 and (not fx._has_t23_pair_swallow()) \
		and probe.input_emu_mouse_downs == 0 and probe.input_touch_downs == 0 \
		and probe.emu_mouse_downs == 0 and probe.touch_downs == 0
	var emu_t3_up := InputEventScreenTouch.new()
	emu_t3_up.index = 0
	emu_t3_up.pressed = false
	emu_t3_up.position = Vector2(280, 280)
	Input.parse_input_event(emu_t3_up)
	Input.flush_buffered_events()
	await _frames(1)
	probe.reset()
	var emu_t3_next := InputEventScreenTouch.new()
	emu_t3_next.index = 0
	emu_t3_next.pressed = true
	emu_t3_next.position = Vector2(280, 280)
	Input.parse_input_event(emu_t3_next)
	var emu_t3_next_up := InputEventScreenTouch.new()
	emu_t3_next_up.index = 0
	emu_t3_next_up.pressed = false
	emu_t3_next_up.position = Vector2(280, 280)
	Input.parse_input_event(emu_t3_next_up)
	Input.flush_buffered_events()
	await _frames(1)
	check("r3_emulated_touch_t3_eats_pair_cleanly_and_passes_next_tap",
		t3_pair_clean and probe.input_emu_mouse_downs == 1 and probe.input_touch_downs == 1,
		[t3_pair_clean, t3_pair_detail, probe.input_emu_mouse_downs, probe.input_touch_downs, fx._dismiss_swallow_until_ms])

	# 第 4 档（行为不变）：开启触屏模拟鼠标下，点按与抬起均被 180ms 吞吐吃净，下层 _input 和 _unhandled_input 全 0
	XDropFx.reset_runtime()
	probe.reset()
	fx._start_presentation(4, spirit, [], 0, "craft")
	fx._t = 1.85
	var emu_t4_down := InputEventScreenTouch.new()
	emu_t4_down.index = 0
	emu_t4_down.pressed = true
	emu_t4_down.position = Vector2(300, 300)
	Input.parse_input_event(emu_t4_down)
	await _frames(1)
	var emu_t4_up := InputEventScreenTouch.new()
	emu_t4_up.index = 0
	emu_t4_up.pressed = false
	emu_t4_up.position = Vector2(300, 300)
	Input.parse_input_event(emu_t4_up)
	await _frames(1)
	check("r3_emulated_touch_t4_unchanged_swallows_down_and_up",
		not fx._active and fx._dismiss_swallow_until_ms > 0 \
		and probe.input_emu_mouse_downs == 0 and probe.input_touch_downs == 0 and probe.input_touch_ups == 0 \
		and probe.emu_mouse_downs == 0 and probe.touch_downs == 0 and probe.touch_ups == 0,
		[fx._active, fx._dismiss_swallow_until_ms, probe.input_emu_mouse_downs, probe.input_touch_downs, probe.input_touch_ups])

	# 11b-7) R3（P2-R2-2）：挂载真实 XTouchControls，开启触屏模拟鼠标，点在虚拟确定键上跳过第 2／3／4 档，确认虚拟键不误触（_touches 恒空、不发 ui_accept）
	var prev_tc_path := XTouchControls.SETTINGS_PATH
	var prev_tc_inst := XTouchControls.instance
	var tmp_tc_path := "user://test_drop_fx_touch_%d.json" % Time.get_ticks_usec()
	XTouchControls.SETTINGS_PATH = tmp_tc_path
	var tc := XTouchControls.new()
	add_child(tc)
	await _frames(1)
	var ok_pos: Vector2 = (tc.rects.get("ok", Rect2(1030, 520, 120, 120)) as Rect2).get_center()
	var tc_ok := tc.hit(ok_pos) == "ok"
	var tc_detail := [tc_ok, ok_pos, tc.hit(ok_pos)]
	for tc_case in [[2, tree, 0.35, "battle_victory"], [3, white_horse, 0.50, "battle_victory"], [4, spirit, 1.85, "battle_victory"]]:
		XDropFx.reset_runtime()
		tc.release_all()
		probe.reset()
		fx._start_presentation(int(tc_case[0]), tc_case[1], [], 0, str(tc_case[3]))
		fx._t = float(tc_case[2])
		var tap_down := InputEventScreenTouch.new()
		tap_down.index = 0
		tap_down.pressed = true
		tap_down.position = ok_pos
		Input.parse_input_event(tap_down)
		Input.flush_buffered_events()
		var after_down_ok := (not fx._active) and tc._touches.is_empty() and probe.input_actions.is_empty()
		var tap_up := InputEventScreenTouch.new()
		tap_up.index = 0
		tap_up.pressed = false
		tap_up.position = ok_pos
		Input.parse_input_event(tap_up)
		Input.flush_buffered_events()
		await _frames(1)
		if not (after_down_ok and tc._touches.is_empty() and probe.input_actions.is_empty()):
			tc_ok = false
			tc_detail.append([tc_case[0], fx._active, tc._touches.duplicate(), probe.input_actions.duplicate()])
	check("r3_emulated_touch_never_leaks_to_virtual_ok_button_t234", tc_ok, tc_detail)
	tc.release_all()
	tc.queue_free()
	await _frames(1)
	XTouchControls.SETTINGS_PATH = prev_tc_path
	XTouchControls.instance = prev_tc_inst
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_tc_path))

	ProjectSettings.set_setting("input_devices/pointing/emulate_mouse_from_touch", prev_emu)
	Input.set_emulate_mouse_from_touch(prev_emu)
	probe.queue_free()

	# 12. P2-3 BGM 压低后必须恢复专项（单次／连续两次／回升半路再来／中途退出／切场景）
	await _frames(2)  # 避开前段全表扫描的大帧 delta 提前扣掉计时器
	XDropFx.reset_runtime()
	XConfig.set_volume("bgmVolume", 40)
	XAudio.ensure_buses()
	var bgm_idx := AudioServer.get_bus_index(XAudio.bus("BGM"))
	var base_db := XDropFx._bgm_config_db()
	AudioServer.set_bus_volume_db(bgm_idx, base_db)

	# 12a) 连续两次第 4 档：压低后仍为 base - 12，不叠减到 base - 24；恢复后精确回到 base
	fx._start_presentation(4, spirit, [], 0, "craft")
	var duck1 := AudioServer.get_bus_volume_db(bgm_idx)
	fx.confirm_dismiss()
	# 模拟 0.2 秒回升半路（-15.8 dB）紧接着又触发第 4 档
	AudioServer.set_bus_volume_db(bgm_idx, base_db - 7.8)
	fx._start_presentation(4, elem_king, [], 0, "craft")
	var duck2 := AudioServer.get_bus_volume_db(bgm_idx)
	check("p2_3_bgm_duck_never_compounds_on_mid_restore",
		absf(duck1 - (base_db - 12.0)) < 0.05 and absf(duck2 - (base_db - 12.0)) < 0.05,
		[base_db, duck1, duck2])
	# 按掉后等待完整 0.60s 平滑回升结束，应精确回到 base_db（不卡在半路）
	fx.confirm_dismiss()
	var restore_wait_t0 := Time.get_ticks_msec()
	while XDropFx._bgm_restoring and Time.get_ticks_msec() - restore_wait_t0 < 1500:
		await get_tree().process_frame
	var after_smooth := AudioServer.get_bus_volume_db(bgm_idx)
	check("p2_3_bgm_restores_exact_after_consecutive_t4", not XDropFx._bgm_restoring and absf(after_smooth - base_db) < 0.05, [base_db, after_smooth, XDropFx._bgm_restoring])

	# 12b) 压低中途直接退出战斗清理（battle_end_cleanup）：立即恢复
	fx._start_presentation(4, spirit, [], 0, "battle_victory")
	XDropFx.battle_end_cleanup()
	var after_battle_exit := AudioServer.get_bus_volume_db(bgm_idx)
	fx.debug_clear()
	check("p2_3_bgm_restores_on_battle_exit", absf(after_battle_exit - base_db) < 0.05, [base_db, after_battle_exit])

	# 12c) 回升半路切场景：_process 检测到 current_scene 变化立即恢复
	fx._start_presentation(4, spirit, [], 0, "direct")
	fx.confirm_dismiss()
	AudioServer.set_bus_volume_db(bgm_idx, base_db - 6.0)
	fx._last_scene_id = -999999  # 模拟切场景
	fx._process(0.016)
	var after_scene_switch := AudioServer.get_bus_volume_db(bgm_idx)
	check("p2_3_bgm_restores_on_scene_switch", absf(after_scene_switch - base_db) < 0.05, [base_db, after_scene_switch])

	# 12d) 节点退出场景树（中途退出）：立即恢复
	fx._start_presentation(4, spirit, [], 0, "direct")
	fx._exit_tree()
	var after_exit_tree := AudioServer.get_bus_volume_db(bgm_idx)
	fx.debug_clear()
	check("p2_3_bgm_restores_on_exit_tree", absf(after_exit_tree - base_db) < 0.05, [base_db, after_exit_tree])
	XDropFx.test_hold_enabled = false

	# 13. P3-2 图标 32x32 缓存命中检查
	XDropFx._icon_img_cache.clear()
	var test_icon_idx := int(tree.get("iconIndex", 1))
	fx.stage.prepare_item(tree, [], false)
	check("p3_2_icon_image_cached", XDropFx._icon_img_cache.has(test_icon_idx), test_icon_idx)

	# 14. 设置项、持久化、导出导入、手机粒子减半
	var opt := XOptionsScene.new()
	add_child(opt)
	await _frames(2)
	var idx := opt.symbols().find(XDropFx.CONFIG_KEY)
	check("options_has_rare_drop_fx", idx >= 0 and opt.status_text(idx) == "完整", [idx, opt.symbols()])
	opt.index = idx
	opt.ok()
	check("options_cycles_to_soft", XConfig.rare_drop_fx_mode() == 1 and opt.status_text(idx) == "柔和去闪")
	opt._side(true)
	check("options_right_to_banner", XConfig.rare_drop_fx_mode() == 2 and opt.status_text(idx) == "仅横幅")
	opt._side(true)
	check("options_right_to_off", XConfig.rare_drop_fx_mode() == 3 and opt.status_text(idx) == "关")
	opt.ok()
	check("options_wraps_to_full", XConfig.rare_drop_fx_mode() == 0 and opt.status_text(idx) == "完整")
	opt.queue_free()

	XConfig.set_rare_drop_fx_mode(1)
	var exported := XConfigTransfer.export_text()
	XConfig.set_rare_drop_fx_mode(0)
	var imp := XConfigTransfer.apply(exported)
	check("config_transfer_roundtrip", bool(imp.ok) and XConfig.rare_drop_fx_mode() == 1, [imp, XConfig.rare_drop_fx_mode()])
	XConfig.set_rare_drop_fx_mode(0)

	var q_orig := XConfig.quality()
	var q_low := q_orig.duplicate()
	q_low["low"] = true
	XConfig.set_quality(q_low)
	check("mobile_low_quality_halves_particles", XDropFx.reduced_particles())
	XConfig.set_quality(q_orig)

	# 清理全局单例状态
	if is_instance_valid(fx):
		fx.debug_clear()
	XDropFx.reset_runtime()
	_finish()


## 16:9（1280x720）、20:9（1600x720）、手机竖屏（720x1280）各档与挂机小条真渲染截图
func _run_screenshots() -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var bg := Control.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t1 := TextureRect.new()
	t1.texture = load("res://modes/xiyou/generated/img/battlebacks1/Castle2.png") as Texture2D
	t1.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t1.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t1.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var t2 := TextureRect.new()
	t2.texture = load("res://modes/xiyou/generated/img/battlebacks2/Castle2.png") as Texture2D
	t2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t2.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.add_child(t1)
	bg.add_child(t2)
	add_child(bg)

	var fx := XDropFx.ensure()
	var items := {
		1: {"kind": "armor", "base": XXmas.ARMOR_MOUNT_ELK, "id": XXmas.ARMOR_MOUNT_ELK, "etypeId": 16, "name": "圣冬麋鹿", "iconIndex": XXmasGear.ICON_BASE + 32},
		2: {"kind": "weapon", "base": XXmas.WEAPON_TREE, "id": XXmas.WEAPON_TREE, "etypeId": 1, "wtypeId": 3, "name": "天灾圣诞树", "iconIndex": XXmasGear.ICON_BASE + 1},
		3: {"kind": "armor", "base": 4483, "id": 4483, "etypeId": 16, "name": "白马·洪荒", "iconIndex": int(XDB.rec("Armors", 4483).get("iconIndex", 1))},
		4: {"kind": "armor", "base": XXmas.ARMOR_MOUNT_SPIRIT, "id": XXmas.ARMOR_MOUNT_SPIRIT, "etypeId": 16, "name": "圣冬雪夜灵影", "iconIndex": XXmasGear.ICON_BASE + 35},
	}

	var ratios := [
		["16x9", Vector2i(1280, 720), false],
		["20x9", Vector2i(1600, 720), false],
		["portrait", Vector2i(720, 1280), true],
	]
	var shots := [
		["t1", 1, 0.36, false],
		["t2", 2, 0.78, false],
		["t3", 3, 1.12, false],
		["t4", 4, 2.25, false],
		["hangup", 4, 0.52, true],
	]

	for rinfo in ratios:
		var rname: String = rinfo[0]
		var rsz: Vector2i = rinfo[1]
		XDropFx.force_mobile_particles = bool(rinfo[2])
		get_window().size = rsz
		get_window().content_scale_size = rsz
		await _frames(4)
		for sh in shots:
			var sname: String = sh[0]
			var tier: int = sh[1]
			var ts: float = sh[2]
			var hu: bool = sh[3]
			var extras := [items[2], items[1]] if (tier == 3 and rname == "16x9") else []
			fx.debug_seek(tier, items[tier], ts, extras, hu, 0)
			await _frames(3)
			await RenderingServer.frame_post_draw
			var fname := "%s_%s.png" % [rname, sname]
			var err := get_viewport().get_texture().get_image().save_png(out_dir.path_join(fname))
			check("shot_" + fname, err == OK)

	XDropFx.force_mobile_particles = false
	fx.debug_clear()


func _finish() -> void:
	var players: Array = get_tree().root.find_children("*", "AudioStreamPlayer", true, false)
	players.append_array(XSound._players)
	for sp in players:
		if is_instance_valid(sp):
			(sp as AudioStreamPlayer).stop()
			(sp as AudioStreamPlayer).stream = null
	var passed := 0
	for r in results:
		if r.passed:
			passed += 1
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


class _InputProbe extends Node:
	var input_keys: Array = []
	var input_actions: Array = []
	var input_touch_downs := 0
	var input_touch_ups := 0
	var input_emu_mouse_downs := 0
	var input_real_mouse_downs := 0
	var keys: Array = []
	var touch_downs := 0
	var touch_ups := 0
	var emu_mouse_downs := 0
	var real_mouse_downs := 0

	func reset() -> void:
		input_keys.clear()
		input_actions.clear()
		input_touch_downs = 0
		input_touch_ups = 0
		input_emu_mouse_downs = 0
		input_real_mouse_downs = 0
		keys.clear()
		touch_downs = 0
		touch_ups = 0
		emu_mouse_downs = 0
		real_mouse_downs = 0

	func _input(event: InputEvent) -> void:
		if event is InputEventAction and (event as InputEventAction).pressed:
			input_actions.append((event as InputEventAction).action)
		elif event is InputEventKey and (event as InputEventKey).pressed:
			input_keys.append((event as InputEventKey).keycode)
		elif event is InputEventScreenTouch:
			if (event as InputEventScreenTouch).pressed:
				input_touch_downs += 1
			else:
				input_touch_ups += 1
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				input_emu_mouse_downs += 1
			else:
				input_real_mouse_downs += 1

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and (event as InputEventKey).pressed:
			keys.append((event as InputEventKey).keycode)
		elif event is InputEventScreenTouch:
			if (event as InputEventScreenTouch).pressed:
				touch_downs += 1
			else:
				touch_ups += 1
		elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			if event.device == InputEvent.DEVICE_ID_EMULATION:
				emu_mouse_downs += 1
			else:
				real_mouse_downs += 1
