extends Node
## T707 专项：西游档行动序列预约检查点（贝吉特极意功 1721/1722 不再覆盖云霄生门 1219）
## 验证：
## 一、贝吉特（164）自在极意功（10567→2775→CE1721）与自我极意功（10568→2776/2777→CE1722）在场时，
##     云霄（100）用黄庭甘露（5567，39 级）／黄庭圣经（5571，50 级）治疗：
##     - 1721/1722 在 ACTION COMMON EVENT 写 1219 前交解释器执行（变量 1590/1543 实改）；
##     - 1219 的 339（5572 九曲黄河阵·生门）只触发一次，敌方扣血并挂 1062；
##     - 贝吉特先手／后手两种顺序（均实放 9943 界王拳）；
##     - 手动、自动顺序表、智能 AI 三条路径；
## 二、正式战斗场景（XBattleScene）下逐段演出（XBattleStream.PER_SEGMENT = true）与同步结算（false）
##     同一顺序、同一状态、同一日志摘要、零前缀失配（mismatches == 0）；
## 三、同一检查点内单槽覆盖（连续无等待 ACTION EFFECT 合并单槽、带 WAIT 分两次检查点）、
##     强制行动（forcing=true）不触发序列内检查点、开关回退（SEQ_CE_CHECKPOINT = false 复现修前 0 生门）、
##     天启篇零改动（只动西游档）；
## 四、R1 返修回归（P1-1／P2-1）：张三丰真·太极拳自然挂 2007 太极反击遭遇萌萌怪普攻／肉山乱拍时，
##     检查点内嵌套 339 保存并恢复外层行动上下文（nanoha_frame 等不清空、奈叶共享击杀不丢目标、无脚本报错），
##     且多段攻击（肉山乱拍 3 段）的演出记录按实际结算顺序严格交替（命中 1 → 反击 1 → 命中 2 → 反击 2 → 命中 3 → 反击 3），
##     正式战斗场景逐段流与同步结算一致且零失配。
const BIG_HP := 1e12
const SEED_HEX := "0000000000000707"
var results: Array = []


class TraceLogic extends XBattleLogic:
	var acts: Array = []
	var forced: Array = []
	var seq_ce_trace: Array = []
	var post_ce_trace: Array = []
	var pre_ace_vars: Dictionary = {}
	var nanoha_after_exec: Array = []

	func execute(u: XBattler, skill: Dictionary, chosen: XBattler, forcing := false, stream_root := false) -> Array:
		var out := super(u, skill, chosen, forcing, stream_root)
		if not forcing:
			nanoha_after_exec.append({
				"has_open": nanoha_frame.has("open"),
				"has_targets": nanoha_frame.has("targets"),
				"open": bool(nanoha_frame.get("open", false)),
				"targets_size": (nanoha_frame.get("targets", []) as Array).size() if nanoha_frame.get("targets") is Array else -1,
			})
		return out

	func run_seq_ce_checkpoint() -> Array:
		var cid := XBattleCommonEvent.direct_reserved(self)
		if cid > 0 and not aborted and _runner == null and not is_event_waiting():
			seq_ce_trace.append(cid)
		return super()

	func act(u: XBattler, skill, target) -> Array:
		var logs := super(u, skill, target)
		if u is XActor and skill is Dictionary:
			acts.append({
				"actor": int(u.actor_id),
				"skill": int(skill.get("id", 0)),
				"reserved_after": XBattleCommonEvent.direct_reserved(self),
				"state_reserves_after": XStateEffects.has_reserves(),
				"v1543_after": int(state.variable(1543)),
				"v1590_after": int(state.variable(1590)),
			})
		return logs

	func _drive_events_body() -> Array:
		var cid := XBattleCommonEvent.direct_reserved(self)
		if cid > 0 and _runner == null:
			post_ce_trace.append(cid)
		return super()

	func _forced_run(u: XBattler, skill: Dictionary, target: XBattler, first_subject: XBattler) -> Array:
		var out := super(u, skill, target, first_subject)
		forced.append({
			"actor": int(u.actor_id) if u is XActor else -1,
			"skill": int(skill.get("id", 0)),
			"enemy_1062": enemies.any(func(e): return e.is_state_affected(1062)),
		})
		return out


