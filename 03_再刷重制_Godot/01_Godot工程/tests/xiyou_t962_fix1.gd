extends Node
## 【cc·T962 返修 1·未经审查】小o 复核退回项的专项：
## - 猛击之伤 43（猛烈之裤）：施加者＝出招的人，面板部分按他的物攻、生命部分对首领封顶；施加者倒下照算；两人先后挂按最后挂的人算一跳
## - 自动战斗估伤：XSmartAI 选招用的合计（total_damage）和不暴击估值，对实战多次施放的均值
## - 伊莉雅「拜托了,另一个我」逐敌五段、元素集齐按次数叠层；书版圣灵剑法 6126 随 6132 加段；三心法只加伤不加段
## - 装备给的招（乱披风）留熟练度：脱下、存读后招不在、熟练度在

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const T928 := preload("res://tests/tools/t928_gear_measure.gd")
const DMG := [1, 5]

var passed := 0
var total := 0


func _check(name: String, ok: bool, detail = "") -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("✗ ", name, " :: ", str(detail).left(900))


func _ready() -> void:
	_run.call_deferred()


func _wear(a: XActor, keys: Array) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	var slots := a.equip_slots()
	for k in keys:
		var it := T928.item_of(str(k))
		for i in slots.size():
			if int(slots[i]) == int(it.etypeId) and a.equips[i] == null:
				a.equips[i] = it
				break
	a.param_mark_dirty()
	a.refresh_passive()


func _join(s: XState, id: int, lv: int) -> XActor:
	if not s.actors.has(id):
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
	var a: XActor = s.actor(id)
	a.keep_unequippable = true
	a.change_level(lv)
	return a


func _team(s: XState, ids: Array) -> void:
	s.party.assign(ids)
	s.battle_slots.assign(ids)


func _battle(s: XState, troop: int, hp_mult := 1.0, seed_s := "0000000000000962") -> XBattleLogic:
	XEnemy.measure_hp_mult = hp_mult
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create(seed_s))
	for e in lg.enemies:
		e.param_mark_dirty()
		e.param_refresh()
		e.hp = e.mhp
		e.eva = 0.0
		e.cnt = 0.0
	return lg


func _fresh(a: XActor) -> void:
	for st in a.state_ids.duplicate():
		a.remove_state(st)
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 100
	a.cooldowns.clear()


func _foes(lg: XBattleLogic) -> Array:
	return lg.enemies.filter(func(x): return not x.hidden)


func _heal_foes(lg: XBattleLogic) -> void:
	for e in _foes(lg):
		for st in e.state_ids.duplicate():
			e.remove_state(st)
		e.hp = e.mhp


## 只跳 43 这一条，返回扣血
func _tick43(lg: XBattleLogic, e) -> float:
	e.remove_meta(XTianqiCombat.META_DOT_USED)
	var hp0: float = e.hp
	XExtDot._one(lg, lg._operation_resources(e), e, XDB.rec("States", 43), [])
	return hp0 - e.hp


func _hits(logs: Array, a) -> Array:
	return logs.filter(func(r): return r is Dictionary and r.get("type") == "hit" and not is_same(r.get("target"), a))


