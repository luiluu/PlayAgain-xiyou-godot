extends Node
## 天启篇四骑士 18 动作像素战斗图集接入专项（T967，XTianqiHorsemenArt，content/tianqi/horsemen/）。
## 一、素材与分流：四骑士 5 张 1728×1152 图集＋混子盾之真身 512×512 存在；旧单张拆件已清理；XDB.img_path 与预载正确。
## 二、外观与 54 格切割：appearances.json 四骑士均 mv_sheet、192×192×54 格逐格精准、朝右不翻转、最近邻 1:1 像素、可见高对齐。
## 三、动作系统：SKILL_MOTIONS 覆盖全部 18 招；近身／投射／施法／技能／防御／道具／受击／回避／濒死／异常／睡眠／倒地播对，dead 停末帧。
## 四、全模式同图与阶段特效：本体／影子／生存战／证道同图、援军与小弟仍占位；做题家一二阶藏法宝层、三阶显且同帧同步并垫在身下、留阶段替换位；
##     混子 1 阶无盾、2 阶开盾、碎盾隐、恢复嘲讽重现、倒地隐；关开关 ENABLED=false 全部回退借壳。
## 五、实机战场合一与西游零改动：XBattleScene 内缩放恒 1.0（solo 与非 solo 一致）、高度光标对齐；西游档普通敌人零变动；选线立绘可读。

var results: Array = []
const DIR := "res://content/tianqi/horsemen/"
const SHEET_SIZE := Vector2(1728, 1152)
const CELL := 192.0


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _ids(tier: String) -> Array:
	return XTier.ids(tier).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id))


func _tianqi_state(line := "war", difficulty := "jianxian") -> XState:
	var lineup := _ids(XTier.WEAK).slice(0, 5)
	var s := XTianqi.start_new_game(3, difficulty, lineup)
	XTianqi.take_pending()
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.map_id = 4
	s.set_variable(20, 36)
	s.flags.tianqi["line"] = line
	XState.current = s
	for id in lineup:
		var a := s.actor(id)
		a.add_param(0, 20000000.0)
		a.recover_all()
	return s


func _xiyou_state() -> XState:
	var s := XState.new_game(3, 8, [9])
	XState.current = s
	return s


func _size(path: String) -> Vector2:
	var t := load(path) as Texture2D
	return t.get_size() if t != null else Vector2.ZERO


func _make_sprite(e: XEnemy) -> XBattlerSprite:
	var sp := XBattlerSprite.new()
	add_child(sp)
	sp.setup(e, 1.0)
	return sp


func _run() -> void:
	XMessageBox.auto = true
	seed(20261227)
	XSave.dir_override = "user://test_xiyou_tianqi_horsemen_art"
	XConfig.path_override = XSave.dir().path_join("options.json")
	DirAccess.make_dir_recursive_absolute(XSave.dir_override)
	_files_and_preload()
	_appearances_54_cells()
	await _motions_and_skills()
	await _horsemen_wiring_and_modes()
	await _battle_scene_scale_and_height()
	await _boss_bar_faces()
	await _xiyou_untouched()
	_portraits()
	XTianqiHorsemenArt.ENABLED = true
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


# ---- 一、素材、旧图清理、XDB 分流与预载 ----

func _files_and_preload() -> void:
	for name in [XTianqiHorsemenArt.DEATH, XTianqiHorsemenArt.WAR, XTianqiHorsemenArt.FAMINE,
			XTianqiHorsemenArt.FAMINE_TREASURES, XTianqiHorsemenArt.PLAGUE]:
		var sz := _size(DIR + name + ".png")
		_check("size_" + name, sz == SHEET_SIZE, sz)
		_check("img_path_" + name, XDB.img_path("sv_enemies", name).ends_with(name + ".png"))
	_check("size_Plague_shield", _size(DIR + XTianqiHorsemenArt.PLAGUE_SHIELD + ".png") == Vector2(512, 512),
		_size(DIR + XTianqiHorsemenArt.PLAGUE_SHIELD + ".png"))
	# 旧单张拆件已彻底清理
	for old_part in ["Tianqi_Horsemen_Famine_sword.png", "Tianqi_Horsemen_Famine_dagger.png", "Tianqi_Horsemen_Famine_book.png"]:
		_check("obsolete_removed_" + old_part, not ResourceLoader.exists(DIR + old_part))
	_check("img_path_unknown", XDB.img_path("sv_enemies", "Tianqi_Horsemen_Nope") == "" and XTianqiHorsemenArt.battler_path("Other") == "")
	# 预载缓存检查
	for line in XTianqiHorsemen.LINES:
		XTianqiHorsemenArt.preload_line(line)
		var paths := XTianqiHorsemenArt.preload_paths(line)
		var all_kept := not paths.is_empty() and paths.all(func(p): return XAppearance._kept.has(str(p)))
		_check("preload_" + line, all_kept, paths)


