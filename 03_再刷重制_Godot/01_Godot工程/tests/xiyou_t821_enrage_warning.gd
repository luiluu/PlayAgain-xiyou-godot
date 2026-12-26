extends Node
## 【小A·T821】启封定回合秒杀首领战前一回合醒目警告与状态栏倒计时专项（D436）。
## 覆盖：
## 1. 配置驱动（不写死回合）＋ 与 Troops.json（T203 P1 / T830 P4）首次触发回合与 span=0 一场一次对齐。
## 2. 恶魔城主（218/T203，第 9 回合弹、第 10 回合放完即撤、第 19 回合绝不误弹）＆ 神·金之巨人（960/T830，第 19 回合弹、第 20 回合放完即撤、第 39 回合绝不误弹）。
## 3. 彩蛋秃头男（303/T270）与怨之脑（961/T831，original_opening_hint）不弹此警告。
## 4. 边界：首领已死（预警前死／预警后死即撤）、秒杀被推迟或取消（override 推迟与取消＋敌群页前置开关条件不成立）、读档重进、多首领同场（异回合／同回合异首领／同回合双同号首领）。
## 5. UI 实机：XSkinNoticeLane 醒目警示（warn+urgent 插队、真实时间不受 4x 变速影响、自动战斗可见、位于首领信息区下不挡出手菜单）、XSkinBossStatus 倒计时胶囊与放完撤掉。
## 6. 西游档零差异（T203／T830 均零警告零状态栏标记）＆ 回退开关 ENABLED=false 零变化。

const TestEnv = preload("res://tests/xiyou_test_env.gd")
const TEAM := [1, 2, 8, 9]

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _make_state(tianqi: bool) -> XState:
	var s: XState
	if tianqi:
		s = XTianqi.start_new_game(3, "jianxian", TEAM)
		XTianqi.take_pending()
		for id in TEAM:
			XTianqi._joining = true
			s.add_actor(id)
			XTianqi._joining = false
	else:
		s = XState.new_game(3, 1, [2, 8, 9])
	s.map_id = 4
	XState._become_current(s)
	for a in s.battle_members():
		a.change_level(99)
		a.param_refresh()
		a.recover_all()
	return s


func _make_logic(s: XState, troop_id: int) -> XBattleLogic:
	XState._become_current(s)
	seed(821)
	var lg := XBattleLogic.new()
	lg.level_roll = 0.0
	lg.setup(troop_id, s)
	return lg


func _enrage_logs(logs: Array) -> Array:
	return logs.filter(func(l): return str(l.get("type", "")) == "enrage_warning")


func _advance_to(lg: XBattleLogic, target_turn: int) -> Array:
	var last_enrage := []
	while lg.turn < target_turn:
		lg.start_turn()
		var logs := lg.take_turn_start_logs()
		last_enrage = _enrage_logs(logs)
	return last_enrage


# ---------------- 1. 配置读取与不写死回合 ----------------
func _test_config_driven() -> void:
	var cfg := XTianqiBossEnrage.config()
	_check("cfg.has_983_8203_825_not_8208_2014", cfg.has("983") and cfg.has("8203") and cfg.has("troop_825") and not cfg.has("8208") and not cfg.has("troop_2014"), cfg.keys())
	_check("cfg.once_no_repeat",
		bool(cfg["983"].get("once_per_battle", false)) and not cfg["983"].has("repeat_every")
		and bool(cfg["8203"].get("once_per_battle", false)) and not cfg["8203"].has("repeat_every")
		and bool(cfg["troop_825"].get("once_per_battle", false)) and not cfg["troop_825"].has("repeat_every"), cfg)
	# 动态改配置回合：证明完全从配置读，不写死 9/10
	var s := _make_state(true)
	XTianqiBossEnrage.CONFIG_OVERRIDE = {
		"983": {
			"enemy_ids": [218],
			"name": "魔星降世",
			"trigger_turn": 6,
			"warn_turn": 5,
			"lead_turns": 1,
			"once_per_battle": true,
			"mode": "live_warning",
			"warning_text": "恶魔城主暗召「魔星降世」，下回合将降下绝命一击！",
		}
	}
	XTianqiBossEnrage.TROOP_PAGES_OVERRIDE = []
	var lg := _make_logic(s, 203)
	var e4 := _advance_to(lg, 4)
	var e5 := _advance_to(lg, 5)
	var st5 := XTianqiBossEnrage.status_for(lg, lg.enemies[0])
	XTianqiBossEnrage.CONFIG_OVERRIDE = {}
	XTianqiBossEnrage.TROOP_PAGES_OVERRIDE = null
	_check("cfg.dynamic_turn_not_hardcoded", e4.is_empty() and e5.size() == 1 and int(e5[0].trigger_turn) == 6 and st5.size() == 1 and str(st5[0].badge) == "魔星降世 · 下回合", [e4, e5, st5])


