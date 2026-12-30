extends Node
## 工具（不是专项）：T777 装备列表优先显示身上穿着的——改前／改后对比截图。
## 要真窗口且静音：
##   03_再刷重制_Godot/07_开发环境/godot --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 res://tests/tools/t777_shots.tscn -- --out=<目录> --tag=before
const TestEnv = preload("res://tests/xiyou_test_env.gd")
var out_dir := ""
var tag := "after"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		elif arg.begins_with("--tag="):
			tag = arg.substr(6)
	_run.call_deferred()


func _frames(n := 12) -> void:
	for i in range(n):
		await get_tree().process_frame


func _clear_toasts() -> void:
	for n in get_tree().root.get_children():
		if n is XToast:
			n.queue_free()


func _shot(node: Node, shot_name: String) -> void:
	await _frames(10)
	_clear_toasts()
	await _frames(2)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	var path := out_dir.path_join(shot_name + ".png")
	var err := get_viewport().get_texture().get_image().save_png(path)
	print("SHOT ", shot_name, " err=", err)
	if node != null and is_instance_valid(node):
		node.queue_free()
	await _frames(2)


func _make_state(tianqi: bool) -> XState:
	var s := XState.new_game(2, 1, [8, 9, 10])
	if tianqi:
		s.flags["tianqi"] = {"rules": XTianqi.RULES_VERSION, "difficulty": "zhengdao", "lineup": [1]}
	XState.current = s
	_clear_toasts()
	return s


## 找到按品质分档的武器 ID：低品质（grade<=1）、中品质（grade==2~3）、高品质（grade>=5）
func _pick_weapons_by_grade() -> Dictionary:
	var low := 0
	var mid := 0
	var highs: Array = []
	for w in XDB.table("Weapons"):
		if not (w is Dictionary) or str(w.get("name", "")) == "" or int(w.get("wtypeId", 0)) <= 0:
			continue
		var id := int(w.get("id", 0))
		if id <= 0 or XEquipment.is_exclusive(w):
			continue
		var g := XQuality.grade(w)
		if low == 0 and g == 0:
			low = id
		elif mid == 0 and g == 2:
			mid = id
		elif g >= 5 and highs.size() < 4:
			highs.append(id)
	return {"low": low, "mid": mid, "highs": highs}


## 准备物品页／检索页用的混合装备状态：当前角色(1)穿低品质武器、队友(8)穿中品质武器、背包有高品武器
func _setup_mixed_gear(s: XState) -> void:
	s.gear.clear()
	for a in s.members():
		for i in range(a.equips.size()):
			a.equips[i] = null
	var ids := _pick_weapons_by_grade()
	XGear.force_roll = 0.5
	var w_cur := XGear.create("weapon", int(ids.low), s)
	s.register_gear(w_cur)
	s.actor(1).equips[0] = w_cur
	var w_mate := XGear.create("weapon", int(ids.mid), s)
	s.register_gear(w_mate)
	s.actor(8).equips[0] = w_mate
	for hid in ids.highs:
		var wb := XGear.create("weapon", int(hid), s)
		s.register_gear(wb)
		s.gear.append(wb)
	XGear.force_roll = -1.0


func _shot_item_pages() -> void:
	for tianqi in [false, true]:
		var s := _make_state(tianqi)
		_setup_mixed_gear(s)
		XConfig.set_equipment_sort({"sort": "quality", "term": ""})
		XGearSearch.reset_session()
		var page := XItemScene.new()
		add_child(page)
		await _frames(8)
		page._cat = 2  # 武器
		page._refresh()
		page._ok()
		await _frames(8)
		await _shot(page, ("02_item_tianqi_" if tianqi else "01_item_xiyou_") + tag)


func _shot_search_pages() -> void:
	for tianqi in [false, true]:
		var s := _make_state(tianqi)
		_setup_mixed_gear(s)
		XConfig.set_equipment_sort({"sort": "quality", "term": ""})
		XGearSearch.reset_session()
		var eq := XEquipScene.new()
		add_child(eq)
		await _frames(8)
		eq.open_search()
		await _frames(10)
		await _shot(eq, ("04_search_tianqi_" if tianqi else "03_search_xiyou_") + tag)


func _pick_absorb_weapons(need := 3) -> Array:
	var out := []
	var seen_owners := {}
	for w in XDB.table("Weapons"):
		if not (w is Dictionary):
			continue
		var owners := XActor.absorb_owners(int(w.id))
		if owners.is_empty():
			continue
		var oid := int(owners[0])
		if seen_owners.has(oid):
			continue
		seen_owners[oid] = true
		out.append([int(w.id), oid])
		if out.size() >= need:
			break
	return out


