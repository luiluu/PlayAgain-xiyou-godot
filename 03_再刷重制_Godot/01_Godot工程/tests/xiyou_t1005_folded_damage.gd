extends "res://tests/xiyou_t931_fx.gd"
## T1005 专项：升龙之怒龙咬及同类「按已打出伤害折算再打一次」不再重复乘 execute_hp_damage 里的交锋／七印／混子之盾等倍率。
## 覆盖：
## 1) 升龙之怒龙咬：战争线（8 回合交锋 +0%～+60%）与非战争线各量一次占比，单次与 8 回合合计均为 20%；未触顶支为队友 5%。
## 2) 同文件 _strike 其他深渊武器（先手 15%、贯阵 30%）。
## 3) 破印兵器 _derived_fixed（飞蝗暗镖 15%、轰雷筒溅射 25%）。
## 4) 紫霞剑气溅射（XTianqiWeaponRework.splash 50%）。
## 5) 橙「破伤风射线」存伤爆发（XTianqiWeakB2A w55）。
## 6) 器灵「溢噬」溢出伤害（qiling_strike overflow=true 不双乘；随击 overflow=false 仍正常吃一次交锋）。
## 7) 七印祭坛献祭、遗物混子之盾不二次乘，且非折算型 horseman_strike 照旧吃一次交锋。
## 8) 战争线受击副作用保留（P1-1）：贯阵打中旁敌战意怪照叠 1 层、战狂化形被先手主+追加打中照涨两次攻击。
## 9) 橙 w55 触顶（P2-1）：burst_cap 按交锋缩放，战争线触顶实打正好等于含交锋上限。
## 10) 战印·溢出（overkill_carry）：无交锋与原一致；有交锋等于「实际伤害 − 剩余生命」；靠交锋才打死时溢出 > 0。

const B2A := preload("res://modes/xiyou/core/tianqi_weak_b2a.gd")


func _run() -> void:
	XMessageBox.auto = true
	var jinran_was := XTianqiJinran.ENABLED
	XTianqiJinran.ENABLED = false
	kit = Kit.new("xiyou_t1005_folded_damage")
	_dragon_bite_ratio(true)
	_dragon_bite_ratio(false)
	_dragon_bite_uncapped_war()
	_abyss_other_strike_war()
	_war_alien_side_effects_preserved()
	_breaker_derived_fixed_war()
	_zixia_splash_war()
	_cheng_w55_war()
	_qiling_yishi_vs_suiji_war()
	_qiyin_sacrifice_and_plague_relic()
	_unfolded_horseman_still_scales()
	_overkill_carry_war()
	_overkill_carry_folded_enemy_cross()
	kit.teardown()
	XTianqiJinran.ENABLED = jinran_was
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 把当前战斗切成战争线异化战（omen 预设，第 3 回合起每回合交锋 +10%）
func _enable_war_clash(turn_no := 8) -> void:
	s.flags.tianqi["line"] = "war"
	var list := [{"enemy": t, "tier": "qinran", "kind": "berserk"}]
	var ok := XTianqiWarAlien.apply(lg, s, "omen", list)
	check("war_setup_%d" % _no, ok and XTianqiWarAlien.active(lg))
	for e in lg.enemies:
		e.add_param(0, 1e11)
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	lg.turn = turn_no


func _make_skill(id: int, formula: String, scope := 1, rep := 1, elem := 1) -> Dictionary:
	var sk := _skill(id, 1, scope, rep)
	sk.damage.formula = formula
	sk.damage.formulaProgram.steps[0].value.value = float(formula)
	sk.damage.elementId = elem
	return sk


