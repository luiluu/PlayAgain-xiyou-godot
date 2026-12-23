extends "res://tests/xiyou_tianqi_attack_line.gd"
## T874 救活四件替换普攻的装备：分裂箭改回全体、霸王丸一系和最后的牌变招后仍算普攻、辅助普攻只给一份、旧兵精铸、各开关、西游档。
## 场面和工具同 T863 专项（父类）。

const SEEDS := 40


func _run() -> void:
	XMessageBox.auto = true
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	for f in [_bow, _blades, _cards, _support, _refine, _west2]:
		f.call()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(300)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


## 穿上这把，悟连击
func _wear(wid: int, daofa: Array = ["lianji"]) -> XActor:
	var id: int = _weak()[0]
	var s := _state(id)
	var a: XActor = s.actor(id)
	_dress(s, a, "", daofa)
	if wid > 0:
		seed(874)
		a.equips[0] = XGear.create("weapon", wid, s)
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()
	return a


func _tune(on: bool) -> void:
	XTianqiBase.TUNE_T874 = on
	XTianqiSkills.reload_table()
	_wear(0)


## 按一次普攻，返回 {hits: 命中, foes: 敌人数}
func _swing(a: XActor, sd: int, foes := 3) -> Dictionary:
	var lg := _fight(XState.current, sd, foes)
	var hits := _hits(lg, a, lg.act(a, a.attack_skill(), lg.enemies[0]))
	return {"hits": hits, "foes": lg.alive(lg.enemies).size()}


## 同一把武器按几次，按打出的招分开记：{招号: [段数, 那一次的热手]}
func _forms(a: XActor, n := SEEDS) -> Dictionary:
	var out := {}
	for i in n:
		var lg := _fight(XState.current, 100 + i, 2)
		var logs := lg.act(a, a.attack_skill(), lg.enemies[0])
		var act: Array = logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "action" and is_same(x.get("user"), a))
		if act.is_empty():
			continue
		var id := int(act[0].skill.id)
		var warm := int(B._store(lg).units.get(a, {}).get("warm", 0)) if lg.has_meta(B.META) else 0
		if not out.has(id):
			out[id] = []
		out[id].append([_hits(lg, a, logs, id).size(), warm])
	return out


func _bow() -> void:
	var a := _wear(1123, [])
	var sk := a.attack_skill()
	_check("bow.skill", int(sk.id) == 1278 and int(sk.scope) == 2 and is_equal_approx(L.rate_of(a, sk), 0.8), [sk.id, sk.scope, L.rate_of(a, sk)])
	var r := _swing(a, 7)
	var base: int = XBattleLogic.attack_repeats(a, sk, 1)
	var idx := {}
	for h in r.hits:
		idx[h[0]] = int(idx.get(h[0], 0)) + 1
	_check("bow.hits_all", int(r.foes) >= 3 and idx.size() == int(r.foes) and idx.values().all(func(v): return v == base), [r.foes, idx, base])
	a = _wear(1123)
	_check("bow.lianji", XBattleLogic.attack_repeats(a, sk, 1) == base + 1 and L.plan(null, a, sk, base + 1).tail == [0.8], L.plan(null, a, sk, base + 1))
	_check("bow.card", str(XTianqiSkills.gear_view(a.equips[0]).note).contains("箭落全场"))
	_tune(false)
	a = _wear(1123)
	_check("bow.switch_off", int(a.attack_skill().scope) == 1 and L.rate_of(a, a.attack_skill()) == 1.0 and L.registered(1278), a.attack_skill().scope)
	_tune(true)


