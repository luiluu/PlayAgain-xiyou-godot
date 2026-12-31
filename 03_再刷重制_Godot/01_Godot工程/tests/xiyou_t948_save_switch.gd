extends Node
## 【小A·T948】同进程跨档（西游↔启封）切换一致性、全路径（冷启动／新局／读档／换存档位／回标题）与统一切档清理专项。
## 验证：
## 1. T946 最短复现（直开西游 vs 启封→西游，默认开关与关开关两边均逐项一致：六维、状态表、技能表、伤害、HP、随机流位置）。
## 2. 双向往返：西游→启封→西游、启封→西游→启封（覆盖新开局、XSave.load_slot 读档、换存档位、回标题）与直开基线逐项一致。
## 3. 统一切档清理耗时 < 100ms。
## 4. 全部已登记的跨档静态缓存与运行态在切档后均归净（供 反向验证.py 逐条撤掉重置验证必红）。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const SEED_PIN := preload("res://modes/xiyou/core/seed_pin.gd")

var passed := 0
var total := 0
var fails: Array = []


func _check(label: String, ok: bool, detail = "") -> void:
	total += 1
	if ok:
		passed += 1
	else:
		fails.append(label)
		print("FAIL ", label, " ", str(detail).left(500))


func _same(a, b) -> bool:
	return JSON.stringify(a) == JSON.stringify(b)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var kit := Kit.new("xiyou_t948_save_switch")
	# 1. 基线（冷启动直开西游）：必须在任何启封操作之前采一次
	var direct_xy_t946 := _xy_t946_battle(1842, false)
	var direct_xy_t946_2 := _xy_t946_battle(1842, false)
	_check("direct_xy_deterministic", _same(direct_xy_t946, direct_xy_t946_2))
	var direct_xy_auto := _xy_auto_battle()
	# 同时落盘西游档到槽 1，供后续读档／换存档位测试
	var xy_slot_state := _make_xy_slot_state()
	_check("save_xy_slot1", XSave.save(1))
	var direct_xy_from_slot := _battle_on_current_xy()

	# 2. 切到启封，打一场启封战，并落盘启封档到槽 2
	var tq_slot_state := _make_tq_slot_state()
	_check("save_tq_slot2", XSave.save(2))
	var direct_tq_from_slot := _battle_on_current_tq()
	var tq_after_tq := _tq_auto_battle_from_slot(2)
	_check("tq_slot2_deterministic", _same(direct_tq_from_slot, tq_after_tq))

	# 3. T946 最短复现：先启封（含扫描状态表与挂状态）再开西游，默认开关与关开关两边均逐项一致
	_warm_tianqi_battle()
	var after_tq_xy_on := _xy_t946_battle(1842, true)
	var after_tq_xy_off := _xy_t946_battle(1842, false)
	var direct_xy_t946_on := _xy_t946_battle(1842, true)
	_check("t946_tq_to_xy_switches_off_identical", _same(direct_xy_t946, after_tq_xy_off), _first_diff(direct_xy_t946, after_tq_xy_off))
	_check("t946_tq_to_xy_switches_on_identical", _same(direct_xy_t946_on, after_tq_xy_on), _first_diff(direct_xy_t946_on, after_tq_xy_on))
	_check("t946_xy_actor_hp_not_1050", direct_xy_t946.hp_trace[0][0][0] == 450.0 and after_tq_xy_off.hp_trace[0][0][0] == 450.0,
		[direct_xy_t946.hp_trace[0][0][0], after_tq_xy_off.hp_trace[0][0][0]])

	# 4. 双向往返：西游 → 启封 → 西游（新局、读档／换存档位、回标题）
	_warm_tianqi_battle()
	var xy_after_tq_new := _xy_auto_battle()
	_check("roundtrip_xy_tq_xy_new_game", _same(direct_xy_auto, xy_after_tq_new), _first_diff(direct_xy_auto, xy_after_tq_new))

	_check("load_tq_slot2_before_xy", XSave.load_slot(2) and XTianqi.active(XState.current))
	_battle_on_current_tq()
	_check("switch_slot2_tq_to_slot1_xy", XSave.load_slot(1) and not XTianqi.active(XState.current))
	var xy_from_tq_slot := _battle_on_current_xy()
	_check("roundtrip_xy_tq_xy_load_slot", _same(direct_xy_from_slot, xy_from_tq_slot), _first_diff(direct_xy_from_slot, xy_from_tq_slot))

	# 经回标题再读西游档
	_check("load_tq_before_title", XSave.load_slot(2) and XTianqi.active(XState.current))
	_battle_on_current_tq()
	XState._become_current(null)  # 回标题（map_scene.return_to_title / menu._to_title / GameApp.return_to_menu 同入口）
	_check("return_to_title_clears_current", XState.current == null and not XTextFix.tq_on())
	_check("load_xy_after_title", XSave.load_slot(1) and not XTianqi.active(XState.current))
	var xy_after_title := _battle_on_current_xy()
	_check("roundtrip_xy_tq_title_xy", _same(direct_xy_from_slot, xy_after_title), _first_diff(direct_xy_from_slot, xy_after_title))

	# 5. 反方向往返：启封 → 西游 → 启封（新局、读档／换存档位、回标题）
	_check("load_xy_slot1_before_tq", XSave.load_slot(1) and not XTianqi.active(XState.current))
	_battle_on_current_xy()
	_check("switch_slot1_xy_to_slot2_tq", XSave.load_slot(2) and XTianqi.active(XState.current))
	var tq_from_xy_slot := _battle_on_current_tq()
	_check("roundtrip_tq_xy_tq_load_slot", _same(direct_tq_from_slot, tq_from_xy_slot), _first_diff(direct_tq_from_slot, tq_from_xy_slot))

	# 经回标题再读启封档
	_check("load_xy_before_title_for_tq", XSave.load_slot(1) and not XTianqi.active(XState.current))
	_battle_on_current_xy()
	XState._become_current(null)
	_check("load_tq_after_title", XSave.load_slot(2) and XTianqi.active(XState.current))
	var tq_after_title := _battle_on_current_tq()
	_check("roundtrip_tq_xy_title_tq", _same(direct_tq_from_slot, tq_after_title), _first_diff(direct_tq_from_slot, tq_after_title))

	# 新开启封局（经西游后再 XTianqi.start_new_game）
	XState.new_game(3, 8, [9])
	SEED_PIN.pin(55555)
	var tq_new1 := _make_tq_slot_state(55555)
	var tq_new1_snap := _battle_on_current_tq()
	XState._become_current(null)
	SEED_PIN.pin(55555)
	var tq_new2 := _make_tq_slot_state(55555)
	var tq_new2_snap := _battle_on_current_tq()
	SEED_PIN.pin(0)
	_check("roundtrip_xy_to_tq_new_game", _same(tq_new1_snap, tq_new2_snap), _first_diff(tq_new1_snap, tq_new2_snap))

	# 6. 实证每一处跨模式真撞键的缓存（跨档后读到的真实业务值必须等于目标档口径）
	_test_cross_mode_cache_values()

	# 7. P2-2 接线硬守卫：from_dict 先清、new_game_blank 先清、跨模式回放还原与 P3-2 外层战斗上下文保护、P3-3 坏档读失败还原
	_test_from_dict_prepare_load()
	_test_new_game_blank_prepare_load()
	_test_battle_replay_restore_and_context()
	_test_corrupt_load_restores_current()

	# 8. 全量静态量归净校验（每条撤掉重置均必红）
	_test_all_listed_statics_reset()

	# 9. 耗时检查（统一切档清理 < 100ms）
	var t0 := Time.get_ticks_usec()
	XState.reset_save_caches()
	var elapsed_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	_check("reset_save_caches_under_100ms", elapsed_ms < 100.0, "elapsed_ms=%.3f" % elapsed_ms)
	print("RESET_SAVE_CACHES_MS=%.3f" % elapsed_ms)

	# 10. P2-2 三处真实回标题／回主菜单入口（同步置空，放收尾避免切场景影响后续步骤）
	var tree := get_tree()
	_test_real_return_to_title_entries(tree)

	# 清理开关和夹具
	XTextFix.set_all(true)
	XTianqiBase.TUNE_T941 = true
	XXufeng.REWORK = true
	XState._become_current(null)
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": total}))
	tree.quit(0 if fails.is_empty() else 1)


