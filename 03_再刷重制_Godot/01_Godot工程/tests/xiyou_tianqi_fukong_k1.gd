extends Node
## T647 芙空咩咩子 K1 骨架＋芙空基础（1～34 级）＋5.3 通用引擎挂点专项测试：
## 1) 两人角色号（181／182）、职业（179／180）、基础表、1.3 完整习得等级表、技能栏格数（≤6）与技能卡格式；
## 2) 芙空 1～34 级 3 主动 3 被动、龙气 0～3 资源与状态栏（龙气·一～三、龙气活性）、空间易伤、彗尾喷射、赫耀之翼免死反击；
## 3) 5.3 挂点与小A 复核 P2-6 三处引擎细节：再动 ≤1（含再动中不触发、派生反击不占名额）、下回合最先出手（触发当下 _shift 同步 next_order ＋ 交接置顶按速排 ＋ 只管下一回合）、被控自动咆哮三步闭环（硬控／元素停手／混乱）；
## 4) 暂填数值区间与待 T643 统一标记；
## 5) 西游档零改动（XTianqi.active 守卫、角色隐藏）与 ENABLED 开关回退。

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
		e.add_param(0, 9999999.0)
		e.param_refresh()
		e.hp = e.mhp


func _set_enemy_param(e: XEnemy, idx: int, target: float) -> void:
	e.added_params.erase(idx)
	e.param_mark_dirty()
	e.param_refresh()
	var base_v := e.param(idx)
	e.add_param(idx, 100.0)
	e.param_refresh()
	var slope := maxf(0.01, (e.param(idx) - base_v) / 100.0)
	e.added_params.erase(idx)
	e.param_mark_dirty()
	e.param_refresh()
	e.add_param(idx, (target - base_v) / slope)
	e.param_refresh()


func _set_actor_param(a: XActor, idx: int, target: float) -> void:
	var s := XState.current
	var key := str(a.actor_id)
	if s.mv_param_plus.has(key):
		s.mv_param_plus[key][idx] = 0.0
	a.param_mark_dirty()
	a.param_refresh()
	var rate := maxf(0.01, a.param_rate(idx))
	var cur := a.param(idx)
	XParamPlus.add(s, a.actor_id, idx, (target - cur) / rate)
	a.param_mark_dirty()
	a.param_refresh()


func _find_state_by_restriction(min_r: int, max_r: int) -> int:
	var states: Array = XDB.table("States")
	for i in range(2, states.size()):
		var st = states[i]
		if st is Dictionary and str(st.get("name", "")) != "":
			var r := int(st.get("restriction", 0))
			if r >= min_r and r <= max_r and int(st.get("autoRemovalTiming", 0)) in [1, 2]:
				return i
	return 0


func _run() -> void:
	XTianqiFukong.test_free_route = true  # T920 选路锁死后，测试反复切路线的口子
	XMessageBox.auto = true
	XTianqiFukongRelic.ENABLED = false  # T918：本场量技能本身，不戴专属法宝（法宝联动在 xiyou_tianqi_fukong_relic）
	XTianqiFukong.ENABLED = true
	XTianqiFukong.clear_cache()
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}

	_test_skeleton_and_learns()
	_test_fukong_base_qi_and_skills()
	_test_comet_jet_and_space_vuln()
	_test_radiant_wings_and_derived_budget()
	_test_extra_action_cap()
	_test_next_turn_first()
	_test_auto_roar_three_step()
	_test_provisional_and_xiyou_guard()

	XTianqiPlaceholders.unlock_override = {}
	XTianqiFukongRelic.ENABLED = true
	XTianqiFukong.ENABLED = true
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 1. 骨架、基础表、1.3 习得等级表、技能栏格数 ----

