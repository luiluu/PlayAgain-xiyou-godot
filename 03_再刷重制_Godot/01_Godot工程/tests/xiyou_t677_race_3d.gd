extends Node
## 【小A·T677】T013 3D 种族祝福：退终伤池、各族独立 ≤+15%、蛮族最大生命保 ×1.20、对 T256 unrace、回退开关与西游档零改动专项。
## 依据：预算稿 v0.16 六.3／九.6／附表一 3D／附表四＋D290；养成方案 v0.3 第七节；协调 12-03 四条拍板。

var results := []


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _near(a: float, b: float, eps := 1e-5) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	_run.call_deferred()


func _set_race(s: XState, a: XActor, race: int, rank: int, blood := false) -> void:
	XRace.data(s, a)
	s.race.actors[str(a.actor_id)] = {"race": race, "rank": rank, "free": race < 0, "blood": blood, "legacy": []}
	XRace.sync(s, a)
	a.param_mark_dirty()
	a.refresh_passive()


func _make_state(tianqi: bool) -> XState:
	var lineup := [1, 8, 2, 3, 4]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new_game_blank()
		s.actor_max_level = 99
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.party = [1, 8]
	s.battle_slots = [1, 8]
	s.map_id = 4
	XState.current = s
	for id in [1, 8]:
		var a := s.actor(id)
		if tianqi:
			a.change_level(50)
		else:
			a.change_level_mv(50)
		a.recover_all()
	return s


func _make_logic(tianqi: bool) -> XBattleLogic:
	var s := _make_state(tianqi)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	for e in lg.enemies:
		e.hp = e.mhp
	return lg


