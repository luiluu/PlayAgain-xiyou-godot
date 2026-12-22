extends "res://tests/xiyou_tianqi_weak_b2b.gd"
## 天启篇弱者专属词条批 0B 地基（T858）：额外费用、状态跳续转、骑士登记表；另带 F1 掉落候选、F2 定名、F5 毒奶。
## 设计稿 v0.6 第四节「测试」逐条；条目都是测试注入的（正式表里还没有人用）。

const LINA := 48
const SHEN := 81
const FIRE := 1211  # 光击阵：最大魔法 5%，单体……换成付血
const WILD := 1215
const KEY := "t48"


## 记钩子的处理对象
class Probe extends RefCounted:
	var ends := 0
	var paid := []
	var fallen := []
	func root_end(logic, _f) -> Array:
		ends += 1
		paid.append(XTianqiWeakAffix.extra_paid(logic).get("kind", ""))
		return []
	func on_fallen(_logic, b, snap: Array) -> Array:
		fallen.append([b, snap])
		return []


## 只有收费开关的处理对象（对自己放时不收）
class Gate extends RefCounted:
	func extra_cost_on(_logic, a, _skill, target) -> bool:
		return target == null or not is_same(a, target)


func _run() -> void:
	XMessageBox.auto = true
	seed(20261222)
	for part in [_cost_pay, _cost_edges, _cost_block, _cost_soul, _cost_free, _cost_famine, _cost_auto, _move_basic, _move_boss, _move_banned, _move_hop, _move_fallen, _permit, _permit_guide, _drop_names, _milk, _xiyou]:
		part.call()
		XTianqiWeakAffix.test_entries.clear()
		for k in [KEY, "t81"]:
			XTianqiWeakAffix.register(k, null)
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _logic(lineup: Array) -> XBattleLogic:
	var lg := super(lineup)
	for e in lg.enemies:
		e.param_mark_dirty()  # 加的生命上限当场生效，免得一下打死
		e.param_refresh()
		e.hp = e.mhp
	return lg


func _entry(key: String, actor: int, cost := {}) -> void:
	var e := {"no": actor, "actor": actor, "enabled": true, "name": "测试"}
	if not cost.is_empty():
		e.extra_cost = cost
	XTianqiWeakAffix.test_entries[key] = e


func _lina(cost := {"skills": [FIRE, WILD], "kind": "hp", "pct": 5, "replace_mp": true, "fallback": "normal"}) -> Array:
	_entry(KEY, LINA, cost)
	var lg := _logic([LINA, 1])
	var a: XActor = lg.actors[0]
	_learn(a, [FIRE, WILD])
	_exclusive(a, KEY)
	_reset(a)
	return [lg, a, lg.enemies[0]]


## 光击阵打随机一名敌人：看有没有打中谁
func _hurt(logs: Array, a) -> bool:
	return logs.any(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), a))


func _reset(a: XActor) -> void:
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = 100
	a.cooldowns.clear()


func _cast(lg: XBattleLogic, a: XActor, id: int, t) -> Array:
	return lg.act(a, XDB.rec("Skills", id), t)


