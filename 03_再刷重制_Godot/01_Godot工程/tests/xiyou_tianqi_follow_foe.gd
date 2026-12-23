extends "res://tests/xiyou_tianqi_weak_b2.gd"
## T855 修：给己方放的招后面接的单体攻击打敌人（XTianqiSkills.FOLLOW_FOE）。夹具沿用批 2 的，_run 只跑这里的。
## 查表主招给己方、追加是单体攻击的共三人十行，逐招实跑改前（开关关）改后；另扫全表，防以后新加的行又落到同一个坑里没人测。
const CASES := [
	{"id": 61, "learn": [5525, 5527, 5528, 5522, 5526], "mains": [5525, 5527, 5528], "cast": 5526},
	{"id": 39, "learn": [1112, 1113, 1114], "mains": [1112], "cast": 1114},
	{"id": 81, "learn": [4825, 4826, 4827, 4828, 4829, 4830, 4832], "mains": [4825, 4826, 4827, 4828, 4829, 4830], "cast": 4833, "whole": true},
]


## 批 2 的夹具开战时没给随机种子（每次跑的暴击、浮动都不同），加血后又没刷新能力值缓存（出手时还读原血 1667）：
## 两样凑一起就时死时活、断言时红时绿。这里固定种子并当场刷新（T855）
func _state(lineup: Array) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	s.orb_seed = 1222  # 浸染（T839）入队时按存档种子掷本命词条，个别词条会多带一段追加：先固定再入队（同 weak_b1）
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	return s


func _logic(lineup: Array) -> XBattleLogic:
	var s := _state(lineup)
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create("0000000020261222"))
	for a in lg.actors:
		a.change_level(99)
		a.param_refresh()
	for e in lg.enemies:
		e.add_param(0, 1.0e12)
		e.param_refresh()
		e.hp = e.mhp
	return lg


func _run() -> void:
	XMessageBox.auto = true
	seed(20261222)
	_check("switch_default", XTianqiSkills.FOLLOW_FOE)
	_scan()
	for c in CASES:
		for m in c.mains:
			_one(c, int(m))
	_keeps()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 这一招打中了谁：[打到敌人几段, 打到自己人几段, 自己人掉了多少血]
func _tally(lg: XBattleLogic, logs: Array, cast: int) -> Array:
	var at := -1
	for i in logs.size():
		if logs[i] is Dictionary and logs[i].get("type") == "action" and int(logs[i].skill.id) == cast:
			at = i
	if at < 0:
		return [0, 0, 0]
	var out := [0, 0, 0]
	for l in logs.slice(at):
		if l is Dictionary and l.get("type") == "hit" and int(l.get("skill", {}).get("id", 0)) == cast:
			if l.target.is_actor():
				out[1] += 1
				out[2] += maxf(0.0, float(l.get("hp", 0.0)))
			else:
				out[0] += 1
	return out


func _one(c: Dictionary, main: int) -> void:
	var got := {}
	for on in [false, true]:
		XTianqiSkills.FOLLOW_FOE = on
		var lg := _logic([int(c.id), 1, 2])
		var a: XActor = lg.state.actor(int(c.id))
		_learn(a, c.learn)
		_fresh(lg)
		a.cooldowns.clear()
		var sk := XDB.rec("Skills", main)
		var t = a if int(sk.scope) == 11 else lg.state.actor(1)
		if int(sk.scope) in [9, 10]:
			t = lg.state.actor(1)
			t.hp = 0.0
			t.add_state(1)
		got[on] = _tally(lg, _act(lg, a, main, t), int(c.cast))
		lg.end_battle(0)
	XTianqiSkills.FOLLOW_FOE = true
	if bool(c.get("whole", false)):  # 81 号：口含先天的序列自己打全体敌人，改前就没错，改后一样
		_check("before_%d_%d_already_foes" % [c.id, main], got[false] == got[true], got[false])
	else:
		_check("before_%d_%d_hits_own_side" % [c.id, main], got[false][1] > 0 and got[false][0] == 0, got[false])
	_check("after_%d_%d_hits_foe" % [c.id, main], got[true][0] > 0 and got[true][1] == 0, got[true])


## 全表：主招给己方、追加是单体攻击的只有上面那些；反过来（主招打敌、追加是给己方的单体招）一行都没有
func _scan() -> void:
	XTianqiSkills.spec(1)
	var known := []
	for c in CASES:
		for m in c.mains:
			known.append([int(m), int(c.cast)])
	var foe := []
	var own := []
	var rows := []
	for k in XTianqiSkills._skills:
		for r in XTianqiSkills.spec(int(k)).get("follow", []):
			rows.append([int(k), r])
	for a in XTianqiSkills.data().actors.values():
		for r in a.get("follow", []):
			for k in r.get("on", []):
				rows.append([int(k), r])
	for x in rows:
		var ms := int(XDB.rec("Skills", x[0]).get("scope", 0))
		var cid := int(x[1].get("cast", x[0]))
		var cs := int(XDB.rec("Skills", cid).get("scope", 0))
		if ms >= 7 and cs == 1:
			foe.append([x[0], cid])
		if ms in [1, 2, 3, 4, 5, 6] and cs in [7, 9, 10, 11]:
			own.append([x[0], cid])
	_check("scan_known_rows", foe.size() == known.size() and foe.all(func(p): return known.has(p)), foe)
	_check("scan_no_reverse", own.is_empty(), own)


## 不该动的：主招打敌人时追加仍打同一个人；行动里已打过敌人就用它；没有活着的敌人就不追加
func _keeps() -> void:
	var lg := _logic([57, 1, 2])
	var a: XActor = lg.state.actor(57)
	var e: Array = lg.enemies
	var cast := XDB.rec("Skills", 5526)
	_check("touched_foe_first", XTianqiSkills._follow_foes(lg, a, cast, [a, e[1]]) == [e[1]])
	var pick: Array = XTianqiSkills._follow_foes(lg, a, cast, [a])
	_check("else_normal_pick", pick.size() == 1 and lg.enemies.has(pick[0]), pick.size())
	lg.end_battle(0)
	var heads := []
	for on in [false, true]:
		XTianqiSkills.FOLLOW_FOE = on
		seed(77)  # 建档也会掷随机，种子要放在建档前，两轮才走同一条流
		var l2 := _logic([48, 1, 2])
		var b: XActor = l2.state.actor(48)
		_learn(b, [1212])
		_fresh(l2)
		b.cooldowns.clear()
		var logs := _act(l2, b, 1212, l2.enemies[1])
		heads.append(logs.filter(func(l): return l is Dictionary and l.get("type") in ["action", "hit"]).map(func(l): return [l.type, int(l.get("skill", {}).get("id", 0)), l2.enemies.find(l.get("target"))]))
		l2.end_battle(0)
	XTianqiSkills.FOLLOW_FOE = true
	_check("foe_main_unchanged", heads[0] == heads[1] and heads[0].size() > 2, [heads[0].size(), heads[1].size()])
