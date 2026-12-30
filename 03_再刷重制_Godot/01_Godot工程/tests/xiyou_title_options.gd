extends Node
## T851：标题上还没读档（XState.current 为空）时，设置页每一行、每个子页都能安全打开和退出。
## 起因：「屏蔽掉落」子页读存档的屏蔽表，没读档时进去，发行版直接段错误闪退（v0.06.02 实测）。
## 旧界面、新界面各走一遍：每行取状态、左右、确定；开了子页就画几帧、按一圈方向键再取消。整场不许有引擎或脚本报错。
## 没档时：屏蔽掉落蜂鸣不打开、显示「进入游戏」，挂机设置不列，角色换装、GM 工具蜂鸣；有档时屏蔽掉落照旧无声打开。

var results := []


class ErrLog extends Logger:
	var errors: Array = []
	var mutex := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _bt: Array) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		mutex.lock()
		errors.append("%s:%d %s %s %s" % [file, line, function, code, rationale])
		mutex.unlock()
	func _log_message(_message: String, _error: bool) -> void:
		pass


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))


func frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


func press(action: String) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await frames(1)


func _run() -> void:
	if not XDB.available():
		print("TEST_RESULT=", JSON.stringify({"passed": 0, "total": 1}))
		get_tree().quit(1)
		return
	XSave.dir_override = "user://test_xiyou_title_options"
	DirAccess.make_dir_recursive_absolute(XSave.dir())
	XConfig.path_override = XSave.dir().path_join("options.json")
	DirAccess.remove_absolute(XConfig.path())
	XConfig._loaded_path = "<unloaded>"
	XConfig.ensure_loaded()
	XPlatform.force_mobile = true   # 触屏才有的「手机按键设置」一行也列出来
	var saved_state = XState.current
	var log := ErrLog.new()
	OS.add_logger(log)
	for skin in [false, true]:
		XUiSkin.FORCE = skin
		await _walk("新界面" if skin else "旧界面", log)
	XUiSkin.FORCE = false
	await _with_state(log)
	OS.remove_logger(log)
	XState.current = saved_state
	XPlatform.force_mobile = null
	XConfig.path_override = ""
	XSave.dir_override = ""
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=", JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit(0 if passed == results.size() else 1)


func _walk(tag: String, log: ErrLog) -> void:
	XState.current = null
	var opt := XOptionsScene.new()
	add_child(opt)
	await frames(3)
	check(tag + "_界面对", (opt.skin != null) == XUiSkin.FORCE)
	var syms: Array = opt.symbols()
	check(tag + "_挂机不列", not syms.has("HangUp"))
	for need in ["pingbiDrop", "codexNotices", "codexQuality", "codexConfigTransfer", "codexAndroidControls", "codexCostumes", "codexGM"]:
		check("%s_有这行_%s" % [tag, need], syms.has(need), syms)
	var opened := []
	var hidden := []
	for sym in syms:
		if sym == "codexUiSkin":
			continue   # 会当场整页换界面，两种界面本来就各走一遍
		var before := log.errors.size()
		opt.index = opt.symbols().find(sym)
		opt._refresh()
		await frames(1)
		if str(opt.symbols()[opt.index]) != sym:   # 新界面不列灰掉的行，光标会挪开
			hidden.append(sym)
			continue
		var text := opt.status_text(opt.index)
		opt._side(true)
		opt._side(false)
		XSound.system_log.clear()
		opt.ok()
		await frames(3)
		if sym in ["pingbiDrop", "codexCostumes", "codexGM"]:
			check("%s_%s_蜂鸣不打开" % [tag, sym], opt._page == null and XSound.system_log == [3], [opt._page, XSound.system_log])
		if sym in ["pingbiDrop", "codexCostumes"]:
			check("%s_%s_写进入游戏" % [tag, sym], text == "进入游戏", text)
		if opt._page != null:
			opened.append(sym)
			for a in ["ui_down", "ui_right", "ui_left", "ui_up"]:
				await press(a)
			opt._page.closed.emit()
			await frames(3)
		check("%s_%s_没报错" % [tag, sym], log.errors.size() == before and opt._page == null, log.errors.slice(before, before + 3))
	check(tag + "_没走到的只有灰行", hidden.all(func(h): return h in ["codexTestMode", "codexGM", "codexFeedbackPending"]) and (XUiSkin.FORCE or hidden.is_empty()), hidden)
	for need in ["codexNotices", "codexQuality", "codexConfigTransfer", "codexAndroidControls"]:
		check("%s_子页开过_%s" % [tag, need], opened.has(need), opened)
	opt.queue_free()
	await frames(2)
	# 标题「游戏成就」同样没读档就能进
	var n := log.errors.size()
	var ach := XAchievementScene.new()
	add_child(ach)
	await frames(3)
	for a in ["ui_down", "ui_right", "ui_left", "ui_up"]:
		await press(a)
	ach.queue_free()
	await frames(2)
	check(tag + "_成就页没报错", log.errors.size() == n, log.errors.slice(n, n + 3))


func _with_state(log: ErrLog) -> void:
	XState.current = XState.new_game_blank()
	var n := log.errors.size()
	var opt := XOptionsScene.new()
	add_child(opt)
	await frames(2)
	opt.index = opt.symbols().find("pingbiDrop")
	check("有档_状态空白", opt.status_text(opt.index) == "")
	XSound.system_log.clear()
	opt.ok()
	await frames(3)
	check("有档_无声打开", opt._page is XPingbiScene and XSound.system_log.is_empty(), XSound.system_log)
	if opt._page is XPingbiScene:
		opt._page.ok()
		check("有档_能切换", XPingbi.state(XState.current, 0) == "all")
		opt._page.closed.emit()
	await frames(2)
	check("有档_没报错", log.errors.size() == n, log.errors.slice(n, n + 3))
	opt.queue_free()
	await frames(2)
