extends "res://tests/xiyou_tianqi_weak_b5a.gd"
## 天启篇弱者专属词条卡 3B（T911：9 罗琳、27 齐格鲁德、35 摇光、39 沙和尚、54 迪昂、89 虎姐）专项。
## 设计稿 v0.6 第四、五、八节；夹具用卡 1B、5A 专项的。敌人出手都走真的 act，敌方招式照普攻改一份带状态、改范围。

const ROWS3 := [[9, "w9", 3641], [27, "w27", 387], [35, "w35", 1060], [39, "w39", 1108], [54, "w54", 2067], [89, "w89", 5935]]
const NUMB := 100  # 麻痹：不能动，挨打不会醒（眩晕 10 挨打就解，醒了照样能还手）
const NAMES3 := {"w9": "无异凡人", "w27": "逆鳞", "w35": "神盾易主", "w39": "流沙河神", "w54": "免疫纯体", "w89": "返场"}


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_weak_b3b")
	XMessageBox.auto = true
	seed(20261224)
	_table7()
	_luolin()
	_luolin_crush()
	_sigurd()
	_sigurd_native()
	_yaoguang()
	_sha()
	_sha_late()
	_sha_fallen()
	_sha_turns()
	_dion()
	_tiger()
	for row in ROWS3:
		_common(row[0], row[1], row[2])
	XTianqiWeakAffix.test_entries.clear()
	_check("all_ran", results.size() > 265, results.size())  # 中途脚本报错会少跑一段，不能当全过
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", str(r.detail).left(400))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 夹具 ----

## 不过的当场打出来：后面脚本报错也看得到
func _check(name: String, ok: bool, detail = null) -> void:
	super(name, ok, detail)
	if not ok:
		print("NOW_FAIL ", name, " ", str(detail).left(300))


func _setup(id: int, skills: Array, key: String) -> Array:
	var lg := _logic([id, 1, 2])
	var a := _ready_actor(lg, id, skills, key)
	_tough(lg)
	for m in lg.actors:
		m.tp = 0
	for e in lg.enemies:  # 打不死
		e.add_param(0, 1e12)
		e.param_refresh()
		e.hp = e.mhp
	return [lg, a, lg.actors.filter(func(x): return not is_same(x, a))]


## 敌人真打一招：states 命中就挂；all 打全体
func _foe_act(lg, e, t, states := [], all := false) -> Array:
	var sk: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	sk.scope = 2 if all else 1
	sk.hitType = 1  # 1 号普攻在表里是必中：躲不开、不吃原生反击
	if not states.is_empty():
		sk.hitType = 0  # 必中的招不吃幸运差：本专项里我方幸运远高于敌人，照普攻算挂不上
	for id in states:
		sk.effects.append({"code": 21, "dataId": id, "value1": 1000.0, "value2": 0})
	return lg.act(e, sk, t)


func _user_acts(logs: Array, a, id: int) -> int:
	return logs.filter(func(l): return l is Dictionary and l.get("type") == "action" and is_same(l.get("user"), a) and int(l.skill.id) == id).size()


## 虎姐的招带公共事件 1619（说唱从那里强制放出来），行动后要跑一次事件
func _sing_act(lg, a, state := 0) -> Array:
	var logs := _act(lg, a, 5935) if state == 0 else _act_with(lg, a, state, 5935, lg.enemies[0])
	return logs + lg.run_events(a)


func _fell(lg, b) -> void:
	b.hp = 0.0
	lg._die(b)


func _table7() -> void:
	for k in NAMES3:
		var e: Dictionary = XTianqiWeakAffix.data().entries[k]
		_check(k + "_row", e.name == NAMES3[k] and bool(e.enabled) == (k != "w48") and str(e.card) != "" and XTianqiSkills.is_weak(int(e.actor), true), e.name)
		_on(k)
	for r in ROWS3:
		var lg := _logic([r[0], 1, 2])
		var a := _ready_actor(lg, r[0], [], r[1])
		_check(r[1] + "_card", str(XTianqiWeakCard.card_rows(a.equips[0])).contains(NAMES3[r[1]]) and not XTianqiWeakCard.book_lines(r[0]).is_empty())
		for id in XTianqiWeakAffix.entry(r[1]).proj:
			var raw: Dictionary = XDB.rec("Skills", int(id))
			var v := XTianqiWeakAffix.skill_view(raw, a)
			var p: Dictionary = XTianqiWeakAffix.entry(r[1]).proj[id]
			var ok := not p.has("line") or str(v.note).contains("专属·" + NAMES3[r[1]])
			var miss := []
			for w in p.get("sub", {}):
				if not str(raw.note).contains(w) or str(v.note).contains(w):
					miss.append(w)
			_check("%s_note_%s" % [r[1], id], ok and miss.is_empty(), miss)
		lg.end_battle(0)
	for id in XTianqiWeakAffix.entry("w54").b3b.states:
		_check("w54_plain_%d" % id, not XEnemy.boss_control_state(int(id)) and not XTianqiWeakAffix.state_banned(int(id)) and not str(XDB.rec("States", int(id)).get("note", "")).contains("Regenerate") and (XDB.rec("States", int(id)).get("effects", []) as Array).is_empty(), XDB.rec("States", int(id)).get("name"))


