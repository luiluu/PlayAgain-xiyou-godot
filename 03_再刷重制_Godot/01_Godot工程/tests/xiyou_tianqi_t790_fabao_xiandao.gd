extends Node
## 【小A·T790】勇者神剑（方案 C）、11 把系别法宝（方案 A）、仙道模式 5198（方案 1 破虚）与顺手修（4546 ShieldEffect / EV054 7 专武 custom_param）专项测试：
## 1. 勇者神剑 4543（方案 C）：品质 12 神话 2.0×、+10% 物理伤独立 fabao 桶、单物攻、禁光环、F28 上架、需求 70 级、300 碎片、限购 1 把。
## 2. 另外 11 把系别法宝（方案 A）：史诗 quality:4 1.2×、+10% 本系独立 fabao 桶、保留光环、单魔攻（物攻=0）、售价 50 碎片、F13 上架。
## 3. 厚土盾剑 4546：启封剥离 <ShieldEffect:150>，shield_effect_bonus() == 0。
## 4. 仙道模式 5198（方案 1 破虚）：白板归零、神武 atype=12、命中 +30%、暴击 +25%、无闪避/原版元素伤、F21 上架、50 级、120 碎片、限购 1 件；
##    开战挂改写后的 State 1223（保留变身外观 SV_TZ01、去全属性×110%与原版+125%）：前 3 回合最终伤害 +20% 爆伤 +25%，第 4 回合起常驻最终伤害 +8%。
## 5. EV054 7 把专武（2021/2022/2019/2020/78/2023/92）：启封 custom_param() == 0。
## 6. 五块独立回退开关关掉全部回到改前；西游档同一批装备/状态/库存/买价/专武零变化且缓存不串台。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const OTHER_11 := [4544, 4545, 4546, 4547, 4548, 4549, 4550, 4551, 4552, 8101, 8102]
const OTHER_11_ELEMS := {
	4544: 2, 4545: 3, 4546: 4, 4547: 5, 4548: 6,
	4549: 7, 4550: 8, 4551: 9, 4552: 10, 8101: 14, 8102: 15,
}
const EV054_WEAPONS := [2021, 2022, 2019, 2020, 78, 2023, 92]

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _near(a: float, b: float, eps := 0.001) -> bool:
	return absf(a - b) <= eps


func _tianqi_state(top_floor := 28) -> XState:
	var s := Kit.new_game("lianyu")
	s.set_variable(20, top_floor)
	return s


func _legacy_state() -> XState:
	var s := XState.new_game_blank()
	s.add_actor(1)
	XState.current = s
	return s


func _clear_equips(a: XActor) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	a.refresh_passive()
	a.param_mark_dirty()


func _equip_slot(a: XActor, etype: int, item) -> void:
	var slot := a.equip_slots().find(etype)
	if slot >= 0:
		a.equips[slot] = item
	a.refresh_passive()
	a.param_mark_dirty()


func _synth_skill(elem := 1, hit_type := 1) -> Dictionary:
	return {
		"id": 99960 + elem, "name": "t790_probe_%d" % elem, "stypeId": 2, "hitType": hit_type,
		"damage": {"type": 1, "elementId": elem, "formula": "1000", "variance": 0, "critical": true,
			"formulaProgram": {"status": "pure", "kind": "const", "value": 1000.0}},
		"effects": [], "meta": {}, "note": "", "yep": {},
	}


