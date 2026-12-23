extends Node
## T847 启封开局赠礼、EV059／EV045 死菜单、EV061 上架地狱淬体V（掉率重设计 v1.0 4.2 第 4 条）：
## 一、五档开局指令与实跑入包；开关关掉逐条回原样；原版难度分支借用时不重复发；
## 二、货单：五档、西游档、专精书货架、两个开关；真 EV061 开店、买下、扣券扣积分、学会；
## 三、奥尔夫尼与各宿主选单、EV061 每一项：点了都有话或有窗口。
## 四、持有数缺陷（XTianqiCountFix）：花光后不能白抽、炼材变量归零；开关与西游档照原版。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DIFFS := ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]
const GIFTS := {"xunchang": [0, 0, 0, 0], "jianxian": [0, 0, 0, 0], "jiusi": [1, 0, 0, 50],
	"lianyu": [1, 1, 0, 80], "zhengdao": [1, 1, 1, 100]}
const GIFT_ITEMS := [1395, 1396, 1397, 1639]
var results: Array = []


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
	var kit = Kit.new("xiyou_t847")
	for k in ["rift1", "rift2", "rift3", "rift4"]:
		XConfig.whisper_mark(k)
	seed(847)
	_gift_commands()
	_goods()
	await _live()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 开局指令里的给物品（号 → 数量）
func _given(list: Array) -> Array:
	return GIFT_ITEMS.map(func(id): return list.filter(func(c): return int(c.code) == 126 and int(c.parameters[0]) == id) \
		.reduce(func(sum, c): return sum + int(c.parameters[3]), 0))


func _gift_commands() -> void:
	var lineup: Array = XTier.ids(XTier.WEAK).slice(0, 5)
	for d in DIFFS:
		var on := XTianqi.opening_commands(3, d, lineup)
		XTianqi.OPENING_GIFT_V10 = false
		var off := XTianqi.opening_commands(3, d, lineup)
		XTianqi.OPENING_GIFT_V10 = true
		_check("gift_%s" % d, _given(on) == GIFTS[d], _given(on))
		_check("gift_off_%s" % d, _given(off) == [0, 0, 0, 0], _given(off))
		var said := on.any(func(c): return int(c.code) == 401 and str(c.parameters[0]).contains(XTianqi.OPENING_GIFT_LINE))
		_check("gift_line_%s" % d, said == (GIFTS[d][3] > 0), said)
		var extra: int = 0 if GIFTS[d][3] == 0 else XTianqi._opening_gift(d).size()
		_check("gift_only_adds_%s" % d, on.size() == off.size() + extra, [on.size(), off.size(), extra])
		# 借原版难度分支时，原版自己给，不叠
		XTianqi.UNIFIED_LEGACY = false
		_check("gift_not_stacked_%s" % d, XTianqi._opening_gift(d).is_empty())
		XTianqi.UNIFIED_LEGACY = true


func _has_book(goods: Array) -> bool:
	return goods.any(func(g): return int(g[0]) == 0 and int(g[1]) == XTianqiHall.BOOK_ITEM)


func _goods() -> void:
	var shelf := [[0, 1488, 0, 0, false], [0, 1489, 0, 0]]
	var mastery := [[0, 2207, 0, 0, false], [0, 2210, 0, 0]]
	for d in DIFFS:
		var s := Kit.new_game(d)
		var want: bool = d in ["jiusi", "lianyu", "zhengdao"]
		_check("shelf_%s" % d, _has_book(XTianqiHall.shop_goods(s, 4, 61, shelf)) == want)
		_check("shelf_mastery_%s" % d, XTianqiHall.shop_goods(s, 4, 61, mastery) == mastery)
	var s := Kit.new_game("lianyu")
	_check("shelf_no_dup", XTianqiHall.shop_goods(s, 4, 61, XTianqiHall.shop_goods(s, 4, 61, shelf)).size() == 3)
	_check("shelf_other_shop", XTianqiHall.shop_goods(s, 225, 10, shelf) == shelf and XTianqiHall.shop_goods(s, 4, 54, shelf) == shelf)
	_check("shelf_input_untouched", shelf.size() == 2)
	XTianqiHall.SHELF_2230_V10 = false
	_check("shelf_switch_off", XTianqiHall.shop_goods(s, 4, 61, shelf) == shelf)
	XTianqiHall.SHELF_2230_V10 = true
	XTianqiGeneralBooks.ENABLED = false
	_check("shelf_needs_retune", XTianqiHall.shop_goods(s, 4, 61, shelf) == shelf)
	XTianqiGeneralBooks.ENABLED = true
	var plain := XState.new_game_blank()
	XState.current = plain
	_check("shelf_plain", XTianqiHall.shop_goods(plain, 4, 61, shelf) == shelf)


