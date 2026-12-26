extends "res://tests/xiyou_tianqi_attack_line.gd"
## T881 普攻等级（卡 P2）专项：各级倍率、全家共用一个等级、秘籍取低、谁不吃、法术普攻、守势、关着不变。台子沿用 T863 专项。

const Lv := preload("res://modes/xiyou/core/tianqi_skill_level.gd")


func _on(on: bool) -> void:
	L.LEVEL = on
	Lv.ENABLED = on


## 把普攻练到几级（11 级以上等装备词条，这里直接写进归并记录）
func _train(a: XActor, lv: int) -> void:
	for id in [1, a.attack_skill_id(), 10229]:
		a.mastery_levels[id] = mini(lv, 10)
	a.mastery_group[1] = [lv, 0]
	if XToji.own(a) or XSukuna.own(a):
		for id in [a.attack_skill_id(), 10229]:
			a.mastery_levels[id] = lv


func _actor(id: int) -> XActor:
	var s := _state(id)
	XState.current = s
	return s.actor(id)


func _run() -> void:
	XMessageBox.auto = true
	XTianqiBalance.data()["combat_rules"]["enemy_hp_pct"] = 100
	_check("default_on", L.LEVEL and Lv.ENABLED, [L.LEVEL, Lv.ENABLED])
	_on(true)
	for f in [_mults, _shared, _low, _aoe, _eats, _poison, _magic, _guard, _off, _cards, _warehouse]:
		f.call()
	_on(false)
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		print("%s:%s -> %s" % ["PASS" if x.passed else "FAIL", x.name, str(x.detail).left(300)])
	print("TEST_RESULT=%s" % JSON.stringify({"total": results.size(), "passed": passed}))
	get_tree().quit(0 if passed == results.size() else 1)


func _mults() -> void:
	var a := _actor(162)
	_dress(XState.current, a, "")
	var sk := a.attack_skill()
	for p in [[0, 1.0], [5, 1.225], [10, 1.45], [11, 1.45 * 1.08], [13, 1.45 * 1.23]]:
		_train(a, p[0])
		var v := XSkillMastery.damage(sk, a, 1000.0)
		_check("mult.162.%d" % p[0], is_equal_approx(v, 1000.0 * float(p[1])), v)
	var other := XDB.rec("Skills", 311)
	_check("mult.skill_not_touched", L.level_rate(other, a) == -1.0)
	for p in [[171, 1.3], [172, 1.25], [70, 1.0], [180, 2.3]]:
		var b := _actor(p[0])
		_dress(XState.current, b, "")
		_train(b, 10)
		var v := XSkillMastery.damage(b.attack_skill(), b, 1000.0)
		_check("mult.%d.full" % p[0], is_equal_approx(v, 1000.0 * float(p[1])), v)


func _shared() -> void:
	var a := _actor(162)
	a.mastery_levels.clear()
	a.mastery_group.clear()
	a.mastery_group[1] = [10, 0]
	for id in [2802, 3930, 7313, 636]:
		_check("shared.%d" % id, L.attack_level(a, {"id": id}) == 10, L.attack_level(a, {"id": id}))


func _low() -> void:
	var a := _actor(162)  # 本人系数 1.45
	for p in [[3930, 1.45 / 3.0], [6170, 1.45 / 3.0], [3649, 1.45 / 1.5], [1278, 1.0], [3651, 1.45 / 1.5], [3652, 1.45 / 1.48], [3653, 1.45 / 1.5]]:
		for q in [[0, 1.0], [10, 1.0], [13, 1.23]]:
			var v := L.level_mult(a, {"id": p[0], "scope": 1}, q[0])
			_check("low.%d.%d" % [p[0], q[0]], is_equal_approx(v, float(p[1]) * float(q[1])), v)
	for id in [2802, 2806]:
		_check("low.%d_as_plain" % id, is_equal_approx(L.level_mult(a, {"id": id, "scope": 1}, 10), 1.45))  # 不和书取低；真放时是随机多目标，见 aoe
	_check("low.lvbu_own_book", is_equal_approx(L.level_mult(_actor(6), {"id": 3521, "scope": 1}, 10), 1.45))
	_check("low.lvbu_other_book", is_equal_approx(L.level_mult(_actor(6), {"id": 3930, "scope": 1}, 10), 1.45 / 3.0))
	_check("low.blood_set_unworn", is_equal_approx(L.level_mult(a, {"id": 995, "scope": 1}, 10), 1.45))