func _run() -> void:
	XTianqi.JOIN_GIFTS = false
	XMessageBox.auto = true
	seed(20261209)
	XTianqiGear.reload_table()
	XTianqiGear.clear_effective_cache()

	_test_yongzhe_plan_c()
	_test_other_11_plan_a_and_shield_fix()
	_test_xiandao_pouxu()
	_test_ev054_custom_param_fix()
	_test_rollbacks()
	_test_xiyou_zero_change()

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			await _take_shots(arg.substr(8))

	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _test_yongzhe_plan_c() -> void:
	var s := _tianqi_state(13)
	var fab13 := XTianqiSecrets.ev54_tab_goods(s, "fabao")
	s.set_variable(20, 27)
	var fab27 := XTianqiSecrets.ev54_tab_goods(s, "fabao")
	s.set_variable(20, 28)
	var fab28 := XTianqiSecrets.ev54_tab_goods(s, "fabao")
	var has4543 := func(list: Array) -> bool:
		return list.any(func(g): return int(g[0]) == 2 and int(g[1]) == 4543)
	_check("yz_shop_f28_only",
		not has4543.call(fab13) and not has4543.call(fab27) and has4543.call(fab28),
		[fab13.size(), fab27.size(), fab28.size(), has4543.call(fab28)])

	var rec := XDB.rec("Armors", 4543)
	var shop_item := XItemMarks.shop_rec(2, 4543)
	var price := int(XItemMarks.sell_rewards(shop_item).get("buy_items", {}).get(2530, 0))
	var stock_sp := XShopStock.spec(2, 4543)
	_check("yz_rec_quality_req_price_stock",
		XQuality.legacy(rec) == 12 and XQuality.grade(rec) == 6
		and int(rec.get("meta", {}).get("req_level", 0)) == 70
		and price == 300
		and int(stock_sp.get("max", 0)) == 1
		and str(rec.get("note", "")).contains("不可携带法宝光环"),
		[XQuality.legacy(rec), rec.get("meta", {}).get("req_level"), price, stock_sp])

	# 限购 1 把实购
	XShopStock.set_context(4, 54)
	XShopStock.apply_group(s, XTianqiSecrets.EV54_STOCK_GROUP)
	XShopStock.prepare_policy(fab28)
	var grp := XShopStock.open(s)
	var rem0 := XShopStock.remaining(s, grp, 2, 4543)
	XShopStock.record_purchase(s, grp, 2, 4543, 1)
	var rem1 := XShopStock.remaining(s, grp, 2, 4543)
	var avail1 := XShopStock.available(s, grp, 2, 4543)
	XShopStock.close_policy()
	XShopStock.shop_context = {}
	_check("yz_stock_limit_1", rem0 == 1 and rem1 == 0 and not avail1, [rem0, rem1, avail1])

	# 无光环、单物攻、70 级穿戴门槛、+10% 物理伤独立 fabao 桶
	var inst := XGear.create("armor", 4543, s)
	inst["level"] = 99
	var no_aura_create := (inst.get("tianqi_affixes", []) as Array).is_empty()
	XTianqiAffixRoll.apply(inst, s, func(): return 0.05)
	var no_aura_force := (inst.get("tianqi_affixes", []) as Array).is_empty()
	var a: XActor = s.actor(s.party[0])
	_clear_equips(a)
	a.change_level(69)
	var can69 := a.can_equip(inst)
	a.change_level(70)
	var can70 := a.can_equip(inst)
	var hp99 := XTianqiGear.fabao_param(inst, 0)
	var atk99 := XTianqiGear.fabao_param(inst, 2)
	var mat99 := XTianqiGear.fabao_param(inst, 4)
	_equip_slot(a, 13, inst)
	var by: Dictionary = a.passive_cache().get("bySource", {})
	var fb_bucket := float(by.get("elementAmplify", {}).get(1, {}).get("fabao", 0.0))
	_equip_slot(a, 13, null)
	_check("yz_no_aura_single_atk_req70_bucket",
		not XTianqiAffixRoll.general_artifact(inst) and no_aura_create and no_aura_force
		and not can69 and can70
		and hp99 > 40000.0 and atk99 > 1700.0 and mat99 == 0.0
		and _near(fb_bucket, 0.10),
		[no_aura_create, no_aura_force, can69, can70, hp99, atk99, mat99, fb_bucket])


