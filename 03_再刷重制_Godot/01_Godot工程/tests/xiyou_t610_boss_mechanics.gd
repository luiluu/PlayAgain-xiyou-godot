extends Node
## 【小A·T610（E4＋R1 返修）】敌人统一线 E4 首领机制改写（启封，影子模式）。
## 验收覆盖：
## 1. 逐只核对全部 E4/R1 覆盖行＋93 招 D299 吸血口径＋P2-2 实扣对齐（5557→15%、8202/8203/8208 撤回待定、10527→直伤、10503/10504/8206/8207 标设计改动）＋P3 已定项（372/454/2662/771/3570 等）。
## 2. 29 层太白金星 8111/1460 附伤 × 3798 最后通牒 7 段：旧 per="segment" 超 40% 集火线（m=1 标超额），
##    提案 per="cast_target" 每招对同一目标只计 1 次附伤，集火系数 m 正常反解，且显式标「待Kyo拍板（新机制提案）」（P2-4）。
## 3. P2-1 成长招分项记账：6104 仅加最大生命（不乘出伤，最大生命层数＋回血并进耐久账）；6106/6056 攻魔进出伤倍率、最大生命层数＋回血进耐久账；1460 免伤按真实上身回合折算。
## 4. D299 吸血与 §4.4 mechanic_heal 回复：默认 pct=null（按 D337 不估强度，输出待定＋3.2 上限参考）；给定 pct 时计入耐久与新旧对照。
## 5. §4.4 mechanic_hp 生命% 招单目标整招封顶与影子入账对照（含 857 30%、5557 15%、10542/10543/10550）。
## 6. 开关关时启封零变化（八维＋当前血逐只相等、last_report 为空）＆西游档零改动（开开关也不跑、八维逐只相等）。

const L := preload("res://modes/xiyou/core/tianqi_enemy_line.gd")
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


static func _near(a, b, tol := 0.5) -> bool:
	return a != null and b != null and absf(float(a) - float(b)) <= tol


static func _has_str(arr: Array, needle: String) -> bool:
	for x in arr:
		if str(x).find(needle) >= 0:
			return true
	return false


static func _pend_has(rep: Dictionary, needle: String) -> bool:
	for p in rep.get("pending", []):
		if str(p.get("what", "")).find(needle) >= 0:
			return true
	return false


static func _team() -> Array:
	var t: Array = []
	for m in [9000, 10000, 11000, 10000]:
		t.append({"mhp": m, "def": 3000, "mdf": 3000, "take_phys": 100, "take_mag": 100, "take_certain": 100, "hit": 100})
	t[3]["weak"] = true
	return t


static func _fixture() -> Dictionary:
	return {"H": 1000, "E": 40000, "G": {"2": 150, "3": 180, "4": 200, "5": 220}, "A": {"atk": 2000, "mat": 2000}, "S": 300, "L": 100, "team": _team()}


func _state(tianqi: bool) -> XState:
	var lineup := [1, 2, 8, 9, 10]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
		for id in lineup:
			XTianqi._joining = true
			s.add_actor(int(id))
			XTianqi._joining = false
	else:
		s = XState.new_game(3, 1, [8, 9, 10])
	var legacy := XTianqi.legacy_of("jianxian") if tianqi else 3
	for i in range(1, 9):
		s.flags["DCultyL%d" % i] = i == legacy
	s.map_id = 4
	XState.current = s
	return s


func _battle(s: XState, troop: int, on: bool) -> Array:
	XState.current = s
	L.ENABLED = on
	L.last_report = {}
	seed(610)
	var lg := XBattleLogic.new()
	lg.level_roll = 0.0
	lg.setup(troop, s)
	var ps: Array = []
	for e in lg.enemies:
		var row: Array = []
		for p in 8:
			row.append(e.param(p))
		row.append(e.hp)
		ps.append(row)
	L.ENABLED = false
	return [ps, L.last_report.duplicate(true)]


