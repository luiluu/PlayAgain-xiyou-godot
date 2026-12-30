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


var _fight_no := 0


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
	_fight_no += 1
	var lg := XBattleLogic.new()
	lg.setup(tid, s, XBattleRandom.create(XRandomStream.hex64(7732000 + _fight_no)))  # T891：每场固定种子，不再时红时绿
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
	_r1_p1_regressions()
	_r2_p1_regressions()
	_r3_p1_regressions()
	_r4_p1_regressions()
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
	var wx_same_n := float(XDamage.calculate(fire_sk, a, t, {"tianqi_logic": lg, "preview": true, "variance": false}).breakdown.row.normal)
	var wx_diff_n := float(XDamage.calculate(ice_sk, a, t, {"tianqi_logic": lg, "preview": true, "variance": false}).breakdown.row.normal)
	_check("wanxiang_same_no", absf(wx_same_n - 1.0) < 1e-9, wx_same_n)
	_check("wanxiang_diff_15", absf(wx_diff_n - 1.15) < 1e-9, wx_diff_n)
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
	# 让目标弱火(2)，确保物理主技经燃霜火/冰双系取优后由火系实际胜出并挂出灼烧
	var prev_deck_d4 := XTianqiElements.DECK
	XTianqiElements.DECK = false
	var d4_rec: Dictionary = XDB.rec("Enemies", t.enemy_id)
	var d4_saved: Array = d4_rec.traits.duplicate(true)
	d4_rec.traits = d4_rec.traits.filter(func(tr): return int(tr.get("code", 0)) != 11)
	d4_rec.traits.append({"code": 11, "dataId": 2, "value": 1.5})
	t.param_mark_dirty()
	t.refresh_passive()
	var applied_any := false
	for _k in 40:
		lg.act(a, phys_sk, t)
		if t.state_ids.has(XTianqiElementEffects.ST_BURN) or t.state_ids.has(B.ST_FROSTBITE):
			applied_any = true
			break
	d4_rec.traits = d4_saved
	t.param_mark_dirty()
	t.refresh_passive()
	XTianqiElements.DECK = prev_deck_d4
	_check("ranshuang_burn_or_frost", applied_any, t.state_ids.duplicate())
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
			if rows.is_empty() or joined.contains("<req_actors") or joined.contains("Element Amplify") or joined.contains("特效:") or not joined.contains(str(w.name)) or not joined.contains(B.desc_of(w).split("\n")[0]):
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


# ---- R1 返修专项回归（7 条 P1 ＋ P2-1／P2-6，去掉修复必红） ----

