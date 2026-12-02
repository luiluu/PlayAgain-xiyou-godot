extends RefCounted
## T538（v0.16 七.1／七.6、配套第四节「待测的怎么拆」「50% 那条线」、附表一「新·怪物重标」）：初始锚、三档试测、50% 那条线的工具。
## 纸算 `重制设定/数值测算/t522_边际价值_v0.16.py` 的 split_two_level／ratio_gate_v016／trial_levels_v016／extrap_ok／anchor_solve_v016 移进游戏仓，
## 并照 v0.16 三家复核带进本卡的四条改：
##   【小A P2-23】删掉 nonneg 口子：没拆开的扣血入口一律「50% 待判」，不再许用「0 到实扣 ÷ 开场血」（读当前血的招常数项天然是负的）。
##   【小o P2-17】证不出、非有限的一律待判；当前血混了别的常数的例子（0.14×当前血、先受固定 2,000）与真锚落在两敏感度锚之外的例子进断言。
##   【小o P2-23】初始锚只自动采用分子、分母都大于 0 且有限的解；负/负（有正根但不稳）、0/0、分子或分母非有限、分子不正、分母不正分开标「没有自动锚」。
##   【cc P3-30】回血入口的上沿只用到回血斜率的下沿，下沿取 0 只需证斜率 ≥ 0（slope_nonneg 只对「回」有效）。
## 用法：preload("res://tests/virtual_player/t538_anchor_tools.gd")，全是静态函数。

const WAIT50 := "50% 待判"
const REPORT := "报"
const NO_REPORT := "不报"


static func _finite(x) -> bool:
	return (x is float or x is int) and is_finite(float(x))


static func _is_mixed_branch(br: String) -> bool:
	return br == "mixed" or br.begins_with("mixed|")


## 一档里一个入口的分支标签（小o R2 P2-4：连触发次数一起比）。
## 有逐笔 branches（entries() 产出的都有）：全同记「标签×次数」，不同记「seq:逐笔序列」，两种都带长度；含 mixed 记 mixed。
## 只有 branch、带 n 的记「标签×n」；两样都没有（手写给工具的样本）才只认 branch 本身，由调用方保证可配对。
static func _sample_branch(hit: Dictionary, short: bool) -> String:
	var base := "absent"
	if not hit.is_empty():
		if hit.has("branches") and hit.branches is Array and not (hit.branches as Array).is_empty():
			var brs: Array = hit.branches
			var first_b := str(brs[0])
			var has_mixed := false
			var all_same := true
			var parts := PackedStringArray()
			for b in brs:
				var bs := str(b)
				if _is_mixed_branch(bs):
					has_mixed = true
				if bs != first_b:
					all_same = false
				parts.append(bs)
			if has_mixed:
				base = "mixed"
			elif all_same:
				base = "%s×%d" % [first_b, brs.size()]
			else:
				base = "seq:" + ",".join(parts)
		elif hit.has("n") and not _is_mixed_branch(str(hit.get("branch", ""))):
			base = "%s×%d" % [str(hit.get("branch", "")), int(hit.n)]
		else:
			base = str(hit.get("branch", ""))
	return base + ("|short" if short else "")


