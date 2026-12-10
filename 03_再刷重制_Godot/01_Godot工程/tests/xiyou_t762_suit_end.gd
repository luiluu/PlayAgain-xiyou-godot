extends Node
## T762 天启篇套装例外收尾（XTianqiSuitEnd；设计稿 天启篇_套装例外收尾_v0.1，Kyo 2026-12-10）：
## 一、火语项链 4188／戒指 4189 挂 20 层喜乐天火系怪吉吉法师 543、吉吉祭祀 544（面板概率 3%，同层段精灵幻影／呼风唤雨的现行值）：
##     天启篇掉落行有、走招牌掉落（带 sig）；图鉴也列；西游档两处都没有；DROPS 关掉就没有；火语没有混进通用池。
## 二、配方书 1856 天启篇商店下架、别的商品不动；西游档照卖；SHOP 关掉照卖。
## 三、2 件配方饰品 8 套最低按 3 阶（+4%）：1 级件的火语／落冰等阶取 3；3 件盔甲套 195 不动（1 阶）；装备更高阶（4 阶）不被压低；
##     MIN_TIER 关掉回 1 阶；西游档不读表；表里改数字就换阶。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []
var kit: Kit
const SUITS_8 := [202, 203, 204, 205, 206, 207, 209, 211]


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
	kit = Kit.new("xiyou_t762_suit_end")
	_drops()
	_shop()
	_tiers()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _rows(s: XState, enemy_id: int) -> Array:
	var lg := XBattleLogic.new()
	lg.setup(1, s)
	var e := XEnemy.new().setup(enemy_id, s.difficulty)
	var rows := lg.drop_chances(e)
	lg.end_battle(1)
	return rows.filter(func(r): return int(r.kind) == 3 and (int(r.id) == 4188 or int(r.id) == 4189))


func _drops() -> void:
	var s := Kit.new_game("xunchang")
	s.map_id = 116
	var xs := {}
	for eid in [543, 544]:
		var r := _rows(s, eid)
		xs[eid] = r
		_check("tq_rows_%d" % eid, r.size() == 2 and r.all(func(x): return x.has("sig") and float(x.chance) > 0.005 and float(x.chance) <= 0.2), r)
	var other := _rows(s, 542)
	_check("other_enemy_none", other.is_empty(), other)
	# 面板概率 3%（寻常档、无加成时 chance 就是 3% × 全队倍率 × 难度倍率）
	var base := XTianqiDrop.signature_base(3, 4188, 0.03, 543)
	_check("base_three_pct", is_equal_approx(base, 0.03), base)
	# 图鉴
	var book := XMapTransfer.drops(s, XDB.rec("Enemies", 544)).filter(func(r): return int(r.kind) == 3 and (int(r.id) == 4188 or int(r.id) == 4189))
	_check("book_lists_both", book.size() == 2 and book.all(func(r): return float(r.rate) > 0.0), book)
	var book_other := XMapTransfer.drops(s, XDB.rec("Enemies", 542)).filter(func(r): return int(r.kind) == 3 and int(r.id) == 4188)
	_check("book_other_none", book_other.is_empty())
	# 没混进通用池／重抽池扫描（_extra_drops 不变）
	var extra := XBattleLogic._extra_drops(XDB.rec("Enemies", 544)).filter(func(x): return int(x.id) == 4188)
	_check("extra_drops_untouched", extra.is_empty())
	var pool_has := false
	for g in range(0, 7):
		for row in XTianqiDrop.pool(g):
			if int(row[0]) == 3 and (int(row[1]) == 4188 or int(row[1]) == 4189):
				pool_has = true
	_check("not_in_generic_pool", not pool_has)
	# 开关
	XTianqiSuitEnd.DROPS = false
	_check("switch_drops_off", _rows(s, 543).is_empty())
	XTianqiSuitEnd.DROPS = true
	XTianqiSuitEnd.ENABLED = false
	_check("switch_all_off", _rows(s, 543).is_empty())
	XTianqiSuitEnd.ENABLED = true
	# 西游档
	var old := XState.new_game_blank()
	XState.current = old
	old.map_id = 116
	_check("xiyou_no_rows", _rows(old, 543).is_empty() and _rows(old, 544).is_empty())
	var xbook := XMapTransfer.drops(old, XDB.rec("Enemies", 544)).filter(func(r): return int(r.kind) == 3 and (int(r.id) == 4188 or int(r.id) == 4189))
	_check("xiyou_book_none", xbook.is_empty(), xbook)
	_check("xiyou_drop_rows_api", XTianqiSuitEnd.drop_rows(old, 543).is_empty())
	XState.current = s


