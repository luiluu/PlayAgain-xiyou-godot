extends Node
## T854 装备当材料的共用判断（XGearSpend）：配方、事件按底子扣，七印熔／分解／献武器，词条吸取、异化分解／取核。
## 每条路径都跑三种档：启封开关关（修之前）、启封开关开、西游档，背包里各放锁定、本命、镶宝珠、普通件，看扣走的是哪件，打印 T854_ROW 表。
## 西游档只记现状：照原版拿背包里第一件，不看锁定。

const G := preload("res://modes/xiyou/core/gear_spend.gd")
const J := preload("res://modes/xiyou/core/tianqi_jinran.gd")
const PLAIN_RECIPE := 115    # 吃三件同底子的防具（产物是灵兽，T868 起启封不卖图纸；这里只借它测扣材料）
const UI_RECIPE := 5         # 图 18 卖它的图纸，打造列表里看得见（115 已藏）
const BENMING_RECIPE := 143  # 三合一，材料是 29 号的本命底本
const BENMING_ACTOR := 29
const TRADE_WEAPON := 1107   # 图 111：范海辛要三把
const TRADE_REWARD := 1984
const FABAO := 13              # 大罗剑胎，拿来喂

var results: Array = []


class FakeHost extends RefCounted:
	var answers: Array = []
	var asked: Array = []
	var said: Array = []
	func show_text(_f: String, _i: int, lines: Array) -> void:
		said.append_array(lines)
	func show_text_with_choices(_f: String, _i: int, lines: Array, options: Array, _cancel: int) -> int:
		said.append_array(lines)
		asked.append(options)
		return int(answers.pop_front()) if not answers.is_empty() else options.size() - 1


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _qf(ids: Array) -> XState:
	var s := XTianqi.start_new_game(3, "jianxian", ids)
	XTianqi.take_pending()
	for id in ids:
		XState.current = s
		s.add_actor(int(id))
		XTianqi.wear_left(s, int(id))
	s.map_id = 0
	XState.current = s
	return s


func _xy() -> XState:
	var s := XState.new_game_blank()
	XState.current = s
	s.add_actor(1)
	return s


## 放一件并打上记号：lock 锁定、gem 镶一颗宝珠、plain 普通
func _put(s: XState, kind: String, base: int, what: String) -> Dictionary:
	var n := s.gear.size()
	s.gain_gear(kind, base, 1)
	if s.gear.size() == n:
		return {}
	var e: Dictionary = s.gear[-1]
	e["_t"] = what
	if what == "lock":
		XItemMarks.toggle_lock(s, e)
	elif what == "gem":
		e.augmentSlots = [XOrbs.socket_type(e)]
		e.augmentSlotEnable = [true]
		e.augmentSlotItems = ["item 2997"]
	return e


## 背包里剩下的记号；差出来的就是扣走的
func _tags(s: XState) -> Array:
	return s.gear.filter(func(e): return e.has("_t")).map(func(e): return str(e._t))


func _taken(before: Array, s: XState) -> Array:
	var left := _tags(s)
	var out := []
	for t in before:
		var i := left.find(t)
		if i >= 0:
			left.remove_at(i)
		else:
			out.append(t)
	out.sort()
	return out


func _row(path: String, bag: Array, taken: Array, done, note := "") -> void:
	print("T854_ROW=", JSON.stringify({"path": path, "bag": bag, "taken": taken, "done": done, "note": note}))


func _materials(s: XState, r: Dictionary) -> void:
	for m in r.materials:
		if str(m.type) == "item":
			s.gain_item(int(m.id), int(m.amount))
	s.gold = 999999
	XCrafting.learn(s, int(r.id))


## 照制作界面走：能做才做
func _craft(s: XState, r: Dictionary) -> bool:
	if not XCrafting.craftable(s, r):
		return false
	return not XCrafting.craft(s, r, 0.0).is_empty()


func _event(list: Array) -> void:
	var f := MVEventCore.new()
	f.list = list
	for i in 400:
		var r := f.advance()
		if r.kind == "done":
			return
		f.waiting_frame().resume(true if r.kind == "command" else 0)


func _page(map_id: int, event_id: int, page: int) -> Array:
	return XDB.map(map_id).events[event_id].pages[page].list


func _state_of(mode: String, ids: Array) -> XState:
	G.ENABLED = mode != "启封·修前"
	return _xy() if mode == "西游" else _qf(ids)


