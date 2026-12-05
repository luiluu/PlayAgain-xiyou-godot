extends Node
## 批量抽奖（installCasinoBatchRuntime，XCasinoBatch／XCasinoDialog）对原版参照 tests/fixtures/casino_batch_oracle.json
## （mv_oracle/casino_batch_probe.cjs，12 例，Math.random 固定 0.5）：真地图 Map004，地图解释器（事件 60）跑大厅 EV60 那句
## CodexCasino.open 脚本，在数量框里填数／MAX／取消、开始抽取，抽取中按例关赌场或点停止。
## 比：开没开、数量框文字（标签、预览、MAX 后）、抽取结果（次数、积分、券、停止原因、前 20 抽样本）、结果消息、提示静音、
## 抽后的变量与全员技能。O-132（一抽没跑就结束要说明）：先关掉开关对原版，再开着看「未开始」消息。
var checks := 0
var failures: Array = []
var map: XMapScene
var scripts := {}


func check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		if failures.size() <= 20:
			print("FAIL ", tag, " ", JSON.stringify(detail).left(1500))


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	XSave.dir_override = "user://test_xiyou_casino_batch"
	XConfig.path_override = XSave.dir().path_join("options.json")
	XConfig.whisper_mark("rift1")   # 新源大厅首次进入的漩涡过场（Map4 EV76，自动执行、223 改色调等待）当作播过：本测不测过场；不记的话过场挂在色调等待上，地图释放后接着跑，退出时报 3 条 SCRIPT ERROR（过场本身见 xiyou_opening_branches）
	XConfig.whisper_mark("rift2")   # 漩涡二阶段过场（XRift，Map4 EV203：rift1 看过就播）同样占住大厅，一并记成看过
	XConfig.whisper_mark("rift3")   # 漩涡三阶段过场（XRift，Map4 EV205：rift2 看过后下一次进大厅就播）同样占住大厅，一并记成看过
	XConfig.whisper_mark("rift4")   # 漩涡四阶段过场（XRift，Map4 EV208：rift3 看过后下一次进大厅就播，T708）同样占住大厅，一并记成看过
	XPetCapture.clock = func(): return {"day": 1, "hour": 12, "minute": 15}
	XMessageBox.auto = true
	MVEventCore.fixed_random = 0.5
	# 对原版参照：抽奖范围照原版（O-389 期望不为正由 tests/xiyou_fabao_rework 单独核）；随机流在固定随机时本来就不走
	XLotteryRework.EV_NOT_POSITIVE = false
	XCasinoBatch.frame_budget_ms = 1000000  # 参照一帧跑满 4 抽（停止那例靠它）
	var f: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/casino_batch_oracle.json"))
	check("source", f.sourceIdentity.runtimeInputs == XDB.load_json("manifest.json").runtimeInputs)
	check("complete", f.cases.size() == 13)
	find_scripts()
	rules()
	for c in f.cases:
		check(c.id + ".native", c.errors.is_empty(), c.errors)
		XCasinoBatch.notify_unstarted = false
		MVEventCore.fixed_random = float(c.setup.get("random", 0.5))  # 用例带 random 时照参照固定（single.high 0.99，沙僧二审 S2-1-02）
		await run_case(c, c.observed)
		MVEventCore.fixed_random = 0.5
		if c.id == "single.below":
			XCasinoBatch.notify_unstarted = true
			var fixed: Dictionary = c.observed.duplicate(true)
			fixed.messages = ["自定义单抽未开始：肝帝积分低于原单抽门槛\n积分 -30001；剩余券 5"]
			await run_case(c, fixed, ".o-unstarted")
	XLotteryRework.EV_NOT_POSITIVE = true  # T494：西游档不套用非正期望（回原版范围），但保留存档随机流
	await random_draws()
	await custom_draw_parity("single", 25)
	await custom_draw_parity("twenty", 15)
	abyss_stage2()
	XCasinoBatch.notify_unstarted = true
	XCasinoBatch.frame_budget_ms = 8
	MVEventCore.fixed_random = -1.0
	finish()


