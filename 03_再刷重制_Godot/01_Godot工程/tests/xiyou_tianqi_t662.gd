extends Node
## 【小A·天启篇·T662】芙空与咩咩子数值、MP 消耗、T628 档上限、PROVISIONAL 清理与 T649 P3-2 暴击溢出走 item_cri 专项。

const F := preload("res://modes/xiyou/core/tianqi_fukong.gd")
const R := preload("res://modes/xiyou/core/tianqi_fukong_red.gd")
const A := preload("res://modes/xiyou/core/tianqi_fukong_alien.gd")
const M := preload("res://modes/xiyou/core/tianqi_miemiezi.gd")

var passed := 0
var total := 0


func check(name: String, cond: bool, detail = null) -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL ", name, " ", detail)


func _ready() -> void:
	var prev_state := XState.current
	var prev_ph: Dictionary = XTianqiPlaceholders.unlock_override.duplicate()
	var prev_en := [F.ENABLED, A.ENABLED, M.ENABLED]
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	F.ENABLED = true
	A.ENABLED = true
	M.ENABLED = true
	F.clear_cache()

	_test_t628_caps_and_integer_cards()
	_test_split_hits_runtime()
	_test_mp_costs_and_low_mp_guard()
	_test_provisional_cleared()
	_test_crit_overflow_via_item_cri()
	_test_xiyou_untouched()

	F.ENABLED = prev_en[0]
	A.ENABLED = prev_en[1]
	M.ENABLED = prev_en[2]
	XTianqiPlaceholders.unlock_override = prev_ph
	XState.current = prev_state
	F.clear_cache()

	print("TEST_RESULT=", JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _new_tq_state() -> XState:
	var s := XTianqi.start_new_game(3, "lianyu", [181, 182])
	XTianqi.take_pending()
	XState._become_current(s)
	F.clear_cache()
	return s


func _make_logic(s: XState, actor_ids: Array, enemy_count := 2) -> XBattleLogic:
	XState.current = s
	s.party.clear()
	s.battle_slots.clear()
	for id in actor_ids:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	var logic := XBattleLogic.new()
	logic.elite_roll = 100.0
	var tid := 2 if enemy_count <= 2 else 10
	logic.setup(tid, s, XBattleRandom.create(XRandomStream.hex64(20261202)))
	while logic.enemies.size() > enemy_count:
		logic.enemies.pop_back()
	while logic.enemies.size() < enemy_count:
		var clone := XEnemy.new()
		clone.setup(logic.enemies[0].enemy_id, logic.enemies.size())
		logic.enemies.append(clone)
	for e in logic.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp
	return logic


# ---- 1. T628 档上限（单段≤11、追击≤3、常规/爆发/大招）＋附则 E 无小数 ----

func _test_t628_caps_and_integer_cards() -> void:
	var _s := _new_tq_state()
	# 1) 单段含档（×2.5）≤ 11（含红光过载 +60%、咩咩子棘钉满 5 层裂伤 +30%）
	var red_ov := 1.0 + R.OVERLOAD_BONUS
	var single_checks := {
		"base_sweep": F.COEF_WING_SWEEP * 2.5,
		"base_thrust": F.COEF_REVERSE_THRUST * 2.5,
		"base_counter_3qi": F.COEF_RADIANT_COUNTER * 3.0 * 2.5,
		"red_glide_ov": R.COEF_GLIDE * red_ov * 2.5,
		"red_dive_ov": R.COEF_DIVE * red_ov * 2.5,
		"red_flash_ov": R.COEF_FLASH * red_ov * 2.5,
		"red_ult_ov": R.COEF_ULT * red_ov * 2.5,
		"red_aftershock": R.COEF_AFTERSHOCK * 2.5,
		"red_scorch": R.COEF_SCORCH * 2.5,
		"alien_thrusts": A.COEF_THRUSTS * 2.5,
		"alien_blood_jet": A.COEF_BLOOD_JET * 2.5,
		"alien_spin_slash": A.COEF_SPIN_SLASH * 2.5,
		"alien_sweep": A.COEF_SWEEP * 2.5,
		"alien_phantom": A.COEF_PHANTOM * 2.5,
		"alien_finale": A.COEF_FINALE * 2.5,
		"alien_finale_explode": A.COEF_FINALE_EXPLODE * 2.5,
		"alien_erosion_5": A.EROSION_COEF * 5.0 * 2.5,
		"mm_spike": M.COEF_SPIKE * 2.5,
		"mm_splash": M.COEF_SPLASH * 2.5,
		"mm_charge": M.COEF_CHARGE * 2.5,
		"mm_dive": M.COEF_DIVE * 2.5,
		"mm_thorn": M.COEF_BLACK_THORN * 2.5,
		"mm_slash": M.COEF_SLASH * 2.5,
		"mm_strip": M.COEF_STRIP_THORN * 2.5,
		"mm_needles_5lacer": M.COEF_NEEDLES * (1.0 + M.NEEDLES_CAP) * 2.5,
		"mm_lacer_5": M.LACER_COEF * 5.0 * 2.5,
	}
	var over_single := {}
	for k in single_checks:
		if float(single_checks[k]) > 11.0 + 1e-6:
			over_single[k] = single_checks[k]
	check("all_single_hits_le_11", over_single.is_empty(), over_single)

	# 2) 追击／反击每回合合计含档 ≤ 3.0
	var follow_checks := {
		"red_aftershock": R.COEF_AFTERSHOCK * 2.5,
		"mm_counter_x2": M.COEF_COUNTER * float(M.COUNTER_PER_TURN) * 2.5,
		"mm_frenzy_chase": M.COEF_CHASE * 2.5,
	}
	var over_follow := {}
	for k in follow_checks:
		if float(follow_checks[k]) > 3.0 + 1e-6:
			over_follow[k] = follow_checks[k]
	check("all_followups_le_3_per_turn", over_follow.is_empty(), over_follow)

	# 3) 大招合计含档 ≤ 30.0（含全体与追加段）
	var ult_red := R.COEF_ULT * float(R.ULT_HITS) * red_ov * 2.5  # 16.0 ≤ 16.0（全体大招）
	var ult_alien := (A.COEF_FINALE * float(A.FINALE_HITS) + A.COEF_FINALE_EXPLODE * float(A.FINALE_MAX_BLASTS)) * 2.5  # 27.5 ≤ 30.0
	var ult_alien_phantom := A.COEF_PHANTOM * float(A.PHANTOM_HITS) * 2.5  # 28.0 ≤ 30.0
	var ult_mm := (M.COEF_DIVE * float(M.DIVE_HITS) + M.COEF_BLACK_THORN * float(M.BLACK_THORN_COUNT) + M.LACER_COEF * float(M.LACER_MAX)) * 2.5  # 28.0 ≤ 30.0
	check("all_ults_within_t628_cap", ult_red <= 16.0 + 1e-6 and ult_alien <= 30.0 + 1e-6
			and ult_alien_phantom <= 30.0 + 1e-6 and ult_mm <= 30.0 + 1e-6,
			[ult_red, ult_alien, ult_alien_phantom, ult_mm])

	# 4) 附则 E：全部 50+ 技能卡与状态词条不含小数倍数（×a.b）或小数百分比（a.b%），且 ≤3 行、每行 ≤35 字
	var dec_re := RegEx.create_from_string("(×\\d+\\.\\d+|\\d+\\.\\d+%)")
	var bad_dec := []
	var bad_len := []
	for sid in F._all_specs().keys():
		var sk := XDB.rec("Skills", int(sid))
		var desc := str(sk.get("description", ""))
		if dec_re.search(desc) != null:
			bad_dec.append([sid, desc])
		var lines := desc.split("\n")
		if lines.size() > 3:
			bad_len.append([sid, "lines", lines.size()])
		for ln in lines:
			if ln.length() > 35:
				bad_len.append([sid, "len", ln.length(), ln])
	for stid in F.STATE_IDS + R.STATE_IDS + A.STATE_IDS + M.STATE_IDS:
		var st := XDB.rec("States", int(stid))
		var note := str(st.get("note", ""))
		if dec_re.search(note) != null:
			bad_dec.append(["state:" + str(stid), note])
	check("no_decimal_coefs_in_cards_or_states", bad_dec.is_empty(), bad_dec)
	check("all_cards_within_3x35", bad_len.is_empty(), bad_len)


# ---- 2. 拆段与追击实跑验证 ----

func _test_split_hits_runtime() -> void:
	# 1) 红光路：俯冲 2 段、龙闪按 1/2/3 层龙气动态 1/2/3 段、奥义 4 段
	var s := _new_tq_state()
	var fk := s.actor(181)
	fk.change_level(60)
	fk.recover_all()
	F.set_fukong_route(fk, "red")
	var logic := _make_logic(s, [181], 1)
	var e = logic.enemies[0]
	var u = logic.actors[0]
	# 俯冲 2 段
	R.enter_airborne(logic, u)
	var logs_dive := logic.execute(u, XDB.rec("Skills", R.DIVE), e, true)
	var dive_hits := logs_dive.filter(func(x): return x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), e))
	check("red_dive_2_hits", dive_hits.size() == R.DIVE_HITS, dive_hits.size())
	# 龙闪：1 层 1 段，3 层 3 段
	F.set_qi(logic, u, 1)
	var logs_f1 := logic.execute(u, XDB.rec("Skills", R.FLASH), e, true)
	var f1_hits := logs_f1.filter(func(x): return x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), e))
	F.set_qi(logic, u, 3)
	var logs_f3 := logic.execute(u, XDB.rec("Skills", R.FLASH), e, true)
	var f3_hits := logs_f3.filter(func(x): return x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), e))
	check("red_flash_hits_scale_with_qi", f1_hits.size() == 1 and f3_hits.size() == 3, [f1_hits.size(), f3_hits.size()])
	# 奥义 4 段
	var logs_ult := logic.execute(u, XDB.rec("Skills", R.ULT), e, true)
	var ult_hits := logs_ult.filter(func(x): return x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), e))
	check("red_ult_4_hits", ult_hits.size() == R.ULT_HITS, ult_hits.size())
	logic.end_battle()

	# 2) 异化路：血色逆喷射 2 段、奥义·彗星终焉 3 段
	var s2 := _new_tq_state()
	var fk2 := s2.actor(181)
	fk2.change_level(65)
	fk2.recover_all()
	F.set_fukong_route(fk2, "alien")
	var logic2 := _make_logic(s2, [181], 1)
	var u2 = logic2.actors[0]
	var e2 = logic2.enemies[0]
	var logs_bj := logic2.execute(u2, XDB.rec("Skills", A.BLOOD_JET), e2, true)
	var bj_hits := logs_bj.filter(func(x): return x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), e2))
	var logs_fin := logic2.execute(u2, XDB.rec("Skills", A.FINALE), e2, true)
	var fin_hits := logs_fin.filter(func(x): return x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), e2))
	check("alien_blood_jet_2_hits_and_finale_3_hits", bj_hits.size() == A.BLOOD_JET_HITS and fin_hits.size() == A.FINALE_HITS, [bj_hits.size(), fin_hits.size()])
	logic2.end_battle()

	# 3) 咩咩子：裂地冲撞 2 段、破棘灭尽旋·极 4 段、噬龙狂热追击按 COEF_CHASE（1.0）且不溅射
	var s3 := _new_tq_state()
	var mm := s3.actor(182)
	mm.change_level(60)
	mm.recover_all()
	F.set_miemiezi_king(mm, true)
	var logic3 := _make_logic(s3, [182], 3)
	var u3 = logic3.actors[0]
	var e3 = logic3.enemies[0]
	var logs_ch := logic3.execute(u3, XDB.rec("Skills", M.MM_KING_CHARGE), e3, true)
	var ch_hits := logs_ch.filter(func(x): return x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), e3))
	var logs_dv := logic3.execute(u3, XDB.rec("Skills", M.MM_KING_DIVE), e3, true)
	var dv_hits := logs_dv.filter(func(x): return x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), e3))
	check("miemiezi_charge_2_and_dive_4_hits", ch_hits.size() == M.CHARGE_HITS and dv_hits.size() == M.DIVE_HITS, [ch_hits.size(), dv_hits.size()])
	# 噬龙狂热追击：只打 1 目标、不溅射其余敌人，公式按 COEF_CHASE=1.0
	var e_kill = logic3.enemies[0]
	var e_other1 = logic3.enemies[1]
	var e_other2 = logic3.enemies[2]
	var hp1_before := float(e_other1.hp)
	var hp2_before := float(e_other2.hp)
	var chase_logs := M._chase(logic3, u3, M.MM_KING_SPIKE, e_other1)
	var chase_targets := {}
	for x in chase_logs:
		if x is Dictionary and x.get("type") == "hit" and x.get("target") != null:
			chase_targets[x.target.get_instance_id()] = true
	check("frenzy_chase_no_splash_and_single_target",
			chase_targets.size() == 1 and float(e_other1.hp) < hp1_before and is_equal_approx(float(e_other2.hp), hp2_before),
			[chase_targets.size(), hp1_before - float(e_other1.hp), hp2_before - float(e_other2.hp)])
	var _unused = e_kill
	logic3.end_battle()


