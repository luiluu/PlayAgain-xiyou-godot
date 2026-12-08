extends Node
## T702 西游档 142 天海麒麟星移植漏项与原版坏点修复专项：
## 覆盖 A1(AI 141..166 估伤)、A2(旧档小爱莉与 12 角色补发)、B1(三誓序列/三教极元/人问地问/圣剑三绝/天剑+50%)、
## B2(全部光环与战甲共享)、B3(W73 扣半蓝与 W73/74/75 神圣增伤)、B4(法宝 49 空状态 2498、铁匠 0 价不动)、
## B5(战甲去套装 201 串号)、B6(10107 未闭合标签)、B7(CE 2500 无锁死/无少扣/无双叠 + 老档自愈)、
## B8(保持原样)、B9(10101 领袖登记)、B10(10104 35% 再动)、B11(CE 9039 三瑕疵)、B13(CE 1438 提示)、
## 既有装备实例双向同步、回退开关覆盖、XIYOU_REC_FAST 一致性、天启篇零影响、修前修后木桩量数。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
var passed := 0
var total := 0


func check(tag: String, ok: bool, detail = null) -> void:
	total += 1
	if ok:
		passed += 1
	else:
		print("FAIL ", tag, " ", JSON.stringify(detail).left(400))


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var was_en := XQilinxing.ENABLED
	var was_bf := XQilinxing.GAP_BACKFILL
	var was_ai := XSmartAI.FIX_IMPORTED_AI_BALANCE
	XMessageBox.auto = true

	XQilinxing.ENABLED = true
	XQilinxing.GAP_BACKFILL = true
	XSmartAI.FIX_IMPORTED_AI_BALANCE = true
	XQilinxing.clear_cache()

	_check_a1_smart_ai()
	_check_a2_backfill()
	_check_b1_sanshi_and_states()
	_check_b2_auras_and_armors()
	_check_b3_weapons_and_sync()
	await _check_b3_b5_recipes_scheme_a()
	_check_b4_fabao49_and_shop()
	_check_b5_suit201_and_sync()
	_check_b6_10107()
	await _check_b7_ce2500_and_heal()
	_check_b8_b9_b10()
	await _check_b11_ce9039()
	await _check_b13_ce1438()
	_check_fast_path_and_rollback()
	_check_tianqi_zero_impact()
	_bench_before_after()

	XQilinxing.ENABLED = was_en
	XQilinxing.GAP_BACKFILL = was_bf
	XSmartAI.FIX_IMPORTED_AI_BALANCE = was_ai
	XQilinxing.clear_cache()
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	get_tree().quit(0 if passed == total else 1)


func _make_xiyou(lv := 60, slots := [142, 1]) -> XState:
	var s := XState.new_game_blank()
	s.random_master = XRandomStream.hex64(20261205)
	s.set_switch(2494, true)
	s.actor_max_level = 99
	XState.current = s
	for aid in slots:
		if int(aid) > 0:
			s.add_actor(int(aid))
	for i in 5:
		s.set_battle_slot(i, int(slots[i]) if i < slots.size() else 0)
	for aid in slots:
		if int(aid) > 0:
			var a := s.actor(int(aid))
			a.change_level(lv)
			a.param_mark_dirty()
			a.refresh_passive()
			a.recover_all()
	return s


func _make_battle(s: XState, troop_id := 1, seed_hex := "0000000000000702") -> XBattleLogic:
	var logic := XBattleLogic.new()
	logic.setup(troop_id, s, XBattleRandom.create(seed_hex))
	return logic


func _equip_base(s: XState, a: XActor, kind: String, base_id: int, slot: int) -> Dictionary:
	var item := XGear.template(kind, base_id)
	s.register_gear(item)
	a.equips[slot] = item
	a.param_mark_dirty()
	a.refresh_passive()
	return item


class FakeHost extends Node:
	var state: XState
	var toasts: Array = []
	func toast(msg: String) -> void:
		toasts.append(msg)
	func refresh_events() -> void:
		pass


func _vars_array(s: XState) -> Array:
	var arr := []
	arr.resize(1600)
	arr.fill(0)
	for k in s.variables:
		var idx := int(k)
		if idx >= 0 and idx < arr.size():
			arr[idx] = s.variables[k]
	return arr


func _run_ce(s: XState, ce_id: int) -> Array:
	var host := FakeHost.new()
	host.state = s
	add_child(host)
	var ce := XDB.rec("CommonEvents", ce_id)
	var interp := MVInterpreter.new(host, 4, 0, ce.get("list", []))
	await interp.run()
	var out := host.toasts.duplicate()
	host.queue_free()
	return out


# ---- 1. A1：smart_ai.gd:765 141..166 估伤修复 ----
func _check_a1_smart_ai() -> void:
	var s := _make_xiyou(60, [142, 147, 159])
	s.set_variable(1540, 100)
	_equip_base(s, s.actor(142), "weapon", 73, 0)
	_equip_base(s, s.actor(142), "armor", 49, 12)
	var logic := _make_battle(s, 5)  # 守层者克力（50万血），测试标配 142 在输出与治疗间的选择
	var a142: XActor = logic.actors[0]
	var a147: XActor = logic.actors[1]
	var a159: XActor = logic.actors[2]
	for ac in logic.actors:
		ac.recover_all()
		ac.tp = 100.0
		ac.add_state(2589)  # 全队满血满蓝满 TP 且已有麒麟神气与麒麟之气（recover_all 会清开战 2590，补回）
		ac.add_state(2590)
	var foe: XBattler = logic.enemies[0]
	var sk98 := XDB.rec("Skills", 10098)
	var atk := XDB.rec("Skills", 1)

	XSmartAI.FIX_IMPORTED_AI_BALANCE = true
	var d142_on := XSmartAI.new(logic, a142)._safe_damage(a142, foe, sk98)
	var d147_on := XSmartAI.new(logic, a147)._safe_damage(a147, foe, atk)
	var d159_on := XSmartAI.new(logic, a159)._safe_damage(a159, foe, atk)
	var pick_on := XSmartAI.choose(logic, a142)

	XSmartAI.FIX_IMPORTED_AI_BALANCE = false
	var d142_off := XSmartAI.new(logic, a142)._safe_damage(a142, foe, sk98)
	var d147_off := XSmartAI.new(logic, a147)._safe_damage(a147, foe, atk)
	var d159_off := XSmartAI.new(logic, a159)._safe_damage(a159, foe, atk)
	var pick_off := XSmartAI.choose(logic, a142)
	XSmartAI.FIX_IMPORTED_AI_BALANCE = true

	check("a1_142_100x", d142_off > 0.0 and is_equal_approx(d142_on / d142_off, 100.0), [d142_on, d142_off])
	check("a1_147_100x", d147_off > 0.0 and is_equal_approx(d147_on / d147_off, 100.0), [d147_on, d147_off])
	check("a1_159_100x", d159_off > 0.0 and is_equal_approx(d159_on / d159_off, 100.0), [d159_on, d159_off])
	check("a1_142_picks_attack_over_heal", int(pick_on.get("skill", {}).get("id", 0)) in [10098, 10099, 10100], pick_on)
	check("a1_142_on_scores_higher_than_off", float(pick_on.get("score", 0.0)) > float(pick_off.get("score", 0.0)), [pick_on.get("score"), pick_off.get("score")])
	logic.end_battle(0)


