extends Node
## T1000（P1-1）：启封与纯西游功能隔离专项（表驱动）。
## 作用：原 153 场西游专用测试移出默认整套后，把其中附带的「西游功能不得漏进启封存档」门控断言集中抽到本场，
## 留在默认整套里防止后续改动共用文件时不小心破坏 `not XTianqi.active(...)` 守卫。
## 生命周期：等启封拆成单独的包，西游代码整个去掉后，本场可以一起删。

var _passed := 0
var _total := 0
var _tq: XState
var _a1: XActor
var _fabao: Dictionary = {}
var _yomi: XActor
var _yomi_sk: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _check(id: String, ok: bool, detail = null) -> void:
	_total += 1
	if ok:
		_passed += 1
	else:
		print("FAIL ", id, " ", JSON.stringify(detail))


func _make_tianqi(floor_no := 20) -> XState:
	var s := XTianqi.start_new_game(3, "lianyu", [1, 8, 9, 10])
	XTianqi.take_pending()
	s.set_variable(20, floor_no)
	XState.current = s
	return s


func _find_fabao_888() -> Dictionary:
	var arr = XDB.table("Armors")
	if arr is Array:
		for rec in arr:
			if rec is Dictionary and XMagicWeapon.raw_max_level(rec) > 99.0:
				var inst: Dictionary = rec.duplicate(true)
				inst["kind"] = "armor"
				inst["base"] = int(rec.get("id", 0))
				inst["level"] = 1
				return inst
	return {}


func _raw_gear(table_name: String, kind: String, base_id: int) -> Dictionary:
	var arr = XDB.table(table_name)
	var orig: Dictionary = arr[base_id]
	var inst: Dictionary = orig.duplicate(true)
	inst["kind"] = kind
	inst["base"] = base_id
	inst["id"] = base_id
	return inst


func _chk_rift_alien_enemy_status() -> bool:
	var lg := XBattleLogic.new()
	lg.setup(1, _tq)
	var e: XEnemy = lg.enemies[0]
	lg.set_meta(XRiftAlien.META, {"units": {e: {"tier": "shigu", "kind": "berserk", "idx": 2}}})
	return XRiftAlien.enemy_status(e, lg).is_empty()


func _chk_nerf_battle_setup() -> bool:
	_tq.set_variable(XXiyouNerf.FIRE_VAR, 400)
	XXiyouNerf.battle_setup(_tq)
	return int(_tq.variable(XXiyouNerf.FIRE_VAR)) == 400


func _chk_nerf_after_load() -> bool:
	var s := _make_tianqi(20)
	s.gear.append(_raw_gear("Weapons", "weapon", XXiyouNerf.KOTORI_WPN))
	var changed := XXiyouNerf.after_load(s)
	XState.current = _tq
	return changed == 0


func _chk_nerf_sync_gear() -> bool:
	var w87 := _raw_gear("Weapons", "weapon", XXiyouNerf.KOTORI_WPN)
	return not XXiyouNerf.sync_gear_for_state(_tq, w87)


func _chk_zhenqi_display_rate() -> bool:
	var raw_r := XZhenqi.rate(_a1)
	return raw_r > 1.0 and is_equal_approx(XZhenqi.display_rate(_tq, _a1), raw_r)


func _chk_zhenqi_damage_mult() -> bool:
	var e := XEnemy.new().setup(1, 3)
	return is_equal_approx(XZhenqi.damage_mult(_a1, e), 1.0)


func _chk_help_card_fabao_feed() -> bool:
	var rows: Array = []
	XHelpCard._fabao_feed_row(_fabao, rows)
	return not _fabao.is_empty() and rows.is_empty()


func _chk_rift_backfill() -> bool:
	var s := _make_tianqi(31)
	s.set_self_switch(XRift.MAP, XRift.RIFT4, "A", true)
	var added := XRift.backfill_from_save(s, XRift.MAP)
	XState.current = _tq
	return added.is_empty()


func _chk_rift_patch_map_stage4() -> bool:
	var fake_events := []
	while fake_events.size() <= XRift.VORTEX:
		fake_events.append(null)
	fake_events[XRift.VORTEX] = {"id": XRift.VORTEX, "note": "<codex_rift_stage:1>", "pages": [{"image": {"characterName": ""}, "moveRoute": {"list": []}, "list": []}]}
	var fake_map := {"events": fake_events}
	XRift.patch_map(XRift.MAP, fake_map)
	var evs: Array = fake_map["events"]
	return evs.size() <= XRift.RIFT4 or evs[XRift.RIFT4] == null