## 1) 升龙之怒：战争线与非战争线各跑 8 回合，量单次（第 8 回合）与 8 回合合计龙咬占比
func _dragon_bite_ratio(war: bool) -> void:
	var tag := "war" if war else "plain"
	_arena(1860)
	if war:
		_enable_war_clash(1)
	var sk_a := _make_skill(99101, "10000")
	var sk_b := _make_skill(99102, "100000")  # 队友打 2 次高伤，确保 5%×mates > 20%×own 触发 20% 上限
	var sum_own := 0.0
	var sum_bite := 0.0
	var t8_own := 0.0
	var t8_bite := 0.0
	for turn_no in range(1, 9):
		lg.turn = turn_no
		var la := _hit(sk_a, t, a)
		var own := 0.0
		for x in la:
			if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and not bool(x.get("abyss_weapon", false)):
				own += float(x.get("hp", 0.0))
		_hit(sk_b, t, b)
		_hit(sk_b, t, b)
		var end_logs := lg.end_turn()
		var bite := 0.0
		for x in end_logs:
			if x is Dictionary and bool(x.get("abyss_weapon", false)) and is_same(x.get("user"), a):
				bite += float(x.get("hp", 0.0))
		sum_own += own
		sum_bite += bite
		if turn_no == 8:
			t8_own = own
			t8_bite = bite
	var clash8 := XTianqiWarAlien.clash_mult(lg)
	check("bite_%s_clash8" % tag, absf(clash8 - (1.6 if war else 1.0)) < 1e-6, clash8)
	var r8 := t8_bite / maxf(1.0, t8_own)
	var r_all := sum_bite / maxf(1.0, sum_own)
	check("bite_%s_turn8_20pct" % tag, t8_own > 0.0 and absf(r8 - 0.20) < 0.001, [t8_bite, t8_own, r8])
	check("bite_%s_8turn_total_20pct" % tag, sum_own > 0.0 and absf(r_all - 0.20) < 0.001, [sum_bite, sum_own, r_all])
	lg.end_battle(0)


## 升龙之怒未触顶支（队友 5%）：战争线第 8 回合也应精确 5%（不是 8%）
func _dragon_bite_uncapped_war() -> void:
	_arena(1860)
	_enable_war_clash(8)
	var sk_a := _make_skill(99103, "1000000")
	var sk_b := _make_skill(99104, "100000")
	_hit(sk_a, t, a)
	var lb := _hit(sk_b, t, b)
	var mate_hp := 0.0
	for x in lb:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), b):
			mate_hp += float(x.get("hp", 0.0))
	var end_logs := lg.end_turn()
	var bite := 0.0
	for x in end_logs:
		if x is Dictionary and bool(x.get("abyss_weapon", false)):
			bite += float(x.get("hp", 0.0))
	var want := floorf(mate_hp * 5.0 / 100.0)
	check("bite_war_uncapped_5pct", mate_hp > 0.0 and absf(bite - want) < 1.0, [bite, want, mate_hp])
	lg.end_battle(0)


## 2) 同文件走 _strike 的其他深渊武器：先手 8301（15%）、贯阵 8310（旁敌 30%）在战争线第 8 回合都不再双乘交锋
func _abyss_other_strike_war() -> void:
	# 8301 先手 15%
	_arena(8301)
	_enable_war_clash(8)
	var l1 := _hit(_make_skill(99105, "100000"), t, a)
	var main1 := 0.0
	var ex1 := 0.0
	for x in l1:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a):
			if bool(x.get("abyss_weapon", false)):
				ex1 += float(x.get("hp", 0.0))
			else:
				main1 += float(x.get("hp", 0.0))
	check("abyss_first_strike_war_15pct", main1 > 0.0 and absf(ex1 - floorf(main1 * 15.0 / 100.0)) < 1.0, [ex1, main1])
	lg.end_battle(0)
	# 8310 贯阵 30%（打旁敌 t2）
	_arena(8310)
	_enable_war_clash(8)
	var l2 := _hit(_make_skill(99106, "100000"), t, a)
	var main2 := 0.0
	var ex2 := 0.0
	for x in l2:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a):
			if bool(x.get("abyss_weapon", false)) and is_same(x.get("target"), t2):
				ex2 += float(x.get("hp", 0.0))
			elif not bool(x.get("abyss_weapon", false)):
				main2 += float(x.get("hp", 0.0))
	check("abyss_skewer_war_30pct", main2 > 0.0 and absf(ex2 - floorf(main2 * 30.0 / 100.0)) < 1.0, [ex2, main2])
	lg.end_battle(0)


