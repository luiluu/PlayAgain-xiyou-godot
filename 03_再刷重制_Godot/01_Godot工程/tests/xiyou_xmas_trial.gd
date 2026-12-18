extends Node
## T799 圣诞活动 D 卡（XXmasTrial＋XXmasTreeBattle）专项：
## 一、六场表外记录：三档两路敌群、首领照原守层者能力值、不掉不给、名字不带【守层者】（不被漩涡异化／守层识别）、无敌群事件、
##    树顶 5 个隐藏冻枝格、挂树状态定义；
## 二、开战难度快照：简单～天灾按存档难度（越界夹到 2～6）、真洪荒按 8，只换一次倍率；
## 三、挂树：每回合挂一人、不能行动、断枝放人、被驱散补回、被挂的人倒下枝断、古树倒下冻枝全断并判赢、挂满全队机制败北、
##    只剩一人还被挂也算败北、收场清状态；
## 四、流程：原地再战（不回大厅）、换档、输了回满、树根通关数与树顶第三档天灾／洪荒计数、结束事件；
## 五、闸口：活动前／收尾期／开关关掉进不去、启封档查不到记录也进不去、普通战斗不跑挂树也不取随机数。
## 六、R1 返修（小o 复核）：B 卡分路入口 enter_root／enter_top／enter(host, s, branch)（有 B 卡时走真 XXmasLobby._enter_trial）；
##    真流萤飞萤免疫下挂树不被刷新抹掉、不进行动队列；挂树不耗璇的定星、不取世界随机流；被挂时直接回血无效；
##    冻枝不带反击／再生、血量按古树实战最大生命 3%；连续再战每场先跑战后预约（替身＋真地图 busy 中就地跑 1308）；
##    场次快照校验（换档、快照丢失不计；跨日按开战快照计）；普通战收场不碰队伍。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit


class MockHost:
	extends RefCounted
	var texts: Array = []
	var choices_queue: Array = []
	var battle_results: Array = []
	var battles: Array = []
	var drained: Array = []
	var real_logic := false       # 真建一场 XBattleLogic 留快照（开战快照、场次号）
	var swap_save: XState = null  # 打的时候换了档
	var date_after := ""          # 打完时已经跨日
	var no_snapshot := false      # 场景层没留下快照
	var reserve_save: XState = null  # 预约记到哪份档（默认当前档；R2 换档测试记到旧档）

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
		var lg: XBattleLogic = null
		if real_logic:
			lg = XBattleLogic.new()
			lg.setup(troop_id, XState.current)
		if r == 2:
			for a in XState.current.battle_members():
				a.hp = 0.0
				a.add_state(1)
		if date_after != "":
			XXmas.TODAY_OVERRIDE = date_after
		if lg != null:
			lg.end_battle(r)
		if no_snapshot:
			XXmasTrial.last_context = {}
		if swap_save != null:
			XState.current = swap_save
		XBattleScene.reserve_battle_end_event(reserve_save if reserve_save != null else XState.current, r)  # 胜／逃预约 1308（同 BattleScene）
		return r

	func run_reserved_inline(s: XState) -> void:
		drained.append(s.peek_common_event())
		s.clear_common_event()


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
	_t843_guardian_events()
	_t843_zhenqi()
	_hang_basic()
	_hang_wipe()
	_boss_down()
	_plain_battle_untouched()
	_hang_through_immunity()
	await _flow()
	await _gates()
	_r1_branch_entry_static()
	await _r1_entries()
	_r1_liuying()
	_r1_xuan_and_rng()
	_r1_heal_block()
	_r1_branch_traits_hp()
	await _r1_rematch_drain()
	await _r1_snapshot()
	_r1_plain_end_untouched()
	await _r1_real_map_drain()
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
	for diff in [2, 3, 4, 5, 6, 9]:
		var base := XEnemy.difficulty_rates(mini(diff, 6))
		for tier in 3:
			var rates := _rates_of(_state(diff), "root", tier)
			_check("t843_%d_tier%d_hp_multiplier" % [diff, tier], float(rates[0]) > float(base[0]) and rates.slice(1) == base.slice(1), rates)
	s = _state(6)
	s = _state(6)
	s.set_switch(2483, true)
	for kind in ["root", "top"]:
		for tier in 3:
			_check("t843_%s_%d_honghuang_rates" % [kind, tier], _rates_of(s, kind, tier) == XEnemy.difficulty_rates(8))
	var hh := XBattleLogic.new()
	hh.setup(XXmasTrial.troop_id("root", 2), s)
	var hb: XEnemy = hh.enemies[0]
	hb.hp = hb.mhp * 0.25
	var hlogs := hh.run_events()
	_check("t843_honghuang_phase2_rates_unchanged", hlogs.any(func(l): return l.get("kind") == "transform") and hb._rates == XEnemy.difficulty_rates(8), hb._rates)
	hh.end_battle(1)
	var lg := XBattleLogic.new()
	lg.setup(XXmasTrial.troop_id("top", 2), s)
	var ctx := XXmasTrial.context(lg)
	_check("context_snapshot", str(ctx.get("kind")) == "top" and int(ctx.get("tier")) == 2 and int(ctx.get("difficulty")) == 8 and bool(ctx.get("honghuang")), ctx)
	lg.end_battle(1)
	_check("last_context_kept", int(XXmasTrial.last_context.get("tier", -1)) == 2)