func _first_diff(a: Dictionary, b: Dictionary) -> String:
	for k in a:
		if not b.has(k) or not _same(a[k], b[k]):
			return "key=%s A=%s B=%s" % [str(k), str(a[k]).left(200), str(b.get(k)).left(200)]
	for k in b:
		if not a.has(k):
			return "extra_key=%s" % str(k)
	return "same"


func _make_xy_slot_state() -> XState:
	var s := XState.new_game(3, 8, [9, 10, 11])
	s.random_master = XRandomStream.hex64(20261226)
	s.orb_seed = 7319
	s.map_id = 4
	for id in s.party:
		var a: XActor = s.actor(id)
		a.change_level(30)
		a.recover_all()
	return s


func _make_tq_slot_state(pin_seed := 12345) -> XState:
	SEED_PIN.pin(pin_seed)
	var s := Kit.new_game("jianxian", "war", pin_seed)
	SEED_PIN.pin(0)
	s.random_master = XRandomStream.hex64(20261226)
	s.map_id = 4
	for id in s.party:
		var a: XActor = s.actor(id)
		a.keep_unequippable = true
		a.change_level(40)
		a.recover_all()
	return s


func _tq_auto_battle_from_slot(slot: int) -> Dictionary:
	XSave.load_slot(slot)
	return _battle_on_current_tq()


func _warm_tianqi_battle() -> void:
	var s := _make_tq_slot_state()
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	a.change_level(81)
	# 扫描状态表＋挂状态＋开战（完整覆盖 T946 触发路径）
	for sid in [24, 66, 121, 150, 329, 648, 698, 769, 776, 1223, 2291, 2521]:
		var rec := XDB.rec("States", sid)
		XPower.state_params(rec)
		XBattler.state_trait_mask(sid)
		XSideStatus.state_kind(rec, false)
	for sid in [150, 329, 769, 776]:
		a.add_state(sid)
	a.param(3)
	for sid in [150, 329, 769, 776]:
		a.remove_state(sid)
	a.equips[0] = XGear.template("weapon", 1847)
	a.param_mark_dirty()
	a.refresh_passive()
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000946"))
	lg._battle_start_states()
	var tq_e = lg.enemies.filter(func(x): return not x.hidden)[0]
	for sid in [150, 329, 769, 776]:
		tq_e.add_state(sid)
	tq_e.param(3)
	for _i in 3:
		lg.act(a, a.attack_skill(), tq_e)
		lg.act(tq_e, XDB.rec("Skills", 1), a)
		lg.end_turn()
	lg.end_battle(1)


func _xy_t946_battle(weapon: int, tune_on: bool) -> Dictionary:
	var was_t941 := XTianqiBase.TUNE_T941
	var was_xf := XXufeng.REWORK
	XTianqiBase.TUNE_T941 = tune_on
	XXufeng.REWORK = tune_on
	var s := XState.new_game(3, 8, [9])
	s.random_master = XRandomStream.hex64(20261226)
	s.orb_seed = 7319
	var a: XActor = s.actor(int(s.party[0]))
	a.keep_unequippable = true
	a.change_level(80)
	a.equips[0] = XGear.template("weapon", weapon)
	a.param_mark_dirty()
	a.refresh_passive()
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[17]), s, XBattleRandom.create("0000000000000946"))
	lg._battle_start_states()
	for id in [150, 698]:
		a.add_state(id)
		lg.enemies[0].add_state(id)
	var hp_trace := []
	var acts := []
	for i in 6:
		if a.is_alive() and not lg.alive(lg.enemies).is_empty():
			var logs := lg.act(a, a.attack_skill(), lg.alive(lg.enemies)[0])
			acts.append(["a", i, _dmg_summary(logs)])
		for e in lg.alive(lg.enemies):
			if a.is_alive():
				var logs := lg.act(e, XDB.rec("Skills", 1), a)
				acts.append(["e", i, _dmg_summary(logs)])
		lg.end_turn()
		hp_trace.append((lg.actors + lg.enemies).map(func(b): return [b.hp, b.state_ids.duplicate(), range(8).map(func(x): return b.param(x))]))
	var snap := _battle_snapshot(s, lg, acts)
	snap["hp_trace"] = hp_trace
	lg.end_battle(1)
	XTianqiBase.TUNE_T941 = was_t941
	XXufeng.REWORK = was_xf
	return snap


func _xy_auto_battle() -> Dictionary:
	_make_xy_slot_state()
	return _battle_on_current_xy()


func _battle_on_current_xy() -> Dictionary:
	var s := XState.current
	var lg := XBattleLogic.new()
	lg.setup(2, s, XBattleRandom.create(XRandomStream.hex64(94802)))
	lg.auto = true
	var acts := []
	for r in 4:
		if lg.alive(lg.enemies).is_empty() or lg.alive(lg.actors).is_empty():
			break
		lg.start_turn()
		var guard := 0
		while true:
			var u := lg.next_subject()
			if u == null or lg.alive(lg.enemies).is_empty() or lg.alive(lg.actors).is_empty():
				break
			guard += 1
			if guard > 30:
				break
			var cmd := lg.decide(u)
			if cmd[0] != null:
				var logs := lg.act(u, cmd[0], cmd[1])
				acts.append([r, lg.stable_id(u), int(cmd[0].get("id", 0)), _dmg_summary(logs)])
		lg.end_turn()
	var snap := _battle_snapshot(s, lg, acts)
	lg.end_battle(1)
	return snap


