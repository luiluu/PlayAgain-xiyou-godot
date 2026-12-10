extends Node
## 法宝浸染器灵接口专项（T599 J3a；设计稿 天启篇_法宝浸染_v0.5 4.3）。块名前的数字＝卡上验收号：
## 1 首领规则 2 不暴击不连锁 3 上限 4 溢噬接收侧重算 5 换下停用再上接着用 6 记账；h_ 挂点；off_ 西游档、开关关零改动；r_ 助力位。

const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const Q := preload("res://modes/xiyou/core/tianqi_qiling.gd")
var results: Array = []
var events: Array = []
var on_event: Callable = Callable()


func _ready() -> void:
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= maxf(1.0, absf(b) * 1e-9)


func _listen(event: String, logic, ctx: Dictionary) -> void:
	events.append([event, ctx])
	if on_event.is_valid():
		on_event.call(event, logic, ctx)


func _count(event: String) -> int:
	return events.filter(func(e): return e[0] == event).size()


func _weak() -> Array:
	return XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id) \
		and J.benming_row(int(id)).has("base") and not J.benming_row(int(id)).has("side") and XTianqi.horn_gifts(int(id)).gear.is_empty())


func _state(key := "jianxian") -> XState:
	var lineup := _weak().slice(0, 5)
	var s := XTianqi.start_new_game(3, key, lineup)
	XTianqi.take_pending()
	XState.current = s
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
		XTianqi.wear_left(s, int(id))
	s.map_id = 4
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = "war"
	XTianqiWarLine.progress(s)["stage"] = XTianqiWarLine.STAGE_DONE
	for id in lineup:
		var a := s.actor(id)
		a.add_param(0, 20000000.0)
		a.add_param(2, 50000.0)
		a.recover_all()
	return s


func _fight(s: XState) -> XBattleLogic:
	XTianqiQiyinDragonRun.prepare("jianxian")
	var lg := XBattleLogic.new()
	lg.setup(int(XTianqiQiyinDragonRun.fight_info().troop), s)
	lg.turn_start_logs.clear()
	return lg


func _knight(line: String, mode := "body") -> XBattleLogic:
	var s := _state()
	XTianqiHorsemen.prepare(line, s, mode)
	var lg := XBattleLogic.new()
	lg.setup(0, s)
	return lg


func _set_slots(s: XState, id: int, tier: int, keys: Array) -> void:
	var j: Dictionary = J.bound_item(s, id)[J.FIELD]
	j.tier = tier
	j.slots = [null, null, null]
	for i in keys.size():
		j.slots[i] = keys[i]


func _e(key: String, tone := "dan") -> Dictionary:
	return {"key": key, "tone": tone}


## 战斗外直接结算一段生命伤害
func _hp(lg: XBattleLogic, u, t, v: float) -> void:
	lg._action_resources = lg._new_lifecycle_resources()
	lg.execute_hp_damage(u, t, v, false)
	lg._action_resources = null


