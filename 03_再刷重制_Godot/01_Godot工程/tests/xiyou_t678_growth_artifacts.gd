extends Node
## 【小A·T678】T013 3E 成长神器改码专项（附表五＋D290 21①～⑤）：
## 1. 心之钢／利维坦每阶 +0.05（10 阶 ×1.5／×1.6，心之钢例外不压 35%）、狂妄／无我每阶 +0.01（10 阶 ×1.2／×1.3）、
##    表上限回到 10，生效阶数 = min(实阶, floor(最高到达层÷3), 10)，存档原层数不截，零层无阶加成；
## 2. 狂妄／无我物防穿透读表 10%／15%，公式帧与物理防御率同步，记入无视防御额度合顶 40%／杰作 45%；
## 3. 杰作无我扬名留 4 回合（狂妄 3 回合）、五件白板读时归零、心之钢旧版累计生命读时不算（存档照记）、巨人吞噬去双吃；
## 4. 说明卡与锻造预览同步，回退开关 ARTIFACT_CAP=false 与西游档零改动；
## 5. （R2 P1-1）帮助卡重写幂等：同件重复 describe、天启篇重载 Armors 后看卡、切回西游档看同一模板／实例，伤害／穿透／进度各一行、不串档。

var results := []


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _near(a: float, b: float, eps := 1e-5) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	_run.call_deferred()


func _make_state(tianqi: bool, top_floor := 30) -> XState:
	var lineup := [1, 8, 2, 3, 4]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new_game_blank()
		s.actor_max_level = 99
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.party = [1, 8]
	s.battle_slots = [1, 8]
	s.map_id = 4
	s.set_variable(20, top_floor)
	XState._become_current(s)
	return s


func _wear_art(a: XActor, item) -> void:
	var slot := a.equip_slots().find(XTianqiGear.ARTIFACT)
	a.equips[slot] = item
	a.refresh_passive()
	a.param_mark_dirty()


func _clear_equips(a: XActor) -> void:
	for i in range(a.equips.size()):
		a.equips[i] = null
	a.refresh_passive()
	a.param_mark_dirty()


func _run() -> void:
	XMessageBox.auto = true
	XTianqiGear.reload_table()
	_test_1_stage_and_rates()
	_test_2_zero_base_and_legacy_hp()
	_test_3_giant_devour_no_double_dip()
	_test_4_hubris_pierce_quota_and_turns()
	_test_5_help_and_forge()
	_test_6_rollback_and_xiyou_untouched()
	_test_7_help_rewrite_idempotent()
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t678_growth_artifacts", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _test_1_stage_and_rates() -> void:
	var s := _make_state(true, 30)
	var cap_tbl: Dictionary = XTianqiGear.table().get("artifact_cap", {})
	_check("t1_table_3e_fields",
		int(cap_tbl.get("heartsteel_stage", 0)) == 10
		and int(cap_tbl.get("hubris_stage", 0)) == 10
		and int(cap_tbl.get("crown_bonus_pct", 0)) == 30
		and int(cap_tbl.get("stage_floor_div", 0)) == 3
		and int(cap_tbl.get("heartsteel_step_pct", 0)) == 5
		and int(cap_tbl.get("hubris_step_pct", 0)) == 1
		and int(cap_tbl.get("hubris_pierce_pct", 0)) == 10
		and int(cap_tbl.get("ataraxia_pierce_pct", 0)) == 15,
		cap_tbl)

	var heart := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	var lev := XGear.template("armor", XHeartsteel.LEVIATHAN).duplicate(true)
	var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	var atx := XGear.template("armor", XHubris.ATARAXIA).duplicate(true)

	# 零层数无阶数加成（即使 30 层）
	heart[XHeartsteel.STACKS] = 0
	lev[XHeartsteel.STACKS] = 0
	hub[XHubris.FAME] = 0
	atx[XHubris.FAME] = 0
	_check("t1_zero_stacks_no_stage_bonus",
		XHeartsteel.eff_stage(heart) == 0 and XHeartsteel.eff_stage(lev) == 0
		and XTianqiGear.hubris_stage(0) == 0
		and _near(XHeartsteel.hp_rate(heart), 1.0)
		and _near(XHeartsteel.hp_rate(lev), 1.1)
		and _near(XHubris.rate_for(hub, 0), 1.1)
		and _near(XHubris.rate_for(atx, 0), 1.2),
		[XHeartsteel.hp_rate(heart), XHeartsteel.hp_rate(lev), XHubris.rate_for(hub, 0), XHubris.rate_for(atx, 0)])

	# 实阶 15（不截存档原层数）× 不同最高到达层：min(实阶, floor(最高层÷3), 10)
	var n15 := XHeartsteel.stage_need(15)
	heart[XHeartsteel.STACKS] = n15
	lev[XHeartsteel.STACKS] = n15
	hub[XHubris.FAME] = n15
	atx[XHubris.FAME] = n15
	var floor_cases := [
		[0, 0], [1, 0], [2, 0], [3, 1], [8, 2], [9, 3], [14, 4], [15, 5], [29, 9], [30, 10], [36, 10],
	]
	var floor_ok := true
	var floor_bad := []
	for pair in floor_cases:
		var fl := int(pair[0])
		var want := int(pair[1])
		s.set_variable(20, fl)
		var hs_st := XHeartsteel.eff_stage(heart)
		var hb_st := XTianqiGear.hubris_stage(15)
		var hs_r := XHeartsteel.hp_rate(heart)
		var lv_r := XHeartsteel.hp_rate(lev)
		var hb_r := XHubris.rate_for(hub, n15)
		var ax_r := XHubris.rate_for(atx, n15)
		var ok := hs_st == want and hb_st == want \
			and _near(hs_r, 1.0 + 0.05 * want) and _near(lv_r, 1.1 + 0.05 * want) \
			and _near(hb_r, 1.1 + 0.01 * want) and _near(ax_r, 1.2 + 0.01 * want)
		if not ok:
			floor_ok = false
			floor_bad.append([fl, want, hs_st, hb_st, hs_r, lv_r, hb_r, ax_r])
	_check("t1_min_stage_floor_cap_matrix", floor_ok and XHeartsteel.stacks(heart) == n15 and XHubris.growth(hub) == n15, floor_bad)

	# 实阶小于 floor(最高层÷3) 时取实阶
	s.set_variable(20, 30)
	heart[XHeartsteel.STACKS] = XHeartsteel.stage_need(4)
	_check("t1_raw_stage_smaller_than_floor_cap",
		XHeartsteel.eff_stage(heart) == 4 and _near(XHeartsteel.hp_rate(heart), 1.2)
		and XTianqiGear.hubris_stage(4) == 4 and _near(XHubris.rate_for(hub, XHeartsteel.stage_need(4)), 1.14),
		[XHeartsteel.eff_stage(heart), XHeartsteel.hp_rate(heart), XTianqiGear.hubris_stage(4)])


