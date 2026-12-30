extends Node
## 天启篇四骑士与小怪／援军 18 动作像素战斗图集接入专项（T967／T999／T1004，XTianqiHorsemenArt，content/tianqi/horsemen/）。
## 一、素材与分流：四骑士 8 张 1728×1152＋小怪／援军 5 张 1152×768（灯芯／塌团／板砖／喷嚏／喇叭）＋混子盾 512×512 存在；旧拆件已清理；预载齐全。
## 二、外观与 54 格切割：appearances.json 全员均 mv_sheet、192/128 格逐格精准、朝右、最近邻 1:1、可见高对齐。
## 三、动作系统：四骑士 18 招＋灯芯普攻 S06 thrust＋塌团被吞前 S05 evade 后缩与吞完消失＋混子三小弟 3 招经真实演出全部播对，受击／濒死／异常／睡眠／倒地停末帧与重召恢复待机。
## 四、阶段与全模式：35 层影子与开场生存战做题家固定一阶；开场生存战小怪仍用 31／514 不换；36 层本体战 1→2→3 阶身体与对应法宝层同帧原子切换、物理帧换格零错帧；Boss 血条与行动条头像同步切换；ENABLED=false 全部回退底壳。
## 五、实机布局、同种子无感与西游零改动：1:1 尺寸、小怪比骑士矮、名牌血条影子点选互不遮挡；换图开关开／关同种子四条线战斗结果逐项一致；西游档零变动。

var results: Array = []
const DIR := "res://content/tianqi/horsemen/"
const KNIGHT_SHEET := Vector2(1728, 1152)
const MINION_SHEET := Vector2(1152, 768)
const CELL := 192.0
const MINION_CELL := 128.0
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
	_same_battle_result_with_or_without_art()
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
	for name in [XTianqiHorsemenArt.DEATH, XTianqiHorsemenArt.WAR,
			XTianqiHorsemenArt.FAMINE_P1, XTianqiHorsemenArt.FAMINE_P2, XTianqiHorsemenArt.FAMINE_P2_TREASURES,
			XTianqiHorsemenArt.FAMINE, XTianqiHorsemenArt.FAMINE_TREASURES, XTianqiHorsemenArt.PLAGUE]:
		var sz := _size(DIR + name + ".png")
		_check("size_" + name, sz == KNIGHT_SHEET, sz)
		_check("img_path_" + name, XDB.img_path("sv_enemies", name).ends_with(name + ".png"))
	for name in [XTianqiHorsemenArt.WAR_WICK, XTianqiHorsemenArt.FAMINE_DOUGH,
			XTianqiHorsemenArt.PLAGUE_BRICK, XTianqiHorsemenArt.PLAGUE_SNEEZE, XTianqiHorsemenArt.PLAGUE_HORN]:
		var sz := _size(DIR + name + ".png")
		_check("size_" + name, sz == MINION_SHEET, sz)
		_check("img_path_" + name, XDB.img_path("sv_enemies", name).ends_with(name + ".png"))
	_check("size_Plague_shield", _size(DIR + XTianqiHorsemenArt.PLAGUE_SHIELD + ".png") == Vector2(512, 512),
		_size(DIR + XTianqiHorsemenArt.PLAGUE_SHIELD + ".png"))
	for old_part in ["Tianqi_Horsemen_Famine_sword.png", "Tianqi_Horsemen_Famine_dagger.png", "Tianqi_Horsemen_Famine_book.png"]:
		_check("obsolete_removed_" + old_part, not ResourceLoader.exists(DIR + old_part))
	_check("img_path_unknown", XDB.img_path("sv_enemies", "Tianqi_Horsemen_Nope") == "" and XTianqiHorsemenArt.battler_path("Other") == "")
	var want_preload := {"death": 1, "war": 2, "famine": 6, "plague": 5}
	for line in XTianqiHorsemen.LINES:
		XTianqiHorsemenArt.preload_line(line)
		var paths := XTianqiHorsemenArt.preload_paths(line)
		var want_n := int(want_preload[line])
		var all_kept := paths.size() == want_n and paths.all(func(p): return XAppearance._kept.has(str(p)))
		_check("preload_" + line, all_kept, [paths.size(), want_n, paths])


# ---- 二、外观登记与 54 格切割（骑士 192 格 + 做题家 1/2/3 阶 + 混子三小弟 128 格） ----