# ---- 2. A2：installTransplantGapBackfillRuntime 原版 1:1 移植 ----
func _check_a2_backfill() -> void:
	# 构造模拟旧西游档：无 _transplantGapBackfill、已领小爱莉(4,11,A)、有 151/154/159(带 10439) 与仓库 150
	var s := XState.new_game_blank()
	s.set_switch(2494, true)
	s.flags.erase(XQilinxing.BACKFILL_FLAG)
	s.set_self_switch(4, 11, "A", true)
	for aid in [151, 154, 159]:
		s.add_actor(aid)
	s.saved_actors.append(150)
	s.actor(159).learn_skill(10439)
	s.actor(159).forget_skill(10621)
	for aid in [150, 151, 154, 159]:
		for sid in XQilinxing.GIFT_SKILLS:
			s.actor(aid).forget_skill(sid)
	var raw := s.to_dict()

	# 开关关时不补发
	XQilinxing.GAP_BACKFILL = false
	var s_off := XState.from_dict(raw.duplicate(true))
	check("a2_off_no_eli", s_off.gear_count("armor", 135) == 0 and s_off.gear_count("armor", 134) == 0, [s_off.gear_count("armor", 135), s_off.gear_count("armor", 134)])
	check("a2_off_no_qinli_swap", s_off.actor(159).skill_ids.has(10439))

	# 开关开时读档补发全项
	XQilinxing.GAP_BACKFILL = true
	var s_on := XState.from_dict(raw.duplicate(true))
	check("a2_eli_135_134", s_on.gear_count("armor", 135) == 1 and s_on.gear_count("armor", 134) == 1, [s_on.gear_count("armor", 135), s_on.gear_count("armor", 134)])
	check("a2_gear_151_154_159", s_on.gear_count("weapon", 4000) == 1 and s_on.gear_count("weapon", 83) == 1 and s_on.gear_count("armor", 128) == 1)
	check("a2_qinli_flurry_swap", not s_on.actor(159).skill_ids.has(10439) and s_on.actor(159).skill_ids.has(10621))
	check("a2_gift_skills_party_and_warehouse", s_on.actor(150).skill_ids.has(1244) and s_on.actor(151).skill_ids.has(1240) and s_on.actor(159).skill_ids.has(1242))
	check("a2_flag_set", int(s_on.flags.get(XQilinxing.BACKFILL_FLAG, 0)) == XQilinxing.BACKFILL_REVISION)

	# 二次读档幂等不重复发
	var s_again := XState.from_dict(s_on.to_dict())
	check("a2_idempotent", s_again.gear_count("armor", 135) == 1 and s_again.gear_count("armor", 134) == 1 and s_again.gear_count("weapon", 4000) == 1)

	# 新开档自带 revision=1，若后续直接设 self_switch 也不再走旧档补发
	var s_new := XState.new_game_blank()
	check("a2_new_game_marked", int(s_new.flags.get(XQilinxing.BACKFILL_FLAG, 0)) == XQilinxing.BACKFILL_REVISION)

	# R1 P2-1：A134 存普通仓、A135 存星级仓、W83 存普通仓、A128 存星级仓，老档读档不得重复补发
	var tmp_sw := OS.get_temp_dir().path_join("t702_star_wh_%d.json" % Time.get_ticks_usec())
	var prev_sw_path := XStarWarehouse.path_override
	XStarWarehouse.path_override = tmp_sw
	XStarWarehouse._loaded_path = "<unloaded>"
	var s_wh := XState.new_game_blank()
	s_wh.set_switch(2494, true)
	s_wh.flags.erase(XQilinxing.BACKFILL_FLAG)
	s_wh.set_self_switch(4, 11, "A", true)
	s_wh.add_actor(154)
	s_wh.add_actor(159)
	XWarehouse.create(s_wh, "<仓库:999>")
	s_wh.gain_gear("armor", 134, 1)
	s_wh.gain_gear("armor", 135, 1)
	s_wh.gain_gear("weapon", 83, 1)
	s_wh.gain_gear("armor", 128, 1)
	var bag_134: Dictionary = s_wh.gear.filter(func(e): return e.kind == "armor" and int(e.base) == 134)[0]
	var bag_135: Dictionary = s_wh.gear.filter(func(e): return e.kind == "armor" and int(e.base) == 135)[0]
	var bag_83: Dictionary = s_wh.gear.filter(func(e): return e.kind == "weapon" and int(e.base) == 83)[0]
	var bag_128: Dictionary = s_wh.gear.filter(func(e): return e.kind == "armor" and int(e.base) == 128)[0]
	check("a2_wh_deposit_134", XWarehouse.deposit(s_wh, "armor", bag_134))
	check("a2_wh_deposit_83", XWarehouse.deposit(s_wh, "weapon", bag_83))
	check("a2_sw_deposit_135", XStarWarehouse.deposit_gear(s_wh, bag_135) == "")
	check("a2_sw_deposit_128", XStarWarehouse.deposit_gear(s_wh, bag_128) == "")
	var raw_wh := s_wh.to_dict()
	var s_wh_re := XState.from_dict(raw_wh)
	check("a2_no_dup_normal_and_star_wh",
		s_wh_re.gear_count("armor", 134) == 0 and s_wh_re.gear_count("armor", 135) == 0
		and s_wh_re.gear_count("weapon", 83) == 0 and s_wh_re.gear_count("armor", 128) == 0,
		[s_wh_re.gear_count("armor", 134), s_wh_re.gear_count("armor", 135), s_wh_re.gear_count("weapon", 83), s_wh_re.gear_count("armor", 128)])
	check("a2_wh_kept_originals",
		XStarWarehouse.gear().size() == 2 and int(s_wh_re.warehouses["仓库"].items.armor.size()) == 1 and int(s_wh_re.warehouses["仓库"].items.weapon.size()) == 1)
	DirAccess.remove_absolute(tmp_sw)
	DirAccess.remove_absolute(tmp_sw.trim_suffix(".json") + ".ksv")
	XStarWarehouse.path_override = prev_sw_path
	XStarWarehouse._loaded_path = "<unloaded>"


