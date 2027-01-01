extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
## T1025 启封补招专项：103 九尾模式＋大玉螺旋丸（55 级）、148 卍解-真月牙天冲（会半完全状态就补学）、
## 88 进阶三、四拷贝的最大魔法门槛（3.5 万、4 万，嵌套调用也认）；西游档照旧；181、182 图鉴备注读得到

const SHENNONG := [10113, 10579, 10580, 10581, 10582, 10583, 10585, 10586, 10587, 10588, 10589, 10591]   # 神农琉璃功入门～大圆满
const COPIES := [5892, 5907, 5914, 5925, 5923]


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_tianqi_t1025_story_skills")
	XTianqiSkills.reload_table()
	_minato()
	await _ichigo()
	_load_and_swap()
	_linked()
	_grown()
	await _kakashi()
	_notes()
	_duqiong()
	await _shennong()
	await _zhang()
	_zhang_fight()
	_zhang_count()
	_zhang_blocked()
	_zhang_mates()
	_xiyou()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t1025_story_skills", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _minato() -> void:
	var a: XActor = _state([103], 54).actor(103)
	_check("minato_54_none", not a.skill_ids.has(7088) and not a.skill_ids.has(7091), a.skill_ids)
	a.change_level_mv(55)
	_check("minato_55_both", a.skill_ids.has(7088) and a.skill_ids.has(7091), a.skill_ids)
	a.forget_skill(7088)
	a.forget_skill(7091)
	XTianqiSkills.sync_learn(a)
	_check("minato_sync", a.skill_ids.has(7088) and a.skill_ids.has(7091), a.skill_ids)


func _ichigo() -> void:
	var s := _state([148])   # 走真实虚化升级入口，学会半完全状态当场就有真月牙天冲
	s.set_variable(20, 28)
	await _ce(9030)
	XTianqiSkills.sync_learn(s.actor(148))
	_check("ichigo_without_hollow", not s.actor(148).skill_ids.has(10537) and not s.actor(148).skill_ids.has(10528), s.actor(148).skill_ids)
	s.set_variable(1569, 1)
	await _ce(9030)
	_check("ichigo_event_at_once", s.actor(148).skill_ids.has(10537) and s.actor(148).skill_ids.count(10528) == 1, s.actor(148).skill_ids)


## 招被拿掉但条件已满足（旧档的样子）：直接改 skill_ids，不走学招
func _strip(s: XState) -> void:
	if not s.actor(148).skill_ids.has(10537):
		s.actor(148).skill_ids.append(10537)
	for row in [[103, 7088], [103, 7091], [148, 10528]]:
		s.actor(row[0]).skill_ids.erase(row[1])


func _all_there(s: XState) -> bool:
	return s.actor(103).skill_ids.count(7088) == 1 and s.actor(103).skill_ids.count(7091) == 1 and s.actor(148).skill_ids.count(10528) == 1


func _load_and_swap() -> void:
	var s := _state([1, 103, 148])
	_strip(s)
	var t := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check("load_learned", t != null and not _all_there(s) and _all_there(t), t.actor(103).skill_ids if t != null else [])
	s = _state([1, 103, 148])
	for i in 5:
		s.set_battle_slot(i, 1 if i == 0 else 0)
	_strip(s)
	XPartySkills.finish(s)
	s.set_battle_slot(1, 103)
	s.set_battle_slot(2, 148)
	XPartySkills.finish(s)
	_check("swap_learned", _all_there(s) and not s.actor(1).skill_ids.has(10528), s.actor(103).skill_ids)


## 练成后段忘掉的前段不补回来（维利挥拳）
func _grown() -> void:
	var s := _state([22])
	var a: XActor = s.actor(22)
	_check("grown_first", a.skill_ids.has(3768), a.skill_ids)
	a.learn_skill(3769)
	a.forget_skill(3768)
	a.learn_skill(3780)
	XPartySkills.finish(s)
	var t := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check("grown_not_back", a.skill_ids.has(3769) and not a.skill_ids.has(3768) and not t.actor(22).skill_ids.has(3768), a.skill_ids)