func _check_54_cells(look: XAppearance, cell_sz: float, tag: String) -> void:
	var bad_cells := []
	for i in range(XAppearance.MOTIONS.size()):
		var m: String = XAppearance.MOTIONS[i]
		var base_col := floori(i / 6.0) * 3
		var row := i % 6
		for p in range(3):
			var fr := look.frame(m, p)
			var want := Rect2((base_col + p) * cell_sz, row * cell_sz, cell_sz, cell_sz)
			if fr.is_empty() or fr.get("rect", Rect2()) != want:
				bad_cells.append([m, p, fr.get("rect", Rect2()), want])
	_check("cells_54_" + tag, bad_cells.is_empty(), bad_cells.slice(0, 4))
	_check("dead_hold_" + tag, look.frame_count("dead") == 3 and not look.is_loop("dead"),
		[look.frame_count("dead"), look.is_loop("dead")])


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
		_check_54_cells(look, CELL, line)
		lg.end_battle(0)
	# 做题家二阶、三阶身体层独立检查
	for bn in [XTianqiHorsemenArt.FAMINE_P2, XTianqiHorsemenArt.FAMINE]:
		var flook := XAppearance.for_image("sv_enemies/" + bn)
		_check("app_flags_" + bn, flook.sideview and flook.facing_right and flook.native_pixels
			and flook.hold_dead and flook.cell == Vector2(CELL, CELL) and flook.visible_size.y >= 150.0,
			[flook.cell, flook.visible_size])
		_check_54_cells(flook, CELL, bn)
	# 混子三个小弟：128×128×54 格，比骑士矮
	var spg := _tianqi_state("plague")
	XTianqiHorsemen.prepare("plague", spg)
	var lg_p := XBattleLogic.new()
	lg_p.setup(0, spg)
	var kn_h := XAppearance.for_battler(lg_p.enemies[0]).visible_size.y
	for i in range(3):
		var m: XEnemy = lg_p.enemies[i + 1]
		var mkey: String = ["A", "B", "C"][i]
		var mlook := XAppearance.for_battler(m)
		_check("app_minion_" + mkey, mlook.kind == "frames" and mlook.sideview and mlook.facing_right
			and mlook.native_pixels and mlook.hold_dead and mlook.cell == Vector2(MINION_CELL, MINION_CELL)
			and is_equal_approx(mlook.scale, 1.0)
			and mlook.visible_size.y >= 65.0 and mlook.visible_size.y < kn_h * 0.75,
			[mlook.cell, mlook.visible_size, kn_h])
		_check_54_cells(mlook, MINION_CELL, "minion_" + mkey)
	lg_p.end_battle(0)
	# 战争援军·灯芯 & 饥荒小怪·塌团：128×128×54 格，朝右原生像素，倒地停末帧，比骑士矮
	for pair in [["war", XTianqiHorsemenArt.WAR_WICK, "wick"], ["famine", XTianqiHorsemenArt.FAMINE_DOUGH, "dough"]]:
		var sa := _tianqi_state(pair[0])
		XTianqiHorsemen.prepare(pair[0], sa)
		var lga := XBattleLogic.new()
		lga.setup(0, sa)
		var kh := XAppearance.for_battler(lga.enemies[0]).visible_size.y
		var ad: XEnemy = lga.enemies[1]
		var alook := XAppearance.for_battler(ad)
		_check("app_" + pair[2], str(ad.horseman.rec.battlerName) == pair[1]
			and alook.kind == "frames" and alook.sideview and alook.facing_right
			and alook.native_pixels and alook.hold_dead and alook.cell == Vector2(MINION_CELL, MINION_CELL)
			and is_equal_approx(alook.scale, 1.0)
			and alook.visible_size.y >= 55.0 and alook.visible_size.y < kh * 0.75
			and alook.dead_size.x > alook.visible_size.x * 1.4,
			[ad.horseman.rec.battlerName, alook.cell, alook.visible_size, alook.dead_size, kh])
		_check_54_cells(alook, MINION_CELL, pair[2])
		lga.end_battle(0)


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
	sp.set_motion("swing")
	_check("motion_swing_rect0", body.region_rect == Rect2(3 * CELL, 1 * CELL, CELL, CELL), body.region_rect)
	for _i in range(XBattlerSprite.MOTION_SPEED):
		sp.motion_tick()
	_check("motion_swing_rect1", body.region_rect == Rect2(4 * CELL, 1 * CELL, CELL, CELL), body.region_rect)
	for _i in range(2 * XBattlerSprite.MOTION_SPEED):
		sp.motion_tick()
	_check("motion_swing_returns_walk", sp.motion == "walk", sp.motion)

	sp.set_motion("damage")
	_check("motion_damage_rect0", body.region_rect == Rect2(0, 4 * CELL, CELL, CELL), body.region_rect)
	for _i in range(3 * XBattlerSprite.MOTION_SPEED):
		sp.motion_tick()
	_check("motion_damage_returns_walk", sp.motion == "walk", sp.motion)

	sp.view = {"hp": 100.0, "mhp": 1000.0, "dead": false, "guarding": false, "state_motion": 0}
	sp.refresh_idle()
	_check("idle_dying", sp.motion == "dying" and body.region_rect == Rect2(6 * CELL, 2 * CELL, CELL, CELL), [sp.motion, body.region_rect])

	sp.view.guarding = true
	sp.refresh_idle()
	_check("idle_guard", sp.motion == "guard" and body.region_rect == Rect2(0, 3 * CELL, CELL, CELL), [sp.motion, body.region_rect])

	sp.view.guarding = false
	sp.view.state_motion = 1
	sp.refresh_idle()
	_check("idle_abnormal", sp.motion == "abnormal" and body.region_rect == Rect2(6 * CELL, 3 * CELL, CELL, CELL), [sp.motion, body.region_rect])

	sp.view.state_motion = 2
	sp.refresh_idle()
	_check("idle_sleep", sp.motion == "sleep" and body.region_rect == Rect2(6 * CELL, 4 * CELL, CELL, CELL), [sp.motion, body.region_rect])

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
	# 混子三小弟的招式动作演出（板砖 swing、喷嚏 spell、喇叭 skill）+ 受击 damage + 倒地与重混复活
	var scp := _battle("plague", "body")
	var lgp := scp.logic
	var fp := XTianqiHorsemen.fight(lgp)
	var minion_cases := [
		[1, "minion_brick", ["swing"]],
		[2, "minion_sneeze", ["spell"]],
		[3, "minion_cheer", ["skill"]],
	]
	for row in minion_cases:
		var me: XEnemy = lgp.enemies[row[0]]
		XTianqiHorsemen._summon(lgp, fp, me)
		scp._set_enemy_shown(me)
		scp.sprites[me].appeared = true
		var pick := lgp.decide(me)
		await _observe_action(scp, me, lgp.act(me, pick[0], pick[1]), row[1], row[2])
	# 小弟受击走 damage、倒地停末帧、重混 appear 恢复 walk 待机
	var ma: XEnemy = lgp.enemies[1]
	var msp: XBattlerSprite = scp.sprites[ma]
	scp._perform_damage(ma)
	_check("minion_damage_motion", msp.motion == "damage", msp.motion)
	await msp.collapse()
	_check("minion_dead_hold", msp.motion == "dead" and not msp.appeared, [msp.motion, msp.appeared])
	msp.appear()
	_check("minion_respawn_returns_walk", msp.motion == "walk" and msp.appeared, [msp.motion, msp.appeared])
	scp.queue_free()
	await get_tree().process_frame

	# 灯芯（战争援军）：普攻走 S06 thrust、受击 S04、濒死 S14、倒地 S17 停末帧、重召恢复 walk
	var scw := _battle("war", "body")
	var lgw := scw.logic
	var wick: XEnemy = lgw.enemies[1]
	var wsp: XBattlerSprite = scw.sprites[wick]
	var wpick := lgw.decide(wick)
	await _observe_action(scw, wick, lgw.act(wick, wpick[0], wpick[1]), "add_attack", ["thrust"])
	scw._perform_damage(wick)
	_check("wick_damage_motion", wsp.motion == "damage" and not (wsp.sprite as Sprite2D).flip_h, [wsp.motion, (wsp.sprite as Sprite2D).flip_h])
	wsp.set_motion("walk")
	wsp.view = {"hp": 100.0, "mhp": 1000.0, "dead": false, "guarding": false, "state_motion": 0}
	wsp.refresh_idle()
	_check("wick_dying_motion", wsp.motion == "dying", wsp.motion)
	wsp.view = {}
	await wsp.collapse()
	for _i in range(4 * XBattlerSprite.MOTION_SPEED):
		wsp.motion_tick()
	var wbody := wsp.sprite as Sprite2D
	_check("wick_dead_holds_last_frame", wsp.motion == "dead" and wsp._frame == 2
		and wbody.region_rect == Rect2(8 * MINION_CELL, 5 * MINION_CELL, MINION_CELL, MINION_CELL)
		and wbody.modulate.a > 0.9, [wsp.motion, wsp._frame, wbody.region_rect, wbody.modulate.a])
	wsp.appear()
	_check("wick_respawn_returns_walk", wsp.motion == "walk" and wsp.appeared, [wsp.motion, wsp.appeared])
	scw.queue_free()
	await get_tree().process_frame

	# 塌团（饥荒小怪）：被做题家吞食前必播 S05 evade（3 帧全播且早于扣血），第二口吞完消失（非 S17 躺尸）后再重召；
	# 与之对比，玩家正常击倒塌团走 S04 受击、S14 濒死、S17 倒地停末帧不消失
	var scf := _battle("famine", "body")
	var lgf := scf.logic
	var kn_f: XEnemy = lgf.enemies[0]
	var dough: XEnemy = lgf.enemies[1]
	var dsp: XBattlerSprite = scf.sprites[dough]
	var ksp: XBattlerSprite = scf.sprites[kn_f]
	var dbody := dsp.sprite as Sprite2D
	# 第一口（满血 → 50%）：验证 S05 在扣血（血量视图下降）之前完整播完 3 帧
	var d_pick1 := lgf.decide(kn_f)
	var d_logs1 := lgf.act(kn_f, d_pick1[0], d_pick1[1])
	var st1 := {"cells": {}, "s05_first": -1, "bite_frame": -1, "knight_frame": -1}
	var sample_devour1 := func() -> void:
		var fr := Engine.get_physics_frames()
		if dsp.motion == "evade":
			st1.cells[dbody.region_rect] = true
			if int(st1.s05_first) < 0:
				st1.s05_first = fr
		if ksp.motion != "walk" and int(st1.knight_frame) < 0:
			st1.knight_frame = fr
		if float(scf.view_lite(dough).hp) < dough.mhp - 0.5 and int(st1.bite_frame) < 0:
			st1.bite_frame = fr
	get_tree().physics_frame.connect(sample_devour1)
	await scf._play(d_logs1)
	get_tree().physics_frame.disconnect(sample_devour1)
	var all_s05_1 := range(3).all(func(fi): return st1.cells.has(dsp.look.frame("evade", fi).rect))
	_check("dough_s05_before_devour_bite1", int(st1.s05_first) >= 0 and int(st1.bite_frame) > int(st1.s05_first)
		and int(st1.knight_frame) > int(st1.s05_first) and all_s05_1 and dough.hp < dough.mhp and dough.is_alive(),
		[st1.s05_first, st1.knight_frame, st1.bite_frame, st1.cells.size(), dough.hp, dough.mhp])
	# 第二口（50% → 0 致死）：验证 S05 在吞食消失前播出，吞完消失（alpha==0 且影子藏，不躺尸），然后重召恢复 walk
	var d_pick2 := lgf.decide(kn_f)
	var d_logs2 := lgf.act(kn_f, d_pick2[0], d_pick2[1])
	var cut := d_logs2.find_custom(func(x): return str(x.get("type", "")) == "enemy_change")
	var pre_summon := d_logs2.slice(0, cut) if cut >= 0 else d_logs2
	var post_summon := d_logs2.slice(cut) if cut >= 0 else []
	var st2 := {"cells": {}, "s05_first": -1, "vanish_first": -1, "knight_frame": -1}
	var sample_devour2 := func() -> void:
		var fr := Engine.get_physics_frames()
		if dsp.motion == "evade":
			st2.cells[dbody.region_rect] = true
			if int(st2.s05_first) < 0:
				st2.s05_first = fr
		if ksp.motion != "walk" and int(st2.knight_frame) < 0:
			st2.knight_frame = fr
		if dbody.modulate.a < 0.99 and int(st2.vanish_first) < 0:
			st2.vanish_first = fr
	get_tree().physics_frame.connect(sample_devour2)
	await scf._play(pre_summon)
	get_tree().physics_frame.disconnect(sample_devour2)
	XTianqiHorsemenArt.update_sprite(dsp)
	var d_gsh := dsp.get_node_or_null("horsemen_ground_shadow")
	var all_s05_2 := range(3).all(func(fi): return st2.cells.has(dsp.look.frame("evade", fi).rect))
	_check("dough_devour_s05_then_vanish", int(st2.s05_first) >= 0 and int(st2.vanish_first) > int(st2.s05_first)
		and int(st2.knight_frame) > int(st2.s05_first) and int(st2.knight_frame) <= int(st2.vanish_first)
		and all_s05_2 and dbody.modulate.a <= 0.02 and not dsp.appeared and (d_gsh == null or not d_gsh.visible),
		[st2.s05_first, st2.knight_frame, st2.vanish_first, all_s05_2, dbody.modulate.a, dsp.appeared, d_gsh.visible if d_gsh else false])
	await scf._play(post_summon)
	await get_tree().create_timer(0.35).timeout
	XTianqiHorsemenArt.update_sprite(dsp)
	_check("dough_devour_respawn_walk", dsp.appeared and dsp.motion == "walk" and dbody.modulate.a > 0.9,
		[dsp.appeared, dsp.motion, dbody.modulate.a])
	# 玩家正常攻击塌团：受击 S04、濒死 S14、非吞食倒地 S17 停末帧不消失
	scf._perform_damage(dough)
	_check("dough_damage_motion", dsp.motion == "damage" and not dbody.flip_h, [dsp.motion, dbody.flip_h])
	dsp.set_motion("walk")
	dsp.view = {"hp": 100.0, "mhp": 1000.0, "dead": false, "guarding": false, "state_motion": 0}
	dsp.refresh_idle()
	_check("dough_dying_motion", dsp.motion == "dying", dsp.motion)
	dsp.view = {}
	await dsp.collapse()
	for _i in range(4 * XBattlerSprite.MOTION_SPEED):
		dsp.motion_tick()
	XTianqiHorsemenArt.update_sprite(dsp)
	_check("dough_normal_dead_holds_last_frame", dsp.motion == "dead" and dsp._frame == 2
		and dbody.region_rect == Rect2(8 * MINION_CELL, 5 * MINION_CELL, MINION_CELL, MINION_CELL)
		and dbody.modulate.a > 0.9 and d_gsh != null and d_gsh.visible,
		[dsp.motion, dsp._frame, dbody.region_rect, dbody.modulate.a, d_gsh.visible if d_gsh else false])
	scf.queue_free()
	await get_tree().process_frame


