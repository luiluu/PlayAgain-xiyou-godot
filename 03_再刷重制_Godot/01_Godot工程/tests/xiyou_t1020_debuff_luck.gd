extends Node
## T1020：启封附加状态、能力下降几率里的幸运（XTianqiCombat.debuff_luck）专项。
## 一、标准幸运取表、倍数公式和上下限。二、守门：1～33 层每个守层者，写「必定」的减益（状态、能力下降、普攻附带）没免疫就必须挂上，写 50% 的在 37.5%～62.5% 之间。
## 三、敌人对我方：抗性 0／50%／100%，必中的招也吃。四、我方打首领：抗性、免疫照旧，普攻附带同一条；自己先掷过几率的（心魔战颤）看幸运。五、友方、自身不看幸运。六、关开关、西游档照原式。

class FixStream extends XRandomStream:
	var roll := 0.99
	func next_float(_reason: String, _event_key := "") -> float:
		draws += 1
		return roll
	func next_uint(_reason: String, _event_key := "") -> int:
		draws += 1
		return 0
	func next_index_mod(_n: int, _reason: String, _event_key := "") -> int:
		draws += 1
		return 0
	func next_int_inclusive(lo: int, _hi: int, _reason: String, _event_key := "") -> int:
		draws += 1
		return lo

const POISON := 4  # 中毒：不是控制，进减益抵抗
const HIGH := 0.9999999

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _logic(troop: int, tianqi := true) -> XBattleLogic:
	var w := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var lineup := [w[0], w[1], w[2], w[3], w[5]]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState.current = s
	for id in lineup:
		s.actor(id).recover_all()
	var lg := XBattleLogic.new()
	lg.setup(troop, s)
	return lg


func _roll(lg: XBattleLogic, roll: float) -> void:
	var fs := FixStream.new()
	fs.domain = "rule"
	fs.roll = roll
	lg.random.rule = fs


## 效果 21：挂得上吗
func _state(lg: XBattleLogic, u: XBattler, t: XBattler, id: int, v1: float, roll: float, hit := 1, sid := -1) -> bool:
	if t.state_ids.has(id):
		t.remove_state(id)
	_roll(lg, roll)
	lg._apply_effect(u, t, {"code": 21, "dataId": id if sid < 0 else sid, "value1": v1, "value2": 0.0}, {"skill": {"id": 99999, "hitType": hit}, "added": []})
	var got := t.state_ids.has(id)
	if got:
		t.remove_state(id)
	return got


## 效果 32：降得下去吗
func _down(lg: XBattleLogic, u: XBattler, t: XBattler, pid: int, roll: float) -> bool:
	t.buffs[pid] = 0
	_roll(lg, roll)
	var got := lg.add_debuff_effect(u, t, pid, 3) and t.buffs[pid] < 0
	t.buffs[pid] = 0
	return got


func _with_trait(b: XBattler, rec: Dictionary, code: int, id: int, value: float, body: Callable) -> void:
	var tr := {"code": code, "dataId": id, "value": value}
	rec.traits.append(tr)
	b.param_mark_dirty()
	body.call()
	rec.traits.erase(tr)
	b.param_mark_dirty()


func _luk(a: XActor, target: float) -> void:
	a.add_param(7, target - a.luk)
	a.param_mark_dirty()


