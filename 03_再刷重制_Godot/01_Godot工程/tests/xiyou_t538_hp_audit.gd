extends Node
## 【cc·T538】怪物基建：逐状态、逐只四栏记账（XTianqiHpAudit）＋初始锚／三档试测／50% 线工具（t538_anchor_tools）＋固定减伤跳过回归。
## 一、工具：v0.16 纸算的四个例子＋三家复核带进本卡的反例（小A P2-23、小o P2-17／P2-23、cc P3-30），数字照复核稿。
## 二、再生净写回：配套第四节五个用例（甲～戊，纯函数）。
## 三、实战记账：29 层守层者挂灼伤 I～V（没账本的 D273 断言）、火海 243（有账本的 D273 断言）、护盾被击穿、行动一栏、每回合对总账。
## 四、零改动：end_turn_audit 关着时 hp_audit 恒为 null；开着和关着同一场打出来的血逐值相等（记账只读）；西游档同样。
## 五、T530 固定减伤跳过：守层者 RESIST_TABLE 那份 harmRe 照旧写进被动缓存（不删数据），开关开着不进伤害、关上回来。

const AT := preload("res://tests/virtual_player/t538_anchor_tools.gd")
const A := preload("res://modes/xiyou/core/tianqi_hp_audit.gd")
var results: Array = []
const BURN5 := [17, 18, 19, 20, 21]


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


static func _near(a, b, tol := 0.01) -> bool:
	return a != null and b != null and absf(float(a) - float(b)) <= tol


