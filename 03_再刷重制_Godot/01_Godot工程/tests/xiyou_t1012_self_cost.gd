extends "res://tests/xiyou_t1003_self_stun_and_cache.gd"
## 【cc·T1012·未经审查】D575：自己放招换来的控制，镇定不减、任何净化去不掉；敌人给的照旧。建队、放招沿用 T1003 专项的 _setup_tq／_drain_ce

const ARMOR := 852
## [角色, 技能, 状态, 放完少动几回合]
const COSTS := [[6, 164, 30, 1], [64, 2358, 234, 1], [153, 10006, 10896, 1], [153, 10008, 10896, 1], [153, 10007, 10826, 2], [122, 6039, 1833, 1], [123, 6039, 1833, 1]]


func _calm(a: XActor, s: XState) -> void:
	XGear.force_roll = 0.5
	var g := XGear.create("armor", ARMOR, s)
	XGear.force_roll = -1.0
	g["instanceId"] = "t1012_calm_%d" % a.actor_id
	g["upgradeSlots"] = 12
	g["originalUpgradeSlots"] = 12
	g["runewords"] = [81]
	g["runewordName"] = "镇定"
	g["_rw_clean"] = true
	a.equips[a.equip_slots().find(4)] = g
	a.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
	a.refresh_passive()
	a.param_mark_dirty()


func _env(row: Array, calm: bool, seed_n: int, mate := 0) -> Dictionary:
	var env := _setup_tq(row[0], 1, seed_n, [row[1]])
	var a: XActor = env.actor
	if row[0] == 6:
		a.forget_skill(512)
		a.refresh_passive()
	if calm or mate > 0:
		env.logic.end_battle(0)
		if calm:
			_calm(a, env.state)
		if mate > 0:
			_join(env.state, mate, 75)
			env.state.party.assign([row[0], mate])
			env.state.battle_slots.assign([row[0], mate, 0, 0])
		var lg := XBattleLogic.new()
		lg.setup(CT.dummy_troop(1), env.state, XBattleRandom.create("%016x" % seed_n))
		var foe: XBattler = lg.alive(lg.enemies)[0]
		foe.add_param(0, 5e7 - float(foe.param(0)))
		foe.param_mark_dirty()
		foe.param_refresh()
		foe.hp = foe.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		a.recover_all()
		a.tp = 100.0
		env.logic = lg
		env.foes = [foe]
	return env


func _cast(env: Dictionary, skill: int) -> void:
	env.logic.act(env.actor, XDB.rec("Skills", skill), env.foes[0])
	_drain_ce(env.logic)


func _next(env: Dictionary) -> void:
	env.logic.end_turn()
	env.logic.start_turn()


## 从放招的下一回合起连着少动几回合
func _lost(env: Dictionary) -> int:
	var n := 0
	for _i in 6:
		_next(env)
		if env.logic.can_move(env.actor):
			break
		n += 1
	return n


## 敌人给我方挂状态：当前行动者是敌人
func _foe_puts(env: Dictionary, id: int) -> void:
	var prev = XImportedBalance.acting_battler()
	XImportedBalance.set_acting(env.foes[0])
	env.logic._state_add(env.actor, id)
	XImportedBalance.set_acting(prev)


## 每条净化路都走一遍；返回还剩下什么
func _purge_all(env: Dictionary) -> void:
	var lg: XBattleLogic = env.logic
	var a: XActor = env.actor
	for _i in 3:
		XTianqiElementEffects._dispel_one(lg, a, a)  # 圣佑
		XTianqiSuits.cleanse_one_debuff(lg, a)  # 九天玄女 5 件、奈叶穹极
	XTianqiFukong._cleanse_negative_states(lg, a)  # 咆哮
	for id in [XXuanBattle.first_cleansable(a, false)] + XTianqiBreaker._cleanseable_states(a):  # 璇、破印兵器
		if id > 0:
			lg._state_remove(a, id)
	for id in a.state_ids.duplicate():
		if XTianqiSkills.control_state(id):
			lg._effect(a, a, {"code": 22, "dataId": id, "value1": 1.0, "value2": 0.0}, {"skill": XDB.rec("Skills", 5589), "added": [], "removed": []})  # 技能效果解除
			lg._state_remove(a, id)
			a.remove_state(id)


