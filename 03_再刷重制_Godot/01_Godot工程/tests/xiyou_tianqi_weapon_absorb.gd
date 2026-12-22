extends Node
## T772 专项：启封随机词条 1～7 条＋每件层上限、全武器词条吸取（XTianqiWeaponAbsorb）、重铸跳过吸取来的条、七印七条与真印成色、熔只收套装件、西游档隔离。

const T := preload("res://modes/xiyou/core/tianqi_affix_table.gd")
const TestEnv = preload("res://tests/xiyou_test_env.gd")
const W := preload("res://modes/xiyou/core/tianqi_weapon_absorb.gd")
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state() -> XState:
	var lineup := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 5)
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 0
	XState.current = s
	s.gold = 100000000
	return s


## 品质 grade、阶 tier、栏位 slot 的模板号；没有＝0
func _find(kind: String, grade: int, tier: int, slot: String) -> int:
	for r in XDB.table("Weapons" if kind == "weapon" else "Armors"):
		if r is Dictionary and str(r.get("name", "")) != "":
			var tpl := XGear.template(kind, int(r.id))
			if not tpl.is_empty() and XQuality.grade(tpl) == grade and (tier == 0 or XTianqiAffixRoll.tier_of(tpl) == tier) \
					and XTianqiAffixRoll.slot_key(tpl) == slot and not XEquipment.is_exclusive(tpl):
				return int(r.id)
	return 0


## 随便哪个品质的防具、饰品（神话四阶不是每个栏位都有）
func _any_armor(slot: String) -> int:
	for g in [6, 5, 4, 3]:
		var id := _find("armor", g, 0, slot)
		if id > 0:
			return id
	return 0


func _e(key: String, tier := 4, grade := "normal", absorbed := false) -> Dictionary:
	var d := {"key": key, "tier": tier, "grade": grade, "extra": {}}
	if absorbed:
		d["absorbed"] = true
	return d


func _put(s: XState, kind: String, id: int, list: Array) -> Dictionary:
	var it := XGear.create(kind, id, s)
	XTianqiAffixRoll.set_affixes(it, list)
	s.register_gear(it)
	s.gear.append(it)
	return it


func _keys(item: Dictionary) -> Array:
	return W.entries(item).map(func(x): return str(x.key))


func _layers(list: Array, layer: String) -> int:
	return list.filter(func(x): return str(T.affix(str(x.key)).layer) == layer).size()


func _run() -> void:
	XMessageBox.auto = true
	seed(20261210)
	TestEnv.isolate("xiyou_tianqi_weapon_absorb")
	_slots()
	_absorb()
	_rollback()
	await _page()
	_reforge()
	_qiyin()
	_save_and_plain()
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL ", x.name, " ", JSON.stringify(x.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 验收 1：七档 × 兵器／防具／饰品 × 四阶 × 五难度 × 各 12 件：条数正好 1～7、层上限、零重复
func _slots() -> void:
	var caps := {"shishi": [2, 0], "chuanshuo": [2, 0], "buxiu": [3, 1], "shenhua": [3, 2]}
	var rng := RandomNumberGenerator.new()
	rng.seed = 772
	var f := func(): return rng.randf()
	var bad := []
	var top := {}
	var seen := {}
	for g in 7:
		var q: String = XTianqiAffixRoll.QUALITY_KEYS[g]
		var cap: Array = caps.get(q, [0, 0])
		for spec in [["weapon", "weapon"], ["armor", "offhand"], ["armor", "body"], ["armor", "ring"], ["armor", "necklace"]]:
			for tier in [1, 2, 3, 4]:
				var id := _find(spec[0], g, tier, spec[1])
				if id == 0:
					continue
				var tpl := XGear.template(spec[0], id)
				seen["%s|%s" % [q, spec[1]]] = true
				for diff in ["xunchang", "jianxian", "jiusi", "lianyu", "zhengdao"]:
					for i in 12:
						var l := XTianqiAffixRoll.roll(tpl, spec[1], diff, f)
						var uniq := {}
						for x in l:
							uniq[x.key] = true
						var sp := _layers(l, "special")
						var lg := _layers(l, "legendary")
						top[q] = [maxi(sp, top.get(q, [0, 0])[0]), maxi(lg, top.get(q, [0, 0])[1])]
						if l.size() != g + 1 or uniq.size() != l.size() or sp > cap[0] or lg > cap[1] or (diff == "xunchang" and lg > 0):
							bad.append([q, spec[1], tier, diff, l.size(), sp, lg])
	_check("slots_1_to_7", bad.is_empty(), bad.slice(0, 5))
	_check("templates_seen", seen.size() >= 28 and seen.has("putong|weapon") and seen.has("shenhua|weapon"), seen.size())
	_check("caps_reached", top.get("shenhua") == [3, 2] and top.get("buxiu") == [3, 1], top)
	# 全掷特效：神话 3 条后往基础退（不往传说爬）；全掷传说：2 条后退特效再退基础
	var wid := _find("weapon", 6, 4, "weapon")
	var tp := XGear.template("weapon", wid)
	var sp_all := XTianqiAffixRoll.roll(tp, "weapon", "jianxian", func(): return 0.9)
	_check("special_overflow_down", [_layers(sp_all, "base"), _layers(sp_all, "special"), _layers(sp_all, "legendary")] == [4, 3, 0], sp_all)
	var lg_all := XTianqiAffixRoll.roll(tp, "weapon", "jianxian", func(): return 0.999)
	_check("legendary_overflow_down", [_layers(lg_all, "base"), _layers(lg_all, "special"), _layers(lg_all, "legendary")] == [2, 3, 2], lg_all)