# ---------------- 2. 恶魔城主（218/T203）与神·金之巨人（960/T830）全流程 ----------------
func _test_main_bosses() -> void:
	# 恶魔城主：1~8 不弹；第 9 回合弹；第 10 回合「本回合」；第 10 回合敌群事件放完即撤；第 19 回合（span=0 一场一次）不误弹
	var s1 := _make_state(true)
	var lg1 := _make_logic(s1, 203)
	var boss1: XEnemy = lg1.enemies[0]
	var early1 := 0
	for _i in range(8):
		lg1.start_turn()
		early1 += _enrage_logs(lg1.take_turn_start_logs()).size()
	var st8 := XTianqiBossEnrage.status_for(lg1, boss1)
	lg1.start_turn()  # turn 9
	var w9 := _enrage_logs(lg1.take_turn_start_logs())
	var st9 := XTianqiBossEnrage.status_for(lg1, boss1)
	lg1.start_turn()  # turn 10
	var w10 := _enrage_logs(lg1.take_turn_start_logs())
	var st10_before := XTianqiBossEnrage.status_for(lg1, boss1)
	# 给全员足够血／容错或直接跑完敌群页 T203 P1（让 span=0 落旗）
	lg1.run_events()
	var st10_after := XTianqiBossEnrage.status_for(lg1, boss1)
	# 模拟玩家靠无敌/复活撑过第 10 回合，继续打到第 19/20 回合：绝不再误弹
	for a in lg1.actors:
		a.recover_all()
	var late1 := 0
	for _i in range(11):
		lg1.start_turn()
		late1 += _enrage_logs(lg1.take_turn_start_logs()).size()
	var st21 := XTianqiBossEnrage.status_for(lg1, boss1)
	_check("boss218.early_quiet", early1 == 0 and st8.is_empty(), [early1, st8])
	_check("boss218.turn9_warn_and_badge", w9.size() == 1 and int(w9[0].skill_id) == 983 and int(w9[0].trigger_turn) == 10 and int(w9[0].warn_turn) == 9 and st9.size() == 1 and str(st9[0].badge) == "魔星降世 · 下回合", [w9, st9])
	_check("boss218.turn10_this_turn_then_clear", w10.is_empty() and st10_before.size() == 1 and str(st10_before[0].badge) == "魔星降世 · 本回合" and st10_after.is_empty(), [w10, st10_before, st10_after])
	_check("boss218.once_no_turn19_refire", late1 == 0 and st21.is_empty(), [late1, st21])

	# 神·金之巨人：1~18 不弹；第 19 回合弹；第 20 回合「本回合」；第 20 回合 P4 跑完即撤；第 39 回合绝不误弹
	var s2 := _make_state(true)
	var lg2 := _make_logic(s2, 830)
	var boss2: XEnemy = lg2.enemies[0]
	var early2 := 0
	for _i in range(18):
		lg2.start_turn()
		early2 += _enrage_logs(lg2.take_turn_start_logs()).size()
	var st18 := XTianqiBossEnrage.status_for(lg2, boss2)
	lg2.start_turn()  # turn 19
	var w19 := _enrage_logs(lg2.take_turn_start_logs())
	var st19 := XTianqiBossEnrage.status_for(lg2, boss2)
	lg2.start_turn()  # turn 20
	var w20 := _enrage_logs(lg2.take_turn_start_logs())
	var st20_before := XTianqiBossEnrage.status_for(lg2, boss2)
	lg2.run_events()
	var st20_after := XTianqiBossEnrage.status_for(lg2, boss2)
	for a in lg2.actors:
		a.recover_all()
	var late2 := 0
	for _i in range(21):
		lg2.start_turn()
		late2 += _enrage_logs(lg2.take_turn_start_logs()).size()
	_check("boss960.early_quiet", early2 == 0 and st18.is_empty(), [early2, st18])
	_check("boss960.turn19_warn_and_badge", w19.size() == 1 and int(w19[0].skill_id) == 8203 and int(w19[0].trigger_turn) == 20 and int(w19[0].warn_turn) == 19 and st19.size() == 1 and str(st19[0].badge) == "神·金之陨 · 下回合", [w19, st19])
	_check("boss960.turn20_this_turn_then_clear", w20.is_empty() and st20_before.size() == 1 and str(st20_before[0].badge) == "神·金之陨 · 本回合" and st20_after.is_empty(), [w20, st20_before, st20_after])
	_check("boss960.once_no_turn39_refire", late2 == 0, late2)

	# 圣劫使（935/T825，事件页 P3 第 30 回合全队死亡＋结束）：1~28 不弹；第 29 弹；第 30「本回合」；P3 放完即撤；绝不再弹
	var s3 := _make_state(true)
	var lg3 := _make_logic(s3, 825)
	var boss3: XEnemy = lg3.enemies[0]
	var early3 := 0
	for _i in range(28):
		lg3.start_turn()
		early3 += _enrage_logs(lg3.take_turn_start_logs()).size()
	var st28 := XTianqiBossEnrage.status_for(lg3, boss3)
	lg3.start_turn()  # turn 29
	var w29 := _enrage_logs(lg3.take_turn_start_logs())
	var st29 := XTianqiBossEnrage.status_for(lg3, boss3)
	lg3.start_turn()  # turn 30
	var w30 := _enrage_logs(lg3.take_turn_start_logs())
	var st30_before := XTianqiBossEnrage.status_for(lg3, boss3)
	lg3.run_events()  # 执行 T825 P3（span=0 落旗）
	var st30_after := XTianqiBossEnrage.status_for(lg3, boss3)
	_check("boss935.early_quiet", early3 == 0 and st28.is_empty(), [early3, st28])
	_check("boss935.turn29_warn_and_badge", w29.size() == 1 and str(w29[0].enrage_key) == "troop_825" and int(w29[0].trigger_turn) == 30 and int(w29[0].warn_turn) == 29 and str(w29[0].text).find("灭世雷劫") >= 0 and st29.size() == 1 and str(st29[0].badge) == "灭世雷劫 · 下回合", [w29, st29])
	_check("boss935.turn30_this_turn_then_clear", w30.is_empty() and st30_before.size() == 1 and str(st30_before[0].badge) == "灭世雷劫 · 本回合" and st30_after.is_empty(), [w30, st30_before, st30_after])

	# 雷劫使（933/T823，15 回合自灭）＆ 神劫使（934/T824，30 回合自灭）＆ 朽木白哉初战（2014/T2014，剧情必败）＆ 秃头男（303/T270）＆ 怨之脑（961/T831）：均绝不误报
	var non_enrage_w := {}
	for pair in [[823, 20], [824, 32], [2014, 15], [270, 20], [831, 20]]:
		var lg_x := _make_logic(_make_state(true), int(pair[0]))
		var cnt := 0
		for _i in range(int(pair[1])):
			lg_x.start_turn()
			cnt += _enrage_logs(lg_x.take_turn_start_logs()).size()
		non_enrage_w[int(pair[0])] = cnt
	_check("excluded.survive_story_bald_eye_silent",
		non_enrage_w[823] == 0 and non_enrage_w[824] == 0 and non_enrage_w[2014] == 0 and non_enrage_w[270] == 0 and non_enrage_w[831] == 0, non_enrage_w)


