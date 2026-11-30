extends Node
## 【cc·未经审查】T624 西游档五河琴里（159）调到约 0.8 倍狂刀（D303 Kyo 11-28，事项 112 改法 A＋50/70 级一起压平）专项：
## 1) 火力值（变量 1510）每场开战清零、收回 10056／10057／10559／10561 与 2765／2769；FIRE_RESET=false 回到永久累积；天启篇不动；
## 2) 战内照旧积累：连珠炮每发 +100，500 封顶；蓄力后学会聚合炮，聚合炮按 500 打完再扣回 0；
## 3) 10055～10058 火力项 1+火力值/100*N（炮 N、斧 N 分开）、聚合炮攻击系数、卡面同步；KOTORI_T624=false 回 T465；
## 4) 专武 87 重配值与卡面；旧档（原版／T465 值）读档同步到 T624 值，关开关还原原版，宝珠增量保留；
## 5) D272 木桩口径（Troop 70、熟练 32、全暴击、种子 1～5，5／10 回合比值平均，炮／斧各取较好打法）：80 级 0.72～0.88、50／70 级 0.68～0.92 倍狂刀。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var passed := 0
var total := 0


func _ready() -> void:
	_run.call_deferred()


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail))


func _run() -> void:
	var real_on := XTestMode.enabled()
	TestEnv.isolate("xiyou_t624_kotori")
	print("T624_TEST_MODE real=%s isolated=%s" % [real_on, XTestMode.enabled()])
	XMessageBox.auto = true
	var was := [XXiyouNerf.ENABLED, XXiyouNerf.KOTORI_T624, XXiyouNerf.FIRE_RESET, XImportedBalance.RELEASE_CANGLONG, XImportedBalance.RELEASE_XUFENG,
		XCanglong.REWORK, XXufeng.REWORK, XMagicWeapon.SCALE_99_TO_888]
	XXiyouNerf.ENABLED = true
	XXiyouNerf.KOTORI_T624 = true
	XXiyouNerf.FIRE_RESET = true
	XXiyouNerf.clear_cache()
	_check_formulas_and_text()
	_check_wpn87()
	_check_save_sync()
	_check_fire_reset()
	_check_ramp_and_juhe()
	_check_rollback()
	_check_bench()
	XXiyouNerf.ENABLED = was[0]
	XXiyouNerf.KOTORI_T624 = was[1]
	XXiyouNerf.FIRE_RESET = was[2]
	XImportedBalance.RELEASE_CANGLONG = was[3]
	XImportedBalance.RELEASE_XUFENG = was[4]
	XCanglong.REWORK = was[5]
	XXufeng.REWORK = was[6]
	XMagicWeapon.SCALE_99_TO_888 = was[7]
	XCanglong.clear_cache()
	XXufeng.clear_cache()
	XXiyouNerf.clear_cache()
	XStateEffects.force_critical = false
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t624_kotori", "passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _xiyou(lv := 80) -> XState:
	var s := XState.new_game_blank()
	s.random_master = XRandomStream.hex64(20261128)
	s.set_switch(2494, true)
	s.set_variable(20, 30)
	XState.current = s
	s.add_actor(159)
	for i in 5:
		s.set_battle_slot(i, 159 if i == 0 else 0)
	var k: XActor = s.actor(159)
	k.change_level(lv)
	k.param_mark_dirty()
	k.refresh_passive()
	k.recover_all()
	return s


