extends "res://tests/xiyou_tianqi_weak_b1b.gd"
## 天启篇弱者专属词条卡 3A（T905：15 张飞、26 曼德斯、60 马宝国、64 杰诺、72 阿语、83 荒天弟）专项。
## 设计稿 v0.6 第四、五、八节；夹具（搭场、固定命中、再次释放、通用几条）用卡 1B 专项的。

const ROWS := [[15, "w15", 80], [26, "w26", 378], [60, "w60", 2224], [64, "w64", 2358], [72, "w72", 5513], [83, "w83", 5999]]
const NAMES := {"w15": "一夫当关", "w26": "匿影术", "w60": "接化发", "w64": "领袖精神", "w72": "替身仪式", "w83": "至尊骨"}
const STUN := 10
const RAGE := 7
const CHARM := 9
const HIT := 1  # 普攻：可引导的单体招
const B3A = preload("res://modes/xiyou/core/tianqi_weak_b3a.gd")


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_weak_b3a")
	XMessageBox.auto = true
	seed(20261224)
	_table3()
	_zhang()
	_mande()
	_ma()
	_jienuo()
	_ayu()
	_huang()
	_skips()
	_astray()
	_both()
	for row in ROWS:
		if row[0] != 72:  # 转化没有伤害，通用那套比伤害的不适用，单列在 _ayu
			_common(row[0], row[1], row[2])
	XTianqiWeakAffix.test_entries.clear()
	_check("all_ran", results.size() >= 230, results.size())
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", str(r.detail).left(400))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _st(lg, a, key: String) -> Dictionary:
	return XTianqiWeakAffix.stock(lg, a, key)


func _tick(lg) -> void:
	for b in lg.enemies + lg.actors:
		lg._tick_states(b, 2)
	_next_turn(lg)


func _tough(lg) -> void:
	for x in lg.actors:
		x.add_param(0, 1e12)
		x.param_refresh()
		x.hp = x.mhp


## 敌人主动出一招，返回 [被打的人…（按段）]
func _foe(lg, e, t, id := HIT) -> Array:
	e.cooldowns.clear()
	last = lg.act(e, XDB.rec("Skills", id), t)
	return last.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), e)).map(func(l): return l.target)

## 地基的搬状态：替身的转化搬不走
func _move(lg, from, to) -> Dictionary:
	return XTianqiWeakAffix.move_state(lg, from, to, 969, {"allow": [969]})

var last := []


func _hit_by(lg, e, t, id := HIT) -> int:
	var v := _foe(lg, e, t, id)
	return int(v[0].actor_id) if not v.is_empty() and v[0] is XActor else -1


func _act_with(lg, a, state: int, id: int, t = null) -> Array:
	a.add_state(state)
	_check("st_%d_%d_on" % [state, id], a.state_ids.has(state) and lg.can_move(a) == (state != STUN) and XConfusion.confused(a) == (state != STUN), a.state_ids)
	var logs := _act(lg, a, id, t)
	a.remove_state(state)
	return logs


func _crits(logs: Array, u) -> Array:
	return logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), u)).map(func(l): return bool(l.get("critical", l.get("crit", false))))


func _acts(logs: Array, u) -> Array:
	return logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), u)).map(func(l): return l.target)


func _table3() -> void:
	for k in NAMES:
		var e: Dictionary = XTianqiWeakAffix.data().entries[k]
		_check(k + "_row", e.name == NAMES[k] and bool(e.enabled) == (k != "w48") and str(e.card) != "" and XTianqiSkills.is_weak(int(e.actor), true), e.name)
		_on(k)
	for r in ROWS:
		var lg := _logic([r[0], 1, 2])
		var a := _ready_actor(lg, r[0], [], r[1])
		_check(r[1] + "_card", str(XTianqiWeakCard.card_rows(a.equips[0])).contains(NAMES[r[1]]) and not XTianqiWeakCard.book_lines(r[0]).is_empty())
		for id in XTianqiWeakAffix.entry(r[1]).proj:
			var raw: Dictionary = XDB.rec("Skills", int(id))
			var v := XTianqiWeakAffix.skill_view(raw, a)
			var p: Dictionary = XTianqiWeakAffix.entry(r[1]).proj[id]
			var ok := str(v.note).contains("专属·" + NAMES[r[1]])
			for w in p.get("sub", {}):
				ok = ok and str(raw.note).contains(w) and not str(v.note).contains(w)
			for w in p.get("text", {}):
				ok = ok and str(raw.note).contains(w) and str(v.note).contains(p.text[w]) and not str(v.note).contains(w)
			_check("%s_note_%s" % [r[1], id], ok, v.note)
		lg.end_battle(0)