func _absorb() -> void:
	var s := _state()
	var myth := _find("weapon", 6, 4, "weapon")
	var off := _find("armor", 6, 4, "offhand")
	if off == 0:
		off = _find("armor", 5, 4, "offhand")
	var base := ["atk", "mat", "hit", "mmp", "agi", "luk", "mrg"].filter(func(k): return not T.affix(k).is_empty())
	var b: Array = T.candidates("base", "bingqi")
	var sp: Array = T.candidates("special", "bingqi")
	var lg: Array = T.candidates("legendary", "bingqi")
	_check("pools", b.size() == 7 and sp.size() == 11 and lg.size() == 10, [b.size(), sp.size(), lg.size(), base.size()])
	# ① 品质 → 次数
	var got := []
	for g in 7:
		var id := _find("weapon", g, 0, "weapon")
		got.append(W.cap(XGear.template("weapon", id)) if id > 0 else -1)
	_check("cap_by_quality", got == [0, 0, 0, 0, 1, 2, 3], got)
	var mat := _put(s, "weapon", myth, [_e(sp[0], 4, "perfect"), _e(b[6], 4)])
	for g in 4:
		var low := _put(s, "weapon", _find("weapon", g, 0, "weapon"), [_e(b[0], 1)])
		_check("low_refused_%d" % g, W.absorb(s, low, 0, mat, 1).has("error") and not W.targets(s).any(func(x): return is_same(x, low)))
	_check("armor_target_refused", W.absorb(s, _put(s, "armor", _any_armor("body"), [_e("mhp")]), 0, mat, 1).has("error"))
	# 正常吸取：只换那一条，原样带阶和成色，材料消失，扣钱
	var t := _put(s, "weapon", myth, [_e(b[0]), _e(b[1]), _e(b[2]), _e(b[3]), _e(b[4]), _e(sp[1]), _e(lg[0])])
	t["alien"] = {"affix": "x", "uid": "t772"}
	var frozen := {}
	for k in t:
		if not k in ["tianqi_affixes", "description"]:
			frozen[k] = JSON.stringify(t[k])
	var g0 := s.gold
	var p := W.price_of(s, W.entries(mat)[0])
	var r := W.absorb(s, t, 1, mat, 0)
	_check("absorb_ok", r.has("ok") and W.entries(t)[1] == {"key": sp[0], "tier": 4, "grade": "perfect", "extra": {}, "absorbed": true}, r)
	_check("absorb_cost", s.gold == g0 - p and p > 0 and not XAlienation._has(s.gear, mat), [g0, s.gold, p])
	_check("absorb_only_that", _keys(t) == [b[0], sp[0], b[2], b[3], b[4], sp[1], lg[0]] and W.used(t) == 1, _keys(t))
	var moved := []
	for k in frozen:
		if JSON.stringify(t.get(k)) != frozen[k]:
			moved.append(k)
	_check("fixed_untouched", moved.is_empty() and t.size() == frozen.size() + 2, moved)
	_check("desc_mark", str(t.description).contains("〔吸〕") and str(t.description).count("〔吸〕") == 1, t.description)
	_check("battle_reads", XTianqiAffixBattle.item_affixes(t).any(func(x): return str(x.key) == sp[0]))
	# ② 到上限：3 次以后不能动没换过的条，换过的能覆写
	for i in [2, 3]:
		var m := _put(s, "weapon", myth, [_e([b[5], b[6]][i - 2], 4, "fine")])
		_check("absorb_%d" % i, W.absorb(s, t, i, m, 0).has("ok"))
	_check("used_3", W.used(t) == 3)
	var m2 := _put(s, "weapon", myth, [_e(b[1], 4, "perfect")])
	_check("cap_block", W.absorb(s, t, 0, m2, 0).has("error") and XAlienation._has(s.gear, m2))
	_check("overwrite_ok", W.absorb(s, t, 2, m2, 0).has("ok") and W.used(t) == 3 and str(W.entries(t)[2].key) == b[1])
	# 传说 1、不朽 2
	for row in [[4, 1], [5, 2]]:
		var id := _find("weapon", row[0], 4, "weapon")
		if id == 0:
			id = _find("weapon", row[0], 0, "weapon")
		var tier := XTianqiAffixRoll.tier_of(XGear.template("weapon", id))
		var w := _put(s, "weapon", id, [_e(b[0], 1), _e(b[1], 1), _e(b[2], 1), _e(b[3], 1)])
		var n := 0
		for i in 3:
			if W.absorb(s, w, i, _put(s, "weapon", id, [_e(b[4 + i], tier)]), 0).has("ok"):
				n += 1
		_check("cap_quality_%d" % row[0], n == row[1], n)
		# 越阶：材料的阶比目标高
		if tier < 4:
			_check("tier_block_%d" % row[0], W.error_of(s, w, 0, _put(s, "weapon", myth, [_e(b[6], tier + 1)]), 0) != "")
	# 传说武器不收传说词条
	var l4 := _put(s, "weapon", _find("weapon", 4, 0, "weapon"), [_e(b[0], 1)])
	_check("legend_quality_no_legendary", W.absorb(s, l4, 0, _put(s, "weapon", myth, [_e(lg[0], 1)]), 0).has("error"))
	var t65 := _put(s, "weapon", _find("weapon", 4, 3, "weapon"), [_e(b[0], 3)]) if _find("weapon", 4, 3, "weapon") > 0 else {}
	_check("tier_block", not t65.is_empty() and W.error_of(s, t65, 0, _put(s, "weapon", myth, [_e(b[1], 4)]), 0).contains("阶"), t65.get("name"))
	# ③ 材料限制
	var t2 := _put(s, "weapon", myth, [_e(b[0]), _e(sp[0]), _e(sp[1]), _e(sp[2]), _e(lg[0]), _e(lg[1]), _e(b[1])])
	var bad_mats := {"armor": _put(s, "armor", _any_armor("body"), [_e(b[5])]), "ring": _put(s, "armor", _any_armor("ring"), [_e(b[5])])}
	var lock := _put(s, "weapon", myth, [_e(b[5])])
	lock.name = "[锁定]" + str(lock.name)
	bad_mats["locked"] = lock
	var empty := _put(s, "weapon", myth, [])
	empty["_codexExtraAffix29"] = {"db": "Armors", "id": 1}  # 原版神话／Mod 特效：不在随机词条数组里
	bad_mats["orig_mod"] = empty
	bad_mats["self"] = t2
	var loose := XGear.create("weapon", myth, s)
	XTianqiAffixRoll.set_affixes(loose, [_e(b[5])])
	bad_mats["not_in_bag"] = loose
	var worn := _put(s, "weapon", myth, [_e(b[5])])
	var a: XActor = s.members()[0]
	a.equips[a.equip_slots().find(1)] = worn
	s.gear = s.gear.filter(func(x): return not is_same(x, worn))
	bad_mats["worn"] = worn
	for k in bad_mats:
		var n0 := s.gear.size()
		var g1 := s.gold
		var snap := JSON.stringify(t2)
		_check("mat_" + k, W.absorb(s, t2, 0, bad_mats[k], 0).has("error") and s.gear.size() == n0 and s.gold == g1 and JSON.stringify(t2) == snap)
	if off > 0:
		_check("mat_offhand_ok", W.error_of(s, t2, 0, _put(s, "armor", off, [_e(b[5])]), 0) == "")
	_check("mat_offhand_found", off > 0)
	# 同名、层上限
	var m3 := _put(s, "weapon", myth, [_e(sp[0]), _e(sp[5]), _e(lg[2]), _e(b[0])])
	_check("dup_block", W.error_of(s, t2, 0, m3, 0).contains("同名"))
	_check("special_cap", W.error_of(s, t2, 0, m3, 1).contains("满") and W.error_of(s, t2, 1, m3, 1) == "")
	_check("legendary_cap", W.error_of(s, t2, 0, m3, 2).contains("满") and W.error_of(s, t2, 4, m3, 2) == "")
	_check("same_key_same_slot_ok", W.error_of(s, t2, 0, m3, 3) == "")
	_check("bad_index", W.error_of(s, t2, 9, m3, 0) != "" and W.error_of(s, t2, -1, m3, 0) != "" and W.error_of(s, t2, 0, m3, 9) != "")
	# 身上的武器能当目标
	var m4 := _put(s, "weapon", myth, [_e(sp[3])])
	_check("worn_target", W.targets(s).any(func(x): return is_same(x, worn)) and W.absorb(s, worn, 0, m4, 0).has("ok") and str(W.entries(worn)[0].key) == sp[3])