## 同一套补学的另外两人：触发技能学会当场就有
func _linked() -> void:
	for row in [[58, 5109, 10711], [156, 10033, 10739]]:
		var a: XActor = _state([row[0]], 1).actor(row[0])
		a.skill_ids.erase(row[1])
		a.skill_ids.erase(row[2])
		a.learn_skill(row[1])
		_check("linked_%d" % row[0], a.skill_ids.count(row[2]) == 1, a.skill_ids)


func _mp_line(list: Array) -> int:
	for c in list:
		if int(c.code) == 111 and int(c.parameters[0]) == 1 and int(c.parameters[1]) == 1210:
			return int(c.parameters[3])
	return 0


func _nested(id: int) -> Array:
	var h := Host.new()
	add_child(h)
	var it := MVInterpreter.new(h, 0, 0, [])
	it._execute({"code": 117, "indent": 0, "parameters": [id]})
	h.queue_free()
	return it._child.list


func _set_mp(a: XActor, v: int) -> void:
	for i in 40:   # 有百分比加成时一次补不准，逐次逼近
		var d := float(v) - a.param(1)
		if is_zero_approx(d):
			return
		a.add_param(1, d if absf(d) < 2.0 else d * 0.7)
		a.param_mark_dirty()


func _kakashi() -> void:
	for row in [[1617, 35000, "变强一些再来复制吧！（需要最大魔法 3.5 万）"], [1618, 40000, "变强一些再来复制吧！（需要最大魔法 4 万）"]]:
		var a: XActor = _state([88]).actor(88)
		var list := _nested(row[0])
		_check("copy_%d_nested" % row[0], _mp_line(list) == row[1] and str(list).contains(row[2]) and not str(list).contains("需求"), _mp_line(list))
		var codes := KEEP_CODES.filter(func(c): return c != 115)   # 选项去掉后五个分支挨个跑一遍
		_set_mp(a, row[1] - 1)
		await _ce(row[0], codes)
		_check("copy_%d_below" % row[0], not COPIES.any(func(i): return a.skill_ids.has(i)), [a.param(1), a.skill_ids.duplicate()])
		_set_mp(a, row[1])
		await _ce(row[0], codes)
		_check("copy_%d_at_line" % row[0], COPIES.all(func(i): return a.skill_ids.has(i)), [a.param(1), a.skill_ids.duplicate()])
	await _copy_menu()


## 流派选择（5883）菜单里点得开、真学到招；次数顶过 6 也不再放开；战斗里不出
func _copy_menu() -> void:
	var s := _state([88])
	var a: XActor = s.actor(88)
	var sc := XSkillScene.new()
	add_child(sc)
	sc.actor_index = 0
	var use := [5883, 5921, 5922].map(func(i): return [a.skill_ids.has(i), sc.usable(XDB.rec("Skills", i))])
	_check("menu_usable", use.all(func(r): return r[1]) and use[0][0], use)
	sc.mode = "list"
	sc.type_index = sc.types().find(4)
	var list: Array = sc.entries()
	for i in list.size():
		if int(list[i].id) == 5883:
			sc.index = i
	s.clear_common_event()
	sc.use_skill()
	_check("menu_click", int(sc.current().get("id", 0)) == 5883 and sc.to_map and s.peek_common_event() == 1627, [sc.current().get("id", 0), s.peek_common_event()])
	sc.queue_free()
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("0000000000001025"))
	_check("menu_not_in_battle", not lg.battle_skills(a).any(func(x): return int(x.id) == 5883) and not lg.can_use(a, XDB.rec("Skills", 5883)))
	var full := func(n: int) -> bool:   # 次数到 n 时，「不能再学」那条判断成不成立
		for c in XTianqiOldSkills.edit(1627, XDB.rec("CommonEvents", 1627).list):
			if int(c.code) == 111 and int(c.parameters[1]) == 1235 and int(c.parameters[3]) == 6:
				return n >= 6 if int(c.parameters[4]) == 1 else n == 6
		return false
	_check("menu_count_cap", not full.call(5) and full.call(6) and full.call(9))


