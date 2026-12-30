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
	XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
	A.ENABLED = true
	M.ENABLED = true
	F.clear_cache()

	_test_t628_caps_and_integer_cards()
	_test_split_hits_runtime()
	_test_main_sub_ults_runtime()
	_test_crisis_free_mp_and_pdef_only()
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
	var tid := 2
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

	# 2) 追击／反击每回合合计含档 ≤ 3.0（含 P3-3 追击溅射另 2 敌各 10%）
	var follow_checks := {
		"red_aftershock": R.COEF_AFTERSHOCK * 2.5,
		"mm_counter_x2": M.COEF_COUNTER * float(M.COUNTER_PER_TURN) * 2.5,
		"mm_frenzy_chase_with_splash": (M.COEF_CHASE + M.COEF_CHASE_SPLASH * float(M.SPLASH_COUNT)) * 2.5,
	}
	var over_follow := {}
	for k in follow_checks:
		if float(follow_checks[k]) > 3.0 + 1e-6:
			over_follow[k] = follow_checks[k]
	check("all_followups_le_3_per_turn", over_follow.is_empty(), over_follow)

	# 2.5) P2-1：翼刃连刺脉动 5 段含档 ≤ 11（常规单体上限）
	var thrusts_pulse_full := A.COEF_THRUSTS * float(A.THRUSTS_HITS + A.THRUSTS_PULSE_EXTRA) * 2.5
	check("alien_thrusts_pulse_5_hits_le_11", is_equal_approx(A.COEF_THRUSTS, 0.8) and thrusts_pulse_full <= 11.0 + 1e-6, [A.COEF_THRUSTS, thrusts_pulse_full])

	# 3) 大招主目标 ≤ 30.0、副目标 ≤ 16.0（P2-2／P3-1：附带爆炸、引爆、焦土／余震算进各自目标合计）
	var ult_red_main_ov := (R.COEF_ULT * float(R.ULT_HITS) * red_ov + R.COEF_AFTERSHOCK + R.COEF_SCORCH * float(R.SCORCH_TURNS)) * 2.5
	var ult_red_sub_ov := (R.SUB_COEF_ULT * float(R.ULT_HITS) * red_ov + R.COEF_AFTERSHOCK + R.COEF_SCORCH * float(R.SCORCH_TURNS)) * 2.5
	var ult_alien_main := (A.COEF_FINALE * float(A.FINALE_HITS) + A.COEF_FINALE_EXPLODE * float(A.FINALE_MAX_BLASTS)) * 2.5  # 27.5
	var ult_alien_sub := (A.SUB_COEF_FINALE * float(A.FINALE_HITS) + A.COEF_FINALE_EXPLODE * float(A.FINALE_MAX_BLASTS)) * 2.5  # 15.5
	var ult_alien_phantom := A.COEF_PHANTOM * float(A.PHANTOM_HITS) * 2.5  # 28.0
	var ult_mm_main := (M.COEF_DIVE * float(M.DIVE_HITS) + M.COEF_BLACK_THORN * float(M.BLACK_THORN_COUNT) + M.LACER_COEF * float(M.LACER_MAX)) * 2.5  # 28.0
	var ult_mm_sub := (M.SUB_COEF_DIVE * float(M.DIVE_HITS) + M.LACER_COEF * float(M.LACER_MAX)) * 2.5  # 14.0（+期望 1 刺 = 16.0）
	check("all_ults_within_t628_cap", ult_red_main_ov <= 30.0 + 1e-6 and ult_red_sub_ov <= 16.0 + 1e-6
			and ult_alien_main >= 24.0 - 1e-6 and ult_alien_main <= 30.0 + 1e-6 and ult_alien_sub <= 16.0 + 1e-6
			and ult_alien_phantom <= 30.0 + 1e-6
			and ult_mm_main >= 24.0 - 1e-6 and ult_mm_main <= 30.0 + 1e-6 and ult_mm_sub <= 16.0 + 1e-6,
			[ult_red_main_ov, ult_red_sub_ov, ult_alien_main, ult_alien_sub, ult_alien_phantom, ult_mm_main, ult_mm_sub])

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
		if int(stid) == R.ST_SCORCH:  # T935 文字审定稿：焦土写「物攻 ×0.5」（用词表：倍率写 ×小数），只放这一处
			note = note.replace("物攻 ×0.5", "物攻")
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
	# P3-3：噬龙狂热追击恢复溅射另 2 敌各 10%（主 2.5＋2×0.25＝3.0 ≤ 3.0），3 敌场应命中全部 3 敌且主伤约溅射 10 倍
	var e_kill = logic3.enemies[0]
	var e_other1 = logic3.enemies[1]
	var e_other2 = logic3.enemies[2]
	var hp0_before := float(e_kill.hp)
	var hp1_before := float(e_other1.hp)
	var hp2_before := float(e_other2.hp)
	XStateEffects.force_critical = true
	var chase_logs := M._chase(logic3, u3, M.MM_KING_SPIKE, e_other1)
	XStateEffects.force_critical = false
	var chase_targets := {}
	for x in chase_logs:
		if x is Dictionary and x.get("type") == "hit" and x.get("target") != null:
			chase_targets[x.target.get_instance_id()] = true
	var d_main := hp1_before - float(e_other1.hp)
	var d_sp0 := hp0_before - float(e_kill.hp)
	var d_sp2 := hp2_before - float(e_other2.hp)
	check("frenzy_chase_restores_splash_le_3",
			chase_targets.size() == 3 and d_main > 0.0 and d_sp0 > 0.0 and d_sp2 > 0.0
			and d_main > d_sp0 * 5.0 and d_main > d_sp2 * 5.0,
			[chase_targets.size(), d_main, d_sp0, d_sp2])
	logic3.end_battle()