## 2b) P1-1：折算伤害只跳战争线倍率，不跳战意记被打与战狂化形加攻
func _war_alien_side_effects_preserved() -> void:
	# (a) 贯阵 8310 打主目标 t，溅射旁敌 t2（战意怪）→ t2 战意叠 1 层，且贯阵伤害仍精确 30%
	_arena(8310)
	s.flags.tianqi["line"] = "war"
	var ok_f := XTianqiWarAlien.apply(lg, s, "omen", [
		{"enemy": t, "tier": "qinran", "kind": "berserk"},
		{"enemy": t2, "tier": "qinran", "kind": "fervor"},
	])
	check("war_fervor_setup", ok_f and XTianqiWarAlien.active(lg))
	for e in lg.enemies:
		e.add_param(0, 1e11)
		e.param_mark_dirty()
		e.param_refresh()
		e.recover_all()
	lg.turn = 8
	var lf := _hit(_make_skill(99111, "100000"), t, a)
	var main_f := 0.0
	var ex_f := 0.0
	for x in lf:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a):
			if bool(x.get("abyss_weapon", false)) and is_same(x.get("target"), t2):
				ex_f += float(x.get("hp", 0.0))
			elif not bool(x.get("abyss_weapon", false)) and is_same(x.get("target"), t):
				main_f += float(x.get("hp", 0.0))
	var fervor_stacks := int(XTianqiWarAlien.fight(lg).units[t2].get("fervor", 0))
	check("skewer_folded_stacks_fervor", fervor_stacks == 1 and main_f > 0.0 and absf(ex_f - floorf(main_f * 30.0 / 100.0)) < 1.0,
		[fervor_stacks, ex_f, main_f])
	lg.end_battle(0)

	# (b) 战狂化形（huaxing berserk）被先手 8301 打中（主段＋追加）→ 攻击比仅主段多涨一次
	var saved_troop := _troop
	_troop = 30  # 高基础攻敌群（同 xiyou_tianqi_war._review_berserk），避免 1 层小怪单次 +5% < 1 被取整抹平
	_arena(0)
	s.flags.tianqi["line"] = "war"
	var ok_b0 := XTianqiWarAlien.apply(lg, s, "omen", [{"enemy": t, "tier": "huaxing", "kind": "berserk"}])
	check("war_berserk_base_setup", ok_b0 and XTianqiWarAlien.active(lg))
	t.add_param(0, 1e11)
	t.param_mark_dirty()
	t.param_refresh()
	t.recover_all()
	lg.turn = 8
	var add0_before := float(t.added_params.get(2, 0.0))
	var atk0_before := float(t.atk)
	_hit(_make_skill(99112, "100000"), t, a)
	var add_gain_main_only := float(t.added_params.get(2, 0.0)) - add0_before
	var atk_gain_main_only := float(t.atk) - atk0_before
	lg.end_battle(0)

	_arena(8301)
	s.flags.tianqi["line"] = "war"
	var ok_b1 := XTianqiWarAlien.apply(lg, s, "omen", [{"enemy": t, "tier": "huaxing", "kind": "berserk"}])
	check("war_berserk_first_setup", ok_b1 and XTianqiWarAlien.active(lg))
	t.add_param(0, 1e11)
	t.param_mark_dirty()
	t.param_refresh()
	t.recover_all()
	lg.turn = 8
	var add1_before := float(t.added_params.get(2, 0.0))
	var atk1_before := float(t.atk)
	var lb1 := _hit(_make_skill(99113, "100000"), t, a)
	var add_gain_with_folded := float(t.added_params.get(2, 0.0)) - add1_before
	var atk_gain_with_folded := float(t.atk) - atk1_before
	var main_b1 := 0.0
	var ex_b1 := 0.0
	for x in lb1:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a):
			if bool(x.get("abyss_weapon", false)):
				ex_b1 += float(x.get("hp", 0.0))
			else:
				main_b1 += float(x.get("hp", 0.0))
	check("first_strike_folded_stacks_berserk", add_gain_main_only > 0.0 and absf(add_gain_with_folded - add_gain_main_only * 2.0) < 1e-3 \
		and atk_gain_main_only > 0.0 and atk_gain_with_folded > atk_gain_main_only and absf(ex_b1 - floorf(main_b1 * 15.0 / 100.0)) < 1.0,
		[add_gain_main_only, add_gain_with_folded, atk_gain_main_only, atk_gain_with_folded, ex_b1, main_b1])
	lg.end_battle(0)
	_troop = saved_troop


