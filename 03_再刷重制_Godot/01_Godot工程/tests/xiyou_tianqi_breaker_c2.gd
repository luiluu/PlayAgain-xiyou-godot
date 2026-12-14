extends Node
## 【小A·T773 C2】破印兵器余下 21 把机制＋22～31 层掉落与破印铁＋大厅 EV054 铸兵台＋48 份 XHelpCard 详情探针＋T687 装配验证＋西游档零改动回归。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const B := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")
const L := preload("res://modes/xiyou/core/tianqi_ledger.gd")
const CT := preload("res://tests/virtual_player/c_tier.gd")

var results: Array = []


class MockHost:
	extends RefCounted
	var queue: Array = []
	var texts: Array = []
	func show_text(_face: String, _idx: int, lines: Array) -> void:
		texts.append(lines)
	func show_text_with_choices(_face: String, _idx: int, lines: Array, _labels: Array, cancel_idx: int) -> int:
		texts.append(lines)
		return int(queue.pop_front()) if not queue.is_empty() else cancel_idx
	func open_shop(_goods: Array, _purchase_only: bool) -> void:
		pass


func _ready() -> void:
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _weak() -> Array:
	return XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 5)


func _state(tianqi := true) -> XState:
	var lineup := _weak()
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
		s.flags.tianqi["line"] = "war"
	else:
		s = XState.new()
	XState.current = s
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	for id in lineup:
		var a := s.actor(id)
		a.keep_unequippable = true
		a.change_level_mv(80)
		a.add_param(0, 100000.0)
		a.add_param(1, 10000.0)
		a.add_param(2, 5000.0)
		a.add_param(4, 5000.0)
		a.recover_all()
	return s


func _fight(s: XState, troop_id := 0, rule := "") -> XBattleLogic:
	var tid := troop_id
	if tid <= 0:
		for t0 in range(2, 40):
			var probe := XBattleLogic.new()
			probe.setup(t0, s)
			if probe.alive(probe.enemies).size() >= 2:
				tid = t0
				break
	if tid <= 0:
		tid = 2
	if rule != "":
		XTianqiQiyinRule.prepare(rule)
	var lg := XBattleLogic.new()
	lg.setup(tid, s)
	for e in lg.enemies:
		e.horseman = {}
		e._rates = [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]
		e.add_param(0, 1e10)
		e.param_mark_dirty()
		e.refresh_passive()
		e.param_refresh()
		e.recover_all()
	XAlienBattle.start(lg)
	return lg


func _rng(seed_v := 7732) -> Callable:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	return func(): return r.randf()


func _put(a: XActor, slot: int, it) -> void:
	a.equips[slot] = it
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()


func _wear(s: XState, a: XActor, key: String, stage := "seal") -> Dictionary:
	var it := B.make(key, stage, s, _rng())
	s.register_gear(it)
	XTianqiAffixRoll.set_affixes(it, [])
	_put(a, 0, it)
	return it


func _skill(id := 98801, type := 1, scope := 1, elem := 1, mp := 0, tp := 0, rep := 1) -> Dictionary:
	return {
		"id": id, "name": "T773C2_%d" % id, "scope": scope, "hitType": 1, "successRate": 100, "repeats": rep,
		"stypeId": 1, "mpCost": mp, "tpCost": tp, "tpGain": 0, "effects": [], "note": "", "meta": {}, "speed": 0,
		"occasion": 1, "animationId": 0, "requiredWtypeId1": 0, "requiredWtypeId2": 0,
		"damage": {"type": type, "elementId": elem, "critical": true, "variance": 0, "formula": "1000",
			"formulaProgram": {"version": 1, "status": "pure", "locals": ["value"], "source": {"sha256": "t773c2_%d" % id},
				"steps": [{"op": "set", "name": "value", "value": {"op": "literal", "value": 1000.0}}], "result": "value"}}
	}


func _sum(ops: Array, field: String) -> float:
	var v := 0.0
	for o in ops:
		if str(o.field) == field and str(o.op) == "add":
			v += float(o.value)
	return v


func _run() -> void:
	XMessageBox.auto = true
	seed(7732)
	TestEnv.isolate("xiyou_tianqi_breaker_c2")
	_dir1_combo()
	_dir2_heavy()
	_dir3_execute()
	_dir4_elem()
	_dir5_tactics()
	_dir6_tank()
	_drops_22_31()
	await _ev54_forge()
	_help_card_probe()
	_t687_readiness()
	_xiyou_zero()
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", x.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 方向一：飞蝗、掠影刃、连珠弩 ----

