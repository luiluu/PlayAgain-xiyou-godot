extends Node
## T928 启封深渊修复（第 1～6、10、11 条；分节标号同派单）：
## 1 十五层未知存在货架；2 五张图跑整份通关奖励；3 没层号的图按 D509 固定层、另定层的场次照 D505；4 厄运王座的门都通魔王之渊；
## 5 货架和掉落里没有没人能穿的、停产的，怪的掉落不空；6 博学者 40 级；能进的 30 张深渊逐张进真地图打赢一次（33 张里 151、159、216 不在切片）（商人、点数、去向）；西游档零差异。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DH := preload("res://tests/xiyou_dungeon.gd")
const DEAD_SAMPLE := ["armor:935", "armor:3586", "armor:4140", "weapon:1526", "weapon:2005"]

var results: Array = []
var kit: Kit
var opened := 0


## 真地图场景，战斗换成真 XBattleLogic 直接打倒
class WinMap extends XMapScene:
	var says: Array = []
	var fights: Array = []
	var shops := 0
	func toast(text) -> void:
		says.append(str(text))
	func open_merchant29() -> void:
		shops += 1
	func start_battle(troop_id: int, _can_escape: bool, _can_lose: bool, _random := false, _hang := false) -> int:
		fights.append(win(troop_id))
		return 0
	static func win(troop_id: int) -> Dictionary:
		var s := XState.current
		var lg := XBattleLogic.new()
		lg.setup(troop_id, s, XBattleRandom.create("0000000000000928"))
		var hp := 0.0
		for e in lg.enemies:
			hp += e.mhp
			e.hp = 0.0
			if not e.state_ids.has(1):
				e.add_new_state(1)
		lg.resolve_collapses()
		lg.grant(lg.rewards())
		lg.end_battle(0)
		return {"troop": troop_id, "hp": hp}


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _run() -> void:
	GameApp.fast_headless_frames()
	kit = Kit.new("xiyou_t928_abyss")
	_shelves()
	_drops()
	_floors()
	await _gate()
	await _all_abyss()
	await _xiyou()
	MVInterpreter.fixed_random = -1.0
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


static func key_of(d: Dictionary) -> String:
	return "%s:%d" % ["weapon" if str(d.db) == "Weapons" else "armor", int(d.id)]


var _wearers: Array = []
## 有没有角色真能穿（XActor.can_equip，99 级）
func wearable(k: String) -> bool:
	var s := XState.current
	if _wearers.is_empty():
		var t: Array = XDB.table("Actors")
		var seen := {}
		for i in range(1, t.size()):
			if not t[i] is Dictionary or str(t[i].get("name", "")) == "" or seen.has(int(t[i].classId)) or XImportedBalance.is_disabled_actor(i):
				continue
			seen[int(t[i].classId)] = true
			var a := XActor.new().setup(i)
			a._lv = 99
			_wearers.append(a)
	var item := XGear.template(k.get_slice(":", 0), int(k.get_slice(":", 1)))
	return not item.is_empty() and not XTianqiWeaponRework.blocks_gear(s, str(item.kind), int(item.base)) and _wearers.any(func(a): return a.can_equip(item))


func rows_of(e: Dictionary) -> Array:
	var out := []
	for d in e.get("dropItems", []):
		if int(d.get("kind", 0)) in [2, 3] and float(d.get("denominator", 0)) > 0:
			out.append(["%s:%d" % ["weapon" if int(d.kind) == 2 else "armor", int(d.dataId)], 1.0 / float(d.denominator)])
	for x in XBattleLogic._extra_drops(e):
		if int(x.kind) in [2, 3]:
			out.append(["%s:%d" % ["weapon" if int(x.kind) == 2 else "armor", int(x.id)], float(x.rate)])
	return out


# ---- 1、5、6 ----