# ---------------- 3. 边界：首领已死、秒杀推迟／取消、读档重进、多首领同场 ----------------
func _test_edge_cases() -> void:
	# 3a. 首领死在预警前（第 8 回合死）→ 第 9 回合不误弹
	var lg_dead1 := _make_logic(_make_state(true), 203)
	_advance_to(lg_dead1, 8)
	lg_dead1.enemies[0].hp = 0
	lg_dead1.enemies[0].add_state(1)
	var w_dead1 := _advance_to(lg_dead1, 9)
	_check("edge.dead_before_warn_no_fire", w_dead1.is_empty() and XTianqiBossEnrage.status_for(lg_dead1, lg_dead1.enemies[0]).is_empty(), w_dead1)

	# 3b. 首领在第 9 回合弹完后死亡 → 状态栏倒计时立刻撤掉
	var lg_dead2 := _make_logic(_make_state(true), 203)
	var w_dead2 := _advance_to(lg_dead2, 9)
	var before_die := XTianqiBossEnrage.status_for(lg_dead2, lg_dead2.enemies[0])
	lg_dead2.enemies[0].hp = 0
	lg_dead2.enemies[0].add_state(1)
	var after_die := XTianqiBossEnrage.status_for(lg_dead2, lg_dead2.enemies[0])
	_check("edge.dead_after_warn_clears_badge", w_dead2.size() == 1 and before_die.size() == 1 and after_die.is_empty(), [before_die, after_die])

	# 3c. 秒杀被推迟（set_override delay_turns=3 → 第 9 不误弹，第 12 弹）
	var lg_delay := _make_logic(_make_state(true), 203)
	XTianqiBossEnrage.set_override(lg_delay, lg_delay.enemies[0], 983, {"delay_turns": 3})
	var w_d9 := _advance_to(lg_delay, 9)
	var st_d9 := XTianqiBossEnrage.status_for(lg_delay, lg_delay.enemies[0])
	var w_d12 := _advance_to(lg_delay, 12)
	var st_d12 := XTianqiBossEnrage.status_for(lg_delay, lg_delay.enemies[0])
	_check("edge.delayed_skip_turn9_fire_turn12", w_d9.is_empty() and st_d9.is_empty() and w_d12.size() == 1 and int(w_d12[0].trigger_turn) == 13 and st_d12.size() == 1, [w_d9, w_d12, st_d12])

	# 3d. 秒杀被取消（预警前取消不弹；预警后取消立刻撤掉状态栏）
	var lg_can1 := _make_logic(_make_state(true), 203)
	XTianqiBossEnrage.set_override(lg_can1, lg_can1.enemies[0], 983, {"cancelled": true})
	var w_c9 := _advance_to(lg_can1, 9)
	var lg_can2 := _make_logic(_make_state(true), 203)
	_advance_to(lg_can2, 9)
	var st_before_cancel := XTianqiBossEnrage.status_for(lg_can2, lg_can2.enemies[0])
	XTianqiBossEnrage.set_override(lg_can2, lg_can2.enemies[0], 983, {"cancelled": true})
	var st_after_cancel := XTianqiBossEnrage.status_for(lg_can2, lg_can2.enemies[0])
	_check("edge.cancelled_no_fire_and_clears_badge", w_c9.is_empty() and st_before_cancel.size() == 1 and st_after_cancel.is_empty(), [w_c9, st_before_cancel, st_after_cancel])

	# 3e. 敌群页前置条件不成立（switchValid 开关关着）→ 第 9 不弹、状态栏空；若弹后条件失效 → 状态栏立刻撤掉
	var s_sw := _make_state(true)
	s_sw.set_switch(999, false)
	var fake_page := {
		"span": 0,
		"conditions": {"turnValid": true, "turnA": 10, "turnB": 10, "turnEnding": false, "switchValid": true, "switchId": 999, "enemyValid": false, "actorValid": false},
		"list": [{"code": 339, "parameters": [0, 0, 983, -2]}],
	}
	XTianqiBossEnrage.TROOP_PAGES_OVERRIDE = [fake_page]
	var lg_sw := _make_logic(s_sw, 203)
	var w_sw9 := _advance_to(lg_sw, 9)
	# 打开开关，推迟到第 20 回合满足 → 第 19 回合应正常弹出
	s_sw.set_switch(999, true)
	var w_sw19 := _advance_to(lg_sw, 19)
	var st_sw19_on := XTianqiBossEnrage.status_for(lg_sw, lg_sw.enemies[0])
	# 弹过之后条件突然失效（开关关掉）→ 状态栏立刻撤掉
	s_sw.set_switch(999, false)
	var st_sw19_off := XTianqiBossEnrage.status_for(lg_sw, lg_sw.enemies[0])
	XTianqiBossEnrage.TROOP_PAGES_OVERRIDE = null
	_check("edge.page_condition_false_blocks_and_clears", w_sw9.is_empty() and w_sw19.size() == 1 and int(w_sw19[0].trigger_turn) == 20 and st_sw19_on.size() == 1 and st_sw19_off.is_empty(), [w_sw9, w_sw19, st_sw19_on, st_sw19_off])

	# 3f. 读档重进：存读档后重新进战 T203，第 9 回合照常触发、不漏弹不残留
	var s_orig := _make_state(true)
	var saved_ok := XSave.save(1)
	var lg_first := _make_logic(s_orig, 203)
	var w_first := _advance_to(lg_first, 9)
	var loaded_ok := XSave.load_slot(1)
	var s_reloaded := XState.current
	var lg_second := _make_logic(s_reloaded, 203)
	var st_reload_t1 := XTianqiBossEnrage.status_for(lg_second, lg_second.enemies[0])
	var w_reload_t9 := _advance_to(lg_second, 9)
	var st_reload_t9 := XTianqiBossEnrage.status_for(lg_second, lg_second.enemies[0])
	_check("edge.reload_reenter_no_leak_no_miss", saved_ok and loaded_ok and w_first.size() == 1 and st_reload_t1.is_empty() and w_reload_t9.size() == 1 and st_reload_t9.size() == 1, [saved_ok, loaded_ok, w_first.size(), st_reload_t1, w_reload_t9.size(), st_reload_t9.size()])

	# 3g. 多首领同场：
	#   (i) 异回合双首领（218 + 960）→ 第 9 只弹 218，第 19 只弹 960
	XTianqiBossEnrage.TROOP_PAGES_OVERRIDE = []
	var s_m1 := _make_state(true)
	var lg_m1 := _make_logic(s_m1, 203)
	var e960 := XEnemy.new()
	e960.setup(960, 3, 0.0)
	lg_m1.enemies.append(e960)
	var wm_t9 := _advance_to(lg_m1, 9)
	var stm_218_t9 := XTianqiBossEnrage.status_for(lg_m1, lg_m1.enemies[0])
	var stm_960_t9 := XTianqiBossEnrage.status_for(lg_m1, e960)
	var wm_t19 := _advance_to(lg_m1, 19)
	var stm_960_t19 := XTianqiBossEnrage.status_for(lg_m1, e960)
	_check("edge.multi_boss_diff_turn", wm_t9.size() == 1 and int(wm_t9[0].enemy_id) == 218 and stm_218_t9.size() == 1 and stm_960_t9.is_empty() and wm_t19.size() == 1 and int(wm_t19[0].enemy_id) == 960 and stm_960_t19.size() == 1, [wm_t9, wm_t19])

	#   (ii) 同回合两只不同首领（218 与 960 均配第 5 回合）→ 第 4 回合同时出 2 条警告，各挂倒计时
	XTianqiBossEnrage.CONFIG_OVERRIDE = {
		"983": {"enemy_ids": [218], "name": "魔星降世", "trigger_turn": 5, "warn_turn": 4, "lead_turns": 1, "once_per_battle": true, "mode": "live_warning", "warning_text": "恶魔城主暗召「魔星降世」，下回合将降下绝命一击！"},
		"8203": {"enemy_ids": [960], "name": "神·金之陨", "trigger_turn": 5, "warn_turn": 4, "lead_turns": 1, "once_per_battle": true, "mode": "live_warning", "warning_text": "神·金之巨人金光骤聚，下回合将降下「神·金之陨」！"},
	}
	var s_m2 := _make_state(true)
	var lg_m2 := _make_logic(s_m2, 203)
	var e960_b := XEnemy.new()
	e960_b.setup(960, 3, 0.0)
	lg_m2.enemies.append(e960_b)
	var wm_same := _advance_to(lg_m2, 4)
	_check("edge.multi_boss_same_turn_both_warn", wm_same.size() == 2 and XTianqiBossEnrage.status_for(lg_m2, lg_m2.enemies[0]).size() == 1 and XTianqiBossEnrage.status_for(lg_m2, e960_b).size() == 1, wm_same)

	#   (iii) 同回合两只同编号首领（218 × 2）→ 弹窗去重只弹 1 条不刷屏，两只各自独立挂倒计时；死一只另一只还在
	XTianqiBossEnrage.CONFIG_OVERRIDE = {}
	var s_m3 := _make_state(true)
	var lg_m3 := _make_logic(s_m3, 203)
	var e218_b := XEnemy.new()
	e218_b.setup(218, 3, 0.0)
	lg_m3.enemies.append(e218_b)
	var wm_dup := _advance_to(lg_m3, 9)
	lg_m3.enemies[0].hp = 0
	lg_m3.enemies[0].add_state(1)
	var st_dup_dead := XTianqiBossEnrage.status_for(lg_m3, lg_m3.enemies[0])
	var st_dup_alive := XTianqiBossEnrage.status_for(lg_m3, e218_b)
	XTianqiBossEnrage.TROOP_PAGES_OVERRIDE = null
	_check("edge.multi_same_boss_dedup_and_independent", wm_dup.size() == 1 and st_dup_dead.is_empty() and st_dup_alive.size() == 1, [wm_dup, st_dup_dead, st_dup_alive])


