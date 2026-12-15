extends Node
## 【小A·T801】圣诞活动 F 卡专项（XXmasGearBattle）：
## 天灾圣诞树（霜木同化按抗性择系／30% 穿透边界／按件去重转增伤／挂灯满三引爆无递归）、
## 圣诞老人之影（一段寒冰无递归）、四散件（冻铃／雪绒护手／姜饼人仅复活一次／枯冬青花冠）、
## 冬青棘环四选一、可回退开关、天启篇零影响与跨模式切换。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, detail = null) -> bool:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(1000))
	return ok


func _approx(a: float, b: float, eps := 1e-4) -> bool:
	return absf(a - b) <= eps


func _slot_of(a: XActor, etype: int) -> int:
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			return i
	return -1


func _make_clean_xmas_item(s: XState, kind: String, base_id: int, opts := {}) -> Dictionary:
	# 用表外模板造干净无随机词缀的活动实例（隔离随机词缀干扰，确保数值断言精确可复现）
	var tpl := XGear.template(kind, base_id)
	if tpl.is_empty():
		return {}
	tpl["base"] = base_id
	tpl["kind"] = kind
	XXmasGear.finalize(s, tpl, opts)
	s.register_gear(tpl)
	return tpl


func _equip_direct(a: XActor, item: Dictionary) -> void:
	var etype := int(item.get("etypeId", 0))
	var slot := _slot_of(a, etype)
	if slot >= 0:
		a.equips[slot] = item
		XActor.read_touch()
		a.refresh_passive()
		a.param_mark_dirty()
		a.param_refresh()


func _make_skill(id: int, elem_id: int, dmg_type := 1, hit_type := 1, multi: Array = []) -> Dictionary:
	var sk := {
		"id": id,
		"name": "test_skill_%d" % id,
		"stypeId": 1,
		"hitType": hit_type,
		"damage": {
			"type": dmg_type,
			"elementId": elem_id,
			"formula": "1000",
			"variance": 0,
			"critical": false,
			"formulaProgram": {},
		},
		"effects": [],
		"meta": {},
		"note": "",
	}
	if not multi.is_empty():
		sk["yep"] = {"multipleElements": multi.duplicate()}
	return sk


func _make_dummy_enemy(elem_rates: Dictionary = {}, extra_traits: Array = [], mhp := 100000.0, note := "") -> XEnemy:
	var e := XEnemy.new()
	var traits: Array = extra_traits.duplicate(true)
	for k in elem_rates:
		traits.append({"code": 11, "dataId": int(k), "value": float(elem_rates[k])})
	var rec := {
		"id": 1,
		"name": "测试木桩",
		"params": [mhp, 100.0, 100.0, 100.0, 100.0, 100.0, 200.0, 100.0],
		"traits": traits,
		"actions": [],
		"note": note,
		"meta": {},
		"dropItems": [],
		"exp": 0,
		"gold": 0,
	}
	e.setup_horseman(1, rec, false)
	e.hp = mhp
	e.mp = 100.0
	e.tp = 0.0
	e.param_mark_dirty()
	e.param_refresh()
	return e


func _make_custom_armor(id: int, etype: int, amp: Dictionary = {}, mag: Dictionary = {}) -> Dictionary:
	var yep := {}
	if not amp.is_empty():
		yep["elementAmplify"] = amp.duplicate(true)
	if not mag.is_empty():
		yep["elementMagnify"] = mag.duplicate(true)
	return {
		"id": id,
		"base": id,
		"kind": "armor",
		"name": "测试防具_%d" % id,
		"etypeId": etype,
		"atypeId": 1,
		"params": [0, 0, 0, 0, 0, 0, 0, 0],
		"traits": [],
		"yep": yep,
		"note": "",
		"meta": {},
	}


func _make_battle(s: XState, enemies: Array, seed := 12345) -> XBattleLogic:
	var logic := XBattleLogic.new()
	logic.setup(1, s, XBattleRandom.create("%016x" % seed))
	logic.enemies = enemies
	logic.turn = 1
	return logic


# ==== 1. 表外记录注册与模式隔离 ====
func _test_records_and_isolation() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var sk_len := (XDB.table("Skills") as Array).size()
	var st_len := (XDB.table("States") as Array).size()

	var sk_ids := [XXmas.SKILL_LANTERN_BURST, XXmas.SKILL_SHADOW_ICE, XXmasGearBattle.SKILL_HOLLY_COAL]
	var st_ids := [XXmas.STATE_LANTERN, XXmas.STATE_BELL_SLOW, XXmas.STATE_GINGER_REVIVE, XXmasGearBattle.STATE_HOLLY_VORTEX_DEF, XXmasGearBattle.STATE_SNOW_FREEZE]
	var sk_ok := true
	for sid in sk_ids:
		if XDB.rec("Skills", sid).is_empty():
			sk_ok = false
	var st_ok := true
	for sid in st_ids:
		if XDB.rec("States", sid).is_empty():
			st_ok = false
	_check("records_skills_and_states_visible_in_xiyou", sk_ok and st_ok)
	_check("records_shared_table_sizes_unchanged", (XDB.table("Skills") as Array).size() == sk_len and (XDB.table("States") as Array).size() == st_len)
	_check("records_zero_collisions", XXmasRecords.audit_collisions().is_empty())

	# 启封档与空档均不可见
	var tq := Kit.new_game()
	XState.current = tq
	var tq_hidden := true
	for sid in sk_ids:
		if not XDB.rec("Skills", sid).is_empty():
			tq_hidden = false
	for sid in st_ids:
		if not XDB.rec("States", sid).is_empty():
			tq_hidden = false
	_check("records_hidden_in_tianqi", tq_hidden)

	XState.current = null
	_check("records_hidden_in_null_save", XDB.rec("Skills", XXmas.SKILL_LANTERN_BURST).is_empty() and XDB.rec("States", XXmas.STATE_BELL_SLOW).is_empty())


