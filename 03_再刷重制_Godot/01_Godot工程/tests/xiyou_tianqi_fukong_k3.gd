extends Node
## T649 芙空 K3 异化路（35 级觉醒，副物理）专项：
## 1) 异化路 6 主动 7 被动按卡落地（设定 v2.3 3.3），逻辑在新文件 tianqi_fukong_alien.gd（XTianqiFukongAlien）；
## 2) 敌方侵蚀 0～5 成环，完整实跑 4.3 六回合逐回合层数表（0→2→3→4→5→3→5→0→1→2→4→5→0）；
## 3) 引爆按每层原伤害 30%（与行动前侵蚀每层 30% 同口径）；
## 4) 只管天启篇，西游档零改动（XTianqi.active 守卫，角色对西游档隐藏，ENABLED 开关可回退）；
## 5) 状态号 11530～11535（在 11530～11539 内），内部隐藏技能号 11570～11573（在 11570～11579 内）；
## 6) 不做 35 级自动觉醒，只留路线接口（flags.tianqi.fukong.route＝"alien"）；战斗对象用弱引用 _logic_ref。

const A := preload("res://modes/xiyou/core/tianqi_fukong_alien.gd")

var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _new_tianqi_state() -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	return s


func _make_logic(s: XState, actor_ids: Array, troop_id := 2) -> XBattleLogic:
	XState.current = s
	s.party.clear()
	s.battle_slots.clear()
	for id in actor_ids:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	var logic := XBattleLogic.new()
	logic.elite_roll = 100.0
	logic.setup(troop_id, s)
	return logic


func _make_tanky(logic: XBattleLogic) -> void:
	for e in logic.enemies:
		e.add_param(0, 99999999.0)
		e.param_refresh()
		e.hp = e.mhp


static var _multi_cache := 0
static var _solo_cache := 0


func _solo_troop(s: XState) -> int:
	if _solo_cache > 0:
		return _solo_cache
	for tid in range(1, 200):
		var l := XBattleLogic.new()
		l.elite_roll = 100.0
		l.setup(tid, s)
		var n: int = l.enemies.size()
		l.end_battle()
		if n == 1:
			_solo_cache = tid
			return tid
	return 1


func _multi_troop(s: XState) -> int:
	if _multi_cache > 0:
		return _multi_cache
	for tid in range(2, 200):
		var l := XBattleLogic.new()
		l.elite_roll = 100.0
		l.setup(tid, s)
		var n: int = l.enemies.size()
		l.end_battle()
		if n >= 3:
			_multi_cache = tid
			return tid
	return 2


func _alien_battle(s: XState, level: int, multi := false) -> XBattleLogic:
	var fk := s.actor(181)
	fk.change_level(level)
	XTianqiFukong.set_fukong_route(fk, "alien")
	var troop := _multi_troop(s) if multi else _solo_troop(s)
	var logic := _make_logic(s, [181], troop)
	if not multi and logic.enemies.size() > 1:
		logic.enemies = [logic.enemies[0]]
	_make_tanky(logic)
	var a := _fk(logic)
	if a.state_ids.has(1):
		logic._state_remove(a, 1)
	a.hp = a.mhp
	a.cooldowns.clear()
	logic.turn = 1
	logic._acted = {}
	logic.current_order = []
	return logic


func _advance_turn(logic: XBattleLogic, turn_no: int) -> void:
	logic.turn = turn_no
	logic._acted = {}
	logic.current_order = []
	for a in logic.actors:
		a.update_cooldowns()
	XTianqiFukong.start_turn(logic)


func _fk(logic: XBattleLogic) -> XActor:
	return logic.actors[0]


func _hits_in(logs: Array, skill_id := -1) -> Array:
	return logs.filter(func(l):
		if not (l is Dictionary) or str(l.get("type", "")) != "hit":
			return false
		if skill_id > 0:
			return int(l.get("skill", {}).get("id", 0)) == skill_id
		return true)


func _has_text(logs: Array, t: String) -> bool:
	return logs.any(func(l): return l is Dictionary and str(l.get("text", "")).contains(t))


