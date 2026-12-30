extends Node
## 天启篇弱者专属词条卡 1B（T856：14 关羽「偃月拖刀」、18 雪清寒「踏雪」、28 桑克莱「战象分三砸」、49 疾风丸「致残太刀」、53 艾瑞塔「吞咒天罚」）专项。
## 设计稿 v0.6 第四～六节；「场上标记」共用件 XTianqiWeakMarks。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const GUAN := 14
const XUE := 18
const SANG := 28
const JI := 49
const AI := 53

var results: Array = []


## 命中、闪避、再次释放固定，其余抽样照原来
class RollLogic extends XBattleLogic:
	var recast := false
	var dodger = null  # 这个人必定躲开（T882）
	var resist := 0  # 这个状态谁都挂不上（T882）
	var answer = null  # 挨了娜莎传电的人立刻还一手（T882）：{u 谁, skill 用什么}
	var answer_segs := []  # 还手前后元素效果记下的段数
	func item_hit(u: XBattler, skill: Dictionary, t: XBattler) -> float:
		return 0.0 if dodger != null and is_same(t, dodger) else super(u, skill, t)
	func state_rate(b: XBattler, id: int) -> float:
		return 0.0 if id == resist else super(b, id)
	func _segs() -> int:
		var fx := XTianqiElementEffects._fx(self)
		var n := 0
		for f in fx.get("frames", []) + fx.get("loose", []):
			n += f.get("segs", []).size()
		return n
	func apply(u: XBattler, skill: Dictionary, t: XBattler) -> Dictionary:
		var r := super(u, skill, t)
		if answer != null and is_same(t, answer.u) and is_same(u, answer.target) and XTianqiWeakAffix.kind(self) != XTianqiWeakAffix.ROOT:
			var x = answer
			answer = null
			var n0 := _segs()
			super.apply(x.u, x.skill, u)
			answer_segs = [n0, _segs()]
		return r
	func _float(tag: String) -> float:
		var v := super(tag)
		match tag:
			"tianqi_affix_recast": return 0.0 if recast else 0.999
			"tianqi_skill_follow": return 0.0
			"hit": return 0.0
			"evade", "eva", "mev", "counter", "reflect", "crit", "critical": return 0.999
		return v


func _ready() -> void:
	XTianqiBalance.data()["combat_rules"]["base_damage"] = 0.13  # 同 b2 专项：测机制不测 K，木桩别一击就死
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	XTianqiJinran.ENABLED = false  # 浸染器灵随机跟打一下，会混进段数（同 T839 撤专武专项）
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_weak_b1b")
	XMessageBox.auto = true
	seed(20261222)
	_marks()
	_table()
	_guan()
	_xue()
	_sang()
	_ji()
	_ai()
	for row in [[GUAN, "w14", 322], [XUE, "w18", 689], [SANG, "w28", 5421], [JI, "w49", 1229], [AI, "w53", 2058]]:
		_common(row[0], row[1], row[2])
	XTianqiWeakAffix.test_entries.clear()
	_check("all_ran", results.size() >= 129, results.size())  # 中途脚本报错会少跑一段，不能当全过
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", str(r.detail).left(400))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 夹具 ----

func _logic(lineup: Array, troop := 144) -> RollLogic:
	seed(20261222)  # 开局的随机装备、抽样都固定，关着和没戴才能逐条比
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	var lg := RollLogic.new()
	lg.setup(troop, s, XBattleRandom.create("t856"))
	for a in lg.actors:
		a.change_level(99)
		a.param_refresh()
	for e in lg.enemies:
		e.hidden = false
		e.add_param(0, 1e12)
		e.hp = e.mhp
	return lg


func _on(key: String) -> void:
	var e: Dictionary = XTianqiWeakAffix.data().get("entries", {}).get(key, {}).duplicate(true)
	e.enabled = true
	XTianqiWeakAffix.test_entries[key] = e


## reshape 没改写返回空：补回原招原目标，断言好写
func _reshape(lg, u, skill, targets: Array) -> Dictionary:
	var r := XTianqiWeakAffix.reshape(lg, u, skill, targets)
	return r if not r.is_empty() else {"skill": skill, "targets": targets, "logs": []}


