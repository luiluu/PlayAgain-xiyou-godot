extends Node
## T1016：启封 34、35、36 层和开场生存战的层号只认正在跑的那一层（XTianqiSummit.floor_on／battle_floor），借来的图名不作数。
## 一、四个场合走真流程（run_floor、_run_rift），开战那一刻真的 setup 一场，每个取层入口都断言。
## 二、大厅再挑战：人在 Map004，这一场仍按 34／35／36 层。
## 三、1～33 层抽 5 层：开着和关掉（XTianqiSummit.ENABLED）逐项一样。
## 四、21～33 层逐层：守层者本人（化形、终焉）结算读到的弱、抗、免等于本层牌组；同层的稀有异化怪仍只有免疫。
## 五、大厅买的天平进 34～36 层还在；跑完、换存档不留层号；西游档照旧认图名。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const LINES := ["war", "death", "famine", "plague"]
var results := []
var kit: Kit


## 地图场景替身：换图改 s.map_id，开战真的 setup 一场并把各入口记下
class Host extends RefCounted:
	var probe: Callable
	var seen := []
	var on_map := []
	func show_text(_f: String, _i: int, _l: Array) -> void:
		pass
	func show_text_with_choices(_f: String, _i: int, _l: Array, _o: Array, _c: int) -> int:
		return 0
	func transfer(id: int, _x: int, _y: int, _d: int, _fade := 0) -> void:
		XState.current.map_id = id
		on_map.append([id, XDungeon.map_floor(id)])
	func start_battle(troop: int, _e: bool, _l: bool, _r := false) -> int:
		var s := XState.current
		var logic := XBattleLogic.new()
		logic.setup(troop, s, XBattleRandom.create(XRandomStream.hex64(1016)))
		XHonghuang.battle_started(s, troop)
		seen.append(probe.call(s, logic, troop))
		logic.end_battle(2)
		return 2


## 所有取层入口（战斗中）
static func probe(s: XState, logic, troop: int) -> Dictionary:
	return {
		"map": s.map_id,
		"map_floor": XDungeon.map_floor(s.map_id),
		"zhenqi": XZhenqi.map_floor(s.map_id),
		"fight": XDungeon.fight_floor(s.map_id),
		"boss": XDungeon.boss_floor(s.map_id),
		"power": int(XHonghuang.power_battle.floor),
		"seg": XTianqiSegAlien.floor_of(s),
		"rift": XRiftAlien.floor_of(s),
		"scale": XTianqiMoney.scale_floor_now(s),
		"drop": XTianqiDrop.floor_of(s),
		"growth": int(XTianqiGrowth.facts(s, logic).map_floor),
		"growth_ok": XTianqiGrowth.floor_ok(s, logic),
		"breaker": XTianqiBreaker.drop_floor(s, troop),
		"place": XTianqiResist.place_floor(s),
		"resist": XTianqiResist.current_floor(logic, s),
		"line": int(XTianqiEnemyLine.floor_info(logic, s).floor),
		"affix": XTianqiSkillAffix.counts(logic),
		"mijing": XDungeon.mijing_tier(XDungeon.map_floor(s.map_id)),
		"tint": XTianqiLook.floor_tint(s, s.map_id) != Color.WHITE,
		"alien": XTianqiAlienGear.alien_units(logic).map(func(r): return r.level),
		"foes": logic.enemies.map(func(e): return [e.enemy_id, e.display_name(), range(8).map(func(i): return e.param(i)), e.xparam(3), XTianqiCombat.enemy_floor(e), XTianqiElements.enemy_profile(e, logic, s)]),
	}


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state(line: String, v20: int, opening := true) -> XState:
	var s := Kit.new_game("lianyu", line)
	XState.current = s
	s.set_variable(20, v20)
	s.map_id = XTianqi.HALL_MAP
	XTianqiLine.progress(line, s)["stage"] = XTianqiLine.stage_done(line) if opening else XTianqiLine.stage_done(line) - 1
	return s


func _run() -> void:
	kit = Kit.new("xiyou_t1016_top_floors")
	for line in LINES:
		for n in [34, 35, 36]:
			await _top(line, n)
			await _again(line, n)
		await _survival(line)
	_low()
	_guardians()
	_scale()
	_edges()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 一场里逐个入口断言；want 里写了的键照写的，其余都要等于 n
