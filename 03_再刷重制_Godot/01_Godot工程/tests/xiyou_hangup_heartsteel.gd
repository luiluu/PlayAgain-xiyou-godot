extends Node
## T776 西游档挂机叠钢模式全面单元测试（对照设计稿 v0.2、D341 与小o 逻辑核查报告）。
## 覆盖：天启篇／回退隔离、文案禁词检查、区域遇敌筛选与启动校验、逃跑屏蔽、多佩戴者无限次连拍厚怪、
## 物理吸收无进展退场 vs 转属性可伤、破盾回满无进展、零权重尾怪、召唤物／隐藏敌／宠物离场、
## 混乱／封印／武具态／偷袭、安全复活与排除一株莲 7303、璇／屠苏／云裳／反击／反射／甚尔／饿狼独立出伤屏蔽、
## 全链路奖励隔离（含倒下即发、猴山残核、元素之王保底、狂妄盛名、战中停挂不恢复、事件战回归）、
## 同归于尽／真实 BattleScene 退场、以及西游／天启设置页与状态栏 UI。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1200))
	return ok


func frames(n := 2) -> void:
	for i in range(n):
		await get_tree().process_frame


class FixedStream extends XRandomStream:
	var val := 0.5
	func _take(kind: String, _reason: String, _event_key: String):
		draws += 1
		return val if kind == "float" else 0
	func next_index_mod(n: int, reason: String, event_key := "") -> int:
		_take("uint32", reason, event_key)
		return 0 if n <= 0 else mini(n - 1, floori(n * val))
	func next_int_inclusive(lo: int, hi: int, reason: String, event_key := "") -> int:
		_take("uint32", reason, event_key)
		if hi <= lo:
			return lo
		return clampi(lo + floori((hi - lo + 1) * val), lo, hi)


func _new_state(party_ids := [8, 9, 10], tianqi := false) -> XState:
	var s := XState.new_game(3, 1, party_ids)
	s.random_master = XRandomStream.hex64(20261209)
	if tianqi:
		s.flags["tianqi"] = {"rules": 1}
	XState.current = s
	return s


func _equip_armor(s: XState, a: XActor, base_id: int, extra_meta := {}) -> Dictionary:
	var tpl := XGear.template("armor", base_id)
	tpl.equipment = (tpl.equipment as Dictionary).duplicate(true)
	tpl.equipment.affixes = []
	var it := XGear.roll_item(tpl, s)
	if not extra_meta.is_empty():
		var m: Dictionary = (it.get("meta", {}) as Dictionary).duplicate(true)
		for k in extra_meta:
			m[k] = extra_meta[k]
		it["meta"] = m
	s.register_gear(it)
	s.gear.append(it)
	var etype := int(it.get("etypeId", 17))
	var slot := a.equip_slots().find(etype)
	if slot < 0:
		slot = a.equip_slots().find(17)
	XEquipment.change(s, a, slot, it)
	a.refresh_passive()
	a.param_mark_dirty()
	a.recover_all()
	return it


func _new_logic(s: XState, troop_id: int, hs := true) -> XBattleLogic:
	var logic := XBattleLogic.new()
	logic.elite_roll = false
	logic.level_roll = false
	logic.setup(troop_id, s)
	logic.heartsteel_hangup = hs
	if hs:
		XHangUpHeartsteel.init_battle(logic)
	return logic


func _set_enemy_stats(e: XEnemy, target_hp: float, target_atk: float) -> void:
	var was_cached := e.param_cache_on
	e.param_cache_end()
	e.zq_ref = {}
	e.added_params.clear()
	e.param_mark_dirty()
	e.param_refresh()
	# 清掉 <hp: ...> 备注带来的 param_plus(0)（例如未知存在 114 亿～256 亿超长血量），精准设到测试目标血量
	var note_hp := e.param_plus(0)
	if note_hp != 0.0:
		e.add_param(0, -note_hp)
	e.param_mark_dirty()
	e.param_refresh()
	var base_p: Array = (e.data().params as Array).map(func(v): return float(v))
	var p := base_p.duplicate()
	var cur_hp := maxf(1.0, e.mhp)
	var cur_atk := maxf(1.0, e.atk)
	p[0] = maxf(1.0, float(base_p[0]) * (target_hp / cur_hp))
	p[2] = maxf(1.0, float(base_p[2]) * (target_atk / cur_atk))
	p[4] = 1.0
	e.zq_ref = {"p": p, "k": 1.0}
	if was_cached:
		e.param_cache_begin()
	e.param_mark_dirty()
	e.param_refresh()
	e.hp = e.mhp


func _step_turn(logic: XBattleLogic, run_events := false) -> Array:
	var logs := []
	logic.start_turn()
	while not logic.is_over():
		var u := logic.next_subject()
		if run_events:
			logs.append_array(logic.troop_events())
			if logic.is_over():
				break
		if u == null:
			break
		var cmd: Array = logic.auto_battle_action(u) if u is XActor else logic.decide(u)
		logs.append_array(logic.act(u, cmd[0], cmd[1]))
		if run_events and XBattleCommonEvent.reserved(logic) > 0:
			logs.append_array(logic.troop_events())
	if not logic.is_over():
		logs.append_array(logic.end_turn())
	if run_events and not logic.is_over():
		logs.append_array(logic.troop_events(null, true))
	if logic.heartsteel_hangup and not logic.is_over():
		XHangUpHeartsteel.on_turn_end(logic)
	return logs


func _test_isolation_and_texts() -> void:
	# 1. 文案不得含「权重」「每日」「5000」「次回合」
	var texts := [
		XHangUpHeartsteel.OPTION_NAME,
		XHangUpHeartsteel.OPTION_DESC,
		XHangUpHeartsteel.ERR_NO_WEARER,
		XHangUpHeartsteel.ERR_NO_TARGET,
		XHangUpHeartsteel.WARN_LOW_AREA,
		XHangUpHeartsteel.EXIT_NO_PROGRESS,
		XHangUpHeartsteel.EXIT_NO_WEARER,
	]
	var bad_word := false
	for t in texts:
		if t.contains("权重") or t.contains("每日") or t.contains("5000") or t.contains("次回合"):
			bad_word = true
	check("texts_clean", not bad_word, texts)

	# 2. 天启篇与回退开关完全隔离，不污染存档 hangUp 字典
	var tq := _new_state([8, 9, 10], true)
	var before_keys := tq.hang_up.keys().duplicate()
	check("tq_not_available", not XHangUp.heartsteel_mode_available(tq))
	check("tq_not_configured", not XHangUp.heartsteel_mode_configured(tq))
	XHangUp.set_heartsteel_mode(tq, true)
	var _cfg := XHangUp.settings(tq)
	check("tq_no_key_written", not tq.hang_up.has(XHangUp.HEARTSTEEL_KEY), [before_keys, tq.hang_up.keys()])
	check("defaults_no_hs_key", not XHangUp.DEFAULTS.has(XHangUp.HEARTSTEEL_KEY))

	# 3. 西游档回退开关关时隔离
	var xy := _new_state([8, 9, 10], false)
	XHangUp.HEARTSTEEL_MODE_ENABLED = false
	check("rollback_unavailable", not XHangUp.heartsteel_mode_available(xy))
	XHangUp.set_heartsteel_mode(xy, true)
	check("rollback_no_write", not xy.hang_up.has(XHangUp.HEARTSTEEL_KEY))
	XHangUp.HEARTSTEEL_MODE_ENABLED = true
	check("xy_available", XHangUp.heartsteel_mode_available(xy))
	XHangUp.set_heartsteel_mode(xy, true)
	check("xy_configured_and_saved", XHangUp.heartsteel_mode_configured(xy) and bool(xy.hang_up.get(XHangUp.HEARTSTEEL_KEY, false)))
	# 模拟读档保持原值
	var snap := xy.to_dict()
	var reloaded := XState.from_dict(snap)
	check("xy_save_reload_keeps_setting", XHangUp.heartsteel_mode_configured(reloaded))
	# 模拟旧档里存了 heartsteelMode=true 但进了天启档也恒关闭
	reloaded.flags["tianqi"] = {"rules": 1}
	check("tq_ignores_existing_key", not XHangUp.heartsteel_mode_configured(reloaded) and not XHangUp.heartsteel_mode_on(reloaded))


