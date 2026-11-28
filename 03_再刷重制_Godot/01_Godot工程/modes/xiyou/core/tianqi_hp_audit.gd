class_name XTianqiHpAudit
extends RefCounted
## T538（v0.16 七.6／配套第四节「回合末掉血怎么记」／附表一「新·怪物重标」）：怪物重标用的逐状态、逐只敌人掉血记账。
## 只在 XBattleLogic.end_turn_audit 为真时由战斗逻辑创建、调用（虚拟玩家量数开；正常战斗、西游档 end_turn_audit 恒假，这里一行都不跑）。
##
## 四栏都记**实际掉的血**（这一笔前后这只敌人自己的血差，不用弹字、不用预算花掉的数）：
##   action      行动里打的（act 前后的血差；招 × 目标一行）
##   in_budget   5% 预算内的回合末掉血（负再生的净写回、balance_table.combat_rules.boss_neg_hrg_cap_extdot_states 里的状态）
##   out_budget  预算外的回合末掉血（疫、叠毒、元素效果灼烧和寄生的跳伤、不在表里的持续伤害状态、各回合末包装扣的血）
##   boss_heal   首领回的血（正的净写回、持续回血状态、回血招、寄生回血；记回上去的量，正数）
## 另有诊断栏 other：哪一步都认不出的血差（刷新时夹血、事件里改血、状态到期这类），不是 0 就要查。
## 每回合（close_turn）逐只对总账：四栏 ＋ other 相加 ＝ 这只敌人回合前后的血差。
## 再生这一步只记一次净写回（负的进 in_budget，正的进 boss_heal，是 0 两栏都记 0）；正负两侧估值、封顶夹掉、取整、护盾、满血溢出、
## 减疗等折掉的只进这一行的 diag，不进四栏（配套第四节五个用例）。
## 每一行另标「跟不跟开场血变」（FOLLOW／CONST／PENDING）：标记和四栏是两件事；拿不准的一律 PENDING，交 XTianqiAnchorTools 三档试测或记「50% 待判」。
## 每只敌人留开场最大生命（第一次见到时）、每次结算时的最大生命（行的 mhp_at）、挂上锁值那一刻的最大生命（元素跳伤行的 mhp_lock）。

const COLS := ["action", "in_budget", "out_budget", "boss_heal"]
const FOLLOW := "follow"    # 跟着开场血变（进分母）
const CONST := "const"      # 不跟着变（进分子）
const PENDING := "pending"  # 待测
## 叠毒（864）：状态脚本按来源能力和层数算（配套表：不跟着变）
const CONST_STATE_SCRIPTS := [864]

var units := {}       # XEnemy -> {idx, id, name, open_mhp, mhp_peak, first_turn, last_hp, turn_hp, mhp_seen}
var rows: Array = []
var recon: Array = []
var d273: Array = []
var _act_depth := 0
var _act_info := {}


func _unit(logic, e) -> Dictionary:
	if not units.has(e):
		units[e] = {"idx": units.size(), "id": int(e.enemy_id), "name": str(e.display_name()), "open_mhp": float(e.mhp),
			"mhp_peak": float(e.mhp), "first_turn": int(logic.turn), "last_hp": float(e.hp), "turn_hp": float(e.hp), "mhp_seen": [float(e.mhp)]}
	var u: Dictionary = units[e]
	var m := float(e.mhp)
	if m > float(u.mhp_peak):
		u.mhp_peak = m
	if not (u.mhp_seen as Array).has(m):
		(u.mhp_seen as Array).append(m)
	return u


func _row(logic, e, col: String, key: String, loss: float, tag: String, extra := {}) -> Dictionary:
	var u := _unit(logic, e)
	var r := {"turn": int(logic.turn), "enemy": int(u.idx), "col": col, "key": key, "loss": loss, "tag": tag, "mhp_at": float(e.mhp)}
	r.merge(extra, true)
	rows.append(r)
	return r