func _cost_pay() -> void:
	var x := _lina()
	var lg: XBattleLogic = x[0]
	var a: XActor = x[1]
	var p := Probe.new()
	XTianqiWeakAffix.register(KEY, p)
	var sk := XDB.rec("Skills", FIRE)
	var want := floori(a.mhp * 0.05)
	var ex := XTianqiWeakAffix.extra_cost_of(lg, a, sk)
	_check("cost_of", int(ex.get("amount", 0)) == want and bool(ex.get("affordable", false)), ex)
	var raw := int(lg.skill_cost(a, sk).mp)
	_check("cost_raw_mp_positive", raw > 0, raw)
	a.shield = 500.0
	var logs := _cast(lg, a, FIRE, x[2])
	_check("pay_hp_not_mp", is_equal_approx(a.mhp - a.hp, want) and a.mp == a.mmp, [a.mhp - a.hp, want, a.mmp - a.mp])
	_check("pay_shield_untouched", a.shield == 500.0, a.shield)
	_check("pay_hits_and_ends", _hurt(logs, a) and p.ends == 1 and p.paid == ["hp"], [p.ends, p.paid])
	# 再放、追加、反击不付
	_reset(a)
	XTianqiWeakAffix.root_begin(lg, a, sk)
	for k in [XTianqiWeakAffix.RECAST, XTianqiWeakAffix.FOLLOW, XTianqiWeakAffix.COUNTER, XTianqiWeakAffix.DERIVED]:
		XTianqiWeakAffix.push_kind(lg, k)
		_check("no_pay_" + k, XTianqiWeakAffix.pay_extra(lg, a, sk) == "normal" and a.hp == a.mhp)
		XTianqiWeakAffix.pop_kind(lg)
	_check("pay_once_per_root", XTianqiWeakAffix.pay_extra(lg, a, sk) == "paid" and XTianqiWeakAffix.pay_extra(lg, a, sk) == "normal" and is_equal_approx(a.mhp - a.hp, want))
	XTianqiWeakAffix.take_mp_waiver(lg, a)
	XTianqiWeakAffix.root_end(lg)
	# 强制行动也是一根，照付
	_reset(a)
	lg._forced_run(a, sk, x[2], null)
	_check("forced_pays", is_equal_approx(a.mhp - a.hp, want) and a.mp == a.mmp, a.mhp - a.hp)
	# 不在名单的招照常
	_reset(a)
	_check("other_skill_none", XTianqiWeakAffix.extra_cost_of(lg, a, XDB.rec("Skills", 1216)).is_empty())
	# 别人捡到不生效
	var b: XActor = lg.actors[1]
	_exclusive(b, KEY)
	_check("other_actor_none", XTianqiWeakAffix.extra_cost_of(lg, b, sk).is_empty())
	# 卸下
	_exclusive(a, "")
	_check("unequip_none", XTianqiWeakAffix.extra_cost_of(lg, a, sk).is_empty())
	_exclusive(a, KEY)
	# 总开关：整条不生效，不是免费
	XTianqiWeakAffix.WEAK_EXTRA_COST = false
	_reset(a)
	_cast(lg, a, FIRE, x[2])
	_check("switch_off_whole_entry", not XTianqiWeakAffix.enabled(KEY) and a.hp == a.mhp and is_equal_approx(a.mmp - a.mp, raw), [a.mhp - a.hp, a.mmp - a.mp, raw])
	XTianqiWeakAffix.WEAK_EXTRA_COST = true


func _cost_edges() -> void:
	var x := _lina()
	var lg: XBattleLogic = x[0]
	var a: XActor = x[1]
	var p := Probe.new()
	XTianqiWeakAffix.register(KEY, p)
	var sk := XDB.rec("Skills", FIRE)
	var need := floori(a.mhp * 0.05)
	for row in [[1.0, false], [float(need), false], [float(need) + 1.0, true]]:  # 剩 1、差 1、刚好够（付完剩 1）
		a.hp = row[0]
		_check("edge_hp_%d" % int(row[0] - need), bool(XTianqiWeakAffix.extra_cost_of(lg, a, sk).affordable) == row[1])
	a.hp = need + 1.0
	_cast(lg, a, FIRE, x[2])
	_check("edge_leaves_one", a.hp == 1.0 and a.is_alive(), a.hp)
	# 付不起血、魔法够：改付魔法照放
	_reset(a)
	a.hp = 1.0
	_check("fallback_can_use", lg.can_use(a, sk))
	var logs := _cast(lg, a, FIRE, x[2])
	_check("fallback_pays_mp", a.hp == 1.0 and a.mp < a.mmp and _hurt(logs, a), [a.hp, a.mmp - a.mp])
	# 魔法空、血够：能选、付血
	_reset(a)
	a.mp = 0
	_check("hp_ok_no_mp_can_use", lg.can_use(a, sk))
	a.tp = -1
	_check("tp_still_required", not lg.can_use(a, sk))
	# 都付不起：不能选；硬放（选招时够、出手前被扣到不够）＝跳过，不付、不进冷却、不收尾，状态照减
	_reset(a)
	a.hp = 1.0
	a.mp = 0
	a.tp = 100
	_check("both_short_cannot_use", not lg.can_use(a, sk))
	a.add_state(7)
	var act_state := 0
	for id in range(2, 1900):
		if int(XDB.rec("States", id).get("autoRemovalTiming", 0)) == 1 and int(XDB.rec("States", id).get("restriction", 0)) == 0 and XDB.rec("States", id).get("traits", []).is_empty():
			act_state = id
			break
	a.add_state(act_state)
	a.state_turns[act_state] = 5
	p.ends = 0
	a.remove_state(7)
	logs = _cast(lg, a, FIRE, x[2])
	_check("skip_text", _has_text(logs, XTianqiWeakAffix.SKIP_TEXT) and not _hurt(logs, a) and logs.filter(func(l): return l.get("type") == "action").is_empty(), _texts(logs))
	_check("skip_pays_nothing", a.hp == 1.0 and a.mp == 0 and a.cooldown_left(FIRE) == 0, [a.hp, a.mp, a.cooldown_left(FIRE)])
	_check("skip_no_root_end", p.ends == 0, p.ends)
	_check("skip_ticks_state", act_state > 0 and int(a.state_turns.get(act_state, 0)) == 4, [act_state, a.state_turns.get(act_state)])
	_check("skip_frame_closed", XTianqiWeakAffix._frame(lg).is_empty())