# ---------------- 一、工具 ----------------
func _tools() -> void:
	var T := 8
	var H0 := 4000.0
	# 1. 小o v0.16 例一：每回合固定 200、已标 3%、待测 max(0, 5%×H − 100)
	var pend1 := func(h: float) -> float: return maxf(0.0, 0.05 * h - 100.0) * T
	var g0 := AT.gate(0.03 * T, [AT.pend("扣", pend1.call(H0))], H0)
	_check("tools.o1.unsplit_wait", g0.verdict == AT.WAIT50, g0)
	var a_const: Dictionary = AT.anchor(T * 200.0 + pend1.call(H0), 0.03 * T)
	var a_prop: Dictionary = AT.anchor(T * 200.0, 0.03 * T + pend1.call(H0) / H0)
	_check("tools.o1.sensitivity", _near(a_const.anchor, 3157.89) and _near(a_prop.anchor, 2857.14), [a_const, a_prop])
	var lv := AT.trial_levels(H0, [a_const.anchor, a_prop.anchor])
	_check("tools.o1.levels", lv.size() == 2 and _near(lv[0], 3157.89) and _near(lv[1], 2857.14), lv)
	var sp := AT.split([{"h": H0, "a": pend1.call(H0), "branch": "b"}, {"h": lv[0], "a": pend1.call(lv[0]), "branch": "b"}, {"h": lv[1], "a": pend1.call(lv[1]), "branch": "b"}])
	_check("tools.o1.split", sp.ok and _near(sp.alpha, -800.0, 1e-4) and _near(sp.beta, 0.4, 1e-9), sp)
	var g1 := AT.gate(0.03 * T, [AT.pend("扣", pend1.call(H0), sp.beta)], H0)
	var an: Dictionary = AT.anchor(T * 200.0 + sp.alpha, 0.03 * T + sp.beta)
	_check("tools.o1.report_64_anchor_2222", g1.verdict == AT.REPORT and _near(g1.hi, 0.64, 1e-9) and _near(an.anchor, 2222.22), [g1, an])
	_check("tools.o1.extrap_fourth_level_ok", AT.extrap_ok([H0] + lv, sp.alpha, sp.beta, an.anchor, pend1.call(an.anchor)), an)
	var pend2 := func(h: float) -> float: return maxf(0.0, 0.05 * h - 130.0) * T
	var sp2 := AT.split([{"h": H0, "a": pend2.call(H0)}, {"h": 3500.0, "a": pend2.call(3500.0)}, {"h": 3000.0, "a": pend2.call(3000.0)}])
	var an2: Dictionary = AT.anchor(T * 200.0 + sp2.alpha, 0.03 * T + sp2.beta)
	_check("tools.o1.f130_extrap_rejects", sp2.ok and _near(an2.anchor, 1555.56) and not AT.extrap_ok([H0, 3500.0, 3000.0], sp2.alpha, sp2.beta, an2.anchor, pend2.call(an2.anchor)), [sp2, an2])

	# 2. 小o v0.16 例二＋本轮 P2-17 后半：每回合固定 200、已标 4%、待测扣 120（真实 3%×H）、待测回 80（真实常数）
	var k2 := 0.04 * T
	var gA := AT.gate(k2, [AT.pend("扣", 120.0 * T), AT.pend("回", 80.0 * T)], H0)
	_check("tools.o2.unsplit_wait", gA.verdict == AT.WAIT50 and gA.stuck.size() == 2, gA)
	var gC := AT.gate(k2, [AT.pend("扣", 120.0 * T, 0.03 * T), AT.pend("回", 80.0 * T, 0.0)], H0)
	_check("tools.o2.split_report_56", gC.verdict == AT.REPORT and _near(gC.hi, 0.56, 1e-9), gC)
	var c1: Dictionary = AT.anchor(T * (200.0 + 120.0 - 80.0), k2)
	var c2: Dictionary = AT.anchor(T * 200.0, k2 + (120.0 - 80.0) * T / H0)
	var tr: Dictionary = AT.anchor(T * (200.0 - 80.0), k2 + 0.03 * T)
	_check("tools.o2.true_anchor_outside", _near(c1.anchor, 2823.53) and _near(c2.anchor, 2666.67) and _near(tr.anchor, 2181.82)
		and not (tr.anchor >= minf(c1.anchor, c2.anchor) and tr.anchor <= maxf(c1.anchor, c2.anchor)), [c1, c2, tr])

	# 3. cc v0.16 例：已标 5%，待测每下 max(0, 6%×H − 200)
	var pend3 := func(h: float) -> float: return maxf(0.0, 0.06 * h - 200.0) * T
	var g3 := AT.gate(0.05 * T, [AT.pend("扣", pend3.call(H0))], H0)
	var lv3 := AT.trial_levels(H0, [AT.anchor(pend3.call(H0), 0.05 * T).anchor, AT.anchor(0.0, 0.05 * T + pend3.call(H0) / H0).anchor])
	_check("tools.cc.wait_and_fallback_levels", g3.verdict == AT.WAIT50 and lv3 == [3000.0, 5000.0], [g3, lv3])
	var s3a := AT.split([{"h": H0, "a": pend3.call(H0)}, {"h": 3000.0, "a": pend3.call(3000.0)}, {"h": 5000.0, "a": pend3.call(5000.0)}])
	_check("tools.cc.clamped_not_collinear", not s3a.ok and s3a.reason == "not_collinear", s3a)
	var s3 := AT.split([{"h": H0, "a": pend3.call(H0)}, {"h": 4500.0, "a": pend3.call(4500.0)}, {"h": 5000.0, "a": pend3.call(5000.0)}])
	var g3b := AT.gate(0.05 * T, [AT.pend("扣", pend3.call(H0), s3.beta)], H0)
	var an3: Dictionary = AT.anchor(s3.alpha, 0.05 * T + s3.beta)
	_check("tools.cc.report_88_no_anchor", s3.ok and g3b.verdict == AT.REPORT and _near(g3b.hi, 0.88, 1e-9) and not an3.ok and an3.kind == "num_nonpos", [s3, g3b, an3])

	# 4. 【小A P2-23】8 回合：固定直伤 250 → 待测 7%×当前血 → 回合末已标 3%×H0；常数项为负，nonneg 口子会漏报
	var sim := func(h: float) -> float:
		var hp := h
		var tot := 0.0
		for i in T:
			hp -= 250.0
			var p := 0.07 * hp
			hp -= p
			tot += p
			hp -= 0.03 * h
		return tot
	var p0: float = sim.call(H0)
	_check("tools.a23.total_1019_49", _near(p0, 1019.49), p0)
	_check("tools.a23.old_nonneg_would_miss", _near(0.03 * T + p0 / H0, 0.4949, 1e-4) and 0.03 * T + p0 / H0 <= 0.5, 0.03 * T + p0 / H0)
	var gw := AT.gate(0.03 * T, [AT.pend("扣", p0)], H0)
	_check("tools.a23.unsplit_wait", gw.verdict == AT.WAIT50, gw)
	var lva := AT.trial_levels(H0, [])
	var sa := AT.split([{"h": H0, "a": p0}, {"h": lva[0], "a": sim.call(lva[0])}, {"h": lva[1], "a": sim.call(lva[1])}])
	var ga := AT.gate(0.03 * T, [AT.pend("扣", p0, sa.beta)], H0)
	var aa: Dictionary = AT.anchor(T * 250.0 + sa.alpha, 0.03 * T + sa.beta)
	_check("tools.a23.split_report_6292_anchor_3944", sa.ok and _near(sa.alpha, -537.18) and _near(sa.beta, 0.3892, 1e-4) and ga.verdict == AT.REPORT
		and _near(ga.hi, 0.6292, 1e-4) and _near(aa.anchor, 3944.70, 0.5), [sa, ga, aa])

	# 5. 【小o P2-17】已标 40%，待测一下 0.14×当前血、之前先受固定 2,000：开场 4,000 扣 280
	var hit := func(h: float) -> float: return 0.14 * (h - 2000.0)
	_check("tools.o17.old_single_point_47_miss", _near(0.40 + hit.call(H0) / H0, 0.47, 1e-9), 0.40 + hit.call(H0) / H0)
	var go := AT.gate(0.40, [AT.pend("扣", hit.call(H0))], H0)
	_check("tools.o17.unsplit_wait", go.verdict == AT.WAIT50, go)
	var so := AT.split([{"h": H0, "a": hit.call(H0)}, {"h": 3000.0, "a": hit.call(3000.0)}, {"h": 5000.0, "a": hit.call(5000.0)}])
	var go2 := AT.gate(0.40, [AT.pend("扣", hit.call(H0), so.beta)], H0)
	_check("tools.o17.split_report_54", so.ok and go2.verdict == AT.REPORT and _near(go2.hi, 0.54, 1e-9), go2)
	_check("tools.o17.non_finite_slope_wait", AT.gate(0.40, [AT.pend("扣", 280.0, INF)], H0).verdict == AT.WAIT50)
	_check("tools.o17.non_finite_sample", AT.split([{"h": H0, "a": NAN}, {"h": 3000.0, "a": 1.0}, {"h": 5000.0, "a": 2.0}]).reason == "non_finite")
	_check("tools.branch_mismatch", AT.split([{"h": H0, "a": 1.0, "branch": "x"}, {"h": 3000.0, "a": 1.0, "branch": "clamp0"}, {"h": 5000.0, "a": 2.0, "branch": "x"}]).reason == "branch_mismatch")

	# 6. 【小o P2-23】只自动采用正/正的解，其余分开标
	var nn: Dictionary = AT.anchor(-40.0 * T, 0.15 * T)
	_check("tools.o23.neg_neg_root_1600_not_auto", not nn.ok and nn.kind == "neg_neg" and _near(nn.root, 1600.0, 1e-6), nn)
	_check("tools.o23.zero_zero", AT.anchor(0.0, 1.0).kind == "zero_zero")
	_check("tools.o23.num_inf", AT.anchor(INF, 0.3).kind == "non_finite")
	_check("tools.o23.phi_nan", AT.anchor(100.0, NAN).kind == "non_finite")
	_check("tools.o23.num_nonpos", AT.anchor(-5.0, 0.5).kind == "num_nonpos")
	_check("tools.o23.den_nonpos", AT.anchor(5.0, 1.0).kind == "den_nonpos")
	_check("tools.o23.ok", AT.anchor(800.0, 0.64).ok and _near(AT.anchor(800.0, 0.64).anchor, 2222.22))
	_check("tools.levels.inf_neg_filtered", AT.trial_levels(H0, [INF, -1454.5]) == [3000.0, 5000.0])
	_check("tools.levels.null_cand", AT.trial_levels(H0, [null, 2857.14]) == [2857.14, 5000.0])
	_check("tools.levels.same_cands", AT.trial_levels(H0, [3466.67, 3466.67]) == [3466.67, 3000.0])
	_check("tools.levels.near_h0", AT.trial_levels(H0, [3900.0, 4100.0]) == [3000.0, 5000.0])

	# 7. 【cc P3-30】回血入口只证斜率 ≥ 0 就给得出上沿；什么都没证的回血入口仍待判
	var gh := AT.gate(k2, [AT.pend("扣", 120.0 * T, 0.03 * T), AT.pend("回", 80.0 * T, null, true)], H0)
	_check("tools.p330.heal_nonneg_enough", gh.verdict == AT.REPORT and _near(gh.hi, 0.56, 1e-9) and gh.lo == null, gh)
	var gh2 := AT.gate(0.10, [AT.pend("回", 80.0 * T, null, true)], H0)
	_check("tools.p330.heal_nonneg_no_report", gh2.verdict == AT.NO_REPORT and _near(gh2.hi, 0.10, 1e-9), gh2)
	_check("tools.p330.heal_unproven_wait", AT.gate(k2, [AT.pend("回", 80.0 * T)], H0).verdict == AT.WAIT50)
	_check("tools.a23.deduct_has_no_nonneg_door", AT.gate(0.10, [AT.pend("扣", 40.0, null, true)], H0).verdict == AT.WAIT50)

	# 8. 【T538 核 P2-5】split 拦截重合血量、非正血量；gate／anchor 拦截极端溢出非有限
	_check("tools.p25.dup_third_level_rejected", not AT.split([{"h": 4000.0, "a": 100.0}, {"h": 3000.0, "a": 50.0}, {"h": 4000.0, "a": 100.0}]).ok
		and AT.split([{"h": 4000.0, "a": 100.0}, {"h": 3000.0, "a": 50.0}, {"h": 4000.0, "a": 100.0}]).reason == "same_level")
	_check("tools.p25.dup_second_third_rejected", AT.split([{"h": 4000.0, "a": 100.0}, {"h": 3000.0, "a": 50.0}, {"h": 3000.0, "a": 50.0}]).reason == "same_level")
	_check("tools.p25.non_positive_h_rejected", AT.split([{"h": 0.0, "a": 0.0}, {"h": 3000.0, "a": 50.0}, {"h": 4000.0, "a": 100.0}]).reason == "non_positive_level")
	_check("tools.p25.gate_overflow_wait", AT.gate(1e308, [AT.pend("扣", 1.0, 1e308)], H0).verdict == AT.WAIT50)
	_check("tools.p25.anchor_overflow_non_finite", AT.anchor(1e308, 1.0 - 1e-10).kind == "non_finite")

	# 9. 【T538 核 P2-4】第四档失败／短局／分支失配退回 WAIT50 与无自动锚、用第四档实际 open_anchor、三档 PENDING 并集、短局末段外推
	var mk_run := func(h: float, turns: int, entries: Array, kn := 0.24, cn := 1600.0) -> Dictionary:
		return {"h": h, "rec": {"turns": turns, "hp_audit": {"open_anchor": h, "known_phi": kn, "const_num": cn, "entries": entries}}}
	var f130_runs := [
		mk_run.call(4000.0, 8, [{"col": "action", "key": "skill:99", "tag": A.PENDING, "loss": pend2.call(4000.0), "branch": "plain"}]),
		mk_run.call(3500.0, 8, [{"col": "action", "key": "skill:99", "tag": A.PENDING, "loss": pend2.call(3500.0), "branch": "plain"}]),
		mk_run.call(3000.0, 8, [{"col": "action", "key": "skill:99", "tag": A.PENDING, "loss": pend2.call(3000.0), "branch": "plain"}]),
	]
	var tri := AT.eval_three_levels(f130_runs[0].rec.hp_audit, 4000.0, 8, f130_runs, 1e-3)
	_check("tools.p24.three_levels_ok_before_fourth", bool(tri.anchor.ok) and _near(tri.anchor.anchor, 1555.56, 0.1), tri)
	var r4_fail := {"turns": 8, "hp_audit": {"open_anchor": 1556.0, "entries": [{"col": "action", "key": "skill:99", "tag": A.PENDING, "loss": 0.0, "branch": "plain"}]}}
	var tri_fail := AT.apply_fourth_level(tri.duplicate(true), 4000.0, 8, r4_fail, 1e-3)
	_check("tools.p24.fourth_fail_reverts_wait50", not bool(tri_fail.fourth.ok) and tri_fail.gate.verdict == AT.WAIT50 and not bool(tri_fail.anchor.ok), tri_fail)
	# 用第四档实际 open_anchor（取整为 2222.0）验 extrap_ok
	var f100_runs := [
		mk_run.call(4000.0, 8, [{"col": "action", "key": "skill:98", "tag": A.PENDING, "loss": pend1.call(4000.0), "branch": "plain"}]),
		mk_run.call(3157.89, 8, [{"col": "action", "key": "skill:98", "tag": A.PENDING, "loss": pend1.call(3157.89), "branch": "plain"}]),
		mk_run.call(2857.14, 8, [{"col": "action", "key": "skill:98", "tag": A.PENDING, "loss": pend1.call(2857.14), "branch": "plain"}]),
	]
	var tri2 := AT.eval_three_levels(f100_runs[0].rec.hp_audit, 4000.0, 8, f100_runs, 1e-3)
	var h4_actual := 2222.0
	var r4_ok := {"turns": 8, "hp_audit": {"open_anchor": h4_actual, "entries": [{"col": "action", "key": "skill:98", "tag": A.PENDING, "loss": pend1.call(h4_actual), "branch": "plain"}]}}
	var tri2_ok := AT.apply_fourth_level(tri2.duplicate(true), 4000.0, 8, r4_ok, 1e-3)
	_check("tools.p24.fourth_uses_actual_open_anchor", bool(tri2_ok.fourth.ok) and _near(tri2_ok.fourth.h, h4_actual, 1e-6) and bool(tri2_ok.anchor.ok), tri2_ok.fourth)
	var r4_short := {"turns": 7, "hp_audit": {"open_anchor": h4_actual, "entries": [{"col": "action", "key": "skill:98", "tag": A.PENDING, "loss": pend1.call(h4_actual), "branch": "plain"}]}}
	var tri2_short := AT.apply_fourth_level(tri2.duplicate(true), 4000.0, 8, r4_short, 1e-3)
	_check("tools.p24.fourth_short_reverts_wait50", not bool(tri2_short.fourth.ok) and tri2_short.gate.verdict == AT.WAIT50 and not bool(tri2_short.anchor.ok), tri2_short)
	# 第 2 档新冒出的 PENDING 入口纳入并集，触发 branch_mismatch 退回 WAIT50
	var union_runs := [
		mk_run.call(4000.0, 8, [{"col": "action", "key": "skill:98", "tag": A.PENDING, "loss": pend1.call(4000.0), "branch": "plain"}]),
		mk_run.call(3157.89, 8, [{"col": "action", "key": "skill:98", "tag": A.PENDING, "loss": pend1.call(3157.89), "branch": "plain"},
			{"col": "out_budget", "key": "event", "tag": A.PENDING, "loss": 500.0, "branch": ""}]),
		mk_run.call(2857.14, 8, [{"col": "action", "key": "skill:98", "tag": A.PENDING, "loss": pend1.call(2857.14), "branch": "plain"}]),
	]
	var tri_u := AT.eval_three_levels(union_runs[0].rec.hp_audit, 4000.0, 8, union_runs, 1e-3)
	_check("tools.p24.union_catches_level2_pending", tri_u.entries.size() == 2 and tri_u.gate.verdict == AT.WAIT50 and not bool(tri_u.anchor.ok), tri_u)
	# 短局末段外推（实打 5 回合、目标 8 回合，末 3 回合每回合 200 CONST ＋ 100 FOLLOW → 外推加 600 与 300）
	var short_sum := {"rows": [
		{"turn": 1, "col": "action", "key": "skill:1", "tag": A.CONST, "loss": 200.0, "branch": "plain"},
		{"turn": 2, "col": "action", "key": "skill:1", "tag": A.CONST, "loss": 200.0, "branch": "plain"},
		{"turn": 3, "col": "action", "key": "skill:1", "tag": A.CONST, "loss": 200.0, "branch": "plain"},
		{"turn": 4, "col": "action", "key": "skill:1", "tag": A.CONST, "loss": 200.0, "branch": "plain"},
		{"turn": 5, "col": "action", "key": "skill:1", "tag": A.CONST, "loss": 200.0, "branch": "plain"},
		{"turn": 3, "col": "in_budget", "key": "regen", "tag": A.FOLLOW, "loss": 100.0, "branch": "capped"},
		{"turn": 4, "col": "in_budget", "key": "regen", "tag": A.FOLLOW, "loss": 100.0, "branch": "capped"},
		{"turn": 5, "col": "in_budget", "key": "regen", "tag": A.FOLLOW, "loss": 100.0, "branch": "capped"},
	]}
	var ext_r := AT.extrapolate_entries(short_sum, 5, 8, 3)
	var ext_c := 0.0
	var ext_f := 0.0
	for ee in ext_r.entries:
		if str(ee.key) == "skill:1":
			ext_c = float(ee.loss)
		elif str(ee.key) == "regen":
			ext_f = float(ee.loss)
	_check("tools.p24.extrapolate_short_run", bool(ext_r.extrapolated) and int(ext_r.missing_turns) == 3 and _near(ext_c, 1600.0, 1e-6) and _near(ext_f, 600.0, 1e-6), ext_r)
	# 【小o 复核 P2-4a】空待测列表下第四档提前打完（7 < 8 回合），整场层面退回 fourth.ok=false、gate=WAIT50、anchor.ok=false
	var empty_runs := [
		{"h": 3000.0, "rec": {"turns": 8, "hp_audit": {"open_anchor": 3000.0, "known_phi": 0.0, "const_num": 6000.0, "entries": []}}},
		{"h": 4000.0, "rec": {"turns": 8, "hp_audit": {"open_anchor": 4000.0, "known_phi": 0.0, "const_num": 6000.0, "entries": []}}},
		{"h": 5000.0, "rec": {"turns": 8, "hp_audit": {"open_anchor": 5000.0, "known_phi": 0.0, "const_num": 6000.0, "entries": []}}},
	]
	var tri_empty := AT.eval_three_levels(empty_runs[0].rec.hp_audit, 3000.0, 8, empty_runs, 1e-3)
	var r4_empty_short := {"turns": 7, "hp_audit": {"open_anchor": 6000.0, "entries": []}}
	var tri_empty_s4 := AT.apply_fourth_level(tri_empty.duplicate(true), 3000.0, 8, r4_empty_short, 1e-3)
	_check("tools.p24.fourth_short_empty_pending_reverts", not bool(tri_empty_s4.fourth.ok) and bool(tri_empty_s4.fourth.short)
		and not bool(tri_empty_s4.anchor.ok) and str(tri_empty_s4.anchor.kind) == "wait50" and str(tri_empty_s4.gate.verdict) == AT.WAIT50, tri_empty_s4)
	# 【小o 复核 P2-4b】三档同一入口分别走 plain+dead／plain+overflow／plain+dead（共线总量 600/800/1000），不得折成 mixed 放过
	var mk_mix_run := func(hv: float, b2: String, total: float) -> Dictionary:
		var sum_m := {"rows": [
			{"turn": 1, "col": "action", "key": "skill:1", "tag": A.PENDING, "loss": total * 0.5, "branch": "plain"},
			{"turn": 2, "col": "action", "key": "skill:1", "tag": A.PENDING, "loss": total * 0.5, "branch": b2},
		]}
		return {"h": hv, "rec": {"turns": 8, "hp_audit": {"open_anchor": hv, "known_phi": 0.0, "const_num": 1200.0, "entries": A.entries(sum_m, 8)}}}
	var mix_runs := [
		mk_mix_run.call(3000.0, "dead", 600.0),
		mk_mix_run.call(4000.0, "overflow", 800.0),
		mk_mix_run.call(5000.0, "dead", 1000.0),
	]
	var tri_mix := AT.eval_three_levels(mix_runs[0].rec.hp_audit, 3000.0, 8, mix_runs, 1e-3)
	_check("tools.p24.mixed_branches_rejected_three_levels", tri_mix.entries.size() == 1 and not bool(tri_mix.entries[0].split.ok)
		and str(tri_mix.entries[0].split.reason) == "branch_mismatch" and str(tri_mix.gate.verdict) == AT.WAIT50 and not bool(tri_mix.anchor.ok), tri_mix)
	# 手工传入笼统 "mixed" 分支在 split() 与 apply_fourth_level() 均必须被拒
	var sp_mixed := AT.split([
		{"h": 3000.0, "a": 600.0, "branch": "mixed"},
		{"h": 4000.0, "a": 800.0, "branch": "mixed"},
		{"h": 5000.0, "a": 1000.0, "branch": "mixed"},
	])
	_check("tools.p24.explicit_mixed_rejected_split", not bool(sp_mixed.ok) and str(sp_mixed.reason) == "branch_mixed", sp_mixed)
	var same_seq_runs := [
		mk_mix_run.call(3000.0, "dead", 600.0),
		mk_mix_run.call(4000.0, "dead", 800.0),
		mk_mix_run.call(5000.0, "dead", 1000.0),
	]
	var tri_seq := AT.eval_three_levels(same_seq_runs[0].rec.hp_audit, 3000.0, 8, same_seq_runs, 1e-3)
	var r4_diff_seq := {"turns": 8, "hp_audit": {"open_anchor": 1500.0, "entries": A.entries({"rows": [
		{"turn": 1, "col": "action", "key": "skill:1", "tag": A.PENDING, "loss": 150.0, "branch": "plain"},
		{"turn": 2, "col": "action", "key": "skill:1", "tag": A.PENDING, "loss": 150.0, "branch": "overflow"},
	]}, 8)}}
	var tri_seq_r4 := AT.apply_fourth_level(tri_seq.duplicate(true), 3000.0, 8, r4_diff_seq, 1e-3)
	var r4_exp_mix := {"turns": 8, "hp_audit": {"open_anchor": 1500.0, "entries": [{"col": "action", "key": "skill:1", "tag": A.PENDING, "loss": 300.0, "branch": "mixed"}]}}
	var tri_seq_mix4 := AT.apply_fourth_level(tri_seq.duplicate(true), 3000.0, 8, r4_exp_mix, 1e-3)
	_check("tools.p24.fourth_rejects_diff_seq_and_mixed", bool(tri_seq.anchor.ok)
		and not bool(tri_seq_r4.fourth.ok) and str(tri_seq_r4.gate.verdict) == AT.WAIT50
		and not bool(tri_seq_mix4.fourth.ok) and str(tri_seq_mix4.gate.verdict) == AT.WAIT50, [tri_seq_r4.fourth, tri_seq_mix4.fourth])

	# 【小o R2 P2-4】同标签不同触发次数不得配对：三档 3,000／4,000／5,000 每笔固定扣 500、分别触发 1／2／3 次（总量共线、斜率 0.5）
	var mk_n_run := func(hv: float, n: int, per: float, cn: float) -> Dictionary:
		var rows_n := []
		for i in n:
			rows_n.append({"turn": i + 1, "col": "action", "key": "skill:7", "tag": A.PENDING, "loss": per, "branch": "plain"})
		return {"h": hv, "rec": {"turns": 8, "hp_audit": {"open_anchor": hv, "known_phi": 0.1, "const_num": cn, "entries": A.entries({"rows": rows_n}, 8)}}}
	var cnt_runs := [mk_n_run.call(3000.0, 1, 500.0, 2000.0), mk_n_run.call(4000.0, 2, 500.0, 2000.0), mk_n_run.call(5000.0, 3, 500.0, 2000.0)]
	var tri_cnt := AT.eval_three_levels(cnt_runs[0].rec.hp_audit, 3000.0, 8, cnt_runs, 1e-3)
	_check("tools.r2p24.count_mismatch_three_levels", tri_cnt.entries.size() == 1 and not bool(tri_cnt.entries[0].split.ok)
		and str(tri_cnt.entries[0].split.reason) == "branch_mismatch" and str(tri_cnt.gate.verdict) == AT.WAIT50 and not bool(tri_cnt.anchor.ok), tri_cnt)
	# 对照：三档各触发两次、每笔 0.1×开场血（共线斜率 0.2），已知常数 4,800 → 锚 6,000；第四档 6,000 实扣 1,200
	var mk_n2_run := func(hv: float, n: int) -> Dictionary:
		var rows_n := []
		for i in n:
			rows_n.append({"turn": i + 1, "col": "action", "key": "skill:7", "tag": A.PENDING, "loss": hv * 0.2 / float(n), "branch": "plain"})
		return {"h": hv, "rec": {"turns": 8, "hp_audit": {"open_anchor": hv, "known_phi": 0.0, "const_num": 4800.0, "entries": A.entries({"rows": rows_n}, 8)}}}
	var two_runs := [mk_n2_run.call(3000.0, 2), mk_n2_run.call(4000.0, 2), mk_n2_run.call(5000.0, 2)]
	var tri_two := AT.eval_three_levels(two_runs[0].rec.hp_audit, 3000.0, 8, two_runs, 1e-3)
	var r4_two: Dictionary = mk_n2_run.call(6000.0, 2).rec
	var r4_one: Dictionary = mk_n2_run.call(6000.0, 1).rec
	var tri_two_ok := AT.apply_fourth_level(tri_two.duplicate(true), 3000.0, 8, r4_two, 1e-3)
	var tri_two_bad := AT.apply_fourth_level(tri_two.duplicate(true), 3000.0, 8, r4_one, 1e-3)
	_check("tools.r2p24.fourth_same_count_accepted", bool(tri_two.anchor.ok) and _near(float(tri_two.anchor.anchor), 6000.0, 1e-6)
		and bool(tri_two_ok.fourth.ok) and bool(tri_two_ok.anchor.ok), tri_two_ok.fourth)
	_check("tools.r2p24.fourth_count_mismatch_reverts", not bool(tri_two_bad.fourth.ok) and str(tri_two_bad.gate.verdict) == AT.WAIT50
		and not bool(tri_two_bad.anchor.ok) and (tri_two_bad.fourth.checks as Array).any(func(c): return str(c.reason) == "branch_mismatch"), tri_two_bad.fourth)