func _dummy_enemy_skill(state_id := 0, debuff_pid := -1) -> Dictionary:
	var effects := []
	if state_id > 0:
		effects.append({"code": 21, "dataId": state_id, "value1": 1.0, "value2": 0.0})
	if debuff_pid >= 0:
		effects.append({"code": 32, "dataId": debuff_pid, "value1": 2.0, "value2": 0.0})
	return {
		"id": 99901,
		"name": "测试敌技",
		"stypeId": 1,
		"scope": 1,
		"hitType": 0,
		"repeats": 1,
		"mpCost": 0,
		"tpCost": 0,
		"tpGain": 0,
		"animationId": 0,
		"note": "",
		"meta": {},
		"effects": effects,
		"damage": {"type": 1, "elementId": 0, "formula": "1", "formulaGd": "1", "critical": false, "variance": 0,
			"formulaProgram": {"version": 1, "status": "pure", "steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 1.0}}], "result": "completion"}},
	}


func _run() -> void:
	XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
	XMessageBox.auto = true
	XTianqiFukong.ENABLED = true
	A.ENABLED = true
	XTianqiFukong.clear_cache()
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}

	_test_route_and_db()
	_test_thrusts_bloodjet_bloodfeed()
	_test_sweep_detonate_30pct_and_extra()
	_test_symbiosis_pulse_engine()
	_test_phantom_and_finale()
	_test_erosion_before_after_and_expire()
	_test_convert_crit_overflow_and_phoenix()
	_test_cycle_4_3_exact()
	_test_before_action_order_and_co_team()
	_test_xiyou_guard_and_weakref()

	XTianqiPlaceholders.unlock_override = {}
	XTianqiFukong.ENABLED = true
	A.ENABLED = true
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 1. 路线接口（不自动觉醒）、技能表、号段与数据库 ----

func _test_route_and_db() -> void:
	var s := _new_tianqi_state()
	XTianqi._joining = true
	s.add_actor(181)
	XTianqi._joining = false
	var fk := s.actor(181)
	fk.change_level(35)
	check("no_auto_awaken_at_35", XTianqiFukong.route_of(s) == "base" and XTianqiFukong.form_of(fk) == "fukong_base", [XTianqiFukong.route_of(s), XTianqiFukong.form_of(fk)])
	XTianqiFukong.set_fukong_route(fk, "alien")
	fk.change_level(65)
	check("alien_route_form_6a_7p", XTianqiFukong.form_of(fk) == "fukong_alien"
		and XTianqiFukong.active_skill_ids(fk).size() == 6
		and XTianqiFukong.passive_skill_ids(fk).size() == 7
		and XTianqiFukong.skill_bar_count(fk) == 6
		and fk.attack_skill_id() == A.THRUSTS, [XTianqiFukong.active_skill_ids(fk).size(), XTianqiFukong.passive_skill_ids(fk).size()])
	fk.change_level(34)
	check("alien_below_35_stays_base", XTianqiFukong.form_of(fk) == "fukong_base")
	fk.change_level(65)
	# 存读档保留 alien
	var d = JSON.parse_string(JSON.stringify(s.to_dict()))
	var s2 := XState.from_dict(d)
	XState.current = s2
	check("alien_route_survives_reload", XTianqiFukong.route_of(s2) == "alien" and XTianqiFukong.form_of(s2.actor(181)) == "fukong_alien")
	XState.current = s
	# 号段 11530～11539 状态与 11570～11579 内部技能
	var st_ok := true
	for sid in A.STATE_IDS:
		var st := XDB.rec("States", sid)
		st_ok = st_ok and sid >= 11530 and sid <= 11539 and int(st.get("id", 0)) == sid and str(st.get("name", "")) != "" and XTianqiFukong._state_cache.has(sid)
	check("alien_states_11530_11539_cached", st_ok)
	check("pulse_state_agi_30pct", (XDB.rec("States", A.ST_PULSE).get("traits", []) as Array).any(func(tr): return int(tr.code) == XBattler.TRAIT_PARAM and int(tr.dataId) == 6 and is_equal_approx(float(tr.value), 1.30)))
	var sk_ok := true
	for kid in A.HIDDEN_SKILLS:
		var sk := XDB.rec("Skills", kid)
		sk_ok = sk_ok and kid >= 11570 and kid <= 11579 and int(sk.get("id", 0)) == kid and str(sk.get("note", "")).contains("<Hide in Battle>")
	check("alien_hidden_skills_11570_11579", sk_ok)
	check("erosion_tick_and_detonate_certain_hit", int(XDB.rec("Skills", A.SK_EROSION_TICK).get("hitType", -1)) == 0 and int(XDB.rec("Skills", A.SK_EROSION_DETONATE).get("hitType", -1)) == 0)
	check("alien_multi_skills_no_yepseq", not XDB.rec("Skills", A.THRUSTS).has("yepSeq") and not XDB.rec("Skills", A.PULSE_SWEEP).has("yepSeq") and not XDB.rec("Skills", A.PHANTOM).has("yepSeq"))
	check("alien_numbers_settled_t662", str(A.NUMBERS_T662.status) == "T662已定值"
			and int(XDB.rec("Skills", A.BLOOD_JET).get("repeats", 0)) == A.BLOOD_JET_HITS
			and int(XDB.rec("Skills", A.FINALE).get("repeats", 0)) == A.FINALE_HITS)
	# 异化路不再使用龙气
	var logic := _alien_battle(s, 65)
	var u := _fk(logic)
	XTianqiFukong.add_qi(logic, u, 3)
	check("alien_no_qi_states", not u.state_ids.has(XTianqiFukong.ST_QI_1) and not u.state_ids.has(XTianqiFukong.ST_QI_3) and not u.state_ids.has(XTianqiFukong.ST_QI_ACTIVE))
	logic.end_battle()


# ---- 2. 翼刃连刺、血色逆喷射（回旋斩不连锁）、以战养血 ----

func _test_thrusts_bloodjet_bloodfeed() -> void:
	var s := _new_tianqi_state()
	var logic := _alien_battle(s, 65)
	var fk := _fk(logic)
	var e = logic.enemies[0]
	# 翼刃连刺：非脉动 3 段，单体侵蚀 0→2（多段不重复挂）
	var logs := logic.act(fk, XDB.rec("Skills", A.THRUSTS), e)
	check("thrusts_3_hits_non_pulse", _hits_in(logs, A.THRUSTS).size() == 3, _hits_in(logs, A.THRUSTS).size())
	check("thrusts_adds_2_erosion", A.erosion(e) == 2 and e.state_ids.has(A.ST_EROSION_2), A.erosion(e))
	# 血色逆喷射对 0 层目标：扣 10% 当前生命，不追加回旋斩，命中后挂 1 层
	A.clear_all_erosion(logic)
	fk.hp = fk.mhp
	var hp0 := float(fk.hp)
	var logs_no_er := logic.act(fk, XDB.rec("Skills", A.BLOOD_JET), e)
	check("bloodjet_no_spin_when_0_erosion", _hits_in(logs_no_er, A.SK_SPIN_SLASH).is_empty() and A.erosion(e) == 1, [A.erosion(e)])
	# 目标现在 1 层侵蚀 → 血色逆喷射追加翼刃回旋斩 1 次，且不重复挂侵蚀（1→2 不是 1→3）
	fk.cooldowns.erase(A.BLOOD_JET)
	logic.turn = 2
	var logs_with_er := logic.act(fk, XDB.rec("Skills", A.BLOOD_JET), e)
	check("bloodjet_spin_slash_once_no_extra_erosion", _hits_in(logs_with_er, A.SK_SPIN_SLASH).size() == 1 and A.erosion(e) == 2, [_hits_in(logs_with_er, A.SK_SPIN_SLASH).size(), A.erosion(e)])
	# 1 点生命放血色逆喷射 + 以战养血扣血不会扣死（至少留 1 点）；且以战养血在场上有侵蚀敌人时 15% 回血
	fk.cooldowns.erase(A.BLOOD_JET)
	logic.turn = 3
	fk.hp = 1.0
	logic.act(fk, XDB.rec("Skills", A.BLOOD_JET), e)
	check("bloodjet_bloodfeed_keeps_alive_and_heals", fk.is_alive() and float(fk.hp) >= 1.0, fk.hp)
	# 纯测试以战养血 3% 扣血（0 侵蚀、无回血技能共生/防御）
	A.clear_all_erosion(logic)
	fk.hp = 1.0
	logic.turn = 4
	logic.act(fk, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), fk)
	check("bloodfeed_cost_keeps_1hp", fk.is_alive() and float(fk.hp) >= 1.0, fk.hp)
	fk.hp = fk.mhp
	var full_hp := float(fk.hp)
	logic.turn = 5
	logic.act(fk, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), fk)
	check("bloodfeed_cost_3pct_mhp", is_equal_approx(float(fk.hp), full_hp - floorf(float(fk.mhp) * A.BLOODFEED_HP_COST)), [fk.hp, full_hp])
	# 吸血验证：把血量降到半血，打带侵蚀敌人后应回血（大于仅扣 3% 后的值）
	A.set_erosion(logic, e, 3, fk)
	fk.hp = floorf(float(fk.mhp) * 0.5)
	var before_heal := float(fk.hp)
	logic.turn = 6
	var hlogs := logic.act(fk, XDB.rec("Skills", A.THRUSTS), e)
	var dealt := 0.0
	for h in _hits_in(hlogs):
		dealt += float(h.get("hp", 0.0))
	check("bloodfeed_drains_15pct_with_erosion", dealt > 0.0 and float(fk.hp) > before_heal - floorf(float(fk.mhp) * A.BLOODFEED_HP_COST), [dealt, before_heal, fk.hp])
	logic.end_battle()