func _test_other_11_plan_a_and_shield_fix() -> void:
	var s := _tianqi_state(13)
	var fab13 := XTianqiSecrets.ev54_tab_goods(s, "fabao")
	var a: XActor = s.actor(s.party[0])
	a.change_level(50)
	_clear_equips(a)
	var ref_3557 := XGear.template("armor", 3557)
	ref_3557["level"] = 99
	var ref_hp := XTianqiGear.fabao_param(ref_3557, 0)
	var ref_atk := XTianqiGear.fabao_param(ref_3557, 2)

	var bad := []
	for fid in OTHER_11:
		var rec := XDB.rec("Armors", int(fid))
		var shop_it := XItemMarks.shop_rec(2, int(fid))
		var price := int(XItemMarks.sell_rewards(shop_it).get("buy_items", {}).get(2530, 0))
		var inst := XGear.template("armor", int(fid))
		inst["level"] = 99
		var hp := XTianqiGear.fabao_param(inst, 0)
		var atk := XTianqiGear.fabao_param(inst, 2)
		var mat := XTianqiGear.fabao_param(inst, 4)
		var gen := XTianqiAffixRoll.general_artifact(inst)
		XTianqiAffixRoll.apply(inst, s, func(): return 0.1)
		var has_aura := (inst.get("tianqi_affixes", []) as Array).size() == 1
		var in_f13 := fab13.any(func(g): return int(g[0]) == 2 and int(g[1]) == int(fid))
		var el := int(OTHER_11_ELEMS[fid])
		var amp := float(rec.get("yep", {}).get("elementAmplify", {}).get(str(el), 0.0))
		var ok := XQuality.legacy(rec) == 4 and XQuality.grade(rec) == 3 \
			and price == 50 and in_f13 and gen and has_aura \
			and _near(hp, ref_hp, 1.0) and atk == 0.0 and _near(mat, ref_atk, 1.0) \
			and _near(amp, 0.10)
		if not ok:
			bad.append({"id": fid, "q": XQuality.legacy(rec), "price": price, "hp": [hp, ref_hp], "atk": atk, "mat": [mat, ref_atk], "gen": gen, "aura": has_aura, "in_f13": in_f13, "amp": amp})
	_check("other11_plan_a_epic_single_mat_aura_50", bad.is_empty(), bad)

	# 厚土盾剑 4546 剥离 <ShieldEffect:150>
	var f4546 := XGear.create("armor", 4546, s)
	_equip_slot(a, 13, f4546)
	var sb := a.shield_effect_bonus()
	_equip_slot(a, 13, null)
	_check("shield_effect_stripped_4546",
		not str(f4546.get("note", "")).to_lower().contains("shieldeffect") and _near(sb, 0.0),
		[sb, str(f4546.get("note", "")).contains("ShieldEffect")])


