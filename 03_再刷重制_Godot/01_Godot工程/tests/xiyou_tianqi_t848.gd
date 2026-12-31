extends Node
## T848：小明（99 号）九派改写。
## 一、学习路径：公共事件 1551～1556 解锁、1560 读记忆，逐派逐段走一遍（只留选中的那一派、换派、混搭、阶数不够的提示），别的奖励照给；
## 二、学到的都是改写版（旧档已学到的老招读档后也是），属性锁不再加属性；
## 三、实战：蜀山连放、佛门涅槃（带／不带法宝）、复活与免死、8037／8044 有伤害、斧头反击、开场状态、每派六招都放得出来；
## 四、西游档零改动：改到的技能、状态、装备记录原样。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const EC := preload("res://tests/xiyou_event_compare.gd")
const Table := "res://modes/xiyou/tianqi_data/skill_rework.json"
const NAMES := ["佛门", "蜀山", "绿帽", "唐门", "斧头", "玄心", "混元", "圣光", "龙虎"]
const ID := 99

var results: Array = []
var host


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _run() -> void:
	GameApp.fast_headless_frames()
	var kit := Kit.new("xiyou_tianqi_t848")
	seed(848)
	host = EC.EventHost.new()
	add_child(host)
	await _unlock()
	await _memory()
	_old_save()
	_records()
	_locks()
	_battle()
	_review1()
	_xiyou()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _state(tianqi := true, level := 81) -> XState:
	var s := XState.new_game(XTianqi.legacy_of("lianyu"), ID, [])
	if tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "lianyu", "lineup": [ID]}
	s.set_variable(20, 36)
	s.actor_max_level = 81
	XState._become_current(s)
	if not s.party.has(ID):
		XTianqi._joining = true
		s.add_actor(ID)
		XTianqi._joining = false
	for i in 5:
		s.set_battle_slot(i, ID if i == 0 else 0)
	s.actor(ID).change_level_mv(level)
	return s


func _event(ce: int, answers: Array) -> Array:
	host.trace = []
	host.seen = {}
	host.answers = answers.duplicate()
	MVInterpreter.max_steps = 20000
	MVInterpreter.steps = 0
	MVInterpreter.aborted = false
	await MVInterpreter.new(host, XState.current.map_id, 0, XDB.rec("CommonEvents", ce).get("list", []).duplicate(true)).run()
	return host.trace


func _has(id: int) -> bool:
	return XState.current.actor(ID).skill_ids.has(id)


func _said(text: String) -> bool:
	return host.trace.any(func(e): return str(e.get("text", "")).contains(text) or str(e.get("lines", "")).contains(text))


# ---- 一、学习路径 ----

func _unlock() -> void:
	var s := _state()
	var a := s.actor(ID)
	_check("start.menu", _has(8082) and _has(8061), a.skill_ids)
	await _event(1560, [0])
	_check("gate.need_second", _said("需要先解开二阶基因锁") and not range(8011, 8020).any(_has), host.trace)
	await _event(1551, [0])
	_check("lock1", _has(8071) and _has(8067) and not _has(8061) and s.variable(1178) == 1 and s.switch(2283), [a.skill_ids, s.variable(1178)])
	await _event(1558, [])
	_check("cure1", not _has(8067))
	await _event(1552, [0])
	_check("lock2", _has(8073) and _has(8068) and s.variable(1178) == 2 and s.switch(2284))
	await _event(1559, [])
	_check("cure2", not _has(8068))
	await _event(1553, [0])
	_check("lock3", _has(8074) and _has(8069) and s.variable(1178) == 3 and s.switch(2285))
	a.forget_skill(8069)
	await _event(1554, [0])
	_check("lock4", _has(8075) and s.variable(1178) == 4 and host.trace.any(func(e): return e.t == "battle" and e.troop == 823), host.trace)
	await _event(1555, [0])
	await _event(1556, [0])
	_check("lock6", _has(8076) and _has(8077) and s.variable(1178) == 6 and host.trace.any(func(e): return e.t == "battle" and e.troop == 824), host.trace)


