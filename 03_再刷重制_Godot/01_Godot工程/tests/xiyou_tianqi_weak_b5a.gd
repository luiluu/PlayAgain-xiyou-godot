extends "res://tests/xiyou_tianqi_weak_b1b.gd"
## 天启篇弱者专属词条卡 5A（T885：5 小痔、25 雷加尔、33 晴明、65 孙权、69 花木兰、74 陈、105 唐三）专项。
## 设计稿 v0.6 第四、五、十节；夹具（搭场、固定命中、再次释放、通用八条）用卡 1B 专项的。

const ROWS := [[5, "w5", 315], [25, "w25", 227], [33, "w33", 676], [65, "w65", 2596], [69, "w69", 2415], [74, "w74", 2613], [105, "w105", 7020]]
const NAMES := {"w5": "痣之威", "w25": "萨满图腾", "w33": "五芒星封印", "w65": "制衡分气", "w69": "木兰兵法", "w74": "醉步", "w105": "魂环·联动"}


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_weak_b5a")
	XMessageBox.auto = true
	seed(20261223)
	_table5()
	_zhi()
	_zhi_field()
	_leijiaer()
	_qingming()
	_sunquan()
	_mulan()
	_chen()
	_chen_ai()
	_tangsan()
	_skips()
	_astray()
	_no_dragon()
	_settle65()
	for row in ROWS:
		_common(row[0], row[1], row[2])
	XTianqiWeakAffix.test_entries.clear()
	_check("all_ran", results.size() >= 340, results.size())  # 中途脚本报错会少跑一段，不能当全过
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", str(r.detail).left(400))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _st(lg, a, key: String) -> Dictionary:
	return XTianqiWeakAffix.stock(lg, a, key)


## 完整的回合末：状态减回合
func _tick(lg) -> void:
	for b in lg.enemies + lg.actors:
		lg._tick_states(b, 2)
	_next_turn(lg)


func _clean(lg) -> void:
	for e in lg.enemies:
		for id in e.state_ids.duplicate():
			e.remove_state(id)
		e.hp = e.mhp
		e.param_mark_dirty()
		e.param_refresh()


func _acts(logs: Array) -> Array:
	return logs.filter(func(l): return l is Dictionary and l.get("type") == "action").map(func(l): return int(l.skill.id))


## 敌人主动打一下 t（同 act 的根）
func _foe_hit(lg, e, t, segs := 1) -> Array:
	XTianqiWeakAffix.root_begin(lg, e, {"id": 1})
	for i in segs:
		XTianqiWeakAffix.note_hit(lg, e, {"id": 1}, t, {"type": "hit", "hp": 1.0})
	return XTianqiWeakAffix.root_end(lg)


func _boss(e: XEnemy) -> void:
	e.boss_difficulty_boss = true


## T945：原标记为假、只有启封首领判定认得出的首领
func _boss_unflagged(e: XEnemy, on := true) -> void:
	e.boss_difficulty_boss = false
	var rec := e.data().duplicate(true)
	rec["_qiyin_boss"] = true
	e.horseman = {"rec": rec, "knight": false} if on else {}


func _table5() -> void:
	for k in NAMES:
		var e: Dictionary = XTianqiWeakAffix.data().entries[k]
		_check(k + "_row", e.name == NAMES[k] and bool(e.enabled) == (k != "w48") and str(e.card) != "" and XTianqiSkills.is_weak(int(e.actor), true), e.name)
		_on(k)
	for r in ROWS:
		var lg := _logic([r[0], 1, 2])
		var a := _ready_actor(lg, r[0], [], r[1])
		_check(r[1] + "_card", str(XTianqiWeakCard.card_rows(a.equips[0])).contains(NAMES[r[1]]) and not XTianqiWeakCard.book_lines(r[0]).is_empty())
		for id in XTianqiWeakAffix.entry(r[1]).proj:  # 每条说明替换都要真换上，末行都在
			var raw: Dictionary = XDB.rec("Skills", int(id))
			var v := XTianqiWeakAffix.skill_view(raw, a)
			var p: Dictionary = XTianqiWeakAffix.entry(r[1]).proj[id]
			var ok := str(v.note).contains("专属·" + NAMES[r[1]])
			for w in p.get("sub", {}):
				ok = ok and str(raw.note).contains(w) and not str(v.note).contains(w)
			_check("%s_note_%s" % [r[1], id], ok)
		lg.end_battle(0)
	for i in 3:
		_check("frost_state_%d" % i, is_equal_approx(float(XDB.rec("States", XTianqiWeakB5A.FROST[i]).traits[0].value), 0.9 - 0.1 * i) and is_equal_approx(float(XDB.rec("States", XTianqiWeakB5A.CRACK[i]).traits[0].value), 0.95 - 0.05 * i))
	for id in range(10876, 10882):
		var s := XDB.rec("States", id)
		_check("seal_state_%d" % id, int(s.autoRemovalTiming) == 2 and int(s.maxTurns) == 3 and (s.traits as Array).size() == (1 if id in [10877, 10880] else 2), [s.autoRemovalTiming, s.maxTurns])


# ---- 5 ----