## 一笔血差按正负入栏：掉血进 col，回血进 boss_heal（loss 照旧带符号：掉为正、回为负）
func _signed(logic, e, col: String, key: String, loss: float, tag: String, extra := {}) -> void:
	if loss == 0.0:
		return
	_row(logic, e, col if loss > 0.0 else "boss_heal", key, loss, tag, extra)


## 进任何一步之前：哪只敌人的血和上次记到的不一样，差额记 other（untracked）
func sync(logic, where := "") -> void:
	for e in logic.enemies:
		var u := _unit(logic, e)
		var d := float(u.last_hp) - float(e.hp)
		if d != 0.0:
			_row(logic, e, "other", "untracked:" + where if where != "" else "untracked", d, PENDING)
		u.last_hp = float(e.hp)


func begin_act(logic, user, skill) -> void:
	if _act_depth == 0:
		sync(logic, "before_act")  # 上一次记账之后、这一次行动之前：敌群事件、回合开始效果等
		_act_info = {"user": user, "skill": skill}
	_act_depth += 1


func end_act(logic, logs: Array) -> void:
	_act_depth -= 1
	if _act_depth > 0:
		return
	var user = _act_info.get("user")
	var sk := _skill_dict(user, _act_info.get("skill"))
	var sid := int(sk.get("id", 0))
	var popup := {}
	for l in logs:
		if l is Dictionary and str(l.get("type", "")) == "hit" and l.get("target") is XEnemy:
			popup[l.target] = float(popup.get(l.target, 0.0)) + float(l.get("hp", 0.0))
	for e in logic.enemies:
		var u := _unit(logic, e)
		var loss := float(u.last_hp) - float(e.hp)
		u.last_hp = float(e.hp)
		if loss == 0.0:
			continue
		var side := "actor" if user is XActor else "enemy"
		var pp := float(popup.get(e, 0.0))
		var br := "dead" if e.is_dead() else ("overflow" if loss > 0.0 and pp > loss + 0.5 else "plain")  # 三档配对用的分支：打死、弹字比实扣大（护盾、溢出）、普通
		_signed(logic, e, "action", "skill:%d" % sid, loss, action_tag(sk, user, loss), {"side": side, "popup": pp, "branch": br})


static func _skill_dict(user, skill) -> Dictionary:
	if skill is Dictionary:
		return skill
	if skill is int and user != null:
		return XDB.skill_for(user, int(skill))
	return {}


## 行动里打的按入口标（配套第四节「行动里打的按入口标」）：公式不读目标生命 → 不跟着变；读目标生命（b.hp／b.mhp）的一律待测
## （小A P2-23：读当前血的，当前血可能早被别的常数压低，常数项会是负的；整笔固定比例的也要三档试测证出来才算跟着变）。
## 敌人的回血招：读生命的、守层者按自己能力值回的，都跟新血走，但拆不开常数，标待测；我方行动让敌人回的血（吸取、元素吸收）不跟着变。
static func action_tag(sk: Dictionary, user, loss: float) -> String:
	var f := str((sk.get("damage", {}) as Dictionary).get("formula", "")) if sk.get("damage") is Dictionary else ""
	var reads_hp := RegEx.create_from_string("\\bb\\.(hp|mhp)\\b").search(f) != null
	if loss < 0.0:
		return CONST if user is XActor else PENDING
	if user is XActor:
		return PENDING if reads_hp else CONST
	return PENDING


