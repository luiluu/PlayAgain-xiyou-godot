extends Node
## T799 圣诞活动 D 卡（XXmasTrial＋XXmasTreeBattle）专项：
## 一、六场表外记录：三档两路敌群、首领照原守层者能力值、不掉不给、名字不带【守层者】（不被漩涡异化／守层识别）、无敌群事件、
##    树顶 5 个隐藏冻枝格、挂树状态定义；
## 二、开战难度快照：简单～天灾按存档难度（越界夹到 2～6）、真洪荒按 8，只换一次倍率；
## 三、挂树：每回合挂一人、不能行动、断枝放人、被驱散补回、被挂的人倒下枝断、古树倒下冻枝全断并判赢、挂满全队机制败北、
##    只剩一人还被挂也算败北、收场清状态；
## 四、流程：原地再战（不回大厅）、换档、输了回满、树根通关数与树顶第三档天灾／洪荒计数、结束事件；
## 五、闸口：活动前／收尾期／开关关掉进不去、启封档查不到记录也进不去、普通战斗不跑挂树也不取随机数。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit


class MockHost:
	extends RefCounted
	var texts: Array = []
	var choices_queue: Array = []
	var battle_results: Array = []
	var battles: Array = []

	func show_text(face: String, idx: int, lines: Array) -> void:
		texts.append({"face": face, "idx": idx, "lines": lines})

	func show_text_with_choices(face: String, idx: int, lines: Array, options: Array, _cancel_type: int) -> int:
		texts.append({"face": face, "idx": idx, "lines": lines, "options": options})
		if choices_queue.is_empty():
			return -1
		return int(choices_queue.pop_front())

	func start_battle(troop_id: int, can_escape: bool, can_lose: bool, _random := false) -> int:
		var r := int(battle_results.pop_front()) if not battle_results.is_empty() else 0
		battles.append({"troop": troop_id, "escape": can_escape, "lose": can_lose})
		if r == 2:
			for a in XState.current.battle_members():
				a.hp = 0.0
				a.add_state(1)
		return r


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1000))


func _state(diff := 6) -> XState:
	var s := XState.new_game_blank()
	XState.current = s
	for id in [1, 2, 3, 4, 5]:
		if not s.party.has(id):
			s.add_actor(id)
	s.init_battle_slots()
	for i in 5:
		s.set_battle_slot(i, [1, 2, 3, 4, 5][i])
	for a in s.members():
		a.recover_all()
	s.difficulty = diff
	return s


