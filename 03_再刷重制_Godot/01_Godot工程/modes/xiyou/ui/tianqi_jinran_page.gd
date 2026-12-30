class_name XTianqiJinranPage
extends Control
## 【cc·天启篇·未经审查】异源池窗口（T603 J5；设计稿 天启篇_法宝浸染_v0.5 第九节）。大厅黑池（XTianqiJinranPool）打开。只管启封。
## 套模板页 XSkinTemplatePage：左＝黑池和选中那人的法宝（正式美术），中＝队伍，右＝详情牌（品阶、三格词条、下一步要多少／几成／失败怎样）＋两枚按钮。
## 三种列表（mode）：
##   team  队伍。按钮：浸染／继续选择（有待选时）／洗词条（异构）／选本命（自选的几人，还没选）＋离开；
##   wash  异构之后三格词条，分别显示剩余次数。按钮：重洗／强化／返回；
##   pick  可作为本命的候选。
## 盖在上面的：确认框（XSkinConfirm）、演出（XTianqiJinranShow）、挑词条（XTianqiJinranChoice）。
## 次序：XTianqiJinran 一次调用结算完 → 手机上当场写一次自动存档（XAutoSave.checkpoint；黑池是事件里开的，切后台那一下不会存，所以这里先存）→ 才放演出。
## 待选在存档里：打开窗口时谁有没挑完的就先停在谁身上、直接弹出来；挑完之前这人不能再浸、不能洗。
## 规则全在 XTianqiJinran，本页不掷、不算、不写存档字段。

signal closed

const BTN_H := 64.0
const ROW_H := 64

var host
var s: XState
var mode := "team"
var actor_id := 0
var tpl: XSkinTemplatePage
var pool: Control
var dlg: XSkinConfirm
var show_layer: XTianqiJinranShow
var choice: XTianqiJinranChoice
var buttons: Array = []      # 牌上按钮 [{id, text, primary, disabled}]
## 测试用：每次结算后存档检查点的结果
var save_log: Array = []
var _done := false
var _syncing := false


func setup(h, state: XState) -> void:
	host = h
	s = state


func _ready() -> void:
	name = "JinranPage"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = XUiSkin.theme()
	tpl = XSkinTemplatePage.new()
	tpl.title = "异源池"
	tpl.show_ring = false
	tpl.focus = "list"
	tpl.left_w = 290.0
	tpl.right_w = 452.0
	tpl.columns = 1
	tpl.row_height = ROW_H
	add_child(tpl)
	tpl.card.button_h = BTN_H
	tpl.card.fold = true
	tpl.list.icon_size = 40
	tpl.list.empty_center = true
	pool = Control.new()
	pool.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pool.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pool.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pool.draw.connect(_draw_left)
	tpl.layout.left.add_child(pool)
	tpl.item_changed.connect(_on_item)
	tpl.item_activated.connect(func(_i):
		if not buttons.is_empty():
			XSound.system(1)
			tpl.set_focus("card")
			_hints())
	tpl.card_button.connect(press)
	tpl.back.connect(_back)
	tpl.cancelled.connect(func(f):
		if f == "card":
			XSound.system(2)
		_hints.call_deferred())
	var ids := members()
	actor_id = int(ids[0]) if not ids.is_empty() else 0
	for id in ids:
		if XTianqiJinran.pending(s, int(id)) is Dictionary:
			actor_id = int(id)
			break
	open_mode("team")
	_pop_pending()


# ---- 数据 ----

func members() -> Array:
	return s.party.duplicate()


func item() -> Variant:
	return XTianqiJinran.bound_item(s, actor_id)


func jin() -> Dictionary:
	return XTianqiJinran.state_of(item())


## 这人没有能浸的本命时说一句：要自选、存在仓库里、没有
func missing_text(id: int) -> String:
	if not XTianqiJinran.pick_options(s, id).is_empty():
		return "未选本命"
	if XTianqiJinran._bound_alive(s, id) != null or XTianqiJinran._bound_source(s, id) != null:
		return "本命在仓库"
	return "无本命法宝"


