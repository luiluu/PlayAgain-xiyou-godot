extends Node
## T850 张无忌、鼬、水门、小青、斯盖、西西卡、41～44 老招改写专项（XTianqiOldSkills＋skill_rework.json）：
## 一、每条学习路径拿真实事件跑一遍：学到的都是改写版，已改好的招没丢，事件里别的奖励照给；
## 二、鼬觉醒不忘招、叠层封顶两层；小青满层不扣分；张无忌乾坤倒置每回合一次、击杀不再永久加生命；
## 三、旧档读档；四、招式段数、条件、卡面与倍率；五、关开关和西游档原样。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const NEW_ROWS := [5850, 5854, 5843, 7471, 7481, 7482, 7476, 7088, 7091, 6140, 6132, 2839, 2840, 5889, 5890, 5879, 5880, 5881, 5882,
	3700, 3701, 3702, 3704, 3705, 2841, 2842, 2843, 2844, 2845, 2846, 2847, 7326, 5491, 4375]
const KEEP_CODES := [0, 108, 111, 411, 412, 113, 115, 121, 122, 123, 126, 127, 128, 313, 317, 318]
var results: Array = []


class Host extends Node:
	func refresh_events() -> void:
		pass
	func toast(_a = null, _b = null, _c = null) -> void:
		pass
	func character(_id: int, _event_id: int):
		return null


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state(lineup: Array, lv := 80) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	s.orb_seed = 20261222
	s.random_master = XRandomStream.hex64(20261222)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState._become_current(s)
	s.actor_max_level = 80
	for id in lineup:
		s.actor(int(id)).change_level_mv(lv)
		s.actor(int(id)).recover_all()
	return s


func _logic(lineup: Array, learn := {}, troop := 2) -> XBattleLogic:
	var s := _state(lineup)
	for id in learn:
		for sid in learn[id]:
			s.actor(int(id)).learn_skill(int(sid))
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create("0000000000000850"))
	for e in lg.enemies:
		e.add_param(0, 90000000.0)
		e.hp = 90000000.0
	for a in lg.actors:
		a.recover_all()
		a.tp = 100.0
	return lg


func _hits(logs: Array, sid: int, t = null) -> int:
	return logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and int(x.get("skill", {}).get("id", 0)) == sid and (t == null or is_same(x.get("target"), t))).size()


## 地图事件某一页里的条件、学会、给物品、改变量，按原顺序和缩进跑（对白、选项、战斗、演出去掉）
func _page(map_id: int, ev_id: int, page: int) -> void:
	var list := []
	for e in XDB.map(map_id).events:
		if e is Dictionary and int(e.get("id", 0)) == ev_id:
			list = e.pages[page - 1].list.filter(func(c): return KEEP_CODES.has(int(c.code))).duplicate(true)
	var h := Host.new()
	add_child(h)
	await MVInterpreter.new(h, map_id, ev_id, list).run()
	h.queue_free()


## 公共事件（菜单里用技能那条路）：改写入口＋去掉对白、选项
func _ce(id: int, codes := KEEP_CODES) -> void:
	var list: Array = XTianqiOldSkills.edit(id, XDB.rec("CommonEvents", id).list).filter(func(c): return codes.has(int(c.code)))
	var h := Host.new()
	add_child(h)
	await MVInterpreter.new(h, 0, 0, list).run()
	h.queue_free()


## 战斗里跑一条公共事件（正式入口 command_list）
func _bce(lg: XBattleLogic, id: int) -> Array:
	var r := XBattleEventRunner.new(lg, XBattleCommonEvent.command_list(id, XDB.rec("CommonEvents", id)), null)
	var logs := []
	for i in 200:  # 有等待、对白就继续推到底
		var st: Dictionary = r.advance()
		logs.append_array(r.take_logs())
		if str(st.get("kind", "done")) == "done":
			break
		if r.is_waiting():
			r.resume()
	return logs


func _has(a, ids: Array) -> bool:
	return ids.all(func(i): return a.skill_ids.has(i))