# ---- 9 ----

func _luolin() -> void:
	var r := _setup(9, [31, 38, 3641], "")
	var lg = r[0]
	var a: XActor = r[1]
	var mates: Array = r[2]
	var e: XEnemy = lg.enemies[0]
	a.refresh_passive()
	var bare := [a.sparam(6), a.sparam(7)]
	_foe_act(lg, e, mates[0], [9])
	_check("w9_bare_hit", mates[0].state_ids.has(9), mates[0].state_ids)
	mates[0].remove_state(9)
	_exclusive(a, "w9")
	a.refresh_passive()
	_check("w9_half_guard", _near((a.sparam(6) - bare[0]) * 100.0, 5.0) and _near((a.sparam(7) - bare[1]) * 100.0, 5.0), [bare, a.sparam(6), a.sparam(7)])
	for id in [7, 8, 9]:
		_next_turn(lg)
		_st(lg, a, "w9").crush = 0
		var logs := _foe_act(lg, e, mates[0], [id])
		_check("w9_bear_%d" % id, not mates[0].state_ids.has(id) and not a.state_ids.has(id) and int(_st(lg, a, "w9").crush) == 1 and _texts(logs).contains("无异凡人") and XTianqiWeakAffix.badges(lg, a) == ["碎甲待发"], [mates[0].state_ids, _texts(logs)])
	var l2 := _foe_act(lg, e, mates[0], [9])
	_check("w9_once_turn", mates[0].state_ids.has(9) and not _texts(l2).contains("无异凡人"))
	mates[0].remove_state(9)
	_next_turn(lg)
	_foe_act(lg, e, null, [9], true)
	_check("w9_aoe_one", mates.filter(func(m): return m.state_ids.has(9)).size() == 1 and not mates[0].state_ids.has(9) and int(_st(lg, a, "w9").crush) == 1, mates.map(func(m): return m.state_ids))
	for m in mates:
		m.remove_state(9)
	# 别的异常不接
	_next_turn(lg)
	_foe_act(lg, e, mates[0], [5])
	_check("w9_other_state", mates[0].state_ids.has(5) and XTianqiWeakAffix.turn_count(lg, a, "w9") == 0)
	mates[0].remove_state(5)
	# 被控不接、不占次数
	a.add_state(STUN)
	_foe_act(lg, e, mates[0], [9])
	_check("w9_stunned", mates[0].state_ids.has(9) and XTianqiWeakAffix.turn_count(lg, a, "w9") == 0)
	a.remove_state(STUN)
	mates[0].remove_state(9)
	# 免疫丢了不接
	a.forget_skill(38)
	a.param_mark_dirty()
	a.refresh_passive()
	_foe_act(lg, e, mates[0], [9])
	_check("w9_not_immune", not a.traits_set(XBattler.TRAIT_STATE_RESIST).has(9) and mates[0].state_ids.has(9) and not a.state_ids.has(9), a.traits_set(XBattler.TRAIT_STATE_RESIST))
	a.learn_skill(38)
	a.refresh_passive()
	mates[0].remove_state(9)
	# 骑士的技能、不是敌人挂的：不接
	XTianqiWeakAffix.root_begin(lg, e, {"id": 1})
	XTianqiWeakAffix._frame(lg).skill = "h:bash:1"
	XImportedBalance.set_acting(e)
	_check("w9_horsemen", not XTianqiWeakB3B.bears(mates[0], 9))
	XTianqiWeakAffix._frame(lg).skill = "1"
	XImportedBalance.set_acting(mates[1])
	_check("w9_ally_source", not XTianqiWeakB3B.bears(mates[0], 9))
	XImportedBalance.set_acting(e)
	_check("w9_control_case", XTianqiWeakB3B.bears(mates[0], 9))
	XImportedBalance.set_acting(null)
	# 免疫还在、但被强制失效：终焉疫源、囚厄（特性没删，异常照样上得去）
	XTianqiWeakAffix.root_end(lg)
	_next_turn(lg)
	XTianqiWeakAffix.root_begin(lg, e, {"id": 1})
	XAlienBattle._store(lg).status = true
	var keep_alien = XAlienBattle._logic_ref
	XAlienBattle._logic_ref = weakref(lg)
	a.set_meta("xalien_jail", {9: true})
	XImportedBalance.set_acting(e)
	_check("w9_forced_jail", XAlienBattle.forced_state(a, 9) and a.traits_set(XBattler.TRAIT_STATE_RESIST).has(9) and not XTianqiWeakB3B.bears(mates[0], 9) and XTianqiWeakAffix.turn_count(lg, a, "w9") == 0)
	a.remove_meta("xalien_jail")
	XAlienBattle._logic_ref = keep_alien
	lg.remove_meta("xalien")
	lg.set_meta(XTianqiPlagueAlien.META, {"units": {e: {"tier": "zhongyan", "kind": "source", "idx": 3}}, "queue": [], "marks": {}, "debuffs": {}, "layers": 0, "burst": false})
	XTianqiPlagueAlien._logic_ref = weakref(lg)
	_check("w9_forced_source", XTianqiPlagueAlien.forced_state(a, 9) and not XTianqiWeakB3B.bears(mates[0], 9) and XTianqiWeakAffix.turn_count(lg, a, "w9") == 0)
	lg.remove_meta(XTianqiPlagueAlien.META)
	XTianqiPlagueAlien._logic_ref = null
	_check("w9_forced_gone", XTianqiWeakB3B.bears(mates[0], 9))
	XImportedBalance.set_acting(null)
	XTianqiWeakAffix.root_end(lg)
	# 她倒下
	_next_turn(lg)
	_fell(lg, a)
	_foe_act(lg, e, mates[0], [9])
	_check("w9_dead", mates[0].state_ids.has(9))
	lg.end_battle(0)


