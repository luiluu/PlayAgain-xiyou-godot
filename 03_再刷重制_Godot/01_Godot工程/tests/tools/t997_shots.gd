extends Node
## 工具（不是专项）：T997 四骑士站位截图与量数（最小空隙、名牌血条互盖、各敌人可见框）。要真窗口：
##   占槽.py --label T997 -- 07_开发环境/godot --audio-driver Dummy --path 01_Godot工程 res://tests/tools/t997_shots.tscn -- --out=<目录> [--base] [--quick 只拍 1280×720] [--only=瘟疫]
## --base：另量所有「单只首领」敌群站在首领位时离我方的空隙（对照基准）
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const SIZES := [["1280x720", 1280, 720], ["1600x720", 1600, 720], ["2400x1080", 2400, 1080]]
## [名, 线, 场次, 变体]
const CASES := [
	["死亡_0层", "death", "body", 0], ["死亡_3层", "death", "body", 3], ["死亡_5层", "death", "body", 5],
	["战争_满员", "war", "body", 5], ["战争_剩两只", "war", "body", 2],
	["饥荒_满员", "famine", "body", 3], ["饥荒_吞掉一只", "famine", "body", 2],
	["瘟疫_满员", "plague", "body", 3], ["瘟疫_开盾", "plague", "body", 3], ["饥荒_三阶", "famine", "body", 3],
	["受击_战争", "war", "body", 5], ["受击_死亡", "death", "body", 5],
	["战争_生存战", "war", "survival", 5], ["饥荒_生存战", "famine", "survival", 3], ["战争_影子", "war", "shadow", 5], ["饥荒_影子", "famine", "shadow", 0],
	["瘟疫_影子", "plague", "shadow", 0]]
var out_dir := ""
var only := ""
var _bounds := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
		if arg.begins_with("--only="):
			only = arg.substr(7)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _win(w: int, h: int) -> void:
	var win := get_window()
	win.unresizable = false
	win.borderless = true
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_HEIGHT if w * 9 != h * 16 else Window.CONTENT_SCALE_ASPECT_KEEP
	win.size = Vector2i(w, h)
	DisplayServer.window_set_size(Vector2i(w, h))
	await get_tree().create_timer(0.5).timeout
	await _frames(10)


## 身体可见像素框（相对脚底，画面像素）
func body_box(sp: XBattlerSprite) -> Rect2:
	var body := sp.sprite as Sprite2D
	var region := Rect2i(body.region_rect) if body.region_enabled else Rect2i(Vector2i.ZERO, body.texture.get_size())
	var key := [body.texture, region]
	if not _bounds.has(key):
		var img := body.texture.get_image()
		if img.is_compressed():
			img.decompress()
		_bounds[key] = img.get_region(region).get_used_rect()
	var used := Rect2(_bounds[key])
	if body.flip_h:
		used.position.x = region.size.x - used.end.x
	var o := body.offset - (Vector2(region.size) / 2.0 if body.centered else Vector2.ZERO)
	return Rect2((o + used.position) * body.scale.abs(), used.size * body.scale.abs())


func _state(line: String) -> XState:
	var lineup := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 4)
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = line
	XState.current = s
	for id in lineup:
		var a := s.actor(id)
		a.add_param(0, 20000000.0)
		a.recover_all()
	return s


func _case(row: Array, size_name: String) -> void:
	seed(997)
	var s := _state(row[1])
	XTianqiHorsemen.prepare(row[1], s, row[2])
	var sc := XBattleScene.new()
	sc.fade_in = false
	sc.setup(1, false, true, XDB.map(5))
	add_child(sc)
	await get_tree().create_timer(2.0).timeout
	var lg := sc.logic
	var f := XTianqiHorsemen.fight(lg)
	if row[1] == "death":
		f.finale = row[3]
	else:
		for i in f.adds.size():
			var e: XEnemy = f.adds[i]
			if i < int(row[3]):
				if not e.is_alive() or e.hidden:
					XTianqiHorsemen._summon(lg, f, e)
			else:
				e.hidden = true
			sc._set_enemy_shown(e)
			sc.sprites[e].appeared = true
			sc.sprites[e].modulate.a = 1.0
			sc.sprites[e].sprite.modulate.a = 1.0
		f.queue.clear()
	if row[0] == "瘟疫_开盾":
		f.shield_open = true
	elif row[0] == "饥荒_三阶":
		f.phase = 3
	XTianqiHorsemenArt.sync_fight(lg)
	for e in sc.gauges:
		sc.gauges[e].name_timer = 99.0
	await get_tree().create_timer(2.6).timeout
	_measure(sc, row[0], size_name)
	if str(row[0]).begins_with("受击"):  # 全体招打中每一只：动画、伤害数字要落在各自身上
		for e in lg.alive(lg.enemies):
			sc._start_animation(int(XDB.rec("Skills", 104).get("animationId", 1)), e)
			sc._popup(e, 12345.0, false)
		for ac in lg.actors:
			sc._popup(ac, 1234567.0, true)
		await get_tree().create_timer(0.35).timeout
	RenderingServer.force_draw(false)  # 窗口被挡住时引擎不出帧，等 frame_post_draw 会卡死
	var img := get_viewport().get_texture().get_image()
	if img.get_height() > 720:
		img.resize(roundi(img.get_width() * 720.0 / img.get_height()), 720, Image.INTERPOLATE_LANCZOS)
	img.save_jpg(out_dir.path_join("%s_%s.jpg" % [row[0], size_name]), 0.9)
	print("SHOT ", row[0], " ", size_name)
	sc.queue_free()
	await _frames(6)


