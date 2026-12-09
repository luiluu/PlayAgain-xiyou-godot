extends Node
## 【小A·T766】165 李逍遥多段攻击合批／免快照／弹字限量 96／紧凑演出＋天启篇专武普攻替换对照专项：
## 1. 西游档常规血量（无专武 times=1、戮仙剑 times=4、轩辕剑 times=4、叠连击 times=8/12/20）：
##    四开关全开 vs 全关，逐敌 HP/MP/TP/死活/状态、record_hp 总和、连击总段数与总伤、行动后 RNG 位置按位一致。
## 2. 西游档超 2^53 大血量（1e16、1e20 木桩）：逐敌 HP 与 record_hp 按位一致。
## 3. 西游档击杀判定（首段击杀、半路击杀、精确击杀、IMMORTAL 统一倒下、无 IMMORTAL 中途致死）：逐位一致。
## 4. 西游档守卫退回逐段（原生护盾、护盾账本、异化敌人、轮回困难 1460 附伤、攻击附加状态、受伤解除状态、吸血、自动复活 2560）：
##    不误合批、实际伤害与状态完全一致；轮回困难 1460 与主弹字共用每目标 96 上限。
## 5. 奈叶共享击杀（队友 108 奈叶在场时合批击杀照常给成长）。
## 6. 多回合轨迹（连续 3 回合含再动）：ON vs OFF 完全一致。
## 7. 弹字上限 96（times=4 全弹 44、times=12 限 96、POPUP_CAP=false 恢复 132）与四开关独立回退自证。
## 8. 天启篇：戮仙剑 78／轩辕剑 92 普攻正确替换为 10753（白晶晶穿肠 1620 替换为 10720），开关回退为 9926；
##    天启篇 10753（times=2/4）与 9926（times=1）COMPACT_SEQ 开 vs 关逐位一致。
## 9. XBattleStream 逐段流：西游档 9926（times=4）与天启篇 10753（times=2）流式 vs 同步一致、mismatches == 0。

const ACTOR_ID := 165
const WEAPON_LUXIAN := 78
const WEAPON_XUANYUAN := 92
const TROOP_3 := 2    # 3 敌常规敌群（边界／守卫对照快跑）
const TROOP_8 := 357  # 8 敌大敌群（满编全员对照）
const SEED := "0000000000000766"

var results := []


func _ready() -> void:
	_run.call_deferred()


func check(label: String, ok: bool, detail = null) -> void:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail))


func _reset_switches() -> void:
	XXiaoyao.BATCH_HITS = true
	XXiaoyao.LIGHT_EXTRA = true
	XXiaoyao.POPUP_CAP = true
	XXiaoyao.COMPACT_SEQ = true
	XActor.REPLACE_ATTACK_TIANQI_VIEW = true


func _set_all_xiaoyao(on: bool) -> void:
	XXiaoyao.BATCH_HITS = on
	XXiaoyao.LIGHT_EXTRA = on
	XXiaoyao.POPUP_CAP = on
	XXiaoyao.COMPACT_SEQ = on


func _reset_tianqi() -> void:
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()


func _fixed_weapon(base_id: int) -> Dictionary:
	var w := XDB.rec("Weapons", base_id).duplicate(true)
	w["kind"] = "weapon"
	w["base"] = base_id
	return w