func _shelves() -> void:
	Kit.new_game()
	check("sample_dead", DEAD_SAMPLE.all(func(k): return not wearable(k)), DEAD_SAMPLE.filter(wearable))
	var routes: Dictionary = XDB.table("CodexMerchants").routes
	for m in routes:
		var pool: Array = XAbyssMerchant.route(int(m)).pool
		var bad := pool.map(key_of).filter(func(k): return not wearable(k))
		check("shelf.%s" % m, not pool.is_empty() and bad.is_empty(), bad)
	var p160: Array = XAbyssMerchant.route(160).pool
	var n := {"武器": 0, "防具": 0, "饰品": 0}
	for d in p160:
		n[XAbyssMerchant.group(d)] += 1
	check("shelf160.groups", p160.size() == 16 and n["武器"] == 7 and n["防具"] == 6 and n["饰品"] == 3, n)
	check("shelf160.all_40_immortal", p160.all(func(d):
		var r := XAbyssMerchant.item(d)
		return int(r.meta.req_level) == 40 and XQuality.grade(r) == XQuality.grade(XDB.rec("Armors", 1579))), p160)
	for g in n:
		check("shelf160.treasure.%s" % g, _bodies160(g) > 0)
	var a := XGear.template("armor", 1583)
	check("boxue_40", int(a.meta.req_level) == 40 and str(a.note).contains("<req_level:40>") and str(a.note).contains("等级需求:40") and not str(a.note).contains("等级需求:1 "), a.meta)
	var low := XActor.new().setup(int(XState.current.party[0]))
	low._lv = 39
	check("boxue_39_no", not low.can_equip(a))


## 覆盖层前后，全部敌人掉落行里的装备多了哪些、少了哪些（通用池从这里挑）
func _pool_delta() -> Array:
	var sets := [{}, {}]
	for e in XDB.table("Enemies"):
		if not e is Dictionary:
			continue
		for i in 2:
			var x: Dictionary = XTianqiAbyss.enemy(e) if i == 1 else e
			for d in x.get("dropItems", []):
				if int(d.get("kind", 0)) in [2, 3] and float(d.get("denominator", 0)) > 0:
					sets[i]["%d:%d" % [int(d.kind), int(d.dataId)]] = true
			for d in XBattleLogic._extra_drops(x):
				if int(d.kind) in [2, 3]:
					sets[i]["%d:%d" % [int(d.kind), int(d.id)]] = true
	var plus: Array = sets[1].keys().filter(func(k): return not sets[0].has(k))
	var minus: Array = sets[0].keys().filter(func(k): return not sets[1].has(k))
	plus.sort()
	minus.sort()
	return [plus, minus]


func _bodies160(g: String) -> int:
	var s := XState.current
	s.map_id = 160
	return XTianqiMerchant.bodies(s, g, "treasure").size()


func _drops() -> void:
	Kit.new_game()
	var routes: Dictionary = XDB.table("CodexMerchants").routes
	var raw: Array = XDB.table("Enemies")
	var seen := {}
	for m in routes:
		for id in routes[m].enemyIds:
			seen[int(id)] = true
	var bad := []
	var empty := []
	var rate := []
	for id in seen:
		var now := rows_of(XDB.rec("Enemies", id))
		var was := rows_of(raw[id])
		if now.is_empty() and not was.is_empty():
			empty.append(id)
		for r in now:
			if not wearable(r[0]):
				bad.append([id, r[0]])
		now = now.filter(func(r): return not XTianqiAbyssWeapons.has_new("Weapons", int(r[0].get_slice(":", 1))) or not r[0].begins_with("weapon:"))  # T931、T932 加的行另有专项
		# 换件的概率照原行：除 160 五只外，概率的多重集是原来的子集
		if not (id >= 584 and id <= 588):
			var left := was.map(func(r): return snappedf(r[1], 1e-7))
			for r in now:
				var at := left.find(snappedf(r[1], 1e-7))
				if at < 0:
					rate.append([id, r])
				else:
					left.remove_at(at)
	check("drops.wearable", bad.is_empty(), bad)
	check("drops.not_empty", empty.is_empty(), empty)
	check("drops.same_rate", rate.is_empty(), rate)
	var all := []
	for id in range(584, 589):
		var r := rows_of(XDB.rec("Enemies", id))
		check("drops.160.%d" % id, r.size() >= 3 and r.all(func(x): return is_equal_approx(x[1], 0.005)), r)
		all.append_array(r.map(func(x): return x[0]))
	all.sort()
	var want: Array = XAbyssMerchant.route(160).pool.map(key_of)
	want.sort()
	check("drops.160.covers_shelf", all == want, all)
	check("drops.items_kept", XBattleLogic._extra_drops(XDB.rec("Enemies", 584)).filter(func(x): return int(x.kind) == 1).size() == 2)
	check("drops.pool_has_no_dead", XTianqiGear.drop_pool().filter(func(r): return XTianqiAbyss.dead("Weapons" if int(r[0]) == 2 else "Armors", int(r[1])) and not int(r[1]) in [3586, 2667, 4135, 4476, 4477]).is_empty())