# ---- 3. B1：三誓动作序列、三教极元 2733/2735/2737、人问/地问 2734/2736、圣剑三绝 10592、天剑 +50% ----
func _check_b1_sanshi_and_states() -> void:
	var s := _make_xiyou(60, [142])
	s.set_variable(1540, 100)
	var a := s.actor(142)
	var logic := _make_battle(s, 470)  # 高血量目标，避免动作序列中途击杀清掉人问/地问状态
	var foe: XBattler = logic.enemies[0]

	# 未穿 135：whole 1 段 + target 2 段 + 10108(+1 段)=4 段（天剑 1+4=5 段），挂 2733 给自身 + 2734 给目标
	var mat_before := a.param(4)
	var def_before := a.param(3)
	var elem_before := XDamage.own_bonus(a, 3)
	var ai := XSmartAI.new(logic, a)
	check("b1_hits_10108_ren", int(ai.seq_hits(a, XDB.rec("Skills", 10098))) == 4, ai.seq_hits(a, XDB.rec("Skills", 10098)))
	check("b1_hits_10108_di", int(ai.seq_hits(a, XDB.rec("Skills", 10099))) == 4, ai.seq_hits(a, XDB.rec("Skills", 10099)))
	check("b1_hits_10108_tian", int(ai.seq_hits(a, XDB.rec("Skills", 10100))) == 5, ai.seq_hits(a, XDB.rec("Skills", 10100)))

	# 实际运行三誓动作序列（通过 XActionSequence，屏蔽 CE 9024/9025 追击干扰单独验）
	XActionSequence.create(logic, a, XDB.rec("Skills", 10098), [foe]).run()
	check("b1_ren_adds_2733_2734", a.is_state_affected(2733) and foe.is_state_affected(2734), [a.state_ids, foe.state_ids])
	a.param_mark_dirty()
	check("b1_2733_boosts_mat_def_elem", a.param(4) > mat_before and a.param(3) > def_before and is_equal_approx(XDamage.own_bonus(a, 3) - elem_before, 0.5),
		[a.param(4), mat_before, a.param(3), def_before, XDamage.own_bonus(a, 3) - elem_before])

	XActionSequence.create(logic, a, XDB.rec("Skills", 10099), [foe]).run()
	check("b1_di_adds_2735_2736", a.is_state_affected(2735) and foe.is_state_affected(2736), [a.state_ids, foe.state_ids])

	XActionSequence.create(logic, a, XDB.rec("Skills", 10100), [foe]).run()
	check("b1_tian_adds_2737", a.is_state_affected(2737), a.state_ids)

	# 穿 Armor 135（特性 43 给 10592 圣剑三绝）：人+3→7 段、地+3→7 段、天+2→7 段
	_equip_base(s, a, "armor", 135, 3)
	var ai2 := XSmartAI.new(logic, a)
	check("b1_135_hits_ren_7", int(ai2.seq_hits(a, XDB.rec("Skills", 10098))) == 7, ai2.seq_hits(a, XDB.rec("Skills", 10098)))
	check("b1_135_hits_di_7", int(ai2.seq_hits(a, XDB.rec("Skills", 10099))) == 7, ai2.seq_hits(a, XDB.rec("Skills", 10099)))
	check("b1_135_hits_tian_7", int(ai2.seq_hits(a, XDB.rec("Skills", 10100))) == 7, ai2.seq_hits(a, XDB.rec("Skills", 10100)))

	# 天剑对携带人问(2734)/地问(2736)目标 +50% 且双状态不叠成 ×2.25
	var sk100 := XDB.rec("Skills", 10100)
	var vars := _vars_array(s)
	foe.clear_states()
	var dmg_plain := XDamage.preview_hit(sk100, a, foe, {"vars": vars})
	foe.add_state(2734)
	var dmg_renwen := XDamage.preview_hit(sk100, a, foe, {"vars": vars})
	foe.clear_states()
	foe.add_state(2736)
	var dmg_diwen := XDamage.preview_hit(sk100, a, foe, {"vars": vars})
	foe.add_state(2734)
	var dmg_both := XDamage.preview_hit(sk100, a, foe, {"vars": vars})
	check("b1_tian_renwen_1.5x", dmg_plain > 0.0 and absf(dmg_renwen / dmg_plain - 1.5) < 0.02, [dmg_plain, dmg_renwen])
	check("b1_tian_diwen_ge_1.5x", dmg_diwen / dmg_plain >= 1.48 and dmg_diwen / dmg_plain <= 1.65, [dmg_plain, dmg_diwen])
	check("b1_tian_both_no_double_stack", absf(dmg_both - dmg_diwen) <= 2.0, [dmg_diwen, dmg_both])
	logic.end_battle(0)


# ---- 4. B2：全部光环与战甲共享 ----
func _check_b2_auras_and_armors() -> void:
	var s := _make_xiyou(60, [142, 1])
	var a142 := s.actor(142)
	var ally := s.actor(1)
	for sid in [10616, 10617, 10618, 10619]:
		a142.learn_skill(sid)
	XSkillShare.refresh(s, s.party_skills)
	check("b2_share_10102_10105", ally.skill_ids.has(10102) and ally.skill_ids.has(10105), ally.skill_ids)
	check("b2_share_advance_10616_10619", ally.skill_ids.has(10616) and ally.skill_ids.has(10617) and ally.skill_ids.has(10618) and ally.skill_ids.has(10619))

	# Armor 134 御天麒麟 → 共享 4892 御天光环，并开战给队友挂 State 2291（回血蓝TP+50%、减伤 18000）
	_equip_base(s, a142, "armor", 134, 3)
	XSkillShare.refresh(s, s.party_skills)
	check("b2_armor134_shares_4892", a142.skill_ids.has(4892) and ally.skill_ids.has(4892))
	var logic := _make_battle(s, 1)
	check("b2_4892_pushes_state_2291", logic.actors[1].is_state_affected(2291), logic.actors[1].state_ids)
	var hre: Dictionary = logic.actors[1].passive_cache().harmRe
	var all_yutian_elems := XQilinxing.YUTIAN_ELEMENTS.all(func(e): return float(hre.get(int(e), 0.0)) >= 18000.0)
	check("b2_2291_regen_and_mit_all_elems", logic.actors[1].xparam(7) >= 0.5 and all_yutian_elems,
		[logic.actors[1].xparam(7), hre])
	logic.end_battle(0)

	# Armor 7989 麒麟啸风甲（在 142 未进阶时）→ 共享 1 阶 10616 麒麟光环
	var s2 := _make_xiyou(60, [142, 1])
	_equip_base(s2, s2.actor(142), "armor", 7989, 3)
	XSkillShare.refresh(s2, s2.party_skills)
	check("b2_armor7989_shares_10616", s2.actor(142).skill_ids.has(10616) and s2.actor(1).skill_ids.has(10616))