func _off(key: String) -> void:
	var e: Dictionary = XTianqiWeakAffix.data().get("entries", {}).get(key, {}).duplicate(true)  # T900 起表里默认开，关要显式写关
	e.enabled = false
	XTianqiWeakAffix.test_entries[key] = e


func _exclusive(a: XActor, key: String) -> void:
	a.keep_unequippable = true
	while a.equips.size() <= 1:
		a.equips.append(null)
	for i in a.equips.size():
		a.equips[i] = null  # 开局随机装备会带多打一段、暗觞这类，专项里全摘掉
	var inst := {"kind": "weapon", "base": 1, "etypeId": 1, "name": "测试兵器", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "wtypeId": 1}
	if key != "":
		inst[XTianqiWeakAffix.ITEM_KEY] = {"key": key}
	a.equips[0] = inst
	a.param_mark_dirty()
	a.param_refresh()


func _recast_gear(a: XActor) -> void:
	a.equips[1] = {"kind": "armor", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3,
		"tianqi_affixes": [{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}]}
	a.param_mark_dirty()
	a.param_refresh()


func _ready_actor(lg: RollLogic, id: int, skills: Array, key: String) -> XActor:
	var a: XActor = lg.state.actor(id)
	for sid in skills:
		if not a.skill_ids.has(int(sid)):
			a.learn_skill(int(sid))
	_exclusive(a, key)
	if key != "":
		_on(key)
	return a


func _act(lg: RollLogic, u: XActor, id: int, t = null, heal := true) -> Array:
	u.mp = u.mmp
	u.tp = 100
	u.cooldowns.clear()
	if heal:
		for e in lg.enemies:
			if e.is_state_affected(1):
				e.remove_state(1)
			e.hp = e.mhp
	return lg.act(u, XDB.rec("Skills", id), t)


func _next_turn(lg: RollLogic) -> void:
	XTianqiWeakAffix.turn_end(lg)
	lg.turn += 1
	XTianqiWeakAffix.turn_begin(lg)


func _hits(logs: Array, u, t = null) -> int:
	return logs.filter(func(l): return l is Dictionary and str(l.get("type", "")) == "hit" and is_same(l.get("user"), u) and (t == null or is_same(l.get("target"), t)) and not bool(l.get("missed", false))).size()


func _texts(logs: Array) -> String:
	return "｜".join(logs.filter(func(l): return l is Dictionary and l.get("type") == "battle_text").map(func(l): return str(l.text)))


## 再次释放那一遍的「行动」记录里带着换过的招
func _recast_skill(logs: Array) -> Dictionary:
	for l in logs:
		if l is Dictionary and l.get("type") == "action" and bool(l.get("recast", false)):
			return l.skill
	return {}


func _recast_hits(logs: Array, u, t = null) -> int:
	for i in logs.size():
		if logs[i] is Dictionary and logs[i].get("type") == "action" and bool(logs[i].get("recast", false)):
			var end := i + 1
			while end < logs.size() and not (logs[end] is Dictionary and logs[end].get("type") == "action"):
				end += 1
			return _hits(logs.slice(i, end), u, t)
	return 0


## 选完目标那一刻换出来的招（不真打）
func _shape(lg: RollLogic, u: XActor, id: int, targets: Array) -> Dictionary:
	var sk := XTianqiWeakAffix.skill_view(XDB.rec("Skills", id), u)
	XTianqiWeakAffix.root_begin(lg, u, sk)
	XTianqiWeakAffix.root_skill(lg, sk)
	XTianqiWeakAffix._frame(lg).main = targets[0]
	var r := _reshape(lg, u, sk, targets)
	XTianqiWeakAffix.root_end(lg)
	return r


func _f(a, b, sk: Dictionary) -> float:
	return XTianqiSkills.formula(a, b, sk)


func _near(x: float, y: float) -> bool:
	return absf(x - y) <= maxf(1.0, absf(y)) * 0.002


# ---- 表 ----

func _table() -> void:
	var names := {"w14": "偃月拖刀", "w18": "踏雪", "w28": "战象分三砸", "w49": "致残太刀", "w53": "吞咒天罚"}
	for k in names:
		var e := XTianqiWeakAffix.entry(k)
		_check("table_%s" % k, str(e.get("name", "")) == names[k] and bool(XTianqiWeakAffix.data().entries[k].get("enabled", false)) and str(e.get("card", "")).length() > 10 and XTier.is_weak(int(e.actor)), e.get("name"))
	var st := XDB.rec("States", 10838)
	_check("state_cripple", str(st.get("name", "")) == "致残" and (st.traits as Array).size() == 1 and int(st.traits[0].dataId) == 6 and is_equal_approx(float(st.traits[0].value), 0.9), st.get("traits"))