func _run() -> void:
	var kit := Kit.new("t962_fix1")
	XConfig.ensure_loaded()
	XUiSkin.FORCE = true
	var s := Kit.new_game("jianxian", "war", 962)
	s.map_id = 4
	XState.current = s
	_bash(s)
	_estimate(s)
	_illya(s)
	_sword(s)
	_mastery(kit, s)
	XEnemy.measure_hp_mult = 1.0
	kit.teardown()
	print('TEST_RESULT={"passed":%d,"total":%d}' % [passed, total])
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 猛击之伤 ----
func _bash(s: XState) -> void:
	var a := _join(s, int(s.party[0]), 30)
	var b := _join(s, int(s.party[1]), 30)
	for x in [a, b]:
		if not x.skill_ids.has(459):
			x.learn_skill(459)
		_wear(x, ["armor:506"])
	_team(s, [int(a.actor_id), int(b.actor_id)])
	var dot: Dictionary = XDB.rec("States", 43).dot
	var var0 = dot.get("variance", 20)
	dot["variance"] = 0  # 去掉浮动，数字对得到个位
	for troop in [22, 23]:
		var lg := _battle(s, troop)
		var t = _foes(lg)[0]
		var budget := XTianqiCombat.boss_dot_budget(t)
		var want := func(x: XActor) -> float:
			var life := floorf(t.mhp * 0.15)
			if budget >= 0.0:
				life = minf(life, budget)
			return life + x.atk * 7.0 - t.def * 2.0
		var cast := func(x: XActor) -> void:
			_fresh(x)
			lg.act(x, XDB.rec("Skills", 459), t)
			for e in _foes(lg):
				e.hp = e.mhp
		_heal_foes(lg)
		cast.call(a)
		var all_on := _foes(lg).all(func(e): return e.is_state_affected(43) and e.state_origins.has(43) and is_same(e.state_origins[43].get_ref(), a))
		_check("43.%d 全体挂上且施加者是出招的人" % troop, all_on and XImportedBalance.acting_battler() == null, all_on)
		var t1 := _tick43(lg, t)
		_check("43.%d 面板按施加者物攻、生命部分照规矩" % troop, absf(t1 - want.call(a)) <= 2.0, [t1, want.call(a), a.atk, t.atk, t.def, t.mhp, budget])
		if troop == 22:
			_check("43 首领有预算，生命部分不越额", budget > 0.0 and absf(XTianqiCombat.dot_budget_used(t) - budget) <= 1.0, [budget, XTianqiCombat.dot_budget_used(t)])
		else:
			_check("43 小怪不封顶", budget < 0.0, budget)
		t.hp = t.mhp
		_check("43.%d 选招估的一跳和实跳一致" % troop, absf(XExtDot.expected_tick(lg, a, t, 43) - t1) <= 2.0, [XExtDot.expected_tick(lg, a, t, 43), t1])
		if troop == 22:
			var rec_before: float = t.rec
			t.add_state(53)
			var rec_wounded: float = t.rec
			var wounded_tick := _tick43(lg, t)
			_check("猛击之伤：重伤降低受疗但不改变持续扣血",
				rec_wounded < rec_before and t1 > 0.0 and is_equal_approx(wounded_tick, t1),
				[rec_before, rec_wounded, t1, wounded_tick])
			t.remove_state(53)
			t.hp = t.mhp
		var atk0 := a.atk
		a.change_level(50)
		a.param_mark_dirty()
		a.param_refresh()
		var t2 := _tick43(lg, t)
		_check("43.%d 施加者换攻击，数字跟着变" % troop, a.atk > atk0 and absf((t2 - t1) - (a.atk - atk0) * 7.0) <= 2.0, [t1, t2, atk0, a.atk])
		t.hp = t.mhp
		# 同回合第二个人再挂：同一状态不叠层，后挂的接管，只跳一次
		cast.call(b)
		var t3 := _tick43(lg, t)
		_check("43.%d 两人先后挂：按后挂的人算一跳" % troop, t.state_ids.count(43) == 1 and is_same(t.state_origins[43].get_ref(), b) \
			and absf(t3 - want.call(b)) <= 2.0 and absf(t3 - t2) > 10.0, [t3, want.call(b), t2])
		t.hp = t.mhp
		# 施加者倒下：回合末真跑一遍
		b.hp = 0.0
		b.add_state(1)
		var diag0 := XExtDot.diagnostics.size()
		var logs := lg.end_turn()
		var got: float = t.mhp - t.hp
		_check("43.%d 施加者中途倒下，不报错不归零" % troop, b.is_dead() and absf(got - want.call(b)) <= 2.0 and XExtDot.diagnostics.size() == diag0, [got, want.call(b), logs is Array])
		b.remove_state(1)
		a.change_level(30)
		a.param_mark_dirty()
		a.param_refresh()
		lg.end_battle(1)
	dot["variance"] = var0