## 三档拆一个待测入口：samples ＝ [{h: 开场血, a: 这一入口目标回合内的实扣, branch: 分支标签}, …]，第一个是量的那一场。
## 同一入口、同一分支序列（含触发次数，小o R2 P2-4）才配对（小o：有没有被上限夹住、夹没夹到 0、固定免伤扣没扣、在血线哪一侧）；拒绝笼统 "mixed" 分支，要求全部 h > 0 且两两互异（至少 3 档不同血量，P2-4／P2-5）。
## 返回 {ok, alpha, beta, reason}；reason：too_few／non_finite／non_positive_level／branch_mixed／branch_mismatch／same_level／not_collinear
static func split(samples: Array, tol := 1e-6) -> Dictionary:
	if samples.size() < 3:
		return {"ok": false, "reason": "too_few"}
	var br := str(samples[0].get("branch", ""))
	if _is_mixed_branch(br):
		return {"ok": false, "reason": "branch_mixed"}
	var hs := []
	for s in samples:
		if not _finite(s.get("h")) or not _finite(s.get("a")):
			return {"ok": false, "reason": "non_finite"}
		var hv := float(s.h)
		if hv <= 0.0:
			return {"ok": false, "reason": "non_positive_level"}
		var sb := str(s.get("branch", ""))
		if _is_mixed_branch(sb):
			return {"ok": false, "reason": "branch_mixed"}
		if sb != br:
			return {"ok": false, "reason": "branch_mismatch"}
		hs.append(hv)
	for i in range(hs.size()):
		for j in range(i + 1, hs.size()):
			if is_equal_approx(float(hs[i]), float(hs[j])):
				return {"ok": false, "reason": "same_level"}
	var h1 := float(hs[0])
	var a1 := float(samples[0].a)
	var h2 := float(hs[1])
	var a2 := float(samples[1].a)
	var beta := (a2 - a1) / (h2 - h1)
	var alpha := a1 - beta * h1
	if not (_finite(beta) and _finite(alpha)):
		return {"ok": false, "reason": "non_finite"}
	for i in range(2, samples.size()):
		var a3 := float(samples[i].a)
		var pred := alpha + beta * float(hs[i])
		if not (_finite(pred) and _finite(pred - a3)):
			return {"ok": false, "reason": "non_finite"}
		if absf(pred - a3) > tol * maxf(1.0, absf(a3)):
			return {"ok": false, "reason": "not_collinear", "alpha": alpha, "beta": beta}
	return {"ok": true, "alpha": alpha, "beta": beta, "reason": ""}


## 一个待测入口。kind：「扣」或「回」；total：量的那一场目标回合内的实扣（实回）合计；
## slope：三档拆出来的斜率合计（占开场血的比例，目标回合内合计），没拆开传 null；
## slope_nonneg：只对「回」：回码证出回的量不随开场血变小（β ≥ 0），下沿取 0（cc P3-30）。扣血入口没有这个口子（小A P2-23）。
static func pend(kind: String, total: float, slope = null, slope_nonneg := false, name := "") -> Dictionary:
	assert(kind == "扣" or kind == "回")
	return {"kind": kind, "total": total, "slope": slope, "slope_nonneg": slope_nonneg, "name": name}


## 50% 那条线。known：已标成跟着开场血变的净比例合计（扣是正、回是负）；pending：pend() 的列表；h0：量的那一场这一格的开场锚。
## 净比例下沿 ＝ 已标的 ＋ 扣血下沿 − 回血上沿；上沿 ＝ 已标的 ＋ 扣血上沿 − 回血下沿。
## 返回 {known, lo, hi, verdict, stuck}：有一个入口给不出上沿要的那一侧或结果非有限 → 「50% 待判」（hi 为 null），stuck 写明哪个入口卡在哪；
## 上沿过线 →「报」；否则「不报」。lo 在回血只证了 β ≥ 0 时给不出（null），不影响判。
static func gate(known: float, pending: Array, h0: float, line := 0.5) -> Dictionary:
	var stuck := []
	if not _finite(known) or not _finite(h0) or h0 <= 0.0:
		return {"known": known, "lo": null, "hi": null, "verdict": WAIT50, "stuck": ["输入非有限或开场锚不正"]}
	var lo = known
	var hi = known
	for p in pending:
		var nm := str(p.get("name", "")) if str(p.get("name", "")) != "" else str(p.kind)
		var s = p.get("slope")
		if s != null:
			if not _finite(s):
				stuck.append(nm + "：斜率非有限")
				continue
			if p.kind == "扣":
				lo = lo + float(s) if lo != null else null
				hi = hi + float(s) if hi != null else null
			else:
				lo = lo - float(s) if lo != null else null
				hi = hi - float(s) if hi != null else null
		elif p.kind == "回" and bool(p.get("slope_nonneg", false)):
			lo = null            # 回血上沿没证，下沿给不出
		elif p.kind == "扣":
			stuck.append(nm + "：扣血入口没拆开（没有可证范围）")
		else:
			stuck.append(nm + "：回血入口没拆开、也没证斜率 ≥ 0")
	if not stuck.is_empty():
		return {"known": known, "lo": null, "hi": null, "verdict": WAIT50, "stuck": stuck}
	if not _finite(hi) or (lo != null and not _finite(lo)):
		return {"known": known, "lo": null, "hi": null, "verdict": WAIT50, "stuck": ["斜率合计溢出非有限"]}
	return {"known": known, "lo": lo, "hi": hi, "verdict": REPORT if float(hi) > line else NO_REPORT, "stuck": []}