class ProbeScene extends XBattleScene:
	var manual_plan: Dictionary = {}
	var max_turns := 1
	var stop_after_turn := false
	var finished_probe := false
	var stream_mismatches := 0
	var stream_gates := 0
	var observed_acts: Array = []
	var observed_forced: Array = []
	var yx_v1543 := -1
	var yx_v1590 := -1

	func _command(u: XBattler):
		if logic.turn > max_turns or finished_probe:
			finished_probe = true
			await get_tree().create_timer(100.0).timeout
			return [null, null]
		if not logic.auto and u is XActor and manual_plan.has(int(u.actor_id)):
			var sid := int(manual_plan[int(u.actor_id)])
			var sk := XDB.rec("Skills", sid)
			var tgt = logic.actors[0] if int(sk.get("scope", 0)) in [7, 8, 9, 10] else (u if int(sk.get("scope", 0)) == 11 else logic.enemies[0])
			return [sk, tgt]
		return await super._command(u)

	func _play(logs: Array) -> void:
		var st = _stream
		var is_yx_main := false
		for l in logs:
			if l is Dictionary and l.get("type") == "action" and l.get("user") is XActor:
				var rec := {"actor": int(l.user.actor_id), "skill": int(l.skill.get("id", 0))}
				if _troop_event_play:
					observed_forced.append(rec)
				else:
					observed_acts.append(rec)
					if int(l.user.actor_id) == 100 and int(l.skill.get("id", 0)) in [5567, 5571]:
						is_yx_main = true
		await super._play(logs)
		if st != null:
			st.finish()
			stream_mismatches += st.mismatches
			stream_gates += st.gates
		if is_yx_main:
			yx_v1543 = int(logic.state.variable(1543))
			yx_v1590 = int(logic.state.variable(1590))


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	XMessageBox.auto = true
	XSave.dir_override = "user://test_xiyou_t707_seq_ce"
	XConfig.path_override = XSave.dir().path_join("options.json")
	XConfig._loaded_path = ""
	XConfig.ensure_loaded()
	var prev_smart := XConfig.smart_ai()
	var prev_per_seg := XBattleStream.PER_SEGMENT
	var prev_pace := XBattleScene.PACE_GAPS
	var prev_chk := XActionSequence.SEQ_CE_CHECKPOINT

	_check("guard.test_mode_off", not XTestMode.enabled() and not XTestMode.unlocked())
	_check("guard.default_on", XActionSequence.SEQ_CE_CHECKPOINT == true)

	_headless_matrix()
	await _scene_stream_equivalence()
	_single_slot_and_wait_rules()
	_forced_action_guard()
	_rollback_switch()
	_tianqi_isolation()
	await _taiji_and_roshan_regression()

	XActionSequence.SEQ_CE_CHECKPOINT = prev_chk
	XBattleStream.PER_SEGMENT = prev_per_seg
	XBattleScene.PACE_GAPS = prev_pace
	XConfig.set_smart_ai(prev_smart)

	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail).left(600))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _build_state(yx_lv: int, mode: String, vegito_first: bool, skill_id: int, use_auto_order: bool) -> XState:
	var s := XState.new_game(2, 1, [])
	s.set_switch(int(XItemMarks.SUPER_SWITCHES[0]), true)
	s.add_actor(100)
	if mode != "absent":
		s.add_actor(164)
		s.remove_actor(1)
	s.items = {}
	s.set_variable(1491, 1)
	s.set_variable(1590, -1)
	s.set_variable(1543, 0)
	XState.current = s
	var yx := s.actor(100)
	yx.change_level(yx_lv)
	yx.refresh_passive()
	if mode != "absent":
		var vg := s.actor(164)
		vg.change_level(50)
		vg.forget_skill(10567)
		vg.forget_skill(10568)
		if mode == "ui":
			vg.learn_skill(10567)
		elif mode == "ue":
			vg.learn_skill(10568)
		vg.refresh_passive()
		if vegito_first:
			vg.add_param(6, 50000.0)
			yx.add_param(6, 10000.0)
		else:
			yx.add_param(6, 50000.0)
			vg.add_param(6, 10000.0)
		vg.param_mark_dirty()
		vg.param_refresh()
		vg.recover_all()
		vg.tp = 100.0
	yx.param_mark_dirty()
	yx.param_refresh()
	yx.recover_all()
	yx.tp = 100.0
	if use_auto_order:
		var act_tbl := XHangUpAuto.data(s, "ActSkill")
		act_tbl[yx.display_name() + "001"] = skill_id
		if mode != "absent":
			act_tbl[s.actor(164).display_name() + "001"] = 9943
		else:
			act_tbl[s.actor(1).display_name() + "001"] = 2
	return s


