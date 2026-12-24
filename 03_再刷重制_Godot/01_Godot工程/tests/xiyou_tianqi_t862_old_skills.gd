extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
## T862 剩下的老招改写专项（54 条＋全队／脚本学会里走得到的）：
## 一、每条学习路径拿真实事件跑一遍，学到的都是改写版、原来会的没丢；二、裴钱「天道注视」不学、事件不出、旧档剥掉；
## 三、放一遍会打伤害／会触发的招，段数、附带状态和卡面一致；四、数值上限：结算乘区没了、再动不超 5%、属性只加百分比；
## 五、千刃乱雨每 8 段引爆；六、关开关和西游档原样。

const PASSIVES := [3920, 6154, 7302, 7312, 5546, 6214, 6215, 2835, 10532, 10529, 10533, 10534, 10535, 10537, 4376, 4378, 4379, 4385, 4386, 4387, 4388,
	5487, 5492, 5493, 5892, 5893, 5909, 5914, 5920, 5923, 5925, 10604, 10605, 10606, 10607, 10609, 10610, 10611, 10612, 2571, 2747, 5684, 5560, 5565, 8101, 8102, 4958]
const TECH_BASE := [4555, 4566, 4577, 4588, 4599, 4610, 4621, 4632, 4643]
const TECH_CE := [990, 991, 992, 993, 994, 995, 996, 997, 998]
const STATES := [1302, 1642, 1637, 2780, 2779, 959, 957, 901]


func _all_ids() -> Array:
	var out := PASSIVES + [4893, 7303]
	for b in TECH_BASE:
		out += range(b, b + 10)
	return out + range(4397, 4409)


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_tianqi_t862_old_skills")
	seed(20261223)
	XTianqiSkills.reload_table()
	_t862_rows()
	await _t862_learn()
	_t862_cursed()
	_t862_casts()
	_t862_burst()
	_t862_caps()
	_t862_off()
	_t862_xiyou()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t862_old_skills", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 平加（没写百分号）的能力值、每回合必再动、成倍的伤害标签：一条都不能留
func _t862_rows() -> void:
	_state([1, 85])
	var ids := _all_ids()
	_check("rows_present", _reworked(ids), ids.filter(func(i): return not XTianqiSkills.has(i)))
	var bad := []
	var flat := RegEx.create_from_string("<passivePBST[\\d,]+:\\s*-?\\d+\\s*>")
	var nums := RegEx.create_from_string("<(SkillPass\\d+|passiveELUP[\\d,]+|passiveHarmRi|passiveCrHarmRi|SkETypeHarmRi\\d+|SkillTypesDvup\\w|passiveAPLUS|AgainUseAll|passivePBST\\d+):\\s*(\\d+)")
	for id in ids:
		var note := str(XDB.rec("Skills", id).note)
		if flat.search(note) != null or note.contains("passiveHarmRe") or note.contains("神魔"):
			bad.append([id, "旧标签"])
		for m in nums.search_all(note):
			var cap := 5 if m.get_string(1) in ["passiveAPLUS", "AgainUseAll"] else 30
			if int(m.get_string(2)) > cap:
				bad.append([id, m.get_string()])
	_check("rows_within_caps", bad.is_empty(), bad)
	var st_bad := STATES.filter(func(i): return not XTianqiSkills.has_state(i) or XDB.rec("States", i).get("traits", []).any(func(t): return (int(t.code) == 61 and float(t.value) > 0.05) or (int(t.code) == 21 and float(t.value) > 1.1)))
	_check("states_within_caps", st_bad.is_empty(), st_bad)
	_check("izanami_icon_shown", not XDB.rec("States", 1315).meta.has("DNShow") and not XDB.rec("States", 1621).meta.has("DNShow"))


func _learned(a, ids: Array, before: Array) -> bool:
	return _has(a, ids) and _reworked(ids) and before.all(func(i): return a.skill_ids.has(i))