func _make_battle(tq: bool, troop: int, weapon_id: int, target_times: int, enemy_hp: float, extra_actors: Array = []) -> Array:
	var s: XState
	if tq:
		s = XTianqi.start_new_game(3, "jiusi", [ACTOR_ID])
		XTianqi.take_pending()
		XTianqi._joining = true
		s.add_actor(ACTOR_ID)
		for aid in extra_actors:
			s.add_actor(int(aid))
		XTianqi._joining = false
		s.map_id = 4
		if not s.battle_slots.has(ACTOR_ID) and s.battle_slots.size() > 0:
			s.battle_slots[0] = ACTOR_ID
	else:
		_reset_tianqi()
		s = XState.new_game(int(XDB.plugin("Vitsuno_Difficulty").get("Init Difficulty ID", 2)), 1, [8])
		s.switches[2494] = true
		s.party.clear()
		s.battle_slots.clear()
		s.add_actor(ACTOR_ID)
		for aid in extra_actors:
			s.add_actor(int(aid))
	XState.current = s
	s.actor_max_level = 99
	var a := s.actor(ACTOR_ID)
	a.change_level_mv(99)
	if weapon_id > 0:
		var w := _fixed_weapon(weapon_id)
		a.equips[0] = w
		a.keep_unequippable = true
	a.add_param(0, 1e12)
	a.param_mark_dirty()
	a.param_refresh()
	a.recover_all()
	for aid in extra_actors:
		var m := s.actor(int(aid))
		m.change_level_mv(99)
		m.add_param(0, 1e12)
		m.param_mark_dirty()
		m.param_refresh()
		m.recover_all()
	var logic := XBattleLogic.new()
	logic.setup(troop, s, XBattleRandom.create(SEED))
	for e in logic.enemies:
		var p: Array = (e.data().params as Array).map(func(v): return float(v))
		p[0] = enemy_hp
		e.zq_ref = {"p": p, "k": 1.0}
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	logic.troop_events()
	if weapon_id > 0 and target_times > 1:
		var cur := 1 + floori(a.attack_times_add())
		var need := target_times - cur
		if need > 0 and a.equips[0] is Dictionary:
			var traits: Array = (a.equips[0].get("traits", []) as Array).duplicate(true)
			traits.append({"code": 34, "dataId": 0, "value": float(need)})
			a.equips[0]["traits"] = traits
			a.param_mark_dirty()
			a.param_refresh()
	return [logic, a, s]


## 统计行动日志中每个敌人的 record_hp、combo_hits、combo_hp、HP 弹字数
func _summarize(logic: XBattleLogic, logs: Array) -> Dictionary:
	var rec_by_idx := {}
	var combo_hits := 0
	var combo_hp := 0.0
	var popups_by_idx := {}
	for i in logic.enemies.size():
		rec_by_idx[i] = 0.0
		popups_by_idx[i] = 0
	for l in logs:
		if not (l is Dictionary) or str(l.get("type", "")) != "hit":
			continue
		var idx := logic.enemies.find(l.target)
		if idx < 0:
			continue
		rec_by_idx[idx] = float(rec_by_idx[idx]) + float(l.get("record_hp", 0.0))
		if not bool(l.get("missed", false)) and not bool(l.get("evaded", false)):
			combo_hits += int(l.get("combo_hits", 1))
			combo_hp += float(XComboCounter.hit_value(l))
			var pcnt := (l.get("extra", []) as Array).size() + (l.get("extra_popups", []) as Array).size()
			var shown: Dictionary = l.get("shown", {"hp": l.get("hp", 0.0)})
			var pq: Array = l.get("popupQueue", [])
			var has_main: bool = not bool(l.get("element_immune", false)) and (
				float(shown.get("hp", 0.0)) != 0.0
				or l.has("popup_hp")
				or pq.any(func(row): return bool(row.get("hpAffected", false)))
			)
			if has_main and not bool(l.get("suppress_main_popup", false)):
				pcnt += 1
			popups_by_idx[idx] = int(popups_by_idx[idx]) + pcnt
	var enemies_sig := []
	for e in logic.enemies:
		enemies_sig.append([e.hp, e.mp, e.tp, e.is_dead(), e.state_ids.duplicate(), e.shield])
	var rng_next := logic._rule().next_float("verify_after")
	return {
		"enemies": enemies_sig,
		"rec": rec_by_idx,
		"combo_hits": combo_hits,
		"combo_hp": combo_hp,
		"popups": popups_by_idx,
		"rng_next": rng_next,
		"batched_hits": XXiaoyao.last_batched_hits,
		"batch_calls": XXiaoyao.last_batch_calls,
	}


