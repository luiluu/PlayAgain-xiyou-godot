extends Node
## T868（D501）：33 层守层者变身后（930 号）的天道制裁·混沌至高。正式 33 层首胜必给一把（大厅牢妲再挑战不算），之后每场 0.1%；
## 930 原表那一行在天启篇不掷；西游档、开关关掉照原版必掉。
## T988（D568）：「天才灵魂的钱包」3612 改由第 20 层守层者首次打赢必给，每档一件；西游档照旧。
## 并 T866：产出删除栏位装备的配方在天启篇不显示，只教这些配方的图纸不卖、不掉、得不到；事件（指令 128）和挖宝直接给的删除栏位装备换成首饰或材料。

const Kit := preload("res://tests/lib/tq_save_kit.gd")

var results: Array = []
var kit: Kit


class FixedStream extends XRandomStream:
	var value := 0.999
	func _take(kind: String, reason: String, _event_key: String):
		draws += 1
		if kind != "float":
			return 2147483648
		return value if reason == "tianqi_epic" else 0.999


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	kit = Kit.new("xiyou_t868_judgment")
	var old_roll := XEnemy.force_roll
	XEnemy.force_roll = 100.0
	_first_then_rare()
	_hall_not_first()
	_old_save()
	_no_transform()
	_rows_and_switch()
	_wallet()
	_recipes()
	await _swap()
	_dig()
	await _books()
	XEnemy.force_roll = old_roll
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail).left(900))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _state(floor_no := 33) -> XState:
	var s := Kit.new_game("xunchang")
	s.set_variable(20, floor_no)
	s.map_id = 5
	return s


## 打一场 33 层守层者；返回本场给了几把（按背包增量）
func _fight(s: XState, roll: float, transform := true) -> int:
	var lg := XBattleLogic.new()
	var rand := XBattleRandom.create("0000000000000868")
	var fx := FixedStream.new()
	fx.value = roll
	fx.domain = "reward"
	rand.reward = fx
	lg.setup(469, s, rand)
	if transform:
		lg.enemy_transform(0, 930)
	for e in lg.enemies:
		e.hp = 0.0
		if not e.state_ids.has(1):
			e.add_new_state(1)
	var before := _count(s)
	lg.resolve_collapses()
	var r := {}
	for _i in 3:
		r = lg.rewards()
	lg.grant(r)
	lg.end_battle(0)
	return _count(s) - before


func _count(s: XState) -> int:
	return s.gear.filter(func(g): return str(g.kind) == "weapon" and int(g.base) == 2011).size()


func _first_then_rare() -> void:
	var s := _state()
	var first := _fight(s, 0.999)
	_check("first_kill_sure", first == 1 and XTianqiDrop.f33_claimed(s), [first, XTianqiDrop.store(s)])
	var miss := _fight(s, 0.999)
	var edge := _fight(s, 0.001)
	var hit := _fight(s, 0.000999)
	_check("after_first_one_in_thousand", miss == 0 and edge == 0 and hit == 1, [miss, edge, hit])


func _hall_not_first() -> void:
	var s := _state()
	s.map_id = XTianqi.HALL_MAP
	var got := _fight(s, 0.999)
	_check("hall_not_first", got == 0 and not XTianqiDrop.f33_claimed(s), got)
	_check("hall_still_rare", _fight(s, 0.0) == 1 and not XTianqiDrop.f33_claimed(s))
	s.map_id = 5
	_check("formal_after_hall_sure", _fight(s, 0.999) == 1 and XTianqiDrop.f33_claimed(s))


func _old_save() -> void:
	var s := _state(34)
	_check("old_save_claimed", XTianqiDrop.f33_claimed(s) and _fight(s, 0.999) == 0)


func _no_transform() -> void:
	var s := _state()
	_check("no_transform_no_drop", _fight(s, 0.0, false) == 0 and not XTianqiDrop.f33_claimed(s))