func _observe_action(sc: SceneProbe, u: XEnemy, logs: Array, key: String, expected: Array) -> void:
	var sp: XBattlerSprite = sc.sprites[u]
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
	var actions := logs.filter(func(log): return log.type == "action" and log.user == u)
	var follow_hits := logs.filter(func(log): return log.type == "hit" and log.user == u and log.skill.get("tianqi_horseman") == "follow")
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


# ---- 四、全模式同图、做题家一二三阶双层原子切换、混子盾与三小弟、开关回退 ----

func _horsemen_wiring_and_modes() -> void:
	var shell_id := int(XTianqiHorsemen.data().shell_enemy.knight)
	var shell_name := str(XDB.rec("Enemies", shell_id).battlerName)
	var add_shell_id := int(XTianqiHorsemen.data().shell_enemy.add)
	var add_shell_name := str(XDB.rec("Enemies", add_shell_id).battlerName)

	# 1. 四骑士在 body／shadow／survival／zhengdao 下开场均为一阶新图（做题家影子与生存战固定一阶、无法宝层）
	for line in XTianqiHorsemen.LINES:
		var want := XTianqiHorsemenArt.battler_name_for(line, 1)
		for pair in [["body", "jianxian"], ["shadow", "jianxian"], ["survival", "jianxian"], ["body", "zhengdao"]]:
			var st := _tianqi_state(line, pair[1])
			XTianqiHorsemen.prepare(line, st, pair[0])
			var lg := XBattleLogic.new()
			lg.setup(0, st)
			var kn: XEnemy = lg.enemies[0]
			var ok_famine := true
			if line == "famine" and pair[0] != "body":
				# 35 层影子与生存战：即便强加资历也不切阶、不显法宝层
				XTianqiHorsemen.fight(lg).seniority = 15
				XTianqiHorsemen._check_phase(lg, XTianqiHorsemen.fight(lg))
				ok_famine = int(kn.get_meta(XTianqiHorsemenArt.META_PHASE, 0)) == 1 \
					and not bool(kn.get_meta(XTianqiHorsemenArt.META_FAMINE_PARTS, true)) \
					and str(kn.horseman.rec.battlerName) == XTianqiHorsemenArt.FAMINE_P1
			_check("mode_%s_%s_%s" % [line, pair[0], pair[1]],
				str(kn.horseman.rec.battlerName) == want and XTianqiHorsemenArt.is_animated_knight(kn) and ok_famine,
				[kn.horseman.rec.battlerName, ok_famine])
			lg.end_battle(0)

	# 2. 战争援军（灯芯）与饥荒小怪（塌团）接入；开场生存战仍保留原版 31／514 不换
	for pair in [["war", "body", XTianqiHorsemenArt.WAR_WICK, "thrust"],
			["war", "shadow", XTianqiHorsemenArt.WAR_WICK, "thrust"],
			["famine", "body", XTianqiHorsemenArt.FAMINE_DOUGH, ""]]:
		var sw := _tianqi_state(pair[0])
		XTianqiHorsemen.prepare(pair[0], sw, pair[1])
		var lg_w := XBattleLogic.new()
		lg_w.setup(0, sw)
		var add_w: XEnemy = lg_w.enemies[1]
		add_w.hidden = false
		var mot := XTianqiHorsemenArt.action_motion(add_w, {"tianqi_horseman": "add_attack"})
		_check("add_wired_%s_%s" % [pair[0], pair[1]], str(add_w.horseman.rec.battlerName) == pair[2]
			and XTianqiHorsemenArt.is_animated_minion(add_w)
			and XTianqiHorsemenArt.is_animated_battler(add_w)
			and not XTianqiHorsemenArt.is_animated_knight(add_w)
			and XBossHpBar.small_gauge_visible(add_w)
			and (pair[3] == "" or mot == pair[3]),
			[add_w.horseman.rec.battlerName, mot, XBossHpBar.small_gauge_visible(add_w)])
		lg_w.end_battle(0)
	# 开场生存战小怪仍借原版 31（火焰哥布林 hygbl）与 514（伐木哥布林 FaMu2），不走新图集
	for spair in [["war", 31, "hygbl"], ["famine", 514, "FaMu2"]]:
		var ss := _tianqi_state(spair[0])
		XTianqiHorsemen.prepare(spair[0], ss, "survival")
		var lg_s := XBattleLogic.new()
		lg_s.setup(0, ss)
		var add_s: XEnemy = lg_s.enemies[1]
		_check("survival_add_unchanged_" + spair[0], int(add_s.enemy_id) == int(spair[1])
			and str(add_s.horseman.rec.battlerName) == spair[2]
			and not XTianqiHorsemenArt.is_animated_battler(add_s),
			[add_s.enemy_id, add_s.horseman.rec.battlerName])
		lg_s.end_battle(0)

	# 3. 饥荒做题家：1 阶布袍无法宝 → 2 阶身体＋二阶短剑法宝层同帧换 → 3 阶身体＋三法宝层同帧换＋物理帧切格零错帧
	_check("famine_stage_slot",
		XTianqiHorsemenArt.famine_battler_for_phase(1) == XTianqiHorsemenArt.FAMINE_P1
		and XTianqiHorsemenArt.famine_battler_for_phase(2) == XTianqiHorsemenArt.FAMINE_P2
		and XTianqiHorsemenArt.famine_battler_for_phase(3) == XTianqiHorsemenArt.FAMINE
		and XTianqiHorsemenArt.famine_treasures_for_phase(1) == ""
		and XTianqiHorsemenArt.famine_treasures_for_phase(2) == XTianqiHorsemenArt.FAMINE_P2_TREASURES
		and XTianqiHorsemenArt.famine_treasures_for_phase(3) == XTianqiHorsemenArt.FAMINE_TREASURES)
	var sf := _tianqi_state("famine")
	XTianqiHorsemen.prepare("famine", sf)
	var lg_f := XBattleLogic.new()
	lg_f.setup(0, sf)
	var kn_f: XEnemy = lg_f.enemies[0]
	var sp_f := _make_sprite(kn_f)
	await get_tree().process_frame
	var body_f := sp_f.sprite as Sprite2D
	var layer := body_f.get_node_or_null("horsemen_famine_treasures") as Sprite2D
	_check("famine_p1_body_no_treasures", body_f.texture.resource_path.ends_with(XTianqiHorsemenArt.FAMINE_P1 + ".png")
		and layer != null and not layer.visible and layer.show_behind_parent)

	# 升到 2 阶（资历 5）：同帧切换身体到 p2 且显出 p2_treasures，保留当前动作帧不闪不错帧
	sp_f.set_motion("swing")
	for _i in range(XBattlerSprite.MOTION_SPEED):
		sp_f.motion_tick()
	var frame_before_p2 := sp_f._frame
	XTianqiHorsemen.fight(lg_f).seniority = 5
	XTianqiHorsemen.after_action(lg_f, lg_f.actors[0])
	XTianqiHorsemenArt.update_sprite(sp_f)  # 单次同步即刻原子生效，不靠跨帧
	_check("famine_p2_atomic_swap", int(XTianqiHorsemen.fight(lg_f).phase) == 2
		and body_f.texture.resource_path.ends_with(XTianqiHorsemenArt.FAMINE_P2 + ".png")
		and layer.visible and layer.texture != null
		and layer.texture.resource_path.ends_with(XTianqiHorsemenArt.FAMINE_P2_TREASURES + ".png")
		and layer.region_rect == body_f.region_rect and layer.offset == body_f.offset
		and sp_f.motion == "swing" and sp_f._frame == frame_before_p2,
		[body_f.texture.resource_path, layer.visible, layer.texture.resource_path if layer.texture else "", layer.region_rect, body_f.region_rect])
	# 物理帧切格后立即（未进 _process）法宝层就已同步到新格，零错帧
	for _i in range(XBattlerSprite.MOTION_SPEED):
		sp_f.motion_tick()
	_check("famine_p2_sync_frame_immediate", layer.region_rect == body_f.region_rect
		and layer.region_rect == Rect2(5 * CELL, 1 * CELL, CELL, CELL),
		[layer.region_rect, body_f.region_rect])

	# 升到 3 阶悟道（资历 10）：同帧切换到三阶身体＋三法宝层
	XTianqiHorsemen.fight(lg_f).seniority = 10
	XTianqiHorsemen.after_action(lg_f, lg_f.actors[0])
	sp_f.set_motion("skill")
	for _i in range(XBattlerSprite.MOTION_SPEED):
		sp_f.motion_tick()
	XTianqiHorsemenArt.update_sprite(sp_f)
	_check("famine_p3_atomic_swap", body_f.texture.resource_path.ends_with(XTianqiHorsemenArt.FAMINE + ".png")
		and layer.visible and layer.texture != null
		and layer.texture.resource_path.ends_with(XTianqiHorsemenArt.FAMINE_TREASURES + ".png")
		and layer.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST
		and layer.region_rect == body_f.region_rect and layer.offset == body_f.offset
		and layer.region_rect == Rect2(4 * CELL, 3 * CELL, CELL, CELL),
		[body_f.texture.resource_path, layer.visible, layer.texture.resource_path if layer.texture else "", layer.region_rect, body_f.region_rect])
	sp_f.queue_free()
	lg_f.end_battle(0)

	# 4. 瘟疫混子与三个小弟：本体＋三小弟全用新图；1 阶无盾、2 阶开盾、碎盾隐、恢复嘲讽重现、倒地隐；小弟无盾、保留小血条
	var spg := _tianqi_state("plague")
	XTianqiHorsemen.prepare("plague", spg)
	var lg_p := XBattleLogic.new()
	lg_p.setup(0, spg)
	var kn_p: XEnemy = lg_p.enemies[0]
	var want_minions: Array[String] = [XTianqiHorsemenArt.PLAGUE_BRICK, XTianqiHorsemenArt.PLAGUE_SNEEZE, XTianqiHorsemenArt.PLAGUE_HORN]
	var got_minions := []
	var minions_ok := true
	for i in range(3):
		var mi: XEnemy = lg_p.enemies[i + 1]
		got_minions.append(str(mi.horseman.rec.battlerName))
		mi.hidden = false
		minions_ok = minions_ok and str(mi.horseman.rec.battlerName) == want_minions[i] \
			and XTianqiHorsemenArt.is_animated_minion(mi) \
			and XTianqiHorsemenArt.is_animated_battler(mi) \
			and not XTianqiHorsemenArt.is_animated_knight(mi) \
			and XBossHpBar.small_gauge_visible(mi)
		mi.hidden = true
	_check("plague_new_art_and_minions", str(kn_p.horseman.rec.battlerName) == XTianqiHorsemenArt.PLAGUE and minions_ok,
		[kn_p.horseman.rec.battlerName, got_minions])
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
	# 战争援军·灯芯 & 饥荒小怪·塌团：128×128×54 格，朝右原生像素，倒地停末帧，比骑士矮
	for pair in [["war", XTianqiHorsemenArt.WAR_WICK, "wick"], ["famine", XTianqiHorsemenArt.FAMINE_DOUGH, "dough"]]:
		var sa := _tianqi_state(pair[0])
		XTianqiHorsemen.prepare(pair[0], sa)
		var lga := XBattleLogic.new()
		lga.setup(0, sa)
		var kh := XAppearance.for_battler(lga.enemies[0]).visible_size.y
		var ad: XEnemy = lga.enemies[1]
		var alook := XAppearance.for_battler(ad)
		_check("app_" + pair[2], str(ad.horseman.rec.battlerName) == pair[1]
			and alook.kind == "frames" and alook.sideview and alook.facing_right
			and alook.native_pixels and alook.hold_dead and alook.cell == Vector2(MINION_CELL, MINION_CELL)
			and is_equal_approx(alook.scale, 1.0)
			and alook.visible_size.y >= 55.0 and alook.visible_size.y < kh * 0.75
			and alook.dead_size.x > alook.visible_size.x * 1.4,
			[ad.horseman.rec.battlerName, alook.cell, alook.visible_size, alook.dead_size, kh])
		_check_54_cells(alook, MINION_CELL, pair[2])
		lga.end_battle(0)

	# 5. 回退开关 ENABLED = false：四骑士与小怪／援军全回退底壳
	XTianqiHorsemenArt.ENABLED = false
	for line in XTianqiHorsemen.LINES:
		var s_off := _tianqi_state(line)
		XTianqiHorsemen.prepare(line, s_off)
		var lg_off := XBattleLogic.new()
		lg_off.setup(0, s_off)
		var kn_off: XEnemy = lg_off.enemies[0]
		var extra_ok := true
		if lg_off.enemies.size() > 1:
			var m0: XEnemy = lg_off.enemies[1]
			extra_ok = str(m0.horseman.rec.battlerName) == add_shell_name \
				and not XTianqiHorsemenArt.is_animated_battler(m0) \
				and XTianqiHorsemenArt.action_motion(m0, {"tianqi_horseman": "add_attack" if line == "war" else "minion_brick"}) == ""
		_check("switch_off_" + line, str(kn_off.horseman.rec.battlerName) == shell_name
			and not XTianqiHorsemenArt.is_animated_battler(kn_off)
			and XTianqiHorsemenArt.action_motion(kn_off, {"tianqi_horseman": "bash"}) == "" and extra_ok)
		lg_off.end_battle(0)
	XTianqiHorsemenArt.ENABLED = true


