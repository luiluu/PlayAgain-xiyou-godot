extends Node
## T893／T897 技能两轴分类与战斗判类专项（XTianqiSkillCategory）：
## 1. 两根轴（档次 4 档 × 用途 4 类）从 skill_categories.json 读出，名称、角标（8 个唯一）、颜色、提示齐全；
## 2. 155 人归并表全量技能号（含治疗 35、复活 25、辅助 98 组）均有合法档次与用途；
## 3. 觉醒前后／分路 8 组按技能号独立读档次与用途；
## 4. 表外 284 个主动招均有合法档次与用途，且不进词条池与 skill_groups；
## 5. 战斗判类统一：写「伤害」的效果只认伤害招（余势不认也不消耗治疗／辅助凡技、符文伤害数段不认带伤辅助招、13 级极限按用途走）；
##    写「施放天技后」不提伤害的效果（卓越·余威），治疗／复活／辅助天技同样触发；
## 6. 合成标签 tag_parts（伤害招不写用途、治疗／复活／辅助写「档次 · 用途 · 范围」）；
## 7. T893 筛选接口（available_tiers／available_roles／filter_by_tier／filter_by_role／filter_skills）；
## 8. 启封门控与西游档逐位不变。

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

	_check_two_axes()
	_check_all_155_actors()
	_check_non_damage_tiers_and_forks()
	_check_extra_skills_and_affix_isolation()
	_check_battle_unification(s)
	_check_tag_parts(s)
	_check_filter_api(s)
	await _check_ui_and_cards(s)
	_check_step4_panel_and_full_scan(s)
	await _check_review_fixes(s)
	_check_round4(s)
	await _check_state_popup_and_battle_safety(s)
	_check_text_sync(s)
	_check_t898_tail2(s)
	await _check_xiyou_isolation(s)

	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_skill_category", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _check_two_axes() -> void:
	var t_ord := XTianqiSkillCategory.tier_order()
	var r_ord := XTianqiSkillCategory.role_order()
	_check("two_axes_order",
		t_ord == ["basic", "fanji", "xuanji", "tianji"]
		and r_ord == ["damage", "heal", "revive", "support"]
		and XTianqiSkillCategory.order() == t_ord,
		[t_ord, r_ord])
	var t_names := t_ord.map(func(k): return XTianqiSkillCategory.tier_name(k))
	var r_names := r_ord.map(func(k): return XTianqiSkillCategory.role_name(k))
	_check("two_axes_names",
		t_names == ["普攻", "凡技", "玄技", "天技"]
		and r_names == ["伤害", "治疗", "复活", "辅助"],
		[t_names, r_names])
	var all_keys := t_ord + r_ord
	var badges := all_keys.map(func(k): return XTianqiSkillCategory.badge(k))
	var uniq_b := {}
	for b in badges:
		uniq_b[b] = true
	_check("eight_unique_badges", uniq_b.size() == 8 and not badges.has(""), badges)
	var want_tips := {
		"basic": "无消耗，回复 TP",
		"fanji": "低消耗，冷却 2 回合以内",
		"xuanji": "中消耗，或冷却 3～4 回合",
		"tianji": "高消耗或长冷却，每场限次",
		"heal": "回复生命",
		"revive": "复活倒下的队友",
		"support": "护盾、增益、控制",
	}
	var bad_tips := []
	for k in want_tips:
		var got := XTianqiSkillCategory.tip(k)
		if got != want_tips[k] or got.contains("怒气"):
			bad_tips.append([k, got, want_tips[k]])
	_check("review_p2_5_tips_exact", XTianqiSkillCategory.tip("damage") == "" and bad_tips.is_empty(),
		{"damage_tip": XTianqiSkillCategory.tip("damage"), "bad": bad_tips})
	_check("internal_map",
		XTianqiSkillCategory.display_name("常规·单体") == "凡技"
		and XTianqiSkillCategory.display_name("常规·全体") == "凡技"
		and XTianqiSkillCategory.display_name("常规·多段或随机") == "凡技"
		and XTianqiSkillCategory.display_name("爆发") == "玄技"
		and XTianqiSkillCategory.display_name("大招") == "天技"
		and XTianqiSkillCategory.display_name("功能") == "辅助"
		and XTianqiSkillCategory.display_name("普攻") == "普攻"
		and XTianqiSkillCategory.display_name("治疗") == "治疗"
		and XTianqiSkillCategory.display_name("复活") == "复活"
		and XTianqiSkillCategory.display_name("damage") == "伤害", null)
	_check("carry_and_runeword_labels",
		XTianqiSkillCategory.carry_label() == "凡技或普攻"
		and XTianqiSkillCategory.runeword_kind_name("normal") == "凡技／玄技"
		and XTianqiSkillCategory.runeword_kind_name("ult") == "天技", null)


func _check_all_155_actors() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH))
	var bad := []
	var count := 0
	var valid_tiers := ["basic", "fanji", "xuanji", "tianji"]
	var valid_roles := ["damage", "heal", "revive", "support"]
	for a_str in d.actors:
		var a := _actor(int(a_str))
		for sid in d.actors[a_str].attack:
			count += 1
			if XTianqiSkillCategory.tier_of(a, int(sid)) != "basic" or XTianqiSkillCategory.role_of(a, int(sid)) != "damage":
				bad.append([a_str, sid, "basic/damage"])
		for g in d.actors[a_str].groups:
			for sid in g.ids:
				count += 1
				var i := int(sid)
				var tk := XTianqiSkillCategory.tier_of(a, i)
				var rk := XTianqiSkillCategory.role_of(a, i)
				var raw_t := XTianqiSkillLevel.type_of(a, i)
				var want_r := XTianqiSkillCategory.role_key_of(raw_t)
				if not (tk in valid_tiers) or not (rk in valid_roles) or rk != want_r:
					bad.append([a_str, sid, tk, rk, want_r])
				if rk == "damage":
					var want_t := XTianqiSkillCategory.tier_key_of(raw_t)
					if tk != want_t:
						bad.append([a_str, sid, "dmg_tier", tk, want_t])
	_check("all_155_actors_two_axes_mapped", bad.is_empty() and count >= 1000, {"count": count, "bad": bad.slice(0, 10)})


func _check_non_damage_tiers_and_forks() -> void:
	# [actor_id, skill_id, want_tier, want_role]
	var cases := [
		# A 类 12 招与伤害分路
		[14, 322, "xuanji", "damage"], [149, 9964, "xuanji", "damage"], [174, 10271, "xuanji", "damage"],
		[33, 5434, "tianji", "damage"], [168, 10146, "tianji", "damage"],
		[119, 5613, "tianji", "support"], [123, 6034, "tianji", "support"], [123, 6035, "xuanji", "support"],
		# 治疗凡／玄／天技
		[7, 108, "fanji", "heal"], [31, 623, "fanji", "heal"],
		[84, 5541, "xuanji", "heal"], [102, 5585, "xuanji", "heal"], [130, 5658, "xuanji", "heal"],
		[99, 8038, "tianji", "heal"], [100, 5571, "tianji", "heal"], [124, 6274, "tianji", "heal"], [180, 10637, "tianji", "heal"],
		# 复活（全天技：MP 30% 或每场一次）
		[2, 313, "tianji", "revive"], [31, 622, "tianji", "revive"], [31, 825, "tianji", "revive"], [72, 5512, "tianji", "revive"],
		# 辅助凡／玄／天技（含代码定义冷却的芙空／咩咩子／谷雨与内部变招 8153）
		[25, 329, "fanji", "support"], [175, 10288, "fanji", "heal"], [175, 10289, "xuanji", "support"],
		[175, 10290, "fanji", "support"], [175, 10291, "fanji", "support"],
		[4, 749, "tianji", "support"], [29, 692, "tianji", "support"], [31, 742, "tianji", "support"],
		[71, 10755, "tianji", "support"], [96, 8152, "tianji", "support"], [96, 8153, "tianji", "support"],
		[39, 1112, "xuanji", "support"], [43, 1179, "xuanji", "support"],
		[182, 11533, "xuanji", "support"], [182, 11542, "xuanji", "support"],
		# 规矩 1：扣血比例套魔耗线（≥20% 天技、11%～19% 玄技、≤10% 凡技）＋放完／战后倒地归天技
		[123, 6037, "tianji", "support"],   # 怒马凌关（20% HP → 天技）
		[129, 5637, "tianji", "support"],   # 随性伴音（30% HP → 天技）
		[164, 10566, "tianji", "support"],  # 超蓝变身（战后倒地 → 天技）
		[164, 9943, "fanji", "support"], [164, 10562, "fanji", "support"], [164, 10563, "fanji", "support"],
		[109, 5763, "tianji", "damage"],    # 坠机（20% HP → 天技）
		[115, 5757, "tianji", "damage"],    # 丢你蕾姆（33% HP → 天技）
		[129, 5633, "fanji", "damage"],     # 即兴碎拨（10% HP → 维持凡技）
		[129, 5635, "xuanji", "damage"],    # 独奏风暴（10% HP+耗光TP → 维持玄技）
		[153, 10006, "xuanji", "damage"],   # 爆裂火球（趴下1回合非阵亡 → 维持玄技）
		# 觉醒前后／分路不同
		[181, 11502, "fanji", "damage"], [181, 11508, "fanji", "damage"], [181, 11519, "xuanji", "damage"],
		[181, 11503, "xuanji", "support"], [181, 11509, "xuanji", "support"], [181, 11520, "xuanji", "damage"],
		[181, 11521, "tianji", "support"],
		[29, 560, "fanji", "damage"], [29, 4917, "xuanji", "damage"],
		[88, 5889, "xuanji", "damage"], [88, 5890, "tianji", "damage"],
		[32, 1699, "xuanji", "damage"], [32, 6913, "tianji", "damage"],
		[156, 10035, "fanji", "damage"], [156, 10558, "xuanji", "damage"],
		[67, 2377, "fanji", "damage"], [67, 2384, "fanji", "heal"], [67, 2385, "fanji", "heal"],
	]
	var bad := []
	for c in cases:
		var a := _actor(c[0])
		var got_t := XTianqiSkillCategory.tier_of(a, c[1])
		var got_r := XTianqiSkillCategory.role_of(a, c[1])
		if got_t != c[2] or got_r != c[3]:
			bad.append([c, got_t, got_r])
	_check("non_damage_tiers_and_forks", bad.is_empty(), bad)