func _dir1_combo() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	var ally: XActor = s.members()[1]
	# 1) 飞蝗：普攻/单体技追加 15% 暗镖，每回合限 2 次，不触发再释放、不自触发
	_wear(s, a, "feihuang")
	var lg := _fight(s)
	lg.start_turn()
	var t: XEnemy = lg.alive(lg.enemies)[0]
	var sk := _skill(98811, 1, 1)
	var d1 := lg.act(a, sk, t).filter(func(x): return x is Dictionary and bool(x.get("breaker_derived", false)))
	var d2 := lg.act(a, sk, t).filter(func(x): return x is Dictionary and bool(x.get("breaker_derived", false)))
	var d3 := lg.act(a, sk, t).filter(func(x): return x is Dictionary and bool(x.get("breaker_derived", false)))
	_check("feihuang_dart_cap2", d1.size() == 1 and d2.size() == 1 and d3.is_empty(), [d1.size(), d2.size(), d3.size()])
	_check("feihuang_no_self_loop", B.deriving == 0 and int(B._unit(lg, a).dart_used) == 2)
	B.finish(lg)

	# 2) 掠影刃：主动命中叠急影（敏捷 +3%、伤害 +4%，上限 4 层，至下回合末过期）
	_wear(s, a, "lueyingren")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var agi0 := a.agi
	for _i in 6:
		lg.act(a, sk, t)
	var un1: Dictionary = B._unit(lg, a)
	_check("lueying_stack4", int(un1.shadow_stacks) == 4 and a.agi > agi0 and absf(_sum(B.damage_ops(sk, a, t), "finalAdd") - 0.16) < 1e-9, [un1, agi0, a.agi])
	lg.end_turn()
	_check("lueying_keep_next_turn", int(B._unit(lg, a).shadow_stacks) == 4)
	lg.start_turn()
	lg.end_turn()
	_check("lueying_expire_after_next", int(B._unit(lg, a).shadow_stacks) == 0 and absf(a.agi - agi0) <= 1.0, [B._unit(lg, a), agi0, a.agi])
	B.finish(lg)

	# 3) 连珠弩：队友单体攻击技后自动补射 70% 冷箭，黑印 5 招下不占施法次数，每回合限 2 次
	_put(a, 0, null)
	_wear(s, ally, "lianzhunu")
	lg = _fight(s, 0, "hei")
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var used0 := int(XTianqiQiyinRule.fight(lg).get("skills_used", 0))
	var b1 := lg.act(a, sk, t).filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "连珠冷箭")
	var used1 := int(XTianqiQiyinRule.fight(lg).get("skills_used", 0))
	var b2 := lg.act(a, sk, t).filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "连珠冷箭")
	var b3 := lg.act(a, sk, t).filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "连珠冷箭")
	_check("lianzhunu_bolt_cap2", b1.size() == 1 and b2.size() == 1 and b3.is_empty() and float(b1[0].hp) > 0.0, [b1.size(), b2.size(), b3.size()])
	_check("lianzhunu_hei_no_cost", used1 == used0 + 1 and int(XTianqiQiyinRule.fight(lg).get("skills_used", 0)) == used0 + 3, [used0, used1, XTianqiQiyinRule.fight(lg).get("skills_used", 0)])
	B.finish(lg)


# ---- 方向二：裂山槌、破城、轰雷筒、贯岳 ----