func _run() -> void:
	XSave.dir_override = "user://test_t677_race_3d"
	XRaceBattle.TIANQI_3D = true
	_test_1_rates_and_effective_rank()
	_test_2_exit_final_pool_and_no_dilution()
	_test_3_seven_races_exact_values()
	_test_4_t256_unrace()
	_test_5_menu_effects_text()
	_test_6_rollback_and_xiyou_untouched()
	XRaceBattle.TIANQI_3D = true
	XSave.dir_override = ""
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 1. 全整数阶表与 effective_rank ----
func _test_1_rates_and_effective_rank() -> void:
	var want_q := [3, 5, 6, 8, 10, 12, 15]
	var want_db := [2, 3, 4, 5, 7, 8, 10]
	var want_dbl := [1, 2, 2, 3, 3, 4, 5]
	var want_h := [1, 2, 3, 4, 5, 6, 7]
	var sum_ok := true
	for i in 7:
		if XRace.TIANQI_RATES_PCT[i] != want_q[i] or XRace.TIANQI_DEMON_BASE_PCT[i] != want_db[i] \
			or XRace.TIANQI_DEMON_BLOOD_PCT[i] != want_dbl[i] or want_db[i] + want_dbl[i] != want_q[i] \
			or XRace.TIANQI_HUMAN_PCT[i] != want_h[i]:
			sum_ok = false
	var human_exp := (1.0 + float(want_h[6]) / 100.0) * (1.0 + float(want_h[6]) / 100.0)
	_check("t1_integer_rate_tables", sum_ok and human_exp <= 1.15 + 1e-9,
		[XRace.TIANQI_RATES_PCT, XRace.TIANQI_DEMON_BASE_PCT, XRace.TIANQI_DEMON_BLOOD_PCT, XRace.TIANQI_HUMAN_PCT, human_exp])

	var lg := _make_logic(true)
	var s := lg.state
	var a := s.actor(1)
	_set_race(s, a, -1, 1)
	_check("t1_effective_rank_unpicked", XRace.effective_rank(a, s) == 0 and _near(XRaceBattle.rate_of(a), 0.0))
	var rank_ok := true
	for rk in range(1, 8):
		_set_race(s, a, 0, rk)
		if XRace.effective_rank(a, s) != rk or not _near(XRaceBattle.rate_of(a), float(want_q[rk - 1]) / 100.0) \
			or not _near(XRace.rate(s, a), float(want_q[rk - 1]) / 100.0):
			rank_ok = false
	# 超 7 阶（含将来叠髓火）封顶 7 阶，不扩第 8 阶
	s.race.actors[str(a.actor_id)]["rank"] = 9
	_check("t1_effective_rank_cap7", rank_ok and XRace.effective_rank(a, s) == 7 and _near(XRaceBattle.rate_of(a), 0.15), XRace.effective_rank(a, s))

	# T716：接境支髓火（XTianqiBrandRealm.race_rank_bonus）后 1～6 阶高一阶、7 阶封顶 7 阶、未选族仍 0、回退开关归原阶
	XZhenqi.data(a)
	a.zhenqi["brand_realm"] = 2
	a.zhenqi["brand"] = XTianqiBrand.node_of(2)
	a.zhenqi["brand_carved"] = 1
	a.zhenqi[XTianqiBrandRealm.KEY] = {"2": "suihuo"}
	_set_race(s, a, -1, 1)
	var suihuo_unpicked := XRace.effective_rank(a, s) == 0
	var suihuo_ranks_ok := true
	for rk in range(1, 7):
		_set_race(s, a, 0, rk)
		var eff := XRace.effective_rank(a, s)
		if eff != rk + 1 \
			or not _near(XRaceBattle.rate_of(a), float(want_q[rk]) / 100.0) \
			or not _near(XRace.rate(s, a), float(want_q[rk]) / 100.0) \
			or not _near(XRaceBattle.raw_rate_of(a), XRace.raw_rate_for_rank(rk + 1)) \
			or not _near(XRaceBattle.human_rate_of(a), float(want_h[rk]) / 100.0) \
			or not _near(XRaceBattle.demon_base_rate_of(a), float(want_db[rk]) / 100.0) \
			or not _near(XRaceBattle.demon_blood_rate_of(a), float(want_dbl[rk]) / 100.0):
			suihuo_ranks_ok = false
	_set_race(s, a, 0, 7)
	var suihuo_cap7 := XRace.effective_rank(a, s) == 7 and _near(XRaceBattle.rate_of(a), 0.15)
	_set_race(s, a, 0, 3)
	XTianqiBrandRealm.LINKS_ENABLED = false
	var suihuo_links_off := XRace.effective_rank(a, s) == 3 and _near(XRaceBattle.rate_of(a), 0.06)
	XTianqiBrandRealm.LINKS_ENABLED = true
	XRaceBattle.TIANQI_3D = false
	var suihuo_3d_off := XRace.effective_rank(a, s) == 3
	XRaceBattle.TIANQI_3D = true
	a.zhenqi[XTianqiBrandRealm.KEY] = {"2": "jingu"}
	var suihuo_other_branch := XRace.effective_rank(a, s) == 3
	_check("t1_suihuo_effective_rank",
		suihuo_unpicked and suihuo_ranks_ok and suihuo_cap7 and suihuo_links_off and suihuo_3d_off and suihuo_other_branch,
		{"unpicked": suihuo_unpicked, "ranks": suihuo_ranks_ok, "cap7": suihuo_cap7,
		 "links_off": suihuo_links_off, "3d_off": suihuo_3d_off, "other": suihuo_other_branch})

	# T716 R1（P2-1 小o 探针）：显式传天启三阶＋髓火、当前 XState.current 为西游档时仍按显式档得 4 阶（8%），反向亦然
	a.zhenqi[XTianqiBrandRealm.KEY] = {"2": "suihuo"}
	_set_race(s, a, 0, 3)
	var s_xy := _make_state(false)
	var a_xy := s_xy.actor(1)
	XZhenqi.data(a_xy)
	a_xy.zhenqi["brand_realm"] = 2
	a_xy.zhenqi["brand"] = XTianqiBrand.node_of(2)
	a_xy.zhenqi["brand_carved"] = 1
	a_xy.zhenqi[XTianqiBrandRealm.KEY] = {"2": "suihuo"}
	_set_race(s_xy, a_xy, 0, 3)
	XState.current = s_xy
	var exp_bonus_tq := XTianqiBrandRealm.race_rank_bonus(a, s)
	var exp_rank_tq := XRace.effective_rank(a, s)
	var exp_rate_tq := XRace.rate(s, a)
	var exp_via_tq := XTianqiBrandRealm.race_rank_via_xrace(a, s)
	XState.current = s
	var exp_bonus_xy := XTianqiBrandRealm.race_rank_bonus(a_xy, s_xy)
	var exp_rank_xy := XRace.effective_rank(a_xy, s_xy)
	var exp_rate_xy := XRace.rate(s_xy, a_xy)
	_check("t1_suihuo_explicit_state",
		exp_bonus_tq == 1 and exp_rank_tq == 4 and _near(exp_rate_tq, 0.08) and exp_via_tq == 4
		and exp_bonus_xy == 0 and exp_rank_xy == 3 and _near(exp_rate_xy, XRace.raw_rate_for_rank(3)),
		{"tq": [exp_bonus_tq, exp_rank_tq, exp_rate_tq, exp_via_tq],
		 "xy": [exp_bonus_xy, exp_rank_xy, exp_rate_xy]})
	lg.end_battle(0)