func _check_extra_skills_and_affix_isolation() -> void:
	# [actor_id, skill_id, want_tier, want_role]
	var samples := [
		[167, 10127, "tianji", "support"], [171, 10212, "fanji", "support"], [174, 10273, "xuanji", "support"],
		[176, 10302, "fanji", "support"], [177, 10334, "fanji", "support"], [177, 10364, "fanji", "support"],
		[123, 6044, "tianji", "damage"], [123, 6045, "tianji", "damage"], [56, 5496, "fanji", "support"],
		[1, 345, "xuanji", "damage"], [1, 499, "tianji", "revive"], [1, 546, "xuanji", "heal"], [1, 10777, "tianji", "support"],
		[1, 3927, "xuanji", "damage"], [1, 3928, "tianji", "damage"], [1, 3929, "tianji", "damage"],
		[1, 115, "fanji", "damage"], [1, 2826, "xuanji", "damage"], [1, 6160, "tianji", "damage"],
		[1, 7165, "tianji", "revive"], [1, 7163, "fanji", "heal"], [1, 7164, "xuanji", "heal"],
		[1, 2824, "xuanji", "support"], [1, 6609, "tianji", "support"],
	]
	var bad := []
	for c in samples:
		var a := _actor(c[0])
		var got_t := XTianqiSkillCategory.tier_of(a, c[1])
		var got_r := XTianqiSkillCategory.role_of(a, c[1])
		if got_t != c[2] or got_r != c[3]:
			bad.append([c, got_t, got_r])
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
	var a1 := s.actor(1)
	var a33 := _actor(33)
	var a168 := _actor(168)
	var a181 := s.actor(181)
	var a8 := _actor(8)
	var a119 := _actor(119)
	var a123 := _actor(123)
	var a99 := _actor(99)
	# 1. 符文之语伤害数段（normal／ult）只认伤害招；治疗／复活／带少量伤辅助招不吃伤害数段
	_check("rw_general_books",
		XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 115), a1)
		and XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 2826), a1)
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 6160), a1)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 6160), a1), null)
	_check("rw_a_class_ult",
		XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 5434), a33)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 5434), a33)
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 10146), a168)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 10146), a168)
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 5763), _actor(109))
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 5757), _actor(115))
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 6039), a123)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 6039), a123)
		and XTianqiSkillCategory.tier_of(a123, 6039) == "tianji"
		and not XTianqiSkillCategory.is_followup_sub(a123, 6039)
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 3928), a1)
		and XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 3929), a1)
		and XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 3927), a1), null)
	# 7303（复活带伤害）、6034／6035／5613／5514（辅助带伤害）：按用途算，不吃任何伤害符文（normal／ult／single／aoe）
	var non_dmg_with_hit := [
		[85, 7303, "tianji", "revive"],
		[123, 6034, "tianji", "support"],
		[123, 6035, "xuanji", "support"],
		[119, 5613, "tianji", "support"],
		[72, 5514, "tianji", "support"],
	]
	var leak_dmg := []
	for row in non_dmg_with_hit:
		var act := _actor(int(row[0]))
		var sk := XDB.rec("Skills", int(row[1]))
		if XTianqiSkillCategory.tier_of(act, int(row[1])) != str(row[2]) or XTianqiSkillCategory.role_of(act, int(row[1])) != str(row[3]):
			leak_dmg.append(["axis", row[1]])
		for skind in ["normal", "ult", "single", "aoe"]:
			if XTianqiRunewords.matches_skill(skind, sk, act):
				leak_dmg.append([row[1], skind])
	_check("rw_damage_stat_excludes_non_damage_tiers",
		leak_dmg.is_empty()
		and not XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 8038), a99)   # 神爱世人（天技·治疗）
		and not XTianqiRunewords.matches_skill("ult", XDB.rec("Skills", 313), _actor(2))  # 气死回生（天技·复活）
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 5541), _actor(84))  # 小毒的战歌（玄技·治疗）
		and XTianqiRunewords.matches_skill("heal", XDB.rec("Skills", 8038), a99)
		and XTianqiRunewords.matches_skill("heal", XDB.rec("Skills", 5541), _actor(84))
		and not XTianqiRunewords.matches_skill("heal", XDB.rec("Skills", 7303), _actor(85)), leak_dmg)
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
		and XTianqiSkillCategory.is_followup_sub(a1, 2827)
		and XTianqiSkillCategory.is_followup_sub(a1, 6230)
		and XTianqiSkillCategory.is_followup_sub(a1, 6231)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 2827), a1)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 6230), a1)
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 6231), a1)
		and not XTianqiRunewords.matches_skill("heal", XDB.rec("Skills", 313), _actor(2))
		and not XTianqiRunewords.matches_skill("heal", XDB.rec("Skills", 2516), _actor(71)), null)
	# P2-4：符文「单体」「全体」按 actual_scope 算，和标签一致（504 绿光普照／3518 一袋米／3737 苍夜／10015 零时迷子改走全体，1055／1229／821 仍单体）
	var a2 := s.actor(2)
	var a174 := _actor(174)
	a174._lv = 1
	var ys_before := XTianqiRunewords.matches_skill("single", XDB.rec("Skills", 10270), a174) and not XTianqiRunewords.matches_skill("aoe", XDB.rec("Skills", 10270), a174)
	a174._lv = 60
	a174.skill_ids.append(10276)
	var ys_after := XTianqiRunewords.matches_skill("aoe", XDB.rec("Skills", 10270), a174) and not XTianqiRunewords.matches_skill("single", XDB.rec("Skills", 10270), a174)
	_check("rw_scope_uses_actual_scope",
		XTianqiRunewords.matches_skill("aoe", XDB.rec("Skills", 504), a2)
		and not XTianqiRunewords.matches_skill("single", XDB.rec("Skills", 504), a2)
		and XTianqiRunewords.matches_skill("aoe", XDB.rec("Skills", 3518), _actor(7))
		and not XTianqiRunewords.matches_skill("single", XDB.rec("Skills", 3518), _actor(7))
		and XTianqiRunewords.matches_skill("aoe", XDB.rec("Skills", 3737), _actor(78))
		and XTianqiRunewords.matches_skill("aoe", XDB.rec("Skills", 10015), _actor(154))
		and XTianqiRunewords.matches_skill("aoe", XDB.rec("Skills", 2358), _actor(64))
		and XTianqiRunewords.matches_skill("aoe", XDB.rec("Skills", 2377), _actor(67))
		and XTianqiRunewords.matches_skill("single", XDB.rec("Skills", 1055), a1)
		and not XTianqiRunewords.matches_skill("aoe", XDB.rec("Skills", 1055), a1)
		and ys_before and ys_after, [ys_before, ys_after])
	# P3-1：3897～3900／6170／6181 当书技主动放按消耗分档（凡／玄），挂对应替换普攻被动时算普攻
	var dual_actor := _actor(1)
	var book_ok := XTianqiSkillCategory.tier_of(dual_actor, 3897) == "fanji" \
		and XTianqiSkillCategory.tier_of(dual_actor, 3898) == "fanji" \
		and XTianqiSkillCategory.tier_of(dual_actor, 3899) == "xuanji" \
		and XTianqiSkillCategory.tier_of(dual_actor, 3900) == "xuanji" \
		and XTianqiSkillCategory.tier_of(dual_actor, 6170) == "xuanji" \
		and XTianqiSkillCategory.tier_of(dual_actor, 6181) == "fanji" \
		and XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 3899), dual_actor) \
		and not XTianqiRunewords.matches_skill("basic", XDB.rec("Skills", 3899), dual_actor)
	dual_actor.skill_ids.append(3906)  # <Replace Attack: 3899>
	var rep_ok := dual_actor.attack_skill_id() == 3899 \
		and XTianqiSkillCategory.tier_of(dual_actor, 3899) == "basic" \
		and XTianqiRunewords.matches_skill("basic", XDB.rec("Skills", 3899), dual_actor) \
		and not XTianqiRunewords.matches_skill("normal", XDB.rec("Skills", 3899), dual_actor) \
		and XTianqiSkillCategory.tier_of(dual_actor, 3897) == "fanji"
	_check("dual_attack_book_separation", book_ok and rep_ok, [book_ok, rep_ok, dual_actor.attack_skill_id()])
	_check("rw_stat_kind_names",
		XTianqiRunewords.stat_kind_name("normal") == "凡技／玄技"
		and XTianqiRunewords.stat_kind_name("ult") == "天技"
		and XTianqiRunewords.stat_kind_name("basic") == "普攻", null)

	# 2. 写「施放天技后」而不提伤害的效果（卓越·余威 afterglow）：治疗天技、复活天技、辅助天技也触发；
	#    规矩 2：不占行动的招（诸葛 10755 五行移位，free_action=true）不算「施放天技后」，不触发余威。
	_check("rw_cast_tier_includes_non_damage",
		XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 8038), a99)    # 治疗天技
		and XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 313), _actor(2))  # 复活天技
		and XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 749), _actor(4))  # 辅助天技
		and XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 6037), a123)      # 怒马凌关（扣血20%→天技）
		and XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 10566), _actor(164))  # 超蓝变身（战后倒地→天技）
		and XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 11521), a181)  # 芙空共生吸气（辅助天技）
		and not XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 10755), _actor(71))  # 诸葛切五行不占行动，不算
		and not XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 108), _actor(7))  # 治疗凡技不算天技
		and not XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 5541), _actor(84))  # 治疗玄技不算天技
		and not XTianqiRunewords.matches_cast_tier("tianji", XDB.rec("Skills", 10486), _actor(147)), null)  # 追加招不算

	var lg_rw := XBattleLogic.new()
	lg_rw.setup(2, s, XBattleRandom.create("0000000000000897"))
	var h_rw = lg_rw.actors[1]  # 绿司机（actor 2）
	var rw_st := XTianqiRunewordSigs._store(lg_rw)
	rw_st.actor_sig[h_rw] = "afterglow"
	# 放治疗凡技（108）或不占行动的诸葛切五行（10755）均不触发卓越余威
	XTianqiRunewordSigs.end_action(lg_rw, h_rw, XDB.rec("Skills", 108))
	var ag_after_fanji := (rw_st.afterglow as Dictionary).has(h_rw)
	XTianqiRunewordSigs.end_action(lg_rw, h_rw, XDB.rec("Skills", 10755))
	var ag_after_free_action := (rw_st.afterglow as Dictionary).has(h_rw)
	# 放复活天技（313 气死回生）触发卓越余威 3 回合 +10%
	XTianqiRunewordSigs.end_action(lg_rw, h_rw, XDB.rec("Skills", 313))
	var ag_after_revive_tianji := (rw_st.afterglow as Dictionary).has(h_rw) and int(rw_st.afterglow[h_rw].turns) == 3
	rw_st.afterglow.erase(h_rw)
	# 放治疗天技（8038 神爱世人）触发卓越余威
	XTianqiRunewordSigs.end_action(lg_rw, h_rw, XDB.rec("Skills", 8038))
	var ag_after_heal_tianji := (rw_st.afterglow as Dictionary).has(h_rw)
	rw_st.afterglow.erase(h_rw)
	# 放辅助天技（749 冷血）触发卓越余威
	XTianqiRunewordSigs.end_action(lg_rw, h_rw, XDB.rec("Skills", 749))
	var ag_after_sup_tianji := (rw_st.afterglow as Dictionary).has(h_rw)
	_check("afterglow_triggers_on_heal_revive_support_tianji",
		not ag_after_fanji and not ag_after_free_action and ag_after_revive_tianji and ag_after_heal_tianji and ag_after_sup_tianji,
		[ag_after_fanji, ag_after_free_action, ag_after_revive_tianji, ag_after_heal_tianji, ag_after_sup_tianji])

	# 3. 13 级极限（XTianqiSkillPeak）：
	#    - 余势只认伤害凡技／普攻，放治疗凡技（108）或辅助凡技（329）不生效也不消耗；
	#    - 13 级极限效果仍按用途走：治疗玄技（5541）与治疗天技（8038）仍为 overheal，不给 carry；
	#      辅助天技（742）仍为 extend，不给 carry；复活天技（313）无 carry。
	var was_lv := XTianqiSkillLevel.ENABLED
	var was_pk := XTianqiSkillPeak.ENABLED
	XTianqiSkillLevel.ENABLED = true
	XTianqiSkillPeak.ENABLED = true
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("0000000000000893"))
	var hero = lg.actors[0]
	var st := XTianqiSkillPeak._store(lg)
	st.carry[hero] = 0.40
	var m_heal_fanji := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 108), hero, {"tianqi_logic": lg, "preview": true})
	var m_sup_fanji := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 329), hero, {"tianqi_logic": lg, "preview": true})
	XTianqiSkillPeak.begin(lg, hero, XDB.rec("Skills", 108), true)
	var kept_after_heal := absf(float((st.carry as Dictionary).get(hero, 0.0)) - 0.40) < 0.001
	XTianqiSkillPeak.end(lg, hero)
	XTianqiSkillPeak.begin(lg, hero, XDB.rec("Skills", 329), true)
	var kept_after_sup := absf(float((st.carry as Dictionary).get(hero, 0.0)) - 0.40) < 0.001
	XTianqiSkillPeak.end(lg, hero)
	var m_gb_fanji := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 115), hero, {"tianqi_logic": lg, "preview": true})
	var m_gb_xuanji := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 2826), hero, {"tianqi_logic": lg, "preview": true})
	var m_fsub_2827 := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 2827), hero, {"tianqi_logic": lg, "preview": true})
	var m_fsub_6230 := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 6230), hero, {"tianqi_logic": lg, "preview": true})
	var m_6039 := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 6039), a123, {"tianqi_logic": lg, "preview": true})
	var m_6034 := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 6034), a123, {"tianqi_logic": lg, "preview": true})
	var m_6035 := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 6035), a123, {"tianqi_logic": lg, "preview": true})
	var m_7303 := XTianqiSkillPeak.effect_mult(XDB.rec("Skills", 7303), _actor(85), {"tianqi_logic": lg, "preview": true})
	XTianqiSkillPeak.begin(lg, hero, XDB.rec("Skills", 2827), true)
	var kept_after_fsub := absf(float((st.carry as Dictionary).get(hero, 0.0)) - 0.40) < 0.001
	XTianqiSkillPeak.end(lg, hero)
	XTianqiSkillPeak.begin(lg, hero, XDB.rec("Skills", 115), true)
	var consumed_by_dmg_fanji := not (st.carry as Dictionary).has(hero)
	XTianqiSkillPeak.end(lg, hero)
	_check("peak_carry_ignores_heal_and_support_fanji",
		absf(m_heal_fanji - 1.0) < 0.001
		and absf(m_sup_fanji - 1.0) < 0.001
		and absf(m_fsub_2827 - 1.0) < 0.001
		and absf(m_fsub_6230 - 1.0) < 0.001
		and absf(m_6039 - 1.0) < 0.001
		and absf(m_6034 - 1.0) < 0.001
		and absf(m_6035 - 1.0) < 0.001
		and absf(m_7303 - 1.0) < 0.001
		and kept_after_heal and kept_after_sup and kept_after_fsub
		and absf(m_gb_fanji - 1.40) < 0.001
		and absf(m_gb_xuanji - 1.0) < 0.001
		and consumed_by_dmg_fanji,
		[m_heal_fanji, m_sup_fanji, m_fsub_2827, m_fsub_6230, m_6039, m_6034, m_6035, m_7303, kept_after_heal, kept_after_sup, kept_after_fsub, m_gb_fanji, m_gb_xuanji, consumed_by_dmg_fanji])
	_check("peak_13_effects_follow_role",
		XTianqiSkillPeak.effect_kind(_actor(84), 5541) == "overheal"   # 治疗玄技 → 盈护，不给余势
		and XTianqiSkillPeak.effect_kind(_actor(99), 8038) == "overheal"  # 治疗天技 → 盈护，不给余势
		and XTianqiSkillPeak.effect_kind(_actor(31), 742) == "extend"     # 辅助天技 → 绵长，不给余势
		and XTianqiSkillPeak.effect_kind(_actor(4), 749) == ""            # 辅助天技 → 不给余势
		and XTianqiSkillPeak.effect_kind(_actor(2), 313) == ""            # 复活天技 → 照旧，不给余势
		and XTianqiSkillPeak.effect_kind(_actor(85), 7303) == ""          # 一株莲（复活带伤害）→ 按用途，不给伤害极限
		and XTianqiSkillPeak.effect_kind(a123, 6034) == ""                # 绵指扣穴（辅助带伤害）→ 按用途，不给伤害极限
		and XTianqiSkillPeak.effect_kind(a123, 6035) == ""                # 离魂术（辅助带伤害）→ 按用途，不给伤害极限
		and XTianqiSkillPeak.effect_kind(a123, 6039) == "carry"           # 神魔不许·恨锁天地（P2-2 归天技）→ 给余势
		and XTianqiSkillPeak.effect_kind(_actor(2), 504) == "carry",      # 伤害玄技 → 照旧给余势
		[
			XTianqiSkillPeak.effect_kind(_actor(84), 5541),
			XTianqiSkillPeak.effect_kind(_actor(99), 8038),
			XTianqiSkillPeak.effect_kind(_actor(31), 742),
			XTianqiSkillPeak.effect_kind(_actor(4), 749),
			XTianqiSkillPeak.effect_kind(_actor(2), 313),
			XTianqiSkillPeak.effect_kind(_actor(85), 7303),
			XTianqiSkillPeak.effect_kind(a123, 6034),
			XTianqiSkillPeak.effect_kind(a123, 6035),
			XTianqiSkillPeak.effect_kind(a123, 6039),
			XTianqiSkillPeak.effect_kind(_actor(2), 504),
		])
	XTianqiSkillLevel.ENABLED = was_lv
	XTianqiSkillPeak.ENABLED = was_pk


