extends Node
## T919 芙空进阶的稀有料、掉落、两块零件的配方专项（设计 v0.2 第 2.2～2.4 节、第六节卡二）：
## 1) 四档攒点、攒满必出、出了清零、换档不清零；掷中两样各一份；够 3 份就停（做成零件、存进仓库都算，真没了会接着掉）；
## 2) 不在队、没开放、已选路、不是这只首领／这张图、没赢、不在副本里都不掉也不动进度；跑真事件：中途退出、多次进出；
## 3) 读档重打结果一样，换一趟结果会变；进度存读档不丢；
## 4) 配方：齐了能做、只扣该扣的；缺一样做不了且不扣；手里有另一块时有提醒；选路后不列；物品不能卖；
## 5) 西游档没有这四样东西、没有配方、不掉；顺带：没开放的角色查号卷档位不会死循环。

const P := preload("res://modes/xiyou/core/tianqi_fukong_parts.gd")
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var passed := 0
var total := 0


class Host:
	extends "res://tests/xiyou_event_compare.gd".EventHost
	var results := {}  # 敌群 → 结果（0 胜、1 逃、2 败）；没写的胜
	var over := false

	func start_battle(troop_id: int, _can_escape: bool, _can_lose: bool) -> int:
		trace.append({"t": "battle", "troop": troop_id})
		return int(results.get(troop_id, 0))

	func game_over() -> void:
		over = true


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", name, " ", JSON.stringify(detail))


func _run() -> void:
	TestEnv.isolate("xiyou_tianqi_fukong_parts")
	XMessageBox.auto = true
	seed(919)
	XTianqiFukong.clear_cache()
	XTianqiPlaceholders.unlock_override = {181: true}
	_test_items()
	_test_progress()
	_test_rate()
	_test_stop()
	_test_gates()
	_test_reload()
	_test_recipe()
	await _test_event()
	_test_xiyou()
	_test_trumpet()
	XTianqiPlaceholders.unlock_override = {}
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit.call_deferred(0 if passed == total else 1)


# ---- 工具 ----

func _join(s: XState, id: int) -> void:
	XTianqi._joining = true
	s.add_actor(id)
	XTianqi._joining = false


func _state(with_fukong := true) -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))
	var s := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2]])
	XTianqi.take_pending()
	XState.current = s
	if with_fukong:
		_join(s, 181)
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.set_variable(XDungeon.VAR_TIER, 4)
	s.map_id = P.MAP
	return s


func _reload(s: XState) -> XState:
	var t := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState.current = t
	return t


## 打赢一趟（走 XDungeon.battle_finished，和游戏里同一个入口）；返回弹出的提示
func _win(tier := 4, troop := P.LAST_TROOP, map_id := P.MAP, result := 0) -> Array:
	XState.current.set_variable(XDungeon.VAR_TIER, tier)
	var n := XToast.shown.size()
	XDungeon.battle_finished(troop, result, map_id)
	return XToast.shown.slice(n)


func _have(s: XState) -> Array:
	return [s.item_count(P.RED_SOURCE), s.item_count(P.ALIEN_SOURCE)]


func _book(s: XState) -> Dictionary:
	return XTianqiSave.section(s, "fukong")


## 把下一趟摆成必出
func _full(s: XState) -> void:
	_book(s)["prog"] = P.POINT_CAP - 1


func _next_roll(s: XState) -> float:
	return XTianqiRandom.drop_hash(int(XTianqiDrop.store(s).seed), "fukong_source", int(_book(s).get("runs", 0)))


## 把下一趟摆成掷不中（往后挪到一趟点数 4 也不中的）
func _dry(s: XState) -> void:
	while _next_roll(s) < P.POINT_RATE * 4:
		_book(s)["runs"] = int(_book(s).get("runs", 0)) + 1


# ---- 物品 ----