# ---- 五、实机 XBattleScene 尺寸（1:1 原尺寸）、名牌血条影子与点选 ----

func _battle_scene_scale_and_height() -> void:
	for line in ["death", "war", "famine", "plague"]:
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
		await get_tree().process_frame
		var gbox: Control = sc.gauges[kn].box
		_check("nameplate_below_feet_" + line, XTianqiHorsemenArt.nameplate_drop(kn) > 27.0
			and gbox.position.y > sp.position.y,
			[gbox.position.y, sp.position.y, XTianqiHorsemenArt.nameplate_drop(kn)])
		if line in ["war", "famine", "plague"]:
			var f := XTianqiHorsemen.fight(sc.logic)
			for i in range(f.adds.size()):
				XTianqiHorsemen._summon(sc.logic, f, f.adds[i])
				sc._set_enemy_shown(f.adds[i])
			await get_tree().process_frame
			var scale_ok := true
			var layout_ok := true
			for i in range(f.adds.size()):
				var m: XEnemy = f.adds[i]
				var msp: XBattlerSprite = sc.sprites[m]
				var mg: Control = sc.gauges[m].box
				var mb := msp.sprite as Sprite2D
				scale_ok = scale_ok and is_equal_approx(msp.body_scale, 1.0) and msp.height() < sp.height() \
					and not mb.flip_h and mb.get_node_or_null("horsemen_famine_treasures") == null
				var name_top := mg.position.y + 4.0
				var hp_bot := mg.position.y + XTianqiHorsemenArt.MINION_HP_TOP + XSkinEnemyHp.H + 1.0
				var gsh := msp.get_node_or_null("horsemen_ground_shadow") as XTianqiHorsemenArt.GroundShadow
				layout_ok = layout_ok and name_top >= msp.position.y and hp_bot <= 640.0 \
					and gsh != null and gsh.visible and gsh.rx >= 22.0 and gsh.rx <= 50.0
				if line == "plague" and i < 2:
					var next_sp: XBattlerSprite = sc.sprites[f.adds[i + 1]]
					layout_ok = layout_ok and hp_bot <= next_sp.position.y - next_sp.height() + 1.0
			_check(line + "_minions_1x_and_shorter", scale_ok)
			_check(line + "_minions_no_overlap_ui", layout_ok)
		sc.queue_free()
		await get_tree().process_frame