func _test_2_zero_base_and_legacy_hp() -> void:
	var s := _make_state(true, 30)
	var a := s.actor(1)
	a.change_level(60)
	_clear_equips(a)
	var bare_mhp := a.mhp
	var bare_atk := a.atk
	var bare_def := a.def
	var bare_mdf := a.mdf

	# 1) 五件白板读时归零，原实例 params 未改写
	var ids := [XHeartsteel.ARMOR, XHeartsteel.LEVIATHAN, XHubris.ARMOR, XHubris.ATARAXIA, XDemonCrown.ARMOR]
	var zero_ok := true
	var zero_bad := []
	for aid in ids:
		var it := XGear.template("armor", aid).duplicate(true)
		var orig_p: Array = it.params.duplicate()
		var eff_p := XTianqiGear.effective_params(it)
		var all_zero := eff_p.size() == 8 and eff_p.all(func(x): return _near(float(x), 0.0))
		if not all_zero or it.params != orig_p:
			zero_ok = false
			zero_bad.append([aid, eff_p, it.params, orig_p])
	_check("t2_five_artifacts_zero_whiteboard_read_only", zero_ok, zero_bad)
	# 1b) 只减白板：词条、镶嵌这类加在白板之上的八项照留
	var hs_aff := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	var hs_p: Array = hs_aff.params.duplicate()
	hs_p[0] = float(hs_p[0]) + 800.0
	hs_p[2] = float(hs_p[2]) + 40.0
	hs_aff.params = hs_p
	var hs_eff := XTianqiGear.effective_params(hs_aff)
	_check("t2_whiteboard_only_keeps_affix_adds", _near(float(hs_eff[0]), 800.0) and _near(float(hs_eff[2]), 40.0) and _near(float(hs_eff[3]), 0.0), hs_eff)

	# 2) 0 阶心钢穿戴：白板 10000 HP / 600 DEF / 600 MDF 全归零，且旧版累计生命读时不生效（存档照记）
	var h0 := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	h0[XHeartsteel.STACKS] = 0
	h0[XHeartsteel.LEGACY_HP] = 50000
	_wear_art(a, h0)
	_check("t2_heart0_zero_base_and_ignore_legacy_hp",
		_near(a.mhp, bare_mhp) and _near(a.def, bare_def) and _near(a.mdf, bare_mdf)
		and XHeartsteel.growth(h0) == 50000,
		[a.mhp, bare_mhp, a.def, bare_def, a.mdf, bare_mdf, XHeartsteel.growth(h0)])

	# 3) 10 阶心钢（+50%）与 10 阶利维坦（+60%）例外（D290 21③）：完整生效、白板 0
	h0[XHeartsteel.STACKS] = XHeartsteel.stage_need(10)
	a.param_mark_dirty()
	var mhp_hs10 := a.mhp
	var l10 := XGear.template("armor", XHeartsteel.LEVIATHAN).duplicate(true)
	l10[XHeartsteel.STACKS] = XHeartsteel.stage_need(10)
	l10[XHeartsteel.LEGACY_HP] = 80000
	_wear_art(a, l10)
	var mhp_lv10 := a.mhp
	_check("t2_heartsteel_exception_50_60_no_whiteboard",
		_near(mhp_hs10, roundf(bare_mhp * 1.5), 1.0)
		and _near(mhp_lv10, roundf(bare_mhp * 1.6), 1.0)
		and _near(a.def, bare_def) and _near(a.mdf, bare_mdf),
		[bare_mhp, mhp_hs10, mhp_lv10, a.def, bare_def])

	# 4) 狂妄／杰作无我白板 1000 / 1500 ATK 归零
	var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	_wear_art(a, hub)
	var atk_hub := a.atk
	var atx := XGear.template("armor", XHubris.ATARAXIA).duplicate(true)
	_wear_art(a, atx)
	var atk_atx := a.atk
	_check("t2_hubris_ataraxia_zero_whiteboard_atk",
		_near(atk_hub, bare_atk) and _near(atk_atx, bare_atk),
		[bare_atk, atk_hub, atk_atx])

	# 5) 头顶 0% 无加成（白板归零）、900% 夹到 +30%
	var cr := XGear.template("armor", XDemonCrown.ARMOR).duplicate(true)
	cr[XDemonCrown.BONUS] = 0.0
	XDemonCrown.describe(cr)
	_wear_art(a, cr)
	var cr0_ok := _near(a.mhp, bare_mhp) and _near(a.atk, bare_atk)
	cr[XDemonCrown.BONUS] = 900.0
	XDemonCrown.describe(cr)
	a.refresh_passive()
	a.param_mark_dirty()
	var cr30_ok := _near(a.atk, roundf(bare_atk * 1.3), 1.0) and _near(float(cr[XDemonCrown.BONUS]), 900.0)
	_check("t2_crown_zero_and_cap30", cr0_ok and cr30_ok, [bare_atk, a.atk, cr[XDemonCrown.BONUS]])
	# 6) 五件成长神器均归 hubris（成长神器）桶，不再落入 equip 被 param_pct=10 误裁
	var bkt_ok := ids.all(func(aid): return XTianqiLedger.bucket_of(XGear.template("armor", aid), a) == "hubris")
	_check("t2_five_artifacts_bucket_hubris", bkt_ok, ids.map(func(aid): return XTianqiLedger.bucket_of(XGear.template("armor", aid), a)))
	_wear_art(a, null)