# ---- 5. B3：W73 保留原版 MMP×0.5（R1 P1-1）+ W73/74/75 神圣增伤 + 老档实例双向同步 ----
func _check_b3_weapons_and_sync() -> void:
	var s := _make_xiyou(60, [142])
	var a := s.actor(142)
	var holy_bare := XDamage.own_bonus(a, 8)
	var w73 := _equip_base(s, a, "weapon", 73, 0)
	check("b3_w73_keeps_half_mmp_trait", (w73.traits as Array).any(func(t): return int(t.code) == 21 and int(t.dataId) == 1 and is_equal_approx(float(t.value), 0.5)))
	check("b3_w73_holy_150", is_equal_approx(XDamage.own_bonus(a, 8) - holy_bare, 1.5), XDamage.own_bonus(a, 8) - holy_bare)
	_equip_base(s, a, "weapon", 74, 0)
	check("b3_w74_holy_200", is_equal_approx(XDamage.own_bonus(a, 8) - holy_bare, 2.0), XDamage.own_bonus(a, 8) - holy_bare)
	_equip_base(s, a, "weapon", 75, 0)
	check("b3_w75_holy_250", is_equal_approx(XDamage.own_bonus(a, 8) - holy_bare, 2.5), XDamage.own_bonus(a, 8) - holy_bare)

	# 老档已有原版 W73（带原版 MMP×0.5 + 宝珠额外神圣 +0.30）：读档同步 + 关开关双向还原
	XQilinxing.ENABLED = false
	XQilinxing.clear_cache()
	var s_old := _make_xiyou(60, [142])
	var old_w73 := _equip_base(s_old, s_old.actor(142), "weapon", 73, 0)
	old_w73.note = str(old_w73.note) + "\n<Element Amplify 8: +30%>"
	old_w73["yep"] = {"elementAmplify": {"8": 0.3}}
	var raw_old := s_old.to_dict()

	XQilinxing.ENABLED = true
	XQilinxing.clear_cache()
	var s_reloaded := XState.from_dict(raw_old.duplicate(true))
	var w_after: Dictionary = s_reloaded.actor(142).equips[0]
	check("b3_old_w73_sync_holy_keep_orb", is_equal_approx(float(w_after.yep.elementAmplify.get("8", 0.0)), 1.8), w_after.yep.elementAmplify)
	check("b3_old_w73_sync_keeps_half_trait", (w_after.traits as Array).any(func(t): return int(t.code) == 21 and int(t.dataId) == 1 and is_equal_approx(float(t.value), 0.5)))

	XQilinxing.ENABLED = false
	XQilinxing.clear_cache()
	var s_back := XState.from_dict(s_reloaded.to_dict())
	var w_back: Dictionary = s_back.actor(142).equips[0]
	check("b3_old_w73_rollback_holy", is_equal_approx(float(w_back.yep.elementAmplify.get("8", 0.0)), 0.3), w_back.yep.elementAmplify)
	check("b3_old_w73_rollback_half_trait", (w_back.traits as Array).any(func(t): return int(t.code) == 21 and int(t.dataId) == 1 and is_equal_approx(float(t.value), 0.5)))
	XQilinxing.ENABLED = true
	XQilinxing.clear_cache()


# ---- 5b. B3/B5 方案 A（Kyo 12-05 定案，仅西游档）：专武图纸掉落/配方 463/464、战甲配方 460/462 ----
func _check_b3_b5_recipes_scheme_a() -> void:
	var s := _make_xiyou(60, [142])
	# E584 / E601 各 0.5% 掉 3501 / 3502
	var e584_extra := XBattleLogic._extra_drops(XDB.rec("Enemies", 584))
	var e601_extra := XBattleLogic._extra_drops(XDB.rec("Enemies", 601))
	check("b3a_e584_drops_3501_0.5pct", e584_extra.any(func(d): return int(d.kind) == 1 and int(d.id) == XQilinxing.ITEM_BP_W74 and is_equal_approx(float(d.rate), 0.005)), e584_extra)
	check("b3a_e601_drops_3502_0.5pct", e601_extra.any(func(d): return int(d.kind) == 1 and int(d.id) == XQilinxing.ITEM_BP_W75 and is_equal_approx(float(d.rate), 0.005)), e601_extra)
	var bp74 := XDB.rec("Items", XQilinxing.ITEM_BP_W74)
	var bp75 := XDB.rec("Items", XQilinxing.ITEM_BP_W75)
	check("b3a_bp_items_valid",
		str(bp74.get("name", "")) == "配方:麒麟对剑*极" and int(bp74.effects[0].dataId) == 1298
		and str(bp75.get("name", "")) == "配方:麒麟对剑*星" and int(bp75.effects[0].dataId) == 1299,
		[bp74.get("name"), bp75.get("name")])

	# CE 1298/1299 学 466/467（T757 从 463/464 迁至无冲突表外号段）；W73 + 236×50 → W74；W74 + 640×50 → W75
	await _run_ce(s, 1298)
	await _run_ce(s, 1299)
	var r_w74 := XCrafting.recipe(XQilinxing.RECIPE_W74)
	var r_w75 := XCrafting.recipe(XQilinxing.RECIPE_W75)
	check("b3a_ce_learns_w74_w75", not r_w74.is_empty() and not r_w75.is_empty() and XCrafting.known(s, r_w74) and XCrafting.known(s, r_w75))
	s.gain_gear("weapon", 73, 1)
	s.gain_item(236, 50)
	check("b3a_rw74_craftable", XCrafting.craftable(s, r_w74))
	var out74 := XCrafting.craft(s, r_w74, 0.0)
	check("b3a_rw74_crafted_w74", int(out74.get("id", 0)) == 74 and s.gear_count("weapon", 73) == 0 and s.gear_count("weapon", 74) == 1 and s.item_count(236) == 0)
	var w74_inst: Dictionary = s.gear.filter(func(e): return e.kind == "weapon" and int(e.base) == 74)[0]
	check("b3a_crafted_w74_has_holy200", is_equal_approx(float(w74_inst.get("yep", {}).get("elementAmplify", {}).get("8", 0.0)), 2.0))
	s.gain_item(640, 50)
	check("b3a_rw75_craftable", XCrafting.craftable(s, r_w75))
	var out75 := XCrafting.craft(s, r_w75, 0.0)
	check("b3a_rw75_crafted_w75", int(out75.get("id", 0)) == 75 and s.gear_count("weapon", 74) == 0 and s.gear_count("weapon", 75) == 1 and s.item_count(640) == 0)
	var w75_inst: Dictionary = s.gear.filter(func(e): return e.kind == "weapon" and int(e.base) == 75)[0]
	check("b3a_crafted_w75_has_holy250", is_equal_approx(float(w75_inst.get("yep", {}).get("elementAmplify", {}).get("8", 0.0)), 2.5))

	# CE 9035/9036 学 460/462（珠宝）；Armor 7989×1 + 2530×200 + 2867×5 → Armor 134 / 135
	await _run_ce(s, 9035)
	await _run_ce(s, 9036)
	var r460 := XCrafting.recipe(460)
	var r462 := XCrafting.recipe(462)
	check("b5a_ce_learns_460_462_jewelry",
		not r460.is_empty() and not r462.is_empty()
		and str(r460.category) == "珠宝" and str(r462.category) == "珠宝"
		and XCrafting.known(s, r460) and XCrafting.known(s, r462))
	s.gain_gear("armor", 7989, 2)
	s.gain_item(2530, 400)
	s.gain_item(2867, 10)
	check("b5a_r460_r462_craftable", XCrafting.craftable(s, r460) and XCrafting.craftable(s, r462))
	var out134 := XCrafting.craft(s, r460, 0.0)
	var out135 := XCrafting.craft(s, r462, 0.0)
	check("b5a_crafted_134_135",
		int(out134.get("id", 0)) == 134 and int(out135.get("id", 0)) == 135
		and s.gear_count("armor", 7989) == 0 and s.gear_count("armor", 134) == 1 and s.gear_count("armor", 135) == 1
		and s.item_count(2530) == 0 and s.item_count(2867) == 0)
	await get_tree().process_frame