func _entries(tag: String, got: Dictionary, n: int, want: Dictionary) -> void:
	for k in ["map_floor", "zhenqi", "fight", "boss", "power", "seg", "rift", "scale", "drop", "growth", "breaker", "place", "resist", "line"]:
		var w: int = int(want.get(k, n))
		_check("%s.%s" % [tag, k], int(got[k]) == w, [got[k], w])
	for k in ["growth_ok", "affix", "mijing", "tint", "alien"]:
		if want.has(k):
			_check("%s.%s" % [tag, k], got[k] == want[k], [got[k], want[k]])


func _want(n: int) -> Dictionary:
	# 掉落表只有 1～30 层：31 层起不掉通用装备；漩涡异化表到 30 层封顶。鸿钧借 33 层守层者的敌群，破印兵器先认敌群
	var w := {"rift": 30, "drop": 0, "growth_ok": true, "affix": true, "mijing": 4, "tint": false, "alien": ["zhongyan"] if n == 34 else []}
	if n == 34:
		w["breaker"] = 33
	return w


func _top(line: String, n: int) -> void:
	var s := _state(line, n)
	var h := Host.new()
	h.probe = probe
	await XTianqiSummit.run_floor(h, s, n)
	var tag := "%s.%d" % [line, n]
	_check(tag + ".fought", h.seen.size() == 1, h.seen.size())
	if h.seen.size() == 1:
		_entries(tag, h.seen[0], n, _want(n))
		if n == 34:
			var deck: Dictionary = XTianqiElements.fixed_deal(s, "hongjun")
			var got: Dictionary = h.seen[0].foes[0][5]
			_check(tag + ".deck", got.weak == deck.weak and got.resist == deck.resist and got.immune == deck.immune and [deck.weak.size(), deck.resist.size(), deck.immune.size()] == [2, 2, 1], got)
			_check(tag + ".boss_floor", h.seen[0].foes[0][4] == 34)
		_check(tag + ".arrive", h.on_map[0] == [158 if n != 35 else 157, n], h.on_map)
	_check(tag + ".left", XDungeon.map_floor(s.map_id) == 0 and XTianqiSummit._at == 0 and XTianqiEnemyLine.fight_floor(s.map_id) == 0, s.map_id)


func _again(line: String, n: int) -> void:
	var s := _state(line, 36)
	var h := Host.new()
	h.probe = probe
	await XTianqiSummit.rechallenge(h, s, n)
	var tag := "again.%s.%d" % [line, n]
	_check(tag + ".fought", h.seen.size() == 1, h.seen.size())
	if h.seen.size() == 1:
		var w := _want(n)
		# 人在大厅：地图没有层，天平照最高到达层；这一场的入口仍是 n
		w.merge({"map_floor": 0, "zhenqi": 0, "scale": 36, "mijing": 1}, true)
		_entries(tag, h.seen[0], n, w)


func _survival(line: String) -> void:
	var s := _state(line, 6, false)
	var h := Host.new()
	h.probe = probe
	XTianqiSummit.enter(36)  # 上一个存档跑到一半留下的层号不能带进来
	await XTianqiLine._run_rift(h, s, line)
	var tag := line + ".survival"
	_check(tag + ".fought", h.seen.size() == 1, h.seen.size())
	if h.seen.size() == 1:
		_entries(tag, h.seen[0], 6, {"growth_ok": true, "affix": false, "mijing": 1, "tint": true, "alien": []})
		_check(tag + ".arrive", h.on_map[0] == [158, 6], h.on_map)


func _low() -> void:
	for row in [[5, 10], [11, 20], [20, 55], [31, 148], [33, 157]]:
		var f: int = row[0]
		var out := []
		for on in [true, false]:
			XTianqiSummit.ENABLED = on
			var s := _state("war", f)
			s.map_id = row[1]
			s.random_master = XRandomStream.hex64(1016)
			s.orb_seed = 1016
			XTianqiElements.ensure_deck(s, 1016)
			seed(1016)
			var logic := XBattleLogic.new()
			logic.setup(int(XGuardianRework.TROOPS[f]), s, XBattleRandom.create(XRandomStream.hex64(1016)))
			XHonghuang.battle_started(s, logic.troop_id)
			out.append(probe(s, logic, logic.troop_id))
			logic.end_battle(2)
		XTianqiSummit.ENABLED = true
		_check("low.%d.same" % f, JSON.stringify(out[0]) == JSON.stringify(out[1]), out)
		_check("low.%d.floor" % f, int(out[0].map_floor) == f and int(out[0].seg) == f and int(out[0].resist) == f, out[0])