func rows() -> Array:
	match mode:
		"wash":
			var out := []
			for r in XTianqiJinranText.slots(jin()):
				out.append({"text": "%s %s" % [XTianqiJinranText.SLOT_MARK[int(r.slot) - 1], XTianqiJinranText.entry_name(r.entry)],
					"right2": "剩余 %d 次" % XTianqiJinran.round_left(s, actor_id, int(r.slot))})
			return out
		"pick":
			return XTianqiJinran.pick_options(s, actor_id).map(func(b):
				var rec := XDB.rec("Armors", int(b))
				return {"text": str(rec.get("name", "")), "icon": int(rec.get("iconIndex", 0))})
	return members().map(func(id):
		var it = XTianqiJinran.bound_item(s, int(id))
		var row := {"text": s.actor(int(id)).display_name(), "sub": "", "icon": 0}
		if it == null:
			row.right2 = missing_text(int(id))
			row.color = XUiSkin.TEXT_3
			return row
		var j := XTianqiJinran.state_of(it)
		row.icon = int(it.get("iconIndex", 0))
		row.icon_overlay = XTianqiJinranArt.overlay(it, s)
		row.sub = str(it.get("name", ""))
		if j.get("pending") is Dictionary:
			row.right2 = "• 待选择"
			row.right2_color = XUiSkin.SEL2_RED_TEXT
		else:
			row.right2 = XTianqiJinran.tier_name(int(j.tier))
			row.right2_color = XTianqiJinranText.tier_color(int(j.tier))
		return row)


# ---- 换列表 ----

func open_mode(m: String) -> void:
	mode = m
	tpl.list_title = {"team": "队伍", "wash": "选择词条", "pick": "选择本命法宝"}[m]
	tpl.list.right2_w = 170.0 if m == "wash" else 110.0
	tpl.set_focus("list")
	sync(maxi(members().find(actor_id), 0) if m == "team" else 0)


## 重画整页；index＝列表停哪行（-1 原地）
func sync(index := -1) -> void:
	_syncing = true
	tpl.currencies = [[XTianqiJinran.MATERIAL_NAME, XSkinTemplatePage._group(XTianqiJinran.material_count(s))]]
	tpl.set_items(rows(), index if index >= 0 else tpl.list.index)
	_syncing = false
	tpl.top_layer.queue_redraw()
	sync_card()


func sync_card() -> void:
	var d := _card()
	for sec in d.get("sections", []):   # 手机上看得清：比一般详情牌大一号
		if mode != "pick" and not sec.has("size"):
			sec["size"] = XUiSkin.FS_AUX_MAX
	buttons = d.get("buttons", [])
	if buttons.is_empty() and tpl.focus == "card":
		tpl.set_focus("list")
	if tpl.focus == "card":
		d["button_index"] = clampi(tpl.card.button_index, 0, buttons.size() - 1)
	tpl.set_card(d)
	pool.queue_redraw()
	_hints()


func _on_item(i: int) -> void:
	if _syncing:
		return
	XSound.system(0)
	if mode == "team" and i >= 0 and i < members().size():
		actor_id = int(members()[i])
	sync_card()


func _hints() -> void:
	if tpl == null or _done:
		return
	match tpl.focus:
		"card":
			tpl.set_hint_list([["←→", "切换按钮"], ["确定", "确认"], ["取消", "返回列表"]])
		_:
			tpl.set_hint_list([["↑↓", "切换角色" if mode == "team" else "切换词条"], ["确定", "选择"], ["取消", "离开" if mode == "team" else "返回"]])


# ---- 右牌 ----

