extends Node
## 【小A·T826】启封再动、再释放不设上限＋稀有化（D457／D459／D463）全链路专项＋西游档零改动逐字段比对。

const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")

var results := []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = "") -> void:
	results.append({"name": name, "passed": ok, "detail": str(detail) if not ok else ""})


func _tq_state(ids := [1, 2, 3, 4], diff := "zhengdao") -> XState:
	var s := XState.new_game(XTianqi.legacy_of(diff), int(ids[0]), ids.slice(1))
	s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": diff, "lineup": ids.duplicate(), "line": "war"}
	s.orb_seed = 20261217
	s.random_master = XRandomStream.hex64(20261217)
	XState._become_current(s)
	return s


func _xy_state(ids := [1, 2, 3, 4]) -> XState:
	var s := XState.new_game(0, int(ids[0]), ids.slice(1))
	XState._become_current(s)
	return s


func _make_gear(kind: String, etype: int, grade_q: int, req_lv: int, affixes: Array, inst_id := "inst_1") -> Dictionary:
	var it := {
		"kind": kind, "base": 100 + etype, "id": 100 + etype, "etypeId": etype, "atypeId": 0, "wtypeId": 0,
		"name": "测试装%d" % etype, "description": "", "params": [0, 0, 100, 0, 100, 0, 0, 0],
		"traits": [], "meta": {"req_level": str(req_lv), "quality": str(grade_q)},
		"instanceId": inst_id, "tianqi_affixes": affixes.duplicate(true),
	}
	return it


class FixedRollLogic extends XBattleLogic:
	var fixed_roll := 0.01
	func _float(_tag := "") -> float:
		return fixed_roll


func _run() -> void:
	_test_uncap_and_cb()
	_test_affix_scheme_b()
	_test_recast_rules()
	_test_legacy_cleanup()
	_test_block_channels()
	_test_war_alien()
	_test_yunshang_yishen()
	_test_untouched_items()
	_test_otb_fold()
	_test_legacy_save_migration()
	_test_xiyou_zero_diff()
	_test_r1_p1_recast_full_invoke()
	_test_r1_p1_recast_kill_hooks()
	_test_r1_p1_qiyin_reforge_tier()
	_test_r1_p1_migration_rollback_and_empty()
	_test_r1_p2_human_power_and_liuying_overload()

	var passed := 0
	for r in results:
		if r.passed:
			passed += 1
		else:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _test_uncap_and_cb() -> void:
	var s := _tq_state([1, 2, 3, 4])
	var L := FixedRollLogic.new()
	L.setup(2, s)
	var u: XActor = L.actors[0]
	var v: XActor = L.actors[1]
	# 1) 再动与再释放分开记账，突破旧 max_extra_actions=1
	L.turn = 1
	L._acted = {u: 1}
	L.current_order = [v]
	XTianqiLedger.begin_action(L, u)
	var rc1 := XTianqiLedger.take_extra(L, u, "test.recast1", true)
	var ex1 := XTianqiLedger.take_extra(L, u, "test.extra1", false)
	L.current_order.push_front(u)
	var ex2 := XTianqiLedger.take_extra(L, u, "test.extra2", false)
	L.current_order.push_front(u)
	_check("uncap_split_and_multi", rc1 and ex1 and ex2, [rc1, ex1, ex2])
	# 2) 单人 OTB 上限在天启篇放开到 20（突破 5）
	_check("otb_max_actor_20", L._otb_max_actions(u) == 20 and L._otb_max_actions(L.enemies[0]) == 5, [L._otb_max_actions(u), L._otb_max_actions(L.enemies[0])])
	_check("cap_actions_20", XTianqiSkills.cap_actions(u, 12) == 12 and XTianqiSkills.cap_actions(u, 25) == 20)
	# 3) 一次出手内再释放 5 次熔断
	L.turn = 2
	XTianqiLedger.begin_action(L, u)
	var rc_ok := 0
	for _i in 8:
		if XTianqiLedger.take_extra(L, u, "test.rc_cb", true):
			rc_ok += 1
	var cbs := XTianqiLedger.cb_log(L)
	_check("cb_recast_5", rc_ok == 5 and cbs.any(func(e): return str(e.kind) == "recast_action" and int(e.limit) == 5), [rc_ok, cbs])
	# 4) 单人一回合 20 动熔断
	L.turn = 3
	L._acted = {u: 20}
	L.current_order = []
	var deny_20 := not XTianqiLedger.take_extra(L, u, "test.actor20", false)
	_check("cb_actor_20", deny_20 and XTianqiLedger.cb_log(L).any(func(e): return str(e.kind) == "actor_turn" and int(e.limit) == 20))
	# 5) 全队一回合 60 动熔断
	L.turn = 4
	L._acted = {L.actors[0]: 15, L.actors[1]: 15, L.actors[2]: 15, L.actors[3]: 15}
	L.current_order = []
	var deny_60 := not XTianqiLedger.take_extra(L, u, "test.party60", false)
	_check("cb_party_60", deny_60 and XTianqiLedger.cb_log(L).any(func(e): return str(e.kind) == "party_turn" and int(e.limit) == 60))
	# 6) 派生攻击上限照旧
	L.turn = 5
	var row := XTianqiLedger.derived_row("qiyin.single_skill_repeat")
	var dn := 0
	for _i in 10:
		if XTianqiLedger.take_derived(L, u, "qiyin.single_skill_repeat"):
			dn += 1
	_check("derived_unchanged", dn == int(row.per_turn) and dn > 0, [dn, row])
	# 7) 再释放区间内禁止触发再动
	L.turn = 6
	L._acted = {u: 1}
	L.current_order = []
	XTianqiLedger.push_recast(L)
	var deny_in_rc := not XTianqiLedger.take_extra(L, u, "test.extra_in_recast", false)
	XTianqiLedger.pop_recast(L)
	_check("no_extra_in_recast", deny_in_rc)
	L.end_battle(0)


