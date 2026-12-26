extends Node
## 法宝浸染 J5 界面专项（T603；设计稿 天启篇_法宝浸染_v0.5 第九节）：异源池窗口、演出占位、挑词条、洗一条、说明卡行、大厅黑池。
## 一、9.2 的每个状态各一块；二、键盘／手柄／触屏／鼠标各走完「再浸 → 确认 → 演出 → 二选一 → 离开」，键盘、手柄、触屏再各洗一条；
## 三、二选一没挑就关、存盘重读、切后台，都接着同一组候选；四、开关关、西游档：黑池、说明卡行都没有；五、小窗口不溢出、按钮够大。
## 拍图：godot --audio-driver Dummy --path <工程> res://tests/tianqi_jinran_ui.tscn -- --out=<目录>

const TestEnv := preload("res://tests/xiyou_test_env.gd")
const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const T := preload("res://modes/xiyou/core/tianqi_jinran_text.gd")
const LINEUP := [1, 2, 3, 4, 5]
const A := 1
var results: Array = []
var out_dir := ""
var page: XTianqiJinranPage


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _frames(n := 3) -> void:
	for _i in n:
		await get_tree().process_frame


# ---- 摆局面 ----

func _new(lineup: Array = LINEUP) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XState.current = s
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
		XTianqi.wear_left(s, int(id))
	s.flags["tianqi"]["line"] = "war"
	s.map_id = 0
	XState.current = s
	return s


func _e(key: String, tone := "dan") -> Dictionary:
	return {"key": key, "tone": tone}


## 把 A 的本命摆成想要的样子；异源给到 n
func _put(s: XState, d: Dictionary, material := 136) -> void:
	var it = J.bound_item(s, A)
	it[J.FIELD] = J._norm(d.duplicate(true))
	s.gain_item(J.material_id(), material - J.material_count(s))


func _open(s: XState, host = null) -> void:
	page = XTianqiJinranPage.new()
	page.setup(host, s)
	add_child(page)
	await _frames()


func _shut() -> void:
	if is_instance_valid(page):
		remove_child(page)
		page.queue_free()
	await _frames(1)


func _ids() -> Array:
	return page.buttons.map(func(b): return str(b.id))


func _texts() -> String:
	var out := [page.tpl.card.title, page.tpl.card.subtitle, page.tpl.card.notice]
	for sec in page.tpl.card.sections:
		out.append(str(sec.get("title", "")))
		for r in sec.get("rows", []):
			out.append(str(r.text))
	return "\n".join(out)


# ---- 输入 ----

func _key(code: int, kind := "key") -> void:
	for down in [true, false]:
		var e: InputEvent
		if kind == "pad":
			e = InputEventJoypadButton.new()
			e.button_index = code
			e.pressed = down
			e.pressure = 1.0 if down else 0.0
		else:
			e = InputEventKey.new()
			e.keycode = code
			e.physical_keycode = code
			e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(2)


func _do(act: String, kind: String) -> void:
	var keys := {"ok": KEY_ENTER, "back": KEY_ESCAPE, "left": KEY_LEFT, "right": KEY_RIGHT, "up": KEY_UP, "down": KEY_DOWN}
	var pads := {"ok": JOY_BUTTON_A, "back": JOY_BUTTON_B, "left": JOY_BUTTON_DPAD_LEFT, "right": JOY_BUTTON_DPAD_RIGHT, "up": JOY_BUTTON_DPAD_UP, "down": JOY_BUTTON_DPAD_DOWN}
	await _key(pads[act] if kind == "pad" else keys[act], kind)
	await _frames(8)   # 手柄按键转成方向键有连发节奏，等它松干净


func _tap(c: Control, at: Vector2, kind := "touch") -> void:
	var p: Vector2 = get_viewport().get_screen_transform() * (c.get_global_transform_with_canvas() * at)
	for down in [true, false]:
		var e: InputEvent
		if kind == "touch":
			e = InputEventScreenTouch.new()
			e.position = p
			e.pressed = down
		else:
			e = InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.position = p
			e.global_position = p
			e.pressed = down
			e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await _frames(2)
	await _frames(3)


func _tap_button(id: String, kind := "touch") -> void:
	var i := _ids().find(id)
	if i < 0:
		_check("tap_button_" + id, false, _ids())
		return
	await _tap(page.tpl.card, page.tpl.card.button_rect(i).get_center(), kind)


func _tap_dlg(dlg: XSkinConfirm, i: int, kind := "touch") -> void:
	if dlg == null:
		_check("tap_dlg", false)
		return
	await _tap(dlg, dlg.button_rect(i).get_center(), kind)


# ---- 跑 ----