## 3) 破印兵器 _derived_fixed：飞蝗暗镖（15%）、轰雷筒溅射（25%）在战争线第 8 回合不再双乘交锋
func _breaker_derived_fixed_war() -> void:
	# 飞蝗 feihuang（15%）
	_arena(0)
	var dart_w: Dictionary = XTianqiBreaker.make("feihuang", "seal", s)
	s.register_gear(dart_w)
	XTianqiAffixRoll.set_affixes(dart_w, [])
	_put(a, 0, dart_w)
	_battle()
	_enable_war_clash(8)
	var l1 := _hit(_make_skill(99107, "100000"), t, a)
	var main1 := 0.0
	var dart_hp := 0.0
	for x in l1:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a):
			if bool(x.get("breaker_derived", false)) and str(x.get("breaker_label", "")) == "飞蝗暗镖":
				dart_hp += float(x.get("hp", 0.0))
			elif not bool(x.get("breaker_derived", false)):
				main1 += float(x.get("hp", 0.0))
	check("breaker_dart_war_15pct", main1 > 0.0 and absf(dart_hp - floorf(main1 * 15.0 / 100.0)) < 1.0, [dart_hp, main1])
	lg.end_battle(0)
	# 轰雷筒 hongleitong（奇数回合溅射 25%，用第 7 回合 clash = 1.5）
	_arena(0)
	var th_w: Dictionary = XTianqiBreaker.make("hongleitong", "seal", s)
	s.register_gear(th_w)
	XTianqiAffixRoll.set_affixes(th_w, [])
	_put(a, 0, th_w)
	_battle()
	_enable_war_clash(7)
	var l2 := _hit(_make_skill(99108, "100000"), t, a)
	var main2 := 0.0
	var sp_hp := 0.0
	for x in l2:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a):
			if bool(x.get("breaker_derived", false)) and str(x.get("breaker_label", "")) == "轰雷溅射":
				sp_hp += float(x.get("hp", 0.0))
			elif not bool(x.get("breaker_derived", false)):
				main2 += float(x.get("hp", 0.0))
	check("breaker_thunder_war_25pct", main2 > 0.0 and absf(sp_hp - floorf(main2 * 25.0 / 100.0)) < 1.0, [sp_hp, main2])
	lg.end_battle(0)


## 4) 紫霞剑气溅射（XTianqiWeaponRework.splash 50%）：战争线第 8 回合旁敌严格吃第 3 段 50%（不是 80%）
func _zixia_splash_war() -> void:
	s = XTianqi.start_new_game(3, "jianxian", [70, 1, 2, 3, 4])
	XTianqi.take_pending()
	for id in [70, 1, 2, 3, 4]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	XState.current = s
	s.map_id = 4
	for m in s.members():
		m.keep_unequippable = true
		m.change_level_mv(80)
		m.add_param(0, 10000000.0)
		m.add_param(1, 10000.0)
		m.recover_all()
	a = s.members()[0]
	_put(a, 0, null)
	_put(a, 1, null)
	if not a.skill_ids.has(2774):
		a.skill_ids.append(2774)
	_battle()
	_enable_war_clash(8)
	var sk := XDB.skill_for(a, 2774).duplicate(true)
	sk.hitType = 0
	sk.successRate = 100
	sk.damage.critical = false
	sk.damage.variance = 0
	var hp2_before := t2.hp
	var logs := lg.act(a, sk, t)
	var main_hits := []
	for x in logs:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and is_same(x.get("target"), t):
			main_hits.append(float(x.get("hp", 0.0)))
	var seg3 := float(main_hits[2]) if main_hits.size() >= 3 else 0.0
	var splash_loss := hp2_before - t2.hp
	var want := floorf(seg3 * XTianqiWeaponRework.SPLASH_RATE)
	check("zixia_splash_war_50pct", seg3 > 0.0 and absf(splash_loss - want) < 1.0, [splash_loss, want, seg3, main_hits])
	lg.end_battle(0)