func _run() -> void:
	kit = Kit.new("xiyou_xmas_trial")
	XXmas.ENABLED = true
	XXmas.TODAY_OVERRIDE = "2026-12-21"
	XXmasRecords.clear_cache()
	_records()
	_difficulty()
	_hang_basic()
	_hang_wipe()
	_boss_down()
	_plain_battle_untouched()
	_hang_through_immunity()
	await _flow()
	await _gates()
	XXmas.ENABLED = true
	XXmasTrial.ENABLED = true
	XXmas.reset_clock_overrides()
	XXmasRecords.clear_cache()
	XState.current = null
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _records() -> void:
	_state()
	var tbl: Array = XDB.table("Enemies")
	var ok := true
	var detail := []
	for tier in 3:
		var t := XXmas.tier_info(tier)
		var ref: Dictionary = tbl[int(t.ref_enemy)]
		for kind in ["root", "top"]:
			var tr := XDB.rec("Troops", XXmasTrial.troop_id(kind, tier))
			var ms: Array = tr.get("members", [])
			ok = ok and (tr.get("pages", [1]) as Array).is_empty()
			ok = ok and ms.size() == (1 if kind == "root" else 1 + XXmasTrial.BRANCH_SLOTS)
			if ms.is_empty():
				detail.append([kind, tier, "no troop"])
				ok = false
				continue
			var boss := XDB.rec("Enemies", int(ms[0].enemyId))
			var good: bool = (boss.params as Array) == (ref.params as Array).map(func(v): return int(v)) and int(boss.exp) == 0 and int(boss.gold) == 0 \
				and (boss.dropItems as Array).is_empty() and not str(boss.name).contains("守层者") and not str(boss.note).contains("<hp:") \
				and XRiftAlien.class_of(str(boss.name)) == "" and XEnemy.boss_id(int(ms[0].enemyId)) == XEnemy.boss_id(int(t.ref_enemy))
			if not good:
				detail.append([kind, tier, boss.get("name"), boss.get("params"), ref.params])
			ok = ok and good
			if kind == "top":
				var br := XDB.rec("Enemies", int(ms[1].enemyId))
				ok = ok and ms.slice(1).all(func(m): return bool(m.hidden)) and not bool(ms[0].hidden) \
					and (br.actions as Array).is_empty() and float(br.params[0]) == floorf(float(ref.params[0]) * XXmasTrial.BRANCH_HP_RATE)
	_check("six_troops_three_tiers", ok, detail)
	_check("tier_refs_24_27_30", [527, 531, 534] == XXmas.TIERS.map(func(t): return int(t.ref_enemy)))
	var st := XDB.rec("States", XXmas.STATE_TREE_FROZEN)
	_check("hang_state_def", int(st.get("restriction", 0)) == 4 and not bool(st.get("removeByDamage", true)) and int(st.get("autoRemovalTiming", 1)) == 0
		and (st.traits as Array).any(func(x): return int(x.code) == 23 and int(x.dataId) == 2 and float(x.value) == 0.0), st)
	_check("shared_tables_untouched", XDB.table("Troops").size() < 9701 and XDB.table("Enemies").size() < 9701)


func _rates_of(s: XState, kind := "root", tier := 0) -> Array:
	var lg := XBattleLogic.new()
	lg.setup(XXmasTrial.troop_id(kind, tier), s)
	var out: Array = lg.enemies[0]._rates
	lg.end_battle(1)
	return out


func _difficulty() -> void:
	var s := _state(6)
	_check("disaster_rates", _rates_of(s) == XEnemy.difficulty_rates(6))
	s = _state(2)
	_check("easy_rates", _rates_of(s) == XEnemy.difficulty_rates(2))
	s = _state(9)
	_check("odd_difficulty_clamped", _rates_of(s) == XEnemy.difficulty_rates(6))
	s = _state(6)
	s.set_switch(2483, true)
	_check("honghuang_uses_8", _rates_of(s) == XEnemy.difficulty_rates(8))
	var lg := XBattleLogic.new()
	lg.setup(XXmasTrial.troop_id("top", 2), s)
	var ctx := XXmasTrial.context(lg)
	_check("context_snapshot", str(ctx.get("kind")) == "top" and int(ctx.get("tier")) == 2 and int(ctx.get("difficulty")) == 8 and bool(ctx.get("honghuang")), ctx)
	lg.end_battle(1)
	_check("last_context_kept", int(XXmasTrial.last_context.get("tier", -1)) == 2)


func _top(s: XState) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(XXmasTrial.troop_id("top", 0), s)
	return lg


func _hung(lg) -> Array:
	return lg.actors.filter(func(a): return a.state_ids.has(XXmas.STATE_TREE_FROZEN))


