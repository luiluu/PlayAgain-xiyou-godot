extends "res://tests/xiyou_tianqi_attack_line.gd"
## T881 诛仙「舍身剑·燃血」10458 启封改写：放完生命降到 1 点，2 回合受到的伤害 +50%，到期、被清都不死，不减生命上限和物攻；
## 智能选招把降掉的生命当代价算；西游档照原版。台子沿用 T863 专项。

const SKILL := 10458
const STATE := 2720


func _run() -> void:
	XMessageBox.auto = true
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	for f in [_cast_once, _taken, _once_only, _ai, _card_text, _xiyou]:
		f.call()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(400)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _stage() -> Array:
	var s := _state(162)
	var a := s.actor(162)
	_dress(s, a, "")
	a.learn_skill(SKILL)
	var lg := _fight(s, 91, 3)
	a.tp = a.max_tp()
	return [s, a, lg]


func _cast_once() -> void:
	var p := _stage()
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var was := [a.mhp, a.atk, a.def, a.mdf]
	var logs: Array = lg.act(a, XDB.rec("Skills", SKILL), lg.enemies[0])
	var h := _hits(lg, a, logs, SKILL)
	_check("cast.hits_9", h.size() == 9, h)  # 满血放：随机 3 次、每次三段；放完才降生命，不会自己触发「低于一半多一段」
	_check("cast.hp_1", a.hp == 1.0 and a.is_alive(), a.hp)
	_check("cast.stats_kept", [a.mhp, a.atk, a.def, a.mdf] == was, [was, a.mhp, a.atk])
	_check("cast.state_2_turns", a.state_ids.has(STATE) and int(a.state_turns.get(STATE, 0)) == 2, a.state_turns.get(STATE))
	a.hp = a.mhp
	lg.turn_end_battler(a, [])
	_check("end.one_left", a.state_ids.has(STATE) and a.is_alive(), a.state_turns.get(STATE))
	var hp := a.hp
	lg.turn_end_battler(a, [])
	_check("end.gone_alive", not a.state_ids.has(STATE) and a.is_alive() and a.hp >= hp * 0.9, [a.hp, hp])
	lg.act(a, XDB.rec("Skills", SKILL), lg.enemies[0])
	a.remove_state(STATE)
	_check("cleared.alive", not a.state_ids.has(STATE) and a.is_alive() and a.hp == 1.0, a.hp)


func _taken() -> void:
	var p := _stage()
	var a: XActor = p[1]
	var e: XEnemy = p[2].enemies[0]
	for hit in [[1, "physical"], [2, "magical"], [0, "certain"]]:
		var sk := XDB.rec("Skills", 1).duplicate(true)
		sk.id = 99901
		sk.hitType = hit[0]
		var v := []
		for on in [false, true]:
			if on:
				a.add_state(STATE)
			else:
				a.remove_state(STATE)
			v.append(float(XDamage.calculate(sk, e, a, {"variance": false, "rawValue": 1.0e7}).value))
		_check("taken.%s" % hit[1], v[0] > 1000.0 and absf(v[1] / v[0] - 1.5) < 0.001, v)
	a.remove_state(STATE)


## 合批 1224d：T881 和 T899 各写过一份「受伤 +50%」，叠起来是 2.25 倍，git 不报冲突。真放一次再让敌人真打三种命中，
## 每次都和去掉状态、同一随机种子的那一下比；谁再从别的层加一份就会红
func _once_only() -> void:
	var p := _stage()
	var a: XActor = p[1]
	# T1027：诛仙自带 123 诛仙剑在放完燃血后会挂 12% 最大生命护盾，吸光下方小额受击伤；先摘法宝以单独测 2720 受伤 +50% 不重复叠
	for i in a.equips.size():
		var eq = a.equips[i]
		if eq is Dictionary and int(eq.get("base", eq.get("id", 0))) == 123:
			a.equips[i] = null
	a.refresh_passive()
	a.shield = 0.0
	var lg: XBattleLogic = p[2]
	var e: XEnemy = lg.enemies[0]
	lg.act(a, XDB.rec("Skills", SKILL), e)
	for i in [2, 4]:
		e.add_param(i, a.mhp * 0.015)  # 太小看不出倍率，太大会跨过器灵挡灾的 30% 线
	_check("once.cast", a.hp == 1.0 and a.state_ids.has(STATE), a.hp)
	for hit in [[1, "physical"], [2, "magical"], [0, "certain"]]:
		var sk := XDB.rec("Skills", 1).duplicate(true)
		sk.id = 99901
		sk.hitType = hit[0]
		sk.successRate = 100
		sk.damage.variance = 0
		sk.damage.critical = false
		var lost := []
		for on in [true, false]:
			if on and not a.state_ids.has(STATE):
				a.add_state(STATE)
			elif not on:
				a.remove_state(STATE)
			a.hp = a.mhp
			var r: Dictionary = lg.apply(e, sk, a)
			lost.append(float(a.mhp) - a.hp)
			if not on:
				_check("once.%s" % hit[1], lost[1] > 100.0 and absf(lost[0] / lost[1] - 1.5) < 0.01, [lost, r.get("hp")])
	var layers := []
	for k in XTianqiSkills.data().tune:
		if (XTianqiSkills.data().tune[k].get("states", {}) as Dictionary).has(str(STATE)):
			layers.append(k)
	_check("once.no_other_layer", layers.is_empty(), layers)


func _ai() -> void:
	var p := _stage()
	var a: XActor = p[1]
	var lg: XBattleLogic = p[2]
	var ev := XSmartAI.new(lg, a).eval_core()
	var sk := XDB.rec("Skills", SKILL)
	var full: float = ev.cost_multiplier(sk)
	a.hp = 1.0
	var low: float = ev.cost_multiplier(sk)
	a.hp = a.mhp
	_check("ai.loss_counts", XTianqiSkills.self_hp_loss(a, sk) == a.mhp - 1.0 and full < low * 0.35, [full, low])
	_check("ai.others_free", XTianqiSkills.self_hp_loss(a, XDB.rec("Skills", 10459)) == 0.0)


func _card_text() -> void:
	var rec := XDB.rec("Skills", SKILL)
	var c := XHelpCard.plain("\n".join(XHelpCard.content(rec, "skill").map(func(r): return str(r[0]))))
	_check("card.text", c.contains("施放后生命降至 1 点，承伤 +50%（2 回合）") and not c.contains("极脆"), c)
	_check("state.text", str(XDB.rec("States", STATE).note).contains("所受伤害 +50%"))


func _xiyou() -> void:
	XState.current = XState.new_game(1, 8, [])
	var st := XDB.rec("States", STATE)
	_check("xiyou.state_same", st.traits.any(func(t): return int(t.code) == 21 and int(t.dataId) == 0 and is_equal_approx(float(t.value), 0.01)) and st.effects.size() == 2, st.traits)
	var s := XState.current
	s.set_switch(XItemMarks.SUPER_SWITCHES[0], true)
	s.add_actor(162)
	var a := s.actor(162)
	a.hp = a.mhp
	a.state_ids.append(STATE)
	_check("xiyou.no_new_rules", XTianqiSkills.self_hp_loss(a, XDB.rec("Skills", SKILL)) == 0.0 and XTianqiSkills.state_taken_mult(a) == 1.0)