func _run() -> void:
	XMessageBox.auto = true
	XTianqiJinran.ENABLED = false  # 器灵「吞咽」会吞掉开场头几次减益
	seed(20261231)
	_table()
	_floors()
	_foe_to_us()
	_same_side()
	_old()
	_direct()
	_zhanchen()
	_low_floors()
	_kinds()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _table() -> void:
	# 锚点直接对基准线表：L 变的那一层，运行时要一模一样（表换了没跑 --sync-luck 这里就红）
	var src: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://").path_join("../00_设计/启封调怪/基准线_试算.json"))).base
	var prev := -1.0
	for f in range(1, 1 + src.size()):
		if not src.has(str(f)):
			continue
		for d in src[str(f)]:
			var l := float(src[str(f)][d].L)
			if l != prev or f >= 30:
				_check("std_src_%d_%s" % [f, d], is_equal_approx(XTianqiCombat.std_luck_at(f), l), [XTianqiCombat.std_luck_at(f), l])
		prev = float(src[str(f)].values()[0].L)
	var lg := _logic(464)
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var std := XTianqiCombat.std_luck(lg)
	_check("std_floor28", is_equal_approx(std, XTianqiCombat.std_luck_at(28)), std)
	for m in [1.0, 1.4, 0.6, 9.0, 0.0]:
		_luk(a, roundf(std * m))
		var d := clampf((a.luk - std) / std * 0.25, -0.25, 0.25)
		_check("mult_%.1f" % m, absf(a.luk / std - m) < 0.1 * maxf(1.0, m) and is_equal_approx(lg._luk_rate(a, e), 1.0 + d) and is_equal_approx(lg._luk_rate(e, a), 1.0 - d), [a.luk, lg._luk_rate(a, e), lg._luk_rate(e, a)])
		_check("certain_%.1f" % m, lg._luk_rate(a, e, true) == 1.0 and lg._luk_rate(e, a, true) == 1.0)
	lg.end_battle()


# 守门：任何楼层写「必定」的减益对没免疫的首领必须挂上
func _floors() -> void:
	for f in XGuardianRework.TROOPS:
		var lg := _logic(int(XGuardianRework.TROOPS[f]))
		var a: XActor = lg.actors[0]
		for e in lg.enemies:
			if e.hidden or not XTianqiCombat.is_boss(e):
				continue
			var k := "f%d_%d_" % [f, e.enemy_id]
			var immune: bool = e.traits_set(XBattler.TRAIT_STATE_RESIST).has(POISON) or lg.state_rate(e, POISON) < 1.0
			_check(k + "state", immune or _state(lg, a, e, POISON, 1.0, HIGH), [lg.state_rate(e, POISON), e.luk])
			_check(k + "pct", immune or _state(lg, a, e, POISON, 0.5, 0.37) and not _state(lg, a, e, POISON, 0.5, 0.63))
			for pid in range(2, 8):
				_check(k + "down%d" % pid, e.debuff_rate(pid) < 1.0 or _down(lg, a, e, pid, HIGH), e.debuff_rate(pid))
		lg.end_battle()


func _foe_to_us() -> void:
	var lg := _logic(469)
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var base := lg.state_rate(a, POISON)
	_check("us_base_rate", base == 1.0, base)
	var rec := XDB.rec("Actors", a.actor_id)
	for hit in [0, 1, 2]:
		_check("us_r0_h%d" % hit, _state(lg, e, a, POISON, 1.0, HIGH, hit))
		_with_trait(a, rec, XBattler.TRAIT_STATE_RATE, POISON, 0.5, func():
			_check("us_r50_h%d" % hit, _state(lg, e, a, POISON, 1.0, 0.499, hit) and not _state(lg, e, a, POISON, 1.0, 0.501, hit), lg.state_rate(a, POISON)))
		_with_trait(a, rec, XBattler.TRAIT_STATE_RATE, POISON, 0.0, func():
			_check("us_r100_h%d" % hit, not _state(lg, e, a, POISON, 1.0, 0.0, hit)))
	# 写明几率：50% × 幸运倍数 × 抗性 50%
	_luk(a, roundf(XTianqiCombat.std_luck(lg) * 9.0))
	_with_trait(a, rec, XBattler.TRAIT_STATE_RATE, POISON, 0.5, func():
		_check("us_pct_lucky", _state(lg, e, a, POISON, 0.5, 0.187, 0) and not _state(lg, e, a, POISON, 0.5, 0.188, 0)))
	_with_trait(a, rec, XBattler.TRAIT_DEBUFF_RATE, 3, 0.5, func():
		_check("us_down_r50", _down(lg, e, a, 3, 0.499) and not _down(lg, e, a, 3, 0.501)))
	_with_trait(a, rec, XBattler.TRAIT_DEBUFF_RATE, 3, 0.0, func():
		_check("us_down_r100", not _down(lg, e, a, 3, 0.0)))
	_check("us_down_pct", is_equal_approx(lg.debuff_chance(e, a, 3, 0.45), 0.45 * 0.75), lg.debuff_chance(e, a, 3, 0.45))
	# 我方打首领：抗性 50%／100%、免疫、普攻附带
	var er := e.data()
	_with_trait(e, er, XBattler.TRAIT_STATE_RATE, POISON, 0.5, func():
		_check("foe_r50", _state(lg, a, e, POISON, 1.0, 0.499) and not _state(lg, a, e, POISON, 1.0, 0.501)))
	_with_trait(e, er, XBattler.TRAIT_STATE_RATE, POISON, 0.0, func():
		_check("foe_r100", not _state(lg, a, e, POISON, 1.0, 0.0)))
	_with_trait(e, er, XBattler.TRAIT_STATE_RESIST, POISON, 1.0, func():
		_check("foe_immune", not _state(lg, a, e, POISON, 1.0, 0.0)))
	_with_trait(a, rec, XBattler.TRAIT_ATTACK_STATE, POISON, 1.0, func():
		_check("attack_state_certain", _state(lg, a, e, POISON, 1.0, HIGH, 1, 0)))
	_with_trait(a, rec, XBattler.TRAIT_ATTACK_STATE, POISON, 0.4, func():
		_check("attack_state_pct", _state(lg, a, e, POISON, 1.0, 0.499, 1, 0) and not _state(lg, a, e, POISON, 1.0, 0.501, 1, 0)))  # 0.4 × 幸运顶格 1.25
	lg.end_battle()


