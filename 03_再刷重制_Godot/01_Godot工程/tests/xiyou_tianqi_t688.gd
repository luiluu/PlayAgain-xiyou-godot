extends Node
## T688：天启篇「显示获得但背包没有」（T686 #1～#3、#5）。XState.gain_item 返回实际入包数；
## 天启篇的掉落、事件 126 弹窗、挖宝候选先滤掉背包入口会挡下的物品（宠物口粮、捕获道具、下架丹药等），显示与入包一致。
## 西游档对照：同样的输入照旧显示、照旧入包（零改动）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const EC := preload("res://tests/xiyou_event_compare.gd")
const FOOD := 426  # 宠物口粮「棒棒糖」（T686 #1）
const CATCHER := 316  # 捕获器（T686 #2）
const PILL := 1726  # 丹房仙丹（T686 #5）
const PLAIN := 7  # 普通物品对照
var checks := 0
var failures: Array = []


## 掉落掷骰换成固定结果：只验掷完以后的链（drops_of → 倒下弹图标／结算页／入包）
class FixedRoll extends XBattleLogic:
	var fixed: Array = []
	func _roll_drops(_e: XEnemy) -> Array:
		return fixed.duplicate(true)


class PopHost:
	extends EC.EventHost
	var pops: Array = []
	func treasure_popup(rec = null, n = null, _c = null) -> void:
		pops.append([int(rec.get("id", 0)) if rec is Dictionary else 0, n])


func _check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		print("FAIL ", tag, " ", JSON.stringify(detail).left(400))


func _ready() -> void:
	if has_meta("runner"):
		_run.call_deferred()
		return
	var r := Node.new()
	r.set_script(get_script())
	r.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(r)


func _count(drops: Array, id: int) -> int:
	var n := 0
	for g in XVictoryScreen.grouped_drops(drops):
		if int(g.kind) == 1 and int(g.id) == id:
			n += int(g.count)
	return n


## #1 战斗掉落：倒下弹图标（drop_snapshot）、结算页、入包三处一致；lock＝开掉落动画走倒下即发
func _battle(s: XState, tq: bool, lock: bool) -> void:
	var tag := ("tq" if tq else "xy") + ("_lock" if lock else "")
	XState.current = s
	XConfig.set_flag("MOG_TrPopUpBattle_Key", lock)
	var lg := FixedRoll.new()
	lg.fixed = [{"kind": 1, "id": FOOD}, {"kind": 1, "id": PLAIN}]
	lg.setup(15, s)
	lg.advance_loot_on_collapse = lock
	var food0 := s.item_count(FOOD)
	var plain0 := s.item_count(PLAIN)
	var e: XEnemy = lg.enemies.filter(func(x): return not x.hidden)[0]
	for x in lg.enemies:
		x.hp = 0.0
		if not x.state_ids.has(1):
			x.add_new_state(1)
	var snap := lg.drop_snapshot(e) if not lock else []
	lg.resolve_collapses()
	snap = lg.drop_snapshot(e)
	var r := lg.rewards()
	lg.grant(r)
	var shown_food := _count(r.drops, FOOD)
	var got_food := s.item_count(FOOD) - food0
	var popup_food := snap.filter(func(d): return int(d.kind) == 1 and int(d.id) == FOOD).size()
	_check(tag + "_food_shown_eq_bag", shown_food == got_food and popup_food == got_food, [shown_food, popup_food, got_food])
	_check(tag + "_food_expected", got_food == (0 if tq else 1), got_food)
	_check(tag + "_plain_kept", _count(r.drops, PLAIN) >= 1 and s.item_count(PLAIN) - plain0 == _count(r.drops, PLAIN), [_count(r.drops, PLAIN), s.item_count(PLAIN) - plain0])
	lg.end_battle(0)


func _event(s: XState, list: Array) -> PopHost:
	XState.current = s
	var h := PopHost.new()
	add_child(h)
	var it := MVInterpreter.new(h, 4, 1, list)
	await it.run()
	h.queue_free()
	return h


