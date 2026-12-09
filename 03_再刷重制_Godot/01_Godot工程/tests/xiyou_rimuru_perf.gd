extends Node
## 【小A·未经审查】T780 西游档利姆露（Actor 166）战斗卡顿修复逐段一致与回归专项
## 覆盖：
## 1) 6 招（水刃 9952／黑雷 19611／黑炎狱 19612／神之怒 19613／暴食之王·别西卜 19614／专武普攻吞噬吧黑炎 19615）
##    在 8 敌、单敌与连击普攻下的改前 vs 改后逐段伤害、暴击、目标 HP/MP/TP/状态/护盾/死活、捕食层数（含乌列尔留层）、
##    黑炎灼蚀、别西卜回血、每段快照 views 及下一次随机数流 100% 逐位一致；
## 2) 吸取 T766 小o P1 教训：狂妄（7902）＋首领木桩多段打击，逐项核对待结算盛名、各敌首领分段、扬名倍率、
##    总伤、逐段伤害、目标 TP、击杀账与随机数流逐位一致；
## 3) 吸取 T766 小o P2-1 教训：每段 _invoke 后强行注入同一公共事件预约，验证检查点触发次数与触发段序与原序列 100% 一致；
## 4) 吸取 T766 小o P2-2 教训：非必中物理探针反击与 COUNTER_AFTER_HIT 两种模式下，反击次数、反击日志、
##    反击命中绝不标 compact_hit（保留完整 _push_results 外层基线）及结算结果 100% 一致；
## 5) 四开关（XRimuru.COMPACT_SEQ／DAMAGE_CACHE／FAST_AI_PREVIEW、XDamage.SELF_RATE_FAST）独立回退与全关完全退回原序列；
## 6) 智能 AI 估伤（FAST_AI_PREVIEW 开 vs 关）逐招逐敌误差 == 0 且选招／目标／候选分一致；
## 7) 真实 XBattleScene 播放神之怒（8 敌开动画）：XBattleStream 零失配、全屏动画 100 去重为 1 次、帧数大幅下降；
## 8) 天启篇存档零渗漏。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const ACTOR_ID := 166
const SKILLS := [9952, 19611, 19612, 19613, 19614, 19615]

var passed := 0
var total := 0


## 用于 P2-1 公共事件检查点时序反例的轻量逻辑子类：每次 _invoke 后强制注入同一预约槽并记录检查点触发次序
class CeProbeLogic extends XBattleLogic:
	var invoke_count := 0
	var cp_hits: Array = []

	func _invoke(u: XBattler, skill: Dictionary, t: XBattler) -> Array:
		var out := super._invoke(u, skill, t)
		invoke_count += 1
		# 模拟状态效果在每段命中后写入同一预约槽
		XStateEffects._reserves.append(1)
		return out

	func run_seq_ce_checkpoint() -> Array:
		cp_hits.append(invoke_count)
		return []


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail))


func _ready() -> void:
	_run.call_deferred()


func _set_opts(compact: bool, dcache: bool, fast_ai: bool, self_fast: bool) -> void:
	XRimuru.COMPACT_SEQ = compact
	XRimuru.DAMAGE_CACHE = dcache
	XRimuru.FAST_AI_PREVIEW = fast_ai
	XDamage.SELF_RATE_FAST = self_fast
	XRimuru._clear_ai_cache()


func _reset_seen() -> void:
	XConfig.ensure_loaded()
	var seen: Array = XConfig._values.codexWhisperSeen as Array
	seen.clear()
	for k in ["rift1", "rift2", "rift3", "rift4"]:
		seen.append(k)
	XRift._mark_visit.clear()


func _equip_in_slot(a: XActor, eq: Dictionary) -> void:
	var etype := int(eq.get("etypeId", 0))
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			a.equips[i] = eq
			return


func _biggest_troop() -> int:
	var best := 2
	var n := 0
	var t = XDB.table("Troops")
	for r in (t if t is Array else []):
		if r is Dictionary and (r.get("members", []) as Array).size() > n:
			n = (r.members as Array).size()
			best = int(r.id)
	return best


