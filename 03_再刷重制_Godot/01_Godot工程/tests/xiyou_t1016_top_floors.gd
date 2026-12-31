extends Node
## T1016：启封 34、35、36 层和开场生存战的层号只认正在跑的那一层（XTianqiSummit.floor_on／battle_floor），借来的图名不作数。
## 一、四个场合走真流程（run_floor、_run_rift），开战那一刻真的 setup 一场，每个取层入口都断言。
## 二、大厅再挑战：人在 Map004，这一场仍按 34／35／36 层。
## 三、1～33 层抽 5 层：开着和关掉（XTianqiSummit.ENABLED）逐项一样。
## 四、21～33 层逐层：守层者本人（化形、终焉）结算读到的弱、抗、免等于本层牌组；同层的稀有异化怪仍只有免疫。
## 五、谁发哪副牌（XTianqiElements.enemy_profile 的身份表）：七印 7 位首领、深渊首领、塔外首领、守层者变身后，化形也留整副；七印精英场里不算首领的化形只有免疫。
## 六、34～36 层中途读档、回标题、读坏档：层号不带进别的存档；战斗快照带着层号还原。
## 七、野外印钥按实际层号；大厅再挑战全灭写对层；借来的图不给每层元素牌组。
## 八、大厅买的天平进 34～36 层还在；跑完、换存档不留层号；西游档照旧认图名。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const LINES := ["war", "death", "famine", "plague"]
var results := []
var kit: Kit


## 地图场景替身：换图改 s.map_id，开战真的 setup 一场并把各入口记下
class Host extends RefCounted:
	var probe: Callable
	var seen := []
	var on_map := []
	var summary := []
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
		summary = XSkin2C.gameover_summary(s, troop)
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
	_bosses()
	_reload()
	_field_keys()
	await _wiped()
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


## 换成化形异化怪（本线异化账里记一笔），返回撤掉用的账
func _huaxing(logic, e: XEnemy) -> Dictionary:
	var meta: Dictionary = logic.get_meta(XTianqiWarAlien.META, {"units": {}})
	meta.units[e] = {"tier": "huaxing"}
	logic.set_meta(XTianqiWarAlien.META, meta)
	return meta


func _own_deck(tag: String, e: XEnemy, logic, s: XState, key: String) -> void:
	var d: Dictionary = XTianqiElements.fixed_deal(s, key)
	_check(tag + ".sizes", d.weak.size() == 2 and d.resist.size() == 2 and d.immune.size() <= 1, d)
	_check(tag + ".source", XTianqiElements.enemy_profile(e, logic, s).source == "dungeon_boss", XTianqiElements.enemy_profile(e, logic, s))
	_same_deck(tag, e, logic, s, d.weak, d.resist, d.immune)


func _bosses() -> void:
	var s := _state("war", 33)
	XTianqiElements.ensure_deck(s, 1016)
	# 七印：首领用自己的牌（五位借 1～19 层守层者的敌人号），化形也一样；精英没有，化形只有免疫
	for key in XTianqiQiyin.data().seals:
		var info := XTianqiQiyin.seal_info(key)
		s.map_id = int(info.map)
		for boss in [true, false]:
			XTianqiQiyin.set_current(key)
			XTianqiQiyinRule.prepare(key, boss)
			var logic := XBattleLogic.new()
			logic.setup(int(info.troops[-1 if boss else 0]), s, XBattleRandom.create(XRandomStream.hex64(1016)))
			for e in logic.enemies:
				var is_b := XTianqiElements.is_boss_enemy(e)  # 前两场里在原版血条表上的稀有怪（白、殉、震印各一只）也算首领
				var tag := "qiyin.%s.%s.%d" % [key, "boss" if is_b else "elite", e.enemy_id]
				if is_b:
					_own_deck(tag, e, logic, s, "dungeon_boss:qiyin_%d" % e.enemy_id)
				_huaxing(logic, e)
				if is_b:
					_own_deck(tag + ".huaxing", e, logic, s, "dungeon_boss:qiyin_%d" % e.enemy_id)
				else:
					_same_deck(tag + ".huaxing", e, logic, s, [], [], XTianqiElements.floor_deck(s, XTianqiElements._active_floor(logic, s)).immune)
			_check("qiyin.%s.%s.has_boss" % [key, boss], logic.enemies.any(func(e): return bool(e.horseman.rec.get("_qiyin_boss", false))) == boss)
			logic.end_battle(2)
			XTianqiQiyin.set_current("")
	# 深渊首领真开战就是化形；塔外【首领】补一笔化形
	for row in [[107, 344], [113, 383], [184, 640], [211, 717], [_map_of(28), 145], [_map_of(28), 146], [_map_of(28), 20]]:
		s.map_id = int(row[0])
		var logic := XBattleLogic.new()
		logic.setup(int(row[1]), s, XBattleRandom.create(XRandomStream.hex64(1016)))
		var e: XEnemy = logic.enemies[0]
		if int(row[1]) == 20:
			_huaxing(logic, e)
		var tag := "outer.%d" % int(row[1])
		_check(tag + ".alien", XTianqiAlienGear.alien_units(logic).any(func(u): return is_same(u.enemy, e) and u.level == "huaxing"))
		_own_deck(tag, e, logic, s, "dungeon_boss:%d" % e.enemy_id)
		logic.end_battle(2)
	# 守层者残血变身后：还是本层那副
	for row in [[30, 538], [31, 929], [32, 929], [33, 930]]:
		var f: int = row[0]
		s.map_id = _map_of(f)
		var logic := XBattleLogic.new()
		logic.setup(int(XGuardianRework.TROOPS[f]), s, XBattleRandom.create(XRandomStream.hex64(1016)))
		logic.enemy_transform(0, int(row[1]))
		var e: XEnemy = logic.enemies[0]
		_huaxing(logic, e)
		var d: Dictionary = XTianqiElements.floor_deck(s, f)
		_check("transform.%d.id" % f, e.enemy_id == int(row[1]), e.enemy_id)
		_same_deck("transform.%d" % f, e, logic, s, d.weak, d.resist, d.immune)
		logic.end_battle(2)