func _marks() -> void:
	var lg := _logic([XUE, 1, 2])
	var a := _ready_actor(lg, XUE, [], "w18")
	var e: XEnemy = lg.enemies[0]
	var e2: XEnemy = lg.enemies[1]
	_check("mark_put", XTianqiWeakMarks.put(lg, a, "w18", e, 2) and XTianqiWeakMarks.put(lg, a, "w18", e2, 1) and XTianqiWeakMarks.list(lg, a, "w18").size() == 2)
	_check("mark_refresh_one", XTianqiWeakMarks.put(lg, a, "w18", e, 2) and XTianqiWeakMarks.left(lg, a, "w18", e) == 2)
	XTianqiWeakMarks.tick(lg, a, "w18")
	_check("mark_tick", XTianqiWeakMarks.left(lg, a, "w18", e) == 1 and not XTianqiWeakMarks.has(lg, a, "w18", e2))
	_check("mark_take_once", XTianqiWeakMarks.take(lg, a, "w18", e) and not XTianqiWeakMarks.take(lg, a, "w18", e))
	XTianqiWeakMarks.put(lg, a, "w18", e, 3)
	e.hp = 0.0
	lg._die(e)
	XTianqiWeakMarks.prune(lg, a, "w18")
	e.remove_state(1)
	e.hp = e.mhp
	_check("mark_dead_dropped", not XTianqiWeakMarks.has(lg, a, "w18", e))
	_check("mark_dead_not_put", not XTianqiWeakMarks.put(lg, a, "w18", null, 3))
	_off("w18")
	lg.end_battle(0)


# ---- 14 关羽 ----

func _guan() -> void:
	var lg := _logic([GUAN, 1, 2])
	var a := _ready_actor(lg, GUAN, [322, 86], "w14")
	var e: XEnemy = lg.enemies[0]
	e.hp = e.mhp * 0.5  # 两条血线都不满足
	_check("guan_no_stock_no_shape", not (_shape(lg, a, 322, [e]).skill as Dictionary).has(XTianqiWeakAffix.SHAPE))
	var plain322 := _f(a, e, XDB.rec("Skills", 322))
	var plain86 := _f(a, e, XDB.rec("Skills", 86))
	var g := _act(lg, a, 2, a, false)
	_check("guan_guard_gives", XTianqiWeakAffix.badges(lg, a) == ["拖刀"] and _texts(g).contains("拖刀"), _texts(g))
	var r := _shape(lg, a, 322, [e])
	_check("guan_322_doubles", _near(_f(a, e, r.skill), plain322 * 2.0), [plain322, _f(a, e, r.skill)])
	_check("guan_used_up", XTianqiWeakAffix.badges(lg, a).is_empty() and not (_shape(lg, a, 322, [e]).skill as Dictionary).has(XTianqiWeakAffix.SHAPE))
	_act(lg, a, 2, a, false)
	_check("guan_once_per_turn", XTianqiWeakAffix.badges(lg, a).is_empty())
	_next_turn(lg)
	_act(lg, a, 2, a, false)
	r = _shape(lg, a, 86, [e])
	_check("guan_86_doubles", _near(_f(a, e, r.skill), plain86 * 2.0), [plain86, _f(a, e, r.skill)])
	# 本来就满足血线：不再翻一次
	_next_turn(lg)
	_act(lg, a, 2, a, false)
	e.hp = e.mhp
	var full := _f(a, e, XDB.rec("Skills", 322))
	r = _shape(lg, a, 322, [e])
	_check("guan_no_quadruple", _near(_f(a, e, r.skill), full) and _near(full, plain322 * 2.0), [full, _f(a, e, r.skill)])
	# 别的招也把拖刀用掉
	_next_turn(lg)
	_act(lg, a, 2, a)
	_act(lg, a, 1, e)
	_check("guan_other_skill_consumes", XTianqiWeakAffix.badges(lg, a).is_empty())
	# 到下回合结束没用就清
	_next_turn(lg)
	_act(lg, a, 2, a)
	_next_turn(lg)
	_check("guan_lasts_next_turn", XTianqiWeakAffix.badges(lg, a) == ["拖刀"])
	_next_turn(lg)
	_check("guan_expires", XTianqiWeakAffix.badges(lg, a).is_empty())
	# 再次释放：照首放翻倍重放，不另占一份、不再给
	_recast_gear(a)
	lg.recast = true
	_act(lg, a, 2, a)
	var logs := _act(lg, a, 86, e)
	_check("guan_recast_keeps_double", (_recast_skill(logs).get(XTianqiWeakAffix.SHAPE, {}) as Dictionary).has("force") and _recast_hits(logs, a) == 1, [_recast_skill(logs).get(XTianqiWeakAffix.SHAPE), _recast_hits(logs, a)])
	lg.recast = false
	_off("w14")
	lg.end_battle(0)