# ---- 血条与行动条头像：四骑士与混子三小弟均取自本人图集，做题家换阶段同步换头 ----

func _boss_bar_faces() -> void:
	for line in XTianqiHorsemen.LINES:
		var sc := _battle(line)
		var kn: XEnemy = sc.logic.enemies[0]
		var expected := XTianqiHorsemenArt.battler_name_for(line, 1) + ".png"
		var head := sc.boss_hp._face_tex as AtlasTexture
		_check("boss_face_own_" + line, head != null and head.atlas.resource_path.ends_with(expected)
			and _covers_head(head.atlas, head.region, CELL), head.region if head else Rect2())
		_check_otb_face(kn, head, line, CELL)
		if line == "famine":
			var otb_icon := XOTBBar.Icon.new(kn)
			add_child(otb_icon)
			# 切二阶 → Boss 血条头像与 OTB 头像同步换成 p2
			XTianqiHorsemen.fight(sc.logic).seniority = 5
			await sc._play(sc.logic.act(sc.logic.actors[0], XDB.rec("Skills", XBattleLogic.GUARD_SKILL), null))
			await get_tree().physics_frame
			await get_tree().process_frame
			head = sc.boss_hp._face_tex as AtlasTexture
			var exp2 := XTianqiHorsemenArt.FAMINE_P2 + ".png"
			_check("boss_face_after_phase2", int(XTianqiHorsemen.fight(sc.logic).phase) == 2
				and head != null and head.atlas.resource_path.ends_with(exp2)
				and _covers_head(head.atlas, head.region, CELL)
				and otb_icon.face.texture.resource_path.ends_with(exp2),
				[head.atlas.resource_path if head else "", otb_icon.face.texture.resource_path if otb_icon.face.texture else ""])
			# 切三阶 → Boss 血条头像与 OTB 头像同步换成三阶
			XTianqiHorsemen.fight(sc.logic).seniority = 10
			await sc._play(sc.logic.act(sc.logic.actors[0], XDB.rec("Skills", XBattleLogic.GUARD_SKILL), null))
			await get_tree().physics_frame
			await get_tree().process_frame
			head = sc.boss_hp._face_tex as AtlasTexture
			var exp3 := XTianqiHorsemenArt.FAMINE + ".png"
			_check("boss_face_after_phase3", int(XTianqiHorsemen.fight(sc.logic).phase) == 3
				and head != null and head.atlas.resource_path.ends_with(exp3)
				and _covers_head(head.atlas, head.region, CELL)
				and otb_icon.face.texture.resource_path.ends_with(exp3),
				[head.atlas.resource_path if head else "", otb_icon.face.texture.resource_path if otb_icon.face.texture else ""])
			otb_icon.queue_free()
			var md := XOTBBar.Icon.new(sc.logic.enemies[1])
			_check("otb_dough_face", md.head_rect.has_area()
				and _covers_head(md.face.texture, md.head_rect, MINION_CELL), md.head_rect)
			md.free()
		elif line == "war":
			var mw := XOTBBar.Icon.new(sc.logic.enemies[1])
			_check("otb_wick_face", mw.head_rect.has_area()
				and _covers_head(mw.face.texture, mw.head_rect, MINION_CELL), mw.head_rect)
			mw.free()
		elif line == "plague":
			# 混子三小弟行动条头像也取自各自 128 格图集头部
			for i in range(3):
				var mi: XEnemy = sc.logic.enemies[i + 1]
				var mic := XOTBBar.Icon.new(mi)
				_check("otb_minion_face_" + str(i), mic.head_rect.has_area()
					and _covers_head(mic.face.texture, mic.head_rect, MINION_CELL), mic.head_rect)
				mic.free()
		sc.queue_free()
		await get_tree().process_frame


