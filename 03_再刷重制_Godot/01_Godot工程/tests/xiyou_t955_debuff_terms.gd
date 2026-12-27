extends Node
## T955 专项验收：启封「减益／异常」用词统一（方案 A）、常驻负面归常驻页签且保留负面色、
## 吸血词条两层封顶与名刀 饮血 20% 封顶、三大回退开关、全库减益页签净化核查、西游档零差异与双端截图。

var results := []
var shots_dir := ""
var shot_mode := ""


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", str(detail))


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots_dir = a.substr(8)
		elif a.begins_with("--mode="):
			shot_mode = a.substr(7)


func _ready() -> void:
	_parse_args()
	await _run()
	var passed := 0
	for r in results:
		if r.passed:
			passed += 1
	print("TEST_RESULT=%s" % JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit(0 if passed == results.size() else 1)


func _new_tianqi() -> XState:
	var s := XTianqi.start_new_game(0, "plague", [1, 2, 3, 4])
	XState._become_current(s)
	return s


func _card_plain(obj: Dictionary, kind: String) -> String:
	return XHelpCard.plain("\n".join(XHelpCard.content(obj, kind).map(func(r): return str(r[0]))))


func _run() -> void:
	var s := _new_tianqi()
	var a0: XActor = s.actor(1)
	XHelpCard.cost_actor = a0

	# ---- 1. 场景一：技能卡（≥3 处） ----
	var sk4845 := _card_plain(XDB.rec("Skills", 4845), "skill")
	var sk5691 := _card_plain(XDB.rec("Skills", 5691), "skill")
	var sk10624 := _card_plain(XDB.rec("Skills", 10624), "skill")
	var sk5928 := _card_plain(XDB.rec("Skills", 5928), "skill")
	_check("skill_4845_debuff_state", sk4845.contains("减益状态") and not sk4845.contains("异常状态"), sk4845)
	_check("skill_5691_cleanse", sk5691.contains("净化自身减益") and not sk5691.contains("清除自身减益"), sk5691)
	_check("skill_10624_unpurgable", sk10624.contains("不可净化") and not sk10624.contains("不可驱散"), sk10624)
	_check("skill_5928_code_scope", sk5928.contains("目标减益状态每个 +3%"), sk5928)
	var fk_red := str(XDB.rec("Skills", XTianqiFukong.FK_RED_ACTIVITY).get("note", ""))
	var fk_roar := str(XDB.rec("Skills", XTianqiFukong.MM_DRAGON_ROAR).get("note", ""))
	_check("skill_fukong_elem_abnormal", fk_red.contains("免疫元素异常") and not fk_red.contains("属性异常"), fk_red)
	_check("skill_miemiezi_cleanse", fk_roar.contains("净化自身减益") and not fk_roar.contains("负面状态"), fk_roar)

	# ---- 2. 场景二：装备卡（≥3 处 ＋ 名刀 饮血 20% 封顶与回退开关） ----
	var aw6 := str(XTianqiAbyssWeapons.data().get("weapons", [])[6].get("effect_text", ""))
	var bw19 := str(XTianqiBreaker.data().get("weapons", [])[19].get("desc", ""))
	var st181: Dictionary = XTianqiSuits.template_table().get("signatures", {}).get("181", {}).get("desc", {})
	var qg_json: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/qiyin_gear.json"))
	var qg_bai := str(qg_json.get("sets", {}).get("bai", {}).get("bonuses", [])[1].get("effects", [])[0].get("text", ""))
	_check("gear_abyss6_unified", aw6.contains("1 种减益") and not aw6.contains("异常或减益"), aw6)
	_check("gear_breaker19_cleanse", bw19.contains("净化自身或随机 1 名队友 1 个减益") and not bw19.contains("驱散"), bw19)
	_check("gear_suit181_unified", str(st181.get("3", "")).contains("免疫诅咒减益") and str(st181.get("5", "")).contains("净化目标 1 个减益"), st181)
	_check("gear_qiyin_bai_code_scope", qg_bai.contains("能力减益或七印减益"), qg_bai)

	var w466_rows := XTianqiGearCard.attack_rows(str(XDB.rec("Weapons", 466).get("note", "")), a0)
	var w466_txt := "\n".join(w466_rows.map(func(r): return str(r.get("text", ""))))
	_check("gear_w466_cap_20", w466_txt.contains("吸取造成伤害的 450% 生命，单次施放至多回复最大生命的 20%"), w466_txt)
	XTianqiGearCard.WEAPON_STEAL_CAP_TEXT = false
	var w466_off := "\n".join(XTianqiGearCard.attack_rows(str(XDB.rec("Weapons", 466).get("note", "")), a0).map(func(r): return str(r.get("text", ""))))
	XTianqiGearCard.WEAPON_STEAL_CAP_TEXT = true
	_check("gear_w466_cap_rollback", w466_off.contains("吸取造成伤害的 450% 生命") and not w466_off.contains("20%"), w466_off)

	# ---- 3. 场景三：词条（≥3 处 ＋ 吸血短行不加括号、详情/Y展开两层封顶与回退开关） ----
	var sr_line := XTianqiAffixText.line("state_resist", 4, "perfect")
	var sr_detail := XTianqiAffixText.detail("state_resist", 4, "perfect")
	_check("affix_state_resist_renamed", sr_line.contains("减益抵抗 +") and not sr_line.contains("异常") and sr_detail.contains("被施加减益的概率") and not sr_detail.contains("异常"), [sr_line, sr_detail])
	var ls_line := XTianqiAffixText.body("lifesteal", 4, "perfect")
	var ls_detail := XTianqiAffixText.detail("lifesteal", 4, "perfect")
	_check("affix_lifesteal_short_no_paren", ls_line == "造成伤害的 6% 回复生命" and not ls_line.contains("（") and not ls_line.contains("("), ls_line)
	_check("affix_lifesteal_detail_two_caps", ls_detail.contains("每段至多回复最大生命的 10%") and ls_detail.contains("单次施放合计至多回复最大生命的 20%"), ls_detail)
	var mock_gear := {"id": 1, "tianqi_affixes": [{"key": "lifesteal", "tier": 4, "grade": "perfect"}]}
	var y_rows := XTianqiAffixText.detail_rule_rows(mock_gear)
	var y_txt := "\n".join(y_rows)
	_check("affix_lifesteal_y_expand", y_txt.contains("每段至多回复最大生命的 10%") and y_txt.contains("单次施放合计至多回复最大生命的 20%"), y_txt)
	XTianqiAffixText.LIFESTEAL_CAST_CAP_TEXT = false
	var ls_detail_off := XTianqiAffixText.detail("lifesteal", 4, "perfect")
	var y_rows_off := XTianqiAffixText.detail_rule_rows(mock_gear)
	XTianqiAffixText.LIFESTEAL_CAST_CAP_TEXT = true
	_check("affix_lifesteal_rollback", ls_detail_off.contains("不超过自身最大生命的 10%") and not ls_detail_off.contains("20%") and y_rows_off.is_empty(), [ls_detail_off, y_rows_off])

	var orb8 := str(XTianqiOrbSets.SETS[8].get("effect_tpl", ""))
	var dichen := str(XTianqiBrand.data().get("realm", {}).get("branches", [])[0].get("list", [])[0].get("link", ""))
	_check("affix_orb_and_brand", orb8.contains("减益抗性") and dichen.contains("净化自身 1 个减益"), [orb8, dichen])

	# ---- 4. 场景四：状态弹窗与状态栏（减益页签、常驻负面归常驻＋负面色＋不可净化） ----
	_check("status_tabs_tianqi", XPartyStatusPanel.tabs_for() == ["减益", "增益", "常驻", "全部"], XPartyStatusPanel.tabs_for())
	var holy_dt := XTianqiElementEffects.state_detail(XTianqiElementEffects.ST_HOLY)
	_check("popup_holy_detail", holy_dt.contains("可净化的减益") and not holy_dt.contains("负面状态"), holy_dt)

	a0.state_ids = [4, XTianqiElementEffects.ST_BURN, XTianqiElementEffects.ST_SHATTER, XTianqiElementEffects.ST_HOLY, 401, 583]
	a0.state_turns = {4: 2, XTianqiElementEffects.ST_BURN: 3, XTianqiElementEffects.ST_SHATTER: 2, XTianqiElementEffects.ST_HOLY: 2}
	a0.buffs[2] = -1
	a0.buff_turns[2] = 2
	var rows := XPartyStatusPanel.rows_for(a0)
	var by_id := {}
	for r in rows:
		by_id[str(r.id)] = r
	_check("status_purgable_in_debuff_tab",
		str(by_id.get("4", {}).get("kind", "")) == "减益"
		and str(by_id.get(str(XTianqiElementEffects.ST_BURN), {}).get("kind", "")) == "减益"
		and str(by_id.get("buff2", {}).get("kind", "")) == "减益",
		[by_id.get("4"), by_id.get("buff2")])
	_check("status_perm_neg_in_perm_tab_with_bad_color",
		str(by_id.get("401", {}).get("kind", "")) == "常驻" and bool(by_id.get("401", {}).get("negative", false))
		and str(by_id.get("583", {}).get("kind", "")) == "常驻" and bool(by_id.get("583", {}).get("negative", false)),
		[by_id.get("401"), by_id.get("583")])
	var pd401 := XTianqiStateTip.popup_data(401)
	var pd583 := XTianqiStateTip.popup_data(583)
	var pd401_cln := (pd401.get("kv_rows", []) as Array).any(func(k): return str(k.label) == "净化" and str(k.text) == "不可净化")
	var pd583_cln := (pd583.get("kv_rows", []) as Array).any(func(k): return str(k.label) == "净化" and str(k.text) == "不可净化")
	_check("popup_perm_neg_color_and_unpurgable",
		str(pd401.get("kind", "")) == "常驻" and (pd401.get("color", Color.WHITE) as Color).is_equal_approx(XTianqiStateTip.COL_DEBUFF) and pd401_cln
		and str(pd583.get("kind", "")) == "常驻" and (pd583.get("color", Color.WHITE) as Color).is_equal_approx(XTianqiStateTip.COL_DEBUFF) and pd583_cln,
		[pd401, pd583])
	var meta401 := XSkinPartyStatusPanel.meta_text(by_id["401"])
	_check("status_perm_neg_meta_tag", meta401.contains("常驻") and meta401.contains("不可净化"), meta401)

	# 开关回退测试：TIANQI_DEBUFF_TAB = false
	XSideStatus.TIANQI_DEBUFF_TAB = false
	_check("status_tab_rollback", XPartyStatusPanel.tabs_for() == ["异常", "增益", "常驻", "全部"] and XSideStatus.state_kind(XDB.rec("States", 401), false) == "异常", XPartyStatusPanel.tabs_for())
	XSideStatus.TIANQI_DEBUFF_TAB = true

	# ---- 5. 场景五：规则说明（≥3 处） ----
	var rule_bai := str(XTianqiQiyin.seal_info("bai").get("rule_text", ""))
	_check("rule_qiyin_bai", rule_bai == "减益不会到期，只能净化。", rule_bai)
	var w_rules: Dictionary = XTianqiWarAlien.data().get("kinds", {}).get("berserk", {})
	_check("rule_war_berserk", str(w_rules.get("finale", "")).contains("减益"), w_rules)
	_check("rule_element_holy", str(XTianqiElementEffects.SPECS[XTianqiElementEffects.ST_HOLY][4]) == "抵挡下次减益", XTianqiElementEffects.SPECS[XTianqiElementEffects.ST_HOLY][4])

	# ---- 6. 场景六：帮助／三法宝进化（启封转换，西游不变） ----
	var xuan_spec: Dictionary = XThreeGrowth.SPECS[4048]
	var tq_lines := "\n".join(XThreeGrowth.relic_lines(xuan_spec, true, 36))
	_check("help_three_growth_tq", tq_lines.contains("额外净化一个减益") and not tq_lines.contains("负面状态"), tq_lines)

	# ---- 7. 全库减益页签净化审计：0 个常驻负面混入减益页签；标「不可净化」的精确等于写死 18 个，46 个套装净化逐个真调 cleanse_one_debuff 可去掉 ----
	const EXPECTED_UNPURGABLE_DEBUFFS := [28, 53, 106, 108, 135, 243, 347, 365, 460, 702, 786, 833, 1400, 1423, 2627, 2628, 2629, 2787]
	var tbl = XDB.table("States")
	var debuff_ids := []
	var debuff_perm_leak := []
	if tbl is Array:
		for i in range(2, tbl.size()):
			var st := XDB.rec("States", i)
			if st.is_empty() or str(st.get("name", "")).strip_edges() == "":
				continue
			if XSideStatus.state_kind(st, false) == "减益":
				debuff_ids.append(i)
				if XSideStatus.is_perm_state(st):
					debuff_perm_leak.append(i)
	for eid in XTianqiElementEffects.STATE_IDS:
		var id := int(eid)
		var est := XDB.rec("States", id)
		if XSideStatus.state_kind(est, false) == "减益":
			debuff_ids.append(id)
			if XSideStatus.is_perm_state(est):
				debuff_perm_leak.append(id)

	var debuff_rem := 0
	var suit_only_ids := []
	var neither_ids := []
	var neither_names := []
	var tip_unpurgable := []
	var meta_unpurgable := []
	var bad_cleanse_text := []
	for id in debuff_ids:
		var st := XDB.rec("States", int(id))
		if XTianqiElementEffects.removable_debuff(int(id)):
			debuff_rem += 1
		elif XTianqiSuits.cleanseable_debuff(int(id)):
			suit_only_ids.append(int(id))
		else:
			neither_ids.append(int(id))
			neither_names.append("%d:%s" % [int(id), str(st.get("name", ""))])
		var ct := XTianqiStateTip.cleanse_text(st)
		if ct != "可净化" and ct != "不可净化":
			bad_cleanse_text.append([int(id), ct])
		if ct == "不可净化":
			tip_unpurgable.append(int(id))
		var mt := XSkinPartyStatusPanel.meta_text({"id": int(id), "kind": "减益", "duration": "2回合", "stack": 1, "negative": true})
		if mt.contains("不可净化"):
			meta_unpurgable.append(int(id))
	neither_ids.sort()
	tip_unpurgable.sort()
	meta_unpurgable.sort()

	# 46 个仅走 cleanse_one_debuff 的减益逐个真进战斗调一次 XTianqiSuits.cleanse_one_debuff 必须能去掉；18 个例外必须去不掉
	var s_lg := XTianqi.start_new_game(0, "plague", [1, 2, 3, 4])
	XTianqi.take_pending()
	XTianqi._joining = true
	s_lg.add_actor(1)
	XTianqi._joining = false
	XState._become_current(s_lg)
	var lg := XBattleLogic.new()
	lg.setup(2, s_lg)
	var test_actor: XActor = lg.actors[0]
	var saved_ids := test_actor.state_ids.duplicate()
	var saved_turns := test_actor.state_turns.duplicate(true)
	var suit_cleanse_fail := []
	for id in suit_only_ids:
		test_actor.state_ids = [int(id)]
		test_actor.state_turns = {int(id): 2}
		var removed := XTianqiSuits.cleanse_one_debuff(lg, test_actor)
		if removed != int(id) or test_actor.state_ids.has(int(id)):
			suit_cleanse_fail.append([int(id), removed, test_actor.state_ids.duplicate()])
	var unpurgable_cleanse_fail := []
	for id in EXPECTED_UNPURGABLE_DEBUFFS:
		test_actor.state_ids = [int(id)]
		test_actor.state_turns = {int(id): 2}
		var removed := XTianqiSuits.cleanse_one_debuff(lg, test_actor)
		if removed != 0 or not test_actor.state_ids.has(int(id)):
			unpurgable_cleanse_fail.append([int(id), removed, test_actor.state_ids.duplicate()])
	test_actor.state_ids = saved_ids
	test_actor.state_turns = saved_turns
	XState._become_current(s)

	print("AUDIT_DEBUFF_TAB total=%d removable=%d suit_only=%d neither=%d tip_unpurgable=%d meta_unpurgable=%d perm_leak=%d neither_list=%s" % [
		debuff_ids.size(), debuff_rem, suit_only_ids.size(), neither_ids.size(), tip_unpurgable.size(), meta_unpurgable.size(), debuff_perm_leak.size(), str(neither_names)])
	_check("debuff_tab_zero_permanent_leak", debuff_perm_leak.is_empty() and debuff_ids.size() > 400 and debuff_rem > 400, [debuff_ids.size(), debuff_rem, debuff_perm_leak])
	_check("debuff_tab_neither_exact_18", neither_ids == EXPECTED_UNPURGABLE_DEBUFFS, {"got_n": neither_ids.size(), "got": neither_ids})
	_check("debuff_tab_cleanse_text_nonempty", bad_cleanse_text.is_empty(), bad_cleanse_text)
	_check("debuff_tab_tip_unpurgable_exact_18", tip_unpurgable == EXPECTED_UNPURGABLE_DEBUFFS, {"got_n": tip_unpurgable.size(), "extra_n": tip_unpurgable.size() - EXPECTED_UNPURGABLE_DEBUFFS.size()})
	_check("debuff_tab_meta_unpurgable_exact_18", meta_unpurgable == EXPECTED_UNPURGABLE_DEBUFFS, {"got_n": meta_unpurgable.size(), "extra_n": meta_unpurgable.size() - EXPECTED_UNPURGABLE_DEBUFFS.size()})
	_check("debuff_tab_suit_only_46_real_cleanse", suit_only_ids.size() == 46 and suit_cleanse_fail.is_empty(), {"count": suit_only_ids.size(), "failed": suit_cleanse_fail})
	_check("debuff_tab_unpurgable_18_not_cleansed", unpurgable_cleanse_fail.is_empty(), unpurgable_cleanse_fail)

	# ---- 8. 西游档零差异对照 ----
	var xy := XState.new_game(3, 1, [8])
	XState._become_current(xy)
	var xa: XActor = xy.actor(8)
	xa.state_ids = [4, 401]
	xa.state_turns = {4: 2}
	xa.buffs[2] = -1
	xa.buff_turns[2] = 2
	var xy_rows := XPartyStatusPanel.rows_for(xa)
	var xy_tabs := XPartyStatusPanel.tabs_for()
	var xy_4 := xy_rows.filter(func(r): return r.id is int and int(r.id) == 4)
	var xy_b2 := xy_rows.filter(func(r): return str(r.id) == "buff2")
	var xy_relic := "\n".join(XThreeGrowth.relic_lines(xuan_spec, true, 36))
	_check("xiyou_tabs_unchanged", xy_tabs == ["异常", "增益", "常驻", "全部"], xy_tabs)
	_check("xiyou_rows_unchanged", xy_4.size() == 1 and str(xy_4[0].kind) == "异常" and xy_b2.size() == 1 and str(xy_b2[0].kind) == "异常", [xy_4, xy_b2])
	_check("xiyou_three_growth_unchanged", xy_relic.contains("可净化的负面状态"), xy_relic)
	XState._become_current(s)

	# ---- 9. 实机双端截图（传 --shots=<dir> 且非 headless 时截） ----
	if shots_dir != "" and DisplayServer.get_name() != "headless":
		await _take_shots(s, a0)


func _take_shots(s: XState, _a0: XActor) -> void:
	XState._become_current(s)
	var old_force := XUiSkin.FORCE
	XUiSkin.FORCE = true
	var want_w := 1600 if shot_mode == "mobile" else 1280
	var want_h := 720
	get_window().size = Vector2i(want_w, want_h)
	get_window().content_scale_size = Vector2i(want_w, want_h)
	var bg := ColorRect.new()
	bg.color = XUiSkin.bg_c()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var p := XSkinPartyStatusPanel.new()
	p.members = [s.actor(1), s.actor(2), s.actor(3), s.actor(4)]
	p.index = 0
	p.tab = "全部"
	add_child(p)
	for _i in 6:
		await get_tree().process_frame
	p._relayout()
	# 选中常驻负面「头封印」(401) 展示红橙负面色与「常驻 · 不可净化」详情
	var shown := p.filtered()
	for idx in shown.size():
		if shown[idx].id is int and int(shown[idx].id) == 401:
			p.list.select(idx)
			p._fill_card()
			break
	for _i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(shots_dir)
	var fn := "mobile_status_1600x720.jpg" if shot_mode == "mobile" else "pc_status_1280x720.jpg"
	img.save_jpg(shots_dir.path_join(fn), 0.90)
	print("SHOT_SAVED ", shots_dir.path_join(fn), " ", img.get_width(), "x", img.get_height())
	p.queue_free()
	bg.queue_free()
	XUiSkin.FORCE = old_force
	await get_tree().process_frame