# 友方、自身：不看幸运（朵莉亚「天籁」给幸运比她高的队友）
func _same_side() -> void:
	var lg := _logic(464)
	var a: XActor = lg.actors[0]
	var b: XActor = lg.actors[1]
	_luk(a, 100.0)
	_luk(b, 9000.0)
	_check("ally_high_luck", lg._luk_rate(a, b) == 1.0 and lg._luk_rate(b, a) == 1.0 and _state(lg, a, b, POISON, 1.0, HIGH, 2))
	_check("self", _state(lg, a, a, POISON, 1.0, HIGH, 2))
	XTianqiCombat.DEBUFF_LUCK = false
	_check("ally_old_rule_misses", not _state(lg, a, b, POISON, 1.0, 0.0, 2))
	XTianqiCombat.DEBUFF_LUCK = true
	lg.end_battle()


# 关开关、西游档：原式逐位一致，必中的招不看抗性
func _old() -> void:
	for tianqi in [true, false]:
		XTianqiCombat.DEBUFF_LUCK = not tianqi
		var k := "off_" if tianqi else "xiyou_"
		var lg := _logic(464, tianqi)
		var a: XActor = lg.actors[0]
		var e: XEnemy = lg.enemies[0]
		for c in [false, true]:
			_check(k + "formula_%s" % c, lg._luk_rate(a, e, c) == maxf(1.0 + (a.luk - e.luk) * 0.001, 0.0) and lg._luk_rate(e, a, c) == maxf(1.0 + (e.luk - a.luk) * 0.001, 0.0), [lg._luk_rate(a, e), lg._luk_rate(e, a)])
		_with_trait(a, XDB.rec("Actors", a.actor_id), XBattler.TRAIT_STATE_RATE, POISON, 0.0, func():
			_check(k + "sure_ignores_rate", _state(lg, e, a, POISON, 1.0, HIGH, 0)))
		lg.end_battle()
	XTianqiCombat.DEBUFF_LUCK = true