# ---------------- 一、逐只核对 E4 覆盖行（skill_overrides.json ＋ enemy_line.json） ----------------
func _verify_overrides() -> void:
	# 显式引用两张动态 JSON 文件名，确保选测变更时命中本专项
	_check("tables.paths_declared", L.PATH.ends_with("/enemy_line.json") and L.OVR_PATH.ends_with("/skill_overrides.json"), [L.PATH, L.OVR_PATH])
	var el := L.table()
	var ovr := L.overrides()
	_check("tables.shadow_mode", str(el.get("mode", "")) == "shadow" and str(ovr.get("mode", "")) == "shadow", [el.get("mode"), ovr.get("mode")])

	# 1. 守层者集火序列 2 招（按 yepSeq 核定敌人无 _skills 恒假）
	var c54 := L.shadow_mech_compare(54, "guardian", 372)
	var c129 := L.shadow_mech_compare(129, "guardian", 903)
	_check("ovr.guardian_54_372_focus_5seg", c54.kind == "direct" and str(c54.role) == "focus" and int(c54.segments) == 5 and c54.level == 1 and c54.side_effects_preserved, c54)
	_check("ovr.guardian_129_903_focus_1seg", c129.kind == "direct" and str(c129.role) == "focus" and int(c129.segments) == 1 and c129.level == 1 and c129.side_effects_preserved, c129)

	# 2. 守层者成长招 6104／6106／6056 全部归 growth_account
	for sid in [6104, 6106, 6056]:
		var cg := L.shadow_mech_compare(534, "guardian", sid)
		_check("ovr.growth_%d_keep" % sid, cg.kind == "keep" and str(cg.get("reason", "")) == "growth_account", cg)

	# 3. §4.4 目标生命% 机制招（P2-2 对照启封现行实扣核准后的 6 招，不高于现行）
	var mech_hp_cases := [
		[160, "boss", 857, "target_current_hp", 30, true],
		[161, "boss", 4013, "target_current_hp", 30, true],
		[966, "abyss", 5557, "target_current_hp", 15, true],
		[2017, "boss", 10542, "target_current_hp", 40, true],
		[2017, "boss", 10543, "target_current_hp", 30, true],
		[2025, "boss", 10550, "target_current_hp", 30, true],
	]
	for mc in mech_hp_cases:
		var r := L.shadow_mech_compare(int(mc[0]), str(mc[1]), int(mc[2]))
		var hp: Dictionary = r.get("hp", {})
		_check("ovr.mech_hp_E%d_S%d" % [int(mc[0]), int(mc[2])],
			r.kind == "mechanic_hp" and str(hp.get("basis", "")) == str(mc[3])
			and int(hp.get("cap_per_target_cast_pct", -1)) == int(mc[4])
			and bool(hp.get("nonlethal", false)) == bool(mc[5])
			and not str(r.get("live_tianqi_ref", "")).is_empty()
			and r.side_effects_preserved, r)

	# 4. §4.4 斩杀类（S75、S3950）＋直伤改写（含 P2-2 10527 撤出 mechanic_hp 改直伤，及 8206/8207/10503/10504 标 design_change）
	var c3950 := L.shadow_mech_compare(20, "boss", 3950)
	_check("ovr.exec_20_3950", c3950.kind == "direct" and int(c3950.power_pct) == 150 and int(c3950.get("modifier", {}).get("target_hp_lte_pct", 0)) == 20 and int(c3950.get("modifier", {}).get("power_pct", 0)) == 300, c3950)
	var direct_cases := [
		[2012, "boss", 10519, "major", 250, "mat", 1, false],
		[2013, "boss", 10523, "minor", 150, "atk_mat", 1, false],
		[2013, "boss", 10527, "major", 250, "atk_mat", 1, false],
		[961, "boss", 8206, "major", 250, "mat", 1, true],
		[961, "boss", 8207, "major", 250, "mat", 1, true],
		[981, "abyss", 7007, "major", 250, "atk_mat", 1, false],
		[2022, "boss", 10498, "major", 250, "atk_mat", 6, false],
		[2020, "boss", 10503, "major", 250, "atk", 1, true],
		[2020, "boss", 10504, "major", 250, "atk", 1, true],
		[28, "guardian", 188, "minor", 150, "atk", 1, false],
		[2018, "boss", 3631, "minor", 150, "atk", 3, false],
		[588, "abyss", 4261, "minor", 150, "mat", 3, false],
		[743, "abyss", 4313, "minor", 150, "mat", 3, false],
		[980, "abyss", 6186, "minor", 150, "atk", 6, false],
		[980, "abyss", 6188, "minor", 150, "mat", 6, false],
		[972, "abyss", 7101, "minor", 150, "atk", 3, false],
		[972, "abyss", 7116, "minor", 150, "atk_mat", 2, false],
		[2001, "boss", 10472, "minor", 150, "mat", 1, false],
		[2001, "boss", 10473, "minor", 150, "atk", 2, false],
		[2001, "boss", 10476, "major", 250, "atk", 3, false],
		[2003, "boss", 10490, "minor", 150, "atk", 2, false],
		[2003, "boss", 10491, "minor", 150, "atk", 3, false],
		[2003, "boss", 10492, "minor", 150, "atk", 1, false],
		[2003, "boss", 10493, "minor", 150, "atk", 6, false],
	]
	for dc in direct_cases:
		var r := L.shadow_mech_compare(int(dc[0]), str(dc[1]), int(dc[2]))
		var expect_dc := bool(dc[7])
		_check("ovr.direct_E%d_S%d" % [int(dc[0]), int(dc[2])],
			r.kind == "direct" and str(r.role) == str(dc[3]) and int(r.power_pct) == int(dc[4])
			and str(r.stat) == str(dc[5]) and int(r.segments) == int(dc[6])
			and bool(r.get("design_change", false)) == expect_dc
			and (not expect_dc or not str(r.get("live_tianqi_ref", "")).is_empty())
			and r.side_effects_preserved, r)

	# 4b. P3 已定掉的敌人恒假条件序列、纯 actors 全体序列、4.4 回复（mechanic_heal）
	var r_d372 := L.shadow_mech_compare(1, "boss", 372)
	var r_d454 := L.shadow_mech_compare(1, "boss", 454)
	var r_d2662 := L.shadow_mech_compare(1, "boss", 2662)
	var r_d771 := L.shadow_mech_compare(121, "guardian", 771)
	var r_d3570 := L.shadow_mech_compare(529, "guardian", 3570)
	_check("p3.default_372_5seg_direct", r_d372.kind == "direct" and int(r_d372.segments) == 5 and str(r_d372.role) == "minor", r_d372)
	_check("p3.default_454_1seg_direct", r_d454.kind == "direct" and int(r_d454.segments) == 1, r_d454)
	_check("p3.default_2662_aoe_1seg", r_d2662.kind == "direct" and int(r_d2662.segments) == 1 and int(ovr.default["2662"].target.scope) == 2, r_d2662)
	_check("p3.default_771_aoe_5seg", r_d771.kind == "direct" and int(r_d771.segments) == 5 and int(ovr.default["771"].target.scope) == 2, r_d771)
	_check("p3.default_3570_mechanic_heal", r_d3570.kind == "mechanic_heal" and r_d3570.get("heal", {}).get("pct") == null and str(r_d3570.get("heal", {}).get("tier_cap_ref", "")) == "3.2", r_d3570)

	# 5. 仍留待定的高危项（含 P2-2 撤回的 8202/8203/8208、实测误打己方 2428/3967/4332、不虚构预告、不擅改全体集火）
	var pending_cases := [
		[960, "boss", 8202, "target_hp_formula"],
		[960, "boss", 8203, "target_hp_formula"],
		[961, "boss", 8208, "target_hp_formula"],
		[218, "boss", 983, "missing_telegraph"],
		[303, "boss", 1692, "missing_telegraph"],
		[850, "boss", 5746, "missing_telegraph"],
		[530, "guardian", 3801, "focus_sequence"],
		[929, "guardian", 3801, "focus_sequence"],
		[527, "guardian", 3562, "focus_sequence"],
		[531, "guardian", 3802, "focus_sequence"],
		[72, "guardian", 500, "resource_formula"],
		[2020, "boss", 10505, "sequence_targets"],
		[1, "boss", 2428, "sequence_targets"],
		[1, "boss", 3967, "sequence_targets"],
		[1, "boss", 4332, "sequence_targets"],
	]
	for pc in pending_cases:
		var r := L.shadow_mech_compare(int(pc[0]), str(pc[1]), int(pc[2]))
		_check("ovr.pending_E%d_S%d_%s" % [int(pc[0]), int(pc[2]), str(pc[3])],
			r.kind == "pending" and str(r.get("reason", "")) == str(pc[3]), r)

	# 6. D299 吸血：表内全部带 lifesteal_cap 的覆盖行均统一 basis=caster_max_hp, window=turn, pct=null（按 D337 不估数）
	var ls_cnt := 0
	var ls_ok := true
	for sid in ovr.get("default", {}):
		var se: Dictionary = ovr.default[sid].get("side_effects", {})
		if se.has("lifesteal_cap"):
			ls_cnt += 1
			var cap: Dictionary = se.lifesteal_cap
			if str(cap.get("basis", "")) != "caster_max_hp" or str(cap.get("window", "")) != "turn" or cap.get("pct") != null:
				ls_ok = false
	_check("d299.all_93_lifesteal_rows_unified", ls_cnt == 93 and ls_ok, [ls_cnt, ls_ok])
	_check("d299.turn_cap_pure_func", L.lifesteal_turn_cap(10000.0, null) == -1.0 and _near(L.lifesteal_turn_cap(10000.0, 5), 500.0, 1e-6), [L.lifesteal_turn_cap(10000.0, null), L.lifesteal_turn_cap(10000.0, 5)])


