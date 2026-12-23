extends Node
## 【小A·T681】T013 3C 天启篇道法本体＋剩余 10 条境支联动（含 2K 劫印补接）专项测试：
## 1. 道法表、悟道法流程（不染/砥柱/迎劫、三选一／清心五选一、世界流钉住读档不变、不可重选、破境直跳）。
## 2. 9 种天启篇道法（连击／分神／灵台／本命兵／灵根／回春／金身／破甲／护法）含真形前 50%／起 100%／锋骨／问天。
## 3. 10 条境支联动实战接线（涤尘／清心／映元／锋骨／回澜／积沙／照形／劫印／逆鳞／问天）。
## 4. 独立回退开关（DAOFA_ENABLED／LINKS_ENABLED）与西游档零改动。

const XIAOYAO := 1
const LVSIJI := 2

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	XMessageBox.auto = true
	seed(20261209)
	XTianqiAttackLine.LIANJI = false  # T863 起连击改成普攻攻击次数 +1（xiyou_tianqi_attack_line 测）；这里测关掉以后的几率追加
	XTianqiBase.clear_cache()
	XTianqiBrand.clear_cache()
	XTianqiBrandRealm.ENABLED = true
	XTianqiBrandRealm.LINKS_ENABLED = true
	XTianqiBrandRealm.DAOFA_ENABLED = true
	_check("t681.default_switches", XTianqiBrandRealm.ENABLED and XTianqiBrandRealm.LINKS_ENABLED and XTianqiBrandRealm.DAOFA_ENABLED and XTianqiBrandRealm.LIANJI_INDEPENDENT_T791 and XTianqiBrandRealm.YINGYUAN_ONCE_T791)
	_test_daofa_learn_and_pin()
	_test_daofa_nine_effects()
	_test_lianji_from_slot()
	_test_yingyuan_once()
	_test_links_ten_hooks()
	_test_rollback_and_xiyou()
	_test_p2_1_table_driven()
	_test_p2_3_switch_matrix()
	_test_p3_fixes()
	XTianqiBrand.clear_cache()
	XTianqiBrand.ENABLED = true
	XTianqiLedger.NINE_OFF = true
	XTianqiBrandRealm.ENABLED = true
	XTianqiBrandRealm.LINKS_ENABLED = true
	XTianqiBrandRealm.DAOFA_ENABLED = true
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _state(tianqi := true) -> XState:
	var w := XTianqiSkills.ids(XTier.WEAK, true).filter(func(id): return id != LVSIJI)
	var lineup := [XIAOYAO, LVSIJI, w[0], w[1], w[2]]
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", lineup)
		XTianqi.take_pending()
	else:
		s = XState.new()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = XTianqi.HALL_MAP
	XState.current = s
	return s


func _setr(a: XActor, realm: int, brand := -1) -> void:
	XZhenqi.data(a)
	a.zhenqi["brand_realm"] = realm
	a.zhenqi["brand"] = XTianqiBrand.node_of(realm) if brand < 0 else brand
	a.zhenqi["brand_carved"] = 1
	a.zhenqi.erase(XTianqiBrandRealm.KEY)
	a.param_mark_dirty()


func _pick_all(a: XActor, keys: Dictionary) -> void:
	var bb := {}
	for r in keys:
		bb[str(r)] = str(keys[r])
	XZhenqi.data(a)[XTianqiBrandRealm.KEY] = bb
	a.param_mark_dirty()


func _grant_daofa(a: XActor, key: String, slot_r: int, spec_val: int = 0) -> void:
	var d := XZhenqi.data(a)
	d.daofa[key] = 1
	if not d.get("daofaStages") is Dictionary:
		d.daofaStages = {}
	d.daofaStages[key] = slot_r
	if not d.get("spec") is Dictionary:
		d.spec = {}
	var special := key == "benming" or key == "linggen"
	if special:
		d.spec[key] = spec_val
	var sk_key := "daofa:" + key + (":%d" % spec_val if special else "")
	XZhenqi.learn_key(a, sk_key)
	a.param_mark_dirty()
	XZhenqi.refresh_rewards(a)


func _test_daofa_learn_and_pin() -> void:
	var s := _state(true)
	var a: XActor = s.actors[XIAOYAO]
	_setr(a, 0)
	_check("daofa.slots_realm0_empty", XTianqiBrandRealm.pending_daofa_slots(a, s).is_empty())
	# 打赢不染(1)心魔 -> branch_pick(from_trial=true) -> 选清心 -> 自动直跳 daofa_pick 且 5 选 1
	_setr(a, 0)
	XZhenqi.trial_done = {"actorId": a.actor_id, "target": 1, "won": true, "brand": true}
	var te := XZhenqi.menu(s, {"page": "trial_end"})
	_check("daofa.trial_to_branch", XTianqiBrand.realm(a) == 1 and str(te.get("next", {}).get("page", "")) == "branch_pick" and bool(te.next.get("from_trial", false)), te)
	var bs := XZhenqi.menu(s, {"page": "branch_set", "id": a.actor_id, "r": 1, "k": "qingxin", "from_trial": true})
	_check("daofa.trial_branch_to_daofa", str(bs.get("next", {}).get("page", "")) == "daofa_pick" and int(bs.next.get("r", 0)) == 1, bs)
	var dp := XZhenqi.menu(s, bs.next)
	_check("daofa.qingxin_5_choices", dp.options.size() == 6, dp.options.size())  # 5 候选 + 稍后再选
	var roll1: Dictionary = a.zhenqi.get(XTianqiBrandRealm.DAOFA_ROLL_KEY, {}).duplicate(true)
	var roll2 := XTianqiBrandRealm.daofa_roll(s, a, 1)
	_check("daofa.pin_same_in_session", roll1.get("choices", []) == roll2.get("choices", []), [roll1, roll2])
	# 经 XZhenqi.from_save 读档后候选与 random_spec 保持不变
	var reloaded := XZhenqi.from_save(a.zhenqi.duplicate(true))
	a.zhenqi = reloaded
	var roll3 := XTianqiBrandRealm.daofa_roll(s, a, 1)
	_check("daofa.pin_after_save_load", roll1.get("choices", []) == roll3.get("choices", []) and roll1.get("random_spec", {}) == roll3.get("random_spec", {}), [roll1, roll3])
	# 不选候选里的项失败
	_check("daofa.reject_unrolled", XTianqiBrandRealm.choose_daofa(s, a, 1, "nonexistent") != "")
	# 选定第一个候选，不可重选
	var pick0 := str(roll3.choices[0])
	var err0 := XTianqiBrandRealm.choose_daofa(s, a, 1, pick0, 0, "random")
	_check("daofa.choose_slot1_ok", err0 == "" and XTianqiBrandRealm.has_tianqi_daofa(a, pick0, s) and XTianqiBrandRealm.pending_daofa_slots(a, s).is_empty(), err0)
	_check("daofa.no_repick", XTianqiBrandRealm.choose_daofa(s, a, 1, pick0, 0, "random") != "")
	# 铸骨(2)不出新槽；砥柱(3)出第 2 个槽；迎劫(5)出第 3 个槽；非清心为 3 选 1
	_setr(a, 2)
	_pick_all(a, {1: "dichen"})
	_check("daofa.realm2_no_slot", XTianqiBrandRealm.pending_daofa_slots(a, s).is_empty())
	_setr(a, 3)
	_pick_all(a, {1: "dichen"})
	var r3 := XTianqiBrandRealm.daofa_roll(s, a, 3)
	_check("daofa.default_3_choices", (r3.get("choices", []) as Array).size() == 3 and not (r3.choices as Array).has(pick0), r3)
	var pick1 := str(r3.choices[0])
	_check("daofa.choose_slot3_ok", XTianqiBrandRealm.choose_daofa(s, a, 3, pick1, 0, "random") == "")
	_setr(a, 5)
	_pick_all(a, {1: "dichen"})
	var r5 := XTianqiBrandRealm.daofa_roll(s, a, 5)
	var pick2 := str(r5.choices[0])
	_check("daofa.choose_slot5_ok", XTianqiBrandRealm.choose_daofa(s, a, 5, pick2, 0, "random") == "" and XTianqiBrandRealm.active_daofas(a, s).size() == 3)
	# 逆命(6)且已满 3 个不再出槽
	_setr(a, 6)
	_check("daofa.max3_capped", XTianqiBrandRealm.pending_daofa_slots(a, s).is_empty())
	# 人物闭关页显示道法入口
	var ap := XZhenqi.menu(s, {"page": "actor", "id": a.actor_id})
	var alabels: Array = ap.get("options", []).map(func(o): return str(o.label))
	_check("daofa.actor_menu_entry", alabels.any(func(l): return l.begins_with("道法（已悟 3/3")), alabels)