## 大厅 EV60 三页的那句脚本（单抽两页相同、20 连一页）
func find_scripts() -> void:
	var ev = null
	for e in XDB.map(4).get("events", []):
		if e is Dictionary and int(e.get("id", 0)) == 60:
			ev = e
	check("ev60", ev != null)
	if ev == null:
		return
	for i in ev.pages.size():
		for cmd in ev.pages[i].list:
			if int(cmd.code) == 355 and str(cmd.parameters[0]).contains("CodexCasino.open"):
				scripts[i] = str(cmd.parameters[0])
	check("ev60.scripts", scripts.size() == 3 and scripts[0] == scripts[1] and scripts[2].contains("\"twenty\""), scripts)


## 纯规则：最大次数、解释器批量模式（文字跳过、选项第 0 项、最外层跳 212／230、子游标继承）
func rules() -> void:
	var s := XState.new_game_blank()
	s.gain_item(XCasinoBatch.TICKET, 45)
	check("rule.max", XCasinoBatch.maximum(s, "single") == 45 and XCasinoBatch.maximum(s, "twenty") == 2 and XCasinoBatch.maximum(s, "x") == 0)
	var core := MVEventCore.new()
	core.list = [{"code": 101, "indent": 0, "parameters": ["", 0, 0, 2, ""]}, {"code": 401, "indent": 0, "parameters": ["a"]},
		{"code": 102, "indent": 5, "parameters": [["赢下所有", "一无所有"], 1, 0, 2, 0]}, {"code": 402, "indent": 5, "parameters": [0, "赢下所有"]},
		{"code": 122, "indent": 6, "parameters": [1197, 1197, 0, 0, 7]}, {"code": 0, "indent": 6, "parameters": []},
		{"code": 402, "indent": 5, "parameters": [1, "一无所有"]}, {"code": 122, "indent": 6, "parameters": [1197, 1197, 0, 0, 9]},
		{"code": 0, "indent": 6, "parameters": []}, {"code": 404, "indent": 5, "parameters": []},
		{"code": 230, "indent": 0, "parameters": [60]}, {"code": 0, "indent": 0, "parameters": []}]
	core.casino_draw = {"second": false}
	core.casino_root = true
	var r := core.advance()
	check("rule.batch-runs-through", r.kind == "done" and s.variable(1197) == 7 and core.casino_draw.second and core.skipped.is_empty(), [r, s.variable(1197), core.skipped])
	var child := MVEventCore.new()
	child.list = [{"code": 230, "indent": 0, "parameters": [60]}, {"code": 0, "indent": 0, "parameters": []}]
	child.casino_draw = {"second": false}
	check("rule.child-waits", child.advance().kind == "done" and child.skipped.size() == 1, child.skipped)
	var plain := MVEventCore.new()
	plain.list = core.list
	check("rule.plain-asks", plain.advance().kind == "message")
	var list := XCasinoBatch.native_list(1432)
	var ce: Array = XDB.rec("CommonEvents", 1432).list
	check("rule.native-list", list.size() == ce.size() and int(list[0].code) == int(ce[0].code) and str(list[65].parameters[0]) == "if(actor)actor.learnSkill(8101);", list[65])


func new_state(spec: Dictionary) -> XState:
	var s := XState.new_game_blank()
	s.party.clear()
	for id in [1, 8, 9, 10]:
		s.add_actor(id)
	s.map_id = 4
	s.x = 14
	s.y = 23
	s.direction = 8
	var segment := XGuide.segment_of(XZhenqi.progress_floor(s))
	if not segment.is_empty():
		XGuide.seen(s, "seg:" + str(segment.key), true)
	return s


func open_map() -> bool:
	map = XMapScene.new()
	add_child(map)
	for i in 600:
		if map.player != null and map.map_id == 4 and not map.busy:
			break
		await frames(1)
	await frames(2)
	return map.player != null and not map.busy