## ⑤ 失败不吞材料和精魂
func _rollback() -> void:
	var s := _state()
	var myth := _find("weapon", 6, 4, "weapon")
	var t := _put(s, "weapon", myth, [_e("atk")])
	var m := _put(s, "weapon", myth, [_e("atk", 4, "perfect")])
	s.gold = W.price_of(s, W.entries(m)[0]) - 1
	var g := s.gold
	var r := W.absorb(s, t, 0, m, 0)
	_check("poor_rollback", str(r.get("error", "")).contains("不足") and s.gold == g and XAlienation._has(s.gear, m) and str(W.entries(t)[0].grade) == "normal", r)
	W.ENABLED = false
	s.gold = 100000000
	_check("off", W.absorb(s, t, 0, m, 0).has("error") and XAlienation._has(s.gear, m))
	W.ENABLED = true


func _page() -> void:
	var s := _state()
	var myth := _find("weapon", 6, 4, "weapon")
	var t := _put(s, "weapon", myth, [_e("atk"), _e("agi", 4, "normal", true)])
	var m := _put(s, "weapon", myth, [_e("luk", 4, "perfect")])
	XAlienWorkshop.selected = ""
	var page := XAlienWorkshop.new()
	add_child(page)
	await get_tree().process_frame
	page.set_value("absorb", str(t.instanceId))
	await get_tree().process_frame
	var price := W.price_of(s, W.entries(m)[0])
	_check("page_slot", page.click("换掉第1条"))
	page.set_value("absorb_mat", str(m.instanceId))
	await get_tree().process_frame
	var label := "吸取第1条（%d%s）" % [price, str(XDB.system().get("currencyUnit", "精魂"))]
	_check("page_ask", page.click(label) and XAlienation._has(s.gear, m) and not page.confirming_tq.is_empty(), XAlienWorkshop.flatten(page.tree).map(func(x): return str(x.get("text", ""))))
	_check("page_cancel", page.click("取消") and XAlienation._has(s.gear, m) and page.confirming_tq.is_empty())
	page.click(label)
	_check("page_do", page.click("确认吸取") and not XAlienation._has(s.gear, m) and str(W.entries(t)[0].key) == "luk")
	# 重铸吸取来的条：先问，确认了才洗
	page.set_value("reforge", str(t.instanceId))
	await get_tree().process_frame
	var rl := "重铸第2条（%d%s）" % [XTianqiReforge.price_of(s, t, 1), str(XDB.system().get("currencyUnit", "精魂"))]
	_check("page_reforge_ask", page.click(rl) and str(W.entries(t)[1].key) == "agi" and not page.confirming_tq.is_empty())
	_check("page_reforge_do", page.click("确认重铸") and not W.entries(t)[1].has("absorbed") and W.used(t) == 1, W.entries(t))
	page.queue_free()
	await get_tree().process_frame