func _run() -> void:
	XMessageBox.auto = true
	XTestMode.unlock_override = "user://test_tianqi_qiling_no_unlock"
	seed(20261210)
	J.ENABLED = true
	Q.LISTENERS = [_listen]
	_boss_rules()
	_no_crit_chain()
	_cap_and_overflow()
	_swap()
	_book()
	_hooks()
	_off()
	Q.LISTENERS = []
	J.ENABLED = false
	XTestMode.unlock_override = ""
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", x.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _boss_rules() -> void:
	var lg := _fight(_state())
	var a: XActor = lg.actors[0]
	var d := XTianqiQiyinDragonRun.dragon(lg)
	_check("0_on", Q.on(lg) and Q.deployed(lg, a) and Q.entries(lg, a).size() == 1, Q.entries(lg, a))
	# 阶段锁：打到段底为止
	var floor0 := float(XTianqiQiyinDragonRun.fight(lg).floors[0])
	d.hp = floor0 + 5.0
	var r := Q.strike(lg, a, d, 1e12, {"overflow": true})
	_check("1_segment_lock", not r.is_empty() and d.hp == floor0 and not r.died, [d.hp, floor0])
	# 注视压制、×6 校正：攻击系数型＝scale_direct（对着现行函数算），无属性
	d.hp = d.mhp
	var raw := Q.raw_attack(a, 60)
	var el := Q.element_of(lg, d, Q.weapon_elements(a))
	var want := XTianqiNoX6.scale_direct(a, d, floorf(raw * float(el.rate)))
	_check("1_gaze_unit", want < raw and _near(Q.base_value(a, d, raw, float(el.rate), false), want), [raw, want])
	var k0: float = XTianqiBalance.data().combat_rules.base_damage
	var amt: float = Q.base_value(a, d, raw, 1.0, false)
	XTianqiBalance.data().combat_rules.base_damage = k0 * 0.5
	_check("1_gaze_follows", absf(Q.base_value(a, d, raw, 1.0, false) - amt * 0.5) <= 1.0, [amt])
	XTianqiBalance.data().combat_rules.base_damage = k0
	# 护盾先吸
	d.shield = 1e9
	var hp := d.hp
	Q.strike(lg, a, d, raw)
	_check("1_enemy_shield", d.hp == hp and d.shield < 1e9, [d.hp, d.shield])
	d.shield = 0.0
	# 首领自己的受击减伤状态（React）：找一个只乘系数的现成状态挂上
	var plain := floorf(Q.strike(lg, a, d, raw).hp)
	var found := 0
	for st in XDB.table("States"):
		if st is Dictionary and st.get("effects", []).any(func(e): return str(e.get("phase", "")) == "react" and str(e.get("op", "")) == "mul" and float(e.k) < 1.0 and float(e.k) > 0.0):
			d.state_ids.append(int(st.id))
			var v := float(Q.strike(lg, a, d, raw).hp)
			d.state_ids.erase(int(st.id))
			if v < plain:
				found = int(st.id)
				break
	_check("1_react_reduce", found > 0, [found, plain])
	lg.end_battle(0)
	# 生存战：骑士锁血
	var ls := _knight("war", "survival")
	var ks = XTianqiHorsemen.fight(ls).knight
	ks.hp = 10.0
	Q.strike(ls, ls.actors[0], ks, 1e12, {"overflow": true})
	_check("1_survival_lock", ks.hp == 1.0, ks.hp)
	ls.end_battle(0)
	# 混子减伤；不记「这次行动打过混子」
	var lp := _knight("plague")
	var kp = XTianqiHorsemen.fight(lp).knight
	var tm := XTianqiHorsemen.taken_mult(kp)
	var pa: XActor = lp.actors[0]
	_check("1_knight_taken", tm < 1.0 and _near(Q.base_value(pa, kp, 1e6, 1.0, true), 1e6 * tm), tm)
	Q.strike(lp, pa, kp, 1000.0)
	_check("1_no_hunzi_mark", not XTianqiHorsemen.fight(lp).get("hit_knight", {}).has(pa))
	lp.end_battle(0)


func _no_crit_chain() -> void:
	var lg := _fight(_state())
	var a: XActor = lg.actors[0]
	var d := XTianqiQiyinDragonRun.dragon(lg)
	var raw := Q.raw_attack(a, 60)
	var r := Q.strike(lg, a, d, raw)
	_check("2_no_crit", not r.critical and is_equal_approx(float(r.hp), floorf(float(r.hp))) and float(r.hp) > 0.0, r.hp)
	# 出手者确认阶段加伤、词条技能伤都不吃：挂一个「结果×k」的现成状态，数不变
	var grew := []
	for st in XDB.table("States"):
		if st is Dictionary and st.get("effects", []).any(func(e): return str(e.get("phase", "")) == "confirm" and str(e.get("op", "")) == "mul" and float(e.k) > 1.0):
			a.state_ids.append(int(st.id))
			a.param_mark_dirty()
			a.param_refresh()
			var v := Q.settle(lg, a, d, raw, {}, {"rate": 1.0, "element": 0}, Q.item())
			a.state_ids.erase(int(st.id))
			a.param_mark_dirty()
			a.param_refresh()
			grew.append(v)
			if grew.size() >= 3:
				break
	var base := Q.settle(lg, a, d, raw, {}, {"rate": 1.0, "element": 0}, Q.item())
	_check("2_no_attacker_pool", grew.size() > 0 and grew.all(func(v): return v == base), [grew, base])
	# 监听里再出手：打不出来；也不发 hit（不经 apply）
	events.clear()
	var tried := []
	on_event = func(ev, logic, _c):
		if ev in ["hit", "down"]:
			tried.append(Q.strike(logic, a, logic.enemies[0], 1e9).is_empty())
	XTianqiQiyinDragonRun.fight(lg).cut = 6  # 最后一段：没有段底锁
	d.hp = 1.0
	var r2 := Q.strike(lg, a, d, 1e9)
	on_event = Callable()
	_check("2_kill_no_chain", bool(r2.died) and _count("hit") == 0 and _count("down") == 1 and tried == [true] \
		and bool(events.filter(func(e): return e[0] == "down")[0][1].by_qiling), [r2.died, tried, _count("down")])
	lg.end_battle(0)
	# 场上还有别的活敌人时，监听里也连不出来
	var tid := 0
	for tr in XDB.table("Troops"):
		if tr is Dictionary and tr.get("members", []).size() >= 2 and tr.members.all(func(m): return not bool(m.get("hidden", false))):
			tid = int(tr.id)
			break
	lg = XBattleLogic.new()
	lg.setup(tid, _state())
	a = lg.actors[0]
	var kn = lg.enemies[0]
	var add = lg.enemies[1]
	var more := []
	on_event = func(ev, logic, _c):
		if ev == "down":
			more.append(Q.strike(logic, a, kn, 1e6, {"overflow": true}).is_empty())
	add.hp = 1.0
	kn.hp = kn.mhp
	var kh: float = kn.hp
	var r3 := Q.strike(lg, a, add, 1e6, {"overflow": true})
	on_event = Callable()
	_check("2_no_chain_live", bool(r3.get("died", false)) and more == [true] and kn.hp == kh and not Q.strike(lg, a, kn, 1e6, {"overflow": true}).is_empty(), [r3.get("died"), more, tid])
	lg.end_battle(0)
	lg = _fight(_state())
	a = lg.actors[0]
	d = XTianqiQiyinDragonRun.dragon(lg)
	XTianqiQiyinDragonRun.fight(lg).cut = 6
	d.hp = 1.0
	Q.strike(lg, a, d, 1e9)
	_check("2_striking_reset", not Q.striking and Q.strike(lg, a, d, 1e9).is_empty())
	lg.end_battle(0)