func _aoe() -> void:
	var a := _actor(162)
	_check("aoe.dawn_half", is_equal_approx(L.level_mult(a, {"id": 1, "scope": 2, "_rw_draw_sword": true}, 10), 1.225))
	for sc in [2, 4, 5, 6]:  # 打全体、打几个随机目标：别人的、本人自带的、变招都只吃一半
		for id in [554, 598, 1199, 2802, 2806]:
			_check("aoe.half.%d.%d" % [id, sc], is_equal_approx(L.level_mult(a, {"id": id, "scope": sc}, 10), 1.225) and is_equal_approx(L.level_mult(a, {"id": id, "scope": sc}, 13), 1.0 + (1.45 * 1.23 - 1.0) * 0.5) and L.level_mult(a, {"id": id, "scope": sc}, 0) == 1.0)
	_check("aoe.single_full", [1, 3].all(func(sc): return is_equal_approx(L.level_mult(a, {"id": 10718, "scope": sc}, 10), 1.45)))  # 随机一个目标的算单体
	_check("aoe.book_half", is_equal_approx(L.level_mult(a, {"id": 3930, "scope": 5}, 10), 1.45 / 3.0) and is_equal_approx(L.level_mult(a, {"id": 3930, "scope": 5}, 13), 1.45 / 3.0 * 1.115))
	_check("aoe.dawn_over_book", is_equal_approx(L.level_mult(a, {"id": 3930, "scope": 2, "_rw_draw_sword": true, "_t863_dawn": true}, 10), 1.225))


## 主动普攻吃；强制的、派生的、行动外追加的、普通人的原生反击不吃；战马哥的反击吃
func _eats() -> void:
	var ratio := func(id: int, how: String) -> float:
		var a := _actor(id)
		var s := XState.current
		var v := []
		for lv in [0, 10]:
			_dress(s, a, "")
			_train(a, lv)
			var lg := _fight(s, 91)
			var logs: Array = []
			var sk := _plain(a, false)
			match how:
				"act": logs = lg.act(a, sk, lg.enemies[0])
				"forced": logs = lg.execute(a, sk, lg.enemies[0], true)
				"counter": logs = lg._counter_attack(lg.enemies[0], a, sk)
				"derived":
					B.deriving += 1
					logs = lg.execute(a, sk, lg.enemies[0], false)
					B.deriving -= 1
			var h := _hits(lg, a, logs)
			v.append(float(h[0][1]) if not h.is_empty() else 0.0)
		return v[1] / v[0] if v[0] > 0.0 else -1.0
	for p in [[162, "act", 1.45], [162, "forced", 1.0], [162, "derived", 1.0], [162, "counter", 1.0], [83, "counter", 1.0], [42, "counter", 1.45]]:
		var r: float = ratio.call(p[0], p[1])
		_check("eats.%d.%s" % [p[0], p[1]], absf(r - float(p[2])) < 0.01, r)
	var a := _actor(162)
	_train(a, 10)
	L._relic = true
	_check("eats.relic_no", L.level_rate(a.attack_skill(), a) == 1.0)
	L._relic = false
	_check("eats.estimate_yes", is_equal_approx(L.level_rate(a.attack_skill(), a), 1.45))


