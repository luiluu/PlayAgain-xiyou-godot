extends Node
## 【小A·T778】天启篇 2D 十二套招牌套（13 个 ID）正式玩法全量单测与 XHelpCard 详情文案探针（D340）：
## 覆盖全部 12 套（#187 不死蚩尤、#164 奥数璀璨、#201 红魔、#196 冰冷、#210 云压、#220 龙人传说、
## #6 秘术绸缎、#12/#217 幸运女神赐福、#200 蓝染、#181 九天玄女、#182 古代遗迹、#160 剑来）的：
##   - 每套独立机制、触发上限、首领减半、战后清零、脱装收回、不与不死队无限免死；
##   - 公共红线（两套上限含七印竞争、3B 金骨 +1 不作用于招牌套、攻类独立乘区同区相加、守套封 -19%、回复套封 5%、掉率 ≤10%）；
##   - 玩家实际详情入口 XHelpCard.detail_rows 12 套逐套展示核查（零残留旧版夸张描述）；
##   - 总开关 SIGNATURES 独立回退与西游档零改动。

var results: Array = []

const SIG_IDS := [6, 12, 160, 164, 181, 182, 187, 196, 200, 201, 210, 217, 220]


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _near(x: float, want: float, eps := 0.002) -> bool:
	return absf(x - want) <= eps


func _ids() -> Array:
	return XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


func _logic(tianqi := true) -> XBattleLogic:
	var w := _ids()
	var lineup := [w[0], w[1], w[2], w[3], w[4]]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	for id in lineup:
		var act: XActor = s.actor(id)
		act.level = 70
		act.recover_all()
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	return lg


func _piece(sid: int, lv := 70, et := 3) -> Dictionary:
	return {"kind": "armor", "name": "测试2D件%d" % sid, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": et,
		"meta": {"req_level": str(lv)}, "equipment": {"suits": [sid]}}


func _wear(a: XActor, list: Array) -> void:
	a.keep_unequippable = true
	var items := []
	for row in list:
		for i in int(row[1]):
			items.append(_piece(int(row[0]), int(row[2]) if row.size() > 2 else 70, 3 + (i % 6)))
	for i in range(a.equips.size()):
		a.equips[i] = {}
	for i in range(items.size()):
		if i + 1 < a.equips.size():
			a.equips[i + 1] = items[i]
		else:
			a.equips.append(items[i])
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _wear_raw(a: XActor, items: Array) -> void:
	a.keep_unequippable = true
	for i in range(a.equips.size()):
		a.equips[i] = {}
	for i in range(items.size()):
		if i < a.equips.size():
			a.equips[i] = items[i]
		else:
			a.equips.append(items[i])
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _skill(element := 0, id := 99981, extra := {}) -> Dictionary:
	var sk := {"id": id, "name": "测试招%d" % id, "scope": 1, "hitType": 2,
		"damage": {"type": 1, "elementId": element, "critical": false, "variance": 0, "formula": "10000"},
		"effects": [], "stypeId": 2, "mpCost": 0, "tpCost": 0, "note": "", "successRate": 100}
	for k in extra:
		sk[k] = extra[k]
	return sk


func _calc(a: XBattler, target: XBattler, skill: Dictionary, logic: XBattleLogic = null) -> Dictionary:
	var opt := {"critical": false, "variance": false, "rawValue": 10000.0}
	if logic != null:
		opt["tianqi_logic"] = logic
	return XDamage.calculate(skill, a, target, opt)


func _drop_total(a: XActor) -> float:
	var sum := 0.0
	for src in XTianqiDrop.sources_of(a):
		sum += float(src.value)
	return sum