# ---- 18 雪清寒 ----

func _xue() -> void:
	var lg := _logic([XUE, 1, 2])
	var a := _ready_actor(lg, XUE, [689, 194, 324, 814], "w18")
	if a.skill_ids.has(1800):
		a.forget_skill(1800)
	var foes: Array = lg.enemies
	var logs := _act(lg, a, 689)
	_check("xue_marks_all", XTianqiWeakMarks.list(lg, a, "w18").size() == 4 and XTianqiWeakAffix.badges(lg, foes[1]) == ["雪痕 3"], XTianqiWeakAffix.badges(lg, foes[1]))
	_check("xue_no_follow", not logs.any(func(l): return l is Dictionary and l.get("type") == "action" and int(l.get("skill", {}).get("id", 0)) == 814) and _hits(logs, a) == 4, _hits(logs, a))  # 冰锥雨每个敌人一段（T865 收掉多打的那一段）
	logs = _act(lg, a, 194, foes[0])
	_check("xue_crush_segs", _hits(logs, a, foes[0]) == 1 + 4 and _hits(logs, a, foes[1]) == 1 and _hits(logs, a, foes[3]) == 1, [_hits(logs, a, foes[0]), _hits(logs, a, foes[1])])
	_check("xue_only_main_crushed", not XTianqiWeakMarks.has(lg, a, "w18", foes[0]) and XTianqiWeakMarks.list(lg, a, "w18").size() == 3)
	logs = _act(lg, a, 194, foes[1])
	_check("xue_once_per_turn", _hits(logs, a, foes[1]) == 1 and XTianqiWeakMarks.has(lg, a, "w18", foes[1]))
	_next_turn(lg)
	logs = _act(lg, a, 194, foes[0])
	_check("xue_no_mark_no_crush", _hits(logs, a) == 1)
	logs = _act(lg, a, 814, foes[1])
	_check("xue_814_crushes", _hits(logs, a, foes[1]) == 4 + 4 and _hits(logs, a, foes[2]) == 1, [_hits(logs, a, foes[1]), _hits(logs, a, foes[2])])
	var c := XTianqiWeakB1B.snow_cast(a, 4, 60)
	var want: float = 0.6 * (a.atk + a.agi) / (0.9 * (a.atk + a.agi)) * _f(a, foes[0], XDB.rec("Skills", 814))
	_check("xue_seg_60pct", _near(_f(a, foes[0], c), want), [_f(a, foes[0], c), want])
	_next_turn(lg)
	_check("xue_turns_left", XTianqiWeakMarks.left(lg, a, "w18", foes[2]) == 1)
	_next_turn(lg)
	_check("xue_expires", XTianqiWeakMarks.list(lg, a, "w18").is_empty() and XTianqiWeakAffix.badges(lg, foes[2]).is_empty())
	# 学了飞霜落雪舞（段数变六段、每段减少）：踏雪照旧四段、每段 60%
	a.learn_skill(1800)
	c = XTianqiWeakB1B.snow_cast(a, 4, 60)
	_check("xue_1800_same", _near(_f(a, foes[0], c), want), [_f(a, foes[0], c), want])
	_act(lg, a, 689)
	logs = _act(lg, a, 194, foes[0])
	_check("xue_1800_crush_segs", _hits(logs, a, foes[0]) == 3 + 4, _hits(logs, a, foes[0]))
	a.forget_skill(1800)
	# 主目标被剑招打倒：整次作废，次数留着
	_next_turn(lg)
	_act(lg, a, 689)
	foes[0].hp = 1.0
	logs = _act(lg, a, 194, foes[0], false)
	_check("xue_dead_main_void", _hits(logs, a, foes[1]) == 0 and XTianqiWeakAffix.turn_count(lg, a, "w18") == 0, _hits(logs, a, foes[1]))
	# 连剑式随机打：不踏
	_act(lg, a, 689)
	logs = _act(lg, a, 195)
	_check("xue_195_no_crush", not _texts(logs).contains("踏碎"), _texts(logs))
	# 再次释放不多留、不多踏
	_recast_gear(a)  # 换副手也算换装，雪痕清掉，重铺
	_act(lg, a, 689)
	lg.recast = true
	_next_turn(lg)
	logs = _act(lg, a, 194, foes[1])
	_check("xue_recast_once", _recast_hits(logs, a, foes[1]) == 1 and _texts(logs).count("踏碎") == 1 and _hits(logs, a, foes[1]) == 1 + 1 + 4, [_recast_hits(logs, a, foes[1]), _hits(logs, a, foes[1])])
	lg.recast = false
	# 关条目：冰锥雨照旧追加
	_off("w18")
	_next_turn(lg)
	logs = _act(lg, a, 689)
	_check("xue_off_follow_back", logs.any(func(l): return l is Dictionary and l.get("type") == "action" and int(l.get("skill", {}).get("id", 0)) == 814))
	lg.end_battle(0)