func _cap_and_overflow() -> void:
	var lg := _fight(_state())
	var a: XActor = lg.actors[0]
	var d := XTianqiQiyinDragonRun.dragon(lg)
	var none := {"rate": 1.0, "element": 0}
	var cap := Q.hit_cap(a, d, Q.main_attack(a))
	_check("3_cap_value", cap == floorf(XTianqiNoX6.scale_direct(a, d, floorf(maxf(a.atk, a.mat) * 3.0))) and cap > 0.0, cap)
	_check("3_cap_attack", Q.settle(lg, a, d, Q.raw_attack(a, 375), {}, none, Q.item()) == cap \
		and Q.settle(lg, a, d, Q.raw_attack(a, 150), {}, none, Q.item()) < cap)
	_check("3_cap_overflow", Q.settle(lg, a, d, 1e15, {"overflow": true}, none, Q.item()) == cap)
	var snap := {"atk": Q.main_attack(a) * 2.0, "elements": []}
	_check("3_cap_snapshot", _near(Q.settle(lg, a, d, 1e15, {"overflow": true, "snap": snap}, none, Q.item()), cap * 2.0))
	_set_slots(lg.state, a.actor_id, 4, [_e("suihen", "nong"), null, null])
	Q.add_bonus(lg, a, "manying", 30)
	Q.add_bonus(lg, a, "juyi", 18)
	_check("3_pool_cap50", Q.amp(lg, a, "suihen") == 375, Q.amp(lg, a, "suihen"))
	# 4 溢噬：来源侧不再乘（不过 scale_direct），接收侧乘元素有效率
	var small := floorf(cap * 0.2)
	_check("4_no_source_again", Q.base_value(a, d, small, 1.0, true) == small)
	_check("4_attack_scaled", Q.base_value(a, d, small, 1.0, false) < small)
	var prof := XTianqiElements.enemy_profile(d, lg, lg.state)
	var rates := {}
	for kind in ["weak", "resist", "immune"]:
		if not (prof[kind] as Array).is_empty():
			rates[kind] = float(Q.element_of(lg, d, [int(prof[kind][0])]).rate)
	_check("4_element_rate", rates.get("weak", 1.5) > 1.0 and rates.get("resist", 0.67) < 1.0 and rates.get("immune", 0.0) == 0.0 and rates.size() >= 2, rates)
	if rates.has("weak"):
		var sw := {"atk": Q.main_attack(a), "elements": [int(prof.weak[0])]}
		d.hp = d.mhp
		var h0 := d.hp
		Q.strike(lg, a, d, small, {"overflow": true, "snap": sw})
		_check("4_receive_recalc", _near(h0 - d.hp, floorf(small * rates.weak)), [h0 - d.hp, small, rates.weak])
	# 取值点：一次真 apply 打死，溢出＝这一下最终扣的量−打之前的血；没真倒下的不算
	XTianqiQiyinDragonRun.fight(lg).cut = 6
	events.clear()
	var sk: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	sk.id = 9999999
	sk.hitType = 0
	sk.damage = sk.damage.duplicate()
	sk.damage.merge({"type": 1, "formula": "100000000", "variance": 0, "critical": false, "elementId": 0}, true)
	Q.act_begin(lg, a, sk)
	d.hp = 7.0
	var r := lg.apply(a, sk, d)
	var hit: Array = events.filter(func(e): return e[0] == "hit" and e[1].over >= 0.0)
	Q.main_end(lg)
	Q.act_end(lg, a, sk)
	var ends: Array = events.filter(func(e): return e[0] == "action_end")
	_check("4_overflow_point", hit.size() == 1 and _near(hit[0][1].over, float(r.hp) - 7.0) and bool(hit[0][1].main) and ends.size() == 1 \
		and ends[0][1].kills.size() == 1 and _near(ends[0][1].kills[0].over, float(r.hp) - 7.0), [r.hp, hit.size(), ends.size()])
	lg.end_battle(0)
	# 段底锁住的那一下不是击杀
	var l2 := _fight(_state())
	var d2 := XTianqiQiyinDragonRun.dragon(l2)
	var f0 := float(XTianqiQiyinDragonRun.fight(l2).floors[0])
	d2.hp = f0 + 3.0
	events.clear()
	Q.act_begin(l2, l2.actors[0], sk)
	l2.apply(l2.actors[0], sk, d2)
	Q.act_end(l2, l2.actors[0], sk)
	var e2: Array = events.filter(func(e): return e[0] == "action_end")
	_check("4_lock_not_kill", e2.size() == 1 and e2[0][1].kills.is_empty() and d2.hp == f0 and events.all(func(e): return e[0] != "hit" or e[1].over < 0.0), d2.hp)
	l2.end_battle(0)