func _dir2_heavy() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	var sk := _skill(98821, 1, 1)
	# 4) 裂山槌：首回合或上回合防御/未攻击蓄势 +20% 伤并回 15 TP
	_wear(s, a, "lieshanchui")
	var lg := _fight(s)
	lg.start_turn()
	var t: XEnemy = lg.alive(lg.enemies)[0]
	_check("lieshan_t1_poise", absf(_sum(B.damage_ops(sk, a, t), "normalAdd") - 0.20) < 1e-9)
	a.tp = 0.0
	lg.act(a, sk, t)
	_check("lieshan_t1_tp", a.tp >= 15.0, a.tp)
	lg.end_turn()
	lg.start_turn()
	_check("lieshan_t2_no_poise", _sum(B.damage_ops(sk, a, t), "normalAdd") == 0.0)
	lg.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), a)
	lg.end_turn()
	lg.start_turn()
	_check("lieshan_after_guard", absf(_sum(B.damage_ops(sk, a, t), "normalAdd") - 0.20) < 1e-9)
	B.finish(lg)

	# 5) 破城：高耗技无视 12% 防（计入总上限）＋+15% 伤
	_wear(s, a, "pocheng")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var low_sk := _skill(98822, 1, 1, 1, 10, 0)
	var hi_tp := _skill(98823, 1, 1, 1, 0, 35)
	_check("pocheng_low_no", _sum(B.damage_ops(low_sk, a, t), "normalAdd") == 0.0 and B.def_ignore_rate(a, t, low_sk, {"tianqi_logic": lg}) == 0.0)
	_check("pocheng_hi_tp", absf(_sum(B.damage_ops(hi_tp, a, t), "normalAdd") - 0.15) < 1e-9 and absf(B.def_ignore_rate(a, t, hi_tp, {"tianqi_logic": lg}) - 0.12) < 1e-9)
	var d_hi := XDamage.calculate(hi_tp, a, t, {"tianqi_logic": lg, "preview": true, "variance": false})
	var di: Dictionary = d_hi.breakdown.row.get("defIgnore", {})
	_check("pocheng_in_def_cap", bool(di.get("active", false)) and float(di.get("quota_p", 0.0)) >= 0.12 - 1e-6 and float(di.get("quota_p", 0.0)) <= float(di.get("cap", 0.45)) + 1e-6, di)
	B.finish(lg)

	# 6) 轰雷筒：奇数回合 +18% 并溅射随机 1 名其他敌人 25%；上回合未放伤害技顺延
	_wear(s, a, "hongleitong")
	lg = _fight(s)
	lg.start_turn()  # turn 1 (odd)
	t = lg.alive(lg.enemies)[0]
	_check("honglei_odd_dmg", absf(_sum(B.damage_ops(sk, a, t), "normalAdd") - 0.18) < 1e-9)
	var spl := lg.act(a, sk, t).filter(func(x): return x is Dictionary and bool(x.get("breaker_derived", false)))
	_check("honglei_splash_other", spl.size() == 1 and not is_same(spl[0].target, t) and float(spl[0].hp) > 0.0, spl)
	lg.end_turn()
	lg.start_turn()  # turn 2 (even), turn 1 acted -> not ready
	_check("honglei_even_off", _sum(B.damage_ops(sk, a, t), "normalAdd") == 0.0)
	# turn 2 doesn't cast skill -> carry over to turn 3/4
	lg.end_turn()
	lg.start_turn()  # turn 3 (odd)
	lg.end_turn()  # didn't cast on turn 3 -> carry over to turn 4 (even)!
	lg.start_turn()  # turn 4 (even)
	_check("honglei_carryover_even", absf(_sum(B.damage_ops(sk, a, t), "normalAdd") - 0.18) < 1e-9)
	B.finish(lg)

	# 7) 贯岳：单段或蓄势首招 +18% 并无视 12% 防
	_wear(s, a, "guanyue")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var single_sk := _skill(98824, 1, 1, 1, 0, 0, 1)
	var multi_sk := _skill(98825, 1, 1, 1, 0, 0, 3)
	_check("guanyue_single", absf(_sum(B.damage_ops(single_sk, a, t), "finalAdd") - 0.18) < 1e-9 and absf(B.def_ignore_rate(a, t, single_sk, {"tianqi_logic": lg}) - 0.12) < 1e-9)
	lg.act(a, single_sk, t)
	lg.end_turn()
	lg.start_turn()  # turn 2 after attacking -> not poised
	_check("guanyue_multi_no_poise", _sum(B.damage_ops(multi_sk, a, t), "finalAdd") == 0.0 and B.def_ignore_rate(a, t, multi_sk, {"tianqi_logic": lg}) == 0.0)
	_check("guanyue_single_still_on", absf(_sum(B.damage_ops(single_sk, a, t), "finalAdd") - 0.18) < 1e-9)
	B.finish(lg)


# ---- 方向三：断息、沉铁剑、开膛斧 ----

func _dir3_execute() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	var sk := _skill(98831, 1, 1)
	# 8) 断息：<35% 血 +20%，击倒回 15% MP + 15 TP（每回合限 1 次）
	_wear(s, a, "duanxi")
	var lg := _fight(s)
	lg.start_turn()
	var t: XEnemy = lg.alive(lg.enemies)[0]
	_check("duanxi_full_no", _sum(B.damage_ops(sk, a, t), "finalAdd") == 0.0)
	t.hp = floorf(t.mhp * 0.30)
	_check("duanxi_low_20", absf(_sum(B.damage_ops(sk, a, t), "finalAdd") - 0.20) < 1e-9)
	t.hp = 1.0
	a.mp = 0.0
	a.tp = 0.0
	lg.act(a, sk, t)
	_check("duanxi_kill_restore", a.mp >= floorf(a.mmp * 0.15) and a.tp >= 15.0, [a.mp, a.mmp, a.tp])
	var t2: XEnemy = lg.alive(lg.enemies)[0]
	t2.hp = 1.0
	var mp_after1 := a.mp
	var tp_after1 := a.tp
	lg.act(a, sk, t2)
	_check("duanxi_kill_once_per_turn", a.mp == mp_after1 and a.tp == tp_after1, [a.mp, mp_after1, a.tp, tp_after1])
	B.finish(lg)

	# 9) 沉铁剑：灰印禁暴下照常转伤，<40% 血额外无视 10% 防
	_wear(s, a, "chentiejian")
	lg = _fight(s, 0, "hui")
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	_check("chentie_hui_no_crit", lg.item_cri(a, sk, t) == 0.0 and B.crit_bonus(a) > 0.0 and _sum(B.damage_ops(sk, a, t), "finalAdd") > 0.0, [B.crit_bonus(a)])
	_check("chentie_full_no_pen", B.def_ignore_rate(a, t, sk, {"tianqi_logic": lg}) == 0.0)
	t.hp = floorf(t.mhp * 0.35)
	_check("chentie_low_pen10", absf(B.def_ignore_rate(a, t, sk, {"tianqi_logic": lg}) - 0.10) < 1e-9)
	B.finish(lg)

	# 10) 开膛斧：每损 15% 血 +4%（封顶 +20%），击倒后下回合首攻无视 15% 防
	_wear(s, a, "kaitangfu")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	t.hp = floorf(t.mhp * 0.50)  # 损 50% -> 3 档 -> +12%
	_check("kaitang_50pct", absf(_sum(B.damage_ops(sk, a, t), "finalAdd") - 0.12) < 1e-9, _sum(B.damage_ops(sk, a, t), "finalAdd"))
	t.hp = 1.0  # 损 ~100% -> 封顶 +20%
	_check("kaitang_cap20", absf(_sum(B.damage_ops(sk, a, t), "finalAdd") - 0.20) < 1e-9)
	lg.act(a, sk, t)
	lg.end_turn()
	lg.start_turn()
	t2 = lg.alive(lg.enemies)[0]
	_check("kaitang_next_pen15", absf(B.def_ignore_rate(a, t2, sk, {"tianqi_logic": lg}) - 0.15) < 1e-9)
	lg.act(a, sk, t2)
	_check("kaitang_next_pen_spent", B.def_ignore_rate(a, t2, sk, {"tianqi_logic": lg}) == 0.0)
	B.finish(lg)