func _test_items() -> void:
	var s := _state()
	for id in P.ITEMS:
		var r := XDB.rec("Items", id)
		check("item_%d" % id, str(r.get("name", "")) == P.ITEMS[id].name and str(r.description).contains(P.ITEMS[id].lore), r.get("name"))
		check("item_icon_%d" % id, XUI.icon_texture(int(r.get("iconIndex", 0))) != null, r.get("iconIndex"))
		s.gain_item(id, 1)
		check("item_no_sell_%d" % id, s.item_count(id) == 1 and int(r.get("price", -1)) == 0 and not XItemMarks.can_sell(r))
		check("item_kept_%d" % id, _reload(s).item_count(id) == 1)
		XState.current = s


# ---- 攒点 ----

func _test_progress() -> void:
	for tier in [1, 2, 3, 4]:
		var s := _state()
		_dry(s)
		var said := _win(tier)
		check("points_tier_%d" % tier, P.progress(s) == tier and _have(s) == [0, 0], P.progress(s))
		check("miss_text_%d" % tier, said == ["实验炉余烬中隐有回响（进度 %d/48）。" % tier], said)
	var s := _state()
	_dry(s)
	_win(1)
	_dry(s)
	_win(4)
	check("tier_change_keeps", P.progress(s) == 5, P.progress(s))
	_book(s)["prog"] = 43
	_dry(s)
	_win(4)
	check("not_yet_47", P.progress(s) == 47 and _have(s) == [0, 0], [P.progress(s), _have(s)])
	_dry(s)
	var said := _win(1)
	check("cap_48_sure", P.progress(s) == 0 and _have(s) == [1, 1], [P.progress(s), _have(s)])
	check("got_text", said == ["获得「红光龙源」「异化龙源」。"], said)


## 掷中的几率跟着点数走，且从没有超过保底趟数（同一公式大量趟数，每趟把手里的清掉免得停）
func _test_rate() -> void:
	for tier: int in [1, 4]:
		var s := _state()
		var hits := 0
		var early := 0
		var streak := 0
		var worst := 0
		var n := 1000
		for i in n:
			var before := P.progress(s)
			_win_quiet(s, tier)
			streak += 1
			if _have(s) != [0, 0]:
				hits += 1
				if before + tier < P.POINT_CAP:
					early += 1
				worst = maxi(worst, streak)
				streak = 0
				s.gain_item(P.RED_SOURCE, -9)
				s.gain_item(P.ALIEN_SOURCE, -9)
		var p := 0.03 * float(tier)
		var want: float = n * p / (1.0 - pow(1.0 - p, 48.0 / tier))
		check("rate_tier_%d" % tier, absf(hits - want) < 4.0 * sqrt(want), [hits, want])
		check("worst_tier_%d" % tier, worst <= 48 / tier and early > 0, [worst, early])


func _win_quiet(s: XState, tier: int) -> void:
	s.set_variable(XDungeon.VAR_TIER, tier)
	P.after_run(s, P.LAST_TROOP, P.MAP)


# ---- 够 3 份就停 ----