func _zhi() -> void:
	var lg := _logic([5, 1, 2])
	var a := _ready_actor(lg, 5, [169, 315, 2770, 1236], "")
	for id in [3516, 4766]:
		if a.skill_ids.has(id):
			a.forget_skill(id)
	var f: Array = lg.enemies
	_clean(lg)
	_act(lg, a, 315)
	_check("w5_bare_all", f.all(func(e): return e.state_ids.has(23)))
	_clean(lg)
	_exclusive(a, "w5")
	f[2].add_param(0, 1e12)
	f[2].param_refresh()
	var agi: float = f[2].param(6)
	_act(lg, a, 315)
	_check("w5_storm_top_hp", XTianqiWeakB5A.layer(f[2], XTianqiWeakB5A.FROST) == 1 and f.all(func(e): return not e.state_ids.has(23)) and f.filter(func(e): return XTianqiWeakB5A.layer(e, XTianqiWeakB5A.FROST) > 0).size() == 1)
	_check("w5_agi_90", _near(f[2].param(6), agi * 0.9), [agi, f[2].param(6)])
	_check("w5_badge", XTianqiWeakAffix.badges(lg, f[2]) == ["冻疮 1"], XTianqiWeakAffix.badges(lg, f[2]))
	_act(lg, a, 2770, f[0])
	_check("w5_single_main", XTianqiWeakB5A.layer(f[0], XTianqiWeakB5A.FROST) == 1 and XTianqiWeakB5A.layer(f[2], XTianqiWeakB5A.FROST) == 1 and not f[0].state_ids.has(26) and f[0].state_ids.has(72), f[0].state_ids)
	f[2].remove_state(XTianqiWeakB5A.FROST[0])
	_act(lg, a, 315)
	_check("w5_storm_marked", XTianqiWeakB5A.layer(f[0], XTianqiWeakB5A.FROST) == 2 and XTianqiWeakB5A.layer(f[2], XTianqiWeakB5A.FROST) == 0)
	_act(lg, a, 315)
	_act(lg, a, 315)
	_check("w5_cap3", XTianqiWeakB5A.layer(f[0], XTianqiWeakB5A.FROST) == 3 and f[0].state_ids.filter(func(x): return XTianqiWeakB5A.FROST.has(x)).size() == 1 and int(f[0].state_turns[XTianqiWeakB5A.FROST[2]]) == 2, f[0].state_ids)
	var free: float = f[1].param(6) / maxf(1.0, f[1].param_base(6))
	_check("w5_agi_70", _near(f[0].param_rate(6), 0.7), [f[0].param_rate(6), free])
	# 和别的减速只算较重的一边
	f[0].add_state(26)
	_check("w5_heavier_frost", _near(f[0].param_rate(6), 0.7), f[0].param_rate(6))
	f[0].add_state(560)
	f[0].add_state(61)
	_check("w5_heavier_rest", _near(f[0].param_rate(6), 1.0 - 0.2 - 0.1 - 0.15), f[0].param_rate(6))
	_clean(lg)
	# 吃我一痔：第一段就叠，后面几段吃到「被减速」加伤
	_act(lg, a, 2770, f[1])
	var slow := _f(a, f[1], XDB.rec("Skills", 2770))
	_clean(lg)
	_check("w5_slow_bonus", _near(slow, _f(a, f[1], XDB.rec("Skills", 2770)) * 1.2), slow)
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 2770))
	XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", 2770))
	for i in 4:
		XTianqiWeakAffix.note_hit(lg, a, XDB.rec("Skills", 2770), f[1], {"type": "hit", "hp": 1.0})
		_check("w5_seg_%d" % i, XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.FROST) == 1)
	XTianqiWeakAffix.root_end(lg)
	# 追加的强化版不带冰冷、不多叠
	a.learn_skill(3516)
	_clean(lg)
	var logs := _act(lg, a, 2770, f[1])
	_check("w5_follow_clean", _acts(logs).has(3513) and XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.FROST) == 1 and not f[1].state_ids.has(523) and f[1].state_ids.has(380), [_acts(logs), f[1].state_ids])
	a.forget_skill(3516)
	# 回合：普通、首领都是 2 回合；隔回合再打能叠上去
	for boss in [false, true]:
		_clean(lg)
		f[1].boss_difficulty_boss = boss
		_act(lg, a, 2770, f[1])
		_check("w5_turns_%s" % boss, int(f[1].state_turns[XTianqiWeakB5A.FROST[0]]) == 2)
		_tick(lg)
		_act(lg, a, 2770, f[1])
		_tick(lg)
		_check("w5_stack_across_%s" % boss, XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.FROST) == 2)
		_tick(lg)
		_check("w5_expire_%s" % boss, XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.FROST) == 0 and _near(f[1].param_rate(6), 1.0))
	# 首领被驱散、免疫照旧
	_act(lg, a, 2770, f[1])
	lg._state_remove(f[1], XTianqiWeakB5A.FROST[0])
	_check("w5_dispel", XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.FROST) == 0)
	f[1].boss_difficulty_boss = false
	# T945：冰音 +1 回合只给小怪；原标记漏掉的首领也不多
	var worn = a.equips[2]
	a.keep_unequippable = true
	a.equips[2] = XGear.create("armor", 3674, lg.state)
	for boss in [false, true]:
		_clean(lg)
		_boss_unflagged(f[1], boss)
		_act(lg, a, 2770, f[1])
		_check("w5_ice_extra_%s" % boss, XTianqiSkills.owns(a, "e3674") and int(f[1].state_turns.get(XTianqiWeakB5A.FROST[0], 0)) == (2 if boss else 3), [XTianqiSkills.owns(a, "e3674"), f[1].state_turns])
	_boss_unflagged(f[1], false)
	a.equips[2] = worn
	# 再次释放不多叠
	_clean(lg)
	_recast_gear(a)
	lg.recast = true
	logs = _act(lg, a, 2770, f[1])
	_check("w5_recast_one", _recast_hits(logs, a, f[1]) > 0 and XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.FROST) == 1 and not f[1].state_ids.has(26), [_recast_hits(logs, a, f[1]), XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.FROST)])
	lg.recast = false
	# 没打中不叠
	_clean(lg)
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 2770))
	XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", 2770))
	XTianqiWeakAffix.note_hit(lg, a, XDB.rec("Skills", 2770), f[1], {"type": "hit", "hp": 0.0, "missed": true})
	XTianqiWeakAffix.root_end(lg)
	_check("w5_miss", XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.FROST) == 0)
	lg.end_battle(0)


func _zhi_field() -> void:
	for up in [false, true]:
		var lg := _logic([5, 1, 2])
		var a := _ready_actor(lg, 5, [3516] + ([4766] if up else []), "w5")
		_clean(lg)
		for e in lg.enemies:
			e.add_state(560)
		lg.enemies[1].add_param(0, 1e12)
		lg.enemies[1].param_refresh()
		lg.enemies[1].hp = lg.enemies[1].mhp
		XTianqiWeakB5A.battle_start(lg)
		_check("w5_field_%s" % up, XTianqiWeakB5A.layer(lg.enemies[1], XTianqiWeakB5A.FROST) == (2 if up else 1) and lg.enemies.all(func(e): return not e.state_ids.has(560)), lg.enemies.map(func(e): return e.state_ids))
		lg.end_battle(0)
	# 真开场：没戴照旧人人有
	var l2 := _logic([5, 1, 2])
	var b := _ready_actor(l2, 5, [3516], "")
	for e in l2.enemies:
		e.add_state(560)
	XTianqiWeakB5A.battle_start(l2)
	_check("w5_field_bare", l2.enemies.all(func(e): return e.state_ids.has(560)), b.actor_id)
	l2.end_battle(0)


