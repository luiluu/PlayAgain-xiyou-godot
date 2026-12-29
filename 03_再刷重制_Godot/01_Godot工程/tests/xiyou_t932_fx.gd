extends "res://tests/xiyou_t931_fx.gd"
## T932 启封 28 层深渊 14 把武器：特效专项。场子和测试招沿用 xiyou_t931_fx，全部走真实出手。
## 每条：触发、差一步不触发、上限、每回合或每场的次数；最后是共用规则（再次释放、倒下、换武器、收场、西游档）。

const GUARD := 2
const FAN := 126
const XUAN := 282
const TIAN := 6160


func _run() -> void:
	XMessageBox.auto = true
	XTianqiJinran.ENABLED = false
	kit = Kit.new("xiyou_t932_fx")
	_scorch_eye()
	_quick_draw()
	_dragon_bite()
	_count_bone()
	_scorpion()
	_shatter()
	_halo()
	_dread_wave()
	_aegis()
	_ember()
	_soul_burn()
	_killed_keeps()
	_silent_wind()
	_tide()
	_await_thunder()
	_shared()
	_derived28()
	_xiyou28()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _un(who = null) -> Dictionary:
	return W._unit(W._st(lg), who if who != null else a)


func _heal(id := 98937, scope := 7) -> Dictionary:
	return _skill(id, 3, scope)


func _kill(who) -> void:
	lg.gain_hp(who, -who.hp)
	lg._die(who)


## 一招真扣了 target 多少血
func _loss(sk: Dictionary, target, who = null) -> float:
	var hp: float = target.hp
	_hit(sk, target, who)
	return hp - target.hp


## 有没有无视抗性：同一招（换号免得撞别的记数）对同一目标，开特效和关特效的比
func _pierce(target, sk := _skill()) -> float:
	return W.def_ignore_rate(a, target, sk, {"tianqi_logic": lg})


## 只摘掉特效做一件事（总开关会把旧武器的普通加成也换回去，不能拿来比）
func _bare(what: Callable) -> void:
	var row := W.held(a)
	var fx: Dictionary = row.effect
	row.effect = {}
	what.call()
	row.effect = fx


## 护盾整段挡下：血没掉，护盾扣掉的恰好是这一下加上按扣盾前算的 pct%
func _blocked(name: String, pct: int, sk: Dictionary, target) -> void:
	target.shield = 1e12
	_bare(func(): _hit(sk, target))
	var d: float = 1e12 - target.shield
	target.shield = 1e12
	var hp: float = target.hp
	var l := _hit(sk, target)
	check(name, d > 0.0 and target.hp == hp and 1e12 - target.shield == d + floorf(d * pct / 100.0) and _extra(l).size() == (1 if pct > 0 else 0), [d, 1e12 - target.shield, _why(l)])
	target.shield = 0.0


func _boss(e: XEnemy, yes: bool) -> void:
	var was := XTianqiElementEffects.effect_boss(lg, e)
	if was == yes:
		return
	for i in range(1, XDB.table("Enemies").size()):
		if XDB.table("Enemies")[i] is Dictionary:
			e.enemy_id = i
			if XTianqiElementEffects.effect_boss(lg, e) == yes:
				return


# ---- 1858 灼瞳 ----

func _scorch_eye() -> void:
	_arena(1858)
	for e in lg.enemies:
		e.add_param(3, 3000.0)
		e.add_param(5, 3000.0)
	var l := _hit()
	check("eye.mark_and_burn", is_same(_un().mark, t) and W.burning(t) and _is(l, a, {}), _why(l))
	var turns: Array = [int(t.state_turns.get(XTianqiElementEffects.ST_BURN, 0)), XTianqiElementEffects.effect_boss(lg, t)]
	check("eye.burn_turns", turns[0] == (2 if turns[1] else 3), turns)
	var n := W.debuff_kinds(lg, t).size()
	check("eye.pct_by_kinds", n >= 1 and is_equal_approx(_pierce(t), minf(n * 0.06, 0.18)), [n, _pierce(t)])
	t.state_ids.clear()
	t.buffs.fill(0)
	check("eye.zero_kinds", _pierce(t) == 0.0)
	t.buffs[2] = -1
	t.buffs[3] = -1
	check("eye.two_kinds", is_equal_approx(_pierce(t), 0.12), _pierce(t))
	for i in [4, 5, 6]:
		t.buffs[i] = -1
	check("eye.cap", is_equal_approx(_pierce(t), 0.18), _pierce(t))
	t2.buffs[2] = -1
	check("eye.only_marked", W.debuff_kinds(lg, t2).size() > 0 and _pierce(t2) == 0.0)
	t2.buffs.fill(0)
	var with := _loss(_skill(), t)
	var got := [0.0]
	_bare(func(): got[0] = _loss(_skill(), t))
	var without: float = got[0]
	check("eye.real_damage", with > without and without > 0.0, [with, without])
	_hit(_skill(98932, 1, 2), t2)
	check("eye.aoe_keeps", is_same(_un().mark, t))
	_hit(_skill(), t2)
	check("eye.switch", is_same(_un().mark, t2) and W.burning(t2))
	_hit(_heal(), a)
	check("eye.heal_keeps", is_same(_un().mark, t2))
	# 护盾整段挡下也算打中：照样锁定，灼烧按扣盾前的伤害折
	var dots := []
	for up in [false, true]:
		_arena(1858)
		t.shield = 1e12 if up else 0.0
		_hit()
		check("eye.shielded_marks_%s" % up, is_same(_un().mark, t) and W.burning(t))
		dots.append(float(XTianqiElementEffects._unit(XTianqiElementEffects._fx(lg), t).dot.get("burn", {}).get("tick", 0.0)))
	check("eye.shielded_same_burn", dots[0] == dots[1] and dots[0] > 1.0, dots)


# ---- 1859 拔枪 ----

func _quick_draw() -> void:
	_arena(1859)
	var xuan := _skill(XUAN)
	var base := _loss(_skill(FAN), t)
	var l := _hit(xuan)
	check("draw.fires", _is(l, a, {t: 30}), _why(l))
	var hot := _loss(xuan, t)
	check("draw.hot_cut", absf(hot / base - 0.9) < 0.001, [hot, base])
	l = _hit(xuan)
	check("draw.hot_no_extra", _is(l, a, {}), _why(l))
	_turn()
	_turn()
	check("draw.hot_two_turns", _is(_hit(_skill(TIAN)), a, {}))
	_turn()
	check("draw.cooled", _is(_hit(_skill(TIAN)), a, {t: 30}))
	var f := _loss(_skill(FAN), t)
	check("draw.fan_cools_full", is_equal_approx(f, base), [f, base])
	check("draw.after_fan", _is(_hit(xuan), a, {t: 30}))
	_hit(a.attack_skill())
	check("draw.after_attack", _is(_hit(xuan), a, {t: 30}))
	_hit(_skill(FAN))
	var miss := _skill(XUAN)
	miss.successRate = 0
	_hit(miss)
	check("draw.miss_not_hot", int(_un().heat) == 0 and _is(_hit(xuan), a, {t: 30}))
	_hit(_skill(FAN))
	check("draw.fan_none", _is(_hit(_skill(FAN)), a, {}))
	_blocked("draw.shielded", 30, _skill(XUAN), t)
	check("draw.shielded_hot", int(_un().heat) == lg.turn + 2)
	# 选普攻、变招打出玄技：按打出来的那一招算
	_hit(_skill(FAN))
	var form: Dictionary = a.attack_skill().duplicate(true)
	form.note = "<ChangeTo[0951]: Math.random() < 2>"
	l = _hit(form)
	check("draw.attack_form_counts", XTianqiSkillCategory.tier_of(a, 951) == "xuanji" and _is(l, a, {t: 30}), _why(l))