## 白晶晶 10720（普攻变出来的）真放一次、真跳一次：叠的骨毒 502 和这一下普攻同一个倍数；强制放的按 0 级；两边开关一起开也一样；关着和 0 级一样；
## 同一层骨毒换成技能 10 级刷新，就不再带普攻的倍数
func _poison() -> void:
	XEnemy.measure_hp_mult = 1.0e6
	var tick := func(lv: int, how := "act", then := 0) -> Array:
		var a := _actor(76)
		var s := XState.current
		s.actor_max_level = 80
		a.change_level_mv(60)  # 35 级起普攻才变成 10720
		_dress(s, a, "")
		_train(a, lv)
		var lg := _fight(s, 91)
		XAlienBattle._logic_ref = weakref(lg)
		var sk := a.attack_skill()
		if int(sk.id) != 10720:
			return [int(sk.id), a.level]
		if how == "forced":
			lg.execute(a, sk, lg.enemies[0], true)
		else:
			lg.act(a, sk, lg.enemies[0])
		for e in lg.enemies:
			if e.state_ids.has(502):
				if then > 0:
					a.mastery_levels[then] = 10
					XImportedBalance.set_acting(a)
					XTianqiSkillPeak.apply_begin(a, XDB.rec("Skills", then))
					e.add_state(502)
					XTianqiSkillPeak.apply_end()
					XImportedBalance.set_acting(null)
				var logs := []
				lg.turn_end_battler(e, logs)
				var hp := logs.filter(func(x): return x is Dictionary and int(x.get("state", 0)) == 502 and float(x.get("hp", 0.0)) != 0.0).map(func(x): return absf(float(x.hp)))
				return [10720, hp[0] if hp.size() == 1 else -1.0, L.level_mult(a, sk, lv)]
		return [10720]
	var zero: Array = tick.call(0)
	_check("poison.ticks", zero.size() == 3 and zero[1] > 100.0, zero)
	if zero.size() == 3 and zero[1] > 0.0:
		for lv in [10, 13]:
			var r: Array = tick.call(lv)
			_check("poison.lv%d" % lv, r.size() == 3 and r[2] > 1.1 and absf(r[1] / zero[1] - r[2]) < 0.01, [r, zero])
		var f: Array = tick.call(13, "forced")
		_check("poison.forced_as_zero", f.size() == 3 and absf(f[1] / zero[1] - 1.0) < 0.01, [f, zero])
		var k: Array = tick.call(13, "act", 3496)
		_check("poison.skill_refresh_clears", k.size() == 3 and absf(k[1] / zero[1] - 1.0) < 0.01, [k, zero])
		XTianqiSkillPeak.ENABLED = true
		var both: Array = tick.call(13)
		_check("poison.with_peak_on", both.size() == 3 and absf(both[1] / zero[1] - both[2]) < 0.01, [both, zero])
		XTianqiSkillPeak.ENABLED = false
		L.LEVEL = false
		var off: Array = tick.call(13)
		L.LEVEL = true
		_check("poison.off_same", off.size() == 3 and absf(off[1] / zero[1] - 1.0) < 0.01, [off, zero])
	XEnemy.measure_hp_mult = 1.0