func _test_affix_scheme_b() -> void:
	# reaction: 仅神话 4 阶 项链/戒指 5/10/15% 权 0.03
	_check("reaction_vals_weight",
		T.value("reaction", 4, "normal") == 5 and T.value("reaction", 4, "fine") == 10 and T.value("reaction", 4, "perfect") == 15
		and T.value("reaction", 3, "perfect") == null
		and is_equal_approx(float(T.affix("reaction").weight), 0.03))
	_check("reaction_slots_quality",
		T.available_for("reaction", 4, "necklace", "shenhua") and T.available_for("reaction", 4, "ring", "shenhua")
		and not T.available_for("reaction", 4, "feet", "shenhua") and not T.available_for("reaction", 4, "weapon", "shenhua")
		and not T.available_for("reaction", 4, "necklace", "buxiu") and not T.available_for("reaction", 3, "necklace", "shenhua"))
	# recast: 升传奇稀有，仅神话 4 阶 武器/副手 5/10/15% 权 0.04
	_check("recast_vals_weight",
		str(T.affix("recast").layer) == "legendary" and bool(T.affix("recast").get("rare", false))
		and T.value("recast", 4, "normal") == 5 and T.value("recast", 4, "fine") == 10 and T.value("recast", 4, "perfect") == 15
		and T.value("recast", 3, "perfect") == null
		and is_equal_approx(float(T.affix("recast").weight), 0.04))
	_check("recast_slots_quality",
		T.available_for("recast", 4, "weapon", "shenhua") and T.available_for("recast", 4, "offhand", "shenhua")
		and not T.available_for("recast", 4, "necklace", "shenhua") and not T.available_for("recast", 4, "body", "shenhua")
		and not T.available_for("recast", 4, "weapon", "buxiu") and not T.available_for("recast", 3, "weapon", "shenhua"))
	# 多件再动各自独立掷骰
	var s := _tq_state([1, 2, 3, 4])
	var a := s.actor(1)
	var neck := _make_gear("armor", 9, 12, 75, [{"key": "reaction", "tier": 4, "grade": "perfect", "extra": {}}], "nk1")
	var ring := _make_gear("armor", 10, 12, 75, [{"key": "reaction", "tier": 4, "grade": "fine", "extra": {}}], "rg1")
	a.equips[8] = neck
	a.equips[9] = ring
	a.refresh_passive()
	var rates := a.action_plus_set()
	_check("reaction_independent_rolls", rates.has(0.15) and rates.has(0.10), rates)


func _boost_hp(t: XEnemy) -> void:
	var p: Array = (t.data().params as Array).map(func(v): return float(v))
	p[0] += 1e7
	t.zq_ref = {"p": p, "k": 1.0}
	t.param_mark_dirty()
	t.param_refresh()
	t.recover_all()


func _test_recast_rules() -> void:
	var s := _tq_state([71, 2, 3, 4])
	var a := s.actor(71)  # 诸葛孔明：保留 5162 逆天难 5% 再释放
	a.keep_unequippable = true
	a.learn_skill(5162)
	var w := _make_gear("weapon", 1, 12, 75, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}], "w_rc1")
	var oh := _make_gear("armor", 2, 12, 75, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}], "oh_rc1")
	a.equips[0] = w
	a.equips[1] = oh
	a.refresh_passive()
	# 1) 词条(15+15=30) + 被动(5) = 35% 合并只掷一次
	var L := FixedRollLogic.new()
	L.setup(2, s)
	var sk := XDB.rec("Skills", 51).duplicate(true)
	sk["repeats"] = 3
	sk["scope"] = 1
	# roll=0.34 < 0.35 (30+5) -> 应触发，且完整重放整招(含 repeats 段数)，不耗蓝、不动冷却
	L.fixed_roll = 0.34
	a.mp = 500.0
	var mp0 := a.mp
	var t: XEnemy = L.enemies[0]
	_boost_hp(t)
	a.cooldowns[int(sk.id)] = 3.0
	XTianqiAffixBattle.begin_action(L, a, sk)
	XTianqiAffixBattle.note_exec(L, a, sk, 3, [t], false)
	L.apply(a, sk, t)
	var logs := XTianqiAffixBattle.end_action(L, a, sk)
	var hits := logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit")
	_check("recast_sum_single_roll_full_hits", hits.size() == 3 and is_equal_approx(a.mp, mp0) and is_equal_approx(float(a.cooldowns.get(int(sk.id), 0.0)), 3.0),
		[hits.size(), XTianqiAffixBattle._pv(a, "recast:zhan"), XTianqiSkills.again_use(a, sk), XTianqiAffixBattle.can_recast_skill(L, a, sk), a.mp, mp0])
	# roll=0.36 >= 0.35 -> 不触发
	L.fixed_roll = 0.36
	XTianqiAffixBattle.begin_action(L, a, sk)
	XTianqiAffixBattle.note_exec(L, a, sk, 2, [t], false)
	L.apply(a, sk, t)
	var logs_miss := XTianqiAffixBattle.end_action(L, a, sk)
	_check("recast_above_sum_no_fire", logs_miss.is_empty(), logs_miss.size())
	# 2) 每场一次、变身、召唤类除外
	var sk_once := XDB.rec("Skills", 10146)  # 解放·黑龙（每场一次+变身）
	var sk_trans := XDB.rec("Skills", 10563)  # 超赛变身
	var sk_free := XDB.rec("Skills", 10755)   # 五行移位（每场一次）
	_check("recast_excludes_once_transform",
		not XTianqiAffixBattle.can_recast_skill(L, a, sk_once)
		and not XTianqiAffixBattle.can_recast_skill(L, a, sk_trans)
		and not XTianqiAffixBattle.can_recast_skill(L, a, sk_free))
	# 3) 保留角色被动 5%
	_check("kept_recast_5pct", XTianqiSkills.again_use(a, sk) == 5, XTianqiSkills.again_use(a, sk))
	L.end_battle(0)


func _test_legacy_cleanup() -> void:
	# 9 名本体 trait 61 角色在天启篇不再自带 1.0 再动；流萤职业 177 不再自带 0.3；2 血脉书、4 旧装、精神酒清除
	var s := _tq_state([150, 97, 154, 179])
	for aid in [97, 98, 150, 151, 154, 155, 156, 158, 159]:
		var a := s.actor(aid)
		a.refresh_passive()
		var ap := a.action_plus_set()
		_check("legacy_actor_%d_no_100" % aid, not ap.has(1.0), ap)
	var ly := s.actor(179)
	ly.refresh_passive()
	_check("legacy_liuying_no_30", not ly.action_plus_set().has(0.3), ly.action_plus_set())
	# 2 本血脉书
	var a1 := s.actor(154)
	a1.learn_skill(3231)
	a1.learn_skill(4707)
	a1.refresh_passive()
	_check("legacy_bloodlines_no_aplus", not a1.action_plus_set().has(0.05), a1.action_plus_set())
	# 精神酒 St#652 & 4 旧装状态 244/690/764/805
	for st_id in [244, 690, 764, 805, 652]:
		a1.add_state(st_id)
	a1.refresh_passive()
	_check("legacy_states_no_aplus", a1.action_plus_set().is_empty(), a1.action_plus_set())
	# 4 旧装与精神酒：只去掉再动，保留幽魂状态互斥、桃郎大斧暴伤备注、精神酒其余效果（T826 R1 P2-1）
	var w1410 := XGear.template("weapon", 1410)
	if not w1410.is_empty():
		a1.equips[0] = w1410
		var tags := a1.battle_start_state_tags()
		var has_244 := tags.any(func(t): return int(t[1]) == 244)
		var st244 := XDB.rec("States", 244)
		var st690 := XDB.rec("States", 690)
		var st652 := XDB.rec("States", 652)
		var kept_244_mutex := (st244.get("traits", []) as Array).any(func(tr): return int(tr.code) == 14 and int(tr.dataId) == 245) \
			and (st244.get("traits", []) as Array).any(func(tr): return int(tr.code) == 14 and int(tr.dataId) == 246)
		var kept_690_crit := int(str(st690.get("meta", {}).get("passiveCrHarmRi", "0"))) == 150
		var kept_652_other := (st652.get("traits", []) as Array).any(func(tr): return int(tr.code) == 22 and int(tr.dataId) == 0 and float(tr.value) < 0.0) \
			and (st652.get("traits", []) as Array).any(func(tr): return int(tr.code) == 14 and int(tr.dataId) == 649)
		_check("legacy_gears_only_strip_aplus", has_244 and kept_244_mutex and kept_690_crit and kept_652_other,
			{"has_244": has_244, "mutex244": kept_244_mutex, "crit690": kept_690_crit, "other652": kept_652_other})


