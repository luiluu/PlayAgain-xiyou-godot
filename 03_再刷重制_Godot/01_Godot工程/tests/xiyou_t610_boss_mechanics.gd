extends Node
## 【小A·T610（E4＋R1＋D436～D439 拍板）】敌人统一线 E4 首领机制改写（启封，影子模式）。
## 验收覆盖：
## 1. D436：31F 超级首领（8203/8208）与恶魔城主（983）保留到点秒人＋前一回合影子警告配置（983 第 9 回合、8203 第 19 回合；8208 照原版开场提示；界面提示另记待办），秃头男（E303/S1692）彩蛋排除统一线。
## 2. D437（R2 P2-5）：8111/1460 撤掉 cast_target 恢复原按段触发；守层者多段大招 6101/771/2353/2654 保持 major 250 并标「待复量定」（具体数等 T687 复量和定 K 后量出来，影子显式报待复量定）。
## 3. D438：轮回绝境全系（3801/4082/4100/4118/4357 及守层者 530/532/535/929）照旧打全队，按全体大招 4 段（major 250%、scope=2）。
## 4. D439：灵狼祭祀等 6 招抽蓝（500/550/853/977/4012/4152）改扣目标最大 MP 20%（mechanic_resource），净化之雷（857/4013）改扣目标最大 MP/TP 各 20%。
## 5. P2-1 成长招分项记账（6104 不乘出伤，三招 mhp 层＋回血进耐久）＋P2-2 实扣对齐＋D299 吸血 93 招＋P3 已定项。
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

	# 4b. P3 已定掉项 ＋ D437 守层者多段保持 major 250 标「待复量定」＋ D438 轮回绝境全体大招 ＋ D436 到点秒杀/彩蛋 ＋ D439 扣最大蓝TP 20%
	var r_d372 := L.shadow_mech_compare(1, "boss", 372)
	var r_d454 := L.shadow_mech_compare(1, "boss", 454)
	var r_d2662 := L.shadow_mech_compare(1, "boss", 2662)
	var r_d771_g := L.shadow_mech_compare(121, "guardian", 771)
	var r_d6101_g := L.shadow_mech_compare(533, "guardian", 6101)
	var r_d2353_g := L.shadow_mech_compare(128, "guardian", 2353)
	var r_d2654_g := L.shadow_mech_compare(535, "guardian", 2654)
	var r_d3570 := L.shadow_mech_compare(529, "guardian", 3570)
	_check("p3.default_372_5seg_direct", r_d372.kind == "direct" and int(r_d372.segments) == 5 and str(r_d372.role) == "minor", r_d372)
	_check("p3.default_454_1seg_direct", r_d454.kind == "direct" and int(r_d454.segments) == 1, r_d454)
	_check("p3.default_2662_aoe_1seg", r_d2662.kind == "direct" and int(r_d2662.segments) == 1 and int(ovr.default["2662"].target.scope) == 2, r_d2662)
	_check("d437.guardian_771_250_pending_recount", r_d771_g.kind == "direct" and str(r_d771_g.role) == "major" and int(r_d771_g.power_pct) == 250 and int(r_d771_g.segments) == 5 and str(r_d771_g.get("decision_ref", "")) == "D437" and str(r_d771_g.get("tuning_status", "")) == "待复量定", r_d771_g)
	_check("d437.guardian_6101_250_pending_recount", r_d6101_g.kind == "direct" and str(r_d6101_g.role) == "major" and int(r_d6101_g.power_pct) == 250 and int(r_d6101_g.segments) == 3 and str(r_d6101_g.get("decision_ref", "")) == "D437" and str(r_d6101_g.get("tuning_status", "")) == "待复量定", r_d6101_g)
	_check("d437.guardian_2353_250_pending_recount", r_d2353_g.kind == "direct" and str(r_d2353_g.role) == "major" and int(r_d2353_g.power_pct) == 250 and int(r_d2353_g.segments) == 3 and str(r_d2353_g.get("decision_ref", "")) == "D437" and str(r_d2353_g.get("tuning_status", "")) == "待复量定", r_d2353_g)
	_check("d437.guardian_2654_250_pending_recount", r_d2654_g.kind == "direct" and str(r_d2654_g.role) == "major" and int(r_d2654_g.power_pct) == 250 and int(r_d2654_g.segments) == 5 and str(r_d2654_g.get("decision_ref", "")) == "D437" and str(r_d2654_g.get("tuning_status", "")) == "待复量定", r_d2654_g)
	_check("p3.default_3570_mechanic_heal", r_d3570.kind == "mechanic_heal" and r_d3570.get("heal", {}).get("pct") == null and str(r_d3570.get("heal", {}).get("tier_cap_ref", "")) == "3.2", r_d3570)

	# D436（T821 同步）：983/8203 配置回合＝敌群页首次触发回合且 span=0 一场一次（无 repeat_every），mode=live_warning，8208 保留开场提示，1692 彩蛋排除
	var r983 := L.shadow_mech_compare(218, "boss", 983)
	var r1692 := L.shadow_mech_compare(303, "boss", 1692)
	var r8203 := L.shadow_mech_compare(960, "boss", 8203)
	var r8208 := L.shadow_mech_compare(961, "boss", 8208)
	var p203: Dictionary = XDB.rec("Troops", 203).get("pages", [{}])[0]
	var c203: Dictionary = p203.get("conditions", {})
	var first_203 := int(c203.get("turnA", 0)) if int(c203.get("turnB", 0)) == 0 else (int(c203.get("turnA", 0)) if int(c203.get("turnA", 0)) >= 1 else int(c203.get("turnB", 0)))
	var p830: Dictionary = XDB.rec("Troops", 830).get("pages", [{}, {}, {}, {}])[3]
	var c830: Dictionary = p830.get("conditions", {})
	var first_830 := int(c830.get("turnA", 0)) if int(c830.get("turnB", 0)) == 0 else (int(c830.get("turnA", 0)) if int(c830.get("turnA", 0)) >= 1 else int(c830.get("turnB", 0)))
	var ew983: Dictionary = r983.get("enrage_warning", {})
	var ew8203: Dictionary = r8203.get("enrage_warning", {})
	_check("d436.983_keep_warn_turn9_once", r983.kind == "keep" and str(r983.get("decision_ref", "")) == "D436"
		and str(ew983.get("mode", "")) == "live_warning" and int(ew983.get("trigger_turn", 0)) == first_203 and first_203 == 10
		and int(ew983.get("warn_turn", 0)) == 9 and bool(ew983.get("once_per_battle", false)) and not ew983.has("repeat_every")
		and int(p203.get("span", -1)) == 0, [ew983, p203.get("span"), first_203])
	_check("d436.1692_keep_easter_egg", r1692.kind == "keep" and str(r1692.get("decision_ref", "")) == "D436" and str(r1692.get("reason", "")) == "easter_egg_d436", r1692)
	_check("d436.8203_keep_warn_turn19_once", r8203.kind == "keep" and str(r8203.get("decision_ref", "")) == "D436"
		and str(ew8203.get("mode", "")) == "live_warning" and int(ew8203.get("trigger_turn", 0)) == first_830 and first_830 == 20
		and int(ew8203.get("warn_turn", 0)) == 19 and bool(ew8203.get("once_per_battle", false)) and not ew8203.has("repeat_every")
		and int(p830.get("span", -1)) == 0, [ew8203, p830.get("span"), first_830])
	_check("d436.8208_keep_opening_hint", r8208.kind == "keep" and str(r8208.get("decision_ref", "")) == "D436" and str(r8208.get("enrage_warning", {}).get("mode", "")) == "original_opening_hint", r8208)
	_check("d436.enrage_warnings_live_and_synced",
		str(el.mechanics.enrage_warnings["983"].get("mode", "")) == "live_warning"
		and str(el.mechanics.enrage_warnings["8203"].get("mode", "")) == "live_warning"
		and bool(el.mechanics.enrage_warnings["983"].get("once_per_battle", false))
		and bool(el.mechanics.enrage_warnings["8203"].get("once_per_battle", false))
		and not el.mechanics.enrage_warnings["983"].has("repeat_every")
		and not el.mechanics.enrage_warnings["8203"].has("repeat_every")
		and not el.mechanics.enrage_warnings["983"].has("ui_todo")
		and not el.mechanics.enrage_warnings["8203"].has("ui_todo")
		and not str(el.mechanics.enrage_warnings["983"].get("ui_status", "")).is_empty()
		and not str(el.mechanics.enrage_warnings["8203"].get("ui_status", "")).is_empty(), el.mechanics.enrage_warnings)

	# D438：轮回绝境全系（default 5 招＋守层者 530/532/535/929）照旧打全队，全体大招 4 段
	for sid_38 in [3801, 4082, 4100, 4118, 4357]:
		var rd38 := L.shadow_mech_compare(1, "boss", sid_38)
		_check("d438.default_%d_aoe_major_4seg" % sid_38, rd38.kind == "direct" and str(rd38.role) == "major" and int(rd38.power_pct) == 250 and int(rd38.segments) == 4 and int(ovr.default[str(sid_38)].target.scope) == 2 and str(rd38.get("decision_ref", "")) == "D438", rd38)
	for eid_38 in [530, 532, 535, 929]:
		var rg38 := L.shadow_mech_compare(eid_38, "guardian", 3801)
		_check("d438.guardian_E%d_3801_aoe_major_4seg" % eid_38, rg38.kind == "direct" and str(rg38.role) == "major" and int(rg38.power_pct) == 250 and int(rg38.segments) == 4 and int(ovr.by_enemy[str(eid_38)]["3801"].target.scope) == 2 and str(rg38.get("decision_ref", "")) == "D438", rg38)

	# D439：6 招抽蓝改为扣目标最大 MP 20%，净化之雷 857/4013 改为扣目标最大 MP/TP 各 20%
	for sid_mp in [500, 550, 853, 977, 4012, 4152]:
		var rmp := L.shadow_mech_compare(72, "guardian", sid_mp)
		_check("d439.mp_drain_%d_max20pct" % sid_mp, rmp.kind == "mechanic_resource" and int(rmp.get("resource", {}).get("mp_max_pct", 0)) == 20 and str(rmp.get("decision_ref", "")) == "D439", rmp)
	for sid_pur in [857, 4013]:
		var rpur := L.shadow_mech_compare(160, "boss", sid_pur)
		var rdr: Dictionary = rpur.get("resource_drain", {})
		_check("d439.purify_%d_mp_tp_max20pct" % sid_pur, int(rdr.get("mp_max_pct", 0)) == 20 and int(rdr.get("tp_max_pct", 0)) == 20 and str(rdr.get("decision_ref", "")) == "D439", rpur)

	# 5. T994：全表 pending 已清零（review_queue 为空），原待定高危项均已按新口径定档
	_check("t994.review_queue_empty", (ovr.get("review_queue", {}) as Dictionary).is_empty(), ovr.get("review_queue"))
	_check("t994.schema_doc_and_action_overrides", ovr.get("schema_doc") is Dictionary and (ovr.get("action_overrides", {}) as Dictionary).size() >= 8, [ovr.has("schema_doc"), ovr.get("action_overrides", {}).size()])
	var resolved_cases := [
		[960, "boss", 8202, "direct", "minor", 1],
		[850, "boss", 5746, "direct", "major", 3],
		[527, "guardian", 3562, "direct", "major", 1],
		[531, "guardian", 3802, "direct", "minor", 1],
		[2020, "boss", 10505, "direct", "major", 1],
		[1, "boss", 2428, "direct", "minor", 1],
		[1, "boss", 3967, "direct", "minor", 2],
		[1, "boss", 4332, "direct", "minor", 2],
		[933, "boss", 8079, "direct", "minor", 2],
		[933, "boss", 8080, "direct", "minor", 1],
		[933, "boss", 8081, "direct", "major", 1],
		[935, "boss", 8084, "direct", "minor", 1],
		[974, "abyss", 2121, "direct", "minor", 2],
		[2026, "boss", 10015, "direct", "major", 10],
		[2026, "boss", 10556, "direct", "major", 1],
		[2026, "boss", 10016, "direct", "minor", 4],
	]
	for rc in resolved_cases:
		var r := L.shadow_mech_compare(int(rc[0]), str(rc[1]), int(rc[2]))
		_check("t994.resolved_E%d_S%d" % [int(rc[0]), int(rc[2])],
			r.kind == str(rc[3]) and str(r.get("role", "")) == str(rc[4]) and int(r.get("segments", 0)) == int(rc[5]), r)
	_check("t994.lightning_8079_8080_8084_hp_once",
		int(ovr.default["8079"].get("hp", {}).get("rate_pct", 0)) == 10 and bool(ovr.default["8079"].get("hp", {}).get("once_per_cast", false))
		and int(ovr.default["8080"].get("hp", {}).get("rate_pct", 0)) == 10 and bool(ovr.default["8080"].get("hp", {}).get("once_per_cast", false))
		and int(ovr.default["8084"].get("hp", {}).get("rate_pct", 0)) == 10 and bool(ovr.default["8084"].get("hp", {}).get("once_per_cast", false)),
		[ovr.default["8079"].get("hp"), ovr.default["8080"].get("hp"), ovr.default["8084"].get("hp")])
	_check("t994.8081_8084_strip_and_2121_ignore_change_to",
		bool(ovr.default["8081"].side_effects.get("strip_seq_fixed_hp", false))
		and bool(ovr.default["8084"].side_effects.get("strip_seq_fixed_hp", false))
		and bool(ovr.default["2121"].side_effects.get("ignore_change_to", false)),
		[ovr.default["8081"].side_effects, ovr.default["8084"].side_effects, ovr.default["2121"].side_effects])
	var c4332 := L.shadow_mech_compare(814, "boss", 4332)
	_check("t994.4332_no_repeat_tail_once",
		c4332.kind == "direct" and int(c4332.segments) == 2 and bool(c4332.get("random_can_repeat", true)) == false
		and int(c4332.get("mixed_tail_scope", 0)) == 2 and bool(c4332.get("mixed_tail_once_per_cast", false)) == true, c4332)
	var c359 := L.shadow_mech_compare(359, "minion", 1902)
	_check("t994.359_1902_tp_free_override",
		c359.level == 1 and int(c359.get("cost_override", {}).get("tp", -1)) == 0
		and not ovr.default["1902"].has("cost_override"), [c359, ovr.default["1902"]])
	var c915 := L.shadow_mech_compare(1, "boss", 915)
	_check("t994.pending_fields_replaces_needs_base_line",
		not ovr.default["915"].has("needs_base_line")
		and c915.get("pending_fields", []) == ["side_effects.lifesteal_cap.pct"]
		and not ovr.default["1"].has("pending_fields"), [c915.get("pending_fields"), ovr.default["915"].keys()])
	var c754 := L.shadow_mech_compare(115, "minion", 754)
	_check("t994.754_cond_per_segment_basis",
		str(c754.get("conditional_extra_segments", {}).get("per_segment_basis", "")) == "max_total_count"
		and int(c754.get("conditional_extra_segments", {}).get("max_total_count", 0)) == 3, c754.get("conditional_extra_segments"))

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

	# 1. T996 新口径：1460 已拆并折进怪物属性，enemy_line.json 已清空 addon_states.1460 与 dr_states.1460；
	#    守层者多段招（如 6101／3798）的 D437 待复量定标记仍在，且不再因 1460 产生伪附伤或 50% 免伤
	var mech_tab: Dictionary = L.table().get("mechanics", {})
	_check("f29.t996_1460_cleared_from_enemy_line",
		not (mech_tab.get("addon_states", {}) as Dictionary).has("1460")
		and not (mech_tab.get("dr_states", {}) as Dictionary).has("1460"),
		[mech_tab.get("addon_states"), mech_tab.get("dr_states")])
	var on29 := _battle(st, 465, true)
	var rep29: Dictionary = on29[1]
	var g29: Dictionary = rep29.enemies[0]
	var fm29 := int(g29.get("focus", {}).get("3798", 0))
	_check("f29.d437_no_pending_kyo_proposal", not _pend_has(rep29, "待Kyo拍板") and not _pend_has(rep29, "cast_target"), rep29.get("pending"))
	_check("f29.t996_no_1460_addon_on_3798", fm29 > 0 and not _pend_has(rep29, "同招附伤一项已 ≥40%"), [fm29, rep29.get("pending")])
	_check("f29.d437_shadow_reports_pending_recount", _pend_has(rep29, "招 6101（D437）倍率待复量定") and _pend_has(rep29, "招 3798（D437）倍率待复量定"), rep29.get("pending"))
	var mc8111_found := false
	for mc in g29.get("mech_compare", []):
		if int(mc.get("skill", 0)) == 8111:
			mc8111_found = true
	_check("f29.t996_no_1460_mech_compare_8111", not mc8111_found, g29.get("mech_compare"))

	# 3. P2-1 成长招分项记账（T996 新口径：清 1460 后无 50% 免伤，不按 842 折算免伤）：
	#    6104 只加 mhp 不乘出伤！29 层 8 回合 6104 期望 0.5 次：mhp 层 +6% ＋ 回血 +5% = +11% 进耐久账；
	#    842=0 与 842=1 均无 1460 免伤 → 100% × 1.11 = 111.0。
	_check("f29.p21_dur_842off_with_6104_mhp_and_heal_111", _near(float(g29.get("dur", 0.0)), 111.0, 0.2), g29.get("dur"))
	st.set_variable(842, 1)
	var on29_842 := _battle(st, 465, true)
	st.set_variable(842, 0)
	var g29_842: Dictionary = on29_842[1].enemies[0]
	_check("f29.p21_dur_842on_no_1460_dr_111", _near(float(g29_842.get("dur", 0.0)), 111.0, 0.2), g29_842.get("dur"))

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

	# 4. 22 层三眼娃（853=1 触发回满 +80%；T996 新口径清 1460 免伤后）：dur = 100 × (1 + (80 + 6 + 5)/100) = 191.0，mhp = round(8000 / 1.91) = 4188
	st.set_variable(853, 1)
	var on22_853 := _battle(st, 458, true)
	st.set_variable(853, 0)
	var g22_853: Dictionary = on22_853[1].enemies[0]
	_check("f22.p21_853on_dur_with_6104_mhp_191", _near(float(g22_853.get("dur", 0.0)), 191.0, 0.2) and int(g22_853.new.mhp) == 4188, [g22_853.get("dur"), g22_853.get("new")])

	# 5. D299 吸血：默认 pct=null 不计入耐久；临时给 pct=5 立即进入耐久账
	var md29 := L.report_markdown([rep29])
	_check("f29.markdown_has_mech_compare", md29.find("机制覆写新旧对照（E4 影子）") >= 0 and md29.find("D437") >= 0 and md29.find("D299") >= 0, md29.right(600))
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

	# 真实敌群影子跑：
	# T157（14F 戈摩尔之子 857：30% 当前血＋D439 扣最大 MP/TP 20%）、T69（10F 灵狼祭祀 500：D439 扣最大 MP 20%）、
	# T847（24F 外界之影 5557：15%）、T830（31F 神·金之巨人 8202 待定）、T831（31F 怨之脑 8208：D436 照原版保留）、
	# T270（4F 秃头男 E303：D436 彩蛋排除）、T462（26F 银角 3801：D438 改全体大招不再待判）、
	# T2022（22F 天虎令 10503/10504 标设计改动）及 T28（5F 幽灵公主 135 mechanic_heal）
	var fx := {}
	for f in range(1, 37):
		fx[str(f)] = {"jianxian": _fixture()}
	var st := _state(true)
	st.set_variable(20, 23)
	L.BASE_OVERRIDE = fx
	L.PILOT_ONLY = false
	var r157: Dictionary = _battle(st, 157, true)[1]
	var e160: Dictionary = r157.enemies[0]
	_check("mech_hp.troop157_857_d439_in_mech", float(e160.get("mech", 0.0)) > 0.0 and _pend_has(r157, "招 857") and _pend_has(r157, "D439") and not _pend_has(r157, "扣50%当前MP与TP"), [e160.get("mech"), r157.get("pending")])
	var r69: Dictionary = _battle(st, 69, true)[1]
	_check("d439.troop69_500_mp_drain_20pct", _pend_has(r69, "招 500") and _pend_has(r69, "D439") and not _pend_has(r69, "resource_formula"), r69.get("pending"))
	var r847: Dictionary = _battle(st, 847, true)[1]
	_check("mech_hp.p22_troop847_5557_capped_15pct", _pend_has(r847, "招 5557") and _pend_has(r847, "封顶 15%"), r847.get("pending"))
	var r830: Dictionary = _battle(st, 830, true)[1]
	var e960: Dictionary = r830.enemies[0]
	_check("mech_hp.t994_troop830_8202_direct_design_change", _near(float(e960.get("mech", 0.0)), 0.0, 1e-6) and _pend_has(r830, "招 8202") and _pend_has(r830, "设计改动") and not _pend_has(r830, "target_hp_formula"), [e960.get("mech"), r830.get("pending")])
	var r831: Dictionary = _battle(st, 831, true)[1]
	var e961: Dictionary = r831.enemies[0]
	_check("d436.troop831_8208_keep_original_hint", _near(float(e961.get("mech", 0.0)), 0.0, 1e-6) and e961.get("new") is Dictionary and _pend_has(r831, "招 8208") and _pend_has(r831, "D436") and not _pend_has(r831, "target_hp_formula"), [e961.get("mech"), r831.get("pending")])
	var r270: Dictionary = _battle(st, 270, true)[1]
	var e303: Dictionary = r270.enemies[0]
	_check("d436.troop270_bald_easter_egg_excluded", str(e303.get("tier", "")) == "horseman" and e303.get("new") == null and _pend_has(r270, "彩蛋首领排除统一线") and _pend_has(r270, "D436"), [e303.get("tier"), e303.get("new"), r270.get("pending")])
	var r462: Dictionary = _battle(st, 462, true)[1]
	_check("d438.troop462_3801_resolved_no_focus_pending", not _pend_has(r462, "招 3801 覆盖表待判"), r462.get("pending"))
	var r2022: Dictionary = _battle(st, 2022, true)[1]
	_check("mech_hp.p22_troop2022_10503_10504_design_change", _pend_has(r2022, "招 10503") and _pend_has(r2022, "设计改动"), r2022.get("pending"))
	var r28: Dictionary = _battle(st, 28, true)[1]
	_check("p3.troop28_135_mechanic_heal_in_shadow", _pend_has(r28, "招 135") and _pend_has(r28, "3.2 档位回血上限参考"), r28.get("pending"))
	L.PILOT_ONLY = true
	L.BASE_OVERRIDE = {}