# ==== 2. 霜木同化：元素覆盖优先级、按抗性择系与治疗分叉 ====
func _test_assimilation_elements_and_resistance() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var a: XActor = xy.members()[0]
	a.change_level(70)
	a.equips.fill(null)
	var tree := _make_clean_xmas_item(xy, "weapon", XXmas.WEAPON_TREE)
	_equip_direct(a, tree)

	# action_elements：伤害技能统一转为 [6, 3]，治疗技能不介入
	var fire_sk := _make_skill(99001, 2, 1, 2)
	var none_sk := _make_skill(99002, 0, 1, 1)
	var phys_sk := _make_skill(99003, 1, 1, 1)
	var heal_sk := _make_skill(99004, 2, 3, 2)
	_check("assim_action_elements_damage", XDamage.action_elements(fire_sk, a) == [6, 3] and XDamage.action_elements(none_sk, a) == [6, 3] and XDamage.action_elements(phys_sk, a) == [6, 3])
	_check("assim_action_elements_heal_untouched", XDamage.action_elements(heal_sk, a) == [2])

	# 治疗技能不走霜木同化（加树与不加树的自然/寒冰增伤不改变火治疗）
	var heal_with_tree := XDamage.calculate(heal_sk, a, a, {"rawValue": -1000.0, "variance": false})
	a.equips.fill(null)
	XActor.read_touch()
	a.refresh_passive()
	var heal_without_tree := XDamage.calculate(heal_sk, a, a, {"rawValue": -1000.0, "variance": false})
	_check("assim_heal_unchanged", _approx(float(heal_with_tree.value), float(heal_without_tree.value)), [heal_with_tree.value, heal_without_tree.value])
	_equip_direct(a, tree)

	# P1-7 核心：按敌人两系中抗性较低的一系择定，不被攻击侧超高自然增伤或敌方寒冰固定减伤拉回自然！
	# 敌人：自然 50% 抗性 (rate=0.5)，寒冰 20% 抗性 (rate=0.8) -> 寒冰抗性更低 -> 必选寒冰(3)
	var nat_amp_armor := _make_custom_armor(99101, 3, {"6": 5.0})  # 给穿戴者 +500% 自然增伤
	_equip_direct(a, nat_amp_armor)
	var e_ice_lower := _make_dummy_enemy({6: 0.5, 3: 0.8}, [], 100000.0, "<passiveHarmRe03: 50000>")
	e_ice_lower.refresh_passive()
	var r1 := XDamage.calculate(fire_sk, a, e_ice_lower, {"rawValue": 1000.0, "variance": false})
	_check("assim_picks_lower_resist_ice_despite_nature_bonus_and_flat_mit",
		int(r1.breakdown.row.element) == 3 and (r1.breakdown.candidates as Array).size() == 1,
		{"elem": r1.breakdown.row.element, "cands": r1.breakdown.candidates.size()})

	# 反向：自然抗性更低 (rate=0.9 vs 寒冰 0.4) -> 必选自然(6)
	var e_nat_lower := _make_dummy_enemy({6: 0.9, 3: 0.4})
	var r2 := XDamage.calculate(fire_sk, a, e_nat_lower, {"rawValue": 1000.0, "variance": false})
	_check("assim_picks_lower_resist_nature", int(r2.breakdown.row.element) == 6, r2.breakdown.row.element)

	# 两系抗性同值：稳定取自然(6)
	var e_tie := _make_dummy_enemy({6: 0.5, 3: 0.5})
	var r_tie := XDamage.calculate(fire_sk, a, e_tie, {"rawValue": 1000.0, "variance": false})
	_check("assim_tie_picks_nature", int(r_tie.breakdown.row.element) == 6, r_tie.breakdown.row.element)

	# 自然免疫(0.0) vs 寒冰高抗(0.2) -> 选寒冰(3)；自然吸收(-0.5) vs 寒冰免疫(0.0) -> 选寒冰(3)
	var e_imm_nat := _make_dummy_enemy({6: 0.0, 3: 0.2})
	var r_imm := XDamage.calculate(none_sk, a, e_imm_nat, {"rawValue": 1000.0, "variance": false})
	_check("assim_avoids_immune_nature", int(r_imm.breakdown.row.element) == 3 and float(r_imm.value) > 0.0)

	var e_abs_nat := _make_dummy_enemy({6: -0.5, 3: 0.0})
	var r_abs := XDamage.calculate(none_sk, a, e_abs_nat, {"rawValue": 1000.0, "variance": false})
	_check("assim_avoids_absorb_for_immune", int(r_abs.breakdown.row.element) == 3 and _approx(float(r_abs.value), 0.0))

	# 覆盖 options.elements 与普通无属性招
	var r_opt := XDamage.calculate(none_sk, a, e_ice_lower, {"rawValue": 1000.0, "variance": false, "elements": [2]})
	_check("assim_overrides_explicit_elements", int(r_opt.breakdown.row.element) == 3)

	# 覆盖普通单系 <DamageElements> 转换（不拆回原属性增伤）
	var conv_st_id := 19738
	XXmasRecords.register_rec("States", conv_st_id, {
		"id": conv_st_id, "name": "单系转火", "traits": [], "note": "<DamageElements: 2>",
		"meta": {"DamageElements": "2"}, "effects": [], "removeAtBattleEnd": true, "autoRemovalTiming": 0, "minTurns": 1, "maxTurns": 1, "restriction": 0,
	}, true)
	a.add_state(conv_st_id)
	a.refresh_passive()
	var r_conv := XDamage.calculate(phys_sk, a, e_ice_lower, {"rawValue": 1000.0, "variance": false})
	a.remove_state(conv_st_id)
	a.refresh_passive()
	XXmasRecords.unregister_rec("States", conv_st_id)
	_check("assim_overrides_single_element_conversion", int(r_conv.breakdown.row.element) == 3, r_conv.breakdown.row.element)

	# kind == "true" 真伤仍享受霜木元素增伤，不吃抗性
	var r_true := XDamage.calculate(fire_sk, a, e_imm_nat, {"rawValue": 1000.0, "variance": false, "kind": "true"})
	_check("assim_true_damage_keeps_true_and_bonus", _approx(float(r_true.breakdown.row.resistance), 1.0) and float(r_true.breakdown.row.bonus) > 1.0)