func _test_stop() -> void:
	var s := _state()
	for i in 3:
		_full(s)
		_win()
	check("three_each", _have(s) == [3, 3], _have(s))
	_full(s)
	var said := _win()
	check("stop_at_three", _have(s) == [3, 3] and P.progress(s) == 47 and said.is_empty(), [_have(s), P.progress(s), said])
	_mats(s)
	check("make_star", not XCrafting.craft(s, XCrafting.recipe(P.RECIPE_STAR)).is_empty() and s.item_count(P.STAR_FIRE) == 1 and _have(s) == [0, 3], _have(s))
	_full(s)
	_win()
	check("no_more_after_part", _have(s) == [0, 3] and P.progress(s) == 47, _have(s))
	s = _reload(s)
	_win()
	check("no_more_after_part_reload", _have(s) == [0, 3], _have(s))
	# 存进仓库不算少
	XWarehouse.create(s, "<仓库:999>")
	for i in 3:
		check("deposit_%d" % i, XWarehouse.deposit(s, "item", XDB.rec("Items", P.ALIEN_SOURCE)))
	XWarehouse.deposit(s, "item", XDB.rec("Items", P.STAR_FIRE))
	check("stored", _have(s) == [0, 0] and s.item_count(P.STAR_FIRE) == 0)
	_win()
	check("no_more_when_stored", _have(s) == [0, 0], _have(s))
	# 仓库重置清掉＝真的没了：接着掉，不卡死
	XWarehouse.remove(s, "<仓库>")
	_full(s)
	_win()
	check("drops_again_after_lost", _have(s) == [1, 1], _have(s))
	# 只丢了一样：只补缺的那样
	s.gain_item(P.RED_SOURCE, 2)
	_full(s)
	_win()
	check("only_missing_one", _have(s) == [3, 2], _have(s))
	# 两块都做出
	s.gain_item(P.ALIEN_SOURCE, 1)
	_mats(s)
	_mats(s)
	XCrafting.craft(s, XCrafting.recipe(P.RECIPE_STAR))
	XCrafting.craft(s, XCrafting.recipe(P.RECIPE_VEIN))
	check("both_parts", s.item_count(P.STAR_FIRE) == 1 and s.item_count(P.VEIN_BONE) == 1 and _have(s) == [0, 0], _have(s))
	check("held_part", P.held_part(s, "red") and P.held_part(s, "alien") and not P.held_part(s, "base"))
	_full(s)
	_win()
	check("both_parts_stop", _have(s) == [0, 0] and P.progress(s) == 47, _have(s))


# ---- 不该掉的时候 ----

func _test_gates() -> void:
	var cases := {
		"not_in_party": func(s): s.party.erase(181),
		"locked": func(_s): XTianqiPlaceholders.unlock_override = {},
		"route_red": func(s): XTianqiFukong.set_fukong_route(s.actor(181), "red"),
		"route_alien": func(s): XTianqiFukong.set_fukong_route(s.actor(181), "alien"),
		"outside": func(s): s.set_variable(XDungeon.VAR_INSIDE, 0),
	}
	for k in cases:
		var s := _state()
		_full(s)
		cases[k].call(s)
		var said := _win()
		check("gate_" + k, _have(s) == [0, 0] and P.progress(s) == 47 and said.is_empty(), [_have(s), P.progress(s), said])
		if k != "outside":
			check("gate_recipe_" + k, XCrafting.recipe(P.RECIPE_STAR).is_empty() and not XCrafting.recipes().any(func(r): return int(r.id) in [P.RECIPE_STAR, P.RECIPE_VEIN]))
		XTianqiPlaceholders.unlock_override = {181: true}
	for row in [["other_troop", 87, 21, 0], ["other_map", 90, 22, 0], ["escaped", 90, 21, 1], ["lost", 90, 21, 2]]:
		var s := _state()
		_full(s)
		_win(4, row[1], row[2], row[3])
		check("gate_" + row[0], _have(s) == [0, 0] and P.progress(s) == 47, [_have(s), P.progress(s)])


# ---- 读档 ----

func _test_reload() -> void:
	var s := _state()
	_dry(s)
	_win(3)
	var t := _reload(s)
	check("progress_saved", P.progress(t) == 3 and int(_book(t).runs) == int(_book(s).runs), _book(t))
	var same := true
	var seen := {}
	for i in 60:
		var u := _reload(s)
		seed(i)  # 全局随机不影响
		_win_quiet(u, 4)
		var a := [_have(u), P.progress(u)]
		var v := _reload(s)
		seed(i + 1000)
		_win_quiet(v, 4)
		same = same and a == [_have(v), P.progress(v)]
		_win_quiet(s, 4)
		seen[a[0][0]] = true
		s.gain_item(P.RED_SOURCE, -9)
		s.gain_item(P.ALIEN_SOURCE, -9)
	check("retry_same_result", same)
	check("runs_vary", seen.size() == 2, seen)


# ---- 配方 ----

func _mats(s: XState) -> void:
	s.gain_item(P.PRISM_FIRE, 3)
	s.gain_item(P.PRISM_DARK, 3)
	s.gain_item(XTianqiJinran.material_id(), 10)
	s.actor(181).change_level(35)