func _hang_basic() -> void:
	var s := _state()
	var lg := _top(s)
	_check("branches_hidden_at_start", lg.enemies.slice(1).all(func(e): return e.hidden) and lg.alive(lg.enemies).size() == 1)
	lg.start_turn()
	var logs := lg.take_turn_start_logs()
	var hung := _hung(lg)
	var a = hung[0] if hung.size() == 1 else null
	_check("one_hung_per_turn", hung.size() == 1 and XXmasTreeBattle.bindings(lg).size() == 1 and lg.alive(lg.enemies).size() == 2, hung.size())
	_check("hung_cannot_move", a != null and not lg.can_move(a))
	_check("hang_logs_branch_appears", logs.any(func(l): return l.get("type") == "enemy_change" and l.kind == "appear")
		and logs.any(func(l): return l.get("type") == "battle_text"))
	# 驱散补回
	a.remove_state(XXmas.STATE_TREE_FROZEN)
	XXmasTreeBattle.after_action(lg)
	_check("dispel_reapplied", a.state_ids.has(XXmas.STATE_TREE_FROZEN))
	# 普通治疗：受治疗 ×0
	_check("heal_rate_zero", is_zero_approx(float(a.sparam(2))), a.sparam(2))
	# 断枝放人
	var br = XXmasTreeBattle.bindings(lg).keys()[0]
	br.hp = 0.0
	lg._die(br)
	XXmasTreeBattle.after_action(lg)
	_check("break_branch_releases", not a.state_ids.has(XXmas.STATE_TREE_FROZEN) and XXmasTreeBattle.bindings(lg).is_empty() and lg.can_move(a))
	# 断过的枝能再用
	lg.start_turn()
	lg.take_turn_start_logs()
	_check("branch_slot_reused", _hung(lg).size() == 1 and XXmasTreeBattle.bindings(lg).size() == 1)
	# 被挂的人倒下：枝断
	var b = _hung(lg)[0]
	var br2 = XXmasTreeBattle.bindings(lg).keys()[0]
	b.hp = 0.0
	lg._die(b)
	XXmasTreeBattle.after_action(lg)
	_check("captive_dies_branch_breaks", br2.is_dead() and XXmasTreeBattle.bindings(lg).is_empty())
	lg.end_battle(2)
	_check("end_clears_state", s.members().all(func(x): return not x.state_ids.has(XXmas.STATE_TREE_FROZEN)) and not lg.has_meta(XXmasTreeBattle.META))


func _hang_wipe() -> void:
	var s := _state()
	var lg := _top(s)
	var lost_early := false
	for i in 4:
		lg.start_turn()
		lg.take_turn_start_logs()
		lost_early = lost_early or lg.is_lost()
	_check("four_of_five_not_lost", not lost_early and _hung(lg).size() == 4)
	lg.start_turn()
	lg.take_turn_start_logs()
	_check("all_hung_is_lost", _hung(lg).size() == 5 and lg.is_lost() and lg.alive(lg.actors).size() == 5)
	lg.end_battle(2)
	# 只剩一人还被挂
	s = _state()
	lg = _top(s)
	for a in lg.actors.slice(1):
		a.hp = 0.0
		lg._die(a)
	_check("last_one_free_not_lost", not lg.is_lost())
	lg.start_turn()
	lg.take_turn_start_logs()
	_check("last_one_hung_is_lost", _hung(lg).size() == 1 and lg.is_lost())
	lg.end_battle(2)


func _boss_down() -> void:
	var s := _state()
	var lg := _top(s)
	lg.start_turn()
	lg.take_turn_start_logs()
	lg.start_turn()
	lg.take_turn_start_logs()
	var boss = lg.enemies[0]
	boss.hp = 0.0
	lg._die(boss)
	var logs := XXmasTreeBattle.after_action(lg)
	_check("boss_down_all_branches_break", lg.alive(lg.enemies).is_empty() and lg.is_won() and _hung(lg).is_empty()
		and logs.filter(func(l): return l.get("type") == "collapse").size() == 2)
	lg.end_battle(0)


func _plain_battle_untouched() -> void:
	var s := _state()
	var lg := XBattleLogic.new()
	lg.setup(460, s)
	lg.start_turn()
	lg.take_turn_start_logs()
	_check("plain_no_context", XXmasTrial.context(lg).is_empty() and not lg.has_meta(XXmasTreeBattle.META) and _hung(lg).is_empty() and not lg.is_lost())
	var snap := JSON.stringify(lg.random.snapshot())
	var extra := XXmasTreeBattle.start_turn(lg) + XXmasTreeBattle.after_action(lg)
	_check("plain_hooks_no_rng_no_logs", extra.is_empty() and JSON.stringify(lg.random.snapshot()) == snap)
	lg.end_battle(1)