func _check_formulas_and_text() -> void:
	var s := _xiyou()
	var k: XActor = s.actor(159)
	var e := XEnemy.new()
	e.setup(1, 3)
	check("cfg_integers", XXiyouNerf.KOTORI_FIRE_N_GUN == 1 and XXiyouNerf.KOTORI_FIRE_N_AXE == 8 and XXiyouNerf.KOTORI_JUHE_ATK == 500,
		[XXiyouNerf.KOTORI_FIRE_N_GUN, XXiyouNerf.KOTORI_FIRE_N_AXE, XXiyouNerf.KOTORI_JUHE_ATK])
	for sid in XXiyouNerf.KOTORI_SKILLS:
		var sk := XDB.rec("Skills", sid)
		var n := XXiyouNerf.fire_n(sid)
		var atk_c := 30.0 if sid in [10055, 10058] else (500.0 if sid == 10056 else 300.0)
		var lv_f := 1.0 + float(k.level) * 0.25
		var m_f := 1.0 + float(XSkillMastery.level(k, sid))
		var ok := str(sk.damage.formula).contains("v[1510]/100*%d" % n) and str(sk.damage.formulaGd).contains("v[1510]/100*%d" % n)
		var detail := []
		for fv in [0, 100, 300, 500]:
			var vars := []
			vars.resize(1600)
			vars.fill(0)
			vars[1510] = fv
			var got := XDamage.eval_formula(sk, k, e, vars)
			var want := (5000.0 + float(k.atk) * atk_c) * (1.0 + float(fv) / 100.0 * float(n)) * m_f * lv_f
			ok = ok and absf(got - want) <= maxf(1.0, want * 1e-9)
			detail.append([fv, got, want])
		var note := str(sk.note)
		ok = ok and note.contains("[1+" + XXiyouNerf.fire_card(sid)) and note.contains(("[1+火力值/100]") if n == 1 else ("[1+火力值/100*%d]" % n)) and not note.contains("火力值*")
		if sid == 10056:
			ok = ok and note.contains("己·物理攻击*500]") and str(sk.damage.formulaGd).contains("a.atk*500")
		check("formula_and_card_%d" % sid, ok, [sk.damage.formulaGd, detail])
	check("n_gun_axe", XXiyouNerf.fire_n(10055) == 1 and XXiyouNerf.fire_n(10056) == 1 and XXiyouNerf.fire_n(10057) == 8 and XXiyouNerf.fire_n(10058) == 8)
	# 共享原表不动
	var raw: Dictionary = XDB.table("Skills")[10055]
	check("shared_table_untouched", str(raw.damage.formula).contains("v[1510]*8") and str(raw.damage.formula).contains("100000+"), raw.damage.formula)


func _check_wpn87() -> void:
	_xiyou()
	var w := XDB.rec("Weapons", 87)
	var note := str(w.note)
	check("wpn87_values", is_equal_approx(float(w.yep.elementAmplify["1"]), 3.0) and is_equal_approx(float(w.yep.elementAmplify["2"]), 18.0)
		and str(w.meta.get("SkillPass10057", "")).strip_edges() == "3000%" and str(w.meta.get("passiveHarmRi", "")) == "150"
		and note.contains("<Element Amplify 1: +300%>") and note.contains("<Element Amplify 2: +1800%>"),
		[w.yep.elementAmplify, w.meta.get("SkillPass10057")])
	check("wpn87_card", note.contains("火焰伤害+1800%，物理伤害+300%") and note.contains("专属技能伤害+3000%")
		and (note.contains("神兵(伤害+150%)") or note.contains("神兵(最终伤害+150%)")) and not note.contains("1200%") and not note.contains("1500%"), note)


func _dump_with_87(orb := 0.35) -> Variant:
	var s := _xiyou()
	var k: XActor = s.actor(159)
	var w := k.make_equip("weapon", 87)
	w.yep.elementAmplify["1"] = float(w.yep.elementAmplify["1"]) + orb
	k.equips[0] = w
	return JSON.parse_string(JSON.stringify(s.to_dict()))