# ---------------- 4. 实机 UI：提示道警示、不挡菜单、自动战斗＋4x 变速可见、状态栏胶囊 ----------------
func _test_ui_scene() -> void:
	XUiSkin.FORCE = true
	XSkinNoticeLane.reset()
	XSkinNoticeLane.auto_tick = false
	var was_speed := XConfig.battle_speed()
	XConfig.set_battle_speed(4)  # 4x 变速
	var s := _make_state(true)
	var sc := XBattleScene.new()
	sc.setup(203, true, false, XDB.map(5))
	add_child(sc)
	for _i in 900:
		if sc.inputting:
			break
		await get_tree().physics_frame
	# 开启自动战斗标志验证无阻碍
	sc.logic.auto = true
	# 先塞两条普通 toast 进队列，再推秒杀警告，核查 urgent 插队到普通通知之前
	XSkinNoticeLane.push({"kind": "toast", "title": "普通提示一"})
	XSkinNoticeLane.push({"kind": "toast", "title": "普通提示二"})
	sc.logic.turn = 8
	sc.logic.start_turn()
	var t9_logs := _enrage_logs(sc.logic.take_turn_start_logs())
	_check("ui.turn9_log_generated", t9_logs.size() == 1, t9_logs)
	if not t9_logs.is_empty():
		sc._show_enrage_warning(t9_logs[0])
	# 验证 urgent 插在 queue[0]（普通提示二之前），推进完当前条立即亮出秒杀警告
	var queued_first: String = str(XSkinNoticeLane.queue[0].get("kind", "")) if not XSkinNoticeLane.queue.is_empty() else ""
	_check("ui.urgent_jumps_queue", queued_first == "enrage_warning", XSkinNoticeLane.queue)
	var lane := XSkinNoticeLane.existing()
	lane.step(10.0)  # 跳过普通提示一，切到秒杀警告
	lane.step(0.2)
	var showing := XSkinNoticeLane.showing()
	var dur := XSkinNoticeLane.calc_duration(str(showing.get("title", "")), true, 0)
	var chip_rect := Rect2(lane.chip.position, lane.chip.size)
	var boss_rect := sc.boss_info_rect()
	var cmd_rect := Rect2(sc.cmd_win.global_position, sc.cmd_win.size) if sc.cmd_win != null and is_instance_valid(sc.cmd_win) and sc.cmd_win.visible else Rect2()
	var bp := sc.boss_panel as XSkinBossStatus
	var has_enrage_cap := false
	if bp != null:
		bp.refresh(true)
		bp._layout()
		for c in bp.capsules():
			if str(c.get("kind", "")) == "enrage" and str(c.get("text", "")).find("魔星降世") >= 0 and str(c.get("text", "")).find("下回合") >= 0:
				has_enrage_cap = true
	_check("ui.notice_lane_warn_visible_4x_auto",
		str(showing.get("kind", "")) == "enrage_warning" and XSkinNoticeLane.is_warn(showing)
		and lane.chip.visible and dur >= 3.5 and lane.chip.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		[showing, dur, lane.chip.visible, lane.chip.mouse_filter])
	_check("ui.no_overlap_boss_or_menu",
		(not boss_rect.has_area() or chip_rect.position.y >= boss_rect.end.y)
		and (not cmd_rect.has_area() or not chip_rect.intersects(cmd_rect)),
		[chip_rect, boss_rect, cmd_rect])
	_check("ui.boss_status_capsule_shown", has_enrage_cap, bp.capsules() if bp != null else [])

	# P2-1：最上面那位角色在 1280×720 打开 8 行技能列表时，红条绝不压招名；挪不开就暂隐＋冻结倒计时，关列表后接着显示剩余时间，胶囊一直在
	if sc.cmd_win != null and is_instance_valid(sc.cmd_win):
		sc.cmd_win.visible = false
		sc.cmd_win.active = false
	var list_entries := []
	for si in range(8):
		list_entries.append({"text": "测试战技 %d" % (si + 1), "icon": 76, "enabled": true, "reason": "", "skin_costs": [{"text": "MP 10", "color": XUiSkin.MP, "icon": 0}], "target": "敌方单体", "left": "", "desc": "测试说明"})
	var slist := XSkinBattleSkillList.create_list(sc.ui, list_entries, "技能", "MP 50,000　TP 0")
	sc.list_win = slist
	sc._place_near_actor(slist, sc.logic.actors[0], Vector2(16, 16))
	for _f in range(18):
		await get_tree().process_frame
	if bp != null:
		bp.refresh(true)
		bp._layout()
	lane._place()
	var list_rect := Rect2(slist.position, slist.size)
	var chip_with_list := Rect2(lane.chip.position, lane.chip.size)
	var no_cover_list := (not lane.chip.visible) or (not chip_with_list.intersects(list_rect))
	var t_before_pause := lane.t
	lane.step(2.0)  # 若暂隐，倒计时必须冻结不流逝
	var paused_ok := (not lane._menu_paused) or absf(lane.t - t_before_pause) < 1e-6
	var capsule_still_on := bp != null and bp.capsules().any(func(c): return str(c.get("kind", "")) == "enrage")

	# 补项验收：首领信息区（含胶囊与弱抗行）整块在列表下面、列表垫实底、点第 2／3 行（与胶囊／详情／弱抗重叠处）选中招式而不点开「详情」
	var z_ok := bp != null and bp.z_index < slist.z_index and (bp.z_index + bp.detail.z_index) == 11 and XSkinBattleSkillList.OPAQUE_BACK
	_check("ui.boss_panel_under_skill_list", z_ok, [bp.z_index if bp else -1, bp.detail.z_index if bp else -1, slist.z_index, XSkinBattleSkillList.OPAQUE_BACK])
	var bar_global := bp.bar.get_global_rect() if bp != null else Rect2()
	var row1_r := slist.row_rect(1)  # 第 2 行（索引 1）
	var row2_r := slist.row_rect(2)  # 第 3 行（索引 2）
	var hit1_r := row1_r.intersection(bar_global)
	var hit2_r := row2_r.intersection(bar_global)
	# 优先点在第 2 行与 bar 重叠区域的最右侧（「详情 ▾」胶囊区域），确保不会隔着列表点开详情
	var pt1 := Vector2(hit1_r.end.x - 16.0, hit1_r.get_center().y) if hit1_r.has_area() else row1_r.get_center()
	var pt2 := hit2_r.get_center() if hit2_r.has_area() else row2_r.get_center()
	await _real_click(pt1)
	var pick_row2_ok := slist.index == 1 and (bp == null or (not bp.open and not bp.detail.visible))
	await _real_click(pt2)
	var pick_row3_ok := slist.index == 2 and (bp == null or (not bp.open and not bp.detail.visible))
	# 部分相交分支（MOUSE_FILTER_PASS）：把列表右移使其仅盖住 bar 右半（含「详情」），点重叠的第 2 行选招不点开详情；点左外露出的胶囊照常可点
	slist.position.x = bar_global.position.x + bar_global.size.x * 0.45
	if bp != null:
		bp._layout()
	var partial_pass := bp != null and bp.bar.mouse_filter == Control.MOUSE_FILTER_PASS
	var p_hit := slist.row_rect(1).intersection(bar_global)
	await _real_click(p_hit.get_center())
	var partial_pick_ok := slist.index == 1 and (bp == null or not bp.open)
	await _real_click(Vector2(bar_global.position.x + 12.0, bar_global.get_center().y))
	var partial_outside_ok := bp != null and bp.open
	if bp != null and bp.open:
		bp.click_bar()
	_check("ui.click_row2_row3_picks_skill_not_detail",
		hit1_r.has_area() and pick_row2_ok and pick_row3_ok and partial_pass and partial_pick_ok and partial_outside_ok,
		[hit1_r, hit2_r, slist.index, bp.open if bp else false, partial_pass, partial_pick_ok, partial_outside_ok])

	# 列表挪到不与首领信息区相交的位置：首领信息区照常可点
	slist.position.y = 320.0
	if bp != null:
		bp._layout()
	var non_overlap_stop := bp != null and bp.bar.mouse_filter == Control.MOUSE_FILTER_STOP
	await _real_click(bp.bar.get_global_rect().get_center())
	var non_overlap_open := bp != null and bp.open
	if bp != null and bp.open:
		bp.click_bar()
	_check("ui.non_overlap_list_keeps_boss_panel", non_overlap_stop and non_overlap_open, [non_overlap_stop, non_overlap_open])

	# 物品列表同样压过首领信息区、不穿透点到详情
	sc.list_win = null
	slist.queue_free()
	await get_tree().process_frame
	var item_entries := []
	for ii in range(8):
		item_entries.append({"text": "测试物品 %d" % (ii + 1), "icon": 176, "enabled": true, "reason": "", "skin_costs": [{"text": "×5", "color": XUiSkin.TEXT_2, "icon": 0}], "target": "我方单体", "left": "剩 5", "desc": "物品说明"})
	var ilist := XSkinBattle.list(sc.ui, item_entries, 330.0, true, sc.logic.actors[0], "物品")
	sc.list_win = ilist
	sc._place_near_actor(ilist, sc.logic.actors[0], Vector2(16, 16))
	for _f in range(18):
		await get_tree().process_frame
	if bp != null:
		bp._layout()
	var item_hit1 := (ilist as XSkinBattleSkillList).row_rect(1).intersection(bp.bar.get_global_rect())
	var ipt1 := Vector2(item_hit1.end.x - 16.0, item_hit1.get_center().y) if item_hit1.has_area() else (ilist as XSkinBattleSkillList).row_rect(1).get_center()
	await _real_click(ipt1)
	var item_ok := ilist.index == 1 and (bp == null or not bp.open)
	_check("ui.item_list_also_blocks_detail", item_hit1.has_area() and item_ok, [item_hit1, ilist.index, bp.open if bp else false])

	# 关闭列表后红条立现并恢复倒计时，首领状态栏立刻恢复可点且倒计时胶囊仍在
	sc.list_win = null
	ilist.queue_free()
	await get_tree().process_frame
	if bp != null:
		bp._layout()
	lane.step(0.1)
	var resumed_ok := lane.chip.visible and not lane._menu_paused and str(XSkinNoticeLane.showing().get("kind", "")) == "enrage_warning" and lane.t > t_before_pause
	var bp_restored_stop := bp != null and bp.bar.mouse_filter == Control.MOUSE_FILTER_STOP and bp.capsules().any(func(c): return str(c.get("kind", "")) == "enrage")
	await _real_click(bp.bar.get_global_rect().get_center())
	var bp_restored_click := bp != null and bp.open
	if bp != null and bp.open:
		bp.click_bar()
	_check("ui.p21_skill_list_no_cover_pause_resume", no_cover_list and paused_ok and capsule_still_on and resumed_ok,
		[no_cover_list, paused_ok, capsule_still_on, resumed_ok, list_rect, chip_with_list, lane.t, t_before_pause])
	_check("ui.close_list_restores_boss_panel_click", bp_restored_stop and bp_restored_click, [bp_restored_stop, bp_restored_click])

	# 离战自动清理 enrage_warning，读档重进零残留
	sc.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	_check("ui.exit_battle_clears_notice", str(XSkinNoticeLane.showing().get("kind", "")) != "enrage_warning", XSkinNoticeLane.showing())
	XConfig.set_battle_speed(was_speed)
	XSkinNoticeLane.auto_tick = true
	XSkinNoticeLane.reset()
	XUiSkin.FORCE = false


