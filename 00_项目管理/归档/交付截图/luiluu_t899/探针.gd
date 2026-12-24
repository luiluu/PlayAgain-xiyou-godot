extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
func _p(a) -> Array:
	var o := []
	for i in 8: o.append(roundi(a.param(i)))
	return o
func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("tmp_t899_probe")
	seed(20261223)
	XTianqiSkills.reload_table()
	_state([142])
	var q := XState.current.actor(142)
	q.learn_skill(10110)
	var b := _p(q)
	await _ce(9039, [111, 411, 412, 0, 122, 317])
	print("P 9039 ", b, " -> ", _p(q), " v1540=", XState.current.vars.get(1540) if "vars" in XState.current else "?")
	for row in [[0, 5691], [0, 5624], [0, 2094], [0, 7059], [0, 6275], [0, 6270], [0, 6271], [0, 6272], [0, 1016], [0, 521], [0, 5622]]:
		var sid: int = row[1]
		var id := int(XTianqiSkills.spec(sid).get("actor", 0))
		if id == 0:
			print("P ", sid, " 无角色号"); continue
		var lg := _logic([id, 28], {id: [sid, 7053]})
		var a := lg.state.actor(id)
		var m := lg.state.actor(28)
		var e = lg.enemies[0]
		var pa := _p(a); var pm := _p(m); var pe := _p(e)
		_cast(lg, id, sid, e)
		print("P ", sid, " 角色", id, "\n  自己 ", pa, "->", _p(a), a.state_ids, "\n  队友 ", pm, "->", _p(m), m.state_ids, "\n  敌 ", pe, "->", _p(e), e.state_ids)
	kit.teardown()
	get_tree().quit.call_deferred(0)
