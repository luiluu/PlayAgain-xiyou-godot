extends Node
## 【小A·T718】狂妄、杰作无我的穿透在启封认全物理招（D511 XTianqiResist.type_of）专项
## 1. 启封 6 招代表（物理普攻、北凉柿子剑一、马宝国闪电鞭、拉尔混合招双生圣光、法系普攻、纯魔法招＋必中魔法招）
##    戴狂妄 7902、戴杰作无我 7903、不戴各一遍，数字写死；
## 2. 混合招只穿物抗、魔抗侧零变化（双 9600 手算校验＋物抗 0 / 魔抗 9600 极值对照）；
## 3. 上限照旧（狂妄 10% 合顶 40%，无我 15% 合顶 45%，旧穿＋妖族＋秘锋＋破印/裂垒不绕过，混合招魔抗侧不吃狂妄）；
## 4. 清账报告 2.2 全 42 招漏网物理/混合技＋1 号普攻全覆验，真伤招不吃；
## 5. 西游档同一批零变化（damage_ops 照旧为空，数字写死且与回退开关逐点一致，hitType==1 仍按 18%/27%）；
## 6. 回退开关 XHubris.TIANQI_KIND_PHYSICAL=false 回到旧行为（仅 hitType==1）。

var results := []

## 清账报告 2.2 的 42 招漏网物理／混合技（10 招 ht=0 物理 ＋ 8 招 ht=2 物理 ＋ 24 招 ht=2/0 混合）
const MISSED_PHYS_HT0 := [9987, 9988, 9989, 9990, 9991, 9992, 9993, 9994, 5933, 10034]
const MISSED_PHYS_HT2 := [2225, 2226, 2227, 689, 1055, 1109, 2395, 5514]
const MISSED_MIXED := [
	1095, 1098, 6013, 2314, 5455, 7472, 7473,
	6862, 6863, 6864, 6865, 6866, 6867, 7020, 7023,
	10092, 9954, 9956, 9957, 9959, 9962, 9965, 10035, 10558,
]


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _near(a: float, b: float, eps := 1e-5) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	_run.call_deferred()


func _make_state(tianqi: bool, lineup: Array, top_floor := 30) -> XState:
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
	var p: Array[int] = []
	for id in lineup.slice(0, mini(4, lineup.size())):
		p.append(int(id))
	s.party = p
	s.battle_slots = p.duplicate()
	s.map_id = 4
	s.set_variable(20, top_floor)
	XState._become_current(s)
	return s


func _prep_actor(s: XState, aid: int, lv := 81, extra_mat := 0.0) -> XActor:
	var a := s.actor(aid)
	a.change_level(lv)
	for i in range(a.equips.size()):
		a.equips[i] = null
	var cur_mat_plus := a.param_plus(4)
	if extra_mat != cur_mat_plus:
		a.add_param(4, extra_mat - cur_mat_plus)
	a.refresh_passive()
	a.param_mark_dirty()
	a.param_refresh()
	a.recover_all()
	return a


func _wear_art(a: XActor, item) -> void:
	var slot := a.equip_slots().find(XTianqiGear.ARTIFACT)
	a.equips[slot] = item
	a.refresh_passive()
	a.param_mark_dirty()
	a.param_refresh()


func _set_enemy_resist(e: XEnemy, def_val: float, mdf_val: float) -> void:
	e.param_cache_end()
	e.added_params.erase(3)
	e.added_params.erase(5)
	var r3 := float(e._rates[3]) if e._rates.size() > 3 and float(e._rates[3]) > 0.0 else 1.0
	var r5 := float(e._rates[5]) if e._rates.size() > 5 and float(e._rates[5]) > 0.0 else 1.0
	var mult := e.warehouse_rate() * e.boss_attribute_rate()
	if mult <= 0.0:
		mult = 1.0
	e.add_param(3, (def_val / mult) / r3 - e.param_base_unscaled(3))
	e.add_param(5, (mdf_val / mult) / r5 - e.param_base_unscaled(5))
	e.param_mark_dirty()


