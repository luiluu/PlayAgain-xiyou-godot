extends Node
## 【小A·T986】启封剩余「是不是物理／魔法」判定统一对齐 XTianqiResist.type_of（单一开关 KIND_MATCH）专项
## 1. 宝珠套装（tianqi_orb_sets.gd）：剑魄、曜岳、秘锋三处无属性兜底（剑一触发，法系普攻／无属性混合招不触发）；
## 2. 流萤赤染之茧（liuying.gd:178）：敌人 SK 1 物理普攻触发 20% 减伤，非火魔法招不触发，西游档零变化；
## 3. 种族（race_battle.gd 5 处）：魔族血契（物理普攻／闪电鞭／混合触发，法系普攻／纯魔法不触发）、
##    神族 godTurn（纯魔法／必中魔法／法系普攻／混合触发，物理普攻／闪电鞭不误触发）、_immune（物免／双免）、西游档零变化；
## 4. 屠苏（tusu.gd 371 剑气、1159 书相减蓝、903 书相护持不变）：剑相物理普攻／闪电鞭／混合触发剑气，纯魔法／法系普攻不触发；
##    书相纯魔法／必中魔法／混合／魔法治疗减蓝 30%，hitType=2 物理招（冰锥雨）与物理普攻不减蓝；西游档零变化；
## 5. 秘术绸缎（tianqi_suits.gd:736）：纯魔法／必中非 stype2 魔法／混合元素招减蓝 15% 并回魔，hitType=2 stype2 物理元素招（冰锥雨）不触发；
## 6. 狂妄／杰作无我文案（growth_forge.gd:240、growth_help.gd:81,22）：启封新句＋幂等，西游档原文不动。

var results := []


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _near(a: float, b: float, eps := 1e-5) -> bool:
	return absf(a - b) <= eps


func _ready() -> void:
	_run.call_deferred()


