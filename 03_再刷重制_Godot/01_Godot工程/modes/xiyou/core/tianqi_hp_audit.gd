class_name XTianqiHpAudit
extends RefCounted
## T538（v0.16 七.6／配套第四节「回合末掉血怎么记」／附表一「新·怪物重标」）：怪物重标用的逐状态、逐只敌人掉血记账。
## 只在 XBattleLogic.end_turn_audit 为真时由战斗逻辑创建、调用（虚拟玩家量数开；正常战斗、西游档 end_turn_audit 恒假，这里一行都不跑）。
## 对 battle_logic.gd／ext_dot.gd 的接入全走静态门面 *_of(...)（保证西游发行空壳自动生成全部方法，P1-1）。
##
## 四栏都记**实际掉的血**（这一笔前后这只敌人自己的血差，不用弹字、不用预算花掉的数）：
##   action      行动里打的（act／强制行动前后的血差；招 × 目标一行）
##   in_budget   5% 预算内的回合末掉血（负再生的净写回、XExtDot 按持有者生命算、花了预算的那一份，T944）
##   out_budget  预算外的回合末掉血（疫、叠毒、元素效果灼烧和寄生的跳伤、按施加者面板算的持续伤害状态、各回合末包装扣的血）
##   boss_heal   首领回的血（正的净写回、持续回血状态、回血招、寄生回血；记回上去的量，正数；行里 loss 带负号）
## 另有诊断栏 other：哪一步都认不出的血差（刷新时夹血、状态到期这类），正负都进 other、不转 boss_heal，不是 0 就要查。
## 每回合（close_turn）逐只对总账：四栏 ＋ other 相加 ＝ 这只敌人回合前后的血差。
## 再生这一步只记一次净写回（负的进 in_budget，正的进 boss_heal，是 0 两栏都记 0）；正负两侧估值、封顶夹掉、取整、护盾（含击穿减半）、
## 剩 1 点夹掉／满血溢出、减疗与同侧按状态分摊只进这一行的 diag，不进四栏（配套第四节五个用例）。
## 每一行另标「跟不跟开场血变」（FOLLOW／CONST／PENDING）：标记和四栏是两件事；拿不准的一律 PENDING，交 t538_anchor_tools 三档试测或记「50% 待判」。
## 每只敌人留开场最大生命（第一次见到时）、是否开场即在场（open_present）、每次结算时的最大生命（行的 mhp_at）、挂上锁值那一刻的最大生命（元素跳伤行的 mhp_lock）。

const COLS := ["action", "in_budget", "out_budget", "boss_heal"]
const FOLLOW := "follow"    # 跟着开场血变（进分母）
const CONST := "const"      # 不跟着变（进分子）
const PENDING := "pending"  # 待测
## 叠毒（States.json 全部 18 个含 _stackingPoison 的状态脚本，按来源能力与层数算，不跟着目标血变；P3-1 移除退役状态 864）
const CONST_STATE_SCRIPTS := [106, 460, 484, 488, 498, 502, 504, 505, 506, 547, 548, 550, 551, 687, 703, 732, 831, 894]

static var _re_target_hp: RegEx = null

var units := {}       # XEnemy -> {idx, id, name, open_mhp, mhp_peak, first_turn, open_present, last_hp, turn_hp}
var rows: Array = []
var recon: Array = []
var d273: Array = []
var _act_depth := 0
var _act_info := {}
var _act_dep_targets := {}
var _act_nested_pending := false
var _event_depth := 0
var _runner_log_pos := 0
var _runner_forced_seen := false
var _extdot_budget_q := {}   # XEnemy -> Array[{state, spent}]
var _elem_dot_q := {}        # XEnemy -> Array[{elem_key, tick, capped, mhp_lock}]（tick_dot 发生时记录，防致死清状态丢来源，P1-3）
var _regen_mid := {}         # XEnemy -> float（_regenerate 折减后、进 clamp+shield 前的 dh）


# ---------------- 静态门面（供 battle_logic.gd／ext_dot.gd／tianqi_qiyin_effects.gd 调用，P1-1） ----------------

static func _of(logic) -> XTianqiHpAudit:
	if logic.hp_audit == null:
		logic.hp_audit = XTianqiHpAudit.new()
	return logic.hp_audit


static func sync_of(logic, where := "") -> void:
	if logic == null or not bool(logic.end_turn_audit):
		return
	_of(logic).sync(logic, where)