func _test_daofa_nine_effects() -> void:
	var s := _state(true)
	var a: XActor = s.actors[XIAOYAO]
	var ally: XActor = s.actors[LVSIJI]
	var enemy := XEnemy.new().setup(1, 0, 100.0)
	enemy.mhp = 100000.0
	enemy.hp = 100000.0
	# 1) 本命兵：真形前 +5%、真形起 +10%、锋骨 +15%、锋骨+问天 +19%，且剥原版 WPNM +333%
	var wtype := 1
	var wp := {"kind": "weapon", "id": 14, "wtypeId": wtype, "etypeId": 1, "name": "测试匕首", "params": [0, 0, 10, 0, 0, 0, 0, 0], "traits": [], "note": "", "meta": {}}
	_setr(a, 3)  # 真形前（半额 50%）
	_grant_daofa(a, "benming", 1, wtype)
	a.equips = [wp]
	_check("daofa.benming_half", is_equal_approx(XTianqiBrandRealm.daofa_skill_add(a, enemy, 1), 0.05), [XTianqiBrandRealm.daofa_skill_add(a, enemy, 1), wp.get("kind"), wp.get("wtypeId"), a.equip_list().size(), a.zhenqi.get("spec"), XTianqiBrandRealm.active_daofas(a)])
	_setr(a, 4)  # 真形起（全额 100%）
	_check("daofa.benming_full", is_equal_approx(XTianqiBrandRealm.daofa_skill_add(a, enemy, 1), 0.10), XTianqiBrandRealm.daofa_skill_add(a, enemy, 1))
	_setr(a, 6)
	_pick_all(a, {2: "fenggu"})
	_check("daofa.benming_fenggu", is_equal_approx(XTianqiBrandRealm.daofa_skill_add(a, enemy, 1), 0.15), XTianqiBrandRealm.daofa_skill_add(a, enemy, 1))
	_pick_all(a, {2: "fenggu", 6: "wentian"})
	_check("daofa.benming_fenggu_wentian", is_equal_approx(XTianqiBrandRealm.daofa_skill_add(a, enemy, 1), 0.19), XTianqiBrandRealm.daofa_skill_add(a, enemy, 1))
	# skill_view 已剥原版 <passiveWPNM01:333%>
	var bm_sk := XDB.rec("Skills", XZhenqi.skill_key("daofa:benming:1"))
	var bm_view := XZhenqi.skill_view(bm_sk, a)
	_check("daofa.benming_strip_legacy", not str(bm_view.note).contains("passiveWPNM") and str(bm_view.note).contains("+19%"), bm_view.note)
	# 2) 灵根：真形前 +5%、全额 +10%、问天 +13%，进 frame.elementAdd 且剥原版 ELUP +500%
	_setr(a, 3)
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "linggen", 1, 2)  # 火=2
	var fr := {"elementAdd": {}}
	XTianqiBrandRealm.apply_daofa_element_add(a, enemy, 1, fr)
	_check("daofa.linggen_half", is_equal_approx(float(fr.elementAdd.get("2", 0.0)), 0.05), fr)
	_setr(a, 6)
	_pick_all(a, {6: "wentian"})
	fr = {"elementAdd": {}}
	XTianqiBrandRealm.apply_daofa_element_add(a, enemy, 1, fr)
	_check("daofa.linggen_wentian", is_equal_approx(float(fr.elementAdd.get("2", 0.0)), 0.13), fr)
	var lg_view := XZhenqi.skill_view(XDB.rec("Skills", XZhenqi.skill_key("daofa:linggen:2")), a)
	_check("daofa.linggen_strip_legacy", not str(lg_view.note).contains("passiveELUP") and str(lg_view.note).contains("+13%"), lg_view.note)
	# 3) 回春 + 4) 金身
	_setr(a, 6)
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "huichun", 1)
	_grant_daofa(a, "jinshen", 3)
	_pick_all(a, {3: "jisha"})  # 无回澜、无问天
	var heal_sk := {"id": 999901, "name": "测试治疗", "stypeId": 1, "scope": 7, "hitType": 0, "damage": {"type": 3, "elementId": 0, "formula": "1000", "variance": 0, "critical": false}}
	_check("daofa.huichun_mult", is_equal_approx(XTianqiBrandRealm.heal_out_mult(a, heal_sk), 1.10), XTianqiBrandRealm.heal_out_mult(a, heal_sk))
	_pick_all(a, {3: "huilan", 6: "wentian"})  # 回春 13% + 回澜 6% = 19%
	_check("daofa.huichun_plus_huilan_wentian", is_equal_approx(XTianqiBrandRealm.heal_out_mult(a, heal_sk), 1.19), XTianqiBrandRealm.heal_out_mult(a, heal_sk))
	a.shield = 0.0
	XImportedBalance.set_acting(null)
	a.add_shield(1000.0)
	_check("daofa.jinshen_wentian_shield", is_equal_approx(a.shield, 1260.0), a.shield)  # 20% × 1.3 = 26%
	# 5) 破甲：普通怪 -10% (0.90)、首领减半 -5% (0.95)、问天 -13% / 首领 -6%
	_setr(a, 6)
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "pojia", 1)
	_pick_all(a, {6: "nilin"})
	XZhenqi.pojia_actor = a
	var boss := XEnemy.new().setup(1, 0, 100.0)
	boss.horseman = {"knight": true}
	_check("daofa.pojia_normal_10", is_equal_approx(XZhenqi.pojia_rate(enemy), 0.90), XZhenqi.pojia_rate(enemy))
	_check("daofa.pojia_boss_half_5", is_equal_approx(XZhenqi.pojia_rate(boss), 0.95), XZhenqi.pojia_rate(boss))
	_pick_all(a, {6: "wentian"})
	_check("daofa.pojia_wentian_13_6", is_equal_approx(XZhenqi.pojia_rate(enemy), 0.87) and is_equal_approx(XZhenqi.pojia_rate(boss), 0.94), [XZhenqi.pojia_rate(enemy), XZhenqi.pojia_rate(boss)])
	XZhenqi.pojia_actor = null
	# 6) 护法（常驻承伤 -10%、问天 -13%，不叠原版 -30%）＋ 替 HP<30% 队友挡 1 次单体伤害
	_setr(a, 6)
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "hufa", 1)
	_pick_all(a, {6: "nilin"})
	var tp := XTianqiBrandRealm.taken_parts(a)
	_check("daofa.hufa_taken_10", is_equal_approx(float(tp.daofa_hufa), -0.10) and is_equal_approx(XZhenqi.hp_damage(a, 1000.0), 1000.0), tp)
	_pick_all(a, {6: "wentian"})
	_check("daofa.hufa_taken_wentian_13", is_equal_approx(float(XTianqiBrandRealm.taken_parts(a).daofa_hufa), -0.13))
	# 实战战斗测试：护法替挡、分神挡单体、连击普攻追加与每回合多动 1 次约束、灵台结转 TP
	var logic := XBattleLogic.new()
	logic.setup(1, s)
	var foe: XEnemy = logic.enemies[0]
	foe.mhp = 500000.0
	foe.hp = 500000.0
	var single_atk: Dictionary = foe.attack_skill().duplicate(true)
	single_atk["scope"] = 1
	var aoe_atk: Dictionary = foe.attack_skill().duplicate(true)
	aoe_atk["scope"] = 2
	# 护法替挡：ally 血 50% 不挡；ally 血 20% 第 1 次挡（换到 a），第 2 次不挡，全体不挡
	ally.hp = ally.mhp * 0.5
	_check("daofa.hufa_guard_high_hp_no", is_same(XTianqiBrandRealm.hufa_guard_for(logic, foe, single_atk, ally), ally))
	ally.hp = ally.mhp * 0.2
	_check("daofa.hufa_guard_aoe_no", is_same(XTianqiBrandRealm.hufa_guard_for(logic, foe, aoe_atk, ally), ally))
	var g1 = XTianqiBrandRealm.hufa_guard_for(logic, foe, single_atk, ally)
	var g2 = XTianqiBrandRealm.hufa_guard_for(logic, foe, single_atk, ally)
	_check("daofa.hufa_guard_once", is_same(g1, a) and is_same(g2, ally), [g1, g2])
	# 7) 分神：每场 1 次挡敌方单体技能，第 2 次不挡，群体不挡
	_setr(ally, 6)
	ally.zhenqi.daofa.clear()
	ally.zhenqi.daofaStages = {}
	_grant_daofa(ally, "fenshen", 1)
	ally.hp = ally.mhp
	var r_aoe := logic.apply(foe, aoe_atk, ally)
	_check("daofa.fenshen_aoe_not_blocked", not bool(r_aoe.get("fenshen_blocked", false)))
	var r_fs1 := logic.apply(foe, single_atk, ally)
	var r_fs2 := logic.apply(foe, single_atk, ally)
	_check("daofa.fenshen_block_once", bool(r_fs1.get("fenshen_blocked", false)) and bool(r_fs1.evaded) and not bool(r_fs2.get("fenshen_blocked", false)), [r_fs1.get("fenshen_blocked"), r_fs2.get("fenshen_blocked")])
	# 8) 连击（T791 独立判定）：不占「每回合最多多动 1 次」预算，预算用光后仍能连击，连击后预算仍在
	_setr(a, 6)
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "lianji", 3)
	_pick_all(a, {6: "wentian"})
	var triggered := 0
	var hits_one := false
	var budget_after := false
	for t_idx in range(1, 60):
		logic.turn = t_idx
		var llogs := XTianqiBrandRealm.lianji_followup(logic, a, a.attack_skill(), foe)
		if not llogs.is_empty():
			triggered += 1
			hits_one = llogs.filter(func(x): return x is Dictionary and bool(x.get("daofa_lianji", false))).size() == 1  # 单次行动最多 1 下
			budget_after = XTianqiLedger.take_extra(logic, a, "test.after_lianji", true)  # 连击没吃预算：再动、再释放仍拿得到
			break
	_check("daofa.lianji_independent_budget", triggered == 1 and hits_one and budget_after, [triggered, hits_one, budget_after])
	logic.turn = 70
	_check("daofa.lianji_budget_taken_extra_ok", XTianqiLedger.take_extra(logic, a, "test.first", true))
	var after_budget := 0
	for _i in range(80):  # 预算已被占满后仍能连击
		if not XTianqiBrandRealm.lianji_followup(logic, a, a.attack_skill(), foe).is_empty():
			after_budget += 1
	_check("daofa.lianji_after_budget_used", after_budget > 0, after_budget)
	# 反向：开关关掉回到原样，预算用光后一次也出不了
	XTianqiBrandRealm.LIANJI_INDEPENDENT_T791 = false
	logic.turn = 71
	XTianqiLedger.take_extra(logic, a, "test.first", true)
	var off_triggered := 0
	for _i in range(80):
		if not XTianqiBrandRealm.lianji_followup(logic, a, a.attack_skill(), foe).is_empty():
			off_triggered += 1
	XTianqiBrandRealm.LIANJI_INDEPENDENT_T791 = true
	_check("daofa.lianji_switch_off_blocked", off_triggered == 0, off_triggered)
	# 9) 灵台：战后保留 30%（问天 39%）TP、上限 50，带入下一场
	_setr(a, 6)
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "lingtai", 1)
	_pick_all(a, {6: "nilin"})  # 30%
	a.tp = 100.0
	logic.end_battle(1)
	_check("daofa.lingtai_save_30", int(a.zhenqi.get(XTianqiBrandRealm.DAOFA_TP_KEY, -1)) == 30 and a.tp == 0.0, [a.zhenqi.get(XTianqiBrandRealm.DAOFA_TP_KEY), a.tp])
	var logic2 := XBattleLogic.new()
	logic2.setup(1, s)
	_check("daofa.lingtai_restore_next", a.tp >= 30.0 and not a.zhenqi.has(XTianqiBrandRealm.DAOFA_TP_KEY), a.tp)
	# 上限 50 验证（TP 200 × 30% = 60 -> 夹到 50）
	a.tp = 200.0
	logic2.end_battle(1)
	_check("daofa.lingtai_cap_50", int(a.zhenqi.get(XTianqiBrandRealm.DAOFA_TP_KEY, -1)) == 50, a.zhenqi.get(XTianqiBrandRealm.DAOFA_TP_KEY))