## JSON 读进来的数字都是 float：整数值换成 int 再比
static func norm(v):
	if v is float and v == floorf(v):
		return int(v)
	if v is Dictionary:
		var out := {}
		for k in v:
			out[str(k)] = norm(v[k])
		return out
	if v is Array:
		return v.map(func(x): return norm(x))
	return v


func run_case(c: Dictionary, want: Dictionary, tag := "") -> void:
	var spec: Dictionary = c.setup
	var id: String = c.id + tag
	var s := new_state(spec)
	check(id + ".map", await open_map())
	s.set_switch(XCasinoBatch.SWITCH_OPEN, true)
	s.set_variable(XCasinoBatch.VAR_POINTS, float(spec.points))
	if int(spec.tickets) > 0:
		s.gain_item(XCasinoBatch.TICKET, int(spec.tickets))
	if spec.get("proofBefore", false):
		s.actor(1).learn_skill(XCasinoBatch.PROOF_SKILL)
	if spec.has("map"):
		s.map_id = int(spec.map)  # 原版 $gameMap.mapId()；地图画面还是大厅
	var mode: String = spec.mode
	var before := {"points": int(s.variable(XCasinoBatch.VAR_POINTS)), "tickets": s.item_count(XCasinoBatch.TICKET), "max": XCasinoBatch.maximum(s, mode)}
	check(id + ".before", before == norm(want.before), [before, want.before])
	XCasinoBatch.last_result = {}
	XMessageBox.transcript.clear()
	map.toasts.clear()
	var parent := MVInterpreter.new(map, 4, 60, [{"code": 355, "indent": 0, "parameters": [scripts.get(2 if mode == "twenty" else 0, "")]},
		{"code": 0, "indent": 0, "parameters": []}])
	var done := [false]
	parent.finished.connect(func(): done[0] = true)
	parent.run()
	var dialog: XCasinoDialog
	for i in 30:
		var found := map.ui.get_children().filter(func(n): return n is XCasinoDialog and not n.is_queued_for_deletion())
		if not found.is_empty() or done[0]:
			dialog = found[0] if not found.is_empty() else null
			break
		await frames(1)
	var opened := dialog != null
	check(id + ".opened", opened == bool(want.opened), [opened, want.opened])
	var begun = null
	if opened:
		await frames(1)
		var d: Dictionary = want.dialog
		check(id + ".dialog.title", dialog.title.text == d.title, [dialog.title.text, d.title])
		check(id + ".dialog.desc", dialog.desc.text == d.desc, [dialog.desc.text, d.desc])
		check(id + ".dialog.label", dialog.label.text == d.label, [dialog.label.text, d.label])
		check(id + ".dialog.status", dialog.status.text == d.status, [dialog.status.text, d.status])
		check(id + ".dialog.focus", dialog.input.has_focus())
		if spec.count is float and int(spec.count) == 0:
			dialog.cancel_button.pressed.emit()
		else:
			if str(spec.count) == "max":
				dialog.max_button.pressed.emit()
				check(id + ".dialog.max", dialog.input.text == d.afterMax.value and dialog.status.text == d.afterMax.status, [dialog.input.text, dialog.status.text, d.afterMax])
			else:
				dialog.input.text = str(int(spec.count))
				dialog.input.text_changed.emit(dialog.input.text)
				check(id + ".dialog.preview", dialog.status.text == d.preview, [dialog.status.text, d.preview])
			dialog.ok_button.pressed.emit()
			begun = XCasinoBatch.session.get("state")
			check(id + ".dialog.drawing", not dialog.ok_button.visible and not dialog.input.editable and dialog.max_button.disabled and dialog.cancel_button.text == "停止后续抽取")
			for i in 5000:
				if not XCasinoBatch.is_open():
					break
				await frames(1)
				var se := XCasinoBatch.session
				if se.is_empty():
					break
				if spec.has("closeAfter") and int(se.used) >= int(spec.closeAfter):
					s.set_switch(XCasinoBatch.SWITCH_OPEN, false)
				if spec.has("stopAfter") and int(se.used) >= int(spec.stopAfter) and not se.stop:
					dialog.cancel_button.pressed.emit()
					check(id + ".dialog.stopping", dialog.cancel_button.text == d.stopping and dialog.cancel_button.disabled, dialog.cancel_button.text)
	check(id + ".begun", begun == want.begun, [begun, want.begun])
	for i in 120:
		if done[0]:
			break
		await frames(1)
	check(id + ".finished", done[0] and not XCasinoBatch.is_open() and map.ui.get_children().all(func(n): return not n is XCasinoDialog or n.is_queued_for_deletion()))
	if want.result != null:
		check(id + ".result", norm(XCasinoBatch.last_result) == norm(want.result), [XCasinoBatch.last_result, want.result])
	else:
		check(id + ".no-result", XCasinoBatch.last_result.is_empty(), XCasinoBatch.last_result)
	check(id + ".messages", XMessageBox.transcript == Array(want.messages), [XMessageBox.transcript, want.messages])
	check(id + ".toasts", map.toasts.is_empty() == Array(want.toasts).is_empty(), map.toasts)
	var a: Dictionary = want.after
	var after := {"points": int(s.variable(XCasinoBatch.VAR_POINTS)), "tickets": s.item_count(XCasinoBatch.TICKET),
		"v1197": int(s.variable(1197)), "v1196": int(s.variable(1196))}
	check(id + ".after", after == norm({"points": a.points, "tickets": a.tickets, "v1197": a.v1197, "v1196": a.v1196}), [after, a])
	var actors: Array = s.party.map(func(aid): return {"id": int(aid), "proof": s.actor(int(aid)).skill_ids.has(8101),
		"loss": s.actor(int(aid)).skill_ids.has(8102), "gift": s.actor(int(aid)).skill_ids.has(8091)})
	check(id + ".actors", actors == norm(a.actors), [actors, a.actors])
	check(id + ".skipped", parent.skipped.is_empty(), parent.skipped)
	await close_map()