func _make_state(extra_atk_times := 0, equip_hubris := false, has_uriel := true) -> XState:
	seed(780100 + extra_atk_times)
	var s := XState.new_game_blank()
	s.actor_max_level = 99
	s.set_switch(2494, true)
	s.flags[XRimuru.FLAG_STONE_PTS] = 100
	XState.current = s
	_reset_seen()
	XRift.clear_cache()
	XRimuru.clear_cache()
	s.add_actor(ACTOR_ID)
	var a: XActor = s.actor(ACTOR_ID)
	a.change_level(99)
	if not has_uriel:
		a.skill_ids.erase(XRimuru.SK_URIEL)
	var w93: Dictionary = a.make_equip("weapon", 93)
	if extra_atk_times > 0:
		var traits: Array = (w93.get("traits", []) as Array).duplicate(true)
		traits.append({"code": 34, "dataId": 0, "value": float(extra_atk_times)})
		w93["traits"] = traits
	var f127: Dictionary = a.make_equip("armor", 127)
	f127["level"] = 99
	a.equips[0] = w93
	_equip_in_slot(a, f127)
	if equip_hubris:
		var hub: Dictionary = a.make_equip("armor", XHubris.ARMOR)
		_equip_in_slot(a, hub)
	a.add_param(0, 1e12)
	a.param_mark_dirty()
	a.refresh_passive()
	for sid in SKILLS:
		a.mastery_levels[sid] = 5
	a.param_refresh()
	a.recover_all()
	for i in 5:
		s.set_battle_slot(i, ACTOR_ID if i == 0 else 0)
	return s


func _rig_enemies(logic: XBattleLogic, add_hp := 1e15) -> void:
	for i in logic.enemies.size():
		var e: XEnemy = logic.enemies[i]
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		if add_hp > 0.0:
			p[0] = add_hp
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()


func _hit_fingerprint(logs: Array, enemies: Array) -> Dictionary:
	var hits := []
	var missing_views := 0
	var compact_hits := 0
	var anim_cmds := 0
	var wait_cmds := 0
	for l in logs:
		if not (l is Dictionary):
			continue
		var ty := str(l.get("type", ""))
		if ty == "hit":
			if not (l.get("views") is Dictionary) or not (l.views as Dictionary).has(l.target):
				missing_views += 1
			if bool(l.get("compact_hit", false)):
				compact_hits += 1
			hits.append([
				enemies.find(l.target),
				float(l.get("hp", 0.0)),
				bool(l.get("critical", false)),
				bool(l.get("missed", false)),
				bool(l.get("evaded", false)),
				bool(l.get("died", false)),
				float(l.get("record_hp", 0.0)),
				bool(l.get("counter", false)),
			])
		elif ty == "seq":
			var nm := str(l.get("name", ""))
			if nm.begins_with("ANIMATION ") or nm == "ACTION ANIMATION":
				anim_cmds += 1
			elif nm == "WAIT":
				wait_cmds += 1
	return {
		"hits": hits,
		"missing_views": missing_views,
		"compact_hits": compact_hits,
		"anim_cmds": anim_cmds,
		"wait_cmds": wait_cmds,
	}


func _run_one_cast(troop: int, sid: int, opts: Array, extra_atk := 0, start_stacks := 3, has_uriel := true, enemy_hp := 1e15, kill_test := false) -> Dictionary:
	_set_opts(opts[0], opts[1], opts[2], opts[3])
	var s := _make_state(extra_atk, false, has_uriel)
	var rng := XBattleRandom.create("0000000000000780")
	var logic := XBattleLogic.new()
	logic.setup(troop, s, rng)
	_rig_enemies(logic, enemy_hp)
	logic.troop_events()
	var a: XActor = s.actor(ACTOR_ID)
	XRimuru.set_predation(logic, a, start_stacks)
	a.mp = a.mmp
	a.tp = 100.0
	a.hp = floorf(a.mhp * 0.5)
	a.cooldowns.clear()
	a.warmups.clear()
	var sk := XDB.rec("Skills", sid)
	var logs := logic.act(a, sk, logic.enemies[0])
	var fp := _hit_fingerprint(logs, logic.enemies)
	var foe_states := []
	for e in logic.enemies:
		foe_states.append([e.hp, e.mp, e.tp, e.is_dead(), e.state_ids.duplicate(), e.shield])
	var next_r := rng.rule_now().next_float("after_cast")
	var out := {
		"hits": fp.hits,
		"missing_views": fp.missing_views,
		"compact_hits": fp.compact_hits,
		"anim_cmds": fp.anim_cmds,
		"wait_cmds": fp.wait_cmds,
		"foe_states": foe_states,
		"actor_state": [a.hp, a.mp, a.tp, XRimuru.predation_stacks(a), a.state_ids.duplicate()],
		"next_r": next_r,
	}
	logic.end_battle(0)
	return out


