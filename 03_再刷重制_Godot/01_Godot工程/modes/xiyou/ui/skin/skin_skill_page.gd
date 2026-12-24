class_name XSkinSkillPage
extends XSkinTemplatePage
## 【cc·天启篇·未经审查】技能页新布局（套 XSkinTemplatePage 的手动用法；状态机、用技能、Q/E 换人、吸取页都还是 XSkillScene 原来的代码）。
## - 左：技能类型小环（环心是当前角色的圆头像），环下是这个角色的紧凑条（名字、Lv、职业、血蓝 TP）。
## - 中：两列技能，图标、名字（品质色）、熟练度等级小字、右侧消耗（TP 青、MP 蓝、冷却／预热橙）；不能用的变暗。
## - 右：详情牌——图标、名字、「类型 · 消耗」、说明卡的内容（XHelpCard 的行，去掉转义码）；对队友的技能选人时牌下半截是「给谁用」。
## 新皮肤关着时 XSkillScene 不建这一页。

var scene: XSkillScene
var party: XSkinPartyStrip
var _syncing := false
var _list_key := []
var _type_key := []
var _sprite_layer: Control
var _sprite_step := 0
var confirm_dlg: XSkinConfirm
var _card_actions: Array = []
## T893：技能页类别筛选条（只在中块列表顶显示，战技／魔法／功法左侧分页环不动）
var cat_bar: Control
var _cat_chips: Array = []   # [{key, name, rect}]
const CAT_BAR_H := 38.0


func _init(s: XSkillScene) -> void:
	scene = s
	name = "SkinSkillPage"
	title = "技能"
	group_key = "actor"
	columns = 2
	row_height = XUiSkin.ROW_H
	auto_nav = false
	if XSkinRingNav.INNER_V2:
		currencies = []   # R21：这页不花钱，右上不放精魂（同装备页）
	hint_list = [["确定", "选择"], ["取消", "返回"], ["Q / E", "换人"]]


func _ready() -> void:
	super()
	party = XSkinPartyStrip.new()
	party.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.left.add_child(party)
	cat_bar = Control.new()
	cat_bar.name = "SkillCatBar"
	cat_bar.visible = false
	cat_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	cat_bar.draw.connect(_draw_cat_bar)
	cat_bar.gui_input.connect(_on_cat_bar_input)
	list_panel.add_child(cat_bar)
	ring.draw.connect(_draw_face)
	_ensure_sprite_layer()
	ring.changed.connect(_on_ring_changed)
	ring.activated.connect(func(_i):
		if not _syncing and scene.mode == "type":
			scene.ok())
	list.index_changed.connect(func(i):
		if _syncing:
			return
		scene.mode = "list"
		scene.index = i
		XSound.system(0)
		scene._refresh())
	list.activated.connect(func(i):
		if scene.mode == "list" and i == scene.index:
			scene.ok())
	targets.index_changed.connect(func(i):
		if not _syncing and scene.mode == "actor":
			scene.actor_pick = i
			XSound.system(0)
			scene._refresh())
	targets.activated.connect(func(_i):
		if scene.mode == "actor":
			scene.ok())
	card_button.connect(_on_card_button)
	gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			scene.cancel()
			accept_event())
	mouse_filter = Control.MOUSE_FILTER_PASS
	relayout()


func relayout() -> void:
	super()
	if party == null:
		return
	var lb := layout.left.size
	party.size = Vector2(lb.x, XUiSkin.MEMBER_H + 12)
	party.position = Vector2(0, lb.y - party.size.y)
	ring.position.y = maxf((lb.y - party.size.y - ring.size.y) / 2.0, 0.0)
	_place_cat_bar()