## 不固定成 0.5 的抽法（参照没有）：二阶段、欧皇与结果消息一致，欧皇的全员都学会
func random_draws() -> void:
	MVEventCore.fixed_random = -1.0
	var s := new_state({})
	check("random.map", await open_map())
	s.set_switch(XCasinoBatch.SWITCH_OPEN, true)
	s.gain_item(XCasinoBatch.TICKET, 60)
	XCasinoBatch.last_result = {}
	XMessageBox.transcript.clear()
	var parent := MVInterpreter.new(map, 4, 60, [{"code": 355, "indent": 0, "parameters": [scripts.get(0, "")]}, {"code": 0, "indent": 0, "parameters": []}])
	var done := [false]
	parent.finished.connect(func(): done[0] = true)
	parent.run()
	await frames(2)
	var dialog: XCasinoDialog = map.ui.get_children().filter(func(n): return n is XCasinoDialog)[0]
	dialog.max_button.pressed.emit()
	dialog.ok_button.pressed.emit()
	for i in 600:
		if done[0]:
			break
		await frames(1)
	var r := XCasinoBatch.last_result
	var proof_now: bool = s.party.all(func(aid): return s.actor(int(aid)).skill_ids.has(8101))
	check("random.done", done[0] and int(r.get("used", 0)) > 0, r)
	check("random.counts", int(r.second) <= int(r.used) and int(r.proof) <= int(r.second) and r.newProof == (int(r.proof) > 0) and proof_now == (int(r.proof) > 0), r)
	check("random.tickets", int(r.ticketsUsed) == int(r.used) and int(r.remaining) == 60 - int(r.used) and s.item_count(XCasinoBatch.TICKET) == int(r.remaining), r)
	check("random.message", XMessageBox.transcript.size() == 1 and str(XMessageBox.transcript[0]).begins_with("自定义单抽%s：%d/%d抽" % ["完成", int(r.used), int(r.requested)]), XMessageBox.transcript)
	check("random.skipped", parent.skipped.is_empty(), parent.skipped)
	print("random draws: used %d, second %d, proof %d, %s" % [int(r.used), int(r.second), int(r.proof), str(r.reason)])
	await close_map()


