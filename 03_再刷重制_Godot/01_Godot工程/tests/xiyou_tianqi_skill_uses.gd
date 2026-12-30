extends Node
## T887 技能等级：每级次数、存次数、新人起步（XTianqiSkillLevel 的 USES、START），加护盾招的 11～13 级（XTianqiSkillPeak.shield_*）。
## 一、默认关、次数表、十一招和渡鸦统一；二、差一次、正好、存满、抬层立刻升一级不连升；三、旧档原样、关开不丢；四、起步：入队、学会、归并、离队再回、
## 副本和存档外的不算；五、真打一场和切磋；六、护盾招：每级盾量、13 级两种、上限、省消耗、选招估算、说明卡；七、敌人和西游档不动。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const Text := preload("res://modes/xiyou/core/tianqi_skill_text.gd")
const GREEN := 2
const MAIN := 161  # 60 级就会的常规全体招
var results: Array = []
var kit


class Det extends XBattleLogic:
	func _float(reason: String) -> float:
		match reason:
			"hit", "add_state":
				return 0.0
			"evade", "critical", "counter":
				return 0.9999
		return super._float(reason)


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL_NOW ", name, " ", JSON.stringify(detail).left(900))


func _switch(v: bool) -> void:
	XTianqiSkillLevel.ENABLED = v
	XTianqiSkillPeak.ENABLED = v


## 新开一局：先按 floor_no 放好层数，再让 lineup 入队
func _state(lineup: Array, floor_no := 1, level := 60) -> XState:
	var s := XTianqi.start_new_game(3, "lianyu", lineup.slice(0, 5))
	XTianqi.take_pending()
	XState._become_current(s)
	s.actor_max_level = 80
	s.map_id = 4
	s.set_variable(20, floor_no)
	for id in lineup:
		_join(s, int(id))
	for i in s.battle_slots.size():
		s.battle_slots[i] = int(lineup[i]) if i < mini(4, lineup.size()) else 0
	for id in lineup:
		s.actor(int(id)).change_level_mv(level)
		s.actor(int(id)).recover_all()
	return s


func _join(s: XState, id: int) -> void:
	XTianqi._joining = true
	s.add_actor(id)
	XTianqi._joining = false


func _use(a, id: int, times := 1) -> void:
	for i in times:
		XSkillMastery.record(a, XDB.rec("Skills", id))
		XSkillMastery.all_actions_end(a)


## 当前 [等级, 次数]
func _now(a, id: int) -> Array:
	return [XSkillMastery.level(a, id), XSkillMastery.uses(a, id)]


func _put(a, id: int, lv: int, used := 0.0) -> void:
	a.mastery_group[XTianqiSkillLevel.root(a, id)] = [lv, used]


func _run() -> void:
	kit = Kit.new("xiyou_tianqi_skill_uses")
	XTianqiPlaceholders.unlock_override[181] = true  # 芙空还没开放，测试里放开
	_check("default_on", XTianqiSkillLevel.ENABLED and XTianqiSkillLevel.USES and XTianqiSkillLevel.START)
	_switch(false)  # T900 起默认开；下面先关掉走回退那一段，再打开走正文
	XTianqiSkillAffix.ENABLED = false
	_table()
	_bank()
	_old_save()
	_start()
	_battle_counts()
	_shields()
	_outside()
	_switch(false)
	XAlienBattle._logic_ref = null
	XTianqiPlaceholders.unlock_override.erase(181)
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail).left(1200))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_skill_uses", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 一、次数表 ----