func _test_skeleton_and_learns() -> void:
	var s := _new_tianqi_state()
	var fk_rec := XDB.rec("Actors", 181)
	var mm_rec := XDB.rec("Actors", 182)
	check("actor_ids_names", int(fk_rec.get("id", 0)) == 181 and str(fk_rec.get("name", "")) == "芙空"
			and int(mm_rec.get("id", 0)) == 182 and str(mm_rec.get("name", "")) == "咩咩子", [fk_rec.get("name"), mm_rec.get("name")])
	check("class_ids", int(fk_rec.get("classId", 0)) == 179 and int(mm_rec.get("classId", 0)) == 180, [fk_rec.get("classId"), mm_rec.get("classId")])
	check("tiers_super", XTianqiSkills.tier_of(181, true) == XTier.SUPER and XTianqiSkills.tier_of(182, true) == XTier.SUPER)

	# 基础表（base_line.json placeholders 接通 XTianqiBase）
	var fk := s.actor(181)
	var mm := s.actor(182)
	fk.change_level(34)
	mm.change_level(34)
	var line34 := XTianqiBase.line(34.0, "atk")
	check("base_line_fukong", is_equal_approx(fk.param_base_direct(2), floorf(line34))
			and is_equal_approx(fk.param_base_direct(6), floorf(line34 * 1.2))
			and is_equal_approx(fk.param_base_direct(3), floorf(line34 * 0.9)),
			[fk.param_base_direct(2), fk.param_base_direct(6), fk.param_base_direct(3), line34])
	check("base_line_miemiezi", is_equal_approx(mm.param_base_direct(2), floorf(line34))
			and is_equal_approx(mm.param_base_direct(6), floorf(line34 * 1.0))
			and is_equal_approx(mm.param_base_direct(3), floorf(line34 * 0.9)),
			[mm.param_base_direct(2), mm.param_base_direct(6), mm.param_base_direct(3), line34])

	# 芙空基础 1～34 级逐级习得表与技能栏 3 格
	var fk1 := XActor.new().setup(181)
	check("fk_lv1", XTianqiFukong.active_skill_ids(fk1) == [XTianqiFukong.FK_WING_SWEEP]
			and XTianqiFukong.passive_skill_ids(fk1) == [XTianqiFukong.FK_DRAGON_ACTIVITY]
			and fk1.attack_skill_id() == XTianqiFukong.FK_WING_SWEEP, [fk1.skill_ids, fk1.attack_skill_id()])
	fk1.change_level(8)
	check("fk_lv8", fk1.skill_ids.has(XTianqiFukong.FK_COMET_JET) and not fk1.skill_ids.has(XTianqiFukong.FK_REVERSE_THRUST))
	fk1.change_level(10)
	check("fk_lv10", fk1.skill_ids.has(XTianqiFukong.FK_REVERSE_THRUST) and not fk1.skill_ids.has(XTianqiFukong.FK_RADIANT_WINGS))
	fk1.change_level(18)
	check("fk_lv18", fk1.skill_ids.has(XTianqiFukong.FK_RADIANT_WINGS) and not fk1.skill_ids.has(XTianqiFukong.FK_SUPERSONIC_INHALE))
	fk1.change_level(22)
	check("fk_lv22", fk1.skill_ids.has(XTianqiFukong.FK_SUPERSONIC_INHALE))
	fk1.change_level(34)
	check("fk_lv34_counts", XTianqiFukong.active_skill_ids(fk1).size() == 3
			and XTianqiFukong.passive_skill_ids(fk1).size() == 3
			and XTianqiFukong.skill_bar_count(fk1) == 3
			and XTianqiFukong.skill_bar_cap(fk1) == 3)

	# 芙空红光路（35 觉醒：5 主动 6 被动，5 格）与异化路（6 主动 7 被动，6 格）
	fk1.change_level(55)
	XTianqiFukong.set_fukong_route(fk1, "red")
	check("fk_red_lv55", XTianqiFukong.active_skill_ids(fk1).size() == 5
			and XTianqiFukong.passive_skill_ids(fk1).size() == 6
			and XTianqiFukong.skill_bar_count(fk1) == 5
			and fk1.attack_skill_id() == XTianqiFukong.FK_RED_GLIDE)
	fk1.change_level(65)
	XTianqiFukong.set_fukong_route(fk1, "alien")
	check("fk_alien_lv65", XTianqiFukong.active_skill_ids(fk1).size() == 6
			and XTianqiFukong.passive_skill_ids(fk1).size() == 7
			and XTianqiFukong.skill_bar_count(fk1) == 6
			and fk1.attack_skill_id() == XTianqiFukong.FK_ALIEN_THRUSTS)

	# 咩咩子 1～49（4 主动 5 被动，4 格）与 50 级棘王（50 级 5 格，55 级 6 格，60 级 6 被动）
	var mm1 := XActor.new().setup(182)
	check("mm_lv1", XTianqiFukong.active_skill_ids(mm1) == [XTianqiFukong.MM_FLYING_SPIKE]
			and XTianqiFukong.passive_skill_ids(mm1) == [XTianqiFukong.MM_REGEN_SPIKE]
			and mm1.attack_skill_id() == XTianqiFukong.MM_FLYING_SPIKE)
	mm1.change_level(49)
	check("mm_lv49", XTianqiFukong.active_skill_ids(mm1).size() == 4
			and XTianqiFukong.passive_skill_ids(mm1).size() == 5
			and XTianqiFukong.skill_bar_count(mm1) == 4)
	mm1.change_level(50)
	XTianqiFukong.set_miemiezi_king(mm1, true)
	check("mm_king_lv50", XTianqiFukong.active_skill_ids(mm1).size() == 5
			and XTianqiFukong.passive_skill_ids(mm1).size() == 5
			and XTianqiFukong.skill_bar_count(mm1) == 5
			and mm1.skill_ids.has(XTianqiFukong.MM_DRAGON_PRESSURE)
			and mm1.attack_skill_id() == XTianqiFukong.MM_KING_SPIKE)
	mm1.change_level(55)
	check("mm_king_lv55", XTianqiFukong.active_skill_ids(mm1).size() == 6
			and XTianqiFukong.skill_bar_count(mm1) == 6
			and mm1.skill_ids.has(XTianqiFukong.MM_KING_NEEDLES))
	mm1.change_level(60)
	check("mm_king_lv60", XTianqiFukong.active_skill_ids(mm1).size() == 6
			and XTianqiFukong.passive_skill_ids(mm1).size() == 6
			and XTianqiFukong.skill_bar_count(mm1) <= XTianqiFukong.MAX_SKILL_BAR_SLOTS)

	# 技能卡行数与字数：面板按「；」拆成一行一条（T893），所以查每条 ≤35 字，不查整行，原文最多 4 行
	var bad_cards := []
	var re_pos := RegEx.create_from_string("<pos=APs text=(.*?) size=")
	for sid in range(XTianqiFukong.FK_WING_SWEEP, XTianqiFukong.MM_KING_APEX + 1):
		var sk := XDB.rec("Skills", sid)
		if sk.is_empty():
			bad_cards.append([sid, "missing"])
			continue
		if str(sk.get("description", "")) != "":  # 旧式说明和名目面板是两份同样的字（T935 收尾 2）
			bad_cards.append([sid, "description"])
		var lines: Array = XTianqiFukong._all_specs()[sid][9]
		if lines.size() > 4:
			bad_cards.append([sid, "lines", lines.size()])
		var shown: Array = re_pos.search_all(str(sk.get("note", ""))).map(func(m): return m.get_string(1))  # 查换过数之后的卡面行（破棘灭尽旋由 patch_skill 换倍率）
		if shown.is_empty():
			bad_cards.append([sid, "no_card_lines"])
		for ln in shown:
			for seg in ln.split("；"):
				if seg.length() > 35:
					bad_cards.append([sid, "len", seg.length(), seg])
	check("skill_cards_format_p3_4", bad_cards.is_empty(), bad_cards)


