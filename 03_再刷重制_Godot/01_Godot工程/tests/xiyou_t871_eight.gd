extends "res://tests/xiyou_tianqi_t850_old_skills.gd"
## T871（D502 第三批）：八人补到本档专项。
## 一、开关开／关两边的系数；二、每招实打段数、主副目标；三、巨剑术三剑接着放；四、金狐治疗和复活的实际回血；
## 五、麒麟星能拿法杖（关开关、西游档都不能）；六、胡桃血梅香按本次伤害追加；七、西游档原样。

## 技能号: [改前合计系数, 改后合计系数]（主目标，每段系数×段数）
const TOTAL := {9938: [7.68, 8.0], 10126: [6.0, 9.0], 2511: [4.0, 8.0], 2518: [2.0, 4.0], 2519: [1.8, 4.0], 2528: [7.0, 20.0], 2532: [7.0, 20.0], 4507: [3.0, 8.0], 10707: [1.5, 3.0], 1200: [2.0, 3.0]}
const WHO := {9938: 163, 10126: 167, 2511: 71, 2518: 71, 2519: 71, 2528: 71, 2532: 71, 4507: 21, 10707: 21, 1200: 47}
const TEAM := [163, 167, 98, 71, 21, 47, 94, 142, 161]


func _sw(on: bool) -> void:
	XTianqiBase.TUNE_T871 = on
	XTianqiSkills.reload_table()


func _seg_hits(logs: Array, e) -> Array:
	return logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and is_same(x.get("target"), e) and float(x.get("hp", 0.0)) > 0.0)


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_t871_eight")
	seed(20261223)
	XTianqiSkills.reload_table()
	_totals()
	_swords()
	_fox()
	_staff()
	_hutao()
	_ming()
	_lotus()
	_raw()
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t871_eight", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _totals() -> void:
	for on in [false, true]:
		_sw(on)
		for id in TOTAL:
			var lg := _logic([WHO[id], 13], {WHO[id]: [id]})
			var u := lg.state.actor(WHO[id])
			var e = lg.enemies[0]
			e.measure_hp_mult = 1e6
			var n := _seg_hits(lg.execute(u, XDB.rec("Skills", id), e, true), e).size()
			var sum := n * float(XTianqiSkills.spec(id).damage.coef)
			_check("total_%d_%s" % [id, on], is_equal_approx(sum, TOTAL[id][int(on)]), [n, sum])
	var d: Dictionary = XTianqiSkills.spec(10126).damage
	_check("raven_sub_same", int(d.sub_coef) == 1 and float(d.conds[0].cap) == 0.16, d)
	_check("fate_values", [6862, 6863, 6864, 6865, 6866].all(func(i): return XTianqiSkills.spec(i).damage.stats == {"atk": 0.7, "mat": 0.7}) and XTianqiSkills.spec(6867).damage.stats.atk == 0.8 and XTianqiSkills.spec(6875).damage.stats.mat == 0.6)


## 巨剑术：学了除魔天地间，一次出手接着放第二剑、第三剑
func _swords() -> void:
	var lg := _logic([47, 13], {47: [1200, 1204]})
	var u := lg.state.actor(47)
	var e = lg.enemies[0]
	e.measure_hp_mult = 1e6
	u.tp = 100
	var seen := []
	for x in lg.act(u, XDB.rec("Skills", 1200), e):
		if x is Dictionary and str(x.get("type", "")) == "action" and is_same(x.get("user"), u):
			seen.append(int(x.skill.id))
	_check("three_swords", seen == [1200, 1205, 1206], seen)
	_check("three_swords_coef", [1200, 1205, 1206].map(func(i): return int(XTianqiSkills.spec(i).damage.coef)) == [3, 4, 5])


func _fox() -> void:
	for on in [false, true]:
		_sw(on)
		var lg := _logic([98, 13], {98: [7071, 7072]})
		var u := lg.state.actor(98)
		var t := lg.state.actor(13)
		t.hp = 1.0
		lg.execute(u, XDB.rec("Skills", 7072), t, true)
		var pct := roundi(100.0 * (t.hp - 1.0) / t.mhp)
		_check("fox_heal_%s" % on, pct >= (20 if on else 10) and pct <= (30 if on else 15), pct)
		t.hp = 0.0
		t.add_state(1)
		lg.execute(u, XDB.rec("Skills", 7071), t, true)
		pct = roundi(100.0 * t.hp / t.mhp)
		_check("fox_revive_%s" % on, t.is_alive() and pct >= (60 if on else 30) and pct <= (90 if on else 45), pct)