func _roll_has_lianji(s: XState, a: XActor, slot: int) -> bool:
	a.zhenqi.erase(XTianqiBrandRealm.DAOFA_ROLL_KEY)
	var roll := XTianqiBrandRealm.daofa_roll(s, a, slot)
	return (roll.get("choices", []) as Array).has("lianji")


## T791：from_slot=3，境 1 那格永远掷不出连击，境 3、5 照常随机、不保底；开关关则回到不限
func _test_lianji_from_slot() -> void:
	var s := _state(true)
	var a: XActor = s.actors[XIAOYAO]
	_setr(a, 5)
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	var in1 := 0
	var in3 := 0
	var in5 := 0
	var miss3 := 0
	var miss5 := 0
	for _i in range(150):
		if _roll_has_lianji(s, a, 1):
			in1 += 1
		if _roll_has_lianji(s, a, 3):
			in3 += 1
		else:
			miss3 += 1
		if _roll_has_lianji(s, a, 5):
			in5 += 1
		else:
			miss5 += 1
	_check("daofa.lianji_never_slot1", in1 == 0, in1)
	_check("daofa.lianji_slot3_5_random", in3 > 0 and in5 > 0 and miss3 > 0 and miss5 > 0, [in3, in5, miss3, miss5])
	XTianqiBrandRealm.LIANJI_INDEPENDENT_T791 = false
	var off1 := 0
	for _i in range(150):
		if _roll_has_lianji(s, a, 1):
			off1 += 1
	XTianqiBrandRealm.LIANJI_INDEPENDENT_T791 = true
	_check("daofa.lianji_slot1_switch_off", off1 > 0, off1)
	# 已学连击的档（含境 1 格学的）照样生效
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "lianji", 1)
	_check("daofa.lianji_learned_slot1_active", XTianqiBrandRealm.has_tianqi_daofa(a, "lianji", s))