func _memory() -> void:
	var s := XState.current
	var a := s.actor(ID)
	for g in 9:
		for t in 5:
			await _event(1560, [t, g])
			var row := range(8011 + t * 10, 8020 + t * 10).filter(_has)
			_check("read.%s.%d" % [NAMES[g], t + 2], row == [8011 + t * 10 + g] and not _has(8073 + t) and _has(8001 + g), [row, host.trace])
			_check("read.rework.%s.%d" % [NAMES[g], t + 2], XTianqiSkills.has(row[0]) and XDB.rec("Skills", row[0]).note != XDB.table("Skills")[row[0]].note)
		_check("pure." + NAMES[g], range(8001, 8010).filter(_has) == [8001 + g] and _has(8085) == (g == 1), range(8001, 8010).filter(_has))
	# 换派、混搭：四阶换佛门，其余还是龙虎
	await _event(1560, [2, 0])
	_check("mix", _has(8031) and not _has(8039) and _has(8029) and _has(8001) and _has(8009), a.skill_ids)
	await _event(1560, [2, 1])
	_check("mix.sword", _has(8032) and _has(8085) and _has(8002) and not _has(8001) and not _has(8031))


# ---- 二、记录 ----

func _old_save() -> void:
	var s := XState.current
	var d := s.to_dict().duplicate(true)
	var t := XState.from_dict(d)
	XState._become_current(t)
	_check("old_save.skills", t.actor(ID).skill_ids.has(8085) and t.actor(ID).skill_ids.has(8029), t.actor(ID).skill_ids)
	_check("old_save.rework", str(XDB.rec("Skills", 8085).damage.formula).begins_with("XTianqiSkills.formula") and str(XDB.rec("Skills", 8029).damage.formula).begins_with("XTianqiSkills.formula"))
	_check("old_save.no_ce1562", not XDB.rec("Skills", 8085).effects.any(func(e): return int(e.code) == 44))


func _records() -> void:
	_state()
	for t in 6:
		for g in range(1, 10):
			var id := 8000 + t * 10 + g
			var r := XDB.rec("Skills", id)
			var note := str(r.note)
			_check("rec.%d" % id, XTianqiSkills.has(id) and r.name == XDB.table("Skills")[id].name, id)
			var active := int(r.occasion) == 1
			_check("rec.menu.%d" % id, active != note.contains("<Hide in Battle>") and (int(r.stypeId) in [1, 2]) == active, [active, r.stypeId])
			if active and int(r.damage.type) == 1:
				_check("rec.hit.%d" % id, int(r.hitType) in [1, 2] and note.contains("按%s结算" % ("物抗" if int(r.hitType) == 1 else "魔抗")), r.hitType)


func _locks() -> void:
	var s := _state()
	var a := s.actor(ID)
	var before := range(8).map(func(i): return a.param(i))
	for i in range(8073, 8078):
		a.learn_skill(i)
	a.param_mark_dirty()
	a.refresh_passive()
	_check("locks.no_param", range(8).map(func(i): return a.param(i)) == before, before)


# ---- 三、实战 ----

func _learn(a: XActor, g: int) -> void:
	for sid in [8071] + range(6).map(func(t): return 8000 + t * 10 + g) + ([8085] if g == 2 else []):
		a.learn_skill(int(sid))
	a.param_mark_dirty()
	a.refresh_passive()
	a.recover_all()


func _logic(g: int, fabao := 0, n := 1) -> XBattleLogic:
	var s := _state()
	var a := s.actor(ID)
	_learn(a, g)
	if fabao > 0:
		var fb := XGear.template("armor", fabao)
		fb["instanceId"] = "t848_fb"
		for i in a.equip_slots().size():
			if int(a.equip_slots()[i]) == int(fb.etypeId):
				a.equips[i] = fb
				break
		a.param_mark_dirty()
		a.refresh_passive()
	var lg := XBattleLogic.new()
	seed(n)
	lg.setup(4, s, XBattleRandom.create(XRandomStream.hex64(n)))
	lg.start_turn()
	for e in lg.enemies:
		e.add_param(0, 1.0e9)
		e.param_mark_dirty()
		e.hp = 9.0e7
	a.hp = a.mhp
	a.mp = a.mmp
	a.tp = a.max_tp()
	return lg


func _hits(logs: Array, u) -> Array:
	return logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), u))