func _place_cat_bar() -> void:
	if cat_bar == null or layout == null or list == null:
		return
	var cs := layout.center.size
	var lx := 28.0 if XSkinArt.select_on() else 8.0
	if cat_bar.visible:
		cat_bar.position = Vector2(XUiSkin.PAD + 6.0, LIST_TOP - 4.0)
		cat_bar.size = Vector2(maxf(120.0, cs.x - (XUiSkin.PAD + 6.0) * 2.0), CAT_BAR_H)
		var ltop := LIST_TOP + CAT_BAR_H
		list.position = Vector2(lx, ltop)
		var rows := maxi(1, floori((cs.y - ltop - FOOTER_H) / float(row_height)))
		list.size = Vector2(cs.x - lx - 8.0, rows * row_height)
	else:
		list.position = Vector2(lx, LIST_TOP)
		var rows := maxi(1, floori((cs.y - LIST_TOP - FOOTER_H) / float(row_height)))
		list.size = Vector2(cs.x - lx - 8.0, rows * row_height)
	cat_bar.queue_redraw()


## 整段包只读窗口（XSkillScene.read_only，T545）：每按一下都重建本类全部行，每行读好几次能力值
func sync() -> void:
	XSkillScene.read_only(_sync_now)


func _sync_now() -> void:
	if layout == null:
		return
	_syncing = true
	var sc := scene
	for w in [sc.type_win, sc.status_win, sc.list_win, sc.actor_win, sc.secret_win]:
		w.visible = false
	sc.help_card.visible = false
	for c in sc.help_card.extras:
		c.visible = false
	visible = sc.absorb_page == null
	var a := sc.actor()
	party.set_members([XSkinPartyStrip.from_actor(a)])
	# 类型环
	var types := sc.types()
	var tkey := [a.actor_id, types]
	if tkey != _type_key:
		_type_key = tkey
		set_categories(types.map(func(t): return {"key": str(t), "name": sc.type_name(t), "icon": _type_icon(a, t)}), sc.type_index)
		_put_glyphs(types)
	elif ring.index != sc.type_index and sc.type_index < ring.items.size():
		ring.select(sc.type_index)
	# 类别筛选条（T893：只在启封且当前分页含已归类主动技时显示，左环战技／魔法／功法分页不动）
	_sync_cat_bar(a)
	# 列表
	var st: int = int(types[clampi(sc.type_index, 0, types.size() - 1)]) if not types.is_empty() else 0
	var rows := []
	for sk in sc.entries():
		rows.append(_row(a, sk))
	list_title = XTianqiSecrets.ui_list_title(sc.type_name(st), a, st) if not types.is_empty() else ""
	if XSkinRingNav.INNER_V2:
		currencies = XTianqiSecrets.ui_gold_currency(XState.current) if XTianqiSecrets.is_secret_stype(st) else []
		if top_layer != null:
			top_layer.queue_redraw()
	var key := [a.actor_id, sc.type_index, sc.category_filter, list_title, rows.map(func(r): return [r.text, r.get("right", ""), r.disabled, r.get("sub", ""), r.get("reason", ""), r.get("sub_spans", []), r.get("prefix", "")])]
	if key != _list_key:
		_list_key = key
		set_items(rows, clampi(sc.index, 0, maxi(rows.size() - 1, 0)))
	elif list.index != sc.index and sc.index < rows.size():
		list.select(sc.index)
	_sync_card(a)
	_sync_secret_confirm()
	match sc.mode:
		"type":
			set_focus("ring")
		"list", "secret_confirm":
			set_focus("list")
		"actor":
			set_focus("targets")
	ring.queue_redraw()
	list_panel.queue_redraw()
	match sc.mode:
		"type":
			set_hint_list([["确定", "选择"], ["取消", "返回"], ["Q / E", "换人"]])
		"list":
			var acc := XTianqiSecrets.ui_accept_hint(a, sc.current())
			set_hint_list([["确定", acc if not acc.is_empty() else "选择"], ["取消", "返回"], ["Q / E", "翻页"]])   # 列表里 Q/E 是翻页（同旧页）
		_:
			set_hint_list([["确定", "选择"], ["取消", "返回"]])   # 选人时 Q/E 不换人
	_syncing = false