# ---- 3. 脉动爆发·横扫、引爆 30% 原伤害口径、再动上限 ----

func _test_sweep_detonate_30pct_and_extra() -> void:
	var s := _new_tianqi_state()
	var logic := _alien_battle(s, 65, true)
	var fk := _fk(logic)
	var e0 = logic.enemies[0]
	var e1 = logic.enemies[1]
	# 公式核对：侵蚀行动前每层 30% 与引爆每层 30% 完全同口径
	A._derived = {"coef": A.EROSION_COEF * 2.0, "kind": "detonate"}
	var f_det := XTianqiFukong.formula(fk, e0, XDB.rec("Skills", A.SK_EROSION_DETONATE))
	A._derived = {"coef": A.EROSION_COEF * 2.0, "kind": "erosion_tick"}
	var f_tick := XTianqiFukong.formula(fk, e0, XDB.rec("Skills", A.SK_EROSION_TICK))
	A._derived = {}
	var expected := float(fk.atk) * 0.60 * XTianqiSkills.level_scale(fk)
	check("detonate_formula_matches_30pct_per_layer", is_equal_approx(f_det, f_tick) and is_equal_approx(f_det, expected), [f_det, f_tick, expected])
	# 实跑伤害比对（禁用暴击：把敌人暴闪抬高，比较 1 层行动前掉血 vs 横扫引爆 2 层伤害 ≈ 2 倍）
	for e in logic.enemies:
		e.add_param(3, 500.0)
		e.param_refresh()
		e.set_meta(XTianqiCombat.META_CRIT_IMMUNE, true)  # T696：天启篇暴闪有封顶，抬参数压不住暴击（偶发 1.5× 致 82/83），改用免暴击标记
	# 先测 1 层行动前掉血
	A.set_erosion(logic, e0, 1, fk)
	var t_logs := A.before_action(logic, e0)
	var tick1_hits := _hits_in(t_logs, A.SK_EROSION_TICK)
	var tick1_dmg := float(tick1_hits[0].get("hp", 0.0)) if not tick1_hits.is_empty() else 0.0
	# 再测 2 层引爆（直接经 _detonate 结算，对比 2×1 层，考虑到 2 层比 1 层多 +3% 侵蚀增伤 → 约 2.058×）
	A.set_erosion(logic, e0, 2, fk)
	var d_logs := A._detonate(logic, fk, e0, 2)
	var det2_hits := _hits_in(d_logs, A.SK_EROSION_DETONATE)
	var det2_dmg := float(det2_hits[0].get("hp", 0.0)) if not det2_hits.is_empty() else 0.0
	check("detonate_damage_scales_30pct_per_layer", tick1_dmg > 0.0 and det2_dmg > tick1_dmg * 1.5 and A.erosion(e0) == 0, [tick1_dmg, det2_dmg, A.erosion(e0), tick1_hits[0].get("critical") if not tick1_hits.is_empty() else null, det2_hits[0].get("critical") if not det2_hits.is_empty() else null])
	# 横扫顺序：先打 3 段全体（首段挂 1 层），再引爆每目标最多 2 层；合计引爆 ≥2 触发再动
	A.clear_all_erosion(logic)
	A.set_erosion(logic, e0, 5, fk)
	A.set_erosion(logic, e1, 1, fk)
	logic.turn = 2
	logic.current_order = []
	var sw_logs := logic.act(fk, XDB.rec("Skills", A.PULSE_SWEEP), e0)
	check("sweep_3_hits_per_enemy", _hits_in(sw_logs, A.PULSE_SWEEP).size() == 3 * logic.enemies.size(), _hits_in(sw_logs, A.PULSE_SWEEP).size())
	check("sweep_order_apply_then_detonate", A.erosion(e0) == 3 and A.erosion(e1) == 0, [A.erosion(e0), A.erosion(e1)])
	check("sweep_extra_action_on_ge2", not logic.current_order.is_empty() and is_same(logic.current_order[0], fk), logic.current_order.size())
	# 同回合再动出来再放横扫：本回合已再动过，不再触发第二次再动
	logic.current_order.clear()
	fk.cooldowns.erase(A.PULSE_SWEEP)
	A.set_erosion(logic, e0, 5, fk)
	logic.act(fk, XDB.rec("Skills", A.PULSE_SWEEP), e0)
	check("sweep_no_second_extra_same_turn", logic.current_order.is_empty())
	# 单怪仅引爆 1 层（<2）不触发再动
	logic.end_battle()
	var logic1 := _alien_battle(s, 65, false)
	var fk1 := _fk(logic1)
	var solo = logic1.enemies[0]
	A.clear_all_erosion(logic1)
	logic1.turn = 1
	logic1.current_order = []
	logic1.act(fk1, XDB.rec("Skills", A.PULSE_SWEEP), solo)
	check("sweep_detonate_1_no_extra", A.erosion(solo) == 0 and logic1.current_order.is_empty(), [A.erosion(solo), logic1.current_order.size()])
	logic1.end_battle()