static func step_of(logic, key: String, logs: Array = [], from := -1, elem_from := -1, default_col := "out_budget") -> void:
	if logic == null or not bool(logic.end_turn_audit):
		return
	_of(logic).step(logic, key, logs, from, elem_from, default_col)


static func begin_act_of(logic, user, skill, forced := false) -> void:
	if logic == null or not bool(logic.end_turn_audit):
		return
	_of(logic).begin_act(logic, user, skill, forced)


static func end_act_of(logic, logs: Array) -> void:
	if logic == null or not bool(logic.end_turn_audit):
		return
	_of(logic).end_act(logic, logs)


static func begin_event_of(logic) -> void:
	if logic == null or not bool(logic.end_turn_audit):
		return
	_of(logic).begin_event(logic)


static func event_runner_logs_of(logic, rl: Array, is_forced: bool) -> void:
	if logic == null or not bool(logic.end_turn_audit):
		return
	_of(logic).event_runner_logs(logic, rl, is_forced)


static func end_event_of(logic) -> void:
	if logic == null or not bool(logic.end_turn_audit):
		return
	_of(logic).end_event(logic)


static func note_extdot_budget_of(logic, e, state_id: int, spent: float) -> void:
	if logic == null or not bool(logic.end_turn_audit) or not (e is XEnemy) or spent <= 0.0:
		return
	_of(logic).note_extdot_budget(e, state_id, spent)


## rec：XTianqiElementEffects.dot_record 挂状态时存的那笔（tick、raw、cap、mhp_lock、capped、cap_tie）
static func note_elem_dot_of(logic, e, elem_key: String, rec: Dictionary) -> void:
	if logic == null or not bool(logic.end_turn_audit) or not (e is XEnemy) or float(rec.get("tick", 0.0)) <= 0.0:
		return
	_of(logic).note_elem_dot(e, elem_key, rec)


static func note_target_dep_of(logic, e, reason: String) -> void:
	if logic == null or not bool(logic.end_turn_audit) or not (e is XEnemy):
		return
	_of(logic).note_target_dep(e, reason)


static func note_regen_mid_of(logic, b, dh_mid: float) -> void:
	if logic == null or not bool(logic.end_turn_audit) or not (b is XEnemy):
		return
	_of(logic)._regen_mid[b] = dh_mid


static func regen_pre_of(logic, b) -> Dictionary:
	if logic == null or not bool(logic.end_turn_audit):
		return {}
	return _of(logic).regen_pre(logic, b)


static func regen_post_of(logic, b, pre: Dictionary, logs: Array, from: int) -> void:
	if logic == null or not bool(logic.end_turn_audit):
		return
	_of(logic).regen_post(logic, b, pre, logs, from)


static func check_d273_dead_of(logic, b) -> void:
	if logic == null or not bool(logic.end_turn_audit) or not (b is XEnemy):
		return
	_of(logic).check_d273_dead(logic, b)


static func close_turn_of(logic) -> void:
	if logic == null or not bool(logic.end_turn_audit):
		return
	_of(logic).close_turn(logic)


# ---------------- 单元与行登记 ----------------

func _unit(logic, e) -> Dictionary:
	if not units.has(e):
		var t0 := int(logic.turn)
		var open_pres := (t0 == 0 and not bool(e.hidden))
		units[e] = {"idx": units.size(), "id": int(e.enemy_id), "name": str(e.display_name()), "open_mhp": float(e.mhp),
			"mhp_peak": float(e.mhp), "first_turn": t0, "open_present": open_pres, "last_hp": float(e.hp), "turn_hp": float(e.hp)}
	var u: Dictionary = units[e]
	var m := float(e.mhp)
	if m > float(u.mhp_peak):
		u.mhp_peak = m
	return u


func _row(logic, e, col: String, key: String, loss: float, tag: String, extra := {}) -> Dictionary:
	var u := _unit(logic, e)
	var r := {"turn": int(logic.turn), "enemy": int(u.idx), "col": col, "key": key, "loss": loss, "tag": tag, "mhp_at": float(e.mhp)}
	r.merge(extra, true)
	rows.append(r)
	return r


## 一笔血差按正负入栏：col == "other" 恒进 other（不转 boss_heal，P2-1）；其余掉血进 col、回血进 boss_heal（loss 带符号：掉为正、回为负）
func _signed(logic, e, col: String, key: String, loss: float, tag: String, extra := {}) -> void:
	if loss == 0.0:
		return
	var target_col := "other" if col == "other" else (col if loss > 0.0 else "boss_heal")
	_row(logic, e, target_col, key, loss, tag, extra)