func _table() -> void:
	_switch(true)
	var s := _state([GREEN, 167], 30)
	var a: XActor = s.actor(GREEN)
	var got := []
	for lv in 10:
		_put(a, MAIN, lv)
		got.append(XSkillMastery.usage_max(a, MAIN))
	_check("table", got == [6.0, 6.0, 6.0, 6.0, 12.0, 12.0, 12.0, 12.0, 12.0, 12.0], got)
	_put(a, MAIN, 0)
	_use(a, MAIN, 95)
	_check("total_95_not_yet", _now(a, MAIN) == [9, 11.0], _now(a, MAIN))
	_use(a, MAIN)
	_check("total_96", _now(a, MAIN)[0] == 10, _now(a, MAIN))
	_use(a, MAIN, 5)
	_check("top_no_bank", _now(a, MAIN) == [10, 0.0], _now(a, MAIN))
	# 另有公式的招（原版备注）和渡鸦：全库扫一遍，归并表里的每个号都读同一张表
	var groups: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(XTianqiSkillLevel.PATH)).actors
	var special := {}
	var bad := []
	for aid in groups:
		var b := XActor.new().setup(int(aid))
		for g in groups[aid].groups:
			for i in g.ids:
				var id := int(i)
				if str(XSkillMastery.data(id).exp).strip_edges() != str(XSkillMastery.data(MAIN).exp).strip_edges():
					special[id] = true
				if XTianqiSkillLevel.is_internal(b, id) or not (g.get("parents", []) as Array).is_empty():
					continue
				for lv in [0, 3, 4, 9]:
					b.mastery_group[int(g.root)] = [lv, 0.0]
					if XSkillMastery.usage_max(b, id) != (6.0 if lv < 4 else 12.0):
						bad.append([aid, id, lv, XSkillMastery.usage_max(b, id)])
	_check("one_table_for_all", bad.is_empty() and special.size() >= 11 and special.has(10122), [bad.slice(0, 5), special.keys()])
	XTianqiSkillLevel.USES = false
	_put(a, MAIN, 6)
	_check("uses_switch", XSkillMastery.usage_max(a, MAIN) == 6.0 and XSkillMastery.usage_max(s.actor(167), 10122) == 8.0 + 4.0 * (XSkillMastery.level(s.actor(167), 10122) + 1))
	XTianqiSkillLevel.USES = true


# ---- 二、存次数 ----

func _bank() -> void:
	_switch(true)
	var s := _state([GREEN, 167], 1)
	var a: XActor = s.actor(GREEN)
	_put(a, MAIN, 4)
	_use(a, MAIN, 11)
	_check("bank_11", _now(a, MAIN) == [4, 11.0], _now(a, MAIN))
	s.set_variable(20, 6)
	_check("one_short_stays", _now(a, MAIN) == [4, 11.0], _now(a, MAIN))
	_use(a, MAIN)
	_check("one_more_rises", _now(a, MAIN) == [5, 0.0], _now(a, MAIN))
	_use(a, MAIN, 40)
	_check("bank_full_12", _now(a, MAIN) == [5, 12.0] and XSkillMastery.is_maxed(a, MAIN), _now(a, MAIN))
	var f := Text.info(a, MAIN)
	_check("text_stored", f.stored == 12 and Text.next_text(f) == "第 11 层提升上限　已存 12 次", [f, Text.next_text(f)])
	var sign := XPower._signature(a)
	XSkillNotice._pending.clear()
	s.set_variable(20, 11)
	_check("lift_rises_at_once", _now(a, MAIN) == [6, 0.0], _now(a, MAIN))
	_check("lift_notice", XSkillNotice._pending.size() == 1 and XSkillNotice._pending.values()[0].to == 6, XSkillNotice._pending)
	_check("lift_power_signature", XPower._signature(a) != sign)
	# 一次抬好几层也只升一级；没存满的不动；层数往回改不掉级
	_use(a, MAIN, 40)
	s.set_variable(20, 30)
	_check("no_double_rise", _now(a, MAIN) == [7, 0.0], _now(a, MAIN))
	s.set_variable(20, 1)
	_check("floor_back_keeps", _now(a, MAIN) == [7, 0.0], _now(a, MAIN))
	# 渡鸦
	s.set_variable(20, 1)
	var r: XActor = s.actor(167)
	_put(r, 10122, 4)
	_use(r, 10122, 30)
	_check("raven_bank", _now(r, 10122) == [4, 12.0], _now(r, 10122))
	s.set_variable(20, 6)
	_check("raven_rises", _now(r, 10122) == [5, 0.0], _now(r, 10122))
	# 不涨级的招不记
	_use(a, 2, 3)
	_check("guard_no_bank", _now(a, 2) == [0, 0.0], _now(a, 2))
	# 存着的读档还在；读档前后各抬一次层
	s = _state([GREEN], 1)
	a = s.actor(GREEN)
	_put(a, MAIN, 4)
	_use(a, MAIN, 20)
	var back: XState = kit.roundtrip()
	_check("bank_saved", _now(back.actor(GREEN), MAIN) == [4, 12.0], _now(back.actor(GREEN), MAIN))
	# 开关关着时过层，重开读档就升
	_switch(false)
	back.set_variable(20, 6)
	_check("off_no_settle", back.actor(GREEN).mastery_group[MAIN] == [4, 12.0])
	_switch(true)
	back = kit.roundtrip()
	_check("reopen_settles", _now(back.actor(GREEN), MAIN) == [5, 0.0], _now(back.actor(GREEN), MAIN))


