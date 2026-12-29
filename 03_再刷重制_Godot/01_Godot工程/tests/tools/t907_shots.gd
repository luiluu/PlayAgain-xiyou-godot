extends Node
## 工具（不是专项）：T907 启封装备卡实机图（装备页候选牌＋展开）。
## 用法：godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t907_shots.tscn -- --out=<目录> [--only=W:1107,A:2522]
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const SAMPLE := ["W:1107", "A:2522", "A:4012", "A:1628", "A:4543", "A:7998", "W:1104"]
var out_dir := ""
var keys: Array = SAMPLE
var entries := false  # --entries：每个能看到装备卡的入口各一张，加词条弹窗、洗词条、七印
var only := []


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--entries"):
			entries = true
			only = Array(arg.get_slice("=", 1).split(",", false)) if arg.contains("=") else []
		elif arg.begins_with("--only="):
			keys = Array(arg.substr(7).split(","))
	_run.call_deferred()


func _frames(n := 8) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
	print("SHOT ", name)


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.45).timeout
	await _frames(10)


func _gear(s: XState, k: String) -> void:
	var it := XGear.create("weapon" if k.begins_with("W") else "armor", int(k.get_slice(":", 1)), s)
	it["instanceId"] = "t907_" + k
	s.gear.append(it)
	for id in range(1, 180):  # 找一个穿得上的人
		if XDB.rec("Actors", id).is_empty() or XImportedBalance.is_disabled_actor(id):
			continue
		var a := s.actor(id)
		if a == null:
			continue
		if a.level < 80:
			a.change_level(80)
		var slots := a.equip_slots()
		var at := -1
		for i in slots.size():
			if int(slots[i]) == int(it.etypeId):
				at = i
				break
		if at < 0 or not a.can_equip(it):
			continue
		s.party = [id]
		var page := XEquipScene.new()
		page.actor_index = 0
		add_child(page)
		await _frames(6)
		page._slot = at
		page._mode = "item"
		page._cand_rev += 1
		var cands := page.candidates()
		for i in cands.size():
			if str(cands[i].get("instanceId", "")) == str(it.instanceId):
				page._item_index = i
		page._refresh()
		await _frames(6)
		var nm := k.replace(":", "")
		await _shot(tag + "_" + nm)
		if page.skin != null and page.skin.card != null:
			page.skin.card.set_expanded(true)
			await _frames(6)
			await _shot(tag + "_" + nm + "_y")
			if page.skin.card._max_scroll > 0.0:  # 长卡再拍一张滚到底的
				page.skin.card.scroll_by(99999.0)
				page.skin.card.queue_redraw()
				await _shot(tag + "_" + nm + "_z")
		page.queue_free()
		await _frames(3)
		s.gear.erase(it)
		return
	print("没人能穿 ", k)


## 三种成色都有的一件（不死蚩尤盔甲）
func _sample(s: XState, k := "A:4012") -> Dictionary:
	var it := XGear.create("weapon" if k.begins_with("W") else "armor", int(k.get_slice(":", 1)), s)
	it["tianqi_affixes"] = [["mmp", "normal"], ["mdf", "fine"], ["mhp", "perfect"], ["luk", "normal"], ["hrg", "fine"], ["reaction", "fine"], ["cri", "normal"]].map(func(x):
		return {"key": x[0], "tier": 4, "grade": x[1], "extra": {}})
	return it


func _page(n: Node, name: String, prep := Callable()) -> void:
	add_child(n)
	await _frames(8)
	if prep.is_valid():
		await prep.call(n)
		await _frames(8)
	await _shot(tag + "_" + name)
	n.queue_free()
	await _frames(3)


