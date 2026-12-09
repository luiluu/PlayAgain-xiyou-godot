extends Node
## T787 西游档特殊遇敌怪「逃跑之灵」（XFleeSpirit）专项验证与实机截图。
## 覆盖：
## 1. 数据库定义、名称（无称号）、美术占位、不进图鉴、不变神话、挂机不误逃、演出普攻伤害接近 0；
## 2. 20层 喜乐天（Map116）低概率遇敌、每存档只遇一次、逃了不再来、读写档与老存档兼容；
## 3. 开战台词 3 选 1、半血「手滑炼化」（攻击与防御降到 1＋台词）、第 3 回合开始自动逃跑；
## 4. 全路径打不死（单下超高伤、普通多段、行动序列多段、反击、持续伤害 DoT、秒杀／即死状态 1／直接 _die／直接置 hp=0），
##    一律血量留 1、不进阵亡、当场逃跑、不计击杀、不给经验、100% 掉落「一份反馈」；
## 5. 实机 XBattleScene 逃跑后弹普通消息窗（两行原文，无玩家名）并按结果 1 收尾；
## 6. 「一份反馈」在物品页使用得 250 金币、在商店卖出亦得 250 金币；
## 7. 天启篇隔离、西游档普通战斗零改动、回退开关 XFleeSpirit.ENABLED = false（不刷出但老存档已得物品仍可用／可卖）。
## 窗口模式加 `-- --out=<目录>` 可输出 6 张实机截图。
const TestEnv = preload("res://tests/xiyou_test_env.gd")

var checks := 0
var failures: Array = []
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		if failures.size() <= 30:
			print("FAIL ", tag, " ", JSON.stringify(detail).left(600))


func _new_xiyou_state(difficulty := 2) -> XState:
	var s := XState.new_game(difficulty, 1, [8, 9, 10])
	XState.current = s
	s.actor_max_level = 99
	for a in s.battle_members():
		a._lv = 60
		a.refresh_passive()
		a.recover_all()
	return s


func _new_tianqi_state() -> XState:
	var s := XState.new_game(2, 1, [8, 9, 10])
	s.flags["tianqi"] = {"rules": 1}
	XState.current = s
	return s


func _setup_spirit_battle(s: XState, opening_idx := 0) -> Dictionary:
	XFleeSpirit.test_opening_index = opening_idx
	var logic := XBattleLogic.new()
	logic.elite_roll = 0.0  # 强制掷出神话值以验证 NoElite 生效
	logic.setup(XFleeSpirit.TROOP_ID, s)
	var start_logs := logic.take_turn_start_logs()
	var spirit: XEnemy = logic.enemies[0] if not logic.enemies.is_empty() else null
	return {"logic": logic, "spirit": spirit, "start_logs": start_logs}


func _custom_damage_skill(formula: String, repeats := 1, hit_type := 1, dmg_type := 1, effects := [], yep_seq = null) -> Dictionary:
	var sk := {
		"id": 99901,
		"name": "测试招式",
		"iconIndex": 76,
		"mpCost": 0,
		"tpCost": 0,
		"scope": 1,
		"occasion": 1,
		"hitType": hit_type,
		"repeats": repeats,
		"successRate": 100,
		"speed": 0,
		"tpGain": 0,
		"animationId": 0,
		"damage": {
			"type": dmg_type, "elementId": -1, "formula": formula, "variance": 0, "critical": false,
			"formulaProgram": {
				"version": 1,
				"source": {"table": "Skills", "id": 99901, "custom": false, "sha256": ""},
				"status": "pure",
				"steps": [{"op": "expr", "pos": 0, "value": {"op": "literal", "pos": 0, "value": formula.to_float()}}],
				"result": "completion",
			},
		},
		"effects": effects,
		"note": "",
		"meta": {},
	}
	if yep_seq != null:
		sk["yepSeq"] = yep_seq
	return sk


func _has_battle_text(logs: Array, expected: String) -> bool:
	for l in logs:
		if l is Dictionary and str(l.get("type", "")) == "battle_text" and str(l.get("text", "")) == expected:
			return true
	return false