## 进任何一步之前：哪只敌人的血和上次记到的不一样，差额记 other（untracked）；尚未现身的隐藏敌人不提前登记（P3-2）
func sync(logic, where := "") -> void:
	for e in logic.enemies:
		if not units.has(e) and bool(e.hidden):
			continue
		var u := _unit(logic, e)
		var d := float(u.last_hp) - float(e.hp)
		if d != 0.0:
			_row(logic, e, "other", "untracked:" + where if where != "" else "untracked", d, PENDING)
		u.last_hp = float(e.hp)


# ---------------- 敌群事件与强制行动分段（P1-2） ----------------

func begin_event(logic) -> void:
	if _event_depth == 0 and _act_depth == 0:
		sync(logic, "before_event")
		_runner_log_pos = 0
		_runner_forced_seen = false
	_event_depth += 1


func _flush_event_before_forced(logic) -> void:
	if logic._runner != null:
		var rlogs: Array = logic._runner.logs
		if rlogs.size() > _runner_log_pos:
			step(logic, "event", rlogs, _runner_log_pos, -1, "out_budget")
			_runner_log_pos = rlogs.size()
	step(logic, "event", [], -1, -1, "out_budget")
	_runner_forced_seen = true


func event_runner_logs(logic, rl: Array, is_forced: bool) -> void:
	if not (is_forced and _runner_forced_seen):
		if rl.size() > _runner_log_pos:
			step(logic, "event", rl, _runner_log_pos, -1, "out_budget")
	_runner_log_pos = 0
	_runner_forced_seen = false


func end_event(logic) -> void:
	_event_depth = maxi(0, _event_depth - 1)
	if _event_depth == 0 and _act_depth == 0:
		step(logic, "event", [], -1, -1, "out_budget")
		_runner_log_pos = 0
		_runner_forced_seen = false


# ---------------- 行动记账（含强制行动与非公式读血检测，P1-2／P1-4） ----------------

func note_target_dep(e, reason: String) -> void:
	if _act_depth <= 0 or not (e is XEnemy):
		return
	if not _act_dep_targets.has(e):
		_act_dep_targets[e] = []
	var arr: Array = _act_dep_targets[e]
	if not arr.has(reason):
		arr.append(reason)


func begin_act(logic, user, skill, forced := false) -> void:
	if _act_depth == 0:
		if forced and _event_depth > 0:
			_flush_event_before_forced(logic)
		else:
			sync(logic, "before_act")  # 上一次记账之后、这一次行动之前：敌群事件、回合开始效果等
		_act_info = {"user": user, "skill": skill, "forced": forced}
		_act_dep_targets = {}
		_act_nested_pending = false
	else:
		# 嵌套行动（反击、追加、再释放等）：若换了出手方、非我方、或嵌套招读目标生命，则整次行动保守标 PENDING
		var root_user = _act_info.get("user")
		var sk_sub := _skill_dict(user, skill)
		if user != root_user or not (user is XActor) or action_tag(sk_sub, user, 1.0) != CONST:
			_act_nested_pending = true
	_act_depth += 1


func end_act(logic, logs: Array) -> void:
	_act_depth -= 1
	if _act_depth > 0:
		return
	var user = _act_info.get("user")
	var sk := _skill_dict(user, _act_info.get("skill"))
	var sid := int(sk.get("id", 0))
	var is_forced := bool(_act_info.get("forced", false))
	var popup := {}
	for l in logs:
		if l is Dictionary and str(l.get("type", "")) == "hit" and l.get("target") is XEnemy:
			popup[l.target] = float(popup.get(l.target, 0.0)) + float(l.get("hp", 0.0))
	for e in logic.enemies:
		if not units.has(e) and bool(e.hidden):
			continue
		var u := _unit(logic, e)
		var loss := float(u.last_hp) - float(e.hp)
		u.last_hp = float(e.hp)
		if loss == 0.0:
			continue
		var side := "actor" if user is XActor else "enemy"
		var pp := float(popup.get(e, 0.0))
		var br := "dead" if e.is_dead() else ("overflow" if loss > 0.0 and pp > loss + 0.5 else "plain")  # 三档配对用的分支：打死、弹字比实扣大（护盾、溢出）、普通
		var tag := action_tag(sk, user, loss)
		var extra := {"side": side, "popup": pp, "branch": br}
		if is_forced:
			extra["forced"] = true
		if tag == CONST and user is XActor:
			var dep_reasons: Array = _target_dep_reasons(logic, user, e, loss)
			if not dep_reasons.is_empty():
				tag = PENDING
				extra["dep_reasons"] = dep_reasons
		_signed(logic, e, "action", "skill:%d" % sid, loss, tag, extra)
	_act_dep_targets = {}
	_act_nested_pending = false