# ---- 三、旧档 ----

func _old_save() -> void:
	_switch(false)
	var s := _state([GREEN, 167], 10)
	var a: XActor = s.actor(GREEN)
	_check("off_no_record", a.mastery_group.is_empty() and s.actor(167).mastery_group.is_empty())
	a.mastery_levels[MAIN] = 8
	a.mastery_uses[MAIN] = 3.0
	a.mastery_levels[504] = 2
	a.mastery_uses[504] = 5.0
	s.actor(167).mastery_levels[10122] = 5
	s.actor(167).mastery_uses[10122] = 27.0  # 旧公式要 8＋4×6＝32 次
	var old := JSON.stringify([a.mastery_levels, a.mastery_uses])
	var back: XState = kit.roundtrip()
	_switch(true)
	back = kit.roundtrip()
	a = back.actor(GREEN)
	var r: XActor = back.actor(167)
	_check("old_as_is", _now(a, MAIN) == [8, 3.0] and _now(a, 504) == [2, 5.0] and _now(r, 10122) == [5, 27.0] and a.mastery_group.is_empty(), [_now(a, MAIN), _now(a, 504), _now(r, 10122), a.mastery_group])
	_use(a, MAIN, 30)
	_check("old_over_cap_kept", _now(a, MAIN) == [8, 12.0], _now(a, MAIN))
	_use(r, 10122)
	_check("old_more_uses_not_cut", _now(r, 10122) == [5, 27.0], _now(r, 10122))
	back.set_variable(20, 11)
	_check("old_over_cap_waits", _now(a, MAIN) == [8, 12.0] and _now(r, 10122) == [6, 0.0], [_now(a, MAIN), _now(r, 10122)])
	back.set_variable(20, 26)
	_check("old_over_cap_rises", _now(a, MAIN) == [9, 0.0], _now(a, MAIN))
	# 关、再开
	_switch(false)
	_check("off_restores", JSON.stringify([a.mastery_levels, a.mastery_uses]) == old and XSkillMastery.level(a, MAIN) == 8 and XSkillMastery.uses(a, MAIN) == 3.0 and XSkillMastery.usage_max(a, MAIN) == 6.0)
	back = kit.roundtrip()
	_switch(true)
	_check("on_again", _now(back.actor(GREEN), MAIN) == [9, 0.0] and _now(back.actor(167), 10122) == [6, 0.0], _now(back.actor(GREEN), MAIN))


# ---- 四、起步 ----