func _test_3_giant_devour_no_double_dip() -> void:
	var s := _make_state(true, 30)
	var a := s.actor(1)
	a.change_level(60)
	_clear_equips(a)
	var bare_mhp := a.mhp

	var h0 := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	h0[XHeartsteel.STACKS] = 0
	var h10 := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	h10[XHeartsteel.STACKS] = XHeartsteel.stage_need(10)
	var l10 := XGear.template("armor", XHeartsteel.LEVIATHAN).duplicate(true)
	l10[XHeartsteel.STACKS] = XHeartsteel.stage_need(10)

	var e := XEnemy.new().setup(1, 3, 100.0)
	var sk_h := XDB.rec("Skills", XHeartsteel.SKILL)
	var sk_l := XDB.rec("Skills", XHeartsteel.LEV_SKILL)
	var lg := XBattleLogic.new()
	lg.setup(2, s)

	# 0 阶心钢
	_wear_art(a, h0)
	lg.turn = 2
	XHeartsteel.start_battle(lg)
	XHeartsteel.start_action(a, sk_h)
	var f_h0 := XHeartsteel.formula(a, e)
	var ai_h0 := XHeartsteel.ai_damage(a, e, XHeartsteel.SKILL)
	var exp_h0_base := floorf(700.0 + bare_mhp * 0.06)
	var exp_h0 := exp_h0_base - minf(maxf(0.0, e.def), exp_h0_base * 0.5)

	# 10 阶心钢：effective_hp 已 ×1.5，cast_scale == 1.0（不再双吃）
	_wear_art(a, h10)
	var mhp10 := a.mhp
	XHeartsteel.start_battle(lg)
	XHeartsteel.start_action(a, sk_h)
	var f_h10 := XHeartsteel.formula(a, e)
	var ai_h10 := XHeartsteel.ai_damage(a, e, XHeartsteel.SKILL)
	var exp_h10_base := floorf(700.0 + mhp10 * 0.06)
	var exp_h10 := exp_h10_base - minf(maxf(0.0, e.def), exp_h10_base * 0.5)

	# 10 阶利维坦：effective_hp 已 ×1.6，cast_scale == 1.0
	_wear_art(a, l10)
	var mhp_l10 := a.mhp
	XHeartsteel.start_battle(lg)
	XHeartsteel.start_action(a, sk_l)
	var f_l10 := XHeartsteel.formula(a, e)
	var ai_l10 := XHeartsteel.ai_damage(a, e, XHeartsteel.LEV_SKILL)
	var exp_l10_base := floorf(1000.0 + mhp_l10 * 0.08)
	var exp_l10 := exp_l10_base - minf(maxf(0.0, e.def), exp_l10_base * 0.5)

	var ai_exp_h10_base := 700.0 + mhp10 * 0.06
	var ai_exp_h10 := maxf(0.0, ai_exp_h10_base - minf(maxf(0.0, e.def), ai_exp_h10_base * 0.5))

	_check("t3_giant_devour_single_scale_formula_and_ai",
		_near(XHeartsteel.cast_scale(a), 1.0)
		and _near(f_h0, exp_h0, 1.0)
		and _near(f_h10, exp_h10, 1.0)
		and _near(f_l10, exp_l10, 1.0)
		and _near(ai_h10, ai_exp_h10, 1.0)
		and f_h10 < f_h0 * 1.6 and ai_h0 > 0.0 and ai_l10 > f_h10,
		[f_h0, exp_h0, f_h10, exp_h10, f_l10, exp_l10, ai_h10, ai_exp_h10])

	XHeartsteel.end_battle(1)
	_wear_art(a, null)