func _blades() -> void:
	var a := _wear(1887)
	_check("blade.zhizhen_replace", a.attack_skill_id() == 2802 and a.weapon_unleashes().is_empty(), [a.attack_skill_id(), a.weapon_unleashes()])
	for p in [[1887, 2802, 1.0], [1505, 2802, 0.75], [1508, 2806, 0.75], [1504, 2802, 0.5]]:
		a = _wear(int(p[0]))
		var times := XBattleLogic.attack_repeats(a, a.attack_skill(), 1)
		var f := _forms(a)
		var got: Array = f.get(int(p[1]), [])
		_check("blade.%d.combo" % p[0], times >= 2 and not got.is_empty() and got.all(func(x): return x[0] == 9 * times), [times, got.slice(0, 3), f.keys()])
		_check("blade.%d.rate" % p[0], absf(float(got.size()) / SEEDS - float(p[2])) < 0.25, got.size())
	a = _wear(1505)
	_check("blade.is_attack", a.is_attack(XDB.rec("Skills", 2802)) and not a.is_attack(XDB.rec("Skills", 2806)) and a.is_attack(XDB.rec("Skills", 1)))
	L.FORMS = false
	_check("blade.switch_off", not a.is_attack(XDB.rec("Skills", 2802)) and _forms(a, 10).get(2802, [[9, 0]]).all(func(x): return x[0] == 9))
	L.FORMS = true
	_check("blade.other_weapon", not _wear(9).is_attack(XDB.rec("Skills", 2802)))
	_warmth("blade", 1505, 2802)
	_tune(false)
	a = _wear(1887)
	_check("blade.tune_off", a.attack_skill_id() == 1 and a.weapon_unleashes() == [[2802, 1.0]], a.weapon_unleashes())
	_tune(true)


## 热手：给本人挂上赤铜指虎的固有效果（那几把都是双手／暗器，戴不了指虎，只验证「变招也攒热手」）
func _warmth(tag: String, wid: int, form: int) -> void:
	var a := _wear(wid)
	var g := B.make("zhihu", "seal", XState.current)
	XState.current.register_gear(g)
	a.equips[1] = g
	a.param_mark_dirty()
	a.read_touch()
	var got: Array = _forms(a, 25).get(form, [])
	_check(tag + ".warm", not got.is_empty() and got.all(func(x): return x[1] == 1), got.slice(0, 4))
	L.FORMS = false
	got = _forms(a, 25).get(form, [])
	_check(tag + ".warm_off", not got.is_empty() and got.all(func(x): return x[1] == 0), got.slice(0, 4))
	L.FORMS = true
	a.equips[1] = null


func _cards() -> void:
	var a := _wear(1614)
	var sk := a.attack_skill()
	var times := XBattleLogic.attack_repeats(a, sk, 1)
	var f := _forms(a)
	_check("cards.three_forms", f.has(3651) and f.has(3652) and f.has(3653), f.keys())
	for p in [[3651, 2], [3652, 4], [3653, 5]]:
		_check("cards.%d.combo" % p[0], times >= 2 and f.get(p[0], []).all(func(x): return x[0] == int(p[1]) * times), [times, f.get(p[0], []).slice(0, 3)])
		_check("cards.%d.is_attack" % p[0], a.is_attack(XDB.rec("Skills", int(p[0]))) and is_equal_approx(L.rate_of(a, XDB.rec("Skills", int(p[0]))), 0.5))
	_warmth("cards", 1614, 3652)
	a = _wear(1614)
	L.FORMS = false
	_check("cards.switch_off", not a.is_attack(XDB.rec("Skills", 3652)) and _forms(a).get(3652, []).all(func(x): return x[0] == 4))
	L.FORMS = true
	_check("cards.other_weapon", not _wear(9).is_attack(XDB.rec("Skills", 3652)))