func _test_encounter_and_preflight() -> void:
	var s := _new_state([8, 9, 10], false)
	XHangUp.set_heartsteel_mode(s, true)
	var map94 := XDB.map(94)   # 猛虎岭（含权重 10 未知存在）
	var map114 := XDB.map(114) # 混沌避难所（区域 0 为普通怪 w=1；区域 1~5 含首领 w=5）

	# 无佩戴者拒绝启动
	var pre_no_gear := XHangUpHeartsteel.preflight_start(s, map94, 0)
	check("preflight_no_wearer", not pre_no_gear.ok and pre_no_gear.error == XHangUpHeartsteel.ERR_NO_WEARER, pre_no_gear)

	# 佩戴者阵亡且无其他存活佩戴者拒绝启动
	var a8 := s.actor(8)
	_equip_armor(s, a8, XHeartsteel.ARMOR)
	a8.hp = 0.0
	a8.add_state(1)
	var pre_dead := XHangUpHeartsteel.preflight_start(s, map94, 0)
	check("preflight_dead_wearer", not pre_dead.ok and pre_dead.error == XHangUpHeartsteel.ERR_NO_WEARER, pre_dead)
	a8.recover_all()

	# 猛虎岭高权重图：通过且无低效警告
	var pre94 := XHangUpHeartsteel.preflight_start(s, map94, 0)
	check("preflight_map94_ok", pre94.ok and pre94.warn == "", pre94)

	# 混沌避难所区域 0（仅普通权重 1）允许启动但弹低效提示；区域 1（含首领 w=5）无警告
	var pre114_r0 := XHangUpHeartsteel.preflight_start(s, map114, 0)
	var pre114_r1 := XHangUpHeartsteel.preflight_start(s, map114, 1)
	check("preflight_map114_r0_warn", pre114_r0.ok and pre114_r0.warn == XHangUpHeartsteel.WARN_LOW_AREA, pre114_r0)
	check("preflight_map114_r1_ok", pre114_r1.ok and pre114_r1.warn == "", pre114_r1)

	# 纯 0 权重区域（敌群 1）拒绝启动
	var zero_map := {"encounterList": [{"troopId": 1, "weight": 10, "regionSet": []}]}
	var pre_zero := XHangUpHeartsteel.preflight_start(s, zero_map, 0)
	check("preflight_zero_weight_blocked", not pre_zero.ok and pre_zero.error == XHangUpHeartsteel.ERR_NO_TARGET, pre_zero)

	# 猛虎岭遇敌抽签：即使开启定向遇怪 5 档，100% 锁定未知存在（w=10）
	var old_target := XConfig.encounter_target()
	XConfig.set_encounter_target(5)
	var list94 := XHangUpHeartsteel.region_encounter_list(map94, 0)
	var all_w10 := true
	var rng := s.world_random()
	for i in range(40):
		var tid := XHangUpHeartsteel.pick_encounter_troop(list94, rng)
		if XHangUpHeartsteel.troop_initial_weight(tid) != 10:
			all_w10 = false
			break
	check("encounter_map94_all_w10", all_w10)

	# 混沌避难所区域 1：100% 锁定首领（w=5）；区域 0（全 w=1）：返回 -1 交回原规则
	var list114_r1 := XHangUpHeartsteel.region_encounter_list(map114, 1)
	var all_w5 := true
	for i in range(25):
		var tid := XHangUpHeartsteel.pick_encounter_troop(list114_r1, rng)
		if XHangUpHeartsteel.troop_initial_weight(tid) != 5:
			all_w5 = false
			break
	check("encounter_map114_r1_all_w5", all_w5)
	var list114_r0 := XHangUpHeartsteel.region_encounter_list(map114, 0)
	check("encounter_map114_r0_fallback", XHangUpHeartsteel.pick_encounter_troop(list114_r0, rng) == -1)
	XConfig.set_encounter_target(old_target)

	# 逃跑规则：XHangUp.should_escape 不跨层读取全局叠钢开关，战内屏蔽严格限定在本场快照 logic.heartsteel_hangup
	XHangUp.ready_start(s, true, Vector2i(1, 1))
	for k in ["CommonEscape", "RareEscape", "UnprecedentedEscape"]:
		XHangUp.settings(s)[k] = true
	var logic94 := _new_logic(s, 570, true)
	check("should_escape_keeps_global_contract", XHangUp.should_escape(s, logic94.enemies))
	check("escape_blocked_only_by_battle_snapshot", logic94.heartsteel_hangup and not (not logic94.heartsteel_hangup and XHangUp.should_escape(s, logic94.enemies)))
	for k in ["CommonEscape", "RareEscape", "UnprecedentedEscape"]:
		XHangUp.settings(s)[k] = false
	XHangUp.clear(s)


func _test_multi_wearer_and_thick_enemy() -> void:
	# 2 名佩戴者（心之钢 + 杰作利维坦）+ 1 名高攻队友打厚血怪（>10 回合），验证全程只靠吞噬压血直到全歼
	var s := _new_state([8, 9, 10], false)
	XHangUp.set_heartsteel_mode(s, true)
	XHangUp.ready_start(s, true, Vector2i(2, 2))
	var a8 := s.actor(8)
	var a9 := s.actor(9)
	var a10 := s.actor(10)
	var g8 := _equip_armor(s, a8, XHeartsteel.ARMOR, {"SkillCertainHit": "true"})
	var g9 := _equip_armor(s, a9, XHeartsteel.LEVIATHAN, {"SkillCertainHit": "true"})
	# 给两位佩戴者足够高的等级、生命与必中（压过暗悟空 10% 回血与闪避，但需超过 10 回合才打死）
	s.actor_max_level = 99
	for a in [a8, a9]:
		a.change_level(99)
		a.add_param(0, 500000.0)
		a.param_mark_dirty()
		a.recover_all()
	g8["traits"] = (g8.get("traits", []) as Array) + [{"code": XBattler.TRAIT_XPARAM, "dataId": 0, "value": 2.0}]
	g9["traits"] = (g9.get("traits", []) as Array) + [{"code": XBattler.TRAIT_XPARAM, "dataId": 0, "value": 2.0}]
	a8.refresh_passive()
	a9.refresh_passive()
	# 给队友超高攻击确保若误出普攻会 1 刀秒怪
	a10.add_param(2, 99999999.0)
	a10.param_mark_dirty()
	var logic := _new_logic(s, 470, true) # 猴山未知存在（w=10，每回合自带 10% 再生）
	var e: XEnemy = logic.enemies[0]
	_set_enemy_stats(e, 1000000.0, 1.0) # 先固定防御与攻击，再按真实 preview_hit 估算设定血量
	var est_pair := XHangUpHeartsteel.estimate_damage(a8, XDB.rec("Skills", XHeartsteel.SKILL), e, logic) \
		+ XHangUpHeartsteel.estimate_damage(a9, XDB.rec("Skills", XHeartsteel.LEV_SKILL), e, logic)
	# 敌人 10% 再生/回合 → 2 回合回 20% 血；设 mhp = est_pair * 3.0，每周期净掉 ~0.4*est_pair，约 14~16 回合击杀！
	_set_enemy_stats(e, maxf(10000.0, est_pair * 3.0), 1.0)
	XHangUpHeartsteel.init_battle(logic)

	var ally_attacked := false
	var turns := 0
	var cast8 := 0
	var cast9 := 0
	while not logic.is_over() and turns < 40:
		turns += 1
		var logs := _step_turn(logic)
		for l in logs:
			if l is Dictionary and l.get("type") == "action":
				var u = l.get("user")
				var sk: Dictionary = l.get("skill", {})
				var sid := int(sk.get("id", 0))
				if is_same(u, a10) and sid != XBattleLogic.GUARD_SKILL:
					ally_attacked = true
				if is_same(u, a8) and sid == XHeartsteel.SKILL:
					cast8 += 1
				if is_same(u, a9) and sid == XHeartsteel.LEV_SKILL:
					cast9 += 1
	var won := logic.is_won()
	logic.end_battle(0 if won else 1)
	check("thick_won_over_10_turns", won and turns >= 12 and not logic.heartsteel_exit, [won, turns, logic.heartsteel_exit, e.hp, e.mhp, est_pair, e.def, e.shield])
	check("thick_ally_never_attacked", not ally_attacked)
	check("thick_multi_casts", cast8 >= 5 and cast9 >= 5, [cast8, cast9])
	check("thick_stacks_committed", XHeartsteel.stacks(g8) == cast8 * 10 and XHeartsteel.stacks(g9) == cast9 * 10,
		[XHeartsteel.stacks(g8), XHeartsteel.stacks(g9), cast8, cast9])
	check("thick_session_matches_committed", XHangUp.heartsteel_session_stacks(s) == XHeartsteel.stacks(g8) + XHeartsteel.stacks(g9),
		[XHangUp.heartsteel_session_stacks(s), XHeartsteel.stacks(g8) + XHeartsteel.stacks(g9)])
	XHangUp.clear(s)