func _setup_battle(s: XState, logic: XBattleLogic) -> void:
	logic.setup(2, s, XBattleRandom.create(SEED_HEX))
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	for a in logic.actors:
		a.hp = floorf(a.mhp * 0.4)
		a.mp = a.mmp
		a.tp = 100.0


# ---- 一、无界面完整矩阵（手动／自动顺序表／智能 AI × 自在／自我 × 先后手 × 甘露／圣经）----
func _headless_matrix() -> void:
	var configs := [
		["ue", true, 39, 5567, 1722],
		["ue", false, 39, 5567, 1722],
		["ue", true, 50, 5571, 1722],
		["ue", false, 50, 5571, 1722],
		["ui", true, 39, 5567, 1721],
		["ui", false, 39, 5567, 1721],
		["ui", true, 50, 5571, 1721],
		["ui", false, 50, 5571, 1721],
	]
	for ctrl in ["manual", "auto_order"]:
		for c in configs:
			var mode: String = c[0]
			var vfirst: bool = c[1]
			var lv: int = c[2]
			var sid: int = c[3]
			var want_ce: int = c[4]
			var tag := "hl.%s.%s.%s.%d" % [ctrl, mode, "v1" if vfirst else "v2", sid]
			XConfig.set_smart_ai(false)
			var s := _build_state(lv, mode, vfirst, sid, ctrl == "auto_order")
			var lg := TraceLogic.new()
			_setup_battle(s, lg)
			var yx := s.actor(100)
			var vg := s.actor(164)
			var want_st := 2775 if mode == "ui" else 2776
			_check(tag + ".start_state", vg.is_state_affected(want_st), vg.state_ids)
			var ehp0: float = lg.enemies[0].hp
			lg.message_responder = func(m): return m.get("default", null)
			lg.auto = ctrl == "auto_order"
			var cmds := {}
			if ctrl == "manual":
				cmds[yx] = [XDB.rec("Skills", sid), yx]
				cmds[vg] = [XDB.rec("Skills", 9943), vg]
			lg.run_turn(cmds)

			var yx_acts := lg.acts.filter(func(x): return int(x.actor) == 100 and int(x.skill) == sid)
			var vg_acts := lg.acts.filter(func(x): return int(x.actor) == 164 and int(x.skill) == 9943)
			var f5572 := lg.forced.filter(func(x): return int(x.actor) == 100 and int(x.skill) == 5572)
			var order_ids := lg.acts.map(func(x): return int(x.actor))
			var want_order := [164, 100] if vfirst else [100, 164]
			_check(tag + ".order", order_ids == want_order, [order_ids, want_order])
			_check(tag + ".casts", yx_acts.size() == 1 and vg_acts.size() == 1, lg.acts)
			_check(tag + ".ce_ran_in_seq", lg.seq_ce_trace.has(want_ce), lg.seq_ce_trace)
			_check(tag + ".ce1219_after_act", yx_acts.size() == 1 and int(yx_acts[0].reserved_after) == 1219 and not bool(yx_acts[0].state_reserves_after), yx_acts)
			_check(tag + ".forced_5572_once", f5572.size() == 1, lg.forced)
			_check(tag + ".enemy_1062_dmg", lg.enemies[0].is_state_affected(1062) and lg.enemies[0].hp < ehp0, [lg.enemies[0].state_ids, ehp0 - lg.enemies[0].hp])
			if want_ce == 1722:
				_check(tag + ".v1543_inc", yx_acts.size() == 1 and int(yx_acts[0].v1543_after) == 1 and int(s.variable(1543)) >= 1, [s.variable(1543), yx_acts])
			else:
				var v90 := int(yx_acts[0].v1590_after) if yx_acts.size() == 1 else -1
				_check(tag + ".v1590_rolled", v90 >= 1 and v90 <= 100, [v90, s.variable(1590), yx_acts])
			_check(tag + ".clean_runner", lg._runner == null and lg._check.is_empty() and not lg.is_event_waiting())

	# 智能 AI 组（50 级云霄自动选 5571，贝吉特自我极意功先手／后手）
	XConfig.set_smart_ai(true)
	for vfirst in [true, false]:
		var tag := "hl.smart_ai.ue.%s" % ("v1" if vfirst else "v2")
		var s := _build_state(50, "ue", vfirst, 5571, false)
		var lg := TraceLogic.new()
		_setup_battle(s, lg)
		lg.auto = true
		lg.message_responder = func(m): return m.get("default", null)
		lg.run_turn({})
		var yx_acts := lg.acts.filter(func(x): return int(x.actor) == 100 and int(x.skill) == 5571)
		var f5572 := lg.forced.filter(func(x): return int(x.actor) == 100 and int(x.skill) == 5572)
		_check(tag + ".cast_5571", yx_acts.size() == 1, lg.acts)
		_check(tag + ".ce1722_and_5572_once", lg.seq_ce_trace.has(1722) and yx_acts.size() == 1 and int(yx_acts[0].v1543_after) == 1 and f5572.size() == 1 and bool(f5572[0].enemy_1062),
			[lg.seq_ce_trace, yx_acts, f5572])


