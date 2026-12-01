extends Node
## 证道全灭即删档（T627，XTianqiZhengdaoWipe）：
## 一、删档本身（只在临时存档目录里，XSave.dir_override）：
##   证道档全灭删这一局的存档位和同一局的自动存档；别的存档位（天启篇别的难度、西游档、另一局证道、11～30 备份格）、
##   存档目录里别的文件、局外设置文件逐字节不变；删的是开局绑定格（fixed_save_slot），不认 current_slot（真实 XSave.backup 之后
##   current_slot 是 11，仍只删绑定的 3 号）；绑定格里是别的局不删；没绑格只删同一局自动存档；别的局的自动存档不删；
##   坏档、封存包着的残缺 JSON、种子不是整数都不删；同一格 .ksv＋明文 .json 各核各删；没迁移过的目录删档不触发迁移、
##   别的文件逐字节不变；天启篇别的难度、西游档、开关关掉都什么都不删。
## 二、真实地图全灭：证道档先出说明（消息窗两行）、再出结束画面、回标题；结束画面出来时文件已删；
##   GAME_OVER_TO_LOBBY 开着证道档也回标题、照删；西游档全灭照旧、存档不动。
## 四、证道局只许存回绑定格（Kyo 12-01 事项 120 选 A，ONE_SLOT）：XSave.save 存别的格返回 false 不写、备份不写；证道档不收导入；
##   存档页别的格「保存」灰掉、按了出提示、绑定格照存；地图备份出提示、11～30 不多文件；天启篇别的难度、西游档、
##   绑定格未定、开关关掉都照旧能存任意格。
## 三、选难度二次确认：新界面（XSkinConfirm，光标默认停「再想想」）和旧窗口两种画法；取消／再想想留在难度页、确定才进阵容页；
##   别的难度不弹；开关关掉不弹。
## 绝不碰真实存档：开头就设 dir_override、设置文件也改到临时路径，结束整目录删掉。
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"
const DIR := "user://test_xiyou_tianqi_zhengdao_wipe"
const WaitBudget := preload("res://tests/wait_budget.gd")

var results: Array = []


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail))
	return ok


func _scene() -> Node:
	return get_tree().current_scene


func _find(root: Node, name: String) -> Node:
	return root.find_child(name, true, false)


func _wait(cond: Callable, ms := 10000) -> bool:
	var t := WaitBudget.new(ms)
	while t.waiting():
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()


## 清空临时目录（只删本测试目录里的文件）
func _wipe_dir() -> void:
	var d := DirAccess.open(DIR)
	if d == null:
		return
	for f in d.get_files():
		DirAccess.remove_absolute(DIR.path_join(f))


## 建一份状态（不进地图）：difficulty＝"" 是西游档
func _state(difficulty: String) -> XState:
	var s := XState.new_game_blank()
	if difficulty != "":
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": difficulty, "lineup": []}
	return s


## 当前状态存到 slot（save 会改 current_slot，调用方自己再设）
func _save_as(slot: int) -> bool:
	return XSave.save(slot)