func _check_save_sync() -> void:
	# 旧档是 T465 值（T624 前的西游档）：读档到 T624 值，再关总开关回原版；宝珠 +0.35 一路保留
	XXiyouNerf.KOTORI_T624 = false
	XXiyouNerf.clear_cache()
	var dump_t465 = _dump_with_87()
	XXiyouNerf.KOTORI_T624 = true
	XXiyouNerf.clear_cache()
	var s1 := XState.from_dict(dump_t465)
	var w1: Dictionary = s1.actor(159).equips[0]
	var dump1 = JSON.parse_string(JSON.stringify(s1.to_dict()))
	XXiyouNerf.ENABLED = false
	XXiyouNerf.clear_cache()
	var s2 := XState.from_dict(dump1)
	var w2: Dictionary = s2.actor(159).equips[0]
	XXiyouNerf.ENABLED = true
	XXiyouNerf.clear_cache()
	check("save_t465_to_t624", absf(float(w1.yep.elementAmplify["1"]) - 3.35) < 1e-3 and absf(float(w1.yep.elementAmplify["2"]) - 18.0) < 1e-3
		and str(w1.note).contains("<SkillPass10055: 3000%>") and str(w1.note).contains("火焰伤害+1800%，物理伤害+300%"),
		[w1.yep.elementAmplify, w1.meta.get("SkillPass10055")])
	check("save_t624_to_orig", absf(float(w2.yep.elementAmplify["1"]) - 12.35) < 1e-3 and absf(float(w2.yep.elementAmplify["2"]) - 12.0) < 1e-3
		and str(w2.note).contains("<SkillPass10055: 1500%>") and str(w2.note).contains("<passiveHarmRi:600>") and str(w2.note).contains("火焰/物理伤害+1200%"),
		[w2.yep.elementAmplify, w2.meta.get("SkillPass10055")])
	# 原版档直接读成 T624 值；已是 T624 值的不再动
	XXiyouNerf.ENABLED = false
	XXiyouNerf.clear_cache()
	var dump_orig = _dump_with_87()
	XXiyouNerf.ENABLED = true
	XXiyouNerf.clear_cache()
	var s3 := XState.from_dict(dump_orig)
	var w3: Dictionary = s3.actor(159).equips[0]
	check("save_orig_to_t624", absf(float(w3.yep.elementAmplify["1"]) - 3.35) < 1e-3 and str(w3.note).contains("<SkillPass10058: 3000%>")
		and not XXiyouNerf.sync_gear_item(w3, true), [w3.yep.elementAmplify])


func _battle(s: XState) -> XBattleLogic:
	var logic := XBattleLogic.new()
	logic.setup(70, s, XBattleRandom.create(XRandomStream.hex64(77)))
	return logic


func _check_fire_reset() -> void:
	var s := _xiyou()
	var k: XActor = s.actor(159)
	s.set_variable(1510, 500)
	for id in [10056, 10561]:
		k.learn_skill(id)
	var logic := _battle(s)
	check("reset_on_battle_start", int(s.variable(1510)) == 0 and not k.skill_ids.has(10056) and not k.skill_ids.has(10561),
		[s.variable(1510), k.skill_ids.filter(func(x): return x >= 10000)])
	logic.end_battle(0)
	XXiyouNerf.FIRE_RESET = false
	s.set_variable(1510, 300)
	logic = _battle(s)
	check("reset_off_keeps", int(s.variable(1510)) == 300, s.variable(1510))
	logic.end_battle(0)
	XXiyouNerf.FIRE_RESET = true
	# 没有琴里的队伍也清（变量是全局的）；天启篇不动
	var s2 := XState.new_game_blank()
	s2.set_switch(2494, true)
	XState.current = s2
	s2.add_actor(122)
	s2.set_battle_slot(0, 122)
	s2.set_variable(1510, 400)
	logic = _battle(s2)
	check("reset_without_kotori", int(s2.variable(1510)) == 0, s2.variable(1510))
	logic.end_battle(0)
	var w := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id))
	var st := XTianqi.start_new_game(3, "lianyu", [w[0], w[1], w[2], w[3], w[4]])
	XTianqi.take_pending()
	XState.current = st
	st.set_variable(1510, 400)
	XXiyouNerf.battle_setup(st)
	check("tianqi_untouched", int(st.variable(1510)) == 400, st.variable(1510))