# ---- 2. 退出终伤池、独立乘区不稀释、总账守卫零违规 ----
func _test_2_exit_final_pool_and_no_dilution() -> void:
	var lg := _make_logic(true)
	var s := lg.state
	var a := s.actor(1)
	var e: XEnemy = lg.enemies[0]
	var sk_phys := XDB.rec("Skills", 1)  # 普通攻击（物理、武器总匹配）
	var sk_mag := XDB.rec("Skills", 1).duplicate(true)
	sk_mag["id"] = 99901
	sk_mag["hitType"] = 2
	sk_mag["damage"] = {"type": 1, "elementId": 2, "formula": "10000", "variance": 0, "critical": true}

	# 给角色穿一件带 +100% 终伤的测试装备，验独立乘区不稀释
	var bonus_eq := {"kind": "armor", "id": 99701, "etypeId": 3, "atypeId": 0, "params": [0, 0, 0, 0, 0, 0, 0, 0],
		"traits": [], "note": "<passiveHarmRi: 100%>"}
	a.keep_unequippable = true
	var slots := a.equip_slots()
	for idx in slots.size():
		if int(slots[idx]) == 3:
			a.equips[idx] = bonus_eq
			break
	a.param_mark_dirty()
	a.refresh_passive()

	XTianqiLedger.violations.clear()
	_set_race(s, a, -1, 1)
	var base_phys := XDamage.calculate(sk_phys, a, e, {"critical": false, "variance": false, "rawValue": 10000.0})
	var base_mag := XDamage.calculate(sk_mag, a, e, {"critical": false, "variance": false, "rawValue": 10000.0})

	# 灵族 7 阶：普攻匹配兵器，独立 ×1.15，不进 finalAdd，不稀释
	_set_race(s, a, 5, 7)
	XRaceBattle.start(lg)
	var ling := XDamage.calculate(sk_phys, a, e, {"critical": false, "variance": false, "rawValue": 10000.0})
	var ling_ratio := float(ling.settled) / maxf(1.0, float(base_phys.settled))
	var ling_hook_add := XTianqiLedger.hook_bonus(ling.moduleTrace, "race-blessings")
	_check("t2_ling_exit_pool_no_dilution", _near(ling_hook_add, 0.0) and _near(ling_ratio, 1.15, 1e-3),
		{"hook_add": ling_hook_add, "ratio": ling_ratio, "base": base_phys.settled, "ling": ling.settled})

	# 神族 7 阶：魔法独立 ×1.15，不进 finalAdd，首魔无视 7.5% 魔防（验证非首魔时纯伤害比 = 1.15）
	_set_race(s, a, 0, 7)
	XRaceBattle.start(lg)
	XRaceBattle.state(lg, a).godTurn = XRaceBattle.turn(lg)  # 跳过首魔无视魔防，纯看魔法乘区
	var god := XDamage.calculate(sk_mag, a, e, {"critical": false, "variance": false, "rawValue": 10000.0})
	var god_ratio := float(god.settled) / maxf(1.0, float(base_mag.settled))
	var god_hook_add := XTianqiLedger.hook_bonus(god.moduleTrace, "race-blessings")
	_check("t2_god_exit_pool_no_dilution", _near(god_hook_add, 0.0) and _near(god_ratio, 1.15, 1e-3),
		{"hook_add": god_hook_add, "ratio": god_ratio})

	# 魔族 7 阶：常驻 ×1.10、血契同乘区 ×1.15（不进 finalAdd，不连乘成 1.155）
	var sk_phys_hit := sk_phys.duplicate(true)
	sk_phys_hit["id"] = 99904
	sk_phys_hit["hitType"] = 1
	var base_phys_hit := XDamage.calculate(sk_phys_hit, a, e, {"critical": false, "variance": false, "rawValue": 10000.0})
	_set_race(s, a, 3, 7, false)
	XRaceBattle.start(lg)
	var demon_base := XDamage.calculate(sk_phys_hit, a, e, {"critical": false, "variance": false, "rawValue": 10000.0})
	var demon_base_ratio := float(demon_base.settled) / maxf(1.0, float(base_phys_hit.settled))
	_set_race(s, a, 3, 7, true)
	XRaceBattle.start(lg)
	var root := XRaceBattle.begin(lg, a, sk_phys_hit, [e], [])
	var demon_blood := XDamage.calculate(sk_phys_hit, a, e, {"critical": false, "variance": false, "rawValue": 10000.0, "raceAction": true})
	XRaceBattle.finish(lg, [])
	var demon_blood_ratio := float(demon_blood.settled) / maxf(1.0, float(base_phys_hit.settled))
	_check("t2_demon_standalone_110_and_115", bool(root.blood)
		and _near(XTianqiLedger.hook_bonus(demon_blood.moduleTrace, "race-blessings"), 0.0)
		and _near(demon_base_ratio, 1.10, 1e-3) and _near(demon_blood_ratio, 1.15, 1e-3),
		{"blood": root.blood, "base_ratio": demon_base_ratio, "blood_ratio": demon_blood_ratio})

	_check("t2_ledger_guard_zero_violations", XTianqiLedger.violations.is_empty(), XTianqiLedger.violations)
	lg.end_battle(0)