# ---- 3 ----

func _floors() -> void:
	var pd := _pool_delta()
	var add931: Array = XTianqiAbyssWeapons.ids().filter(func(i): return i > 8000).map(func(i): return "2:%d" % i)  # T931、T932 启封新武器也进通用池
	add931.append_array(["2:1396", "3:2604"])
	add931.sort()
	check("pool_delta_plus", pd[0] == add931, pd[0])
	var gone: Dictionary = {}
	for k in XTianqiAbyss.data().remove:
		gone[str(k).replace("weapon", "2").replace("armor", "3")] = true
	check("pool_delta_minus_only_dead", pd[1].size() == 41 and pd[1].all(func(k): return gone.has(k)), pd[1])
	var s := Kit.new_game()
	s.set_variable(20, 30)
	var maps: Dictionary = XTianqiEnemyLine.table().floor_by.maps
	var bad := []
	for m in maps:
		s.map_id = int(m)
		var f := int(maps[m].floor)
		var got := [XDungeon.map_floor(int(m)), XZhenqi.map_floor(int(m)), XDungeon.boss_floor(int(m)), XTianqiSegAlien.floor_of(s), XTianqiCombat_floor(s)]
		if got.any(func(x): return int(x) != f):
			bad.append([m, f, got])
	check("floors.all_from_table", bad.is_empty() and maps.size() == 37, bad)
	check("floors.others_same", XDungeon.map_floor(37) == 13 and XDungeon.map_floor(4) == 0 and XDungeon.map_floor(19) == 0)
	# 另定层的：主席在牛马之森（23）、工会（17）都按 16；同图别的首领按图
	for row in [[138, 661, 16], [198, 668, 16], [138, 592, 23]]:
		s.map_id = row[0]
		var lg := XBattleLogic.new()
		lg.setup(row[1], s, XBattleRandom.create("0000000000000928"))
		check("floors.fight.%d.%d" % [row[0], row[1]], XDungeon.fight_floor(row[0]) == row[2] and XTianqiDrop.floor_of(s) == row[2], XDungeon.fight_floor(row[0]))
		lg.end_battle(1)
		check("floors.fight_cleared.%d.%d" % [row[0], row[1]], XDungeon.fight_floor(row[0]) == XDungeon.map_floor(row[0]))


	# 死亡线两场剧情战借勇者之塔的图，按 5 层（D509 表 presets）
	s = Kit.new_game("jianxian", "death")
	for row in [["omen", 82, 291], ["spread", 84, 294]]:
		s.map_id = row[1]
		check("floors.death.%s.prepare" % row[0], XTianqiDeathAlien.prepare(row[0], s))
		var lg := XBattleLogic.new()
		lg.setup(row[2], s, XBattleRandom.create("0000000000000928"))
		check("floors.death.%s" % row[0], XDungeon.fight_floor(row[1]) == 5 and XTianqiSegAlien.floor_of(s) == 5, [XDungeon.fight_floor(row[1]), lg.get_meta(XTianqiDeathAlien.META, {}).get("preset")])
		lg.end_battle(1)


func XTianqiCombat_floor(s: XState) -> int:
	return XDungeon.fight_floor(s.map_id)


# ---- 4 ----