func _swap() -> void:
	var s := _state()
	var lg := _fight(s)
	var a: XActor = lg.actors[0]
	var h := s.helper()
	_set_slots(s, a.actor_id, 4, [_e("suiji"), _e("buzhu"), _e("tunyan")])
	_set_slots(s, h.actor_id, 2, [_e("canguang"), _e("buzhu")])
	_check("r_helper_not_in", h != null and not lg.actors.has(h) and Q.entries(lg, h).is_empty() and Q.left(lg, h, "x", 3) == 0 and Q.strike(lg, h, lg.enemies[0], 1e6).is_empty())
	lg.start_turn()
	_check("r_helper_no_order", not lg.current_order.has(h) and not lg.next_order.has(h))
	_check("5_spend", Q.spend(lg, a, "tunyan", 2) and Q.left(lg, a, "tunyan", 2) == 1 and Q.team_spend(lg, "dangzai", 4))
	events.clear()
	var nh := lg.tianqi_swap(a)
	_check("5_out_off", nh == h and Q.entries(lg, a).is_empty() and Q.left(lg, a, "tunyan", 2) == 0 and not Q.spend(lg, a, "tunyan", 2) and Q.amp(lg, a, "suiji") == 0 \
		and Q.strike(lg, a, lg.enemies[0], 1e6).is_empty() and _count("swap") == 1)
	_check("5_in_on", Q.entries(lg, h).size() == 2 and Q.left(lg, h, "tunyan", 2) == 2, Q.entries(lg, h))
	_check("5_team_kept", Q.team_spend(lg, "dangzai", 4) and Q.team_spend(lg, "dangzai", 4) and Q.team_spend(lg, "dangzai", 4) and not Q.team_spend(lg, "dangzai", 4))
	lg.tianqi_swap(h)
	_check("5_back_continue", lg.actors.has(a) and Q.entries(lg, a).size() == 3 and Q.left(lg, a, "tunyan", 2) == 1 and Q.entries(lg, h).is_empty(), Q.left(lg, a, "tunyan", 2))
	# 沉睡、待选空格、没到的格、脱下
	_set_slots(s, a.actor_id, 1, [_e("suiji"), _e("buzhu")])
	_check("5_sleep_slot", Q.entries(lg, a).map(func(x): return x.key) == ["suiji"])
	lg.end_battle(0)
	_check("5_cleared", not lg.has_meta(Q.META) and Q.current() == null)
	var it: Dictionary = J.bound_item(s, a.actor_id)
	a.equips[a.equips.find(it)] = {}
	s.gear.append(it)
	var l2 := _fight(s)
	_check("5_not_worn", Q.entries(l2, a).is_empty())
	l2.end_battle(0)