func _make_state(tianqi: bool, lineup: Array, top_floor := 30, tq_diff := 3) -> XState:
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(tq_diff, "zhengdao" if tq_diff >= 5 else "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new_game_blank()
		s.actor_max_level = 99
		s.switches[2494] = true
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
	var cur_mat := a.param_plus(4)
	if extra_mat != cur_mat:
		a.add_param(4, extra_mat - cur_mat)
	a.refresh_passive()
	a.param_mark_dirty()
	a.param_refresh()
	a.recover_all()
	return a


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


func _run() -> void:
	XMessageBox.auto = true
	XTianqiGear.reload_table()
	_test_1_orb_sets()
	_test_2_liuying()
	_test_3_race_battle()
	_test_4_tusu()
	_test_5_mishu_suit()
	_test_6_hubris_texts()
	_test_7_single_rollback_switch()
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t986_kind_match", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _test_1_orb_sets() -> void:
	var s := _make_state(true, [152, 33, 63, 95], 30)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	lg.set_meta(XTianqiResist.META_FLOOR, 30)
	XAlienBattle._logic_ref = weakref(lg)
	XTianqiOrbSets.start(lg)
	var e: XEnemy = lg.enemies[0]
	_set_enemy_resist(e, 9600.0, 9600.0)
	var st: Dictionary = XTianqiOrbSets._store(lg)

	var a152 := _prep_actor(s, 152, 81)
	var a33 := _prep_actor(s, 33, 81, 1000.0)
	var sk_s1 := XDB.rec("Skills", 9987)       # 剑一：elem=0, ht=0, type_of=physical
	var sk_mix0 := XDB.rec("Skills", 2790)     # 菜鸟的呐喊：elem=0, ht=2, type_of=mixed
	var sk_mag_atk := a33.attack_skill()       # 法系普攻：_t881_mag=true, type_of=magical
	var sk_mag0 := {"id": 99986, "name": "无属性魔法试招", "scope": 1, "hitType": 2, "stypeId": 2,
		"damage": {"type": 1, "elementId": 0, "critical": false, "variance": 0, "formula": "10000"}, "effects": [], "note": ""}

	# 1a) 剑魄：剑一该触发，法系普攻／无属性魔法／无属性混合不触发
	st.actor_set[a152] = {"key": "jianpo", "pct": 15, "pieces": 3}
	st.actor_set[a33] = {"key": "jianpo", "pct": 15, "pieces": 3}
	st.jianpo_ready[a152] = true
	st.jianpo_ready[a33] = true
	var jp_s1_phys := XTianqiOrbSets._is_phys_attack(a152, sk_s1)
	var jp_s1_cri := XTianqiOrbSets.cri_bonus(lg, a152, sk_s1)
	var jp_s1_cdmg := XTianqiOrbSets.crit_dmg_add(a152, sk_s1, {"tianqi_logic": lg})
	var jp_mix_phys := XTianqiOrbSets._is_phys_attack(a152, sk_mix0)
	var jp_mag_atk_phys := XTianqiOrbSets._is_phys_attack(a33, sk_mag_atk)
	var jp_mag0_phys := XTianqiOrbSets._is_phys_attack(a33, sk_mag0)
	_check("t1_orb_jianpo_phys_yes_mag_mix_no",
		jp_s1_phys and _near(jp_s1_cri, 0.15) and _near(jp_s1_cdmg, 0.15)
		and not jp_mix_phys and not jp_mag_atk_phys and not jp_mag0_phys,
		[jp_s1_phys, jp_s1_cri, jp_s1_cdmg, jp_mix_phys, jp_mag_atk_phys, jp_mag0_phys])

	# 1b) 秘锋：剑一拿到 15% 无视防御（伤害从 7618750 → 8236486；T996 起 K 0.5→1.0，这份夹具没有「怪承伤减半」，是原来的 2 倍），无属性魔法／混合拿不到
	st.actor_set[a152] = {"key": "mifeng", "pct": 15, "pieces": 3}
	st.actor_set[a33] = {"key": "mifeng", "pct": 15, "pieces": 3}
	var mf_s1_rate := XTianqiOrbSets.def_ignore_rate(a152, 0, sk_s1, {"tianqi_logic": lg})
	var mf_s1_dmg := int(XDamage.calculate(sk_s1, a152, e, {"critical": false, "variance": false, "tianqi_logic": lg}).value)
	var mf_mix_rate := XTianqiOrbSets.def_ignore_rate(a152, 0, sk_mix0, {"tianqi_logic": lg})
	var mf_mag0_rate := XTianqiOrbSets.def_ignore_rate(a33, 0, sk_mag0, {"tianqi_logic": lg})
	_check("t1_orb_mifeng_s1_yes_mix_mag_no",
		_near(mf_s1_rate, 0.15) and mf_s1_dmg == 8236486
		and _near(mf_mix_rate, 0.0) and _near(mf_mag0_rate, 0.0),
		[mf_s1_rate, mf_s1_dmg, mf_mix_rate, mf_mag0_rate])

	# 1c) 曜岳：剑一命中触发双防 +15%（2 回合），无属性魔法不触发
	st.actor_set[a152] = {"key": "yaoyue", "pct": 15, "pieces": 3}
	st.actor_set[a33] = {"key": "yaoyue", "pct": 15, "pieces": 3}
	st.yaoyue.erase(a152)
	st.yaoyue.erase(a33)
	var def0 := a152.def
	XTianqiOrbSets.after_apply(lg, a152, sk_s1, e, {"hp": 100.0, "missed": false, "evaded": false, "best_row": {"element": 0, "origElement": 0}})
	var yy_s1: bool = st.yaoyue.has(a152)
	var def1 := a152.def
	XTianqiOrbSets.after_apply(lg, a33, sk_mag0, e, {"hp": 100.0, "missed": false, "evaded": false, "best_row": {"element": 0, "origElement": 0}})
	var yy_mag0: bool = st.yaoyue.has(a33)
	_check("t1_orb_yaoyue_s1_yes_mag0_no",
		yy_s1 and int(def0) == 1476 and int(def1) == 1697 and not yy_mag0,
		[yy_s1, def0, def1, yy_mag0])


func _test_2_liuying() -> void:
	# 启封：敌人 SK 1（hitType=2, elem=-1 含物理 1, type_of=physical）打流萤触发赤染之茧 20% 减伤；非火魔法招不触发
	var s := _make_state(true, [179, 95, 33, 60], 30)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	lg.set_meta(XTianqiResist.META_FLOOR, 30)
	XAlienBattle._logic_ref = weakref(lg)
	var ly := _prep_actor(s, 179, 81)
	if not ly.skill_ids.has(XLiuying.CHI_RAN):
		ly.skill_ids.append(XLiuying.CHI_RAN)
	ly.refresh_passive()
	var e: XEnemy = lg.enemies[0]
	var sk1 := XDB.rec("Skills", 1)      # ht=2, elem=-1 (enemy attack_elements 含 1), type_of=physical
	var sk_mag := XDB.rec("Skills", 674) # ht=2, elem=8 神圣, type_of=magical
	var sk_fire := XDB.rec("Skills", 4504) # 火球术 elem=2
	var tq_sk1_hit := XLiuying._fire_or_physical(e, sk1)
	var tq_mag_hit := XLiuying._fire_or_physical(e, sk_mag)
	var tq_fire_hit := XLiuying._fire_or_physical(e, sk_fire)
	var ops_sk1 := XLiuying.damage_ops(sk1, e, ly)
	var ops_mag := XLiuying.damage_ops(sk_mag, e, ly)
	var has_08 := ops_sk1.any(func(o): return str(o.get("field", "")) == "incomingMultiplier" and _near(float(o.get("value", 0.0)), 0.80))
	var mag_has_inc := ops_mag.any(func(o): return str(o.get("field", "")) == "incomingMultiplier")
	_check("t2_liuying_tq_sk1_yes_mag_no",
		tq_sk1_hit and has_08 and not tq_mag_hit and not mag_has_inc and tq_fire_hit,
		{"sk1": tq_sk1_hit, "ops_sk1": ops_sk1, "mag": tq_mag_hit, "ops_mag": ops_mag, "fire": tq_fire_hit})

	# 西游档零变化：SK 1（ht=2）在西游档不触发 _fire_or_physical，ht=1 带物理元素的招照常触发
	var sx := _make_state(false, [179, 95], 30)
	var lgx := XBattleLogic.new()
	lgx.setup(2, sx)
	var ex: XEnemy = lgx.enemies[0]
	var sk_ht1_phys := {"id": 99987, "hitType": 1, "damage": {"type": 1, "elementId": 1}}
	var xy_sk1 := XLiuying._fire_or_physical(ex, sk1)
	var xy_ht1 := XLiuying._fire_or_physical(ex, sk_ht1_phys)
	_check("t2_liuying_xiyou_zero_change", not xy_sk1 and xy_ht1, [xy_sk1, xy_ht1])


func _test_3_race_battle() -> void:
	# 启封种族：魔族血契、神族 godTurn、power_blood/power_commit、_immune
	var s := _make_state(true, [95, 60, 63, 33], 30)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	lg.set_meta(XTianqiResist.META_FLOOR, 30)
	XAlienBattle._logic_ref = weakref(lg)
	var e: XEnemy = lg.enemies[0]
	_set_enemy_resist(e, 9600.0, 9600.0)
	var a95 := _prep_actor(s, 95, 81)
	var a60 := _prep_actor(s, 60, 81)
	var a63 := _prep_actor(s, 63, 81)
	var a33 := _prep_actor(s, 33, 81, 1000.0)

	# 3a) 魔族（race=3）开血契：物理普攻、马宝国闪电鞭、拉尔混合招触发；法系普攻、纯魔法招不触发
	for ax in [a95, a60, a63, a33]:
		XRace.on_actor_created(s, ax)
		s.race.actors[str(ax.actor_id)]["race"] = 3
		s.race.actors[str(ax.actor_id)]["rank"] = XRace.config().rates.size()
		s.race.actors[str(ax.actor_id)]["blood"] = true
	XRaceBattle.start(lg)
	var pb := {"bloodUsed": false, "godUsed": false, "echoUsed": false, "turn": 1, "previous": null}
	var b_phys_atk := XRaceBattle.power_blood(a95, a95.attack_skill(), pb)
	var b_whip := XRaceBattle.power_blood(a60, XDB.rec("Skills", 2225), pb)
	var b_mix := XRaceBattle.power_blood(a63, XDB.rec("Skills", 2314), pb)
	var b_mag_atk := XRaceBattle.power_blood(a33, a33.attack_skill(), pb)
	var b_pure_mag := XRaceBattle.power_blood(a33, XDB.rec("Skills", 674), pb)
	# 实战 begin（内部调 _activate）：物理普攻扣 3% 血并设 bloodTurn
	var hp_before := a95.hp
	var logs := []
	XRaceBattle.begin(lg, a95, a95.attack_skill(), [e], logs)
	var blood_triggered := a95.hp < hp_before and int(XRaceBattle.state(lg, a95).bloodTurn) == XRaceBattle.turn(lg)
	_check("t3_race_demon_blood_tq",
		b_phys_atk and b_whip and b_mix and not b_mag_atk and not b_pure_mag and blood_triggered,
		[b_phys_atk, b_whip, b_mix, b_mag_atk, b_pure_mag, blood_triggered, hp_before, a95.hp])

	# 3b) 神族（race=0）：物理普攻／闪电鞭不误触发 godTurn 与 godUsed；纯魔法／法系普攻／混合触发
	for ax in [a95, a60, a63, a33]:
		s.race.actors[str(ax.actor_id)]["race"] = 0
		s.race.actors[str(ax.actor_id)]["blood"] = false
	XRaceBattle.start(lg)
	var pg1 := {"bloodUsed": false, "godUsed": false, "echoUsed": false, "turn": 1, "previous": null}
	XRaceBattle.power_commit(a95, a95.attack_skill(), 100.0, pg1)
	var god_phys_atk := bool(pg1.godUsed)
	var pg2 := {"bloodUsed": false, "godUsed": false, "echoUsed": false, "turn": 1, "previous": null}
	XRaceBattle.power_commit(a60, XDB.rec("Skills", 2225), 100.0, pg2)
	var god_whip := bool(pg2.godUsed)
	var pg3 := {"bloodUsed": false, "godUsed": false, "echoUsed": false, "turn": 1, "previous": null}
	XRaceBattle.power_commit(a33, a33.attack_skill(), 100.0, pg3)
	var god_mag_atk := bool(pg3.godUsed)
	var pg4 := {"bloodUsed": false, "godUsed": false, "echoUsed": false, "turn": 1, "previous": null}
	XRaceBattle.power_commit(a33, XDB.rec("Skills", 674), 100.0, pg4)
	var god_pure_mag := bool(pg4.godUsed)
	var pg5 := {"bloodUsed": false, "godUsed": false, "echoUsed": false, "turn": 1, "previous": null}
	XRaceBattle.power_commit(a63, XDB.rec("Skills", 2314), 100.0, pg5)
	var god_mix := bool(pg5.godUsed)
	# 实战 after_hp：神族打 1 号物理普攻后 godTurn 仍不该被置为本回合
	var logs2 := []
	XRaceBattle.begin(lg, a95, a95.attack_skill(), [e], logs2)
	var mk := XRaceBattle.before_hp(lg, a95, a95.attack_skill(), e)
	e.hp = maxf(1.0, e.hp - 50.0)
	XRaceBattle.after_hp(lg, a95, a95.attack_skill(), e, mk)
	var god_turn_after_phys := int(XRaceBattle.state(lg, a95).godTurn)
	_check("t3_race_god_turn_tq",
		not god_phys_atk and not god_whip and god_mag_atk and god_pure_mag and god_mix
		and god_turn_after_phys != XRaceBattle.turn(lg),
		[god_phys_atk, god_whip, god_mag_atk, god_pure_mag, god_mix, god_turn_after_phys, XRaceBattle.turn(lg)])

	# 3c) _immune：物免(pdr=0, mdr=1) 时物理普攻判免疫、法系普攻与混合招不判免疫；双免(pdr=0, mdr=0) 混合招判免疫
	var st_pimm := XDB.rec("States", 1) # 只借敌人 trait 设 pdr=0 / mdr=0
	var e_pimm := XEnemy.new().setup(1, 3, 100.0)
	e_pimm.spar_traits = [{"code": 23, "dataId": 6, "value": 0.0}] # pdr = 0, mdr = 1
	var imm_phys := XRaceBattle._immune(e_pimm, a95.attack_skill(), 0, a95)
	var imm_mag := XRaceBattle._immune(e_pimm, a33.attack_skill(), 0, a33)
	var imm_mix_one := XRaceBattle._immune(e_pimm, XDB.rec("Skills", 2314), 0, a63)
	e_pimm.spar_traits = [{"code": 23, "dataId": 6, "value": 0.0}, {"code": 23, "dataId": 7, "value": 0.0}] # 双免
	var imm_mix_both := XRaceBattle._immune(e_pimm, XDB.rec("Skills", 2314), 0, a63)
	_check("t3_race_immune_tq",
		imm_phys and not imm_mag and not imm_mix_one and imm_mix_both,
		[imm_phys, imm_mag, imm_mix_one, imm_mix_both])

	# 3d) 西游档零变化：SK 1（ht=2）魔族不触 blood、神族照原版触 godUsed
	var sx := _make_state(false, [95, 33], 30)
	var ax95 := _prep_actor(sx, 95, 81)
	XRace.on_actor_created(sx, ax95)
	sx.race.actors["95"]["race"] = 3
	sx.race.actors["95"]["rank"] = 1
	sx.race.actors["95"]["blood"] = true
	var xy_blood_sk1 := XRaceBattle.power_blood(ax95, ax95.attack_skill(), {"bloodUsed": false})
	sx.race.actors["95"]["race"] = 0
	var xy_pg := {"bloodUsed": false, "godUsed": false, "echoUsed": false, "turn": 1, "previous": null}
	XRaceBattle.power_commit(ax95, ax95.attack_skill(), 100.0, xy_pg)
	_check("t3_race_xiyou_zero_change", not xy_blood_sk1 and bool(xy_pg.godUsed), [xy_blood_sk1, xy_pg.godUsed])


func _test_4_tusu() -> void:
	# 启封屠苏：剑相（物理普攻／闪电鞭／混合触剑气，法系普攻／纯魔法不触）；书相减蓝（纯魔法／必中魔法／混合／治疗减蓝，物理冰锥雨不减蓝）
	XTusu.register_kind()
	var s := _make_state(true, [176, 60, 63, 33], 30, 5)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	lg.set_meta(XTianqiResist.META_FLOOR, 30)
	XAlienBattle._logic_ref = weakref(lg)
	var tusu := _prep_actor(s, 176, 81)
	var a60 := _prep_actor(s, 60, 81)
	var a63 := _prep_actor(s, 63, 81)
	var a33 := _prep_actor(s, 33, 81, 1000.0)
	var e: XEnemy = lg.enemies[0]
	_set_enemy_resist(e, 9600.0, 9600.0)
	e.add_param(0, 1000000.0)
	e.recover_all()
	lg.start_turn()
	var bound_ok := XBinding.bind(tusu, a63)
	XBinding.data(tusu)["charges"] = 10
	XTusu.data(tusu)["weapon"] = "sword"
	XTusu.data(tusu)["supported"] = {}
	var sk_phys_atk := a63.attack_skill()
	var sk_whip := XDB.rec("Skills", 2225)
	var sk_mix := XDB.rec("Skills", 2314)
	var sk_mag_atk := a33.attack_skill()
	var sk_mag := XDB.rec("Skills", 674)

	# 模拟宿主主动攻击后 XTusu.end_action 看是否产出剑气日志（每次清剑气冷却与敌人满血确保独立测）
	var trigger_count := func(u: XActor, sk: Dictionary) -> int:
		tusu.cooldowns.clear()
		for en in lg.enemies:
			en.recover_all()
		XTusu.data(tusu)["supported"] = {}
		XBinding.data(tusu)["charges"] = 10
		XTusu._act = {"dealt": 1000.0}
		XBinding.bind(tusu, u)
		var out := XTusu.end_action(lg, u, sk)
		return out.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit").size()

	var sw_atk: int = trigger_count.call(a63, sk_phys_atk)
	var sw_whip: int = trigger_count.call(a60, sk_whip)
	var sw_mix: int = trigger_count.call(a63, sk_mix)
	var sw_mag_atk: int = trigger_count.call(a33, sk_mag_atk)
	var sw_mag: int = trigger_count.call(a33, sk_mag)
	XTianqiResist.KIND_MATCH = false
	var sw_atk_old: int = trigger_count.call(a63, sk_phys_atk)
	var sw_whip_old: int = trigger_count.call(a60, sk_whip)
	XTianqiResist.KIND_MATCH = true
	_check("t4_tusu_sword_tq",
		bound_ok and sw_atk == 3 and sw_whip == 3 and sw_mix == 3 and sw_mag_atk == 0 and sw_mag == 0
		and sw_atk_old == 0 and sw_whip_old == 0,
		[bound_ok, sw_atk, sw_whip, sw_mix, sw_mag_atk, sw_mag, sw_atk_old, sw_whip_old])

	# 书相减蓝：1159 行（用原版与启封均为 ht=0、启封 damage_kinds 归 magical 的 961「地爆天星」对照）
	XTusu.data(tusu)["weapon"] = "book"
	XBinding.bind(tusu, a33)
	var sk_ice_phys := XDB.rec("Skills", 689)   # 冰锥雨 ht=2, type_of=physical, mpCost=355
	var sk_certain_mag := XDB.rec("Skills", 961) # 地爆天星 原版与启封均 ht=0, 启封 type_of=magical
	var sk_heal_mag := {"id": 99988, "hitType": 2, "damage": {"type": 3, "elementId": 0}, "mpCost": 100}
	var mp_mag := XTusu.mp_cost(a33, sk_mag, 100)
	var mp_cmag := XTusu.mp_cost(a33, sk_certain_mag, 100)
	var mp_mix := XTusu.mp_cost(a33, sk_mix, 100)
	var mp_heal := XTusu.mp_cost(a33, sk_heal_mag, 100)
	var mp_ice := XTusu.mp_cost(a33, sk_ice_phys, 100)
	var mp_patk := XTusu.mp_cost(a33, sk_phys_atk, 100)
	_check("t4_tusu_book_mp_tq",
		mp_mag == 70 and mp_cmag == 70 and mp_mix == 70 and mp_heal == 70
		and mp_ice == 100 and mp_patk == 100,
		[mp_mag, mp_cmag, mp_mix, mp_heal, mp_ice, mp_patk])

	# 西游档零变化：剑相打 SK 1 不触剑气，书相打冰锥雨(ht=2)仍 70、打地爆天星(ht=0)仍 100
	var sx := _make_state(false, [176, 63, 33], 30)
	var lgx := XBattleLogic.new()
	lgx.setup(2, sx)
	XAlienBattle._logic_ref = weakref(lgx)
	var tx := _prep_actor(sx, 176, 81)
	var ax63 := _prep_actor(sx, 63, 81)
	var ax33 := _prep_actor(sx, 33, 81)
	lgx.start_turn()
	XBinding.bind(tx, ax63)
	XBinding.data(tx)["charges"] = 10
	XTusu.data(tx)["weapon"] = "sword"
	XTusu.data(tx)["supported"] = {}
	XTusu._act = {"dealt": 1000.0}
	var xy_sw_atk := XTusu.end_action(lgx, ax63, ax63.attack_skill()).filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit").size()
	XTusu.data(tx)["weapon"] = "book"
	XBinding.bind(tx, ax33)
	var xy_mp_ice := XTusu.mp_cost(ax33, XDB.rec("Skills", 689), 100)
	var xy_mp_cmag := XTusu.mp_cost(ax33, XDB.rec("Skills", 961), 100)
	_check("t4_tusu_xiyou_zero_change", xy_sw_atk == 0 and xy_mp_ice == 70 and xy_mp_cmag == 100, [xy_sw_atk, xy_mp_ice, xy_mp_cmag])


func _test_5_mishu_suit() -> void:
	# 秘术绸缎 #6：纯魔法元素招(674)、必中非 stype2 魔法元素招(7090 螺旋丸)、混合元素招(2314 双生圣光) 触发减蓝 15%；
	# hitType=2 stype2 物理元素招(689 冰锥雨、1055 神圣新星) 不触发！
	var s := _make_state(true, [33, 18, 63, 103], 30)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	lg.set_meta(XTianqiResist.META_FLOOR, 30)
	XAlienBattle._logic_ref = weakref(lg)
	var a33 := _prep_actor(s, 33, 81, 1000.0)
	a33.keep_unequippable = true
	for i in range(4):
		a33.equips[3 + i] = {"kind": "armor", "name": "秘术%d" % i, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3 + i,
			"meta": {"req_level": "70"}, "equipment": {"suits": [6]}}
	a33.refresh_passive()
	a33.param_mark_dirty()
	a33.param_refresh()

	var sk_mag := XDB.rec("Skills", 674)       # 封禁术:破 elem=8, type_of=magical
	var sk_cmag := XDB.rec("Skills", 961).duplicate(true)  # 地爆天星 ht=0, stype=1, elem=4, type_of=magical
	sk_cmag["mpCost"] = 100
	var sk_mix := XDB.rec("Skills", 2314)      # 双生圣光 elem=8, type_of=mixed
	var sk_ice := XDB.rec("Skills", 689)       # 冰锥雨 ht=2, stype=2, elem=3, type_of=physical
	var sk_nova := XDB.rec("Skills", 1055)     # 神圣新星 ht=2, stype=2, elem=8, type_of=physical

	var c_mag := int(XTianqiAffixBattle._cost(a33, sk_mag, {"mp": 100, "tp": 0}).mp)
	var c_cmag := int(XTianqiAffixBattle._cost(a33, sk_cmag, {"mp": 100, "tp": 0}).mp)
	var c_mix := int(XTianqiAffixBattle._cost(a33, sk_mix, {"mp": 100, "tp": 0}).mp)
	var c_ice := int(XTianqiAffixBattle._cost(a33, sk_ice, {"mp": 100, "tp": 0}).mp)
	var c_nova := int(XTianqiAffixBattle._cost(a33, sk_nova, {"mp": 100, "tp": 0}).mp)
	# 回退开关对照：KIND_MATCH=false 时 961(ht=0,st=1) 不减蓝、689/1055(ht=2,st=2) 仍减蓝
	XTianqiResist.KIND_MATCH = false
	var c_cmag_old := int(XTianqiAffixBattle._cost(a33, sk_cmag, {"mp": 100, "tp": 0}).mp)
	var c_ice_old := int(XTianqiAffixBattle._cost(a33, sk_ice, {"mp": 100, "tp": 0}).mp)
	XTianqiResist.KIND_MATCH = true
	_check("t5_mishu_suit_tq",
		c_mag == 85 and c_cmag == 85 and c_mix == 85 and c_ice == 100 and c_nova == 100
		and c_cmag_old == 100 and c_ice_old == 85,
		[c_mag, c_cmag, c_mix, c_ice, c_nova, c_cmag_old, c_ice_old])


func _test_6_hubris_texts() -> void:
	# 启封新文案＋重复 describe 幂等；西游档原文不动
	var s := _make_state(true, [95], 30)
	var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	var atx := XGear.template("armor", XHubris.ATARAXIA).duplicate(true)
	hub[XHubris.FAME] = 0
	atx[XHubris.FAME] = 0
	var want_h := "效果：物理伤害无视目标10%物抗（混合招只算物理部分）"
	var want_a := "效果：物理伤害无视目标15%物抗（混合招只算物理部分）"
	var want_f := "物理伤害无视目标15%物抗（混合招只算物理部分）"
	var h_rows := XGrowthHelp.hubris_rows(hub)
	var a_rows := XGrowthHelp.hubris_rows(atx)
	var f_lines := XGrowthForge.detail_lines(XGrowthForge.ATARAXIA_RECIPE, hub)
	XGrowthHelp.describe(hub)
	XGrowthHelp.describe(hub)
	var note_cnt := str(hub.get("note", "")).count("物理伤害无视目标")
	_check("t6_hubris_texts_tq_and_idempotent",
		h_rows.has(want_h) and a_rows.has(want_a) and f_lines.has(want_f) and note_cnt == 1,
		{"h": h_rows, "a": a_rows, "f": f_lines, "cnt": note_cnt})

	var sx := _make_state(false, [95], 30)
	var xy_h_rows := XGrowthHelp.hubris_rows(hub)
	var xy_f_lines := XGrowthForge.detail_lines(XGrowthForge.ATARAXIA_RECIPE, hub)
	_check("t6_hubris_texts_xiyou_untouched",
		xy_h_rows.has("效果：物防穿透18%") and xy_f_lines.has("物理防御穿透由18%提高至27%"),
		{"xy_h": xy_h_rows, "xy_f": xy_f_lines})


func _test_7_single_rollback_switch() -> void:
	# 唯一回退开关 XTianqiResist.KIND_MATCH=false：5 处全部同步回到旧逻辑（hitType==1/2）
	XTusu.register_kind()
	var s := _make_state(true, [176, 63, 152, 33], 30, 5)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	lg.set_meta(XTianqiResist.META_FLOOR, 30)
	XAlienBattle._logic_ref = weakref(lg)
	var e: XEnemy = lg.enemies[0]
	var a63 := _prep_actor(s, 63, 81)
	var a152 := _prep_actor(s, 152, 81)
	var a33 := _prep_actor(s, 33, 81, 1000.0)
	var tusu := _prep_actor(s, 176, 81)
	XBinding.bind(tusu, a33)
	XTusu.data(tusu)["weapon"] = "book"
	XRace.on_actor_created(s, a63)
	s.race.actors["63"]["race"] = 3
	s.race.actors["63"]["rank"] = 1
	s.race.actors["63"]["blood"] = true

	var sk_s1 := XDB.rec("Skills", 9987)
	var sk1 := a63.attack_skill()
	var sk_ice := XDB.rec("Skills", 689)

	XTianqiResist.KIND_MATCH = false
	var off_orb := not XTianqiOrbSets._is_phys_attack(a152, sk_s1)
	var off_ly := not XLiuying._fire_or_physical(e, XDB.rec("Skills", 1))
	var off_race := not XRaceBattle.power_blood(a63, sk1, {"bloodUsed": false})
	var off_tusu := XTusu.mp_cost(a33, sk_ice, 100) == 70
	var off_suit := XTianqiSuits._is_element_spell(a33, sk_ice)
	XTianqiResist.KIND_MATCH = true

	var on_orb := XTianqiOrbSets._is_phys_attack(a152, sk_s1)
	var on_ly := XLiuying._fire_or_physical(e, XDB.rec("Skills", 1))
	var on_race := XRaceBattle.power_blood(a63, sk1, {"bloodUsed": false})
	var on_tusu := XTusu.mp_cost(a33, sk_ice, 100) == 100
	var on_suit := not XTianqiSuits._is_element_spell(a33, sk_ice)
	_check("t7_single_rollback_switch_all_5_sites",
		off_orb and off_ly and off_race and off_tusu and off_suit
		and on_orb and on_ly and on_race and on_tusu and on_suit,
		{"off": [off_orb, off_ly, off_race, off_tusu, off_suit], "on": [on_orb, on_ly, on_race, on_tusu, on_suit]})
