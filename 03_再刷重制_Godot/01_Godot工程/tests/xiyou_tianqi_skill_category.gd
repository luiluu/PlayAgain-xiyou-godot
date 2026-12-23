extends Node
## T893 技能类别数据层专项（XTianqiSkillCategory）：
## 1. 七类从 skill_categories.json 读出，名称、角标、颜色、提示齐全且不为空；
## 2. 155 人归并表全量技能号映射无遗漏，A 类 12 招改类后与 XTianqiSkillLevel.type_of 一致；
## 3. 觉醒前后／分路 8 组按技能号独立读类别；
## 4. 表外 284 个主动招（角色缺漏 30、装备主动 58、通用书 196）能读到类别，且不进词条池；
## 5. 合成标签 tag_parts（伤害招 3～4 项、治疗/复活/辅助不写伤害与元素、混合伤写「物理/魔法」、真实伤写「真实」）；
## 6. 启封门控与西游档隔离。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL_NOW ", name, " ", JSON.stringify(detail).left(600))


func _actor(id: int) -> XActor:
	var a := XActor.new()
	a.actor_id = id
	return a


func _run() -> void:
	kit = Kit.new("xiyou_tianqi_skill_category")
	var s := XTianqi.start_new_game(3, "jianxian", [1, 2, 14, 181, 182])
	XTianqi.take_pending()
	for aid in [1, 2, 14, 181, 182]:
		XTianqi._joining = true
		s.add_actor(aid)
		XTianqi._joining = false
	XState._become_current(s)

	_check_seven_categories()
	_check_all_155_actors()
	_check_a_class_12_and_forks()
	_check_extra_skills_and_affix_isolation()
	_check_battle_unification(s)
	_check_tag_parts(s)
	await _check_ui_and_cards(s)
	_check_text_sync(s)
	await _check_xiyou_isolation(s)

	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_skill_category", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _check_seven_categories() -> void:
	var ord := XTianqiSkillCategory.order()
	_check("seven_order", ord == ["basic", "fanji", "xuanji", "tianji", "heal", "revive", "support"], ord)
	var names := ord.map(func(k): return XTianqiSkillCategory.display_name(k))
	_check("seven_names", names == ["普攻", "凡技", "玄技", "天技", "治疗", "复活", "辅助"], names)
	var badges := ord.map(func(k): return XTianqiSkillCategory.badge(k))
	var uniq_b := {}
	for b in badges:
		uniq_b[b] = true
	_check("seven_unique_badges", uniq_b.size() == 7 and not badges.has(""), badges)
	var tips_ok := ord.all(func(k): return XTianqiSkillCategory.tip(k).length() >= 8)
	_check("seven_tips", tips_ok, ord.map(func(k): return XTianqiSkillCategory.tip(k)))
	_check("internal_map",
		XTianqiSkillCategory.display_name("常规·单体") == "凡技"
		and XTianqiSkillCategory.display_name("常规·全体") == "凡技"
		and XTianqiSkillCategory.display_name("常规·多段或随机") == "凡技"
		and XTianqiSkillCategory.display_name("爆发") == "玄技"
		and XTianqiSkillCategory.display_name("大招") == "天技"
		and XTianqiSkillCategory.display_name("功能") == "辅助"
		and XTianqiSkillCategory.display_name("普攻") == "普攻"
		and XTianqiSkillCategory.display_name("治疗") == "治疗"
		and XTianqiSkillCategory.display_name("复活") == "复活", null)
	_check("carry_and_runeword_labels",
		XTianqiSkillCategory.carry_label() == "凡技或普攻"
		and XTianqiSkillCategory.runeword_kind_name("normal") == "凡技／玄技"
		and XTianqiSkillCategory.runeword_kind_name("ult") == "天技", null)


func _check_all_155_actors() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH))
	var bad := []
	var count := 0
	for a_str in d.actors:
		var a := _actor(int(a_str))
		for sid in d.actors[a_str].attack:
			count += 1
			if XTianqiSkillCategory.category_of(a, int(sid)) != "basic":
				bad.append([a_str, sid, "basic"])
		for g in d.actors[a_str].groups:
			for sid in g.ids:
				count += 1
				var k := XTianqiSkillCategory.category_of(a, int(sid))
				var want := XTianqiSkillCategory.key_of(XTianqiSkillLevel.type_of(a, int(sid)))
				if k == "" or k != want:
					bad.append([a_str, sid, k, want])
	_check("all_155_actors_mapped", bad.is_empty() and count >= 1000, {"count": count, "bad": bad.slice(0, 10)})