# ---------------- 二、再生净写回五例 ----------------
func _regen_cases() -> void:
	var M := 100000.0
	var mk := func(pos: float, neg_raw: float, neg_eff: float, shield := 0.0, ledger := false, used := 0.0) -> Dictionary:
		return {"parts": {"pos": pos, "neg_raw": neg_raw, "neg_eff": neg_eff, "rec": 1.0}, "mhp": M, "shield": shield, "ledger": ledger, "used": used}
	# 甲 相抵：+3%、−14%，火海已花 2,000 → 负侧限到 3,000
	var d := A.regen_diag(mk.call(0.03, -0.14, -0.03, 0.0, true, 2000.0), 0.0, 0.0, 0.0)
	_check("regen.jia", A.regen_cols(0.0) == [["in_budget", 0.0], ["boss_heal", 0.0]] and _near(d.cap_clipped, 11000.0) and _near(d.formula, 0.0), d)
	d = A.regen_diag(mk.call(0.03, -0.14, -0.05), -2000.0, -2000.0, 0.0)
	# 浮点：0.03 ＋（−0.05）＝ −0.020000000000000004，⌊−2000.0000000000005⌋ ＝ −2001（游戏里同一个式子同样多 1 点，带正再生时 D273 只验率；记在交付单）
	_check("regen.yi", A.regen_cols(2000.0) == [["in_budget", 2000.0]] and _near(d.cap_clipped, 9000.0) and _near(d.formula, -2000.0, 1.0) and float(d.rounding) < 1.0 + 1e-9, d)
	d = A.regen_diag(mk.call(0.03, -0.14, -0.04, 1500.0, true, 1000.0), 0.0, 0.0, 500.0)
	_check("regen.bing", A.regen_cols(0.0).size() == 2 and _near(d.cap_clipped, 10000.0) and _near(d.shield_absorbed, 1000.0) and _near(d.reduced, 0.0, 1.0), d)
	d = A.regen_diag(mk.call(0.03, 0.0, 0.0), 500.0, 3000.0, 0.0)
	_check("regen.ding", A.regen_cols(-500.0) == [["boss_heal", -500.0]] and _near(d.overflow, 2500.0) and _near(d.reduced, 0.0), d)
	d = A.regen_diag(mk.call(0.06, -0.14, -0.05), 500.0, 500.0, 0.0)
	_check("regen.wu", A.regen_cols(-500.0) == [["boss_heal", -500.0]] and _near(d.cap_clipped, 9000.0) and _near(d.reduced, 500.0, 1.0) and _near(d.overflow, 0.0), d)
	# 【T538 核 P2-2】剩 1 点夹掉记 overflow 不记 reduced；护盾击穿减半记 shield_halved／shield_total 不记 reduced；同侧按状态比例分摊
	var m_big := 10272000.0
	var pre_slip := {"parts": {"pos": 0.0, "neg_raw": -0.14, "neg_eff": -0.05, "rec": 1.0, "neg_rates": {"state:17": -0.04, "state:18": -0.10}},
		"mhp": m_big, "hp": 500.0, "shield": 0.0, "ledger": false, "used": 0.0}
	var d_slip := A.regen_diag(pre_slip, -499.0, -499.0, 0.0)
	_check("regen.p22.slip_clamp_is_overflow", _near(d_slip.overflow, 513101.0, 1.0) and _near(d_slip.reduced, 0.0, 1e-6), d_slip)
	var pre_sh := {"parts": {"pos": 0.0, "neg_raw": -0.14, "neg_eff": -0.05, "rec": 1.0}, "mhp": m_big, "hp": m_big, "shield": 1000.0, "ledger": false, "used": 0.0}
	var d_sh := A.regen_diag(pre_sh, -256300.0, -256300.0, 0.0)
	_check("regen.p22.shield_break_halved_in_shield", _near(d_sh.shield_absorbed, 1000.0, 1e-6) and _near(d_sh.shield_halved, 256300.0, 1.0)
		and _near(d_sh.shield_total, 257300.0, 1.0) and _near(d_sh.reduced, 0.0, 1e-6), d_sh)
	var sh_sum := float(d_slip.neg_shares.get("state:17", {}).get("est", 0.0)) + float(d_slip.neg_shares.get("state:18", {}).get("est", 0.0))
	_check("regen.p22.neg_shares_sum_to_eff", d_slip.neg_shares.size() == 2 and _near(sh_sum, float(d_slip.neg_capped_est), 1e-4), d_slip.neg_shares)


