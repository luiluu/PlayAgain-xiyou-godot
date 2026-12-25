extends Node
## T893 返修：真战斗里点技能列表和状态说明，事件全走 Input.parse_input_event（触屏一次点按＝模拟鼠标＋触屏两份，push_input 测不出来）。
## - 点当前行：启封新皮肤、西游档新皮肤、西游档老列表，鼠标和触屏都选得中，而且一次点按只选一回；点别的行只换行不出招。
## - 触屏点状态名：说明打得开、不会同帧又关掉；再点一次才关；开着时点列表只关说明；两指点一下不会连列表一起退掉。
## - 按住当前行拖一段：列表滚动、松手不出招；老列表本来就不拖，按下即选，照旧。双击只出一次，长按松手照旧算点。
## - 装备页展开的详情：触屏点开状态名不会同帧又关；键盘 I、手柄 R3 能聚焦、换、打开，取消先关说明、再退焦点，不把详情也收了。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit
var b
var picked := []


func _ready() -> void:
	kit = Kit.new("xiyou_skill_list_tap")
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func _mouse(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = get_tree().root.get_final_transform() * p
	e.global_position = e.position
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(e)


func _touch(p: Vector2, down: bool, idx := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.pressed = down
	e.position = get_tree().root.get_final_transform() * p
	Input.parse_input_event(e)


func _tap(p: Vector2, touch: bool) -> void:
	var f := _touch if touch else _mouse
	f.call(p, true)
	await _frames(2)
	f.call(p, false)
	await _frames(4)


## 第 i 行的点按位置（画布坐标）
func _row(i: int) -> Vector2:
	var l = b.list_win
	for y in range(0, int(l.size.y) + 200, 4):
		for x in [30.0, 80.0]:
			if l._hit(l.position + Vector2(x, y)) == i:
				return (l.get_parent() as CanvasItem).get_global_transform() * (l.position + Vector2(x, y + 6))
	return Vector2(-1, -1)


func _battle(s: XState, aid: int, sid: int) -> Array:
	var a := s.actor(aid)
	a.mp = float(a.mmp)
	a.tp = 100
	XMessageBox.auto = true
	b = XBattleScene.new()
	b.setup(2, true, false, XDB.map(5))
	add_child(b)
	for _i in 900:
		if b.cmd_win != null:
			break
		await get_tree().process_frame
	XMessageBox.auto = false
	await _frames(6)
	b.cmd_win.active = false
	b.cmd_win.visible = false
	b._active = a
	picked.clear()
	b._picked.connect(func(v): picked.append(v))
	return b.logic.battle_skills(a).filter(func(x): return int(x.stypeId) == int(XDB.rec("Skills", sid).stypeId))


func _open(a: XActor, list: Array, at := 0) -> void:
	if b.list_win != null:
		b._close_list()
		await _frames(3)
		b._picked.emit("cancel")
		await _frames(3)
	XSkinBattle.help_open = true  # 每场开战会重置
	b._pick_from_list(a, list, false, at)
	await _frames(8)
	picked.clear()


func _list_case(tag: String, a: XActor, list: Array) -> void:
	for touch in [false, true]:
		var who := "%s_%s" % [tag, "touch" if touch else "mouse"]
		await _open(a, list)
		await _tap(_row(0), touch)
		_check(who + "_current_row_picks_once", picked.size() == 1 and picked[0] is Dictionary and int(picked[0].id) == int(list[0].id), [picked.size(), _row(0) if b.list_win != null else null])
		await _open(a, list)
		if list.size() > 1:
			await _tap(_row(1), touch)
			_check(who + "_other_row_only_moves", picked.is_empty() and b.list_win != null and b.list_win.index == 1, [picked.size(), b.list_win.index if b.list_win != null else -1])


## 按住当前行（第 0 行）往上拖 60：能滚的列表滚、不出招；老列表照旧按下即选
func _drag_case(tag: String, a: XActor, list: Array, old := false) -> void:
	for touch in [false, true]:
		var who := "%s_%s" % [tag, "touch" if touch else "mouse"]
		await _open(a, list)
		var top0: int = b.list_win.top
		var p := _row(0)
		var f := _touch if touch else _mouse
		f.call(p, true)
		await _frames(2)
		for i in range(1, 7):
			_move(p + Vector2(0, -10.0 * i), Vector2(0, -10.0), touch)
			await _frames(1)
		var moved: bool = b.list_win != null and b.list_win.top > top0
		f.call(p + Vector2(0, -60), false)
		await _frames(4)
		if old:
			_check(who + "_drag_old_list_unchanged", picked.size() == 1 and not moved, [picked.size(), moved])
			continue
		_check(who + "_drag_scrolls", moved, [top0, b.list_win.top if b.list_win != null else null, list.size()])
		_check(who + "_drag_release_no_cast", picked.is_empty() and b.list_win != null, picked.size())
		await _open(a, list)
		p = _row(0)
		await _tap(p, touch)
		await _tap(p, touch)
		_check(who + "_double_tap_picks_once", picked.size() == 1, picked.size())
		await _open(a, list)
		p = _row(0)
		f.call(p, true)
		await _frames(30)
		f.call(p, false)
		await _frames(4)
		_check(who + "_long_press_picks_once", picked.size() == 1, picked.size())
		# T893 第五轮 P3-1：按下当前行后纯水平拖出列表外松手，不选中也不出招
		await _open(a, list)
		p = _row(0)
		f.call(p, true)
		await _frames(2)
		for i in range(1, 6):
			_move(p + Vector2(-50.0 * i, 0.0), Vector2(-50.0, 0.0), touch)
			await _frames(1)
		f.call(p + Vector2(-250.0, 0.0), false)
		await _frames(4)
		_check(who + "_horiz_drag_out_no_cast", picked.is_empty() and b.list_win != null, picked.size())


func _move(p: Vector2, rel: Vector2, touch: bool) -> void:
	var xf := get_tree().root.get_final_transform()
	if touch:
		var d := InputEventScreenDrag.new()
		d.position = xf * p
		d.relative = xf.basis_xform(rel)
		Input.parse_input_event(d)
		return
	var e := InputEventMouseMotion.new()
	e.position = xf * p
	e.global_position = e.position
	e.relative = xf.basis_xform(rel)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(e)


func _press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


func _pad(btn: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = btn
		e.pressed = down
		Input.parse_input_event(e)
		await _frames(2)


## 找一件 a 穿得上、展开详情里至少有两个状态名的装备：[栏位, 装备]
func _state_gear(a: XActor, slots: Array) -> Array:
	for kind in ["weapon", "armor"]:
		for id in range(900, 4400):
			var rec := XGear.template(kind, id)
			if rec.is_empty() or str(rec.get("name", "")) == "":
				continue
			var slot := slots.find_custom(func(x): return XEquipment.fits(a, int(x), rec))
			if slot < 0:
				continue
			var hints := XTianqiStateTip.extract_hints(rec)
			var n := 0
			for r in XSkinTemplatePage.help_rows(XHelpCard.detail_rows(rec, 300.0)).slice(0, 9):
				n += XTianqiStateTip.find_spans(XStatText.show(str(r.text)), hints).size()
			if n >= 2:
				return [int(slots[slot]), rec]
	return []


func _gear_case(s: XState) -> void:
	var a: XActor = s.members()[0]
	var page := XEquipScene.new()
	var closed := [0]
	page.closed.connect(func(): closed[0] += 1)
	add_child(page)
	await _frames(4)
	var got := _state_gear(a, page.slot_view())
	_check("gear_found", not got.is_empty(), page.slot_view())
	print("GEAR ", got[1].get("id") if not got.is_empty() else null, " ", Time.get_ticks_msec())
	if got.is_empty():
		page.queue_free()
		return
	s.gear.append(got[1])
	XEquipment.change(s, a, int(got[0]), got[1])
	page._slot = int(got[0])
	page._refresh()
	await _frames(3)
	await _press(KEY_Y)
	await _frames(4)
	var d: XSkinGearDetail = page.skin.detail
	var hits := d.state_hits()
	_check("gear_detail_has_states", page.skin.expanded and hits.size() >= 2, [got[1].name, hits.size()])
	if hits.size() < 2:
		page.queue_free()
		return
	var tip: XSkinCard = d._state_card_host
	for touch in [false, true]:
		var who := "gear_touch" if touch else "gear_mouse"
		var p: Vector2 = d.body.get_global_transform() * (hits[0].rect as Rect2).get_center()
		await _tap(p, touch)
		_check(who + "_state_opens", tip.open_state_id() == int(hits[0].state_id), tip.open_state_id())
		await _tap(p, touch)
		_check(who + "_again_closes", tip.open_state_id() == 0 and page.skin.expanded, tip.open_state_id())
	for pad in [false, true]:
		var who := "gear_r3" if pad else "gear_key_i"
		if pad:
			await _pad(JOY_BUTTON_RIGHT_STICK)
		else:
			await _press(KEY_I)
		_check(who + "_focuses", tip.state_focus() == 0 and tip.open_state_id() == 0, tip.state_focus())
		await _press(KEY_DOWN)
		_check(who + "_moves", tip.state_focus() == 1 and d.scroll == 0.0, [tip.state_focus(), d.scroll])
		await _press(KEY_ENTER)
		_check(who + "_opens", tip.open_state_id() == int(hits[1].state_id), tip.open_state_id())
		await _press(KEY_ESCAPE)
		_check(who + "_cancel_closes_tip", tip.open_state_id() == 0 and tip.state_focus() == 1 and page.skin.expanded, [tip.open_state_id(), tip.state_focus()])
		await _press(KEY_ESCAPE)
		_check(who + "_cancel_leaves_focus", tip.state_focus() == -1 and page.skin.expanded and closed[0] == 0, tip.state_focus())
	await _press(KEY_I)
	d.choose(1)
	_check("gear_tab_clears_focus", tip.state_focus() == -1, tip.state_focus())
	d.choose(0)
	await _press(KEY_ESCAPE)
	_check("gear_cancel_folds_detail", not page.skin.expanded and closed[0] == 0, page.skin.expanded)
	page.queue_free()
	await _frames(4)


## 同一栏技能凑够一页以上，才滚得动
func _learn_many(a: XActor) -> void:
	var st := int(XDB.rec("Skills", 504).stypeId)
	var n := 0
	for id in range(100, 3000):
		var r := XDB.rec("Skills", id)
		if n < 16 and int(r.get("stypeId", 0)) == st and str(r.get("name", "")) != "" and not a.skill_ids.has(id):
			a.learn_skill(id)
			n += 1


func _close() -> void:
	b.queue_free()
	await _frames(4)


func _run() -> void:
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var s := XTianqi.start_new_game(3, "jianxian", [1, 2, 14])
	XTianqi.take_pending()
	for aid in [1, 2, 14]:
		XTianqi._joining = true
		s.add_actor(aid)
		XTianqi._joining = false
	XState._become_current(s)
	XUiSkin.FORCE = true
	var a := s.actor(2)
	a.change_level_mv(80)
	for x in [504, 102, 161]:
		a.learn_skill(x)
	var list: Array = await _battle(s, 2, 504)
	await _list_case("qifeng", a, list)
	await _state_case(a, list)
	await _close()
	await _gear_case(s)
	_learn_many(a)
	list = await _battle(s, 2, 504)
	await _drag_case("qifeng", a, list)
	await _close()
	# 西游档：新皮肤、老列表
	for skin in [true, false]:
		var x := XState.new_game(3, 2, [])
		XState._become_current(x)
		XUiSkin.FORCE = skin
		var y := x.actor(2)
		y.change_level_mv(80)
		for k in [504, 102, 161]:
			y.learn_skill(k)
		var l2: Array = await _battle(x, 2, 504)
		_check("xiyou_%s_kind" % ("skin" if skin else "old"), not XTianqi.active(x) and (b.logic != null), null)
		await _list_case("xiyou_skin" if skin else "xiyou_old", y, l2)
		if skin:
			var foot: String = b.list_win.foot_text() if b.list_win != null else ""
			if b.list_win == null:
				await _open(y, l2)
				foot = b.list_win.foot_text()
			_check("xiyou_foot_word_kept", not foot.contains("用后剩"), foot)
		await _close()
		_learn_many(y)
		l2 = await _battle(x, 2, 504)
		await _drag_case("xiyou_skin" if skin else "xiyou_old", y, l2, not skin)
		await _close()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, "" if r.passed else " " + JSON.stringify(r.detail).left(400))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	kit.teardown()
	get_tree().quit(0 if passed == results.size() else 1)


func _state_case(a: XActor, list: Array) -> void:
	var at := list.find_custom(func(x): return int(x.id) == 504)
	for touch in [false, true]:
		var who := "touch" if touch else "mouse"
		await _open(a, list, at)
		var card = b.help_card.skin_card
		var hits: Array = card.state_hits()
		_check(who + "_has_state_name", not hits.is_empty())
		if hits.is_empty():
			return
		var p: Vector2 = card.get_global_transform() * (hits[0].rect as Rect2).get_center()
		await _tap(p, touch)
		_check(who + "_state_opens", card.open_state_id() == int(hits[0].state_id), card.open_state_id())
		await _tap(p, touch)
		_check(who + "_state_again_closes", card.open_state_id() == 0, card.open_state_id())
		await _tap(p, touch)
		await _tap(_row(at), touch)
		_check(who + "_row_only_closes_tip", card.open_state_id() == 0 and picked.is_empty() and b.list_win != null, picked.size())
		await _tap(_row(at), touch)
		_check(who + "_row_then_picks", picked.size() == 1 and picked[0] is Dictionary, picked.size())
	await _open(a, list, at)
	var c2 = b.help_card.skin_card
	var h: Dictionary = c2.state_hits()[0]
	await _tap(c2.get_global_transform() * (h.rect as Rect2).get_center(), true)
	var q := _row(at)
	_touch(q, true, 0)
	_touch(q + Vector2(60, 0), true, 1)
	await _frames(2)
	_touch(q + Vector2(60, 0), false, 1)
	_touch(q, false, 0)
	await _frames(4)
	_check("two_fingers_only_closes_tip", c2.open_state_id() == 0 and picked.is_empty() and b.list_win != null, [c2.open_state_id(), picked.map(func(v): return str(v).left(30))])