## 回合末的一步：先按日志里每一条（目标是敌人、带 views）逐条算实扣，剩下没被日志认领的血差按这一步的 key 记一行。
## elem_from：这一步里元素效果跳伤（灼烧、寄生）日志开始的下标（-1＝没有）。default_col：认不出来源时进哪一栏。
func step(logic, key: String, logs: Array = [], from := -1, elem_from := -1, default_col := "out_budget") -> void:
	var cursor := {}
	var capped := XTianqiCombat.extdot_capped_states()
	var elem_seen := {}
	if from >= 0:
		for i in range(from, logs.size()):
			var l = logs[i]
			if not (l is Dictionary) or not (l.get("target") is XEnemy) or not (l.get("views") is Dictionary):
				continue
			var e: XEnemy = l.target
			if not (l.views as Dictionary).has(e):
				continue
			var u := _unit(logic, e)
			var prev := float(cursor.get(e, u.last_hp))
			var now := float((l.views[e] as Dictionary).get("hp", prev))
			cursor[e] = now
			var loss := prev - now
			if loss == 0.0:
				continue
			var extra := {"popup": float(l.get("hp", 0.0)), "step": key}
			if l.has("state"):
				var st := int(l.state)
				var in_b: bool = loss > 0.0 and capped.any(func(x): return int(x) == st)
				var tag := FOLLOW if in_b else (CONST if CONST_STATE_SCRIPTS.has(st) else PENDING)
				_signed(logic, e, "in_budget" if in_b else "out_budget", "state:%d" % st, loss, tag, extra)
			elif elem_from >= 0 and i >= elem_from:
				if loss < 0.0:
					_row(logic, e, "boss_heal", "elem:parasite_heal", loss, CONST, extra)
				else:
					var n := int(elem_seen.get(e, 0))
					elem_seen[e] = n + 1
					var lk := _elem_lock(logic, e, n)
					extra.merge(lk, true)
					extra["branch"] = "capped" if bool(lk.get("capped", false)) else "free"
					_row(logic, e, "out_budget", "elem:" + str(lk.get("elem_key", "dot")), loss, FOLLOW if bool(lk.get("capped", false)) else CONST, extra)
			else:
				_signed(logic, e, default_col, key, loss, PENDING, extra)
	for e in logic.enemies:
		var u := _unit(logic, e)
		var prev := float(cursor.get(e, u.last_hp))
		var rest := prev - float(e.hp)
		u.last_hp = float(e.hp)
		if rest != 0.0:
			_signed(logic, e, default_col, key, rest, PENDING, {"step": key, "unlogged": true})


## 元素效果跳伤：第 n 条跳伤对应这只敌人身上第 n 个在跳的（先灼烧后寄生，同 tick_dot 的顺序）。
## 挂上时锁的每跳值顶到了「挂上那一刻最大生命 × dot_tick_cap」就跟着变（mhp_lock 是凑得上的那个最大生命），没顶到不跟着变。
func _elem_lock(logic, e, n: int) -> Dictionary:
	var fx: Dictionary = XTianqiElementEffects._fx(logic)
	if fx.is_empty() or not (fx.get("units", {}) as Dictionary).has(e):
		return {}
	var dot: Dictionary = fx.units[e].get("dot", {})
	var live := []
	for k in ["burn", "parasite"]:
		if dot.has(k) and e.state_ids.has(int(XTianqiElementEffects.KEY_STATE[k])):
			live.append(k)
	if n >= live.size():
		return {}
	var k: String = live[n]
	var tick := float(dot[k].get("tick", 0.0))
	var rate := float(XTianqiElementEffects._rules().get("dot_tick_cap", 0.05))
	for m in (_unit(logic, e).mhp_seen as Array):
		if tick > 0.0 and is_equal_approx(tick, floorf(float(m) * rate)):
			return {"elem_key": k, "tick": tick, "capped": true, "mhp_lock": float(m)}
	return {"elem_key": k, "tick": tick, "capped": false}


## 再生之前：记两侧估值要用的数（只读）
func regen_pre(logic, b) -> Dictionary:
	_unit(logic, b)
	var parts: Dictionary = b.regen_audit_parts(XAlienBattle.prayer_regen_block(b)) if b.has_method("regen_audit_parts") else {}
	return {"parts": parts, "mhp": float(b.mhp), "hp": float(b.hp), "shield": XShieldLedger.total(b),
		"ledger": b.has_meta(XTianqiCombat.META_DOT_USED), "used": XTianqiCombat.dot_budget_used(b)}