func _card() -> Dictionary:
	match mode:
		"wash":
			return _wash_card()
		"pick":
			return _pick_card()
	var it = item()
	if it == null:
		var a := s.actor(actor_id) if actor_id > 0 else null
		var out := {"title": a.display_name() if a != null else "", "sections": [{"title": "", "rows": [{"text": missing_text(actor_id), "color": XUiSkin.TEXT_2}]}],
			"buttons": [{"id": "leave", "text": "离开"}]}
		if not XTianqiJinran.pick_options(s, actor_id).is_empty():
			out.buttons.push_front({"id": "pick", "text": "选择本命法宝", "primary": true})
		return out
	var j := jin()
	var tier := int(j.tier)
	var d := _head(it, tier)
	d.sections = [{"title": "器灵词条", "rows": _slot_rows(j, tier)}]
	var p := XTianqiJinran.preview(s, actor_id)
	if j.get("pending") is Dictionary:
		d.notice = "有词条尚未选择"
		d.buttons = [{"id": "resume", "text": "继续选择", "primary": true}, {"id": "leave", "text": "离开"}]
		return d
	if tier >= XTianqiJinran.MAX_TIER:
		d.sections.append({"title": "已至异构", "rows": [_row("可重洗词条，每次消耗%s %d，品阶不变" % [XTianqiJinran.MATERIAL_NAME, int(p.wash_cost)]), _row(marks_text())]})
		d.buttons = [{"id": "wash", "text": "重洗词条", "primary": true}, {"id": "leave", "text": "离开"}]
		return d
	var enough := int(p.material) >= int(p.cost)
	var rate := "成功率 %d%%" % int(p.rate) if int(p.rate) < 100 else "必定成功"
	if int(p.rate) < 100 and int(p.bonus) > 0:
		rate += "（残留 +%d%%）" % int(p.bonus)
	d.sections.append({"title": "下一步：%s" % XTianqiJinran.tier_name(int(p.next)), "rows": [
		_row("%s %d / %d%s" % [XTianqiJinran.MATERIAL_NAME, int(p.material), int(p.cost), "" if enough else "，不足"], XUiSkin.TEXT if enough else XUiSkin.DOWN),
		_row(rate, XUiSkin.UP if int(p.rate) >= 100 else XUiSkin.TEXT)]})
	if int(p.rate) < 100:
		d.sections.back().rows.append(_row(XTianqiJinranText.fail_text(p, j), XUiSkin.TEXT_2))
	d.buttons = [{"id": "dip", "text": "浸染", "primary": enough, "disabled": not enough}, {"id": "leave", "text": "离开"}]
	return d


func _head(it: Dictionary, tier: int) -> Dictionary:
	var sub := "品阶 %s" % XTianqiJinran.tier_name(tier)
	if XMagicWeapon.is_magic(it):
		sub += " · %d 级" % int(XMagicWeapon.level_of(it))
	return {"icon": XUiSkin.icon(int(it.get("iconIndex", 0))), "title": str(it.get("name", "")), "icon_overlay": XTianqiJinranArt.overlay(it, s), "title_color": XTianqiJinranText.tier_color(tier), "subtitle": sub}


static func _row(text: String, color = null) -> Dictionary:
	return {"text": text, "color": color if color != null else XUiSkin.TEXT_2}


func _slot_rows(j: Dictionary, tier: int) -> Array:
	return XTianqiJinranText.slots(j).map(func(r):
		var out := _row(XTianqiJinranText.slot_line(r, tier), XUiSkin.TEXT if str(r.state) == "on" else XUiSkin.TEXT_2)
		if str(r.state) == "sleep" or str(r.state) == "lock" or str(r.state) == "empty":
			out["dim"] = true
		elif str(r.state) == "pending":
			out.color = XUiSkin.GOLD_LIGHT
		return out)


func marks_text() -> String:
	var need := XTianqiJinran.wash_cfg("marks_need", 6)
	var n := int(jin().get("wash_marks", 0))
	return "强化　已就绪" if n >= need else "强化　%d / %d" % [n, need]


