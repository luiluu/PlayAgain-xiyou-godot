extends Node
## T880 启封马老师切磋（XTianqiMaSpar）：
## 一、对话与建议层数只在启封档改，西游档原样；二、大厅地图里走一遍 EV009：打满 10 回合自动收场、总伤害＝逐行之和＝马老师掉的血；
## 三、打完原状态一字不变（经验、熟练、金钱、背包、计数、血蓝 TP、冷却、状态、上一场队伍）、全局成就不变、切磋中不写盘；
## 四、中途收手；五、全员倒下（不走战败、不删档）；六、取消不开战；七、西游档 EV009 仍是原版事件。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"
const WaitBudget := preload("res://tests/wait_budget.gd")
const TIMEOUT_MS := 300000

## 不开地图的宿主：切磋开的战斗用下面的子类，指令由 plan 定
class SparBattle extends XBattleScene:
	var plan := "auto"
	var summary := {}
	var turns := 0
	var saved_during := true
	var achieved_during := false

	func _command(u: XBattler):
		turns = logic.turn
		saved_during = XSave.save(Kit.SLOT) or XSave.save_auto()
		XAchievement.reward(95)
		achieved_during = XState.current.achievements.get("95") == true
		if u is XActor and plan == "escape" and logic.turn >= 3:
			logic.try_escape()
			await _escape_success()
			return "escaped"
		if u is XActor and plan == "wipe":
			for a in logic.actors:
				a.hp = 0.0
				a.add_state(1)
			return [null, null]
		return logic.decide(u)

	func _spar_end(reason: String) -> void:
		turns = logic.turn
		summary = XTianqiMaSpar.tallies(logic)
		summary.reason = reason
		summary.mastery = logic.actors.reduce(func(n, a): return n + a.mastery_uses.values().reduce(func(x, y): return x + y, 0.0), 0.0)
		summary.lost = logic.enemies.reduce(func(n, e): return n + e.mhp - e.hp, 0.0)
		summary.alive = logic.enemies.all(func(e): return e.is_alive())
		var e: XEnemy = logic.enemies[0]
		summary.enemy = [e.def, e.mdf, e.mhp, e.pdr, e.mdr, range(1, XDB.system().elements.size()).map(func(i): return e.element_rate(i)), e.state_ids]
		summary.lines = XTianqiMaSpar.result_message(logic, reason).lines
		await super(reason)


class Host:
	var node: Node
	var plan := "auto"
	var battle: SparBattle

	func start_battle(troop: int, escape: bool, lose: bool) -> int:
		battle = SparBattle.new()
		battle.plan = plan
		battle.setup(troop, escape, lose, XDB.map(5))
		node.get_tree().root.add_child(battle)
		var result: int = await battle.finished
		battle.bgm.stop()
		battle.se.stop()
		battle.queue_free()
		return result


var results: Array = []
var kit
var map_turns := 0
var map_battles: Array = []


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _run() -> void:
	kit = Kit.new("xiyou_tianqi_ma_spar")
	Engine.time_scale = 8.0
	_texts()
	await _direct("auto")
	await _direct("escape")
	await _direct("wipe")
	await _on_map()
	Engine.time_scale = 1.0
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _texts() -> void:
	var s := Kit.new_game()
	var plain := XState.new_game_blank()
	var chair := "<副本协会主席>真诚为大家\\c[4]服务\\c[0]"
	var m := XTianqiMaSpar.rewrite_message(s, 82, 6, {"lines": [chair]})
	_check("chairman_line", m.lines.size() == 2 and str(m.lines[1]).contains("16层"), m)
	_check("chairman_once", XTianqiMaSpar.rewrite_message(s, 82, 6, m).lines.size() == 2)
	_check("abyss_chairman", XTianqiMaSpar.rewrite_message(s, 141, 8, {"lines": ["\\n<副本协会主席>呵呵，天道扭曲"]}).lines.size() == 2)
	_check("chairman_other_line", XTianqiMaSpar.rewrite_message(s, 82, 6, {"lines": ["<副本协会主席>进去吧！"]}).lines.size() == 1)
	_check("tower_line", str(XTianqiMaSpar.rewrite_message(s, 31, 4, {"lines": ["\\n<勇者之塔>"]}).lines[-1]).contains("16层"))
	_check("tower_elsewhere", XTianqiMaSpar.rewrite_message(s, 18, 2, {"lines": ["勇者之塔"]}).lines.size() == 1)
	_check("xiyou_text_untouched", XTianqiMaSpar.rewrite_message(plain, 82, 6, {"lines": [chair]}).lines.size() == 1
		and XTianqiMaSpar.rewrite_message(plain, 31, 4, {"lines": ["\\n<勇者之塔>"]}).lines.size() == 1)
	_check("intercept_scope", XTianqiMaSpar.intercepts(s, 5, 9) and not XTianqiMaSpar.intercepts(s, 5, 10) and not XTianqiMaSpar.intercepts(plain, 5, 9))