func _test_recipe() -> void:
	var s := _state()
	var star := XCrafting.recipe(P.RECIPE_STAR)
	var vein := XCrafting.recipe(P.RECIPE_VEIN)
	check("recipes_listed", XCrafting.known(s, star) and XCrafting.known(s, vein) and XCrafting.recipes().filter(func(r): return int(r.id) in [471, 472]).size() == 2)
	check("material_names", star.materials.map(func(m): return [str(XCrafting.item_of(m).name), int(m.amount)]) == [["红光龙源", 3], ["火焰棱石", 3], ["异源", 10]]
		and vein.materials.map(func(m): return [str(XCrafting.item_of(m).name), int(m.amount)]) == [["异化龙源", 3], ["黑暗棱石", 3], ["异源", 10]])
	_mats(s)
	s.gain_item(P.RED_SOURCE, 3)
	check("can_make", XCrafting.craftable(s, star) and XCrafting.amount_craftable(s, star) == 1 and not XCrafting.craftable(s, vein))
	# 每样各缺一个：做不了，什么都不扣
	for m in star.materials:
		s.gain_item(int(m.id), -1)
		var before := JSON.stringify(s.items)
		check("short_%d" % int(m.id), not XCrafting.craftable(s, star) and XCrafting.craft(s, star).is_empty() and JSON.stringify(s.items) == before)
		s.gain_item(int(m.id), 1)
	s.actor(181).change_level(34)
	for a in s.members():
		a.change_level(mini(a.level, 34))
	check("level_34", not XCrafting.craftable(s, star))
	s.actor(181).change_level(35)
	check("no_hint_first", P.craft_hint(s, star) == "" and P.craft_hint(s, vein) == "")
	var gold := s.gold
	var dark := s.item_count(P.PRISM_DARK)
	XCrafting.craft(s, star)
	check("made", s.item_count(P.STAR_FIRE) == 1 and star.materials.all(func(m): return s.item_count(int(m.id)) == 0) and s.item_count(P.PRISM_DARK) == dark and s.gold == gold)
	check("hint_second", P.craft_hint(s, vein) == "「天赫龙核」仅可择一装入，另一块将无法使用。" and P.craft_hint(s, star) == "" and P.craft_hint(s, XCrafting.recipe(1)) == "")
	check("part_saved", _reload(s).item_count(P.STAR_FIRE) == 1)
	# T919 复核：启封的材料卡不写用法；只能做一份的配方底栏写「制作」，能定数量的、锻造的不变
	var battle_item = XDB.table("Items").filter(func(r): return r is Dictionary and str(r.get("name", "")) != "" and int(r.get("occasion", 0)) == 1 and int(r.get("itypeId", 1)) == 1)[0]  # T892：随时可用的不写用法，要挑一件只能战斗用的
	check("card_no_usage", P.ITEMS.keys().all(func(id): return not _card_text(XDB.rec("Items", id)).contains("用法")) and not _card_text(XDB.rec("Items", 1)).contains("用法") and _card_text(battle_item).contains("用法　仅战斗"))
	check("verb_single", XSkinCraftingPage.list_verb(s, star) == "制作" and XSkinCraftingPage.list_verb(s, XCrafting.recipe(1)) == "定数量" and XSkinCraftingPage.list_verb(s, {}) == "定数量")


# ---- 真事件 ----

func _dungeon_run(host: Host, s: XState, results: Dictionary) -> void:
	s.map_id = P.MAP
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.set_variable(XDungeon.VAR_TIER, 4)
	host.trace = []
	host.results = results
	host.over = false
	MVInterpreter.max_steps = 20000
	MVInterpreter.steps = 0
	MVInterpreter.aborted = false
	var list := []
	for e in XDB.map(P.MAP).events:
		if e is Dictionary and int(e.id) == 5:
			list = e.pages[3].list
	await MVInterpreter.new(host, P.MAP, 5, list.duplicate(true)).run()