func _battle_on_current_tq() -> Dictionary:
	var s := XState.current
	var lg := XBattleLogic.new()
	lg.setup(int(XGuardianRework.TROOPS[10]), s, XBattleRandom.create(XRandomStream.hex64(94801)))
	lg.auto = true
	var acts := []
	for r in 3:
		if lg.alive(lg.enemies).is_empty() or lg.alive(lg.actors).is_empty():
			break
		lg.start_turn()
		var guard := 0
		while true:
			var u := lg.next_subject()
			if u == null or lg.alive(lg.enemies).is_empty() or lg.alive(lg.actors).is_empty():
				break
			guard += 1
			if guard > 30:
				break
			var cmd := lg.decide(u)
			if cmd[0] != null:
				var logs := lg.act(u, cmd[0], cmd[1])
				acts.append([r, lg.stable_id(u), int(cmd[0].get("id", 0)), _dmg_summary(logs)])
		lg.end_turn()
	var snap := _battle_snapshot(s, lg, acts)
	lg.end_battle(1)
	return snap


func _dmg_summary(logs: Array) -> Array:
	var out := []
	for x in logs:
		if x is Dictionary and (x.has("hp") or x.get("type") in ["damage", "hit", "heal", "miss", "evade", "state"]):
			out.append([x.get("type", ""), x.get("hp", 0), x.get("critical", false), x.get("state", 0)])
	return out


func _battle_snapshot(s: XState, lg: XBattleLogic, acts: Array) -> Dictionary:
	var params := {}
	var skills := {}
	for id in s.party:
		var a: XActor = s.actor(id)
		params[str(id)] = range(8).map(func(i): return a.param(i))
		var sk := []
		for sid in a.skill_ids:
			var rec := XDB.rec("Skills", sid)
			sk.append([sid, str(rec.get("damage", {}).get("formula", "")), int(rec.get("mpCost", 0)), int(rec.get("tpCost", 0)), str(rec.get("note", "")).sha256_text().left(8)])
		skills[str(id)] = sk
	var states := {}
	for sid in [24, 66, 67, 121, 150, 529, 648, 698, 769, 776, 1223, 1656, 2291, 2521]:
		var rec := XDB.rec("States", sid)
		states[str(sid)] = [XPower.state_params(rec), str(rec.get("note", "")).sha256_text().left(8), rec.get("traits", []).size()]
	var enemies := lg.enemies.map(func(e): return [e.enemy_id, range(8).map(func(i): return e.param(i)), e.hp, e.state_ids.duplicate()])
	return {
		"params": params,
		"skills": skills,
		"states": states,
		"enemies": enemies,
		"acts": acts,
		"rng": lg.random.snapshot(),
	}