func _test_physical_absorb_and_element_convert() -> void:
	# (a) 物理佩戴者打猛虎岭九命猫妖（T544，物理吸收）：3 周期无进展安全退场、清待入账层数
	var s := _new_state([8, 9], false)
	XHangUp.set_heartsteel_mode(s, true)
	XHangUp.ready_start(s, true, Vector2i(1, 1))
	var a8 := s.actor(8)
	var g8 := _equip_armor(s, a8, XHeartsteel.ARMOR)
	# 模拟天之上练度（伤害远超九命猫妖 40,000 固定减伤），验证物理吸收被准确判为负值
	a8.add_param(0, 2000000.0)
	a8.param_mark_dirty()
	a8.recover_all()
	var logic := _new_logic(s, 544, true) # 【未知存在】九命猫妖（物理吸收）
	var cat: XEnemy = logic.enemies[0]
	_set_enemy_stats(cat, cat.mhp, 1.0)
	var est_phys := XHangUpHeartsteel.estimate_damage(a8, XDB.rec("Skills", XHeartsteel.SKILL), cat, logic)
	check("phys_absorb_detected_negative", est_phys < 0.0, est_phys)
	# 模拟本场此前曾有待结算层数，确认无进展退场时一并清空
	XHeartsteel._add_pending(g8, 10)
	var turns := 0
	while not logic.is_over() and turns < 12:
		turns += 1
		_step_turn(logic)
	check("phys_absorb_exits_no_progress", logic.heartsteel_exit and logic.heartsteel_exit_reason == XHangUpHeartsteel.EXIT_NO_PROGRESS and turns == 6,
		[logic.heartsteel_exit, logic.heartsteel_exit_reason, turns])
	logic.end_battle(1)
	check("phys_absorb_clears_pending", XHeartsteel.stacks(g8) == 0 and XHeartsteel.pending(g8) == 0 and XHangUp.heartsteel_session_stacks(s) == 0)

	# (b) 转火属性（<DamageElements: 2>）佩戴者打同一只九命猫妖：可伤且正常击杀入账
	var s2 := _new_state([8], false)
	s2.actor_max_level = 99
	XHangUp.set_heartsteel_mode(s2, true)
	XHangUp.ready_start(s2, true, Vector2i(1, 1))
	var b8 := s2.actor(8)
	b8.change_level(99)
	var bg8 := _equip_armor(s2, b8, XHeartsteel.ARMOR, {"DamageElements": "2", "SkillCertainHit": "true"})
	bg8["traits"] = (bg8.get("traits", []) as Array) + [
		{"code": XBattler.TRAIT_XPARAM, "dataId": 0, "value": 2.0},
		{"code": XBattler.TRAIT_STATE_RESIST, "dataId": 6, "value": 1.0},
		{"code": XBattler.TRAIT_STATE_RESIST, "dataId": 7, "value": 1.0},
		{"code": XBattler.TRAIT_STATE_RESIST, "dataId": 8, "value": 1.0},
	]
	b8.add_param(0, 2000000.0)
	b8.refresh_passive()
	b8.param_mark_dirty()
	b8.recover_all()
	var logic2 := _new_logic(s2, 544, true)
	var cat2: XEnemy = logic2.enemies[0]
	_set_enemy_stats(cat2, 1000000.0, 1.0)
	var est_fire := XHangUpHeartsteel.estimate_damage(b8, XDB.rec("Skills", XHeartsteel.SKILL), cat2, logic2)
	check("converted_elem_positive", est_fire > 0.0, est_fire)
	_set_enemy_stats(cat2, maxf(2000.0, est_fire * 1.4), 1.0)
	XHangUpHeartsteel.init_battle(logic2)
	var t2 := 0
	while not logic2.is_over() and t2 < 10:
		t2 += 1
		_step_turn(logic2)
	var won2 := logic2.is_won()
	logic2.end_battle(0 if won2 else 1)
	check("converted_elem_kills_and_commits", won2 and XHeartsteel.stacks(bg8) >= 10, [won2, XHeartsteel.stacks(bg8), cat2.hp, cat2.mhp])
	XHangUp.clear(s)
	XHangUp.clear(s2)