func _has_row(s: XState) -> bool:
	var lg := XBattleLogic.new()
	lg.setup(469, s, XBattleRandom.create("0000000000000868"))
	lg.enemy_transform(0, 930)
	var found := lg.drop_chances(lg.enemies[0]).any(func(c): return int(c.kind) == 2 and int(c.id) == 2011)
	lg.end_battle(1)
	return found


func _book(s: XState) -> Array:
	return XTianqiDrop.troop_rows(s, 930).filter(func(r): return int(r.id) == 2011).map(func(r): return float(r.chance))


func _rows_and_switch() -> void:
	var s := _state()
	_check("original_row_gone", not _has_row(s))
	var before := _book(s)
	_fight(s, 0.999)
	_check("book_rows", before == [1.0] and _book(s) == [0.001], [before, _book(s)])
	XTianqiDrop.F33_JUDGMENT = false
	var off := _state()
	_check("switch_off_original", _has_row(off) and _fight(off, 0.999) == 1 and _fight(off, 0.999) == 1 and _book(off).is_empty())
	XTianqiDrop.F33_JUDGMENT = true
	var x := XState.new_game_blank()
	XState.current = x
	x.add_actor(1)
	# 西游档 930 原表那行照旧参与掷骰（0.2 底率），不走 T868 的路径
	_check("xiyou_unchanged", _has_row(x) and not XTianqiDrop.f33_on(x) and _book(x).is_empty())


func _wallets(s: XState) -> int:
	return s.gear.filter(func(g): return str(g.kind) == "armor" and int(g.base) == 3612).size()


## 打一场第 20 层守层者；返回 [结算面板列了几件钱包, 背包多了几件]。won＝false 是打输
func _fight20(s: XState, troop := 456, won := true) -> Array:
	XState.current = s
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create("0000000000000988"))
	var before := _wallets(s)
	var listed := 0
	if won:
		for e in lg.enemies:
			e.hp = 0.0
			if not e.state_ids.has(1):
				e.add_new_state(1)
		lg.resolve_collapses()
		var r := {}
		for _i in 3:
			r = lg.rewards()
		listed = r.drops.filter(func(d): return int(d.kind) == 3 and int(d.id) == 3612).size()
		lg.grant(r)
	lg.end_battle(0 if won else 2)
	return [listed, _wallets(s) - before]


## 图鉴、传送预览里这只怪掉不掉钱包：返回行尾文字
func _wallet_book(s: XState, enemy: int) -> Array:
	XState.current = s
	return XMapTransfer.drops(s, XDB.rec("Enemies", enemy)).filter(func(r): return int(r.kind) == 3 and int(r.id) == 3612).map(func(r): return XMapTransfer.format_drop_rate(r))


func _book_page(s: XState) -> Array:
	XState.current = s
	return XEnemyBookPage.drop_rows(XEnemy.new().setup(523, s.difficulty)).filter(func(r): return int(r.id) == 3612).map(func(r): return XSkinBookPage.drop_row(r).right)