func _chk_elemental_king_extra_element() -> bool:
	var s := _make_tianqi(20)
	var a := s.actor(1)
	var ek_rec := XDB.rec("Armors", XElementalKing.ARMOR)
	var blessing: Dictionary = ek_rec.duplicate(true)
	blessing["kind"] = "armor"
	blessing["base"] = XElementalKing.ARMOR
	blessing[XElementalKing.ELEM_KEY] = 2
	a.equips.append(blessing)
	var atk_sk := XDB.rec("Skills", 1)
	var eid := XElementalKing.extra_element(atk_sk, a)
	XState.current = _tq
	return not ek_rec.is_empty() and eid == 0


func _chk_elemental_king_battle_drops() -> bool:
	var s := _make_tianqi(20)
	s.map_id = int(XElementalKing.SECOND_LAYER[0])
	s.flags[XElementalKing.PITY_FLAG] = XElementalKing.PITY_COUNT - 1
	var lg := XBattleLogic.new()
	lg.setup(1, s)
	for e in lg.enemies:
		e.hp = 0
		e.hidden = false
	var drops := XElementalKing.battle_drops(lg)
	XState.current = _tq
	return drops.is_empty()


func _chk_forge_books_new_game() -> bool:
	var s := _make_tianqi(20)
	s.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	XXiyouForgeBooks.on_new_game(s)
	XState.current = _tq
	return not s.flags.has(XXiyouForgeBooks.MIGRATE_FLAG)


func _chk_forge_books_learn_recipe() -> bool:
	var s := _make_tianqi(20)
	s.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	XXiyouForgeBooks.on_learn_recipe(s, XXiyouForgeBooks.RECIPE_UNICORN, true)
	XState.current = _tq
	return not s.flags.has(XXiyouForgeBooks.MIGRATE_FLAG)


func _chk_forge_books_after_load() -> bool:
	var s := _make_tianqi(20)
	s.flags.erase(XXiyouForgeBooks.MIGRATE_FLAG)
	s.crafting["known"] = {str(XXiyouForgeBooks.LEGACY_W75_RECIPE): true}
	var n := XXiyouForgeBooks.after_load(s)
	XState.current = _tq
	return n == 0 and not s.flags.has(XXiyouForgeBooks.MIGRATE_FLAG)


func _chk_qilinxing_new_game() -> bool:
	var s := _make_tianqi(20)
	s.flags.erase(XQilinxing.BACKFILL_FLAG)
	XQilinxing.on_new_game(s)
	XState.current = _tq
	return not s.flags.has(XQilinxing.BACKFILL_FLAG)


func _chk_qilinxing_backfill() -> bool:
	var s := _make_tianqi(20)
	s.flags.erase(XQilinxing.BACKFILL_FLAG)
	var q := s.actor(XQilinxing.QINLI_ACTOR)
	q.learn_skill(XQilinxing.CAT_FLURRY)
	var n := XQilinxing.backfill(s)
	XState.current = _tq
	return n == 0 and q.skill_ids.has(XQilinxing.CAT_FLURRY)


func _chk_qilinxing_sync_gear() -> bool:
	var w_id := int(XQilinxing.WPN_HOLY_AMP.keys()[0])
	var w := _raw_gear("Weapons", "weapon", w_id)
	return not XQilinxing.sync_gear_for_state(_tq, w)


func _chk_xufeng_after_load() -> bool:
	var s := _make_tianqi(20)
	s.gear.append(_raw_gear("Weapons", "weapon", XXufeng.WPN_XIUDONG))
	var n := XXufeng.after_load(s)
	XState.current = _tq
	return n == 0


func _chk_xufeng_sync_gear() -> bool:
	var w76 := _raw_gear("Weapons", "weapon", XXufeng.WPN_XIUDONG)
	return not XXufeng.sync_gear_for_state(_tq, w76)


func _chk_achievement_xmas_reward() -> bool:
	var s := _make_tianqi(20)
	XAchievement.reward(150, s)
	XState.current = _tq
	return XXmasAchievements.is_xmas_ach(150) and not XAchievement.party_has(s, 150)