# ---------------- 四、开关关零变化 ＆ 西游档零改动 ----------------
func _cast_snapshot(tianqi: bool, troop: int, skill_id: int, enabled: bool, clear_ovr: bool) -> String:
	var was_jinran := XTianqiJinran.ENABLED
	XTianqiJinran.ENABLED = false
	seed(994)
	var st := _state(tianqi)
	st.set_variable(20, 28)
	st.orb_seed = 994
	st.random_master = "0000000000000994"
	st.battle_serial = 0
	if tianqi and st.flags.get("tianqi") is Dictionary:
		st.flags.tianqi.erase("elements")
	var was_seg := XTianqiSegAlien.ENABLED
	var was_rift := XRiftAlien.ENABLED
	XTianqiSegAlien.ENABLED = false
	XRiftAlien.ENABLED = false
	L.ENABLED = enabled
	L.PILOT_ONLY = false
	L.last_report = {}
	if clear_ovr:
		L._ovr = {}
	else:
		L.reload()
	seed(994)
	var lg := XBattleLogic.new()
	lg.level_roll = 0.0
	lg.setup(troop, st, XBattleRandom.create("0000000000000994"))
	lg.start_turn()
	lg.take_turn_start_logs()
	for a in lg.actors:
		a.add_param(0, 500000.0)
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = 50.0
	var sk := XDB.rec("Skills", skill_id)
	var caster: XEnemy = lg.enemies[0]
	caster.mp = caster.mmp
	caster.tp = 100.0
	var logs := lg.act(caster, sk, lg.actors[0])
	var hits := []
	for x in logs:
		if x is Dictionary and str(x.get("type", "")) == "hit":
			var t = x.get("target")
			hits.append([t is XActor, int(t.actor_id) if t is XActor else int(t.enemy_id), snappedf(float(x.get("hp", 0.0)), 0.01), snappedf(float(x.get("mp", 0.0)), 0.01), snappedf(float(x.get("tp", 0.0)), 0.01)])
	var actors_st := []
	for a in lg.actors:
		actors_st.append([a.actor_id, snappedf(a.hp, 0.01), snappedf(a.mp, 0.01), snappedf(a.tp, 0.01), a.state_ids.duplicate()])
	var enemies_st := []
	for e in lg.enemies:
		enemies_st.append([e.enemy_id, snappedf(e.hp, 0.01), snappedf(e.mp, 0.01), snappedf(e.tp, 0.01), e.state_ids.duplicate()])
	lg.end_battle(0)
	L.ENABLED = false
	L.PILOT_ONLY = true
	L.reload()
	XTianqiSegAlien.ENABLED = was_seg
	XRiftAlien.ENABLED = was_rift
	XTianqiJinran.ENABLED = was_jinran
	return JSON.stringify({"hits": hits, "actors": actors_st, "enemies": enemies_st})


