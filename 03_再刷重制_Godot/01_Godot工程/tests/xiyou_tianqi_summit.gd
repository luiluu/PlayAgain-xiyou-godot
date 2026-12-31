extends Node
## 天启篇 31～36 层重做专项（XTianqiSummit、summit.json）。
## 一、数据：数字避开 4、台词齐全、借的图和敌群在。
## 二、门：变量 20 到 33 照原版；34 起接管，34 层鸿钧（赢了 → 35、输了／不上回大厅），35 层本线影子（→ 36），36 层本线决战（记通关、「已清除异化」），
##    打完 36 层门上说「空了」；地图名换新层名、换色、回大厅复原。
## 三、洪荒通关奖励和 6213 挪到 36 层：天启篇默认取消（XTianqiTrim.NO_HONGHUANG）；开关关掉时开关 2483 开着才有，打过鸿钧给奖励，没打过照原版学 6213（天启篇默认不学）。
## 四、旧 34 层（158）：天启篇不随机遇敌、决战事件不跑。
## 五、再挑战（大厅 EV062）：打过的 34～36 层守层者能再打，不改进度；「别的事」照原事件。
## 六、鸿钧：鸿蒙老祖那只换名字、能力值乘 rate。
## 七、原版档、开关关掉、线没做好：一处都不动。
## 数字避开 4（Kyo 11-11）：用例里的层号、地图号照实写。

## 地图场景的替身：文字记下，选项依次取 answers（取完选最后一个），换图记下（连同当时的地图名），开战按 results 依次给结果
class FakeHost extends RefCounted:
	var answers: Array = []
	var asked: Array = []
	var said: Array = []
	var moves: Array = []
	var names: Array = []
	var battles: Array = []
	var results: Array = []
	func show_text(_f: String, _i: int, lines: Array) -> void:
		said.append_array(lines)
	func show_text_with_choices(_f: String, _i: int, lines: Array, options: Array, _cancel: int) -> int:
		said.append_array(lines)
		asked.append(options)
		return int(answers.pop_front()) if not answers.is_empty() else options.size() - 1
	func transfer(id: int, x: int, y: int, d: int, _fade := 0) -> void:
		moves.append([id, x, y, d])
		names.append(XTianqiSummit.map_name(XState.current, id, "原名"))
		XState.current.map_id = id
	func start_battle(troop: int, can_escape: bool, can_lose: bool, _random := false) -> int:
		battles.append({"troop": troop, "escape": can_escape, "lose": can_lose, "summit": XTianqiSummit.pending(),
			"knight": XTianqiHorsemen.pending(), "mode": XTianqiHorsemen._pending_mode, "tone": XState.current.screen.tone.duplicate()})
		XTianqiSummit._pending = ""
		XTianqiHorsemen._pending = ""
		XTianqiHorsemen._pending_mode = "body"
		return int(results.pop_front()) if not results.is_empty() else 0


const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _ids(tier: String) -> Array:
	return XTier.ids(tier).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


## 天启篇存档、5 个弱者、选了 line（战争线默认开场已打完）、变量 20 = floor
func _state(floor := 34, line := "war", opening := true) -> XState:
	var lineup := _ids(XTier.WEAK).slice(0, 5)
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	s.set_variable(20, floor)
	XState.current = s
	if line != "":
		s.flags.tianqi["line"] = line
	if opening and XTianqiLine.KEYS.has(line):
		XTianqiLine.progress(line, s)["stage"] = XTianqiLine.stage_done(line)
	return s


func _has(host: FakeHost, text: String) -> bool:
	return host.said.any(func(t): return str(t).contains(text))


