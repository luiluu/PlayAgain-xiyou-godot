extends Node
## T870（D502，Kyo 12-23）：副属性折算专项。
## 1. 折算表：pct 由 panel 重算得出；只有这一处写数
## 2. 公式：敏捷、幸运、对半双攻、六维混算按表折算；纯物攻、纯魔攻、权重不等的物魔混算不变
## 3. 堆敏捷、堆幸运、堆双攻里低的那项，伤害都照涨，而且同样涨 1% 时敏捷和物攻值得差不多
## 4. 防御通过率拿主属性，不再被敏捷、幸运拉低；单段上限、预算仍按卡面权重
## 5. 开关关掉：公式、通过率、系数、卡面、持续伤害逐项回到旧口径
## 6. 敌人出手（心魔复制）不折；西游档零改动

var results: Array = []
const ST := ["mhp", "mmp", "atk", "def", "mat", "mdf", "agi", "luk"]
## 技能号: 说明
const CASES := {9973: "物攻敏捷", 4940: "魔攻幸运", 10539: "双攻", 5850: "六维", 3496: "三样", 2195: "二比一"}
const PLAIN := [6913, 10008, 10174]  # 纯物攻、纯魔攻、物魔权重不等

const P := preload("res://tests/virtual_player/t445_book_probe.gd")


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _state(tianqi: bool) -> XState:
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "lianyu", [150, 148, 87])
		XTianqi.take_pending()
	else:
		s = XState.new_game_blank()
		s.difficulty = 3
	XState.current = s
	for id in [150, 148, 87]:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		s.actor(id).change_level(81)
	s.map_id = 4
	return s


## 按给定倍数表手算 Σ 权重×倍数×属性
func _sum(a, stats: Dictionary, mult: Dictionary) -> float:
	var v := 0.0
	for k in stats:
		v += float(stats[k]) * float(mult.get(k, 1.0)) * float(a.param(ST.find(k)))
	return v


func _f(a, b, id: int) -> float:
	return XTianqiSkills.formula(a, b, XDB.rec("Skills", id))


func _sw(on: bool) -> void:
	XTianqiBase.STAT_FOLD = on
	XTianqiSkills.reload_table()


func _snap() -> Dictionary:
	var out := {}
	for k in XTianqiSkills.data().get("skills", {}):
		out[str(k)] = JSON.stringify(XTianqiSkills.spec(int(k)))
	return out


## 祈求者连放牌：同种子开着、关着各放一次，逐招比「连放出来的伤害」；手动放同一招要一样
func _cast_events(snap: Dictionary, id: int, on: bool, sd: int) -> Dictionary:
	XTianqiBase.TUNE_T870F = on
	XTianqiSkills.reload_table()
	var s := XState.from_dict(snap.duplicate(true))
	XState._become_current(s)
	seed(sd)
	XEnemy.measure_hp_mult = 1e6  # 起手一击就打倒了，连放的招量不到
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create(XRandomStream.hex64(sd)))
	var e = lg.alive(lg.enemies)[0]
	lg.enemies = [e]
	e.param_mark_dirty()
	e.hp = e.mhp
	XStateEffects.clear_queues()
	var own := []
	P._hits_skill(lg.execute(s.actor(149), XDB.rec("Skills", id), e, true), e, own)
	var ev := []
	if XBattleCommonEvent.direct_reserved(lg) in [1681, 1682, 1683, 1684]:
		P._hits_skill(lg.run_events(), e, ev)
	XStateEffects.clear_queues()
	lg.end_battle()
	XEnemy.measure_hp_mult = 1.0
	return {"own": own, "ev": ev}