func _cost_block() -> void:
	_entry("t81", SHEN, {"skills": [4825], "kind": "hp", "pct": 30, "replace_mp": false, "fallback": "block"})
	XTianqiWeakAffix.register("t81", Gate.new())
	var lg := _logic([SHEN, 1])
	var a: XActor = lg.actors[0]
	var ally: XActor = lg.actors[1]
	_learn(a, [4825])
	_exclusive(a, "t81")
	_reset(a)
	var sk := XDB.rec("Skills", 4825)
	_check("block_can_use", lg.can_use(a, sk))
	a.hp = floori(a.mhp * 0.3)
	_check("block_greyed", not lg.can_use(a, sk))
	var before := ally.hp
	var logs := _cast(lg, a, 4825, ally)
	_check("block_skips_ally_untouched", ally.hp == before and _has_text(logs, XTianqiWeakAffix.SKIP_TEXT), [before - ally.hp, _texts(logs)])
	a.hp = a.mhp
	XTianqiWeakAffix.root_begin(lg, a, sk)
	_check("gate_self_target_free", XTianqiWeakAffix.pay_extra(lg, a, sk, a) == "normal" and a.hp == a.mhp)
	_check("gate_ally_pays", XTianqiWeakAffix.pay_extra(lg, a, sk, ally) == "paid" and a.hp < a.mhp and not XTianqiWeakAffix.take_mp_waiver(lg, a))
	XTianqiWeakAffix.root_end(lg)


func _cost_soul() -> void:
	var x := _lina({"skills": [FIRE], "kind": "soul", "amount": 70, "replace_mp": false, "fallback": "normal"})
	var lg: XBattleLogic = x[0]
	var a: XActor = x[1]
	lg.state.gold = 100
	_cast(lg, a, FIRE, x[2])
	_check("soul_paid", lg.state.gold == 30 and a.mp < a.mmp, lg.state.gold)
	lg.state.gold = 100
	_reset(a)
	_cast(lg, a, FIRE, x[2])
	_check("soul_once_per_turn", lg.state.gold == 100, lg.state.gold)
	_next_turn(lg)
	_reset(a)
	_cast(lg, a, FIRE, x[2])
	_check("soul_next_turn", lg.state.gold == 30, lg.state.gold)
	_next_turn(lg)
	_reset(a)
	var logs := _cast(lg, a, FIRE, x[2])
	_check("soul_short_casts_plain", lg.state.gold == 30 and _hurt(logs, a), lg.state.gold)


func _cost_free() -> void:
	var x := _lina()
	var lg: XBattleLogic = x[0]
	var a: XActor = x[1]
	var sk := XDB.rec("Skills", FIRE)
	var six := _give_six(lg, a)
	if six:
		_check("six_free_none", XTianqiWeakAffix.extra_cost_of(lg, a, sk).is_empty())
		_reset(a)
		_cast(lg, a, FIRE, x[2])
		_check("six_free_pays_nothing", a.hp == a.mhp and a.mp == a.mmp, [a.mhp - a.hp, a.mmp - a.mp])
	else:
		_check("six_free_none", false, "没造出六号")


func _give_six(lg: XBattleLogic, a: XActor) -> bool:
	XTianqiTrumpet._store(lg).holders[6] = [a]
	lg.turn = 1
	return XTianqiTrumpet.free_all(a)