## 辅助普攻：自带、词条、道法怎么加都只给一份
func _support() -> void:
	for p in [[1390, 2250], [1748, 4442]]:
		var a := _wear(int(p[0]))
		XTianqiAffixRoll.set_affixes(a.equips[0], [{"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}])
		a.param_mark_dirty()
		a.read_touch()
		var sk := a.attack_skill()
		_check("support.%d.stacked" % p[0], int(sk.id) == int(p[1]) and a.attack_times_add() >= 1.0, a.attack_times_add())
		_check("support.%d.lianji_text" % p[0], L.lianji_text(a).contains("只给一份"), L.lianji_text(a))
		var run := func(on: bool) -> Array:
			L.ONE_SHARE = on
			var lg := _fight(XState.current, 11, 2)
			var ally: XActor = XState.current.members().filter(func(m): return not is_same(m, a))[0]
			ally.tp = 0.0
			ally.hp = 1.0
			var tcr := ally.sparam(5) if ally.has_method("sparam") else 1.0
			lg.act(a, sk, ally)
			L.ONE_SHARE = true
			return [XBattleLogic.attack_repeats(a, sk, 1), roundi(ally.tp), ally.hp, ally.mhp, tcr]
		var one: Array = run.call(true)
		var old: Array = run.call(false)
		if int(p[0]) == 1390:
			_check("support.1390.one_charge", one[0] == 1 and one[1] > 0 and old[1] >= one[1] * 2, [one, old])
		else:
			_check("support.1748.one_heal", one[0] == 1 and one[2] > 1.0 and old[2] - 1.0 >= (one[2] - 1.0) * 1.9, [one, old])


func _refine() -> void:
	var a := _wear(0)
	var s: XState = XState.current
	s.set_variable(20, 25)
	for wid in [1748, 1390]:
		var it := XGear.create("weapon", wid, s)
		XTianqiAffixRoll.set_affixes(it, [{"key": "combo", "tier": 2, "grade": "normal", "extra": {}}])
		s.gear.append(it)
		var nm := str(it.name)
		var before: float = XTianqiGear.effective_params(XTianqiSkills.gear_view(it))[2]
		_check("refine.%d.candidate" % wid, B.refine_candidates(s).any(func(c): return is_same(c.item, it)))
		s.gain_item(2530, 70 - s.item_count(2530))
		s.gain_item(3411, 5 - s.item_count(3411))
		_check("refine.%d.need_items" % wid, B.refine(s, it).has("error") and s.item_count(2530) == 70 and str(it.name) == nm)
		s.gain_item(3411, 1)
		s.set_variable(20, 20)
		_check("refine.%d.need_floor" % wid, B.refine(s, it).has("error"))
		s.set_variable(20, 25)
		var res := B.refine(s, it)
		var v: Dictionary = XTianqiSkills.gear_view(it)
		_check("refine.%d.done" % wid, res.has("ok") and s.item_count(2530) == 0 and s.item_count(3411) == 0 and str(it.name).contains("精铸·"), [res.get("error"), it.name])
		_check("refine.%d.level" % wid, [it, v].all(func(x): return int(x.meta.req_level) == 75 and int(x.meta.quality) == 8) and str(v.note).contains("等级需求:75"), [it.meta.get("req_level"), v.meta.get("req_level"), v.meta.get("quality")])
		_check("refine.%d.affixes" % wid, str(it.tianqi_affixes[0].key) == "combo" and it.tianqi_affixes.size() == 6, it.tianqi_affixes.size())
		_check("refine.%d.stats_up" % wid, XTianqiGear.effective_params(v)[2] > before * 1.5, [before, XTianqiGear.effective_params(v)[2]])
		_check("refine.%d.keeps_attack" % wid, XBattler.replace_attack_of(v) == {1748: 4442, 1390: 2250}[wid])
		_check("refine.%d.once" % wid, not B.refinable(it))
		var back: Dictionary = JSON.parse_string(JSON.stringify(it))
		_check("refine.%d.save_round" % wid, int(back.meta.req_level) == 75 and int(XTianqiSkills.gear_view(back).meta.quality) == 8)
	_check("refine.menu", XTianqiSecrets.ev54_breaker_menu(s).any(func(o): return o[1] == ["refine"]))
	B.REFINE = false
	_check("refine.switch_off", B.refine_candidates(s).is_empty() and not XTianqiSecrets.ev54_breaker_menu(s).any(func(o): return o[1] == ["refine"]))
	B.REFINE = true
	_check("refine.not_other", not B.refinable(XGear.create("weapon", 9, s)))


## 西游档：四件都照旧
func _west2() -> void:
	var s := XState.new()
	XState.current = s
	s.add_actor(4)
	var a: XActor = s.actor(4)
	a.keep_unequippable = true
	_check("west.bow", int(XDB.rec("Skills", 1278).scope) == 1)
	for p in [[1505, 2802], [1887, 2802], [1614, 3652]]:
		a.equips[0] = XGear.create("weapon", int(p[0]), s)
		a.param_mark_dirty()
		a.read_touch()
		_check("west.%d" % p[0], not a.is_attack(XDB.rec("Skills", int(p[1]))) and not L.is_form(a, int(p[1])))
	_check("west.no_refine", B.refine_candidates(s).is_empty())