func _wash_card() -> Dictionary:
	var j := jin()
	var slot := tpl.list.index + 1
	var e = j.slots[slot - 1] if j.get("slots") is Array else null
	var p := XTianqiJinran.preview(s, actor_id)
	var cost := int(p.get("wash_cost", 0))
	var have := int(p.get("material", 0))
	var enough := have >= cost
	var full := int(j.get("wash_marks", 0)) >= XTianqiJinran.wash_cfg("marks_need", 6)
	var nong := e is Dictionary and str(e.get("tone", "")) == "nong"
	var d := {"title": "%s %s" % [XTianqiJinranText.SLOT_MARK[slot - 1], XTianqiJinranText.entry_name(e)], "subtitle": str(item().get("name", "")),
		"sections": [{"title": "", "rows": [_row(XTianqiJinranText.entry_desc(e, int(j.tier)), XUiSkin.TEXT)]},
			{"title": "重洗词条", "rows": [
				_row("%s　%d / %d%s" % [XTianqiJinran.MATERIAL_NAME, have, cost, "" if enough else "，不足"], XUiSkin.TEXT if enough else XUiSkin.DOWN),
				_row("出现 %d 条候选，择一替换或保留原词条" % XTianqiJinran.wash_cfg("cands", 3)),
				_row("本轮剩余 %d 次　·　一轮内所有可出词条必现 1 次" % XTianqiJinran.round_left(s, actor_id, slot)),
				_row(marks_text(), XUiSkin.GOLD_LIGHT if full else XUiSkin.TEXT_2)]}],
		"buttons": [{"id": "wash_slot", "text": "重洗", "primary": enough, "disabled": not enough}]}
	for row in d.sections[1].rows:
		row.fit_width = true
	d.buttons.append({"id": "deepen", "text": "强化", "disabled": not full or nong})
	d.buttons.append({"id": "team", "text": "返回"})
	return d


func _pick_card() -> Dictionary:
	var bases := XTianqiJinran.pick_options(s, actor_id)
	if bases.is_empty():
		return {}
	var rec := XDB.rec("Armors", int(bases[clampi(tpl.list.index, 0, bases.size() - 1)])).duplicate()
	rec["kind"] = "armor"
	rec["base"] = int(rec.get("id", 0))
	var d := XSkinItemPage.card_data(rec)
	d.buttons = [{"id": "pick_base", "text": "选择", "primary": true}, {"id": "team", "text": "返回"}]
	return d


# ---- 按钮 ----

func press(i: int) -> void:
	if i < 0 or i >= buttons.size() or bool(buttons[i].get("disabled", false)) or _covered():
		return
	XSound.system(1)
	match str(buttons[i].id):
		"leave":
			close()
		"team":
			open_mode("team")
		"pick":
			open_mode("pick")
		"resume":
			_pop_pending()
		"dip":
			ask_dip()
		"wash":
			open_mode("wash")
		"wash_slot":
			ask_wash(tpl.list.index + 1)
		"deepen":
			ask_deepen(tpl.list.index + 1)
		"pick_base":
			ask_pick()


func _covered() -> bool:
	return dlg != null or show_layer != null or choice != null


func _ask(title: String, body: String, yes: String, act: Callable) -> void:
	dlg = XSkinConfirm.open(self, {"title": title, "body": body, "buttons": [yes, "取消"], "btn_h": BTN_H, "width": 560.0})
	dlg.chosen.connect(func(i):
		_close_dlg()
		if i == 0:
			act.call()
		else:
			XSound.system(2))
	dlg.cancelled.connect(func():
		XSound.system(2)
		_close_dlg())


func _close_dlg() -> void:
	if dlg != null:
		dlg.close()
		dlg = null