# ---- 28 桑克莱 ----

func _sang() -> void:
	var lg := _logic([SANG, 1, 2])
	var a := _ready_actor(lg, SANG, [5421, 400, 401, 5419], "w28")
	var foes: Array = lg.enemies
	var logs := _act(lg, a, 5421)
	_check("sang_none_random_12", _hits(logs, a) == 12 and not _texts(logs).contains("分砸"), _hits(logs, a))
	for want in [[1, [12]], [2, [6, 6]], [3, [4, 4, 4]], [4, [4, 4, 4, 0]]]:
		for e in foes:
			if e.is_state_affected(935):
				e.remove_state(935)
		for i in int(want[0]):
			foes[i].add_state(935)
		for i in foes.size():
			foes[i].hp = foes[i].mhp * (1.0 - 0.1 * i)
		logs = _act(lg, a, 5421, foes[3], false)
		var got := []
		for i in int(want[0]):
			got.append(_hits(logs, a, foes[i]))
		_check("sang_split_%d" % int(want[0]), got == want[1] and _hits(logs, a) == 12, [got, _hits(logs, a)])
	# 系数不变
	for e in foes:
		if e.is_state_affected(935):
			e.remove_state(935)
	foes[0].add_state(935)
	foes[1].add_state(935)
	var r := _shape(lg, a, 5421, [foes[2]])
	_check("sang_coef_same", _near(_f(a, foes[0], r.skill), _f(a, foes[0], XDB.rec("Skills", 5421))) and (r.targets as Array) == [foes[0], foes[1]])
	# 中途倒下：剩的段转给还站着、带恶拳的
	foes[0].hp = 1.0
	foes[1].hp = foes[1].mhp
	logs = _act(lg, a, 5421, null, false)
	_check("sang_dead_moves_on", _hits(logs, a, foes[0]) == 1 and _hits(logs, a, foes[1]) == 11 and _hits(logs, a, foes[2]) == 0, [_hits(logs, a, foes[0]), _hits(logs, a, foes[1])])
	# 再次释放照首放分法
	_recast_gear(a)
	lg.recast = true
	for e in foes:
		if e.is_state_affected(1):
			e.remove_state(1)
		e.hp = e.mhp
	foes[0].add_state(935)
	logs = _act(lg, a, 5421)
	_check("sang_recast_same_split", _recast_hits(logs, a, foes[0]) == 6 and _recast_hits(logs, a, foes[1]) == 6 and _texts(logs).count("分砸") == 1, [_recast_hits(logs, a, foes[0]), _recast_hits(logs, a, foes[1])])
	lg.recast = false
	_off("w28")
	lg.end_battle(0)


