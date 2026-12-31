extends Node
## T1015：天启四骑士地图行走图（资源、取图入口、四向源格、西游角色图不受影响）。
## 36 层决战路上的本线骑士（该不该站、站哪、打赢撤掉、读档一致、不挡路）。
## 带窗口并加 -- --out=<目录> 时：启封大厅摆四人×四向各截一张（停步、迈步），36 层四条线各截一张（骑士＋决战前对话）。

const LINES := ["death", "war", "famine", "plague"]
const DIRS := [2, 4, 6, 8]   # 下左右上

var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func check(label: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", label, " ", detail)


func _run() -> void:
	var seen := {}
	for line in LINES:
		var name := XTianqiHorsemenArt.walk_name(line)
		var path := XTianqiHorsemenArt.WALK_DIR + name + ".png"
		check(line + ".name", name != "" and XDB.img_path("characters", name) == path, [name, XDB.img_path("characters", name)])
		var ch := MVCharacter.new()
		add_child(ch)
		ch.set_image(name, 0)
		check(line + ".texture", ch._tex != null and ch._tex.resource_path == path and ch._tex.get_size() == Vector2(144, 192))
		check(line + ".format", ch.is_big() and not ch.is_object() and ch._walk.cell == Vector2(48, 48)
			and ch._walk.origin == Vector2.ZERO and ch._walk.stand == 1, ch._walk)
		for i in DIRS.size():
			# 每个朝向取停步格（中列）：非空，且与别的朝向不同
			var img := ch._tex.get_image().get_region(Rect2i(48, 48 * int(ch._walk.rows[DIRS[i]]), 48, 48))
			var key := img.get_data().hex_encode().md5_text()
			check("%s.dir%d_row" % [line, DIRS[i]], int(ch._walk.rows[DIRS[i]]) == i and not img.is_invisible())
			check("%s.dir%d_distinct" % [line, DIRS[i]], not seen.has(key), seen.get(key))
			seen[key] = "%s.%d" % [line, DIRS[i]]
		ch.free()
	check("unknown_line", XTianqiHorsemenArt.walk_name("nobody") == "" and XTianqiHorsemenArt.walk_path("Actor1") == "")
	XTianqiHorsemenArt.ENABLED = false
	check("switch_off", XTianqiHorsemenArt.walk_name("war") == "")
	XTianqiHorsemenArt.ENABLED = true
	# 西游角色行走图照旧走原路径（新图另起名，没有覆盖任何共用原图）
	for n in ["Actor1", "Actor2"]:
		var p := XDB.img_path("characters", n)
		check("xiyou." + n, p != "" and not p.contains("content/tianqi"), p)
	await _floor36()
	var out_dir := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	if out_dir != "" and DisplayServer.get_name() != "headless":
		await _shots(out_dir)
		await _shots36(out_dir)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


## run_floor 的地图替身：只记换图和撤骑士，开战结果照给
class FakeHost extends RefCounted:
	var result := 0
	var synced := 0
	func show_text(_f: String, _i: int, _lines: Array) -> void:
		pass
	func show_text_with_choices(_f: String, _i: int, _lines: Array, _options: Array, _cancel: int) -> int:
		return 0
	func transfer(id: int, _x: int, _y: int, _d: int, _fade := 0) -> void:
		XState.current.map_id = id
	func start_battle(_troop: int, _escape: bool, _lose: bool, _random := false) -> int:
		XTianqiHorsemen._pending = ""
		XTianqiHorsemen._pending_mode = "body"
		return result
	func sync_tianqi_knight() -> void:
		synced += 1


## 启封档、选了 line、开场打完、变量 20 = floor_n
func _state36(line: String, floor_n := 36) -> XState:
	var lineup: Array = XTier.ids(XTier.WEAK).filter(
		func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 5)
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	XState.current = s
	s.map_id = 4
	s.set_variable(20, floor_n)
	s.flags.tianqi["line"] = line
	XTianqiLine.progress(line, s)["stage"] = XTianqiLine.stage_done(line)
	return s


func _open_map(s: XState, map_id: int, x: int, y: int) -> XMapScene:
	XState.current = s
	s.map_id = map_id
	s.x = x
	s.y = y
	s.direction = 8
	var map := XMapScene.new()
	add_child(map)
	for i in 900:
		await get_tree().process_frame
		if map.player != null and not map.busy:
			break
	return map


func _close(map: XMapScene) -> void:
	map.queue_free()
	for i in 3:
		await get_tree().process_frame


func _floor36() -> void:
	var info := XTianqiSummit.floor_info(36)
	var map_id := int(info.map)
	for line in LINES:
		var s := _state36(line)
		var spot := XTianqiSummit.knight_spot(s, map_id)
		check(line + ".spot", spot == [line, info.knight], spot)
		check(line + ".spot_ahead", int(spot[1][0]) == int(info.pos[0]) and int(spot[1][1]) < int(info.pos[1])
			and int(info.pos[2]) == 8 and int(spot[1][2]) == 2, spot)
		check(line + ".spot_not_before_36", XTianqiSummit.knight_spot(_state36(line, 34), map_id).is_empty()
			and XTianqiSummit.knight_spot(_state36(line, 35), map_id).is_empty()
			and XTianqiSummit.knight_spot(_state36(line, 3), map_id).is_empty())  # 开场天外天生存战同一张图
		s = _state36(line)
		check(line + ".spot_other_map", XTianqiSummit.knight_spot(s, 4).is_empty() and XTianqiSummit.knight_spot(s, 157).is_empty())
		var map := await _open_map(s, map_id, int(info.pos[0]), int(info.pos[1]))
		var k := map.tianqi_knight
		check(line + ".on_map", k != null and k.character_name == XTianqiHorsemenArt.walk_name(line)
			and k.grid == Vector2i(int(info.knight[0]), int(info.knight[1])) and k.direction == 2 and not k.is_moving(),
			[k, map.map_id])
		check(line + ".not_event", k != null and not (k is MVEvent) and map.chars.get_children().filter(
			func(n): return n is MVCharacter and n.character_name.begins_with("$Tianqi_Horsemen_")).size() == 1)
		var spot_tile := Vector2i(int(info.knight[0]), int(info.knight[1]))
		check(line + ".not_blocking", map.lower.is_passable(spot_tile.x, spot_tile.y + 1, 8)
			and map.events.filter(func(e): return e.grid == spot_tile).is_empty())
		# 读档：存下来再读，骑士还在原地
		var loaded := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
		check(line + ".spot_after_load", XTianqiSummit.knight_spot(loaded, map_id) == [line, info.knight])
		XState.current = s  # from_dict 会把当前档换成读出来的那份
		# 打赢撤掉、再进不出现
		XTianqiSummit.progress(s)["cleared"] = true
		map.sync_tianqi_knight()
		check(line + ".gone_after_win", map.tianqi_knight == null and XTianqiSummit.knight_spot(s, map_id).is_empty(),
			[map.tianqi_knight, XTianqiSummit.knight_spot(s, map_id), XState.current == s, XTianqiSummit.top_cleared(s)])
		check(line + ".gone_after_load", XTianqiSummit.knight_spot(
			XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict()))), map_id).is_empty())
		await _close(map)
		# 决战流程四条线：打输了还在、打赢了撤（逃跑不允许，和输同一条路）
		for result in [1, 0]:
			s = _state36(line)
			var host := FakeHost.new()
			host.result = result
			var r: int = await XTianqiSummit.run_floor(host, s, 36)
			check("%s.final_%d" % [line, result], r == result and host.synced == (1 if result == 0 else 0)
				and XTianqiSummit.knight_spot(s, map_id).is_empty() == (result == 0), [r, host.synced])
	var x := XState.new_game(3, 1, [8, 9, 10])
	x.set_variable(20, 36)
	check("xiyou.no_knight", XTianqiSummit.knight_spot(x, map_id).is_empty())


