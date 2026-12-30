extends Node
## 【小A·T675·未经审查】天启篇符文之语核心专项（T013 2K：36 条表、一人一条、九.6 甲单乘、符石过渡、老档兼容、回退开关与西游零改动）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const SWORD := 1200   # 通用武器
const STAFF := 1020   # 法杖（测试不限武器小类）
const ARMOR := 852    # 盔甲（etypeId=4）
const STONE_ATK := 280   # 符石:力场（原版武器物攻 +2）
const STONE_HIT := 297   # 符石:精准（原版武器命中 +1%）
const NON_STONE := 258   # 劣质磨刀石（非符石，固定物攻 +2）

class TraitEnemy extends XEnemy:
	var test_traits: Array = []
	var luk_override := -1.0
	func trait_objects() -> Array:
		var out := super.trait_objects()
		if not test_traits.is_empty():
			out.append({"traits": test_traits})
		return out
	func param(id: int) -> float:
		if id == 7 and luk_override >= 0.0:
			return luk_override
		return super.param(id)


var results := []


func _check(name: String, ok: bool, detail = null) -> bool:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1500))
	return ok


func _ready() -> void:
	_run.call_deferred()


func _make_gear(kind: String, base_id: int, s: XState, iid: String) -> Dictionary:
	XGear.force_roll = 0.5
	var g := XGear.create(kind, base_id, s)
	XGear.force_roll = -1.0
	g["instanceId"] = iid
	g["upgradeSlots"] = 12
	g["originalUpgradeSlots"] = 12
	return g


func _find_weapon_by_wtype(wt: int) -> int:
	for r in XDB.table("Weapons"):
		if r is Dictionary and int(r.get("wtypeId", 0)) == wt and str(r.get("name", "")) != "" and float((r.get("params", [0,0,0]) as Array)[2]) > 0.0:
			return int(r.id)
	return 1


func _craft_recipe(g: Dictionary, mats: Array, s: XState) -> void:
	for mid in mats:
		XGearUpgrade.apply_effects(g, XDB.rec("Items", int(mid)), false, s)


func _calc_dmg(skill_id: int, a: XActor, e: XEnemy, logic: XBattleLogic) -> Dictionary:
	var sk := XDB.rec("Skills", skill_id)
	return XDamage.calculate(sk, a, e, {"tianqi_logic": logic, "variance": false, "critical": false})