func _act(logic: XBattleLogic, a: XActor, sid: int, foe) -> float:
	a.mp = a.mmp
	a.tp = 100.0
	var d := 0.0
	for e in logic.act(a, XDB.rec("Skills", sid), foe):
		if e is Dictionary and str(e.get("type", "")) == "hit" and is_same(e.get("target"), foe):
			d += maxf(0.0, float(e.get("hp", 0.0)))
	logic.run_events(a)
	foe.hp = foe.mhp
	return d


func _check_ramp_and_juhe() -> void:
	var s := _xiyou()
	var k: XActor = s.actor(159)
	k.equips[0] = k.make_equip("weapon", 87)
	k.param_mark_dirty()
	k.refresh_passive()
	s.set_variable(1510, 500)  # 上一场留下的
	var logic := _battle(s)
	var foe: XEnemy = logic.enemies[0]
	foe.param_refresh()
	foe.recover_all()
	logic.start_turn()
	_act(logic, k, 10050, foe)
	_act(logic, k, 10560, foe)
	var fires := []
	for i in 6:
		_act(logic, k, 10055, foe)
		fires.append(int(s.variable(1510)))
	check("ramp_cap_500", fires == [100, 200, 300, 400, 500, 500], fires)
	_act(logic, k, 10561, foe)
	var learned := k.native_skill_ids().has(10056)
	var d := _act(logic, k, 10056, foe)
	check("juhe_fires_at_500_then_resets", learned and d > 0.0 and int(s.variable(1510)) == 0 and not k.native_skill_ids().has(10056),
		[learned, d, s.variable(1510)])
	logic.end_battle(0)


func _check_rollback() -> void:
	XXiyouNerf.KOTORI_T624 = false
	XXiyouNerf.clear_cache()
	_xiyou()
	var sk := XDB.rec("Skills", 10055)
	var sk56 := XDB.rec("Skills", 10056)
	var w := XDB.rec("Weapons", 87)
	check("rollback_t465", str(sk.damage.formulaGd).contains("v[1510]*2") and str(sk.note).contains("火力值*2]")
		and str(sk56.damage.formulaGd).contains("a.atk*300") and str(w.note).contains("火焰/物理伤害+200%") and str(w.note).contains("<SkillPass10055: 200%>"),
		[sk.damage.formulaGd, sk56.damage.formulaGd])
	XXiyouNerf.KOTORI_T624 = true
	XXiyouNerf.clear_cache()


# ---- D272 木桩口径 ----

func _check_bench() -> void:
	XImportedBalance.RELEASE_CANGLONG = true
	XImportedBalance.RELEASE_XUFENG = true
	XCanglong.REWORK = true
	XCanglong.clear_cache()
	XXufeng.REWORK = true
	XXufeng.clear_cache()
	XMagicWeapon.SCALE_99_TO_888 = true
	XXiyouNerf.clear_cache()
	XStateEffects.force_critical = true
	var seeds := [1, 2, 3, 4, 5]
	for row in [[50, 0.68, 0.92], [70, 0.68, 0.92], [80, 0.72, 0.88]]:
		var lv: int = row[0]
		var kd_wpn := 2019 if lv >= 75 else 0
		var kd5 := _mean(_bench(122, 4575, kd_wpn, lv, seeds, 5, "kd"))
		var kd10 := _mean(_bench(122, 4575, kd_wpn, lv, seeds, 10, "kd"))
		var best := {}
		for m in ["gun", "gunrot", "axe", "axerot"]:
			var wpn := 87 if lv >= 75 else (10 if m.begins_with("gun") else 4)
			var r5 := _mean(_bench(159, 120, wpn, lv, seeds, 5, m)) / kd5
			var r10 := _mean(_bench(159, 120, wpn, lv, seeds, 10, m)) / kd10
			var avg := (r5 + r10) / 2.0
			print("T624_BENCH lv%d %s r5=%.4f r10=%.4f avg=%.4f" % [lv, m, r5, r10, avg])
			var fam := "gun" if m.begins_with("gun") else "axe"
			best[fam] = maxf(float(best.get(fam, 0.0)), avg)
		for fam in ["gun", "axe"]:
			check("bench.lv%d.%s" % [lv, fam], float(best[fam]) >= float(row[1]) and float(best[fam]) <= float(row[2]), [best[fam], row])
	XStateEffects.force_critical = false