func _test_block_channels() -> void:
	var s := _tq_state([1, 2, 3, 4])
	# 重铸不含 reaction/recast
	var nk := _make_gear("armor", 9, 12, 75, [
		{"key": "atk", "tier": 4, "grade": "normal", "extra": {}},
		{"key": "harvest", "tier": 4, "grade": "normal", "extra": {}},
	], "rf_nk")
	var w := _make_gear("weapon", 1, 12, 75, [
		{"key": "atk", "tier": 4, "grade": "normal", "extra": {}},
		{"key": "first_strike", "tier": 4, "grade": "normal", "extra": {}},
	], "rf_w")
	var c_nk := XTianqiReforge.choices(nk, 1)
	var c_w := XTianqiReforge.choices(w, 1)
	_check("reforge_no_action_rare", not c_nk.has("reaction") and not c_nk.has("recast") and not c_w.has("reaction") and not c_w.has("recast"), [c_nk, c_w])
	# 武器吸取拒绝 reaction/recast
	var target_w := _make_gear("weapon", 1, 12, 75, [{"key": "atk", "tier": 4, "grade": "normal", "extra": {}}], "abs_tgt")
	var mat_w := _make_gear("weapon", 1, 12, 75, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}], "abs_mat")
	s.gear.append(target_w)
	s.gear.append(mat_w)
	var abs_err := XTianqiWeaponAbsorb.error_of(s, target_w, 0, mat_w, 0)
	_check("absorb_blocks_recast", abs_err != "", abs_err)
	# 深渊商人拿不到 reaction/recast
	s.map_id = 40
	s.flags[XAbyssMerchant.RUN_FLAG] = {"sequence": 1, "claimed": true, "appeared": true, "used": 0, "seed": 12345,
		"identity": {"key": "abyss:", "kind": "深渊商人"}}
	XAbyssMerchant.ledger(s).balances["abyss:"] = 500
	var all_choices := XTianqiMerchant.collection_choices(s, "武器") + XTianqiMerchant.collection_choices(s, "饰品")
	_check("merchant_choices_no_action_rare", not all_choices.any(func(c): return T.is_action_rare(str(c.key))), all_choices)
	var d_reac = XTianqiMerchant.draw(s, "collection", "饰品", "reaction")
	var d_recast = XTianqiMerchant.draw(s, "collection", "武器", "recast")
	_check("merchant_draw_blocks_action_rare", d_reac is String and d_recast is String, [d_reac, d_recast])


func _test_war_alien() -> void:
	_check("war_alien_10_8_6_5", XTianqiAlienAffix.again_every_all() == [10, 8, 6, 5], XTianqiAlienAffix.again_every_all())


func _test_yunshang_yishen() -> void:
	var s := _tq_state([174, 2, 3, 4])
	var u := s.actor(174)
	var robe := XGear.template("armor", 7932)  # 一身两世
	if robe.is_empty():
		_check("yishen_robe_found", false)
		return
	robe["instanceId"] = "test_yishen_1"
	for idx in u.equips.size():
		if u.can_equip(robe) and idx == 12:
			u.equips[idx] = robe
	if not is_same(XYunshang.robe(u), robe):
		u.equips[3] = robe
	var L := FixedRollLogic.new()
	L.setup(2, s)
	var t: XEnemy = L.enemies[0]
	_boost_hp(t)
	var sk := {"id": 99992, "name": "测试法术", "stypeId": 2, "scope": 1, "repeats": 1, "mpCost": 0, "tpCost": 0, "hitType": 0,
		"damage": {"type": 1, "elementId": 1, "formula": "1000", "variance": 0, "critical": false}, "effects": [], "note": "", "meta": {}}
	# 未觉醒：每回合复演 1 次 50%
	var d := XYunshang.data(u)
	d.key = 12
	d.wake_until = 0
	d.clone_round = -1
	XYunshang.round = 1
	XYunshang.frame = {"user": u, "finished": false, "total": 1000.0, "hits": [{"target": t, "value": 1000.0}]}
	var hp0 := t.hp
	var lg1 := XYunshang.finish(L, u, sk)
	var loss1 := hp0 - t.hp
	_check("yishen_unawake_50pct_once", is_equal_approx(loss1, 500.0) and lg1.size() >= 1, [loss1, lg1.size()])
	# 同一回合再动不复演
	XYunshang.frame = {"user": u, "finished": false, "total": 1000.0, "hits": [{"target": t, "value": 1000.0}]}
	var hp1 := t.hp
	XYunshang.finish(L, u, sk)
	_check("yishen_unawake_second_act_none", is_equal_approx(hp1 - t.hp, 0.0), hp1 - t.hp)
	# 觉醒：每回合复演 1 次 100%（不是 2 次）
	d.wake_until = 99
	XYunshang.round = 2
	XYunshang.frame = {"user": u, "finished": false, "total": 1000.0, "hits": [{"target": t, "value": 1000.0}]}
	var hp2 := t.hp
	XYunshang.finish(L, u, sk)
	var loss2 := hp2 - t.hp
	XYunshang.frame = {"user": u, "finished": false, "total": 1000.0, "hits": [{"target": t, "value": 1000.0}]}
	var hp3 := t.hp
	XYunshang.finish(L, u, sk)
	_check("yishen_awake_100pct_once", is_equal_approx(loss2, 1000.0) and is_equal_approx(hp3 - t.hp, 0.0), [loss2, hp3 - t.hp])
	L.end_battle(0)