func _check_a_class_12_and_forks() -> void:
	var cases := [
		[14, 322, "xuanji"], [149, 9964, "xuanji"], [149, 9965, "xuanji"], [149, 9966, "xuanji"], [149, 9967, "xuanji"],
		[174, 10271, "xuanji"], [176, 10318, "xuanji"],
		[33, 5434, "tianji"], [168, 10146, "tianji"],
		[119, 5613, "support"], [123, 6034, "support"], [123, 6035, "support"],
		# 觉醒前后／分路不同
		[181, 11502, "fanji"], [181, 11508, "fanji"], [181, 11519, "xuanji"],
		[181, 11503, "support"], [181, 11509, "support"], [181, 11520, "xuanji"],
		[29, 560, "fanji"], [29, 4917, "xuanji"],
		[88, 5889, "xuanji"], [88, 5890, "tianji"],
		[32, 1699, "xuanji"], [32, 6913, "tianji"],
		[156, 10035, "fanji"], [156, 10558, "xuanji"],
		[67, 2377, "fanji"], [67, 2384, "heal"], [67, 2385, "heal"],
	]
	var bad := []
	for c in cases:
		var got := XTianqiSkillCategory.category_of(_actor(c[0]), c[1])
		if got != c[2]:
			bad.append([c, got])
	_check("a_class_12_and_forks", bad.is_empty(), bad)


func _check_extra_skills_and_affix_isolation() -> void:
	# 角色缺漏主动招、装备主动招、通用书主动招均能读出类别
	var samples := [
		[167, 10127, "support"], [171, 10212, "support"], [174, 10273, "support"],
		[176, 10302, "support"], [177, 10334, "support"], [177, 10364, "support"],
		[123, 6044, "tianji"], [123, 6045, "tianji"], [56, 5496, "support"],
		[1, 345, "xuanji"], [1, 499, "revive"], [1, 546, "heal"], [1, 10777, "support"],
		[1, 115, "fanji"], [1, 2826, "xuanji"], [1, 6160, "tianji"], [1, 7165, "revive"], [1, 7163, "heal"],
	]
	var bad := []
	for c in samples:
		var a := _actor(c[0])
		var got := XTianqiSkillCategory.category_of(a, c[1])
		if got != c[2]:
			bad.append([c, got])
		# 确认不进 XTianqiSkillLevel.type_of（不污染 13 级效果）
		if XTianqiSkillLevel.type_of(a, c[1]) != "":
			bad.append(["leaked_into_level", c[1]])
	_check("extra_skills_resolve_and_isolated", bad.is_empty(), bad)
	# 确认渡鸦 10127、通用书、装备招不进词条池
	var p167 := XTianqiSkillAffix.pool(167)
	var p1 := XTianqiSkillAffix.pool(1)
	var leaked := p167.any(func(x): return int(x[0]) == 10127) or p1.any(func(x): return int(x[0]) in [345, 2826, 6160])
	_check("extra_not_in_affix_pool", not leaked, null)