# ---- 1860 怒龙之咬 ----

func _dragon_bite() -> void:
	_arena(1860)
	var one := _loss(_skill(), t)
	var c = lg.actors[2]
	_hit(_skill(), t, b)
	var mate := float(W._st(lg).dealt[t][b])
	var l := lg.end_turn()
	check("bite.five_pct", _extra(l) == [[t, floorf(mate * 0.05)]], [mate, _extra(l)])
	lg.start_turn()
	one = _loss(_skill(), t)
	for i in 6:
		_hit(_skill(), t, b)
		_hit(_skill(), t, c)
	l = lg.end_turn()
	check("bite.cap_20", _extra(l) == [[t, floorf(one * 0.2)]] and mate * 12 * 0.05 > one * 0.2, [one, _extra(l)])
	lg.start_turn()
	_hit(_skill(), t, b)
	l = lg.end_turn()
	check("bite.no_own_hit", _extra(l).is_empty())
	lg.start_turn()
	_hit(_skill())
	l = lg.end_turn()
	check("bite.no_mates", _extra(l).is_empty())
	lg.start_turn()
	_hit(_skill())
	_hit(_skill(), t2)
	_hit(_skill(), t, b)
	l = lg.end_turn()
	check("bite.one_target_latest", _extra(l).is_empty() and _un().bite == null, _extra(l))
	# 护盾挡下的照扣盾前算，两边都是
	lg.start_turn()
	t.shield = 1e12
	_hit(_skill())
	_hit(_skill(), t, b)
	l = W.end_turn(lg)  # 只结算龙咬，避开回合末护盾自己的衰减
	check("bite.shielded", _extra(l).size() == 1 and W._st(lg).dealt[t] == {a: one, b: mate} and 1e12 - t.shield == one + mate + floorf(mate * 0.05), [one, mate, W._st(lg).dealt[t].values(), 1e12 - t.shield])
	t.shield = 0.0
	lg.end_turn()
	lg.start_turn()
	_hit(_skill())
	_hit(_skill(), t, b)
	_kill(t)
	check("bite.dead_none", _extra(lg.end_turn()).is_empty())


# ---- 1861 数骨 ----

func _count_bone() -> void:
	_arena(1861)
	var atk := a.attack_skill()
	check("bone.attack_4722", int(atk.id) == 4722 and int(atk.damage.elementId) == 9, [atk.id, atk.damage.elementId])
	check("bone.attack_times", XTianqiAttackLine.gear_pct(a) == 100, XTianqiAttackLine.gear_pct(a))
	var rates := []
	for i in 7:
		rates.append(XTianqiAttackLine.disc_pct(a, atk))
		_hit(atk)
		if i == 2:
			rates.append(XTianqiAttackLine.disc_pct(a, atk))
		_turn()
	check("bone.third_full", rates == [50, 50, 100, 100, 50, 50, 100, 50], rates)
	# 停一回合、放技能都重数
	_hit(atk)
	_turn()
	_turn()
	check("bone.gap_resets", W.bone_stage(lg, a) == 1)
	_hit(atk)
	_turn()
	_hit(atk)
	_hit(_skill())
	_turn()
	check("bone.skill_resets", W.bone_stage(lg, a) == 1)
	# 真打出来：第 3 回合最后几下和前面一样大
	var got := []
	for i in 3:
		atk = a.attack_skill()
		var ds := _direct(_hit(atk), a, t).filter(func(x): return x > 0.0)
		got.append(ds.size())
		_turn()
	check("bone.hits", got.all(func(x): return x == got[0]) and got[0] == 6, got)


# ---- 1862 蝎螯 ----

func _scorpion() -> void:
	_arena(1862)
	check("claw.none", _is(_hit(), a, {}))
	var full := _loss(_skill(98934), b, t)
	_hit(_skill(98934), a, t)
	var cut := _loss(_skill(98934), b, t)
	check("claw.mate_92", full > 0.0 and absf(cut / full - 0.92) < 0.001, [full, cut])
	var own := _loss(_skill(98934), a, t)
	var own2 := _loss(_skill(98934), a, t2)
	check("claw.self_not_cut", is_equal_approx(own, own2) and own > 0.0, [own, own2])
	var l := _hit()
	check("claw.extra", _is(l, a, {t: 22}), _why(l))
	check("claw.once_a_turn", _is(_hit(), a, {}))
	_un().used_turn = 0
	_blocked("claw.shielded", 22, _skill(), t)
	_turn()
	# 至多 2 名：第三名打中不加；群攻时两名都追加
	var t3: XEnemy = lg.enemies[2]
	_hit(_skill(98934), a, t2)
	_hit(_skill(98934), a, t)
	_hit(_skill(98934), a, t3)
	check("claw.max_two", W._claws(lg, _un()).size() == 2 and not _un().claws.any(func(x): return is_same(x[0], t3)), _un().claws.size())
	l = _hit(_skill(98932, 1, 2))
	check("claw.aoe_both", _is(l, a, {t: 22, t2: 22}), _why(l))
	_turn()
	check("claw.second_turn", _is(_hit(), a, {t: 22}))
	_turn()
	check("claw.expires", _is(_hit(), a, {}))
	_hit(_skill(98934), a, t)
	_brand(b, 5501)
	full = _loss(_skill(98934), b, t2)
	cut = _loss(_skill(98934), b, t)
	check("claw.no_group_full", is_equal_approx(full, cut), [full, cut])
	_brand(b, 0)
	_hit(_skill(98936), b, t)
	_kill(a)
	full = _loss(_skill(98934), b, t2)
	check("claw.dead_wearer_none", is_equal_approx(_loss(_skill(98934), b, t), full))
	# 没打中不钳
	_arena(1862)
	var miss := _skill(98936)
	miss.successRate = 0
	_hit(miss, a, t)
	check("claw.miss_none", _un().claws.is_empty())