# ---- 25 ----

func _leijiaer() -> void:
	var lg := _logic([25, 1, 2])
	var a := _ready_actor(lg, 25, [227, 228, 329, 5134, 5139], "w25")
	for id in [545]:
		if a.skill_ids.has(id):
			a.forget_skill(id)
	var e: XEnemy = lg.enemies[0]
	_clean(lg)
	var logs := _act(lg, a, 227, e)
	_check("w25_stone_turtle", _acts(logs) == [227, 5138] and e.state_ids.has(912) and XTianqiWeakAffix.badges(lg, a) == ["图腾 龟"], [_acts(logs), XTianqiWeakAffix.badges(lg, a)])
	_next_turn(lg)
	logs = _act(lg, a, 227, e)
	_check("w25_same_no_dragon", _acts(logs) == [227, 5138] and _st(lg, a, "w25").got == ["龟"])
	_next_turn(lg)
	logs = _act(lg, a, 228, e)
	_check("w25_dragon", _acts(logs) == [228, 5135, 5140] and (_st(lg, a, "w25").got as Array).is_empty() and _texts(logs).contains("龟魂、豹魂"), [_acts(logs), _texts(logs)])
	logs = _act(lg, a, 227, e)
	_check("w25_once_per_turn", _acts(logs) == [227], _acts(logs))
	_next_turn(lg)
	_act(lg, a, 2, a)
	_next_turn(lg)
	logs = _act(lg, a, 227, e)
	_check("w25_guard_deer", _acts(logs) == [227, 5137], _acts(logs))
	_next_turn(lg)
	_act(lg, a, 329, a)
	_next_turn(lg)
	logs = _act(lg, a, 228, e)
	_check("w25_wild_bear_dragon", _acts(logs) == [228, 5136, 5140], _acts(logs))
	_next_turn(lg)
	_next_turn(lg)
	logs = _act(lg, a, 228, e)
	_check("w25_last_turn_only", _acts(logs) == [228, 5135], _acts(logs))
	# 豹魂首领留 2 回合，别的照首领折
	_next_turn(lg)
	_clean(lg)
	_boss(e)
	_act(lg, a, 228, e)
	_check("w25_panther_boss", int(e.state_turns.get(909, 0)) == 2, e.state_turns)
	_next_turn(lg)
	_clean(lg)
	_boss_unflagged(e)
	_act(lg, a, 228, e)
	_check("w25_panther_boss_unflagged", int(e.state_turns.get(909, 0)) == 2, e.state_turns)
	_boss_unflagged(e, false)
	_boss(e)
	_next_turn(lg)
	_act(lg, a, 227, e)
	_check("w25_turtle_boss", int(e.state_turns.get(912, 0)) == 1, e.state_turns)
	e.boss_difficulty_boss = false
	# 没学心无旁羁不出苍龙
	a.forget_skill(5139)
	_st(lg, a, "w25").got = ["龟"]
	_next_turn(lg)
	logs = _act(lg, a, 228, e)
	_check("w25_need_5139", _acts(logs) == [228, 5135], _acts(logs))
	a.learn_skill(5139)
	# 风怒变成再次释放：没有兽魂、不计数
	a.learn_skill(545)
	_st(lg, a, "w25").got = ["龟"]
	_next_turn(lg)
	logs = _act(lg, a, 228, e)
	_check("w25_wind_again", _acts(logs) == [228, 228] and _st(lg, a, "w25").got == ["龟"], _acts(logs))
	a.forget_skill(545)
	# 词条的再次释放不多唤
	_recast_gear(a)
	lg.recast = true
	_next_turn(lg)
	logs = _act(lg, a, 227, e)
	_check("w25_recast", _acts(logs).count(5138) == 1 and _st(lg, a, "w25").got == ["龟"], _acts(logs))
	lg.recast = false
	lg.end_battle(0)


# ---- 33 ----

func _qingming() -> void:
	var lg := _logic([33, 1, 2])
	var a := _ready_actor(lg, 33, [674, 675, 676, 679], "w33")
	for id in [6918, 6920, 677]:
		if a.skill_ids.has(id):
			a.forget_skill(id)
	var e: XEnemy = lg.enemies[0]
	for row in [[675, 10876], [679, 10877], [674, 10878], [0, 10878]]:
		_clean(lg)
		_exclusive(a, "w33")
		_st(lg, a, "w33").erase("last")
		if row[0] > 0:
			_act(lg, a, row[0], e)
		_act(lg, a, 2, a)  # 防御不算放招
		_act(lg, a, 676)
		_check("w33_after_%d" % row[0], lg.enemies.all(func(x): return x.state_ids.has(row[1]) and not x.state_ids.has(62)) and int(e.state_turns[row[1]]) == 3, e.state_ids)
	_act(lg, a, 676)
	_check("w33_no_stack", e.state_ids.count(10878) == 1 and _near(e.param_rate(2), 0.75), e.param_rate(2))
	# 敏捷封印和停滞只算较重的
	_clean(lg)
	e.add_state(10877)
	e.add_state(61)
	_check("w33_stasis_heavier", _near(e.param_rate(6), 0.75), e.param_rate(6))
	e.remove_state(10877)
	e.add_state(1032)
	e.remove_state(61)
	e.add_state(10877)
	_check("w33_stasis_one", _near(e.param_rate(6), 0.7), e.param_rate(6))
	e.add_state(XTianqiWeakB5A.FROST[2])
	_check("w33_with_frost", _near(e.param_rate(6), 0.7), e.param_rate(6))
	# 单体心法版
	_clean(lg)
	_act(lg, a, 674, e)
	var sh := _shape(lg, a, 6922, [e])
	_check("w33_one", (sh.skill.effects as Array).any(func(x): return int(x.code) == 21 and int(x.dataId) == 10881) and not (sh.skill.effects as Array).any(func(x): return int(x.dataId) == 1033))
	# 首领照折、到期会掉
	_boss(e)
	_act(lg, a, 676)
	_check("w33_boss_half", int(e.state_turns.get(10878, 0)) == 2, str([e.state_turns, e.state_ids]))
	_tick(lg)
	_tick(lg)
	_check("w33_expire", not e.state_ids.has(10878) and _near(e.param_rate(2), 1.0), e.state_ids)
	e.boss_difficulty_boss = false
	_recast_gear(a)
	_clean(lg)
	_act(lg, a, 675)
	lg.recast = true
	var logs := _act(lg, a, 676)
	_check("w33_recast_same", _recast_hits(logs, a) > 0 and e.state_ids.has(10876) and not e.state_ids.has(10878) and not e.state_ids.has(62), e.state_ids)
	lg.recast = false
	lg.end_battle(0)


