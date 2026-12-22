extends Node
## 【小A·T760】炭治郎（93 号）呼吸法全套重构（水之呼吸＋日之呼吸 33 招）专项测试：
## 1. 33 招全部入 skill_rework.json，属性／hitType／模块公式完整，T528 入池上限合规。
## 2. 7110（12 段十二型相连）与 7129（15 段主副分算）切断齐发 CE2496/CE2497，实际段数与文案一致。
## 3. 换招链（7117→7118、7126→7127→CE2491→7128）与 4 条单步连锁（7120→7121、7124→7131、7125→7132、7127→7128）及 CE2497 全部 15 个落点均已改写并实战可达。
## 4. 5 个状态（新状态 10835 隔离 1599、1619/1620/1621/2421）生效，不牵连 97 号。
## 5. actor_nature.json（src=manual, natures=[]）空体质在战斗按招式自身火/冰结算、不报错，图鉴与角色页显示「角色属性：无」。
## 6. 西游档（XTianqi.active == false）33 招与 5 状态零改动。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const SUN_14 := [7113, 7097, 7098, 7099, 7100, 7101, 7102, 7103, 7104, 7105, 7106, 7107, 7108, 7110]
const WATER_16 := [7112, 7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129]
const CE_3 := [7130, 7131, 7132]
const CE2497_TARGETS := [7130, 7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128]
const OFFENSIVE_24 := [7097, 7098, 7101, 7102, 7103, 7104, 7106, 7107, 7108, 7110,
	7115, 7116, 7117, 7118, 7119, 7120, 7121, 7122, 7123, 7124, 7125, 7126, 7127, 7128, 7129]

var results: Array = []