func _luolin_crush() -> void:
	for pair in [[3641, 3643], [4808, 4810]]:
		var r := _setup(9, [31, 38, pair[0]], "w9")
		var lg = r[0]
		var a: XActor = r[1]
		var e: XEnemy = lg.enemies[0]
		a.equips[0].wtypeId = 3
		var s := _st(lg, a, "w9")
		s.crush = 1
		_act_with(lg, a, STUN, pair[0], e)
		_check("skip_w9_%d" % pair[0], int(s.crush) == 1)
		for st in [RAGE, CHARM]:
			var l0 := _act_with(lg, a, st, pair[0], e)
			_check("astray_w9_%d_%d" % [pair[0], st], int(s.crush) == 1 and not _texts(l0).contains("必定碎甲"), _texts(l0))
		_clean(lg)
		var logs := _act(lg, a, pair[0], e)
		_check("w9_crush_%d" % pair[0], _user_acts(logs, a, pair[1]) >= 1 and e.state_ids.has(521) and int(s.crush) == 0 and _texts(logs).contains("必定碎甲"), [_acts(logs), e.state_ids])
		_clean(lg)
		logs = _act(lg, a, pair[0], e)
		_check("w9_crush_once_%d" % pair[0], not _texts(logs).contains("必定碎甲"))
		_clean(lg)
		s.crush = 1
		lg.resist = 521
		_act(lg, a, pair[0], e)
		_check("w9_crush_immune_%d" % pair[0], not e.state_ids.has(521) and int(s.crush) == 0)
		lg.resist = 0
		s.crush = 1
		_act(lg, a, 1, e)
		_check("w9_crush_kept_attack_%d" % pair[0], int(s.crush) == 1)
		lg.end_battle(0)


# ---- 27 ----

