extends Node
## T1030：术式精研三本在启封每本让宿傩攻击招伤害 +5%；卡面不再写术式威力，空间斩、次元斩照实际段数写。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const BOOKS := [10247, 10248, 10249]
var checks: Array = []
var passed := 0
const HITTING := [10229, 10230, 10231, 10232, 10233, 10236, 10237, 10238]


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, got = null) -> void:
	checks.append(name)
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", got)


func _card(id: int) -> String:
	return "\n".join(Array(str(XDB.rec("Skills", id).get("note", "")).split("\n")).filter(func(l): return l.contains("pos=APs")))


func _shown(sk: Dictionary) -> String:
	return "\n".join(XHelpCard.content(sk).map(func(r): return str(r[0])))


func _mult(a: XActor, id: int) -> float:
	var m := 1.0
	for c in XTianqiSkills.data().actors["172"].conds:
		if (not c.has("skills") or (c.skills as Array).has(float(id))) and XTianqiSkills.owns(a, c.need_skill):
			m *= float(c.mult)
	return m


func _run() -> void:
	var kit := Kit.new("xiyou_t1030_sukuna_refine")
	XState.current = Kit.new_game()
	var a: XActor = XState.current.actor(XSukuna.ACTOR)
	a.learn_skill(10239)
	for id in range(10229, 10250):
		_check("card.no_power.%d" % id, not _card(id).contains("术式威力") and not (id in [10234, 10235] and _card(id).contains("真实伤害")), _card(id))
	for b in BOOKS:
		for id in HITTING:
			_check("card.names.%d.%d" % [b, id], _card(b).contains(str(XDB.rec("Skills", id).name)), _card(b))
		_check("card.pct.%d" % b, _card(b).contains("伤害 +5%"), _card(b))
	for pair in [[10234, [1.0, 2.0, 2.0]], [10235, [1.0, 2.0, 3.0]]]:
		_check("terminal.hits.%d" % pair[0], XSukuna.tq_terminal_hits(pair[0]) == pair[1], XSukuna.tq_terminal_hits(pair[0]))
		_check("terminal.card.%d" % pair[0], _card(pair[0]).contains(" ×1、×2、×%d" % int(pair[1][2])), _card(pair[0]))
	for id in [10234, 10235, 10247, 10248, 10249]:  # 实机帮助卡（XHelpCard）取文字：备注标签拼出来的行也算
		var shown := _shown(XDB.rec("Skills", id))
		_check("help.clean.%d" % id, shown != "" and not shown.contains("真实伤害") and not shown.contains("术式威力"), shown)
	for pair in [["weapon", 402, "跳跃者("], ["weapon", 426, "碎骨("]]:
		var shown := "\n".join(XHelpCard.detail_rows(XGear.template(pair[0], pair[1]), 500.0).map(func(r): return str(r[0])))
		_check("help.gear.%d" % pair[1], shown != "" and not shown.contains("真实伤害") and not shown.contains(pair[2]), shown)
	for id in [10234, 10235]:
		_check("terminal.not_true.%d" % id, not XSukuna.true_hit(a, XDB.rec("Skills", id)))
	var other: XActor = XState.current.actor(1)
	for b in BOOKS:
		other.learn_skill(b)
	_check("other.no_cond", not XTianqiSkills.data().actors.get("1", {}).get("conds", []).any(func(c): return BOOKS.has(int(c.get("need_skill", 0)))))
	for b in BOOKS:
		a.learn_skill(b)
	var back: XState = kit.roundtrip()
	_check("save.keeps_books", BOOKS.all(func(b): return back.actor(XSukuna.ACTOR).skill_ids.has(b)), back.actor(XSukuna.ACTOR).skill_ids)
	XState.current = back
	a = back.actor(XSukuna.ACTOR)
	for b in BOOKS:
		a.forget_skill(b)
	for id in HITTING:
		_check("mult.none.%d" % id, is_equal_approx(_mult(a, id), 1.2), _mult(a, id))
	for n in BOOKS.size():
		a.learn_skill(BOOKS[n])
		for id in HITTING:
			_check("mult.%d.%d" % [n + 1, id], is_equal_approx(_mult(a, id), 1.2 * pow(1.05, n + 1)), _mult(a, id))
	XTianqiBase.TUNE_T1030 = false
	XTianqiSkills.reload_table()
	_check("off.mult", is_equal_approx(_mult(a, 10229), 1.2), _mult(a, 10229))
	_check("off.card", _card(10247).contains("术式威力"), _card(10247))
	XTianqiBase.TUNE_T1030 = true
	XTianqiSkills.reload_table()
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1030_sukuna_refine", "passed": passed, "total": checks.size()}))
	get_tree().quit.call_deferred(0 if passed == checks.size() else 1)