# ---- 2. 芙空 1～34 级主动／被动与龙气 0～3 资源、状态栏 ----

func _test_fukong_base_qi_and_skills() -> void:
	var s := _new_tianqi_state()
	var fk := s.actor(181)
	fk.change_level(34)
	var logic := _make_logic(s, [181], 2)
	_make_tanky(logic)
	var e = logic.enemies[0]
	var base_agi := float(fk.agi)
	var base_def := float(fk.def)
	var base_mdf := float(fk.mdf)
	var base_fire_rate := fk.element_rate(XTianqiFukong.ELEM_FIRE)
	var base_space_rate := fk.element_rate(XTianqiFukong.ELEM_SPACE)

	check("qi_start_0", XTianqiFukong.qi(fk) == 0 and not fk.state_ids.has(XTianqiFukong.ST_QI_1) and not fk.state_ids.has(XTianqiFukong.ST_QI_ACTIVE))
	check("thrust_blocked_at_0_qi", not logic.can_use(fk, XDB.rec("Skills", XTianqiFukong.FK_REVERSE_THRUST)))

	# 翼刃横扫 1→2→3→3（封顶 3 层）
	var sweep := XDB.rec("Skills", XTianqiFukong.FK_WING_SWEEP)
	logic.act(fk, sweep, e)
	check("qi_1_state", XTianqiFukong.qi(fk) == 1 and fk.state_ids.has(XTianqiFukong.ST_QI_1) and not fk.state_ids.has(XTianqiFukong.ST_QI_ACTIVE))
	logic.act(fk, sweep, e)
	check("qi_2_state", XTianqiFukong.qi(fk) == 2 and fk.state_ids.has(XTianqiFukong.ST_QI_2) and not fk.state_ids.has(XTianqiFukong.ST_QI_1) and not fk.state_ids.has(XTianqiFukong.ST_QI_ACTIVE))
	logic.act(fk, sweep, e)
	check("qi_3_active", XTianqiFukong.qi(fk) == 3 and fk.state_ids.has(XTianqiFukong.ST_QI_3) and fk.state_ids.has(XTianqiFukong.ST_QI_ACTIVE))
	logic.act(fk, sweep, e)
	check("qi_cap_3", XTianqiFukong.qi(fk) == 3 and fk.state_ids.has(XTianqiFukong.ST_QI_3), [XTianqiFukong.qi(fk), fk.state_ids])

	# 龙气活性属性（Kyo 12-02 定）：只降物防 -20%（魔防不变）、属性抗性 +30%（加算 -0.3）、速度含 +20% 与彗尾喷射叠满 +15%
	var expect_def := floorf(base_def * 0.8)
	var expect_agi := floorf(base_agi * 1.2 * 1.15)
	check("qi_active_stats", absf(float(fk.def) - expect_def) <= 2.0
			and absf(float(fk.mdf) - base_mdf) <= 1.0
			and absf(float(fk.agi) - expect_agi) <= 4.0
			and is_equal_approx(fk.element_rate(XTianqiFukong.ELEM_FIRE), maxf(0.0, base_fire_rate - 0.3))
			and is_equal_approx(fk.element_rate(XTianqiFukong.ELEM_SPACE), maxf(0.0, base_space_rate - 0.3)),
			[fk.def, expect_def, fk.mdf, base_mdf, fk.agi, expect_agi, fk.element_rate(XTianqiFukong.ELEM_FIRE), base_fire_rate, fk.element_rate(XTianqiFukong.ELEM_SPACE), base_space_rate])

	# 逆喷射突袭：消耗 1 层龙气（3→2），退出龙气活性，给目标挂 2 回合空间易伤
	var thrust := XDB.rec("Skills", XTianqiFukong.FK_REVERSE_THRUST)
	check("thrust_usable_at_3_qi", logic.can_use(fk, thrust))
	logic.act(fk, thrust, e)
	check("thrust_consumes_and_ends_active", XTianqiFukong.qi(fk) == 2
			and fk.state_ids.has(XTianqiFukong.ST_QI_2)
			and not fk.state_ids.has(XTianqiFukong.ST_QI_ACTIVE)
			and e.state_ids.has(XTianqiFukong.ST_SPACE_VULN)
			and int(e.state_turns.get(XTianqiFukong.ST_SPACE_VULN, 0)) == 2,
			[XTianqiFukong.qi(fk), fk.state_ids, e.state_turns.get(XTianqiFukong.ST_SPACE_VULN, 0)])
	check("def_restored_after_exit", absf(float(fk.def) - base_def) <= 2.0 and absf(float(fk.mdf) - base_mdf) <= 2.0 and is_equal_approx(fk.element_rate(XTianqiFukong.ELEM_FIRE), base_fire_rate))
	check("radiant_ledger_registered", not XTianqiLedger.module_derived_row("module.fukong.radiant_counter").is_empty())

	# 超音速吸气：从 0 层一口补满到 3 层、进入活性、进 3 回合冷却、预约再动
	XTianqiFukong.set_qi(logic, fk, 0)
	logic.turn = 2
	logic._acted = {}
	logic.current_order = []
	var inhale := XDB.rec("Skills", XTianqiFukong.FK_SUPERSONIC_INHALE)
	logic.act(fk, inhale, fk)
	check("inhale_fills_cd_and_extra", XTianqiFukong.qi(fk) == 3
			and fk.state_ids.has(XTianqiFukong.ST_QI_ACTIVE)
			and fk.cooldown_left(XTianqiFukong.FK_SUPERSONIC_INHALE) == 3
			and logic.current_order.size() == 1 and is_same(logic.current_order[0], fk),
			[XTianqiFukong.qi(fk), fk.cooldown_left(XTianqiFukong.FK_SUPERSONIC_INHALE), logic.current_order.size()])
	logic.end_battle()