# ---- 二、外观登记与 54 格切割 ----

func _appearances_54_cells() -> void:
	for line in XTianqiHorsemen.LINES:
		var s := _tianqi_state(line)
		XTianqiHorsemen.prepare(line, s)
		var lg := XBattleLogic.new()
		lg.setup(0, s)
		var kn: XEnemy = lg.enemies[0]
		var look := XAppearance.for_battler(kn)
		_check("app_flags_" + line, look.kind == "frames" and look.sideview and look.facing_right
			and look.native_pixels and look.hold_dead and look.cell == Vector2(CELL, CELL)
			and is_equal_approx(look.scale, 1.0)
			and look.visible_size.x >= 70.0 and look.visible_size.x <= CELL
			and look.visible_size.y >= 140.0 and look.visible_size.y <= CELL
			and look.dead_size.x > look.visible_size.x * 1.35,
			[look.kind, look.sideview, look.facing_right, look.native_pixels, look.hold_dead, look.cell, look.visible_size, look.dead_size])
		# 核对 18 动作 × 3 帧 = 54 格坐标完全正确
		var bad_cells := []
		for i in range(XAppearance.MOTIONS.size()):
			var m: String = XAppearance.MOTIONS[i]
			var base_col := floori(i / 6.0) * 3
			var row := i % 6
			for p in range(3):
				var fr := look.frame(m, p)
				var want := Rect2((base_col + p) * CELL, row * CELL, CELL, CELL)
				if fr.is_empty() or fr.get("rect", Rect2()) != want:
					bad_cells.append([m, p, fr.get("rect", Rect2()), want])
		_check("cells_54_" + line, bad_cells.is_empty(), bad_cells.slice(0, 4))
		# dead 为单向 3 帧不循环
		_check("dead_hold_" + line, look.frame_count("dead") == 3 and not look.is_loop("dead"),
			[look.frame_count("dead"), look.is_loop("dead")])
		lg.end_battle(0)


# ---- 三、招式映射与全动作播放 ----