func _hang_through_immunity() -> void:
	# 角色自己挡状态（这里用加状态的全局锁模拟负面免疫／暴君之类）：挂树照样挂上
	var s := _state()
	var lg := _top(s)
	XBattler._adding_state = true
	lg.start_turn()
	XBattler._adding_state = false
	lg.take_turn_start_logs()
	var h := _hung(lg)
	_check("hang_ignores_immunity", h.size() == 1 and not lg.can_move(h[0]), h.size())
	lg.end_battle(1)


func _flow() -> void:
	var s := _state(6)
	var got := []
	var cb := func(_s, info): got.append(info)
	XXmasTrial.on_trial_end(cb)
	var h := MockHost.new()
	# 树根 → 第一档 → 赢 → 再战 → 输 → 换一档（第三档）→ 赢 → 离开
	h.choices_queue = [0, 0, 0, 1, 2, 2]
	h.battle_results = [0, 2, 0]
	await XXmasTrial.enter(h, s)
	_check("rematch_in_place", h.battles.map(func(b): return int(b.troop)) == [9701, 9701, 9703], h.battles)
	_check("can_lose_and_escape", h.battles.all(func(b): return b.lose and b.escape))
	_check("root_wins_counted", XXmasTrial.root_wins(s) == 2, XXmasTrial.root_wins(s))
	_check("loss_recovers_party", s.battle_members().all(func(a): return a.is_alive() and float(a.hp) == float(a.mhp)))
	_check("entered_flag", bool(XXmas.peek_section(s, "trial", {}).get("entered", false)))
	_check("end_events_fired", got.size() == 3 and got.map(func(i): return int(i.result)) == [0, 2, 0], got)
	# 树顶第三档天灾通关计数
	h = MockHost.new()
	h.choices_queue = [1, 2, 2]
	h.battle_results = [0]
	await XXmasTrial.enter(h, s)
	var tr: Dictionary = XXmas.peek_section(s, "trial", {})
	_check("top3_hard_counted", h.battles.size() == 1 and int(h.battles[0].troop) == 9706 and int(tr.top3_hard) == 1
		and int(tr.top_wins.get("t3", 0)) == 1, tr)
	# 困难难度不算
	var s2 := _state(4)
	h = MockHost.new()
	h.choices_queue = [1, 2, 2]
	h.battle_results = [0]
	await XXmasTrial.enter(h, s2)
	_check("top3_hard_needs_disaster", int(XXmas.peek_section(s2, "trial", {}).get("top3_hard", -1)) == 0)
	XXmasTrial.off_trial_end(cb)


func _gates() -> void:
	var s := _state()
	for d in ["2026-12-19", "2027-01-03", "2027-01-07"]:
		XXmas.TODAY_OVERRIDE = d
		var h := MockHost.new()
		h.choices_queue = [0, 0, 2]
		await XXmasTrial.enter(h, s)
		_check("closed_" + d, h.battles.is_empty())
	XXmas.TODAY_OVERRIDE = "2026-12-24"
	var h2 := MockHost.new()
	h2.choices_queue = [1, 0, 2]
	await XXmasTrial.enter(h2, s)
	_check("open_santa_phase", h2.battles.size() == 1)
	# 开关关
	XXmasTrial.ENABLED = false
	XXmasRecords.clear_cache()
	var h3 := MockHost.new()
	h3.choices_queue = [0, 0, 2]
	await XXmasTrial.enter(h3, s)
	_check("switch_off_closed", h3.battles.is_empty() and XDB.rec("Troops", 9701).is_empty())
	XXmasTrial.ENABLED = true
	XXmasRecords.clear_cache()
	# 启封档
	var tq := Kit.new_game()
	XState.current = tq
	XXmasRecords.clear_cache()
	var h4 := MockHost.new()
	h4.choices_queue = [0, 0, 2]
	await XXmasTrial.enter(h4, tq)
	_check("tianqi_closed", h4.battles.is_empty() and XDB.rec("Troops", 9704).is_empty() and XDB.rec("Enemies", 9704).is_empty()
		and not (tq.flags as Dictionary).has(XXmas.FLAG_KEY))
	XState.current = s
	XXmasRecords.clear_cache()