# ---- 3. 彗尾喷射速度差增伤（每高 10% +5%，封顶 +30%）与 5.3 #9 空间承伤 +15% ----

func _test_comet_jet_and_space_vuln() -> void:
	var s := _new_tianqi_state()
	var fk := s.actor(181)
	fk.change_level(34)
	var logic := _make_logic(s, [181], 2)
	_make_tanky(logic)
	var e: XEnemy = logic.enemies[0]
	var sweep := XDB.rec("Skills", XTianqiFukong.FK_WING_SWEEP)

	# 速度相同：0 档
	var agi_fk := float(fk.agi)
	_set_enemy_param(e, 6, agi_fk)
	var ops_eq := XTianqiFukong.damage_ops(sweep, fk, e)
	check("comet_equal_spd_0", ops_eq.is_empty(), [fk.agi, e.agi, ops_eq])

	# 速度高 20%：+10%（×1.10）
	_set_enemy_param(e, 6, agi_fk / 1.20)
	var ops_20 := XTianqiFukong.damage_ops(sweep, fk, e)
	check("comet_20pct_10bonus", ops_20.size() == 1 and is_equal_approx(float(ops_20[0].value), 1.10), [fk.agi, e.agi, ops_20])

	# 速度高 200%：封顶 6 档 +30%（×1.30）
	_set_enemy_param(e, 6, agi_fk / 3.0)
	var ops_cap := XTianqiFukong.damage_ops(sweep, fk, e)
	check("comet_cap_30bonus", ops_cap.size() == 1 and is_equal_approx(float(ops_cap[0].value), 1.30), [fk.agi, e.agi, ops_cap])

	# 5.3 #9 空间易伤走承伤侧（×1.15），且对非空间属性技能不加成
	_set_enemy_param(e, 6, agi_fk)
	var dmg_no_vuln := XDamage.calculate(sweep, fk, e, {"critical": false, "tianqi_logic": logic})
	logic._state_add(e, XTianqiFukong.ST_SPACE_VULN)
	var dmg_with_vuln := XDamage.calculate(sweep, fk, e, {"critical": false, "tianqi_logic": logic})
	var ratio := float(dmg_with_vuln.value) / maxf(1.0, float(dmg_no_vuln.value))
	check("space_vuln_incoming_15pct", absf(ratio - 1.15) < 0.02, [dmg_no_vuln.value, dmg_with_vuln.value, ratio])
	var fire_skill := XDB.rec("Skills", XTianqiFukong.FK_RED_DRAGON_FLASH)
	var fire_ops := XTianqiFukong.damage_ops(fire_skill, fk, e)
	check("space_vuln_ignores_fire", not fire_ops.any(func(o): return str(o.get("field", "")) == "incomingMultiplier"), fire_ops)

	# 彗尾喷射行动叠加最多 3 次
	check("comet_action_cap_3", XTianqiFukong.comet_stacks(fk) == 0)
	for _i in range(5):
		logic.act(fk, sweep, e)
	check("comet_action_capped_at_3", XTianqiFukong.comet_stacks(fk) == 3 and is_equal_approx(XTianqiFukong.param_rate(fk, 6), 1.15),
			[XTianqiFukong.comet_stacks(fk), XTianqiFukong.param_rate(fk, 6)])

	logic.end_battle()


