extends "res://tests/xiyou_t1031_knight_hit.gd"
## T1031 返修 1、2：每个「挨打后打回去」的入口各真打一遍四骑士的招（lg.act ＋公共事件收尾），看收尾后的骑士血量。
## 破产一剑：一个都不许还手，次数也不扣（接着挨一记普通招照样还）。识破：只压写了几率的（反击几率 ×0.67），必定还手的照还。
## 口径和来源表：04_验证/T1028_骑士受击脚本.md 第六节。

var log_rows := []
var _traited := []  # 加过临时反击率的人


func _run() -> void:
	XTianqi._joining = false
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}  # 没开放的占位角色出手会被整个挡掉
	XTianqiElements.DECK = false  # 骑士每场随机一个「无效」属性，会把反击打成 0
	var only := OS.get_environment("T1031_LOG")  # 只跑点名的几个入口
	for e in _entries():
		if only == "" or only.contains(e.name):
			_entry(e)
			_settle_entry(e)
	if only == "" or only.contains("收口"):
		_settle_kinds()
	if only == "":
		_edges()
	for r in log_rows:
		print("COUNTER ", r)
	var failed := results.filter(func(r): return not r.passed)
	for r in failed:
		print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t1031_counters", "passed": results.size() - failed.size(), "total": results.size()}))
	get_tree().quit(0 if failed.is_empty() else 1)


## who 阵容（第一个是还手的人），learn 要学的技能，set 布置（lg, a），hit 挨打的是第几个，
## rate 写了几率的：[抽数, …] 取在「没识破会还、识破了不还」之间；没写＝必定还手
func _entries() -> Array:
	return [
		{"name": "原生反击", "who": [1, 2, 3], "rate": 0.42, "set": func(_lg, a): _cnt(a, 0.5)},
		{"name": "布兰德瓦登反击", "who": [42, 1, 2], "learn": [1162], "rate": 0.25, "set": func(_lg, a): _cnt(a, 0.3)},
		{"name": "蛤蟆神功", "who": [99, 1, 2], "learn": [8035], "rate": 0.17, "set": func(_lg, a): _cnt(a, 0.2)},
		{"name": "逆鳞之怒", "who": [1, 2, 3], "rate": 0.42, "set": func(_lg, a): _with(a, 1072, true)},
		{"name": "含责", "who": [39, 1, 2], "rate": 0.17, "set": func(lg, a): _gear(lg, a, "armor", 3673)},
		{"name": "怒击", "who": [1, 2, 3], "rate": 0.12, "set": _rage},
		{"name": "流水反击", "who": [173, 1, 2], "learn": [10265], "rate": 0.25},
		{"name": "护短", "who": [86, 1, 2], "learn": [5863, 5860], "rate": 0.25, "hit": 1},
		{"name": "乾坤大挪移", "who": [87, 1, 2], "learn": [5854, 5850], "set": func(lg, a):
			_with(a, 2011, true)
			lg.state.set_variable(1206, 3)},
		{"name": "铁壁护腕", "who": [1, 2, 3], "set": _iron},
		{"name": "震岳擂魂", "who": [131, 1, 2], "learn": [5646], "set": func(lg, a):
			_gear(lg, a, "armor", 4570)
			a.shield = 50.0, "again": func(_lg, a): a.shield = 50.0},
		{"name": "殉印判决", "who": [1, 2, 3], "set": _martyr},
		{"name": "山河守势", "who": [174, 1, 2], "set": func(lg, a):
			_gear(lg, a, "armor", XYunshang.ROBE_FIRST)
			XYunshang.data(a).guard_until = XYunshang.round + 5},
		{"name": "赫耀之翼", "who": [181, 1, 2], "level": 34, "learn": [XTianqiFukong.FK_RADIANT_WINGS], "kill": true, "set": func(lg, a): XTianqiFukong.set_qi(lg, a, 3)},
		{"name": "剥落反击", "coef": 0.1, "who": [182, 1, 2], "learn": [XTianqiMiemiezi.MM_KING_IMMORTAL, XTianqiMiemiezi.MM_KING_COUNTER], "set": _king},
		{"name": "生态霸主", "who": [182, 1, 2], "learn": [XTianqiMiemiezi.MM_KING_IMMORTAL, XTianqiMiemiezi.MM_KING_APEX], "kill": true, "set": _king},
		{"name": "半人马竞技场", "who": [42, 1, 2], "learn": [1153], "set": func(lg, a):
			_seal(a, "w42")
			XTianqiWeakAffix.mark_guide(lg, XTianqiHorsemen.fight(lg).knight, a, "w42")},
		{"name": "太极宗师", "who": [86, 1, 2], "learn": [5863, 5860], "hit": 1, "set": func(lg, a):
			_seal(a, "w86")
			lg.actors[1].hp = lg.actors[1].mhp * 0.5
			XTianqiWeakAffix.turn_begin(lg)},
		{"name": "逆鳞（齐格鲁德）", "who": [27, 1, 2], "learn": [386, 387], "set": func(_lg, a): _seal(a, "w27")},
		{"name": "接化发", "who": [1, 60, 2], "self": 1, "free": true, "set": func(_lg, a): _seal(a, "w60")},
		{"name": "反扑", "who": [39, 1, 2], "learn": [1108, 1112], "hit": 1, "set": func(lg, a):
			_seal(a, "w39")
			lg.act(a, XDB.rec("Skills", 1112), a), "next": 2},
		{"name": "危机暴走", "who": [181, 1, 2], "level": 55, "set": func(_lg, a):
			XTianqiFukong.set_fukong_route(a, "red")
			a.hp = ceilf(a.mhp * XTianqiFukongRed.CRISIS_HP_RATE)},
	]