func _shop() -> void:
	var s := Kit.new_game("xunchang")
	var goods := [[0, 1856, 0, 1000], [0, 1855, 0, 1000], [0, 1857, 0, 1000]]
	var got := XShopStock.prepare_policy(goods)
	var ids := got.map(func(g): return int(g[1]))
	_check("tq_shop_delisted", not ids.has(1856) and ids.has(1855) and ids.has(1857), ids)
	_check("tq_shop_armor_same_id_kept", XTianqiSuitEnd.shop_goods([[2, 1856, 0, 1]]).size() == 1)
	XTianqiSuitEnd.SHOP = false
	_check("switch_shop_off", XShopStock.prepare_policy(goods).map(func(g): return int(g[1])).has(1856))
	XTianqiSuitEnd.SHOP = true
	var old := XState.new_game_blank()
	XState.current = old
	_check("xiyou_shop_sells", XShopStock.prepare_policy(goods).map(func(g): return int(g[1])).has(1856))
	XState.current = s
	XShopStock.close_policy()


func _piece(sid: int, lv: int, et := 9) -> Dictionary:
	return {"kind": "armor", "name": "测试套装件%d" % sid, "params": [0, 0, 0, 0, 0, 0, 0, 0], "traits": [], "etypeId": et,
		"meta": {"req_level": str(lv)}, "equipment": {"suits": [sid]}}


func _wear(a: XActor, items: Array) -> void:
	a.keep_unequippable = true
	for i in range(a.equips.size()):
		a.equips[i] = {}
	for i in range(items.size()):
		if i + 1 < a.equips.size():
			a.equips[i + 1] = items[i]
		else:
			a.equips.append(items[i])
	a.param_mark_dirty()
	a.param_refresh()
	a.refresh_passive()


func _tpl(a: XActor) -> Array:
	return XEquipSuits.active(a).filter(func(b): return b.has("tqTemplate")).map(func(b): return b.tqTemplate)


func _tiers() -> void:
	var s := Kit.new_game("xunchang")
	var a: XActor = s.actor(XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))[0])
	XTianqiSuits.reload_template()
	_check("table_8_suits", XTianqiSuitEnd.table().get("min_tier", {}).size() == 8 and SUITS_8.all(func(x): return XTianqiSuitEnd.min_tier(x) == 3))
	for sid in SUITS_8:
		_wear(a, [_piece(sid, 1, 9), _piece(sid, 1, 10)])
		_check("tier3_%d" % sid, XTianqiSuits.suit_tier(a, sid) == 3, XTianqiSuits.suit_tier(a, sid))
	# 值：火语 2 件 3 阶 ＝ +4（本系），原来 +1
	_wear(a, [_piece(202, 1, 9), _piece(202, 1, 10)])
	var t := _tpl(a)
	_check("fire_value_4", t.size() == 1 and is_equal_approx(float(t[0].value), 4.0) and int(t[0].tier) == 3, t)
	XTianqiSuitEnd.MIN_TIER = false
	t = _tpl(a)
	_check("switch_off_back_to_1", t.size() == 1 and is_equal_approx(float(t[0].value), 1.0) and int(t[0].tier) == 1, t)
	XTianqiSuitEnd.MIN_TIER = true
	# 部件本来就 4 阶（等级 70）不被压低；2 阶（等级 40）被抬到 3 阶
	_wear(a, [_piece(202, 70, 9), _piece(202, 70, 10)])
	_check("high_not_lowered", XTianqiSuits.suit_tier(a, 202) == 4, XTianqiSuits.suit_tier(a, 202))
	_wear(a, [_piece(202, 40, 9), _piece(202, 70, 10)])
	_check("tier2_raised_to_3", XTianqiSuits.suit_tier(a, 202) == 3, XTianqiSuits.suit_tier(a, 202))
	# 没穿返回 0；3 件盔甲套 195 不动
	_wear(a, [])
	_check("none_worn_zero", XTianqiSuits.suit_tier(a, 202) == 0)
	_wear(a, [_piece(195, 1, 3), _piece(195, 1, 4), _piece(195, 1, 5)])
	_check("armor_suit_unchanged", XTianqiSuits.suit_tier(a, 195) == 1 and XTianqiSuitEnd.min_tier(195) == 0, XTianqiSuits.suit_tier(a, 195))
	# 改表就换阶
	var tbl := XTianqiSuitEnd.table().duplicate(true)
	tbl["min_tier"]["202"] = 2
	XTianqiSuitEnd.reload_table(tbl)
	_wear(a, [_piece(202, 1, 9), _piece(202, 1, 10)])
	_check("table_edit_changes_tier", XTianqiSuits.suit_tier(a, 202) == 2, XTianqiSuits.suit_tier(a, 202))
	XTianqiSuitEnd.reload_table()
	# 西游档不读表
	var old := XState.new_game_blank()
	XState.current = old
	_check("xiyou_min_tier_zero", XTianqiSuitEnd.min_tier(202) == 0)
	XState.current = s
