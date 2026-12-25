class_name XForgetSkillScene
extends Control
## 技能遗忘（Star_ForgetSkills 的 Star_Scene_ForgetSkill；遗忘河之水 → 公共事件 83 Star.RunForgetSkill()），照冻结 v0.28 原版语义：
## - 角色是用物品时选中的那位（原版 Star.ForgetSkills.NewActor，取自物品选人窗）。
## - 打开时列出该角色已学技能（_skills，按编号）里技能类型 1、2、5 的；每行右侧「未遗忘／已遗忘」。
## - 确定：未遗忘的遗忘、已遗忘的重新学会，状态翻转，列表不变；取消关闭。
## 外观（ui14，原来借宽 760 的 XChoiceWindow、名字与状态拼成一行）照 Star_Window_ForgetSkill（Window_Command）：
## - Scene_MenuBase：菜单背景（MOG_MenuBackground＋粒子，同其它菜单页）。
## - 窗宽 400，高 fittingHeight(min(项数, 12))＝行数×36＋内边距×2，在 1280×720 正中；没有技能时只剩内边距那么高。
## - drawItem：itemRectForText（x 6、宽 内容宽−12）里名字左对齐、宽 内容宽−12−120；状态「未遗忘／已遗忘」右对齐，
##   x＝名字宽（原版没加 rect.x，所以比名字列起点少 6）、宽 120；普通色、不透明。
## - processOk 被整段覆写：不响确定音、不 deactivate，按住确定键会连续翻转（isOkTriggered＝isRepeated）。
##   列表空时原版读 GetSkills[0] 抛错；这里不动作。
## - 其余同 Window_Command：换行光标音、按下时首尾回绕、按住不回绕；Q／E（PageUp／PageDown）翻页、滚轮只滚窗口
##   （XMenu.LIST_PAGING）；取消音后关闭；点别的行先选中、点已选中的行＝确定；右键取消。
## 【cc·T307 卡 O·未经审查】天启篇新界面（XUiSkin.on() 且 XSkinRosterPage.ENABLED）：版型一不画环（借 XSkinRosterPage，左块不放名单），旧窗藏起：
## - 左块：这个角色的像素小人（3 倍）＋名字；中间列表：图标、名字（品质色）、小字类型、行尾「记着」（TEXT_2）／「已遗忘」（橙）；
## - 右牌：技能说明＋一句「遗忘了会怎样」（草稿，待小A 审），主按钮跟着写「遗忘」／「记回来」；
## - 确定翻转、不退出、按住连续翻；Q／E 翻页、滚轮、取消关闭，全部照旧（旧状态 index／top／rows 不变，新页只按它重画）。
signal closed

const TYPES := [1, 2, 5]
const WIDTH := 400.0
const LH := 36.0
const MAX_ROWS := 12
const STATUS_W := 120.0
const TEXT_PAD := 6.0

var actor: XActor
var rows: Array = []
var index := 0
var top := 0
var win: XMVWindow
var pager: XListPager   # T050 翻页件（新界面关着或技能不超一页时为 null）
var skin: XSkinRosterPage   # T307 新界面（关着为 null）


static func listed_skills(a: XActor) -> Array:
	return a.skill_ids.filter(func(id): return TYPES.has(int(XDB.rec("Skills", id).get("stypeId", 0))))


## Star_Window_ForgetSkill.windowHeight：fittingHeight(min(numVisibleRows, 12))
## T050：窗高刚好裹住行数，没有空地。新界面开着且技能超一页（>12）时，每页放 11 行，窗口再加高 46 放翻页件
static func window_rect(n: int) -> Rect2:
	var h := page_rows_of(n) * LH + XMVWindow.PADDING * 2 + (XListPager.DEFAULT_SIZE.y + 2.0 if pager_on(n) else 0.0)
	return Rect2((1280.0 - WIDTH) / 2.0, (720.0 - h) / 2.0, WIDTH, h)


static func pager_on(n: int) -> bool:
	return XUiSkin.on() and n > MAX_ROWS


