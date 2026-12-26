extends Node
## T650 芙空咩咩子 K4：咩咩子 1～49 级棘刺＋50 级棘王专项测试（设定 v2.3 4.1、4.2）：
## 1) 1～49：白刺／黑刺状态栏、飞刺重砸长刺与溅射、残暴冲撞黑刺眩晕、破棘灭尽旋·天清空进软化、碎刺、绝境再生翻倍、噬龙咆哮补满再动；
## 2) 棘王：金刚棘开战 5 层、连斩剥 1／棘钉剥 2 且敌人扣不了、每回合长回、裂伤 0～5（领域先 +1 再流血、冲撞爆 2、奥义爆全场）；
## 3) 55 级棘钉连射常规招（6 段、冷却 3、半血再动）；咆哮被控自动放出（含 P3③ 混乱不改目标）、棘王咆哮免控；
## 4) 再动 ≤1：棘钉再动后同回合咆哮不再给；
## 5) 棘王存存档字段（P3④）不进对象 meta；西游档零改动与开关回退。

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
	logic.turn = 1
	logic._acted = {}
	logic.current_order = []
	return logic


func _make_tanky(logic: XBattleLogic) -> void:
	for e in logic.enemies:
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp


func _find_state_by_restriction(min_r: int, max_r: int) -> int:
	var states: Array = XDB.table("States")
	for i in range(2, states.size()):
		var st = states[i]
		if st is Dictionary and str(st.get("name", "")) != "":
			var r := int(st.get("restriction", 0))
			if r >= min_r and r <= max_r and int(st.get("autoRemovalTiming", 0)) in [1, 2]:
				return i
	return 0


func _hits(logs: Array, u, sid: int) -> Array:
	return logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), u) and int(l.get("skill", {}).get("id", 0)) == sid)


func _sk(id: int) -> Dictionary:
	return XDB.rec("Skills", id)


func _run() -> void:
	XMessageBox.auto = true
	XTianqiFukongRelic.ENABLED = false  # T918：本场量技能本身，不戴专属法宝（法宝联动在 xiyou_tianqi_fukong_relic）
	XTianqiFukong.ENABLED = true
	XTianqiMiemiezi.ENABLED = true
	XTianqiFukong.clear_cache()
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}

	_test_base_spikes()
	_test_base_crack_soft_roar_frenzy()
	_test_king_diamond_and_lacer()
	_test_king_needles_extra_and_cap()
	_test_king_roar_control()
	_test_king_counter_apex()
	_test_save_field_and_xiyou_guard()
	_test_r1_fixes()

	XTianqiPlaceholders.unlock_override = {}
	XTianqiFukongRelic.ENABLED = true
	XTianqiFukong.ENABLED = true
	XTianqiMiemiezi.ENABLED = true
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 1. 1～49：白刺、黑刺、飞刺重砸、冲撞、奥义、软化 ----