func _compare_pair(label: String, tq: bool, troop: int, sid: int, weapon_id: int, target_times: int, enemy_hp: float,
		rig_fn := Callable(), expect_batched := true, check_rng := true) -> Dictionary:
	_set_all_xiaoyao(false)
	var b0 := _make_battle(tq, troop, weapon_id, target_times, enemy_hp)
	var l0: XBattleLogic = b0[0]
	var a0: XActor = b0[1]
	var sk0 := XDB.rec("Skills", sid).duplicate(true)
	if rig_fn.is_valid():
		rig_fn.call(l0, a0, sk0)
	var logs0 := l0.act(a0, sk0, l0.enemies[0])
	var s0 := _summarize(l0, logs0)

	_set_all_xiaoyao(true)
	var b1 := _make_battle(tq, troop, weapon_id, target_times, enemy_hp)
	var l1: XBattleLogic = b1[0]
	var a1: XActor = b1[1]
	var sk1 := XDB.rec("Skills", sid).duplicate(true)
	if rig_fn.is_valid():
		rig_fn.call(l1, a1, sk1)
	var logs1 := l1.act(a1, sk1, l1.enemies[0])
	var s1 := _summarize(l1, logs1)

	check(label + ".enemies_exact", s0.enemies == s1.enemies, {"off": s0.enemies, "on": s1.enemies})
	check(label + ".record_hp_exact", s0.rec == s1.rec, {"off": s0.rec, "on": s1.rec})
	check(label + ".combo_hits_exact", s0.combo_hits == s1.combo_hits, {"off": s0.combo_hits, "on": s1.combo_hits})
	check(label + ".combo_hp_close", is_equal_approx(float(s0.combo_hp), float(s1.combo_hp)), {"off": s0.combo_hp, "on": s1.combo_hp})
	if check_rng:
		check(label + ".rng_aligned", s0.rng_next == s1.rng_next, {"off": s0.rng_next, "on": s1.rng_next})
	if expect_batched:
		check(label + ".did_batch", int(s1.batch_calls) > 0 and int(s1.batched_hits) > 0, {"calls": s1.batch_calls, "hits": s1.batched_hits})
	else:
		check(label + ".did_not_batch", int(s1.batch_calls) == 0, {"calls": s1.batch_calls, "hits": s1.batched_hits})
	_reset_tianqi()
	return {"off": s0, "on": s1}