func _run() -> void:
	XMessageBox.auto = true
	seed(20261222)
	XSave.dir_override = "user://test_t854"
	XConfig.path_override = XSave.dir().path_join("options.json")
	DirAccess.make_dir_recursive_absolute(XSave.dir())
	_reach()
	for mode in ["启封·修前", "启封·修后", "西游"]:
		_recipes(mode)
		_events(mode)
	for mode in ["启封·修前", "启封·修后"]:
		_benming(mode)
		await _qiyin(mode)
	_order()
	await _gems_back()
	_others()
	_rewards()
	_ui()
	G.ENABLED = true
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", JSON.stringify(x.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 配方打不打得开 ----

func _teachers() -> Dictionary:  # 配方号 → [公共事件号]
	var out := {}
	for c in XDB.table("CommonEvents"):
		if c is Dictionary:
			for x in c.list:
				var p := str(x.parameters[0]).split(" ") if int(x.code) == 356 else PackedStringArray()
				if p.size() == 3 and p[0] == "crafting" and p[1] == "learn":
					out.get_or_add(int(p[2]), []).append(int(c.id))
	return out


func _reach() -> void:
	var s := _qf([108])
	var teach := _teachers()
	var book := {}   # 公共事件 → 图纸
	for it in XDB.table("Items"):
		if it is Dictionary:
			for e in it.get("effects", []):
				if int(e.code) == 44:
					book.get_or_add(int(e.dataId), []).append(int(it.id))
	var bases := {}
	for id in J.data().benming:
		if str(id).is_valid_int():
			for b in J.legal_bases(int(id)):
				bases[int(b)] = true
	var sold := {}   # 启封过滤后还在货架上的物品 → 图
	for m in range(1, 260):
		if not ResourceLoader.exists("res://modes/xiyou/generated/maps/Map%03d.json" % m) and not FileAccess.file_exists("res://modes/xiyou/generated/maps/Map%03d.json" % m):
			continue
		for e in XDB.map(m).get("events", []):
			if not e is Dictionary:
				continue
			for pg in e.pages:
				var goods: Array = pg.list.filter(func(c): return int(c.code) in [302, 605]).map(func(c): return c.parameters)
				if goods.is_empty():
					continue
				goods = XTianqiWeaponRework.shop_goods(s, XTianqiTrumpet.shop_goods(s, XTianqiSect.shop_goods(s, m, int(e.id), XTianqiTrim.shop_goods(s, m, int(e.id), goods))))
				goods = XTianqiSlotSwap.shop_goods(s, goods)
				for g in goods:
					if int(g[0]) == 0:
						sold.get_or_add(int(g[1]), {})[m] = true
	var gear_n := 0
	var ben := []
	var ben_open := []
	var open := {}
	for r in XCrafting.recipes():
		if not r.materials.any(func(m): return str(m.type) in ["weapon", "armor"]):
			continue
		gear_n += 1
		var is_ben: bool = r.materials.any(func(m): return str(m.type) == "armor" and bases.has(int(m.id)))
		if is_ben:
			ben.append(int(r.id))
			if teach.has(int(r.id)):
				ben_open.append(int(r.id))
		if XTianqiWeaponRework.blocks_recipe(s, int(r.id)):
			continue
		for ce in teach.get(int(r.id), []):
			for it in book.get(ce, []):
				for m in sold.get(it, {}):
					open.get_or_add(m, {})[int(r.id)] = true
	var per := {}
	var all := {}
	for m in open:
		per[m] = open[m].size()
		all.merge(open[m])
	print("T854_REACH=", JSON.stringify({"gear_recipes": gear_n, "benming_recipes": ben.size(), "benming_taught": ben_open, "sold_in_qifeng": all.size(), "per_map": per}))
	_check("benming_recipes_never_taught", ben.size() > 0 and ben_open.is_empty(), [ben, ben_open])
	_check("ui_recipe_sold", open.get(18, {}).has(UI_RECIPE) and not open.has(132), per)  # 132 的灵兽图纸 T868 起不卖


# ---- 配方 ----

func _recipes(mode: String) -> void:
	var r := XCrafting.recipe(PLAIN_RECIPE)
	var mat: Dictionary = r.materials.filter(func(m): return str(m.type) == "armor")[0]
	for bag in [["lock", "lock", "lock"], ["lock", "gem", "plain", "plain", "plain"], ["lock", "plain", "plain"]]:
		var s := _state_of(mode, [108])
		_materials(s, r)
		for w in bag:
			_put(s, "armor", int(mat.id), w)
		var items := s.item_count(180)
		var done := _craft(s, r)
		var t := _taken(bag, s)
		var hint := XCrafting.kept_hint(s, r)
		_row(mode + "·配方", bag, t, done, hint)
		var key := "recipe_%s_%s" % [mode, "".join(bag.map(func(x): return x[0]))]
		if mode == "启封·修后":
			_check(key, not t.has("lock") and not t.has("gem") and done == (bag.size() == 5) and (done or hint.contains("锁定的 ") and s.item_count(180) == items), [t, done, hint])
		else:
			_check(key, done and t.size() == 3 and t.has("lock"), [t, done])