# ---- 方向四：余烬枝、万象残页、燃霜、千针匣 ----

func _dir4_elem() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	# 11) 余烬枝：元素异常目标对应系抗性 −10%（2 回合不叠加、不穿免疫），持续伤害 +15%
	_wear(s, a, "yujinzhi")
	var lg := _fight(s)
	lg.start_turn()
	var t: XEnemy = lg.alive(lg.enemies)[0]
	B.on_ailment_applied(lg, a, t, 2)
	B.on_ailment_applied(lg, a, t, 2)  # 不叠加
	_check("yujin_res_down", absf(B.apply_elem_res_down(t, 2, 1.0, {"tianqi_logic": lg}) - 1.10) < 1e-9 and B.apply_elem_res_down(t, 2, 0.0, {"tianqi_logic": lg}) == 0.0)
	_check("yujin_dot_bonus", absf(B.dot_mult(a) - 1.15) < 1e-9)
	var d_rec := XTianqiElementEffects.dot_record(t, 1000.0, a, 2)
	_check("yujin_dot_record", absf(float(d_rec.raw) - 1150.0) < 1e-6, d_rec)
	lg.end_turn()
	_check("yujin_res_turn1", absf(B.apply_elem_res_down(t, 2, 1.0, {"tianqi_logic": lg}) - 1.10) < 1e-9)
	lg.end_turn()
	_check("yujin_res_expire", absf(B.apply_elem_res_down(t, 2, 1.0, {"tianqi_logic": lg}) - 1.0) < 1e-9)
	B.finish(lg)

	# 12) 万象残页：与上回合不同系 +15% 伤＋返还 15% 消耗
	_wear(s, a, "wanxiangcanye")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var fire_sk := _skill(98841, 1, 1, 2, 100, 0)
	var ice_sk := _skill(98842, 1, 1, 3, 100, 0)
	lg.act(a, fire_sk, t)
	lg.end_turn()
	lg.start_turn()
	_check("wanxiang_same_no", _sum(B.damage_ops(fire_sk, a, t), "normalAdd") == 0.0)
	_check("wanxiang_diff_15", absf(_sum(B.damage_ops(ice_sk, a, t), "normalAdd") - 0.15) < 1e-9)
	a.mp = 1000.0
	lg.act(a, ice_sk, t)
	_check("wanxiang_refund15", absf(a.mp - 915.0) <= 1.0, a.mp)
	B.finish(lg)

	# 13) 燃霜：火/冰双系取优、命中弱点 +15%、35% 概率挂 2 回合灼烧或冻伤
	_wear(s, a, "ranshuang")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var phys_sk := _skill(98843, 1, 1, 1)
	var es := B.extra_elements(a, t, phys_sk, [1])
	_check("ranshuang_extra_elems", es.has(2) and es.has(3), es)
	_check("ranshuang_weak15", absf(B.weak_hit_add(a, t, 2, "weak", 1.5, {"tianqi_logic": lg}) - 0.15) < 1e-9)
	var applied_any := false
	for _k in 40:
		lg.act(a, phys_sk, t)
		if t.state_ids.has(XTianqiElementEffects.ST_BURN) or t.state_ids.has(B.ST_FROSTBITE):
			applied_any = true
			break
	_check("ranshuang_burn_or_frost", applied_any, t.state_ids)
	# 验证冻伤回合末持续伤
	t.add_state(B.ST_FROSTBITE)
	B._store(lg).frost_dot[t] = {"tick": 500.0, "src": a, "elem": 3}
	var hp0 := t.hp
	var dlogs := []
	B.tick_dot(lg, t, dlogs)
	_check("ranshuang_frost_tick", t.hp < hp0 and dlogs.size() >= 1, [hp0, t.hp, dlogs.size()])
	B.finish(lg)

	# 14) 千针匣：每减益/DOT +5%（封顶 +20%），技能命中延长 1 个非永久减益 1 回合（每目标每回合限 1 次）
	_wear(s, a, "qianzhenxia")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	t.add_state(XTianqiElementEffects.ST_BURN)
	t.state_turns[XTianqiElementEffects.ST_BURN] = 2
	t.add_state(XTianqiElementEffects.ST_SLOW)
	t.state_turns[XTianqiElementEffects.ST_SLOW] = 2
	t.add_state(B.ST_FROSTBITE)
	t.state_turns[B.ST_FROSTBITE] = 2
	t.buffs[2] = -1
	t.buff_turns[2] = 2
	t.buffs[3] = -1
	t.buff_turns[3] = 2
	_check("qianzhen_cap20", absf(_sum(B.damage_ops(phys_sk, a, t), "finalAdd") - 0.20) < 1e-9, _sum(B.damage_ops(phys_sk, a, t), "finalAdd"))
	var sum_before := int(t.state_turns.get(XTianqiElementEffects.ST_BURN, 0)) + int(t.state_turns.get(XTianqiElementEffects.ST_SLOW, 0)) + int(t.state_turns.get(B.ST_FROSTBITE, 0)) + int(t.buff_turns[2]) + int(t.buff_turns[3])
	lg.act(a, phys_sk, t)
	var sum_after1 := int(t.state_turns.get(XTianqiElementEffects.ST_BURN, 0)) + int(t.state_turns.get(XTianqiElementEffects.ST_SLOW, 0)) + int(t.state_turns.get(B.ST_FROSTBITE, 0)) + int(t.buff_turns[2]) + int(t.buff_turns[3])
	lg.act(a, phys_sk, t)
	var sum_after2 := int(t.state_turns.get(XTianqiElementEffects.ST_BURN, 0)) + int(t.state_turns.get(XTianqiElementEffects.ST_SLOW, 0)) + int(t.state_turns.get(B.ST_FROSTBITE, 0)) + int(t.buff_turns[2]) + int(t.buff_turns[3])
	_check("qianzhen_extend_once", sum_after1 == sum_before + 1 and sum_after2 == sum_after1, [sum_before, sum_after1, sum_after2])
	B.finish(lg)


