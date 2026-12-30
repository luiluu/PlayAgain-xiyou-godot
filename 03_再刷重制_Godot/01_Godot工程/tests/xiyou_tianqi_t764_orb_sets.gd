extends Node
## 【小A·T764】宝珠十套共鸣小功能（D336 v0.3、D335、D334）全覆盖专项：
## 1. 十套 2/3 件 × 1～5 阶全整数表与 v0.3 设计稿逐格核对；水（沧澜）、风（啸风）不入套；凑不齐不生效。
## 2. 同时最多 1 套生效优先级：件数优先（3件>2件）→ 阶位高优先 → 图谱顺序优先；被顶掉的套战内不触发。
## 3. 十套各自生效实测（焚雷、秘锋含无视防总上限、寒渊含首领减半与持续伤害排除、坤岳含开战/第3回合与取较高值、
##    春生含每回合1次与不溢出、剑魄含进④池与连续挨打不叠与消耗、影猎含未出手/已出手区分、雷鸣含全体与首领减半、
##    曜岳含双防与异常抗性、夜行含行动后双闪与被控跳过不刷新）＋ damage_ledger 守卫 0 违规。
## 4. UI 验收：宝珠坊十套图谱与当前配装、说明卡（XHelpCard）与装备页插槽/卡片均显示当前生效套名与效果。
## 5. 回退开关 XTianqiOrbSets.ENABLED = false 退回 T674 停用态；西游档（XTianqi.active == false）零改动。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DAGGER := 972
const ARMOR_ID := 4184

# 五阶宝珠 ID（1～5 阶＝基 ID + 0..4）
const EDGE1 := 2947
const EDGE5 := 2951     # 锋刃（0，武）
const FIRE1 := 2952
const FIRE5 := 2956     # 烈焰（1，武）
const ICE5 := 2961      # 寒霜（2，武）
const EARTH5 := 2966    # 厚土（3，武）
const THUNDER1 := 2967
const THUNDER5 := 2971  # 雷霆（4，武）
const NATURE5 := 2976   # 青木（5，武）
const ARCANE5 := 2981   # 秘法（6，武）
const HOLY5 := 2986     # 曜光（7，武）
const DARK5 := 2991     # 幽影（8，武）
const HEAL5 := 2996     # 春泽（9，武）
const GUARD5 := 3001    # 玄甲（10，防）
const LIFE5 := 3006     # 长生（11，防）
const MANA5 := 3011     # 藏气（12，防）
const SPEED5 := 3016    # 流风（13，防）
const AIM5 := 3021      # 鹰眼（14，武）
const MIND1 := 3022
const MIND5 := 3026     # 灵慧（15，武）
const WATER5 := 3305    # 沧澜（16，武，不入套）
const WIND5 := 3310     # 啸风（17，武，不入套）

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(1000))


func _frames(n := 2) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _make_gear(s: XState, kind: String, id: int, tag: String, gems: Array) -> Dictionary:
	var g := XGear.create("weapon", id, s) if kind == "weapon" else XActor.make_equip("armor", id)
	g["instanceId"] = "t764_" + tag
	var stype := XOrbs.WEAPON_TYPE if kind == "weapon" else XOrbs.ARMOR_TYPE
	g["augmentSlots"] = []
	for _i in gems.size():
		g.augmentSlots.append(stype)
	XOrbs.ensure(g)
	for i in gems.size():
		var gid := int(gems[i])
		s.gain_item(gid, 1)
		XOrbs.apply(g, XDB.rec("Items", gid), i, s)
	return g


func _clear_equips(a: XActor) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	a.refresh_passive()
	a.param_mark_dirty()


func _find_equip_id(a: XActor, kind: String) -> int:
	var tbl: Array = XDB.table("Weapons" if kind == "weapon" else "Armors")
	for rec in tbl:
		if not (rec is Dictionary) or rec.is_empty():
			continue
		var id := int(rec.get("id", 0))
		if id <= 0:
			continue
		var cand := XActor.make_equip(kind, id)
		if cand.is_empty():
			continue
		if kind == "weapon" and not XOrbs.is_weapon_socket(cand):
			continue
		if kind == "armor" and XOrbs.is_weapon_socket(cand):
			continue
		if a.can_equip(cand):
			return id
	return DAGGER if kind == "weapon" else ARMOR_ID


func _set_orbs(s: XState, a: XActor, tag: String, wpn_gems: Array, arm_gems: Array = []) -> void:
	_clear_equips(a)
	if not wpn_gems.is_empty():
		var wid := _find_equip_id(a, "weapon")
		var w := _make_gear(s, "weapon", wid, tag + "_w", wpn_gems)
		var ws := a.equip_slots().find(int(w.get("etypeId", 1)))
		a.equips[ws if ws >= 0 else 0] = w
	if not arm_gems.is_empty():
		var aid := _find_equip_id(a, "armor")
		var ar := _make_gear(s, "armor", aid, tag + "_a", arm_gems)
		var aslot := a.equip_slots().find(int(ar.get("etypeId", 4)))
		a.equips[aslot if aslot >= 0 else mini(2, a.equips.size() - 1)] = ar
	a.refresh_passive()
	a.param_mark_dirty()
	a.param_refresh()


func _make_skill(id: int, name_s: String, elem_id: int, hit_type: int, dmg_type: int, _raw_val: float, crit := false, effects: Array = []) -> Dictionary:
	var base := XDB.rec("Skills", 1).duplicate(true)
	base["id"] = id
	base["name"] = name_s
	base["stypeId"] = 1
	base["scope"] = 1 if dmg_type in [1, 2, 5, 6] else 7
	base["hitType"] = hit_type
	base["successRate"] = 100
	base["repeats"] = 1
	base["tpGain"] = 0
	base["mpCost"] = 0
	base["tpCost"] = 0
	var dmg: Dictionary = (base.get("damage", {}) as Dictionary).duplicate(true)
	dmg["type"] = dmg_type
	dmg["elementId"] = elem_id
	dmg["variance"] = 0
	dmg["critical"] = crit
	base["damage"] = dmg
	base["effects"] = effects
	base["note"] = ""
	base["meta"] = {}
	base["yep"] = {}
	return base