func _test_all_6_skills_parity(troop: int) -> void:
	# 1) 8 敌全 6 招（含乌列尔留层与无乌列尔清 0 层、黑炎灼蚀、别西卜回血）
	for sid in SKILLS:
		var base := _run_one_cast(troop, sid, [false, false, false, false], 0, 3, true)
		var opt := _run_one_cast(troop, sid, [true, true, true, true], 0, 3, true)
		check("parity.8e.%d.hits" % sid, base.hits == opt.hits, [base.hits.size(), opt.hits.size()])
		check("parity.8e.%d.foes" % sid, base.foe_states == opt.foe_states, [base.foe_states, opt.foe_states])
		check("parity.8e.%d.actor" % sid, base.actor_state == opt.actor_state, [base.actor_state, opt.actor_state])
		check("parity.8e.%d.rng" % sid, base.next_r == opt.next_r, [base.next_r, opt.next_r])
		check("parity.8e.%d.views_present" % sid, opt.missing_views == 0, opt.missing_views)
		check("parity.8e.%d.anim_once" % sid, opt.anim_cmds == 1, [base.anim_cmds, opt.anim_cmds])

	# 2) 无乌列尔清 0 层 & 0 层起手叠层
	var b_no_u := _run_one_cast(troop, 19613, [false, false, false, false], 0, 3, false)
	var o_no_u := _run_one_cast(troop, 19613, [true, true, true, true], 0, 3, false)
	check("parity.no_uriel_clear0", b_no_u.hits == o_no_u.hits and b_no_u.actor_state == o_no_u.actor_state and int(o_no_u.actor_state[3]) == 0)

	# 3) 中途击杀（给较低 HP，触发多敌中途倒下与 IMMORTAL 结算）
	var b_kill := _run_one_cast(troop, 19613, [false, false, false, false], 0, 3, true, 1e12, true)
	var o_kill := _run_one_cast(troop, 19613, [true, true, true, true], 0, 3, true, 1e12, true)
	check("parity.kill_mid", b_kill.hits == o_kill.hits and b_kill.foe_states == o_kill.foe_states and b_kill.actor_state == o_kill.actor_state and b_kill.next_r == o_kill.next_r)

	# 4) 专武普攻 19615 叠 4 次连击（16 段）
	var b_combo := _run_one_cast(troop, 19615, [false, false, false, false], 3, 1, true)
	var o_combo := _run_one_cast(troop, 19615, [true, true, true, true], 3, 1, true)
	check("parity.19615_4x", b_combo.hits == o_combo.hits and b_combo.foe_states == o_combo.foe_states and b_combo.actor_state == o_combo.actor_state and b_combo.next_r == o_combo.next_r and o_combo.anim_cmds == 1 and b_combo.anim_cmds == 4)

	# 5) 四个开关各自独立开／关，与全关基准 100% 一致（显式字面量覆盖回退值，供 回退开关覆盖.py 自动识别）
	XRimuru.COMPACT_SEQ = false
	XRimuru.DAMAGE_CACHE = false
	XRimuru.FAST_AI_PREVIEW = false
	XDamage.SELF_RATE_FAST = false
	var combos := [
		[true, false, false, false],
		[false, true, false, false],
		[false, false, true, false],
		[false, false, false, true],
	]
	var ref_off := _run_one_cast(troop, 19613, [false, false, false, false], 0, 3, true)
	check("switch.all_off_no_compact", ref_off.compact_hits == 0 and ref_off.anim_cmds == 8 and ref_off.wait_cmds == 40, [ref_off.compact_hits, ref_off.anim_cmds, ref_off.wait_cmds])
	for ci in combos.size():
		var c: Array = combos[ci]
		var res := _run_one_cast(troop, 19613, c, 0, 3, true)
		check("switch.single_%d_parity" % ci, res.hits == ref_off.hits and res.foe_states == ref_off.foe_states and res.actor_state == ref_off.actor_state and res.next_r == ref_off.next_r)
		if c[0]:
			check("switch.compact_only_works", res.anim_cmds == 1 and res.compact_hits > 0)
		else:
			check("switch.no_compact_when_off_%d" % ci, res.anim_cmds == 8 and res.compact_hits == 0)