## T791：映元每次行动最多回 1 次蓝，再动（新行动）再回一次
func _test_yingyuan_once() -> void:
	var s := _state(true)
	var a: XActor = s.actors[XIAOYAO]
	_setr(a, 6)
	_pick_all(a, {1: "yingyuan"})
	var logic := XBattleLogic.new()
	logic.setup(1, s)
	var fire_sk := {"id": 999904, "name": "测火", "stypeId": 1, "scope": 1, "damage": {"type": 1, "elementId": 2}}
	var gains := []
	XTianqiBrand.act_begin(logic)
	for e in logic.enemies:  # 多目标多段：同一次行动全弱点
		for _h in range(5):
			a.mp = 100.0
			var r := {"missed": false, "evaded": false, "hp": 500.0}
			XTianqiElements.after_apply(logic, a, fire_sk, e, r, {"tianqiKind": "weak", "element": 2, "resistance": 1.5})
			gains.append(a.mp - 100.0)
	var total := 0.0
	for g in gains:
		total += g
	var one := floorf(a.mmp * 0.03)
	_check("link.yingyuan_once_per_action", is_equal_approx(total, one) and gains.size() >= 5, [total, one, gains.size()])
	XTianqiBrand.act_begin(logic)  # 再动：另算一次行动
	a.mp = 100.0
	var r2 := {"missed": false, "evaded": false, "hp": 500.0}
	XTianqiElements.after_apply(logic, a, fire_sk, logic.enemies[0], r2, {"tianqiKind": "weak", "element": 2, "resistance": 1.5})
	_check("link.yingyuan_next_action_again", is_equal_approx(a.mp - 100.0, one), a.mp - 100.0)
	# T791 R1：行动末登记过，回合末独立结算（领域到期那类，不经 act）仍能回一次；回合开始同
	a.mp = 100.0
	XTianqiBrand.act_begin(logic)
	var rr1 := {"missed": false, "evaded": false, "hp": 500.0}
	XTianqiElements.after_apply(logic, a, fire_sk, logic.enemies[0], rr1, {"tianqiKind": "weak", "element": 2, "resistance": 1.5})
	logic.end_turn()
	a.mp = 100.0
	var rr2 := {"missed": false, "evaded": false, "hp": 500.0}
	XTianqiElements.after_apply(logic, a, fire_sk, logic.enemies[0], rr2, {"tianqiKind": "weak", "element": 2, "resistance": 1.5})
	_check("link.yingyuan_end_turn_clears", is_equal_approx(a.mp - 100.0, one), a.mp - 100.0)
	XTianqiBrand.act_begin(logic)
	var rr3 := {"missed": false, "evaded": false, "hp": 500.0}
	XTianqiElements.after_apply(logic, a, fire_sk, logic.enemies[0], rr3, {"tianqiKind": "weak", "element": 2, "resistance": 1.5})
	XTianqiBrand.start_turn(logic)
	a.mp = 100.0
	var rr4 := {"missed": false, "evaded": false, "hp": 500.0}
	XTianqiElements.after_apply(logic, a, fire_sk, logic.enemies[0], rr4, {"tianqiKind": "weak", "element": 2, "resistance": 1.5})
	_check("link.yingyuan_start_turn_clears", is_equal_approx(a.mp - 100.0, one), a.mp - 100.0)
	# 反向：开关关掉逐段回
	XTianqiBrandRealm.YINGYUAN_ONCE_T791 = false
	XTianqiBrand.act_begin(logic)
	var off_total := 0.0
	for _h in range(5):
		a.mp = 100.0
		var r3 := {"missed": false, "evaded": false, "hp": 500.0}
		XTianqiElements.after_apply(logic, a, fire_sk, logic.enemies[0], r3, {"tianqiKind": "weak", "element": 2, "resistance": 1.5})
		off_total += a.mp - 100.0
	XTianqiBrandRealm.YINGYUAN_ONCE_T791 = true
	_check("link.yingyuan_switch_off_per_hit", is_equal_approx(off_total, one * 5.0), off_total)


