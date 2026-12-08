extends Node
## 【小A·T680·未经审查】天启篇符文之语招牌四批专项（T013 2L～2O：36 条逐条机制、次段管控、2O 免死每场 1 次与死期、全队去重、四批开关消融、西游档零改动）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const SWORD := 1200
const ARMOR := 852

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


func _find_weapon_for(a: XActor, s: XState) -> int:
	for r in XDB.table("Weapons"):
		if r is Dictionary and int(r.get("id", 0)) > 0 and str(r.get("name", "")) != "":
			var g := _make_gear("weapon", int(r.id), s, "t680_probe_w")
			if a.can_equip(g):
				return int(r.id)
	return SWORD


func _equip_rw(a: XActor, rid: int, s: XState, tag: String) -> void:
	var rec := XTianqiRunewords.recipe_by_id(rid)
	var is_w := str(rec.slot) == "weapon"
	var base_id := _find_weapon_for(a, s) if is_w else ARMOR
	var g := _make_gear(str(rec.slot), base_id, s, "t680_%s_%d" % [tag, rid])
	g["runewords"] = [rid]
	g["runewordName"] = str(rec.name)
	g["_rw_clean"] = true
	var sl := a.equip_slots().find(1 if is_w else 4)
	# 清空旧符文防多件冲突
	for i in a.equips.size():
		if a.equips[i] is Dictionary:
			a.equips[i] = null
	a.equips[sl] = g
	a.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
	a.refresh_passive()
	a.param_mark_dirty()


func _clear_rw(a: XActor) -> void:
	for i in a.equips.size():
		a.equips[i] = null
	a.zhenqi.erase(XTianqiRunewords.ZHENQI_SLOT_KEY)
	a.refresh_passive()
	a.param_mark_dirty()


func _new_state() -> XState:
	var s := Kit.new_game("jianxian")
	s.set_variable(20, 30)
	XState.current = s
	if s.battle_members().size() < 2:
		s.add_party_member(2)
	for m in s.battle_members():
		m.change_level(60)
		m.recover_all()
		_clear_rw(m)
	return s


func _make_battle(s: XState, seed_hex := "000000000000002a", boss := false) -> XBattleLogic:
	XState.current = s
	var logic := XBattleLogic.new()
	logic.setup(2, s, XBattleRandom.create(seed_hex))
	if boss and not logic.enemies.is_empty():
		var e0: XEnemy = logic.enemies[0]
		e0.set_meta("is_boss_test", true)
	return logic


func _make_boss_enemy(eid := 1, lv := 60) -> XEnemy:
	# 找一个真实的 Boss 敌人记录（is_boss_enemy 认 note/bossHp/guardian）
	var boss_id := eid
	for rec in XDB.table("Enemies"):
		if rec is Dictionary and int(rec.get("id", 0)) > 0:
			var e := XEnemy.new().setup(int(rec.id), lv, 1000000.0)
			if XTianqiElements.is_boss_enemy(e):
				boss_id = int(rec.id)
				break
	var be := XEnemy.new().setup(boss_id, lv, 1000000.0)
	for pid in [2, 3, 4, 5, 6]:
		be.add_param(pid, 1000)
	be.recover_all()
	return be


func _make_regular_enemy(lv := 60) -> XEnemy:
	for rec in XDB.table("Enemies"):
		if rec is Dictionary and int(rec.get("id", 0)) > 0:
			var e := XEnemy.new().setup(int(rec.id), lv, 1000000.0)
			if not XTianqiElements.is_boss_enemy(e) and e.agi > 10.0 and e.def > 10.0:
				e.add_param(0, 5000000)
				for pid in [2, 3, 4, 5, 6]:
					e.add_param(pid, 1000)
				e.recover_all()
				return e
	var fe := XEnemy.new().setup(1, lv, 1000000.0)
	fe.add_param(0, 5000000)
	for pid in [2, 3, 4, 5, 6]:
		fe.add_param(pid, 1000)
	fe.recover_all()
	return fe


func _setup_custom_battle(s: XState, custom_enemies: Array, seed_hex := "000000000000002a") -> XBattleLogic:
	XState.current = s
	var logic := XBattleLogic.new()
	logic.setup(2, s, XBattleRandom.create(seed_hex))
	logic.enemies = custom_enemies
	for e in custom_enemies:
		e.param_cache_begin()
	XTianqiElements.start(logic)
	var logs := XTianqiRunewordSigs.start(logic)
	logic.turn_start_logs.append_array(logs)
	return logic