func _test_base_spikes() -> void:
	var s := _new_tianqi_state()
	XTianqiMiemiezi.set_king(false, s)
	var mm := s.actor(182)
	mm.change_level(40)  # 学到 40 级奥义，未学 45 绝境再生
	var logic := _make_logic(s, [182], 2)
	_make_tanky(logic)
	var mmb = logic.actors[0]
	var e = logic.enemies[0]
	check("base_not_king", not XTianqiMiemiezi.is_king(mmb) and XTianqiFukong.form_of(mmb) == "miemiezi_base")
	check("base_start_pressure_2", XTianqiMiemiezi.spikes(mmb) == 2 and mmb.state_ids.has(XTianqiMiemiezi.ST_WHITE_1 + 1), [XTianqiMiemiezi.spikes(mmb), mmb.state_ids])
	var cri0 := float(mmb.xparam(2))
	check("white_crit_trait", XTianqiMiemiezi.state_rec(XTianqiMiemiezi.ST_WHITE_1 + 1, XDB.table("States")).traits[0].value == 0.10)
	check("dive_needs_black", not XTianqiMiemiezi.meets(mmb, _sk(XTianqiMiemiezi.MM_RUINER_DIVE)))

	var logs := logic.act(mmb, _sk(XTianqiMiemiezi.MM_FLYING_SPIKE), e)
	var others: int = logic.alive(logic.enemies).size() - 1
	var splash := _hits(logs, mmb, XTianqiMiemiezi.SK_THORN).size()
	check("spike_plus2_and_splash", XTianqiMiemiezi.spikes(mmb) == 4 and mmb.state_ids.has(XTianqiMiemiezi.ST_WHITE_1 + 3)
			and splash == mini(XTianqiMiemiezi.SPLASH_COUNT, others), [XTianqiMiemiezi.spikes(mmb), splash, others])
	var ops := XTianqiMiemiezi.damage_ops(_sk(XTianqiMiemiezi.MM_FLYING_SPIKE), mmb, e)
	var cadd := 0.0
	for o in ops:
		if str(o.field) == "criticalAdd":
			cadd += float(o.value)
	check("white4_crit_dmg_40", is_equal_approx(cadd, 0.40), ops)

	logs = logic.act(mmb, _sk(XTianqiMiemiezi.MM_FLYING_SPIKE), e)
	check("black_at_5", XTianqiMiemiezi.spikes(mmb) == 5 and XTianqiMiemiezi.is_black(mmb) and mmb.state_ids.has(XTianqiMiemiezi.ST_BLACK)
			and not mmb.state_ids.has(XTianqiMiemiezi.ST_WHITE_1 + 3), mmb.state_ids)
	ops = XTianqiMiemiezi.damage_ops(_sk(XTianqiMiemiezi.MM_FLYING_SPIKE), mmb, e)
	var ign := 1.0
	cadd = 0.0
	for o in ops:
		if str(o.field) == "physicalDefenseRate":
			ign *= float(o.value)
		if str(o.field) == "criticalAdd":
			cadd += float(o.value)
	check("black_ignore25_crit100", is_equal_approx(ign, 0.75) and is_equal_approx(cadd, 1.0), ops)
	check("black_crit_rate_50", float(mmb.xparam(2)) - cri0 >= 0.39, [cri0, mmb.xparam(2)])

	# 黑刺冲撞：眩晕＋破甲＋暴伤 +30%
	mmb.cooldowns.clear()
	XTianqiMiemiezi._cast = {"black": true}
	ops = XTianqiMiemiezi.damage_ops(_sk(XTianqiMiemiezi.MM_BRUTAL_CHARGE), mmb, e)
	XTianqiMiemiezi._cast = {}
	cadd = 0.0
	for o in ops:
		if str(o.field) == "criticalAdd":
			cadd += float(o.value)
	check("charge_black_cdmg_130", is_equal_approx(cadd, 1.30), ops)
	logs = logic.act(mmb, _sk(XTianqiMiemiezi.MM_BRUTAL_CHARGE), e)
	check("charge_black_stun_break", e.state_ids.has(XTianqiMiemiezi.STUN_STATE) and e.state_ids.has(XTianqiMiemiezi.ST_ARMOR_BREAK), e.state_ids)
	e.remove_state(XTianqiMiemiezi.STUN_STATE)

	# 奥义：黑刺才可放；全体＋5 根黑刺；放完清空、进软化
	check("dive_meets_black", XTianqiMiemiezi.meets(mmb, _sk(XTianqiMiemiezi.MM_RUINER_DIVE)))
	logs = logic.act(mmb, _sk(XTianqiMiemiezi.MM_RUINER_DIVE), e)
	var thorns := _hits(logs, mmb, XTianqiMiemiezi.SK_THORN).size()
	check("dive_5_thorns_clear_soft", thorns == XTianqiMiemiezi.BLACK_THORN_COUNT and XTianqiMiemiezi.spikes(mmb) == 0 and XTianqiMiemiezi.is_soft(mmb)
			and not mmb.state_ids.has(XTianqiMiemiezi.ST_BLACK), [thorns, XTianqiMiemiezi.spikes(mmb), mmb.state_ids])
	# 软化最多 2 回合
	logic.turn = 3
	XTianqiMiemiezi.start_turn(logic)
	check("soft_expires_2_turns", not XTianqiMiemiezi.is_soft(mmb), mmb.state_ids)
	logic.end_battle()