func _wallet() -> void:
	var levels := ["xunchang", "jianxian", "jiusi", "lianyu"]
	var lines := ["war", "death", "plague", "famine"]
	for i in 4:
		var s := Kit.new_game(levels[i], lines[i])
		s.set_variable(20, 20)
		s.map_id = 116
		var book0 := _wallet_book(s, 523) + _book_page(s)
		var lost := _fight20(s, 456, false)
		var first := _fight20(s)
		var again := _fight20(s)
		_check("wallet_first_%s" % lines[i], lost == [0, 0] and first == [1, 1] and again == [0, 0], [lost, first, again])
		_check("wallet_book_%s" % lines[i], book0 == ["首胜必得", "首胜必得"] and _wallet_book(s, 523) + _book_page(s) == ["已领取", "已领取"], [book0, _wallet_book(s, 523), _book_page(s)])
		var back := kit.roundtrip()
		back.flags.tianqi["difficulty"] = "zhengdao"
		_check("wallet_reload_%s" % lines[i], _wallets(back) == 1 and _fight20(back) == [0, 0] and _wallets(back) == 1)
		_check("wallet_locked_%s" % lines[i], XItemMarks.is_locked(s, _wallet_of(s)) and XItemMarks.is_locked(back, _wallet_of(back)), [_wallet_of(s).name, _wallet_of(back).name])
	_wallet_lock()
	var s := Kit.new_game("xunchang", "war")
	_check("wallet_not_other_floor", _fight20(s, 333) == [0, 0] and _fight20(s, 457) == [0, 0])
	_check("wallet_old_source_off", _wallet_book(s, 522).is_empty() and _fight20(s, 453) == [0, 0], _wallet_book(s, 522))
	# 掉落、精魂各 +5% 真生效，卡面照实写
	_fight20(s)
	var w: Dictionary = s.gear.filter(func(g): return int(g.base) == 3612)[0]
	var a: XActor = s.members()[0]
	a.level = 60
	var slot := a.equip_slots().find(13)
	XEquipment.change(s, a, slot, null)
	var drop0 := XTianqiDrop.party_bonus(s, [a])
	var gold0 := XTianqiMoney.income_bonus([a], s)
	var put := XEquipment.change(s, a, slot, w)
	_check("wallet_effect_5", put and is_equal_approx(XTianqiDrop.party_bonus(s, [a]) - drop0, 5.0) and is_equal_approx(XTianqiMoney.income_bonus([a], s) - gold0, 5.0),
		[put, XTianqiDrop.party_bonus(s, [a]) - drop0, XTianqiMoney.income_bonus([a], s) - gold0])
	var card := JSON.stringify(XHelpCard.content(w, "armor", false, 600.0)) + JSON.stringify(XSkinItemPage.card_data(w, false, null))
	_check("wallet_card_5", not card.contains("51%") and card.contains("+5%"), card)
	XTianqiDrop.WALLET_F20 = false
	var off := Kit.new_game("xunchang", "war")
	_check("wallet_switch_off", _fight20(off) == [0, 0] and _wallet_book(off, 522) == ["100.00%"], _wallet_book(off, 522))
	XTianqiDrop.WALLET_F20 = true
	var x := XState.new_game_blank()
	XState.current = x
	x.add_actor(1)
	_check("wallet_xiyou_unchanged", _fight20(x) == [0, 0] and _wallet_book(x, 523).is_empty() and _wallet_book(x, 522).size() == 1
		and str(XDB.rec("Armors", 3612).note).contains("物品、精魂掉落+51%"), _wallet_book(x, 522))


func _wallet_of(s: XState) -> Dictionary:
	return s.gear.filter(func(g): return int(g.base) == 3612)[0]


