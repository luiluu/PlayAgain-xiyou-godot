extends "res://tests/xiyou_t1003_self_stun_and_cache.gd"
## 【cc·T1018·未经审查】启封自动战斗会攒大招和凑条件；转换书优先；梦魇、麻痹按回合到期；普攻被换成技能的人被封时退回普通攻击

## 敌人会挂、又不会自己到期的「不能行动／封战技／封魔法」状态：每个都要写为什么
const NEVER := {
	1: "战斗不能，靠复活",
	1705: "伪死亡：31 层怨之脑和即死一起挂（D436 保留原机制）",
}
const ATTACK_SWAPPED := {6: 3521, 13: 2864, 40: 3222, 45: 6161, 54: 10710, 60: 3896, 69: 10718, 70: 2774, 74: 10719, 76: 10720, 87: 5848, 89: 5928, 90: 7451,
	106: 7222, 109: 5762, 154: 10556, 165: 10753, 172: 10238, 180: 10634, 181: 11501, 182: 11531}


## 智能选招这一动选了什么（真走 choose）
func _pick(env: Dictionary) -> int:
	var r := XSmartAI.choose(env.logic, env.actor, false, false)
	return int(r.get("skill", {}).get("id", 0))


func _old_new(env: Dictionary) -> Array:
	XTianqiAutoPlan.ON = false
	var was := _pick(env)
	XTianqiAutoPlan.ON = true
	return [was, _pick(env)]


func _test_plan() -> void:
	# 炭治郎：20 TP 时原来放陆之形（20 TP），现在接着攒；能放神乐（50 TP）时就放
	var env := _setup_tq(93, 1, 11, [7113, 7097, 7102, 7110], false, 5e8)
	env.actor.tp = 20.0
	var p := _old_new(env)
	_check("tanjiro_saves", p == [7102, 7097], p)
	env.actor.tp = 50.0
	p = _old_new(env)
	_check("tanjiro_big", p[1] == 7110, p)
	# 残血、快打死人时照原来的
	env.actor.tp = 20.0
	env.actor.hp = env.actor.mhp * 0.4
	p = _old_new(env)
	_check("wounded_same", p[0] == p[1], p)
	env.actor.hp = env.actor.mhp
	env.foes[0].hp = 1000.0
	p = _old_new(env)
	_check("kill_same", p[0] == p[1], p)
	# 原来选的不是伤害招（治疗、防御、道具）一概不动
	var ai := XSmartAI.new(env.logic, env.actor)
	ai._choose(false, false, true)
	for id in [2, 5702, 5589]:
		_check("not_damage_%d" % id, XTianqiAutoPlan.pick(ai, {"skill": XDB.rec("Skills", id), "target": env.actor}).is_empty())
	env.logic.end_battle(0)

	# 名单里排除的人（28 层对照变差的）照原来的选
	for id in XTianqiAutoPlan.SKIP:
		env = _setup_tq(id, 1, 11, [], true, 5e8)
		for tp in [16.0, 40.0]:
			env.actor.tp = tp
			p = _old_new(env)
			_check("skip_same_%d_%d" % [id, int(tp)], p[0] == p[1] and p[0] > 0, p)
		env.logic.end_battle(0)

	# 五条悟：两对印、上一术式是赫 → 茈·放；没印时先放最大出力攒印
	XGojo.unlock_override = 1
	env = _setup_tq(180, 1, 11, [10634, 10635, 10636, 10638, 10639, 10640, 10641], false, 5e8)
	env.actor.cooldowns[XGojo.DOMAIN] = 6.0
	p = _old_new(env)
	_check("gojo_marks", p[1] == XGojo.RED_MAX, p)
	XGojo.add_marks(env.logic, env.actor, 2, 2)
	XGojo.temp(env.actor).last = "red"
	p = _old_new(env)
	_check("gojo_purple", p[1] == XGojo.PURPLE_OUT, p)
	env.logic.end_battle(0)
	XGojo.unlock_override = -1


