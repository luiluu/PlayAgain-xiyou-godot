extends "res://tests/xiyou_tianqi_element_effects.gd"
## T891（D510）元素抗性也抵抗该系特效：挂上几率 ×（1－抗性）。
## 每系五档抗性（0／30／60／100／−50%）双向各掷 2000 次对几率；真打一下核对明细里的有效度就是记账的通过率；
## 通过率 0 照样取一次随机数；每跳伤害不二次减；免疫跳字预览骰同步；燃霜同吃；开关关着、西游档不变。最后打印守层者与常见怪几率表。

const E := preload("res://modes/xiyou/core/tianqi_element_effects.gd")
const N := 2000
const ELEMS := [2, 3, 4, 5, 6, 7, 9, 14, 15]
const RATES := [1.0, 0.7, 0.4, 0.0, 1.5]


func _run() -> void:
	XTianqiJinran.ENABLED = false
	XTianqiBase.PHASE4 = false
	XTianqiSkills.MASTERY = false
	XTianqiSkills.reload_table()
	XTianqiBase.clear_cache()
	seed(20261223)
	var s := _tq_state()
	_test_rolls(s)
	_test_real_hits(s)
	_test_weighted_and_draws(s)
	_test_tick_and_immune_pop(s)
	_test_ranshuang(s)
	_test_switch_same_seed(s)
	_print_table(s)
	XTianqiElements.EFFECT_RESIST = true
	XTianqiElements.reload_table()
	XTianqiNature.reload_table()
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL:%s -> %s" % [r.name, str(r.detail)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _clean(lg, t) -> void:
	for sid in E.STATE_IDS:
		if t.state_ids.has(sid):
			t.remove_state(sid)
	E._fx(lg).units.clear()


## 只走记账与收尾（note_hit → frame_end），有效度直接喂；返回 [挂上次数, 取随机数次数]
func _roll(lg, src, t, elem: int, rate: float) -> Array:
	var fx: Dictionary = E._fx(lg)
	var d0 := int(fx.stream.draws)
	var got := 0
	var sk := _stub(98900 + elem, elem)
	for i in N:
		_clean(lg, t)
		E.frame_begin(lg, src)
		E.note_hit(lg, src, sk, t, {"hp_loss": 100.0, "best_row": {"element": elem, "resistance": rate, "tianqiKind": ""}})
		E.frame_end(lg, src)
		if not (fx.units.get(t, {}) as Dictionary).get("active", {}).is_empty():
			got += 1
	_clean(lg, t)
	return [got, int(fx.stream.draws) - d0]


func _near(got: int, p: float) -> bool:
	return absf(got / float(N) - p) <= maxf(1e-9, 5.0 * sqrt(p * (1.0 - p) / N))


func _test_rolls(s: XState) -> void:
	_reset()
	_natures({})
	_actor_natures({})
	var lg := _normal_logic(s)
	var a: XActor = s.battle_members()[0]
	var en: XEnemy = lg.enemies[0]
	for side in ["我方打敌", "敌打我方"]:
		var src = a if side == "我方打敌" else en
		var t = en if side == "我方打敌" else a
		var bad := []
		for elem in ELEMS:
			var row := []
			for rate in RATES:
				var base := E.actor_chance(elem, false)
				if t is XActor:
					var sid := int(E.KEY_STATE[E._spec(elem).key])
					base = float(E._enemy_rules().base_chance) * E._actor_state_rate(t, sid, int(E._spec(elem).get("borrow", 0)))
					if elem == 5:
						base *= XTianqiSixDim.control_state_rate(t, sid, lg)
				var p := base * clampf(rate, 0.0, 1.0)
				var r := _roll(lg, src, t, elem, rate)
				row.append("%d%%→%.1f%%（应 %.1f%%）" % [roundi((1.0 - rate) * 100.0), r[0] * 100.0 / N, p * 100.0])
				# 灼烧、麻痹等挂上时持续回合也从子流取数，所以只断言「不少于 N 次」；0 档恰好 N 次
				if not _near(r[0], p) or int(r[1]) < N or (rate == 0.0 and (r[0] != 0 or int(r[1]) != N)):
					bad.append([elem, rate, r, p])
			print("ROLL %s %s：抗性 %s" % [side, XTianqiElements.element_name(elem), "，".join(row)])
		_check("rolls_%s" % side, bad.is_empty(), bad)