func _battle() -> void:
	for g in range(1, 10):
		var lg := _logic(g)
		var a: XActor = lg.actors[0]
		var list := lg.battle_skills(a).map(func(x): return int(x.id))
		for t in range(1, 6):
			var id := 8000 + t * 10 + g
			var r := XDB.rec("Skills", id)
			if int(r.occasion) != 1:
				continue
			_check("menu.%d" % id, list.has(id), list)
			var l2 := _logic(g)
			var u: XActor = l2.actors[0]
			_check("can_use.%d" % id, l2.can_use(u, r))
			var e = l2.alive(l2.enemies)[0]
			var hp := 0.0
			for x in l2.enemies:
				hp += x.hp
			var logs := l2.act(u, r, e if XSmartAI.for_opponent(r) else u)
			var left := 0.0
			for x in l2.enemies:
				left += x.hp
			if int(r.damage.type) == 1:
				_check("damage.%d" % id, left < hp - 100.0, [hp - left, _hits(logs, u).size()])
				var want := int(r.get("yepEffects", 1)) * (l2.enemies.size() if int(r.scope) == 2 else (4 if int(r.scope) == 6 else 1))
				var got := _hits(logs, u).filter(func(h): return int(h.get("skill", {}).get("id", id) if h.get("skill") is Dictionary else id) == id).size()
				_check("hits.%d" % id, got == want, [got, want])
			l2.end_battle()
		lg.end_battle()
	_sword()
	_buddha()
	_counter()
	_states()


## 蛤蟆神功：挨物理打后用半威力的无恶不作反击；敌人一次行动最多一次
func _counter() -> void:
	var n := 0
	var bad := 0
	for i in 60:
		var lg := _logic(5, 0, i + 1)
		var a: XActor = lg.actors[0]
		var phys := XDB.rec("Skills", 1153)  # 物理单体（普攻有的敌群是魔法，不吃反击）
		XTianqiSkills.begin_action(lg, lg.enemies[0], phys)
		var logs := lg._invoke(lg.enemies[0], phys, a) + lg._invoke(lg.enemies[0], phys, a) + XTianqiSkills.end_action(lg, lg.enemies[0], phys)
		var c := logs.filter(func(l): return l is Dictionary and l.get("type") == "hit" and is_same(l.get("user"), a))
		n += mini(1, c.size())
		bad += int(c.size() > 1)
		lg.end_battle()
	_check("counter.rate", n >= 3 and n <= 35 and bad == 0, [n, bad])


## 开场状态与放完挂的状态：在身上、数对
func _states() -> void:
	for row in [[4, 1378, 1407], [5, 1361, 1368], [6, 1356, 1370], [8, 1358, 1358], [9, 1359, 1365]]:
		var lg := _logic(row[0])
		_check("start.%d" % row[0], lg.actors[0].state_ids.has(row[1]) and lg.actors[0].state_ids.has(row[2]), lg.actors[0].state_ids)
		lg.end_battle()
	for row in [[5, 1355], [7, 1357], [7, 1389]]:
		var lg := _logic(row[0])
		_check("start_foe.%d" % row[1], lg.enemies.all(func(e): return e.state_ids.has(row[1])))
		lg.end_battle()
	for row in [[1, 8041, 1382], [3, 8033, 1377], [4, 8044, 1386], [6, 8036, 1379], [7, 8057, 1397], [8, 8058, 1398], [9, 8029, 1372]]:
		var got := false
		for i in 8:  # 命中才挂
			var lg := _logic(row[0], 0, i + 1)
			var a: XActor = lg.actors[0]
			lg.act(a, XDB.rec("Skills", row[1]), lg.enemies[0])
			if i == 0 and lg.enemies[0].is_dead():
				print("T848 木桩被打死了 ", row, " ", lg.enemies[0].mhp)
			got = got or lg.enemies.any(func(e): return e.state_ids.has(row[2]))
			lg.end_battle()
		_check("foe_state.%d" % row[2], got, row)
	for row in [[6, 8026, 1369], [6, 8046, 1388], [7, 8037, 1380], [8, 8038, 1381], [8, 8048, 1391]]:
		var lg := _logic(row[0])
		var a: XActor = lg.actors[0]
		var r := XDB.rec("Skills", row[1])
		if row[1] == 8046:
			a.mp = 0.0
			r = r.duplicate()
		lg.act(a, r, lg.enemies[0] if XSmartAI.for_opponent(r) else a)
		_check("self_state.%d" % row[2], a.state_ids.has(row[2]), a.state_ids)
		if row[1] == 8046:
			_check("mp_heal", absf(a.mp - a.mmp * 0.3) <= a.mmp * 0.11, [a.mp, a.mmp])
		lg.end_battle()
	var g := _logic(3, 4993)
	_check("gear.4993", g.actors[0].state_ids.has(10853), g.actors[0].state_ids)
	g.end_battle()
	# 倒下的队友：圣光普照、普度众生复活回三成；神爱世人不复活、全队免死一回合
	for row in [[1, 8021, true], [8, 8028, true], [8, 8038, false]]:
		var s := _state()
		XTianqi._joining = true
		s.add_actor(1)
		XTianqi._joining = false
		s.set_battle_slot(1, 1)
		var a := s.actor(ID)
		_learn(a, row[0])
		var lg := XBattleLogic.new()
		lg.setup(4, s, XBattleRandom.create(XRandomStream.hex64(7)))
		lg.start_turn()
		a.mp = a.mmp
		var b: XActor = lg.actors[1]
		b.hp = 0.0
		b.add_state(1)
		lg.act(a, XDB.rec("Skills", row[1]), b)
		_check("revive.%d" % row[1], b.is_alive() == row[2] and (not row[2] or absf(b.hp - b.mhp * 0.3) <= b.mhp * 0.02 + 2.0), [b.hp, b.mhp, b.state_ids])
		if row[1] == 8021:
			_check("self_state.1366", b.state_ids.has(1366), b.state_ids)
		lg.end_battle()