func _target_dep_reasons(logic, user, e, loss: float = 1.0) -> Array:
	var out := []
	if _act_nested_pending:
		out.append("nested_act")
	if _act_dep_targets.has(e):
		for r in (_act_dep_targets[e] as Array):
			if not out.has(r):
				out.append(r)
	if loss <= 0.0:
		return out
	if not XTianqiQiyinEffects._p(logic, user, "execute_normal").is_empty() and not XTianqiSkills.pct_boss(e):
		out.append("qiyin:execute_normal")
	if not XTianqiQiyinEffects._p(logic, user, "low_hp_target_dmg_pct").is_empty():
		out.append("qiyin:low_hp_target_dmg_pct")
	if not XTianqiQiyinEffects._p(logic, user, "execute_ramp").is_empty():
		out.append("qiyin:execute_ramp")
	# 灰镰低血增伤：血差已经扣完才走到这里。活着的首领照旧算；这一下打死的，看出手前（现在的血＋这次掉的）有没有低于线，
	# 满血一击打死没吃到增伤，仍是 CONST（T945 复核 P3-3）
	var bl := XTianqiQiyinEffects._p(logic, user, "boss_low_hp_dmg_pct")
	if not bl.is_empty() and not e.hidden and XTianqiCombat.boss_or(e, XBossStatus.is_boss(e)) \
			and (not e.is_dead() or e.hp + loss < e.mhp * float(bl.below_pct) / 100.0):
		out.append("qiyin:boss_low_hp_dmg_pct")
	for h in logic.actors:
		if h != user and h.is_alive() and not XTianqiQiyinEffects._p(logic, h, "ally_followup_execute").is_empty():
			out.append("qiyin:ally_followup_execute")
			break
	if XTianqiTrumpet._has_now(logic, user, 2):
		out.append("trumpet:2")
	return out


static func _skill_dict(user, skill) -> Dictionary:
	if skill is Dictionary:
		return skill
	if skill is int and user != null:
		return XDB.skill_for(user, int(skill))
	return {}


static func _target_hp_re() -> RegEx:
	if _re_target_hp == null:
		_re_target_hp = RegEx.create_from_string("(?i)\\b(b|target)\\s*\\.\\s*(hp|mhp|hprate|hp_rate)\\b")
	return _re_target_hp


static func _spec_reads_target_hp(sp: Dictionary) -> bool:
	if sp.is_empty():
		return false
	var s := JSON.stringify(sp)
	for kw in ["\"mhp_pct\"", "\"target_hp_lost\"", "\"target_hp_rate\"", "\"target_hp_above\"", "\"target_hp_below\"", "\"target_lost_hp\"", "\"target_full_hp\""]:
		if s.find(kw) >= 0:
			return true
	return _target_hp_re().search(s) != null


## 行动里打的按入口标（配套第四节「行动里打的按入口标」）：
## 公式／技能重构／技能效果不读目标生命、也没有按目标血量算的上限和斩杀（见 end_act 动态检测） → CONST；
## 读目标生命（b.hp／b.mhp／b.hpRate／target.hp 等）的一律 PENDING（P1-4）。
## 敌人的回血招、攻击招都标 PENDING；我方行动让敌人回的血（吸取、元素吸收）标 CONST。
static func action_tag(sk: Dictionary, user, loss: float) -> String:
	var f := str((sk.get("damage", {}) as Dictionary).get("formula", "")) if sk.get("damage") is Dictionary else ""
	var reads_hp := _target_hp_re().search(f) != null
	if not reads_hp:
		var sid := int(sk.get("id", 0))
		if sid > 0:
			var sp := XTianqiSkills.spec(sid)
			if not sp.is_empty():
				reads_hp = _spec_reads_target_hp(sp)
	if not reads_hp and sk.get("effects") is Array:
		for ef in (sk.effects as Array):
			if ef is Dictionary and int(ef.get("code", 0)) == 11 and float(ef.get("value1", 0.0)) != 0.0:
				reads_hp = true
				break
	if loss < 0.0:
		return CONST if user is XActor else PENDING
	if user is XActor:
		return PENDING if reads_hp else CONST
	return PENDING