func _test_4_hubris_pierce_quota_and_turns() -> void:
	var s := _make_state(true, 30)
	var a := s.actor(1)
	a.change_level(60)
	_clear_equips(a)
	var bare_atk := a.atk

	var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	var atx := XGear.template("armor", XHubris.ATARAXIA).duplicate(true)
	hub[XHubris.FAME] = 0
	atx[XHubris.FAME] = 0

	# 1) 穿透读表 10% / 15%
	_check("t4_pierce_read_from_table",
		_near(XHubris.pierce_rate(hub), 0.10) and _near(XHubris.pierce_rate(atx), 0.15),
		[XHubris.pierce_rate(hub), XHubris.pierce_rate(atx)])

	# 2) 物理招与魔法招：damage_ops 与 formula_param
	var sk_phys := {"id": 99901, "name": "物理试招", "hitType": 1, "damage": {"type": 1, "elementId": 1, "formula": "a.atk * 4 - b.def * 2", "variance": 0, "critical": false}, "meta": {}}
	var sk_mag := {"id": 99902, "name": "魔法试招", "hitType": 2, "damage": {"type": 1, "elementId": 2, "formula": "a.mat * 4 - b.mdf * 2", "variance": 0, "critical": false}, "meta": {}}
	var e := XEnemy.new().setup(1, 3, 100.0)
	var raw_edef := e.def

	_wear_art(a, hub)
	var ops_h_phys := XHubris.damage_ops(sk_phys, a)
	var ops_h_mag := XHubris.damage_ops(sk_mag, a)
	XHubris.push_formula(sk_phys, a, e)
	var edef_h := e.def
	XHubris.pop_formula()

	_wear_art(a, atx)
	var ops_a_phys := XHubris.damage_ops(sk_phys, a)
	XHubris.push_formula(sk_phys, a, e)
	var edef_a := e.def
	XHubris.pop_formula()

	_check("t4_hubris_ops_and_formula_param_10_15",
		ops_h_phys.size() == 1 and _near(float(ops_h_phys[0].value), 0.90)
		and ops_h_mag.is_empty()
		and _near(edef_h, raw_edef * 0.90, 0.5)
		and ops_a_phys.size() == 1 and _near(float(ops_a_phys[0].value), 0.85)
		and _near(edef_a, raw_edef * 0.85, 0.5),
		[ops_h_phys, ops_h_mag, edef_h, raw_edef, ops_a_phys, edef_a])

	# 3) 记入无视防御额度（合顶 40% / 杰作 45%）：单独穿、与旧百分比穿透+妖族合顶
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var enemy: XEnemy = lg.enemies[0]
	var w_pen80 := XGear.template("weapon", 1).duplicate(true)
	w_pen80["note"] = str(w_pen80.get("note", "")) + "\n<DepassiveHarmRe01: 80%>"
	w_pen80["meta"] = XTianqiSkills.parse_meta(str(w_pen80.note))
	var wslot := a.equip_slots().find(1)

	# 仅狂妄：hubris=0.10, cap=0.40, quota_p=0.10
	a.equips[wslot] = null
	_wear_art(a, hub)
	var r_only_h := XDamage.calculate(sk_phys, a, enemy, {"critical": false, "variance": false, "rawValue": 10000.0})
	var di_only_h: Dictionary = r_only_h.breakdown.row.get("defIgnore", {})
	# 仅无我：hubris=0.15, cap=0.45, quota_p=0.15
	_wear_art(a, atx)
	var r_only_a := XDamage.calculate(sk_phys, a, enemy, {"critical": false, "variance": false, "rawValue": 10000.0})
	var di_only_a: Dictionary = r_only_a.breakdown.row.get("defIgnore", {})
	# 魔法招不吃狂妄穿透
	var r_mag := XDamage.calculate(sk_mag, a, enemy, {"critical": false, "variance": false, "rawValue": 10000.0})
	var di_mag: Dictionary = r_mag.breakdown.row.get("defIgnore", {})

	# 叠加：80% 物理旧穿(→15%) + 妖族满阶猎物(15%) + 狂妄(10%)=40% / 无我(15%)=45%
	XRace.on_actor_created(s, a)
	s.race.actors[str(a.actor_id)]["race"] = 1
	s.race.actors[str(a.actor_id)]["rank"] = XRace.config().rates.size()
	XRaceBattle.start(lg)
	a.equips[wslot] = w_pen80
	_wear_art(a, hub)
	var r_sum_h := XDamage.calculate(sk_phys, a, enemy, {"critical": false, "variance": false, "rawValue": 10000.0})
	var di_sum_h: Dictionary = r_sum_h.breakdown.row.get("defIgnore", {})
	_wear_art(a, atx)
	var r_sum_a := XDamage.calculate(sk_phys, a, enemy, {"critical": false, "variance": false, "rawValue": 10000.0})
	var di_sum_a: Dictionary = r_sum_a.breakdown.row.get("defIgnore", {})

	_check("t4_def_ignore_quota_and_caps_40_45",
		_near(float(di_only_h.get("hubris", -1)), 0.10) and _near(float(di_only_h.get("quota_p", -1)), 0.10) and _near(float(di_only_h.get("cap", -1)), 0.40)
		and _near(float(di_only_a.get("hubris", -1)), 0.15) and _near(float(di_only_a.get("quota_p", -1)), 0.15) and _near(float(di_only_a.get("cap", -1)), 0.45)
		and _near(float(di_mag.get("hubris", -1)), 0.0)
		and _near(float(di_sum_h.get("pen", -1)), 0.15) and _near(float(di_sum_h.get("race_p", -1)), 0.15)
		and _near(float(di_sum_h.get("hubris", -1)), 0.10) and _near(float(di_sum_h.get("quota_p", -1)), 0.40) and _near(float(di_sum_h.get("eff_p_rate", -1)), 0.60)
		and _near(float(di_sum_a.get("hubris", -1)), 0.15) and _near(float(di_sum_a.get("quota_p", -1)), 0.45) and _near(float(di_sum_a.get("eff_p_rate", -1)), 0.55),
		{"only_h": di_only_h, "only_a": di_only_a, "sum_h": di_sum_h, "sum_a": di_sum_a})

	# 4) 扬名持续回合（狂妄 3 回合、杰作无我 4 回合）与本场攒阶（走 min(实阶, floor(最高层÷3), 10)）
	a.equips[wslot] = null
	s.race.actors[str(a.actor_id)]["race"] = -1
	XRace.sync(s, a)
	_wear_art(a, hub)
	lg.turn = 1
	XHeartsteel.start_battle(lg)
	XHubris.start_battle(lg)
	# 0 层触发 5 点盛名（实阶 0）：倍率 1.10、剩余 3 回合
	XHubris._award(lg, a, hub, 5)
	var b_h = XHubris.buff(a)
	var atk_h0_buff := a.atk
	var hub_3turns_ok := b_h != null and int(b_h.remaining) == 3 and _near(float(b_h.rate), 1.10) and _near(atk_h0_buff, roundf(bare_atk * 1.10), 1.0)
	# 本场再攒 95 点（累计 100 → 实阶 1）：30 层倍率变 1.11；降到 2 层（floor(2÷3)=0）再算倍率回 1.10
	XHubris._award(lg, a, hub, 95)
	var rate_30f := XHubris.active_bonus(a)
	s.set_variable(20, 2)
	XHubris._award(lg, a, hub, 1)
	var rate_2f := XHubris.active_bonus(a)
	s.set_variable(20, 30)
	# 推进 3 个完整回合（turn 2, 3, 4；触发在 turn 1 不计）
	lg.turn = 1
	XHubris.end_turn(lg)  # 触发回合不减
	var still_t1 := XHubris.active_bonus(a) > 0.0
	lg.turn = 2
	XHubris.end_turn(lg)
	lg.turn = 3
	XHubris.end_turn(lg)
	var still_t3 := XHubris.active_bonus(a) > 0.0
	lg.turn = 4
	XHubris.end_turn(lg)
	var gone_t4 := XHubris.active_bonus(a) == 0.0

	# 杰作无我：剩余 4 个完整回合（turn 4 末仍在，turn 5 末清除）
	_wear_art(a, atx)
	lg.turn = 1
	XHubris.start_battle(lg)
	XHubris._award(lg, a, atx, 5)
	var b_a = XHubris.buff(a)
	var atx_rem := int(b_a.remaining) if b_a != null else -1
	# R2：公式预估（run_item execute=false 会把出手者克隆成影子）不得清掉真身的扬名；SHADOW_KEEP 关时回到旧行为（被清）
	var sk3 := XDB.rec("Skills", 3)
	XFormulaExecution.run_item(sk3, a, enemy, lg.vars(), s.switches, false)
	var survive_preview := XHubris.active_bonus(a) > 0.0
	XHubris.SHADOW_KEEP = false
	XFormulaExecution.run_item(sk3, a, enemy, lg.vars(), s.switches, false)
	var old_erased := XHubris.active_bonus(a) == 0.0
	XHubris.SHADOW_KEEP = true
	XHubris._award(lg, a, atx, 0)  # 补回扬名（剩余回合同上，不影响下面的回合数）
	_check("t4_fame_survives_formula_preview_shadow", survive_preview and old_erased, [survive_preview, old_erased])
	lg.turn = 1
	XHubris.end_turn(lg)
	lg.turn = 2
	XHubris.end_turn(lg)
	lg.turn = 3
	XHubris.end_turn(lg)
	lg.turn = 4
	XHubris.end_turn(lg)
	var atx_still_t4 := XHubris.active_bonus(a) > 0.0
	lg.turn = 5
	XHubris.end_turn(lg)
	var atx_gone_t5 := XHubris.active_bonus(a) == 0.0

	_check("t4_hubris_3turns_ataraxia_4turns_and_in_battle_stage",
		hub_3turns_ok and _near(rate_30f, 1.11) and _near(rate_2f, 1.10)
		and still_t1 and still_t3 and gone_t4
		and atx_rem == 4 and atx_still_t4 and atx_gone_t5,
		[hub_3turns_ok, rate_30f, rate_2f, still_t1, still_t3, gone_t4, atx_rem, atx_still_t4, atx_gone_t5])

	XHubris.end_battle(lg, 1)
	XHeartsteel.end_battle(1)
	_wear_art(a, null)