## 本层的图（借图名的不算）
func _map_of(f: int) -> int:
	for i in XDB.table("MapInfos").size():
		if XTianqiEnemyLine.fixed_floor(i) == 0 and XDungeon.parse_floor(str(XDB.rec("MapInfos", i).get("name", ""))) == f:
			return i
	return 0


func _guardians() -> void:
	var rare_id := 0
	for r in XDB.table("Enemies"):
		if r is Dictionary and XTianqiSegAlien.class_of(str(r.get("name", ""))) == "rare":
			rare_id = int(r.id)
			break
	for f in range(21, 34):
		var s := _state("war", f)
		s.map_id = _map_of(f)
		XTianqiElements.ensure_deck(s, 1016)
		var logic := XBattleLogic.new()
		logic.setup(int(XGuardianRework.TROOPS[f]), s, XBattleRandom.create(XRandomStream.hex64(1016)))
		var deck: Dictionary = XTianqiElements.floor_deck(s, f)
		var units := XTianqiAlienGear.alien_units(logic)
		_check("guard.%d.alien" % f, units.size() == 1 and units[0].level == ("huaxing" if f <= 30 else "zhongyan") and XGuardianRework.floor_of(units[0].enemy.enemy_id) == f, units.map(func(u): return [u.level, u.enemy.enemy_id]))
		if units.is_empty():
			continue
		var g: XEnemy = units[0].enemy
		_same_deck("guard.%d" % f, g, logic, s, deck.weak, deck.resist, deck.immune)
		# 同一场里换成稀有怪当异化怪：只继承免疫
		var rare := XEnemy.new()
		rare.setup(rare_id, 3)
		var meta: Dictionary = logic.get_meta(XTianqiWarAlien.META)
		meta.units[rare] = {"tier": units[0].level}
		_same_deck("rare.%d" % f, rare, logic, s, [], [], deck.immune)
		meta.units.erase(rare)
		logic.end_battle(2)


## 档案和逐系结算倍率都要对上
func _same_deck(tag: String, e: XEnemy, logic, s: XState, weak: Array, resist: Array, immune: Array) -> void:
	var p := XTianqiElements.enemy_profile(e, logic, s)
	_check(tag + ".profile", p.weak == weak and p.resist == resist and p.immune == immune, [p, weak, resist, immune])
	var bad := []
	for ei in XTianqiElements.BASE_ELEMENTS:
		var want := "immune" if immune.has(ei) else ("weak" if weak.has(ei) else ("resist" if resist.has(ei) else "neutral"))
		var got: Dictionary = XTianqiElements.element_rate_for(e, int(ei), false, logic, {}, s)
		if got.kind != want:
			bad.append([ei, got, want])
	_check(tag + ".rates", bad.is_empty(), bad)


func _scale() -> void:
	for n in [34, 35, 36]:
		var s := _state("war", n)
		XTianqiMoney.scale_state(s)["goods"] = ["wine"]
		XTianqiSummit.enter(n)
		s.map_id = int(XTianqiSummit.floor_info(n).map)
		XTianqiMoney.scale_sync(s)
		_check("scale.%d.kept" % n, XTianqiMoney.has_good(s, "wine"), XTianqiMoney.money(s))
		XTianqiSummit.enter(0)


func _edges() -> void:
	var s := _state("war", 36)
	_check("edge.158_idle", XDungeon.map_floor(158) == 0 and XZhenqi.map_floor(158) == 0, XDungeon.map_floor(158))
	_check("edge.157_idle", XDungeon.map_floor(157) == 33 and XZhenqi.map_floor(157) == 33)
	XTianqiSummit.enter(36)
	_check("edge.157_while_36", XDungeon.map_floor(157) == 33)
	var plain := XState.new_game(3, 1, [])
	XState.current = plain
	_check("edge.xiyou_same", XDungeon.map_floor(158) == 20 and XDungeon.map_floor(157) == 33 and XZhenqi.map_floor(158) == 0)
	XTianqiSummit.enter(0)
	XState.current = s