func _motions_and_skills() -> void:
	# 1. SKILL_MOTIONS 覆盖全部 18 个骑士本体招式（不含 4 个援军／小弟招）
	var non_knight := ["add_attack", "minion_brick", "minion_sneeze", "minion_cheer"]
	var missing := []
	for k in XTianqiHorsemen.SKILL_PERMIT:
		if non_knight.has(k):
			continue
		if not XTianqiHorsemenArt.SKILL_MOTIONS.has(k):
			missing.append(k)
	_check("skill_motions_complete", missing.is_empty(), missing)
	# 所有映射值均为合法 18 动作名
	var invalid := []
	for k in XTianqiHorsemenArt.SKILL_MOTIONS:
		var m := str(XTianqiHorsemenArt.SKILL_MOTIONS[k])
		if not XAppearance.MOTIONS.has(m):
			invalid.append([k, m])
	_check("skill_motions_valid", invalid.is_empty(), invalid)

	# 2. 实际精灵按类播放动作（待机、近身、投射、施法、技能、受击、防御、濒死、异常、睡眠、倒地）
	var s := _tianqi_state("death")
	XTianqiHorsemen.prepare("death", s)
	var lg := XBattleLogic.new()
	lg.setup(0, s)
	var kn: XEnemy = lg.enemies[0]
	var sp := _make_sprite(kn)
	await get_tree().process_frame
	var body := sp.sprite as Sprite2D
	_check("sprite_facing_right_nearest", not body.flip_h
		and body.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and is_equal_approx(sp.body_scale, 1.0)
		and sp.height() >= 150.0 and sp.height() <= CELL
		and sp.width() >= 80.0 and sp.width() <= CELL,
		[body.flip_h, body.texture_filter, sp.body_scale, sp.width(), sp.height()])
	var gsh := sp.get_node_or_null("horsemen_ground_shadow")
	var stand_rx: float = float(gsh.rx) if gsh != null else 0.0
	_check("ground_shadow_standing", gsh != null and gsh.visible and stand_rx >= 36.0 and stand_rx <= 90.0,
		[gsh != null, gsh.visible if gsh else false, stand_rx])
	_check("sprite_no_breathing_meta", not XSvEnemy.breathing(kn).on)
	# 各类招式动作校验
	_check("act_motion_melee", XTianqiHorsemenArt.action_motion(kn, {"tianqi_horseman": "follow"}) == "thrust"
		and XTianqiHorsemenArt.action_motion(kn, {"tianqi_horseman": "holy_sword"}) == "swing")
	_check("act_motion_missile", XTianqiHorsemenArt.action_motion(kn, {"tianqi_horseman": "crackle"}) == "missile"
		and XTianqiHorsemenArt.action_motion(kn, {"tianqi_horseman": "bomb"}) == "missile")
	_check("act_motion_spell_chant", XTianqiHorsemenArt.action_motion(kn, {"tianqi_horseman": "wave"}) == "spell"
		and XTianqiHorsemenArt.action_motion(kn, {"tianqi_horseman": "red"}) == "chant")
	_check("act_motion_skill_guard_item", XTianqiHorsemenArt.action_motion(kn, {"tianqi_horseman": "finale"}) == "skill"
		and XTianqiHorsemenArt.action_motion(kn, {"tianqi_horseman": "blue"}) == "guard"
		and XTianqiHorsemenArt.action_motion(kn, {"tianqi_horseman": "holy"}) == "item")

	# 非循环出手动作（swing）播 3 帧后自动回到待机 walk
	sp.set_motion("swing")
	_check("motion_swing_rect0", body.region_rect == Rect2(3 * CELL, 1 * CELL, CELL, CELL), body.region_rect)
	for _i in range(XBattlerSprite.MOTION_SPEED):
		sp.motion_tick()
	_check("motion_swing_rect1", body.region_rect == Rect2(4 * CELL, 1 * CELL, CELL, CELL), body.region_rect)
	for _i in range(2 * XBattlerSprite.MOTION_SPEED):
		sp.motion_tick()
	_check("motion_swing_returns_walk", sp.motion == "walk", sp.motion)

	# 受击 damage 播完回待机
	sp.set_motion("damage")
	_check("motion_damage_rect0", body.region_rect == Rect2(0, 4 * CELL, CELL, CELL), body.region_rect)
	for _i in range(3 * XBattlerSprite.MOTION_SPEED):
		sp.motion_tick()
	_check("motion_damage_returns_walk", sp.motion == "walk", sp.motion)

	# 濒死（HP < 25%）
	sp.view = {"hp": 100.0, "mhp": 1000.0, "dead": false, "guarding": false, "state_motion": 0}
	sp.refresh_idle()
	_check("idle_dying", sp.motion == "dying" and body.region_rect == Rect2(6 * CELL, 2 * CELL, CELL, CELL), [sp.motion, body.region_rect])

	# 防御（优先于濒死）
	sp.view.guarding = true
	sp.refresh_idle()
	_check("idle_guard", sp.motion == "guard" and body.region_rect == Rect2(0, 3 * CELL, CELL, CELL), [sp.motion, body.region_rect])

	# 异常（state_motion == 1）
	sp.view.guarding = false
	sp.view.state_motion = 1
	sp.refresh_idle()
	_check("idle_abnormal", sp.motion == "abnormal" and body.region_rect == Rect2(6 * CELL, 3 * CELL, CELL, CELL), [sp.motion, body.region_rect])

	# 睡眠（state_motion == 2）
	sp.view.state_motion = 2
	sp.refresh_idle()
	_check("idle_sleep", sp.motion == "sleep" and body.region_rect == Rect2(6 * CELL, 4 * CELL, CELL, CELL), [sp.motion, body.region_rect])

	# 倒地：播完 3 帧停在末帧（第 2 帧），collapse 不隐身碎裂
	sp.view.dead = true
	sp.view.state_motion = 3
	sp.refresh_idle()
	_check("idle_dead_start", sp.motion == "dead" and body.region_rect == Rect2(6 * CELL, 5 * CELL, CELL, CELL), [sp.motion, body.region_rect])
	for _i in range(4 * XBattlerSprite.MOTION_SPEED):
		sp.motion_tick()
	_check("dead_holds_last_frame", sp.motion == "dead" and sp._frame == 2
		and body.region_rect == Rect2(8 * CELL, 5 * CELL, CELL, CELL), [sp.motion, sp._frame, body.region_rect])
	await sp.collapse()
	XTianqiHorsemenArt.update_sprite(sp)
	var dead_rx: float = float(gsh.rx) if gsh != null else 0.0
	_check("ground_shadow_widens_on_dead", gsh != null and gsh.visible and dead_rx > stand_rx * 1.25,
		[stand_rx, dead_rx])
	_check("collapse_keeps_dead_visible", sp.motion == "dead" and body.modulate.a > 0.9, [sp.motion, body.modulate.a])
	sp.queue_free()
	lg.end_battle(0)