func _run() -> void:
	TestEnv.isolate("tianqi_jinran_ui" if out_dir == "" else "tianqi_jinran_ui_shots")
	XMessageBox.auto = true
	var was := [J.ENABLED, XUiSkin.motion_override, J.ok_tape, XUiSkin.FORCE, XUiSkin.touch_override]
	J.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	_text()
	await _states()
	await _inputs()
	await _race()
	await _resume()
	await _card()
	await _hall()
	await _layout()
	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _shots()
	J.ENABLED = was[0]
	XUiSkin.motion_override = was[1]
	J.ok_tape = was[2]
	XUiSkin.FORCE = was[3]
	XUiSkin.touch_override = was[4]
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 词条说明：十条都有、没有漏填的括号、数字跟 jinran.json 走
func _text() -> void:
	for k in J.all_keys():
		for t in range(1, 5):
			var d := T.entry_desc(_e(k), t)
			_check("desc_%s_%d" % [k, t], d != "" and not d.contains("{") and d.contains(str(T.shown_amp(_e(k), t))), d)
	_check("desc_nong", T.entry_desc(_e("suiji", "nong"), 2).contains("175%"), T.entry_desc(_e("suiji", "nong"), 2))
	var breach: Dictionary = J.affix("suihen")
	var saved_amp: Array = breach.amp
	breach.amp = [220, 310, 350, 900]
	_check("desc_hit_cap", T.shown_amp(_e("suihen", "nong"), 4) == 650, T.shown_amp(_e("suihen", "nong"), 4))
	breach.amp = saved_amp
	_check("desc_dangzai_cap", T.shown_amp(_e("dangzai", "nong"), 4) == 50)
	var row: Dictionary = J.data().affixes.suiji
	var old: Array = row.amp
	row.amp = [31, 46, 61, 81]
	_check("desc_from_table", T.entry_desc(_e("suiji"), 1).contains("31%"))
	row.amp = old
	var src := ""
	for p in ["core/tianqi_jinran_text.gd", "ui/tianqi_jinran_page.gd", "ui/tianqi_jinran_choice.gd", "ui/tianqi_jinran_show.gd"]:
		for l in FileAccess.get_file_as_string("res://modes/xiyou/" + p).split("\n"):
			if not l.strip_edges().begins_with("#"):
				src += l.get_slice("##", 0) + "\n"
	_check("no_word_clash", not src.contains("异化"))