# ---- 事件 ----

func _events(mode: String) -> void:
	for bag in [["lock", "lock", "lock"], ["lock", "gem", "plain", "plain", "plain"]]:
		var s := _state_of(mode, [108])
		s.map_id = 111
		for w in bag:
			_put(s, "weapon", TRADE_WEAPON, w)
		if _tags(s).is_empty():
			_check("event_fixture_" + mode, false, "启封不给 %d" % TRADE_WEAPON)
			return
		var toasts := XToast.shown.size()
		_event(_page(111, 25, 0))
		var t := _taken(bag, s)
		var got := s.item_count(TRADE_REWARD)
		var said: Array = XToast.shown.slice(toasts)
		_row(mode + "·事件（图 111 三把换书）", bag, t, got > 0, " / ".join(said))
		var key := "event_%s_%d" % [mode, bag.size()]
		if mode == "启封·修后":
			_check(key, (t == ["plain", "plain", "plain"] and got == 1) if bag.size() == 5 else (t.is_empty() and got == 0 and said.any(func(x): return str(x).contains("锁定的 3 件"))), [t, got, said])
		else:
			_check(key, t.has("lock") and t.size() == 3 and got == 1, [t, got])


# ---- 本命 ----

func _benming(mode: String) -> void:
	# 配方界面学不到，这里强行学会，只看扣件那一步
	var r := XCrafting.recipe(BENMING_RECIPE)
	var base := int(r.materials[0].id)
	var s := _state_of(mode, [BENMING_ACTOR])
	var own: Dictionary = J.bound_item(s, BENMING_ACTOR)
	var a := s.actor(BENMING_ACTOR)
	var slot := a.equips.find_custom(func(e): return is_same(e, own))
	if slot >= 0:
		XEquipment.change(s, a, slot, null)
	own["_t"] = "本命"
	_put(s, "armor", base, "plain")
	_put(s, "armor", base, "plain")
	_materials(s, r)
	var bag := _tags(s)
	var done := _craft(s, r)
	var t := _taken(bag, s)
	_row(mode + "·三合一配方（强行学会）", bag, t, done, XCrafting.kept_hint(s, r))
	_check("benming_fixture_" + mode, bag.count("本命") == 1 and bag.size() == 3 and int(own.base) == base, bag)
	if mode == "启封·修后":
		_check("benming_recipe_kept", t.is_empty() and not done and J.bound_item(s, BENMING_ACTOR) != null and XCrafting.kept_hint(s, r).contains("本命 1 件"), [t, done])
	else:
		_check("benming_recipe_before", done and t.has("本命") and J.bound_item(s, BENMING_ACTOR) == null, [t, done])
	# 公共事件 1501（爱莉离队）扣一件水晶花
	var s2 := _state_of(mode, [85])
	var crystal: Dictionary = J.bound_item(s2, 85)
	var a2 := s2.actor(85)
	var i2 := a2.equips.find_custom(func(e): return is_same(e, crystal))
	if i2 >= 0:
		XEquipment.change(s2, a2, i2, null)
	_event([{"code": 128, "indent": 0, "parameters": [4515, 1, 0, 1, false]}])
	var still: bool = s2.gear.any(func(e): return is_same(e, crystal))
	_row(mode + "·公共事件 1501 那条扣件指令", ["本命"], [] if still else ["本命"], not still)
	_check("benming_event_" + mode, still == (mode == "启封·修后"))


# ---- 七印 ----

func _seal_state(mode: String) -> XState:
	var s := _state_of(mode, [108])
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = "war"
	XTianqiWarLine.progress(s)["stage"] = XTianqiWarLine.STAGE_DONE
	XTianqiQiyin.rng_override = XRandomStream.create("0123012301230123", "qiyin")
	XTianqiQiyin.sync(s)
	XTianqiQiyin.progress(s).shards = 9
	return s


func _set_piece(s: XState, keys: Array, lock := false) -> Dictionary:
	var e := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make({"kind": "set", "seal": "zhen", "part": "hands", "true_seal": false, "grades": ["putong", "putong", "putong"],
		"affixes": keys.map(func(k): return {"key": k, "grade": "normal", "extra": {}})}, "jianxian", XRandomStream.create("5a5a5a5a5a5a5a5a", "t854")))
	if lock:
		XItemMarks.toggle_lock(s, e)
	return e