# ---- 6. B4：法宝 49 空状态 2498 + 铁匠 Map132 EV12 0 价不动 ----
func _check_b4_fabao49_and_shop() -> void:
	var s := _make_xiyou(60, [142])
	var a := s.actor(142)
	var mhp0 := a.param(0)
	var mat0 := a.param(4)
	_equip_base(s, a, "armor", 49, 12)
	check("b4_fabao49_2498_1.2x", a.param(0) >= roundf(mhp0 * 1.19) and a.param(4) >= roundf(mat0 * 1.19), [mhp0, a.param(0), mat0, a.param(4)])

	# 老档已有原版 Armor 49 读档双向同步
	XQilinxing.ENABLED = false
	XQilinxing.clear_cache()
	var s_old49 := _make_xiyou(60, [142])
	_equip_base(s_old49, s_old49.actor(142), "armor", 49, 12)
	var mhp_old := s_old49.actor(142).param(0)
	var raw49 := s_old49.to_dict()
	XQilinxing.ENABLED = true
	XQilinxing.clear_cache()
	var s_re49 := XState.from_dict(raw49.duplicate(true))
	check("b4_old_49_sync_1.2x", s_re49.actor(142).param(0) >= roundf(mhp_old * 1.19), [mhp_old, s_re49.actor(142).param(0)])
	XQilinxing.ENABLED = false
	XQilinxing.clear_cache()
	var s_back49 := XState.from_dict(s_re49.to_dict())
	check("b4_old_49_rollback", s_back49.actor(142).param(0) == mhp_old, [mhp_old, s_back49.actor(142).param(0)])
	XQilinxing.ENABLED = true
	XQilinxing.clear_cache()

	# 铁匠 Map132 EV12 0 价不动（原样保留 [2, 49, 0, 0]）
	var m132 := XDB.map(132)
	var ev12: Dictionary = m132.events[12]
	var zero_49 := 0
	for p in ev12.pages:
		for c in p.list:
			if int(c.code) in [302, 605] and c.parameters.size() >= 4 and int(c.parameters[0]) == 2 and int(c.parameters[1]) == 49 and int(c.parameters[2]) == 0 and int(c.parameters[3]) == 0:
				zero_49 += 1
	check("b4_map132_ev12_0price_untouched", zero_49 == 20, zero_49)


# ---- 7. B5：战甲 133/134/135/7989 去套装 201 串号 ----
func _check_b5_suit201_and_sync() -> void:
	var s := _make_xiyou(60, [142])
	var a := s.actor(142)
	for aid in [133, 134, 135, 7989]:
		_equip_base(s, a, "armor", aid, 3)
		check("b5_no_suit201_%d" % aid, int(XEquipSuits.counts(a).get(201, 0)) == 0, XEquipSuits.counts(a))

	# 老档已有带 201 的 7989 实例：读档自动去掉 201 并同步 ShareSkill→10616
	XQilinxing.ENABLED = false
	XQilinxing.clear_cache()
	var s_old := _make_xiyou(60, [142])
	_equip_base(s_old, s_old.actor(142), "armor", 7989, 3)
	check("b5_off_has_suit201", int(XEquipSuits.counts(s_old.actor(142)).get(201, 0)) == 1)
	var raw := s_old.to_dict()

	XQilinxing.ENABLED = true
	XQilinxing.clear_cache()
	var s_re := XState.from_dict(raw)
	check("b5_old_7989_cleared_suit201", int(XEquipSuits.counts(s_re.actor(142)).get(201, 0)) == 0)
	check("b5_old_7989_share_10616", str(s_re.actor(142).equips[3].note).contains("<ShareSkill:10616>"))


# ---- 8. B6：10107 未闭合标签修复 ----
func _check_b6_10107() -> void:
	var s := _make_xiyou(60, [142])
	var sk := XDB.rec("Skills", 10107)
	check("b6_10107_meta_has_2587", sk.meta.has("StartPushState2587"), sk.meta.keys())
	var logic := _make_battle(s, 1)
	check("b6_battle_pushes_2587_and_2588", logic.actors[0].is_state_affected(2587) and logic.actors[0].is_state_affected(2588), logic.actors[0].state_ids)
	logic.end_battle(0)


# ---- 9. B7：CE 2500 九层锁死/少扣/双叠修复 + 老档自愈 ----
func _check_b7_ce2500_and_heal() -> void:
	# 场景 A：9 层带 3000 积分 → 升 10 层 10589(+10590)，不锁死，补 15000 积分再升 11 层 10591 并忘 10589
	var s := _make_xiyou(60, [142])
	var a := s.actor(142)
	a.forget_skill(10113)
	a.learn_skill(10588)
	s.set_variable(206, 3000)
	await _run_ce(s, 2500)
	check("b7_9_to_10_ok", a.skill_ids.has(10589) and a.skill_ids.has(10590) and not a.skill_ids.has(10588) and not a.skill_ids.has(10591) and s.variable(206) == 0,
		[a.skill_ids.has(10589), a.skill_ids.has(10591), s.variable(206)])
	check("b7_10589_occasion_2", int(XDB.rec("Skills", 10589).occasion) == 2)
	s.set_variable(206, 15000)
	await _run_ce(s, 2500)
	check("b7_10_to_11_no_stack", a.skill_ids.has(10591) and not a.skill_ids.has(10589) and s.variable(206) == 0,
		[a.skill_ids.has(10591), a.skill_ids.has(10589), s.variable(206)])

	# 场景 B：9 层带 15000 积分（不够 18000）→ 只升 10 层、剩 12000 积分，不白嫖连升
	var s2 := _make_xiyou(60, [142])
	var a2 := s2.actor(142)
	a2.forget_skill(10113)
	a2.learn_skill(10588)
	s2.set_variable(206, 15000)
	await _run_ce(s2, 2500)
	check("b7_15000_no_free_jump", a2.skill_ids.has(10589) and not a2.skill_ids.has(10591) and s2.variable(206) == 12000,
		[a2.skill_ids.has(10589), a2.skill_ids.has(10591), s2.variable(206)])

	# 场景 C：9 层带 18000 积分 → 一次连升到 11 层 10591(+10590)，忘 10588 和 10589，扣足 18000
	var s3 := _make_xiyou(60, [142])
	var a3 := s3.actor(142)
	a3.forget_skill(10113)
	a3.learn_skill(10588)
	s3.set_variable(206, 18000)
	await _run_ce(s3, 2500)
	check("b7_18000_double_jump_clean", a3.skill_ids.has(10591) and a3.skill_ids.has(10590) and not a3.skill_ids.has(10588) and not a3.skill_ids.has(10589) and s3.variable(206) == 0,
		[a3.skill_ids.has(10591), a3.skill_ids.has(10589), s3.variable(206)])

	# 老档自愈 1：双持 10589 + 10591 读档自动去 10589、补 10590
	var s_dup := _make_xiyou(60, [142])
	s_dup.actor(142).learn_skill(10589)
	s_dup.actor(142).learn_skill(10591)
	s_dup.actor(142).forget_skill(10590)
	var s_dup_re := XState.from_dict(s_dup.to_dict())
	check("b7_old_save_heal_double_stack", s_dup_re.actor(142).skill_ids.has(10591) and not s_dup_re.actor(142).skill_ids.has(10589) and s_dup_re.actor(142).skill_ids.has(10590))

	# 老档自愈 2：锁死在 10589 读档后可用 CE 2500 正常升到 10591
	var s_lock := _make_xiyou(60, [142])
	s_lock.actor(142).forget_skill(10113)
	s_lock.actor(142).learn_skill(10589)
	s_lock.set_variable(206, 15000)
	var s_lock_re := XState.from_dict(s_lock.to_dict())
	await _run_ce(s_lock_re, 2500)
	check("b7_old_save_heal_locked_10", s_lock_re.actor(142).skill_ids.has(10591) and not s_lock_re.actor(142).skill_ids.has(10589))
	await get_tree().process_frame