# ==== 3. 霜木同化：30% 双属性穿透边界 ====
func _test_assimilation_pierce() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var a: XActor = xy.members()[0]
	a.change_level(70)
	a.equips.fill(null)
	_equip_direct(a, _make_clean_xmas_item(xy, "weapon", XXmas.WEAPON_TREE))
	var sk := _make_skill(99010, 2, 1, 2)

	# 50% 抗性 (0.5) + 30% 穿透 -> 1 - 0.5 * 0.7 = 0.65
	var e_half := _make_dummy_enemy({6: 0.5, 3: 0.5})
	var r_half := XDamage.calculate(sk, a, e_half, {"rawValue": 1000.0, "variance": false})
	_check("pierce_50pct_to_065", _approx(float(r_half.breakdown.row.resistance), 0.65), r_half.breakdown.row.resistance)

	# 双系完全免疫 (0.0) + 30% 穿透 (<100%) -> 不破免疫，伤害为 0
	var e_imm := _make_dummy_enemy({6: 0.0, 3: 0.0})
	var r_imm := XDamage.calculate(sk, a, e_imm, {"rawValue": 1000.0, "variance": false})
	_check("pierce_30pct_cannot_break_immune", _approx(float(r_imm.breakdown.row.resistance), 0.0) and _approx(float(r_imm.value), 0.0))

	# 叠加额外 70% 自然穿透 -> 合计 100% -> 破自然免疫成 1.0，并优先选自然(6)
	var pierce_armor := _make_custom_armor(99105, 3)
	pierce_armor["note"] = "<DepassiveHarmRe06: 70%>"
	_equip_direct(a, pierce_armor)
	var r_break := XDamage.calculate(sk, a, e_imm, {"rawValue": 1000.0, "variance": false})
	_check("pierce_100pct_breaks_immune", int(r_break.breakdown.row.element) == 6 and _approx(float(r_break.breakdown.row.resistance), 1.0) and float(r_break.value) > 0.0)

	# 双系元素吸收 (-0.5, -0.3) -> 保留吸收不穿成正伤，且选吸收较轻的寒冰(-0.3)
	var e_abs := _make_dummy_enemy({6: -0.5, 3: -0.3})
	var r_abs := XDamage.calculate(sk, a, e_abs, {"rawValue": 1000.0, "variance": false})
	_check("pierce_preserves_absorb", int(r_abs.breakdown.row.element) == 3 and _approx(float(r_abs.breakdown.row.resistance), -0.3) and float(r_abs.value) < 0.0)


# ==== 4. 霜木同化：按件去重转增伤（验收 1 核心） ====
func _test_assimilation_dedup() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var a: XActor = xy.members()[0]
	a.change_level(70)
	a.equips.fill(null)
	_equip_direct(a, _make_clean_xmas_item(xy, "weapon", XXmas.WEAPON_TREE))

	# 4.1 真实全属性同值装（Armors 121 落芸之力：1..15 全 +10.0）-> 补差精确 0.0，零膨胀
	var luoyun: Dictionary = XDB.rec("Armors", 121).duplicate(true)
	luoyun["kind"] = "armor"
	luoyun["base"] = 121
	var d_luoyun := XXmasGearBattle.equip_assimilation_delta(luoyun)
	_check("dedup_all_elem_same_value_zero_delta", _approx(float(d_luoyun.nature), 0.0) and _approx(float(d_luoyun.ice), 0.0), d_luoyun)

	# 4.2 单系火 +0.8 -> 自然 +0.8、寒冰 +0.8
	var fire_only := _make_custom_armor(99201, 3, {"2": 0.8})
	var d_fire := XXmasGearBattle.equip_assimilation_delta(fire_only)
	_check("dedup_single_other_elem", _approx(float(d_fire.nature), 0.8) and _approx(float(d_fire.ice), 0.8), d_fire)

	# 4.3 多系不等（火 +0.8、雷 +0.5、暗 +0.3，含 magnify +0.2 给雷变 0.7）-> 每件只取最高 0.8
	var multi_other := _make_custom_armor(99202, 4, {"2": 0.8, "5": 0.5, "9": 0.3}, {"5": 0.2})
	var d_multi := XXmasGearBattle.equip_assimilation_delta(multi_other)
	_check("dedup_multi_other_takes_max_only", _approx(float(d_multi.nature), 0.8) and _approx(float(d_multi.ice), 0.8), d_multi)

	# 4.4 混合装（火 +0.8、自然 +0.3、寒冰 0）-> 自然补差 0.5、寒冰补差 0.8
	var mix_partial := _make_custom_armor(99203, 5, {"2": 0.8, "6": 0.3})
	var d_mix1 := XXmasGearBattle.equip_assimilation_delta(mix_partial)
	_check("dedup_partial_existing_nature_only_diff", _approx(float(d_mix1.nature), 0.5) and _approx(float(d_mix1.ice), 0.8), d_mix1)

	# 4.5 混合装（原生自然 +1.2 > 火 +0.6）-> 自然补差 0.0（不倒扣）、寒冰补差 0.6
	var mix_higher := _make_custom_armor(99204, 7, {"2": 0.6, "6": 1.2})
	var d_mix2 := XXmasGearBattle.equip_assimilation_delta(mix_higher)
	_check("dedup_higher_native_no_negative_delta", _approx(float(d_mix2.nature), 0.0) and _approx(float(d_mix2.ice), 0.6), d_mix2)

	# 4.6 实战穿戴多件（落芸之力全伤 +10.0 + 火单系 +0.8 + 雷单系 +0.5）端到端验证 XDamage.calculate bonus
	_equip_direct(a, luoyun)
	_equip_direct(a, fire_only)
	var thunder_only := _make_custom_armor(99205, 4, {"5": 0.5})
	_equip_direct(a, thunder_only)
	# 给角色再挂一个临时状态：测试光环/临时状态绝不被转入（用 XDB 假状态或改 state_data 模拟）
	var conv := XXmasGearBattle.assimilation_convert_bonus(a)
	_check("dedup_multi_equip_sum_exact", _approx(float(conv.nature), 1.3) and _approx(float(conv.ice), 1.3), conv)

	var e_tie := _make_dummy_enemy({6: 1.0, 3: 1.0})
	var sk := _make_skill(99020, 2, 1, 2)
	var base_own_nat := XDamage.element_bonus(a, 6)  # 应含落芸之力 10.0（加上角色自身任何固有）
	var res := XDamage.calculate(sk, a, e_tie, {"rawValue": 1000.0, "variance": false})
	var expected_bonus := 1.0 + base_own_nat + XXmasGearBattle.TREE_ELEM_BONUS + 1.3
	_check("dedup_e2e_damage_bonus_exact", _approx(float(res.breakdown.row.bonus), expected_bonus, 1e-3),
		{"got": res.breakdown.row.bonus, "expect": expected_bonus})

	# 4.7 临时状态（含火伤 +3.0 的状态）不进霜木同化转换
	var temp_sid := 19739
	XXmasRecords.register_rec("States", temp_sid, {
		"id": temp_sid, "name": "临时火光环", "traits": [], "note": "", "meta": {}, "effects": [],
		"yep": {"elementAmplify": {"2": 3.0}}, "removeAtBattleEnd": true, "autoRemovalTiming": 0, "minTurns": 1, "maxTurns": 1, "restriction": 0,
	}, true)
	a.add_state(temp_sid)
	var conv_with_state := XXmasGearBattle.assimilation_convert_bonus(a)
	a.remove_state(temp_sid)
	XXmasRecords.unregister_rec("States", temp_sid)
	_check("dedup_ignores_temp_state_and_aura", _approx(float(conv_with_state.nature), 1.3) and _approx(float(conv_with_state.ice), 1.3), conv_with_state)