## 5) 橙「破伤风射线」存伤爆发（w55）：战争线第 8 回合未触顶引爆严格为 floor(stored * 1.5)（不再乘 1.6）
func _cheng_w55_war() -> void:
	s = XTianqi.start_new_game(3, "jianxian", [55, 1, 2, 3, 4])
	XTianqi.take_pending()
	for id in [55, 1, 2, 3, 4]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	XState.current = s
	s.map_id = 4
	for m in s.members():
		m.keep_unequippable = true
		m.change_level_mv(80)
		m.add_param(0, 10000000.0)
		m.add_param(1, 10000.0)
		m.recover_all()
	a = s.members()[0]
	for sid in [2076, 2078]:
		if not a.skill_ids.has(sid):
			a.skill_ids.append(sid)
	var w := XGear.create("weapon", 1, s)
	s.register_gear(w)
	XTianqiAffixRoll.set_affixes(w, [])
	w[XTianqiWeakAffix.ITEM_KEY] = {"key": "w55"}
	_put(a, 0, w)
	_put(a, 1, null)
	_battle()
	_enable_war_clash(1)
	var cap_t1 := B2A.burst_cap(lg, a, t)
	lg.turn = 8
	var cap_t8 := B2A.burst_cap(lg, a, t)
	check("cheng_w55_war_cap_scales_clash", cap_t1 > 0.0 and absf(cap_t8 - floorf(cap_t1 * 1.6)) < 1.0, [cap_t1, cap_t8])
	# 用坏死光线 2078 开伤口
	var ray := XDB.skill_for(a, 2078).duplicate(true)
	ray.hitType = 0
	ray.successRate = 100
	ray.damage.critical = false
	ray.damage.variance = 0
	lg.act(a, ray, t)
	if not XTianqiWeakMarks.has(lg, a, "w55", t):
		XTianqiWeakMarks.put(lg, a, "w55", t, 5)
	# 用炮火 2076 打一枪存伤（已过交锋 ×1.6，未触顶）
	var gun := XDB.skill_for(a, 2076).duplicate(true)
	gun.hitType = 0
	gun.successRate = 100
	gun.damage.critical = false
	gun.damage.variance = 0
	lg.act(a, gun, t)
	var stored := float(B2A._sums(lg, a).get(t, 0.0))
	var want := minf(floorf(stored * float(100 + B2A.pi("w55", "bonus_pct")) / 100.0), cap_t8)
	# 再次坏死光线引爆（未触顶）
	var burst_logs := lg.act(a, ray, t)
	var ray_hits := []
	for x in burst_logs:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and is_same(x.get("target"), t):
			ray_hits.append(float(x.get("hp", 0.0)))
	var burst_hp := float(ray_hits[-1]) if ray_hits.size() >= 2 else 0.0
	check("cheng_w55_war_no_double_clash", stored > 0.0 and want < cap_t8 and ray_hits.size() >= 2 and absf(burst_hp - want) < 1.0,
		[burst_hp, want, cap_t8, stored, ray_hits])
	# P2-1 战争线触顶断言：连打炮火直到存伤 ×1.5 超过 cap_t8，再引爆应正好打出 cap_t8（含交锋 ×1.6 且不双乘）
	if not XTianqiWeakMarks.has(lg, a, "w55", t):
		XTianqiWeakMarks.put(lg, a, "w55", t, 5)
	var cap_loops := 0
	while float(B2A._sums(lg, a).get(t, 0.0)) * float(100 + B2A.pi("w55", "bonus_pct")) / 100.0 <= cap_t8 * 1.2 and cap_loops < 30:
		lg.act(a, gun, t)
		cap_loops += 1
	var cap_stored := float(B2A._sums(lg, a).get(t, 0.0))
	var cap_logs := lg.act(a, ray, t)
	var cap_hits := []
	for x in cap_logs:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a) and is_same(x.get("target"), t):
			cap_hits.append(float(x.get("hp", 0.0)))
	var cap_burst := float(cap_hits[-1]) if cap_hits.size() >= 2 else 0.0
	check("cheng_w55_war_cap_hit_exact", cap_stored * 1.5 > cap_t8 and cap_hits.size() >= 2 and absf(cap_burst - cap_t8) < 1.0,
		[cap_burst, cap_t8, cap_t1, cap_stored, cap_loops])
	lg.end_battle(0)


