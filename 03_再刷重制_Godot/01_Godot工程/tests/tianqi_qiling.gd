extends Node
## 法宝浸染器灵接口专项（T599 J3a；设计稿 天启篇_法宝浸染_v0.5 4.3）。块名前的数字＝卡上验收号：
## 1 首领规则 2 不暴击不连锁 3 上限 4 溢噬接收侧重算 5 换下停用再上接着用 6 记账；h_ 挂点；off_ 西游档、开关关零改动；r_ 助力位。

const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const Q := preload("res://modes/xiyou/core/tianqi_qiling.gd")
var results: Array = []
var events: Array = []
var on_event: Callable = Callable()


class QuietBattle extends XBattleScene:
	func _main() -> void:
		pass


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
	_r1_cap()
	_r1_delayed()
	_r1_revive()
	_r1_logs()
	await _r1_scene()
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
	var pass_q := XTianqiResist.mech_rate(lg, a, d, "qiling:attack")  # T889（D511）：按攻击算的器灵伤害过一次抗性
	var want := XTianqiNoX6.scale_direct(a, d, floorf(raw * float(el.rate))) * pass_q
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
	_check("3_cap_attack", Q.settle(lg, a, d, Q.raw_attack(a, 375) / XTianqiResist.mech_rate(lg, a, d, "qiling:attack"), {}, none, Q.item()) == cap \
		and Q.settle(lg, a, d, Q.raw_attack(a, 150), {}, none, Q.item()) < cap)
	_check("3_cap_overflow", Q.settle(lg, a, d, 1e15, {"overflow": true}, none, Q.item()) == cap)
	var caps := {"suiji": 320, "suihen": 650, "yishi": 300, "canguang": 300}
	for key in caps:
		var expected := floorf(XTianqiNoX6.scale_direct(a, d, floorf(Q.main_attack(a) * int(caps[key]) / 100.0)))
		_check("3_cap_" + key, Q.settle(lg, a, d, 1e15, {"key": key}, none, Q.item()) == expected)
	var snap := {"atk": Q.main_attack(a) * 2.0, "elements": []}
	_check("3_cap_snapshot", _near(Q.settle(lg, a, d, 1e15, {"overflow": true, "snap": snap}, none, Q.item()), cap * 2.0))
	_set_slots(lg.state, a.actor_id, 4, [_e("suihen", "nong"), null, null])
	Q.add_bonus(lg, a, "manying", 30)
	Q.add_bonus(lg, a, "juyi", 18)
	_check("3_pool_cap50", Q.amp(lg, a, "suihen") == floori(J.base_amp("suihen", 4) * 1.5), Q.amp(lg, a, "suihen"))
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
	XTianqiBreaker.act_begin(lg, a, sk)
	lg._direct_target = d  # 主动那一招正打着它（T773 直接命中标记，T600 起 main 也认）
	d.hp = 7.0
	var r := lg.apply(a, sk, d)
	lg._direct_target = null
	XTianqiBreaker.act_end(lg)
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
	t.hp = 0.0
	lg._die(t)
	_check("h_down", d1 == 1 and _count("down") == 2 and t.is_dead(), [d1, _count("down")])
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


# ---- T599 R1（小o 核 P2-1～P2-3） ----

## 普通敌群：几个敌人，血量加高、回满
func _mob() -> XBattleLogic:
	var lg := XBattleLogic.new()
	lg.setup(2, _state())
	lg.turn_start_logs.clear()
	for e in lg.enemies:
		_fat(e)
		e.shield = 0.0
	return lg


func _fat(e: XEnemy) -> void:
	var p: Array = e.data().params.duplicate()
	p[0] = float(p[0]) + 1e9
	e.zq_ref = {"p": p, "k": 1}
	e.param_mark_dirty()
	e.param_refresh()
	e.recover_all()


func _snap(a: XActor) -> Dictionary:
	return {"atk": Q.main_attack(a), "elements": []}