func _start() -> void:
	_switch(true)
	var got := {}
	for f in {1: 1, 5: 1, 6: 2, 11: 3, 16: 4, 21: 5, 26: 6, 30: 7}:
		var x := _state([GREEN], 1)
		x.actor(14).change_level_mv(60)  # 入队前就会的招：当时不记，入队才给
		x.set_variable(20, f)
		_join(x, 14)
		got[f] = [_now(x.actor(14), 1)[0]] + x.actor(14).skill_ids.filter(func(i): return XSkillMastery.note_max(i) > 0 and XDB.rec("Skills", i).occasion == 1).map(func(i): return _now(x.actor(14), i)[0])
	var want := {1: 1, 5: 1, 6: 2, 11: 3, 16: 4, 21: 5, 26: 6, 30: 7}
	_check("join_level", want.keys().all(func(f): return got[f].size() > 1 and got[f].all(func(v): return v == want[f])), got)
	var s := _state([GREEN], 1)
	var a: XActor = s.actor(GREEN)
	_check("opening_1", _now(a, MAIN) == [1, 0.0], _now(a, MAIN))
	_check("no_notice", not XSkillNotice._pending.values().any(func(p): return p.actorId == 14), XSkillNotice._pending)
	# 没入队的人不先记，入队那一刻按当时的上限
	s.actor(24)
	_check("bench_not_marked", s.actor(24).mastery_group.is_empty(), s.actor(24).mastery_group)
	# 队里的人新学会一招；同一招的后一阶接着原来的等级，不会变高也不会变低
	s.set_variable(20, 21)
	a.forget_skill(504)
	a.forget_skill(4755)
	a.mastery_group.erase(XTianqiSkillLevel.root(a, 504))
	a.learn_skill(504)
	_check("learn_level", _now(a, 504) == [5, 0.0] and _now(a, MAIN)[0] == 1, [_now(a, 504), _now(a, MAIN)])
	a.mastery_group.erase(504)
	a.learn_skill(504)
	_check("learn_again_not_new", _now(a, 504) == [0, 0.0], _now(a, 504))
	_put(a, 504, 3, 4.0)
	a.forget_skill(504)
	a.learn_skill(4755)
	_check("stage_keeps_lower", _now(a, 4755) == [3, 4.0], _now(a, 4755))
	_put(a, 504, 7, 2.0)
	a.forget_skill(4755)
	a.learn_skill(504)
	_check("stage_keeps_higher", _now(a, 504) == [7, 2.0], _now(a, 504))
	# 只有旧记录、还没归并记录的：旧的算数
	a.mastery_group.erase(504)
	a.mastery_levels[4755] = 2
	a.forget_skill(504)
	a.learn_skill(504)
	_check("old_record_counts", _now(a, 504) == [2, 0.0] and not a.mastery_group.has(504), _now(a, 504))
	# 离队再回来不再抬
	_join(s, 14)
	var b: XActor = s.actor(14)
	var first: Array = b.mastery_group.values().map(func(v): return v[0])
	s.remove_actor(14)
	s.set_variable(20, 30)
	_join(s, 14)
	_check("rejoin_same", b.mastery_group.values().map(func(v): return v[0]) == first and first.has(5), first)
	# 预览用的副本学招不算；几招共用的追加、宿傩借源的招、不涨级的招不记
	var c = XEquipment.clone(a)
	c.learn_skill(104)
	_check("clone_not_marked", c.skill_ids.has(104) and not c.mastery_group.has(XTianqiSkillLevel.root(c, 104)), c.mastery_group)
	_join(s, 172)
	_join(s, 23)
	_join(s, 171)
	var u: XActor = s.actor(172)
	_check("no_passives", [u, s.actor(171), s.actor(23), a, b].all(func(x): return x.mastery_group.keys().all(func(k): return k == 1 or int(XDB.rec("Skills", k).occasion) != 3)), s.actor(171).mastery_group)
	_check("strong_joined", [171, 172, 23].all(func(k): return s.party.has(k)), s.party)
	_check("no_source_no_parents", not u.mastery_group.has(10233) and not u.mastery_group.has(10236) and not u.mastery_group.has(1) and not s.actor(23).mastery_group.has(533), u.mastery_group)
	_check("no_zero_cap", [s.actor(23), u, s.actor(171)].all(func(x): return x.mastery_group.keys().all(func(k): return XSkillMastery.note_max(k) > 0)))
	var t: XActor = s.actor(171)
	_check("toji_tool", XSkillMastery.level(t, t.attack_skill_id()) == 7, [t.attack_skill_id(), t.mastery_group])
	XTianqiSkillLevel.START = false
	_join(s, 55)
	_check("start_switch", s.actor(55).mastery_group.is_empty())
	XTianqiSkillLevel.START = true


# ---- 五、真打 ----

func _battle(s: XState) -> XBattleLogic:
	var lg := Det.new()
	lg.setup(2, s, XBattleRandom.create("0000000000000887"))
	XAlienBattle._logic_ref = weakref(lg)
	for a in lg.actors:
		a.hp = a.mhp
		a.mp = a.mmp
	return lg


func _cast(lg, a, id: int, t = null) -> void:
	a.mp = a.mmp
	a.tp = maxf(a.tp, 50.0)
	a.cooldowns.clear()
	lg.act(a, XDB.rec("Skills", id), t if t != null else lg.enemies[0])
	for e in lg.enemies:
		e.state_ids.erase(1)
		e.hp = e.mhp


func _battle_counts() -> void:
	_switch(true)
	var s := _state([GREEN, 4, 14, 31], 1)
	var lg := _battle(s)
	var a = lg.actors[0]
	_put(a, MAIN, 4)
	for i in 14:
		_cast(lg, a, MAIN)
	_check("battle_counts_and_banks", _now(a, MAIN) == [4, 12.0], _now(a, MAIN))
	XTianqiMaSpar.running = true
	_put(a, MAIN, 4, 3.0)
	for i in 3:
		_use(a, MAIN)
	XTianqiMaSpar.running = false
	_check("spar_not_counted", _now(a, MAIN) == [4, 3.0], _now(a, MAIN))


# ---- 六、护盾招 ----

