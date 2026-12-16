extends Node
## 【小A·T808】圣诞活动三项调整专项测试：
## 1. GM 工具「圣诞活动日期」开关：仅本机测试模式解锁并开启时在西游档显示、生效；不写存档、不进导出包；
##    测试模式一关即恢复真实时间；切换后大厅按 XXmasClock 在图跨段刷新；红袜窗口按档写账本且不跨档串写；天启篇零影响。
## 2. 红袜子不能被别的专武当材料吃掉（materials 过滤 + absorb 拒收提示「此物不可作为材料。」、不扣材料、关 STOCKING 仍拦；红袜自己吸别人不变）。
## 3. 平安夜也挡持续伤害致死（XExtDot 持续伤害、XStateEffects regenerate 叠毒脚本、XRiftAlien 毒腺中毒）：
##    留 1 点并全队回 50%、每场战斗仍只一次、99 级穿戴者下回合必定先手、护盾足量不耗次数、机制即死（挂满树／直接死亡状态 1）照旧不挡、天启篇零影响。

const TestEnv := preload("res://tests/xiyou_test_env.gd")
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const DIR := "user://test_xiyou_xmas_t808"
const TIMEOUT_FRAMES := 1200

var results: Array = []
var kit: Kit
var _rng_serial := 0


func _ready() -> void:
	_run.call_deferred()


func _check(label: String, ok: bool, detail = null) -> bool:
	results.append({"name": label, "passed": ok})
	if not ok:
		print("FAIL ", label, " ", JSON.stringify(detail).left(1000))
	return ok


func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _reset_tm_files() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for f in ["test_mode_unlock", "test_mode_state", "test_mode_state_xmas_date"]:
		DirAccess.remove_absolute(DIR.path_join(f))
	XTestMode.unlock_override = DIR.path_join("test_mode_unlock")
	XTestMode.state_override = DIR.path_join("test_mode_state")
	XTestMode.xmas_date_override = ""
	XTestMode._on_loaded_from = "<unloaded>"
	XTestMode._on = false
	XTestMode.reset_xmas_date_cache()
	XTestMode._xmas_now_injected = ""
	XXmas.reset_clock_overrides()