# ---- 1863 粉碎 ----

func _shatter() -> void:
	_arena(1863)
	for e in lg.enemies:
		e.add_param(3, 3000.0)
		e.add_param(5, 3000.0)
	var d0 := a.param(3)
	var m0 := a.param(5)
	check("shatter.none", _pierce(t) == 0.0)
	_hit()
	_hit()
	check("shatter.once_a_turn", int(_un().layers) == 1 and is_equal_approx(_pierce(t), 0.1), _un().layers)
	check("shatter.self_90", absf(a.param(3) / d0 - 0.9) < 0.01 and absf(a.param(5) / m0 - 0.9) < 0.01, [d0, a.param(3), m0, a.param(5)])
	for i in 4:
		_turn()
		_hit(a.attack_skill() if i == 0 else _skill())
	check("shatter.max_three", int(_un().layers) == 3 and is_equal_approx(_pierce(t), 0.3) and absf(a.param(3) / d0 - 0.7) < 0.01, [_un().layers, a.param(3) / d0])
	var with := _loss(_skill(), t)
	_hit(XDB.rec("Skills", GUARD), a)
	check("shatter.guard_clears", int(_un().layers) == 0 and a.param(3) == d0 and a.param(5) == m0, [a.param(3), d0])
	var un := _un()
	un.layer_turn = lg.turn
	var without := _loss(_skill(), t)
	check("shatter.real_damage", with > without and without > 0.0, [with, without])
	_turn()
	_hit(_heal(), a)
	check("shatter.heal_none", int(_un().layers) == 0)
	_hit()
	check("shatter.first_hit_after_heal", int(_un().layers) == 1)
	_kill(a)
	a.recover_all()
	check("shatter.death_restores", a.param(3) == d0, [a.param(3), d0])
	_turn()
	_hit()
	check("shatter.again", a.param(3) < d0)
	W.finish(lg)
	check("shatter.finish_restores", a.param(3) == d0, [a.param(3), d0])
	# 无视抗性算进 40% 总上限：叠层比例调大也越不过去
	_battle()
	var ign := []
	for n in [1, 9]:
		_un().layers = n
		var row := XTianqiLedger.def_ignore_summary(a, t, 1, {"mode": "physical", "physicalDefenseRate": 1.0, "magicalDefenseRate": 1.0}, [], {}, _skill(), {"tianqi_logic": lg})
		ign.append([_pierce(t), float(row.quota_p), float(row.quota_m)])
	check("shatter.total_cap", ign[0][0] > 0.0 and ign[0][0] < 0.4 and is_equal_approx(ign[0][1], ign[0][0]) and ign[1][0] > 0.4 and is_equal_approx(ign[1][1], 0.4) and is_equal_approx(ign[1][2], 0.4), ign)
	_un().layers = 0
	_arena(1863)
	t.shield = 1e12
	_hit()
	check("shatter.shielded_counts", int(_un().layers) == 1)


# ---- 1865 圣芒 ----

func _halo() -> void:
	_arena(1865)
	check("halo.none", _is(_hit(), a, {}))
	_hit(_heal(), a)
	check("halo.self_heal_one", int(_un().halo) == 1, _un().halo)
	_hit(_heal(), a, b)
	check("halo.from_mate", int(_un().halo) == 2, _un().halo)
	_hit(_heal(), b)
	check("halo.two_a_turn", int(_un().halo) == 2, _un().halo)
	_turn()
	_hit(_heal(), b)
	_hit(_heal(), b)
	check("halo.max_three", int(_un().halo) == 3, _un().halo)
	_hit(a.attack_skill())
	check("halo.attack_keeps", int(_un().halo) == 3)
	var l := _hit(_skill(98932, 1, 2))
	var all := {}
	for e in lg.alive(lg.enemies):
		all[e] = 30
	check("halo.spent_all", _is(l, a, all) and int(_un().halo) == 0, _why(l))
	check("halo.after_none", _is(_hit(), a, {}))
	_un().halo = 2
	_blocked("halo.shielded", 20, _skill(), t)
	check("halo.shielded_spent", int(_un().halo) == 0)


# ---- 1866 戾波 ----

func _dread_wave() -> void:
	_arena(1866)
	_boss(t, false)
	_boss(t2, true)
	check("wave.fixture", not XTianqiElementEffects.effect_boss(lg, t) and XTianqiElementEffects.effect_boss(lg, t2))
	check("wave.first", _is(_hit(_skill(98933, 1, 1, 3)), a, {}))
	_hit(a.attack_skill())
	check("wave.second_attack_not_counted", _is(_hit(), a, {}))
	check("wave.other_target_own_count", _is(_hit(_skill(), t2), a, {}))
	var l := _hit()
	check("wave.third", _is(l, a, {t: 45}), _why(l))
	check("wave.stun", t.state_ids.has(W.ST_STUN) and int(t.state_turns[W.ST_STUN]) == 1, [t.state_ids, t.state_turns])
	check("wave.restart", _is(_hit(), a, {}) and int(_un().waves[t]) == 1)
	# 刚晕过：和麻痹、冰冻共用间隔，追加照打，不再晕
	t.state_ids.clear()
	_hit()
	l = _hit()
	check("wave.shared_gap", _is(l, a, {t: 45}) and not t.state_ids.has(W.ST_STUN), [_why(l), t.state_ids])
	# 护盾整段挡下也算 1 次命中：第 3 次照样追加（扣盾）、照样压首领
	_un().waves[t2] = 2
	_blocked("wave.shielded", 45, _skill(), t2)
	check("wave.shielded_counts", int(_un().waves[t2]) == 0 and int(W._st(lg).weak.get(t2, 0)) == 15)
	W._st(lg).weak.clear()
	_un().waves[t2] = 1
	# 这回合已经动过的：晕到下回合末
	var t3: XEnemy = lg.enemies[2]
	_boss(t3, false)
	lg._acted[t3] = 1
	for i in 3:
		_hit(_skill(), t3)
	check("wave.acted_next_turn", t3.state_ids.has(W.ST_STUN) and int(t3.state_turns[W.ST_STUN]) == 2, [t3.state_ids, t3.state_turns])
	# 首领：不晕，下一次出手 −15%，只一次
	var full := _loss(_skill(98934), b, t2)
	_hit(_skill(), t2)
	l = _hit(_skill(), t2)
	check("wave.boss_no_stun", _is(l, a, {t2: 45}) and not t2.state_ids.has(W.ST_STUN), _why(l))
	var weak := _loss(_skill(98934), b, t2)
	var after := _loss(_skill(98934), b, t2)
	check("wave.boss_85_once", absf(weak / full - 0.85) < 0.001 and is_equal_approx(after, full), [full, weak, after])


# ---- 1867 护佑 ----