## 放一次，返回 [原生盾, 各来源账本盾和剩几回合]
func _shield(who: int, id: int, lv: int, mates := [31, 4, 14]) -> Dictionary:
	var s := _state([who] + mates, 30, 80)
	if who == 181:
		XTianqiSave.section(s, "fukong")["route"] = "alien" if id == 11521 else "red"
		XTianqiFukong.sync_skills(s.actor(who))
	var a: XActor = s.actor(who)
	if not a.skill_ids.has(id):
		a.skill_ids.append(id)
	_put(a, id, lv)
	var lg := _battle(s)
	if id == 11521:
		for e in lg.enemies:
			XTianqiFukongAlien.add_erosion(lg, e, 5, a)
	if who == 175:
		XGuyu.reserves[175] = XGuyu.base_mhp(a) * 0.5  # 储备 30%＝谷雨生命上限的 15%，离每人 20% 的上限还有余地
	var t = lg.actors[1]
	var was := [a.shield, t.shield]
	_cast(lg, a, id, a)
	var rows := XShieldLedger.rows(t) + XShieldLedger.rows(a)
	return {"self": a.shield - was[0], "mate": t.shield - was[1], "mhp": a.mhp,
		"rows": rows.map(func(r): return [r.source, r.amount, r.until - XShieldLedger.current_round() + 1]), "lg": lg, "a": a}


func _shields() -> void:
	_switch(true)
	var kinds: Dictionary = XTianqiSkillPeak.conf().shield.ids
	var who := {5671: 107, 5672: 107, 5674: 107, 5648: 131, 5651: 131, 10291: 175, 10326: 176, 10336: 177, 11509: 181, 11521: 181}
	for g in XTianqiSkillLevel._groups:
		for r in XTianqiSkillLevel._groups[g].values():
			for i in r.ids:
				if kinds.has(str(i)):
					who[int(i)] = int(g)
	var all := {}
	for k in kinds:
		var id := int(k)
		var got := {}
		for lv in [10, 11, 13]:
			var x := _shield(who[id], id, lv)
			var rows: Array = x.rows
			got[lv] = [maxf(x.self, x.mate), rows[0][1] if not rows.is_empty() else 0.0, rows[0][2] if not rows.is_empty() else 0]
			x.lg = null
		all[k] = got
		var col := 0 if kinds[k] == "amount" else 1
		var base: float = got[10][col]
		var top := 1.25 if kinds[k] == "amount" else 1.15
		_check("shield_%s" % k, base > 0.0 and absf(got[11][col] / base - 1.05) < 0.002 and absf(got[13][col] / base - top) < 0.002
			and (kinds[k] == "amount" or (got[10][2] == 2 and got[11][2] == 2 and got[13][2] == 3)), got)
	# 谷雨每人上限还是她生命上限的 20%
	var s := _state([175, 31, 4, 14], 30, 80)
	var a: XActor = s.actor(175)
	_put(a, 10291, 13)
	var lg := _battle(s)
	XGuyu.reserves[175] = a.mhp * 0.9
	_cast(lg, a, 10291, a)
	var top_row := XShieldLedger.rows(lg.actors[1])
	_check("guyu_cap", top_row.size() == 1 and top_row[0].amount == floorf(XGuyu.base_mhp(a) * 0.2), [top_row, a.mhp])
	# 分开关；0～10 级、总开关关着不变
	s = _state([107, 31, 4, 14], 30, 80)
	a = s.actor(107)
	var m := []
	for lv in [0, 10, 11, 12, 13]:
		_put(a, 5671, lv)
		m.append(snappedf(XTianqiSkillPeak.shield_mult(a, 5671), 0.0001))
	_check("shield_mult", m == [1.0, 1.0, 1.05, 1.1, 1.25], m)
	XTianqiSkillPeak.EFFECTS = false
	_check("shield_effects_off", is_equal_approx(XTianqiSkillPeak.shield_mult(a, 5671), 1.15) and Text.effect(a, 5671) == "")
	XTianqiSkillPeak.EFFECTS = true
	XTianqiSkillPeak.SUPPORT = false
	_check("shield_support_off", is_equal_approx(XTianqiSkillPeak.shield_mult(a, 5671), 1.1))
	XTianqiSkillPeak.SUPPORT = true
	XTianqiSkillPeak.ENABLED = false
	_check("shield_all_off", XTianqiSkillPeak.shield_mult(a, 5671) == 1.0 and XTianqiSkillPeak.shield_turns(a, 10291) == 0)
	XTianqiSkillPeak.ENABLED = true
	# 省消耗：1～12 级照旧，13 级那一档换成护盾
	var c := []
	for lv in [10, 11, 12, 13]:
		_put(a, 5671, lv)
		c.append(snappedf(XTianqiSkillPeak.cost_rate(a, XDB.rec("Skills", 5671)), 0.0001))
	_check("shield_cost", str(c) == str([0.8, 0.7, 0.6, 0.6]), c)
	# 自动战斗估的盾量和实际给的一样
	lg = _battle(s)
	var ai := XSmartAI.new(lg, a)
	var guess: float = ai.tq_shield(a, a, XDB.rec("Skills", 5671))
	_check("ai_same", guess > 0.0 and guess == floorf(a.mhp * 0.2 * 1.25), [guess, a.mhp])
	# 说明卡
	_check("text_amount", Text.effect(a, 5671) == "护盾量 +10%", Text.effect(a, 5671))
	var g: XActor = _state([175, 176, 177, 181], 30, 80).actor(175)
	_check("text_turns", Text.effect(g, 10291) == "护盾持续 +1 回合", Text.effect(g, 10291))
	var lines := [["护盾：自身获得最大生命 20% 的护盾", "护盾：自身获得最大生命 25% 的护盾"], ["效果：护盾＝目标最大生命20%（星影队友5%）", "效果：护盾＝目标最大生命25%（星影队友6.25%）"],
		["效果：龙气补满；获得护盾（最大生命15%）", "效果：龙气补满；获得护盾（最大生命18.75%）"], ["效果：吸收全场侵蚀（上限 10 层），每层获最大生命 3% 护盾", "效果：吸收全场侵蚀（上限 10 层），每层获最大生命 3.75% 护盾"],
		["效果：消耗谷雨当前生命储备的30%，全队每人获得等量护盾（每人不超过谷雨生命上限20%）", "效果：消耗谷雨当前生命储备的30%，全队每人获得其 125% 的护盾（每人不超过谷雨生命上限20%）"]]
	_check("text_scale", lines.all(func(l): return Text.scale_shield(l[0], 1.25) == l[1] and Text.scale_shield(l[0], 1.0) == l[0]), lines.map(func(l): return Text.scale_shield(l[0], 1.25)))
	# 名单上每一招的说明卡真的改了数
	var dry := []
	for k in kinds:
		var id := int(k)
		var x := _state([who[id], GREEN], 30, 80)
		var u: XActor = x.actor(who[id])
		if not u.skill_ids.has(id):
			u.skill_ids.append(id)
		var texts := []
		for lv in [10, 13]:
			_put(u, id, lv)
			var rows := XHelpCard._content(XDB.rec("Skills", id), "skill")
			Text.scale_rows(u, XDB.rec("Skills", id), rows)
			texts.append("\n".join(PackedStringArray(rows.map(func(r): return str(r[0])).filter(func(t): return t.contains("盾")))))
		if texts[0] == texts[1]:
			dry.append([id, texts[0]])
	_check("card_changes", dry.is_empty(), dry)