func _run() -> void:
	XMessageBox.auto = true
	seed(20261203)
	var saved_en := XTianqiRunewords.ENABLED
	var saved_sa := XTianqiRunewords.STANDALONE
	var saved_st := XTianqiRunewords.STONE_TRANSITION
	var saved_wire := XTianqiRunewords.WIRE_DEBUFF_SHIELD
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiRunewords.STONE_TRANSITION = true
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	XTianqiGear.clear_effective_cache()

	# ---- 一、36 条表结构 ----
	var all := XTianqiRunewords.all_recipes()
	var t_cnt := {1: 0, 2: 0, 3: 0}
	var w_cnt := 0
	var a_cnt := 0
	var all_int := true
	for r in all:
		t_cnt[int(r.tier)] = int(t_cnt.get(int(r.tier), 0)) + 1
		if str(r.slot) == "weapon":
			w_cnt += 1
		else:
			a_cnt += 1
		if not (r.pct is int):
			all_int = false
	_check("table_36_structure", all.size() == 36 and t_cnt[1] == 12 and t_cnt[2] == 12 and t_cnt[3] == 12 and w_cnt == 21 and a_cnt == 15 and all_int, [all.size(), t_cnt, w_cnt, a_cnt])
	_check("table_unlock_floors", XTianqiRunewords.unlock_floor(1) == 6 and XTianqiRunewords.unlock_floor(2) == 16 and XTianqiRunewords.unlock_floor(3) == 26)

	# ---- 二、天启篇存档环境与分档按层解锁（P2-2 选 A：6／16／26 层开放，老档已做成不收回） ----
	var s := Kit.new_game("jianxian")
	XState.current = s
	var actor: XActor = s.members()[0]
	actor.change_level(60)
	actor.recover_all()
	var staff_id := _find_weapon_by_wtype(6)
	var sword_id := _find_weapon_by_wtype(2)

	var gw_gate := _make_gear("weapon", sword_id, s, "t675_gate_probe")
	var ga_gate := _make_gear("armor", ARMOR, s, "t675_gate_armor")
	var active_count := func(g: Dictionary) -> int:
		return XTianqiRunewords.recipes_for(g, s).filter(func(r): return bool(r.get("_rw_active", false))).size()
	s.set_variable(20, 1)
	var c_f1: int = active_count.call(gw_gate) + active_count.call(ga_gate)
	s.set_variable(20, 5)
	var c_f5: int = active_count.call(gw_gate) + active_count.call(ga_gate)
	var g_lock1 := _make_gear("weapon", sword_id, s, "t675_lock_f5")
	_craft_recipe(g_lock1, XTianqiRunewords.recipe_by_id(3).materials, s)  # 3 致密（tier 1，6 层开放）
	var f5_blocked := XTianqiRunewords.recipe_of_gear(g_lock1).is_empty()
	s.set_variable(20, 6)
	var c_f6: int = active_count.call(gw_gate) + active_count.call(ga_gate)
	var g_ok1 := _make_gear("weapon", sword_id, s, "t675_ok_f6")
	_craft_recipe(g_ok1, XTianqiRunewords.recipe_by_id(3).materials, s)
	var g_lock2 := _make_gear("weapon", sword_id, s, "t675_lock_f6_t2")
	_craft_recipe(g_lock2, XTianqiRunewords.recipe_by_id(83).materials, s)  # 83 十字军（tier 2，16 层开放）
	var f6_ok := int(XTianqiRunewords.recipe_of_gear(g_ok1).get("id", 0)) == 3 and XTianqiRunewords.recipe_of_gear(g_lock2).is_empty()
	s.set_variable(20, 16)
	var c_f16: int = active_count.call(gw_gate) + active_count.call(ga_gate)
	var g_ok2 := _make_gear("weapon", sword_id, s, "t675_ok_f16")
	_craft_recipe(g_ok2, XTianqiRunewords.recipe_by_id(83).materials, s)
	var g_lock3 := _make_gear("weapon", sword_id, s, "t675_lock_f16_t3")
	_craft_recipe(g_lock3, XTianqiRunewords.recipe_by_id(119).materials, s)  # 119 冻血（tier 3，26 层开放）
	var f16_ok := int(XTianqiRunewords.recipe_of_gear(g_ok2).get("id", 0)) == 83 and XTianqiRunewords.recipe_of_gear(g_lock3).is_empty()
	s.set_variable(20, 25)
	var c_f25: int = active_count.call(gw_gate) + active_count.call(ga_gate)
	s.set_variable(20, 26)
	var c_f26: int = active_count.call(gw_gate) + active_count.call(ga_gate)
	_check("tier_unlock_floor_gate", c_f1 == 0 and c_f5 == 0 and f5_blocked and c_f6 == 12 and f6_ok and c_f16 == 24 and f16_ok and c_f25 == 24 and c_f26 == 36,
		[c_f1, c_f5, f5_blocked, c_f6, f6_ok, c_f16, f16_ok, c_f25, c_f26])

	# 老档已做成的三档装备在低层不收回、照常生效
	var g_kept := _make_gear("weapon", sword_id, s, "t675_kept_t3")
	_craft_recipe(g_kept, XTianqiRunewords.recipe_by_id(119).materials, s)
	s.set_variable(20, 1)
	var ws_tmp := actor.equip_slots().find(1)
	actor.equips[ws_tmp] = g_kept
	actor.refresh_passive()
	var kept_ok := int(XTianqiRunewords.recipe_of_gear(g_kept).get("id", 0)) == 119 and int(XTianqiRunewords.active_of(actor).get("id", 0)) == 119 and absf(XTianqiRunewords.attack_mult(actor, XEnemy.new().setup(1, 1, 100.0), XDB.rec("Skills", 101)) - 1.15) < 1e-6
	_check("tier_unlock_keeps_existing_crafted", kept_ok)
	actor.equips[ws_tmp] = null
	s.set_variable(20, 26)

	# ---- 三、符石过渡（新镶嵌去固定属性与 xparam，非符石照旧） ----
	var gw := _make_gear("weapon", sword_id, s, "t675_stone_w")
	var p0: Array = (gw.params as Array).duplicate()
	var t0_sz := (gw.traits as Array).size()
	var eff0: Array = (XTianqiGear.effective_params(gw) as Array).duplicate()
	XGearUpgrade.apply_effects(gw, XDB.rec("Items", STONE_ATK), false, s)
	XGearUpgrade.apply_effects(gw, XDB.rec("Items", STONE_HIT), false, s)
	XTianqiGear.clear_effective_cache()
	_check("stone_new_no_param_or_xparam", gw.params == p0 and (gw.traits as Array).size() == t0_sz and XTianqiGear.effective_params(gw) == eff0 and (gw.upgrades as Array).size() == 2, [gw.params, p0, gw.traits.size(), t0_sz])
	# 非符石（258 劣质磨刀石 +2 物攻）照旧加
	var gnon := _make_gear("weapon", sword_id, s, "t675_non_stone")
	var np0 := float(gnon.params[2])
	XGearUpgrade.apply_effects(gnon, XDB.rec("Items", NON_STONE), false, s)
	_check("non_stone_still_adds_param", absf(float(gnon.params[2]) - (np0 + 2.0)) < 1e-6, [gnon.params[2], np0])

	# ---- 四、36 条做成（不限武器小类、不合原版模板属性）与 192 条外观 ----
	var frost_rec := XTianqiRunewords.recipe_by_id(119)  # 冻血（weapon, single +15%）
	var g_staff := _make_gear("weapon", staff_id, s, "t675_frost_staff")
	var sp0: Array = (g_staff.params as Array).duplicate()
	var sn0 := str(g_staff.note)
	_craft_recipe(g_staff, frost_rec.materials, s)
	_check("craft_36_any_weapon_clean", g_staff.get("runewords", []) == [119] and str(g_staff.get("runewordName", "")) == "冻血" and g_staff.params == sp0 and str(g_staff.note) == sn0 and bool(g_staff.get("_rw_clean", false)), [g_staff.get("runewords"), g_staff.get("runewordName"), g_staff.params == sp0])

	# 192 条外观配方（1 所罗门：斧 wtypeId=4）照旧可做成改名，但零原版属性/备注，且不进 active_of
	var axe_id := _find_weapon_by_wtype(4)
	var g_cos := _make_gear("weapon", axe_id, s, "t675_cosmetic_axe")
	var cp0: Array = (g_cos.params as Array).duplicate()
	var cn0 := str(g_cos.note)
	var sol_db := {}
	for r in XDB.table("Runewords"):
		if r is Dictionary and int(r.get("id", 0)) == 1:
			sol_db = r
			break
	_craft_recipe(g_cos, sol_db.materials, s)
	_check("craft_192_cosmetic_only", g_cos.get("runewords", []) == [1] and str(g_cos.get("runewordName", "")) != "" and g_cos.params == cp0 and str(g_cos.note) == cn0 and XTianqiRunewords.recipe_of_gear(g_cos).is_empty(), [g_cos.get("runewords"), g_cos.get("runewordName")])

	# ---- 五、一人只生效一条 ＋ 选条接口 ＋ 全队同名不叠 ----
	var heal_rec := XTianqiRunewords.recipe_by_id(169)  # 治疗之神（armor, heal +15%）
	var g_arm := _make_gear("armor", ARMOR, s, "t675_heal_armor")
	_craft_recipe(g_arm, heal_rec.materials, s)
	_check("craft_36_armor_clean", g_arm.get("runewords", []) == [169] and str(g_arm.get("runewordName", "")) == "治疗之神")

	var w_slot := actor.equip_slots().find(1)
	var a_slot := actor.equip_slots().find(4)
	actor.equips[w_slot] = g_staff
	actor.equips[a_slot] = g_arm
	actor.refresh_passive()
	_check("single_active_default_first", XTianqiRunewords.equipped_runewords(actor).size() == 2 and XTianqiRunewords.active_slot(actor) == w_slot and int(XTianqiRunewords.active_of(actor).get("id", 0)) == 119 and XTianqiRunewords.has_active(actor))
	_check("select_slot_switch", XTianqiRunewords.set_active_slot(actor, a_slot) and XTianqiRunewords.active_slot(actor) == a_slot and int(XTianqiRunewords.active_of(actor).get("id", 0)) == 169)
	_check("select_slot_invalid_rejected", not XTianqiRunewords.set_active_slot(actor, 99) and XTianqiRunewords.active_slot(actor) == a_slot)
	_check("select_slot_reset_default", XTianqiRunewords.set_active_slot(actor, -1) and XTianqiRunewords.active_slot(actor) == w_slot)

	# 外观符文装备不占名额也不生效
	actor.equips[w_slot] = g_cos
	actor.equips[a_slot] = null
	_check("cosmetic_not_active", XTianqiRunewords.active_of(actor).is_empty() and not XTianqiRunewords.has_active(actor))

	# 全队同名不叠（140 战争呐喊 team_unique=true）
	var war_rec := XTianqiRunewords.recipe_by_id(140)
	var gw1 := _make_gear("weapon", sword_id, s, "t675_war1")
	var gw2 := _make_gear("weapon", sword_id, s, "t675_war2")
	_craft_recipe(gw1, war_rec.materials, s)
	_craft_recipe(gw2, war_rec.materials, s)
	var m0: XActor = s.battle_members()[0]
	var m1: XActor = s.battle_members()[1] if s.battle_members().size() > 1 else null
	if m1 == null:
		s.add_party_member(2)
		m1 = s.battle_members()[1]
	m0.equips[m0.equip_slots().find(1)] = gw1
	m1.equips[m1.equip_slots().find(1)] = gw2
	var tsigs := XTianqiRunewords.team_active_signatures(s)
	_check("team_unique_dedup", tsigs.has("warcry") and int(tsigs["warcry"]) == int(m0.actor_id) and tsigs.size() == 1, tsigs)
	m1.equips[m1.equip_slots().find(1)] = null

	# ---- 六、九.6 甲独立单乘实算（各招式类别＋不稀释＋治疗＋掩护＋护盾/减益接口） ----
	var rand := XBattleRandom.create("0000000000000007")
	var logic := XBattleLogic.new()
	logic.setup(2, s, rand)
	var e0: XEnemy = logic.enemies[0]
	e0.mhp = 10000000
	e0.hp = 10000000
	# 找招式样本：单体常规(101 御剑术)、大招(3632 万剑归一)、全体(160 万剑诀)、普攻(1)
	var g_bare := _make_gear("weapon", sword_id, s, "t675_bare")
	actor.equips[w_slot] = g_bare
	actor.equips[a_slot] = null
	actor.refresh_passive()
	actor.param_mark_dirty()
	var d_single_base := _calc_dmg(101, actor, e0, logic)
	var d_ult_base := _calc_dmg(3632, actor, e0, logic)
	var d_aoe_base := _calc_dmg(160, actor, e0, logic)
	var d_basic_base := _calc_dmg(1, actor, e0, logic)

	# 1) 冻血（single +15%）对 101 单体 ×1.15，对 160 全体 ×1.00，对 1 普攻 ×1.00
	var g_frost := g_bare.duplicate(true)
	g_frost["instanceId"] = "t675_frost_sw"
	_craft_recipe(g_frost, frost_rec.materials, s)
	actor.equips[w_slot] = g_frost
	actor.refresh_passive()
	var d_single_rw := _calc_dmg(101, actor, e0, logic)
	var d_aoe_with_frost := _calc_dmg(160, actor, e0, logic)
	var d_basic_with_frost := _calc_dmg(1, actor, e0, logic)
	var r_single := float(d_single_rw.settled) / maxf(1.0, float(d_single_base.settled))
	_check("mult_single_15pct", absf(r_single - 1.15) < 0.002 and absf(float(d_single_rw.breakdown.row.get("runeword", 0.0)) - 1.15) < 1e-6 and absf(float(d_single_rw.breakdown.row.get("residual", {}).get("runewordMultiplier", 0.0)) - 1.15) < 1e-6 and absf(float(d_single_rw.breakdown.row.get("residual", {}).get("runewordGuardMultiplier", 0.0)) - 1.0) < 1e-6, [r_single, d_single_rw.breakdown.row.get("runeword"), d_single_rw.breakdown.row.get("residual")])
	_check("mult_single_off_target_1", absf(float(d_aoe_with_frost.settled) - float(d_aoe_base.settled)) < 0.01 and absf(float(d_basic_with_frost.settled) - float(d_basic_base.settled)) < 0.01, [d_aoe_with_frost.settled, d_aoe_base.settled])

	# 1b) 不受词条池稀释：给装备塞满技能伤/终伤词条后，冻血比值仍严格 1.15
	var g_aff_bare := g_bare.duplicate(true)
	g_aff_bare["instanceId"] = "t675_aff_bare"
	g_aff_bare["tianqi_affixes"] = [{"key": "final_dmg", "value": 40}, {"key": "skill_dmg", "value": 60}]
	var g_aff_rw := g_aff_bare.duplicate(true)
	g_aff_rw["instanceId"] = "t675_aff_rw"
	_craft_recipe(g_aff_rw, frost_rec.materials, s)
	actor.equips[w_slot] = g_aff_bare
	actor.refresh_passive()
	var da0 := _calc_dmg(101, actor, e0, logic)
	actor.equips[w_slot] = g_aff_rw
	actor.refresh_passive()
	var da1 := _calc_dmg(101, actor, e0, logic)
	var r_undiluted := float(da1.settled) / maxf(1.0, float(da0.settled))
	_check("mult_standalone_undiluted", absf(r_undiluted - 1.15) < 0.002, [r_undiluted, da0.settled, da1.settled])

	# 2) 卓越（ult +15%）对 3632 大招 ×1.15，对 101 常规 ×1.00
	var g_ult := g_bare.duplicate(true)
	g_ult["instanceId"] = "t675_ult"
	_craft_recipe(g_ult, XTianqiRunewords.recipe_by_id(100).materials, s)
	actor.equips[w_slot] = g_ult
	actor.refresh_passive()
	var du1 := _calc_dmg(3632, actor, e0, logic)
	var du_norm := _calc_dmg(101, actor, e0, logic)
	_check("mult_ult_15pct", absf(float(du1.settled) / maxf(1.0, float(d_ult_base.settled)) - 1.15) < 0.002 and absf(float(du_norm.settled) - float(d_single_base.settled)) < 0.01)

	# 3) 战争呐喊（aoe +12%）：同装备对照 STANDALONE 开／关（避开配方里神文自带元素伤的增量），对 160 全体 ×1.12，对 101 单体 ×1.00
	var g_aoe := g_bare.duplicate(true)
	g_aoe["instanceId"] = "t675_aoe"
	_craft_recipe(g_aoe, war_rec.materials, s)
	actor.equips[w_slot] = g_aoe
	actor.refresh_passive()
	XTianqiRunewords.STANDALONE = false
	var dao0 := _calc_dmg(160, actor, e0, logic)
	var dao_s0 := _calc_dmg(101, actor, e0, logic)
	XTianqiRunewords.STANDALONE = true
	var dao1 := _calc_dmg(160, actor, e0, logic)
	var dao_s := _calc_dmg(101, actor, e0, logic)
	_check("mult_aoe_12pct", absf(float(dao1.settled) / maxf(1.0, float(dao0.settled)) - 1.12) < 0.002 and absf(float(dao1.breakdown.row.get("runeword", 0.0)) - 1.12) < 1e-6 and absf(float(dao_s.settled) - float(dao_s0.settled)) < 0.01, [dao0.settled, dao1.settled, dao1.breakdown.row.get("runeword")])

	# 4) 破晓（basic +20%）对 1 普攻 ×1.20，对 101 技能 ×1.00
	var g_bas := g_bare.duplicate(true)
	g_bas["instanceId"] = "t675_basic"
	_craft_recipe(g_bas, XTianqiRunewords.recipe_by_id(15).materials, s)
	actor.equips[w_slot] = g_bas
	actor.refresh_passive()
	var db1 := _calc_dmg(1, actor, e0, logic)
	var db_s := _calc_dmg(101, actor, e0, logic)
	_check("mult_basic_20pct", absf(float(db1.settled) / maxf(1.0, float(d_basic_base.settled)) - 1.20) < 0.002 and absf(float(db_s.settled) - float(d_single_base.settled)) < 0.01)

	# 5) 治疗之神（heal +15%）：同装备对照 STANDALONE 开／关，治疗招严格 ×1.15；回蓝招与道具（回血药／同号伤害道具）均不吃数段（P3-2）
	var heal_sk_id := 0
	for sk in XDB.table("Skills"):
		if sk is Dictionary and int((sk.get("damage", {}) as Dictionary).get("type", 0)) == 3 and str((sk.get("damage", {}) as Dictionary).get("formula", "")) != "":
			heal_sk_id = int(sk.id)
			break
	actor.equips[w_slot] = g_bare
	actor.equips[a_slot] = g_arm
	actor.refresh_passive()
	XTianqiRunewords.STANDALONE = false
	var h0 := XDamage.calculate(XDB.rec("Skills", heal_sk_id), actor, actor, {"tianqi_logic": logic, "variance": false})
	XTianqiRunewords.STANDALONE = true
	var h1 := XDamage.calculate(XDB.rec("Skills", heal_sk_id), actor, actor, {"tianqi_logic": logic, "variance": false})
	var r_heal := absf(float(h1.settled)) / maxf(1.0, absf(float(h0.settled)))
	_check("mult_heal_15pct", heal_sk_id > 0 and absf(r_heal - 1.15) < 0.002, [heal_sk_id, h0.settled, h1.settled, r_heal])

	var mp_heal_sk := {"id": 999901, "stypeId": 1, "scope": 7, "hitType": 0, "damage": {"type": 4, "formula": "1000", "elementId": 0, "variance": 0}}
	XTianqiRunewords.STANDALONE = false
	var mp0 := XDamage.calculate(mp_heal_sk, actor, actor, {"tianqi_logic": logic, "variance": false, "rawValue": -1000.0})
	XTianqiRunewords.STANDALONE = true
	var mp1 := XDamage.calculate(mp_heal_sk, actor, actor, {"tianqi_logic": logic, "variance": false, "rawValue": -1000.0})
	var hp_potion := {"id": 1, "itypeId": 1, "scope": 7, "hitType": 0, "damage": {"type": 3, "formula": "1000", "elementId": 0, "variance": 0}}
	XTianqiRunewords.STANDALONE = false
	var pot0 := XDamage.calculate(hp_potion, actor, actor, {"tianqi_logic": logic, "variance": false, "rawValue": -1000.0})
	XTianqiRunewords.STANDALONE = true
	var pot1 := XDamage.calculate(hp_potion, actor, actor, {"tianqi_logic": logic, "variance": false, "rawValue": -1000.0})
	_check("heal_excludes_mp_and_items", not XTianqiRunewords.matches_skill("heal", mp_heal_sk) and absf(XTianqiRunewords.heal_mult(actor, mp_heal_sk) - 1.0) < 1e-6 and absf(float(mp1.settled) - float(mp0.settled)) < 0.01 and not XTianqiRunewords.matches_skill("heal", hp_potion) and absf(XTianqiRunewords.heal_mult(actor, hp_potion) - 1.0) < 1e-6 and absf(float(pot1.settled) - float(pot0.settled)) < 0.01, [mp0.settled, mp1.settled, pot0.settled, pot1.settled])

	# 与 101 技能同号的伤害道具（无 stypeId）不吃 119 冻血
	actor.equips[w_slot] = g_frost
	actor.equips[a_slot] = null
	actor.refresh_passive()
	var dmg_item := {"id": 101, "itypeId": 1, "scope": 1, "hitType": 1, "damage": {"type": 1, "formula": "1000", "elementId": 0, "variance": 0}}
	_check("attack_excludes_items_same_id", not XTianqiRunewords.matches_skill("single", dmg_item) and not XTianqiRunewords.matches_skill("normal", dmg_item) and absf(XTianqiRunewords.attack_mult(actor, e0, dmg_item) - 1.0) < 1e-6)

	# 6) 庇护者（guard -15%）防御状态与替队友挡（substitute_for）均 ×0.85，非防御／非替挡 ×1.00，并记入 XTianqiLedger.pools residual（P3-1、P3-3）
	var g_guard := _make_gear("armor", ARMOR, s, "t675_guard")
	_craft_recipe(g_guard, XTianqiRunewords.recipe_by_id(187).materials, s)
	actor.equips[w_slot] = g_bare
	actor.equips[a_slot] = null
	actor.refresh_passive()
	var inc_base := XDamage.calculate(XDB.rec("Skills", 1), e0, actor, {"tianqi_logic": logic, "variance": false, "critical": false})
	actor.add_state(2)  # 防御状态（specialFlag=1 → is_guard=true）
	var inc_guard_base := XDamage.calculate(XDB.rec("Skills", 1), e0, actor, {"tianqi_logic": logic, "variance": false, "critical": false})
	actor.equips[a_slot] = g_guard
	actor.refresh_passive()
	var inc_guard_rw := XDamage.calculate(XDB.rec("Skills", 1), e0, actor, {"tianqi_logic": logic, "variance": false, "critical": false})
	actor.remove_state(2)
	var inc_noguard_rw := XDamage.calculate(XDB.rec("Skills", 1), e0, actor, {"tianqi_logic": logic, "variance": false, "critical": false})
	# T889：穿上这件甲抗性也变了，新公式下通过率跟着动，把两边的通过率除掉，只看符文之语那一档
	var r_guard := float(inc_guard_rw.settled) / maxf(1.0, float(inc_guard_base.settled)) / (float(inc_guard_rw.breakdown.row.defense) / float(inc_guard_base.breakdown.row.defense))
	_check("mult_guard_reduce_15pct", absf(r_guard - 0.85) < 0.002 and absf(float(inc_guard_rw.breakdown.row.get("runewordGuard", 0.0)) - 0.85) < 1e-6 and absf(float(inc_guard_rw.breakdown.row.get("residual", {}).get("runewordGuardMultiplier", 0.0)) - 0.85) < 1e-6 and absf(float(inc_noguard_rw.settled) / float(inc_noguard_rw.breakdown.row.defense) - float(inc_base.settled) / float(inc_base.breakdown.row.defense)) < 0.01, [r_guard, inc_guard_base.settled, inc_guard_rw.settled, inc_guard_rw.breakdown.row.get("residual")])

	# 6b) 替队友挡（substitute_for 真路径）：独立存档环境，替挡者非防御状态，替濒死队友挡下物理攻击时吃 -15% 并进 residual
	var sub_s := Kit.new_game("jianxian")
	sub_s.set_variable(20, 26)
	XState.current = sub_s
	var tank: XActor = sub_s.battle_members()[0]
	var ally_low: XActor = sub_s.battle_members()[1]
	tank.change_level(60)
	ally_low.change_level(60)
	var g_guard_sub: Dictionary = g_guard.duplicate(true)
	g_guard_sub["instanceId"] = "t675_guard_sub"
	(g_guard_sub["traits"] as Array).append({"code": 62, "dataId": 2, "value": 1.0})  # 特殊旗标 2＝掩护（is_substitute）
	tank.equips[tank.equip_slots().find(1)] = g_bare.duplicate(true)
	tank.equips[tank.equip_slots().find(4)] = g_guard_sub
	tank.refresh_passive()
	var sub_e := XEnemy.new().setup(1, 60, 10000000.0)
	sub_e.add_param(2, 3000)  # 保证打出清晰且不致死的伤害
	sub_e.recover_all()
	var sub_sk: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	(sub_sk["damage"] as Dictionary)["variance"] = 0
	(sub_sk["damage"] as Dictionary)["critical"] = false
	var sub_logic := XBattleLogic.new()
	sub_logic.setup(2, sub_s, XBattleRandom.create("0000000000000007"))
	sub_logic.enemies = [sub_e]
	tank = sub_logic.actors[0]
	ally_low = sub_logic.actors[1]
	tank.remove_state(2)
	tank.hp = tank.mhp
	ally_low.hp = 1.0  # 濒死（< mhp/4）触发 substitute_for
	XTianqiRunewords.STANDALONE = false
	var sub_logs_off := sub_logic._invoke_normal(sub_e, sub_sk, ally_low)
	var sub_recv_off := sub_logic._last_receiver
	var sub_r_off: Dictionary = sub_logs_off[0] if not sub_logs_off.is_empty() and sub_logs_off[0] is Dictionary else {}
	var sub_row_off: Dictionary = sub_r_off.get("best_row", {})
	var sub_dmg_off := tank.mhp - tank.hp
	tank.hp = tank.mhp
	ally_low.hp = 1.0
	XTianqiRunewords.STANDALONE = true
	var sub_logs_on := sub_logic._invoke_normal(sub_e, sub_sk, ally_low)
	var sub_recv_on := sub_logic._last_receiver
	var sub_r_on: Dictionary = sub_logs_on[0] if not sub_logs_on.is_empty() and sub_logs_on[0] is Dictionary else {}
	var sub_row_on: Dictionary = sub_r_on.get("best_row", {})
	var sub_dmg_on := tank.mhp - tank.hp
	var sub_cleared := not sub_logic.is_substituting(tank)
	# 自己直接挨打（不触发替挡、且非防御）不吃 -15%
	tank.hp = tank.mhp
	var self_logs := sub_logic._invoke_normal(sub_e, sub_sk, tank)
	var self_r: Dictionary = self_logs[0] if not self_logs.is_empty() and self_logs[0] is Dictionary else {}
	var self_row: Dictionary = self_r.get("best_row", {})
	var r_sub := sub_dmg_on / maxf(1.0, sub_dmg_off)
	_check("mult_guard_substitute_15pct", is_same(sub_recv_off, tank) and is_same(sub_recv_on, tank) and not tank.is_guard() and sub_dmg_off > 0.0 and sub_dmg_off < tank.mhp and absf(r_sub - 0.85) < 0.01 and absf(float(sub_row_on.get("runewordGuard", 0.0)) - 0.85) < 1e-6 and absf(float(sub_row_on.get("residual", {}).get("runewordGuardMultiplier", 0.0)) - 0.85) < 1e-6 and absf(float(sub_row_off.get("runewordGuard", 0.0)) - 1.0) < 1e-6 and absf(float(self_row.get("runewordGuard", 0.0)) - 1.0) < 1e-6 and sub_cleared,
		[sub_dmg_off, sub_dmg_on, r_sub, sub_row_on.get("runewordGuard"), sub_row_on.get("residual"), self_row.get("runewordGuard"), sub_cleared])
	XState.current = s

	# 7) 护盾量 / 减益命中接口
	var g_sh := _make_gear("armor", ARMOR, s, "t675_shield")
	_craft_recipe(g_sh, XTianqiRunewords.recipe_by_id(73).materials, s)
	actor.equips[a_slot] = g_sh
	_check("shield_mult_interface", absf(XTianqiRunewords.shield_mult(actor) - 1.10) < 1e-6)
	var g_deb := _make_gear("weapon", sword_id, s, "t675_debuff")
	_craft_recipe(g_deb, XTianqiRunewords.recipe_by_id(62).materials, s)
	actor.equips[w_slot] = g_deb
	actor.equips[a_slot] = null
	var deb_sk_id := 0
	for k in XTianqiSkills.data().get("skills", {}):
		var sp = XTianqiSkills.spec(int(k))
		if (sp.get("tags", []) as Array).has("减益"):
			deb_sk_id = int(k)
			break
	_check("debuff_rate_add_interface", deb_sk_id > 0 and absf(XTianqiRunewords.debuff_rate_add(actor, XDB.rec("Skills", deb_sk_id)) - 0.15) < 1e-6, deb_sk_id)

	# ---- 七、老存档读时过渡（旧符石固定属性/xparam 与 旧符文模板剥离，不改存档原件） ----
	# 先在开关关闭态构造一件老存档装备（旧符石写入 params/traits + 原版符文模板写入 params/traits/note/yep）
	XTianqiRunewords.ENABLED = false
	var g_old := _make_gear("weapon", sword_id, s, "t675_old_save")
	var old_base_eff: Array = (XTianqiGear.effective_params(g_old) as Array).duplicate()
	var old_base_note := str(g_old.note)
	XGearUpgrade.apply_effects(g_old, XDB.rec("Items", STONE_ATK), false, s)
	XGearUpgrade.apply_effects(g_old, XDB.rec("Items", STONE_HIT), false, s)
	# 用原版 119 冻血（5 颗原版配方）做成老存档符文之语
	var db119 := {}
	for r in XDB.table("Runewords"):
		if r is Dictionary and int(r.get("id", 0)) == 119:
			db119 = r
			break
	var tpl119 := XDB.rec("Weapons", int(db119.weapon))
	for i in 8:
		g_old.params[i] = float(g_old.params[i]) + float(tpl119.params[i])
	g_old.traits.append_array((tpl119.traits as Array).duplicate(true))
	g_old.note = str(g_old.note) + "\n" + str(tpl119.note)
	XGear.merge_yep(g_old, tpl119)
	g_old["runewordName"] = str(tpl119.name)
	g_old["runewords"] = [119]
	var old_raw_snap := JSON.stringify(g_old)
	# 切回 2K 开启态：原件不动、读时面板回底板、视图剥掉 297 命中与原版模板、且新表 119 生效
	XTianqiRunewords.ENABLED = true
	XTianqiGear.clear_effective_cache()
	var old_eff_after := XTianqiGear.effective_params(g_old)
	var old_views := XTianqiGear.stat_list([g_old])
	var old_v: Dictionary = old_views[0]
	var old_has_297 := (old_v.get("traits", []) as Array).any(func(t): return t is Dictionary and int(t.get("code", -1)) == 22 and int(t.get("dataId", -1)) == 0 and absf(float(t.get("value", 0.0)) - 0.01) < 1e-6)
	_check("old_save_stripped_read_only", JSON.stringify(g_old) == old_raw_snap and old_eff_after == old_base_eff and not old_has_297 and str(old_v.get("note", "")) == old_base_note and not old_v.has("runewords"), [old_eff_after, old_base_eff, old_has_297])
	actor.equips[w_slot] = g_old
	actor.equips[a_slot] = null
	actor.refresh_passive()
	var d_old_rw := _calc_dmg(101, actor, e0, logic)
	_check("old_save_36_uses_new_mult", int(XTianqiRunewords.active_of(actor).get("id", 0)) == 119 and absf(float(d_old_rw.breakdown.row.get("runeword", 0.0)) - 1.15) < 1e-6, d_old_rw.breakdown.row.get("runeword"))

	# ---- 八、回退开关 ----
	XTianqiRunewords.STANDALONE = false
	var d_sa_off := _calc_dmg(101, actor, e0, logic)
	_check("rollback_standalone_off", absf(float(d_sa_off.breakdown.row.get("runeword", 0.0)) - 1.0) < 1e-6 and absf(float(d_sa_off.settled) - float(d_single_base.settled)) < 0.01, [d_sa_off.breakdown.row.get("runeword"), d_sa_off.settled, d_single_base.settled])
	XTianqiRunewords.STANDALONE = true

	XTianqiRunewords.STONE_TRANSITION = false
	var g_st_off := _make_gear("weapon", sword_id, s, "t675_st_off")
	var stp0 := float(g_st_off.params[2])
	XGearUpgrade.apply_effects(g_st_off, XDB.rec("Items", STONE_ATK), false, s)
	_check("rollback_stone_transition_off", absf(float(g_st_off.params[2]) - (stp0 + 2.0)) < 1e-6)
	XTianqiRunewords.STONE_TRANSITION = true

	# ---- 九、西游档零改动 ----
	var xs := XState.new_game(2, 1, [])
	XState.current = xs
	_check("xiyou_inactive", not XTianqiRunewords.on(xs) and not XTianqiRunewords.stone_transition_on(xs))
	var xg := _make_gear("weapon", sword_id, xs, "t675_xiyou_w")
	var xp0 := float(xg.params[2])
	XGearUpgrade.apply_effects(xg, XDB.rec("Items", STONE_ATK), false, xs)
	_check("xiyou_stone_still_adds_param", absf(float(xg.params[2]) - (xp0 + 2.0)) < 1e-6)
	var xa: XActor = xs.members()[0]
	xa.equips[xa.equip_slots().find(1)] = g_frost
	xa.refresh_passive()
	var xlogic := XBattleLogic.new()
	xlogic.setup(2, xs, XBattleRandom.create("0000000000000007"))
	var xres := XDamage.calculate(XDB.rec("Skills", 101), xa, xlogic.enemies[0], {"variance": false, "critical": false})
	_check("xiyou_damage_no_runeword_key", not (xres.breakdown.row as Dictionary).has("runeword") and not (xres.breakdown.row as Dictionary).has("runewordGuard") and absf(XTianqiRunewords.attack_mult(xa, xlogic.enemies[0], XDB.rec("Skills", 101)) - 1.0) < 1e-6)

	# ---- 十、T720 减益命中与护盾量实战接线（含防即死／0 有效度／免疫／code32／回退／西游零改动） ----
	XState.current = s
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	# 1) 配方数与 5 条接口倍率不改
	var expected_five := {16: ["debuff", 6], 134: ["debuff", 10], 73: ["shield", 10], 162: ["debuff", 10], 62: ["debuff", 15]}
	var five_ok := XTianqiRunewords.all_recipes().size() == 36
	for rid in expected_five:
		var rr := XTianqiRunewords.recipe_by_id(int(rid))
		var exp: Array = expected_five[rid]
		if str(rr.get("stat_kind", "")) != str(exp[0]) or int(rr.get("pct", -1)) != int(exp[1]):
			five_ok = false
	_check("t720_five_recipes_unchanged", five_ok)

	# 2) 减益命中 code==21 实战路径（62 施咒者 +15%）：同随机流对照 WIRE_DEBUFF_SHIELD 开 vs 关
	var t720_sk21 := XDB.rec("Skills", 102).duplicate(true)  # 102 绿帽术（skill_rework 标了 ["减益"]）
	t720_sk21["hitType"] = 1
	var t720_eff21 := {"code": 21, "dataId": 4, "value1": 0.5, "value2": 0.0}  # 4 中毒（有害状态），基础 50%
	var e_deb := TraitEnemy.new()
	e_deb.setup(int(e0.enemy_id), 1, 100.0)
	e_deb.luk_override = actor.luk
	var hits_21_off := 0
	var hits_21_on := 0
	var lg21_off := XBattleLogic.new()
	lg21_off.setup(2, s, XBattleRandom.create("0000000000000720"))
	var lg21_on := XBattleLogic.new()
	lg21_on.setup(2, s, XBattleRandom.create("0000000000000720"))
	actor.equips[w_slot] = g_deb
	actor.equips[a_slot] = null
	actor.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
	actor.refresh_passive()
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = false
	for i in 200:
		lg21_off.random = XBattleRandom.create("%016x" % (0x720 + i))
		e_deb.state_ids.clear()
		e_deb.state_turns.clear()
		e_deb.hp = e_deb.mhp
		var r21 := {"skill": t720_sk21, "added": [], "removed": []}
		lg21_off._apply_effect(actor, e_deb, t720_eff21, r21)
		if (r21.added as Array).has(4):
			hits_21_off += 1
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	XTianqiRunewords.begin_wire_audit()
	for i in 200:
		lg21_on.random = XBattleRandom.create("%016x" % (0x720 + i))
		e_deb.state_ids.clear()
		e_deb.state_turns.clear()
		e_deb.hp = e_deb.mhp
		var r21 := {"skill": t720_sk21, "added": [], "removed": []}
		lg21_on._apply_effect(actor, e_deb, t720_eff21, r21)
		if (r21.added as Array).has(4):
			hits_21_on += 1
	var audit21 := XTianqiRunewords.end_wire_audit()
	_check("t720_debuff_code21_battle_wiring", hits_21_on > hits_21_off and int(audit21.get("debuff_state_eval", 0)) == 200 and int(audit21.get("debuff_state_flipped", 0)) == hits_21_on - hits_21_off and int(audit21.get("debuff_state_flipped", 0)) > 0,
		[hits_21_off, hits_21_on, audit21])

	# 3) 守卫：防即死（DEATH_STATE=1）、防 0 有效度（state_rate==0）、不穿状态免疫（TRAIT_STATE_RESIST）、非减益标技不吃
	var eff_death := {"code": 21, "dataId": 1, "value1": 0.5, "value2": 0.0}
	var d_hits_off := 0
	var d_hits_on := 0
	var lg_d1 := XBattleLogic.new()
	lg_d1.setup(2, s, XBattleRandom.create("0000000000000721"))
	var lg_d2 := XBattleLogic.new()
	lg_d2.setup(2, s, XBattleRandom.create("0000000000000721"))
	actor.equips[w_slot] = g_deb
	actor.equips[a_slot] = null
	actor.refresh_passive()
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = false
	for _i in 60:
		e_deb.state_ids.clear()
		e_deb.hp = e_deb.mhp
		var rd := {"skill": t720_sk21, "added": [], "removed": []}
		lg_d1._apply_effect(actor, e_deb, eff_death, rd)
		if e_deb.is_dead():
			d_hits_off += 1
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	XTianqiRunewords.begin_wire_audit()
	for _i in 60:
		e_deb.state_ids.clear()
		e_deb.hp = e_deb.mhp
		var rd := {"skill": t720_sk21, "added": [], "removed": []}
		lg_d2._apply_effect(actor, e_deb, eff_death, rd)
		if e_deb.is_dead():
			d_hits_on += 1
	var audit_death := XTianqiRunewords.end_wire_audit()
	_check("t720_debuff_guard_no_death_state", d_hits_on == d_hits_off and int(audit_death.get("debuff_state_eval", 0)) == 0, [d_hits_off, d_hits_on, audit_death])

	var e_zero := TraitEnemy.new()
	e_zero.setup(int(e0.enemy_id), 1, 100.0)
	e_zero.test_traits = [{"code": XBattler.TRAIT_STATE_RATE, "dataId": 4, "value": 0.0}]
	e_zero.param_mark_dirty()
	e_zero.param_refresh()
	e_zero.luk_override = actor.luk
	var zero_hits := 0
	XTianqiRunewords.begin_wire_audit()
	for _i in 60:
		e_zero.state_ids.clear()
		e_zero.hp = e_zero.mhp
		var rz := {"skill": t720_sk21, "added": [], "removed": []}
		lg21_on._apply_effect(actor, e_zero, t720_eff21, rz)
		if (rz.added as Array).has(4):
			zero_hits += 1
	var audit_zero := XTianqiRunewords.end_wire_audit()
	_check("t720_debuff_guard_zero_state_rate", zero_hits == 0 and int(audit_zero.get("debuff_state_eval", 0)) == 0, [zero_hits, audit_zero])

	var e_res := TraitEnemy.new()
	e_res.setup(int(e0.enemy_id), 1, 100.0)
	e_res.test_traits = [{"code": XBattler.TRAIT_STATE_RESIST, "dataId": 4, "value": 1.0}]
	e_res.param_mark_dirty()
	e_res.param_refresh()
	e_res.luk_override = actor.luk
	var res_hits := 0
	XTianqiRunewords.begin_wire_audit()
	for _i in 60:
		e_res.state_ids.clear()
		e_res.hp = e_res.mhp
		var rr := {"skill": t720_sk21, "added": [], "removed": []}
		lg21_on._apply_effect(actor, e_res, t720_eff21, rr)
		if (rr.added as Array).has(4):
			res_hits += 1
	var audit_res := XTianqiRunewords.end_wire_audit()
	_check("t720_debuff_guard_state_resist", res_hits == 0 and int(audit_res.get("debuff_state_resisted", 0)) == 60, [res_hits, audit_res])

	var non_deb_sk := XDB.rec("Skills", 101).duplicate(true)  # 101 非减益标
	non_deb_sk["hitType"] = 1
	XTianqiRunewords.begin_wire_audit()
	e_deb.state_ids.clear()
	e_deb.hp = e_deb.mhp
	lg21_on._apply_effect(actor, e_deb, t720_eff21, {"skill": non_deb_sk, "added": [], "removed": []})
	var audit_non_deb := XTianqiRunewords.end_wire_audit()
	_check("t720_debuff_guard_non_debuff_skill", int(audit_non_deb.get("debuff_state_eval", 0)) == 0, audit_non_deb)

	# 4) 减益命中 code==32 实战路径（10150 天坠翼击）：同随机流对照开 vs 关＋0 有效度守卫
	var t720_sk32 := XDB.rec("Skills", 10150)
	var t720_eff32 := {"code": 32, "dataId": 6, "value1": 2.0, "value2": 0.0}
	var e_pdeb := TraitEnemy.new()
	e_pdeb.setup(int(e0.enemy_id), 1, 100.0)
	e_pdeb.test_traits = [{"code": XBattler.TRAIT_DEBUFF_RATE, "dataId": 6, "value": 0.5}]
	e_pdeb.param_mark_dirty()
	e_pdeb.param_refresh()
	e_pdeb.luk_override = actor.luk
	var hits_32_off := 0
	var hits_32_on := 0
	var lg32_off := XBattleLogic.new()
	lg32_off.setup(2, s, XBattleRandom.create("0000000000000722"))
	var lg32_on := XBattleLogic.new()
	lg32_on.setup(2, s, XBattleRandom.create("0000000000000722"))
	actor.equips[w_slot] = g_deb
	actor.equips[a_slot] = null
	actor.refresh_passive()
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = false
	for _i in 200:
		e_pdeb.buffs = [0, 0, 0, 0, 0, 0, 0, 0]
		e_pdeb.buff_turns = [0, 0, 0, 0, 0, 0, 0, 0]
		e_pdeb.hp = e_pdeb.mhp
		lg32_off._apply_effect(actor, e_pdeb, t720_eff32, {"skill": t720_sk32, "added": [], "removed": []})
		if int(e_pdeb.buffs[6]) < 0:
			hits_32_off += 1
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	XTianqiRunewords.begin_wire_audit()
	for _i in 200:
		e_pdeb.buffs = [0, 0, 0, 0, 0, 0, 0, 0]
		e_pdeb.buff_turns = [0, 0, 0, 0, 0, 0, 0, 0]
		e_pdeb.hp = e_pdeb.mhp
		lg32_on._apply_effect(actor, e_pdeb, t720_eff32, {"skill": t720_sk32, "added": [], "removed": []})
		if int(e_pdeb.buffs[6]) < 0:
			hits_32_on += 1
	var audit32 := XTianqiRunewords.end_wire_audit()
	var e_pzero := TraitEnemy.new()
	e_pzero.setup(int(e0.enemy_id), 1, 100.0)
	e_pzero.test_traits = [{"code": XBattler.TRAIT_DEBUFF_RATE, "dataId": 6, "value": 0.0}]
	e_pzero.param_mark_dirty()
	e_pzero.param_refresh()
	e_pzero.luk_override = actor.luk
	var pzero_hits := 0
	for _i in 60:
		e_pzero.buffs = [0, 0, 0, 0, 0, 0, 0, 0]
		e_pzero.buff_turns = [0, 0, 0, 0, 0, 0, 0, 0]
		lg32_on._apply_effect(actor, e_pzero, t720_eff32, {"skill": t720_sk32, "added": [], "removed": []})
		if int(e_pzero.buffs[6]) < 0:
			pzero_hits += 1
	_check("t720_debuff_code32_battle_wiring", hits_32_on > hits_32_off and int(audit32.get("debuff_param_eval", 0)) == 200 and int(audit32.get("debuff_param_flipped", 0)) == hits_32_on - hits_32_off and int(audit32.get("debuff_param_flipped", 0)) > 0 and pzero_hits == 0,
		[hits_32_off, hits_32_on, audit32, pzero_hits])

	# 4b) T720 R1（P2-1）：坏死光线（2078 → 状态 10806 坏死，受治疗 -30% TRAIT_SPARAM rec=0.7）开关两态命中率对照，
	#     以及元素易伤（1093）／封脉（1829）识别与增益状态（10801 长恨）排除
	var necrotic_sk := XDB.rec("Skills", 2078).duplicate(true)  # 坏死光线（skill_rework 标了 ["减益"]，hitType=1）
	var necrotic_eff := {}
	for ef in necrotic_sk.get("effects", []):
		if int(ef.get("code", 0)) == 21 and int(ef.get("dataId", 0)) == 10806:
			necrotic_eff = (ef as Dictionary).duplicate(true)
			break
	var e_nec := TraitEnemy.new()
	e_nec.setup(int(e0.enemy_id), 1, 100.0)
	e_nec.test_traits = [{"code": XBattler.TRAIT_STATE_RATE, "dataId": 10806, "value": 0.5}]
	e_nec.param_mark_dirty()
	e_nec.param_refresh()
	e_nec.luk_override = actor.luk
	var nec_off := 0
	var nec_on := 0
	var lg_nec_off := XBattleLogic.new()
	lg_nec_off.setup(2, s, XBattleRandom.create("0000000000000724"))
	var lg_nec_on := XBattleLogic.new()
	lg_nec_on.setup(2, s, XBattleRandom.create("0000000000000724"))
	actor.equips[w_slot] = g_deb
	actor.equips[a_slot] = null
	actor.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
	actor.refresh_passive()
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = false
	for i in 200:
		lg_nec_off.random = XBattleRandom.create("%016x" % (0x7240 + i))
		e_nec.state_ids.clear()
		e_nec.state_turns.clear()
		e_nec.hp = e_nec.mhp
		lg_nec_off._apply_effect(actor, e_nec, necrotic_eff, {"skill": necrotic_sk, "added": [], "removed": []})
		if e_nec.is_state_affected(10806):
			nec_off += 1
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	XTianqiRunewords.begin_wire_audit()
	for i in 200:
		lg_nec_on.random = XBattleRandom.create("%016x" % (0x7240 + i))
		e_nec.state_ids.clear()
		e_nec.state_turns.clear()
		e_nec.hp = e_nec.mhp
		lg_nec_on._apply_effect(actor, e_nec, necrotic_eff, {"skill": necrotic_sk, "added": [], "removed": []})
		if e_nec.is_state_affected(10806):
			nec_on += 1
	var audit_nec := XTianqiRunewords.end_wire_audit()
	var is_deb_checks := (
		XTianqiRunewords.is_debuff_state(10806)
		and XTianqiRunewords.is_debuff_state(911)
		and XTianqiRunewords.is_debuff_state(1093)
		and XTianqiRunewords.is_debuff_state(1829)
		and not XTianqiRunewords.is_debuff_state(10801)
		and not XTianqiRunewords.is_debuff_state(1)
	)
	_check("t720_debuff_necrotic_ray_wire",
		not necrotic_eff.is_empty() and is_deb_checks and nec_on > nec_off
		and int(audit_nec.get("debuff_state_eval", 0)) == 200
		and int(audit_nec.get("debuff_state_applied", 0)) == nec_on
		and int(audit_nec.get("debuff_state_flipped", 0)) == nec_on - nec_off
		and int(audit_nec.get("debuff_state_flipped", 0)) > 0
		and int(audit_nec.get("debuff_state_resisted", 0)) == 0,
		[nec_off, nec_on, audit_nec, is_deb_checks])

	# 4c) T720 R1（P2-2）：霸体首领（enemy.gd:103）定点探针——硬免控拒绝后状态未上身、探针不记命中不记翻盘；
	#     同测 code==32 在 sequence_buff 被拦截（目标死亡／终焉战狂）时不记命中不记翻盘
	var eff_sleep := {"code": 21, "dataId": 10, "value1": 0.5, "value2": 0.0}  # 10 睡眠（restriction=4，5 回合，XEnemy.boss_control_state(10)==true）
	var e_boss := TraitEnemy.new()
	e_boss.setup(int(e0.enemy_id), 1, 100.0)
	e_boss.boss_difficulty_boss = true
	e_boss.sync_boss_armor(true)
	e_boss.luk_override = actor.luk
	var boss_landed := 0
	var lg_boss := XBattleLogic.new()
	lg_boss.setup(2, s, XBattleRandom.create("0000000000000725"))
	actor.equips[w_slot] = g_deb
	actor.equips[a_slot] = null
	actor.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
	actor.refresh_passive()
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	XTianqiRunewords.begin_wire_audit()
	for i in 60:
		lg_boss.random = XBattleRandom.create("%016x" % (0x7250 + i))
		e_boss.hp = e_boss.mhp
		e_boss.state_ids.erase(10)
		e_boss.state_turns.erase(10)
		lg_boss._apply_effect(actor, e_boss, eff_sleep, {"skill": t720_sk21, "added": [], "removed": []})
		if e_boss.is_state_affected(10):
			boss_landed += 1
	var audit_boss := XTianqiRunewords.end_wire_audit()
	# 对照：同一敌人取消霸体与首领标后，睡眠能正常上身并计入 applied
	e_boss.sync_boss_armor(false)
	e_boss.boss_difficulty_boss = false
	var noboss_landed := 0
	XTianqiRunewords.begin_wire_audit()
	for i in 60:
		lg_boss.random = XBattleRandom.create("%016x" % (0x7250 + i))
		e_boss.hp = e_boss.mhp
		e_boss.state_ids.erase(10)
		e_boss.state_turns.erase(10)
		lg_boss._apply_effect(actor, e_boss, eff_sleep, {"skill": t720_sk21, "added": [], "removed": []})
		if e_boss.is_state_affected(10):
			noboss_landed += 1
	var audit_noboss := XTianqiRunewords.end_wire_audit()
	# code==32 在 sequence_buff 被拒（目标已死亡，t.is_dead() 直接 return）时 applied/flipped 均为 0
	var e_pdead := TraitEnemy.new()
	e_pdead.setup(int(e0.enemy_id), 1, 100.0)
	e_pdead.test_traits = [{"code": XBattler.TRAIT_DEBUFF_RATE, "dataId": 6, "value": 0.5}]
	e_pdead.param_mark_dirty()
	e_pdead.param_refresh()
	e_pdead.luk_override = actor.luk
	e_pdead.hp = 0.0
	e_pdead.state_ids = [1]
	XTianqiRunewords.begin_wire_audit()
	for _i in 60:
		e_pdead.buffs = [0, 0, 0, 0, 0, 0, 0, 0]
		e_pdead.buff_turns = [0, 0, 0, 0, 0, 0, 0, 0]
		lg32_on._apply_effect(actor, e_pdead, t720_eff32, {"skill": t720_sk32, "added": [], "removed": []})
	var audit_pdead := XTianqiRunewords.end_wire_audit()
	_check("t720_debuff_boss_hyper_armor_and_seq_buff_probe",
		XEnemy.boss_control_state(10)
		and boss_landed == 0
		and int(audit_boss.get("debuff_state_eval", 0)) == 60
		and int(audit_boss.get("debuff_state_applied", 0)) == 0
		and int(audit_boss.get("debuff_state_flipped", 0)) == 0
		and int(audit_boss.get("debuff_state_resisted", 0)) == noboss_landed
		and noboss_landed > 0
		and int(audit_noboss.get("debuff_state_applied", 0)) == noboss_landed
		and int(audit_pdead.get("debuff_param_eval", 0)) == 60
		and int(audit_pdead.get("debuff_param_applied", 0)) == 0
		and int(audit_pdead.get("debuff_param_flipped", 0)) == 0,
		[boss_landed, audit_boss, noboss_landed, audit_noboss, audit_pdead])

	# 5) 护盾量实战路径（73 坚不可摧 +10% × 5671 技能卡重构护盾）＋回退开关＋预览不加盾
	actor.equips[w_slot] = null
	actor.equips[a_slot] = g_sh
	actor.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
	actor.refresh_passive()
	var sh_sk := XDB.rec("Skills", 5671)  # 战技:地心·玉璋护盾（shield pct=0.2）
	var sh_base_expected := floorf(float(actor.mhp) * 0.2) * (1.0 + actor.shield_effect_bonus())
	var sh_on_expected := floorf(float(actor.mhp) * 0.2 * 1.10) * (1.0 + actor.shield_effect_bonus())
	actor.shield = 0.0
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = false
	XTianqiSkills.after_formula(actor, actor, sh_sk)
	var sh_got_off := actor.shield
	actor.shield = 0.0
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	XTianqiRunewords.begin_wire_audit()
	XTianqiSkills.after_formula(actor, actor, sh_sk)
	var sh_got_on := actor.shield
	var audit_sh := XTianqiRunewords.end_wire_audit()
	actor.shield = 0.0
	XTianqiRunewords.STANDALONE = false
	XTianqiSkills.after_formula(actor, actor, sh_sk)
	var sh_got_sa_off := actor.shield
	XTianqiRunewords.STANDALONE = true
	# 预览模式（XFormulaExecution.run_item execute=false）不加盾；正式执行（execute=true）经 after_formula 加 +10% 盾
	actor.shield = 0.0
	XFormulaExecution.run_item(sh_sk, actor, actor, s.variables, s.switches, false)
	var sh_preview := actor.shield
	actor.shield = 0.0
	XFormulaExecution.run_item(sh_sk, actor, actor, s.variables, s.switches, true)
	var sh_exec := actor.shield
	_check("t720_shield_battle_wiring_and_rollback", absf(sh_got_off - sh_base_expected) < 1e-4 and absf(sh_got_on - sh_on_expected) < 1e-4 and absf(sh_exec - sh_on_expected) < 1e-4 and sh_got_on > sh_got_off and absf(sh_got_sa_off - sh_base_expected) < 1e-4 and sh_preview == 0.0 and int(audit_sh.get("shield_eval", 0)) == 1 and float(audit_sh.get("shield_bonus_total", 0.0)) > 0.0,
		[sh_got_off, sh_base_expected, sh_got_on, sh_exec, sh_on_expected, sh_got_sa_off, sh_preview, audit_sh])

	# 6) 西游档零改动（两实战入口恒返回单位值／0，code21/code32 结算结果开开关全等）
	XState.current = xs
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	var xa_w := xa.equip_slots().find(1)
	var xa_a := xa.equip_slots().find(3)
	if xa_a < 0:
		xa_a = xa.equip_slots().find(4)
	xa.equips[xa_w] = g_deb
	if xa_a >= 0:
		xa.equips[xa_a] = g_sh
	xa.refresh_passive()
	var xe: XEnemy = xlogic.enemies[0]
	xe.luk = xa.luk
	var x_hits_on := 0
	var x_hits_off := 0
	var xlg1 := XBattleLogic.new()
	xlg1.setup(2, xs, XBattleRandom.create("0000000000000723"))
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	for _i in 60:
		xe.state_ids.clear()
		xe.hp = xe.mhp
		var xr := {"skill": t720_sk21, "added": [], "removed": []}
		xlg1._apply_effect(xa, xe, t720_eff21, xr)
		if (xr.added as Array).has(4):
			x_hits_on += 1
	var xlg2 := XBattleLogic.new()
	xlg2.setup(2, xs, XBattleRandom.create("0000000000000723"))
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = false
	for _i in 60:
		xe.state_ids.clear()
		xe.hp = xe.mhp
		var xr := {"skill": t720_sk21, "added": [], "removed": []}
		xlg2._apply_effect(xa, xe, t720_eff21, xr)
		if (xr.added as Array).has(4):
			x_hits_off += 1
	xa.shield = 0.0
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = true
	XTianqiSkills.after_formula(xa, xa, sh_sk)
	_check("t720_xiyou_zero_change", absf(XTianqiRunewords.battle_shield_mult(xa) - 1.0) < 1e-6 and absf(XTianqiRunewords.battle_debuff_rate_add(xa, t720_sk21)) < 1e-6 and x_hits_on == x_hits_off and xa.shield == 0.0,
		[x_hits_on, x_hits_off, xa.shield])

	# 7) T995：新角色（空 zhenqi）先切符文槽、再选道法，不崩、数据完整，存读一次也对
	XState.current = s
	actor.zhenqi = {}
	actor.equips[w_slot] = g_staff
	actor.equips[a_slot] = g_sh
	var set_fresh_ok := XTianqiRunewords.set_active_slot(actor, a_slot)
	var z_after_slot: Dictionary = actor.zhenqi.duplicate(true)
	var keys_ok_slot := z_after_slot.has_all(["qi", "firsts", "realm", "pending", "daofa", "spec", XTianqiRunewords.ZHENQI_SLOT_KEY]) and int(z_after_slot.get(XTianqiRunewords.ZHENQI_SLOT_KEY, -1)) == a_slot
	XTianqiBrand.carve(actor)
	XZhenqi.data(actor)["brand_realm"] = 1
	var df_roll := XTianqiBrandRealm.daofa_roll(s, actor, 1)
	var df_choices: Array = df_roll.get("choices", [])
	var pick_df := str(df_choices[0]) if not df_choices.is_empty() else ""
	var df_err := XTianqiBrandRealm.choose_daofa(s, actor, 1, pick_df, 0, "random") if pick_df != "" else "no_roll"
	var raw_tq: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var s_back := XState.from_dict(raw_tq)
	XState.current = s_back
	var a_back := s_back.actor(actor.actor_id)
	var keys_ok_back := a_back.zhenqi.has_all(["qi", "firsts", "realm", "pending", "daofa", "spec", XTianqiRunewords.ZHENQI_SLOT_KEY])
	_check("t995_fresh_actor_slot_then_daofa_and_save",
		set_fresh_ok and keys_ok_slot and df_err == "" and pick_df != ""
		and XTianqiBrandRealm.active_daofas(actor, s).has(pick_df)
		and keys_ok_back
		and XTianqiRunewords.active_slot(a_back, s_back) == a_slot
		and int(a_back.zhenqi.get(XTianqiRunewords.ZHENQI_SLOT_KEY, -1)) == a_slot
		and XTianqiBrandRealm.active_daofas(a_back, s_back).has(pick_df),
		[set_fresh_ok, z_after_slot, pick_df, df_err, a_back.zhenqi, XTianqiRunewords.active_slot(a_back, s_back)])

	# 8) T995：西游档零差（空 zhenqi 切槽拒绝且保持空；已有 zhenqi 存读后逐字节一致、不带 runeword_slot）
	XState.current = xs
	xa.zhenqi = {}
	var x_slot_rej := not XTianqiRunewords.set_active_slot(xa, xa_w) and xa.zhenqi.is_empty()
	xa.zhenqi = XZhenqi.from_save({"qi": 123, "realm": 2, "firsts": {"normal:1": 1}, "pending": [1], "daofa": {"hufa": 1}, "spec": {}})
	var x_zq_before := JSON.stringify(xa.zhenqi)
	var xs_raw: Dictionary = JSON.parse_string(JSON.stringify(xs.to_dict()))
	var xs_back := XState.from_dict(xs_raw)
	var xa_back := xs_back.actor(xa.actor_id)
	_check("t995_xiyou_zhenqi_slot_zero_change",
		x_slot_rej and not xa_back.zhenqi.has(XTianqiRunewords.ZHENQI_SLOT_KEY) and JSON.stringify(xa_back.zhenqi) == x_zq_before,
		[x_slot_rej, x_zq_before, JSON.stringify(xa_back.zhenqi)])

	# 9) T995 P1-1：runeword_slot 五种坏值（null、数组、字典、越界、字符串）整档必可读，坏值丢弃或退回默认槽，绝不拒读
	XState.current = s
	s.set_variable(20, 26)
	XTianqiRunewords.set_active_slot(actor, a_slot)
	var base_raw: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var bad_cases := [
		{"name": "null", "val": null, "drop": true},
		{"name": "arr_empty", "val": [], "drop": true},
		{"name": "arr_num", "val": [2], "drop": true},
		{"name": "dict_empty", "val": {}, "drop": true},
		{"name": "dict_kv", "val": {"a": 1}, "drop": true},
		{"name": "str_num", "val": "2", "drop": true},
		{"name": "str_bad", "val": "bad", "drop": true},
		{"name": "oob_hi", "val": 999, "drop": false},
		{"name": "oob_lo", "val": -5, "drop": false},
	]
	var bad_fails := []
	for bc in bad_cases:
		var cand: Dictionary = base_raw.duplicate(true)
		var patched := false
		var acts = cand.get("actors", {})
		var akey := str(actor.actor_id)
		if acts is Dictionary and acts.has(akey) and acts[akey] is Dictionary:
			var row: Dictionary = acts[akey]
			if not (row.get("zhenqi") is Dictionary):
				row["zhenqi"] = XZhenqi.default_data()
			row["zhenqi"][XTianqiRunewords.ZHENQI_SLOT_KEY] = bc.val
			patched = true
		var valid_ok := XSave.valid_data(cand)
		var sb := XState.from_dict(cand)
		XState.current = sb
		var ab := sb.actor(actor.actor_id)
		var dropped_ok := (not ab.zhenqi.has(XTianqiRunewords.ZHENQI_SLOT_KEY)) if bool(bc.drop) else true
		var fallback_slot := XTianqiRunewords.active_slot(ab, sb)
		var expected_default := mini(w_slot, a_slot)
		if not (patched and valid_ok and dropped_ok and fallback_slot == expected_default):
			bad_fails.append({"case": bc.name, "patched": patched, "valid": valid_ok, "dropped": dropped_ok, "slot": fallback_slot, "want": expected_default, "zq": ab.zhenqi.get(XTianqiRunewords.ZHENQI_SLOT_KEY, "<absent>")})
	_check("t995_runeword_slot_bad_values_readable", bad_fails.is_empty(), bad_fails)

	# 恢复全局
	XTianqiRunewords.ENABLED = saved_en
	XTianqiRunewords.STANDALONE = saved_sa
	XTianqiRunewords.STONE_TRANSITION = saved_st
	XTianqiRunewords.WIRE_DEBUFF_SHIELD = saved_wire
	XTianqiGear.clear_effective_cache()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