func _test_xiandao_pouxu() -> void:
	var s := _tianqi_state(20)
	var div20 := XTianqiSecrets.ev54_tab_goods(s, "divine")
	s.set_variable(20, 21)
	var div21 := XTianqiSecrets.ev54_tab_goods(s, "divine")
	var rec := XDB.rec("Armors", 5198)
	var shop_it := XItemMarks.shop_rec(2, 5198)
	var price := int(XItemMarks.sell_rewards(shop_it).get("buy_items", {}).get(2530, 0))
	var stock_sp := XShopStock.spec(2, 5198)
	_check("xd_shop_f21_req50_price120_stock1",
		div20.is_empty() and div21.size() == 1 and int(div21[0][1]) == 5198
		and int(rec.get("meta", {}).get("req_level", 0)) == 50
		and int(rec.get("atypeId", 0)) == 12
		and price == 120 and int(stock_sp.get("max", 0)) == 1,
		[div20.size(), div21, rec.get("meta", {}).get("req_level"), rec.get("atypeId"), price, stock_sp])

	# 穿戴门槛（49 不可穿，50 可穿，含原不能穿轻甲的角色如 6 吕布）、白板归零、命中+30%、暴击+25%、闪避不变、无元素增幅
	var inst := XGear.create("armor", 5198, s)
	var eff_p := XTianqiGear.effective_params(inst)
	var zero_p := eff_p.size() == 8 and eff_p.all(func(v): return _near(float(v), 0.0))
	s.add_actor(6)  # 吕布（检查非轻甲职业也能穿神武 atype=12）
	var a: XActor = s.actor(6)
	_clear_equips(a)
	a.change_level(49)
	var can49 := a.can_equip(inst)
	a.change_level(50)
	var can50 := a.can_equip(inst)
	var bare_mhp := a.mhp
	var bare_atk := a.atk
	var bare_hit := a.hit
	var bare_cri := a.cri
	var bare_eva := a.eva
	var bare_own1 := XDamage.own_bonus(a, 1)
	_equip_slot(a, 17, inst)
	var stat_ok := _near(a.mhp, bare_mhp) and _near(a.atk, bare_atk) \
		and _near(a.hit - bare_hit, 0.30) and _near(a.cri - bare_cri, 0.25) \
		and _near(a.eva, bare_eva) and _near(XDamage.own_bonus(a, 1), bare_own1)
	_check("xd_zero_whiteboard_hit30_cri25_no_eva_any_class",
		zero_p and not can49 and can50 and stat_ok,
		[zero_p, can49, can50, [a.mhp, bare_mhp], [a.atk, bare_atk], [a.hit - bare_hit, a.cri - bare_cri, a.eva - bare_eva], XDamage.own_bonus(a, 1) - bare_own1])

	# State 1223 改写＋战斗内开战挂状态（保留 SV_TZ01 变身外观，前 3 回合全伤 +20% 爆伤 +25%，第 4 回合起常驻全伤 +8%）
	var st1223 := XDB.rec("States", 1223)
	var has_costume := (st1223.get("effects", []) as Array).any(func(ef): return str(ef.get("op", "")) == "costume_image" and str(ef.get("image", "")) == "SV_TZ01")
	_check("xd_state1223_clean_and_costume",
		(st1223.get("traits", []) as Array).is_empty()
		and not str(st1223.get("note", "")).to_lower().contains("passiveharmri")
		and has_costume and int(st1223.get("autoRemovalTiming", -1)) == 0,
		[st1223.get("traits"), has_costume, st1223.get("autoRemovalTiming")])

	# 进战斗检验 StartPushState1223、变身外观、回合 1/3 vs 回合 4/6 伤害与爆伤
	a.recover_all()
	s.party.assign([6])
	s.battle_slots = [6, 0, 0, 0, 0]
	var logic := XBattleLogic.new()
	logic.setup(1, s)
	var has_st := a.state_ids.has(1223)
	var look := XAppearance.battler_key(a)
	var rate_atk := a.param_rate(2)
	var dummy := XEnemy.new()
	dummy.setup(1, 0)
	var sk := _synth_skill(1, 1)
	var prev_deck := XTianqiElements.DECK
	XTianqiElements.DECK = false
	# 对照基线：暂时移除 1223 取裸伤害与裸 criticalIf
	a.remove_state(1223)
	a.refresh_passive()
	var base_res := XDamage.calculate(sk, a, dummy, {"rawValue": 1000.0, "variance": false, "preview": true, "critical": false, "mode": "physical", "kind": "fixed", "battleRound": 1})
	var base_v := float(base_res.value)
	var base_cif := float(base_res.breakdown.criticalIf)
	a.add_state(1223)
	a.refresh_passive()
	var r1 := XDamage.calculate(sk, a, dummy, {"rawValue": 1000.0, "variance": false, "preview": true, "critical": false, "mode": "physical", "kind": "fixed", "battleRound": 1})
	var r3 := XDamage.calculate(sk, a, dummy, {"rawValue": 1000.0, "variance": false, "preview": true, "critical": false, "mode": "physical", "kind": "fixed", "battleRound": 3})
	var r4 := XDamage.calculate(sk, a, dummy, {"rawValue": 1000.0, "variance": false, "preview": true, "critical": false, "mode": "physical", "kind": "fixed", "battleRound": 4})
	var r6 := XDamage.calculate(sk, a, dummy, {"rawValue": 1000.0, "variance": false, "preview": true, "critical": false, "mode": "physical", "kind": "fixed", "battleRound": 6})
	var r1_crit := XDamage.calculate(sk, a, dummy, {"rawValue": 1000.0, "variance": false, "preview": true, "critical": true, "mode": "physical", "kind": "fixed", "battleRound": 1})
	var r4_crit := XDamage.calculate(sk, a, dummy, {"rawValue": 1000.0, "variance": false, "preview": true, "critical": true, "mode": "physical", "kind": "fixed", "battleRound": 4})
	XTianqiElements.DECK = prev_deck
	var ratio1 := float(r1.value) / base_v if base_v > 0.0 else 0.0
	var ratio3 := float(r3.value) / base_v if base_v > 0.0 else 0.0
	var ratio4 := float(r4.value) / base_v if base_v > 0.0 else 0.0
	var ratio6 := float(r6.value) / base_v if base_v > 0.0 else 0.0
	var dc1 := float(r1.breakdown.criticalIf) - base_cif
	var dc3 := float(r3.breakdown.criticalIf) - base_cif
	var dc4 := float(r4.breakdown.criticalIf) - base_cif
	var cr_ratio1 := float(r1_crit.value) / float(r1.value) if float(r1.value) > 0.0 else 0.0
	var cr_ratio4 := float(r4_crit.value) / float(r4.value) if float(r4.value) > 0.0 else 0.0
	_check("xd_battle_costume_and_2phase_damage",
		has_st and look == "SV_TZ01" and _near(rate_atk, 1.0)
		and _near(ratio1, 1.20, 0.01) and _near(ratio3, 1.20, 0.01)
		and _near(ratio4, 1.08, 0.01) and _near(ratio6, 1.08, 0.01)
		and _near(dc1, 0.25, 0.005) and _near(dc3, 0.25, 0.005) and _near(dc4, 0.0, 0.005)
		and _near(cr_ratio1 - cr_ratio4, 0.25, 0.02),
		[has_st, look, rate_atk, [ratio1, ratio3, ratio4, ratio6], [dc1, dc3, dc4], [cr_ratio1, cr_ratio4]])

	# 审查 R1 P2-1：真实死亡／复活（add_state(1)＝die 清状态，remove_state(1)＝复活）后破虚不丢；回合数按自然回合接着算
	var prev_deck2 := XTianqiElements.DECK
	XTianqiElements.DECK = false  # 与上面基线同口径
	logic.turn = 5
	XStateEffects.battle_turn = 5
	a.hp = 0.0
	a.add_state(1)
	var dead_has := a.state_ids.has(1) and a.state_ids.has(1223)
	a.remove_state(1)
	a.refresh_passive()
	var rv_alive := not a.state_ids.has(1) and a.hp > 0.0
	var rv_has := a.state_ids.has(1223)
	var rv5 := XDamage.calculate(sk, a, dummy, {"rawValue": 1000.0, "variance": false, "preview": true, "critical": false, "mode": "physical", "kind": "fixed", "battleRound": 5})
	var rv_ratio := float(rv5.value) / base_v if base_v > 0.0 else 0.0
	a.hp = a.mhp  # 复活后 1 点血会触发低血量被动，回满再量，只比破虚本身
	var rv5b := XDamage.calculate(sk, a, dummy, {"rawValue": 1000.0, "variance": false, "preview": true, "critical": false, "mode": "physical", "kind": "fixed", "battleRound": 5})
	var rv_ratio_full := float(rv5b.value) / base_v if base_v > 0.0 else 0.0
	var rv_meta_ok: bool = XDB.rec("States", 1223).get("meta", {}).has("Permanent") and bool(XDB.rec("States", 1223).get("removeAtBattleEnd", false))
	XTianqiElements.DECK = prev_deck2
	logic.end_battle(0)
	var out_cleared := not a.state_ids.has(1223)
	_check("xd_state1223_survives_death_revive_and_clears_at_battle_end",
		dead_has and rv_alive and rv_has and _near(rv_ratio_full, 1.08, 0.01) and rv_meta_ok and out_cleared,
		[dead_has, rv_alive, rv_has, [rv_ratio, rv_ratio_full], rv_meta_ok, out_cleared])