func _run() -> void:
	XMessageBox.auto = true
	seed(20261214)
	XTianqiSuits.ENABLED = true
	XTianqiSuits.TEMPLATE = true
	XTianqiSuits.ATTACK_STANDALONE = true
	XTianqiSuits.PER_TIER = true
	XTianqiSuits.SIGNATURES = true
	XTianqiAffixBattle.ENABLED = true
	XTianqiLedger.CAP_NINE = false
	XTianqiLedger.SPLIT_CAPS = true
	XTianqiSuits.reload_template()

	# 0. 表结构核查：13 个 2D ID 全在 signatures，97 套在 suits，零重叠，无 signature_interim
	var tbl := XTianqiSuits.template_table()
	var sig_map: Dictionary = tbl.get("signatures", {})
	var suits_map: Dictionary = tbl.get("suits", {})
	var sig_ok := not tbl.has("signature_interim") and sig_map.size() == 13 and suits_map.size() == 97
	for sid in SIG_IDS:
		if not sig_map.has(str(sid)) or suits_map.has(str(sid)) or not XTianqiSuits.is_signature_2d(sid):
			sig_ok = false
	_check("t778_table_13_sigs_97_suits", sig_ok and not XTianqiSuits.is_signature_2d(14) and not XTianqiSuits.is_signature_2d(183),
		[sig_map.size(), suits_map.size(), tbl.has("signature_interim")])

	var lg := _logic(true)
	XTianqiSuits.start(lg)
	var a: XActor = lg.actors[0]
	var ally: XActor = lg.actors[1]
	var e: XEnemy = lg.enemies[0]
	var sk_none := _skill(0, 99980)
	var sk_phys := _skill(1, 99981, {"hitType": 1, "stypeId": 1})
	var sk_fire := _skill(2, 99982)
	var sk_ice := _skill(3, 99983)
	var sk_arc := _skill(7, 99987)
	var sk_dark := _skill(9, 99989)

	_wear(a, [])
	var base_none := float(_calc(a, e, sk_none, lg).settled)
	var base_phys := float(_calc(a, e, sk_phys, lg).settled)
	var base_fire := float(_calc(a, e, sk_fire, lg).settled)
	var base_ice := float(_calc(a, e, sk_ice, lg).settled)
	var base_arc := float(_calc(a, e, sk_arc, lg).settled)
	var base_dark := float(_calc(a, e, sk_dark, lg).settled)
	var base_taken := float(_calc(e, a, sk_none, lg).settled)

	# 1. #187 不死蚩尤：2 件回血 5%、4 件生命 +10% & 承伤 -10%（同穿另套封 -19%）、6 件直接受击反弹 30%（每回合最多 3 次、单次 ≤15% 最大生命、无二次反伤）
	_wear(a, [[187, 2]])
	var p187_2 := XTianqiAffixBattle.personal(a)
	_wear(a, [[187, 4]])
	var p187_4 := XTianqiAffixBattle.personal(a)
	_wear(a, [[187, 4], [200, 3]])
	var p187_200 := XTianqiAffixBattle.personal(a)
	_wear(a, [[187, 6]])
	var p187_6 := XTianqiAffixBattle.personal(a)
	a.recover_all()
	e.hp = e.mhp
	e.shield = 0.0
	var e_hp0 := e.hp
	var enemy_hit := _skill(1, 99901, {"hitType": 1, "stypeId": 1})
	var cap_ref := floorf(float(a.mhp) * 0.15)
	# 测试单次 ≤15% MHP 上限与每回合最多 3 次（第 4 次不反弹）
	var r_hits := []
	for k in 4:
		var fake_r := {"hp": float(a.mhp) * 2.0, "missed": false, "evaded": false, "critical": false, "best_row": {"element": 1}}
		e.hp = e.mhp
		var hp_b := e.hp
		XTianqiSuits.after_apply(lg, e, enemy_hit, a, fake_r)
		r_hits.append(minf(hp_b, float(fake_r.get("chiyou_reflect", 0.0))))
	# 再测试下回合重置后低伤害按 30% 反弹（非封顶）
	lg.turn += 1
	var low_dmg := minf(100.0, cap_ref * 2.0)
	var fake_low := {"hp": low_dmg, "missed": false, "evaded": false, "critical": false, "best_row": {"element": 1}}
	e.hp = e.mhp
	XTianqiSuits.after_apply(lg, e, enemy_hit, a, fake_low)
	var low_ref := float(fake_low.get("chiyou_reflect", 0.0))
	_check("s187_chiyou_full",
		_near(float(p187_2.get("hrg", 0.0)), 5.0)
		and _near(float(p187_4.get("mhp", 0.0)), 10.0) and _near(float(p187_4.get("damage_reduction", 1.0)), 0.90)
		and _near(float(p187_200.get("damage_reduction", 1.0)), 0.81)
		and _near(float(p187_6.get("damage_reduction", 1.0)), 0.90)
		and _near(float(r_hits[0]), cap_ref, 1.0) and _near(float(r_hits[1]), cap_ref, 1.0)
		and _near(float(r_hits[2]), cap_ref, 1.0) and _near(float(r_hits[3]), 0.0, 0.5)
		and _near(low_ref, floorf(low_dmg * 0.30), 1.0),
		[p187_2, p187_4, p187_200, cap_ref, r_hits, low_ref])

	# 2. #164 奥数璀璨：2/4 件奥术伤 6%/12% 不累加；4 件奥术波动回最大魔法 5%（同行动多段只回 1 次）；6 件命中后追加 20% 伤害奥术余波（无二次附伤与回蓝）
	_wear(a, [[164, 2]])
	var m164_2 := XTianqiSuits.attack_mult(a, e, 7, sk_arc, {"tianqi_logic": lg})
	_wear(a, [[164, 4]])
	var m164_4 := XTianqiSuits.attack_mult(a, e, 7, sk_arc, {"tianqi_logic": lg})
	_wear(a, [[164, 6]])
	var m164_6 := XTianqiSuits.attack_mult(a, e, 7, sk_arc, {"tianqi_logic": lg})
	var sk_wave := XDB.rec("Skills", 282)
	a.mp = 0.0
	var want_mp := floorf(float(a.mmp) * 0.05)
	e.hp = e.mhp
	e.shield = 0.0
	XTianqiSuits.begin_action(lg, a, sk_wave)
	var r_w1 := {"hp": 1000.0, "record_hp": 1000.0, "missed": false, "evaded": false, "critical": false, "best_row": {"element": 7}}
	XTianqiSuits.after_apply(lg, a, sk_wave, e, r_w1)
	var mp_after1 := a.mp
	var aft1 := float(r_w1.get("arcane_aftershock", 0.0))
	# 模拟第 2 段命中：不二次回蓝，但有本段 20% 余波且不二次触发余波
	e.hp = e.mhp
	var r_w2 := {"hp": 500.0, "record_hp": 500.0, "missed": false, "evaded": false, "critical": false, "best_row": {"element": 7}}
	XTianqiSuits.after_apply(lg, a, sk_wave, e, r_w2)
	XTianqiSuits.end_action(lg, a, sk_wave, true, false)
	var mp_after2 := a.mp
	var aft2 := float(r_w2.get("arcane_aftershock", 0.0))
	_check("s164_arcane_full",
		_near(m164_2, 1.06) and _near(m164_4, 1.12) and _near(m164_6, 1.12)
		and _near(XTianqiSuits.attack_mult(a, e, 2, sk_fire, {"tianqi_logic": lg}), 1.0)
		and _near(mp_after1, want_mp, 1.0) and _near(mp_after2, want_mp, 1.0)
		and _near(aft1, 200.0, 1.0) and _near(aft2, 100.0, 1.0)
		and _near(float(r_w1.record_hp), 1200.0, 1.0),
		[m164_2, m164_4, m164_6, mp_after1, mp_after2, want_mp, aft1, aft2])

	# 3. #201 红魔套装：3 件造成伤害 +15%、自身受伤害 +15%；同穿另套攻类（210 云压）仍同区相加（+21%）
	_wear(a, [])
	var b201_deal := float(_calc(a, e, sk_none, lg).settled)
	var b201_take := float(_calc(e, a, sk_none, lg).settled)
	_wear(a, [[201, 3]])
	var deal201 := float(_calc(a, e, sk_none, lg).settled) / b201_deal
	var take201 := float(_calc(e, a, sk_none, lg).settled) / b201_take
	_wear(a, [[201, 3], [210, 2]])
	var mix201_210 := XTianqiSuits.attack_mult(a, e, 9, sk_dark, {"tianqi_logic": lg})
	_check("s201_hongmo_full",
		_near(deal201, 1.15, 0.01) and _near(take201, 1.15, 0.01)
		and _near(XTianqiSuits.taken_mult(a), 1.15)
		and _near(XTianqiLedger.suit_confirm_add(a, e, 1), 0.0)
		and _near(mix201_210, 1.21),
		[deal201, take201, mix201_210, b201_deal, b201_take])

	# 4. #196 冰冷套装：3 件寒冰伤 +10%、冰刺术必中、寒冰伤 20% 挂敏捷 -15%（2 回合、首领减半）、击倒每层 +3% 最多 3 层、战后清零
	_wear(a, [[196, 3]])
	var sk_lance := XDB.rec("Skills", 4505)
	var sure_ice := XBattleLogic.certain_hit(a, sk_lance) and is_equal_approx(lg.item_hit(a, sk_lance, e), 1.0) and is_equal_approx(lg.item_eva(a, sk_lance, e), 0.0)
	var not_sure_other := not XTianqiSuits.sure_hit(a, sk_fire)
	var m196_0 := XTianqiSuits.attack_mult(a, e, 3, sk_ice, {"tianqi_logic": lg})
	# 验证击倒 4 名敌人封顶 3 层（+19% = ×1.19）
	for ki in 4:
		var dummy_e := XEnemy.new()
		dummy_e.enemy_id = int(e.enemy_id)
		dummy_e.hp = 0.0
		dummy_e.add_state(1)
		XTianqiSuits.after_apply(lg, a, sk_ice, dummy_e, {"hp": 500.0, "missed": false, "evaded": false, "critical": false, "best_row": {"element": 3}})
	var m196_max := XTianqiSuits.attack_mult(a, e, 3, sk_ice, {"tianqi_logic": lg})
	# 验证敏捷 -15% 与首领减半、2 回合到期清除
	e.param_mark_dirty()
	e.param_refresh()
	var agi_base := e.param_rate(6)
	e.boss_difficulty_boss = false
	XTianqiSuits.sig_debug_state(lg).ice_slow[e] = {"turns": 2, "pct": 15}
	e.param_mark_dirty()
	e.param_refresh()
	var agi_slow_norm := e.param_rate(6) / agi_base
	e.boss_difficulty_boss = true
	e.param_mark_dirty()
	e.param_refresh()
	var agi_slow_boss := e.param_rate(6) / agi_base
	e.boss_difficulty_boss = false
	XTianqiSuits.end_turn(lg)
	e.param_mark_dirty()
	e.param_refresh()
	var agi_t1 := e.param_rate(6) / agi_base
	XTianqiSuits.end_turn(lg)
	var agi_t2 := e.param_rate(6) / agi_base
	# 战后清零验证
	XTianqiSuits.finish(lg)
	var m196_after_finish := XTianqiSuits.attack_mult(a, e, 3, sk_ice, {"tianqi_logic": lg})
	XTianqiSuits.start(lg)
	_check("s196_ice_full",
		sure_ice and not_sure_other and _near(m196_0, 1.10) and _near(m196_max, 1.19)
		and _near(agi_slow_norm, 0.85, 0.015) and _near(agi_slow_boss, 0.925, 0.015)
		and _near(agi_t1, 0.85, 0.015) and _near(agi_t2, 1.0, 0.015)
		and _near(m196_after_finish, 1.10),
		[sure_ice, m196_0, m196_max, agi_slow_norm, agi_slow_boss, agi_t1, agi_t2, m196_after_finish])

	# 5. #210 云压套装：2 件黑暗伤 +6%、造成伤害 30% 挂云压（受黑暗伤 +10%、2 回合刷新不叠、首领减半为 5%、队友暗伤也能吃）
	_wear(a, [[210, 2]])
	_wear(ally, [])
	var ally_dark_base := float(_calc(ally, e, sk_dark, lg).settled)
	var m210 := XTianqiSuits.attack_mult(a, e, 9, sk_dark, {"tianqi_logic": lg})
	e.boss_difficulty_boss = false
	XTianqiSuits.sig_debug_state(lg).yunya[e] = {"turns": 2, "pct": 10}
	var ally_dark_norm := float(_calc(ally, e, sk_dark, lg).settled) / ally_dark_base
	e.boss_difficulty_boss = true
	var ally_dark_boss := float(_calc(ally, e, sk_dark, lg).settled) / ally_dark_base
	e.boss_difficulty_boss = false
	XTianqiSuits.end_turn(lg)
	XTianqiSuits.end_turn(lg)
	var ally_dark_exp := float(_calc(ally, e, sk_dark, lg).settled) / ally_dark_base
	# 验证实战 30% 触发概率确实能挂上（多试至多 40 次）
	var yunya_procced := false
	for _i in 40:
		XTianqiSuits.after_apply(lg, a, sk_none, e, {"hp": 100.0, "missed": false, "evaded": false, "critical": false, "best_row": {"element": 0}})
		if XTianqiSuits.sig_debug_state(lg).yunya.has(e):
			yunya_procced = true
			break
	XTianqiSuits.sig_debug_state(lg).yunya.erase(e)
	_check("s210_yunya_full",
		_near(m210, 1.06) and _near(ally_dark_norm, 1.10) and _near(ally_dark_boss, 1.05)
		and _near(ally_dark_exp, 1.0) and yunya_procced,
		[m210, ally_dark_norm, ally_dark_boss, ally_dark_exp, yunya_procced])

	# 6. #220 龙人传说：3 件造成伤害 +10%；每次主动伤害技后双攻 +3%、2 回合、最多 3 层（普攻不叠、刷新时长、到期清除）
	_wear(a, [[220, 3]])
	var m220 := XTianqiSuits.attack_mult(a, e, 0, sk_none, {"tianqi_logic": lg})
	var atk0 := a.param_rate(2)
	var mat0 := a.param_rate(4)
	var atk_sk := XDB.rec("Skills", a.attack_skill_id())
	XTianqiSuits.end_action(lg, a, atk_sk, true, false)  # 普攻不叠
	var after_basic := a.param_rate(2) / atk0
	for _k in 4:
		XTianqiSuits.end_action(lg, a, sk_fire, true, false)  # 主动伤害技 4 次封顶 3 层 (+9%)
	var atk3 := a.param_rate(2) / atk0
	var mat3 := a.param_rate(4) / mat0
	XTianqiSuits.end_turn(lg)
	XTianqiSuits.end_turn(lg)
	var atk_exp := a.param_rate(2) / atk0
	_check("s220_dragon_full",
		_near(m220, 1.10) and _near(after_basic, 1.0)
		and _near(atk3, 1.09) and _near(mat3, 1.09) and _near(atk_exp, 1.0),
		[m220, after_basic, atk3, mat3, atk_exp])

	# 7. #6 秘术绸缎：2/4 件全元素伤 5%/10%（不累加、物理不吃）；4 件耗蓝元素法术蓝耗 -15% 且每次回最大魔法 3%
	_wear(a, [[6, 2]])
	var m6_2_fire := XTianqiSuits.attack_mult(a, e, 2, sk_fire, {"tianqi_logic": lg})
	var m6_2_phys := XTianqiSuits.attack_mult(a, e, 1, sk_phys, {"tianqi_logic": lg})
	_wear(a, [[6, 4]])
	var m6_4_fire := XTianqiSuits.attack_mult(a, e, 2, sk_fire, {"tianqi_logic": lg})
	var m6_4_phys := XTianqiSuits.attack_mult(a, e, 1, sk_phys, {"tianqi_logic": lg})
	var sk_elem_mp := _skill(2, 99961, {"stypeId": 2, "mpCost": 100, "tpCost": 20})
	var sk_phys_mp := _skill(1, 99962, {"stypeId": 1, "hitType": 1, "mpCost": 100, "tpCost": 20})
	var cost_elem := XTianqiAffixBattle._cost(a, sk_elem_mp, {"mp": 100, "tp": 20})
	var cost_phys := XTianqiAffixBattle._cost(a, sk_phys_mp, {"mp": 100, "tp": 20})
	a.mp = 0.0
	var want_m6_mp := floorf(float(a.mmp) * 0.03)
	XTianqiSuits.end_action(lg, a, sk_elem_mp, true, false)
	var m6_mp_got := a.mp
	_check("s6_mishu_full",
		_near(m6_2_fire, 1.05) and _near(m6_2_phys, 1.0)
		and _near(m6_4_fire, 1.10) and _near(m6_4_phys, 1.0)
		and int(cost_elem.mp) == 85 and int(cost_elem.tp) == 20
		and int(cost_phys.mp) == 100 and _near(m6_mp_got, want_m6_mp, 1.0),
		[m6_2_fire, m6_4_fire, m6_4_phys, cost_elem, cost_phys, m6_mp_got, want_m6_mp])

	# 8. #12/#217 幸运女神赐福：掉率 +5% / +8%（去双计 ≤10%）；暴击或闪避回 10 TP（每回合最多 1 次）
	_wear(a, [[12, 2]])
	var drop12 := _drop_total(a)
	var srcs12 := XTianqiDrop.sources_of(a).size()
	_wear(a, [[217, 2]])
	var drop217 := _drop_total(a)
	var srcs217 := XTianqiDrop.sources_of(a).size()
	a.tp = 10.0
	XTianqiSuits.after_apply(lg, a, sk_none, e, {"hp": 100.0, "missed": false, "evaded": false, "critical": true, "best_row": {"element": 0}})
	var tp_after_crit := a.tp
	# 同回合再闪避不再回
	XTianqiSuits.after_apply(lg, e, enemy_hit, a, {"hp": 0.0, "missed": false, "evaded": true, "critical": false, "best_row": {}})
	var tp_same_turn := a.tp
	# 下一回合闪避回 10 TP
	lg.turn += 1
	XTianqiSuits.after_apply(lg, e, enemy_hit, a, {"hp": 0.0, "missed": false, "evaded": true, "critical": false, "best_row": {}})
	var tp_next_eva := a.tp
	_check("s12_217_lucky_full",
		_near(drop12, 5.0) and srcs12 == 1 and _near(drop217, 8.0) and srcs217 == 1
		and not XEquipSuits.ids(a, "skills").has(498) and not XEquipSuits.ids(a, "skills").has(4817)
		and _near(tp_after_crit, 20.0) and _near(tp_same_turn, 20.0) and _near(tp_next_eva, 30.0),
		[drop12, srcs12, drop217, srcs217, tp_after_crit, tp_same_turn, tp_next_eva])

	# 9. #200 蓝染套装：3 件承伤 -10%、直接伤害 25% 改由 MP 承担（不足扣完余下扣血）、不与不死队产生无限免死漏洞（1 HP 挨打照死）
	_wear(a, [[200, 3]])
	var p200 := XTianqiAffixBattle.personal(a)
	a.hp = a.mhp
	a.mp = 500.0
	var rem_full := XTianqiSuits.aizen_mp_absorb(lg, e, a, 1000.0)
	var mp_after_full := a.mp  # 扣 250 -> 剩 250
	a.mp = 80.0
	var rem_short := XTianqiSuits.aizen_mp_absorb(lg, e, a, 1000.0)
	var mp_after_short := a.mp  # 扣完 80 -> 剩 0，余下 920 扣血
	# 1 点伤害与 1 HP 残血不免死检查
	a.hp = 1.0
	a.mp = 500.0
	var rem_1hp := XTianqiSuits.aizen_mp_absorb(lg, e, a, 1.0)
	var rem_lethal := XTianqiSuits.aizen_mp_absorb(lg, e, a, 100.0)
	_check("s200_aizen_full",
		_near(float(p200.get("damage_reduction", 1.0)), 0.90)
		and not XEquipSuits.ids(a, "states").has(720)
		and _near(rem_full, 750.0) and _near(mp_after_full, 250.0)
		and _near(rem_short, 920.0) and _near(mp_after_short, 0.0)
		and _near(rem_1hp, 1.0) and rem_lethal >= 75.0,
		[p200, rem_full, mp_after_full, rem_short, mp_after_short, rem_1hp, rem_lethal])

	# 10. #181 九天玄女：3 件治疗量 +10% & 免诅咒类异常；5 件治疗技驱散 1 个可清除减益并给 2 回合神赐（暴击率 +8%、刷新不叠）
	_wear(a, [[181, 3]])
	var p181_3 := XTianqiAffixBattle.personal(a)
	var curse_st := 83  # 命之诅咒 (<BuffType:诅咒>)
	var non_curse_debuff := 0
	for st_id in range(2, XDB.table("States").size()):
		if XDB.table("States")[st_id] != null and XSmartAI.harmful_state(st_id) and not XTianqiSuits._is_curse_state(st_id):
			var nl := str(XDB.rec("States", st_id).get("note", "")).to_lower()
			if not nl.contains("<permanent>") and not nl.contains("<cannot dispel>"):
				non_curse_debuff = st_id
				break
	var blocks_curse := XTianqiSuits.blocks_state(a, curse_st)
	var allows_other := not XTianqiSuits.blocks_state(a, non_curse_debuff)
	a.add_state(curse_st)
	var curse_not_added := not a.state_ids.has(curse_st)
	_wear(a, [[181, 5]])
	ally.add_state(non_curse_debuff)
	var had_debuff := ally.state_ids.has(non_curse_debuff)
	var sk_heal := {"id": 99971, "name": "测试治疗", "scope": 7, "hitType": 0,
		"damage": {"type": 3, "elementId": 10, "critical": false, "variance": 0, "formula": "500"},
		"effects": [], "stypeId": 2, "mpCost": 10, "tpCost": 0, "note": "", "successRate": 100}
	var cri_before := lg.item_cri_raw(ally, sk_phys, e)
	var sk_crit_phys := _skill(1, 99972, {"hitType": 1, "stypeId": 1, "damage": {"type": 1, "elementId": 1, "critical": true, "variance": 0, "formula": "1000"}})
	var cri_b := lg.item_cri_raw(ally, sk_crit_phys, e)
	XTianqiSuits.begin_action(lg, a, sk_heal)
	XTianqiSuits.after_apply(lg, a, sk_heal, ally, {"hp": -500.0, "missed": false, "evaded": false, "critical": false, "best_row": {}})
	XTianqiSuits.end_action(lg, a, sk_heal, true, false)
	var dispelled := had_debuff and not ally.state_ids.has(non_curse_debuff)
	var cri_after := lg.item_cri_raw(ally, sk_crit_phys, e)
	XTianqiSuits.end_turn(lg)
	XTianqiSuits.end_turn(lg)
	var cri_exp := lg.item_cri_raw(ally, sk_crit_phys, e)
	_check("s181_xuannv_full",
		_near(float(p181_3.get("heal_dealt", 0.0)), 10.0)
		and blocks_curse and allows_other and curse_not_added
		and dispelled and _near(cri_after - cri_b, 0.08, 0.01) and _near(cri_exp, cri_b, 0.01),
		[p181_3, blocks_curse, allows_other, curse_not_added, dispelled, cri_b, cri_after, cri_exp, cri_before])

	# 11. #182 古代遗迹：2 件战后保留 50% 当前能量（上限 50）、开战不足 30 补到 30
	_wear(a, [[182, 2]])
	# 场景 A：战后 80 TP → 留 40 → 开战 40
	a.tp = 80.0
	XTianqiSuits.save_ancient_tp(lg, a)
	a.tp = 0.0
	XTianqiSuits.start(lg)
	var tp_case_80 := a.tp
	# 场景 B：战后 120 TP → 上限 50 → 开战 50
	a.tp = 120.0
	XTianqiSuits.save_ancient_tp(lg, a)
	a.tp = 0.0
	XTianqiSuits.start(lg)
	var tp_case_120 := a.tp
	# 场景 C：战后 20 TP → 留 10 → 开战补到 30
	a.tp = 20.0
	XTianqiSuits.save_ancient_tp(lg, a)
	a.tp = 0.0
	XTianqiSuits.start(lg)
	var tp_case_20 := a.tp
	_check("s182_ancient_full",
		_near(tp_case_80, 40.0) and _near(tp_case_120, 50.0) and _near(tp_case_20, 30.0)
		and not XEquipSuits.ids(a, "skills").has(3855),
		[tp_case_80, tp_case_120, tp_case_20])

	# 12. #160 剑来：干将(W1560)＋莫邪(A3702) 学会天启重标 3574 剑来，剑类物理技能伤 +6%，脱下即收回
	var w_ganjiang := XDB.rec("Weapons", 1560).duplicate(true)
	w_ganjiang["kind"] = "weapon"
	var a_moye := XDB.rec("Armors", 3702).duplicate(true)
	a_moye["kind"] = "armor"
	_wear_raw(a, [w_ganjiang, a_moye])
	var has_3574 := a.native_skill_ids().has(3574)
	var sk_3574 := XDB.rec("Skills", 3574)
	var sk_3574_reworked := int(sk_3574.get("tpCost", 0)) == 35
	var m160_sword := XTianqiSuits.attack_mult(a, e, 1, sk_3574, {"tianqi_logic": lg})
	var m160_non_sword := XTianqiSuits.attack_mult(a, e, 1, sk_phys, {"tianqi_logic": lg})
	var m160_fire := XTianqiSuits.attack_mult(a, e, 2, sk_fire, {"tianqi_logic": lg})
	# 脱下莫邪 → 3574 立刻收回
	_wear_raw(a, [w_ganjiang])
	var revoked_3574 := not a.native_skill_ids().has(3574)
	_check("s160_jianlai_full",
		has_3574 and sk_3574_reworked and _near(m160_sword, 1.06)
		and _near(m160_non_sword, 1.0) and _near(m160_fire, 1.0) and revoked_3574,
		[has_3574, sk_3574_reworked, m160_sword, m160_non_sword, revoked_3574])

	# 13. 公共红线：一人最多 2 套（含七印竞争）＋ 3B 金骨 +1 不作用于招牌套 ＋ 蓝染不与灰印免死构成无限免死 ＋ 总账守卫零违规
	_wear(a, [[187, 6], [201, 3], [160, 2]])
	var cap_crowded := XTianqiSuits.crowded_out(a, 160) and not a.native_skill_ids().has(3574)
	# 与七印同台竞争：5 件七印第一印 + 3 件红魔 + 2 件剑来 → 七印(5)+红魔(3)生效，剑来(2)被挤掉、3574 收回
	var seal_ks := XTianqiQiyinGear.seal_keys()
	var s_first := str(seal_ks[0])
	var s_gray := str(seal_ks[3])  # 灰印（5 件免死）
	var qy_items := []
	for qi in 5:
		qy_items.append({"kind": "armor", "name": "测试七印%d" % qi, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3 + qi,
			"meta": {"req_level": "70"}, "equipment": {"suits": []}, "qiyin": {"kind": "set", "seal": s_first, "part": "head", "affixes": []}})
	for ri in 3:
		qy_items.append(_piece(201, 70, 3 + ri))
	qy_items.append(w_ganjiang)
	qy_items.append(a_moye)
	_wear_raw(a, qy_items)
	var qy_cap_ok := XTianqiSuits.crowded_out(a, 160) and not XTianqiSuits.crowded_out(a, 201) and not XTianqiSuits.seal_crowded_out(a, s_first) and not a.native_skill_ids().has(3574)
	# 蓝染 + 灰印免死全链路集成验证（经真实 lg.apply）：25% MP 代伤在免死前结算，免死仅 1 次，残血高蓝第二次致命伤照常阵亡
	var gray_aizen := []
	for gi in 5:
		gray_aizen.append({"kind": "armor", "name": "测试灰印%d" % gi, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3 + gi,
			"meta": {"req_level": "70"}, "equipment": {"suits": []}, "qiyin": {"kind": "set", "seal": s_gray, "part": "head", "affixes": []}})
	for ai in 3:
		gray_aizen.append(_piece(200, 70, 3 + ai))
	_wear_raw(a, gray_aizen)
	XTianqiQiyinEffects.start(lg)
	a.recover_all()
	a.hp = 100.0
	a.mp = 1000.0
	var sk_fatal := {"id": 99995, "name": "测试致命击", "scope": 1, "hitType": 0,
		"damage": {"type": 1, "elementId": 0, "critical": false, "variance": 0, "formula": "10000",
			"formulaProgram": {"version": 1, "status": "pure", "capabilities": [], "locals": [],
				"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 10000.0}}], "result": "completion"}},
		"effects": [], "stypeId": 1, "mpCost": 0, "tpCost": 0, "note": "<DamageType:true>", "successRate": 100}
	var fatal1 := lg.apply(e, sk_fatal, a)  # 先蓝染 MP 扣 25%，余下致命 → 灰印免死留 1 HP
	var after_hit1_hp := a.hp
	var after_hit1_mp := a.mp
	var fatal2 := lg.apply(e, sk_fatal, a)  # 灰印免死已用完 → 蓝染仍只挡 25%，余下 75% 照常致死
	var after_hit2_dead := a.is_dead()
	a.recover_all()
	# 总账守卫零违规（穿 201 红魔 + 210 云压实算伤害）
	_wear(a, [[201, 3], [210, 2]])
	var guard_was := XTianqiLedger.GUARD
	XTianqiLedger.GUARD = true
	XTianqiLedger.violations.clear()
	XTianqiLedger._reported.clear()
	var _r_guard := _calc(a, e, sk_dark, lg)
	var viols := XTianqiLedger.violations.duplicate()
	XTianqiLedger.GUARD = guard_was
	# 金骨 +1 测试：2C 模板 36 王权 2→3（×1.10），而 2D 招牌 6 秘术 2 件仍 ×1.05（不升 4 件）、164 奥数 2 件仍 ×1.06、187 蚩尤 4 件不出 6 件反伤
	var saved_zq := a.zhenqi.duplicate(true)
	a.zhenqi["brand_realm"] = 2
	a.zhenqi["brand_branch"] = {"2": "jingu"}
	a.read_touch()
	_wear(a, [[36, 2]])
	var c2_jingu := XTianqiSuits.attack_mult(a, e, 0, sk_none, {"tianqi_logic": lg})
	_wear(a, [[6, 2]])
	var s6_jingu := XTianqiSuits.attack_mult(a, e, 2, sk_fire, {"tianqi_logic": lg})
	_wear(a, [[164, 2]])
	var s164_jingu := XTianqiSuits.attack_mult(a, e, 7, sk_arc, {"tianqi_logic": lg})
	_wear(a, [[187, 4]])
	var s187_jingu_cfg := XTianqiSuits._active_sig_cfg(a, "chiyou")
	a.zhenqi = saved_zq
	a.read_touch()
	_check("redlines_cap2_qiyin_aizen_ledger_and_no_jingu",
		cap_crowded and qy_cap_ok and _near(after_hit1_hp, 1.0, 0.5) and after_hit1_mp < 1000.0
		and after_hit2_dead and viols.is_empty()
		and _near(c2_jingu, 1.10) and _near(s6_jingu, 1.05) and _near(s164_jingu, 1.06)
		and not s187_jingu_cfg.has("reflect_pct"),
		[cap_crowded, qy_cap_ok, after_hit1_hp, after_hit1_mp, after_hit2_dead, viols, c2_jingu, s6_jingu, s164_jingu, fatal1.hp, fatal2.hp])

	# 14. 玩家实际详情入口 XHelpCard.detail_rows 12 套（13 ID）逐套核查（零残留旧版夸张文案）
	var probes := [
		[187, "Armors", 4009, ["每回合回复5%最大生命", "反弹30%伤害"], ["*35", "+20000", "减伤1500"]],
		[164, "Armors", 3746, ["奥术伤害+6%", "奥术余波"], ["+1000%", "+500%", "攻击次数+1"]],
		[201, "Armors", 4184, ["造成伤害+15%，受到伤害+15%"], ["*200%", "发疯("]],
		[196, "Armors", 4164, ["寒冰伤害+10%", "冰刺术必中"], ["冰法无敌", "冰法天下第一"]],
		[210, "Armors", 4231, ["黑暗伤害+6%", "受黑暗伤害+10%"], ["+100%", "提高50%"]],
		[220, "Armors", 4383, ["造成伤害+10%", "物攻与魔攻+3%"], ["所有伤害+100%"]],
		[6, "Armors", 332, ["全元素伤害+5%", "蓝耗-15%"], ["所有元素伤害+30%"]],
		[12, "Armors", 519, ["物品掉落率+5%", "回复10点能量"], ["物品掉落率+25%"]],
		[217, "Armors", 4375, ["物品掉落率+8%", "回复10点能量"], ["物品掉落率+50%"]],
		[200, "Armors", 4180, ["受到伤害-10%", "25%伤害改由魔法值承担"], ["降低15%", "50%由魔法值替代"]],
		[181, "Armors", 3995, ["治疗量+10%", "暴击率+8%"], ["治疗效果+35%", "全属性+150"]],
		[182, "Armors", 3936, ["保留50%当前能量", "补至30"], ["套装(2)：保留能量值"]],
		[160, "Weapons", 1560, ["习得战技「剑来」", "剑类物理技能伤害+6%"], ["获得战技剑来"]],
	]
	var detail_ok := true
	var detail_bad := []
	for p in probes:
		var sid := int(p[0])
		var rec := XDB.rec(str(p[1]), int(p[2])).duplicate(true)
		rec["kind"] = "weapon" if str(p[1]) == "Weapons" else "armor"
		var rows := XHelpCard.detail_rows(rec, 300.0)
		var joined := "\n".join(rows.map(func(r): return str(r[0])))
		var suit_lines := rows.filter(func(r): return str(r[0]).contains("套装")).map(func(r): return str(r[0]))
		print("DETAIL_PROBE #%d (%s): %s" % [sid, str(rec.name), " | ".join(suit_lines)])
		for want_s in p[3]:
			if not joined.contains(str(want_s)):
				detail_ok = false
				detail_bad.append([sid, "missing", want_s])
		for ban_s in p[4]:
			if joined.contains(str(ban_s)):
				detail_ok = false
				detail_bad.append([sid, "stale", ban_s])
	_check("detail_rows_all_13_clean", detail_ok, detail_bad)

	# 15. 总开关 SIGNATURES 独立回退与西游档零改动
	_wear(a, [[201, 3]])
	XTianqiSuits.SIGNATURES = false
	a.read_touch()
	var rb_201 := XEquipSuits.ids(a, "states").has(713) and _near(XTianqiSuits.attack_mult(a, e, 0, sk_none, {"tianqi_logic": lg}), 1.0) and _near(XTianqiSuits.taken_mult(a), 1.0)
	XTianqiSuits.SIGNATURES = true
	a.read_touch()
	_check("signatures_switch_rollback", rb_201, [rb_201])

	var xlg := _logic(false)
	var b: XActor = xlg.actors[0]
	var xe: XEnemy = xlg.enemies[0]
	var defs: Array = XDB.table("EquipSuits")
	var xy_ok := not XTianqi.active(xlg.state) and not XTianqiSuits.signature_on(b)
	for sid in SIG_IDS:
		var top_n := int(XTianqiSuits._tiers(sid)[-1])
		if XTianqiSuits.bonuses_of(b, sid, top_n, defs[sid].bonuses) != defs[sid].bonuses:
			xy_ok = false
	_wear(b, [[201, 3], [200, 3]])
	var xy_on := float(_calc(b, xe, sk_none).settled)
	var xy_orig := XEquipSuits.ids(b, "states").has(713) and XEquipSuits.ids(b, "states").has(720)
	XTianqiSuits.SIGNATURES = false
	b.read_touch()
	var xy_off := float(_calc(b, xe, sk_none).settled)
	XTianqiSuits.SIGNATURES = true
	b.read_touch()
	_check("xiyou_zero_change_all_13", xy_ok and xy_orig and is_equal_approx(xy_on, xy_off), [xy_ok, xy_orig, xy_on, xy_off])

	XTianqiLedger.CAP_NINE = true
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