func _shot_absorb_pages() -> void:
	var ws := _pick_absorb_weapons(3)
	if ws.size() < 3:
		print("SKIP absorb shots: not enough open exclusive weapons")
		return
	for tianqi in [false, true]:
		var s := _make_state(tianqi)
		s.gear.clear()
		s.party.clear()
		var a_mate_id: int = ws[1][1]
		var a_cur_id: int = ws[2][1]
		for aid in [a_mate_id, a_cur_id]:
			s.add_actor(aid)
			if not s.party.has(aid):
				s.party.append(aid)
			s.actor(aid).change_level(60)
		XGear.force_roll = 0.5
		# 背包专武先入包
		var w_bag := XGear.create("weapon", int(ws[0][0]), s)
		w_bag.name = str(w_bag.name) + "（背包）"
		s.register_gear(w_bag)
		s.gear.append(w_bag)
		# 队友穿着的专武（故意排在队伍第 0 位，验证当前角色优先于队友）
		var w_mate := XGear.create("weapon", int(ws[1][0]), s)
		w_mate.name = str(w_mate.name) + "（队友穿戴）"
		s.register_gear(w_mate)
		s.actor(a_mate_id).equips[0] = w_mate
		# 当前角色穿着的专武
		var w_cur := XGear.create("weapon", int(ws[2][0]), s)
		w_cur.name = str(w_cur.name) + "（当前角色穿戴）"
		s.register_gear(w_cur)
		s.actor(a_cur_id).equips[0] = w_cur
		XGear.force_roll = -1.0
		var page := XMerchant29Page.new()
		page.mode = "absorb"
		if "absorb_actor_id" in page:
			page.set("absorb_actor_id", a_cur_id)
		add_child(page)
		await _frames(10)
		await _shot(page, ("06_absorb_tianqi_" if tianqi else "05_absorb_xiyou_") + tag)


func _shot_forge_pages() -> void:
	for tianqi in [false, true]:
		var s := _make_state(tianqi)
		s.gear.clear()
		s.gain_item(XGrowthForge.FRAGMENT, 200)
		s.gain_item(XGrowthForge.HAMMER, 5)
		XGear.force_roll = 0.5
		# 背包先放两件心之钢
		s.gain_gear("armor", 7900, 1)
		s.gear.back()[XHeartsteel.STACKS] = 10
		s.gain_gear("armor", 7900, 1)
		s.gear.back()[XHeartsteel.STACKS] = 20
		# 再放一件穿在狗逍遥身上
		s.gain_gear("armor", 7900, 1)
		var worn_hs: Dictionary = s.gear.back()
		worn_hs[XHeartsteel.STACKS] = 88
		XEquipment.change(s, s.actor(1), s.actor(1).equip_slots().find(int(worn_hs.etypeId)), worn_hs)
		XGear.force_roll = -1.0
		var scene := XCraftingScene.new()
		add_child(scene)
		await _frames(8)
		scene.select_category(XCrafting.CATEGORIES.find("打造"))
		scene.ok()
		var idx := scene.list.find_custom(func(r): return int(r.id) == 457)
		if idx >= 0:
			scene.index = idx
			scene.ok()
		await _frames(10)
		await _shot(scene, ("08_forge_tianqi_" if tianqi else "07_forge_xiyou_") + tag)


func _shot_qiyin_melt() -> void:
	var s := _make_state(true)
	s.set_variable(20, 36)
	s.gear.clear()
	var p := XTianqiQiyin.progress(s)
	p.shards = 10
	var rng := XRandomStream.new()
	# 背包里的七印装备一对（护手）
	var desc_bag := {"kind": "set", "seal": "zhen", "part": "hands", "true_seal": false, "grades": ["putong", "putong", "putong"]}
	var bag_main := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(desc_bag, "jianxian", rng))
	var bag_sub := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(desc_bag, "jianxian", rng))
	bag_main.name = str(bag_main.name) + "（背包）"
	# 身上穿着的七印装备（头盔）＋背包副件
	var desc_worn := {"kind": "set", "seal": "bai", "part": "head", "true_seal": false, "grades": ["putong", "putong", "putong"]}
	var worn_main := XTianqiQiyinEquip.make(desc_worn, "jianxian", rng)
	worn_main.name = str(worn_main.name) + "（已穿戴）"
	s.register_gear(worn_main)
	var a := s.actor(1)
	var slot := a.equip_slots().find(int(worn_main.etypeId))
	if slot >= 0:
		a.equips[slot] = worn_main
	var worn_sub := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(desc_worn, "jianxian", rng))
	var mains := XTianqiQiyinEquip.melt_mains(s)
	var labels: Array = mains.map(func(e): return str(e.name))
	labels.append("返回")
	var host := Control.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color("#121218")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_child(bg)
	var msg := XMessageBox.new()
	host.add_child(msg)
	add_child(host)
	await _frames(6)
	var head := "\\>" + str(XTianqiQiyinEquip.data().names.melt_main)
	msg.run({"face": "", "index": 0, "background": 0, "position": 2, "lines": [head], "choices": labels, "cancel": labels.size() - 1})
	await _frames(30)
	await _shot(host, "09_qiyin_melt_" + tag)


func _run_one(one_tag: String, on: bool) -> void:
	tag = one_tag
	XGearQuery.WORN_FIRST = on
	await _shot_item_pages()
	await _shot_search_pages()
	await _shot_absorb_pages()
	await _shot_forge_pages()
	await _shot_qiyin_melt()


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t777_shots")
	XSplashScreen.shown = true
	XSkinNoticeLane.NOTICE_V2 = false
	if tag == "both":
		await _run_one("before", false)
		await _run_one("after", true)
	else:
		await _run_one(tag, tag != "before")
	XSkinNoticeLane.NOTICE_V2 = true
	XGearQuery.WORN_FIRST = true
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