## 类型的占位图标：取这一类第一个技能的图标（美术出了分类图标再换）
func _type_icon(a: XActor, t: int) -> int:
	for sk in a.skills():
		if int(sk.get("stypeId", 0)) == t and int(sk.get("iconIndex", 0)) > 0:
			return int(sk.iconIndex)
	return 0


## R6：类型球里写一个字（战技→战、魔法→魔、功法→功、被动→被、其他→他；呼吸法类→呼、伊莉雅被动→专、光环→环；待小A审）。
## 映射表里没有的类型名取第一个字；同一个环上撞字时（如同时有「呼吸法」「鬼灭呼吸法」）后来的从名字第 2 字起顺找没用过的字（鬼灭呼吸法→灭）
const TYPE_GLYPH := {"战技": "战", "魔法": "魔", "功法": "功", "被动": "被", "其他": "他", "呼吸法": "呼", "鬼灭呼吸法": "呼", "伊莉雅被动": "专", "光环": "环"}


func _put_glyphs(types: Array) -> void:
	if not XSkinRingNav.INNER_V2:
		return
	var used := []
	for k in mini(ring.items.size(), types.size()):
		var g := glyph_of(scene.type_name(int(types[k])), used)
		used.append(g)
		ring.items[k]["glyph"] = g
	ring.queue_redraw()


static func glyph_of(type_name: String, used := []) -> String:
	if type_name == "":
		return "他"
	var g := "专" if type_name == XTextFix.actor_name(124, "伊莉雅") + "被动" else str(TYPE_GLYPH.get(type_name, type_name.substr(0, 1)))
	if used.has(g):   # 撞字：从第 2 字起找没用过的
		for i in range(1, type_name.length()):
			if not used.has(type_name.substr(i, 1)):
				return type_name.substr(i, 1)
	return g


## R13：技能名颜色走皮肤的品质色（「优秀」已调柔）；没有品质标记的照旧
static func name_color(sk: Dictionary) -> Color:
	if XSkinRingNav.INNER_V2 and XQuality.has_quality(sk):
		return XUiSkin.quality_color(clampi(XQuality.show_grade(sk), 0, 6))
	return XQuality.list_color(sk)


func _row(a: XActor, sk: Dictionary) -> Dictionary:
	var sm := XTianqiSecrets.ui_row_meta(a, sk)
	var sealed := bool(sm.get("sealed", false))
	var r := {"text": str(sk.get("name", "")), "icon": int(sk.get("iconIndex", 0)), "color": name_color(sk), "disabled": sealed or not scene.usable(sk)}
	if r.disabled and XSkinList.T366_V1 and sm.is_empty():   # T366 R12：非秘籍用不了的行，行尾写原因；秘籍操作改放底栏提示，避免 16:9 挤坏技能名
		r.reason = skill_reason(a, sk)
	var costs := scene._costs(a, sk)
	if not costs.is_empty():
		var c: Dictionary = costs[costs.size() - 1] if costs.size() > 1 else costs[0]
		var t := str(c.text)
		r.right = t
		r.right_color = XUiSkin.DOWN if t.ends_with("CD") or t.ends_with("WU") else (XUiSkin.TP if t.ends_with("TP") else (XUiSkin.MP if t.ends_with("MP") else (XUiSkin.HP if t.ends_with("HP") else XUiSkin.TEXT_2)))
	elif sm.has("badge"):
		r.right = str(sm.badge)
		r.right_color = XUiSkin.DOWN if sealed else XUiSkin.GOLD
	var sid := int(sk.get("id", 0))
	var tier := XTianqiSkillCategory.tier_of(a, sid) if XTianqiSkillCategory.on() else ""
	var role := XTianqiSkillCategory.role_of(a, sid) if XTianqiSkillCategory.on() else ""
	var badge_k := tier if tier != "" else role
	var cat_spans := []
	if badge_k != "":
		cat_spans.append({"badge_cat": badge_k, "text": XTianqiSkillCategory.display_name(badge_k), "color": XTianqiSkillCategory.color(badge_k)})
		if tier != "" and role != "":
			cat_spans.append({"text": XTianqiSkillCategory.display_name(role), "color": XTianqiSkillCategory.color(role)})
	if XTianqiSkillText.on():   # T886：「12 级 10 +2」；T893：前置档次角标＋用途原色字
		var spans := cat_spans.duplicate()
		spans.append_array(XTianqiSkillText.row_spans(a, sid))
		r.sub_spans = spans
		r.prefix = XTianqiSkillText.prefix(a, sid, r.text)
		return r
	var lv := a.skillMasteryLevelOf(sid) if sid > 0 else 0
	if not cat_spans.is_empty():
		var spans := cat_spans.duplicate()
		if lv > 0:
			spans.append({"text": str(XDB.plugin("YEP_SkillMasteryLevels").get("Text Format", "LV.%1")).replace("%1", XSkillScene.mastery_level_text(lv)), "color": XUiSkin.TEXT_2})
		r.sub_spans = spans
		return r
	if lv > 0:
		r.sub = str(XDB.plugin("YEP_SkillMasteryLevels").get("Text Format", "LV.%1")).replace("%1", XSkillScene.mastery_level_text(lv))
	return r