## 全库里放完会给自己挂控制的招：技能行 self_states／end_states、行动序列挂给 user、只对自己的附加状态、招里的公共事件 313
func _scan() -> Array:
	var out := {}
	var re := RegEx.create_from_string("(?i)^ADD[_ ]STATE\\s+([\\d,\\s]+)")
	for sk in XDB.table("Skills"):
		if not sk is Dictionary or int(sk.get("id", 0)) <= 0:
			continue
		var sid := int(sk.id)
		var rec := XDB.rec("Skills", sid)
		var ids := []
		var sp := XTianqiSkills.spec(sid)
		ids.append_array(sp.get("self_states", []))
		for r in sp.get("end_states", []):
			if str(r.get("to", "")) != "target":
				ids.append(r.state)
		if rec.get("yepSeq") is Dictionary:
			for phase in rec.yepSeq:
				if rec.yepSeq[phase] is Array:
					for c in rec.yepSeq[phase]:
						var m := re.search(str(c[0]).strip_edges()) if c is Array and not c.is_empty() else null
						if m != null and c.size() > 1 and str(c[1]).to_upper().contains("USER"):
							ids.append_array(Array(m.get_string(1).split(",")).map(func(x): return int(x)))
		for e in rec.get("effects", []):
			if int(e.code) == 21 and int(rec.get("scope", 0)) == 11:
				ids.append(e.dataId)
			elif int(e.code) == 44:
				for cmd in XDB.rec("CommonEvents", int(e.dataId)).get("list", []):
					if int(cmd.code) == 313 and int(cmd.parameters[2]) == 0:
						ids.append(cmd.parameters[3])
		for id in ids:
			if XTianqiSkills.control_state(int(id)):
				out["%d:%d" % [sid, int(id)]] = true
	var keys := out.keys()
	keys.sort()
	return keys


## 真实技能卡：建卡面、画出来、照命中框的位置点一下，读弹出来的小窗
func _tap(card: XSkinCard, skill: int, word: String) -> Dictionary:
	var rec := XDB.rec("Skills", skill)
	card.close_state_popup()
	card.setup(XHelpCard.skin_card_data(XHelpCard.content(rec, "skill", false, 300.0), rec, null))
	card.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	for h in card.state_hits():
		if str(h.name) == word:
			if not card.try_tap_at((h.rect as Rect2).get_center()):
				return {}
			var out := {"id": card.open_state_id(), "target": card.open_state_target()}
			for kv in card.state_popup_data().get("kv_rows", []):
				out[str(kv.label)] = str(kv.text)
			return out
	return {}


## 9. 真实技能卡点开状态小窗：自己放招换来的控制写不可净化，打给敌人的眩晕照旧写可净化
func _test_cards() -> void:
	XHelpCard.cost_actor = null
	XHelpCard.scene_actor = null
	var card := XSkinCard.new()
	card.size = Vector2(520, 1200)
	card.fold = false
	add_child(card)
	for c in [[164, "眩晕", 30], [2358, "眩晕", 234], [10006, "眩晕", 10896], [10007, "眩晕", 10826], [10008, "眩晕", 10896]]:
		var got := await _tap(card, c[0], c[1])
		_check("card_%d" % c[0], got.get("id") == c[2] and got.get("target") == "self" and got.get("净化") == "不可净化", got)
	for c in [449, 3926]:
		var got := await _tap(card, c, "眩晕")
		_check("card_foe_%d" % c, got.get("id") == 29 and got.get("target") == "enemy" and got.get("净化") == "可净化", got)
	var def := await _tap(card, 2358, "防御")
	_check("card_2358_guard", def.get("id") == 235 and def.get("净化", "") != "不可净化", def)
	card.queue_free()
	# 同一个状态 30 改成挂给目标，就不算自挂
	var foe30: Dictionary = XDB.rec("Skills", 164).duplicate(true)
	for ph in foe30.yepSeq:
		for cmd in foe30.yepSeq[ph]:
			if str(cmd[0]).to_upper() == "ADD STATE 30":
				cmd[1] = ["target"]
	var own_t := XTianqiStateTip.skill_state_target(XDB.rec("Skills", 164), 30)
	var foe_t := [XTianqiStateTip.skill_state_target(foe30, 30), XTianqiStateTip.skill_state_target(foe30, 0, "命中后眩晕 1 回合")]
	_check("card_same_state_foe", own_t == "self" and foe_t == ["enemy", "enemy"], [own_t, foe_t])