func _test_base_crack_soft_roar_frenzy() -> void:
	var s := _new_tianqi_state()
	XTianqiMiemiezi.set_king(false, s)
	var mm := s.actor(182)
	mm.change_level(49)
	var logic := _make_logic(s, [182], 2)
	_make_tanky(logic)
	var mmb = logic.actors[0]
	var e = logic.enemies[0]
	XTianqiMiemiezi.set_spikes(logic, mmb, 5)
	# 黑刺单次受伤超最大生命 30% 碎 1 层，进软化，这一下不长刺
	var v := XTianqiMiemiezi.hp_damage(logic, e, mmb, float(mmb.mhp) * 0.31)
	check("crack_to_4_soft", XTianqiMiemiezi.spikes(mmb) == 4 and XTianqiMiemiezi.is_soft(mmb) and v > 0.0, [XTianqiMiemiezi.spikes(mmb), mmb.state_ids])
	# 小伤不碎（白刺无碎层判断）
	XTianqiMiemiezi.hp_damage(logic, e, mmb, float(mmb.mhp) * 0.5)
	check("white_no_crack", XTianqiMiemiezi.spikes(mmb) == 4)
	# 绝境再生：软化中长刺翻倍；长成黑刺软化结束
	XTianqiMiemiezi.gain_spikes(logic, mmb, 1)
	check("desperate_double_black_ends_soft", XTianqiMiemiezi.spikes(mmb) == 5 and not XTianqiMiemiezi.is_soft(mmb), [XTianqiMiemiezi.spikes(mmb), mmb.state_ids])
	# 同一行动结果里移除过的状态当次加不回（原版 isStateRemoved），换一次行动结果再测
	logic.end_battle()
	mmb.runtime_result = XResourceContext.empty_result()
	logic = _make_logic(s, [182], 2)
	_make_tanky(logic)
	mmb = logic.actors[0]
	e = logic.enemies[0]
	XTianqiMiemiezi.set_spikes(logic, mmb, 0)
	XTianqiMiemiezi.enter_soft(logic, mmb)
	XTianqiMiemiezi.gain_spikes(logic, mmb, 2)
	check("desperate_double_4", XTianqiMiemiezi.spikes(mmb) == 4, XTianqiMiemiezi.spikes(mmb))

	# 噬龙咆哮：补满黑刺＋再动（占名额）
	mmb.cooldowns.clear()
	logic.current_order = []
	XTianqiMiemiezi.set_spikes(logic, mmb, 1)
	logic.act(mmb, _sk(XTianqiMiemiezi.MM_DRAGON_ROAR), mmb)
	check("roar_full_black_extra", XTianqiMiemiezi.is_black(mmb) and logic.current_order.size() == 1 and is_same(logic.current_order[0], mmb),
			[XTianqiMiemiezi.spikes(mmb), logic.current_order.size()])
	logic.current_order = []

	# 噬龙狂热：击败敌人回 TP 并追击一次飞刺重砸；追击不长刺、每回合 1 次
	var e2 = logic.enemies[1] if logic.enemies.size() > 1 else e
	e2.hp = 1
	XTianqiMiemiezi.set_spikes(logic, mmb, 0)
	mmb.tp = 0
	var logs := logic.act(mmb, _sk(XTianqiMiemiezi.MM_FLYING_SPIKE), e2)
	var chased := logs.any(func(l): return str(l.get("text", "")).contains("噬龙狂热"))
	check("frenzy_chase_no_spike", chased and XTianqiMiemiezi.spikes(mmb) == 2 and float(mmb.tp) >= XTianqiMiemiezi.FRENZY_TP,
			[chased, XTianqiMiemiezi.spikes(mmb), mmb.tp])
	# 低血增伤
	e.hp = int(e.mhp * 0.4)
	var ops := XTianqiMiemiezi.damage_ops(_sk(XTianqiMiemiezi.MM_FLYING_SPIKE), mmb, e)
	check("frenzy_low_hp_bonus", ops.any(func(o): return str(o.field) == "finalMultiplier" and is_equal_approx(float(o.value), 1.0 + XTianqiMiemiezi.FRENZY_RATE)), ops)
	logic.end_battle()


# ---- 2. 棘王：金刚棘、裂伤 ----

func _king_logic(level := 60) -> Array:
	var s := _new_tianqi_state()
	var mm := s.actor(182)
	mm.change_level(level)
	mm.recover_all()  # T662 技能落 MP 消耗，升级后补满蓝
	XTianqiFukong.set_miemiezi_king(mm, true)
	var logic := _make_logic(s, [182], 2)
	_make_tanky(logic)
	return [s, logic, logic.actors[0]]