func _cost_famine() -> void:
	_entry(KEY, LINA, {"skills": [FIRE], "kind": "hp", "pct": 5, "replace_mp": true, "fallback": "normal"})
	var s := _state([LINA, 1])
	s.set_variable(20, 6)
	s.flags.tianqi["line"] = "famine"
	var ok := XTianqiFamineAlien.prepare("omen", s)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var a: XActor = lg.actors[0]
	a.change_level(99)
	_learn(a, [FIRE])
	_exclusive(a, KEY)
	_reset(a)
	_check("famine_hungry", ok and XTianqiFamineAlien.hungry(lg))
	var c := lg.skill_cost(a, XDB.rec("Skills", FIRE))
	XTianqiWeakAffix.root_begin(lg, a, XDB.rec("Skills", FIRE))
	XTianqiWeakAffix.pay_extra(lg, a, XDB.rec("Skills", FIRE))
	lg.pay_skill_cost(a, XDB.rec("Skills", FIRE))
	XTianqiWeakAffix.root_end(lg)
	_check("famine_by_raw_cost", int(c.mp) > 0 and a.mp == a.mmp, [c, a.mmp - a.mp])  # 原费用不是零：不另收口粮
	_reset(a)
	lg.pay_skill_cost(a, XDB.rec("Skills", 1219))  # 本来就零消耗的招（不收额外费用）
	_check("famine_ration_still", a.mp < a.mmp or a.hp < a.mhp, [a.mmp - a.mp, a.mhp - a.hp])


func _cost_auto() -> void:
	var x := _lina({"skills": [FIRE, WILD], "kind": "hp", "pct": 40, "replace_mp": true, "fallback": "block"})
	var lg: XBattleLogic = x[0]
	lg.auto = true
	var turns := 0
	for e in lg.enemies:
		e.immortal = true  # 打不死：跑满 12 回合
	for i in 12:
		if lg.is_over():
			break
		lg.run_turn({})
		turns += 1
	_check("auto_battle_runs", turns == 12 or lg.is_over(), [turns, lg.is_won(), lg.enemies.map(func(e): return [e.hp, e.mhp]), lg.actors.map(func(e): return [e.hp, e.mhp])])


# ---- 0B-2 ----

const TIMED := 502  # 骨毒（启封 3 回合、每层算）
const DEBUFF := 1819  # 火痕（异常、2 回合）

func _opts(o := {}) -> Dictionary:
	o.merge({"allow": [TIMED, DEBUFF, 732, 969, 29]})
	return o


func _put(b, id: int, turns: int, stack := 0, src = null) -> void:
	b.add_state(id)
	b.state_turns[id] = turns
	if stack > 0:
		b.state_data["_tq_stack_%d" % id] = stack
	if src != null:
		b.state_origins[id] = weakref(src)


