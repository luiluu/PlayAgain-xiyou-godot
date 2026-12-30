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

	# 0. 表结构核查：13 个 2D ID 全在 signatures，98 套在 suits，零重叠，无 signature_interim
	var tbl := XTianqiSuits.template_table()
	var sig_map: Dictionary = tbl.get("signatures", {})
	var suits_map: Dictionary = tbl.get("suits", {})
	var sig_ok := not tbl.has("signature_interim") and sig_map.size() == 13 and suits_map.size() == 98
	for sid in SIG_IDS:
		if not sig_map.has(str(sid)) or suits_map.has(str(sid)) or not XTianqiSuits.is_signature_2d(sid):
			sig_ok = false
	_check("t778_table_13_sigs_98_suits", sig_ok and not XTianqiSuits.is_signature_2d(14) and not XTianqiSuits.is_signature_2d(183),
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
	# T900（T881 复核 P3-3）：四骑士自己算的那一下也多吃这 15%
	var sk_knight := XTianqiHorsemen._skill("bankrupt", "测试", 1, 1, 1.0, true)
	a.hp = a.mhp
	var knight_red: float = XTianqiHorsemen._strike(lg, e, a, sk_knight, 1000.0, false).hp
	_wear(a, [])
	a.hp = a.mhp
	var knight_plain: float = XTianqiHorsemen._strike(lg, e, a, sk_knight, 1000.0, false).hp
	_check("s201_knight_strike_taken", knight_plain > 0.0 and absf(knight_red - knight_plain * 1.15) <= maxf(2.0, knight_plain * 0.01), [knight_red, knight_plain])
	a.hp = a.mhp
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
	e.boss_difficulty_boss = true  # T945：按首领抽的弱抗牌组和小怪不同，首领那一格跟首领自己的底比
	var boss_dark_base := float(_calc(ally, e, sk_dark, lg).settled)
	e.boss_difficulty_boss = false
	XTianqiSuits.sig_debug_state(lg).yunya[e] = {"turns": 2, "pct": 10}
	var ally_dark_norm := float(_calc(ally, e, sk_dark, lg).settled) / ally_dark_base
	e.boss_difficulty_boss = true
	var ally_dark_boss := float(_calc(ally, e, sk_dark, lg).settled) / boss_dark_base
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

	# 7. #6 秘术绸缎：2/4 件全元素伤 5%/10%（不累加、物理不吃）；4 件耗蓝元素法术蓝耗 -15% 且每次实付蓝耗 > 0 回最大魔法 3%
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
	a.mp = 200.0
	var want_m6_mp := floorf(float(a.mmp) * 0.03)
	XTianqiSuits.begin_action(lg, a, sk_elem_mp, true)
	XTianqiSuits.note_cast(lg, a, sk_elem_mp, 85.0)
	a.mp = 115.0
	XTianqiSuits.end_action(lg, a, sk_elem_mp, true, false)
	var m6_mp_got := a.mp - 115.0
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
	var fatal1 := lg.apply(e, sk_fatal, a)  # 灰印消耗唯一 1 次免死，蓝染对实扣段用 MP 代伤，首击存活
	var after_hit1_alive := a.is_alive()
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
		cap_crowded and qy_cap_ok and after_hit1_alive and after_hit1_mp < 1000.0
		and after_hit2_dead and viols.is_empty()
		and _near(c2_jingu, 1.10) and _near(s6_jingu, 1.05) and _near(s164_jingu, 1.06)
		and not s187_jingu_cfg.has("reflect_pct"),
		[cap_crowded, qy_cap_ok, after_hit1_alive, after_hit1_mp, after_hit2_dead, viols, c2_jingu, s6_jingu, s164_jingu, fatal1.hp, fatal2.hp])

	# 14. 玩家实际详情入口 XHelpCard.detail_rows 12 套（13 ID）逐套核查（零残留旧版夸张文案）
	var probes := [
		[187, "Armors", 4009, ["每回合回复 5% 最大生命", "反弹 30% 伤害"], ["*35", "+20000", "减伤1500"]],
		[164, "Armors", 3746, ["奥术伤害 +6%", "奥术余波"], ["+1000%", "+500%", "攻击次数+1"]],
		[201, "Armors", 4184, ["伤害 +15%，承伤 +15%"], ["*200%", "发疯("]],
		[196, "Armors", 4164, ["寒冰伤害 +10%", "「冰刺术」必中"], ["冰法无敌", "冰法天下第一"]],
		[210, "Armors", 4231, ["黑暗伤害 +6%", "黑暗承伤 +10%"], ["+100%", "提高50%"]],
		[220, "Armors", 4383, ["伤害 +10%", "物攻、魔攻 +3%"], ["所有伤害+100%"]],
		[6, "Armors", 332, ["全元素伤害 +5%", "耗魔元素法术消耗 −15%"], ["所有元素伤害+30%"]],
		[12, "Armors", 519, ["物品掉落率 +5%", "回复 10 TP"], ["物品掉落率+25%"]],
		[217, "Armors", 4375, ["物品掉落率 +8%", "回复 10 TP"], ["物品掉落率+50%"]],
		[200, "Armors", 4180, ["承伤 −10%", "所受直接伤害 25% 改由魔法承担"], ["降低15%", "50%由魔法值替代"]],
		[181, "Armors", 3995, ["治疗量 +10%", "净化目标 1 个减益", "暴击率 +8%"], ["治疗效果+35%", "全属性+150", "驱散目标"]],
		[182, "Armors", 3936, ["保留 50% TP", "开战 TP 至少 30"], ["套装(2)：保留能量值"]],
		[160, "Weapons", 1560, ["习得战技「剑来」", "剑类物理技能伤害 +6%"], ["获得战技剑来"]],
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

	# 16. R1 返修回归（P1-1）：_forced_run 放法术后再 act 放同一技能，龙人正常叠层、秘术正常回魔、奥数未命中兜底回魔、冰冷延迟击倒、帧深度归 0
	var r1_lg := _logic(true)
	var ra: XActor = r1_lg.actors[0]
	var rally: XActor = r1_lg.actors[1]
	var re: XEnemy = r1_lg.enemies[0]
	_wear(ra, [[6, 4], [220, 3]])
	ra.recover_all()
	ra.mp = 500.0
	re.hp = re.mhp
	re.shield = 0.0
	var sk_pure_fire := {"id": 99951, "name": "测试火球", "scope": 1, "hitType": 2, "stypeId": 2,
		"mpCost": 100, "tpCost": 0, "note": "", "successRate": 100, "effects": [], "repeats": 1,
		"damage": {"type": 1, "elementId": 2, "critical": false, "variance": 0, "formula": "100",
			"formulaProgram": {"version": 1, "status": "pure", "capabilities": [], "locals": [],
				"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 100.0}}], "result": "completion"}}}
	r1_lg._forced_run(ra, sk_pure_fire, re, null)
	var stack_after_forced: int = (XTianqiSuits.sig_debug_state(r1_lg).act_stack as Array).size()
	var dr_after_forced := int(XTianqiSuits.sig_debug_state(r1_lg).dragon.get(ra, {}).get("stacks", 0))
	var ms_after_forced := int(XTianqiSuits.sig_stats(r1_lg).get("mishu_mp_hits", 0))
	# 紧接着同一角色由 act 主动施放同一技能：龙人必继续叠层、秘术必继续回魔、帧深度必归 0
	ra.mp = 500.0
	re.hp = re.mhp
	r1_lg.act(ra, sk_pure_fire, re)
	var stack_after_act: int = (XTianqiSuits.sig_debug_state(r1_lg).act_stack as Array).size()
	var dr_after_act := int(XTianqiSuits.sig_debug_state(r1_lg).dragon.get(ra, {}).get("stacks", 0))
	var ms_after_act := int(XTianqiSuits.sig_stats(r1_lg).get("mishu_mp_hits", 0))
	var want_m6_r1 := floorf(float(ra.mmp) * 0.03)
	var act_mp_ok := _near(ra.mp, 500.0 - 85.0 + want_m6_r1, 2.0)
	# 强制行动后同一角色 act 放必失误奥术波动：兜底回魔 5% MMP 仍触发，帧归 0
	_wear(ra, [[164, 4]])
	ra.recover_all()
	ra.mp = 100.0
	r1_lg._forced_run(ra, sk_pure_fire, re, null)
	var sk_wave_miss := XDB.rec("Skills", 282).duplicate(true)
	sk_wave_miss["hitType"] = 1
	sk_wave_miss["successRate"] = 0
	sk_wave_miss["mpCost"] = 0
	sk_wave_miss["tpCost"] = 0
	sk_wave_miss["note"] = ""
	sk_wave_miss.erase("yepSeq")
	ra.mp = 0.0
	var arc_hits_b := int(XTianqiSuits.sig_stats(r1_lg).get("arcane_mp_hits", 0))
	r1_lg.act(ra, sk_wave_miss, re)
	var arc_miss_ok := int(XTianqiSuits.sig_stats(r1_lg).get("arcane_mp_hits", 0)) == arc_hits_b + 1 and _near(ra.mp, floorf(float(ra.mmp) * 0.05), 1.0)
	var stack_after_arc: int = (XTianqiSuits.sig_debug_state(r1_lg).act_stack as Array).size()
	# 独立 execute + 冰冷延迟击倒（immortal 期间打到 0 血，解除后收尾确认叠层）
	_wear(ra, [[196, 3]])
	r1_lg.execute(ra, sk_pure_fire, re, true)
	var stack_after_exec: int = (XTianqiSuits.sig_debug_state(r1_lg).act_stack as Array).size()
	var ice_dummy := XEnemy.new()
	ice_dummy.enemy_id = int(re.enemy_id)
	ice_dummy.hp = 0.0
	ice_dummy.immortal = true
	var ice_k0 := int(XTianqiSuits.sig_debug_state(r1_lg).ice_kills.get(ra, 0))
	XTianqiSuits.begin_action(r1_lg, ra, sk_ice, true)
	XTianqiSuits.after_apply(r1_lg, ra, sk_ice, ice_dummy, {"hp": 100.0, "missed": false, "evaded": false, "critical": false, "best_row": {"element": 3}})
	var ice_k_mid := int(XTianqiSuits.sig_debug_state(r1_lg).ice_kills.get(ra, 0))
	ice_dummy.immortal = false
	ice_dummy.add_state(1)
	XTianqiSuits.end_action(r1_lg, ra, sk_ice, true, false)
	var ice_k1 := int(XTianqiSuits.sig_debug_state(r1_lg).ice_kills.get(ra, 0))
	var stack_after_ice: int = (XTianqiSuits.sig_debug_state(r1_lg).act_stack as Array).size()
	_check("r1_p1_1_forced_run_frame_clean",
		stack_after_forced == 0 and stack_after_act == 0 and stack_after_arc == 0 and stack_after_exec == 0 and stack_after_ice == 0
		and dr_after_forced == 1 and dr_after_act == 2
		and ms_after_forced == 1 and ms_after_act == 2 and act_mp_ok
		and arc_miss_ok and ice_k_mid == ice_k0 and ice_k1 == ice_k0 + 1,
		[stack_after_forced, stack_after_act, dr_after_forced, dr_after_act, ms_after_forced, ms_after_act, act_mp_ok, arc_miss_ok, ice_k0, ice_k_mid, ice_k1])

	# 17. R1 返修回归（P1-2）：派生／器灵／机制直扣／原生反击与反射／再释放／DOT 不误触发蓝染、蚩尤与奥数；蓝染严格在护盾／阻伤之后扣 MP
	XTianqiResist.FOE_LEVEL = false  # T889：这只怪攻很低，找平后 200 的直伤只剩个位数；这一段只验机制，关掉找平
	var sk_e_true200 := {"id": 99952, "name": "测试敌直伤200", "scope": 1, "hitType": 0, "stypeId": 1,
		"mpCost": 0, "tpCost": 0, "note": "<DamageType:true>", "successRate": 100, "effects": [], "repeats": 1,
		"damage": {"type": 1, "elementId": 0, "critical": false, "variance": 0, "formula": "200",
			"formulaProgram": {"version": 1, "status": "pure", "capabilities": [], "locals": [],
				"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 200.0}}], "result": "completion"}}}
	# 17a. 蓝染（#200）+ 蚩尤（#187）正反例
	_wear(ra, [[200, 3], [187, 6]])
	ra.recover_all()
	ra.hp = ra.mhp
	ra.mp = 500.0
	ra.shield = 0.0
	re.hp = re.mhp
	re.shield = 0.0
	# 先经派生路径测出同等减伤/档位下本招的纯落血基伤（派生不触发蓝染也不触发蚩尤）
	XTianqiWeakAffix.root_begin(r1_lg, re, sk_e_true200)
	XTianqiWeakAffix.push_kind(r1_lg, XTianqiWeakAffix.DERIVED)
	var r_der := r1_lg.apply(re, sk_e_true200, ra)
	XTianqiWeakAffix.pop_kind(r1_lg)
	XTianqiWeakAffix.root_end(r1_lg, re)
	var base_e_dmg := float(r_der.hp)
	var derived_blocked_ok := base_e_dmg > 10.0 and _near(ra.mp, 500.0, 0.5) and _near(float(r_der.get("chiyou_reflect", 0.0)), 0.0, 0.5)
	# 正例：敌人直接技能命中（无护盾）→ 蓝染扣 25% MP，剩余 75% 扣 HP，蚩尤反弹实扣的 30%
	ra.hp = ra.mhp
	ra.mp = 500.0
	ra.shield = 0.0
	re.hp = re.mhp
	var r_dir := r1_lg.apply(re, sk_e_true200, ra)
	var want_aizen_mp := floorf(base_e_dmg * 0.25)
	var want_aizen_hp := base_e_dmg - want_aizen_mp
	var aizen_dir_ok := want_aizen_mp > 0.0 and _near(500.0 - ra.mp, want_aizen_mp, 1.0) and _near(float(r_dir.hp), want_aizen_hp, 1.0)
	var chiyou_dir_ok := _near(float(r_dir.get("chiyou_reflect", 0.0)), floorf(want_aizen_hp * 0.30), 1.0)
	# 护盾顺序正例 1：全额护盾挡住整次直伤 → 0 MP 消耗
	ra.hp = ra.mhp
	ra.mp = 500.0
	ra.shield = base_e_dmg + 200.0
	var _r_sh_full := r1_lg.apply(re, sk_e_true200, ra)
	var aizen_full_shield_ok := _near(ra.mp, 500.0, 0.5) and _near(ra.shield, 200.0, 1.0)
	# 护盾顺序正例 2：部分护盾挡住一半，仅对击穿护盾落到 HP 的净伤扣 25% MP（原生护盾击穿后带 damageReduction 减半）
	ra.hp = ra.mhp
	ra.mp = 500.0
	var part_sh := floorf(base_e_dmg * 0.5)
	ra.shield = part_sh
	var r_sh_part := r1_lg.apply(re, sk_e_true200, ra)
	var pen := floorf((base_e_dmg - part_sh) * (1.0 - ra._shield_param("damageReduction", "0.5")))
	var want_part_mp := floorf(pen * 0.25)
	var aizen_part_shield_ok := want_part_mp > 0.0 and want_part_mp < want_aizen_mp and _near(500.0 - ra.mp, want_part_mp, 1.0) and _near(float(r_sh_part.hp), pen - want_part_mp, 1.0) and _near(ra.shield, 0.0, 0.5)
	# 器灵派生反例 + 非四骑士机制直扣反例（horseman_strike 无 tianqi_horseman）：蓝染 0 耗蓝
	ra.hp = ra.mhp
	ra.mp = 500.0
	ra.shield = 0.0
	XTianqiQiling.striking = true
	var _r_ql := r1_lg.qiling_strike(re, ra, sk_e_true200, 200.0, {}, {"element": 0, "rate": 1.0})
	XTianqiQiling.striking = false
	var ql_no_mp := _near(ra.mp, 500.0, 0.5)
	ra.hp = ra.mhp
	ra.mp = 500.0
	var _r_mech := r1_lg.horseman_strike(re, ra, sk_e_true200, 200.0, false)
	var mech_no_mp := _near(ra.mp, 500.0, 0.5)
	# 原生反击反例：敌人经 _counter_attack 命中我方 → 蓝染 0 耗蓝、蚩尤 0 反伤
	ra.hp = ra.mhp
	ra.mp = 500.0
	re.hp = re.mhp
	var c_logs := r1_lg._counter_attack(ra, re, sk_e_true200, 1.0)
	var c_hit: Dictionary = c_logs[1] if c_logs.size() > 1 and c_logs[1] is Dictionary else {}
	var counter_blocked_ok := _near(ra.mp, 500.0, 0.5) and _near(float(c_hit.get("chiyou_reflect", 0.0)), 0.0, 0.5)
	# 兵器派生反例（XTianqiWeaponRework.deriving）+ 甚尔原生反弹反例（XToji.internal）：蓝染 0 耗蓝、蚩尤 0 反伤
	ra.hp = ra.mhp
	ra.mp = 500.0
	re.hp = re.mhp
	XTianqiWeaponRework.deriving = true
	var r_wr := r1_lg.apply(re, sk_e_true200, ra)
	XTianqiWeaponRework.deriving = false
	var wr_blocked_ok := _near(ra.mp, 500.0, 0.5) and _near(float(r_wr.get("chiyou_reflect", 0.0)), 0.0, 0.5)
	ra.hp = ra.mhp
	ra.mp = 500.0
	re.hp = re.mhp
	XToji.internal = true
	var r_tj := r1_lg.apply(re, sk_e_true200, ra)
	XToji.internal = false
	var toji_blocked_ok := _near(ra.mp, 500.0, 0.5) and _near(float(r_tj.get("chiyou_reflect", 0.0)), 0.0, 0.5)
	# DOT 反例：灼烧跳伤 → 蓝染 0 耗蓝、蚩尤 0 反伤
	ra.hp = ra.mhp
	ra.mp = 500.0
	re.hp = re.mhp
	var fx_dot := XTianqiElementEffects._fx(r1_lg)
	if not fx_dot.is_empty():
		var burn_sid := int(XTianqiElementEffects.KEY_STATE["burn"])
		ra.add_state(burn_sid)
		XTianqiElementEffects._unit(fx_dot, ra).dot["burn"] = {"tick": 120.0, "src": re}
		var dot_logs := []
		XTianqiElementEffects.tick_dot(r1_lg, ra, dot_logs)
		ra.remove_state(burn_sid)
		XTianqiElementEffects._unit(fx_dot, ra).dot.erase("burn")
	var dot_blocked_ok := _near(ra.mp, 500.0, 0.5) and _near(re.hp, re.mhp, 0.5) and ra.hp < ra.mhp
	# 17b. 奥数璀璨（#164）正例 vs 派生／七印派生／词条再释放／原生反射反例
	_wear(ra, [[164, 6]])
	ra.recover_all()
	var sk_wave_pure := {"id": 282, "name": "奥术波动", "scope": 1, "hitType": 0, "stypeId": 2,
		"mpCost": 0, "tpCost": 0, "note": "<DamageType:true>", "successRate": 100, "effects": [], "repeats": 1,
		"damage": {"type": 1, "elementId": 7, "critical": false, "variance": 0, "formula": "200",
			"formulaProgram": {"version": 1, "status": "pure", "capabilities": [], "locals": [],
				"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 200.0}}], "result": "completion"}}}
	ra.mp = 0.0
	re.hp = re.mhp
	re.shield = 0.0
	var aft_b := int(XTianqiSuits.sig_stats(r1_lg).get("arcane_aftershock_hits", 0))
	var arc_mp_b := int(XTianqiSuits.sig_stats(r1_lg).get("arcane_mp_hits", 0))
	r1_lg.act(ra, sk_wave_pure, re)
	var arcane_direct_ok := int(XTianqiSuits.sig_stats(r1_lg).get("arcane_aftershock_hits", 0)) == aft_b + 1 \
		and int(XTianqiSuits.sig_stats(r1_lg).get("arcane_mp_hits", 0)) == arc_mp_b + 1 \
		and _near(ra.mp, floorf(float(ra.mmp) * 0.05), 1.0)
	# 弱者派生反例
	ra.mp = 0.0
	re.hp = re.mhp
	XTianqiWeakAffix.root_begin(r1_lg, ra, sk_wave_pure)
	XTianqiWeakAffix.push_kind(r1_lg, XTianqiWeakAffix.DERIVED)
	var r_aw_der := r1_lg.apply(ra, sk_wave_pure, re)
	XTianqiWeakAffix.pop_kind(r1_lg)
	XTianqiWeakAffix.root_end(r1_lg, ra)
	var arcane_der_ok := _near(ra.mp, 0.0, 0.5) and _near(float(r_aw_der.get("arcane_aftershock", 0.0)), 0.0, 0.5)
	# 七印派生反例
	ra.mp = 0.0
	re.hp = re.mhp
	var qy_der_logs := XTianqiQiyinEffects._derived(r1_lg, ra, sk_wave_pure, re, 1.0)
	var qy_der_hit: Dictionary = qy_der_logs[1] if qy_der_logs.size() > 1 and qy_der_logs[1] is Dictionary else {}
	var arcane_qy_ok := _near(ra.mp, 0.0, 0.5) and _near(float(qy_der_hit.get("arcane_aftershock", 0.0)), 0.0, 0.5)
	# 词条再释放反例（RECAST + xaffix.depth）
	ra.mp = 0.0
	re.hp = re.mhp
	XTianqiWeakAffix.root_begin(r1_lg, ra, sk_wave_pure)
	XTianqiWeakAffix.push_kind(r1_lg, XTianqiWeakAffix.RECAST)
	var r_aw_rec := r1_lg.apply(ra, sk_wave_pure, re)
	XTianqiWeakAffix.pop_kind(r1_lg)
	XTianqiWeakAffix.root_end(r1_lg, ra)
	var arcane_recast_ok := _near(ra.mp, 0.0, 0.5) and _near(float(r_aw_rec.get("arcane_aftershock", 0.0)), 0.0, 0.5)
	# 原生反射反例（_reflecting == true）
	ra.mp = 0.0
	re.hp = re.mhp
	r1_lg._reflecting = true
	var r_aw_ref := r1_lg.apply(ra, sk_wave_pure, re)
	r1_lg._reflecting = false
	var arcane_reflect_ok := _near(ra.mp, 0.0, 0.5) and _near(float(r_aw_ref.get("arcane_aftershock", 0.0)), 0.0, 0.5)
	XTianqiResist.FOE_LEVEL = true
	_check("r1_p1_2_derived_indirect_guards",
		aizen_dir_ok and chiyou_dir_ok and aizen_full_shield_ok and aizen_part_shield_ok
		and derived_blocked_ok and ql_no_mp and mech_no_mp and counter_blocked_ok and wr_blocked_ok and toji_blocked_ok and dot_blocked_ok
		and arcane_direct_ok and arcane_der_ok and arcane_qy_ok and arcane_recast_ok and arcane_reflect_ok,
		[aizen_dir_ok, chiyou_dir_ok, aizen_full_shield_ok, aizen_part_shield_ok, derived_blocked_ok, ql_no_mp, mech_no_mp, counter_blocked_ok, wr_blocked_ok, toji_blocked_ok, dot_blocked_ok, arcane_direct_ok, arcane_der_ok, arcane_qy_ok, arcane_recast_ok, arcane_reflect_ok])

	# 18. R1 返修回归（P1-3）：真实伤害道具「斩仙飞剑」(Items 393) 不叠龙人；真实治疗道具「威德舍利」(Items 392) 不触发玄女驱散与神赐
	_wear(ra, [[220, 3]])
	XTianqiSuits.sig_debug_state(r1_lg).dragon.erase(ra)
	ra.param_mark_dirty()
	ra.param_refresh()
	var item_sword := XDB.rec("Items", 393)
	r1_lg.state.gain_item(393, 2)
	re.hp = re.mhp
	var dr_stat_b := int(XTianqiSuits.sig_stats(r1_lg).get("dragon_stacks", 0))
	r1_lg.act(ra, item_sword, re)
	var item_sword_dmg_ok := re.hp < re.mhp
	var dragon_item_blocked: bool = not (XTianqiSuits.sig_debug_state(r1_lg).dragon as Dictionary).has(ra) and int(XTianqiSuits.sig_stats(r1_lg).get("dragon_stacks", 0)) == dr_stat_b
	_wear(ra, [[181, 5]])
	XTianqiSuits.sig_debug_state(r1_lg).xuannv_bless.erase(rally)
	var item_heal := XDB.rec("Items", 392)
	r1_lg.state.gain_item(392, 2)
	rally.recover_all()
	rally.hp = maxf(1.0, rally.mhp * 0.5)
	rally.add_state(83)  # 命之诅咒
	var had_curse_83 := rally.state_ids.has(83)
	var cri_before_item := r1_lg.item_cri_raw(rally, sk_crit_phys, re)
	r1_lg.act(ra, item_heal, rally)
	var item_heal_ok := rally.hp > rally.mhp * 0.5
	var xuannv_item_blocked: bool = had_curse_83 and rally.state_ids.has(83) \
		and not (XTianqiSuits.sig_debug_state(r1_lg).xuannv_bless as Dictionary).has(rally) \
		and _near(r1_lg.item_cri_raw(rally, sk_crit_phys, re), cri_before_item, 0.005)
	rally.remove_state(83)
	_check("r1_p1_3_items_excluded",
		XBattleLogic.is_item(item_sword) and XBattleLogic.is_item(item_heal)
		and item_sword_dmg_ok and dragon_item_blocked and item_heal_ok and xuannv_item_blocked,
		[item_sword_dmg_ok, dragon_item_blocked, item_heal_ok, xuannv_item_blocked, rally.state_ids.has(83)])

	# 19. R1 返修回归（P1-4）：0 MP 放 25% 当前 MP 耗蓝元素法术、或经免耗实际扣蓝为 0 时，秘术 4 件绝不触发 3% 回魔
	_wear(ra, [[6, 4]])
	ra.recover_all()
	var sk_pct_elem := {"id": 99953, "name": "测试25%当前MP火法", "scope": 1, "hitType": 2, "stypeId": 2,
		"mpCost": 0, "mpCostCurrentRate": 0.25, "tpCost": 0, "note": "", "successRate": 100, "effects": [], "repeats": 1,
		"damage": {"type": 1, "elementId": 2, "critical": false, "variance": 0, "formula": "100",
			"formulaProgram": {"version": 1, "status": "pure", "capabilities": [], "locals": [],
				"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 100.0}}], "result": "completion"}}}
	ra.mp = 0.0
	re.hp = re.mhp
	var ms_hits_0 := int(XTianqiSuits.sig_stats(r1_lg).get("mishu_mp_hits", 0))
	r1_lg.act(ra, sk_pct_elem, re)
	var zero_mp_no_regen := _near(ra.mp, 0.0, 0.5) and int(XTianqiSuits.sig_stats(r1_lg).get("mishu_mp_hits", 0)) == ms_hits_0
	# 减耗后实际支付 MP == 0（经真实号卷六号第 1 回合免耗）→ 也不触发回魔
	ra.mp = 500.0
	re.hp = re.mhp
	var tr_saved := XTianqiTrumpet.ENABLED
	var tr_owned_saved = r1_lg.state.tq_trumpets.duplicate() if r1_lg.state.get("tq_trumpets") is Array else null
	var free_zero_ok := true
	# 通用无依赖方式：给临时装备加 100% mcr=0 特性（trait code 23, dataId 4, value 0.0）让实际扣蓝精确为 0
	var zero_mcr_eq := _piece(6, 70, 3)
	zero_mcr_eq["traits"] = [{"code": 23, "dataId": 4, "value": 0.0}]
	_wear_raw(ra, [zero_mcr_eq, _piece(6, 70, 4), _piece(6, 70, 5), _piece(6, 70, 6)])
	ra.mp = 500.0
	var cost_zero_check := r1_lg.skill_cost(ra, sk_pure_fire)
	r1_lg.act(ra, sk_pure_fire, re)
	free_zero_ok = int(cost_zero_check.mp) == 0 and _near(ra.mp, 500.0, 0.5) and int(XTianqiSuits.sig_stats(r1_lg).get("mishu_mp_hits", 0)) == ms_hits_0
	# 恢复正常 4 件秘术、实付 MP > 0 的对比正例
	_wear(ra, [[6, 4]])
	ra.mp = 500.0
	re.hp = re.mhp
	r1_lg.act(ra, sk_pure_fire, re)
	var pos_mp_regen := int(XTianqiSuits.sig_stats(r1_lg).get("mishu_mp_hits", 0)) == ms_hits_0 + 1 and _near(ra.mp, 500.0 - 85.0 + floorf(float(ra.mmp) * 0.03), 2.0)
	_check("r1_p1_4_mishu_zero_actual_mp",
		zero_mp_no_regen and free_zero_ok and pos_mp_regen,
		[zero_mp_no_regen, free_zero_ok, pos_mp_regen, cost_zero_check, ra.mp, tr_saved, tr_owned_saved])

	# 20. R1 返修回归（P2-3）：剑来（#160）剑类物理技能伤 +6% 必须校验伤害模式为 physical，magical 模式剑招不误吃 +6%
	_wear_raw(ra, [w_ganjiang, a_moye])
	var sk_sword_mag := {"id": 99954, "name": "测试魔法剑招", "scope": 1, "hitType": 2, "stypeId": 2,
		"requiredWtypeId1": 2, "requiredWtypeId2": 0, "mpCost": 0, "tpCost": 0, "note": "", "successRate": 100, "effects": [],
		"damage": {"type": 1, "elementId": 1, "critical": false, "variance": 0, "formula": "10000"}}
	var sk_sword_phys := {"id": 99955, "name": "测试物理剑招", "scope": 1, "hitType": 1, "stypeId": 1,
		"requiredWtypeId1": 2, "requiredWtypeId2": 0, "mpCost": 0, "tpCost": 0, "note": "", "successRate": 100, "effects": [],
		"damage": {"type": 1, "elementId": 1, "critical": false, "variance": 0, "formula": "10000"}}
	var m_mag_direct := XTianqiSuits.attack_mult(ra, re, 1, sk_sword_mag, {"tianqi_logic": r1_lg})
	var m_mag_calc := float(_calc(ra, re, sk_sword_mag, r1_lg).breakdown.row.get("suit", 1.0))
	var m_phys_calc := float(_calc(ra, re, sk_sword_phys, r1_lg).breakdown.row.get("suit", 1.0))
	var m_3574_calc := float(_calc(ra, re, sk_3574, r1_lg).breakdown.row.get("suit", 1.0))
	var m_override_mag := float(XDamage.calculate(sk_sword_phys, ra, re, {"critical": false, "variance": false, "rawValue": 10000.0, "mode": "magical", "tianqi_logic": r1_lg}).breakdown.row.get("suit", 1.0))
	_check("r1_p2_3_jianlai_magical_mode_excluded",
		_near(m_mag_direct, 1.0) and _near(m_mag_calc, 1.0) and _near(m_override_mag, 1.0)
		and _near(m_phys_calc, 1.06) and _near(m_3574_calc, 1.06),
		[m_mag_direct, m_mag_calc, m_override_mag, m_phys_calc, m_3574_calc])

	# 21. R2 返修回归（P1-2 四骑士机制追加段与主技能区分）：
	# ① 反例：死亡骑士·勇者本体战经正式 act 施放红宝石触发追加普攻（follow），打蓝染 3 件＋蚩尤 6 件佩戴者 → 有真实 HP 伤，但蓝染计数 0、代扣 MP 0、蚩尤反伤 0；
	# ② 正例：同一死亡骑士经正式 act 施放主伤害技能「现在一切结束了」（finale）→ 蓝染正常代伤（计数增加、MP 实扣、账本 > 0）；
	# ③ 同动作分离：同一死亡骑士经正式 act 施放 1 段「神圣剑」（holy_sword，主伤 + follow 追加普攻）→ 仅主伤段触发蓝染（+1 而非 +2）。
	var hm_w := _ids()
	var hm_lineup := [hm_w[0], hm_w[1], hm_w[2], hm_w[3], hm_w[4]]
	var hm_s := XTianqi.start_new_game(3, "jianxian", hm_lineup)
	XTianqi.take_pending()
	for id in hm_lineup:
		XTianqi._joining = true
		hm_s.add_actor(int(id))
		XTianqi._joining = false
	hm_s.map_id = 4
	XState.current = hm_s
	for id in hm_lineup:
		var ha := hm_s.actor(int(id))
		ha.level = 70
		ha.add_param(0, 20000000.0)
		ha.add_param(3, 10000.0)
		ha.add_param(5, 10000.0)
		_wear(ha, [[200, 3], [187, 6]])
		ha.recover_all()
	XTianqiHorsemen.prepare("death", hm_s)
	var hm_lg := XBattleLogic.new()
	hm_lg.setup(0, hm_s)
	var kn: XEnemy = hm_lg.enemies[0]
	var kn_hp0 := kn.hp
	for ha in hm_lg.actors:
		ha.hp = ha.mhp
		ha.mp = 500.0
		ha.shield = 0.0
	# ① 反例：勇者正式 act 放红宝石（只加攻并触发 _follow_up 追加普攻）
	var sk_hm_red := XTianqiHorsemen._skill("red", "红宝石", 11, 0, 0.0, false)
	var red_logs := hm_lg.act(kn, sk_hm_red, null)
	var follow_hits := red_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "follow")
	var follow_hit_hp := float(follow_hits[0].get("hp", 0.0)) if not follow_hits.is_empty() else 0.0
	var follow_all_mp_500 := true
	for ha in hm_lg.actors:
		if not _near(ha.mp, 500.0, 0.5):
			follow_all_mp_500 = false
	var st_after_red := XTianqiSuits.sig_stats(hm_lg)
	var red_follow_blocked := follow_hits.size() == 1 and follow_hit_hp > 0.0 and follow_all_mp_500 \
		and int(st_after_red.get("aizen_triggers", 0)) == 0 \
		and _near(float(st_after_red.get("aizen_mp_paid", 0.0)), 0.0, 0.5) \
		and int(st_after_red.get("chiyou_reflect_hits", 0)) == 0 \
		and _near(kn.hp, kn_hp0, 0.5)
	# ② 正例：勇者正式 act 放主伤害技能「现在一切结束了」（finale，全体物理主伤）→ 蓝染代伤且不死蚩尤 6 件逐人触发反伤
	for ha in hm_lg.actors:
		ha.hp = ha.mhp
		ha.mp = 500.0
		ha.shield = 0.0
	kn.shield = 0.0
	var kn_hp_before_fin := kn.hp
	var k_death := XTianqiHorsemen.knight("death")
	var sk_hm_finale := XTianqiHorsemen._skill("finale", "现在一切结束了", 2, 1, float(k_death.finale.coef), false, int(k_death.finale.get("element", 0)))
	var fin_logs := hm_lg.act(kn, sk_hm_finale, null)
	var fin_hits := fin_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "finale")
	var st_after_fin := XTianqiSuits.sig_stats(hm_lg)
	var fin_aizen_cnt := int(st_after_fin.get("aizen_triggers", 0))
	var fin_aizen_paid := float(st_after_fin.get("aizen_mp_paid", 0.0))
	var fin_chiyou_cnt := int(st_after_fin.get("chiyou_reflect_hits", 0))
	var fin_chiyou_dmg := float(st_after_fin.get("chiyou_reflect_dmg", 0.0))
	var fin_exp_ref_sum := 0.0
	var fin_each_ref_ok := true
	for fh in fin_hits:
		var ft: XActor = fh.get("target")
		var fhp := float(fh.get("hp", 0.0))
		var exp_fref := minf(floorf(fhp * 0.30), floorf(float(ft.mhp) * 0.15))
		fin_exp_ref_sum += exp_fref
		if exp_fref <= 0.0 or not _near(float(fh.get("chiyou_reflect", 0.0)), exp_fref, 0.5):
			fin_each_ref_ok = false
	var fin_all_mp_spent := true
	for ha in hm_lg.actors:
		if ha.mp >= 500.0:
			fin_all_mp_spent = false
	var main_skill_aizen_ok := fin_hits.size() == hm_lg.actors.size() and fin_aizen_cnt == hm_lg.actors.size() and fin_aizen_paid > 0.0 and fin_all_mp_spent \
		and fin_chiyou_cnt == hm_lg.actors.size() and fin_each_ref_ok and _near(fin_chiyou_dmg, fin_exp_ref_sum, 0.5) and _near(kn_hp_before_fin - kn.hp, fin_exp_ref_sum, 0.5)
	# ③ 同动作分离：勇者正式 act 放 1 段「神圣剑」（holy_sword，主伤 1 段 + _follow_up 追加 1 段）→ 蓝染与蚩尤仅因主伤段各触发 +1，不为追加普攻触发
	for ha in hm_lg.actors:
		ha.hp = ha.mhp
		ha.mp = 500.0
		ha.shield = 0.0
	kn.shield = 0.0
	var kn_hp_before_sw := kn.hp
	var hm_target: XActor = hm_lg.actors[0]
	var sk_hm_sword := XTianqiHorsemen._skill("holy_sword", "神圣剑", 1, 1, float(k_death.holy_sword.coef), false, int(k_death.holy_sword.get("element", 0)))
	var sw_logs := hm_lg.act(kn, sk_hm_sword, hm_target)
	var sw_main_hits := sw_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "holy_sword")
	var sw_follow_hits := sw_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "follow")
	var st_after_sw := XTianqiSuits.sig_stats(hm_lg)
	var sw_aizen_delta := int(st_after_sw.get("aizen_triggers", 0)) - fin_aizen_cnt
	var sw_chiyou_delta := int(st_after_sw.get("chiyou_reflect_hits", 0)) - fin_chiyou_cnt
	var sw_chiyou_dmg_delta := float(st_after_sw.get("chiyou_reflect_dmg", 0.0)) - fin_chiyou_dmg
	var sw_main_hp := float(sw_main_hits[0].get("hp", 0.0)) if not sw_main_hits.is_empty() else 0.0
	var sw_exp_ref := minf(floorf(sw_main_hp * 0.30), floorf(float(hm_target.mhp) * 0.15))
	var sw_main_only_ok := sw_main_hits.size() == 1 and sw_main_hp > 0.0 \
		and sw_follow_hits.size() == 1 and float(sw_follow_hits[0].get("hp", 0.0)) > 0.0 \
		and sw_aizen_delta == 1 and hm_target.mp < 500.0 \
		and sw_chiyou_delta == 1 and sw_exp_ref > 0.0 \
		and _near(float(sw_main_hits[0].get("chiyou_reflect", 0.0)), sw_exp_ref, 0.5) \
		and _near(float(sw_follow_hits[0].get("chiyou_reflect", 0.0)), 0.0, 0.5) \
		and _near(sw_chiyou_dmg_delta, sw_exp_ref, 0.5) \
		and _near(kn_hp_before_sw - kn.hp, sw_exp_ref, 0.5)
	_check("r2_p1_2_horseman_follow_vs_main",
		red_follow_blocked and main_skill_aizen_ok and sw_main_only_ok,
		[red_follow_blocked, follow_hit_hp, follow_all_mp_500, st_after_red, main_skill_aizen_ok, fin_aizen_cnt, fin_chiyou_cnt, fin_exp_ref_sum, sw_main_only_ok, sw_aizen_delta, sw_chiyou_delta, sw_exp_ref, sw_chiyou_dmg_delta])

	# 22. R3 返修回归（P1-2 骑士主伤蚩尤反伤专项：每回合最多 3 次、单次 ≤15% 最大生命、以及红宝石追加普攻对纯蚩尤佩戴者反伤为 0）：
	for ha in hm_lg.actors:
		_wear(ha, [[187, 6]])
		ha.recover_all()
		ha.shield = 0.0
	kn.shield = 0.0
	hm_lg.turn += 1
	var cy_hits_0 := int(XTianqiSuits.sig_stats(hm_lg).get("chiyou_reflect_hits", 0))
	var kn_hp_r3_red := kn.hp
	var r3_red_logs := hm_lg.act(kn, sk_hm_red, null)
	var r3_red_follow := r3_red_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "follow")
	var r3_red_zero := r3_red_follow.size() == 1 and float(r3_red_follow[0].get("hp", 0.0)) > 0.0 \
		and _near(float(r3_red_follow[0].get("chiyou_reflect", 0.0)), 0.0, 0.5) \
		and int(XTianqiSuits.sig_stats(hm_lg).get("chiyou_reflect_hits", 0)) == cy_hits_0 \
		and _near(kn.hp, kn_hp_r3_red, 0.5)
	# 4 段神圣剑（+1 段 follow）同回合打同一不死蚩尤 6 件佩戴者 → 仅前 3 段主伤触发反伤，第 4 段受每回合 3 次上限拦下，follow 亦为 0
	hm_lg.turn += 1
	var cy_hits_1 := int(XTianqiSuits.sig_stats(hm_lg).get("chiyou_reflect_hits", 0))
	var kn_hp_r3_sw4 := kn.hp
	var sk_hm_sword4 := XTianqiHorsemen._skill("holy_sword", "神圣剑", 1, 4, float(k_death.holy_sword.coef), false, int(k_death.holy_sword.get("element", 0)))
	var sw4_logs := hm_lg.act(kn, sk_hm_sword4, hm_target)
	var sw4_main := sw4_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "holy_sword")
	var sw4_follow := sw4_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "follow")
	var sw4_exp_sum := 0.0
	var sw4_each_ok := sw4_main.size() == 4 and sw4_follow.size() == 1
	if sw4_each_ok:
		for idx in range(4):
			var hh: Dictionary = sw4_main[idx]
			var hhp := float(hh.get("hp", 0.0))
			var exp_r := minf(floorf(hhp * 0.30), floorf(float(hm_target.mhp) * 0.15)) if idx < 3 else 0.0
			sw4_exp_sum += exp_r
			if (idx < 3 and exp_r <= 0.0) or not _near(float(hh.get("chiyou_reflect", 0.0)), exp_r, 0.5):
				sw4_each_ok = false
		if not _near(float(sw4_follow[0].get("chiyou_reflect", 0.0)), 0.0, 0.5):
			sw4_each_ok = false
	var sw4_turn_cap_ok := sw4_each_ok \
		and int(XTianqiSuits.sig_stats(hm_lg).get("chiyou_reflect_hits", 0)) - cy_hits_1 == 3 \
		and _near(kn_hp_r3_sw4 - kn.hp, sw4_exp_sum, 0.5)
	# 单次上限 ≤ 自身最大生命 15%：调低目标最大生命使 30% 净伤 > 15% MHP，验证神圣剑主伤反伤精确被夹在 15% MHP
	hm_lg.turn += 1
	var cap_actor: XActor = hm_lg.actors[1]
	cap_actor.add_param(0, -20000000.0)
	cap_actor.recover_all()
	cap_actor.shield = 0.0
	var cap_mhp := float(cap_actor.mhp)
	var cap_15 := floorf(cap_mhp * 0.15)
	var kn_hp_r3_cap := kn.hp
	var cy_hits_2 := int(XTianqiSuits.sig_stats(hm_lg).get("chiyou_reflect_hits", 0))
	var sw_cap_logs := hm_lg.act(kn, sk_hm_sword, cap_actor)
	var sw_cap_main := sw_cap_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "holy_sword")
	var sw_cap_hp := float(sw_cap_main[0].get("hp", 0.0)) if not sw_cap_main.is_empty() else 0.0
	var sw_cap_ok := sw_cap_main.size() == 1 and floorf(sw_cap_hp * 0.30) > cap_15 and cap_15 > 0.0 \
		and _near(float(sw_cap_main[0].get("chiyou_reflect", 0.0)), cap_15, 0.5) \
		and int(XTianqiSuits.sig_stats(hm_lg).get("chiyou_reflect_hits", 0)) - cy_hits_2 == 1 \
		and _near(kn_hp_r3_cap - kn.hp, cap_15, 0.5)
	hm_lg.end_battle(0)
	XState.current = lg.state
	_check("r3_p1_2_horseman_chiyou_reflect",
		r3_red_zero and sw4_turn_cap_ok and sw_cap_ok,
		[r3_red_zero, sw4_turn_cap_ok, sw4_exp_sum, sw_cap_ok, cap_mhp, cap_15, sw_cap_hp, kn_hp_r3_cap - kn.hp])

	# 23. R4 返修回归（P1-2 蚩尤反伤按实际净 HP 损失结算，不把残血溢出伤害算进反伤；同时保留显示伤害口径不变）：
	# ① 四骑士主伤残血溢出：勇者正式 act 放 1 段神圣剑打仅剩 10 HP、无盾的不死蚩尤 6 件佩戴者 → 展示伤 > 1000 不变，但反伤精确为 floor(10 * 30%) = 3；
	# ② 普通直伤残血溢出对照：普通敌人正式 act 放高伤直击打仅剩 10 HP、无盾的不死蚩尤 6 件佩戴者 → 展示伤 > 1000 不变，反伤同样精确为 3。
	var r4_s := XTianqi.start_new_game(3, "jianxian", hm_lineup)
	XTianqi.take_pending()
	for id in hm_lineup:
		XTianqi._joining = true
		r4_s.add_actor(int(id))
		XTianqi._joining = false
	r4_s.map_id = 4
	XState.current = r4_s
	for id in hm_lineup:
		var ha := r4_s.actor(int(id))
		ha.level = 70
		ha.add_param(0, 20000000.0)
		ha.add_param(3, 10000.0)
		ha.add_param(5, 10000.0)
		_wear(ha, [[187, 6]])
		ha.recover_all()
	XTianqiHorsemen.prepare("death", r4_s)
	var r4_hm_lg := XBattleLogic.new()
	r4_hm_lg.setup(0, r4_s)
	var r4_kn: XEnemy = r4_hm_lg.enemies[0]
	var r4_low: XActor = r4_hm_lg.actors[0]
	r4_low.recover_all()
	r4_low.shield = 0.0
	r4_low.hp = 10.0
	r4_kn.shield = 0.0
	var r4_kn_hp0 := r4_kn.hp
	var r4_hm_logs := r4_hm_lg.act(r4_kn, sk_hm_sword, r4_low)
	var r4_hm_main := r4_hm_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "holy_sword")
	var r4_hm_shown := float(r4_hm_main[0].get("hp", 0.0)) if not r4_hm_main.is_empty() else 0.0
	var r4_hm_loss := float(r4_hm_main[0].get("hp_loss", -1.0)) if not r4_hm_main.is_empty() else -1.0
	var r4_hm_ref := float(r4_hm_main[0].get("chiyou_reflect", -1.0)) if not r4_hm_main.is_empty() else -1.0
	var r4_hm_st := XTianqiSuits.sig_stats(r4_hm_lg)
	var r4_hm_ok := r4_hm_main.size() == 1 and r4_low.is_dead() and _near(r4_low.hp, 0.0, 0.5) \
		and r4_hm_shown > 1000.0 and _near(float((r4_hm_main[0].get("shown", {}) as Dictionary).get("hp", 0.0)), r4_hm_shown, 0.5) \
		and _near(r4_hm_loss, 10.0, 0.5) \
		and _near(r4_hm_ref, 3.0, 0.5) \
		and _near(r4_kn_hp0 - r4_kn.hp, 3.0, 0.5) \
		and int(r4_hm_st.get("chiyou_reflect_hits", 0)) == 1 \
		and _near(float(r4_hm_st.get("chiyou_reflect_dmg", 0.0)), 3.0, 0.5)
	r4_hm_lg.end_battle(0)
	XState.current = r1_lg.state
	# 普通直伤残血溢出对照
	_wear(ra, [[187, 6]])
	ra.add_param(0, 1000000.0)
	ra.recover_all()
	ra.shield = 0.0
	ra.hp = 10.0
	re.recover_all()
	re.shield = 0.0
	re.add_param(0, 100000.0)
	re.param_refresh()
	re.hp = re.mhp
	var r4_re_hp0 := re.hp
	r1_lg.turn += 1
	var sk_norm_overkill := {"id": 99956, "name": "测试普通溢出直伤", "scope": 1, "hitType": 0, "stypeId": 1,
		"mpCost": 0, "tpCost": 0, "note": "", "successRate": 100, "effects": [], "repeats": 1,
		"damage": {"type": 1, "elementId": 1, "critical": false, "variance": 0, "formula": "20000",
			"formulaProgram": {"version": 1, "status": "pure", "capabilities": [], "locals": [],
				"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": 20000.0}}], "result": "completion"}}}
	var r4_norm_logs := r1_lg.act(re, sk_norm_overkill, ra)
	var r4_norm_hits := r4_norm_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit")
	var r4_norm_shown := float(r4_norm_hits[0].get("hp", 0.0)) if not r4_norm_hits.is_empty() else 0.0
	var r4_norm_loss := float(r4_norm_hits[0].get("hp_loss", -1.0)) if not r4_norm_hits.is_empty() else -1.0
	var r4_norm_ref := float(r4_norm_hits[0].get("chiyou_reflect", -1.0)) if not r4_norm_hits.is_empty() else -1.0
	var r4_norm_ok := r4_norm_hits.size() == 1 and ra.is_dead() and _near(ra.hp, 0.0, 0.5) \
		and r4_norm_shown > 1000.0 \
		and _near(r4_norm_loss, 10.0, 0.5) \
		and _near(r4_norm_ref, 3.0, 0.5) \
		and _near(r4_re_hp0 - re.hp, 3.0, 0.5)
	ra.add_param(0, -1000000.0)
	ra.recover_all()
	_check("r4_p1_2_chiyou_net_hp_loss_no_overflow",
		r4_hm_ok and r4_norm_ok,
		[r4_hm_ok, r4_hm_shown, r4_hm_loss, r4_hm_ref, r4_kn_hp0 - r4_kn.hp, r4_norm_ok, r4_norm_shown, r4_norm_loss, r4_norm_ref, r4_re_hp0 - re.hp])

	# 24. R4 返修回归（P1-5 四骑士被反伤击倒后立刻中止后续多段、多目标与追加普攻，不把胜局打成全灭）：
	# ① 勇者剩 1 HP 对仅存 1 名穿不死蚩尤 6 件（30,000 HP）的角色施放 1 段神圣剑（带 follow 追加普攻）→ 主伤反伤击倒勇者后不打 follow，角色存活，is_won()=true 且 is_lost()=false；
	# ② 同动作 4 段神圣剑（带 follow）首段被反伤击倒后立刻停手 → 仅 1 条 holy_sword 命中、0 条 follow 命中；
	# ③ 同动作多目标「现在一切结束了」（finale）首目标被反伤击倒后立刻停手 → 仅 1 条 finale 命中、其余队友满血未受击。
	XState.current = r4_s
	for id in hm_lineup:
		var ha := r4_s.actor(int(id))
		_wear(ha, [[187, 6]])
		ha.recover_all()
		ha.shield = 0.0
	XTianqiHorsemen.prepare("death", r4_s)
	var p5a_lg := XBattleLogic.new()
	p5a_lg.setup(0, r4_s)
	var p5a_kn: XEnemy = p5a_lg.enemies[0]
	var p5a_sole: XActor = p5a_lg.actors[0]
	for idx in range(1, p5a_lg.actors.size()):
		var dead_a: XActor = p5a_lg.actors[idx]
		dead_a.hp = 0.0
		dead_a.refresh_resources()
		p5a_lg._die(dead_a)
	p5a_sole.recover_all()
	p5a_sole.shield = 0.0
	p5a_sole.hp = 30000.0
	p5a_kn.shield = 0.0
	p5a_kn.hp = 1.0
	var p5a_logs := p5a_lg.act(p5a_kn, sk_hm_sword, p5a_sole)
	var p5a_main := p5a_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "holy_sword")
	var p5a_follow := p5a_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "follow")
	var p5a_dmg := float(p5a_main[0].get("hp", 0.0)) if not p5a_main.is_empty() else 0.0
	var p5a_hp_after := p5a_sole.hp
	var p5a_won := p5a_lg.is_won()
	var p5a_lost := p5a_lg.is_lost()
	var p5a_ok := p5a_main.size() == 1 and p5a_dmg > 10000.0 and p5a_dmg < 30000.0 \
		and bool(p5a_main[0].get("user_died", false)) and float(p5a_main[0].get("chiyou_reflect", 0.0)) > 0.0 \
		and p5a_follow.is_empty() \
		and p5a_kn.is_dead() and _near(p5a_kn.hp, 0.0, 0.5) \
		and p5a_sole.is_alive() and _near(p5a_hp_after, 30000.0 - p5a_dmg, 0.5) \
		and p5a_won and not p5a_lost
	p5a_lg.end_battle(0)

	# ② 同动作 4 段神圣剑首段被反伤击倒后立刻停手
	for id in hm_lineup:
		var ha := r4_s.actor(int(id))
		ha.recover_all()
		ha.shield = 0.0
	XTianqiHorsemen.prepare("death", r4_s)
	var p5b_lg := XBattleLogic.new()
	p5b_lg.setup(0, r4_s)
	var p5b_kn: XEnemy = p5b_lg.enemies[0]
	var p5b_t: XActor = p5b_lg.actors[0]
	p5b_t.recover_all()
	p5b_t.shield = 0.0
	p5b_kn.shield = 0.0
	p5b_kn.hp = 1.0
	var p5b_logs := p5b_lg.act(p5b_kn, sk_hm_sword4, p5b_t)
	var p5b_main := p5b_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "holy_sword")
	var p5b_follow := p5b_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "follow")
	var p5b_dmg := float(p5b_main[0].get("hp", 0.0)) if not p5b_main.is_empty() else 0.0
	var p5b_ok := p5b_main.size() == 1 and p5b_follow.is_empty() and p5b_kn.is_dead() \
		and _near(p5b_t.mhp - p5b_t.hp, p5b_dmg, 0.5) \
		and p5b_lg.is_won() and not p5b_lg.is_lost()
	p5b_lg.end_battle(0)

	# ③ 同动作多目标 finale 首目标被反伤击倒后立刻停手，不打后续队友
	for id in hm_lineup:
		var ha := r4_s.actor(int(id))
		ha.recover_all()
		ha.shield = 0.0
	XTianqiHorsemen.prepare("death", r4_s)
	var p5c_lg := XBattleLogic.new()
	p5c_lg.setup(0, r4_s)
	var p5c_kn: XEnemy = p5c_lg.enemies[0]
	p5c_kn.shield = 0.0
	p5c_kn.hp = 1.0
	var p5c_logs := p5c_lg.act(p5c_kn, sk_hm_finale, null)
	var p5c_hits := p5c_logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == "finale")
	var p5c_others_full := true
	for idx in range(1, p5c_lg.actors.size()):
		if not _near(p5c_lg.actors[idx].hp, p5c_lg.actors[idx].mhp, 0.5):
			p5c_others_full = false
	var p5c_ok := p5c_hits.size() == 1 and p5c_others_full and p5c_kn.is_dead() \
		and p5c_lg.is_won() and not p5c_lg.is_lost()
	p5c_lg.end_battle(0)
	XState.current = lg.state
	_check("r4_p1_5_horseman_stop_on_reflect_ko",
		p5a_ok and p5b_ok and p5c_ok,
		[p5a_ok, p5a_main.size(), p5a_follow.size(), p5a_dmg, p5a_hp_after, p5a_won, p5a_lost, p5b_ok, p5b_main.size(), p5b_follow.size(), p5c_ok, p5c_hits.size(), p5c_others_full])

	# 25. R5 返修回归（P1-6／P2-6 蚩尤反伤走首领锁血路径；P2-5 骑士停扣血后不给未受击者挂标记）
	_r5_regressions(hm_lineup, sk_hm_sword)
	XState.current = lg.state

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

	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _r5_state(lineup: Array) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	for id in lineup:
		var ha := s.actor(int(id))
		ha.level = 70
		ha.add_param(0, 20000000.0)
		ha.add_param(3, 10000.0)
		ha.add_param(5, 10000.0)
		_wear(ha, [[187, 6]])
		ha.recover_all()
		ha.shield = 0.0
	return s