# ==== 5. 天灾圣诞树：挂灯满 3 盏引爆与无递归 ====
func _test_lantern_no_recursion() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var a: XActor = xy.members()[0]
	a.change_level(70)
	a.equips.fill(null)
	_equip_direct(a, _make_clean_xmas_item(xy, "weapon", XXmas.WEAPON_TREE))
	var e1 := _make_dummy_enemy({6: 1.0, 3: 1.0}, [], 100000.0)
	var e2 := _make_dummy_enemy({6: 0.5, 3: 0.8}, [], 100000.0)
	var logic := _make_battle(xy, [e1, e2], 101)
	XXmasGearBattle.battle_setup(logic)
	var sk := _make_skill(99030, 1, 1, 1)

	# 未命中不叠灯
	var r_miss := {"missed": true, "evaded": false, "hp": 0.0}
	XXmasGearBattle.after_apply(logic, a, sk, e1, r_miss)
	_check("lantern_miss_no_stack", XXmasGearBattle.lantern_stacks(logic, e1) == 0)

	# 第 1 击 -> 1 层，挂状态 19701
	var r1 := {"missed": false, "evaded": false, "hp": 100.0}
	XXmasGearBattle.after_apply(logic, a, sk, e1, r1)
	_check("lantern_stack_1", XXmasGearBattle.lantern_stacks(logic, e1) == 1 and e1.is_state_affected(XXmas.STATE_LANTERN))

	# 第 2 击 -> 2 层
	var r2 := {"missed": false, "evaded": false, "hp": 100.0}
	XXmasGearBattle.after_apply(logic, a, sk, e1, r2)
	_check("lantern_stack_2", XXmasGearBattle.lantern_stacks(logic, e1) == 2 and e2.hp == 100000.0)

	# 第 3 击 -> 满 3 层炸开敌方全体，e1 层数清零，e2 受伤且无递归挂灯（e2 层数仍为 0）
	var e1_hp_before := e1.hp
	var e2_hp_before := e2.hp
	var r3 := {"missed": false, "evaded": false, "hp": 100.0}
	var logs3 := XXmasGearBattle.after_apply(logic, a, sk, e1, r3)
	var burst_logs := logs3.filter(func(x): return str(x.get("type", "")) == "xmas_lantern_burst")
	var e2_elem := 0
	if not burst_logs.is_empty():
		for h in burst_logs[0].hits:
			if is_same(h.target, e2):
				e2_elem = int(h.element)
	_check("lantern_burst_clears_and_hits_all_no_recursion",
		not burst_logs.is_empty()
		and XXmasGearBattle.lantern_stacks(logic, e1) == 0
		and not e1.is_state_affected(XXmas.STATE_LANTERN)
		and XXmasGearBattle.lantern_stacks(logic, e2) == 0
		and not e2.is_state_affected(XXmas.STATE_LANTERN)
		and e1.hp < e1_hp_before and e2.hp < e2_hp_before
		and e2_elem == 3,
		{"e1_hp": e1.hp, "e2_hp": e2.hp, "e2_elem": e2_elem, "e2_stacks": XXmasGearBattle.lantern_stacks(logic, e2)})

	XXmasGearBattle.end_battle(logic)