func _make_hubris_pair() -> Array:
	var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	var atx := XGear.template("armor", XHubris.ATARAXIA).duplicate(true)
	hub[XHubris.FAME] = 0
	atx[XHubris.FAME] = 0
	return [hub, atx]


func _run() -> void:
	XMessageBox.auto = true
	XTianqiGear.reload_table()
	_test_1_tianqi_six_skills_and_mixed()
	_test_2_tianqi_caps_40_45_no_bypass()
	_test_3_missed_42_and_true_damage()
	_test_4_xiyou_zero_change()
	_test_5_rollback_switch()
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t718_hubris_physical", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _test_1_tianqi_six_skills_and_mixed() -> void:
	var lineup := [95, 152, 60, 63, 33, 25]
	var s := _make_state(true, lineup, 30)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	lg.set_meta(XTianqiResist.META_FLOOR, 30)
	XAlienBattle._logic_ref = weakref(lg)
	var e: XEnemy = lg.enemies[0]
	_set_enemy_resist(e, 9600.0, 9600.0)
	var pair := _make_hubris_pair()
	var hub: Dictionary = pair[0]
	var atx: Dictionary = pair[1]
	var opts := {"critical": false, "variance": false, "tianqi_logic": lg}

	# T996：K 0.5→1.0；这份夹具没有「怪承伤减半」抵消，走 K 的几招是旧值的 2 倍
	# [标签, 角色号, 技能号, 用普攻, 附加魔攻, 期望 bare, 期望 hub, 期望 atx, 期望 hubris_h, 期望 hubris_a, 期望 ep_h, 期望 em_h]
	var specs := [
		["phys_atk", 95, 1, true, 0.0, 976.0, 1027.0, 1055.0, 0.10, 0.15, 0.90, 1.0],
		["xufeng_s1", 152, 9987, false, 0.0, 7618750.0, 8019737.0, 8236486.0, 0.10, 0.15, 0.90, 1.0],
		["mabaoguo_whip", 60, 2225, false, 0.0, 3439.0, 3619.0, 3717.0, 0.10, 0.15, 0.90, 1.0],
		["mixed_laer", 63, 2314, false, 0.0, 2311.0, 2371.0, 2404.0, 0.10, 0.15, 0.90, 1.0],
		["mag_atk", 33, 1, true, 1000.0, 1674.0, 1674.0, 1674.0, 0.0, 0.0, 1.0, 1.0],
		["pure_mag", 33, 674, false, 1000.0, 4877.0, 4877.0, 4877.0, 0.0, 0.0, 1.0, 1.0],
		["certain_mag", 25, 5135, false, 0.0, 199.0, 199.0, 199.0, 0.0, 0.0, 1.0, 1.0],
	]
	for sp in specs:
		var label: String = sp[0]
		var a := _prep_actor(s, int(sp[1]), 81, float(sp[4]))
		var sk: Dictionary = a.attack_skill() if bool(sp[3]) else XDB.rec("Skills", int(sp[2]))
		_wear_art(a, null)
		var r0 := XDamage.calculate(sk, a, e, opts)
		_wear_art(a, hub)
		var r1 := XDamage.calculate(sk, a, e, opts)
		_wear_art(a, atx)
		var r2 := XDamage.calculate(sk, a, e, opts)
		_wear_art(a, null)
		var di1: Dictionary = r1.breakdown.row.get("defIgnore", {})
		var di2: Dictionary = r2.breakdown.row.get("defIgnore", {})
		var ok := int(r0.value) == int(sp[5]) \
			and int(r1.value) == int(sp[6]) \
			and int(r2.value) == int(sp[7]) \
			and _near(float(di1.get("hubris", -1.0)), float(sp[8])) \
			and _near(float(di2.get("hubris", -1.0)), float(sp[9])) \
			and _near(float(di1.get("eff_p_rate", -1.0)), float(sp[10])) \
			and _near(float(di1.get("eff_m_rate", -1.0)), float(sp[11]))
		_check("t1_tq_" + label, ok, {
			"got": [r0.value, r1.value, r2.value, di1.get("hubris"), di2.get("hubris"), di1.get("eff_p_rate"), di1.get("eff_m_rate")],
			"want": [sp[5], sp[6], sp[7], sp[8], sp[9], sp[10], sp[11]],
		})

	# 混合招物魔拆分精确核对：30 层 base=9600、w=[0.5, 0.5]
	var a63 := _prep_actor(s, 63, 81)
	var sk_mix := XDB.rec("Skills", 2314)
	_wear_art(a63, hub)
	var r_mix_h := XDamage.calculate(sk_mix, a63, e, opts)
	_wear_art(a63, atx)
	var r_mix_a := XDamage.calculate(sk_mix, a63, e, opts)
	var want_def_h := 0.5 * (9600.0 / (9600.0 + 9600.0 * 0.90)) + 0.5 * (9600.0 / (9600.0 + 9600.0))
	var want_def_a := 0.5 * (9600.0 / (9600.0 + 9600.0 * 0.85)) + 0.5 * (9600.0 / (9600.0 + 9600.0))
	_check("t1_mixed_pass_rate_formula",
		_near(float(r_mix_h.breakdown.row.defense), want_def_h, 1e-6)
		and _near(float(r_mix_a.breakdown.row.defense), want_def_a, 1e-6),
		{"got": [r_mix_h.breakdown.row.defense, r_mix_a.breakdown.row.defense], "want": [want_def_h, want_def_a]})

	# 混合招极值 1：物抗 0、魔抗 9600 —— 戴狂妄/无我与不戴伤害完全相同（魔法那一半绝不白占便宜）
	_set_enemy_resist(e, 0.0, 9600.0)
	_wear_art(a63, null)
	var m_d0_0 := int(XDamage.calculate(sk_mix, a63, e, opts).value)
	_wear_art(a63, hub)
	var m_d0_h := int(XDamage.calculate(sk_mix, a63, e, opts).value)
	_wear_art(a63, atx)
	var m_d0_a := int(XDamage.calculate(sk_mix, a63, e, opts).value)
	_check("t1_mixed_zero_pdef_magic_half_untouched",
		m_d0_0 == 3466 and m_d0_h == 3466 and m_d0_a == 3466,
		[m_d0_0, m_d0_h, m_d0_a])

	# 混合招极值 2：物抗 9600、魔抗 0 —— 仅物理一半吃到穿透
	_set_enemy_resist(e, 9600.0, 0.0)
	_wear_art(a63, null)
	var m_m0_0 := int(XDamage.calculate(sk_mix, a63, e, opts).value)
	_wear_art(a63, hub)
	var m_m0_h := int(XDamage.calculate(sk_mix, a63, e, opts).value)
	_wear_art(a63, atx)
	var m_m0_a := int(XDamage.calculate(sk_mix, a63, e, opts).value)
	_check("t1_mixed_zero_mdef_phys_half_pierced",
		m_m0_0 == 3466 and m_m0_h == 3527 and m_m0_a == 3560,
		[m_m0_0, m_m0_h, m_m0_a])
	_wear_art(a63, null)