static func page_rows_of(n: int) -> int:
	return mini(n, MAX_ROWS - 1 if pager_on(n) else MAX_ROWS)


func setup(a: XActor) -> XForgetSkillScene:
	actor = a
	return self


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	XUI.menu_background(self)
	rows = listed_skills(actor).map(func(id): return {"id": id, "kept": true})
	win = XMVWindow.make(self, window_rect(rows.size()), XUI.MENU_WINDOW_OPACITY, _paint)
	win.canvas.blink = true
	pager = XListPager.attach(win, page) if pager_on(rows.size()) else null
	if XUiSkin.on() and XSkinRosterPage.ENABLED:
		_skin_build()
	_refresh()


func page_rows() -> int:
	return page_rows_of(rows.size())


func _refresh() -> void:
	win.up_arrow = top > 0
	win.down_arrow = top + page_rows() < rows.size()
	if pager != null:   # 有翻页件时它自己画页码，底边的下箭头不要
		pager.set_state(top, page_rows(), rows.size())
		win.down_arrow = win.down_arrow and not pager.visible
	win.refresh()
	if skin != null:
		_skin_sync()


func _paint(c: XMVCanvas) -> void:
	var title_w := c.size.x - TEXT_PAD * 2 - STATUS_W
	for i in range(top, mini(rows.size(), top + page_rows())):
		var y := (i - top) * LH
		if i == index:
			c.cursor(Rect2(0, y, c.size.x, LH))
		var r: Dictionary = rows[i]
		c.text(XTianqiSkillText.prefix(actor, int(r.id)) + str(XDB.rec("Skills", r.id).get("name", "")), TEXT_PAD, y, title_w, "left", XUI.TEXT, XUI.FONT_SIZE, LH)
		c.text("未遗忘" if r.kept else "已遗忘", title_w, y, STATUS_W, "right", XUI.TEXT, XUI.FONT_SIZE, LH)


func move(d: int, wrap: bool) -> void:
	if rows.is_empty():
		return
	var old := index
	index = XMenu._move(index, d, rows.size(), wrap)
	top = XMenu._scroll_to(index, top, page_rows())
	if index != old:
		XSound.system(0)
	_refresh()


func page(d: int) -> void:
	if rows.is_empty():
		return
	var old := index
	var r := XMenu.page(top, index, rows.size(), page_rows(), d)
	top = r[0]
	index = r[1]
	if index != old:
		XSound.system(0)
	_refresh()


## Star_Window_ForgetSkill.processOk（无声）
func ok() -> void:
	if index < 0 or index >= rows.size():
		return
	toggle(actor, rows[index])
	_refresh()


func cancel() -> void:
	XSound.system(2)
	closed.emit()


## processOk：未遗忘的遗忘、已遗忘的学会，再翻转
static func toggle(a: XActor, r: Dictionary) -> void:
	if r.kept:
		a.forget_skill(int(r.id))
	else:
		var reason := XTianqiSecrets.learn_reason(a, int(r.id))
		if not reason.is_empty():
			XSound.system(3)
			XToast.show_text(reason, true)
			return
		a.learn_skill(int(r.id))
	a.refresh_passive()
	r.kept = not r.kept


func _unhandled_input(event: InputEvent) -> void:
	if skin != null and skin.input(event):
		XKeyMap.handled(self)
		return
	var handled := true
	if event.is_action_pressed("ui_cancel"):
		cancel()
	elif event.is_action_pressed("ui_accept", true):
		ok()
	elif event.is_action_pressed("ui_down", true):
		move(1, not event.is_echo())
	elif event.is_action_pressed("ui_up", true):
		move(-1, not event.is_echo())
	elif XMenu.page_dir(event) != 0:
		page(XMenu.page_dir(event))
	else:
		handled = false
	if handled:
		XKeyMap.handled(self)


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	accept_event()
	if skin != null:   # 新界面的点击、滚轮由列表自己接；右键＝取消
		if event.button_index == MOUSE_BUTTON_RIGHT:
			cancel()
		return
	var wd := XMenu.wheel_dir(event)
	if wd != 0:
		top = XMenu.wheel(top, rows.size(), page_rows(), wd)
		_refresh()
		return
	match event.button_index:
		MOUSE_BUTTON_RIGHT:
			cancel()
		MOUSE_BUTTON_LEFT:
			var p: Vector2 = event.position - win.position - Vector2(XMVWindow.PADDING, XMVWindow.PADDING)
			if p.x < 0 or p.y < 0 or p.x >= win.size.x - XMVWindow.PADDING * 2:
				return
			var row := floori(p.y / LH)
			var i := top + row
			if row < page_rows() and i < rows.size():
				if i == index:
					ok()
				else:
					index = i
					XSound.system(0)
					_refresh()


