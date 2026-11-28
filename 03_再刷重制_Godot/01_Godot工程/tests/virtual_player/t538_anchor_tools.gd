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


## 三档拆一个待测入口：samples ＝ [{h: 开场血, a: 这一入口目标回合内的实扣, branch: 分支标签}, …]，第一个是量的那一场。
## 同一入口、同一分支才配对（小o：有没有被上限夹住、夹没夹到 0、固定免伤扣没扣、在血线哪一侧）；前两档拆、其余验共线。
## 返回 {ok, alpha, beta, reason}；reason：too_few／non_finite／branch_mismatch（配不成对）／same_level／not_collinear（不共线）
static func split(samples: Array, tol := 1e-6) -> Dictionary:
	if samples.size() < 3:
		return {"ok": false, "reason": "too_few"}
	var br = samples[0].get("branch", "")
	for s in samples:
		if not _finite(s.get("h")) or not _finite(s.get("a")):
			return {"ok": false, "reason": "non_finite"}
		if s.get("branch", "") != br:
			return {"ok": false, "reason": "branch_mismatch"}
	var h1 := float(samples[0].h)
	var a1 := float(samples[0].a)
	var h2 := float(samples[1].h)
	var a2 := float(samples[1].a)
	if is_equal_approx(h1, h2):
		return {"ok": false, "reason": "same_level"}
	var beta := (a2 - a1) / (h2 - h1)
	var alpha := a1 - beta * h1
	for i in range(2, samples.size()):
		var a3 := float(samples[i].a)
		if absf(alpha + beta * float(samples[i].h) - a3) > tol * maxf(1.0, absf(a3)):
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
## 返回 {known, lo, hi, verdict, stuck}：有一个入口给不出上沿要的那一侧 → 「50% 待判」（hi 为 null），stuck 写明哪个入口卡在哪；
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
	if not (_finite(h_new) and _finite(measured)):
		return false
	var mn := float(levels.min())
	var mx := float(levels.max())
	if h_new >= mn and h_new <= mx:
		return true
	return absf(alpha + beta * h_new - measured) <= tol * maxf(1.0, absf(measured))


## 初始锚：血 ＝ Σ 不跟着血变的净扣 ÷（1 − Σ 跟着变的净比例）。只自动采用分子、分母都 > 0 且有限的解；其余都「没有自动锚」并分开标：
## non_finite（分子或分母非有限）／zero_zero（0 比 0，反推不唯一）／neg_neg（都 < 0：有正根 num/den，但对血量扰动不稳，单列）／
## num_nonpos（分子 ≤ 0：常数部分被固定免伤、按常数回的血吃掉，血标成多少目标回合都到不了）／den_nonpos（比例合计 ≥ 100%）。
static func anchor(num: float, phi: float) -> Dictionary:
	var den := 1.0 - phi
	if not _finite(num) or not _finite(phi) or not is_finite(den):
		return {"ok": false, "kind": "non_finite", "anchor": null}
	if num == 0.0 and den == 0.0:
		return {"ok": false, "kind": "zero_zero", "anchor": null}
	if num < 0.0 and den < 0.0:
		return {"ok": false, "kind": "neg_neg", "anchor": null, "root": num / den}
	if num <= 0.0:
		return {"ok": false, "kind": "num_nonpos", "anchor": null}
	if den <= 0.0:
		return {"ok": false, "kind": "den_nonpos", "anchor": null}
	return {"ok": true, "kind": "ok", "anchor": num / den}
