extends Node
## T775（D342）专项回归：西游档黄泉（Y1）4 专属主动技免反击 ＋ 渡鸦（R2）高难蓝耗封顶 ×2.0 与回蓝调整。
## 覆盖：
## 1. 黄泉 Y1：高反击 Boss 下 10171～10174 一回合多动挨 0 次反击；普攻与他角（1 号、170 镜流）仍正常挨反击；
##    100% 雷属性反弹目标下开关关反弹、开不反弹（他角／非专属雷技／天启篇仍反弹，普通魔反按实际命中类型照旧）；
##    状态 1072「挨打反击」敌人下开关关排入一次 5577、开不排入且不占回合额度（他角同回合照旧反击，天启篇照旧排入）；
##    NO_COUNTER_T775=false 恢复反击；天启篇零变化。
## 2. 渡鸦 R2：轮回困难 26F+（8106～8110，×4.0，熟 8）下 10122 去 5% 耗蓝且命中回 6% MMP、
##    10122～10127 综合加耗封顶 ×2.0（10127 基础 15% 不动）、10137 回合末按灵魂进度回最高 6% MMP、
##    10 回合自动战斗 0 空蓝罚站（关开关必罚站）；正减耗装备正常生效；他角蓝耗不动；低难手感不变；
##    西游档卡片文案与原表隔离、XIYOU_REC_FAST 一致；开关回退与 XCanglong.original_data() 还原；天启篇零变化。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const HIGH_DIFF_SKILLS := [8106, 8107, 8108, 8109, 8110]
var results := []


class ConstStream extends XRandomStream:
	var val := 0.5
	func _init(v := 0.5) -> void:
		val = v
	func _take(kind: String, _reason: String, _event_key: String):
		draws += 1
		return val if kind == "float" else int(val * 4294967296.0)

	func next_index_mod(n: int, reason: String, event_key := "") -> int:
		_take("uint32", reason, event_key)
		return n / 2 if n > 0 else 0

	func next_int_inclusive(lo: int, hi: int, reason: String, event_key := "") -> int:
		_take("uint32", reason, event_key)
		return lo + (hi - lo + 1) / 2


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1000))
	return ok


func _fake_state(tag: String, traits: Array, note := "", meta := {}, yep := {}) -> int:
	var t: Array = XDB.table("States")
	var id := t.size()
	var rec := {
		"id": id, "name": "T775_" + tag, "traits": traits, "note": note, "meta": meta,
		"iconIndex": 0, "restriction": 0, "autoRemovalTiming": 0, "removeAtBattleEnd": true,
	}
	if not yep.is_empty():
		rec["yep"] = yep
	t.append(rec)
	return id


func _boost_enemy_hp(logic: XBattleLogic, add_hp := 1e14) -> void:
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] += add_hp
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()


func _new_xiyou_battle(party_ids: Array, troop_id := 3, level := 80, high_diff := false) -> XBattleLogic:
	var s := XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
	XState.current = s
	s.actor_max_level = 99
	s.switches[2494] = true
	s.party.clear()
	s.battle_slots.clear()
	var leader := s.actor(1)
	if high_diff:
		for sid in HIGH_DIFF_SKILLS:
			leader.learn_skill(sid)
	for aid in party_ids:
		if aid == XRaven.ACTOR:
			s.actor_advance[XRaven.ACTOR] = 5
			var rv := s.actor(XRaven.ACTOR)
			rv.change_level_mv(level)
			XRaven.recruit(s)
			s.raven["soul"] = 150000.0
			XRaven.sync(rv)
		else:
			var a := s.actor(aid)
			a.change_level_mv(level)
			s.add_actor(aid)
		if high_diff:
			for sid in HIGH_DIFF_SKILLS:
				s.actor(aid).learn_skill(sid)
	for aid in party_ids:
		var a := s.actor(aid)
		a.add_param(0, 1e12)
		a.refresh_passive()
	var rand := XBattleRandom.create("0000000000000775")
	rand.rule = ConstStream.new(0.5)
	rand.rule.domain = "rule"
	var logic := XBattleLogic.new()
	logic.setup(troop_id, s, rand)
	_boost_enemy_hp(logic)
	for a in logic.actors:
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
	logic.start_turn()
	return logic


func _count_counters(logs: Array) -> int:
	return logs.filter(func(l): return l.get("type") == "counter").size()


func _count_reflects(logs: Array) -> int:
	return logs.filter(func(l): return l.get("type") == "reflect").size()


func _count_forced_5577(forces: Array) -> int:
	return forces.filter(func(p): return p is Array and p.size() >= 3 and int(p[2]) == 5577).size()