func _t843_skill_ids(logs: Array, boss: XEnemy) -> Array:
	return logs.filter(func(l): return l.get("type") == "action" and l.get("user") == boss).map(func(l): return int(l.skill.id))


func _t843_guardian_events() -> void:
	for kind in ["root", "top"]:
		for tier in 3:
			for paid in [true, false]:
				var s := _state()
				s.set_variable(20, 34)
				s.set_variable(842, int(paid))
				for a in s.battle_members():
					a.add_param(0, 1.0e15)
					a.recover_all()
				var lg := XBattleLogic.new()
				lg.setup(XXmasTrial.troop_id(kind, tier), s)
				var boss: XEnemy = lg.enemies[0]
				var tag := "t843_%s_%d_%s" % [kind, tier, paid]
				var opening := [6071]  # 协调 12-18：圣诞场固定当作已交见面礼，不读 842
				_check(tag + "_no_turn_zero_domain", _t843_skill_ids(lg.run_events(), boss).is_empty())
				lg.start_turn()
				var skills := _t843_skill_ids(lg.run_events(), boss)
				_check(tag + "_opening_domain", skills == opening, skills)
				if not paid:
					lg.end_battle(1)
					continue
				lg.turn = 2
				_check(tag + "_quiet_round_two", _t843_skill_ids(lg.run_events(), boss).is_empty())
				for turn in [3, 6]:
					lg.turn = turn - 1
					lg.start_turn()
					skills = _t843_skill_ids(lg.run_events(), boss)
					var want_size := 3 if tier == 2 else 2
					var grows: bool = tier != 2 or (not skills.is_empty() and skills[0] == 6106)
					_check(tag + "_cycle%d" % turn, skills.size() == want_size and grows and skills[-2] in [6101, 6102, 6103, 6104] and skills[-1] == 8111, skills)
					_check(tag + "_cycle%d_once" % turn, _t843_skill_ids(lg.run_events(null, true), boss).is_empty())
				if tier == 2:
					boss.hp = boss.mhp * 0.26
					_check(tag + "_above_threshold", _t843_skill_ids(lg.run_events(), boss).is_empty())
					var br = lg.enemies[1] if kind == "top" else null
					var branch_hp: float = br.mhp if br != null else 0.0
					if br != null:
						br.hp = floorf(branch_hp * 0.5)
					boss.hp = boss.mhp * 0.25
					var logs := lg.run_events()
					skills = _t843_skill_ids(logs, boss)
					var phase2 := XDB.rec("Enemies", boss.enemy_id)
					_check(tag + "_phase2", logs.any(func(l): return l.get("kind") == "transform") and float(phase2.params[0]) == 1.0e15 and skills == [6070, 6105], [boss.enemy_id, skills])
					var want_rate := float(XEnemy.difficulty_rates(XXmasTrial.difficulty_of(s))[0]) * XXmasTrial.NON_HONGHUANG_PHASE2_HP_RATE
					_check(tag + "_phase2_hp_rate", is_equal_approx(float(boss._rates[0]), want_rate), [boss._rates, want_rate])
					_check(tag + "_phase2_no_guardian_rewards", int(phase2.exp) == 0 and int(phase2.gold) == 0 and phase2.dropItems.is_empty() and not str(phase2.name).contains("守层者"))
					if br != null:
						_check(tag + "_branch_unchanged", is_equal_approx(br.mhp, branch_hp) and is_equal_approx(br.hp, floorf(branch_hp * 0.5)), [br.hp, br.mhp, branch_hp])
						var bound_before := XXmasTreeBattle.bindings(lg).size()
						lg.start_turn()
						_check(tag + "_hang_after_transform", XXmasTreeBattle.bindings(lg).size() == bound_before + 1)
					_check(tag + "_phase2_only_once", not lg.run_events().any(func(l): return l.get("kind") == "transform"))
					var b := XZhenqi.battle
					var want_qi := XZhenqi.boss_reward(33, int(b.route.coef))
					var awards := XZhenqi.on_victory(s, lg.alive(lg.actors), lg.enemies)
					_check(tag + "_ordinary_boss_qi_after_transform", want_qi > 0 and not awards.is_empty() and awards.all(func(row): return row[1] == want_qi and not row[2]), awards)
				_check(tag + "_no_skipped_commands", lg.troop_event_skipped.is_empty(), lg.troop_event_skipped)
				lg.end_battle(1)