func _notes() -> void:
	_state([1])
	var was = XTianqiPlaceholders.unlock_override
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	for id in [181, 182]:
		var rows: Array = XTianqiActorNotes.lines_of(id)
		_check("note_%d" % id, rows.size() == 2 and rows.all(func(t): return str(t).ends_with("。") and str(t).length() <= 57), rows)
	XTianqiPlaceholders.unlock_override = was


## 菜单里翻到这个技能、按下去；返回 [翻到的技能号, 预约的公共事件]
func _menu_use(s: XState, id: int) -> Array:
	var sc := XSkillScene.new()
	add_child(sc)
	sc.actor_index = 0
	sc.mode = "list"
	var type := int(XDB.rec("Skills", id).stypeId)
	sc.type_index = sc.types().find(type)
	var list: Array = sc.entries()
	for i in list.size():
		if int(list[i].id) == id:
			sc.index = i
	s.clear_common_event()
	var cur: Dictionary = sc.current()
	var ok := sc.usable(cur)
	if ok:
		sc.use_skill()
	sc.queue_free()
	return [int(cur.get("id", 0)), s.peek_common_event(), ok]


## 十三娘独穹 I～V：战斗技能列表按类别翻，每一级都翻得到、放得出
func _duqiong() -> void:
	for id in [3743, 3744, 3745, 3746, 3747]:
		var lg := _logic([78], {78: [id]})
		var a: XActor = lg.state.actor(78)
		a.mp = a.mmp
		var types := a.all_traits().filter(func(t): return int(t.code) == 41).map(func(t): return int(t.dataId))
		var rows: Array = lg.battle_skills(a).filter(func(x): return int(x.id) == id)
		_check("duqiong_%d_listed" % id, rows.size() == 1 and int(rows[0].stypeId) == 2 and types.has(2) and lg.can_use(a, rows[0]), [rows.map(func(r): return r.stypeId), types])


## 半边天：圆满在菜单里点得开，碎片够就升大圆满、旧层忘掉、只扣一次；差一点不升不扣；九层一次够两层也对
func _shennong() -> void:
	for row in [[14999, 10589, 14999], [15000, 10591, 0], [15029, 10591, 29]]:
		var s := _state([142])
		var a: XActor = s.actor(142)
		for i in SHENNONG:
			a.forget_skill(i)
		a.learn_skill(10589)
		s.set_variable(206, row[0])
		var used := _menu_use(s, 10589)
		_check("shennong_click_%d" % row[0], used == [10589, 2500, true], used)
		await _ce(2500)
		_check("shennong_up_%d" % row[0], a.skill_ids.has(row[1]) and a.skill_ids.has(10589) != a.skill_ids.has(10591) and int(s.variable(206)) == row[2], [a.skill_ids, s.variable(206)])
	var s := _state([142])
	var a: XActor = s.actor(142)
	for i in SHENNONG:
		a.forget_skill(i)
	a.learn_skill(10588)
	s.set_variable(206, 3000)
	await _ce(2500)
	_check("shennong_9_to_10", a.skill_ids.has(10589) and a.skill_ids.has(10590) and not a.skill_ids.has(10588) and int(s.variable(206)) == 0, [a.skill_ids, s.variable(206)])
	_check("shennong_last_text", not str(XDB.rec("Skills", 10591).note).contains("继续强化") and str(XDB.rec("Skills", 10589).note).contains("继续强化"))


func _set_atk(a: XActor, v: int) -> void:
	for i in 60:
		var d := float(v) - a.param(2)
		if is_zero_approx(d):
			return
		a.add_param(2, d if absf(d) < 2.0 else d * 0.7)
		a.param_mark_dirty()