func _touch(name: String, text: String) -> void:
	var f := FileAccess.open(DIR.path_join(name), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _new_xiyou_save(orb_seed: int, slot: int) -> XState:
	var s := XState.new_game(3, 1, [8, 9, 10])
	_rng_serial += 1
	s.random_master = XRandomStream.derive("t808_xiyou", "%d:%d:%d" % [orb_seed, slot, _rng_serial])
	s._equipment_random = null
	s._world_random = null
	s.orb_seed = orb_seed
	if slot >= 1 and slot <= 5:
		s.set_switch(160 + slot, true)
	s.set_variable(206, -3000)
	s.map_id = XXmas.LOBBY_MAP_ID
	s.x = 20
	s.y = 17
	XState.current = s
	return s


func _open_lobby(s: XState) -> XMapScene:
	XState.current = s
	XXmasRecords.reload_lobby_map()
	var map := XMapScene.new()
	add_child(map)
	for _i in range(TIMEOUT_FRAMES):
		await _frames(1)
		if map.player != null and not map.busy and map.map_id == XXmas.LOBBY_MAP_ID:
			break
	await _frames(2)
	return map


func _close_map(map: XMapScene) -> void:
	if map != null and is_instance_valid(map):
		map.queue_free()
	await _frames(2)


func _ev_ids(map: XMapScene) -> Array:
	var out: Array = []
	for e in map.events:
		if is_instance_valid(e):
			out.append(e.event_id)
	return out


func _slot_of(a: XActor, etype: int) -> int:
	var slots := a.equip_slots()
	for i in slots.size():
		if int(slots[i]) == etype:
			return i
	return -1


func _item(s: XState, kind: String, base_id: int) -> Dictionary:
	var tpl := XGear.template(kind, base_id)
	tpl["base"] = base_id
	tpl["kind"] = kind
	XXmasGear.finalize(s, tpl, {})
	s.register_gear(tpl)
	return tpl


func _wear(s: XState, a: XActor, kind: String, base_id: int) -> bool:
	var it := _item(s, kind, base_id)
	var slot := _slot_of(a, int(it.get("etypeId", 0)))
	if slot < 0:
		return false
	a.equips[slot] = it
	XActor.read_touch()
	a.refresh_passive()
	a.param_mark_dirty()
	a.param_refresh()
	return true


func _enemy(mhp := 1000000.0, atk := 300.0) -> XEnemy:
	var e := XEnemy.new()
	e.setup_horseman(1, {"id": 1, "name": "测试木桩", "params": [mhp, 100.0, atk, 100.0, atk, 100.0, 50.0, 100.0],
		"traits": [], "actions": [], "note": "", "meta": {}, "dropItems": [], "exp": 0, "gold": 0}, false)
	e.hp = mhp
	e.param_mark_dirty()
	e.param_refresh()
	return e


func _battle(seed := 8080) -> XBattleLogic:
	var s := XState.new_game(3, 1, [8, 9, 10])
	XState.current = s
	var l := XBattleLogic.new()
	l.setup(2, s, XBattleRandom.create("%016x" % seed))
	l.enemies = [_enemy(), _enemy()]
	l.turn = 1
	return l


# ==== 1. GM 工具「圣诞活动日期」开关 ====
func _test_gm_xmas_date() -> void:
	_reset_tm_files()
	var s := _new_xiyou_save(80801, 1)

	# 预设时间点照 XXmas 常量派生
	var presets := XTestMode.xmas_date_presets()
	_check("gm.preset_count_7", presets.size() == 7, presets.size())
	_check("gm.preset_keys", presets.map(func(r): return str(r.key)) == ["real", "start", "santa", "sock", "dec26", "grace", "ended"])
	_check("gm.preset_start_const", XTestMode.xmas_date_now("start") == XXmas.START + " 12:00")
	_check("gm.preset_santa_const", XTestMode.xmas_date_now("santa") == XXmas.SANTA_START + " 12:00")
	_check("gm.preset_grace_const", XTestMode.xmas_date_now("grace") == XXmas.END_DATE + " 12:00")
	_check("gm.preset_sock_in_window", XTestMode.xmas_date_now("sock") == "2026-12-24 23:40")
	_check("gm.preset_dec26", XTestMode.xmas_date_now("dec26") == "2026-12-26 12:00")
	_check("gm.preset_ended", XTestMode.xmas_date_now("ended") == "2027-01-06 12:00")
	_check("gm.path_in_user_and_excluded", XTestMode.XMAS_DATE_PATH.begins_with("user://") and XTestMode.XMAS_DATE_PATH.contains("test_mode_state"))

	# 未解锁：即使 state 和日期文件都在磁盘，也不生效、不可设
	_touch("test_mode_state", "1")
	_touch("test_mode_state_xmas_date", "santa")
	XTestMode._on_loaded_from = "<unloaded>"
	XTestMode.reset_xmas_date_cache()
	XTestMode.sync_xmas_date()
	_check("gm.locked_no_effect", not XTestMode.enabled() and XTestMode.xmas_date_key() == "real" and XXmas.NOW_OVERRIDE == "")
	var r_locked := XTestMode.set_xmas_date(s, "santa")
	_check("gm.locked_set_refused", not r_locked.ok and XXmas.NOW_OVERRIDE == "")

	# 已解锁但关闭测试模式：同样不生效
	_reset_tm_files()
	_touch("test_mode_unlock", "")
	_touch("test_mode_state", "0")
	_touch("test_mode_state_xmas_date", "santa")
	XTestMode._on_loaded_from = "<unloaded>"
	XTestMode.reset_xmas_date_cache()
	XTestMode.sync_xmas_date()
	_check("gm.disabled_no_effect", not XTestMode.enabled() and XTestMode.xmas_date_key() == "real" and XXmas.NOW_OVERRIDE == "")
	_check("gm.disabled_set_refused", not XTestMode.set_xmas_date(s, "santa").ok and XXmas.NOW_OVERRIDE == "")

	# 解锁并开启：切换各阶段不写存档、写 user:// 同目录、关闭测试模式立即恢复真实时间
	XTestMode.set_enabled(true)
	_check("gm.enable_restores_saved_santa", XTestMode.xmas_date_key() == "santa" and XXmas.NOW_OVERRIDE == "2026-12-24 12:00")
	var snap0 := JSON.stringify(s.to_dict())
	var expected_phases := [
		["start", XXmas.PHASE_PRE_SANTA, false],
		["santa", XXmas.PHASE_SANTA, false],
		["dec26", XXmas.PHASE_SANTA, false],
		["grace", XXmas.PHASE_GRACE, false],
		["ended", XXmas.PHASE_ENDED, false],
		["sock", XXmas.PHASE_SANTA, true],
		["real", "", false],
	]
	for row in expected_phases:
		var k: String = row[0]
		var res := XTestMode.set_xmas_date(s, k)
		_check("gm.set_%s_ok" % k, bool(res.ok), res)
		if k != "real":
			_check("gm.phase_%s" % k, XXmas.phase(s) == str(row[1]) and XXmas.in_sock_window(s) == bool(row[2]), [XXmas.phase(s), XXmas.in_sock_window(s)])
		else:
			_check("gm.real_clears_override", XXmas.NOW_OVERRIDE == "")
	_check("gm.does_not_write_save", JSON.stringify(s.to_dict()) == snap0)
	_check("gm.invalid_key_refused", not XTestMode.set_xmas_date(s, "bogus").ok)

	# GM 工具界面：西游档显示并可切换，天启篇隐藏且拒切
	var sc := XTestModeScene.new()
	add_child(sc)
	await _frames(1)
	_check("gm.scene_shows_xmas_date", sc.xmas_date != null and sc.xmas_date.item_count == 7)
	if sc.xmas_date != null:
		sc._do_xmas_date(2)  # santa
		_check("gm.scene_select_santa", XXmas.NOW_OVERRIDE == "2026-12-24 12:00" and sc.xmas_date_label.text.contains("2026-12-24 12:00"))
	sc.queue_free()
	await _frames(1)

	# 关测试模式立即回到真实时间
	XTestMode.set_enabled(false)
	_check("gm.turn_off_restores_real_time", XXmas.NOW_OVERRIDE == "" and XTestMode.xmas_date_key() == "real")
	# 重开测试模式恢复已保存的 santa
	XTestMode.set_enabled(true)
	_check("gm.turn_on_restores_saved", XXmas.NOW_OVERRIDE == "2026-12-24 12:00")

	# 天启篇零影响：界面不显示、API 拒切、档不变
	var tq := Kit.new_game()
	XState.current = tq
	var tq_snap := JSON.stringify(tq.to_dict())
	var sc_tq := XTestModeScene.new()
	add_child(sc_tq)
	await _frames(1)
	_check("gm.tq_scene_hides_xmas_date", sc_tq.xmas_date == null)
	sc_tq.queue_free()
	await _frames(1)
	_check("gm.tq_set_refused", not XTestMode.set_xmas_date(tq, "start").ok and JSON.stringify(tq.to_dict()) == tq_snap)

	# 大厅在图跨段刷新 + 红袜子窗口只写当前档不串别的档
	XTestMode.set_xmas_date(s, "start")
	var map := await _open_lobby(s)
	var ids_start := _ev_ids(map)
	_check("gm.lobby_start_events", ids_start.has(XXmas.EV_TREE) and ids_start.has(XXmas.EV_NOTICE) and not ids_start.has(XXmas.EV_SANTA), ids_start)
	# 模拟在菜单/GM 工具里切到 12-24 白天，关菜单后 XXmasClock 首帧刷新
	map._menu_open = true
	XTestMode.set_xmas_date(s, "santa")
	await _frames(2)
	map._menu_open = false
	await _frames(2)
	var ids_santa := _ev_ids(map)
	_check("gm.lobby_refresh_santa", ids_santa.has(XXmas.EV_TREE) and ids_santa.has(XXmas.EV_SANTA) and not ids_santa.has(XXmas.EV_NOTICE), ids_santa)
	# 切到 1-3 之后（残树、圣诞老人仍在）
	XTestMode.set_xmas_date(s, "grace")
	await _frames(2)
	var ids_grace := _ev_ids(map)
	_check("gm.lobby_refresh_grace", ids_grace.has(XXmas.EV_TREE) and ids_grace.has(XXmas.EV_SANTA) and XXmas.stump_visible(s), ids_grace)
	# 切到 1-6 之后（残树常驻、圣诞老人离开）
	XTestMode.set_xmas_date(s, "ended")
	await _frames(2)
	var ids_ended := _ev_ids(map)
	_check("gm.lobby_refresh_ended", ids_ended.has(XXmas.EV_TREE) and not ids_ended.has(XXmas.EV_SANTA), ids_ended)
	# 切到 12-24 23:40（红袜窗口）：Kyo 测试档 s 真领到红袜子并写账本
	XTestMode.set_xmas_date(s, "sock")
	await _frames(3)
	_check("gm.sock_window_grants_current_save", XXmasClock.has_stocking(s) and XXmasClock.stocking_delivered(s))
	# 关闭测试模式（在菜单内关）→ 回地图空闲立刻刷新回真实时间，不再残留模拟阶段
	map._menu_open = true
	XTestMode.set_enabled(false)
	await _frames(2)
	map._menu_open = false
	await _frames(2)
	_check("gm.lobby_refresh_after_disable", XXmas.NOW_OVERRIDE == "" and map.xmas_clock._last_lobby_phase == XXmas.phase(s), [XXmas.NOW_OVERRIDE, map.xmas_clock._last_lobby_phase, XXmas.phase(s)])
	await _close_map(map)

	# 确认红袜子账本不会写到另一份西游档
	var other_save := _new_xiyou_save(80802, 2)
	_check("gm.sock_ledger_isolated_other_save", not XXmasClock.has_stocking(other_save)
		and not XXmasClock.stocking_eligible(other_save)
		and not XXmasClock.stocking_delivered(other_save)
		and not XXmas.has_data(other_save))
	# 另一档冷读也不补发
	_check("gm.sock_after_load_isolated", not XXmasClock.after_load(other_save) and not XXmasClock.has_stocking(other_save))

	_reset_tm_files()


# ==== 2. 红袜子不能被别的专武当材料吃掉 ====
func _test_stocking_material_reject() -> void:
	XState.current = XState.new_game_blank()
	XTextFix.sync_mode()
	var cfg: Dictionary = XAbyssMerchant.config()
	var mod0 := {"db": str(cfg.affixes.mod[0].db), "id": int(cfg.affixes.mod[0].id)}
	var mod1 := {"db": str(cfg.affixes.mod[1].db), "id": int(cfg.affixes.mod[1].id)}

	var wid := 0
	var aid := 0
	for rec in XDB.table("Weapons"):
		if rec is Dictionary and not XActor.absorb_owners(int(rec.id)).is_empty():
			wid = int(rec.id)
			aid = int(XActor.absorb_owners(wid)[0])
			break
	if not _check("abs.weapon_found", wid > 0):
		return

	var s := XState.new_game_blank()
	XState.current = s
	s.party.clear()
	s.add_actor(aid)
	if not s.party.has(aid):
		s.party.append(aid)
	var a := s.actor(aid)
	a.change_level(60)
	var w := XGear.create("weapon", wid, s)
	s.register_gear(w)
	a.equips[0] = w

	# 发放红袜子到背包，解锁，并故意挂上 EXTRA_KEY 让它看起来带可吸取特效
	var sock := XXmasGear.grant(s, "armor", XXmas.ARMOR_STOCKING)
	if XItemMarks.is_locked(s, sock):
		XItemMarks.toggle_lock(s, sock)
	sock[XAffixAbsorb.EXTRA_KEY] = mod0.duplicate()
	_check("abs.sock_has_extra_for_test", not XAffixAbsorb.extra_affixes(sock).is_empty())
	# materials() 不列出红袜子
	_check("abs.sock_excluded_from_materials", not XAffixAbsorb.materials(s, w).any(func(e): return is_same(e, sock)))
	# absorb() 拒收红袜子、给出简练游戏风格提示、材料不扣、目标专武不变
	var err := XAffixAbsorb.absorb(s, w, sock, mod0, 0)
	_check("abs.sock_rejected_msg", err == "此物不可作为材料。", err)
	_check("abs.sock_not_consumed", s.gear.any(func(e): return is_same(e, sock)) and not w.has(XAffixAbsorb.KEY))

	# 关闭 STOCKING 回退开关时，别的专武照样不能吃掉红袜子
	XAffixAbsorb.STOCKING = false
	_check("abs.sock_excluded_stocking_off", not XAffixAbsorb.materials(s, w).any(func(e): return is_same(e, sock)))
	var err_off := XAffixAbsorb.absorb(s, w, sock, mod0, 0)
	XAffixAbsorb.STOCKING = true
	_check("abs.sock_rejected_stocking_off", err_off == "此物不可作为材料。" and s.gear.any(func(e): return is_same(e, sock)))

	# 红袜子自己吸别人的规则不变
	sock.erase(XAffixAbsorb.EXTRA_KEY)
	var ss := _slot_of(a, 17)
	s.gear.erase(sock)
	a.equips[ss] = sock
	a.refresh_passive()
	var normal_mat := XGear.template("weapon", 1)
	normal_mat[XAffixAbsorb.EXTRA_KEY] = mod1.duplicate()
	s.register_gear(normal_mat)
	s.gear.append(normal_mat)
	_check("abs.sock_absorbs_other_ok", XAffixAbsorb.absorb(s, sock, normal_mat, mod1, 0) == ""
		and not s.gear.any(func(e): return is_same(e, normal_mat))
		and XAffixAbsorb.absorptions(sock) == [mod1])


# ==== 3. 平安夜也挡持续伤害致死 ====
func _find_dot_state(prefer_ids: Array) -> int:
	for id in prefer_ids:
		var st := XDB.rec("States", int(id))
		if not st.is_empty() and st.has("dot") and not bool(st.dot.get("healing", false)) and str(st.dot.get("kind", "")) != "unresolved":
			return int(id)
	for st in XDB.table("States"):
		if st is Dictionary and st.has("dot") and not bool(st.dot.get("healing", false)) and str(st.dot.get("kind", "")) != "unresolved":
			return int(st.id)
	return 0


func _find_regen_poison_state() -> int:
	for st in XDB.table("States"):
		if st is Dictionary:
			for e in st.get("effects", []):
				if e is Dictionary and str(e.get("phase", "")) == "regenerate" and str(e.get("op", "")) == "poison_tick":
					return int(st.id)
	return 0


func _drain(l: XBattleLogic) -> Array:
	var out := []
	var b := l.next_subject()
	while b != null:
		out.append(b)
		b = l.next_subject()
	return out


func _test_eve_dot() -> void:
	var dot_id := _find_dot_state([35, 91, 33, 135])
	var poison_id := _find_regen_poison_state()
	_check("dot.states_found", dot_id > 0 and poison_id > 0, [dot_id, poison_id])
	if dot_id <= 0 or poison_id <= 0:
		return

	# 3a. XExtDot 持续伤害致死被挡：留 1 点 + 全队回 50% + 每场只一次
	var l1 := _battle(8081)
	var a0: XActor = l1.actors[0]
	var a1: XActor = l1.actors[1]
	var a2: XActor = l1.actors[2]
	var e0: XEnemy = _enemy(1000000.0, 500000.0)
	l1.enemies = [e0]
	_check("dot.wear_stocking", _wear(l1.state, a0, "armor", XXmas.ARMOR_STOCKING))
	a1.hp = 10.0
	a2.hp = 1.0
	var a2_before := a2.hp
	a1.add_state(dot_id)
	a1.state_origins[dot_id] = weakref(e0)
	# 用 test_hooks 让公式读到极大攻击力，保证这一跳持续伤害必然致死
	XExtDot.test_hooks["context"] = func(ctx: Dictionary, _a, _b, _sid):
		for k in ["atk", "mat", "mhp"]:
			if ctx.get("a") is Dictionary:
				ctx.a[k] = 10000000.0
	var logs1 := l1.end_turn()
	XExtDot.test_hooks.clear()
	_check("dot.extdot_saved_alive", a1.is_alive() and a1.hp == minf(a1.mhp, 1.0 + floorf(a1.mhp * 0.5)), [a1.hp, a1.mhp])
	_check("dot.extdot_team_heal", a2.hp >= a2_before + floorf(a2.mhp * 0.5) - 1.0, [a2.hp, a2_before, a2.mhp])
	_check("dot.extdot_used_and_logged", XXmasStockingBattle.used(l1) and logs1.any(func(x): return str(x.get("text", "")).contains("平安夜")))
	_check("dot.extdot_no_first_below_99", XXmasStockingBattle.first_actors(l1, 1).is_empty())
	# 第二次持续伤害致死不再挡（每场战斗只一次）
	a1.hp = 10.0
	if not a1.is_state_affected(dot_id):
		a1.add_state(dot_id)
	a1.state_origins[dot_id] = weakref(e0)
	XExtDot.test_hooks["context"] = func(ctx: Dictionary, _a, _b, _sid):
		for k in ["atk", "mat", "mhp"]:
			if ctx.get("a") is Dictionary:
				ctx.a[k] = 10000000.0
	l1.end_turn()
	XExtDot.test_hooks.clear()
	_check("dot.extdot_once_per_battle", a1.is_dead(), [a1.hp, a1.state_ids])
	l1.end_battle(2)

	# 3b. XStateEffects regenerate 叠毒脚本致死被挡 + 穿戴者 99 级下回合必定先手
	var l2 := _battle(8082)
	var w99: XActor = l2.actors[0]
	var victim: XActor = l2.actors[1]
	var rider: XActor = l2.actors[2]
	w99.change_level(99)
	_wear(l2.state, w99, "armor", XXmas.ARMOR_STOCKING)
	_wear(l2.state, rider, "armor", XXmas.ARMOR_MOUNT_SPIRIT)
	var e_big: XEnemy = _enemy(1000000.0, 9999999.0)
	l2.enemies = [e_big]
	victim.hp = 5.0
	victim.add_state(poison_id)
	victim.state_origins[poison_id] = weakref(e_big)
	victim.state_data["_stackingPoison"] = 50.0
	var logs2 := l2.end_turn()
	_check("dot.regen_poison_saved", victim.is_alive() and victim.hp == minf(victim.mhp, 1.0 + floorf(victim.mhp * 0.5)), [victim.hp, victim.mhp])
	_check("dot.regen_poison_used", XXmasStockingBattle.used(l2) and logs2.any(func(x): return str(x.get("text", "")).contains("平安夜")))
	_check("dot.regen_poison_99_first_marked", XXmasStockingBattle.first_actors(l2, 1) == [victim] and victim.is_state_affected(XXmas.STATE_EVE_FIRST))
	# 下回合排序：被挡者排在灵影骑手与敌人前面
	l2.turn += 1
	l2.current_order = [e_big, rider, victim]
	var seq := _drain(l2)
	_check("dot.regen_poison_99_acts_first", seq == [victim, rider, e_big], seq.size())
	XXmasStockingBattle.turn_end(l2)
	_check("dot.regen_poison_99_cleared_after_next", XXmasStockingBattle.first_actors(l2).is_empty() and not victim.is_state_affected(XXmas.STATE_EVE_FIRST))
	l2.end_battle(2)

	# 3c. 护盾足量挡住持续伤害时，不触发、不消耗平安夜次数
	var l3 := _battle(8083)
	_wear(l3.state, l3.actors[0], "armor", XXmas.ARMOR_STOCKING)
	var sh: XActor = l3.actors[1]
	sh.hp = 10.0
	sh.add_shield(1.0e12)
	sh.add_state(dot_id)
	sh.state_origins[dot_id] = weakref(l3.enemies[0])
	XExtDot.test_hooks["context"] = func(ctx: Dictionary, _a, _b, _sid):
		for k in ["atk", "mat", "mhp"]:
			if ctx.get("a") is Dictionary:
				ctx.a[k] = 50000.0
	l3.end_turn()
	XExtDot.test_hooks.clear()
	_check("dot.shield_enough_not_used", sh.is_alive() and sh.hp == 10.0 and not XXmasStockingBattle.used(l3), [sh.hp, XXmasStockingBattle.used(l3)])
	l3.end_battle(2)

	# 3d. XRiftAlien 漩涡毒腺中毒致死也被平安夜挡下
	var l4 := _battle(8084)
	_wear(l4.state, l4.actors[0], "armor", XXmas.ARMOR_STOCKING)
	var rv: XActor = l4.actors[1]
	rv.hp = 1.0
	l4.set_meta(XRiftAlien.META, {"units": {}, "poison": {rv: [2, 2, 2]}, "queue": []})
	XRiftAlien.end_turn(l4)
	var rlogs := XXmasMountBattle.take_logs(l4)
	_check("dot.rift_poison_saved", rv.is_alive() and rv.hp == minf(rv.mhp, 1.0 + floorf(rv.mhp * 0.5)) and XXmasStockingBattle.used(l4), [rv.hp, rv.mhp])
	_check("dot.rift_poison_logged", rlogs.any(func(x): return str(x.get("text", "")).contains("平安夜")))
	l4.end_battle(2)

	# 3e. 机制即死（直接加死亡状态 1、挂满树）照旧不挡且不消耗平安夜次数
	var l5 := _battle(8085)
	_wear(l5.state, l5.actors[0], "armor", XXmas.ARMOR_STOCKING)
	l5.actors[1].add_state(1)
	_check("dot.instant_death_state1_not_blocked", l5.actors[1].is_dead() and not XXmasStockingBattle.used(l5))
	l5.end_battle(2)

	# 挂满树机制败北不挡
	var ts := XState.new_game_blank()
	XState.current = ts
	ts.party.clear()
	ts.add_actor(1)
	ts.init_battle_slots()
	ts.set_battle_slot(0, 1)
	ts.difficulty = 6
	var lt := XBattleLogic.new()
	lt.setup(XXmasTrial.troop_id("top", 0), ts, XBattleRandom.create("%016x" % 8086))
	_wear(ts, lt.actors[0], "armor", XXmas.ARMOR_STOCKING)
	lt.start_turn()
	lt.take_turn_start_logs()
	_check("dot.tree_all_hung_not_blocked", XXmasTreeBattle.all_hung(lt) and lt.is_lost() and not XXmasStockingBattle.used(lt))
	lt.end_battle(2)

	# 3f. 天启篇零影响：持续伤害致死不触发平安夜
	var tq := Kit.new_game()
	XState.current = tq
	var ltq := XBattleLogic.new()
	ltq.setup(2, tq, XBattleRandom.create("%016x" % 8087))
	ltq.enemies = [_enemy(1000000.0, 500000.0)]
	var ta: XActor = ltq.actors[1]
	ta.hp = 1.0
	ta.add_state(dot_id)
	ta.state_origins[dot_id] = weakref(ltq.enemies[0])
	XExtDot.test_hooks["context"] = func(ctx: Dictionary, _a, _b, _sid):
		for k in ["atk", "mat", "mhp"]:
			if ctx.get("a") is Dictionary:
				ctx.a[k] = 10000000.0
	ltq.end_turn()
	XExtDot.test_hooks.clear()
	_check("dot.tq_zero_impact", ta.is_dead() and not XXmasStockingBattle.used(ltq) and not ltq.has_meta(XXmasStockingBattle.META))
	ltq.end_battle(2)


func _run() -> void:
	kit = Kit.new("xiyou_xmas_t808_kit")
	TestEnv.isolate("xiyou_xmas_t808")
	XMessageBox.auto = true
	XGuide.MILESTONE_ENABLED = false
	XFest.ENABLED = false
	XFestLobby.ENABLED = false
	XRift.STAGE2 = false
	XRift.clear_cache()
	XLobbyCorruption.STAGE_OVERRIDE = 1
	XXmas.ENABLED = true
	XXmasLobby.ENABLED = true
	XXmasGear.ENABLED = true
	XXmasGearBattle.ENABLED = true
	XXmasMountBattle.ENABLED = true
	XXmasStockingBattle.ENABLED = true
	XXmasShop.reset_test_hooks()
	XXmasClock.reset_test_hooks()
	XXmasClock.PERSIST_ON_QUALIFY = true

	await _test_gm_xmas_date()
	_test_stocking_material_reject()
	_test_eve_dot()

	# 清理
	XExtDot.test_hooks.clear()
	_reset_tm_files()
	XTestMode.unlock_override = ""
	XTestMode.state_override = ""
	XTestMode.xmas_date_override = ""
	XXmasShop.reset_test_hooks()
	XXmasClock.reset_test_hooks()
	XXmas.reset_clock_overrides()
	XFest.ENABLED = true
	XFestLobby.ENABLED = true
	XXmasRecords.reload_lobby_map()
	XState.current = null
	kit.teardown()

	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