# ---------------- 三、实战记账 ----------------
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


func _add_states(e: XEnemy, ids: Array) -> void:
	for sid in ids:
		e.state_ids.append(int(sid))
		XActor.state_touch(int(sid))
	e.param_mark_dirty()


func _sum_rows(sum: Dictionary, pred: Callable) -> float:
	var t := 0.0
	for r in sum.rows:
		if pred.call(r):
			t += float(r.loss)
	return t


func _live(s: XState) -> void:
	# 1. 29 层守层者 465 挂灼伤 I～V（−14%）：再生净写回一行进预算内、跟着变；没账本那支 D273 断言过；对总账
	var logic := XBattleLogic.new()
	logic.setup(465, s)
	logic.end_turn_audit = true
	var e: XEnemy = logic.enemies[0]
	_add_states(e, BURN5)
	e.hp = float(e.mhp) - 1000.0
	var hp0 := float(e.hp)
	logic.end_turn()
	var sm: Dictionary = logic.hp_audit.summary()
	var want := floorf(float(e.mhp) * 0.05)
	var regen_rows: Array = sm.rows.filter(func(r): return str(r.key) == "regen")
	_check("live.burn5.regen_one_row_in_budget", regen_rows.size() == 1 and str(regen_rows[0].col) == "in_budget" and _near(regen_rows[0].loss, want, 0.5)
		and str(regen_rows[0].tag) == A.FOLLOW, [regen_rows, want])
	_check("live.burn5.recon", int(sm.recon_bad) == 0 and sm.recon.size() == 1 and _near(sm.recon[0].hp_diff, hp0 - float(e.hp), 1e-6), sm.recon)
	_check("live.burn5.d273_no_ledger", sm.d273.size() == 1 and not bool(sm.d273[0].ledger) and bool(sm.d273[0].ok), sm.d273)
	_check("live.burn5.open_mhp", sm.units.size() == 1 and _near(sm.units[0].open_mhp, float(e.mhp), 1e-6), sm.units)
	_check("live.burn5.diag", _near(regen_rows[0].diag.cap_clipped, float(e.mhp) * 0.09, 2.0), regen_rows[0].get("diag"))
	var nsh: Dictionary = regen_rows[0].diag.get("neg_shares", {})
	var nsh_tot := 0.0
	for k in nsh:
		nsh_tot += float(nsh[k].est)
	_check("live.burn5.neg_shares_five_states", nsh.size() == 5 and _near(nsh_tot, float(regen_rows[0].diag.neg_capped_est), 1.0), nsh)

	# 2. 火海 243（表内状态，进同一份预算）＋灼伤：有账本那支 D273 断言（表内状态 ＋ 再生净扣 ≤ ⌊5%⌋）
	var capped := XTianqiCombat.extdot_capped_states()
	if capped.is_empty():
		_check("live.fire.capped_states_listed", false, capped)
	else:
		var l2 := XBattleLogic.new()
		l2.setup(465, s)
		l2.end_turn_audit = true
		var e2: XEnemy = l2.enemies[0]
		var a0: XBattler = l2.actors[0]
		_add_states(e2, [int(capped[0])] + BURN5)
		e2.state_origins[int(capped[0])] = weakref(a0)
		e2.hp = float(e2.mhp) - 1000.0
		var h2 := float(e2.hp)
		l2.end_turn()
		var s2: Dictionary = l2.hp_audit.summary()
		var st_loss := _sum_rows(s2, func(r): return str(r.key) == "state:%d" % int(capped[0]))
		var st_rows: Array = s2.rows.filter(func(r): return str(r.key) == "state:%d" % int(capped[0]))
		_check("live.fire.state_row_in_budget", st_loss > 0.0 and st_rows.all(func(r): return str(r.col) == "in_budget" and str(r.tag) == A.FOLLOW), st_rows)
		_check("live.fire.budget_used_on_row", st_rows.size() == 1 and float(st_rows[0].get("budget_used", 0.0)) >= st_loss - 1e-6 and float(st_rows[0].get("budget_used", 0.0)) > 0.0, st_rows)
		_check("live.fire.d273_ledger", s2.d273.size() == 1 and bool(s2.d273[0].ledger) and bool(s2.d273[0].ok), s2.d273)
		_check("live.fire.total_le_5pct", h2 - float(e2.hp) <= floorf(float(e2.mhp) * 0.05) + 1e-6 and int(s2.recon_bad) == 0, [h2 - float(e2.hp), e2.mhp])

		# 2b. 【T538 核 P2-3】火海 243 打死剩 1 血敌人（跳过 regen）仍验 D273
		var l2k := XBattleLogic.new()
		l2k.setup(465, s)
		l2k.end_turn_audit = true
		var e2k: XEnemy = l2k.enemies[0]
		_add_states(e2k, [int(capped[0])])
		e2k.state_origins[int(capped[0])] = weakref(l2k.actors[0])
		e2k.hp = 1.0
		l2k.end_turn()
		var s2k: Dictionary = l2k.hp_audit.summary()
		_check("live.fire.kill_still_checks_d273", e2k.is_dead() and s2k.d273.size() == 1 and bool(s2k.d273[0].get("dead_in_extdot", false))
			and bool(s2k.d273[0].ok) and _near(s2k.d273[0].budget_used, floorf(float(e2k.mhp) * 0.05), 1.0), s2k.d273)

		# 2c. 【T538 核 P2-3】账本花超额但护盾全吸（实扣 0）：D273 仍检出超限（ok == false）
		var l2b := XBattleLogic.new()
		l2b.setup(465, s)
		l2b.end_turn_audit = true
		var e2b: XEnemy = l2b.enemies[0]
		var lim2b := floorf(float(e2b.mhp) * 0.05)
		e2b.set_meta(XTianqiCombat.META_DOT_USED, lim2b + 100.0)
		var pre2b := XTianqiHpAudit.regen_pre_of(l2b, e2b)
		l2b.hp_audit._check_d273(l2b, e2b, pre2b, 0.0, {"formula": 0.0})
		var s2b: Dictionary = l2b.hp_audit.summary()
		_check("live.d273.budget_over_limit_fails", s2b.d273.size() == 1 and not bool(s2b.d273[0].ok), s2b.d273)

	# 3. 护盾被击穿：护盾 1,000 小于这一回合再生要扣的，实际掉的血 ＝ 血差；护盾吸掉的进诊断列
	var l3 := XBattleLogic.new()
	l3.setup(465, s)
	l3.end_turn_audit = true
	var e3: XEnemy = l3.enemies[0]
	_add_states(e3, BURN5)
	e3.hp = float(e3.mhp) - 1000.0
	e3.shield = 1000.0
	var h3 := float(e3.hp)
	l3.end_turn()
	var s3: Dictionary = l3.hp_audit.summary()
	var r3: Array = s3.rows.filter(func(r): return str(r.key) == "regen" and r.has("diag"))
	_check("live.shield_break.actual_is_hp_diff", r3.size() == 1 and _near(r3[0].loss, h3 - float(e3.hp), 1e-6) and float(r3[0].loss) > 0.0
		and _near(r3[0].diag.shield_absorbed, 1000.0, 1e-6) and int(s3.recon_bad) == 0, r3)
	_check("live.shield_break.halved_in_shield_not_reduced", r3.size() == 1 and float(r3[0].diag.shield_halved) > 0.0
		and _near(r3[0].diag.shield_total, float(r3[0].diag.shield_absorbed) + float(r3[0].diag.shield_halved), 1e-6)
		and _near(r3[0].diag.reduced, 0.0, 1e-6), r3[0].get("diag") if not r3.is_empty() else r3)

	# 3b. 【T538 核 P2-2】剩 1 点夹掉实战：overflow 记夹掉的数、reduced == 0
	var l3s := XBattleLogic.new()
	l3s.setup(465, s)
	l3s.end_turn_audit = true
	var e3s: XEnemy = l3s.enemies[0]
	_add_states(e3s, BURN5)
	e3s.hp = 500.0
	l3s.end_turn()
	var s3s: Dictionary = l3s.hp_audit.summary()
	var r3s: Array = s3s.rows.filter(func(r): return str(r.key) == "regen" and r.has("diag"))
	var exp_want3s := floorf(float(e3s.mhp) * 0.05)
	_check("live.slip_clamp.overflow_not_reduced", r3s.size() == 1 and _near(r3s[0].loss, 499.0, 1e-6)
		and _near(r3s[0].diag.overflow, exp_want3s - 499.0, 2.0) and _near(r3s[0].diag.reduced, 0.0, 1e-6)
		and int(s3s.recon_bad) == 0, r3s)

	# 4. 行动一栏：角色普攻守层者，act 前后的血差记一行 action、不读目标生命 → 不跟着变；回合末再对总账
	var l4 := XBattleLogic.new()
	l4.setup(465, s)
	l4.end_turn_audit = true
	var e4: XEnemy = l4.enemies[0]
	var u4: XBattler = l4.actors[0]
	var h4 := float(e4.hp)
	l4.act(u4, XDB.skill_for(u4, 1), e4)
	var s4a: Dictionary = l4.hp_audit.summary()
	var act_loss := _sum_rows(s4a, func(r): return str(r.col) == "action")
	_check("live.action.row_is_hp_diff", _near(act_loss, h4 - float(e4.hp), 1e-6), [act_loss, h4, e4.hp, s4a.rows])
	_check("live.action.const_tag", s4a.rows.filter(func(r): return str(r.col) == "action").all(func(r): return str(r.tag) == A.CONST), s4a.rows)
	l4.end_turn()
	var s4: Dictionary = l4.hp_audit.summary()
	_check("live.action.recon_after_turn", int(s4.recon_bad) == 0 and s4.recon.size() == 1 and _near(s4.recon[0].hp_diff, h4 - float(e4.hp), 1e-6), s4.recon)

	# 5. 读目标生命的招标待测（action_tag 纯函数＋P1-4 b.hpRate／target.hp／10125／10020＋P3-1 叠毒集合）
	_check("tag.reads_bhp_pending", A.action_tag({"damage": {"formula": "b.hp*0.99"}}, u4, 10.0) == A.PENDING)
	_check("tag.reads_bmhp_pending", A.action_tag({"damage": {"formula": "a.atk*4 + b.mhp*0.05"}}, u4, 10.0) == A.PENDING)
	_check("tag.plain_const", A.action_tag({"damage": {"formula": "a.atk*4 - b.def*2"}}, u4, 10.0) == A.CONST)
	_check("tag.enemy_heal_pending", A.action_tag({"damage": {"formula": "a.mat*3"}}, e4, -10.0) == A.PENDING)
	_check("tag.p14.hprate_10125_pending", A.action_tag(XDB.rec("Skills", 10125), u4, 10.0) == A.PENDING, XDB.rec("Skills", 10125).get("damage"))
	_check("tag.p14.hprate_10020_pending", A.action_tag(XDB.rec("Skills", 10020), u4, 10.0) == A.PENDING, XDB.rec("Skills", 10020).get("damage"))
	_check("tag.p14.target_hp_case_insensitive", A.action_tag({"damage": {"formula": "a.atk * (1 - target.hpRate())"}}, u4, 10.0) == A.PENDING
		and A.action_tag({"damage": {"formula": "B.MHP * 0.1"}}, u4, 10.0) == A.PENDING)
	_check("tag.p31.const_state_scripts_stacking_poison", not A.CONST_STATE_SCRIPTS.has(864) and A.CONST_STATE_SCRIPTS.has(498)
		and A.CONST_STATE_SCRIPTS.has(106) and A.CONST_STATE_SCRIPTS.size() == 18, A.CONST_STATE_SCRIPTS)

	# 6. 【T538 核 P1-2】_drive_events 内强制行动（状态预约两次普攻）：归 action|skill:1|const，不进 out_budget|event，无虚假正负拆账
	var l6 := XBattleLogic.new()
	l6.setup(465, s)
	l6.end_turn_audit = true
	var e6: XEnemy = l6.enemies[0]
	var u6: XActor = l6.actors[0]
	var h6 := float(e6.hp)
	XStateEffects.take_forces()  # 清空残留
	XStateEffects.queue_force_quiet(u6, 1, 0)
	XStateEffects.queue_force_quiet(u6, 1, 0)
	l6.troop_events()
	l6.end_turn()
	var s6: Dictionary = l6.hp_audit.summary()
	var f_act_rows: Array = s6.rows.filter(func(r): return str(r.col) == "action" and str(r.key) == "skill:1")
	var f_evt_rows: Array = s6.rows.filter(func(r): return str(r.key) == "event")
	_check("live.p12.forced_in_action_not_event", f_act_rows.size() == 2
		and f_act_rows.all(func(r): return str(r.tag) == A.CONST and bool(r.get("forced", false)))
		and f_evt_rows.is_empty() and int(s6.recon_bad) == 0 and _near(float(s6.other_abs), 0.0, 1e-6)
		and _near(_sum_rows(s6, func(r): return str(r.col) == "action"), h6 - float(e6.hp), 1e-6), s6.rows)

	# 7. 【T538 核 P1-3】元素跳伤：护盾全吸未顶上限灼烧 ＋ 顶上限寄生破盾 → 必须标 elem:parasite (FOLLOW, capped)，不因下标错位标成 elem:burn
	var l7 := XBattleLogic.new()
	l7.setup(465, s)
	l7.end_turn_audit = true
	var e7: XEnemy = l7.enemies[0]
	var m7 := float(e7.mhp)
	var cap7 := floorf(m7 * float(XTianqiElementEffects._rules().get("dot_tick_cap", 0.05)))
	var fx7: Dictionary = XTianqiElementEffects._fx(l7)
	var un7: Dictionary = XTianqiElementEffects._unit(fx7, e7)
	un7.dot["burn"] = XTianqiElementEffects.dot_record(e7, 500.0, l7.actors[0], 2)
	un7.dot["parasite"] = XTianqiElementEffects.dot_record(e7, cap7 * 2.0, l7.actors[0], 6)  # 原始每跳是上限两倍：挂上时被截
	_add_states(e7, [int(XTianqiElementEffects.KEY_STATE["burn"]), int(XTianqiElementEffects.KEY_STATE["parasite"])])
	e7.shield = 500.0
	l7.end_turn()
	var s7: Dictionary = l7.hp_audit.summary()
	var e7_rows: Array = s7.rows.filter(func(r): return str(r.key).begins_with("elem:"))
	_check("live.p13.shielded_burn_parasite_capped_follow", e7_rows.size() == 1 and str(e7_rows[0].key) == "elem:parasite"
		and str(e7_rows[0].tag) == A.FOLLOW and str(e7_rows[0].branch) == "capped" and bool(e7_rows[0].get("capped", false))
		and int(s7.recon_bad) == 0, e7_rows)

	# 7b. 【T538 核 P1-3】burn tick <= 0 被 tick_dot 跳过时，_elem_lock 同样过滤 tick <= 0，寄生不错位
	var l7b := XBattleLogic.new()
	l7b.setup(465, s)
	l7b.end_turn_audit = true
	var e7b: XEnemy = l7b.enemies[0]
	var cap7b := floorf(float(e7b.mhp) * float(XTianqiElementEffects._rules().get("dot_tick_cap", 0.05)))
	var fx7b: Dictionary = XTianqiElementEffects._fx(l7b)
	var un7b: Dictionary = XTianqiElementEffects._unit(fx7b, e7b)
	un7b.dot["burn"] = XTianqiElementEffects.dot_record(e7b, 0.0, l7b.actors[0], 2)
	un7b.dot["parasite"] = XTianqiElementEffects.dot_record(e7b, cap7b * 2.0, l7b.actors[0], 6)
	_add_states(e7b, [int(XTianqiElementEffects.KEY_STATE["burn"]), int(XTianqiElementEffects.KEY_STATE["parasite"])])
	l7b.end_turn()
	var s7b: Dictionary = l7b.hp_audit.summary()
	var e7b_rows: Array = s7b.rows.filter(func(r): return str(r.key).begins_with("elem:"))
	_check("live.p13.zero_tick_burn_parasite_ok", e7b_rows.size() == 1 and str(e7b_rows[0].key) == "elem:parasite"
		and str(e7b_rows[0].tag) == A.FOLLOW and int(s7b.recon_bad) == 0, e7b_rows)

	# 7c. 【小o 复核 P1-3】护盾全吸灼烧＋顶上限寄生致死（_die 清空 state_ids）：仍须保留 elem:parasite 与 FOLLOW／capped
	var l7c := XBattleLogic.new()
	l7c.setup(465, s)
	l7c.end_turn_audit = true
	var e7c: XEnemy = l7c.enemies[0]
	var cap7c := floorf(float(e7c.mhp) * float(XTianqiElementEffects._rules().get("dot_tick_cap", 0.05)))
	var fx7c: Dictionary = XTianqiElementEffects._fx(l7c)
	var un7c: Dictionary = XTianqiElementEffects._unit(fx7c, e7c)
	un7c.dot["burn"] = XTianqiElementEffects.dot_record(e7c, 500.0, l7c.actors[0], 2)
	un7c.dot["parasite"] = XTianqiElementEffects.dot_record(e7c, cap7c * 2.0, l7c.actors[0], 6)
	_add_states(e7c, [int(XTianqiElementEffects.KEY_STATE["burn"]), int(XTianqiElementEffects.KEY_STATE["parasite"])])
	e7c.hp = 300.0
	e7c.shield = 500.0
	l7c.end_turn()
	var s7c: Dictionary = l7c.hp_audit.summary()
	var e7c_rows: Array = s7c.rows.filter(func(r): return str(r.key).begins_with("elem:"))
	_check("live.p13.shielded_burn_parasite_lethal_follow", e7c.is_dead() and e7c_rows.size() == 1
		and str(e7c_rows[0].key) == "elem:parasite" and str(e7c_rows[0].tag) == A.FOLLOW
		and str(e7c_rows[0].branch) == "capped" and bool(e7c_rows[0].get("capped", false))
		and _near(e7c_rows[0].loss, 300.0, 1e-6) and int(s7c.recon_bad) == 0, e7c_rows)

	# 7d. 【小o 复核 P1-3】灼烧致死（未顶上限 CONST 与顶上限 FOLLOW 两种）：同样不丢来源
	var l7d := XBattleLogic.new()
	l7d.setup(465, s)
	l7d.end_turn_audit = true
	var e7d: XEnemy = l7d.enemies[0]
	var fx7d: Dictionary = XTianqiElementEffects._fx(l7d)
	var un7d: Dictionary = XTianqiElementEffects._unit(fx7d, e7d)
	un7d.dot["burn"] = XTianqiElementEffects.dot_record(e7d, 500.0, l7d.actors[0], 2)
	_add_states(e7d, [int(XTianqiElementEffects.KEY_STATE["burn"])])
	e7d.hp = 300.0
	l7d.end_turn()
	var s7d: Dictionary = l7d.hp_audit.summary()
	var e7d_rows: Array = s7d.rows.filter(func(r): return str(r.key).begins_with("elem:"))
	_check("live.p13.burn_lethal_free_const", e7d.is_dead() and e7d_rows.size() == 1
		and str(e7d_rows[0].key) == "elem:burn" and str(e7d_rows[0].tag) == A.CONST
		and str(e7d_rows[0].branch) == "free" and _near(e7d_rows[0].loss, 300.0, 1e-6) and int(s7d.recon_bad) == 0, e7d_rows)

	var l7e := XBattleLogic.new()
	l7e.setup(465, s)
	l7e.end_turn_audit = true
	var e7e: XEnemy = l7e.enemies[0]
	var cap7e := floorf(float(e7e.mhp) * float(XTianqiElementEffects._rules().get("dot_tick_cap", 0.05)))
	var fx7e: Dictionary = XTianqiElementEffects._fx(l7e)
	var un7e: Dictionary = XTianqiElementEffects._unit(fx7e, e7e)
	un7e.dot["burn"] = XTianqiElementEffects.dot_record(e7e, cap7e * 2.0, l7e.actors[0], 2)
	_add_states(e7e, [int(XTianqiElementEffects.KEY_STATE["burn"])])
	e7e.hp = 300.0
	l7e.end_turn()
	var s7e: Dictionary = l7e.hp_audit.summary()
	var e7e_rows: Array = s7e.rows.filter(func(r): return str(r.key).begins_with("elem:"))
	_check("live.p13.burn_lethal_capped_follow", e7e.is_dead() and e7e_rows.size() == 1
		and str(e7e_rows[0].key) == "elem:burn" and str(e7e_rows[0].tag) == A.FOLLOW
		and str(e7e_rows[0].branch) == "capped" and _near(e7e_rows[0].loss, 300.0, 1e-6) and int(s7e.recon_bad) == 0, e7e_rows)

	# 7f. 【小o R2 P1-3】封顶依据在挂状态时就存下：最大生命挂上前抬高、跳前回落，不许拿历史最大生命倒推（两例对调）
	_elem_lock_cases(s)

	# 8b. 【小o 复核 P1-4】行动序列按目标最大生命百分比扣血（曹操 1067 枭雄霸气 Hp -1%: target）：
	#     对普通敌群实际触发百分比段时，整笔行动（含普通命中）必须标 PENDING；对首领免疫跳过百分比段时保持 CONST
	var s_cao := _state(true)
	XTianqi._joining = true
	s_cao.add_actor(38)  # 38＝曹操
	XTianqi._joining = false
	var prev_mult := XEnemy.measure_hp_mult
	XEnemy.measure_hp_mult = 100000.0
	var l8b := XBattleLogic.new()
	l8b.setup(2, s_cao)
	l8b.end_turn_audit = true
	var e8b: XEnemy = l8b.enemies[0]
	var cao8b: XActor = l8b.actors[l8b.actors.size() - 1]
	l8b.act(cao8b, XDB.skill_for(cao8b, 1067), e8b)
	XEnemy.measure_hp_mult = prev_mult
	var s8b: Dictionary = l8b.hp_audit.summary()
	var a8b_rows: Array = s8b.rows.filter(func(r): return str(r.col) == "action" and int(r.enemy) == 0)
	_check("live.p14.seq_hp_pct_caocao_1067_pending", a8b_rows.size() == 1 and float(a8b_rows[0].loss) >= floorf(float(e8b.mhp) * 0.01)
		and str(a8b_rows[0].tag) == A.PENDING and (a8b_rows[0].get("dep_reasons", []) as Array).has("seq_hp_pct"), a8b_rows)
	var l8c := XBattleLogic.new()
	l8c.setup(465, s_cao)  # 29 层守层者首领：boss_pct_immune 跳过 1067 百分比扣血
	l8c.end_turn_audit = true
	var e8c: XEnemy = l8c.enemies[0]
	var cao8c: XActor = l8c.actors[l8c.actors.size() - 1]
	l8c.act(cao8c, XDB.skill_for(cao8c, 1067), e8c)
	var s8c: Dictionary = l8c.hp_audit.summary()
	var a8c_rows: Array = s8c.rows.filter(func(r): return str(r.col) == "action" and int(r.enemy) == 0)
	_check("live.p14.seq_hp_pct_boss_immune_const", a8c_rows.size() == 1 and str(a8c_rows[0].tag) == A.CONST
		and not (a8c_rows[0].get("dep_reasons", []) as Array).has("seq_hp_pct"), a8c_rows)

	# 9b. 【小o 复核 P2-2】逆祷挡掉的负再生状态（如状态 21 -5%）不得参与 neg_shares 分摊，只分给实际生效的状态 18（-2%）
	var l9b := XBattleLogic.new()
	l9b.setup(2, s)  # 普通小怪
	l9b.end_turn_audit = true
	var e9b: XEnemy = l9b.enemies[0]
	var a_pray: XActor = l9b.actors[0]
	var a_norm: XActor = l9b.actors[1]
	XAlienBattle._store(l9b).party[a_pray] = {"affix": "prayer", "item": {}, "config": {}}
	_add_states(e9b, [21, 18])
	e9b.state_origins[21] = weakref(a_pray)
	e9b.state_origins[18] = weakref(a_norm)
	l9b.end_turn()
	XAlienBattle._store(l9b).party.erase(a_pray)
	var s9b: Dictionary = l9b.hp_audit.summary()
	var r9b: Array = s9b.rows.filter(func(r): return str(r.key) == "regen" and r.has("diag"))
	var d9b: Dictionary = r9b[0].diag if not r9b.is_empty() else {}
	var ns9b: Dictionary = d9b.get("neg_shares", {})
	_check("live.p22.prayer_blocked_state_excluded_from_shares", not r9b.is_empty()
		and not ns9b.has("state:21") and ns9b.has("state:18")
		and _near(float(ns9b.get("state:18", {}).get("ratio", 0.0)), 1.0, 1e-6)
		and _near(float(ns9b.get("state:18", {}).get("est", 0.0)), float(d9b.get("neg_capped_est", 0.0)), 1e-4)
		and int(s9b.recon_bad) == 0, [d9b.get("neg_raw_est"), d9b.get("neg_capped_est"), ns9b])

	# 8. 【T538 核 P1-4】灰镰处决普通小怪（非公式路径）：必须标 PENDING 而非 CONST
	var was_qy := XTianqiQiyinEffects.ENABLED
	XTianqiQiyinEffects.ENABLED = true
	var l8 := XBattleLogic.new()
	l8.setup(2, s)  # 2 号普通敌群（非首领）
	l8.end_turn_audit = true
	XTianqiQiyinEffects.start(l8)
	var e8: XEnemy = l8.enemies[0]
	var u8: XActor = l8.actors[0]
	var qst8: Dictionary = XTianqiQiyinEffects._store(l8)
	qst8.fx[u8] = {"execute_normal": {"below_pct": 15}}
	e8.hp = maxf(2.0, floorf(float(e8.mhp) * 0.10))
	l8.act(u8, XDB.skill_for(u8, 1), e8)
	XTianqiQiyinEffects.ENABLED = was_qy
	var s8: Dictionary = l8.hp_audit.summary()
	var a8_rows: Array = s8.rows.filter(func(r): return str(r.col) == "action")
	_check("live.p14.grey_scythe_execute_pending", e8.is_dead() and a8_rows.size() == 1 and str(a8_rows[0].tag) == A.PENDING
		and (a8_rows[0].get("dep_reasons", []) as Array).has("qiyin:execute_normal"), a8_rows)

	# 9. 【T538 核 P2-1】_signed 对 default_col == "other" 负值（血量上涨）不转 boss_heal，other_abs 如实暴露；
	#    且我方寄生跳伤给敌人回血记进 boss_heal|elem:parasite_heal，不误算进 battler_refresh
	var l9 := XBattleLogic.new()
	l9.setup(465, s)
	l9.end_turn_audit = true
	var e9: XEnemy = l9.enemies[0]
	XTianqiHpAudit.sync_of(l9, "init")
	e9.hp = float(e9.hp) + 500.0
	XTianqiHpAudit.step_of(l9, "battler_refresh", [], -1, -1, "other")
	var s9: Dictionary = l9.hp_audit.summary()
	var o9_rows: Array = s9.rows.filter(func(r): return str(r.key) == "battler_refresh")
	_check("live.p21.other_neg_stays_other", o9_rows.size() == 1 and str(o9_rows[0].col) == "other"
		and _near(o9_rows[0].loss, -500.0, 1e-6) and _near(s9.other_abs, 500.0, 1e-6), [o9_rows, s9.other_abs])

	var l9p := XBattleLogic.new()
	l9p.setup(465, s)
	l9p.end_turn_audit = true
	var e9p: XEnemy = l9p.enemies[0]
	var a9p: XActor = l9p.actors[0]
	e9p.hp = float(e9p.mhp) - 5000.0
	var fx9p: Dictionary = XTianqiElementEffects._fx(l9p)
	var un9p: Dictionary = XTianqiElementEffects._unit(fx9p, a9p)
	un9p.dot["parasite"] = XTianqiElementEffects.dot_record(a9p, 1000.0, e9p, 6)
	a9p.state_ids.append(int(XTianqiElementEffects.KEY_STATE["parasite"]))
	l9p.end_turn()
	var s9p: Dictionary = l9p.hp_audit.summary()
	var ph_rows: Array = s9p.rows.filter(func(r): return str(r.key) == "elem:parasite_heal")
	var br_rows: Array = s9p.rows.filter(func(r): return str(r.key) == "battler_refresh")
	_check("live.p21.actor_parasite_heal_not_battler_refresh", ph_rows.size() == 1 and str(ph_rows[0].col) == "boss_heal"
		and br_rows.is_empty() and _near(s9p.other_abs, 0.0, 1e-6) and int(s9p.recon_bad) == 0, s9p.rows)

	# 10. 【T538 核 P3-2】隐藏敌人在第 1 回合现身不计入 open_present（不混入 open_anchor）
	var l10 := XBattleLogic.new()
	l10.setup(4, s)
	l10.end_turn_audit = true
	if l10.enemies.size() >= 2:
		l10.enemies[1].hidden = true
	l10.start_turn()  # turn 0 sync（enemies[0] open_present=true，enemies[1] hidden 跳过）→ turn=1
	if l10.enemies.size() >= 2:
		l10.enemies[1].hidden = false
		XTianqiHpAudit.sync_of(l10, "appear_t1")
	var s10: Dictionary = l10.hp_audit.summary()
	var ok10: bool = s10.units.size() >= 1 and bool(s10.units[0].open_present)
	if l10.enemies.size() >= 2:
		ok10 = ok10 and s10.units.size() >= 2 and not bool(s10.units[1].open_present) and int(s10.units[1].first_turn) == 1
	_check("live.p32.open_present_excludes_turn1_appear", ok10, s10.units)