## 张三丰突破：菜单点开；11999 走加战、12000 直接学会并得太极图；卡面和选项写的是新数
func _zhang() -> void:
	for row in [[11999, false], [12000, true]]:
		var s := _state([86])
		var a: XActor = s.actor(86)
		a.forget_skill(5870)
		a.learn_skill(5856)
		_set_atk(a, row[0])
		_check("zhang_click_%d" % row[0], int(a.param(2)) == row[0] and _menu_use(s, 5856) == [5856, 1600, true], a.param(2))
		var list: Array = XTianqiOldSkills.edit(1600, XDB.rec("CommonEvents", 1600).list)
		var from := list.find_custom(func(c): return int(c.code) == 301)
		var to := list.find_custom(func(c): return int(c.code) == 604)
		s.set_variable(1201, 0)
		list = list.slice(0, from) + [{"code": 122, "indent": list[from].indent, "parameters": [1201, 1201, 0, 0, 77]}] + list.slice(to + 1)   # 加战换成记一笔
		var h := Host.new()
		add_child(h)
		await MVInterpreter.new(h, 0, 0, list.filter(func(c): return KEEP_CODES.has(int(c.code)))).run()
		h.queue_free()
		_check("zhang_at_%d" % row[0], a.skill_ids.has(5870) == row[1] and a.skill_ids.has(5856) != row[1] and (int(s.variable(1201)) == 77) != row[1], [a.skill_ids, s.variable(1201)])
	var text := str(_nested(1600))
	_check("zhang_choice", text.contains("1.2 万") and not text.contains("一万以上"))
	_check("zhang_god_card", ["不能再主动出手", "每造成 4 次伤害", "单次出招最多触发 1 次", "每回合最多 3 次", "受控或被封时不出手", "+20%"].all(func(t): return str(XDB.rec("Skills", 5870).note).contains(t)), XDB.rec("Skills", 5870).note)
	_check("zhang_card", str(XDB.rec("Skills", 5856).note).contains("1.2 万") and not str(XDB.rec("Skills", 5856).note).contains("15000"))


## 打一下（真走行动和行动后的事件），返回这一下里 [出手人, 招号]
func _hit(lg: XBattleLogic, u: XBattler, sk: int, e: XEnemy) -> Array:
	u.mp = u.mmp
	e.hp = e.mhp
	var logs := lg.act(u, XDB.rec("Skills", sk), e)
	logs.append_array(lg.run_events())
	return logs.filter(func(l): return l is Dictionary and l.get("type") == "action" and l.get("user") is XActor).map(func(l): return [int(l.user.actor_id), int(l.skill.id)])


func _zhang_logic(form: int, god: bool, mates := [1, 2]) -> XBattleLogic:
	var s := _state([86] + mates)
	var a: XActor = s.actor(86)
	for i in [5859, 5861, 5870]:
		a.forget_skill(i)
	a.learn_skill(form)
	if god:
		a.learn_skill(5870)
	a.refresh_passive()
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("0000000000001025"))
	for e in lg.enemies:
		e.added_params[0] = 1e15
		e.added_params[3] = 10000.0
		e.added_params[5] = 10000.0
		e.param_mark_dirty()
		e.hp = e.mhp
	lg.run_events()
	lg.start_turn()
	return lg