func _reforge() -> void:
	var s := _state()
	var myth := _find("weapon", 6, 4, "weapon")
	var t := _put(s, "weapon", myth, [_e("atk"), _e("agi", 4, "perfect", true), _e("luk")])
	var g := s.gold
	_check("reforge_skip", XTianqiReforge.reforge(s, t, 1).has("error") and s.gold == g and W.used(t) == 1)
	var lp := XTianqiMoney.lock_price(s, t, 0)
	var r := XTianqiReforge.reforge_locked(s, t, 0)
	_check("lock_skips_absorbed", r.has("ok") and W.entries(t)[1] == _e("agi", 4, "perfect", true) and str(W.entries(t)[0].key) == "atk" and s.gold == g - lp, W.entries(t))
	var one := _put(s, "weapon", myth, [_e("atk"), _e("agi", 4, "perfect", true)])
	g = s.gold
	_check("lock_nothing", XTianqiReforge.reforge_locked(s, one, 0).has("error") and s.gold == g)
	_check("redo", XTianqiReforge.reforge(s, t, 1, Callable(), true).has("ok") and W.used(t) == 0)


func _qiyin() -> void:
	var s := _state()
	# 真印成色：前 3 必极、后 4 保底上品、极 6%
	var rng := XRandomStream.create("0123456789abcdef", "qiyin")
	var ok := true
	var ji := 0
	for i in 2000:
		var g := XTianqiQiyinDrop._roll_grades(true, rng)
		ok = ok and g.size() == 7 and g.slice(0, 3) == ["ji", "ji", "ji"] and g.slice(3).all(func(x): return x in ["ji", "shangpin"])
		ji += g.slice(3).count("ji")
	_check("true_grades", ok and ji > 8000 * 0.05 and ji < 8000 * 0.07, ji)
	_check("plain_grades", XTianqiQiyinDrop._roll_grades(false, rng).size() == 7)
	var bad := []
	for seal in XTianqiQiyinDrop.seals():
		for d in [{"kind": "set", "seal": seal, "part": "head"}, {"kind": "weapon", "seal": seal, "wtype": str(XTianqiQiyinDrop.weapon_classes(seal)[0])}]:
			for ts in [false, true]:
				for diff in ["xunchang", "zhengdao"]:
					d.true_seal = ts
					d.grades = XTianqiQiyinDrop._roll_grades(ts, rng)
					var it := XTianqiQiyinEquip.make(d, diff, rng)
					var l := W.entries(it)
					var u := {}
					for x in l:
						u[x.key] = 1
					if l.size() != 7 or u.size() != 7 or _layers(l, "special") > 3 or _layers(l, "legendary") > 2:
						bad.append([seal, d.kind, l.size()])
	_check("qiyin_seven", bad.is_empty(), bad)
	# 熔：武器不收、套装件照收
	var wd := {"kind": "weapon", "seal": "hong", "wtype": "剑", "true_seal": false}
	_check("melt_weapon_refused", not bool(XTianqiQiyinDrop.melt_check(wd, wd, 99).ok))
	var sd := {"kind": "set", "seal": "hong", "part": "head", "true_seal": false}
	_check("melt_set_ok", bool(XTianqiQiyinDrop.melt_check(sd, sd, 99).ok))
	# 七印武器当吸取目标：印记、独有不变，只换一条；带着材料的阶
	wd.grades = XTianqiQiyinDrop._roll_grades(true, rng)
	wd.true_seal = true
	var q := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(wd, "jianxian", rng))
	W.entries(q)[0] = {"key": "atk", "grade": "perfect", "extra": {}}
	for i in range(1, 7):
		if str(W.entries(q)[i].key) in ["atk", "luk"]:
			W.entries(q)[i].key = "mmp" if not _keys(q).has("mmp") else "hit"
	var mark: Dictionary = q.qiyin.duplicate(true)
	mark.erase("affixes")
	var m := _put(s, "weapon", _find("weapon", 5, 3, "weapon"), [_e("luk", 3, "fine")])
	var r := W.absorb(s, q, 0, m, 0)
	var after: Dictionary = q.qiyin.duplicate(true)
	after.erase("affixes")
	_check("qiyin_absorb", r.has("ok") and W.entries(q)[0] == _e("luk", 3, "fine", true) and after == mark, r)
	_check("qiyin_desc", str(q.description).contains("〔吸〕" + XTianqiAffixText.line("luk", 3, "fine")) and str(q.description).contains("流派印记"), q.description)
	_check("qiyin_battle_tier", XTianqiAffixBattle.item_affixes(q)[0].tier == 3)
	_check("qiyin_no_second_key", not q.has("tianqi_affixes") and not q.has("_codexAbsorbed29"))
	s.gear = [q]
	# T772 返修：吸取过的七印武器能进重铸，只开放被吸取那一槽；原生槽、印记、其余词条不动
	_check("qiyin_reforge_target", XTianqiReforge.targets(s) == [q], XTianqiReforge.targets(s).size())
	_check("qiyin_reforge_native_refused", XTianqiReforge.reforge(s, q, 1).has("error") and not XTianqiReforge.slot_open(q, 1) and XTianqiReforge.slot_open(q, 0))
	_check("qiyin_reforge_ask", str(XTianqiReforge.reforge(s, q, 0).get("error", "")).contains("吸取") and W.used(q) == 1)
	_check("qiyin_no_lock", not XTianqiReforge.can_lock(s, q) and XTianqiReforge.washable(q, 0).is_empty())
	var before: Array = W.entries(q).duplicate(true)
	var gold0 := int(s.gold)
	var price := XTianqiReforge.price_of(s, q, 0)
	var rr := XTianqiReforge.reforge(s, q, 0, Callable(), true)
	var now := W.entries(q)
	var rest_same := true
	for i in range(1, 7):
		rest_same = rest_same and now[i] == before[i]
	var mark2: Dictionary = q.qiyin.duplicate(true)
	mark2.erase("affixes")
	_check("qiyin_reforge_ok", rr.has("ok") and price > 0 and int(s.gold) == gold0 - price and W.used(q) == 0 and not bool(now[0].get("absorbed", false)) and rest_same and mark2 == mark \
		and not str(q.description).contains("〔吸〕") and not q.has("tianqi_affixes") and not _keys(q).slice(1).has(str(now[0].key)), [rr, price])  # 重抽可能回到同键（choices 只排除别的条），不断言 != luk
	# T772 返修R2：真印前 3 槽被吸取后重铸必为极；第 4～7 槽照常掷（低随机数掷成普通）
	var low := func(): return 0.99
	var keep_ji := true
	var bad_r := []
	var tested := 0
	var saved: Array = W.entries(q).duplicate(true)
	for n in 30:
		var r3 := RandomNumberGenerator.new()
		r3.seed = 7720 + n
		var rg := func(): return r3.randf()
		for sl in [0, 1, 2]:
			if XTianqiReforge.choices(q, sl).is_empty():
				continue  # 这一槽的层已无别的候选（特效／传说层窄），重铸本来就不可用
			tested += 1
			W.entries(q)[sl]["absorbed"] = true
			s.gold = 1 << 30
			var rs := XTianqiReforge.reforge(s, q, sl, rg, true)
			var good: bool = rs.has("ok") and str(W.entries(q)[sl].grade) == "perfect"
			keep_ji = keep_ji and good
			if not good:
				bad_r.append([n, sl, rs])
	_check("qiyin_reforge_front3_ji", keep_ji and tested >= 30, bad_r.slice(0, 3))
	W.entries(q)[3]["absorbed"] = true
	s.gold = 1 << 30
	_check("qiyin_reforge_back_normal", XTianqiReforge.reforge(s, q, 3, low, true).has("ok") and str(W.entries(q)[3].grade) == "normal", W.entries(q)[3])
	for i in saved.size():
		W.entries(q)[i] = saved[i]
	s.gold = gold0 - price
	_check("qiyin_reforge_released", W.cap(q) > 0 and W.slot_error(q, 3) == "", W.slot_error(q, 3))
	_check("qiyin_not_reforge_after", XTianqiReforge.targets(s).is_empty())
	_melt_cap(s)