func _test_king_diamond_and_lacer() -> void:
	var r := _king_logic(55)
	var s: XState = r[0]
	var logic: XBattleLogic = r[1]
	var mmb = r[2]
	var e = logic.enemies[0]
	check("king_form", XTianqiMiemiezi.is_king(mmb) and XTianqiFukong.form_of(mmb) == "miemiezi_king" and mmb.attack_skill_id() == XTianqiMiemiezi.MM_KING_SPIKE)
	check("king_diamond_5_state", XTianqiMiemiezi.diamond(mmb) == 5 and mmb.state_ids.has(XTianqiMiemiezi.ST_DIAMOND_1 + 4)
			and str(XDB.rec("States", XTianqiMiemiezi.ST_DIAMOND_1 + 4).name) == "金刚棘·五" and str(XDB.rec("States", XTianqiMiemiezi.ST_DIAMOND_0).name) == "金刚棘", mmb.state_ids)
	check("king_no_white_black", not mmb.state_ids.has(XTianqiMiemiezi.ST_BLACK) and not XTianqiMiemiezi.is_black(mmb) and XTianqiMiemiezi.spikes(mmb) == 0)

	# 敌人打不掉金刚棘（大伤也不碎）
	XTianqiMiemiezi.hp_damage(logic, e, mmb, float(mmb.mhp) * 0.5)
	check("king_no_crack", XTianqiMiemiezi.diamond(mmb) == 5)

	# 连斩：5 段，主目标裂伤叠满、其余 +2，剥 1 层；全体飞刺无视 50%
	var slash := _sk(XTianqiMiemiezi.MM_KING_SLASH)
	check("slash_5_hits_cd3", int(slash.get("repeats", 1)) == 5 and int(XDB.rec("Skills", XTianqiMiemiezi.MM_KING_NEEDLES).get("repeats", 1)) == 6)
	var logs := logic.act(mmb, slash, e)
	var all_lacer := logic.alive(logic.enemies).all(func(x): return XTianqiMiemiezi.lacer(x) == (5 if is_same(x, e) else 2))
	check("slash_lacer_full_others2_strip1", all_lacer and XTianqiMiemiezi.diamond(mmb) == 4 and mmb.state_ids.has(XTianqiMiemiezi.ST_DIAMOND_1 + 3)
			and _hits(logs, mmb, XTianqiMiemiezi.SK_THORN).size() == logic.alive(logic.enemies).size(),
			[logic.enemies.map(func(x): return XTianqiMiemiezi.lacer(x)), XTianqiMiemiezi.diamond(mmb)])
	check("lacer_state_bar", e.state_ids.has(XTianqiMiemiezi.ST_LACER_1 + 4) and str(XDB.rec("States", XTianqiMiemiezi.ST_LACER_1 + 4).name) == "裂伤·五"
			and XTianqiMiemiezi.ST_LACER_1 != 2637)
	check("slash_cd_3", mmb.cooldown_left(XTianqiMiemiezi.MM_KING_SLASH) >= 2, mmb.cooldown_left(XTianqiMiemiezi.MM_KING_SLASH))

	# 每回合开始金刚棘 +1
	logic.turn = 2
	XTianqiMiemiezi.start_turn(logic)
	check("diamond_regen_1", XTianqiMiemiezi.diamond(mmb) == 5)

	# 金刚飞刺砸：开尖刺领域；敌方行动前先 +1 再按层流血
	var e2 = logic.enemies[1] if logic.enemies.size() > 1 else e
	XTianqiMiemiezi.set_lacer(logic, e2, 0)
	logic.act(mmb, _sk(XTianqiMiemiezi.MM_KING_SPIKE), e)
	check("king_spike_field", mmb.state_ids.has(XTianqiMiemiezi.ST_FIELD))
	var before_lacer := XTianqiMiemiezi.lacer(e2)
	var hp0 := float(e2.hp)
	var bl := XTianqiMiemiezi.before_action(logic, e2)
	check("field_plus1_then_bleed", XTianqiMiemiezi.lacer(e2) == mini(5, before_lacer + 1) and float(e2.hp) < hp0
			and _hits(bl, mmb, XTianqiMiemiezi.SK_BLEED).size() == 1, [before_lacer, XTianqiMiemiezi.lacer(e2), hp0, e2.hp])

	# 裂地冲撞：先挂 1 层再爆 2 层
	XTianqiMiemiezi.set_lacer(logic, e2, 3)
	mmb.cooldowns.clear()
	logs = logic.act(mmb, _sk(XTianqiMiemiezi.MM_KING_CHARGE), e2)
	check("charge_add1_detonate2", XTianqiMiemiezi.lacer(e2) == 2 and _hits(logs, mmb, XTianqiMiemiezi.SK_DETONATE).size() == 1
			and e2.state_ids.has(XTianqiMiemiezi.STUN_STATE) and e2.state_ids.has(XTianqiMiemiezi.ST_ARMOR_BREAK), [XTianqiMiemiezi.lacer(e2), e2.state_ids])

	# 奥义·极：不扣金刚棘，引爆全场，回血封顶 30%
	mmb.hp = 1
	var d0 := XTianqiMiemiezi.diamond(mmb)
	mmb.cooldowns.clear()
	logs = logic.act(mmb, _sk(XTianqiMiemiezi.MM_KING_DIVE), e)
	var zero := logic.alive(logic.enemies).all(func(x): return XTianqiMiemiezi.lacer(x) == 0)
	check("king_dive_detonate_all_no_strip", zero and XTianqiMiemiezi.diamond(mmb) == d0 and float(mmb.hp) > 1.0
			and mmb.cooldown_left(XTianqiMiemiezi.MM_KING_DIVE) >= 4,
			[logic.enemies.map(func(x): return XTianqiMiemiezi.lacer(x)), XTianqiMiemiezi.diamond(mmb), mmb.hp])
	# 敌方行动前流血致死：这次不出手（battle_logic.act 挂点）
	var e3 = logic.enemies[logic.enemies.size() - 1]
	XTianqiMiemiezi.set_lacer(logic, e3, 5)
	e3.hp = 1
	var la := logic.act(e3, e3.attack_skill(), mmb)
	var e3_hit := la.any(func(l): return str(l.get("type", "")) == "hit" and is_same(l.get("user"), e3))
	check("bleed_kill_before_action", e3.is_dead() and not e3_hit and _hits(la, mmb, XTianqiMiemiezi.SK_BLEED).size() == 1, [e3.hp, e3_hit])
	# 裂伤 3 回合到期
	XTianqiMiemiezi.add_lacer(logic, e, 2)
	logic.turn = int(logic.turn) + XTianqiMiemiezi.LACER_TURNS
	XTianqiMiemiezi.start_turn(logic)
	check("lacer_expire_3", XTianqiMiemiezi.lacer(e) == 0 and not e.state_ids.has(XTianqiMiemiezi.ST_LACER_1 + 1))
	logic.end_battle()
	XTianqiMiemiezi.set_king(false, s)