func _run() -> void:
	kit = Kit.new("xiyou_tianqi_summit")
	seed(20261111)
	for _g in ["global.json", "global.ksv"]: DirAccess.remove_absolute(XSave.dir().path_join(_g))
	_data()
	await _door34()
	await _door35()
	await _door36()
	await _honghuang()
	_old158()
	await _rechallenge()
	_hongjun_battle()
	_level_cap()
	await _plain()
	DirAccess.remove_absolute(XGlobalVars.path())
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _data() -> void:
	XTianqiSummit.reload_table()
	var keys := ["door", "door_top", "arrive34", "arrive35", "arrive36", "ask", "hongjun_before", "hongjun_win", "hongjun_lost",
		"shadow_win", "lost", "not_ready", "honghuang_ask", "honghuang_done", "honghuang_skip", "rechallenge_head"]
	_check("scenes_all", keys.all(func(k): return not XTianqiSummit.scene(k).is_empty()), keys.filter(func(k): return XTianqiSummit.scene(k).is_empty()))
	_check("top_36", XTianqiSummit.top() == 36 and XTianqiSummit.from_floor() == 34)
	for n in [34, 35, 36]:
		var info := XTianqiSummit.floor_info(n)
		_check("floor_map_%d" % n, not XDB.map(int(info.map)).is_empty(), info)
	var t := XDB.rec("Troops", int(XTianqiSummit.data().hongjun.troop))
	_check("hongjun_troop", t.get("members", []).any(func(m): return int(m.enemyId) == int(XTianqiSummit.data().hongjun.enemy)), t)
	_check("shell_troop", not XDB.rec("Troops", int(XTianqiSummit.data().shell_troop)).is_empty())


func _door34() -> void:
	# 33 层照原版的门
	var s := _state(33)
	_check("door33_original", not XTianqiSummit.intercepts(s, 4, 36))
	s.set_variable(20, 34)
	_check("door34_intercept", XTianqiSummit.intercepts(s, 4, 36) and not XTianqiSummit.intercepts(s, 4, 35))
	# 门上「离开」：不动
	var host := FakeHost.new()
	host.answers = [1]
	_check("door_leave", await XTianqiSummit.run_event(host, s, 4, 36) and host.moves.is_empty() and host.battles.is_empty())
	_check("door_prompt", _has(host, "当前层数：34"), host.said)
	# 进图不上：回大厅
	host = FakeHost.new()
	host.answers = [0, 1]
	await XTianqiSummit.run_door(host, s)
	_check("floor34_back", host.battles.is_empty() and host.moves.map(func(m): return int(m[0])) == [158, 4] and int(s.variable(20)) == 34, host.moves)
	_check("floor34_name", host.names[0] == "34 层 太清天" and host.names[1] == "原名", host.names)
	_check("floor34_said", _has(host, "太清天"))
	# 输了：层数不变、回大厅
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [2]
	await XTianqiSummit.run_door(host, s)
	_check("hongjun_battle", host.battles.size() == 1 and host.battles[0].troop == 469 and host.battles[0].summit == "hongjun" and host.battles[0].lose
		and not host.battles[0].escape, host.battles)
	_check("hongjun_tone", host.battles[0].tone == XTianqiSummit.floor_info(34).tone.map(func(x): return float(x)), host.battles[0].tone)
	_check("hongjun_lost", int(s.variable(20)) == 34 and not XTianqiSummit.hongjun_beaten(s) and _has(host, "想清楚了再来") and host.moves[-1][0] == 4)
	_check("tone_reset", s.screen.tone == [0.0, 0.0, 0.0, 0.0], s.screen.tone)
	# 赢了：→ 35
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [0]
	await XTianqiSummit.run_door(host, s)
	_check("hongjun_win", int(s.variable(20)) == 35 and XTianqiSummit.hongjun_beaten(s) and _has(host, "第 34 层") and host.moves[-1][0] == 4)
	XState.current = s
	var back := kit.roundtrip()
	XState.current = s
	_check("progress_saved", XTianqiSummit.hongjun_beaten(back))
	# 别的线还没做好（四条线都接上了，借关掉死亡线来模拟）：34 层鸿钧照样打
	XTianqiDeathLine.ENABLED = false
	var f := _state(34, "death")
	host = FakeHost.new()
	host.answers = [0, 0]
	await XTianqiSummit.run_door(host, f)
	_check("death_hongjun", host.battles.size() == 1 and host.battles[0].summit == "hongjun" and int(f.variable(20)) == 35)
	XTianqiDeathLine.ENABLED = true