# ---- 65 ----

func _hp(lg, v: Array) -> void:
	for i in v.size():
		lg.actors[i].hp = floorf(lg.actors[i].mhp * v[i])
		lg.actors[i].tp = 10


func _cast65(lg, a) -> Array:
	a.mp = a.mmp
	a.cooldowns.clear()
	return lg.act(a, XDB.rec("Skills", 2584), a)


func _sunquan() -> void:
	var lg := _logic([65, 1, 2, 3])
	var a := _ready_actor(lg, 65, [2584], "w65")
	_check("w65_team", lg.actors.size() == 4, lg.actors.size())
	_hp(lg, [0.4, 1.0, 0.9, 0.5])
	var logs := _cast65(lg, a)
	var tp: Array = lg.actors.map(func(x): return int(x.tp))
	_check("w65_tp", tp == [10, 30, 30, 10] and _texts(logs).contains("制衡分气"), tp)
	_check("w65_no_heal", _near(float(a.hp) / a.mhp, 0.7), float(a.hp) / a.mhp)
	_hp(lg, [1.0, 0.72, 0.7, 0.7])
	_cast65(lg, a)
	_check("w65_self", lg.actors.map(func(x): return int(x.tp)) == [30, 10, 10, 10], lg.actors.map(func(x): return int(x.tp)))
	_hp(lg, [0.7, 0.72, 0.68, 0.7])
	_cast65(lg, a)
	_check("w65_small_none", lg.actors.all(func(x): return int(x.tp) == 10))
	_hp(lg, [0.1, 1.0, 0.9, 0.95])
	_cast65(lg, a)
	_check("w65_three", lg.actors.map(func(x): return int(x.tp)) == [10, 30, 30, 30])
	_hp(lg, [0.1, 1.0, 1.0, 1.0])
	lg.actors[1].tp = lg.actors[1].max_tp() - 5
	_cast65(lg, a)
	_check("w65_tp_cap", _near(lg.actors[1].tp, lg.actors[1].max_tp()), lg.actors[1].tp)
	_recast_gear(a)
	lg.recast = true
	_hp(lg, [0.1, 1.0, 0.9, 0.95])
	_cast65(lg, a)
	_check("w65_recast_once", lg.actors.map(func(x): return int(x.tp)) == [10, 30, 30, 30])
	lg.recast = false
	_exclusive(a, "")
	_hp(lg, [0.4, 1.0, 0.9, 0.5])
	_cast65(lg, a)
	var free_tp := floori(XSkillMastery.actual(a, 2584, true) / float(XTianqiSkillPeak.conf().free_tp_every))  # T884：不花蓝和 TP 的招按等级回一点 TP（T900 起默认开）
	_check("w65_bare", _near(float(a.hp) / a.mhp, 0.75) and lg.actors.map(func(x): return int(x.tp)) == [10 + free_tp, 10, 10, 10], [float(a.hp) / a.mhp, free_tp, lg.actors.map(func(x): return x.tp)])
	lg.end_battle(0)


# ---- 69 ----

func _arm(lg, a, wt: int) -> void:
	_exclusive(a, "w69")
	a.equips[0].wtypeId = wt
	a.param_mark_dirty()
	XTianqiWeakAffix._store(lg).erase("w69")
	XTianqiWeakB5A.battle_start(lg)


func _mulan() -> void:
	var lg := _logic([69, 1, 2])
	var a := _ready_actor(lg, 69, [2414, 2415, 2419], "w69")
	var f: Array = lg.enemies
	var tags := {11: "刀剑", 2: "刀剑", 9: "长兵", 7: "长兵", 4: "重兵", 3: "重兵", 8: "", 1: ""}
	for wt in tags:
		_arm(lg, a, wt)
		_check("w69_mode_%d" % wt, XTianqiWeakAffix.badges(lg, a) == ([] if tags[wt] == "" else [tags[wt]]), XTianqiWeakAffix.badges(lg, a))
	_arm(lg, a, 11)
	_clean(lg)
	var sv: Dictionary = XTianqiWeakB5A.view(lg, a, XTianqiWeakAffix.skill_view(XDB.rec("Skills", 2415), a))
	_check("w69_view", int(sv.scope) == 1 and str(sv.note).contains("三段专攻主目标") and str(sv.note).contains("物理攻击×230%") and str(sv.note).contains("单个敌人") and not str(sv.note).contains("天崩击"), str(sv.note).right(500))
	_check("w69_coef", _near(_f(a, f[1], sv) / XTianqiSkills.level_scale(a), a.param(2) * 2.3))
	_check("w69_in_menu", lg.battle_skills(a).filter(func(s): return int(s.id) == 2415).all(func(s): return int(s.scope) == 1))
	var logs := _act(lg, a, 2415, f[1])
	_check("w69_blade", _hits(logs, a, f[1]) == 3 and _hits(logs, a) == 3 and _acts(logs) == [2415], [_hits(logs, a), _acts(logs)])
	_arm(lg, a, 9)
	logs = _act(lg, a, 2415, f[1])
	_check("w69_long3", _hits(logs, a) == 3 and _hits(logs, a, f[1]) == 1 and _hits(logs, a, f[0]) == 1 and _acts(logs) == [2415], _hits(logs, a, f[1]))
	for i in range(2, f.size()):
		f[i].hp = 0.0
		lg._die(f[i])
	a.tp = 100
	logs = lg.act(a, XDB.rec("Skills", 2415), f[1])
	_check("w69_long2", _hits(logs, a, f[1]) == 2 and _hits(logs, a, f[0]) == 1, [_hits(logs, a, f[1]), _hits(logs, a, f[0])])
	_act(lg, a, 2414, f[1])
	_arm(lg, a, 4)
	_clean(lg)
	logs = _act(lg, a, 2415, f[1])
	_check("w69_heavy", _hits(logs, a, f[1]) == 3 and XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.CRACK) == 3 and _near(f[1].param_rate(3), 0.85) and int(f[1].state_turns[XTianqiWeakB5A.CRACK[2]]) == 2, [XTianqiWeakB5A.layer(f[1], XTianqiWeakB5A.CRACK), f[1].param_rate(3)])
	_act(lg, a, 2415, f[1])
	_check("w69_heavy_cap", _near(f[1].param_rate(3), 0.85))
	_check("w69_heavy_coef", _near(_f(a, f[0], XTianqiWeakB5A.view(lg, a, XDB.rec("Skills", 2415))), _f(a, f[0], XDB.rec("Skills", 2415)) * 205.0 / 200.0))
	_clean(lg)
	_boss(f[1])
	_act(lg, a, 2415, f[1])
	_check("w69_heavy_boss", int(f[1].state_turns.get(XTianqiWeakB5A.CRACK[2], 0)) == 1)
	f[1].boss_difficulty_boss = false
	_check("w69_attack_same", is_same(XTianqiWeakB5A.view(lg, a, XDB.rec("Skills", 10718)), XDB.rec("Skills", 10718)))
	# 一场不变：倒下再站起来打法还在
	a.hp = 0.0
	lg._die(a)
	a.remove_state(1)
	a.hp = a.mhp
	_check("w69_keep_after_down", XTianqiWeakAffix.badges(lg, a) == ["重兵"])
	_recast_gear(a)
	_clean(lg)
	lg.recast = true
	logs = _act(lg, a, 2415, f[1])
	_check("w69_recast", _recast_hits(logs, a, f[1]) == 3 and _near(f[1].param_rate(3), 0.85), _recast_hits(logs, a, f[1]))
	lg.recast = false
	_arm(lg, a, 8)
	logs = _act(lg, a, 2415, f[1])
	_check("w69_gun_native", _acts(logs) == [2415, 2420], _acts(logs))
	lg.end_battle(0)