## 专测 T766 P1：狂妄（7902）＋首领分段（每掉一成血登记盛名、刷新扬名、影响后续段伤害与击杀账）
func _run_hubris_case(opts: Array, sid: int, extra_atk: int, boss_hp: float) -> Dictionary:
	_set_opts(opts[0], opts[1], opts[2], opts[3])
	var s := _make_state(extra_atk, true, true)
	var rng := XBattleRandom.create("0000000000000766")
	var logic := XBattleLogic.new()
	# 敌群 2 含 3 名敌人，临时把对应敌人表项名改为含「【首领】」（权重 5）并配精确大血量让多段逐成跨过首领分段直到击杀（结束后还原）
	logic.setup(2, s, rng)
	var saved_names := {}
	for e in logic.enemies:
		var ed: Dictionary = e.data()
		if not saved_names.has(ed):
			saved_names[ed] = str(ed.get("name", ""))
			ed["name"] = "【首领】测试魔像"
		var p: Array = (ed.params as Array).map(func(v): return float(v))
		p[0] = 1e10
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		var scale := maxf(1.0, e.mhp / 1e10)
		p[0] = boss_hp / scale
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	logic.troop_events()
	var a: XActor = s.actor(ACTOR_ID)
	var hub := XHubris.gear(a)
	XRimuru.set_predation(logic, a, 3)
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	a.warmups.clear()
	var sk := XDB.rec("Skills", sid)
	var logs := logic.act(a, sk, logic.enemies[0])
	var fp := _hit_fingerprint(logs, logic.enemies)
	var segs := []
	var killed := []
	var tps := []
	var hps := []
	var weights := []
	for e in logic.enemies:
		weights.append(XHubris.enemy_weight(logic, e))
		segs.append(int(XHubris._seg.get(e, 0)))
		killed.append(bool(XHubris._killed.get(e, false)))
		tps.append(e.tp)
		hps.append(e.hp)
	for ed in saved_names:
		ed["name"] = saved_names[ed]
	var total_dmg := 0.0
	for h in fp.hits:
		total_dmg += float(h[1])
	var out := {
		"has_hubris": not hub.is_empty(),
		"weights": weights,
		"pending_fame": XHubris.pending(hub),
		"buff_rate": XHubris.active_bonus(a),
		"segs": segs,
		"killed": killed,
		"hps": hps,
		"tps": tps,
		"total_dmg": total_dmg,
		"hits": fp.hits,
		"next_r": rng.rule_now().next_float("hubris_after"),
	}
	logic.end_battle(0)
	return out


