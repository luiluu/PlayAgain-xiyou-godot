extends "res://tests/xiyou_t1003_self_stun_and_cache.gd"
## 【cc·T1018·未经审查】启封自动战斗会攒大招和凑条件；转换书优先；梦魇、麻痹按回合到期；普攻被换成技能的人被封时退回普通攻击

## 敌人会挂、又不会自己到期的「不能行动／封战技／封魔法」状态：每个都要写为什么
const NEVER := {
	1: "战斗不能，靠复活",
	1705: "伪死亡：31 层怨之脑和即死一起挂（D436 保留原机制）",
}
const ATTACK_SWAPPED := {6: 3521, 13: 2864, 40: 3222, 30: 598, 43: 3702, 45: 6161, 54: 10710, 60: 3896, 69: 10718, 70: 2774, 74: 10719, 76: 10720, 87: 5848, 89: 5928, 90: 7451,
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

	# 五条悟：两对印、上一术式是赫 → 茈·放；没印时先放最大出力攒印
	XGojo.unlock_override = 1
	env = _setup_tq(180, 1, 11, [10634, 10635, 10636, 10638, 10639, 10640, 10641], false, 5e8)
	env.actor.cooldowns[XGojo.DOMAIN] = 6.0
	p = _old_new(env)
	_check("gojo_marks", p[1] == XGojo.BLUE_MAX, p)  # 单个敌人先苍后赫，「放」才接得上
	XGojo.add_marks(env.logic, env.actor, 3, 3)
	XGojo.temp(env.actor).last = "red"
	env.actor.cooldowns[XGojo.BLUE_MAX] = 3.0
	env.actor.cooldowns[XGojo.RED_MAX] = 3.0
	p = _old_new(env)
	_check("gojo_purple", p[1] == XGojo.PURPLE_OUT, p)
	env.logic.end_battle(0)
	# 逐回合放：单个敌人只出「放」，多个只出「收」；没有最大出力时苍、赫交替，照样出茈
	for foes in [1, 3]:
		for maxed in [true, false]:
			env = _setup_tq(180, foes, 11, [10634, 10635, 10636, 10640, 10641, 10643] + ([10638, 10639] if maxed else []), false, 5e8)
			var seq := _play(env, 12)
			var right: int = XGojo.PURPLE_OUT if foes == 1 else XGojo.PURPLE_IN
			var wrong: int = XGojo.PURPLE_IN if foes == 1 else XGojo.PURPLE_OUT
			var again := range(1, seq.size()).any(func(i): return seq[i] == seq[i - 1] and seq[i] in [XGojo.BLUE, XGojo.RED])
			_check("gojo_seq_%d_%s" % [foes, maxed], seq.has(right) and not seq.has(wrong) and not again, seq)
			env.logic.end_battle(0)
	XGojo.unlock_override = -1


## 逐回合自动出手，只推进和选招有关的（TP、冷却、苍赫印、敌人血），不走结算。drain：每回合被抽走多少 TP；hit：每回合敌人掉多少血
func _play(env: Dictionary, n: int, drain := 0.0, hit := 0.0) -> Array:
	var lg: XBattleLogic = env.logic
	var a: XActor = env.actor
	var out := []
	for i in n:
		var r := XSmartAI.choose(lg, a, false, false)
		var sk: Dictionary = r.get("skill", {})
		out.append(int(sk.get("id", 0)))
		var ai := XSmartAI.new(lg, a)
		var tp: float = a.tp - float(lg.skill_cost(a, sk).tp) + XTianqiAutoPlan._gain(ai, sk) - drain
		XGojo.begin(lg, a, sk)
		a.pay_cooldown(sk)
		XGojo.finish(lg, a, sk)
		a.tp = clampf(tp, 0.0, a.max_tp())
		a.mp = a.mmp
		for e in lg.alive(lg.enemies):
			e.hp = maxf(1.0, e.hp - hit)
		lg.turn += 1
		a.update_cooldowns()
	return out


## 攒得到才攒：被抽 TP 时不死等；这场快打完不铺垫；大招下回合冷却好就留着 TP
func _test_limits() -> void:
	var sk := [7113, 7097, 7102, 7110]
	var env := _setup_tq(93, 1, 11, sk, false, 5e8)
	env.actor.tp = 20.0
	var free := _play(env, 10)
	env.logic.end_battle(0)
	env = _setup_tq(93, 1, 11, sk, false, 5e8)
	env.actor.tp = 20.0
	var gain := XTianqiAutoPlan._gain(XSmartAI.new(env.logic, env.actor), XDB.rec("Skills", 7097))
	var dry := _play(env, 10, gain)
	_check("save_then_big", free.has(7110), free)
	_check("drained_not_stuck", dry.count(7102) >= 1, [gain, dry])
	env.logic.end_battle(0)
	# 敌人剩的血只够再打两动：照原来的选
	env = _setup_tq(93, 1, 11, sk, false, 5e8)
	env.actor.tp = 20.0
	var ai := XSmartAI.new(env.logic, env.actor)
	ai._choose(false, false, true)
	env.foes[0].hp = XTianqiAutoPlan._est(ai, XDB.rec("Skills", 7102), env.foes) * 2.5
	var p := _old_new(env)
	_check("short_same", p[0] == p[1], p)
	# 队伍打得快：本人看还要很多动，全队每回合掉的血算下来只剩两动
	env.foes[0].hp = 4e8
	env.logic.auto_seen.clear()
	_play(env, 2, 0.0, 1.5e8)
	env.actor.tp = 20.0
	p = _old_new(env)
	_check("team_short_same", p[0] == p[1], [p, env.foes[0].hp])
	env.logic.end_battle(0)
	# 大招还差一回合冷却、TP 正好够：不把 TP 花在小招上
	env = _setup_tq(93, 1, 11, sk, false, 5e8)
	env.actor.tp = 50.0
	env.actor.cooldowns[7110] = 1.0
	p = _old_new(env)
	_check("keep_tp_for_next", p == [7102, 7097], p)
	# 试算不留痕：冷却、TP、标记都没变
	_check("no_side_effect", env.actor.tp == 50.0 and env.actor.cooldowns == {7110: 1.0} and not env.logic.plan_full, [env.actor.tp, env.actor.cooldowns])
	env.logic.end_battle(0)
	# 中间手动打过一回合（花了 50 TP）再切回自动：不当成被敌人抽走，照样会攒
	for manual in [true, false]:
		env = _setup_tq(93, 1, 11, sk, false, 5e8)
		var who: XActor = env.actor
		who.tp = 100.0
		XSmartAI.choose(env.logic, who, false, false)
		env.logic.auto_seen[who].net = 0.0  # 这一回合的招没真放出去
		env.logic.turn += 1
		if manual:
			env.logic.pay_skill_cost(who, XDB.rec("Skills", 7110))
		env.logic.turn += 1
		who.tp = 20.0
		who.mp = who.mmp
		who.cooldowns = {}
		var id2 := _pick(env)
		var leak: float = XTianqiAutoPlan._recent(XSmartAI.new(env.logic, who), "leak")
		_check("manual_turn_%s" % manual, (id2 == 7097 and leak == 0.0) if manual else (leak > 0.0 and id2 == 7102), [id2, leak])
		env.logic.end_battle(0)
	# 一点 TP 都没有、魔法被抽空：照样有招可出，不会空过
	env = _setup_tq(93, 1, 11, sk, false, 5e8)
	env.actor.tp = 0.0
	env.actor.mp = 0.0
	p = _old_new(env)
	_check("empty_acts", p[1] > 0 and p[1] == p[0], p)
	# 差 1 点不够放，和刚好够
	env.actor.mp = env.actor.mmp
	env.actor.tp = 49.0
	p = _old_new(env)
	_check("one_short", p[1] == 7097, p)
	env.actor.tp = 50.0
	_check("just_enough", _pick(env) == 7110, _pick(env))
	env.logic.end_battle(0)
	# 混乱时不插手，照原来选的放；愤怒（只会打敌人）、清醒了都照放
	env = _setup_tq(93, 1, 11, sk, false, 5e8)
	env.actor.tp = 50.0
	env.actor.add_state(124)
	p = _old_new(env)
	_check("confused_same", p == [7110, 7110], p)
	env.actor.tp = 49.0
	p = _old_new(env)
	_check("confused_no_plan", p[1] == p[0], p)
	env.actor.tp = 50.0
	env.actor.remove_state(124)
	env.actor.add_state(7)
	p = _old_new(env)
	_check("rage_same", p == [7110, 7110], p)
	env.actor.remove_state(7)
	_check("sober_big", _pick(env) == 7110, _pick(env))
	env.logic.end_battle(0)
	# 至尊宝：带「三昧真火」的敌人吃火焰招会多挨一次半伤的横扫千军，估伤要算上；没标记、不是火焰招的不加
	env = _setup_tq(36, 1, 11, [1089, 1083, 3589], false, 5e8)
	var est := func(id: int) -> float: return XSmartAI.new(env.logic, env.actor).total_damage(XDB.rec("Skills", id), env.foes)
	var ahead := XTianqiAutoPlan._est(XSmartAI.new(env.logic, env.actor), XDB.rec("Skills", 1083), env.foes)
	var plain := [est.call(1083), est.call(3589)]
	XZhenhuo.mark(env.logic, env.foes[0])
	var marked := [est.call(1083), est.call(3589)]
	_check("chase_counted", absf(marked[0] - plain[0] - est.call(1090) * 0.5) < 1.0 and marked[0] > plain[0] * 1.5 and marked[1] == plain[1], [plain, marked, est.call(1090)])
	_check("mark_ahead", absf(ahead - marked[0]) < 1.0, [ahead, marked[0]])  # 还没标记时，往后排按「下一次有追击」算
	env.logic.end_battle(0)
	# 米拉：被抽到攒不出解放时不一直普攻
	env = _setup_tq(168, 1, 11, [], true, 5e8)
	env.actor.tp = 20.0
	var seq := _play(env, 8, 60.0)
	_check("mira_not_stuck", seq.slice(2).any(func(x): return x != env.actor.attack_skill_id()), seq)
	env.logic.end_battle(0)
	# 一次出手只回一次 TP 的招，多段也只算一次
	var id := 10753
	env = _setup_tq(165, 1, 11, [id], false, 5e8)
	ai = XSmartAI.new(env.logic, env.actor)
	var sp: Dictionary = XTianqiSkills._skills[id] if XTianqiSkills._skills.has(id) else {}
	var had := sp.has("tp_once")
	var rec: Dictionary = XDB.rec("Skills", id).duplicate()
	rec.tpGain = 10
	var many := XTianqiAutoPlan._gain(ai, rec)
	sp.tp_once = true
	var once := XTianqiAutoPlan._gain(ai, rec)
	if not had:
		sp.erase("tp_once")
	_check("tp_once", once == floorf(10.0 * env.actor.tcr) and (had or many > once), [many, once])
	env.logic.end_battle(0)


## 28 个辅助、10 个坦克带着 60 TP，不管队友剩三成血还是满血，选的招都和没有攒大招时一样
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
			if p[0] != p[1]:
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
		_check("tusu_stays_until_healed", int(now[0].id) != XTusu.skill_id("yiwu.hammer"), now[0].id)  # 已经持盾，还有一人低血：不换回去
		d.weapon = "hammer"
		now = XTusu.auto_action(lg, t)
		_check("tusu_self_not_counted", int(now[0].id) != XTusu.skill_id("yiwu.shield"), now[0].id)  # 化成武器的自己打不到，不算一个
	lg.end_battle(0)


## 两名队友血量在 38%～42% 来回：换一次盾就守着放支援；护盾算血；都回到 55% 以上才换回锤
func _test_tusu_edge() -> void:
	var env := _setup_tq(176, 1, 11, [])
	env.logic.end_battle(0)
	for id in [13, 95]:
		_join(env.state, id, 75)
	env.state.party.assign([176, 13, 95])
	env.state.battle_slots.assign([176, 13, 95, 0])
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), env.state, XBattleRandom.create("%016x" % 5))
	lg.start_turn()
	lg.take_turn_start_logs()
	var t: XActor = env.state.actor(176)
	var mates := [env.state.actor(13), env.state.actor(95)]
	for m in [t] + mates:
		m.recover_all()
	var bind := XTusu.auto_action(lg, t)
	lg.act(t, bind[0], bind[1])
	_drain_ce(lg)
	var d = XTusu.data(t)
	d.weapon = "hammer"
	d.reserve = null
	var seq := []
	for r in [0.38, 0.42, 0.38, 0.42, 0.38, 0.42, 0.6]:
		for m in mates:
			m.hp = m.mhp * r
		var got := XTusu.auto_action(lg, t)
		var key := XTusu.key_of(got[0])
		seq.append(key)
		if key.begins_with("yiwu."):
			d.weapon = key.substr(5)
	_check("tusu_no_flip", seq[0] == "yiwu.shield" and seq.slice(1, 6).all(func(k): return not k.begins_with("yiwu.")) and seq[6] == "yiwu.sword", seq)  # 木桩不止一个敌人，换回的是剑
	for m in mates:
		m.hp = m.mhp * 0.38
		m.shield = m.mhp
	d.weapon = "hammer"
	var got := XTusu.auto_action(lg, t)
	_check("tusu_counts_shield", XTusu.key_of(got[0]) != "yiwu.shield", XTusu.key_of(got[0]))
	lg.end_battle(0)