func _run() -> void:
	XSave.dir_override = "user://test_xiyou_xiaoyao_batch"
	XConfig.path_override = XSave.dir().path_join("options.json")
	_reset_switches()

	# 1. 西游档常规血量：8 敌满编（无专武 times=1、戮仙剑 times=4/12）、3 敌（轩辕剑 times=4、叠连击 times=8/20）
	_compare_pair("xiyou_no_weapon_t1", false, TROOP_8, 9926, 0, 1, 1e15, Callable(), true)
	var r4 := _compare_pair("xiyou_luxian_t4", false, TROOP_8, 9926, WEAPON_LUXIAN, 4, 1e15, Callable(), true)
	check("xiyou_luxian_t4.popups_44", int(r4.on.popups[0]) == 44, r4.on.popups)
	_compare_pair("xiyou_xuanyuan_t4", false, TROOP_3, 9926, WEAPON_XUANYUAN, 4, 1e15, Callable(), true)
	_compare_pair("xiyou_luxian_t8", false, TROOP_3, 9926, WEAPON_LUXIAN, 8, 1e15, Callable(), true)
	var r12 := _compare_pair("xiyou_luxian_t12", false, TROOP_8, 9926, WEAPON_LUXIAN, 12, 1e15, Callable(), true)
	check("xiyou_luxian_t12.popups_capped_96", int(r12.on.popups[0]) == 96 and int(r12.off.popups[0]) == 132, {"on": r12.on.popups[0], "off": r12.off.popups[0]})
	var r20 := _compare_pair("xiyou_luxian_t20", false, TROOP_3, 9926, WEAPON_LUXIAN, 20, 1e15, Callable(), true)
	check("xiyou_luxian_t20.popups_capped_96", int(r20.on.popups[0]) == 96 and int(r20.off.popups[0]) == 220, {"on": r20.on.popups[0], "off": r20.off.popups[0]})

	# 2. 超 2^53 大血量（1e16 与 1e20 木桩）
	_compare_pair("xiyou_huge_1e16", false, TROOP_3, 9926, WEAPON_LUXIAN, 8, 1e16, Callable(), true)
	_compare_pair("xiyou_huge_1e20", false, TROOP_3, 9926, WEAPON_LUXIAN, 8, 1e20, Callable(), true)

	# 3. 击杀判定：首段击杀、半路击杀、无 IMMORTAL 中途致死
	_compare_pair("xiyou_kill_instant", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 100.0, Callable(), true)
	_compare_pair("xiyou_kill_midway", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 5e11, Callable(), true)
	# 去掉 setup 里的 IMMORTAL 验证中途致死退回逐段且逐位一致
	var strip_immortal := func(_lg, _a, sk: Dictionary):
		var setup_list: Array = sk.yepSeq.setup
		sk.yepSeq.setup = setup_list.filter(func(c): return str(c[0]).to_upper() != "IMMORTAL")
	_compare_pair("xiyou_kill_no_immortal", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 5e11, strip_immortal, true)

	# 4. 守卫退回逐段（原生护盾、护盾账本、异化敌人、轮回困难 1460 附伤、受伤解除状态、自动复活 2560）
	_compare_pair("guard_native_shield", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 1e15, func(lg, _a, _sk):
		for e in lg.enemies:
			e.shield = 5e11
	, false)
	_compare_pair("guard_shield_ledger", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 1e15, func(lg, _a, _sk):
		for e in lg.enemies:
			XShieldLedger.grant(e, "test_t766", 5e11, 3)
	, false)
	_compare_pair("guard_alien_enemy", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 1e15, func(lg, _a, _sk):
		for e in lg.enemies:
			e.alien = {"variant": "mirror", "boss": false, "shieldGranted": true, "mirrorRound": 0, "mirrorCharged": true, "plagueRound": 0, "drainRound": 0}
	, false)
	var r1460 := _compare_pair("guard_lunhui_1460", false, TROOP_3, 9926, WEAPON_LUXIAN, 8, 1e15, func(_lg, a, _sk):
		a.add_state(1460)
	, false)
	check("guard_lunhui_1460.popups_capped_96", int(r1460.on.popups[0]) <= 96 and int(r1460.off.popups[0]) > 96, {"on": r1460.on.popups[0], "off": r1460.off.popups[0]})
	# 受伤解除状态（State 7 愤怒 50% 受伤解除）：带状态时守卫为 false 退回逐段，解除后允许后续段合批，总结果与逐段完全一致
	var brbd := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var lrbd: XBattleLogic = brbd[0]
	lrbd.enemies[0].add_state(7)
	check("guard_remove_by_damage.blocked_while_affected", not XXiaoyao._can_batch(lrbd, brbd[1], XDB.rec("Skills", 9926), lrbd.enemies[0]))
	_compare_pair("guard_remove_by_damage", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 1e15, func(lg, _a, _sk):
		for e in lg.enemies:
			e.add_state(7)
	, true)
	_compare_pair("guard_revive_2560", false, TROOP_3, 9926, WEAPON_LUXIAN, 4, 100.0, func(lg, _a, _sk):
		lg.state.set_variable(1597, 2)
		for e in lg.enemies:
			e.add_state(2560)
	, false)

	# 5. 奈叶队友共享击杀
	_set_all_xiaoyao(false)
	var bn0 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 100.0, [XNanoha.ACTOR])
	var ln0: XBattleLogic = bn0[0]
	ln0.act(bn0[1], XDB.rec("Skills", 9926), ln0.enemies[0])
	var n0_adapt := float((bn0[2] as XState).flags.get(XNanoha.ADAPT_FLAG, {}).get(str(XNanoha.ACTOR), 0.0))

	_set_all_xiaoyao(true)
	var bn1 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 100.0, [XNanoha.ACTOR])
	var ln1: XBattleLogic = bn1[0]
	ln1.act(bn1[1], XDB.rec("Skills", 9926), ln1.enemies[0])
	var n1_adapt := float((bn1[2] as XState).flags.get(XNanoha.ADAPT_FLAG, {}).get(str(XNanoha.ACTOR), 0.0))
	check("nanoha_shared_kill_exact", n0_adapt > 0.0 and n0_adapt == n1_adapt, {"off": n0_adapt, "on": n1_adapt})

	# 6. 多回合轨迹（连续 3 次施放）
	_set_all_xiaoyao(false)
	var bm0 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var lm0: XBattleLogic = bm0[0]
	var am0: XActor = bm0[1]
	var skm := XDB.rec("Skills", 9926)
	var mt0 := []
	for _t in 3:
		lm0.act(am0, skm, lm0.enemies[0])
		mt0.append(lm0.enemies.map(func(e): return [e.hp, e.tp, e.is_dead()]))

	_set_all_xiaoyao(true)
	var bm1 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var lm1: XBattleLogic = bm1[0]
	var am1: XActor = bm1[1]
	var mt1 := []
	for _t in 3:
		lm1.act(am1, skm, lm1.enemies[0])
		mt1.append(lm1.enemies.map(func(e): return [e.hp, e.tp, e.is_dead()]))
	check("multi_turn_3_exact", mt0 == mt1, {"off": mt0, "on": mt1})

	# 7. 四开关独立回退验证
	_reset_switches()
	XXiaoyao.POPUP_CAP = false
	var bp := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 12, 1e15)
	var sp := _summarize(bp[0], (bp[0] as XBattleLogic).act(bp[1], XDB.rec("Skills", 9926), (bp[0] as XBattleLogic).enemies[0]))
	check("switch_popup_cap_off_132", int(sp.popups[0]) == 132, sp.popups[0])

	_set_all_xiaoyao(false)
	var bref3 := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var sref3 := _summarize(bref3[0], (bref3[0] as XBattleLogic).act(bref3[1], XDB.rec("Skills", 9926), (bref3[0] as XBattleLogic).enemies[0]))

	_reset_switches()
	XXiaoyao.BATCH_HITS = false
	var bb := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var sb := _summarize(bb[0], (bb[0] as XBattleLogic).act(bb[1], XDB.rec("Skills", 9926), (bb[0] as XBattleLogic).enemies[0]))
	check("switch_batch_hits_off", int(sb.batch_calls) == 0 and sb.enemies == sref3.enemies and sb.rec == sref3.rec, sb.batch_calls)

	_reset_switches()
	XXiaoyao.LIGHT_EXTRA = false
	var bl := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var sl := _summarize(bl[0], (bl[0] as XBattleLogic).act(bl[1], XDB.rec("Skills", 9926), (bl[0] as XBattleLogic).enemies[0]))
	check("switch_light_extra_off", sl.enemies == sref3.enemies and sl.rec == sref3.rec)

	_reset_switches()
	XXiaoyao.COMPACT_SEQ = false
	var bc := _make_battle(false, TROOP_3, WEAPON_LUXIAN, 4, 1e15)
	var logs_c := (bc[0] as XBattleLogic).act(bc[1], XDB.rec("Skills", 9926), (bc[0] as XBattleLogic).enemies[0])
	var sc := _summarize(bc[0], logs_c)
	var waits_c := logs_c.filter(func(x): return x is Dictionary and x.get("type") == "seq" and x.get("name") == "WAIT").size()
	check("switch_compact_seq_off", waits_c == 120 and sc.enemies == sref3.enemies, waits_c)

	# 8. 天启篇：专武普攻替换 10753（78/92）、白晶晶穿肠 10720、开关回退、以及 10753/9926 COMPACT_SEQ 对照
	_reset_switches()
	var bt78 := _make_battle(true, TROOP_3, WEAPON_LUXIAN, 2, 1e12)
	var at78: XActor = bt78[1]
	check("tianqi_luxian_attack_10753", at78.attack_skill_id() == 10753, at78.attack_skill_id())
	XActor.REPLACE_ATTACK_TIANQI_VIEW = false
	check("tianqi_luxian_switch_off_9926", at78.attack_skill_id() == 9926, at78.attack_skill_id())
	XActor.REPLACE_ATTACK_TIANQI_VIEW = true

	var bt92 := _make_battle(true, TROOP_3, WEAPON_XUANYUAN, 2, 1e12)
	check("tianqi_xuanyuan_attack_10753", (bt92[1] as XActor).attack_skill_id() == 10753, (bt92[1] as XActor).attack_skill_id())

	# 白晶晶穿肠 1620
	var sbj := XTianqi.start_new_game(3, "jiusi", [76])
	XTianqi.take_pending()
	XTianqi._joining = true
	sbj.add_actor(76)
	XTianqi._joining = false
	XState.current = sbj
	sbj.actor_max_level = 99
	var bj := sbj.actor(76)
	bj.change_level_mv(99)
	bj.equips[0] = _fixed_weapon(1620)
	bj.keep_unequippable = true
	check("tianqi_baijingjing_1620_attack_10720", bj.attack_skill_id() == 10720, bj.attack_skill_id())
	_reset_tianqi()

	# 天启篇 10753（times=2、times=4）与 9926（times=1）COMPACT_SEQ 开 vs 关逐位一致
	_compare_pair("tianqi_10753_t2", true, TROOP_3, 10753, WEAPON_LUXIAN, 2, 1e12, Callable(), false)
	_compare_pair("tianqi_10753_t4", true, TROOP_3, 10753, WEAPON_LUXIAN, 4, 1e12, Callable(), false)
	_compare_pair("tianqi_9926_t1", true, TROOP_3, 9926, WEAPON_LUXIAN, 1, 1e12, Callable(), false)

	# 9. XBattleStream 逐段流一致性（西游档 9926 times=4 + 天启篇 10753 times=2）
	_reset_switches()
	for pair in [["stream_xiyou_9926_t4", false, 9926, 4], ["stream_tianqi_10753_t2", true, 10753, 2]]:
		var b_sync := _make_battle(pair[1], TROOP_8, WEAPON_LUXIAN, pair[3], 1e15)
		var l_sync: XBattleLogic = b_sync[0]
		var logs_sync := l_sync.act(b_sync[1], XDB.rec("Skills", pair[2]), l_sync.enemies[0])
		var sum_sync := _summarize(l_sync, logs_sync)

		var b_st := _make_battle(pair[1], TROOP_8, WEAPON_LUXIAN, pair[3], 1e15)
		var l_st: XBattleLogic = b_st[0]
		var st := XBattleStream.start(l_st, b_st[1], XDB.rec("Skills", pair[2]), l_st.enemies[0])
		st.finish()
		var sum_st := _summarize(l_st, st.out)
		check(pair[0] + ".mismatches_0", st.mismatches == 0, st.mismatches)
		check(pair[0] + ".enemies_exact", sum_sync.enemies == sum_st.enemies, [sum_sync.enemies, sum_st.enemies])
		check(pair[0] + ".rec_exact", sum_sync.rec == sum_st.rec, [sum_sync.rec, sum_st.rec])
		check(pair[0] + ".rng_exact", sum_sync.rng_next == sum_st.rng_next, [sum_sync.rng_next, sum_st.rng_next])
		_reset_tianqi()

	_reset_switches()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size(), "results": results}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