## 残血局面：28 个辅助、10 个坦克带着 60 TP，队友剩三成血，选的招和没有攒大招时一样；队友满血但自己原来要放的是治疗、护盾、增益，也一样
func _test_rescue() -> void:
	XGojo.unlock_override = 1
	var bad := {}
	var saved := 0
	var seen := 0
	for k in XTianqiBase.line_data().get("actors", {}):
		if not str(XTianqiBase.line_data().actors[k].get("role", "")) in ["辅助", "坦克"]:
			continue
		var id := int(k)
		var env := _setup_tq(id, 1, 11, [], true)
		env.logic.end_battle(0)
		var mate := 95 if id != 95 else 18
		_join(env.state, mate, 75)
		env.state.party.assign([id, mate])
		env.state.battle_slots.assign([id, mate, 0, 0])
		var lg := XBattleLogic.new()
		lg.setup(CT.dummy_troop(1), env.state, XBattleRandom.create("%016x" % 5))
		for e in lg.enemies:
			e.add_param(0, 5e8 - float(e.param(0)))
			e.param_mark_dirty()
			e.param_refresh()
			e.hp = e.mhp
		lg.start_turn()
		lg.take_turn_start_logs()
		var a: XActor = env.state.actor(id)
		var m: XActor = env.state.actor(mate)
		for hp in [0.3, 1.0]:
			m.hp = m.mhp * hp
			a.tp = minf(60.0, a.max_tp())
			var p := _old_new({"logic": lg, "actor": a})
			seen += 1
			var rec := XDB.rec("Skills", p[0])
			var helps := not int(rec.get("damage", {}).get("type", 0)) in [1, 5]
			saved += int(helps)
			if p[0] != p[1] and (hp < 0.5 or helps):
				bad["%d@%s" % [id, hp]] = p
		lg.end_battle(0)
	_check("rescue_same", bad.is_empty() and seen == 76 and saved > 10, [bad, seen, saved])
	XGojo.unlock_override = -1


## 屠苏：首领霸体回合前不再换盾待命；单个敌人持锤，两人低血才持盾
func _test_tusu() -> void:
	var env := _setup_tq(176, 1, 11, [])
	env.logic.end_battle(0)
	_join(env.state, 13, 75)
	env.state.party.assign([176, 13])
	env.state.battle_slots.assign([176, 13, 0, 0])
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), env.state, XBattleRandom.create("%016x" % 5))
	for e in lg.alive(lg.enemies).slice(1):
		e.hp = 0.0
		e.add_state(1)
	lg.start_turn()
	lg.take_turn_start_logs()
	var t: XActor = env.state.actor(176)
	t.recover_all()
	env.state.actor(13).recover_all()
	var bind := XTusu.auto_action(lg, t)
	if not bind.is_empty():
		lg.act(t, bind[0], bind[1])
		_drain_ce(lg)
	_check("tusu_bound", XBinding.is_bound(t), bind)
	if XBinding.is_bound(t):
		var d = XTusu.data(t)
		d.weapon = "shield"
		d.reserve = null
		lg.turn = 3
		lg.alive(lg.enemies)[0].boss_difficulty_boss = true
		XTusu.TQ_BACK_TO_ARMS = false
		var was := XTusu.auto_action(lg, t)
		XTusu.TQ_BACK_TO_ARMS = true
		var now := XTusu.auto_action(lg, t)
		_check("tusu_hammer", int(now[0].id) == XTusu.skill_id("yiwu.hammer") and int(was[0].id) != int(now[0].id), [was[0].id, now[0].id])
		t.hp = t.mhp * 0.3
		env.state.actor(13).hp = env.state.actor(13).mhp * 0.3
		now = XTusu.auto_action(lg, t)
		_check("tusu_shield_when_hurt", int(now[0].id) != XTusu.skill_id("yiwu.hammer"), now[0].id)
	lg.end_battle(0)


func _test_book() -> void:
	var skills := [1052, 1054, 1055, 1060]
	var env := _setup_tq(35, 1, 11, skills)
	var a: XActor = env.actor
	var opt := {"logic": env.logic, "state": env.state}
	_check("no_book_holy", int(a.passive_cache().damageElement) == 8, a.passive_cache().damageElement)
	for book in [5071, 11201]:
		a.learn_skill(book)
		a.refresh_passive()
		var want := int(str(XDB.rec("Skills", book).meta.DamageElements).strip_edges())
		_check("book_first_%d" % book, int(a.passive_cache().damageElement) == want, [a.passive_cache().damageElement, want])
		for sid in [int(a.attack_skill_id()), 1054, 1055, 1060]:
			var es := XDamage.action_elements(XDB.rec("Skills", sid), a, opt)
			_check("book_%d_skill_%d" % [book, sid], es.has(want) and not es.has(8), es)
		XActor.BOOK_ELEMENT_FIRST = false
		a.refresh_passive()
		_check("book_rollback_%d" % book, int(a.passive_cache().damageElement) in [8, want])
		XActor.BOOK_ELEMENT_FIRST = true
		a.forget_skill(book)
		a.refresh_passive()
	env.logic.end_battle(0)
	# 甘雨两把弓：没书按弓，有书按书；「唯此一心」寒冰、物理 +20% 仍按原属性算
	for bow in [[7236, 3], [7237, 1]]:
		env = _setup_tq(106, 1, 11, [bow[0], 7223, 7227])
		a = env.actor
		var native := int(a.passive_cache().damageElement)
		var sk := XDB.rec("Skills", 7223)
		var before := XDamage.original_elements(sk, a, opt)
		a.learn_skill(5071)
		a.refresh_passive()
		_check("bow_%d" % bow[0], native == bow[1] and int(a.passive_cache().damageElement) == 5, [native, a.passive_cache().damageElement])
		_check("bow_keeps_own_bonus_%d" % bow[0], XDamage.original_elements(sk, a, opt) == before and before.has(3), before)
		env.logic.end_battle(0)
	for id in [1052, 7236, 7237]:
		_check("card_%d" % id, "以书上的属性为准" in str(XTianqiSkills.spec(id).get("desc", [])), XTianqiSkills.spec(id).get("desc", []))