func _real_click(global_pos: Vector2) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		ev.position = global_pos
		ev.global_position = global_pos
		get_viewport().push_input(ev, true)
		await get_tree().process_frame


# ---------------- 5. 西游档零差异 ＆ 回退开关关闭零变化 ----------------
func _test_xiyou_and_switch() -> void:
	for tid in [203, 830, 825]:
		var xs := _make_state(false)
		var lg_on := _make_logic(xs, tid)
		var w_on := 0
		for _i in range(30):
			lg_on.start_turn()
			w_on += _enrage_logs(lg_on.take_turn_start_logs()).size()
		var st_on := XTianqiBossEnrage.status_for(lg_on, lg_on.enemies[0])
		_check("xiyou.T%d_zero_warning_and_badge" % tid, w_on == 0 and st_on.is_empty(), [w_on, st_on])

	# 西游档首领状态面板与列表零变动（不走 XSkinBossStatus / XSkinBattleSkillList）
	var xy_st := _make_state(false)
	XUiSkin.FORCE = false
	var xy_hp := XSkinBattle.boss_hp()
	var xy_bp := XSkinBattle.boss_panel(xy_hp)
	add_child(xy_bp)
	var xy_holder := Control.new()
	add_child(xy_holder)
	var xy_lw := XSkinBattle.list(xy_holder, [{"text": "攻击", "icon": 0, "enabled": true}], 450.0, false, xy_st.actor(xy_st.party[0]), "技能")
	var xy_ui_ok := not XSkinBattle.on() and not (xy_bp is XSkinBossStatus) and xy_bp.z_index == 11 and xy_bp.bar.mouse_filter == Control.MOUSE_FILTER_STOP and not (xy_lw is XSkinBattleSkillList)
	_check("xiyou.boss_panel_and_list_untouched", xy_ui_ok, [XSkinBattle.on(), xy_bp is XSkinBossStatus, xy_bp.z_index, xy_bp.bar.mouse_filter, xy_lw is XSkinBattleSkillList])
	xy_bp.queue_free()
	xy_hp.free()  # 没挂进树，不放会在退出时报资源没释放
	xy_holder.queue_free()

	# 启封关回退开关 ENABLED = false：零警告零标记
	XTianqiBossEnrage.ENABLED = false
	var ts := _make_state(true)
	var lg_off := _make_logic(ts, 203)
	var w_off := _advance_to(lg_off, 9)
	var st_off := XTianqiBossEnrage.status_for(lg_off, lg_off.enemies[0])
	XTianqiBossEnrage.ENABLED = true
	_check("switch.disabled_zero_warning_and_badge", w_off.is_empty() and st_off.is_empty(), [w_off, st_off])

	# P3-2：同种子开关前后战斗逐字一致（从同一存档快照开战，固定 random_master 与 battle_serial：
	# 西游档全日志＋快照完全一致；启封档除 enrage_warning 外全部结算日志＋快照＋随机游标逐字一致）
	var xy_base := _make_state(false)
	xy_base.random_master = "8210100000000001"
	xy_base.battle_serial = 0
	XSave.save(2)
	var xy_off := _run_seeded_battle(2, false)
	var xy_on := _run_seeded_battle(2, true)
	_check("p32.same_seed_xiyou_exact_match", xy_off == xy_on, [xy_off.length(), xy_on.length()])
	var tq_base := _make_state(true)
	tq_base.random_master = "8210100000000001"
	tq_base.battle_serial = 0
	XSave.save(3)
	var tq_off := _run_seeded_battle(3, false)
	var tq_on := _run_seeded_battle(3, true)
	_check("p32.same_seed_tianqi_exact_match", tq_off == tq_on, [tq_off.length(), tq_on.length()])