func _test_book() -> void:
	var skills := [1052, 1054, 1055, 1060]
	var env := _setup_tq(35, 1, 11, skills)
	var a: XActor = env.actor
	var opt := {"logic": env.logic, "state": env.state}
	_check("no_book_holy", int(a.passive_cache().damageElement) == 8, a.passive_cache().damageElement)
	for book in [5071, 11201]:
		a.learn_skill(book)
		XActor.BOOK_ELEMENT_FIRST = false
		a._pm_base = {}
		a.refresh_passive()
		var before := int(a.passive_cache().damageElement)  # 不用缓存、照原来「后读到的盖先读到的」算出来的
		XActor.BOOK_ELEMENT_FIRST = true
		a.refresh_passive()
		var want := int(str(XDB.rec("Skills", book).meta.DamageElements).strip_edges())
		_check("book_first_%d" % book, int(a.passive_cache().damageElement) == want, [a.passive_cache().damageElement, want])
		for sid in [int(a.attack_skill_id()), 1054, 1055, 1060]:
			var es := XDamage.action_elements(XDB.rec("Skills", sid), a, opt)
			_check("book_%d_skill_%d" % [book, sid], es.has(want) and not es.has(8), es)
		XActor.BOOK_ELEMENT_FIRST = false
		a.refresh_passive()
		_check("book_rollback_%d" % book, int(a.passive_cache().damageElement) == before, [a.passive_cache().damageElement, before])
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
		_check("card_%d" % id, "以书上属性为准" in str(XTianqiSkills.spec(id).get("desc", [])), XTianqiSkills.spec(id).get("desc", []))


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