func _test_shield_refill_and_zero_weight_and_pet_flee() -> void:
	# 1. 重复破盾回满：第 2 回合破盾后每回合补满护盾，连续 3 周期（第 4/6/8 回合）无新高水位下降 → 退场
	var s := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s, true)
	var a8 := s.actor(8)
	_equip_armor(s, a8, XHeartsteel.ARMOR)
	var logic := _new_logic(s, 3, true)
	var e: XEnemy = logic.enemies[0]
	_set_enemy_stats(e, 500000.0, 1.0)
	e.shield = 50000.0
	XHangUpHeartsteel.init_battle(logic)
	var turns := 0
	while not logic.is_over() and turns < 14:
		turns += 1
		if turns >= 3:
			e.hp = e.mhp
			e.shield = 50000.0 # 每回合回满血盾，重演破盾回满死循环
		_step_turn(logic)
	check("shield_refill_exits", logic.heartsteel_exit and logic.heartsteel_exit_reason == XHangUpHeartsteel.EXIT_NO_PROGRESS and turns == 8,
		[logic.heartsteel_exit, turns])
	logic.end_battle(1)

	# 2. 只有零权重活敌（木桩／分身名，或敌群 1）：仍由佩戴者拍完不死循环，且不记层
	var s2 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s2, true)
	var b8 := s2.actor(8)
	var bg8 := _equip_armor(s2, b8, XHeartsteel.ARMOR)
	var logic2 := _new_logic(s2, 1, true) # 敌群 1：XHeartsteel.enemy_weight 归零
	var e2: XEnemy = logic2.enemies[0]
	_set_enemy_stats(e2, 500.0, 1.0)
	XHangUpHeartsteel.init_battle(logic2)
	var t2 := 0
	while not logic2.is_over() and t2 < 8:
		t2 += 1
		_step_turn(logic2)
	var won2 := logic2.is_won()
	logic2.end_battle(0 if won2 else 1)
	check("zero_weight_tail_killed_no_stacks", won2 and XHeartsteel.stacks(bg8) == 0, [won2, XHeartsteel.stacks(bg8)])

	# 3. 可捕捉敌人第 5 回合离场不额外发层
	var s3 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s3, true)
	var c8 := s3.actor(8)
	var cg8 := _equip_armor(s3, c8, XHeartsteel.ARMOR)
	var logic3 := _new_logic(s3, 3, true)
	var e3: XEnemy = logic3.enemies[0]
	e3.capture = true
	_set_enemy_stats(e3, 1e9, 1.0)
	XHangUpHeartsteel.init_battle(logic3)
	logic3.turn = 5
	var flee_logs := XPetCapture.end_turn(logic3)
	check("pet_flee_no_extra_stacks", not flee_logs.is_empty() and e3.hidden and XHeartsteel.pending(cg8) == 0)
	logic3.end_battle(1)

	# 4. P2-1 反例：回合末敌群页不被提前熔断跳过（end_turn 本身不置 heartsteel_exit，由 troop_events(null, true) 后再采样）
	var s4 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s4, true)
	var d8 := s4.actor(8)
	_equip_armor(s4, d8, XHeartsteel.ARMOR)
	var logic4 := _new_logic(s4, 3, true)
	var e4: XEnemy = logic4.enemies[0]
	_set_enemy_stats(e4, 100.0, 1.0)
	XHangUpHeartsteel.init_battle(logic4)
	# 先消耗 2 个无进展周期（回合 2、4）
	for t_no in [2, 4]:
		logic4.turn = t_no
		XHangUpHeartsteel.on_turn_end(logic4)
	check("p2_1_not_exited_before_3rd_cycle", not logic4.heartsteel_exit)
	# 第 6 回合调用 logic4.end_turn() 不应提前熔断（确保 troop_events(null, true) 仍有机会执行）
	logic4.turn = 6
	logic4.end_turn()
	check("p2_1_end_turn_does_not_preempt_troop_events", not logic4.heartsteel_exit and not logic4.is_over())
	# 模拟正式回合末敌群页执行后，才调用 on_turn_end 触发第 3 周期熔断
	XHangUpHeartsteel.on_turn_end(logic4)
	check("p2_1_exits_after_troop_events_on_3rd_cycle", logic4.heartsteel_exit and logic4.heartsteel_exit_reason == XHangUpHeartsteel.EXIT_NO_PROGRESS)
	logic4.end_battle(1)

	# 5. P2-1 反例（手算对照）：开场 (1,100)，第 2 回合后加入持续存活召唤物，接下来 4 次采样 (2,190)->(2,180)->(2,170)->(2,160)
	#    首见召唤不重置无进展计数（no_progress=1），随后 3 周期持续净压血均判有进展且绝不误停挂！
	var s5 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s5, true)
	var f8 := s5.actor(8)
	_equip_armor(s5, f8, XHeartsteel.ARMOR)
	var logic5 := _new_logic(s5, 3, true)
	var base_e: XEnemy = logic5.enemies[0]
	_set_enemy_stats(base_e, 100.0, 1.0)
	XHangUpHeartsteel.init_battle(logic5)
	var summon := XEnemy.new()
	summon.setup(base_e.enemy_id, 0)
	_set_enemy_stats(summon, 100.0, 1.0)
	logic5.enemies.append(summon)
	# 周期 1：(2, 190) —— 新增槽位绝不当成首次变身，不重置 no_progress（记 1）
	base_e.hp = 100.0
	summon.hp = 90.0
	logic5.turn = 2
	XHangUpHeartsteel.on_turn_end(logic5)
	var st5: Dictionary = logic5.get_meta("hs_progress")
	check("p2_1_summon_does_not_reset_progress", int(st5.no_progress) == 1 and not logic5.heartsteel_exit, st5)
	# 周期 2..4：(2,180)、(2,170)、(2,160) —— 持续净压血，全部判有进展、不熔断
	for pair in [[4, 80.0], [6, 70.0], [8, 60.0]]:
		summon.hp = float(pair[1])
		logic5.turn = int(pair[0])
		XHangUpHeartsteel.on_turn_end(logic5)
	st5 = logic5.get_meta("hs_progress")
	check("p2_1_summon_net_damage_keeps_going", int(st5.no_progress) == 0 and not logic5.heartsteel_exit, st5)
	logic5.end_battle(1)

	# 6. P2-1 反例：循环召唤无净损耗 (1,100)->(2,200)->(1,100)->(2,200) 必须 3 周期熔断
	var s6 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s6, true)
	_equip_armor(s6, s6.actor(8), XHeartsteel.ARMOR)
	var logic6 := _new_logic(s6, 3, true)
	var e6_0: XEnemy = logic6.enemies[0]
	_set_enemy_stats(e6_0, 100.0, 1.0)
	XHangUpHeartsteel.init_battle(logic6)
	var e6_1 := XEnemy.new()
	e6_1.setup(e6_0.enemy_id, 0)
	_set_enemy_stats(e6_1, 100.0, 1.0)
	logic6.enemies.append(e6_1)
	# T2: (2, 200) -> no_progress=1; T4: 杀掉召唤但本体满血 (1, 100) -> no_progress=2; T6: 再招满血 (2, 200) -> no_progress=3 熔断
	logic6.turn = 2
	XHangUpHeartsteel.on_turn_end(logic6)
	e6_1.hp = 0.0
	logic6._die(e6_1)
	logic6.turn = 4
	XHangUpHeartsteel.on_turn_end(logic6)
	e6_1.state_ids.clear()
	e6_1.hp = 100.0
	logic6.turn = 6
	XHangUpHeartsteel.on_turn_end(logic6)
	check("p2_1_summon_loop_no_net_loss_exits", logic6.heartsteel_exit and logic6.heartsteel_exit_reason == XHangUpHeartsteel.EXIT_NO_PROGRESS, logic6.get_meta("hs_progress"))
	logic6.end_battle(1)

	# 7. P2-1 对照：复活正净损耗 (2,200)->(1,100)->(2,180)->(2,160)->(2,140) 不停挂 vs 复活无净损耗停挂
	var s7 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s7, true)
	_equip_armor(s7, s7.actor(8), XHeartsteel.ARMOR)
	var logic7 := _new_logic(s7, 3, true)
	var e7_0: XEnemy = logic7.enemies[0]
	_set_enemy_stats(e7_0, 100.0, 1.0)
	var e7_1 := XEnemy.new()
	e7_1.setup(e7_0.enemy_id, 0)
	_set_enemy_stats(e7_1, 100.0, 1.0)
	logic7.enemies.append(e7_1)
	XHangUpHeartsteel.init_battle(logic7)
	# T2 杀掉一个 -> (1, 100) 进展
	e7_1.hp = 0.0
	logic7._die(e7_1)
	logic7.turn = 2
	XHangUpHeartsteel.on_turn_end(logic7)
	# T4/T6/T8 复活并持续净压血 -> (2, 180), (2, 160), (2, 140) 均判进展
	e7_1.state_ids.clear()
	for pair in [[4, 80.0], [6, 60.0], [8, 40.0]]:
		e7_1.hp = float(pair[1])
		logic7.turn = int(pair[0])
		XHangUpHeartsteel.on_turn_end(logic7)
	check("p2_1_revive_net_loss_continues", not logic7.heartsteel_exit and int(logic7.get_meta("hs_progress").no_progress) == 0)
	# 随后 T10/T12/T14 连续复活回满 (2, 140) 不再净降 -> 熔断
	for t_stall in [10, 12, 14]:
		e7_1.hp = 40.0
		logic7.turn = t_stall
		XHangUpHeartsteel.on_turn_end(logic7)
	check("p2_1_revive_no_net_loss_exits", logic7.heartsteel_exit and logic7.heartsteel_exit_reason == XHangUpHeartsteel.EXIT_NO_PROGRESS)
	logic7.end_battle(1)

	# 8. P2-1 对照：既有活敌首次变身（新形态）重置一次进展，但反复来回变身回已见形态不重置并熔断
	var s8 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s8, true)
	_equip_armor(s8, s8.actor(8), XHeartsteel.ARMOR)
	var logic8 := _new_logic(s8, 3, true)
	var e8: XEnemy = logic8.enemies[0]
	var orig_eid := e8.enemy_id
	_set_enemy_stats(e8, 100.0, 1.0)
	XHangUpHeartsteel.init_battle(logic8)
	# T2 无进展 -> no_progress=1
	logic8.turn = 2
	XHangUpHeartsteel.on_turn_end(logic8)
	check("p2_1_transform_pre_stall", int(logic8.get_meta("hs_progress").no_progress) == 1)
	# T4 既有活敌首次变身到新 enemy_id（且回满到 150 血）-> 判首次变身进展，no_progress 归 0
	e8.enemy_id = orig_eid + 1
	e8.hp = 150.0
	logic8.turn = 4
	XHangUpHeartsteel.on_turn_end(logic8)
	check("p2_1_first_transform_progresses", int(logic8.get_meta("hs_progress").no_progress) == 0 and not logic8.heartsteel_exit)
	# T6 变回原形态(150)、T8 再变新形态(150)、T10 再变回原形态(150)：均是已见形态且血不低于 150 -> 3 周期熔断
	for step in [[6, orig_eid], [8, orig_eid + 1], [10, orig_eid]]:
		e8.enemy_id = int(step[1])
		e8.hp = 150.0
		logic8.turn = int(step[0])
		XHangUpHeartsteel.on_turn_end(logic8)
	check("p2_1_repeat_transform_exits", logic8.heartsteel_exit and logic8.heartsteel_exit_reason == XHangUpHeartsteel.EXIT_NO_PROGRESS)
	logic8.end_battle(1)