func _staff() -> void:
	for on in [false, true]:
		_sw(on)
		var a := _state([142]).actor(142)
		_check("qilin_staff_%s" % on, a.traits_set(51).has(6) == on and a.traits_set(51).has(2), a.traits_set(51))
	var a2 := _state([142]).actor(142)
	var fit: Array = XDB.table("Weapons").filter(func(w): return w is Dictionary and int(w.get("wtypeId", 0)) == 6 and str(w.get("name", "")) != "")
	_check("qilin_can_equip", fit.any(func(w):
		var it := XGear.template("weapon", int(w.id))
		return not it.is_empty() and a2.can_equip(it) and XEquipment.fits(a2, 0, it)))


## 血梅香：每段 3%，同一目标第 5、10、15 段多 12%；不再按目标生命扣
func _hutao() -> void:
	var keep: Array = XImportedBalance.probe_enabled.duplicate()
	XImportedBalance.probe_enabled = keep + [161]  # 胡桃还没开放，专项里当已开放
	var lg := _logic([161, 13], {161: [10069]})
	var a := lg.state.actor(161)
	lg._state_add(a, 2559)  # 开战时由 10069 的 StartPushState2559 挂上；_logic 里 recover_all 会清掉，这里补回
	a.param_refresh()
	var e = lg.enemies[0]
	e.measure_hp_mult = 1e6
	var pct := []
	var dbg := []
	for i in 12:
		for x in _seg_hits(lg.execute(a, XDB.rec("Skills", 1), e, true), e):
			dbg.append([x.hp, x.get("hit_extra", 0)])
			if float(x.hp) > 1000.0:
				pct.append(roundi(100.0 * float(x.get("hit_extra", 0.0)) / float(x.hp)))
	var want := []
	for i in pct.size():
		want.append(15 if i % 5 == 4 else 3)
	_check("plum_burst", a.is_state_affected(2559) and pct.size() >= 10 and pct == want, [a.is_state_affected(2559), pct, dbg])
	XImportedBalance.probe_enabled = keep
	_check("plum_no_script", not str(XDB.rec("States", 2559).note).contains("gainHp") and XDB.rec("States", 2559).get("effects", []).all(func(x): return str(x.get("op", "")) == "hit_extra_pct"), XDB.rec("States", 2559).get("effects", []))


## 小明的唐门の屌丝（状态 1405）：戴着每段追加本次伤害 3%，不戴没有；不再按目标生命扣
func _ming() -> void:
	for on in [false, true]:
		var lg := _logic([99, 13], {})
		var a := lg.state.actor(99)
		var e = lg.enemies[0]
		e.measure_hp_mult = 1e6
		if on:
			lg._state_add(a, 1405)
			a.param_refresh()
		var pct := []
		for i in 6:
			for x in _seg_hits(lg.execute(a, XDB.rec("Skills", 1), e, true), e):
				pct.append([float(x.hp), float(x.get("hit_extra", 0.0))])
		_check("ming_%s" % on, a.is_state_affected(1405) == on and pct.size() >= 4 and pct.all(func(p): return is_equal_approx(p[1], floorf(p[0] * 0.03) if on else 0.0)), pct)
	_check("ming_no_script", not str(XDB.rec("States", 1405).note).contains("gainHp"), XDB.rec("States", 1405).note)


## 一株莲：倒下自动放（强制行动）不扣魔法；手动放、关开关照扣（30% 再乘本人减耗）
func _lotus() -> void:
	for row in [[true, true, false], [true, false, true], [false, true, true]]:
		_sw(row[0])
		var lg := _logic([85, 13], {85: [7303]})
		var u := lg.state.actor(85)
		u.mp = u.mmp
		var before := float(u.mp)
		var hp0 := 1.0
		var t := lg.state.actor(13)
		t.hp = 0.0
		t.add_state(1)
		if row[1]:
			lg._force_action([1, 85, 7303, -2], null)
		else:
			lg.execute(u, XDB.rec("Skills", 7303), null)
		var pct := roundi(100.0 * (before - u.mp) / u.mmp)
		_check("lotus_mp_%s_%s" % [row[0], row[1]], (pct >= 20 if row[2] else pct == 0) and t.is_alive() and t.hp > hp0, [pct, t.hp])
	_sw(true)


func _raw() -> void:
	_sw(true)
	var s := XState.new_game_blank(false)
	XState._become_current(s)
	var raw: Array = XDB.table("Skills")
	var ids: Array = XTianqiSkills.data().tune.T871.skills.keys().map(func(k): return int(k)) + [10069]
	var bad := ids.filter(func(i): return i < raw.size() and str(XDB.rec("Skills", i)) != str(raw[i]))
	_check("xiyou_skills_raw", bad.is_empty() and not XTianqi.active(s), bad)
	_check("xiyou_state_raw_1405", str(XDB.rec("States", 1405)) == str(XDB.table("States")[1405]))
	_check("xiyou_state_raw", str(XDB.rec("States", 2559)) == str(XDB.table("States")[2559]))
	XTianqi._joining = true
	s.add_actor(142)
	XTianqi._joining = false
	_check("xiyou_no_staff", s.actor(142) != null and not s.actor(142).traits_set(51).has(6))