## 单下上限对真扣血生效：加伤场地照乘，乘完不过上限；阶段锁、护盾照旧
func _r1_cap() -> void:
	var lg := _mob()
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var cap := Q.hit_cap(a, e, Q.main_attack(a))
	var fields := {
		"magic_tower": {"rule": "magic_tower", "gems": {"atk": 0.5}},
		"sacrifice": {"rule": "sacrifice", "side_bonus": "actor"},
		"war_cry": {"rule": "war_cry"},
	}
	for key in fields:
		lg.set_meta(XTianqiQiyinRule.META, fields[key])
		if key == "war_cry":
			lg.enemies[1].hp = 0.0
			lg.enemies[1].add_state(1)
		_cap_case("3r_cap_" + key, lg, a, e, cap)
		lg.remove_meta(XTianqiQiyinRule.META)
	# 交锋（战争线异化）
	lg.turn = 20
	lg.set_meta(XTianqiWarAlien.META, {"units": {e: {"kind": "x", "idx": 0}}, "hit": {}, "queue": [], "sparks": 0})
	_check("3r_clash_up", XTianqiWarAlien.clash_mult(lg) > 1.0, XTianqiWarAlien.clash_mult(lg))
	_cap_case("3r_cap_clash", lg, a, e, cap)
	# 几种叠在一起，外加护盾：先吃盾，穿过去的不过上限
	lg.set_meta(XTianqiQiyinRule.META, fields.magic_tower)
	e.hp = e.mhp
	e.shield = floorf(cap * 0.25)
	var h := e.hp
	Q.strike(lg, a, e, 1e15, {"overflow": true, "snap": _snap(a)})
	_check("3r_cap_shield", e.shield == 0.0 and h - e.hp > 0.0 and h - e.hp <= cap - floorf(cap * 0.25), [h - e.hp, cap])
	e.shield = cap * 10.0
	h = e.hp
	Q.strike(lg, a, e, 1e15, {"overflow": true, "snap": _snap(a)})
	_check("3r_cap_shield_full", e.hp == h and cap * 10.0 - e.shield == cap, [cap * 10.0 - e.shield, cap])
	e.shield = 0.0
	# 别的伤害不受这个上限管（场地照乘）
	h = e.hp
	_hp(lg, a, e, cap * 2.0)
	_check("3r_cap_only_qiling", h - e.hp > cap * 2.0, [h - e.hp, cap])
	lg.remove_meta(XTianqiQiyinRule.META)
	lg.remove_meta(XTianqiWarAlien.META)
	lg.end_battle(0)
	# 阶段锁：段底比上限近时停在段底，比上限远时最多扣上限
	var ld := _fight(_state())
	a = ld.actors[0]
	var d := XTianqiQiyinDragonRun.dragon(ld)
	ld.set_meta(XTianqiQiyinRule.META, fields.magic_tower)
	var f0 := float(XTianqiQiyinDragonRun.fight(ld).floors[0])
	cap = Q.hit_cap(a, d, Q.main_attack(a))
	d.hp = f0 + floorf(cap * 0.5)
	var r := Q.strike(ld, a, d, 1e15, {"overflow": true, "snap": _snap(a)})
	_check("3r_cap_lock_near", d.hp == f0 and not r.died, [d.hp, f0])
	d.hp = f0 + cap * 3.0
	r = Q.strike(ld, a, d, 1e15, {"overflow": true, "snap": _snap(a)})
	_check("3r_cap_lock_far", d.hp == f0 + cap * 2.0, [d.hp - f0, cap])
	ld.remove_meta(XTianqiQiyinRule.META)
	ld.end_battle(0)