## 直接挂状态的入口（T1020 返修 1）：命中被动、行动收尾、装备「命中时」、动作序列，同一条判定。普通附加骰固定 0.09，抗性 0 都挂、有效度 0 都不挂、免疫都不挂
func _direct() -> void:
	var lg := _logic(464)
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var er := e.data()
	var id := POISON
	var rows := {
		"rate100": func(roll): return _lands(lg, a, e, id, 1.0, roll),
		"rate50": func(roll): return _lands(lg, a, e, id, 0.5, roll),
	}
	_check("direct_free", rows.rate100.call(HIGH) and rows.rate50.call(0.09) and not rows.rate50.call(0.63))
	_with_trait(e, er, XBattler.TRAIT_STATE_RATE, id, 0.5, func():
		_check("direct_r50", rows.rate100.call(0.499) and not rows.rate100.call(0.501) and rows.rate50.call(0.18) and not rows.rate50.call(0.32)))
	_with_trait(e, er, XBattler.TRAIT_STATE_RATE, id, 0.0, func():
		_check("direct_r100", not rows.rate100.call(0.0) and not rows.rate50.call(0.0)))
	_with_trait(e, er, XBattler.TRAIT_STATE_RESIST, id, 1.0, func():
		_check("direct_immune", not rows.rate100.call(0.0) and not rows.rate50.call(0.0)))
	_check("direct_ally", _lands(lg, a, lg.actors[1], id, 1.0, HIGH) and not _lands(lg, a, lg.actors[1], id, 0.5, 0.51))
	# 真入口：on_hit（晴明封禁之术、沙僧流沙…：表里每一条带 state／stack／pick 的），有效度 0 一条都不能挂
	var acts: Dictionary = XTianqiSkills.data().get("actors", {})
	var n := 0
	var free := 0
	for key in acts:
		for row in acts[key].get("on_hit", []):
			var ids: Array = [row.state] if row.has("state") else ([row.stack.state] if row.has("stack") else row.get("pick", []))
			if ids.is_empty():
				continue
			n += 1
			for zero in [false, true]:
				var u := _actor_as(lg, int(key), row.get("need", ""))
				if u == null:
					continue
				var f := {"targets": [e], "on_hit_done": []}
				for x in ids:
					if e.state_ids.has(int(x)):
						e.remove_state(int(x))
				var trs := ids.map(func(x): return {"code": XBattler.TRAIT_STATE_RATE, "dataId": int(x), "value": 0.0})
				if zero:
					er.traits.append_array(trs)
					e.param_mark_dirty()
				_roll(lg, 0.0)
				XTianqiSkills._on_hit(lg, u, XDB.rec("Skills", int(row.skills[0])), e, f)
				var got := ids.any(func(x): return e.state_ids.has(int(x)))
				if zero:
					for tr in trs:
						er.traits.erase(tr)
					e.param_mark_dirty()
					_check("on_hit_%s_%d_zero" % [key, int(ids[0])], not got, row)
				elif got:
					free += 1
	_check("on_hit_rows", n > 0 and free > 0, [n, free])
	# 行动收尾 foe_states
	var m := 0
	for sid in XTianqiSkills._skills:
		var fs: Array = XTianqiSkills.spec(int(sid)).get("foe_states", [])
		for r in fs:
			m += 1
			var st := int(r.state)
			var tr := {"code": XBattler.TRAIT_STATE_RATE, "dataId": st, "value": 0.0}
			_roll(lg, 0.0)
			XTianqiSkills._foe_states(lg, a, XDB.rec("Skills", int(sid)))
			var got1 := e.state_ids.has(st)
			e.remove_state(st)
			er.traits.append(tr)
			e.param_mark_dirty()
			XTianqiSkills._foe_states(lg, a, XDB.rec("Skills", int(sid)))
			_check("foe_states_%s" % sid, not e.state_ids.has(st), [got1, r])
			er.traits.erase(tr)
			e.param_mark_dirty()
	_check("foe_states_rows", m > 0, m)
	# 能力下降直接挂
	_with_trait(e, er, XBattler.TRAIT_DEBUFF_RATE, 3, 0.0, func():
		_check("direct_down_r100", not XTianqiCombat.foe_debuff_lands(lg, a, e, 3)))
	_check("direct_down_free", XTianqiCombat.foe_debuff_lands(lg, a, e, 3) and XTianqiCombat.foe_debuff_lands(lg, null, e, 3))
	lg.end_battle()
	# 西游档：入口恒放行
	var old := _logic(464, false)
	_with_trait(old.enemies[0], old.enemies[0].data(), XBattler.TRAIT_STATE_RATE, id, 0.0, func():
		_check("direct_xiyou", XTianqiCombat.foe_lands(old, old.actors[0], old.enemies[0], id) and XTianqiCombat.foe_debuff_lands(old, old.actors[0], old.enemies[0], 3)))
	old.end_battle()


func _lands(lg: XBattleLogic, u: XBattler, t: XBattler, id: int, rate: float, roll: float) -> bool:
	_roll(lg, roll)
	return XTianqiCombat.foe_lands(lg, u, t, id, rate, {}, {}, roll)