# ---- 4. 赫耀之翼（每场 1 次有龙气留 1 血＋反击；反击走派生不占再动预算） ----

func _test_radiant_wings_and_derived_budget() -> void:
	var s := _new_tianqi_state()
	var fk := s.actor(181)
	fk.change_level(34)
	var logic := _make_logic(s, [181], 2)
	_make_tanky(logic)
	var e: XEnemy = logic.enemies[0]
	_set_enemy_param(e, 2, 500000.0)  # 确保一击致命

	# 有 2 层龙气挨致命击：留 1 血、清龙气、反击扣敌血
	XTianqiFukong.set_qi(logic, fk, 2)
	var enemy_hp_before := float(e.hp)
	var atk_skill := XDB.rec("Skills", 1)
	logic.turn = 1
	logic._acted = {}
	logic.current_order = []
	var logs := logic.act(e, atk_skill, fk)
	check("radiant_survive_1hp", fk.is_alive() and is_equal_approx(float(fk.hp), 1.0) and XTianqiFukong.qi(fk) == 0, [fk.hp, XTianqiFukong.qi(fk)])
	check("radiant_counter_dealt_dmg", float(e.hp) < enemy_hp_before and logs.any(func(l): return str(l.get("text", "")).contains("赫耀之翼")), [enemy_hp_before, e.hp])

	# 5.3 #10：赫耀之翼派生反击不占再动预算——同回合芙空放超音速吸气仍能再动 1 次
	var inhale := XDB.rec("Skills", XTianqiFukong.FK_SUPERSONIC_INHALE)
	logic.act(fk, inhale, fk)
	check("derived_counter_does_not_spend_extra", logic.current_order.size() == 1 and is_same(logic.current_order[0], fk), logic.current_order.size())

	# 每场仅 1 次：同场再次攒满龙气受致命伤直接倒下
	fk.hp = 100.0
	XTianqiFukong.set_qi(logic, fk, 3)
	logic.act(e, atk_skill, fk)
	check("radiant_once_per_battle", fk.is_dead(), [fk.hp, fk.is_dead()])

	# 同场阵亡复活后：龙气与彗尾层数已清零，但赫耀之翼每场 1 次记录不重置
	check("on_death_clears_qi_and_comet", XTianqiFukong.qi(fk) == 0 and XTianqiFukong.comet_stacks(fk) == 0,
			[XTianqiFukong.qi(fk), XTianqiFukong.comet_stacks(fk)])
	logic._state_remove(fk, 1)
	fk.hp = 100.0
	XTianqiFukong.set_qi(logic, fk, 3)
	logic.act(e, atk_skill, fk)
	check("radiant_not_reset_after_revive", fk.is_dead(), [fk.hp, fk.is_dead()])

	# 无龙气受致命伤直接倒下（新开一场）
	var logic2 := _make_logic(s, [181], 2)
	_make_tanky(logic2)
	var fk2 = logic2.actors[0]
	var e2: XEnemy = logic2.enemies[0]
	_set_enemy_param(e2, 2, 500000.0)
	fk2.hp = 100.0
	XTianqiFukong.set_qi(logic2, fk2, 0)
	logic2.act(e2, atk_skill, fk2)
	check("radiant_needs_qi", fk2.is_dead(), [fk2.hp, fk2.is_dead()])

	logic.end_battle()
	logic2.end_battle()