## 再生之后：只记一次净写回，诊断列另记
func regen_post(logic, b, pre: Dictionary, logs: Array, from: int) -> void:
	var u := _unit(logic, b)
	var net := float(u.last_hp) - float(b.hp)  # 掉为正
	u.last_hp = float(b.hp)
	var shown := 0.0
	for i in range(from, logs.size()):
		var l = logs[i]
		if l is Dictionary and l.get("target") == b and str(l.get("type", "")) == "regen" and not l.has("state"):
			shown += -float(l.get("hp", 0.0))  # 正＝回
	var diag := regen_diag(pre, -net, shown, XShieldLedger.total(b))
	var br := "capped" if float(diag.cap_clipped) > 0.5 else "free"
	var first := true
	for c in regen_cols(net):
		_row(logic, b, c[0], "regen", c[1], FOLLOW, {"diag": diag, "step": "regen", "branch": br} if first else {"step": "regen", "branch": br})
		first = false
	_check_d273(logic, b, pre, net)


## 再生净写回入栏（配套第四节）：净掉血进预算内，净回血进首领回的血，是 0 两栏都记 0。net：掉为正
static func regen_cols(net: float) -> Array:
	if net > 0.0:
		return [["in_budget", net]]
	if net < 0.0:
		return [["boss_heal", net]]
	return [["in_budget", 0.0], ["boss_heal", 0.0]]


## 再生诊断列（纯函数，五个用例直接喂它）。pre：regen_pre 的结果；actual：实际净变动（正＝回）；shown：弹字合计（正＝回）；shield_after：之后的护盾
static func regen_diag(pre: Dictionary, actual: float, shown: float, shield_after: float) -> Dictionary:
	var p: Dictionary = pre.get("parts", {})
	var mhp := float(pre.get("mhp", 0.0))
	var rec := float(p.get("rec", 1.0))
	var pos_est := mhp * float(p.get("pos", 0.0)) * rec
	var neg_raw := mhp * float(p.get("neg_raw", 0.0)) * rec
	var neg_eff := mhp * float(p.get("neg_eff", 0.0)) * rec
	var formula := floorf(mhp * (float(p.get("pos", 0.0)) + float(p.get("neg_eff", 0.0))) * rec)
	var d := {"pos_est": pos_est, "neg_raw_est": neg_raw, "neg_capped_est": neg_eff, "cap_clipped": absf(neg_raw) - absf(neg_eff),
		"formula": formula, "rounding": pos_est + neg_eff - formula, "shown": shown, "actual": actual,
		"shield_absorbed": maxf(0.0, float(pre.get("shield", 0.0)) - shield_after), "ledger": bool(pre.get("ledger", false)), "used": float(pre.get("used", 0.0))}
	if formula > 0.0:
		d["reduced"] = maxf(0.0, formula - shown)        # 减疗、烙印、心魔等折掉的
		d["overflow"] = maxf(0.0, shown - actual)        # 满血溢出
	elif formula < 0.0:
		d["reduced"] = maxf(0.0, shown - formula - float(d.shield_absorbed))  # 导入角色那一支、饥荒等折掉的（不含护盾）
		d["overflow"] = maxf(0.0, actual - shown)        # 剩 1 点夹掉的
	return d


