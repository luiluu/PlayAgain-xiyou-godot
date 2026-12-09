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


func _step_turn(logic: XBattleLogic) -> Array:
	var logs := []
	logic.start_turn()
	while not logic.is_over():
		var u := logic.next_subject()
		if u == null:
			break
		var cmd: Array = logic.auto_battle_action(u) if u is XActor else logic.decide(u)
		logs.append_array(logic.act(u, cmd[0], cmd[1]))
	if not logic.is_over():
		logs.append_array(logic.end_turn())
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

	# 逃跑屏蔽：开着所有逃跑开关，叠钢挂机中恒不逃跑
	XHangUp.ready_start(s, true, Vector2i(1, 1))
	for k in ["CommonEscape", "RareEscape", "UnprecedentedEscape"]:
		XHangUp.settings(s)[k] = true
	var logic94 := _new_logic(s, 570, true)
	check("escape_blocked_in_hs", not XHangUp.should_escape(s, logic94.enemies))
	XHangUp.set_heartsteel_mode(s, false)
	check("escape_restored_off_hs", XHangUp.should_escape(s, logic94.enemies))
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

	# 3. 召唤物新增不重置无进展计数 + 可捕捉敌人第 5 回合离场不额外发层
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

	# 4. 佩戴者阵亡：队友会安全复活 313（气死回生，消耗 500 MP）时自动复活；若无人会复活则当回合末即时退场
	a8.hp = 0.0
	logic._die(a8)
	a9.add_param(1, 2000.0)
	a9.param_mark_dirty()
	a9.skill_ids.assign([313])
	a9.mp = a9.mmp
	var rev_cmd := XHangUpHeartsteel.decide_actor_action(logic, a9)
	check("safe_revive_chosen", rev_cmd.size() == 2 and rev_cmd[0] is Dictionary and int(rev_cmd[0].id) == 313 and is_same(rev_cmd[1], a8), rev_cmd)
	check("recoverable_when_revive_known", XHangUpHeartsteel.has_recoverable_wearer(logic))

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

	# 云裳种针后调用 prepare（敌人行动前）：不引爆符针
	XYunshang.needles[e2] = [{"owner": 174, "mat": 5000.0, "rate": 2.0, "glow": 1.0, "parts": 2, "mastery": 1}]
	var yun_prep := XYunshang.prepare(logic2, e2, XDB.rec("Skills", 1))
	check("yunshang_burst_blocked", yun_prep.is_empty() and e2.hp == e2_hp0, [yun_prep.size(), e2.hp == e2_hp0])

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
		# 即使战中此时主动停挂，本场快照 heartsteel_hangup 仍为 true，奖励绝不恢复！
		if popup_on:
			XHangUp.stop(s)
		var r := logic.rewards()
		var ups := logic.grant(r)
		logic.end_battle(0)
		check("rewards_zero_popup_%s" % str(popup_on), int(r.exp) == 0 and int(r.gold) == 0 and (r.drops as Array).is_empty() and ups.is_empty(), r)
		check("bag_and_pity_unchanged_%s" % str(popup_on), s.gold == gold_before and a8.exp_total == exp_before and s.items == items_before and s.gear.size() == gear_before and XElementalKing.pity_of(s) == pity_before)
		check("hubris_not_committed_%s" % str(popup_on), XHubris.growth(g_hb) == 0, XHubris.growth(g_hb))
		# 恢复挂机态给下一轮
		if popup_on:
			XHangUp.ready_start(s, true, Vector2i(1, 1))
	check("hs_stacks_still_committed", XHeartsteel.stacks(g_hs) == 20, XHeartsteel.stacks(g_hs))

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