# ---- 方向五：点星铳、无声录、清净杖 ----

func _dir5_tactics() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	var ally: XActor = s.members()[1]
	var sk := _skill(98851, 1, 1)
	# 15) 点星铳：星标 2 回合，全队命中 +10%、暴伤 +15%
	_wear(s, a, "dianxingchong")
	var lg := _fight(s)
	lg.start_turn()
	var t: XEnemy = lg.alive(lg.enemies)[0]
	lg.act(a, sk, t)
	_check("dianxing_team_bonus", absf(B.target_hit_add(lg, ally, t) - 0.10) < 1e-9 and absf(B.target_crit_dmg_add(ally, t, {"tianqi_logic": lg}) - 0.15) < 1e-9)
	B.finish(lg)

	# 16) 无声录：默印双数回合沉默或普攻/防御援护最低血队友 6% HP + 8 TP，普攻命中回自身 10% MP
	_wear(s, a, "wushenglu")
	lg = _fight(s, 0, "mo")
	lg.start_turn()  # turn 1
	lg.end_turn()
	lg.start_turn()  # turn 2 (silent!)
	t = lg.alive(lg.enemies)[0]
	ally.hp = floorf(ally.mhp * 0.50)
	ally.tp = 0.0
	a.mp = 0.0
	var hp_before := ally.hp
	lg.act(a, a.attack_skill(), t)
	_check("wusheng_mo_aid_mp", ally.hp >= hp_before + floorf(ally.mhp * 0.06) and ally.tp >= 8.0 and a.mp >= floorf(a.mmp * 0.10), [ally.hp - hp_before, ally.tp, a.mp])
	B.finish(lg)

	# 17) 清净杖：普攻算技能、50% 驱散带减益队友 1 个可驱散减益（克白印不愈）、辅助技返 12% MP
	_wear(s, a, "qingjingzhang")
	lg = _fight(s, 0, "bai")
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	_check("qingjing_atk_skill", B.attack_as_skill(a, a.attack_skill()))
	var cleansed := false
	for _k in 30:
		ally.add_state(XTianqiElementEffects.ST_SLOW)
		lg.act(a, a.attack_skill(), t)
		if not ally.state_ids.has(XTianqiElementEffects.ST_SLOW):
			cleansed = true
			break
	_check("qingjing_cleanse_bai", cleansed)
	var heal_sk := _skill(98852, 3, 7, 0, 100, 0)
	a.mp = 1000.0
	lg.act(a, heal_sk, ally)
	_check("qingjing_support_refund12", absf(a.mp - 912.0) <= 1.0, a.mp)
	B.finish(lg)