# ---- 4. 共生吸气、脉动（3 回合/速度 +30%/缩冷却/5 段连刺/多段无视防御 15%）、超高速引擎 ----

func _test_symbiosis_pulse_engine() -> void:
	var s := _new_tianqi_state()
	var logic := _alien_battle(s, 65, true)
	var fk := _fk(logic)
	var sym := XDB.rec("Skills", A.SYMBIOSIS)
	# 条件：全场侵蚀合计 ≥3 才可用
	A.set_erosion(logic, logic.enemies[0], 2, fk)
	check("symbiosis_needs_3_erosion", not XTianqiFukong.meets(fk, sym))
	# 3 个敌人各 4 层＝12 层 → 吸走全场，最多算 10 层（护盾 30% mhp、暴伤 +50%）
	for i in range(mini(3, logic.enemies.size())):
		A.set_erosion(logic, logic.enemies[i], 4, fk)
	check("symbiosis_meets_at_12", XTianqiFukong.meets(fk, sym))
	fk.cooldowns[A.BLOOD_JET] = 2.0
	fk.cooldowns[A.PHANTOM] = 5.0
	var agi_before := float(fk.agi)
	logic.turn = 4
	logic.current_order = []
	logic.act(fk, sym, fk)
	check("symbiosis_clears_all_erosion", A.total_erosion(logic) == 0)
	check("symbiosis_cap_10_shield_cdmg", is_equal_approx(float(fk.shield), floorf(float(fk.mhp) * 0.30)) and is_equal_approx(A.pulse_cdmg(fk), 0.50), [fk.shield, A.pulse_cdmg(fk)])
	check("pulse_active_and_agi_30pct", A.is_pulse(fk) and float(fk.agi) > agi_before * 1.25, [agi_before, fk.agi])
	check("pulse_cuts_other_cds_not_self", is_equal_approx(float(fk.cooldowns.get(A.BLOOD_JET, 0.0)), 1.0)
		and is_equal_approx(float(fk.cooldowns.get(A.PHANTOM, 0.0)), 4.0)
		and int(fk.cooldowns.get(A.SYMBIOSIS, 0)) >= 5, fk.cooldowns)
	check("symbiosis_grants_extra_action", not logic.current_order.is_empty() and is_same(logic.current_order[0], fk))
	# 脉动中翼刃连刺变为 5 段，且多段招无视 15% 防御，单段招不无视
	logic.current_order.clear()
	var t_logs := logic.act(fk, XDB.rec("Skills", A.THRUSTS), logic.enemies[0])
	check("pulse_thrusts_5_hits", _hits_in(t_logs, A.THRUSTS).size() == 5, _hits_in(t_logs, A.THRUSTS).size())
	check("engine_next_turn_first_after_multi", logic.has_meta(XTianqiFukong.META_NEXT_FIRST))
	# 本回合已由共生吸气再动过 → 引擎不再触发第二次再动
	check("engine_no_second_extra_on_symbiosis_turn", logic.current_order.is_empty())
	var ops_multi := A.damage_ops(XDB.rec("Skills", A.THRUSTS), fk, logic.enemies[0])
	var ops_single := A.damage_ops(XDB.rec("Skills", A.BLOOD_JET), fk, logic.enemies[0])
	check("pulse_multi_ignores_15pct_def", ops_multi.any(func(o): return o.field == "physicalDefenseRate" and is_equal_approx(float(o.value), 0.85))
		and not ops_single.any(func(o): return o.field == "physicalDefenseRate"), [ops_multi, ops_single])
	# 回合 5（脉动第 2 回合）：翼刃连刺 5 段，本回合未再动 → 触发超高速引擎再动！
	_advance_turn(logic, 5)
	check("pulse_still_active_turn2", A.is_pulse(fk))
	logic.act(fk, XDB.rec("Skills", A.THRUSTS), logic.enemies[0])
	check("engine_extra_in_pulse_turn2", not logic.current_order.is_empty() and is_same(logic.current_order[0], fk))
	# 回合 6（脉动第 3 回合）仍在脉动；回合 7 开始脉动结束，暴伤清零不跨次累加
	_advance_turn(logic, 6)
	check("pulse_still_active_turn3", A.is_pulse(fk))
	_advance_turn(logic, 7)
	check("pulse_ends_after_3_turns", not A.is_pulse(fk) and is_equal_approx(A.pulse_cdmg(fk), 0.0))
	logic.end_battle()


# ---- 5. 残影乱舞·绝（8 段随机、击杀缩冷却 −2）与奥义·彗星终焉（每 2 层爆炸、最多 5 次、清侵蚀退脉动） ----