# ---- 3. 七族逐族精确数值（含妖神无视防、魔爆伤、蛮生命 ×1.20、蛮反攻 15%、蛮骨 45%、鬼/灵/人） ----
func _test_3_seven_races_exact_values() -> void:
	var lg := _make_logic(true)
	var s := lg.state
	var a := s.actor(1)
	var e: XEnemy = lg.enemies[0]
	var sk_phys := XDB.rec("Skills", 1)
	var sk_mag := XDB.rec("Skills", 1).duplicate(true)
	sk_mag["id"] = 99902
	sk_mag["hitType"] = 2
	sk_mag["damage"] = {"type": 1, "elementId": 2, "formula": "10000", "variance": 0, "critical": true}
	var sk_heal := XDB.rec("Skills", 1).duplicate(true)
	sk_heal["id"] = 99903
	sk_heal["hitType"] = 2
	sk_heal["damage"] = {"type": 3, "elementId": 0, "formula": "1000", "variance": 0, "critical": false}

	# [0] 神族 7 阶：治疗 ×1.15、首魔无视魔防 7.5%（defIgnore.race_m = 0.075）
	_set_race(s, a, -1, 1)
	var base_heal := XDamage.calculate(sk_heal, a, a, {"variance": false, "rawValue": -1000.0})
	_set_race(s, a, 0, 7)
	XRaceBattle.start(lg)
	var god_heal := XDamage.calculate(sk_heal, a, a, {"variance": false, "rawValue": -1000.0})
	var god_first := XDamage.calculate(sk_mag, a, e, {"critical": false, "variance": false, "rawValue": 10000.0})
	var god_di: Dictionary = god_first.breakdown.row.get("defIgnore", {})
	_check("t3_god_heal_115_and_mdef_ignore_7_5",
		_near(float(god_heal.settled) / float(base_heal.settled), 1.15, 1e-3)
		and _near(float(god_di.get("race_m", 0.0)), 0.075),
		{"heal_ratio": float(god_heal.settled) / float(base_heal.settled), "defIgnore": god_di})

	# [1] 妖族 7 阶：无视双防 15%（defIgnore.race_p/m = 0.15），猎物高血 ×1.075、≤30%血 ×1.15
	_set_race(s, a, 1, 7)
	XRaceBattle.start(lg)
	e.hp = e.mhp
	var yao_hi := XDamage.calculate(sk_phys, a, e, {"critical": false, "variance": false, "rawValue": 10000.0})
	var yao_hi_ops: Array = yao_hi.moduleTrace.filter(func(t): return str(t.module) == "race-blessings")[0].ops
	var yao_hi_mul := float(yao_hi_ops.filter(func(o): return o.field == "finalMultiplier")[0].value)
	var yao_di: Dictionary = yao_hi.breakdown.row.get("defIgnore", {})
	e.hp = maxf(1.0, floorf(e.mhp * 0.25))
	var yao_lo := XDamage.calculate(sk_phys, a, e, {"critical": false, "variance": false, "rawValue": 10000.0})
	var yao_lo_ops: Array = yao_lo.moduleTrace.filter(func(t): return str(t.module) == "race-blessings")[0].ops
	var yao_lo_mul := float(yao_lo_ops.filter(func(o): return o.field == "finalMultiplier")[0].value)
	e.hp = e.mhp
	_check("t3_yao_def_ignore_15_and_prey_1075_115",
		_near(float(yao_di.get("race_p", 0.0)), 0.15) and _near(float(yao_di.get("race_m", 0.0)), 0.15)
		and _near(yao_hi_mul, 1.075) and _near(yao_lo_mul, 1.15),
		{"defIgnore": yao_di, "hi": yao_hi_mul, "lo": yao_lo_mul})

	# [2] 人族 7 阶：八项 ×1.03、毒鸡汤整数 7%、T826 去九九六改主动伤害独立 +7%（连乘期望 1.07×1.07=1.1449 ≤ 1.15）
	_set_race(s, a, -1, 1)
	var base_atk := a.param(2)
	_set_race(s, a, 2, 7)
	var human_atk := a.param(2)
	var hq := XRaceBattle.human_rate_of(a)
	XRaceBattle.start(lg)
	var h_no996 := not XRaceBattle.human_extra(lg, a)
	var hf := XRaceBattle.capture(sk_phys, a, e, {})
	var hops: Array = XRaceBattle.build({"facts": {"race": hf}, "item": sk_phys}, {"kind": "normal", "mode": "physical"}).ops
	var h_mul_list := hops.filter(func(o): return o.field == "finalMultiplier")
	var h_mul := float(h_mul_list[0].value) if not h_mul_list.is_empty() else 0.0
	e.hp = e.mhp
	XRaceBattle.begin(lg, a, sk_phys, [e], [])
	var h_mark := XRaceBattle.before_hp(lg, a, sk_phys, e)
	var h_dealt := e.hp - maxf(1.0, e.hp - 10000.0)
	e.hp -= h_dealt
	XRaceBattle.after_hp(lg, a, sk_phys, e, h_mark)
	XRaceBattle.finish(lg, [])
	var h_poisons: Array = XRaceBattle.state(lg, a).poison
	var h_poison_amt := float(h_poisons[0].amount) if not h_poisons.is_empty() else -1.0
	e.hp = e.mhp
	_check("t3_human_param_103_and_rate_7",
		_near(human_atk, XRaceBattle.js_round(base_atk * 1.03))
		and _near(hq, 0.07) and (1.0 + hq) * (1.0 + hq) <= 1.15 + 1e-9
		and h_no996 and _near(h_mul, 1.07)
		and h_dealt > 0.0 and _near(h_poison_amt, h_dealt * 0.07, 1e-3),
		{"base_atk": base_atk, "human_atk": human_atk, "hq": hq, "no996": h_no996, "h_mul": h_mul, "dealt": h_dealt, "poison_amt": h_poison_amt})

	# [3] 魔族 1～7 阶：常驻+血契每阶单次 ≤1.15，爆伤 +q/2（7 阶 +0.075）
	var demon_all_ok := true
	for rk in range(1, 8):
		_set_race(s, a, 3, rk, true)
		XRaceBattle.start(lg)
		var f := XRaceBattle.capture(sk_phys, a, e, {})
		f.blood = true
		var ops: Array = XRaceBattle.build({"facts": {"race": f}, "item": sk_phys}, {"kind": "normal", "mode": "physical"}).ops
		var pm := float(ops.filter(func(o): return o.field == "physicalDamageMultiplier")[0].value)
		var ca := float(ops.filter(func(o): return o.field == "criticalAdd")[0].value)
		var q := float(XRace.TIANQI_RATES_PCT[rk - 1]) / 100.0
		if not _near(pm, 1.0 + q) or pm > 1.15 + 1e-6 or not _near(ca, q / 2.0):
			demon_all_ok = false
	_check("t3_demon_all_7_ranks_cap_115_crit_075", demon_all_ok)

	# [4] 鬼族 7 阶：最大魔法保 ×1.20（预算稿）、消耗保原版 −10%（100→90）、残响 15%
	_set_race(s, a, -1, 1)
	var base_mmp := a.param(1)
	_set_race(s, a, 4, 7)
	var ghost_mmp := a.param(1)
	var ghost_cost := XRaceBattle.cost(a, 100)  # ceil(100 * 0.90) = 90
	_check("t3_ghost_mmp_120_cost_90_echo_15",
		_near(ghost_mmp, XRaceBattle.js_round(base_mmp * 1.20)) and ghost_cost == 90 and _near(XRaceBattle.rate_of(a), 0.15),
		{"base_mmp": base_mmp, "ghost_mmp": ghost_mmp, "cost100": ghost_cost})

	# [5] 灵族 7 阶：武器本体加值保原版 +10%（param_plus）、匹配兵器 ×1.15
	_set_race(s, a, -1, 1)
	var w_atk := 0.0
	for eq in a.equip_list():
		if str(eq.get("kind", "")) == "weapon":
			w_atk += XRaceBattle.weapon_body(eq, 2)
	_set_race(s, a, 5, 7)
	var ling_plus := XRaceBattle.param_plus(a, 2)
	_check("t3_ling_weapon_body_10_pct", w_atk > 0.0 and _near(ling_plus, w_atk * 0.10),
		{"weapon_body_atk": w_atk, "param_plus": ling_plus})

	# [6] 蛮族 7 阶：最大生命保 ×1.20（预算稿附表一）、首击上限保原版 35%（5 阶 50%）、反攻独立 ×1.15（非 1.30/1.225）
	_set_race(s, a, -1, 1)
	var base_mhp := a.param(0)
	_set_race(s, a, 6, 7)
	var barb_mhp := a.param(0)
	XRaceBattle.start(lg)
	var st_b := XRaceBattle.state(lg, a)
	st_b.maxHp = 10000.0
	st_b.counter = {"target": e, "until": 99}
	var root_b := XRaceBattle.begin(lg, a, sk_phys, [e], [])
	var barb_cnt := XDamage.calculate(sk_phys, a, e, {"critical": false, "variance": false, "rawValue": 10000.0, "raceAction": true})
	XRaceBattle.finish(lg, [])
	var barb_ops: Array = barb_cnt.moduleTrace.filter(func(t): return str(t.module) == "race-blessings")[0].ops
	var barb_mul := float(barb_ops.filter(func(o): return o.field == "finalMultiplier")[0].value)
	# 蛮骨首击上限保原版：7 阶 0.75 - 2*0.20 = 0.35（3500），5 阶 0.50（5000）
	XRaceBattle.start(lg)
	XRaceBattle.state(lg, a).maxHp = 10000.0
	a.hp = 10000.0
	var eroot := XRaceBattle.begin(lg, e, sk_phys, [a], [])
	var mark := XRaceBattle.before_hp(lg, e, sk_phys, a)
	var allowed_7 := XRaceBattle.limit_loss(lg, a, 9000.0)
	XRaceBattle.after_hp(lg, e, sk_phys, a, mark)
	XRaceBattle.finish(lg, [])
	_set_race(s, a, 6, 5)
	XRaceBattle.start(lg)
	XRaceBattle.state(lg, a).maxHp = 10000.0
	a.hp = 10000.0
	XRaceBattle.begin(lg, e, sk_phys, [a], [])
	var mark5 := XRaceBattle.before_hp(lg, e, sk_phys, a)
	var allowed_5 := XRaceBattle.limit_loss(lg, a, 9000.0)
	XRaceBattle.after_hp(lg, e, sk_phys, a, mark5)
	XRaceBattle.finish(lg, [])
	_check("t3_barb_mhp_120_counter_115_cap_35",
		_near(barb_mhp, XRaceBattle.js_round(base_mhp * 1.20))
		and _near(barb_mul, 1.15)
		and _near(allowed_7, 3500.0) and _near(allowed_5, 5000.0),
		{"base_mhp": base_mhp, "barb_mhp": barb_mhp, "counter_mul": barb_mul, "cap_7": allowed_7, "cap_5": allowed_5, "root_cnt": root_b.counter != null, "eroot": eroot != null})
	lg.end_battle(0)