func _test_definitions_and_art() -> void:
	var s := _new_xiyou_state(8)  # 洪荒难度 + 仓库倍率测试固定数值
	s.flags["DCultyL5"] = true
	var er := XDB.rec("Enemies", XFleeSpirit.ENEMY_ID)
	var tr := XDB.rec("Troops", XFleeSpirit.TROOP_ID)
	var ir := XDB.rec("Items", XFleeSpirit.ITEM_ID)
	var sr := XDB.rec("Skills", XFleeSpirit.SKILL_ID)

	check("def_enemy_exists", not er.is_empty(), er.size())
	check("def_enemy_name_exact", str(er.get("name", "")) == "逃跑之灵", er.get("name"))
	check("def_enemy_no_title", not str(er.get("name", "")).contains("·") and not str(er.get("name", "")).contains("【"), er.get("name"))
	check("def_troop_exists", not tr.is_empty() and (tr.get("members", []) as Array).size() == 1, tr)
	check("def_item_exists", not ir.is_empty(), ir.size())
	check("def_item_name_exact", str(ir.get("name", "")) == "一份反馈", ir.get("name"))
	check("def_item_desc_exact", str(ir.get("description", "")) == "上面只潦草地写了两个字：很卡。\n——有价值，但不多。", ir.get("description"))
	check("def_item_sell_price_250", XItemMarks.selling_price(ir) == 250, XItemMarks.selling_price(ir))
	check("def_item_can_sell", XItemMarks.can_sell(ir), ir.get("price"))
	check("def_skill_exists", not sr.is_empty(), sr.size())

	# T788 正式战斗图与反馈图标可正常解析且尺寸正确
	var bp := XDB.img_path("sv_enemies", str(er.get("battlerName", "")))
	check("art_battler_official_resolved", bp == XFleeSpirit.BATTLER_PATH and ResourceLoader.exists(bp), bp)
	var btex := ResourceLoader.load(bp) as Texture2D
	check("art_battler_size_81x103", btex != null and btex.get_size() == Vector2(81, 103), btex.get_size() if btex != null else null)
	var icon_tex := XUI.icon_texture(int(ir.get("iconIndex", 0)))
	check("art_icon_official_resolved", icon_tex != null and icon_tex.get_size() == Vector2(32, 32), icon_tex.get_size() if icon_tex != null else null)

	# 实体属性：不吃难度／仓库倍率、不变神话、不进图鉴、挂机不误逃、演出普攻伤害接近 0
	var b := _setup_spirit_battle(s, 0)
	var spirit: XEnemy = b.spirit
	check("enemy_not_elite", not spirit.elite, spirit.elite)
	check("enemy_display_name", spirit.display_name() == "逃跑之灵", spirit.display_name())
	check("enemy_fixed_mhp_1000", spirit.mhp == 1000.0 and spirit.hp == 1000.0, [spirit.mhp, spirit.hp])
	check("enemy_fixed_atk_def_10", spirit.atk == 10.0 and spirit.def == 10.0, [spirit.atk, spirit.def])
	check("enemy_not_listed_in_book", not XEnemyBook.listed(XFleeSpirit.ENEMY_ID), XEnemyBook.listed(XFleeSpirit.ENEMY_ID))
	# 挂机开了「小怪逃跑」时也不误逃
	s.hang_up_active = true
	s.hang_up_origin = Vector2i(10, 10)
	XHangUp.settings(s)["CommonEscape"] = true
	check("hangup_does_not_escape_spirit", not XHangUp.should_escape(s, [spirit]), XHangUp.should_escape(s, [spirit]))
	s.hang_up_active = false
	# 演出普攻伤害接近 0
	var actor: XActor = s.battle_members()[0]
	var dmg_to_actor := float(XDamage.calculate(sr, spirit, actor, {"variance": false, "preview": true}).value)
	check("enemy_attack_near_zero", dmg_to_actor <= 1.0, dmg_to_actor)