func _check_battle_unification(s: XState) -> void:
	# 1. 符文之语 matches_skill 统一走 XTianqiSkillCategory：
	#    - 通用书凡技(115)、玄技(2826) -> normal；通用书天技(6160) -> ult
	#    - A 类改天技 5434/10146 -> ult（不再是 normal）
	#    - 招牌招 3635 善恶有报 -> normal；芙空 11502/11519 -> normal、11511 -> ult、11501 -> basic
	#    - 追加招 533 / 10486 / 10780 不误算 normal/ult；复活 313 / 辅助 2516 不误算 heal
	var a1 := s.actor(1)
	var a33 := _actor(33)
	var a168 := _actor(168)
	var a181 := s.actor(181)
	var a8 := _actor(8)
	_check("rw_general_books",
		XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 115), a1)
		and XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 2826), a1)
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 6160), a1)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 6160), a1), null)
	_check("rw_a_class_ult",
		XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 5434), a33)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 5434), a33)
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 10146), a168)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 10146), a168), null)
	_check("rw_fukong_and_signature",
		XTianqiRunewords.matches_skill("basic", XDB.rec("Skills", 11501), a181)
		and XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 11502), a181)
		and XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 11519), a181)
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 11511), a181)
		and XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 3635), a8), null)
	_check("rw_no_followup_or_revive_leak",
		not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 533), _actor(24))
		and not XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 10486), _actor(147))
		and not XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 10780), a168)
		and not XTianqiRunewords.matches_skill("heal", XDB.rec("Skills", 313), _actor(2))
		and not XTianqiRunewords.matches_skill("heal", XDB.rec("Skills", 2516), _actor(71)), null)
	_check("rw_stat_kind_names",
		XTianqiRunewords.stat_kind_name("normal") == "凡技／玄技"
		and XTianqiRunewords.stat_kind_name("ult") == "天技"
		and XTianqiRunewords.stat_kind_name("basic") == "普攻", null)
	# 2. 13 级极限加伤（原余势）在启封下认通用书凡技（115 瞄准射击），不认通用书玄技（2826 斩天拔剑术）
	var was_lv := XTianqiSkillLevel.ENABLED
	var was_pk := XTianqiSkillPeak.ENABLED
	XTianqiSkillLevel.ENABLED = true
	XTianqiSkillPeak.ENABLED = true
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("0000000000000893"))
	var hero = lg.actors[0]
	var st := XTianqiSkillPeak._store(lg)
	st.carry[hero] = 0.40
	var m_gb_fanji := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 115), hero, {"tianqi_logic": lg, "preview": true})
	var m_gb_xuanji := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 2826), hero, {"tianqi_logic": lg, "preview": true})
	XTianqiSkillPeak.begin(lg, hero, XDB.rec("Skills", 115), true)
	var consumed := not (st.carry as Dictionary).has(hero)
	XTianqiSkillPeak.end(lg, hero)
	_check("peak_carry_recognizes_general_book_fanji",
		absf(m_gb_fanji - 1.40) < 0.001 and absf(m_gb_xuanji - 1.0) < 0.001 and consumed,
		[m_gb_fanji, m_gb_xuanji, consumed])
	XTianqiSkillLevel.ENABLED = was_lv
	XTianqiSkillPeak.ENABLED = was_pk


func _check_tag_parts(s: XState) -> void:
	var a1 := s.actor(1)  # 狗逍遥
	var a2 := s.actor(2)  # 绿司机
	var t_101 := XTianqiSkillCategory.tag_parts(a1, XDB.rec("Skills", 101))  # 御剑术
	_check("tag_fanji_phys", t_101.get("key") == "fanji" and t_101.get("scope") == "单体" and t_101.get("damage_type") == "物理" and str(t_101.get("line")).begins_with("凡技 · 单体 · 物理"), t_101)
	var t_504 := XTianqiSkillCategory.tag_parts(a2, XDB.rec("Skills", 504))  # 绿光普照
	_check("tag_xuanji_magic_elem", t_504.get("key") == "xuanji" and t_504.get("damage_type") == "魔法" and t_504.get("element") == "自然", t_504)
	var t_313 := XTianqiSkillCategory.tag_parts(a2, XDB.rec("Skills", 313))  # 气死回生（复活，无伤害后两项）
	_check("tag_revive_no_dmg", t_313.get("key") == "revive" and t_313.get("damage_type") == "" and t_313.get("element") == "", t_313)
	var t_108 := XTianqiSkillCategory.tag_parts(_actor(7), XDB.rec("Skills", 108))  # 治疗，无伤害后两项
	_check("tag_heal_no_dmg", t_108.get("key") == "heal" and t_108.get("damage_type") == "" and t_108.get("element") == "", t_108)
	var t_749 := XTianqiSkillCategory.tag_parts(_actor(4), XDB.rec("Skills", 749))  # 冷血（辅助，无伤害后两项）
	_check("tag_support_no_dmg", t_749.get("key") == "support" and t_749.get("damage_type") == "" and t_749.get("element") == "", t_749)
	var t_2602 := XTianqiSkillCategory.tag_parts(a1, XDB.rec("Skills", 2602))  # 固定 100 真实伤害
	_check("tag_true_damage", t_2602.get("damage_type") == "真实" and t_2602.get("element") == "", t_2602)
	# 无 actor 上下文（图鉴）也能读到类别；混合伤写「物理/魔法」；全元素简写「全元素」
	var t_codex := XTianqiSkillCategory.tag_parts(null, XDB.rec("Skills", 1233))  # 万剑归宗
	_check("tag_codex_no_actor", t_codex.get("key") == "tianji" and t_codex.get("name") == "天技", t_codex)
	var t_mixed := XTianqiSkillCategory.tag_parts(_actor(149), XDB.rec("Skills", 9963))  # 祈求者 超震声波（混合+多元素）
	_check("tag_mixed_multi", t_mixed.get("key") == "tianji" and t_mixed.get("damage_type") == "物理/魔法" and str(t_mixed.get("element", "")).contains("/"), t_mixed)
	var t_allelem := XTianqiSkillCategory.tag_parts(_actor(153), XDB.rec("Skills", 10007))  # 惠惠 真·爆裂魔法（10元素→全元素）
	_check("tag_all_elements", t_allelem.get("element") == "全元素", t_allelem)