# ---- 四、全模式同图、做题家双层同步与替换位、混子盾之真身、开关回退 ----

func _horsemen_wiring_and_modes() -> void:
	var shell_id := int(XTianqiHorsemen.data().shell_enemy.knight)
	var shell_name := str(XDB.rec("Enemies", shell_id).battlerName)

	# 1. 四骑士在 body／shadow／survival／zhengdao 下全走同一套新图
	for line in XTianqiHorsemen.LINES:
		var want := XTianqiHorsemenArt.battler_name_for(line)
		for pair in [["body", "jianxian"], ["shadow", "jianxian"], ["survival", "jianxian"], ["body", "zhengdao"]]:
			var st := _tianqi_state(line, pair[1])
			XTianqiHorsemen.prepare(line, st, pair[0])
			var lg := XBattleLogic.new()
			lg.setup(0, st)
			var kn: XEnemy = lg.enemies[0]
			_check("mode_%s_%s_%s" % [line, pair[0], pair[1]],
				str(kn.horseman.rec.battlerName) == want and XTianqiHorsemenArt.is_animated_knight(kn),
				kn.horseman.rec.battlerName)
			lg.end_battle(0)

	# 2. 战争援军与混子小弟仍用占位，不走骑士动作
	var sw := _tianqi_state("war")
	XTianqiHorsemen.prepare("war", sw)
	var lg_w := XBattleLogic.new()
	lg_w.setup(0, sw)
	var add_w: XEnemy = lg_w.enemies[1]
	_check("war_add_placeholder", str(add_w.horseman.rec.battlerName) != XTianqiHorsemenArt.WAR
		and not XTianqiHorsemenArt.is_animated_knight(add_w)
		and XTianqiHorsemenArt.action_motion(add_w, {"tianqi_horseman": "add_attack"}) == "")
	lg_w.end_battle(0)

	# 3. 饥荒做题家：一二阶只显身体层，三阶显法宝层（垫在身体层后、最近邻、同帧同步）；预留阶段替换位
	_check("famine_stage_slot", XTianqiHorsemenArt.famine_battler_for_phase(1) == XTianqiHorsemenArt.FAMINE
		and XTianqiHorsemenArt.famine_battler_for_phase(2) == XTianqiHorsemenArt.FAMINE
		and XTianqiHorsemenArt.famine_battler_for_phase(3) == XTianqiHorsemenArt.FAMINE)
	var sf := _tianqi_state("famine")
	XTianqiHorsemen.prepare("famine", sf)
	var lg_f := XBattleLogic.new()
	lg_f.setup(0, sf)
	var kn_f: XEnemy = lg_f.enemies[0]
	var sp_f := _make_sprite(kn_f)
	await get_tree().process_frame
	var body_f := sp_f.sprite as Sprite2D
	var layer := body_f.get_node_or_null("horsemen_famine_treasures") as Sprite2D
	_check("famine_p1_treasures_hidden", layer != null and not layer.visible and layer.show_behind_parent)
	# 升到 2 阶（资历 5）：仍隐藏法宝层
	XTianqiHorsemen.fight(lg_f).seniority = 5
	XTianqiHorsemen.after_action(lg_f, lg_f.actors[0])
	await get_tree().process_frame
	_check("famine_p2_treasures_hidden", int(XTianqiHorsemen.fight(lg_f).phase) == 2 and not layer.visible)
	# 升到 3 阶悟道（资历 10）：显现法宝层并与身体层逐格同步
	XTianqiHorsemen.fight(lg_f).seniority = 10
	XTianqiHorsemen.after_action(lg_f, lg_f.actors[0])
	sp_f.set_motion("skill")
	for _i in range(XBattlerSprite.MOTION_SPEED):
		sp_f.motion_tick()
	await get_tree().process_frame
	_check("famine_p3_treasures_synced", layer.visible and layer.texture != null
		and layer.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and layer.region_rect == body_f.region_rect and layer.offset == body_f.offset
		and layer.region_rect == Rect2(4 * CELL, 3 * CELL, CELL, CELL),
		[layer.visible, layer.region_rect, body_f.region_rect])
	sp_f.queue_free()
	lg_f.end_battle(0)

	# 4. 瘟疫混子：本体新图、小弟占位；1 阶无盾、2 阶开盾、碎盾隐、恢复嘲讽重现、倒地隐
	var spg := _tianqi_state("plague")
	XTianqiHorsemen.prepare("plague", spg)
	var lg_p := XBattleLogic.new()
	lg_p.setup(0, spg)
	var kn_p: XEnemy = lg_p.enemies[0]
	var min_p: XEnemy = lg_p.enemies[1]
	_check("plague_new_art_minion_shell", str(kn_p.horseman.rec.battlerName) == XTianqiHorsemenArt.PLAGUE
		and not XTianqiHorsemenArt.is_animated_knight(min_p))
	var sp_p := _make_sprite(kn_p)
	await get_tree().process_frame
	var sh1 := sp_p.get_node_or_null("horsemen_plague_shield") as Sprite2D
	_check("plague_p1_no_shield", sh1 == null or not sh1.visible)
	kn_p.hp = kn_p.mhp * 0.55
	kn_p.refresh_resources()
	XTianqiHorsemen.after_action(lg_p, lg_p.actors[0])
	await get_tree().process_frame
	var sh2 := sp_p.get_node_or_null("horsemen_plague_shield") as Sprite2D
	_check("plague_p2_shield_shown", sh2 != null and sh2.visible and sh2.texture != null
		and sh2.scale == XTianqiHorsemenArt.SHIELD_SCALE
		and absf(sh2.position.x - XTianqiHorsemenArt.SHIELD_OFFSET.x) < 1.0,
		[sh2.visible if sh2 else false, sh2.scale if sh2 else Vector2.ZERO, sh2.position if sh2 else Vector2.ZERO])
	lg_p.turn = 3
	XTianqiHorsemen.hp_damage(lg_p, lg_p.actors[0], kn_p, kn_p.mhp * 0.30)
	await get_tree().process_frame
	_check("plague_broken_shield_hidden", not sh2.visible)
	lg_p.turn = 5
	XTianqiHorsemen.start_turn(lg_p)
	await get_tree().process_frame
	_check("plague_recover_shield_shown", sh2.visible)
	kn_p.hp = 0.0
	kn_p.add_state(1)
	await get_tree().process_frame
	_check("plague_dead_shield_hidden", not sh2.visible)
	sp_p.queue_free()
	lg_p.end_battle(0)

	# 5. 回退开关 ENABLED = false：四骑士全回退借壳且无动画／特效
	XTianqiHorsemenArt.ENABLED = false
	for line in XTianqiHorsemen.LINES:
		var s_off := _tianqi_state(line)
		XTianqiHorsemen.prepare(line, s_off)
		var lg_off := XBattleLogic.new()
		lg_off.setup(0, s_off)
		var kn_off: XEnemy = lg_off.enemies[0]
		_check("switch_off_" + line, str(kn_off.horseman.rec.battlerName) == shell_name
			and not XTianqiHorsemenArt.is_animated_knight(kn_off)
			and XTianqiHorsemenArt.action_motion(kn_off, {"tianqi_horseman": "bash"}) == "")
		lg_off.end_battle(0)
	XTianqiHorsemenArt.ENABLED = true