# ---------------- 四、零改动 ----------------
## 小o R2 P1-3 反例：普通敌人开场最大生命 m0 先进审计；measure_hp_mult 抬到 8 倍后走真实 _try_apply 挂灼烧；跳前回落到 1 倍再回合末。
## 例一：原始每跳恰等于开场上限 floor(m0×5%)、低于挂上时上限 → 未封顶 free／CONST（旧逻辑碰上开场 m0 错标 capped）。
## 例二：挂上时原始每跳远超上限、被截到 floor(m1×5%) → capped／FOLLOW、mhp_lock＝m1（旧逻辑没见过 m1 错标 free）。
## 另：原始每跳恰等于上限记 tie、缺封顶依据的旧记录记 unknown，两者都 PENDING。
func _elem_lock_case(s: XState, raw_mode: String) -> Dictionary:
	var prev := XEnemy.measure_hp_mult
	XEnemy.measure_hp_mult = 1.0
	var l := XBattleLogic.new()
	l.setup(2, s)
	l.end_turn_audit = true
	var e: XEnemy = l.enemies[0]
	XTianqiHpAudit.sync_of(l, "t538_r2_open")
	var rate := float(XTianqiElementEffects._rules().get("dot_tick_cap", 0.05))
	var m0 := float(e.mhp)
	var cap0 := floorf(m0 * rate)
	XEnemy.measure_hp_mult = 8.0
	var m1 := float(e.mhp)
	var cap1 := floorf(m1 * rate)
	var fx: Dictionary = XTianqiElementEffects._fx(l)
	var tape := []
	for i in 16:
		tape.append({"kind": "float", "value": 0.0})
	fx.stream = XRandomStream.scripted(tape)
	var value := float(XTianqiElementEffects._spec(2).get("value", 0.0))
	var boost := float(XTianqiElementEffects._boost(e, 2))
	var base_hp := (cap0 + 0.5) / value if raw_mode == "open_cap" else m1
	XTianqiElementEffects._try_apply(l, l.actors[0], e, 2, base_hp, {})
	var applied: bool = e.state_ids.has(XTianqiElementEffects.ST_BURN)
	var rec: Dictionary = (XTianqiElementEffects._unit(fx, e).dot as Dictionary).get("burn", {}).duplicate()
	rec.erase("src")
	XEnemy.measure_hp_mult = 1.0
	l.end_turn()
	XEnemy.measure_hp_mult = prev
	var rows: Array = l.hp_audit.summary().rows.filter(func(r): return str(r.key).begins_with("elem:"))
	return {"applied": applied, "m0": m0, "m1": m1, "cap0": cap0, "cap1": cap1, "boost": boost, "rec": rec, "rows": rows,
		"recon_bad": int(l.hp_audit.summary().recon_bad)}