## 9.2 的状态
func _states() -> void:
	var s := _new()
	_check("bound", J.bound_item(s, A) != null and s.party.has(A), s.party)
	# 正常：蚀纹、残留一次（稿上的例子 50＋10）
	_put(s, {"tier": 2, "slots": [_e("suiji", "nong"), _e("dangzai"), null], "res": {"3": 1}})
	await _open(s)
	var t := _texts()
	_check("normal_rate", t.contains("成功率 60%（残留 +10%）"), t)
	_check("normal_cost", t.contains("136 / 20") and t.contains("下一步：异态"), t)
	_check("normal_fail", t.contains("失败：退回异痕，「挡灾」沉睡"), t)
	_check("normal_slots", t.contains("① 随击＋") and t.contains("攻击 175%") and t.contains("② 挡灾") and t.contains("③ 异构解锁"), t)
	_check("normal_buttons", _ids() == ["dip", "leave"] and page.buttons[0].text == "浸染" and not page.buttons[0].disabled, _ids())
	page.ask_dip()
	_check("normal_confirmation", page.dlg.title == "浸染至异态？" and page.dlg.body == "消耗异源 20，成功率 60%。失败将退回异痕，「挡灾」陷入沉睡。")
	page._close_dlg()
	_check("team_rows", page.tpl.list.items.size() == s.party.size() and str(page.tpl.list.items[0].right2) == "蚀纹", page.tpl.list.items)
	_check("currency", page.tpl.currencies == [["异源", "136"]], page.tpl.currencies)
	# 材料不足
	_put(s, {"tier": 2, "slots": [_e("suiji"), _e("dangzai"), null]}, 19)
	page.sync()
	_check("short_disabled", page.buttons[0].disabled and _texts().contains("19 / 20，不足"), _texts())
	var n0 := int(page.jin().n)
	page.press(0)
	_check("short_no_confirm", page.dlg == null and int(page.jin().n) == n0)
	# 有沉睡格
	_put(s, {"tier": 1, "slots": [_e("suiji"), null, null], "sleeping": _e("dangzai", "nong")})
	page.sync()
	t = _texts()
	_check("sleep_row", t.contains("② 挡灾＋　沉睡 · 升至蚀纹苏醒") and t.contains("失败：品阶不变"), t)
	var rows: Array = page.tpl.card.sections[0].rows
	_check("sleep_dim", bool(rows[1].get("dim", false)) and not bool(rows[0].get("dim", false)), rows)
	# 成功率到 100
	_put(s, {"tier": 2, "slots": [_e("suiji"), _e("dangzai"), null], "res": {"3": 5}})
	page.sync()
	t = _texts()
	_check("sure", t.contains("必定成功") and not t.contains("失败："), t)
	# 待二选一
	_put(s, {"tier": 2, "slots": [_e("suiji"), null, null], "pending": {"kind": "pick", "slot": 2, "old": _e("dangzai"), "cands": [_e("buzhu", "nong")]}})
	page.sync()
	_check("pending_buttons", _ids() == ["resume", "leave"] and _texts().contains("② 尚未选择"), _texts())
	_check("pending_row", str(page.tpl.list.items[0].right2) == "• 待选择" and page.tpl.list.items[0].right2_color == XUiSkin.SEL2_RED_TEXT)
	_check("pending_blocks", J.advance(s, A).has("error") and J.wash(s, A, 1).has("error"))
	# 满阶
	_put(s, {"tier": 4, "slots": [_e("suiji"), _e("dangzai"), _e("manying")], "wash_marks": 2})
	page.sync()
	t = _texts()
	_check("top", _ids() == ["wash", "leave"] and t.contains("强化　2 / 6") and not t.contains("下一步"), t)
	# 洗一条：轮次、洗痕
	page.press(0)
	await _frames()
	_check("wash_rows", page.mode == "wash" and page.tpl.list.items.map(func(r): return str(r.right2)) == ["剩余 3 次", "剩余 3 次", "剩余 3 次"], page.tpl.list.items)
	_check("wash_buttons", _ids() == ["wash_slot", "deepen", "team"] and page.buttons[1].disabled, _ids())
	page.tpl.list.select(1)
	page.wash(2)
	await _frames()
	_check("wash_pops", page.choice != null and page.choice.opts.size() == 1 + J.wash_cfg("cands", 3) and page.choice.cards.size() == 4)
	page.choice.later.emit()
	await _frames()
	_check("wash_later_team", page.mode == "team" and _ids()[0] == "resume" and J.pending(s, A) is Dictionary, _ids())
	page.press(0)
	await _frames()
	page.choice.picked.emit(0)
	await _frames()
	_check("wash_keep_old", page.jin().slots[1].key == "dangzai" and J.pending(s, A) == null)
	page.open_mode("wash")
	_check("wash_round_own", page.tpl.list.items.map(func(r): return str(r.right2)) == ["剩余 3 次", "剩余 2 次", "剩余 3 次"], page.tpl.list.items)
	_put(s, {"tier": 4, "slots": [_e("suiji"), _e("dangzai", "nong"), _e("manying")], "wash_marks": 6}, 39)
	page.sync(0)
	_check("wash_short_marks", _ids() == ["wash_slot", "deepen", "team"] and page.buttons[0].disabled and _texts().contains("39 / 40，不足") and _texts().contains("强化　已就绪"), [_ids(), _texts()])
	page.press(1)
	page.dlg.activate(0)
	await _frames()
	_check("deepen", page.jin().slots[0].tone == "nong" and int(page.jin().wash_marks) == 0 and _ids() == ["wash_slot", "deepen", "team"], page.jin())
	_put(s, {"tier": 4, "slots": [_e("suiji"), _e("dangzai", "nong"), _e("manying")], "wash_marks": 6})
	page.sync(1)
	_check("deepen_already", page.buttons[1].disabled, page.buttons)
	# 自选本命（艾坤）
	page.open_mode("team")
	page.tpl.list.select(s.party.find(3))
	await _frames()
	_check("pick_entry", page.actor_id == 3 and _ids() == ["pick", "leave"] and _texts().contains("未选本命"), [_ids(), _texts()])
	page.press(0)
	_check("pick_list", page.mode == "pick" and page.tpl.list.items.size() == (J.benming_row(3).pick as Array).size() and _ids() == ["pick_base", "team"], page.tpl.list.items.size())
	page.tpl.list.select(2)
	page.press(0)
	page.dlg.activate(0)
	await _frames()
	var got = J.bound_item(s, 3)
	_check("pick_done", got != null and int(got.base) == int(J.benming_row(3).pick[2]) and page.mode == "team" and page.actor_id == 3 and _ids()[0] == "dip", _ids())
	await _shut()
	# 打开就停在没挑完的人身上并弹出
	_put(s, {"tier": 4, "slots": [_e("suiji"), _e("dangzai"), _e("manying")]})
	var it2 = J.bound_item(s, 2)
	it2[J.FIELD] = J._norm({"tier": 2, "slots": [_e("suiji"), null, null], "pending": {"kind": "pick", "slot": 2, "old": _e("dangzai"), "cands": [_e("buzhu")]}})
	await _open(s)
	_check("open_pops", page.actor_id == 2 and page.choice != null and page.tpl.list.index == s.party.find(2), page.actor_id)
	_check("choice_texts", page.choice.cards[0].title == "挡灾" and str(page.choice.cards[0].subtitle).contains("沉睡") and page.choice.cards[1].title == "哺主")
	await _shut()


## 摆成：异痕＋第 2 格沉睡，磁带让这一次必成 → 出二选一
func _pick_scene() -> XState:
	var s := _new()
	_put(s, {"tier": 1, "slots": [_e("suiji"), null, null], "sleeping": _e("dangzai")})
	J.ok_tape = [0]
	return s