# ---------------- 回合末逐条记账（含预算花掉数与元素跳伤顺序，P1-3／P2-2） ----------------

func note_extdot_budget(e, state_id: int, spent: float) -> void:
	if not _extdot_budget_q.has(e):
		_extdot_budget_q[e] = []
	(_extdot_budget_q[e] as Array).append({"state": state_id, "spent": spent})


func _take_extdot_budget(e, state_id: int) -> float:
	if not _extdot_budget_q.has(e):
		return 0.0
	var q: Array = _extdot_budget_q[e]
	for i in range(q.size()):
		if int(q[i].state) == state_id:
			var sp := float(q[i].spent)
			q.remove_at(i)
			return sp
	return 0.0


func note_elem_dot(e, elem_key: String, rec: Dictionary) -> void:
	if not _elem_dot_q.has(e):
		_elem_dot_q[e] = []
	(_elem_dot_q[e] as Array).append(_elem_cap_info(elem_key, rec))


func _take_elem_dot(e) -> Dictionary:
	if not _elem_dot_q.has(e):
		return {}
	var q: Array = _elem_dot_q[e]
	if q.is_empty():
		return {}
	var rec: Dictionary = q[0]
	q.remove_at(0)
	return rec


## 小o R2 P1-3：封顶与否只认挂状态时 dot_record 存下的依据（capped／cap_tie／mhp_lock），不拿历史最大生命倒推。
## 返回 lock：capped→FOLLOW、free→CONST、tie（raw 恰等于上限）或缺依据（unknown）→PENDING。
func _elem_cap_info(elem_key: String, rec: Dictionary) -> Dictionary:
	var out := {"elem_key": elem_key, "tick": float(rec.get("tick", 0.0))}
	if not rec.has("capped") or not rec.has("mhp_lock"):
		out["lock"] = "unknown"
		return out
	out["raw"] = float(rec.get("raw", out.tick))
	out["cap"] = float(rec.get("cap", 0.0))
	out["mhp_lock"] = float(rec.mhp_lock)
	out["capped"] = bool(rec.capped)
	if bool(rec.get("cap_tie", false)):
		out["lock"] = "tie"
	else:
		out["lock"] = "capped" if bool(rec.capped) else "free"
	return out


## 回合末的一步：先按日志里每一条（目标是敌人、带 views）逐条算实扣，剩下没被日志认领的血差按这一步的 key 记一行。
## elem_from：这一步里元素效果跳伤（灼烧、寄生）日志开始的下标（-1＝没有）。default_col：认不出来源时进哪一栏。
func step(logic, key: String, logs: Array = [], from := -1, elem_from := -1, default_col := "out_budget") -> void:
	var cursor := {}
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
			# P1-3：元素跳伤（type == "regen"、无 state、hp >= 0）即使被护盾全吸（loss == 0）也占一个槽位，先消费队列并递增 elem_seen[e] 再跳过 0 掉血
			var is_elem_dot: bool = elem_from >= 0 and i >= elem_from and str(l.get("type", "")) == "regen" and not l.has("state") and float(l.get("hp", 0.0)) >= 0.0
			var elem_idx := -1
			var elem_rec := {}
			if is_elem_dot:
				elem_idx = int(elem_seen.get(e, 0))
				elem_seen[e] = elem_idx + 1
				elem_rec = _take_elem_dot(e)
			var extra := {"popup": float(l.get("hp", 0.0)), "step": key}
			if l.has("state"):
				var st := int(l.state)
				var b_used := _take_extdot_budget(e, st)  # T944：花了预算的才进 in_budget（不再点名状态）
				if loss == 0.0 and b_used <= 0.0:
					continue
				var in_b := b_used > 0.0
				if in_b:
					extra["budget_used"] = b_used
				var tag := FOLLOW if in_b else (CONST if CONST_STATE_SCRIPTS.has(st) else PENDING)
				if loss == 0.0 and in_b:
					_row(logic, e, "in_budget", "state:%d" % st, 0.0, tag, extra)
				elif in_b and loss > b_used:  # 混合公式（猛击之伤等）：花预算的那一份进预算内，按施加者面板算的那一份进预算外
					_signed(logic, e, "in_budget", "state:%d" % st, b_used, tag, extra)
					_signed(logic, e, "out_budget", "state:%d" % st, loss - b_used, PENDING, {"popup": extra.popup, "step": key})
				else:
					_signed(logic, e, "in_budget" if in_b else "out_budget", "state:%d" % st, loss, tag, extra)
			elif loss == 0.0:
				continue
			elif elem_from >= 0 and i >= elem_from:
				if loss < 0.0:
					_row(logic, e, "boss_heal", "elem:parasite_heal", loss, CONST, extra)
				else:
					var lk: Dictionary = elem_rec if not elem_rec.is_empty() else _elem_lock(logic, e, elem_idx if elem_idx >= 0 else 0)
					if lk.is_empty():
						extra["branch"] = "unknown"
						_row(logic, e, "out_budget", "elem:dot", loss, PENDING, extra)
					else:
						extra.merge(lk, true)
						var lock := str(lk.get("lock", "unknown"))
						extra["branch"] = lock
						var etag := FOLLOW if lock == "capped" else (CONST if lock == "free" else PENDING)
						_row(logic, e, "out_budget", "elem:" + str(lk.get("elem_key", "dot")), loss, etag, extra)
			else:
				_signed(logic, e, default_col, key, loss, PENDING, extra)
	for e in logic.enemies:
		if not units.has(e) and bool(e.hidden):
			continue
		var u := _unit(logic, e)
		var prev := float(cursor.get(e, u.last_hp))
		var rest := prev - float(e.hp)
		u.last_hp = float(e.hp)
		if rest != 0.0:
			_signed(logic, e, default_col, key, rest, PENDING, {"step": key, "unlogged": true})