# ---- 1. 黄泉 Y1 回归 ----
func _test_yomi_y1() -> void:
	XYomiJingliu.NO_COUNTER_T775 = true
	var cnt_state := _fake_state("cnt100", [{"code": 22, "dataId": 6, "value": 1.0}])
	var logic := _new_xiyou_battle([XYomiJingliu.YOMI, 1, XYomiJingliu.JINGLIU], 3, 80, false)
	var yomi: XActor = logic.state.actor(XYomiJingliu.YOMI)
	var other: XActor = logic.state.actor(1)
	var jl: XActor = logic.state.actor(XYomiJingliu.JINGLIU)
	# 黄泉装太刀 11，补齐专属技；同时给黄泉和 1 号学 10187（hitType=1 物理技，无武器限制）作非专属物理技对照（注：原版普攻 1 是 hitType=2 魔法）
	yomi.equips[0] = XGear.template("weapon", 11)
	for sid in [10171, 10172, 10173, 10174, 10175, 10185, 10187]:
		yomi.learn_skill(sid)
	other.learn_skill(10187)
	jl.learn_skill(10187)
	for a in [yomi, other, jl]:
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
	var boss: XEnemy = logic.enemies[0]
	boss.add_state(cnt_state)
	boss.param_mark_dirty()
	boss.param_refresh()
	check("yomi.boss_cnt_100", boss.cnt >= 1.0, boss.cnt)

	# 黄泉 4 个专属主动技（模拟一回合多动连续释放）：全 0 次反击，不掉血
	var hp0 := yomi.hp
	var total_yomi_cnt := 0
	for sid in [10171, 10172, 10173, 10174]:
		if sid == 10174:
			XYomiJingliu.set_dream(yomi, 9)
		var logs := logic.act(yomi, XDB.rec("Skills", sid), boss)
		var c := _count_counters(logs)
		total_yomi_cnt += c
		check("yomi.no_counter_%d" % sid, c == 0, c)
	check("yomi.turn_zero_counter_and_damage", total_yomi_cnt == 0 and is_equal_approx(yomi.hp, hp0), [total_yomi_cnt, hp0 - yomi.hp])

	# 黄泉使用非专属物理技（10187，hitType=1）仍正常触发反击
	var non_exc_logs := logic.act(yomi, XDB.rec("Skills", 10187), boss)
	check("yomi.non_exclusive_phys_still_countered", _count_counters(non_exc_logs) > 0, _count_counters(non_exc_logs))

	# 其他角色（1 号狗逍遥、170 镜流 10187 物理技）反击照旧
	var other_logs := logic.act(other, XDB.rec("Skills", 10187), boss)
	check("yomi.other_actor_still_countered", _count_counters(other_logs) > 0, _count_counters(other_logs))
	var jl_logs := logic.act(jl, XDB.rec("Skills", 10187), boss)
	check("yomi.jingliu_still_countered", _count_counters(jl_logs) > 0, _count_counters(jl_logs))

	# 回退开关：NO_COUNTER_T775 = false 恢复原版（专属技恢复挨反击）
	XYomiJingliu.NO_COUNTER_T775 = false
	var revert_logs := logic.act(yomi, XDB.rec("Skills", 10171), boss)
	check("yomi.revert_restores_counter", _count_counters(revert_logs) > 0, _count_counters(revert_logs))
	XYomiJingliu.NO_COUNTER_T775 = true
	XYomiJingliu.end_battle()

	# 天启篇零变化：即使 NO_COUNTER_T775 = true，天启篇下 no_counter 为假且仍挨反击
	var tq := XTianqi.start_new_game(3, "lianyu", [XYomiJingliu.YOMI])
	XTianqi.take_pending()
	XState.current = tq
	if not tq.party.has(XYomiJingliu.YOMI):
		XTianqi._joining = true
		tq.add_actor(XYomiJingliu.YOMI)
		XTianqi._joining = false
	var tq_yomi := tq.actor(XYomiJingliu.YOMI)
	tq_yomi.change_level_mv(60)
	tq_yomi.equips[0] = XGear.template("weapon", 11)
	tq_yomi.learn_skill(10171)
	tq_yomi.add_param(0, 1e12)
	tq_yomi.param_mark_dirty()
	tq_yomi.param_refresh()
	tq_yomi.recover_all()
	var tq_rand := XBattleRandom.create("0000000000000776")
	tq_rand.rule = ConstStream.new(0.1)  # D344 启封敌人反击封顶 0.3
	tq_rand.rule.domain = "rule"
	var tq_logic := XBattleLogic.new()
	tq_logic.setup(3, tq, tq_rand)
	_boost_enemy_hp(tq_logic)
	var tq_cnt_state := _fake_state("tq_cnt100", [{"code": 22, "dataId": 6, "value": 1.0}])
	tq_logic.enemies[0].add_state(tq_cnt_state)
	tq_logic.enemies[0].param_mark_dirty()
	tq_logic.enemies[0].param_refresh()
	tq_logic.start_turn()
	check("yomi.tianqi_guard_false", not XYomiJingliu.no_counter(tq_yomi, XDB.rec("Skills", 10171)))
	var tq_sk := XDB.rec("Skills", 10171)
	var tq_logs := tq_logic.act(tq_yomi, tq_sk, tq_logic.enemies[0])
	check("yomi.tianqi_still_countered", _count_counters(tq_logs) > 0, {
		"cnt": _count_counters(tq_logs), "foe_cnt": tq_logic.enemies[0].cnt,
		"can_use": tq_logic.can_use(tq_yomi, tq_sk), "hitType": tq_sk.get("hitType"),
	})
	XYomiJingliu.end_battle()

	# ---- R1 P2-1：100% 雷属性反弹目标（开关关反弹、开不反弹；非专属／他角／天启篇仍反弹；普通魔反按实际命中类型照旧） ----
	XYomiJingliu.NO_COUNTER_T775 = true
	var ref_logic := _new_xiyou_battle([XYomiJingliu.YOMI, 1], 3, 80, false)
	var elem_ref_state := _fake_state("elem_ref_thunder_100", [], "", {}, {"elementReflect": {"5": 1.0}})
	var mrf_state := _fake_state("mrf_100", [{"code": 22, "dataId": 5, "value": 1.0}])
	var ry: XActor = ref_logic.state.actor(XYomiJingliu.YOMI)
	var ro: XActor = ref_logic.state.actor(1)
	ry.equips[0] = XGear.template("weapon", 11)
	for sid in [10171, 10172, 10173, 10174, 10]:
		ry.learn_skill(sid)
	ro.learn_skill(10)
	for a in [ry, ro]:
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
	var rb: XEnemy = ref_logic.enemies[0]
	rb.add_state(elem_ref_state)
	rb.param_mark_dirty()
	rb.param_refresh()
	check("yomi.elem_reflect_rate_100", is_equal_approx(XDamage.element_reflect_rate(XDB.rec("Skills", 10171), ry, rb), 1.0),
		XDamage.element_reflect_rate(XDB.rec("Skills", 10171), ry, rb))

	# 开关关：10171 打 100% 雷属性反弹目标会被反弹
	XYomiJingliu.NO_COUNTER_T775 = false
	var ref_off_logs := ref_logic.act(ry, XDB.rec("Skills", 10171), rb)
	check("yomi.elem_reflect_off_reflects", _count_reflects(ref_off_logs) > 0, _count_reflects(ref_off_logs))
	ry.recover_all()
	rb.recover_all()
	rb.add_state(elem_ref_state)
	rb.param_mark_dirty()
	rb.param_refresh()

	# 开关开：黄泉 4 招 10171～10174 均正常命中敌人且不触发属性反弹
	XYomiJingliu.NO_COUNTER_T775 = true
	for sid in [10171, 10172, 10173, 10174]:
		ry.recover_all()
		rb.hp = rb.mhp
		if rb.is_dead():
			rb.remove_state(1)
			rb.hp = rb.mhp
		if sid == 10174:
			XYomiJingliu.set_dream(ry, 9)
		var rl := ref_logic.act(ry, XDB.rec("Skills", sid), rb)
		var hits := rl.filter(func(l): return l.get("type") == "hit" and is_same(l.get("target"), rb)).size()
		check("yomi.elem_reflect_on_skip_%d" % sid, _count_reflects(rl) == 0 and hits > 0, [_count_reflects(rl), hits])

	# 对照：黄泉非专属雷技（10 闪电）与他角（1 号 10 闪电）照旧被属性反弹
	ry.recover_all()
	ro.recover_all()
	rb.hp = rb.mhp
	if rb.is_dead():
		rb.remove_state(1)
		rb.hp = rb.mhp
	var ry_s10 := ref_logic.act(ry, XDB.rec("Skills", 10), rb)
	check("yomi.elem_reflect_non_exclusive_still_reflects", _count_reflects(ry_s10) > 0, [_count_reflects(ry_s10), ry.is_alive(), rb.is_alive(), ref_logic.can_use(ry, XDB.rec("Skills", 10))])
	ry.recover_all()
	rb.hp = rb.mhp
	var ro_s10 := ref_logic.act(ro, XDB.rec("Skills", 10), rb)
	check("yomi.elem_reflect_other_actor_still_reflects", _count_reflects(ro_s10) > 0, _count_reflects(ro_s10))

	# 普通魔反按实际命中类型照旧：4 招为物理不吃 mrf；复制成魔法 hitType=2 打 100% mrf 目标照旧魔反
	ry.recover_all()
	rb.remove_state(elem_ref_state)
	rb.add_state(mrf_state)
	rb.param_mark_dirty()
	rb.param_refresh()
	rb.hp = rb.mhp
	var sk_magic: Dictionary = XDB.rec("Skills", 10171).duplicate(true)
	sk_magic["hitType"] = 2
	var mrf_logs := ref_logic.act(ry, sk_magic, rb)
	check("yomi.magic_reflect_follows_hittype", _count_reflects(mrf_logs) > 0, [_count_reflects(mrf_logs), rb.mrf, ry.is_alive(), rb.is_alive()])
	XYomiJingliu.end_battle()

	# 天启篇对照：天启篇下 100% 雷属性反弹仍照旧反弹黄泉 10171
	XState.current = tq
	var tq_elem_ref_state := _fake_state("tq_elem_ref_thunder_100", [], "", {}, {"elementReflect": {"5": 1.0}})
	var tq_rb: XEnemy = tq_logic.enemies[0]
	tq_rb.state_ids.clear()
	tq_rb.add_state(tq_elem_ref_state)
	tq_rb.param_mark_dirty()
	tq_rb.param_refresh()
	check("yomi.tianqi_elem_reflect_still_reflects", _count_reflects(tq_logic.act(tq_yomi, XDB.rec("Skills", 10171), tq_rb)) > 0)
	XYomiJingliu.end_battle()

	# ---- R1 P2-2：状态 1072「挨打反击」强制行动（固定 0.25 流，开关关排入 5577、开不排入且不占回合额度；他角与天启篇照旧） ----
	XYomiJingliu.NO_COUNTER_T775 = true
	var fc_logic := _new_xiyou_battle([XYomiJingliu.YOMI, 1], 3, 80, false)
	fc_logic.random.rule = ConstStream.new(0.25)
	fc_logic.random.rule.domain = "rule"
	var fy: XActor = fc_logic.state.actor(XYomiJingliu.YOMI)
	var fo: XActor = fc_logic.state.actor(1)
	fy.equips[0] = XGear.template("weapon", 11)
	for sid in [10171, 10172, 10173, 10174]:
		fy.learn_skill(sid)
	fo.add_param(2, 100000)
	fo.add_param(4, 100000)
	for a in [fy, fo]:
		a.param_mark_dirty()
		a.param_refresh()
		a.recover_all()
	var fb: XEnemy = fc_logic.enemies[0]
	fb.add_state(1072)
	fb.param_mark_dirty()
	fb.param_refresh()

	# 开关开：黄泉 4 招均正常命中敌人且不排入 5577
	XStateEffects.clear_queues()
	for sid in [10171, 10172, 10173, 10174]:
		if fb.is_dead():
			fb.remove_state(1)
		fb.hp = fb.mhp
		if sid == 10174:
			XYomiJingliu.set_dream(fy, 9)
		var f_logs := fc_logic.act(fy, XDB.rec("Skills", sid), fb)
		var f_hits := f_logs.filter(func(l): return l.get("type") == "hit" and is_same(l.get("target"), fb)).size()
		var f_on := XStateEffects.take_forces()
		check("yomi.state1072_on_no_queue_%d" % sid, _count_forced_5577(f_on) == 0 and f_hits > 0, [f_on, f_hits])

	# 同一回合别的角色打同一敌人：1072 额度未被黄泉消耗，照旧排入 1 次 5577
	fc_logic.act(fo, XDB.rec("Skills", 1), fb)
	var f_other := XStateEffects.take_forces()
	check("yomi.state1072_other_actor_still_queues", _count_forced_5577(f_other) == 1, f_other)

	# 下一回合开关关：黄泉 10171 恢复排入 1 次 5577
	fc_logic.end_turn()
	fc_logic.start_turn()
	XYomiJingliu.NO_COUNTER_T775 = false
	XStateEffects.clear_queues()
	fc_logic.act(fy, XDB.rec("Skills", 10171), fb)
	var f_off := XStateEffects.take_forces()
	check("yomi.state1072_off_queues_5577", _count_forced_5577(f_off) == 1, f_off)
	XYomiJingliu.NO_COUNTER_T775 = true
	XYomiJingliu.end_battle()

	# 天启篇对照：挂 1072 的敌人被黄泉 10171 命中照旧排入 5577
	XState.current = tq
	tq_logic.random.rule = ConstStream.new(0.25)
	tq_logic.random.rule.domain = "rule"
	tq_logic.end_turn()
	tq_logic.start_turn()
	tq_rb.state_ids.clear()
	tq_rb.add_state(1072)
	tq_rb.param_mark_dirty()
	tq_rb.param_refresh()
	XStateEffects.clear_queues()
	tq_logic.act(tq_yomi, XDB.rec("Skills", 10171), tq_rb)
	var f_tq := XStateEffects.take_forces()
	check("yomi.tianqi_state1072_still_queues", _count_forced_5577(f_tq) == 1, f_tq)
	XYomiJingliu.end_battle()