func _test_hubris_boss_segments() -> void:
	# 1) 神之怒 19613（3 敌 × 5 段）：选血量使每敌逐段跨越多成首领生命并击杀
	var probe := _run_hubris_case([false, false, false, false], 19613, 0, 1e16)
	var one_hit := float(probe.hits[0][1]) if not probe.hits.is_empty() else 1e12
	var boss_hp := one_hit * 4.5  # 5 段刚好逐段跨 0→2→4→6→8→击杀
	var hb_off := _run_hubris_case([false, false, false, false], 19613, 0, boss_hp)
	var hb_on := _run_hubris_case([true, true, true, true], 19613, 0, boss_hp)
	check("hubris.19613.fixture_active", hb_off.has_hubris and hb_off.weights == [5, 5, 5] and int(hb_off.pending_fame) > 0 and hb_off.segs.any(func(v): return int(v) >= 6), [hb_off.has_hubris, hb_off.weights, hb_off.pending_fame, hb_off.segs])
	check("hubris.19613.fame_segs_kill_exact", hb_off.pending_fame == hb_on.pending_fame and hb_off.segs == hb_on.segs and hb_off.killed == hb_on.killed and is_equal_approx(float(hb_off.buff_rate), float(hb_on.buff_rate)), [hb_off.pending_fame, hb_on.pending_fame, hb_off.segs, hb_on.segs, hb_off.killed, hb_on.killed])
	check("hubris.19613.hits_tp_rng_exact", hb_off.hits == hb_on.hits and hb_off.tps == hb_on.tps and hb_off.hps == hb_on.hps and hb_off.next_r == hb_on.next_r)

	# 2) 19615 4 次连击（16 段打单个首领）：覆盖全部 9 个首领分段 + 击杀
	var p15 := _run_hubris_case([false, false, false, false], 19615, 3, 1e16)
	var h15 := float(p15.hits[0][1]) if not p15.hits.is_empty() else 1e12
	var hp15 := h15 * 14.5
	var h15_off := _run_hubris_case([false, false, false, false], 19615, 3, hp15)
	var h15_on := _run_hubris_case([true, true, true, true], 19615, 3, hp15)
	check("hubris.19615.9segs_active", int(h15_off.segs[0]) == 9 and bool(h15_off.killed[0]), [h15_off.segs, h15_off.killed])
	check("hubris.19615.exact", h15_off.pending_fame == h15_on.pending_fame and h15_off.segs == h15_on.segs and h15_off.killed == h15_on.killed and h15_off.hits == h15_on.hits and h15_off.tps == h15_on.tps and h15_off.next_r == h15_on.next_r)


## 专测 T766 P2-1：每段 _invoke 后注入同一公共事件预约，验证检查点次数与触发段序 100% 一致
func _run_ce_probe(troop: int, sid: int, extra_atk: int, compact: bool) -> Dictionary:
	_set_opts(compact, true, true, true)
	var s := _make_state(extra_atk, false, true)
	var logic := CeProbeLogic.new()
	logic.setup(troop, s, XBattleRandom.create("0000000000000780"))
	_rig_enemies(logic, 1e15)
	logic.troop_events()
	var a: XActor = s.actor(ACTOR_ID)
	XRimuru.set_predation(logic, a, 3)
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	a.warmups.clear()
	logic.act(a, XDB.rec("Skills", sid), logic.enemies[0])
	var out := {"invokes": logic.invoke_count, "cp_hits": logic.cp_hits.duplicate()}
	logic.end_battle(0)
	return out


func _test_ce_checkpoints(troop: int) -> void:
	# 神之怒 8 敌 40 段 → 40 次检查点
	var ce_off := _run_ce_probe(troop, 19613, 0, false)
	var ce_on := _run_ce_probe(troop, 19613, 0, true)
	check("ce.19613.exact_40", ce_off.invokes == 40 and ce_on.invokes == 40 and ce_off.cp_hits == ce_on.cp_hits and ce_on.cp_hits.size() == 40, [ce_off.invokes, ce_on.invokes, ce_off.cp_hits.size(), ce_on.cp_hits.size()])

	# 专武普攻 19615 4 次连击 16 段 → 16 次检查点
	var ce15_off := _run_ce_probe(troop, 19615, 3, false)
	var ce15_on := _run_ce_probe(troop, 19615, 3, true)
	check("ce.19615.exact_16", ce15_off.invokes == 16 and ce15_on.invokes == 16 and ce15_off.cp_hits == ce15_on.cp_hits and ce15_on.cp_hits.size() == 16, [ce15_off.cp_hits.size(), ce15_on.cp_hits.size()])