func _t843_zhenqi() -> void:
	for kind in ["root", "top"]:
		for tier in 3:
			var s := _state()
			s.set_variable(20, 34)
			var lg := XBattleLogic.new()
			lg.setup(XXmasTrial.troop_id(kind, tier), s)
			var b := XZhenqi.battle
			var floor_n: int = [24, 27, 30][tier]
			_check("t843_%s_%d_zhenqi" % [kind, tier], int(b.floor) == floor_n and int(b.guardianFloor) == 0 and int(b.standInFloor) == 0 and is_equal_approx(float(b.comp), XZhenqi.comp_for(b.route.key, floor_n)), b)
			lg.end_battle(1)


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
	h.real_logic = true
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
	h.real_logic = true
	await XXmasTrial.enter(h, s)
	var tr: Dictionary = XXmas.peek_section(s, "trial", {})
	_check("top3_hard_counted", h.battles.size() == 1 and int(h.battles[0].troop) == 9706 and int(tr.top3_hard) == 1
		and int(tr.top_wins.get("t3", 0)) == 1, tr)
	# 困难难度不算
	var s2 := _state(4)
	h = MockHost.new()
	h.choices_queue = [1, 2, 2]
	h.battle_results = [0]
	h.real_logic = true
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


# ==== R1 返修 ====

const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"


func _arity(name: String) -> int:
	for m in (XXmasTrial as Script).get_script_method_list():
		if str(m.name) == name:
			return (m.args as Array).size()
	return -1


func _r1_branch_entry_static() -> void:
	_check("r1_entry_methods", _arity("enter_root") == 2 and _arity("enter_top") == 2 and _arity("enter") == 3,
		[_arity("enter_root"), _arity("enter_top"), _arity("enter")])


func _lobby_script() -> Script:
	for c in ProjectSettings.get_global_class_list():
		if str(c["class"]) == "XXmasLobby":
			return load(str(c.path))
	return null


func _r1_entries() -> void:
	var s := _state(6)
	XXmas.TODAY_OVERRIDE = "2026-12-21"
	# B 卡已选分路：直接进选档（只问档，不再问树根／树顶）
	for want in [["root", 9701], ["top", 9704]]:
		for how in ["named", "unified"]:
			var h := MockHost.new()
			h.real_logic = true
			h.choices_queue = [0, 2]  # 第一档 → 打完离开
			if how == "named":
				if want[0] == "root":
					await XXmasTrial.enter_root(h, s)
				else:
					await XXmasTrial.enter_top(h, s)
			else:
				await XXmasTrial.enter(h, s, want[0])
			_check("r1_entry_%s_%s" % [want[0], how], h.battles.size() == 1 and int(h.battles[0].troop) == int(want[1])
				and h.texts.size() == 2, h.battles)
	# 有 B 卡时：真大厅分路回调（XXmasLobby._enter_trial）两路首战＋再战
	var lobby := _lobby_script()
	if lobby == null:
		print("SKIP r1_lobby_real：本分支没有 B 卡 XXmasLobby（合并 T797 后自动跑）")
		return
	for want in [["root", 9701], ["top", 9704]]:
		var h := MockHost.new()
		h.real_logic = true
		h.choices_queue = [0, 0, 2]  # 第一档 → 再战一场 → 离开
		h.battle_results = [0, 1]
		await lobby.call("_enter_trial", h, s, want[0])
		_check("r1_lobby_real_" + want[0], h.battles.map(func(b): return int(b.troop)) == [want[1], want[1]] and h.drained == [1308, 1308], h.battles)