func _magic() -> void:
	var a := _actor(2)
	var s := XState.current
	_dress(s, a, "")
	a.add_param(2, 3000.0)
	a.add_param(4, -3000.0)
	a.param_mark_dirty()
	_check("magic.atk_high_keeps", a.atk > a.mat and is_same(a.attack_skill(), XDB.rec("Skills", 1)), [a.atk, a.mat])
	a.add_param(2, -3000.0)
	a.add_param(4, 6000.0)
	a.param_mark_dirty()
	var sk := a.attack_skill()
	_check("magic.turned", a.mat > a.atk and sk.has(L.MAG_KEY) and XDamage.item_mode(sk) == "magical" and int(sk.hitType) == 2 and a.is_attack(sk), [a.atk, a.mat])
	var e := L.main_element(a)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		a.attack_skill()
	var cost := (Time.get_ticks_usec() - t0) / 200.0
	t0 = Time.get_ticks_usec()
	for i in 200:
		var _m: bool = a.mat > a.atk
	print("ATTACK_SKILL_US on=%.1f params=%.1f" % [cost, (Time.get_ticks_usec() - t0) / 200.0])
	var want := 2 if e != 2 else 3
	var ids_was: Array = a.skill_ids.duplicate()
	for sid in range(3, 3000).filter(func(i):
			var r := XDB.rec("Skills", i)
			return not r.is_empty() and int(r.get("damage", {}).get("type", 0)) == 1 and int(r.damage.get("elementId", 0)) == want).slice(0, 12):
		a.learn_skill(sid)
	_check("magic.element_follows_skills", L.main_element(a) == want, [e, L.main_element(a)])
	a.skill_ids.assign(ids_was)
	_check("magic.element_back", L.main_element(a) == e, L.main_element(a))
	_check("magic.element", e > 1 and int(sk.damage.elementId) == e and XDamage.action_elements(sk, a) == [XTianqiElements.map_element_id(e, s)], [e, XDamage.action_elements(sk, a)])
	_check("magic.value_is_mat", XDamage.pass_attack(sk, a) == [a.mat, a.mat], XDamage.pass_attack(sk, a))
	_check("magic.record_untouched", not XDB.rec("Skills", 1).has(L.MAG_KEY) and int(XDB.rec("Skills", 1).damage.elementId) == -1)
	# 只扣魔防：把魔防抬高会变少，抬物防不变
	var hit := func(p: int) -> float:
		var lg := _fight(s, 92)
		if p > 0:
			lg.enemies[0].add_param(p, 50000.0)
			lg.enemies[0].param_mark_dirty()
		var plain := XDB.rec("Skills", 1).duplicate(true)
		plain.successRate = 100
		plain.erase("yepSeq")
		var h := _hits(lg, a, lg.act(a, plain, lg.enemies[0]))
		return float(h[0][1]) if not h.is_empty() else 0.0
	var v := [hit.call(0), hit.call(3), hit.call(0), hit.call(3), hit.call(5)]
	_check("magic.hits_mdf", v[2] > 0.0 and v[2] == v[3] and v[4] < v[2] * 0.5, v)
	L.LEVEL = false
	_check("magic.switch_off", is_same(a.attack_skill(), XDB.rec("Skills", 1)))
	L.LEVEL = true
	a.add_param(4, -3000.0)
	a.param_mark_dirty()


func _guard() -> void:
	var a := _actor(162)
	var s := XState.current
	_dress(s, a, "")
	var run := func(lv: int, how: String) -> Array:
		_train(a, lv)
		var lg := _fight(s, 93)
		var base := XTianqiBrand.taken_mult(a, lg.enemies[0])
		if how == "forced":
			lg.execute(a, _plain(a, false), lg.enemies[0], true)
		else:
			lg.act(a, _plain(a, false), lg.enemies[0])
		return [lg, base, XTianqiBrand.taken_mult(a, lg.enemies[0])]
	var r: Array = run.call(13, "act")
	_check("guard.minus10", is_equal_approx(r[2], r[1] - 0.1), [r[1], r[2]])
	var lg: XBattleLogic = r[0]
	lg.act(a, _plain(a, false), lg.enemies[0])
	_check("guard.no_stack", is_equal_approx(XTianqiBrand.taken_mult(a, lg.enemies[0]), r[1] - 0.1))
	B.act_begin(lg, a, XDB.rec("Skills", 2))
	_check("guard.ends_on_next_act", is_equal_approx(XTianqiBrand.taken_mult(a, lg.enemies[0]), r[1]))
	B.main_end(lg)
	B.act_end(lg)
	lg = run.call(13, "act")[0]
	lg.turn += 1
	_check("guard.next_turn_still", is_equal_approx(XTianqiBrand.taken_mult(a, lg.enemies[0]), r[1] - 0.1))
	lg.turn += 1
	_check("guard.two_turns_gone", is_equal_approx(XTianqiBrand.taken_mult(a, lg.enemies[0]), r[1]))
	r = run.call(12, "act")
	_check("guard.level12_none", is_equal_approx(r[2], r[1]))
	r = run.call(13, "forced")
	_check("guard.forced_none", is_equal_approx(r[2], r[1]))


