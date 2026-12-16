extends Node
## T683：西游档深渊附加掉落（黑龙进阶石 2903、萨姆残核 3062）在开启掉落动画（MOG_TrPopUpBattle_Key=true）
## 触发 drop_lock 时，结算画面显示与实际入包必须一致；不重复发放普通掉落；天启篇不受影响。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var checks := 0
var failures: Array = []


class FixedStream extends XRandomStream:
	var value := 0.0
	func _take(kind: String, _reason: String, _event_key: String):
		draws += 1
		return value if kind == "float" else 2147483648


func _check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		print("FAIL ", tag, " ", JSON.stringify(detail).left(400))


func _ready() -> void:
	_run.call_deferred()


func _xiyou_state(map_id: int) -> XState:
	var s := XState.new_game(2, 1, [8])
	s.map_id = map_id
	XState.current = s
	return s


func _make_logic(s: XState, troop_id: int, roll: float, seed_hex: String) -> XBattleLogic:
	var rand := XBattleRandom.create(seed_hex)
	var fixed := FixedStream.new()
	fixed.domain = "reward"
	fixed.value = roll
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


func _run() -> void:
	var orig_popup := XConfig.flag("MOG_TrPopUpBattle_Key")
	var orig_core_drop := XLiuying.CORE_DROP
	XLiuying.CORE_DROP = true

	# 1. 西游档 + 开启掉落动画 + 地图 37（深渊:无垠虚空）敌群 145（【被封印者】基克洛普斯，必掉物品 180）
	#    敌倒下触发 resolve_collapses → drop_lock=true；结算显示黑龙进阶石 2903，grant() 后背包必须 +1 且普通掉落 180 不重复发
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var s1 := _xiyou_state(37)
	XState.current = s1
	var lg1 := _make_logic(s1, 145, 0.0, "0000000000000683")
	_check("mira_lock_advance_on", lg1.advance_loot_on_collapse, lg1.advance_loot_on_collapse)
	var item180_before := s1.item_count(180)
	var stone_before := s1.item_count(XMira.ABYSS_STONE)
	_kill_all(lg1)
	lg1.resolve_collapses()
	_check("mira_lock_set_on_collapse", lg1.drop_lock and s1.item_count(180) == item180_before + 1, [lg1.drop_lock, s1.item_count(180), item180_before])
	_check("mira_not_gained_before_grant", s1.item_count(XMira.ABYSS_STONE) == stone_before, s1.item_count(XMira.ABYSS_STONE))
	var r1 := lg1.rewards()
	var shown_stone := _grouped_count(r1.drops, 1, XMira.ABYSS_STONE)
	_check("mira_lock_shown_in_victory", shown_stone == 1, shown_stone)
	lg1.grant(r1)
	_check("mira_lock_gained_in_bag", s1.item_count(XMira.ABYSS_STONE) == stone_before + 1, [s1.item_count(XMira.ABYSS_STONE), stone_before])
	_check("mira_lock_no_double_normal_drop", s1.item_count(180) == item180_before + 1, [s1.item_count(180), item180_before])
	# 再次调用 grant() 幂等，不重复入包
	lg1.grant(r1)
	_check("mira_lock_grant_idempotent", s1.item_count(XMira.ABYSS_STONE) == stone_before + 1, s1.item_count(XMira.ABYSS_STONE))
	lg1.end_battle(0)

	# 2. 西游档 + 关闭掉落动画（drop_lock=false）：黑龙进阶石与普通掉落各入包 1 个，不双倍发放
	XConfig.set_flag("MOG_TrPopUpBattle_Key", false)
	var s2 := _xiyou_state(37)
	XState.current = s2
	var lg2 := _make_logic(s2, 145, 0.0, "0000000000000684")
	_check("mira_unlock_advance_off", not lg2.advance_loot_on_collapse, lg2.advance_loot_on_collapse)
	var s2_180 := s2.item_count(180)
	var s2_stone := s2.item_count(XMira.ABYSS_STONE)
	_kill_all(lg2)
	lg2.resolve_collapses()
	_check("mira_unlock_not_locked", not lg2.drop_lock and s2.item_count(180) == s2_180, [lg2.drop_lock, s2.item_count(180)])
	var r2 := lg2.rewards()
	_check("mira_unlock_shown", _grouped_count(r2.drops, 1, XMira.ABYSS_STONE) == 1)
	lg2.grant(r2)
	_check("mira_unlock_gained_once", s2.item_count(XMira.ABYSS_STONE) == s2_stone + 1 and s2.item_count(180) == s2_180 + 1, [s2.item_count(XMira.ABYSS_STONE), s2.item_count(180)])
	lg2.end_battle(0)

	# 3. 西游档 + 开启掉落动画 + 地图 37 敌群 470（【未知存在】暗悟空，带 <CodexLiuyingCoreDrop> 且必掉物品 180）
	#    同时命中黑龙进阶石 2903 与萨姆残核 3062：结算显示与入包均完全一致，普通掉落不重复发
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var s3 := _xiyou_state(37)
	XState.current = s3
	var lg3 := _make_logic(s3, 470, 0.0, "0000000000000685")
	var s3_180 := s3.item_count(180)
	var s3_stone := s3.item_count(XMira.ABYSS_STONE)
	var s3_core := s3.item_count(XLiuying.CORE_ITEM)
	_kill_all(lg3)
	lg3.resolve_collapses()
	_check("liuying_lock_set", lg3.drop_lock and s3.item_count(180) == s3_180 + 1, [lg3.drop_lock, s3.item_count(180)])
	var r3 := lg3.rewards()
	var shown_core := _grouped_count(r3.drops, 1, XLiuying.CORE_ITEM)
	var shown_stone3 := _grouped_count(r3.drops, 1, XMira.ABYSS_STONE)
	_check("liuying_lock_shown", shown_core >= 1 and shown_stone3 == 1, [shown_core, shown_stone3])
	lg3.grant(r3)
	_check("liuying_lock_core_gained", s3.item_count(XLiuying.CORE_ITEM) == s3_core + shown_core, [s3.item_count(XLiuying.CORE_ITEM), s3_core, shown_core])
	_check("liuying_lock_stone_gained", s3.item_count(XMira.ABYSS_STONE) == s3_stone + shown_stone3, [s3.item_count(XMira.ABYSS_STONE), s3_stone, shown_stone3])
	_check("liuying_lock_no_double_normal", s3.item_count(180) == s3_180 + 1, [s3.item_count(180), s3_180])
	lg3.end_battle(0)

	# 4. 西游档 + 关闭掉落动画 + 萨姆残核 3062：入包数等于显示数，不双倍发
	XConfig.set_flag("MOG_TrPopUpBattle_Key", false)
	var s4 := _xiyou_state(37)
	XState.current = s4
	var lg4 := _make_logic(s4, 470, 0.0, "0000000000000686")
	var s4_core := s4.item_count(XLiuying.CORE_ITEM)
	_kill_all(lg4)
	lg4.resolve_collapses()
	var r4 := lg4.rewards()
	var shown_core4 := _grouped_count(r4.drops, 1, XLiuying.CORE_ITEM)
	_check("liuying_unlock_shown", shown_core4 >= 1, shown_core4)
	lg4.grant(r4)
	_check("liuying_unlock_gained_once", s4.item_count(XLiuying.CORE_ITEM) == s4_core + shown_core4, [s4.item_count(XLiuying.CORE_ITEM), s4_core, shown_core4])
	lg4.end_battle(0)

	# 5. 西游档 + 真气幻化之战（zq_trial_loot=true）：rewards() 清空 drops，grant() 不显示也不入包
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var s5 := _xiyou_state(37)
	XState.current = s5
	var lg5 := _make_logic(s5, 470, 0.0, "0000000000000687")
	for e in lg5.enemies:
		e.zq_trial_loot = true
	_kill_all(lg5)
	lg5.drop_lock = true
	var r5 := lg5.rewards()
	_check("trial_loot_cleared", (r5.drops as Array).is_empty(), r5.drops)
	lg5.grant(r5)
	_check("trial_loot_not_gained", s5.item_count(XMira.ABYSS_STONE) == 0 and s5.item_count(XLiuying.CORE_ITEM) == 0, [s5.item_count(XMira.ABYSS_STONE), s5.item_count(XLiuying.CORE_ITEM)])
	lg5.end_battle(0)

	# 6. 天启篇（T685 已同步放行 2903／3062）：drop_lock=true 下显示与入包一致，且通用掉落仍照常入包
	var kit := Kit.new("xiyou_t683_abyss_drop_lock")
	var stq := Kit.new_game("xunchang")
	stq.map_id = 37
	XConfig.set_flag("MOG_TrPopUpBattle_Key", true)
	var lgtq := _make_logic(stq, 470, 0.0, "0000000000000688")
	var tq_stone_before := stq.item_count(XMira.ABYSS_STONE)
	var tq_core_before := stq.item_count(XLiuying.CORE_ITEM)
	_kill_all(lgtq)
	lgtq.drop_lock = true
	var rtq := lgtq.rewards()
	var tq_shown_stone := _grouped_count(rtq.drops, 1, XMira.ABYSS_STONE)
	var tq_shown_core := _grouped_count(rtq.drops, 1, XLiuying.CORE_ITEM)
	lgtq.grant(rtq)
	_check("tianqi_mira_granted_under_lock", tq_shown_stone == 1 and stq.item_count(XMira.ABYSS_STONE) == tq_stone_before + tq_shown_stone, [stq.item_count(XMira.ABYSS_STONE), tq_stone_before, tq_shown_stone])
	_check("tianqi_liuying_granted_under_lock", tq_shown_core >= 1 and stq.item_count(XLiuying.CORE_ITEM) == tq_core_before + tq_shown_core, [stq.item_count(XLiuying.CORE_ITEM), tq_core_before, tq_shown_core])
	lgtq.end_battle(0)
	# 天启篇通用掉落（第 1 层地图 5）在 drop_lock=true 时仍正常入包
	stq.map_id = 5
	var troop5 := int(XDB.map(5).encounterList[0].troopId)
	var lgtq2 := XBattleLogic.new()
	lgtq2.setup(troop5, stq)
	_kill_all(lgtq2)
	var rtq2 := lgtq2.rewards()
	var generic_cnt := (rtq2.drops as Array).filter(func(d): return d.get("generic", false)).size()
	var gear_before := stq.gear.size()
	lgtq2.drop_lock = true
	lgtq2.grant(rtq2)
	_check("tianqi_generic_still_granted", generic_cnt >= 1 and stq.gear.size() - gear_before == generic_cnt, [generic_cnt, stq.gear.size() - gear_before])
	lgtq2.end_battle(0)
	kit.teardown()

	XConfig.set_flag("MOG_TrPopUpBattle_Key", orig_popup)
	XLiuying.CORE_DROP = orig_core_drop

	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t683_abyss_drop_lock", "passed": checks - failures.size(), "total": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)