## 真打：明细里的有效度＝记账的通过率（敌人抗性档、降抗后、我方身上的抗性）
func _seg(lg, src, t, elem: int) -> Array:
	t.hp = t.mhp
	E.frame_begin(lg, src)
	var r: Dictionary = lg.apply(src, _stub(98930 + elem, elem, "300"), t)
	var segs: Array = E._fx(lg).frames.back().segs
	var th := float(segs[0].through) if not segs.is_empty() else -1.0
	E._fx(lg).frames.back().segs = []
	E.frame_end(lg, src)
	return [float(r.get("best_row", {}).get("resistance", -9.0)), th, float(r.get("hp_loss", 0.0))]


func _test_real_hits(s: XState) -> void:
	_reset()
	_natures({})
	_actor_natures({})
	var a: XActor = s.battle_members()[0]
	var lb := _boss_logic(s)
	var boss: XEnemy = lb.enemies[0]
	var prof := XTianqiElements.enemy_profile(boss, lb, s)
	var bad := []
	for elem in ELEMS:
		var want := 0.67 if prof.resist.has(elem) else 1.0
		var g := _seg(lb, a, boss, elem)
		if prof.immune.has(elem):
			if g[2] != 0.0 or g[1] != -1.0:
				bad.append([elem, "immune", g])
		elif not is_equal_approx(g[1], want) or not is_equal_approx(g[1], clampf(g[0], 0.0, 1.0)):
			bad.append([elem, want, g])
	_check("real_hit_enemy_profile", bad.is_empty() and not prof.resist.is_empty(), [prof, bad])
	# 降抗后按降过的数
	var re := int(prof.resist[0])
	XTianqiBreaker._store(lb).res_down[boss] = {re: {"value": 10, "turns": 2}}
	var gd := _seg(lb, a, boss, re)
	XTianqiBreaker._store(lb).res_down.erase(boss)
	_check("real_hit_res_down", (not XTianqiBreaker.on(s)) or is_equal_approx(gd[1], 0.77), gd)
	# 我方受者：身上的火系有效度
	var lg := _normal_logic(s)
	var en: XEnemy = lg.enemies[0]
	a.recover_all()
	var g0 := _seg(lg, en, a, 2)
	var st: Array = XDB.table("States")
	var rid := st.size()
	st.append({"id": rid, "name": "T891火抗", "traits": [{"code": XBattler.TRAIT_ELEMENT_RATE, "dataId": 2, "value": 0.4}],
		"note": "", "meta": {}, "iconIndex": 0, "restriction": 0, "autoRemovalTiming": 0, "removeAtBattleEnd": true})
	a.add_state(rid)
	var g1 := _seg(lg, en, a, 2)
	var g2 := _seg(lg, en, a, 4)
	a.remove_state(rid)
	st.pop_back()
	_check("real_hit_actor_resist", g1[0] < g0[0] * 0.5 and g1[0] > 0.0 and is_equal_approx(g1[1], clampf(g1[0], 0.0, 1.0)) and is_equal_approx(g2[1], clampf(g2[0], 0.0, 1.0)), [g0, g1, g2])


func _test_weighted_and_draws(s: XState) -> void:
	_reset()
	_force(0.5)
	_natures({})
	var lg := _normal_logic(s)
	var a: XActor = s.battle_members()[0]
	var en: XEnemy = lg.enemies[0]
	var out := []
	# 两段：300 血有效度 0.8、100 血有效度 0.4 → 通过率 0.7，几率 0.35
	for v in [0.34, 0.36]:
		_clean(lg, en)
		E._fx(lg).stream = XRandomStream.scripted([{"kind": "float", "value": v}, {"kind": "float", "value": v}])
		E.frame_begin(lg, a)
		E.note_hit(lg, a, _stub(98950, 4), en, {"hp_loss": 300.0, "best_row": {"element": 4, "resistance": 0.8}})
		E.note_hit(lg, a, _stub(98950, 4), en, {"hp_loss": 100.0, "best_row": {"element": 4, "resistance": 0.4}})
		E.frame_end(lg, a)
		out.append(en.state_ids.has(E.ST_SHATTER))
	_check("two_segments_weighted_by_hp_loss", out == [true, false], out)
	_clean(lg, en)