func _test_phantom_and_finale() -> void:
	var s := _new_tianqi_state()
	var logic := _alien_battle(s, 65, true)
	var fk := _fk(logic)
	# 残影乱舞·绝：打满 8 段随机目标，且能命中多个目标（不打尸体）
	var p_logs := logic.act(fk, XDB.rec("Skills", A.PHANTOM), logic.enemies[0])
	var p_hits := _hits_in(p_logs, A.PHANTOM)
	check("phantom_8_hits", p_hits.size() == 8, p_hits.size())
	check("phantom_cooldown_5_no_kill", int(fk.cooldowns.get(A.PHANTOM, 0)) == 5, fk.cooldowns)
	# 击杀两只脆皮敌人：冷却 −2 回合，每次施放只减 1 次（5→3）
	fk.cooldowns.erase(A.PHANTOM)
	logic.turn = 2
	logic.enemies[0].hp = 1.0
	logic.enemies[1].hp = 1.0
	var p_logs2 := logic.act(fk, XDB.rec("Skills", A.PHANTOM), logic.enemies[0])
	var any_dead: bool = logic.enemies[0].is_dead() or logic.enemies[1].is_dead()
	check("phantom_kill_cuts_cd_by_2_once", any_dead and int(fk.cooldowns.get(A.PHANTOM, 0)) == 3, [any_dead, fk.cooldowns.get(A.PHANTOM, 0), _hits_in(p_logs2, A.PHANTOM).size()])
	logic.end_battle()
	# 奥义·彗星终焉：条件脉动中；3 敌各 4 层＝12 层 → 最多 5 次爆炸；放完清侵蚀、退脉动
	var logic2 := _alien_battle(s, 65, true)
	var fk2 := _fk(logic2)
	var ult := XDB.rec("Skills", A.FINALE)
	check("finale_needs_pulse", not XTianqiFukong.meets(fk2, ult))
	for e in logic2.enemies:
		A.set_erosion(logic2, e, 4, fk2)
	logic2.turn = 1
	logic2.act(fk2, XDB.rec("Skills", A.SYMBIOSIS), fk2)
	check("finale_meets_in_pulse", XTianqiFukong.meets(fk2, ult))
	for e in logic2.enemies:
		A.set_erosion(logic2, e, 4, fk2)
	logic2.turn = 2
	var u_logs := logic2.act(fk2, ult, logic2.enemies[0])
	var blast_hits := _hits_in(u_logs, A.SK_FINALE_EXPLODE)
	check("finale_5_blasts_cap_on_3_enemies", blast_hits.size() == 5 * logic2.enemies.size(), [blast_hits.size(), logic2.enemies.size()])
	check("finale_clears_erosion_and_ends_pulse", A.total_erosion(logic2) == 0 and not A.is_pulse(fk2))
	logic2.end_battle()


# ---- 6. 侵蚀蔓延（行动前掉血、被控跳过、行动后 +1、0 层不涨、3 回合到期、暴击 +6%/层、增伤 +3%/层） ----

func _test_erosion_before_after_and_expire() -> void:
	var s := _new_tianqi_state()
	var logic := _alien_battle(s, 65, false)
	logic.random = XBattleRandom.create("0000000000000649")  # T963 P3-2：定种子避免未定种偶发闪避/抵抗
	var fk := _fk(logic)
	var e = logic.enemies[0]
	var esk := _dummy_enemy_skill()
	# 0 层敌人行动后不会自己长侵蚀
	logic.turn = 1
	logic.act(e, esk, fk)
	check("erosion_0_does_not_grow_after_enemy_act", A.erosion(e) == 0)
	# 挂 2 层侵蚀 → 敌人行动前吃 2 层掉血，行动后长到 3 层
	A.set_erosion(logic, e, 2, fk)
	var ehp0 := float(e.hp)
	logic.turn = 2
	var elogs := logic.act(e, esk, fk)
	check("erosion_before_action_ticks_and_grows_after", not _hits_in(elogs, A.SK_EROSION_TICK).is_empty() and float(e.hp) < ehp0 and A.erosion(e) == 3, [ehp0, e.hp, A.erosion(e)])
	# 被控跳过（restriction 4 眩晕 29）：不吃侵蚀掉血，也不长层
	logic._state_add(e, 29)
	var ehp1 := float(e.hp)
	logic.turn = 3
	var sk_logs := logic.act(e, esk, fk)
	check("erosion_skipped_enemy_no_tick_no_grow", _hits_in(sk_logs, A.SK_EROSION_TICK).is_empty() and is_equal_approx(float(e.hp), ehp1) and A.erosion(e) == 3, [A.erosion(e)])
	logic._state_remove(e, 29)
	# 持续 3 回合到期（回合 2 刷新 until=5 → 回合 4 仍在，回合 5 start_turn 清零）
	logic.turn = 4
	XTianqiFukong.start_turn(logic)
	check("erosion_alive_before_expire", A.erosion(e) == 3)
	logic.turn = 5
	XTianqiFukong.start_turn(logic)
	check("erosion_expires_after_3_turns", A.erosion(e) == 0 and not e.state_ids.has(A.ST_EROSION_3))
	# 每层增伤 +3%、暴击率 +6%（5 层 → +15%、+30%）
	A.set_erosion(logic, e, 5, fk)
	var ops := A.damage_ops(XDB.rec("Skills", A.BLOOD_JET), fk, e)
	check("erosion_5_dmg_15pct_cri_30pct", ops.any(func(o): return o.field == "finalMultiplier" and is_equal_approx(float(o.value), 1.15))
		and is_equal_approx(XTianqiFukong.cri_bonus(fk, e), 0.30), [ops, XTianqiFukong.cri_bonus(fk, e)])
	# 侵蚀行动前烧死敌人：不出手、走完收尾
	e.hp = 1.0
	logic.turn = 6
	var die_logs := logic.act(e, esk, fk)
	check("erosion_kill_skips_enemy_skill_and_finishes", e.is_dead() and _hits_in(die_logs, 99901).is_empty() and int(logic._acted.get(e, 0)) >= 1)
	logic.end_battle()


# ---- 7. 异常转化、暴击溢出转化、异化不死鸟 ----