func _test_5_help_and_forge() -> void:
	var s := _make_state(true, 30)
	var h := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	h[XHeartsteel.STACKS] = XHeartsteel.stage_need(10)
	h[XHeartsteel.LEGACY_HP] = 12345
	var hrows := XGrowthHelp.heart_rows(h)
	var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	hub[XHubris.FAME] = XHeartsteel.stage_need(10)
	var atx := XGear.template("armor", XHubris.ATARAXIA).duplicate(true)
	atx[XHubris.FAME] = XHeartsteel.stage_need(10)
	var hub_rows := XGrowthHelp.hubris_rows(hub)
	var atx_rows := XGrowthHelp.hubris_rows(atx)
	var f_lev := XGrowthForge.detail_lines(XGrowthForge.LEVIATHAN_RECIPE, h)
	var f_atx := XGrowthForge.detail_lines(XGrowthForge.ATARAXIA_RECIPE, hub)

	_check("t5_help_and_forge_text_sync",
		not hrows.any(func(x): return str(x).contains("额外最大生命"))
		and hrows.any(func(x): return str(x) == "伤害：随常态最大生命提高")
		and hub_rows.any(func(x): return str(x) == "效果：物理伤害无视目标10%物抗（混合招只算物理部分）")
		and atx_rows.any(func(x): return str(x) == "效果：物理伤害无视目标15%物抗（混合招只算物理部分）")
		and atx_rows.any(func(x): return str(x).contains("4个完整回合"))
		and not f_lev.any(func(x): return str(x).contains("基础生命额外"))
		and f_lev.has("最大生命×1.6")
		and not f_atx.any(func(x): return str(x).contains("基础物理攻击额外"))
		and f_atx.has("物理伤害无视目标15%物抗（混合招只算物理部分）") and not f_atx.any(func(x): return str(x).contains("10%"))
		and f_atx.has("扬名时物理攻击×1.3"),
		{"h": hrows, "hub": hub_rows, "f_lev": f_lev, "f_atx": f_atx})

	# 低层 1F：零层心钢照常显示升阶进度；1 阶被楼层截断不写「已达上限」，改写「达到更高楼层可解锁生效阶数，已攒层数会保留」（R1 P3-1）
	s.set_variable(20, 1)
	var h0 := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	var h1 := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	h1[XHeartsteel.STACKS] = XHeartsteel.stage_need(1)
	var hb1 := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	hb1[XHubris.FAME] = XHeartsteel.stage_need(1)
	var r0 := XGrowthHelp.heart_rows(h0)
	var r1 := XGrowthHelp.heart_rows(h1)
	var rb1 := XGrowthHelp.hubris_rows(hb1)
	_check("t5_low_floor_cap_note_zero_vs_clipped",
		XTianqiGear.cap_note("heartsteel_stage", 0) == ""
		and XTianqiGear.cap_note("heartsteel_stage", 1) == ""
		and not XTianqiGear.floor_locked("heartsteel_stage", 0)
		and XTianqiGear.floor_locked("heartsteel_stage", 1)
		and not str(r0[0]).contains(XTianqiGear.CAP_TEXT) and str(r0[1]).contains("升阶还需")
		and not str(r1[0]).contains(XTianqiGear.CAP_TEXT) and str(r1[1]) == "进度：达到更高楼层可解锁生效阶数，已攒层数会保留"
		and not str(rb1[0]).contains(XTianqiGear.CAP_TEXT) and str(rb1[1]) == "进度：达到更高楼层可解锁生效阶数，已攒层数会保留"
		and not (r1 + rb1).any(func(x): return str(x).contains("已达上限")),
		[r0.slice(0, 2), r1.slice(0, 2), rb1.slice(0, 2)])
	# 表上限 10 阶且楼层放开（30 层）才写「已达上限」；15 层只放开 5 阶时 15 阶也是楼层夹阶
	s.set_variable(20, 15)
	var h15 := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	h15[XHeartsteel.STACKS] = XHeartsteel.stage_need(15)
	var r15_low := XGrowthHelp.heart_rows(h15)
	s.set_variable(20, 30)
	var r15_top := XGrowthHelp.heart_rows(h15)
	_check("t5_floor_lock_vs_table_cap",
		not str(r15_low[0]).contains(XTianqiGear.CAP_TEXT) and str(r15_low[1]).contains("达到更高楼层")
		and str(r15_top[0]).contains(XTianqiGear.CAP_TEXT) and str(r15_top[1]).contains("已达上限")
		and not XTianqiGear.floor_locked("heartsteel_stage", 15),
		[r15_low.slice(0, 2), r15_top.slice(0, 2)])