func _blade(s: XState, lock := false) -> Dictionary:
	var e := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make({"kind": "weapon", "seal": "bai", "wtype": "暗器", "true_seal": false, "grades": ["putong", "putong", "putong"]}, "jianxian", XRandomStream.create("5a5a5a5a5a5a5a5a", "t854")))
	if lock:
		XItemMarks.toggle_lock(s, e)
	return e


func _qiyin(mode: String) -> void:
	var after := mode == "启封·修后"
	# 熔：主件没锁、副件锁着
	var s := _seal_state(mode)
	var main := _set_piece(s, ["atk", "def", "mhp"])
	var sub := _set_piece(s, ["def", "cri", "mdf"], true)
	var res := XTianqiQiyinEquip.melt(s, main, sub, 0, 1)
	var gone: bool = not s.gear.any(func(e): return is_same(e, sub))
	_row(mode + "·七印熔", ["锁定副件"], ["锁定副件"] if gone else [], res.ok, str(res.reason))
	_check("melt_" + mode, gone != after and bool(res.ok) != after and (not after or XTianqiQiyin.shards(s) == 9), res)
	if after:
		_check("melt_locked_main_ok", XTianqiQiyinEquip.melt_partners(s, sub) == [main] and XTianqiQiyinEquip.melt_partners(s, main).is_empty())
	# 分解
	s = _seal_state(mode)
	var one := _set_piece(s, ["atk", "def", "mhp"], true)
	var v := XTianqiQiyinEquip.dismantle(s, one)
	gone = not s.gear.any(func(e): return is_same(e, one))
	_row(mode + "·七印分解", ["锁定件"], ["锁定件"] if gone else [], v > 0)
	_check("dismantle_" + mode, gone != after and (v > 0) != after, v)
	# 献武器
	s = _seal_state(mode)
	var w := _blade(s, true)
	var took := XTianqiQiyinEquip.take_offering(s, XTianqiQiyinEquip.weapon_offering(w))
	gone = not s.gear.any(func(e): return is_same(e, w))
	_row(mode + "·七印献武器", ["锁定武器"], ["锁定武器"] if gone else [], took)
	_check("offer_" + mode, gone != after and took != after)
	if not after:
		return
	# 选单：锁着的不列，只剩锁着的时说原因；没锁的照旧
	s = _seal_state(mode)
	_set_piece(s, ["atk", "def", "mhp"], true)
	_set_piece(s, ["def", "cri", "mdf"], true)
	var h := FakeHost.new()
	h.answers = [0]
	await XTianqiQiyinEquip.run_forge(h, s)
	_check("menu_melt_hint", h.said.any(func(t): return str(t).contains("无可熔装备") and str(t).contains("锁定的 2 件")), h.said)
	h = FakeHost.new()
	h.answers = [1]
	await XTianqiQiyinEquip.run_forge(h, s)
	_check("menu_dismantle_hint", h.said.any(func(t): return str(t).contains("锁定的 2 件")) and s.gear.size() >= 2, h.said)
	s = _seal_state(mode)
	_blade(s, true)
	h = FakeHost.new()
	h.answers = [2]
	XTianqiQiyin.progress(s).shards = 9
	var off = await XTianqiQiyin._ask_offering(h, s, "bai")
	_check("menu_offer_hint", off == null and h.asked[0].any(func(t): return str(t).contains("无可献祭")) and h.said.any(func(t): return str(t).contains("锁定的 1 件")), [off, h.asked, h.said])
	var free := _blade(s)
	_check("menu_offer_free", XTianqiQiyinEquip.offer_weapons(s, "bai") == [free])


# ---- 次序、别的消耗路径、界面 ----

func _order() -> void:
	G.ENABLED = true
	var s := _qf([108])
	for w in ["gem", "plain", "lock", "gem", "plain"]:
		_put(s, "weapon", TRADE_WEAPON, w)
	var worn_like: Dictionary = s.gear.filter(func(e): return e.get("_t") == "plain")[0]
	worn_like["boostCount"] = 3
	worn_like["_t"] = "boost"
	_check("order", G.usable(s, "weapon", TRADE_WEAPON).map(func(e): return e._t) == ["plain", "gem", "gem", "boost"] and G.count(s, "weapon", TRADE_WEAPON) == 4,
		G.usable(s, "weapon", TRADE_WEAPON).map(func(e): return e._t))
	var before := XToast.shown.size()
	s.gain_gear("weapon", TRADE_WEAPON, -5)
	_check("short_takes_free_only", _tags(s) == ["lock"] and XToast.shown.size() == before + 2 and str(XToast.shown[-1]).contains("锁定的 1 件") and s.item_count(GEM) == 2, [_tags(s), XToast.shown.slice(before)])
	_tiers()
	# 没有保留件、纯粹不够：照旧不提示
	before = XToast.shown.size()
	XItemMarks.toggle_lock(s, s.gear.filter(func(e): return e.has("_t"))[0])
	s.gain_gear("weapon", TRADE_WEAPON, -2)
	_check("short_without_kept_silent", _tags(s).is_empty() and XToast.shown.size() == before, XToast.shown.slice(before))
	# 只查不扣的事件：锁着的照样算有
	_put(s, "weapon", TRADE_WEAPON, "lock")
	_check("query_only_counts_locked", G.event_count(s, [{"code": 111, "indent": 0, "parameters": [9, TRADE_WEAPON, false]}], 0, "weapon", TRADE_WEAPON) == 1)