## 10. 倒下、清状态当场把账擦掉
func _test_ledger() -> void:
	for how in ["death", "clear", "recover"]:
		var env := _env(COSTS[4], false, 101310)
		var a: XActor = env.actor
		_cast(env, 10007)
		var had: bool = a.self_costs.has(10826)
		match how:
			"death": a.add_state(1)
			"clear": a.clear_states()
			"recover": a.recover_all()
		var empty: bool = a.self_costs.is_empty()
		if how == "death":
			a.remove_state(1)
		_check("ledger_%s" % how, had and empty and a.self_costs.is_empty() and not a.state_ids.has(10826), [had, a.self_costs, a.state_ids])
		env.logic.end_battle(0)


## 11. 中了魅惑：挂给目标的控制打到自己不算代价，照旧能净化；写明挂给自己的照旧算
func _test_charmed() -> void:
	var env := _env([6, 1274], false, 101311)
	var a: XActor = env.actor
	_foe_puts(env, 9)
	var charmed: bool = a.state_ids.has(9)
	_cast(env, 1274)
	var hit: bool = a.state_ids.has(126)
	var free: bool = a.self_costs.is_empty()
	for _i in 3:
		XTianqiSuits.cleanse_one_debuff(env.logic, a)
	_check("charmed_1274", charmed and hit and free and not a.state_ids.has(126), [charmed, hit, free, a.state_ids])
	env.logic.end_battle(0)
	env = _env(COSTS[0], false, 101312)
	a = env.actor
	_foe_puts(env, 9)
	charmed = a.state_ids.has(9)
	_cast(env, 164)
	for _i in 3:
		XTianqiSuits.cleanse_one_debuff(env.logic, a)
	_check("charmed_164", charmed and a.self_costs.has(30) and a.state_ids.has(30) and not a.state_ids.has(9), [charmed, a.self_costs, a.state_ids])
	env.logic.end_battle(0)


func _robe(a: XActor, s: XState, base: int) -> void:
	var g := XGear.create("armor", base, s)
	g["instanceId"] = "t1012_robe_%d" % base
	a.equips[a.equip_slots().find(4)] = g
	a.refresh_passive()