func _test_king_needles_extra_and_cap() -> void:
	var r := _king_logic(55)
	var s: XState = r[0]
	var logic: XBattleLogic = r[1]
	var mmb = r[2]
	var e = logic.enemies[0]
	# 金刚棘不够放不出
	XTianqiMiemiezi.set_diamond(logic, mmb, 1)
	check("needles_need_2", not XTianqiMiemiezi.meets(mmb, _sk(XTianqiMiemiezi.MM_KING_NEEDLES)) and XTianqiMiemiezi.meets(mmb, _sk(XTianqiMiemiezi.MM_KING_SLASH)))
	XTianqiMiemiezi.set_diamond(logic, mmb, 0)
	check("diamond_0_still_lacer_ignore", not XTianqiMiemiezi.meets(mmb, _sk(XTianqiMiemiezi.MM_KING_SLASH)) and mmb.state_ids.has(XTianqiMiemiezi.ST_DIAMOND_0)
			and XTianqiMiemiezi.damage_ops(_sk(XTianqiMiemiezi.MM_KING_SPIKE), mmb, e).any(func(o): return str(o.field) == "physicalDefenseRate"))
	XTianqiMiemiezi.set_diamond(logic, mmb, 5)
	# 棘钉：每层裂伤 +6% 封顶 30%
	XTianqiMiemiezi.set_lacer(logic, e, 5)
	var ops := XTianqiMiemiezi.damage_ops(_sk(XTianqiMiemiezi.MM_KING_NEEDLES), mmb, e)
	check("needles_lacer_bonus_30", ops.any(func(o): return str(o.field) == "finalMultiplier" and is_equal_approx(float(o.value), 1.30)), ops)
	# 半血以下：剥 2 层、再动 1 次
	e.hp = int(e.mhp * 0.4)
	logic.current_order = []
	var logs := logic.act(mmb, _sk(XTianqiMiemiezi.MM_KING_NEEDLES), e)
	check("needles_6_hits_strip2_extra", _hits(logs, mmb, XTianqiMiemiezi.MM_KING_NEEDLES).size() == 6 and XTianqiMiemiezi.diamond(mmb) == 3
			and logic.current_order.size() == 1 and mmb.cooldown_left(XTianqiMiemiezi.MM_KING_NEEDLES) >= 2,
			[_hits(logs, mmb, XTianqiMiemiezi.MM_KING_NEEDLES).size(), XTianqiMiemiezi.diamond(mmb), logic.current_order.size()])
	# 再动里放咆哮：本回合名额已用，不再给
	logic.current_order.pop_front()
	mmb.cooldowns.clear()
	logic.act(mmb, _sk(XTianqiMiemiezi.MM_THORN_ROAR), mmb)
	check("extra_cap_1", logic.current_order.is_empty() and XTianqiMiemiezi.diamond(mmb) == 5, [logic.current_order.size(), XTianqiMiemiezi.diamond(mmb)])
	logic.end_battle()
	XTianqiMiemiezi.set_king(false, s)