func _test_links_ten_hooks() -> void:
	var s := _state(true)
	var a: XActor = s.actors[XIAOYAO]
	var ally: XActor = s.actors[LVSIJI]
	_setr(a, 6)
	# 1) 涤尘：回合末 15% 清除 1 个有害状态（不删增益/死亡）
	_pick_all(a, {1: "dichen"})
	var logic := XBattleLogic.new()
	logic.setup(1, s)
	var cleansed := false
	for _i in range(40):
		if not a.state_ids.has(4):  # 中毒
			logic._state_add(a, 4)
		var cl := XTianqiBrandRealm.end_turn_cleanse(logic)
		if not cl.is_empty() and not a.state_ids.has(4):
			cleansed = true
			break
	_check("link.dichen_cleanse", cleansed)
	# 2) 映元：命中本层弱点系且造成正伤害回复 3% 最大魔法
	_pick_all(a, {1: "yingyuan"})
	a.mp = 100.0
	var mp0 := a.mp
	var foe: XEnemy = logic.enemies[0]
	var fire_sk := {"id": 999904, "name": "测火", "stypeId": 1, "scope": 1, "damage": {"type": 1, "elementId": 2}}
	var r_wk := {"missed": false, "evaded": false, "hp": 500.0}
	XTianqiElements.after_apply(logic, a, fire_sk, foe, r_wk, {"tianqiKind": "weak", "element": 2, "resistance": 1.5})
	var expect_gain := floorf(a.mmp * 0.03)
	_check("link.yingyuan_weak_mp", is_equal_approx(a.mp - mp0, expect_gain) and is_equal_approx(float(r_wk.get("yingyuan_mp", 0.0)), expect_gain), [a.mp - mp0, expect_gain])
	# 非弱点不回
	var mp1 := a.mp
	var r_neu := {"missed": false, "evaded": false, "hp": 500.0}
	XTianqiElements.after_apply(logic, a, fire_sk, foe, r_neu, {"tianqiKind": "neutral", "element": 2, "resistance": 1.0})
	_check("link.yingyuan_neutral_no_mp", is_equal_approx(a.mp, mp1))
	# 3) 回澜（护盾施法者侧 +6%）
	_pick_all(a, {3: "huilan"})
	ally.shield = 0.0
	XImportedBalance.set_acting(a)
	ally.add_shield(1000.0)
	XImportedBalance.set_acting(null)
	_check("link.huilan_shield_out", is_equal_approx(ally.shield, 1060.0), ally.shield)
	# 4) 积沙（技能消耗 -6%）
	_pick_all(a, {3: "jisha"})
	var cost_sk := {"id": 999905, "name": "测耗", "mpCost": 100, "tpCost": 50}
	var c_js := XTianqiAffixBattle.cost(a, cost_sk, {"mp": 100, "tp": 50})
	_check("link.jisha_cost_minus6", int(c_js.mp) == 94 and int(c_js.tp) == 47, c_js)
	# 5) 照形（非终焉级异化词条收益 +20%；终焉级 lv=3 不放大；代价不放大）
	_pick_all(a, {4: "zhaoxing"})
	var alien_eq_huaxing := {"kind": "armor", "id": 1, "atypeId": 1, "etypeId": 4, "alien": {"affix": "thrift", "tq": {"level": "huaxing"}}}
	a.equips = [alien_eq_huaxing]
	XAlienBattle.start(logic)
	var c_hx := XTianqiAlienAffix.cost(a, cost_sk, {"mp": 100, "tp": 100})
	# 化形节俭原 33%，照形 +20% -> 39% -> 剩 61
	_check("link.zhaoxing_huaxing_thrift", int(c_hx.mp) == 61, c_hx)
	# 终焉级节俭原 50%，照形不放大 -> 仍 50
	var alien_eq_zy := {"kind": "armor", "id": 2, "atypeId": 1, "etypeId": 4, "alien": {"affix": "thrift", "tq": {"level": "zhongyan"}}}
	a.equips = [alien_eq_zy]
	XAlienBattle.start(logic)
	var c_zy := XTianqiAlienAffix.cost(a, cost_sk, {"mp": 100, "tp": 100})
	_check("link.zhaoxing_finale_excluded", int(c_zy.mp) == 50, c_zy)
	# 6) 劫印（2K 符文之语数段 ×1.5：15% -> 22%）
	_pick_all(a, {5: "jieyin"})
	var rw_recs := XTianqiRunewords.all_recipes()
	var rw15 := {}
	for r in rw_recs:
		if int(r.get("pct", 0)) == 15 and str(r.get("stat_kind", "")) == "single":
			rw15 = r
			break
	var rw_wp := {"kind": "weapon", "id": 1, "wtypeId": 1, "runewords": [int(rw15.get("id", 0))], "runewordName": str(rw15.get("name", ""))}
	a.equips = [rw_wp]
	var single_sk := {"id": 999906, "name": "测单", "stypeId": 1, "scope": 1, "damage": {"type": 1, "elementId": 1}}
	var rw_m_on := XTianqiRunewords.attack_mult(a, foe, single_sk)
	_pick_all(a, {5: "yingfeng"})
	var rw_m_off := XTianqiRunewords.attack_mult(a, foe, single_sk)
	_check("link.jieyin_runeword_15_to_22", is_equal_approx(rw_m_off, 1.15) and is_equal_approx(rw_m_on, 1.22), [rw_m_off, rw_m_on])
	# 7) 逆鳞（骑士遗物代价 -30%：死亡 crit_mult 0.0->0.30、战争 taken +15%->+10.5%、瘟疫 dealt -22%->-15.4%、饥荒 heal -33%->-23.1%）
	var relic_d := XTianqiRewards.grant_relic(s, "death", false)
	var relic_w := XTianqiRewards.grant_relic(s, "war", false)
	var relic_p := XTianqiRewards.grant_relic(s, "plague", false)
	var relic_f := XTianqiRewards.grant_relic(s, "famine", false)
	_pick_all(a, {6: "nilin"})
	a.equips = [relic_d]
	_check("link.nilin_death_crit", is_equal_approx(XTianqiRewards.cri_mult(a), 0.30), XTianqiRewards.cri_mult(a))
	a.equips = [relic_w]
	XTianqiRewards.setup(logic, s)
	_check("link.nilin_war_taken", is_equal_approx(XTianqiRewards.hp_damage(logic, foe, a, 1000.0), 1105.0), XTianqiRewards.hp_damage(logic, foe, a, 1000.0))
	a.equips = [relic_p]
	XTianqiRewards.setup(logic, s)
	_check("link.nilin_plague_dealt", is_equal_approx(XTianqiRewards.hp_damage(logic, a, foe, 1000.0), 846.0), XTianqiRewards.hp_damage(logic, a, foe, 1000.0))
	a.equips = [relic_f]
	XTianqiRewards.setup(logic, s)
	_check("link.nilin_famine_heal", is_equal_approx(XTianqiRewards.hp_damage(logic, a, a, -1000.0), -769.0), XTianqiRewards.hp_damage(logic, a, a, -1000.0))
	logic.end_battle(1)


