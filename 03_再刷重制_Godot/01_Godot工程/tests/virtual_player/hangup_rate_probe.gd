extends Node
## 挂机速度量数（事项 96 法宝浸染 v0.4，cc）：启封档在一张楼层图上真挂机，按真实帧率跑（不加速），数每分钟打完几场。
## 用法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/hangup_rate_probe.tscn -- \
##   --map=117 --x=24 --y=22 --floor=21 --diff=zhengdao --level=80 --secs=480 [--fast] [--tier=强者] [--boost=N] --out=<json>
## 物理帧 60／秒是游戏节拍（战斗流程按物理帧走），量的是 60 帧／秒下的「游戏时间」，同时记墙钟。存档、配置都在 user://test_hangup_rate_*，不碰本机。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DUNGEON_ENTRY := 117
const DUNGEON_MAP := 166

var args := {"map": 117, "x": 24, "y": 22, "floor": 21, "diff": "zhengdao", "level": 80, "secs": 480,
	"fast": false, "tier": "强者", "boost": 1, "seed": 20261212, "event_repeats": 0, "dungeon_tier": 0, "out": ""}


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _parse() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--fast":
			args.fast = true
			continue
		if not a.begins_with("--") or not a.contains("="):
			continue
		var kv := a.substr(2).split("=", true, 1)
		var k := kv[0]
		if not args.has(k):
			continue
		args[k] = int(kv[1]) if args[k] is int else kv[1]


func _run() -> void:
	_parse()
	var kit := Kit.new("hangup_rate_%d_%s" % [int(args.map), "fast" if args.fast else "std"])
	XMessageBox.auto = true
	print("TEST_MODE enabled=%s unlocked=%s exp_rate=%d unlock_path=%s" % [XTestMode.enabled(), XTestMode.unlocked(), XTestMode.exp_rate(), XTestMode.unlock_path()])
	if XTestMode.enabled():
		push_error("测试模式开着，量数作废")
		get_tree().quit(2)
		return
	seed(int(args.seed))
	var lineup := XTier.ids(str(args.tier)).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 5)
	var s := XTianqi.start_new_game(3, str(args.diff), lineup)
	XTianqi.take_pending()
	s.random_master = XRandomStream.hex64(int(args.seed))
	s.orb_seed = int(args.seed)
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	XState.current = s
	XTextFix.sync_mode()
	s.set_variable(20, int(args.floor) + 1)
	for a in s.members():
		a.change_level(int(args.level))
		if int(args.boost) > 1:
			for i in range(8):
				if i >= 2:
					a.add_param(i, a.param(i) * (int(args.boost) - 1))
		a.recover_all()
	s.flags.HangUpProhibited = false
	XHangUp.settings(s).fastFt = bool(args.fast)
	XHangUp.settings(s).autoSave = false
	if int(args.dungeon_tier) > 0:
		s.set_switch(1644, true)  # 夹具预先解锁东海湾四档，仍走正式入口扣符文
		s.gain_item(397, 1)
	var map := XMapScene.new()
	add_child(map)
	for i in 4:
		await get_tree().process_frame
	await map.load_map(int(args.map), int(args.x), int(args.y), 2)
	for i in 4:
		await get_tree().physics_frame
	if int(args.dungeon_tier) > 0:
		await _measure_dungeon(map, kit)
		return
	if int(args.event_repeats) > 0:
		await _measure_28_event(map, kit)
		return
	var exits := [2, 4, 6, 8].filter(func(d): return map.player.can_pass(d))
	if exits.is_empty() or map.map_data.get("encounterList", []).is_empty():
		push_error("挂机探针起点不能走动或没有遇敌表")
		kit.teardown()
		get_tree().quit(2)
		return
	var why := XHangUp.ready_start(s, true, map.player.grid)
	var f0 := Engine.get_physics_frames()
	var t0 := Time.get_ticks_msec()
	var limit := int(args.secs) * 60
	var battles := 0
	var won := 0
	var in_b := false
	var b_start := 0
	var b_frames := 0
	var stopped := ""
	var visited := {map.player.grid: true}
	while Engine.get_physics_frames() - f0 < limit:
		await get_tree().physics_frame
		visited[map.player.grid] = true
		var now: bool = map._in_battle
		if now and not in_b:
			battles += 1
			b_start = Engine.get_physics_frames()
		elif in_b and not now:
			b_frames += Engine.get_physics_frames() - b_start
			won += int(not map.last_battle_escaped and not map.last_battle_game_over
				and s.members().any(func(a): return not a.is_dead()))
		in_b = now
		if not XHangUp.is_active(s) and not in_b and not map.busy:
			stopped = "挂机停了（有人阵亡或别的原因）"
			break
	var frames := Engine.get_physics_frames() - f0
	var done := won
	var out := {"map": args.map, "floor": args.floor, "diff": args.diff, "level": args.level, "tier": args.tier, "boost": args.boost,
		"fast": args.fast, "seed": args.seed, "start_msg": why, "game_secs": frames / 60.0, "wall_secs": (Time.get_ticks_msec() - t0) / 1000.0,
		"battles_started": battles, "battles_done": done, "battle_secs_avg": (b_frames / 60.0 / maxi(done, 1)),
		"per_hour": done * 3600.0 / maxf(frames / 60.0, 1.0), "stopped": stopped, "test_mode": XTestMode.enabled(),
		"visited_cells": visited.size(), "dead": s.members().filter(func(a): return a.is_dead()).map(func(a): return a.display_name())}
	_write(out, kit)