## 两档试测的血量（加上量的那一场一共三档）。候选（待测的全当常数、全当比例解出来的两个数）只当试测血量、不当边界：
## 只取正且有限的；不到量的那一场一半、超过两倍的不取；两档之间、和量的那一场之间至少差一成；不够两档拿 fallback 倍数补（起点值，没拿哪一层试过）。
static func trial_levels(h0: float, cands: Array, gap := 0.10, lo := 0.5, hi := 2.0, fallback := [0.75, 1.25, 0.6, 1.6]) -> Array:
	var out := []
	var pool := cands.duplicate()
	for f in fallback:
		pool.append(h0 * float(f))
	for x in pool:
		if out.size() == 2:
			break
		if not _finite(x) or float(x) <= 0.0 or float(x) < lo * h0 or float(x) > hi * h0:
			continue
		var okg := true
		for y in [h0] + out:
			if maxf(float(x), float(y)) / minf(float(x), float(y)) < 1.0 + gap - 1e-12:
				okg = false
				break
		if okg:
			out.append(float(x))
	return out


## 锚落在三档范围以外：拿它当第四档再量一下，和直线对得上才用，对不上退回待测
static func extrap_ok(levels: Array, alpha: float, beta: float, h_new: float, measured: float, tol := 1e-6) -> bool:
	if levels.is_empty() or not (_finite(alpha) and _finite(beta) and _finite(h_new) and _finite(measured)):
		return false
	for lv in levels:
		if not _finite(lv):
			return false
	var mn := float(levels.min())
	var mx := float(levels.max())
	if h_new >= mn and h_new <= mx:
		return true
	var pred := alpha + beta * h_new
	if not (_finite(pred) and _finite(pred - measured)):
		return false
	return absf(pred - measured) <= tol * maxf(1.0, absf(measured))


## 初始锚：血 ＝ Σ 不跟着血变的净扣 ÷（1 − Σ 跟着变的净比例）。只自动采用分子、分母都 > 0 且有限的解；其余都「没有自动锚」并分开标：
## non_finite（分子、分母或商非有限）／zero_zero（0 比 0，反推不唯一）／neg_neg（都 < 0：有正根 num/den，但对血量扰动不稳，单列）／
## num_nonpos（分子 ≤ 0：常数部分被固定免伤、按常数回的血吃掉，血标成多少目标回合都到不了）／den_nonpos（比例合计 ≥ 100%）。
static func anchor(num: float, phi: float) -> Dictionary:
	var den := 1.0 - phi
	if not _finite(num) or not _finite(phi) or not _finite(den):
		return {"ok": false, "kind": "non_finite", "anchor": null}
	if num == 0.0 and den == 0.0:
		return {"ok": false, "kind": "zero_zero", "anchor": null}
	if num < 0.0 and den < 0.0:
		var root := num / den
		if not _finite(root):
			return {"ok": false, "kind": "non_finite", "anchor": null}
		return {"ok": false, "kind": "neg_neg", "anchor": null, "root": root}
	if num <= 0.0:
		return {"ok": false, "kind": "num_nonpos", "anchor": null}
	if den <= 0.0:
		return {"ok": false, "kind": "den_nonpos", "anchor": null}
	var res := num / den
	if not _finite(res):
		return {"ok": false, "kind": "non_finite", "anchor": null}
	return {"ok": true, "kind": "ok", "anchor": res}


## 实打短于目标回合时的末段外推（配套第四节 L410，P2-4）：
## played_turns >= target_turns 时直接按 XTianqiHpAudit.entries(sum, target_turns) 截取；
## played_turns < target_turns 时，用末段最多 tail_window 个回合的每回合均值外推补齐缺失回合，并标明 extrapolated = true。
static func extrapolate_entries(sum: Dictionary, played_turns: int, target_turns: int, tail_window := 3) -> Dictionary:
	var T := played_turns if target_turns <= 0 else target_turns
	var base: Array = XTianqiHpAudit.entries(sum, mini(played_turns, T) if target_turns > 0 else played_turns)
	if target_turns <= 0 or played_turns >= target_turns:
		return {"entries": base, "extrapolated": false, "played_turns": played_turns, "target_turns": T, "missing_turns": 0, "tail_window": 0}
	var w := mini(maxi(1, tail_window), maxi(1, played_turns))
	var from_turn := maxi(1, played_turns - w + 1)
	var tail := {}
	for r in sum.get("rows", []):
		var rt := int(r.turn)
		if rt < from_turn or rt > played_turns or str(r.col) == "other":
			continue
		var k := "%s|%s|%s" % [r.col, r.key, r.tag]
		tail[k] = float(tail.get(k, 0.0)) + float(r.loss)
	var missing := target_turns - played_turns
	var out := []
	for e in base:
		var c: Dictionary = (e as Dictionary).duplicate(true)
		var k := "%s|%s|%s" % [c.col, c.key, c.tag]
		var add := float(tail.get(k, 0.0)) / float(w) * float(missing)
		c["loss"] = float(c.loss) + add
		c["extrapolated_add"] = add
		out.append(c)
	return {"entries": out, "extrapolated": true, "played_turns": played_turns, "target_turns": target_turns, "missing_turns": missing, "tail_window": w}