# ---- 4. 对 T256 unrace 逐族核验（渡鸦魔攻、奈叶生命/魔法，满额 + 内层减益） ----
func _test_4_t256_unrace() -> void:
	var s := _make_state(true)
	XTianqi._joining = true
	s.add_actor(XRaven.ACTOR)
	s.add_actor(XNanoha.ACTOR)
	XTianqi._joining = false
	var raven := s.actor(XRaven.ACTOR)
	var nanoha := s.actor(XNanoha.ACTOR)
	raven.change_level(60)
	nanoha.change_level(60)
	var r_row := XTianqiGrowth.actor_row(XTianqiGrowth.RAVEN)
	var n_row := XTianqiGrowth.actor_row(XTianqiGrowth.NANOHA)
	var r_base := float(r_row.base)
	var r_share := float(r_row.share)
	var n_base := float(n_row.base)
	var n_share := float(n_row.share)
	var need_r := int(r_row.get("need_skill", 0))
	s.actor_advance[XRaven.ACTOR] = 5
	if need_r > 0 and not raven.skill_ids.has(need_r):
		raven.learn_skill(need_r)
	var r_per := float(r_row.flat["4"])
	var n_hp_per := float(n_row.flat["0"])
	var n_mp_per := float(n_row.flat["1"])
	var r24 := r_base + 36.0 * r_share
	var n24 := n_base + 36.0 * n_share

	# 全七族 × 1/4/7 阶：渡鸦魔攻与奈叶生命/魔法的 24 层净增幅精确等于 24 * per
	var all_exact := true
	var bad_cases := []
	for race_id in 7:
		for rk in [1, 4, 7]:
			_set_race(s, raven, race_id, rk)
			_set_race(s, nanoha, race_id, rk)
			s.raven["soul"] = r_base
			raven.param_mark_dirty()
			var r0 := raven.param(4)
			s.raven["soul"] = r24
			raven.param_mark_dirty()
			var r1 := raven.param(4)
			if not _near(r1 - r0, 24.0 * r_per):
				all_exact = false
				bad_cases.append(["raven", race_id, rk, r1 - r0, 24.0 * r_per])

			s.flags[XTianqiGrowth.NANOHA_FLAG] = {str(XNanoha.ACTOR): n_base}
			nanoha.param_mark_dirty()
			var nh0 := nanoha.param(0)
			var nm0 := nanoha.param(1)
			s.flags[XTianqiGrowth.NANOHA_FLAG] = {str(XNanoha.ACTOR): n24}
			nanoha.param_mark_dirty()
			var nh1 := nanoha.param(0)
			var nm1 := nanoha.param(1)
			if not _near(nh1 - nh0, 24.0 * n_hp_per) or not _near(nm1 - nm0, 24.0 * n_mp_per):
				all_exact = false
				bad_cases.append(["nanoha", race_id, rk, nh1 - nh0, 24.0 * n_hp_per, nm1 - nm0, 24.0 * n_mp_per])
	_check("t4_unrace_all_7_races_ranks_exact", all_exact, bad_cases)

	# 内层减益（before = 0.7 * inner）下人/鬼/蛮 unrace 与公式完全一致
	var debuff_ok := true
	for pair in [[2, 4, raven], [4, 1, nanoha], [6, 0, nanoha]]:
		var rid: int = pair[0]
		var pid: int = pair[1]
		var act: XActor = pair[2]
		_set_race(s, act, rid, 7)
		var inner := act.param_before_alien(pid)
		var before := floorf(inner * 0.7)
		var after := XRaceBattle.param(act, pid, before)
		var got := XTianqiGrowth.unrace(act, pid, before, after)
		var f := XTianqiGrowth.param_flat(act, pid)
		var fe := roundf(f * before / inner)
		var want := XRaceBattle.param(act, pid, before - fe) + fe
		if not _near(got, want):
			debuff_ok = false
	_check("t4_unrace_inner_debuff_exact", debuff_ok)