# ---- 74 ----

func _chen() -> void:
	var lg := _logic([74, 1, 2])
	var a := _ready_actor(lg, 74, [2609, 2611, 2612, 2613, 2619], "w74")
	var e: XEnemy = lg.enemies[0]
	a.remove_state(266)
	_act(lg, a, 2612, e)
	_check("w74_fist_none", not a.state_ids.has(266))
	_foe_hit(lg, e, a, 5)
	_check("w74_hit_one", XTianqiWeakB5A.calm(lg, a) == 1 and XTianqiWeakAffix.badges(lg, a) == ["凝神 1"], XTianqiWeakB5A.calm(lg, a))
	_foe_hit(lg, e, a)
	_check("w74_once_per_turn", XTianqiWeakB5A.calm(lg, a) == 1)
	_next_turn(lg)
	_foe_hit(lg, e, lg.actors[1])
	_check("w74_other_hit", XTianqiWeakB5A.calm(lg, a) == 1)
	_foe_hit(lg, e, a)
	_next_turn(lg)
	_foe_hit(lg, e, a)
	_check("w74_cap2", XTianqiWeakB5A.calm(lg, a) == 2 and XTianqiWeakAffix.badges(lg, a) == ["凝神 2"])
	_act(lg, a, 2612, e)
	_check("w74_fist_spends", XTianqiWeakB5A.calm(lg, a) == 0, XTianqiWeakB5A.calm(lg, a))  # T899：醉拳照卡面把凝神全用掉，戴醉步也一样
	_act(lg, a, 2611, e)
	_act(lg, a, 2609, e)
	_check("w74_refill", XTianqiWeakB5A.calm(lg, a) == 2, XTianqiWeakB5A.calm(lg, a))
	var logs := _act(lg, a, 2613, e)
	_check("w74_dragon_extra", _hits(logs, a, e) == 4 and XTianqiWeakB5A.calm(lg, a) == 0 and _texts(logs).contains("一并砸出"), [_hits(logs, a, e), XTianqiWeakB5A.calm(lg, a)])
	_act(lg, a, 2609, e)
	_check("w74_fire_one", XTianqiWeakB5A.calm(lg, a) == 1)
	logs = _act(lg, a, 2613, e)
	_check("w74_one_plain", _hits(logs, a, e) == 3 and XTianqiWeakB5A.calm(lg, a) == 0, _hits(logs, a, e))
	_act(lg, a, 2611, e)
	_foe_hit(lg, e, a)
	_next_turn(lg)
	_foe_hit(lg, e, a)
	_check("w74_crane_plus_hit", XTianqiWeakB5A.calm(lg, a) == 2)
	a.remove_state(266)
	_check("w74_dispel_all", XTianqiWeakB5A.calm(lg, a) == 0)
	_act(lg, a, 2611, e)
	_act(lg, a, 2609, e)
	_check("w74_two_givers", XTianqiWeakB5A.calm(lg, a) == 2)
	# 被控照得；闪开不算
	a.remove_state(266)
	XTianqiWeakB5A.calm(lg, a)
	_next_turn(lg)
	XTianqiWeakAffix.root_begin(lg, e, {"id": 1})
	XTianqiWeakAffix.note_hit(lg, e, {"id": 1}, a, {"type": "hit", "hp": 0.0, "evaded": true})
	XTianqiWeakAffix.root_end(lg)
	_check("w74_evade_none", XTianqiWeakB5A.calm(lg, a) == 0)
	# 额外那段 60%
	_check("w74_coef", int(XTianqiWeakAffix.entry("w74").b5a.pct) == 60)
	_recast_gear(a)
	_act(lg, a, 2611, e)
	_act(lg, a, 2609, e)
	lg.recast = true
	logs = _act(lg, a, 2613, e)
	_check("w74_recast_one_extra", _texts(logs).count("一并砸出") == 1 and XTianqiWeakB5A.calm(lg, a) == 0, _texts(logs))
	lg.recast = false
	_exclusive(a, "")
	a.add_state(266)
	_act(lg, a, 2612, e)
	_check("w74_bare_fist", not a.state_ids.has(266), a.state_ids)  # 不戴也是用掉、不再给
	lg.end_battle(0)


# ---- 105 ----