# ---- 15 ----

func _zhang() -> void:
	var lg := _logic([1, 15, 2])
	var a := _ready_actor(lg, 15, [80], "")
	_tough(lg)
	var f: Array = lg.enemies
	var bare := _dmg(_act(lg, a, 80), a)
	_check("w15_bare", _hit_by(lg, f[0], lg.actors[0]) == 1)
	_exclusive(a, "w15")
	var logs := _act(lg, a, 80)
	_check("w15_pct", _near(_dmg(logs, a), bare * B3A._n("w15", "pct") / 100.0), [bare, _dmg(logs, a)])
	_check("w15_mark", f.all(func(e): return XTianqiWeakAffix.guiders_of(lg, e) == [a] and XTianqiWeakAffix.badges(lg, e).has("受慑")) and _texts(logs).contains("一夫当关"), _texts(logs))
	a.tp = 0
	for i in 5:
		_check("w15_drawn_%d" % i, _hit_by(lg, f[i % f.size()], lg.actors[0]) == 15)
	_check("w15_tp_cap", int(a.tp) == 30, a.tp)
	_check("w15_all_free", _foe(lg, f[0], lg.actors[0], 80).has(lg.actors[0]))  # 全体招照打全体
	_next_turn(lg)
	_check("w15_next_turn", _hit_by(lg, f[0], lg.actors[0]) == 1 and XTianqiWeakAffix.badges(lg, f[0]).is_empty())
	a.tp = 0
	_foe(lg, f[0], a)
	_check("w15_unmarked_no_tp", int(a.tp) == 0, a.tp)
	# 全体招打中他不算「单体招式」；上限边上不占次数
	_act(lg, a, 80)
	a.tp = 0
	_foe(lg, f[0], lg.actors[0], 80)
	_check("w15_aoe_no_tp", int(a.tp) == 0, a.tp)
	a.tp = a.max_tp()
	_foe(lg, f[0], lg.actors[0])
	_check("w15_full_tp_free", XTianqiWeakAffix.turn_count(lg, a, "w15") == 0)
	# 卸下、倒下
	_exclusive(a, "")
	_check("w15_unequip", _hit_by(lg, f[0], lg.actors[0]) == 1)
	_exclusive(a, "w15")
	_next_turn(lg)
	_act(lg, a, 80)
	a.hp = 0.0
	lg._die(a)
	_check("w15_down", _hit_by(lg, f[0], lg.actors[0]) == 1)
	a.remove_state(1)
	a.hp = a.mhp
	_next_turn(lg)
	# 再次释放：系数一样减、引导只记一次
	_recast_gear(a)
	lg.recast = true
	logs = _act(lg, a, 80)
	lg.recast = false
	_check("w15_recast", _hits(logs, a) >= 2 * f.size() and _texts(logs).count("一夫当关") == 1, [_hits(logs, a), _texts(logs)])
	lg.end_battle(0)


func _dmg(logs: Array, u) -> float:
	var n := 0.0
	for l in logs:
		if l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), u):
			n += float(l.get("hp", 0))
	return n


# ---- 26 ----

