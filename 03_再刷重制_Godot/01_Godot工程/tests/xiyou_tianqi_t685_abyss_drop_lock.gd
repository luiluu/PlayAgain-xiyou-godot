extends Node
## T685：天启篇深渊附加掉落（黑龙进阶石 2903、萨姆残核 3062）在开启掉落动画（MOG_TrPopUpBattle_Key=true）
## 触发 drop_lock 时，结算画面显示与实际入包必须一致、不重复发；西游档零改动。
## 覆盖：动画开和关、仅 2903 / 仅 3062 / 双方同时、不同天启难度、背包满、自动战斗（场内自动与挂机）、真气幻化及西游档对照。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DROP_ORB_SEED := 534  # 对 584:1:180 与 150:1:180 首抽均命中（drop_hash < 0.04），保证倒下稳定触发 drop_lock=true
var checks := 0
var failures: Array = []


class FixedStream extends XRandomStream:
	var value := 0.0
	var by_reason := {}
	func _take(kind: String, reason: String, _event_key: String):
		draws += 1
		if kind != "float":
			return 2147483648
		return float(by_reason[reason]) if by_reason.has(reason) else value


func _check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		print("FAIL ", tag, " ", JSON.stringify(detail).left(400))


func _ready() -> void:
	_run.call_deferred()


func _make_logic(s: XState, troop_id: int, roll: float, seed_hex: String, by_reason := {}) -> XBattleLogic:
	var rand := XBattleRandom.create(seed_hex)
	var fixed := FixedStream.new()
	fixed.domain = "reward"
	fixed.value = roll
	fixed.by_reason = by_reason
	rand.reward = fixed
	var logic := XBattleLogic.new()
	logic.setup(troop_id, s, rand)
	return logic


func _kill_all(logic: XBattleLogic) -> void:
	for e in logic.enemies:
		e.hp = 0.0
		if not e.state_ids.has(1):
			e.add_new_state(1)


func _grouped_count(drops: Array, kind: int, id: int) -> int:
	var total := 0
	for g in XVictoryScreen.grouped_drops(drops):
		if int(g.kind) == kind and int(g.id) == id:
			total += int(g.count)
	return total


func _generic_gear_count(drops: Array) -> int:
	return drops.filter(func(d): return d.get("generic", false) and [2, 3].has(int(d.get("kind", 0)))).size()