func _book() -> void:
	var lg := _fight(_state())
	var a: XActor = lg.actors[0]
	var d := XTianqiQiyinDragonRun.dragon(lg)
	var rec := XDamageRecord.new()
	rec.slots = lg.state.battle_slots.duplicate()
	rec.values = [0.0, 0.0, 0.0, 0.0, 0.0]
	var r := Q.strike(lg, a, d, Q.raw_attack(a, 200), {"key": "suihen"})
	var r2 := Q.strike(lg, a, d, Q.raw_attack(a, 100))
	rec.record(r.user, r.target, float(r.record_hp))
	_check("6_detail_source", r.type == "hit" and r.qiling.name == "器灵" and r.qiling.key == "suihen" and r.skill.name == "器灵" and rec.values[rec.slots.find(a.actor_id)] == floorf(float(r.record_hp)) and float(r.record_hp) > 0.0, r.record_hp)
	_check("6_views", r.views.has(d) and r.views.has(a) and not r.popupQueue.is_empty())
	var hit := lg.apply(a, a.attack_skill(), d)
	var b: Dictionary = Q.report(lg)[a.actor_id]
	var q := float(r.record_hp) + float(r2.record_hp)
	_check("6_book", b.qiling == q and b.hits == 2 and b.own == float(hit.record_hp) and is_equal_approx(b.share, q / (q + float(hit.record_hp))), b)
	rec.free()
	lg.end_battle(0)
	_check("6_last_report", float(Q.last_report[a.actor_id].qiling) == q)


func _hooks() -> void:
	var s := _state()
	events.clear()
	var lg := _fight(s)
	_check("h_start", _count("start") == 1)
	lg.start_turn()
	_check("h_turn_start", _count("turn_start") == 1)
	# 自然回合：插在前面的再动不算；自己按顺序那次算；同一回合再动也不算
	var a: XActor = lg.actors[0]
	var guard: Dictionary = XDB.rec("Skills", 2)
	lg.current_order.erase(a)
	lg.current_order.append(a)
	Q._unit(lg, a).due = 1
	lg.current_order.push_front(a)
	events.clear()
	lg.act(lg.next_subject(), guard, null)
	var n1 := _count("natural")
	while lg.current_order.has(a):
		lg.current_order = [a]
		lg.act(lg.next_subject(), guard, null)
	var n2 := _count("natural")
	lg.current_order.push_front(a)
	lg.act(lg.next_subject(), guard, null)
	_check("h_natural", n1 == 0 and n2 == 1 and _count("natural") == 1 and Q.natural_no(lg, a) == 1 and _count("action_end") == 3, [n1, n2, _count("natural"), _count("action_end")])
	_check("h_spend_turn", Q.spend_turn(lg, a, "suihen") and not Q.spend_turn(lg, a, "suihen"))
	_check("h_frames_clean", Q._store(lg).frames.is_empty())
	events.clear()
	lg.end_turn()
	_check("h_turn_end", _count("turn_end") == 1)
	# 受击：殉印替伤 → 挡灾 → 免死
	var t: XActor = lg.actors[1]
	var g: XActor = lg.actors[2]
	var e = lg.enemies[0]
	for x in lg.actors:
		x.hp = x.mhp
	t.hp = floorf(t.mhp * 0.5)
	XTianqiQiyinEffects._store(lg).fx[g] = {"guard_lowest_ally": {"share_pct": 50}}
	XTianqiQiyinEffects._store(lg).fx[t] = {"cheat_death": {"per_battle": 1, "turns": 1, "hp": 1}}
	events.clear()
	on_event = func(ev, _l, c):
		if ev == "incoming":
			c.value = floorf(c.value * 0.5)
	var v := floorf(t.mhp * 1.4)  # 殉印后 70% ≥ 剩余 50%（免死排前面就会触发），挡灾后 35% 打不死
	var fxon := XTianqiQiyinEffects._active(lg)
	_hp(lg, e, t, v)
	on_event = Callable()
	var inc: Array = events.filter(func(x): return x[0] == "incoming" and x[1].t == t)
	# 监听拿到的 ctx 同一份字典已经改过：v ×50%（殉印）×50%（挡灾）
	_check("h_incoming_order", fxon and inc.size() == 1 and _near(inc[0][1].value, floorf((v - floorf(v * 0.5)) * 0.5)) and t.is_alive() \
		and int(XTianqiQiyinEffects._unit(lg, t).cheat_used) == 0, [fxon, inc.size(), v, t.hp])
	t.hp = floorf(t.mhp * 0.5)
	t.state_ids.erase(1)
	XTianqiQiyinEffects._store(lg).fx[g] = {}
	_hp(lg, e, t, t.mhp * 3.0)
	_check("h_cheat_after", t.hp == 1.0 and int(XTianqiQiyinEffects._unit(lg, t).cheat_used) == 1, t.hp)
	# 状态附加：吞掉就不挂；自己抗住的不问
	var bad := 0
	for st in XDB.table("States"):
		if st is Dictionary and int(st.get("id", 0)) > 10 and int(st.get("restriction", 0)) == 0 and not bool(st.get("removeByRestriction", false)) and st.get("effects", []).is_empty() and str(st.get("note", "")) == "":
			bad = int(st.id)
			break
	var swallow := [true]
	on_event = func(ev, _l, c):
		if ev in ["state", "debuff"]:
			c.swallow = swallow[0]
	events.clear()
	lg._state_add(t, bad)
	var eaten: bool = not t.state_ids.has(bad) and _count("state") == 1
	swallow[0] = false
	lg._state_add(t, bad)
	_check("h_state_swallow", bad > 0 and eaten and t.state_ids.has(bad), [bad, eaten])
	events.clear()
	lg._state_add(lg.enemies[0], bad)
	lg._state_add(s.helper(), bad)
	_check("h_state_only_deployed", _count("state") == 0)
	swallow[0] = true
	var lv: int = t.buffs[2]
	var tries := 0
	events.clear()
	while _count("debuff") == 0 and tries < 60:
		lg.add_debuff_effect(e, t, 2, 3)
		tries += 1
	_check("h_debuff_swallow", _count("debuff") == 1 and t.buffs[2] == lv, [tries, t.buffs[2], lv])
	on_event = Callable()
	# 倒下：一次倒下发一次，复活再倒再发
	events.clear()
	t.hp = 0.0
	lg._die(t)
	lg._die(t)
	var d1 := _count("down")
	lg._state_remove(t, 1)
	t.hp = 10.0
	lg._die(t)
	_check("h_down", d1 == 1 and _count("down") >= 1, [d1, _count("down")])
	lg.end_battle(1)
	_check("h_finish", _count("finish") == 1)