func _mande() -> void:
	var lg := _logic([1, 26, 2])
	var a := _ready_actor(lg, 26, [378], "")
	a.forget_skill(736)
	_tough(lg)
	var e: XEnemy = lg.enemies[0]
	var bare := _dmg(_act(lg, a, 378, e), a)
	_exclusive(a, "w26")
	var logs := _act(lg, a, 378, e)
	_check("w26_pct", _near(_dmg(logs, a), bare * B3A._n("w26", "pct") / 100.0), [bare, _dmg(logs, a)])
	_check("w26_hide", B3A.hidden(lg, a) and XTianqiWeakAffix.badges(lg, a) == ["匿影"])
	for i in 6:
		_check("w26_dodge_%d" % i, _hit_by(lg, e, a) in [1, 2])
	_check("w26_not_crit_yet", not _crits(logs, a).has(true), _crits(logs, a))
	logs = _act(lg, a, 378, e)
	_check("w26_crit", not _crits(logs, a).is_empty() and not _crits(logs, a).has(false), _crits(logs, a))
	_check("w26_hide_again", B3A.hidden(lg, a))
	logs = _act(lg, a, 1, e)
	_check("w26_any_attack", not _crits(logs, a).has(false) and not B3A.hidden(lg, a), _crits(logs, a))
	logs = _act(lg, a, 1, e)
	_check("w26_once", not _crits(logs, a).has(true), _crits(logs, a))
	# 露馅
	_act(lg, a, 378, e)
	_foe(lg, e, lg.actors[0], 80)
	_check("w26_exposed", not B3A.hidden(lg, a) and _texts(last).contains("现形"), _texts(last))
	_check("w26_exposed_no_crit", not _crits(_act(lg, a, 1, e), a).has(true))
	# 防御不用掉；到下回合末到期
	_act(lg, a, 378, e)
	_act(lg, a, 2, a)
	_check("w26_guard_keeps", B3A.hidden(lg, a))
	_next_turn(lg)
	_check("w26_turn1", B3A.hidden(lg, a))
	_next_turn(lg)
	_check("w26_turn2", not B3A.hidden(lg, a) and not _crits(_act(lg, a, 1, e), a).has(true))
	# 只剩他一个：不藏、不必暴
	_act(lg, a, 378, e)
	for x in [lg.actors[0], lg.actors[2]]:
		x.hp = 0.0
		lg._die(x)
	_check("w26_alone_hit", _hit_by(lg, e, a) == 26)
	_act(lg, a, 378, e)
	_check("w26_alone", not B3A.hidden(lg, a))
	for x in [lg.actors[0], lg.actors[2]]:
		x.remove_state(1)
		x.hp = x.mhp
	# 再次释放跟着必暴；反击不吃
	_recast_gear(a)
	_act(lg, a, 378, e)
	lg.recast = true
	logs = _act(lg, a, 378, e)
	lg.recast = false
	_check("w26_recast_crit", _crits(logs, a).size() >= 2 and not _crits(logs, a).has(false), _crits(logs, a))
	XTianqiWeakAffix.root_begin(lg, a, {"id": 1})
	XTianqiWeakAffix._frame(lg).w26 = true
	XTianqiWeakAffix.push_kind(lg, XTianqiWeakAffix.COUNTER)
	_check("w26_counter", B3A.crit_verdict(lg, a) == 0)
	XTianqiWeakAffix.pop_kind(lg)
	_check("w26_root", B3A.crit_verdict(lg, a) == 1)
	XTianqiWeakAffix.root_end(lg)
	# 变成信念一击也藏
	_exclusive(a, "w26")
	_st(lg, a, "w26").left = 0
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 378))
	XTianqiWeakAffix.root_skill(lg, XDB.rec("Skills", 5142))
	XTianqiWeakAffix.root_end(lg)
	_check("w26_variant", B3A.hidden(lg, a))
	_exclusive(a, "")
	_check("w26_unequip", not B3A.hidden(lg, a) and _hit_by(lg, e, a) == 26)
	lg.end_battle(0)


# ---- 60 ----

