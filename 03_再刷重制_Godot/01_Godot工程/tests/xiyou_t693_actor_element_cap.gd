extends Node
## 【小A·T693】角色自带元素减伤每系封顶 −10%＋伊莉雅 6269 bug 修复（Kyo 12-04 事项 98 拍 T536 拍板卡甲）：
## 1. actor_element_rate 拆出本体／职业的 0 与状态的 0，自带线（本体＋职业＋被动 passiveELEM）每系最低 0.90 再与装备一路相乘；限时免疫状态照留 0
## 2. 全 18 位压顶角色压到 0.90，命运编织者合计 0.90、孔明／西西卡 2.0 照留；伊莉雅 6269、张楚岚 5741、天蓬元帅 1100 卡面与数据一致；天启篇我方不读元素吸收
## 3. 只管天启篇，西游档零改动

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _near(a, b: float, eps := 1e-4) -> bool:
	return a != null and absf(float(a) - b) <= eps


func _state(tianqi := true) -> XState:
	var lineup := [1, 2, 3, 4, 5]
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
	s.map_id = 4
	XState.current = s
	return s


func _prep_actor(s: XState, actor_id: int, skills_to_learn: Array = []) -> XActor:
	XTianqi._joining = true
	var a := s.actor(actor_id)
	XTianqi._joining = false
	a.keep_unequippable = true
	for i in range(a.equips.size()):
		a.equips[i] = {}
	a.clear_states()
	for sid in skills_to_learn:
		if not a.skill_ids.has(int(sid)):
			a.learn_skill(int(sid))
	a.read_touch()
	a._pm_base = {}
	a.param_mark_dirty()
	a.refresh_passive()
	return a


func _put_equips(a: XActor, items: Array) -> void:
	a.keep_unequippable = true
	for i in range(a.equips.size()):
		a.equips[i] = {}
	for i in range(items.size()):
		if i < a.equips.size():
			a.equips[i] = items[i]
		else:
			a.equips.append(items[i])
	a.read_touch()
	a._pm_base = {}
	a.param_mark_dirty()
	a.refresh_passive()