func _reworked(ids: Array) -> bool:
	return ids.all(func(i): return XTianqiSkills.has(int(i)))


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_tianqi_t850_old_skills")
	seed(20261222)
	XTianqiSkills.reload_table()
	_rows()
	await _learn_paths()
	_itachi()
	await _xiaoqing()
	_wuji()
	_casts()
	_after_load()
	_off()
	_xiyou()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t850_old_skills", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _rows() -> void:
	_state([87, 91])
	_check("rows_present", _reworked(NEW_ROWS), NEW_ROWS.filter(func(i): return not XTianqiSkills.has(i)))
	var bad := []
	for id in NEW_ROWS:
		var r := XDB.rec("Skills", id)
		var f := str(r.damage.formula) + str(r.note)
		if (XTianqiSkills.spec(id).has("damage") and not str(r.damage.formula).begins_with("XTianqiSkills")) or f.contains("神魔") or f.contains("AgainUseAll") or f.contains("暂未") or f.contains("+100%") or f.contains("徘徊"):
			bad.append(id)
	_check("rows_no_old_text", bad.is_empty(), bad)


func _learn_paths() -> void:
	for pg in [1, 4]:
		var s := _state([103])
		s.gain_item(2860, 1)
		await _page(171, 1, pg)
		var a := s.actor(103)
		_check("shuimen_p%d" % pg, _has(a, [7088, 7091]) and s.item_count(2860) == 0 and _reworked([7088, 7091]), s.item_count(2860))
	for pg in [1, 3, 5, 7]:
		var s := _state([58])
		await _page(32, 1, pg)
		var a := s.actor(58)
		_check("xiaoqing_p%d" % pg, _has(a, [6140, 6132]), a.skill_ids.has(6140))
	var s12 := _state([12])
	var sk := s12.actor(12)
	sk.learn_skill(318)
	XSkillMastery.set_level(sk, 318, 5)
	var lv318 := XSkillMastery.level(sk, 318)   # T900：技能等级默认开，练到 5 会按当前层上限存
	_check("sigai_old_level", lv318 == mini(5, XTianqiSkillLevel.cap(s12)) and lv318 > 1, lv318)
	var before: Array = sk.skill_ids.duplicate()
	await _page(178, 7, 1)
	_check("sigai_event", _has(sk, [2839, 2840]) and not sk.skill_ids.has(318) and before.all(func(i): return i == 318 or sk.skill_ids.has(i)) and s12.switch(2304), sk.skill_ids)
	_check("sigai_mastery_carried", XSkillMastery.level(sk, 2839) == lv318, [lv318, XSkillMastery.level(sk, 2839)])
	# 忘掉的 318 与换来的 2839：同一套系数、段数、费用
	var c318: Dictionary = XTianqiSkills.spec(318)
	var c2839: Dictionary = XTianqiSkills.spec(2839)
	var seg := func(id): return XDB.rec("Skills", id).yepSeq.target.filter(func(c): return str(c[0]) == "action effect").size()
	_check("sigai_not_weaker", is_equal_approx(float(c318.damage.coef), float(c2839.damage.coef)) and seg.call(318) == seg.call(2839) and int(XDB.rec("Skills", 2839).tpCost) == int(XDB.rec("Skills", 318).tpCost), [c318.damage, seg.call(318), seg.call(2839)])
	for pg in [1, 3]:
		var s := _state([41, 42, 43, 44])
		await _page(67, 2, pg)
		_check("niuma_p%d" % pg, _has(s.actor(41), [3705, 3700, 2843]) and _has(s.actor(42), [2841, 3700]) and _has(s.actor(43), [3700, 3704]) and _has(s.actor(44), [3700, 3701]) and s.switch(2305), s.variable(281))
	var s88 := _state([88])
	var x := s88.actor(88)
	var lg := XBattleLogic.new()
	lg.setup(2, s88, XBattleRandom.create("0000000000000850"))
	var seen := []
	for i in 6000:
		_bce(lg, 1614)
		for id in [5877, 5879, 5880, 5881, 5882]:
			if x.skill_ids.has(id) and not seen.has(id):
				seen.append(id)
		if x.skill_ids.has(5882):
			break
	_check("xixika_evolve", seen.size() == 5 and _has(x, [5888, 5889, 5890, 5882]), seen)
	var ids := lg.battle_skills(x).map(func(r): return int(r.id))
	_check("xixika_list", ids.has(5888) and ids.has(5890) and not ids.has(5889), ids)
	var s87 := _state([87])
	s87.actor(87).learn_skill(5844)
	s87.set_variable(1203, 200000)
	await _ce(1597, [0, 318, 128])
	_check("wuji_1597", _has(s87.actor(87), [5843]) and not s87.actor(87).skill_ids.has(5844))
	var lgw := _logic([87], {87: [5847, 5853]})
	lgw.state.set_variable(1204, 49)
	_bce(lgw, 1598)
	_check("wuji_5848", lgw.state.actor(87).skill_ids.has(5848))