func _test_tick_and_immune_pop(s: XState) -> void:
	_reset()
	_natures({})
	var lg := _normal_logic(s)
	var a: XActor = s.battle_members()[0]
	var en: XEnemy = lg.enemies[0]
	var ticks := []
	for rate in [1.0, 0.4]:
		_clean(lg, en)
		E._fx(lg).stream = XRandomStream.scripted([{"kind": "float", "value": 0.0}, {"kind": "float", "value": 0.0}])
		E.frame_begin(lg, a)
		E.note_hit(lg, a, _stub(98951, 2), en, {"hp_loss": 100.0, "best_row": {"element": 2, "resistance": rate}})
		E.frame_end(lg, a)
		ticks.append([float(E._unit(E._fx(lg), en).dot.get("burn", {}).get("raw", -1.0)), int(en.state_turns.get(E.ST_BURN, 0))])
	_check("tick_and_turns_not_reduced_again", ticks[0] == ticks[1] and ticks[0][0] == 11.0, ticks)
	# 体质免疫的跳字：几率 0.5×0.4＝0.2，骰 0.15 弹、0.25 不弹（不折的话两个都弹）
	_force(0.5)
	_natures({en.enemy_id: [2]})
	var pops := []
	for v in [0.15, 0.25]:
		_clean(lg, en)
		E._fx(lg).stream = XRandomStream.scripted([{"kind": "float", "value": v}])
		E.frame_begin(lg, a)
		E.note_hit(lg, a, _stub(98952, 2), en, {"hp_loss": 100.0, "best_row": {"element": 2, "resistance": 0.4}})
		pops.append(_pops(E.frame_end(lg, a)))
	_check("immune_pop_same_chance", pops == [["免疫灼烧"], []], pops)
	_natures({})


## 燃霜：戴上真武器走 XTianqiBreaker.after_apply，火、冰两系各五档；几率 35% ×（1－抗性），每次命中主流取数一次
func _test_ranshuang(s: XState) -> void:
	_reset()
	_natures({})
	var a: XActor = s.battle_members()[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7732
	var it := XTianqiBreaker.make("ranshuang", "seal", s, func(): return rng.randf())
	s.register_gear(it)
	XTianqiAffixRoll.set_affixes(it, [])
	var old = a.equips[0]
	var keep := a.keep_unequippable
	a.keep_unequippable = true  # 夹具：不让穿戴条件把试装的武器脱掉
	a.equips[0] = it
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()
	var lg := _normal_logic(s)
	var en: XEnemy = lg.enemies[0]
	_check("ranshuang_worn", not XTianqiBreaker.fx(a, "fire_ice_dual").is_empty())
	var bad := []
	for on in [true, false]:
		XTianqiElements.EFFECT_RESIST = on
		for elem in [2, 3]:
			var sk := _stub(98980 + elem, elem)
			XTianqiBreaker.act_begin(lg, a, sk)
			var f: Dictionary = XTianqiBreaker._store(lg).frames[-1]
			var row := []
			for rate in RATES:
				var got := 0
				for i in N:
					en.hp = en.mhp
					f.ranshuang_done = false
					en.remove_state(XTianqiBreaker.ST_FROSTBITE)
					_clean(lg, en)
					XTianqiBreaker.after_apply(lg, a, sk, en, {"hp": 100.0, "hp_loss": 100.0, "best_row": {"element": elem, "resistance": rate, "tianqiKind": ""}})
					if en.state_ids.has(E.ST_BURN) or en.state_ids.has(XTianqiBreaker.ST_FROSTBITE):
						got += 1
				# 有效度 0 照旧不归燃霜（伤害免疫），开关关着也是 0
				var p := 0.35 * (clampf(rate, 0.0, 1.0) if on else (1.0 if rate > 0.0 else 0.0))
				row.append("%d%%→%.1f%%（应 %.1f%%）" % [roundi((1.0 - rate) * 100.0), got * 100.0 / N, p * 100.0])
				if not _near(got, p):
					bad.append([on, elem, rate, got, p])
			print("ROLL 燃霜 %s 开关%s：抗性 %s" % [XTianqiElements.element_name(elem), "开" if on else "关", "，".join(row)])
			(XTianqiBreaker._store(lg).frames as Array).pop_back()
	XTianqiElements.EFFECT_RESIST = true
	_check("ranshuang_rolls", bad.is_empty(), bad)
	XTianqiBreaker.finish(lg)
	a.keep_unequippable = keep
	a.equips[0] = old
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()


var _duel_hits := 0
var _duel_applied := 0


## 同种子打一轮首领，导出血量、状态、两条随机流
func _duel(s: XState, on: bool, resist: float, high := false) -> String:
	XTianqiElements.reload_table()
	if high:
		_force(0.8, 1.0)  # 几率拨高，让抗性真的影响得到结果
	XTianqiElements.data().rates.resist = resist
	XTianqiElements.EFFECT_RESIST = on
	XTianqiElements.ensure_deck(s, 66223)
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[14]), s, XBattleRandom.create(XRandomStream.hex64(8911223)))
	var a: XActor = s.battle_members()[0]
	a.recover_all()
	for sid in E.STATE_IDS:
		a.remove_state(sid)
	var b: XEnemy = lg.enemies[0]
	b.recover_all()
	var log := []
	_duel_hits = 0
	for i in 40:
		var elem: int = ELEMS[i % ELEMS.size()]
		b.hp = b.mhp
		a.hp = a.mhp
		lg.execute(a, _stub(98960, elem, "3000"), b)
		lg.execute(b, _stub(98961, elem, "50"), a)
		_duel_hits += int(b.hp < b.mhp) + int(a.hp < a.mhp)
		log.append([b.hp, a.hp, b.state_ids.duplicate(), a.state_ids.duplicate(), b.state_turns.duplicate(), a.state_turns.duplicate()])
		lg.turn += 1
		E.end_turn(lg)
		for t in [a, b]:
			if i % 3 == 2:
				_clean(lg, t)
	_duel_applied = 0
	for k in E.stats(lg):
		_duel_applied += int(E.stats(lg)[k].applied)
	var out := JSON.stringify([log, lg.random.rule.snapshot(), E._fx(lg).stream.snapshot()])
	E.finish(lg)
	return out