## 6) 器灵「溢噬」(overflow=true) 不双乘交锋；「随击」(overflow=false) 仍吃一次交锋
func _qiling_yishi_vs_suiji_war() -> void:
	XTianqiJinran.ENABLED = true
	s = Kit.new_game()
	s.map_id = 4
	for m in s.members():
		m.keep_unequippable = true
		m.change_level_mv(80)
		m.add_param(0, 10000000.0)
		m.add_param(1, 10000.0)
		m.recover_all()
	a = s.members()[0]
	var bm = XTianqiJinran.bound_item(s, a.actor_id)
	if bm == null:
		bm = XGear.create("armor", 4577, s)
		s.register_gear(bm)
	bm[XTianqiJinran.FIELD] = {"tier": 4, "slots": [{"key": "yishi", "tone": "nong"}, {"key": "suiji", "tone": "nong"}, null]}
	_put(a, 0, null)
	# 穿上本命
	var etype := int(bm.get("etypeId", XTianqiGear.ARTIFACT))
	var slot_i := a.equip_slots().find(etype)
	if slot_i >= 0:
		_put(a, slot_i, bm)
	_battle()
	_enable_war_clash(8)
	# 抬高主攻确保 hit_cap 远高于测试伤害（否则 cap 会截断）
	a.add_param(2, 500000.0)
	a.param_mark_dirty()
	a.param_refresh()
	var el := XTianqiQiling.element_of(lg, t2, XTianqiQiling.weapon_elements(a))
	var raw_over := 10000.0
	var expected_over := XTianqiQiling.settle(lg, a, t2, raw_over, {"key": "yishi", "overflow": true}, el, XTianqiQiling.item(int(el.element)))
	var r_over := XTianqiQiling.strike(lg, a, t2, raw_over, {"key": "yishi", "overflow": true})
	check("qiling_yishi_war_no_double_clash", expected_over > 0.0 and absf(float(r_over.get("hp", 0.0)) - expected_over) < 1.0, [r_over.get("hp", 0.0), expected_over])
	var raw_atk := 10000.0
	var base_suiji := XTianqiQiling.settle(lg, a, t2, raw_atk, {"key": "suiji"}, el, XTianqiQiling.item(int(el.element)))
	var r_suiji := XTianqiQiling.strike(lg, a, t2, raw_atk, {"key": "suiji"})
	var want_suiji := floorf(base_suiji * XTianqiWarAlien.clash_mult(lg))
	check("qiling_suiji_war_still_scales_once", base_suiji > 0.0 and absf(float(r_suiji.get("hp", 0.0)) - want_suiji) < 2.0, [r_suiji.get("hp", 0.0), want_suiji, base_suiji])
	lg.end_battle(0)
	XTianqiJinran.ENABLED = false


## 7) 七印祭坛「献祭」(+10%) 与遗物「混子之盾」(出伤 -%) 下，升龙之怒龙咬仍精确 20%
func _qiyin_sacrifice_and_plague_relic() -> void:
	# 七印献祭 +10%
	_arena(1860)
	lg.set_meta(XTianqiQiyinRule.META, {"rule": "sacrifice", "side_bonus": "actor", "queue": []})
	var sk_a := _make_skill(99109, "10000")
	var sk_b := _make_skill(99110, "100000")
	var la := _hit(sk_a, t, a)
	var own := 0.0
	for x in la:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a):
			own += float(x.get("hp", 0.0))
	_hit(sk_b, t, b)
	_hit(sk_b, t, b)
	var end_logs := lg.end_turn()
	var bite := 0.0
	for x in end_logs:
		if x is Dictionary and bool(x.get("abyss_weapon", false)):
			bite += float(x.get("hp", 0.0))
	check("bite_qiyin_sacrifice_20pct", own > 0.0 and absf(bite - floorf(own * 20.0 / 100.0)) < 1.0, [bite, own])
	lg.end_battle(0)
	# 遗物「混子之盾」(plague 遗物：出伤减免)
	_arena(1860)
	var relic: Dictionary = XTianqiRewards.make_item("relic", "plague", 0, false)
	s.register_gear(relic)
	var eslot := a.equip_slots().find(XTianqiGear.ARTIFACT)
	if eslot >= 0:
		_put(a, eslot, relic)
	_battle()
	var la2 := _hit(sk_a, t, a)
	var own2 := 0.0
	for x in la2:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("user"), a):
			own2 += float(x.get("hp", 0.0))
	_hit(sk_b, t, b)
	_hit(sk_b, t, b)
	var end_logs2 := lg.end_turn()
	var bite2 := 0.0
	for x in end_logs2:
		if x is Dictionary and bool(x.get("abyss_weapon", false)):
			bite2 += float(x.get("hp", 0.0))
	check("bite_plague_relic_20pct", own2 > 0.0 and absf(bite2 - floorf(own2 * 20.0 / 100.0)) < 1.0, [bite2, own2])
	lg.end_battle(0)