func _aegis() -> void:
	_arena(1867)
	var c = lg.actors[2]
	var lethal := func(who) -> Array:
		who.hp = 5.0
		who.refresh_resources()
		return _hit(_skill(98934), who, t)
	_hit(_heal(98937, 8), b)
	check("aegis.one_mate", _un().aegis.get("to") != null and not is_same(_un().aegis.to, a), _un().aegis)
	# 全体治疗挑生命比例最低的队友，不含自己
	_arena(1867)
	c = lg.actors[2]
	a.hp = 10.0
	c.hp = floorf(c.mhp * 0.2)
	b.hp = floorf(b.mhp * 0.5)
	_hit(_heal(98937, 8), a)
	check("aegis.lowest", is_same(_un().aegis.get("to"), c))
	_hit(_heal(), b)
	check("aegis.moves", is_same(_un().aegis.get("to"), b))
	var l: Array = lethal.call(b)
	check("aegis.saves", b.is_alive() and absf(b.hp - (1.0 + floorf(b.mhp * 0.25))) <= 1.0, [b.hp, b.mhp])
	check("aegis.says", l.any(func(x): return x is Dictionary and str(x.get("text", "")).begins_with("护佑")))
	_hit(_heal(), b)
	check("aegis.once_each", _un().aegis.is_empty())
	lethal.call(b)
	check("aegis.second_dies", b.is_dead())
	lethal.call(c)
	check("aegis.unmarked_dies", c.is_dead())
	c.recover_all()
	# 两回合：第 2 回合还在，第 3 回合没了
	var d = lg.actors[3]
	_hit(_heal(), c)
	_turn()
	_turn()
	lethal.call(c)
	check("aegis.expires", c.is_dead())
	c.recover_all()
	_hit(_heal(), c)
	_turn()
	lethal.call(c)
	check("aegis.second_turn", c.is_alive())
	_hit(_heal(), d)
	check("aegis.team_two", _un().aegis.is_empty() and W._st(lg).saved.size() == 2)
	lethal.call(d)
	check("aegis.team_two_dies", d.is_dead())
	# 所受伤害 −8% 和词条减伤相乘后一起封顶 25%
	var one := 1.0
	for n in [0, 1, 5]:
		var it := _make(1867)
		XTianqiAffixRoll.set_affixes(it, range(n).map(func(_i): return {"key": "damage_reduction", "tier": 4, "grade": "perfect", "extra": {}}))
		_put(a, 0, it)
		var got := float(XTianqiAffixBattle.personal(a).get("damage_reduction", 1.0))
		if n == 1:
			one = got / 0.92
			check("aegis.dr_affix_real", one > 0.9 and one < 1.0, one)
		check("aegis.dr_with_%d" % n, is_equal_approx(got, maxf(0.75, 0.92 * pow(one, n))) and (n < 5 or got == 0.75), [one, got])
	_put(a, 0, _make(1867))
	# 别的免死先用；不合群的队友护不到；普通攻击不护；佩戴者倒下就没了
	_arena(1867)
	_brand(b, 5501)
	_hit(_heal(), b)
	check("aegis.no_group_single", is_same(_un().aegis.get("to"), b))  # 单独奶他可以
	_un().aegis = {}
	b.hp = 5.0
	_hit(_heal(98937, 8), b)
	check("aegis.no_group_aoe", _un().aegis.get("to") != null and not is_same(_un().aegis.to, b), _un().aegis)  # 群疗挑人：生命最低也不挑他
	_un().aegis = {}
	_brand(b, 0)
	b.recover_all()
	_hit(_heal(), a)
	check("aegis.self_none", _un().aegis.is_empty())
	_hit(_heal(), b)
	_kill(a)
	lethal.call(b)
	check("aegis.wearer_dead", b.is_dead())
	# 死期这类明写挡不住的照死；够不着致命的不消耗
	_arena(1867)
	_hit(_heal(), b)
	_hit(_skill(98934), b, t)
	check("aegis.not_lethal_keeps", not _un().aegis.is_empty() and W._st(lg).saved.is_empty())
	XTianqiQiyinEffects.doom_kill = true
	check("aegis.doom", W.aegis_guard(lg, t, b, 1e12) == 1e12)
	XTianqiQiyinEffects.doom_kill = false
	check("aegis.guard_leaves_one", W.aegis_guard(lg, t, b, 1e12) == b.hp - 1.0)
	_aegis_shield()
	_aegis_pair()


## 敌人打 who 一下，数写死（走四骑士那条直接扣血的入口）
func _smite(who, value: float) -> void:
	lg.horseman_strike(t, who, {"id": 0, "name": "T932", "animationId": 0, "damage": {"type": 1, "elementId": 0}}, value, false)


## 护佑认护盾打穿之后真要掉的血：打穿减半后死不了的不用掉；真会死的恰好留 1 点再回 25%
func _aegis_shield() -> void:
	for row in [[2500.0, false], [2998.0, false], [3000.0, true], [10000.0, true]]:  # 盾 1000 打穿后余下减半：1500→750，1998→999，2000→1000，9000→4500；生命 1000
		_arena(1867)
		_hit(_heal(), b)
		b.hp = 1000.0
		b.shield = 1000.0
		_smite(b, row[0])
		var real := floorf((row[0] - 1000.0) * (1.0 - XShieldLedger.reduction()))
		var want: float = 1.0 + floorf(b.mhp * 0.25) if row[1] else 1000.0 - real
		check("aegis.shield_%d" % int(row[0]), b.is_alive() and b.shield == 0.0 and b.hp == want and W._st(lg).saved.size() == (1 if row[1] else 0) and _un().aegis.is_empty() == row[1], [b.hp, want, W._st(lg).saved.size()])


## 两个人同戴：各护一人，全队合计还是 2 次；过了 85% 的「一条命」挡得下、不回血
func _aegis_pair() -> void:
	_arena(1867)
	_put(b, 0, _make(1867))
	_battle()
	var c = lg.actors[2]
	var d = lg.actors[3]
	var die := func(who) -> void:
		who.shield = 0.0
		_smite(who, who.hp + 1e9)
	_hit(_heal(), c)
	_hit(_heal(), d, b)
	check("aegis.pair_marks", is_same(_un().aegis.get("to"), c) and is_same(_un(b).aegis.get("to"), d))
	W._st(lg).saved.append(lg.actors[1])  # 前面已经用掉 1 次，两个人手上还各挂着一个
	die.call(c)
	check("aegis.pair_first", c.is_alive() and W._st(lg).saved.size() == 2)
	die.call(d)
	check("aegis.pair_team_two", d.is_dead() and W._st(lg).saved.size() == 2, [d.hp, W._st(lg).saved.size()])
	_arena(1867)
	_brand(b, 8600)
	check("aegis.one_life_fixture", XTianqiBrand.blocks_revive(b))
	_hit(_heal(), b)
	b.shield = 0.0
	_smite(b, b.hp + 1e9)
	var said: Array = W._st(lg).logs  # 逆命境底自己会回血，所以看护佑有没有记回血，不看最后的生命
	check("aegis.one_life_no_heal", b.is_alive() and W._st(lg).saved.size() == 1 and said.size() == 1 and str(said[0].type) == "battle_text", [b.hp, said])
	_brand(b, 0)
	for id in [193, 969]:  # 不灭、破阵——转化：本来就不会倒，护佑留着；状态没了照常挡
		_arena(1867)
		_hit(_heal(), b)
		b.shield = 0.0
		b.add_state(id)
		_smite(b, b.hp + 1e9)
		check("aegis.immune_%d_kept" % id, b.state_ids.has(id) and b.hp <= 0.0 and b.is_alive() and W._st(lg).saved.is_empty() and is_same(_un().aegis.get("to"), b), [b.hp, b.state_ids, W._st(lg).saved.size()])
		b.remove_state(id)
		b.hp = 1000.0
		_smite(b, 1e9)
		check("aegis.immune_%d_gone_saves" % id, b.is_alive() and b.hp > 1.0 and W._st(lg).saved.size() == 1, [b.hp, W._st(lg).saved.size()])


