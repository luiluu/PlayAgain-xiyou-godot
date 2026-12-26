extends "res://tests/xiyou_tianqi_smart_ai_eval.gd"
## T900（启封养成开关全部打开）专项，夹具用统一预览专项的：
## 一、选招分帧（XSmartAI.WARM_FRAMES）：先分几步算好估伤再选，和一次算完选出来的招、目标、分数、前六名一字不差，随机流不多取；
##     中途有写入、换人就作废；回退开关、统一预览关、西游档都不进。
## 二、提速的两个缓存（RACE_SCAN_ONCE、STILL_MEMO）关着和开着选招逐项相同。
## 三、耗时（PERF 行，交付单抄）：一次算完、每帧最长、最后选招那一下。


func _run() -> void:
	XTianqiJinran.ENABLED = false
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	seed(20261225)
	XTianqiSkills.reload_table()
	XGojo.unlock_override = 1
	_warm()
	_warm_guards()
	await _warm_leave()
	_speedups()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", str(r.detail).left(600))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _brief(r: Dictionary) -> String:
	return var_to_str([r.get("skill", {}).get("id"), r.target.get_instance_id() if r.get("target") is XBattler else null, r.get("score"),
		r.candidates.map(func(c): return [c.id, c.item, c.score, c.target.get_instance_id() if c.target is XBattler else null])])


func _warm() -> void:
	for group in [[1, 100, 131, 107], [13, 74, 180, 34]]:
		var logic: XBattleLogic = _setup(group, 394)[1]
		for i in logic.enemies.size():  # 血量岔开，目标选择才有得比
			logic.enemies[i].hp = floorf(logic.enemies[i].mhp * (1.0 - 0.17 * i))
		for a in logic.actors:
			XSmartAI.choose(logic, a)  # 预热
			seed(7)
			var t0 := Time.get_ticks_usec()
			var cold := XSmartAI.choose(logic, a)
			var cold_ms := (Time.get_ticks_usec() - t0) / 1000.0
			var next_cold := randi()
			seed(7)
			var hits := XSmartAI.warm_hits
			_check("warm_starts_%d" % a.actor_id, XSmartAI.warm_begin(logic, a))
			var steps := 0
			var worst := 0.0
			while true:
				t0 = Time.get_ticks_usec()
				var more := XSmartAI.warm_step()
				worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
				steps += 1
				if not more:
					break
			t0 = Time.get_ticks_usec()
			var warm := XSmartAI.choose(logic, a)
			var last := (Time.get_ticks_usec() - t0) / 1000.0
			print("PERF %d cold=%.1f steps=%d worst_step=%.1f choose=%.1f" % [a.actor_id, cold_ms, steps, worst, last])
			_check("warm_used_%d" % a.actor_id, XSmartAI.warm_hits == hits + 1)
			_check("warm_same_%d" % a.actor_id, _brief(cold) == _brief(warm), [_brief(cold), _brief(warm)])
			_check("warm_no_rng_%d" % a.actor_id, randi() == next_cold)


func _warm_guards() -> void:
	var logic: XBattleLogic = _setup([1, 100, 131], 394)[1]
	var a := _actor(logic, 1)
	var b := _actor(logic, 100)
	var hits := XSmartAI.warm_hits
	XSmartAI.warm_begin(logic, a)
	while XSmartAI.warm_step():
		pass
	logic.enemies[0].hp = 1.0  # 算完之后有人写了：作废
	var r := XSmartAI.choose(logic, a)
	_check("stale_dropped", XSmartAI.warm_hits == hits and _brief(r) == _brief(XSmartAI.choose(logic, a)))
	XSmartAI.warm_begin(logic, a)
	XSmartAI.warm_step()
	b.tp = b.tp - 1.0
	_check("stale_stops_step", not XSmartAI.warm_step() and XSmartAI._warm.is_empty())
	XSmartAI.warm_begin(logic, a)
	while XSmartAI.warm_step():
		pass
	XSmartAI.choose(logic, b)
	_check("other_actor_dropped", XSmartAI.warm_hits == hits and XSmartAI._warm.is_empty())
	XSmartAI.WARM_FRAMES = false
	_check("rollback_off", not XSmartAI.warm_begin(logic, a) and not XSmartAI.warm_step())
	XSmartAI.WARM_FRAMES = true
	XSmartAI.o_tianqi_preview_damage = false
	_check("preview_off", not XSmartAI.warm_begin(logic, a))
	XSmartAI.o_tianqi_preview_damage = true
	var s := XState.new()
	XState.current = s
	_check("xiyou_off", not XTianqi.active(s) and not XSmartAI.warm_begin(logic, a))
	XState.current = logic.state


## 只借指令那一段：不搭界面，手动窗打开就记一笔
class Cmd extends XBattleScene:
	var manual := 0
	func _ready() -> void:
		set_process(false)
	func _process(_d: float) -> void:
		pass
	func _set_active(_b: XActor) -> void:
		pass
	func _command_for(_u: XActor):
		manual += 1
		return [null, null]


## T945：分帧等待时玩家关了自动、或战斗界面被撤走：不再替他选招，预先算的也放掉
func _warm_leave() -> void:
	for how in ["keep", "auto_off", "leave"]:
		var logic: XBattleLogic = _setup([1, 100, 131, 107], 394)[1]
		logic.auto = true
		var sc := Cmd.new()
		sc.logic = logic
		add_child(sc)
		var a := _actor(logic, 100)
		XSmartAI.warm_begin(logic, a)
		_check("warm_many_frames_" + how, XSmartAI.warm_step())  # 一帧算不完，下面才真的等到帧
		var hits := XSmartAI.warm_hits
		var box := []
		var go := func(): box.append(await sc._command(a))
		go.call()
		_check("warm_waits_" + how, box.is_empty() and not XSmartAI._warm.is_empty())
		if how == "auto_off":
			logic.auto = false
		elif how == "leave":
			remove_child(sc)
			_check("warm_leave_drops", XSmartAI._warm.is_empty())
		for i in 200:
			if not box.is_empty():
				break
			await get_tree().process_frame
		var r = box[0] if not box.is_empty() else null
		match how:
			"keep":
				_check("warm_keep_auto", r is Array and r[0] is Dictionary and sc.manual == 0 and XSmartAI.warm_hits == hits + 1, r)
			"auto_off":
				_check("warm_auto_off_manual", sc.manual == 1 and r is Array and r[0] == null and XSmartAI._warm.is_empty(), [sc.manual, r])
			"leave":
				_check("warm_leave_stops", r is String and r == "escaped" and sc.manual == 0, [sc.manual, r])
		sc.free()


func _speedups() -> void:
	var logic: XBattleLogic = _setup([1, 100, 131, 107], 394)[1]
	for i in logic.enemies.size():
		logic.enemies[i].hp = floorf(logic.enemies[i].mhp * (1.0 - 0.13 * i))
	for a in logic.actors:
		var on := _brief(XSmartAI.choose(logic, a))
		XDamage.RACE_SCAN_ONCE = false
		var race_off := _brief(XSmartAI.choose(logic, a))
		XDamage.RACE_SCAN_ONCE = true
		XEnemy.STILL_MEMO = false
		var still_off := _brief(XSmartAI.choose(logic, a))
		XEnemy.STILL_MEMO = true
		_check("race_scan_same_%d" % a.actor_id, on == race_off, [on, race_off])
		_check("still_memo_same_%d" % a.actor_id, on == still_off, [on, still_off])