func _r1_p1_regressions() -> void:
	# P1-1 贯岳：AgainUse（passive_repeats 回退通路）掷中 2 段不吃贯岳加伤/穿防；蓄势首招例外照吃（T826 保留 5162 逆天难 5% AgainUse）
	var prev_u_gy := XTianqiLedger.UNCAP_ACTIONS
	XTianqiLedger.UNCAP_ACTIONS = false
	var s := _state()
	var a: XActor = s.members()[0]
	var ally: XActor = s.members()[1]
	_wear(s, a, "guanyue")
	a.learn_skill(5506)  # T978：5162 逆天难改仅魔法回响（AgainUseMf），改用保留 AgainUseAll:5 的 5506 梦寻秘境测战技回退通路
	a.refresh_passive()
	var lg := _fight(s)
	lg.start_turn()
	var t: XEnemy = lg.alive(lg.enemies)[0]
	var single_sk := _skill(98901, 1, 1, 1, 0, 0, 1)
	single_sk.damage.critical = false
	# 先在回合 1 出手一次并结束，使回合 2 不处于蓄势状态
	lg.act(a, single_sk, t)
	lg.end_turn()
	lg.start_turn()
	var saw_2hits := false
	var two_hit_no_bonus := true
	var one_hit_has_bonus := false
	var two_hit_detail := []
	for _k in 200:
		var logs := lg.act(a, single_sk, t)
		var hits := logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("breaker_derived", false)) and not bool(x.get("qiling_log", false)))
		if hits.size() == 1:
			var row1: Dictionary = hits[0].get("best_row", {})
			var di1: Dictionary = row1.get("defIgnore", {})
			if float(di1.get("quota_p", 0.0)) >= 0.12 - 1e-6 and float(row1.get("terminal", 1.0)) >= 1.18 - 1e-6:
				one_hit_has_bonus = true
		elif hits.size() >= 2:
			saw_2hits = true
			for h in hits:
				var rh: Dictionary = h.get("best_row", {})
				var dih: Dictionary = rh.get("defIgnore", {})
				if float(dih.get("quota_p", 0.0)) >= 0.12 - 1e-6 or float(rh.get("terminal", 1.0)) >= 1.18 - 1e-6:
					two_hit_no_bonus = false
					two_hit_detail.append([hits.size(), dih.get("quota_p", 0.0), rh.get("terminal", 1.0)])
			if one_hit_has_bonus:
				break
	_check("p1_1_guanyue_again_use_2hits_no_bonus", saw_2hits and two_hit_no_bonus and one_hit_has_bonus, [saw_2hits, two_hit_no_bonus, one_hit_has_bonus, two_hit_detail])
	# 蓄势例外：防御后下回合首招即使 AgainUse 掷中 2 段，仍保留贯岳 +18% / 12% 穿防
	var saw_poise_2hits := false
	var poise_2hit_ok := false
	for _k in 200:
		lg.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), a)
		lg.end_turn()
		lg.start_turn()
		var logs_p := lg.act(a, single_sk, t)
		var hits_p := logs_p.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("breaker_derived", false)) and not bool(x.get("qiling_log", false)))
		if hits_p.size() >= 2:
			saw_poise_2hits = true
			var rh0: Dictionary = hits_p[0].get("best_row", {})
			var di0: Dictionary = rh0.get("defIgnore", {})
			poise_2hit_ok = float(di0.get("quota_p", 0.0)) >= 0.12 - 1e-6 and float(rh0.get("terminal", 1.0)) >= 1.18 - 1e-6
			break
	_check("p1_1_guanyue_poise_2hits_keeps_bonus", saw_poise_2hits and poise_2hit_ok, [saw_poise_2hits, poise_2hit_ok])
	B.finish(lg)
	XTianqiLedger.UNCAP_ACTIONS = prev_u_gy

	# P1-2 连珠弩：队友单体技未命中仍补射冷箭；伤害道具不触发
	s = _state()
	a = s.members()[0]
	ally = s.members()[1]
	_wear(s, ally, "lianzhunu")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var miss_sk := _skill(98902, 1, 1, 1, 0, 0, 1)
	miss_sk["successRate"] = 0  # 必不命中
	var miss_logs := lg.act(a, miss_sk, t)
	var miss_hits := miss_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a))
	var miss_bolts := miss_logs.filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "连珠冷箭")
	_check("p1_2_lianzhunu_miss_still_bolts", miss_hits.size() == 1 and bool(miss_hits[0].get("missed", false)) and miss_bolts.size() == 1 and float(miss_bolts[0].get("hp", 0.0)) > 0.0, [miss_hits, miss_bolts])
	var dmg_item := _skill(98903, 1, 1, 1, 0, 0, 1)
	dmg_item["itypeId"] = 1
	dmg_item["consumable"] = false
	var item_bolts := lg.act(a, dmg_item, t).filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "连珠冷箭")
	_check("p1_2_lianzhunu_item_no_bolt", item_bolts.is_empty(), item_bolts)
	B.finish(lg)

	# P1-3 万象残页：火→空过/防御/无属性→冰不触发；普攻不覆写；属性转换按实际结算系判定
	s = _state()
	a = s.members()[0]
	_wear(s, a, "wanxiangcanye")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var fire_sk := _skill(98904, 1, 1, 2, 100, 0)
	var ice_sk := _skill(98905, 1, 1, 3, 100, 0)
	var noelem_sk := _skill(98906, 1, 1, 0, 100, 0)
	# (a) 火 → 空过 → 冰 不触发
	lg.act(a, fire_sk, t)
	lg.end_turn()
	lg.start_turn()  # 回合 2 空过
	lg.end_turn()
	lg.start_turn()  # 回合 3 放冰
	a.mp = 1000.0
	var sw_after_idle := float(XDamage.calculate(ice_sk, a, t, {"tianqi_logic": lg, "preview": true, "variance": false}).breakdown.row.normal) - 1.0
	lg.act(a, ice_sk, t)
	var mp_after_idle := a.mp  # 1000 - 100 = 900（不返 15%）
	_check("p1_3_wanxiang_fire_idle_ice_no", absf(sw_after_idle) < 1e-9 and absf(mp_after_idle - 900.0) <= 1.0, [sw_after_idle, mp_after_idle])
	# (b) 冰 → 无属性招 → 火 不触发
	lg.end_turn()
	lg.start_turn()  # 回合 4 只放无属性技
	lg.act(a, noelem_sk, t)
	lg.end_turn()
	lg.start_turn()  # 回合 5 放火
	a.mp = 1000.0
	var sw_after_noelem := float(XDamage.calculate(fire_sk, a, t, {"tianqi_logic": lg, "preview": true, "variance": false}).breakdown.row.normal) - 1.0
	lg.act(a, fire_sk, t)
	var mp_after_noelem := a.mp
	_check("p1_3_wanxiang_noelem_resets", absf(sw_after_noelem) < 1e-9 and absf(mp_after_noelem - 900.0) <= 1.0, [sw_after_noelem, mp_after_noelem])
	# (c) 本回合放火技后再放普攻（不覆写 this_elem 为无/其他系），下回合经属性转换 <DamageElements:3> 把无属性技转成冰(3) → 触发 +15% 与返耗
	lg.act(a, a.attack_skill(), t)  # 普攻不覆写已记的火(2)
	lg.end_turn()
	lg.start_turn()  # 回合 6：last_elem 应仍为火(2)
	var wep_wx: Dictionary = a.equips[0]
	wep_wx.meta["DamageElements"] = "3"  # 属性转换为冰(3)
	a.refresh_passive()
	var sw_conv := float(XDamage.calculate(noelem_sk, a, t, {"tianqi_logic": lg, "preview": true, "variance": false}).breakdown.row.normal) - 1.0
	a.mp = 1000.0
	lg.act(a, noelem_sk, t)
	var mp_conv := a.mp  # 1000 - 100 + 15 = 915
	wep_wx.meta.erase("DamageElements")
	a.refresh_passive()
	lg.end_turn()
	lg.start_turn()  # 回合 7：上回合实际结算为冰(3)，所以冰同系不触发、火异系触发
	var sw_same_ice := float(XDamage.calculate(ice_sk, a, t, {"tianqi_logic": lg, "preview": true, "variance": false}).breakdown.row.normal) - 1.0
	var sw_diff_fire := float(XDamage.calculate(fire_sk, a, t, {"tianqi_logic": lg, "preview": true, "variance": false}).breakdown.row.normal) - 1.0
	_check("p1_3_wanxiang_conversion_and_atk_guard", absf(sw_conv - 0.15) < 1e-9 and absf(mp_conv - 915.0) <= 1.0 and absf(sw_same_ice) < 1e-9 and absf(sw_diff_fire - 0.15) < 1e-9, [sw_conv, mp_conv, sw_same_ice, sw_diff_fire])
	B.finish(lg)

	# P1-4 燃霜：非火冰弱点不加伤、尊重 noElement、火冰双免疫不挂灼烧/冻伤、零伤不强给 DOT 基数 1
	s = _state()
	a = s.members()[0]
	_wear(s, a, "ranshuang")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var thunder_sk := _skill(98907, 1, 1, 5)
	_check("p1_4_ranshuang_non_fi_weak_no_bonus", B.weak_hit_add(a, t, 5, "weak", 1.5, {"tianqi_logic": lg}, thunder_sk) == 0.0 and absf(B.weak_hit_add(a, t, 2, "weak", 1.5, {"tianqi_logic": lg}, thunder_sk) - 0.15) < 1e-9 and absf(B.weak_hit_add(a, t, 3, "weak", 1.5, {"tianqi_logic": lg}, thunder_sk) - 0.15) < 1e-9)
	_check("p1_4_ranshuang_respects_no_element", B.extra_elements(a, t, thunder_sk, [0], true) == [0])
	# 火冰双免疫目标：无论实际出手或直接调 _apply_fire_or_ice 均绝不挂灼烧或冻伤
	var prev_deck := XTianqiElements.DECK
	XTianqiElements.DECK = false
	# 直接用原抗性分支将火(2)、冰(3)抗性置 0（与核查探针同口径）
	var phys_sk := _skill(98908, 1, 1, 1)
	var old_data: Dictionary = XDB.rec("Enemies", t.enemy_id)
	var saved_traits: Array = old_data.traits.duplicate(true)
	old_data.traits.append({"code": 11, "dataId": 2, "value": 0.0})
	old_data.traits.append({"code": 11, "dataId": 3, "value": 0.0})
	t.param_mark_dirty()
	t.refresh_passive()
	t.remove_state(XTianqiElementEffects.ST_BURN)
	t.remove_state(B.ST_FROSTBITE)
	for _k in 30:
		lg.act(a, phys_sk, t)
	B._apply_fire_or_ice(lg, a, t, 2, 100.0)
	var imm_clean := not t.state_ids.has(XTianqiElementEffects.ST_BURN) and not t.state_ids.has(B.ST_FROSTBITE)
	# 零掉血（全盾吸或 base_hp=0）不挂异常、不强给 DOT 基数 1
	old_data.traits = saved_traits
	t.param_mark_dirty()
	t.refresh_passive()
	XTianqiElements.DECK = prev_deck
	t.remove_state(XTianqiElementEffects.ST_BURN)
	t.remove_state(B.ST_FROSTBITE)
	t.shield = 1e12
	for _k in 30:
		lg.act(a, phys_sk, t)
	B._apply_fire_or_ice(lg, a, t, 2, 0.0)
	var zero_dmg_clean := not t.state_ids.has(XTianqiElementEffects.ST_BURN) and not t.state_ids.has(B.ST_FROSTBITE)
	t.shield = 0.0
	_check("p1_4_ranshuang_dual_immune_and_zero_hp_no_ailment", imm_clean and zero_dmg_clean, [imm_clean, zero_dmg_clean, t.state_ids])
	B.finish(lg)

	# P1-5 千针匣：双持匣者同目标同回合只延 1 次；永久减益（autoRemovalTiming == 0）不被选中
	s = _state()
	a = s.members()[0]
	ally = s.members()[1]
	_wear(s, a, "qianzhenxia")
	_wear(s, ally, "qianzhenxia")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var qz_sk := _skill(98909, 1, 1, 1)
	t.add_state(XTianqiElementEffects.ST_SLOW)
	t.state_turns[XTianqiElementEffects.ST_SLOW] = 2
	lg.act(a, qz_sk, t)
	var turns_after_1 := int(t.state_turns.get(XTianqiElementEffects.ST_SLOW, 0))
	lg.act(ally, qz_sk, t)
	var turns_after_2 := int(t.state_turns.get(XTianqiElementEffects.ST_SLOW, 0))
	_check("p1_5_qianzhen_two_holders_share_cap", turns_after_1 == 3 and turns_after_2 == 3, [turns_after_1, turns_after_2])
	# 永久减益（autoRemovalTiming == 0）不被选中且不占本回合名额
	lg.end_turn()
	lg.start_turn()
	t.remove_state(XTianqiElementEffects.ST_SLOW)
	var perm_id := 0
	for sid_cand in range(2, XDB.table("States").size()):
		var srec := XDB.rec("States", sid_cand)
		if not srec.is_empty() and int(srec.get("autoRemovalTiming", 0)) == 0 and XTianqiQiyinRule.debuff_state(sid_cand):
			perm_id = sid_cand
			break
	if perm_id <= 0:
		perm_id = XTianqiElementEffects.ST_FREEZE  # autoRemovalTiming == 0
	t.add_state(perm_id)
	t.state_turns[perm_id] = 2
	lg.act(a, qz_sk, t)
	var perm_unchanged := int(t.state_turns.get(perm_id, 0)) == 2
	# 紧接着挂一个定时减益再打，仍能正常延 1 次（未被永久状态浪费）
	t.add_state(XTianqiElementEffects.ST_SLOW)
	t.state_turns[XTianqiElementEffects.ST_SLOW] = 2
	lg.act(a, qz_sk, t)
	var timed_extended := int(t.state_turns.get(XTianqiElementEffects.ST_SLOW, 0)) == 3
	_check("p1_5_qianzhen_skip_permanent_debuff", perm_unchanged and timed_extended, [perm_id, t.state_turns.get(perm_id, 0), t.state_turns.get(XTianqiElementEffects.ST_SLOW, 0)])
	B.finish(lg)

	# P1-6 开膛斧：55% 精确阈值 3 档（+12%）；首次攻击未命中或全盾吸后均消费穿防
	s = _state()
	a = s.members()[0]
	_wear(s, a, "kaitangfu")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	var t2: XEnemy = lg.alive(lg.enemies)[1]
	var kt_sk := _skill(98910, 1, 1, 1)
	# 用 mhp 精确等于 100（1.0 - 55/100 = 0.44999999999999996 浮点陷阱点）验证 55% 血得 3 档 +12%
	var orig_mhp := t.mhp
	t.add_param(0, 100.0 - orig_mhp)
	t.param_mark_dirty()
	t.param_refresh()
	t.hp = 55.0
	var bonus_55 := _sum(B.damage_ops(kt_sk, a, t), "finalAdd")
	t.hp = 56.0
	var bonus_56 := _sum(B.damage_ops(kt_sk, a, t), "finalAdd")
	_check("p1_6_kaitang_exact_55pct_3steps", absf(bonus_55 - 0.12) < 1e-9 and absf(bonus_56 - 0.08) < 1e-9, [t.mhp, bonus_55, bonus_56])
	# 回合 1 击倒 t → 回合 2 首次攻击未命中 → 穿防消费
	t.hp = 1.0
	lg.act(a, kt_sk, t)
	lg.end_turn()
	lg.start_turn()
	var pen_before_miss := B.def_ignore_rate(a, t2, kt_sk, {"tianqi_logic": lg})
	var kt_miss := _skill(98911, 1, 1, 1)
	kt_miss["successRate"] = 0
	lg.act(a, kt_miss, t2)
	var pen_after_miss := B.def_ignore_rate(a, t2, kt_sk, {"tianqi_logic": lg})
	# 再测全盾吸收消费穿防
	var un_kt := B._unit(lg, a)
	un_kt.next_pen_turn = int(lg.turn)
	un_kt.next_pen_val = 15
	un_kt.next_pen_used = false
	var pen_before_sh := B.def_ignore_rate(a, t2, kt_sk, {"tianqi_logic": lg})
	t2.shield = 1e12
	lg.act(a, kt_sk, t2)
	var pen_after_sh := B.def_ignore_rate(a, t2, kt_sk, {"tianqi_logic": lg})
	t2.shield = 0.0
	_check("p1_6_kaitang_miss_and_shield_consume_pen", absf(pen_before_miss - 0.15) < 1e-9 and pen_after_miss == 0.0 and absf(pen_before_sh - 0.15) < 1e-9 and pen_after_sh == 0.0, [pen_before_miss, pen_after_miss, pen_before_sh, pen_after_sh])
	B.finish(lg)

	# P1-7 镇海杵：零掉血（1 HP 扣整为 0／全盾吸收）不触发护盾、不占冷却
	s = _state()
	a = s.members()[0]
	ally = s.members()[1]
	_wear(s, a, "zhenhaichu")
	lg = _fight(s, 0, "zhen")
	for m in lg.actors:
		m.hp = 1.0  # 1 HP 经过星坠 _lose 扣整为 0，实际掉血为 0
		m.shield = 0.0
	lg.turn = 2
	lg.start_turn()  # turn 3 星坠：所有我方均为 1 HP，实际掉血 0 -> 不触发、不占冷却
	var zero_no_shield := a.shield == 0.0 and ally.shield == 0.0 and int(B._unit(lg, a).party_shield_turn) == 0
	# 随后给全员回满血并给满巨盾，让敌方群体技能全被护盾吸收（实际掉血 0）-> 仍不触发、不占冷却
	for m in lg.actors:
		m.recover_all()
		m.shield = 1e9
	var e_aoe := _skill(98912, 1, 2, 1)
	var sh_before := a.shield
	lg.act(lg.alive(lg.enemies)[0], e_aoe, lg.actors[0])
	var shield_absorb_no_trig := int(B._unit(lg, a).party_shield_turn) == 0 and a.shield <= sh_before
	# 再验证同一回合真正掉血仍可正常触发（说明上面零掉血未占冷却）
	for m in lg.actors:
		m.shield = 0.0
	B.on_party_mechanic_loss(lg, 100.0)
	var real_loss_triggers := a.shield >= floorf(a.mhp * 0.05) and ally.shield >= floorf(a.mhp * 0.05)
	_check("p1_7_zhenhai_zero_loss_no_trigger_no_cd", zero_no_shield and shield_absorb_no_trig and real_loss_triggers, [zero_no_shield, shield_absorb_no_trig, real_loss_triggers, a.shield])
	B.finish(lg)

	# P2-1：XTianqiBreaker.ENABLED == false 时表外 3411/10961 不可查
	B.ENABLED = false
	var off_clean := XDB.rec("Items", B.iron_id()).is_empty() and XDB.rec("States", B.ST_FROSTBITE).is_empty()
	B.ENABLED = true
	_check("p2_1_disabled_hides_extra_recs", off_clean)

	# P2-6：穿云弩附加伤按派生来源记账，不记为弱者主动命中且并入行动日志
	s = _state()
	a = s.members()[0]
	_wear(s, a, "chuanyunnu")
	lg = _fight(s)
	lg.start_turn()
	t = lg.alive(lg.enemies)[0]
	a.shield = 10000.0
	var cy_sk := _skill(98913, 1, 1, 1)
	var cy_logs := lg.act(a, cy_sk, t)
	var cy_derived := cy_logs.filter(func(x): return x is Dictionary and bool(x.get("breaker_derived", false)) and str(x.get("breaker_label", "")) == "穿云附伤")
	# 用 root_begin + execute 检视主动根只记录 1 笔直接命中，穿云附伤不混入弱者主动命中表
	XTianqiWeakAffix.root_begin(lg, a, cy_sk)
	B.act_begin(lg, a, cy_sk)
	lg.execute(a, cy_sk, t)
	var weak_hits := XTianqiWeakAffix.hits_on(XTianqiWeakAffix._frame(lg), t)
	B.act_end(lg, true, false)
	XTianqiWeakAffix.root_end(lg)
	_check("p2_6_chuanyun_derived_log_and_no_weak_hit", cy_derived.size() == 1 and float(cy_derived[0].get("hp", 0.0)) > 0.0 and weak_hits == 1, [cy_derived.size(), weak_hits])
	B.finish(lg)