## 一块场地：非溢出器灵（随击等）低于上限时场地照乘（实际扣血 > settle 净值）；溢出型器灵（溢噬，T1005）不二次乘场地（实际扣血 == raw）；两者封顶的一下真扣都＝上限，命中记录、记账同数
func _cap_case(name: String, lg: XBattleLogic, a: XActor, e: XEnemy, cap: float) -> void:
	e.hp = e.mhp
	var raw := floorf(cap * 0.2)
	var snap := _snap(a)
	var el := Q.element_of(lg, e, snap.elements)
	var base_plain := Q.settle(lg, a, e, raw, {"snap": snap}, el, Q.item(int(el.element)))
	var h := e.hp
	Q.strike(lg, a, e, raw, {"snap": snap})
	var up_plain := h - e.hp
	e.hp = e.mhp
	h = e.hp
	Q.strike(lg, a, e, raw, {"overflow": true, "snap": snap})
	var up_over := h - e.hp
	var book0 := float(Q.report(lg)[a.actor_id].qiling)
	h = e.hp
	var r := Q.strike(lg, a, e, 1e15, {"overflow": true, "snap": snap})
	var book1 := float(Q.report(lg)[a.actor_id].qiling)
	h = e.hp
	var r_plain := Q.strike(lg, a, e, 1e15, {"snap": snap})
	_check(name, base_plain > 0.0 and up_plain > base_plain and absf(up_over - raw) <= 1.0 and float(r.hp) == cap and float(r.record_hp) == cap and book1 - book0 == cap and h - e.hp == cap and float(r_plain.hp) == cap, [raw, base_plain, up_plain, up_over, r.hp, r_plain.hp, cap])


## 真行动用的序列招：库里带 IMMORTAL 的单体序列招，改成必中、小伤害
func _seq_skill(scope := 1) -> Dictionary:
	for rec in XDB.table("Skills"):
		if rec is Dictionary and XActionSequence.has_sequence(rec) and int(rec.get("scope", 0)) == scope and int(rec.get("id", 0)) > 2 \
				and int(rec.get("damage", {}).get("type", 0)) == 1 and rec.yepSeq.get("finish", []).any(func(c): return str(c[0]).to_upper() == "IMMORTAL"):
			var c: Dictionary = rec.duplicate(true)
			c.merge({"mpCost": 0, "tpCost": 0, "hitType": 0, "effects": []}, true)
			c.damage.merge({"formula": "10", "variance": 0, "critical": false, "elementId": 0}, true)
			return c
	return {}


func _text(tag: String) -> Dictionary:
	return {"type": "battle_text", "text": "器灵测试·" + tag}


func _at(logs: Array, tag: String) -> int:
	for i in logs.size():
		if logs[i] is Dictionary and str(logs[i].get("text", "")) == "器灵测试·" + tag:
			return i
	return -1


func _type_at(logs: Array, type: String, from := 0) -> int:
	for i in range(from, logs.size()):
		if str(logs[i].get("type", "")) == type:
			return i
	return -1