func _chk_affix_absorb_stocking() -> bool:
	var s := _make_tianqi(20)
	var tsock := {"kind": "armor", "base": XXmas.ARMOR_STOCKING, "id": XXmas.ARMOR_STOCKING, "instanceId": "iso:tq-sock"}
	s.gear.append(tsock)
	var ok := XAffixAbsorb.is_stocking(tsock) and XAffixAbsorb.capacity(tsock, s) == 0 \
		and not XAffixAbsorb.can_absorb(tsock, s) \
		and not XAffixAbsorb.targets(s).any(func(t): return is_same(t, tsock))
	XState.current = _tq
	return ok


func _chk_test_mode_xmas_date() -> bool:
	var dir := "user://test_xiyou_isolation"
	DirAccess.make_dir_recursive_absolute(dir)
	var uf := FileAccess.open(dir.path_join("test_mode_unlock"), FileAccess.WRITE)
	if uf != null:
		uf.store_string("1")
		uf.close()
	var s := _make_tianqi(20)
	s.map_id = 4
	XTestMode._on_loaded_from = "<unloaded>"
	XTestMode._on = false
	XTestMode.reset_xmas_date_cache()
	XTestMode.set_enabled(true)
	var res := XTestMode.set_xmas_date(s, "start")
	XTestMode.set_enabled(false)
	XTestMode.reset_xmas_date_cache()
	XXmas.NOW_OVERRIDE = ""
	XState.current = _tq
	return not bool(res.get("ok", false))