func _itachi() -> void:
	var lg := _logic([91, 13], {91: [7470, 7480]})
	var s := lg.state
	var a := s.actor(91)
	var tries := 0
	while not a.skill_ids.has(7481) and tries < 60:
		_bce(lg, 1514)
		tries += 1
	_check("itachi_awaken", _has(a, [7481, 7471, 7476, 7478, 7470, 7480]) and a.is_state_affected(10861) and s.variable(1163) == 0, [tries, a.state_ids, s.variable(1163)])
	_bce(lg, 1514)
	_check("itachi_stack2", a.is_state_affected(10862) and not a.is_state_affected(10861), a.state_ids)
	_bce(lg, 1514)
	_check("itachi_stack_cap", a.is_state_affected(10862) and not a.is_state_affected(10861), a.state_ids)
	a.refresh_passive()
	_check("itachi_harm", float(XDB.rec("States", 10862).meta.get("passiveHarmRi", 0)) == 20.0 and float(XDB.rec("States", 10861).meta.get("passiveHarmRi", 0)) == 10.0)
	# 切动画开关：两边都还是改写版
	_bce(lg, 1518)
	_check("itachi_toggle", _has(a, [7482, 7479]) and not a.skill_ids.has(7481))
	_bce(lg, 1514)
	_check("itachi_toggle_no_relearn", not a.skill_ids.has(7481), a.skill_ids.has(7481))
	# 智能 AI 认得入口技：能放、按 7471 估伤；换成不带动画的 7482 也一样
	a.recover_all()
	var ai := XSmartAI.new(lg, a)
	var picks: Array = XSmartAI.choose(lg, a).candidates.filter(func(c): return int(c.id) == 7482)
	_check("itachi_ai", ai.legal(XDB.rec("Skills", 7482), false) and not picks.is_empty() and float(picks[0].score) > 0.0, picks)
	# 天照：入口技一次出手 → 7471 全体四段、挂灼烧减闪、扣血、付魔法、进冷却
	a.recover_all()
	var hp0: int = a.hp
	var mp0: int = a.mp
	var e = lg.enemies[0]
	var logs := lg.execute(a, XDB.rec("Skills", 7482), e)
	if _hits(logs, 7471) == 0:
		logs.append_array(_bce(lg, 1517))
	_check("itachi_tianzhao", _hits(logs, 7471, e) == 5 and e.is_state_affected(1314) and e.is_state_affected(1319), [_hits(logs, 7471, e), e.state_ids])
	_check("itachi_cost", a.mp <= mp0 - int(a.mmp * 0.15) and a.hp <= hp0 - int(a.mhp * 0.15) and not lg.can_use(a, XDB.rec("Skills", 7482)), [hp0, a.hp, mp0, a.mp])
	# 伊邪那美：免死 1 回合、不加属性、每场一次
	a.recover_all()
	var atk0: float = a.atk
	lg.execute(a, XDB.rec("Skills", 7476), a)
	_check("itachi_izanami", a.is_state_affected(1315) and is_equal_approx(a.atk, atk0) and not lg.can_use(a, XDB.rec("Skills", 7476)), [atk0, a.atk])