# ---- 方向六：压阵枪、穿云弩、镇海杵、铁壁护腕 ----

func _dir6_tank() -> void:
	var s := _state()
	var a: XActor = s.members()[0]
	var ally: XActor = s.members()[1]
	var sk := _skill(98861, 1, 1)
	# 18) 压阵枪：最大生命 +10%，开战及每 3 回合护盾 8%，持盾 +12%
	_put(a, 0, null)
	var mhp0 := a.mhp
	_wear(s, a, "yazhenqiang")
	_check("yazhen_hp10", a.mhp > mhp0 * 1.08, [mhp0, a.mhp])
	var lg := _fight(s)
	var t: XEnemy = lg.alive(lg.enemies)[0]
	_check("yazhen_start_shield_dmg", a.shield >= floorf(a.mhp * 0.08) and absf(_sum(B.damage_ops(sk, a, t), "finalAdd") - 0.12) < 1e-9, [a.shield, a.mhp])
	a.shield = 0.0
	_check("yazhen_no_shield_no_dmg", _sum(B.damage_ops(sk, a, t), "finalAdd") == 0.0)
	lg.turn = 2
	lg.start_turn()  # turn 3 -> +8% shield
	_check("yazhen_turn3_shield", a.shield >= floorf(a.mhp * 0.08), a.shield)
	B.finish(lg)

	# 19) 穿云弩：受疗 +10%、护盾效果 +10%、主动命中附加护盾 25% 伤受主攻 50% 上限封顶
	_put(a, 0, null)
	var rec0 := a.sparam(2)
	var shb0 := a.shield_effect_bonus()
	_wear(s, a, "chuanyunnu")
	_check("chuanyun_rec_sh", a.sparam(2) > rec0 * 1.09 and absf(a.shield_effect_bonus() - (shb0 + 0.10)) < 1e-6, [rec0, a.sparam(2), shb0, a.shield_effect_bonus()])
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	a.shield = 1e9  # 极端巨盾检验攻击力 50% 封顶防爆表
	var logs := lg.act(a, sk, t)
	var hits := logs.filter(func(x): return x is Dictionary and x.has("breaker_shield_dmg"))
	var k_mult := XTianqiCombat.damage_mult(a, t)
	var cap_expected := maxf(1.0, floorf(floorf(maxf(a.atk, a.mat) * 0.50) * k_mult))
	_check("chuanyun_shield_capped", hits.size() == 1 and float(hits[0].breaker_shield_dmg) <= cap_expected + 1.0 and float(hits[0].breaker_shield_dmg) > 0.0, [hits, cap_expected])
	B.finish(lg)

	# 20) 镇海杵：最大生命 +10%，震印第 3 回合星坠扣 33% 血触发全队 5% 护盾，每 2 回合限 1 次
	_wear(s, a, "zhenhaichu")
	lg = _fight(s, 0, "zhen")
	a.shield = 0.0
	ally.shield = 0.0
	lg.turn = 2
	lg.start_turn()  # turn 3: 星坠扣 33% -> 镇海杵给全队护盾
	var want_sh := floorf(a.mhp * 0.05)
	_check("zhenhai_zhen_shield", a.shield >= want_sh and ally.shield >= want_sh, [a.shield, ally.shield, want_sh])
	# 同冷却内（第 4 回合）不重复触发
	a.shield = 0.0
	lg.turn = 4
	B.on_party_mechanic_loss(lg)
	_check("zhenhai_cooldown", a.shield == 0.0, a.shield)
	lg.turn = 5
	B.on_party_mechanic_loss(lg)
	_check("zhenhai_after_cd", a.shield >= want_sh, a.shield)
	B.finish(lg)

	# 21) 铁壁护腕：双防 +10%，>50% 血受敌直接攻击自动反击 80% 普攻并回自身 5% 血，每回合限 2 次、不触发再释放、沉默照反
	_put(a, 0, null)
	var def0 := a.def
	var mdf0 := a.mdf
	_wear(s, a, "tiebihuwan")
	_check("tiebi_def_mdf10", a.def > def0 * 1.08 and a.mdf > mdf0 * 1.08, [def0, a.def, mdf0, a.mdf])
	lg = _fight(s, 0, "mo")
	lg.start_turn()
	lg.end_turn()
	lg.start_turn()  # turn 2: 默印沉默
	var e: XEnemy = lg.alive(lg.enemies)[0]
	a.hp = floorf(a.mhp * 0.80)
	var hp_pre := a.hp
	var c1 := lg.act(e, e.attack_skill(), a).filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "铁壁反击")
	var c2 := lg.act(e, e.attack_skill(), a).filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "铁壁反击")
	var c3 := lg.act(e, e.attack_skill(), a).filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "铁壁反击")
	_check("tiebi_counter_cap2_in_silence", c1.size() == 1 and c2.size() == 1 and c3.is_empty() and float(c1[0].hp) > 0.0 and a.hp > hp_pre - 5000.0, [c1.size(), c2.size(), c3.size(), hp_pre, a.hp])
	lg.end_turn()
	lg.start_turn()
	a.hp = floorf(a.mhp * 0.40)  # <=50% 不反击
	var c_low := lg.act(e, e.attack_skill(), a).filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "铁壁反击")
	_check("tiebi_low_hp_no_counter", c_low.is_empty())
	B.finish(lg)