func _run() -> void:
	# 隔离本机设置与存档目录（P2-2：不套临时 HOME 直接用 godot 跑时也不碰本机真实 options.json）
	var iso_dir := "user://test_xiyou_isolation"
	DirAccess.make_dir_recursive_absolute(iso_dir)
	var prev_cfg_path := XConfig.path_override
	var prev_save_dir := XSave.dir_override
	var prev_tm_unlock := XTestMode.unlock_override
	var prev_tm_state := XTestMode.state_override
	var prev_tm_xmas := XTestMode.xmas_date_override
	XConfig.path_override = iso_dir.path_join("options.json")
	XSave.dir_override = iso_dir.path_join("saves")
	XTestMode.unlock_override = iso_dir.path_join("test_mode_unlock")
	XTestMode.state_override = iso_dir.path_join("test_mode_state")
	XTestMode.xmas_date_override = iso_dir.path_join("test_mode_xmas_date")
	if FileAccess.file_exists(XConfig.path_override):
		DirAccess.remove_absolute(XConfig.path_override)
	XConfig._loaded_path = "<unloaded>"
	# 先验证未记 rift4 时的启封 backfill_from_save 守卫（再补记 rift1..4 测其余四阶守卫）
	for k in ["rift1", "rift2", "rift3"]:
		if not XConfig.whisper_seen(k):
			XConfig.whisper_mark(k)
	_tq = _make_tianqi(20)
	var backfill_ok := _chk_rift_backfill()
	_check("rift.backfill_from_save", backfill_ok, "rift.backfill_from_save")
	# 模拟玩过西游档已留下的全局漩涡标记（先清 XState.current，避免启封档下 whisper_mark 守卫拦掉 rift4）
	XState.current = null
	if not XConfig.whisper_seen("rift4"):
		XConfig.whisper_mark("rift4")
	XState.current = _tq
	var saved := {
		"lobby_ov": XLobbyCorruption.STAGE_OVERRIDE,
		"nerf_en": XXiyouNerf.ENABLED,
		"nerf_fire": XXiyouNerf.FIRE_RESET,
		"hs_en": XHangUp.HEARTSTEEL_MODE_ENABLED,
		"rimuru": XRimuru.REWORK,
		"zq_dmg": XZhenqi.APPLY_TO_DAMAGE,
		"mw_scale": XMagicWeapon.SCALE_99_TO_888,
		"hc_legacy": XHelpCard.LEGACY_NOTE_FIX,
		"hh_titles": XHonghuangTitles.ENABLED,
		"ek_en": XElementalKing.ENABLED,
		"dc_fix": XDemonCrown.CROSS_SAVE_FIX,
		"dc_pity": XDemonCrown.PITY,
		"fb_en": XXiyouForgeBooks.ENABLED,
		"ql_en": XQilinxing.ENABLED,
		"ql_bf": XQilinxing.GAP_BACKFILL,
		"xf_rw": XXufeng.REWORK,
		"se_ct": XStateEffects.PORT_CAOCAO_TIANHU,
		"se_er": XStateEffects.FIX_ERUDITION_1450,
		"se_my": XStateEffects.FIX_MYSTERY_1446_1448,
		"rv_mp": XRaven.MP_TUNE_T775,
		"ym_nc": XYomiJingliu.NO_COUNTER_T775,
	}

	XLobbyCorruption.STAGE_OVERRIDE = 4
	XXiyouNerf.ENABLED = true
	XXiyouNerf.FIRE_RESET = true
	XHangUp.HEARTSTEEL_MODE_ENABLED = true
	XRimuru.REWORK = true
	XZhenqi.APPLY_TO_DAMAGE = true
	XMagicWeapon.SCALE_99_TO_888 = true
	XHelpCard.LEGACY_NOTE_FIX = true
	XHonghuangTitles.ENABLED = true
	XElementalKing.ENABLED = true
	XDemonCrown.CROSS_SAVE_FIX = true
	XDemonCrown.PITY = true
	XXiyouForgeBooks.ENABLED = true
	XQilinxing.ENABLED = true
	XQilinxing.GAP_BACKFILL = true
	XXufeng.REWORK = true
	XStateEffects.PORT_CAOCAO_TIANHU = true
	XStateEffects.FIX_ERUDITION_1450 = true
	XStateEffects.FIX_MYSTERY_1446_1448 = true
	XRaven.MP_TUNE_T775 = true
	XYomiJingliu.NO_COUNTER_T775 = true

	_tq = _make_tianqi(20)
	_a1 = _tq.actor(1)
	_a1.zhenqi["route"] = "xian"
	_a1.zhenqi["qi"] = 5000000.0
	_a1.zhenqi["realm"] = 6
	_fabao = _find_fabao_888()
	_yomi = _tq.actor(XYomiJingliu.YOMI)
	_yomi_sk = XDB.rec("Skills", 10171)

	# 表驱动门控检查清单：[id, fn] —— 每条对应一处生产 `not XTianqi.active(...)` 守卫
	var table: Array = [
		# ---- 一、核查 P1-1 实测 6 组 ----
		["rift_alien.on", func(): return not XRiftAlien.on(_tq)],
		["rift_alien.enemy_status", _chk_rift_alien_enemy_status],
		["state_effects.caocao_tianhu", func(): return not XStateEffects._caocao_tianhu_active()],
		["state_effects.erudition_1450", func(): return not XStateEffects.erudition_1450_active()],
		["state_effects.mystery_1446", func(): return not XStateEffects.mystery_1446_1448_active()],
		["raven.xiyou_mp_tune", func(): return not XRaven.xiyou_mp_tune()],
		["yomi.no_counter", func(): return not XYomiJingliu.no_counter(_yomi, _yomi_sk)],
		["xiyou_nerf.save_on", func(): return not XXiyouNerf.xiyou_save_on()],
		["xiyou_nerf.battle_setup", _chk_nerf_battle_setup],
		["xiyou_nerf.after_load", _chk_nerf_after_load],
		["xiyou_nerf.sync_gear", _chk_nerf_sync_gear],
		["hang_up.heartsteel_avail", func(): return not XHangUp.heartsteel_mode_available(_tq)],

		# ---- 二、核查「没核」段落全部带启封门控的模块 ----
		["rimuru.save_on", func(): return not XRimuru.xiyou_save_on(_tq)],
		["zhenqi.combined_mult", func(): return is_equal_approx(XZhenqi.combined_mult(_a1, "xian", 10, _tq), 1.0)],
		["zhenqi.effective_rate", func(): return is_equal_approx(XZhenqi.effective_rate(_a1, _tq), 1.0)],
		["zhenqi.display_rate", _chk_zhenqi_display_rate],
		["zhenqi.damage_mult", _chk_zhenqi_damage_mult],
		["magic_weapon.scale_active", func(): return not _fabao.is_empty() and not XMagicWeapon.scale_active(_fabao, _tq)],
		["help_card.fabao_feed_row", _chk_help_card_fabao_feed],
		["help_card.legacy_note_fix", func(): return not XHelpCard._legacy_note_fix_on()],
		["rift4_anim.guard", func(): return not XRift4Anim._xiyou_only_guard()],
		["rift.xiyou_mode", func(): return not XRift._xiyou_mode(_tq)],
		["rift.patch_map_stage4", _chk_rift_patch_map_stage4],
		["lobby_corruption.stage3", func(): return not XLobbyCorruption.stage3_active(_tq)],
		["lobby_corruption.stage4", func(): return not XLobbyCorruption.stage4_active(_tq)],
		["honghuang_titles.on", func(): return not XHonghuangTitles.on(_tq)],
		["honghuang_monument.is_xiyou", func(): return not XHonghuangMonument.is_xiyou_save(_tq)],
		["xmas.is_xiyou_save", func(): return not XXmas.is_xiyou_save(_tq)],
		["xmas_rewards.xiyou_ok", func(): return not XXmasRewards._xiyou_ok(_tq)],
		["achievement.xmas_reward", _chk_achievement_xmas_reward],
		["affix_absorb.stocking_mode", _chk_affix_absorb_stocking],
		["test_mode.set_xmas_date", _chk_test_mode_xmas_date],
		["xiyou_number.large", func(): return XXiyouNumber.large(1e9) == ""],
		["xiyou_number.display_int", func(): return XXiyouNumber.display_int(1e20) != 1e20],
		["elemental_king.extra_element", _chk_elemental_king_extra_element],
		["elemental_king.battle_drops", _chk_elemental_king_battle_drops],
		["demon_crown.xiyou_fix", func(): return not XDemonCrown._xiyou_fix(_tq)],
		["demon_crown.pity_on", func(): return not XDemonCrown.pity_on(_tq)],
		["forge_books.save_on", func(): return not XXiyouForgeBooks.xiyou_save_on()],
		["forge_books.on_new_game", _chk_forge_books_new_game],
		["forge_books.on_learn_recipe", _chk_forge_books_learn_recipe],
		["forge_books.after_load", _chk_forge_books_after_load],

		# ---- 三、核查「对照」合测过的 3 组各自独立守卫 ----
		["qilinxing.save_on", func(): return not XQilinxing.xiyou_save_on()],
		["qilinxing.on_new_game", _chk_qilinxing_new_game],
		["qilinxing.backfill", _chk_qilinxing_backfill],
		["qilinxing.sync_gear", _chk_qilinxing_sync_gear],
		["flee_spirit.is_xiyou", func(): return not XFleeSpirit._is_xiyou(_tq)],
		["xufeng.save_on", func(): return not XXufeng.xiyou_save_on()],
		["xufeng.after_load", _chk_xufeng_after_load],
		["xufeng.sync_gear", _chk_xufeng_sync_gear],
	]

	for row in table:
		var id: String = row[0]
		var fn: Callable = row[1]
		XState.current = _tq
		var ok: bool = bool(fn.call())
		_check(id, ok, id)

	# 还原所有测试期间改动过的全局开关与状态
	XLobbyCorruption.STAGE_OVERRIDE = saved["lobby_ov"]
	XXiyouNerf.ENABLED = saved["nerf_en"]
	XXiyouNerf.FIRE_RESET = saved["nerf_fire"]
	XHangUp.HEARTSTEEL_MODE_ENABLED = saved["hs_en"]
	XRimuru.REWORK = saved["rimuru"]
	XZhenqi.APPLY_TO_DAMAGE = saved["zq_dmg"]
	XMagicWeapon.SCALE_99_TO_888 = saved["mw_scale"]
	XHelpCard.LEGACY_NOTE_FIX = saved["hc_legacy"]
	XHonghuangTitles.ENABLED = saved["hh_titles"]
	XElementalKing.ENABLED = saved["ek_en"]
	XDemonCrown.CROSS_SAVE_FIX = saved["dc_fix"]
	XDemonCrown.PITY = saved["dc_pity"]
	XXiyouForgeBooks.ENABLED = saved["fb_en"]
	XQilinxing.ENABLED = saved["ql_en"]
	XQilinxing.GAP_BACKFILL = saved["ql_bf"]
	XXufeng.REWORK = saved["xf_rw"]
	XStateEffects.PORT_CAOCAO_TIANHU = saved["se_ct"]
	XStateEffects.FIX_ERUDITION_1450 = saved["se_er"]
	XStateEffects.FIX_MYSTERY_1446_1448 = saved["se_my"]
	XRaven.MP_TUNE_T775 = saved["rv_mp"]
	XYomiJingliu.NO_COUNTER_T775 = saved["ym_nc"]
	XConfig.path_override = prev_cfg_path
	XConfig._loaded_path = "<unloaded>"
	XSave.dir_override = prev_save_dir
	XTestMode.unlock_override = prev_tm_unlock
	XTestMode.state_override = prev_tm_state
	XTestMode.xmas_date_override = prev_tm_xmas
	XState.current = null
	print("TEST_RESULT=" + JSON.stringify({"passed": _passed, "total": _total}))
	get_tree().quit.call_deferred(0 if _passed == _total else 1)