func _covers_head(tex: Texture2D, region: Rect2, cell_sz := CELL) -> bool:
	var cell := Rect2i(0, 0, int(cell_sz), int(cell_sz))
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


func _check_otb_face(kn: XEnemy, head: AtlasTexture, label: String, cell_sz := CELL) -> void:
	var icon := XOTBBar.Icon.new(kn)
	_check("otb_face_own_" + label, head != null and icon.face.texture == head.atlas
		and icon.head_rect == head.region and _covers_head(icon.face.texture, icon.head_rect, cell_sz), icon.head_rect)
	icon.free()


func _shifted_sheet() -> void:
	var path := DIR + XTianqiHorsemenArt.WAR + ".png"
	var saved: Texture2D = XAppearance.kept_load(path)
	var img := Image.create_empty(int(KNIGHT_SHEET.x), int(KNIGHT_SHEET.y), false, Image.FORMAT_RGBA8)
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
		and _covers_head(texture, face.region, CELL), face.region if face else Rect2())
	_check_otb_face(kn, face, "shifted", CELL)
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


# ---- 六、换图不影响战斗：同种子前后结果逐项一致 ----

func _same_battle_result_with_or_without_art() -> void:
	for line in XTianqiHorsemen.LINES:
		var base := _tianqi_state(line).to_dict()
		var runs := []
		for art_on in [false, true]:
			XTianqiHorsemenArt.ENABLED = art_on
			seed(20261230)
			var s := XState.from_dict(base.duplicate(true))
			s.random_master = XRandomStream.hex64(20261230)
			s.orb_seed = 7319
			XState.current = s
			XTianqiHorsemen.prepare(line, s)
			var lg := XBattleLogic.new()
			lg.setup(0, s)
			var f := XTianqiHorsemen.fight(lg)
			if line == "plague":
				# 压到二阶确保混子三小弟也实际出场并出手
				f.knight.hp = floorf(f.knight.mhp * 0.60)
				f.knight.refresh_resources()
			var trace := []
			for t in 6:
				if line == "famine" and t == 2:
					f.seniority = 5
				elif line == "famine" and t == 4:
					f.seniority = 10
				var acts := {}
				for a in lg.actors:
					acts[a] = [XDB.rec("Skills", 1), lg.enemies[0]]
				var logs := lg.run_turn(acts)
				trace.append([logs.size(), (lg.actors + lg.enemies).map(func(b): return [b.hp, b.mp, b.tp, b.state_ids.duplicate()])])
			lg.end_battle(0)
			runs.append(trace)
		_check("same_seed_art_toggle_" + line, runs[0] == runs[1])
	XTianqiHorsemenArt.ENABLED = true