func _test_untouched_items() -> void:
	# 需求 9 不许顺手改：震印每 3 回合、朵莉亚/小铃兰/牢大再动状态持续回合、七印击杀再动 per_turn=1
	var qg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modes/xiyou/tianqi_data/qiyin_gear.json"))
	var found_double := false
	var found_kill := false
	var sets_raw = qg.get("sets", {})
	var sets_list: Array = sets_raw.values() if sets_raw is Dictionary else (sets_raw if sets_raw is Array else [])
	for st in sets_list:
		if not (st is Dictionary):
			continue
		var bonuses_raw = st.get("bonuses", st.get("tiers", {}))
		var b_list: Array = bonuses_raw.values() if bonuses_raw is Dictionary else (bonuses_raw if bonuses_raw is Array else [])
		for b in b_list:
			if not (b is Dictionary):
				continue
			for fx in b.get("effects", []):
				if fx is Dictionary and str(fx.get("code", "")) == "skill_double_cast":
					found_double = int(fx.get("every_turns", fx.get("interval", 0))) == 3
				elif fx is Dictionary and str(fx.get("code", "")) == "kill_extra_action":
					found_kill = int(fx.get("per_turn", 0)) == 1
	_check("untouched_qiyin_double_3t_kill_1", found_double and found_kill, [found_double, found_kill])
	var st1124 := XDB.rec("States", 1124)  # 朵莉亚 天籁 2 回合
	var st1528 := XDB.rec("States", 1528)  # 小铃兰 儿时的舞乐 2 回合
	var st1812 := XDB.rec("States", 1812)  # 牢大 冰镇冰红茶 3 回合
	_check("untouched_support_states",
		int(st1124.get("maxTurns", 0)) >= 2 and int(st1528.get("maxTurns", 0)) >= 2 and int(st1812.get("maxTurns", 0)) >= 3,
		[st1124.get("maxTurns"), st1528.get("maxTurns"), st1812.get("maxTurns")])


func _test_otb_fold() -> void:
	var s := _tq_state([1, 2, 3, 4])
	var a := s.actor(1)
	var b := s.actor(2)
	var folded := XOTBBar.fold_consecutive([a, a, a, b, a, a])
	_check("otb_fold_consecutive", folded.size() == 3 and int(folded[0].count) == 3 and int(folded[1].count) == 1 and int(folded[2].count) == 2, folded)


func _test_legacy_save_migration() -> void:
	var s := _tq_state([1, 2, 3, 4])
	var good_nk := _make_gear("armor", 9, 12, 65, [{"key": "reaction", "tier": 3, "grade": "perfect", "extra": {}}], "mig_good_nk")
	var good_w := _make_gear("weapon", 1, 12, 75, [{"key": "recast", "tier": 3, "grade": "fine", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 3, "grade": "fine", "extra": {"variant": "mo"}}], "mig_good_w")
	var bad_head := _make_gear("armor", 3, 12, 75, [{"key": "reaction", "tier": 4, "grade": "perfect", "extra": {}}], "mig_bad_head")
	var bad_hand := _make_gear("armor", 6, 4, 50, [{"key": "recast", "tier": 2, "grade": "fine", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 2, "grade": "fine", "extra": {"variant": "mo"}}], "mig_bad_hand")
	s.gear = [good_nk, good_w, bad_head, bad_hand]
	var snap1 := s.to_dict()
	var s1 := XState.from_dict(snap1.duplicate(true))
	var s2 := XState.from_dict(snap1.duplicate(true))
	# 1) 不丢装备
	# 合批 qifeng-1222a：T839 打开浸染后读旧档会给队员补绑本命法宝（排在旧件后面），所以按原来 4 件的实例号逐件认，多出来的只许是本命
	var gear_ids := func(list: Array) -> Array: return list.map(func(g): return str(g.get("instanceId", "")))
	_check("mig_no_gear_loss", gear_ids.call(s1.gear.slice(0, 4)) == gear_ids.call(s.gear) and not gear_ids.call(s.gear).has("")
		and s1.gear.slice(4).all(func(g): return XTianqiJinran.is_benming(s1, g)), [gear_ids.call(s1.gear), gear_ids.call(s.gear)])
	# 2) 合规部位保留词条＋升 4 阶取新值
	var g0: Dictionary = s1.gear[0]
	var g1: Dictionary = s1.gear[1]
	_check("mig_keep_valid_slots",
		str(g0.tianqi_affixes[0].key) == "reaction" and int(g0.tianqi_affixes[0].tier) == 4 and str(g0.tianqi_affixes[0].grade) == "perfect"
		and str(g1.tianqi_affixes[0].key) == "recast" and int(g1.tianqi_affixes[0].tier) == 4 and str(g1.tianqi_affixes[0].grade) == "fine",
		[g0.tianqi_affixes, g1.tianqi_affixes])
	# 3) 不合规部位换成同层非稀有词条且按实例号确定性一致
	var g2: Dictionary = s1.gear[2]
	var g3: Dictionary = s1.gear[3]
	var g2_b: Dictionary = s2.gear[2]
	var g3_b: Dictionary = s2.gear[3]
	_check("mig_replace_invalid_deterministic",
		not T.is_action_rare(str(g2.tianqi_affixes[0].key)) and not T.is_action_rare(str(g3.tianqi_affixes[0].key))
		and str(g2.tianqi_affixes[0].key) == str(g2_b.tianqi_affixes[0].key)
		and str(g3.tianqi_affixes[0].key) == str(g3_b.tianqi_affixes[0].key)
		and int(g2.get("tq_affix_v", 0)) == 1 and int(g3.get("tq_affix_v", 0)) == 1,
		[g2.tianqi_affixes, g3.tianqi_affixes])
	# 4) 二次读档幂等
	var s1_again := XState.from_dict(s1.to_dict())
	_check("mig_idempotent", JSON.stringify(s1_again.gear) == JSON.stringify(s1.gear))