func _test_rollback_and_xiyou() -> void:
	# 独立回退开关 DAOFA_ENABLED=false
	var s := _state(true)
	var a: XActor = s.actors[XIAOYAO]
	_setr(a, 6)
	_grant_daofa(a, "jinshen", 1)
	_grant_daofa(a, "hufa", 3)
	XTianqiBrandRealm.DAOFA_ENABLED = false
	_check("rollback.daofa_off", not XTianqiBrandRealm.daofa_on(s) and XTianqiBrandRealm.daofa_shield_in_bonus(a) == 0.0 and float(XTianqiBrandRealm.taken_parts(a).daofa_hufa) == 0.0)
	_check("rollback.no_legacy_leak", XZhenqi.shield_effect_bonus(a) == 0.0 and is_equal_approx(XZhenqi.hp_damage(a, 1000.0), 1000.0) and is_equal_approx(XZhenqi.pojia_rate(), 1.0) and not str(XZhenqi.skill_view(XDB.rec("Skills", XZhenqi.skill_key("daofa:benming:1")), a).note).contains("passiveWPNM"))
	var ap_off := XZhenqi.menu(s, {"page": "actor", "id": a.actor_id})
	var labels_off: Array = ap_off.get("options", []).map(func(o): return str(o.label))
	_check("rollback.daofa_menu_hidden", not labels_off.any(func(l): return l.begins_with("道法（")), labels_off)
	XTianqiBrandRealm.DAOFA_ENABLED = true
	# 独立回退开关 LINKS_ENABLED=false：10 条境支停用，道法基础仍开
	_pick_all(a, {3: "jisha", 6: "wentian"})
	XTianqiBrandRealm.LINKS_ENABLED = false
	var c_off := XTianqiAffixBattle.cost(a, {"id": 1, "mpCost": 100, "tpCost": 50}, {"mp": 100, "tp": 50})
	_check("rollback.links_off_daofa_on", int(c_off.mp) == 100 and is_equal_approx(XTianqiBrandRealm.daofa_shield_in_bonus(a), 0.20), [c_off, XTianqiBrandRealm.daofa_shield_in_bonus(a)])
	XTianqiBrandRealm.LINKS_ENABLED = true
	# 西游档零改动：原版道法、from_save 无多余键、10 条境支不触发
	var sx := _state(false)
	var ax: XActor = sx.actors[XIAOYAO]
	var dz := XZhenqi.data(ax)
	dz.realm = 5
	dz.daofa["jinshen"] = 1
	dz.daofa["hufa"] = 1
	dz.daofa["pojia"] = 1
	XZhenqi.pojia_actor = ax
	_check("xiyou.zero_change_daofa", not XTianqiBrandRealm.daofa_on(sx) and is_equal_approx(XZhenqi.shield_effect_bonus(ax), 1.0) and is_equal_approx(XZhenqi.hp_damage(ax, 1000.0), 700.0) and is_equal_approx(XZhenqi.pojia_rate(), 0.5))
	XZhenqi.pojia_actor = null
	var save_x := XZhenqi.from_save({"qi": 100, "realm": 2, "firsts": {}, "pending": [], "daofa": {"hufa": 1}, "spec": {}})
	_check("xiyou.from_save_clean", not save_x.has(XTianqiBrandRealm.DAOFA_ROLL_KEY) and not save_x.has(XTianqiBrandRealm.DAOFA_TP_KEY) and not save_x.has(XTianqiBrandRealm.KEY), save_x.keys())
	_check("xiyou.zero_change_links", XTianqiBrandRealm.skill_cost_pct(ax) == 0 and XTianqiBrandRealm.heal_shield_out_pct(ax) == 0 and XTianqiBrandRealm.weak_hit_mp_pct(ax) == 0 and XTianqiBrandRealm.relic_cost_reduce_pct(ax) == 0)


func _set_daofa_table_field(key: String, field: String, val) -> void:
	var list: Array = XTianqiBrand.data().get("realm", {}).get("daofa", {}).get("list", [])
	for row in list:
		if row is Dictionary and str(row.get("key", "")) == key:
			(row["effect"] as Dictionary)[field] = val
			return