## 实证每一类真实跨模式撞键缓存：在启封档填热后切西游档（以及西游填热后切启封），结果必须等于目标档口径。
func _test_cross_mode_cache_values() -> void:
	# --- A. 启封填热 → 切西游 ---
	var stq := _make_tq_slot_state()
	var atq: XActor = stq.actor(int(stq.party[0]))
	atq.zhenqi = {"realm": 5, "daofa": {}}

	# 1) XSkillMastery._cache (7191: 0.1 vs 0.15; 10437: level*0.1 vs CodexCat.mastery*0.1)
	var sm_tq_7191 := str(XSkillMastery.data(7191).get("damage", ""))
	var sm_tq_10437 := str(XSkillMastery.data(10437).get("damage", ""))
	# 2) XBattler._state_masks / _state_classes (1223 破虚: mask 0 vs 2097152; 121: class 2 vs 1)
	var mask_tq_1223 := XBattler.state_trait_mask(1223)
	var cls_tq_121 := XBattler.state_class(121)
	# 3) XActor._state_passive_cache (状态 66: false vs true)
	var pas_tq_66 := XActor._state_has_passive(XDB.rec("States", 66))
	# 4) XActor._magic_growth_cache (armor:4544 在 XXufeng.REWORK=false 下同键撞车: atk 0 vs 10)
	XXufeng.REWORK = false
	var mg_tq_4544 := XActor.magic_per_level({"kind": "armor", "base": 4544, "note": str(XDB.rec("Armors", 4544).get("note", "")), "meta": XDB.rec("Armors", 4544).get("meta", {})})
	# 5) XZhenqi._views (10396 道法·连击)
	var zq_tq_10396 := str(XZhenqi.skill_view(XDB.rec("Skills", 10396), atq).get("note", ""))
	# 6) XPower._ref_cache & _gear_cache (weapon 56: 336 vs 50)
	var pw_tq_56 := float(XPower.equipment(XDB.rec("Weapons", 56)).get("total", 0.0))
	# 7) XItemMarks._rewards (Items:151: {2845: 30} vs {2530: 18})
	var rw_tq_151 := XItemMarks.sell_rewards_raw(XDB.rec("Items", 151)).duplicate(true)
	# 8) XSideStatus._kind_cache (1223: 常驻 vs 增益) & _visible_cache (2291: false vs true)
	var sk_tq_1223 := XSideStatus.state_kind(XDB.rec("States", 1223), false)
	var sv_tq_2291 := XSideStatus.visible_state(XDB.rec("States", 2291))
	# 9) XEnemy._names (【超级Boss】瑞丁 在启封被去西游化改名)
	var en_tq_boss := XEnemy.name_color("【超级Boss】瑞丁", 3)
	# 10) P2-1 XCostumes._registry (启封下 15 张换装卡名被去西游化，如亚丝娜／徐凤年／贝吉特／黑崎一护／李逍遥)
	var cos_tq_names := {}
	for st_id in XCostumes.registry():
		cos_tq_names[st_id] = str(XCostumes.registry()[st_id].get("name", ""))

	# 切到西游档
	var sxy := XState.new_game(3, 8, [9])
	var axy: XActor = sxy.actor(int(sxy.party[0]))
	axy.zhenqi = {"realm": 5, "daofa": {}}

	var cos_xy_names := {}
	for st_id in XCostumes.registry():
		cos_xy_names[st_id] = str(XCostumes.registry()[st_id].get("name", ""))
	var cos_diff := 0
	for st_id in cos_xy_names:
		if cos_tq_names.get(st_id, "") != cos_xy_names[st_id]:
			cos_diff += 1
	var xy_name_vals := cos_xy_names.values()
	_check("cache_costumes_registry_names", cos_diff >= 10 and xy_name_vals.any(func(n): return str(n).contains("亚丝娜"))
		and xy_name_vals.any(func(n): return str(n).contains("徐凤年")) and xy_name_vals.any(func(n): return str(n).contains("李逍遥")),
		[cos_diff])

	var sm_xy_7191 := str(XSkillMastery.data(7191).get("damage", ""))
	var sm_xy_10437 := str(XSkillMastery.data(10437).get("damage", ""))
	_check("cache_skill_mastery_7191", sm_tq_7191.contains("0.1") and not sm_tq_7191.contains("0.15") and sm_xy_7191.contains("0.15"), [sm_tq_7191, sm_xy_7191])
	_check("cache_skill_mastery_10437", not sm_tq_10437.contains("CodexCat") and sm_xy_10437.contains("CodexCat"), [sm_tq_10437, sm_xy_10437])

	var mask_xy_1223 := XBattler.state_trait_mask(1223)
	var cls_xy_121 := XBattler.state_class(121)
	_check("cache_state_mask_1223", mask_tq_1223 != mask_xy_1223 and mask_xy_1223 == 2097152, [mask_tq_1223, mask_xy_1223])
	_check("cache_state_class_121", cls_tq_121 != cls_xy_121 and cls_xy_121 == 1, [cls_tq_121, cls_xy_121])

	var pas_xy_66 := XActor._state_has_passive(XDB.rec("States", 66))
	_check("cache_state_passive_66", pas_tq_66 == false and pas_xy_66 == true, [pas_tq_66, pas_xy_66])

	var mg_xy_4544 := XActor.magic_per_level({"kind": "armor", "base": 4544, "note": str(XDB.rec("Armors", 4544).get("note", "")), "meta": XDB.rec("Armors", 4544).get("meta", {})})
	_check("cache_magic_growth_4544", mg_tq_4544[2] == 0.0 and mg_xy_4544[2] == 10.0, [mg_tq_4544, mg_xy_4544])
	XXufeng.REWORK = true

	var zq_xy_10396 := str(XZhenqi.skill_view(XDB.rec("Skills", 10396), axy).get("note", ""))
	_check("cache_zhenqi_views_10396", zq_tq_10396 != zq_xy_10396, [zq_tq_10396.sha256_text().left(8), zq_xy_10396.sha256_text().left(8)])

	var pw_xy_56 := float(XPower.equipment(XDB.rec("Weapons", 56)).get("total", 0.0))
	_check("cache_power_ref_56", absf(pw_tq_56 - pw_xy_56) > 100.0 and pw_xy_56 < 100.0, [pw_tq_56, pw_xy_56])

	var rw_xy_151 := XItemMarks.sell_rewards_raw(XDB.rec("Items", 151)).duplicate(true)
	_check("cache_item_marks_rewards_151", not _same(rw_tq_151, rw_xy_151) and rw_xy_151.buy_items.get(2530, 0) == 18, [rw_tq_151, rw_xy_151])

	var sk_xy_1223 := XSideStatus.state_kind(XDB.rec("States", 1223), false)
	var sv_xy_2291 := XSideStatus.visible_state(XDB.rec("States", 2291))
	_check("cache_side_status_kind_1223", sk_tq_1223 == "常驻" and sk_xy_1223 == "增益", [sk_tq_1223, sk_xy_1223])
	_check("cache_side_status_visible_2291", sv_tq_2291 == false and sv_xy_2291 == true, [sv_tq_2291, sv_xy_2291])

	var en_xy_boss := XEnemy.name_color("【超级Boss】瑞丁", 3)
	_check("cache_enemy_names_color", en_tq_boss != en_xy_boss and en_xy_boss == Color(XEnemy.NAME_COLORS[3]), [en_tq_boss, en_xy_boss])

	# --- B. 西游填热 → 切启封 ---
	var dp_xy_g4 := XTianqiDrop.pool(4).size()
	var dp_xy_g5 := XTianqiDrop.pool(5).size()
	_make_tq_slot_state()
	var dp_tq_g4 := XTianqiDrop.pool(4).size()
	var dp_tq_g5 := XTianqiDrop.pool(5).size()
	_check("cache_tianqi_drop_pool_g4_g5", dp_xy_g4 != dp_tq_g4 and dp_xy_g5 != dp_tq_g5 and dp_tq_g4 == 200 and dp_tq_g5 == 424,
		[[dp_xy_g4, dp_tq_g4], [dp_xy_g5, dp_tq_g5]])

	# --- C. XTextFix 全关（同一 States 底表引用）下，XActor._state_passive_cache 与 XBattler._state_masks 仍必须隔离 ---
	XTextFix.set_all(false)
	_make_tq_slot_state()
	var pas_tq_no_tf := XActor._state_has_passive(XDB.rec("States", 66))
	var mask_tq_no_tf := XBattler.state_trait_mask(1223)
	XState.new_game(3, 8, [9])
	var pas_xy_no_tf := XActor._state_has_passive(XDB.rec("States", 66))
	var mask_xy_no_tf := XBattler.state_trait_mask(1223)
	XTextFix.set_all(true)
	_check("cache_state_passive_same_table", pas_tq_no_tf == false and pas_xy_no_tf == true, [pas_tq_no_tf, pas_xy_no_tf])
	_check("cache_state_mask_same_table", mask_tq_no_tf == 0 and mask_xy_no_tf == 2097152, [mask_tq_no_tf, mask_xy_no_tf])