## 序列招里目标挂着 IMMORTAL：器灵打到 0 血先不倒，序列收尾才倒下
func _r1_delayed() -> void:
	for rescue in ["", "hp", "normal"]:
		var lg := _mob()
		var a: XActor = lg.actors[0]
		var e: XEnemy = lg.enemies[0]
		var other: XEnemy = lg.enemies[1]
		var seen := {"immortal": false, "alive0": false, "chain": [], "struck": false}
		on_event = func(ev, l, c):
			if ev == "hit" and not seen.struck and is_same(c.t, e):
				seen.struck = true
				seen.immortal = e.immortal
				e.hp = 1.0
				c.logs.append(Q.strike(l, a, e, 1e15, {"overflow": true, "key": "suihen", "snap": _snap(a)}))
				seen.alive0 = e.hp == 0.0 and e.is_alive()
				if rescue != "":
					e.hp = 50.0  # 救回
					if rescue == "hp":
						e.hp = 0.0  # 之后被别的扣到 0：不再算器灵的
			elif ev == "down" and is_same(c.b, e):
				c.logs.append(_text("down"))
				seen.chain.append(Q.strike(l, a, other, 1e15, {"overflow": true, "snap": _snap(a)}).is_empty())
		events.clear()
		var oh := other.hp
		var logs := lg.act(a, _seq_skill(), e)
		on_event = Callable()
		var downs: Array = events.filter(func(x): return x[0] == "down" and is_same(x[1].b, e))
		var kills := int(Q.report(lg)[a.actor_id].kills)
		var name: String = "2r_delayed" + ("_" + rescue if rescue != "" else "")
		match rescue:
			"":
				_check(name, seen.immortal and seen.alive0 and e.is_dead() and downs.size() == 1 and bool(downs[0][1].by_qiling) and is_same(downs[0][1].by.a, a) \
					and downs[0][1].by.key == "suihen" and kills == 1 and seen.chain == [true] and other.hp == oh, [seen, downs.size(), kills])
				var ci := _type_at(logs, "collapse")
				_check(name + "_log", ci >= 0 and _at(logs, "down") == ci + 1 and _at(logs, "down") < _type_at(logs, "seq_end"), [ci, _at(logs, "down")])
			"hp":
				_check(name, seen.alive0 and e.is_dead() and downs.size() == 1 and not bool(downs[0][1].by_qiling) and downs[0][1].by.is_empty() and kills == 0 and seen.chain == [false] and other.hp < oh, [seen, downs.size(), kills])
			"normal":
				_check(name, seen.alive0 and not e.is_dead() and downs.is_empty() and kills == 0, [seen, downs.size()])
				# 救回没倒：下一次行动被普通招打倒，仍不算器灵的
				on_event = Callable()
				events.clear()
				e.hp = 1.0
				lg.act(a, _seq_skill(), e)
				downs = events.filter(func(x): return x[0] == "down" and is_same(x[1].b, e))
				_check(name + "_later", e.is_dead() and downs.size() == 1 and not bool(downs[0][1].by_qiling) and int(Q.report(lg)[a.actor_id].kills) == 0, downs.size())
				var ends: Array = events.filter(func(x): return x[0] == "action_end")
				_check(name + "_kill_list", ends.size() == 1 and ends[0][1].kills.size() == 1 and is_same(ends[0][1].kills[0].t, e))
		lg.end_battle(0)


## 每条命发一次：复活之后再被器灵打倒另算；没走 _die 的倒下在交界补发
func _r1_revive() -> void:
	var lg := _mob()
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var opt := {"overflow": true, "snap": _snap(a)}
	events.clear()
	e.hp = 1.0
	var r1 := Q.strike(lg, a, e, 1e15, opt)
	lg._die(e)
	lg._state_remove(e, 1)
	e.hp = e.mhp
	var alive := e.is_alive()
	e.hp = 1.0
	var r2 := Q.strike(lg, a, e, 1e15, opt)
	var downs: Array = events.filter(func(x): return x[0] == "down")
	_check("2r_revive_twice", alive and bool(r1.died) and bool(r2.died) and downs.size() == 2 and downs.all(func(x): return bool(x[1].by_qiling)) \
		and int(Q.report(lg)[a.actor_id].kills) == 2, [downs.size(), alive])
	# 直接扣血倒下（不走 _die）：行动收尾补发一次
	var e1: XEnemy = lg.enemies[1]
	events.clear()
	lg.gain_hp(e1, -e1.mhp * 2.0)
	var before := _count("down")
	lg.act(a, XDB.rec("Skills", 2), a)
	lg.act(a, XDB.rec("Skills", 2), a)
	downs = events.filter(func(x): return x[0] == "down" and is_same(x[1].b, e1))
	_check("2r_down_sweep", e1.is_dead() and before == 0 and downs.size() == 1 and not bool(downs[0][1].by_qiling), [before, downs.size()])
	lg.end_battle(0)


