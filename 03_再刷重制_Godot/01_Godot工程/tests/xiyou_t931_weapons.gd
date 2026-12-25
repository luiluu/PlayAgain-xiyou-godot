extends Node
## T931 启封深渊新武器：记录、生成、能不能穿、卡面、底子、存读档、货架、掉落；西游档一律没有。
## 14 条特效在 xiyou_t931_fx。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const W := preload("res://modes/xiyou/core/tianqi_abyss_weapons.gd")

var results: Array = []
var kit: Kit


func _ready() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", str(detail).left(900))


func _run() -> void:
	XMessageBox.auto = true
	kit = Kit.new("xiyou_t931_weapons")
	_records()
	_sources()
	_xiyou()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit(0 if passed == results.size() else 1)


func _wearers() -> Array:
	var out := []
	var seen := {}
	var t: Array = XDB.table("Actors")
	for i in range(1, t.size()):
		if not t[i] is Dictionary or str(t[i].get("name", "")) == "" or seen.has(int(t[i].classId)) or XImportedBalance.is_disabled_actor(i):
			continue
		seen[int(t[i].classId)] = true
		var a := XActor.new().setup(i)
		a._lv = 99
		out.append(a)
	return out


func _records() -> void:
	var s := Kit.new_game()
	var who := _wearers()
	check("rec.count", W.ids().size() == 14, W.ids())
	check("rec.off_table", W.ids().all(func(i): return i >= XDB.table("Weapons").size()))
	for id in W.ids():
		var w := W.row(id)
		var r := XDB.rec("Weapons", id)
		var n := str(w.name)
		check("rec.%s" % n, int(r.get("id", 0)) == id and str(r.name) == n and int(r.wtypeId) == int(w.wtype) and int(r.meta.req_level) == 70 and int(r.meta.quality) == 8, r)
		var it := XGear.create("weapon", id, s)
		check("make.%s" % n, not it.is_empty() and int(it.base) == id and str(it.name).contains(n), it)
		XTianqiAffixRoll.set_affixes(it, [])  # 随机词条会加命中、减伤，量卡面普通数时清掉
		var a = null
		for x in who:
			if x.can_equip(it):
				a = x
				break
		check("wear.%s" % n, a != null)
		if a == null:
			continue
		# 主攻只给一边：和 70 级不朽标准线同数，另一边是 0
		var base := XTianqiGear.new_base(it, r.params)
		var main := 2 if str(w.main) == "atk" else 4
		check("base.%s" % n, float(base[main]) > 0.0 and float(base[6 - main]) == 0.0 and is_equal_approx(float(base[main]), _peer_main(w)), [base, _peer_main(w)])
		a.equips[0] = {}
		a.refresh_passive()
		var before := _panel(a)
		a.equips[0] = it
		a.param_mark_dirty()
		a.refresh_passive()
		a.read_touch()
		check("held.%s" % n, int(W.held(a).get("id", 0)) == id and not W.fx(a, str(w.effect.code)).is_empty())
		var after := _panel(a)
		var hc := float(w.hit_crit_pct) / 100.0
		check("hit_crit.%s" % n, is_equal_approx(after.hit - before.hit, hc) and is_equal_approx(after.cri - before.cri, hc), [before, after])
		check("crit_dmg.%s" % n, is_equal_approx(after.crit_dmg - before.crit_dmg, float(w.get("crit_dmg_pct", 0)) / 100.0), [before, after])
		check("skill.%s" % n, is_equal_approx(after.skill - before.skill, float(w.get("skill_pct", 0)) / 100.0), [before, after])
		for e in w.elements:
			check("elem.%s.%d" % [n, int(e)], is_equal_approx(float(it.yep.elementAmplify.get(str(int(e)), 0.0)), float(w.element_pct) / 100.0), it.yep)
		check("heal.%s" % n, is_equal_approx(float(it.get("yep", {}).get("elementAmplify", {}).get("10", 0.0)), float(w.get("heal_pct", 0)) / 100.0))
		check("dr.%s" % n, is_equal_approx(float(XTianqiAffixBattle.personal(a).get("damage_reduction", 1.0)), 1.0 - float(w.get("damage_reduction_pct", 0)) / 100.0), XTianqiAffixBattle.personal(a))
		check("mhp.%s" % n, is_equal_approx(after.mhp_rate / before.mhp_rate, 1.0 + float(w.get("mhp_pct", 0)) / 100.0), [before, after])
		var card := JSON.stringify(XHelpCard.content(it))
		check("card.%s" % n, W.card_lines(w).all(func(l): return card.contains(str(l).trim_prefix("\\c[1]特效：").replace("（", "|").replace("）", "|").get_slice("|", 0))), card)
	# 封副手的都写「(双手)」，不封的都不写
	for w in W.data().weapons:
		var rec := XDB.rec("Weapons", int(w.id))
		check("two_hand.%d" % int(w.id), rec.traits.any(func(t): return int(t.code) == 54) == str(rec.description).contains("(双手)"), rec.description)
	W.ENABLED = false
	check("off.rec_stays", not XDB.rec("Weapons", 8301).is_empty())
	var b := XActor.new().setup(int(s.party[0]))
	b.equips[0] = XGear.create("weapon", 8301, s)
	check("off.no_fx", W.held(b).is_empty())
	W.ENABLED = true
	# 副手那把不生效
	b.equips[0] = null
	b.equips[1] = XGear.create("weapon", 8302, s)
	check("offhand_no_fx", W.held(b).is_empty())
	b.equips[0] = XGear.create("weapon", 8301, s)
	check("mainhand_only", int(W.held(b).get("id", 0)) == 8301)
	# 正常存读档
	var it2 := XGear.create("weapon", 8306, s)
	s.register_gear(it2)
	s.gear.append(it2)
	var back = kit.roundtrip()
	check("save_roundtrip", back.gear.any(func(e): return int(e.get("base", 0)) == 8306 and str(e.name).contains("铁卫长戟")))