func _gate() -> void:
	# 变量 136（1～2）、107（1～3）四种组合都到 107；用事件里进门那一段，定死随机数逐个试
	for r in [0.05, 0.35, 0.5, 0.65, 0.95]:
		var s := Kit.new_game()
		s.map_id = 80
		s.set_variable(106, 1)
		var list: Array = DH.event_rec(80, 13).pages[2].list
		var at := -1
		for i in list.size():
			if int(list[i].code) == 111 and list[i].parameters.slice(0, 4) == [1.0, 106.0, 0.0, 1.0]:
				at = i
		var host = DH.DungeonHost.new()
		add_child(host)
		host.picks = [0]
		MVInterpreter.fixed_random = r
		await MVInterpreter.new(host, 80, 13, list.slice(at).duplicate(true)).run()
		var moves: Array = host.trace.filter(func(t): return str(t.get("t")) == "transfer")
		check("gate.%s" % r, moves.size() == 1 and int(moves[0].map) == 107 and int(moves[0].x) == 19 and int(moves[0].y) == 24 and s.map_id == 107, [moves, s.map_id])
		host.queue_free()


# ---- 2 ＋ 逐张 ----

## 深渊图的首领页：调 CE1439 或补了奖励的那页 [事件, 页]
static func boss_page(m: int) -> Array:
	if XAbyssMerchant.EXTRA_PAGES.has(m):
		return XAbyssMerchant.EXTRA_PAGES[m][0]
	for e in XDB.map(m).events:
		if e == null:
			continue
		for i in e.pages.size():
			var list: Array = e.pages[i].list
			if list.any(func(c): return int(c.code) == 301) and list.any(func(c): return int(c.code) == 117 and int(c.parameters[0]) == 1439):
				return [int(e.id), i]
	return []


func _enter(m: int) -> WinMap:
	var s := XState.current
	s.map_id = 4
	XYunshangOrders.on_map_setup(s, 4, m)
	XAbyssMerchant.on_map_setup(s, 4, m)
	s.map_id = m
	s.x = 9
	s.y = 10
	var map := WinMap.new()
	add_child(map)
	for _f in 600:
		await get_tree().process_frame
		if map.player != null and map.map_id == m and not map.busy:
			break
	return map


func _all_abyss() -> void:
	var n := 0
	for k in XDB.table("CodexMerchants").routes:
		var m := int(k)
		if not FileAccess.file_exists("res://modes/xiyou/generated/maps/Map%03d.json" % m):
			continue
		n += 1
		var s := Kit.new_game()
		s.set_variable(20, 26)
		MVInterpreter.fixed_random = 0.1
		var map := await _enter(m)
		var page := boss_page(m)
		check("abyss.%d.enter" % m, map.player != null and map.map_id == m and not page.is_empty(), page)
		if page.is_empty():
			map.queue_free()
			continue
		var mastery: int = 0
		for t in s.boss_mastery.values():
			mastery += int(t)
		XMessageBox.auto_answers = [1] if m == 175 else [0, 1]
		var list: Array = DH.event_rec(m, page[0]).pages[page[1]].list
		await MVInterpreter.new(map, m, int(page[0]), list).run()
		var got := 0
		for t in s.boss_mastery.values():
			got += int(t)
		var key := XAbyssMerchant.layer_key(m)
		var pts := XAbyssMerchant.balance(s, key)
		check("abyss.%d.won" % m, map.fights.size() == 1 and float(map.fights[0].hp) > 0 and (XAbyssMerchant.route(m).troops as Array).any(func(t): return int(t) == int(map.fights[0].troop)), map.fights)
		check("abyss.%d.points" % m, pts >= 8 and map.says.filter(func(x): return x.contains("战利品点 +")).size() == 1, [key, pts, map.says])
		check("abyss.%d.full_reward" % m, got == mastery + 1, [mastery, got])
		var tail := "商人已现身。" if m == 175 else "商人已现身，前往对话即可交易。"  # 启封定稿；西游档原文由 xiyou_t621_merchant、xiyou_merchant29 看
		check("abyss.%d.text" % m, map.says.any(func(x): return x.begins_with("获得") and x.contains("战利品点 +%d（本层共 %d 点）。" % [pts, pts]) and x.ends_with(tail)), map.says)
		check("abyss.%d.merchant" % m, map.says.any(func(x): return x.contains("商人已现身")) and (m != 175 or map.shops == 1) and (m == 175 or map.shops == 0), [map.says, map.shops])
		var here: int = int(s.map_id)
		check("abyss.%d.where" % m, here == (147 if m == 175 else m), here)
		if here == m:
			check("abyss.%d.shelf_open" % m, XAbyssMerchant.has_merchant(s) and not XAbyssMerchant.pool(s).is_empty())
			var no := str(XTianqiMerchant.draw(s, "collection", "", "recast"))
			XAbyssMerchant.run(s).used = int(XAbyssMerchant.config().visitLimit)
			var out := str(XTianqiMerchant.draw(s, "treasure", ""))
			check("abyss.%d.refuse_text" % m, no == "深渊商人不出「再动」「战技回响」「魔法回响」词条。" and out == "本次交易次数已用尽。", [no, out])
		map.queue_free()
		await get_tree().process_frame
	# 33 张里 151、159、216 是故意留着没用的（不在切片，进不去）；能进的 30 张都打了
	check("abyss.count_30", n == 30, n)
	await _to_unknown()
	# 天之上三张一份账
	var s2 := Kit.new_game()
	for m in [107, 110, 113]:
		XAbyssMerchant.on_map_setup(s2, 4, m)
		s2.map_id = m
		XAbyssMerchant.battle_started(s2, int(XAbyssMerchant.route(m).troops[0]))
		XAbyssMerchant.battle_ended(0)
		await XAbyssMerchant.complete(s2)
	check("sky.one_ledger", XAbyssMerchant.balance(s2, "layer:天之上:abyss") == 30, XAbyssMerchant.ledger(s2))