# ---- 自动战斗估伤 ----
func _estimate(s: XState) -> void:
	var a := _join(s, int(s.party[0]), 60)
	var jx := _join(s, 47, 50)
	for id in [3913, 5099]:
		jx.learn_skill(id)
	var mult := 1000.0
	for c in [
		["488+574 格斗天王", a, ["armor:488", "armor:574"], 463, 1.0],
		["1052 风动法帽", a, ["armor:1052"], 787, 1.0],
		["1008+1052 肆虐之风", a, ["armor:1008", "armor:1052"], 787, 1.0],
		["491 影子兜帽", a, ["armor:491"], 448, 1.0],
		["196 锋芒", a, ["weapon:196"], 122, 1.0],
		["506 猛烈之裤", a, ["armor:506"], 459, 1.0],
		["472 乱披风", a, ["weapon:472"], 2260, 1.0],
		["冰雪丝绸", a, ["armor:932", "armor:933"], 785, 1.0],
		["自然先知", a, ["armor:1597", "armor:1598"], 951, 1.0],
		["大地祭祀·满血", a, ["armor:1576", "armor:1577"], 950, 1.0],
		["大地祭祀·两成血", a, ["armor:1576", "armor:1577"], 950, 0.2],
		["1100 灾厄", a, ["weapon:1100"], 939, 1.0],
		["搏命 5099", jx, [], 3913, 1.0],
		["搏命 5105 全体", jx, [], 3913, 1.0],
	]:
		var u: XActor = c[1]
		var sid: int = c[3]
		_team(s, [int(u.actor_id)])
		if u == jx:
			if str(c[0]).contains("5105"):
				jx.learn_skill(5105)
			else:
				jx.forget_skill(5105)
		elif sid != 2260 and not u.skill_ids.has(sid):
			u.learn_skill(sid)
		_wear(u, c[2])
		for troop in [22, 23]:
			var lg := _battle(s, troop, mult)
			var foes := _foes(lg)
			var t = foes[0]
			var sk := XDB.rec("Skills", sid)
			var masteries := [u.mastery_group.duplicate(true), u.mastery_levels.duplicate(), u.mastery_uses.duplicate()]
			_fresh(u)
			_heal_foes(lg)
			t.hp = floorf(t.mhp * float(c[4]))
			var ai := XSmartAI.new(lg, u)
			var plain := ai._safe_damage(u, t, sk)
			var expect := ai.expected_damage(u, t, sk)
			for o in foes:
				if is_same(o, t):
					continue
				var all := ai.for_all(sk)
				var k := XTianqiSkills.sub_ratio(u, o, sk) if all else 1.0
				plain += (ai._safe_damage(u, o, sk) * k) if all else ai.gear_add(u, t, o, sk, false)
				expect += (ai.expected_damage(u, o, sk) * k) if all else ai.gear_add(u, t, o, sk, true)
			var ticks := 0.0  # 状态那一跳另有断言，这里只比出手打出的
			for o in foes:
				ticks += (XExtDot.expected_tick(lg, u, o, 43) if c[2].has("armor:506") else 0.0) + (XExtDot.expected_tick(lg, u, o, 347) if c[2].has("weapon:196") else 0.0)
			plain -= ticks
			expect -= ticks
			# 实战：同样的开局放 40 次。不暴击的单段均值 × 段数，对 plain；总均值，对 expect
			var sum := 0.0
			var per := {}
			var forced := 0
			for _i in 40:
				_fresh(u)
				_heal_foes(lg)
				t.hp = floorf(t.mhp * float(c[4]))
				u.mastery_group = masteries[0].duplicate(true)
				u.mastery_levels = masteries[1].duplicate()
				u.mastery_uses = masteries[2].duplicate()
				var hs := _hits(lg.act(u, sk, t), u)
				for i in hs.size():
					var v := maxf(0.0, float(hs[i].get("hp", 0.0)))
					sum += v
					var key := "%d.%d.%d" % [i, int(hs[i].get("skill", {}).get("id", 0)), foes.find(hs[i].target)]
					if not per.has(key):
						per[key] = [0, 0.0, 0, 0.0]
					per[key][0] += 1
					per[key][3] += v
					if not bool(hs[i].get("critical", false)):
						per[key][1] += v
						per[key][2] += 1
			var real_plain := 0.0
			for key in per:
				var p: Array = per[key]
				real_plain += (p[1] / p[2] if p[2] > 0 else p[3] / p[0]) * p[0] / 40.0  # 必暴那段没有不暴击的样本，用本身
				forced += int(p[2] == 0)
			var real := sum / 40.0
			lg.end_battle(1)
			var r1 := plain / maxf(1.0, real_plain)
			var r2 := expect / maxf(1.0, real)
			print("EST ", JSON.stringify([c[0], troop, roundi(plain), roundi(real_plain), snappedf(r1, 0.01), roundi(expect), roundi(real), snappedf(r2, 0.01), forced]))
			_check("估伤 %s 敌群 %d" % [c[0], troop], r1 > (0.75 if forced > 0 else 0.85) and r1 < 1.15 and r2 > 0.85 and r2 < 1.15, [plain, real_plain, r1, expect, real, r2])
	# 真实选招器：同一套配装，溅到别人的也进了分，三敌时一闪的合计就是上面的估值
	_team(s, [int(a.actor_id)])
	_wear(a, ["weapon:196"])
	var lg2 := _battle(s, 23, mult)
	_fresh(a)
	var keep := a.skill_ids.duplicate()
	a.skill_ids.assign([122])
	a.param_mark_dirty()
	a.refresh_passive()
	var ai2 := XSmartAI.new(lg2, a)
	var pick := ai2._choose()
	var fs := _foes(lg2)
	var sk122 := XDB.rec("Skills", 122)
	var best := 0.0
	for t2 in fs:
		best = maxf(best, fs.reduce(func(acc, o): return acc + ai2.gear_add(a, t2, o, sk122, true) * float(not is_same(o, t2)), ai2.expected_damage(a, t2, sk122)))
	_check("选招器选一闪，合计含打到三个人的锋芒", int(pick.get("skill", {}).get("id", 0)) == 122 and is_equal_approx(ai2.total_damage(sk122, fs), best) \
		and ai2.total_damage(sk122, fs) > ai2.expected_damage(a, fs[0], sk122) * 1.2, [pick.get("skill", {}).get("id"), ai2.total_damage(sk122, fs), best])
	lg2.end_battle(1)
	a.skill_ids.assign(keep)
	_wear(a, [])