# ---- 10. B8 不动 + B9 领袖技能 + B10 踏水 35% 再动 ----
func _check_b8_b9_b10() -> void:
	var s := _make_xiyou(60, [142, 1])
	# B8 保持原样：10098 仍全体 scope=2；CE 9024/9025 无随机分支
	check("b8_10098_scope2_kept", int(XDB.rec("Skills", 10098).scope) == 2)
	check("b8_ce9024_no_rand_kept", not (XDB.rec("CommonEvents", 9024).list as Array).any(func(c): return int(c.code) == 122))
	# B9（R1 P2-4）：142 首位独有领袖技 19601（不复用 B2 全队共享 10102），换到第二位撤销 19601 但保留 10102
	check("b9_lead_skill_distinct", XLeadActor.skill_of(142) == XQilinxing.SKILL_LEAD_DARK_JUSTICE and XLeadActor.skill_of(142) != 10102 and XLeadActor.is_leader(s, 142))
	XPartySkills.finish(s)
	var lead_learners: Array = s.party_skills.get("lead", {}).get("learners", [])
	check("b9_lead_learners_nonempty", lead_learners.has(142) and lead_learners.has(1), lead_learners)
	check("b9_slot0_has_19601_and_10102", s.actor(1).skill_ids.has(XQilinxing.SKILL_LEAD_DARK_JUSTICE) and s.actor(1).skill_ids.has(10102))
	var logic_lead := _make_battle(s, 1)
	check("b9_slot0_battle_pushes_lead_state",
		logic_lead.actors[0].is_state_affected(XQilinxing.STATE_LEAD_DARK_JUSTICE)
		and logic_lead.actors[1].is_state_affected(XQilinxing.STATE_LEAD_DARK_JUSTICE)
		and logic_lead.actors[1].is_state_affected(2584),
		[logic_lead.actors[0].state_ids, logic_lead.actors[1].state_ids])
	var ally_mhp_lead: int = logic_lead.actors[1].param(0)
	logic_lead.end_battle(0)

	# 142 移到第 2 位（slot 1）：领袖技 19601 与状态 19601 均撤销，但 B2 全队光环 10102 与状态 2584 保留
	# R2 P2-6：首位时 142 技能页只列一条「领袖技能；黑暗正义」（10101），队友列一条（19601），说明卡均含原风味句与首位条件
	var scene := XSkillScene.new()
	add_child(scene)
	var st_idx_142: int = scene.types().find(4)
	scene.type_index = maxi(st_idx_142, 0)
	var lead_142: Array = scene.entries().filter(func(sk): return str(sk.get("name", "")) == "领袖技能；黑暗正义")
	check("b9_p26_142_slot0_single_entry", lead_142.size() == 1 and int(lead_142[0].get("id", 0)) == XQilinxing.SKILL_LEAD_DISPLAY, lead_142.map(func(sk): return int(sk.get("id", 0))))
	var txt_142 := "\n".join(XHelpCard.content(lead_142[0], "skill").map(func(r): return str(r[0]))) if not lead_142.is_empty() else ""
	check("b9_p26_142_card_text",
		txt_142.contains(XQilinxing.LEAD_FLAVOR)
		and txt_142.contains(XQilinxing.LEAD_EFFECT_TEXT)
		and not txt_142.contains("为减少卡顿")
		and not txt_142.contains("处于队伍第一位时生效"),
		txt_142)

	scene.actor_index = 1
	var st_idx_ally: int = scene.types().find(4)
	scene.type_index = maxi(st_idx_ally, 0)
	var lead_ally: Array = scene.entries().filter(func(sk): return str(sk.get("name", "")) == "领袖技能；黑暗正义")
	check("b9_p26_ally_slot0_single_entry", lead_ally.size() == 1 and int(lead_ally[0].get("id", 0)) == XQilinxing.SKILL_LEAD_DARK_JUSTICE, lead_ally.map(func(sk): return int(sk.get("id", 0))))
	var txt_ally := "\n".join(XHelpCard.content(lead_ally[0], "skill").map(func(r): return str(r[0]))) if not lead_ally.is_empty() else ""
	check("b9_p26_ally_card_text",
		txt_ally.contains(XQilinxing.LEAD_FLAVOR)
		and txt_ally.contains(XQilinxing.LEAD_EFFECT_TEXT)
		and not txt_ally.contains("为减少卡顿")
		and not txt_ally.contains("处于队伍第一位时生效"),
		txt_ally)

	s.set_battle_slot(0, 1)
	s.set_battle_slot(1, 142)
	XPartySkills.finish(s)
	check("b9_slot1_removes_19601_keeps_10102",
		not s.actor(142).skill_ids.has(XQilinxing.SKILL_LEAD_DARK_JUSTICE)
		and not s.actor(1).skill_ids.has(XQilinxing.SKILL_LEAD_DARK_JUSTICE)
		and s.actor(1).skill_ids.has(10102))
	scene.actor_index = 0
	scene.type_index = maxi(scene.types().find(4), 0)
	var lead_142_off: Array = scene.entries().filter(func(sk): return str(sk.get("name", "")) == "领袖技能；黑暗正义")
	scene.actor_index = 1
	scene.type_index = maxi(scene.types().find(4), 0)
	var lead_ally_off: Array = scene.entries().filter(func(sk): return str(sk.get("name", "")) == "领袖技能；黑暗正义")
	check("b9_p26_slot1_entries", lead_142_off.size() == 1 and int(lead_142_off[0].get("id", 0)) == XQilinxing.SKILL_LEAD_DISPLAY and lead_ally_off.is_empty(),
		[lead_142_off.size(), lead_ally_off.size()])

	# 1 级 142（尚未学 10101）居首位时仍通过 19601 显示唯一一条
	var s_lv1 := _make_xiyou(1, [142, 1])
	XPartySkills.finish(s_lv1)
	scene.actor_index = 0
	scene.type_index = maxi(scene.types().find(4), 0)
	var lead_lv1: Array = scene.entries().filter(func(sk): return str(sk.get("name", "")) == "领袖技能；黑暗正义")
	check("b9_p26_lv1_slot0_shows_19601", lead_lv1.size() == 1 and int(lead_lv1[0].get("id", 0)) == XQilinxing.SKILL_LEAD_DARK_JUSTICE,
		lead_lv1.map(func(sk): return int(sk.get("id", 0))))
	scene.queue_free()
	XState.current = s

	var logic_nolead := _make_battle(s, 1)
	check("b9_slot1_battle_no_lead_state",
		not logic_nolead.actors[0].is_state_affected(XQilinxing.STATE_LEAD_DARK_JUSTICE)
		and not logic_nolead.actors[1].is_state_affected(XQilinxing.STATE_LEAD_DARK_JUSTICE)
		and logic_nolead.actors[0].is_state_affected(2584)
		and ally_mhp_lead > logic_nolead.actors[0].param(0),
		[ally_mhp_lead, logic_nolead.actors[0].param(0)])
	logic_nolead.end_battle(0)
	# B10：10104 踏水无痕在 action_plus_set 包含 1.0 与 0.35 两项
	var aps := s.actor(142).action_plus_set()
	check("b10_tashui_1.0_and_0.35", aps.has(1.0) and aps.has(0.35), aps)