# ---- 5. 天启篇菜单文案 ----
func _test_5_menu_effects_text() -> void:
	var s := _make_state(true)
	XState.current = s
	var god7 := "\n".join(XRace.effects(0, 7))
	var yao7 := "\n".join(XRace.effects(1, 7))
	var hum7 := "\n".join(XRace.effects(2, 7))
	var dem7 := "\n".join(XRace.effects(3, 7))
	var gho7 := "\n".join(XRace.effects(4, 7))
	var lin7 := "\n".join(XRace.effects(5, 7))
	var bar7 := "\n".join(XRace.effects(6, 7))
	var all_txt := "\n".join([god7, yao7, hum7, dem7, gho7, lin7, bar7])
	_check("t5_tianqi_menu_text_7_races",
		not all_txt.contains("独立乘区") and not all_txt.contains("同乘区")
		and god7.contains("+15%") and god7.contains("7.5%")
		and yao7.contains("15%") and yao7.contains("+7.5%") and yao7.contains("猎物生命不高于30%")
		and hum7.contains("+3%") and hum7.contains("主动伤害+7%") and hum7.contains("有效主动伤害的7%")
		and dem7.contains("+10%") and dem7.contains("物理伤害再+5%（合计+15%）") and dem7.contains("暴击伤害+7.5%")
		and gho7.contains("最大魔法值+20%") and gho7.contains("-10%") and gho7.contains("15%残响")
		and lin7.contains("武器本体正向属性+10%") and lin7.contains("+15%")
		and bar7.contains("最大生命+20%") and bar7.contains("35%") and bar7.contains("+15%") and not bar7.contains("30%"),
		{"god": god7, "yao": yao7, "hum": hum7, "dem": dem7, "gho": gho7, "lin": lin7, "bar": bar7})

	# T716 R1（P2-2 小o 探针）：race_menu.gd 当前加成／下一阶预览／角色页／进阶确认／换族确认按生效阶位显示，西游档零改动
	var a := s.actor(1)
	XZhenqi.data(a)
	a.zhenqi["brand_realm"] = 2
	a.zhenqi["brand"] = XTianqiBrand.node_of(2)
	a.zhenqi["brand_carved"] = 1
	a.zhenqi[XTianqiBrandRealm.KEY] = {"2": "suihuo"}
	_set_race(s, a, 0, 3)
	XRace.state(s)["default"] = 0
	var menu := XRaceMenu.new()
	add_child(menu)
	var card3 := menu.member_card({"actor": a})
	var cur3: Array = card3.sections[0].rows.map(func(r): return str(r.text))
	var nxt3_all: Array = card3.sections[1].rows.map(func(r): return str(r.text))
	var nxt3_fx: Array = nxt3_all.slice(0, nxt3_all.size() - 1)
	menu.actor_page(a)
	var actor_info := "\n".join(menu.log.back().info)
	menu._actor_row({"key": "rank"}, a, 0)
	var up_info := "\n".join(menu.log.back().info)
	menu._race_confirm({"race": 0}, a)
	var rc_info := "\n".join(menu.log.back().info)
	# 6 阶叠髓火：当前 7 阶（+15%），下一阶预览也封顶 7 阶（+15%）
	_set_race(s, a, 0, 6)
	var card6 := menu.member_card({"actor": a})
	var cur6: Array = card6.sections[0].rows.map(func(r): return str(r.text))
	var nxt6_all: Array = card6.sections[1].rows.map(func(r): return str(r.text))
	var nxt6_fx: Array = nxt6_all.slice(0, nxt6_all.size() - 1)
	# 回退关着 LINKS_ENABLED=false：3 阶退回显示 3 阶（+6%）／下一阶 4 阶（+8%）
	_set_race(s, a, 0, 3)
	XTianqiBrandRealm.LINKS_ENABLED = false
	var card3_off := menu.member_card({"actor": a})
	var cur3_off: Array = card3_off.sections[0].rows.map(func(r): return str(r.text))
	var nxt3_off_all: Array = card3_off.sections[1].rows.map(func(r): return str(r.text))
	var nxt3_off_fx: Array = nxt3_off_all.slice(0, nxt3_off_all.size() - 1)
	XTianqiBrandRealm.LINKS_ENABLED = true
	# 西游档写有境 2＋髓火：仍按原 3 阶／4 阶原版文案显示，零改动
	var s_xy := _make_state(false)
	var a_xy := s_xy.actor(1)
	XZhenqi.data(a_xy)
	a_xy.zhenqi["brand_realm"] = 2
	a_xy.zhenqi["brand"] = XTianqiBrand.node_of(2)
	a_xy.zhenqi["brand_carved"] = 1
	a_xy.zhenqi[XTianqiBrandRealm.KEY] = {"2": "suihuo"}
	_set_race(s_xy, a_xy, 0, 3)
	XState.current = s_xy
	var card_xy := menu.member_card({"actor": a_xy})
	var cur_xy: Array = card_xy.sections[0].rows.map(func(r): return str(r.text))
	var nxt_xy_all: Array = card_xy.sections[1].rows.map(func(r): return str(r.text))
	var nxt_xy_fx: Array = nxt_xy_all.slice(0, nxt_xy_all.size() - 1)
	var want_xy_cur := XRace.effects(0, 3, s_xy)
	var want_xy_nxt := XRace.effects(0, 4, s_xy)
	XState.current = s
	remove_child(menu)
	menu.free()
	_check("t5_race_menu_suihuo_effective_rank",
		cur3 == XRace.effects(0, 4, s) and "\n".join(cur3).contains("+8%") and not "\n".join(cur3).contains("+6%")
		and nxt3_fx == XRace.effects(0, 5, s) and "\n".join(nxt3_fx).contains("+10%")
		and actor_info.contains("+8%") and not actor_info.contains("+6%")
		and up_info.contains("+10%")
		and rc_info.contains("+8%") and not rc_info.contains("+6%")
		and cur6 == XRace.effects(0, 7, s) and nxt6_fx == XRace.effects(0, 7, s)
		and cur3_off == XRace.effects(0, 3, s) and nxt3_off_fx == XRace.effects(0, 4, s)
		and cur_xy == want_xy_cur and nxt_xy_fx == want_xy_nxt,
		{"cur3": cur3, "nxt3": nxt3_fx, "actor": actor_info, "up": up_info, "rc": rc_info,
		 "cur6": cur6, "nxt6": nxt6_fx, "cur3_off": cur3_off, "cur_xy": cur_xy})