## T681 R1 P2-1：brand.json 四键（guard_per_battle / per_battle / extra_hits / turns）真读表，改表后行为与视图跟着变
func _test_p2_1_table_driven() -> void:
	XTianqiBrand.clear_cache()
	var s := _state(true)
	var a: XActor = s.actors[XIAOYAO]
	var ally: XActor = s.actors[LVSIJI]
	_setr(a, 6)
	_setr(ally, 6)
	_pick_all(a, {6: "nilin"})
	_pick_all(ally, {6: "nilin"})
	var logic := XBattleLogic.new()
	logic.setup(1, s)
	var foe: XEnemy = logic.enemies[0]
	foe.mhp = 500000.0
	foe.hp = 500000.0
	var single_atk: Dictionary = foe.attack_skill().duplicate(true)
	single_atk["scope"] = 1

	# 1) 护法 guard_per_battle：改表 2 -> 同场替挡 2 次、第 3 次不挡；改表 0 -> 0 次不挡
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "hufa", 1)
	_set_daofa_table_field("hufa", "guard_per_battle", 2)
	ally.hp = ally.mhp * 0.2
	var hg1 = XTianqiBrandRealm.hufa_guard_for(logic, foe, single_atk, ally)
	var hg2 = XTianqiBrandRealm.hufa_guard_for(logic, foe, single_atk, ally)
	var hg3 = XTianqiBrandRealm.hufa_guard_for(logic, foe, single_atk, ally)
	var hf_view := XZhenqi.skill_view(XDB.rec("Skills", XZhenqi.skill_key("daofa:hufa")), a)
	_check("p2_1.hufa_guard_per_battle_2", is_same(hg1, a) and is_same(hg2, a) and is_same(hg3, ally) and str(hf_view.note).contains("每场 2 次"), [hg1, hg2, hg3, hf_view.note])
	_set_daofa_table_field("hufa", "guard_per_battle", 0)
	var logic_h0 := XBattleLogic.new()
	logic_h0.setup(1, s)
	ally.hp = ally.mhp * 0.2
	_check("p2_1.hufa_guard_per_battle_0", is_same(XTianqiBrandRealm.hufa_guard_for(logic_h0, logic_h0.enemies[0], single_atk, ally), ally))

	# 2) 分神 per_battle：改表 2 -> 同场挡 2 次、第 3 次不挡；改表 0 -> 0 次不挡
	ally.zhenqi.daofa.clear()
	ally.zhenqi.daofaStages = {}
	_grant_daofa(ally, "fenshen", 1)
	ally.hp = ally.mhp
	_set_daofa_table_field("fenshen", "per_battle", 2)
	var logic_fs := XBattleLogic.new()
	logic_fs.setup(1, s)
	var f1 := logic_fs.apply(logic_fs.enemies[0], single_atk, ally)
	var f2 := logic_fs.apply(logic_fs.enemies[0], single_atk, ally)
	var f3 := logic_fs.apply(logic_fs.enemies[0], single_atk, ally)
	var fs_view := XZhenqi.skill_view(XDB.rec("Skills", XZhenqi.skill_key("daofa:fenshen")), ally)
	_check("p2_1.fenshen_per_battle_2", bool(f1.get("fenshen_blocked", false)) and bool(f2.get("fenshen_blocked", false)) and not bool(f3.get("fenshen_blocked", false)) and str(fs_view.note).contains("每场 2 次"), [f1.get("fenshen_blocked"), f2.get("fenshen_blocked"), f3.get("fenshen_blocked"), fs_view.note])
	_set_daofa_table_field("fenshen", "per_battle", 0)
	var logic_fs0 := XBattleLogic.new()
	logic_fs0.setup(1, s)
	var f0 := logic_fs0.apply(logic_fs0.enemies[0], single_atk, ally)
	_check("p2_1.fenshen_per_battle_0", not bool(f0.get("fenshen_blocked", false)))

	# 3) 连击 extra_hits：改表 2（配 100% 几率稳触发）-> 单次追加 2 击；改表 0 -> 不触发
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "lianji", 1)
	_set_daofa_table_field("lianji", "chance_pct", 100)
	_set_daofa_table_field("lianji", "extra_hits", 2)
	var logic_lj := XBattleLogic.new()
	logic_lj.setup(1, s)
	var foe_lj: XEnemy = logic_lj.enemies[0]
	foe_lj.mhp = 500000.0
	foe_lj.hp = 500000.0
	logic_lj.turn = 1
	var llogs2 := XTianqiBrandRealm.lianji_followup(logic_lj, a, a.attack_skill(), foe_lj)
	var hit_cnt := llogs2.filter(func(x): return x is Dictionary and bool(x.get("daofa_lianji", false))).size()
	var lj_view := XZhenqi.skill_view(XDB.rec("Skills", XZhenqi.skill_key("daofa:lianji")), a)
	_check("p2_1.lianji_extra_hits_2", hit_cnt == 2 and str(lj_view.note).contains("追加 2 击"), [hit_cnt, lj_view.note])
	_set_daofa_table_field("lianji", "extra_hits", 0)
	logic_lj.turn = 2
	var llogs0 := XTianqiBrandRealm.lianji_followup(logic_lj, a, a.attack_skill(), foe_lj)
	_check("p2_1.lianji_extra_hits_0", llogs0.is_empty(), llogs0.size())

	# 4) 破甲 turns：改表 4 -> 挂 2705 持续 4 回合且视图写 4 回合；改表 0 -> 不挂状态
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "pojia", 1)
	_set_daofa_table_field("pojia", "turns", 4)
	XZhenqi.pojia_actor = a
	var foe_pj := XEnemy.new().setup(1, 0, 100.0)
	foe_pj._add_state(XZhenqi.POJIA_STATE)
	var pj_view := XZhenqi.skill_view(XDB.rec("Skills", XZhenqi.skill_key("daofa:pojia")), a)
	_check("p2_1.pojia_turns_4", foe_pj.state_ids.has(XZhenqi.POJIA_STATE) and int(foe_pj.state_turns.get(XZhenqi.POJIA_STATE, 0)) == 4 and str(pj_view.note).contains("4 回合"), [foe_pj.state_turns.get(XZhenqi.POJIA_STATE), pj_view.note])
	_set_daofa_table_field("pojia", "turns", 0)
	var foe_pj0 := XEnemy.new().setup(1, 0, 100.0)
	foe_pj0._add_state(XZhenqi.POJIA_STATE)
	_check("p2_1.pojia_turns_0", not foe_pj0.state_ids.has(XZhenqi.POJIA_STATE))
	XZhenqi.pojia_actor = null
	XTianqiBrand.clear_cache()