# ==== 6. 圣诞老人之影：追加一段寒冰伤害与无递归 ====
func _test_shadow_ice() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var a: XActor = xy.members()[0]
	a.change_level(70)
	a.equips.fill(null)
	_equip_direct(a, _make_clean_xmas_item(xy, "armor", XXmas.ARMOR_SHADOW))
	var e1 := _make_dummy_enemy({3: 1.0, 6: 0.5}, [], 100000.0)
	var logic := _make_battle(xy, [e1], 202)
	XXmasGearBattle.battle_setup(logic)
	var sk := _make_skill(99040, 1, 1, 1)

	# 单穿之影：追加寒冰(3)伤害，且 begin_action 模式下同一次多段行动只追加 1 段
	XXmasGearBattle.begin_action(logic)
	var r1 := {"missed": false, "evaded": false, "hp": 100.0}
	var l1 := XXmasGearBattle.after_apply(logic, a, sk, e1, r1)
	var hp_after_1 := e1.hp
	var r2 := {"missed": false, "evaded": false, "hp": 100.0}
	var l2 := XXmasGearBattle.after_apply(logic, a, sk, e1, r2)
	var shadow_hits := l1.filter(func(x): return str(x.get("type", "")) == "xmas_shadow_ice")
	var shadow_hits2 := l2.filter(func(x): return str(x.get("type", "")) == "xmas_shadow_ice")
	_check("shadow_single_ice_hit_and_dedup_per_action",
		shadow_hits.size() == 1 and int(shadow_hits[0].hit.element) == 3 and hp_after_1 < 100000.0 and shadow_hits2.is_empty() and e1.hp == hp_after_1,
		{"h1": shadow_hits.size(), "h2": shadow_hits2.size(), "hp1": hp_after_1, "hp2": e1.hp})

	# 同穿圣诞树＋之影：新行动命中后之影追加不触发第二层挂灯（严格无递归）
	_equip_direct(a, _make_clean_xmas_item(xy, "weapon", XXmas.WEAPON_TREE))
	XXmasGearBattle.begin_action(logic)
	var r3 := {"missed": false, "evaded": false, "hp": 100.0}
	var l3 := XXmasGearBattle.after_apply(logic, a, sk, e1, r3)
	var has_shadow3 := l3.any(func(x): return str(x.get("type", "")) == "xmas_shadow_ice")
	_check("shadow_with_tree_no_recursive_lantern", has_shadow3 and XXmasGearBattle.lantern_stacks(logic, e1) == 1,
		{"has_shadow": has_shadow3, "stacks": XXmasGearBattle.lantern_stacks(logic, e1)})

	XXmasGearBattle.end_battle(logic)