func _move_basic() -> void:
	var lg := _logic([76, 1, 6])
	var src: XActor = lg.actors[0]
	var a = lg.enemies[0]
	var b: XActor = lg.actors[2]
	a.boss_difficulty_boss = false
	_put(a, TIMED, 1, 2, src)
	var r := XTianqiWeakAffix.copy_state(lg, a, b, TIMED, _opts())
	_check("copy_keeps_original", bool(r.ok) and a.state_ids.has(TIMED) and b.state_ids.has(TIMED), r)
	_check("copy_carries", int(b.state_turns[TIMED]) == 1 and int(b.state_data["_tq_stack_%d" % TIMED]) == 2 and is_same(b.state_origins[TIMED].get_ref(), src), [b.state_turns.get(TIMED), b.state_data])
	lg._state_remove(b, TIMED)
	b.runtime_result = XResourceContext.empty_result()
	_put(a, TIMED, 2, 3, src)
	src.add_state(1)
	r = XTianqiWeakAffix.move_state(lg, a, b, TIMED, _opts())
	_check("move_removes_original", bool(r.ok) and not a.state_ids.has(TIMED) and b.state_ids.has(TIMED), r)
	_check("move_dead_source_kept", b.state_origins.get(TIMED) is WeakRef and is_same(b.state_origins[TIMED].get_ref(), src))
	src.remove_state(1)
	src.hp = src.mhp
	# 同名取较长的一边；层数不过上限；叠加
	a.runtime_result = XResourceContext.empty_result()
	_put(a, TIMED, 1, 1, lg.actors[1])
	b.state_turns[TIMED] = 3
	XTianqiWeakAffix.copy_state(lg, a, b, TIMED, _opts())
	_check("same_keeps_longer", int(b.state_turns[TIMED]) == 3 and is_same(b.state_origins[TIMED].get_ref(), src) and int(b.state_data["_tq_stack_%d" % TIMED]) == 3)
	a.state_turns[TIMED] = 5
	XTianqiWeakAffix.copy_state(lg, a, b, TIMED, _opts({"add_stacks": true, "stacks": 1, "cap": 3}))
	_check("same_takes_longer_capped", int(b.state_turns[TIMED]) == 5 and is_same(b.state_origins[TIMED].get_ref(), lg.actors[1]) and int(b.state_data["_tq_stack_%d" % TIMED]) == 3)
	# 免疫：搬走类留原件
	lg._state_remove(b, TIMED)
	b.runtime_result = XResourceContext.empty_result()
	var rec := XDB.rec("States", 2)
	var keep: Array = rec.traits
	rec.traits = keep + [{"code": XBattler.TRAIT_STATE_RESIST, "dataId": TIMED, "value": 1}]
	b.add_state(2)
	b.param_mark_dirty()
	r = XTianqiWeakAffix.move_state(lg, a, b, TIMED, _opts())
	_check("immune_keeps_original", str(r.reason) == "immune" and a.state_ids.has(TIMED) and not b.state_ids.has(TIMED), r)
	rec.traits = keep
	b.remove_state(2)
	# 不在自己的清单
	_check("not_in_allow", str(XTianqiWeakAffix.move_state(lg, a, b, TIMED, {"allow": [1819]}).reason) == "not_allowed")
	_check("missing", str(XTianqiWeakAffix.move_state(lg, a, b, DEBUFF, _opts()).reason) == "missing")
	# 续
	var t0 := int(a.state_turns[TIMED])
	_check("extend", bool(XTianqiWeakAffix.extend_state(lg, a, TIMED, 1).ok) and int(a.state_turns[TIMED]) == t0 + 1)
	var untimed := 0
	for id in range(2, 1900):
		if int(XDB.rec("States", id).get("autoRemovalTiming", -1)) == 0 and int(XDB.rec("States", id).get("restriction", 0)) == 0 and XDB.rec("States", id).get("effects", []) == [] and XDB.rec("States", id).get("traits", []).is_empty() and str(XDB.rec("States", id).get("name", "")) != "":
			untimed = id
			break
	b.runtime_result = XResourceContext.empty_result()
	a.add_state(untimed)
	_check("extend_untimed_refused", str(XTianqiWeakAffix.extend_state(lg, a, untimed, 1).reason) == "untimed", untimed)
	_check("move_untimed", bool(XTianqiWeakAffix.move_state(lg, a, b, untimed, {"allow": [untimed]}).ok) and b.state_ids.has(untimed), untimed)
	# 开关
	XTianqiWeakAffix.WEAK_STATE_MOVE = false
	_check("switch_off_move", str(XTianqiWeakAffix.move_state(lg, a, b, TIMED, _opts()).reason) == "off" and str(XTianqiWeakAffix.extend_state(lg, a, TIMED, 1).reason) == "off" and a.state_ids.has(TIMED))
	XTianqiWeakAffix.WEAK_STATE_MOVE = true


func _move_boss() -> void:
	var lg := _logic([76, 1])
	var src: XActor = lg.actors[0]
	var ally: XActor = lg.actors[1]
	var boss: XEnemy = lg.enemies[0]
	boss.boss_difficulty_boss = true
	_put(ally, TIMED, 5, 1, src)
	var r := XTianqiWeakAffix.copy_state(lg, ally, boss, TIMED, _opts())
	_check("to_boss_folds_once", bool(r.ok) and int(boss.state_turns[TIMED]) == 3, [r, boss.state_turns.get(TIMED)])  # 5 折半向上＝3
	lg._state_remove(ally, TIMED)
	ally.runtime_result = XResourceContext.empty_result()
	r = XTianqiWeakAffix.move_state(lg, boss, ally, TIMED, _opts())
	_check("from_boss_no_fold", bool(r.ok) and int(ally.state_turns[TIMED]) == 3, [r, ally.state_turns.get(TIMED)])
	_put(ally, 29, 1)
	r = XTianqiWeakAffix.move_state(lg, ally, boss, 29, _opts())
	_check("boss_control_one_turn_refused", not bool(r.ok) and ally.state_ids.has(29) and not boss.state_ids.has(29), r)