func _check_tag_parts(s: XState) -> void:
	var a1 := s.actor(1)  # 狗逍遥
	var a2 := s.actor(2)  # 绿司机
	var t_101 := XTianqiSkillCategory.tag_parts(a1, XDB.rec("Skills", 101))  # 御剑术（凡技·伤害）
	_check("tag_fanji_phys", t_101.get("tier") == "fanji" and t_101.get("role") == "damage" and t_101.get("scope") == "单体" and t_101.get("damage_type") == "物理" and str(t_101.get("line")).begins_with("凡技 · 单体 · 物理"), t_101)
	var t_504 := XTianqiSkillCategory.tag_parts(a2, XDB.rec("Skills", 504))  # 绿光普照（玄技·伤害）
	_check("tag_xuanji_magic_elem", t_504.get("tier") == "xuanji" and t_504.get("role") == "damage" and t_504.get("damage_type") == "魔法" and t_504.get("element") == "自然" and str(t_504.get("line")) == "玄技 · 全体 · 魔法 · 自然", t_504)
	var t_313 := XTianqiSkillCategory.tag_parts(a2, XDB.rec("Skills", 313))  # 气死回生（天技·复活）
	_check("tag_revive_two_axes", t_313.get("tier") == "tianji" and t_313.get("role") == "revive" and t_313.get("damage_type") == "" and t_313.get("element") == "" and str(t_313.get("line")) == "天技 · 复活 · 倒下队友", t_313)
	var t_5541 := XTianqiSkillCategory.tag_parts(_actor(84), XDB.rec("Skills", 5541))  # 小毒的战歌（玄技·治疗）
	_check("tag_heal_xuanji_two_axes", t_5541.get("tier") == "xuanji" and t_5541.get("role") == "heal" and t_5541.get("damage_type") == "" and t_5541.get("element") == "" and str(t_5541.get("line")).begins_with("玄技 · 治疗 · "), t_5541)
	var t_749 := XTianqiSkillCategory.tag_parts(_actor(4), XDB.rec("Skills", 749))  # 冷血（天技·辅助）
	_check("tag_support_two_axes", t_749.get("tier") == "tianji" and t_749.get("role") == "support" and t_749.get("damage_type") == "" and t_749.get("element") == "" and str(t_749.get("line")) == "天技 · 辅助 · 自身", t_749)
	var t_2602 := XTianqiSkillCategory.tag_parts(a1, XDB.rec("Skills", 2602))  # 固定 100 真实伤害
	_check("tag_true_damage", t_2602.get("damage_type") == "真实" and t_2602.get("element") == "", t_2602)
	# 无 actor 上下文（图鉴）也能读到双轴；混合伤写「物理/魔法」；全元素简写「全元素」
	var t_codex := XTianqiSkillCategory.tag_parts(null, XDB.rec("Skills", 1233))  # 万剑归宗
	_check("tag_codex_no_actor", t_codex.get("tier") == "tianji" and t_codex.get("role") == "damage" and t_codex.get("name") == "天技", t_codex)
	var t_mixed := XTianqiSkillCategory.tag_parts(_actor(149), XDB.rec("Skills", 9963))  # 祈求者 超震声波（混合+多元素）
	_check("tag_mixed_multi", t_mixed.get("tier") == "tianji" and t_mixed.get("damage_type") == "物理/魔法" and str(t_mixed.get("element", "")).contains("/"), t_mixed)
	var t_allelem := XTianqiSkillCategory.tag_parts(_actor(153), XDB.rec("Skills", 10007))  # 惠惠 真·爆裂魔法（10元素→全元素）
	_check("tag_all_elements", t_allelem.get("element") == "全元素", t_allelem)


func _check_filter_api(s: XState) -> void:
	var a2 := s.actor(2)  # 绿司机：102 绿光一闪(凡·伤)、504 绿光普照(玄·伤)、313 气死回生(天·复)
	var page_skills := [XDB.rec("Skills", 102), XDB.rec("Skills", 504), XDB.rec("Skills", 313)]
	var tiers := XTianqiSkillCategory.available_tiers(a2, page_skills)
	var roles := XTianqiSkillCategory.available_roles(a2, page_skills)
	var t_keys := tiers.map(func(x): return str(x.key))
	var r_keys := roles.map(func(x): return str(x.key))
	var f_tian := XTianqiSkillCategory.filter_by_tier(a2, page_skills, "tianji")
	var f_rev := XTianqiSkillCategory.filter_by_role(a2, page_skills, "revive")
	var f_dmg_xuan := XTianqiSkillCategory.filter_skills(a2, page_skills, "xuanji", "damage")
	# 也支持传 actor_id 与 int 技能号（图鉴用）
	var r_by_id := XTianqiSkillCategory.available_roles(84, [5541, 5542])  # 小毒：治疗玄技 + 复活天技
	_check("filter_api_for_t893",
		t_keys == ["fanji", "xuanji", "tianji"]
		and r_keys == ["damage", "revive"]
		and f_tian.size() == 1 and int(f_tian[0].id) == 313
		and f_rev.size() == 1 and int(f_rev[0].id) == 313
		and f_dmg_xuan.size() == 1 and int(f_dmg_xuan[0].id) == 504
		and r_by_id.map(func(x): return str(x.key)) == ["heal", "revive"],
		{"t_keys": t_keys, "r_keys": r_keys, "r_by_id": r_by_id})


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
	var kvs504: Array = card504.sections[0].get("kv_rows", []) if not card504.sections.is_empty() else []
	var labels504 := kvs504.map(func(x): return str(x.get("label", "")))
	var cost504 := ""
	for kv in kvs504:
		if str(kv.get("label", "")) == "消耗":
			cost504 = str(kv.get("text", ""))
	_check("card_504_tag_and_compressed",
		ct504.get("tier") == "xuanji" and ct504.get("role") == "damage"
		and str(ct504.get("line", "")) == "玄技 · 全体 · 魔法 · 自然"
		and not labels504.has("技能等级") and not labels504.has("基本信息") and not labels504.has("效果")
		and cost504.contains("最大魔法 10%") and cost504.contains("冷却 3 回合"),
		{"tag": ct504, "kvs": kvs504})
	# 不能暴击的辅助天技（749 冷血）显示「天技 · 辅助 · 自身」；不出伤，不写「不可暴击」
	var a4 := _actor(4)
	a4.learn_skill(749)
	XHelpCard.cost_actor = a4
	var rows749 := XHelpCard.content(XDB.rec("Skills", 749), "skill", false, 300.0)
	XHelpCard.cost_actor = null
	var card749 := XHelpCard.skin_card_data(rows749, XDB.rec("Skills", 749), a4)
	var ct749: Dictionary = card749.get("category_tag", {})
	var kvs749: Array = card749.sections[0].get("kv_rows", []) if not card749.sections.is_empty() else []
	_check("card_749_no_crit_and_support_tianji",
		ct749.get("tier") == "tianji" and ct749.get("role") == "support"
		and str(ct749.get("line", "")) == "天技 · 辅助 · 自身"
		and not kvs749.any(func(kv): return str(kv.get("text", "")).contains("暴击")),
		{"tag": ct749, "kvs": kvs749})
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
	var filt_ok := not filt_entries.is_empty() and filt_entries.size() < all_n and filt_entries.all(func(sk): return XTianqiSkillCategory.tier_of(a2, int(sk.id)) == "xuanji")
	var card_node: XSkinCard = skin.card
	var tag_ok := card_node != null and str(card_node.category_tag.get("tier", "")) == "xuanji" and not card_node.is_category_tip_open()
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
		and e161 == "仅余一敌时伤害 +10%"
		and e102 == "每次施放伤害 +2%（上限 +10%）"
		and XHelpCard.section_title("formula") == "伤害",
		[e504, e161, e102, XHelpCard.section_title("formula")])
	XTianqiSkillLevel.ENABLED = was_lv
	XTianqiSkillPeak.ENABLED = was_pk