func _run() -> void:
	# T848 把佛祖金身 1375 改成「承伤 −30%」、不再免疫元素；这里只借它当「限时元素免疫」样本，本进程里退回原版记录
	XTianqiSkills.data()
	XTianqiSkills._states.erase(1375)
	_test_1_all_18_capped_and_preserved()
	_test_2_multiply_gear_and_timed_state()
	_test_3_three_cards_and_actor_notes()
	_test_4_xiyou_untouched()
	var passed := 0
	for r in results:
		if r.passed:
			passed += 1
		else:
			print("FAIL %s %s" % [r.name, JSON.stringify(r.detail)])
	print("TEST_RESULT=%s" % JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit(0 if passed == results.size() else 1)


# ---- 1. 18 人压到 0.90；命运编织者 0.90、孔明／西西卡 2.0 照留 ----
func _test_1_all_18_capped_and_preserved() -> void:
	var s := _state(true)
	# 全系 12 人：0.8 档 6（荒天弟 83、小毒 84、艾琳 90、宇智波·鼬 91、云霄 100、拳一 163）、
	# 白起 80(0.75)、祈求者 149(0.7)、陈 74(0.6)、张三丰 86(0.6)、天剑非天 147(职业 0.5)、苍龙破晓 146(0.3)
	var all_elem_12 := [83, 84, 90, 91, 100, 163, 80, 149, 74, 86, 147, 146]
	var bad_12 := []
	for aid in all_elem_12:
		var a := _prep_actor(s, aid)
		for e in range(2, 10):
			var r := a.element_rate(e)
			if not _near(r, 0.90):
				bad_12.append([aid, e, r])
	_check("t1_full_elem_12_capped_090", bad_12.is_empty(), bad_12)

	# 单系 3 人：五河琴里 159（火 0.2→0.90）、胡桃 161（火 0.3→0.90）、蕾姆 115（冰 0→0.90）
	var qinli := _prep_actor(s, 159)
	var hutao := _prep_actor(s, 161)
	var rem := _prep_actor(s, 115)
	_check("t1_single_elem_3_capped_090",
		_near(qinli.element_rate(2), 0.90) and _near(qinli.element_rate(3), 1.0)
		and _near(hutao.element_rate(2), 0.90) and _near(hutao.element_rate(3), 1.0)
		and _near(rem.element_rate(3), 0.90) and _near(rem.element_rate(2), 1.0),
		{"qinli": [qinli.element_rate(2), qinli.element_rate(3)],
		 "hutao": [hutao.element_rate(2), hutao.element_rate(3)],
		 "rem": [rem.element_rate(3), rem.element_rate(2)]})

	# 被动 2 人：伊莉雅 124（学 6269，八系 0.90）、张楚岚 128（学 5741，雷 0.90）
	var illya := _prep_actor(s, 124, [6269])
	var bad_illya := []
	for e in range(2, 10):
		var pv := illya.passive_element_values(e)
		var r := illya.element_rate(e)
		if pv.size() != 1 or not _near(pv[0], 0.90) or not _near(r, 0.90):
			bad_illya.append([e, pv, r])
	_check("t1_illya_6269_bug_fixed_and_090", bad_illya.is_empty(), bad_illya)

	var zcl := _prep_actor(s, 128, [5741])
	var zcl_pv := zcl.passive_element_values(5)
	_check("t1_zhangchulan_5741_thunder_090",
		zcl_pv.size() == 1 and _near(zcl_pv[0], 0.90) and _near(zcl.element_rate(5), 0.90) and _near(zcl.element_rate(2), 1.0),
		{"pv5": zcl_pv, "r5": zcl.element_rate(5), "r2": zcl.element_rate(2)})

	# 元素吸收 1 人：天蓬元帅 37（本体 <Element Absorb: 5>＋九系 0.9 → 雷 0.90 且不吸收）
	var tp := _prep_actor(s, 37, [1100])
	_check("t1_tianpeng_37_no_absorb_thunder_090",
		not tp.is_absorb_element(5) and _near(tp.element_rate(5), 0.90) and _near(tp.element_rate(3), 0.90),
		{"abs5": tp.is_absorb_element(5), "r5": tp.element_rate(5), "r3": tp.element_rate(3)})

	# 命运编织者 94（本体 0.7 ＋ 6872 被动 1.2 ＝ 0.90）、诸葛孔明 71（2.0）、西西卡 88（2.0）
	var fw := _prep_actor(s, 94, [6872])
	var km := _prep_actor(s, 71)
	var xk := _prep_actor(s, 88)
	_check("t1_fate_weaver_090_and_weak_200_kept",
		_near(fw.element_rate(2), 0.90) and _near(fw.element_rate(5), 0.90)
		and _near(km.element_rate(2), 2.0) and _near(xk.element_rate(5), 2.0),
		{"fw": [fw.element_rate(2), fw.element_rate(5)], "km2": km.element_rate(2), "xk5": xk.element_rate(5)})


# ---- 2. 装备线 × 自带线相乘、拆出本体 0 与状态 0、非 0 状态乘算、状态吸收天启篇不读 ----
func _test_2_multiply_gear_and_timed_state() -> void:
	var s := _state(true)
	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var foe: XEnemy = lg.enemies[0]
	var a := _prep_actor(s, 146)  # 苍龙破晓：本体 0.3 → 自带封顶 0.90

	# 固定满 −30%（0.70）× 自带 0.90 ＝ 0.63（不是旧加算 0.60 或 0）
	var gear_res30 := {"kind": "armor", "id": 99693, "etypeId": 2, "params": [0, 0, 0, 0, 0, 0, 0, 0],
		"traits": [{"code": 11, "dataId": 5, "value": 0.40}], "note": "", "meta": {}}
	_put_equips(a, [gear_res30])
	var r_fixed := a.element_rate(5)

	# 再加随机词条 −40%（0.60）：XDamage 实算 0.63 × 0.60 ＝ 0.378
	var gear_both := gear_res30.duplicate(true)
	gear_both["tianqi_affixes"] = [{"key": "element_resist", "tier": 4, "grade": "perfect", "value": 40, "extra": {"element": "thunder"}}]
	_put_equips(a, [gear_both])
	XTianqiAffixBattle.start(lg)
	var sk_th := {"id": 99694, "scope": 1, "hitType": 2, "stypeId": 1, "mpCost": 0, "tpCost": 0,
		"damage": {"type": 1, "elementId": 5, "critical": false, "variance": 0, "formula": "10000"},
		"effects": [], "note": "", "meta": {"SkillTypes": "[\"A\"]"}}
	var calc := XDamage.calculate(sk_th, foe, a, {"critical": false, "variance": false, "rawValue": 10000.0})
	var res_both := float(calc.breakdown.row.resistance)

	# 装备易伤 +50%（1.50）× 自带 0.90 ＝ 1.35
	var gear_weak := {"kind": "armor", "id": 99695, "etypeId": 2, "params": [0, 0, 0, 0, 0, 0, 0, 0],
		"traits": [{"code": 11, "dataId": 5, "value": 1.50}], "note": "", "meta": {}}
	_put_equips(a, [gear_weak])
	var r_weak := a.element_rate(5)
	_check("t2_gear_times_self_multiply",
		_near(r_fixed, 0.63) and _near(res_both, 0.378) and _near(r_weak, 1.35),
		{"r_fixed": r_fixed, "res_both": res_both, "r_weak": r_weak})

	# 蕾姆本体冰 0 → 0.90；挂佛祖金身 1375（限时全免，autoRemovalTiming=2, maxTurns=1）有效期间为 0.0，回合结束自动解除后回到原有效度
	var rem := _prep_actor(s, 115)
	var rem_base_ice := rem.element_rate(3)
	var rem_base_fire := rem.element_rate(2)
	rem.add_state(1375)
	var rem_jin_ice := rem.element_rate(3)
	var rem_jin_fire := rem.element_rate(2)
	lg.actors = [rem]
	lg.end_turn()
	var rem_after_removed := not rem.state_ids.has(1375)
	var rem_after_ice := rem.element_rate(3)
	var rem_after_fire := rem.element_rate(2)
	_check("t2_body_zero_vs_timed_state_zero",
		_near(rem_base_ice, 0.90) and _near(rem_base_fire, 1.0)
		and _near(rem_jin_ice, 0.0) and _near(rem_jin_fire, 0.0)
		and rem_after_removed and _near(rem_after_ice, 0.90) and _near(rem_after_fire, 1.0),
		{"base": [rem_base_ice, rem_base_fire], "jin": [rem_jin_ice, rem_jin_fire],
		 "removed": rem_after_removed, "after": [rem_after_ice, rem_after_fire]})

	# T693 R1（小o P1-1）：夏娜 154 已学 10010「天壤之劫火」、脱下装备并走正常开战路径自挂常驻火免 2543（autoRemovalTiming=0）：
	# 裸装火 0.90（收进自带线吃封顶，不再 0）、固定抗性拉满火 0.63；挂佛祖金身 1375 期间火 0.0，金身回合解除后 2543 仍在且火回到 0.90
	var s_sh := _state(true)
	XTianqi._joining = true
	s_sh.add_actor(154)
	XTianqi._joining = false
	s_sh.battle_slots[0] = 154
	var shana := _prep_actor(s_sh, 154, [10010])
	var lg_sh := XBattleLogic.new()
	lg_sh.setup(2, s_sh)
	var sh_has_2543 := shana.state_ids.has(2543)
	var sh_bare_fire := shana.element_rate(2)
	var sh_bare_ice := shana.element_rate(3)
	_put_equips(shana, [{"kind": "armor", "id": 99697, "etypeId": 2, "params": [0, 0, 0, 0, 0, 0, 0, 0],
		"traits": [{"code": 11, "dataId": 2, "value": 0.40}], "note": "", "meta": {}}])
	var sh_fixed_fire := shana.element_rate(2)
	_put_equips(shana, [])
	shana.add_state(1375)
	var sh_jin_fire := shana.element_rate(2)
	lg_sh.end_turn()
	var sh_after_jin_fire := shana.element_rate(2)
	var sh_after_states_ok := not shana.state_ids.has(1375) and shana.state_ids.has(2543)
	lg_sh.end_battle(0)
	_check("t2_shana_permanent_fire_imm_capped_vs_timed_jin",
		sh_has_2543 and _near(sh_bare_fire, 0.90) and _near(sh_bare_ice, 1.0)
		and _near(sh_fixed_fire, 0.63) and _near(sh_jin_fire, 0.0)
		and sh_after_states_ok and _near(sh_after_jin_fire, 0.90),
		{"has2543": sh_has_2543, "bare": [sh_bare_fire, sh_bare_ice], "fixed": sh_fixed_fire,
		 "jin": sh_jin_fire, "after_ok": sh_after_states_ok, "after_fire": sh_after_jin_fire})

	# 非 0 状态（火语 722：T564-r1 在 skill_rework.json 改写为火 1.1，state_delta = +0.10）沿用加算叠在 固定 −30%（0.70）× 自带 0.90（＝0.63）之后 ＝ 0.73（区别于旧加算 0.70 与状态乘算 0.693）；状态吸收（圣光普照 1371：暗吸收）天启篇不转负
	_put_equips(a, [{"kind": "armor", "id": 99696, "etypeId": 2, "params": [0, 0, 0, 0, 0, 0, 0, 0],
		"traits": [{"code": 11, "dataId": 2, "value": 0.70}], "note": "", "meta": {}}])
	a.add_state(722)
	var r_st_weak := a.element_rate(2)
	a.remove_state(722)
	a.add_state(1371)
	var r_st_abs := a.element_rate(9)
	var is_abs9 := a.is_absorb_element(9)
	a.remove_state(1371)
	_check("t2_state_add_and_no_absorb",
		_near(r_st_weak, 0.70 * 0.90 + 0.10) and r_st_abs > 0.0 and not is_abs9,
		{"st_weak": r_st_weak, "st_abs9": r_st_abs, "is_abs9": is_abs9})
	lg.end_battle(0)

	# T710 回归：T693 装备×自带×词条元素抗性（resistance 乘区 = 0.70 × 0.90 × 0.60 = 0.378）与 T676 境支承伤 −16%（tianqi 乘区 = 0.84）正交相乘、互不干扰
	var s_br := _state(true)
	XTianqi._joining = true
	s_br.add_actor(146)
	XTianqi._joining = false
	s_br.battle_slots[0] = 146
	var br_a := _prep_actor(s_br, 146)
	XZhenqi.data(br_a)
	br_a.zhenqi["brand_realm"] = 6
	br_a.zhenqi["brand"] = XTianqiBrand.node_of(6)
	br_a.zhenqi["brand_carved"] = 1
	br_a.zhenqi[XTianqiBrandRealm.KEY] = {"1": "dichen", "2": "jingu", "3": "huilan", "4": "zhaoxing", "5": "yingfeng", "6": "nilin"}
	_put_equips(br_a, [gear_both])
	var lg_br := XBattleLogic.new()
	lg_br.setup(2, s_br)
	var br_foe: XEnemy = lg_br.enemies[0]
	br_foe.horseman = {"knight": false, "rec": {"name": "【守层者】T710交叉靶", "params": [100000, 1000, 1000, 1000, 1000, 1000, 100, 100]}}
	XTianqiAffixBattle.start(lg_br)
	var br_tm := XTianqiBrand.taken_mult(br_a, br_foe)
	var br_on := XDamage.calculate(sk_th, br_foe, br_a, {"critical": false, "variance": false, "rawValue": 10000.0})
	XTianqiBrandRealm.LINKS_ENABLED = false
	var br_3a := XDamage.calculate(sk_th, br_foe, br_a, {"critical": false, "variance": false, "rawValue": 10000.0})
	XTianqiBrandRealm.LINKS_ENABLED = true
	var br_res := float(br_on.breakdown.row.resistance)
	var br_ratio := float(br_on.value) / maxf(1.0, float(br_3a.value))
	lg_br.end_battle(0)
	_check("t2_t710_brand_realm_taken_orthogonal",
		_near(br_res, 0.378) and _near(br_tm, 0.84) and _near(br_ratio, 0.84 / 0.90, 0.005),
		{"res": br_res, "tm": br_tm, "dmg_on": br_on.value, "dmg_3a": br_3a.value, "ratio": br_ratio})


# ---- 3. 三处技能卡面与图鉴简介文字 ----
func _test_3_three_cards_and_actor_notes() -> void:
	var s := _state(true)
	var n6269 := str(XDB.rec("Skills", 6269).get("note", ""))
	var n5741 := str(XDB.rec("Skills", 5741).get("note", ""))
	var n1100 := str(XDB.rec("Skills", 1100).get("note", ""))
	var lines37 := XTianqiActorNotes.lines_of(37)
	var lines128 := XTianqiActorNotes.lines_of(128)
	_check("t3_skill_cards_updated",
		n6269.contains("受到的元素伤害 −10%") and not n6269.contains("−20%")
		and n5741.contains("受到的雷电伤害 −10%") and not n5741.contains("免疫雷电伤害")
		and n1100.contains("受到的雷电伤害 −10%") and not n1100.contains("吸收所有雷电伤害"),
		{"s6269": n6269.contains("受到的元素伤害 −10%"), "s5741": n5741.contains("受到的雷电伤害 −10%"), "s1100": n1100.contains("受到的雷电伤害 −10%")})
	_check("t3_actor_notes_updated",
		lines37.size() == 2 and not str(lines37[1]).contains("吸收雷电")
		and lines128.size() == 2 and not str(lines128[1]).contains("免疫雷电"),
		{"n37": lines37, "n128": lines128})


# ---- 4. 西游档零改动 ----
func _test_4_xiyou_untouched() -> void:
	var s := _state(false)
	var rem := _prep_actor(s, 115)
	var dragon := _prep_actor(s, 146)
	var tp := _prep_actor(s, 37, [1100])
	var illya := _prep_actor(s, 124, [6269])
	var zcl := _prep_actor(s, 128, [5741])
	# 西游档夏娜 154 学 10010 走正常开战路径挂 2543：仍保留原火免 0.0
	s.add_actor(154)
	s.battle_slots[0] = 154
	var shana_xy := _prep_actor(s, 154, [10010])
	var lg_xy := XBattleLogic.new()
	lg_xy.setup(2, s)
	var shana_xy_has := shana_xy.state_ids.has(2543)
	var shana_xy_fire := shana_xy.element_rate(2)
	lg_xy.end_battle(0)
	var n1100 := str(XDB.rec("Skills", 1100).get("note", ""))
	_check("t4_xiyou_untouched",
		_near(rem.element_rate(3), 0.0)
		and _near(dragon.element_rate(2), 0.30)
		and tp.is_absorb_element(5) and tp.element_rate(5) < 0.0
		and _near(illya.element_rate(2), 0.30)
		and _near(zcl.element_rate(5), 0.01)
		and shana_xy_has and _near(shana_xy_fire, 0.0)
		and n1100.contains("吸收所有雷电伤害"),
		{"rem3": rem.element_rate(3), "dragon2": dragon.element_rate(2),
		 "tp5": tp.element_rate(5), "tp_abs": tp.is_absorb_element(5),
		 "illya2": illya.element_rate(2), "zcl5": zcl.element_rate(5),
		 "shana_xy": [shana_xy_has, shana_xy_fire]})