func _move_banned() -> void:
	var lg := _logic([76, 1])
	var ally: XActor = lg.actors[1]
	var e: XEnemy = lg.enemies[0]
	_put(ally, 969, 3)
	_check("banned_move", str(XTianqiWeakAffix.move_state(lg, ally, e, 969, _opts()).reason) == "banned")
	_check("banned_copy", str(XTianqiWeakAffix.copy_state(lg, ally, e, 969, _opts()).reason) == "banned")
	_check("banned_store", not XTianqiWeakAffix.snapshot_states(ally).any(func(x): return x.id == 969) and XTianqiWeakAffix.state_banned(969))
	_check("banned_extend", str(XTianqiWeakAffix.extend_state(lg, ally, 969, 1).reason) == "banned")
	_check("banned_stays", ally.state_ids.has(969) and not e.state_ids.has(969))


func _move_hop() -> void:
	var lg := _logic([76, 1, 6])
	var a: XActor = lg.actors[0]
	var b: XActor = lg.actors[1]
	var c: XActor = lg.actors[2]
	_put(a, TIMED, 3, 1)
	_check("hop_first", bool(XTianqiWeakAffix.copy_state(lg, a, b, TIMED, _opts({"hop": true})).ok))
	_check("hop_same_target_once", str(XTianqiWeakAffix.copy_state(lg, a, b, TIMED, _opts({"hop": true})).reason) == "hop_limit")
	_check("hop_no_chain", str(XTianqiWeakAffix.copy_state(lg, b, c, TIMED, _opts({"hop": true})).reason) == "hopped")
	_next_turn(lg)
	_check("hop_no_rehop_forever", str(XTianqiWeakAffix.copy_state(lg, b, c, TIMED, _opts({"hop": true, "no_rehop": true})).reason) == "hopped")
	_check("hop_next_turn_ok", bool(XTianqiWeakAffix.copy_state(lg, b, c, TIMED, _opts({"hop": true})).ok))
	XTianqiWeakAffix.note_state_added(lg, b, TIMED)
	_check("fresh_add_clears_hopped", int(XTianqiWeakAffix.snapshot_states(b).filter(func(x): return x.id == TIMED)[0].hopped) == 0)


func _move_fallen() -> void:
	var x := _lina({})
	var lg: XBattleLogic = x[0]
	var a: XActor = x[1]
	var e: XEnemy = x[2]
	var p := Probe.new()
	XTianqiWeakAffix.register(KEY, p)
	_put(e, TIMED, 2, 2, a)
	XTianqiWeakAffix.root_begin(lg, a, a.attack_skill())
	e.hp = 0.0
	lg._refresh_battler(e)
	_check("fallen_states_gone", e.is_dead() and not e.state_ids.has(TIMED), e.state_ids)
	XTianqiWeakAffix.root_end(lg)
	_check("fallen_snapshot", p.fallen.size() == 1 and is_same(p.fallen[0][0], e) and p.fallen[0][1].any(func(s): return s.id == TIMED and s.turns == 2 and int(s.stack) == 2), p.fallen.size())
	if p.fallen.size() == 1:
		var snap: Dictionary = p.fallen[0][1].filter(func(s): return s.id == TIMED)[0]
		var b: XActor = lg.actors[1]
		_check("fallen_snap_moves", bool(XTianqiWeakAffix.move_state(lg, e, b, TIMED, _opts({"snap": snap, "hop": true})).ok) and int(b.state_turns[TIMED]) == 2)
	# 自动复活：快照作废
	e.remove_state(1)
	e.hp = e.mhp
	e.runtime_result = XResourceContext.empty_result()
	_put(e, TIMED, 2, 1, a)
	XTianqiWeakAffix.root_begin(lg, a, a.attack_skill())
	e.hp = 0.0
	lg._refresh_battler(e)
	e.runtime_result = XResourceContext.empty_result()
	e.remove_state(1)
	e.hp = e.mhp
	XTianqiWeakAffix.root_end(lg)
	_check("revived_drops_snapshot", p.fallen.size() == 1, p.fallen.size())
	# 本人倒下：没人接，不结算；战斗结束清空
	XTianqiWeakAffix.finish(lg)
	_check("finish_clears", not lg.has_meta(XTianqiWeakAffix.META) and XTianqiWeakAffix._live == null)