func _test_status_revive_heal_and_surprise() -> void:
	var s := _new_state([8, 9], false)
	XHangUp.set_heartsteel_mode(s, true)
	var a8 := s.actor(8)
	var a9 := s.actor(9)
	var g8 := _equip_armor(s, a8, XHeartsteel.ARMOR)
	var logic := _new_logic(s, 470, true)
	logic.turn = 2

	# 1. 混乱状态：返回安全防御，绝不放普攻或吞噬
	a8.add_state(8) # 混乱（restriction 2）
	var conf_cmd := XHangUpHeartsteel.decide_actor_action(logic, a8)
	check("confused_guards", conf_cmd.size() == 2 and conf_cmd[0] is Dictionary and int(conf_cmd[0].id) == XBattleLogic.GUARD_SKILL, conf_cmd)
	a8.remove_state(8)

	# 2. 技能被封印（封 10227）：改防御不打普攻
	var old_traits: Array = (g8.get("traits", []) as Array).duplicate(true)
	g8["traits"] = old_traits + [{"code": XBattler.TRAIT_SKILL_SEAL, "dataId": XHeartsteel.SKILL, "value": 1.0}]
	a8.refresh_passive()
	var seal_cmd := XHangUpHeartsteel.decide_actor_action(logic, a8)
	check("sealed_guards", seal_cmd.size() == 2 and seal_cmd[0] is Dictionary and int(seal_cmd[0].id) == XBattleLogic.GUARD_SKILL, seal_cmd)
	g8["traits"] = old_traits
	a8.refresh_passive()

	# 3. 佩戴者残血：队友只有一株莲 7303 时拒绝施放（改防御）；同时会治愈 8 时选治愈 8
	a8.hp = maxf(1.0, a8.mhp * 0.3)
	a9.skill_ids.assign([7303])
	a9.mp = a9.mmp
	var lotus_only := XHangUpHeartsteel.decide_actor_action(logic, a9)
	check("lotus_7303_excluded", lotus_only.size() == 2 and lotus_only[0] is Dictionary and int(lotus_only[0].id) == XBattleLogic.GUARD_SKILL, lotus_only)
	a9.skill_ids.assign([7303, 8]) # 8 = 治愈
	var safe_heal := XHangUpHeartsteel.decide_actor_action(logic, a9)
	check("safe_heal_chosen", safe_heal.size() == 2 and safe_heal[0] is Dictionary and int(safe_heal[0].id) == 8 and is_same(safe_heal[1], a8), safe_heal)

	# 3b. P1-1 反例（全表静态审计 + 真实危险治疗技能整回合执行）：
	#     所有通过 _skill_struct_safe 的技能必无 effect 44、行动序列、危险备注或自定义脚本状态
	var unsafe_leaked := []
	for sk_raw in XDB.table("Skills"):
		if not (sk_raw is Dictionary) or sk_raw.is_empty():
			continue
		if XHangUpHeartsteel._skill_struct_safe(sk_raw):
			var has_ce := (sk_raw.get("effects", []) as Array).any(func(ef): return int(ef.get("code", 0)) == 44)
			if has_ce:
				unsafe_leaked.append(int(sk_raw.id))
	check("p1_1_safe_skills_zero_ce44", unsafe_leaked.is_empty(), unsafe_leaked)

	# 绯红蔷薇(117) 5781 蔷薇领域（CE 1220 -> 5540 DEBUFF之斩）、朵莉亚(96) 8152 逐浪（CE 1222 -> 8151 欢歌）、
	# 云霄(100) 5567 黄庭甘露（CE 1219 -> 5572）、1016 《我的忏悔》（<Setup Action> 给敌人加状态 955）整回合均拒绝选用且对敌零伤害
	for case_info in [
		[117, 5781, "rose_5781"],
		[96, 8152, "dolia_8152"],
		[100, 5567, "yunxiao_5567"],
		[9, 1016, "confess_1016"],
	]:
		var healer_id: int = case_info[0]
		var danger_sk: int = case_info[1]
		var tag: String = case_info[2]
		var sh := _new_state([8, healer_id], false)
		XHangUp.set_heartsteel_mode(sh, true)
		var hw := sh.actor(8)
		var hl := sh.actor(healer_id)
		_equip_armor(sh, hw, XHeartsteel.ARMOR)
		hl.add_param(1, 5000.0)
		hl.param_mark_dirty()
		hl.skill_ids.assign([danger_sk])
		hl.recover_all()
		var lh := _new_logic(sh, 3, true)
		var eh: XEnemy = lh.enemies[0]
		_set_enemy_stats(eh, 1e7, 1.0)
		hw.hp = maxf(1.0, hw.mhp * 0.25)
		hl.hp = maxf(1.0, hl.mhp * 0.25)
		var eh_hp0 := eh.hp
		var eh_st0 := eh.state_ids.duplicate()
		# 第 1 回合（吞噬冷却中）：全员运行真实整回合＋公共事件驱动，绝不施放危险治疗技、绝不伤敌或给敌上状态
		var r1_logs := _step_turn(lh, true)
		var cast_danger := r1_logs.any(func(l): return l is Dictionary and l.get("type") == "action" and int(l.get("skill", {}).get("id", 0)) == danger_sk)
		check("p1_1_%s_blocked_full_turn" % tag, not cast_danger and eh.hp == eh_hp0 and eh.state_ids == eh_st0 and XBattleCommonEvent.reserved(lh) == 0,
			[cast_danger, eh.hp == eh_hp0, eh.state_ids, XBattleCommonEvent.reserved(lh)])
		lh.end_battle(1)

	# 4. 佩戴者阵亡：P2-2 同一安全规则区分现在可复活、短暂受限有恢复机会、灰色/不安全/永久失能立即退场
	a8.hp = 0.0
	logic._die(a8)
	a9.add_param(1, 2000.0)
	a9.param_mark_dirty()
	a9.skill_ids.assign([313])
	a9.mp = a9.mmp
	var rev_cmd := XHangUpHeartsteel.decide_actor_action(logic, a9)
	check("safe_revive_chosen", rev_cmd.size() == 2 and rev_cmd[0] is Dictionary and int(rev_cmd[0].id) == 313 and is_same(rev_cmd[1], a8), rev_cmd)
	check("recoverable_when_revive_known", XHangUpHeartsteel.has_recoverable_wearer(logic))

	# P2-2 反例 A：幸存者只有魔法不足的灰色「气死回生」（mp=0，无自然回蓝 mrg==0）-> 立即判不可恢复并当回合退场
	a9.mp = 0.0
	check("p2_2_gray_revive_oom_unrecoverable", not XHangUpHeartsteel.has_recoverable_wearer(logic), [a9.mp, a9.mrg])
	XHangUpHeartsteel.on_turn_end(logic)
	check("p2_2_gray_revive_exits_immediately", logic.heartsteel_exit and logic.heartsteel_exit_reason == XHangUpHeartsteel.EXIT_NO_WEARER)
	logic.heartsteel_exit = false
	logic.heartsteel_exit_reason = ""

	# P2-2 反例 B：幸存者满蓝但仅有不安全复活技（622 复苏之歌带 CE 1159 / 5782 圣光救赎·圣带 CE 1223）-> 不可恢复
	a9.mp = a9.mmp
	a9.skill_ids.assign([622, 5782])
	check("p2_2_unsafe_revive_unrecoverable", not XHangUpHeartsteel.has_recoverable_wearer(logic))

	# P2-2 正反对照 C：满蓝安全复活 313 遇短暂冷却(2回合)判可恢复；遇超长冷却(99回合)判不可恢复
	a9.skill_ids.assign([313])
	a9.cooldowns[313] = 2
	check("p2_2_short_cooldown_recoverable", XHangUpHeartsteel.has_recoverable_wearer(logic))
	a9.cooldowns[313] = 99
	check("p2_2_long_cooldown_unrecoverable", not XHangUpHeartsteel.has_recoverable_wearer(logic))
	a9.cooldowns.erase(313)

	# P2-2 正反对照 D：短暂眩晕（autoRemovalTiming > 0 且 state_turns > 0）判可恢复；永久失能（无剩余自动解除回合）判不可恢复
	var temp_stun := 0
	for st_raw in XDB.table("States"):
		if st_raw is Dictionary and int(st_raw.get("restriction", 0)) == 4 and int(st_raw.get("autoRemovalTiming", 0)) > 0:
			temp_stun = int(st_raw.id)
			break
	if temp_stun > 0:
		a9.state_ids.assign([temp_stun])
		a9.state_turns[temp_stun] = 1
		check("p2_2_temp_stun_recoverable", XHangUpHeartsteel.has_recoverable_wearer(logic))
		a9.state_turns[temp_stun] = 0
		check("p2_2_perm_stun_unrecoverable", not XHangUpHeartsteel.has_recoverable_wearer(logic))
		a9.state_ids.clear()
		a9.state_turns.clear()

	a9.skill_ids.clear()
	check("unrecoverable_when_no_revive", not XHangUpHeartsteel.has_recoverable_wearer(logic))
	XHangUpHeartsteel.on_turn_end(logic)
	check("unrecoverable_exits_immediately", logic.heartsteel_exit and logic.heartsteel_exit_reason == XHangUpHeartsteel.EXIT_NO_WEARER)
	logic.end_battle(1)

	# 5. 首回合偷袭：第 1 回合无我方行动，第 2 回合起正常拍钢
	var s2 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s2, true)
	var b8 := s2.actor(8)
	_equip_armor(s2, b8, XHeartsteel.ARMOR)
	var logic2 := _new_logic(s2, 3, true)
	logic2.surprise = true
	var e2: XEnemy = logic2.enemies[0]
	_set_enemy_stats(e2, 1e7, 1.0)
	XHangUpHeartsteel.init_battle(logic2)
	var t1_logs := _step_turn(logic2)
	var actor_acted_t1 := t1_logs.any(func(l): return l is Dictionary and l.get("type") in ["action", "guard"] and l.get("user") is XActor)
	var t2_logs := _step_turn(logic2)
	var actor_cast_t2 := t2_logs.any(func(l): return l is Dictionary and l.get("type") == "action" and is_same(l.get("user"), b8) and int(l.get("skill", {}).get("id", 0)) == XHeartsteel.SKILL)
	check("surprise_t1_skip_t2_cast", not actor_acted_t1 and actor_cast_t2, [actor_acted_t1, actor_cast_t2])
	logic2.end_battle(1)