func _mean(arr: Array) -> float:
	var s := 0.0
	for v in arr:
		s += float(v)
	return s / float(arr.size())


func _equip_in_slot(a: XActor, item: Dictionary) -> void:
	for i in a.equip_slots().size():
		if int(a.equip_slots()[i]) == int(item.etypeId):
			a.equips[i] = item
			return


func _pick(logic: XBattleLogic, a: XActor, mode: String):
	var order := []
	if mode.begins_with("gun"):
		if not a.state_ids.has(2767):
			order.append(10050)
		elif not a.state_ids.has(2766):
			order.append(10560)
	elif mode.begins_with("axe"):
		if not a.state_ids.has(2768):
			order.append(10051)
		elif not a.state_ids.has(2786):
			order.append(10621)
	match mode:
		"kd": order = [6039, 6028, 6026, 6025, 6024]
		"gun": order.append_array([10055])
		"axe": order.append_array([10058])
		"gunrot": order.append_array([10056, 10561, 10055])
		"axerot": order.append_array([10057, 10559, 10058])
	for cand in order:
		if a.native_skill_ids().has(cand) and logic.can_use(a, XDB.rec("Skills", cand)):
			return XDB.rec("Skills", cand)
	return null


func _bench(aid: int, art_id: int, wpn_id: int, lv: int, seeds: Array, rounds: int, mode: String) -> Array:
	var out := []
	for sd in seeds:
		var s := XState.new_game_blank()
		s.random_master = XRandomStream.hex64(1000003 + aid * 7919 + int(sd))
		s.set_switch(2494, true)
		s.set_variable(20, 30)
		XState.current = s
		s.add_actor(aid)
		for i in 5:
			s.set_battle_slot(i, aid if i == 0 else 0)
		var a: XActor = s.actor(aid)
		a.change_level(lv)
		var art: Dictionary = a.make_equip("armor", art_id)
		art["level"] = 99
		_equip_in_slot(a, art)
		if wpn_id > 0:
			a.equips[0] = a.make_equip("weapon", wpn_id)
		a.param_mark_dirty()
		a.refresh_passive()
		for sid in a.skill_ids:
			a.mastery_levels[sid] = 32
		if aid == 159:  # 战斗里才学会的专属技能也按熟练 32
			for sid in [10055, 10056, 10057, 10058, 10559, 10560, 10561, 10621]:
				a.mastery_levels[sid] = 32
		a.recover_all()
		var logic := XBattleLogic.new()
		var rng := XBattleRandom.create(str(s.random_master))
		logic.setup(70, s, rng)
		var foe: XEnemy = logic.enemies[0]
		foe.param_refresh()
		foe.recover_all()
		var total_dmg := 0.0
		for _t in rounds:
			logic.start_turn()
			var n_act := 1
			for p in a.action_plus_set():
				if rng.rule_now().next_float("action_plus") < float(p):
					n_act += 1
			for _k in n_act:
				if not logic.can_move(a):
					continue
				a.mp = a.mmp
				a.tp = 100.0
				var sk = _pick(logic, a, mode)
				if sk == null:
					continue
				var logs: Array = logic.act(a, sk, foe)
				if aid == 159:
					logic.run_events(a)
				for e in logs:
					if e is Dictionary and str(e.get("type", "")) == "hit" and is_same(e.get("target"), foe):
						total_dmg += maxf(0.0, float(e.get("hp", 0.0)))
				foe.hp = foe.mhp
			logic.end_turn()
		out.append(total_dmg / 1.0e12)
		logic.end_battle(0)
	return out