func _event(map: XMapScene, id: int) -> MVEvent:
	for e in map.events:
		if e.event_id == id:
			return e
	return null


var _ran := false


func _run_event(map: XMapScene, id: int) -> void:
	_ran = false
	await map.run_event(_event(map, id))
	_ran = true


## 跑一个事件，自动关掉冒出来的页面；返回 {done, said, pages}
func _play(map: XMapScene, id: int, answers: Array) -> Dictionary:
	XMessageBox.auto_answers = answers.duplicate()
	XMessageBox.transcript.clear()
	XShop.auto_log.clear()
	var pages := []
	_run_event(map, id)
	for _f in 900:
		if _ran:
			break
		await get_tree().process_frame
		if map.scene_page_open():
			var page: Node = map._scene_pages.back()
			pages.append(str(page.get_script().resource_path.get_file()) if page.get_script() != null else page.get_class())
			if page.has_signal("closed"):
				var argc := 0
				for sg in page.get_signal_list():
					if sg.name == "closed":
						argc = sg.args.size()
				if argc == 0:
					page.emit_signal("closed")
				else:
					page.emit_signal("closed", null)
			page.queue_free()
			await get_tree().process_frame
	return {"done": _ran, "said": XMessageBox.transcript.duplicate(), "pages": pages + XShop.auto_log.map(func(l): return "shop")}


func _labels(map: XMapScene, s: XState, id: int) -> Array:
	return XTianqiHall.menu(map, s, id).map(func(o): return str(o[0]))


## 选单里除「离开」外每一项都点一遍：要么多说了话（不只是「选择：…」），要么开了窗口
func _every_item(map: XMapScene, s: XState, tag: String) -> void:
	for host_id in XTianqiHall.HOSTS:
		var labels := _labels(map, s, host_id)
		for i in maxi(0, labels.size() - 1):
			var now := _labels(map, s, host_id)
			var at := now.find(labels[i])
			if at < 0:
				continue   # 上一项领完了东西，这项不再列
			# 改版向导的玩法介绍是循环选单，取完答案默认选第一项会绕不出来：垫一串 5（它的「离开」；别处越界＝取消）
			var pad := []
			pad.resize(40)
			pad.fill(5)
			var r: Dictionary = await _play(map, host_id, [at] + pad)
			var head: int = r.said.find("选择：" + str(labels[i]))
			var after: Array = r.said.slice(head + 1).filter(func(t): return not str(t).begins_with("选择："))
			_check("react_%s_%d_%s" % [tag, host_id, labels[i]], r.done and head >= 0 and (not after.is_empty() or not r.pages.is_empty()), r)


