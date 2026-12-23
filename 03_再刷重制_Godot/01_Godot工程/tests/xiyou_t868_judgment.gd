extends Node
## T868（D501）：33 层守层者变身后（930 号）的天道制裁·混沌至高。正式 33 层首胜必给一把（大厅牢妲再挑战不算），之后每场 0.1%；
## 930 原表那一行在天启篇不掷；西游档、开关关掉照原版必掉。
## 并 T866：产出删除栏位装备的配方在天启篇不显示；事件（指令 128）和挖宝直接给的删除栏位装备换成首饰或材料。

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
	_recipes()
	await _swap()
	_dig()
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
	# 检查本身要能报红：宝物专用精华液、没有强化数据的 269、删掉栏位的宝物都算用不上
	var useless := [270, 271, 272, 273, 455, 269].filter(func(i): return _usable(s, i))
	_check("usable_check_rejects", useless.is_empty() and not _wearable(XDB.rec("Armors", 978)), useless)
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