# ---- 五、实机 XBattleScene 尺寸（solo 与非 solo 一致）、高度与光标对齐 ----

func _battle_scene_scale_and_height() -> void:
	for line in ["death", "war"]:  # death 为 solo=true，war 为 solo=false
		var s := _tianqi_state(line)
		XTianqiHorsemen.prepare(line, s, "body")
		var sc := XBattleScene.new()
		sc.fade_in = false
		sc.setup(1, false, true, {})
		add_child(sc)
		await get_tree().process_frame
		var kn: XEnemy = sc.logic.enemies[0]
		var sp: XBattlerSprite = sc.sprites[kn]
		var body := sp.sprite as Sprite2D
		_check("scene_scale_1x_" + line, is_equal_approx(sp.body_scale, 1.0)
			and is_equal_approx(body.offset.y, -CELL / 2.0)
			and (sp.cursor == null or is_equal_approx(sp.cursor.position.y, -sp.height())),
			[sp.body_scale, body.offset.y, sp.height(), sp.cursor.position.y if sp.cursor else 0.0])
		# 名牌位于脚底以下，不压脚和鞋
		await get_tree().process_frame
		var gbox: Control = sc.gauges[kn].box
		_check("nameplate_below_feet_" + line, XTianqiHorsemenArt.nameplate_drop(kn) > 27.0
			and gbox.position.y > sp.position.y,
			[gbox.position.y, sp.position.y, XTianqiHorsemenArt.nameplate_drop(kn)])
		sc.queue_free()
		await get_tree().process_frame