## 8) 反证：非折算型 horseman_strike（没带 _folded_damage）照旧吃一次交锋加伤
func _unfolded_horseman_still_scales() -> void:
	_arena(0)
	_enable_war_clash(8)
	var sk := {"id": 0, "name": "plain_strike", "animationId": 0, "damage": {"type": 1, "elementId": 0}}
	var r := lg.horseman_strike(a, t, sk, 10000.0, false)
	check("unfolded_horseman_scales_once", absf(float(r.get("hp", 0.0)) - 16000.0) < 1.0, r.get("hp", 0.0))
	lg.end_battle(0)


## 9) 战印·溢出（overkill_carry）：按目标实际吃到的伤害算溢出（含交锋）
func _overkill_carry_war() -> void:
	# 构造一把带大刀阔斧（战印·溢出）标记的无词条武器
	var setup_axe := func(war: bool) -> void:
		_arena(0)
		var axe := XGear.create("weapon", 1, s)
		s.register_gear(axe)
		XTianqiAffixRoll.set_affixes(axe, [])
		XTianqiQiyinEffects.mark(axe, {"kind": "weapon", "seal": "hong", "key": "dadaokuofu"})
		_put(a, 0, axe)
		_battle()
		if war:
			s.flags.tianqi["line"] = "war"
			var ok := XTianqiWarAlien.apply(lg, s, "omen", [
				{"enemy": t, "tier": "qinran", "kind": "berserk"},
				{"enemy": t2, "tier": "qinran", "kind": "berserk"},
			])
			check("overkill_war_setup_%d" % _no, ok and XTianqiWarAlien.active(lg))
			for e in lg.enemies:
				e.add_param(0, 1e11)
				e.param_mark_dirty()
				e.param_refresh()
				e.recover_all()
			lg.turn = 8

	# (1) 无交锋：溢出与原口径一致（实际伤害 == state_value，溢出 == 实际伤害 - 剩余生命）
	setup_axe.call(false)
	var cur1 := 40000.0
	t.hp = cur1
	var nx1_before := t2.hp
	var l1 := _hit(_make_skill(99114, "100000"), t, a)
	var h1 := {}
	for x in l1:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), t):
			h1 = x
			break
	var sv1 := float(h1.get("state_value", 0.0))
	var hp1 := float(h1.get("hp", 0.0))
	var over1 := nx1_before - t2.hp
	check("overkill_no_clash_same", t.is_dead() and sv1 > cur1 and absf(hp1 - sv1) < 1.0 \
		and absf(over1 - floorf(hp1 - cur1)) < 1.0, [over1, hp1, sv1, cur1])
	lg.end_battle(0)

	# (2) 有交锋（战争线第 8 回合 ×1.6）：溢出等于「实际伤害 - 剩余生命」，高于交锋前口径
	setup_axe.call(true)
	var cur2 := 40000.0
	t.hp = cur2
	var nx2_before := t2.hp
	var l2 := _hit(_make_skill(99115, "100000"), t, a)
	var h2 := {}
	for x in l2:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), t):
			h2 = x
			break
	var sv2 := float(h2.get("state_value", 0.0))
	var hp2 := float(h2.get("hp", 0.0))
	var over2 := nx2_before - t2.hp
	check("overkill_war_clash_actual", t.is_dead() and hp2 > sv2 * 1.5 and absf(over2 - floorf(hp2 - cur2)) < 1.0 \
		and over2 > floorf(sv2 - cur2) + 1.0, [over2, hp2, sv2, cur2])
	lg.end_battle(0)

	# (3) 靠交锋才打死（state_value < 剩余生命 < 实际伤害）：溢出 > 0 且等于「实际伤害 - 剩余生命」
	setup_axe.call(true)
	var cur3 := floorf(sv2 * 1.25)
	t.hp = cur3
	var nx3_before := t2.hp
	var l3 := _hit(_make_skill(99116, "100000"), t, a)
	var h3 := {}
	for x in l3:
		if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), t):
			h3 = x
			break
	var sv3 := float(h3.get("state_value", 0.0))
	var hp3 := float(h3.get("hp", 0.0))
	var over3 := nx3_before - t2.hp
	check("overkill_war_clash_kill_nonzero", t.is_dead() and sv3 < cur3 and hp3 > cur3 and over3 > 0.0 \
		and absf(over3 - floorf(hp3 - cur3)) < 1.0, [over3, hp3, sv3, cur3])
	lg.end_battle(0)