## 陆地神仙的计数：多段、群攻按真打中的次数算；防御不算；没满的次数带到下一回合，开新战斗归零；太极进攻已经挂上之后的持续掉血不算
func _zhang_count() -> void:
	var lg := _zhang_logic(5859, true)
	var m: XActor = lg.state.actor(1)
	var z: XActor = lg.state.actor(86)
	var e: XEnemy = lg.enemies[0]
	var v := func() -> int: return int(lg.state.variable(1205))
	var n0: int = v.call()
	_hit(lg, m, 2, e)
	_check("count_guard", v.call() == n0, [n0, v.call()])
	_hit(lg, m, 1, e)
	_check("count_one", v.call() == n0 + 1, [n0, v.call()])
	e.hp -= 1000   # 持续掉血、骑士直接扣血都是这样改血，不走受伤
	_check("count_direct_loss", v.call() == n0 + 1, v.call())
	lg.end_turn()
	lg.start_turn()
	lg.run_events()
	_check("count_keeps", v.call() == n0 + 1, v.call())
	lg.state.set_variable(1205, 0)
	var seen := _hit(lg, m, 5860, e)
	_check("count_multi_hit", seen.count([86, 5860]) == 1 and v.call() == 0, [seen, v.call()])   # 借他的招打四段；借来的招自己带一次再施放，只数替他出手的 5860
	lg.turn += 1
	lg.state.set_variable(1205, 0)
	seen = _hit(lg, m, 5862, e)
	_check("count_group", lg.enemies.size() == 3 and seen.count([86, 5860]) == 1 and v.call() == 0, [seen, v.call(), lg.enemies.size()])   # 三个敌人各四段＝12 次，一招还是只触发一次
	lg.turn += 1
	lg.state.set_variable(1205, 0)
	e.shield = 1e12
	var hp := e.hp
	lg.act(m, XDB.rec("Skills", 1), e)
	lg.run_events()
	_check("count_shield", e.hp == hp and e.shield < 1e12 and v.call() == 1, [hp - e.hp, e.shield, v.call()])   # 护盾全挡下的照「造成伤害时」的被动一样算
	e.shield = 0.0
	lg._extra_hit = {"rate": 0.5}
	XTianqiOldSkills.zhang_hit(lg, z)
	lg._push_states(m, XDB.rec("Skills", 1), e, 100.0)
	_check("count_tail", v.call() == 1, v.call())   # 普攻尾击、他自己打的不算
	lg._extra_hit = {}
	lg._push_states(m, XDB.rec("Skills", 1), e, 0.0)
	lg._push_states(m, XDB.rec("Skills", 1), e, -100.0)
	lg._push_states(e, XDB.rec("Skills", 1), m, 100.0)
	_check("count_zero", v.call() == 1, v.call())   # 0 伤害、被吸收、敌人打我方不算
	lg.state.set_variable(1205, 3)
	var next := XBattleLogic.new()
	next.setup(2, lg.state, XBattleRandom.create("0000000000001026"))
	next.run_events()
	next.start_turn()
	_check("count_next_battle", v.call() == 0, v.call())
	seen = _hit(next, m, 1, next.enemies[0])
	_check("count_next_first", v.call() == 1 and not seen.any(func(x): return x[0] == 86), [seen, v.call()])


## 他被控、被封、倒下：不出手、不扣当回合次数，次数记到一次的量为止；解除后补出这一次
func _zhang_blocked() -> void:
	for st in [10, 8, 9, 64, 1]:
		var lg := _zhang_logic(5859, true)
		var z: XActor = lg.state.actor(86)
		var m: XActor = lg.state.actor(1)
		var e: XEnemy = lg.enemies[0]
		if st == 1:
			z.hp = 0
		z.add_state(st)
		var seen := []
		for n in 7:
			seen.append_array(_hit(lg, m, 1, e))
		_check("blocked_%d" % st, z.state_ids.has(st) and not seen.any(func(x): return x[0] == 86) and int(lg.state.variable(1205)) == 4 and not lg.has_meta("zhang_done"), [z.state_ids, seen, lg.state.variable(1205)])
		z.remove_state(st)
		z.hp = z.mhp
		z.refresh_passive()
		seen = _hit(lg, m, 1, e)
		_check("released_%d" % st, seen.filter(func(x): return x[0] == 86) == [[86, 5860], [86, 5868]] and lg.get_meta("zhang_done", []) == [int(lg.turn), 1] and int(lg.state.variable(1205)) == 0, [z.state_ids, seen, lg.get_meta("zhang_done", []), lg.state.variable(1205)])
		seen = _hit(lg, m, 1, e)
		_check("released_%d_once" % st, not seen.any(func(x): return x[0] == 86), seen)


	var lg := _zhang_logic(5859, true)   # 沉默按行动计时，他从不行动：每回合末算一次，到点解掉
	var z: XActor = lg.state.actor(86)
	z.add_state(320)
	z.state_turns[320] = 2
	var left := []
	for n in 2:
		lg.end_turn()
		left.append(z.state_ids.has(320))
		lg.start_turn()
	_check("silence_ends", left == [true, false], [left, z.state_turns])

	# T1018×T1025 联动：中了 T1018 改成 3 回合回合末到期的梦魇（272），期间攒满 4 次不出手，3 回合解除后补出一次
	var lg2 := _zhang_logic(5859, true)
	var z2: XActor = lg2.state.actor(86)
	var m2: XActor = lg2.state.actor(1)
	var e2: XEnemy = lg2.enemies[0]
	z2.add_state(272)
	var blocked_seen := []
	for n in 5:
		blocked_seen.append_array(_hit(lg2, m2, 1, e2))
	var turns_272 := int(z2.state_turns.get(272, 0))
	var left_272 := []
	for n in 3:
		lg2.end_turn()
		left_272.append(z2.state_ids.has(272))
		lg2.start_turn()
	var after_272 := _hit(lg2, m2, 1, e2)
	var v_after_272 := int(lg2.state.variable(1205))
	var once_272 := _hit(lg2, m2, 1, e2)
	_check("nightmare_272_release_casts", turns_272 == 3 and blocked_seen.filter(func(x): return x[0] == 86).is_empty()
		and left_272 == [true, true, false] and after_272.filter(func(x): return x[0] == 86) == [[86, 5860], [86, 5868]]
		and v_after_272 == 0 and once_272.filter(func(x): return x[0] == 86).is_empty() and int(lg2.state.variable(1205)) == 1,
		[turns_272, left_272, after_272, v_after_272, once_272, lg2.state.variable(1205)])