func _sigurd() -> void:
	var r := _setup(27, [386, 387], "w27")
	var lg = r[0]
	var a: XActor = r[1]
	var mates: Array = r[2]
	var e: XEnemy = lg.enemies[1]
	var rage := XDB.rec("Skills", 386)
	a.tp = 60
	var logs := _foe_act(lg, e, a)
	_check("w27_back", _user_acts(logs, a, 386) == 1 and _hits(logs, a, e) == 2 and _hits(logs, a) == 2 and _texts(logs).contains("逆鳞"), [_acts(logs), _hits(logs, a, e), _hits(logs, a)])
	_check("w27_pay", a.tp >= 10.0 and a.tp < 13.0, a.tp)
	var cast = logs.filter(func(l): return l is Dictionary and l.get("type") == "action" and is_same(l.get("user"), a))[0].skill
	_check("w27_pct", _near(_f(a, e, cast), _f(a, e, rage) * 0.6), _f(a, e, cast) / _f(a, e, rage))
	a.tp = 100
	logs = _foe_act(lg, e, a)
	_check("w27_once", _user_acts(logs, a, 386) == 0)
	_check("w27_same_turn_free", lg.can_use(a, rage))
	_next_turn(lg)
	a.tp = 100
	_check("w27_blocked", not lg.can_use(a, rage))
	_exclusive(a, "")
	_check("w27_bare_ok", lg.can_use(a, rage))
	_exclusive(a, "w27")
	_next_turn(lg)
	_check("w27_free_again", lg.can_use(a, rage))
	# 全体也算；队友挨打不算
	logs = _foe_act(lg, e, null, [], true)
	_check("w27_aoe", _user_acts(logs, a, 386) == 1 and _hits(logs, a, e) == 2)
	_next_turn(lg)
	a.tp = 100
	logs = _foe_act(lg, e, mates[0])
	_check("w27_mate_hit", _user_acts(logs, a, 386) == 0 and XTianqiWeakAffix.turn_count(lg, a, "w27") == 0)
	# TP 不够、躲开、被控、混乱、没学：都不还，也不占次数
	a.tp = 40
	logs = _foe_act(lg, e, a)
	_check("w27_low_tp", _user_acts(logs, a, 386) == 0 and XTianqiWeakAffix.turn_count(lg, a, "w27") == 0, a.tp)
	a.tp = 100
	lg.dodger = a
	logs = _foe_act(lg, e, a)
	_check("w27_dodged", _user_acts(logs, a, 386) == 0)
	lg.dodger = null
	for st in [NUMB, CHARM]:  # 愤怒挨打有一半几率自己解掉，不拿来判
		a.add_state(st)
		logs = _foe_act(lg, e, a)
		_check("w27_state_%d" % st, _user_acts(logs, a, 386) == 0 and XTianqiWeakAffix.turn_count(lg, a, "w27") == 0 and a.tp >= 99.0, a.state_ids)
		a.remove_state(st)
	a.forget_skill(386)
	logs = _foe_act(lg, e, a)
	_check("w27_need_386", _user_acts(logs, a, 386) == 0 and not _texts(logs).contains("逆鳞"))
	a.learn_skill(386)
	# 直接扣血不算受击
	XTianqiWeakAffix.root_begin(lg, e, {"id": 1})
	lg.gain_hp(a, -10.0)
	XTianqiWeakAffix.root_end(lg)
	_check("w27_hp_loss", XTianqiWeakAffix.turn_count(lg, a, "w27") == 0)
	# 对方已倒
	XTianqiWeakAffix.root_begin(lg, e, {"id": 1})
	XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", 1))
	XTianqiWeakAffix.note_hit(lg, e, {"id": 1}, a, {"type": "hit", "hp": 1.0})
	_fell(lg, e)
	XTianqiWeakAffix.root_end(lg)
	_check("w27_foe_dead", XTianqiWeakAffix.turn_count(lg, a, "w27") == 0 and a.tp >= 99.0)
	# 还手里不再触发再次释放
	_recast_gear(a)
	_tough(lg)
	_next_turn(lg)
	a.tp = 100
	lg.recast = true
	logs = _foe_act(lg, lg.enemies[0], a)
	_check("w27_no_recast", _user_acts(logs, a, 386) == 1 and _hits(logs, a) == 2, _acts(logs))
	lg.recast = false
	lg.end_battle(0)


## 原生反击和逆鳞一根只出一个；敌人不能反击还手
func _sigurd_native() -> void:
	var r := _setup(27, [386], "w27")
	var lg = r[0]
	var a: XActor = r[1]
	var e: XEnemy = lg.enemies[0]
	a.equips[1] = {"kind": "armor", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [{"code": 22, "dataId": 6, "value": 1.5}], "etypeId": 3}
	a.param_mark_dirty()
	a.param_refresh()
	_tough(lg)
	a.tp = 100
	_check("w27_cnt_on", a.cnt >= 1.0, a.cnt)
	var logs := _foe_act(lg, e, a)
	_check("w27_over_native", _user_acts(logs, a, 386) == 1 and _hits(logs, a) == 2, [_acts(logs), _hits(logs, a)])
	logs = _foe_act(lg, e, a)
	_check("w27_native_after", _user_acts(logs, a, 386) == 0 and _hits(logs, a, e) == 1, [_acts(logs), _hits(logs, a)])
	_next_turn(lg)
	a.tp = 10
	logs = _foe_act(lg, e, a)
	_check("w27_native_low_tp", _hits(logs, a, e) == 1 and not _texts(logs).contains("逆鳞"))
	_check("w27_strike_uncounterable", XTianqiWeakB3B.stops_counter(lg, a, {"id": 386, XTianqiWeakAffix.SHAPE: {"no_counter": true}}, e) and not XTianqiWeakB3B.stops_counter(lg, a, XDB.rec("Skills", 386), e))
	lg.end_battle(0)


# ---- 35 ----

func _cast35(lg, a) -> Array:
	a.cooldowns.clear()
	a.mp = a.mmp
	a.tp = 0
	return lg.act(a, XDB.rec("Skills", 1060), lg.enemies[0])