## T988 小补：钱包进背包就带「锁定」，现有各处照锁定处理；穿、强化、星级仓库存取、存读档后锁都在；方桌仓库不收（重置会清掉）
func _wallet_lock() -> void:
	var s := Kit.new_game("xunchang", "war")
	s.set_variable(20, 20)
	s.map_id = 116
	_fight20(s)
	var w := _wallet_of(s)
	var here := func(): return s.gear.any(func(g): return is_same(g, w))
	var fabao := XGear.template("armor", 4543)
	s.register_gear(fabao)
	s.gear.append(fabao)
	var grade := XQuality.grade(w)
	_check("wallet_lock_sell_reason", XSafeSell.reason(s, w) == "锁定", XSafeSell.reason(s, w))
	XItemMarks.onekey_sell(s, grade)
	XSafeSell.sell_plan(s, XSafeSell.plan(s))
	_check("wallet_lock_onekey", here.call() and not XItemMarks.sellable_gear(s, range(16)).any(func(g): return is_same(g, w)))
	_check("wallet_lock_feed", XFabaoFeed.reason(s, fabao, w) != "" and XFabaoFeed.feed(s, fabao, [w]).used == 0 and here.call(), XFabaoFeed.reason(s, fabao, w))
	_check("wallet_lock_material", XGearSpend.refuse(s, w) == "已锁定，先解锁" and not XGearSpend.take(s, [w]) and here.call(), XGearSpend.refuse(s, w))
	s.gain_gear("armor", 3612, -1)
	_check("wallet_lock_base_take", here.call())
	# 穿、卸、强化
	var a: XActor = s.members()[0]
	a.level = 60
	var slot := a.equip_slots().find(13)
	_check("wallet_lock_equip", XEquipment.change(s, a, slot, w) and XItemMarks.is_locked(s, a.equips[slot]))
	XEquipment.change(s, a, slot, null)
	s.gain_item(1826, 3)
	var plus := XGearUpgrade.apply(s, w, 1826)
	_check("wallet_lock_upgrade", plus and int(w.boostCount) > 0 and XItemMarks.is_locked(s, w) and str(w.name).count(XItemMarks.LOCK) == 1, [plus, w.name])
	_check("wallet_lock_upgrade_preview", XItemMarks.is_locked(s, XGearUpgrade.preview(w, XDB.rec("Items", 1826))))
	# 方桌仓库不收，锁着、解了锁都一样
	XWarehouse.create(s, "<仓库:999>")
	XToast.shown.clear()
	_check("wallet_lock_table_refused", not XWarehouse.deposit(s, "armor", w) and XToast.shown.has("不可存放") and XWarehouse.used(s) == 0)
	XWarehouse.remove(s, "<仓库>")
	_check("wallet_lock_table_reset", here.call())
	XWarehouse.create(s, "<仓库:999>")
	# 星级仓库存了再取
	var old_path := XStarWarehouse.path_override
	XStarWarehouse.path_override = XSave.path(1).get_base_dir().path_join("t988_star.json")
	DirAccess.remove_absolute(XStarWarehouse.path_override)
	XStarWarehouse._loaded_path = "<unloaded>"
	if not here.call():
		s.gear.append(w)
	var put := XStarWarehouse.deposit_gear(s, w)
	var gone: bool = not here.call()
	XStarWarehouse._loaded_path = "<unloaded>"   # 从盘上重读
	XStarWarehouse.ensure_loaded()
	var stored: Array = XStarWarehouse.gear().filter(func(g): return int(g.base) == 3612)
	var got: bool = stored.size() == 1 and XStarWarehouse.withdraw_gear(s, stored[0])
	_check("wallet_lock_star", put == "" and gone and got and _wallets(s) == 1 and XItemMarks.is_locked(s, _wallet_of(s)), [put, gone, stored.size(), got])
	DirAccess.remove_absolute(XStarWarehouse.path_override)
	XStarWarehouse.path_override = old_path
	XStarWarehouse._loaded_path = "<unloaded>"
	var back := kit.roundtrip()
	_check("wallet_lock_reload", XItemMarks.is_locked(back, _wallet_of(back)), _wallet_of(back).name)
	# 自己解了锁就照普通法宝：能卖，再强化也不会自己锁回去
	XState.current = s
	w = _wallet_of(s)
	XItemMarks.toggle_lock(s, w)
	_check("wallet_unlock_table_refused", not XWarehouse.deposit(s, "armor", w))
	XGearUpgrade.apply(s, w, 1826)
	_check("wallet_unlock_upgrade", not XItemMarks.is_locked(s, w), w.name)
	_check("wallet_unlock_sell", XSafeSell.reason(s, w) != "锁定" and XItemMarks.can_sell(w), XSafeSell.reason(s, w))
	XItemMarks.sell(s, w, 1)
	_check("wallet_unlock_sold", _wallets(s) == 0)
	# 西游档：强化照原版改名，方桌仓库照收
	var x := XState.new_game_blank()
	XState.current = x
	x.gain_gear("armor", 3612, 1)
	var xw := _wallet_of(x)
	XItemMarks.toggle_lock(x, xw)
	x.gain_item(1826, 1)
	XGearUpgrade.apply(x, xw, 1826)
	XWarehouse.create(x, "<仓库:999>")
	_check("wallet_lock_xiyou_same", not XItemMarks.is_locked(x, xw) and XWarehouse.deposit(x, "armor", xw), xw.name)