func _entry(e: Dictionary) -> void:
	var rolled := e.has("rate")
	var roll := float(e.get("rate", 0.5))
	# 平时：挨一记普通招，收尾后骑士掉血
	var c := _case(e, roll)
	var plain := _blow(c, "bash", e)
	# 破产：收尾后骑士一滴血不掉；同一回合接着挨普通招照样还（没扣次数）
	c = _case(e, roll)
	if e.has("hit"):
		_check("%s 队友被破产，自己照样还" % e.name, _blow(c, "bankrupt", e) > 0.0)
		c = _case(e, roll)
		XTianqiHorsemen._mark(XTianqiHorsemen.fight(c.lg), c.a).bankrupt = true
	var bank := _blow(c, "bankrupt", e)
	XTianqiHorsemen._mark(XTianqiHorsemen.fight(c.lg), c.a).erase("bankrupt")
	var saved: bool = c.a.is_alive()
	if e.get("kill", false):
		_check("%s 破产时保命照样生效" % e.name, saved)
	if e.has("again"):  # 破盾才还手的：盾已经被破产那一下打掉，补一面
		e.again.call(c.lg, c.a)
	if e.name == "反扑":
		_check("反扑 破产没扣次数（剩几次）", int(XTianqiWeakB3B._stock(c.lg, c.a, "w39").left) == XTianqiWeakB3B._n("w39", "max"))
	var again := e.duplicate()
	again.hit = e.get("next", e.get("hit", 0))
	var after := _blow(c, "bash", again) if not e.get("kill", false) else plain
	# 识破
	c = _case(e, roll)
	XTianqiHorsemen._mark(XTianqiHorsemen.fight(c.lg), c.lg.actors[int(e.get("hit", 0))]).seen = 2
	XTianqiHorsemen._mark(XTianqiHorsemen.fight(c.lg), c.a).seen = 2
	var seen := _blow(c, "bash", e)
	# 瘟疫线：还手不算「这次行动打过混子」，自己下次行动不该多一层不服
	c = _case(e, roll, "plague")
	var foe := _blow(c, "bash", e)
	_check("%s 不记成主动打混子" % e.name, foe > 0.0 and not XTianqiHorsemen.fight(c.lg).get("hit_knight", {}).has(c.a), [foe, XTianqiHorsemen.fight(c.lg).get("hit_knight", {}).size()])
	log_rows.append("%s｜平时 %d｜破产 %d｜破产后再挨普通招 %d｜识破 %d" % [e.name, plain, bank, after, seen])
	_check("%s 平时会还手" % e.name, plain > 0.0, plain)
	_check("%s 破产不还手" % e.name, bank == 0.0, bank)
	_check("%s 破产没扣次数" % e.name, after > 0.0, after)
	_check("%s 识破%s" % [e.name, "压住" if rolled else "不管"], seen == 0.0 if rolled else seen > 0.0, seen)