# ---- R2 返修回归（5 项精确 P1 + P2-6 演出） ----

func _r2_p1_regressions() -> void:
	# P1-1 贯岳：scope=4, repeats=1 随机两击在场上仅剩 1 名敌人且未蓄势时，首段与次段均不吃 +18%/12% 穿防
	var s := _state()
	var a: XActor = s.members()[0]
	_wear(s, a, "guanyue")
	var lg := _fight(s)
	lg.start_turn()
	var alive_es := lg.alive(lg.enemies)
	var sole: XEnemy = alive_es[0]
	for idx in range(1, alive_es.size()):
		alive_es[idx].hp = 0.0
		alive_es[idx].add_state(1)
	var single_sk := _skill(98921, 1, 1, 1, 0, 0, 1)
	var rand2_sk := _skill(98922, 1, 4, 1, 0, 0, 1)  # scope=4 随机 2 次，repeats=1
	lg.act(a, single_sk, sole)  # 回合 1 出手，消耗蓄势
	lg.end_turn()
	lg.start_turn()  # 回合 2 非蓄势
	var r2_logs := lg.act(a, rand2_sk, sole)
	var r2_hits := r2_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("breaker_derived", false)))
	var r2_all_no_bonus := r2_hits.size() == 2
	var r2_detail := []
	for h in r2_hits:
		var br: Dictionary = h.get("best_row", {})
		var di: Dictionary = br.get("defIgnore", {})
		var q := float(di.get("quota_p", 0.0))
		var tm := float(br.get("terminal", 1.0))
		r2_detail.append([tm, q])
		if q >= 0.12 - 1e-6 or tm >= 1.18 - 1e-6:
			r2_all_no_bonus = false
	# 蓄势后（防御切回合）首招即使 scope=4 仍保留首段加成
	lg.act(a, XDB.rec("Skills", XBattleLogic.GUARD_SKILL), a)
	lg.end_turn()
	lg.start_turn()
	var r2_poise_logs := lg.act(a, rand2_sk, sole)
	var r2_poise_hits := r2_poise_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("breaker_derived", false)))
	var r2_poise_ok := r2_poise_hits.size() == 2
	if r2_poise_ok:
		var pbr: Dictionary = r2_poise_hits[0].get("best_row", {})
		var pdi: Dictionary = pbr.get("defIgnore", {})
		r2_poise_ok = float(pdi.get("quota_p", 0.0)) >= 0.12 - 1e-6 and float(pbr.get("terminal", 1.0)) >= 1.18 - 1e-6
	_check("p1_1_guanyue_random_2hits_single_enemy_no_bonus", r2_all_no_bonus and r2_poise_ok, [r2_hits.size(), r2_detail, r2_poise_ok])
	B.finish(lg)

	# P1-2 连珠弩：掩护生效且主技对掩护者落空时，冷箭精准补射向实际承接者（掩护者）而非原指令目标
	s = _state()
	a = s.members()[0]
	var ally: XActor = s.members()[1]
	_wear(s, ally, "lianzhunu")
	lg = _fight(s)
	lg.start_turn()
	var e0: XEnemy = lg.alive(lg.enemies)[0]
	var e1: XEnemy = lg.alive(lg.enemies)[1]
	var sub_sid := 0
	for sid_c in range(2, XDB.table("States").size()):
		var sr := XDB.rec("States", sid_c)
		if not sr.is_empty():
			for tr in sr.get("traits", []):
				if int(tr.get("code", 0)) == 62 and int(tr.get("dataId", 0)) == 2:
					sub_sid = sid_c
					break
		if sub_sid > 0:
			break
	var sub_patched := false
	var saved_sub_traits := []
	if sub_sid <= 0:
		sub_sid = 2
		var sr2: Dictionary = XDB.rec("States", sub_sid)
		saved_sub_traits = sr2.traits.duplicate(true)
		sr2.traits.append({"code": 62, "dataId": 2, "value": 1})
		sub_patched = true
	e0.hp = 1.0  # 濒死（< mhp/4），触发掩护
	e1.add_state(sub_sid)
	e1.param_mark_dirty()
	e1.refresh_passive()
	var sub_miss_sk := _skill(98923, 1, 1, 1, 0, 0, 1)
	sub_miss_sk["hitType"] = 1  # 非必中，允许掩护
	sub_miss_sk["successRate"] = 0  # 主技必不命中
	var sub_logs := lg.act(a, sub_miss_sk, e0)
	if sub_patched:
		XDB.rec("States", sub_sid).traits = saved_sub_traits
	var sub_main_hits := sub_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a))
	var sub_bolts := sub_logs.filter(func(x): return x is Dictionary and str(x.get("breaker_label", "")) == "连珠冷箭")
	var sub_ok := sub_main_hits.size() == 1 and bool(sub_main_hits[0].get("missed", false)) and is_same(sub_main_hits[0].get("target"), e1) \
		and sub_bolts.size() == 1 and is_same(sub_bolts[0].get("target"), e1) and not is_same(sub_bolts[0].get("target"), e0) and float(sub_bolts[0].get("hp", 0.0)) > 0.0
	_check("p1_2_lianzhunu_substitute_miss_bolts_protector", sub_ok, [sub_main_hits.size(), sub_bolts.size(), sub_bolts[0].get("target").display_name() if not sub_bolts.is_empty() else ""])
	B.finish(lg)

	# P1-3 万象残页：双系候选 [冰(3), 火(2)] 抗性同为 1.0，但带火增幅后实伤赢家仍为火（与上回合火同系）→ 既无 +15% 增伤也无返耗；改冰增幅后赢家变冰 → +15% 增伤且返耗
	var prev_deck_wx := XTianqiElements.DECK
	XTianqiElements.DECK = false
	s = _state()
	a = s.members()[0]
	var wx_wep := _wear(s, a, "wanxiangcanye")
	lg = _fight(s)
	lg.start_turn()
	var t_wx: XEnemy = lg.alive(lg.enemies)[0]
	var wx_fire := _skill(98924, 1, 1, 2, 100, 0)
	var wx_dual := _skill(98925, 1, 1, 3, 100, 0)  # 候选顺序：冰(3)、火(2)
	wx_dual["yep"] = {"multipleElements": [2]}
	var wx_e_rec: Dictionary = XDB.rec("Enemies", t_wx.enemy_id)
	var wx_saved_tr: Array = wx_e_rec.traits.duplicate(true)
	wx_e_rec.traits = wx_e_rec.traits.filter(func(tr): return int(tr.get("code", 0)) != 11)  # 清元素抗性，确保火/冰均为 1.0
	t_wx.param_mark_dirty()
	t_wx.refresh_passive()
	wx_wep["yep"] = {"elementAmplify": {"2": 0.20}}
	a.param_mark_dirty()
	a.refresh_passive()
	var base_dual := XDamage.calculate(wx_dual, a, t_wx, {"tianqi_logic": lg, "preview": true, "variance": false})
	var base_norm := float(base_dual.breakdown.row.normal)
	var base_win := int(base_dual.breakdown.row.element)
	lg.act(a, wx_fire, t_wx)
	lg.end_turn()
	lg.start_turn()
	var hist_dual := XDamage.calculate(wx_dual, a, t_wx, {"tianqi_logic": lg, "preview": true, "variance": false})
	var hist_norm := float(hist_dual.breakdown.row.normal)
	var hist_win := int(hist_dual.breakdown.row.element)
	a.mp = 1000.0
	var wx_logs := lg.act(a, wx_dual, t_wx)
	var wx_hits := wx_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a))
	var act_norm := float(wx_hits[0].get("best_row", {}).get("normal", 0.0)) if not wx_hits.is_empty() else -1.0
	var mp_same_winner := a.mp  # 1000 - 100 = 900（同系不返耗）
	lg.end_turn()
	lg.start_turn()
	wx_wep["yep"] = {"elementAmplify": {"3": 0.20}}
	a.param_mark_dirty()
	a.refresh_passive()
	var ice_dual := XDamage.calculate(wx_dual, a, t_wx, {"tianqi_logic": lg, "preview": true, "variance": false})
	var ice_norm := float(ice_dual.breakdown.row.normal)
	var ice_win := int(ice_dual.breakdown.row.element)
	a.mp = 1000.0
	lg.act(a, wx_dual, t_wx)
	var mp_ice_winner := a.mp  # 1000 - 100 + 15 = 915
	wx_e_rec.traits = wx_saved_tr
	t_wx.param_mark_dirty()
	t_wx.refresh_passive()
	XTianqiElements.DECK = prev_deck_wx
	_check("p1_3_wanxiang_multi_cand_amp_same_winner_no_bonus_no_refund",
		base_win == 2 and hist_win == 2 and absf(base_norm - 1.0) < 1e-9 and absf(hist_norm - 1.0) < 1e-9 and absf(act_norm - 1.0) < 1e-9
		and absf(mp_same_winner - 900.0) <= 1.0 and ice_win == 3 and absf(ice_norm - 1.15) < 1e-9 and absf(mp_ice_winner - 915.0) <= 1.0,
		[base_win, hist_win, base_norm, hist_norm, act_norm, mp_same_winner, ice_win, ice_norm, mp_ice_winner])
	B.finish(lg)

	# P1-4 燃霜：虚空主系（11）实际伤害严格胜出时，绝不从落选火/冰候选重挑挂灼烧或冻伤
	var prev_deck_rs := XTianqiElements.DECK
	XTianqiElements.DECK = false
	s = _state()
	a = s.members()[0]
	var rs_wep := _wear(s, a, "ranshuang")
	lg = _fight(s)
	lg.start_turn()
	var t_rs: XEnemy = lg.alive(lg.enemies)[0]
	var rs_e_rec: Dictionary = XDB.rec("Enemies", t_rs.enemy_id)
	var rs_saved_tr: Array = rs_e_rec.traits.duplicate(true)
	rs_e_rec.traits = rs_e_rec.traits.filter(func(tr): return int(tr.get("code", 0)) != 11)
	rs_e_rec.traits.append({"code": 11, "dataId": 11, "value": 1.25})  # 虚空 1.25x > 火/冰 1.0x
	t_rs.param_mark_dirty()
	t_rs.refresh_passive()
	rs_wep["yep"] = {}
	var void_sk := _skill(98926, 1, 1, 11)
	var v_calc := XDamage.calculate(void_sk, a, t_rs, {"tianqi_logic": lg, "preview": true, "variance": false})
	var v_win := int(v_calc.breakdown.row.element)
	var v_dealt := false
	t_rs.remove_state(XTianqiElementEffects.ST_BURN)
	t_rs.remove_state(B.ST_FROSTBITE)
	for _k in 40:
		var v_logs := lg.act(a, void_sk, t_rs)
		for x in v_logs:
			if x is Dictionary and str(x.get("type", "")) == "hit" and float(x.get("hp", 0.0)) > 0.0:
				v_dealt = true
	var void_no_ailment := not t_rs.state_ids.has(XTianqiElementEffects.ST_BURN) and not t_rs.state_ids.has(B.ST_FROSTBITE)
	rs_e_rec.traits = rs_saved_tr
	t_rs.param_mark_dirty()
	t_rs.refresh_passive()
	XTianqiElements.DECK = prev_deck_rs
	_check("p1_4_ranshuang_void_winner_no_burn_no_frost", v_win == 11 and v_dealt and void_no_ailment, [v_win, v_dealt, t_rs.state_ids])
	B.finish(lg)

	# P1-6 开膛斧：(a) 天逆鉾封印取消整段技能不消费穿防；(b) 55.0002/100 仍为 2 档（+8%）、55/100 为 3 档（+12%）
	s = _state()
	a = s.members()[0]
	_wear(s, a, "kaitangfu")
	lg = _fight(s)
	lg.start_turn()
	var kt_e0: XEnemy = lg.alive(lg.enemies)[0]
	var kt_e1: XEnemy = lg.alive(lg.enemies)[1]
	var kt_sk2 := _skill(98927, 1, 1, 1)
	var orig_mhp2 := kt_e0.mhp
	kt_e0.add_param(0, 100.0 - orig_mhp2)
	kt_e0.param_mark_dirty()
	kt_e0.param_refresh()
	kt_e0.hp = 55.0002  # 实际损血 44.9998% < 45% → 必须是 2 档 (+8%)
	var bonus_dec := _sum(B.damage_ops(kt_sk2, a, kt_e0), "finalAdd")
	kt_e0.hp = 55.0  # 整数精确 45% → 3 档 (+12%)
	var bonus_int := _sum(B.damage_ops(kt_sk2, a, kt_e0), "finalAdd")
	_check("p1_6_kaitang_decimal_55_0002_is_2steps", absf(bonus_dec - 0.08) < 1e-9 and absf(bonus_int - 0.12) < 1e-9, [kt_e0.mhp, bonus_dec, bonus_int])
	kt_e0.hp = 1.0
	lg.act(a, kt_sk2, kt_e0)
	lg.end_turn()
	lg.start_turn()
	a.add_state(XToji.SEAL)
	XToji.seal_charges[a] = 1
	var seal_logs := lg.act(a, kt_sk2, kt_e1)
	var seal_hits := seal_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit")
	var pen_after_seal := B.def_ignore_rate(a, kt_e1, kt_sk2, {"tianqi_logic": lg})
	var real_logs := lg.act(a, kt_sk2, kt_e1)
	var real_hits := real_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a))
	var real_quota := float(real_hits[0].get("best_row", {}).get("defIgnore", {}).get("quota_p", 0.0)) if not real_hits.is_empty() else 0.0
	var pen_after_real := B.def_ignore_rate(a, kt_e1, kt_sk2, {"tianqi_logic": lg})
	_check("p1_6_kaitang_toji_suppress_keeps_pen", seal_hits.is_empty() and absf(pen_after_seal - 0.15) < 1e-9 and real_quota >= 0.15 - 1e-6 and pen_after_real == 0.0, [seal_hits.size(), pen_after_seal, real_quota, pen_after_real])
	B.finish(lg)

	# P2-6 穿云弩演出：主攻留 1 HP、附伤击倒时，附伤命中日志带 animationId 且仅由 died=true 触发单次倒地（无额外独立 collapse）
	s = _state()
	a = s.members()[0]
	_wear(s, a, "chuanyunnu")
	lg = _fight(s)
	lg.start_turn()
	var cy_t: XEnemy = lg.alive(lg.enemies)[0]
	a.shield = 10000.0
	var cy_sk2 := _skill(98928, 1, 1, 1)
	cy_sk2.damage.critical = false
	var preview_main := XDamage.preview_hit(cy_sk2, a, cy_t, {"tianqi_logic": lg})
	cy_t.hp = maxf(2.0, preview_main + 1.0)  # 主攻恰好留 1 HP，穿云附伤将其击倒
	var cy_kill_logs := lg.act(a, cy_sk2, cy_t)
	var cy_main_hits := cy_kill_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and not bool(x.get("breaker_derived", false)) and is_same(x.get("target"), cy_t))
	var cy_der_hits := cy_kill_logs.filter(func(x): return x is Dictionary and bool(x.get("breaker_derived", false)) and str(x.get("breaker_label", "")) == "穿云附伤")
	var cy_collapses := cy_kill_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "collapse" and is_same(x.get("target"), cy_t))
	var cy_anim_ok := cy_der_hits.size() == 1 and (cy_der_hits[0].get("skill", {}) as Dictionary).has("animationId")
	var cy_single_collapse := cy_t.is_dead() and cy_main_hits.size() == 1 and not bool(cy_main_hits[0].get("died", false)) \
		and cy_der_hits.size() == 1 and bool(cy_der_hits[0].get("died", false)) and cy_collapses.is_empty()
	_check("p2_6_chuanyun_anim_id_and_single_collapse", cy_anim_ok and cy_single_collapse, [cy_anim_ok, cy_t.is_dead(), cy_main_hits.size(), cy_der_hits.size(), cy_collapses.size()])
	B.finish(lg)


