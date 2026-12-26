extends "res://tests/xiyou_tianqi_card_cast.gd"
## T935：代码和设计稿对不上的招，真打对数。每条都把 XTianqiBase.TUNE_T935 关掉再打一遍，关掉就回到旧数（撤掉这单会红）。
## 解 20%、捌 30%、释魂刀 30%（都只减一次，终式 50%）；天坠翼击敏捷 −10%；碎月穿霜扩散 50%；山河击蓄势；如来神脚、逐浪耗魔 10%；
## 云丝展幅 30%；白昼·㐅 学了通灵·奥术回 30%；全库扫「两处各减一次抗性」。--probe 打印明细

var _troop := 0


func _ready() -> void:
	kit = Kit.new("xiyou_tianqi_t935")
	_run.call_deferred()


func _turn(on: bool) -> void:
	XTianqiBase.TUNE_T935 = on
	XTianqiSkills.reload_table()


func _all_skills(a: XActor, extra := []) -> void:
	XState.current.actor_advance[int(a.actor_id)] = 6
	a.change_level_mv(99)
	for c in XDB.rec("Classes", int(XDB.rec("Actors", int(a.actor_id)).classId)).get("learnings", []):
		a.learn_skill(int(c.skillId))
	for k in XTianqiSkills.data().skills:
		var sp = XTianqiSkills.data().skills[k]
		if sp is Dictionary and int(sp.get("actor", 0)) == int(a.actor_id):
			a.learn_skill(int(k))
	for id in extra:
		a.learn_skill(id)
	a.refresh_passive()
	a.recover_all()


func _fight(id: int, extra := []) -> Array:
	var st := _solo(id)
	var a := st.actor(id)
	_all_skills(a, extra)
	return [st, a, _open(st)]


func _open(st: XState) -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(_troop, st, XBattleRandom.create(str(st.random_master)))
	for e in lg.enemies:
		e.add_param(0, 1.0e12)
		_pin_def(e)
		e.hp = e.mhp
	lg.start_turn()
	for a in lg.actors:
		a.hp = a.mhp
		a.mp = a.mmp
		a.tp = a.max_tp()
	return lg


func _flat(logs, out := []) -> Array:
	for x in logs:
		if x is Array:
			_flat(x, out)
		elif x is Dictionary:
			out.append(x)
	return out


## 出手一次，返回这一招（号在 ids 里）打出的每一下
func _act(lg: XBattleLogic, a: XActor, id: int, ids := [], force_crit := true) -> Array:
	var sk := XDB.rec("Skills", id).duplicate(true)
	sk.damage["variance"] = 0
	XStateEffects.force_critical = force_crit
	var logs := _flat(lg.act(a, sk, lg.enemies[0]))
	XStateEffects.force_critical = false
	var want: Array = [id] if ids.is_empty() else ids
	return logs.filter(func(x): return str(x.get("type", "")) in ["hit", "yunshang_derived"] and want.has(int(x.get("skill", {}).get("id", 0))))


func _ignore(rows: Array) -> Array:
	var out := []
	for x in rows:
		var b: Dictionary = x.get("best_row", {})
		if b.has("defIgnore"):
			out.append(snappedf(1.0 - float(b.defIgnore.eff_p_rate), 0.001))
	return out


func _total(rows: Array, e) -> float:
	return rows.filter(func(x): return is_same(x.get("target"), e)).reduce(func(n, x): return n + absf(float(x.get("hp", 0.0))), 0.0)


func _run() -> void:
	XTianqiSegAlien.ENABLED = false
	XTianqiSkillLevel.START = false  # T900 起技能等级默认开，高层新人起步带等级会减消耗；这里核 0 级的消耗和倍率
	Kit.new_game("zhengdao")
	_troop = _stump()
	for on in [true, false]:
		_turn(on)
		var tag := "on_" if on else "off_"
		_pierce(on, tag)
		_wing(on, tag)
		_gap(on, tag)
		_bank(on, tag)
		_mp(on, tag)
		_scan(on, tag)
	_turn(true)
	_cards()
	_xiyou()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " " + JSON.stringify(r.detail).left(1200) if not r.passed or "--probe" in OS.get_cmdline_user_args() else "")
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	kit.teardown()
	get_tree().quit(0 if passed == results.size() else 1)


func _near(list: Array, v: float) -> bool:
	return not list.is_empty() and list.all(func(x): return absf(x - v) < 0.002)