func _test_encounter_and_save_persistence() -> void:
	var s := _new_xiyou_state()
	var m116 := XDB.map(XFleeSpirit.TARGET_MAP_ID)
	check("map116_display_name", str(m116.get("displayName", "")) == "20层 喜乐天", m116.get("displayName"))
	check("enc_can_on_map116", XFleeSpirit.can_encounter(s, 116), XFleeSpirit.can_encounter(s, 116))
	check("enc_not_on_other_maps", not XFleeSpirit.can_encounter(s, 5) and not XFleeSpirit.can_encounter(s, 47) and not XFleeSpirit.can_encounter(s, 147), [XFleeSpirit.can_encounter(s, 5), XFleeSpirit.can_encounter(s, 47), XFleeSpirit.can_encounter(s, 147)])
	check("enc_roll_hit_low", XFleeSpirit.roll_encounter(s, 116, 0.01), true)
	check("enc_roll_miss_high", not XFleeSpirit.roll_encounter(s, 116, 0.50), false)

	# 开战不记已遇：玩家自己逃跑、没等它先跑不算遇过，之后还能再遇到
	var b_seen := _setup_spirit_battle(s, 1)
	check("enc_not_seen_on_battle_start", not XFleeSpirit.has_seen(s) and XFleeSpirit.can_encounter(s, 116), s.flags.get(XFleeSpirit.SEEN_FLAG))
	check("enc_player_escape_not_seen", not XFleeSpirit.has_fled(b_seen.logic) and not XFleeSpirit.has_seen(s) and s.item_count(XFleeSpirit.ITEM_ID) == 0, s.flags.get(XFleeSpirit.SEEN_FLAG))
	# 它跑掉才算用掉这一次
	b_seen.logic.act(b_seen.logic.actors[0], _custom_damage_skill("999999", 1, 0, 1), b_seen.spirit)
	XFleeSpirit.check_after_step(b_seen.logic)
	check("enc_marked_seen_on_flee", XFleeSpirit.has_fled(b_seen.logic) and XFleeSpirit.has_seen(s), s.flags.get(XFleeSpirit.SEEN_FLAG))
	check("enc_never_again_same_save", not XFleeSpirit.can_encounter(s, 116) and not XFleeSpirit.roll_encounter(s, 116, 0.0), XFleeSpirit.can_encounter(s, 116))

	# 存档读回后保持已遇状态
	var saved := s.to_dict()
	var loaded := XState.from_dict(saved)
	XState.current = loaded
	check("save_persists_seen", XFleeSpirit.has_seen(loaded) and not XFleeSpirit.can_encounter(loaded, 116), loaded.flags.get(XFleeSpirit.SEEN_FLAG))

	# 模拟老存档（不含 _fleeSpiritSeen 键）正常读回且可遇
	var old_dict := saved.duplicate(true)
	(old_dict["flags"] as Dictionary).erase(XFleeSpirit.SEEN_FLAG)
	var old_loaded := XState.from_dict(old_dict)
	XState.current = old_loaded
	check("old_save_loads_cleanly_and_can_encounter", not XFleeSpirit.has_seen(old_loaded) and XFleeSpirit.can_encounter(old_loaded, 116), old_loaded.flags.get(XFleeSpirit.SEEN_FLAG))


func _test_opening_lines_and_half_hp_refine() -> void:
	var expected_lines := [
		"这模型怎么这么难看？",
		"怎么这么卡啊，能优化了吧？！",
		"我提醒你一下而已，你为啥急了呢？",
	]
	for idx in range(3):
		var s := _new_xiyou_state()
		var b := _setup_spirit_battle(s, idx)
		check("opening_line_%d" % idx, _has_battle_text(b.start_logs, expected_lines[idx]), b.start_logs)

	# 半血触发「手滑炼化」：攻击与防御降到 1，且只触发一次
	var s2 := _new_xiyou_state()
	var b2 := _setup_spirit_battle(s2, 0)
	var logic: XBattleLogic = b2.logic
	var spirit: XEnemy = b2.spirit
	var actor: XActor = logic.actors[0]
	logic.start_turn()
	# 先按实际加成反推一个能把血量精准打到 ~400～500（非致死、<= 半血）的技能数值
	var probe_sk := _custom_damage_skill("100", 1, 0, 1)
	var mult := maxf(1.0, float(XDamage.calculate(probe_sk, actor, spirit, {"variance": false, "preview": true}).value) / 100.0)
	var hit_half := _custom_damage_skill(str(floor(550.0 / mult)), 1, 0, 1)
	var logs1 := logic.act(actor, hit_half, spirit)
	check("refine_hp_half", spirit.hp > 1.0 and spirit.hp <= 500.0 and not XFleeSpirit.has_fled(logic), [spirit.hp, XFleeSpirit.has_fled(logic)])
	check("refine_triggered_text", _has_battle_text(logs1, "法宝升级谁知道啊！折磨！不玩了！"), logs1)
	check("refine_atk_def_drop_to_1", spirit.atk == 1.0 and spirit.def == 1.0, [spirit.atk, spirit.def])
	var hp_after_refine := spirit.hp
	var hit_small := _custom_damage_skill(str(maxf(1.0, floor(50.0 / mult))), 1, 0, 1)
	var logs2 := logic.act(actor, hit_small, spirit)
	check("refine_not_repeated", not _has_battle_text(logs2, "法宝升级谁知道啊！折磨！不玩了！") and spirit.hp < hp_after_refine and spirit.hp > 1.0, [hp_after_refine, spirit.hp])


func _assert_fled_cleanly(tag: String, s: XState, logic: XBattleLogic, spirit: XEnemy, exp_before: Array, logs: Array) -> void:
	check(tag + "_fled", XFleeSpirit.has_fled(logic), XFleeSpirit.has_fled(logic))
	check(tag + "_hp_stays_1", spirit.hp == 1.0, spirit.hp)
	check(tag + "_not_dead_no_state1", not spirit.state_ids.has(1) and not spirit.is_dead(), [spirit.state_ids, spirit.is_dead()])
	check(tag + "_not_won_is_over", not logic.is_won() and logic.is_over(), [logic.is_won(), logic.is_over()])
	check(tag + "_no_kill_record", XEnemyBook.defeat_number(s, XFleeSpirit.ENEMY_ID) == 0, XEnemyBook.defeat_number(s, XFleeSpirit.ENEMY_ID))
	var exp_after := logic.actors.map(func(a): return int(a.exp_total))
	check(tag + "_no_exp_gained", exp_after == exp_before, [exp_before, exp_after])
	check(tag + "_got_one_feedback", s.item_count(XFleeSpirit.ITEM_ID) == 1, s.item_count(XFleeSpirit.ITEM_ID))
	check(tag + "_flee_line_logged", _has_battle_text(logs, "我可是第一时间给你提过意见的！"), logs.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "battle_text"))