## 真写盘、真读档：34～36 层跑到一半，读回停在借图上的另一份存档
func _reload() -> void:
	for row in [[35, 157, 33, true, 33], [36, 158, 6, false, 6], [34, 158, 6, false, 6], [36, 158, 0, true, 36]]:
		var s := _state("war", int(row[4]), bool(row[3]))
		s.map_id = int(row[1])
		_check("reload.%s.saved" % str(row), kit.save())
		var running := _state("war", int(row[0]))
		running.map_id = int(row[1])
		XTianqiSummit.enter(int(row[0]))
		XTianqiSummit._rechallenge = int(row[0])
		XTianqiSummit._last = "hongjun"
		XTianqiEnemyLine._last_fight = {"map": int(row[1]), "floor": int(row[0])}
		var back := XSave.load_slot(Kit.SLOT)
		var now := XState.current
		var tag := "reload.%d.%d.%d" % [row[0], row[1], row[2]]
		_check(tag + ".loaded", back and now.map_id == int(row[1]), back)
		_check(tag + ".clean", [XTianqiSummit._at, XTianqiSummit._rechallenge, XTianqiSummit._last, XTianqiSummit._pending] == [0, 0, "", ""] and XTianqiEnemyLine._last_fight.is_empty())
		_check(tag + ".floor", XDungeon.map_floor(now.map_id) == int(row[2]) and XZhenqi.map_floor(now.map_id) == int(row[2]), XDungeon.map_floor(now.map_id))
		_check(tag + ".name", XTianqiSummit.map_name(now, now.map_id, "原名") == "原名")
		_check(tag + ".hud", XTianqiElements.shown_floor(now.map_id) == (33 if row[2] == 33 else 0))
		_check(tag + ".scroll", not XTianqiQiyinRule.scroll_exempt(XBattleLogic.new()))
	# 读坏档：退回原来那份，层号也退回
	var s := _state("war", 35)
	s.map_id = 157
	XTianqiSummit.enter(35)
	var bad := s.to_dict()
	bad["actors"] = {"1": 5}
	_check("reload.bad", XState.from_dict(bad) == null and XState.current == s and XDungeon.map_floor(157) == 35, XTianqiSummit._at)
	# 战斗快照：中间插播一场、清干净，再还原
	XTianqiSummit._last = "hongjun"
	XTianqiEnemyLine._last_fight = {"map": 157, "floor": 35}
	var ctx := XTianqiSave.snapshot_battle_context()
	XState.reset_save_caches()
	_check("snapshot.cleared", XTianqiSummit._at == 0 and XTianqiSummit._last == "")
	XTianqiSave.restore_battle_context(ctx)
	_check("snapshot.restored", XTianqiSummit._at == 35 and XTianqiSummit._last == "hongjun" and XTianqiEnemyLine._last_fight.floor == 35 and XDungeon.map_floor(157) == 35)
	XState._become_current(null)
	_check("title.clean", XTianqiSummit._at == 0 and XTianqiSummit._last == "")


## 真打赢一场（精英敌群必掉），看野外印钥给不给
func _field_keys() -> void:
	for row in [[0, 148, 1], [0, 156, 1], [0, 157, 1], [34, 158, 1], [35, 157, 1], [36, 158, 0], [0, 158, 0], [-1, 158, 0], [0, 4, 0], [0, 234, 0]]:
		var s := _state("war", 36, int(row[0]) >= 0)
		s.map_id = int(row[1])
		XTianqiSummit.enter(maxi(0, int(row[0])))
		var logic := XBattleLogic.new()
		logic.setup(216, s)  # 【精英】龙人禁卫军*3
		var k0 := XTianqiQiyin.keys(s)
		logic.end_battle(0)
		_check("key.%d.%d" % [row[0], row[1]], XTianqiQiyin.keys(s) - k0 == int(row[2]), XTianqiQiyin.keys(s) - k0)
	XTianqiSummit.enter(0)


func _wiped() -> void:
	XSkin2C.GAMEOVER_SUMMARY = true
	for n in [34, 35, 36]:
		var s := _state("war", 36)
		var h := Host.new()
		h.probe = probe
		await XTianqiSummit.rechallenge(h, s, n)
		_check("wiped.%d" % n, not h.summary.is_empty() and str(h.summary[0]).begins_with("第 %d 层" % n), h.summary)
	# 下一场在别处打：不沿用上一场的层
	var s := _state("war", 20)
	s.map_id = _map_of(11)
	var logic := XBattleLogic.new()
	logic.setup(20, s)
	logic.end_battle(2)
	_check("wiped.next", str(XSkin2C.gameover_summary(s, 20)[0]).begins_with("第 11 层"), XSkin2C.gameover_summary(s, 20))
	XSkin2C.GAMEOVER_SUMMARY = false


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