func _t862_learn() -> void:
	var s := _state([1, 7, 73])
	var before: Array = s.actor(73).skill_ids.duplicate()
	await _page(32, 1, 1)
	_check("learn_frost", _learned(s.actor(73), [6154], before))
	for pg in [1, 3, 5, 7, 9]:
		s = _state([1, 7])
		s.set_variable(851, 1)  # 心魔、嘤雄两场加战出现的那一掷
		s.set_variable(852, 1)
		await _page(147, 1, pg)
		_check("learn_147_p%d" % pg, _has(s.actor(1), [6214]) and _has(s.actor(7), [6215]))
	s = _state([79])
	await _page(139, 19, 1)
	_check("learn_lingxiao", _has(s.actor(79), [2835]) and not s.actor(79).skill_ids.has(6213), s.actor(79).skill_ids.has(2835))
	s = _state([8, 9, 10, 11])
	await _page(189, 21, 2)
	_check("learn_wuyun", [8, 9, 10, 11].all(func(i): return _has(s.actor(i), [3920]) and not s.actor(i).skill_ids.has(3921)))
	s = _state([148])
	await _page(43, 23, 1)
	s.set_variable(20, 28)
	await _ce(9030)
	_check("learn_hollow_1", _has(s.actor(148), [10532]) and not s.actor(148).skill_ids.has(10538), s.actor(148).skill_ids)
	s.set_variable(1569, 1)
	await _ce(9030)
	_check("learn_hollow_all", _has(s.actor(148), [10529, 10533, 10534, 10535, 10537]) and not s.actor(148).skill_ids.has(10538), s.actor(148).skill_ids)
	await _ce(9031)
	_check("learn_cero", _has(s.actor(148), [10536]))
	s = _state([149])
	await _page(4, 74, 1)  # 选项指令去掉，直接按顺序走到能到的
	_check("learn_invoker_reworked", _reworked([10604, 10605, 10606, 10607, 10609, 10610, 10611, 10612]) and [10604, 10605, 10606, 10607, 10608, 10609, 10610, 10611, 10612].any(func(i): return s.actor(149).skill_ids.has(i)), s.actor(149).skill_ids)
	s = _state([56])
	await _ce(1303)
	_check("learn_repu", _has(s.actor(56), [5487, 5491, 5492, 5493]) and _reworked([5487, 5492, 5493]))
	s = _state([85, 45, 82, 108])
	_check("learn_by_level", _has(s.actor(85), [7312]) and _has(s.actor(45), [5546]) and _has(s.actor(82), [5546]) and _has(s.actor(108), [5684]))
	# 艾坤：公共事件 819 学新忘旧，一路升到顶，同时只有一个
	s = _state([3])
	var a := s.actor(3)
	var seen := {}
	for i in 40:
		s.set_variable(346, i)  # 信徒数
		await _ce(819, [0, 111, 411, 412, 318])
		var own: Array = range(4397, 4409).filter(func(k): return a.skill_ids.has(k))
		if own.size() == 1:
			seen[own[0]] = true
		if own.size() > 1:
			seen["双份"] = own
	_check("learn_dusk_chain", seen.size() == 12 and not seen.has("双份"), seen)
	# 九条科技：全队学、学新忘旧
	for i in 9:
		s = _state([1, 2])
		s.set_variable(206, 100000000)
		for item in range(925, 965):
			s.gain_item(item, 99999)
		await _ce(TECH_CE[i], [0, 111, 411, 412, 122, 355, 655])
		await _ce(TECH_CE[i], [0, 111, 411, 412, 122, 355, 655])
		var own: Array = range(TECH_BASE[i], TECH_BASE[i] + 10).filter(func(k): return s.actor(1).skill_ids.has(k))
		_check("learn_tech_%d" % TECH_CE[i], own == [TECH_BASE[i] + 1] and s.actor(2).skill_ids.has(TECH_BASE[i] + 1), own)
	s = _state([1, 2])
	await _spage(145, 5, 1)
	_check("learn_5560", _has(s.actor(1), [5560]) and _has(s.actor(2), [5560]))
	await _spage(148, 8, 1)
	_check("learn_5565", _has(s.actor(1), [5565]) and _has(s.actor(2), [5565]))