func _test_6_rollback_and_xiyou_untouched() -> void:
	# 1) 天启篇回退开关 ARTIFACT_CAP = false
	var s := _make_state(true, 30)
	var a := s.actor(1)
	a.change_level(60)
	_clear_equips(a)
	var bare_mhp := a.mhp
	var bare_atk := a.atk
	var h := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	h[XHeartsteel.STACKS] = XHeartsteel.stage_need(15)
	h[XHeartsteel.LEGACY_HP] = 20000
	var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	hub[XHubris.FAME] = XHeartsteel.stage_need(15)
	var atx := XGear.template("armor", XHubris.ATARAXIA).duplicate(true)

	XTianqiGear.ARTIFACT_CAP = false
	_wear_art(a, h)
	var rb_mhp := a.mhp
	var rb_cast := XHeartsteel.cast_scale(a)
	_wear_art(a, hub)
	var rb_atk := a.atk
	var rb_ok := not XTianqiGear.cap_on() \
		and _near(XHeartsteel.hp_rate(h), 2.5) and _near(rb_cast, 2.5) \
		and _near(XHubris.rate_for(hub, XHubris.growth(hub)), 2.6) \
		and _near(XHubris.pierce_rate(hub), 0.18) and _near(XHubris.pierce_rate(atx), 0.27) \
		and float(XTianqiGear.effective_params(h)[0]) == 10000.0 \
		and float(XTianqiGear.effective_params(hub)[2]) == 1000.0 \
		and rb_mhp > bare_mhp * 2.5 and rb_atk >= bare_atk + 1000.0
	XTianqiGear.ARTIFACT_CAP = true
	_check("t6_rollback_switch_off_restores_legacy", rb_ok, [bare_mhp, rb_mhp, rb_cast, bare_atk, rb_atk])

	# 2) 西游档零改动（ARTIFACT_CAP = true 但 XTianqi.active = false）
	var old := _make_state(false, 1)
	var oa := old.actor(1)
	oa.change_level(60)
	_clear_equips(oa)
	var ob_mhp := oa.mhp
	var ob_atk := oa.atk
	_wear_art(oa, h)
	var xy_mhp := oa.mhp
	var xy_cast := XHeartsteel.cast_scale(oa)
	_wear_art(oa, hub)
	var xy_atk := oa.atk
	var xy_hrows := XGrowthHelp.heart_rows(h)
	var xy_hub_rows := XGrowthHelp.hubris_rows(hub)
	var xy_f_atx := XGrowthForge.detail_lines(XGrowthForge.ATARAXIA_RECIPE, hub)
	var cr := XGear.template("armor", XDemonCrown.ARMOR).duplicate(true)
	cr[XDemonCrown.BONUS] = 900.0
	XDemonCrown.describe(cr)
	var cr_t21: Array = (cr.traits as Array).filter(func(t): return bool(t.get("_codexCrown", false)))

	_check("t6_xiyou_save_zero_changes",
		not XTianqi.active(old) and not XTianqiGear.cap_on()
		and _near(XHeartsteel.hp_rate(h), 2.5) and _near(xy_cast, 2.5)
		and _near(XHubris.rate_for(hub, XHubris.growth(hub)), 2.6)
		and _near(XHubris.pierce_rate(hub), 0.18) and _near(XHubris.pierce_rate(atx), 0.27)
		and float(XTianqiGear.effective_params(h)[0]) == 10000.0
		and float(XTianqiGear.effective_params(hub)[2]) == 1000.0
		and xy_mhp > ob_mhp * 2.5 and xy_atk >= ob_atk + 1000.0
		and xy_hrows.any(func(x): return str(x) == "成长：额外最大生命＋20000")
		and xy_hrows.any(func(x): return str(x) == "伤害：[700＋常态最大生命×6%]×2.5")
		and xy_hub_rows.any(func(x): return str(x) == "效果：物防穿透18%")
		and xy_f_atx.has("基础物理攻击额外＋500") and xy_f_atx.has("物理防御穿透由18%提高至27%")
		and cr_t21.size() == 8 and cr_t21.all(func(t): return _near(float(t.value), 10.0)),
		[ob_mhp, xy_mhp, xy_cast, ob_atk, xy_atk, xy_f_atx])
	_wear_art(oa, null)