## 三档：没动过 → 只镶宝珠 → 培养过（重铸、强化、符文之语、吸过词条）；背包里故意把培养过的放最前
func _tiers() -> void:
	var s := _qf([108])
	for w in ["reforge", "boost", "rune", "absorb", "gem_reforge", "gem", "plain", "plain"]:
		var e := _put(s, "weapon", TRADE_WEAPON, "gem" if w.begins_with("gem") else "plain")
		e["_t"] = w
		match w:
			"reforge", "gem_reforge":
				e["tq_reforges"] = 1
			"boost":
				e["boostCount"] = 3
			"rune":
				e["runewords"] = [1]
			"absorb":
				e["tianqi_affixes"] = [{"absorbed": true}]
	var got := G.usable(s, "weapon", TRADE_WEAPON).map(func(e): return e._t)
	_check("tiers_order", got == ["plain", "plain", "gem", "reforge", "boost", "rune", "absorb", "gem_reforge"], got)
	s.gain_gear("weapon", TRADE_WEAPON, -3)
	_check("tiers_take_three", _tags(s) == ["reforge", "boost", "rune", "absorb", "gem_reforge"] and s.item_count(GEM) == 1, [_tags(s), s.item_count(GEM)])
	_check("tier_plain_zero", G.tier(XGear.template("weapon", TRADE_WEAPON)) == 0)
	_check("why_lines", G.why_line(["锁定", "放不下"]) == "背包里有锁定的 1 件、上面宝珠放不下的 1 件，不会当材料。请先解锁，并给宝珠腾出背包位置。"
		and G.why_line(["锁定"]).ends_with("不会当材料。要用就先解锁。") and G.why_line(["放不下"]).ends_with("不会当材料。先给宝珠腾出位置。"), G.why_line(["锁定", "放不下"]))


const GEM := 2997


func _gem_room(s: XState, room: int) -> void:
	s.items[GEM] = XOrbs.MAX_ITEMS - room