func _door35() -> void:
	var s := _state(35)
	var host := FakeHost.new()
	host.answers = [0, 0]
	host.results = [0]
	await XTianqiSummit.run_door(host, s)
	_check("shadow_battle", host.battles.size() == 1 and host.battles[0].knight == "war" and host.battles[0].mode == "shadow" and host.battles[0].troop == 30, host.battles)
	_check("shadow_map", host.moves.map(func(m): return int(m[0])) == [157, 4] and host.names[0] == "35 层 玉清天", [host.moves, host.names])
	_check("shadow_win", int(s.variable(20)) == 36 and _has(host, "裂缝还在") and _has(host, "第 35 层"))
	_check("shadow_level_81", s.max_level() == 81 and _has(host, "等级上限开放至：81"), [s.max_level(), host.said])
	# 输了：不变
	var s2 := _state(35)
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [2]
	await XTianqiSummit.run_door(host, s2)
	_check("shadow_lost", int(s2.variable(20)) == 35 and _has(host, "还能再来"))
	# 线还没做好（借关掉死亡线来模拟）：说一句、不打、不变
	XTianqiDeathLine.ENABLED = false
	var f := _state(35, "death")
	host = FakeHost.new()
	host.answers = [0, 0]
	_check("death_unready_shadow", await XTianqiSummit.run_floor(host, f, 35) == -1 and host.battles.is_empty() and _has(host, "暂未开放") and int(f.variable(20)) == 35)
	XTianqiDeathLine.ENABLED = true
	# 饥荒线（cc 饥荒线车道接上）：35 层打本线影子、36 层打本线骑士
	var fm := _state(35, "famine")
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [0]
	_check("famine_shadow", await XTianqiSummit.run_floor(host, fm, 35) == 0 and host.battles.size() == 1 and host.battles[0].knight == "famine"
		and host.battles[0].mode == "shadow" and int(fm.variable(20)) == 36, host.battles)
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [0]
	_check("famine_final", await XTianqiSummit.run_floor(host, fm, 36) == 0 and host.battles.size() == 1 and host.battles[0].knight == "famine"
		and host.battles[0].mode == "body" and bool(XTianqiFamineLine.progress(fm).get("cleared", false)), host.battles)
	# 瘟疫线（cc 瘟疫线车道接上）：35 层打本线影子、36 层打本线骑士
	var pl := _state(35, "plague")
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [0]
	_check("plague_shadow", await XTianqiSummit.run_floor(host, pl, 35) == 0 and host.battles.size() == 1 and host.battles[0].knight == "plague"
		and host.battles[0].mode == "shadow" and int(pl.variable(20)) == 36, host.battles)
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [0]
	_check("plague_final", await XTianqiSummit.run_floor(host, pl, 36) == 0 and host.battles.size() == 1 and host.battles[0].knight == "plague"
		and host.battles[0].mode == "body" and bool(XTianqiPlagueLine.progress(pl).get("cleared", false)), host.battles)
	# 死亡线（cc 死亡线车道接上）：35 层打本线影子、36 层打本线骑士
	var dt := _state(35, "death")
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [0]
	_check("death_shadow", await XTianqiSummit.run_floor(host, dt, 35) == 0 and host.battles.size() == 1 and host.battles[0].knight == "death"
		and host.battles[0].mode == "shadow" and int(dt.variable(20)) == 36 and _has(host, "骨白色"), host.battles)
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [0]
	_check("death_final", await XTianqiSummit.run_floor(host, dt, 36) == 0 and host.battles.size() == 1 and host.battles[0].knight == "death"
		and host.battles[0].mode == "body" and bool(XTianqiDeathLine.progress(dt).get("cleared", false)) and _has(host, "我是来改的"), host.battles)
	# 战争线开场没打完（不该到这里，保险）：不打
	var w := _state(35, "war", false)
	host = FakeHost.new()
	host.answers = [0, 0]
	_check("war_not_open", await XTianqiSummit.run_floor(host, w, 35) == -1 and host.battles.is_empty())