# ---- 6. 回退开关 TIANQI_3D=false 与西游档零改动 ----
func _test_6_rollback_and_xiyou_untouched() -> void:
	# 6a. 天启篇回退开关 TIANQI_3D=false：退回原版 20%、魔血契 30% / 蛮反攻 30% 且走 finalAdd 归池
	var lg_tq := _make_logic(true)
	var s_tq := lg_tq.state
	var a_tq := s_tq.actor(1)
	var e_tq: XEnemy = lg_tq.enemies[0]
	var sk_phys := XDB.rec("Skills", 1)
	XRaceBattle.TIANQI_3D = false
	_set_race(s_tq, a_tq, 6, 7)
	XRaceBattle.start(lg_tq)
	XRaceBattle.state(lg_tq, a_tq).counter = {"target": e_tq, "until": 99}
	XRaceBattle.begin(lg_tq, a_tq, sk_phys, [e_tq], [])
	var rb := XDamage.calculate(sk_phys, a_tq, e_tq, {"critical": false, "variance": false, "rawValue": 10000.0, "raceAction": true})
	XRaceBattle.finish(lg_tq, [])
	var rb_add := XTianqiLedger.hook_bonus(rb.moduleTrace, "race-blessings")
	var rb_txt := "\n".join(XRace.effects(6, 7))
	XRaceBattle.TIANQI_3D = true
	_check("t6_tianqi_rollback_restores_old", _near(rb_add, 0.30) and rb_txt.contains("30%"), {"rb_add": rb_add, "txt": rb_txt})
	lg_tq.end_battle(0)

	# 6b. 西游档（TIANQI_3D=true）：完全走原版 5～20%、魔血契两段连乘、蛮反攻 30%、5 阶蛮骨 0.45→0.5 特判、原版菜单文案
	var lg_xy := _make_logic(false)
	var s_xy := lg_xy.state
	var a_xy := s_xy.actor(1)
	var e_xy: XEnemy = lg_xy.enemies[0]
	_set_race(s_xy, a_xy, 3, 7, true)
	XRaceBattle.start(lg_xy)
	var xy_f := XRaceBattle.capture(sk_phys, a_xy, e_xy, {})
	xy_f.blood = true
	var xy_ops: Array = XRaceBattle.build({"facts": {"race": xy_f}, "item": sk_phys}, {"kind": "normal", "mode": "physical"}).ops
	var xy_pm_ops: Array = xy_ops.filter(func(o): return o.field == "physicalDamageMultiplier")
	_set_race(s_xy, a_xy, 6, 5)  # 原版 5 阶 q=0.15 → 0.75-0.30=0.45 特判 0.50
	XRaceBattle.start(lg_xy)
	XRaceBattle.state(lg_xy, a_xy).maxHp = 10000.0
	a_xy.hp = 10000.0
	XRaceBattle.begin(lg_xy, e_xy, sk_phys, [a_xy], [])
	var xy_mark := XRaceBattle.before_hp(lg_xy, e_xy, sk_phys, a_xy)
	var xy_cap5 := XRaceBattle.limit_loss(lg_xy, a_xy, 9000.0)
	XRaceBattle.after_hp(lg_xy, e_xy, sk_phys, a_xy, xy_mark)
	XRaceBattle.finish(lg_xy, [])
	var xy_txt := "\n".join(XRace.effects(6, 7))
	_set_race(s_xy, a_xy, 2, 7)
	var xy_hq := XRaceBattle.human_rate_of(a_xy)
	# T716：西游档即使写有境 2＋髓火，XRace.effective_rank 仍恒返回原始阶位
	XZhenqi.data(a_xy)
	a_xy.zhenqi["brand_realm"] = 2
	a_xy.zhenqi["brand"] = XTianqiBrand.node_of(2)
	a_xy.zhenqi["brand_carved"] = 1
	a_xy.zhenqi[XTianqiBrandRealm.KEY] = {"2": "suihuo"}
	_set_race(s_xy, a_xy, 0, 3)
	var xy_suihuo_rank := XRace.effective_rank(a_xy, s_xy)
	_set_race(s_xy, a_xy, 2, 7)
	_check("t6_xiyou_zero_change",
		not XRaceBattle.tianqi_3d_on(s_xy)
		and _near(XRaceBattle.rate_of(a_xy), 0.20)
		and _near(xy_hq, 0.10)
		and xy_suihuo_rank == 3
		and xy_pm_ops.size() == 2
		and _near(float(xy_pm_ops[0].value), 1.20)
		and _near(float(xy_pm_ops[1].value), 1.10)
		and _near(xy_cap5, 5000.0)
		and xy_txt.contains("30%"),
		{"rate7": XRaceBattle.rate_of(a_xy), "xy_hq": xy_hq, "xy_suihuo_rank": xy_suihuo_rank, "pm_ops": xy_pm_ops, "cap5": xy_cap5, "txt": xy_txt})
	lg_xy.end_battle(0)