func _liuying_state() -> XState:
	var s := XState.new_game_blank()
	XState.current = s
	s.set_switch(2494, true)
	XLiuying.recruit(s)
	for id in [XLiuying.ACTOR, 1, 2]:
		if not s.party.has(id):
			s.add_actor(id)
	s.init_battle_slots()
	for i in 3:
		s.set_battle_slot(i, [XLiuying.ACTOR, 1, 2][i])
	for a in s.members():
		a.recover_all()
	s.difficulty = 6
	var ly = s.actor(XLiuying.ACTOR)
	if not ly.skill_ids.has(XLiuying.FEI_YING):
		ly.learn_skill(XLiuying.FEI_YING)
	return s


func _r1_liuying() -> void:
	var s := _liuying_state()
	var lg := _top(s)
	XLiuying.start_battle(lg)  # 同 BattleManager.startBattle 包装：学了飞萤给负面免疫
	var ly = null
	for a in lg.actors:
		if XLiuying.own(a):
			ly = a
	_check("r1_liuying_immune_at_start", ly != null and ly.state_ids.has(XLiuying.IMMUNE))
	if ly == null:
		lg.end_battle(1)
		return
	var guard := 0
	while not XXmasTreeBattle.is_hung(lg, ly) and guard < 3:
		lg.start_turn()
		lg.take_turn_start_logs()
		guard += 1
	var hung_turn_order_ok: bool = not lg.current_order.has(ly) and not lg.next_order.has(ly)
	lg._refresh_battler(ly)  # 再刷新一次（飞萤免疫的 after_refresh）
	_check("r1_liuying_hung_kept_after_refresh", XXmasTreeBattle.is_hung(lg, ly) and ly.state_ids.has(XXmas.STATE_TREE_FROZEN)
		and ly.state_ids.has(XLiuying.IMMUNE) and not lg.can_move(ly), ly.state_ids)
	_check("r1_liuying_not_in_action_queue", hung_turn_order_ok)
	# 挂着的流萤＋另外两人挂满才输；别人没挂满时不输
	_check("r1_liuying_loss_consistent", lg.is_lost() == lg.alive(lg.actors).all(func(a): return XXmasTreeBattle.is_hung(lg, a) and a.state_ids.has(XXmas.STATE_TREE_FROZEN)))
	lg.end_battle(1)
	_check("r1_liuying_end_clean", not ly.state_ids.has(XXmas.STATE_TREE_FROZEN) and not ly.has_meta(XXmasTreeBattle.HUNG_META))


func _r1_xuan_and_rng() -> void:
	var s := _state()
	s.set_switch(2494, true)
	if not s.party.has(XXuanBattle.XUAN):
		s.add_actor(XXuanBattle.XUAN)
	s.set_battle_slot(4, XXuanBattle.XUAN)
	s.actor(XXuanBattle.XUAN).recover_all()
	var lg := _top(s)
	var a = lg.actors[0]
	_check("r1_xuan_in_battle", not XXuanBattle.data.is_empty() and XXuanBattle.xuan() != null and not XXuanBattle.is_xuan(a),
		[XXuanBattle.data.is_empty(), XXuanBattle.xuan() != null, s.battle_members().map(func(x): return x.actor_id), lg.actors.map(func(x): return x.actor_id)])
	# 定星：拦截器那层登记了也不耗（挂树不进普通加状态）
	var had_xuan := not XXuanBattle.data.is_empty()
	if had_xuan:
		XXuanBattle.data.dingxing[int(a.actor_id)] = {"until": 999, "numeric": false}
	var w0 := JSON.stringify(s.world_random().snapshot()) if s.world_random().has_method("snapshot") else ""
	var r0 := JSON.stringify(lg.random.snapshot())
	XXmasTreeBattle._hang_state(lg, a)
	var w1 := JSON.stringify(s.world_random().snapshot()) if s.world_random().has_method("snapshot") else ""
	_check("r1_hang_no_world_rng", w0 == w1 and JSON.stringify(lg.random.snapshot()) == r0 and int(a.state_turns.get(XXmas.STATE_TREE_FROZEN, 0)) == 1)
	if had_xuan:
		_check("r1_hang_keeps_dingxing", XXuanBattle.data.dingxing.has(int(a.actor_id)) and a.state_ids.has(XXmas.STATE_TREE_FROZEN))
	lg.end_battle(1)