func _elem_lock_cases(s: XState) -> void:
	var c1 := _elem_lock_case(s, "open_cap")
	var r1: Array = c1.rows
	_check("live.r2p13.raw_eq_open_cap_is_free_const", bool(c1.applied) and _near(float(c1.rec.get("raw", -1.0)), float(c1.cap0), 1e-6)
		and float(c1.cap1) > float(c1.cap0) and not bool(c1.rec.get("capped", true)) and r1.size() == 1
		and str(r1[0].key) == "elem:burn" and str(r1[0].tag) == A.CONST and str(r1[0].branch) == "free"
		and _near(float(r1[0].get("mhp_lock", -1.0)), float(c1.m1), 1e-6) and int(c1.recon_bad) == 0, c1)
	var c2 := _elem_lock_case(s, "big")
	var r2: Array = c2.rows
	_check("live.r2p13.capped_at_raised_mhp_is_follow", bool(c2.applied) and float(c2.rec.get("raw", 0.0)) > float(c2.cap1)
		and _near(float(c2.rec.get("tick", -1.0)), float(c2.cap1), 1e-6) and r2.size() == 1
		and str(r2[0].key) == "elem:burn" and str(r2[0].tag) == A.FOLLOW and str(r2[0].branch) == "capped"
		and _near(float(r2[0].get("mhp_lock", -1.0)), float(c2.m1), 1e-6) and _near(float(r2[0].loss), float(c2.cap1), 1e-6)
		and int(c2.recon_bad) == 0, c2)
	# 原始每跳恰等于上限（tie）与缺封顶依据的旧记录（unknown）：都 PENDING，不猜
	for mode in ["tie", "unknown"]:
		var l := XBattleLogic.new()
		l.setup(2, s)
		l.end_turn_audit = true
		var e: XEnemy = l.enemies[0]
		var cap := floorf(float(e.mhp) * float(XTianqiElementEffects._rules().get("dot_tick_cap", 0.05)))
		var un: Dictionary = XTianqiElementEffects._unit(XTianqiElementEffects._fx(l), e)
		if mode == "tie":
			un.dot["burn"] = XTianqiElementEffects.dot_record(e, cap, l.actors[0], 2)
		else:
			un.dot["burn"] = {"tick": 500.0, "src": l.actors[0], "elem": 2}
		_add_states(e, [int(XTianqiElementEffects.KEY_STATE["burn"])])
		l.end_turn()
		var rs: Array = l.hp_audit.summary().rows.filter(func(r): return str(r.key).begins_with("elem:"))
		_check("live.r2p13.%s_is_pending" % mode, rs.size() == 1 and str(rs[0].tag) == A.PENDING and str(rs[0].branch) == mode
			and int(l.hp_audit.summary().recon_bad) == 0, rs)