func _case(e: Dictionary, roll: float, line := "famine") -> Dictionary:
	var s := XTianqi.start_new_game(3, "jianxian", e.who)
	XTianqi.take_pending()
	for id in e.who:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	var team := []
	for id in e.who:
		var m := s.actor(int(id))
		team.append(m)
		m.change_level(int(e.get("level", 99)))
		m.keep_unequippable = true
		for i in m.equips.size():
			m.equips[i] = null
		m.add_param(0, 1e8)
	var a: XActor = team[int(e.get("self", 0))]
	for t in _traited:  # 上一场加的临时反击率
		_untrait(t)
	_traited.clear()
	for id in e.get("learn", []):
		if not a.skill_ids.has(int(id)):
			a.learn_skill(int(id))
	for m in team:
		m.recover_all()
	XTianqiHorsemen.prepare(line, s, "body")
	var lg := XBattleLogic.new()
	lg.setup(0, s)
	lg.turn = 1
	lg.actors = team
	XStateEffects.battle_turn = 1
	XStateEffects._counter_turn.clear()
	_roll(lg, HIGH)
	for m in lg.actors:
		m.hp = m.mhp
		m.tp = 100.0
		m.param_refresh()
	for m in lg.actors:  # 自带的反击率先清零，免得分不清是谁还的手
		_cnt(m, 0.0)
	if e.has("set"):
		e.set.call(lg, a)
	_roll(lg, roll)
	if e.get("kill", false):
		a.hp = 1.0
	var kn = XTianqiHorsemen.fight(lg).knight
	kn.add_param(0, 1e8)
	for i in [3, 5]:  # 双防压低：低等级角色打回去的那下也看得见
		kn.add_param(i, 100.0 - kn.param(i))
	kn.param_refresh()
	return {"lg": lg, "a": a}


## 骑士真出一招、公共事件收完，返回骑士掉了多少血
func _blow(c: Dictionary, kind: String, e: Dictionary, hp := Callable(), out := []) -> float:
	var lg: XBattleLogic = c.lg
	var kn = XTianqiHorsemen.fight(lg).knight
	var t = lg.actors[int(e.get("hit", 0))]
	kn.hp = kn.mhp
	if hp.is_valid():
		hp.call(kn)
	var full: float = kn.hp
	var sk := XTianqiHorsemen._skill(kind, "试", 1, 1, 1000000.0 if e.get("kill", false) else float(e.get("coef", 1.0)), kind == "bankrupt", 0)
	var rows := lg.act(kn, sk, null if e.get("free", false) else t)  # free：不点名，让引导、代接照走
	rows.append_array(lg.run_events(kn))
	out.append_array(rows)
	if OS.has_environment("T1031_LOG") and OS.get_environment("T1031_LOG").contains(e.name):
		print(kind, " ", full - kn.hp, " ", rows.map(func(x): return [x.get("type"), x.get("hp"), x.get("text"), x.skill.name if x.get("skill") is Dictionary else "", x.get("missed"), x.get("evaded")]))
	return full - kn.hp


func _gear(lg: XBattleLogic, a: XActor, kind: String, base: int) -> void:
	XGear.force_roll = 0.5
	var it := XGear.create(kind, base, lg.state)
	XGear.force_roll = -1.0
	var slot := a.equip_slots().find(int(XDB.rec("Armors", base).etypeId))
	a.equips[maxi(slot, 1)] = it
	a.refresh_passive()
	a.param_mark_dirty()


func _seal(a: XActor, key: String) -> void:
	a.equips[0] = {"kind": "weapon", "base": 1, "etypeId": 1, "name": "测试兵器", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "wtypeId": 1, XTianqiWeakAffix.ITEM_KEY: {"key": key}}
	a.param_mark_dirty()
	a.param_refresh()


func _rage(lg: XBattleLogic, a: XActor) -> void:
	XGear.force_roll = 0.5
	var it := XGear.create("armor", 1, lg.state)
	XGear.force_roll = -1.0
	it["runewords"] = [78]
	it["runewordName"] = str(XTianqiRunewords.recipe_by_id(78).name)
	it["_rw_clean"] = true
	a.equips[a.equip_slots().find(4)] = it
	a.refresh_passive()
	a.param_mark_dirty()
	XTianqiRunewordSigs.start(lg)


func _iron(lg: XBattleLogic, a: XActor) -> void:
	var it: Dictionary = XTianqiBreaker.make("tiebihuwan", "seal", lg.state, func(): return 0.5)
	lg.state.register_gear(it)
	XTianqiAffixRoll.set_affixes(it, [])
	a.equips[0] = it
	a.refresh_passive()
	a.param_mark_dirty()


func _martyr(lg: XBattleLogic, a: XActor) -> void:
	for i in 5:
		var it := {"kind": "armor", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 3}
		XTianqiQiyinEffects.mark(it, {"kind": "set", "seal": "xun", "part": ["head", "body", "hands", "waist", "feet"][i]})
		while a.equips.size() <= i + 1:
			a.equips.append(null)
		a.equips[i + 1] = it
	a.refresh_passive()
	a.param_mark_dirty()


func _king(lg: XBattleLogic, _a: XActor) -> void:
	XTianqiMiemiezi.set_king(true, lg.state)