## 进图会弹的提示、低语让消息框自动翻过去，提示条也等它退场
func _settle(map: XMapScene) -> void:
	XMessageBox.auto = true
	for i in 900:
		await get_tree().process_frame
	XMessageBox.auto = false
	for i in 900:
		await get_tree().process_frame
		if not map.busy:
			break


## 36 层实机：走到现有传送点，骑士在前面，放决战前本线那句话
func _shots36(out_dir: String) -> void:
	var info := XTianqiSummit.floor_info(36)
	for line in LINES:
		var s := _state36(line)
		var map := await _open_map(s, int(info.map), int(info.pos[0]), int(info.pos[1]))
		await _settle(map)
		var rows := XTianqiLine.scene(line, "final_before")
		map.show_text("", 0, [XTianqiLine.line_text(rows.back())])
		for i in 90:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("36层_%s.png" % line))
		await _close(map)


func _shots(out_dir: String) -> void:
	var s := XState.new_game(3, 1, [8, 9, 10])
	s.flags["tianqi"] = {"rules": 1}
	XState.current = s
	s.map_id = 4
	s.x = 14
	s.y = 24
	var map := XMapScene.new()
	add_child(map)
	for i in 900:
		await get_tree().process_frame
		if map.player != null and not map.busy:
			break
	var chars := []
	for r in LINES.size():
		for c in DIRS.size():
			var ch := MVCharacter.new()
			ch.tilemap = map.player.tilemap
			map.player.get_parent().add_child(ch)
			ch.set_image(XTianqiHorsemenArt.walk_name(LINES[r]), 0)
			ch.set_direction(DIRS[c])
			ch.locate(11 + c * 2 - (1 if c < 2 else 0), 19 + r * 2)
			chars.append(ch)
	DirAccess.make_dir_recursive_absolute(out_dir)
	for step in [1, 0]:
		for ch in chars:
			ch.pattern = step
			ch.queue_redraw()
		if step == 1:
			await _settle(map)
		for i in 20:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("大厅四向_%s.png" % ("停步" if step == 1 else "迈步")))
	map.queue_free()