## T366 R12：菜单里用不了的原因一句话（战斗专用、不能用走固定句；其余沿用战斗里的禁放原因 XSkinBattle.reason：TP／MP 不够、被封印、冷却……）
func skill_reason(a: XActor, sk: Dictionary) -> String:
	var occ := int(sk.get("occasion", 0))
	if occ == 1:
		return "战斗专用"
	if occ not in [0, 2]:
		return "不可用"
	var q := sk
	if occ == 2:   # 菜单专用：同 skill_scene 改成 0 再问原因，别被吞成「当前条件不满足」
		q = sk.duplicate()
		q["occasion"] = 0
	return XSkinBattle.reason(scene.logic, a, q, false)


func _sync_card(a: XActor) -> void:
	var sc := scene
	var sk := sc.current() if sc.mode in ["list", "actor", "secret_confirm"] else {}
	if sk.is_empty():
		var types := sc.types()
		var n := sc.entries().size()
		_card_actions = []
		var sub0 := (sc.type_name(types[clampi(sc.type_index, 0, types.size() - 1)]) + " · %d 个" % n) if not types.is_empty() else ""
		var st0: int = int(types[clampi(sc.type_index, 0, types.size() - 1)]) if not types.is_empty() else 0
		var slot0 := XTianqiSecrets.ui_slot_text(a) if XTianqiSecrets.is_secret_stype(st0) else ""
		if not slot0.is_empty():
			sub0 = "%s · %s" % [sub0, slot0] if not sub0.is_empty() else slot0
		set_card({"title": a.display_name(), "subtitle": sub0,
			"desc": "" if n > 0 else list.empty_text})
		show_targets([])
		return
	XHelpCard.scene_actor = a
	var view := XGrowthHelp.skill_view(sk, a)
	var sub := [sc.type_name(int(sk.get("stypeId", 0)))]
	for c in sc._costs(a, sk):
		sub.append(str(c.text))
	var sec_act := XTianqiSecrets.ui_card_actions(XState.current, a, sk)
	_card_actions = sec_act.get("buttons", []) if not sec_act.is_empty() else []
	if sec_act.has("tag") and str(sec_act.tag) != "":
		sub.append(str(sec_act.tag))
	var soul := XRaven.ledger_help(a, sk)
	XHelpCard.cost_actor = a
	var help := XHelpCard.content(view, "skill", bool(view.get("skill_copy", false)), 300.0) if soul.is_empty() else []
	XHelpCard.cost_actor = null
	if XTianqiSkillText.on():   # T886：下面「消耗」已经写了的，牌头不再写一遍
		var told := "\n".join(PackedStringArray(help.map(func(r): return XHelpCard.plain(str(r[0]))))).replace(",", "")
		for c in sc._costs(a, sk):
			if told.contains(str(c.text).replace(",", "")):
				sub.erase(str(c.text))
	var rows: Array = soul.map(func(t): return {"text": str(t), "color": XUiSkin.TEXT_2}) if not soul.is_empty() else XSkinTemplatePage.help_rows(help)
	# T288 卡 S：长说明卡分节（XHelpCard.SECTIONS 关＝照旧一节无标题）；T893：启封主动技用合成标签行，牌头不重复写类型和消耗
	var split := XHelpCard.SECTIONS and soul.is_empty()
	var sd := XHelpCard.skin_card_data(help, view, a) if split else {}
	var cat_tag: Dictionary = sd.get("category_tag", {})
	if cat_tag.is_empty() and XTianqiSkillCategory.on() and soul.is_empty():
		cat_tag = XTianqiSkillCategory.tag_parts(a, view)
	var card_sub := " · ".join(sub.filter(func(x): return str(x) != ""))
	if not cat_tag.is_empty():
		card_sub = str(sec_act.get("tag", "")) if not sec_act.is_empty() else ""
	card.fold = split
	set_card({"icon": XUiSkin.icon(int(sk.get("iconIndex", 0))), "title": str(sk.get("name", "")), "title_prefix": XTianqiSkillText.prefix(a, int(sk.get("id", 0)), str(sk.get("name", ""))), "title_color": name_color(sk),
		"category_tag": cat_tag, "subtitle": card_sub, "desc": sd.get("desc", ""), "sections": sd.sections if split else [{"title": "", "rows": rows}],
		"detail_sections": sd.get("detail_sections", []), "state_hints": sd.get("state_hints", []), "buttons": _card_actions})
	var scope := int(sk.get("scope", 0))
	if sc.mode == "actor":
		var tr := []
		for m: XActor in XState.current.members():
			tr.append({"name": m.display_name(), "face": XUiSkin.face(str(m.data().get("faceName", "")), int(m.data().get("faceIndex", 0))),
				"kind": "hp", "cur": m.hp, "max": m.mhp, "dim": m.is_dead() != (scope in [9, 10])})
		show_targets(tr, true, scope in [8, 10], sc.actor_pick)
		targets.title = "选目标"
	else:
		show_targets([])