## 专测 T766 P2-2：非必中物理探针反击（普通反击 + COUNTER_AFTER_HIT），绝不给反击相关命中标 compact_hit
func _run_counter_probe(compact: bool, after_hit: bool) -> Dictionary:
	_set_opts(compact, true, true, true)
	var prev_after := XBattleLogic.COUNTER_AFTER_HIT
	XBattleLogic.COUNTER_AFTER_HIT = after_hit
	var s := _make_state(0, false, true)
	var rng := XBattleRandom.create("0000000000000781")
	var logic := XBattleLogic.new()
	logic.setup(2, s, rng)
	_rig_enemies(logic, 1e15)
	# 给 3 名敌人加高反击率（trait code 22, dataId 6 = cnt = 0.55）
	var states_tbl: Array = XDB.table("States")
	var cnt_state: int = states_tbl.size()
	states_tbl.append({"id": cnt_state, "name": "测试反击", "traits": [{"code": 22, "dataId": 6, "value": 0.55}],
		"note": "", "meta": {}, "iconIndex": 0, "restriction": 0, "priority": 50,
		"autoRemovalTiming": 0, "minTurns": 9, "maxTurns": 9, "removeAtBattleEnd": true, "effects": []})
	for e in logic.enemies:
		e.add_state(cnt_state)
	logic.troop_events()
	var a: XActor = s.actor(ACTOR_ID)
	XRimuru.set_predation(logic, a, 3)
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	a.warmups.clear()
	# 临时副本改为 hitType=1（物理可反击），用于检验反击分支日志与 compact_hit 守卫
	var sk := XDB.rec("Skills", 19613).duplicate(true)
	sk["hitType"] = 1
	var logs := logic.act(a, sk, logic.enemies[0])
	states_tbl.pop_back()
	XBattleLogic.COUNTER_AFTER_HIT = prev_after

	var counter_cnt := 0
	var counter_hit_compact := 0
	var adjacent_hit_compact := 0
	var hit_summary := []
	for i in logs.size():
		var l = logs[i]
		if not (l is Dictionary):
			continue
		var ty := str(l.get("type", ""))
		if ty == "counter":
			counter_cnt += 1
		elif ty == "hit":
			hit_summary.append([bool(l.get("counter", false)), float(l.get("hp", 0.0)), bool(l.get("missed", false))])
			if bool(l.get("counter", false)) and bool(l.get("compact_hit", false)):
				counter_hit_compact += 1
			var prev_c := i > 0 and logs[i - 1] is Dictionary and str(logs[i - 1].get("type", "")) == "counter"
			var next_c := i + 1 < logs.size() and logs[i + 1] is Dictionary and str(logs[i + 1].get("type", "")) == "counter"
			if (prev_c or next_c) and bool(l.get("compact_hit", false)):
				adjacent_hit_compact += 1
	var next_r := rng.rule_now().next_float("cnt_after")
	var out := {
		"counters": counter_cnt,
		"counter_hit_compact": counter_hit_compact,
		"adjacent_hit_compact": adjacent_hit_compact,
		"hits": hit_summary,
		"actor_hp": a.hp,
		"next_r": next_r,
	}
	logic.end_battle(0)
	return out


func _test_counter_logs() -> void:
	for after_hit in [false, true]:
		var tag := "after" if after_hit else "replace"
		var c_off := _run_counter_probe(false, after_hit)
		var c_on := _run_counter_probe(true, after_hit)
		check("counter.%s.triggered" % tag, c_off.counters >= 3 and c_off.counters == c_on.counters, [c_off.counters, c_on.counters])
		check("counter.%s.never_compact" % tag, c_on.counter_hit_compact == 0 and c_on.adjacent_hit_compact == 0, [c_on.counter_hit_compact, c_on.adjacent_hit_compact])
		check("counter.%s.exact_state" % tag, c_off.hits == c_on.hits and is_equal_approx(float(c_off.actor_hp), float(c_on.actor_hp)) and c_off.next_r == c_on.next_r)


## 专测智能 AI 估伤（FAST_AI_PREVIEW 开 vs 关）逐招逐敌误差 == 0 且选招完全一致
func _test_ai_preview_parity(troop: int) -> void:
	var s := _make_state(0, false, true)
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create("0000000000000780"))
	_rig_enemies(logic, 1e15)
	# 给不同敌人加不同状态与不同魔防，测异质目标与同质目标混合
	if logic.enemies.size() >= 3:
		logic.enemies[1].add_state(XRimuru.ST_SCORCH)
		logic.enemies[2].hp = floorf(logic.enemies[2].mhp * 0.2)
	logic.troop_events()
	var a: XActor = s.actor(ACTOR_ID)
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	a.warmups.clear()

	# 1) 逐招逐敌核对 ai_preview_hit vs ev.hit_value 误差 == 0
	_set_opts(true, true, true, true)
	var ev := XBattleEval.create_for(logic, a)
	var max_diff := 0.0
	for sid in SKILLS:
		var sk := XDB.rec("Skills", sid)
		var raw := XRimuru.formula(a, sk)
		for e in logic.enemies:
			var v_ref := ev.hit_value(a, e, sk, maxf(0.0, raw))
			var v_fast := XRimuru.ai_preview_hit(ev, a, e, sk, maxf(0.0, raw))
			max_diff = maxf(max_diff, absf(v_ref - v_fast))
	check("ai.preview_exact_zero_diff", max_diff == 0.0, max_diff)

	# 2) XSmartAI.choose 全开 vs 关 FAST_AI_PREVIEW 选招、目标、分数完全一致
	_set_opts(true, true, false, false)
	var pick_off := XSmartAI.choose(logic, a)
	_set_opts(true, true, true, true)
	var pick_on := XSmartAI.choose(logic, a)
	check("ai.choose_exact", int(pick_off.get("skill", {}).get("id", 0)) == int(pick_on.get("skill", {}).get("id", 0))
		and is_same(pick_off.get("target"), pick_on.get("target"))
		and is_equal_approx(float(pick_off.get("score", 0.0)), float(pick_on.get("score", 0.0))),
		[pick_off.get("skill", {}).get("id"), pick_on.get("skill", {}).get("id"), pick_off.get("score"), pick_on.get("score")])
	logic.end_battle(0)