func _ma() -> void:
	var lg := _logic([1, 60, 2])
	var a := _ready_actor(lg, 60, [2224, 5114], "")
	for id in a.skill_ids.duplicate():
		if not id in [2224, 5114]:
			a.forget_skill(id)
	_tough(lg)
	var e: XEnemy = lg.enemies[0]
	var tgr: float = a.sparam(0)
	var other: float = lg.actors[0].sparam(0)
	_exclusive(a, "w60")
	_check("w60_aggro", _near(a.sparam(0) * 3.0, tgr) and is_equal_approx(lg.actors[0].sparam(0), other), [tgr, a.sparam(0)])
	var mine := _dmg(_act(lg, a, 2224, e), a)
	_check("w60_badge", XTianqiWeakAffix.badges(lg, a) == ["待接"])
	a.tp = 50
	var mp: float = a.mp
	_check("w60_take", _hit_by(lg, e, lg.actors[0]) == 60)
	# 本招物攻×3，还手按表里的百分比
	_check("w60_back", absf(_dmg(last, a) / mine - B3A._n("w60", "pct") / 300.0) < 0.005 and _acts(last, a) == [e], [mine, _dmg(last, a)])
	_check("w60_no_tp", int(a.tp) <= 50 and is_equal_approx(a.mp, mp), [a.tp, a.mp, mp])
	_check("w60_once", _hit_by(lg, e, lg.actors[0]) == 1 and _dmg(last, a) == 0.0 and XTianqiWeakAffix.badges(lg, a).is_empty())
	_next_turn(lg)
	_check("w60_self_free", _hit_by(lg, e, a) == 60 and _dmg(last, a) == 0.0 and XTianqiWeakAffix.turn_count(lg, a, "w60") == 0)
	_foe(lg, e, lg.actors[0], 80)
	_check("w60_aoe_free", XTianqiWeakAffix.turn_count(lg, a, "w60") == 0)
	for st in [STUN, RAGE]:
		a.add_state(st)
		_check("w60_cannot_%d" % st, _hit_by(lg, e, lg.actors[0]) == 1 and XTianqiWeakAffix.turn_count(lg, a, "w60") == 0)
		a.remove_state(st)
	e.add_state(RAGE)
	_foe(lg, e, lg.actors[0])
	_check("w60_foe_confused", XTianqiWeakAffix.turn_count(lg, a, "w60") == 0)
	e.remove_state(RAGE)
	a.hp = 0.0
	lg._die(a)
	_check("w60_down", _hit_by(lg, e, lg.actors[0]) == 1)
	a.remove_state(1)
	a.hp = a.mhp
	_check("w60_up", _hit_by(lg, e, lg.actors[0]) == 60)
	_next_turn(lg)
	_exclusive(a, "")
	_check("w60_unequip", _hit_by(lg, e, lg.actors[0]) == 1 and _near(a.sparam(0), tgr))
	lg.end_battle(0)


# ---- 64 ----

## 只为接着放下一次：先清代价账再摘眩晕（正常战斗里只有到期、倒下、打完才清）
func _clear_stun(lg, a: XActor) -> void:
	XTianqiSkills.clear_self_costs(lg)
	a.remove_state(234)


