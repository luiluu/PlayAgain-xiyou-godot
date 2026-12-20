extends Node
## 挂机速度量数（事项 96 法宝浸染 v0.4，cc）：启封档在一张楼层图上真挂机，按真实帧率跑（不加速），数每分钟打完几场。
## 用法：godot --headless --audio-driver Dummy --path <工程> -s res://tests/test_main_loop.gd res://tests/virtual_player/hangup_rate_probe.tscn -- \
##   --map=117 --x=24 --y=22 --floor=21 --diff=zhengdao --level=80 --secs=480 [--fast] [--tier=强者] [--boost=N] --out=<json>
## 物理帧 60／秒是游戏节拍（战斗流程按物理帧走），量的是 60 帧／秒下的「游戏时间」，同时记墙钟。存档、配置都在 user://test_hangup_rate_*，不碰本机。
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DUNGEON_ENTRY := 147
const DUNGEON_MAP := 173
const DUNGEON_BOSSES := [4, 3, 5, 6, 7, 8, 9, 30, 11, 10]
const DUNGEON_TICKET := 640
const T606 := preload("res://tests/virtual_player/t606_jinran.gd")

class DungeonProbeMap:
	extends XMapScene

	func game_over() -> void:
		# 失败照常结算，探针停在本次结果，跳过要玩家按键的结束页。
		print("DUNGEON_PROBE: 队伍全灭")

var args := {"map": 117, "x": 24, "y": 22, "floor": 21, "diff": "zhengdao", "level": 80, "secs": 480,
	"fast": false, "trained": false, "jinran": false, "tier": "强者", "boost": 1, "seed": 20261212,
	"event_repeats": 0, "event_limit": 180, "dungeon_tier": 0, "out": ""}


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
		if a in ["--fast", "--trained", "--jinran"]:
			args[a.substr(2)] = true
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
	var s := _starting_team()
	if s == null:
		_abort("毕业队浸染夹具未能装备本命", kit)
		return
	if bool(args.trained):
		s.map_id = int(args.map)
		s.x = int(args.x)
		s.y = int(args.y)
	s.random_master = XRandomStream.hex64(int(args.seed))
	s.orb_seed = int(args.seed)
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
		s.flags.tianqi["line"] = "war"
		XTianqiLine.progress("war", s)["stage"] = XTianqiLine.stage_done("war")
		s.set_switch(1660, true)  # 夹具预先解锁桂树小屋四档，仍走正式入口扣符文
		s.gain_item(DUNGEON_TICKET, 1)
	var map: XMapScene = DungeonProbeMap.new() if int(args.dungeon_tier) > 0 else XMapScene.new()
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
	var out := {"map": args.map, "floor": args.floor, "diff": args.diff, "level": args.level, "tier": args.tier, "boost": args.boost, "trained": args.trained,
		"fast": args.fast, "jinran": args.jinran, "team": s.battle_members().map(func(a): return a.display_name()),
		"seed": args.seed, "start_msg": why, "game_secs": frames / 60.0, "wall_secs": (Time.get_ticks_msec() - t0) / 1000.0,
		"battles_started": battles, "battles_done": done, "battle_secs_avg": (b_frames / 60.0 / maxi(done, 1)),
		"per_hour": done * 3600.0 / maxf(frames / 60.0, 1.0), "stopped": stopped, "test_mode": XTestMode.enabled(),
		"visited_cells": visited.size(), "dead": s.members().filter(func(a): return a.is_dead()).map(func(a): return a.display_name())}
	_write(out, kit)