## D273 两种断言（配套第四节表）：账本有记录 → 表内状态扣的 ＋ 再生净扣 ≤ ⌊结算时最大生命 × 5%⌋；
## 没有记录 → 负侧限后的率 × 恢复效果率 ≥ −5%（不取整），纯负再生时净扣 ≤ ⌈最大生命 × 5%⌉（多 1 点不报泄漏）
func _check_d273(logic, b, pre: Dictionary, net: float) -> void:
	var cap := XTianqiCombat.boss_neg_hrg_cap(b)
	if cap >= 0.0:
		return
	var mhp := float(pre.mhp)
	var p: Dictionary = pre.get("parts", {})
	var u := _unit(logic, b)
	var states := 0.0
	for r in rows:
		if int(r.turn) == int(logic.turn) and int(r.enemy) == int(u.idx) and str(r.col) == "in_budget" and str(r.key).begins_with("state:"):
			states += float(r.loss)
	var rec := {"turn": int(logic.turn), "enemy": int(u.idx), "ledger": bool(pre.ledger), "mhp": mhp, "states": states, "regen_net": net}
	if bool(pre.ledger):
		rec["limit"] = floorf(mhp * -cap)
		rec["ok"] = states + maxf(0.0, net) <= float(rec.limit)
	else:
		var rate := float(p.get("neg_eff", 0.0)) * float(p.get("rec", 1.0))
		rec["rate"] = rate
		rec["limit"] = ceilf(mhp * -cap)
		rec["ok"] = rate >= cap - 1e-12 and (float(p.get("pos", 0.0)) > 0.0 or maxf(0.0, net) <= float(rec.limit))
	d273.append(rec)


## 回合末收尾：逐只对总账
func close_turn(logic) -> void:
	sync(logic, "close")
	for e in units:
		var u: Dictionary = units[e]
		var sums := {"action": 0.0, "in_budget": 0.0, "out_budget": 0.0, "boss_heal": 0.0, "other": 0.0}
		for r in rows:
			if int(r.turn) == int(logic.turn) and int(r.enemy) == int(u.idx):
				sums[str(r.col)] = float(sums[str(r.col)]) + float(r.loss)
		var hp_now := float(e.hp) if is_instance_valid(e) else 0.0
		var diff := float(u.turn_hp) - hp_now
		var total := 0.0
		for k in sums:
			total += float(sums[k])
		recon.append({"turn": int(logic.turn), "enemy": int(u.idx), "hp_diff": diff, "cols": sums, "ok": is_equal_approx(total, diff) or absf(total - diff) < 1e-6})
		u.turn_hp = hp_now


## 交给量数脚本的整场账：每只敌人、每回合四栏，逐行明细，对账与 D273 结果
func summary() -> Dictionary:
	var us := []
	for e in units:
		var u: Dictionary = units[e]
		us.append({"idx": u.idx, "id": u.id, "name": u.name, "open_mhp": u.open_mhp, "mhp_peak": u.mhp_peak, "first_turn": u.first_turn})
	var bad := recon.filter(func(r): return not bool(r.ok)).size()
	var other := 0.0
	for r in rows:
		if str(r.col) == "other":
			other += absf(float(r.loss))
	var d_bad := d273.filter(func(r): return not bool(r.ok)).size()
	var rs := []
	for r in rows:
		var c: Dictionary = (r as Dictionary).duplicate(true)
		rs.append(c)
	return {"units": us, "rows": rs, "recon": recon.duplicate(true), "recon_bad": bad, "other_abs": other, "d273": d273.duplicate(true), "d273_bad": d_bad}


## 按入口合计（招／状态／再生 × 栏 × 标记），只数 turn < turns 的行；给 XTianqiAnchorTools 当输入
static func entries(sum: Dictionary, turns: int) -> Array:
	var acc := {}
	for r in sum.get("rows", []):
		if int(r.turn) > turns or str(r.col) == "other":
			continue
		var k := "%s|%s|%s" % [r.col, r.key, r.tag]
		if not acc.has(k):
			acc[k] = {"col": r.col, "key": r.key, "tag": r.tag, "loss": 0.0, "n": 0, "branch": str(r.get("branch", ""))}
		elif str(acc[k].branch) != str(r.get("branch", "")):
			acc[k].branch = "mixed"  # 同一入口这一场走过不止一支：三档拆的时候整入口只和同样 mixed 的配
		acc[k].loss = float(acc[k].loss) + float(r.loss)
		acc[k].n = int(acc[k].n) + 1
	return acc.values()