func _run_auto_battle_case(tag: String, difficulty: String, popup_on: bool, hangup_on: bool, drop_shield: bool, seed_hex: String) -> void:
	XConfig.set_flag("MOG_TrPopUpBattle_Key", popup_on)
	var s := Kit.new_game(difficulty, "war", DROP_ORB_SEED)
	s.map_id = 37
	XState.current = s
	if hangup_on:
		XHangUp.ready_start(s, true, Vector2i.ZERO)
		XHangUp.settings(s).DropShield = drop_shield
	var lg := _make_logic(s, 470, 0.0, seed_hex)
	lg.auto = true
	for a in lg.actors:
		a.add_param(2, 9999999)
		a.add_param(6, 9999999)
		a.recover_all()
	for e in lg.enemies:
		e.hp = 1.0
	var item180_0 := s.item_count(180)
	var stone0 := s.item_count(XMira.ABYSS_STONE)
	var core0 := s.item_count(XLiuying.CORE_ITEM)
	var gear0 := s.gear.size()
	var actor_decided := false
	for _round in range(6):
		if lg.enemies.all(func(e): return e.hidden or e.is_dead()):
			break
		lg.start_turn()
		var steps := 0
		while steps < 50:
			var u := lg.next_subject()
			if u == null:
				break
			steps += 1
			var cmd := lg.decide(u)
			if u is XActor and not cmd.is_empty() and cmd[0] != null:
				actor_decided = true
			lg.act(u, cmd[0], cmd[1])
			lg.resolve_collapses()
			if lg.enemies.all(func(e): return e.hidden or e.is_dead()):
				break
		if lg.enemies.all(func(e): return e.hidden or e.is_dead()):
			break
		lg.end_turn()
	var all_dead := lg.enemies.all(func(e): return e.hidden or e.is_dead())
	_check(tag + "_auto_killed", all_dead and actor_decided, [all_dead, actor_decided])
	_check(tag + "_lock_state", lg.drop_lock == popup_on and s.item_count(180) == item180_0 + (1 if popup_on else 0), [lg.drop_lock, s.item_count(180), item180_0])
	_check(tag + "_not_early_granted", s.item_count(XMira.ABYSS_STONE) == stone0 and s.item_count(XLiuying.CORE_ITEM) == core0)
	var r := lg.rewards()
	var shown_stone := _grouped_count(r.drops, 1, XMira.ABYSS_STONE)
	var shown_core := _grouped_count(r.drops, 1, XLiuying.CORE_ITEM)
	var shown_180 := _grouped_count(r.drops, 1, 180)
	_check(tag + "_shown", shown_stone == 1 and shown_core >= 1 and shown_180 == 1, [shown_stone, shown_core, shown_180])
	lg.grant(r)
	lg.grant(r)  # 幂等验证
	_check(tag + "_stone_eq_shown", s.item_count(XMira.ABYSS_STONE) - stone0 == shown_stone, [s.item_count(XMira.ABYSS_STONE), stone0, shown_stone])
	_check(tag + "_core_eq_shown", s.item_count(XLiuying.CORE_ITEM) - core0 == shown_core, [s.item_count(XLiuying.CORE_ITEM), core0, shown_core])
	_check(tag + "_no_double_normal", s.item_count(180) - item180_0 == shown_180, [s.item_count(180), item180_0, shown_180])
	var gen_gear := _generic_gear_count(r.drops)
	_check(tag + "_generic_gear_ok", s.gear.size() - gear0 >= gen_gear, [s.gear.size() - gear0, gen_gear])
	lg.end_battle(0)
	if hangup_on:
		XHangUp.clear(s)