# ---------------- 二、29 层 8111 × 最后通牒 7 段 ＋ 成长招 ＋ 1460 上身折算 ----------------
func _verify_floor29_8111() -> void:
	var fx := {}
	for f in range(1, 37):
		fx[str(f)] = {"jianxian": _fixture()}
	var st := _state(true)
	st.set_variable(842, 0)
	L.BASE_OVERRIDE = fx

	# 1. 新口径提案（enemy_line.json 默认 per="cast_target"，标 status="待Kyo拍板"）：
	#    29 层太白金星 3798 七段集火附伤不再超 40% 集火线，同时必须显式报出「新机制提案／待Kyo拍板」（P2-4）
	var on29 := _battle(st, 465, true)
	var rep29: Dictionary = on29[1]
	var g29: Dictionary = rep29.enemies[0]
	var fm29 := int(g29.get("focus", {}).get("3798", 0))
	_check("f29.cast_target_no_addon_over40", not _pend_has(rep29, "同招附伤一项已 ≥40%"), rep29.get("pending"))
	_check("f29.cast_target_focus_m_normal", fm29 > 1 and fm29 < 5000, [fm29, g29.get("x"), g29.get("focus")])
	_check("f29.cast_target_no_6101_burst_over", not _pend_has(rep29, "6101"), rep29.get("pending"))
	_check("f29.p24_cast_target_marked_pending_kyo", _pend_has(rep29, "新机制提案") and _pend_has(rep29, "待Kyo拍板"), rep29.get("pending"))
	var mc8111_ok := false
	for mc in g29.get("mech_compare", []):
		if int(mc.get("skill", 0)) == 8111 and str(mc.get("status", "")).find("待Kyo拍板") >= 0:
			mc8111_ok = true
	_check("f29.p24_mech_compare_8111_pending_kyo", mc8111_ok, g29.get("mech_compare"))

	# 2. 对照旧口径（临时切回 per="segment"）：立即复现 T607 判定的 7 段附伤超 40% 线（m=1 标超额）
	var ad1460: Dictionary = L.table().mechanics.addon_states["1460"]
	ad1460["per"] = "segment"
	var old29 := _battle(st, 465, true)
	ad1460["per"] = "cast_target"
	var rep_old: Dictionary = old29[1]
	var fm_old := int(rep_old.enemies[0].get("focus", {}).get("3798", 0))
	_check("f29.old_segment_reproduces_over40", fm_old == 1 and _pend_has(rep_old, "同招附伤一项已 ≥40%"), [fm_old, rep_old.get("pending")])

	# 3. P2-1 成长招分项记账＋1460 免伤按真实上身回合折算：
	#    6104 只加 mhp 不乘出伤！29 层 8 回合 6104 期望 0.5 次：mhp 层 +6% ＋ 回血 +5% = +11% 进耐久账；
	#    842=0 首回合上身（有效免伤 50% → 200% × 1.11 = 222.0）；
	#    842=1 第 3 回合上身（有效免伤 37.5% → 160% × 1.11 = 177.6）。
	_check("f29.p21_dur_842off_with_6104_mhp_and_heal_222", _near(float(g29.get("dur", 0.0)), 222.0, 0.2), g29.get("dur"))
	st.set_variable(842, 1)
	var on29_842 := _battle(st, 465, true)
	st.set_variable(842, 0)
	var g29_842: Dictionary = on29_842[1].enemies[0]
	_check("f29.p21_dur_842on_weighted_dr_177_6", _near(float(g29_842.get("dur", 0.0)), 177.6, 0.2), g29_842.get("dur"))

	# 3b. 直接校验 build_traj：6104 绝不给 uses 挂 mult（出伤不乘），且 pool_add 同时含 mhp 层数(6.0)与回血(5.0)
	var lg22 := XBattleLogic.new()
	lg22.level_roll = 0.0
	lg22.setup(458, st)
	var tb22 := L.build_traj(lg22, lg22.enemies[0], 0, "guardian", 22, "jianxian", _fixture(), 8, 8000)
	var no_mult_on_6104 := true
	for urow in tb22.traj.uses:
		if (urow as Dictionary).has("mult"):
			no_mult_on_6104 = false
	_check("p21.6104_does_not_multiply_offense", no_mult_on_6104 and (tb22.lin.pool_add as Array).size() >= 2, [no_mult_on_6104, tb22.lin.pool_add])

	# 3c. 30 层（T466 玉皇大帝含 6106）与 31 层（T467 女娲含 6056）：含攻魔的成长招必须挂 mult 且后期 >100%，同时 mhp 层数进耐久账
	var lg31 := XBattleLogic.new()
	lg31.level_roll = 0.0
	lg31.setup(467, st)
	var tb31 := L.build_traj(lg31, lg31.enemies[0], 0, "guardian", 31, "jianxian", _fixture(), 8, 8000)
	var has_off_mult_31 := false
	for urow in tb31.traj.uses:
		var m_arr: Array = (urow as Dictionary).get("mult", [])
		if m_arr.size() == 8 and float(m_arr[7]) > 100.0:
			has_off_mult_31 = true
	_check("p21.6056_multiplies_offense_and_adds_mhp_dur", has_off_mult_31 and (tb31.lin.pool_add as Array).size() >= 2, [has_off_mult_31, tb31.lin.pool_add])

	# 4. 22 层三眼娃（853=1 触发回满 +80%）：dur = 200 × (1 + (80 + 6 + 5)/100) = 382.0（含 6104 最大生命层数 +6% 与回血 +5%）
	st.set_variable(853, 1)
	var on22_853 := _battle(st, 458, true)
	st.set_variable(853, 0)
	var g22_853: Dictionary = on22_853[1].enemies[0]
	_check("f22.p21_853on_dur_with_6104_mhp_382", _near(float(g22_853.get("dur", 0.0)), 382.0, 0.2) and int(g22_853.new.mhp) == 2094, [g22_853.get("dur"), g22_853.get("new")])

	# 5. D299 吸血：默认 pct=null 不计入耐久；临时给 pct=5 立即进入耐久账
	var md29 := L.report_markdown([rep29])
	_check("f29.markdown_has_mech_compare", md29.find("机制覆写新旧对照（E4 影子）") >= 0 and md29.find("cast_target") >= 0 and md29.find("待Kyo拍板") >= 0 and md29.find("D299") >= 0, md29.right(600))
	var ls_cfg: Dictionary = L.table().mechanics.lifesteal
	ls_cfg["pct"] = 5
	var on29_ls := _battle(st, 465, true)
	ls_cfg["pct"] = null
	var dur_ls := float(on29_ls[1].enemies[0].get("dur", 0.0))
	_check("d299.pct_when_set_enters_durability", dur_ls > float(g29.get("dur", 0.0)) + 10.0, [g29.get("dur"), dur_ls])

	L.BASE_OVERRIDE = {}