# ---- 49 疾风丸 ----

func _ji() -> void:
	var lg := _logic([JI, 1, 2])
	var a := _ready_actor(lg, JI, [1229, 1226], "")
	var foes: Array = lg.enemies
	for e in foes:
		e.add_param(6, 100000)  # 敌人都比他快
	var draw0 := _f(a, foes[0], XDB.rec("Skills", 1229))
	var logs := _act(lg, a, 1229, foes[0])
	print("JI_DRAW_TARGETS ", foes.map(func(e): return _hits(logs, a, e)))
	var draw_hit: Array = foes.filter(func(e): return _hits(logs, a, e) > 0)
	logs = _act(lg, a, 1226, foes[0])
	_check("ji_slow_two", _hits(logs, a, foes[0]) == 2, _hits(logs, a, foes[0]))
	_exclusive(a, "w49")
	_on("w49")
	_check("ji_draw_90pct", _near(_f(a, foes[0], XDB.rec("Skills", 1229)), draw0 * 0.9), [draw0, _f(a, foes[0], XDB.rec("Skills", 1229))])
	_check("ji_card_text", str(XTianqiWeakAffix.skill_view(XDB.rec("Skills", 1229), a).note).contains("物理攻击×3.6"))
	var agi0: float = foes[0].agi
	logs = _act(lg, a, 1229, foes[0])
	_check("ji_cripples_hit", foes.all(func(e): return XTianqiWeakMarks.has(lg, a, "w49", e) == draw_hit.has(e)) and foes[0].is_state_affected(10838) and _near(foes[0].agi, agi0 * 0.9) and XTianqiWeakAffix.badges(lg, foes[0]) == ["致残"], [agi0, foes[0].agi, _texts(logs)])
	var base := _f(a, foes[1], XDB.rec("Skills", 1226))
	logs = _act(lg, a, 1226, foes[0])
	_check("ji_three", _hits(logs, a, foes[0]) == 3 and _texts(logs).contains("必成三段"), [_hits(logs, a, foes[0]), _texts(logs)])
	logs = _act(lg, a, 1226, foes[0])
	_check("ji_once", _hits(logs, a, foes[0]) == 2 and foes[0].is_state_affected(10838), _hits(logs, a, foes[0]))
	_act(lg, a, 1229, foes[0])
	var r := _shape(lg, a, 1226, [foes[0]])
	_check("ji_seg_95pct", _near(_f(a, foes[0], r.skill), base * 0.95), [base, _f(a, foes[0], r.skill)])
	# 比对手快：三段照 95%，不再吃 ×0.8
	_act(lg, a, 1229, foes[0])
	a.add_param(6, 1e6)
	a.param_refresh()
	var fast := _f(a, foes[0], XDB.rec("Skills", 1226))
	r = _shape(lg, a, 1226, [foes[0]])
	_check("ji_fast_95pct", _near(fast, base * 0.8) and _near(_f(a, foes[0], r.skill), base * 0.95), [fast, base, _f(a, foes[0], r.skill)])
	a.add_param(6, -1e6)
	a.param_refresh()
	# 首领：减敏减半成 1 回合，必成三段的标记仍是 2 回合
	foes[0].boss_difficulty_boss = true
	_act(lg, a, 1229, foes[0])
	_check("ji_boss_turns", int(foes[0].state_turns.get(10838, 0)) == 1 and XTianqiWeakMarks.left(lg, a, "w49", foes[0]) == 2, foes[0].state_turns.get(10838))
	_next_turn(lg)
	logs = _act(lg, a, 1226, foes[0])
	_check("ji_boss_next_turn_three", _hits(logs, a, foes[0]) == 3, _hits(logs, a, foes[0]))
	foes[0].boss_difficulty_boss = false
	# 免疫减速：状态挂不上，三段照给
	if foes[0].is_state_affected(10838):
		foes[0].remove_state(10838)
	_act(lg, a, 1229, foes[0])
	foes[0].remove_state(10838)
	logs = _act(lg, a, 1226, foes[0])
	_check("ji_immune_still_three", _hits(logs, a, foes[0]) == 3)
	# 过期
	_act(lg, a, 1229, foes[0])
	_next_turn(lg)
	_next_turn(lg)
	logs = _act(lg, a, 1226, foes[0])
	_check("ji_expires", _hits(logs, a, foes[0]) == 2, _hits(logs, a, foes[0]))
	# 再次释放：重放三段，标记只用一次；拔刀斩重放不多挂
	_recast_gear(a)
	lg.recast = true
	_act(lg, a, 1229, foes[0])
	logs = _act(lg, a, 1226, foes[0])
	_check("ji_recast", _recast_hits(logs, a, foes[0]) == 3 and _hits(logs, a, foes[0]) == 6 and not XTianqiWeakMarks.has(lg, a, "w49", foes[0]), [_recast_hits(logs, a, foes[0]), _hits(logs, a, foes[0])])
	lg.recast = false
	_off("w49")
	_check("ji_off_draw_back", _near(_f(a, foes[0], XDB.rec("Skills", 1229)), draw0))
	lg.end_battle(0)