# ---- 二、正式战斗场景（XBattleScene）：逐段演出 vs 同步结算同一顺序 ----
func _run_scene_once(mode: String, vfirst: bool, lv: int, sid: int, auto_order: bool, per_seg: bool) -> Dictionary:
	XBattleStream.PER_SEGMENT = per_seg
	XBattleScene.PACE_GAPS = false
	XConfig.set_smart_ai(false)
	var s := _build_state(lv, mode, vfirst, sid, auto_order)
	s.random_master = SEED_HEX
	var sc := ProbeScene.new()
	sc.manual_plan = {100: sid, 164: 9943}
	sc.setup(2, true, false, {})
	sc.logic.auto = auto_order
	for e in sc.logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += BIG_HP
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	for a in sc.logic.actors:
		a.hp = floorf(a.mhp * 0.4)
		a.mp = a.mmp
		a.tp = 100.0
	add_child(sc)
	var t0 := Engine.get_physics_frames()
	while not sc.finished_probe and Engine.get_physics_frames() - t0 < 2400:
		await get_tree().physics_frame
	var out := {
		"done": sc.finished_probe,
		"acts": sc.observed_acts.duplicate(true),
		"forced": sc.observed_forced.duplicate(true),
		"yx_v1543": sc.yx_v1543,
		"yx_v1590": sc.yx_v1590,
		"v1543": int(s.variable(1543)),
		"v1590": int(s.variable(1590)),
		"enemy_1062": sc.logic.enemies[0].is_state_affected(1062),
		"enemy_hp": sc.logic.enemies.map(func(e): return e.hp),
		"actor_sig": sc.logic.actors.map(func(a): return [int(a.actor_id), a.hp, a.mp, a.tp, a.state_ids.duplicate()]),
		"mismatches": sc.stream_mismatches,
		"gates": sc.stream_gates,
	}
	sc.queue_free()
	await get_tree().physics_frame
	return out


func _scene_stream_equivalence() -> void:
	var cases := [
		["ue", true, 39, 5567, false],
		["ue", false, 50, 5571, true],
		["ui", true, 50, 5571, false],
		["ui", false, 39, 5567, true],
	]
	for c in cases:
		var mode: String = c[0]
		var vfirst: bool = c[1]
		var lv: int = c[2]
		var sid: int = c[3]
		var auto_order: bool = c[4]
		var tag := "scene.%s.%s.%d.%s" % [mode, "v1" if vfirst else "v2", sid, "auto" if auto_order else "manual"]
		var sync_r := await _run_scene_once(mode, vfirst, lv, sid, auto_order, false)
		var seg_r := await _run_scene_once(mode, vfirst, lv, sid, auto_order, true)
		var f_sync: Array = sync_r.forced.filter(func(x): return int(x.actor) == 100 and int(x.skill) == 5572)
		var f_seg: Array = seg_r.forced.filter(func(x): return int(x.actor) == 100 and int(x.skill) == 5572)
		_check(tag + ".both_done", sync_r.done and seg_r.done, [sync_r.done, seg_r.done])
		_check(tag + ".forced_once", f_sync.size() == 1 and f_seg.size() == 1 and sync_r.enemy_1062 and seg_r.enemy_1062, [f_sync, f_seg])
		if mode == "ue":
			_check(tag + ".v1543_both_1", sync_r.yx_v1543 == 1 and seg_r.yx_v1543 == 1 and sync_r.v1543 == seg_r.v1543, [sync_r.yx_v1543, seg_r.yx_v1543, sync_r.v1543, seg_r.v1543])
		else:
			_check(tag + ".v1590_both_same", sync_r.yx_v1590 >= 1 and sync_r.yx_v1590 <= 100 and sync_r.yx_v1590 == seg_r.yx_v1590 and sync_r.v1590 == seg_r.v1590, [sync_r.yx_v1590, seg_r.yx_v1590, sync_r.v1590, seg_r.v1590])
		_check(tag + ".stream_zero_mismatch", seg_r.mismatches == 0 and seg_r.gates > 0, [seg_r.mismatches, seg_r.gates])
		_check(tag + ".sync_eq_stream",
			JSON.stringify(sync_r.acts) == JSON.stringify(seg_r.acts)
			and JSON.stringify(sync_r.forced) == JSON.stringify(seg_r.forced)
			and JSON.stringify(sync_r.enemy_hp) == JSON.stringify(seg_r.enemy_hp)
			and JSON.stringify(sync_r.actor_sig) == JSON.stringify(seg_r.actor_sig),
			[sync_r, seg_r])