# ---- 11 选去未知存在，两份点都给；10 图名 ----

func _to_unknown() -> void:
	var n := 0
	for m in XAbyssMerchant.LAYERS:
		if XAbyssMerchant.is_unknown(m) or not FileAccess.file_exists("res://modes/xiyou/generated/maps/Map%03d.json" % m):
			continue
		var page := boss_page(m)
		var list: Array = DH.event_rec(m, page[0]).pages[page[1]].list
		if not list.any(func(c): return int(c.code) == 201 and int(c.parameters[0]) == 0 and XAbyssMerchant.is_unknown(int(c.parameters[1]))):
			continue
		n += 1
		var s := Kit.new_game()
		s.set_variable(20, 26)
		MVInterpreter.fixed_random = 0.1
		var map := await _enter(m)
		var key := XAbyssMerchant.layer_key(m)
		XAbyssMerchant.ledger(s).misses[key] = 1
		XMessageBox.auto_answers = [0] if m == 175 else [0, 0]
		await MVInterpreter.new(map, m, int(page[0]), list).run()
		var to := int(s.map_id)
		var first := XAbyssMerchant.balance(s, key)
		check("unknown.%d.moved" % m, XAbyssMerchant.is_unknown(to), to)
		check("unknown.%d.points" % m, first >= 8 and map.says.filter(func(x): return x.contains("战利品点 +")).size() == 1, [first, map.says])
		# 领了点就走：不提商人；保底计数不动（175 是当场开商人那条，照掷）
		if not list.any(func(c): return int(c.code) == 117 and int(c.parameters[0]) == 1439 and list.find(c) < _unknown_at(list)) and m != 175:
			check("unknown.%d.no_roll" % m, not map.says.any(func(x): return x.contains("商人")) and int(XAbyssMerchant.ledger(s).misses[key]) == 1, [map.says, XAbyssMerchant.ledger(s)])
		var up := boss_page(to)
		XMessageBox.auto_answers = [0]
		await MVInterpreter.new(map, to, int(up[0]), DH.event_rec(to, up[0]).pages[up[1]].list).run()
		check("unknown.%d.second" % m, XAbyssMerchant.balance(s, XAbyssMerchant.layer_key(to)) >= 8 and XAbyssMerchant.balance(s, key) == first, XAbyssMerchant.ledger(s))
		map.queue_free()
		await get_tree().process_frame
	check("unknown.count", n >= 17, n)
	for r in [[177, "深渊:未知存在"], [167, "深渊:浊之深渊"], [168, "深渊:蚀之魔渊"]]:
		check("name.%d" % r[0], str(XDB.rec("MapInfos", r[0]).name) == r[1] and str(XDB.map(r[0]).displayName) == r[1] and str(XAbyssMerchant.route(r[0]).name) == r[1], [XDB.rec("MapInfos", r[0]).name, XDB.map(r[0]).displayName])