## 扣掉的装备镶着的宝珠退回背包；放不下就不扣、说原因。每条路径都走一遍
func _gems_back() -> void:
	G.ENABLED = true
	# 配方：三件都镶着；放得下 3 颗就做成退 3 颗，只放得下 2 颗就做不成、什么都不动
	var r := XCrafting.recipe(PLAIN_RECIPE)
	var base := int(r.materials.filter(func(m): return str(m.type) == "armor")[0].id)
	for room in [3, 2]:
		var s := _qf([108])
		_materials(s, r)
		for i in 3:
			_put(s, "armor", base, "gem")
		_gem_room(s, room)
		var mat := s.item_count(180)
		var done := _craft(s, r)
		var hint := XCrafting.kept_hint(s, r)
		_row("启封·退宝珠·配方，背包还能放 %d 颗" % room, ["gem", "gem", "gem"], _taken(["gem", "gem", "gem"], s), done, hint)
		if room == 3:
			_check("gems_recipe_back", done and _tags(s).is_empty() and s.item_count(GEM) == XOrbs.MAX_ITEMS, s.item_count(GEM))
		else:
			_check("gems_recipe_full", not done and _tags(s).size() == 3 and s.item_count(GEM) == XOrbs.MAX_ITEMS - 2 and s.item_count(180) == mat and hint.contains("上面宝珠放不下的 1 件"), [done, hint])
	# 连做两件：第一件退的宝珠把位置占满，第二件不做，不会白拿成品
	var s2 := _qf([108])
	_materials(s2, r)
	_materials(s2, r)
	for i in 6:
		_put(s2, "armor", base, "gem")
	_gem_room(s2, 3)
	var first := not XCrafting.craft(s2, r, 0.0).is_empty()
	var second := not XCrafting.craft(s2, r, 0.0).is_empty()
	_check("gems_recipe_twice", first and not second and _tags(s2).size() == 3 and s2.item_count(GEM) == XOrbs.MAX_ITEMS, [first, second, _tags(s2).size()])
	# 两种材料合起来放不下
	var s3 := _qf([108])
	_put(s3, "armor", base, "gem")
	_put(s3, "weapon", TRADE_WEAPON, "gem")
	_gem_room(s3, 1)
	var pair := [{"type": "armor", "id": base, "amount": 1}, {"type": "weapon", "id": TRADE_WEAPON, "amount": 1}]
	_check("gems_two_materials", not G.fits(s3, pair) and G.count(s3, "armor", base) == 1 and G.count(s3, "weapon", TRADE_WEAPON) == 1)
	_gem_room(s3, 2)
	_check("gems_two_materials_ok", G.fits(s3, pair))
	# 事件
	for room in [3, 2]:
		var s := _qf([108])
		s.map_id = 111
		for i in 3:
			_put(s, "weapon", TRADE_WEAPON, "gem")
		_gem_room(s, room)
		var n := XToast.shown.size()
		_event(_page(111, 25, 0))
		var said: Array = XToast.shown.slice(n)
		_row("启封·退宝珠·事件，背包还能放 %d 颗" % room, ["gem", "gem", "gem"], _taken(["gem", "gem", "gem"], s), s.item_count(TRADE_REWARD) > 0, " / ".join(said))
		if room == 3:
			_check("gems_event_back", _tags(s).is_empty() and s.item_count(TRADE_REWARD) == 1 and s.item_count(GEM) == XOrbs.MAX_ITEMS and said.any(func(t): return str(t).contains("拆下 3 颗宝珠")), said)
		else:
			_check("gems_event_full", _tags(s).size() == 3 and s.item_count(TRADE_REWARD) == 0 and s.item_count(GEM) == XOrbs.MAX_ITEMS - 2 and said.any(func(t): return str(t).contains("放不下的 1 件")), said)
	# 七印三条
	for room in [1, 0]:
		var ok: bool = room == 1
		var s := _seal_state("启封·修后")
		var main := _set_piece(s, ["atk", "def", "mhp"])
		var sub := _gem_in(_set_piece(s, ["def", "cri", "mdf"]))
		_gem_room(s, room)
		var res := XTianqiQiyinEquip.melt(s, main, sub, 0, 1)
		_gem_case("melt", s, sub, ok, bool(res.ok), XTianqiQiyin.shards(s) == (6 if ok else 9))
		s = _seal_state("启封·修后")
		var one := _gem_in(_set_piece(s, ["atk", "def", "mhp"]))
		_gem_room(s, room)
		if not ok:
			var h := FakeHost.new()
			h.answers = [1]
			await XTianqiQiyinEquip.run_forge(h, s)
			_check("gems_dismantle_menu", h.said.any(func(t): return str(t).contains("放不下的 1 件")), h.said)
		_gem_case("dismantle", s, one, ok, XTianqiQiyinEquip.dismantle(s, one) > 0, true)
		s = _seal_state("启封·修后")
		var w := _gem_in(_blade(s))
		_gem_room(s, room)
		_gem_case("offer", s, w, ok, XTianqiQiyinEquip.take_offering(s, XTianqiQiyinEquip.weapon_offering(w)), XTianqiQiyinEquip.offer_weapons(s, "bai").is_empty())
	# 别的消耗路径：异化分解、取核，法宝喂养，武器吸取
	for room in [1, 0]:
		var ok: bool = room == 1
		for how in ["alien_dismantle", "alien_core"]:
			var s := _seal_state("启封·修后")
			var a := _gem_in(XTianqiAlienGear.create(s, "armor", 53, "war", "huaxing", "faceless").ok)
			s.gear.append(a)
			_gem_room(s, room)
			var res: Dictionary = XAlienation.dismantle(s, a) if how == "alien_dismantle" else XTianqiAlienGear.extract_core(s, a)
			_gem_case(how, s, a, ok, res.has("ok"), ok or str(res.get("error", "")).contains("放不下"))
		var s := _seal_state("启封·修后")
		var fabao := XGear.template("armor", 125)
		fabao.level = 1.0
		fabao.exp = 0.0
		var food := _gem_in(_put(s, "weapon", TRADE_WEAPON, "gem"))
		_gem_room(s, room)
		var fed := XFabaoFeed.feed(s, fabao, [food])
		_gem_case("feed", s, food, ok, int(fed.used) == 1, ok or str(fed.skipped[0].reason).contains("放不下"))
		s = _seal_state("启封·修后")
		s.gold = 999999999
		var target := _blade(s)
		var mat := _gem_in(_blade(s))
		_gem_room(s, 1)
		var at := []
		for slot in 3:
			for idx in 3:
				if at.is_empty() and XTianqiWeaponAbsorb.error_of(s, target, slot, mat, idx) == "":
					at = [slot, idx]
		_gem_room(s, room)
		_check("absorb_fixture_%d" % room, at.size() == 2)
		if at.size() == 2:
			var ab := XTianqiWeaponAbsorb.absorb(s, target, at[0], mat, at[1])
			_gem_case("weapon_absorb", s, mat, ok, ab.has("ok"), ok or str(ab.get("error", "")).contains("放不下"))
	# 西游档：扣掉的装备宝珠照原版随它消失
	var x := _xy()
	_put(x, "weapon", TRADE_WEAPON, "gem")
	x.gain_gear("weapon", TRADE_WEAPON, -1)
	_check("gems_xiyou_untouched", _tags(x).is_empty() and x.item_count(GEM) == 0)