# ---- 11. B11：CE 9039 三瑕疵修复 ----
func _check_b11_ce9039() -> void:
	# 142 不在队（在仓库）：不涨除魔值
	var s := _make_xiyou(60, [1])
	s.saved_actors.append(142)
	s.actor(142).change_level(60)
	s.set_variable(1540, 0)
	await _run_ce(s, 9039)
	check("b11_not_in_party_no_gain", s.variable(1540) == 0, s.variable(1540))

	# 142 在队且同时有 10110 + 10590 + 10592（穿 135）：一杀只涨 +1（不连涨 +3）
	var s2 := _make_xiyou(60, [142])
	s2.actor(142).learn_skill(10590)
	_equip_base(s2, s2.actor(142), "armor", 135, 3)
	s2.set_variable(1540, 10)
	await _run_ce(s2, 9039)
	check("b11_single_gain_per_kill", s2.variable(1540) == 11, s2.variable(1540))

	# 上限精准 120 / 240 / 290（不溢出到 121 / 241 / 291）
	var s3 := _make_xiyou(60, [142])
	s3.set_variable(1540, 120)
	await _run_ce(s3, 9039)
	check("b11_cap_120", s3.variable(1540) == 120, s3.variable(1540))
	s3.actor(142).learn_skill(10590)
	s3.set_variable(1540, 240)
	await _run_ce(s3, 9039)
	check("b11_cap_240", s3.variable(1540) == 240, s3.variable(1540))
	_equip_base(s3, s3.actor(142), "armor", 135, 3)
	s3.set_variable(1540, 290)
	await _run_ce(s3, 9039)
	check("b11_cap_290", s3.variable(1540) == 290, s3.variable(1540))
	await get_tree().process_frame


# ---- 12. B13：CE 1438 提示去 $gameVariables.value(7989) 误读 ----
func _check_b13_ce1438() -> void:
	var s := _make_xiyou(60, [142])
	var ce := XDB.rec("CommonEvents", 1438)
	var text := ""
	for c in ce.list:
		if int(c.code) == 355:
			text = str(c.parameters[0])
	check("b13_ce1438_fixed_toast", text.contains("获得了麒麟啸风甲！") and not text.contains("7989"), text)
	await get_tree().process_frame


# ---- 13. 快路一致性、共享原表未污染、回退开关 ----
func _check_fast_path_and_rollback() -> void:
	var s := _make_xiyou(60, [142])
	var was_fast := XDB.XIYOU_REC_FAST
	for pair in [["Skills", 10098], ["Skills", 10101], ["Skills", 10107], ["Skills", 10589], ["Skills", 4892], ["States", 2498], ["States", 2733], ["Weapons", 73], ["Armors", 7989], ["Enemies", 584], ["Enemies", 601]]:
		XDB.XIYOU_REC_FAST = true
		var a := XDB.rec(str(pair[0]), int(pair[1]))
		XDB.XIYOU_REC_FAST = false
		var b := XDB.rec(str(pair[0]), int(pair[1]))
		check("fast_eq_slow_%s_%d" % [pair[0], int(pair[1])], is_same(a, b))
	XDB.XIYOU_REC_FAST = was_fast

	# 共享原表未污染
	check("raw_table_w73_untouched", (XDB.table("Weapons")[73].traits as Array).any(func(t): return int(t.code) == 21 and int(t.dataId) == 1 and is_equal_approx(float(t.value), 0.5)))
	check("raw_table_10589_untouched", int(XDB.table("Skills")[10589].occasion) == 3)
	check("raw_table_10101_untouched", str(XDB.table("Skills")[10101].description).contains("处于队伍第一位时生效"))

	# 回退开关 ENABLED=false 精确还原原版
	XQilinxing.ENABLED = false
	XQilinxing.clear_cache()
	check("rollback_10589_occ3", int(XDB.rec("Skills", 10589).occasion) == 3)
	check("rollback_10101_orig_desc", str(XDB.rec("Skills", 10101).description).contains("处于队伍第一位时生效"))
	check("rollback_2498_empty", (XDB.rec("States", 2498).traits as Array).is_empty())
	check("rollback_lead_0", XLeadActor.skill_of(142) == 0)
	check("rollback_tashui_no_0.35", not s.actor(142).action_plus_set().has(0.35))
	check("rollback_out_recs_empty", XDB.rec("Items", XQilinxing.ITEM_BP_W74).is_empty() and XDB.rec("Skills", XQilinxing.SKILL_LEAD_DARK_JUSTICE).is_empty())
	check("rollback_recipes_qilinxing",
		XCrafting.recipe(XQilinxing.RECIPE_YUTIAN).is_empty() and XCrafting.recipe(XQilinxing.RECIPE_MINGDI).is_empty()
		and XCrafting.recipe(XQilinxing.RECIPE_W74).is_empty() and XCrafting.recipe(XQilinxing.RECIPE_W75).is_empty())
	var was_fb := XXiyouForgeBooks.ENABLED
	XXiyouForgeBooks.ENABLED = false
	XXiyouForgeBooks.clear_cache()
	check("rollback_recipes_458", XCrafting.recipes().size() == 458 and XCrafting.recipe(460).is_empty() and XCrafting.recipe(461).is_empty() and XCrafting.recipe(463).is_empty() and XCrafting.recipe(466).is_empty())
	XXiyouForgeBooks.ENABLED = was_fb
	XXiyouForgeBooks.clear_cache()
	XQilinxing.ENABLED = true
	XQilinxing.clear_cache()