# ---- 0B-3 ----

func _permit() -> void:
	var H := XTianqiHorsemen
	H.permit_missing.clear()
	for k in ["bash", "minion_brick"]:
		_check("permit_guide_" + k, XTianqiWeakAffix.horsemen_permit(k, "guide") and not XTianqiWeakAffix.horsemen_permit(k, "move"))
	for k in ["finale", "holy_sword", "doom_cast", "fireworks", "sword_rain", "minion_sneeze", "minion_cheer", "doom", "burn", "poison", "没有这个键"]:
		_check("permit_no_" + k, not ["guide", "move", "bear", "purge"].any(func(x): return XTianqiWeakAffix.horsemen_permit(k, x)))
	_check("permit_bool_no", not XTianqiWeakAffix.horsemen_permit(true, "guide") and not XTianqiWeakAffix.horsemen_permit(null, "guide"))
	_check("marks_all_no", H.MARK_PERMIT.values().all(func(v): return v == []))
	_check("guidable_bash", XTianqiWeakAffix.guidable({"tianqi_horseman": "bash", "scope": 1}) and not XTianqiWeakAffix.guidable({"tianqi_horseman": true, "scope": 1}))
	# 源码里拼出来的每个键都登记了
	var src := FileAccess.get_file_as_string("res://modes/xiyou/core/tianqi_horsemen.gd")
	var miss := []
	for m in RegEx.create_from_string("_skill\\(\"([a-z_]+)\"").search_all(src):
		if not H.SKILL_PERMIT.has(m.get_string(1)):
			miss.append(m.get_string(1))
	for m in RegEx.create_from_string("(?:_mark\\(f, [^)]*\\)|\\bm)\\.([a-z_]+)(?: *[+-]?=[^=])").search_all(src):
		if not H.MARK_PERMIT.has(m.get_string(1)):
			miss.append(m.get_string(1))
	_check("source_keys_registered", miss.is_empty() and H.SKILL_PERMIT.size() == 22, miss)
	# 故意漏一个键：报出来，当「否」
	XTianqiHorsemen.permit_mute = ["t858_missing"]
	H._skill("t858_missing", "x", 1, 1, 1.0, false)
	_check("missing_reported", H.permit_missing == ["t858_missing"] and not XTianqiWeakAffix.horsemen_permit("t858_missing", "guide"), H.permit_missing)
	H.permit_missing.clear()
	XTianqiWeakAffix.WEAK_HORSEMEN_PERMIT = false
	_check("permit_switch_off", not XTianqiWeakAffix.horsemen_permit("bash", "guide"))
	XTianqiWeakAffix.WEAK_HORSEMEN_PERMIT = true


func _permit_guide() -> void:
	for line in ["plague", "death", "war", "famine"]:
		for mode in ["body", "shadow"]:
			var s := _state([76, 1, 6])
			_entry(KEY, 76)
			if not XTianqiHorsemen.prepare(line, s, mode):
				continue
			var lg := XBattleLogic.new()
			lg.setup(30, s)
			for a in lg.actors:
				a.change_level(99)
				a.add_param(0, 1e12)
				a.hp = a.mhp
			_exclusive(lg.actors[0], KEY)
			var tank: XActor = lg.actors[0]
			var kn: XEnemy = lg.enemies[0]
			if line == "plague":
				var got := []
				for i in 6:
					XTianqiWeakAffix.mark_guide(lg, kn, tank, KEY)
					var logs := lg.act(kn, XTianqiHorsemen._skill("bash", "盾击", 1, 1, 1.0, false), null)
					for l in logs:
						if l.get("type") == "hit" and is_same(l.get("user"), kn):
							got.append(is_same(l.target, tank))
				_check("bash_guided_" + mode, got.size() == 6 and not got.has(false), got)
				XTianqiWeakAffix.WEAK_HORSEMEN_PERMIT = false
				got = []
				for i in 12:
					XTianqiWeakAffix.mark_guide(lg, kn, tank, KEY)
					for l in lg.act(kn, XTianqiHorsemen._skill("bash", "盾击", 1, 1, 1.0, false), null):
						if l.get("type") == "hit" and is_same(l.get("user"), kn):
							got.append(is_same(l.target, tank))
				_check("bash_off_not_guided_" + mode, got.has(false), got)
				XTianqiWeakAffix.WEAK_HORSEMEN_PERMIT = true
			for i in 6:
				if not lg.is_over():
					lg.run_turn({})
			_check("no_missing_%s_%s" % [line, mode], XTianqiHorsemen.permit_missing.is_empty(), XTianqiHorsemen.permit_missing)