func _snapshot(s: XState) -> String:
	var d := s.to_dict().duplicate(true)
	d.erase("playSeconds")
	d.erase("mapEvents")  # 地图上 NPC 走动自己在走，与切磋无关
	return var_to_str(d)


## 出战者带着残血、冷却、状态去切磋
func _prepared() -> XState:
	var s := Kit.new_game()
	var a: XActor = s.battle_members()[0]
	a.hp = floorf(a.mhp * 0.6)
	a.mp = floorf(a.mmp * 0.5)
	a.tp = 7.0
	a.cooldowns[1] = 3.0
	s.gold = 12345
	s.last_troop = [1]
	return s


func _direct(plan: String) -> void:
	var s := _prepared()
	var before := _snapshot(s)
	var last: Array = s.last_troop.duplicate()
	var achievements := JSON.stringify(XConfig.achievements())
	var host := Host.new()
	host.node = self
	host.plan = plan
	await XTianqiMaSpar.spar(host, s)
	var b := host.battle
	var r: Dictionary = b.summary
	_check(plan + "_ended_by_spar", not r.is_empty(), plan)
	if r.is_empty():
		return
	_check(plan + "_state_back", XState.current == s and not XTianqiMaSpar.running)
	var after := _snapshot(s)
	_check(plan + "_state_unchanged", after == before and s.last_troop == last, _diff(before, after))
	_check(plan + "_no_achievement", JSON.stringify(XConfig.achievements()) == achievements and not b.achieved_during)
	_check(plan + "_no_save", not b.saved_during)
	_check(plan + "_no_mastery", r.mastery == 0.0, r.mastery)
	_check(plan + "_enemy_alive", r.alive)
	_check(plan + "_enemy_neutral", r.enemy[0] == 1.0 and r.enemy[1] == 1.0, r.enemy)
	var sum := 0.0
	for row in r.rows:
		sum += row[1]
	_check(plan + "_total_is_sum", sum == r.total and r.total == floorf(r.lost), [sum, r.total, r.lost, r.rows])
	_check(plan + "_lines_fit", r.lines.size() <= 4, r.lines)
	print(plan, " ", b.turns, " 回合 ", r.reason, " ", JSON.stringify(r.rows), " 敌 ", r.enemy)
	match plan:
		"auto":
			_check("ten_turns", b.turns == XTianqiMaSpar.TURNS and r.total > 0.0, [b.turns, r.total])
		"escape":
			_check("escape_early", b.turns == 3 and r.reason == "这就收手了？", [b.turns, r.reason])
		"wipe":
			_check("wipe_ends", b.turns <= 2 and r.total == 0.0 and r.reason.contains("倒下"), [b.turns, r])


func _diff(a: String, b: String) -> String:
	var x := a.split("\n")
	var y := b.split("\n")
	for i in mini(x.size(), y.size()):
		if x[i] != y[i]:
			return "%d: %s → %s" % [i, x[i], y[i]]
	return "%d/%d" % [x.size(), y.size()]


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _scene() -> Node:
	return get_tree().current_scene


func _on_ui_child(n: Node) -> void:
	if n is XBattleScene:
		n.logic.auto = true
		map_battles.append(n.logic.troop_id)
		n.finished.connect(func(_r): map_turns = n.logic.turn, CONNECT_ONE_SHOT)


func _idle(map: XMapScene) -> void:
	var t0 := WaitBudget.new(TIMEOUT_MS)
	while t0.waiting() and map.busy:
		await get_tree().process_frame


func _on_map() -> void:
	var s := _prepared()
	s.map_id = 5
	s.x = 20
	s.y = 21
	get_tree().change_scene_to_file(MAP_SCENE)
	var t0 := WaitBudget.new(TIMEOUT_MS)
	while t0.waiting() and not (_scene() is XMapScene and _scene().map_id == 5 and not _scene().busy):
		await get_tree().process_frame
	await _frames(30)
	var map: XMapScene = _scene()
	map.ui.child_entered_tree.connect(_on_ui_child)
	var ev: MVEvent = null
	for e in map.events:
		if e.event_id == XTianqiMaSpar.EVENT:
			ev = e
	_check("map_event_present", ev != null)
	if ev == null:
		return
	XMessageBox.auto_answers = [1]
	await _idle(map)
	await map.run_event(ev)
	_check("cancel_no_battle", map_battles.is_empty() and not map.busy, map_battles)
	var before := _snapshot(s)
	await _idle(map)
	XMessageBox.auto_answers = [0]
	before = _snapshot(s)
	await map.run_event(ev)
	_check("map_spar", map_battles == [XTianqiMaSpar.TROOP] and map_turns == XTianqiMaSpar.TURNS, [map_battles, map_turns])
	_check("map_back", XState.current == s and not map.busy and not XTianqiMaSpar.running)
	var after := _snapshot(s)
	_check("map_state_unchanged", after == before, _diff(before, after))