func _cnt(a: XActor, v: float) -> void:
	_trait(a, 6, v - a.cnt)
	_traited.append(a)


## 附则 G：几个反击同时在、夹着别的行动、差一点、到期
func _edges() -> void:
	var all := func(lg, a):
		_cnt(a, 1.0)
		_with(a, 1072, true)
		_iron(lg, a)
		a.shield = 50.0
	var e := {"name": "几个反击同时在", "who": [1, 2, 3], "set": all}
	var c := _case(e, 0.001)
	_check("同时在 破产全禁", _blow(c, "bankrupt", e) == 0.0)
	_check("同时在 下一招照还", _blow(c, "bash", e) > 0.0)
	# 破产打完，轮到他自己普攻、防御、被控跳过，再挨打：照还，不带着旧标记
	for mid in ["普攻", "防御", "被控"]:
		c = _case(e, 0.001)
		_blow(c, "bankrupt", e)
		var kn = XTianqiHorsemen.fight(c.lg).knight
		if mid == "被控":
			c.a.add_state(29)
		c.lg.act(c.a, XDB.rec("Skills", 2 if mid == "防御" else 1), kn if mid != "防御" else c.a)
		_check("破产后夹%s 倍率复原" % mid, XTianqiHorsemen.counter_mult(c.lg, c.a) == 1.0)
		if mid == "被控":
			c.a.remove_state(29)
		_check("破产后夹%s 照还" % mid, _blow(c, "bash", e) > 0.0)
	# 差一点：0.5 × 0.67 ＝ 0.335
	for row in [[0.33, true], [0.34, false]]:
		for f in [{"name": "原生", "who": [1, 2, 3], "set": func(_lg, a): _cnt(a, 0.5)}, {"name": "逆鳞", "who": [1, 2, 3], "set": func(_lg, a): _with(a, 1072, true)}]:
			c = _case(f, row[0])
			XTianqiHorsemen._mark(XTianqiHorsemen.fight(c.lg), c.a).seen = 2
			_check("%s 识破 抽到 %s" % [f.name, row[0]], (_blow(c, "bash", f) > 0.0) == row[1])
	# 真招挂上识破：挂它的那一下按没识破算，之后 2 回合生效，到期复原
	var n := {"name": "到期", "who": [1, 2, 3], "set": func(_lg, a): _with(a, 1072, true)}
	c = _case(n, 0.42)
	_check("挂识破的那一下照还", _blow(c, "sea", n) > 0.0)
	var got := []
	for i in 3:
		got.append(_blow(c, "bash", n) > 0.0)
		c.lg.end_turn()
		c.lg.turn += 1
		XStateEffects._counter_turn.clear()
	_check("识破只管 2 回合", got == [false, false, true], got)
	print("COUNTER 识破之后三回合还手：", got)


# ---- 返修 2：骑士掉完血统一收一次（转阶段、倒下） ----

## 每个反击入口：把瘟疫本体打过 66% 线当场开盾；把 1 血的饥荒本体打倒，小怪一起散、战斗当场结束；都只收一遍
func _settle_entry(e: Dictionary) -> void:
	var roll := float(e.get("rate", 0.5))
	var c := _case(e, roll, "plague")
	var f := XTianqiHorsemen.fight(c.lg)
	_blow(c, "bash", e, func(kn): kn.hp = floorf(kn.mhp * 0.66) + 10.0)
	_check("%s 打过 66%% 线当场转阶段" % e.name, int(f.phase) == 2 and f.shield_open, [f.phase, f.knight.hp / f.knight.mhp])
	c = _case(e, roll)
	f = XTianqiHorsemen.fight(c.lg)
	var before: int = c.lg.alive(f.adds).size()
	var rows := []
	_blow(c, "bash", e, func(kn): kn.hp = 1.0, rows)
	_check("%s 打倒本体当场结束" % e.name, before > 0 and c.lg.is_won() and c.lg.is_over() and c.lg.alive(f.adds).is_empty(), [before, f.knight.hp, c.lg.alive(f.adds).size()])
	_check("%s 小怪只散一遍" % e.name, _falls(rows, f.adds) == before, [_falls(rows, f.adds), before])


func _falls(rows: Array, who: Array) -> int:
	return rows.filter(func(x): return x.get("type") == "collapse" and who.any(func(b): return is_same(b, x.target))).size()