# ---- 伊莉雅 ----
func _illya(s: XState) -> void:
	var y := _join(s, 124, 60)
	_team(s, [124])
	_wear(y, [])
	for troop in [22, 23]:
		var counts := {}
		for know in [true, false]:
			if know:
				y.learn_skill(6084)
			else:
				y.forget_skill(6084)
			var lg := _battle(s, troop, 1000.0)
			_fresh(y)
			var n := {}
			for r in _hits(lg.act(y, XDB.rec("Skills", 6270), _foes(lg)[0]), y):
				n[_foes(lg).find(r.target)] = int(n.get(_foes(lg).find(r.target), 0)) + 1
			counts[know] = [n, _foes(lg).size()]
			lg.end_battle(1)
		_check("6270 逐敌 5 段·敌群 %d" % troop, [true, false].all(func(k): return counts[k][0].size() == counts[k][1] and counts[k][0].values().all(func(v): return v == 5)), counts)
	var cond: Dictionary = XTianqiSkills.data().actors["124"].conds[0]
	var lg3 := _battle(s, 22, 1000.0)
	for sid in [787, 6271]:
		if not y.skill_ids.has(sid):
			y.learn_skill(sid)
	if y.has_meta("xtq_casts"):
		y.remove_meta("xtq_casts")
	_fresh(y)
	_heal_foes(lg3)
	lg3.act(y, XDB.rec("Skills", 787), _foes(lg3)[0])
	var non_spec := snappedf(XTianqiSkills._cond(cond, y, _foes(lg3)[0]), 0.001)
	_check("元素集齐：普通元素书招（肆虐之风）放完不叠层", is_equal_approx(non_spec, 1.0), non_spec)
	var got := []
	var want_no_wing := [1.03, 1.06, 1.09, 1.12, 1.15, 1.18, 1.2, 1.2]
	for _i in 8:
		_fresh(y)
		_heal_foes(lg3)
		lg3.act(y, XDB.rec("Skills", 6271), _foes(lg3)[0])
		got.append(snappedf(XTianqiSkills._cond(cond, y, _foes(lg3)[0]), 0.001))
	lg3.end_battle(1)
	_check("元素集齐：同一招重复放也叠，每层 3%，到 20% 为止", range(8).all(func(i): return is_equal_approx(got[i], want_no_wing[i])), [got, want_no_wing])
	_wear(y, ["armor:4557"])
	var lg4 := _battle(s, 22, 1000.0)
	if y.has_meta("xtq_casts"):
		y.remove_meta("xtq_casts")
	var got_wing := []
	var want_wing := [1.05, 1.10, 1.15, 1.20, 1.20]
	for _i in 5:
		_fresh(y)
		_heal_foes(lg4)
		lg4.act(y, XDB.rec("Skills", 6271), _foes(lg4)[0])
		got_wing.append(snappedf(XTianqiSkills._cond(cond, y, _foes(lg4)[0]), 0.001))
	lg4.end_battle(1)
	_wear(y, [])
	_check("元素集齐·精灵之翼：同一招连放，倍率 1.05/1.10/1.15/1.20/1.20", range(5).all(func(i): return is_equal_approx(got_wing[i], want_wing[i])), [got_wing, want_wing])
	var wing := XGear.template("armor", 4557)
	var wing_bag := ""
	for sec in XHelpCard.skin_card_data(XHelpCard.content(wing, "armor"), wing).sections:
		for row in sec.get("kv_rows", []):
			wing_bag += str(row.text) + "\n"
	var want_wing_txt := "「元素集齐」每层伤害改为 +5%，上限仍为 +20%"
	_check("精灵之翼展开页读到新句且无五种元素旧句", wing_bag.contains(want_wing_txt) and not wing_bag.contains("五种元素"), wing_bag)