func _on_ring_changed(i: int) -> void:
	if _syncing or i == scene.type_index:
		return
	if not scene.mode in ["type", "list"]:   # 选人时点环不跨态（同旧页：选人窗盖住类型窗）
		ring.select(scene.type_index, false)
		return
	scene.mode = "type"
	scene.type_index = i
	scene.category_filter = ""
	scene.role_filter = ""
	scene.index = 0
	scene.top = 0
	XSound.system(0)
	scene._refresh()


## 环心：R6 像素小人（同主菜单，XUiSkin.CENTER_STYLE；没有侧视图时回头像）；回退时旧的圆头像
func _use_sprite(a: XActor) -> bool:
	return XSkinRingNav.INNER_V2 and XUiSkin.CENTER_STYLE != XUiSkin.CenterStyle.FACE and XSkinMainMenu.sv_frame(a) != null


func _ensure_sprite_layer() -> void:
	if _sprite_layer != null or ring == null:
		return
	_sprite_layer = Control.new()
	_sprite_layer.name = "SvSprite"
	_sprite_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sprite_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sprite_layer.draw.connect(_draw_sprite)
	ring.add_child(_sprite_layer)
	var t := Timer.new()   # 待机动作每格 0.2 秒，同主菜单；动效「全部」档才动
	t.wait_time = 0.2
	t.autostart = true
	t.timeout.connect(func():
		if XUiSkin.breathing() and _sprite_layer.visible:
			_sprite_step += 1
			_sprite_layer.queue_redraw())
	_sprite_layer.add_child(t)