func _r3_p1_regressions() -> void:
	# P1-3 万象残页（R3 固定两回合探针）：1,000 MP、每招原耗 100 MP
	# 上回合火系实伤 → 本回合双系候选 [冰(3), 火(2)] 且火为预估赢家并必定落空 → 剩余 900 MP 且记录火系 → 下回合火系实伤命中 → ①池 1.00 且剩余 900 MP
	var prev_deck := XTianqiElements.DECK
	XTianqiElements.DECK = false
	var s := _state()
	var a: XActor = s.members()[0]
	var wx_wep := _wear(s, a, "wanxiangcanye")
	var lg := _fight(s)
	lg.start_turn()
	var t_wx: XEnemy = lg.alive(lg.enemies)[0]
	var wx_e_rec: Dictionary = XDB.rec("Enemies", t_wx.enemy_id)
	var wx_saved_tr: Array = wx_e_rec.traits.duplicate(true)
	wx_e_rec.traits = wx_e_rec.traits.filter(func(tr): return int(tr.get("code", 0)) != 11)  # 清元素抗性，确保火/冰均为 1.0
	t_wx.param_mark_dirty()
	t_wx.refresh_passive()
	wx_wep["yep"] = {"elementAmplify": {"2": 0.20}}  # 火增幅 +20%，使双系 [冰(3), 火(2)] 预估赢家恒为火(2)
	a.param_mark_dirty()
	a.refresh_passive()
	var wx_fire := _skill(98931, 1, 1, 2, 100, 0)
	var wx_dual_miss := _skill(98932, 1, 1, 3, 100, 0)
	wx_dual_miss["yep"] = {"multipleElements": [2]}
	wx_dual_miss["hitType"] = 1
	wx_dual_miss["successRate"] = 0  # 必定落空
	# 回合 1：火系实伤命中
	a.mp = 1000.0
	var r1_logs := lg.act(a, wx_fire, t_wx)
	var r1_hits := r1_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("missed", false)))
	lg.end_turn()
	lg.start_turn()
	# 回合 2：双系候选 [冰, 火] 火赢且必定落空
	var prev_det := XDamage.preview_detail(wx_dual_miss, a, t_wx, {"tianqi_logic": lg, "vars": lg.vars(), "battleRound": maxi(1, int(lg.turn))})
	var prev_elem := int(prev_det.get("element", 0))
	a.mp = 1000.0
	var r2_logs := lg.act(a, wx_dual_miss, t_wx)
	var r2_hits := r2_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a))
	var r2_missed := r2_hits.size() == 1 and bool(r2_hits[0].get("missed", false))
	var mp_after_miss := a.mp  # 必须为 900（不误返 15%）
	lg.end_turn()
	lg.start_turn()
	# 回合 3：火系实际命中，因上回合正确记为火，①池必须 1.00 且剩余 900 MP
	a.mp = 1000.0
	var r3_logs := lg.act(a, wx_fire, t_wx)
	var r3_hits := r3_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("missed", false)))
	var r3_norm := float(r3_hits[0].get("best_row", {}).get("normal", -1.0)) if not r3_hits.is_empty() else -1.0
	var mp_after_next_fire := a.mp  # 必须为 900（无 +15% 也无返耗）
	_check("p1_3_wanxiang_multi_cand_miss_keeps_winner_elem",
		not r1_hits.is_empty() and prev_elem == 2 and r2_missed and absf(mp_after_miss - 900.0) <= 1e-6
		and not r3_hits.is_empty() and absf(r3_norm - 1.0) < 1e-9 and absf(mp_after_next_fire - 900.0) <= 1e-6,
		[prev_elem, r2_missed, mp_after_miss, r3_norm, mp_after_next_fire])

	# 补充边界：群攻（scope=2）双系候选 [冰(3), 火(2)] 火赢全员落空同样不得误退回首候选冰；改冰赢全员落空则正确返耗并记冰
	var wx_aoe_miss := _skill(98933, 1, 2, 3, 100, 0)
	wx_aoe_miss["yep"] = {"multipleElements": [2]}
	wx_aoe_miss["hitType"] = 1
	wx_aoe_miss["successRate"] = 0
	var e1: XEnemy = lg.alive(lg.enemies)[1]
	var wx_e1_rec: Dictionary = XDB.rec("Enemies", e1.enemy_id)
	var wx_saved_tr1: Array = wx_e1_rec.traits.duplicate(true)
	wx_e1_rec.traits = wx_e1_rec.traits.filter(func(tr): return int(tr.get("code", 0)) != 11)
	e1.param_mark_dirty()
	e1.refresh_passive()
	# 上回合已是回合 3 火系实伤命中，切到回合 4 施放群攻火赢落空
	lg.end_turn()
	lg.start_turn()
	a.mp = 1000.0
	lg.act(a, wx_aoe_miss, t_wx)
	var mp_aoe_fire_miss := a.mp  # 900
	lg.end_turn()
	lg.start_turn()
	a.mp = 1000.0
	var r5_logs := lg.act(a, wx_fire, t_wx)
	var r5_hits := r5_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("missed", false)))
	var r5_norm := float(r5_hits[0].get("best_row", {}).get("normal", -1.0)) if not r5_hits.is_empty() else -1.0
	var mp_after_aoe_fire := a.mp  # 900
	# 回合 6：改冰增幅使冰(3)为预估赢家并全员落空 → 正确换系返 15%（915 MP）且记冰 → 回合 7 火系实伤吃 1.15 并返耗（915 MP）
	wx_wep["yep"] = {"elementAmplify": {"3": 0.20}}
	a.param_mark_dirty()
	a.refresh_passive()
	lg.end_turn()
	lg.start_turn()
	a.mp = 1000.0
	lg.act(a, wx_aoe_miss, t_wx)
	var mp_aoe_ice_miss := a.mp  # 915
	lg.end_turn()
	lg.start_turn()
	a.mp = 1000.0
	var r7_logs := lg.act(a, wx_fire, t_wx)
	var r7_hits := r7_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("missed", false)))
	var r7_norm := float(r7_hits[0].get("best_row", {}).get("normal", -1.0)) if not r7_hits.is_empty() else -1.0
	var mp_after_aoe_ice := a.mp  # 915
	wx_e_rec.traits = wx_saved_tr
	wx_e1_rec.traits = wx_saved_tr1
	t_wx.param_mark_dirty()
	t_wx.refresh_passive()
	e1.param_mark_dirty()
	e1.refresh_passive()
	XTianqiElements.DECK = prev_deck
	_check("p1_3_wanxiang_aoe_miss_and_switch_winner",
		absf(mp_aoe_fire_miss - 900.0) <= 1e-6 and absf(r5_norm - 1.0) < 1e-9 and absf(mp_after_aoe_fire - 900.0) <= 1e-6
		and absf(mp_aoe_ice_miss - 915.0) <= 1e-6 and absf(r7_norm - 1.15) < 1e-9 and absf(mp_after_aoe_ice - 915.0) <= 1e-6,
		[mp_aoe_fire_miss, r5_norm, mp_after_aoe_fire, mp_aoe_ice_miss, r7_norm, mp_after_aoe_ice])
	B.finish(lg)