## 元素效果跳伤回退查询：实战由 tick_dot 在致死清状态前经 note_elem_dot_of 记录；此处保留作无队列单测回退（P1-3）。
func _elem_lock(logic, e, n: int) -> Dictionary:
	var fx: Dictionary = XTianqiElementEffects._fx(logic)
	if fx.is_empty() or not (fx.get("units", {}) as Dictionary).has(e):
		return {}
	var dot: Dictionary = fx.units[e].get("dot", {})
	var live := []
	for k in ["burn", "parasite"]:
		if dot.has(k) and e.state_ids.has(int(XTianqiElementEffects.KEY_STATE[k])) and float(dot[k].get("tick", 0.0)) > 0.0:
			live.append(k)
	if n < 0 or n >= live.size():
		return {}
	var k: String = live[n]
	return _elem_cap_info(k, dot[k])


# ---------------- 再生记账、诊断与 D273 断言（P2-2／P2-3） ----------------

## 再生之前：记两侧估值要用的数（只读）
func regen_pre(logic, b) -> Dictionary:
	_unit(logic, b)
	_regen_mid.erase(b)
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
	var pre_work := pre.duplicate()
	if _regen_mid.has(b):
		pre_work["dh_mid"] = float(_regen_mid[b])
		_regen_mid.erase(b)
	var diag := regen_diag(pre_work, -net, shown, XShieldLedger.total(b))
	var br := "capped" if float(diag.cap_clipped) > 0.5 else "free"
	var first := true
	for c in regen_cols(net):
		_row(logic, b, c[0], "regen", c[1], FOLLOW, {"diag": diag, "step": "regen", "branch": br} if first else {"step": "regen", "branch": br})
		first = false
	_check_d273(logic, b, pre_work, net, diag)


## 再生净写回入栏（配套第四节）：净掉血进预算内，净回血进首领回的血，是 0 两栏都记 0。net：掉为正
static func regen_cols(net: float) -> Array:
	if net > 0.0:
		return [["in_budget", net]]
	if net < 0.0:
		return [["boss_heal", net]]
	return [["in_budget", 0.0], ["boss_heal", 0.0]]


## 再生同侧按各状态再生率比例分摊（配套第四节 L361，P2-2）
static func _side_shares(rates: Dictionary, est: float, raw_est = null) -> Dictionary:
	var out := {}
	if rates.is_empty():
		return out
	var total := 0.0
	for k in rates:
		total += float(rates[k])
	if is_zero_approx(total):
		return out
	for k in rates:
		var r := float(rates[k])
		var ratio := r / total
		var item := {"rate": r, "ratio": ratio, "est": est * ratio}
		if raw_est != null:
			item["raw_est"] = float(raw_est) * ratio
		out[str(k)] = item
	return out


