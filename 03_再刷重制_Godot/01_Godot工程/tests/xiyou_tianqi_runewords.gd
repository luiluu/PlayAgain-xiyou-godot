extends Node
## 【小A·T675·未经审查】天启篇符文之语核心专项（T013 2K：36 条表、一人一条、九.6 甲单乘、符石过渡、老档兼容、回退开关与西游零改动）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const SWORD := 1200   # 通用武器
const STAFF := 1020   # 法杖（测试不限武器小类）
const ARMOR := 852    # 盔甲（etypeId=4）
const STONE_ATK := 280   # 符石:力场（原版武器物攻 +2）
const STONE_HIT := 297   # 符石:精准（原版武器命中 +1%）
const NON_STONE := 258   # 劣质磨刀石（非符石，固定物攻 +2）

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
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiRunewords.STONE_TRANSITION = true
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

	# ---- 二、天启篇存档环境 ----
	var s := Kit.new_game("jianxian")
	XState.current = s
	var actor: XActor = s.members()[0]
	actor.change_level(60)
	actor.recover_all()
	var staff_id := _find_weapon_by_wtype(6)
	var sword_id := _find_weapon_by_wtype(2)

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
	_check("mult_single_15pct", absf(r_single - 1.15) < 0.002 and absf(float(d_single_rw.breakdown.row.get("runeword", 0.0)) - 1.15) < 1e-6, [r_single, d_single_rw.breakdown.row.get("runeword")])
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

	# 5) 治疗之神（heal +15%）：同装备对照 STANDALONE 开／关，治疗招严格 ×1.15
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

	# 6) 庇护者（guard -15%）防御时受击 ×0.85，非防御时 ×1.00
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
	var r_guard := float(inc_guard_rw.settled) / maxf(1.0, float(inc_guard_base.settled))
	_check("mult_guard_reduce_15pct", absf(r_guard - 0.85) < 0.002 and absf(float(inc_noguard_rw.settled) - float(inc_base.settled)) < 0.01, [r_guard, inc_guard_base.settled, inc_guard_rw.settled])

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
	_check("rollback_standalone_off", absf(float(d_sa_off.breakdown.row.get("runeword", 0.0)) - 1.0) < 1e-6 and absf(float(d_sa_off.settled) - float(d_single_base.settled)) < 0.01)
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
	_check("xiyou_damage_no_runeword_key", not (xres.breakdown.row as Dictionary).has("runeword") and absf(XTianqiRunewords.attack_mult(xa, xlogic.enemies[0], XDB.rec("Skills", 101)) - 1.0) < 1e-6)

	# 恢复全局
	XTianqiRunewords.ENABLED = saved_en
	XTianqiRunewords.STANDALONE = saved_sa
	XTianqiRunewords.STONE_TRANSITION = saved_st
	XTianqiGear.clear_effective_cache()
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