# ---- 书版圣灵剑法、三心法 ----
func _sword(s: XState) -> void:
	var q := _join(s, 58, 60)
	_team(s, [58])
	_wear(q, [])
	for id in [6140, 6132, 6126]:
		q.learn_skill(id)
	_check("6126 和 6132 能同时会", q.skill_ids.has(6126) and q.skill_ids.has(6132) and q.skill_ids.has(6140), q.skill_ids)
	var n := {}
	for know in [true, false]:
		if not know:
			q.forget_skill(6132)
		for id in [6126, 6140]:
			var lg := _battle(s, 22, 1000.0)
			_fresh(q)
			n["%s%d" % [know, id]] = _hits(lg.act(q, XDB.rec("Skills", id), _foes(lg)[0]), q).size()
			n["p%s%d" % [know, id]] = int(XSmartAI.new(lg, q).seq_hits(q, XDB.rec("Skills", id)))
			lg.end_battle(1)
	q.learn_skill(6132)
	_check("书版 6126 随 6132 加一段（1→2），角色版 5→6 照旧，估伤段数同步", n["true6126"] == 2 and n["false6126"] == 1 and n["true6140"] == 6 and n["false6140"] == 5 \
		and n["ptrue6126"] == 2 and n["pfalse6126"] == 1, n)
	for c in [[4800, "叛逆十字军"], [4803, "寒锋"], [4806, "英勇打击"]]:
		var note := str(XDB.rec("Skills", c[0]).get("note", ""))
		_check("心法 %d 写加伤不写加段" % c[0], note.contains("%s伤害 +20%%" % c[1]) and not note.contains("多一段"), note.left(200))


# ---- 装备给的招留熟练度 ----
func _mastery(kit, s: XState) -> void:
	var a := _join(s, int(s.party[0]) if s.party[0] != 58 else 3, 40)
	_team(s, [int(a.actor_id)])
	var id := int(a.actor_id)
	_wear(a, ["weapon:472"])
	var before := XTianqiSkillLevel.trained(a, 2260).duplicate()
	var lg := _battle(s, 22, 1000.0)
	_fresh(a)
	lg.act(a, XDB.rec("Skills", 2260), _foes(lg)[0])
	lg.end_battle(1)
	XEnemy.measure_hp_mult = 1.0
	var after := XTianqiSkillLevel.trained(a, 2260).duplicate()
	_wear(a, [])
	var has := func(x: XActor) -> bool: return x.skills().any(func(r): return int(r.get("id", 0)) == 2260)
	_check("2260 放过一次就记熟练度，脱下招没了、熟练度还在", before != after and not has.call(a) and XTianqiSkillLevel.trained(a, 2260) == after, [before, after])
	var s2: XState = kit.roundtrip()
	XState.current = s2
	var a2: XActor = s2.actor(id)
	_check("存读后招不在、熟练度保留", not a2.skill_ids.has(2260) and not has.call(a2) and XTianqiSkillLevel.trained(a2, 2260) == after, [XTianqiSkillLevel.trained(a2, 2260), after])
