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
		_check("live.fire.d273_ledger", s2.d273.size() == 1 and bool(s2.d273[0].ledger) and bool(s2.d273[0].ok), s2.d273)
		_check("live.fire.total_le_5pct", h2 - float(e2.hp) <= floorf(float(e2.mhp) * 0.05) + 1e-6 and int(s2.recon_bad) == 0, [h2 - float(e2.hp), e2.mhp])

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

	# 5. 读目标生命的招标待测（action_tag 纯函数）
	_check("tag.reads_bhp_pending", A.action_tag({"damage": {"formula": "b.hp*0.99"}}, u4, 10.0) == A.PENDING)
	_check("tag.reads_bmhp_pending", A.action_tag({"damage": {"formula": "a.atk*4 + b.mhp*0.05"}}, u4, 10.0) == A.PENDING)
	_check("tag.plain_const", A.action_tag({"damage": {"formula": "a.atk*4 - b.def*2"}}, u4, 10.0) == A.CONST)
	_check("tag.enemy_heal_pending", A.action_tag({"damage": {"formula": "a.mat*3"}}, e4, -10.0) == A.PENDING)


# ---------------- 四、零改动 ----------------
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