func _tangsan() -> void:
	var lg := _logic([105, 1, 2])
	var a := _ready_actor(lg, 105, [7020, 7021, 7022, 7023, 7030, 7031], "w105")
	var f: Array = lg.enemies
	var all3 := func(e): return e.state_ids.has(1604) and e.state_ids.has(1606) and e.state_ids.has(1615)
	var none := func(e): return not e.state_ids.has(1604) and not e.state_ids.has(1606) and not e.state_ids.has(1615)
	_clean(lg)
	_act(lg, a, 7020)
	_check("w105_first_none", f.all(none) and XTianqiWeakAffix.badges(lg, a) == ["魂环 1"], XTianqiWeakAffix.badges(lg, a))
	_act(lg, a, 7021)
	_act(lg, a, 7022)
	_check("w105_second", f.all(none) and XTianqiWeakAffix.badges(lg, a) == ["魂环 2"], XTianqiWeakAffix.badges(lg, a))
	_boss(f[1])
	var logs := _act(lg, a, 7023)
	_check("w105_close", f.all(all3) and int(f[0].state_turns[1604]) == 3 and int(f[0].state_turns[1606]) == 3 and int(f[0].state_turns[1615]) == 3 and _texts(logs).contains("收紧"), f[0].state_turns)
	_check("w105_boss", int(f[1].state_turns[1615]) == 2 and int(f[1].state_turns[1604]) == 2, f[1].state_turns)
	f[1].boss_difficulty_boss = false
	_check("w105_reset", XTianqiWeakAffix.badges(lg, a).is_empty())
	_clean(lg)
	for bad in [7031, 2, 1]:
		_act(lg, a, 7020)
		_act(lg, a, 7022)
		_act(lg, a, bad, a if bad == 2 else f[0])
		_act(lg, a, 7023)
		_check("w105_break_%d" % bad, f.all(none), f[0].state_ids)
	_act(lg, a, 7022)
	_act(lg, a, 7020)
	_act(lg, a, 7023)
	_check("w105_order", f.all(none))
	_act(lg, a, 7020)
	_act(lg, a, 7020)
	_act(lg, a, 7022)
	_act(lg, a, 7023)
	_check("w105_repeat_first", f.all(all3))
	_clean(lg)
	_recast_gear(a)
	lg.recast = true
	_act(lg, a, 7020)
	_act(lg, a, 7022)
	_check("w105_recast_step", int(_st(lg, a, "w105").step) == 2 and f.all(none), _st(lg, a, "w105"))
	lg.recast = false
	_exclusive(a, "")
	_act(lg, a, 7020)
	_check("w105_bare", f.all(func(e): return e.state_ids.has(1604)))
	lg.end_battle(0)


# ---- 返修（T885 复核 P1-1、P1-2、P2-1、P3-1）----

const STUN := 10
const RAGE := 7  # 1 级：打对方
const CHARM := 9  # 3 级：打自己人


## 自己人挨自己人的打也不倒（倒下会清库存）
func _tough(lg) -> void:
	for x in lg.actors:
		x.add_param(0, 1e12)
		x.param_refresh()
		x.hp = x.mhp


## 带着状态行动一次再解掉（回合数照走，所以每次重挂）
func _act_with(lg, a, state: int, id: int, t = null) -> Array:
	a.add_state(state)
	_check("st_%d_%d_on" % [state, id], a.state_ids.has(state) and lg.can_move(a) == (state != STUN) and XConfusion.confused(a) == (state != STUN), a.state_ids)
	var logs := _act(lg, a, id, t)
	a.remove_state(state)
	return logs


## 被控制跳过的行动没有执行：七人都不记、不清、不触发
func _skips() -> void:
	var lg := _logic([25, 1, 2])
	var a := _ready_actor(lg, 25, [227, 228, 329, 5134, 5139], "w25")
	a.forget_skill(545)
	var e: XEnemy = lg.enemies[0]
	for id in [2, 329]:
		_act_with(lg, a, STUN, id, a)
		_next_turn(lg)
		var l1 := _act(lg, a, 227, e)
		_check("skip_w25_%d" % id, _acts(l1) == [227, 5138], _acts(l1))
		_next_turn(lg)
	a.guarding = true  # 同一回合前一次防御留下的，不能算这次也防御了
	_act_with(lg, a, STUN, 2, a)
	a.guarding = false
	_check("skip_w25_stale_guard", (_st(lg, a, "w25").get("now", {}) as Dictionary).is_empty(), _st(lg, a, "w25"))
	lg.end_battle(0)
	lg = _logic([33, 1, 2])
	a = _ready_actor(lg, 33, [674, 675, 676, 679, 6918, 6921, 6922], "w33")
	for row in [[675, 10876], [679, 10877]]:
		_clean(lg)
		_act(lg, a, row[0], lg.enemies[0])
		_act_with(lg, a, STUN, 674, lg.enemies[0])
		_check("skip_w33_last_%d" % row[0], int(_st(lg, a, "w33").last) == row[0], _st(lg, a, "w33"))
		_act(lg, a, 676)
		_check("skip_w33_%d" % row[0], lg.enemies.all(func(x): return x.state_ids.has(row[1])), lg.enemies[0].state_ids)
	lg.end_battle(0)
	lg = _logic([105, 1, 2])
	a = _ready_actor(lg, 105, [7020, 7022, 7023], "w105")
	_act(lg, a, 7020)
	_act(lg, a, 7022)
	for id in [7023, 2, 1, 7020]:
		_act_with(lg, a, STUN, id, a if id == 2 else lg.enemies[0])
		_check("skip_w105_%d" % id, int(_st(lg, a, "w105").get("step", 0)) == 2, _st(lg, a, "w105"))
	_clean(lg)
	_act(lg, a, 7023)
	_check("skip_w105_close", lg.enemies.all(func(x): return x.state_ids.has(1604)), lg.enemies[0].state_ids)
	lg.end_battle(0)
	# 其余四人：本来就只认打中、放完，照样锁住
	lg = _logic([5, 1, 2])
	a = _ready_actor(lg, 5, [169, 315, 2770], "w5")
	_clean(lg)
	_act_with(lg, a, STUN, 2770, lg.enemies[0])
	_check("skip_w5", lg.enemies.all(func(x): return XTianqiWeakB5A.layer(x, XTianqiWeakB5A.FROST) == 0))
	lg.end_battle(0)
	lg = _logic([65, 1, 2, 3])
	a = _ready_actor(lg, 65, [2584], "w65")
	_hp(lg, [0.1, 1.0, 1.0, 1.0])
	a.add_state(STUN)
	_cast65(lg, a)
	a.remove_state(STUN)
	_check("skip_w65", lg.actors.all(func(x): return int(x.tp) <= 10), lg.actors.map(func(x): return int(x.tp)))
	lg.end_battle(0)
	lg = _logic([69, 1, 2])
	a = _ready_actor(lg, 69, [2414, 2415], "w69")
	_arm(lg, a, 4)
	_clean(lg)
	_act_with(lg, a, STUN, 2415, lg.enemies[1])
	_check("skip_w69", lg.enemies.all(func(x): return XTianqiWeakB5A.layer(x, XTianqiWeakB5A.CRACK) == 0))
	lg.end_battle(0)
	lg = _logic([74, 1, 2])
	a = _ready_actor(lg, 74, [2609, 2611, 2612, 2613], "w74")
	a.remove_state(266)
	_act(lg, a, 2611, lg.enemies[0])
	_act(lg, a, 2609, lg.enemies[0])
	for id in [2613, 2612, 2611]:
		_act_with(lg, a, STUN, id, lg.enemies[0])
		_check("skip_w74_%d" % id, XTianqiWeakB5A.calm(lg, a) == 2, XTianqiWeakB5A.calm(lg, a))
	lg.end_battle(0)