# ---- 22～31 层掉落与破印铁投放 ----

func _drops_22_31() -> void:
	var s := _state()
	# 1) 22～27 层试锋胚按层段分摊 6 方向（22→1/2, 24→3/4, 26→5/6）
	for row in [[167, 22, [1, 2]], [174, 24, [3, 4]], [184, 26, [5, 6]]]:
		s.map_id = int(row[0])
		var lg := _fight(s, 2)
		B.drop_roll_tape = [0.01, 0.0]
		var got := B.grant_battle(lg)
		var weps := got.filter(func(x): return x.type == "weapon")
		var ok := weps.size() == 1 and B.stage_of(weps[0].item) == "trial" and (row[2] as Array).has(int(B.weapon(str(weps[0].item.breaker.key)).direction))
		_check("drop_trial_f%d" % int(row[1]), ok, got)
		B.finish(lg)

	# 2) 28～30 层守层者掉落破印阶＋30 层掉破印铁
	for row in [[464, 28, [1, 2], false], [465, 29, [3, 4], false], [466, 30, [5, 6], true]]:
		s.map_id = 4
		var lg := _fight(s, int(row[0]))
		var iron_before := s.item_count(B.iron_id())
		B.drop_roll_tape = [0.01, 0.0, 0.01, 0.0]
		var got := B.grant_battle(lg)
		var weps := got.filter(func(x): return x.type == "weapon")
		var ok_w := weps.size() == 1 and B.stage_of(weps[0].item) == "seal" and (row[2] as Array).has(int(B.weapon(str(weps[0].item.breaker.key)).direction))
		var ok_i := (s.item_count(B.iron_id()) > iron_before) == bool(row[3])
		_check("drop_seal_f%d" % int(row[1]), ok_w and ok_i, [got, s.item_count(B.iron_id()) - iron_before])
		B.finish(lg)

	# 3) 31 层德颜天 7 位守护者/超级 Boss + 女娲（467）掉落破印阶与破印铁
	s.map_id = 148
	for tid in [125, 126, 816, 817, 818, 830, 831, 467]:
		var lg := _fight(s, tid)
		var iron_before := s.item_count(B.iron_id())
		B.drop_roll_tape = [0.01, 0.0, 0.01, 0.5]
		var got := B.grant_battle(lg)
		var weps := got.filter(func(x): return x.type == "weapon")
		_check("drop_f31_t%d" % tid, weps.size() == 1 and B.stage_of(weps[0].item) == "seal" and s.item_count(B.iron_id()) >= iron_before + 2, got)
		B.finish(lg)
	B.drop_roll_tape = []


# ---- 大厅 EV054 铸兵台定向兑换与原地升阶 ----