## 像素小人（摆法同 XSkinMainMenu._draw_sprite：整数倍最多 3 倍、人按不透明范围居中、脚下黑椭圆影＋淡金受光）
func _draw_sprite() -> void:
	var a := scene.actor()
	if not _use_sprite(a):
		return
	var fr := XSkinMainMenu.sv_frame(a, _sprite_step if XUiSkin.breathing() else 1)
	if fr == null:
		return
	var used: Rect2 = XSkinMainMenu._sv_info(a, XAppearance.look_key(a)).used
	var c := ring.center()
	var rad := ring.radius - ring.orb_radius - 26.0
	var k := clampi(floori(rad * 2.0 * 0.9 / maxf(used.size.x, used.size.y)), 1, 3)
	var origin := (c - (used.position + used.size / 2.0) * k).round()
	var feet := Vector2(c.x, origin.y + used.end.y * k - 6.0)
	var shadow := PackedVector2Array()
	for i in 24:
		shadow.append(feet + Vector2(cos(TAU * i / 24.0) * 48.0, sin(TAU * i / 24.0) * 12.0))
	_sprite_layer.draw_colored_polygon(shadow, Color(0, 0, 0, 0.55))
	_sprite_layer.draw_arc(feet, 52.0, 0, TAU, 32, Color(XUiSkin.GOLD, 0.25), 1.5, true)
	_sprite_layer.draw_texture_rect(fr, Rect2(origin, fr.get_size() * k), false)


func _draw_face() -> void:
	var a := scene.actor()
	if _sprite_layer != null:
		_sprite_layer.visible = _use_sprite(a)
		_sprite_layer.queue_redraw()
	if _use_sprite(a):
		return
	var face := XUiSkin.face(str(a.data().get("faceName", "")), int(a.data().get("faceIndex", 0)))
	if face == null:
		return
	var c := ring.center()
	var r := ring.radius - ring.orb_radius - 26.0
	ring.draw_circle(c, r + 3, XUiSkin.ORB_LOW)
	XSkinPartyStrip.draw_round_texture(ring, face, c, r)
	ring.draw_circle(c, r + 1, Color(XUiSkin.GOLD, 0.6), false, 1.5, true)


func _on_card_button(i: int) -> void:
	if i < 0 or i >= _card_actions.size():
		return
	var act := str(_card_actions[i].get("action", ""))
	if act == "finish_free":
		if XTianqiSecrets.ui_exec_action(XState.current, scene.actor(), "finish_free", 0):
			scene._free_pick_touched.erase(scene.actor().actor_id)
			scene._refresh()
		return
	if act in ["seal", "unseal"]:
		scene.open_secret_confirm()


func _sync_secret_confirm() -> void:
	if scene.mode != "secret_confirm" or scene.secret_spec.is_empty():
		if confirm_dlg != null:
			confirm_dlg.close()
			confirm_dlg = null
		return
	var d := {
		"title": str(scene.secret_spec.get("title", "")),
		"body": str(scene.secret_spec.get("body", "")),
		"danger": bool(scene.secret_spec.get("danger", false)),
		"buttons": scene.secret_spec.get("buttons", []),
		"index": scene.secret_pick,
	}
	if confirm_dlg == null:
		confirm_dlg = XSkinConfirm.open(self, d)
		confirm_dlg.index_changed.connect(func(i):
			scene.secret_pick = i
			XSound.system(0))
		confirm_dlg.chosen.connect(func(i):
			scene.confirm_secret_choice(i))
		confirm_dlg.cancelled.connect(func():
			XSound.system(2)
			scene.close_secret_confirm())
	else:
		confirm_dlg.setup(d)