func _test_switch_same_seed(s: XState) -> void:
	_natures({})
	_actor_natures({})
	var off := _duel(s, false, 0.67)
	print("OFF_SHA=", off.sha256_text(), " hits=", _duel_hits, " applied=", _duel_applied)  # 跟改前的底同一场对：见交付单
	_check("duel_not_vacuous", _duel_hits >= 40 and _duel_applied > 0, [_duel_hits, _duel_applied])
	_check("switch_off_repeatable", off == _duel(s, false, 0.67))
	var high_off := _duel(s, false, 0.2, true)
	print("OFF_HIGH_SHA=", high_off.sha256_text(), " hits=", _duel_hits, " applied=", _duel_applied)
	_check("switch_on_differs", high_off != _duel(s, true, 0.2, true))
	XTianqiElements.EFFECT_RESIST = false
	_check("switch_off_through_1", [0.0, 0.4, 1.5].all(func(r): return E.resist_through(r) == 1.0))
	XTianqiElements.EFFECT_RESIST = true
	_reset()
	# 西游档：没有记账，喂低有效度也不挂
	var w := XState.new_game_blank()
	w.difficulty = 3
	w.add_actor(1)
	w.map_id = 4
	XState.current = w
	var lw := XBattleLogic.new()
	lw.setup(_plain_troop, w)
	E.frame_begin(lw, w.battle_members()[0])
	E.note_hit(lw, w.battle_members()[0], _stub(98970, 2), lw.enemies[0], {"hp_loss": 100.0, "best_row": {"element": 2, "resistance": 0.4}})
	_check("west_old_states_untouched", XTianqiElementEffects.old_state_through(lw, w.battle_members()[0], lw.enemies[0], _stub(98970, 2), 18, {"element": 2, "resistance": 0.4}) == 1.0)
	_check("west_untouched", not lw.has_meta(E.META) and not E.STATE_IDS.any(func(id): return lw.enemies[0].state_ids.has(id)))
	XState.current = s


## 1／10／20／30 层守层者与同层普通怪：真实体质、真实牌组（种子 66223），现在几率 → 改后几率
func _print_table(s: XState) -> void:
	_reset()
	XState.current = s
	XTianqiElements.ensure_deck(s, 66223)
	var low := []
	for fl in [1, 10, 20, 30]:
		var lb := _boss_logic(s, fl)
		var boss: XEnemy = lb.enemies[0]
		var prof := XTianqiElements.enemy_profile(boss, lb, s)
		var cells := []
		for elem in ELEMS:
			var c0 := E.actor_chance(elem, true) * (E._boost(boss, elem) if elem == 5 else 1.0)
			var rate := float(XTianqiElements.element_rate_for(boss, elem, false, lb, {"preview": true}, s).rate)
			var c1 := c0 * E.resist_through(rate)
			var imm := E._immune(boss, elem)
			var tag := "体质免疫" if imm else ("伤害免疫" if rate == 0.0 else "%.1f%%→%.1f%%" % [c0 * 100.0, c1 * 100.0])
			cells.append("%s %s" % [XTianqiElements.element_name(elem), tag])
			if not imm and rate > 0.0 and c1 < 0.03:
				low.append([fl, elem, c1])
		print("TABLE %d层守层者 %s 抗%s 免%s：%s" % [fl, boss.display_name(), str(prof.resist), str(prof.immune), "｜".join(cells)])
	var lg := _normal_logic(s)
	var en: XEnemy = lg.enemies[0]
	print("TABLE 普通怪 %s：%s" % [en.display_name(), "｜".join(ELEMS.map(func(e): return "%s 有效度 %s %.1f%%" % [XTianqiElements.element_name(e), str(XTianqiElements.element_rate_for(en, e, false, lg, {"preview": true}, s).rate), E.actor_chance(e, false) * 100.0]))])
	_check("no_enemy_chance_below_3pct", low.is_empty(), low)