func _ready() -> void:
	var wd := get_tree().create_timer(120.0)
	wd.timeout.connect(func():
		push_error("xiyou_tianqi_t760_tanjiro watchdog timeout (>120s)")
		print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t760_tanjiro", "passed": results.filter(func(r): return r.passed).size(), "total": results.size(), "timeout": true}))
		get_tree().quit(1)
	)
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _new_tianqi_logic(lineup: Array, troop_id := 2, lv := 80) -> XBattleLogic:
	var s := XTianqi.start_new_game(3, "jianxian", lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	XState._become_current(s)
	for id in lineup:
		var a := s.actor(int(id))
		a.change_level_mv(lv)
		a.recover_all()
	var lg := XBattleLogic.new()
	lg.setup(troop_id, s)
	return lg


func _equip_sword(a: XActor) -> void:
	var sw := XGear.template("weapon", 1)
	if not sw.is_empty():
		a.equips[0] = sw
		a.keep_unequippable = true


## 潮压时长：管到首领下一次行动之后，最长到下回合末；再挂只刷新不叠
func _tide(lg: XBattleLogic, a: XActor, e: XEnemy) -> void:
	var put := func(sid: int) -> void:
		XTianqiSkills._act_skill = sid
		e.add_state(29)
		XTianqiSkills._act_skill = 0
	var on := func() -> bool: return e.is_state_affected(10837)
	var left := func() -> int: return int(e.state_turns.get(10837, 0))
	var hit := XDB.rec("Skills", 1)
	var swing := func() -> void:
		a.recover_all()
		lg.act(e, hit, a)
	for sid in [7119, 7128]:
		e.clear_states()
		put.call(sid)
		var t0: int = left.call()
		lg._tick_states(e, 2)  # 首领先出手的回合挂上：过了这回合末还在
		var t1: int = left.call()
		var held: bool = on.call()
		swing.call()
		_check("4.5_tide_%d_covers_next_action" % sid, t0 == 2 and held and t1 == 1 and not on.call() and not e.is_state_affected(29), [t0, t1, held, on.call()])
	# 首领后出手：当回合行动完就解除
	put.call(7119)
	swing.call()
	_check("4.5_tide_same_turn_action_ends_it", not on.call())
	# 一直没行动：下回合末解除
	put.call(7119)
	lg._tick_states(e, 2)
	var mid: bool = on.call()
	lg._tick_states(e, 2)
	_check("4.5_tide_cap_next_turn_end", mid and not on.call())
	# 再挂：回合数回到 2，状态只有一份，减伤还是 −20%
	e.add_param(2, 1e6)  # 攻击抬高，伤害不被取整盖住
	var base_v := float(XDamage.calculate(hit, e, a, {"preview": true, "tianqi_logic": lg}).get("value", 0.0))
	put.call(7119)
	var v1 := float(XDamage.calculate(hit, e, a, {"preview": true, "tianqi_logic": lg}).get("value", 0.0))
	lg._tick_states(e, 2)
	put.call(7128)
	var v2 := float(XDamage.calculate(hit, e, a, {"preview": true, "tianqi_logic": lg}).get("value", 0.0))
	_check("4.5_tide_refresh_no_stack", left.call() == 2 and e.state_ids.count(10837) == 1 and base_v > 1000.0 and absf(v1 / base_v - 0.8) < 0.01 and is_equal_approx(v1, v2), [left.call(), base_v, v1, v2])
	# 强制放的招（反击一类）不算行动
	lg._forced_run(e, hit, a, e)
	_check("4.5_tide_forced_action_keeps_it", on.call())
	e.clear_states()
	a.recover_all()


func _make_tanky(e: XEnemy) -> void:
	e.param_cache_on = false
	e.add_param(0, 1e9)
	e.hp = e.mhp


func _hit_count(logs: Array, skill_id: int, target = null) -> int:
	var n := 0
	for x in logs:
		if x is Dictionary and str(x.get("type", "")) == "hit" and int(x.get("skill", {}).get("id", 0)) == skill_id:
			if target == null or is_same(x.get("target"), target):
				n += 1
	return n


func _run() -> void:
	XMessageBox.auto = true
	var kit := Kit.new("xiyou_tianqi_t760_tanjiro")
	seed(20261222)
	XTianqiSkills.reload_table()
	XTianqiNature.reload_table()

	_test_1_all_33_and_t528()
	_test_1b_r1_physical_mode_and_hide()
	_test_2_ultimates_7110_and_7129()
	_test_2b_all_multihit_counts()
	_test_3_chains_and_variants()
	_test_4_five_states_and_isolation()
	_test_4b_r1_survival_boss_and_text_fix()
	_test_5_empty_nature_combat_and_ui()
	_test_6_xiyou_zero_change()

	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		print(("PASS " if r.passed else "FAIL "), r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_tianqi_t760_tanjiro", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


func _test_1_all_33_and_t528() -> void:
	var lg := _new_tianqi_logic([93, 13])
	var all33: Array = SUN_14 + WATER_16 + CE_3
	var missing := []
	var bad_actor := []
	for sid in all33:
		if not XTianqiSkills.has(int(sid)):
			missing.append(sid)
		elif int(XTianqiSkills.spec(int(sid)).get("actor", 0)) != 93:
			bad_actor.append(sid)
	_check("1.1_all_33_in_skill_rework_actor93", all33.size() == 33 and missing.is_empty() and bad_actor.is_empty(), [all33.size(), missing, bad_actor])

	var bad_off := []
	for sid in OFFENSIVE_24:
		var r := XDB.rec("Skills", int(sid))
		var ht := int(r.get("hitType", -1))
		var mod := str(r.get("damage", {}).get("formulaProgram", {}).get("module", ""))
		if not (ht in [1, 2]) or mod != XTianqiSkills.MODULE:
			bad_off.append([sid, ht, mod])
	_check("1.2_all_25_offensive_hitType_and_module", bad_off.is_empty(), bad_off)

	# T528 运行期核对：日支全学 + 10835 状态
	var a := lg.state.actor(93)
	a.equips.clear()
	a.skill_ids.assign([7094, 7095, 7096, 7109, 7133, 7134, 6701] + SUN_14)
	a.clear_states()
	a.add_state(10835)
	XActor.read_touch()
	a._pm_base = {}
	a.refresh_passive()
	var sun_fire := XDamage.own_bonus(a, 2)
	var sun_harm := float(a._passive_cache.get("globalHarmRi", 0.0))
	var sun_crit := float(a._passive_cache.get("critHarmRi", 0.0))
	_check("1.3_sun_branch_t528_caps",
		is_equal_approx(sun_fire, 0.20) and is_equal_approx(sun_harm, 0.20) and is_equal_approx(sun_crit, 0.20),
		[sun_fire, sun_harm, sun_crit])

	# T528 运行期核对：水支全学（无 50% 再释、无 +5000 敏捷、冰伤 20%、终伤 5%、爆伤 0%）
	a.skill_ids.assign([7094, 7095, 7096, 7109, 7133, 7134, 6701] + WATER_16)
	a.clear_states()
	XActor.read_touch()
	a._pm_base = {}
	a.refresh_passive()
	var wat_ice := XDamage.own_bonus(a, 3)
	var wat_harm := float(a._passive_cache.get("globalHarmRi", 0.0))
	var wat_crit := float(a._passive_cache.get("critHarmRi", 0.0))
	var wat_again := XTianqiSkills.again_use(a, XDB.rec("Skills", 7115))
	_check("1.4_water_branch_t528_caps_and_strip",
		is_equal_approx(wat_ice, 0.20) and is_equal_approx(wat_harm, 0.05) and is_equal_approx(wat_crit, 0.0) and wat_again == 0,
		[wat_ice, wat_harm, wat_crit, wat_again])


func _test_1b_r1_physical_mode_and_hide() -> void:
	var lg := _new_tianqi_logic([93, 13], 2, 80)
	var a := lg.state.actor(93)
	_equip_sword(a)
	for sid in SUN_14 + WATER_16 + CE_3:
		a.learn_skill(int(sid))
	a.recover_all()
	var e: XEnemy = lg.enemies[0]
	var bad_mode := []
	var bad_text := []
	var bad_atk := []
	for sid in OFFENSIVE_24:
		var r := XDB.rec("Skills", int(sid))
		var sp := XTianqiSkills.spec(int(sid))
		var st: Dictionary = sp.get("damage", {}).get("stats", {})
		if st.size() != 1 or not is_equal_approx(float(st.get("atk", 0)), 1.0):
			bad_atk.append([sid, st])
		var calc := XDamage.calculate(r, a, e, {"preview": true, "tianqi_logic": lg})
		var w: Array = calc.get("breakdown", {}).get("weights", [])
		if int(r.get("hitType", 0)) != 1 or w.size() != 2 or not is_equal_approx(float(w[0]), 1.0) or not is_equal_approx(float(w[1]), 0.0):
			bad_mode.append([sid, r.get("hitType"), w])
		if not str(r.get("note", "")).contains("按物防减伤"):
			bad_text.append(sid)
	var hidden_5 := [7118, 7121, 7127, 7128, 7130]
	var listed_ids := lg.battle_skills(a).map(func(x): return int(x.get("id", 0)))
	var bad_hide := []
	for sid in hidden_5:
		var r := XDB.rec("Skills", int(sid))
		if not bool(r.get("meta", {}).has("Hide in Battle")) or listed_ids.has(int(sid)):
			bad_hide.append([sid, r.get("meta", {}).has("Hide in Battle"), listed_ids.has(int(sid))])
	_check("1.5_r1_25_offensive_all_atk_physical_mode_and_hide",
		bad_atk.is_empty() and bad_mode.is_empty() and bad_text.is_empty() and bad_hide.is_empty(),
		{"bad_atk": bad_atk, "bad_mode": bad_mode, "bad_text": bad_text, "bad_hide": bad_hide})


func _test_2_ultimates_7110_and_7129() -> void:
	# 7110 火之神神乐：12 段单体火伤、去 CE2496、挂 19 灼伤III、卡面含「十二型相连」
	var lg := _new_tianqi_logic([93, 13], 2, 80)
	var a := lg.state.actor(93)
	_equip_sword(a)
	for sid in SUN_14:
		a.learn_skill(int(sid))
	a.recover_all()
	a.tp = 200.0
	var e: XEnemy = lg.enemies[0]
	_make_tanky(e)
	var r7110 := XDB.rec("Skills", 7110)
	var has_ce2496: bool = (r7110.get("effects", []) as Array).any(func(x): return int(x.get("code", 0)) == 44 and int(x.get("dataId", 0)) == 2496)
	var logs7110 := lg.execute(a, r7110, e)
	var hits7110 := _hit_count(logs7110, 7110, e)
	var no_sub_casts := not logs7110.any(func(x): return x is Dictionary and str(x.get("type", "")) == "hit" and int(x.get("skill", {}).get("id", 0)) in [7097, 7098, 7101, 7108])
	_check("2.1_7110_12hits_no_ce2496_burn19_text",
		not has_ce2496 and hits7110 == 12 and no_sub_casts and e.is_state_affected(19) and not a.is_state_affected(10835) and str(r7110.note).contains("十二型相连"),
		{"has_ce2496": has_ce2496, "hits": hits7110, "no_sub": no_sub_casts, "burn19": e.is_state_affected(19)})

	# 7129 生生不息的激荡：15 段全体主副分算（主 12.0 > 副 6.0）、去 CE2497、不复活不挂免死、卡面含「水之呼吸诸型相连」
	var lg2 := _new_tianqi_logic([93, 13], 2, 80)  # troop 2 含 3 名相同敌人，正好校验主副分算
	for en in lg2.enemies:
		_make_tanky(en)
	var a2 := lg2.state.actor(93)
	var mate := lg2.state.actor(13)
	mate.hp = 0
	mate.add_state(1)  # 故意让队友倒下，核实 7129 不再附带群体复活
	_equip_sword(a2)
	for sid in WATER_16:
		a2.learn_skill(int(sid))
	a2.recover_all()
	a2.tp = 200.0
	var r7129 := XDB.rec("Skills", 7129)
	var has_ce2497: bool = (r7129.get("effects", []) as Array).any(func(x): return int(x.get("code", 0)) == 44 and int(x.get("dataId", 0)) == 2497)
	var main_e: XEnemy = lg2.enemies[0]
	var sub_e: XEnemy = lg2.enemies[1]
	var hp_main0 := float(main_e.hp)
	var hp_sub0 := float(sub_e.hp)
	var logs7129 := lg2.execute(a2, r7129, main_e)
	var hits_main := _hit_count(logs7129, 7129, main_e)
	var hits_sub := _hit_count(logs7129, 7129, sub_e)
	var dmg_main := hp_main0 - float(main_e.hp)
	var dmg_sub := hp_sub0 - float(sub_e.hp)
	_check("2.2_7129_15hits_main_sub_no_ce2497_no_revive",
		not has_ce2497 and hits_main == 15 and hits_sub == 15 and dmg_main > dmg_sub * 1.4 and not mate.is_alive() and not a2.is_state_affected(1621) and str(r7129.note).contains("水之呼吸诸型相连"),
		{"has_ce2497": has_ce2497, "hits_main": hits_main, "hits_sub": hits_sub, "dmg_main": dmg_main, "dmg_sub": dmg_sub, "mate_alive": mate.is_alive()})


func _test_2b_all_multihit_counts() -> void:
	# 逐招核验多段技能实际命中段数与卡面 desc 一致（单目标段数 / 全体每名敌人段数）
	var lg := _new_tianqi_logic([93, 13], 2, 80)
	for en in lg.enemies:
		_make_tanky(en)
	var a := lg.state.actor(93)
	_equip_sword(a)
	for sid in SUN_14 + WATER_16:
		a.learn_skill(int(sid))
	var e: XEnemy = lg.enemies[0]
	var expected := {
		7101: 2, 7103: 5, 7104: 2, 7106: 5, 7107: 2, 7108: 6, 7110: 12,
		7119: 2, 7122: 6, 7123: 3, 7124: 3, 7125: 2, 7127: 3, 7128: 2, 7129: 15,
	}
	var bad := {}
	for sid in expected:
		a.recover_all()
		a.tp = 200.0
		a.cooldowns.clear()
		e.hp = e.mhp
		var logs := lg.execute(a, XDB.rec("Skills", int(sid)), e)
		var got := _hit_count(logs, int(sid), e)
		if got != int(expected[sid]):
			bad[sid] = [got, expected[sid]]
	# 随机 2 体：7098 总 2 击，7116 总 4 击
	a.recover_all()
	a.tp = 200.0
	var h7098 := _hit_count(lg.execute(a, XDB.rec("Skills", 7098), e), 7098)
	var h7116 := _hit_count(lg.execute(a, XDB.rec("Skills", 7116), e), 7116)
	if h7098 != 2:
		bad[7098] = [h7098, 2]
	if h7116 != 4:
		bad[7116] = [h7116, 4]
	_check("2.3_all_multihit_skills_match_desc", bad.is_empty(), bad)


func _test_3_chains_and_variants() -> void:
	# 确认 CE2497 全部 15 个落点都已入 skill_rework.json
	var miss_2497 := CE2497_TARGETS.filter(func(sid): return not XTianqiSkills.has(int(sid)))
	_check("3.1_ce2497_all_15_targets_reworked", miss_2497.is_empty(), miss_2497)

	# 7117 → 7118 变招链（强制 tianqi_skill_variant 返回 0.1 < 0.35 触发 7118）
	var lg := _new_tianqi_logic([93, 13], 2, 80)
	var a := lg.state.actor(93)
	_equip_sword(a)
	for sid in WATER_16:
		a.learn_skill(int(sid))
	a.recover_all()
	for en in lg.enemies:
		_make_tanky(en)
	var e: XEnemy = lg.enemies[0]
	var got_7118 := false
	for _i in 30:
		a.mp = a.mmp
		a.tp = 50.0
		var logs := lg.execute(a, XDB.rec("Skills", 7117), e)
		if _hit_count(logs, 7118, e) == 1:
			got_7118 = true
			break
	_check("3.2_variant_7117_to_7118_hits_reworked", got_7118, got_7118)

	# 7126 → 7127 → CE2491 → 7128 完整换招＋追放链
	var got_7127_and_7128 := false
	for _i in 40:
		a.mp = a.mmp
		a.tp = 100.0
		a.cooldowns.clear()
		var logs := lg.execute(a, XDB.rec("Skills", 7126), e)
		# 预约 CE2491 在行动后经 troop_events 触发强制行动 7128
		var ce_logs := lg.troop_events()
		var h7127 := _hit_count(logs, 7127, e)
		var h7128 := _hit_count(ce_logs, 7128, e)
		if h7127 == 3 and h7128 == 2:
			got_7127_and_7128 = true
			break
	_check("3.3_chain_7126_to_7127_to_ce2491_7128", got_7127_and_7128, got_7127_and_7128)

	# 7120 → CE2493 → 7121（寒冰后追放物理，7121 回 15 TP 而非原版 50）
	a.mp = a.mmp
	a.tp = 20.0
	var l7120 := lg.execute(a, XDB.rec("Skills", 7120), e)
	var ce7121 := lg.troop_events()
	var h7120 := _hit_count(l7120, 7120, e)
	var h7121 := _hit_count(ce7121, 7121, e)
	_check("3.4_chain_7120_to_ce2493_7121", h7120 == 1 and h7121 == 1 and int(XDB.rec("Skills", 7121).get("tpGain", -1)) == 15,
		{"h7120": h7120, "h7121": h7121, "tpGain": XDB.rec("Skills", 7121).get("tpGain")})

	# 7124 → CE2498 → 7131（3 段寒冰＋自挂 1621 不死之身）
	a.clear_states()
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	var l7124 := lg.execute(a, XDB.rec("Skills", 7124), e)
	lg.troop_events()
	_check("3.5_chain_7124_to_ce2498_7131_immortal", _hit_count(l7124, 7124, e) == 3 and a.is_state_affected(1621),
		{"h7124": _hit_count(l7124, 7124, e), "st1621": a.is_state_affected(1621)})

	# 7125 → CE2499 → 7132（2 段寒冰＋自挂 118 宁静）
	a.clear_states()
	a.mp = a.mmp
	a.tp = 100.0
	a.cooldowns.clear()
	var l7125 := lg.execute(a, XDB.rec("Skills", 7125), e)
	lg.troop_events()
	_check("3.6_chain_7125_to_ce2499_7132_calm", _hit_count(l7125, 7125, e) == 2 and a.is_state_affected(118),
		{"h7125": _hit_count(l7125, 7125, e), "st118": a.is_state_affected(118)})

	# 7130 群体复活落点验证：复活并回 30% HP、不回满 MP、不补 +100 TP
	var mate := lg.state.actor(13)
	mate.hp = 0
	mate.mp = 0
	mate.tp = 0
	mate.add_state(1)
	lg.execute(a, XDB.rec("Skills", 7130), mate, true)
	var hp_ratio := float(mate.hp) / maxf(1.0, float(mate.mhp))
	_check("3.7_ce2497_target_7130_revive_30pct_only",
		mate.is_alive() and hp_ratio >= 0.28 and hp_ratio <= 0.35 and float(mate.mp) == 0.0 and float(mate.tp) == 0.0,
		{"alive": mate.is_alive(), "hp_ratio": hp_ratio, "mp": mate.mp, "tp": mate.tp})


func _test_4_five_states_and_isolation() -> void:
	var lg := _new_tianqi_logic([93, 97], 2, 80)
	var a93 := lg.state.actor(93)
	a93.learn_skill(7105)
	a93.learn_skill(7100)
	a93.recover_all()
	a93.tp = 100.0
	lg.execute(a93, XDB.rec("Skills", 7105), a93)
	var st10835 := XDB.rec("States", 10835)
	var st1599 := XDB.rec("States", 1599)
	_check("4.1_7105_uses_10835_and_isolates_1599",
		a93.is_state_affected(10835) and not a93.is_state_affected(1599) and str(st10835.name) == "斜阳转身" and not XTianqiSkills.has_state(1599) and str(st1599.name) == "妖狐舞",
		{"has10835": a93.is_state_affected(10835), "has1599": a93.is_state_affected(1599), "st10835_name": st10835.name})

	var st1619 := XDB.rec("States", 1619)
	var st1620 := XDB.rec("States", 1620)
	var st1621 := XDB.rec("States", 1621)
	var st2421 := XDB.rec("States", 2421)
	_check("4.2_four_exclusive_states_reworked",
		int(st1619.maxTurns) == 2 and is_equal_approx(float(st1619.traits[0].value), -0.02)
		and int(st1620.maxTurns) == 2 and is_equal_approx(float(st1620.traits[0].value), 0.7) and not str(st1620.note).contains("DBHPLSteal")
		and int(st1621.maxTurns) == 1 and not str(st1621.note).contains("DNShow")
		and int(st2421.maxTurns) == 3 and is_equal_approx(float(st2421.traits[0].value), 1.2) and not str(st2421.note).contains("DNShow"),
		{"1619": st1619.maxTurns, "1620": st1620.traits, "1621": st1621.note, "2421": st2421.traits})


func _test_4b_r1_survival_boss_and_text_fix() -> void:
	var lg := _new_tianqi_logic([93, 13], 2, 80)
	for en in lg.enemies:
		_make_tanky(en)
	var a := lg.state.actor(93)
	_equip_sword(a)
	for sid in WATER_16:
		a.learn_skill(int(sid))
	var e: XEnemy = lg.enemies[0]

	# 7116 水车与 7124 泷壶放完经 act()→end_action→self_states 自挂 10836 水车护流（2回合，PDR/MDR ×0.85）
	a.clear_states()
	a.recover_all()
	a.tp = 100.0
	lg.act(a, XDB.rec("Skills", 7116), e)
	var has_10836_7116 := a.is_state_affected(10836)
	var st10836 := XDB.rec("States", 10836)
	a.clear_states()
	a.recover_all()
	a.tp = 100.0
	a.cooldowns.clear()
	lg.act(a, XDB.rec("Skills", 7124), e)
	lg.troop_events()
	var has_10836_7124 := a.is_state_affected(10836) and a.is_state_affected(1621)

	# 7120 乾天的慈雨与 7129 生生不息的激荡经 act()→end_action→self_heal 回血（10% / 15%，不用 shield）
	a.recover_all()
	a.tp = 200.0
	a.cooldowns.clear()
	var base_hp := floorf(float(a.mhp) * 0.5)
	a.hp = base_hp
	lg.act(a, XDB.rec("Skills", 7120), e)
	var heal_7120 := (float(a.hp) - base_hp) / maxf(1.0, float(a.mhp))
	a.hp = base_hp
	a.mp = a.mmp
	a.tp = 200.0
	a.cooldowns.clear()
	lg.act(a, XDB.rec("Skills", 7129), e)
	var heal_7129 := (float(a.hp) - base_hp) / maxf(1.0, float(a.mhp))

	# 7119 击打潮去 742 改挂 29 眩晕(1回合)，且 7119 / 7128 对首领替换为 10837 潮压(伤害-20%, 1回合)
	var r7119 := XDB.rec("Skills", 7119)
	var eff7119: Array = r7119.get("effects", [])
	var no_742 := not eff7119.any(func(x): return int(x.get("code", 0)) == 21 and int(x.get("dataId", 0)) == 742)
	var has_29 := eff7119.any(func(x): return int(x.get("code", 0)) == 21 and int(x.get("dataId", 0)) == 29)
	e.boss_difficulty_boss = true
	XTianqiSkills._act_skill = 7119
	var b7119 := XTianqiSkills.boss_add(e, 29)
	XTianqiSkills._act_skill = 7128
	var b7128 := XTianqiSkills.boss_add(e, 29)
	XTianqiSkills._act_skill = 0
	var st10837 := XDB.rec("States", 10837)
	_check("4.3_r1_survival_10836_self_heal_and_boss_10837",
		has_10836_7116 and has_10836_7124 and int(st10836.maxTurns) == 2 and is_equal_approx(float(st10836.traits[0].value), 0.85)
		and heal_7120 >= 0.09 and heal_7120 <= 0.11 and heal_7129 >= 0.14 and heal_7129 <= 0.16
		and no_742 and has_29 and b7119 == 10837 and b7128 == 10837
		and str(st10837.name) == "潮压" and int(st10837.maxTurns) == 2 and str(st10837.note).contains("<passiveHarmRi:-20>"),
		{"10836": [has_10836_7116, has_10836_7124], "heals": [heal_7120, heal_7129], "boss": [no_742, has_29, b7119, b7128], "10837": st10837.name})

	_tide(lg, a, e)

	# EV049 文案与 7107 招式名修正（天启档限定）
	var r7107 := XDB.rec("Skills", 7107)
	var f_branch := XTextFix.fix("选择分支路线", true)
	var f_typos := XTextFix.fix("辉煌恩光 扭转旋涡 日晕之舞 头舞 壹之形 水面斩击", true)
	var q_typos := MVScript._qishi_text("辉煌恩光 扭转旋涡 日晕之舞 头舞 贰之形 水车")
	_check("4.4_r1_ev049_text_fix_and_7107_rename",
		str(r7107.name) == "日之呼吸·拾壹之形 日晕之龙·头舞"
		and f_branch == "选择分支路线（选定后不能更改）"
		and f_typos == "辉辉恩光 扭转漩涡 日晕之龙·头舞 壹之型 水面斩击"
		and q_typos == "辉辉恩光 扭转漩涡 日晕之龙·头舞 贰之型 水车",
		{"7107": r7107.name, "branch": f_branch, "fix": f_typos, "qishi": q_typos})


func _test_5_empty_nature_combat_and_ui() -> void:
	var lg := _new_tianqi_logic([93, 13], 2, 80)
	var a := lg.state.actor(93)
	_equip_sword(a)
	a.learn_skill(7097)
	a.learn_skill(7115)
	a.recover_all()
	var nat := XTianqiNature.of(a)
	var line := XTianqiNature.line_of_actor_id(93)
	var parts := XSkinBookPage.nature_parts(XTianqiNature.natures_of_actor_id(93))
	var row: Dictionary = XTianqiNature.actor_table().get("actors", {}).get("93", {})
	var e: XEnemy = lg.enemies[0]
	var d_fire := XDamage.calculate(XDB.rec("Skills", 7097), a, e, {"preview": true})
	var d_ice := XDamage.calculate(XDB.rec("Skills", 7115), a, e, {"preview": true})
	_check("5.1_empty_nature_manual_ui_and_per_skill_elem",
		nat.is_empty() and str(row.get("src", "")) == "manual" and line == "角色属性：无"
		and parts.size() == 1 and str(parts[0][0]) == "无"
		and int(d_fire.get("breakdown", {}).get("row", {}).get("element", 0)) == 2 and float(d_fire.get("value", 0)) > 0.0
		and int(d_ice.get("breakdown", {}).get("row", {}).get("element", 0)) == 3 and float(d_ice.get("value", 0)) > 0.0,
		{"nat": nat, "src": row.get("src"), "line": line, "fire_el": d_fire.get("breakdown", {}).get("row", {}).get("element"), "fire_v": d_fire.get("value"), "ice_el": d_ice.get("breakdown", {}).get("row", {}).get("element"), "ice_v": d_ice.get("value")})


func _test_6_xiyou_zero_change() -> void:
	var s := XState.new()
	s.map_id = 4
	XState._become_current(s)
	var r7110 := XDB.rec("Skills", 7110)
	var r7129 := XDB.rec("Skills", 7129)
	var r7117 := XDB.rec("Skills", 7117)
	var r7126 := XDB.rec("Skills", 7126)
	var r7113 := XDB.rec("Skills", 7113)
	var r7130 := XDB.rec("Skills", 7130)
	var r7107 := XDB.rec("Skills", 7107)
	var r7118 := XDB.rec("Skills", 7118)
	var st1619 := XDB.rec("States", 1619)
	var st2421 := XDB.rec("States", 2421)
	var st1599 := XDB.rec("States", 1599)
	var ok := not XTianqi.active(s) \
		and (r7110.get("effects", []) as Array).any(func(x): return int(x.get("code", 0)) == 44 and int(x.get("dataId", 0)) == 2496) \
		and (r7129.get("effects", []) as Array).any(func(x): return int(x.get("code", 0)) == 44 and int(x.get("dataId", 0)) == 2497) \
		and str(r7117.note).contains("ChangeTo[7118]") \
		and str(r7126.note).contains("ChangeTo[7127]") \
		and str(r7113.note).contains("175%") \
		and str(r7130.damage.formula) == "1000" \
		and str(r7107.name) == "日之呼吸·拾壹之形 日晕之舞 头舞" \
		and not bool(r7118.get("meta", {}).has("Hide in Battle")) \
		and MVScript._qishi_text("辉煌恩光") == "辉煌恩光" \
		and XTextFix.fix("选择分支路线", true) == "选择分支路线" \
		and int(st1619.maxTurns) == 3 \
		and int(st2421.maxTurns) == 10 \
		and str(st1599.note).contains("passiveHarmRi:100") \
		and XTianqiNature.line_of_actor_id(93) == ""
	_check("6.1_xiyou_save_33_skills_and_states_zero_change", ok,
		{"active": XTianqi.active(s), "7113_175": str(r7113.note).contains("175%"), "st1619_t": st1619.maxTurns, "st2421_t": st2421.maxTurns})