## 10) 合批 1230d 交叉断言（T1005 × T996）：战印·溢出打折算过的怪（真实敌群 28，hp_dr=2.0）叠战争线交锋 ×1.6，
##     交锋倍率与折血倍率各自只乘一遍：
##     - 双折算（2.0→2.0）：溢出＝floor(实际伤害 − 剩余生命)，不二次乘交锋也不二次乘 2.0；
##     - 折算→未折算（2.0→1.0）：溢出按 1/2 折回未折算血条，交锋仍只乘一遍；
##     - 未折算→折算（1.0→2.0）：溢出按 2 倍对齐折算血条，交锋仍只乘一遍。
func _overkill_carry_folded_enemy_cross() -> void:
	var run_case := func(tag: String, t_unified: bool, t2_unified: bool, sid: int) -> void:
		_arena(0)
		var axe := XGear.create("weapon", 1, s)
		s.register_gear(axe)
		XTianqiAffixRoll.set_affixes(axe, [])
		XTianqiQiyinEffects.mark(axe, {"kind": "weapon", "seal": "hong", "key": "dadaokuofu"})
		_put(a, 0, axe)
		_no += 1
		lg = XBattleLogic.new()
		lg.setup(28, s, XBattleRandom.create(XRandomStream.hex64(1230000 + _no)))
		check("cross_folded_troop28_2enemies_%s" % tag, lg.enemies.size() >= 2, lg.enemies.size())
		t = lg.enemies[0]
		t2 = lg.enemies[1]
		if t_unified:
			t.set_meta(XTianqiOpeningFold.META_UNIFIED_FINAL, true)
		if t2_unified:
			t2.set_meta(XTianqiOpeningFold.META_UNIFIED_FINAL, true)
		var dr_t := XTianqiOpeningFold.hp_dr_mult(t)
		var dr_t2 := XTianqiOpeningFold.hp_dr_mult(t2)
		var want_dr_t := 1.0 if t_unified else 2.0
		var want_dr_t2 := 1.0 if t2_unified else 2.0
		check("cross_folded_dr_%s" % tag, absf(dr_t - want_dr_t) < 1e-6 and absf(dr_t2 - want_dr_t2) < 1e-6, [dr_t, dr_t2])
		s.flags.tianqi["line"] = "war"
		var ok := XTianqiWarAlien.apply(lg, s, "omen", [
			{"enemy": t, "tier": "qinran", "kind": "berserk"},
			{"enemy": t2, "tier": "qinran", "kind": "berserk"},
		])
		check("cross_folded_war_setup_%s" % tag, ok and XTianqiWarAlien.active(lg))
		for e in lg.enemies:
			e.add_param(0, 1e11)
			e.param_mark_dirty()
			e.param_refresh()
			e.recover_all()
		lg.turn = 8
		var cur := 40000.0
		t.hp = cur
		var nx_before := t2.hp
		var logs := _hit(_make_skill(sid, "100000"), t, a)
		var hit_r := {}
		for x in logs:
			if x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), t):
				hit_r = x
				break
		var sv := float(hit_r.get("state_value", 0.0))
		var hp_dmg := float(hit_r.get("hp", 0.0))
		var carried := nx_before - t2.hp
		var clash := XTianqiWarAlien.clash_mult(lg)
		var want_carried := floorf((hp_dmg - cur) * dr_t2 / dr_t)
		check("cross_folded_clash_once_%s" % tag,
			t.is_dead() and absf(clash - 1.6) < 1e-6 and absf(hp_dmg - floorf(sv * clash)) <= 2.0
			and carried > 0.0 and absf(carried - want_carried) <= 1.0,
			[carried, want_carried, hp_dmg, sv, clash, dr_t, dr_t2])
		lg.end_battle(0)

	run_case.call("both_2x", false, false, 99120)
	run_case.call("2x_to_1x", false, true, 99121)
	run_case.call("1x_to_2x", true, false, 99122)