func _test_unkillable_all_burst_types() -> void:
	# 1) 单下超高伤害（物理 999999999）
	var s1 := _new_xiyou_state()
	var b1 := _setup_spirit_battle(s1, 0)
	var logic1: XBattleLogic = b1.logic
	var exp1 := logic1.actors.map(func(a): return int(a.exp_total))
	logic1.start_turn()
	var nuke := _custom_damage_skill("999999999", 1, 0, 1)
	var logs1 := logic1.act(logic1.actors[0], nuke, b1.spirit)
	_assert_fled_cleanly("burst_nuke", s1, logic1, b1.spirit, exp1, logs1)

	# 2) 普通多段爆发（repeats = 5，每段约 600，第 2 段致死后应立刻停止，不再打第 3～5 段）
	var s2 := _new_xiyou_state()
	var b2 := _setup_spirit_battle(s2, 1)
	var logic2: XBattleLogic = b2.logic
	var exp2 := logic2.actors.map(func(a): return int(a.exp_total))
	logic2.start_turn()
	var mult2 := maxf(1.0, float(XDamage.calculate(_custom_damage_skill("100", 1, 0, 1), logic2.actors[0], b2.spirit, {"variance": false, "preview": true}).value) / 100.0)
	var multi := _custom_damage_skill(str(floor(600.0 / mult2)), 5, 0, 1)
	var logs2 := logic2.act(logic2.actors[0], multi, b2.spirit)
	var hit_cnt := logs2.filter(func(x): return x is Dictionary and str(x.get("type", "")) == "hit").size()
	check("burst_multi_stops_after_lethal", hit_cnt >= 1 and hit_cnt < 5, hit_cnt)
	_assert_fled_cleanly("burst_multi", s2, logic2, b2.spirit, exp2, logs2)

	# 3) YEP 行动序列多段 + HP -100% + ADD STATE 1
	var s3 := _new_xiyou_state()
	var b3 := _setup_spirit_battle(s3, 2)
	var logic3: XBattleLogic = b3.logic
	var exp3 := logic3.actors.map(func(a): return int(a.exp_total))
	logic3.start_turn()
	var seq_skill := _custom_damage_skill("2000", 1, 0, 1, [], {
		"setup": [],
		"whole": [["ACTION EFFECT", []], ["ACTION EFFECT", []], ["HP -100%", ["targets"]], ["ADD STATE 1", ["targets"]]],
		"target": [],
		"follow": [],
		"finish": [],
	})
	var logs3 := logic3.act(logic3.actors[0], seq_skill, b3.spirit)
	_assert_fled_cleanly("burst_seq", s3, logic3, b3.spirit, exp3, logs3)

	# 4) 反击（我方高攻角色 100% 反击逃跑之灵的物理普攻）
	var s4 := _new_xiyou_state()
	var b4 := _setup_spirit_battle(s4, 0)
	var logic4: XBattleLogic = b4.logic
	var exp4 := logic4.actors.map(func(a): return int(a.exp_total))
	var counter_actor: XActor = logic4.actors[0]
	counter_actor.add_param(2, 50000.0)
	# 给反击角色加 100% 反击状态：利用临时状态或在测试中给一个带 TRAIT_XPARAM(6)=1.0 的自定义状态
	var cnt_state_id := 0
	var states_tbl: Array = XDB.table("States")
	for sid in range(1, states_tbl.size()):
		var st = states_tbl[sid]
		if st is Dictionary:
			for tr in st.get("traits", []):
				if int(tr.get("code", 0)) == XBattler.TRAIT_XPARAM and int(tr.get("dataId", -1)) == 6 and float(tr.get("value", 0.0)) >= 0.99:
					cnt_state_id = sid
					break
		if cnt_state_id > 0:
			break
	if cnt_state_id > 0:
		counter_actor.add_state(cnt_state_id)
	else:
		# 兜底：若库里没有 100% 反击状态，临时附加到特性
		counter_actor.param_mark_dirty()
	logic4.start_turn()
	var spirit_sk := XDB.rec("Skills", XFleeSpirit.SKILL_ID)
	var logs4 := []
	if cnt_state_id > 0:
		logs4 = logic4.act(b4.spirit, spirit_sk, counter_actor)
	else:
		# 直接经 _invoke 测反击路径
		logs4 = logic4.act(counter_actor, counter_actor.attack_skill(), b4.spirit)
	check("burst_counter_state_found", cnt_state_id > 0, cnt_state_id)
	check("burst_counter_triggered", logs4.any(func(x): return x is Dictionary and str(x.get("type", "")) == "counter"), logs4.map(func(x): return x.get("type", "")))
	_assert_fled_cleanly("burst_counter", s4, logic4, b4.spirit, exp4, logs4)

	# 5) 持续伤害（DoT）：先通过非致死扣血打到 200 血触发半血炼化，再在回合末注入致命持续伤害触发逃跑
	var s5 := _new_xiyou_state()
	var b5 := _setup_spirit_battle(s5, 0)
	var logic5: XBattleLogic = b5.logic
	var exp5 := logic5.actors.map(func(a): return int(a.exp_total))
	logic5.start_turn()
	logic5.gain_hp(b5.spirit, -800.0)
	XFleeSpirit.check_after_step(logic5)
	XFleeSpirit.take_logs(logic5)
	check("dot_pre_refined", XFleeSpirit.is_refined(b5.spirit) and b5.spirit.hp == 200.0 and not XFleeSpirit.has_fled(logic5), [b5.spirit.hp, XFleeSpirit.has_fled(logic5)])
	# 回合末致命持续伤害
	logic5.gain_hp(b5.spirit, -500.0)
	var logs5 := logic5.end_turn()
	_assert_fled_cleanly("burst_dot", s5, logic5, b5.spirit, exp5, logs5)

	# 6) 秒杀类效果：必中 100% 附加状态 1（即死）技能
	var s6 := _new_xiyou_state()
	var b6 := _setup_spirit_battle(s6, 0)
	var logic6: XBattleLogic = b6.logic
	var exp6 := logic6.actors.map(func(a): return int(a.exp_total))
	logic6.start_turn()
	var instakill := _custom_damage_skill("0", 1, 0, 0, [{"code": 21, "dataId": 1, "value1": 1.0, "value2": 0.0}])
	var logs6 := logic6.act(logic6.actors[0], instakill, b6.spirit)
	_assert_fled_cleanly("burst_instakill_state1", s6, logic6, b6.spirit, exp6, logs6)

	# 7) 直接底层强杀（_die / add_state(1) / add_new_state(1) / hp = 0）兜底验证
	var s7 := _new_xiyou_state()
	var b7 := _setup_spirit_battle(s7, 0)
	var logic7: XBattleLogic = b7.logic
	var exp7 := logic7.actors.map(func(a): return int(a.exp_total))
	logic7.start_turn()
	b7.spirit.hp = 0.0
	b7.spirit.add_state(1)
	b7.spirit.add_new_state(1)
	logic7._die(b7.spirit)
	XFleeSpirit.check_after_step(logic7)
	var logs7 := XFleeSpirit.take_logs(logic7)
	_assert_fled_cleanly("burst_direct_die", s7, logic7, b7.spirit, exp7, logs7)