# ---- 2. 渡鸦 R2 回归 ----
func _run_raven_10turns(tune_on: bool) -> Dictionary:
	XRaven.MP_TUNE_T775 = tune_on
	XRaven.clear_cache()
	var logic := _new_xiyou_battle([XRaven.ACTOR], 3, 80, true)
	var rv: XActor = logic.state.actor(XRaven.ACTOR)
	logic.state.set_variable(8, 20)
	for sid in [10122, 10123, 10124, 10125, 10126]:
		XSkillMastery.set_level(rv, sid, 8)
	rv.param_mark_dirty()
	rv.param_refresh()
	rv.recover_all()
	var basic_count := 0
	var skill_counts := {}
	var min_mp_rate := 1.0
	for _t in 10:
		var pick := XSmartAI.choose(logic, rv)
		var sk: Dictionary = pick.get("skill", XDB.rec("Skills", 1))
		var sid := int(sk.get("id", 1))
		if sid == 1:
			basic_count += 1
		skill_counts[sid] = int(skill_counts.get(sid, 0)) + 1
		var target = pick.get("target", logic.enemies[0])
		if target == null:
			target = logic.enemies[0]
		logic.act(rv, sk, target)
		min_mp_rate = minf(min_mp_rate, rv.mp / maxf(1.0, rv.mmp))
		logic.end_turn()
		logic.start_turn()
	XRaven.end_battle(logic.state)
	return {"basic": basic_count, "skills": skill_counts, "min_mp_rate": min_mp_rate, "end_mp_rate": rv.mp / maxf(1.0, rv.mmp)}