## 队友的招自己带事件、事件里又打人（西西卡雷切）：两边都放，只扣一次；张无忌活着在场才送 2 次
func _zhang_mates() -> void:
	var lg := _zhang_logic(5859, true, [88, 2])
	var k: XActor = lg.state.actor(88)
	for id in [5888, 5892, 5893, 5903, 5911]:
		k.learn_skill(id)
	var e: XEnemy = lg.enemies[0]
	var copies := 0
	for n in 12:
		lg.turn += 1
		lg.state.set_variable(1205, 2)
		var seen := _hit(lg, k, 5888, e)
		var c := seen.filter(func(x): return x[0] == 88).size() - 1
		copies += c
		if seen.filter(func(x): return x[0] == 86) != [[86, 5860], [86, 5868]] or lg.get_meta("zhang_done") != [int(lg.turn), 1] or int(lg.state.variable(1205)) != 0:
			_check("mate_event_%d" % n, false, [seen, lg.get_meta("zhang_done"), lg.state.variable(1205)])
	_check("mate_event", copies > 0, copies)
	lg = _zhang_logic(5859, true, [87, 1])
	var w: XActor = lg.state.actor(87)
	w.learn_skill(5842)
	var m: XActor = lg.state.actor(1)
	e = lg.enemies[0]
	for alive in [true, false]:
		if not alive:
			w.hp = 0
			w.add_state(1)
		lg.turn += 1
		lg.state.set_variable(1205, 3)
		var seen := _hit(lg, m, 1, e)
		_check("wuji_%s" % ("up" if alive else "down"), seen.has([86, 5860]) and int(lg.state.variable(1205)) == (2 if alive else 0), [seen, lg.state.variable(1205)])
	lg = _zhang_logic(5859, true, [1, 2])
	lg.state.actor(87).learn_skill(5842)
	lg.state.set_variable(1205, 3)
	_hit(lg, lg.state.actor(1), 1, lg.enemies[0])
	_check("wuji_away", not lg.actors.has(lg.state.actor(87)) and int(lg.state.variable(1205)) == 0, lg.state.variable(1205))