# ==== 7. 四散件（冻铃、雪绒护手、姜饼人、枯冬青花冠） ====
func _test_four_pieces() -> void:
	var xy := XState.new_game(3, 1, [8, 9])
	XState.current = xy
	var a1: XActor = xy.members()[0]
	var a2: XActor = xy.members()[1]
	a1.change_level(60)
	a2.change_level(60)
	a1.equips.fill(null)
	a2.equips.fill(null)

	# 7.1 冻铃：开战降敏 2 回合，免疫者不中，2 回合后恢复
	_equip_direct(a1, _make_clean_xmas_item(xy, "armor", XXmas.ARMOR_FROST_BELL))
	var e_norm := _make_dummy_enemy({}, [], 50000.0)
	var e_imm := _make_dummy_enemy({}, [{"code": 14, "dataId": XXmas.STATE_BELL_SLOW, "value": 1.0}], 50000.0)
	var agi_before := e_norm.agi
	var logic := _make_battle(xy, [e_norm, e_imm], 303)
	var setup_logs := XXmasGearBattle.battle_setup(logic)
	_check("frost_bell_slows_on_start_and_respects_resist",
		not setup_logs.is_empty()
		and e_norm.is_state_affected(XXmas.STATE_BELL_SLOW)
		and not e_imm.is_state_affected(XXmas.STATE_BELL_SLOW)
		and _approx(e_norm.agi, agi_before * XXmasGearBattle.BELL_SLOW_RATE, 1.0),
		{"before": agi_before, "after": e_norm.agi})
	var dummy_logs: Array = []
	logic.turn_end_battler(e_norm, dummy_logs)
	var still_after_t1 := e_norm.is_state_affected(XXmas.STATE_BELL_SLOW)
	logic.turn_end_battler(e_norm, dummy_logs)
	e_norm.param_refresh()
	_check("frost_bell_expires_after_2_turns", still_after_t1 and not e_norm.is_state_affected(XXmas.STATE_BELL_SLOW) and _approx(e_norm.agi, agi_before, 1.0))
	XXmasGearBattle.end_battle(logic)

	# 7.2 雪绒护手：受寒冰伤害降低 30%（火伤不变），攻击有几率冰冻
	a1.equips.fill(null)
	var ice_sk := _make_skill(99050, 3, 1, 2)
	var fire_sk := _make_skill(99051, 2, 1, 2)
	var foe_atk := _make_dummy_enemy({}, [], 50000.0)
	var ice_no_gloves := float(XDamage.calculate(ice_sk, foe_atk, a1, {"rawValue": 1000.0, "variance": false}).value)
	var fire_no_gloves := float(XDamage.calculate(fire_sk, foe_atk, a1, {"rawValue": 1000.0, "variance": false}).value)
	_equip_direct(a1, _make_clean_xmas_item(xy, "armor", XXmas.ARMOR_SNOW_GLOVES))
	var res_ice_gloves := XDamage.calculate(ice_sk, foe_atk, a1, {"rawValue": 1000.0, "variance": false})
	var res_fire_gloves := XDamage.calculate(fire_sk, foe_atk, a1, {"rawValue": 1000.0, "variance": false})
	var ice_with_gloves := float(res_ice_gloves.value)
	var fire_with_gloves := float(res_fire_gloves.value)
	_check("snow_gloves_ice_reduction_only",
		_approx(float(res_ice_gloves.breakdown.row.resistance), a1.element_rate(3) * XXmasGearBattle.SNOW_GLOVES_ICE_TAKEN, 1e-4)
		and _approx(float(res_fire_gloves.breakdown.row.resistance), a1.element_rate(2), 1e-4)
		and _approx(ice_with_gloves, fire_with_gloves * XXmasGearBattle.SNOW_GLOVES_ICE_TAKEN, 2.0),
		{"ice0": ice_no_gloves, "ice1": ice_with_gloves, "fire0": fire_no_gloves, "fire1": fire_with_gloves, "r_ice": res_ice_gloves.breakdown.row.resistance, "r_fire": res_fire_gloves.breakdown.row.resistance})

	var e_frz := _make_dummy_enemy({}, [], 50000.0)
	var logic_g := _make_battle(xy, [e_frz], 404)
	XXmasGearBattle.battle_setup(logic_g)
	var froze := false
	for _i in range(40):
		e_frz.remove_state(XXmasGearBattle.STATE_SNOW_FREEZE)
		var r_hit := {"missed": false, "evaded": false, "hp": 100.0}
		XXmasGearBattle.after_apply(logic_g, a1, _make_skill(99052, 1, 1, 1), e_frz, r_hit)
		if e_frz.is_state_affected(XXmasGearBattle.STATE_SNOW_FREEZE):
			froze = true
			break
	_check("snow_gloves_can_freeze_and_restricts", froze and not e_frz.can_move())
	XXmasGearBattle.end_battle(logic_g)

	# 7.3 姜饼人：回合末随机回血（尊重挂树禁疗）、倒下后下回合 30% 复活且每场仅一次、退战清账
	a1.equips.fill(null)
	a2.equips.fill(null)
	_equip_direct(a1, _make_clean_xmas_item(xy, "armor", XXmas.ARMOR_GINGERBREAD))
	a1.hp = a1.mhp
	a2.hp = floorf(a2.mhp * 0.5)
	var e_gb := _make_dummy_enemy({}, [], 50000.0)
	var logic_gb := _make_battle(xy, [e_gb], 505)
	XXmasGearBattle.battle_setup(logic_gb)

	# 挂树禁疗时不回血
	a2.set_meta("xmas_tree_hung", true)
	var hp_hung := a2.hp
	XXmasGearBattle.turn_end(logic_gb)
	var blocked_ok := _approx(a2.hp, hp_hung)
	a2.remove_meta("xmas_tree_hung")

	# 解除挂树后正常回血 12% mhp
	XXmasGearBattle.turn_end(logic_gb)
	var healed_ok := _approx(a2.hp - hp_hung, floorf(a2.mhp * XXmasGearBattle.GINGER_HEAL_RATE * a2.rec), 1.0)
	_check("ginger_heal_works_and_respects_tree_hung", blocked_ok and healed_ok, {"blocked": blocked_ok, "gain": a2.hp - hp_hung})

	# 第 1 回合倒下 -> 当回合仍死 -> 第 2 回合开始 30% 复活 -> 再次倒下 -> 第 3 回合不再复活
	a1.hp = 0.0
	a1.add_state(1)
	XXmasGearBattle.on_actor_died(logic_gb, a1)
	_check("ginger_stays_dead_same_turn", a1.is_dead() and XXmasGearBattle.ginger_revive_pending(logic_gb, a1))
	logic_gb.turn = 2
	var rev_logs := XXmasGearBattle.turn_begin(logic_gb)
	var expect_hp := maxf(1.0, floorf(a1.mhp * XXmasGearBattle.GINGER_REVIVE_HP_RATE))
	_check("ginger_revives_next_turn_at_30pct",
		not a1.is_dead() and _approx(a1.hp, expect_hp) and XXmasGearBattle.ginger_revive_used(logic_gb, a1) and not rev_logs.is_empty(),
		{"dead": a1.is_dead(), "hp": a1.hp, "expect": expect_hp})

	# 同场第二次倒下：绝不再复活
	a1.hp = 0.0
	a1.add_state(1)
	XXmasGearBattle.on_actor_died(logic_gb, a1)
	logic_gb.turn = 3
	var rev_logs2 := XXmasGearBattle.turn_begin(logic_gb)
	_check("ginger_revive_only_once_per_battle", a1.is_dead() and rev_logs2.is_empty())
	XXmasGearBattle.end_battle(logic_gb)

	# 退战区分：倒下后直接 end_battle，不复活且不污染下一场；下一场可再次复活 1 次
	a1.remove_state(1)
	a1.hp = a1.mhp
	var logic_exit := _make_battle(xy, [_make_dummy_enemy()], 506)
	XXmasGearBattle.battle_setup(logic_exit)
	a1.hp = 0.0
	a1.add_state(1)
	XXmasGearBattle.on_actor_died(logic_exit, a1)
	XXmasGearBattle.end_battle(logic_exit)
	_check("ginger_end_battle_clears_without_revive", a1.is_dead() and not XXmasGearBattle.ginger_revive_pending(logic_exit, a1))

	a1.remove_state(1)
	a1.hp = a1.mhp
	var logic_next := _make_battle(xy, [_make_dummy_enemy()], 507)
	XXmasGearBattle.battle_setup(logic_next)
	a1.hp = 0.0
	a1.add_state(1)
	XXmasGearBattle.on_actor_died(logic_next, a1)
	logic_next.turn = 2
	XXmasGearBattle.turn_begin(logic_next)
	_check("ginger_resets_for_new_battle", not a1.is_dead() and XXmasGearBattle.ginger_revive_used(logic_next, a1))
	XXmasGearBattle.end_battle(logic_next)

	# 7.4 枯冬青花冠：生命越低，攻击／出伤越高（精确验证倍率：满血 1.0、半血 1.30、一成血 1.54）
	a1.remove_state(1)
	a1.equips.fill(null)
	a1.hp = a1.mhp
	var e_cr := _make_dummy_enemy({}, [], 50000.0)
	var atk_sk := _make_skill(99060, 1, 1, 1)
	_equip_direct(a1, _make_clean_xmas_item(xy, "armor", XXmas.ARMOR_HOLLY_CROWN))
	a1.hp = a1.mhp
	var rate_full := XXmasGearBattle.holly_crown_atk_rate(a1)
	var dmg_full := float(XDamage.calculate(atk_sk, a1, e_cr, {"rawValue": 1000.0, "variance": false}).value)
	a1.hp = floorf(a1.mhp * 0.5)
	var rate_half := XXmasGearBattle.holly_crown_atk_rate(a1)
	var dmg_half := float(XDamage.calculate(atk_sk, a1, e_cr, {"rawValue": 1000.0, "variance": false}).value)
	a1.hp = floorf(a1.mhp * 0.1)
	var rate_low := XXmasGearBattle.holly_crown_atk_rate(a1)
	var dmg_low := float(XDamage.calculate(atk_sk, a1, e_cr, {"rawValue": 1000.0, "variance": false}).value)
	_check("holly_crown_scales_monotonically_with_missing_hp",
		_approx(rate_full, 1.0, 1e-4)
		and _approx(dmg_half, dmg_full * rate_half, 2.0)
		and _approx(dmg_low, dmg_full * rate_low, 2.0)
		and dmg_low > dmg_half and dmg_half > dmg_full,
		{"full": dmg_full, "half": dmg_half, "low": dmg_low, "rates": [rate_full, rate_half, rate_low]})