# ---- 三、单槽覆盖与检查点边界 ----
func _single_slot_and_wait_rules() -> void:
	# 1. 同一次无等待连续两次 ACTION EFFECT 命中 2776：同检查点单槽覆盖，只涨 1 次（不是 2 次）
	var s1 := _build_state(39, "ue", false, 5567, false)
	var lg1 := TraceLogic.new()
	_setup_battle(s1, lg1)
	lg1.run_events()
	var sk_no_wait := XDB.rec("Skills", 5567).duplicate(true)
	sk_no_wait.yepSeq = {
		"setup": [],
		"whole": [["ACTION EFFECT"], ["ACTION EFFECT"]],
		"target": [],
		"follow": [],
		"finish": [["WAIT FOR NEW LINE"], ["ACTION COMMON EVENT"]],
	}
	lg1.act(s1.actor(100), sk_no_wait, s1.actor(100))
	_check("slot.consecutive_ae_single", int(s1.variable(1543)) == 1 and lg1.seq_ce_trace == [1722] and XBattleCommonEvent.direct_reserved(lg1) == 1219,
		[s1.variable(1543), lg1.seq_ce_trace, XBattleCommonEvent.direct_reserved(lg1)])

	# 2. 中间插 WAIT 5 的两次 ACTION EFFECT：两个独立检查点，各执行一次 1722（共 +2），收尾 1219 仍保留
	var s2 := _build_state(39, "ue", false, 5567, false)
	var lg2 := TraceLogic.new()
	_setup_battle(s2, lg2)
	lg2.run_events()
	var sk_with_wait := XDB.rec("Skills", 5567).duplicate(true)
	sk_with_wait.yepSeq = {
		"setup": [],
		"whole": [["ACTION EFFECT"], ["WAIT", ["5"]], ["ACTION EFFECT"]],
		"target": [],
		"follow": [],
		"finish": [["WAIT FOR NEW LINE"], ["ACTION COMMON EVENT"]],
	}
	lg2.act(s2.actor(100), sk_with_wait, s2.actor(100))
	_check("slot.wait_splits_checkpoints", int(s2.variable(1543)) == 2 and lg2.seq_ce_trace == [1722, 1722] and XBattleCommonEvent.direct_reserved(lg2) == 1219,
		[s2.variable(1543), lg2.seq_ce_trace, XBattleCommonEvent.direct_reserved(lg2)])

	# 3. 同一检查点内 2775（1721）和 2776（1722）先后写入单槽：只有后写入的 1722 执行（单槽后写覆盖）
	var s3 := _build_state(39, "ue", false, 5567, false)
	var lg3 := TraceLogic.new()
	_setup_battle(s3, lg3)
	lg3.run_events()
	var vg3 := s3.actor(164)
	# 手动把 2775 放在 2776 之前，同一次 ACTION EFFECT 里 2775 先预约 1721、2776 后预约 1722
	vg3.remove_state(2775)
	vg3.remove_state(2776)
	vg3.add_state(2775)
	vg3.add_state(2776)
	s3.set_variable(1590, -1)
	s3.set_variable(1543, 0)
	lg3.act(s3.actor(100), XDB.rec("Skills", 5567), s3.actor(100))
	_check("slot.same_effect_last_wins", lg3.seq_ce_trace == [1722] and int(s3.variable(1543)) == 1 and int(s3.variable(1590)) == -1 and XBattleCommonEvent.direct_reserved(lg3) == 1219,
		[lg3.seq_ce_trace, s3.variable(1543), s3.variable(1590), XBattleCommonEvent.direct_reserved(lg3)])


# ---- 四、强制行动守卫（forcing=true 不跑序列内检查点）----
func _forced_action_guard() -> void:
	var s := _build_state(39, "ue", false, 5567, false)
	var lg := TraceLogic.new()
	_setup_battle(s, lg)
	lg.run_events()
	lg.execute(s.actor(100), XDB.rec("Skills", 5567), s.actor(100), true)
	_check("forced.no_mid_seq_checkpoint", lg.seq_ce_trace.is_empty() and int(s.variable(1543)) == 0 and XBattleCommonEvent.direct_reserved(lg) == 1219,
		[lg.seq_ce_trace, s.variable(1543), XBattleCommonEvent.direct_reserved(lg)])