func _battle_hp(tianqi: bool, audit: bool, troop: int) -> Array:
	seed(538)
	var s := _state(tianqi)  # 每一遍新建存档：同一份存档连打两遍，世界流已经往前走了，不可比
	s.random_master = XRandomStream.hex64(538)  # 钉住随机母种子（同 xiyou_determinism），两遍同一份流
	var l := XBattleLogic.new()
	l.setup(troop, s)
	l.end_turn_audit = audit
	for b in l.actors + l.enemies:
		b.tp = 0.0  # 天启篇开场 TP 每遍不同（不开记账、连打两遍关着的也不同，见 control 断言），与记账无关，先归 0 再比
	var e: XEnemy = l.enemies[0]
	_add_states(e, BURN5)
	l.act(l.actors[0], XDB.skill_for(l.actors[0], 1), e)
	l.end_turn()
	var out := [l.hp_audit == null]
	for b in l.actors + l.enemies:
		out.append([b.hp, b.mp, b.tp])
	return out


func _zero_change() -> void:
	var off := _battle_hp(true, false, 465)
	var on := _battle_hp(true, true, 465)
	_check("zero.tianqi.off_no_audit_object", bool(off[0]) and not bool(on[0]), [off[0], on[0]])
	_check("zero.tianqi.on_eq_off", off.slice(1) == on.slice(1), [off, on])
	var off2 := _battle_hp(true, false, 465)
	_check("zero.tianqi.control_off_eq_off", off.slice(1) == off2.slice(1), [off, off2])
	var xoff := _battle_hp(false, false, 4)
	var xon := _battle_hp(false, true, 4)
	_check("zero.xiyou.off_no_audit_object", bool(xoff[0]), xoff[0])
	_check("zero.xiyou.on_eq_off", xoff.slice(1) == xon.slice(1), [xoff, xon])