func _test_event() -> void:
	var s := _state()
	var host := Host.new()
	add_child(host)
	_full(s)
	await _dungeon_run(host, s, {88: 2})
	check("event_lost_midway", host.over and _have(s) == [0, 0] and P.progress(s) == 47, [host.over, _have(s)])
	XDungeon.leave(s)
	await _dungeon_run(host, s, {90: 2})
	check("event_lost_last", _have(s) == [0, 0] and P.progress(s) == 47, _have(s))
	XDungeon.leave(s)
	await _dungeon_run(host, s, {})
	var fights := host.trace.filter(func(e): return e.t == "battle").map(func(e): return int(e.troop))
	check("event_five_bosses", fights == [86, 87, 88, 89, 90], fights)
	check("event_once_per_run", _have(s) == [1, 1] and P.progress(s) == 0, [_have(s), P.progress(s)])
	XDungeon.leave(s)
	var runs := int(_book(s).runs)
	for i in 2:
		_dry(s)
		runs = int(_book(s).runs)
		await _dungeon_run(host, s, {})
		XDungeon.leave(s)
		s = _reload(s)
	check("event_many_runs", P.progress(s) == 8 and int(_book(s).runs) == runs + 1, _book(s))
	host.queue_free()


# ---- 西游档 ----

func _test_xiyou() -> void:
	var s := XState.new_game(1, 1, [])
	XState.current = s
	check("xiyou_mode", not XTianqi.active(s))
	s.set_variable(XDungeon.VAR_INSIDE, 1)
	s.map_id = P.MAP
	s.party.append(181)
	var before := JSON.stringify(s.to_dict())
	for i in 60:
		P.after_run(s, P.LAST_TROOP, P.MAP)
	check("xiyou_no_drop", JSON.stringify(s.to_dict()) == before)
	check("xiyou_no_items", P.ITEMS.keys().all(func(id): return XDB.rec("Items", id).is_empty()))
	check("xiyou_no_recipes", XCrafting.recipe(471).is_empty() and XCrafting.recipe(472).is_empty() and not XCrafting.recipes().any(func(r): return int(r.id) in [471, 472]))


# ---- 号卷档位 ----
	var mat = XDB.table("Items").filter(func(r): return r is Dictionary and str(r.get("name", "")) != "" and int(r.get("occasion", 0)) == 3 and int(r.get("itypeId", 1)) == 1)[0]
	check("xiyou_card_usage", _card_text(mat).contains("用法　不可用"))
	check("xiyou_verb", XSkinCraftingPage.list_verb(XState.current, {"id": 1, "craftMultiple": false}) == "定数量")


func _card_text(rec: Dictionary) -> String:
	return JSON.stringify(XSkinItemPage.card_data(rec).sections)


func _test_trumpet() -> void:
	var s := _state()
	check("tier_open", XTianqiTrumpet.tier_of(s.actor(181)) == XTier.SUPER and XTianqiTrumpet.limit(s.actor(181)) == int(XTianqiTrumpet.data().limit[XTier.SUPER]))
	var a := s.actor(181)
	XTianqiPlaceholders.unlock_override = {}
	check("tier_locked", XTianqiSkills.tier_of(a) == "" and XTianqiTrumpet.tier_of(a) == "弱者" and XPowerBooks.actor_class(a) == "弱者", XTianqiTrumpet.tier_of(a))
	check("limit_locked", XPowerBooks.limit(a) == int(XTianqiTrumpet.data().limit["弱者"]), XPowerBooks.limit(a))
	XTianqiPlaceholders.unlock_override = {181: true}
	var bad := []
	for tier in [XTier.WEAK, XTier.STRONG, XTier.SUPER]:
		for id in XTianqiSkills.ids(tier, true):
			var b := XActor.new().setup(id)
			if XTianqiSkills.tier_of(b) != "" and (XTianqiTrumpet.tier_of(b) != tier or XPowerBooks.actor_class(b) != tier):
				bad.append(id)
	check("tier_others_same", bad.is_empty(), bad)