## 三档试测汇总（P2-4）：合并三档全部 PENDING 非零入口并集参与拆分，按目标回合 T 判定短局并算 gate 与 anchor。
static func eval_three_levels(a0: Dictionary, h0: float, T: int, runs: Array, tol := 1e-3) -> Dictionary:
	var union := {}
	var order := []
	for run in runs:
		for x in (run.rec.get("hp_audit", {}).get("entries", []) as Array):
			if str(x.tag) == XTianqiHpAudit.PENDING and float(x.loss) != 0.0:
				var eid := "%s|%s" % [x.col, x.key]
				if not union.has(eid):
					union[eid] = {"col": str(x.col), "key": str(x.key), "tag": str(x.tag), "heal": float(x.loss) < 0.0, "base_loss": 0.0}
					order.append(eid)
	for x in (a0.get("entries", []) as Array):
		var eid := "%s|%s" % [x.col, x.key]
		if union.has(eid) and str(x.tag) == XTianqiHpAudit.PENDING:
			union[eid]["base_loss"] = float(x.loss)
			if float(x.loss) != 0.0:
				union[eid]["heal"] = float(x.loss) < 0.0
	var splits := []
	var pend_list := []
	var num := float(a0.get("const_num", 0.0))
	var phi := float(a0.get("known_phi", 0.0))
	var actual_levels := []
	for run in runs:
		actual_levels.append(float(run.h))
	for eid in order:
		var meta: Dictionary = union[eid]
		var heal := bool(meta.heal)
		var samples := []
		for run in runs:
			var hit := {}
			for x in (run.rec.get("hp_audit", {}).get("entries", []) as Array):
				if str(x.col) == str(meta.col) and str(x.key) == str(meta.key) and str(x.tag) == str(meta.tag):
					hit = x
			var short := T > 0 and int(run.rec.get("turns", 0)) < T
			samples.append({"h": float(run.h), "a": absf(float(hit.get("loss", 0.0))),
				"branch": _sample_branch(hit, short),
				"branches": (hit.get("branches", []) as Array).duplicate() if hit.get("branches") is Array else []})
		var sp := split(samples, tol)
		splits.append({"entry": eid, "col": meta.col, "key": meta.key, "heal": heal, "base_loss": float(meta.base_loss), "samples": samples, "split": sp})
		pend_list.append(pend("回" if heal else "扣", absf(float(meta.base_loss)), float(sp.beta) if sp.ok else null, false, eid))
		if sp.ok:
			num += -float(sp.alpha) if heal else float(sp.alpha)
			phi += -float(sp.beta) if heal else float(sp.beta)
	var g := gate(float(a0.get("known_phi", 0.0)), pend_list, maxf(1.0, h0))
	var an := anchor(num, phi) if g.verdict != WAIT50 else {"ok": false, "kind": "wait50", "anchor": null}
	return {"levels": actual_levels, "entries": splits, "gate": g, "anchor": an, "fourth": {},
		"known_phi": float(a0.get("known_phi", 0.0)), "const_num": float(a0.get("const_num", 0.0))}