# ---- 14. 天启篇零影响（含 R1 P2-2 开局无补发标记 + R1 P2-3 关新 AI 估伤不放大 100 倍） ----
func _check_tianqi_zero_impact() -> void:
	var tq := Kit.new_game()
	check("tq_new_game_no_backfill_flag", not tq.flags.has(XQilinxing.BACKFILL_FLAG), tq.flags.keys())
	tq.add_actor(142)
	tq.actor(142).change_level(60)
	tq.add_actor(146)
	tq.actor(146).change_level(60)
	tq.set_self_switch(4, 11, "A", true)
	var tq_raw := tq.to_dict()

	XQilinxing.ENABLED = true
	XQilinxing.GAP_BACKFILL = true
	XQilinxing.clear_cache()
	var tq_on := XState.from_dict(tq_raw.duplicate(true))
	check("tq_no_backfill", tq_on.gear_count("armor", 135) == 0 and tq_on.gear_count("armor", 134) == 0)
	check("tq_lead_0", XLeadActor.skill_of(142) == 0)
	check("tq_tashui_no_0.35", not tq_on.actor(142).action_plus_set().has(0.35))
	check("tq_no_extra_recipes_or_bps",
		XCrafting.recipes().size() == 458 and XCrafting.recipe(460).is_empty() and XCrafting.recipe(461).is_empty()
		and XCrafting.recipe(463).is_empty() and XCrafting.recipe(XQilinxing.RECIPE_W74).is_empty()
		and XDB.rec("Items", XQilinxing.ITEM_BP_W74).is_empty() and XDB.rec("Items", XQilinxing.ITEM_BP_W75).is_empty()
		and XDB.rec("Skills", XQilinxing.SKILL_LEAD_DARK_JUSTICE).is_empty())
	# R1 P2-3：天启篇档关新 AI 开关，146 普攻估伤保持原版回退值（不被放大 100 倍）
	tq_on.set_battle_slot(0, 146)
	var tq_logic := _make_battle(tq_on, 1)
	var a146: XActor = tq_logic.actors[0]
	var tq_foe: XBattler = tq_logic.enemies[0]
	var atk := XDB.rec("Skills", 1)
	var was_tq_ai := XSmartAI.o_tianqi_smart_ai
	XSmartAI.o_tianqi_smart_ai = false
	XSmartAI.FIX_IMPORTED_AI_BALANCE = true
	var d146_fix_on := XSmartAI.new(tq_logic, a146)._safe_damage(a146, tq_foe, atk)
	XSmartAI.FIX_IMPORTED_AI_BALANCE = false
	var d146_fix_off := XSmartAI.new(tq_logic, a146)._safe_damage(a146, tq_foe, atk)
	XSmartAI.FIX_IMPORTED_AI_BALANCE = true
	XSmartAI.o_tianqi_smart_ai = was_tq_ai
	check("tq_ai_off_146_unchanged", d146_fix_off > 0.0 and is_equal_approx(d146_fix_on, d146_fix_off), [d146_fix_on, d146_fix_off])
	tq_logic.end_battle(0)

	var snap_on := {}
	for pair in [["Skills", 10098], ["Skills", 10101], ["Skills", 10107], ["Skills", 10589], ["Skills", 4892], ["States", 2291], ["States", 2498], ["States", 2733], ["Weapons", 73], ["Armors", 134], ["Armors", 7989], ["Enemies", 584], ["Enemies", 601], ["CommonEvents", 1298], ["CommonEvents", 1299], ["CommonEvents", 2500], ["CommonEvents", 9039]]:
		snap_on["%s:%d" % pair] = JSON.stringify(XDB.rec(str(pair[0]), int(pair[1])))

	XQilinxing.ENABLED = false
	XQilinxing.GAP_BACKFILL = false
	XQilinxing.clear_cache()
	XState.from_dict(tq_raw.duplicate(true))
	for k in snap_on:
		var sp: PackedStringArray = k.split(":")
		var s_off := JSON.stringify(XDB.rec(sp[0], int(sp[1])))
		check("tq_zero_diff_" + k, snap_on[k] == s_off)

	XQilinxing.ENABLED = true
	XQilinxing.GAP_BACKFILL = true
	XQilinxing.clear_cache()


# ---- 15. 修前 vs 修后木桩量数（含非首位与完整首位样本；报协调，不自行压数） ----
func _bench_before_after() -> void:
	var results := {}
	for label in ["before", "after", "after_lead"]:
		var on: bool = (label != "before")
		var with_lead: bool = (label == "after_lead")
		XQilinxing.ENABLED = on
		XSmartAI.FIX_IMPORTED_AI_BALANCE = on
		XQilinxing.clear_cache()
		# 典型 70 级配装：W73 麒麟对剑 + A49 般若 + A135 冥地麒麟 + 神农 10 层 10589 + 除魔 120 + 满级职业技
		var s := _make_xiyou(70, [142, 1])
		s.set_variable(1540, 120)
		var a := s.actor(142)
		a.forget_skill(10113)
		a.learn_skill(10589)
		a.learn_skill(10590)
		_equip_base(s, a, "weapon", 73, 0)
		_equip_base(s, a, "armor", 135, 3)
		_equip_base(s, a, "armor", 49, 12)
		if with_lead:
			XPartySkills.finish(s)
		else:
			XSkillShare.refresh(s, s.party_skills)
		var logic := _make_battle(s, 470, "0000000000007020")
		var b_actor: XActor = logic.actors[0]
		var ally: XActor = logic.actors[1]
		var foe: XBattler = logic.enemies[0]
		var ai := XSmartAI.new(logic, b_actor)
		var ren := XDB.rec("Skills", 10098)
		var di := XDB.rec("Skills", 10099)
		var tian := XDB.rec("Skills", 10100)
		var vars := _vars_array(s)
		var ren_1 := XDamage.preview_hit(ren, b_actor, foe, {"vars": vars})
		var di_1 := XDamage.preview_hit(di, b_actor, foe, {"vars": vars})
		var tian_1 := XDamage.preview_hit(tian, b_actor, foe, {"vars": vars})
		var ren_hits := int(ai.seq_hits(b_actor, ren))
		var di_hits := int(ai.seq_hits(b_actor, di))
		var tian_hits := int(ai.seq_hits(b_actor, tian))
		# 模拟放完人剑→地剑挂上 2733/2735/2734/2736 后的天剑单段伤害
		XActionSequence.create(logic, b_actor, ren, [foe]).run()
		XActionSequence.create(logic, b_actor, di, [foe]).run()
		b_actor.param_mark_dirty()
		var tian_after_1 := XDamage.preview_hit(tian, b_actor, foe, {"vars": vars})
		results[label] = {
			"mmp": b_actor.param(1),
			"mat": b_actor.param(4),
			"ally_mhp": ally.param(0),
			"ally_def": ally.param(3),
			"ally_crit_dmg": float(ally.passive_cache().get("critHarmRi", 0.0)),
			"ren_1": ren_1, "ren_hits": ren_hits, "ren_total": ren_1 * ren_hits,
			"di_1": di_1, "di_hits": di_hits, "di_total": di_1 * di_hits,
			"tian_1": tian_1, "tian_hits": tian_hits, "tian_total": tian_1 * tian_hits,
			"tian_after_states_total": tian_after_1 * tian_hits,
			"combo_est": ren_1 * ren_hits + di_1 * di_hits + tian_after_1 * tian_hits,
		}
		logic.end_battle(0)
	print("BENCH_T702=" + JSON.stringify(results))
	check("bench_recorded", results.has("before") and results.has("after") and results.has("after_lead"))
	check("bench_lead_ally_crit_dmg_plus_25pp",
		is_equal_approx(float(results.after_lead.ally_crit_dmg) - float(results.after.ally_crit_dmg), 0.25),
		[results.after.ally_crit_dmg, results.after_lead.ally_crit_dmg])