func _force_cut_checks() -> void:
	XTianqi.start_new_game(3, "lianyu", [149, 148, 87])
	XTianqi.take_pending()
	var s := XState.current
	XTianqi._joining = true
	s.add_actor(149)
	XTianqi._joining = false
	s.actor(149).change_level(81)
	s.actor(149).recover_all()
	var snap: Dictionary = s.to_dict().duplicate(true)
	var sums := {}
	for row in [[9964, 60], [9967, 28], [9965, 100], [9966, 100]]:
		var ok := true
		var n := 0
		var lens := {}
		for sd in range(1, 13):
			var x := _cast_events(snap, row[0], true, sd)
			var y := _cast_events(snap, row[0], false, sd)
			ok = ok and x.own == y.own and x.ev.size() == y.ev.size()
			for i in mini(x.ev.size(), y.ev.size()):
				ok = ok and x.ev[i][0] == y.ev[i][0] and absf(x.ev[i][1] - y.ev[i][1] * row[1] / 100.0) <= 1.0 + y.ev[i][1] * 0.001
				n += 1
			lens[x.ev.size()] = x.ev.reduce(func(p, q): return p + q[1], 0.0)
		sums[row[0]] = lens
		_check("cut_%d" % row[0], ok and n >= 24, [n, lens])
	print("T870_CUT|", JSON.stringify(sums))
	var ks: Array = sums[9967].keys()
	ks.sort()
	_check("cut_piano_grows", ks.size() >= 3 and range(1, ks.size()).all(func(i): return sums[9967][ks[i]] > sums[9967][ks[i - 1]]), sums[9967])
	for id in [9954, 9956, 9959, 9960, 9963]:
		_check("cut_manual_%d" % id, not _cast_events(snap, id, true, 5).own.is_empty() and _cast_events(snap, id, true, 5).own == _cast_events(snap, id, false, 5).own)
	# 1223c：连放中途暴击追加（状态脚本排的强制行动，走 take_forces）不打折，只有公共事件 339 排的打折
	var mid := func(from_event: bool, on: bool) -> float:
		XTianqiBase.TUNE_T870F = on
		XTianqiSkills.reload_table()
		var s2 := XState.from_dict(snap.duplicate(true))
		XState._become_current(s2)
		seed(5)
		XEnemy.measure_hp_mult = 1e6
		var lg := XBattleLogic.new()
		lg.setup(2, s2, XBattleRandom.create(XRandomStream.hex64(5)))
		var e = lg.alive(lg.enemies)[0]
		lg.enemies = [e]
		e.param_mark_dirty()
		e.hp = e.mhp
		XStateEffects.clear_queues()
		lg.execute(s2.actor(149), XDB.rec("Skills", 9967), e, true)
		lg._runner = XBattleCommonEvent.take(lg)
		if lg._runner == null or int(lg._runner.get_meta("common_event", 0)) != 1683:
			return -1.0
		var hits := []
		P._hits_skill(lg._force_action([1, 149, 9960, -1], null, from_event), e, hits)
		XStateEffects.clear_queues()
		lg.end_battle()
		XEnemy.measure_hp_mult = 1.0
		return hits.reduce(func(p, q): return p + q[1], 0.0)
	var full: float = mid.call(true, false)
	var crit_add: float = mid.call(false, true)
	var by_event: float = mid.call(true, true)
	_check("cut_only_event_339", full > 1000.0 and crit_add == full and absf(by_event / full - 0.28) < 0.002, [full, crit_add, by_event])
	_check("cut_cleared", XTianqiSkills._force_cut.is_empty())
	XTianqiBase.TUNE_T870F = true
	XTianqiSkills.reload_table()
	_check("cut_card", str(XDB.rec("Skills", 9967).note).contains("28%") and str(XDB.rec("Skills", 9964).note).contains("60%"))


func _west_rows(ids: Array, a: XActor, e) -> Array:
	return ids.map(func(id):
		var rec: Dictionary = XDB.rec("Skills", id)
		var r: Dictionary = XDamage.calculate(rec, a, e, {"critical": false, "variance": false})
		return [JSON.stringify(rec), XDamage.pass_attack(rec, a), JSON.stringify(r), 1.0 if r.get("available", true) and float(r.get("value", 0)) > 0.0 else 0.0])