func _new_battle(s: XState, enemies_cfg: Array) -> XBattleLogic:
	XState._become_current(s)
	var logic := XBattleLogic.new()
	logic.setup(3, s, XBattleRandom.create("0000000000000764"))
	logic.enemies = []
	for i in enemies_cfg.size():
		var ec: Dictionary = enemies_cfg[i]
		var e := XEnemy.new()
		e.setup(int(ec.get("id", 1)), 1, 100.0)
		e.hp = float(ec.get("hp", 50000.0))
		if bool(ec.get("boss", false)):
			e.boss_difficulty_boss = true
		e.param_mark_dirty()
		e.param_refresh()
		e.hp = e.mhp
		logic.enemies.append(e)
	XTianqiElements.start(logic)
	XTianqiOrbSets.start(logic)
	logic.turn = 1
	return logic


func _end_battle(logic: XBattleLogic) -> void:
	if logic != null:
		logic.end_battle()
	XAlienBattle._logic_ref = null


func _pick_shop(shop: XOrbShop, label: String) -> bool:
	var rows: Array = shop.tree.rows if shop.tree != null else shop.choice.rows
	var idx := rows.find_custom(func(r): return str(r.label) == label)
	if idx < 0:
		return false
	if shop.tree != null:
		shop.tree.index = idx
		shop.tree.ok()
	else:
		shop.choice.index = idx
		shop.choice.ok()
	return true