## 类型环上左右也能换类型（旧页只认上下）；列表里 Tab／[／]／手柄 X 切换类别筛选；确认弹窗开着时拦截全部按键；其余按键交回旧代码
func input(event: InputEvent) -> bool:
	if confirm_dlg != null:
		return confirm_dlg.handle_input(event)
	if scene.mode == "list" and cat_bar != null and cat_bar.visible and _cat_chips.size() > 1:
		var step := 0
		if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
			var kc := (event as InputEventKey).keycode
			if kc == KEY_TAB:
				step = -1 if (event as InputEventKey).shift_pressed else 1
			elif kc == KEY_BRACKETLEFT:
				step = -1
			elif kc == KEY_BRACKETRIGHT:
				step = 1
		elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_X:
			step = 1
		if step != 0:
			cycle_category_filter(step)
			return true
	if scene.mode != "type":
		return false
	if event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_right", true):
		scene._move(-1 if event.is_action("ui_left") else 1, false, not event.is_echo())
		return true
	return false


# ---- T893：技能页类别筛选条（D516：全部｜档次组｜用途组，只显示本页有的，两组可叠加） ----

func _sync_cat_bar(a: XActor) -> void:
	if cat_bar == null:
		return
	var show := false
	var chips := []
	if XTianqiSkillCategory.on():
		var tiers_present := {}
		var roles_present := {}
		for sk in scene.raw_entries():
			var sid := int(sk.get("id", 0))
			var tk := XTianqiSkillCategory.tier_of(a, sid)
			var rk := XTianqiSkillCategory.role_of(a, sid)
			if tk != "":
				tiers_present[tk] = true
			if rk != "":
				roles_present[rk] = true
		if not tiers_present.is_empty() or not roles_present.is_empty():
			show = true
			chips.append({"key": "", "group": "all", "name": "全部", "sep_before": false})
			var first_tier := true
			for tk in XTianqiSkillCategory.TIER_ORDER:
				if tiers_present.has(tk):
					chips.append({"key": tk, "group": "tier", "name": XTianqiSkillCategory.display_name(tk), "sep_before": first_tier})
					first_tier = false
			var first_role := true
			for rk in XTianqiSkillCategory.ROLE_ORDER:
				if roles_present.has(rk):
					chips.append({"key": rk, "group": "role", "name": XTianqiSkillCategory.display_name(rk), "sep_before": first_role})
					first_role = false
			if scene.category_filter != "" and not tiers_present.has(scene.category_filter):
				scene.category_filter = ""
			if scene.role_filter != "" and not roles_present.has(scene.role_filter):
				scene.role_filter = ""
	else:
		scene.category_filter = ""
		scene.role_filter = ""
	var vis_changed := cat_bar.visible != show
	cat_bar.visible = show
	_cat_chips = chips
	if vis_changed:
		_place_cat_bar()
	elif show:
		cat_bar.queue_redraw()


func cycle_category_filter(step: int) -> void:
	if _cat_chips.size() <= 1:
		return
	var active_key := scene.role_filter if (scene.category_filter == "" and scene.role_filter != "") else scene.category_filter
	var cur := 0
	for i in _cat_chips.size():
		if str(_cat_chips[i].key) == active_key:
			cur = i
			break
	var nxt := posmod(cur + step, _cat_chips.size())
	XSound.system(0)
	scene.set_category_filter(str(_cat_chips[nxt].key))