func _sword() -> void:
	var lg := _logic(2)
	var a: XActor = lg.actors[0]
	a.tp = 0.0
	var logs := lg.act(a, XDB.rec("Skills", 8085), lg.enemies[0])
	var casts := logs.filter(func(l): return l is Dictionary and l.get("type") == "action" and int(l.skill.id) in [8085, 8088]).map(func(l): return int(l.skill.id))
	_check("sword.twice", casts == [8085, 8088] and _hits(logs, a).size() == 8, [casts, _hits(logs, a).size()])
	print("T848 蜀山天下第一！一次行动攒 TP ", a.tp)
	_check("sword.tp", a.tp >= 45.0 and a.tp <= 50.0, a.tp)
	_check("sword.no_states", not a.state_ids.any(func(x): return x in [1410, 1411, 1412, 1413, 1414]), a.state_ids)
	lg.end_battle()


func _buddha() -> void:
	for fb in [0, 4991]:
		var lg := _logic(1, fb)
		var a: XActor = lg.actors[0]
		_check("buddha.start.%d" % fb, a.state_ids.has(10850) and a.state_ids.has(1360) and a.state_ids.has(1375), a.state_ids)
		var e = lg.enemies[0]
		a.hp = 1.0
		for i in 20:  # 会闪避，打到倒下为止
			lg.apply(e, XDB.rec("Skills", 1), a)
			if a.hp != 1.0:
				break
		_check("buddha.revive.%d" % fb, a.is_alive() and absf(a.hp - floorf(a.mhp * 0.3)) <= 2.0 and not a.state_ids.has(10850), [a.hp, a.mhp, a.state_ids])
		_check("buddha.gear.%d" % fb, a.state_ids.has(1404) == (fb == 4991), a.state_ids)
		a.hp = 1.0
		for i in 20:
			lg.apply(e, XDB.rec("Skills", 1), a)
			if a.hp != 1.0:
				break
		_check("buddha.once.%d" % fb, not a.is_alive() or a.hp <= 0.0, a.hp)
		lg.end_battle()