func _gem_in(e: Dictionary) -> Dictionary:
	e.augmentSlots = [XOrbs.socket_type(e)]
	e.augmentSlotEnable = [true]
	e.augmentSlotItems = ["item %d" % GEM]
	return e


func _gem_case(what: String, s: XState, e: Dictionary, want: bool, done: bool, extra: bool) -> void:
	var gone: bool = not s.gear.any(func(g): return is_same(g, e))
	_row("启封·退宝珠·%s，背包%s" % [what, "放得下" if want else "放不下"], ["gem"], ["gem"] if gone else [], done)
	_check("gems_%s_%s" % [what, "back" if want else "full"], done == want and gone == want and s.item_count(GEM) == XOrbs.MAX_ITEMS and extra, [done, gone, s.item_count(GEM), extra])


func _others() -> void:
	# 本命进了背包：不能当词条吸取材料，也不能异化分解、取核
	var s := _qf([BENMING_ACTOR])
	var own: Dictionary = J.bound_item(s, BENMING_ACTOR)
	var a := s.actor(BENMING_ACTOR)
	var slot := a.equips.find_custom(func(e): return is_same(e, own))
	if slot >= 0:
		XEquipment.change(s, a, slot, null)
	_check("kept_benming", G.kept(s, own) == "本命" and not XAffixAbsorb.materials(s, {}).any(func(e): return is_same(e, own)))
	_check("dismantle_benming_refused", XAlienation.dismantle(s, own).has("error") and s.gear.any(func(e): return is_same(e, own)))
	# 浸染关着：本命锁也跟着解除（与出售同一口径）
	J.ENABLED = false
	_check("benming_free_when_jinran_off", G.kept(s, own) == "")
	J.ENABLED = true
	var x := _xy()
	var e := _put(x, "weapon", TRADE_WEAPON, "lock")
	_check("xiyou_untouched", not G.on(x) and G.kept(x, e) == "" and G.count(x, "weapon", TRADE_WEAPON) == 1 and G.hint(x, "weapon", TRADE_WEAPON, 3) == "")


## T988：净印、遗物（含残缺版）只发一次，凡是会让它离开这一档的口子都不收。读档回来的也一样（meta、note 可能按底子补回来）
func _rewards() -> void:
	var s := _qf([108])
	for source in ["opening", "apostle10"]:
		XTianqiRewards.grant_seal(s, "famine", source)
	for half in [true, false]:
		XTianqiRewards.grant_relic(s, "war", half)
	_reward_doors("new", s)
	var back := XState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	XState.current = back
	_reward_doors("reload", back)
	_reward_warehouse()