func _jienuo() -> void:
	var lg := _logic([1, 64, 2])
	var a := _ready_actor(lg, 64, [2358], "")
	a.forget_skill(5471)
	_tough(lg)
	var e: XEnemy = lg.enemies[0]
	a.hp = floorf(a.mhp * 0.5)
	_act(lg, a, 2358, e)
	_check("w64_bare", _near(float(a.hp) / a.mhp, 0.45) and _hit_by(lg, e, lg.actors[0]) == 1, float(a.hp) / a.mhp)
	_clear_stun(lg, a)
	_exclusive(a, "w64")
	a.hp = floorf(a.mhp * 0.5)
	_act(lg, a, 2358, e)
	_check("w64_hold", _near(float(a.hp) / a.mhp, 0.15) and a.state_ids.has(234) and bool(_st(lg, a, "w64").wait), [float(a.hp) / a.mhp, a.state_ids])
	_check("w64_badge", XTianqiWeakAffix.badges(lg, a) == ["引敌"])
	_check("w64_guide", _hit_by(lg, e, lg.actors[0]) == 64)
	var hp: float = a.hp
	_tick(lg)
	XTianqiWeakAffix.turn_end(lg)
	# T998：234（autoRemovalTiming=2）维持 turns=2，当回合末留 1 回合（次日眩晕且继续引敌），下一回合末才解除并触发回血
	_check("w64_stun_next_turn", a.state_ids.has(234) and not lg.can_move(a) and _hit_by(lg, e, lg.actors[0]) == 64, [a.state_ids, a.state_turns])
	_tick(lg)
	XTianqiWeakAffix.turn_end(lg)
	var tl := B3A.take_logs(lg)
	_check("w64_rise", _near(a.hp - hp, a.mhp * 0.3) and _texts(tl).contains("领袖精神") and B3A.take_logs(lg).is_empty(), [(a.hp - hp) / a.mhp, a.state_ids])
	_check("w64_after", _hit_by(lg, e, lg.actors[0]) == 1 and XTianqiWeakAffix.badges(lg, a).is_empty())
	hp = a.hp
	_tick(lg)
	_check("w64_once", is_equal_approx(a.hp, hp))
	# T1012（D575）：放招的眩晕净化不掉，不会提前回；到期才回。中途倒下不回；卸下不回
	_act(lg, a, 2358, e)
	hp = a.hp
	a.remove_state(234)
	_check("w64_not_cleansed", a.state_ids.has(234) and is_equal_approx(a.hp, hp) and _hit_by(lg, e, lg.actors[0]) == 64, [a.state_ids.duplicate(), a.hp, hp])
	_clear_stun(lg, a)
	_check("w64_stun_gone", _hit_by(lg, e, lg.actors[0]) == 1 and _near(a.hp - hp, minf(a.mhp - hp, a.mhp * 0.3)))
	_act(lg, a, 2358, e)
	a.hp = 0.0
	lg._die(a)
	_check("w64_down_guide", _hit_by(lg, e, lg.actors[0]) == 1)
	a.remove_state(1)
	a.hp = 100.0
	_tick(lg)
	_check("w64_down", is_equal_approx(a.hp, 100.0), a.hp)
	a.hp = a.mhp
	a.remove_state(234)
	# 眩晕没挂上：当场回
	a.hp = floorf(a.mhp * 0.5)
	_st(lg, a, "w64").wait = true
	XTianqiWeakAffix.root_begin(lg, a, {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	_check("w64_no_stun", not a.state_ids.has(234) and _near(float(a.hp) / a.mhp, 0.8), float(a.hp) / a.mhp)
	a.remove_state(234)
	_act(lg, a, 2358, e)
	_exclusive(a, "")
	_check("w64_unequip", _hit_by(lg, e, lg.actors[0]) == 1)
	hp = a.hp
	_tick(lg)
	_check("w64_unequip_no_heal", is_equal_approx(a.hp, hp))
	lg.end_battle(0)


# ---- 72 ----

func _ayu() -> void:
	var lg := _logic([1, 72, 2])
	var a := _ready_actor(lg, 72, [5513], "")
	_tough(lg)
	var f: Array = lg.enemies
	var m: XActor = lg.actors[0]
	var o: XActor = lg.actors[2]
	_act(lg, a, 5513, m)
	_check("w72_bare", m.state_ids.has(969) and _hit_by(lg, f[0], o) == 2 and not f[0].state_ids.has(966))
	_check("w72_bare_keeps", not B3A.keeps(m, 969))
	m.remove_state(969)
	_exclusive(a, "w72")
	var logs := _act(lg, a, 5513, m)
	_check("w72_who", is_same(B3A.stand_in(lg, a), m) and XTianqiWeakAffix.badges(lg, m) == ["替身"] and _texts(logs).contains("替身仪式"), _texts(logs))
	_check("w72_keeps", B3A.keeps(m, 969) and not B3A.keeps(o, 969) and not B3A.keeps(m, 966))
	_check("w72_cleanse", XTianqiBreaker._cleanseable_states(m).find(969) < 0)
	_check("w72_holy_keeps", XTianqiElementEffects._dispel_one(lg, a, m) == "" and m.state_ids.has(969))
	_check("w72_move_keeps", not bool(_move(lg, m, o).ok) and m.state_ids.has(969))
	_check("w72_guide", _hit_by(lg, f[0], o) == 1)
	_check("w72_dread", f[0].state_ids.has(966) and int(f[0].state_turns[966]) == 2, f[0].state_turns)
	f[0].remove_state(966)
	_foe(lg, f[0], o)
	_check("w72_per_foe", not f[0].state_ids.has(966))
	if f.size() >= 3:
		_foe(lg, f[1], o, 80)  # 全体招打中也算
		_check("w72_aoe", f[1].state_ids.has(966))
		_foe(lg, f[2], o)
		_check("w72_max2", not f[2].state_ids.has(966))
	else:
		_check("w72_three_foes", false, f.size())
	for e in f:
		e.remove_state(966)
	_next_turn(lg)
	f[0].boss_difficulty_boss = true
	_foe(lg, f[0], o)
	_check("w72_boss2", int(f[0].state_turns.get(966, 0)) == 2, f[0].state_turns)
	f[0].boss_difficulty_boss = false
	# 免疫魇惧的不占名额
	_next_turn(lg)
	for e in f:
		e.remove_state(966)
	lg.resist = 966
	_foe(lg, f[0], o)
	lg.resist = 0
	_check("w72_immune", not f[0].state_ids.has(966) and XTianqiWeakAffix.turn_count(lg, a, "w72") == 0)
	# 转化没了、替身倒下、阿语倒下、卸下：都停
	m.remove_state(969)
	_check("w72_expired", _hit_by(lg, f[0], o) == 2 and XTianqiWeakAffix.badges(lg, m).is_empty())
	_act(lg, a, 5513, m)
	_check("w72_again", _hit_by(lg, f[0], o) == 1)
	a.hp = 0.0
	lg._die(a)
	_check("w72_down", _hit_by(lg, f[0], o) == 2 and not B3A.keeps(m, 969))
	a.remove_state(1)
	a.hp = a.mhp
	_check("w72_down_clears", _hit_by(lg, f[0], o) == 2)
	_act(lg, a, 5513, m)
	_exclusive(a, "")
	_check("w72_unequip", _hit_by(lg, f[0], o) == 2)
	_exclusive(a, "w72")
	m.remove_state(969)
	_act(lg, a, 5513, a)
	_check("w72_self", B3A.stand_in(lg, a) == null)
	_st(lg, a, "w72").erase("who")
	var fm := {"user": a, "skill": "5513", "b5a_ran": true, "b5a_astray": true, "main": m, "hits": []}
	m.add_state(969)
	for astray in [true, false]:  # 混乱类时放出的转化不成替身
		fm.b5a_astray = astray
		XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 5513))
		XTianqiWeakAffix._frame(lg).merge(fm, true)
		XTianqiWeakAffix.root_end(lg)
		_check("w72_astray_%s" % astray, (B3A.stand_in(lg, a) == null) == astray)
	m.remove_state(969)
	# 存读档、关开关、战斗结束
	var s2 := XState.from_dict(lg.state.to_dict())
	_check("w72_save", XTianqiWeakAffix.item_key(s2.actor(72).equips[0]) == "w72" and not JSON.stringify(lg.state.to_dict()).contains("tq_weak"))
	XState.current = lg.state
	_act(lg, a, 5513, m)
	_off("w72")
	_check("w72_off", _hit_by(lg, f[0], o) == 2 and B3A.stand_in(lg, a) == null)
	_on("w72")
	lg.end_battle(0)
	_check("w72_end", not lg.has_meta(XTianqiWeakAffix.META) and not B3A.keeps(m, 969))