func ask_dip() -> void:
	var p := XTianqiJinran.preview(s, actor_id)
	var outcome := "必定成功。"
	if int(p.rate) < 100:
		var fail := XTianqiJinranText.fail_text(p, jin()).replace("失败：", "失败将")
		if int(p.fail_to) == int(p.tier):
			fail = "失败时品阶不变"
		else:
			fail = fail.replace("」沉睡", "」陷入沉睡")
		outcome = "成功率 %d%%。%s。" % [int(p.rate), fail]
	_ask("浸染至%s？" % XTianqiJinran.tier_name(int(p.next)),
		"消耗%s %d，%s" % [XTianqiJinran.MATERIAL_NAME, int(p.cost), outcome], "浸染", dip)


func ask_wash(slot: int) -> void:
	_ask("重洗「%s」？" % XTianqiJinranText.entry_name(jin().slots[slot - 1]), "消耗%s %d，品阶不变。" % [XTianqiJinran.MATERIAL_NAME, XTianqiJinran.wash_cfg("cost", 40)], "重洗", wash.bind(slot))


func ask_deepen(slot: int) -> void:
	_ask("强化「%s」？" % XTianqiJinranText.entry_name(jin().slots[slot - 1]), "消耗全部强化进度。", "强化", deepen.bind(slot))


func ask_pick() -> void:
	var base := int(XTianqiJinran.pick_options(s, actor_id)[tpl.list.index])
	_ask("以「%s」为本命？" % str(XDB.rec("Armors", base).get("name", "")), "选定后不可更改。", "确定", func():
		var r := XTianqiJinran.pick(s, actor_id, base)
		_saved()
		if r.has("error"):
			XSound.system(3)
		open_mode("team"))


## 浸染：先结算、先存，再演
func dip() -> void:
	var it = item()
	var j0 := jin().duplicate(true)
	var r := XTianqiJinran.advance(s, actor_id)
	if r.has("error"):
		XSound.system(3)
		sync()
		return
	_saved()
	sync()
	var lines := []
	var j := jin()
	if bool(r.ok):
		lines.append("升至%s" % XTianqiJinran.tier_name(int(r.to)))
		var slot := XTianqiJinran.slot_count(int(r.to))
		if r.pending is Dictionary:
			lines.append("第 %d 词条待选择" % int(r.pending.slot))
		elif slot > XTianqiJinran.slot_count(int(r.from)):
			lines.append("%s 获得%s" % [XTianqiJinranText.SLOT_MARK[slot - 1], XTianqiJinranText.entry_name(j.slots[slot - 1])])
		else:
			lines.append("器灵词条提升")
	else:
		if int(r.to) == int(r.from):
			lines.append("品阶不变")
		else:
			lines.append("退回%s" % XTianqiJinran.tier_name(int(r.to)))
			var i := XTianqiJinran.SLEEP_SLOT - 1
			if j0.slots[i] is Dictionary and j.slots[i] == null:
				lines.append("%s %s沉睡" % [XTianqiJinranText.SLOT_MARK[i], XTianqiJinranText.entry_name(j0.slots[i])])
		lines.append("下次成功率 %d%%" % int(XTianqiJinran.rate_of(j, int(r.from) + 1).rate))
	var layer := XTianqiJinranShow.new()   # T603 R1：收尾绑这一个节点，不碰共享变量指到的后一个
	show_layer = layer
	add_child(layer)
	layer.setup({"icon": XUiSkin.icon(int(it.get("iconIndex", 0))), "ok": bool(r.ok), "from": int(r.from), "to": int(r.to), "head": "浸染成功" if bool(r.ok) else "浸染失败", "lines": lines})
	layer.done.connect(func():
		layer.queue_free()
		if show_layer == layer:
			show_layer = null
		_pop_pending())


func wash(slot: int) -> void:
	var r := XTianqiJinran.wash(s, actor_id, slot)
	if r.has("error"):
		XSound.system(3)
	else:
		_saved()
	sync()
	_pop_pending()