func _recipes() -> void:
	var beasts := XCrafting.recipes().filter(func(r): return str(r.result.type) == "armor" and XTianqiGear.deleted_armor(int(r.result.id)))
	var s := _state()
	for r in beasts:
		XCrafting.learn(s, int(r.id))
	var shown := beasts.filter(func(r): return XCrafting.known(s, r)).size()
	XCrafting.HIDE_DELETED_SLOT_RECIPES = false
	var off := beasts.filter(func(r): return XCrafting.known(s, r)).size()
	XCrafting.HIDE_DELETED_SLOT_RECIPES = true
	var x := XState.new_game_blank()
	XState.current = x
	for r in beasts:
		XCrafting.learn(x, int(r.id))
	var xiyou := beasts.filter(func(r): return XCrafting.known(x, r)).size()
	_check("deleted_slot_recipes_hidden", beasts.size() > 0 and shown == 0 and off == beasts.size() and xiyou == beasts.size(), [beasts.size(), shown, off, xiyou])


func _event_gain(s: XState, id: int) -> void:
	XState.current = s
	await MVInterpreter.new(self, 0, 0, [{"code": 128, "indent": 0, "parameters": [id, 0, 0, 1, false]}, {"code": 0, "indent": 0, "parameters": []}]).run()


func _armor_count(s: XState, id: int) -> int:
	return s.gear.filter(func(g): return str(g.kind) == "armor" and int(g.base) == id).size()


func _swap() -> void:
	var s := _state()
	var bad := []
	var uses := {}
	for id in XTianqiSlotSwap.SWAP:
		var to: Array = XTianqiSlotSwap.SWAP[id]
		var key := "%s:%d" % [to[0], to[1]]
		uses[key] = int(uses.get(key, 0)) + 1
		var rec := XDB.rec("Armors" if to[0] == "armor" else "Items", int(to[1]))
		if not XTianqiGear.deleted_armor(id) or rec.is_empty() or not (_wearable(rec) if to[0] == "armor" else _usable(s, int(to[1]))):
			bad.append([id, to, str(rec.get("name", ""))])
	_check("swap_table_usable", bad.is_empty(), bad)
	# 检查本身要能报红：宝物专用精华液、删掉栏位的宝物都算用不上；T1013 已修好 269 古代护甲片，现应判可用
	var useless := [270, 271, 272, 273, 455].filter(func(i): return _usable(s, i))
	_check("usable_check_rejects", useless.is_empty() and _usable(s, 269) and not _wearable(XDB.rec("Armors", 978)), [useless, _usable(s, 269)])
	var over := uses.keys().filter(func(k): return uses[k] > 2)
	_check("swap_at_most_twice", over.is_empty(), over)
	await _event_gain(s, 978)
	_check("event_gives_jewel", _armor_count(s, 920) == 1 and _armor_count(s, 978) == 0, [_armor_count(s, 920), _armor_count(s, 978)])
	var before := s.item_count(2530)
	await _event_gain(s, 4977)
	_check("event_gives_material", s.item_count(2530) == before + 10 and _armor_count(s, 4977) == 0, [s.item_count(2530) - before])
	await _event_gain(s, 1844)
	await _event_gain(s, 639)
	_check("kept_as_is", _armor_count(s, 1844) == 1 and _armor_count(s, 639) == 1)
	s.map_id = 5
	_check("box_renamed", str(XDB.rec("Items", 776).name) == XTianqiSlotSwap.BOX_NAME)
	XTianqiSlotSwap.ENABLED = false
	await _event_gain(s, 978)
	_check("swap_switch_off", _armor_count(s, 978) == 1 and str(XDB.rec("Items", 776).name) == "装备盒:女娲石")
	XTianqiSlotSwap.ENABLED = true
	var x := XState.new_game_blank()
	x.add_actor(1)
	await _event_gain(x, 978)
	_check("swap_xiyou_unchanged", _armor_count(x, 978) == 1 and str(XDB.rec("Items", 776).name) == "装备盒:女娲石", _armor_count(x, 978))