# ---- 七、敌人、西游档 ----

func _outside() -> void:
	_switch(true)
	var s := _state([GREEN], 21)
	var lg := _battle(s)
	var e = lg.enemies[0]
	e.mastery_levels[MAIN] = 5
	_check("enemy_same", XSkillMastery.usage_max(e, MAIN) == 6.0 and not XTianqiSkillLevel.can_bank(e, MAIN) and XTianqiSkillPeak.shield_mult(e, 5671) == 1.0)
	XAlienBattle._logic_ref = null
	var got := {}
	for on in [false, true]:
		_switch(on)
		var x := XState.new()
		XState._become_current(x)
		x.set_variable(20, 21)
		x.set_variable(8, 8)
		x.set_variable(13, 1)
		x.add_actor(GREEN)
		x.add_actor(167)
		var a: XActor = x.actor(GREEN)
		a.learn_skill(504)
		_use(a, MAIN, 100)
		_use(a, 504, 7)
		_use(x.actor(167), 10122, 50)
		x.set_variable(20, 30)
		got[on] = JSON.stringify([a.mastery_levels, a.mastery_uses, a.mastery_group, x.actor(167).mastery_levels, x.actor(167).mastery_uses, x.actor(167).mastery_group])
	_check("xiyou_same", got[false] == got[true] and got[false].contains("8"), got)
	_switch(false)