func _rows(id: int) -> Dictionary:
	var out := {}
	for x in XBattleLogic._extra_drops(XDB.rec("Enemies", id)):
		out["%d:%d" % [int(x.kind), int(x.id)]] = float(x.rate)
	return out


## 货架：两张图各多 7 把，原来的一件不少；掉落：每把只由同图一只怪掉，概率同这只怪的防具；开关关着两边都没有
func _sources() -> void:
	var s := Kit.new_game()
	var routes: Dictionary = XDB.table("CodexMerchants").routes
	var ids := func(m: int) -> Array: return XAbyssMerchant.route(m).pool.map(func(d): return "%s:%d" % [d.db, int(d.id)])
	var on := {}
	for m in routes:
		on[int(m)] = ids.call(int(m))
	var drops := {}
	for m in [184, 223]:
		for e in routes[str(m)].enemyIds:
			drops[int(e)] = _rows(int(e))
	W.ENABLED = false
	for m in on:
		var mine: Array = W.data().weapons.filter(func(w): return int(w.shelf) == m).map(func(w): return "Weapons:%d" % int(w.id))
		if m in [184, 223]:
			check("shelf.%d.seven" % m, mine.size() == 7 and on[m] == ids.call(m) + mine, on[m])
		elif on[m] != ids.call(m):
			check("shelf.%d.same" % m, false, on[m])
	for w in W.data().weapons:
		var k := "2:%d" % int(w.id)
		var from: Array = drops.keys().filter(func(e): return drops[e].has(k))
		var ok: bool = from.size() == 1 and routes[str(int(w.shelf))].enemyIds.map(func(x): return int(x)).has(from[0])
		check("drop.%d" % int(w.id), ok and drops[from[0]].keys().filter(func(x): return x.begins_with("3:")).all(func(x): return is_equal_approx(drops[from[0]][x], drops[from[0]][k])), [from])
	check("off.no_drop", drops.keys().all(func(e): return _rows(e).keys().all(func(x): return not x.begins_with("2:83"))))
	var kept := drops.keys().all(func(e): return _rows(e).keys() == drops[e].keys().filter(func(x): return not x.begins_with("2:83")))
	check("off.other_drops_same", kept)
	W.ENABLED = true
	check("on.drop_back", drops.keys().all(func(e): return _rows(e) == drops[e]))
	# 商人真能换出来：武器那一组里有这 7 把，拿到手是 70 级不朽
	for m in [184, 223]:
		s.map_id = m
		var got: Array = XTianqiMerchant.bodies(s, "武器", "treasure")
		check("shelf.%d.bodies" % m, got.size() == 7 and got.all(func(d): return W.ids().has(int(d.id)) and int(XAbyssMerchant.item(d).meta.req_level) == 70), got)


## 同等级品质的旧武器，主攻全给一边时的底子
func _peer_main(w: Dictionary) -> float:
	var it := XGear.template("weapon", int(w.template))
	var ref := [0, 0, 1, 0, 0, 0, 0, 0]
	return float(XTianqiGear.new_base(it, ref)[2])


func _panel(a: XActor) -> Dictionary:
	var c := a.passive_cache()
	return {"hit": a.traits_sum(22, 0), "cri": a.traits_sum(22, 2), "crit_dmg": float(c.critHarmRi), "skill": float(c.skillTypeDvup.get("A", 0.0)), "mhp_rate": a.param_rate(0)}


func _xiyou() -> void:
	var s := XState.new()
	XState.current = s
	XTextFix.sync_mode()
	check("xiyou.no_rec", W.ids().all(func(i): return XDB.rec("Weapons", i).is_empty()))
	check("xiyou.off", not W.on(s))
	check("xiyou.shelf_same", [184, 223].all(func(m): return is_same(XAbyssMerchant.route(m), XDB.table("CodexMerchants").routes[str(m)])))
	check("xiyou.drop_same", range(723, 744).all(func(e): return is_same(XDB.rec("Enemies", e), XDB.table("Enemies")[e])))
