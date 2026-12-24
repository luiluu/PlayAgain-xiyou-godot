extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
## T896：绿司机戴帽学到的心死如灰、天虎令对手的红尘一步（CE9022／9023，原版角色号错写成炭治郎）。
## 一、进阶到 3 阶再戴帽、脱帽，学到的都是改写版；二、炭治郎在不在队都不误学、不强放、不挂状态；天虎令在队照 14 个掷点领悟本人的招；
## 三、关开关和西游档原样。

const FOE_CODES := [0, 111, 411, 412, 318, 121, 339, 313]
const TIANHU_ALL := [7490, 7491, 7493, 7494, 7495, 7496, 7497, 7498, 7499, 7500, 7501, 7502, 7520]
const WRONG := [7490, 7491, 7492, 7493, 7494, 7495, 7496, 7498, 7499, 7501, 7502, 7520, 10506, 10507]


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_tianqi_t896_drift")
	seed(20261224)
	XTianqiSkills.reload_table()
	await _hat()
	await _tianhu()
	await _off_and_xiyou()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t896_drift", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _hat() -> void:
	var s := _state([2])
	var a := s.actor(2)
	for row in XAdvance.rows().filter(func(r): return int(r.actor) == 2):
		for id in row.learn:
			a.learn_skill(int(id))
	_check("advance_gives_hat", _has(a, [3790, 3792]))
	await _ce(689)
	_check("hat_on", _has(a, [3791, 3793]) and not _has(a, [3790]) and not _has(a, [3792]) and _reworked([3793]))
	var rec: Dictionary = XDB.rec("Skills", 3793)
	var note := str(rec.note)
	var pass_ids := [504, 4755, 4756, 4757, 4758, 4759, 4760]
	_check("hat_numbers", not note.contains("passiveHarmRi") and not note.contains("400%") and note.count("<passiveELUP06:") == 1 and note.contains("<passiveELUP06:10%>")
		and pass_ids.all(func(i): return note.contains("<SkillPass%04d:10%%>" % i)), note)
	_check("hat_card", not note.contains("55%") and XTianqiSkills.desc_lines(XTianqiSkills.spec(3793)).size() == 2)
	await _ce(690)
	_check("hat_off", _has(a, [3790, 3792]) and not _has(a, [3793]))


## 14 个掷点挨个跑一遍（122 不跑，掷点自己写）
func _rolls(s: XState) -> void:
	for sw in range(2241, 2255):
		s.set_switch(sw, false)
	for i in range(1, 15):
		s.set_variable(1166, i)
		await _ce(9022, FOE_CODES)


func _tianhu() -> void:
	for lineup in [[147], [147, 93]]:
		var s := _state(lineup)
		var before: Array = s.actors[93].skill_ids.duplicate() if s.actors.has(93) else []
		await _rolls(s)
		var after: Array = s.actors[93].skill_ids if s.actors.has(93) else []
		var tiger: Array = s.actors[104].skill_ids if s.actors.has(104) else []
		_check("no_leak_%s" % str(lineup), after == before and not TIANHU_ALL.any(func(i): return tiger.has(i)) and range(2241, 2255).all(func(k): return not s.switch(k)), after)
	var s2 := _state([147, 104, 93])
	await _rolls(s2)
	_check("tiger_learns_own", _has(s2.actor(104), TIANHU_ALL.filter(func(i): return i != 7492)) and not s2.actor(104).skill_ids.has(10506) and not s2.actor(104).skill_ids.has(10507), s2.actor(104).skill_ids)
	_check("tanjiro_clean", not WRONG.any(func(i): return s2.actor(93).skill_ids.has(i)))
	# 指令表里不剩强放、挂状态、攒剑思，也没有炭治郎
	var list: Array = XBattleCommonEvent.command_list(9022, XDB.rec("CommonEvents", 9022))
	_check("foe_list_learn_only", not list.any(func(c): return int(c.code) in [339, 313] or (int(c.code) == 122 and int(c.parameters[0]) != 1166) or (int(c.code) == 318 and int(c.parameters[1]) != 104) or (int(c.code) == 318 and int(c.parameters[3]) == 7492)))
	_check("foe_chain_empty", XBattleCommonEvent.command_list(9023, XDB.rec("CommonEvents", 9023)).size() == 1)
	# 冉冉纤尘：判的是刚掷的 1169，线 20
	for ce in [1406, 1407]:
		var own: Array = XBattleCommonEvent.command_list(ce, XDB.rec("CommonEvents", ce))
		var tests: Array = own.filter(func(c): return int(c.code) == 111 and int(c.parameters[0]) == 1 and [1168, 1169].has(int(c.parameters[1])))
		_check("chain_20_%d" % ce, tests.size() == 1 and tests[0].parameters.map(func(x): return int(x)) == [1, 1169, 0, 20, 2] and own.any(func(c): return int(c.code) == 122 and int(c.parameters[0]) == 1169), tests)
	_check("chain_card", _reworked([7502]) and XTianqiSkills.desc_lines(XTianqiSkills.spec(7502)).all(func(t): return str(t).contains("20%")))
	# 停用的胡桃 10070：固定系数、没有 0～99 随机，八段
	var burst: Dictionary = XDB.rec("Skills", 10070)
	_check("hutao_burst", _reworked([10070]) and not str(burst.damage.get("formula", "")).contains("random") and not str(burst.damage.get("formula", "")).contains("6666666") and int(burst.yepEffects) == 8, [burst.yepEffects, burst.damage.get("formula")])
	_check("own_event_kept", XBattleCommonEvent.command_list(1406, XDB.rec("CommonEvents", 1406)).any(func(c): return int(c.code) == 339))


func _off_and_xiyou() -> void:
	_state([147, 104])
	var raw: Array = XDB.table("CommonEvents")
	XTianqiOldSkills.ENABLED = false
	_check("off_original", XTianqiOldSkills.edit(9022, raw[9022].list) == raw[9022].list and XTianqiOldSkills.edit(9023, raw[9023].list) == raw[9023].list)
	XTianqiOldSkills.ENABLED = true
	var s := XState.new_game_blank(false)
	XState._become_current(s)
	_check("xiyou_original", not XTianqi.active(s) and [689, 690, 1406, 1407, 9022, 9023].all(func(i): return XBattleCommonEvent.command_list(i, raw[i]) == raw[i].list)
		and str(XDB.rec("Skills", 3793).note) == str(XDB.table("Skills")[3793].note))