## 开关关着：和临时封顶那一版逐点相同（只开 T869 总开关、只开 LEVEL 都不算开）
func _off() -> void:
	for id in [162, 70, 171, 2]:
		var a := _actor(id)
		_dress(XState.current, a, "")
		_train(a, 10)
		var v := []
		for c in [[false, false], [true, false], [false, true]]:
			L.LEVEL = c[0]
			Lv.ENABLED = c[1]
			var sk := a.attack_skill()
			v.append([XSkillMastery.damage(sk, a, 1000.0), sk.has(L.MAG_KEY), L.level_rate(sk, a)])
		var cap := {162: 1300.0, 70: 1000.0, 171: 1300.0, 2: 1300.0}
		_check("off.%d" % id, v.all(func(x): return is_equal_approx(x[0], cap[id]) and not x[1] and x[2] == -1.0), v)
	_on(true)


func _cards() -> void:
	var s := _state(162)
	XState.current = s
	var it := XGear.create("weapon", 1614, s)
	var note := str(XTianqiSkills.gear_view(it).note)
	_check("cards.last_card", not note.contains("攻击次数+1") and not note.contains("平手牌") and note.count("卡牌大师（") == 1 and note.contains("普攻变为 2 段红牌，有概率打出 4 段黄牌或 5 段蓝牌，均视为普攻）"), note.left(900))
	s.set_variable(20, 25)
	for wid in [1504, 1505, 1508, 1614, 1887]:
		var w := XGear.create("weapon", wid, s)
		s.gear.append(w)
		s.gain_item(2530, 999)
		s.gain_item(3411, 99)
		var old := XTianqiGear.effective_params(XTianqiSkills.gear_view(w))
		var before: float = maxf(old[2], old[4])
		var res := B.refine(s, w)
		var now := XTianqiGear.effective_params(XTianqiSkills.gear_view(w))
		_check("cards.refine.%d" % wid, res.has("ok") and maxf(now[2], now[4]) > before and str(w.name).contains("精铸·"), [res.get("error"), before, now])
	# 精铸后主涨变招吃的那种攻击：红丸全给魔攻，至臻霸王丸全给物攻（它原本是神话，精铸不降品质，物攻比不朽的霸王丸高一档）；没精铸的、关了开关的照原表
	var made := {}
	for wid in [1504, 1505, 1508, 1614, 1887]:
		var w := XGear.create("weapon", wid, s)
		s.register_gear(w)
		var raw := XTianqiGear.effective_params(w).duplicate()
		B.REFINE_MAIN = false
		XTianqiGear.clear_effective_cache()
		_check("main.raw_same.%d" % wid, raw == XTianqiGear.effective_params(w))
		s.gear.append(w)
		s.gain_item(2530, 999)
		s.gain_item(3411, 99)
		_check("main.refine.%d" % wid, B.refine(s, w).has("ok"))
		XTianqiGear.clear_effective_cache()
		var old := XTianqiGear.effective_params(w).duplicate()
		B.REFINE_MAIN = true
		XTianqiGear.clear_effective_cache()
		made[wid] = [old, XTianqiGear.effective_params(w).duplicate()]
	_check("main.hongwan_mat", made[1508][1][4] == made[1508][0][2] and made[1508][1][2] == 0.0, made[1508])
	_check("main.zhizhen_atk", made[1887][1][2] > made[1887][0][2] * 1.9 and made[1887][1][4] == 0.0 and made[1887][0][2] == made[1887][0][4], made[1887])
	_check("main.others_same", [1504, 1505, 1614].all(func(x): return made[x][0] == made[x][1]), made)
	_check("main.rest_same", [1508, 1887].all(func(x): return [0, 1, 3, 5, 6, 7].all(func(i): return made[x][0][i] == made[x][1][i])))
	var price := func(wid): return B.refine_cost(XGear.create("weapon", wid, s)).items.map(func(x): return int(x.count))
	_check("cards.price", price.call(1505) == [70, 6] and price.call(1504) == [70, 6] and price.call(1748) == [70, 6] and price.call(1887) == [70, 6] and price.call(1508) == [70, 6] and price.call(1614) == [35, 3], [1505, 1504, 1748, 1887, 1508, 1614].map(price))
	_check("cards.bow_not_yet", not B.refinable(XGear.create("weapon", 1123, s)))


