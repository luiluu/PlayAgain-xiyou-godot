extends Node
## T931、T932 启封深渊武器（26 层 14 把新的；28 层 12 把换过的旧武器、2 把新的）：记录、生成、能不能穿、卡面、底子、存读档、货架、掉落；西游档一律没有。
## 特效在 xiyou_t931_fx、xiyou_t932_fx。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const W := preload("res://modes/xiyou/core/tianqi_abyss_weapons.gd")

var results: Array = []
var kit: Kit
## 原表双攻就偏一边的：只抬主攻，不清另一边
const LEAN := [1861, 1866, 1867]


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
	check("rec.count", W.ids().size() == 28 and W.ids().filter(func(i): return W.row(i).has("replace")).size() == 12, W.ids())
	check("rec.off_table", W.ids().all(func(i): return (i >= XDB.table("Weapons").size()) == not W.row(i).has("replace")))
	for id in W.ids():
		var w := W.row(id)
		var r := XDB.rec("Weapons", id)
		var n := str(w.name)
		check("rec.%s" % n, int(r.get("id", 0)) == id and str(r.name) == n and int(r.wtypeId) == int(w.wtype) and int(r.meta.req_level) == _lv(w) and int(r.meta.quality) == 8, r)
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
		# 主攻只给一边：和同级不朽标准线同数，另一边是 0（原表就偏一边的三把照原表）
		var base := XTianqiGear.new_base(it, r.params)
		var main := 2 if str(w.main) == "atk" else 4
		check("base.%s" % n, float(base[main]) > 0.0 and (float(base[6 - main]) == 0.0 or id in LEAN) and is_equal_approx(float(base[main]), _peer_main(w)), [base, _peer_main(w), r.params])
		if w.has("replace"):
			_replaced(id, w, r, it)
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
		var gc := XTianqiGearCard.build(it)
		var gc_rows := JSON.stringify(gc.rows)
		var gc_nums := JSON.stringify(gc.nums)
		var dr_ok: bool = (not w.has("damage_reduction_pct")) or (gc_nums.contains("所受伤害") and gc_nums.contains("−%d%%" % int(w.damage_reduction_pct)))
		var at_ok: bool = int(w.get("attack_times", 0)) <= 0 or gc_rows.contains("攻击次数 +%d" % int(w.attack_times))
		check("card_v2.%s" % n, gc_rows.contains("「%s」" % str(w.effect_name)) and gc_rows.contains(str(w.effect_text)) and dr_ok and at_ok, [gc.nums, gc.rows])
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
	for m in [184, 210, 211, 223]:
		for e in routes[str(m)].enemyIds:
			drops[int(e)] = _rows(int(e))
	W.ENABLED = false
	for m in on:
		var mine: Array = W.data().weapons.filter(func(w): return int(w.get("shelf", 0)) == m).map(func(w): return "Weapons:%d" % int(w.id))
		if m in [184, 210, 211, 223]:
			check("shelf.%d.new" % m, mine.size() == (7 if m in [184, 223] else 1) and on[m] == ids.call(m) + mine, on[m])
		elif on[m] != ids.call(m):
			check("shelf.%d.same" % m, false, on[m])
	for w in W.data().weapons.filter(func(x): return x.has("shelf")):
		# 26 层照同一只怪的防具；28 层照同图别的武器（那图的防具是特例，稀有得多）
		var like := "2:18" if int(w.shelf) in [210, 211] else "3:"
		var k := "2:%d" % int(w.id)
		var from: Array = drops.keys().filter(func(e): return drops[e].has(k))
		var ok: bool = from.size() == 1 and routes[str(int(w.shelf))].enemyIds.map(func(x): return int(x)).has(from[0])
		check("drop.%d" % int(w.id), ok and routes[str(int(w.shelf))].enemyIds.all(func(e): return drops[int(e)].keys().filter(func(x): return x.begins_with(like) and (like != "3:" or int(e) == from[0])).all(func(x): return is_equal_approx(drops[int(e)][x], drops[from[0]][k]))), [from])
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


func _lv(w: Dictionary) -> int:
	return int(w.get("level", 70))


## 28 层旧武器：记录里的标签恰好是表里写的那几条；原表对象不动；攻击属性照原表（火目剑改火焰）；开关关掉回到原记录
func _replaced(id: int, w: Dictionary, r: Dictionary, it: Dictionary) -> void:
	var n := str(w.name)
	var src: Dictionary = XDB.table("Weapons")[id]
	var before := JSON.stringify(src)
	var allow := ["dh", "PushDct", "req_level", "Random Variance", "Variable 201 sell Price", "quality", "ici", "pos"]
	allow.append_array((w.elements as Array).map(func(e): return "Element Amplify %d" % int(e)))
	for p in [["heal_pct", ["Element Amplify 10"]], ["skill_pct", ["SkillTypesDvupA", "SkillTypesDvupB", "SkillTypesDvupC"]], ["crit_dmg_pct", ["passiveCrHarmRi"]], ["replace_attack", ["Replace Attack"]]]:
		if w.has(p[0]):
			allow.append_array(p[1])
	var tags := []
	for m in RegEx.create_from_string("<([^:>=]+)").search_all(str(r.note)):
		tags.append(m.get_string(1).strip_edges())
	check("replace.tags.%s" % n, tags.all(func(x): return x in allow) and allow.all(func(x): return x in tags), tags)
	var el := func(rec): return rec.traits.filter(func(t): return int(t.code) == 31).map(func(t): return int(t.dataId))
	check("replace.attack_element.%s" % n, el.call(r) == ([2] if id == 1858 else el.call(src)), [el.call(r), el.call(src)])
	check("replace.price_two_hand.%s" % n, r.price == src.price and r.animationId == src.animationId and r.traits.filter(func(t): return int(t.code) == 54).size() == src.traits.filter(func(t): return int(t.code) == 54).size())
	check("replace.no_old_amp.%s" % n, is_same(XTianqiGear.elem_amp_view(it), it) or JSON.stringify(XTianqiGear.elem_amp_view(it).get("yep", {})) == JSON.stringify(it.yep), it.yep)
	W.ENABLED = false
	check("replace.off_original.%s" % n, str(XDB.rec("Weapons", id).note) == str(src.note))
	W.ENABLED = true
	check("replace.table_untouched.%s" % n, JSON.stringify(XDB.table("Weapons")[id]) == before)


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
	check("xiyou.no_rec", W.ids().all(func(i): return XDB.rec("Weapons", i).is_empty() if not W.row(i).has("replace") else is_same(XDB.rec("Weapons", i), XDB.table("Weapons")[i])))
	check("xiyou.off", not W.on(s))
	check("xiyou.shelf_same", [184, 223].all(func(m): return is_same(XAbyssMerchant.route(m), XDB.table("CodexMerchants").routes[str(m)])))
	check("xiyou.drop_same", (range(723, 744) + [840, 844]).all(func(e): return is_same(XDB.rec("Enemies", e), XDB.table("Enemies")[e])))