## 借名单里第一个人的身子当 key 号角色，只为过 on_hit 的角色号；要专属物的先看 owns，过不了就跳过
func _actor_as(lg: XBattleLogic, key: int, need) -> XActor:
	var u: XActor = lg.state.actor(key) if lg.state.actors.has(key) else null
	if u == null:
		XTianqi._joining = true
		lg.state.add_actor(key)
		XTianqi._joining = false
		u = lg.state.actor(key)
	if u == null or (str(need) != "" and not XTianqiSkills.owns(u, need)):
		return null
	return u


## 沾尘：45% × 幸运倍数 × 有效度 × 不染 × 曜岳，一次总几率，刷新同一掷（小o P2-1）
func _zhanchen() -> void:
	var lg := _logic(469)
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var c := {"p": {"debuff_params": [2], "debuff_turns": 2, "chance_pct": 45}}
	var std := XTianqiCombat.std_luck(lg)
	for w in [[0.0, 56.25], [9.0, 33.75]]:
		_luk(a, roundf(std * w[0]))
		var p := 45.0 * lg._luk_rate(e, a)
		_check("zc_luck_%s" % w[0], absf(p - w[1]) < 0.6, [p, a.luk])
		for refresh in [false, true]:
			for hit in [true, false]:
				a.buffs[2] = -1 if refresh else 0
				a.buff_turns[2] = 1 if refresh else 0
				XTianqiXinmoTraits.force_roll = p - 0.01 if hit else p + 0.01
				XTianqiXinmoTraits.force_param = 0
				XTianqiXinmoTraits._zhanchen(lg, c, e, a)
				_check("zc_%s_%s_%s" % [w[0], refresh, hit], (a.buff_turns[2] == 2 and a.buffs[2] == -1) == hit, [a.buffs[2], a.buff_turns[2]])
	a.buffs[2] = 0
	XTianqiXinmoTraits.force_roll = -1.0
	XTianqiXinmoTraits.force_param = -1
	lg.end_battle()


## 低层（1、5、10 层）：敌人的必中减益招也看抗性，写几率的只在 0.75～1.25 倍之间，角色幸运 0 和极高都不出界（小o P3-2）
func _low_floors() -> void:
	for f in [1, 5, 10]:
		var lg := _logic(int(XGuardianRework.TROOPS[f]))
		var a: XActor = lg.actors[0]
		var e: XEnemy = lg.enemies[0]
		var rec := XDB.rec("Actors", a.actor_id)
		_check("low%d_sure" % f, _state(lg, e, a, POISON, 1.0, HIGH, 0))
		_with_trait(a, rec, XBattler.TRAIT_STATE_RATE, POISON, 0.5, func():
			_check("low%d_sure_r50" % f, _state(lg, e, a, POISON, 1.0, 0.499, 0) and not _state(lg, e, a, POISON, 1.0, 0.501, 0)))
		for w in [[0.0, 1.25], [10000000.0, 0.75]]:
			_luk(a, w[0])
			_check("low%d_luck%d" % [f, w[0]], absf(lg._luk_rate(e, a) - w[1]) < 0.001 and absf(lg._luk_rate(a, e) - (2.0 - w[1])) < 0.001, [a.luk, lg._luk_rate(e, a)])
		lg.end_battle()


