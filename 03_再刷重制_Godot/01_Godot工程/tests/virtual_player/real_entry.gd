extends "res://tests/xiyou_event_compare.gd".EventHost
## 【cc·T1017】真进图：跑游戏自己的事件和流程走到开战，开战那一刻把 logic 交给 probe。给 real_floor_table.gd 当对照用。
## 不许用 real_floor.gd 的任何函数，也不看台子写在存档里的东西：两边共用一段代码的话，错会一起错。
## 1～33 层：大厅 36 号门的事件 → 传送到那张图 → 跑图上守层者的事件（选「挑战」）；34～36 层：XTianqiSummit.run_door；心魔：XZhenqi 的闭关开法由调用方给敌群。

const HALL := 4
const DOOR := 36

var probe: Callable
var dice := 0         # 这一场的随机种子，跟台子那边给同一个：异化种类、面板浮动是开战时抽的
var fights := []      # 每次开战：{troop, ...probe 返回的}
var visited := []     # 传送到过的图
var openings := 0      # 本线开场打了几场
var _opening := false
var stop := false     # 开过一场就不再打（后面的剧情照走，战斗一律当败）


## 选项：第一项就是「进入该层」「挑战」
func show_message(msg: Dictionary) -> int:
	if msg.has("choices"):
		var i: int = (msg.choices as Array).find("挑战")
		return maxi(i, 0)
	return 0


func show_text_with_choices(_face: String, _idx: int, _lines: Array, _options: Array, _default := 0) -> int:
	return 0


func transfer(id: int, x: int, y: int, d: int, _fade_type := 0) -> void:
	visited.append(id)
	super(id, x, y, d, _fade_type)


func fade(_out: bool) -> void:
	pass


## 同 XMapScene.start_battle 的开战前两步，再照 XBattleScene.setup 建一场，走完开场事件
func start_battle(troop: int, _can_escape: bool, _can_lose: bool, _random := false, _hang := false) -> int:
	if _opening:   # 本线开场那几场：当打赢，剧情接着走
		openings += 1
		return 0
	if stop:
		return 1
	stop = true
	var s := XState.current
	await XTianqiLine.before_battle(self, s, troop)
	XPartySkills.battle_start(s)
	var logic := XBattleLogic.new()
	seed(dice)
	logic.setup(troop, s, XBattleRandom.create(XRandomStream.hex64(dice)))
	logic.auto = true
	var logs: Array = logic.troop_events()
	var guard := 0
	while logic.is_event_waiting() and guard < 200:
		guard += 1
		var last: Dictionary = logs[-1] if not logs.is_empty() and logs[-1] is Dictionary else {}
		logs = logic.resume_event(int(last.get("token", 0)), 0)
	var r: Dictionary = probe.call(logic, s)
	r["troop"] = troop
	r["opened"] = not logic.is_event_waiting()
	logic.start_turn()   # 真的打起来：能进第一回合、敌我都站着
	r["fought"] = logic.enemies.any(func(e): return not e.hidden and e.hp > 0) and s.battle_members().any(func(a): return a.hp > 0)
	fights.append(r)
	logic.end_battle(2)
	return 1


## 开战那一刻从游戏里直接读：站位、跟层走的规则、敌人的真实面板。两边都用它读，读法不经过台子
static func read(logic, s: XState) -> Dictionary:
	var foes := []
	for e in logic.enemies:
		if not e.hidden:
			var p: Dictionary = XTianqiElements.enemy_profile(e, logic, s)
			foes.append([int(e.enemy_id), roundi(e.mhp), range(2, 8).map(func(i): return roundi(e.param(i))), str(p.source), p.weak, p.resist, p.immune])
	return {"map": int(s.map_id), "seg": XTianqiSegAlien.floor_of(s), "rift": XRiftAlien.floor_of(s), "boss": XDungeon.boss_floor(s.map_id), "resist": XTianqiResist.current_floor(logic, s),
		"line_floor": XTianqiEnemyLine.floor_info(logic, s), "alien": XTianqiAlienGear.alien_units(logic).map(func(r): return [int(r.enemy.enemy_id), str(r.level)]),
		"kind": XTianqiEnemyLine.LINE_ALIEN.values().filter(func(m): return logic.has_meta(m)).map(func(m): return [str(logic.get_meta(m).get("preset", "")), logic.get_meta(m).units.values().map(func(u): return str(u.get("kind", "")))]),
		"grow": XTianqiGrowth.floor_ok(s, logic), "goods": ["wine", "oil", "wheat"].filter(func(g): return XTianqiMoney.has_good(s, g)), "foes": foes}


## 从大厅走到第 f 层守层者（或 34～36 层的首领）开战。返回那一场；没开成返回 {}
func climb(s: XState, f: int) -> Dictionary:
	s.map_id = HALL
	s.set_variable(20, f)
	XTianqiSummit.reset()
	_opening = true
	for _i in 10:   # 6 层起门要先打完本线开场
		if XTianqiLine.door_blocked(s):
			await XTianqiLine.run_door(self, s)
	_opening = false
	if XTianqiLine.door_blocked(s):
		return {}
	s.map_id = HALL
	visited.clear()
	if XTianqiSummit.intercepts(s, HALL, DOOR):
		await XTianqiSummit.run_event(self, s, HALL, DOOR)
	else:
		await _run_event(HALL, DOOR, func(p): return p.list.any(func(c): return int(c.code) == 201))
		if visited.is_empty():
			return {}
		var m := int(visited[-1])
		var want: Array = XGuardianRework.TROOPS.values().map(func(x): return int(x))
		if not _has_guardian(m, want):   # 门没直接送到守层者那张图（29 层先到鬼城）：跑那张图上通往守层者的传送事件
			for e in XDB.map(m).get("events", []):
				if e is Dictionary and visited[-1] == m:
					await _run_event(m, int(e.id), func(p): return p.list.any(func(c): return int(c.code) == 201 and int(c.parameters[0]) == 0 and XZhenqi.parse_floor(str(XDB.rec("MapInfos", int(c.parameters[1])).get("name", ""))) == f and _has_guardian(int(c.parameters[1]), want)))
			m = int(visited[-1])
		for e in XDB.map(m).get("events", []):
			if e is Dictionary and fights.is_empty() and e.pages.any(func(p): return _fights_of(p).any(func(t): return want.has(t))):
				await _run_event(m, int(e.id), func(p): return _fights_of(p).any(func(t): return want.has(t)))
	return fights[0] if fights.size() == 1 else {}


func _has_guardian(m: int, want: Array) -> bool:
	return XDB.map(m).get("events", []).any(func(e): return e is Dictionary and e.pages.any(func(p): return _fights_of(p).any(func(t): return want.has(t))))


func _fights_of(p: Dictionary) -> Array:
	return p.list.filter(func(c): return int(c.code) == 301 and int(c.parameters[0]) == 0).map(func(c): return int(c.parameters[1]))


func _run_event(m: int, id: int, pick: Callable) -> void:
	for e in XDB.map(m).get("events", []):
		if e is Dictionary and int(e.id) == id:
			for p in e.pages:
				if pick.call(p):
					MVInterpreter.steps = 0
					await MVInterpreter.new(self, m, id, p.list.duplicate(true)).run()
					return
