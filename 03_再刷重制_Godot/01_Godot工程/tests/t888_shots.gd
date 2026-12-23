extends Node
## 工具（不是专项）：T888 启封属性标色、改名的改前改后截图。要真窗口且静音：
##   godot --audio-driver Dummy --path 01_Godot工程 res://tests/t888_shots.tscn -- --out=<目录> [--only=名,名] [--view=1280,phone]
## 每页出两张：<画幅>_<页名>_a（改前，XStatText.ENABLED 关）、_b（改后）。
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const VIEWS := {"1280": [1280, 720, 0], "phone": [2340, 1080, 1]}
var out_dir := ""
var only: PackedStringArray = []
var views: PackedStringArray = ["1280", "phone"]
var tag := ""
var _rich := []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			only = arg.substr(7).split(",")
		elif arg.begins_with("--view="):
			views = arg.substr(7).split(",")
	_run.call_deferred()


func _frames(n := 8) -> void:
	for i in range(n):
		await get_tree().process_frame


func _save(name: String) -> void:
	for n in get_tree().root.get_children():
		if n is XToast:
			n.queue_free()
	await _frames(6)
	RenderingServer.force_draw(false)   # 窗口被别的窗口盖住时系统不出帧，等 frame_post_draw 会一直等下去
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("%s_%s_%s.png" % [tag, name, "b" if XStatText.ENABLED else "a"]))
	print("SHOT ", tag, " ", name)


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.6).timeout
	await _frames(12)


## 改前改后各开一次页面再拍；open 返回页面节点
func _pair(name: String, open: Callable) -> void:
	print("OPEN ", name, " ", Time.get_ticks_msec())
	if not only.is_empty() and not only.has(name):
		return
	for e in [false, true]:
		XStatText.ENABLED = e
		var n: Node = await open.call()
		if n == null:
			print("MISS ", name)
			continue
		await _save(name)
		n.queue_free()
		await _frames(3)
	XStatText.ENABLED = true


static func roll(s: XState, tpl: int, seed_no: int) -> Dictionary:
	var rows: Array = (XGear.template("armor", tpl).equipment.affixes as Array).duplicate(true)
	for k in rows.size():
		for c in rows[k].get("choices", []):
			c.chance = 100
			if k == 7 or k == 8:
				c.ids = [4897 if k == 7 else 4800]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	XGear.roll_fn = func(): return rng.randf()
	var item := XGear.roll_item(XGear.template("armor", tpl), s, rows)
	XGear.roll_fn = Callable()
	s.register_gear(item)
	return item


## 能穿的、带得了神话词条、自带数值最全的防具：穿一件、包里放一件。返回那一栏
static func dress(s: XState, a: XActor) -> int:
	var slots := a.equip_slots()
	var best := 0
	var top := -1
	for id in range(1, 6000):
		var t := XGear.template("armor", id)
		if t.is_empty() or not (int(t.get("etypeId", 0)) in [3, 4, 5, 6, 7, 8]) or not a.can_equip(t):
			continue
		if (t.get("equipment", {}).get("affixes", []) as Array).size() < 9:
			continue
		if XQuality.grade(t) != 6:   # 要神话
			continue
		var n := (t.params as Array).filter(func(v): return v != null and float(v) != 0.0).size() * 100000 + int(t.params[3])
		if n > top:
			top = n
			best = id
	var slot := slots.find(int(XGear.template("armor", best).etypeId))
	a.equips[slot] = roll(s, best, 784)
	var spare := roll(s, best, 99)
	var bases: Array = XTianqiAffixRoll.layer_candidates(spare, "base")
	var specials: Array = XTianqiAffixRoll.layer_candidates(spare, "special")
	XTianqiAffixRoll.set_affixes(spare, [bases[0], bases[bases.size() / 2], specials[0]].map(func(k): return {"key": str(k), "tier": 4, "grade": "normal", "extra": {}}))
	s.gear.append(spare)   # 工坊「装备重铸」要有词条的
	print("GEAR ", best, " ", a.equips[slot].get("name", "?"), " slot ", slot)
	return slot


static func state() -> XState:
	var lineup := [1, 8, 20, 52, 97]
	var s := XTianqi.start_new_game(3, "zhengdao", lineup)
	XTianqi.take_pending()
	s.actor_max_level = 99
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 0
	XState.current = s
	for m in s.members():
		m.change_level(90)
	return s


## 这个角色的技能里，卡面同时提到抗性和生命这类词最多的一招
static func rich_skill(a: XActor) -> Dictionary:
	var best := {}
	var top := -1
	for sk in a.skills():
		var n := 0
		for r in XSkinTemplatePage.help_rows(XHelpCard.content(sk, "skill", false, 300.0)):
			var t := XStatText.show(str(r.text))
			n += XStatText.runs(t).size() + (6 if t.contains("抗") else 0)
		if n > top:
			top = n
			best = sk
	return best