# ==== 8. 冬青棘环四选一（煤块投掷／暖炉余温／偷塞糖果／漩涡触角） ====
func _test_holly_ring_four() -> void:
	var xy := XState.new_game(3, 1, [8, 9])
	XState.current = xy
	var a1: XActor = xy.members()[0]
	var a2: XActor = xy.members()[1]
	a1.change_level(60)
	a2.change_level(60)

	# 0 煤块投掷：第 3 回合末造成 15% 穿戴者最大生命固定伤
	a1.equips.fill(null)
	a1.hp = a1.mhp
	_equip_direct(a1, _make_clean_xmas_item(xy, "armor", XXmas.ARMOR_HOLLY_RING, {"holly": 0}))
	var e_coal := _make_dummy_enemy({6: 0.0, 3: 0.0}, [], 500000.0)
	var logic0 := _make_battle(xy, [e_coal], 601)
	XXmasGearBattle.battle_setup(logic0)
	logic0.turn = 2
	XXmasGearBattle.turn_end(logic0)
	var no_t2 := _approx(e_coal.hp, 500000.0)
	logic0.turn = 3
	XXmasGearBattle.turn_end(logic0)
	var expect_coal := floorf(a1.mhp * XXmasGearBattle.HOLLY_COAL_HP_RATE)
	_check("holly_0_coal_fixed_dmg_on_turn3", no_t2 and _approx(500000.0 - e_coal.hp, expect_coal, 1.0),
		{"no_t2": no_t2, "lost": 500000.0 - e_coal.hp, "expect": expect_coal})
	XXmasGearBattle.end_battle(logic0)

	# 1 暖炉余温：第 3 回合末给血量比例最低队友回 15% 最大生命
	a1.equips.fill(null)
	a1.hp = floorf(a1.mhp * 0.8)
	a2.hp = floorf(a2.mhp * 0.3)
	_equip_direct(a1, _make_clean_xmas_item(xy, "armor", XXmas.ARMOR_HOLLY_RING, {"holly": 1}))
	var logic1 := _make_battle(xy, [_make_dummy_enemy()], 602)
	XXmasGearBattle.battle_setup(logic1)
	var a1_before := a1.hp
	var a2_before := a2.hp
	logic1.turn = 3
	XXmasGearBattle.turn_end(logic1)
	_check("holly_1_hearth_heals_lowest_ratio_ally",
		_approx(a1.hp, a1_before) and _approx(a2.hp - a2_before, floorf(a2.mhp * XXmasGearBattle.HOLLY_HEARTH_HEAL_RATE * a2.rec), 1.0))
	XXmasGearBattle.end_battle(logic1)

	# 2 偷塞糖果：开战我方全体获得 10% 最大生命护盾
	a1.equips.fill(null)
	a1.hp = a1.mhp
	a2.hp = a2.mhp
	a1.shield = 0.0
	a2.shield = 0.0
	_equip_direct(a1, _make_clean_xmas_item(xy, "armor", XXmas.ARMOR_HOLLY_RING, {"holly": 2}))
	var logic2 := _make_battle(xy, [_make_dummy_enemy()], 603)
	a1.shield = 0.0  # T802：setup() 已接 F 挂点 1、开场就发过一次护盾；清零后单独再调一次，只看这一次的量
	a2.shield = 0.0
	XXmasGearBattle.battle_setup(logic2)
	_check("holly_2_candy_party_shield",
		_approx(a1.shield, floorf(a1.mhp * XXmasGearBattle.HOLLY_CANDY_SHIELD_RATE), 1.0)
		and _approx(a2.shield, floorf(a2.mhp * XXmasGearBattle.HOLLY_CANDY_SHIELD_RATE), 1.0))
	a1.shield = 0.0
	a2.shield = 0.0
	XXmasGearBattle.end_battle(logic2)

	# 3 漩涡触角：普攻 12% 几率降物防 20%（非普攻不触发）
	a1.equips.fill(null)
	_equip_direct(a1, _make_clean_xmas_item(xy, "armor", XXmas.ARMOR_HOLLY_RING, {"holly": 3}))
	var e_vx := _make_dummy_enemy({}, [], 50000.0)
	var def_before := e_vx.def
	var logic3 := _make_battle(xy, [e_vx], 604)
	XXmasGearBattle.battle_setup(logic3)
	var non_atk := _make_skill(99070, 1, 1, 1)
	var non_atk_triggered := false
	for _i in range(30):
		XXmasGearBattle.after_apply(logic3, a1, non_atk, e_vx, {"missed": false, "evaded": false, "hp": 100.0})
		if e_vx.is_state_affected(XXmasGearBattle.STATE_HOLLY_VORTEX_DEF):
			non_atk_triggered = true
			break
	var basic_atk := XDB.rec("Skills", a1.attack_skill_id())
	var atk_triggered := false
	for _i in range(60):
		e_vx.remove_state(XXmasGearBattle.STATE_HOLLY_VORTEX_DEF)
		XXmasGearBattle.after_apply(logic3, a1, basic_atk, e_vx, {"missed": false, "evaded": false, "hp": 100.0})
		if e_vx.is_state_affected(XXmasGearBattle.STATE_HOLLY_VORTEX_DEF):
			atk_triggered = true
			break
	_check("holly_3_vortex_basic_attack_def_down",
		not non_atk_triggered and atk_triggered and _approx(e_vx.def, def_before * XXmasGearBattle.HOLLY_VORTEX_DEF_RATE, 1.0),
		{"non_atk": non_atk_triggered, "atk": atk_triggered, "def0": def_before, "def1": e_vx.def})
	XXmasGearBattle.end_battle(logic3)