# ---- 五、开关回退（false 复现修前缺陷：1722 盖掉 1219，生门 0 次）----
func _rollback_switch() -> void:
	XActionSequence.SEQ_CE_CHECKPOINT = false
	var s := _build_state(39, "ue", false, 5567, false)
	var lg := TraceLogic.new()
	_setup_battle(s, lg)
	lg.message_responder = func(m): return m.get("default", null)
	lg.run_turn({s.actor(100): [XDB.rec("Skills", 5567), s.actor(100)], s.actor(164): [XDB.rec("Skills", 9943), s.actor(164)]})
	var f5572 := lg.forced.filter(func(x): return int(x.actor) == 100 and int(x.skill) == 5572)
	_check("rollback.reproduces_bug", lg.seq_ce_trace.is_empty() and f5572.is_empty() and not lg.enemies[0].is_state_affected(1062) and int(s.variable(1543)) >= 1,
		[lg.seq_ce_trace, f5572, lg.enemies[0].state_ids, s.variable(1543)])
	XActionSequence.SEQ_CE_CHECKPOINT = true


# ---- 六、天启篇零改动（只动西游档）----
func _tianqi_isolation() -> void:
	XTianqiSkills.reload_table()
	var s := XTianqi.start_new_game(3, "lianyu", [1, 100, 164])
	XTianqi.take_pending()
	for id in [1, 100, 164]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	s.battle_slots = [1, 100, 164, 0, 0]
	var lg := TraceLogic.new()
	lg.setup(2, s, XBattleRandom.create(SEED_HEX))
	var sk := XDB.rec("Skills", 5567).duplicate(true)
	var seq := XActionSequence.create(lg, s.actor(100), sk, [s.actor(164)])
	_check("tianqi.active", XTianqi.active(s))
	_check("tianqi.checkpoint_disabled", not seq._seq_ce_enabled())


# ---- 七、R1 返修回归：张三丰太极反击嵌套 339 上下文（P1-1）与肉山乱拍多段反击顺序（P2-1）----
class TaijiScene extends XBattleScene:
	var forced_enemy_skill := 10613
	var finished_probe := false
	var stream_mismatches := 0
	var stream_gates := 0
	var enemy_play_logs: Array = []
	var enemy_acted := false

	func _command(u: XBattler):
		if finished_probe:
			await get_tree().create_timer(100.0).timeout
			return [null, null]
		if u is XEnemy and not enemy_acted:
			return [XDB.rec("Skills", forced_enemy_skill), logic.actors[0]]
		if enemy_acted:
			finished_probe = true
			await get_tree().create_timer(100.0).timeout
			return [null, null]
		return [XDB.rec("Skills", XBattleLogic.GUARD_SKILL), u]

	func _play(logs: Array) -> void:
		var st = _stream
		var is_enemy_act := false
		if not _troop_event_play:
			for l in logs:
				if l is Dictionary and l.get("type") == "action" and l.get("user") is XEnemy and int(l.skill.get("id", 0)) == forced_enemy_skill:
					is_enemy_act = true
					break
		await super._play(logs)
		if st != null:
			st.finish()
			if is_enemy_act:
				stream_mismatches += st.mismatches
				stream_gates += st.gates
		if is_enemy_act:
			enemy_acted = true
			enemy_play_logs = logs.duplicate()
			finished_probe = true


static func _build_zsf_state(with_nanoha: bool = false) -> XState:
	var s := XState.new_game(2, 1, [])
	s.set_switch(int(XItemMarks.SUPER_SWITCHES[0]), true)
	s.add_actor(86)
	s.remove_actor(1)
	if with_nanoha:
		s.add_actor(108)
	s.items = {}
	s.set_variable(1204, 0)
	XState.current = s
	var zsf := s.actor(86)
	zsf.change_level(50)
	zsf.forget_skill(5861)
	zsf.learn_skill(5859)  # 真*太极拳：StartWTPushState2007 开战自然挂 2007 太极反击
	zsf.refresh_passive()
	zsf.add_param(0, 5e8)
	zsf.add_param(2, 5000.0)
	zsf.param_mark_dirty()
	zsf.param_refresh()
	zsf.recover_all()
	zsf.tp = 100.0
	if with_nanoha:
		var nh := s.actor(108)
		nh.change_level(50)
		nh.learn_skill(XNanoha.SHARED)
		nh.learn_skill(XNanoha.ADAPT)
		nh.refresh_passive()
		nh.add_param(0, 50000.0)
		nh.param_mark_dirty()
		nh.param_refresh()
		nh.recover_all()
	return s