func _r5_hm(s: XState, line: String, mode := "body") -> XBattleLogic:
	XTianqiHorsemen.prepare(line, s, mode)
	var lg := XBattleLogic.new()
	lg.setup(0, s)
	for a in lg.actors:
		a.recover_all()
		a.shield = 0.0
	return lg


func _r5_hits(logs: Array, kind := "") -> Array:
	return logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" \
		and (kind == "" or str((x.get("skill", {}) as Dictionary).get("tianqi_horseman", "")) == kind))


func _r5_regressions(lineup: Array, sk_sword: Dictionary) -> void:
	var s := _r5_state(lineup)
	var sk_lit := func(v: float) -> Dictionary:
		return {"id": 99957, "name": "测试R5直伤", "scope": 1, "hitType": 0, "stypeId": 1,
			"mpCost": 0, "tpCost": 0, "note": "", "successRate": 100, "effects": [], "repeats": 1,
			"damage": {"type": 1, "elementId": 1, "critical": false, "variance": 0, "formula": str(v),
				"formulaProgram": {"version": 1, "status": "pure", "capabilities": [], "locals": [],
					"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": v}}], "result": "completion"}}}

	# ── P1-6 ①：天外裂生存战（死亡线）勇者 1 HP 神圣剑打蚩尤 6 件佩戴者 → 计划反伤 > 0，但锁血后 0，勇者仍 1 HP、不判胜、未 survived；
	#    再给勇者 50 HP 打一次 → 只扣到 1 HP（锁后 = 49）。
	var sv_lg := _r5_hm(s, "death", "survival")
	var sv_f := XTianqiHorsemen.fight(sv_lg)
	var sv_kn: XEnemy = sv_f.knight
	var sv_t: XActor = sv_lg.actors[0]
	sv_kn.shield = 0.0
	sv_kn.hp = 1.0
	var sv_logs := sv_lg.act(sv_kn, sk_sword, sv_t)
	var sv_main := _r5_hits(sv_logs, "holy_sword")
	var sv_h: Dictionary = sv_main[0] if not sv_main.is_empty() else {}
	var sv_ok1 := str(sv_f.mode) == "survival" and sv_main.size() == 1 \
		and float(sv_h.get("chiyou_reflect_planned", 0.0)) > 0.0 \
		and _near(float(sv_h.get("chiyou_reflect", -1.0)), 0.0, 0.5) \
		and _near(float(sv_h.get("chiyou_reflect_loss", -1.0)), 0.0, 0.5) \
		and not bool(sv_h.get("user_died", false)) \
		and sv_kn.is_alive() and _near(sv_kn.hp, 1.0, 0.01) \
		and not sv_lg.is_won() and not sv_lg.is_lost() and not bool(sv_f.survived)
	sv_lg.turn += 1
	sv_kn.hp = 50.0
	var sv_logs2 := sv_lg.act(sv_kn, sk_sword, sv_t)
	var sv_main2 := _r5_hits(sv_logs2, "holy_sword")
	var sv_h2: Dictionary = sv_main2[0] if not sv_main2.is_empty() else {}
	var sv_ok2 := sv_main2.size() == 1 and float(sv_h2.get("chiyou_reflect_planned", 0.0)) > 49.0 \
		and _near(float(sv_h2.get("chiyou_reflect", -1.0)), 49.0, 0.5) \
		and _near(float(sv_h2.get("chiyou_reflect_loss", -1.0)), 49.0, 0.5) \
		and sv_kn.is_alive() and _near(sv_kn.hp, 1.0, 0.01) and not sv_lg.is_won()
	sv_lg.end_battle(0)
	_check("r5_p1_6_chiyou_reflect_survival_lock",
		sv_ok1 and sv_ok2,
		[sv_ok1, sv_main.size(), sv_h.get("chiyou_reflect_planned"), sv_h.get("chiyou_reflect"), sv_kn.hp, sv_lg.is_won(), sv_f.get("survived"),
			sv_ok2, sv_h2.get("chiyou_reflect_planned"), sv_h2.get("chiyou_reflect"), sv_h2.get("chiyou_reflect_loss")])

	# ── P1-6 ②：七首之龙段底锁开着，龙在第一段底上方 1 HP 普攻蚩尤佩戴者 → 计划反伤 > 1，锁后 1，龙停在段底（不多掉）。
	XState.current = s
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = "war"
	XTianqiWarLine.progress(s)["stage"] = XTianqiWarLine.STAGE_DONE
	XTianqiQiyin.set_current("")
	XTianqiQiyin.rng_override = XRandomStream.create("0123012301230123", "qiyin")
	XTianqiQiyinDragonRun.rng_override = XRandomStream.create("3210321032103210", "qiyin_dragon")
	XTianqiQiyinDragonRun.prepare("jianxian")
	var dr_lg := XBattleLogic.new()
	dr_lg.setup(int(XTianqiQiyinDragonRun.fight_info().troop), s)
	var dr := XTianqiQiyinDragonRun.dragon(dr_lg)
	var dr_ok := false
	var dr_detail := []
	if dr != null:
		var floors: Array = XTianqiQiyinDragonRun.fight(dr_lg).floors
		var floor0 := float(floors[0])
		var lock_on := bool(XTianqiQiyinDragonRun.fight_info().get("segment_lock", true))
		dr.shield = 0.0
		dr.hp = floor0 + 1.0
		var dr_t: XActor = dr_lg.actors[0]
		dr_t.recover_all()
		dr_t.shield = 0.0
		var dr_logs := dr_lg.act(dr, XDB.rec("Skills", 1), dr_t)  # 龙的普通攻击（小o R4 探针同口径）
		var dr_hits := _r5_hits(dr_logs).filter(func(x): return is_same(x.get("target"), dr_t) or is_same(x.get("hit_target"), dr_t))
		var dr_h: Dictionary = dr_hits[0] if not dr_hits.is_empty() else {}
		dr_ok = lock_on and dr_hits.size() >= 1 and float(dr_h.get("hp_loss", dr_h.get("hp", 0.0))) > 0.0 \
			and float(dr_h.get("chiyou_reflect_planned", 0.0)) > 1.0 \
			and _near(float(dr_h.get("chiyou_reflect", -1.0)), 1.0, 0.01) \
			and _near(dr.hp, floor0, 0.01) and dr.is_alive()
		dr_detail = [lock_on, dr_hits.size(), dr_h.get("hp"), dr_h.get("hp_loss"), dr_h.get("chiyou_reflect_planned"), dr_h.get("chiyou_reflect"), dr.hp, floor0]
		dr_lg.end_battle(0)
	_check("r5_p1_6_chiyou_reflect_dragon_segment_lock", dr_ok, dr_detail)
	XTianqiQiyin.rng_override = null
	XTianqiQiyinDragonRun.rng_override = null

	# ── P2-6：混子（瘟疫线本体）盾累计差 1 点碎；混子普攻只剩 1,000 HP 的蚩尤佩戴者 → 实扣反伤 300 记进碎盾累计，当回合碎盾。
	XState.current = s
	var pl_lg := _r5_hm(s, "plague")
	var pl_f := XTianqiHorsemen.fight(pl_lg)
	var pl_kn: XEnemy = pl_f.knight
	var pl_t: XActor = pl_lg.actors[0]
	pl_kn.shield = 0.0
	pl_kn.hp = pl_kn.mhp
	var pl_k: Dictionary = XTianqiHorsemen.knight("plague").shield
	var pl_need := float(pl_kn.mhp) * float(pl_k.break3 if int(pl_f.phase) >= 3 else pl_k.break) * XTianqiPlagueLine.shield_need_mult()
	pl_f.shield_open = true
	pl_f.broken_turn = -1
	pl_f.shield_acc = pl_need - 1.0
	pl_t.hp = 1000.0
	var pl_kn_hp0 := pl_kn.hp
	var pl_logs := pl_lg.act(pl_kn, sk_lit.call(50000.0), pl_t)
	var pl_hits := _r5_hits(pl_logs).filter(func(x): return is_same(x.get("target"), pl_t) or is_same(x.get("hit_target"), pl_t))
	var pl_h: Dictionary = pl_hits[0] if not pl_hits.is_empty() else {}
	var pl_ok := pl_hits.size() >= 1 and pl_t.is_dead() \
		and _near(float(pl_h.get("chiyou_reflect", -1.0)), 300.0, 0.5) \
		and _near(float(pl_h.get("chiyou_reflect_loss", -1.0)), 300.0, 0.5) \
		and _near(pl_kn_hp0 - pl_kn.hp, 300.0, 0.5) and pl_kn.is_alive() \
		and int(pl_f.broken_turn) == int(pl_lg.turn) and _near(float(pl_f.shield_acc), 0.0, 0.01)
	_check("r5_p2_6_chiyou_reflect_plague_shield_acc", pl_ok,
		[pl_hits.size(), pl_h.get("chiyou_reflect"), pl_h.get("chiyou_reflect_loss"), pl_kn_hp0 - pl_kn.hp, pl_f.broken_turn, pl_lg.turn, pl_f.shield_acc, pl_need])
	pl_lg.end_battle(0)

	# ── P2-5：本体战 1 HP 骑士首击被反伤击倒 → 只 1 条命中；雷火弹碎甲、焰浪灼烧、题海识破都只挂给真被打到的人，其余 4 人无标记。
	var p25 := {}
	for row in [["war", "bomb", "shrapnel"], ["war", "wave", "burn"], ["famine", "sea", "seen"]]:
		XState.current = s
		var line: String = row[0]
		var kind: String = row[1]
		var mk: String = row[2]
		var m_lg := _r5_hm(s, line)
		var m_f := XTianqiHorsemen.fight(m_lg)
		var m_kn: XEnemy = m_f.knight
		var k := XTianqiHorsemen.knight(line)
		var sk := {}
		match kind:
			"bomb":
				m_f.layer = 2
				m_f.sparks = 99
				sk = XTianqiHorsemen._skill("bomb", "雷火弹·碎甲", 2, int(k.bomb.fire_hits) + int(k.bomb.shrapnel_hits), float(k.bomb.coef), true, int(k.bomb.get("fire_element", 0)))
			"wave":
				sk = XTianqiHorsemen._skill("wave", "焰浪轰击", 2, int(k.wave.hits), float(k.wave.coef), true, int(k.wave.get("element", 0)))
			"sea":
				sk = XTianqiHorsemen._skill("sea", "题海战术", 2, 1, float(k.sea.coef), false, int(k.sea.get("element", 0)))
		m_kn.shield = 0.0
		m_kn.hp = 1.0
		var m_logs := m_lg.act(m_kn, sk, null)
		var m_hits := _r5_hits(m_logs, kind)
		var struck = m_hits[0].get("hit_target", m_hits[0].get("target")) if not m_hits.is_empty() else null
		var marked := []
		for a in m_lg.actors:
			if int(XTianqiHorsemen._mark(m_f, a).get(mk, 0)) > 0:
				marked.append(a)
		var ok := m_hits.size() == 1 and m_kn.is_dead() and struck != null \
			and marked.size() == 1 and is_same(marked[0], struck)
		if mk == "shrapnel":
			for a in m_lg.actors:
				if not is_same(a, struck) and float(XTianqiHorsemen._mark(m_f, a).get("mhp_down", 0.0)) > 0.0:
					ok = false
		p25[kind] = [ok, m_hits.size(), marked.size(), m_kn.is_dead()]
		m_lg.end_battle(0)
	_check("r5_p2_5_horseman_marks_only_struck",
		p25.values().all(func(v): return bool(v[0])), p25)