# ==== 9. 可回退开关与天启篇零影响 ====
func _test_toggle_and_tianqi_zero_impact() -> void:
	var xy := XState.new_game(3, 1, [8])
	XState.current = xy
	var a: XActor = xy.members()[0]
	a.change_level(70)
	a.equips.fill(null)
	var tree := _make_clean_xmas_item(xy, "weapon", XXmas.WEAPON_TREE)
	_equip_direct(a, tree)
	var fire_sk := _make_skill(99080, 2, 1, 2)

	# 关开关：全部回退
	XXmasGearBattle.ENABLED = false
	var e := _make_dummy_enemy({2: 1.0, 6: 0.5, 3: 0.5})
	var r_off := XDamage.calculate(fire_sk, a, e, {"rawValue": 1000.0, "variance": false})
	_check("toggle_off_restores_original_element", int(r_off.breakdown.row.element) == 2 and XDamage.action_elements(fire_sk, a) == [2])
	XXmasGearBattle.ENABLED = true

	# 切到启封档：即使硬塞克隆活动件也不生效、不改随机流、to_dict 不变
	var tq := Kit.new_game()
	XState.current = tq
	var ta: XActor = tq.members()[0]
	ta.change_level(70)
	var fake_tree := tree.duplicate(true)
	var w_slot := _slot_of(ta, 1)
	var saved_w = ta.equips[w_slot]
	ta.equips[w_slot] = fake_tree
	var r_tq := XDamage.calculate(fire_sk, ta, e, {"rawValue": 1000.0, "variance": false})
	var tq_logic := _make_battle(tq, [_make_dummy_enemy()], 777)
	var rng_before := tq_logic._rule().next_float("probe", "a")
	var tq_logic2 := _make_battle(tq, [_make_dummy_enemy()], 777)
	var tq_before := JSON.stringify(tq.to_dict())
	var l_setup := XXmasGearBattle.battle_setup(tq_logic2)
	var l_tb := XXmasGearBattle.turn_begin(tq_logic2)
	var l_hit := XXmasGearBattle.after_apply(tq_logic2, ta, fire_sk, tq_logic2.enemies[0], {"missed": false, "evaded": false, "hp": 100.0})
	var l_te := XXmasGearBattle.turn_end(tq_logic2)
	var rng_after := tq_logic2._rule().next_float("probe", "a")
	var tq_after := JSON.stringify(tq.to_dict())
	ta.equips[w_slot] = saved_w
	_check("tianqi_zero_impact_damage_hooks_and_rng",
		int(r_tq.breakdown.row.element) == 2
		and XDamage.action_elements(fire_sk, ta) == [2]
		and XXmasGearBattle.damage_ops(fire_sk, ta, e).is_empty()
		and l_setup.is_empty() and l_tb.is_empty() and l_hit.is_empty() and l_te.is_empty()
		and _approx(rng_before, rng_after)
		and tq_after == tq_before,
		{"elem": r_tq.breakdown.row.element, "ae": XDamage.action_elements(fire_sk, ta), "ops": XXmasGearBattle.damage_ops(fire_sk, ta, e).size(), "rng": [rng_before, rng_after], "dict_same": tq_after == tq_before})

	# 切回西游档仍正常生效（西游 -> 启封 -> 西游）
	XState.current = xy
	_check("roundtrip_back_to_xiyou_still_works", XDamage.action_elements(fire_sk, a) == [6, 3])


func _run() -> void:
	XXmas.ENABLED = true
	XXmasGear.ENABLED = true
	XXmasGearBattle.ENABLED = true
	XXmas.reset_clock_overrides()
	_test_records_and_isolation()
	_test_assimilation_elements_and_resistance()
	_test_assimilation_pierce()
	_test_assimilation_dedup()
	_test_lantern_no_recursion()
	_test_shadow_ice()
	_test_four_pieces()
	_test_holly_ring_four()
	_test_toggle_and_tianqi_zero_impact()
	XXmas.ENABLED = true
	XXmasGear.ENABLED = true
	XXmasGearBattle.ENABLED = true
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