## 状态分类：界面、净化、首领减半、减益抵抗同一个答案（返修 1 第 5 条）
func _kinds() -> void:
	var lg := _logic(464)
	var a: XActor = lg.actors[0]
	var e: XEnemy = lg.enemies[0]
	var diff := []
	for i in range(XDB.table("States").size()) + range(XDB.table("States").size(), 20000):  # 连表外的启封新状态（10801 起、11501 起、10940 起）
		var st := XDB.rec("States", i)
		if i <= 1 or st.is_empty() or str(st.get("name", "")) == "":
			continue
		var bad := XSideStatus.bad_state(st)
		var tab := XSideStatus.state_kind(st, false) == "减益"
		if XSideStatus.is_negative_kind(st) != bad or (XBossStatus.kind_of(st) == "Debuff") != tab or (XBossStatus.panel_kind(st) == "Debuff") != tab or XSmartAI.harmful_state(i) != tab \
				or XTianqiRunewords.is_debuff_state(i) != tab or XTianqiQiyinRule.debuff_state(i) != tab or XTianqiSuits.cleanseable_debuff(i) != tab \
				or XTianqiElementEffects.cleanseable_debuff(i) != (tab and i != XTianqiElementEffects.ST_HOLY):
			diff.append(i)
	_check("kinds_same", diff.is_empty(), diff)
	XImportedBalance.set_acting(a)
	for p in [[1832, "恨锁天地"], [1397, "乾坤挪移"], [1752, "岩脊"], [1093, "笔记本的歌词"], [1372, "阴阳五雷"], [53, "重伤"], [241, "极致冰冷"], [91, "出血"], [935, "恶拳标记"], [1067, "戮仙印记"]]:
		var st := XDB.rec("States", p[0])
		_check("bad_" + p[1], XSideStatus.bad_state(st))
		if int(st.get("autoRemovalTiming", 0)) > 0:
			_check("half_" + p[1], XTianqiSkills.boss_turns(e, p[0], 3) == 2, XTianqiSkills.boss_turns(e, p[0], 3))
	XImportedBalance.set_acting(null)
	# 分类跟着数据走：生门、时间行走、必中这几条现在对敌人是好事，归增益；数据改成坏事就自动变减益，不靠写死的号（803 碎情已由 T1023 改为降伤害，自动归减益）
	for id in [1062, 1517, 527]:
		var good := XDB.rec("States", id)
		_check("data_good_%d" % id, not XSideStatus.bad_state(good) and not XSideStatus._TIANQI_KIND_OVERRIDE.has(id), good.get("name", ""))
		var flipped := good.duplicate(true)
		flipped.traits = [{"code": XBattler.TRAIT_PARAM, "dataId": 2, "value": 0.5}]
		flipped.note = ""
		_check("data_flip_%d" % id, XSideStatus.bad_state(flipped) and XSideStatus.debuff_tab(flipped))
	_check("data_bad_803", XSideStatus.debuff_tab(XDB.rec("States", 803)))
	# 自己付的代价按同一条规则重算，和名单一条不差（T1020 小修）
	var camps: Dictionary = preload("res://tests/virtual_player/t1020_state_kind_dump.gd").camps()
	var cost := []
	for id in camps:
		var c: Dictionary = camps[id]
		var by_source: bool = XTianqiSkills.control_state(id) and c.get("own", []).all(func(x): return str(x).ends_with("序列") or str(x).ends_with("self_states"))
		if c.has("foe") or by_source or id == 969 or not XSideStatus.bad_state(XDB.rec("States", id)):
			continue
		if XSideStatus.UNCLEARABLE.has(id) or not XSideStatus.is_perm_state(XDB.rec("States", id)):
			cost.append(id)
	cost.sort()
	_check("cost_rule", cost == XSideStatus.UNCLEARABLE.filter(func(x): return not x in [833, 2787]), cost)
	_check("cost_not_foe", camps.get(844, {}).get("own", []).is_empty() and camps.get(1353, {}).get("own", []).is_empty())
	# 首领身上 1 回合的重伤：状态栏不写加深；小怪、我方照写
	e.add_state(53)
	a.add_state(53)
	_check("wound_text", int(e.state_turns[53]) == 1 and XTianqiGearCard.state_text(XDB.rec("States", 53), e) == "当前受疗 −40%；吸血不受影响" and XTianqiGearCard.state_text(XDB.rec("States", 53), a).contains("加重"), [e.state_turns.get(53), XTianqiGearCard.state_text(XDB.rec("States", 53), e)])
	e.remove_state(53)
	a.remove_state(53)
	for id in XSideStatus.UNCLEARABLE + [1789]:  # 自己付的代价和写明不可驱散的：负面色、洗不掉
		_check("cost_%d" % id, XSideStatus.bad_state(XDB.rec("States", id)) and not XTianqiElementEffects.cleanseable_debuff(id))
	for id in [637, 651, 2567, 1271, 527]:
		_check("good_%d" % id, not XSideStatus.bad_state(XDB.rec("States", id)))
	lg.end_battle()
	var old := _logic(464, false)
	_check("kinds_xiyou_old", not XSideStatus.unified() and not XBattleEval.harmful_state(53) and XBossStatus.kind_of(XDB.rec("States", 24)) == "Debuff")
	old.end_battle()