func _off() -> void:
	# 开关关：天启篇不建、不发
	J.ENABLED = false
	events.clear()
	var lg := _fight(_state())
	lg.start_turn()
	lg.apply(lg.actors[0], lg.actors[0].attack_skill(), lg.enemies[0])
	lg._state_add(lg.actors[0], 11)
	lg.end_turn()
	_check("off_switch", not lg.has_meta(Q.META) and events.is_empty() and Q.strike(lg, lg.actors[0], lg.enemies[0], 1e6).is_empty(), events.size())
	lg.end_battle(0)
	# 西游档：开关开着也不建、不发
	J.ENABLED = true
	var s := XState.new_game_blank()
	XState.current = s
	for id in _weak().slice(0, 4):
		s.add_actor(int(id))
	var lx := XBattleLogic.new()
	lx.setup(1, s)
	lx.start_turn()
	if not lx.enemies.is_empty():
		lx.act(lx.actors[0], lx.actors[0].attack_skill(), lx.enemies[0])
	lx.end_turn()
	_check("off_xiyou", not lx.has_meta(Q.META) and events.is_empty() and not XTianqi.active(s) and not lx.enemies.is_empty(), [events.size(), lx.enemies.size()])
	lx.end_battle(0)
	# 没有监听：接口开着，同一场同一串随机，结果跟关着一样
	var out := []
	for flag in [false, true]:
		J.ENABLED = true
		var st := _state()
		J.ENABLED = flag
		Q.LISTENERS = []
		var l := _fight(st)
		l.use_seed("0123012301230123") if l.has_method("use_seed") else null
		l.start_turn()
		out.append([l.actors.map(func(x): return [x.mhp, x.atk, x.mat]), l.enemies.map(func(x): return x.mhp)])
		l.end_battle(0)
	Q.LISTENERS = [_listen]
	J.ENABLED = true
	_check("off_same_shape", out[0][1] == out[1][1], out)
