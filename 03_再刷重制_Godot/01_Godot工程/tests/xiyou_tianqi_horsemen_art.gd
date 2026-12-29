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
const TestEnv = preload("res://tests/xiyou_test_env.gd")


class SceneProbe extends XBattleScene:
	var follow_hit_motions := []

	# 保留场景的逐帧刷新，单独用真实行动日志驱动演出。
	func _main() -> void:
		pass

	func _hit_visual(log: Dictionary) -> bool:
		if log.skill.get("tianqi_horseman") == "follow":
			follow_hit_motions.append(sprites[log.user].motion)
		return super._hit_visual(log)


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
	TestEnv.isolate("xiyou_tianqi_horsemen_art")
	_files_and_preload()
	_appearances_54_cells()
	await _sprite_motions()
	await _played_actions()
	await _horsemen_wiring_and_modes()
	await _battle_scene_scale_and_height()
	await _boss_bar_faces()
	await _shifted_sheet()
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

func _sprite_motions() -> void:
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


func _battle(line: String, mode := "body") -> SceneProbe:
	var s := _tianqi_state(line)
	XTianqiHorsemen.prepare(line, s, mode)
	var sc := SceneProbe.new()
	sc.fade_in = false
	sc.setup(1, false, true, {})
	add_child(sc)
	return sc


func _played_actions() -> void:
	var death := XTianqiHorsemen.knight("death")
	var war := XTianqiHorsemen.knight("war")
	var famine := XTianqiHorsemen.knight("famine")
	# [回合、触发条件、出招键、应播动作]。主招由 decide 选，追加只允许由 act 结算产生。
	var cases := [
		["death", "body", [
			[1, {}, "red", ["chant", "thrust"]],
			[1, {}, "blue", ["guard", "thrust"]],
			[1, {}, "holy", ["item", "thrust"]],
			[int(death.holy_sword.every), {"acted": 1}, "holy_sword", ["swing", "thrust"]],
			[6, {"acted": 0, "finale": death.finale.full}, "finale", ["skill"]],
		]],
		["death", "shadow", [[2, {}, "doom_cast", ["spell"]]]],
		["war", "body", [
			[1, {"sparks": 0}, "kindle", ["chant"]],
			[1, {"sparks": 0}, "wave", ["spell"]],
			[2, {"sparks": 0, "cd": {"kindle": 3}}, "crackle", ["missile"]],
			[3, {"sparks": war.bomb.need}, "bomb", ["missile"]],
			[4, {"sparks": war.sparks.full}, "fireworks", ["skill"]],
		]],
		["famine", "body", [
			[1, {}, "sea", ["spell"]],
			[1, {}, "landing", ["thrust"]],
			[int(famine.bankrupt.every), {"acted": 0, "seniority": 5}, "bankrupt", ["swing"]],
			[int(famine.sword_rain.every), {"acted": 0, "seniority": 10}, "sword_rain", ["skill"]],
		]],
		["plague", "body", [[1, {}, "bash", ["thrust"]]]],
		["plague", "shadow", [[1, {}, "defy_cry", ["skill"]]]],
	]
	for group in cases:
		var sc := _battle(group[0], group[1])
		var lg := sc.logic
		var kn: XEnemy = lg.enemies[0]
		var f := XTianqiHorsemen.fight(lg)
		for row in group[2]:
			lg.turn = row[0]
			for key in row[1]:
				if key == "acted":
					f.acted[kn] = row[1][key]
				else:
					f[key] = row[1][key]
			var pick := lg.decide(kn)
			await _observe_action(sc, kn, lg.act(kn, pick[0], pick[1]), row[2], row[3])
		sc.queue_free()
		await get_tree().process_frame


func _observe_action(sc: SceneProbe, kn: XEnemy, logs: Array, key: String, expected: Array) -> void:
	var sp: XBattlerSprite = sc.sprites[kn]
	var body := sp.sprite as Sprite2D
	var observed := []
	var cells := {}
	var sample := func() -> void:
		var m := sp.motion
		if m == "walk":
			return
		if observed.is_empty() or observed.back() != m:
			observed.append(m)
		if not cells.has(m):
			cells[m] = {}
		cells[m][body.region_rect] = true
	var actions := logs.filter(func(log): return log.type == "action" and log.user == kn)
	var follow_hits := logs.filter(func(log): return log.type == "hit" and log.user == kn and log.skill.get("tianqi_horseman") == "follow")
	sc.follow_hit_motions.clear()
	get_tree().physics_frame.connect(sample)
	await sc._play(logs)
	get_tree().physics_frame.disconnect(sample)
	var all_frames := true
	for m in expected:
		for i in range(3):
			var region: Rect2 = sp.look.frame(m, i).rect
			all_frames = all_frames and cells.get(m, {}).has(region)
	var follow_expected := ["thrust"] if expected.size() == 2 else []
	_check("played_" + key, actions.size() == 1 and actions[0].skill.tianqi_horseman == key
		and follow_hits.size() == follow_expected.size() and sc.follow_hit_motions == follow_expected
		and observed == expected and all_frames and sp.motion == "walk",
		[actions.map(func(log): return log.skill.tianqi_horseman), observed, cells, sc.follow_hit_motions.duplicate(), sp.motion])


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
		var sc := _battle(line)
		var kn: XEnemy = sc.logic.enemies[0]
		var expected := XTianqiHorsemenArt.battler_name_for(line) + ".png"
		var head := sc.boss_hp._face_tex as AtlasTexture
		_check("boss_face_own_" + line, head != null and head.atlas.resource_path.ends_with(expected)
			and _covers_head(head.atlas, head.region), head.region if head else Rect2())
		_check_otb_face(kn, head, line)
		if line == "famine":
			XTianqiHorsemen.fight(sc.logic).seniority = 10
			await sc._play(sc.logic.act(sc.logic.actors[0], XDB.rec("Skills", XBattleLogic.GUARD_SKILL), null))
			await get_tree().physics_frame
			head = sc.boss_hp._face_tex as AtlasTexture
			_check("boss_face_after_phase", int(XTianqiHorsemen.fight(sc.logic).phase) == 3
				and head != null and head.atlas.resource_path.ends_with(expected)
				and _covers_head(head.atlas, head.region), head.region if head else Rect2())
		sc.queue_free()
		await get_tree().process_frame