func _test_ev054_custom_param_fix() -> void:
	var s := _tianqi_state(28)
	var a: XActor = s.actor(s.party[0])
	a.change_level(80)
	var bad := []
	for wid in EV054_WEAPONS:
		var w := XGear.template("weapon", int(wid))
		var c2 := a.custom_param(w, 2)
		var c4 := a.custom_param(w, 4)
		if not (_near(c2, 0.0) and _near(c4, 0.0)):
			bad.append({"id": wid, "c2": c2, "c4": c4})
	_check("ev054_7_weapons_no_custom_param_in_tq", bad.is_empty(), bad)


func _test_rollbacks() -> void:
	var s := _tianqi_state(13)
	var a: XActor = s.actor(s.party[0])
	a.change_level(80)
	_clear_equips(a)

	# 1) YONGZHE_PLAN_C = false
	XTianqiGear.YONGZHE_PLAN_C = false
	var rb_fab13 := XTianqiSecrets.ev54_tab_goods(s, "fabao")
	var rb_yz := XDB.rec("Armors", 4543)
	var rb_yz_price := int(XItemMarks.sell_rewards(XItemMarks.shop_rec(2, 4543)).get("buy_items", {}).get(2530, 0))
	var rb_yz_stock := XShopStock.spec(2, 4543)
	var rb_yz_aura := XTianqiAffixRoll.general_artifact(XGear.template("armor", 4543))
	XTianqiGear.YONGZHE_PLAN_C = true
	_check("rollback_yongzhe_plan_c",
		rb_fab13.any(func(g): return int(g[0]) == 2 and int(g[1]) == 4543)
		and int(rb_yz.get("meta", {}).get("req_level", 0)) == 35
		and rb_yz_price == 100 and rb_yz_stock.is_empty() and rb_yz_aura,
		[rb_fab13.size(), rb_yz.get("meta", {}).get("req_level"), rb_yz_price, rb_yz_stock, rb_yz_aura])

	# 2) EFABAO_PLAN_A = false
	XTianqiGear.EFABAO_PLAN_A = false
	var rb_4544 := XGear.template("armor", 4544)
	rb_4544["level"] = 99
	var rb_4544_q := XQuality.legacy(rb_4544)
	var rb_4544_atk := XTianqiGear.fabao_param(rb_4544, 2)
	var rb_4544_mat := XTianqiGear.fabao_param(rb_4544, 4)
	XTianqiGear.EFABAO_PLAN_A = true
	_check("rollback_efabao_plan_a",
		rb_4544_q == 12 and rb_4544_atk > 1700.0 and _near(rb_4544_atk, rb_4544_mat, 1.0),
		[rb_4544_q, rb_4544_atk, rb_4544_mat])

	# 3) EFABAO_STRIP_SHIELD = false
	XTianqiGear.EFABAO_STRIP_SHIELD = false
	var rb_4546 := XGear.template("armor", 4546)
	_equip_slot(a, 13, rb_4546)
	var rb_sb := a.shield_effect_bonus()
	_equip_slot(a, 13, null)
	XTianqiGear.EFABAO_STRIP_SHIELD = true
	_check("rollback_strip_shield", _near(rb_sb, 1.5), rb_sb)

	# 4) XIANDAO_POXU = false
	XTianqiGear.XIANDAO_POXU = false
	var rb_5198 := XDB.rec("Armors", 5198)
	var rb_5198_price := int(XItemMarks.sell_rewards(XItemMarks.shop_rec(2, 5198)).get("buy_items", {}).get(2530, 0))
	var rb_5198_stock := XShopStock.spec(2, 5198)
	var rb_st1223 := XDB.rec("States", 1223)
	XTianqiGear.XIANDAO_POXU = true
	_check("rollback_xiandao_pouxu",
		int(rb_5198.get("atypeId", 0)) == 2 and rb_5198_price == 30
		and int(rb_5198_stock.get("max", 0)) == 5
		and (rb_st1223.get("traits", []) as Array).size() == 8
		and str(rb_st1223.get("note", "")).contains("<passiveHarmRi:125>"),
		[rb_5198.get("atypeId"), rb_5198_price, rb_5198_stock, (rb_st1223.get("traits", []) as Array).size()])

	# 5) XActor.EV054_NO_CUSTOM_PARAM = false
	XActor.EV054_NO_CUSTOM_PARAM = false
	var rb_w92 := a.custom_param(XGear.template("weapon", 92), 2)
	XActor.EV054_NO_CUSTOM_PARAM = true
	_check("rollback_ev054_custom_param", _near(rb_w92, 2400.0), rb_w92)