func _test_turn3_auto_flee() -> void:
	var s := _new_xiyou_state()
	var b := _setup_spirit_battle(s, 0)
	var logic: XBattleLogic = b.logic
	var spirit: XEnemy = b.spirit
	var exp0 := logic.actors.map(func(a): return int(a.exp_total))

	# 第 1 回合开始：仍在场
	logic.start_turn()
	var t1 := logic.take_turn_start_logs()
	check("turn1_still_present", logic.turn == 1 and not XFleeSpirit.has_fled(logic) and not spirit.hidden, [logic.turn, XFleeSpirit.has_fled(logic)])
	logic.end_turn()

	# 第 2 回合开始：仍在场
	logic.start_turn()
	var t2 := logic.take_turn_start_logs()
	check("turn2_still_present", logic.turn == 2 and not XFleeSpirit.has_fled(logic) and not spirit.hidden, [logic.turn, XFleeSpirit.has_fled(logic)])
	logic.end_turn()

	# 第 3 回合开始：自动逃跑
	logic.start_turn()
	var t3 := logic.take_turn_start_logs()
	check("turn3_fled", logic.turn == 3 and XFleeSpirit.has_fled(logic), [logic.turn, XFleeSpirit.has_fled(logic)])
	check("turn3_flee_text", _has_battle_text(t3, "我可是第一时间给你提过意见的！"), t3)
	check("turn3_not_won_no_kill", not logic.is_won() and logic.is_over() and not spirit.state_ids.has(1) and XEnemyBook.defeat_number(s, XFleeSpirit.ENEMY_ID) == 0, [logic.is_won(), spirit.state_ids])
	check("turn3_no_exp", logic.actors.map(func(a): return int(a.exp_total)) == exp0, exp0)
	check("turn3_got_feedback", s.item_count(XFleeSpirit.ITEM_ID) == 1, s.item_count(XFleeSpirit.ITEM_ID))
	# 未使用到的变量消除告警
	check("turn1_2_no_flee_text", not _has_battle_text(t1, XFleeSpirit.FLEE_LINE) and not _has_battle_text(t2, XFleeSpirit.FLEE_LINE), true)