func _run_seeded_battle(slot: int, enrage_on: bool) -> String:
	XTianqiBossEnrage.ENABLED = enrage_on
	XSave.load_slot(slot)
	var s := XState.current
	s.random_master = "8210100000000001"
	s.battle_serial = 0
	seed(82101)
	var lg := _make_logic(s, 203)
	var lines: Array = []
	var atk := XDB.rec("Skills", 1)
	for _t in range(10):
		lg.start_turn()
		for l in lg.take_turn_start_logs():
			if str(l.get("type", "")) == "enrage_warning":
				continue
			lines.append(JSON.stringify(l))
		if not lg.is_over() and lg.actors[0].is_alive() and lg.enemies[0].is_alive():
			var act_logs := lg.act(lg.actors[0], atk, lg.enemies[0])
			for al in act_logs:
				lines.append(str(al.get("type", "")) + ":" + str(al.get("hp", "")) + ":" + str(al.get("mp", "")))
		for el in lg.run_events():
			lines.append("ev:" + str(el.get("type", "")) + ":" + str(el.get("hp", "")))
	var snap := []
	for a in lg.actors:
		snap.append([a.actor_id, a.hp, a.mp, a.tp, a.state_ids.duplicate()])
	for e in lg.enemies:
		snap.append([e.enemy_id, e.hp, e.mp, e.tp, e.state_ids.duplicate()])
	lines.append("SNAP:" + JSON.stringify(snap))
	lines.append("RNG:" + str(lg._rule().draws))
	XTianqiBossEnrage.ENABLED = true
	return "\n".join(lines)


func _run() -> void:
	TestEnv.isolate("xiyou_t821_enrage_warning")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XMessageBox.auto = true
	MVInterpreter.fixed_random = 0.5
	XEnemy.force_roll = 100.0
	var was_en := XTianqiBossEnrage.ENABLED
	_test_config_driven()
	_test_main_bosses()
	_test_edge_cases()
	await _test_ui_scene()
	_test_xiyou_and_switch()
	XTianqiBossEnrage.ENABLED = was_en
	XTianqiBossEnrage.CONFIG_OVERRIDE = {}
	XTianqiBossEnrage.TROOP_PAGES_OVERRIDE = null
	XEnemy.force_roll = -1.0
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", r.detail)
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