## 帮助卡里（去掉转义码后）以 head 开头的行：取 XHelpCard._content 对成长装备走的那份（XGrowthHelp.rows＝view→describe→descParams），
## content() 的 v0.43 分节排版会去掉「效果：」等标签，不好按前缀数
func _card_lines(obj: Dictionary, head: String) -> Array:
	var code := RegEx.create_from_string("(?i)\\\\c\\[\\d+\\]")
	var out := []
	for r in XGrowthHelp.rows(obj, 2):
		var t := code.sub(str(r[0]), "", true).replace(":", "：")
		if t.begins_with(head):
			out.append(t)
	return out


## note 里以 head 开头的 APs 行数（describe 直接写进 note 的那份）
func _note_count(obj: Dictionary, head: String) -> int:
	return str(obj.get("note", "")).count("text=" + head) + str(obj.get("note", "")).count("text=\\c[1]" + head)


func _test_7_help_rewrite_idempotent() -> void:
	# 天启篇 1 层：清 Armors 表缓存，按正常入口重载（载入时 describe 四件原件）
	var s := _make_state(true, 1)
	XDB._tables.erase("Armors")
	var heart_tpl: Dictionary = XDB.rec("Armors", XHeartsteel.ARMOR)
	var hub_tpl: Dictionary = XDB.rec("Armors", XHubris.ARMOR)
	var t_dmg := _card_lines(heart_tpl, "伤害：")
	var t_prog := _card_lines(heart_tpl, "进度：")
	var t_pierce := _card_lines(hub_tpl, "效果：物")
	var t_hprog := _card_lines(hub_tpl, "进度：")
	_check("t7_tianqi_reload_armors_view_single_rows",
		t_dmg == ["伤害：随常态最大生命提高"] and t_prog.size() == 1
		and t_pierce == ["效果：物理伤害无视目标10%物抗（混合招只算物理部分）"] and t_hprog.size() == 1,
		[t_dmg, t_prog, t_pierce, t_hprog])

	# 楼层夹阶实例（1 层、1 实阶）连续 describe 两次再看卡
	var h1 := XGear.template("armor", XHeartsteel.ARMOR).duplicate(true)
	h1[XHeartsteel.STACKS] = XHeartsteel.stage_need(1)
	var u1 := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	u1[XHubris.FAME] = XHeartsteel.stage_need(1)
	for i in 2:
		XGrowthHelp.describe(h1)
		XGrowthHelp.describe(u1)
	var lock := "进度：" + XTianqiGear.FLOOR_LOCK_TEXT
	var i_dmg := _card_lines(h1, "伤害：")
	var i_prog := _card_lines(h1, "进度：")
	var i_pierce := _card_lines(u1, "效果：物")
	var i_hprog := _card_lines(u1, "进度：")
	_check("t7_repeat_describe_idempotent",
		_note_count(h1, "伤害：") == 1 and _note_count(h1, "进度：") == 1
		and _note_count(u1, "效果：物") == 1 and _note_count(u1, "进度：") == 1
		and i_dmg == ["伤害：随常态最大生命提高"] and i_prog == [lock]
		and i_pierce == ["效果：物理伤害无视目标10%物抗（混合招只算物理部分）"] and i_hprog == [lock],
		[i_dmg, i_prog, i_pierce, i_hprog, _note_count(h1, "伤害："), _note_count(u1, "进度：")])

	# 切回西游档：同一批模板（天启篇载入时 describe 过）与实例，只剩西游档那一套
	var old := _make_state(false, 1)
	var x_tdmg := _card_lines(heart_tpl, "伤害：")
	var x_tpierce := _card_lines(hub_tpl, "效果：物")
	var x_idmg := _card_lines(h1, "伤害：")
	var x_iprog := _card_lines(h1, "进度：") + _card_lines(u1, "进度：")
	var x_ipierce := _card_lines(u1, "效果：物")
	var all_x: Array = x_tdmg + x_tpierce + x_idmg + x_iprog + x_ipierce
	_check("t7_switch_back_xiyou_no_cross_rows",
		not XTianqi.active(old)
		and x_tdmg.size() == 1 and str(x_tdmg[0]).begins_with("伤害：[700＋")
		and x_idmg.size() == 1 and str(x_idmg[0]).begins_with("伤害：[700＋")
		and x_tpierce == ["效果：物防穿透18%"] and x_ipierce == ["效果：物防穿透18%"]
		and x_iprog.size() == 2 and x_iprog.all(func(x): return str(x).contains("升阶还需"))
		and not all_x.any(func(x): return str(x).contains("随常态") or str(x).contains("无视目标") or str(x).contains("达到更高楼层")),
		[x_tdmg, x_tpierce, x_idmg, x_iprog, x_ipierce])
	XDB._tables.erase("Armors")  # 别把天启篇 describe 过的表留给后面的用例