func _yaoguang() -> void:
	var r := _setup(35, [1060], "")
	var lg = r[0]
	var a: XActor = r[1]
	var m: Array = r[2]
	var e: XEnemy = lg.enemies[0]
	_cast35(lg, a)
	print("MEASURE 1060 不戴：TP ", a.tp, "（tcr ", a.tcr, "）")
	_check("w35_bare", a.state_ids.has(105) and _near(a.tp, 30.0 * a.tcr), a.tp)
	a.remove_state(105)
	_exclusive(a, "w35")
	m[1].hp = m[1].mhp * 0.5
	_next_turn(lg)
	var logs := _cast35(lg, a)
	_check("w35_give", m[1].state_ids.has(105) and not a.state_ids.has(105) and not m[0].state_ids.has(105) and a.tp == 0.0 and _texts(logs).contains("神盾易主") and XTianqiWeakAffix.badges(lg, m[1]) == ["神盾"], [m[1].state_ids, a.tp])
	_check("w35_turns", int(m[1].state_turns[105]) == 3, m[1].state_turns)
	var hp: float = m[1].hp
	logs = _foe_act(lg, e, m[1])
	_check("w35_break", not m[1].state_ids.has(105) and _near(m[1].hp, hp) and _near(a.tp, 20.0) and _texts(logs).contains("护盾击破"), [a.tp, _texts(logs)])
	_foe_act(lg, e, m[1])
	_check("w35_break_once", _near(a.tp, 20.0), a.tp)
	# 已有同名盾的让给下一个人；场上只留她的 1 面
	_next_turn(lg)
	m[1].hp = m[1].mhp * 0.5
	XImportedBalance.set_acting(m[0])
	m[1].add_state(105)
	XImportedBalance.set_acting(null)
	_cast35(lg, a)
	_check("w35_next_mate", m[0].state_ids.has(105) and m[1].state_ids.has(105))
	_foe_act(lg, e, m[1])
	_check("w35_foreign_shield", a.tp == 0.0, a.tp)
	_next_turn(lg)
	_cast35(lg, a)
	_check("w35_only_one", m[1].state_ids.has(105) and not m[0].state_ids.has(105) and a.tp == 0.0, [m[0].state_ids, m[1].state_ids])
	# 换人给盾：旧的那面当场失效，不能再白挡一次（先让旧持盾者的受击效果表热着）
	for x in m:
		x.remove_state(105)
		x.runtime_result = XResourceContext.empty_result()  # 刚解除的到回合末才能再挂
		x.param_refresh()
		x.hp = x.mhp
	m[1].hp = m[1].mhp * 0.5
	_next_turn(lg)
	_cast35(lg, a)
	_check("w35_hot", m[1].effect_states("react").any(func(x): return int(x.id) == 105), m[1].state_ids)
	m[0].hp = m[0].mhp * 0.2
	_next_turn(lg)
	_cast35(lg, a)
	# 补的那次刷新只重算受击效果表，不提前清「还没进特性缓存」的状态（真放招时序列加状态自己会清，所以单独跑收尾这一步）
	m[0].stale_state_ids.append(2018)
	XTianqiWeakAffix._handlers.w35.root_end(lg, {"user": a, "w35": m[0]})
	_check("w35_stale_kept", m[0].stale_state_ids.has(2018), m[0].stale_state_ids)
	m[0].stale_state_ids.clear()
	hp = m[1].hp
	_foe_act(lg, e, m[1])
	_check("w35_old_no_phantom", m[1].hp < hp and a.tp == 0.0 and m[0].state_ids.has(105), [hp, m[1].hp, a.tp])
	hp = m[0].hp
	_foe_act(lg, e, m[0])
	_check("w35_new_blocks", _near(m[0].hp, hp) and not m[0].state_ids.has(105) and _near(a.tp, 20.0), [hp, m[0].hp, a.tp])
	for x in m:
		x.runtime_result = XResourceContext.empty_result()
		x.hp = x.mhp
	m[1].hp = m[1].mhp * 0.5
	_next_turn(lg)
	_cast35(lg, a)
	_check("w35_again", m[1].state_ids.has(105) and not m[0].state_ids.has(105))
	# 到时间消失：不回
	for i in 4:
		_tick(lg)
	_check("w35_expire", not m[1].state_ids.has(105) and a.tp == 0.0 and XTianqiWeakB3B.take_logs(lg).is_empty(), a.tp)
	# 混乱照原招；被控不放
	a.tp = 0
	for st in [STUN, RAGE, CHARM]:
		_next_turn(lg)
		logs = _act_with(lg, a, st, 1060, e)
		_check("astray_w35_%d" % st, not _texts(logs).contains("神盾易主") and not m.any(func(x): return x.state_ids.has(105)), _texts(logs))
		a.remove_state(105)
	# 再次释放只多套一次，不多回 TP
	_recast_gear(a)
	_tough(lg)
	_next_turn(lg)
	lg.recast = true
	logs = _cast35(lg, a)
	_check("w35_recast", _recast_hits(logs, a) > 0 and m.filter(func(x): return x.state_ids.has(105)).size() == 1 and a.tp == 0.0, [a.tp, _recast_hits(logs, a)])
	lg.recast = false
	# 只剩她自己：照原样
	for x in m:
		x.remove_state(105)
		_fell(lg, x)
	_exclusive(a, "w35")
	_next_turn(lg)
	_cast35(lg, a)
	_check("w35_alone", a.state_ids.has(105) and _near(a.tp, 30.0 * a.tcr), a.tp)
	lg.end_battle(0)


# ---- 39 ----

func _shields(lg) -> int:
	return lg.actors.filter(func(x): return x.state_ids.has(112)).size()


