extends "res://tests/xiyou_tianqi_attack_line.gd"
## T908：爱莉律者核心 1306 每回合末的扣血最低留 1 点；贝吉特超蓝 2774 中途被解除不倒、战斗结束才倒；
## 奈叶穹极 5691 的代价写在卡面、进阶学得到。西游档照原版。台子沿用 T863 专项。


func _run() -> void:
	XMessageBox.auto = true
	for f in [_elysia, _vegeto, _nanoha, _cards, _refine, _xiyou]:
		f.call()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(400)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _stage(id: int) -> Array:
	var s := _state(id)
	var a := s.actor(id)
	_dress(s, a, "")
	return [s, a, _fight(s, 91, 2)]


func _elysia() -> void:
	var p := _stage(85)
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var mates: Array = lg.actors.filter(func(m): return m != a)
	_check("elysia.has_core", a.state_ids.has(1306) and mates.size() == 3, a.state_ids)
	# 队友血少：扣到 1 点为止，不倒；自己照扣 13%
	a.hp = a.mhp
	var loss := ceilf(a.hp * 0.13)
	var hp := a.hp
	_check("elysia.mates_low", mates.all(func(m): return m.hp < loss), mates.map(func(m): return m.hp))
	lg.turn_end_battler(a, [])
	_check("elysia.mates_floor", mates.all(func(m): return m.is_alive() and m.hp == 1.0), mates.map(func(m): return m.hp))
	_check("elysia.self_pays", a.is_alive() and a.hp <= hp - loss + 1.0 and a.hp > 1.0, [hp, a.hp, loss])
	lg.turn_end_battler(a, [])
	_check("elysia.again_floor", mates.all(func(m): return m.is_alive() and m.hp == 1.0), mates.map(func(m): return m.hp))
	# 扣得起的照扣全额
	for m in lg.actors:
		m.recover_all()
	a.hp = 1000.0
	var before := mates.map(func(m): return m.hp)
	lg.turn_end_battler(a, [])
	_check("elysia.full_price", range(3).all(func(i): return mates[i].hp == before[i] - 130.0), [before, mates.map(func(m): return m.hp)])
	# 自己只剩 1 点也不会把自己扣倒；状态照样挂给队友
	a.hp = 1.0
	lg.turn_end_battler(a, [])
	_check("elysia.self_floor", a.is_alive() and a.hp >= 1.0, a.hp)
	# 别的状态扣血不受影响
	_check("elysia.only_1306", XTianqiSkills.state_cost(1307, a, -500.0) == -500.0 and XTianqiSkills.state_cost(1306, lg.enemies[0], -500.0) == -500.0)


func _vegeto() -> void:
	var p := _stage(164)
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var blue := XDB.rec("Skills", 10566)
	lg.act(a, blue, a)
	_check("vegeto.on", a.state_ids.has(2774), a.state_ids)
	var st := XDB.rec("States", 2774)
	_check("vegeto.not_debuff", XBossStatus.kind_of(st) != "Debuff" and not XSmartAI.harmful_state(2774) and not XTianqiRunewords.is_debuff_state(2774) and not XTianqiFukong._is_negative_state(2774), XBossStatus.kind_of(st))  # 自己人的净化挑不到它
	_check("vegeto.not_stolen", not preload("res://modes/xiyou/core/xinmo_traits.gd").steal_safe_state(a, 2774) and not XYunshang.SHARE_BUFFS.has(2774))
	print("T908_PAIR 2774=", XAlienBattle.positive_state(2774))
	var atk := a.atk
	lg._state_remove(a, 2774)
	_check("vegeto.removed_alive", a.is_alive() and a.hp > 0.0 and not a.state_ids.has(2774) and a.atk < atk, [a.hp, atk, a.atk])
	_check("vegeto.look_back", str(a.data().get("battlerName", "")) != "clbjt", a.data().get("battlerName", ""))
	lg.end_battle(0)
	_check("vegeto.end_without_blue", a.is_alive(), a.hp)
	for result in [0, 1, 2]:
		lg = _fight(p[0], 91, 2)
		lg.act(a, blue, a)
		var on := a.state_ids.has(2774)
		lg.end_battle(result)
		_check("vegeto.end_down_%d" % result, on and a.is_dead() and not a.state_ids.has(2774), [on, a.hp, a.state_ids])
	a.recover_all()