## 再生诊断列（纯函数，五个用例与剩 1 点夹掉／护盾击穿减半直接喂它；P2-2）。
## pre：regen_pre 的结果（可带 dh_mid）；actual：实际净变动（正＝回）；shown：弹字合计（正＝回）；shield_after：之后的护盾
static func regen_diag(pre: Dictionary, actual: float, shown: float, shield_after: float) -> Dictionary:
	var p: Dictionary = pre.get("parts", {})
	var mhp := float(pre.get("mhp", 0.0))
	var rec := float(p.get("rec", 1.0))
	var pos_est := mhp * float(p.get("pos", 0.0)) * rec
	var neg_raw := mhp * float(p.get("neg_raw", 0.0)) * rec
	var neg_eff := mhp * float(p.get("neg_eff", 0.0)) * rec
	var formula := floorf(mhp * (float(p.get("pos", 0.0)) + float(p.get("neg_eff", 0.0))) * rec)
	var shield_absorbed := maxf(0.0, float(pre.get("shield", 0.0)) - shield_after)
	var d := {"pos_est": pos_est, "neg_raw_est": neg_raw, "neg_capped_est": neg_eff, "cap_clipped": absf(neg_raw) - absf(neg_eff),
		"formula": formula, "rounding": pos_est + neg_eff - formula, "shown": shown, "actual": actual,
		"shield_absorbed": shield_absorbed, "shield_halved": 0.0, "shield_total": shield_absorbed,
		"reduced": 0.0, "overflow": 0.0,
		"ledger": bool(pre.get("ledger", false)), "used": float(pre.get("used", 0.0)),
		"pos_shares": _side_shares(p.get("pos_rates", {}) if p.get("pos_rates") is Dictionary else {}, pos_est),
		"neg_shares": _side_shares(p.get("neg_rates", {}) if p.get("neg_rates") is Dictionary else {}, neg_eff, neg_raw)}
	if formula > 0.0:
		d["reduced"] = maxf(0.0, formula - shown)        # 减疗、烙印、心魔等折掉的
		d["overflow"] = maxf(0.0, shown - actual)        # 满血溢出
	elif formula < 0.0:
		var has_hp := pre.has("hp")
		var max_slip := maxf(0.0, float(pre.get("hp", mhp)) - 1.0) if has_hp else INF
		if pre.has("dh_mid"):
			# 实战有精确的中间值（经过导入角色／饥荒／兜底后、进入 clamp＋shield 前的 dh）
			var dh_mid := float(pre.dh_mid)
			d["reduced"] = maxf(0.0, dh_mid - formula)
			var req := maxf(0.0, -dh_mid)
			var clamped := minf(req, max_slip)
			d["overflow"] = maxf(0.0, req - clamped)
			var after_shield := maxf(0.0, -shown)
			var sh_total := maxf(0.0, clamped - after_shield)
			d["shield_total"] = maxf(shield_absorbed, sh_total)
			d["shield_halved"] = maxf(0.0, float(d.shield_total) - shield_absorbed)
		else:
			# 纯函数调用：按 _regenerate 真实顺序拆分 剩 1 点夹掉（overflow）→ 护盾吸收与击穿减半（shield_total）→ 其余折扣（reduced）
			var req := -formula
			var clamped := minf(req, max_slip)
			d["overflow"] = maxf(0.0, req - clamped)
			var after_shield := maxf(0.0, -shown)
			if shield_absorbed > 0.0 and clamped > shield_absorbed and after_shield > 0.0:
				var rem := clamped - shield_absorbed
				var exp_after := floorf(rem * 0.5)
				var sh_halved := minf(rem - exp_after, maxf(0.0, clamped - shield_absorbed - after_shield))
				d["shield_halved"] = sh_halved
				d["shield_total"] = shield_absorbed + sh_halved
				d["reduced"] = maxf(0.0, exp_after - after_shield)
			else:
				d["shield_halved"] = 0.0
				d["shield_total"] = shield_absorbed
				d["reduced"] = maxf(0.0, clamped - shield_absorbed - after_shield)
	return d