func refresh_events() -> void:
	pass


## 挖宝走另一条路：预掷值 20 ⇒ 防具档，候选只放一件
func _dig_one(s: XState, id: int) -> Array:
	s.rom = {"g": [20], "gn": 0}
	var out := {"toasts": [], "reserve": 0}
	XTreasureMap._dig(s, {"ticket": 319, "armor": [id], "item": [], "weapon": [], "common": []}, out)
	return out.toasts


func _dig() -> void:
	var s := _state()
	XState.current = s
	var ring := _dig_one(s, 1089)
	var mat := _dig_one(s, 4386)
	_check("dig_swapped", _armor_count(s, 1108) == 1 and s.item_count(266) == 1 and _armor_count(s, 1089) + _armor_count(s, 4386) == 0, [ring, mat])


## 物品号 → 它教的配方号（使用效果 44 调公共事件，公共事件里的 crafting learn，含嵌套调用）
func _book_recipes() -> Dictionary:
	var out := {}
	for it in XDB.table("Items"):
		if it is Dictionary:
			for e in it.get("effects", []):
				if int(e.code) == 44:
					for r in _ce_recipes(int(e.dataId), []):
						out.get_or_add(int(it.id), []).append(r)
	return out


func _ce_recipes(ce: int, seen: Array) -> Array:
	var c := XDB.rec("CommonEvents", ce)
	if seen.has(ce) or c.is_empty():
		return []
	var out := []
	for x in c.list:
		if int(x.code) == 356:
			var p := str(x.parameters[0]).split(" ")
			if p.size() == 3 and p[0] == "crafting" and p[1] == "learn":
				out.append(int(p[2]))
		elif int(x.code) == 117:
			out.append_array(_ce_recipes(int(x.parameters[0]), seen + [ce]))
	return out


## 所有事件里的货单（302＋605）和直接给的物品（126）
func _sources() -> Dictionary:
	var out := {"shops": [], "where": [], "gives": {}}
	var lists: Array = XDB.table("CommonEvents").filter(func(c): return c is Dictionary).map(func(c): return ["", c.list])
	for i in range(1, 400):
		if FileAccess.file_exists("res://modes/xiyou/generated/maps/Map%03d.json" % i):
			for e in XDB.map(i).get("events", []):
				if e is Dictionary:
					for pg in e.pages:
						lists.append(["%d:%d" % [i, int(e.id)], pg.list])
	for l in lists:
		for x in l[1]:
			if int(x.code) == 302:
				out.shops.append([])
				out.where.append(l[0])
			if int(x.code) in [302, 605]:
				out.shops[-1].append(x.parameters)
			elif int(x.code) == 126 and int(x.parameters[1]) == 0:
				out.gives[int(x.parameters[0])] = true
	return out


func _dead_drops(s: XState, enemy: int) -> Array:
	var lg := XBattleLogic.new()
	lg.setup(469, s, XBattleRandom.create("0000000000000868"))
	lg.enemy_transform(0, enemy)
	var out := lg.drop_chances(lg.enemies[0], true).filter(func(c): return int(c.kind) == 1 and XTianqiSlotSwap._useless(int(c.id)))
	lg.end_battle(1)
	return out