func deepen(slot: int) -> void:
	var r := XTianqiJinran.spend_marks(s, actor_id, slot)
	if r.has("error"):
		XSound.system(3)
	else:
		_saved()
	sync()


## 打开待选词条
func _pop_pending() -> void:
	var p = XTianqiJinran.pending(s, actor_id) if actor_id > 0 else null
	if not p is Dictionary or choice != null:
		return
	choice = XTianqiJinranChoice.new()
	choice.setup(p, int(jin().tier))
	choice.picked.connect(func(i):
		var r := XTianqiJinran.choose(s, actor_id, i)
		if r.has("error"):
			XSound.system(3)
		else:
			XSound.system(1)
			_saved()
		_close_choice())
	choice.later.connect(_close_choice)
	add_child(choice)


func _close_choice() -> void:
	if choice != null:
		choice.queue_free()
		choice = null
	if mode == "wash" and XTianqiJinran.pending(s, actor_id) is Dictionary:
		open_mode("team")   # 推迟选择后回到队伍页
	else:
		sync()


## 结算完当场存（手机；电脑上照旧不自动存，没存就关等于没发生，随机按操作序号取，再做一次结果一样）
func _saved() -> void:
	if host is XMapScene:
		save_log.append(XAutoSave.checkpoint(host, "jinran", true))


# ---- 退出与按键 ----

func _back() -> void:
	XSound.system(2)
	if mode == "team":
		close()
	else:
		open_mode("team")


func close() -> void:
	if _done:
		return
	_done = true
	closed.emit()


## 用掉了返回 true（测试直接调）
func handle_input(event: InputEvent) -> bool:
	if dlg != null:
		return dlg.handle_input(event)
	if show_layer != null:
		return show_layer.handle_input(event)
	if choice != null:
		return choice.handle_input(event)
	var was := tpl.card.button_index
	var used := tpl.handle_input(event)
	if used and tpl.focus == "card" and was >= 0 and tpl.card.button_index != was:
		XSound.system(0)
	return used


func _unhandled_input(event: InputEvent) -> void:
	if not _done and handle_input(event):
		XKeyMap.handled(self)


# ---- 左边的池子 ----

func _draw_left() -> void:
	var sz := pool.size
	var c := Vector2(sz.x / 2.0, sz.y * 0.56)
	var w_pool := minf(268.0, sz.x - 12.0)
	var pool_size := Vector2(w_pool, w_pool * 112.0 / 268.0)
	var texture := XTianqiJinranArt.texture("pool_window")
	if texture != null:
		pool.draw_texture_rect(texture, Rect2(c - pool_size / 2.0, pool_size), false)
	var it = item()
	var f := XUiSkin.font("body")
	if it == null:
		return
	var tier := int(jin().get("tier", 1))
	var col := XTianqiJinranText.tier_color(tier)
	var tex := XUiSkin.icon(int(it.get("iconIndex", 0)))
	if tex != null:
		var ir := Rect2(c + Vector2(-48, -126), Vector2(96, 96))
		pool.draw_texture_rect(tex, ir, false)
		var overlay := XTianqiJinranArt.overlay(it, s)
		if overlay != null:
			pool.draw_texture_rect(overlay, ir, false)
	# 四档品阶：到了的亮、没到的暗
	var w := sz.x / XTianqiJinran.MAX_TIER
	for t in range(1, XTianqiJinran.MAX_TIER + 1):
		var x := w * (t - 0.5)
		var tc := XTianqiJinranText.tier_color(t) if t <= tier else XUiSkin.TEXT_3
		pool.draw_circle(Vector2(x, sz.y * 0.80), 6.0, tc)
		var n := XTianqiJinran.tier_name(t)
		var nw := f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX).x
		XUiSkin.ds(pool, f, Vector2(x - nw / 2.0, sz.y * 0.80 + 32), n, HORIZONTAL_ALIGNMENT_LEFT, -1, XUiSkin.FS_AUX, col if t == tier else XUiSkin.TEXT_3)