func _run() -> void:
	XTianqiResist.ON = false  # T889：这条专项钉的是旧公式那一套（回退开关关着时要逐点一样）；新公式见 xiyou_t889_resist
	XMessageBox.auto = true
	seed(870)
	var s := _state(true)
	var a: XActor = s.actor(150)
	var e := XEnemy.new().setup(1, 3, 100.0)
	_check("setup", XTianqiBase.STAT_FOLD and XTianqiBase.fold_on(a) and XTianqiSkills.cards_on())
	# 1. 表
	var t: Dictionary = XTianqiBase.line_data().get("stat_fold", {})
	var p: Dictionary = t.get("panel", {})
	var want := {"agi": roundi(10.0 * p.main / p.agi) * 10, "luk": roundi(10.0 * p.main / p.luk) * 10, "pair": roundi(20.0 * p.main / (p.main + p.off)) * 10}
	_check("table_pct_from_panel", want.keys().all(func(k): return int(t.pct[k]) == want[k]) and t.pct.size() == 3, [t.pct, want])
	var r := {"agi": XTianqiBase.fold_rate("agi"), "luk": XTianqiBase.fold_rate("luk")}
	var pr := XTianqiBase.fold_rate("pair")
	# 2. 公式：开着÷关着＝手算之比（条件倍率、等级、上限两边一样，比值里消掉）；系数用关着的规格，排除 tune.T870
	for id in CASES:
		var st: Dictionary = XTianqiSkills.spec(id).damage.stats
		var m := r.duplicate()
		if st.has("atk") and st.has("mat"):
			m["atk"] = pr
			m["mat"] = pr
		var c_on := float(XTianqiSkills.spec(id).damage.coef)
		var on := _f(a, e, id)
		var expect := _sum(a, st, m) * c_on
		var pass_on := XDamage.pass_attack(XDB.rec("Skills", id), a)
		_sw(false)
		var st0: Dictionary = XTianqiSkills.spec(id).damage.stats
		var old := _sum(a, st0, {}) * float(XTianqiSkills.spec(id).damage.coef)
		var off := _f(a, e, id)
		var pass_off := XDamage.pass_attack(XDB.rec("Skills", id), a)
		var a_val := XDamage.main_stat_value(XTianqiSkills.spec(id).damage, a, "A")
		_sw(true)
		_check("formula_%d" % id, off > 0.0 and is_equal_approx(on / off, expect / old) and on > off, [CASES[id], on, off, expect / old])
		var top := maxf(a.atk, a.mat) if st.has("atk") and st.has("mat") else (a.mat if st.has("mat") else a.atk)
		_check("pass_%d" % id, pass_on == [top, top] and pass_off == [a_val, a_val], [pass_on, pass_off, top, a_val])
	for id in PLAIN:
		var on2 := _f(a, e, id)
		_sw(false)
		var off2 := _f(a, e, id)
		_sw(true)
		_check("plain_%d" % id, on2 > 0.0 and is_equal_approx(on2, off2), [on2, off2])
	# 3. 堆属性照涨。直接改权重后的和，不碰角色本体：用一份只加某项的假人
	for row in [[9973, 6], [4940, 7], [10539, 2], [10539, 4], [5850, 6], [5850, 7]]:
		var v0 := _f(a, e, row[0])
		a.add_param(row[1], 1000)
		var v1 := _f(a, e, row[0])
		a.add_param(row[1], -1000)
		_check("grow_%d_%s" % [row[0], ST[row[1]]], v1 > v0 and is_equal_approx(_f(a, e, row[0]), v0), [v0, v1])
	_check("one_pct_agi_like_atk", absf(r.agi * p.agi / p.main - 1.0) < 0.05 and absf(r.luk * p.luk / p.main - 1.0) < 0.05)
	# 3b. 「几项取高」：疾风丸 1232 物攻、敏捷取高，敏捷先折再比；伤害和通过率都跟着敏捷涨
	var d32: Dictionary = XTianqiSkills.spec(1232).damage
	var it32: Dictionary = XDB.rec("Skills", 1232)
	var m0 := [_f(a, e, 1232), XDamage.pass_attack(it32, a)[0]]
	var agi0 := float(a.param(6))
	a.add_param(6, 20000)
	a.param_refresh()
	var m1 := [_f(a, e, 1232), XDamage.pass_attack(it32, a)[0]]
	_check("max_of_agi", m1[0] > m0[0] and is_equal_approx(m1[1], float(a.param(6)) * r.agi) and is_equal_approx(m1[0] / m0[0], m1[1] / m0[1]), [m0, m1, d32])
	_sw(false)
	_check("max_of_off", is_equal_approx(XDamage.pass_attack(XDB.rec("Skills", 1232), a)[0], maxf(a.atk, float(a.param(6)))))
	_sw(true)
	a.add_param(6, -20000)
	a.param_refresh()
	_check("max_of_back", is_equal_approx(float(a.param(6)), agi0) and is_equal_approx(_f(a, e, 1232), m0[0]))
	_check("max_of_card", str(XDB.rec("Skills", 1232).note).contains("物攻、行动速度×2.4取高×1") and not str(XDB.rec("Skills", 1232).note).contains("折算："), str(XDB.rec("Skills", 1232).note).right(300))
	_check("max_of_plain", not str(XDB.rec("Skills", 1177).note).contains("折算："))
	_check("bone_note", str(XDB.rec("States", 502).note).contains("幸运×165%的伤害（上限 3 层）") and not str(XDB.rec("States", 502).note).contains("先乘"), XDB.rec("States", 502).note)
	_check("dot_atk_note", not str(XDB.rec("States", 106).note).contains("先乘"))
	# 4. 单段上限、预算仍按卡面权重
	var d73: Dictionary = XTianqiSkills.spec(9973).damage
	_check("hit_weight_card", is_equal_approx(XTianqiSkills.hit_weight(d73), float(d73.stats.atk) + float(d73.stats.agi)), d73)
	# 卡面（T892：折算倍数直接乘进伤害行，不挂单独折算行）
	for row in [[9973, "物理攻击×36%＋行动速度×86.4%"], [4940, "魔法攻击×2＋幸运×6.6"], [10539, "物理攻击、魔法攻击各×120%"]]:
		var ntxt := str(XDB.rec("Skills", row[0]).note)
		_check("card_%d" % row[0], ntxt.contains(row[1]) and not ntxt.contains("折算："), ntxt.right(260))
	_check("card_plain_none", not str(XDB.rec("Skills", 6913).note).contains("折算："))
	_check("card_book_none", XTianqiGeneralBooks.on() and str(XDB.rec("Skills", 6227).note).contains("幸运") and not str(XDB.rec("Skills", 6227).note).contains("折算："), str(XDB.rec("Skills", 6227).note).right(300))  # 通用书公式不折算，卡面不许写
	# 骨毒
	var dot := {"stat": "luk", "per": 0.5, "state": 502}
	var dv := XTianqiSkills.dot_value(a, e, dot)
	# 5. 开关：只有 tune.T870 列的招变系数
	var on_s := _snap()
	_sw(false)
	_check("dot_ratio", is_equal_approx(dv / XTianqiSkills.dot_value(a, e, dot), r.luk), dv)
	_check("card_off", not str(XDB.rec("Skills", 9973).note).contains("折算："))
	_check("bone_note_off", not str(XDB.rec("States", 502).note).contains("先乘"))
	var off_s := _snap()
	var diff := []
	for k in on_s:
		if on_s[k] != off_s.get(k):
			diff.append(k)
	_sw(true)
	var tuned: Array = XTianqiSkills.data().tune.T870.skills.keys() + XTianqiSkills.data().tune.T870F.skills.keys()
	diff.sort()
	tuned.sort()
	_check("tune_only_listed", diff == tuned, [diff, tuned])
	# 6. 敌人、西游档
	_check("enemy_not_folded", not XTianqiBase.fold_on(e) and not XTianqiBase.fold_on(null))
	var w := _state(false)
	var wa: XActor = w.actor(150)
	var rec_on: Dictionary = XDB.rec("Skills", 9973)
	var west_on := [XTianqiBase.fold_on(wa), JSON.stringify(rec_on), XDamage.pass_attack(rec_on, wa), JSON.stringify(XDamage.calculate(rec_on, wa, e, {"critical": false, "variance": false}))]
	_sw(false)
	var rec_off: Dictionary = XDB.rec("Skills", 9973)
	var west_off := [XTianqiBase.fold_on(wa), JSON.stringify(rec_off), XDamage.pass_attack(rec_off, wa), JSON.stringify(XDamage.calculate(rec_off, wa, e, {"critical": false, "variance": false}))]
	_sw(true)
	_check("west_same", not XTianqi.active(w) and west_on == west_off and west_on[0] == false and not west_on[1].contains("折算："), [west_on[2], west_off[2]])
	# 西游档全扫：吃敏捷、幸运、双攻的招和 tune.T870 压过系数的招，逐招比技能记录、通过率、伤害
	var ids := []
	for k in XTianqiSkills.data().get("skills", {}):
		var dm = XTianqiSkills.data().skills[k].get("damage")
		var sts: Dictionary = dm.get("stats", {}) if dm is Dictionary else {}
		if tuned.has(k) or sts.has("agi") or sts.has("luk") or XTianqiBase.fold_pair(sts):
			ids.append(int(k))
	var w_on := _west_rows(ids, wa, e)
	_sw(false)
	var w_off := _west_rows(ids, wa, e)
	_sw(true)
	var bad := range(ids.size()).filter(func(i): return w_on[i] != w_off[i]).map(func(i): return ids[i])
	var hits := w_on.filter(func(x): return x[3] > 0.0).size()
	print("T870_WEST|招 %d|有伤害 %d|不同 %d" % [ids.size(), hits, bad.size()])
	_check("west_all_same", ids.size() > 50 and hits > 20 and bad.is_empty(), [ids.size(), hits, bad])
	_force_cut_checks()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	for x in results:
		if not x.passed:
			print("FAIL %s %s" % [x.name, str(x.detail)])
	print("TEST_RESULT=%s" % JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit(0 if passed == results.size() else 1)