## 同 _page，另留脚本指令（全队学会写在脚本里的）
func _spage(map_id: int, ev_id: int, page: int) -> void:
	var list := []
	for e in XDB.map(map_id).events:
		if e is Dictionary and int(e.get("id", 0)) == ev_id:
			list = e.pages[page - 1].list.filter(func(c): return [0, 111, 411, 412, 355, 655].has(int(c.code))).duplicate(true)
	var h := Host.new()
	add_child(h)
	await MVInterpreter.new(h, map_id, ev_id, list).run()
	h.queue_free()


func _t862_cursed() -> void:
	var s := _state([79])
	var a := s.actor(79)
	a.learn_skill(6213)
	_check("cursed_not_learned", not a.skill_ids.has(6213))
	_check("cursed_event_hidden", XTianqiOldSkills.hides(64, 7) and not XTianqiOldSkills.hides(64, 6))
	a.skill_ids.append(6213)
	a.learn_skill(2835)
	var s2 := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState._become_current(s2)
	_check("cursed_stripped_on_load", not s2.actor(79).skill_ids.has(6213) and s2.actor(79).skill_ids.has(2835))


func _t862_casts() -> void:
	# 玛莎：会「风的秘密」时公共事件 945 有三成放出风旋术*秘；一次事件最多一段，不会自己带出自己
	var lg := _logic([21, 13], {21: [229]})
	var e = lg.enemies[0]
	var most := 0
	var total := 0
	for i in 200:
		var n := _hits(_bce(lg, 945), 4893, e)
		most = maxi(most, n)
		total += n
	_check("masha_secret", most == 1 and total > 30 and total < 100, [most, total])
	lg.state.set_variable(525, 9999)
	var c: Dictionary = XTianqiSkills.spec(4893).damage.conds[0]
	_check("masha_wind_capped", XTianqiSkills._cond(c, lg.state.actor(21), e) <= 1.3001, XTianqiSkills._cond(c, lg.state.actor(21), e))
	# 往世乐土／永世乐土：倒下时一株莲，全队回三成、对敌人造成回复量一半
	lg = _logic([85, 13, 21], {85: [7302]})
	e = lg.enemies[0]
	var mate := lg.state.actor(13)
	mate.tp = 0.0
	mate.hp = 0
	mate.add_state(1)
	var u := lg.state.actor(85)
	var hp0: float = e.hp
	var logs := lg.execute(u, XDB.rec("Skills", 7303), u)
	_check("lotus", mate.is_alive() and absf(mate.hp / float(mate.mhp) - 0.3) < 0.02 and mate.tp < 50.0 and e.hp < hp0 and e.hp >= hp0 - float(mate.mhp) * 0.5, [mate.hp, mate.mhp, hp0 - e.hp, _hits(logs, 7303)])
	# 魔法射击：三段＋最后溅射全体一次
	lg = _logic([85], {85: [7312, 7313]})
	e = lg.enemies[0]
	var l1 := _cast(lg, 85, 7313, e)
	var others := lg.enemies.filter(func(x): return not is_same(x, e))
	_check("magic_shot_splash", others.size() == 2 and _hits(l1, 7313, e) == 4 and others.all(func(x): return _hits(l1, 7313, x) == 1), [_hits(l1, 7313, e), others.map(func(x): return _hits(l1, 7313, x))])
	# 无人机：目标挂集群轰炸、自己挂火力优势，都是两回合百分比
	lg = _logic([56], {56: [5493, 5494]})
	e = lg.enemies[0]
	u = lg.state.actor(56)
	u.keep_unequippable = true
	e.add_param(2, 10000.0)
	var atk0: float = e.atk
	var l2 := lg.execute(u, XDB.rec("Skills", 5494), e)
	_check("drone", _hits(l2, 5494, e) == 5 and e.is_state_affected(959) and u.is_state_affected(957) and absf(e.atk / atk0 - 0.9) < 0.02, [_hits(l2, 5494, e), e.state_ids, u.state_ids, atk0, e.atk])
	# 祈求者：造成伤害时挂熔炉精灵，双防 −10%
	lg = _logic([149], {149: [10607]})
	e = lg.enemies[0]
	e.add_param(3, 10000.0)
	var def0: float = e.def
	_cast(lg, 149, 9956, e)
	_check("forge_spirit", e.is_state_affected(2779) and absf(e.def / maxf(1.0, def0) - 0.9) < 0.02, [def0, e.def, e.state_ids])
	# 裴钱：开战防御两回合
	var sg := _state([79])
	sg.actor(79).learn_skill(4379)
	var lgg := XBattleLogic.new()
	lgg.setup(2, sg)
	_check("peiqian_guard", sg.actor(79).is_state_affected(569), sg.actor(79).state_ids)
	# 追放与复制招：放出来的都是改写版
	_check("copies_reworked", _reworked([2836, 2837, 7313, 7314, 5494, 10536]), [2836, 2837, 7313, 7314, 5494, 10536].filter(func(i): return not XTianqiSkills.has(i)))