## 第四档外推验收（配套第四节 L426，P2-4）：
## 使用第四档实际开场血 r4.hp_audit.open_anchor 校验 extrap_ok，并检查第四档是否提前打完、分支是否一致、是否冒出新 PENDING 入口；
## 任意一项失败即将对应入口退回待测，gate 退回「50% 待判」，anchor 退回无自动锚。
static func apply_fourth_level(res: Dictionary, h0: float, T: int, r4: Dictionary, tol := 1e-3) -> Dictionary:
	var an0: Dictionary = res.get("anchor", {})
	var h_target := float(an0.get("anchor", 0.0))
	var h4 := float(r4.get("hp_audit", {}).get("open_anchor", h_target))
	var turns4 := int(r4.get("turns", 0))
	var short4 := T > 0 and turns4 < T
	var bad_h4 := not _finite(h4) or h4 <= 0.0
	var levels: Array = res.get("levels", [])
	var r4_entries: Array = r4.get("hp_audit", {}).get("entries", [])
	var checks := []
	var failed := {}
	var known_eids := {}
	for x in (res.get("entries", []) as Array):
		known_eids[str(x.entry)] = true
		if not bool(x.split.get("ok", false)):
			continue
		var hit := {}
		for y in r4_entries:
			if "%s|%s" % [y.col, y.key] == str(x.entry) and str(y.tag) == XTianqiHpAudit.PENDING:
				hit = y
		var m := absf(float(hit.get("loss", 0.0)))
		var br4 := _sample_branch(hit, short4)
		var base_br := str(x.samples[0].branch) if not (x.samples as Array).is_empty() else ""
		var reason := ""
		var ok_i := true
		if short4:
			ok_i = false
			reason = "short"
		elif _is_mixed_branch(br4) or _is_mixed_branch(base_br):
			ok_i = false
			reason = "branch_mixed"
		elif br4 != base_br:
			ok_i = false
			reason = "branch_mismatch"
		elif bad_h4 or not extrap_ok(levels, float(x.split.alpha), float(x.split.beta), h4, m, tol):
			ok_i = false
			reason = "extrap_mismatch"
		checks.append({"entry": x.entry, "ok": ok_i, "reason": reason, "measured": m, "branch": br4})
		if not ok_i:
			failed[str(x.entry)] = reason
	var extra_pends := []
	for y in r4_entries:
		if str(y.tag) == XTianqiHpAudit.PENDING and float(y.loss) != 0.0:
			var eid := "%s|%s" % [y.col, y.key]
			if not known_eids.has(eid):
				failed[eid] = "new_pending_in_fourth"
				checks.append({"entry": eid, "ok": false, "reason": "new_pending_in_fourth", "measured": absf(float(y.loss)), "branch": _sample_branch(y, short4)})
				extra_pends.append(pend("回" if float(y.loss) < 0.0 else "扣", absf(float(y.loss)), null, false, eid))
	if short4:
		checks.append({"entry": "__whole__", "ok": false, "reason": "short", "measured": float(turns4), "branch": "short"})
	if bad_h4:
		checks.append({"entry": "__whole__", "ok": false, "reason": "non_positive_level", "measured": h4, "branch": ""})
	var whole_ok := (not short4) and (not bad_h4) and failed.is_empty()
	var whole_reason := "" if whole_ok else ("short" if short4 else ("non_positive_level" if bad_h4 else "check_failed"))
	res["fourth"] = {"h": h4, "h_target": h_target, "turns": turns4, "target_turns": T, "short": short4, "ok": whole_ok, "reason": whole_reason, "checks": checks}
	if not whole_ok:
		var new_pend := []
		for x in (res.get("entries", []) as Array):
			var eid := str(x.entry)
			var heal := bool(x.get("heal", false))
			var sp: Dictionary = x.split
			if failed.has(eid):
				sp = sp.duplicate()
				sp["ok"] = false
				sp["reason"] = "fourth_" + str(failed[eid])
				sp["fourth_rejected"] = true
				x["split"] = sp
			new_pend.append(pend("回" if heal else "扣", absf(float(x.get("base_loss", 0.0))), float(sp.beta) if bool(sp.get("ok", false)) else null, false, eid))
		new_pend.append_array(extra_pends)
		var g4 := gate(float(res.get("known_phi", 0.0)), new_pend, maxf(1.0, h0))
		if str(g4.verdict) != WAIT50:
			g4["verdict"] = WAIT50
			g4["hi"] = null
			var st_arr: Array = (g4.get("stuck", []) as Array).duplicate()
			st_arr.append("第四档提前打完（%d < 目标 %d 回合）" % [turns4, T] if short4 else "第四档开场血非正或非有限")
			g4["stuck"] = st_arr
		res["gate"] = g4
		res["anchor"] = {"ok": false, "kind": "wait50", "anchor": null, "rejected_anchor": h_target, "reason": "fourth_" + whole_reason}
	return res