## 挂上后过几个回合末才掉；重复挂刷新不叠加
func _test_expire() -> void:
	for row in [[272, 3], [274, 1]]:
		var env := _setup_tq(13, 1, 11, [])
		for who in ["ally", "foe"]:
			var b: XBattler = env.actor if who == "ally" else env.foes[0]
			env.logic._state_add(b, row[0])
			var got := int(b.state_turns.get(row[0], 0))
			var n := 0
			while b.state_ids.has(row[0]) and n < 9:
				env.logic._tick_states(b, 2)
				n += 1
			_check("expire_%d_%s" % [row[0], who], got == row[1] and n == row[1], [got, n])
		if row[0] == 272:
			env.logic.end_battle(0)
			env = _setup_tq(13, 1, 12, [])
			env.logic._state_add(env.actor, 272)
			env.logic._tick_states(env.actor, 2)
			env.logic._state_add(env.actor, 272)
			_check("refresh_not_stack", int(env.actor.state_turns.get(272, 0)) == 3, env.actor.state_turns)
			env.logic._tick_states(env.actor, 2)
			var back := XState.from_dict(JSON.parse_string(JSON.stringify(env.state.to_dict())))
			var c := back.actor(13)
			_check("save_keeps_turns", c.state_ids.has(272) and int(c.state_turns.get(272, 0)) == 2, c.state_turns)
			XState._become_current(env.state)
		env.logic.end_battle(0)


func _test_never_scan() -> void:
	var bad := {}
	var seen := 0
	var re := RegEx.create_from_string("(?i)ADD[_ ]STATE\\s+([\\d,\\s]+)")
	for e in XDB.table("Enemies"):
		if not e is Dictionary:
			continue
		for act in e.get("actions", []):
			var sk := XDB.rec("Skills", int(act.skillId))
			if sk.is_empty() or not XSmartAI.for_opponent(sk):
				continue
			var ids := []
			for ef in sk.get("effects", []):
				if int(ef.code) == 21:
					ids.append(int(ef.dataId))
			for m in re.search_all(str(sk.get("note", ""))):
				for x in m.get_string(1).split(","):
					if x.strip_edges().is_valid_int():
						ids.append(int(x.strip_edges()))
			for id in ids:
				var st := XDB.rec("States", id)
				if st.is_empty() or int(st.get("autoRemovalTiming", 0)) != 0 or bool(st.get("removeByDamage", false)):
					continue
				if int(st.get("restriction", 0)) == 4 or st.get("traits", []).any(func(t): return int(t.code) == 42):
					seen += 1
					if not NEVER.has(id):
						bad[id] = [st.name, int(e.id), int(sk.id)]
	_check("never_expire_listed", bad.is_empty() and seen > 0, bad)


func _test_attack_back() -> void:
	XGojo.unlock_override = 1  # 五条悟没解锁时什么都放不出
	for id in ATTACK_SWAPPED:
		var own: int = ATTACK_SWAPPED[id]
		var env := _setup_tq(id, 1, 11, [])
		var a: XActor = env.actor
		if a.attack_skill_id() != own:
			a.learn_skill(own)
			for k in XTianqiSkills.data().get("skills", {}):  # 换普攻的是哪条被动就学哪条
				if a.attack_skill_id() == own:
					break
				if XBattler.replace_attack_of(XDB.rec("Skills", int(k))) == own:
					a.learn_skill(int(k))
			a.refresh_passive()
		if a.attack_skill_id() != own:
			_check("swap_ready_%d" % id, false, a.attack_skill_id())
			continue
		var seal := 2503 if id == 60 else 272
		XActor.SEALED_ATTACK_BACK = false
		env.logic._state_add(a, seal)
		var stuck: bool = not env.logic.can_use(a, a.attack_skill())
		XActor.SEALED_ATTACK_BACK = true
		var plain := a.attack_skill_id()
		var ok: bool = env.logic.can_use(a, a.attack_skill()) and a.is_attack(XDB.rec("Skills", 1))
		env.logic._state_remove(a, seal)
		_check("attack_back_%d" % id, stuck and plain == 1 and ok and a.attack_skill_id() == own, [stuck, plain, ok, a.attack_skill_id()])
		env.logic.end_battle(0)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1018t_%d" % OS.get_process_id(), false)
	XEnemy.force_roll = 100.0
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	_test_plan()
	_test_rescue()
	_test_tusu()
	_test_book()
	_test_expire()
	_test_never_scan()
	_test_attack_back()
	XEnemy.force_roll = -1.0
	print("TEST_RESULT=%s" % JSON.stringify({"name": "xiyou_t1018_auto_battle", "passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