# ---- 83 ----

func _huang() -> void:
	var lg := _logic([1, 83, 2])
	var a := _ready_actor(lg, 83, [5985, 5995, 5999], "")
	_tough(lg)
	var f: Array = lg.enemies
	lg.turn = 1
	a.add_state(193)
	var plain := _act(lg, a, 5999, f[0])
	var segs := _hits(plain, a)
	_check("w83_bare", segs == 6 and _hit_by(lg, f[0], lg.actors[0]) == 1, segs)
	a.add_state(193)
	_exclusive(a, "w83")
	_check("w83_stand", B3A.standing(lg, a) and _near(B3A.still_cut(lg, a), 0.2) and _hit_by(lg, f[0], lg.actors[0]) == 83)
	_check("w83_badge", XTianqiWeakAffix.badges(lg, a) == ["宝骨 1/3"], XTianqiWeakAffix.badges(lg, a))
	_foe(lg, f[1], lg.actors[0])
	_foe(lg, f[0], lg.actors[0])
	_check("w83_per_turn", int(_st(lg, a, "w83").bone) == 2, _st(lg, a, "w83"))
	_next_turn(lg)
	a.add_state(193)
	_foe(lg, f[0], lg.actors[0])
	_foe(lg, f[1], lg.actors[0])
	_check("w83_max", int(_st(lg, a, "w83").bone) == 3 and lg.turn == 2, _st(lg, a, "w83"))
	a.forget_skill(5985)
	_check("w83_no_ripple", B3A.still_cut(lg, a) == 0.0)
	a.learn_skill(5985)
	_next_turn(lg)
	a.add_state(193)
	_check("w83_turn3", not B3A.standing(lg, a) and B3A.still_cut(lg, a) == 0.0 and _hit_by(lg, f[0], lg.actors[0]) == 1)
	# 派生里放的不算第一次
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", 5999))
	XTianqiWeakAffix.push_kind(lg, XTianqiWeakAffix.DERIVED)
	_reshape(lg, a, XDB.rec("Skills", 5999), [f[0]])
	XTianqiWeakAffix.pop_kind(lg)
	XTianqiWeakAffix.root_end(lg)
	_check("w83_derived_keeps", int(_st(lg, a, "w83").bone) == 3 and not B3A.sword_spent(lg))
	var logs := _act(lg, a, 5999, f[0])
	var h: Array = logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), a)).map(func(l): return float(l.hp))
	_check("w83_nine", h.size() == 9, h)
	_check("w83_tail", h.size() == 9 and absf(h[8] / h[5] - 0.75) < 0.1, h)
	_check("w83_spent", B3A.sword_spent(lg) and int(_st(lg, a, "w83").bone) == 0)
	_check("w83_second", _hits(_act(lg, a, 5999, f[0]), a) == 6)
	lg.turn = 1
	a.add_state(193)
	_foe(lg, f[0], lg.actors[0])
	_check("w83_spent_no_bone", int(_st(lg, a, "w83").get("bone", 0)) == 0)
	_exclusive(a, "")
	_exclusive(a, "w83")
	XTianqiWeakAffix.root_begin(lg, a, {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	_check("w83_spent_sticks", B3A.sword_spent(lg))
	lg.end_battle(0)
	# 前置没学、不灭没了：不引导
	lg = _logic([1, 83, 2])
	a = _ready_actor(lg, 83, [5999], "w83")
	a.forget_skill(5995)
	_tough(lg)
	lg.turn = 1
	a.add_state(193)
	_check("w83_no_5995", _hit_by(lg, lg.enemies[0], lg.actors[0]) == 1 and XTianqiWeakAffix.badges(lg, a).is_empty())
	a.learn_skill(5995)
	a.remove_state(193)
	_check("w83_no_193", _hit_by(lg, lg.enemies[0], lg.actors[0]) == 1)
	# 再次释放：多出的段跟着重放，份数只用一次
	a.add_state(193)
	_foe(lg, lg.enemies[0], lg.actors[0])
	_recast_gear(a)
	lg.recast = true
	_st(lg, a, "w83").bone = 1
	logs = _act(lg, a, 5999, lg.enemies[0])
	lg.recast = false
	_check("w83_recast", _hits(logs, a) == 14 and _texts(logs).count("宝骨入剑") == 1, _hits(logs, a))
	lg.end_battle(0)


# ---- 被控跳过、混乱类 ----

func _skips() -> void:
	for r in ROWS:
		var lg := _logic([1, r[0], 2])
		var a := _ready_actor(lg, r[0], [r[2]], r[1])
		_tough(lg)
		var e: XEnemy = lg.enemies[0]
		if r[0] == 83:
			_st(lg, a, "w83").bone = 2
		elif r[0] == 26:
			_st(lg, a, "w26").left = 2
		if r[0] == 72:
			lg.actors[0].add_state(969)  # 身上本来就有转化：被跳过的仪式也不能把他认成替身
		_act_with(lg, a, STUN, r[2], lg.actors[0] if r[0] == 72 else e)
		match int(r[0]):
			15: _check("skip_w15", XTianqiWeakAffix.guiders_of(lg, e).is_empty())
			26:
				_check("skip_w26", int(_st(lg, a, "w26").left) == 2)
				_st(lg, a, "w26").left = 0
				_act_with(lg, a, STUN, 378, e)
				_check("skip_w26_no_hide", not B3A.hidden(lg, a))
			64: _check("skip_w64", not bool(_st(lg, a, "w64").get("wait", false)))
			72: _check("skip_w72", _st(lg, a, "w72").get("who") == null)
			83: _check("skip_w83", int(_st(lg, a, "w83").bone) == 2 and not B3A.sword_spent(lg))
		lg.end_battle(0)


func _astray() -> void:
	for st in [RAGE, CHARM]:
		for r in ROWS:
			if r[0] in [60, 72]:  # 60 没有主动招；阿语免疫愤怒、魅惑，挂上也会被抹掉，单列在 _ayu
				continue
			var lg := _logic([1, r[0], 2])
			var a := _ready_actor(lg, r[0], [r[2]], r[1])
			_tough(lg)
			var e: XEnemy = lg.enemies[0]
			if r[0] == 83:
				_st(lg, a, "w83").bone = 2
			var logs := _act_with(lg, a, st, r[2], lg.actors[0] if r[0] == 72 else e)
			var n := "astray_%s_%d" % [r[1], st]
			_check(n + "_quiet", not _texts(logs).contains(NAMES[r[1]]), _texts(logs))
			match int(r[0]):
				15: _check(n, XTianqiWeakAffix.guiders_of(lg, e).is_empty())
				26:
					_check(n, not B3A.hidden(lg, a))
					_st(lg, a, "w26").left = 2
					logs = _act_with(lg, a, st, 1, e)
					_check(n + "_keeps", int(_st(lg, a, "w26").left) == 2 and not _crits(logs, a).has(true))
				64: _check(n, not bool(_st(lg, a, "w64").get("wait", false)))
				83: _check(n, int(_st(lg, a, "w83").bone) == 2 and not B3A.sword_spent(lg) and _hits(logs, a) <= 6, _hits(logs, a))
			lg.end_battle(0)


# ---- 几条一起 ----

func _both() -> void:
	var lg := _logic([60, 26, 15, 1])
	var ma := _ready_actor(lg, 60, [2224], "w60")
	var hide := _ready_actor(lg, 26, [378], "w26")
	var zhang := _ready_actor(lg, 15, [80], "w15")
	_tough(lg)
	var e: XEnemy = lg.enemies[0]
	_act(lg, hide, 378, e)
	_check("both_hidden_then_take", _hit_by(lg, e, hide) == 60)
	_next_turn(lg)
	_act(lg, zhang, 80)
	_check("both_guide_first", _hit_by(lg, e, hide) == 15 and XTianqiWeakAffix.turn_count(lg, ma, "w60") == 0)
	# 强制行动、三层约束不经过这里；全体招不改
	XTianqiWeakAffix.root_begin(lg, e, XDB.rec("Skills", HIT))
	_check("both_forced", XTianqiWeakAffix._guide_targets(lg, e, XDB.rec("Skills", HIT), [hide], false, true) == [hide] and XTianqiWeakAffix._guide_targets(lg, e, XDB.rec("Skills", HIT), [hide], true) == [hide])
	XTianqiWeakAffix.root_end(lg)
	# 两人同时引导：出战栏靠前的
	lg.end_battle(0)
	lg = _logic([1, 83, 15])
	var huang := _ready_actor(lg, 83, [5995], "w83")
	zhang = _ready_actor(lg, 15, [80], "w15")
	_tough(lg)
	lg.turn = 1
	huang.add_state(193)
	_act(lg, zhang, 80)
	_check("both_front", _hit_by(lg, lg.enemies[0], lg.actors[0]) == 83)
	huang.remove_state(193)
	_check("both_next", _hit_by(lg, lg.enemies[0], lg.actors[0]) == 15)
	lg.end_battle(0)