func _run() -> void:
	var prev_enabled := XTianqiOrbSets.ENABLED
	var prev_no_set := XOrbs.TIANQI_NO_SET_DMG
	var prev_table := XTianqiOrbs.TABLE
	var prev_deck := XTianqiElements.DECK
	var prev_guard := XTianqiLedger.GUARD
	XTianqiOrbSets.ENABLED = true
	XOrbs.TIANQI_NO_SET_DMG = true
	XTianqiOrbs.TABLE = true
	XTianqiOrbs.clear_cache()
	XTianqiLedger.violations.clear()

	# ---- 1. 十套整数表核对、水风不入套、凑不齐不生效、同时最多 1 套优先级 ----
	var expected := {
		0: [[3, 5, 6, 8, 10], [6, 8, 10, 12, 15]],  # 焚雷
		1: [[3, 5, 6, 8, 10], [6, 8, 10, 12, 15]],  # 秘锋
		2: [[2, 3, 5, 6, 8], [5, 6, 8, 10, 12]],    # 寒渊
		3: [[3, 5, 6, 8, 10], [5, 6, 8, 10, 12]],   # 坤岳
		4: [[2, 3, 5, 6, 8], [3, 5, 6, 8, 10]],     # 春生
		5: [[3, 5, 6, 8, 10], [6, 8, 10, 12, 15]],  # 剑魄
		6: [[3, 5, 6, 8, 10], [6, 8, 10, 12, 15]],  # 影猎
		7: [[2, 3, 5, 6, 8], [5, 6, 8, 10, 12]],    # 雷鸣
		8: [[3, 5, 6, 8, 10], [6, 8, 10, 12, 15]],  # 曜岳
		9: [[2, 3, 5, 6, 8], [5, 6, 8, 10, 12]],    # 夜行
	}
	var table_ok := XTianqiOrbSets.SETS.size() == 10
	for idx in expected:
		for r in range(1, 6):
			if XTianqiOrbSets.value_for(idx, 2, r) != int(expected[idx][0][r - 1]):
				table_ok = false
			if XTianqiOrbSets.value_for(idx, 3, r) != int(expected[idx][1][r - 1]):
				table_ok = false
	_check("table_10sets_integer_exact", table_ok)

	var s := Kit.new_game("jianxian")
	XState._become_current(s)
	var a: XActor = s.battle_members()[0]

	# 水风不入套
	_set_orbs(s, a, "wf", [WATER5, WIND5], [])
	_check("water_wind_no_set", XTianqiOrbSets.active_of(a, s).is_empty(), XTianqiOrbSets.active_of(a, s))

	# 凑不齐（只有 1 颗烈焰）不生效
	_set_orbs(s, a, "one", [FIRE5], [])
	_check("incomplete_no_set", XTianqiOrbSets.active_of(a, s).is_empty(), XTianqiOrbSets.active_of(a, s))

	# 优先级 1：件数优先（3件1阶焚雷 > 2件5阶坤岳）
	_set_orbs(s, a, "prio_pieces", [FIRE1, THUNDER1, MIND1], [GUARD5, LIFE5])
	var p1 := XTianqiOrbSets.active_of(a, s)
	_check("prio_pieces_3_over_2", str(p1.get("key", "")) == "fenlei" and int(p1.get("pieces", 0)) == 3 and int(p1.get("rank", 0)) == 1 and int(p1.get("pct", 0)) == 6, p1)

	# 优先级 2：同件数阶位高优先（2件5阶坤岳 > 2件1阶焚雷）
	_set_orbs(s, a, "prio_rank", [FIRE1, THUNDER1], [GUARD5, LIFE5])
	var p2 := XTianqiOrbSets.active_of(a, s)
	_check("prio_rank_higher_wins", str(p2.get("key", "")) == "kunyue" and int(p2.get("pieces", 0)) == 2 and int(p2.get("rank", 0)) == 5 and int(p2.get("pct", 0)) == 10, p2)

	# 优先级 3：同件数同阶位图谱顺序优先（2件5阶焚雷 index=0 > 2件5阶秘锋 index=1）
	_set_orbs(s, a, "prio_order", [FIRE5, MIND5, EDGE5], [])
	var p3 := XTianqiOrbSets.active_of(a, s)
	_check("prio_order_index_wins", str(p3.get("key", "")) == "fenlei" and int(p3.get("pieces", 0)) == 2 and int(p3.get("rank", 0)) == 5, p3)

	# ---- 2. 十套战斗实测 ----
	# 先在关闭牌局随机抗性（保证元素承伤率 1.0 可精确验算）与开启牌局两种情形下验证

	# 2.1 焚雷：火附雷、雷附火、不二次附伤、附带系免疫时附伤为 0
	XTianqiElements.DECK = false
	_set_orbs(s, a, "fenlei3", [FIRE5, THUNDER5, MIND5], [])
	var lg1 := _new_battle(s, [{"id": 1}])
	var e1: XEnemy = lg1.enemies[0]
	e1.hp = e1.mhp
	var fire_sk := _make_skill(990001, "测火", 2, 2, 1, 1000.0)
	var thunder_sk := _make_skill(990002, "测雷", 5, 2, 1, 1000.0)
	var water_sk := _make_skill(990003, "测水", 14, 2, 1, 1000.0)
	var r_fire := lg1.apply(a, fire_sk, e1)
	var extra_f := float(r_fire.get("orb_extra_dmg", 0.0))
	var exp_f := floorf(float(r_fire.hp) * 0.15 * maxf(0.0, e1.element_rate(5)))
	var rec_fire_ok := is_equal_approx(float(r_fire.get("record_hp", 0.0)), floorf(maxf(0.0, float(r_fire.hp))) + floorf(extra_f))
	var r_th := lg1.apply(a, thunder_sk, e1)
	var extra_t := float(r_th.get("orb_extra_dmg", 0.0))
	var r_wa := lg1.apply(a, water_sk, e1)
	_check("set0_fenlei_fire_and_thunder",
		extra_f > 0.0 and is_equal_approx(extra_f, exp_f) and int(r_fire.get("orb_extra_elem", 0)) == 5
		and rec_fire_ok
		and extra_t > 0.0 and int(r_th.get("orb_extra_elem", 0)) == 2
		and float(r_wa.get("orb_extra_dmg", 0.0)) == 0.0
		and int(XTianqiOrbSets.stats(lg1).get("fenlei_hits", 0)) == 2,
		[extra_f, exp_f, rec_fire_ok, r_fire.get("record_hp", 0.0), r_fire.hp, extra_t, r_wa.get("orb_extra_dmg", 0.0), XTianqiOrbSets.stats(lg1)])

	# P3-2 专项：焚雷附伤打死目标时，计入 record_hp 且同一次 apply 里的击杀类钩子（七印 killed）看得到
	var e1_kill: XEnemy = XEnemy.new()
	e1_kill.setup(1, 1, 100.0)
	e1_kill.param_mark_dirty()
	e1_kill.param_refresh()
	e1_kill.hp = float(r_fire.hp) + 1.0  # 主伤打完剩 1 血，焚雷附伤补刀击杀
	lg1.enemies.append(e1_kill)
	XTianqiQiyinEffects.start(lg1)
	XTianqiQiyinEffects.begin_action(lg1, a, fire_sk)
	var r_fkill := lg1.apply(a, fire_sk, e1_kill)
	var qy_killed: Array = (lg1.get_meta("xqiyin", {}) as Dictionary).get("act", {}).get("killed", [])
	_check("p3_2_bonus_dmg_record_hp_and_kill_hook_sees_death",
		e1_kill.is_dead() and bool(r_fkill.get("died", false))
		and float(r_fkill.get("orb_extra_dmg", 0.0)) > 0.0
		and is_equal_approx(float(r_fkill.get("record_hp", 0.0)), floorf(maxf(0.0, float(r_fkill.hp))) + floorf(float(r_fkill.get("orb_extra_dmg", 0.0))))
		and qy_killed.has(e1_kill),
		[e1_kill.is_dead(), r_fkill.get("died", false), r_fkill.hp, r_fkill.get("orb_extra_dmg", 0.0), r_fkill.get("record_hp", 0.0), qy_killed.size()])
	_end_battle(lg1)

	# 2.2 秘锋：物理/奥术无视双防 15% 且计入 40% 总上限（火不触发）
	XTianqiElements.DECK = true
	_set_orbs(s, a, "mifeng3", [ARCANE5, EDGE5, MIND5], [])
	var lg2 := _new_battle(s, [{"id": 1}])
	var e2: XEnemy = lg2.enemies[0]
	var phys_sk := _make_skill(990004, "测物", 1, 1, 1, 1000.0)
	var arc_sk := _make_skill(990005, "测奥", 7, 2, 1, 1000.0)
	var d_phys := XDamage.calculate(phys_sk, a, e2, {"critical": false, "variance": 0.0, "tianqi_logic": lg2})
	var d_arc := XDamage.calculate(arc_sk, a, e2, {"critical": false, "variance": 0.0, "tianqi_logic": lg2})
	var d_fire2 := XDamage.calculate(fire_sk, a, e2, {"critical": false, "variance": 0.0, "tianqi_logic": lg2})
	var di_p: Dictionary = d_phys.get("breakdown", {}).get("row", {}).get("defIgnore", {})
	var di_a: Dictionary = d_arc.get("breakdown", {}).get("row", {}).get("defIgnore", {})
	var di_f: Dictionary = d_fire2.get("breakdown", {}).get("row", {}).get("defIgnore", {})
	# 测试 40% 总上限：通过 moduleFacts 模拟已有 30% 种族无视防，加上秘锋 15% 应封在 40%（实际贡献 10%）
	var di_cap := XTianqiLedger.def_ignore_summary(a, e2, 1, {"mode": "physical", "physicalDefenseRate": 0.7, "magicalDefenseRate": 0.7},
		[{"module": "race-blessings", "ops": [{"op": "mul", "field": "physicalDefenseRate", "value": 0.7}, {"op": "mul", "field": "magicalDefenseRate", "value": 0.7}]}],
		{}, phys_sk, {"tianqi_logic": lg2})
	# P3-3 专项：orb_capped 只按本次攻击那一侧的防算（物理攻击时魔防侧超上限不算触顶；魔法攻击时物防侧超上限不算触顶）
	var di_cap_p_only_m := XTianqiLedger.def_ignore_summary(a, e2, 1, {"mode": "physical", "physicalDefenseRate": 1.0, "magicalDefenseRate": 0.7},
		[{"module": "race-blessings", "ops": [{"op": "mul", "field": "magicalDefenseRate", "value": 0.7}]}],
		{}, phys_sk, {"tianqi_logic": lg2})
	var di_cap_m_only_p := XTianqiLedger.def_ignore_summary(a, e2, 7, {"mode": "magical", "physicalDefenseRate": 0.7, "magicalDefenseRate": 1.0},
		[{"module": "race-blessings", "ops": [{"op": "mul", "field": "physicalDefenseRate", "value": 0.7}]}],
		{}, arc_sk, {"tianqi_logic": lg2})
	_check("set1_mifeng_pierce_and_cap",
		is_equal_approx(float(di_p.get("orb_p", 0.0)), 0.15)
		and is_equal_approx(float(di_a.get("orb_m", 0.0)), 0.15)
		and is_equal_approx(float(di_f.get("orb_p", 0.0)), 0.0)
		and is_equal_approx(float(di_cap.get("quota_p", 0.0)), 0.40)
		and is_equal_approx(float(di_cap.get("orb_eff_p", 0.0)), 0.10)
		and bool(di_cap.get("orb_capped", false)),
		[di_p, di_a, di_f, di_cap])
	_check("p3_3_mifeng_orb_capped_active_side_only",
		not bool(di_cap_p_only_m.get("orb_capped", true))
		and not bool(di_cap_p_only_m.get("orb_capped_p", true))
		and bool(di_cap_p_only_m.get("orb_capped_m", false))
		and not bool(di_cap_m_only_p.get("orb_capped", true))
		and bool(di_cap_m_only_p.get("orb_capped_p", false))
		and not bool(di_cap_m_only_p.get("orb_capped_m", true)),
		[di_cap_p_only_m, di_cap_m_only_p])
	_end_battle(lg2)

	# 2.3 寒渊：寒冰攻击与受击降物攻/魔攻/敏捷 12%（首领 6%），持续 2 回合，刷新不叠
	XTianqiElements.DECK = false
	_set_orbs(s, a, "hanyuan3", [ICE5], [MANA5, GUARD5])
	var lg3 := _new_battle(s, [{"id": 1, "boss": false}, {"id": 1, "boss": true}])
	var e3_mob: XEnemy = lg3.enemies[0]
	var e3_boss: XEnemy = lg3.enemies[1]
	var mob_atk0 := e3_mob.atk
	var boss_atk0 := e3_boss.atk
	var ice_sk := _make_skill(990006, "测冰", 3, 2, 1, 500.0)
	lg3.apply(a, ice_sk, e3_mob)
	var mob_atk1 := e3_mob.atk
	var mob_pr_atk := XTianqiOrbSets.param_rate(e3_mob, 2)
	var mob_pr_mat := XTianqiOrbSets.param_rate(e3_mob, 4)
	var mob_pr_agi := XTianqiOrbSets.param_rate(e3_mob, 6)
	lg3.apply(a, ice_sk, e3_mob)  # 重复触发不叠加
	var mob_atk2 := e3_mob.atk
	# 首领攻击持寒渊者（受击支）
	lg3.apply(e3_boss, phys_sk, a)
	var boss_atk1 := e3_boss.atk
	var boss_pr_atk := XTianqiOrbSets.param_rate(e3_boss, 2)
	_check("set2_hanyuan_exact_rates",
		is_equal_approx(mob_pr_atk, 0.88) and is_equal_approx(mob_pr_mat, 0.88)
		and is_equal_approx(mob_pr_agi, 0.88) and is_equal_approx(boss_pr_atk, 0.94),
		[mob_pr_atk, mob_pr_mat, mob_pr_agi, boss_pr_atk])
	# 2 次 end_turn 后恢复
	XTianqiOrbSets.end_turn(lg3)
	var mob_after1 := e3_mob.atk
	XTianqiOrbSets.end_turn(lg3)
	var mob_after2 := e3_mob.atk
	_check("set2_hanyuan_debuff_boss_half_and_expire",
		is_equal_approx(XTianqiOrbSets.param_rate(e3_mob, 2), 1.0)
		and mob_atk1 < mob_atk0 and is_equal_approx(mob_atk1, mob_atk2)
		and boss_atk1 < boss_atk0 and boss_atk1 > mob_atk1
		and is_equal_approx(mob_after1, mob_atk1)
		and is_equal_approx(mob_after2, mob_atk0),
		[mob_atk0, mob_atk1, mob_atk2, boss_atk0, boss_atk1, mob_after1, mob_after2])
	_end_battle(lg3)

	# 2.4 坤岳：开战给 12% 护盾；第 2 回合不补；第 3 回合补至 12%；已有更高护盾时不累加取较高值
	_set_orbs(s, a, "kunyue3", [EARTH5], [GUARD5, LIFE5])
	a.shield = 0.0
	var lg4 := _new_battle(s, [{"id": 1}])
	var sh_t1 := a.shield
	var want_sh := floorf(a.mhp * 0.12)
	a.shield = want_sh * 0.5
	lg4.turn = 2
	XTianqiOrbSets.turn_begin(lg4)
	var sh_t2 := a.shield  # 第 2 回合不补
	lg4.turn = 3
	XTianqiOrbSets.turn_begin(lg4)
	var sh_t3 := a.shield  # 第 3 回合补回至 want_sh
	a.shield = want_sh * 2.0
	lg4.turn = 5
	XTianqiOrbSets.turn_begin(lg4)
	var sh_t5 := a.shield  # 已有更高护盾，不累加取较高值
	_check("set3_kunyue_periodic_shield_max",
		absf(sh_t1 - want_sh) <= 2.0
		and absf(sh_t2 - want_sh * 0.5) <= 2.0
		and absf(sh_t3 - want_sh) <= 2.0
		and absf(sh_t5 - want_sh * 2.0) <= 2.0,
		[want_sh, sh_t1, sh_t2, sh_t3, sh_t5])
	_end_battle(lg4)

	# 2.5 春生：使用自然或治疗技能时为生命比例最低队友回已损生命 10%，每回合限 1 次，满血不溢出
	_set_orbs(s, a, "chunsheng3", [NATURE5, HEAL5], [LIFE5])
	var lg5 := _new_battle(s, [{"id": 1}])
	var ally: XActor = lg5.actors[0]
	ally.hp = floorf(ally.mhp * 0.4)
	var hp_pre := ally.hp
	var lost0 := ally.mhp - hp_pre
	var nat_sk := _make_skill(990007, "测自然", 6, 2, 1, 100.0)
	XTianqiOrbSets.end_action(lg5, a, nat_sk, true, false)
	var hp_post1 := ally.hp
	# 同回合第二次施放不再触发
	XTianqiOrbSets.end_action(lg5, a, nat_sk, true, false)
	var hp_post2 := ally.hp
	# 满血不溢出
	lg5.turn = 2
	for m in lg5.actors:
		m.hp = m.mhp
	XTianqiOrbSets.end_action(lg5, a, nat_sk, true, false)
	_check("set4_chunsheng_heal_once_no_overflow",
		is_equal_approx(hp_post1 - hp_pre, floorf(lost0 * 0.10))
		and is_equal_approx(hp_post2, hp_post1)
		and ally.hp <= ally.mhp,
		[hp_pre, hp_post1, hp_post2, floorf(lost0 * 0.10)])
	_end_battle(lg5)

	# 2.6 剑魄：受敌攻击后下次物理攻击暴击率 & 暴击伤害各 +15%（进④池 criticalAdd），打出后消耗，连续挨打不叠
	# 含 P2（必中 hitType=0 物理元素技吃剑魄；火元素 hitType=1 不吃）与 P3-1（追加释放、反击、嵌套 execute、裸 apply 均不白吃；preview 不消耗）
	XTianqiElements.DECK = true
	_set_orbs(s, a, "jianpo3", [EDGE5, AIM5], [GUARD5])
	var lg6 := _new_battle(s, [{"id": 1}])
	var e6: XEnemy = lg6.enemies[0]
	var phys_certain_sk := _make_skill(990009, "测必中物理", 1, 0, 1, 1000.0, true)
	var fire_phys_hit_sk := _make_skill(990010, "测火物命中", 2, 1, 1, 1000.0, true)
	var cri_before := XTianqiOrbSets.cri_bonus(lg6, a, phys_sk)
	lg6.apply(e6, phys_sk, a)
	lg6.apply(e6, phys_sk, a)  # 连续挨打不叠加
	var cri_ready := XTianqiOrbSets.cri_bonus(lg6, a, phys_sk)
	var cdmg_ready := XTianqiOrbSets.crit_dmg_add(a, phys_sk, {"tianqi_logic": lg6, "preview": true})
	var cri_certain_phys := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)
	var cdmg_certain_phys := XTianqiOrbSets.crit_dmg_add(a, phys_certain_sk, {"tianqi_logic": lg6, "preview": true})
	var cri_fire_hit1 := XTianqiOrbSets.cri_bonus(lg6, a, fire_phys_hit_sk)
	var cdmg_fire_hit1 := XTianqiOrbSets.crit_dmg_add(a, fire_phys_hit_sk, {"tianqi_logic": lg6, "preview": true})
	var cri_mag := XTianqiOrbSets.cri_bonus(lg6, a, fire_sk)  # 非物理不触发
	# preview 预览不消耗
	XDamage.preview_detail(phys_certain_sk, a, e6, {"tianqi_logic": lg6, "critical": true})
	var cri_after_preview := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)
	# 标准 execute 帧：必中物理元素技吃剑魄并在 end_exec 消耗
	XTianqiOrbSets.begin_exec(lg6, a)
	XTianqiOrbSets.begin_action(lg6, a, phys_certain_sk)
	var d_jp := XDamage.calculate(phys_certain_sk, a, e6, {"critical": true, "variance": 0.0, "tianqi_logic": lg6})
	var cri_in_frame := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)  # 同一帧多段共享
	XTianqiOrbSets.end_exec(lg6, a)
	XTianqiOrbSets.end_action(lg6, a, phys_certain_sk, true, false)
	var cri_after := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)
	_check("set5_jianpo_crit_pool_and_consume",
		is_equal_approx(cri_before, 0.0)
		and is_equal_approx(cri_ready, 0.15)
		and is_equal_approx(cdmg_ready, 0.15)
		and is_equal_approx(cri_mag, 0.0)
		and is_equal_approx(cri_after_preview, 0.15)
		and is_equal_approx(cri_in_frame, 0.15)
		and is_equal_approx(cri_after, 0.0)
		and float(d_jp.value) > 0.0,
		[cri_before, cri_ready, cdmg_ready, cri_mag, cri_after_preview, cri_in_frame, cri_after])
	_check("p2_jianpo_certain_phys_element_and_fire_hit1_excluded",
		is_equal_approx(cri_certain_phys, 0.15)
		and is_equal_approx(cdmg_certain_phys, 0.15)
		and is_equal_approx(cri_fire_hit1, 0.0)
		and is_equal_approx(cdmg_fire_hit1, 0.0),
		[cri_certain_phys, cdmg_certain_phys, cri_fire_hit1, cdmg_fire_hit1])

	# P3-1 反例 1：主行动非物理、追加释放（XTianqiSkills._cast）是物理 → 追加吃到剑魄并在追加结束消耗，后续不白吃
	e6.state_ids.clear(); e6.hp = e6.mhp; a.hp = a.mhp
	lg6.apply(e6, phys_sk, a)  # 蓄势
	var c0 := int(XTianqiOrbSets.stats(lg6).get("jianpo_consumed", 0))
	var ev0 := int(XTianqiOrbSets.stats(lg6).get("jianpo_eval", 0))
	lg6.execute(a, fire_sk, e6)  # 主行动非物理，不消耗
	e6.state_ids.clear(); e6.hp = e6.mhp
	var cri_after_fire_main := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)
	XTianqiSkills._cast(lg6, a, phys_certain_sk, [e6])  # 追加物理释放
	var cri_after_cast := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)
	var c1 := int(XTianqiOrbSets.stats(lg6).get("jianpo_consumed", 0))
	var ev1 := int(XTianqiOrbSets.stats(lg6).get("jianpo_eval", 0))
	_check("p3_1_jianpo_followup_cast_consumes",
		is_equal_approx(cri_after_fire_main, 0.15)
		and ev1 > ev0 and c1 == c0 + 1
		and is_equal_approx(cri_after_cast, 0.0),
		[cri_after_fire_main, ev0, ev1, c0, c1, cri_after_cast])

	# P3-1 反例 2：反击（_counter_attack）用到剑魄后当场消耗，第二次反击不再白吃
	e6.state_ids.clear(); e6.hp = e6.mhp; a.hp = a.mhp
	lg6.apply(e6, phys_sk, a)  # 蓄势
	var c2_before := int(XTianqiOrbSets.stats(lg6).get("jianpo_consumed", 0))
	var ev2_before := int(XTianqiOrbSets.stats(lg6).get("jianpo_eval", 0))
	lg6._counter_attack(e6, a, phys_certain_sk)
	var cri_after_cnt1 := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)
	var c2_mid := int(XTianqiOrbSets.stats(lg6).get("jianpo_consumed", 0))
	var ev2_mid := int(XTianqiOrbSets.stats(lg6).get("jianpo_eval", 0))
	e6.state_ids.clear(); e6.hp = e6.mhp
	lg6._counter_attack(e6, a, phys_certain_sk)  # 第二次反击不能白吃
	var ev2_after := int(XTianqiOrbSets.stats(lg6).get("jianpo_eval", 0))
	_check("p3_1_jianpo_counter_consumes_no_double_dip",
		ev2_mid == ev2_before + 1 and c2_mid == c2_before + 1
		and is_equal_approx(cri_after_cnt1, 0.0)
		and ev2_after == ev2_mid,
		[ev2_before, ev2_mid, ev2_after, c2_before, c2_mid, cri_after_cnt1])

	# P3-1 反例 3：物理主行动期间发生嵌套 execute（其他行动者递增 action_seq + 同行动者嵌套帧），外层结束仍正常消耗且内层不白吃
	e6.state_ids.clear(); e6.hp = e6.mhp; a.hp = a.mhp
	lg6.apply(e6, phys_sk, a)  # 蓄势
	var c3_before := int(XTianqiOrbSets.stats(lg6).get("jianpo_consumed", 0))
	XTianqiOrbSets.begin_exec(lg6, a)
	XTianqiOrbSets.begin_action(lg6, a, phys_certain_sk)
	XDamage.calculate(phys_certain_sk, a, e6, {"critical": true, "variance": 0.0, "tianqi_logic": lg6})
	# 模拟中途其他行动者嵌套 execute 递增全局 action_seq
	lg6.execute(e6, fire_sk, a)
	# 模拟中途同行动者嵌套 execute：外层已占用本次蓄势，嵌套新帧不能再吃
	XTianqiOrbSets.begin_exec(lg6, a)
	var cri_nested_same := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)
	XTianqiOrbSets.end_exec(lg6, a)
	XTianqiOrbSets.end_exec(lg6, a)
	var cri_after_nested := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)
	var c3_after := int(XTianqiOrbSets.stats(lg6).get("jianpo_consumed", 0))
	# 额外校验：绕过 execute 裸调 apply 用到剑魄也会立即消耗
	e6.state_ids.clear(); e6.hp = e6.mhp; a.hp = a.mhp
	lg6.apply(e6, phys_sk, a)
	lg6.apply(a, phys_certain_sk, e6)
	var cri_after_loose := XTianqiOrbSets.cri_bonus(lg6, a, phys_certain_sk)
	_check("p3_1_jianpo_nested_execute_and_loose_apply_consume",
		is_equal_approx(cri_nested_same, 0.0)
		and c3_after == c3_before + 1
		and is_equal_approx(cri_after_nested, 0.0)
		and is_equal_approx(cri_after_loose, 0.0),
		[cri_nested_same, c3_before, c3_after, cri_after_nested, cri_after_loose])
	XTianqiElements.DECK = false
	_end_battle(lg6)

	# 2.7 影猎：攻击本回合未出手敌人附带 15% 黑暗伤害；已出手敌人不触发
	_set_orbs(s, a, "yinglie3", [AIM5, DARK5], [SPEED5])
	var lg7 := _new_battle(s, [{"id": 1}])
	var e7: XEnemy = lg7.enemies[0]
	lg7._acted.clear()
	var r_unacted := lg7.apply(a, phys_sk, e7)
	var ex_unacted := float(r_unacted.get("orb_extra_dmg", 0.0))
	var rec_yl_ok := is_equal_approx(float(r_unacted.get("record_hp", 0.0)), floorf(maxf(0.0, float(r_unacted.hp))) + floorf(ex_unacted))
	lg7._acted[e7] = 1
	var r_acted := lg7.apply(a, phys_sk, e7)
	var ex_acted := float(r_acted.get("orb_extra_dmg", 0.0))
	_check("set6_yinglie_unacted_only",
		ex_unacted > 0.0 and int(r_unacted.get("orb_extra_elem", 0)) == 9 and rec_yl_ok and is_equal_approx(ex_acted, 0.0),
		[ex_unacted, r_unacted.get("orb_extra_elem", 0), rec_yl_ok, r_unacted.get("record_hp", 0.0), r_unacted.hp, ex_acted])
	_end_battle(lg7)

	# 2.8 雷鸣：造成雷电伤害或打出暴击时，敌方全体命中率降 12%（首领 6%），持续 2 回合
	_set_orbs(s, a, "leiming3", [THUNDER5, AIM5], [MANA5])
	var lg8 := _new_battle(s, [{"id": 1, "boss": false}, {"id": 1, "boss": true}])
	var e8_mob: XEnemy = lg8.enemies[0]
	var e8_boss: XEnemy = lg8.enemies[1]
	var hit_m0 := XTianqiOrbSets.item_hit(lg8, e8_mob, phys_sk, a, 1.0)
	var hit_b0 := XTianqiOrbSets.item_hit(lg8, e8_boss, phys_sk, a, 1.0)
	lg8.apply(a, thunder_sk, e8_mob)
	var hit_m1 := XTianqiOrbSets.item_hit(lg8, e8_mob, phys_sk, a, 1.0)
	var hit_b1 := XTianqiOrbSets.item_hit(lg8, e8_boss, phys_sk, a, 1.0)
	XTianqiOrbSets.end_turn(lg8)
	XTianqiOrbSets.end_turn(lg8)
	var hit_m2 := XTianqiOrbSets.item_hit(lg8, e8_mob, phys_sk, a, 1.0)
	_check("set7_leiming_aoe_hit_down_boss_half",
		is_equal_approx(hit_m0, 1.0) and is_equal_approx(hit_b0, 1.0)
		and is_equal_approx(hit_m1, 0.88) and is_equal_approx(hit_b1, 0.94)
		and is_equal_approx(hit_m2, 1.0),
		[hit_m0, hit_m1, hit_b1, hit_m2])
	_end_battle(lg8)

	# 2.9 曜岳：造成物理/大地/神圣伤害时，自身物防/魔防/异常抗性 +15%，持续 2 回合
	_set_orbs(s, a, "yaoyue3", [EARTH5, EDGE5, HOLY5], [])
	var lg9 := _new_battle(s, [{"id": 1}])
	var e9: XEnemy = lg9.enemies[0]
	var def0 := a.def
	var mdf0 := a.mdf
	var sr0 := XTianqiOrbSets.debuff_rate(a)
	var holy_sk := _make_skill(990008, "测神圣", 8, 2, 1, 500.0)
	lg9.apply(a, holy_sk, e9)
	var def1 := a.def
	var mdf1 := a.mdf
	var sr1 := XTianqiOrbSets.debuff_rate(a)
	XTianqiOrbSets.end_turn(lg9)
	XTianqiOrbSets.end_turn(lg9)
	var def2 := a.def
	var sr2 := XTianqiOrbSets.debuff_rate(a)
	_check("set8_yaoyue_def_mdf_resist",
		absf(def1 / def0 - 1.15) < 0.02 and absf(mdf1 / mdf0 - 1.15) < 0.02
		and is_equal_approx(sr0, 1.0) and is_equal_approx(sr1, 0.85)
		and is_equal_approx(def2, def0) and is_equal_approx(sr2, 1.0),
		[def0, def1, def2, mdf0, mdf1, sr0, sr1, sr2])
	_end_battle(lg9)

	# 2.10 夜行：每次行动后物闪/魔闪 +12%，持续至下次行动前；被控制跳过行动时不刷新
	_set_orbs(s, a, "yexing3", [DARK5, MIND5], [SPEED5])
	var lg10 := _new_battle(s, [{"id": 1}])
	var eva0 := a.eva
	var mev0 := a.mev
	XTianqiOrbSets.end_action(lg10, a, phys_sk, true, false)
	var eva1 := a.eva
	var mev1 := a.mev
	# 下次轮到行动但被控跳过：先清旧的，且不刷新
	XTianqiOrbSets.begin_turn_act(lg10, a)
	XTianqiOrbSets.end_action(lg10, a, null, true, true)
	var eva2 := a.eva
	var mev2 := a.mev
	_check("set9_yexing_evade_and_skip_no_refresh",
		absf((eva1 - eva0) - 0.12) < 1e-4 and absf((mev1 - mev0) - 0.12) < 1e-4
		and is_equal_approx(eva2, eva0) and is_equal_approx(mev2, mev0),
		[eva0, eva1, eva2, mev0, mev1, mev2])
	_end_battle(lg10)

	# 被顶掉的套战内不生效（3件焚雷 + 2件坤岳 → 仅焚雷生效，坤岳开战不给盾）
	_set_orbs(s, a, "only_one", [FIRE5, THUNDER5, MIND5], [GUARD5, LIFE5])
	a.shield = 0.0
	var lg_one := _new_battle(s, [{"id": 1}])
	var sh_blocked := a.shield
	_end_battle(lg_one)
	_check("only_one_set_active_in_battle", is_equal_approx(sh_blocked, 0.0), sh_blocked)

	# damage_ledger 守卫零违规
	_check("damage_ledger_zero_violations", XTianqiLedger.violations.is_empty(), XTianqiLedger.violations)

	# ---- 3. UI 验收：宝珠坊套装图谱 + 说明卡 + 插槽页 ----
	_set_orbs(s, a, "ui_fenlei", [FIRE5, THUNDER5, MIND5], [GUARD5, LIFE5])
	var prev_skin := XSkinMenuTreePage.ENABLED
	XSkinMenuTreePage.ENABLED = false
	var shop := XOrbShop.new()
	add_child(shop)
	await _frames(2)
	var ok_sets := _pick_shop(shop, "共鸣图谱与当前配装")
	await _frames(2)
	var list_txt := "\n".join(shop.log[-1].info).replace("\n", "") if ok_sets else ""
	var cfg_tq := XOrbs.config()
	var s0_tq: Dictionary = cfg_tq.sets[0]
	var s0_name := str(s0_tq.name)
	var t5_name := XTianqiOrbSets.tier_name(5)
	var s0_label := s0_name + "：" + "／".join(s0_tq.families.map(func(f): return str(cfg_tq.families[int(f)].name)))
	var ok_fl := _pick_shop(shop, s0_label)
	await _frames(2)
	var fl_detail := "\n".join(shop.log[-1].info).replace("\n", "") if ok_fl else ""
	var ok_fl_party := _pick_shop(shop, "查看当前队伍此共鸣")
	await _frames(2)
	var fl_party := "\n".join(shop.log[-1].info).replace("\n", "") if ok_fl_party else ""
	shop.queue_free()
	await _frames(2)
	XSkinMenuTreePage.ENABLED = prev_skin
	_check("ui_orb_shop_10sets_and_party",
		ok_sets and ok_fl and ok_fl_party
		and list_txt.contains("每人限生效 1 组共鸣（件数＞品阶＞图谱顺序）")
		and fl_detail.contains("两件：火焰、雷电伤害附带另一系伤害 3/5/6/8/10%") and fl_detail.contains("三件：追加伤害提升至 6/8/10/12/15%")
		and fl_party.contains("3 件 %s（当前生效：" % t5_name),
		[list_txt, fl_detail, fl_party])

	# 说明卡 & 插槽页显示当前生效共鸣
	var prev_scene_actor = XHelpCard.scene_actor
	XHelpCard.scene_actor = a
	var w_eq: Dictionary = a.equips[a.equip_slots().find(1)]
	var card_txt := "\n".join(XHelpCard.content(w_eq).map(func(r): return str(r[0])))
	var sock_txt := "\n".join(XGearDetail.socket_rows(w_eq, a).map(func(r): return str(r[0])))
	XHelpCard.scene_actor = prev_scene_actor
	_check("ui_help_card_and_socket_show_active_set",
		card_txt.contains("宝珠共鸣：%s（3 件·%s）" % [s0_name, t5_name]) and sock_txt.contains("当前宝珠共鸣：%s（3 件·%s）" % [s0_name, t5_name]),
		[card_txt.right(300), sock_txt.right(300)])

	# ---- 4. 回退开关 XTianqiOrbSets.ENABLED = false ----
	XTianqiOrbSets.ENABLED = false
	_check("rollback_switch_disables_all",
		not XTianqiOrbSets.on(s)
		and XTianqiOrbSets.active_of(a, s).is_empty()
		and XTianqiOrbSets.card_rows(w_eq, a).is_empty()
		and XTianqiOrbSets.socket_summary_rows(w_eq, a).is_empty())
	XTianqiOrbSets.ENABLED = true

	# ---- 5. 西游档零改动 ----
	var sx := XState.new_game(0, 1, [])
	XState._become_current(sx)
	var ax: XActor = sx.battle_members()[0]
	_set_orbs(sx, ax, "xy_fenlei", [FIRE5, THUNDER5, MIND5], [])
	var xy_g := XOrbs.general_set(ax.equips)
	var xy_w: Dictionary = ax.equips[ax.equip_slots().find(1)]
	_check("xiyou_save_zero_change",
		not XTianqi.active(sx)
		and not XTianqiOrbSets.on(sx)
		and XTianqiOrbSets.active_of(ax, sx).is_empty()
		and XTianqiOrbSets.card_rows(xy_w, ax).is_empty()
		and str(xy_g.get("name", "")) == "焚雷" and int(xy_g.get("general", 0)) == 50,
		[XTianqiOrbSets.on(sx), xy_g])

	# 恢复全部开关与清理
	XTianqiOrbSets.ENABLED = prev_enabled
	XOrbs.TIANQI_NO_SET_DMG = prev_no_set
	XTianqiOrbs.TABLE = prev_table
	XTianqiOrbs.clear_cache()
	XTianqiElements.DECK = prev_deck
	XTianqiLedger.GUARD = prev_guard
	for pl in XSound._players:
		if is_instance_valid(pl):
			pl.stop()
			pl.stream = null
	await get_tree().create_timer(0.1, true, false, true).timeout
	await _frames(2)

	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