## 祭坛熔炼换入不得超过每件特效／传说层上限（T772 返修：主件 3／2／2 换入第三条传说必须拒，菜单和结算都拒）
func _melt_cap(s: XState) -> void:
	var leg: Array = T.affixes("legendary").map(func(a): return str(a.key))
	var spe: Array = T.affixes("special").map(func(a): return str(a.key))
	var bas: Array = T.affixes("base").map(func(a): return str(a.key))
	var rng := XRandomStream.create("0123456789abcdef", "qiyin")
	var d := {"kind": "set", "seal": "hong", "part": "head", "true_seal": false, "grades": ["putong", "putong", "putong"]}
	var main := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(d, "jianxian", rng))
	var sub := XTianqiQiyinEquip.give(s, XTianqiQiyinEquip.make(d, "jianxian", rng))
	var mm := XTianqiQiyinEffects.mark_of(main)
	var sm := XTianqiQiyinEffects.mark_of(sub)
	var g := func(k: String) -> Dictionary: return {"key": k, "grade": "normal", "extra": {}}
	mm.affixes = [g.call(bas[0]), g.call(bas[1]), g.call(spe[0]), g.call(spe[1]), g.call(spe[2]), g.call(leg[0]), g.call(leg[1])]
	sm.affixes = [g.call(leg[2]), g.call(spe[3]), g.call(bas[2])]
	XTianqiQiyinEquip.describe(main)
	var gear0: int = s.gear.size()
	XTianqiQiyin.progress(s).shards = 50
	# 换第 0 条（基础）：第三条传说、第四条特效都超上限；同层的基础可换
	_check("melt_cap_menu_leg", not XTianqiQiyinEquip.melt_choices(main, sub, 0).has(0), XTianqiQiyinEquip.melt_choices(main, sub, 0))
	_check("melt_cap_menu_special", not XTianqiQiyinEquip.melt_choices(main, sub, 0).has(1))
	_check("melt_cap_menu_base_ok", XTianqiQiyinEquip.melt_choices(main, sub, 0).has(2))
	_check("melt_cap_menu_same_layer_ok", XTianqiQiyinEquip.melt_choices(main, sub, 5).has(0) and XTianqiQiyinEquip.melt_choices(main, sub, 2).has(1), XTianqiQiyinEquip.melt_choices(main, sub, 5))
	var keep: Array = mm.affixes.duplicate(true)
	var r := XTianqiQiyinEquip.melt(s, main, sub, 0, 0)
	_check("melt_cap_refused", str(r.reason) == "bad_affix" and not bool(r.ok) and mm.affixes == keep and s.gear.size() == gear0 and s.gear.any(func(e): return is_same(e, sub)) and XTianqiQiyin.shards(s) == 50, r)
	var r2 := XTianqiQiyinEquip.melt(s, main, sub, 1, 1)
	_check("melt_cap_refused_special", str(r2.reason) == "bad_affix" and mm.affixes == keep and XTianqiQiyin.shards(s) == 50, r2)


## 存读档：absorbed 留着；西游档：没有吸取、没有天启词条、不多字段
func _save_and_plain() -> void:
	var s := _state()
	var myth := _find("weapon", 6, 4, "weapon")
	var t := _put(s, "weapon", myth, [_e("atk")])
	W.absorb(s, t, 0, _put(s, "weapon", myth, [_e("luk", 4, "perfect")]), 0)
	var d = JSON.parse_string(JSON.stringify(s.to_dict()))
	var b := XState.from_dict(d)
	var back := b.gear.filter(func(x): return str(x.get("instanceId", "")) == str(t.instanceId))
	_check("save_keeps", back.size() == 1 and W.used(back[0]) == 1 and str(back[0].description).contains("〔吸〕") and not back[0].has("_codexAbsorbed29"), back.size())
	var plain := XState.new_game(3, 1, [8, 9, 10])
	XState.current = plain
	var w := XGear.create("weapon", myth, plain)
	plain.register_gear(w)
	plain.gear.append(w)
	_check("plain_none", not W.on(plain) and not w.has("tianqi_affixes") and W.targets(plain).is_empty() and W.absorb(plain, w, 0, w, 0).has("error"))
	XState.current = s