# ---------------- 三、§4.4 mechanic_hp 生命% 机制入账与单目标封顶 ----------------
func _verify_mech_hp() -> void:
	# 纯函数验证：随机 4 人可重复点名，单目标封顶 20% → p_hit_once = 1 - (3/4)^4 = 175/256 ≈ 0.68359375 → 13.671875%
	var p8202 := L.mech_hp_target_pct(20, 20, 6, 4)
	_check("mech_hp.random4_capped_by_p_once", _near(p8202, (1.0 - pow(0.75, 4.0)) * 0.20, 1e-6), p8202)
	# 全体 20% → 精确 0.20；单体 30%（4人均值）→ 0.075
	_check("mech_hp.all_and_single", _near(L.mech_hp_target_pct(20, 20, 2, 4), 0.20, 1e-6) and _near(L.mech_hp_target_pct(30, 30, 1, 4), 0.075, 1e-6))

	# 真实敌群影子跑 T157（戈摩尔之子 E160，857 30%）、T847（外界之影 E981，5557 15%）、
	# T830（神·金之巨人 E960，8202/8203 撤回待定）、T831（怨之脑 E961，8208 待定）、
	# T2022（天虎令 E2020，10503/10504 标设计改动）及 T28（幽灵公主 E28，135 mechanic_heal）
	var fx := {}
	for f in range(1, 37):
		fx[str(f)] = {"jianxian": _fixture()}
	var st := _state(true)
	st.set_variable(20, 23)
	L.BASE_OVERRIDE = fx
	L.PILOT_ONLY = false
	var r157: Dictionary = _battle(st, 157, true)[1]
	var e160: Dictionary = r157.enemies[0]
	_check("mech_hp.troop157_857_in_mech", float(e160.get("mech", 0.0)) > 0.0 and _pend_has(r157, "招 857") and _pend_has(r157, "扣50%当前MP与TP"), [e160.get("mech"), r157.get("pending")])
	var r847: Dictionary = _battle(st, 847, true)[1]
	_check("mech_hp.p22_troop847_5557_capped_15pct", _pend_has(r847, "招 5557") and _pend_has(r847, "封顶 15%"), r847.get("pending"))
	var r830: Dictionary = _battle(st, 830, true)[1]
	var e960: Dictionary = r830.enemies[0]
	_check("mech_hp.p22_troop830_8202_8203_pending", _near(float(e960.get("mech", 0.0)), 0.0, 1e-6) and _pend_has(r830, "招 8202") and _pend_has(r830, "target_hp_formula"), [e960.get("mech"), r830.get("pending")])
	var r831: Dictionary = _battle(st, 831, true)[1]
	var e961: Dictionary = r831.enemies[0]
	_check("mech_hp.p22_troop831_8208_pending_no_buff", _near(float(e961.get("mech", 0.0)), 0.0, 1e-6) and e961.get("new") is Dictionary and _pend_has(r831, "招 8208") and _pend_has(r831, "target_hp_formula"), [e961.get("mech"), e961.get("new"), r831.get("pending")])
	var r2022: Dictionary = _battle(st, 2022, true)[1]
	_check("mech_hp.p22_troop2022_10503_10504_design_change", _pend_has(r2022, "招 10503") and _pend_has(r2022, "设计改动"), r2022.get("pending"))
	var r28: Dictionary = _battle(st, 28, true)[1]
	_check("p3.troop28_135_mechanic_heal_in_shadow", _pend_has(r28, "招 135") and _pend_has(r28, "3.2 档位回血上限参考"), r28.get("pending"))
	L.PILOT_ONLY = true
	L.BASE_OVERRIDE = {}


