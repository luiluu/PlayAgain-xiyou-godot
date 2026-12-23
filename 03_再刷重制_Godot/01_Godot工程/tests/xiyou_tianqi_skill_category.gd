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
	_check_xiyou_isolation(s)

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
	# 无 actor 上下文（图鉴）也能读到类别
	var t_codex := XTianqiSkillCategory.tag_parts(null, XDB.rec("Skills", 1233))  # 万剑归宗
	_check("tag_codex_no_actor", t_codex.get("key") == "tianji" and t_codex.get("name") == "天技", t_codex)


func _check_xiyou_isolation(tq_s: XState) -> void:
	_check("on_in_tianqi", XTianqiSkillCategory.on(tq_s), null)
	XTianqiSkillCategory.ENABLED = false
	_check("off_by_switch", not XTianqiSkillCategory.on(tq_s), null)
	XTianqiSkillCategory.ENABLED = true
	var xy_s := XState.new()
	_check("off_in_xiyou", not XTianqiSkillCategory.on(xy_s), null)