# ---- 1868 余火 ----

func _ember() -> void:
	_arena(1868)
	var l := _hit()
	check("ember.lights", _is(l, a, {}) and W.burning(t), _why(l))
	l = _hit()
	check("ember.burst", _is(l, a, {t: 35}) and not W.burning(t), _why(l))
	l = _hit()
	check("ember.relight", _is(l, a, {}) and W.burning(t))
	l = _hit()
	check("ember.gap_same_turn", _is(l, a, {}) and W.burning(t), _why(l))
	_turn()
	check("ember.gap_next_turn", _is(_hit(), a, {}))
	_turn()
	check("ember.after_two", _is(_hit(), a, {t: 35}))
	# 每个敌人各算各的；普攻不点火也不燃尽
	_hit(_skill(), t2)
	check("ember.per_target", _is(_hit(_skill(), t2), a, {t2: 35}))
	_turn()
	_turn()
	_hit(a.attack_skill())
	check("ember.attack_none", not W.burning(t))
	# 队友点的灼烧也认
	W._ignite(lg, b, t, 1000.0)
	check("ember.mate_fire", W.burning(t) and _is(_hit(), a, {t: 35}))
	_turn()
	_turn()
	W._ignite(lg, b, t, 1000.0)
	_blocked("ember.shielded", 35, _skill(), t)
	check("ember.shielded_out", not W.burning(t))


# ---- 1869 焚魂 ----

func _soul_burn() -> void:
	_arena(1869)
	var d := _loss(_skill(), t)
	var at := func(pct: float) -> void:
		t.hp = floorf(t.mhp * pct / 100.0) + floorf(d / 2.0)
		t.refresh_resources()
	check("soul.none", _un().lines.get(t, []) == [])
	at.call(75.0)
	var l := _hit()
	check("soul.75", _is(l, a, {t: 45}), _why(l))
	at.call(50.0)
	l = _hit()
	check("soul.once_a_turn", _is(l, a, {}), _why(l))
	_turn()
	at.call(50.0)
	check("soul.used_line", _is(_hit(), a, {}))
	at.call(25.0)
	l = _hit(a.attack_skill())
	for k in 10:
		if not _direct(l, a, t).all(func(x): return x == 0.0):
			break
		l = _hit(a.attack_skill())
	check("soul.attack_25", _extra(l).size() == 1 or t.hp > t.mhp * 0.25, _why(l))
	_turn()
	at.call(75.0)
	check("soul.healed_no_repeat", _is(_hit(), a, {}))
	# 被护盾挡下的没掉血，不算过线，那道线也不用掉；半挡的按真掉的血认线、按扣盾前的数追加
	_un().lines.clear()
	_turn()
	at.call(75.0)
	_blocked("soul.shielded_no_line", 0, _skill(), t)
	check("soul.shielded_line_kept", _un().lines.get(t, []) == [])
	t.hp = floorf(t.mhp * 0.75) + 100.0
	t.refresh_resources()
	t.shield = 1000.0
	l = _hit()
	check("soul.half_shielded", _un().lines.get(t, []) == [75] and _extra(l).size() == 1 and _extra(l)[0][1] == floorf(d * 0.45) and _sum(_direct(l, a, t)) < d, [d, _why(l)])
	# 一下打穿两道：只追加一次，两道都用掉
	var d2 := _loss(_skill(), t2)
	var big := _skill(98970)
	big.damage.formulaProgram.steps[0].value.value = 100000.0 * 0.4 * t2.mhp / d2
	big.damage.formulaProgram.source.sha256 = "t932_big"
	big.damage.formula = "t932_big"
	t2.hp = floorf(t2.mhp * 0.76)
	_un().lines.clear()
	_turn()
	l = _hit(big, t2)
	check("soul.two_lines_once", _is(l, a, {t2: 45}) and _un().lines.get(t2, []) == [50, 75], [_why(l), _un().lines, t2.hp / t2.mhp])


## 主段就把人打死、没有追加：这回合的次数、圣芒的缕数、拔枪的过热都不动，下一名照样触发
func _killed_keeps() -> void:
	_arena(1869)
	var d := _loss(_skill(), t2)
	var heavy := _skill(98991)  # 靶子血厚，要够重才能一下跨过 25% 又打死
	heavy.damage.formulaProgram.steps[0].value.value = 1e13
	t.hp = floorf(t.mhp * 0.3)
	var l := _hit(heavy)
	check("soul.kill_crossed", t.is_dead() and _un().lines.get(t, []) == [25], [_un().lines.get(t, []), _why(l)])
	check("soul.kill_none", _extra(l).is_empty() and int(_un().used_turn) != lg.turn, _why(l))
	t2.hp = floorf(t2.mhp * 0.75) + floorf(d / 2.0)
	check("soul.kill_keeps_turn", _is(_hit(_skill(), t2), a, {t2: 45}))
	_arena(1862)
	_hit(_skill(98934), a, t)
	_hit(_skill(98934), a, t2)
	t.hp = 1.0
	l = _hit()
	check("claw.kill_none", t.is_dead() and _extra(l).is_empty(), _why(l))
	check("claw.kill_keeps_turn", _is(_hit(_skill(), t2), a, {t2: 22}))
	_arena(1865)
	_un().halo = 2
	t.hp = 1.0
	l = _hit()
	check("halo.kill_keeps", t.is_dead() and _extra(l).is_empty() and int(_un().halo) == 2, _why(l))
	check("halo.kill_next", _is(_hit(_skill(), t2), a, {t2: 20}) and int(_un().halo) == 0)
	_arena(1859)
	t.hp = 1.0
	l = _hit(_skill(XUAN))
	check("draw.kill_not_hot", t.is_dead() and _extra(l).is_empty() and int(_un().heat) == 0, _why(l))
	check("draw.kill_next", _is(_hit(_skill(XUAN), t2), a, {t2: 30}))