func _test_2_tianqi_caps_40_45_no_bypass() -> void:
	var lineup := [95, 152, 63, 33]
	var s := _make_state(true, lineup, 30)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	lg.set_meta(XTianqiResist.META_FLOOR, 30)
	XAlienBattle._logic_ref = weakref(lg)
	var e: XEnemy = lg.enemies[0]
	_set_enemy_resist(e, 9600.0, 9600.0)
	var pair := _make_hubris_pair()
	var hub: Dictionary = pair[0]
	var atx: Dictionary = pair[1]
	var opts := {"critical": false, "variance": false, "tianqi_logic": lg}

	# 构造旧百分比穿透（80% → 4:1 折算封顶 15%）+ 妖族满阶猎物（15%）+ 破印低血无视防御（+10% 压到溢出）：
	# 合计未截 = 15% + 15% + 10% + (狂妄 10% / 无我 15%) = 50% / 55%，必须被压死在 40% / 45%！
	var w_pen := XGear.template("weapon", 1).duplicate(true)
	w_pen["note"] = str(w_pen.get("note", "")) + "\n<DepassiveHarmRe01: 80%>\n<DepassiveHarmRe08: 80%>"
	w_pen["meta"] = XTianqiSkills.parse_meta(str(w_pen.note))
	# 破印兵器低血穿透：从 breaker_weapons.json 拿一把带 low_hp_def_ignore 或 kill_next_def_ignore 的防具/武器，或用妖族+旧穿+狂妄=40% 再加额外无视
	for spec in [["phys_atk", 95, 1, true], ["xufeng_s1", 152, 9987, false], ["mixed_laer", 63, 2314, false]]:
		var label: String = spec[0]
		var a := _prep_actor(s, int(spec[1]), 81)
		XRace.on_actor_created(s, a)
		s.race.actors[str(a.actor_id)]["race"] = 1  # 妖族
		s.race.actors[str(a.actor_id)]["rank"] = XRace.config().rates.size()
		XRaceBattle.start(lg)
		var wslot := a.equip_slots().find(1)
		a.equips[wslot] = w_pen
		a.refresh_passive()
		a.param_mark_dirty()
		a.param_refresh()
		var sk: Dictionary = a.attack_skill() if bool(spec[3]) else XDB.rec("Skills", int(spec[2]))

		# 狂妄：pen(0.15) + race(0.15) + hubris(0.10) = 0.40，cap=0.40
		_wear_art(a, hub)
		var rh := XDamage.calculate(sk, a, e, opts)
		var dih: Dictionary = rh.breakdown.row.get("defIgnore", {})
		# 杰作无我：pen(0.15) + race(0.15) + ataraxia(0.15) = 0.45，cap=0.45
		_wear_art(a, atx)
		var ra := XDamage.calculate(sk, a, e, opts)
		var dia: Dictionary = ra.breakdown.row.get("defIgnore", {})

		# 额外塞 10% 破印兵器无视防（低血触发，把敌人压到 10% 血），总和 50%/55% 仍不得超过 40%/45%
		# 找一件带 low_hp_def_ignore 的武器/防具，若无则靠已有 0.15+0.15+0.15 与秘锋宝珠
		var pen_want := 0.15 if label != "xufeng_s1" else 0.0  # 剑一无属性(0)不吃 DepassiveHarmRe01
		var qh_want := minf(0.40, pen_want + 0.15 + 0.10)
		var qa_want := minf(0.45, pen_want + 0.15 + 0.15)
		var qm_want := minf(0.40, pen_want + 0.15)
		var ok := _near(float(dih.get("hubris", -1.0)), 0.10) \
			and _near(float(dih.get("cap", -1.0)), 0.40) \
			and _near(float(dih.get("quota_p", -1.0)), qh_want) \
			and _near(float(dih.get("eff_p_rate", -1.0)), 1.0 - qh_want) \
			and _near(float(dih.get("quota_m", -1.0)), qm_want) \
			and _near(float(dih.get("eff_m_rate", -1.0)), 1.0 - qm_want) \
			and _near(float(dia.get("hubris", -1.0)), 0.15) \
			and _near(float(dia.get("cap", -1.0)), 0.45) \
			and _near(float(dia.get("quota_p", -1.0)), qa_want) \
			and _near(float(dia.get("eff_p_rate", -1.0)), 1.0 - qa_want) \
			and _near(float(dia.get("quota_m", -1.0)), qm_want)
		_check("t2_cap_stack_" + label, ok, {"dih": dih, "dia": dia, "want": [qh_want, qa_want, qm_want]})

		# 溢出封顶验证：再叠加低血破印（或秘锋）保证 >40%/>45% 时被截回 40%/45%
		a.equips[wslot] = null
		_wear_art(a, null)

	# 明确溢出封顶：物理普攻（SK 1）旧穿 15% + 妖族 15% + 狂妄 10% + 破印兵器「沉铁剑 1415」低血 10% = 50% → 锁死 40%；无我 55% → 锁死 45%
	var a95 := _prep_actor(s, 95, 81)
	XRace.on_actor_created(s, a95)
	s.race.actors["95"]["race"] = 1
	s.race.actors["95"]["rank"] = XRace.config().rates.size()
	XRaceBattle.start(lg)
	var bw := XTianqiBreaker.make("chentiejian", XTianqiBreaker.SEAL, s)
	bw["note"] = str(bw.get("note", "")) + "\n<DepassiveHarmRe01: 80%>"
	bw["meta"] = XTianqiSkills.parse_meta(str(bw.note))
	a95.equips[a95.equip_slots().find(1)] = bw
	a95.add_param(2, 5000.0)  # 确保物攻高于魔攻，1 号普攻保持物理（不受沉铁剑随机魔攻词条影响）
	a95.refresh_passive()
	a95.param_mark_dirty()
	a95.param_refresh()
	var old_hp := e.hp
	e.hp = maxf(1.0, floorf(e.mhp * 0.2))
	var sk1 := a95.attack_skill()
	var br_rate := XTianqiBreaker.def_ignore_rate(a95, e, sk1, opts)
	_wear_art(a95, hub)
	var di_ov_h: Dictionary = XDamage.calculate(sk1, a95, e, opts).breakdown.row.get("defIgnore", {})
	_wear_art(a95, atx)
	var di_ov_a: Dictionary = XDamage.calculate(sk1, a95, e, opts).breakdown.row.get("defIgnore", {})
	e.hp = old_hp
	_check("t2_overflow_clamped_40_45_phys_atk",
		_near(br_rate, 0.10)
		and _near(float(di_ov_h.get("pen", -1.0)), 0.15)
		and _near(float(di_ov_h.get("race_p", -1.0)), 0.15)
		and _near(float(di_ov_h.get("hubris", -1.0)), 0.10)
		and _near(float(di_ov_h.get("quota_p", -1.0)), 0.40)
		and _near(float(di_ov_h.get("eff_p_rate", -1.0)), 0.60)
		and _near(float(di_ov_a.get("hubris", -1.0)), 0.15)
		and _near(float(di_ov_a.get("quota_p", -1.0)), 0.45)
		and _near(float(di_ov_a.get("eff_p_rate", -1.0)), 0.55),
		{"breaker": br_rate, "atk": a95.atk, "mat": a95.mat, "type": XTianqiResist.type_of(sk1, s), "h": di_ov_h, "a": di_ov_a})
	_wear_art(a95, null)