func _cmd126(id: int, n: int) -> Array:
	return [{"code": 126, "indent": 0, "parameters": [id, 0, 0, n]}, {"code": 0, "indent": 0, "parameters": []}]


func _run() -> void:
	var kit := Kit.new("xiyou_tianqi_t688")
	var orig_popup := XConfig.flag("MOG_TrPopUpBattle_Key")

	# 0. gain_item 返回实际入包数（验收 5）；西游档入包照旧
	var x := XState.new_game_blank()
	XState.current = x
	_check("ret_xy_food", x.gain_item(FOOD, 1) == 1 and x.item_count(FOOD) == 1, x.item_count(FOOD))
	x.set("items", {PLAIN: 9998})
	_check("ret_xy_cap", x.gain_item(PLAIN, 5) == 1 and x.item_count(PLAIN) == 9999, x.item_count(PLAIN))
	_check("ret_xy_neg", x.gain_item(PLAIN, -3) == -3, x.item_count(PLAIN))
	_check("ret_xy_eco", x.gain_item(2451, 2) == 2, x.variable(XState.ECO_SCORE_VAR))
	var t := Kit.new_game("xunchang")
	_check("ret_tq_food", t.gain_item(FOOD, 1) == 0 and t.item_count(FOOD) == 0 and t.item_gain_blocked(FOOD), t.item_count(FOOD))
	_check("ret_tq_catcher_pill", t.item_gain_blocked(CATCHER) and t.item_gain_blocked(PILL) and not t.item_gain_blocked(PLAIN))
	_check("ret_tq_plain", t.gain_item(PLAIN, 2) == 2)
	XState.current = x  # 宠物隐藏按 XState.current 判（实机里就是本档）
	_check("xy_not_blocked", not x.item_gain_blocked(FOOD) and not x.item_gain_blocked(CATCHER) and not x.item_gain_blocked(PILL))

	# 1. 战斗掉落（验收 1）：不开／开掉落动画两种
	for lock in [false, true]:
		_battle(Kit.new_game("xunchang"), true, lock)
		_battle(XState.new_game(2, 1, [8]), false, lock)
	# 附加掉落那条（rewards 末尾）同一个滤网
	XState.current = t
	var lg := XBattleLogic.new()
	lg.setup(15, t)
	var kept := lg._tianqi_gainable([{"kind": 1, "id": FOOD}, {"kind": 1, "id": PLAIN}, {"kind": 2, "id": 1}])
	_check("tq_extra_filter", kept.size() == 2 and kept.all(func(d): return not (int(d.kind) == 1 and int(d.id) == FOOD)), kept)
	lg.end_battle(1)
	XState.current = x
	var lgx := XBattleLogic.new()
	lgx.setup(15, x)
	_check("xy_extra_untouched", lgx._tianqi_gainable([{"kind": 1, "id": FOOD}]).size() == 1)
	lgx.end_battle(1)

	# 2. 大厅奥尔夫尼 Map004 EV1 第 0 页（验收 2）：天启篇不弹捕获器、背包 0；西游档照旧弹 100、入包 100
	var list: Array = XDB.map(4).events[1].pages[0].list
	var tq := Kit.new_game("xunchang")
	var h1: PopHost = await _event(tq, list)
	_check("tq_map004_no_catcher_popup", not h1.pops.any(func(p): return int(p[0]) == CATCHER) and tq.item_count(CATCHER) == 0, h1.pops)
	_check("tq_map004_gold_popup_kept", h1.pops.any(func(p): return int(p[0]) == 0), h1.pops)
	var xy := XState.new_game_blank()
	var h2: PopHost = await _event(xy, list)
	_check("xy_map004_catcher", h2.pops.any(func(p): return int(p[0]) == CATCHER and int(p[1]) == 100) and xy.item_count(CATCHER) == 100, [h2.pops, xy.item_count(CATCHER)])

	# 4. 丹房仙丹（验收 4）：Map181 EV2～4 的 126 给 1726～1728；天启篇这几颗挡下、不弹；西游档照弹
	var pills := []
	for ev in [2, 3, 4]:
		for pg in XDB.map(181).events[ev].pages:
			for c in pg.list:
				if int(c.code) == 126 and int(c.parameters[1]) == 0:
					pills.append(int(c.parameters[0]))
	_check("map181_pills", pills.has(1726) and pills.has(1727) and pills.has(1728), pills)
	for id in [1726, 1727, 1728]:
		var tp := Kit.new_game("xunchang")
		var hp: PopHost = await _event(tp, _cmd126(id, 1))
		_check("tq_pill_%d" % id, hp.pops.is_empty() and tp.item_count(id) == 0, hp.pops)
	var xp := XState.new_game_blank()
	var hx: PopHost = await _event(xp, _cmd126(PILL, 1))
	_check("xy_pill", hx.pops == [[PILL, 1]] and xp.item_count(PILL) == 1, hx.pops)
	# 天启篇：到上限只弹实际进的数；西游档照旧弹指令数（不改）
	var tc := Kit.new_game("xunchang")
	tc.items[PLAIN] = 9998
	var hc: PopHost = await _event(tc, _cmd126(PLAIN, 5))
	_check("tq_cap_popup_actual", hc.pops == [[PLAIN, 1]], hc.pops)
	var xc := XState.new_game_blank()
	xc.items[PLAIN] = 9998
	var hxc: PopHost = await _event(xc, _cmd126(PLAIN, 5))
	_check("xy_cap_popup_unchanged", hxc.pops == [[PLAIN, 5]], hxc.pops)

	# 3. 挖宝（验收 3）：宝点 1 的物品段逐个预掷值都挖一次；天启篇抽到的每件都真进包、不再抽到被挡的；西游档候选不变
	var sp: Dictionary = XTreasureMap.spots()[1]
	var blocked_raw := 0
	var dug := 0
	for v in range(0, 400):
		if v % 80 >= 20:
			continue
		var raw_id: int = sp.item[v % sp.item.size()]
		for mode in ["tq", "xy"]:
			var d: XState = Kit.new_game("xunchang") if mode == "tq" else XState.new_game(2, 1, [8])
			XState.current = d
			d.gain_item(212, 1)
			var g := []
			for k in XTreasureMap.LENGTH:
				g.append(v)
			d.rom.g = g
			d.rom.gn = 0
			d.rom.m = []
			var bag0: Dictionary = d.items.duplicate()
			var out := XTreasureMap.run(d, 1, 10, 117)
			var gained := []
			for id in d.items:
				if int(id) != 212 and int(d.items[id]) > int(bag0.get(id, 0)):
					gained.append(int(id))
			var toast := str(out.toasts[0]) if not (out.toasts as Array).is_empty() else ""
			if mode == "tq":
				dug += 1
				if d.item_gain_blocked(raw_id):
					blocked_raw += 1
				var ok := false
				if gained.size() == 1:
					var id := int(gained[0])
					var count := d.item_count(id) - int(bag0.get(id, 0))
					var expected := "获得物品：" + str(XDB.rec("Items", id).get("name", ""))
					if count > 1:
						expected += " ×%d" % count
					ok = toast == expected and not d.item_gain_blocked(id) and d.item_count(212) == 0
				_check("tq_dig_v%d" % v, ok, [toast, gained, d.item_count(212)])
			else:
				_check("xy_dig_v%d" % v, gained == [raw_id] and d.item_count(212) == 0, [toast, gained, raw_id])
	_check("tq_dig_hit_blocked_rolls", blocked_raw >= 1, [blocked_raw, dug])

	XConfig.set_flag("MOG_TrPopUpBattle_Key", orig_popup)
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t688", "passed": checks - failures.size(), "total": checks, "failures": failures}))
	get_tree().quit(0 if failures.is_empty() else 1)