func _inputs() -> void:
	XUiSkin.motion_override = XUiSkin.Motion.FULL if "FULL" in XUiSkin.Motion.keys() else 0
	for kind in ["key", "pad"]:
		var s := _pick_scene()
		await _open(s)
		await _do("ok", kind)   # 列表 → 按钮
		_check(kind + "_to_card", page.tpl.focus == "card", page.tpl.focus)
		await _do("right", kind)
		_check(kind + "_right", page.tpl.card.button_index == 1, page.tpl.card.button_index)
		await _do("left", kind)
		await _do("ok", kind)
		_check(kind + "_confirm", page.dlg != null)
		await _do("back", kind)
		_check(kind + "_confirm_cancel", page.dlg == null and int(page.jin().tier) == 1)
		await _do("ok", kind)
		await _do("ok", kind)
		_check(kind + "_result_first", page.show_layer != null and int(page.jin().tier) == 2 and J.pending(s, A) is Dictionary and J.material_count(s) == 126, [page.show_layer != null, page.jin()])
		await _do("ok", kind)
		_check(kind + "_skip", page.show_layer != null and page.show_layer.finished())
		await _do("ok", kind)
		_check(kind + "_choice", page.show_layer == null and page.choice != null)
		await _do("right", kind)
		_check(kind + "_choice_right", page.choice != null and page.choice.index == 1)
		await _do("ok", kind)
		var want: Dictionary = J.pending(s, A).cands[0].duplicate() if J.pending(s, A) is Dictionary else {}
		await _do("ok", kind)
		_check(kind + "_chosen", page.choice == null and J.pending(s, A) == null and page.jin().slots[1] == want, [page.jin().slots, want])
		await _do("back", kind)
		_check(kind + "_back_list", page.tpl.focus == "list" and not page._done, page.tpl.focus)
		var n := [0]
		page.closed.connect(func(): n[0] += 1)
		await _do("down", kind)
		_check(kind + "_down", page.actor_id == int(s.party[1]), page.actor_id)
		await _do("back", kind)
		_check(kind + "_close", n[0] == 1, n)
		await _shut()
		# 洗一条
		s = _new()
		_put(s, {"tier": 4, "slots": [_e("suiji"), _e("dangzai"), _e("manying")]})
		await _open(s)
		for a in ["ok", "ok", "down", "ok", "ok", "ok"]:   # 牌 → 洗词条 → 第二格 → 牌 → 洗这一格 → 确认
			await _do(a, kind)
		_check(kind + "_wash", page.choice != null and int(J.pending(s, A).slot) == 2, [page.mode, page.tpl.focus])
		for a in ["left", "ok"]:
			await _do(a, kind)
		_check(kind + "_wash_last", page.choice.index == 3 and page.choice.dlg != null, page.choice.index)
		await _do("ok", kind)
		_check(kind + "_wash_done", J.pending(s, A) == null and page.choice == null and page.mode == "wash", page.mode)
		for a in ["back", "back", "back"]:
			if not page._done:
				await _do(a, kind)
		_check(kind + "_wash_out", page._done)
		await _shut()
	for kind in ["touch", "mouse"]:
		var s := _pick_scene()
		await _open(s)
		await _tap(page.tpl.list, page.tpl.list.cell_rect(1).get_center(), kind)
		_check(kind + "_row", page.actor_id == int(s.party[1]), page.actor_id)
		await _tap(page.tpl.list, page.tpl.list.cell_rect(0).get_center(), kind)
		await _tap_button("dip", kind)
		_check(kind + "_confirm", page.dlg != null)
		await _tap_dlg(page.dlg, 1, kind)
		await _tap_dlg(page.dlg, 1, kind)
		_check(kind + "_confirm_cancel", page.dlg == null and int(page.jin().tier) == 1)
		await _tap_button("dip", kind)
		await _tap_dlg(page.dlg, 0, kind)
		_check(kind + "_show", page.show_layer != null and int(page.jin().tier) == 2)
		if page.show_layer != null:
			await _tap(page.show_layer, Vector2(300, 300), kind)
		_check(kind + "_skip", page.show_layer != null and page.show_layer.finished())
		if page.show_layer != null:
			await _tap(page.show_layer, Vector2(300, 300), kind)
		_check(kind + "_choice", page.choice != null)
		if page.choice != null:
			await _tap(page.choice.later_button, page.choice.later_button.size / 2.0, kind)
			_check(kind + "_later", page.choice == null and _ids()[0] == "resume", _ids())
			await _tap_button("resume", kind)
			await _tap(page.choice.cards[1], page.choice.cards[1].button_rect(0).get_center(), kind)
			await _tap_dlg(page.choice.dlg, 0, kind)
		_check(kind + "_chosen", page.choice == null and J.pending(s, A) == null and page.jin().slots[1] is Dictionary, page.jin())
		var n := [0]
		page.closed.connect(func(): n[0] += 1)
		if kind == "touch" and page.tpl.back_button != null:
			await _tap(page.tpl.back_button, page.tpl.back_button.size / 2.0, kind)
		else:
			await _tap_button("leave", kind)
		_check(kind + "_close", n[0] == 1, n)
		await _shut()
		s = _new()
		_put(s, {"tier": 4, "slots": [_e("suiji"), _e("dangzai"), _e("manying")]})
		await _open(s)
		await _tap_button("wash", kind)
		await _tap(page.tpl.list, page.tpl.list.cell_rect(2).get_center(), kind)
		await _tap_button("wash_slot", kind)
		await _tap_dlg(page.dlg, 0, kind)
		_check(kind + "_wash", page.choice != null and int(J.pending(s, A).slot) == 3)
		if page.choice != null:
			await _tap(page.choice.cards[2], page.choice.cards[2].button_rect(0).get_center(), kind)
			await _tap_dlg(page.choice.dlg, 0, kind)
		_check(kind + "_wash_done", J.pending(s, A) == null and page.choice == null)
		await _tap_button("team", kind)
		_check(kind + "_wash_back", page.mode == "team", page.mode)
		await _shut()
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	# 失败反馈：蚀纹冲异态没成
	var s2 := _new()
	_put(s2, {"tier": 2, "slots": [_e("suiji"), _e("dangzai"), null]})
	J.ok_tape = [99]
	await _open(s2)
	page.dip()
	await _frames()
	var sh := page.show_layer
	_check("fail_show", sh != null and not sh.ok and sh.finished() and sh.lines == ["退回异痕", "② 挡灾沉睡", "下次成功率 60%"], sh.lines if sh != null else null)
	_check("fail_kept", int(page.jin().tier) == 1 and page.jin().sleeping.key == "dangzai")
	sh.press()
	await _frames()
	_check("fail_back", page.show_layer == null and page.choice == null and _texts().contains("沉睡"))
	await _shut()