func _measure(sc: XBattleScene, name: String, size_name: String) -> void:
	var left := 1e9
	for a in sc.logic.actors:
		var sp: XBattlerSprite = sc.sprites[a]
		left = minf(left, sp.home.x + body_box(sp).position.x)
	var right := -1e9
	var plates := {}
	var bodies := {}
	for e in sc.logic.enemies:
		if e.hidden or not e.is_alive():
			continue
		var sp: XBattlerSprite = sc.sprites[e]
		var b := body_box(sp)
		b.position += sp.position
		for extra in [sp.get_node_or_null("horsemen_plague_shield"), sp.sprite.get_node_or_null("horsemen_famine_treasures")]:
			if extra != null and extra.visible:
				var t := extra as Sprite2D
				var used := Rect2((t.texture.get_image().get_region(Rect2i(t.region_rect)) if t.region_enabled else t.texture.get_image()).get_used_rect())
				var full: Vector2 = t.region_rect.size if t.region_enabled else t.texture.get_size()
				b = b.merge(Rect2(sp.position + t.position + (t.offset + used.position - full / 2.0) * t.scale, used.size * t.scale))
		bodies[e] = b
		right = maxf(right, b.end.x)
		var c: XMVCanvas = sc.gauges[e].box
		var w := XSkin2C.enemy_name_width(c.text_width(e.display_name(), 18))
		plates[e] = Rect2(c.position + Vector2(320.0 - w / 2.0, 4.0), Vector2(w, 44.0 if XBossHpBar.small_gauge_visible(e) else 28.0))
	var over := []
	var keys := plates.keys()
	for i in keys.size():
		for j in keys.size():
			if i < j and plates[keys[i]].intersects(plates[keys[j]]):
				over.append("名牌%d×名牌%d" % [i, j])
			if i != j and plates[keys[i]].intersects(bodies[keys[j]]):
				var r: Rect2 = plates[keys[i]].intersection(bodies[keys[j]])
				over.append("名牌%d×身体%d(%d,%d)" % [i, j, r.size.x, r.size.y])
	var plate_right: float = plates.values().map(func(r): return r.end.x).max()
	var menus: Array = sc.record_window_rects().map(func(r): return r.position.x)
	print("PLATE %s %s 名牌右=%d 指令环左=%s" % [name, size_name, plate_right, roundi(menus.min()) if not menus.is_empty() else "没开"])
	print("GAP %s %s 空隙=%d 敌右=%d 我左=%d 互盖=%s 身体=%s" % [name, size_name, left - right, right, left, over,
		bodies.values().map(func(b): return [roundi(b.position.x), roundi(b.position.y), roundi(b.size.x), roundi(b.size.y)])])


func _base() -> void:
	var boss: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/t944_boss_list.json")).boss
	var seen := {}
	var rows := []
	for t in XDB.table("Troops"):
		if not t is Dictionary or t.get("members", []).size() != 1:
			continue
		var id := int(t.members[0].enemyId)
		if seen.has(id) or not boss.has(str(id)):
			continue
		seen[id] = true
		var e := XEnemy.new().setup(id, 3)
		XTianqi.strip_myth(e, XState.current)
		var sp := XBattlerSprite.new()
		add_child(sp)
		sp.setup(e, 1.0)
		sp.rescale(XBattleLayout.enemy_factor(sp.height(), true))
		if sp.sprite is Sprite2D and (sp.sprite as Sprite2D).texture != null:
			rows.append([roundi(XBattleLayout.BOSS.solo.x + body_box(sp).end.x), id, e.display_name()])
		sp.free()
	rows.sort()
	print("BASE n=%d 敌右 中位=%s 九成=%s 最大=%s" % [rows.size(), rows[rows.size() / 2], rows[rows.size() * 9 / 10], rows.slice(-8)])


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t997_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XConfig.ensure_loaded()
	XConfig._values["codexUiSkin"] = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_state("war")
	if OS.get_cmdline_user_args().has("--base"):
		_base()
	for z in SIZES:
		if OS.get_cmdline_user_args().has("--quick") and z[0] != "1280x720":
			continue
		await _win(z[1], z[2])
		for row in CASES:
			if only != "" and not str(row[0]).begins_with(only):
				continue
			await _case(row, z[0])
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