## T848 R1：放完回 40TP、爆发返还 20TP（不随段数、敌人数翻倍），蜀山仍最快；爆发冷却 4 回合；开场光环只认主派；限时状态不带永久标记
func _review1() -> void:
	for id in [8011, 8021, 8012, 8019, 8029, 8013, 8033, 8014, 8024, 8015, 8025, 8016, 8026, 8046, 8017, 8037, 8018, 8028, 8038]:
		var g: int = id % 10
		var lg := _logic(g)
		var a: XActor = lg.actors[0]
		var r := XDB.rec("Skills", id)
		a.tp = 0.0
		lg.act(a, r, lg.enemies[0] if XSmartAI.for_opponent(r) else a)
		_check("tp_act.%d" % id, a.tp == 40.0, a.tp)
		_check("tp_act.card.%d" % id, str(r.note).contains("回复 40 TP"), r.note)
		lg.end_battle()
	for id in [8041, 8042, 8043, 8044, 8045, 8036, 8047, 8048, 8049]:
		_check("burst.%d" % id, int(XDB.rec("Skills", id).tpCost) == 50 and str(XDB.rec("Skills", id).note).contains("冷却时间:4回合") and str(XDB.rec("Skills", id).note).contains("回复 20 TP"), XDB.rec("Skills", id).tpCost)
	# 混搭：九派前世今生全会，主派取最高一段
	var halo := [1360, 1375, 10854, 1356, 1370, 1358, 1359, 1365, 1368, 1355, 1357, 1389]
	for row in [[[8011, 8029, 8038, 8047, 8056], [1356, 1370]], [[8019, 8022, 8031, 8045, 8059], [1359, 1365]], [[8016, 8027, 8039, 8048], [1358]], [[8011, 8021, 8031, 8049, 8052], []]]:
		var a := _state().actor(ID)
		for sid in range(8001, 8010) + row[0]:
			a.learn_skill(int(sid))
		a.refresh_passive()
		var got := a.battle_start_state_tags().map(func(t): return int(t[1])).filter(func(x): return halo.has(x))
		got.sort()
		_check("halo.%s" % str(row[0]), got == row[1], got)
	var one := _state().actor(ID)
	_learn(one, 1)
	var zen := _logic(1)
	var za: XActor = zen.actors[0]
	_check("zen.on", za.state_ids.has(10854) and is_equal_approx(za.trg, 0.1), [za.state_ids, za.trg])
	_check("zen.self_only", not zen.actors.slice(1).any(func(x): return x.state_ids.has(10854)))
	_check("zen.card", str(XDB.rec("Skills", 8031).note).contains("每回合回复 10 TP"), XDB.rec("Skills", 8031).note)
	za.tp = 0.0
	zen._regenerate(za, [])
	_check("zen.tp", za.tp == 10.0, za.tp)
	zen.end_battle()
	_check("halo.pure", [1360, 1375].all(func(x): return one.battle_start_state_tags().any(func(t): return int(t[1]) == x)))
	var bad := []
	for k in XTianqiSkills.data().states.keys() + ["10850", "10851", "10852", "10853", "10854"]:
		var id := int(k)
		if (id >= 1351 and id <= 1414) or id >= 10850 and id <= 10854:
			var r := XDB.rec("States", id)
			if int(r.autoRemovalTiming) != 0 and str(r.note).to_lower().contains("<permanent>"):
				bad.append(id)
	_check("states.no_permanent", bad.is_empty(), bad)
	# 剑破万法、杀人如麻只加本派招式，不给别派的招（混搭不外溢）
	for row in [[8032, 1.2], [8025, 1.1]]:
		_check("own_only.%d" % row[0], not str(XDB.rec("Skills", row[0]).note).contains("passiveCrHarmRi"))
		var rows: Array = XTianqiSkills.data().actors["99"].conds.filter(func(c): return int(c.need) == row[0])
		_check("own_rows.%d" % row[0], rows.size() == 1 and is_equal_approx(rows[0].mult, row[1]) and rows[0].skills.all(func(x): return int(x) % 10 == int(row[0]) % 10 or int(x) in [8085, 8088]), rows)
	_check("text.8007", str(XDB.rec("Skills", 8007).note).contains("魔法反射率 −50%"))
	_check("text.8087", str(XDB.rec("Skills", 8087).note).contains("合计150%"))


# ---- 四、西游档 ----

func _xiyou() -> void:
	_state(false)
	var bad := []
	for id in range(8001, 8089):
		if not is_same(XDB.rec("Skills", id), XDB.table("Skills")[id]) and XDB.rec("Skills", id) != XDB.table("Skills")[id]:
			bad.append(id)
	for id in range(1351, 1415):
		if XDB.rec("States", id) != XDB.table("States")[id]:
			bad.append("st%d" % id)
	_check("xiyou.records", bad.is_empty(), bad)
	var s := XState.current
	var a := s.actor(ID)
	var atk := a.param(2)
	a.learn_skill(8077)
	a.param_mark_dirty()
	a.refresh_passive()
	_check("xiyou.lock_param", a.param(2) > atk * 1.5, [atk, a.param(2)])