# ---- T307 卡 O：天启篇新界面（版型一、不画环）----
## 玩家可见新字（待小A 审）
const T_TITLE := "技能遗忘"
const T_KEPT := "已习得"
const T_GONE := "已遗忘"
const T_FORGET := "遗忘"
const T_RECALL := "恢复"
const T_EMPTY := "无可遗忘技能"
const T_DESC := "说明"
const T_AFTER := "说明"
const T_AFTER_KEPT := "遗忘后不可用，被动失效；可随时恢复。"
const T_AFTER_GONE := "已遗忘，被动失效；点「恢复」重用。"

var _skin_syncing := false


func _skin_build() -> void:
	skin = XSkinRosterPage.new()
	skin.title = T_TITLE
	skin.show_roster = false
	skin.currencies = []
	skin.focus = "list"
	add_child(skin)
	skin.left_draw = _skin_left
	skin.list.empty_text = T_EMPTY
	skin.list.right2_w = 0.0
	skin.list.index_changed.connect(func(i):
		if _skin_syncing:
			return
		if i != index:
			index = i
			XSound.system(0)
			top = XMenu._scroll_to(index, top, page_rows())
			_refresh())
	skin.list.activated.connect(func(i):
		if i == index:
			ok())
	skin.card_button.connect(func(_i): ok())


static func type_name(sk: Dictionary) -> String:
	var types: Array = XDB.system().get("skillTypes", [])
	var t := int(sk.get("stypeId", 0))
	return str(types[t]) if t >= 0 and t < types.size() else ""


## 一行（测试按 T254 3.12 对应表核）
static func skin_row(r: Dictionary) -> Dictionary:
	var sk := XDB.rec("Skills", int(r.id))
	var row := {"text": str(sk.get("name", "")), "icon": int(sk.get("iconIndex", 0)), "color": XSkinSkillPage.name_color(sk), "sub": type_name(sk),
		"right": T_KEPT if r.kept else T_GONE, "right_color": XUiSkin.TEXT_2 if r.kept else XUiSkin.DOWN}
	if XTianqiSkillCategory.on():
		var sid := int(r.id)
		var tier := XTianqiSkillCategory.tier_of(null, sid)
		if tier != "":
			row["sub"] = ""
			var spans := [{"badge_cat": tier, "text": XTianqiSkillCategory.tier_name(tier), "color": XTianqiSkillCategory.color(tier)}]
			var role := XTianqiSkillCategory.role_of(null, sid)
			if role != "" and role != "damage":
				spans.append({"text": XTianqiSkillCategory.role_name(role), "color": XTianqiSkillCategory.color(role)})
			row["sub_spans"] = spans
	return row


