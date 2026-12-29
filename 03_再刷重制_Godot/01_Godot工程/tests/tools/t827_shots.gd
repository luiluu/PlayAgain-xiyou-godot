extends Node
## 工具（不是专项）：T827 云裳天衣接入随机词条 16:9 与 20:9 截图（天衣铺、装备详情、装备对比、进阶选材）。
## 用法：godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t827_shots.tscn -- --out=<目录>
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 12) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(6)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _build_state() -> XState:
	var lineup := [1, 2, 3, 4, 5]
	var s := XTianqi.start_new_game(3, "zhengdao", lineup)
	XTianqi.take_pending()
	s.actor_max_level = 99
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	XTianqi._joining = true
	XYunshang.recruit(s)
	XTianqi._joining = false
	var c := s.actor(XYunshang.ACTOR)
	c.change_level_mv(75)
	s.actor_advance[XYunshang.ACTOR] = 0
	XYunshang.sync(c)
	s.actor(1).change_level_mv(75)
	s.gain_item(XYunshangOrders.SILK, 200)
	s.gain_item(XYunshangOrders.SHARD, 300)
	s.gold = 9999999
	s.map_id = 0
	XState.current = s
	# 裁 4 件天衣（1 件锁定，3 件未锁；并留 1 笔进行中订单）
	var robes := []
	for k in range(4):
		XYunshangOrders.submit(s)
		var p = XYunshangOrders.profile(s)
		var uid := str(p.order.spec._yunUid)
		for i in range(XYunshangOrders.PROGRESS):
			XYunshangOrders.progress(s, "shot:%d:%d" % [k, i])
		XYunshangOrders.claim(s)
		robes.append(XYunshangOrders.find_uid(s, uid))
	# 给第 1 件确保有极品/稀有/绝品多色分层词条，第 4 件加锁定
	robes[0].tianqi_affixes[0].grade = "perfect"
	robes[0].tianqi_affixes[1] = {"key": "reaction", "tier": 4, "grade": "perfect", "extra": {}}
	robes[0].tianqi_affixes[2].grade = "fine"
	XTianqiAffixRoll.set_affixes(robes[0], robes[0].tianqi_affixes)
	robes[3].name = XItemMarks.LOCK + str(robes[3].name)
	# 给主角 1 穿一件普通盔甲（4282）方便拍对比
	var plain := XGear.create("armor", 4282, s)
	s.register_gear(plain)
	s.gear.append(plain)
	XEquipment.change(s, s.actor(1), s.actor(1).equip_slots().find(4), plain)
	# 另开一笔进行中订单（3/10 回合）供天衣铺展示
	XYunshangOrders.submit(s)
	for i in range(3):
		XYunshangOrders.progress(s, "shot_cur:%d" % i)
	# 清掉建档时的旧 toast，免得压住截图顶部
	XSkinNoticeLane.clear_kind("toast")
	return s


func _capture_ratio(tag: String, sz: Vector2i) -> void:
	var win := get_window()
	win.content_scale_size = sz
	win.size = sz
	await _frames(12)
	var s := XState.current

	# 1. 天衣铺首页
	var shop := XYunshangShop.new()
	shop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shop)
	await _frames(8)
	await _shot("shop_" + tag)
	shop.queue_free()
	await _frames(4)

	# 2. 装备页：候选对比与穿戴详情（选中含极品＋稀有词条的那件天衣）
	var body_slot := s.actor(1).equip_slots().find(4)
	var plain_old: Dictionary = s.actor(1).equips[body_slot]
	var eq := XEquipScene.new()
	eq.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(eq)
	await _frames(10)
	eq._slot = body_slot
	eq._mode = "item"
	eq._refresh()
	await _frames(4)
	var cands := eq.candidates()
	var r_idx := -1
	for i in cands.size():
		var rec: Dictionary = cands[i].rec
		if XYunshang.is_robe(rec) and XTianqiAffixText.item_summary_tags(rec).has("稀有"):
			r_idx = i
			break
	if r_idx < 0:
		for i in cands.size():
			if XYunshang.is_robe(cands[i].rec):
				r_idx = i
				break
	if r_idx >= 0:
		eq._item_index = r_idx
		eq._refresh()
		await _frames(6)
	await _shot("equip_compare_" + tag)
	# 2b. 装备详情：切到穿戴天衣后的栏位态，展示四节多色词条详情牌
	if r_idx >= 0:
		var picked: Dictionary = cands[r_idx].rec
		XEquipment.change(s, s.actor(1), body_slot, picked)
		eq._mode = "slot"
		eq._refresh()
		await _frames(6)
		await _shot("equip_detail_" + tag)
		# 还原穿普通甲，保证天衣留在背包里供下一步进阶选材
		XEquipment.change(s, s.actor(1), body_slot, plain_old)
	eq.queue_free()
	await _frames(4)

	# 3. 云裳进阶选材（真正进入云裳的选材弹窗，含词条摘要、锁定拦截、右牌词条联动）
	var adv := XActorAdvancedScene.new()
	adv.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(adv)
	await _frames(10)
	var y_idx := adv.members.find_custom(func(m): return XYunshang.own(m))
	if y_idx >= 0:
		adv._select(y_idx)
		await _frames(4)
		adv._yun_pick(s.actor(XYunshang.ACTOR), [])
		await _frames(6)
	await _shot("advance_pick_" + tag)
	adv.queue_free()
	await _frames(4)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t827_shots")
	XSplashScreen.shown = true
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	_build_state()
	await _capture_ratio("16x9", Vector2i(1280, 720))
	await _capture_ratio("20x9", Vector2i(1600, 720))
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