## 启封能拿到的图纸至少教一条看得见的配方；拿不到＝入包就被挡下，货架、掉落、事件、挖宝也都不给
func _books() -> void:
	var dead: Array = XTianqiSlotSwap.DEAD_BOOKS
	var s := _state()
	var books := _book_recipes()
	for id in books:
		for r in books[id]:
			XCrafting.learn(s, r)
	var useless := books.keys().filter(func(id): return not s.item_gain_blocked(id) and not books[id].any(func(r): return _shown(s, r)))
	_check("obtainable_books_teach_visible", books.size() > 100 and useless.is_empty(), [books.size(), useless.map(func(i): return [i, str(XDB.rec("Items", i).name), books[i]])])
	var only := books.keys().filter(func(id): return books[id].all(func(r): return not XCrafting.recipe(r).is_empty() and XCrafting.is_deleted_slot_recipe(s, XCrafting.recipe(r))))
	only.sort()
	_check("dead_books_exact", only == dead, only)
	_check("empty_books_teach_nothing", XTianqiSlotSwap.EMPTY_BOOKS.all(func(id): return books.has(id) and not books[id].any(func(r): return _shown(s, r))))
	var src := _sources()
	var sold := {}
	var emptied := {}
	for i in src.shops.size():
		if XItemMarks.shop_orb_only(src.shops[i]):
			continue  # 纯宝珠商店由 map_scene.open_shop 弹 ORB_SHOP_TEXT 关闭，不进空店（T1011 起 prepare_policy 同步滤旧宝珠）
		var left := XShopStock.prepare_policy(src.shops[i])
		if left.is_empty():
			emptied[src.where[i]] = true
		for g in left:
			if int(g[0]) == 0 and XTianqiSlotSwap._useless(int(g[1])):
				sold[int(g[1])] = true
	XShopStock.close_policy()
	_check("shops_no_dead_books", src.shops.size() > 50 and sold.is_empty(), [src.shops.size(), sold.keys()])
	var vendors := emptied.keys()
	vendors.sort()
	var hidden_vendors: Array = XTianqiSlotSwap.EMPTY_VENDORS.duplicate()
	hidden_vendors.sort()
	_check("no_visible_empty_vendor", vendors == hidden_vendors and XTianqiSlotSwap.hides(106, 20) and not XTianqiSlotSwap.hides(106, 19), vendors)
	var given: Array = src.gives.keys().filter(func(i): return dead.has(i))
	_check("events_dead_books_swapped", given.size() == XTianqiSlotSwap.BOOK_SWAP.size() and given.all(func(i): return XTianqiSlotSwap.BOOK_SWAP.has(i) and _usable(s, XTianqiSlotSwap.BOOK_SWAP[i])), given)
	_check("dig_no_dead_books", XTreasureMap.spots().size() > 50 and not XTreasureMap.spots().any(func(x): return x is Dictionary and x.item.any(func(i): return dead.has(int(i)))))
	var n := s.item_count(1757)
	await _give_item(s, 987)
	_check("event_book_to_material", s.item_count(1757) == n + 1 and s.item_count(987) == 0, [s.item_count(1757) - n, s.item_count(987)])
	XState.current = s
	var drops := [539, 599, 814, 983, 2001, 2003, 2018, 2019].map(func(e): return _dead_drops(s, e).size())
	_check("drops_no_dead_books", drops.all(func(n): return n == 0) and XTianqiSlotSwap.hides(132, 5), drops)
	var listed := [539, 599, 814, 983, 2001, 2003, 2018, 2019].filter(func(e): return XMapTransfer.drops(s, XDB.rec("Enemies", e), 0.2).any(func(r): return int(r.kind) == 1 and (XTianqiSlotSwap._useless(int(r.id)) or int(r.id) == 1746)))
	_check("book_preview_no_dead_books", listed.is_empty(), listed)
	var sure := XMapTransfer.drops(s, XDB.rec("Enemies", 983), 0.2).filter(func(r): return int(r.kind) == 1 and int(r.id) == 1759)
	_check("sure_book_swapped_in_preview", sure.size() == 1 and is_equal_approx(float(sure[0].rate), 100.0), sure.map(func(r): return r.rate))
	XCrafting.HIDE_DELETED_SLOT_RECIPES = false
	await _give_item(s, 987)
	_check("books_switch_off", s.item_count(987) == 1 and not XTianqiSlotSwap.hides(132, 5) and [539, 599, 814, 2001, 2003, 2018, 2019].all(func(e): return _dead_drops(s, e).size() > 0))
	XCrafting.HIDE_DELETED_SLOT_RECIPES = true
	var x := XState.new_game_blank()
	x.add_actor(1)
	await _give_item(x, 987)
	_check("books_xiyou_unchanged", x.item_count(987) == 1 and not XTianqiSlotSwap.hides(132, 5) and XShopStock.prepare_policy([[0, 1597, 0, 0]]).size() == 1)
	XShopStock.close_policy()