## T1018 合批回归：_choose 退出前每条路径都清 scored，含 prepareTarget 绑定 self 的云裳连选 200 次再释放对象数回到原值
func _test_no_leak() -> void:
	var env := _setup_tq(XYunshang.ACTOR, 1, 11, [XYunshang.PIN, XYunshang.EXCHANGE], false, 5e8)
	var a: XActor = env.actor
	env.foes[0].add_state(XYunshang.SHARE_BUFFS[0])
	a.mp = a.mmp
	# 确认换锦真在候选里且能走到 prepareTarget，并预热静态缓存
	var probe := XSmartAI.new(env.logic, a)
	var p := XSmartAI.profile(a, XDB.rec("Skills", XYunshang.EXCHANGE))
	var first := probe._choose(false, false)
	var probe_ok := p.has("prepareTarget") and probe.scored.is_empty() and not first.is_empty()
	# 无可用招（cannon_only）与被控路径同样清 scored
	probe._choose(true, false)
	var empty_ok := probe.scored.is_empty()
	a.add_state(274)
	probe._choose(false, false)
	var ctrl_ok := probe.scored.is_empty()
	a.remove_state(274)
	probe = null
	var base := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for i in 200:
		var r := XSmartAI.choose(env.logic, a, false, false)
		if r.is_empty():
			probe_ok = false
	var after := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	_check("smart_ai_no_leak_200", probe_ok and empty_ok and ctrl_ok and after == base, [probe_ok, empty_ok, ctrl_ok, base, after])
	env.logic.end_battle(0)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1018t_%d" % OS.get_process_id(), false)
	XEnemy.force_roll = 100.0
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	_test_plan()
	_test_limits()
	_test_rescue()
	_test_tusu()
	_test_tusu_edge()
	_test_book()
	_test_expire()
	_test_never_scan()
	_test_attack_back()
	_test_no_leak()
	XEnemy.force_roll = -1.0
	print("TEST_RESULT=%s" % JSON.stringify({"name": "xiyou_t1018_auto_battle", "passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)
