extends Node
## 工具（不是专项）：T949 深渊六式截图：图鉴里的掉落行、打赢后的结算、人族首领货架、技能页秘籍格。
## 用法：占槽.py --label T949 -- perl -e "alarm 600; exec @ARGV" -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/virtual_player/t949_shots.tscn -- --out=<目录>
const Kit := preload("res://tests/lib/tq_save_kit.gd")
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await _frames(8)
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().get_texture().get_image().save_jpg(out_dir.path_join(name + ".jpg"), 0.88)
	print("SHOT ", name)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t949_shots")
	XSplashScreen.shown = true
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	XUiSkin.ENABLED = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var s := Kit.new_game("zhengdao")
	s.actor_max_level = 80
	for m in s.members():
		m.change_level_mv(60)
		m.recover_all()
	s.set_variable(20, 26)
	s.map_id = 152
	# 图鉴
	XEnemyBook.add(s, 539)
	var b := XEnemyBookPage.new()
	add_child(b)
	await _frames(5)
	b.select(b.ids.find(539))
	b.ok()  # 进掉落列表
	b.select_drop(maxi(0, b.drop_list.size() - 1))
	await _shot("掉落_图鉴")
	b.queue_free()
	await _frames(4)
	# 真打一场的结算（推到必出）
	XTianqiDrop.store(s).pity["abyss6:13"] = [5000, 5000]
	var before := {}
	for m in s.members():
		before[m] = {"level": m.level, "exp": m.exp_total}
	var lg := XBattleLogic.new()
	lg.setup(454, s, XBattleRandom.create("0000000000000949"))
	for e in lg.enemies:
		e.hp = 0
		e.add_state(1)
	var r := lg.rewards()
	lg.grant(r)
	var vs := XVictoryScreen.new()
	vs.setup(r, before, lg.actors, false, {"boss": true})
	add_child(vs)
	await get_tree().create_timer(2.5).timeout
	await _shot("掉落_结算")
	vs.queue_free()
	await _frames(4)
	# 货架
	s.map_id = 4
	s.gain_item(2530, 600)
	for id in [2463, 2492]:
		var shop := XShop.new()
		shop.setup(XTianqiSecrets.ev54_tab_goods(s, "abyss"), false)
		add_child(shop)
		await _frames(4)
		shop._mode = "buy"
		shop._buy_index = shop._buy_data().find_custom(func(e): return int(e.gid) == id)
		shop._refresh()
		await _shot("货架_%s" % str(XDB.rec("Items", id).name).get_slice(":", 1))
		shop.queue_free()
		await _frames(4)
	# 技能页
	var a: XActor = s.members()[0]
	for sid in [6186, 6192, 6206, 6200]:
		a.learn_skill(sid)
	for sid in [6186, 6192, 6200]:
		var page := XSkillScene.new()
		page.actor_index = 0
		add_child(page)
		await _frames(4)
		page.type_index = maxi(0, page.types().find(int(XDB.rec("Skills", sid).stypeId)))
		page.mode = "list"
		page.index = maxi(0, page.entries().find_custom(func(x): return int(x.id) == sid))
		page._refresh()
		await _shot("秘籍格_%s" % str(XDB.rec("Skills", sid).name) if sid != 6186 else "技能_最终盛宴")
		page.queue_free()
		await _frames(4)
	# 背包里的主动书
	s.gain_item(2461, 1)
	s.gain_item(2463, 1)
	var it := XItemScene.new()
	add_child(it)
	await _frames(6)
	for i in XShop.CATEGORIES.size():
		if str(XShop.CATEGORIES[i][1]) == "item":
			it._cat = i
	it._ok()
	await _frames(4)
	for id in [2461, 2463]:
		it._index = maxi(0, it.entries().find_custom(func(e): return int(e.rec.get("id", 0)) == id))
		it._refresh()
		await _shot("背包_%s" % str(XDB.rec("Items", id).name).get_slice(":", 1))
	var card := XHelpCard.new()
	card.position = Vector2(80, 80)
	add_child(card)
	it.hide()
	card.show_for(XDB.rec("Items", 2461))
	await _shot("主动书_说明")
	card.show_for(XDB.rec("Items", 2463))
	await _shot("被动书_说明")
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