static func _compact_hit_order(logs: Array, foe_skill: int) -> Array:
	var seq: Array = []
	for l in logs:
		if not l is Dictionary:
			continue
		var ty := str(l.get("type", ""))
		if ty == "action":
			var u = l.get("user")
			var sid := int((l.get("skill", {}) as Dictionary).get("id", 0))
			if u is XEnemy and sid == foe_skill:
				seq.append("enemy_act")
			elif u is XActor and int(u.actor_id) == 86 and sid == 5860:
				seq.append("zsf_counter_act")
		elif ty == "hit":
			var u = l.get("user")
			var sid := int((l.get("skill", {}) as Dictionary).get("id", 0))
			if u is XEnemy and sid == foe_skill:
				seq.append("enemy_hit")
			elif u is XActor and int(u.actor_id) == 86 and sid == 5860:
				if seq.is_empty() or seq[-1] != "zsf_counter_hit":
					seq.append("zsf_counter_hit")
	return seq


func _run_roshan_scene_once(per_seg: bool) -> Dictionary:
	XBattleStream.PER_SEGMENT = per_seg
	XBattleScene.PACE_GAPS = false
	XConfig.set_smart_ai(false)
	var s := _build_zsf_state(false)
	s.random_master = SEED_HEX
	var sc := TaijiScene.new()
	sc.forced_enemy_skill = 10613
	sc.setup(2029, true, false, {})
	var foe: XEnemy = sc.logic.enemies[0]
	var p: Array = (foe.data().params as Array).map(func(v): return float(v))
	p[0] += BIG_HP
	p[6] += 99999.0  # 肉山先出手
	foe.zq_ref = {"p": p, "k": 1.0}
	foe.param_mark_dirty()
	foe.param_refresh()
	foe.recover_all()
	sc.logic.actors[0].hp = sc.logic.actors[0].mhp
	add_child(sc)
	var t0 := Engine.get_physics_frames()
	while not sc.finished_probe and Engine.get_physics_frames() - t0 < 2400:
		await get_tree().physics_frame
	var out := {
		"done": sc.finished_probe,
		"order": _compact_hit_order(sc.enemy_play_logs, 10613),
		"v1204": int(s.variable(1204)),
		"enemy_hp": foe.hp,
		"zsf_hp": sc.logic.actors[0].hp,
		"mismatches": sc.stream_mismatches,
		"gates": sc.stream_gates,
		"has_2007": sc.logic.actors[0].is_state_affected(2007),
	}
	sc.queue_free()
	await get_tree().physics_frame
	return out