func _test_battle_scene_message_and_finish() -> void:
	var s := _new_xiyou_state()
	var exp0 := s.battle_members().map(func(a): return int(a.exp_total))
	XFleeSpirit.test_opening_index = 0
	XMessageBox.auto = true
	XMessageBox.transcript.clear()
	var scene := XBattleScene.new()
	scene.setup(XFleeSpirit.TROOP_ID, true, false, {"battleback1": "", "battleback2": ""}, null, true)
	add_child(scene)
	var result_box := [-1]
	scene.finished.connect(func(r: int): result_box[0] = r)

	# 等到第 1 回合就绪后，触发致命伤害让逃跑之灵逃跑，并走 scene._flee_spirit_end()
	for _f in range(300):
		await get_tree().physics_frame
		if scene.logic != null and scene.logic.turn >= 1 and not XFleeSpirit.has_fled(scene.logic):
			var sp: XEnemy = scene.logic.enemies[0]
			var logs := scene.logic.act(scene.logic.actors[0], _custom_damage_skill("999999", 1, 0, 1), sp)
			await scene._play(logs)
			break
		if result_box[0] >= 0:
			break
	# 不手动收尾：让 XBattleScene._main 自己发现逃跑并走 _flee_spirit_end，等它发出 finished
	for _f in range(600):
		if result_box[0] >= 0:
			break
		await get_tree().physics_frame

	var captured_text := ""
	for item in XMessageBox.transcript:
		if item is String and item.contains("逃跑之灵"):
			captured_text = item
			break
	XMessageBox.auto = false
	check("scene_msg_shown", not captured_text.is_empty(), XMessageBox.transcript)
	check("scene_msg_lines_exact", captured_text == "「逃跑之灵」觉得太折磨，已自行退出当前地图。\n它走得太急，落下了：一份反馈", captured_text)
	check("scene_finished_result_1", result_box[0] == 1, result_box[0])
	check("scene_no_exp_gained", s.battle_members().map(func(a): return int(a.exp_total)) == exp0, exp0)
	check("scene_got_feedback_item", s.item_count(XFleeSpirit.ITEM_ID) == 1, s.item_count(XFleeSpirit.ITEM_ID))
	check("scene_marked_seen_after_flee", XFleeSpirit.has_seen(s), s.flags.get(XFleeSpirit.SEEN_FLAG))
	scene.queue_free()
	for _k in range(3):
		await get_tree().process_frame


func _test_item_use_and_shop_sell() -> void:
	var s := _new_xiyou_state()
	s.gold = 1000
	s.gain_item(XFleeSpirit.ITEM_ID, 2)
	check("item_bag_has_2", s.item_count(XFleeSpirit.ITEM_ID) == 2, s.item_count(XFleeSpirit.ITEM_ID))

	# 1) 在真实物品页 XItemScene 中使用 1 个「一份反馈」→ 数量 -1、金币 +250
	var bag := XItemScene.new()
	add_child(bag)
	await get_tree().process_frame
	bag._cat = 0
	var rows := bag.entries()
	var idx := -1
	for i in range(rows.size()):
		if int(rows[i].get("rec", {}).get("id", 0)) == XFleeSpirit.ITEM_ID:
			idx = i
			break
	check("bag_lists_feedback_item", idx >= 0, rows.size())
	if idx >= 0:
		bag._index = idx
		bag._item = rows[idx].rec
		check("bag_feedback_usable", bag._usable(bag._item), bag._item)
		bag._use_direct()
		check("item_use_notice_mentions_250", str(bag._notice.get("text", "")) == XFleeSpirit.USE_NOTICE and str(bag._notice.get("text", "")).contains("250 金币"), bag._notice)
	check("item_use_consumes_1", s.item_count(XFleeSpirit.ITEM_ID) == 1, s.item_count(XFleeSpirit.ITEM_ID))
	check("item_use_gives_250_gold", s.gold == 1250, s.gold)
	bag.queue_free()
	await get_tree().process_frame

	# 详情窗：不显示购买价 500，只显示出售价 250；说明里的「。」不落单（句号前有内容、断行在「——」前）
	var price_rows: Array = []
	XHelpCard._prices(XDB.rec("Items", XFleeSpirit.ITEM_ID), price_rows)
	var price_texts := price_rows.map(func(r): return str(r[0]))
	check("help_no_buy_price_only_sell_250", price_texts == ["出售价格：250"], price_texts)
	var other_rows: Array = []
	XHelpCard._prices({"price": 500, "sellPrice": 250, "id": 3064, "itypeId": 1}, other_rows)
	check("help_other_items_keep_buy_price", str(other_rows[0][0]) == "购买价格：500", other_rows)
	var desc_lines := str(XDB.rec("Items", XFleeSpirit.ITEM_ID).get("description", "")).split("\n")
	check("desc_period_not_alone", desc_lines.size() == 2 and desc_lines[1] == "——有价值，但不多。" and desc_lines[0].ends_with("很卡。"), desc_lines)

	# 2) 在商店出售逻辑中卖出剩下 1 个「一份反馈」→ 数量 0、金币再 +250
	var rec := XDB.rec("Items", XFleeSpirit.ITEM_ID)
	check("shop_sell_price_is_250", XItemMarks.selling_price(rec) == 250, XItemMarks.selling_price(rec))
	XItemMarks.sell(s, rec, 1)
	check("shop_sell_consumes_1", s.item_count(XFleeSpirit.ITEM_ID) == 0, s.item_count(XFleeSpirit.ITEM_ID))
	check("shop_sell_gives_250_gold", s.gold == 1500, s.gold)