func _run() -> void:
	XMessageBox.auto = true
	seed(20261205)
	var s_en := XTianqiRunewordSigs.ENABLED
	var s_2l := XTianqiRunewordSigs.BATCH_2L
	var s_2m := XTianqiRunewordSigs.BATCH_2M
	var s_2n := XTianqiRunewordSigs.BATCH_2N
	var s_2o := XTianqiRunewordSigs.BATCH_2O
	XTianqiRunewords.ENABLED = true
	XTianqiRunewords.STANDALONE = true
	XTianqiRunewordSigs.ENABLED = true
	XTianqiRunewordSigs.BATCH_2L = true
	XTianqiRunewordSigs.BATCH_2M = true
	XTianqiRunewordSigs.BATCH_2N = true
	XTianqiRunewordSigs.BATCH_2O = true
	XTianqiLedger.violations.clear()

	# ---- 0. 36 条签名全覆盖校验 ----
	var all_recs := XTianqiRunewords.all_recipes()
	var b_cnt := {"2L": 0, "2M": 0, "2N": 0, "2O": 0}
	var missing := []
	for rec in all_recs:
		var sig := str(rec.get("signature", ""))
		var b := XTianqiRunewordSigs.batch_of(sig)
		if b_cnt.has(b):
			b_cnt[b] = int(b_cnt[b]) + 1
		else:
			missing.append(sig)
	_check("all_36_signatures_mapped", all_recs.size() == 36 and missing.is_empty() and b_cnt["2L"] == 10 and b_cnt["2M"] == 11 and b_cnt["2N"] == 7 and b_cnt["2O"] == 8, [b_cnt, missing])

	# ---- 1. 2L 开战状态与光环类（10 条） ----
	# 1.1 曜日 (44 sunrise)：第 1 回合普攻必中必暴，第 2 回合关闭
	var s := _new_state()
	var a0: XActor = s.battle_members()[0]
	var a1: XActor = s.battle_members()[1]
	_equip_rw(a0, 44, s, "sun")
	var e_reg := _make_regular_enemy()
	var lg := _setup_custom_battle(s, [e_reg])
	lg.turn = 1
	var atk_sk := a0.attack_skill()
	var sk101 := XDB.rec("Skills", 101)
	var hit_t1 := lg.item_hit(a0, atk_sk, e_reg)
	var eva_t1 := lg.item_eva(a0, atk_sk, e_reg)
	var cri_t1 := lg.item_cri(a0, atk_sk, e_reg)
	lg.turn = 2
	var cri_t2 := lg.item_cri(a0, atk_sk, e_reg)
	lg.turn = 1
	var cri_sk := lg.item_cri(a0, sk101, e_reg)
	_check("2L_sunrise_turn1_basic_sure_crit", absf(hit_t1 - 1.0) < 1e-6 and absf(eva_t1) < 1e-6 and absf(cri_t1 - 1.0) < 1e-6 and cri_t2 < 0.99 and cri_sk < 0.99, [hit_t1, eva_t1, cri_t1, cri_t2, cri_sk, a0.attack_skill_id(), XTianqiRunewords.active_of(a0), XTianqiRunewordSigs.debug_state(lg).get("actor_sig", {}).size()])
	lg.end_battle(0)

	# 1.2 束缚 (16 bind_foot)：开战随机 1 敌敏捷 -15%（首领 -7.5%）
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 16, s, "bf")
	var e_bf := _make_regular_enemy()
	var agi_raw := e_bf.agi
	lg = _setup_custom_battle(s, [e_bf])
	var agi_bf := e_bf.agi
	lg.end_battle(0)
	var e_boss := _make_boss_enemy()
	var boss_agi_raw := e_boss.agi
	lg = _setup_custom_battle(s, [e_boss])
	var boss_agi_bf := e_boss.agi
	lg.end_battle(0)
	_check("2L_bind_foot_agi_and_boss_half", absf(agi_bf / maxf(1.0, agi_raw) - 0.85) < 0.02 and absf(boss_agi_bf / maxf(1.0, boss_agi_raw) - 0.925) < 0.02, [agi_raw, agi_bf, boss_agi_raw, boss_agi_bf])

	# 1.3 铜墙铁壁 (21 first_hit)：每场首次受击减半，第 2 次不减半
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 21, s, "fh")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	var fh1 := XTianqiRunewordSigs.hp_damage(lg, lg.enemies[0], a0, 1000.0)
	var fh2 := XTianqiRunewordSigs.hp_damage(lg, lg.enemies[0], a0, 1000.0)
	lg.end_battle(0)
	_check("2L_first_hit_once_per_battle", absf(fh1 - 500.0) < 1e-6 and absf(fh2 - 1000.0) < 1e-6, [fh1, fh2])

	# 1.4 强能 (27 full_tp)：开战 TP +30
	s = _new_state()
	a0 = s.battle_members()[0]
	_clear_rw(a0)
	var lg_tp0 := XBattleLogic.new()
	lg_tp0.setup(2, s, XBattleRandom.create("000000000000002a"))
	var tp0 := a0.tp
	lg_tp0.end_battle(0)
	_equip_rw(a0, 27, s, "tp")
	var lg_tp1 := XBattleLogic.new()
	lg_tp1.setup(2, s, XBattleRandom.create("000000000000002a"))
	var tp1 := a0.tp
	lg_tp1.end_battle(0)
	_check("2L_full_tp_plus_30", absf(tp1 - minf(a0.max_tp(), tp0 + 30.0)) < 1e-6, [tp0, tp1])

	# 1.5 洞悉破绽 (134 expose)：优先标首领，全队暴击 +10%，3 回合到期，全队同名不叠
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 134, s, "exp0")
	_equip_rw(a1, 134, s, "exp1")
	var e_r1 := _make_regular_enemy()
	var e_b1 := _make_boss_enemy()
	lg = _setup_custom_battle(s, [e_r1, e_b1])
	var exp_tgt = XTianqiRunewordSigs.debug_state(lg).get("expose_target")
	var c_exp_boss := XTianqiRunewordSigs.cri_bonus(lg, a1, e_b1)
	var c_exp_reg := XTianqiRunewordSigs.cri_bonus(lg, a1, e_r1)
	for _i in 3:
		XTianqiRunewordSigs.end_turn(lg)
	var c_exp_after := XTianqiRunewordSigs.cri_bonus(lg, a1, e_b1)
	lg.end_battle(0)
	_check("2L_expose_boss_priority_3t_dedup", is_same(exp_tgt, e_b1) and absf(c_exp_boss - 0.10) < 1e-6 and absf(c_exp_reg) < 1e-6 and absf(c_exp_after) < 1e-6, [c_exp_boss, c_exp_reg, c_exp_after])

	# 1.6 守护之魂 (32 guard_soul)：开战全队承伤 -8%，2 回合到期，同名不叠
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 32, s, "gs0")
	_equip_rw(a1, 32, s, "gs1")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	var gs1 := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	var gs_true := XTianqiRunewordSigs.taken_mult(a1, "true", {"tianqi_logic": lg})
	XTianqiRunewordSigs.end_turn(lg)
	var gs2 := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	XTianqiRunewordSigs.end_turn(lg)
	var gs3 := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2L_guard_soul_2t_dedup", absf(gs1 - 0.92) < 1e-6 and absf(gs_true - 1.0) < 1e-6 and absf(gs2 - 0.92) < 1e-6 and absf(gs3 - 1.0) < 1e-6, [gs1, gs_true, gs2, gs3])

	# 1.7 石心 (26 stone_heart)：第 1 回合承伤 -60%、出伤 -50%，第 2 回合恢复
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 26, s, "sh")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	lg.turn = 1
	var sh_in1 := XTianqiRunewordSigs.taken_mult(a0, "normal", {"tianqi_logic": lg})
	var sh_out1 := XTianqiRunewordSigs.out_mult(a0, sk101, {"tianqi_logic": lg})
	lg.turn = 2
	var sh_in2 := XTianqiRunewordSigs.taken_mult(a0, "normal", {"tianqi_logic": lg})
	var sh_out2 := XTianqiRunewordSigs.out_mult(a0, sk101, {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2L_stone_heart_turn1_tradeoff", absf(sh_in1 - 0.40) < 1e-6 and absf(sh_out1 - 0.50) < 1e-6 and absf(sh_in2 - 1.0) < 1e-6 and absf(sh_out2 - 1.0) < 1e-6, [sh_in1, sh_out1, sh_in2, sh_out2])

	# 1.8 施咒者 (62 opening_hex)：敌全体八项 -5%（首领 -2.5%），hp <= mhp，同名不叠
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 62, s, "hx0")
	_equip_rw(a1, 62, s, "hx1")
	var e_hx := _make_regular_enemy()
	var e_hxb := _make_boss_enemy()
	var atk_hx0 := e_hx.atk
	var atk_hxb0 := e_hxb.atk
	lg = _setup_custom_battle(s, [e_hx, e_hxb])
	var atk_hx1 := e_hx.atk
	var atk_hxb1 := e_hxb.atk
	var hp_clamped := e_hx.hp <= e_hx.mhp and e_hxb.hp <= e_hxb.mhp
	lg.end_battle(0)
	_check("2L_opening_hex_all_params_dedup", absf(atk_hx1 / maxf(1.0, atk_hx0) - 0.95) < 0.02 and absf(atk_hxb1 / maxf(1.0, atk_hxb0) - 0.975) < 0.02 and hp_clamped, [atk_hx0, atk_hx1, atk_hxb0, atk_hxb1, hp_clamped])

	# 1.9 战争呐喊 (140 warcry)：开战全队暴击 +8%，同名不叠
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 140, s, "wc0")
	_equip_rw(a1, 140, s, "wc1")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	var wc_b := XTianqiRunewordSigs.cri_bonus(lg, a1, lg.enemies[0])
	lg.end_battle(0)
	_check("2L_warcry_8pct_dedup", absf(wc_b - 0.08) < 1e-6, wc_b)

	# 1.10 庇护者 (187 sanctuary)：存活时全队承伤 -5%（不叠），倒下失效，复活恢复
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 187, s, "sc0")
	_equip_rw(a1, 187, s, "sc1")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	var sc_alive := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	a0.add_state(1)
	a0.hp = 0.0
	var sc_one_alive := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	a1.add_state(1)
	a1.hp = 0.0
	var sc_all_dead := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	a0.remove_state(1)
	a0.hp = 100.0
	var sc_revived := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2L_sanctuary_aura_alive_only", absf(sc_alive - 0.95) < 1e-6 and absf(sc_one_alive - 0.95) < 1e-6 and absf(sc_all_dead - 1.0) < 1e-6 and absf(sc_revived - 0.95) < 1e-6, [sc_alive, sc_one_alive, sc_all_dead, sc_revived])

	# ---- 2. 2M 命中／治疗／护盾／大招类（11 条） ----
	# 2.1 泥泞 (33 mire)：全体技命中敌敏捷 -8%，2 回合到期
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 33, s, "mire")
	var e_m := _make_regular_enemy()
	var agi_m0 := e_m.agi
	lg = _setup_custom_battle(s, [e_m])
	var aoe_sk := XDB.rec("Skills", 160)
	XTianqiRunewordSigs.begin_action(lg, a0, aoe_sk)
	XTianqiRunewordSigs.after_apply(lg, a0, aoe_sk, e_m, {"missed": false, "evaded": false, "hp": 100.0, "record_hp": 100.0, "added": []})
	var agi_m1 := e_m.agi
	XTianqiRunewordSigs.end_turn(lg)
	XTianqiRunewordSigs.end_turn(lg)
	var agi_m2 := e_m.agi
	lg.end_battle(0)
	_check("2M_mire_aoe_slow_2t", absf(agi_m1 / maxf(1.0, agi_m0) - 0.92) < 0.02 and absf(agi_m2 - agi_m0) < 1.0, [agi_m0, agi_m1, agi_m2])

	# 2.2 喜悦之舞 (151 dance_mp)：每回合首次给队友治疗回 3% MP，同回合第 2 次不回
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 151, s, "dmp")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	lg.turn = 1
	a0.mp = 0.0
	var heal_sk := {"id": 999911, "stypeId": 1, "scope": 7, "damage": {"type": 3}}
	XTianqiRunewordSigs.after_apply(lg, a0, heal_sk, a1, {"missed": false, "evaded": false, "hp": -500.0, "added": []})
	var mp_1 := a0.mp
	XTianqiRunewordSigs.after_apply(lg, a0, heal_sk, a1, {"missed": false, "evaded": false, "hp": -500.0, "added": []})
	var mp_2 := a0.mp
	lg.turn = 2
	XTianqiRunewordSigs.after_apply(lg, a0, heal_sk, a1, {"missed": false, "evaded": false, "hp": -500.0, "added": []})
	var mp_3 := a0.mp
	lg.end_battle(0)
	var expect_mp := floorf(a0.mmp * 0.03)
	_check("2M_dance_mp_once_per_turn", absf(mp_1 - expect_mp) < 1e-6 and absf(mp_2 - mp_1) < 1e-6 and absf(mp_3 - expect_mp * 2.0) < 1e-6, [expect_mp, mp_1, mp_2, mp_3])

	# 2.3 十字军 (83 oath)：造成伤害 33% 较高攻 +10% 3 回合，每行动限判 1 次
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 83, s, "oath")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	var base_hi := maxf(a0.atk, a0.mat)
	var triggered_oath := false
	for tries in 30:
		XTianqiRunewordSigs.begin_action(lg, a0, sk101)
		XTianqiRunewordSigs.after_apply(lg, a0, sk101, lg.enemies[0], {"missed": false, "evaded": false, "hp": 100.0, "record_hp": 100.0, "added": []})
		# 同行动再打 5 段不重掷
		for _seg in 5:
			XTianqiRunewordSigs.after_apply(lg, a0, sk101, lg.enemies[0], {"missed": false, "evaded": false, "hp": 100.0, "record_hp": 100.0, "added": []})
		if maxf(a0.atk, a0.mat) > base_hi * 1.05:
			triggered_oath = true
			break
	var oath_ratio := maxf(a0.atk, a0.mat) / maxf(1.0, base_hi)
	lg.end_battle(0)
	_check("2M_oath_higher_atk_10pct", triggered_oath and absf(oath_ratio - 1.10) < 0.02, [base_hi, oath_ratio])

	# 2.4 破碎 (65 sunder)：每行动限叠 1 层（上限 5 层，物防 -10%）
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 65, s, "sun")
	var e_su := _make_regular_enemy()
	var def_su0 := e_su.def
	lg = _setup_custom_battle(s, [e_su])
	XTianqiRunewordSigs.begin_action(lg, a0, sk101)
	for _seg in 4:  # 同行动 4 段只能叠 1 层
		XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_su, {"missed": false, "evaded": false, "hp": 100.0, "record_hp": 100.0, "added": []})
	var stacks_act1 := int((XTianqiRunewordSigs.debug_state(lg).sunder.get(e_su, {}) as Dictionary).get("stacks", 0))
	for _act in 6:  # 再打 6 行动封顶 5 层
		XTianqiRunewordSigs.begin_action(lg, a0, sk101)
		XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_su, {"missed": false, "evaded": false, "hp": 100.0, "record_hp": 100.0, "added": []})
	var stacks_cap := int((XTianqiRunewordSigs.debug_state(lg).sunder.get(e_su, {}) as Dictionary).get("stacks", 0))
	var def_su5 := e_su.def
	lg.end_battle(0)
	_check("2M_sunder_per_action_cap5", stacks_act1 == 1 and stacks_cap == 5 and absf(def_su5 / maxf(1.0, def_su0) - 0.90) < 0.02, [stacks_act1, stacks_cap, def_su0, def_su5])

	# 2.5 致残之毒 (54 cripple)：自己挂的中毒(4)降目标暴击 -10%、敏捷 -5%，解除即恢复
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 54, s, "crip")
	var e_cr := _make_regular_enemy()
	var agi_cr0 := e_cr.agi
	lg = _setup_custom_battle(s, [e_cr])
	e_cr.add_state(4)
	XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_cr, {"missed": false, "evaded": false, "hp": 100.0, "added": [4]})
	var cr_pen := XTianqiRunewordSigs.cri_bonus(lg, e_cr, a0)
	var agi_cr1 := e_cr.agi
	e_cr.remove_state(4)
	XTianqiRunewordSigs.end_turn(lg)
	var cr_pen_after := XTianqiRunewordSigs.cri_bonus(lg, e_cr, a0)
	var agi_cr2 := e_cr.agi
	lg.end_battle(0)
	_check("2M_cripple_dot_debuff", absf(cr_pen - (-0.10)) < 1e-6 and absf(agi_cr1 / maxf(1.0, agi_cr0) - 0.95) < 0.02 and absf(cr_pen_after) < 1e-6 and absf(agi_cr2 - agi_cr0) < 1.0, [cr_pen, agi_cr0, agi_cr1, cr_pen_after, agi_cr2])

	# 2.6 修罗斩 (125 siphon)：20% 吸取目标 5% 双攻 3 回合（不叠）
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 125, s, "siph")
	var e_si := _make_regular_enemy()
	lg = _setup_custom_battle(s, [e_si])
	var e_atk0 := e_si.atk
	var a_atk0 := a0.atk
	var siph_ok := false
	for _t in 40:
		XTianqiRunewordSigs.begin_action(lg, a0, sk101)
		XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_si, {"missed": false, "evaded": false, "hp": 100.0, "added": []})
		if e_si.atk < e_atk0 * 0.98 and a0.atk > a_atk0 * 1.02:
			siph_ok = true
			break
	var er_s := e_si.atk / maxf(1.0, e_atk0)
	var ar_s := a0.atk / maxf(1.0, a_atk0)
	lg.end_battle(0)
	_check("2M_siphon_5pct_both_sides", siph_ok and absf(er_s - 0.95) < 0.02 and absf(ar_s - 1.05) < 0.02, [er_s, ar_s])

	# 2.7 天使庇护 (128 aegis)：治疗给 1 层庇护，下次受击 -30% 并消耗（第 2 段不减）
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 128, s, "aeg")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	XTianqiRunewordSigs.after_apply(lg, a0, heal_sk, a1, {"missed": false, "evaded": false, "hp": -300.0, "added": []})
	var aeg1 := XTianqiRunewordSigs.hp_damage(lg, lg.enemies[0], a1, 1000.0)
	var aeg2 := XTianqiRunewordSigs.hp_damage(lg, lg.enemies[0], a1, 1000.0)
	lg.end_battle(0)
	_check("2M_aegis_single_hit_30pct", absf(aeg1 - 700.0) < 1e-6 and absf(aeg2 - 1000.0) < 1e-6, [aeg1, aeg2])

	# 2.8 坚不可摧 (73 shield_hold)：自己给的护盾被打破时目标本回合承伤 -20%，下回合恢复
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 73, s, "shh")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	lg.turn = 1
	a1.add_shield(500.0)
	XTianqiRunewordSigs.on_shield_granted(a0, a1)
	var tm_before := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	# 真走 execute_hp_damage 击破护盾
	lg._action_resources = lg._new_lifecycle_resources()
	lg.execute_hp_damage(lg.enemies[0], a1, 1000.0, false)
	var tm_broken := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	XTianqiRunewordSigs.end_turn(lg)
	var tm_next := XTianqiRunewordSigs.taken_mult(a1, "normal", {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2M_shield_hold_break_20pct", absf(tm_before - 1.0) < 1e-6 and absf(tm_broken - 0.80) < 1e-6 and absf(tm_next - 1.0) < 1e-6, [tm_before, tm_broken, tm_next])

	# 2.9 冻血 (119 frost_blood)：每行动限 1 层，满 5 层普通敌冰封 1 回合且每目标每场限 1 次；首领不冰封改敏捷 -20% 2 回合
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 119, s, "fb")
	var e_fr := _make_regular_enemy()
	var e_fboss := _make_boss_enemy()
	var boss_agi_fb0 := e_fboss.agi
	lg = _setup_custom_battle(s, [e_fr, e_fboss])
	for _k in 5:
		XTianqiRunewordSigs.begin_action(lg, a0, sk101)
		XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_fr, {"missed": false, "evaded": false, "hp": 100.0, "added": []})
		XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_fboss, {"missed": false, "evaded": false, "hp": 100.0, "added": []})
	var fr_stunned_1 := not lg.can_move(e_fr)
	var boss_still_moves := lg.can_move(e_fboss)
	var boss_slow_ratio := e_fboss.agi / maxf(1.0, boss_agi_fb0)
	XTianqiRunewordSigs.end_turn(lg)
	var fr_unfrozen := lg.can_move(e_fr)
	# 再打 6 次不能二次冰封同一个目标（每目标每场 1 次）
	for _k in 6:
		XTianqiRunewordSigs.begin_action(lg, a0, sk101)
		XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_fr, {"missed": false, "evaded": false, "hp": 100.0, "added": []})
	var fr_no_second := lg.can_move(e_fr)
	lg.end_battle(0)
	_check("2M_frost_blood_freeze_once_and_boss_slow", fr_stunned_1 and fr_unfrozen and fr_no_second and boss_still_moves and absf(boss_slow_ratio - 0.80) < 0.02, [fr_stunned_1, fr_unfrozen, fr_no_second, boss_still_moves, boss_slow_ratio])

	# 2.10 卓越 (100 afterglow)：大招后 3 回合全伤池 +10%
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 100, s, "ag")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	lg.turn = 1
	var ult_sk := XDB.rec("Skills", 3632)
	var ag0 := XTianqiRunewordSigs.normal_add(a0, lg.enemies[0], sk101, {"tianqi_logic": lg})
	XTianqiRunewordSigs.end_action(lg, a0, ult_sk)
	XTianqiRunewordSigs.end_turn(lg)  # 第 1 回合末不扣刚挂的 3 回合
	var ag_t2 := XTianqiRunewordSigs.normal_add(a0, lg.enemies[0], sk101, {"tianqi_logic": lg})
	XTianqiRunewordSigs.end_turn(lg)
	XTianqiRunewordSigs.end_turn(lg)
	var ag_t4 := XTianqiRunewordSigs.normal_add(a0, lg.enemies[0], sk101, {"tianqi_logic": lg})
	XTianqiRunewordSigs.end_turn(lg)
	var ag_t5 := XTianqiRunewordSigs.normal_add(a0, lg.enemies[0], sk101, {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2M_afterglow_ult_3t", absf(ag0) < 1e-6 and absf(ag_t2 - 0.10) < 1e-6 and absf(ag_t4 - 0.10) < 1e-6 and absf(ag_t5) < 1e-6, [ag0, ag_t2, ag_t4, ag_t5])

	# 2.11 治疗之神 (169 divine_heal)：治疗给目标伤害 +8%（全伤池），3 回合到期
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 169, s, "dh")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	XTianqiRunewordSigs.after_apply(lg, a0, heal_sk, a1, {"missed": false, "evaded": false, "hp": -500.0, "added": []})
	var dh1 := XTianqiRunewordSigs.normal_add(a1, lg.enemies[0], sk101, {"tianqi_logic": lg})
	for _i in 3:
		XTianqiRunewordSigs.end_turn(lg)
	var dh_end := XTianqiRunewordSigs.normal_add(a1, lg.enemies[0], sk101, {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2M_divine_heal_8pct_3t", absf(dh1 - 0.08) < 1e-6 and absf(dh_end) < 1e-6, [dh1, dh_end])

	# ---- 3. 2N 规则类（7 条） ----
	# 3.1 鹰眼 (17 true_sight)：无视目标闪避，目标带闪避增益时全伤池 +10%
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 17, s, "ts")
	var e_ev := _make_regular_enemy()
	lg = _setup_custom_battle(s, [e_ev])
	var ts_ign := XTianqiRunewordSigs.ignore_evade(lg, a0) and absf(lg.item_eva(a0, sk101, e_ev)) < 1e-6
	var ts_add0 := XTianqiRunewordSigs.normal_add(a0, e_ev, sk101, {"tianqi_logic": lg})
	# 找一个带正闪避特性（code 22 dataId 1/4 value > 0）的状态
	var eva_sid := 0
	for st_r in XDB.table("States"):
		if st_r is Dictionary and int(st_r.get("id", 0)) > 1:
			for tr in st_r.get("traits", []):
				if tr is Dictionary and int(tr.get("code", 0)) == 22 and int(tr.get("dataId", 0)) in [1, 4] and float(tr.get("value", 0.0)) > 0.0:
					eva_sid = int(st_r.id)
					break
		if eva_sid > 0:
			break
	if eva_sid > 0:
		e_ev.add_state(eva_sid)
	var ts_add1 := XTianqiRunewordSigs.normal_add(a0, e_ev, sk101, {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2N_true_sight_no_evade_and_bonus", ts_ign and eva_sid > 0 and absf(ts_add0) < 1e-6 and absf(ts_add1 - 0.10) < 1e-6, [ts_ign, eva_sid, ts_add0, ts_add1])

	# 3.2 警觉 (79 no_ambush)：偷袭率 0，首领战第 1 回合全队行动提前且不多动
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 79, s, "na")
	var e_fast_boss := _make_boss_enemy()
	e_fast_boss.add_param(6, 99999)  # 让首领速度远超我方
	var pre_rates := XPreempt.rates(s, [e_fast_boss], 10.0, 99999.0)
	lg = _setup_custom_battle(s, [e_fast_boss])
	lg.turn = 1
	lg.current_order = [e_fast_boss, a0, a1]
	var ord_sz0 := lg.current_order.size()
	XTianqiRunewordSigs.start_turn(lg)
	var party_first := lg.current_order.size() == ord_sz0 and lg.current_order[0] is XActor and lg.current_order[1] is XActor and is_same(lg.current_order[2], e_fast_boss)
	lg.end_battle(0)
	_check("2N_no_ambush_and_boss_t1_order", absf(float(pre_rates.sur)) < 1e-6 and party_first, [pre_rates, party_first])

	# 3.3 镇定 (81 calm_mind)：免疫愤怒 7／混乱 8／魅惑 9；其他控制持续 -1（最低 1）
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 81, s, "cm")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	a0.add_state(7)
	a0.add_state(8)
	a0.add_state(9)
	var cm_immune := not a0.state_ids.has(7) and not a0.state_ids.has(8) and not a0.state_ids.has(9)
	# 睡眠 10（3~5 回合）：对照无镇定 vs 有镇定（用固定随机种子验证减 1 回合且 >=1）
	var rng_a := XRandomStream.create("0000000000000099", "t")
	var rng_b := XRandomStream.create("0000000000000099", "t")
	a1.add_state(10, rng_a)
	a0.add_state(10, rng_b)
	var slp_norm := int(a1.state_turns.get(10, 0))
	var slp_cm := int(a0.state_turns.get(10, 0))
	a0.add_state(29)  # 1 回合眩晕最低留 1
	var stun_cm := int(a0.state_turns.get(29, 0))
	lg.end_battle(0)
	_check("2N_calm_mind_immune_and_shorten", cm_immune and slp_norm >= 3 and slp_cm == slp_norm - 1 and stun_cm == 1, [cm_immune, slp_norm, slp_cm, stun_cm])

	# 3.4 无色无相 (160 formless)：仅敌方单体 scope==1 权重 ×0.1，随机 scope==3 不变
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 160, s, "fl")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	var w_single := XTianqiRunewordSigs.target_weight_mult(lg, lg.enemies[0], a0, {"scope": 1})
	var w_rand := XTianqiRunewordSigs.target_weight_mult(lg, lg.enemies[0], a0, {"scope": 3})
	var w_aoe := XTianqiRunewordSigs.target_weight_mult(lg, lg.enemies[0], a0, {"scope": 2})
	lg.end_battle(0)
	_check("2N_formless_single_only_10pct", absf(w_single - 0.1) < 1e-6 and absf(w_rand - 1.0) < 1e-6 and absf(w_aoe - 1.0) < 1e-6, [w_single, w_rand, w_aoe])

	# 3.5 捆仙绳 (162 grant_rope)：战斗技能列表有捆仙绳（纯机制无伤害）、普通敌束缚 1 回合、每场严格 1 次
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 162, s, "rope")
	var e_rp := _make_regular_enemy()
	lg = _setup_custom_battle(s, [e_rp])
	var bsks := lg.battle_skills(a0).filter(func(sk): return XTianqiRunewordSigs.is_rope_skill(sk))
	var rope_sk: Dictionary = bsks[0] if not bsks.is_empty() else {}
	var can_before := not rope_sk.is_empty() and lg.can_use(a0, rope_sk)
	var hp_rp0 := e_rp.hp
	if can_before:
		lg.execute(a0, rope_sk, e_rp)
	var rp_stunned := not lg.can_move(e_rp)
	var rp_no_dmg := absf(e_rp.hp - hp_rp0) < 1e-6
	var can_after := lg.can_use(a0, rope_sk)
	XTianqiRunewordSigs.end_turn(lg)
	var rp_free := lg.can_move(e_rp)
	lg.end_battle(0)
	_check("2N_grant_rope_once_no_dmg_bind", can_before and rp_stunned and rp_no_dmg and not can_after and rp_free, [can_before, rp_stunned, rp_no_dmg, can_after, rp_free])

	# 3.6 祭礼 (163 ritual)：无视 10% 元素抗性（0.67 → 0.77），不穿免疫（0.0 → 0.0），不超 1.0
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 163, s, "rit")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	var r_res := XTianqiRunewordSigs.apply_ritual(a0, 0.67, "resist", {"tianqi_logic": lg})
	var r_imm := XTianqiRunewordSigs.apply_ritual(a0, 0.0, "immune", {"tianqi_logic": lg})
	var r_neu := XTianqiRunewordSigs.apply_ritual(a0, 1.0, "neutral", {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2N_ritual_pierce_10pct_not_immune", absf(r_res - 0.77) < 1e-6 and absf(r_imm) < 1e-6 and absf(r_neu - 1.0) < 1e-6, [r_res, r_imm, r_neu])

	# 3.7 机械之心 (195 wear_plate)：找一个默认不能穿板甲(atypeId=3)的角色＋板甲，装上后放行、卸下恢复
	s = _new_state()
	var plate_id := 0
	for rec in XDB.table("Armors"):
		if rec is Dictionary and int(rec.get("atypeId", 0)) == 3 and int(rec.get("etypeId", 0)) == 4 and str(rec.get("name", "")) != "":
			var req_a: Array = rec.get("equipment", {}).get("requirements", {}).get("actors", [])
			if req_a.is_empty():
				plate_id = int(rec.id)
				break
	var mage: XActor = null
	for aid in range(1, 200):
		var cand := s.actor(aid)
		if cand == null:
			continue
		cand.change_level(80)
		var test_plate := _make_gear("armor", plate_id, s, "t680_plate_probe")
		test_plate["meta"] = {}
		if not cand.can_equip(test_plate):
			mage = cand
			break
	var plate_gear := _make_gear("armor", plate_id, s, "t680_plate_real")
	plate_gear["meta"] = {}
	var can_no_rw := mage != null and mage.can_equip(plate_gear)
	if mage != null:
		# 机械之心挂在饰品/头盔位(etypeId=3)
		var helm_id := 0
		for rec in XDB.table("Armors"):
			if rec is Dictionary and int(rec.get("etypeId", 0)) == 3 and int(rec.get("atypeId", 0)) in [1, 5]:
				helm_id = int(rec.id)
				break
		var g_mech := _make_gear("armor", helm_id, s, "t680_mech")
		g_mech["runewords"] = [195]
		g_mech["runewordName"] = "机械之心"
		g_mech["_rw_clean"] = true
		var hsl := mage.equip_slots().find(3)
		mage.equips[hsl] = g_mech
		mage.refresh_passive()
	var can_with_rw := mage != null and mage.can_equip(plate_gear)
	if mage != null:
		_clear_rw(mage)
	var can_removed := mage != null and mage.can_equip(plate_gear)
	_check("2N_wear_plate_allows_off_class", mage != null and plate_id > 0 and not can_no_rw and can_with_rw and not can_removed, [plate_id, can_no_rw, can_with_rw, can_removed])

	# ---- 4. 2O 新逻辑类（8 条＋次段管控＋免死每场 1 次） ----
	# 4.1 致密 (3 bite)：连续同目标每行动 +3%（满 5 层 +15%），多段不爆叠，换目标清零
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 3, s, "bite")
	var e_b_a := _make_regular_enemy()
	var e_b_b := _make_regular_enemy()
	lg = _setup_custom_battle(s, [e_b_a, e_b_b])
	var bite0 := XTianqiRunewordSigs.normal_add(a0, e_b_a, sk101, {"tianqi_logic": lg})
	XTianqiRunewordSigs.begin_action(lg, a0, sk101)
	for _seg in 4:  # 同行动 4 段只能叠 1 层
		XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_b_a, {"missed": false, "evaded": false, "hp": 100.0, "added": []})
	XTianqiRunewordSigs.end_action(lg, a0, sk101)
	var bite1 := XTianqiRunewordSigs.normal_add(a0, e_b_a, sk101, {"tianqi_logic": lg})
	for _act in 6:
		XTianqiRunewordSigs.begin_action(lg, a0, sk101)
		XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_b_a, {"missed": false, "evaded": false, "hp": 100.0, "added": []})
		XTianqiRunewordSigs.end_action(lg, a0, sk101)
	var bite5 := XTianqiRunewordSigs.normal_add(a0, e_b_a, sk101, {"tianqi_logic": lg})
	# 换打 e_b_b 后对 e_b_a 清零，对 e_b_b 变 1 层 (+3%)
	XTianqiRunewordSigs.begin_action(lg, a0, sk101)
	XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_b_b, {"missed": false, "evaded": false, "hp": 100.0, "added": []})
	XTianqiRunewordSigs.end_action(lg, a0, sk101)
	var bite_a_reset := XTianqiRunewordSigs.normal_add(a0, e_b_a, sk101, {"tianqi_logic": lg})
	var bite_b_1 := XTianqiRunewordSigs.normal_add(a0, e_b_b, sk101, {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2O_bite_stack_cap5_and_reset", absf(bite0) < 1e-6 and absf(bite1 - 0.03) < 1e-6 and absf(bite5 - 0.15) < 1e-6 and absf(bite_a_reset) < 1e-6 and absf(bite_b_1 - 0.03) < 1e-6, [bite0, bite1, bite5, bite_a_reset, bite_b_1])

	# 4.2 入殓师 (13 burial)：打倒 1 敌时另一存活敌八项 -5%，兼测动作序列 immortal 延迟倒下
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 13, s, "bur")
	var e_dead := _make_regular_enemy()
	var e_other := _make_regular_enemy()
	var o_atk0 := e_other.atk
	lg = _setup_custom_battle(s, [e_dead, e_other])
	e_dead.immortal = true
	e_dead.hp = 0.0
	XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_dead, {"missed": false, "evaded": false, "hp": 1000.0, "added": []})
	# 序列中未真死前不提前触发
	var before_collapse := e_other.atk
	e_dead.immortal = false
	e_dead.add_state(1)
	XTianqiRunewordSigs.end_action(lg, a0, sk101)
	var after_collapse := e_other.atk
	lg.end_battle(0)
	_check("2O_burial_seq_kill_debuffs_other", absf(before_collapse - o_atk0) < 1.0 and absf(after_collapse / maxf(1.0, o_atk0) - 0.95) < 0.02, [o_atk0, before_collapse, after_collapse])

	# 4.3 怒击 (78 counter)：挨单体攻后 15% 单段必暴普攻反击；同行动多段限判 1 次、每回合限反 2 次、群体不触发
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 78, s, "cnt")
	var e_cnt := _make_regular_enemy()
	a0.add_param(0, 5000000)
	a0.recover_all()
	lg = _setup_custom_battle(s, [e_cnt])
	var single_foe_sk: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	single_foe_sk["scope"] = 1
	single_foe_sk["hitType"] = 0
	(single_foe_sk["damage"] as Dictionary)["variance"] = 0
	(single_foe_sk["damage"] as Dictionary)["critical"] = false
	var aoe_foe_sk: Dictionary = XDB.rec("Skills", 1).duplicate(true)
	aoe_foe_sk["scope"] = 2
	aoe_foe_sk["hitType"] = 0
	(aoe_foe_sk["damage"] as Dictionary)["variance"] = 0
	(aoe_foe_sk["damage"] as Dictionary)["critical"] = false
	# 群体技永不触发反击
	var aoe_cnts := 0
	for _i in 30:
		XTianqiRunewordSigs.begin_action(lg, e_cnt, aoe_foe_sk)
		var out_a := lg._invoke(e_cnt, aoe_foe_sk, a0)
		for row in out_a:
			if row is Dictionary and row.get("type") == "counter":
				aoe_cnts += 1
	# 单体技：同一回合跑 80 次独立行动，验证必暴且每回合反击次数封顶 2 次；同行动多段仅判 1 次
	XTianqiRunewordSigs.turn_begin(lg)
	var turn_cnts := 0
	var all_cnt_crit := true
	var multi_seg_ok := true
	for _i in 80:
		a0.hp = a0.mhp
		XTianqiRunewordSigs.begin_action(lg, e_cnt, single_foe_sk)
		var c_this_act := 0
		for _seg in 3:
			var out_s := lg._invoke(e_cnt, single_foe_sk, a0)
			for row in out_s:
				if row is Dictionary and row.get("type") == "counter":
					c_this_act += 1
					turn_cnts += 1
				if row is Dictionary and bool(row.get("counter", false)) and not bool(row.get("missed", false)) and not bool(row.get("evaded", false)):
					if not bool(row.get("critical", false)):
						all_cnt_crit = false
		if c_this_act > 1:
			multi_seg_ok = false
	lg.end_battle(0)
	_check("2O_counter_single_crit_cap2_per_turn", aoe_cnts == 0 and turn_cnts == XTianqiRunewordSigs.COUNTER_MAX_PER_TURN and all_cnt_crit and multi_seg_ok, [aoe_cnts, turn_cnts, all_cnt_crit, multi_seg_ok])

	# 4.4 扉页 (11 open_card)：开战翻牌日志，3 回合内弱点系 +10% 进全伤池，第 4 回合失效
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 11, s, "oc")
	var e_oc := _make_boss_enemy()
	lg = _setup_custom_battle(s, [e_oc])
	var has_oc_log := lg.turn_start_logs.any(func(x): return x is Dictionary and str(x.get("text", "")).contains("扉页"))
	var oc_wk := XTianqiRunewordSigs.open_card_add(a1, e_oc, "weak", 1.5, {"tianqi_logic": lg})
	var oc_neu := XTianqiRunewordSigs.open_card_add(a1, e_oc, "neutral", 1.0, {"tianqi_logic": lg})
	for _i in 3:
		XTianqiRunewordSigs.end_turn(lg)
	var oc_expired := XTianqiRunewordSigs.open_card_add(a1, e_oc, "weak", 1.5, {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2O_open_card_weak_10pct_3t", has_oc_log and absf(oc_wk - 0.10) < 1e-6 and absf(oc_neu) < 1e-6 and absf(oc_expired) < 1e-6, [has_oc_log, oc_wk, oc_neu, oc_expired])

	# 4.5 破晓 (15 draw_sword)：主动普攻改为敌方全体神圣 60%（1 段），反击不改全体
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 15, s, "ds")
	var e_ds1 := _make_regular_enemy()
	var e_ds2 := _make_regular_enemy()
	lg = _setup_custom_battle(s, [e_ds1, e_ds2])
	var proj := XTianqiRunewordSigs.project_skill(lg, a0, a0.attack_skill())
	var proj_ok := int(proj.get("scope", 0)) == 2 and int((proj.get("damage", {}) as Dictionary).get("elementId", 0)) == 8 and bool(proj.get("_rw_draw_sword", false))
	var cap_ok := XTianqiRunewordSigs.cap_repeats(a0, proj, 4) == 1
	var ds_scale := XTianqiRunewordSigs.out_mult(a0, proj, {"tianqi_logic": lg})
	XTianqiSkills.counter_depth = 1
	var proj_in_cnt := XTianqiRunewordSigs.project_skill(lg, a0, a0.attack_skill())
	XTianqiSkills.counter_depth = 0
	var cnt_no_aoe := not bool(proj_in_cnt.get("_rw_draw_sword", false)) and int(proj_in_cnt.get("scope", 0)) == int(a0.attack_skill().get("scope", 0))
	lg.end_battle(0)
	_check("2O_draw_sword_aoe_holy_60pct_1seg", proj_ok and cap_ok and absf(ds_scale - 0.60) < 1e-6 and cnt_no_aoe, [proj_ok, cap_ok, ds_scale, cnt_no_aoe])

	# 4.6 疾风骤雨 (177 chain_hit)：队友本回合打过同目标才 +10%（全伤池），下回合清零，零多动
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 177, s, "ch")
	var e_ch := _make_regular_enemy()
	lg = _setup_custom_battle(s, [e_ch])
	var ch0 := XTianqiRunewordSigs.normal_add(a0, e_ch, sk101, {"tianqi_logic": lg})
	XTianqiRunewordSigs.after_apply(lg, a0, sk101, e_ch, {"missed": false, "evaded": false, "hp": 100.0, "added": []})
	var ch_self := XTianqiRunewordSigs.normal_add(a0, e_ch, sk101, {"tianqi_logic": lg})  # 自己打过不算队友
	XTianqiRunewordSigs.after_apply(lg, a1, sk101, e_ch, {"missed": false, "evaded": false, "hp": 100.0, "added": []})
	var ch_ally := XTianqiRunewordSigs.normal_add(a0, e_ch, sk101, {"tianqi_logic": lg})
	XTianqiRunewordSigs.turn_begin(lg)
	var ch_next := XTianqiRunewordSigs.normal_add(a0, e_ch, sk101, {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2O_chain_hit_ally_only_10pct", absf(ch0) < 1e-6 and absf(ch_self) < 1e-6 and absf(ch_ally - 0.10) < 1e-6 and absf(ch_next) < 1e-6, [ch0, ch_self, ch_ally, ch_next])

	# 4.7 丹书铁券 (106 iron_oath)：【验收 3】全队每场严格 1 次（两人同戴也仅 1 次）、下回合开始 15% 血站起、对死期无效
	s = _new_state()
	a0 = s.battle_members()[0]
	a1 = s.battle_members()[1]
	_equip_rw(a0, 106, s, "io0")
	_equip_rw(a1, 106, s, "io1")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	XAlienBattle._logic_ref = weakref(lg)
	lg.turn = 1
	# 先测死期击杀：绝不登记、绝不复活
	XTianqiQiyinEffects.doom_kill = true
	a1.hp = 0.0
	a1.add_state(1)
	XTianqiQiyinEffects.doom_kill = false
	lg.turn = 2
	XTianqiRunewordSigs.turn_begin(lg)
	var doom_stayed_dead := a1.is_dead() and not bool(XTianqiRunewordSigs.debug_state(lg).get("iron_oath_used", false))
	# 手动救回 a1 后，第 2 回合正常阵亡 -> 第 3 回合开始以 15% 血站起
	a1.remove_state(1)
	a1.hp = a1.mhp
	a1.hp = 0.0
	a1.add_state(1)
	# 同回合还没到下回合不提前拉起
	var same_turn_dead := a1.is_dead()
	lg.turn = 3
	var io_logs := XTianqiRunewordSigs.turn_begin(lg)
	var revived_1 := a1.is_alive() and absf(a1.hp - maxf(1.0, floorf(a1.mhp * 0.15))) < 1e-6 and bool(XTianqiRunewordSigs.debug_state(lg).get("iron_oath_used", false)) and not io_logs.is_empty()
	# 第 2 次倒下（哪怕全队两件丹书铁券）绝不再站起
	a0.hp = 0.0
	a0.add_state(1)
	lg.turn = 4
	XTianqiRunewordSigs.turn_begin(lg)
	var second_never_revives := a0.is_dead()
	lg.end_battle(0)
	_check("2O_iron_oath_once_per_battle_and_doom_immune", doom_stayed_dead and same_turn_dead and revived_1 and second_never_revives, [doom_stayed_dead, same_turn_dead, revived_1, second_never_revives])

	# 4.8 一叶障目 (197 gamble)：命中率 -20%，命中全伤池 +25%
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 197, s, "gmb")
	var e_gm := _make_regular_enemy()
	lg = _setup_custom_battle(s, [e_gm])
	XTianqiRunewordSigs.BATCH_2O = false
	var h_no_g := lg.item_hit(a0, sk101, e_gm)
	var add_no_g := XTianqiRunewordSigs.normal_add(a0, e_gm, sk101, {"tianqi_logic": lg})
	XTianqiRunewordSigs.BATCH_2O = true
	var h_g := lg.item_hit(a0, sk101, e_gm)
	var add_g := XTianqiRunewordSigs.normal_add(a0, e_gm, sk101, {"tianqi_logic": lg})
	lg.end_battle(0)
	_check("2O_gamble_hit_minus20_dmg_plus25", absf(h_g - maxf(0.0, h_no_g - 0.20)) < 1e-6 and absf(add_no_g) < 1e-6 and absf(add_g - 0.25) < 1e-6, [h_no_g, h_g, add_no_g, add_g])

	# ---- 5. 四批独立开关消融 + 总账零违规 ----
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 197, s, "ab2o")
	lg = _setup_custom_battle(s, [_make_regular_enemy()])
	XTianqiRunewordSigs.ENABLED = false
	var off_all := XTianqiRunewordSigs.normal_add(a0, lg.enemies[0], sk101, {"tianqi_logic": lg})
	XTianqiRunewordSigs.ENABLED = true
	var on_all := XTianqiRunewordSigs.normal_add(a0, lg.enemies[0], sk101, {"tianqi_logic": lg})
	# 真走一次 XDamage.calculate 验总账零违规
	var d_gamble := XDamage.calculate(sk101, a0, lg.enemies[0], {"tianqi_logic": lg, "variance": false, "critical": false})
	lg.end_battle(0)
	_check("ablation_switches_and_ledger_clean", absf(off_all) < 1e-6 and absf(on_all - 0.25) < 1e-6 and float(d_gamble.value) > 0.0 and XTianqiLedger.violations.is_empty(), [off_all, on_all, d_gamble.value, XTianqiLedger.violations])

	# ---- 5.5 返修 R1 专项（P1-1 换人快照与计次不重置／P2-1 坚不可摧按来源判击破＋到期撤销清除／P2-4 捆仙绳结算拦截） ----
	# R1-1（P1-1）：助力换入补建招牌快照（捆仙绳可用、庇护者光环换上生效／换下失效），换上／换回／换将不重置一场一次计次（捆仙绳／铜墙铁壁／丹书铁券）
	var swap_ids := []
	var jx_pool: Dictionary = XTianqi.pool("jianxian")
	for tier_k in [XTier.WEAK, XTier.STRONG]:
		for raw_id in jx_pool.get(tier_k, []):
			var aid := int(raw_id)
			if not XActorModules.IDS.has(aid) and not swap_ids.has(aid):
				swap_ids.append(aid)
			if swap_ids.size() >= 5:
				break
		if swap_ids.size() >= 5:
			break
	var _make_swap_state := func() -> XState:
		var st_sw := Kit.new_game("jianxian")
		st_sw.set_variable(20, 30)
		XState.current = st_sw
		for aid in swap_ids:
			if not st_sw.party.has(aid):
				XTianqi._joining = true
				st_sw.add_actor(aid)
				XTianqi._joining = false
		for idx in 5:
			st_sw.set_battle_slot(idx, int(swap_ids[idx]))
		for aid in swap_ids:
			var ac := st_sw.actor(int(aid))
			ac.change_level(60)
			ac.recover_all()
			_clear_rw(ac)
		return st_sw

	# 子项 A：捆仙绳助力换入可用 + 换回与换将不重置
	var sw_s: XState = _make_swap_state.call()
	var sw_a0: XActor = sw_s.actor(int(swap_ids[0]))
	var sw_a1: XActor = sw_s.actor(int(swap_ids[1]))
	var sw_h: XActor = sw_s.actor(int(swap_ids[4]))
	_equip_rw(sw_a0, 162, sw_s, "sw_rp0")
	_equip_rw(sw_h, 162, sw_s, "sw_rph")
	var sw_e := _make_regular_enemy()
	var sw_lg := _setup_custom_battle(sw_s, [sw_e])
	var rope_item := XTianqiRunewordSigs.rope_skill()
	var sw_a0_can0 := sw_lg.can_use(sw_a0, rope_item)
	sw_lg.act(sw_a0, rope_item, sw_e)
	var sw_a0_can1 := sw_lg.can_use(sw_a0, rope_item)
	XTianqiRunewordSigs.end_turn(sw_lg)
	var swapped_h := sw_lg.tianqi_swap(sw_a0)
	var sw_h_listed := not sw_lg.battle_skills(sw_h).filter(func(sk): return XTianqiRunewordSigs.is_rope_skill(sk)).is_empty()
	var sw_h_can0 := sw_lg.can_use(sw_h, rope_item)
	sw_lg.act(sw_h, rope_item, sw_e)
	var sw_h_bound := not sw_lg.can_move(sw_e)
	var sw_h_can1 := sw_lg.can_use(sw_h, rope_item)
	# 换回 a0：a0 一场一次不重置
	var swapped_back := sw_lg.tianqi_swap(sw_h)
	var sw_a0_still_used := not sw_lg.can_use(sw_a0, rope_item)
	# 换将（把 a1 换下、助力位的 h 换上）：h 一场一次也不重置
	var swapped_other := sw_lg.tianqi_swap(sw_a1)
	var sw_h_still_used := not sw_lg.can_use(sw_h, rope_item)
	sw_lg.end_battle(0)
	var sw_rope_ok := (swapped_h == sw_h and swapped_back == sw_a0 and swapped_other == sw_h
		and sw_a0_can0 and not sw_a0_can1 and sw_h_listed and sw_h_can0 and sw_h_bound and not sw_h_can1
		and sw_a0_still_used and sw_h_still_used)

	# 子项 B：铜墙铁壁换上首击减半、换回不重置 + 庇护者光环换上生效／换下失效
	sw_s = _make_swap_state.call()
	sw_a0 = sw_s.actor(int(swap_ids[0]))
	sw_a1 = sw_s.actor(int(swap_ids[1]))
	sw_h = sw_s.actor(int(swap_ids[4]))
	_equip_rw(sw_a0, 21, sw_s, "sw_fh0")
	_equip_rw(sw_h, 21, sw_s, "sw_fhh")
	sw_lg = _setup_custom_battle(sw_s, [_make_regular_enemy()])
	var fh_a0_1 := XTianqiRunewordSigs.hp_damage(sw_lg, sw_lg.enemies[0], sw_a0, 1000.0)
	sw_lg.tianqi_swap(sw_a0)
	var fh_h_1 := XTianqiRunewordSigs.hp_damage(sw_lg, sw_lg.enemies[0], sw_h, 1000.0)
	var fh_h_2 := XTianqiRunewordSigs.hp_damage(sw_lg, sw_lg.enemies[0], sw_h, 1000.0)
	sw_lg.tianqi_swap(sw_h)
	var fh_a0_back := XTianqiRunewordSigs.hp_damage(sw_lg, sw_lg.enemies[0], sw_a0, 1000.0)
	sw_lg.end_battle(0)
	var sw_fh_ok := (absf(fh_a0_1 - 500.0) < 1e-6 and absf(fh_h_1 - 500.0) < 1e-6
		and absf(fh_h_2 - 1000.0) < 1e-6 and absf(fh_a0_back - 1000.0) < 1e-6)

	sw_s = _make_swap_state.call()
	sw_a0 = sw_s.actor(int(swap_ids[0]))
	sw_a1 = sw_s.actor(int(swap_ids[1]))
	sw_h = sw_s.actor(int(swap_ids[4]))
	_equip_rw(sw_h, 187, sw_s, "sw_sanc")
	sw_lg = _setup_custom_battle(sw_s, [_make_regular_enemy()])
	var sanc_before := XTianqiRunewordSigs.taken_mult(sw_a1, "normal", {"tianqi_logic": sw_lg})
	sw_lg.tianqi_swap(sw_a0)
	var sanc_in := XTianqiRunewordSigs.taken_mult(sw_a1, "normal", {"tianqi_logic": sw_lg})
	sw_lg.tianqi_swap(sw_h)
	var sanc_out := XTianqiRunewordSigs.taken_mult(sw_a1, "normal", {"tianqi_logic": sw_lg})
	sw_lg.end_battle(0)
	var sw_sanc_ok := (absf(sanc_before - 1.0) < 1e-6 and absf(sanc_in - 0.95) < 1e-6 and absf(sanc_out - 1.0) < 1e-6)

	# 子项 C：丹书铁券换将不重置全队每场 1 次
	sw_s = _make_swap_state.call()
	sw_a0 = sw_s.actor(int(swap_ids[0]))
	sw_a1 = sw_s.actor(int(swap_ids[1]))
	sw_h = sw_s.actor(int(swap_ids[4]))
	_equip_rw(sw_a0, 106, sw_s, "sw_io0")
	_equip_rw(sw_h, 106, sw_s, "sw_ioh")
	sw_lg = _setup_custom_battle(sw_s, [_make_regular_enemy()])
	XAlienBattle._logic_ref = weakref(sw_lg)
	sw_lg.turn = 1
	sw_a1.hp = 0.0
	sw_a1.add_state(1)
	sw_lg.turn = 2
	XTianqiRunewordSigs.turn_begin(sw_lg)
	var sw_io_rev1 := sw_a1.is_alive()
	sw_lg.tianqi_swap(sw_a0)
	sw_a1.hp = 0.0
	sw_a1.add_state(1)
	sw_lg.turn = 3
	XTianqiRunewordSigs.turn_begin(sw_lg)
	var sw_io_no_rev2 := sw_a1.is_dead()
	sw_lg.end_battle(0)
	_check("r1_p1_swap_helper_sigs_and_once_caps", sw_rope_ok and sw_fh_ok and sw_sanc_ok and sw_io_rev1 and sw_io_no_rev2,
		[sw_rope_ok, sw_fh_ok, sw_sanc_ok, sw_io_rev1, sw_io_no_rev2])

	# R1-2（P2-1）：坚不可摧按来源判击破（账本盾／原生盾在别的盾尚存时仍触发 0.8）＋到期／撤销／衰减清除不误触发
	var sh_s: XState = _make_swap_state.call()
	var sh_a0: XActor = sh_s.actor(int(swap_ids[0]))  # 坚不可摧持有者
	var sh_a1: XActor = sh_s.actor(int(swap_ids[1]))  # 无招牌施放者
	var sh_a2: XActor = sh_s.actor(int(swap_ids[2]))  # 受盾者
	_equip_rw(sh_a0, 73, sh_s, "r1_shh")
	var sh_lg := _setup_custom_battle(sh_s, [_make_regular_enemy()])
	XAlienBattle._logic_ref = weakref(sh_lg)
	sh_lg.turn = 1
	sh_lg._action_resources = sh_lg._new_lifecycle_resources()
	# 1) 账本盾多施放者：持有者 100（1 回合先到期）+ 无招牌者 200（3 回合），受击 150 -> 持有者盾破、另一盾尚剩 150，仍应触发 0.8
	XShieldLedger.grant(sh_a2, "r1.hold", 100.0, 1, int(sh_a0.actor_id), {"noBonus": true})
	XShieldLedger.grant(sh_a2, "r1.other", 200.0, 3, int(sh_a1.actor_id), {"noBonus": true})
	sh_lg.execute_hp_damage(sh_lg.enemies[0], sh_a2, 150.0, false)
	var led_left := XShieldLedger.total(sh_a2)
	var led_tm := XTianqiRunewordSigs.taken_mult(sh_a2, "normal", {"tianqi_logic": sh_lg})
	XTianqiRunewordSigs.end_turn(sh_lg)
	XShieldLedger.clear(sh_a2)
	# 2) 原生盾多施放者：持有者 100 + 无招牌者 200，受击 120 -> 剩 180（>0），仍应触发 0.8
	sh_lg.turn = 2
	sh_a2.shield = 0.0
	XTianqiRunewordSigs.set_shield_caster(sh_a0)
	sh_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(sh_a1)
	sh_a2.add_shield(200.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	sh_lg.execute_hp_damage(sh_lg.enemies[0], sh_a2, 120.0, false)
	var nat_left := sh_a2.shield
	var nat_tm := XTianqiRunewordSigs.taken_mult(sh_a2, "normal", {"tianqi_logic": sh_lg})
	XTianqiRunewordSigs.end_turn(sh_lg)
	sh_a2.shield = 0.0
	# 3) 反向风险：账本盾自然到期（round_end）后无关盾破不误触发
	sh_lg.turn = 3
	XShieldLedger.grant(sh_a2, "r1.hold_exp", 100.0, 1, int(sh_a0.actor_id), {"noBonus": true})
	XShieldLedger.round_end()
	sh_lg.turn = 4
	XShieldLedger.grant(sh_a2, "r1.other_after_exp", 100.0, 2, int(sh_a1.actor_id), {"noBonus": true})
	sh_lg.execute_hp_damage(sh_lg.enemies[0], sh_a2, 200.0, false)
	var exp_tm := XTianqiRunewordSigs.taken_mult(sh_a2, "normal", {"tianqi_logic": sh_lg})
	# 4) 反向风险：账本盾撤销（revoke）后无关盾破不误触发
	sh_lg.turn = 5
	XShieldLedger.grant(sh_a2, "r1.hold_rev", 100.0, 2, int(sh_a0.actor_id), {"noBonus": true})
	XShieldLedger.revoke(sh_a2, "r1.hold_rev")
	XShieldLedger.grant(sh_a2, "r1.other_after_rev", 100.0, 2, int(sh_a1.actor_id), {"noBonus": true})
	sh_lg.execute_hp_damage(sh_lg.enemies[0], sh_a2, 200.0, false)
	var rev_tm := XTianqiRunewordSigs.taken_mult(sh_a2, "normal", {"tianqi_logic": sh_lg})
	# 5) 反向风险：原生盾负值撤销归零后无关盾破不误触发；原生盾自然衰减归零后无关盾破不误触发
	sh_lg.turn = 6
	XTianqiRunewordSigs.set_shield_caster(sh_a0)
	sh_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	sh_a2.add_shield(-100.0)
	XTianqiRunewordSigs.set_shield_caster(sh_a1)
	sh_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	sh_lg.execute_hp_damage(sh_lg.enemies[0], sh_a2, 200.0, false)
	var nat_rev_tm := XTianqiRunewordSigs.taken_mult(sh_a2, "normal", {"tianqi_logic": sh_lg})
	sh_lg.turn = 7
	XTianqiRunewordSigs.set_shield_caster(sh_a0)
	sh_a2.add_shield(4.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	for _di in 10:
		sh_a2.decay_shield()
	var dec_left := sh_a2.shield
	sh_a2.shield = 0.0
	XTianqiRunewordSigs.on_native_shield_decayed(sh_a2, 0.0)
	XTianqiRunewordSigs.set_shield_caster(sh_a1)
	sh_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	sh_lg.execute_hp_damage(sh_lg.enemies[0], sh_a2, 200.0, false)
	var nat_dec_tm := XTianqiRunewordSigs.taken_mult(sh_a2, "normal", {"tianqi_logic": sh_lg})
	XTianqiRunewordSigs.end_turn(sh_lg)
	sh_a2.shield = 0.0
	XTianqiRunewordSigs.on_native_shield_decayed(sh_a2, 0.0)
	XShieldLedger.clear(sh_a2)
	# T728（T680 复核 P3-2）：种族伤害（absorb_race）打穿持有者原生盾 100、另源原生盾 200 尚在 -> 同常规吸收取 0.8；
	# 对照：种族伤害 60 只扣掉持有者盾一部分（未破）-> 1.0
	sh_lg.turn = 8
	XTianqiRunewordSigs.set_shield_caster(sh_a0)
	sh_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(sh_a1)
	sh_a2.add_shield(200.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var race_ab := XShieldLedger.absorb_race(sh_a2, 120.0)
	var race_left := sh_a2.shield
	var race_tm := XTianqiRunewordSigs.taken_mult(sh_a2, "normal", {"tianqi_logic": sh_lg})
	XTianqiRunewordSigs.end_turn(sh_lg)
	sh_a2.shield = 0.0
	XTianqiRunewordSigs.on_native_shield_decayed(sh_a2, 0.0)
	sh_lg.turn = 9
	XTianqiRunewordSigs.set_shield_caster(sh_a0)
	sh_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(sh_a1)
	sh_a2.add_shield(200.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	XShieldLedger.absorb_race(sh_a2, 60.0)
	var race_part_tm := XTianqiRunewordSigs.taken_mult(sh_a2, "normal", {"tianqi_logic": sh_lg})
	sh_lg.end_battle(0)
	_check("t728_race_damage_native_shield_hold_by_source",
		absf(float(race_ab.absorbed) - 120.0) < 1e-6 and absf(float(race_ab.remaining)) < 1e-6
		and absf(race_left - 180.0) < 1e-6 and absf(race_tm - 0.80) < 1e-6 and absf(race_part_tm - 1.0) < 1e-6,
		[race_ab, race_left, race_tm, race_part_tm])
	_check("r1_p2_shield_hold_by_source_and_expiry",
		led_left > 0.0 and absf(led_tm - 0.80) < 1e-6
		and nat_left > 0.0 and absf(nat_tm - 0.80) < 1e-6
		and absf(exp_tm - 1.0) < 1e-6 and absf(rev_tm - 1.0) < 1e-6
		and absf(nat_rev_tm - 1.0) < 1e-6 and absf(nat_dec_tm - 1.0) < 1e-6,
		[led_left, led_tm, nat_left, nat_tm, exp_tm, rev_tm, nat_rev_tm, dec_left, nat_dec_tm])

	# T749（T725 核 P2-1）：连命（共生 lifelink）直接 gain(hp) 扣盾改走统一 absorb_shield 钩子，坚不可摧一致生效且 FIFO 同步；
	# 同时覆盖未破对照、穿盾减半、无坚不可摧数值不变与西游档隔离。
	var _fifo_sum := func(logic_obj: XBattleLogic, actor: XActor) -> float:
		var q: Array = (XTianqiRunewordSigs.debug_state(logic_obj).get("native_shields", {}) as Dictionary).get(actor, [])
		var total := 0.0
		for seg in q:
			total += float((seg as Dictionary).get("amount", 0.0))
		return total
	var ll_s: XState = _make_swap_state.call()
	var ll_a0: XActor = ll_s.actor(int(swap_ids[0]))  # 坚不可摧持有者
	var ll_a1: XActor = ll_s.actor(int(swap_ids[1]))  # 普通无招牌施放者
	var ll_a2: XActor = ll_s.actor(int(swap_ids[2]))  # 连命（共生）受盾者
	var ll_a3: XActor = ll_s.actor(int(swap_ids[3]))  # 连命搭档
	_equip_rw(ll_a0, 73, ll_s, "t749_ll_shh")
	var ll_item: Dictionary = XTianqiAlienGear.create(ll_s, "armor", 52, "plague", "huaxing", "lifelink").ok
	ll_item.alien.config = {"actorId": ll_a2.actor_id, "partnerId": ll_a3.actor_id}
	ll_s.gear.append(ll_item)
	var ll_slot := ll_a2.equip_slots().find(int(ll_item.etypeId))
	XEquipment.change(ll_s, ll_a2, ll_slot, ll_item)
	var ll_lg := _setup_custom_battle(ll_s, [_make_regular_enemy()])
	var ll_has_pool: bool = ll_a2.has_meta("xalien_life") and XAlienBattle.status_battle()
	var ll_pool: Dictionary = ll_a2.get_meta("xalien_life") if ll_a2.has_meta("xalien_life") else {}
	# 1) T725 P2-1 实证对照：持有者原生盾 100 + 普通原生盾 200，gain_hp_outside(-120) -> 剩盾 180、FIFO 合计 180、承伤 0.8、池血不变
	ll_lg.turn = 1
	ll_a2.shield = 0.0
	XTianqiRunewordSigs.on_native_shield_decayed(ll_a2, 0.0)
	var ll_pool0: float = float(ll_pool.get("current", 0.0))
	XTianqiRunewordSigs.set_shield_caster(ll_a0)
	ll_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(ll_a1)
	ll_a2.add_shield(200.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var ll_routed1: bool = XAlienBattle.gain_hp_outside(ll_a2, -120.0)
	var ll_left1: float = ll_a2.shield
	var ll_fifo1: float = _fifo_sum.call(ll_lg, ll_a2)
	var ll_tm1: float = XTianqiRunewordSigs.taken_mult(ll_a2, "normal", {"tianqi_logic": ll_lg})
	var ll_pool1: float = float(ll_pool.get("current", 0.0))
	XTianqiRunewordSigs.end_turn(ll_lg)
	ll_a2.shield = 0.0
	XTianqiRunewordSigs.on_native_shield_decayed(ll_a2, 0.0)
	# 2) 未破对照：持有者原生盾 100 + 普通原生盾 200，gain_hp_outside(-60) -> 剩盾 240、FIFO 合计 240、承伤 1.0
	ll_lg.turn = 2
	XTianqiRunewordSigs.set_shield_caster(ll_a0)
	ll_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(ll_a1)
	ll_a2.add_shield(200.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var ll_routed2: bool = XAlienBattle.gain_hp_outside(ll_a2, -60.0)
	var ll_left2: float = ll_a2.shield
	var ll_fifo2: float = _fifo_sum.call(ll_lg, ll_a2)
	var ll_tm2: float = XTianqiRunewordSigs.taken_mult(ll_a2, "normal", {"tianqi_logic": ll_lg})
	XTianqiRunewordSigs.end_turn(ll_lg)
	ll_a2.shield = 0.0
	XTianqiRunewordSigs.on_native_shield_decayed(ll_a2, 0.0)
	# 3) 穿盾减半＋破盾触发：持有者原生盾 100，gain_hp_outside(-200) -> 剩盾 0、FIFO 清空、承伤 0.8、池扣血 floor(100*0.5)=50
	ll_lg.turn = 3
	var ll_pool2: float = float(ll_pool.get("current", 0.0))
	XTianqiRunewordSigs.set_shield_caster(ll_a0)
	ll_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var ll_routed3: bool = XAlienBattle.gain_hp_outside(ll_a2, -200.0)
	var ll_left3: float = ll_a2.shield
	var ll_fifo3: float = _fifo_sum.call(ll_lg, ll_a2)
	var ll_tm3: float = XTianqiRunewordSigs.taken_mult(ll_a2, "normal", {"tianqi_logic": ll_lg})
	var ll_pool3: float = float(ll_pool.get("current", 0.0))
	ll_lg.end_battle(0)
	_check("t749_lifelink_shield_hold_by_source",
		ll_has_pool and ll_routed1 and absf(ll_left1 - 180.0) < 1e-6 and absf(ll_fifo1 - 180.0) < 1e-6
		and absf(ll_tm1 - 0.80) < 1e-6 and absf(ll_pool1 - ll_pool0) < 1e-6
		and ll_routed2 and absf(ll_left2 - 240.0) < 1e-6 and absf(ll_fifo2 - 240.0) < 1e-6 and absf(ll_tm2 - 1.0) < 1e-6
		and ll_routed3 and absf(ll_left3) < 1e-6 and absf(ll_fifo3) < 1e-6 and absf(ll_tm3 - 0.80) < 1e-6
		and absf((ll_pool2 - ll_pool3) - 50.0) < 1e-6,
		[ll_has_pool, ll_routed1, ll_left1, ll_fifo1, ll_tm1, ll_pool0, ll_pool1,
		ll_routed2, ll_left2, ll_fifo2, ll_tm2, ll_routed3, ll_left3, ll_fifo3, ll_tm3, ll_pool2 - ll_pool3])

	# T749 对照：无坚不可摧时连命扣盾数值完全不变（未破剩 40 池不变；100 盾吃 120 穿盾剩 0 池扣 10；承伤恒 1.0）
	var ll2_s: XState = _make_swap_state.call()
	var ll2_a1: XActor = ll2_s.actor(int(swap_ids[1]))
	var ll2_a2: XActor = ll2_s.actor(int(swap_ids[2]))
	var ll2_a3: XActor = ll2_s.actor(int(swap_ids[3]))
	var ll2_item: Dictionary = XTianqiAlienGear.create(ll2_s, "armor", 52, "plague", "huaxing", "lifelink").ok
	ll2_item.alien.config = {"actorId": ll2_a2.actor_id, "partnerId": ll2_a3.actor_id}
	ll2_s.gear.append(ll2_item)
	XEquipment.change(ll2_s, ll2_a2, ll2_a2.equip_slots().find(int(ll2_item.etypeId)), ll2_item)
	var ll2_lg := _setup_custom_battle(ll2_s, [_make_regular_enemy()])
	var ll2_pool: Dictionary = ll2_a2.get_meta("xalien_life") if ll2_a2.has_meta("xalien_life") else {}
	var ll2_p0: float = float(ll2_pool.get("current", 0.0))
	XTianqiRunewordSigs.set_shield_caster(ll2_a1)
	ll2_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var ll2_r1: bool = XAlienBattle.gain_hp_outside(ll2_a2, -60.0)
	var ll2_sh1: float = ll2_a2.shield
	var ll2_p1: float = float(ll2_pool.get("current", 0.0))
	var ll2_tm1: float = XTianqiRunewordSigs.taken_mult(ll2_a2, "normal", {"tianqi_logic": ll2_lg})
	XTianqiRunewordSigs.set_shield_caster(ll2_a1)
	ll2_a2.add_shield(60.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var ll2_r2: bool = XAlienBattle.gain_hp_outside(ll2_a2, -120.0)
	var ll2_sh2: float = ll2_a2.shield
	var ll2_p2: float = float(ll2_pool.get("current", 0.0))
	var ll2_tm2: float = XTianqiRunewordSigs.taken_mult(ll2_a2, "normal", {"tianqi_logic": ll2_lg})
	ll2_lg.end_battle(0)
	_check("t749_lifelink_without_shield_hold_unchanged",
		ll2_r1 and absf(ll2_sh1 - 40.0) < 1e-6 and absf(ll2_p1 - ll2_p0) < 1e-6 and absf(ll2_tm1 - 1.0) < 1e-6
		and ll2_r2 and absf(ll2_sh2) < 1e-6 and absf((ll2_p1 - ll2_p2) - 10.0) < 1e-6 and absf(ll2_tm2 - 1.0) < 1e-6,
		[ll2_r1, ll2_sh1, ll2_p0, ll2_p1, ll2_tm1, ll2_r2, ll2_sh2, ll2_p1 - ll2_p2, ll2_tm2])

	# T758（T749 主核）：舍身（奉献）把护盾转给队友时照 add_shield 按原施放者记来源；坚不可摧持有者给的盾经转移被打穿 -> 队友承伤 0.8；
	# 对照：普通施放者转来的盾被打穿 -> 1.0。
	var t758sc_s: XState = _make_swap_state.call()
	var t758sc_a0: XActor = t758sc_s.actor(int(swap_ids[0]))  # 坚不可摧持有者
	var t758sc_a1: XActor = t758sc_s.actor(int(swap_ids[1]))  # 普通无招牌施放者
	var t758sc_a2: XActor = t758sc_s.actor(int(swap_ids[2]))  # 舍身者
	var t758sc_a3: XActor = t758sc_s.actor(int(swap_ids[3]))  # 舍身绑定队友（受转盾）
	_equip_rw(t758sc_a0, 73, t758sc_s, "t758_sc_shh")
	var t758sc_item: Dictionary = XTianqiAlienGear.create(t758sc_s, "armor", 52, "famine", "huaxing", "sacrifice").ok
	t758sc_item.alien.config = {"actorId": t758sc_a2.actor_id, "partnerId": t758sc_a3.actor_id}
	t758sc_s.gear.append(t758sc_item)
	XEquipment.change(t758sc_s, t758sc_a2, t758sc_a2.equip_slots().find(int(t758sc_item.etypeId)), t758sc_item)
	var t758sc_lg := _setup_custom_battle(t758sc_s, [_make_regular_enemy()])
	var t758sc_routes: bool = is_same(XAlienBattle.support_target(t758sc_a2), t758sc_a3)
	# 1) 持有者给舍身者 100 -> 转到队友；普通施放者再直接给队友 200；伤害打穿转来的那段 -> 0.8
	t758sc_lg.turn = 1
	XTianqiRunewordSigs.set_shield_caster(t758sc_a0)
	t758sc_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var t758sc_moved: float = t758sc_a3.shield
	var t758sc_own_left: float = t758sc_a2.shield
	XTianqiRunewordSigs.set_shield_caster(t758sc_a1)
	t758sc_a3.add_shield(200.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var t758sc_fifo0: float = _fifo_sum.call(t758sc_lg, t758sc_a3)
	var t758sc_total0: float = t758sc_a3.shield
	t758sc_a3.absorb_shield(t758sc_moved + 20.0)  # executeHpDamage／gainHp／setHp 共用扣盾钩子
	var t758sc_left1: float = t758sc_a3.shield
	var t758sc_tm1: float = XTianqiRunewordSigs.taken_mult(t758sc_a3, "normal", {"tianqi_logic": t758sc_lg})
	XTianqiRunewordSigs.end_turn(t758sc_lg)
	t758sc_a3.shield = 0.0
	XTianqiRunewordSigs.on_native_shield_decayed(t758sc_a3, 0.0)
	# 2) 对照：普通施放者给舍身者 100 -> 转到队友，打穿 -> 1.0
	t758sc_lg.turn = 2
	XTianqiRunewordSigs.set_shield_caster(t758sc_a1)
	t758sc_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var t758sc_moved2: float = t758sc_a3.shield
	t758sc_a3.absorb_shield(t758sc_moved2 + 20.0)
	var t758sc_tm2: float = XTianqiRunewordSigs.taken_mult(t758sc_a3, "normal", {"tianqi_logic": t758sc_lg})
	t758sc_lg.end_battle(0)
	_check("t758_sacrifice_shield_hold_by_source",
		t758sc_routes and t758sc_moved > 0.0 and absf(t758sc_own_left) < 1e-6 and absf(t758sc_fifo0 - t758sc_total0) < 1e-6
		and absf(t758sc_total0 - (t758sc_moved + 200.0)) < 1e-6 and absf(t758sc_left1 - 180.0) < 1e-6
		and absf(t758sc_tm1 - 0.80) < 1e-6 and t758sc_moved2 > 0.0 and absf(t758sc_tm2 - 1.0) < 1e-6,
		[t758sc_routes, t758sc_moved, t758sc_own_left, t758sc_fifo0, t758sc_total0, t758sc_left1, t758sc_tm1, t758sc_moved2, t758sc_tm2])

	# T758（T749 主核 P3）：蚀术伤害只扣盾时同 absorb_shield 按来源结算；误伤队友打穿持有者盾 -> 0.8，未破 -> 1.0，数值不变
	var t758er_s: XState = _make_swap_state.call()
	var t758er_a0: XActor = t758er_s.actor(int(swap_ids[0]))  # 坚不可摧持有者
	var t758er_a1: XActor = null  # 蚀术者：出战里找一个有合格选定技能的（ready()：本人原有主动技、且在 attack 名单）
	var t758er_a2: XActor = null  # 受盾队友
	var t758er_pick := 0
	for t758er_i in range(1, 5):
		var t758er_c: XActor = t758er_s.actor(int(swap_ids[t758er_i]))
		if t758er_a1 == null:
			for t758er_sk in XAlienation.original_active(t758er_c):
				if XAlienation._in("attack", int(t758er_sk.id)):
					t758er_pick = int(t758er_sk.id)
					t758er_a1 = t758er_c
					break
			if t758er_a1 != null:
				continue
		if t758er_a2 == null:
			t758er_a2 = t758er_c
	_equip_rw(t758er_a0, 73, t758er_s, "t758_er_shh")
	var t758er_item: Dictionary = XAlienation.create(t758er_s, "w", 1044, "boss", "erosion").ok
	t758er_s.gear.append(t758er_item)
	t758er_a1.equips[0] = t758er_item  # 同 t749 西游档夹具：直接放进武器栏（本体武器类型不一定合本人）
	t758er_item.alien.config = {"actorId": t758er_a1.actor_id, "skillId": t758er_pick}
	var t758er_lg := _setup_custom_battle(t758er_s, [_make_regular_enemy()])
	var t758er_sid: int = XAlienBattle.erosion_skill(t758er_a1)
	t758er_lg.turn = 1
	XTianqiRunewordSigs.set_shield_caster(t758er_a0)
	t758er_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(t758er_a1)
	t758er_a2.add_shield(200.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var t758er_hp0: float = t758er_a2.hp
	var t758er_done1: bool = XAlienBattle.erosion_shield(t758er_lg, t758er_a1, t758er_a2, 120.0, XDB.rec("Skills", t758er_sid))
	var t758er_left1: float = t758er_a2.shield
	var t758er_fifo1: float = _fifo_sum.call(t758er_lg, t758er_a2)
	var t758er_hp1: float = t758er_a2.hp
	var t758er_tm1: float = XTianqiRunewordSigs.taken_mult(t758er_a2, "normal", {"tianqi_logic": t758er_lg})
	XTianqiRunewordSigs.end_turn(t758er_lg)
	t758er_a2.shield = 0.0
	XTianqiRunewordSigs.on_native_shield_decayed(t758er_a2, 0.0)
	t758er_lg.turn = 2
	XTianqiRunewordSigs.set_shield_caster(t758er_a0)
	t758er_a2.add_shield(100.0)
	XTianqiRunewordSigs.set_shield_caster(null)
	var t758er_done2: bool = XAlienBattle.erosion_shield(t758er_lg, t758er_a1, t758er_a2, 60.0, XDB.rec("Skills", t758er_sid))
	var t758er_left2: float = t758er_a2.shield
	var t758er_tm2: float = XTianqiRunewordSigs.taken_mult(t758er_a2, "normal", {"tianqi_logic": t758er_lg})
	t758er_lg.end_battle(0)
	_check("t758_erosion_friendly_shield_hold_by_source",
		t758er_pick > 0 and t758er_sid == t758er_pick and t758er_done1 and absf(t758er_left1 - 180.0) < 1e-6 and absf(t758er_fifo1 - 180.0) < 1e-6
		and absf(t758er_tm1 - 0.80) < 1e-6 and absf(t758er_hp1 - t758er_hp0) < 1e-6
		and t758er_done2 and absf(t758er_left2 - 40.0) < 1e-6 and absf(t758er_tm2 - 1.0) < 1e-6,
		[t758er_pick, t758er_sid, t758er_done1, t758er_left1, t758er_fifo1, t758er_tm1, t758er_done2, t758er_left2, t758er_tm2])

	# R1-3（P2-4）：捆仙绳行动结算入口拦截超次（连续走两次 act 与一次强制 execute，计次严格停在 1 且二次不束缚）
	s = _new_state()
	a0 = s.battle_members()[0]
	_equip_rw(a0, 162, s, "r1_rope_cap")
	var e_rc := _make_regular_enemy()
	lg = _setup_custom_battle(s, [e_rc])
	var rk := XTianqiRunewordSigs.rope_skill()
	lg.act(a0, rk, e_rc)
	var rc_cnt1 := int((XTianqiRunewordSigs.debug_state(lg).get("rope_used", {}) as Dictionary).get(a0, 0))
	var rc_stat1 := int(XTianqiRunewordSigs.stats(lg).get("grant_rope_cast", 0))
	var rc_stun1 := not lg.can_move(e_rc)
	XTianqiRunewordSigs.end_turn(lg)
	var rc_free1 := lg.can_move(e_rc)
	lg.act(a0, rk, e_rc)
	lg.execute(a0, rk, e_rc, true)
	var rc_cnt2 := int((XTianqiRunewordSigs.debug_state(lg).get("rope_used", {}) as Dictionary).get(a0, 0))
	var rc_stat2 := int(XTianqiRunewordSigs.stats(lg).get("grant_rope_cast", 0))
	var rc_still_free := lg.can_move(e_rc)
	lg.end_battle(0)
	_check("r1_p2_rope_execute_and_act_cap",
		rc_cnt1 == 1 and rc_stat1 == 1 and rc_stun1 and rc_free1 and rc_cnt2 == 1 and rc_stat2 == 1 and rc_still_free,
		[rc_cnt1, rc_stat1, rc_stun1, rc_free1, rc_cnt2, rc_stat2, rc_still_free])

	# ---- 6. 西游档零改动（验收 5） ----
	var xs := XState.new_game(2, 1, [])
	XState.current = xs
	var xa: XActor = xs.members()[0]
	var xg := _make_gear("weapon", SWORD, xs, "t680_xy_io")
	xg["runewords"] = [106]
	xg["runewordName"] = "丹书铁券"
	xg["_rw_clean"] = true
	xa.equips[xa.equip_slots().find(1)] = xg
	xa.refresh_passive()
	var xlg := XBattleLogic.new()
	xlg.setup(2, xs, XBattleRandom.create("000000000000002a"))
	var xy_clean := not XTianqiRunewordSigs.on(xs) and not xlg.has_meta(XTianqiRunewordSigs.META_KEY) and not XTianqiRunewordSigs.no_ambush(xs) and XTianqiRunewordSigs.battle_skills(xa).is_empty() and absf(XTianqiRunewordSigs.normal_add(xa, xlg.enemies[0], sk101, {"tianqi_logic": xlg})) < 1e-6 and absf(XTianqiRunewordSigs.taken_mult(xa, "normal", {"tianqi_logic": xlg}) - 1.0) < 1e-6
	xlg.end_battle(0)
	_check("xiyou_zero_changes", xy_clean)

	# T749 西游档隔离：XTianqi.active == false 时连命扣盾不触发任何天启篇来源钩子，数值与原逻辑完全一致
	var xs2 := XState.new_game(2, 1, [8])
	XState.current = xs2
	var xll_a: XActor = xs2.battle_members()[0]
	var xll_b: XActor = xs2.battle_members()[1]
	xll_a.change_level(60)
	xll_b.change_level(60)
	xll_a.recover_all()
	xll_b.recover_all()
	var xll_item: Dictionary = XAlienation.create(xs2, "w", 1044, "boss", "lifelink").ok
	xll_item.alien.config = {"actorId": xll_a.actor_id, "partnerId": xll_b.actor_id}
	xll_a.equips[0] = xll_item
	var xlg2 := XBattleLogic.new()
	xlg2.setup(2, xs2, XBattleRandom.create("000000000000002a"))
	var xll_has_pool: bool = xll_a.has_meta("xalien_life") and XAlienBattle.status_battle()
	var xll_pool: Dictionary = xll_a.get_meta("xalien_life") if xll_a.has_meta("xalien_life") else {}
	var xll_p0: float = float(xll_pool.get("current", 0.0))
	xll_a.shield = 100.0
	var xll_routed: bool = XAlienBattle.gain_hp_outside(xll_a, -120.0)
	var xll_sh: float = xll_a.shield
	var xll_p1: float = float(xll_pool.get("current", 0.0))
	var xll_tm: float = XTianqiRunewordSigs.taken_mult(xll_a, "normal", {"tianqi_logic": xlg2})
	var xll_isolated: bool = (not XTianqi.active(xs2) and not XTianqiRunewordSigs.on(xs2)
		and not xlg2.has_meta(XTianqiRunewordSigs.META_KEY) and xll_has_pool and xll_routed
		and absf(xll_sh) < 1e-6 and absf((xll_p0 - xll_p1) - 10.0) < 1e-6 and absf(xll_tm - 1.0) < 1e-6)
	xlg2.end_battle(0)
	_check("t749_lifelink_xiyou_isolated", xll_isolated,
		[XTianqi.active(xs2), XTianqiRunewordSigs.on(xs2), xll_has_pool, xll_routed, xll_sh, xll_p0 - xll_p1, xll_tm])

	# 恢复全局
	XTianqiRunewordSigs.ENABLED = s_en
	XTianqiRunewordSigs.BATCH_2L = s_2l
	XTianqiRunewordSigs.BATCH_2M = s_2m
	XTianqiRunewordSigs.BATCH_2N = s_2n
	XTianqiRunewordSigs.BATCH_2O = s_2o
	XState.current = null
	var passed := results.filter(func(x): return x.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