# ---- 1870 默风 ----

func _silent_wind() -> void:
	_arena(1870)
	var fan := _skill(FAN)
	var xuan := _skill(XUAN)
	_hit(fan)
	check("wind.first_none", int(_un().wind) == 0)
	_hit(xuan)
	check("wind.not_first_action", int(_un().wind) == 0)
	_turn()
	_hit(xuan)
	check("wind.same_none", int(_un().wind) == 0)
	for i in 2:
		_turn()
		_hit(fan if i == 0 else xuan)
	check("wind.two", int(_un().wind) == 2 and int(_un().silent_turn) == 0, _un().wind)
	var full := _loss(_skill(98939), t)
	check("wind.can_tian", not W.blocks(lg, a, _skill(TIAN)))
	_turn()
	lg.current_order.clear()
	_hit(fan)
	check("wind.again", int(_un().wind) == 0 and lg.current_order.size() == 1 and is_same(lg.current_order[0], a), [_un().wind, lg.current_order.size()])
	check("wind.no_tian", W.blocks(lg, a, _skill(TIAN)) and not W.blocks(lg, a, fan) and not lg.can_use(a, _skill(TIAN)))
	var hp := t.hp
	var l := _hit(_skill(98939))
	check("wind.half", absf((hp - t.hp) / full - 0.5) < 0.001 and is_equal_approx(_sum(_direct(l, a, t)), hp - t.hp), [full, hp - t.hp, _why(l)])
	check("wind.no_chain", int(_un().wind) == 0 and int(_un().silent_turn) == 0 and lg.current_order.size() == 1)
	check("wind.third_full", is_equal_approx(_loss(_skill(98939), t), full) and not W.blocks(lg, a, _skill(TIAN)))
	# 选普攻、变招打出别的招：按打出来的那一招比
	_un().wind = 0
	var form: Dictionary = a.attack_skill().duplicate(true)
	form.note = "<ChangeTo[0951]: Math.random() < 2>"
	_turn()
	_hit(_skill(951))
	_un().wind = 0
	_turn()
	_hit(form)
	check("wind.attack_form_same", int(_un().wind) == 0 and int(_un().last_skill) == 951, [_un().wind, _un().last_skill])
	# 治疗也减半；再动那次不引出别的再动
	for w in [false, true]:
		b.hp = floorf(b.mhp * 0.1)
		if w:
			_un().silent_turn = lg.turn
		var was: float = b.hp
		_hit(_heal(), b)
		if not w:
			full = b.hp - was
		else:
			check("wind.heal_half", full > 0.0 and absf((b.hp - was) / full - 0.5) < 0.001, [full, b.hp - was])
	_silent_channels()
	_un().silent_turn = lg.turn
	W.act_begin(lg, a, fan)
	check("wind.blocks_extra", not XTianqiLedger.take_extra(lg, a, "t932_probe") and XTianqiLedger.take_extra(lg, b, "t932_probe"))
	W.act_end(lg, false, true)
	check("wind.extra_back", XTianqiLedger.take_extra(lg, a, "t932_probe"))


## 默风再动那次，这一招的每条加血通道都减半；回魔、回 TP、护盾不减。每条平时、再动各跑一次
func _silent_channels() -> void:
	var run := func(sk: Dictionary, target, quiet: bool) -> Array:
		_battle()
		for m in lg.actors:
			m.hp = floorf(m.mhp * 0.1)
			m.mp = 0.0
			m.tp = 0.0
			m.shield = 0.0
			m.cooldowns.clear()
		b.hp = floorf(b.mhp * 0.05)
		_un().silent_turn = lg.turn if quiet else 0
		var was: Array = lg.actors.map(func(m): return [m.hp, m.mp, m.tp, m.shield])
		_hit(sk, target)
		var out := []
		for i in lg.actors.size():
			var m = lg.actors[i]
			out.append([m.hp - was[i][0], m.mp - was[i][1], m.tp - was[i][2], m.shield - was[i][3]])
		return out
	var half := func(x: float, y: float) -> bool: return x > 1.0 and absf(y - x / 2.0) <= 1.0
	var pct := _skill(98981, 0, 7)
	pct.effects = [{"code": 11, "dataId": 0, "value1": 0.2, "value2": 0}, {"code": 12, "dataId": 0, "value1": 0.2, "value2": 0}, {"code": 13, "dataId": 0, "value1": 20, "value2": 0}]
	var x: Array = run.call(pct, b, false)
	var y: Array = run.call(pct, b, true)
	check("wind.code11_half", half.call(x[1][0], y[1][0]), [x[1], y[1]])
	check("wind.mp_tp_full", x[1][1] > 0.0 and y[1][1] == x[1][1] and x[1][2] >= 20.0 and y[1][2] == x[1][2], [x[1], y[1]])
	var all := _skill(98982, 0, 8)
	all.effects = pct.effects
	x = run.call(all, b, false)
	y = run.call(all, b, true)
	check("wind.code11_aoe_half", range(x.size()).all(func(i): return half.call(x[i][0], y[i][0])), [x, y])
	for id in [5874, 1173, 5571]:  # 真的治疗技
		x = run.call(XDB.rec("Skills", id), b, false)
		y = run.call(XDB.rec("Skills", id), b, true)
		check("wind.real_%d_half" % id, range(x.size()).any(func(i): return x[i][0] > 1.0) and range(x.size()).all(func(i): return x[i][0] <= 1.0 or half.call(x[i][0], y[i][0])), [x, y])
	# 动作序列直接改生命、技能行 self_heal／hp_equalize：在再动那一次的行动里直接调
	var direct := func(quiet: bool, what: Callable) -> void:
		_battle()
		_un().silent_turn = lg.turn if quiet else 0
		W.act_begin(lg, a, _skill())
		what.call()
		W.act_end(lg, false, true)
	var got := {}
	for quiet in [false, true]:
		direct.call(quiet, func():
			b.hp = 1000.0
			lg.sequence_gain(b, "HP", 5000.0, a)
			var up: float = b.hp - 1000.0
			b.hp = 1000.0
			lg.sequence_gain(b, "HP", 5000.0, b)  # 别人给的不减
			var other: float = b.hp - 1000.0
			t.shield = 0.0
			var th: float = t.hp
			lg.sequence_gain(t, "HP", -5000.0, a)
			var hit: float = th - t.hp
			a.hp = 100000.0
			lg.sequence_gain(a, "HP", -5000.0, a)  # 自己付的不减
			got[quiet] = [up, other, hit, 100000.0 - a.hp])
	check("wind.sequence_half", half.call(got[false][0], got[true][0]) and got[false][1] == got[true][1] and half.call(got[false][2], got[true][2]) and got[false][3] == got[true][3], got)
	for quiet in [false, true]:
		direct.call(quiet, func():
			a.hp = 1000.0
			XTianqiSkills._self_heal(a, XDB.rec("Skills", 7120), lg)
			var self_up: float = a.hp - 1000.0
			for m in lg.actors:
				m.hp = m.mhp
			b.hp = 1000.0
			var ahp: float = a.hp
			XTianqiSkills._hp_equalize(lg, a, XDB.rec("Skills", 2584))
			got[quiet] = [self_up, b.hp - 1000.0, ahp - a.hp])
	check("wind.self_heal_half", half.call(got[false][0], got[true][0]), got)
	check("wind.equalize_half", half.call(got[false][1], got[true][1]) and got[false][2] == got[true][2], got)
	# 道具加血减半（卡面写的是再动期间）；加护盾不减
	x = run.call(XDB.rec("Items", 1), b, false)
	y = run.call(XDB.rec("Items", 1), b, true)
	check("wind.item_half", half.call(x[1][0], y[1][0]), [x[1], y[1]])
	x = run.call(XDB.rec("Skills", 5648), a, false)
	y = run.call(XDB.rec("Skills", 5648), a, true)
	check("wind.shield_full", x[1][3] > 1.0 and range(x.size()).all(func(i): return x[i][3] == y[i][3]), [x, y])
	# 露茜催花
	for quiet in [false, true]:
		direct.call(quiet, func():
			b.hp = 1000.0
			XTianqiWeakB2.heal_once(lg, a, b, 5000.0)
			got[quiet] = b.hp - 1000.0)
	check("wind.lucy_half", half.call(got[false], got[true]), got)
	# 里德天道、咩咩子奥义：换本人拿默风，真的放那一招
	_join(XTianqiReid.ACTOR)
	x = run.call(XDB.rec("Skills", XTianqiReid.HEAVEN), t, false)
	y = run.call(XDB.rec("Skills", XTianqiReid.HEAVEN), t, true)
	check("wind.reid_half", x[0][0] >= floorf(b.mhp * 0.1) - 1.0 and range(x.size()).all(func(i): return half.call(x[i][0], y[i][0])), [x, y])
	_join(XTianqiMiemiezi.ACTOR)
	for quiet in [false, true]:
		_battle()
		_un().silent_turn = lg.turn if quiet else 0
		for e in lg.enemies:
			XTianqiMiemiezi.set_lacer(lg, e, 2)
		a.hp = 1000.0
		_hit(XDB.rec("Skills", XTianqiMiemiezi.MM_KING_DIVE), t)
		got[quiet] = a.hp - 1000.0
	check("wind.miemiezi_half", got[false] >= a.mhp * 0.02 and half.call(got[false], got[true]), got)
	XTianqiPlaceholders.unlock_override = {}
	_arena(1870)
	_battle()