# ---- 3. 验收 2：全部主动技 MP 消耗落值与低蓝守卫 ----

func _test_mp_costs_and_low_mp_guard() -> void:
	var s := _new_tq_state()
	var fk := s.actor(181)
	var mm := s.actor(182)
	fk.change_level(65)
	mm.change_level(65)
	fk.recover_all()
	mm.recover_all()
	var logic := _make_logic(s, [181, 182], 1)
	var u_fk = logic.actors[0]
	var u_mm = logic.actors[1]
	# 检查全部 24 个主动技：5 个普攻替代为 0%，19 个技能为 5%/10%/15%/20% 最大魔法
	var free_basics := [F.FK_WING_SWEEP, F.FK_RED_GLIDE, F.FK_ALIEN_THRUSTS, F.MM_FLYING_SPIKE, F.MM_KING_SPIKE]
	var bad_mp := []
	for sid in F.MP_COST_PCT.keys():
		var pct := int(F.MP_COST_PCT[sid])
		var sk := XDB.rec("Skills", int(sid))
		var who = u_fk if F.ALL_FUKONG_SKILLS.has(int(sid)) else u_mm
		var cost: Dictionary = logic.skill_cost(who, sk)
		var expect := floorf(float(who.mmp) * float(pct) / 100.0)
		if free_basics.has(int(sid)):
			if pct != 0 or float(cost.mp) != 0.0:
				bad_mp.append([sid, "basic_not_zero", pct, cost.mp])
		else:
			if pct <= 0 or not is_equal_approx(float(cost.mp), expect) or float(cost.mp) <= 0.0:
				bad_mp.append([sid, "mismatch", pct, cost.mp, expect])
	check("all_24_active_mp_costs_match", bad_mp.is_empty() and F.MP_COST_PCT.size() == 24, bad_mp)
	# 隐藏派生技 MP 消耗全为 0
	var bad_hidden_mp := []
	for hid in [F.FK_RADIANT_COUNTER] + R.HIDDEN_SKILLS + A.HIDDEN_SKILLS + M.HIDDEN_SKILLS:
		var hsk := XDB.rec("Skills", int(hid))
		var hcost: Dictionary = logic.skill_cost(u_fk, hsk)
		if float(hcost.mp) != 0.0:
			bad_hidden_mp.append([hid, hcost.mp])
	check("all_hidden_skills_zero_mp", bad_hidden_mp.is_empty(), bad_hidden_mp)
	# 低蓝守卫：MP=0 时耗蓝技不可用、普攻替代仍可用
	u_fk.mp = 0.0
	F.set_qi(logic, u_fk, 3)
	check("low_mp_blocks_costly_allows_basic",
			logic.can_use(u_fk, XDB.rec("Skills", F.FK_WING_SWEEP))
			and not logic.can_use(u_fk, XDB.rec("Skills", F.FK_REVERSE_THRUST)))
	logic.end_battle()