func _test_raven_r2() -> void:
	XRaven.MP_TUNE_T775 = true
	XRaven.clear_cache()
	var logic := _new_xiyou_battle([XRaven.ACTOR, 1], 3, 80, true)
	var rv: XActor = logic.state.actor(XRaven.ACTOR)
	var other: XActor = logic.state.actor(1)
	logic.state.set_variable(8, 20)
	for sid in [10122, 10123, 10124, 10125, 10126]:
		XSkillMastery.set_level(rv, sid, 8)
	rv.param_mark_dirty()
	rv.param_refresh()
	rv.recover_all()

	# 高难基线确认：mcr=2.0, reduce=-150%
	check("raven.hi_diff_mcr_reduce", is_equal_approx(rv.mcr, 2.0) and is_equal_approx(XBattleLogic.consume_reduce(rv, XDB.rec("Skills", 10126)), -150.0),
		[rv.mcr, XBattleLogic.consume_reduce(rv, XDB.rec("Skills", 10126))])

	# 10122 渡魂鸦啄：去 5% 蓝耗（仅 25 × 2.0 × 熟8），命中回 6% MMP
	var c10122 := int(logic.skill_cost(rv, XDB.rec("Skills", 10122)).mp)
	var exp10122 := XSkillMastery.cost(rv, XDB.rec("Skills", 10122), "mp", floori(25.0 * 2.0))
	check("raven.10122_hi_cost_0pct", c10122 == exp10122 and c10122 <= 50, [c10122, exp10122])

	# 10123～10127：综合加耗封顶 ×2.0，10127 基础 15% 不动（封顶后 2.0 × (180 + 15% MMP)）
	var c10126_on := int(logic.skill_cost(rv, XDB.rec("Skills", 10126)).mp)
	var c10127_on := int(logic.skill_cost(rv, XDB.rec("Skills", 10127)).mp)
	var exp10127_on := floori((180.0 + rv.mmp * 0.15) * 2.0)
	check("raven.10127_hi_cap_keeps_15pct", c10127_on == exp10127_on, [c10127_on, exp10127_on])

	# 对比关掉开关时的原版高难费用（原版 ×4.0，约为改后 2 倍）
	XRaven.MP_TUNE_T775 = false
	XRaven.clear_cache()
	var c10122_off := int(logic.skill_cost(rv, XDB.rec("Skills", 10122)).mp)
	var c10126_off := int(logic.skill_cost(rv, XDB.rec("Skills", 10126)).mp)
	var c10127_off := int(logic.skill_cost(rv, XDB.rec("Skills", 10127)).mp)
	var other_7225_off := int(logic.skill_cost(other, XDB.rec("Skills", 7225)).mp)
	var other_10122_off := int(logic.skill_cost(other, XDB.rec("Skills", 10122)).mp)
	XRaven.MP_TUNE_T775 = true
	XRaven.clear_cache()
	var other_7225_on := int(logic.skill_cost(other, XDB.rec("Skills", 7225)).mp)
	var other_10122_on := int(logic.skill_cost(other, XDB.rec("Skills", 10122)).mp)
	check("raven.10122_off_has_5pct", c10122_off > c10122 * 5, [c10122, c10122_off])
	# 原版高难下百分比部分 ×4.0、固定部分 ×5.0，综合封顶 ×2.0 后精确等于 2.0 × 熟8（实省 >50%）
	var exp10126_on := XSkillMastery.cost(rv, XDB.rec("Skills", 10126), "mp", floori((150.0 + rv.mmp * 0.15) * 2.0))
	check("raven.10126_cap_exact_2x", c10126_on == exp10126_on and c10126_on < int(c10126_off * 0.52), [c10126_on, exp10126_on, c10126_off])
	check("raven.10127_cap_exact_2x", c10127_on == exp10127_on and c10127_on < int(c10127_off * 0.52), [c10127_on, exp10127_on, c10127_off])
	check("raven.other_actor_cost_unchanged", other_7225_on == other_7225_off, [other_7225_on, other_7225_off])
	# R1 小o P3-1 施法者边界：非渡鸦角色查询 10122 费用不受西游档副本零比例费影响（开关关、开一致）
	check("raven.other_actor_10122_boundary", other_10122_on == other_10122_off and other_10122_on > 50, [other_10122_on, other_10122_off])

	# 装备正减耗叠加验证：高难 -150% + 正减耗 200% = +50% → 2.0 × 0.5 = 1.0（正常减耗，不被封顶误锁）
	var cr_plus := _fake_state("cr200", [], "", {"ConsumeReduceAll": "200"})
	rv.add_state(cr_plus)
	rv.refresh_passive()
	var c10127_plus := int(logic.skill_cost(rv, XDB.rec("Skills", 10127)).mp)
	var exp10127_1x := floori(floori((180.0 + rv.mmp * 0.15) * 2.0) * 0.5)
	check("raven.positive_reduce_works", c10127_plus == exp10127_1x, [c10127_plus, exp10127_1x])
	rv.remove_state(cr_plus)
	rv.refresh_passive()

	# 10122 命中回蓝 6% MMP（关开关回 2%）
	rv.mp = floorf(rv.mmp * 0.5)
	var mp_before := rv.mp
	logic.act(rv, XDB.rec("Skills", 10122), logic.enemies[0])
	var exp_gain6 := floorf(rv.mmp * 0.06)
	check("raven.10122_hit_regen_6pct", is_equal_approx(rv.mp, mp_before - float(c10122) + exp_gain6),
		[rv.mp, mp_before - float(c10122) + exp_gain6])

	XRaven.MP_TUNE_T775 = false
	XRaven.clear_cache()
	rv.mp = floorf(rv.mmp * 0.5)
	mp_before = rv.mp
	logic.act(rv, XDB.rec("Skills", 10122), logic.enemies[0])
	var exp_gain2 := floorf(rv.mmp * 0.02)
	check("raven.10122_revert_regen_2pct", is_equal_approx(rv.mp, mp_before - float(c10122_off) + exp_gain2),
		[rv.mp, mp_before - float(c10122_off) + exp_gain2])
	XRaven.MP_TUNE_T775 = true
	XRaven.clear_cache()

	# 10137 魂海刻度回合末回蓝：15 万魂=6%，7.5 万魂=3%，0 魂=0%，关开关=0%
	var mrg_extra := floorf(rv.mmp * rv.mrg)
	rv.mp = floorf(rv.mmp * 0.4)
	var mp_t := rv.mp
	logic.state.raven["soul"] = 150000.0
	logic.end_turn()
	check("raven.10137_endturn_6pct_full", is_equal_approx(rv.mp, mp_t + floorf(rv.mmp * 0.06) + mrg_extra),
		[rv.mp - mp_t, floorf(rv.mmp * 0.06) + mrg_extra])

	logic.start_turn()
	rv.mp = floorf(rv.mmp * 0.4)
	mp_t = rv.mp
	logic.state.raven["soul"] = 75000.0
	logic.end_turn()
	check("raven.10137_endturn_3pct_half", is_equal_approx(rv.mp, mp_t + floorf(rv.mmp * 0.03) + mrg_extra),
		[rv.mp - mp_t, floorf(rv.mmp * 0.03) + mrg_extra])

	logic.start_turn()
	rv.mp = floorf(rv.mmp * 0.4)
	mp_t = rv.mp
	logic.state.raven["soul"] = 0.0
	logic.end_turn()
	check("raven.10137_endturn_0pct_empty", is_equal_approx(rv.mp, mp_t + mrg_extra), [rv.mp - mp_t, mrg_extra])

	logic.start_turn()
	XRaven.MP_TUNE_T775 = false
	XRaven.clear_cache()
	rv.mp = floorf(rv.mmp * 0.4)
	mp_t = rv.mp
	logic.state.raven["soul"] = 150000.0
	logic.end_turn()
	check("raven.10137_revert_endturn_0", is_equal_approx(rv.mp, mp_t + mrg_extra), [rv.mp - mp_t, mrg_extra])
	XRaven.MP_TUNE_T775 = true
	XRaven.clear_cache()
	XRaven.end_battle(logic.state)

	# 轮回困难 26F+ ×4 熟 8 下 10 回合自动实战：改后 0 空蓝罚站，改前必罚站
	var sim_on := _run_raven_10turns(true)
	var sim_off := _run_raven_10turns(false)
	check("raven.hi_diff_10turn_no_oom", int(sim_on.basic) == 0 and int(sim_on.skills.get(10126, 0)) > 0, sim_on)
	check("raven.hi_diff_10turn_before_oom", int(sim_off.basic) > 0, sim_off)

	# 低难手感不变：普通难度 10123～10127 蓝耗改前改后完全一致，10127 基础 15% 不变
	var lo_logic := _new_xiyou_battle([XRaven.ACTOR], 3, 80, false)
	var lo_rv: XActor = lo_logic.state.actor(XRaven.ACTOR)
	for sid in [10123, 10124, 10125, 10126, 10127]:
		XRaven.MP_TUNE_T775 = true
		XRaven.clear_cache()
		var c_on := int(lo_logic.skill_cost(lo_rv, XDB.rec("Skills", sid)).mp)
		XRaven.MP_TUNE_T775 = false
		XRaven.clear_cache()
		var c_off := int(lo_logic.skill_cost(lo_rv, XDB.rec("Skills", sid)).mp)
		check("raven.lo_diff_same_%d" % sid, c_on == c_off, [c_on, c_off])
	XRaven.MP_TUNE_T775 = true
	XRaven.clear_cache()
	var lo_10127 := int(lo_logic.skill_cost(lo_rv, XDB.rec("Skills", 10127)).mp)
	check("raven.lo_10127_base_15pct", lo_10127 == floori(180.0 + lo_rv.mmp * 0.15), [lo_10127, floori(180.0 + lo_rv.mmp * 0.15)])

	# 卡片文案、原表隔离、XIYOU_REC_FAST 两路同对象、分节完整
	XDB.XIYOU_REC_FAST = true
	var rec22_fast := XDB.rec("Skills", 10122)
	var rec37_fast := XDB.rec("Skills", 10137)
	XDB.XIYOU_REC_FAST = false
	var rec22_slow := XDB.rec("Skills", 10122)
	var rec37_slow := XDB.rec("Skills", 10137)
	XDB.XIYOU_REC_FAST = true
	check("raven.rec_fast_same_object", is_same(rec22_fast, rec22_slow) and is_same(rec37_fast, rec37_slow))
	var raw22: Dictionary = XDB.table("Skills")[10122]
	var raw37: Dictionary = XDB.table("Skills")[10137]
	check("raven.base_table_untouched", str(raw22.note).contains("<MP Cost: 5%>") and str(raw22.note).contains("回复2%最大MP")
		and not str(raw37.note).contains("MP消耗倍率最高不超过2倍"))
	XHelpCard.list_costs = false
	var rows22 := XHelpCard.content(rec22_fast)
	var txt22 := "\n".join(rows22.map(func(r): return XHelpCard.plain(str(r[0]))))
	check("raven.card_10122_text", txt22.contains("消耗：25MP") and not txt22.contains("最大MP×5%") and txt22.contains("回复6%最大MP"), txt22)
	var rows37 := XHelpCard.content(rec37_fast)
	var txt37 := "\n".join(rows37.map(func(r): return XHelpCard.plain(str(r[0]))))
	check("raven.card_10137_text", txt37.contains("每回合末回复最大MP＋6%") and txt37.contains("15万灵魂时回复6%") and txt37.contains("专属主动技能的MP消耗倍率最高不超过2倍"), txt37)
	var tags22 := XHelpCard.section_tags(rows22, rec22_fast)
	var tags37 := XHelpCard.section_tags(rows37, rec37_fast)
	check("raven.card_sections_valid", tags22.size() == rows22.size() and tags37.size() == rows37.size()
		and tags22.all(func(t): return XHelpCard.SECTION_TAGS.has(t))
		and tags37.all(func(t): return XHelpCard.SECTION_TAGS.has(t)))
	XRaven.end_battle(lo_logic.state)

	# 天启篇零变化：MP_TUNE_T775=true 时天启篇下 xiyou_mp_tune() 为假、10122 仍回 2%、10137 回合末不走西游 6%、capped_mp_reduce 不生效
	var tq := XTianqi.start_new_game(3, "lianyu", [XRaven.ACTOR])
	XTianqi.take_pending()
	XState.current = tq
	if not tq.party.has(XRaven.ACTOR):
		XTianqi._joining = true
		tq.add_actor(XRaven.ACTOR)
		XTianqi._joining = false
	tq.actor_advance[XRaven.ACTOR] = 5
	var tq_rv := tq.actor(XRaven.ACTOR)
	tq_rv.change_level_mv(60)
	XRaven.sync(tq_rv)
	tq.raven["soul"] = 150000.0
	XRaven.sync(tq_rv)
	tq_rv.add_param(0, 1e12)
	tq_rv.param_mark_dirty()
	tq_rv.param_refresh()
	tq_rv.recover_all()
	check("raven.tianqi_guard_false", not XRaven.xiyou_mp_tune())
	check("raven.tianqi_cap_noop", is_equal_approx(XRaven.capped_mp_reduce(tq_rv, XDB.rec("Skills", 10126), 2.0, -150.0), -150.0))
	var tq_rand := XBattleRandom.create("0000000000000777")
	tq_rand.rule = ConstStream.new(0.5)
	tq_rand.rule.domain = "rule"
	var tq_logic := XBattleLogic.new()
	tq_logic.setup(3, tq, tq_rand)
	_boost_enemy_hp(tq_logic)
	tq_logic.start_turn()
	tq_rv.mp = floorf(tq_rv.mmp * 0.5)
	var tq_mp0 := tq_rv.mp
	var tq_c22 := int(tq_logic.skill_cost(tq_rv, XDB.rec("Skills", 10122)).mp)
	tq_logic.act(tq_rv, XDB.rec("Skills", 10122), tq_logic.enemies[0])
	check("raven.tianqi_10122_still_2pct", is_equal_approx(tq_rv.mp, tq_mp0 - float(tq_c22) + maxf(1.0, floorf(tq_rv.mmp * 0.02))),
		[tq_rv.mp, tq_mp0 - float(tq_c22) + maxf(1.0, floorf(tq_rv.mmp * 0.02))])
	var tq_mrg := floorf(tq_rv.mmp * tq_rv.mrg)
	tq_rv.mp = floorf(tq_rv.mmp * 0.4)
	var tq_mp1 := tq_rv.mp
	tq_logic.end_turn()
	check("raven.tianqi_10137_no_xiyou_regen", is_equal_approx(tq_rv.mp, tq_mp1 + tq_mrg), [tq_rv.mp - tq_mp1, tq_mrg])
	XRaven.end_battle(tq)


# ---- 3. XCanglong.original_data() 联动 ----
func _test_original_data() -> void:
	XYomiJingliu.NO_COUNTER_T775 = true
	XRaven.MP_TUNE_T775 = true
	XCanglong.original_data()
	check("original_data.disables_both", not XYomiJingliu.NO_COUNTER_T775 and not XRaven.MP_TUNE_T775)
	XYomiJingliu.NO_COUNTER_T775 = true
	XRaven.MP_TUNE_T775 = true
	XRaven.clear_cache()


func _run() -> void:
	TestEnv.isolate("xiyou_t775_yomi_raven", false)
	XTestMode.set_enabled(false)
	_test_yomi_y1()
	_test_raven_r2()
	_test_original_data()
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t775_yomi_raven", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