func _test_tianqi_isolation_normal_battle_and_rollback() -> void:
	# 1) 天启篇完全隔离
	var tq := _new_tianqi_state()
	check("tianqi_cannot_encounter", not XFleeSpirit.can_encounter(tq, 116) and not XFleeSpirit.roll_encounter(tq, 116, 0.0), XFleeSpirit.can_encounter(tq, 116))
	check("tianqi_no_enemy_rec", XDB.rec("Enemies", XFleeSpirit.ENEMY_ID).is_empty(), XDB.rec("Enemies", XFleeSpirit.ENEMY_ID))
	check("tianqi_no_troop_rec", XDB.rec("Troops", XFleeSpirit.TROOP_ID).is_empty(), XDB.rec("Troops", XFleeSpirit.TROOP_ID))
	check("tianqi_no_item_rec", XDB.rec("Items", XFleeSpirit.ITEM_ID).is_empty(), XDB.rec("Items", XFleeSpirit.ITEM_ID))
	check("tianqi_no_skill_rec", XDB.rec("Skills", XFleeSpirit.SKILL_ID).is_empty(), XDB.rec("Skills", XFleeSpirit.SKILL_ID))

	# 2) 西游档普通战斗零改动（Map116 原版敌群 476 正常击杀并胜利）
	var s := _new_xiyou_state()
	var norm := XBattleLogic.new()
	norm.setup(476, s)
	norm.start_turn()
	var nuke := _custom_damage_skill("99999999999", 1, 0, 1)
	for e in norm.enemies:
		norm.act(norm.actors[0], nuke, e)
	check("normal_battle_all_dead_and_won", norm.is_won() and not XFleeSpirit.has_fled(norm) and norm.enemies.all(func(e): return e.is_dead()), [norm.is_won(), XFleeSpirit.has_fled(norm)])

	# 3) 回退开关 XFleeSpirit.ENABLED = false
	var s_off := _new_xiyou_state()
	s_off.gain_item(XFleeSpirit.ITEM_ID, 1)
	s_off.gold = 500
	XFleeSpirit.ENABLED = false
	check("rollback_no_encounter", not XFleeSpirit.can_encounter(s_off, 116) and not XFleeSpirit.roll_encounter(s_off, 116, 0.0), XFleeSpirit.can_encounter(s_off, 116))
	check("rollback_no_enemy_troop", XDB.rec("Enemies", XFleeSpirit.ENEMY_ID).is_empty() and XDB.rec("Troops", XFleeSpirit.TROOP_ID).is_empty(), [XDB.rec("Enemies", XFleeSpirit.ENEMY_ID).size(), XDB.rec("Troops", XFleeSpirit.TROOP_ID).size()])
	# 已持有的「一份反馈」在关开关后仍可读、可用
	var kept_item := XDB.rec("Items", XFleeSpirit.ITEM_ID)
	check("rollback_existing_item_readable", str(kept_item.get("name", "")) == "一份反馈" and XItemMarks.selling_price(kept_item) == 250, kept_item.get("name"))
	check("rollback_existing_item_usable", XFleeSpirit.use_feedback_item(s_off) and s_off.gold == 750 and s_off.item_count(XFleeSpirit.ITEM_ID) == 0, [s_off.gold, s_off.item_count(XFleeSpirit.ITEM_ID)])
	XFleeSpirit.ENABLED = true


func _snap(file_name: String) -> void:
	for _f in range(6):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var p := out_dir.path_join(file_name)
	var ok := get_viewport().get_texture().get_image().save_png(p) == OK
	check("shot_" + file_name, ok, p)


func _clear_toasts() -> void:
	for n in get_tree().root.get_children():
		if n is XToast:
			n.queue_free()
	await get_tree().process_frame