func _test_xiyou_zero_diff() -> void:
	var s := _xy_state([150, 97, 179, 174])
	# 1) 西游档 150 桐人、97 赤狐保留本体 1.0 再动；179 流萤保留职业 0.3 再动
	var kirito := s.actor(150)
	var redfox := s.actor(97)
	var ly := s.actor(179)
	kirito.refresh_passive()
	redfox.refresh_passive()
	ly.refresh_passive()
	_check("xy_legacy_actors_untouched",
		kirito.action_plus_set().has(1.0) and redfox.action_plus_set().has(1.0) and ly.action_plus_set().has(0.3),
		[kirito.action_plus_set(), redfox.action_plus_set(), ly.action_plus_set()])
	# 2) 西游档精神酒 St#652 仍给 0.15 再动
	var a1 := s.actor(1)
	a1.add_state(652)
	a1.refresh_passive()
	_check("xy_spirit_wine_untouched", a1.action_plus_set().has(0.15), a1.action_plus_set())
	# 3) 西游档 OTB 上限仍锁 5
	var L := FixedRollLogic.new()
	L.setup(2, s)
	_check("xy_otb_max_5", L._otb_max_actions(L.actors[0]) == 5 and not XTianqiLedger.uncap_actions_on())
	# 4) 西游档人族 7 阶仍走原版九九六（0.10）
	var rd := XRace.data(s, a1)
	rd["race"] = 2
	rd["rank"] = 7
	XRace.sync(s, a1)
	_check("xy_human996_untouched", is_equal_approx(XRaceBattle.human_rate_of(a1), 0.1) and XRaceBattle.human_extra(L, a1))
	# 5) 西游档云裳一身两世觉醒仍复演 2 次 100%
	var ys := s.actor(174)
	var xy_robe := XGear.template("armor", 7932)
	if not xy_robe.is_empty():
		xy_robe["instanceId"] = "xy_yishen_1"
		ys.equips[3] = xy_robe
	var t: XEnemy = L.enemies[0]
	_boost_hp(t)
	var sk := {"id": 99992, "name": "测试法术", "stypeId": 2, "scope": 1, "repeats": 1, "mpCost": 0, "tpCost": 0, "hitType": 0,
		"damage": {"type": 1, "elementId": 1, "formula": "1000", "variance": 0, "critical": false}, "effects": [], "note": "", "meta": {}}
	var d := XYunshang.data(ys)
	d.key = 12
	d.wake_until = 99
	d.clone_round = -1
	XYunshang.round = 1
	XYunshang.frame = {"user": ys, "finished": false, "total": 1000.0, "hits": [{"target": t, "value": 1000.0}]}
	var hp0 := t.hp
	XYunshang.finish(L, ys, sk)
	_check("xy_yishen_awake_still_2x100", is_equal_approx(hp0 - t.hp, 2000.0), hp0 - t.hp)
	# 6) 西游档行动条不折叠
	var bar := XOTBBar.new()
	_check("xy_otb_bar_no_fold", not bar._fold_on())
	bar.free()
	# 7) 西游档读档不触发天启旧词条迁移
	var dummy_g := _make_gear("armor", 3, 9, 75, [{"key": "reaction", "tier": 4, "grade": "perfect", "extra": {}}], "xy_g")
	s.gear.append(dummy_g)
	var s_back := XState.from_dict(s.to_dict())
	_check("xy_save_no_mig", not s_back.gear[-1].has("tq_affix_v") and str(s_back.gear[-1].tianqi_affixes[0].key) == "reaction")
	L.end_battle(0)


func _make_three_enemies(L: XBattleLogic) -> Array:
	var es := []
	for i in 3:
		var e := XEnemy.new().setup(1, 50, 1.0)
		_boost_hp(e)
		es.append(e)
	L.enemies = es
	return es


func _find_skill(a: XActor, id: int) -> Dictionary:
	for sk in a.skills():
		if int(sk.get("id", 0)) == id:
			return sk
	return XDB.rec("Skills", id)


func _test_r1_p1_recast_full_invoke() -> void:
	# P1-1a: 天启流萤戴再释放武器打三敌，强制再释放，天火轰击首放 5+5+5、再放同样 5+5+5（副目标必须吃到扩散，且不二次扣血）
	var s := _tq_state([179, 2, 3, 4])
	var ly := s.actor(179)
	ly.change_level(60)
	XLiuying.sync(ly, s)
	ly.keep_unequippable = true
	var w := _make_gear("weapon", 1, 12, 75, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}], "r1_ly_w")
	ly.equips[0] = w
	ly.recover_all()
	ly.refresh_passive()
	var L := FixedRollLogic.new()
	L.fixed_roll = 0.01
	L.setup(2, s)
	var es := _make_three_enemies(L)
	var hp_before := ly.hp
	var sk_th := _find_skill(ly, XLiuying.TIANHUO)
	var logs := L.act(ly, sk_th, es[0])
	var c0 := 0
	var c1 := 0
	var c2 := 0
	for lg in logs:
		if lg is Dictionary and str(lg.get("type", "")) == "hit" and is_same(lg.get("user"), ly):
			if is_same(lg.get("target"), es[0]):
				c0 += 1
			elif is_same(lg.get("target"), es[1]):
				c1 += 1
			elif is_same(lg.get("target"), es[2]):
				c2 += 1
	var hp_loss := hp_before - ly.hp
	var expected_hp_loss := floorf(hp_before * XLiuying.HP_COST_RATE)
	_check("r1_p1_1_liuying_tianhuo_spread_recast",
		c0 == 10 and c1 == 10 and c2 == 10 and is_equal_approx(hp_loss, expected_hp_loss),
		{"hits": [c0, c1, c2], "hp_loss": hp_loss, "want_hp_loss": expected_hp_loss})
	L.end_battle(0)

	# P1-1b: 魔反目标——首放反射，再放同样走 _invoke 触发反射而非直中敌人
	var s2 := _tq_state([71, 2, 3, 4])
	var u2 := s2.actor(71)
	u2.change_level(60)
	u2.keep_unequippable = true
	u2.equips[0] = _make_gear("weapon", 1, 12, 75, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}], "r1_mrf_w")
	u2.add_param(0, 5000000)
	u2.recover_all()
	u2.refresh_passive()
	var L2 := FixedRollLogic.new()
	L2.fixed_roll = 0.01
	L2.setup(2, s2)
	var e_ref := XEnemy.new().setup(1, 50, 1.0)
	_boost_hp(e_ref)
	# 给敌人挂 100% 魔反特性（code 22 dataId 5 = mrf）
	var e_data: Dictionary = e_ref.data()
	var old_traits: Array = (e_data.get("traits", []) as Array).duplicate(true)
	e_data["traits"] = old_traits + [{"code": 22, "dataId": 5, "value": 1.0}]
	e_ref.param_mark_dirty()
	e_ref.param_refresh()
	L2.enemies = [e_ref]
	var sk_mag := XDB.rec("Skills", 51).duplicate(true)
	sk_mag.merge({"stypeId": 2, "scope": 1, "repeats": 1, "hitType": 2}, true)
	sk_mag.erase("yepSeq")
	var e_hp0 := e_ref.hp
	var logs_ref := L2.act(u2, sk_mag, e_ref)
	e_data["traits"] = old_traits
	var ref_cnt := logs_ref.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "reflect").size()
	var direct_to_enemy := logs_ref.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), e_ref) and not bool(x.get("reflected", false))).size()
	_check("r1_p1_1_magic_reflect_recast", ref_cnt == 2 and direct_to_enemy == 0 and is_equal_approx(e_ref.hp, e_hp0),
		{"ref_cnt": ref_cnt, "direct_to_enemy": direct_to_enemy, "e_hp_diff": e_hp0 - e_ref.hp})
	L2.end_battle(0)

	# P1-1c: 完全燃烧重放九段全体伤害，不二次耗盾、不二次改冷却
	var s3 := _tq_state([179, 2, 3, 4])
	var ly3 := s3.actor(179)
	ly3.change_level(60)
	s3.actor_advance[179] = 2
	XLiuying.sync(ly3, s3)
	ly3.keep_unequippable = true
	ly3.equips[0] = _make_gear("weapon", 1, 12, 75, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}], "r1_ult_w")
	ly3.recover_all()
	ly3.shield = floorf(ly3.mhp * 0.2)
	ly3.refresh_passive()
	var L3 := FixedRollLogic.new()
	L3.fixed_roll = 0.01
	L3.setup(2, s3)
	var es3 := _make_three_enemies(L3)
	var sk_rs := _find_skill(ly3, XLiuying.RANSHAO)
	var logs_ult := L3.act(ly3, sk_rs, es3[0])
	var ult_hits := logs_ult.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), ly3)).size()
	var rs_ready := int(ly3.state_data.get("_codexLbRsReady", 0))
	_check("r1_p1_1_liuying_ult_recast", ult_hits == 54 and rs_ready == L3.turn + 6 and ly3.shield == 0.0,
		{"ult_hits": ult_hits, "rs_ready": rs_ready, "turn": L3.turn, "shield": ly3.shield})
	L3.end_battle(0)

	# 甚尔的行动序列由施招帧接管 ACTION EFFECT，收招时会清空帧。
	var s4 := _tq_state([XToji.ACTOR, 2, 3, 4])
	var toji := s4.actor(XToji.ACTOR)
	toji.change_level(60)
	toji.keep_unequippable = true
	toji.equips[0] = _make_gear("weapon", 1, 12, 75, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}], "r1_toji_w")
	toji.forget_skill(XToji.ARMORY)
	toji.refresh_passive()
	var L4 := FixedRollLogic.new()
	L4.fixed_roll = 0.01
	L4.setup(2, s4)
	var es4 := _make_three_enemies(L4)
	var sk_toji := _find_skill(toji, XToji.MAIN[2])  # 游云是初始形态的普攻，不参与再释放
	var casts := [0, 0]
	var sequences := 0
	var replay := 0
	for lg in L4.act(toji, sk_toji, es4[0]):
		if lg.get("type") == "action" and is_same(lg.get("user"), toji):
			replay = int(bool(lg.get("recast", false)))
		elif lg.get("type") == "seq_end":
			sequences += 1
		elif lg.get("type") == "hit" and is_same(lg.get("user"), toji) and is_same(lg.get("target"), es4[0]):
			casts[replay] += 1
	_check("r1_p1_1_toji_sequence_keeps_planned_segments",
		XActionSequence.has_sequence(sk_toji) and sequences == 2 and casts[0] >= 2 and casts[1] == casts[0],
		{"hits": casts, "sequences": sequences, "recastable": XTianqiAffixBattle.can_recast_skill(L4, toji, sk_toji)})
	L4.end_battle(0)