func _frames(n := 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _check_ui_and_cards(s: XState) -> void:
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	# 1. 说明卡：合成标签行、去掉伤害属性/目标/命中/暴击可、不能暴击写「不暴击」、消耗与冷却合一行只写一次
	var a2 := s.actor(2)
	a2.change_level_mv(60)
	a2.learn_skill(504)
	a2.learn_skill(102)
	a2.learn_skill(313)
	XHelpCard.cost_actor = a2
	var rows504 := XHelpCard.content(XDB.rec("Skills", 504), "skill", false, 300.0)
	XHelpCard.cost_actor = null
	var card504 := XHelpCard.skin_card_data(rows504, XDB.rec("Skills", 504), a2)
	var ct504: Dictionary = card504.get("category_tag", {})
	var info504 := []
	for sec in card504.get("sections", []):
		if str(sec.get("tag", "")) == "info":
			info504 = sec.get("cells", [])
	var flat504 := "\n".join(PackedStringArray(info504.map(func(c): return str(c[0]) + ":" + str(c[1]))))
	_check("card_504_tag_and_compressed",
		ct504.get("key") == "xuanji"
		and str(ct504.get("line", "")).begins_with("玄技 · 单体 · 魔法 · 自然")
		and not info504.any(func(c): return str(c[0]) in ["伤害属性", "目标", "命中", "暴击"])
		and flat504.count("消耗:") <= 1
		and flat504.contains("冷却"),
		{"tag": ct504, "info": info504})
	# 不能暴击的技能（如 749 冷血或其它 critical=false 招）显示「不暴击」
	var a4 := _actor(4)
	a4.learn_skill(749)
	XHelpCard.cost_actor = a4
	var rows749 := XHelpCard.content(XDB.rec("Skills", 749), "skill", false, 300.0)
	XHelpCard.cost_actor = null
	var card749 := XHelpCard.skin_card_data(rows749, XDB.rec("Skills", 749), a4)
	var info749 := []
	for sec in card749.get("sections", []):
		if str(sec.get("tag", "")) == "info":
			info749 = sec.get("cells", [])
	_check("card_749_no_crit_and_support",
		card749.get("category_tag", {}).get("key") == "support"
		and info749.any(func(c): return str(c[0]) == "不暴击")
		and not info749.any(func(c): return str(c[0]) in ["伤害属性", "目标", "命中"]),
		{"tag": card749.get("category_tag", {}), "info": info749})
	# 2. 技能页：左环分页不动、类别筛选条可用、列表行带角标、右牌点标签出短解释
	var page := XSkillScene.new()
	page.actor_index = s.party.find(2)
	add_child(page)
	await _frames(3)
	var st_idx := maxi(0, page.types().find(int(XDB.rec("Skills", 504).stypeId)))
	page.type_index = st_idx
	page.mode = "list"
	page.index = 0
	page._refresh()
	await _frames(2)
	var skin := page.skin
	var all_n := page.entries().size()
	var bar_vis := skin != null and skin.cat_bar != null and skin.cat_bar.visible
	var row0: Dictionary = skin.list.items[0] if skin != null and not skin.list.items.is_empty() else {}
	var has_badge := (row0.get("sub_spans", []) as Array).any(func(sp): return str(sp.get("badge_cat", "")) != "")
	page.set_category_filter("xuanji")
	await _frames(2)
	var filt_entries := page.entries()
	var filt_ok := not filt_entries.is_empty() and filt_entries.size() < all_n and filt_entries.all(func(sk): return XTianqiSkillCategory.category_of(a2, int(sk.id)) == "xuanji")
	var card_node: XSkinCard = skin.card
	var tag_ok := card_node != null and str(card_node.category_tag.get("key", "")) == "xuanji" and not card_node.is_category_tip_open()
	if card_node != null:
		card_node.toggle_category_tip()
	var tip_open := card_node != null and card_node.is_category_tip_open() and str(card_node.category_tag.get("tip", "")) == XTianqiSkillCategory.tip("xuanji")
	page.set_category_filter("")
	await _frames(2)
	var reset_ok := page.entries().size() == all_n
	_check("skill_page_filter_badge_tip", bar_vis and has_badge and filt_ok and tag_ok and tip_open and reset_ok,
		{"bar_vis": bar_vis, "has_badge": has_badge, "all_n": all_n, "filt_n": filt_entries.size(), "tag_ok": tag_ok, "tip_open": tip_open, "reset_ok": reset_ok})
	page.queue_free()
	await _frames(2)
	# 3. 战斗选招装饰、图鉴技能行、遗忘页同步
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("0000000000000893"))
	var dec := XSkinBattle.decorate(lg, lg.actors[1], XDB.rec("Skills", 504), {"text": "绿光普照", "enabled": true, "costs": []}, false)
	var book_row := XSkinBookPage.skill_row(2, XDB.rec("Skills", 504), [504])
	var forget_row := XForgetSkillScene.skin_row({"id": 504, "kept": true})
	_check("battle_book_forget_sync",
		str(dec.get("cat_key", "")) == "xuanji"
		and str(book_row.tags[0].text) == "玄技"
		and book_row.tags[0].color == XTianqiSkillCategory.color("xuanji")
		and (forget_row.get("sub_spans", []) as Array).any(func(sp): return str(sp.get("badge_cat", "")) == "xuanji" and str(sp.get("text", "")) == "玄技"),
		{"battle": dec.get("cat_key", ""), "book": book_row.tags, "forget": forget_row.get("sub_spans", [])})
	XUiSkin.FORCE = false
	XUiSkin.motion_override = -1