# ---------------- 五、固定减伤跳过（T530 开关）不读 RESIST_TABLE ----------------
func _resist(s: XState) -> void:
	XState.current = s
	var l := XBattleLogic.new()
	l.setup(465, s)
	var e: XEnemy = l.enemies[0]
	var a: XBattler = l.actors[0]
	e.param_mark_dirty()
	var hr: Dictionary = e.passive_cache().get("harmRe", {})
	var v := float(hr.values().max()) if not hr.is_empty() else 0.0
	_check("resist.table_still_in_cache", v > 0.0, hr)
	var frame := {"flatMitigationAdd": {}, "flatMitigationRate": 1.0}
	var prev := XTianqiLedger.NO_ENEMY_FLAT_MIT
	XTianqiLedger.NO_ENEMY_FLAT_MIT = true
	var on := XDamage._flat_mitigation(a, e, int(hr.keys()[0]) if not hr.is_empty() else 1, frame)
	XTianqiLedger.NO_ENEMY_FLAT_MIT = false
	var off := XDamage._flat_mitigation(a, e, int(hr.keys()[0]) if not hr.is_empty() else 1, frame)
	XTianqiLedger.NO_ENEMY_FLAT_MIT = prev
	_check("resist.skipped_when_on", is_zero_approx(on), on)
	_check("resist.back_when_off", off > 0.0, off)


func _run() -> void:
	XTianqiJinran.ENABLED = false  # 冻结既有 HP 审计的输入，避免器灵回 TP 改变对照快照
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	seed(20261128)
	var was_cap := XTianqiCombat.BOSS_NEG_HRG_CAP
	var was_strip := XGuardianRework.STRIP
	XTianqiCombat.BOSS_NEG_HRG_CAP = true
	XGuardianRework.STRIP = true
	_tools()
	_regen_cases()
	var s := _state(true)
	_live(s)
	_zero_change()
	_resist(_state(true))
	XTianqiCombat.BOSS_NEG_HRG_CAP = was_cap
	XGuardianRework.STRIP = was_strip
	XEnemy.force_roll = -1.0
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