func _test_r1_p1_recast_kill_hooks() -> void:
	# P1-2: 再放击倒不得触发入殓师下葬／套装／七印等击杀追加效果，保留正常倒地与胜利收益／掉落快照
	var s := _tq_state([1, 2, 3, 4])
	s.set_variable(20, 30)
	var a := s.actor(1)
	a.change_level(60)
	a.add_param(2, 500000)
	a.add_param(4, 500000)
	a.keep_unequippable = true
	# 装带入殓师符文之语(13 burial) + recast 词条的武器（确保 XTianqiRunewords.active_of 识别）
	var rec := XTianqiRunewords.recipe_by_id(13)
	var w := XGear.create("weapon", 1200, s)
	w["instanceId"] = "r1_burial_w"
	w["tianqi_affixes"] = [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}]
	w["runewords"] = [13]
	w["runewordName"] = str(rec.name)
	w["_rw_clean"] = true
	a.equips[0] = w
	a.recover_all()
	a.refresh_passive()
	var L := FixedRollLogic.new()
	L.fixed_roll = 0.01
	L.setup(2, s)
	var e0 := XEnemy.new().setup(1, 50, 1.0)
	var e1 := XEnemy.new().setup(1, 50, 1.0)
	_boost_hp(e0)
	_boost_hp(e1)
	e0.hp = 1.0
	L.enemies = [e0, e1]
	var e1_atk0 := e1.atk
	var sk := XDB.rec("Skills", 51).duplicate(true)
	sk["hitType"] = 0
	sk["repeats"] = 1
	sk["scope"] = 1
	var f := {"u": a, "skill": sk, "targets": [e0], "exec_targets": [e0], "exec_hits": 1, "is_seq": false}
	var gold_before := s.gold
	XTianqiAffixBattle.replay_skill(L, a, sk, f)
	XTianqiRunewordSigs.end_action(L, a, sk)
	var rw_st: Dictionary = L.get_meta(XTianqiRunewordSigs.META_KEY, {})
	var burial_empty := (rw_st.get("burial", {}) as Dictionary).is_empty()
	var counted_e0 := (rw_st.get("burial_counted", {}) as Dictionary).has(e0)
	var e1_atk_after_rc := e1.atk
	var snap1 := L.drop_snapshot(e0)
	var snap2 := L.drop_snapshot(e0)
	var no_early_grant := s.gold == gold_before and not L._rewards_granted
	# 对照：同一敌人结构，正常非再放击杀会触发入殓师下葬（反证断言有效）
	var e2 := XEnemy.new().setup(1, 50, 1.0)
	_boost_hp(e2)
	e2.hp = 1.0
	L.enemies.append(e2)
	L.apply(a, sk, e2)
	var normal_triggered := bool((L.get_meta(XTianqiRunewordSigs.META_KEY, {}).get("burial", {}) as Dictionary).has(e1)) and e1.atk < e1_atk0 * 0.98
	_check("r1_p1_2_recast_kill_no_burial_keeps_death_and_drop",
		e0.is_dead() and burial_empty and not counted_e0
		and is_equal_approx(e1_atk_after_rc, e1_atk0) and snap1 == snap2 and normal_triggered,
		{"dead": e0.is_dead(), "burial_empty": burial_empty, "counted": counted_e0, "atk_diff": e1_atk_after_rc - e1_atk0, "normal_triggered": normal_triggered, "e1_atk_after_norm": e1.atk, "e1_atk0": e1_atk0})
	L._die(e1)
	var reward := L.rewards()
	L.grant(reward)
	var awarded_gold := s.gold
	var awarded_gear := s.gear.size()
	var awarded_items := s.items.duplicate(true)
	L.grant(reward)
	_check("r1_p1_2_victory_grants_once",
		no_early_grant and L.is_won() and int(reward.exp) > 0 and awarded_gold > gold_before
		and s.gold == awarded_gold and s.gear.size() == awarded_gear and s.items == awarded_items)
	L.end_battle(0)