## T494：真地图 Map004 EV60 数量框自定义抽（single／twenty）核对：
## ① 西游档下 ev_active=false（走原版期望范围）；
## ② 与手动逐抽（原生 CE 1432／1431，选「赢下所有」）逐抽积分、二阶段次数、lotteryRandom 进度完全一致；
## ③ 读档重抽（同一起点存档）通过数量框再跑一次结果逐项相同（保留防 SL）。
func custom_draw_parity(mode: String, count: int) -> void:
	MVEventCore.fixed_random = -1.0
	var tag := "custom_" + mode
	var ce_id := 1431 if mode == "twenty" else 1432
	var cost := 20 if mode == "twenty" else 1
	var base := new_state({})
	base.set_switch(XCasinoBatch.SWITCH_OPEN, true)
	base.set_variable(XCasinoBatch.VAR_POINTS, 500000)
	base.gain_item(XCasinoBatch.TICKET, count * cost)
	XLotteryRework.stream(base)
	var snap: Dictionary = JSON.parse_string(JSON.stringify(base.to_dict()))
	check(tag + ".ev_orig", not XLotteryRework.ev_active(base))

	# 1. 真 XMapScene + Map004 EV60 + XCasinoDialog 数量框跑自定义抽
	var run_dialog := func() -> Dictionary:
		var s := XState.from_dict(snap)
		XState._become_current(s)
		var ok := await open_map()
		check(tag + ".map", ok)
		XCasinoBatch.last_result = {}
		XMessageBox.transcript.clear()
		var parent := MVInterpreter.new(map, 4, 60, [{"code": 355, "indent": 0, "parameters": [scripts.get(2 if mode == "twenty" else 0, "")]}, {"code": 0, "indent": 0, "parameters": []}])
		var done := [false]
		parent.finished.connect(func(): done[0] = true)
		parent.run()
		await frames(2)
		var dialog: XCasinoDialog = map.ui.get_children().filter(func(n): return n is XCasinoDialog)[0]
		dialog.input.text = str(count)
		dialog.input.text_changed.emit(dialog.input.text)
		dialog.ok_button.pressed.emit()
		for i in 600:
			if done[0]:
				break
			await frames(1)
		var out := {
			"done": done[0],
			"result": XCasinoBatch.last_result.duplicate(true),
			"points": int(s.variable(XCasinoBatch.VAR_POINTS)),
			"tickets": s.item_count(XCasinoBatch.TICKET),
			"lottery": s.lottery_random.duplicate(true),
			"skipped": parent.skipped.duplicate(),
		}
		await close_map()
		return out

	var r1: Dictionary = await run_dialog.call()
	# 2. 读回同一起点存档，再通过数量框跑一次（防 SL 必须逐项相同）
	var r2: Dictionary = await run_dialog.call()
	check(tag + ".done", r1.done and int(r1.result.get("used", 0)) == count and r1.skipped.is_empty(), r1)
	check(tag + ".reload_same", r1.points == r2.points and r1.lottery == r2.lottery and norm(r1.result) == norm(r2.result), [r1.result, r2.result])

	# 3. 同一起点走原生手动逐抽（CE 1432／1431，不用 casino_draw 批量捷径，遇到 102 选第 0 项「赢下所有」）
	var sm := XState.from_dict(snap)
	XState._become_current(sm)
	var manual_samples := []
	var manual_second := 0
	for k in count:
		sm.gain_item(XCasinoBatch.TICKET, -cost)
		var core := MVEventCore.new()
		core.list = XCasinoBatch.native_list(ce_id)
		core.lottery_id = ce_id
		var sec := false
		var steps := 0
		while steps < 5000:
			steps += 1
			var r := core.advance()
			if r.kind == "done":
				break
			if r.kind == "message" and r.msg.has("choices"):
				if int(core._wait_arg) == 5:
					sec = true
				core.resume(0)
			elif r.kind != "child":
				core.resume(null)
		if sec:
			manual_second += 1
		if manual_samples.size() < 20:
			manual_samples.append({"draw": k + 1, "second": sec, "points": int(sm.variable(XCasinoBatch.VAR_POINTS))})
	var batch_samples: Array = (r1.result.get("samples", []) as Array).map(func(x): return {"draw": int(x.draw), "second": bool(x.second), "points": int(x.points)})
	check(tag + ".matches_manual", int(sm.variable(XCasinoBatch.VAR_POINTS)) == r1.points
		and sm.item_count(XCasinoBatch.TICKET) == r1.tickets
		and manual_second == int(r1.result.second)
		and sm.lottery_random == r1.lottery
		and batch_samples == manual_samples,
		[int(sm.variable(XCasinoBatch.VAR_POINTS)), r1.points, manual_second, r1.result.second, sm.lottery_random, r1.lottery])