## T681 R1 P2-3：5 个开关（Brand/Realm/Daofa/Links/NINE_OFF）全 32 种组合下，原版道法绝不漏进天启篇，西游档照旧零改动
func _test_p2_3_switch_matrix() -> void:
	var s := _state(true)
	var a: XActor = s.actors[XIAOYAO]
	_setr(a, 6)
	a.zhenqi["realm"] = 5
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_pick_all(a, {6: "nilin"})
	# 给角色挂齐会触发原版逻辑的道法（前 3 放 jinshen/pojia/hufa，再塞 benming/linggen/lianji/fenshen 检验原版拦截）
	_grant_daofa(a, "jinshen", 1)
	_grant_daofa(a, "pojia", 3)
	_grant_daofa(a, "hufa", 5)
	a.zhenqi.daofa["benming"] = 1
	a.zhenqi.daofa["linggen"] = 1
	a.zhenqi.daofa["lianji"] = 1
	a.zhenqi.daofa["fenshen"] = 1
	a.equips = []
	var enemy := XEnemy.new().setup(1, 0, 100.0)
	var sk_bm := XDB.rec("Skills", XZhenqi.skill_key("daofa:benming:1"))
	var sk_lg := XDB.rec("Skills", XZhenqi.skill_key("daofa:linggen:2"))
	var sk_pj := XDB.rec("Skills", XZhenqi.skill_key("daofa:pojia"))

	var bad := []
	for mask in range(32):
		var b_en := (mask & 1) != 0
		var r_en := (mask & 2) != 0
		var d_en := (mask & 4) != 0
		var l_en := (mask & 8) != 0
		var n_off := (mask & 16) != 0
		XTianqiBrand.ENABLED = b_en
		XTianqiBrandRealm.ENABLED = r_en
		XTianqiBrandRealm.DAOFA_ENABLED = d_en
		XTianqiBrandRealm.LINKS_ENABLED = l_en
		XTianqiLedger.NINE_OFF = n_off
		var want_daofa := b_en and r_en and d_en
		var sh := XZhenqi.shield_effect_bonus(a)
		var expect_sh := 0.20 if want_daofa else 0.0
		if not is_equal_approx(sh, expect_sh):
			bad.append("m=%d sh=%s!=%s" % [mask, str(sh), str(expect_sh)])
		var dmg := XZhenqi.hp_damage(a, 1000.0)
		if not is_equal_approx(dmg, 1000.0):
			bad.append("m=%d hufa_dmg=%s" % [mask, str(dmg)])
		XZhenqi.pojia_actor = a
		var pr := XZhenqi.pojia_rate(enemy)
		var expect_pr := 0.90 if want_daofa else 1.0
		if not is_equal_approx(pr, expect_pr):
			bad.append("m=%d pojia=%s!=%s" % [mask, str(pr), str(expect_pr)])
		XZhenqi.pojia_actor = null
		var v_bm := XZhenqi.skill_view(sk_bm, a)
		var v_lg := XZhenqi.skill_view(sk_lg, a)
		var v_pj := XZhenqi.skill_view(sk_pj, a)
		if str(v_bm.note).contains("passiveWPNM") or str(v_lg.note).contains("passiveELUP"):
			bad.append("m=%d legacy_tag_leak" % mask)
		if want_daofa != str(v_pj.note).contains("passiveATKST"):
			bad.append("m=%d pojia_tag_mismatch want=%s" % [mask, str(want_daofa)])
		if not is_equal_approx(a.attack_times_add(), 0.0):
			bad.append("m=%d legacy_lianji=%s" % [mask, str(a.attack_times_add())])
		if a.action_plus_set().has(1.0):
			bad.append("m=%d legacy_fenshen=%s" % [mask, str(a.action_plus_set())])
		# 关掉任一上级开关时直接尝试挂 2705 也不应挂上
		if not want_daofa:
			var e_chk := XEnemy.new().setup(1, 0, 100.0)
			e_chk._add_state(XZhenqi.POJIA_STATE)
			if e_chk.state_ids.has(XZhenqi.POJIA_STATE):
				bad.append("m=%d pojia_state_leak" % mask)
	XTianqiBrand.ENABLED = true
	XTianqiBrandRealm.ENABLED = true
	XTianqiBrandRealm.DAOFA_ENABLED = true
	XTianqiBrandRealm.LINKS_ENABLED = true
	XTianqiLedger.NINE_OFF = true
	_check("p2_3.all_32_switch_combos_isolated", bad.is_empty(), bad.slice(0, 8))

	# 西游档原版连击／分神不受天启隔离影响
	var sx := _state(false)
	var ax: XActor = sx.actors[XIAOYAO]
	ax.equips = []
	XZhenqi.data(ax).daofa["lianji"] = 1
	XZhenqi.data(ax).daofa["fenshen"] = 1
	_check("p2_3.xiyou_legacy_lianji_fenshen_intact", is_equal_approx(ax.attack_times_add(), 1.0) and ax.action_plus_set().has(1.0), [ax.attack_times_add(), ax.action_plus_set()])


## T681 R1 P3 顺手修验证：P3-2 连击跳过隐身敌、P3-3 敌人反应盾不吃我方回澜、P3-7 老档第 4 道法破甲剥标签
func _test_p3_fixes() -> void:
	var s := _state(true)
	var a: XActor = s.actors[XIAOYAO]
	_setr(a, 6)
	_pick_all(a, {3: "huilan", 6: "nilin"})
	# P3-2：连击换目标排除隐身敌人
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "lianji", 1)
	_set_daofa_table_field("lianji", "chance_pct", 100)
	var logic := XBattleLogic.new()
	logic.setup(1, s)
	var e_hid := XEnemy.new().setup(1, 0, 100.0)
	e_hid.hidden = true
	var e_vis := XEnemy.new().setup(1, 0, 100.0)
	e_vis.mhp = 500000.0
	e_vis.hp = 500000.0
	var e_dead := XEnemy.new().setup(1, 0, 100.0)
	e_dead.hp = 0.0
	e_dead.state_ids = [1]
	logic.enemies = [e_hid, e_vis]
	logic.turn = 1
	var llogs := XTianqiBrandRealm.lianji_followup(logic, a, a.attack_skill(), e_dead)
	var hits := llogs.filter(func(x): return x is Dictionary and bool(x.get("daofa_lianji", false)))
	_check("p3_2.lianji_skips_hidden_enemy", hits.size() == 1 and is_same(hits[0].get("target"), e_vis), hits)
	logic.enemies = [e_hid]
	logic.turn = 2
	_check("p3_2.lianji_no_visible_enemy", XTianqiBrandRealm.lianji_followup(logic, a, a.attack_skill(), e_dead).is_empty())
	XTianqiBrand.clear_cache()

	# P3-3：我方带回澜的人行动期间，敌人给自己上盾不吃 +6%
	e_vis.shield = 0.0
	XImportedBalance.set_acting(a)
	e_vis.add_shield(1000.0)
	XImportedBalance.set_acting(null)
	_check("p3_3.huilan_not_boost_enemy_shield", is_equal_approx(e_vis.shield, 1000.0), e_vis.shield)

	# P3-7：老档 4 个道法且第 4 个是破甲时，剥掉 passiveATKST2705
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "jinshen", 1)
	_grant_daofa(a, "huichun", 2)
	_grant_daofa(a, "hufa", 3)
	_grant_daofa(a, "pojia", 4)
	var v_pj4 := XZhenqi.skill_view(XDB.rec("Skills", XZhenqi.skill_key("daofa:pojia")), a)
	_check("p3_7.4th_daofa_pojia_stripped", not XTianqiBrandRealm.has_tianqi_daofa(a, "pojia", s) and not str(v_pj4.note).contains("passiveATKST"), v_pj4.note)