# ---- R4 极窄回归：P1-3 万象残页异赢家群攻全中 vs 全落空同口径（去掉修复必红） ----

func _run_wanxiang_hetero_aoe_probe(first_elem: int, last_elem: int, aoe_success: int) -> Dictionary:
	var prev_deck := XTianqiElements.DECK
	XTianqiElements.DECK = false
	seed(7734)
	var s := _state()
	var a: XActor = s.members()[0]
	var wx_wep := _wear(s, a, "wanxiangcanye")
	wx_wep["traits"] = (wx_wep.get("traits", []) as Array).duplicate(true)
	(wx_wep["traits"] as Array).append({"code": 22, "dataId": 0, "value": 1.0})  # 确保 successRate=100 时物理命中 100%
	a.param_mark_dirty()
	a.refresh_passive()
	var lg := _fight(s)
	var alive_es := lg.alive(lg.enemies)
	var e0: XEnemy = alive_es[0]
	var e1: XEnemy = alive_es[1]
	lg.enemies = [e0, e1]  # 固定两名存活目标与顺序 [e0, e1]
	if e1.enemy_id == e0.enemy_id:
		for eid in range(1, 50):
			if eid != e0.enemy_id and not XDB.rec("Enemies", eid).is_empty():
				e1.enemy_id = eid
				break
	var rec0: Dictionary = XDB.rec("Enemies", e0.enemy_id)
	var rec1: Dictionary = XDB.rec("Enemies", e1.enemy_id)
	var saved0: Array = rec0.traits.duplicate(true)
	var saved1: Array = rec1.traits.duplicate(true)
	rec0.traits = rec0.traits.filter(func(tr): return int(tr.get("code", 0)) != 11 and not (int(tr.get("code", 0)) == 22 and int(tr.get("dataId", 0)) == 1))
	rec1.traits = rec1.traits.filter(func(tr): return int(tr.get("code", 0)) != 11 and not (int(tr.get("code", 0)) == 22 and int(tr.get("dataId", 0)) == 1))
	rec0.traits.append({"code": 11, "dataId": first_elem, "value": 1.5})
	rec1.traits.append({"code": 11, "dataId": last_elem, "value": 1.5})
	e0.param_mark_dirty()
	e0.refresh_passive()
	e1.param_mark_dirty()
	e1.refresh_passive()
	var wx_fire := _skill(98941, 1, 1, 2, 100, 0)
	var wx_aoe := _skill(98942, 1, 2, 3, 100, 0)
	wx_aoe["yep"] = {"multipleElements": [2]}
	wx_aoe["hitType"] = 1
	wx_aoe["successRate"] = aoe_success
	lg.start_turn()
	# 回合 1：火系实伤命中建立上回合火
	a.mp = 1000.0
	var r1_logs := lg.act(a, wx_fire, e0)
	var r1_hits := r1_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("missed", false)))
	lg.end_turn()
	lg.start_turn()
	# 回合 2：双系群攻 [冰(3), 火(2)]
	var opts := {"tianqi_logic": lg, "vars": lg.vars(), "battleRound": maxi(1, int(lg.turn))}
	var prev0 := int(XDamage.preview_detail(wx_aoe, a, e0, opts).get("element", 0))
	var prev1 := int(XDamage.preview_detail(wx_aoe, a, e1, opts).get("element", 0))
	a.mp = 1000.0
	var r2_logs := lg.act(a, wx_aoe, e0)
	var r2_hits := r2_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a))
	var r2_elems := []
	var r2_landed := 0
	var r2_missed := 0
	for h in r2_hits:
		if bool(h.get("missed", false)) or bool(h.get("evaded", false)):
			r2_missed += 1
		else:
			r2_landed += 1
			r2_elems.append(int(h.get("best_row", {}).get("element", 0)))
	var mp_after_aoe := a.mp
	lg.end_turn()
	lg.start_turn()
	# 回合 3：火系实伤命中
	a.mp = 1000.0
	var r3_logs := lg.act(a, wx_fire, e0)
	var r3_hits := r3_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("missed", false)))
	var r3_norm := float(r3_hits[0].get("best_row", {}).get("normal", -1.0)) if not r3_hits.is_empty() else -1.0
	var mp_after_r3 := a.mp
	rec0.traits = saved0
	rec1.traits = saved1
	e0.param_mark_dirty()
	e0.refresh_passive()
	e1.param_mark_dirty()
	e1.refresh_passive()
	XTianqiElements.DECK = prev_deck
	B.finish(lg)
	return {
		"r1_ok": not r1_hits.is_empty(),
		"prevs": [prev0, prev1],
		"r2_landed": r2_landed,
		"r2_missed": r2_missed,
		"r2_elems": r2_elems,
		"mp_aoe": mp_after_aoe,
		"r3_ok": not r3_hits.is_empty(),
		"r3_norm": r3_norm,
		"mp_r3": mp_after_r3,
	}