func _test_king_roar_control() -> void:
	var stun_id := _find_state_by_restriction(4, 4)
	var conf_id := _find_state_by_restriction(1, 3)
	var r := _king_logic(55)
	var s: XState = r[0]
	var logic: XBattleLogic = r[1]
	var mmb = r[2]
	var e = logic.enemies[0]
	XTianqiMiemiezi.set_diamond(logic, mmb, 1)
	logic._state_add(mmb, stun_id)
	check("king_auto_roar_ready", not XTianqiFukong.auto_roar_command(logic, mmb).is_empty()
			and int(XTianqiFukong.auto_roar_command(logic, mmb)[0].id) == XTianqiMiemiezi.MM_THORN_ROAR)
	var logs := logic.run_turn({mmb: [_sk(XTianqiMiemiezi.MM_KING_SPIKE), e]})
	var spike_fired := _hits(logs, mmb, XTianqiMiemiezi.MM_KING_SPIKE).size() > 0
	check("king_auto_roar_full_immune", spike_fired and not mmb.state_ids.has(stun_id) and XTianqiMiemiezi.diamond(mmb) >= 5
			and mmb.state_ids.has(XTianqiMiemiezi.ST_ROAR_KING) and logic.alive(logic.enemies).all(func(x): return x.state_ids.has(XTianqiMiemiezi.ST_COWER)),
			[spike_fired, mmb.state_ids, XTianqiMiemiezi.diamond(mmb)])
	logic._state_add(mmb, stun_id)
	check("king_roar_blocks_control", not mmb.state_ids.has(stun_id) and logic.can_move(mmb))
	logic.end_battle()

	# P3③：混乱时自动咆哮的目标不被 XConfusion 改走
	var logic2 := _make_logic(s, [182], 2)
	_make_tanky(logic2)
	var m2 = logic2.actors[0]
	m2.cooldowns.clear()
	logic2._state_add(m2, conf_id)
	var roar := _sk(XTianqiMiemiezi.MM_THORN_ROAR)
	var tl := logic2.targets_for(m2, roar, m2, true)
	check("confusion_keeps_roar_target", XConfusion.confused(m2) and XTianqiMiemiezi.keeps_own_target(m2, roar)
			and tl.size() == 1 and is_same(tl[0], m2), tl.map(func(b): return b.display_name()))
	check("confusion_spike_still_confused", not XTianqiMiemiezi.keeps_own_target(m2, _sk(XTianqiMiemiezi.MM_KING_SPIKE)))
	logic2.end_battle()
	XTianqiMiemiezi.set_king(false, s)


func _test_king_counter_apex() -> void:
	var r := _king_logic(60)
	var s: XState = r[0]
	var logic: XBattleLogic = r[1]
	var mmb = r[2]
	var e = logic.enemies[0]
	# 剥落反击：每回合最多 2 次，不扣金刚棘，附 1 层裂伤
	mmb.add_param(0, 9999999.0)
	mmb.param_refresh()
	mmb.hp = mmb.mhp
	var n := 0
	for i in 3:
		var logs := logic.act(e, e.attack_skill(), mmb)
		n += logs.filter(func(l): return str(l.get("text", "")).contains("反击")).size()
	check("counter_2_per_turn_no_strip", n == 2 and XTianqiMiemiezi.diamond(mmb) == 5 and XTianqiMiemiezi.lacer(e) >= 1, [n, XTianqiMiemiezi.diamond(mmb), XTianqiMiemiezi.lacer(e)])
	# 生态霸主：损失 50% 生命 → 攻击、速度 +15%
	mmb.hp = int(mmb.mhp * 0.5)
	check("apex_param_15", is_equal_approx(XTianqiMiemiezi.param_rate(mmb, 2), 1.15) and is_equal_approx(XTianqiMiemiezi.param_rate(mmb, 6), 1.15), XTianqiMiemiezi.param_rate(mmb, 2))
	mmb.hp = 1
	check("apex_cap_30", is_equal_approx(XTianqiMiemiezi.param_rate(mmb, 2), 1.27) or XTianqiMiemiezi.param_rate(mmb, 2) <= 1.30)
	# 每场 1 次免死
	mmb.hp = 100
	var v := XTianqiMiemiezi.hp_damage(logic, e, mmb, 999999.0)
	var v2 := XTianqiMiemiezi.hp_damage(logic, e, mmb, 999999.0)
	check("apex_save_once", is_equal_approx(v, 99.0) and v2 == 999999.0, [v, v2])
	# 嗜血狂战：按全场裂伤层数加暴伤，封顶 15 层
	for x in logic.alive(logic.enemies):
		XTianqiMiemiezi.set_lacer(logic, x, 5)
	var ops := XTianqiMiemiezi.damage_ops(_sk(XTianqiMiemiezi.MM_KING_SPIKE), mmb, e)
	var cadd := 0.0
	for o in ops:
		if str(o.field) == "criticalAdd":
			cadd += float(o.value)
	var tot: int = mini(15, XTianqiMiemiezi.field_lacer_total(logic))
	check("berserk_crit_cap", is_equal_approx(cadd, 1.0 + 0.02 * float(tot)), [cadd, tot])
	logic.end_battle()
	XTianqiMiemiezi.set_king(false, s)


# ---- 5. 存档字段、西游档零改动、开关 ----