func _r1_heal_block() -> void:
	var s := _state()
	var lg := _top(s)
	lg.start_turn()
	lg.take_turn_start_logs()
	var a = _hung(lg)[0]
	a.hp = floorf(a.mhp * 0.5)
	var hp0: float = a.hp
	lg.gain_hp(a, 100.0)
	_check("r1_hung_no_direct_heal", a.hp == hp0, [hp0, a.hp])
	lg.gain_hp(a, -10.0)
	_check("r1_hung_still_takes_loss", a.hp == hp0 - 10.0, a.hp)
	var br = XXmasTreeBattle.bindings(lg).keys()[0]
	br.hp = 0.0
	lg._die(br)
	XXmasTreeBattle.after_action(lg)
	var hp1: float = a.hp
	lg.gain_hp(a, 100.0)
	_check("r1_released_heals_again", a.hp == hp1 + 100.0, [hp1, a.hp])
	lg.end_battle(1)


func _r1_branch_traits_hp() -> void:
	var s := _state(6)
	var bad := []
	for tier in 3:
		var br := XDB.rec("Enemies", int(XXmas.TOP_BRANCH_IDS[tier]))
		for t in br.get("traits", []):
			if not (int(t.code) == 11 or (int(t.code) == 21 and int(t.dataId) in [3, 5])):
				bad.append([tier, t])
		var lg := XBattleLogic.new()
		lg.setup(XXmasTrial.troop_id("top", tier), s)
		var boss = lg.enemies[0]
		var want := floorf(float(boss.mhp) * XXmasTrial.BRANCH_HP_RATE)
		for e in lg.enemies.slice(1):
			if float(e.mhp) != want or float(e.hp) != want or not is_zero_approx(e.xparam(6)) or not is_zero_approx(e.xparam(7)):
				bad.append([tier, e.mhp, want, e.xparam(6), e.xparam(7)])
		lg.end_battle(1)
	_check("r1_branch_no_counter_regen_hp3pct", bad.is_empty(), bad)


func _r1_rematch_drain() -> void:
	var s := _state(6)
	s.clear_common_event()
	var h := MockHost.new()
	h.real_logic = true
	h.choices_queue = [0, 0, 0, 0, 2]  # 树根 → 第一档 → 再战 → 再战 → 离开
	h.battle_results = [0, 1, 0]
	await XXmasTrial.enter(h, s)
	_check("r1_rematch_drains_each", h.battles.size() == 3 and h.drained == [1308, 1308, 1308] and s.peek_common_event() <= 0, h.drained)


func _r1_snapshot() -> void:
	var s := _state(6)
	var got := []
	var cb := func(_s, info): got.append(info)
	XXmasTrial.on_trial_end(cb)
	# 快照丢了：不计、不发
	var w0 := XXmasTrial.root_wins(s)
	var h := MockHost.new()
	h.real_logic = true
	h.no_snapshot = true
	h.choices_queue = [0, 0]
	h.battle_results = [0]
	await XXmasTrial.enter(h, s)
	_check("r1_no_snapshot_not_counted", XXmasTrial.root_wins(s) == w0 and got.is_empty())
	# 替身不建战斗（没有本场快照）：同样不计
	h = MockHost.new()
	h.choices_queue = [0, 0]
	h.battle_results = [0]
	await XXmasTrial.enter(h, s)
	_check("r1_fake_battle_not_counted", XXmasTrial.root_wins(s) == w0 and got.is_empty())
	# 打的时候换了档：不计、不发，也不接着开
	var other := _state(6)
	XState.current = s
	h = MockHost.new()
	h.real_logic = true
	h.swap_save = other
	h.reserve_save = s
	s.clear_common_event()
	h.choices_queue = [0, 0, 0]
	h.battle_results = [0, 0]
	await XXmasTrial.enter(h, s)
	_check("r1_swapped_save_not_counted", h.battles.size() == 1 and XXmasTrial.root_wins(s) == w0 and got.is_empty())
	# R2：换了档，旧档预约不在原地跑（不清、不进新档）
	_check("r2_swapped_save_reserve_untouched", h.drained.is_empty() and s.peek_common_event() == 1308, [h.drained, s.peek_common_event()])
	s.clear_common_event()
	XState.current = s
	# 跨日（01-02 开打、01-03 收场）：按开战快照计
	XXmas.TODAY_OVERRIDE = "2027-01-02"
	h = MockHost.new()
	h.real_logic = true
	h.date_after = "2027-01-03"
	h.choices_queue = [0, 0, 0]
	h.battle_results = [0]
	await XXmasTrial.enter(h, s)
	_check("r1_cross_date_counted_by_snapshot", XXmasTrial.root_wins(s) == w0 + 1 and got.size() == 1 and str(got[0].date) == "2027-01-02"
		and h.battles.size() == 1, got)
	XXmas.TODAY_OVERRIDE = "2026-12-21"
	XXmasTrial.off_trial_end(cb)