func _sha() -> void:
	var r := _setup(39, [1108, 1112, 1113], "")
	var lg = r[0]
	var a: XActor = r[1]
	var m: Array = r[2]
	var e: XEnemy = lg.enemies[1]
	var logs := _act(lg, a, 1112)
	_check("w39_bare", _user_acts(logs, a, 1114) == 1 and _shields(lg) == 3, _acts(logs))
	for x in lg.actors:
		x.remove_state(112)
	_exclusive(a, "w39")
	_next_turn(lg)
	logs = _act(lg, a, 1112)
	_check("w39_no_dance", _user_acts(logs, a, 1114) == 0 and _shields(lg) == 3 and XTianqiWeakAffix.badges(lg, a) == ["反扑 3"], [_acts(logs), XTianqiWeakAffix.badges(lg, a)])
	a.tp = 0
	logs = _foe_act(lg, e, m[0])
	_check("w39_one", _user_acts(logs, a, 1108) == 1 and _hits(logs, a) == _hits(logs, a, e) and _hits(logs, a) >= 1 and _shields(lg) == 2 and a.tp == 0.0, [_acts(logs), a.tp])
	var cast = logs.filter(func(l): return l is Dictionary and l.get("type") == "action" and is_same(l.get("user"), a))[0].skill
	_check("w39_pct", _near(_f(a, e, cast), _f(a, e, XDB.rec("Skills", 1108)) * 0.6), _f(a, e, cast) / _f(a, e, XDB.rec("Skills", 1108)))
	logs = _foe_act(lg, e, null, [], true)
	_check("w39_rest", _user_acts(logs, a, 1108) == 2 and _shields(lg) == 0, _acts(logs))
	_tick(lg)
	_check("w39_broken_no_dance", XTianqiWeakB3B.take_logs(lg).is_empty() and XTianqiWeakAffix.badges(lg, a).is_empty())
	# 一招破三面
	_act(lg, a, 1112)
	logs = _foe_act(lg, e, null, [], true)
	_check("w39_three", _user_acts(logs, a, 1108) == 3, _acts(logs))
	# 我方自己那一根里，敌人反击打破的：盾算破了，但不反扑
	_next_turn(lg)
	_act(lg, a, 1112)
	XTianqiWeakAffix.root_begin(lg, m[0], {"id": 1})
	XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", 1))
	logs = lg._counter_attack(m[0], e)
	logs = logs + XTianqiWeakAffix.root_end(lg)
	_check("w39_counter_break", _shields(lg) == 2 and _user_acts(logs, a, 1108) == 0 and int(_st(lg, a, "w39").left) == 3 and int(_st(lg, a, "w39").broken) == 1, [_shields(lg), _acts(logs)])
	# 被控：不还、不占次数
	_next_turn(lg)
	_act(lg, a, 1112)
	a.add_state(STUN)
	logs = _foe_act(lg, e, m[0])
	_check("w39_stunned", _user_acts(logs, a, 1108) == 0 and int(_st(lg, a, "w39").left) == 3)
	a.remove_state(STUN)
	# 他倒下
	_fell(lg, a)
	logs = _foe_act(lg, e, m[1])
	_check("w39_dead", _user_acts(logs, a, 1108) == 0)
	lg.end_battle(0)


func _sha_late() -> void:
	for learned in [true, false]:
		var r := _setup(39, [1112, 1113], "w39")
		var lg = r[0]
		var a: XActor = r[1]
		if not learned:
			a.forget_skill(1113)
		_act(lg, a, 1112)
		a.tp = 0
		var late := []
		for i in 3:
			_tick(lg)
			late.append_array(XTianqiWeakB3B.take_logs(lg))
		_check("w39_late_%s" % learned, _user_acts(late, a, 1114) == (1 if learned else 0) and _shields(lg) == 0 and (_hits(late, a) >= 4) == learned and _texts(late).contains("补放「流沙乱舞」") == learned, [_acts(late), _hits(late, a)])
		_check("w39_late_clean_%s" % learned, XTianqiWeakAffix._frame(lg).is_empty() and a.tp == 0.0, a.tp)
		_tick(lg)
		_check("w39_late_once_%s" % learned, XTianqiWeakB3B.take_logs(lg).is_empty())
		# 被控跳过：不记
		_act_with(lg, a, STUN, 1112)
		_check("skip_w39_%s" % learned, (_st(lg, a, "w39").get("who", []) as Array).is_empty())
		# 混乱时照原招：接乱舞、不记反扑
		_act_with(lg, a, RAGE, 1112)
		_check("astray_w39_%s" % learned, (_st(lg, a, "w39").get("who", []) as Array).is_empty())
		lg.end_battle(0)


## 补放乱舞打倒的人，倒下时的结算（带印记、骨毒的那些）战报不能丢
class FallSha extends XTianqiWeakB3B.Sha:
	func on_fallen(_logic, _b, _snap: Array) -> Array:
		return [XTianqiWeakB3B._say("倒下结算")]