func _test_xiyou_zero_change() -> void:
	var x := _legacy_state()
	var a: XActor = x.actor(1)
	a.change_level(80)
	_clear_equips(a)

	var xy_4543 := XDB.rec("Armors", 4543)
	var xy_4543_price := int(XItemMarks.sell_rewards(XItemMarks.shop_rec(2, 4543)).get("buy_items", {}).get(2530, 0))
	var xy_4543_stock := XShopStock.spec(2, 4543)
	var xy_4544 := XDB.rec("Armors", 4544)
	var xy_4546 := XGear.template("armor", 4546)
	_equip_slot(a, 13, xy_4546)
	var xy_sb := a.shield_effect_bonus()
	_equip_slot(a, 13, null)

	var xy_5198 := XDB.rec("Armors", 5198)
	var xy_5198_price := int(XItemMarks.sell_rewards(XItemMarks.shop_rec(2, 5198)).get("buy_items", {}).get(2530, 0))
	var xy_5198_stock := XShopStock.spec(2, 5198)
	var xy_st1223 := XDB.rec("States", 1223)
	var xy_w92 := a.custom_param(XGear.template("weapon", 92), 2)
	var xy_w2021 := a.custom_param(XGear.template("weapon", 2021), 2)

	_check("xiyou_zero_change_all",
		XQuality.legacy(xy_4543) == 12 and int(xy_4543.get("meta", {}).get("req_level", 0)) == 35
		and xy_4543_price == 100 and xy_4543_stock.is_empty()
		and _near(float(xy_4543.get("yep", {}).get("elementAmplify", {}).get("1", 0.0)), 5.0)
		and XQuality.legacy(xy_4544) == 12
		and _near(xy_sb, 1.5)
		and int(xy_5198.get("atypeId", 0)) == 2 and xy_5198_price == 30
		and int(xy_5198_stock.get("max", 0)) == 5
		and (xy_st1223.get("traits", []) as Array).size() == 8
		and str(xy_st1223.get("note", "")).contains("<passiveHarmRi:125>")
		and _near(xy_w92, 2400.0) and _near(xy_w2021, 800.0),
		[xy_4543_price, xy_4543_stock, XQuality.legacy(xy_4544), xy_sb, xy_5198_price, xy_5198_stock, xy_w92, xy_w2021])