func _taiji_and_roshan_regression() -> void:
	# 1. 萌萌怪普攻命中自然挂 2007 的张三丰（奈叶不在场）：外层 nanoha_frame 保持完整、无脚本错误、反击生效且顺序正确
	var s1 := _build_zsf_state(false)
	var lg1 := TraceLogic.new()
	lg1.setup(3, s1, XBattleRandom.create(SEED_HEX))
	lg1.run_events()
	lg1.start_turn()
	var zsf1 := s1.actor(86)
	zsf1.param_refresh()
	var mob1: XEnemy = lg1.enemies[0]
	var mp1: Array = (mob1.data().params as Array).map(func(v): return float(v))
	mp1[0] += BIG_HP
	mob1.zq_ref = {"p": mp1, "k": 1.0}
	mob1.param_mark_dirty()
	mob1.param_refresh()
	mob1.recover_all()
	_check("taiji.mengmeng.natural_2007", zsf1.is_state_affected(2007), zsf1.state_ids)
	var logs1 := lg1.act(mob1, XDB.rec("Skills", 1), zsf1)
	var ord1 := _compact_hit_order(logs1, 1)
	_check("taiji.mengmeng.nanoha_ctx_intact", lg1.nanoha_after_exec.size() == 1 and bool(lg1.nanoha_after_exec[0].has_open) and bool(lg1.nanoha_after_exec[0].has_targets) and bool(lg1.nanoha_after_exec[0].open), lg1.nanoha_after_exec)
	_check("taiji.mengmeng.counter_and_order", lg1.seq_ce_trace.has(1605) and int(s1.variable(1204)) >= 1 and ord1 == ["enemy_act", "enemy_hit", "zsf_counter_act", "zsf_counter_hit"] and lg1.nanoha_frame.is_empty(), [lg1.seq_ce_trace, s1.variable(1204), ord1, lg1.nanoha_frame])

	# 2. 奈叶在场时，张三丰攻击触发进攻太极（敌方 2009→CE1607→嵌套 339）并击杀敌方：外层 nanoha_frame.targets 保留且奈叶获得共享击杀成长
	var s2 := _build_zsf_state(true)
	var lg2 := TraceLogic.new()
	lg2.setup(3, s2, XBattleRandom.create(SEED_HEX))
	lg2.run_events()
	lg2.start_turn()
	var zsf2 := s2.actor(86)
	var nh2 := s2.actor(108)
	var mhp0: float = nh2.mhp
	var mmp0: float = nh2.mmp
	_check("taiji.nanoha.natural_2009", lg2.enemies[0].is_state_affected(2009), lg2.enemies[0].state_ids)
	lg2.enemies[0].hp = 1.0
	lg2.act(zsf2, XDB.rec("Skills", 1), lg2.enemies[0])
	_check("taiji.nanoha.outer_targets_preserved", lg2.nanoha_after_exec.size() == 1 and int(lg2.nanoha_after_exec[0].targets_size) >= 1 and bool(lg2.nanoha_after_exec[0].has_targets), lg2.nanoha_after_exec)
	_check("taiji.nanoha.shared_kill_granted", lg2.enemies[0].is_dead() and nh2.mhp > mhp0 and nh2.mmp > mmp0, [lg2.enemies[0].is_dead(), nh2.mhp - mhp0, nh2.mmp - mmp0])

	# 3. 肉山乱拍（10613，3 段）命中自然挂 2007 的张三丰（无界面）：外层上下文完整，3 次命中与 3 次反击严格交替
	var s3 := _build_zsf_state(false)
	var lg3 := TraceLogic.new()
	lg3.setup(2029, s3, XBattleRandom.create(SEED_HEX))
	lg3.run_events()
	lg3.start_turn()
	var zsf3 := s3.actor(86)
	zsf3.param_refresh()
	var roshan3: XEnemy = lg3.enemies[0]
	var rp3: Array = (roshan3.data().params as Array).map(func(v): return float(v))
	rp3[0] += BIG_HP
	roshan3.zq_ref = {"p": rp3, "k": 1.0}
	roshan3.param_mark_dirty()
	roshan3.param_refresh()
	roshan3.recover_all()
	_check("roshan.hl.natural_2007", zsf3.is_state_affected(2007), zsf3.state_ids)
	var logs3 := lg3.act(roshan3, XDB.rec("Skills", 10613), zsf3)
	var ord3 := _compact_hit_order(logs3, 10613)
	var want_ord := [
		"enemy_act",
		"enemy_hit", "zsf_counter_act", "zsf_counter_hit",
		"enemy_hit", "zsf_counter_act", "zsf_counter_hit",
		"enemy_hit", "zsf_counter_act", "zsf_counter_hit",
	]
	_check("roshan.hl.nanoha_ctx_intact", lg3.nanoha_after_exec.size() == 1 and bool(lg3.nanoha_after_exec[0].has_open) and bool(lg3.nanoha_after_exec[0].has_targets), lg3.nanoha_after_exec)
	_check("roshan.hl.interleaved_order", lg3.seq_ce_trace == [1605, 1605, 1605] and int(s3.variable(1204)) >= 3 and ord3 == want_ord, [lg3.seq_ce_trace, s3.variable(1204), ord3])

	# 4. 肉山乱拍正式战斗场景（XBattleScene）：同步结算 vs 逐段流同序、严格交替、零失配
	var r_sync := await _run_roshan_scene_once(false)
	var r_seg := await _run_roshan_scene_once(true)
	_check("roshan.scene.both_done", r_sync.done and r_seg.done and r_sync.has_2007 and r_seg.has_2007, [r_sync, r_seg])
	_check("roshan.scene.interleaved_order", r_sync.order == want_ord and r_seg.order == want_ord and r_sync.v1204 >= 3 and r_seg.v1204 == r_sync.v1204, [r_sync.order, r_seg.order, r_sync.v1204, r_seg.v1204])
	_check("roshan.scene.stream_eq_sync", r_seg.mismatches == 0 and r_seg.gates == 3 and r_sync.enemy_hp == r_seg.enemy_hp and r_sync.zsf_hp == r_seg.zsf_hp, [r_sync, r_seg])