func skin_card() -> Dictionary:
	if index < 0 or index >= rows.size():
		return {"title": "", "sections": [], "buttons": []}
	var r: Dictionary = rows[index]
	var sk := XDB.rec("Skills", int(r.id))
	XHelpCard.scene_actor = actor
	var view := XGrowthHelp.skill_view(sk, actor)
	XHelpCard.cost_actor = actor
	var help := XHelpCard.content(view, "skill", bool(view.get("skill_copy", false)), 300.0)
	XHelpCard.cost_actor = null
	var secs := []
	var dsecs := []
	var shints := []
	var card_desc := ""
	var cat_tag := XTianqiSkillCategory.tag_parts(actor, view) if XTianqiSkillCategory.on() else {}
	if XHelpCard.SECTIONS and XTianqiSkillCategory.panel_v2_on():
		var sd := XHelpCard.skin_card_data(help, view, actor)
		secs = (sd.get("sections", []) as Array).duplicate()
		dsecs = (sd.get("detail_sections", []) as Array).duplicate()
		shints = (sd.get("state_hints", []) as Array).duplicate()
		card_desc = str(sd.get("desc", ""))
		if cat_tag.is_empty():
			cat_tag = sd.get("category_tag", {})
	else:
		var desc := XSkinTemplatePage.help_rows(help)
		if not desc.is_empty():
			secs.append({"title": T_DESC, "rows": desc})
	secs.append({"title": T_AFTER, "rows": [{"text": T_AFTER_KEPT if r.kept else T_AFTER_GONE, "color": XUiSkin.TEXT if r.kept else XUiSkin.DOWN}]})
	var sub_txt := (T_GONE if not r.kept else "") if not cat_tag.is_empty() else (type_name(sk) + ("　" + T_GONE if not r.kept else ""))
	return {"icon": XUiSkin.icon(int(sk.get("iconIndex", 0))), "title": str(sk.get("name", "")), "title_prefix": XTianqiSkillText.prefix(actor, int(r.id)), "title_color": XSkinSkillPage.name_color(sk),
		"category_tag": cat_tag, "subtitle": sub_txt, "desc": card_desc, "sections": secs, "detail_sections": dsecs, "state_hints": shints,
		"buttons": [{"text": T_FORGET if r.kept else T_RECALL, "primary": true}]}


func _skin_sync() -> void:
	_skin_syncing = true
	win.visible = false
	skin.list_title = actor.display_name() if actor != null else ""
	skin.set_items(rows.map(func(r): return skin_row(r).merged({"prefix": XTianqiSkillText.prefix(actor, int(r.id))})), clampi(index, 0, maxi(rows.size() - 1, 0)))
	skin.card.visible = not rows.is_empty()   # 空列表右牌不画（T254 3.0「空列表」）
	skin.card.fold = true
	skin.set_card(skin_card())
	skin.set_hint_list([["确定", T_FORGET + " / " + T_RECALL], ["Q / E", "翻页"], ["取消", "离开"]])
	skin.layout.left.queue_redraw()
	_skin_syncing = false


## 左块：这个角色的像素小人（3 倍）＋名字
func _skin_left(c: Control) -> void:
	if actor == null:
		return
	var lb := c.size
	var foot := Vector2(lb.x / 2.0, lb.y / 2.0 + 30.0)
	XSkinRosterPage.draw_seal(c, foot + Vector2(0, -4), 84.0)
	XSkinRosterPage.draw_walker(c, str(actor.data().get("characterName", "")), int(actor.data().get("characterIndex", 0)), foot, 3.0)
	var f := XUiSkin.font("title")
	var fs := XUiSkin.fs(XUiSkin.FS_CARD)
	var fit := XSkinList.fit_text(f, actor.display_name(), lb.x - 16, fs, 18)
	var tw := f.get_string_size(str(fit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit[1])).x
	XUiSkin.ds(c, f, Vector2((lb.x - tw) / 2.0, foot.y + 48), str(fit[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(fit[1]), XUiSkin.TEXT)
	var lv := "Lv %s" % XMenu._group(actor.level)
	var body := XUiSkin.font("body")
	var fa := XUiSkin.fs(XUiSkin.FS_AUX)
	tw = body.get_string_size(lv, HORIZONTAL_ALIGNMENT_LEFT, -1, fa).x
	XUiSkin.ds(c, body, Vector2((lb.x - tw) / 2.0, foot.y + 48 + fa * 1.8), lv, HORIZONTAL_ALIGNMENT_LEFT, -1, fa, XUiSkin.TEXT_2)