# ---- 血条头像：四骑士都取自本人图集，做题家换阶段不闪回旧脸 ----

func _boss_bar_faces() -> void:
	for line in XTianqiHorsemen.LINES:
		var s := _tianqi_state(line)
		XTianqiHorsemen.prepare(line, s, "body")
		var sc := XBattleScene.new()
		sc.fade_in = false
		sc.setup(1, false, true, {})
		add_child(sc)
		await get_tree().process_frame
		var want := XTianqiHorsemenArt.battler_name_for(line) + ".png"
		_check("boss_face_own_" + line, _face_is(sc.boss_hp, want), sc.boss_hp._face_tex)
		if line == "famine":
			XTianqiHorsemen.fight(sc.logic).seniority = 10
			XTianqiHorsemen.after_action(sc.logic, sc.logic.actors[0])
			await get_tree().process_frame
			sc.boss_hp._refresh_identity()
			_check("boss_face_after_phase", int(XTianqiHorsemen.fight(sc.logic).phase) == 3 and _face_is(sc.boss_hp, want), sc.boss_hp._face_tex)
		sc.queue_free()
		await get_tree().process_frame


func _face_is(bar, want: String) -> bool:
	var head := bar._face_tex as AtlasTexture
	return head != null and head.atlas.resource_path.ends_with(want) and Rect2(0, 0, CELL, CELL).encloses(head.region)


# ---- 六、西游档零改动 ----

func _xiyou_untouched() -> void:
	var s := _xiyou_state()
	var lg := XBattleLogic.new()
	lg.setup(1, s)
	var e: XEnemy = lg.enemies[0]
	var sp := _make_sprite(e)
	await get_tree().process_frame
	var body := sp.sprite as Sprite2D
	_check("xiyou_no_horsemen_art", not body.has_meta("xhorsemen_art")
		and not XTianqiHorsemenArt.is_animated_knight(e)
		and XTianqiHorsemenArt.action_motion(e, {"id": 1}) == ""
		and is_equal_approx(XTianqiHorsemenArt.nameplate_drop(e), 0.0)
		and sp.get_node_or_null("horsemen_ground_shadow") == null
		and body.get_node_or_null("horsemen_famine_treasures") == null
		and not XBossHpBar.face_for(e) is AtlasTexture
		and sp.get_node_or_null("horsemen_plague_shield") == null)
	sp.queue_free()
	lg.end_battle(0)


# ---- 七、选线立绘复核 ----

func _portraits() -> void:
	var bad := []
	for k in XTianqiHorsemen.LINES:
		var t := XTianqiLook.portrait(k)
		if t == null or t.get_size() != Vector2(512, 768):
			bad.append(k)
	_check("line_portraits_ready", bad.is_empty(), bad)