func _pierce(on: bool, tag: String) -> void:
	for c in [[172, 10229, 0.2, 0.36], [172, 10230, 0.3, 0.51], [171, 10218, 0.3, 0.37]]:
		var f := _fight(c[0])
		var hits := _act(f[2], f[1], c[1])
		var got := _ignore(hits)
		_check(tag + "ignore_%d" % c[1], _near(got, c[2] if on else c[3]), got)
		if on:  # 和「目标物抗直接少这么多、招本身不无视」打出来的一样多
			var g := _fight(c[0])
			XTianqiSkills.spec(c[1]).erase("pierce")
			for e in g[2].enemies:
				e.add_param(3, -float(e.param(3)) * c[2] / (float(e.param(3)) / (float(e.param_base_unscaled(3)) + float(e.added_params.get(3, 0.0)))))
				e.param_mark_dirty()
				e.param_refresh()
			var ref := _act(g[2], g[1], c[1])
			var x := _total(hits, f[2].enemies[0])
			var y := _total(ref, g[2].enemies[0])
			_check("damage_%d" % c[1], hits.size() == ref.size() and x > 0.0 and absf(x / y - 1.0) < 0.003, [x, y, hits.size(), ref.size(), _ignore(ref)])
			XTianqiSkills.reload_table()
	# 解、捌被看破换成终式：只按 50%
	for id in [10229, 10230]:
		var f := _fight(172)
		XSukuna._layers(f[2], f[2].enemies[0], 3)
		var hits := _flat(f[2].act(f[1], XDB.rec("Skills", id), f[2].enemies[0])).filter(func(x): return str(x.get("type", "")) == "hit" and int(x.get("skill", {}).get("id", 0)) == id)
		_check(tag + "terminal_%d" % id, _near(_ignore(hits), 0.5 if on else (0.6 if id == 10229 else 0.65)), _ignore(hits))


func _wing(on: bool, tag: String) -> void:
	var f := _fight(168)
	var lg: XBattleLogic = f[2]
	lg._state_add(f[1], XMira.DRAGON)
	var before := lg.enemies.map(func(e): return float(e.param(6)))
	var rows := _act(lg, f[1], 10150)
	var rate := range(lg.enemies.size()).map(func(i): return snappedf(float(lg.enemies[i].param(6)) / before[i], 0.01))
	_check(tag + "wing_agi", rows.size() == 6 and _near(rate, 0.9 if on else 0.5), [rate, rows.size()])
	_check(tag + "wing_kinds", XMira.tq_sovereignty_kinds(lg.enemies[0]) == 1, XMira.tq_sovereignty_kinds(lg.enemies[0]))
	if on:
		_check("wing_turns", int(lg.enemies[0].state_turns.get(XMira.WING_SLOW, 0)) == 2, lg.enemies[0].state_turns)
		f[1].tp = f[1].max_tp()
		_act(lg, f[1], 10150)
		rate = range(lg.enemies.size()).map(func(i): return snappedf(float(lg.enemies[i].param(6)) / before[i], 0.01))
		_check("wing_twice_same", _near(rate, 0.9), rate)
		for _i in 2:
			lg.end_turn()
			lg.start_turn()
		_check("wing_expires", not lg.enemies[0].state_ids.has(XMira.WING_SLOW), lg.enemies[0].state_ids)


func _gap(on: bool, tag: String) -> void:
	var f := _fight(170)
	var lg: XBattleLogic = f[2]
	lg._state_add(lg.enemies[0], XYomiJingliu.J_GAP)
	lg.enemies[0].remove_meta("jingliu_gap_evolved") if lg.enemies[0].has_meta("jingliu_gap_evolved") else null
	XYomiJingliu._moon[f[1].get_instance_id()] = 3
	var rows := _act(lg, f[1], 10190)
	var main := _total(rows, lg.enemies[0]) / 1.1  # 主目标另吃月隙 +10%，卡上单列
	var rate := [1, 2].map(func(i): return snappedf(_total(rows, lg.enemies[i]) / main, 0.001))
	_check(tag + "gap_spread", main > 0.0 and _near(rate, 0.5 if on else 0.6), [rate, main, rows.size()])


func _robe_on(st: XState, a: XActor) -> void:
	st.gain_gear("armor", XYunshang.ROBE_FIRST, 1)
	XEquipment.change(st, a, a.equip_slots().find(4), st.gear[st.gear.size() - 1])