# ---------------- 四、开关关零变化 ＆ 西游档零改动 ----------------
func _verify_isolation() -> void:
	var fx := {}
	for f in range(1, 37):
		fx[str(f)] = {"jianxian": _fixture()}
	var st := _state(true)
	st.set_variable(20, 23)
	L.PILOT_ONLY = false
	for troop in [458, 465, 157, 830, 831]:
		var off1 := _battle(st, troop, false)
		L.BASE_OVERRIDE = fx
		var on1 := _battle(st, troop, true)
		L.BASE_OVERRIDE = {}
		var off2 := _battle(st, troop, false)
		_check("iso.tianqi_T%d_off_eq_on_eq_off" % troop, (off1[1] as Dictionary).is_empty() and off1[0] == on1[0] and off1[0] == off2[0], [off1[0], on1[0]])
	L.PILOT_ONLY = true

	var was_rift := XRiftAlien.ENABLED
	XRiftAlien.ENABLED = false
	var xs := _state(false)
	L.BASE_OVERRIDE = fx
	L.PILOT_ONLY = false
	for troop in [4, 458, 465, 157]:
		var xo := _battle(xs, troop, false)
		var xn := _battle(xs, troop, true)
		_check("iso.xiyou_T%d_zero_change" % troop, (xn[1] as Dictionary).is_empty() and xo[0] == xn[0], [xo[0], xn[0], xn[1]])
	L.PILOT_ONLY = true
	L.BASE_OVERRIDE = {}
	XRiftAlien.ENABLED = was_rift


func _run() -> void:
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	var was := [L.ENABLED, L.PILOT_ONLY]
	_verify_overrides()
	_verify_floor29_8111()
	_verify_mech_hp()
	_verify_isolation()
	L.ENABLED = was[0]
	L.PILOT_ONLY = was[1]
	XEnemy.force_roll = -1.0
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