## 主动打、反弹、反击、持续伤害、强制行动，各把本体打过线、打倒，援军打倒；五条路收出来的结果要一模一样
func _settle_kinds() -> void:
	var deal := {
		"主动打": func(lg, a, t): return lg.act(a, XDB.rec("Skills", 1), t),
		"反弹": func(lg, a, t):
			_with(a, 1828, true)
			return lg.act(t, XTianqiHorsemen._skill("bash", "试", 1, 1, 1.0, false, 0), a),
		"反击": func(lg, a, t):
			_cnt(a, 1.0)
			return lg.act(t, XTianqiHorsemen._skill("bash", "试", 1, 1, 1.0, false, 0), a),
		"持续伤害": func(lg, a, t):  # 白印兵器的「疫」：回合末真扣血，能打死
			a.equips[0] = {"kind": "weapon", "name": "测试", "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": 1, "wtypeId": 1}
			XTianqiQiyinEffects.mark(a.equips[0], {"kind": "weapon", "seal": "bai", "wtype": "hidden"})
			a.refresh_passive()
			a.param_mark_dirty()
			XTianqiQiyinEffects._unit(lg, t).merge({"plague": 5, "plague_turns": 3, "plague_src": a}, true)
			return lg.end_turn(),
		"强制行动": func(lg, a, t):
			XStateEffects.queue_force_quiet(a, 1, lg.enemies.find(t))
			return lg.run_events(),
	}
	var ends := {}
	for kind in deal:
		var e := {"name": kind, "who": [1, 2, 3]}
		# 三条看血量的线过第一条线（饥荒看资历，不看血）
		for line in ["plague", "death", "war"]:
			var c := _case(e, 0.001, line)
			var f := XTianqiHorsemen.fight(c.lg)
			f.knight.hp = floorf(f.knight.mhp * 0.66) + 10.0
			deal[kind].call(c.lg, c.a, f.knight)
			var once := [f.phase, f.get("layer"), f.get("sparks"), f.knight.param(2), f.knight.param(3)]
			XTianqiHorsemen.settle(c.lg)
			_check("收口 %s %s 转阶段" % [kind, line], int(f.phase) == 2 and (line != "death" or f.captain) and (line != "war" or int(f.layer) == 3), once)
			_check("收口 %s %s 再收一次不变" % [kind, line], once == [f.phase, f.get("layer"), f.get("sparks"), f.knight.param(2), f.knight.param(3)], once)
		# 打倒战争本体：援军跟着散，奖励跟主动打一样
		var c := _case(e, 0.001, "war")
		var f := XTianqiHorsemen.fight(c.lg)
		var adds: int = c.lg.alive(f.adds).size()
		f.knight.hp = 1.0
		var rows: Array = deal[kind].call(c.lg, c.a, f.knight)
		var got := JSON.stringify(c.lg.rewards())
		rows.append_array(XTianqiHorsemen.settle(c.lg))
		_check("收口 %s 打倒本体当场结束" % kind, adds > 0 and c.lg.is_over() and c.lg.is_won() and c.lg.alive(f.adds).is_empty(), [adds, f.knight.hp])
		_check("收口 %s 援军只散一遍、奖励不变" % kind, _falls(rows, f.adds) == adds and got == JSON.stringify(c.lg.rewards()), [_falls(rows, f.adds), adds])
		ends[kind] = got
		# 打倒一个援军：登记、火花只加一次
		c = _case(e, 0.001, "war")
		f = XTianqiHorsemen.fight(c.lg)
		var add = c.lg.alive(f.adds)[0]
		var n := int(f.sparks)
		f.knight.hp = f.knight.mhp
		add.hp = 1.0
		deal[kind].call(c.lg, c.a, add)
		XTianqiHorsemen.settle(c.lg)
		_check("收口 %s 援军倒下登记、火花只加一次" % kind, f.down.has(add) and int(f.sparks) == n + int(XTianqiHorsemen.knight("war").sparks.rally), [add.hp, n, f.sparks])
	_check("收口 五条路奖励一样", ends.values().all(func(v): return v == ends["主动打"]), ends)
	# 危机暴走被破产压住：她没再挨打，别人行动完不会自己冒出来；再挨一下才放
	var e: Dictionary = _entries()[-1]
	var c := _case(e, 0.5)
	_blow(c, "bankrupt", e)
	XTianqiHorsemen._mark(XTianqiHorsemen.fight(c.lg), c.a).erase("bankrupt")
	c.lg.act(c.lg.actors[1], XDB.rec("Skills", 2), c.lg.actors[1])
	_check("危机暴走 被破产后别人行动完不补放", not XTianqiFukongRed.crisis_used(c.a))
	_check("危机暴走 再挨打才放", _blow(c, "bash", e) > 0.0 and XTianqiFukongRed.crisis_used(c.a))