func _xiaoqing() -> void:
	var s := _state([58])
	var a := s.actor(58)
	a.learn_skill(6132)
	s.set_variable(206, 100000)
	for i in 20:
		await _ce(1314)
	_check("xiaoqing_20", s.variable(375) == 20 and s.variable(206) == 100000 - 2400 and _has(a, [6128, 6129, 6130, 6131]) and _reworked([6140, 6132]), [s.variable(375), s.variable(206)])
	await _ce(1314)
	_check("xiaoqing_full_no_charge", s.variable(375) == 20 and s.variable(206) == 100000 - 2400, [s.variable(375), s.variable(206)])
	_check("xiaoqing_books", [6128, 6129, 6130, 6131].all(func(i): return not str(XDB.rec("Skills", i).note).contains("+100%")), [6128, 6129, 6130, 6131].map(func(i): return XDB.rec("Skills", i).meta))


func _wuji() -> void:
	var lg := _logic([87, 13], {87: [5854, 5843, 5853, 5848, 5851, 5847]})
	var s := lg.state
	var a := s.actor(87)
	lg.turn = 1
	var n := 0
	var e = lg.enemies[0]
	for i in 12:
		n += _hits(_bce(lg, 1599), 5850, e)
	_check("wuji_counter_once", n == 2, n)  # 挨打 12 下、同一回合：只反击一次（两段）
	var extra := 0
	for i in 20:
		extra += _hits(_bce(lg, 1598), 5838, e)
	_check("wuji_shared_slot", extra == 0, extra)
	lg.turn = 2
	extra = 0
	for i in 30:
		extra += _hits(_bce(lg, 1598), 5838, e)
	_check("wuji_next_turn", extra == 2, extra)
	var src: Array = XTianqiOldSkills.edit(1598, XDB.rec("CommonEvents", 1598).list) + XTianqiOldSkills.edit(1599, XDB.rec("CommonEvents", 1599).list)
	_check("wuji_no_317", not src.any(func(c): return int(c.code) == 317) and src.any(func(c): return int(c.code) == 318))


func _cast(lg: XBattleLogic, id: int, sid: int, e) -> Array:
	var a := lg.state.actor(id)
	a.recover_all()
	a.tp = 100.0
	lg.turn += 1
	return lg.act(a, XDB.rec("Skills", sid), e)


func _casts() -> void:
	var lg := _logic([41, 42, 43, 44], {41: [2843, 3709, 3705], 42: [2841, 3710], 43: [3704], 44: [3701]})
	var e = lg.enemies[0]
	var l1 := _cast(lg, 41, 2843, e)
	_check("bojiani", _hits(l1, 2843, e) == 3 and _hits(l1, 2844, e) == 3 and _hits(l1, 2844) == 3, [_hits(l1, 2843), _hits(l1, 2844)])
	var l2 := _cast(lg, 42, 2841, e)
	_check("bulande", _hits(l2, 2841, e) == 2 and _hits(l2, 2842, e) == 2, [_hits(l2, 2841), _hits(l2, 2842)])
	var l3 := _cast(lg, 43, 3702, e)
	_check("lusi", _hits(l3, 3702, e) == 5, _hits(l3, 3702))
	var d: Dictionary = XTianqiSkills.spec(2843).damage.conds[0]
	_check("niuma_allies", is_equal_approx(XTianqiSkills._cond(d, lg.state.actor(41), e), 1.15))
	var dead := lg.state.actor(43)
	dead.hp = 0
	dead.add_state(1)
	_cast(lg, 44, 3701, dead)
	_check("bichi_revive", dead.is_alive() and absf(dead.hp / float(dead.mhp) - 0.3) < 0.02 and dead.is_state_affected(557) , [dead.hp, dead.mhp, dead.state_ids])
	var q := _logic([58], {58: [6140, 6132]})
	var qe = q.enemies[0]
	var sword := XGear.template("weapon", 1)
	q.state.actor(58).equips[0] = sword
	q.state.actor(58).keep_unequippable = true
	var cd: Dictionary = XTianqiSkills.spec(6140).damage.conds[0]
	_check("xq_first_no_bonus", is_equal_approx(XTianqiSkills._cond(cd, q.state.actor(58), qe), 1.0))
	var l4 := _cast(q, 58, 6140, qe)
	_check("xq_cast", _hits(l4, 6140, qe) == 6 and qe.is_state_affected(10860) and not qe.is_state_affected(522) and is_equal_approx(XTianqiSkills._cond(cd, q.state.actor(58), qe), 1.3), [_hits(l4, 6140, qe), qe.state_ids])
	q.state.set_variable(375, 99)
	_check("xq_cap", is_equal_approx(XTianqiSkills._cond(XTianqiSkills.spec(6140).damage.conds[1], q.state.actor(58), qe), 1.2))
	var g := _logic([12, 88, 103], {12: [2839], 88: [5889, 5890], 103: [7091]})
	var ge = g.enemies[0]
	_check("sigai_cast", _hits(_cast(g, 12, 2839, ge), 2839, ge) == 4)
	_check("leiqie_cast", _hits(_cast(g, 88, 5889, ge), 5889, ge) == 4 and _hits(_cast(g, 88, 5890, ge), 5890, ge) == 6)
	_check("shuimen_cast", _hits(_cast(g, 103, 7091, ge), 7091, ge) == 4)