# ---- 4. 验收 3：PROVISIONAL 标签全部清理 ----

func _test_provisional_cleared() -> void:
	check("all_modules_have_numbers_t662",
			str(F.NUMBERS_T662.get("status", "")) == "T662已定值"
			and str(R.NUMBERS_T662.get("status", "")) == "T662已定值"
			and str(A.NUMBERS_T662.get("status", "")) == "T662已定值"
			and str(M.NUMBERS_T662.get("status", "")) == "T662已定值")
	var paths := [
		"res://modes/xiyou/core/tianqi_fukong.gd",
		"res://modes/xiyou/core/tianqi_fukong_red.gd",
		"res://modes/xiyou/core/tianqi_fukong_alien.gd",
		"res://modes/xiyou/core/tianqi_miemiezi.gd",
	]
	var prov_found := []
	for path in paths:
		var scr: Script = load(path)
		if scr.get_script_constant_map().has("PROVISIONAL_T643"):
			prov_found.append(path)
	check("no_provisional_constant_on_modules", prov_found.is_empty(), prov_found)


# ---- 5. 验收 4：T649 P3-2 暴击溢出转化走 item_cri_raw（XNumberBoost／crit_after_cev） ----

func _test_crit_overflow_via_item_cri() -> void:
	var s := _new_tq_state()
	var fk := s.actor(181)
	fk.change_level(65)
	fk.recover_all()
	F.set_fukong_route(fk, "alien")
	var logic := _make_logic(s, [181], 1)
	var u = logic.actors[0]
	var e = logic.enemies[0]
	# 挂 5 层侵蚀（+30% 暴击）＋给芙空挂状态补足面板暴击至 0.90 → 合计 1.20，溢出 20% → 暴伤 +30%（封顶）
	A.add_erosion(logic, e, 5, u)
	var sk := XDB.rec("Skills", A.BLOOD_JET)
	var raw0 := logic.item_cri_raw(u, sk, e)
	var clamped0 := logic.item_cri(u, sk, e)
	check("item_cri_equals_clamped_raw", is_equal_approx(clamped0, clampf(raw0, 0.0, 1.0)), [raw0, clamped0])

	# 让芙空通过学习 488 等或借高暴击确保 raw_cri > 1.0：天启篇超强者默认 cri + 0.50，加 5 层侵蚀 +0.30 = 0.85+，再补一枚 11524 黑刺状态 (+0.50) 仅作暴击测试
	logic._state_add(u, M.ST_BLACK)  # +50% cri → 总暴击 ~1.35+
	u.param_mark_dirty()
	u.param_refresh()
	var raw_high := logic.item_cri_raw(u, sk, e)
	var ops_high := A.damage_ops(sk, u, e)
	var cdmg_high := 0.0
	for o in ops_high:
		if o.field == "criticalAdd":
			cdmg_high += float(o.value)
	var expect_high := minf(A.CRIT_OVER_CAP, maxf(0.0, raw_high - 1.0) * A.CRIT_OVER_RATIO)
	check("crit_overflow_matches_item_cri_raw", raw_high > 1.0 and is_equal_approx(cdmg_high, expect_high),
			[raw_high, cdmg_high, expect_high])

	# 目标免暴击（META_CRIT_IMMUNE）：item_cri_raw 归 0，暴击溢出转化必须为 0（旧实现自己重算会错误给满 +30%）
	e.set_meta(XTianqiCombat.META_CRIT_IMMUNE, true)
	var raw_imm := logic.item_cri_raw(u, sk, e)
	var ops_imm := A.damage_ops(sk, u, e)
	var cdmg_imm := 0.0
	for o in ops_imm:
		if o.field == "criticalAdd":
			cdmg_imm += float(o.value)
	check("crit_overflow_zero_when_target_crit_immune", is_equal_approx(raw_imm, 0.0) and is_equal_approx(cdmg_imm, 0.0),
			[raw_imm, cdmg_imm])
	e.remove_meta(XTianqiCombat.META_CRIT_IMMUNE)

	# 目标高暴击闪避（crit_after_cev 减法扣到 ≤1.0）：借挂状态给敌人加暴击闪避 +0.60（非底子，不受 cap 封顶）
	# 构造带 cev 的状态或直接看非暴击技能（damage.critical=false）
	var non_crit_sk := sk.duplicate(true)
	non_crit_sk.damage.critical = false
	var raw_nc := logic.item_cri_raw(u, non_crit_sk, e)
	var ops_nc := A.damage_ops(non_crit_sk, u, e)
	var cdmg_nc := 0.0
	for o in ops_nc:
		if o.field == "criticalAdd":
			cdmg_nc += float(o.value)
	check("crit_overflow_zero_on_non_critical_skill", is_equal_approx(raw_nc, 0.0) and is_equal_approx(cdmg_nc, 0.0),
			[raw_nc, cdmg_nc])

	# 暴击闪避（crit_after_cev 减法）真测：通过 e.horseman.rec 临时给敌人加暴击闪避特性（dataId=3），确认 item_cri_raw 与暴击溢出转化同步扣除目标 cev
	var prev_hm: Dictionary = e.horseman
	var d_cev: Dictionary = e.data().duplicate(true)
	var trs: Array = d_cev.get("traits", []).duplicate(true)
	trs.append({"code": XBattler.TRAIT_XPARAM, "dataId": 3, "value": 0.45})
	d_cev["traits"] = trs
	e.horseman = {"rec": d_cev, "knight": false}
	e.param_mark_dirty()
	e.param_refresh()
	var cev_now := float(e.cev)
	var raw_cev := logic.item_cri_raw(u, sk, e)
	var ops_cev := A.damage_ops(sk, u, e)
	var cdmg_cev := 0.0
	for o in ops_cev:
		if o.field == "criticalAdd":
			cdmg_cev += float(o.value)
	var expect_cev := minf(A.CRIT_OVER_CAP, maxf(0.0, raw_cev - 1.0) * A.CRIT_OVER_RATIO)
	check("crit_overflow_respects_crit_after_cev",
			cev_now > 0.0 and raw_cev < raw_high - 0.01 and is_equal_approx(cdmg_cev, expect_cev),
			[cev_now, raw_high, raw_cev, cdmg_cev, expect_cev])
	e.horseman = prev_hm
	e.param_mark_dirty()
	e.param_refresh()
	logic.end_battle()


# ---- 6. 验收 5：西游档零改动 ----

func _test_xiyou_untouched() -> void:
	var xy := XState.new_game_blank()
	xy.add_actor(1)
	XState._become_current(xy)
	F.clear_cache()
	check("xiyou_not_tianqi", not XTianqi.active(xy))
	check("xiyou_no_fukong_skills_exposed",
			not F.has_skill(F.FK_RED_COMET_ULT) and not F.has_skill(A.FINALE) and not F.has_skill(M.MM_KING_DIVE))
	var logic := XBattleLogic.new()
	logic.setup(2, xy, XBattleRandom.create(XRandomStream.hex64(12345)))
	var a0 = logic.actors[0]
	var e0 = logic.enemies[0]
	var atk_sk := XDB.rec("Skills", 1)
	check("xiyou_item_cri_matches_clamped_raw",
			is_equal_approx(logic.item_cri(a0, atk_sk, e0), clampf(logic.item_cri_raw(a0, atk_sk, e0), 0.0, 1.0)))
	logic.end_battle()
