extends Node
## T876：说明写着 N 回合的状态不再带永久标记（<Permanent>）。
## 一、全部启封生效记录里，限时却带标记的只剩登记过的（与 天启篇数据校验.py permanent_timed 同口径，按游戏里 XDB.rec 的真值再查一遍）；
## 二、实战：挂上 → 没倒下时照原回合数到期；倒下 → 状态清掉，复活后不回来；1317 亲朋好友倒下后仍留着（鼬开万花筒要用）；
## 三、减益能被圣佑净化；四、西游档记录照旧带标记，倒下后照旧保留。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const Bench := preload("res://tests/virtual_player/t876_boss_bench.gd")
const KEEP := [1317, 1833, 1045, 1311, 1316, 1839, 2035]
const DEBUFFS := [1129, 1134, 1135, 1139, 1145, 1187, 1527, 1564, 1567, 1664]

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _run() -> void:
	GameApp.fast_headless_frames()
	var kit := Kit.new("xiyou_tianqi_t876")
	seed(876)
	var logic := _logic(true)
	_records()
	_battle(logic)
	_xiyou(_logic(false))
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _logic(tianqi: bool) -> XBattleLogic:
	var s := XState.new_game(XTianqi.legacy_of("lianyu"), 109, [])
	if tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "lianyu", "lineup": [109]}
	XState._become_current(s)
	var logic := XBattleLogic.new()
	logic.setup(int(XGuardianRework.TROOPS[5]), s, XBattleRandom.create("876"))
	return logic


func _timed(id: int) -> bool:
	return int(XDB.rec("States", id).get("autoRemovalTiming", 0)) in [1, 2]


func _records() -> void:
	for id in Bench.IDS:
		_check("rec.%d" % id, _timed(id) and not XResourceContext.permanent(id) and not str(XDB.rec("States", id).note).to_lower().contains("<permanent>"))
	for id in KEEP:
		_check("keep.%d" % id, _timed(id) and XResourceContext.permanent(id))
	for id in DEBUFFS:
		_check("cleanse.%d" % id, XTianqiElementEffects.removable_debuff(id) == (XBossStatus.kind_of(XDB.rec("States", id)) == "Debuff"))
	_check("cleanse.stun", XTianqiElementEffects.removable_debuff(1187))
	_check("note.1045", str(XDB.rec("States", 1045).note).contains("持续5次行动") and int(XDB.rec("States", 1045).minTurns) == 5)
	_check("note.2033", str(XDB.rec("States", 2033).note).contains("持续 3 回合") and int(XDB.rec("States", 2033).minTurns) == 3)
	_check("cleanse.cost", not XTianqiElementEffects.removable_debuff(1833))


func _battle(logic: XBattleLogic) -> void:
	var a: XBattler = logic.actors[0]
	for id in Bench.IDS + [1317]:
		var rec := XDB.rec("States", id)
		# 到期：照记录的回合数，最后一次才去掉
		a.add_new_state(id)
		a.state_turns[id] = int(rec.minTurns)
		var ticks := 0
		while a.state_ids.has(id) and ticks < 20:
			logic._tick_states(a, int(rec.autoRemovalTiming))
			ticks += 1
		_check("expire.%d" % id, ticks == maxi(1, int(rec.minTurns)), [ticks, rec.minTurns])
		# 倒下再复活
		a.add_new_state(id)
		a.state_turns[id] = int(rec.minTurns)
		a.add_new_state(1)
		_check("death.%d" % id, a.state_ids.has(id) == (id == 1317), a.state_ids)
		a.state_ids.erase(1)
		a.state_ids.erase(id)
		a.state_turns.erase(id)
		a.hp = a.mhp


func _xiyou(logic: XBattleLogic) -> void:
	var a: XBattler = logic.actors[0]
	for id in Bench.IDS:
		if id >= 10800:
			continue  # 启封新增的状态，西游档没有
		_check("xiyou.%d" % id, XResourceContext.permanent(id))
	a.add_new_state(1121)
	a.add_new_state(1)
	_check("xiyou.death_keeps", a.state_ids.has(1121), a.state_ids)