func _nanoha() -> void:
	var rows := XAdvance.rows().filter(func(r): return int(r.actor) == 108 and (r.learn as Array).any(func(x): return int(x) == 5691))
	_check("nanoha.reachable", rows.size() == 1 and int(rows[0].num) == 1 and int(rows[0].level) == 40, rows)
	var p := _stage(108)
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var m := a.mhp
	lg.act(a, XDB.rec("Skills", 5691), a)
	_check("nanoha.cost_real", a.state_ids.has(1789) and absf(a.mhp / m - 0.2) < 0.001 and a.hp <= a.mhp, [m, a.mhp, a.hp])
	a.learn_skill(5699)
	a.refresh_passive()
	lg = _fight(p[0], 91, 2)
	lg.act(a, XDB.rec("Skills", 5691), a)
	_check("nanoha.free_after_5699", not a.state_ids.has(1789) and a.mhp >= m * 0.99, [m, a.mhp, a.state_ids])


func _card(id: int) -> String:
	return XHelpCard.plain("\n".join(XHelpCard.content(XDB.rec("Skills", id), "skill").map(func(r): return str(r[0]))))


func _cards() -> void:
	XState.current = _state(85)
	for id in [7305, 7326]:
		var c := _card(id)
		_check("card.%d" % id, c.contains("每回合结束时，全队每人失去") and c.contains("当前生命 13% 的生命，最低保留 1 点") and not c.contains("{85}"), c)
	_check("card.5691", _card(5691).contains("最大生命 −80%，持续到战斗结束或被净化；习得「全力全開」后没有此代价"), _card(5691))
	_check("card.10566", _card(10566).contains("中途被解除只失去增益，不会倒下"), _card(10566))


## 技能等级、技能词条、11～13 级、普攻等级四个开关都开着精铸：不崩，词条补满，掷得出技能词条；没给存档的调用退回当前档
func _refine() -> void:
	var keep := [XTianqiSkillLevel.ENABLED, XTianqiSkillAffix.ENABLED, XTianqiSkillPeak.ENABLED, XTianqiAttackLine.LEVEL]
	XTianqiSkillLevel.ENABLED = true
	XTianqiSkillAffix.ENABLED = true
	XTianqiSkillPeak.ENABLED = true
	XTianqiAttackLine.LEVEL = true
	var s := _state(162)
	XState.current = s
	s.set_variable(20, 25)
	_check("refine.switch_on", XTianqiSkillAffix.on(s))
	var bad := []
	var skill := 0
	var strangers := 0
	for i in 60:
		var w := XGear.create("weapon", [1504, 1505, 1508, 1614, 1887][i % 5], s)
		w.erase("tianqi_affixes")
		s.gear.append(w)
		s.gain_item(2530, 999)
		s.gain_item(3411, 99)
		var g := RandomNumberGenerator.new()
		g.seed = 908 + i
		var res := B.refine(s, w, func(): return g.randf())
		if not res.has("ok") or (res.ok as Array).is_empty():
			bad.append([i, res])
			continue
		for e in w.tianqi_affixes:
			if XTianqiSkillAffix.is_entry(e):
				skill += 1
				if not s.party.has(int(e.extra.actor)):
					strangers += 1
	_check("refine.60_ok", bad.is_empty(), bad)
	_check("refine.skill_affix_rolled", skill > 0, [skill, strangers])
	var r0 := func(): return 0.0
	_check("refine.null_state", XTianqiSkillAffix.pick(null, r0) == XTianqiSkillAffix.pick(s, r0) and not XTianqiSkillAffix.pick(null, r0).is_empty() and XTianqiSkillAffix.outsiders(null, {"roster": [], "bench": []}) == [])
	XTianqiSkillLevel.ENABLED = keep[0]
	XTianqiSkillAffix.ENABLED = keep[1]
	XTianqiSkillPeak.ENABLED = keep[2]
	XTianqiAttackLine.LEVEL = keep[3]


func _xiyou() -> void:
	XState.current = XState.new_game(1, 8, [])
	var fx: Array = XDB.rec("States", 2774).effects
	_check("xiyou.blue_script", fx.any(func(e): return str(e.phase) == "remove" and int(e.get("addState", 0)) == 1), fx)
	_check("xiyou.no_new_rules", not XTianqiSkills.end_down(2774) and XTianqiSkills.state_cost(1306, XState.current.members()[0], -1.0e9) == -1.0e9)