## 12. 云裳：拆神、换锦（醒／没醒／自动战斗／选单）、百厄成锦都跳过自己放招换来的控制，敌人给的照旧
func _test_yunshang() -> void:
	for with_foe in [false, true]:
		var env := _env(COSTS[0], false, 101313, 174)
		var a: XActor = env.actor
		var foe: XBattler = env.foes[0]
		_cast(env, 164)
		if with_foe:
			_foe_puts(env, 107)
		env.logic._state_add(foe, 43)
		var buffed: bool = foe.state_ids.has(43)
		XYunshang._dispel(env.logic, foe)
		_check("dispel_%s" % with_foe, buffed and not foe.state_ids.has(43) and a.state_ids.has(30) and not a.state_ids.has(107), [buffed, foe.state_ids, a.state_ids])
		env.logic.end_battle(0)
	for wake in [true, false]:
		var env := _env(COSTS[0], false, 101314, 174)
		var a: XActor = env.actor
		var foe: XBattler = env.foes[0]
		_robe(a, env.state, 7924)
		_cast(env, 164)
		var rows := XYunshang.exchange_rows(a, false).map(func(r): return int(r.id))
		var ai := XYunshang._ai_exchange(env.logic, a, foe)
		_foe_puts(env, 107)
		var ai2 := XYunshang._ai_exchange(env.logic, a, foe)
		if wake:
			XYunshang.wake(env.logic, a)
		var ready: bool = XYunshang.awake(a) == wake
		XYunshang.exchange_pick = null
		XYunshang._exchange(env.logic, a, foe)
		_check("exchange_%s" % wake, ready and not rows.has(30) and ai[0] == 0 and ai2[0] == 107 and a.state_ids.has(30) and not a.state_ids.has(107)
			and foe.state_ids.has(107) and not foe.state_ids.has(30), [ready, rows, ai, ai2, a.state_ids, foe.state_ids])
		env.logic.end_battle(0)
	# 手里硬塞一个自晕当选择，也不给敌人
	var ep := _env(COSTS[0], false, 101315, 174)
	_robe(ep.actor, ep.state, 7924)
	_cast(ep, 164)
	XYunshang.exchange_pick = [30, 0]
	XYunshang._exchange(ep.logic, ep.actor, ep.foes[0])
	_check("exchange_pick", ep.actor.state_ids.has(30) and not ep.foes[0].state_ids.has(30), [ep.actor.state_ids, ep.foes[0].state_ids])
	ep.logic.end_battle(0)
	# 百厄成锦：只收录敌人给的
	var ec := _env(COSTS[0], false, 101316, 174)
	_robe(ec.actor, ec.state, 7921)
	_cast(ec, 164)
	_foe_puts(ec, 107)
	var got: Array = XYunshang.data(ec.actor).get("captured", []).map(func(x): return int(x.id))
	_check("captured", got == [107] and ec.actor.state_ids.has(30), [got, ec.actor.state_ids])
	ec.logic.end_battle(0)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("xiyou_t1012_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0
	var n := 101200
	for row in COSTS:
		n += 10
		var tag := "%d_%d" % [row[0], row[1]]
		# 1. 穿镇定照样少动卡面写的回合数
		var env := _env(row, true, n)
		var a: XActor = env.actor
		_foe_puts(env, 107)
		var calm_works: bool = int(a.state_turns.get(107, 0)) == 2  # 敌人给的睡眠 107（3 回合）减成 2，说明镇定真穿上了
		env.logic._state_remove(a, 107)
		_cast(env, row[1])
		var put := int(a.state_turns.get(row[2], 0))
		var lost := _lost(env)
		_check("calm_%s" % tag, calm_works and put == row[3] + 1 and lost == row[3], [calm_works, put, lost])
		env.logic.end_battle(0)

		# 2. 各条净化都去不掉，回合照走；同时挂着敌人的控制时只清敌人那份
		env = _env(row, false, n + 1)
		a = env.actor
		_cast(env, row[1])
		_foe_puts(env, 107)
		var both: bool = a.state_ids.has(107)
		# 挑净化对象的几处（璇、破印兵器、涤尘）不把次数浪费在代价上：只挑得到 107
		env.logic._state_remove(a, 107)
		var none: bool = XXuanBattle.first_cleansable(a, false) == 0 and not XTianqiBreaker._cleanseable_states(a).has(row[2]) and XTianqiWeakB3A.keeps(a, row[2])
		a.runtime_result = XResourceContext.empty_result()
		_foe_puts(env, 107)
		_check("pick_%s" % tag, none and XTianqiBreaker._cleanseable_states(a).has(107) and not XTianqiWeakB3A.keeps(a, 107), [none, a.state_turns])
		_purge_all(env)
		_check("purge_%s" % tag, both and not a.state_ids.has(107) and int(a.state_turns.get(row[2], 0)) == row[3] + 1, [both, a.state_ids, a.state_turns])
		_check("purge_turns_%s" % tag, _lost(env) == row[3])
		env.logic.end_battle(0)

	# 3. 同一个状态号：敌人给的照旧被镇定减、被净化；敌人又挂长了只清多出来的回合
	var lb: Array = COSTS[0]
	var e3 := _env(lb, true, 101301)
	_foe_puts(e3, 30)
	_check("foe30_calm", int(e3.actor.state_turns.get(30, 0)) == 1, e3.actor.state_turns)
	e3.logic.end_battle(0)
	for way in ["suit", "holy"]:
		e3 = _env(lb, false, 101302)
		var a3: XActor = e3.actor
		_foe_puts(e3, 30)
		var had: bool = int(a3.state_turns.get(30, 0)) == 2
		var purge := func(): return XTianqiSuits.cleanse_one_debuff(e3.logic, a3) if way == "suit" else XTianqiElementEffects._dispel_one(e3.logic, a3, a3)
		purge.call()
		_check("foe30_purged_%s" % way, had and not a3.state_ids.has(30), a3.state_turns)
		a3.runtime_result = XResourceContext.empty_result()
		_cast(e3, 164)
		_foe_puts(e3, 30)
		a3.state_turns[30] = 5  # 敌人挂的更长
		_foe_puts(e3, 107)
		purge.call()
		var one: bool = (int(a3.state_turns.get(30, 0)) == 2) != (not a3.state_ids.has(107))  # 一次只净化一个：107，或 30 里敌人多给的 3 回合
		purge.call()
		_check("same_state_%s" % way, one and int(a3.state_turns.get(30, 0)) == 2 and not a3.state_ids.has(107) and _lost(e3) == 1, a3.state_turns)
		e3.logic.end_battle(0)

	# 3b. 代价那一份跟着回合减：趴下 3 回合过了一回合剩 2，敌人再挂长到 5，净化后回到 2
	e3 = _env(COSTS[4], false, 101303)
	_cast(e3, 10007)
	_next(e3)
	_foe_puts(e3, 10826)
	e3.actor.state_turns[10826] = 5
	var cut := XTianqiSuits.cleanse_one_debuff(e3.logic, e3.actor)
	_check("cost_ticks", cut == 10826 and int(e3.actor.state_turns.get(10826, 0)) == 2, [cut, e3.actor.state_turns])
	e3.logic.end_battle(0)

	# 4. 自晕时敌人再挂同一个状态，镇定不能借机把代价减掉
	var e4 := _env(lb, true, 101304)
	_cast(e4, 164)
	_foe_puts(e4, 30)
	_check("calm_rehit", int(e4.actor.state_turns.get(30, 0)) == 2 and _lost(e4) == 1, e4.actor.state_turns)
	e4.logic.end_battle(0)

	# 5. 倒下、战斗结束照旧清掉；到期后敌人再挂的不沿用旧账
	var e5 := _env(COSTS[4], false, 101305)
	var a5: XActor = e5.actor
	_cast(e5, 10007)
	a5.add_state(1)
	var died: bool = not a5.state_ids.has(10826)
	a5.remove_state(1)
	_foe_puts(e5, 10826)
	var fresh: bool = a5.state_ids.has(10826) and XTianqiSuits.cleanse_one_debuff(e5.logic, a5) == 10826
	_check("death_clears", died and fresh and not a5.state_ids.has(10826), [died, fresh, a5.state_ids])
	e5.logic.end_battle(0)
	for result in [0, 1, 2]:
		for row in COSTS:
			var e6 := _env(row, false, 101306)
			_cast(e6, row[1])
			var had6: bool = e6.actor.state_ids.has(row[2])
			e6.logic.end_battle(result)
			_check("battle_end_%d_%d_%d" % [result, row[0], row[1]], had6 and not e6.actor.state_ids.has(row[2]) and e6.actor.self_costs.is_empty(), [had6, e6.actor.state_ids])

	# 6. 吕布学了 512 照旧免疫；七印「不愈」里代价照常到期，敌人给的照旧不到期
	var e7 := _setup_tq(6, 1, 101307, [164, 512])
	_cast(e7, 164)
	_check("lubu512_immune", not e7.actor.state_ids.has(30) and e7.logic.can_move(e7.actor))
	e7.logic.end_battle(0)
	var e8 := _env(lb, false, 101308)
	e8.logic.set_meta(XTianqiQiyinRule.META, {"rule": "no_cure"})
	_cast(e8, 164)
	_foe_puts(e8, 107)
	for _i in 4:
		for t in [1, 2]:
			e8.logic._tick_states(e8.actor, t)
	_check("no_cure", not e8.actor.state_ids.has(30) and int(e8.actor.state_turns.get(107, 0)) == 3, e8.actor.state_turns)
	e8.logic.remove_meta(XTianqiQiyinRule.META)

	# 6b. 璇的定星照旧挡敌人的硬控制，不挡自己放招的代价，也不白白耗掉
	var e9 := _env(lb, false, 101309, 177)
	var guard := {"until": XBinding.current_round() + 1, "numeric": false}
	XXuanBattle.data.dingxing = {6: guard}
	e9.logic.sequence_add_state(e9.actor, 107)
	var star_foe: bool = not e9.actor.state_ids.has(107) and XXuanBattle.data.dingxing.is_empty()
	XXuanBattle.data.dingxing = {6: guard}
	_cast(e9, 164)
	_check("dingxing", star_foe and e9.actor.state_ids.has(30) and XXuanBattle.data.dingxing.has(6), [star_foe, e9.actor.state_ids, XXuanBattle.data.dingxing])
	e9.logic.end_battle(0)

	# 7. 全库扫描：放完自己受控的招就这些，多一条就要来看是不是走了 put_own_state
	var found := _scan()
	print("SCAN ", found)
	_check("scan", found == ["10006:10896", "10007:10826", "10008:10896", "164:30", "2358:234", "2430:234", "515:30", "6039:1833"], found)

	# 8. 文字：净衣咒说清不含自身招式；自己放招的眩晕标不可净化，敌人给的照旧
	_check("text", str(XTianqiSkills.spec(5589).get("desc", [])).contains("全队解除控制（自身招式带来的除外）"))
	var cln := func(target: String) -> String:
		for kv in XTianqiStateTip.popup_data(30, "", target).kv_rows:
			if kv.label == "净化":
				return kv.text
		return ""
	_check("tip", cln.call("self") == "不可净化" and cln.call("enemy") == "可净化", [cln.call("self"), cln.call("enemy")])
	e8.logic.end_battle(0)
	await _test_cards()
	_test_ledger()
	_test_charmed()
	_test_yunshang()

	XEnemy.force_roll = -1.0
	print("TEST_RESULT=%s" % JSON.stringify({"name": "xiyou_t1012_self_cost", "passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