func _test_r1_p1_qiyin_reforge_tier() -> void:
	# P1-3: 真印武器：缺 tier 旧吸取条、有 tier 吸取条、原生不可重铸槽
	var s := _tq_state([1, 2, 3, 4])
	s.gold = 9999999
	var rng := XRandomStream.create("8268268268268268", "t826_qy")
	var qy := XTianqiQiyinEquip.make({"kind": "weapon", "seal": "zhan", "wtype": "剑", "true_seal": true, "grades": ["ji", "ji", "ji"], "affixes": []}, "zhengdao", rng)
	qy["instanceId"] = "r1_qy_w1"
	# 槽 0: 原生不可重铸；槽 1: 缺 tier 的旧吸取条；槽 2: 显式 tier=3 的吸取条
	var affs: Array = qy.qiyin.affixes
	if affs.size() < 3:
		while affs.size() < 3:
			affs.append({"key": "atk", "tier": 4, "grade": "perfect", "extra": {}})
	affs[0] = {"key": "atk", "tier": 4, "grade": "perfect", "extra": {}}
	affs[1] = {"key": "mat", "grade": "normal", "extra": {}, "absorbed": true}  # 故意缺 tier
	affs[2] = {"key": "agi", "tier": 3, "grade": "fine", "extra": {}, "absorbed": true}
	qy.qiyin.affixes = affs
	s.gear.append(qy)
	# 原生槽拒绝重铸
	var err_native := XTianqiReforge.reforge(s, qy, 0, func(): return 0.5, true)
	# 缺 tier 槽费用应与显式 4 阶一致
	var price_missing := XTianqiReforge.price_of(s, qy, 1)
	var price_t4 := XTianqiMoney.reforge_price(s, qy, {"key": "mat", "tier": 4, "grade": "normal"}) if XTianqiMoney.reforge_on(s) else XTianqiReforge.cost({"tier": 4})
	# 重铸缺 tier 槽：写回 tier 必须是 4，且产出词条在 4 阶表内可用
	var res_miss := XTianqiReforge.reforge(s, qy, 1, func(): return 0.5, true)
	var ok_miss: bool = res_miss.has("ok")
	var e_miss: Dictionary = res_miss.get("ok", {})
	var slot := XTianqiAffixRoll.slot_key(qy)
	var avail_miss: bool = ok_miss and int(e_miss.get("tier", 0)) == T.MAX_TIER and T.available_for(str(e_miss.get("key", "")), int(e_miss.get("tier", 0)), slot, "shenhua")
	# 重铸显式 tier=3 槽：写回 tier 必须是 3 且在 3 阶表内可用
	var res_t3 := XTianqiReforge.reforge(s, qy, 2, func(): return 0.5, true)
	var ok_t3: bool = res_t3.has("ok")
	var e_t3: Dictionary = res_t3.get("ok", {})
	var avail_t3: bool = ok_t3 and int(e_t3.get("tier", 0)) == 3 and T.available_for(str(e_t3.get("key", "")), 3, slot, "shenhua")
	_check("r1_p1_3_qiyin_reforge_unified_tier",
		err_native.has("error") and price_missing == price_t4 and avail_miss and avail_t3,
		{"err_native": err_native, "price": [price_missing, price_t4], "e_miss": e_miss, "e_t3": e_t3})