# ---- 5. 5.3 #1 再动每人每回合 ≤1（再动中不再触发再动） ----

func _test_extra_action_cap() -> void:
	var s := _new_tianqi_state()
	var fk := s.actor(181)
	fk.change_level(34)
	var logic := _make_logic(s, [181], 2)
	_make_tanky(logic)
	var inhale := XDB.rec("Skills", XTianqiFukong.FK_SUPERSONIC_INHALE)

	logic.turn = 1
	logic._acted = {}
	logic.current_order = []
	# 第 1 次行动放吸气 → 允许再动 1 次
	logic.act(fk, inhale, fk)
	var first_ok: bool = logic.current_order.size() == 1 and is_same(logic.current_order[0], fk)
	# 模拟在再动出来的第 2 次行动里强清冷却再放吸气 → 必须被拦截，不得再动
	logic.current_order.pop_front()
	fk.cooldowns.erase(XTianqiFukong.FK_SUPERSONIC_INHALE)
	logic.act(fk, inhale, fk)
	var second_blocked: bool = logic.current_order.is_empty() and int(logic._acted.get(fk, 0)) == 2
	check("extra_action_cap_1", first_ok and second_blocked, [first_ok, logic.current_order.size(), logic._acted.get(fk, 0)])

	logic.end_battle()


# ---- 6. 5.3 #2 ＋ 小A P2-6 细节 1：下回合最先出手（触发当下 _shift 同步 next_order ＋ 交接按速排置顶 ＋ 只管下一回合） ----