# ---- 2.5. P2-2／P3-1 全体大招主副分算实跑 ----

func _test_main_sub_ults_runtime() -> void:
	var s := _new_tq_state()
	var fk := s.actor(181)
	var mm := s.actor(182)
	fk.change_level(65)
	mm.change_level(65)
	fk.recover_all()
	mm.recover_all()
	var logic := _make_logic(s, [181, 182], 3)
	var u_fk = logic.actors[0]
	var u_mm = logic.actors[1]
	var es := logic.enemies

	# 1) splits 识别：四招全体大招分主副，其余全体招不分
	var sk_red_ult := XDB.rec("Skills", R.ULT)
	var sk_alien_ult := XDB.rec("Skills", A.FINALE)
	var sk_mm_base_ult := XDB.rec("Skills", M.MM_RUINER_DIVE)
	var sk_mm_king_ult := XDB.rec("Skills", M.MM_KING_DIVE)
	check("ults_splits_true_others_false",
			XTianqiSkills.splits(sk_red_ult) and XTianqiSkills.splits(sk_alien_ult)
			and XTianqiSkills.splits(sk_mm_base_ult) and XTianqiSkills.splits(sk_mm_king_ult)
			and not XTianqiSkills.splits(XDB.rec("Skills", R.FLASH))
			and not XTianqiSkills.splits(XDB.rec("Skills", A.PULSE_SWEEP))
			and not XTianqiSkills.splits(XDB.rec("Skills", F.FK_WING_SWEEP)))

	# 2) sub_ratio 匹配副÷主
	F.set_fukong_route(u_fk, "red")
	var r_red := XTianqiSkills.sub_ratio(u_fk, es[0], sk_red_ult)
	F.set_fukong_route(u_fk, "alien")
	var r_alien := XTianqiSkills.sub_ratio(u_fk, es[0], sk_alien_ult)
	F.set_miemiezi_king(u_mm, true)
	var r_mm := XTianqiSkills.sub_ratio(u_mm, es[0], sk_mm_king_ult)
	check("ults_sub_ratio_exact",
			is_equal_approx(r_red, R.SUB_COEF_ULT / R.COEF_ULT)
			and is_equal_approx(r_alien, A.SUB_COEF_FINALE / A.COEF_FINALE)
			and is_equal_approx(r_mm, M.SUB_COEF_DIVE / M.COEF_DIVE),
			[r_red, r_alien, r_mm])

	# 3) 实打 3 敌人：指定 es[1] 为主目标，主目标吃主系数、其余两副目标吃副系数，act 收尾清 _mains
	for t in es:
		t.hp = t.mhp
	F.set_fukong_route(u_fk, "red")
	F.set_qi(logic, u_fk, 3)
	XStateEffects.force_critical = true
	var hp_r0: Array = es.map(func(t): return float(t.hp))
	logic.execute(u_fk, sk_red_ult, es[1], true)
	var main_recorded_red = XTianqiSkills.main_target(u_fk, R.ULT)
	var lost_r := [hp_r0[0] - float(es[0].hp), hp_r0[1] - float(es[1].hp), hp_r0[2] - float(es[2].hp)]
	XTianqiSkills.clear_main(u_fk)
	check("red_ult_main_hits_harder_than_subs",
			is_same(main_recorded_red, es[1]) and lost_r[1] > lost_r[0] * 2.0 and is_equal_approx(lost_r[0], lost_r[2]),
			lost_r)

	for t in es:
		t.hp = t.mhp
	F.set_fukong_route(u_fk, "alien")
	var hp_a0: Array = es.map(func(t): return float(t.hp))
	logic.execute(u_fk, sk_alien_ult, es[2], true)
	var lost_a := [hp_a0[0] - float(es[0].hp), hp_a0[1] - float(es[1].hp), hp_a0[2] - float(es[2].hp)]
	XTianqiSkills.clear_main(u_fk)
	check("alien_ult_main_hits_harder_than_subs",
			lost_a[2] > lost_a[0] * 4.0 and is_equal_approx(lost_a[0], lost_a[1]), lost_a)

	for t in es:
		t.hp = t.mhp
	var hp_m0: Array = es.map(func(t): return float(t.hp))
	logic.execute(u_mm, sk_mm_king_ult, es[0], true)
	var lost_m := [hp_m0[0] - float(es[0].hp), hp_m0[1] - float(es[1].hp), hp_m0[2] - float(es[2].hp)]
	XTianqiSkills.clear_main(u_mm)
	XStateEffects.force_critical = false
	check("mm_ult_main_hits_harder_than_subs",
			lost_m[0] > lost_m[1] * 1.8 and is_equal_approx(lost_m[1], lost_m[2]), lost_m)

	# 4) MAIN_SUB=false 回退：全体同系数且 splits 返假
	XTianqiSkills.MAIN_SUB = false
	var off_splits := XTianqiSkills.splits(sk_red_ult) or XTianqiSkills.splits(sk_alien_ult) or XTianqiSkills.splits(sk_mm_king_ult)
	XTianqiSkills.MAIN_SUB = true
	check("main_sub_switch_off_reverts", not off_splits)
	logic.end_battle()