func _starting_team() -> XState:
	if bool(args.trained):
		var bench := T606.new()
		bench.gear_floor = 35
		bench.keep_seals = bool(args.jinran)
		var team: Dictionary = bench._teams("D")[0]
		var state: XState = bench._build_state("D", str(args.diff), team, 35, int(args.level), "war", int(args.seed)).state
		if bool(args.jinran):
			bench._install(state, "installed", 4)
			if bench.failed:
				bench.free()
				return null
		bench.free()
		return state
	var lineup := XTier.ids(str(args.tier)).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 5)
	var state := XTianqi.start_new_game(3, str(args.diff), lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		state.add_actor(int(id))
		XTianqi._joining = false
	return state


func _measure_28_event(map: XMapScene, kit: Kit) -> void:
	# 走地图正式开战、自动选招与自动关结算；省掉走到 NPC 和按键。
	var event: Dictionary = XDB.map(145).events[12]
	var commands: Array = event.pages[-1].list
	var battle := commands.filter(func(cmd): return int(cmd.code) == 301)
	if int(args.map) != 145 or battle.size() != 1:
		push_error("仅支持 28 层乌尔奇奥拉的重复开战页")
		get_tree().quit(2)
		return
	XBattleScene.force_auto = true
	var attempts := []
	for i in range(int(args.event_repeats)):
		var before := Engine.get_physics_frames()
		var tick := Time.get_ticks_msec()
		print("EVENT_BATTLE start=%d troop=%d" % [i + 1, int(battle[0].parameters[1])])
		var deadline := get_tree().create_timer(float(args.event_limit), true, false, true)
		var stop := func():
			for child in map.ui.get_children():
				if child is XBattleScene:
					print("EVENT_BATTLE timeout turn=%d over=%s enemies=%s" % [child.logic.turn, child.logic.is_over(),
						child.logic.enemies.map(func(e): return [e.hp, e.mhp])])
			_abort("重复事件战 %d 秒内未完成" % int(args.event_limit), kit)
		deadline.timeout.connect(stop)
		var result := await map.start_battle(int(battle[0].parameters[1]), false, true)
		deadline.timeout.disconnect(stop)
		attempts.append({"won": result == 0, "game_secs": (Engine.get_physics_frames() - before) / 60.0,
			"wall_secs": (Time.get_ticks_msec() - tick) / 1000.0})
		print("EVENT_BATTLE result=", attempts[-1])
		if result != 0:
			break
	_write({"floor": 28, "diff": args.diff, "level": args.level, "tier": args.tier, "boost": args.boost, "trained": args.trained,
		"jinran": args.jinran, "team": XState.current.battle_members().map(func(a): return a.display_name()),
		"seed": args.seed, "event": event.name, "attempts": attempts, "test_mode": XTestMode.enabled()}, kit)


func _measure_dungeon(map: XMapScene, kit: Kit) -> void:
	var s := XState.current
	var tier := int(args.dungeon_tier)
	var deadline := Engine.get_physics_frames() + 600
	while map.busy and Engine.get_physics_frames() < deadline:
		await get_tree().physics_frame
	if map.busy:
		_abort("桂树小屋门外地图未结束自动事件", kit)
		return
	var f0 := Engine.get_physics_frames()
	var t0 := Time.get_ticks_msec()
	XConfig.set_flag("codexBattleAutoDefault", true)
	XMessageBox.auto_answers = [0, tier - 1]
	var entry := _event(map, 2)
	var page := entry.page_index
	var tickets := s.item_count(DUNGEON_TICKET)
	print("DUNGEON_PROBE: 进门")
	await map.run_event(entry)
	if map.map_id != DUNGEON_MAP or int(XDungeon.context(s).get("tier", 0)) != tier:
		_abort("桂树小屋入口未启动所选档：地图 %d，入口页 %d，门票 %d→%d，档 %d，剩余选项 %s" % [
			map.map_id, page, tickets, s.item_count(DUNGEON_TICKET), int(s.variable(XDungeon.VAR_TIER)), XMessageBox.auto_answers], kit)
		return
	var room := int(s.variable(250))
	if room < 1 or room > DUNGEON_BOSSES.size():
		_abort("桂树小屋入口没有选出有效房间", kit)
		return
	var boss := _event(map, DUNGEON_BOSSES[room - 1])
	var route = _walk_route(map.player, boss.grid, _event(map, 30 + room).grid)
	if route == null:
		_abort("桂树小屋房间 %d 的首领没有可走路线：起点 %s，首领 %s" % [room, map.player.grid, boss.grid], kit)
		return
	print("DUNGEON_PROBE: 房间 %d、%d 步" % [room, route.size()])
	for direction in route:
		if not map.player.move_straight(direction):
			_abort("桂树小屋路线在实际走动时被阻挡", kit)
			return
		deadline = Engine.get_physics_frames() + 600
		while (map.player.is_moving() or map.busy) and Engine.get_physics_frames() < deadline:
			await get_tree().physics_frame
		if map.player.is_moving() or map.busy:
			_abort("桂树小屋走路被事件卡住", kit)
			return
	var before_boss := Engine.get_physics_frames()
	print("DUNGEON_PROBE: 开战")
	await map.run_event(boss)
	var boss_secs := (Engine.get_physics_frames() - before_boss) / 60.0
	var won := bool(XDungeon.battle.get("won", false))
	var reward_checked := bool(XDungeon.battle.get("jinran", false))
	if won:
		XMessageBox.auto_answers = [1]  # 直接结算离开，跳过可选支路
		print("DUNGEON_PROBE: 胜利、返回")
		await map.run_event(boss)
	_write({"floor": 25, "diff": args.diff, "level": args.level, "tier": args.tier,
		"boost": args.boost, "trained": args.trained, "seed": args.seed, "dungeon": "桂树小屋", "dungeon_tier": tier, "room": room, "steps": route.size(),
		"reward_checked": reward_checked,
		"won": won, "round_trip": won and map.map_id == DUNGEON_ENTRY and not XDungeon.inside(s),
		"boss_secs": boss_secs, "game_secs": (Engine.get_physics_frames() - f0) / 60.0,
		"wall_secs": (Time.get_ticks_msec() - t0) / 1000.0, "test_mode": XTestMode.enabled()}, kit)


func _event(map: XMapScene, id: int) -> MVEvent:
	for e in map.events:
		if e.event_id == id:
			return e
	return null


func _walk_route(player: MVPlayer, target: Vector2i, avoid: Vector2i) -> Variant:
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
	return null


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