## 监听追加的记录都进 act()／start_turn()／end_turn()／换人的战报，位置对
func _r1_logs() -> void:
	# 我方行动：随击记录紧跟在触发它的命中后面
	var lg := _mob()
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var box := {"r": null, "hp": 0.0, "main": null}
	on_event = func(ev, l, c):
		match ev:
			"hit":
				if box.r == null:
					box.main = c.r
					box.hp = e.hp
					box.r = Q.strike(l, a, e, Q.raw_attack(a, 100), {"key": "suiji", "snap": _snap(a)})
					c.logs.append(box.r)
					c.logs.append(_text("hit"))
			"natural", "action_end", "turn_start", "turn_end":
				c.logs.append(_text(ev))
	for stream in [false, true]:
		box.r = null
		var logs: Array
		var bad := 0
		if stream:
			var st := XBattleStream.start(lg, a, _seq_skill(), e)
			st.finish()
			logs = st.out
			bad = st.mismatches
		else:
			logs = lg.act(a, _seq_skill(), e)
		var mi := -1
		for i in logs.size():
			if is_same(logs[i], box.main):
				mi = i
		var tag := "_stream" if stream else ""
		_check("7_hit_in_act" + tag, mi >= 0 and mi + 1 < logs.size() and is_same(logs[mi + 1], box.r) and _at(logs, "hit") == mi + 2 and mi + 2 < _type_at(logs, "seq_end", mi) and bad == 0, [mi, _at(logs, "hit"), bad])
		if mi < 0 or mi + 1 >= logs.size() or not logs[mi + 1].has("views"):
			_check("7_hit_found" + tag, false, [mi, box.r == null, logs.map(func(x): return str(x.get("type")) + str(x.get("name", "")))])
			continue
		_check("7_hit_views" + tag, float(logs[mi].views[e].hp) == float(box.hp) and float(logs[mi + 1].views[e].hp) == float(box.hp) - float(box.r.record_hp), [logs[mi].views[e].hp, box.hp])
		_check("7_action_end_in_act" + tag, _at(logs, "action_end") > mi)
	lg.start_turn()
	_check("7_turn_start", _at(lg.take_turn_start_logs(), "turn_start") >= 0)
	_check("7_turn_end", _at(lg.end_turn(), "turn_end") >= 0)
	# 普通招（没有序列）、器灵直接打倒：随击 → 倒下的记录跟在随击后面
	e.hp = e.mhp
	box.r = null
	on_event = func(ev, l, c):
		if ev == "hit" and box.r == null:
			box.main = c.r
			e.hp = 1.0
			box.r = Q.strike(l, a, e, 1e15, {"overflow": true, "snap": _snap(a)})
			c.logs.append(box.r)
			c.logs.append(_text("after"))
		elif ev == "down":
			c.logs.append(_text("down"))
	var plain := _seq_skill()
	plain.erase("yepSeq")
	plain.repeats = 1
	var pl := lg.act(a, plain, e)
	var pi := -1
	for i in pl.size():
		if is_same(pl[i], box.main):
			pi = i
	_check("7_down_after_strike", pi >= 0 and is_same(pl[pi + 1], box.r) and bool(box.r.died) and _at(pl, "down") == pi + 2 and _at(pl, "after") == pi + 3, [pi, _at(pl, "down")])
	# 敌人打反击：反击的画面配对拆开
	var dummy := [{"type": "hit"}, {"type": "counter", "after_hit": true}, {"type": "hit"}]
	Q._deliver(lg, [_text("x")], dummy[0])
	Q._splice(lg, dummy, 0)
	_check("7_counter_split", dummy.size() == 4 and _at(dummy, "x") == 1 and dummy[2].after_hit == false)
	lg.end_battle(0)
	# 敌人行动：受击、状态、能力减益
	lg = _mob()
	var t: XActor = lg.actors[1]
	e = lg.enemies[0]
	var seen := []
	on_event = func(ev, _l, c):
		if ev in ["incoming", "state", "debuff"] and is_same(c.get("t", c.get("b")), t) and not seen.has(ev):
			seen.append(ev)
			c.logs.append(_text(ev))
	var bad_state := 0
	for st in XDB.table("States"):
		if st is Dictionary and int(st.get("id", 0)) > 10 and int(st.get("restriction", 0)) == 0 and st.get("effects", []).is_empty() and str(st.get("note", "")) == "":
			bad_state = int(st.id)
			break
	var sk: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	sk.erase("yepSeq")
	sk.merge({"hitType": 0, "repeats": 1, "effects": [{"code": 21, "dataId": bad_state, "value1": 1000.0, "value2": 0.0}, {"code": 32, "dataId": 2, "value1": 3.0, "value2": 0.0}]}, true)
	sk.damage = sk.damage.duplicate()
	sk.damage.merge({"type": 1, "formula": "500", "variance": 0, "critical": false, "elementId": 0}, true)
	var el: Array = []
	for i in 30:
		if seen.size() >= 3:
			break
		seen.clear()
		t.state_ids.erase(bad_state)
		el = lg.act(e, sk, t)
	var hi := -1
	for i in el.size():
		if str(el[i].get("type", "")) == "hit" and is_same(el[i].get("target"), t):
			hi = i
			break
	_check("7_enemy_side", seen == ["incoming", "state", "debuff"] and hi >= 0 and _at(el, "incoming") == hi + 1 and _at(el, "state") == hi + 2 and _at(el, "debuff") == hi + 3, [seen, hi, _at(el, "incoming"), _at(el, "state"), _at(el, "debuff")])
	# 换人：排在换人之后，另外取
	on_event = func(ev, _l, c):
		if ev == "swap":
			c.logs.append(_text("swap"))
	a = lg.actors[0]
	lg.tianqi_swap(a)
	var pre := lg.take_swap_logs()
	var sl := Q.take_swap(lg)
	_check("7_swap_manual", _at(pre, "swap") < 0 and _at(sl, "swap") == 0 and bool(sl[0].after_swap) and Q.take_swap(lg).is_empty(), sl)
	# 发作强制换人：在 act() 返回的战报里、tianqi_swap 那条之后
	var rs := XTianqiBrand.REAL_SWAP
	XTianqiBrand.REAL_SWAP = true
	if not lg.has_meta(XTianqiBrand.META):
		lg.set_meta(XTianqiBrand.META, {})
	var fc: Dictionary = XTianqiBrand.fight(lg)
	var u: XActor = lg.actors[0]
	fc["swap_due"] = {"actor": u, "kind": "swap"}
	var ul := lg.act(u, XDB.rec("Skills", 2), u)
	_check("7_swap_in_act", _type_at(ul, "tianqi_swap") >= 0 and _at(ul, "swap") == _type_at(ul, "tianqi_swap") + 1, [_type_at(ul, "tianqi_swap"), _at(ul, "swap")])
	XTianqiBrand.REAL_SWAP = rs
	on_event = Callable()
	_check("7_nothing_left", Q._store(lg).pending.is_empty() and int(Q._store(lg).invoke) == 0)
	lg.end_battle(0)