func _test_next_turn_first() -> void:
	var s := _new_tianqi_state()
	var fk := s.actor(181)
	var mm := s.actor(182)
	var third_id := int(XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))[0])
	var fast := s.actor(third_id)
	fk.change_level(34)
	mm.change_level(34)
	fast.change_level(34)
	var logic := _make_logic(s, [181, 182, third_id], 2)
	_make_tanky(logic)
	# 设定清晰速度差：fast (5000) >> mm (1500) > fk (500) > enemy (10)
	_set_actor_param(fast, 6, 5000.0)
	_set_actor_param(mm, 6, 1500.0)
	_set_actor_param(fk, 6, 500.0)
	for e in logic.enemies:
		_set_enemy_param(e, 6, 10.0)
	logic.start_turn()  # 第 1 回合开始，排好第 1、2 回合顺序
	logic.next_order = [fast, mm, fk] + logic.enemies.duplicate()

	# 触发当下先标最慢的 fk，再标较快的 mm
	XTianqiFukong.mark_next_turn_first(logic, fk)
	var preview_after_fk: bool = is_same(logic.next_order[0], fk)
	XTianqiFukong.mark_next_turn_first(logic, mm)
	# P2-6 细节 1：next_order 实时预告已变为 [mm, fk, fast, ...]（多人之间按速度降序）
	var preview_after_both: bool = is_same(logic.next_order[0], mm) and is_same(logic.next_order[1], fk) and is_same(logic.next_order[2], fast)
	check("next_first_preview_sync", preview_after_fk and preview_after_both,
			[preview_after_fk, [fast.agi, mm.agi, fk.agi], logic.next_order.slice(0, 3).map(func(b): return b.display_name())])

	# 下回合（第 2 回合）交接：current_order 最前仍为 [mm, fk, ...]
	logic.start_turn()
	var turn2_ok: bool = is_same(logic.current_order[0], mm) and is_same(logic.current_order[1], fk)
	check("next_first_handoff_turn2", turn2_ok, logic.current_order.slice(0, 3).map(func(b): return b.display_name()))

	# 再下一回合（第 3 回合）：只管下一回合，恢复按速度排（fast 回到最前）
	logic.start_turn()
	var turn3_normal: bool = is_same(logic.current_order[0], fast)
	check("next_first_only_one_turn", turn3_normal, logic.current_order.slice(0, 3).map(func(b): return b.display_name()))

	logic.end_battle()


# ---- 7. 5.3 #3 ＋ 小A P2-6 细节 2：被控自动咆哮三步闭环（硬控／元素停手／混乱） ----

func _test_auto_roar_three_step() -> void:
	var stun_id := _find_state_by_restriction(4, 4)
	var conf_id := _find_state_by_restriction(1, 3)
	check("found_control_states", stun_id > 0 and conf_id > 0, [stun_id, conf_id])

	# 1) 传统硬控（restriction >= 4）三步闭环：_clear_unable 保位 → run_turn 截获放噬龙咆哮 → 解控进 5 回合冷却＋再动执行玩家指令
	var s := _new_tianqi_state()
	var mm := s.actor(182)
	mm.change_level(30)  # 已学 25 级噬龙咆哮 11533
	mm.recover_all()  # T662 咆哮落 15% MP 消耗，升级后补满蓝
	var logic := _make_logic(s, [182], 2)
	_make_tanky(logic)
	var e = logic.enemies[0]
	_set_enemy_param(e, 6, 1.0)
	logic._state_add(mm, stun_id)
	check("mm_stunned_cant_move", not logic.can_move(mm) and XTianqiFukong.keep_controlled_order(logic, mm))

	var spike := XDB.rec("Skills", XTianqiFukong.MM_FLYING_SPIKE)
	var logs := logic.run_turn({mm: [spike, e]})
	var roar_fired: bool = logs.any(func(l): return str(l.get("text", "")).contains("发出咆哮，净化了身上的减益"))
	var spike_fired: bool = logs.any(func(l): return str(l.get("type", "")) == "hit" and is_same(l.get("user"), mm) and int(l.get("skill", {}).get("id", 0)) == XTianqiFukong.MM_FLYING_SPIKE)
	check("auto_roar_hard_control", roar_fired and spike_fired
			and not mm.state_ids.has(stun_id) and logic.can_move(mm)
			and mm.cooldown_left(XTianqiFukong.MM_DRAGON_ROAR) >= 4,
			[roar_fired, spike_fired, mm.state_ids, mm.cooldown_left(XTianqiFukong.MM_DRAGON_ROAR)])

	# 冷却期间再被硬控：不保留行动位、不自动放咆哮
	logic._state_add(mm, stun_id)
	check("auto_roar_blocked_on_cd", not XTianqiFukong.keep_controlled_order(logic, mm) and XTianqiFukong.auto_roar_command(logic, mm).is_empty())
	logic.end_battle()

	# 2) 天启元素停手（ST_FREEZE 10942）
	var logic2 := _make_logic(s, [182], 2)
	_make_tanky(logic2)
	var mm2 = logic2.actors[0]
	var e2 = logic2.enemies[0]
	mm2.cooldowns.clear()
	XTianqiElementEffects.start(logic2)
	logic2._state_add(mm2, XTianqiElementEffects.ST_FREEZE)
	check("mm_elem_freeze_pending", XTianqiElementEffects.pending_skip(logic2, mm2) and not XTianqiFukong.auto_roar_command(logic2, mm2).is_empty())
	var logs2 := logic2.run_turn({mm2: [spike, e2]})
	var spike2: bool = logs2.any(func(l): return str(l.get("type", "")) == "hit" and is_same(l.get("user"), mm2) and int(l.get("skill", {}).get("id", 0)) == XTianqiFukong.MM_FLYING_SPIKE)
	check("auto_roar_elem_freeze", spike2 and not mm2.state_ids.has(XTianqiElementEffects.ST_FREEZE), [spike2, mm2.state_ids])
	logic2.end_battle()

	# 3) 混乱（restriction 1..3）
	var logic3 := _make_logic(s, [182], 2)
	_make_tanky(logic3)
	var mm3 = logic3.actors[0]
	var e3 = logic3.enemies[0]
	mm3.cooldowns.clear()
	logic3._state_add(mm3, conf_id)
	check("mm_confused_caught", XConfusion.confused(mm3) and not XTianqiFukong.auto_roar_command(logic3, mm3).is_empty())
	var logs3 := logic3.run_turn({mm3: [spike, e3]})
	var spike3: bool = logs3.any(func(l): return str(l.get("type", "")) == "hit" and is_same(l.get("user"), mm3) and int(l.get("skill", {}).get("id", 0)) == XTianqiFukong.MM_FLYING_SPIKE)
	check("auto_roar_confusion", spike3 and not mm3.state_ids.has(conf_id), [spike3, mm3.state_ids])
	logic3.end_battle()