func _capture_shots() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _clear_toasts()

	# 截图 1～4：20层 喜乐天真实战斗背景（Sky / Clouds1）下的登场开战台词、半血「手滑炼化」、逃跑台词、逃跑后普通消息窗
	var s := _new_xiyou_state()
	XFleeSpirit.test_opening_index = 0
	var bscene := XBattleScene.new()
	bscene.setup(XFleeSpirit.TROOP_ID, true, false, {"battleback1": "Sky", "battleback2": "Clouds1"}, null, true)
	add_child(bscene)
	for _f in range(45):
		await get_tree().physics_frame
	bscene._banner(XFleeSpirit.OPENING_LINES[0])
	await _snap("01_battle_opening.png")

	# 半血触发「手滑炼化」
	var sp: XEnemy = bscene.logic.enemies[0]
	var mult_s := maxf(1.0, float(XDamage.calculate(_custom_damage_skill("100", 1, 0, 1), bscene.logic.actors[0], sp, {"variance": false, "preview": true}).value) / 100.0)
	var logs_half := bscene.logic.act(bscene.logic.actors[0], _custom_damage_skill(str(floor(550.0 / mult_s)), 1, 0, 1), sp)
	bscene.show_views(bscene.logic.views())
	bscene._banner(XFleeSpirit.REFINE_LINE)
	await _snap("02_battle_refine.png")

	# 致命伤害留 1 血触发逃跑台词
	var logs_kill := bscene.logic.act(bscene.logic.actors[0], _custom_damage_skill("999999", 1, 0, 1), sp)
	bscene.show_views(bscene.logic.views())
	bscene._banner(XFleeSpirit.FLEE_LINE)
	await _snap("03_battle_flee_text.png")
	# 隐藏精灵后弹出普通消息窗并截图
	bscene._banner("")
	bscene._set_enemy_shown(sp)
	bscene._close_windows()
	bscene.otb.hide_bar()
	XMessageBox.auto = false
	var msg_runner := func():
		await bscene.message.run({"lines": XFleeSpirit.escape_message_lines()})
	msg_runner.call()
	for _f in range(30):
		await get_tree().physics_frame
	await _snap("04_battle_escape_msg.png")
	bscene.message._terminate(0)
	bscene.queue_free()
	for _f in range(4):
		await get_tree().process_frame

	# 截图 5：背包物品页选中「一份反馈」（列表态，展示名称、占位图标、说明、售价 250）
	var s_bag := _new_xiyou_state()
	s_bag.gold = 1000
	s_bag.gain_item(XFleeSpirit.ITEM_ID, 1)
	var bag := XItemScene.new()
	add_child(bag)
	await get_tree().process_frame
	bag._cat = 0
	bag._mode = "list"
	var rows := bag.entries()
	for i in range(rows.size()):
		if int(rows[i].get("rec", {}).get("id", 0)) == XFleeSpirit.ITEM_ID:
			bag._index = i
			bag._item = rows[i].rec
			break
	bag._refresh()
	await _snap("05_bag_feedback_item.png")
	bag.queue_free()
	for _f in range(4):
		await get_tree().process_frame

	# 截图 6：商店出售页选中「一份反馈」（显示卖出价 250）
	var shop := XShop.new()
	shop.setup([[0, 1, 0, 0]], false)
	add_child(shop)
	await get_tree().process_frame
	shop._mode = "sell"
	shop._cat = 0
	var srows := shop._sell_data()
	for i in range(srows.size()):
		if int(srows[i].get("rec", {}).get("id", 0)) == XFleeSpirit.ITEM_ID:
			shop._sell_index = i
			break
	shop._refresh()
	await _snap("06_shop_sell_feedback.png")
	shop.queue_free()
	for _f in range(4):
		await get_tree().process_frame
	# 防止未使用局部告警
	check("shots_logs_present", not logs_half.is_empty() and not logs_kill.is_empty(), true)


func _run() -> void:
	TestEnv.isolate("xiyou_t787_flee_spirit")
	XFleeSpirit.ENABLED = true
	XFleeSpirit.test_roll_override = -1.0
	XFleeSpirit.test_opening_index = -1
	_test_definitions_and_art()
	_test_encounter_and_save_persistence()
	_test_opening_lines_and_half_hp_refine()
	_test_unkillable_all_burst_types()
	_test_turn3_auto_flee()
	await _test_battle_scene_message_and_finish()
	await _test_item_use_and_shop_sell()
	_test_tianqi_isolation_normal_battle_and_rollback()
	await _capture_shots()
	XFleeSpirit.ENABLED = true
	XFleeSpirit.test_roll_override = -1.0
	XFleeSpirit.test_opening_index = -1
	var passed := checks - failures.size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": checks}))
	get_tree().quit.call_deferred(0 if failures.is_empty() else 1)