## D273 两种断言（配套第四节表，P2-3）：
## 账本有记录 → 同时验预算花掉的数（pre.used、pre.used ＋ 再生净预算 ≤ ⌊结算时最大生命 × 5%⌋）与实扣（states ＋ max(0, net) ≤ ⌊5%⌋）；
## 没有记录 → 负侧限后的率 × 恢复效果率 ≥ −5%（不取整），纯负再生时净扣 ≤ ⌈最大生命 × 5%⌉（多 1 点不报泄漏）。
func _check_d273(logic, b, pre: Dictionary, net: float, diag: Dictionary) -> void:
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
	var used := float(pre.get("used", 0.0))
	var regen_budget := maxf(0.0, -float(pre.dh_mid)) if pre.has("dh_mid") else maxf(0.0, -float(diag.get("formula", 0.0)))
	var rec := {"turn": int(logic.turn), "enemy": int(u.idx), "ledger": bool(pre.ledger), "mhp": mhp,
		"states": states, "budget_used": used, "regen_net": net, "regen_budget": regen_budget}
	if bool(pre.ledger):
		var lim := floorf(mhp * -cap)
		rec["limit"] = lim
		rec["ok"] = (used <= lim + 1e-6) and (used + regen_budget <= lim + 1e-6) and (states + maxf(0.0, net) <= lim + 1e-6)
	else:
		var rate := float(p.get("neg_eff", 0.0)) * float(p.get("rec", 1.0))
		rec["rate"] = rate
		rec["limit"] = ceilf(mhp * -cap)
		rec["ok"] = rate >= cap - 1e-12 and (float(p.get("pos", 0.0)) > 0.0 or maxf(0.0, net) <= float(rec.limit))
	d273.append(rec)


## 花预算的持续伤害（火海 243 等）在 extdot 打死敌人、跳过 regen 时补验 D273（P2-3）
func check_d273_dead(logic, b) -> void:
	var cap := XTianqiCombat.boss_neg_hrg_cap(b)
	if cap >= 0.0:
		return
	var u := _unit(logic, b)
	var ledger: bool = b.has_meta(XTianqiCombat.META_DOT_USED)
	var used := XTianqiCombat.dot_budget_used(b)
	var states := 0.0
	for r in rows:
		if int(r.turn) == int(logic.turn) and int(r.enemy) == int(u.idx) and str(r.col) == "in_budget" and str(r.key).begins_with("state:"):
			states += float(r.loss)
	if not ledger and states <= 0.0:
		return
	var mhp := float(b.mhp)
	var lim := floorf(mhp * -cap)
	d273.append({"turn": int(logic.turn), "enemy": int(u.idx), "ledger": ledger, "dead_in_extdot": true,
		"mhp": mhp, "states": states, "budget_used": used, "regen_net": 0.0, "regen_budget": 0.0,
		"limit": lim, "ok": (used <= lim + 1e-6) and (states <= lim + 1e-6)})


## 回合末收尾：逐只对总账
func close_turn(logic) -> void:
	sync(logic, "close")
	_extdot_budget_q.clear()
	_elem_dot_q.clear()
	_regen_mid.clear()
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
		us.append({"idx": u.idx, "id": u.id, "name": u.name, "open_mhp": u.open_mhp, "mhp_peak": u.mhp_peak,
			"first_turn": u.first_turn, "open_present": bool(u.open_present)})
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


## 按入口合计（招／状态／再生 × 栏 × 标记），只数 turn <= turns 的行（含开场第 0 回合与第 1～turns 回合，P3-2）；给 t538_anchor_tools 当输入。
## 保留每笔分支数组 branches；同一入口走过多种分支时记精确逐笔序列 "seq:..."（不再折叠为笼统 "mixed"，防三档/四档误配，P2-4）。
static func entries(sum: Dictionary, turns: int) -> Array:
	var acc := {}
	for r in sum.get("rows", []):
		if int(r.turn) > turns or str(r.col) == "other":
			continue
		var k := "%s|%s|%s" % [r.col, r.key, r.tag]
		var rb := str(r.get("branch", ""))
		if not acc.has(k):
			acc[k] = {"col": r.col, "key": r.key, "tag": r.tag, "loss": 0.0, "n": 0, "branch": rb, "branches": [rb]}
		else:
			(acc[k].branches as Array).append(rb)
		acc[k].loss = float(acc[k].loss) + float(r.loss)
		acc[k].n = int(acc[k].n) + 1
	var out := []
	for item in acc.values():
		var brs: Array = item.branches
		var first_b := str(brs[0]) if not brs.is_empty() else ""
		var all_same := true
		for b in brs:
			if str(b) != first_b:
				all_same = false
				break
		if all_same:
			item["branch"] = first_b
		else:
			var parts := PackedStringArray()
			for b in brs:
				parts.append(str(b))
			item["branch"] = "seq:" + ",".join(parts)
		out.append(item)
	return out