func _bank(on: bool, tag: String) -> void:
	# 云裳自己（双针、展幅都学了）和别人（宿傩）穿山河作骨各打一遍
	for id in [174, 172]:
		var got := {}
		for k in [0.0, 0.25, 1.0]:
			# 蓄势那一击自己掷暴击、不吃必爆；重来到整招全暴或全不暴，比值才比得准
			for attempt in 40:
				var st := _solo(id)
				var a := st.actor(id)
				_all_skills(a, [XYunshang.MOUNTAIN])
				_robe_on(st, a)
				var lg := _open(st)
				XYunshang.data(a)["bank"] = a.mhp * XYunshang.BANK_CAP * k
				for _i in attempt:
					lg._float("t935_reroll")
				var rows := _act(lg, a, XYunshang.MOUNTAIN, [], false)
				if rows.any(func(x): return bool(x.get("critical", false)) != bool(rows[0].get("critical", false))):
					continue
				var body := rows.filter(func(x): return str(x.type) == "hit")
				var bank := rows.filter(func(x): return str(x.type) == "yunshang_derived")
				got[k] = [_total(body, lg.enemies[0]), _total(bank, lg.enemies[0]), bank.size()]
				if k == 1.0:
					_check(tag + "bank_spent_%d" % id, float(XYunshang.data(a).bank) == 0.0, XYunshang.data(a).bank)
				break
			_check(tag + "bank_samecrit_%d_%s" % [id, str(k)], got.has(k), k)
		if got.size() < 3:
			continue
		var full: float = got[1.0][1] / maxf(1.0, got[1.0][0])
		if on:
			_check("bank_%d" % id, got[0.0][2] == 0 and got[1.0][2] == 1 and full > 0.7 and full <= 1.0 + 1e-6 and absf(got[0.25][1] / got[1.0][1] - 0.25) < 0.03, [got, full])
		else:
			_check(tag + "bank_%d" % id, full > 5.0, [got, full])


func _mp(on: bool, tag: String) -> void:
	for id in [4918, 4919]:
		var f := _fight(29, [id])
		var a: XActor = f[1]
		var sk := XDB.rec("Skills", id)
		var want := floorf(a.mmp * 0.1) if on else 500.0
		var cost := int(f[2].skill_cost(a, sk).mp)
		var base := a.mcr
		f[2].execute(a, sk, f[2].enemies[0], true)
		_check(tag + "cost_%d" % id, absf(cost - want * base) <= 1.0, [cost, want, base])
		a.mp = maxf(0.0, cost - 1.0)
		_check(tag + "cost_gate_%d" % id, not f[2].can_use(a, sk) and f[2].skill_cost(a, sk).mp == cost, [a.mp, cost])
	# 逐浪：先扣 10%，再回 10%
	var g := _fight(96)
	var d: XActor = g[1]
	d.mp = floorf(d.mmp * 0.5)
	var c := int(g[2].skill_cost(d, XDB.rec("Skills", 8152)).mp)
	d.mp = c - 1.0
	_check(tag + "cost_8152", absf(c - d.mmp * 0.1 * d.mcr * (1.0 - XBattleLogic.consume_reduce(d, XDB.rec("Skills", 8152)) / 100.0)) <= 1.0 and not g[2].can_use(d, XDB.rec("Skills", 8152)), [c, d.mmp, d.mcr, XBattleLogic.consume_reduce(d, XDB.rec("Skills", 8152))])
	# 白昼·㐅
	for know in [true, false]:
		var h := _fight(124)
		var u: XActor = h[1]
		if not know:
			u.forget_skill(6083)
			u.refresh_passive()
		u.mp = floorf(u.mmp * 0.4)
		var cost6 := float(h[2].skill_cost(u, XDB.rec("Skills", 6277)).mp)
		var b := u.mp
		_act(h[2], u, 6277)
		var back := snappedf((u.mp - b + cost6) / u.mmp, 0.001)
		_check(tag + "mp_back_6277_%s" % know, absf(back - (0.3 if on and know else 0.0)) < 0.002, [back, cost6, u.mmp, b, u.mp])


## 改写表 pierce 和角色脚本同时减物抗的招：一条都不该剩
func _scan(on: bool, tag: String) -> void:
	var twice := []
	var by := {}
	for k in XTianqiSkills.data().skills:
		var sp = XTianqiSkills.data().skills[k]
		if sp is Dictionary and sp.has("pierce") and int(sp.get("actor", 0)) > 0:
			by.get_or_add(int(sp.actor), []).append(int(k))
	for id in by:
		var st := _solo(id)
		_all_skills(st.actor(id), by[id])
		var e: XEnemy = _open(st).enemies[0]
		e.hp = 1.0
		for sid in by[id]:
			var parts := XActorDamageHooks.module_parts(XDB.rec("Skills", sid), st.actor(id), e, {})
			var from := parts.filter(func(p): return p.any(func(o): return str(o.field) in ["physicalDefenseRate", "physicalIncomingPierce"] and (float(o.value) < 1.0 if str(o.field) == "physicalDefenseRate" else float(o.value) > 0.0)))
			if from.size() != 1:
				twice.append([sid, from.size()])
	_check(tag + "one_source", by.size() >= 7 and (twice.is_empty() if on else twice.size() == 3), [twice, by])