# ---- 8. 暂填数值标记 ＋ 西游档零改动与开关回退 ----

func _test_provisional_and_xiyou_guard() -> void:
	var p := XTianqiFukong.NUMBERS_T662
	check("numbers_t662_settled", str(p.get("status", "")) == "T662已定值"
			and is_equal_approx(XTianqiFukong.COEF_WING_SWEEP, 2.0)
			and is_equal_approx(XTianqiFukong.COEF_REVERSE_THRUST, 3.0)
			and is_equal_approx(XTianqiFukong.COEF_RADIANT_COUNTER, 1.0)
			and int(XTianqiFukong.MP_COST_PCT.get(XTianqiFukong.FK_WING_SWEEP, -1)) == 0
			and int(XTianqiFukong.MP_COST_PCT.get(XTianqiFukong.FK_REVERSE_THRUST, 0)) == 5
			and int(XTianqiFukong.MP_COST_PCT.get(XTianqiFukong.FK_SUPERSONIC_INHALE, 0)) == 10)

	# 西游档：即便测试打开 unlock_override，角色仍对西游档完全隐藏，记录与表外号段均不可见
	var xiyou := XState.new_game_blank()
	XState.current = xiyou
	check("xiyou_not_tianqi", not XTianqi.active(xiyou))
	check("xiyou_hidden_even_override", XTianqiPlaceholders.hidden(181, xiyou) and XTianqiPlaceholders.hidden(182, xiyou)
			and XImportedBalance.is_disabled_actor(181) and XImportedBalance.is_disabled_actor(182))
	var fk_xy := XDB.rec("Actors", 181)
	check("xiyou_actor_untouched", int(fk_xy.get("classId", 0)) == 11 and str(fk_xy.get("note", "x")) == ""
			and XDB.rec("Classes", 179).is_empty() and XDB.rec("Skills", XTianqiFukong.FK_WING_SWEEP).is_empty()
			and XDB.rec("States", XTianqiFukong.ST_QI_1).is_empty(),
			[fk_xy.get("classId"), fk_xy.get("note")])

	# 开关 ENABLED = false 回退
	var tq := _new_tianqi_state()
	XTianqiFukong.ENABLED = false
	check("switch_off_reverts", int(XDB.rec("Actors", 181).get("classId", 0)) == 11
			and XDB.rec("Classes", 179).is_empty()
			and XDB.rec("Skills", XTianqiFukong.FK_WING_SWEEP).is_empty()
			and XDB.rec("States", XTianqiFukong.ST_QI_1).is_empty())
	XTianqiFukong.ENABLED = true
	check("switch_on_restores", int(XDB.rec("Actors", 181).get("classId", 0)) == 179
			and not XDB.rec("Skills", XTianqiFukong.FK_WING_SWEEP).is_empty())
	XState.current = tq