## O-285（新源 v0.62.10 fixAbyssStage2）：读入后 1434 的五对「读 v1191～1195、抽那一格」换成先抽再读；
## event_compare ce1434#o5_3 量到参照按换序后的次序跑。回退开关 false＝数据原序（v0.28）。
func abyss_stage2() -> void:
	var raw: Array = XDB.load_json("db/CommonEvents.json")
	var pairs := func(list: Array) -> Array:
		var out := []
		for c in list:
			if int(c.code) == 122 and (int(c.parameters[0]) in [1191, 1192, 1193, 1194, 1195] or (int(c.parameters[0]) == 1197 and int(c.parameters[3]) == 1 and int(c.parameters[4]) >= 1191 and int(c.parameters[4]) <= 1195)):
				out.append("roll%d" % int(c.parameters[0]) if int(c.parameters[3]) == 2 else "read%d" % int(c.parameters[4]))
		return out
	var raw_order: Array = pairs.call(raw[XCasinoBatch.ABYSS_EVENT].list)
	check("abyss2.raw", raw_order.size() == 10 and raw_order[0] == "read1191" and raw_order[1] == "roll1191", raw_order)
	var live: Array = pairs.call(XDB.rec("CommonEvents", XCasinoBatch.ABYSS_EVENT).list)
	var want := []
	for v in range(1191, 1196):
		want.append_array(["roll%d" % v, "read%d" % v])
	check("abyss2.roll_first", live == want, live)
	XCasinoBatch.ABYSS_STAGE2_ROLL_FIRST = false
	var copy: Array = raw.duplicate(true)
	XCasinoBatch.fix_abyss_stage2(copy)
	check("abyss2.o-off", pairs.call(copy[XCasinoBatch.ABYSS_EVENT].list) == raw_order, pairs.call(copy[XCasinoBatch.ABYSS_EVENT].list))
	XCasinoBatch.ABYSS_STAGE2_ROLL_FIRST = true


func close_map() -> void:
	for player in [map.bgm, map.bgs, map.me, map.se]:
		player.stop()
		player.stream = null
	map.queue_free()
	await frames(3)


func finish() -> void:
	DirAccess.remove_absolute(XConfig.path_override)
	DirAccess.remove_absolute(XSave.dir())
	XConfig.path_override = ""
	XSave.dir_override = ""
	XPetCapture.clock = Callable()
	XMessageBox.auto = false
	await get_tree().create_timer(0.3, true, false, true).timeout
	print("TEST_RESULT=" + JSON.stringify({"passed": checks - failures.size(), "total": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)