func _test_save_field_and_xiyou_guard() -> void:
	var s := _new_tianqi_state()
	var mm := s.actor(182)
	mm.change_level(50)
	XTianqiFukong.set_miemiezi_king(mm, true)
	check("king_in_save_flags", bool(s.flags.tianqi.get(XTianqiMiemiezi.SAVE_SECTION, {}).get(XTianqiMiemiezi.SAVE_KEY, false)) and not mm.has_meta("tq_miemiezi_king")
			and mm.skill_ids.has(XTianqiMiemiezi.MM_KING_IMMORTAL))
	var back := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	check("king_survives_save", XTianqiMiemiezi.is_king_saved(back))
	XState.current = s
	mm.change_level(49)
	check("king_needs_lv50", XTianqiFukong.form_of(mm) == "miemiezi_base")
	XTianqiFukong.set_miemiezi_king(mm, false)
	check("king_cleared", not XTianqiMiemiezi.is_king_saved(s) and not s.flags.tianqi.get(XTianqiMiemiezi.SAVE_SECTION, {}).has(XTianqiMiemiezi.SAVE_KEY))

	var xiyou := XState.new_game_blank()
	XState.current = xiyou
	check("xiyou_no_states_skills", XDB.rec("States", XTianqiMiemiezi.ST_WHITE_1).is_empty() and XDB.rec("States", XTianqiMiemiezi.ST_LACER_1).is_empty()
			and XDB.rec("Skills", XTianqiMiemiezi.SK_THORN).is_empty() and XDB.rec("Skills", XTianqiMiemiezi.MM_KING_NEEDLES).is_empty())
	check("xiyou_hidden", XTianqiPlaceholders.hidden(182, xiyou) and not XTianqiMiemiezi._on(xiyou))

	var tq := _new_tianqi_state()
	XTianqiMiemiezi.ENABLED = false
	check("switch_off", XDB.rec("States", XTianqiMiemiezi.ST_WHITE_1).is_empty() and XDB.rec("Skills", XTianqiMiemiezi.SK_THORN).is_empty())
	XTianqiMiemiezi.ENABLED = true
	check("switch_on", not XDB.rec("States", XTianqiMiemiezi.ST_WHITE_1).is_empty() and not XDB.rec("Skills", XTianqiMiemiezi.SK_THORN).is_empty())
	XState.current = tq


# ---- 6. R1（小A Neon 核查 P2×6、P3、文字）回归 ----

func _find_buff_state() -> int:
	var states: Array = XDB.table("States")
	for i in range(2, states.size()):
		var st = states[i]
		if st is Dictionary and str(st.get("name", "")) != "" and int(st.get("restriction", 0)) == 0 \
				and XBossStatus.kind_of(st) == "Buff" and int(st.get("iconIndex", 0)) > 0 and (st.get("traits", []) as Array).is_empty():
			return i
	return 0