func _sha_fallen() -> void:
	var r := _setup(39, [1112, 1113], "w39")
	var lg = r[0]
	var a: XActor = r[1]
	var keep = XTianqiWeakAffix._handlers.w39
	XTianqiWeakAffix.register("w39", FallSha.new())
	_act(lg, a, 1112)
	for e in lg.enemies:
		e.hp = 1.0
	var late := []
	for i in 3:
		_tick(lg)
		late.append_array(XTianqiWeakB3B.take_logs(lg))
	_check("w39_late_fallen", lg.enemies.any(func(x): return x.is_dead()) and _texts(late).contains("倒下结算"), _texts(late))
	XTianqiWeakAffix.register("w39", keep)
	lg.end_battle(0)


## 走完整的回合末：盾两回合后散，乱舞就在散掉的那个回合末放，记录进回合末日志
func _sha_turns() -> void:
	var r := _setup(39, [1112, 1113], "w39")
	var lg = r[0]
	var a: XActor = r[1]
	lg.start_turn()
	_act(lg, a, 1112)
	var seen := []
	for i in 3:
		var logs: Array = lg.end_turn()
		seen.append([_shields(lg), _user_acts(logs, a, 1114)])
		lg.start_turn()
	_check("w39_real_turn_end", seen == [[3, 0], [0, 1], [0, 0]], seen)
	lg.end_battle(0)


# ---- 54 ----