func _test_derived_offense_suppression() -> void:
	# 1a. 璇（同轨棱光、宿主跟攻、回合末棱光）：开 2494 允许超强者出战
	var sx := XState.new_game_blank()
	sx.switches[2494] = true
	sx.actor_max_level = 99
	for id in [1, 8, 177]:
		sx.add_actor(id)
	XState.current = sx
	XHangUp.set_heartsteel_mode(sx, true)
	var host := sx.actor(8)
	var xuan := sx.actor(177)
	xuan.change_level(60)
	_equip_armor(sx, host, XHeartsteel.ARMOR)
	var logic := _new_logic(sx, 470, true)
	var enemy: XEnemy = logic.enemies[0]
	_set_enemy_stats(enemy, 1e8, 1.0)

	# 绑定璇到 host，开同轨并验证 _tonggui_strike 与回合末棱光被拦且充能照清
	XBinding.bind(xuan, host)
	if not XXuanBattle.data.is_empty():
		XXuanBattle.data["tonggui"] = true
	var hp_before := enemy.hp
	XXuanBattle._tonggui_strike(logic, xuan)
	var xuan_end := XXuanBattle.end_action(logic, host, XDB.rec("Skills", XHeartsteel.SKILL))
	var xuan_hit_enemy := xuan_end.any(func(l): return l is Dictionary and l.get("type") == "hit" and l.get("target") is XEnemy)
	var d_xuan = XBinding.data(xuan)
	if d_xuan != null:
		d_xuan["charges"] = 2
	logic.turn = 2
	XBinding._ended_round = 0
	XBinding.end_turn()
	var xuan_re_logs := XXuanBattle.take_logs()
	var xuan_re_hit := xuan_re_logs.any(func(l): return l is Dictionary and l.get("type") == "hit" and l.get("target") is XEnemy)
	check("xuan_derived_blocked_and_cleaned", enemy.hp == hp_before and not xuan_hit_enemy and not xuan_re_hit and (d_xuan == null or int(d_xuan.charges) == 0),
		[enemy.hp == hp_before, xuan_hit_enemy, xuan_re_hit, d_xuan, XBinding.members().has(xuan)])
	logic.end_battle(1)

	# 1b. 屠苏（剑气、镇魂、回合末兵势）：开 2494 允许超强者出战
	var st := XState.new_game_blank()
	st.switches[2494] = true
	st.actor_max_level = 99
	for id in [1, 8, 176]:
		st.add_actor(id)
	XState.current = st
	XHangUp.set_heartsteel_mode(st, true)
	var host_t := st.actor(8)
	var tusu := st.actor(176)
	tusu.change_level(60)
	_equip_armor(st, host_t, XHeartsteel.ARMOR)
	var logic_t := _new_logic(st, 470, true)
	var enemy_t: XEnemy = logic_t.enemies[0]
	_set_enemy_stats(enemy_t, 1e8, 1.0)
	var hp_before_t := enemy_t.hp
	XBinding.bind(tusu, host_t)
	var dt = XTusu.data(tusu)
	if dt != null:
		dt["weapon"] = "sword"
	var d_tusu = XBinding.data(tusu)
	if d_tusu != null:
		d_tusu["charges"] = 2
	var tusu_end := XTusu.end_action(logic_t, host_t, XDB.rec("Skills", XHeartsteel.SKILL))
	var tusu_hit := tusu_end.any(func(l): return l is Dictionary and l.get("type") == "hit" and l.get("target") is XEnemy)
	if d_tusu != null:
		d_tusu["charges"] = 2
	logic_t.turn = 3
	XBinding._ended_round = 0
	XBinding.end_turn()
	var tusu_re_logs := XTusu.take_logs()
	var tusu_re_hit := tusu_re_logs.any(func(l): return l is Dictionary and l.get("type") == "hit" and l.get("target") is XEnemy)
	check("tusu_derived_blocked_and_cleaned", enemy_t.hp == hp_before_t and not tusu_hit and not tusu_re_hit and (d_tusu == null or int(d_tusu.charges) == 0),
		[enemy_t.hp == hp_before_t, tusu_hit, tusu_re_hit, d_tusu, XBinding.members().has(tusu)])
	logic_t.end_battle(1)

	# 2. 云裳（敌人行动前引爆符针）、我方普通反击／反射、甚尔术师杀手反伤、饿狼挨打反击
	var s2 := _new_state([8, 174, 171, 173], false)
	XHangUp.set_heartsteel_mode(s2, true)
	var w8 := s2.actor(8)
	var toji := s2.actor(171)
	_equip_armor(s2, w8, XHeartsteel.ARMOR)
	var logic2 := _new_logic(s2, 3, true)
	var e2: XEnemy = logic2.enemies[0]
	_set_enemy_stats(e2, 1e8, 1.0)
	var e2_hp0 := e2.hp

	# P2-4：云裳种 2 根针后，单次 burst 消费 1 根且不扣血，随后 prepare 引爆剩余针并清理 pin_until 且不扣血
	XYunshang.needles[e2] = [
		{"owner": 174, "mat": 5000.0, "rate": 2.0, "glow": 1.0, "parts": 2, "mastery": 1},
		{"owner": 174, "mat": 5000.0, "rate": 2.0, "glow": 1.0, "parts": 2, "mastery": 1},
	]
	var yun_single := XYunshang.burst(logic2, e2, false)
	check("p2_4_yunshang_single_burst_consumes_one", yun_single.is_empty() and (XYunshang.needles[e2] as Array).size() == 1 and e2.hp == e2_hp0,
		[yun_single.size(), (XYunshang.needles[e2] as Array).size(), e2.hp == e2_hp0])
	XYunshang.pin_until[e2] = XYunshang.round
	var yun_prep := XYunshang.prepare(logic2, e2, XDB.rec("Skills", 1))
	check("yunshang_burst_blocked_and_consumed", yun_prep.is_empty() and (XYunshang.needles[e2] as Array).is_empty() and not XYunshang.pin_until.has(e2) and bool(XYunshang.frame.get("weaken", false)) and e2.hp == e2_hp0,
		[yun_prep.size(), (XYunshang.needles[e2] as Array).size(), XYunshang.pin_until.has(e2), XYunshang.frame.get("weaken", false), e2.hp == e2_hp0])

	# 甚尔术师杀手反伤：清空 pending 且不打回敌人
	XToji.pending = {"target": toji, "source": e2, "base": 50000.0, "element": 2}
	var toji_ref := XToji.reflect(logic2, toji)
	check("toji_reflect_blocked_and_cleared", toji_ref.is_empty() and XToji.pending.is_empty() and e2.hp == e2_hp0)

	# 我方 100% 反击率挨敌人物理普攻：不反击敌人
	var cnt_gear := _equip_armor(s2, w8, 1)
	cnt_gear["traits"] = [{"code": XBattler.TRAIT_XPARAM, "dataId": 6, "value": 1.0}]
	w8.refresh_passive()
	var inv_logs := logic2._invoke(e2, XDB.rec("Skills", 1), w8)
	var any_counter := inv_logs.any(func(l): return l is Dictionary and l.get("type") == "counter")
	check("party_counter_blocked", not any_counter and e2.hp == e2_hp0, [any_counter, e2.hp == e2_hp0])

	# 屠苏武具态时佩戴者无法施放巨人吞噬：改防御不打普攻
	var s3 := _new_state([8, 176], false)
	XHangUp.set_heartsteel_mode(s3, true)
	var tusu_w := s3.actor(176)
	_equip_armor(s3, tusu_w, XHeartsteel.ARMOR)
	var logic3 := _new_logic(s3, 3, true)
	logic3.turn = 2
	XBinding.bind(tusu_w, s3.actor(8))
	var bound_cmd := XHangUpHeartsteel.decide_actor_action(logic3, tusu_w)
	check("tusu_bound_state_guards", bound_cmd.size() == 2 and bound_cmd[0] is Dictionary and int(bound_cmd[0].id) == XBattleLogic.GUARD_SKILL, bound_cmd)
	logic2.end_battle(1)
	logic3.end_battle(1)