# ---- 53 艾瑞塔 ----

func _ai() -> void:
	var lg := _logic([AI, 1, 2])
	var a := _ready_actor(lg, AI, [2058], "w53")
	var foes: Array = lg.enemies
	var logs := _act(lg, a, 2058, foes[0])
	_check("ai_no_curse_single", _hits(logs, a, foes[0]) == 2 and _hits(logs, a) == 2, _hits(logs, a))
	for e in foes:
		for id in [99, 150, 189, 190, 191, 192, 947]:
			if e.is_state_affected(id):
				e.remove_state(id)
	var base := _f(a, foes[1], XDB.rec("Skills", 2058))
	foes[0].add_state(189)
	foes[0].add_state(191)
	var r := _shape(lg, a, 2058, [foes[0]])
	_check("ai_all_50pct_20", (r.targets as Array).size() == 4 and _near(_f(a, foes[1], r.skill), base * 0.5 * 1.2) and _near(_f(a, foes[0], r.skill), base * 0.5 * 1.2), [base, _f(a, foes[1], r.skill)])
	_check("ai_eaten", not foes[0].is_state_affected(189) and not foes[0].is_state_affected(191))
	for id in [99, 189, 191, 192]:
		foes[0].add_state(id)
	foes[1].add_state(189)
	r = _shape(lg, a, 2058, [foes[0]])
	_check("ai_cap_30", _near(_f(a, foes[2], r.skill), base * 0.5 * 1.3), [base, _f(a, foes[2], r.skill)])
	_check("ai_others_kept", foes[1].is_state_affected(189) and not foes[0].is_state_affected(99))
	foes[0].add_state(191)
	logs = _act(lg, a, 2058, foes[0])
	_check("ai_hits_all_two", foes.all(func(e): return _hits(logs, a, e) == 2) and _texts(logs).contains("1 种诅咒"), [_hits(logs, a), _texts(logs)])
	# 再次释放：全体重放、不再吃
	for id in [191, 189]:
		foes[0].add_state(id)
	_recast_gear(a)
	lg.recast = true
	logs = _act(lg, a, 2058, foes[0])
	_check("ai_recast_all", _recast_hits(logs, a) == 8 and _texts(logs).count("吞咒天罚") == 1, [_recast_hits(logs, a), _texts(logs)])
	lg.recast = false
	# 只剩一名敌人：照原样，不吃
	for i in [1, 2, 3]:
		foes[i].hp = 0.0
		lg._die(foes[i])
	foes[0].hp = foes[0].mhp
	foes[0].add_state(191)
	logs = _act(lg, a, 2058, foes[0], false)
	_check("ai_last_one_single", _hits(logs, a, foes[0]) == 2 and foes[0].is_state_affected(191) and not _texts(logs).contains("吞咒"), _hits(logs, a))
	_off("w53")
	lg.end_battle(0)


# ---- 每人都过一遍的：别人戴、换装、倒下、战斗结束、读档、西游档、总开关、反击 ----