func _door36() -> void:
	var s := _state(36)
	var host := FakeHost.new()
	host.answers = [0, 0]
	host.results = [2]
	await XTianqiSummit.run_door(host, s)
	_check("final_lost", host.battles.size() == 1 and host.battles[0].knight == "war" and host.battles[0].mode == "body" and not XTianqiSummit.top_cleared(s))
	host = FakeHost.new()
	host.answers = [0, 0]
	host.results = [0]
	await XTianqiSummit.run_door(host, s)
	_check("final_map", host.moves.map(func(m): return int(m[0])) == [158, 4] and host.names[0] == "36 层 天外天", [host.moves, host.names])
	_check("final_win", XTianqiSummit.top_cleared(s) and bool(XTianqiWarLine.progress(s).cleared) and bool(s.flags.tianqi.reincarnate)
		and int(s.variable(20)) == 36 and _has(host, "彼岸未允"))
	# 打完：门上说空了，不再进
	host = FakeHost.new()
	await XTianqiSummit.run_door(host, s)
	_check("door_top", host.moves.is_empty() and host.battles.is_empty() and _has(host, "空了"))
	# 变量 20 超过 36（旧档等）也按 36 算
	var s2 := _state(37)
	host = FakeHost.new()
	host.answers = [1]
	await XTianqiSummit.run_door(host, s2)
	_check("door_cap_36", _has(host, "当前层数：36"), host.said)


func _honghuang() -> void:
	# 天启篇默认取消洪荒通关奖励（XTianqiTrim.NO_HONGHUANG，O-410）：开关 2483 开着、打过鸿钧也不问不给
	var s0 := _state(36)
	XTianqiSummit.progress(s0)["hongjun"] = true
	s0.set_switch(2483, true)
	var host0 := FakeHost.new()
	host0.answers = [0, 0, 0]
	await XTianqiSummit.run_door(host0, s0)
	_check("honghuang_cancelled", int(s0.variable(1476)) == 0 and not _has(host0, "完美通关") and not XTianqiSummit.progress(s0).get("honghuang", false), host0.said)
	# 下面是开关关掉（回到改之前）的行为
	XTianqiTrim.NO_HONGHUANG = false
	# 开关 2483 没开：没有奖励
	var s := _state(36)
	XTianqiSummit.progress(s)["hongjun"] = true
	var host := FakeHost.new()
	host.answers = [0, 0]
	await XTianqiSummit.run_door(host, s)
	_check("honghuang_off", int(s.variable(1476)) == 0 and not _has(host, "完美通关"))
	# 开着、打过鸿钧：问存档，答「是」给奖励
	var s2 := _state(36)
	XTianqiSummit.progress(s2)["hongjun"] = true
	s2.set_switch(2483, true)
	host = FakeHost.new()
	host.answers = [0, 0, 0]
	await XTianqiSummit.run_door(host, s2)
	_check("honghuang_done", int(s2.variable(1476)) == 1 and _has(host, "完美通关") and bool(XTianqiSummit.progress(s2).honghuang), host.said)
	# T903：启封的跨存档变量记在自己那份里，西游那份不许动
	_check("honghuang_global", float(XGlobalVars.stored(true).variables.get(1476, 0)) == 1.0 and not XGlobalVars.stored(false).variables.has(1476), [XGlobalVars.stored(true), XGlobalVars.stored(false)])
	# 开着、没打过鸿钧：天启篇默认不学 6213；开关关掉照原版学
	var s3 := _state(36)
	s3.set_switch(2483, true)
	host = FakeHost.new()
	host.answers = [0, 0]
	await XTianqiSummit.run_door(host, s3)
	_check("gaze_skip", _has(host, "越阶而上") and not _has(host, "该打") and not _has(host, "天道") and s3.members().all(func(a): return not a.native_skill_ids().has(6213)))
	var s4 := _state(36)
	s4.set_switch(2483, true)
	XTianqi.NO_HEAVEN_GAZE = false
	XTianqiOldSkills.ENABLED = false  # T862：6213 在学技能那一步也拦着，两个开关都关才回到原版
	host = FakeHost.new()
	host.answers = [0, 0]
	await XTianqiSummit.run_door(host, s4)
	XTianqi.NO_HEAVEN_GAZE = true
	XTianqiOldSkills.ENABLED = true
	_check("gaze_learn", s4.members().all(func(a): return a.native_skill_ids().has(6213)))
	XTianqiTrim.NO_HONGHUANG = true