func _measure_28_event(map: XMapScene, kit: Kit) -> void:
	# 走地图正式开战、自动选招与自动关结算；省掉走到 NPC 和按键。
	var event: Dictionary = XDB.map(145).events[12]
	var commands: Array = event.pages[-1].list
	var battle := commands.filter(func(cmd): return int(cmd.code) == 301)
	if int(args.map) != 145 or battle.size() != 1:
		push_error("仅支持 28 层乌尔奇奥拉的重复开战页")
		get_tree().quit(2)
		return
	XConfig.set_flag("codexBattleAutoDefault", true)
	var attempts := []
	for _i in range(int(args.event_repeats)):
		var before := Engine.get_physics_frames()
		var tick := Time.get_ticks_msec()
		var result := await map.start_battle(int(battle[0].parameters[1]), false, true)
		attempts.append({"won": result == 0, "game_secs": (Engine.get_physics_frames() - before) / 60.0,
			"wall_secs": (Time.get_ticks_msec() - tick) / 1000.0})
		if result != 0:
			break
	_write({"floor": 28, "diff": args.diff, "level": args.level, "tier": args.tier, "boost": args.boost,
		"seed": args.seed, "event": event.name, "attempts": attempts, "test_mode": XTestMode.enabled()}, kit)


func _measure_dungeon(map: XMapScene, kit: Kit) -> void:
	var s := XState.current
	var tier := int(args.dungeon_tier)
	var f0 := Engine.get_physics_frames()
	var t0 := Time.get_ticks_msec()
	XConfig.set_flag("codexBattleAutoDefault", true)
	XMessageBox.auto_answers = [0, tier - 1]
	await map.run_event(_event(map, 2))
	if map.map_id != DUNGEON_MAP or int(XDungeon.context(s).get("tier", 0)) != tier:
		_abort("东海湾入口未启动所选档", kit)
		return
	var boss := _event(map, 6)
	var route := _walk_route(map.player, boss.grid, _event(map, 7).grid)
	if route.is_empty():
		_abort("东海湾首领没有可走路线", kit)
		return
	for direction in route:
		if not map.player.move_straight(direction):
			_abort("东海湾路线在实际走动时被阻挡", kit)
			return
		while map.player.is_moving() or map.busy:
			await get_tree().physics_frame
	var before_boss := Engine.get_physics_frames()
	await map.run_event(boss)
	var boss_secs := (Engine.get_physics_frames() - before_boss) / 60.0
	var won := bool(XDungeon.battle.get("won", false)) and bool(XDungeon.battle.get("jinran", false))
	if won:
		XMessageBox.auto_answers = [1]  # 直接结算离开，跳过可选支路
		await map.run_event(boss)
	_write({"floor": 21, "diff": args.diff, "level": args.level, "tier": args.tier,
		"boost": args.boost, "seed": args.seed, "dungeon": "东海湾", "dungeon_tier": tier, "steps": route.size(),
		"won": won, "round_trip": won and map.map_id == DUNGEON_ENTRY and not XDungeon.inside(s),
		"boss_secs": boss_secs, "game_secs": (Engine.get_physics_frames() - f0) / 60.0,
		"wall_secs": (Time.get_ticks_msec() - t0) / 1000.0, "test_mode": XTestMode.enabled()}, kit)


func _event(map: XMapScene, id: int) -> MVEvent:
	for e in map.events:
		if e.event_id == id:
			return e
	return null


func _walk_route(player: MVPlayer, target: Vector2i, avoid: Vector2i) -> Array:
	var queue := [player.grid]
	var paths := {player.grid: []}
	while not queue.is_empty():
		var here: Vector2i = queue.pop_front()
		if (here - target).abs() in [Vector2i.RIGHT, Vector2i.DOWN]:
			return paths[here]
		for d in [2, 4, 6, 8]:
			var next := here + MVCharacter.dir_offset(d)
			if next != avoid and not paths.has(next) and player.can_pass_at(here, d):
				paths[next] = paths[here] + [d]
				queue.append(next)
	return []


func _abort(message: String, kit: Kit) -> void:
	push_error(message)
	kit.teardown()
	get_tree().quit(2)


func _write(out: Dictionary, kit: Kit) -> void:
	print("HANGUP_RATE ", JSON.stringify(out))
	if str(args.out) != "":
		var f := FileAccess.open(str(args.out), FileAccess.WRITE)
		f.store_string(JSON.stringify(out, " "))
	kit.teardown()
	get_tree().quit()