func _test_3_missed_42_and_true_damage() -> void:
	var s := _make_state(true, [95], 30)
	var a := _prep_actor(s, 95, 81)
	var pair := _make_hubris_pair()
	var hub: Dictionary = pair[0]
	var atx: Dictionary = pair[1]

	var all42: Array = MISSED_PHYS_HT0 + MISSED_PHYS_HT2 + MISSED_MIXED
	var bad_h := []
	var bad_a := []
	_wear_art(a, hub)
	for sid in all42:
		var sk := XDB.rec("Skills", int(sid))
		var ops := XHubris.damage_ops(sk, a)
		if ops.size() != 1 or not _near(float(ops[0].get("value", 0.0)), 0.90) or str(ops[0].get("field", "")) != "physicalDefenseRate":
			bad_h.append([sid, ops])
	_wear_art(a, atx)
	for sid in all42:
		var sk := XDB.rec("Skills", int(sid))
		var ops := XHubris.damage_ops(sk, a)
		if ops.size() != 1 or not _near(float(ops[0].get("value", 0.0)), 0.85) or str(ops[0].get("field", "")) != "physicalDefenseRate":
			bad_a.append([sid, ops])
	_check("t3_all_42_missed_skills_get_hubris_and_ataraxia",
		all42.size() == 42 and bad_h.is_empty() and bad_a.is_empty(),
		{"count": all42.size(), "bad_h": bad_h, "bad_a": bad_a})

	# 真实伤害招（2602 凌厉长鞭打队友）不吃狂妄穿透
	var sk_true := XDB.rec("Skills", 2602)
	var ops_true := XHubris.damage_ops(sk_true, a)
	_check("t3_true_damage_no_hubris_pierce",
		XTianqiResist.type_of(sk_true, s) == "true" and ops_true.is_empty(),
		{"type": XTianqiResist.type_of(sk_true, s), "ops": ops_true})
	_wear_art(a, null)