func _old158() -> void:
	var s := _state(34)
	_check("no_encounter_158", XTianqiSummit.no_encounter(s, 158) and not XTianqiSummit.no_encounter(s, 157))
	_check("relic_blocked", XTianqiSummit.intercepts(s, 158, 1) and not XTianqiSummit.intercepts(s, 158, 2))
	_check("name_other_map", XTianqiSummit.map_name(s, 158, "决战：天外天") == "决战：天外天")


func _rechallenge() -> void:
	var s := _state(34)
	_check("rechallenge_none", not XTianqiSummit.intercepts(s, 4, 62) and XTianqiSummit.rechallenge_options(s).is_empty())
	XTianqiSummit.progress(s)["hongjun"] = true
	s.set_variable(20, 35)
	_check("rechallenge_34", XTianqiSummit.intercepts(s, 4, 62) and XTianqiSummit.rechallenge_options(s) == [34])
	var host := FakeHost.new()
	host.answers = [0]
	_check("rechallenge_fight", await XTianqiSummit.run_event(host, s, 4, 62) and host.battles.size() == 1 and host.battles[0].summit == "hongjun"
		and int(s.variable(20)) == 35 and host.moves.is_empty(), host.battles)
	host = FakeHost.new()
	host.answers = [0]
	await XTianqiTrim.run_laoda(host, s)  # 天启篇牢妲（O-405）：第一项是打过的 34 层
	_check("laoda_rechallenge", host.battles.size() == 1 and host.battles[0].summit == "hongjun" and not str(host.asked).contains("debuff"), host.asked)
	host = FakeHost.new()
	host.answers = [1]
	_check("rechallenge_other", not await XTianqiSummit.run_event(host, s, 4, 62) and host.battles.is_empty())
	host = FakeHost.new()
	host.answers = [2]
	_check("rechallenge_leave", await XTianqiSummit.run_event(host, s, 4, 62) and host.battles.is_empty())
	s.set_variable(20, 36)
	XTianqiSummit.progress(s)["cleared"] = true
	_check("rechallenge_all", XTianqiSummit.rechallenge_options(s) == [34, 35, 36])
	host = FakeHost.new()
	host.answers = [2]
	await XTianqiSummit.run_rechallenge(host, s)
	_check("rechallenge_knight", host.battles.size() == 1 and host.battles[0].knight == "war" and host.battles[0].mode == "body"
		and host.asked[0].any(func(o): return str(o).contains("战争骑士")), [host.battles, host.asked])
	host = FakeHost.new()
	host.answers = [1]
	await XTianqiSummit.run_rechallenge(host, s)
	_check("rechallenge_shadow", host.battles.size() == 1 and host.battles[0].mode == "shadow" and int(s.variable(20)) == 36)


func _hongjun_battle() -> void:
	XTianqiSegAlien.ENABLED = false  # 只比鸿钧换能力值；按段异化（34 层守层者终焉、种类随机）另有专项 xiyou_tianqi_seg_alien
	XGuardianRework.HP = false  # 只比 rate；守层者按层重标血量（O-402）另有专项 xiyou_fabao_rework
	var s := _state(34)
	var plain := XBattleLogic.new()
	plain.setup(469, s)
	var p0: XEnemy = plain.enemies.filter(func(e): return int(e.enemy_id) == 537)[0]
	_check("prepare_hongjun", XTianqiSummit.prepare_hongjun(s))
	var lg := XBattleLogic.new()
	lg.setup(469, s)
	var e: XEnemy = lg.enemies.filter(func(x): return int(x.enemy_id) == 537)[0]
	_check("hongjun_name", e.display_name().contains("鸿钧") and not e.display_name().contains("鸿蒙") and p0.display_name().contains("鸿蒙老祖"),
		[e.display_name(), p0.display_name()])
	_check("hongjun_hp", is_equal_approx(e.mhp / p0.mhp, 2.0) and is_equal_approx(e.hp, e.mhp), [e.mhp, p0.mhp])
	# T996：两只各有各的附伤折攻系数，先除掉再比 1.5 倍（系数对不对由 xiyou_t996_opening_fold 看）
	var fa := float(e.atk) / XTianqiOpeningFold.param_mult(e, 2)
	var fb := float(p0.atk) / XTianqiOpeningFold.param_mult(p0, 2)
	_check("hongjun_atk", absf(fa / fb - 1.5) < 0.0001, [e.atk, p0.atk, fa, fb])
	_check("hongjun_no_borrowed_drops", e.data().dropItems.is_empty() and not p0.data().dropItems.is_empty())
	_check("hongjun_pending_used", XTianqiSummit.pending() == "")
	XGuardianRework.HP = true
	plain.end_battle(0)
	lg.end_battle(0)
	XTianqiSegAlien.ENABLED = true