## 让 id 这名角色站第一个、主手拿默风，重开一场。他们是超强者，要炼狱的新局才上得了场
func _join(id: int) -> void:
	XTianqiPlaceholders.unlock_override = {id: true}  # 还没开放的角色，这里临时放开
	s = XTianqi.start_new_game(3, "lianyu", [8, 9, 10])
	XTianqi.take_pending()
	XState.current = s
	s.map_id = 4
	s.party.clear()
	s.battle_slots.clear()
	for k in [id, 8, 9]:
		XTianqi._joining = true
		s.add_actor(k)
		XTianqi._joining = false
		var m := s.actor(k)
		m.keep_unequippable = true
		m.change_level_mv(80)
		m.add_param(0, 10000000.0)
		m.recover_all()
	a = s.actor(id)
	b = s.actor(8)
	_put(a, 0, _make(1870))
	_put(a, 1, null)
	_battle()
	check("wind.join_%d" % id, lg.actors.size() == 3 and is_same(lg.actors[0], a) and is_same(lg.actors[1], b) and not W.fx(a, "silent_wind").is_empty(), lg.actors.size())


# ---- 8315 压浪、8316 候雷 ----

func _tide() -> void:
	_arena(8315)
	for row in [[0.0, 0], [9.0, 0], [10.0, 2], [55.0, 10], [100.0, 20]]:
		a.tp = row[0]
		var l := _hit()
		check("tide.tp_%d" % int(row[0]), _is(l, a, {t: row[1]} if row[1] > 0 else {}), _why(l))
	a.tp = 100.0
	check("tide.attack_none", _is(_hit(a.attack_skill()), a, {}))
	a.tp = 50.0
	var pay := _skill()
	pay.tpCost = 50
	check("tide.before_cost", _is(_hit(pay), a, {t: 10}))
	a.tp = 100.0
	_blocked("tide.shielded", 20, _skill(), t)


func _await_thunder() -> void:
	_arena(8316)
	for id in [FAN, XUAN, TIAN, 951, 130, 131, 132]:
		a.learn_skill(id)
	var list := lg.battle_skills(a)
	check("await.fixture", list.size() >= 4, list.size())
	a.cooldowns.clear()
	a.warmups.clear()
	check("await.none", _is(_hit(), a, {}))
	for n in [1, 2, 3, 4]:
		a.cooldowns.clear()
		for i in n:
			a.cooldowns[int(list[i].id)] = 5
		var l := _hit()
		check("await.cd_%d" % n, _is(l, a, {t: mini(n * 7, 21)}), _why(l))
	a.cooldowns.clear()
	a.cooldowns[int(list[0].id)] = 5
	W.act_begin(lg, a, list[0])
	check("await.own_not_counted", int(W._st(lg).frames[-1].snap) == 0)
	W.act_end(lg, false, true)
	check("await.attack_none", _is(_hit(a.attack_skill()), a, {}))


# ---- 共用规则 ----