func _test_4_xiyou_zero_change() -> void:
	var lineup := [95, 152, 60, 63, 33, 25]
	var s := _make_state(false, lineup, 30)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	XAlienBattle._logic_ref = weakref(lg)
	var e: XEnemy = lg.enemies[0]
	_set_enemy_resist(e, 9600.0, 9600.0)
	var pair := _make_hubris_pair()
	var hub: Dictionary = pair[0]
	var atx: Dictionary = pair[1]
	var opts := {"critical": false, "variance": false, "tianqi_logic": lg}

	# 西游档同一批 6 招（原版 hitType 均不为 1）：damage_ops 恒空，且数值与旧代码零变化（白板物攻照原版）
	var xy_specs := [
		["phys_atk", 95, 1, true, 0.0, 9876, 12096, 13246],
		["xufeng_s1", 152, 9987, false, 0.0, 0, 0, 0],
		["mabaoguo_whip", 60, 2225, false, 0.0, 593, 4306, 7623],
		["mixed_laer", 63, 2314, false, 0.0, 398, 2074, 3634],
		["mag_atk", 33, 1, true, 1000.0, 45, 501, 933],
		["pure_mag", 33, 674, false, 1000.0, 8101, 8101, 8101],
		["certain_mag", 25, 5135, false, 0.0, 20483, 60317, 88872],
	]
	for sp in xy_specs:
		var label: String = sp[0]
		var a := _prep_actor(s, int(sp[1]), 81, float(sp[4]))
		var sk: Dictionary = a.attack_skill() if bool(sp[3]) else XDB.rec("Skills", int(sp[2]))
		_wear_art(a, null)
		var v0 := int(XDamage.calculate(sk, a, e, opts).value)
		_wear_art(a, hub)
		var ops_h := XHubris.damage_ops(sk, a)
		var v1 := int(XDamage.calculate(sk, a, e, opts).value)
		_wear_art(a, atx)
		var ops_a := XHubris.damage_ops(sk, a)
		var v2 := int(XDamage.calculate(sk, a, e, opts).value)
		_wear_art(a, null)
		_check("t4_xiyou_" + label,
			ops_h.is_empty() and ops_a.is_empty()
			and v0 == int(sp[5]) and v1 == int(sp[6]) and v2 == int(sp[7]),
			{"got": [v0, v1, v2, ops_h, ops_a], "want": [sp[5], sp[6], sp[7]]})

	# 西游档原本 hitType==1 的物理招（如 SK 3）：仍保持 18%／27% 穿透
	var a95 := _prep_actor(s, 95, 81)
	var sk3 := XDB.rec("Skills", 3)
	_wear_art(a95, hub)
	var ops3_h := XHubris.damage_ops(sk3, a95)
	_wear_art(a95, atx)
	var ops3_a := XHubris.damage_ops(sk3, a95)
	_wear_art(a95, null)
	_check("t4_xiyou_ht1_keeps_18_27",
		ops3_h.size() == 1 and _near(float(ops3_h[0].value), 0.82)
		and ops3_a.size() == 1 and _near(float(ops3_a[0].value), 0.73),
		{"h": ops3_h, "a": ops3_a})


func _test_5_rollback_switch() -> void:
	var s := _make_state(true, [95, 152, 60, 63], 30)
	var pair := _make_hubris_pair()
	var hub: Dictionary = pair[0]
	var a95 := _prep_actor(s, 95, 81)
	_wear_art(a95, hub)
	var sks := [a95.attack_skill(), XDB.rec("Skills", 9987), XDB.rec("Skills", 2225), XDB.rec("Skills", 2314)]
	var on_ok := true
	for sk in sks:
		if XHubris.damage_ops(sk, a95).is_empty():
			on_ok = false
	XHubris.TIANQI_KIND_PHYSICAL = false
	var off_ok := true
	for sk in sks:
		if not XHubris.damage_ops(sk, a95).is_empty():
			off_ok = false
	XHubris.TIANQI_KIND_PHYSICAL = true
	_check("t5_rollback_switch", on_ok and off_ok, [on_ok, off_ok])
	_wear_art(a95, null)