static func _unknown_at(list: Array) -> int:
	for i in list.size():
		if int(list[i].code) == 201 and XAbyssMerchant.is_unknown(int(list[i].parameters[1])):
			return i
	return -1


# ---- 西游档零差异 ----

func _xiyou() -> void:
	var s := XState.new_game_blank()
	XState.current = s
	XTextFix.sync_mode()
	check("xiyou.mode", not XTianqi.active(s))
	var raw_e: Array = XDB.table("Enemies")
	var raw_a: Array = XDB.table("Armors")
	var diff := []
	for id in range(1, raw_e.size()):
		if XTianqiAbyss.data().drops.has(str(id)) and (XTianqiAbyss.touches("Enemies", id) or rows_of(XDB.rec("Enemies", id)) != rows_of(raw_e[id])):
			diff.append(id)
	check("xiyou.enemies_same", diff.is_empty(), diff)
	check("xiyou.boxue_same", is_same(XDB.rec("Armors", 1583), raw_a[1583]))
	var routes: Dictionary = XDB.table("CodexMerchants").routes
	check("xiyou.routes_same", routes.keys().all(func(m): return is_same(XAbyssMerchant.route(int(m)), routes[m])))
	check("xiyou.floors_same", XDungeon.map_floor(107) == 0 and XDungeon.map_floor(82) == 1 and XDungeon.map_floor(67) == 0 and XZhenqi.map_floor(107) == 0)
	# 补的那条在西游档只领点，不跑 CE1439
	XAbyssMerchant.on_map_setup(s, 4, 107)
	s.map_id = 107
	var host = DH.DungeonHost.new()
	add_child(host)
	XAbyssMerchant.battle_started(s, 344)
	XAbyssMerchant.battle_ended(0)
	XDungeon.battle_finished(344, 0, 107)
	await MVInterpreter.new(host, 107, 5, [{"code": 355, "indent": 0, "parameters": [XAbyssMerchant.EXTRA_JS]}, {"code": 0, "indent": 0, "parameters": []}]).run()
	check("xiyou.extra_only_merchant", s.boss_mastery.is_empty() and XAbyssMerchant.balance(s, "layer:天之上:abyss") == 10, [s.boss_mastery, XAbyssMerchant.ledger(s)])
	check("xiyou.names_same", str(XDB.map(177).displayName) == "深渊:未知存在77" and str(XDB.rec("MapInfos", 167).name) == "深渊:浊之深渊1")
	# 去未知存在照旧不补点
	XAbyssMerchant.on_map_setup(s, 4, 37)
	s.map_id = 37
	XAbyssMerchant.battle_started(s, 145)
	XAbyssMerchant.battle_ended(0)
	await MVInterpreter.new(host, 37, 5, [{"code": 201, "indent": 0, "parameters": [0, 152, 9, 14, 0, 0]}, {"code": 0, "indent": 0, "parameters": []}]).run()
	check("xiyou.unknown_no_points", s.map_id == 152 and XAbyssMerchant.balance(s, "layer:13:abyss") == 0, XAbyssMerchant.ledger(s))
	# 门照原来：提示后走离开
	host.trace.clear()
	host.picks = [0]
	s.map_id = 80
	s.set_variable(106, 1)
	MVInterpreter.fixed_random = 0.5
	var list: Array = DH.event_rec(80, 13).pages[2].list
	var at := -1
	for i in list.size():
		if int(list[i].code) == 111 and list[i].parameters.slice(0, 4) == [1.0, 106.0, 0.0, 1.0]:
			at = i
	await MVInterpreter.new(host, 80, 13, list.slice(at).duplicate(true)).run()
	check("xiyou.gate_same", s.map_id == 78, s.map_id)
	host.queue_free()