func _r1_plain_end_untouched() -> void:
	# 西游普通战 → 启封普通战 → 西游：没有挂树账时收场不碰队伍（残留状态原样）
	var s := _state()
	var lg := XBattleLogic.new()
	lg.setup(460, s)
	var a = s.members()[0]
	a.add_new_state(XXmas.STATE_TREE_FROZEN)
	XXmasTreeBattle.end(lg)
	var ok1: bool = a.state_ids.has(XXmas.STATE_TREE_FROZEN)
	a.remove_state(XXmas.STATE_TREE_FROZEN)
	lg.end_battle(1)
	var tq := Kit.new_game()
	XState.current = tq
	var lg2 := XBattleLogic.new()
	lg2.setup(1, tq)
	var ok2: bool = not lg2.has_meta(XXmasTreeBattle.META) and not lg2.has_meta(XXmasTrial.META)
	lg2.end_battle(1)
	XState.current = s
	var lg3 := XBattleLogic.new()
	lg3.setup(460, s)
	var ok3: bool = not lg3.has_meta(XXmasTreeBattle.META) and s.members().all(func(x): return not x.has_meta(XXmasTreeBattle.HUNG_META))
	lg3.end_battle(1)
	_check("r1_plain_end_short_circuit", ok1 and ok2 and ok3, [ok1, ok2, ok3])


func _r1_real_map_drain() -> void:
	# 真地图：大厅事件还占着 busy 时，原地再战的战后预约就地跑掉（CE1308 清 1204 等）
	XMessageBox.auto = true
	var s := XState.new_game(3, 1, [8, 9, 10])
	s.map_id = 5
	s.x = 11
	s.y = 13
	get_tree().change_scene_to_file(MAP_SCENE)
	var n := 0
	while n < 3000 and not (get_tree().current_scene is XMapScene and get_tree().current_scene.player != null and not get_tree().current_scene.busy):
		await get_tree().process_frame
		n += 1
	var map = get_tree().current_scene
	if not map is XMapScene:
		_check("r1_real_map_drain", false, "map not loaded")
		XMessageBox.auto = false
		return
	map._set_busy(true)
	for i in 2:
		s.set_variable(1204, 77)
		XBattleScene.reserve_battle_end_event(s, 0 if i == 0 else 1)
		map.run_reserved_common_event(s)  # busy 中：地图不消费
		var held: bool = s.peek_common_event() == 1308
		await XXmasTrial._drain_reserved(map, s)
		_check("r1_real_map_drain_%d" % i, held and s.peek_common_event() <= 0 and int(s.variable(1204)) == 0 and map.busy, [held, s.peek_common_event(), s.variable(1204)])
	# R2：西游档预约 1308 后切进启封档，原地清理不动两份档（旧档预约留着、两档 1204 都不变）
	s.set_variable(1204, 77)
	XBattleScene.reserve_battle_end_event(s, 0)
	var q := XState.new_game_blank(true)
	q.set_variable(1204, 88)
	XState.current = q
	await XXmasTrial._drain_reserved(map, s)
	_check("r2_cross_save_drain_untouched", s.peek_common_event() == 1308 and int(s.variable(1204)) == 77 and int(q.variable(1204)) == 88 and q.peek_common_event() <= 0,
		[s.peek_common_event(), s.variable(1204), q.variable(1204), q.peek_common_event()])
	XState.current = s
	await XXmasTrial._drain_reserved(map, s)  # 切回同档：照旧清
	_check("r2_same_save_drains_again", s.peek_common_event() <= 0 and int(s.variable(1204)) == 0, [s.peek_common_event(), s.variable(1204)])
	map._set_busy(false)
	XMessageBox.auto = false
	map.set_process(false)
	map.set_physics_process(false)
	map.queue_free()
	await get_tree().process_frame