func _entries(s: XState) -> void:
	var want := func(n: String) -> bool: return only.is_empty() or only.has(n)
	s.party = [1]
	s.gold = 9999999
	s.gear.clear()
	var it := _sample(s)
	it["instanceId"] = "t907_e1"
	s.gear.append(it)
	var wp := _sample(s, "W:1104")
	wp["instanceId"] = "t907_e2"
	s.gear.append(wp)
	var a := s.actor(1)
	a.change_level(80)
	if want.call("tip"):
		for id in range(1, 180):  # 换个穿得上板甲的人
			if not XDB.rec("Actors", id).is_empty() and not XImportedBalance.is_disabled_actor(id) and s.actor(id) != null:
				s.actor(id).change_level(80)
				if s.actor(id).can_equip(it):
					a = s.actor(id)
					s.party = [id]
					break
		await _page(XEquipScene.new(), "词条弹窗", func(p):
			p._slot = a.equip_slots().find(int(it.etypeId))
			p._mode = "item"
			p._cand_rev += 1
			p._refresh()
			await _frames(6)
			var hits: Array = p.skin.card.state_hits().filter(func(h): return int(h.state_id) >= XSkinCard.TIP_BASE)
			if not hits.is_empty():
				p.skin.card.open_state_popup(int(hits[0].state_id), hits[0].rect))
		s.party = [1]
		a = s.actor(1)
	if want.call("item"):
		for k in ["A:2522", "A:1628", "A:4543", "A:7998", "A:3666", "A:4992"]:
			var more := XGear.create("armor", int(k.substr(2)), s)
			more["instanceId"] = "t907_" + k
			s.gear.append(more)
		await _page(XItemScene.new(), "背包", func(p):
			p._cat = 3
			p._refresh()
			p._ok())
		s.gear = [it, wp]
	if want.call("detail"):
		var g := XSkinGearDetail.new()
		g.size = Vector2(860, 600)
		g.position = Vector2(200, 60)
		await _page(g, "展开页", func(p):
			p.size = Vector2(860, 601)
			await _frames(2)
			p.set_data(it, a, null, false))
	if want.call("shop"):
		var sh := XShop.new()
		sh.setup([[2, 4012, 0, 0], [1, 1107, 0, 0]], false, "")
		await _page(sh, "商店", func(p): p._mode = "buy" if "_mode" in p else "")
		var sh2 := XShop.new()
		sh2.setup([[2, 4012, 0, 0], [1, 1107, 0, 0]], false, "")
		await _page(sh2, "商店展开", func(p):
			await _frames(4)
			p.skin.card.set_expanded(true))
	if want.call("merchant"):
		s.map_id = 4
		XAbyssMerchant.battle = {}
		XAbyssMerchant.active = false
		XAlienBattle.on_map_setup(s, s.map_id, 37)
		XYunshangOrders.on_map_setup(s, s.map_id, 37)
		XAbyssMerchant.on_map_setup(s, s.map_id, 37)
		s.map_id = 37
		var m := XMerchant29Page.new()
		m.mode = "absorb"
		await _page(m, "商人吸取")
		await _page(XMerchant29Page.new(), "商人", func(p):
			p.tree.index = 0
			p.tree.ok())
	if want.call("ware"):
		await _page(XWarehouseScene.new(), "仓库", func(p):
			p.option = 1
			p.mode = "list"
			p.category = 2
			p._reload())
		await _page(XStarWarehouseScene.new(), "星空仓库", func(p): p.data = [it, wp]; p.mode = "list"; p.skin.sync())
	if want.call("book"):
		for id in XEnemyBook.ids().slice(0, 40):
			XEnemyBook.add(s, id)
		await _page(XSkinCard.new(), "图鉴掉落卡", func(c):
			c.size = Vector2(420, 640)
			c.position = Vector2(200, 40)
			c.setup(XSkinBookPage.help_card_data(XDB.rec("Armors", 4012), "armor", false, 420.0)))
	if want.call("craft"):
		for id in [325, 455]:
			XCrafting.learn(s, id)
			for m in XCrafting.recipe(id).materials:
				if str(m.type) == "item":
					s.gain_item(int(m.id), int(m.amount))
		await _page(XCraftingScene.new(), "打造", func(p):
			p.select_category(XCrafting.CATEGORIES.find("打造"))
			p.ok())
	if want.call("ws"):
		XAlienWorkshop.selected = ""
		var ws := XAlienWorkshop.new()
		ws.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await _page(ws, "洗词条", func(p):
			for i in p.skin_tabs.size():
				if str(p.skin_tabs[i][0]).begins_with("装备重铸"):
					p.skin_tab = i
					p._skin_tab_name = str(p.skin_tabs[i][0])
					p.cfg_vals["reforge"] = "t907_e1"
			p.render(true))
	if want.call("qiyin"):  # 主角穿着白印甲、手，看白印头；毕业武器、神器、天衣各一张
		var rng := XRandomStream.create("0123012301230123", "qiyin")
		var g3 := ["ji", "shangpin", "putong"]
		for part in ["body", "hands"]:
			var w := XTianqiQiyinEquip.make({"kind": "set", "seal": "bai", "part": part, "grades": g3}, "jianxian", rng)
			a.equips[a.equip_slots().find(int(w.etypeId))] = w
		var robe := _sample(s, "A:7932")
		for q in [["七印", XTianqiQiyinEquip.make({"kind": "set", "seal": "bai", "part": "head", "true_seal": true, "grades": g3}, "jianxian", rng)],
				["七印武器", XTianqiQiyinEquip.make({"kind": "weapon", "seal": "mo", "wtype": "剑", "true_seal": true, "grades": g3}, "jianxian", rng)],
				["七印神器", XTianqiQiyinEquip.make_artifact(str(XTianqiQiyinDrop.artifact_keys()[0]))], ["天衣", robe]]:
			await _page(XSkinCard.new(), q[0], func(c):
				c.size = Vector2(420, 690)
				c.position = Vector2(200, 15)
				c.setup(XSkinItemPage.card_data(q[1], true, a)))
	if want.call("melt"):
		var m7: Array = it.tianqi_affixes.map(func(x): return XTianqiQiyinEquip.melt_label(x)) + ["返回"]
		await _page(XMessageBox.new(), "熔炼选条", func(p):
			XMessageBox.auto = false
			p.show_text_with_choices("", 0, [str(XTianqiQiyinEquip.data().names.melt_slot)], m7, 7)
			for i in 40:
				await get_tree().physics_frame)


var tag := ""


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t907_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	var s := XState.new_game_blank()
	s.flags["tianqi"] = {"rules": 1, "difficulty": "jianxian", "line": "plague"}
	XState.current = s
	for v in [["1280", 1280, 720, 0], ["phone", 2340, 1080, 1]]:
		tag = v[0]
		XUiSkin.touch_override = v[3]
		await _win(v[1], v[2])
		if entries:
			await _entries(s)
			continue
		for k in keys:
			await _gear(s, k)
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