func _r4_p1_regressions() -> void:
	# 1) 首目标冰胜、末目标火胜：全中与全落空均记火（末目标），群攻后均余 900 MP，下回合火命中 ①池均 1.00 且余 900 MP
	var hit_if := _run_wanxiang_hetero_aoe_probe(3, 2, 100)
	var miss_if := _run_wanxiang_hetero_aoe_probe(3, 2, 0)
	_check("p1_3_wanxiang_aoe_hetero_ice_fire_hit_vs_miss_consistent",
		bool(hit_if.r1_ok) and bool(miss_if.r1_ok) and bool(hit_if.r3_ok) and bool(miss_if.r3_ok)
		and hit_if.prevs == [3, 2] and miss_if.prevs == [3, 2]
		and int(hit_if.r2_landed) == 2 and hit_if.r2_elems == [3, 2]
		and int(miss_if.r2_missed) == 2 and int(miss_if.r2_landed) == 0
		and absf(float(hit_if.mp_aoe) - 900.0) <= 1e-6 and absf(float(miss_if.mp_aoe) - 900.0) <= 1e-6
		and absf(float(hit_if.r3_norm) - 1.0) < 1e-9 and absf(float(miss_if.r3_norm) - 1.0) < 1e-9
		and absf(float(hit_if.mp_r3) - 900.0) <= 1e-6 and absf(float(miss_if.mp_r3) - 900.0) <= 1e-6,
		[hit_if, miss_if])

	# 2) 首目标火胜、末目标冰胜：全中与全落空均记冰（末目标），群攻后均余 915 MP，下回合火命中 ①池均 1.15 且余 915 MP
	var hit_fi := _run_wanxiang_hetero_aoe_probe(2, 3, 100)
	var miss_fi := _run_wanxiang_hetero_aoe_probe(2, 3, 0)
	_check("p1_3_wanxiang_aoe_hetero_fire_ice_hit_vs_miss_consistent",
		bool(hit_fi.r1_ok) and bool(miss_fi.r1_ok) and bool(hit_fi.r3_ok) and bool(miss_fi.r3_ok)
		and hit_fi.prevs == [2, 3] and miss_fi.prevs == [2, 3]
		and int(hit_fi.r2_landed) == 2 and hit_fi.r2_elems == [2, 3]
		and int(miss_fi.r2_missed) == 2 and int(miss_fi.r2_landed) == 0
		and absf(float(hit_fi.mp_aoe) - 915.0) <= 1e-6 and absf(float(miss_fi.mp_aoe) - 915.0) <= 1e-6
		and absf(float(hit_fi.r3_norm) - 1.15) < 1e-9 and absf(float(miss_fi.r3_norm) - 1.15) < 1e-9
		and absf(float(hit_fi.mp_r3) - 915.0) <= 1e-6 and absf(float(miss_fi.mp_r3) - 915.0) <= 1e-6,
		[hit_fi, miss_fi])
