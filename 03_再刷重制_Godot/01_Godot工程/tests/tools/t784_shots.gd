extends Node
## 工具（不是专项）：T784 装备品质取词条最高档——改前／改后截图（物品页防具栏，星辰耀光·洪荒带混沌神话＋两条神话特效）。
## 要真窗口且静音：
##   03_再刷重制_Godot/07_开发环境/godot --audio-driver Dummy --path 03_再刷重制_Godot/01_Godot工程 res://tests/tools/t784_shots.tscn -- --out=<目录>
## 出三张：01_drop_before（开关关，改前★★）、02_drop_after（开关开新掉落★★★）、03_oldsave_after（改前那件存档、开关开读回★★★）
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const ARMOR := 4485
const CHAOS := 4897
const MYTH := 4800
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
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
	var err := get_viewport().get_texture().get_image().save_png(out_dir.path_join(shot_name + ".png"))
	print("SHOT ", shot_name, " err=", err)
	if node != null and is_instance_valid(node):
		node.queue_free()
	await _frames(2)


func _rows() -> Array:
	var rows: Array = (XGear.template("armor", ARMOR).equipment.affixes as Array).duplicate(true)
	for k in [7, 8, 9]:
		for c in rows[k].choices:
			c.chance = 100
			c.ids = [CHAOS if k == 7 else MYTH]
	return rows


func _drop(s: XState, on: bool) -> Dictionary:
	XGear.QUALITY_TOP_V784 = on
	var rng := RandomNumberGenerator.new()
	rng.seed = 784
	XGear.roll_fn = func(): return rng.randf()
	var item := XGear.roll_item(XGear.template("armor", ARMOR), s, _rows())
	XGear.roll_fn = Callable()
	XGear.QUALITY_TOP_V784 = true
	return item


func _page(s: XState, shot_name: String) -> void:
	XState.current = s
	_clear_toasts()
	XConfig.set_equipment_sort({"sort": "quality", "term": ""})
	var page := XItemScene.new()
	add_child(page)
	await _frames(8)
	page._cat = 3  # 防具
	page._refresh()
	page._ok()
	await _frames(8)
	await _shot(page, shot_name)


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t784_shots")
	var s := XState.new_game(2, 1, [8, 9, 10])
	XState.current = s
	var old := _drop(s, false)
	s.register_gear(old)
	s.gear.append(old)
	await _page(s, "01_drop_before")
	var d := s.to_dict()
	var s2 := XState.new_game(2, 1, [8, 9, 10])
	XState.current = s2
	var neu := _drop(s2, true)
	s2.register_gear(neu)
	s2.gear.append(neu)
	await _page(s2, "02_drop_after")
	var s3 := XState.from_dict(JSON.parse_string(JSON.stringify(d)))
	print("T784 migrate: ", JSON.stringify(XGear.last_quality_migrate))
	await _page(s3, "03_oldsave_after")
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