func _common(aid: int, key: String, skill: int) -> void:
	var n := key + "_"
	var lg := _logic([aid, 1, 2])
	var a := _ready_actor(lg, aid, [skill], key)
	var e: XEnemy = lg.enemies[0]
	var s := XTianqiWeakAffix.stock(lg, a, key)
	s["left"] = 2
	XTianqiWeakMarks.put(lg, a, key, e, 3)
	_exclusive(a, "")
	XTianqiWeakAffix.root_begin(lg, a, {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	_exclusive(a, key)
	_check(n + "unequip_clears", int(XTianqiWeakAffix.stock(lg, a, key).get("left", 0)) == 0 and not XTianqiWeakMarks.has(lg, a, key, e) and XTianqiWeakAffix.badges(lg, e).is_empty())
	XTianqiWeakAffix.stock(lg, a, key)["left"] = 2
	XTianqiWeakMarks.put(lg, a, key, e, 3)
	a.hp = 0.0
	lg._die(a)
	_check(n + "down_no_badge", XTianqiWeakAffix.badges(lg, e).is_empty() and XTianqiWeakAffix.active_keys(lg, a).is_empty())
	XTianqiWeakAffix.root_begin(lg, lg.actors[1], {"id": 1})
	XTianqiWeakAffix.root_end(lg)
	a.remove_state(1)
	a.hp = a.mhp
	_check(n + "down_clears", int(XTianqiWeakAffix.stock(lg, a, key).get("left", 0)) == 0 and not XTianqiWeakMarks.has(lg, a, key, e))
	# 反击、派生里打中不算
	XTianqiWeakAffix.root_begin(lg, a, {"id": skill})
	XTianqiWeakAffix.push_kind(lg, XTianqiWeakAffix.COUNTER)
	var sk := XDB.rec("Skills", skill)
	_check(n + "counter_no_reshape", is_same(_reshape(lg, a, sk, [e]).skill, sk))
	XTianqiWeakAffix.note_hit(lg, a, sk, e, {"type": "hit", "hp": 1.0})
	XTianqiWeakAffix.pop_kind(lg)
	XTianqiWeakAffix.root_end(lg)
	_check(n + "counter_no_store", not XTianqiWeakMarks.has(lg, a, key, e))
	# 别人装上不生效
	var other: XActor = lg.actors[1]
	_exclusive(other, key)
	_check(n + "others_inactive", XTianqiWeakAffix.active_keys(lg, other).is_empty() and str(XTianqiWeakAffix.text_state(other.equips[0], other, lg.state).reason) == "not_owner")
	_exclusive(other, "")
	# 存读档：装备上的键还在、库存不存
	XTianqiWeakAffix.stock(lg, a, key)["left"] = 2
	var s2 := XState.from_dict(lg.state.to_dict())
	_check(n + "save_keeps_key", XTianqiWeakAffix.item_key(s2.actor(aid).equips[0]) == key and not JSON.stringify(lg.state.to_dict()).contains("tq_weak"))
	XState.current = lg.state
	# 西游档、总开关、条目关：都不生效
	var tq = lg.state.flags.get("tianqi")
	lg.state.flags.erase("tianqi")
	_check(n + "xiyou_off", XTianqiWeakAffix.active_keys(lg, a).is_empty() and is_same(_reshape(lg, a, sk, [e]).skill, sk) and is_same(XTianqiWeakAffix.skill_view(sk, a), sk))
	lg.state.flags["tianqi"] = tq
	XTianqiWeakAffix.ENABLED = false
	_check(n + "module_off", XTianqiWeakAffix.active_keys(lg, a).is_empty() and is_same(XTianqiWeakAffix.skill_view(sk, a), sk))
	XTianqiWeakAffix.ENABLED = true
	_off(key)
	_check(n + "entry_off", XTianqiWeakAffix.active_keys(lg, a).is_empty())
	_on(key)
	lg.end_battle(0)
	_check(n + "battle_end_clears", not lg.has_meta(XTianqiWeakAffix.META) and XTianqiWeakAffix.badges(lg, a).is_empty())
	# 关着时整场和没戴逐条一样
	var dig := []
	for wear in [false, true]:
		_off(key)
		var l2 := _logic([aid, 1, 2])
		var b := _ready_actor(l2, aid, [skill], "")
		if wear:
			_exclusive(b, key)
		var l := _act(l2, b, skill, l2.enemies[0])
		dig.append(l.filter(func(x): return x is Dictionary and x.get("type") == "hit").map(func(x): return [l2.enemies.find(x.get("target")), x.get("hp"), x.get("value")]))
		l2.end_battle(0)
	_check(n + "off_same_as_bare", dig[0] == dig[1] and not (dig[0] as Array).is_empty(), dig)