# ---- 2.6. P2-3 危机暴走不扣 MP ＋ Kyo 12-02 物防−20%（魔防不变）＋ 文字核对 ----

func _test_crisis_free_mp_and_pdef_only() -> void:
	# 1) P2-3：危机暴走自动龙闪不扣 MP，且 0 MP 也能放出 3 段龙闪
	var s := _new_tq_state()
	var fk := s.actor(181)
	fk.change_level(50)
	fk.recover_all()
	F.set_fukong_route(fk, "red")
	var logic := _make_logic(s, [181], 1)
	var u = logic.actors[0]
	var e = logic.enemies[0]
	u.mp = 0.0
	u.hp = floorf(float(u.mhp) * 0.4)
	var ehp0 := float(e.hp)
	var logs := F.flush_counters(logic)
	var hits := logs.filter(func(x): return x is Dictionary and x.get("type") == "hit" and is_same(x.get("target"), e))
	check("crisis_flash_fires_at_zero_mp_and_stays_zero",
			float(e.hp) < ehp0 and hits.size() >= 3 and is_equal_approx(float(u.mp), 0.0) and not u.cooldowns.has(R.FLASH),
			[ehp0 - float(e.hp), hits.size(), u.mp, u.cooldowns])
	logic.end_battle()

	# 2) Kyo 12-02：芙空龙气活性与咩咩子软化／破甲仅降物防 20%，魔防不变
	var s2 := _new_tq_state()
	var fk2 := s2.actor(181)
	var mm2 := s2.actor(182)
	fk2.change_level(30)
	mm2.change_level(40)
	fk2.recover_all()
	mm2.recover_all()
	var logic2 := _make_logic(s2, [181, 182], 1)
	var uf = logic2.actors[0]
	var um = logic2.actors[1]
	var e2 = logic2.enemies[0]
	var f_def0 := float(uf.def)
	var f_mdf0 := float(uf.mdf)
	F.set_qi(logic2, uf, 3)
	check("fukong_qi_active_only_lowers_pdef",
			uf.state_ids.has(F.ST_QI_ACTIVE) and absf(float(uf.def) - floorf(f_def0 * 0.8)) <= 2.0 and is_equal_approx(float(uf.mdf), f_mdf0),
			[f_def0, uf.def, f_mdf0, uf.mdf])
	var m_def0 := float(um.def)
	var m_mdf0 := float(um.mdf)
	M.enter_soft(logic2, um)
	check("mm_soft_only_lowers_pdef",
			um.state_ids.has(M.ST_SOFT) and absf(float(um.def) - floorf(m_def0 * 0.8)) <= 2.0 and is_equal_approx(float(um.mdf), m_mdf0),
			[m_def0, um.def, m_mdf0, um.mdf])
	var e_def0 := float(e2.def)
	var e_mdf0 := float(e2.mdf)
	logic2._state_add(e2, M.ST_ARMOR_BREAK)
	e2.param_mark_dirty()
	e2.param_refresh()
	check("mm_armor_break_only_lowers_pdef",
			e2.state_ids.has(M.ST_ARMOR_BREAK) and absf(float(e2.def) - floorf(e_def0 * 0.8)) <= 2.0 and is_equal_approx(float(e2.mdf), e_mdf0),
			[e_def0, e2.def, e_mdf0, e2.mdf])
	logic2.end_battle()

	# 3) R1 文字精确核对（7①②③④＋物防−20%）
	var d_dive := "\n".join(XTianqiFukong._all_specs()[R.DIVE][9])
	var d_flash := "\n".join(XTianqiFukong._all_specs()[R.FLASH][9])
	var d_ult := "\n".join(XTianqiFukong._all_specs()[R.ULT][9])
	var d_kfrenzy := "\n".join(XTianqiFukong._all_specs()[M.MM_KING_FRENZY][9])
	var d_qiact := "\n".join(XTianqiFukong._all_specs()[F.FK_DRAGON_ACTIVITY][9])
	check("r1_card_texts_exact",
			d_dive.contains("条件：滞空｜目标：敌方单体，波及其余敌人")
			and d_flash.contains("条件：龙气≥1｜目标：敌方全体｜冷却：3回合")
			and d_flash.contains("伤害：火焰，每层龙气造成 1 段（物攻 ×1），无视护盾与目标 25% 双抗")
			and d_ult.contains("条件：龙气·三｜目标：敌方全体｜冷却：5回合")
			and d_ult.contains("消耗全部龙气，施放后进入滞空")
			and d_kfrenzy.contains("同时追击「金刚飞刺砸」（物攻 ×1，溅射另 2 敌各 ×0.1）；连斩冷却 −1 回合")
			and d_qiact.contains("物抗 −20%"),
			[d_dive, d_flash, d_ult, d_kfrenzy, d_qiact])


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
	# 检查全部 24 个主动技：5 个普攻替代为 0%，19 个技能向库里同档靠拢（常规 5%、爆发 10%、大招 20%、功能 10% 或 20%，无 15%）
	var free_basics := [F.FK_WING_SWEEP, F.FK_RED_GLIDE, F.FK_ALIEN_THRUSTS, F.MM_FLYING_SPIKE, F.MM_KING_SPIKE]
	var bad_mp := []
	var cheaper := 0
	XTianqiSkillPeak.ENABLED = false   # T900：高等级效果默认开，功能招按等级省消耗；这里核落表的百分比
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
			if not (pct in [5, 10, 20]) or not is_equal_approx(float(cost.mp), expect) or float(cost.mp) <= 0.0:
				bad_mp.append([sid, "mismatch", pct, cost.mp, expect])
	check("all_24_active_mp_costs_match", bad_mp.is_empty() and F.MP_COST_PCT.size() == 24, bad_mp)
	XTianqiSkillPeak.ENABLED = true
	var bad_on := []
	for sid in F.MP_COST_PCT.keys():   # 开着：每招＝落表消耗 × 这一招的消耗倍率，只会更省
		var sk := XDB.rec("Skills", int(sid))
		var who = u_fk if F.ALL_FUKONG_SKILLS.has(int(sid)) else u_mm
		var rate := XTianqiSkillPeak.cost_rate(who, sk)
		var full := floorf(float(who.mmp) * float(F.MP_COST_PCT[sid]) / 100.0)
		var got := float(logic.skill_cost(who, sk).mp)
		cheaper += int(rate < 1.0 and got < full)
		if rate > 1.0 or absf(got - full * rate) > 1.0:
			bad_on.append([sid, got, full, rate])
	check("mp_costs_with_skill_level", bad_on.is_empty() and cheaper == 4, [cheaper, bad_on])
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