func _frames(n := 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _take_shots(out_dir: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_viewport().size = Vector2i(1280, 720)
	var old_skin := XUiSkin.ENABLED
	XUiSkin.ENABLED = true
	var specs := [
		[13, "fabao", 4544, "01_ev54_fabao_f13_planA.png"],
		[13, "fabao", 4546, "02_ev54_fabao_4546_no_shield.png"],
		[28, "fabao", 4543, "03_ev54_fabao_f28_yongzhe_planC.png"],
		[21, "divine", 5198, "04_ev54_divine_f21_xiandao_pouxu.png"],
	]
	for sp in specs:
		var fl := int(sp[0])
		var tab := str(sp[1])
		var want_id := int(sp[2])
		var fn := str(sp[3])
		var s := _tianqi_state(fl)
		s.gain_item(2530, 999)
		s.gold = 999999
		var goods := XTianqiSecrets.ev54_tab_goods(s, tab)
		var sel := 0
		for i in goods.size():
			if int(goods[i][1]) == want_id:
				sel = i
				break
		XShopStock.set_context(4, 54)
		XShopStock.apply_group(s, XTianqiSecrets.EV54_STOCK_GROUP)
		var grp := XShopStock.open(s)
		var shop := XShop.new()
		shop.setup(goods, true, grp)
		add_child(shop)
		await _frames(6)
		shop._buy_index = sel
		shop._refresh()
		await _frames(6)
		var img := get_viewport().get_texture().get_image()
		if img != null:
			var err := img.save_png(out_dir.path_join(fn))
			print("SHOT ", fn, " err=", err, " size=", img.get_size())
		shop.queue_free()
		XShopStock.close_policy()
		XShopStock.shop_context = {}
		await _frames(3)
	XUiSkin.ENABLED = old_skin