func _status(s: XState, p: int) -> Node:
	var page := XStatusPage.new()
	add_child(page)
	await _frames(4)
	page.set_page(p)
	await _frames(4)
	return page


func _equip(s: XState, slot: int, tab: int) -> Node:
	var page := XEquipScene.new()
	add_child(page)
	await _frames(4)
	page._slot = slot
	page._mode = "item"
	page._item_index = 0
	page._cand_rev += 1
	page._refresh()
	await _frames(3)
	if tab >= 0:
		page.skin.toggle_detail()
		page.skin.detail.choose(tab)
	return page


func _skill(s: XState, i: int) -> Node:
	var a: XActor = s.members()[i]
	var sk: Dictionary = _rich[i]
	var page := XSkillScene.new()
	page.actor_index = i
	add_child(page)
	await _frames(4)
	page.type_index = maxi(0, page.types().find(int(sk.stypeId)))
	page.mode = "list"
	page.index = maxi(0, page.entries().find_custom(func(x): return int(x.id) == int(sk.id)))
	page._refresh()
	return page


func _host() -> Control:
	var h := Control.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(h)
	return h


func _search(s: XState) -> Node:
	XGearSearch.reset_session()
	XGearSearch.filters_open = false
	var h := _host()
	XGearSearch.open(h, XGearQuery.collection(s))
	return h


func _workshop(_s: XState) -> Node:
	XAlienWorkshop.selected = ""
	var w := XAlienWorkshop.new()
	w._skin_tab_name = "装备重铸"
	w.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(w)
	return w


func _shop(s: XState) -> Node:
	s.gold = 10000000
	var shop := XShop.new()
	shop.setup([[2, int(s.gear.back().base), 0, 0], [1, 1, 0, 0]], false, "")
	add_child(shop)
	await _frames(4)
	shop._mode = "buy"
	shop._buy_index = 0
	shop._refresh()
	return shop


## 换装页「插槽与镶嵌」
func _socket(s: XState, slot: int) -> Node:
	return await _equip(s, slot, 2)


func _book_actor(_s: XState) -> Node:
	var b := XActorBook.new()
	add_child(b)
	await _frames(3)
	b.select(XActorBook.index_ids().find(8))
	return b


func _book_enemy(s: XState) -> Node:
	var id: int = XEnemyBook.ids()[40]
	XEnemyBook.add(s, id)
	var b := XEnemyBookPage.new()
	add_child(b)
	await _frames(3)
	b.select(b.ids.find(id))
	return b


func _item(_s: XState) -> Node:
	var page := XItemScene.new()
	add_child(page)
	await _frames(6)
	page._cat = 3
	page._refresh()
	page._ok()
	return page


## 战斗：飘字（伤害、暴击、治疗、回魔、挡住）；states 开状态详情页
func _battle(s: XState, states: bool) -> Node:
	var b := XBattleScene.new()
	b.setup(2, true, false, {})
	add_child(b)
	for i in 600:
		if b.inputting:
			break
		await get_tree().physics_frame
	var foe: XBattler = b.logic.enemies[0]
	var me: XBattler = s.members()[0]
	if states:
		for id in [706, 10, 12]:
			me.add_state(id)
		XPartyStatusPanel.open(b, s.members(), me)
		return b
	b._popup(foe, 12345.0, true)
	b._popup(me, 4567.0, false)
	b._popup(s.members()[1], -3456.0, false)
	b._popup(s.members()[2], -890.0, false, "", true)
	await _frames(14)
	return b


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t888_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var s := state()
	var a: XActor = s.members()[0]
	var slot := dress(s, a)
	for m in s.members():
		m.hp = m.mhp * 0.8
		m.mp = m.mmp * 0.7
		_rich.append(rich_skill(m))   # 改前改后拍同一招
		print("RICH ", m.display_name(), " ", _rich.back().get("name", ""))
	for v in views:
		tag = v
		XUiSkin.touch_override = VIEWS[v][2]
		await _win(VIEWS[v][0], VIEWS[v][1])
		await _pair("status0", _status.bind(s, 0))
		await _pair("status1", _status.bind(s, 1))
		await _pair("equip", _equip.bind(s, slot, -1))
		await _pair("equip_detail", _equip.bind(s, slot, 0))
		await _pair("equip_cmp", _equip.bind(s, slot, 1))
		await _pair("item", _item.bind(s))
		await _pair("search", _search.bind(s))
		await _pair("workshop", _workshop.bind(s))
		await _pair("shop", _shop.bind(s))
		await _pair("socket", _socket.bind(s, slot))
		await _pair("book_actor", _book_actor.bind(s))
		await _pair("book_enemy", _book_enemy.bind(s))
		await _pair("battle_states", _battle.bind(s, true))
		await _pair("battle_popup", _battle.bind(s, false))
		for i in s.members().size():
			await _pair("skill%d" % i, _skill.bind(s, i))
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