func _reward_doors(tag: String, s: XState) -> void:
	var list: Array = s.gear.filter(func(e): return not XTianqiRewards.tag(e).is_empty())
	_check("reward_%s_four" % tag, list.size() == 4, list.size())
	var fabao := XGear.template("armor", FABAO)
	s.register_gear(fabao)
	s.gear.append(fabao)
	_check("reward_%s_fabao_ok" % tag, XMagicWeapon.is_magic(fabao) and XMagicWeapon.level_of(fabao) < XMagicWeapon.max_level(fabao))
	for e in list:
		var n := "%s_%s" % [tag, e.name]
		var here := func(): return s.gear.any(func(g): return is_same(g, e))
		_check("feed_line_" + n, XFabaoFeed.reason(s, fabao, e) == "任务奖励不可喂入", XFabaoFeed.reason(s, fabao, e))
		_check("feed_" + n, XFabaoFeed.feed(s, fabao, [e]).used == 0 and here.call())
		_check("feed_list_" + n, not range(XFabaoFeed.GRADE_EXP.size()).any(func(g): return XFabaoFeed.eligible(s, fabao, g).any(func(x): return is_same(x, e))))
		if not here.call():
			s.gear.append(e)
		_check("take_" + n, G.refuse(s, e) == "任务奖励不能当材料" and not G.take(s, [e]) and here.call())
		if not here.call():
			s.gear.append(e)
		s.gain_gear(str(e.kind), int(e.base), -1)   # 配方、事件按底子扣
		_check("base_" + n, here.call())
		if not here.call():
			s.gear.append(e)
		_check("shop_" + n, not XItemMarks.can_sell(e))
		var gold := s.gold
		XItemMarks.sell(s, e, 1)
		_check("sell_" + n, here.call() and s.gold == gold)
		if not here.call():
			s.gear.append(e)
		_check("onekey_" + n, XSafeSell.reason(s, e) == "任务奖励", XSafeSell.reason(s, e))
		_check("onekey_old_" + n, not XItemMarks.sellable_gear(s, range(16), true).any(func(x): return is_same(x, e)))
		_check("star_" + n, XStarWarehouse.deposit_block_reason(s, e) != "")
		_check("star_list_" + n, not XStarWarehouse.carried_gear().any(func(x): return is_same(x, e)) and not XStarWarehouse._carried_gear_for(s).any(func(x): return is_same(x, e)))
		# 以后就算补了价格、品质，也一样不可卖
		var old := [e.price, e.meta]
		e.price = 100
		e.meta = {"quality": "3"}
		_check("shop_priced_" + n, not XItemMarks.can_sell(e))
		_check("onekey_priced_" + n, not XItemMarks.sellable_gear(s, range(16), true).any(func(x): return is_same(x, e)))
		e.price = old[0]
		e.meta = old[1]
		_check("absorb_" + n, not XAffixAbsorb.materials(s, {}).any(func(x): return is_same(x, e)))
		_check("reforge_" + n, XTianqiReforge.reforge(s, e, 0).has("error") and here.call())
		_check("dismantle_" + n, XAlienation.dismantle(s, e).has("error") and XTianqiAlienGear.dismantle(s, e).has("error") and here.call())
	G.KEEP_REWARD = false
	_check("reward_%s_switch_back" % tag, XFabaoFeed.reason(s, fabao, list[0]) == "")
	G.KEEP_REWARD = true


## 方桌普通仓库：四条线的净印、残缺和完整遗物都存不进去，重置仓库后一件不少；普通装备、西游档照旧能存
func _reward_warehouse() -> void:
	var s := _qf([108])
	for line in XTianqiRewards.LINES:
		for source in ["opening", "apostle10", "apostle20", "apostle30"]:
			XTianqiRewards.grant_seal(s, line, source)
		for half in [true, false]:
			XTianqiRewards.grant_relic(s, line, half)
	var list: Array = s.gear.filter(func(e): return not XTianqiRewards.tag(e).is_empty())
	_check("warehouse_reward_count", list.size() == 24, list.size())
	XWarehouse.create(s, "<仓库:999>")
	XToast.shown.clear()
	var stored: Array = list.filter(func(e): return XWarehouse.deposit(s, "armor", e))
	_check("warehouse_reward_refused", stored.is_empty() and XWarehouse.used(s) == 0, stored.size())
	_check("warehouse_reward_toast", XToast.shown.has("不可存放"), XToast.shown.slice(0, 3))
	XWarehouse.remove(s, "<仓库>")
	_check("warehouse_reset_keeps", list.all(func(e): return s.gear.any(func(g): return is_same(g, e))))
	XWarehouse.create(s, "<仓库:999>")
	var plain := XGear.template("armor", FABAO)
	s.register_gear(plain)
	s.gear.append(plain)
	_check("warehouse_plain_ok", XWarehouse.deposit(s, "armor", plain) and XWarehouse.used(s) == 1)
	var x := _xy()
	XState.current = x
	var fake := XTianqiRewards.make_item("seal", "famine", 1)
	x.register_gear(fake)
	x.gear.append(fake)
	XWarehouse.create(x, "<仓库:999>")
	_check("warehouse_xiyou_same", not XTianqi.active(x) and XWarehouse.deposit(x, "armor", fake))


func _ui() -> void:
	var s := _qf([108])
	var r := XCrafting.recipe(UI_RECIPE)
	_materials(s, r)
	for i in 3:
		_put(s, "armor", int(r.materials[0].id), "lock")
	var sc := XCraftingScene.new()
	add_child(sc)
	sc.cat_index = XCrafting.category_id(r)
	sc._reset_list()
	sc.mode = "list"
	sc.index = sc.list.find_custom(func(q): return int(q.id) == UI_RECIPE)
	var n := XToast.shown.size()
	sc.ok()
	_check("ui_buzz_tells", sc.mode == "list" and XToast.shown.slice(n).any(func(t): return str(t).contains("锁定的 3 件")), XToast.shown.slice(n))
	if sc.skin != null:
		_check("ui_card_tells", JSON.stringify(sc.skin.recipe_card(r).sections).contains("锁定的 3 件"))
	sc.queue_free()