func _level_cap() -> void:
	# 30 层 75、33 层 80、35 层后 81；29 层及以下照原版
	var s := _state(31, "")
	_check("cap_after30", XTianqiSummit.clamp_max_level(s, 80) == 75 and XTianqiSummit.clamp_max_level(s, 75) == 75 and XTianqiSummit.clamp_max_level(s, 38) == 38)
	s.set_variable(20, 32)
	_check("cap_after31", XTianqiSummit.clamp_max_level(s, 81) == 75)
	s.set_variable(20, 34)
	_check("cap_after33", XTianqiSummit.clamp_max_level(s, 99) == 80, XTianqiSummit.clamp_max_level(s, 99))
	s.set_variable(20, 35)
	_check("cap_after34", XTianqiSummit.level_cap(s) == 80)
	s.set_variable(20, 36)
	_check("cap_after35", XTianqiSummit.clamp_max_level(s, 99) == 81)
	# 走插件指令那条路（33 层鸿蒙老祖事件里的 maxlevel equal 99）
	s.set_variable(20, 34)
	var interp := MVInterpreter.new(null, 157, 1, [])
	interp._plugin_command("maxlevel equal 99")
	_check("cap_plugin", s.max_level() == 80, s.max_level())
	var p := XState.new_game_blank()
	XState.current = p
	_check("cap_plain", XTianqiSummit.clamp_max_level(p, 99) == 99)
	XTianqiSummit.ENABLED = false
	_check("cap_switch_off", XTianqiSummit.clamp_max_level(s, 99) == 99)
	XTianqiSummit.ENABLED = true


func _plain() -> void:
	# 原版档：门照原版、158 照旧遇敌、事件照跑、鸿钧不换
	var lineup := _ids(XTier.WEAK).slice(0, 5)
	var p := XState.new_game_blank()
	for id in lineup:
		p.add_actor(int(id))
	p.set_variable(20, 34)
	XState.current = p
	_check("plain_door", not XTianqiSummit.intercepts(p, 4, 36) and not XTianqiSummit.intercepts(p, 158, 1) and not XTianqiSummit.intercepts(p, 4, 62))
	_check("plain_encounter", not XTianqiSummit.no_encounter(p, 158))
	_check("plain_name", XTianqiSummit.map_name(p, 158, "决战：天外天") == "决战：天外天")
	_check("plain_no_prepare", not XTianqiSummit.prepare_hongjun(p))
	# 天启篇没选线：不接（门由选线的门锁挡）
	var n := _state(34, "")
	_check("no_line", not XTianqiSummit.intercepts(n, 4, 36) and not XTianqiSummit.no_encounter(n, 158))
	# 开关关掉：回到原版
	var s := _state(34)
	XTianqiSummit.ENABLED = false
	_check("switch_off", not XTianqiSummit.intercepts(s, 4, 36) and not XTianqiSummit.intercepts(s, 158, 1) and not XTianqiSummit.no_encounter(s, 158)
		and not XTianqiSummit.prepare_hongjun(s))
	XTianqiSummit.ENABLED = true
	# 发行构建（天启篇没开放）：不接
	_check("release_closed", not XTianqi.RELEASE_OPEN)