## 精铸过的旧兵存进星级仓库：西游档列不出、取不出、东西还在；另一个启封档照常取
func _warehouse() -> void:
	var old_dir := XSave.dir_override
	XSave.dir_override = ProjectSettings.globalize_path("user://t881_wh_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(XSave.dir_override)
	XStarWarehouse.path_override = XSave.dir().path_join("star_warehouse.json")
	XStarWarehouse._loaded_path = "<unloaded>"
	XStarWarehouse._gear.clear()
	XStarWarehouse._pending.clear()
	XStarWarehouse._owners.clear()
	var s := _state(162)
	XState.current = s
	s.set_variable(20, 25)
	var list: Array = B.refine_price().weapons
	for wid in list + [1505]:  # 最后一把 1505 不精铸，当对照
		var w := XGear.create("weapon", int(wid), s)
		s.gear.append(w)
		if w != null and XStarWarehouse._gear.size() < list.size():
			s.gain_item(2530, 999 - s.item_count(2530))
			s.gain_item(3411, 99 - s.item_count(3411))
			_check("wh.refine.%d" % wid, not B.is_refined(w) and B.refine(s, w).has("ok") and B.is_refined(w))
			var cost: Array = B.refine_cost(w).items  # 按把定价：扣的就是这一把的价
			_check("wh.cost.%d" % wid, cost.all(func(m): return s.item_count(int(m.id)) == {2530: 999, 3411: 99}[int(m.id)] - int(m.count)), [cost, s.item_count(2530), s.item_count(3411)])
			s.gain_item(2530, 999 - s.item_count(2530))
			s.gain_item(3411, 99 - s.item_count(3411))
		_check("wh.deposit.%d" % wid, XStarWarehouse.deposit_gear(s, w) == "", XStarWarehouse.last_error)
	var n := list.size() + 1
	XStarWarehouse._loaded_path = "<unloaded>"  # 从盘上重读一遍，走 JSON
	var all: Array = XStarWarehouse.gear().duplicate()
	_check("wh.all_in", all.size() == n and all.filter(func(e): return B.is_refined(e)).size() == n - 1, all.size())
	var west := XState.new()
	XState.current = west
	west.add_actor(4)
	var seen := XStarWarehouse.withdrawable_gear()
	_check("wh.west_sees_plain_only", seen.size() == 1 and not B.is_refined(seen[0]), seen.map(func(e): return e.name))
	_check("wh.west_cannot_take", all.filter(func(e): return B.is_refined(e)).all(func(e): return not XStarWarehouse.can_withdraw_gear(west, e) and not XStarWarehouse.withdraw_gear(west, e)))
	_check("wh.west_keeps", XStarWarehouse.gear().size() == n and west.gear.is_empty(), XStarWarehouse.gear().size())
	var other := _state(70)  # 另一个启封档
	XState.current = other
	_check("wh.tianqi_sees_all", XStarWarehouse.withdrawable_gear().size() == n)
	for e in all.filter(func(x): return B.is_refined(x)):
		_check("wh.tianqi_takes.%d" % int(e.base), XStarWarehouse.can_withdraw_gear(other, e) and XStarWarehouse.withdraw_gear(other, e) and str(e.name).contains("精铸·"), [XStarWarehouse.last_error, e.name])
	XStarWarehouse.path_override = ""
	XStarWarehouse._loaded_path = "<unloaded>"
	for f in DirAccess.get_files_at(XSave.dir_override):
		DirAccess.remove_absolute(XSave.dir_override.path_join(f))
	DirAccess.remove_absolute(XSave.dir_override)
	XSave.dir_override = old_dir