func _verify_isolation(default_enabled: bool) -> void:
	_check("iso.t994_default_disabled", not default_enabled, default_enabled)
	var fx := {}
	for f in range(1, 37):
		fx[str(f)] = {"jianxian": _fixture()}
	var st := _state(true)
	st.set_variable(20, 23)
	L.PILOT_ONLY = false
	for troop in [458, 465, 157, 69, 270, 462, 830, 831]:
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

	# 合批 1230a 交叉断言 ③：改招表默认不生效，启封与西游同种子实打 T994 改招表代表技能逐字节零差
	for c in [[823, 8079], [825, 8084], [695, 4332], [447, 263], [830, 8202]]:
		var tq_def := _cast_snapshot(true, int(c[0]), int(c[1]), false, false)
		var tq_no_ovr := _cast_snapshot(true, int(c[0]), int(c[1]), false, true)
		var tq_shadow := _cast_snapshot(true, int(c[0]), int(c[1]), true, false)
		_check("iso.t994_tianqi_cast_T%d_S%d_zero_diff" % [int(c[0]), int(c[1])],
			tq_def == tq_no_ovr and tq_def == tq_shadow, [tq_def.left(180), tq_no_ovr.left(180), tq_shadow.left(180)])
		var xy_def := _cast_snapshot(false, int(c[0]), int(c[1]), false, false)
		var xy_no_ovr := _cast_snapshot(false, int(c[0]), int(c[1]), false, true)
		var xy_shadow := _cast_snapshot(false, int(c[0]), int(c[1]), true, false)
		_check("iso.t994_xiyou_cast_T%d_S%d_zero_diff" % [int(c[0]), int(c[1])],
			xy_def == xy_no_ovr and xy_def == xy_shadow, [xy_def.left(180), xy_no_ovr.left(180), xy_shadow.left(180)])


func _run() -> void:
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	var was := [L.ENABLED, L.PILOT_ONLY]
	_verify_overrides()
	_verify_floor29_8111()
	_verify_mech_hp()
	_verify_isolation(bool(was[0]))
	L.ENABLED = was[0]
	L.PILOT_ONLY = was[1]
	XEnemy.force_roll = -1.0
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