## 混乱类（自动战斗时保留自己的招）：照原招打，专属的改招、追招、减益、记数一概不动
func _astray() -> void:
	var lg := _logic([69, 1, 2])
	var a := _ready_actor(lg, 69, [2414, 2415, 2419], "w69")
	_tough(lg)
	var raw: Dictionary = XTianqiWeakAffix.skill_view(XDB.rec("Skills", 2415), a)
	for wt in [11, 9, 4]:
		_arm(lg, a, wt)
		_clean(lg)
		var picked: Dictionary = XTianqiWeakB5A.view(lg, a, raw)  # 清醒时选好、出手前中招的
		_check("astray_w69_picked_%d" % wt, int(picked.scope) == 1 and picked.has(XTianqiWeakB5A.MARK))
		for st in [RAGE, CHARM]:
			a.add_state(st)
			_check("astray_w69_view_%d_%d" % [wt, st], int(XTianqiWeakB5A.view(lg, a, raw).scope) == int(raw.scope) and not XTianqiWeakB5A.view(lg, a, picked).has(XTianqiWeakB5A.MARK)
				and lg.battle_skills(a).filter(func(s): return int(s.id) == 2415).all(func(s): return int(s.scope) == int(raw.scope)))
			var fin := [[XDB.rec("Skills", 2420), 1.0, 1.0, {}, []]]  # 行动末状态可能到期，出手前量
			_check("astray_w69_follow_%d_%d" % [wt, st], XTianqiWeakB5A.follow(lg, a, raw, fin) == fin)
			a.tp = 100
			a.mp = a.mmp
			a.cooldowns.clear()
			var logs: Array = lg.act(a, picked, lg.enemies[1])
			var used: Array = logs.filter(func(l): return l is Dictionary and l.get("type") == "action" and int(l.skill.id) == 2415).map(func(l): return l.skill)
			_check("astray_w69_act_%d_%d" % [wt, st], used.size() == 1 and not used[0].has(XTianqiWeakB5A.MARK) and int(used[0].scope) == int(raw.scope), used.size())
			_check("astray_w69_crack_%d_%d" % [wt, st], (lg.enemies + lg.actors).all(func(x): return XTianqiWeakB5A.layer(x, XTianqiWeakB5A.CRACK) == 0) and not _texts(logs).contains("木兰兵法"), _texts(logs))
			a.remove_state(st)
			for x in lg.actors:
				x.hp = x.mhp
	lg.end_battle(0)

	lg = _logic([25, 1, 2])
	a = _ready_actor(lg, 25, [227, 228, 329, 5134, 5139], "w25")
	_tough(lg)
	a.forget_skill(545)
	for st in [RAGE, CHARM]:
		a.add_state(st)
		var c := [[XDB.rec("Skills", 5136), 0.1, 1.0, {}, []]]
		_check("astray_w25_follow_%d" % st, XTianqiWeakB5A.follow(lg, a, XDB.rec("Skills", 227), c) == c)
		a.remove_state(st)
		_st(lg, a, "w25").got = ["豹"]
		var logs := _act_with(lg, a, st, 227, lg.enemies[0])
		_check("astray_w25_got_%d" % st, _st(lg, a, "w25").got == ["豹"] and XTianqiWeakAffix.turn_count(lg, a, "w25") == 0 and not _texts(logs).contains("萨满图腾"), [_acts(logs), _st(lg, a, "w25")])
		_act_with(lg, a, st, 329, a)
		_check("astray_w25_wild_%d" % st, (_st(lg, a, "w25").get("now", {}) as Dictionary).is_empty(), _st(lg, a, "w25"))
		_next_turn(lg)
	lg.end_battle(0)

	lg = _logic([33, 1, 2])
	a = _ready_actor(lg, 33, [674, 675, 676, 679], "w33")
	_tough(lg)
	for st in [RAGE, CHARM]:
		for x in lg.enemies + lg.actors:
			for sid in [62] + range(10876, 10882):
				x.remove_state(sid)
		_act(lg, a, 675, lg.enemies[0])
		var logs := _act_with(lg, a, st, 676)
		_check("astray_w33_%d" % st, (lg.enemies + lg.actors).all(func(x): return range(10876, 10882).all(func(sid): return not x.state_ids.has(sid))) and not _texts(logs).contains("五芒星封印"), _texts(logs))
		_check("astray_w33_last_%d" % st, int(_st(lg, a, "w33").last) == 675, _st(lg, a, "w33"))
	lg.end_battle(0)

	lg = _logic([65, 1, 2, 3])
	a = _ready_actor(lg, 65, [2584], "w65")
	for st in [RAGE, CHARM]:
		_hp(lg, [0.4, 1.0, 0.9, 0.5])
		a.add_state(st)
		var logs := _cast65(lg, a)
		a.remove_state(st)
		_check("astray_w65_%d" % st, _near(float(a.hp) / a.mhp, 0.75) and lg.actors.all(func(x): return int(x.tp) == 10) and not _texts(logs).contains("制衡分气"), [float(a.hp) / a.mhp, lg.actors.map(func(x): return int(x.tp))])
	lg.end_battle(0)

	lg = _logic([5, 1, 2])
	a = _ready_actor(lg, 5, [169, 315, 2770], "w5")
	_tough(lg)
	for id in [315, 2770]:
		_clean(lg)
		_act_with(lg, a, RAGE, id, lg.enemies[0])
		_check("astray_w5_%d" % id, lg.enemies.all(func(x): return XTianqiWeakB5A.layer(x, XTianqiWeakB5A.FROST) == 0) and lg.enemies.any(func(x): return x.state_ids.has(23) or x.state_ids.has(26)), lg.enemies.map(func(x): return x.state_ids))
	lg.end_battle(0)

	lg = _logic([74, 1, 2])
	a = _ready_actor(lg, 74, [2609, 2611, 2612, 2613], "w74")
	_tough(lg)
	a.remove_state(266)
	_act_with(lg, a, RAGE, 2612, lg.enemies[0])
	_check("astray_w74_native", not a.state_ids.has(266), a.state_ids)  # 原招也不给凝神（T899）
	_act_with(lg, a, RAGE, 2611, lg.enemies[0])
	_act_with(lg, a, RAGE, 2609, lg.enemies[0])
	_check("astray_w74_no_second", XTianqiWeakB5A.calm(lg, a) == 1, XTianqiWeakB5A.calm(lg, a))
	_st(lg, a, "w74").extra = 1
	var dl := _act_with(lg, a, RAGE, 2613, lg.enemies[0])
	_check("astray_w74_dragon", not _texts(dl).contains("醉步") and _hits(dl, a) == 3, [_hits(dl, a), _texts(dl)])
	lg.end_battle(0)

	lg = _logic([105, 1, 2])
	a = _ready_actor(lg, 105, [7020, 7022, 7023], "w105")
	_tough(lg)
	_act(lg, a, 7020)
	_act(lg, a, 7022)
	for st in [RAGE, CHARM]:
		for id in [7020, 7023, 1]:
			_act_with(lg, a, st, id, lg.enemies[0])
			_check("astray_w105_%d_%d" % [st, id], int(_st(lg, a, "w105").get("step", 0)) == 2, _st(lg, a, "w105"))
	lg.end_battle(0)
	# 混乱认真执行那一刻：行动途中解掉，这一根后面仍按混乱算
	lg = _logic([33, 1, 2])
	a = _ready_actor(lg, 33, [674, 675], "w33")
	_tough(lg)
	a.add_state(RAGE)
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 674))
	XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", 674))
	a.remove_state(RAGE)
	_check("astray_mid_cured", XTianqiWeakB5A.astray(lg, a))
	XTianqiWeakAffix.root_end(lg)
	_check("astray_next_clear", not XTianqiWeakB5A.astray(lg, a) and not _st(lg, a, "w33").has("last"), _st(lg, a, "w33"))
	lg.end_battle(0)