func _live() -> void:
	XShop.auto_close = true
	var s := Kit.new_game("jiusi")
	s.map_id = 4
	s.x = 14
	s.y = 25
	var map := XMapScene.new()
	add_child(map)
	for _f in 300:
		await get_tree().process_frame
		if map.player != null and map.map_id == 4 and not map.busy:
			break
	_check("live_in_hall", map.map_id == 4 and not map.busy, [map.map_id, map.busy])

	# 赠礼真入包
	for d in DIFFS:
		var st := Kit.new_game(d)
		var before := GIFT_ITEMS.map(func(id): return st.item_count(id))
		if not XTianqi._opening_gift(d).is_empty():
			var interp := MVInterpreter.new(map, 4, 0, XTianqi._opening_gift(d) + [{"code": 0, "indent": 0, "parameters": []}])
			await interp.run()
		var got := range(GIFT_ITEMS.size()).map(func(i): return st.item_count(GIFT_ITEMS[i]) - before[i])
		_check("gift_bag_%s" % d, got == GIFTS[d], got)
	XState.current = s
	s.map_id = 4

	# 死菜单：EV059（开关条件硬打开也不列）、EV045（天虎令在队）
	s.set_switch(2497, true)
	if not s.party.has(104):
		s.party.append(104)
	s.set_variable(20, 23)
	map.refresh_events()
	var l1 := _labels(map, s, 1)
	_check("dead_pruned", not l1.has("难度赠礼") and not l1.has("武器碎片（16、22 层）"), l1)
	XTianqiHall.PRUNE_DEAD_V10 = false
	var off := _labels(map, s, 1)
	_check("dead_switch_off", off.has("难度赠礼") and off.has("武器碎片（16、22 层）"), off)
	XTianqiHall.PRUNE_DEAD_V10 = true
	XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS = false
	_check("shard_kept_when_weapons_back", _labels(map, s, 1).has("武器碎片（16、22 层）"), _labels(map, s, 1))
	XTianqiWeaponRework.RETIRE_EXCLUSIVE_WEAPONS = true
	s.set_switch(2497, false)

	# 各宿主选单逐项（欠债让讨债人出现）
	s.set_variable(206, -3000)
	map.refresh_events()
	await _every_item(map, s, "debt")
	s.set_variable(206, 0)
	s.set_variable(20, 3)
	map.refresh_events()

	# EV061：三项逐个点
	s.set_variable(20, 13)
	map.refresh_events()
	var r: Dictionary = await _play(map, 61, [0])
	var goods: Array = XShop.auto_log.back().goods if not XShop.auto_log.is_empty() else []
	_check("ev061_books_shop", r.done and r.pages.has("shop") and _has_book(goods), [r.pages, goods.size()])
	r = await _play(map, 61, [1])
	var mastery: Array = XShop.auto_log.back().goods if not XShop.auto_log.is_empty() else []
	_check("ev061_mastery_shop", r.done and r.pages.has("shop") and not mastery.is_empty() and not _has_book(mastery), [r.pages, mastery.size()])
	s.gain_item(2201, -s.item_count(2201))
	s.set_variable(1464, 400)   # 花光前记下的旧数：修好后每次按背包重读，照样抽不了
	map.refresh_events()
	r = await _play(map, 61, [2, 0])
	_check("ev061_draw_poor", r.done and "\n".join(r.said).contains("不够") and s.variable(1464) == 0, [r.said, s.variable(1464)])
	s.gain_item(2201, 25)
	var bag := s.items.duplicate()
	r = await _play(map, 61, [2, 0])
	_check("ev061_draw_rich", r.done and s.item_count(2201) == 0 and s.items != bag, [s.item_count(2201), r.said])

	# 买下地狱淬体V：39 券＋1300 积分
	var rec := XItemMarks.shop_rec(0, XTianqiHall.BOOK_ITEM)
	s.gain_item(2201, 38 - s.item_count(2201))
	s.set_variable(206, 1300)
	_check("book_needs_39", not XItemMarks.can_buy(s, rec, 0))
	s.gain_item(2201, 1)
	s.set_variable(206, 1299)
	_check("book_needs_1300", not XItemMarks.can_buy(s, rec, 0))
	s.set_variable(206, 1300)
	_check("book_buyable", XItemMarks.can_buy(s, rec, 0))
	XItemMarks.buy(s, rec, 0)
	_check("book_paid", s.item_count(XTianqiHall.BOOK_ITEM) == 1 and s.item_count(2201) == 0 and s.variable(206) == 0,
		[s.item_count(XTianqiHall.BOOK_ITEM), s.item_count(2201), s.variable(206)])

	await _stale_counts(map, s)

	XShop.auto_close = false
	XMessageBox.auto_answers = []
	map.queue_free()
	for _f in 60:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout


const COUNT_VARS := {376: 1920, 380: 1953, 379: 1954, 541: 1955, 542: 2452, 543: 2453, 544: 2454, 545: 2455, 546: 2456}


func _call_ce(map: XMapScene, id: int) -> void:
	var interp := MVInterpreter.new(map, 4, 0, [{"code": 117, "indent": 0, "parameters": [id]}, {"code": 0, "indent": 0, "parameters": []}])
	await interp.run()


func _stale_counts(map: XMapScene, s: XState) -> void:
	# 三个公共事件：守卫去掉后只剩写数指令；别的公共事件、关开关、西游档原样返回
	for id in XTianqiCountFix.EVENTS:
		var raw: Array = XDB.rec("CommonEvents", id).list
		var fixed := XTianqiCountFix.event_list(s, id, raw)
		var writes := func(l): return l.filter(func(c): return int(c.code) == 122).size()
		_check("count_list_%d" % id, not fixed.any(func(c): return int(c.code) == 111 or int(c.code) == 412) and writes.call(fixed) == writes.call(raw),
			[raw.size(), fixed.size()])
		XTianqiCountFix.ENABLED = false
		_check("count_off_%d" % id, XTianqiCountFix.event_list(s, id, raw) == raw)
		XTianqiCountFix.ENABLED = true
		var plain := XState.new_game_blank()
		_check("count_plain_%d" % id, XTianqiCountFix.event_list(plain, id, raw) == raw)
		XState.current = s   # new_game_blank 会把当前档换掉
	var other: Array = XDB.rec("CommonEvents", 1440).list
	_check("count_other_ce", XTianqiCountFix.event_list(s, 1440, other) == other)

	# 九种炼材：花光归零，有货照实写
	for v in COUNT_VARS:
		s.gain_item(COUNT_VARS[v], -s.item_count(COUNT_VARS[v]))
		s.set_variable(v, 40)
	await _call_ce(map, 1315)
	_check("materials_zero", COUNT_VARS.keys().all(func(v): return s.variable(v) == 0), COUNT_VARS.keys().map(func(v): return s.variable(v)))
	s.gain_item(1953, 7)
	await _call_ce(map, 1315)
	_check("materials_real", s.variable(380) == 7 and s.variable(379) == 0, [s.variable(380), s.variable(379)])

	# 丹药抽奖 EV063：21 层起、吃过四品丹（开关 2469）
	s.set_switch(2469, true)
	s.set_variable(20, 23)
	map.refresh_events()
	s.gain_item(2530, -s.item_count(2530))
	s.set_variable(1478, 500)
	var used := s.variable(1455)
	var r: Dictionary = await _play(map, 63, [1])
	_check("ev063_draw_poor", r.done and "\n".join(r.said).contains("数量不够") and s.variable(1455) == used and s.variable(1478) == 0, [r.said, s.variable(1455)])
	s.gain_item(2530, 50)
	r = await _play(map, 63, [1])
	_check("ev063_draw_rich", r.done and s.item_count(2530) == 0 and s.variable(1455) == used + 1, [r.said, s.item_count(2530), s.variable(1455)])
	r = await _play(map, 63, [1])
	_check("ev063_no_second_free", r.done and s.variable(1455) == used + 1, [r.said, s.variable(1455)])
	# 关开关：照原版，零碎片按旧数白抽
	XTianqiCountFix.ENABLED = false
	s.set_variable(1478, 100)
	r = await _play(map, 63, [1])
	_check("ev063_switch_off_original", r.done and s.variable(1455) == used + 2, [r.said, s.variable(1455)])
	XTianqiCountFix.ENABLED = true
	s.set_switch(2469, false)