func _test_r1_fixes() -> void:
	var M := XTianqiMiemiezi
	# P2-1：流血、引爆必中（hitType 0），仍是物理伤害
	var sb := XDB.rec("Skills", M.SK_BLEED)
	var sd := XDB.rec("Skills", M.SK_DETONATE)
	check("r1_p2_1_bleed_certain_hit", int(sb.get("hitType", -1)) == 0 and int(sd.get("hitType", -1)) == 0
			and int(sb.damage.type) == 1 and int(sd.damage.type) == 1, [sb.get("hitType"), sd.get("hitType")])

	# P2-2：引爆先结算再移层——嗜血狂战按引爆前的层数吸血
	var r := _king_logic(60)
	var s: XState = r[0]
	var logic: XBattleLogic = r[1]
	var mmb = r[2]
	var e = logic.enemies[0]
	for x in logic.enemies:
		M.set_lacer(logic, x, 0)
	M.set_lacer(logic, e, 5)
	mmb.hp = 1
	var dl := M._detonate(logic, mmb, e, 5)
	check("r1_p2_2_detonate_settle_then_remove", _hits(dl, mmb, M.SK_DETONATE).size() == 1 and M.lacer(e) == 0 and float(mmb.hp) > 1.0,
			[M.lacer(e), mmb.hp])
	# 文字：裂伤、金刚棘 0 层
	check("r1_text_lacer", str(XDB.rec("States", M.ST_LACER_1 + 2).get("note", "")).contains("裂伤（咩咩子，3/5层）：持续3回合；行动前每层受咩咩子物攻 ×80%物理伤害，可暴击。</StateNote>"),
			XDB.rec("States", M.ST_LACER_1 + 2).get("note"))
	check("r1_text_diamond0", str(XDB.rec("States", M.ST_DIAMOND_0).get("note", "")).contains("金刚棘0层：当前无暴击加成；仍无视25%物抗，出手必附裂伤。</StateNote>"),
			XDB.rec("States", M.ST_DIAMOND_0).get("note"))

	# P2-5：非标准行动（敌人没有行动，started＝false）也保底结算生态霸主免死后的解控与反击
	mmb.hp = 100
	var stun_id := _find_state_by_restriction(4, 4)
	logic._state_add(mmb, stun_id)
	var v := M.hp_damage(logic, e, mmb, 999999.0)
	var la := logic.act(e, null, null)
	var apex_txt := la.any(func(l): return str(l.get("text", "")) == "%s触发生态霸主，保留1点生命！" % mmb.display_name())
	check("r1_p2_5_apex_flush_nonstandard", is_equal_approx(v, 99.0) and apex_txt and not mmb.state_ids.has(stun_id)
			and M._pending.is_empty() and _hits(la, mmb, M.MM_KING_SPIKE).size() >= 1, [v, apex_txt, mmb.state_ids])
	logic.end_battle()
	M.set_king(false, s)

	# P2-3：噬龙威压认敌方正面状态
	var s2 := _new_tianqi_state()
	M.set_king(false, s2)
	s2.actor(182).change_level(40)
	var lg := _make_logic(s2, [182], 2)
	_make_tanky(lg)
	var m2 = lg.actors[0]
	var e2 = lg.enemies[0]
	M.set_spikes(lg, m2, 1)
	var buff_id := _find_buff_state()
	var before := M._has_buff(e2)
	if buff_id > 0:
		lg._state_add(e2, buff_id)
	var ign := 1.0
	for o in M.damage_ops(_sk(M.MM_FLYING_SPIKE), m2, e2):
		if str(o.field) == "physicalDefenseRate":
			ign *= float(o.value)
	check("r1_p2_3_pressure_buff_state", buff_id > 0 and not before and e2.state_ids.has(buff_id) and M._has_buff(e2)
			and is_equal_approx(ign, 1.0 - M.PRESSURE_IGNORE_DEF), [buff_id, before, e2.state_ids, ign])
	e2.remove_state(buff_id)

	# P2-4：主目标闪避——溅射不落到原主目标，也不给 +2 棘刺
	M.set_spikes(lg, m2, 1)
	M.begin(lg, m2, _sk(M.MM_FLYING_SPIKE))
	M._cast.main = e2
	var fl := M._finish_cast(lg, m2, M.MM_FLYING_SPIKE)
	var splash_on_main := _hits(fl, m2, M.SK_THORN).any(func(l): return is_same(l.get("target"), e2))
	check("r1_p2_4_evaded_main_no_splash_no_spike", not splash_on_main and M.spikes(m2) == 1
			and _hits(fl, m2, M.SK_THORN).size() == mini(M.SPLASH_COUNT, lg.alive(lg.enemies).size() - 1),
			[splash_on_main, M.spikes(m2), _hits(fl, m2, M.SK_THORN).size()])
	M._cast = {}

	# P2-6：黑刺被敌人多段招打碎——第 2 段不长回黑刺、不顶掉软化；不留 cracked_now 标记
	M.set_spikes(lg, m2, 5)
	var atk: Dictionary = e2.attack_skill()
	M.hp_damage(lg, e2, m2, float(m2.mhp) * 0.31)
	M.after_apply(lg, e2, atk, m2, {"hp": 1.0})
	M.after_apply(lg, e2, atk, m2, {"hp": 1.0})
	check("r1_p2_6_crack_multi_hit_keeps_soft", M.spikes(m2) == 4 and M.is_soft(m2) and not M.temp(m2).has("cracked_now"),
			[M.spikes(m2), m2.state_ids, M.temp(m2)])
	# 下一回合受击照常长刺（长回黑刺、软化结束）
	lg.turn = int(lg.turn) + 1
	M.after_apply(lg, e2, atk, m2, {"hp": 1.0})
	check("r1_p2_6_next_turn_regrow", M.spikes(m2) == 5 and not M.is_soft(m2), [M.spikes(m2), m2.state_ids])

	# 文字：噬龙狂热追击
	var e3: XBattler = lg.enemies[lg.enemies.size() - 1]
	e3.hp = 1
	M.temp(m2).frenzy_turn = -1
	var fz := lg.act(m2, _sk(M.MM_FLYING_SPIKE), e3)
	check("r1_text_frenzy", fz.any(func(l): return str(l.get("text", "")) == "%s陷入噬龙狂热，顺势追击！" % m2.display_name()))
	# P3：_bleeding 去掉
	check("r1_p3_no_bleeding_var", not FileAccess.get_file_as_string("res://modes/xiyou/core/tianqi_miemiezi.gd").contains("_bleeding"))
	lg.end_battle()