func _check_text_sync(s: XState) -> void:
	var was_lv := XTianqiSkillLevel.ENABLED
	var was_pk := XTianqiSkillPeak.ENABLED
	XTianqiSkillLevel.ENABLED = true
	XTianqiSkillPeak.ENABLED = true
	var a2 := s.actor(2)
	var e504 := XTianqiSkillText.effect(a2, 504)
	var e161 := XTianqiSkillText.effect(a2, 161)
	var e102 := XTianqiSkillText.effect(a2, 102)
	_check("skill_text_from_single_source",
		e504 == "下次凡技或普攻伤害 +40%"
		and not e504.contains("余势")
		and e161.contains("此技能") and not e161.contains("这招")
		and e102.contains("此技能") and not e102.contains("这招")
		and XHelpCard.section_title("formula") == "伤害",
		[e504, e161, e102, XHelpCard.section_title("formula")])
	XTianqiSkillLevel.ENABLED = was_lv
	XTianqiSkillPeak.ENABLED = was_pk


func _check_xiyou_isolation(tq_s: XState) -> void:
	_check("on_in_tianqi", XTianqiSkillCategory.on(tq_s), null)
	XTianqiSkillCategory.ENABLED = false
	_check("off_by_switch", not XTianqiSkillCategory.on(tq_s), null)
	XTianqiSkillCategory.ENABLED = true
	var xy_s := XState.new_game(3, 2, [3])
	XState._become_current(xy_s)
	_check("off_in_xiyou", not XTianqiSkillCategory.on(xy_s), null)
	# 西游档说明卡逐条不变（不删三行、不出 category_tag、小标题仍为「伤害怎么算」）
	var xa := xy_s.actor(2)
	XHelpCard.cost_actor = xa
	var r_on := XHelpCard.content(XDB.rec("Skills", 504), "skill", false, 300.0)
	var d_on := XHelpCard.skin_card_data(r_on, XDB.rec("Skills", 504), xa)
	XTianqiSkillCategory.ENABLED = false
	var r_off := XHelpCard.content(XDB.rec("Skills", 504), "skill", false, 300.0)
	var d_off := XHelpCard.skin_card_data(r_off, XDB.rec("Skills", 504), xa)
	XTianqiSkillCategory.ENABLED = true
	XHelpCard.cost_actor = null
	_check("xiyou_help_card_identical",
		r_on == r_off
		and not d_on.has("category_tag")
		and str(d_on) == str(d_off)
		and XHelpCard.section_title("formula") == "伤害怎么算",
		{"same_rows": r_on == r_off, "has_tag": d_on.has("category_tag"), "title": XHelpCard.section_title("formula")})
	await _frames(1)