## 学会后启封看得见这条配方（西游档专有的配方在启封查不到记录，算看不见）
func _shown(s: XState, id: int) -> bool:
	var r := XCrafting.recipe(id)
	return not r.is_empty() and XCrafting.known(s, r)


func _give_item(s: XState, id: int) -> void:
	XState.current = s
	await MVInterpreter.new(self, 0, 0, [{"code": 126, "indent": 0, "parameters": [id, 0, 0, 1]}, {"code": 0, "indent": 0, "parameters": []}]).run()


## 首饰能戴：项链／戒指、启封栏位放行、至少有一个职业能穿这一类防具
func _wearable(rec: Dictionary) -> bool:
	if not [9, 10].has(int(rec.get("etypeId", 0))) or not XTianqiGear.allows(rec):
		return false
	var atype := float(rec.get("atypeId", 0))
	return XDB.table("Classes").any(func(c): return c is Dictionary and (c.get("traits", []) as Array).any(func(t): return int(t.code) == 52 and float(t.dataId) == atype))


## 材料能镶或能用。带强化数据的只认能镶进启封留着的栏位（全部武器、防具类型 1～5）；
## 其余要有使用效果、被事件查持有、是配方材料或能卖成货币
func _usable(s: XState, id: int) -> bool:
	var item := XDB.rec("Items", id)
	if item.is_empty() or s.item_gain_blocked(id):
		return false
	if str(item.get("note", "")).contains("<Upgrade"):
		return _upgrade_targets().any(func(g): return XGearUpgrade.reason(g, item, 1) == "")
	if not (item.get("effects", []) as Array).is_empty() or str(item.note).contains(" sell Price:"):
		return true
	if XCrafting.recipes().any(func(r): return (r.materials as Array).any(func(m): return str(m.type) == "item" and int(m.id) == id) and not XCrafting.is_deleted_slot_recipe(s, r)):
		return true
	return _events_check_item(id)


var _targets: Array = []
var _checked_items := {}


func _upgrade_targets() -> Array:
	if _targets.is_empty():
		var seen := {}
		for kind in ["weapon", "armor"]:
			for rec in XDB.table("Weapons" if kind == "weapon" else "Armors"):
				if not (rec is Dictionary) or str(rec.get("name", "")) == "":
					continue
				if kind == "armor" and (XTianqiGear.deleted_armor(int(rec.id)) or not [1, 2, 3, 4, 5].has(int(rec.atypeId))):
					continue
				var key := "%s:%d" % [kind, int(rec.get("wtypeId" if kind == "weapon" else "atypeId", 0))]
				if not seen.has(key):
					seen[key] = true
					var g := XGear.template(kind, int(rec.id))
					g["kind"] = kind
					g["wtypeId" if kind == "weapon" else "atypeId"] = int(rec.get("wtypeId" if kind == "weapon" else "atypeId", 0))
					g["upgradeSlots"] = 6
					_targets.append(g)
	return _targets


## 公共事件里有「持有这件物品」的条件分歧
func _events_check_item(id: int) -> bool:
	if _checked_items.is_empty():
		for e in XDB.table("CommonEvents"):
			if e is Dictionary:
				for c in e.get("list", []):
					if int(c.code) == 111 and int(c.parameters[0]) == 8:
						_checked_items[int(c.parameters[1])] = true
	return _checked_items.has(id)