func _after_load() -> void:
	var s := _state([91, 58, 12])
	var a := s.actor(91)
	for id in [7481, 7471, 7476, 7478]:
		a.learn_skill(id)
	a.skill_ids.erase(7470)
	a.skill_ids.erase(7480)
	s.set_variable(1163, 1)
	s.actor(58).learn_skill(6140)
	s.set_variable(375, 57)
	var s2 := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState._become_current(s2)
	var b := s2.actor(91)
	_check("load_itachi", _has(b, [7470, 7480, 7481, 7471]) and s2.variable(1163) == 0, b.skill_ids)
	_check("load_reworked", str(XDB.rec("Skills", 6140).damage.formula).begins_with("XTianqiSkills") and is_equal_approx(XTianqiSkills._cond(XTianqiSkills.spec(6140).damage.conds[1], s2.actor(58), null), 1.0))
	var n: int = b.skill_ids.size()
	XTianqiOldSkills.after_load(s2)
	_check("load_idempotent", b.skill_ids.size() == n)
	var s3 := _state([91])
	s3.actor(91).skill_ids.erase(7480)
	XTianqiOldSkills.after_load(s3)
	_check("load_not_awakened_untouched", not s3.actor(91).skill_ids.has(7480))


func _off() -> void:
	_state([91])
	XTianqiOldSkills.ENABLED = false
	_check("switch_off", [1514, 1314, 1598, 1599].all(func(i): return is_same(XTianqiOldSkills.edit(i, XDB.rec("CommonEvents", i).list), XDB.rec("CommonEvents", i).list)))
	XTianqiOldSkills.ENABLED = true
	_check("switch_on", [1514, 1314, 1598, 1599].all(func(i): return not is_same(XTianqiOldSkills.edit(i, XDB.rec("CommonEvents", i).list), XDB.rec("CommonEvents", i).list)))


func _xiyou() -> void:
	var s := XState.new_game_blank(false)
	XState._become_current(s)
	_check("xiyou_mode", not XTianqi.active(s))
	var bad := []
	for id in NEW_ROWS:
		var r := XDB.rec("Skills", id)
		if str(r.damage.formula).begins_with("XTianqiSkills"):
			bad.append(id)
	_check("xiyou_skills_raw", bad.is_empty(), bad)
	_check("xiyou_state_raw", is_equal_approx(float(XDB.rec("States", 1312).traits[0].value), 1.13) and int(XDB.rec("States", 557).traits.size()) == 0)
	_check("xiyou_ce_raw", [1514, 1314, 1598, 1599].all(func(i): return is_same(XBattleCommonEvent.command_list(i, XDB.rec("CommonEvents", i)), XDB.rec("CommonEvents", i).list)))