## 千刃乱雨：每段追加 3%，同一目标第 8、16 段多 20%；换个目标重新数；关开关只剩 3%
func _t862_burst() -> void:
	for on in [true, false]:
		XTianqiSkills.HIT_EXTRA_BURST = on
		XTianqiSkills.reload_table()
		var lg := _logic([45, 13], {45: [5546]})
		var a := lg.state.actor(45)
		var e = lg.enemies[0]
		var pct := []
		for i in 17:
			for x in lg.execute(a, XDB.rec("Skills", 1), e):
				if x is Dictionary and str(x.get("type", "")) == "hit" and float(x.get("hp", 0.0)) > 1000.0:
					pct.append(roundi(100.0 * float(x.get("hit_extra", 0.0)) / float(x.hp)))
		var want := []
		for i in pct.size():
			want.append(23 if on and i % 8 == 7 else 3)
		_check("burst_%s" % on, a.is_state_affected(1642) and pct.size() >= 9 and pct == want, pct)
	XTianqiSkills.HIT_EXTRA_BURST = true
	XTianqiSkills.reload_table()


## 全拿满：全队能学到的都学上，结算不再有额外乘区，角色桶照旧封顶
func _t862_caps() -> void:
	var team := [5560, 5565, 8101, 8102]
	for b in TECH_BASE:
		team.append(b + 9)
	var lg := _logic([1, 13], {1: team})
	var a := lg.state.actor(1)
	var conf := []
	for id in a.state_ids:
		for x in XDB.rec("States", id).get("effects", []):
			if x is Dictionary and str(x.get("phase", "")) == "confirm" and [1637, 1421, 1422].has(int(id)):
				conf.append(id)
	_check("no_confirm_mult", conf.is_empty() and not a.is_state_affected(1421) and not a.is_state_affected(1422) and a.is_state_affected(1637), a.state_ids)
	var bare := _logic([1, 13]).state.actor(1)
	var ratio := [2, 3, 4, 5, 6, 0].map(func(i): return snappedf(a.param(i) / float(maxi(1, bare.param(i))), 0.001))
	_check("team_params_modest", ratio.all(func(r): return r >= 1.0 and r <= 1.27), ratio)


func _t862_off() -> void:
	var s := _state([79])
	XTianqiOldSkills.ENABLED = false
	s.actor(79).learn_skill(6213)
	_check("off_learns_and_shows", s.actor(79).skill_ids.has(6213) and not XTianqiOldSkills.hides(64, 7))
	XTianqiOldSkills.ENABLED = true


func _t862_xiyou() -> void:
	var s := XState.new_game_blank(false)
	XState._become_current(s)
	var bad := []
	var raw: Array = XDB.table("Skills")
	for id in _all_ids():
		if not is_same(XDB.rec("Skills", id), raw[id]) and str(XDB.rec("Skills", id).note) != str(raw[id].note):
			bad.append(id)
	_check("xiyou_skills_raw", bad.is_empty() and not XTianqi.active(s), bad)
	_check("xiyou_states_raw", STATES.all(func(i): return str(XDB.rec("States", i).note) == str(XDB.table("States")[i].note) and str(XDB.rec("States", i).get("traits")) == str(XDB.table("States")[i].get("traits"))))
	var a := s.actor(79)
	a.learn_skill(6213)
	_check("xiyou_still_learns", a.skill_ids.has(6213) and not XTianqiOldSkills.hides(64, 7))