# ---- 七、西游档零改动 ----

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
		and not XTianqiHorsemenArt.is_animated_minion(e)
		and not XTianqiHorsemenArt.is_animated_battler(e)
		and XTianqiHorsemenArt.face_key(e) == ""
		and XTianqiHorsemenArt.action_motion(e, {"id": 1}) == ""
		and is_equal_approx(XTianqiHorsemenArt.nameplate_drop(e), 0.0)
		and is_equal_approx(XTianqiHorsemenArt.minion_hp_top(e), -1.0)
		and sp.get_node_or_null("horsemen_ground_shadow") == null
		and body.get_node_or_null("horsemen_famine_treasures") == null
		and not XBossHpBar.face_for(e) is AtlasTexture
		and sp.get_node_or_null("horsemen_plague_shield") == null)
	sp.queue_free()
	lg.end_battle(0)
	var transformed := XEnemy.new().setup(891, 3, 100.0)
	var icon := XOTBBar.Icon.new(transformed)
	_check("xiyou_192_otb_whole_cell", icon.face.region_enabled and icon.face.region_rect.size == Vector2(CELL, CELL)
		and not icon.head_rect.has_area() and not XSkinOTBBar.Disk.sv_sheet(icon), icon.face.region_rect)
	icon.free()


# ---- 八、选线立绘复核 ----

func _portraits() -> void:
	var bad := []
	for k in XTianqiHorsemen.LINES:
		var t := XTianqiLook.portrait(k)
		if t == null or t.get_size() != Vector2(512, 768):
			bad.append(k)
	_check("line_portraits_ready", bad.is_empty(), bad)