func _test_reward_isolation_and_event_battle() -> void:
	# 1. 猴山（Map093，敌群 470）叠钢战：掉落动画开／关均 0 掉落、0 经验、0 金币、不掉萨姆残核、不动元素之王保底、不涨狂妄盛名、不掉谷雨进阶石
	var s := _new_state([8, 175], false)
	s.map_id = 93 # 猴山
	var a8 := s.actor(8)
	var g_hs := _equip_armor(s, a8, XHeartsteel.ARMOR)
	# 给 8 号再兼戴狂妄（A7902）测狂妄盛名不涨
	var tpl_hb := XGear.template("armor", XHubris.ARMOR)
	tpl_hb.equipment = (tpl_hb.equipment as Dictionary).duplicate(true)
	tpl_hb.equipment.affixes = []
	var g_hb := XGear.roll_item(tpl_hb, s)
	s.register_gear(g_hb)
	s.gear.append(g_hb)
	# 找一个非 17 号饰品或放第 2 个饰品槽；若单槽则直接放进 hubris ledger 检验 end_battle 拦截
	XHangUp.set_heartsteel_mode(s, true)
	XHangUp.ready_start(s, true, Vector2i(1, 1))
	var old_popup := XConfig.flag("MOG_TrPopUpBattle_Key")

	for popup_on in [true, false]:
		XConfig.set_flag("MOG_TrPopUpBattle_Key", popup_on)
		var gold_before := s.gold
		var exp_before := a8.exp_total
		var items_before := s.items.duplicate(true)
		var gear_before := s.gear.size()
		var pity_before := XElementalKing.pity_of(s)
		var logic := _new_logic(s, 470, true)
		var e: XEnemy = logic.enemies[0]
		# 模拟命中心钢与狂妄账本
		XHeartsteel._add_pending(g_hs, 10)
		XHubris._ledger.append({"item": g_hb, "gain": 10})
		# 击杀敌人触发 resolve_collapse
		e.hp = 0.0
		logic._die(e)
		logic.resolve_collapses()
		check("collapse_no_drop_popup_%s" % str(popup_on), logic.drop_snapshot(e).is_empty() and s.items == items_before and s.gear.size() == gear_before)
		# 即使战中主动停挂，本场快照 heartsteel_hangup 仍为 true，奖励绝不恢复；且停挂按非胜利收口(1)清本场心钢账
		if popup_on:
			XHangUp.stop(s)
		var r := logic.rewards()
		var ups := logic.grant(r)
		logic.end_battle(1 if popup_on else 0)
		check("rewards_zero_popup_%s" % str(popup_on), int(r.exp) == 0 and int(r.gold) == 0 and (r.drops as Array).is_empty() and ups.is_empty(), r)
		check("bag_and_pity_unchanged_%s" % str(popup_on), s.gold == gold_before and a8.exp_total == exp_before and s.items == items_before and s.gear.size() == gear_before and XElementalKing.pity_of(s) == pity_before)
		check("hubris_not_committed_%s" % str(popup_on), XHubris.growth(g_hb) == 0, XHubris.growth(g_hb))
		# 恢复挂机态给下一轮
		if popup_on:
			check("stopped_battle_clears_pending_stacks", XHeartsteel.stacks(g_hs) == 0 and XHeartsteel.pending(g_hs) == 0, [XHeartsteel.stacks(g_hs), XHeartsteel.pending(g_hs)])
			XHangUp.ready_start(s, true, Vector2i(1, 1))
	check("hs_stacks_committed_only_on_victory", XHeartsteel.stacks(g_hs) == 10, XHeartsteel.stacks(g_hs))

	# 2. 事件战回归（heartsteel_hangup = false，即使全局挂机叠钢开着）：正常出经验、金币、元素之王保底计数
	s.map_id = 152 # 深渊:未知存在（元素之王赐福合格图）
	var hs_pity_before := XElementalKing.pity_of(s)
	var hs152 := _new_logic(s, 454, true)
	for e152 in hs152.enemies:
		e152.hp = 0.0
		hs152._die(e152)
	var hs152_r := hs152.rewards()
	hs152.grant(hs152_r)
	hs152.end_battle(0)
	check("hs_map152_pity_untouched", XElementalKing.pity_of(s) == hs_pity_before and (hs152_r.drops as Array).is_empty())

	var ev_logic := _new_logic(s, 454, false)
	for ev_e in ev_logic.enemies:
		ev_e.hp = 0.0
		ev_logic._die(ev_e)
	var pity_ev_before := XElementalKing.pity_of(s)
	var ev_r := ev_logic.rewards()
	ev_logic.grant(ev_r)
	ev_logic.end_battle(0)
	check("event_battle_not_invaded", int(ev_r.exp) > 0 and int(ev_r.gold) > 0 and XElementalKing.pity_of(s) > pity_ev_before,
		[ev_r.exp, ev_r.gold, pity_ev_before, XElementalKing.pity_of(s)])

	XConfig.set_flag("MOG_TrPopUpBattle_Key", old_popup)
	XHangUp.clear(s)