func _layout_cat_chips(f: Font) -> Array:
	var avail := cat_bar.size.x
	var fs := mini(XUiSkin.FS_AUX, 14)
	var gap := 6.0
	var sep_gap := 10.0
	var pad_x := 10.0
	var badge_w := 17.0
	var widths := []
	var total := 0.0
	for attempt in 4:
		widths = []
		total = 0.0
		for i in _cat_chips.size():
			var ch: Dictionary = _cat_chips[i]
			var has_b := str(ch.get("group", "")) == "tier"
			var w := pad_x * 2.0 + (badge_w if has_b else 0.0) + f.get_string_size(str(ch.name), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			widths.append(w)
			total += w + ((sep_gap if bool(ch.get("sep_before", false)) else gap) if i > 0 else 0.0)
		if total <= avail or attempt == 3:
			break
		if attempt == 0:
			gap = 4.0
			sep_gap = 8.0
			pad_x = 7.0
		elif attempt == 1:
			fs = maxi(11, fs - 1)
			badge_w = 15.0
		else:
			fs = maxi(11, fs - 1)
			pad_x = 5.0
	var out := []
	var x := 0.0
	var h := 28.0
	var y := (cat_bar.size.y - h) / 2.0
	for i in _cat_chips.size():
		var ch: Dictionary = _cat_chips[i]
		var sep_x := -1.0
		if i > 0 and bool(ch.get("sep_before", false)):
			sep_x = x - sep_gap * 0.5
		var w := float(widths[i])
		out.append({"key": str(ch.key), "group": str(ch.get("group", "all")), "name": str(ch.name), "rect": Rect2(x, y, w, h), "fs": fs, "pad_x": pad_x, "badge_w": badge_w, "sep_x": sep_x})
		var next_sep := (i + 1 < _cat_chips.size() and bool(_cat_chips[i + 1].get("sep_before", false)))
		x += w + (sep_gap if next_sep else gap)
	return out


func _draw_cat_bar() -> void:
	if _cat_chips.is_empty():
		return
	var body := XUiSkin.font("body")
	var items := _layout_cat_chips(body)
	var ci := cat_bar.get_canvas_item()
	for it in items:
		var sx := float(it.get("sep_x", -1.0))
		if sx >= 0.0:
			var r0: Rect2 = it.rect
			cat_bar.draw_line(Vector2(sx, r0.position.y + 5.0), Vector2(sx, r0.end.y - 5.0), Color(XUiSkin.LINE, 0.35), 1.0)
		var key := str(it.key)
		var grp := str(it.get("group", "all"))
		var r: Rect2 = it.rect
		var sel := (scene.category_filter == "" and scene.role_filter == "") if grp == "all" else (key == scene.role_filter if grp == "role" else key == scene.category_filter)
		var col := XTianqiSkillCategory.color(key) if key != "" else XUiSkin.TEXT
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(14)
		sb.set_border_width_all(1)
		if sel:
			sb.bg_color = Color("#a83228")
			sb.border_color = Color("#e06858")
		else:
			sb.bg_color = Color(0.11, 0.10, 0.095, 0.84)
			sb.border_color = Color(col.r, col.g, col.b, 0.36)
		sb.draw(ci, r)
		var cy := r.position.y + r.size.y / 2.0
		var tx := r.position.x + float(it.pad_x)
		var fs := int(it.fs)
		if grp == "tier" and key != "":
			var br := 5.5 if fs <= 12 else 6.0
			XTianqiSkillCategory.draw_badge(cat_bar, key, Vector2(tx + br, cy), br, 1.0, Color.WHITE if sel else col)
			tx += float(it.badge_w)
		XUiSkin.ds(cat_bar, body, Vector2(tx, cy + fs * 0.36), str(it.name), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if sel else col)


func _on_cat_bar_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var mb := event as InputEventMouseButton
	if not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var body := XUiSkin.font("body")
	for it in _layout_cat_chips(body):
		var hit: Rect2 = (it.rect as Rect2).grow_individual(2.0, 5.0, 2.0, 5.0)
		if hit.has_point(mb.position):
			var k := str(it.key)
			var grp := str(it.get("group", "all"))
			if scene.mode == "type":
				scene.mode = "list"
			XSound.system(0)
			scene.toggle_skill_filter(grp, k)
			cat_bar.accept_event()
			return