## 没学心无旁羁：只按出招定兽魂，不报齐聚、不清图腾、不占次数
func _no_dragon() -> void:
	var lg := _logic([25, 1, 2])
	var a := _ready_actor(lg, 25, [227, 228, 5134], "w25")
	for id in [545, 5139]:
		a.forget_skill(id)
	_st(lg, a, "w25").got = ["龟"]
	var logs := _act(lg, a, 228, lg.enemies[0])
	_check("no5139_soul", _acts(logs) == [228, 5135], _acts(logs))
	_check("no5139_quiet", not _texts(logs).contains("齐聚"), _texts(logs))
	_check("no5139_keep", _st(lg, a, "w25").got == ["龟"] and XTianqiWeakAffix.turn_count(lg, a, "w25") == 0, _st(lg, a, "w25"))
	a.learn_skill(5139)
	_next_turn(lg)
	logs = _act(lg, a, 228, lg.enemies[0])
	_check("no5139_then_learn", _acts(logs) == [228, 5135, 5140] and _texts(logs).contains("齐聚"), _acts(logs))
	lg.end_battle(0)


## T900：智能选招手里两份凝神时先升龙霸，不拿醉拳把两份一起用掉；一份、升龙霸放不出、没戴、条目关着都不管
func _chen_ai() -> void:
	var lg := _logic([74, 1, 2])
	for i in range(1, lg.enemies.size()):  # T990 修正 2609 喷火多敌全体占比后，4 敌场 AOE 总伤高于单体升龙霸；此处留单敌测凝神防醉拳抢放
		lg.enemies[i].hp = 0.0
		lg.enemies[i].add_new_state(1)
	var a := _ready_actor(lg, 74, [2609, 2611, 2612, 2613, 2619], "w74")
	var e: XEnemy = lg.enemies[0]
	var ids := func() -> Array:
		a.mp = a.mmp
		a.tp = a.max_tp()
		a.cooldowns.clear()
		return XSmartAI.choose(lg, a, false, false).candidates.map(func(c): return int(c.id))
	var picked := func() -> int:
		ids.call()
		return int(XSmartAI.choose(lg, a, false, false).skill.id)
	_check("w74_ai_none", XTianqiWeakB5A.calm(lg, a) == 0 and XTianqiWeakB5A.ai_hold(lg, a) == 0)
	_foe_hit(lg, e, a)
	_check("w74_ai_one", XTianqiWeakB5A.ai_hold(lg, a) == 0)
	_next_turn(lg)
	_foe_hit(lg, e, a)
	var held: Array = ids.call()
	_check("w74_ai_two", XTianqiWeakB5A.calm(lg, a) == 2 and XTianqiWeakB5A.ai_hold(lg, a) == 2612 and held.has(2613) and not held.has(2612), held)
	_check("w74_ai_two_picks_dragon", picked.call() == 2613, picked.call())
	a.forget_skill(2613)
	var no_dragon: Array = ids.call()
	_check("w74_ai_no_dragon", no_dragon.has(2612), no_dragon)
	a.learn_skill(2613)
	_off("w74")
	_check("w74_ai_entry_off", XTianqiWeakB5A.ai_hold(lg, a) == 0)
	_on("w74")
	lg.end_battle(0)


## 制衡结束那一刻就记生命：之后行动末自己掉血，不算「被拉低」
func _settle65() -> void:
	var lg := _logic([65, 1, 2, 3])
	var a := _ready_actor(lg, 65, [2584], "w65")
	_hp(lg, [0.4, 0.9, 0.9, 0.9])
	var sk: Dictionary = XDB.rec("Skills", 2584)
	XTianqiWeakAffix.root_begin(lg, a, sk)
	XTianqiWeakAffix.root_skill(lg, sk)
	XTianqiSkills._hp_equalize(lg, a, sk)
	a.hp = floori(a.mhp * 0.2)
	XTianqiWeakAffix.root_end(lg)
	_check("w65_settle_at_once", lg.actors.map(func(x): return int(x.tp)) == [10, 30, 30, 30], lg.actors.map(func(x): return int(x.tp)))
	lg.end_battle(0)