func _test_convert_crit_overflow_and_phoenix() -> void:
	var s := _new_tianqi_state()
	s.orb_seed = 1  # 器灵读存档种子，必须在建战前固定。
	var logic := _alien_battle(s, 65, false)
	logic.random = XBattleRandom.create("0000000000000649")  # T963 P3-2：定种子避免未定种偶发闪避/抵抗
	var fk := _fk(logic)
	var e = logic.enemies[0]
	# 异常转化：回合 1 敌人挂眩晕(29) → 免掉 + 暴伤 +10% + 施加者侵蚀 +1
	logic.turn = 1
	logic.act(e, _dummy_enemy_skill(29), fk)
	check("convert_blocks_first_control_and_erodes_caster", not fk.state_ids.has(29) and A.convert_stacks(fk) == 1 and A.erosion(e) >= 1, [fk.state_ids.has(29), A.convert_stacks(fk), A.erosion(e)])
	# 同回合第 2 次被挂负面状态（迟缓 10941）→ 不再免除
	logic.act(e, _dummy_enemy_skill(XTianqiElementEffects.ST_SLOW), fk)
	check("convert_second_same_turn_lands", fk.state_ids.has(XTianqiElementEffects.ST_SLOW) and A.convert_stacks(fk) == 1)
	logic._state_remove(fk, XTianqiElementEffects.ST_SLOW)
	# 回合 2 敌人挂能力值减速 debuff (pid=6) → 抬高敌方幸运确保过掷骰，验 blocks_debuff 免掉 + 暴伤第 2 层 + 侵蚀 +1
	A.clear_all_erosion(logic)
	e.add_param(7, 99999.0)
	e.param_refresh()
	_advance_turn(logic, 2)
	logic.act(e, _dummy_enemy_skill(0, 6), fk)
	check("convert_blocks_speed_debuff", int(fk.buffs[6]) == 0 and A.convert_stacks(fk) == 2 and A.erosion(e) >= 1, [fk.buffs[6], A.convert_stacks(fk), A.erosion(e)])
	# 回合 3、回合 4 再免 → 暴伤封顶 3 层（+30%）
	logic.turn = 3
	logic.act(e, _dummy_enemy_skill(29), fk)
	logic.turn = 4
	logic.act(e, _dummy_enemy_skill(29), fk)
	check("convert_cdmg_caps_at_30pct", A.convert_stacks(fk) == 3 and not fk.state_ids.has(29), A.convert_stacks(fk))
	# 暴击溢出转化：超 100% 每 1%→+2%，封顶 +30%（叠上异常转化 +30%＝+60%）
	A.set_erosion(logic, e, 5, fk)  # +30% 暴击率
	# 芙空在天启篇常驻 cri 已 ≥0.50，再给它补足到恰好 1.10（+0.30 侵蚀＝1.40，溢出 40%→封顶 +30%）
	var ops_over := A.damage_ops(XDB.rec("Skills", A.BLOOD_JET), fk, e)
	var cdmg_sum := 0.0
	for o in ops_over:
		if o.field == "criticalAdd":
			cdmg_sum += float(o.value)
	var raw_cri := float(fk.cri) + A.cri_bonus(fk, e)
	var expected_over := minf(0.30, maxf(0.0, raw_cri - 1.0) * 2.0)
	check("crit_overflow_converts_with_cap", is_equal_approx(cdmg_sum, 0.30 + expected_over), [raw_cri, cdmg_sum, 0.30 + expected_over])
	# 异化不死鸟（65 级）：满血受致命伤 → 留 1 点、清冷却、清全场侵蚀（不造伤）、按每层 3%（最多 30%）实回血！
	A.set_erosion(logic, e, 5, fk)  # 5 层 → 回 15% mhp
	fk.hp = fk.mhp
	fk.cooldowns[A.SYMBIOSIS] = 5.0
	fk.cooldowns[A.FINALE] = 5.0
	var e_hp_before := float(e.hp)
	var lethal_sk := _dummy_enemy_skill()
	lethal_sk.damage.formula = "99999999"
	lethal_sk.damage.formulaGd = "99999999"
	lethal_sk.damage.formulaProgram = {"version": 1, "status": "pure", "steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 99999999.0}}], "result": "completion"}
	logic.turn = 5
	logic.act(e, lethal_sk, fk)
	var expected_heal := floorf(float(fk.mhp) * 0.15)
	check("phoenix_saves_clears_cd_erosion_no_dmg_and_heals", fk.is_alive()
		and A.phoenix_used(fk)
		and fk.cooldowns.is_empty()
		and A.erosion(e) <= 1  # 清除 5 层（不造伤），随后敌人若行动收尾不因 0 层长层 → 实际应为 0
		and is_equal_approx(float(e.hp), e_hp_before)
		and float(fk.hp) >= 1.0 + expected_heal - 1.0,
		[fk.is_alive(), fk.cooldowns, A.erosion(e), e.hp, e_hp_before, fk.hp, 1.0 + expected_heal])
	check("phoenix_cleared_erosion_exact_0", A.erosion(e) == 0, A.erosion(e))
	# 第 2 次致命伤正常倒下（每场 1 次）
	logic.turn = 6
	logic.act(e, lethal_sk, fk)
	check("phoenix_only_once_per_battle", fk.is_dead())
	logic.end_battle()


# ---- 8. 4.3 六回合逐回合侵蚀层数实跑对照（验收 2 核心） ----

func _test_cycle_4_3_exact() -> void:
	var s := _new_tianqi_state()
	var logic := _alien_battle(s, 65, false)
	logic.random = XBattleRandom.create("0000000000000649")  # T963 P3-2：定种子避免未定种偶发闪避/抵抗
	var fk := _fk(logic)
	var e = logic.enemies[0]
	var esk := _dummy_enemy_skill()
	# 确保不会打不中（必中测试不影响层数逻辑）
	var thrusts := XDB.rec("Skills", A.THRUSTS)
	var blood_jet := XDB.rec("Skills", A.BLOOD_JET)
	var sweep := XDB.rec("Skills", A.PULSE_SWEEP)
	var symbiosis := XDB.rec("Skills", A.SYMBIOSIS)
	var phantom := XDB.rec("Skills", A.PHANTOM)
	var finale := XDB.rec("Skills", A.FINALE)

	# 回合 1：连刺（0→2），敌人行动后（→3）
	_advance_turn(logic, 1)
	logic.act(fk, thrusts, e)
	var t1_fk := A.erosion(e)
	logic.act(e, esk, fk)
	var t1_end := A.erosion(e)
	check("cycle_4_3_turn1", t1_fk == 2 and t1_end == 3, [t1_fk, t1_end])

	# 回合 2：逆喷射（3→4，触发回旋斩不重复挂），敌人行动后（→5）
	_advance_turn(logic, 2)
	var l2 := logic.act(fk, blood_jet, e)
	var t2_fk := A.erosion(e)
	logic.act(e, esk, fk)
	var t2_end := A.erosion(e)
	check("cycle_4_3_turn2", t2_fk == 4 and t2_end == 5 and _hits_in(l2, A.SK_SPIN_SLASH).size() == 1, [t2_fk, t2_end])

	# 回合 3：横扫（5→3，引爆 2 层触发再动）→ 再动连刺（3→5）；敌人行动后（5）
	_advance_turn(logic, 3)
	logic.act(fk, sweep, e)
	var t3_sw := A.erosion(e)
	var t3_extra := not logic.current_order.is_empty() and is_same(logic.current_order[0], fk)
	logic.current_order.clear()
	logic.act(fk, thrusts, e)
	var t3_fk := A.erosion(e)
	logic.act(e, esk, fk)
	var t3_end := A.erosion(e)
	check("cycle_4_3_turn3", t3_sw == 3 and t3_extra and t3_fk == 5 and t3_end == 5, [t3_sw, t3_extra, t3_fk, t3_end])

	# 回合 4：共生吸气（吸 5 层进脉动，5→0，触发再动）→ 再动残影乱舞·绝（0→1，不再触发第二次再动）；敌人行动后（→2）
	_advance_turn(logic, 4)
	logic.act(fk, symbiosis, fk)
	var t4_sym := A.erosion(e)
	var t4_extra1 := not logic.current_order.is_empty() and is_same(logic.current_order[0], fk)
	logic.current_order.clear()
	logic.act(fk, phantom, e)
	var t4_fk := A.erosion(e)
	var t4_no_extra2 := logic.current_order.is_empty()
	logic.act(e, esk, fk)
	var t4_end := A.erosion(e)
	check("cycle_4_3_turn4", t4_sym == 0 and t4_extra1 and t4_fk == 1 and t4_no_extra2 and t4_end == 2 and A.is_pulse(fk), [t4_sym, t4_extra1, t4_fk, t4_no_extra2, t4_end])

	# 回合 5：脉动中连刺 5 段（2→4，触发超高速引擎再动）→ 再动血色逆喷射（4→5）；敌人行动后（5）
	_advance_turn(logic, 5)
	var l5 := logic.act(fk, thrusts, e)
	var t5_th := A.erosion(e)
	var t5_hits := _hits_in(l5, A.THRUSTS).size()
	var t5_extra := not logic.current_order.is_empty() and is_same(logic.current_order[0], fk)
	logic.current_order.clear()
	logic.act(fk, blood_jet, e)
	var t5_fk := A.erosion(e)
	logic.act(e, esk, fk)
	var t5_end := A.erosion(e)
	check("cycle_4_3_turn5", t5_hits == 5 and t5_th == 4 and t5_extra and t5_fk == 5 and t5_end == 5 and A.is_pulse(fk), [t5_hits, t5_th, t5_extra, t5_fk, t5_end])

	# 回合 6：脉动第 3 回合，奥义·彗星终焉（5 层 → 追加 2 次爆炸，放完清空 0 且脉动结束）
	_advance_turn(logic, 6)
	check("cycle_4_3_turn6_meets_ult", A.is_pulse(fk) and XTianqiFukong.meets(fk, finale))
	var l6 := logic.act(fk, finale, e)
	var t6_blasts := _hits_in(l6, A.SK_FINALE_EXPLODE).size()
	check("cycle_4_3_turn6_finale", t6_blasts == 2 and A.erosion(e) == 0 and not A.is_pulse(fk), [t6_blasts, A.erosion(e), A.is_pulse(fk)])
	logic.end_battle()


# ---- 9. 验收 8：敌方行动前统一入口顺序（先尖刺领域 +1 裂伤 → 裂伤流血 → 焦土／侵蚀；同队残血归咩咩子并触发噬龙狂热·强化） ----

func _hit_index(logs: Array, skill_id: int) -> int:
	for i in range(logs.size()):
		var l = logs[i]
		if l is Dictionary and str(l.get("type", "")) == "hit" and int(l.get("skill", {}).get("id", 0)) == skill_id:
			return i
	return -1


func _test_before_action_order_and_co_team() -> void:
	var s := _new_tianqi_state()
	var fk0 := s.actor(181)
	var mm0 := s.actor(182)
	fk0.change_level(65)
	mm0.change_level(60)
	XTianqiFukong.set_fukong_route(fk0, "red")
	XTianqiFukong.set_miemiezi_king(mm0, true)
	var logic := _make_logic(s, [181, 182], _multi_troop(s))
	_make_tanky(logic)
	var fk: XActor = logic.actors[0]
	var mm: XActor = logic.actors[1]
	fk.hp = fk.mhp
	mm.hp = mm.mhp
	mm.tp = 0.0
	var e0 = logic.enemies[0]
	var e1 = logic.enemies[1]
	# 挂尖刺领域（咩咩子放一次金刚飞刺砸）与龙气焦土（芙空放一次奥义·赤红彗星）
	logic.turn = 1
	logic._acted = {}
	logic.act(mm, XDB.rec("Skills", XTianqiFukong.MM_KING_SPIKE), e1)
	XTianqiFukong.set_qi(logic, fk, 3)
	logic.act(fk, XDB.rec("Skills", XTianqiFukong.FK_RED_COMET_ULT), e1)
	# 清空 e0／e1 已有裂伤，让行动前由尖刺领域从 0→1 挂层，检验「先加层再掉血」
	XTianqiMiemiezi.set_lacer(logic, e0, 0)
	XTianqiMiemiezi.set_lacer(logic, e1, 0)
	check("co_team_both_field_and_scorch_ready", mm.state_ids.has(XTianqiMiemiezi.ST_FIELD)
		and e0.state_ids.has(XTianqiFukongRed.ST_SCORCH)
		and e1.state_ids.has(XTianqiFukongRed.ST_SCORCH))

	# 场景 A：1 号怪仅剩 1 点血（焦土这一下本来也会烧死它），连斩在冷却中，咩咩子本回合未触发狂热
	_advance_turn(logic, 2)
	e0.hp = 1.0
	mm.tp = 0.0
	mm.cooldowns[XTianqiFukong.MM_KING_SLASH] = 3.0
	var e1_hp_before := float(e1.hp)
	var logs_a := logic.act(e0, _dummy_enemy_skill(), fk)
	var bleed_hits_a := _hits_in(logs_a, XTianqiMiemiezi.SK_BLEED)
	var scorch_hits_a := _hits_in(logs_a, XTianqiFukongRed.SK_SCORCH_TICK)
	check("co_team_low_hp_killed_by_miemiezi_bleed_not_scorch", e0.is_dead()
		and bleed_hits_a.size() == 1
		and is_same(bleed_hits_a[0].get("user"), mm)
		and scorch_hits_a.is_empty(), [e0.is_dead(), bleed_hits_a.size(), scorch_hits_a.size()])
	check("co_team_frenzy_triggered_on_bleed_kill", mm.tp >= XTianqiMiemiezi.FRENZY_TP - 0.1
		and is_equal_approx(float(mm.cooldowns.get(XTianqiFukong.MM_KING_SLASH, 0.0)), 2.0)
		and _has_text(logs_a, "噬龙狂热")
		and float(e1.hp) < e1_hp_before, [mm.tp, mm.cooldowns.get(XTianqiFukong.MM_KING_SLASH, 0.0), e1.hp, e1_hp_before])
	check("co_team_dead_enemy_skips_own_skill_and_records_acted", _hits_in(logs_a, 99901).is_empty() and int(logic._acted.get(e0, 0)) >= 1)

	# 场景 B：2 号怪血量充足，先尖刺领域 +1 裂伤，再裂伤流血，最后焦土掉血
	XTianqiMiemiezi.set_lacer(logic, e1, 0)
	var logs_b := logic.act(e1, _dummy_enemy_skill(), fk)
	var idx_bleed := _hit_index(logs_b, XTianqiMiemiezi.SK_BLEED)
	var idx_scorch := _hit_index(logs_b, XTianqiFukongRed.SK_SCORCH_TICK)
	check("co_team_bleed_before_scorch_on_alive_enemy", XTianqiMiemiezi.lacer(e1) == 1 and idx_bleed >= 0 and idx_scorch > idx_bleed, [XTianqiMiemiezi.lacer(e1), idx_bleed, idx_scorch])
	logic.end_battle()

	# 场景 C：芙空异化路 + 咩咩子棘王同队，先尖刺领域 +1 裂伤 → 裂伤流血 → 侵蚀掉血，行动后侵蚀 +1
	XTianqiFukong.set_fukong_route(fk0, "alien")
	var logic2 := _make_logic(s, [181, 182], _multi_troop(s))
	_make_tanky(logic2)
	var fk2: XActor = logic2.actors[0]
	var mm2: XActor = logic2.actors[1]
	var f0 = logic2.enemies[0]
	logic2.turn = 1
	logic2._acted = {}
	logic2.act(mm2, XDB.rec("Skills", XTianqiFukong.MM_KING_SPIKE), f0)
	XTianqiMiemiezi.set_lacer(logic2, f0, 0)
	A.set_erosion(logic2, f0, 2, fk2)
	var logs_c := logic2.act(f0, _dummy_enemy_skill(), fk2)
	var idx_b2 := _hit_index(logs_c, XTianqiMiemiezi.SK_BLEED)
	var idx_e2 := _hit_index(logs_c, A.SK_EROSION_TICK)
	check("co_team_bleed_before_erosion_and_erosion_grows", XTianqiMiemiezi.lacer(f0) == 1
		and idx_b2 >= 0 and idx_e2 > idx_b2 and A.erosion(f0) == 3, [XTianqiMiemiezi.lacer(f0), idx_b2, idx_e2, A.erosion(f0)])
	logic2.end_battle()


# ---- 10. 西游档零改动、开关回退、弱引用清理 ----

func _test_xiyou_guard_and_weakref() -> void:
	# 西游档：异化路状态与隐藏技能均不出表，181 对西游档隐藏，route 恒 base
	XTianqiPlaceholders.unlock_override = {}
	var xs := XState.new()
	XState.current = xs
	XTianqiFukong.clear_cache()
	check("xiyou_hides_fukong", XTianqiPlaceholders.hidden(181, xs))
	check("xiyou_route_always_base", XTianqiFukong.route_of(xs) == "base")
	var xiyou_clean := true
	for sid in A.STATE_IDS:
		xiyou_clean = xiyou_clean and not XTianqiFukong.has_state(sid) and XDB.rec("States", sid).is_empty()
	for kid in A.HIDDEN_SKILLS:
		xiyou_clean = xiyou_clean and not XTianqiFukong.has_skill(kid) and XDB.rec("Skills", kid).is_empty()
	check("xiyou_no_alien_states_or_skills", xiyou_clean)
	# 开关回退（ENABLED=false）：停用异化状态／隐藏技能，主动技伤害公式回退到 K1 占位系数（>0）
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	var s := _new_tianqi_state()
	var fk_off := s.actor(181)
	fk_off.change_level(65)
	XTianqiFukong.set_fukong_route(fk_off, "alien")
	A.ENABLED = false
	XTianqiFukong.clear_cache()
	check("switch_off_hides_alien", not XTianqiFukong.has_state(A.ST_PULSE) and not XTianqiFukong.has_skill(A.SK_SPIN_SLASH))
	var fallback_ok := true
	for sid in [A.THRUSTS, A.BLOOD_JET, A.PULSE_SWEEP, A.PHANTOM, A.FINALE]:
		var dmg := XTianqiFukong.formula(fk_off, null, XDB.rec("Skills", sid))
		fallback_ok = fallback_ok and dmg > 0.0
	check("switch_off_active_formula_fallback_gt0", fallback_ok)
	A.ENABLED = true
	XTianqiFukong.clear_cache()
	# 弱引用：end_battle 后 _logic_ref 清空
	var logic := _alien_battle(s, 65)
	check("weakref_set_in_battle", A._cur_logic() != null)
	logic.end_battle()
	check("weakref_cleared_after_battle", A._logic_ref == null and A._cur_logic() == null)