## 真战斗画面播 act() 的战报：随击弹字、进伤害统计，「器灵」单列一笔；倒下的记录在序列里也播
func _r1_scene() -> void:
	XConfig.path_override = "user://test_tianqi_qiling_options.json"
	XConfig.set_flag("CombatDamageShow", true)
	var s := _state()
	var scene := QuietBattle.new()
	scene.setup(2, true, false, {})
	add_child(scene)
	await get_tree().physics_frame
	if scene.record == null:
		scene.record = XDamageRecord.new()
		scene.record.setup(s.battle_slots, 4)
		scene.add_child(scene.record)
	var lg: XBattleLogic = scene.logic
	for x in lg.enemies:
		_fat(x)
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var box := {"n": 0.0, "main": 0.0, "done": false, "shown": []}
	on_event = func(ev, l, c):
		if ev == "hit" and not box.done:
			box.done = true
			var r := Q.strike(l, a, e, Q.raw_attack(a, 100), {"key": "suiji", "snap": _snap(a)})
			box.n = float(r.record_hp)
			c.logs.append(r)
			c.logs.append(_text("scene"))
	var logs := lg.act(a, _seq_skill(), e)
	on_event = Callable()
	var total := 0.0
	for l in logs:
		if str(l.get("type", "")) == "hit" and is_same(l.target, e):
			total += floorf(maxf(0.0, float(l.record_hp)))
	await scene._play(logs)
	var rec := scene.record
	var i := rec.slots.find(a.actor_id)
	_check("7_scene_stats", box.n > 0.0 and float(rec.sources.get("器灵", {}).get(a.actor_id, 0.0)) == box.n and rec.values[i] == total and total > box.n, [box.n, rec.sources, rec.values, total])
	lg.end_battle(0)
	scene.queue_free()
	await get_tree().physics_frame
	XConfig.path_override = ""