## T893 第四步：核心三样板精确核对 + 全库旧句式 0 处扫描 + 标签伤害单/双类核对 + 可选全库导出（--dump=<路径>）
func _check_step4_panel_and_full_scan(s: XState) -> void:
	var was_lv := XTianqiSkillLevel.ENABLED
	var was_pk := XTianqiSkillPeak.ENABLED
	var was_af := XTianqiSkillAffix.ENABLED
	XTianqiSkillLevel.ENABLED = true
	XTianqiSkillPeak.ENABLED = true
	XTianqiSkillAffix.ENABLED = true
	s.set_variable(20, 30)
	# 1. 超震声波 9963（0 级 0/6 熟练）
	var a149 := _actor(149)
	a149.level = 80
	a149.learn_skill(9963)
	XSkillMastery._write(a149, 9963, 0, 0.0)
	XHelpCard.cost_actor = a149
	var c9963 := XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", 9963), "skill", false, 300.0), XDB.rec("Skills", 9963), a149)
	XHelpCard.cost_actor = null
	var kv9963: Array = c9963.sections[0].kv_rows
	var kv_str := func(arr: Array): return arr.map(func(x): return "%s|%s" % [str(x.get("label", "")), str(x.get("text", ""))])
	var s9963: Array = kv_str.call(kv9963)
	_check("step4_chaozhen_exact",
		str(c9963.category_tag.line) == "天技 · 全体 · 物理/魔法 · 火焰/寒冰/雷电"
		and s9963 == ["消耗|100 TP", "等级|0 / 13　　熟练 0 / 6", "极限|下次凡技或普攻伤害 +80%", "伤害|物攻 ×4.8 ＋ 魔攻 ×4.8"],
		[c9963.category_tag.line, s9963])
	# 2. 绿光普照 504（12 级 10 +2）
	var a2 := s.actor(2)
	a2.change_level_mv(80)
	a2.learn_skill(504)
	a2.mastery_group.clear()
	XSkillMastery._write(a2, 504, 10, 0.0)
	var TText := preload("res://tests/xiyou_tianqi_skill_text.gd")
	TText.wear(a2, 2, 504)
	XHelpCard.cost_actor = a2
	var c504 := XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", 504), "skill", false, 300.0), XDB.rec("Skills", 504), a2)
	XHelpCard.cost_actor = null
	var s504: Array = kv_str.call(c504.sections[0].kv_rows)
	_check("step4_lvguang_exact",
		str(c504.category_tag.line) == "玄技 · 全体 · 魔法 · 自然"
		and s504 == ["消耗|最大魔法 10%　冷却 3 回合", "等级|12 / 13（10 +2）", "极限|下次凡技或普攻伤害 +40%", "伤害|魔攻 ×13.5", "附加|愤怒 30%"]
		and XSkinBattle.target_text(a2, XDB.rec("Skills", 504)) == "敌方全体",
		[c504.category_tag.line, s504, XSkinBattle.target_text(a2, XDB.rec("Skills", 504))])
	# 3. 阴阳五雷 8029（3 级 2/6 熟练，单魔法标签，100% 不写几率，连续附加行后三行名目留空对齐）
	var a99 := _actor(99)
	a99.level = 80
	a99.learn_skill(8029)
	XSkillMastery._write(a99, 8029, 3, 2.0)
	XHelpCard.cost_actor = a99
	var c8029 := XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", 8029), "skill", false, 300.0), XDB.rec("Skills", 8029), a99)
	XHelpCard.cost_actor = null
	var s8029: Array = kv_str.call(c8029.sections[0].kv_rows)
	_check("step4_yinyang_exact",
		str(c8029.category_tag.line) == "凡技 · 单体 · 魔法 · 雷电"
		and s8029 == ["消耗|最大魔法 5%", "等级|3 / 13　　熟练 2 / 6", "极限|每次施放伤害 +2%（上限 +10%）", "伤害|魔攻 ×3.27",
			"附加|阴阳五雷　3 回合", "|阳五雷蚀　50%　3 回合", "|阴五雷蚀　50%　3 回合", "|回复 40 TP"],
		[c8029.category_tag.line, s8029])
	# 4. 19 个「原 mixed、实为单抗性」技能标签核对
	var single_phys := [5576, 5761, 5762, 5763, 5764, 6038, 6039, 7115, 7116, 7117, 7118, 7119, 7122, 7123, 7126, 7127, 7128]
	var single_mag := [5696, 8029]
	var bad_dt := []
	for sid in single_phys:
		var got := XTianqiSkillCategory.damage_type_text(XDB.rec("Skills", sid))
		if got != "物理":
			bad_dt.append([sid, got, "物理"])
	for sid in single_mag:
		var got := XTianqiSkillCategory.damage_type_text(XDB.rec("Skills", sid))
		if got != "魔法":
			bad_dt.append([sid, got, "魔法"])
	_check("step4_mixed_to_single_19", bad_dt.is_empty(), bad_dt)
	# 5. 全库启封主动技能自动扫：禁用句式 0 处 + 可选导出全表
	var dump_path := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dump="):
			dump_path = arg.substr(7)
	var re_ban := RegEx.create_from_string("再用\\s*\\d+\\s*次升级|折算|先乘|再按上面的|极限效果[：:]|的[概几]率使|按[物魔]防(?:结算|减伤)")
	var all_ids := {}
	var sg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH))
	for aid_s in sg.actors:
		var aid := int(aid_s)
		for sid in sg.actors[aid_s].attack:
			all_ids[int(sid)] = aid
		for g in sg.actors[aid_s].groups:
			for sid in g.ids:
				all_ids[int(sid)] = aid
	var sc_d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillCategory.PATH))
	for b in ["actor_missing", "gear_active", "general_books"]:
		for sid_s in sc_d.get("extra_skills", {}).get(b, {}):
			if not all_ids.has(int(sid_s)):
				all_ids[int(sid_s)] = 1
	var banned_hits := []
	var old_title_hits := []
	var ellipsis_hits := []
	var bracket_hits := []
	var copy_name_hits := []
	var missing_dmg_hits := []
	var cd_hits := []  # 面板写的冷却和战斗里实际付的对不上
	var re_cd := RegEx.create_from_string("冷却[: ](\\d+) 回合")
	var dump_lines := ["ID\t技能名\t标签\t面板行\t完整说明"]
	var actor_cache := {}
	var sorted_ids: Array = all_ids.keys()
	sorted_ids.sort()
	# 非直接出伤的伤害类特殊入口／合击／控制招（不强求面板自带伤害行）
	var no_dmg_exempt := {3: true, 543: true, 5514: true}
	for sid in sorted_ids:
		var rec := XDB.rec("Skills", int(sid))
		if rec.is_empty():
			continue
		var rname := str(rec.get("name", ""))
		if rname.contains("复制版"):
			copy_name_hits.append([sid, rname])
		var aid := int(all_ids[sid])
		if not actor_cache.has(aid):
			var ta := _actor(aid)
			ta.level = 80
			actor_cache[aid] = ta
		var ta: XActor = actor_cache[aid]
		XHelpCard.cost_actor = ta
		var rows := XHelpCard.content(rec, "skill", false, 300.0)
		XHelpCard.cost_actor = null
		var cd := XHelpCard.skin_card_data(rows, rec, ta)
		var sec_titles: Array = cd.get("sections", []).map(func(sec): return str(sec.get("title", "")))
		for st_t in sec_titles:
			if st_t in ["技能等级", "基本信息", "效果", "伤害怎么算"]:
				old_title_hits.append([sid, rname, st_t])
		var parts := []
		var has_dmg_val := false
		for sec in cd.get("sections", []):
			for kv in sec.get("kv_rows", []):
				var txt := XStatText.show(str(kv.get("text", "")))
				var lbl := str(kv.get("label", ""))
				parts.append("%s:%s" % [lbl, txt])
				if re_ban.search(lbl + " " + txt) != null:
					banned_hits.append([sid, rname, lbl + ":" + txt])
				if txt.contains("…"):
					ellipsis_hits.append([sid, rname, lbl + ":" + txt])
				if txt.count("（") != txt.count("）") or txt.count("(") != txt.count(")") or txt.count("「") != txt.count("」"):
					bracket_hits.append([sid, rname, lbl + ":" + txt])
				if lbl == "伤害" and (txt.contains("×") or txt.contains("%") or RegEx.create_from_string("\\d").search(txt) != null):
					has_dmg_val = true
		var cd_m := re_cd.search(" | ".join(PackedStringArray(parts)))
		var cd_shown := int(cd_m.get_string(1)) if cd_m != null else XTianqiSkillCategory.ONCE_COOLDOWN if parts.any(func(x): return str(x).begins_with("消耗:") and str(x).contains("每场限 1 次")) else 0
		var cd_probe := XBattler.new()
		cd_probe.pay_cooldown(rec)
		if cd_probe.cooldown_left(int(sid)) != cd_shown and int(sid) != 10440:  # 哈基米至圣斩的冷却由小猫剑自己记（满层剑心少 1 回合），卡上单独一行
			cd_hits.append([sid, rname, cd_probe.cooldown_left(int(sid)), cd_shown])
		var role_k := str(cd.get("category_tag", {}).get("role", ""))
		var sp_k := XTianqiSkills.spec(int(sid))
		var has_spec_dmg := (sp_k.get("damage", {}) is Dictionary and not (sp_k.get("damage", {}) as Dictionary).is_empty())
		if role_k == "damage" and has_spec_dmg and not has_dmg_val and not no_dmg_exempt.has(int(sid)):
			missing_dmg_hits.append([sid, rname, " | ".join(PackedStringArray(parts))])
		var det_parts := []
		for dsec in cd.get("detail_sections", []):
			for dr in dsec.get("rows", []):
				det_parts.append(XStatText.show(str(dr.get("text", ""))))
		if dump_path != "":
			dump_lines.append("%d\t%s\t%s\t%s\t%s" % [int(sid), rname.replace("\t", " "),
				str(cd.get("category_tag", {}).get("line", "")), " | ".join(PackedStringArray(parts)).replace("\n", " "),
				" | ".join(PackedStringArray(det_parts)).replace("\n", " ")])
	if dump_path != "":
		var f := FileAccess.open(dump_path, FileAccess.WRITE)
		if f != null:
			f.store_string("\n".join(PackedStringArray(dump_lines)) + "\n")
			f.close()
			print("DUMPED ", sorted_ids.size(), " skills to ", dump_path)
	_check("step4_full_scan_zero_banned", banned_hits.is_empty() and old_title_hits.is_empty() and sorted_ids.size() >= 1300,
		{"count": sorted_ids.size(), "banned": banned_hits.slice(0, 15), "old_titles": old_title_hits.slice(0, 10)})
	_check("panel_cooldown_same_as_battle", cd_hits.is_empty(), {"n": cd_hits.size(), "hits": cd_hits.slice(0, 15)})
	_check("step4_no_truncation_brackets_and_damage_present",
		ellipsis_hits.is_empty() and bracket_hits.is_empty() and copy_name_hits.is_empty() and missing_dmg_hits.is_empty(),
		{"ellipsis": ellipsis_hits.slice(0, 10), "brackets": bracket_hits.slice(0, 10), "copy_names": copy_name_hits.slice(0, 10), "missing_dmg": missing_dmg_hits.slice(0, 10)})
	# 6. 定案核对：4 个补上「·再释放」、单体＋全体 16 招符文按单体算、P2-10 效果行折算倍率对齐、万剑归宗写法
	var recast_names := [5837, 5838, 5868, 5869].map(func(id): return str(XDB.rec("Skills", id).get("name", "")))
	var single_all_rw_ok := [2609, 6189, 6224, 7487].all(func(id):
		var sk := XDB.rec("Skills", id)
		return XTianqiRunewords.matches_skill("single", sk, a2) and not XTianqiRunewords.matches_skill("aoe", sk, a2))
	var p210_ok := str(XDB.rec("Skills", 3496).get("note", "")).contains("165%") \
		and str(XDB.rec("Skills", 8044).get("note", "")).contains("165%") \
		and str(XDB.rec("Skills", 6013).get("note", "")).contains("144%")
	var a1_wj := _actor(1)
	a1_wj.level = 80
	a1_wj.learn_skill(1233)
	XSkillMastery._write(a1_wj, 1233, 0, 0.0)
	XHelpCard.cost_actor = a1_wj
	var c1233 := XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", 1233), "skill", false, 300.0), XDB.rec("Skills", 1233), a1_wj)
	XHelpCard.cost_actor = null
	var s1233: Array = kv_str.call(c1233.sections[0].kv_rows)
	var wj_ok := s1233.any(func(x): return str(x).begins_with("伤害|每段 物攻 ×0.92 · 12 段")) \
		and s1233.any(func(x): return str(x).contains("随机 4 次，每次 3 段"))
	_check("step4_decisions_recast_single_all_p210_wanjian",
		recast_names == ["混元太极·再施放", "乾坤倒置·再施放", "太极拳·再施放", "太极剑·再施放"]
		and single_all_rw_ok and p210_ok and wj_ok,
		{"recast_names": recast_names, "single_all_rw_ok": single_all_rw_ok, "p210_ok": p210_ok, "s1233": s1233})
	XTianqiSkillLevel.ENABLED = was_lv
	XTianqiSkillPeak.ENABLED = was_pk
	XTianqiSkillAffix.ENABLED = was_af