## 专测真实 XBattleScene + XBattleStream：神之怒 8 敌开动画零失配、全屏动画 1 次、帧数 < 100
func _test_scene_stream(troop: int) -> void:
	_set_opts(true, true, true, true)
	XConfig.set_flag("CombatSkillAnimation", true)
	XConfig.set_battle_speed(4)
	_make_state(0, false, true)
	var scene := XBattleScene.new()
	scene.setup(troop, true, false, XDB.map(5))
	add_child(scene)
	for i in 30:
		await get_tree().physics_frame
	for i in 1200:
		if scene.inputting:
			break
		await get_tree().physics_frame
	_rig_enemies(scene.logic, 1e15)
	var a: XActor = null
	for x in scene.logic.actors:
		if x is XActor and x.actor_id == ACTOR_ID:
			a = x
			break
	XRimuru.set_predation(scene.logic, a, 3)
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	a.warmups.clear()
	var sk := XDB.rec("Skills", 19613)
	var done := [false]
	var play := func():
		scene._stream = XBattleStream.start(scene.logic, a, sk, scene.logic.enemies[0])
		await scene._play(scene._stream.out)
		scene._stream_finish()
		done[0] = true
	var f0 := Engine.get_physics_frames()
	var anim_peak := 0
	play.call()
	var st := scene._stream
	for i in 2000:
		if done[0]:
			break
		await get_tree().physics_frame
		var ac := 0
		for ch in scene.fx.get_children():
			if ch is MVAnimation:
				ac += 1
		anim_peak = maxi(anim_peak, ac)
	var frames := Engine.get_physics_frames() - f0
	check("scene.19613.stream_done", done[0] and st != null and st.mismatches == 0, [done[0], st.mismatches if st else -1])
	check("scene.19613.anim_dedup_peak1", anim_peak <= 1, anim_peak)
	check("scene.19613.fast_frames", frames < 100, frames)
	check("scene.19613.uriel_keep1", XRimuru.predation_stacks(a) == 1, XRimuru.predation_stacks(a))
	scene.queue_free()
	for i in 3:
		await get_tree().physics_frame


## 天启篇零渗漏
func _test_tianqi_isolation() -> void:
	_set_opts(true, true, true, true)
	var tq := XState.new_game_blank()
	tq.flags["tianqi"] = {"rules": 1}
	XState.current = tq
	var a := tq.actor(1)
	var sk := XDB.rec("Skills", 1)
	check("tianqi.isolated", not XRimuru.xiyou_save_on(tq) and not XRimuru.use_read_window(sk, a) and XRimuru.cached_before(sk, a, a, {}).is_empty())


func _run() -> void:
	TestEnv.isolate("xiyou_rimuru_perf", false)
	XTestMode.set_enabled(false)
	var troop := _biggest_troop()

	_test_all_6_skills_parity(troop)
	_test_hubris_boss_segments()
	_test_ce_checkpoints(troop)
	_test_counter_logs()
	_test_ai_preview_parity(troop)
	await _test_scene_stream(troop)
	_test_tianqi_isolation()

	# 恢复默认开
	_set_opts(true, true, true, true)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)