## 陆地神仙：自己不动；队友真实打满 4 次替他出手一次（带再施放），两种形态都算，每回合最多三次；没学会时照常放、再施放和太极之力都在
func _zhang_fight() -> void:
	for f in [[5859, 5860, 5868], [5861, 5862, 5869]]:
		var lg := _zhang_logic(f[0], true)
		var z: XActor = lg.state.actor(86)
		var m: XActor = lg.state.actor(1)
		var e: XEnemy = lg.enemies[0]
		_check("god_%d_still" % f[0], not z.can_move() and e.state_ids.has(2004) and is_equal_approx(e.element_rate(1), 1.2), [z.state_ids, e.state_ids, e.element_rate(1)])
		var seen := []
		for n in 3:
			seen.append_array(_hit(lg, m, 1, e))
		_check("god_%d_third_hit" % f[0], not seen.any(func(x): return x[0] == 86), seen)
		var def0 := e.param(3)
		seen = _hit(lg, m, 1, e)
		_check("god_%d_fourth_hit" % f[0], seen.filter(func(x): return x[0] == 86) == [[86, f[1]], [86, f[2]]], seen)
		_check("god_%d_def_cut" % f[0], e.state_ids.has(2003) and absf(e.param(3) / def0 - 0.97) < 0.001 and absf(e.param(5) / e.param(3) - 1.0) < 0.05, [def0, e.param(3)])
		seen = []
		for n in 18:
			seen.append_array(_hit(lg, m, 1, e))
		_check("god_%d_three_a_turn" % f[0], seen.filter(func(x): return x[0] == 86).size() == 4 and seen.slice(-10).all(func(x): return x[0] == 1), seen)   # 连前面那次共三次，每次两招
		lg.turn += 1
		seen = []
		for n in 4:
			seen.append_array(_hit(lg, m, 1, e))
		_check("god_%d_next_turn" % f[0], seen.filter(func(x): return x[0] == 86).size() == 2 and seen.size() == 6, seen)
		var gone := def0
		e.remove_state(2003)
		_check("god_%d_def_back" % f[0], e.param(3) == gone, [gone, e.param(3)])   # 原版按当时层数加回去，越打敌人越硬
		z.hp = 0
		z.add_state(1)
		lg.turn += 1
		seen = []
		for n in 9:
			seen.append_array(_hit(lg, m, 1, e))
		_check("god_%d_dead" % f[0], not seen.any(func(x): return x[0] == 86), seen)
		lg = _zhang_logic(f[0], false)
		z = lg.state.actor(86)
		seen = _hit(lg, z, f[1], lg.enemies[0])
		_check("plain_%d_recast" % f[0], z.can_move() and seen == [[86, f[1]], [86, f[2]]] and int(lg.state.variable(1204)) == 1, [seen, lg.state.variable(1204)])


func _xiyou() -> void:
	var s := XState.new_game(3, 88, [103, 148])
	XState._become_current(s)
	s.actor_max_level = 99
	for id in [103, 148]:
		s.actor(id).change_level_mv(80)
	s.actor(148).learn_skill(10537)
	XTianqiSkills.sync_learn(s.actor(148))
	XTianqiSkills.sync_learn(s.actor(103))
	XPartySkills.finish(s)
	var t := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	_check("xiyou_148_same", t.actor(148).skill_ids.has(10537) and not t.actor(148).skill_ids.has(10528) and not s.actor(148).skill_ids.has(10528) and not t.actor(103).skill_ids.has(7088), t.actor(148).skill_ids)
	_check("xiyou_menu_same", int(XDB.rec("Skills", 5883).occasion) == 1)
	_check("xiyou_1231d_same", int(XDB.rec("Skills", 3745).stypeId) == 0 and str(XDB.rec("Skills", 5856).note).contains("15000") and str(_nested(1600)).contains("15000") and (XDB.rec("States", 2003).traits as Array).is_empty()
		and str(XTianqiOldSkills.edit(1607, XDB.rec("CommonEvents", 1607).list)) == str(XDB.rec("CommonEvents", 1607).list) and XTianqiOldSkills.zhang_reserves(null, [1607, 1607]) == [1607, 1607])
	_check("xiyou_learn_same", not s.actor(103).skill_ids.has(7088) and not XTianqiSkills.cards_on(), s.actor(103).skill_ids)
	_check("xiyou_copy_same", _mp_line(_nested(1617)) == 50000 and _mp_line(_nested(1618)) == 80000, [_mp_line(_nested(1617)), _mp_line(_nested(1618))])