## 复核退回项专项断言（P1-1 / P2-1 45+11 招三处范围一致、P3-3 无混合属性重复、P3-4 三招风味句、P3-5 手机最长标签折两行不缩字）
func _check_review_fixes(s: XState) -> void:
	var a2 := s.actor(2)
	var logic := XBattleLogic.new()
	logic.setup(2, s)
	var blist := XSkinBattleSkillList.new()
	blist.size = Vector2(440, 260)
	add_child(blist)
	var scope_cases := {
		# 26 纯全体 + 3 入口招（4755/4757/4759）
		504: ["全体", "敌方全体"], 2055: ["全体", "敌方全体"], 2377: ["全体", "敌方全体"],
		3518: ["全体", "敌方全体"], 3737: ["全体", "敌方全体"], 3738: ["全体", "敌方全体"],
		3739: ["全体", "敌方全体"], 3740: ["全体", "敌方全体"], 3741: ["全体", "敌方全体"],
		3742: ["全体", "敌方全体"], 4449: ["全体", "敌方全体"],
		4755: ["全体", "敌方全体"], 4756: ["全体", "敌方全体"], 4757: ["全体", "敌方全体"],
		4758: ["全体", "敌方全体"], 4759: ["全体", "敌方全体"], 4760: ["全体", "敌方全体"],
		4774: ["全体", "敌方全体"], 4775: ["全体", "敌方全体"], 4833: ["全体", "敌方全体"],
		5132: ["全体", "敌方全体"], 5540: ["全体", "敌方全体"], 6917: ["全体", "敌方全体"],
		10015: ["全体", "敌方全体"], 10172: ["全体", "敌方全体"], 10173: ["全体", "敌方全体"],
		10174: ["全体", "敌方全体"], 10217: ["全体", "敌方全体"], 10622: ["全体", "敌方全体"],
		# 16 单体＋全体
		2609: ["单体＋全体", "敌方单体＋全体"], 2611: ["单体＋全体", "敌方单体＋全体"],
		5163: ["单体＋全体", "敌方单体＋全体"], 5164: ["单体＋全体", "敌方单体＋全体"],
		5165: ["单体＋全体", "敌方单体＋全体"], 5166: ["单体＋全体", "敌方单体＋全体"],
		5167: ["单体＋全体", "敌方单体＋全体"], 5918: ["单体＋全体", "敌方单体＋全体"],
		6189: ["单体＋全体", "敌方单体＋全体"], 6224: ["单体＋全体", "敌方单体＋全体"],
		6225: ["单体＋全体", "敌方单体＋全体"], 6226: ["单体＋全体", "敌方单体＋全体"],
		6227: ["单体＋全体", "敌方单体＋全体"], 6228: ["单体＋全体", "敌方单体＋全体"],
		7317: ["单体＋全体", "敌方单体＋全体"], 7487: ["单体＋全体", "敌方单体＋全体"],
		# P2-1 另 3 招
		1083: ["随机", "敌方随机 2 名"], 1223: ["随机", "敌方随机 2 名"], 1172: ["3 名队友", "我方 3 名"],
		# 3 招原始序列有 enemies 但启封实打单体
		821: ["单体", "敌方单体"], 1055: ["单体", "敌方单体"], 1229: ["单体", "敌方单体"],
		# 芙空／咩咩子卡面核对 5 招
		11508: ["单体＋溅射", "敌方单体＋溅射"], 11531: ["单体＋溅射", "敌方单体＋溅射"],
		11540: ["单体＋溅射", "敌方单体＋溅射"], 11544: ["单体＋溅射", "敌方单体＋溅射"],
		11542: ["自身＋全体", "自身＋敌方全体"],
	}
	var scope_bad := []
	for sid in scope_cases:
		var rec := XDB.rec("Skills", int(sid))
		var want_tag: String = scope_cases[sid][0]
		var want_btl: String = scope_cases[sid][1]
		var tag_sc := str(XTianqiSkillCategory.tag_parts(a2, rec).get("scope", ""))
		var dec := XSkinBattle.decorate(logic, a2, rec, {"text": str(rec.get("name", "")), "enabled": true}, false)
		blist.entries = [dec]
		blist.index = 0
		var foot := blist.foot_text(0)
		if tag_sc != want_tag or str(dec.get("target", "")) != want_btl or not foot.contains(want_btl):
			scope_bad.append([sid, tag_sc, want_tag, dec.get("target", ""), foot, want_btl])
	blist.queue_free()
	await _frames(1)
	_check("review_p1_1_p2_1_scope_45_plus_three_places", scope_bad.is_empty(), scope_bad.slice(0, 10))
	# P3-3：9963 / 9959 / 9962 不含混合属性重复文字
	var p33_bad := []
	for sid in [9963, 9959, 9962]:
		var rec := XDB.rec("Skills", sid)
		if str(rec.get("note", "")).contains("混合属性"):
			p33_bad.append([sid, "note"])
	_check("review_p3_3_no_mixed_attr_dup", p33_bad.is_empty(), p33_bad)
	# P3-4：821 / 1055 / 1229 启封风味句不误导打全体
	var p34_bad := []
	for sid in [821, 1055, 1229]:
		var dtxt := str(XDB.rec("Skills", sid).get("description", ""))
		if dtxt.contains("所有敌人") or dtxt.contains("烟消云散"):
			p34_bad.append([sid, dtxt])
	_check("review_p3_4_single_flavor_text", p34_bad.is_empty(), p34_bad)
	# P3-5：手机横屏窄卡（320px）超震声波标签折两行且高度 >= 46px（不缩字到 11px）
	XUiSkin.FORCE = true
	var pcard := XSkinCard.new()
	pcard.size = Vector2(320, 480)
	add_child(pcard)
	var a149 := _actor(149)
	a149.learn_skill(9963)
	XHelpCard.cost_actor = a149
	var d9963 := XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", 9963), "skill", false, 300.0), XDB.rec("Skills", 9963), a149)
	XHelpCard.cost_actor = null
	pcard.setup(d9963)
	await _frames(2)
	var tag_h := pcard._cat_tag_rect.size.y
	pcard.queue_free()
	await _frames(1)
	_check("review_p3_5_phone_longest_tag_wraps", tag_h >= 46.0, {"tag_h": tag_h})
	# P2-1 / P2-2 / P3-1 / P3-5(增量核查)：本招同族优先匹配、本招回合优先、别名可点、状态实读无停用词「系数」
	var h103 := XTianqiStateTip.extract_hints(XDB.rec("Skills", 103))
	var sp103 := XTianqiStateTip.find_spans("碎甲　3 回合", h103)
	var h315 := XTianqiStateTip.extract_hints(XDB.rec("Skills", 315))
	var sp315 := XTianqiStateTip.find_spans("冰冷", h315)
	var h731 := XTianqiStateTip.extract_hints(XDB.rec("Skills", 731))
	var sp731 := XTianqiStateTip.find_spans("灼烧　2 回合", h731)
	var h675 := XTianqiStateTip.extract_hints(XDB.rec("Skills", 675))
	var sp675 := XTianqiStateTip.find_spans("停滞　3 回合", h675)
	var pd675 := XTianqiStateTip.popup_data(int(sp675[0].state_id), str(sp675[0].turns_override)) if not sp675.is_empty() else {}
	var alias_ok := true
	for pair in [[561, "佛灯照耀", 47], [1179, "紫罗兰之力", 119], [2095, "超越", 195], [4825, "留步画饼", 848]]:
		var sp_a := XTianqiStateTip.find_spans(pair[1], XTianqiStateTip.extract_hints(XDB.rec("Skills", pair[0])))
		if sp_a.is_empty() or int(sp_a[0].state_id) != int(pair[2]):
			alias_ok = false
	var eff643 := XTianqiStateTip.effect_text(XDB.rec("States", 643))
	var eff1311 := XTianqiStateTip.effect_text(XDB.rec("States", 1311))
	_check("review_inc_state_tip_fixes",
		not sp103.is_empty() and int(sp103[0].state_id) == 12 and str(sp103[0].turns_override) == "3 回合"
		and not sp315.is_empty() and int(sp315[0].state_id) == 23
		and not sp731.is_empty() and int(sp731[0].state_id) == 19
		and not pd675.is_empty() and (pd675.kv_rows as Array).any(func(k): return str(k.label) == "回合" and str(k.text) == "3 回合")
		and alias_ok and not eff643.contains("系数") and eff1311.contains("+13%") and eff1311.contains("26%"),
		{"sp103": sp103, "sp315": sp315, "sp731": sp731, "pd675": pd675, "alias_ok": alias_ok, "eff643": eff643, "eff1311": eff1311})
	# T898 补扫断言（撤掉会红）：天虎令 7495/7496/7498/7501 实效值、4808/4811 弑神末段波及全体与单体＋溅射、16 招碎公式定稿、甚尔 10206 双抗、T871 7303/10069 定稿、双新角称号
	var flat_sk := func(sid: int) -> String:
		var rec := XDB.rec("Skills", sid)
		var card := XHelpCard.skin_card_data(XHelpCard.content(rec, "skill", false, 300.0), rec, null)
		var parts := [str(card.get("category_tag", {}).get("line", ""))]
		for sec in card.get("sections", []):
			for kv in sec.get("kv_rows", []):
				parts.append("%s:%s" % [str(kv.get("label", "")), str(kv.get("text", ""))])
		return " | ".join(PackedStringArray(parts))
	var s7495: String = flat_sk.call(7495)
	var s7496: String = flat_sk.call(7496)
	var s7498: String = flat_sk.call(7498)
	var s7501: String = flat_sk.call(7501)
	var s4808: String = flat_sk.call(4808)
	var s4811: String = flat_sk.call(4811)
	var s4813: String = flat_sk.call(4813)
	var s4814: String = flat_sk.call(4814)
	var s4816: String = flat_sk.call(4816)
	var flat_no_actor := func(sid: int) -> String:
		var old_c = XHelpCard.cost_actor
		var old_s = XHelpCard.scene_actor
		XHelpCard.cost_actor = null
		XHelpCard.scene_actor = null
		var rec := XDB.rec("Skills", sid)
		var d := XHelpCard.skin_card_data(XHelpCard.content(rec, "skill", false, 300.0), rec, null)
		XHelpCard.cost_actor = old_c
		XHelpCard.scene_actor = old_s
		return JSON.stringify(d.get("sections", []))
	var s7839_no_actor: String = flat_no_actor.call(7839)
	var s7854_no_actor: String = flat_no_actor.call(7854)
	var s10073_no_actor: String = flat_no_actor.call(10073)
	var s10483_no_actor: String = flat_no_actor.call(10483)
	var s10483_with_actor: String = JSON.stringify(_card(10483).get("sections", []))
	var s10509: String = flat_sk.call(10509)
	var s10206: String = flat_sk.call(10206)
	var s10069: String = flat_sk.call(10069)
	var s7303: String = flat_sk.call(7303)
	var s6027: String = flat_sk.call(6027)
	var s3631: String = flat_sk.call(3631)
	var s4748: String = flat_sk.call(4748)
	var fk_nick := str(XDB.rec("Actors", 181).get("nickname", ""))
	var mm_nick := str(XDB.rec("Actors", 182).get("nickname", ""))
	_check("t898_sweep_fixes_and_titles",
		s7495.contains("行动速度 +10%") and not s7495.contains("120%")
		and s7496.contains("物攻 +10%") and not s7496.contains("120%")
		and s7498.contains("双抗 +10%") and not s7498.contains("120%")
		and s7501.contains("暴击伤害 +30%") and not s7501.contains("200%")
		and s4808.contains("单体＋溅射") and s4808.contains("末段波及全体") and s4808.contains("罗天星耀") and not s4808.contains("心法邪练") and not s4808.contains("已含心法")
		and s4811.contains("单体＋溅射") and s4811.contains("末段波及全体") and s4811.contains("望舒御月") and not s4811.contains("心法邪练") and not s4811.contains("已含心法")
		and s4813.contains("单体＋溅射") and s4813.contains("末段波及全体") and s4813.contains("望舒御月") and not s4813.contains("已含心法")
		and s4814.contains("单体＋溅射") and s4814.contains("末段波及全体") and s4814.contains("魂武搅天") and not s4814.contains("已含心法")
		and s4816.contains("单体＋溅射") and s4816.contains("末段波及全体") and s4816.contains("魂武搅天") and not s4816.contains("心法邪练") and not s4816.contains("已含心法")
		and s7839_no_actor.contains("伤害随双攻成倍提升") and not s7839_no_actor.contains("÷")
		and s7854_no_actor.contains("按自身生命、魔法与双方双抗之比造成伤害") and not s7854_no_actor.contains("双抗差") and not s7854_no_actor.contains("÷")
		and s10073_no_actor.contains("每段伤害随双攻、暴击率与熟练提升 · 2 段") and not s10073_no_actor.contains("随暴击率与技能熟练提升") and not s10073_no_actor.contains("×25")
		and s10483_no_actor.contains("伤害随双攻、暴击率与剑诀进度提升") and s10483_with_actor.contains("伤害随双攻、暴击率与剑诀进度提升") and not s10483_with_actor.contains("约 双攻") and not s10483_with_actor.contains("另受剑诀进度")
		and s10509.contains("施放「天问三誓之人剑」后进入「三教极元」：元素伤害 +10%，本场战斗内有效") and not s10509.contains("双抗 +20%") and not s10509.contains("元素伤害 +50%")
		and s10206.contains("无视目标 10% 双抗（释魂刀自带 30%，不叠加）") and not s10206.contains("67%")
		and s10069.contains("累计命中 5 段爆发一次") and s7303.contains("倒下自动施放，不耗魔法")
		and s6027.contains("自身行动速度") and not s6027.contains("自己行动速度")
		and s3631.contains("自身行动速度") and not s3631.contains("自己行动速度")
		and s4748.contains("自身行动速度") and not s4748.contains("自己行动速度")
		and fk_nick == "银翼天空霸主" and mm_nick == "无尽噬龙暴君",
		{"7495": s7495, "7496": s7496, "7498": s7498, "7501": s7501, "4813": s4813, "4816": s4816, "7854": s7854_no_actor, "10483": s10483_with_actor, "10509": s10509, "6027": s6027, "3631": s3631, "4748": s4748})
	# T898续＋复核 P3-4／P3-7：风味句进淡色背景行不在附加、超赛1-4完整说明合为一节且「超赛1」不插空格整段可点、风遁 agi<=luk 改低伤短句、动态约数随角色属性更新、启封状态页收口（西游档一字不动）
	var c8015 := _card(8015)
	var c8015_secs := JSON.stringify(c8015.get("sections", []))
	var c10008_secs := JSON.stringify(_card(10008).get("sections", []))
	var c10563 := _card(10563)
	var c10563_secs := JSON.stringify(c10563.get("sections", []))
	var c10563_d: Array = c10563.get("detail_sections", [])
	var c10563_rows: Array = c10563_d[0].get("rows", []) if not c10563_d.is_empty() else []
	var sp10563 := XTianqiStateTip.find_spans("变身「超赛1」", XTianqiStateTip.extract_hints(XDB.rec("Skills", 10563)))
	_check("t898_flavor_desc_and_saiyan_merge",
		str(c8015.get("desc", "")).contains("抡起斧头就砍") and not c8015_secs.contains("抡起斧头就砍")
		and c10008_secs.contains("自身眩晕 1 回合") and not c10008_secs.contains("趴下")
		and c10563_secs.contains("「超赛1」") and not c10563_secs.contains("「超赛 1」")
		and sp10563.size() == 1 and str(sp10563[0].name) == "超赛1" and int(sp10563[0].state_id) == 2771
		and c10563_rows.size() == 1 and str(c10563_rows[0].get("text", "")).begins_with("超赛1："),
		{"8015_desc": c8015.get("desc", ""), "10563_secs": c10563_secs, "sp10563": sp10563, "10563_rows": c10563_rows})
	var a_dyn := s.actor(1)
	var base_7839 := JSON.stringify(XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", 7839), "skill", false, 300.0), XDB.rec("Skills", 7839), a_dyn))
	var old_wpn = a_dyn.equips[0] if not a_dyn.equips.is_empty() else null
	if a_dyn.equips.is_empty():
		a_dyn.equips.append(null)
	a_dyn.equips[0] = XGear.template("weapon", 1854)
	var high_7839 := JSON.stringify(XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", 7839), "skill", false, 300.0), XDB.rec("Skills", 7839), a_dyn))
	a_dyn.equips[0] = old_wpn
	var rx_mul := RegEx.create_from_string("约 双攻 ×(\\d+\\.\\d)")
	var m1 := rx_mul.search(base_7839)
	var m2 := rx_mul.search(high_7839)
	# P3-4：风遁 7842 幸运不低于敏捷时写「敏捷不高于幸运时伤害很低 · 5 段」
	var low_wind_a := _actor(1)
	low_wind_a.add_param(7, 5000.0)
	var wind_low := XTianqiSkillCategory._approx_damage(7842, low_wind_a)
	low_wind_a.add_param(7, -5000.0)
	_check("t898_dynamic_approx_updates_with_stats",
		m1 != null and m2 != null and float(m2.get_string(1)) > float(m1.get_string(1))
		and not base_7839.contains("÷") and not high_7839.contains("÷")
		and wind_low == "敏捷不高于幸运时伤害很低 · 5 段",
		{"m1": m1.get_string(0) if m1 != null else base_7839, "m2": m2.get_string(0) if m2 != null else high_7839, "wind_low": wind_low})
	var st_a := s.actor(1)
	var tq_ops := XSkinStatusPage.body_ops(st_a, 0)
	var tq_txts: Array = tq_ops.filter(func(op): return str(op[0]) == "text").map(func(op): return str(op[1]))
	var tq_p1_ops := XSkinStatusPage.body_ops(st_a, 1)
	var tq_p1_txts: Array = tq_p1_ops.filter(func(op): return str(op[0]) == "text").map(func(op): return str(op[1]))
	var dim_hex := "#" + XUiSkin.TEXT_3.to_html(false)
	var has_dim_zero: bool = tq_ops.any(func(op): return str(op[0]) == "text" and str(op[1]) == "0%" and str(op[8]) == dim_hex)
	var has_dim_100: bool = tq_ops.any(func(op): return str(op[0]) == "text" and str(op[1]) == "100%" and str(op[8]) == dim_hex)
	var p1_mp_dim: bool = tq_p1_ops.any(func(op): return str(op[0]) == "text" and str(op[1]) == "魔法类消耗" and str(op[8]) == dim_hex)
	_check("t898_status_page_tq_cleanup",
		tq_txts.has("物攻") and tq_txts.has("魔攻") and tq_txts.has("物抗") and tq_txts.has("魔抗")
		and tq_txts.has("生命回复") and tq_txts.has("魔法回复") and tq_txts.has("TP 回复") and tq_txts.has("TP 充能") and tq_txts.has("受疗") and tq_txts.has("药剂效果")
		and not tq_txts.has("物理攻击") and not tq_txts.has("生命恢复速率") and not tq_txts.has("能量自动回复率") and not tq_txts.has("特技补充率")
		and tq_p1_txts.has("魔法类消耗") and not tq_p1_txts.has("魔法消耗") and p1_mp_dim
		and has_dim_zero and has_dim_100,
		{"txts": tq_txts.slice(0, 30), "p1": tq_p1_txts, "dim0": has_dim_zero, "dim100": has_dim_100, "p1_mp_dim": p1_mp_dim})
	# T944 状态弹窗：真受首领每回合 5% 封顶的持续扣血写「对首领每回合上限 5%」且不叠两遍；自损／面板型／元素灼烧不误加
	var tip_cap_ok := []
	for sid in [164, 54, 243, 35, 95, 522, 21, 19, 248, 253, 613, 824]:
		var pd := XTianqiStateTip.popup_data(sid)
		var eff := str(pd.get("effect", ""))
		if eff.count("对首领每回合上限 5%") != 1 or eff.contains("首领最多"):
			tip_cap_ok.append([sid, eff])
	for sid in [481, 2567, 487, 10801]:  # 内裤自损、界王拳自损、骨毒按施加者生命、元素灼烧不封顶
		var pd2 := XTianqiStateTip.popup_data(sid)
		var eff2 := str(pd2.get("effect", ""))
		if eff2.contains("对首领每回合上限") or eff2.contains("首领最多"):
			tip_cap_ok.append(["should_not_cap", sid, eff2])
	var h732 := XTianqiStateTip.extract_hints(XDB.rec("Weapons", 732))
	_check("t944_state_tip_boss_dot_cap", tip_cap_ok.is_empty() and h732.has(54), {"bad": tip_cap_ok, "h732": h732})


func _card(sid: int) -> Dictionary:
	var a := _actor(1)
	XHelpCard.cost_actor = a
	var d := XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", sid), "skill", false, 300.0), XDB.rec("Skills", sid), a)
	XHelpCard.cost_actor = null
	return d


## 第四轮复核返修：编号和法宝撞上的技能、「挂」后面的状态名、重复的行、和招名一样的简介、属性写在数字前面
func _check_round4(s: XState) -> void:
	var fabao := []
	for sid in range(4543, 4553) + [8101, 8102, 4047, 4048]:
		var rec := XDB.rec("Skills", sid)
		var txt := JSON.stringify(_card(sid))
		for w in ["法宝", "止戈环", "璇玑星盘", "太虚灵甲", "装备效果"]:
			if txt.contains(w) and not JSON.stringify([rec.get("name"), rec.get("description"), rec.get("note")]).contains(w):
				fabao.append([sid, w])
		if XHelpCard.content(rec, "skill", false, 300.0) != XHelpCard.content(rec, "", false, 300.0):
			fabao.append([sid, "不给类别时不一样"])
	_check("r4_skill_not_taken_as_fabao", fabao.is_empty(), fabao)
	_check("r4_armor_still_fabao", JSON.stringify(XHelpCard.content(XDB.rec("Armors", 4549), "armor", false, 300.0)).contains("法宝") and XTianqiGear.element_fabao_view(XDB.rec("Skills", 4549)) == XDB.rec("Skills", 4549))
	var gua := []
	for sid in [5576, 5577]:
		var hints := XTianqiStateTip.extract_hints(XDB.rec("Skills", sid))
		for t in ["首段挂「戮仙印记」", "首段施加「戮仙印记」", "首段挂上「戮仙印记」"]:
			if not XTianqiStateTip.find_spans(t, hints).any(func(x): return str(x.name) == "戮仙印记"):
				gua.append([sid, t])
	if XTianqiStateTip.find_spans("首段挂「戮仙印记」", []).is_empty():  # 不是本招数据里写明的状态，靠「挂」字领着认
		gua.append("没有线索时")
	var mark := str(XTianqiStateTip.popup_data(1067).get("effect", ""))
	_check("r4_mark_name_clickable", gua.is_empty() and mark == "受到「金蛟剪·断魂」「双蛟逐月」的伤害 ×4", [gua, mark])
	var kv := func(sid: int) -> Array:
		var out := []
		for sec in _card(sid).sections:
			for k in sec.get("kv_rows", []):
				out.append(str(k.text))
		return out
	var k5737: Array = kv.call(5737)
	_check("r4_once_written_once", "\n".join(k5737).count("每场限 1 次") == 1, k5737)
	var k222: Array = kv.call(222)
	_check("r4_no_crit_written_once", k222.filter(func(t): return t.contains("暴击")) == ["不可暴击"] and not "".join(k222).contains("纯粹伤害"), k222)
	var bad := []
	for sid in [73, 108, 306, 4550, 7303]:
		var ks: Array = kv.call(sid)
		if ks.any(func(t): return t.contains("暴击")):
			bad.append([sid, ks])
	_check("r4_support_no_crit_line", bad.is_empty(), bad)
	_check("r4_desc_same_as_name_hidden", XTianqiSkillCategory.skill_desc({"id": 99999, "name": "圣光术"}, "圣光术。") == "" and XTianqiSkillCategory.skill_desc({"id": 99999, "name": "圣光术"}, "圣光照耀。") == "圣光照耀。" and str(_card(7307).get("desc", "")) == "", _card(7307).get("desc"))
	var order := []
	for c in [["回复 20% 生命", "回复生命 20%"], ["回复 5% 生命、魔法", "回复生命、魔法各 5%"], ["失去 8% 最大生命", "失去最大生命 8%"],
			["每少 10% 魔法，伤害 +2%", "每少 10% 魔法，伤害 +2%"], ["每 10% 最大生命 +10%", "每 10% 最大生命 +10%"], ["每损失 1% 生命 +1%", "每损失 1% 生命 +1%"],
			["附带 10% 生命储备", "附带 10% 生命储备"], ["最大生命 20%", "最大生命 20%"]]:
		var got := XTianqiSkillCategory._stat_first(c[0])
		if got != c[1]:
			order.append([c[0], got])
	_check("r4_stat_before_number", order.is_empty(), order)
	_check("r4_left_word", XSkinBattle.left_word() == "用后剩", XSkinBattle.left_word())
	var xy := XState.new_game(3, 2, [])
	XState._become_current(xy)
	_check("r4_left_word_xiyou", XSkinBattle.left_word() == "用完剩", XSkinBattle.left_word())
	XState._become_current(s)


## Kyo 12-24 状态点击弹窗专项：数据实读一致、≥44px 热区、安全区防遮挡、切换与关闭、键盘焦点、战斗中不误放技能、不套娃
func _check_state_popup_and_battle_safety(s: XState) -> void:
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var was_lv := XTianqiSkillLevel.ENABLED
	var was_pk := XTianqiSkillPeak.ENABLED
	XTianqiSkillLevel.ENABLED = true
	XTianqiSkillPeak.ENABLED = true
	var a99 := _actor(99)
	a99.level = 80
	a99.learn_skill(8029)
	XSkillMastery._write(a99, 8029, 3, 2.0)
	# 1. 卡片绘制后应识别出三个状态热区，且热区高 >= 44
	var card := XSkinCard.new()
	card.position = Vector2(880, 90)
	card.size = Vector2(360, 560)
	card.fold = true
	add_child(card)
	XHelpCard.cost_actor = a99
	var d8029 := XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", 8029), "skill", false, 300.0), XDB.rec("Skills", 8029), a99)
	XHelpCard.cost_actor = null
	card.setup(d8029)
	await _frames(3)
	var hits := card.state_hits()
	var hit_names := hits.map(func(h): return str(h.name))
	var all_h44 := not hits.is_empty() and hits.all(func(h): return (h.hit_rect as Rect2).size.y >= 44.0)
	_check("state_hits_and_touch_size",
		hit_names.has("阴阳五雷") and hit_names.has("阳五雷蚀") and hit_names.has("阴五雷蚀") and all_h44,
		{"names": hit_names, "min_h": hits.map(func(h): return (h.hit_rect as Rect2).size.y)})
	# 2. 点开阴五雷蚀（1374）：实读数据一致、弹窗不盖住点击行且在视口安全区内
	var yin_hit: Dictionary = hits.filter(func(h): return str(h.name) == "阴五雷蚀")[0]
	card.open_state_popup(int(yin_hit.state_id), yin_hit.rect, false)
	await _frames(2)
	var pdata := card.state_popup_data()
	var prect := card.state_popup_rect()
	var anchor_g := Rect2(card.get_global_rect().position + (yin_hit.rect as Rect2).position, (yin_hit.rect as Rect2).size)
	var vp := card.get_viewport_rect().size
	var no_overlap := not prect.intersects(anchor_g)
	var in_safe := prect.position.x >= 15.0 and prect.position.y >= 15.0 and prect.end.x <= vp.x - 15.0 and prect.end.y <= vp.y - 15.0
	var want_cleanse_1374 := "可净化" if XTianqiElementEffects.cleanseable_debuff(1374) else "不可净化"
	var p7 := XTianqiStateTip.popup_data(7)  # 愤怒：真正可净化减益
	var p7_cleanse_ok: bool = (p7.get("kv_rows", []) as Array).any(func(k): return str(k.label) == "净化" and str(k.text) == "可净化")
	_check("state_popup_data_and_placement",
		card.open_state_id() == 1374
		and str(pdata.get("name", "")) == "阴五雷蚀"
		and str(pdata.get("effect", "")).contains("黑暗承伤 +10%")
		and (pdata.get("kv_rows", []) as Array).any(func(k): return str(k.label) == "回合" and str(k.text) == "3 回合")
		and (pdata.get("kv_rows", []) as Array).any(func(k): return str(k.label) == "净化" and str(k.text) == want_cleanse_1374)
		and p7_cleanse_ok
		and no_overlap and in_safe,
		{"data": pdata, "p7_ok": p7_cleanse_ok, "prect": prect, "anchor_g": anchor_g, "vp": vp})
	# 3. 切技能自动关闭；键盘焦点移动 + 确定打开 + 取消关闭
	XHelpCard.cost_actor = s.actor(2)
	var d504 := XHelpCard.skin_card_data(XHelpCard.content(XDB.rec("Skills", 504), "skill", false, 300.0), XDB.rec("Skills", 504), s.actor(2))
	XHelpCard.cost_actor = null
	card.setup(d504)
	await _frames(2)
	var closed_on_switch := card.open_state_id() == 0
	var ke_i := InputEventKey.new()
	ke_i.keycode = KEY_I
	ke_i.pressed = true
	card._input(ke_i)
	var focused := card._state_focus == 0
	var ke_ok := InputEventAction.new()
	ke_ok.action = "ui_accept"
	ke_ok.pressed = true
	card._input(ke_ok)
	var opened_by_key := card.open_state_id() == 7  # 绿光普照挂 7 愤怒
	var ke_ok_up := InputEventAction.new()
	ke_ok_up.action = "ui_accept"
	ke_ok_up.pressed = false
	card._input(ke_ok_up)
	var ke_esc := InputEventAction.new()
	ke_esc.action = "ui_cancel"
	ke_esc.pressed = true
	card._input(ke_esc)
	var closed_by_key := card.open_state_id() == 0
	var jb_back := InputEventJoypadButton.new()
	jb_back.button_index = JOY_BUTTON_BACK
	jb_back.pressed = true
	var back_not_stolen := not XSkinCard._is_state_focus_key(jb_back)
	_check("state_popup_switch_and_keyboard",
		closed_on_switch and focused and opened_by_key and closed_by_key and back_not_stolen,
		{"closed_on_switch": closed_on_switch, "focused": focused, "opened_by_key": opened_by_key, "closed_by_key": closed_by_key, "back_not_stolen": back_not_stolen})
	card.queue_free()
	await _frames(2)
	# 4. P1-2 & P2-5 & P3-3：真 XBattleScene 实测（单按、长按连发确定／取消、I+长按确定打开、上下／Shift 拦截、右键／鼠标／触屏关窗），监听 _picked 绝不误放技能
	var a2_b := s.actor(2)
	a2_b.change_level_mv(80)
	a2_b.learn_skill(504)
	a2_b.learn_skill(102)
	a2_b.mp = float(a2_b.mmp)
	XMessageBox.auto = true
	var b := XBattleScene.new()
	b.setup(2, true, false, XDB.map(5))
	add_child(b)
	for _i in 600:
		if b.cmd_win != null:
			break
		await get_tree().process_frame
	XMessageBox.auto = false
	await _frames(6)
	if b.cmd_win != null:
		b.cmd_win.active = false
		b.cmd_win.visible = false
	XSkinBattle.help_open = true
	var blist: Array = b.logic.battle_skills(a2_b).filter(func(x): return int(x.stypeId) == int(XDB.rec("Skills", 504).stypeId))
	b._active = a2_b
	var picked_events := []
	b._picked.connect(func(v): picked_events.append(v))
	b._pick_from_list(a2_b, blist, false, maxi(0, blist.find_custom(func(x): return int(x.id) == 504)))
	await _frames(6)
	var bcard: XSkinCard = b.help_card.skin_card if b.help_card != null else null
	var vp_b := get_viewport()
	var make_key := func(kc: int, pressed: bool, echo := false) -> InputEventKey:
		var ev := InputEventKey.new()
		ev.keycode = kc
		ev.physical_keycode = kc
		ev.pressed = pressed
		ev.echo = echo
		return ev
	var real_battle_ok := bcard != null and b.list_win != null and not bcard.state_hits().is_empty()
	var detail_b := {}
	if real_battle_ok:
		var h0: Dictionary = bcard.state_hits()[0]
		# (a) 弹窗开着，按确定关掉后不松手连续 echo：不触发 _picked
		bcard.open_state_popup(int(h0.state_id), h0.rect, false)
		await _frames(2)
		vp_b.push_input(make_key.call(KEY_ENTER, true, false))
		vp_b.push_input(make_key.call(KEY_ENTER, true, true))
		vp_b.push_input(make_key.call(KEY_ENTER, true, true))
		vp_b.push_input(make_key.call(KEY_ENTER, false, false))
		await _frames(2)
		detail_b["hold_accept_close"] = bcard.open_state_id() == 0 and picked_events.is_empty()
		# (b) 弹窗开着，按取消关掉后不松手连续 echo：不退出技能列表（_picked 为空）
		bcard.open_state_popup(int(h0.state_id), h0.rect, false)
		await _frames(2)
		vp_b.push_input(make_key.call(KEY_ESCAPE, true, false))
		vp_b.push_input(make_key.call(KEY_ESCAPE, true, true))
		vp_b.push_input(make_key.call(KEY_ESCAPE, false, false))
		await _frames(2)
		detail_b["hold_cancel_close"] = bcard.open_state_id() == 0 and picked_events.is_empty()
		# (c) 按 I 聚焦状态 → 按住确定打开弹窗不松手连续 echo：弹窗保持打开、不触发 _picked
		vp_b.push_input(make_key.call(KEY_I, true, false))
		vp_b.push_input(make_key.call(KEY_I, false, false))
		vp_b.push_input(make_key.call(KEY_ENTER, true, false))
		vp_b.push_input(make_key.call(KEY_ENTER, true, true))
		vp_b.push_input(make_key.call(KEY_ENTER, true, true))
		vp_b.push_input(make_key.call(KEY_ENTER, false, false))
		await _frames(2)
		detail_b["i_hold_accept_open"] = bcard.open_state_id() == int(h0.state_id) and picked_events.is_empty()
		# (d) 弹窗开着按上下键与 Shift：列表索引不变、弹窗仍开着
		var idx_before: int = b.list_win.index
		vp_b.push_input(make_key.call(KEY_DOWN, true, false))
		vp_b.push_input(make_key.call(KEY_DOWN, false, false))
		vp_b.push_input(make_key.call(KEY_SHIFT, true, false))
		vp_b.push_input(make_key.call(KEY_SHIFT, false, false))
		await _frames(2)
		detail_b["block_nav_shift"] = bcard.open_state_id() == int(h0.state_id) and b.list_win.index == idx_before and picked_events.is_empty()
		# (e) 右键关闭弹窗且不触发 _picked
		var rmb := InputEventMouseButton.new()
		rmb.button_index = MOUSE_BUTTON_RIGHT
		rmb.pressed = true
		rmb.position = Vector2(20, 20)
		vp_b.push_input(rmb)
		var rmb_up := InputEventMouseButton.new()
		rmb_up.button_index = MOUSE_BUTTON_RIGHT
		rmb_up.pressed = false
		rmb_up.position = Vector2(20, 20)
		vp_b.push_input(rmb_up)
		await _frames(2)
		detail_b["rmb_close"] = bcard.open_state_id() == 0 and picked_events.is_empty()
		# (f) 鼠标左键点列表区域空白／触屏点空白：只关弹窗不触发 _picked
		bcard.open_state_popup(int(h0.state_id), h0.rect, false)
		await _frames(2)
		var lmb := InputEventMouseButton.new()
		lmb.button_index = MOUSE_BUTTON_LEFT
		lmb.pressed = true
		lmb.position = Vector2(100, 100)
		vp_b.push_input(lmb)
		var lmb_up := InputEventMouseButton.new()
		lmb_up.button_index = MOUSE_BUTTON_LEFT
		lmb_up.pressed = false
		lmb_up.position = Vector2(100, 100)
		vp_b.push_input(lmb_up)
		await _frames(2)
		detail_b["lmb_close"] = bcard.open_state_id() == 0 and picked_events.is_empty()
		bcard.open_state_popup(int(h0.state_id), h0.rect, false)
		await _frames(2)
		var tch := InputEventScreenTouch.new()
		tch.index = 0
		tch.pressed = true
		tch.position = Vector2(100, 100)
		vp_b.push_input(tch)
		var tch_up := InputEventScreenTouch.new()
		tch_up.index = 0
		tch_up.pressed = false
		tch_up.position = Vector2(100, 100)
		vp_b.push_input(tch_up)
		await _frames(2)
		detail_b["touch_close"] = bcard.open_state_id() == 0 and picked_events.is_empty()
	b.queue_free()
	XSkinBattle.reset_help()
	await _frames(2)
	var after_battle_accept := real_battle_ok and detail_b.values().all(func(v): return bool(v))
	# 5. D516 档次+用途双组叠加筛选验证
	var a2_p := s.actor(2)
	a2_p.learn_skill(504)  # 玄技 · 伤害
	a2_p.learn_skill(313)  # 天技 · 复活
	a2_p.learn_skill(102)  # 凡技 · 伤害
	var sp := XSkillScene.new()
	sp.actor_index = s.party.find(2)
	add_child(sp)
	await _frames(3)
	sp.type_index = maxi(0, sp.types().find(int(XDB.rec("Skills", 504).stypeId)))
	sp.mode = "list"
	sp.toggle_skill_filter("tier", "xuanji")
	var only_xj := sp.entries().all(func(x): return XTianqiSkillCategory.tier_of(a2_p, int(x.id)) == "xuanji")
	sp.toggle_skill_filter("role", "revive")
	var combo_empty := sp.entries().is_empty()
	sp.toggle_skill_filter("tier", "tianji")  # 切换档次为天技，与复活叠加命中 313
	var combo_tianji_rev := not sp.entries().is_empty() and sp.entries().all(func(x): return XTianqiSkillCategory.tier_of(a2_p, int(x.id)) == "tianji" and XTianqiSkillCategory.role_of(a2_p, int(x.id)) == "revive")
	sp.toggle_skill_filter("tier", "tianji")  # 取消档次，只留复活
	var only_rev := not sp.entries().is_empty() and sp.entries().all(func(x): return XTianqiSkillCategory.role_of(a2_p, int(x.id)) == "revive")
	sp.toggle_skill_filter("all", "")
	sp.queue_free()
	await _frames(2)
	_check("battle_no_miscast_and_dual_filter", after_battle_accept and only_xj and combo_empty and combo_tianji_rev and only_rev,
		{"detail_b": detail_b, "picked": picked_events, "only_xj": only_xj, "combo_empty": combo_empty, "combo_tianji_rev": combo_tianji_rev, "only_rev": only_rev})
	XTianqiSkillLevel.ENABLED = was_lv
	XTianqiSkillPeak.ENABLED = was_pk
	XUiSkin.FORCE = false
	XUiSkin.motion_override = -1


func _check_t898_tail2(s: XState) -> void:
	XState._become_current(s)
	XTianqiStateTip.clear_cache()
	var tbl = XDB.table("States")
	var re_harm := RegEx.create_from_string("(?i)<passiveHarmRi:\\s*([+-]?[\\d.]+)")
	var re_crharm := RegEx.create_from_string("(?i)<passiveCrHarmRi:\\s*([+-]?[\\d.]+)")
	var re_steal := RegEx.create_from_string("(?i)<DBHPLSteal:\\s*([+-]?[\\d.]+)%?>")
	var re_amp := RegEx.create_from_string("(?i)<Element Amplify\\s*\\d+\\s*:\\s*([+-]?[\\d.]+)%?>")
	var mult_leak := []
	var flipped := []
	for i in range(2, tbl.size()):
		var st := XDB.rec("States", i)
		if st.is_empty():
			continue
		var nm := str(st.get("name", "")).strip_edges()
		if nm == "" or nm.is_valid_int() or nm.contains("战斗形象") or nm.contains("战斗换图") or nm.contains("视觉辅助"):
			continue
		var eff := XTianqiStateTip.effect_text(st)
		if eff.contains("倍率"):
			mult_leak.append([i, nm, eff])
		if eff == "" and not XSideStatus.visible_state(st):
			continue
		var kind := XSideStatus.state_kind(st, false)
		var note := str(st.get("note", ""))
		var pos := false
		var neg := false
		if int(st.get("restriction", 0)) > 0:
			neg = true
		if st.get("dot") is Dictionary and not (st.dot as Dictionary).is_empty():
			if bool(st.dot.get("healing", false)):
				pos = true
			else:
				neg = true
		for e in st.get("effects", []):
			if e is Dictionary:
				var op := str(e.get("op", ""))
				if op == "poison_tick":
					neg = true
				elif op == "revive" or (op == "value_query" and str(e.get("query", "")) == "element_contains"):
					pos = true
				elif op == "mul" and str(e.get("phase", "")) == "confirm":
					if float(e.get("k", 1.0)) < 1.0 - 1e-6:
						neg = true
					elif float(e.get("k", 1.0)) > 1.0 + 1e-6:
						pos = true
				elif op == "mul" and str(e.get("phase", "")) == "react":
					if float(e.get("k", 1.0)) > 1.0 + 1e-6:
						neg = true
					elif float(e.get("k", 1.0)) < 1.0 - 1e-6:
						pos = true
		for tr in st.get("traits", []):
			var c := int(tr.get("code", 0))
			var d := int(tr.get("dataId", 0))
			var v := float(tr.get("value", 0.0))
			match c:
				21:
					if v < 1.0 - 1e-6: neg = true
					elif v > 1.0 + 1e-6: pos = true
				22:
					if v < -1e-6: neg = true
					elif v > 1e-6: pos = true
				23:
					if d in [1, 2, 3, 5, 9]:
						if v < 1.0 - 1e-6: neg = true
						elif v > 1.0 + 1e-6: pos = true
					elif d in [4, 6, 7, 8]:
						if v > 1.0 + 1e-6: neg = true
						elif v < 1.0 - 1e-6: pos = true
				11:
					if d == 10:
						if v < 1.0 - 1e-6: neg = true
						elif v > 1.0 + 1e-6: pos = true
					else:
						if v > 1.0 + 1e-6: neg = true
						elif v < 1.0 - 1e-6: pos = true
				12, 13:
					if v > 1.0 + 1e-6: neg = true
					elif v < 1.0 - 1e-6: pos = true
				14, 34, 43, 61: pos = true
				42, 44: neg = true
				62:
					if d in [1, 2]: pos = true
		for gv in XPower.state_params(st):
			if float(gv) < -1e-6: neg = true
			elif float(gv) > 1e-6: pos = true
		for mh in re_harm.search_all(note):
			if float(mh.get_string(1)) < -1e-6: neg = true
			elif float(mh.get_string(1)) > 1e-6: pos = true
		for mc in re_crharm.search_all(note):
			if float(mc.get_string(1)) < -1e-6: neg = true
			elif float(mc.get_string(1)) > 1e-6: pos = true
		for ms in re_steal.search_all(note):
			if float(ms.get_string(1)) < 100.0 - 1e-6: neg = true
			elif float(ms.get_string(1)) > 100.0 + 1e-6: pos = true
		for ma in re_amp.search_all(note):
			if float(ma.get_string(1)) < -1e-6: neg = true
			elif float(ma.get_string(1)) > 1e-6: pos = true
		var want_neg_k := "常驻" if XSideStatus.is_perm_state(st) else "减益"
		if neg and not pos and kind != want_neg_k and not XSideStatus._TIANQI_KIND_OVERRIDE.has(i):
			flipped.append(["bad_as_good", i, nm, kind])
		if pos and not neg and kind == "减益":
			flipped.append(["good_as_bad", i, nm, kind])
	# 守住 20 个混合减益（15 个主体减益 + 5 个实查挂给敌人的混合状态）与 32 个己方混合增益、典型纯减益与架势增益
	# T955 拍板 3：不可净化常驻负面归「常驻」页签，但颜色仍用负面色 COL_DEBUFF
	var want_abn := [
		5, 138, 261, 618, 625, 851, 968, 969, 992, 1052, 1268, 1385, 1609, 1833, 2776,
		789, 816, 818, 825, 1643,
		48, 53, 54, 95, 164, 243, 615, 763, 770, 771, 820, 821, 822, 827, 1067, 2787,
	]
	var want_buf := [
		637, 651, 652, 653, 667, 674, 697, 740, 748, 790, 810, 815, 819, 843, 847, 1020,
		1224, 1225, 1303, 1304, 1526, 1787, 1788, 1790, 1791, 1838, 2014, 2019, 2020, 2441, 2567, 2770,
		803, 1309, 2697, 2765, 2766, 2767, 2768, 2769, 2786,
	]
	for sid in want_abn:
		var pd := XTianqiStateTip.popup_data(sid)
		var wk := "常驻" if XSideStatus.is_perm_state(XDB.rec("States", sid)) else "减益"
		if str(pd.get("kind", "")) != wk or not (pd.get("color", Color.WHITE) as Color).is_equal_approx(XTianqiStateTip.COL_DEBUFF):
			flipped.append(["want_abn", sid, pd.get("name", ""), pd.get("kind", ""), wk])
	for sid in want_buf:
		var pd := XTianqiStateTip.popup_data(sid)
		if str(pd.get("kind", "")) != "增益":
			flipped.append(["want_buf", sid, pd.get("name", ""), pd.get("kind", "")])
	# P3-16：钉死的状态号，不跟着上面的规则走。毒、灼、撕裂扣血的是减益（常驻扣血 1705 归常驻＋负面色）；每回合回血的是增益；846 心法给全队的是增益
	for pin in [[35, "减益"], [54, "减益"], [95, "减益"], [164, "减益"], [181, "减益"], [243, "减益"], [487, "减益"], [1819, "减益"], [1705, "常驻"], [834, "减益"], [55, "增益"], [117, "增益"], [185, "增益"], [902, "增益"], [846, "增益"], [847, "增益"]]:
		if str(XTianqiStateTip.popup_data(pin[0]).get("kind", "")) != pin[1]:
			flipped.append(["pin", pin, XTianqiStateTip.popup_data(pin[0]).get("kind", "")])
	if str(XTianqiStateTip.popup_data(1524).get("kind", "")) != "常驻":
		flipped.append(["want_perm", 1524, XTianqiStateTip.popup_data(1524).get("kind", "")])
	# 己方带代价增益弹窗正文照常保留代价
	var eff2567 := str(XTianqiStateTip.popup_data(2567).get("effect", ""))
	var eff653 := str(XTianqiStateTip.popup_data(653).get("effect", ""))
	var cost_kept := eff2567.contains("每回合损失生命 5%") and eff653.contains("受疗 ×0.5") and eff653.contains("全闪避 −20%")
	_check("t898_tail2_state_kind_full_scan", flipped.is_empty() and cost_kept, {"flipped": flipped, "cost_kept": cost_kept})
	# 2. 弹窗与装备卡用词统一：全表 0 处残余「倍率」，典型状态与装备卡写法一致
	var e54 := str(XTianqiStateTip.popup_data(54).get("effect", ""))
	var e53 := str(XTianqiStateTip.popup_data(53).get("effect", ""))
	var e543 := str(XTianqiStateTip.popup_data(543).get("effect", ""))
	var e405 := str(XTianqiStateTip.popup_data(405).get("effect", ""))
	var e1083 := str(XTianqiStateTip.popup_data(1083).get("effect", ""))
	var e1385 := str(XTianqiStateTip.popup_data(1385).get("effect", ""))
	var word_ok := mult_leak.is_empty() \
		and e54.contains("受疗 ×0.8") and not e54.contains("治疗效果倍率") and e54.contains("对首领每回合上限 5%") \
		and e53 == "受疗 −40%，下回合 −30%；再次受重伤刷新并加重 10%（上限 −60%）；吸血不受影响" and e543 == "魔耗 ×3" and e405 == "所有元素承伤 +80%" \
		and e1083.contains("仇恨 ×10") and e1083.contains("免疫死亡") \
		and e1385.contains("药剂回复 ×0") and e1385.contains("充能 ×0") and not e1385.contains("生命再生-1000%")
	_check("t898_tail2_popup_wording_unified", word_ok, {"mult_leak": mult_leak.slice(0, 5), "e54": e54, "e53": e53, "e543": e543, "e405": e405})
	# 3. 折行前上色：W:732 含「邪毒入体」和「最大生命 29%」时，按字符在「最大生命」与「29%」间断开，两段均保留生命红而非白色
	var sample := "目标附加「邪毒入体」　每回合受到最大生命 29% 持续伤害（对首领每回合上限 5%），受疗 ×0.8，整场战斗"
	var st_sp := XTianqiStateTip.find_spans(sample, [54])
	var col_sp := XSkinCard._build_state_color_spans(sample, XUiSkin.TEXT, st_sp)
	var hp_col: Color = XStatText.COLORS["hp"]
	var split_at := sample.find("29%")
	var color_at := func(pos: int) -> Color:
		var acc := 0
		for sp in col_sp:
			var sl := str(sp[0]).length()
			if pos >= acc and pos < acc + sl:
				return sp[1] as Color
			acc += sl
		return Color.BLACK
	var c_state: Color = color_at.call(sample.find("邪毒入体"))
	var c_before: Color = color_at.call(sample.find("最大生命"))
	var c_after: Color = color_at.call(split_at)
	var wrap_ok := c_state.is_equal_approx(XTianqiStateTip.COL_DEBUFF) \
		and c_before.is_equal_approx(hp_col) and c_after.is_equal_approx(hp_col)
	_check("t898_tail2_wrap_keeps_stat_color", wrap_ok, {"c_state": c_state.to_html(false), "c_before": c_before.to_html(false), "c_after": c_after.to_html(false)})
	# 4. 西游档隔离与缓存不串：切西游档 ST 54 仍按原规则返增益，切回启封返减益
	var xy := XState.new_game(3, 2, [])
	XState._become_current(xy)
	var xy_54 := XSideStatus._kind_cached(54, XDB.rec("States", 54), false)
	XState._become_current(s)
	var tq_54 := XSideStatus._kind_cached(54, XDB.rec("States", 54), false)
	_check("t898_tail2_xiyou_cache_isolated", xy_54 == "增益" and tq_54 == "减益", {"xy_54": xy_54, "tq_54": tq_54})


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