func _run() -> void:
	var kit := Kit.new("xiyou_tianqi_t685_abyss_drop_lock")
	var orig_popup := XConfig.flag("MOG_TrPopUpBattle_Key")
	var orig_core_drop := XLiuying.CORE_DROP
	XLiuying.CORE_DROP = true

	# 1. 天启篇 + 开启掉落动画（drop_lock=true）+ 地图 37 敌群 470：
	#    同时命中 2903 与 3062，倒下时发 180 并置 drop_lock=true；结算显示与入包一致，不重发，幂等。
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var s1 := Kit.new_game("xunchang", "war", DROP_ORB_SEED)
	s1.map_id = 37
	XState.current = s1
	var lg1 := _make_logic(s1, 470, 0.0, "0000000000006851")
	_check("tq_lock_advance_on", lg1.advance_loot_on_collapse, lg1.advance_loot_on_collapse)
	var s1_180 := s1.item_count(180)
	var s1_stone := s1.item_count(XMira.ABYSS_STONE)
	var s1_core := s1.item_count(XLiuying.CORE_ITEM)
	var s1_gear := s1.gear.size()
	_kill_all(lg1)
	lg1.resolve_collapses()
	_check("tq_lock_set_on_collapse", lg1.drop_lock and s1.item_count(180) == s1_180 + 1, [lg1.drop_lock, s1.item_count(180), s1_180])
	_check("tq_lock_not_before_grant", s1.item_count(XMira.ABYSS_STONE) == s1_stone and s1.item_count(XLiuying.CORE_ITEM) == s1_core)
	var r1 := lg1.rewards()
	var shown_stone1 := _grouped_count(r1.drops, 1, XMira.ABYSS_STONE)
	var shown_core1 := _grouped_count(r1.drops, 1, XLiuying.CORE_ITEM)
	var gen_gear1 := _generic_gear_count(r1.drops)
	_check("tq_lock_shown", shown_stone1 == 1 and shown_core1 >= 1, [shown_stone1, shown_core1])
	lg1.grant(r1)
	_check("tq_lock_stone_eq_shown", s1.item_count(XMira.ABYSS_STONE) - s1_stone == shown_stone1, [s1.item_count(XMira.ABYSS_STONE), s1_stone, shown_stone1])
	_check("tq_lock_core_eq_shown", s1.item_count(XLiuying.CORE_ITEM) - s1_core == shown_core1, [s1.item_count(XLiuying.CORE_ITEM), s1_core, shown_core1])
	_check("tq_lock_no_double_normal", s1.item_count(180) == s1_180 + 1, [s1.item_count(180), s1_180])
	_check("tq_lock_generic_gear_granted", s1.gear.size() - s1_gear >= gen_gear1, [s1.gear.size() - s1_gear, gen_gear1])
	lg1.grant(r1)  # 幂等：再调不重复发
	_check("tq_lock_grant_idempotent", s1.item_count(XMira.ABYSS_STONE) == s1_stone + shown_stone1 and s1.item_count(XLiuying.CORE_ITEM) == s1_core + shown_core1 and s1.item_count(180) == s1_180 + 1)
	lg1.end_battle(0)

	# 1b. 天启篇 + 开掉落动画：只中 2903（敌群 145 不带残核）与只中 3062（by_reason 单独命中残核）
	var s1b := Kit.new_game("xunchang", "war", DROP_ORB_SEED)
	s1b.map_id = 37
	XState.current = s1b
	var lg1b := _make_logic(s1b, 145, 0.0, "0000000000006852")
	_kill_all(lg1b)
	lg1b.resolve_collapses()
	var r1b := lg1b.rewards()
	lg1b.grant(r1b)
	_check("tq_lock_mira_only", lg1b.drop_lock and _grouped_count(r1b.drops, 1, XMira.ABYSS_STONE) == 1 and _grouped_count(r1b.drops, 1, XLiuying.CORE_ITEM) == 0 and s1b.item_count(XMira.ABYSS_STONE) == 1 and s1b.item_count(XLiuying.CORE_ITEM) == 0, [lg1b.drop_lock, s1b.item_count(XMira.ABYSS_STONE), s1b.item_count(XLiuying.CORE_ITEM)])
	lg1b.end_battle(0)

	var s1c := Kit.new_game("xunchang", "war", DROP_ORB_SEED)
	s1c.map_id = 37
	XState.current = s1c
	var lg1c := _make_logic(s1c, 470, 0.0, "0000000000006853", {"mira_abyss_stone": 0.5, "liuying_core": 0.0})
	_kill_all(lg1c)
	lg1c.resolve_collapses()
	var r1c := lg1c.rewards()
	lg1c.grant(r1c)
	var sc1c := _grouped_count(r1c.drops, 1, XLiuying.CORE_ITEM)
	_check("tq_lock_core_only", lg1c.drop_lock and _grouped_count(r1c.drops, 1, XMira.ABYSS_STONE) == 0 and sc1c >= 1 and s1c.item_count(XMira.ABYSS_STONE) == 0 and s1c.item_count(XLiuying.CORE_ITEM) == sc1c, [lg1c.drop_lock, sc1c, s1c.item_count(XLiuying.CORE_ITEM)])
	lg1c.end_battle(0)

	# 2. 天启篇 + 关闭掉落动画（drop_lock=false）：显示与入包一致，不双倍发
	XConfig.set_flag("MOG_TrPopUpBattle_Key", false)
	var s2 := Kit.new_game("xunchang", "war", DROP_ORB_SEED)
	s2.map_id = 37
	XState.current = s2
	var lg2 := _make_logic(s2, 470, 0.0, "0000000000006854")
	_check("tq_unlock_advance_off", not lg2.advance_loot_on_collapse, lg2.advance_loot_on_collapse)
	var s2_180 := s2.item_count(180)
	_kill_all(lg2)
	lg2.resolve_collapses()
	_check("tq_unlock_not_locked", not lg2.drop_lock and s2.item_count(180) == s2_180, [lg2.drop_lock, s2.item_count(180)])
	var r2 := lg2.rewards()
	var shown_stone2 := _grouped_count(r2.drops, 1, XMira.ABYSS_STONE)
	var shown_core2 := _grouped_count(r2.drops, 1, XLiuying.CORE_ITEM)
	_check("tq_unlock_shown", shown_stone2 == 1 and shown_core2 >= 1, [shown_stone2, shown_core2])
	lg2.grant(r2)
	lg2.grant(r2)
	_check("tq_unlock_gained_once", s2.item_count(XMira.ABYSS_STONE) == shown_stone2 and s2.item_count(XLiuying.CORE_ITEM) == shown_core2 and s2.item_count(180) == s2_180 + 1, [s2.item_count(XMira.ABYSS_STONE), s2.item_count(XLiuying.CORE_ITEM), s2.item_count(180)])
	lg2.end_battle(0)

	# 3. 证道路线（6% 残核掉率）vs 寻常路线（3%）：roll=0.04 在 drop_lock=true 下证道显示并入包、寻常未中不显示也不发
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var szd := Kit.new_game("zhengdao", "war", DROP_ORB_SEED)
	szd.map_id = 37
	XState.current = szd
	var lgzd := _make_logic(szd, 470, 0.0, "0000000000006855", {"mira_abyss_stone": 0.5, "liuying_core": 0.04})
	_kill_all(lgzd)
	lgzd.resolve_collapses()
	var rzd := lgzd.rewards()
	lgzd.grant(rzd)
	var czd := _grouped_count(rzd.drops, 1, XLiuying.CORE_ITEM)
	_check("tq_zhengdao_6pct_lock", lgzd.drop_lock and czd >= 1 and szd.item_count(XLiuying.CORE_ITEM) == czd, [lgzd.drop_lock, czd, szd.item_count(XLiuying.CORE_ITEM)])
	lgzd.end_battle(0)

	var sxc := Kit.new_game("xunchang", "war", DROP_ORB_SEED)
	sxc.map_id = 37
	XState.current = sxc
	var lgxc := _make_logic(sxc, 470, 0.0, "0000000000006856", {"mira_abyss_stone": 0.5, "liuying_core": 0.04})
	_kill_all(lgxc)
	lgxc.resolve_collapses()
	var rxc := lgxc.rewards()
	lgxc.grant(rxc)
	_check("tq_xunchang_3pct_miss", lgxc.drop_lock and _grouped_count(rxc.drops, 1, XLiuying.CORE_ITEM) == 0 and sxc.item_count(XLiuying.CORE_ITEM) == 0)
	lgxc.end_battle(0)

	# 4. 背包满（2903 上限 9999、3062 上限 999）：动画开／动画关／差 1 满均不报错、不溢出，其余掉落正常入包
	var max_stone := XState.item_max(XMira.ABYSS_STONE)
	var max_core := XState.item_max(XLiuying.CORE_ITEM)
	_check("tq_item_max_expected", max_stone == 9999 and max_core == 999, [max_stone, max_core])
	for popup in [true, false]:
		XConfig.set_flag("MOG_TrPopUpBattle_Key", popup)
		var sf := Kit.new_game("xunchang", "war", DROP_ORB_SEED)
		sf.map_id = 37
		XState.current = sf
		sf.items[XMira.ABYSS_STONE] = max_stone
		sf.items[XLiuying.CORE_ITEM] = max_core
		var sf_180 := sf.item_count(180)
		var sf_gear := sf.gear.size()
		var lgf := _make_logic(sf, 470, 0.0, "0000000000006857")
		_kill_all(lgf)
		lgf.resolve_collapses()
		var rf := lgf.rewards()
		var gen_f := _generic_gear_count(rf.drops)
		lgf.grant(rf)
		lgf.grant(rf)
		var tag_f := "tq_bag_full_" + ("lock" if popup else "unlock")
		_check(tag_f + "_capped", sf.item_count(XMira.ABYSS_STONE) == max_stone and sf.item_count(XLiuying.CORE_ITEM) == max_core, [sf.item_count(XMira.ABYSS_STONE), sf.item_count(XLiuying.CORE_ITEM)])
		_check(tag_f + "_other_drops", lgf.drop_lock == popup and sf.item_count(180) == sf_180 + 1 and sf.gear.size() - sf_gear >= gen_f, [lgf.drop_lock, sf.item_count(180), sf.gear.size() - sf_gear, gen_f])
		lgf.end_battle(0)

	# 差 1 满：入包恰好夹到上限，不再超
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var sf1 := Kit.new_game("xunchang", "war", DROP_ORB_SEED)
	sf1.map_id = 37
	XState.current = sf1
	sf1.items[XMira.ABYSS_STONE] = max_stone - 1
	sf1.items[XLiuying.CORE_ITEM] = max_core - 1
	var lgf1 := _make_logic(sf1, 470, 0.0, "0000000000006858")
	_kill_all(lgf1)
	lgf1.resolve_collapses()
	var rf1 := lgf1.rewards()
	lgf1.grant(rf1)
	_check("tq_bag_near_full_reaches_cap", lgf1.drop_lock and sf1.item_count(XMira.ABYSS_STONE) == max_stone and sf1.item_count(XLiuying.CORE_ITEM) == max_core)
	lgf1.end_battle(0)

	# 5. 自动战斗（场内 auto=true 与挂机 XHangUp，覆盖动画开／关与挂机屏蔽掉落）
	_run_auto_battle_case("tq_auto_lock", "xunchang", true, false, false, "0000000000006859")
	_run_auto_battle_case("tq_auto_unlock", "xunchang", false, false, false, "000000000000685a")
	_run_auto_battle_case("tq_hangup_shield_lock", "xunchang", true, true, true, "000000000000685b")
	_run_auto_battle_case("tq_hangup_unlock", "xunchang", false, true, false, "000000000000685c")

	# 6. 真气幻化之战（zq_trial_loot=true）：清掉落，不显示也不发 2903／3062
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var st := Kit.new_game("xunchang", "war", DROP_ORB_SEED)
	st.map_id = 37
	XState.current = st
	var lgt := _make_logic(st, 470, 0.0, "000000000000685d")
	for e in lgt.enemies:
		e.zq_trial_loot = true
	_kill_all(lgt)
	lgt.drop_lock = true
	var rt := lgt.rewards()
	lgt.grant(rt)
	_check("tq_trial_loot_empty", (rt.drops as Array).is_empty() and st.item_count(XMira.ABYSS_STONE) == 0 and st.item_count(XLiuying.CORE_ITEM) == 0)
	lgt.end_battle(0)

	# 7. 西游档零改动对照（开／关掉落动画，显示与入包一致，不重复发）
	for popup in [true, false]:
		XConfig.set_flag("MOG_TrPopUpBattle_Key", popup)
		var sx := XState.new_game(2, 1, [8])
		sx.map_id = 37
		XState.current = sx
		var lgx := _make_logic(sx, 470, 0.0, "000000000000685e")
		_kill_all(lgx)
		lgx.resolve_collapses()
		var rx := lgx.rewards()
		var xs := _grouped_count(rx.drops, 1, XMira.ABYSS_STONE)
		var xc := _grouped_count(rx.drops, 1, XLiuying.CORE_ITEM)
		lgx.grant(rx)
		lgx.grant(rx)
		var tagx := "xy_control_" + ("lock" if popup else "unlock")
		_check(tagx, lgx.drop_lock == popup and xs == 1 and xc >= 1 and sx.item_count(XMira.ABYSS_STONE) == xs and sx.item_count(XLiuying.CORE_ITEM) == xc and sx.item_count(180) == 1, [lgx.drop_lock, xs, xc, sx.item_count(XMira.ABYSS_STONE), sx.item_count(XLiuying.CORE_ITEM), sx.item_count(180)])
		lgx.end_battle(0)

	XConfig.set_flag("MOG_TrPopUpBattle_Key", orig_popup)
	XLiuying.CORE_DROP = orig_core_drop
	kit.teardown()

	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t685_abyss_drop_lock", "passed": checks - failures.size(), "total": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)