func _bytes(p: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(p) if FileAccess.file_exists(p) else PackedByteArray()


func _snapshot(paths: Array) -> Dictionary:
	var out := {}
	for p in paths:
		out[p] = _bytes(p)
	return out


func _same(snap: Dictionary) -> Array:
	var bad := []
	for p in snap:
		if snap[p].is_empty() or _bytes(p) != snap[p]:
			bad.append(str(p).get_file())
	return bad


func _run() -> void:
	XSave.dir_override = DIR
	XConfig.path_override = DIR.path_join("options_test.json")
	DirAccess.make_dir_recursive_absolute(DIR)
	_wipe_dir()
	XTianqiZhengdaoWipe.ENABLED = true
	_core()
	await _one_slot()
	await _map_flow()
	await _confirm_pages()
	await _finish()


# ---------------------------------------------------------------- 一、删档本身

func _core() -> void:
	XTianqiZhengdaoWipe.ONE_SLOT = false   # 本节要先造出「同一局存在别的格」的现场（备份、另存），限格见第四节
	_check("seal_active", XSaveSeal.active_now())   # 本节按封存开着写（.ksv＋迁移留下的 .json）
	# 别的档：1 号天启篇艰险、2 号西游档、4 号另一局证道（种子不同）
	_state("jianxian")
	_save_as(1)
	_state("")
	_save_as(2)
	var other_run := _state("zhengdao")
	_bind(other_run, 4)
	_save_as(4)
	# 本局：证道，绑定 3 号；先存 3 号、再按真实备份（存到 11 号，current_slot 跟着变成 11，小o P1-1），再存自动存档
	var run := _state("zhengdao")
	_bind(run, 3)
	_check("seeds_differ", run.orb_seed != other_run.orb_seed, [run.orb_seed, other_run.orb_seed])
	_save_as(3)
	var bk := XSave.backup()
	_check("backup_moves_current_slot", bk == XSave.BACKUP_FIRST and XSave.current_slot == bk, [bk, XSave.current_slot])
	_check("save_auto_written", XSave.save_auto())
	# 局外文件：设置文件、目录里别的文件
	var opt := FileAccess.open(XConfig.path_override, FileAccess.WRITE)
	opt.store_string("{\"keep\": true}")
	opt.close()
	var other_file := DIR.path_join("keep_me.json")
	var kf := FileAccess.open(other_file, FileAccess.WRITE)
	kf.store_string("{\"keep\": 1}")
	kf.close()
	var keep := _snapshot([XSave.path(1), XSave.path(2), XSave.path(4), XSave.path(bk), XConfig.path_override, other_file])
	_check("applies_zhengdao", XTianqiZhengdaoWipe.applies(run))
	var r := XTianqiZhengdaoWipe.on_wipe(run)
	_check("wipe_bound_slot_deleted", bool(r.slot_deleted) and int(r.slot) == 3 and not XSave.exists(3), r)
	_check("wipe_auto_deleted", bool(r.auto_deleted) and not XSave.exists_auto(), r)
	_check("wipe_backup_copy_kept", XSave.exists(bk), r)   # 同一局的备份副本不删（只删绑定格；限格后备份存不进去，见第四节）
	_check("wipe_others_untouched", _same(keep).is_empty(), _same(keep))
	_check("wipe_other_saves_still_load", XSave.load_slot(1) and XTianqi.active(XState.current) and str(XState.current.flags.tianqi.difficulty) == "jianxian"
		and XSave.load_slot(2) and not XTianqi.active(XState.current) and XSave.load_slot(4) and XState.current.orb_seed == other_run.orb_seed)
	# 已经删过再来一次：没有文件可删，什么都不坏
	var r2 := XTianqiZhengdaoWipe.on_wipe(run)
	_check("wipe_again_missing", str(r2.slot_why) == "missing" and str(r2.auto_why) == "missing" and _same(keep).is_empty(), r2)

	# 绑定格里是别的局（种子不同）、天启篇别的难度、西游档：不删
	var probe := _state("zhengdao")
	probe.orb_seed = run.orb_seed
	var stale := {}
	for slot in [4, 1, 2]:
		_bind(probe, slot)
		stale[slot] = XTianqiZhengdaoWipe.on_wipe(probe).slot_why
	_check("bound_slot_other_run_kept", stale.values().all(func(w): return w == "other_run") and _same(keep).is_empty(), stale)
	# 同一个种子、文件里不是证道：不删
	XState.current = run
	run.flags.tianqi["difficulty"] = "lianyu"
	_bind(run, 5)
	XSave.save(5)
	run.flags.tianqi["difficulty"] = "zhengdao"
	var r45 := XTianqiZhengdaoWipe.on_wipe(run)
	_check("same_seed_not_zhengdao_kept", str(r45.slot_why) == "other_run" and XSave.exists(5), r45)
	DirAccess.remove_absolute(XSave.path(5))

	# 没绑格（开局指令还没跑）：只删同一局的自动存档；current_slot 指着哪格都不管
	_bind(run, 0)
	XState.current = run
	XSave.save_auto()
	XSave.current_slot = 4
	var r6 := XTianqiZhengdaoWipe.on_wipe(run)
	_check("no_slot_auto_deleted", str(r6.slot_why) == "no_slot" and bool(r6.auto_deleted) and not XSave.exists_auto() and _same(keep).is_empty(), r6)
	# 别的局的自动存档：不删
	XState.current = other_run
	XSave.save_auto()
	XState.current = run
	var r7 := XTianqiZhengdaoWipe.on_wipe(run)
	_check("auto_other_run_kept", str(r7.auto_why) == "other_run" and XSave.exists_auto(), r7)
	XSave.remove_auto()

	# 坏档：不是封存也不是 JSON 的文本
	_bind(run, 5)
	var bf := FileAccess.open(XSave.path(5), FileAccess.WRITE)
	bf.store_string("not a save")
	bf.close()
	var r8 := XTianqiZhengdaoWipe.on_wipe(run)
	_check("bad_file_kept", ["failed", "invalid"].has(str(r8.slot_why)) and FileAccess.file_exists(XSave.path(5)), r8)
	DirAccess.remove_absolute(XSave.path(5))
	# 能验签、能解析、同局同难度同种子，但结构不全读不进（只有 flags、orbSeed，小o P2-1）：不删
	var partial := JSON.stringify({"mode": "xiyou", "flags": {"tianqi": {"rules": 1, "difficulty": "zhengdao"}}, "orbSeed": run.orb_seed})
	var pf := FileAccess.open(DIR.path_join("save_5.ksv"), FileAccess.WRITE)
	pf.store_buffer(XSaveSeal.seal(partial))
	pf.close()
	var r8b := XTianqiZhengdaoWipe.on_wipe(run)
	_check("sealed_partial_kept", str(r8b.slot_why) == "other_run" and FileAccess.file_exists(DIR.path_join("save_5.ksv")), r8b)
	DirAccess.remove_absolute(DIR.path_join("save_5.ksv"))
	# 种子是字符串、小数：不认
	var dd := run.to_dict()
	dd["orbSeed"] = str(run.orb_seed)
	var dd2 := run.to_dict()
	dd2["orbSeed"] = float(run.orb_seed) + 0.5
	_check("seed_type_checked", not XTianqiZhengdaoWipe.same_run(dd, run) and not XTianqiZhengdaoWipe.same_run(dd2, run) and XTianqiZhengdaoWipe.same_run(run.to_dict(), run))

	# 同一格封存 .ksv＋迁移留下的明文 .json 都是本局（小o P2-2）：两份各核各删；明文 .json 是别的局就留着
	_bind(run, 6)
	XState.current = run
	XSave.save(6)
	var plain6 := FileAccess.open(DIR.path_join("save_6.json"), FileAccess.WRITE)
	plain6.store_string(JSON.stringify(run.to_dict()))
	plain6.close()
	var r9 := XTianqiZhengdaoWipe.on_wipe(run)
	_check("ksv_and_json_both_deleted", bool(r9.slot_deleted) and (r9.files as Array).size() == 2 and not FileAccess.file_exists(DIR.path_join("save_6.ksv"))
		and not FileAccess.file_exists(DIR.path_join("save_6.json")), r9)
	XSave.save(6)
	var plain6b := FileAccess.open(DIR.path_join("save_6.json"), FileAccess.WRITE)
	plain6b.store_string(JSON.stringify(other_run.to_dict()))
	plain6b.close()
	var r9b := XTianqiZhengdaoWipe.on_wipe(run)
	_check("json_other_run_kept", bool(r9b.slot_deleted) and not FileAccess.file_exists(DIR.path_join("save_6.ksv")) and FileAccess.file_exists(DIR.path_join("save_6.json")), r9b)
	DirAccess.remove_absolute(DIR.path_join("save_6.json"))

	# 没迁移过的目录（小o P1-3）：去掉迁移记号，9 号放一份只有明文 .json 的西游档（经 XSaveSeal 读任何档都会触发整目录迁移、把它封成
	# save_9.ksv）。删档只读不迁移，别的文件（含目录清单）一个字节不变。（「比 .ksv 新的 .json」按秒比修改时间，同一秒写的不算新，所以用没有 .ksv 的格）
	XState.current = run
	_bind(run, 7)
	XSave.save(7)
	XSave.save_auto()
	var xiyou_text := JSON.stringify(_state("").to_dict())   # 先建好（建状态会读跨存档变量、顺手迁移目录），再去掉记号
	XState.current = run
	XSaveSeal.forget_dirs()
	DirAccess.remove_absolute(DIR.path_join(XSaveSeal.MARKER))
	var newer := FileAccess.open(DIR.path_join("save_9.json"), FileAccess.WRITE)
	newer.store_string(xiyou_text)
	newer.close()
	var before := _dir_snapshot()
	var r10 := XTianqiZhengdaoWipe.on_wipe(run)
	var after := _dir_snapshot()
	for f in ["save_7.ksv", "save_7.json", "save_auto.ksv", "save_auto.json"]:
		before.erase(f)
	_check("unmigrated_dir_untouched", before.has("save_9.json") and not before.has("save_9.ksv") and not before.has(XSaveSeal.MARKER) and bool(r10.slot_deleted) and bool(r10.auto_deleted) and before == after,
		[r10, before.keys(), after.keys(), before.keys().filter(func(k): return not after.has(k) or after[k] != before[k])])
	XSaveSeal.forget_dirs()

	# 别的档全灭什么都不删：天启篇艰险、西游档
	for pair in [[1, "jianxian"], [2, ""]]:
		var s := _state(str(pair[1]))
		_bind(s, int(pair[0]))
		XSave.save(int(pair[0]))
		var snap := _snapshot([XSave.path(int(pair[0]))])
		XSave.save_auto()
		var rr := XTianqiZhengdaoWipe.on_wipe(s)
		_check("not_zhengdao_noop_%s" % ("xiyou" if str(pair[1]) == "" else str(pair[1])),
			not bool(rr.applies) and _same(snap).is_empty() and XSave.exists_auto() and XSave.current_slot == int(pair[0]), rr)
		XSave.remove_auto()
	# 开关关掉：证道全灭也不删
	var off_run := _state("zhengdao")
	_bind(off_run, 8)
	XSave.save(8)
	XSave.save_auto()
	XTianqiZhengdaoWipe.ENABLED = false
	var r11 := XTianqiZhengdaoWipe.on_wipe(off_run)
	_check("switch_off_noop", not bool(r11.applies) and XSave.exists(8) and XSave.exists_auto() and not XTianqiZhengdaoWipe.confirm_needed("zhengdao"), r11)
	XTianqiZhengdaoWipe.ENABLED = true
	_check("confirm_only_zhengdao", XTianqiZhengdaoWipe.confirm_needed("zhengdao")
		and XTianqi.DIFFICULTIES.filter(func(d): return d.key != "zhengdao").all(func(d): return not XTianqiZhengdaoWipe.confirm_needed(str(d.key))))
	DirAccess.remove_absolute(XSave.path(8))
	XSave.remove_auto()
	# take_result：战斗里删过的结果只取一次、不重删；别的局的结果不认
	XTianqiZhengdaoWipe.on_defeat(off_run)
	var t1 := XTianqiZhengdaoWipe.take_result(off_run)
	var t2 := XTianqiZhengdaoWipe.take_result(off_run)
	_check("take_result_once", bool(t1.applies) and int(t1.seed) == off_run.orb_seed and bool(t2.applies), [t1, t2])
	XTianqiZhengdaoWipe.on_defeat(off_run)
	var t3 := XTianqiZhengdaoWipe.take_result(run)
	_check("take_result_other_run_redo", int(t3.seed) == run.orb_seed, t3)
	# 说明文字（存档位、自动存档分开说，小o P3-1）
	var base := {"slot": 3, "slot_deleted": false, "slot_why": "missing", "auto_deleted": false, "auto_why": "missing"}
	var t_del := XTianqiZhengdaoWipe.notice_lines(base.merged({"slot_deleted": true, "slot_why": "deleted"}, true))
	var t_auto := XTianqiZhengdaoWipe.notice_lines(base.merged({"slot_why": "no_slot", "auto_deleted": true, "auto_why": "deleted"}, true))
	var t_none := XTianqiZhengdaoWipe.notice_lines(base.merged({"slot_why": "no_slot"}, true))
	var t_fail := XTianqiZhengdaoWipe.notice_lines(base.merged({"slot_deleted": true, "slot_why": "deleted", "auto_why": "remove_failed"}, true))
	_check("notice_lines", t_del.size() == 2 and str(t_del[1]) == "存档 3 已抹除，即将返回标题。" and str(t_auto[1]) == "本局自动存档已抹除，即将返回标题。"
		and str(t_none[1]) == "本局尚未存档，即将返回标题。" and str(t_fail[1]) == "本局有存档未能抹除，即将返回标题。"
		and str(t_del[0]) == "队伍全灭，证道已终。", [t_del, t_auto, t_none, t_fail])
	XTianqiZhengdaoWipe.ONE_SLOT = true
	_wipe_dir()


## 存档目录里每个文件的字节（文件名 → 字节）
func _dir_snapshot() -> Dictionary:
	var out := {}
	var d := DirAccess.open(DIR)
	if d == null:
		return out
	d.include_hidden = true
	for f in d.get_files():
		out[f] = FileAccess.get_file_as_bytes(DIR.path_join(f))
	return out


# ---------------------------------------------------------------- 四、只许存回绑定格

## 状态绑定到 slot（开局指令设的固定存档位开关 161～165／276～280）
func _bind(s: XState, slot: int) -> void:
	for i in range(5):
		s.set_switch(161 + i, false)
		s.set_switch(276 + i, false)
	if slot >= 1:
		s.set_switch(161 + slot - 1 if slot <= 5 else 276 + slot - 6, true)


func _backups() -> Array:
	return range(XSave.BACKUP_FIRST, XSave.SLOTS + 1).filter(func(i): return XSave.exists(i))


func _one_slot() -> void:
	_wipe_dir()
	XTianqiZhengdaoWipe.ONE_SLOT = true
	var run := _state("zhengdao")
	_bind(run, 3)
	_check("bound_slot_3", XTianqiZhengdaoWipe.bound_slot(run) == 3, XTianqiZhengdaoWipe.bound_slot(run))
	_check("one_slot_other_refused", not XSave.save(5) and not XSave.exists(5))
	_check("one_slot_bound_ok", XSave.save(3) and XSave.exists(3) and XSave.current_slot == 3)
	_check("one_slot_backup_refused", XTianqiZhengdaoWipe.backup_blocked(run) and XSave.backup() == -1 and _backups().is_empty(), _backups())
	_check("one_slot_text", XTianqiZhengdaoWipe.one_slot_text(run) == "证道仅限存回存档 3，不可另存或备份。", XTianqiZhengdaoWipe.one_slot_text(run))
	# 存档页：别的格「保存」灰掉、按了出提示且不写；绑定格照存
	var sp := XSaveScene.new()
	sp.mode = "save"
	sp.use_skin = false   # 旧页（列表 → 操作窗 → 确定）；新页按钮走 press_action，见下
	add_child(sp)
	await get_tree().process_frame
	await get_tree().process_frame
	sp.index = 4   # 存档 5
	_check("page_other_save_dim", not sp.action_enabled(1) and sp.action_enabled(0) == false)
	sp.ok()        # 列表 → 操作窗（停在保存）
	sp.ok()        # 按保存
	_check("page_other_save_notice", sp._phase == "notice" and sp.confirm_text.contains("存档 3") and not XSave.exists(5), [sp._phase, sp.confirm_text])
	sp.ok()        # 关提示
	sp._back_to_list()
	sp.index = 2   # 存档 3（绑定格，已有档 → 先确认再覆盖）
	_check("page_bound_save_enabled", sp.action_enabled(1))
	var before := FileAccess.get_modified_time(XSave.path(3))
	sp.ok()
	sp.ok()
	_check("page_bound_confirm", sp._phase == "confirm", sp._phase)
	sp.confirm_index = 0
	sp.ok()
	_check("page_bound_saved", sp._phase == "list" and XSave.exists(3) and XState.current.save_count >= 2, [sp._phase, XState.current.save_count, before])
	sp.queue_free()
	# 新界面存档页（XSkinSavePage）：别的格「保存」钮灰着，按了出提示不写；绑定格能按
	var sk := XSaveScene.new()
	sk.mode = "save"
	sk.use_skin = true
	add_child(sk)
	await get_tree().process_frame
	await get_tree().process_frame
	if _check("skin_page_on", sk.skin != null):
		sk.index = 4
		sk._refresh()
		sk.skin.press_action(1)
		# 新界面弹窗真的画限格提示，不是「存档校验失败」（小A 文字审查出的硬伤）
		var dd: Dictionary = sk.skin.confirm_data()
		var dl = sk.skin.dialog
		_check("skin_other_save_notice", not sk.action_enabled(1) and sk._phase == "notice" and sk.confirm_text.contains("存档 3") and not XSave.exists(5)
			and dd.title == "无法保存" and dd.body == XTianqiZhengdaoWipe.one_slot_text(XState.current)
			and dl != null and is_instance_valid(dl) and dl.title == "无法保存" and dl.body == dd.body and not dl.title.contains(XSaveSeal.FAIL_TEXT), [sk._phase, sk.confirm_text, dd])
		sk.ok()
		# 校验失败那条提示（没给标题）照旧画「存档校验失败，无法读取」
		sk._start_notice(XSaveSeal.FAIL_TEXT + "，无法读取。\n" + XSaveSeal.FAIL_HINT)
		sk._refresh()
		var df: Dictionary = sk.skin.confirm_data()
		_check("skin_seal_fail_notice_unchanged", sk.notice_title == "" and df.title == XSaveSeal.FAIL_TEXT + "，无法读取" and df.body == XSaveSeal.FAIL_HINT, df)
		sk.ok()
		# 真实指针路径（小o 核 P2-4）：鼠标在灰掉的「保存」钮上按下、松开 → 出限格提示（钮照旧灰、不写），不只蜂鸣
		sk.index = 4
		sk._refresh()
		await get_tree().process_frame
		var card: Control = sk.skin.card
		var at: Vector2 = card.get_global_transform_with_canvas() * card.button_rect(1).get_center()
		for pressed in [true, false]:
			var mb := InputEventMouseButton.new()
			mb.button_index = MOUSE_BUTTON_LEFT
			mb.pressed = pressed
			mb.position = at
			mb.global_position = at
			get_viewport().push_input(mb, true)
			await get_tree().process_frame
		var dp = sk.skin.dialog
		_check("skin_pointer_disabled_save_notice", card.buttons.size() > 1 and bool(card.buttons[1].get("disabled", false)) and sk._phase == "notice"
			and card.button_index == -1
			and dp != null and is_instance_valid(dp) and dp.title == "无法保存" and dp.body == XTianqiZhengdaoWipe.one_slot_text(XState.current) and not XSave.exists(5),
			[sk._phase, at, card.buttons.size(), card.button_index])
		sk.ok()
		sk.index = 2
		sk._refresh()
		_check("skin_bound_save_enabled", sk.action_enabled(1))
	sk.queue_free()
	# 难度卡说明（tianqi.gd:50，小A 文字审附 1）：弃用「删档」，统一「抹除存档」
	var zd_desc := ""
	for d_item in XTianqi.DIFFICULTIES:
		if str(d_item.get("key", "")) == XTianqiZhengdaoWipe.KEY:
			zd_desc = str(d_item.get("desc", ""))
	_check("difficulty_card_desc_updated", zd_desc == "一命通关，全灭即抹除存档" and not zd_desc.contains("删档"), zd_desc)
	# 存档导入（小o 核 P1-4）：证道档一律不收——选格页之前（read_import，含导出 JSON 与原生封存 .ksv）和写入口（import_to）各拦一道，
	# 别的格、绑定格都不写也不生成导入前备份；别的档照旧能导；ONE_SLOT 关掉放行
	XState.current = run
	var ex := XSaveTransfer.export_text(3)
	var exf := DIR.path_join("export_zd.json")
	var ef := FileAccess.open(exf, FileAccess.WRITE)
	ef.store_string(str(ex.get("text", "")))
	ef.close()
	var ri := XSaveTransfer.read_import(exf)
	_check("import_zhengdao_refused_before_pick", ri.get("error", "") == XTianqiZhengdaoWipe.IMPORT_BLOCKED_TEXT and not ri.has("data") and bool(ex.get("tianqi", false)), ri)
	var ri_raw := XSaveTransfer.read_import(XSave.path(3))
	_check("import_zhengdao_sealed_file_refused", ri_raw.get("error", "") == XTianqiZhengdaoWipe.IMPORT_BLOCKED_TEXT and not ri_raw.has("data"), ri_raw)
	var pdata = XSaveTransfer.parse_import(str(ex.get("text", ""))).get("data")
	var slot3_snap := _bytes(XSave.path(3))
	var e5 := XSaveTransfer.import_to(5, pdata) if pdata is Dictionary else "no data"
	var e3 := XSaveTransfer.import_to(3, pdata) if pdata is Dictionary else "no data"
	var import_baks := Array(DirAccess.open(DIR).get_files()).filter(func(f): return str(f).contains(".before_import_"))
	_check("import_zhengdao_write_refused", e5 == XTianqiZhengdaoWipe.IMPORT_BLOCKED_TEXT and e3 == e5 and not XSave.exists(5)
		and _bytes(XSave.path(3)) == slot3_snap and import_baks.is_empty() and XSave.load_slot(3) and XState.current.save_count >= 2, [e5, e3, import_baks])
	XState.current = run
	_state("jianxian")
	XSave.save(9)
	var exj := XSaveTransfer.export_text(9)
	var pj = XSaveTransfer.parse_import(str(exj.get("text", ""))).get("data")
	_check("import_other_difficulty_ok", pj is Dictionary and XSaveTransfer.import_to(10, pj) == "" and XSave.exists(10))
	XTianqiZhengdaoWipe.ONE_SLOT = false
	_check("import_switch_off_ok", pdata is Dictionary and XSaveTransfer.import_to(5, pdata) == "" and XSave.exists(5))
	XTianqiZhengdaoWipe.ONE_SLOT = true
	for sl in [5, 9, 10]:
		DirAccess.remove_absolute(XSave.path(sl))
	DirAccess.remove_absolute(exf)
	# 别的档照旧：天启篇艰险（也绑 3）、西游档、证道绑定格未定、开关关掉
	var jx := _state("jianxian")
	_bind(jx, 3)
	_check("one_slot_jianxian_free", XSave.save(6) and XSave.backup() >= XSave.BACKUP_FIRST)
	var xy := _state("")
	_bind(xy, 3)
	_check("one_slot_xiyou_free", XSave.save(7) and not XTianqiZhengdaoWipe.backup_blocked(xy))
	_state("zhengdao")
	_check("one_slot_unbound_free", XSave.save(8))
	var run2 := _state("zhengdao")
	_bind(run2, 2)
	XTianqiZhengdaoWipe.ONE_SLOT = false
	_check("one_slot_switch_off_free", XSave.save(9) and not XTianqiZhengdaoWipe.backup_blocked(run2))
	XTianqiZhengdaoWipe.ONE_SLOT = true
	XTianqiZhengdaoWipe.ENABLED = false
	_check("one_slot_wipe_off_free", XSave.save(10))
	XTianqiZhengdaoWipe.ENABLED = true
	# 地图备份：证道局出提示、不多备份文件
	_wipe_dir()
	XMessageBox.auto = true
	XMessageBox.transcript.clear()
	var m := await _open_lobby("zhengdao")
	if _check("one_slot_lobby_open", m != null):
		_bind(XState.current, 4)
		await m.backup_game()
		var said: Array = XMessageBox.transcript.duplicate()
		_check("one_slot_map_backup_refused", _backups().is_empty() and said.any(func(x): return str(x).contains("证道仅限存回存档 4，不可另存或备份。")) and not m.busy, [said, _backups()])
		# 西游档备份照旧
		XState.current.flags.erase("tianqi")
		m._backup_until = 0
		await m.backup_game()
		_check("one_slot_map_backup_xiyou", _backups().size() == 1, _backups())
		m.queue_free()
		for i in range(5):
			await get_tree().process_frame
	XMessageBox.auto = false
	_wipe_dir()


# ---------------------------------------------------------------- 二、真实地图全灭

func _wait_map(map_id: int) -> XMapScene:
	var t0 := WaitBudget.new(120000)
	while t0.waiting():
		var m = _scene()
		if m is XMapScene and m.map_id == map_id and m.player != null and not m.busy:
			return m
		await get_tree().process_frame
	return null


## 开大厅（西游档进图，进图后再改成要的难度，免得跑天启篇大厅的首次事件）
func _open_lobby(difficulty: String) -> XMapScene:
	var s := XState.new_game_blank()
	s.map_id = 4
	s.x = 14
	s.y = 23
	get_tree().change_scene_to_file(MAP_SCENE)
	var m := await _wait_map(4)
	if m != null and difficulty != "":
		XState.current.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": difficulty, "lineup": []}
	return m


func _screen(m: XMapScene) -> XGameOverScreen:
	for c in m.ui.get_children():
		if c is XGameOverScreen:
			return c
	return null


## 跑一次 game_over，等结束画面出来时记下 at_screen()，再按确定走完
func _game_over_once(m: XMapScene, at_screen: Callable) -> Dictionary:
	var done := [false]
	var go := func():
		await m.game_over()
		done[0] = true
	go.call()
	var scr: XGameOverScreen = null
	var t := WaitBudget.new(20000)
	while t.waiting() and scr == null:
		scr = _screen(m)
		await get_tree().process_frame
	var found := scr != null
	var seen = at_screen.call() if found else null
	# 按确定直到画面走完（新画法灭印没演完时第一下只跳到全显，再按才淡出）
	for k in range(6):
		if scr == null or not is_instance_valid(scr) or done[0]:
			break
		scr.step(true)
		for i in range(XGameOverScreen.FADE_FRAMES + 2):
			if is_instance_valid(scr):
				scr.step(false)
		await get_tree().process_frame
	await _wait(func(): return done[0], 5000)
	return {"screen": found, "seen": seen, "done": done[0]}


func _map_flow() -> void:
	var titled := [0]
	XMapScene.return_to_title_hook = func(): titled[0] += 1
	XMessageBox.auto = true
	XMessageBox.transcript.clear()
	_wipe_dir()
	# 证道档：7 号存过、有自动存档；8 号是别的档
	var m := await _open_lobby("zhengdao")
	if not _check("map_lobby_open", m != null):
		return
	var run := XState.current
	_bind(run, 7)
	XSave.save(7)
	XSave.save_auto()
	var other := _state("jianxian")
	XSave.save(8)
	XState.current = run
	XSave.current_slot = 8   # 删档认绑定格，不认最近存读格
	var keep := _snapshot([XSave.path(8)])
	var r := await _game_over_once(m, func(): return {"slot": XSave.exists(7), "auto": XSave.exists_auto(), "said": XMessageBox.transcript.duplicate()})
	var seen: Dictionary = r.seen if r.seen is Dictionary else {}
	var said: Array = seen.get("said", [])
	_check("map_zhengdao_screen", bool(r.screen) and bool(r.done) and titled[0] == 1, [r, titled])
	_check("map_zhengdao_deleted_before_screen", not bool(seen.get("slot", true)) and not bool(seen.get("auto", true)), seen)
	_check("map_zhengdao_notice_before_screen", said.any(func(t): return str(t).contains("证道已终") and str(t).contains("存档 7 已抹除")), said)
	_check("map_zhengdao_other_kept", _same(keep).is_empty(), _same(keep))
	_check("map_zhengdao_last", bool(XTianqiZhengdaoWipe.last.get("slot_deleted", false)), XTianqiZhengdaoWipe.last)
	# GAME_OVER_TO_LOBBY 开着：证道档也回标题、照删
	var m2 := await _open_lobby("zhengdao")
	if _check("map_lobby_reopen", m2 != null):
		_bind(XState.current, 7)
		XSave.save(7)
		titled[0] = 0
		XMapScene.GAME_OVER_TO_LOBBY = true
		var r2 := await _game_over_once(m2, func(): return XSave.exists(7))
		XMapScene.GAME_OVER_TO_LOBBY = false
		_check("map_zhengdao_lobby_switch_still_title", bool(r2.screen) and titled[0] == 1 and r2.seen == false and not XSave.exists(7), [r2, titled])
	# 西游档全灭：照旧，存档不动、不出证道说明
	var m3 := await _open_lobby("")
	if _check("map_lobby_reopen_xiyou", m3 != null):
		XSave.save(9)
		XSave.save_auto()
		var keep9 := _snapshot([XSave.path(9), XSave.auto_path()])
		titled[0] = 0
		XMessageBox.transcript.clear()
		var r3 := await _game_over_once(m3, func(): return XMessageBox.transcript.duplicate())
		var said3: Array = r3.seen if r3.seen is Array else []
		_check("map_xiyou_unchanged", bool(r3.screen) and titled[0] == 1 and _same(keep9).is_empty()
			and not said3.any(func(t): return str(t).contains("证道")) and not bool(XTianqiZhengdaoWipe.last.get("applies", true)), [r3, _same(keep9)])
	# 不可败战斗判输那一刻就删（小o P1-2）：真实随机遇敌（挂机快速战斗同一条路），「被击败了」出来时盘上已经没了、结束画面还没出
	var m4 := await _open_lobby("zhengdao")
	if _check("map_lobby_reopen_battle", m4 != null):
		_bind(XState.current, 7)
		XSave.save(7)
		XSave.save_auto()
		for a in XState.current.members():
			a.hp = 1
		m4.map_data.encounterList = [{"weight": 1, "troopId": 4, "regionSet": []}]
		titled[0] = 0
		XBattleScene.force_auto = true
		XMessageBox.transcript.clear()
		m4._encounter()   # 不 await
		var at_defeat = null
		var tb := WaitBudget.new(60000)
		while tb.waiting() and at_defeat == null:
			if XMessageBox.transcript.any(func(x): return str(x).contains("被击败")):
				at_defeat = {"slot": XSave.exists(7), "auto": XSave.exists_auto(), "screen": _screen(m4) != null, "in_battle": m4._in_battle}
			await get_tree().process_frame
		_check("battle_deleted_at_defeat", at_defeat is Dictionary and not at_defeat.slot and not at_defeat.auto and not at_defeat.screen and at_defeat.in_battle, at_defeat)
		var scr4: XGameOverScreen = null
		var t4 := WaitBudget.new(20000)
		while t4.waiting() and scr4 == null:
			scr4 = _screen(m4)
			await get_tree().process_frame
		var said4: Array = XMessageBox.transcript.duplicate()
		_check("battle_notice_then_screen", scr4 != null and said4.any(func(x): return str(x).contains("存档 7 已抹除")), said4)
		for k in range(6):
			if scr4 == null or not is_instance_valid(scr4):
				break
			scr4.step(true)
			for i in range(XGameOverScreen.FADE_FRAMES + 2):
				if is_instance_valid(scr4):
					scr4.step(false)
			await get_tree().process_frame
		await _wait(func(): return titled[0] == 1, 5000)
		_check("battle_to_title", titled[0] == 1, titled)
		XBattleScene.force_auto = false
	# 可败战斗（301 可败）输了：照原版回 1 血往下走，不删、不出结束画面
	var m5 := await _open_lobby("zhengdao")
	if _check("map_lobby_reopen_canlose", m5 != null):
		_bind(XState.current, 7)
		XSave.save(7)
		XTianqiZhengdaoWipe.last = {}
		for a in XState.current.members():
			a.hp = 1
		titled[0] = 0
		XBattleScene.force_auto = true
		m5._set_busy(true)
		var interp := MVInterpreter.new(m5, 4, 0, [
			{"code": 301, "indent": 0, "parameters": [0, 4, false, true]},
			{"code": 0, "indent": 0, "parameters": []},
		])
		var ev_done := [false]
		var go_ev := func():
			await interp.run()
			m5._set_busy(false)
			ev_done[0] = true
		go_ev.call()
		await _wait(func(): return ev_done[0], 60000)
		# 输了之后原版战后事件可能照常自动存一次（文件会变），这里只核：没删、删档没跑、没出结束画面
		_check("can_lose_not_deleted", ev_done[0] and XSave.exists(7) and XTianqiZhengdaoWipe.last.is_empty() and titled[0] == 0 and _screen(m5) == null,
			[ev_done[0], XSave.exists(7), XTianqiZhengdaoWipe.last, titled])
		XBattleScene.force_auto = false
	var cur := _scene()
	if cur is XMapScene:
		cur.queue_free()
		for i in range(5):
			await get_tree().process_frame
	XMapScene.return_to_title_hook = Callable()
	XMessageBox.auto = false


# ---------------------------------------------------------------- 三、选难度二次确认

func _confirm_pages() -> void:
	XTianqi.ZHENGDAO_OPEN = true
	_check("enter_xiyou", GameApp.enter_mode("xiyou"))
	await _wait(func(): return _scene() != null and _scene().has_method("_tq_slot"), 10000)
	var entry = _scene()
	if not _check("entry_ready", entry != null and entry.has_method("_tq_difficulty")):
		XTianqi.ZHENGDAO_OPEN = false
		return
	var skin := XTianqiTitle.skin_on()
	_check("skin_on_default", skin)
	if skin:
		# 新界面：按证道卡 → 弹窗（光标停「再想想」）；取消／再想想留在难度页
		entry._tq_difficulty(2)
		await get_tree().process_frame
		var page = _find(entry, "TianqiStartPage") as XTianqiStartPage
		var zd = _find(entry, "TianqiDifficulty_zhengdao") as Button
		zd.pressed.emit()
		await get_tree().process_frame
		var dlg: XSkinConfirm = page.zhengdao_dialog() if page != null else null
		_check("skin_confirm_shown", dlg != null and dlg.danger and dlg.index == 1 and dlg.title.contains("证道") and dlg.body.contains("存档 2")
			and dlg.body.contains("将立即抹除") and not dlg.body.contains("删") and dlg.buttons[0].text == "踏入证道" and _find(entry, "TianqiReroll") == null,
			[dlg.title, dlg.body, dlg.index] if dlg != null else null)
		if dlg != null:
			dlg.cancelled.emit()
			await get_tree().process_frame
		_check("skin_confirm_cancel_stays", page.zhengdao_dialog() == null and _find(entry, "TianqiDifficulty_zhengdao") != null and _find(entry, "TianqiReroll") == null)
		zd.pressed.emit()
		await get_tree().process_frame
		dlg = page.zhengdao_dialog()
		var had_no := dlg != null
		if had_no:
			dlg.chosen.emit(1)   # 再想想
			await get_tree().process_frame
		_check("skin_confirm_no_stays", had_no and page.zhengdao_dialog() == null and _find(entry, "TianqiReroll") == null)
		# 键盘：弹窗开着时取消键只关弹窗，不退回存档位页
		zd.pressed.emit()
		await get_tree().process_frame
		var ev := InputEventAction.new()
		ev.action = "ui_cancel"
		ev.pressed = true
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame
		_check("skin_confirm_cancel_key", page.zhengdao_dialog() == null and _find(entry, "TianqiDifficulty_zhengdao") != null and _find(entry, "TianqiSlot1") == null)
		# 确定 → 阵容页（证道）
		zd = _find(entry, "TianqiDifficulty_zhengdao") as Button
		zd.pressed.emit()
		await get_tree().process_frame
		dlg = page.zhengdao_dialog()
		var had_yes := dlg != null
		if had_yes:
			dlg.chosen.emit(0)
		await get_tree().process_frame
		_check("skin_confirm_yes_lineup", had_yes and _find(entry, "TianqiReroll") != null and _find(entry, "TianqiConfirm") != null)
		# 别的难度不弹，直接进阵容页
		entry._tq_difficulty(2)
		await get_tree().process_frame
		page = _find(entry, "TianqiStartPage") as XTianqiStartPage
		(_find(entry, "TianqiDifficulty_lianyu") as Button).pressed.emit()
		await get_tree().process_frame
		_check("skin_other_no_confirm", _find(entry, "TianqiReroll") != null)
		# 开关关掉：证道也不弹
		XTianqiZhengdaoWipe.ENABLED = false
		entry._tq_difficulty(2)
		await get_tree().process_frame
		(_find(entry, "TianqiDifficulty_zhengdao") as Button).pressed.emit()
		await get_tree().process_frame
		_check("skin_switch_off_no_confirm", _find(entry, "TianqiReroll") != null)
		XTianqiZhengdaoWipe.ENABLED = true
	# 旧窗口画法（设置「界面风格」原版）
	XConfig._values["codexUiSkin"] = false
	entry._tq_difficulty(2)
	await get_tree().process_frame
	var ob = _find(entry, "TianqiDifficulty_zhengdao") as Button
	_check("old_zhengdao_enabled", ob != null and not ob.disabled)
	if ob != null:
		ob.pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	var yes = _find(entry, "ZhengdaoConfirmYes")
	var no = _find(entry, "WindowBack")
	var fo = get_viewport().gui_get_focus_owner()
	_check("old_confirm_shown", yes is Button and no is Button and fo == no and _find(entry, "TianqiReroll") == null, fo.name if fo != null else null)
	if no is Button:
		no.pressed.emit()
		await get_tree().process_frame
	_check("old_confirm_no_back", _find(entry, "TianqiDifficulty_zhengdao") != null and _find(entry, "ZhengdaoConfirmYes") == null)
	ob = _find(entry, "TianqiDifficulty_zhengdao") as Button
	if ob != null:
		ob.pressed.emit()
		await get_tree().process_frame
	yes = _find(entry, "ZhengdaoConfirmYes")
	if yes is Button:
		yes.pressed.emit()
		await get_tree().process_frame
	_check("old_confirm_yes_lineup", _find(entry, "TianqiReroll") != null)
	XConfig._values["codexUiSkin"] = true
	XTianqi.ZHENGDAO_OPEN = false


func _finish() -> void:
	# 先放掉当前场景（标题入口）再退出，免得退出时报资源还在用（并行测试会把它当失败）
	var cur := _scene()
	if cur != null:
		cur.queue_free()
	for i in range(8):
		await get_tree().process_frame
	XTianqi.ZHENGDAO_OPEN = false
	XTianqiZhengdaoWipe.ENABLED = true
	XTianqiZhengdaoWipe.ONE_SLOT = true
	XMapScene.GAME_OVER_TO_LOBBY = false
	XMapScene.return_to_title_hook = Callable()
	XMessageBox.auto = false
	XBattleScene.force_auto = false
	_wipe_dir()
	DirAccess.remove_absolute(DIR)
	XSave.dir_override = ""
	XConfig.path_override = ""
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
