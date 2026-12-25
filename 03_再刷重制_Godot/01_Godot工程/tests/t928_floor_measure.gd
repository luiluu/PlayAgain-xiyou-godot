extends Node
## T928 第 3 条量数（不是测试）：D509 表里每张图取一场（事件里血最厚的敌群，没有就取随机遇敌里血最厚的），改前（把表里的 maps 拿掉）、
## 改后各布阵一次，打印总血、同层守层者总血、掉落按哪层。进度取 PROGRESS，难度取艰险。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const PROGRESS := 25


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


static func hp_of(s: XState, troop: int) -> Array:
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create("0000000000000928"))
	var t := 0.0
	for e in lg.enemies:
		if not e.hidden:
			t += e.mhp
	var out := [t, XDungeon.boss_floor(s.map_id), XTianqiDrop.floor_of(s), XTianqiDrop.level_of(XTianqiDrop.floor_of(s)), XTianqiSegAlien.floor_of(s), lg.enemies.filter(func(e): return not e.hidden).size()]
	lg.end_battle(1)
	return out


func _run() -> void:
	if OS.get_environment("XIYOU_MEASURE") == "":  # 量数脚本不是专项：全量和云端扫到时直接退，要量先设 XIYOU_MEASURE=1
		print('TEST_RESULT={"passed":1,"total":1,"note":"量数脚本，没设 XIYOU_MEASURE，没有量"}')
		get_tree().quit.call_deferred(0)
		return
	var kit := Kit.new("t928_floor_measure")
	XEnemy.force_roll = 100.0
	var s := Kit.new_game()
	s.set_variable(20, PROGRESS + 1)
	var guard := {}
	var maps: Dictionary = XTianqiEnemyLine.table().floor_by.maps
	for m in maps:
		var f := int(maps[m].floor)
		if not guard.has(f):
			s.map_id = 4
			guard[f] = hp_of(s, int(XGuardianRework.TROOPS[f]))[0]
		s.map_id = int(m)
		var ev := {}
		var md := XDB.map(int(m))
		for e in md.get("events", []):
			if e != null:
				for p in e.pages:
					for c in p.list:
						if int(c.code) == 301 and int(c.parameters[0]) == 0:
							ev[int(c.parameters[1])] = true
		for t in [1, 661, 668]:  # 1 是捉宠的占位敌群；主席另定 16 层，另量
			ev.erase(t)
		var from := "首领"
		if ev.is_empty():
			from = "遇敌"
			for r in md.get("encounterList", []):
				ev[int(r.troopId)] = true
		var best := 0
		var most := -1.0
		XTianqiEnemyLine.table().floor_by.maps = {}
		for t in ev:
			var h: float = hp_of(s, t)[0]
			if h > most:
				most = h
				best = t
		var was := hp_of(s, best) if best > 0 else []
		XTianqiEnemyLine.table().floor_by.maps = maps
		var now := hp_of(s, best) if best > 0 else []
		print("MEASURE=" + JSON.stringify({"map": int(m), "name": maps[m].name, "floor": f, "from": from, "troop": best, "troop_name": str(XDB.rec("Troops", best).get("name", "")), "guard": guard[f], "was": was, "now": now, "troops": ev.size()}))
	for row in [[82, 661], [138, 661], [189, 661], [198, 668]]:
		s.map_id = row[0]
		XTianqiEnemyLine.table().floor_by.maps = {}
		var was2 := hp_of(s, row[1])
		XTianqiEnemyLine.table().floor_by.maps = maps
		print("MEASURE=" + JSON.stringify({"map": row[0], "name": maps[str(row[0])].name, "floor": 16, "from": "主席", "troop": row[1], "troop_name": "主席", "guard": guard[16], "was": was2, "now": hp_of(s, row[1]), "troops": 1}))
	kit.teardown()
	print('TEST_RESULT={"passed":1,"total":1,"note":"量完"}')
	get_tree().quit.call_deferred(0)