func _dion() -> void:
	var r := _setup(54, [2067, 5457], "w54")
	var lg = r[0]
	var a: XActor = r[1]
	var m: Array = r[2]
	var e: XEnemy = lg.enemies[0]
	var tags := func() -> Array: return a.battle_start_state_tags().filter(func(t): return int(t[1]) in [10803, 10804, 10805]).map(func(t): return int(t[1]))
	_check("w54_start_worn", tags.call() == [10803], tags.call())
	_exclusive(a, "")
	_check("w54_start_bare", tags.call() == [10803, 10804, 10805], tags.call())
	_exclusive(a, "w54")
	for id in a.state_ids.duplicate():
		a.remove_state(id)
	var logs := _foe_act(lg, e, m[0], [12])
	_check("w54_take", a.state_ids.has(12) and not m[0].state_ids.has(12) and is_same(a.state_origins[12].get_ref(), e) and _texts(logs).contains("接过") and XTianqiWeakAffix.badges(lg, a) == ["代受 1/3"], [a.state_ids, m[0].state_ids, _texts(logs)])
	_foe_act(lg, e, m[0], [5])
	_check("w54_once_turn", m[0].state_ids.has(5) and not a.state_ids.has(5))
	m[0].remove_state(5)
	# 被控、混乱：不接、不占次数
	for st in [NUMB, CHARM]:
		_next_turn(lg)
		a.add_state(st)
		_foe_act(lg, e, m[0], [5])
		_check("w54_state_%d" % st, a.state_ids.has(st) and m[0].state_ids.has(5) and not a.state_ids.has(5) and XTianqiWeakAffix.turn_count(lg, a, "w54") == 0, a.state_ids)
		a.remove_state(st)
		m[0].remove_state(5)
		m[0].runtime_result = XResourceContext.empty_result()
	_next_turn(lg)
	XImportedBalance.set_acting(e)
	m[0].add_state(5)
	XImportedBalance.set_acting(null)
	# 早就挂着的不搬；控制不搬
	_next_turn(lg)
	_foe_act(lg, e, m[0], [10])
	_check("w54_old_and_control", m[0].state_ids.has(5) and m[0].state_ids.has(10) and not a.state_ids.has(10) and XTianqiWeakAffix.turn_count(lg, a, "w54") == 0, a.state_ids)
	m[0].remove_state(10)
	m[0].remove_state(5)
	_foe_act(lg, e, null, [5], true)
	_check("w54_aoe", a.state_ids.has(5) and m.filter(func(x): return x.state_ids.has(5)).size() == 1, [a.state_ids, m[0].state_ids])  # 他自己也中了同名：并成一个，只解一名队友
	for x in m:
		x.remove_state(5)
	_next_turn(lg)
	_foe_act(lg, e, m[1], [53])
	_next_turn(lg)
	_foe_act(lg, e, m[1], [32])
	_next_turn(lg)
	print("MEASURE w54 ", _st(lg, a, "w54").get("got"), a.state_ids)
	_foe_act(lg, e, m[1], [262])
	var got: Array = _st(lg, a, "w54").got
	_check("w54_cap", got.size() == 3 and (m[1].state_ids.has(262) or m[1].state_ids.has(32)), [got, m[1].state_ids])
	# 被控、混乱不震碎
	for st in [STUN, RAGE, CHARM]:
		_act_with(lg, a, st, 2067, e)
		_check("astray_w54_%d" % st, (_st(lg, a, "w54").got as Array).size() == 3, _st(lg, a, "w54").got)
	if got.is_empty():
		return
	var first := int(got[0])
	var f0 := _f(a, e, XDB.rec("Skills", 2067))
	logs = _act(lg, a, 2067, e)
	_check("w54_shatter", not a.state_ids.has(first) and (_st(lg, a, "w54").got as Array).size() == 2 and _texts(logs).contains("震碎") and _f(a, e, XDB.rec("Skills", 2067)) < f0, [first, a.state_ids])
	_recast_gear(a)
	_tough(lg)
	XTianqiWeakAffix.root_begin(lg, m[0], {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	for id in a.state_ids.duplicate():
		a.remove_state(id)
	a.runtime_result = XResourceContext.empty_result()  # 刚震碎的，回合末清掉记录才能再挂（专项的 _next_turn 不走完整回合末）
	for id in [12, 5]:
		_next_turn(lg)
		_foe_act(lg, e, m[0], [id])
	_check("w54_two_again", (_st(lg, a, "w54").got as Array).size() == 2, [_st(lg, a, "w54").got, a.state_ids, m[0].state_ids])
	lg.recast = true
	_next_turn(lg)
	logs = _act(lg, a, 2067, e)
	_check("w54_recast_one", _recast_hits(logs, a) > 0 and (_st(lg, a, "w54").got as Array).size() == 1, _st(lg, a, "w54").got)
	lg.recast = false
	# 免疫、总开关、倒下
	_next_turn(lg)
	XTianqiWeakAffix.WEAK_STATE_MOVE = false
	_foe_act(lg, e, m[0], [53])
	_check("w54_move_off", m[0].state_ids.has(53) and XTianqiWeakAffix.turn_count(lg, a, "w54") == 0)
	XTianqiWeakAffix.WEAK_STATE_MOVE = true
	m[0].remove_state(53)
	_fell(lg, a)
	_foe_act(lg, e, m[0], [53])
	_check("w54_dead", m[0].state_ids.has(53))
	lg.end_battle(0)


# ---- 89 ----

func _tiger() -> void:
	var r := _setup(89, [5929, 5935], "")
	var lg = r[0]
	var a: XActor = r[1]
	var m: Array = r[2]
	var e: XEnemy = lg.enemies[0]
	var logs := _sing_act(lg, a)
	_check("w89_bare_song", _user_acts(logs, a, 5930) == 1, _acts(logs))
	logs = _foe_act(lg, e, a)
	_check("w89_bare_hit", _user_acts(logs, a, 5930) == 0)
	_exclusive(a, "w89")
	_tough(lg)
	_next_turn(lg)
	logs = _sing_act(lg, a)
	_check("w89_no_song", _user_acts(logs, a, 5930) == 0, _acts(logs))
	for guard in [false, true]:
		_next_turn(lg)
		a.guarding = guard
		for x in lg.actors:
			x.hp = x.mhp * 0.5
			x.remove_state(2018)
		logs = _foe_act(lg, e, a)
		var pct: float = (m[0].hp / m[0].mhp - 0.5) * 100.0
		_check("w89_song_%s" % guard, _user_acts(logs, a, 5930) == 1 and absf(pct - (5.0 if guard else 3.0)) < 0.2 and lg.actors.all(func(x): return x.state_ids.has(2018)) and _texts(logs).contains("返场"), [pct, _acts(logs)])
		logs = _foe_act(lg, e, a)
		_check("w89_once_%s" % guard, _user_acts(logs, a, 5930) == 0)
	a.guarding = false
	# 没被打中、被控、沉默、没学：不唱、不占次数
	_next_turn(lg)
	lg.dodger = a
	logs = _foe_act(lg, e, a)
	_check("w89_dodged", _user_acts(logs, a, 5930) == 0)
	lg.dodger = null
	for st in [NUMB, CHARM, 6]:
		a.add_state(st)
		logs = _foe_act(lg, e, a)
		_check("w89_state_%d" % st, a.state_ids.has(st) and _user_acts(logs, a, 5930) == 0 and XTianqiWeakAffix.turn_count(lg, a, "w89") == 0, [st, _acts(logs)])
		a.remove_state(st)
	# 混乱时照原招带出说唱，和返场共用一次
	logs = _sing_act(lg, a, RAGE)
	_check("astray_w89", XTianqiWeakAffix.turn_count(lg, a, "w89") == _user_acts(logs, a, 5930), _acts(logs))
	_next_turn(lg)
	_check("w89_badge", XTianqiWeakAffix.badges(lg, a) == ["待返场"], XTianqiWeakAffix.badges(lg, a))
	a.forget_skill(5929)
	_check("w89_badge_no_5929", XTianqiWeakAffix.badges(lg, a).is_empty(), XTianqiWeakAffix.badges(lg, a))
	logs = _foe_act(lg, e, a)
	_check("w89_need_5929", _user_acts(logs, a, 5930) == 0 and not _texts(logs).contains("返场"))
	lg.end_battle(0)