func _test_r1_p1_migration_rollback_and_empty() -> void:
	# P1-4a: 关 UNCAP_ACTIONS 首次载入不得迁移旧词条，也不写 tq_affix_v
	var s := _tq_state([1, 2, 3, 4])
	var good_nk := _make_gear("armor", 9, 12, 65, [{"key": "reaction", "tier": 3, "grade": "perfect", "extra": {}}], "r1_mig_nk")
	var bad_head := _make_gear("armor", 3, 12, 75, [{"key": "reaction", "tier": 4, "grade": "perfect", "extra": {}}], "r1_mig_hd")
	s.gear = [good_nk, bad_head]
	var snap := s.to_dict()
	XTianqiLedger.UNCAP_ACTIONS = false
	var s_off := XState.from_dict(snap.duplicate(true))
	var off_untouched: bool = str(s_off.gear[0].tianqi_affixes[0].key) == "reaction" and int(s_off.gear[0].tianqi_affixes[0].tier) == 3 \
		and str(s_off.gear[1].tianqi_affixes[0].key) == "reaction" \
		and not s_off.gear[0].has("tq_affix_v") and not s_off.gear[1].has("tq_affix_v")
	_check("r1_p1_4_off_first_load_no_mig", off_untouched, [s_off.gear[0].tianqi_affixes, s_off.gear[1].tianqi_affixes, s_off.gear[1].get("tq_affix_v")])

	# P1-4b: 开开关迁移并保存后，再关开关读档必须完整还原原条与原阶位
	XTianqiLedger.UNCAP_ACTIONS = true
	var s_on := XState.from_dict(snap.duplicate(true))
	var saved_after_mig := s_on.to_dict()
	XTianqiLedger.UNCAP_ACTIONS = false
	var s_back := XState.from_dict(saved_after_mig.duplicate(true))
	XTianqiLedger.UNCAP_ACTIONS = true
	var rolled_back: bool = str(s_back.gear[0].tianqi_affixes[0].key) == "reaction" and int(s_back.gear[0].tianqi_affixes[0].tier) == 3 \
		and str(s_back.gear[1].tianqi_affixes[0].key) == "reaction" and int(s_back.gear[1].tianqi_affixes[0].tier) == 4 \
		and not s_back.gear[0].has("tq_affix_v") and not s_back.gear[1].has("tq_affix_v")
	_check("r1_p1_4_rollback_after_save", rolled_back, [s_back.gear[0].tianqi_affixes, s_back.gear[1].tianqi_affixes, s_back.gear[1].get("tq_affix_v")])

	var kit := preload("res://tests/lib/tq_save_kit.gd").new("t826_r1_migration")
	XState._become_current(XState.from_dict(snap.duplicate(true)))
	var did_save := kit.save()
	XTianqiAffixRoll.MIGRATE_ACTION_AFFIXES = false
	var from_disk := kit.reload() if did_save else null
	XTianqiAffixRoll.MIGRATE_ACTION_AFFIXES = true
	var restored_gear := {}
	if from_disk != null:
		for gear in from_disk.gear:
			restored_gear[str(gear.get("instanceId", ""))] = gear
	var restored_neck: Dictionary = restored_gear.get("r1_mig_nk", {})
	var restored_head: Dictionary = restored_gear.get("r1_mig_hd", {})
	_check("r1_p1_4_saved_backup_restores_from_disk",
		from_disk != null and restored_neck.get("tianqi_affixes") == JSON.parse_string(JSON.stringify(good_nk.tianqi_affixes))
		and restored_head.get("tianqi_affixes") == JSON.parse_string(JSON.stringify(bad_head.tianqi_affixes))
		and not restored_neck.has("tq_affix_bak") and not restored_head.has("tq_affix_v"),
		{"saved": did_save, "loaded": from_disk != null, "neck": restored_neck.get("tianqi_affixes"), "head": restored_head.get("tianqi_affixes")})
	kit.teardown()

	# P1-4c: 独立迁移开关 MIGRATE_ACTION_AFFIXES=false（UNCAP_ACTIONS=true）同样阻断首次迁移并支持已迁移档回退
	XTianqiLedger.UNCAP_ACTIONS = true
	XTianqiAffixRoll.MIGRATE_ACTION_AFFIXES = false
	var s_ind_off := XState.from_dict(snap.duplicate(true))
	var s_ind_rb := XState.from_dict(saved_after_mig.duplicate(true))
	XTianqiAffixRoll.MIGRATE_ACTION_AFFIXES = true
	var ind_ok: bool = str(s_ind_off.gear[1].tianqi_affixes[0].key) == "reaction" and not s_ind_off.gear[1].has("tq_affix_v") \
		and str(s_ind_rb.gear[0].tianqi_affixes[0].key) == "reaction" and int(s_ind_rb.gear[0].tianqi_affixes[0].tier) == 3 \
		and str(s_ind_rb.gear[1].tianqi_affixes[0].key) == "reaction" and not s_ind_rb.gear[1].has("tq_affix_bak")
	_check("r1_p1_4_independent_migration_switch", ind_ok, [s_ind_off.gear[1].tianqi_affixes, s_ind_rb.gear[0].tianqi_affixes, s_ind_rb.gear[1].tianqi_affixes])

	# P1-4d: 无候选时不丢装备、不报错、保留原条且不写完成版本号 tq_affix_v=1
	var s_full := _tq_state([1, 2, 3, 4])
	var all_cands := []
	for lay in ["legendary", "special", "base"]:
		for ck in T.candidates(lay, T.slot_group("head")):
			if not all_cands.has(ck) and not bool(T.affix(ck).get("rare", false)):
				all_cands.append({"key": ck, "tier": 4, "grade": "normal", "extra": {}})
	all_cands.append({"key": "reaction", "tier": 4, "grade": "perfect", "extra": {}})
	var crowded_head := _make_gear("armor", 3, 12, 75, all_cands, "r1_mig_empty")
	s_full.gear = [crowded_head]
	var s_full_loaded := XState.from_dict(s_full.to_dict())
	var g_full: Dictionary = s_full_loaded.gear[0]
	_check("r1_p1_4_no_candidates_keeps_and_unversioned",
		str(g_full.tianqi_affixes[-1].key) == "reaction" and int(g_full.get("tq_affix_v", 0)) < 1,
		{"last": g_full.tianqi_affixes[-1], "ver": g_full.get("tq_affix_v", 0)})


func _test_r1_p2_human_power_and_liuying_overload() -> void:
	# P2-2: 人族战力预估与 XPower 口径对齐（开关开不重复加旧九九六行动数；回退按 3D 7% 加）
	var prev_pow := XConfig.flag("codexPowerEnabled")
	XConfig.set_flag("codexPowerEnabled", true)
	var s := _tq_state([1, 2, 3, 4])
	var a := s.actor(1)
	a.change_level(50)
	var rd := XRace.data(s, a)
	rd["race"] = 2
	rd["rank"] = 7
	XRace.sync(s, a)
	XRaceBattle.TIANQI_HUMAN_996 = false
	var extra_on := XRaceBattle.power_human_extra_actions(a)
	var p_on := float(XPower.actor(a, true).get("parts", [0.0])[0])
	XRaceBattle.TIANQI_HUMAN_996 = true
	var extra_off := XRaceBattle.power_human_extra_actions(a)
	var p_off := float(XPower.actor(a, true).get("parts", [0.0])[0])
	XRaceBattle.TIANQI_HUMAN_996 = false
	XConfig.set_flag("codexPowerEnabled", prev_pow)
	_check("r1_p2_2_human_power_aligned",
		is_equal_approx(extra_on, 0.0) and is_equal_approx(extra_off, 0.07) and p_on > 0.0 and absf(p_on / maxf(1.0, p_off) - 1.0) < 0.05,
		{"extra_on": extra_on, "extra_off": extra_off, "p_on": p_on, "p_off": p_off})

	# P2-4: 流萤未学过载（<20级）天火／完全燃烧不吃 +10%，已学过载吃 +10%；卡面描述与大厅来源文案准确
	var s2 := _tq_state([179, 2, 3, 4])
	var ly := s2.actor(179)
	ly.change_level(10)
	XLiuying.sync(ly, s2)
	ly.forget_skill(XLiuying.GUO_ZAI)
	var e := XEnemy.new().setup(1, 30, 1.0)
	var sk_th := _find_skill(ly, XLiuying.TIANHUO)
	var ops_no := XLiuying.tq_ops(sk_th, ly, e)
	var m_no := 1.0
	for op in ops_no:
		if str(op.get("field", "")) == "finalMultiplier":
			m_no *= float(op.get("value", 1.0))
	ly.learn_skill(XLiuying.GUO_ZAI)
	var ops_yes := XLiuying.tq_ops(sk_th, ly, e)
	var m_yes := 1.0
	for op in ops_yes:
		if str(op.get("field", "")) == "finalMultiplier":
			m_yes *= float(op.get("value", 1.0))
	var d_th := "\n".join(PackedStringArray(XTianqiSkills.spec(XLiuying.TIANHUO).get("desc", [])))
	var d_rs := "\n".join(PackedStringArray(XTianqiSkills.spec(XLiuying.RANSHAO).get("desc", [])))
	_check("r1_p2_4_liuying_overload_check_and_desc",
		absf(m_yes / maxf(1e-6, m_no) - 1.10) < 1e-4
		and d_th.contains("习得过载") and not d_th.contains("10%再放")
		and d_rs.contains("习得过载"),
		{"ratio": m_yes / maxf(1e-6, m_no), "d_th": d_th, "d_rs": d_rs})