## T603 R1 同帧混合输入：确认框已关（queue_free 要到帧末才真删）时，同帧的松手／按键不能再结算一次
func _mouse(dlg: XSkinConfirm, i: int, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = dlg.button_rect(i).get_center()
	e.pressed = down
	dlg._gui_input(e)


func _pad_a() -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.button_index = JOY_BUTTON_A
	e.pressed = true
	e.pressure = 1.0
	return e


func _key_enter() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.physical_keycode = KEY_ENTER
	e.pressed = true
	return e


func _layers() -> int:
	return page.get_children().filter(func(c): return c is XTianqiJinranShow and not c.is_queued_for_deletion()).size()


func _race() -> void:
	for kind in ["pad_touch", "mouse_key"]:
		var s := _new()
		_put(s, {"tier": 1, "slots": [null, null, null]}, 136)
		J.ok_tape = [99, 99, 99]
		await _open(s)
		var m0 := J.material_count(s)
		var n0 := int(page.jin().n)
		page.ask_dip()
		var dlg := page.dlg
		_mouse(dlg, 0, true)   # 手指／鼠标按在「再浸一次」上
		dlg.handle_input(_pad_a() if kind == "pad_touch" else _key_enter())   # 同一帧：手柄 A／键盘确认
		_mouse(dlg, 0, false)   # 同一帧松手
		dlg.activate(0)   # 旧框就算被别的路径又拨一下也不再出声
		await _frames()
		var cost := m0 - J.material_count(s)
		_check(kind + "_once", cost > 0 and int(page.jin().n) == n0 + 1, [cost, page.jin().n, n0])
		_check(kind + "_one_layer", _layers() == 1 and page.show_layer != null, _layers())
		_check(kind + "_dead", int(page.jin().n) == n0 + 1 and _layers() == 1)
		for _k in 2:
			if page.show_layer != null:
				page.show_layer.press()
		await _frames()
		_check(kind + "_out", page.show_layer == null and page.choice == null and _layers() == 0)
		page.ask_dip()
		await _frames()
		_check(kind + "_again", page.dlg != null and not page.dlg.is_queued_for_deletion())
		await _shut()


## 没挑就退：关窗口重开、存盘重读、没演完就拆页，候选都不变；再浸被挡；挑只结算一次
func _resume() -> void:
	var s := _pick_scene()
	await _open(s)
	page.dip()
	var p: Dictionary = J.pending(s, A).duplicate(true)
	var n := int(page.jin().n)
	await _shut()   # 演出没放完就没了（切走、拆页）
	await _open(s)
	_check("resume_reopen", page.choice != null and JSON.stringify(J.pending(s, A)) == JSON.stringify(p))
	page.choice.later.emit()
	await _frames()
	await _shut()
	var back := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState.current = back
	XTianqiSave.after_load(back)
	await _open(back)
	_check("resume_reload", page.choice != null and JSON.stringify(J._norm(J.pending(back, A) if J.pending(back, A) is Dictionary else {}).get("cands")) != "" and str(J.pending(back, A).cands[0].key) == str(p.cands[0].key) and str(J.pending(back, A).cands[0].tone) == str(p.cands[0].tone), J.pending(back, A))
	_check("resume_no_reroll", int(page.jin().n) == n and J.advance(back, A).has("error"), page.jin())
	page.choice.picked.emit(1)
	await _frames()
	_check("resume_choose_once", J.pending(back, A) == null and str(page.jin().slots[1].key) == str(p.cands[0].key) and J.choose(back, A, 0).has("error"), page.jin())
	await _shut()
	# 没存就关：同一份档再做一次，掷出同样的候选
	var s2 := _pick_scene()
	var d := JSON.stringify(s2.to_dict())
	var one = J.advance(s2, A).pending
	J.ok_tape = [0]
	var s3 := XState.from_dict(JSON.parse_string(d))
	XState.current = s3
	XTianqiSave.after_load(s3)
	var two = J.advance(s3, A).pending
	_check("resume_same_roll", one is Dictionary and two is Dictionary and str(one.cands) == str(two.cands), [one, two])


## 说明卡：品阶、词条、沉睡；开关关、普通法宝没有
func _card() -> void:
	var s := _new()
	_put(s, {"tier": 1, "slots": [_e("suiji", "nong"), null, null], "sleeping": _e("dangzai")})
	var it: Dictionary = J.bound_item(s, A)
	for pair in [["detail", XHelpCard.detail_rows(it, 300.0)], ["content", XHelpCard.content(it)]]:
		var t: Array = pair[1].map(func(r): return str(r[0]))
		_check("card_" + pair[0], t.any(func(x): return x.contains("品阶：异痕")) and t.any(func(x): return x.contains("器灵① 随击＋")) and t.any(func(x): return x.contains("② 挡灾") and x.contains("沉睡")), t)
	var dim: Array = T.card_rows(it).filter(func(r): return str(r[0]).contains("沉睡"))
	_check("card_dim", dim.size() == 1 and dim[0][2] == T.CARD_DIM and T.card_rows(it)[1][2] == T.CARD_TEXT, dim)
	var bag_card := XSkinItemPage.card_data(it)
	_check("card_overlay", bag_card.icon_overlay == XTianqiJinranArt.tier(1))
	var secs: Array = bag_card.sections
	# T907：装备卡各节不写小标题，品阶、器灵在能力那一节
	_check("card_section", secs.any(func(x): return x.get("kv_rows", []).any(func(r): return str(r.text).contains("品阶"))) and secs.any(func(x): return x.get("kv_rows", []).any(func(r): return str(r.text).contains("随击"))), secs)
	J.ENABLED = false
	_check("overlay_off", XTianqiJinranArt.overlay(it, s) == null)
	_check("card_off", T.card_rows(it).is_empty() and not XHelpCard.detail_rows(it, 300.0).any(func(r): return str(r[0]).contains("器灵")))
	J.ENABLED = true
	var plain: Dictionary = it.duplicate(true)
	plain.erase(J.FIELD)
	plain.instanceId = "x"
	_check("card_plain", T.card_rows(plain).is_empty() and XTianqiJinranArt.overlay(plain, s) == null)
	_check("overlay_xiyou", XTianqiJinranArt.overlay(it, XState.new_game_blank()) == null)


func _hall_ev() -> Variant:
	for ev in XDB.map(4).get("events", []):
		if ev is Dictionary and int(ev.id) == XTianqiJinranPool.EVENT_ID:
			return ev
	return null


func _map(s: XState) -> XMapScene:
	s.map_id = 4
	s.x = XTianqiJinranPool.CELL.x
	s.y = XTianqiJinranPool.CELL.y + 1
	var map := XMapScene.new()
	add_child(map)
	for _f in 300:
		await get_tree().process_frame
		if map.player != null and map.map_id == 4 and not map.busy:
			break
	return map


func _hall_event(map: XMapScene) -> MVEvent:
	for e in map.events:
		if e.event_id == XTianqiJinranPool.EVENT_ID:
			return e
	return null


func _hall() -> void:
	var raw: Dictionary = XDB.load_json("maps/Map004.json")
	var C := XTianqiJinranPool.CELL
	_check("hall_cell_free", not raw.events.any(func(e): return e is Dictionary and int(e.x) == C.x and int(e.y) == C.y))
	# 开关关：启封档也没有
	J.ENABLED = false
	var s := _new()
	_check("hall_off", _hall_ev() == null and not XTianqiJinranPool.keep_event(4, 83) and not XTianqiJinranPool.intercepts(s, 4, 83))
	var map := await _map(s)
	_check("hall_off_map", _hall_event(map) == null)
	remove_child(map)
	map.free()
	# 西游档：开关开着也没有
	J.ENABLED = true
	var x := XState.new_game_blank()
	XState.current = x
	_check("hall_xiyou", _hall_ev() == null and not XTianqiJinranPool.keep_event(4, 83) and not XTianqiJinranPool.intercepts(x, 4, 83))
	# 启封＋开关开
	s = _new()
	_check("hall_on", _hall_ev() is Dictionary and XTianqiJinranPool.keep_event(4, 83))
	map = await _map(s)
	var ev := _hall_event(map)
	_check("hall_event", ev != null and map.map_id == 4 and not map.busy, [map.busy])
	if ev != null:
		_check("hall_reach", ev.page_index == 0 and ev.grid == C and ev._tex != null and ev._tex.get_size() == Vector2(144, 96))
		_put(s, {"tier": 1, "slots": [_e("suiji"), null, null], "sleeping": _e("dangzai")})
		J.ok_tape = [0]
		map.player.direction = 8
		await _do("ok", "key")   # 站在池子下面朝上按确定
		await _frames(5)
		var pages := map._scene_pages.filter(func(q): return is_instance_valid(q) and q is XTianqiJinranPage)
		_check("hall_open", pages.size() == 1 and map.busy, pages.size())
		if pages.size() == 1:
			var pg: XTianqiJinranPage = pages[0]
			XPlatform.force_mobile = true
			XSave.remove_auto()
			pg.dip()
			_check("hall_saved_first", pg.show_layer != null and pg.save_log == ["checkpoint:jinran"] and XSave.exists_auto(), [pg.save_log, XAutoSave.last_result])
			_check("hall_pause", XAutoSave.on_pause(map).begins_with("skip"))   # 切后台那一下被事件挡住，靠上面那次
			if XSave.exists_auto():
				var d: Dictionary = JSON.parse_string(str(XSave.read_file(XSave.auto_path()).text))
				var b := XState.from_dict(d)
				var keep := XState.current
				XState.current = b
				_check("hall_saved_pending", J.pending(b, A) is Dictionary and str(J.pending(b, A).cands) == str(J.pending(keep, A).cands), J.pending(b, A))
				XState.current = keep
			XPlatform.force_mobile = null
			XSave.remove_auto()
			pg.close()
			await _frames(5)
			_check("hall_close", not map.busy and not map.scene_page_open() and map.player.grid == C + Vector2i(0, 1))
	remove_child(map)
	map.free()
	await _frames()


## 不溢出、按钮够大：16:9、20:9、手机小窗口；字号 130%
func _layout() -> void:
	var s := _new()
	_put(s, {"tier": 4, "slots": [_e("dangzai", "nong"), _e("canguang", "nong"), _e("juyi")], "wash_marks": 6})
	for sz in [Vector2i(1280, 720), Vector2i(1600, 720), Vector2i(844, 390)]:
		get_window().size = sz
		await _frames(3)
		await _open(s)
		for m in ["team", "wash"]:
			page.open_mode(m)
			await _frames(2)
			_fits("%s_%s" % [sz, m])
		page.wash(3)
		await _frames(3)
		var view := page.get_viewport_rect()
		_check("choice_fits_%s" % sz, page.choice.cards.all(func(c): return view.encloses(c.get_global_rect()) and c.natural_height(c.size.x) <= c.size.y and c.button_rect(0).size.y >= 60.0) and view.encloses(page.choice.later_button.get_global_rect()),
			page.choice.cards.map(func(c): return [c.get_global_rect(), c.natural_height(c.size.x)]))
		page.choice.picked.emit(0)
		await _shut()
		_put(s, {"tier": 4, "slots": [_e("dangzai", "nong"), _e("canguang", "nong"), _e("juyi")], "wash_marks": 6})
	get_window().size = Vector2i(1280, 720)
	await _frames(3)
	# 设置里选了「原版」界面：这页照样能开、能走完
	var en := XUiSkin.ENABLED
	XUiSkin.ENABLED = false
	_put(s, {"tier": 2, "slots": [_e("suiji"), _e("dangzai"), null]})
	J.ok_tape = [0]
	await _open(s)
	_fits("原版界面")
	if out_dir != "" and DisplayServer.get_name() != "headless":
		DirAccess.make_dir_recursive_absolute(out_dir.path_join("16x9"))
		await _snap("16x9/20_设置选原版界面")
	page.dip()
	await _frames()
	page.show_layer.press()
	await _frames()
	_check("old_skin_dip", int(page.jin().tier) == 3 and page.show_layer == null)
	await _shut()
	XUiSkin.ENABLED = en
	# 字号 130%：牌放不下时折起来能展开，不裁字、不压按钮
	XFontScale.set_value("global", 130)
	_put(s, {"tier": 4, "slots": [_e("dangzai", "nong"), _e("canguang", "nong"), _e("juyi")], "wash_marks": 6})
	await _open(s)
	page.open_mode("wash")
	await _frames()
	_check("font130", XUiSkin.font_mult() > 1.0 and (page.tpl.card.natural_height(page.tpl.card.size.x) <= page.tpl.card.size.y or page.tpl.card.can_expand()), [XUiSkin.font_mult(), page.tpl.card.natural_height(page.tpl.card.size.x)])
	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _snap("16x9/21_字号放大")
	XFontScale.set_value("global", 100)
	await _shut()


func _fits(tag: String) -> void:
	var view := page.get_viewport_rect()
	var c := page.tpl.card
	var rects := [c.get_global_rect(), page.tpl.list.get_global_rect(), page.tpl.layout.left.get_global_rect()]
	_check("fits_" + tag, rects.all(func(r): return view.encloses(r)), [view, rects])
	_check("no_overlap_" + tag, not rects[0].intersects(rects[1]) and not rects[1].intersects(rects[2]), rects)
	_check("card_full_" + tag, c.natural_height(c.size.x) <= c.size.y, [c.natural_height(c.size.x), c.size.y])
	_check("buttons_big_" + tag, range(c.buttons.size()).all(func(i): return c.button_rect(i).size.y >= 60.0 and c.button_rect(i).size.x >= 100.0))


# ---- 拍图 ----

func _snap(name: String) -> void:
	await _frames(6)
	for n in get_tree().root.find_children("*", "", true, false):   # 测试开局顺带弹的成就提示不拍进去
		if n is XSkinNoticeLane or n is XAchievementPopup:
			n.visible = false
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _shots() -> void:
	var base := out_dir
	for k in ["16x9", "手机横屏"]:
		out_dir = base.path_join(k)
		DirAccess.make_dir_recursive_absolute(out_dir)
		get_window().size = Vector2i(1280, 720) if k == "16x9" else Vector2i(1600, 720)
		XUiSkin.touch_override = 0 if k == "16x9" else 1
		XUiSkin.input_mode = XUiSkin.InputMode.KEYBOARD
		await _frames(4)
		await _shot_set()


func _shot_set() -> void:
	var s := _new()
	_put(s, {"tier": 2, "slots": [_e("suiji", "nong"), _e("dangzai"), null], "res": {"3": 1}})
	await _open(s)
	await _snap("01_正常")
	page.press(0)
	await _snap("02_浸染确认")
	page._close_dlg()
	_put(s, {"tier": 2, "slots": [_e("suiji", "nong"), _e("dangzai"), null]}, 12)
	page.sync()
	await _snap("03_异源不够")
	_put(s, {"tier": 2, "slots": [_e("suiji", "nong"), _e("dangzai"), null], "res": {"3": 5}})
	page.sync()
	await _snap("04_必成")
	_put(s, {"tier": 2, "slots": [_e("suiji", "nong"), _e("dangzai"), null], "res": {"3": 1}})
	J.ok_tape = [99]
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	page.sync()
	page.dip()
	await _snap("05_浸染失败")
	page.show_layer.press()
	await _snap("06_有沉睡格")
	J.ok_tape = [0]
	page.dip()
	await _snap("07_浸染成功")
	page.show_layer.press()
	await _frames()
	page.choice.select(1)
	await _snap("08_二选一")
	page.choice.ask()
	await _snap("09_二选一确认")
	page.choice._close_dlg()
	page.choice.later.emit()
	await _snap("10_没挑完")
	_put(s, {"tier": 4, "slots": [_e("suiji", "nong"), _e("dangzai"), _e("manying")], "wash_marks": 2}, 136)
	page.sync()
	await _snap("11_满阶")
	page.open_mode("wash")
	page.wash(2)
	page.choice.later.emit()
	await _frames()
	page._pop_pending()
	await _snap("12_洗一条挑")
	page.choice.picked.emit(0)
	page.open_mode("wash")
	page.tpl.list.select(1)
	await _snap("13_重洗词条")
	_put(s, {"tier": 4, "slots": [_e("suiji", "nong"), _e("dangzai"), _e("manying")], "wash_marks": 6})
	page.sync()
	await _snap("14_洗痕满")
	page.open_mode("team")
	page.tpl.list.select(s.party.find(3))
	await _snap("15_没选本命")
	page.press(0)
	await _snap("16_选本命")
	await _shut()
	# 演出当中的一帧
	s = _pick_scene()
	await _open(s)
	XUiSkin.motion_override = XUiSkin.Motion.FULL if "FULL" in XUiSkin.Motion.keys() else 0
	page.dip()
	page.show_layer.set_process(false)
	page.show_layer.t = 0.85
	page.show_layer.queue_redraw()
	await _snap("17_演出中")
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	await _shut()
	# 说明卡：详情牌与浮层
	s = _new()
	_put(s, {"tier": 1, "slots": [_e("suiji", "nong"), null, null], "sleeping": _e("dangzai")})
	var bg := ColorRect.new()
	bg.color = Color("15131a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var c := XSkinCard.new()
	c.position = Vector2(60, 60)
	c.size = Vector2(336, 596)
	bg.add_child(c)
	c.setup(XSkinItemPage.card_data(J.bound_item(s, A)))
	var c2 := XSkinCard.new()
	c2.position = Vector2(460, 60)
	c2.size = Vector2(336, 596)
	bg.add_child(c2)
	J.ENABLED = false
	c2.setup(XSkinItemPage.card_data(J.bound_item(s, 2) if J.bound_item(s, 2) != null else s.actor(A).raw_equip_list().filter(func(e): return e is Dictionary and e.get(J.FIELD) is Dictionary)[0]))
	J.ENABLED = true
	await _snap("18_说明卡_左有浸染右关开关")
	remove_child(bg)
	bg.queue_free()
	# 大厅
	var map := await _map(s)
	map.player.direction = 8
	await _frames(240)   # 等地图名淡出
	await _snap("19_大厅黑池")
	remove_child(map)
	map.free()
	await _frames()