func _shared() -> void:
	# 追加不给 TP、不多抽随机数、敌人多掉的恰好是追加：开关同种子
	var seen := []
	for on in [true, false]:
		W.ENABLED = on
		_no = 700
		_arena(8315)
		a.tp = 60.0
		var hp := t.hp
		var l := _hit()
		seen.append([_direct(l, a, t), a.tp, hp - t.hp, _sum(_extra(l).map(func(x): return x[1])), lg._float("t932_probe")])
	W.ENABLED = true
	check("shared.no_tp_no_rng", seen[0][0] == seen[1][0] and seen[0][1] == seen[1][1] and seen[0][4] == seen[1][4], seen)
	check("shared.extra_is_all", seen[0][3] > 0.0 and seen[1][3] == 0.0 and seen[0][2] - seen[1][2] == seen[0][3], seen)
	# 再次释放：不算命中次数，也不吃追加
	_arena(1866)
	var it := _make(1866)
	XTianqiAffixRoll.set_affixes(it, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}])
	_put(a, 0, it)
	_battle()
	var bad := []
	var replayed := 0
	for k in 60:
		var l := _hit()
		if _direct(l, a, t).size() >= 2:
			replayed += 1
		if (not _extra(l).is_empty()) != (k % 3 == 2):
			bad.append([k, _why(l)])
	check("shared.recast_not_counted", replayed > 0 and bad.is_empty(), [replayed, bad.slice(0, 2)])
	# 默风再动那次不再次释放
	it = _make(1870)
	XTianqiAffixRoll.set_affixes(it, [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}])
	_put(a, 0, it)
	_battle()
	replayed = 0
	for k in 60:
		_un().silent_turn = lg.turn
		if _direct(_hit(), a, t).size() >= 2:
			replayed += 1
	check("shared.silent_no_recast", replayed == 0, replayed)
	# 换武器、倒下、收场都清
	_arena(1865)
	_hit(_heal(), a)
	var keep: Dictionary = a.equips[0]
	_put(a, 0, _make(8315))
	_hit(_heal(), a)
	_put(a, 0, keep)
	check("shared.swap_clears", int(_un().halo) == 0)
	_hit(_heal(), a)
	_kill(a)
	a.recover_all()
	check("shared.death_clears", int(_un().halo) == 0)
	# 副手不生效
	_put(a, 1, keep)
	_put(a, 0, _make(8315))
	_hit(_heal(), a)
	check("shared.offhand_none", int(_un().halo) == 0 and W.fx(a, "halo").is_empty())
	lg.end_battle(0)
	check("shared.finish_clears", not lg.has_meta(W.META))


## 命中后夹进来的附伤不混进主段：副手穿云弩的附伤在直接命中收尾之前打出来，打护盾时也不算进「扣盾前的伤害」。
## 双手武器真局里戴不上副手，这里直接放进去，只为把每条读账的特效都过一遍
func _derived28() -> void:
	var rows := [
		[1859, 30, "draw", func(): pass],
		[1862, 22, "claw", func(): _hit(_skill(98934), a, t)],
		[1865, 10, "halo", func(): _un().halo = 1],
		[1866, 45, "wave", func(): _un().waves[t] = 2],
		[1868, 35, "ember", func(): W._ignite(lg, b, t, 1000.0)],
		[8315, 20, "tide", func(): a.tp = 100.0],
		[8316, 7, "await", func():
			for id in [FAN, XUAN, TIAN, 951, 130, 131, 132]:
				a.learn_skill(id)
			a.cooldowns.clear()
			a.warmups.clear()
			a.cooldowns[int(lg.battle_skills(a)[0].id)] = 5],
	]
	for row in rows:
		for sh in [0.0, 1e12]:
			_arena(row[0])
			_offhand("chuanyunnu")
			var got := {}
			for fx in [false, true]:
				for bolt in [false, true]:  # 自己没护盾，穿云弩不附伤；有护盾才附
					_battle()
					row[3].call()
					a.shield = 100000.0 if bolt else 0.0
					t.shield = sh
					var hp: float = t.hp
					var sk := _skill(XUAN) if row[2] == "draw" else _skill()
					if fx:
						_hit(sk)
					else:
						_bare(func(): _hit(sk))
					got[[fx, bolt]] = (hp - t.hp) if sh == 0.0 else (sh - t.shield)
			var d: float = got[[false, false]]
			var add := floorf(d * row[1] / 100.0)
			check("derived.%s_%s" % [row[2], "shield" if sh > 0.0 else "bare"], add > 0.0 and got[[false, true]] > d and got[[true, false]] == d + add and got[[true, true]] == got[[false, true]] + add, got)
	# 龙咬记的账、灼瞳点火的底子、焚魂的追加
	for sh in [0.0, 1e12]:
		var tag := "shield" if sh > 0.0 else "bare"
		_arena(1860)
		_offhand("chuanyunnu")
		var book := []
		for bolt in [false, true]:
			_battle()
			a.shield = 100000.0 if bolt else 0.0
			t.shield = sh
			var hp: float = t.hp
			_hit()
			book.append([W._st(lg).dealt[t][a], (hp - t.hp) if sh == 0.0 else (sh - t.shield)])
		check("derived.bite_%s" % tag, book[0][0] > 0.0 and book[1][0] == book[0][0] and book[1][1] > book[0][1], book)
		_arena(1858)
		_offhand("chuanyunnu")
		book.clear()
		for bolt in [false, true]:
			_battle()
			a.shield = 100000.0 if bolt else 0.0
			t.shield = sh
			var hp: float = t.hp
			_hit()
			book.append([XTianqiElementEffects._unit(XTianqiElementEffects._fx(lg), t).dot.get("burn", {}).get("tick", 0.0), (hp - t.hp) if sh == 0.0 else (sh - t.shield)])
		check("derived.eye_%s" % tag, book[0][0] > 0.0 and book[1][0] == book[0][0] and book[1][1] > book[0][1], book)
	_arena(1869)
	_offhand("chuanyunnu")
	var half := []
	for bolt in [false, true]:
		_battle()
		a.shield = 100000.0 if bolt else 0.0
		t.hp = floorf(t.mhp * 0.75) + 100.0
		t.refresh_resources()
		t.shield = 1000.0
		half.append(_extra(_hit()).map(func(x): return x[1]))
	check("derived.soul_half", half[0].size() == 1 and half[0][0] > 0.0 and half[1] == half[0], half)


## 西游档：这 12 把旧武器照原记录，没有本场数据、没有特效；开关两边同种子逐项相同
func _xiyou28() -> void:
	for id in [1861, 1863, 1867, 1870]:
		var seen := []
		var it := {}
		for on in [true, false]:
			W.ENABLED = on
			_no = 900 + id
			_arena(0, false)
			if it.is_empty():
				it = XGear.create("weapon", id, s)  # 两边同一把，底子浮动只掷一次
			_put(a, 0, it.duplicate(true))
			check("xiyou28.%d.original_%s" % [id, on], is_same(XDB.rec("Weapons", id), XDB.table("Weapons")[id]) and not lg.has_meta(W.META) and W.held(a).is_empty())
			var out := [a.param(2), a.param(3), a.param(4)]
			for k in 10:
				var l := _hit(_skill() if k % 3 == 0 else (a.attack_skill() if k % 3 == 1 else _heal()), t if k % 3 != 2 else b)
				l.append_array(_hit(_skill(98934), a, t))
				l.append_array(_hit(_skill(98934), b, t))
				out.append([_why(l), t.hp, a.hp, b.hp, a.tp])
				l = lg.end_turn()
				lg.start_turn()
			out.append(lg._float("t932_probe"))
			seen.append(JSON.stringify(out))
		W.ENABLED = true
		check("xiyou28.%d.same_seed" % id, seen[0] == seen[1], [seen[0].left(400), seen[1].left(400)])