func _ev54_forge() -> void:
	var s := _state()
	# 20 层未解锁
	s.set_variable(20, 20)
	var m20 := XTianqiSecrets.ev54_menu(s).map(func(x): return str(x[0]))
	_check("ev54_f20_locked", m20.has("铸兵（第 21 层解锁）") and B.craft_trial_error(s, "feihuang") != "", m20)

	# 21 层解锁
	s.set_variable(20, 21)
	var m21 := XTianqiSecrets.ev54_menu(s).map(func(x): return str(x[0]))
	_check("ev54_f21_open", m21.has("铸兵"), m21)

	# 碎片不足拒铸不扣料
	s.items[2530] = 10
	var fail_c := B.craft_trial(s, "feihuang")
	_check("ev54_craft_no_mat", fail_c.has("error") and s.item_count(2530) == 10, fail_c)

	# 走 EV054 完整交互流：进铸兵 -> 铸造试锋胚 -> 方向1 -> 第2把飞蝗 -> 确认 -> 返回 -> 破印升阶 -> 选飞蝗 -> 确认 -> 离开
	s.items[2530] = 100
	s.items[B.iron_id()] = 10
	var host := MockHost.new()
	var breaker_idx := m21.find("铸兵")
	# 主菜单选铸兵 -> 铸兵选0(铸造) -> 方向0(方向1) -> 兵器1(飞蝗) -> 0(确认) -> 4(返回兵器) -> 6(返回方向) -> 1(破印升阶) -> 0(第一件试锋胚) -> 0(确认) -> 2(返回铸兵) -> m21末尾离开
	host.queue = [breaker_idx, 0, 0, 1, 0, 4, 6, 1, 0, 0, 2, m21.size() - 1]
	await XTianqiSecrets.run_ev54(host, s)
	var found := s.gear.filter(func(g): return g is Dictionary and str(B.mark_of(g).get("key", "")) == "feihuang")
	_check("ev54_flow_craft_and_upgrade", found.size() == 1 and B.stage_of(found[0]) == "seal" and (found[0].tianqi_affixes as Array).size() == 6 and XTianqiWeaponAbsorb.cap(found[0]) == 2, [found.size(), s.item_count(2530), s.item_count(B.iron_id())])
	_check("ev54_flow_cost_exact", s.item_count(2530) == 30 and s.item_count(B.iron_id()) == 4, [s.item_count(2530), s.item_count(B.iron_id())])

	# 缺破印铁拒升不吞人道意志碎片
	s.items[2530] = 100
	s.items[B.iron_id()] = 2
	var t_it: Dictionary = B.craft_trial(s, "zhenhaichu", _rng()).ok
	var shards_pre := s.item_count(2530)
	var up_fail := B.upgrade(s, t_it, _rng())
	_check("ev54_upgrade_no_iron_rollback", up_fail.has("error") and s.item_count(2530) == shards_pre and s.item_count(B.iron_id()) == 2 and B.stage_of(t_it) == "trial", up_fail)


# ---- 全 24 把 × 2 阶 XHelpCard.detail_rows 详情探针 ----

func _help_card_probe() -> void:
	var s := _state()
	var bad := []
	for w in B.all_weapons():
		for st in ["trial", "seal"]:
			var it := B.make(str(w.key), st, s, _rng(100 + int(w.wtype)))
			var rows := XHelpCard.detail_rows(it, 600.0)
			var joined := JSON.stringify(rows)
			if rows.is_empty() or joined.contains("<req_actors") or joined.contains("Element Amplify") or joined.contains("特效:") or not joined.contains(str(w.name)) or not joined.contains(str(w.desc).split("\n")[0]):
				bad.append([w.key, st, rows.size(), joined.substr(0, 160)])
	_check("help_card_48_clean", bad.is_empty(), bad.slice(0, 5))


# ---- T687 配装器与复量脚本全 24 把装配结算验证 ----

func _t687_readiness() -> void:
	var bad := []
	var s_base := _state()
	var aid := int(s_base.members()[0].actor_id)
	var gear: Dictionary = CT.floor_gears([aid], [30], 3, 6, 20261214, func(_f): return 75, "zhengdao")[30]
	for r in gear[aid]:
		r.slot = int(r.slot)
	gear[aid] = gear[aid].filter(func(r): return int(r.slot) != 0)
	for w in B.all_weapons():
		L.violations.clear()
		var s: XState = CT.build_state([aid], gear, 31, 75, 99, 20261214, 75.0, false, "zhengdao")
		var a: XActor = s.actor(aid)
		a.keep_unequippable = true
		var it := B.make(str(w.key), "seal", s, _rng(700 + int(w.wtype)))
		s.register_gear(it)
		_put(a, 0, it)
		a.recover_all()
		var lg := XBattleLogic.new()
		lg.setup(CT.dummy_troop(1), s)
		XAlienBattle.start(lg)
		var d = lg.alive(lg.enemies)[0]
		d.add_param(0, 1e10)
		d.recover_all()
		lg.start_turn()
		var pv := XDamage.preview_detail(_skill(98899, 1, 1), a, d, {"tianqi_logic": lg})
		lg.act(a, a.attack_skill(), d)
		lg.end_turn()
		if float(pv.value) <= 0.0 or not L.violations.is_empty():
			bad.append([w.key, pv.value, L.violations.duplicate()])
		lg.end_battle(0)
	_check("t687_all_24_weapons_ready", bad.is_empty(), bad.slice(0, 5))


# ---- 西游档零改动与开关回退 ----

func _xiyou_zero() -> void:
	var plain := _state(false)
	XState.current = plain
	_check("xiyou_no_iron_rec", XDB.rec("Items", B.iron_id()).is_empty())
	_check("xiyou_no_frost_rec", XDB.rec("States", B.ST_FROSTBITE).is_empty())
	_check("xiyou_ev54_no_breaker", XTianqiSecrets.ev54_breaker_menu(plain).is_empty())
	plain.map_id = 148
	var lg := _fight(plain, 125)
	B.drop_roll_tape = [0.0, 0.0, 0.0, 0.0]
	_check("xiyou_no_drop", B.grant_battle(lg).is_empty() and plain.item_count(B.iron_id()) == 0)
	B.drop_roll_tape = []
	B.finish(lg)