# ---- F1、F2、F5、西游档 ----

func _drop_names() -> void:
	var s := _state([LINA])
	for id in [2, 22, 141, 161]:
		_check("drop_not_for_%d" % id, not XTianqiWeakAffix.can_drop_for(id, s))
	var ents: Dictionary = XTianqiWeakAffix.data().entries
	var bad := ents.values().filter(func(e): return not XTianqiWeakAffix.can_drop_for(int(e.actor), s))
	_check("drop_list_is_table", bad.is_empty() and XTianqiWeakAffix.can_drop_for(LINA, s), bad)
	_check("names", ents.w42.name == "半人马竞技场" and ents.w86.name == "太极宗师")


func _milk() -> void:
	var lg := _logic([16, 1])
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	e.boss_difficulty_boss = false
	_learn(a, [4552])
	var rec := XDB.rec("States", 732)
	_check("milk_record", int(rec.autoRemovalTiming) == 2 and int(rec.maxTurns) == 3 and not rec.has("effects") and str(rec.dot.kind) == "tianqi", [rec.autoRemovalTiming, rec.maxTurns])
	var seen := []
	for i in 8:
		e.hp = e.mhp
		XImportedBalance.set_acting(a)
		XTianqiSkills.begin_action(lg, a, XDB.rec("Skills", 4552))
		for k in 20:
			if int(e.state_turns.get(732, 0)) == 3 and int(e.state_data.get("_tq_stack_732", 0)) == mini(6, i + 1):
				break
			lg._invoke(a, XDB.rec("Skills", 4552), e)
		XTianqiSkills.end_action(lg, a, XDB.rec("Skills", 4552))
		seen.append(int(e.state_data.get("_tq_stack_732", 0)))
		if i == 1:
			e.state_turns[732] = 1
	_check("milk_cap_six", seen == [1, 2, 3, 4, 5, 6, 6, 6], seen)
	_check("milk_origin", e.state_origins.get(732) is WeakRef and is_same(e.state_origins[732].get_ref(), a))
	var v := XTianqiSkills.dot_value(a, e, rec.dot)
	_check("milk_per_layer", is_equal_approx(v, float(a.param(4)) * 0.2 * 6 * XTianqiSkills.level_scale(a)), v)
	for i in 3:
		lg._tick_states(e, 2)
	_check("milk_expires", not e.state_ids.has(732), e.state_turns)
	_check("milk_no_shared_counter", not e.state_data.has("_stackingPoison"), e.state_data.keys())


func _xiyou() -> void:
	_entry(KEY, LINA, {"skills": [FIRE], "kind": "hp", "pct": 5, "replace_mp": true, "fallback": "normal"})
	var s := XState.new_game_blank()
	s.add_actor(LINA)
	XState.current = s
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var a = lg.actors.filter(func(x): return int(x.actor_id) == LINA)
	_check("xiyou_not_tianqi", not XTianqi.active(s))
	if not a.is_empty():
		_exclusive(a[0], KEY)
		_check("xiyou_no_cost", XTianqiWeakAffix.extra_cost_of(lg, a[0], XDB.rec("Skills", FIRE)).is_empty())
		_check("xiyou_no_move", str(XTianqiWeakAffix.copy_state(lg, a[0], lg.enemies[0], TIMED, _opts()).reason) == "off")
	_check("xiyou_milk_original", int(XDB.rec("States", 732).autoRemovalTiming) == 0 and not str(XDB.rec("States", 732).get("dot", {}).get("kind", "")) == "tianqi" and XDB.rec("Skills", 4552).effects.any(func(x): return int(x.dataId) == 732))
	XTianqiWeakAffix.note_dying(lg.enemies[0])
	_check("xiyou_no_store", not lg.has_meta(XTianqiWeakAffix.META))
