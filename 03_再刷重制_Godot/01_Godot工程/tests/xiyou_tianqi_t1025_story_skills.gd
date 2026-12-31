extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
## T1025 启封补招专项：103 九尾模式＋大玉螺旋丸（55 级）、148 卍解-真月牙天冲（会半完全状态就补学）、
## 88 进阶三、四拷贝的最大魔法门槛（3.5 万、4 万，嵌套调用也认）；西游档照旧；181、182 图鉴备注读得到

const COPIES := [5892, 5907, 5914, 5925, 5923]


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_tianqi_t1025_story_skills")
	XTianqiSkills.reload_table()
	_minato()
	_ichigo()
	await _kakashi()
	_notes()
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
	var a: XActor = _state([148]).actor(148)
	XTianqiSkills.sync_learn(a)
	_check("ichigo_without_hollow", not a.skill_ids.has(10528), a.skill_ids)
	a.learn_skill(10537)
	var lg := XBattleLogic.new()
	lg.setup(2, XState.current, XBattleRandom.create("0000000000001025"))
	_check("ichigo_battle_start", a.skill_ids.has(10528), a.skill_ids)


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
	for row in [[1617, 35000, "3.5万"], [1618, 40000, "4万"]]:
		var a: XActor = _state([88]).actor(88)
		var list := _nested(row[0])
		_check("copy_%d_nested" % row[0], _mp_line(list) == row[1] and str(list).contains("需求" + row[2]), _mp_line(list))
		var codes := KEEP_CODES.filter(func(c): return c != 115)   # 选项去掉后五个分支挨个跑一遍
		_set_mp(a, row[1] - 1)
		await _ce(row[0], codes)
		_check("copy_%d_below" % row[0], not COPIES.any(func(i): return a.skill_ids.has(i)), [a.param(1), a.skill_ids.duplicate()])
		_set_mp(a, row[1])
		await _ce(row[0], codes)
		_check("copy_%d_at_line" % row[0], COPIES.all(func(i): return a.skill_ids.has(i)), [a.param(1), a.skill_ids.duplicate()])


func _notes() -> void:
	_state([1])
	var was = XTianqiPlaceholders.unlock_override
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	for id in [181, 182]:
		var rows: Array = XTianqiActorNotes.lines_of(id)
		_check("note_%d" % id, rows.size() == 2 and rows.all(func(t): return str(t).ends_with("。") and str(t).length() <= 57), rows)
	XTianqiPlaceholders.unlock_override = was


func _xiyou() -> void:
	var s := XState.new_game(3, 88, [103, 148])
	XState._become_current(s)
	s.actor_max_level = 99
	for id in [103, 148]:
		s.actor(id).change_level_mv(80)
	s.actor(148).learn_skill(10537)
	XTianqiSkills.sync_learn(s.actor(148))
	_check("xiyou_learn_same", not s.actor(103).skill_ids.has(7088) and not XTianqiSkills.cards_on(), s.actor(103).skill_ids)
	_check("xiyou_copy_same", _mp_line(_nested(1617)) == 50000 and _mp_line(_nested(1618)) == 80000, [_mp_line(_nested(1617)), _mp_line(_nested(1618))])