## 逐项写入哨兵，切档后逐项核对清空（确保列出的每个静态量撤掉重置必红）。
func _test_all_listed_statics_reset() -> void:
	# 1. XBattler & XActor
	XBattler._state_param_cache[999999] = [1.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	XBattler._state_class_table = []
	XBattler._state_classes["sentinel"] = 2
	XBattler._state_masks[999999] = 1
	XBattler._state_counter_init_only[999999] = true
	XBattler._yinyue_2521 = {"sentinel": true}
	XActor._state_passive_table = []
	XActor._state_passive_cache["sentinel"] = true
	var ep_before := XActor._skills_epoch
	XActor._skc_store[999999] = {}
	XActor._skill_replace[999999] = 1
	XActor._hold_on = true
	XActor._hold_store[999999] = [null, null]
	XActor._memo_store[999999] = {}
	XActor._carry[999999] = {}
	XActor._passive_owed = [null]
	XActor._custom_param_cache["sentinel"] = [[], 0.0]
	XActor._magic_growth_cache["sentinel"] = [0.0]
	XActor._absorb_src = []
	XActor._absorb_owners[999999] = [1]
	XActor._absorb_ids[999999] = true

	# 2. 数据库派生缓存
	XSkillMastery._cache[999999] = {"max": 1}
	XZhenqi._views["sentinel"] = {}
	XZhenqi._pojia_views[0.123] = {}
	XPower._gear_cache["sentinel"] = {}
	XPower._actor_cache["sentinel"] = {}
	XPower._ref_cache["sentinel"] = 1.0
	XPowerEnemy._cache[999999] = {}
	XPowerBooks._rates[999999] = {}
	XItemMarks._rewards["sentinel"] = {}
	XItemMarks._proxy["sentinel"] = 1
	XItemMarks._recruit_cache[999999] = 1
	XItemMarks._super_ids = [999999]
	XSideStatus._visible_cache[999999] = true
	XSideStatus._kind_cache[999999] = "增益"
	XEnemy._names["sentinel"] = true
	XEncounterTarget._tier_cache[999999] = 3
	XMagicWeapon._trait_cache["sentinel"] = {}
	XMagicWeapon._learn_cache["sentinel"] = []
	XBattleLogic._after_eval_cache[999999] = [1, -2]
	XAffixAbsorb._views["xg:1"] = {"src": {}}
	XState._difficulty_managed = [999999]
	XState._native_ids_cache["sentinel"] = [1]
	XAdvance._rows = [{"id": 999999}]
	XCostumes._registry[999999] = {"name": "sentinel"}
	XCostumes._ready_flag = true

	# 3. 西游专属改写缓存
	XXufeng._rec_cache["sentinel"] = []
	XRimuru._rec_cache["sentinel"] = []
	XQilinxing._rec_cache["sentinel"] = []
	XXiyouNerf._rec_cache["sentinel"] = []
	XXiyouForgeBooks._rec_cache["sentinel"] = []
	XRaven._rec_cache["sentinel"] = []

	# 4. 选招缓存与共享运行态
	XSmartAI._revive_plan = {"logic": 999, "turn": 5, "targets": {1: true}}
	XDungeon.battle = {"sentinel": true}
	XHonghuang.power_battle = {"sentinel": true}
	XXuanBattle.data = {"sentinel": true}
	XZhenqi.battle = {"sentinel": true}
	XZhenqi.pending_trial = {"sentinel": true}
	XZhenqi.trial_done = {"sentinel": true}
	XZhenqi.pending_scale = {"sentinel": true}
	XSkillNotice._pending[999999] = {}
	XAbyssMerchant.battle = {"sentinel": true}
	XAbyssMerchant.active = true
	XFestRoad.in_road_battle = true
	XFestRoad.battle_streak = 3
	XWeakChallenge.final_battle = true
	XPartySkills._session = {"sentinel": true}
	XShieldLedger._rows[999999] = []
	XEnemyBook._death_counted = [999]
	XEnemyBook._battle_state = weakref(XState.new())
	XEnemyBook._battle_enemies = [null]
	XStateEffects._stack = [{}]
	XStateEffects._reserves = [1]
	XStateEffects._forces = [{}]
	XStateEffects.battle_units = {"sentinel": []}
	XStateEffects.battle_turn = 7
	XStateEffects._counter_turn = {"sentinel": 1}
	XDemonCrown.battle = {"sentinel": true}
	XYunshangOrders.battle_id = "sentinel"

	# 5. 天启篇派生缓存与运行态
	XTianqiSkills._recs[999999] = []
	XTianqiSkills._state_recs[999999] = []
	XTianqiSkills._gear_cache["sentinel"] = []
	XTianqiSkills._actor_trait_cache[999999] = []
	XTianqiSkills._new_recs[999999] = {}
	XTianqiSkills._new_state_recs[999999] = {}
	XTianqiSkills._novice_cache = [{}]
	XTianqiSkills._gear_if[999999] = []
	XTianqiSkills._force_cut[999999] = 1
	XTianqiSkills._mains[999999] = {}
	XTianqiSkills._cur_skill = 999
	XTianqiSkills.foe_view = true
	XTianqiSkills.counter_depth = 2
	XTianqiSecrets._view_cache["sentinel"] = {}
	XTianqiDrop._pool[99] = []
	XTianqiDrop._pool_common[99] = []
	XTianqiDrop._pool_v10["sentinel"] = []
	XTianqiDrop._slot_cache["sentinel"] = {}
	XTianqiDrop._best_rate["2:1"] = 0.5
	XTianqiDrop._best_non_sure_rate["2:1"] = 0.5
	XTianqiGear._drop_pool = [[2, 1]]
	XTianqiGear._eff_cache["xg:1"] = {}
	XTianqiGear._views[999999] = []
	XTianqiGear._efabao_recs["sentinel"] = []
	XTianqiGear._efabao_views["sentinel"] = []
	XTianqiGear._elem_amp_views["sentinel"] = []
	XTianqiGear._xiandao_armor_rec = [{}]
	XTianqiGear._xiandao_state_rec = [{}]
	XTianqiGear._xiandao_views["sentinel"] = []
	XTianqiAttackLine._mag[99] = []
	XTianqiAttackLine._elem[999] = []
	XTianqiStateTip._name_to_id["sentinel"] = 1
	XTianqiFukong._actor_cache[999] = []
	XTianqiFukong._class_cache[999] = {}
	XTianqiFukong._skill_cache[999] = {}
	XTianqiFukong._state_cache[999] = {}
	XTianqiFukong._temp[999] = {}
	XTianqiFukong._pending_counters = [{}]
	XTianqiFukong._opened[999] = true
	XTianqiReid._d[999] = {}
	XTianqiReid._class_cache[999] = {}
	XTianqiReid._actor_cache = [{}]
	XTianqiReid._armor_cache = {"sentinel": true}
	XTianqiSuitFixed._state_648_cache = [{}]
	XTianqiElements._recs["sentinel"] = []
	XTianqiElements._synthetic["sentinel"] = {}
	XTianqiGeneralBooks._recs[999999] = []
	XTianqiGeneralBooks._state_recs[999999] = []
	XTianqiEnemyAI._decided_user = XState.new()
	XTianqiEnemyAI._decided_skill_id = 999
	XTianqiMaSpar.running = true
	XTianqiQiyin.set_current("war")
	XTianqiBrand.pending_event = {"sentinel": true}
	XTianqi._pending = [{"sentinel": true}]
	XTianqiEnemyLine._fight = {"map": 4, "floor": 10}
	XTianqiGojoTrial._pending = 2
	XTianqiHorsemen._pending = "war"
	XTianqiHorsemen._pending_mode = "shadow"
	XTianqiWarAlien._pending = "x"
	XTianqiFamineAlien._pending = "x"
	XTianqiPlagueAlien._pending = "x"
	XTianqiDeathAlien._pending = "x"
	XTianqiQiyinRule._pending = {"sentinel": true}
	XTianqiQiyinDragonRun._pending = {"sentinel": true}
	XTianqiSummit._pending = "x"
	XTianqiSummit._at = 35
	XTianqiSummit._rechallenge = 35
	XTianqiSummit._last = "hongjun"
	XTianqiUnlock.fight = {"sentinel": true}
	XTianqiZhengdaoWipe._pending = {"sentinel": true}
	XTianqiWeakClear._tracking = true
	XTianqiWeakClear._seen = {1: true}
	XTianqiWeakClear._state = XState.new()
	XTianqiSkillText._risen = [1, 2, 3]

	# 触发一次真实切档（走 XState._become_current 统一入口）
	XState._become_current(null)

	# 逐项核对归净
	_check("reset_state_param_cache", XBattler._state_param_cache.is_empty())
	_check("reset_state_class_table", XBattler._state_class_table == null)
	_check("reset_state_classes", XBattler._state_classes.is_empty())
	_check("reset_state_masks", XBattler._state_masks.is_empty())
	_check("reset_state_counter_init_only", XBattler._state_counter_init_only.is_empty())
	_check("reset_yinyue_2521", XBattler._yinyue_2521.is_empty())
	_check("reset_actor_state_passive_table", XActor._state_passive_table == null)
	_check("reset_actor_state_passive_cache", XActor._state_passive_cache.is_empty())
	_check("reset_actor_skills_epoch", XActor._skills_epoch > ep_before)
	_check("reset_actor_skc_store", XActor._skc_store.is_empty())
	_check("reset_actor_skill_replace", XActor._skill_replace.is_empty())
	_check("reset_actor_hold", not XActor._hold_on and XActor._hold_store.is_empty())
	_check("reset_actor_memo_store", XActor._memo_store.is_empty())
	_check("reset_actor_carry", XActor._carry.is_empty())
	_check("reset_actor_passive_owed", XActor._passive_owed.is_empty())
	_check("reset_actor_custom_param_cache", XActor._custom_param_cache.is_empty())
	_check("reset_actor_magic_growth_cache", XActor._magic_growth_cache.is_empty())
	_check("reset_actor_absorb_caches", XActor._absorb_src == null and XActor._absorb_owners.is_empty() and XActor._absorb_ids.is_empty())

	_check("reset_skill_mastery_cache", XSkillMastery._cache.is_empty())
	_check("reset_zhenqi_views", XZhenqi._views.is_empty())
	_check("reset_zhenqi_pojia_views", XZhenqi._pojia_views.is_empty())
	_check("reset_power_caches", XPower._gear_cache.is_empty() and XPower._actor_cache.is_empty() and XPower._ref_cache.is_empty())
	_check("reset_power_enemy_cache", XPowerEnemy._cache.is_empty())
	_check("reset_power_books_rates", XPowerBooks._rates.is_empty())
	_check("reset_item_marks_caches", XItemMarks._rewards.is_empty() and XItemMarks._proxy.is_empty() and XItemMarks._recruit_cache.is_empty() and XItemMarks._super_ids.is_empty())
	_check("reset_side_status_caches", XSideStatus._visible_cache.is_empty() and XSideStatus._kind_cache.is_empty())
	_check("reset_enemy_names", XEnemy._names.is_empty())
	_check("reset_encounter_target_tier_cache", XEncounterTarget._tier_cache.is_empty())
	_check("reset_magic_weapon_caches", XMagicWeapon._trait_cache.is_empty() and XMagicWeapon._learn_cache.is_empty())
	_check("reset_battle_logic_after_eval_cache", XBattleLogic._after_eval_cache.is_empty())
	_check("reset_affix_absorb_views", XAffixAbsorb._views.is_empty())
	_check("reset_xstate_difficulty_caches", XState._difficulty_managed.is_empty() and XState._native_ids_cache.is_empty())
	_check("reset_advance_rows", XAdvance._rows.is_empty())
	_check("reset_costumes_registry", XCostumes._registry.is_empty() and not XCostumes._ready_flag)

	_check("reset_xiyou_rework_caches", XXufeng._rec_cache.is_empty() and XRimuru._rec_cache.is_empty() and XQilinxing._rec_cache.is_empty() and XXiyouNerf._rec_cache.is_empty() and XXiyouForgeBooks._rec_cache.is_empty() and XRaven._rec_cache.is_empty())

	_check("reset_smart_ai_revive_plan", int(XSmartAI._revive_plan.logic) == 0 and int(XSmartAI._revive_plan.turn) == -1 and (XSmartAI._revive_plan.targets as Dictionary).is_empty())
	_check("reset_dungeon_battle", XDungeon.battle.is_empty())
	_check("reset_honghuang_power_battle", XHonghuang.power_battle.is_empty())
	_check("reset_xuan_battle_data", XXuanBattle.data.is_empty())
	_check("reset_zhenqi_battle_pending", XZhenqi.battle.is_empty() and XZhenqi.pending_trial.is_empty() and XZhenqi.trial_done.is_empty() and XZhenqi.pending_scale.is_empty())
	_check("reset_skill_notice", XSkillNotice._pending.is_empty())
	_check("reset_abyss_merchant_battle", XAbyssMerchant.battle.is_empty() and not XAbyssMerchant.active)
	_check("reset_fest_road_battle", not XFestRoad.in_road_battle and XFestRoad.battle_streak == 0)
	_check("reset_weak_challenge_final", XWeakChallenge.final_battle == null)
	_check("reset_party_skills_session", XPartySkills._session.is_empty())
	_check("reset_shield_ledger", XShieldLedger._rows.is_empty())
	_check("reset_enemy_book_battle", XEnemyBook._death_counted.is_empty() and XEnemyBook._battle_state == null and XEnemyBook._battle_enemies.is_empty())
	_check("reset_state_effects_battle", XStateEffects._stack.is_empty() and XStateEffects._reserves.is_empty() and XStateEffects._forces.is_empty() and XStateEffects.battle_units.is_empty() and XStateEffects.battle_turn == 0 and XStateEffects._counter_turn.is_empty())
	_check("reset_demon_crown_battle", XDemonCrown.battle == null)
	_check("reset_yunshang_battle_id", XYunshangOrders.battle_id == "")

	_check("reset_tq_skills_caches", XTianqiSkills._recs.is_empty() and XTianqiSkills._state_recs.is_empty() and XTianqiSkills._gear_cache.is_empty() and XTianqiSkills._actor_trait_cache.is_empty() and XTianqiSkills._new_recs.is_empty() and XTianqiSkills._new_state_recs.is_empty() and XTianqiSkills._novice_cache.is_empty() and XTianqiSkills._gear_if.is_empty() and XTianqiSkills._force_cut.is_empty() and XTianqiSkills._mains.is_empty() and XTianqiSkills._cur_skill == 0 and not XTianqiSkills.foe_view and XTianqiSkills.counter_depth == 0)
	_check("reset_tq_secrets_view_cache", XTianqiSecrets._view_cache.is_empty())
	_check("reset_tq_drop_pools", XTianqiDrop._pool.is_empty() and XTianqiDrop._pool_common.is_empty() and XTianqiDrop._pool_v10.is_empty() and XTianqiDrop._slot_cache.is_empty() and XTianqiDrop._best_rate.is_empty() and XTianqiDrop._best_non_sure_rate.is_empty())
	_check("reset_tq_gear_caches", XTianqiGear._drop_pool.is_empty() and XTianqiGear._eff_cache.is_empty() and XTianqiGear._views.is_empty() and XTianqiGear._efabao_recs.is_empty() and XTianqiGear._efabao_views.is_empty() and XTianqiGear._elem_amp_views.is_empty() and XTianqiGear._xiandao_armor_rec.is_empty() and XTianqiGear._xiandao_state_rec.is_empty() and XTianqiGear._xiandao_views.is_empty())
	_check("reset_tq_attack_line", XTianqiAttackLine._mag.is_empty() and XTianqiAttackLine._elem.is_empty())
	_check("reset_tq_state_tip", XTianqiStateTip._name_to_id.is_empty())
	_check("reset_tq_fukong", XTianqiFukong._actor_cache.is_empty() and XTianqiFukong._class_cache.is_empty() and XTianqiFukong._skill_cache.is_empty() and XTianqiFukong._state_cache.is_empty() and XTianqiFukong._temp.is_empty() and XTianqiFukong._pending_counters.is_empty() and XTianqiFukong._opened.is_empty())
	_check("reset_tq_reid", XTianqiReid._d.is_empty() and XTianqiReid._class_cache.is_empty() and XTianqiReid._actor_cache.is_empty() and XTianqiReid._armor_cache.is_empty())
	_check("reset_tq_suit_fixed_648", XTianqiSuitFixed._state_648_cache.is_empty())
	_check("reset_tq_elements_recs", XTianqiElements._recs.is_empty() and XTianqiElements._synthetic.is_empty())
	_check("reset_tq_general_books_recs", XTianqiGeneralBooks._recs.is_empty() and XTianqiGeneralBooks._state_recs.is_empty())
	_check("reset_tq_enemy_ai", XTianqiEnemyAI._decided_user == null and XTianqiEnemyAI._decided_skill_id == -1)
	_check("reset_tq_ma_spar", not XTianqiMaSpar.running)
	_check("reset_tq_qiyin_current", XTianqiQiyin.current() == "")
	_check("reset_tq_brand_pending", XTianqiBrand.pending_event.is_empty())
	_check("reset_tq_pending", XTianqi._pending.is_empty())
	_check("reset_tq_enemy_line_fight", XTianqiEnemyLine._fight.is_empty())
	_check("reset_tq_gojo_pending", XTianqiGojoTrial._pending == 0)
	_check("reset_tq_horsemen_pending", XTianqiHorsemen._pending == "" and XTianqiHorsemen._pending_mode == "body")
	_check("reset_tq_line_aliens_pending", XTianqiWarAlien._pending == "" and XTianqiFamineAlien._pending == "" and XTianqiPlagueAlien._pending == "" and XTianqiDeathAlien._pending == "")
	_check("reset_tq_qiyin_pending", XTianqiQiyinRule._pending.is_empty() and XTianqiQiyinDragonRun._pending.is_empty())
	_check("reset_tq_summit_pending", [XTianqiSummit._pending, XTianqiSummit._at, XTianqiSummit._rechallenge, XTianqiSummit._last] == ["", 0, 0, ""])
	_check("reset_tq_unlock_fight", XTianqiUnlock.fight.is_empty())
	_check("reset_tq_zhengdao_wipe_pending", XTianqiZhengdaoWipe._pending.is_empty())
	_check("reset_tq_weak_clear", not XTianqiWeakClear._tracking and XTianqiWeakClear._seen.is_empty() and XTianqiWeakClear._state == null)
	_check("reset_tq_skill_text_risen", XTianqiSkillText._risen.is_empty())


## P2-2 ①：验 XState.from_dict 开头的 _prepare_load() 真起作用（在 _become_current 之前的 sync_difficulty_after_load 不会读到旧档脏 _difficulty_managed）
func _test_from_dict_prepare_load() -> void:
	var s_base := XState.new_game(3, 1, [167])
	s_base.actor(1).learn_skill(5547)
	s_base.actor(167).learn_skill(8)
	var d: Dictionary = JSON.parse_string(JSON.stringify(s_base.to_dict()))
	_make_tq_slot_state()
	# 注入旧档脏缓存：包含主角已学的 5547 与要被误删的 8；若 from_dict 开头没跑 _prepare_load()，末尾 _become_current 前的 sync_difficulty_after_load 会按脏表把 167 号的技能 8 永久忘掉
	XState._difficulty_managed = [5547, 8]
	var loaded := XState.from_dict(d)
	_check("wire_from_dict_prepare_load", loaded != null and not XTianqi.active(loaded) and loaded.actor(167).skill_ids.has(8),
		[loaded != null, loaded.actor(167).skill_ids.has(8) if loaded != null else false])


## P2-2 ②：验 XState.new_game_blank 开头的 _prepare_load() 与 flags["tianqi"] 真起作用
func _test_new_game_blank_prepare_load() -> void:
	_make_tq_slot_state()
	# 让 System 表保留测试注入的初始队员 [8]（否则 begin_load(false) 换表会重读空数组），专测 _prepare_load() 是否在 add_actor 前先置空旧启封档
	XTextFix._applied_tq = false
	var sys := XDB.system()
	var orig_members: Array = sys.get("partyMembers", []).duplicate()
	sys["partyMembers"] = [8]
	var s_xy := XState.new_game_blank(false)
	sys["partyMembers"] = orig_members
	XTextFix.sync_mode()
	_check("wire_new_game_blank_xy_prepare_load", not XTianqi.active(s_xy) and not XTextFix.tq_on()
		and s_xy.actor(8).hp == 450.0 and s_xy.actor(8).mhp == 450.0,
		[XTianqi.active(s_xy), XTextFix.tq_on(), s_xy.actor(8).hp, s_xy.actor(8).mhp])
	var s_tq := XState.new_game_blank(true)
	_check("wire_new_game_blank_tq_mode", XTianqi.active(s_tq) and XTextFix.tq_on(), [XTianqi.active(s_tq), XTextFix.tq_on()])


## P2-2 ④ ＋ P3-2：验跨模式 XBattleReplay.replay() 结束后恢复 prior 的模式与缓存，同时保留外层活跃战斗上下文
func _test_battle_replay_restore_and_context() -> void:
	# 录一份合法西游单回合战斗回放
	var s_xy := _make_xy_slot_state()
	var initial_xy: Dictionary = JSON.parse_string(JSON.stringify(s_xy.to_dict()))
	var lg := XBattleLogic.new()
	lg.setup(2, s_xy, XBattleRandom.create(XRandomStream.hex64(94888)))
	lg.auto = true
	var cmds := []
	var logs := []
	lg.start_turn()
	logs.append_array(lg.take_turn_start_logs())
	var u := lg.next_subject()
	if u != null:
		var dec := lg.decide(u)
		var sk = dec[0]
		var tgt = dec[1]
		logs.append_array(lg.act(u, sk, tgt))
		cmds.append({
			"turn": lg.turn,
			"user": lg.stable_id(u),
			"skill": 0 if sk == null else int(sk.id),
			"target": "" if tgt == null else lg.stable_id(tgt),
			"automatic": true,
		})
	var replay_data := XBattleReplay.record(lg, initial_xy, cmds, logs)
	lg.end_battle(1)
	_check("wire_replay_data_valid", XBattleReplay.valid(replay_data))

	# 切到启封档并布置外层战斗上下文哨兵，然后回放西游录像
	var prior_tq := _make_tq_slot_state()
	XFestRoad.battle_streak = 3
	XFestRoad.in_road_battle = true
	XStateEffects.battle_units = {"outer": [1]}
	XStateEffects.battle_turn = 4
	XStateEffects._counter_turn = {"outer": 2}
	XEnemyBook._death_counted = [7]
	XYunshangOrders.battle_id = "outer_b1"
	XDemonCrown.battle = {"outer": true}
	XAbyssMerchant.active = true
	XAbyssMerchant.battle = {"outer": true}
	XShieldLedger._rows[777] = [{"v": 1}]
	XTianqiEnemyLine._fight = {"map": 4, "floor": 9}

	var rep := XBattleReplay.replay(replay_data)
	_check("wire_replay_available", bool(rep.get("available", false)), rep)
	_check("wire_replay_restores_prior_mode", XState.current == prior_tq and XTextFix.tq_on() and XTextFix._applied_tq,
		[XState.current == prior_tq, XTextFix.tq_on(), XTextFix._applied_tq])
	# 若回放结束改回裸赋值 XState.current = prior，sync_mode() 与 reset_save_caches() 均未执行，XDB 表与换装卡名仍残留西游口径
	var cos_after := XCostumes.registry().values().map(func(c): return str(c.get("name", "")))
	var sm_after := str(XSkillMastery.data(7191).get("damage", ""))
	_check("wire_replay_restores_prior_cache", sm_after.contains("0.1") and not sm_after.contains("0.15")
		and not cos_after.any(func(n): return n.contains("李逍遥")),
		[sm_after, cos_after.filter(func(n): return n.contains("李逍遥") or n.contains("客栈小二"))])
	_check("p3_2_replay_preserves_outer_battle_context",
		XFestRoad.battle_streak == 3 and XFestRoad.in_road_battle
		and XStateEffects.battle_units.has("outer") and XStateEffects.battle_turn == 4 and int(XStateEffects._counter_turn.get("outer", 0)) == 2
		and XEnemyBook._death_counted == [7] and XYunshangOrders.battle_id == "outer_b1"
		and XDemonCrown.battle is Dictionary and bool(XDemonCrown.battle.get("outer", false))
		and XAbyssMerchant.active and XAbyssMerchant.battle is Dictionary and bool(XAbyssMerchant.battle.get("outer", false))
		and XShieldLedger._rows.has(777) and int(XTianqiEnemyLine._fight.get("floor", 0)) == 9,
		[XFestRoad.battle_streak, XStateEffects.battle_units, XEnemyBook._death_counted, XYunshangOrders.battle_id, XTianqiEnemyLine._fight])


## P3-3：验坏档（含读到一半才损坏）调用 from_dict 失败时还原原 current 与模式口径，不留空
func _test_corrupt_load_restores_current() -> void:
	var s_xy_src := _make_xy_slot_state()
	var valid_xy: Dictionary = JSON.parse_string(JSON.stringify(s_xy_src.to_dict()))
	var prior_tq := _make_tq_slot_state()
	prior_tq.gold = 98765

	# 1) 顶层缺 actors
	var bad_top := {"difficulty": 3}
	_check("p3_3_bad_top_restores_current", XState.from_dict(bad_top) == null and XState.current == prior_tq and XTextFix.tq_on() and XTextFix._loading_tq == null)

	# 2) 已过 _prepare_load()、建完第 1 个角色后第 2 个角色行损坏（中途失败）
	var bad_mid_actor: Dictionary = valid_xy.duplicate(true)
	var actor_keys: Array = (bad_mid_actor.actors as Dictionary).keys()
	bad_mid_actor.actors[actor_keys[1]] = "corrupt_row"
	_check("p3_3_bad_mid_actor_restores_current",
		XState.from_dict(bad_mid_actor) == null and XState.current == prior_tq and XTianqi.active(XState.current)
		and XTextFix.tq_on() and XTextFix._loading_tq == null and XState.current.gold == 98765,
		[XState.current == prior_tq, XTextFix.tq_on(), XTextFix._loading_tq])

	# 3) 全部角色建完后，后段 selfSwitches 损坏
	var bad_tail: Dictionary = valid_xy.duplicate(true)
	bad_tail["selfSwitches"] = "not_a_dict"
	_check("p3_3_bad_tail_restores_current",
		XState.from_dict(bad_tail) == null and XState.current == prior_tq and XTianqi.active(XState.current)
		and XTextFix.tq_on() and XTextFix._loading_tq == null,
		[XState.current == prior_tq, XTextFix.tq_on(), XTextFix._loading_tq])

	# 4) 反方向：西游档下读半截损坏的启封档，还原回西游档
	var s_tq_src := _make_tq_slot_state()
	var bad_tq: Dictionary = JSON.parse_string(JSON.stringify(s_tq_src.to_dict()))
	bad_tq["mapId"] = "bad_map"
	var prior_xy := _make_xy_slot_state()
	prior_xy.gold = 54321
	_check("p3_3_bad_tq_restores_xy_current",
		XState.from_dict(bad_tq) == null and XState.current == prior_xy and not XTianqi.active(XState.current)
		and not XTextFix.tq_on() and XTextFix._loading_tq == null and XState.current.gold == 54321,
		[XState.current == prior_xy, XTextFix.tq_on(), XTextFix._loading_tq])


## P2-2 ③：真实调用三处回标题／回主菜单入口（不走测试钩子），每处撤掉置空均必红
func _test_real_return_to_title_entries(tree: SceneTree) -> void:
	var saved_idle := XPlatform.idle_probe
	var saved_pause := XPlatform.pause_hook
	var saved_stopper := XPlatform.idle_stopper
	var saved_hook := XMapScene.return_to_title_hook

	# 1) XMapScene.return_to_title()
	_make_tq_slot_state()
	XSkillMastery._cache[999999] = {"max": 1}
	XMapScene.return_to_title_hook = Callable()
	var ms := XMapScene.new()
	tree.root.add_child(ms)
	ms.return_to_title()
	_check("wire_map_scene_return_to_title", XState.current == null and not XTextFix.tq_on() and XSkillMastery._cache.is_empty(),
		[XState.current == null, XTextFix.tq_on(), XSkillMastery._cache.is_empty()])
	ms.queue_free()

	# 2) XMenu._to_title()
	_make_tq_slot_state()
	XSkillMastery._cache[999999] = {"max": 1}
	var mn := XMenu.new()
	tree.root.add_child(mn)
	mn._to_title()
	_check("wire_menu_to_title", XState.current == null and not XTextFix.tq_on() and XSkillMastery._cache.is_empty(),
		[XState.current == null, XTextFix.tq_on(), XSkillMastery._cache.is_empty()])
	mn.queue_free()

	# 3) GameApp.return_to_menu()
	_make_tq_slot_state()
	XSkillMastery._cache[999999] = {"max": 1}
	GameApp.return_to_menu()
	_check("wire_game_app_return_to_menu", XState.current == null and not XTextFix.tq_on() and XSkillMastery._cache.is_empty(),
		[XState.current == null, XTextFix.tq_on(), XSkillMastery._cache.is_empty()])

	XMapScene.return_to_title_hook = saved_hook
	XPlatform.idle_probe = saved_idle
	XPlatform.pause_hook = saved_pause
	XPlatform.idle_stopper = saved_stopper