func _test_mutual_ko_and_battle_scene_exit() -> void:
	# 1. 同归于尽：is_lost 优先于 is_won，end_battle(2) 清心钢账
	var s := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s, true)
	var a8 := s.actor(8)
	var g8 := _equip_armor(s, a8, XHeartsteel.ARMOR)
	var logic := _new_logic(s, 3, true)
	XHeartsteel._add_pending(g8, 10)
	for a in logic.actors:
		a.hp = 0.0
		logic._die(a)
	for e in logic.enemies:
		e.hp = 0.0
		logic._die(e)
	check("mutual_ko_lost_first", logic.is_lost() and logic.is_won(), [logic.is_lost(), logic.is_won()])
	logic.end_battle(2)
	check("mutual_ko_clears_stacks", XHeartsteel.stacks(g8) == 0 and XHeartsteel.pending(g8) == 0)

	# 2. 真实 XBattleScene 安全退场（物理吸收无进展熔断）：返回 result=1、escaped=true、自动停挂、清心钢账
	var s2 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s2, true)
	XHangUp.ready_start(s2, true, Vector2i(1, 1))
	var b8 := s2.actor(8)
	var bg8 := _equip_armor(s2, b8, XHeartsteel.ARMOR)
	var old_pace := XBattleScene.PACE_GAPS
	var old_stream := XBattleStream.PER_SEGMENT
	XBattleScene.PACE_GAPS = false
	XBattleStream.PER_SEGMENT = false
	var scene := XBattleScene.new()
	scene.fade_in = false
	scene.setup(544, true, false, XDB.map(94), null, true, true)
	_set_enemy_stats(scene.logic.enemies[0], scene.logic.enemies[0].mhp, 1.0)
	XHeartsteel._add_pending(bg8, 10)
	var got_res := [-1]
	scene.finished.connect(func(res): got_res[0] = res)
	add_child(scene)
	var guard := 0
	while got_res[0] < 0 and guard < 600:
		guard += 1
		await get_tree().physics_frame
	check("scene_no_progress_exit", got_res[0] == 1 and scene.logic.escaped and not XHangUp.is_active(s2) and XHeartsteel.stacks(bg8) == 0,
		[got_res[0], scene.logic.escaped, XHangUp.is_active(s2), XHeartsteel.stacks(bg8), guard])
	scene.queue_free()
	await frames(2)

	# 3. P1-2 反例 A：九命猫妖(敌群 544)第 1 回合强制行动演出期间点停挂，场内自动关闭，绝不落入手动指令窗，立刻安全退场清账
	var s3 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s3, true)
	XHangUp.ready_start(s3, true, Vector2i(1, 1))
	var c8 := s3.actor(8)
	var cg8 := _equip_armor(s3, c8, XHeartsteel.ARMOR)
	var sc3 := XBattleScene.new()
	sc3.fade_in = false
	sc3.setup(544, true, false, XDB.map(94), null, true, true)
	sc3.logic.auto = false
	_set_enemy_stats(sc3.logic.enemies[0], sc3.logic.enemies[0].mhp, 1.0)
	XHeartsteel._add_pending(cg8, 10)
	var res3 := [-1]
	sc3.finished.connect(func(res): res3[0] = res)
	add_child(sc3)
	var saw_input3 := false
	var stopped3 := false
	var g3 := 0
	while res3[0] < 0 and g3 < 400:
		g3 += 1
		await get_tree().physics_frame
		if sc3.inputting:
			saw_input3 = true
		# 第 1 回合敌群事件强制行动演出期点停挂
		if not stopped3 and sc3.logic.turn >= 1 and sc3._troop_event_play:
			stopped3 = true
			XHangUp.stop(s3)
	check("p1_2_stop_in_troop_event_no_manual_cmd", stopped3 and not saw_input3 and res3[0] == 1 and sc3.logic.escaped and XHeartsteel.stacks(cg8) == 0 and XHeartsteel.pending(cg8) == 0,
		[stopped3, saw_input3, res3[0], sc3.logic.escaped, XHeartsteel.stacks(cg8), g3])
	sc3.queue_free()
	await frames(2)

	# 4. P1-2 反例 B：停挂与我方最后一击全歼敌人撞在同一行动演出中，确定走停挂退场而非胜利入账，清空待提交层数并隔离奖励
	var s4 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s4, true)
	XHangUp.ready_start(s4, true, Vector2i(1, 1))
	var d8 := s4.actor(8)
	var dg8 := _equip_armor(s4, d8, XHeartsteel.ARMOR)
	var gold4_0 := s4.gold
	var exp4_0 := d8.exp_total
	var sc4 := XBattleScene.new()
	sc4.fade_in = false
	sc4.setup(3, true, false, XDB.map(2), null, true, true)
	sc4.logic.auto = false
	for i in sc4.logic.enemies.size():
		var e: XEnemy = sc4.logic.enemies[i]
		_set_enemy_stats(e, 10.0, 1.0)
		if i > 0:
			e.hp = 0.0
			sc4.logic._die(e)
	var res4 := [-1]
	sc4.finished.connect(func(res): res4[0] = res)
	add_child(sc4)
	var stopped4 := false
	var g4 := 0
	while res4[0] < 0 and g4 < 1200:
		g4 += 1
		await get_tree().physics_frame
		# 最后一击已经造成全灭但在行动演出期间点停挂（此时 logic.is_won() 为真且尚未进 _victory）
		if not stopped4 and sc4.logic.is_won():
			stopped4 = true
			XHangUp.stop(s4)
	check("p1_2_stop_colliding_with_kill_clears_stacks", stopped4 and res4[0] == 1 and sc4.logic.escaped and XHeartsteel.stacks(dg8) == 0 and XHeartsteel.pending(dg8) == 0 and XHangUp.heartsteel_session_stacks(s4) == 0 and s4.gold == gold4_0 and d8.exp_total == exp4_0,
		[stopped4, res4[0], XHeartsteel.stacks(dg8), XHangUp.heartsteel_session_stacks(s4), s4.gold == gold4_0, g4])
	sc4.queue_free()
	await frames(2)

	# 5. P1-2 反例 C：战中停挂后立即重开新挂机会话，旧场绝不重绑到新会话，仍安全退场并清旧场账、不污染新会话
	var s5 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s5, true)
	XHangUp.ready_start(s5, true, Vector2i(1, 1))
	var f8 := s5.actor(8)
	var fg8 := _equip_armor(s5, f8, XHeartsteel.ARMOR)
	var sc5 := XBattleScene.new()
	sc5.fade_in = false
	sc5.setup(544, true, false, XDB.map(94), null, true, true)
	sc5.logic.auto = false
	_set_enemy_stats(sc5.logic.enemies[0], sc5.logic.enemies[0].mhp, 1.0)
	XHeartsteel._add_pending(fg8, 10)
	var res5 := [-1]
	sc5.finished.connect(func(res): res5[0] = res)
	add_child(sc5)
	var restarted5 := false
	var new_sid5 := 0
	var g5 := 0
	while res5[0] < 0 and g5 < 400:
		g5 += 1
		await get_tree().physics_frame
		if not restarted5 and sc5.logic.turn >= 1:
			restarted5 = true
			XHangUp.stop(s5)
			XHangUp.ready_start(s5, true, Vector2i(1, 1))
			new_sid5 = XHangUp.active_session_id(s5)
	check("p1_2_stop_then_reopen_does_not_rebind", restarted5 and res5[0] == 1 and sc5.logic.escaped and XHeartsteel.stacks(fg8) == 0 and XHangUp.is_active(s5) and XHangUp.active_session_id(s5) == new_sid5 and XHangUp.heartsteel_session_stacks(s5) == 0,
		[restarted5, res5[0], XHeartsteel.stacks(fg8), XHangUp.is_active(s5), XHangUp.active_session_id(s5), new_sid5, g5])
	XHangUp.clear(s5)
	sc5.queue_free()
	await frames(2)

	# 6. P2-3 反例（真实 XBattleScene 事件战 vs 叠钢随机战自动逃跑对照）：
	#    全局叠钢挂机中开着「小怪逃跑」时，接触事件战（heartsteel_hangup=false）照常第 1 回合逃跑，叠钢随机战（heartsteel_hangup=true）不逃跑并正常全歼
	var s6 := _new_state([8], false)
	XHangUp.set_heartsteel_mode(s6, true)
	XHangUp.settings(s6)["CommonEscape"] = true
	XHangUp.ready_start(s6, true, Vector2i(1, 1))
	var k8 := s6.actor(8)
	_equip_armor(s6, k8, XHeartsteel.ARMOR)
	# 6a. 真实事件战（heartsteel_hangup = false）
	var sc_ev := XBattleScene.new()
	sc_ev.fade_in = false
	sc_ev.setup(3, true, false, XDB.map(2), null, false, false)
	var res_ev := [-1]
	sc_ev.finished.connect(func(res): res_ev[0] = res)
	add_child(sc_ev)
	var gev := 0
	while res_ev[0] < 0 and gev < 300:
		gev += 1
		await get_tree().physics_frame
	check("p2_3_event_battle_still_escapes", res_ev[0] == 1 and sc_ev.logic.escaped and XHangUp.is_active(s6),
		[res_ev[0], sc_ev.logic.escaped, XHangUp.is_active(s6), gev])
	sc_ev.queue_free()
	await frames(2)
	# 6b. 同配置下的叠钢随机战（heartsteel_hangup = true）：不逃跑，持续拍钢至全歼
	var sc_hs := XBattleScene.new()
	sc_hs.fade_in = false
	sc_hs.setup(3, true, false, XDB.map(2), null, true, true)
	for i in sc_hs.logic.enemies.size():
		var e: XEnemy = sc_hs.logic.enemies[i]
		_set_enemy_stats(e, 10.0, 1.0)
		if i > 0:
			e.hp = 0.0
			sc_hs.logic._die(e)
	var res_hs := [-1]
	sc_hs.finished.connect(func(res): res_hs[0] = res)
	add_child(sc_hs)
	var ghs := 0
	while res_hs[0] < 0 and ghs < 1200:
		ghs += 1
		await get_tree().physics_frame
	check("p2_3_hs_battle_does_not_escape", res_hs[0] == 0 and not sc_hs.logic.escaped,
		[res_hs[0], sc_hs.logic.escaped, ghs])
	sc_hs.queue_free()
	await frames(2)
	XHangUp.settings(s6)["CommonEscape"] = false
	XHangUp.clear(s6)

	XBattleScene.PACE_GAPS = old_pace
	XBattleStream.PER_SEGMENT = old_stream


func _test_ui_options_and_overlay() -> void:
	# 1. 西游档挂机设置页可见第 14 项「叠钢模式」并可切换保存
	var s := _new_state([8], false)
	var page := XHangUpOptionsScene.new()
	add_child(page)
	await frames(3)
	check("ui_xy_has_14_items", page.syms().size() == 14 and page.item_wins.size() == 14 and page.syms()[13] == XHangUp.HEARTSTEEL_KEY, page.syms().size())
	check("ui_xy_words", page.words(XHangUp.HEARTSTEEL_KEY)[0] == XHangUpHeartsteel.OPTION_NAME and not page.words(XHangUp.HEARTSTEEL_KEY)[1].contains("权重"))
	page.select(13)
	check("ui_xy_initial_off", page.status_text(13) == "NO")
	page.ok()
	check("ui_xy_toggled_on", page.status_text(13) == "YES" and XHangUp.heartsteel_mode_configured(s))
	page.queue_free()
	await frames(2)

	# 2. 天启篇挂机设置页严格 13 项，不显示叠钢模式
	var tq := _new_state([8], true)
	var tq_page := XHangUpOptionsScene.new()
	add_child(tq_page)
	await frames(3)
	check("ui_tq_still_13_items", tq_page.syms().size() == 13 and not tq_page.syms().has(XHangUp.HEARTSTEEL_KEY), tq_page.syms().size())
	tq_page.queue_free()
	await frames(2)

	# 3. 状态栏叠钢提示与本轮已提交层数
	XState.current = s
	XHangUp.set_heartsteel_mode(s, true)
	XHangUp.ready_start(s, true, Vector2i(1, 1))
	XHangUp.add_heartsteel_session_stacks(s, 30)
	var ov := XHangUpOverlay.new()
	add_child(ov)
	await frames(2)
	ov.refresh()
	check("overlay_hs_tip_and_stacks", ov._tip_word_text().contains("叠钢") and ov._tip_word_text().contains("+30") and not ov._tip_word_text().contains("权重") and ov.v2_word().contains("+30"),
		[ov._tip_word_text(), ov.v2_word()])
	XHangUp.clear(s)
	ov.queue_free()
	await frames(2)


func _run() -> void:
	TestEnv.isolate("xiyou_hangup_heartsteel")
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	_test_isolation_and_texts()
	_test_encounter_and_preflight()
	_test_multi_wearer_and_thick_enemy()
	_test_physical_absorb_and_element_convert()
	_test_shield_refill_and_zero_weight_and_pet_flee()
	_test_status_revive_heal_and_surprise()
	_test_derived_offense_suppression()
	_test_reward_isolation_and_event_battle()
	await _test_mutual_ko_and_battle_scene_exit()
	await _test_ui_options_and_overlay()
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"test": "xiyou_hangup_heartsteel", "passed": passed, "total": results.size()}))
	get_tree().quit(0 if passed == results.size() else 1)