func _covers_head(tex: Texture2D, region: Rect2) -> bool:
	var cell := Rect2i(0, 0, int(CELL), int(CELL))
	if not region.has_area() or not Rect2(cell).encloses(region):
		return false
	var idle := tex.get_image()
	if idle.is_compressed():
		idle.decompress()
	idle = idle.get_region(cell)
	var visible := idle.get_used_rect()
	var band := Rect2i(visible.position, Vector2i(visible.size.x, ceili(visible.size.y / 3.0)))
	var pixels := idle.get_region(band).get_used_rect()
	pixels.position += band.position
	return pixels.has_area() and region.encloses(Rect2(pixels))


func _check_otb_face(kn: XEnemy, head: AtlasTexture, label: String) -> void:
	var icon := XOTBBar.Icon.new(kn)
	_check("otb_face_own_" + label, head != null and icon.face.texture == head.atlas
		and icon.head_rect == head.region and _covers_head(icon.face.texture, icon.head_rect), icon.head_rect)
	icon.free()


func _shifted_sheet() -> void:
	# 同样的 54 格，以战争图集的资源键加载合成像素。每格的头、身、脚都偏在右侧。
	var path := DIR + XTianqiHorsemenArt.WAR + ".png"
	var saved: Texture2D = XAppearance.kept_load(path)
	var img := Image.create_empty(int(SHEET_SIZE.x), int(SHEET_SIZE.y), false, Image.FORMAT_RGBA8)
	var head := Rect2i(172, 101, 16, 22)
	var body := Rect2i(166, 123, 24, 69)
	for y in range(6):
		for x in range(9):
			var offset := Vector2i(x, y) * int(CELL)
			img.fill_rect(Rect2i(head.position + offset, head.size), Color.GOLD)
			img.fill_rect(Rect2i(body.position + offset, body.size), Color.RED)
	var texture := ImageTexture.create_from_image(img)
	XAppearance._kept[path] = texture
	var sc := _battle("war")
	var kn: XEnemy = sc.logic.enemies[0]
	var sp: XBattlerSprite = sc.sprites[kn]
	var face := sc.boss_hp._face_tex as AtlasTexture
	_check("shifted_boss_face", face != null and face.atlas == texture and face.region.encloses(Rect2(head))
		and _covers_head(texture, face.region), face.region if face else Rect2())
	_check_otb_face(kn, face, "shifted")
	sc._target_mode = "enemy"
	sc._target_pool = [kn]
	sp.selected = true
	sp.show_cursor = true
	await get_tree().process_frame
	await get_tree().process_frame
	var bounds := Rect2(body.merge(head))
	var foot := Vector2(bounds.get_center().x - CELL / 2.0, 0)
	var pos := sc._origin + sp.position + foot
	var expected := Rect2(sp.position + bounds.position - Vector2(CELL / 2.0, CELL), bounds.size)
	var rect := XBattleScene.body_rect(sp)
	_check("shifted_body_rect", rect.size == expected.size and rect.position.distance_to(expected.position) <= 0.5, rect)
	# 点身体右侧的脚底，距旧中心超过点选半径。
	_check("shifted_point_hit", sc._nearest_target(pos - Vector2(0, 1)) == kn)
	_check("shifted_cursor", sp.cursor != null and sp.cursor.visible
		and absf(sp.cursor.position.x - foot.x) <= 0.5 and sp.cursor.position.y == -bounds.size.y,
		sp.cursor.position if sp.cursor else Vector2.ZERO)
	var shadow := sp.get_node_or_null("horsemen_ground_shadow") as XTianqiHorsemenArt.GroundShadow
	_check("shifted_shadow", shadow != null and shadow.visible and sp.cursor != null
		and shadow.position.x == sp.cursor.position.x and absf(shadow.position.x - foot.x) <= 0.5
		and shadow.rx == 36.0, shadow.position if shadow else Vector2.ZERO)
	sc.queue_free()
	await get_tree().process_frame
	XAppearance._kept[path] = saved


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
	# 智甚变身使用另一张 192 格侧视图，行动条仍应缩放整格。
	var transformed := XEnemy.new().setup(891, 3, 100.0)
	var icon := XOTBBar.Icon.new(transformed)
	_check("xiyou_192_otb_whole_cell", icon.face.region_enabled and icon.face.region_rect.size == Vector2(CELL, CELL)
		and not icon.head_rect.has_area() and not XSkinOTBBar.Disk.sv_sheet(icon), icon.face.region_rect)
	icon.free()


# ---- 七、选线立绘复核 ----

func _portraits() -> void:
	var bad := []
	for k in XTianqiHorsemen.LINES:
		var t := XTianqiLook.portrait(k)
		if t == null or t.get_size() != Vector2(512, 768):
			bad.append(k)
	_check("line_portraits_ready", bad.is_empty(), bad)