func _cards() -> void:
	var st := _solo(174)
	var a := st.actor(174)
	_all_skills(a)
	var card := func(id: int) -> String:
		return "\n".join(XHelpCard.content(XDB.rec("Skills", id)).map(func(r): return str(r[0])))
	_check("card_10276", card.call(10276).contains("30%") and is_equal_approx(XYunshang._spread_rate(a), 0.3), card.call(10276))
	_check("card_no_old_spread", [10276, 10277, 10278].all(func(i): return not RegEx.create_from_string("50%（|其他目标50|66%|77%").search(card.call(i))), "")
	_check("card_old_lines", not card.call(10150).contains("25%") and card.call(10150).contains("−10%") and not card.call(10282).contains("188") and card.call(6083).contains("30%"), [card.call(10150), card.call(10282)])
	_check("meta_8152", XDB.rec("Skills", 8152).meta.has("MP Cost"), XDB.rec("Skills", 8152).meta.keys())


## 西游档：开关开、关，记录和钩子一样
func _xiyou() -> void:
	XState.current = XState.new_game(2, 1, [])
	var snap := func() -> String:
		var out := []
		for id in [10229, 10230, 10218, 10150, 10190, 10282, 4918, 4919, 8152, 6277, 6083, 10276]:
			out.append(XDB.rec("Skills", id))
		for p in [[172, [10229, 10230]], [171, [10218]], [170, [10190]], [174, [10282]]]:
			XState.current.add_actor(p[0])
			var a := XState.current.actor(p[0])
			a.change_level(60)
			for sid in p[1]:
				a.learn_skill(sid)
				out.append(XActorDamageHooks.capture(XDB.rec("Skills", sid), a, XEnemy.new().setup(1, 1)))
		return JSON.stringify(out)
	_turn(true)
	var x: String = snap.call()
	_turn(false)
	var y: String = snap.call()
	_turn(true)
	_check("xiyou_same", x == y and x.length() > 1000, [x.length(), y.length()])
	# 真打：同种子、不强制暴击，开关开、关逐下比伤害、消耗、状态和能力减益
	var log_on := _xiyou_fights(true)
	var log_off := _xiyou_fights(false)
	_turn(true)
	var hurt := log_on.filter(func(r): return r.dealt > 0.0).size()
	var bad := range(log_on.size()).filter(func(i): return JSON.stringify(log_on[i]) != JSON.stringify(log_off[i])).map(func(i): return [log_on[i], log_off[i]])
	_check("xiyou_fight_same", not XTianqi.active(XState.current) and log_on.size() == 30 and hurt >= 21 and bad.is_empty(), [log_on.size(), hurt, log_on.map(func(r): return [r.id, r.dealt]), bad.slice(0, 2)])


## 西游档：每招 3 个种子各开一场、连放两次
func _xiyou_fights(on: bool) -> Array:
	_turn(on)
	var out := []
	for c in [[172, 10229], [172, 10230], [171, 10218], [168, 10150], [170, 10190], [174, 10282], [174, 10276], [124, 6277], [1, 4918], [1, 8152]]:
		for sd in [11, 12, 13]:
			var st := XState.new_game(2, 1, [])
			st.random_master = "%016x" % sd
			XState.current = st
			if st.actor(c[0]) == null:
				st.add_actor(c[0])
			st.battle_slots = [c[0]]
			var a := st.actor(c[0])
			a.change_level(99)
			a.learn_skill(c[1])
			a.refresh_passive()
			a.recover_all()
			var lg := XBattleLogic.new()
			lg.setup(1, st, XBattleRandom.create(st.random_master))
			for e in lg.enemies:
				e.add_param(0, 1.0e12)
				e.hp = e.mhp
			lg.start_turn()
			a.mp = a.mmp
			a.tp = a.max_tp()
			var hp0: float = lg.enemies.reduce(func(n, e): return n + float(e.hp), 0.0)
			var hits := []
			for k in 2:
				for x in _flat(lg.act(a, XDB.rec("Skills", c[1]), lg.enemies[0])):
					hits.append([str(x.get("type", "")), str(x.get("hp", ""))])
			var dealt: float = hp0 - float(lg.enemies.reduce(func(n, e): return n + float(e.hp), 0.0))
			out.append({"id": c[1], "seed": sd, "dealt": dealt, "hits": hits, "mp": a.mp, "tp": a.tp, "hp": a.hp, "states": a.state_ids.duplicate(),
				"foes": lg.enemies.map(func(e): return [e.hp, e.state_ids.duplicate(), e.buffs.duplicate(), e.param(6)])})
	return out
