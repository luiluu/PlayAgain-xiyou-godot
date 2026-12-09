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
	XTianqiBase.clear_cache()
	XTianqiBrand.clear_cache()
	XTianqiBrandRealm.ENABLED = true
	XTianqiBrandRealm.LINKS_ENABLED = true
	XTianqiBrandRealm.DAOFA_ENABLED = true
	_check("t681.default_switches", XTianqiBrandRealm.ENABLED and XTianqiBrandRealm.LINKS_ENABLED and XTianqiBrandRealm.DAOFA_ENABLED)
	_test_daofa_learn_and_pin()
	_test_daofa_nine_effects()
	_test_links_ten_hooks()
	_test_rollback_and_xiyou()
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
	# 8) 连击：普攻几率追加 1 击，且受 XTianqiLedger.take_extra 每回合最多多动 1 次约束
	_setr(a, 6)
	a.zhenqi.daofa.clear()
	a.zhenqi.daofaStages = {}
	_grant_daofa(a, "lianji", 1)
	_pick_all(a, {6: "wentian"})
	var triggered := 0
	var capped_blocked := false
	for t_idx in range(1, 30):
		logic.turn = t_idx
		var llogs := XTianqiBrandRealm.lianji_followup(logic, a, a.attack_skill(), foe)
		if not llogs.is_empty():
			triggered += 1
			# 同回合已用掉唯一额外行动预算，再试必被拦
			var llogs2 := XTianqiBrandRealm.lianji_followup(logic, a, a.attack_skill(), foe)
			if llogs2.is_empty():
				capped_blocked = true
			break
	_check("daofa.lianji_followup_and_budget", triggered == 1 and capped_blocked, [triggered, capped_blocked])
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
