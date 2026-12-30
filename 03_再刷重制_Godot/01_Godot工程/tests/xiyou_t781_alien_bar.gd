extends Node
## T781 专项：西游档异化怪血条下方状态说明（首领顶部血条＋普通敌人血条＋开战日志补句＋点击／悬停／触屏展开＋天启篇零变化）。
## 窗口模式加 -- --out=<目录> 出 4×3 异化状态、展开说明、普通敌人、未异化对照与天启篇零变化截图。

const SEED := "5a17c0de00781001"
const DIR := "user://test_t781_alien_bar"
const FORBIDDEN := ["西游档", "启封", "天启篇", "削弱"]
const TIERS := ["qinran", "shigu", "huaxing"]
const KINDS := ["berserk", "lean", "gland", "knell"]

var checks := 0
var failures: Array = []
var out_dir := ""


func check(tag: String, ok: bool, detail = null) -> void:
	checks += 1
	if not ok:
		failures.append(tag)
		if failures.size() <= 30:
			print("FAIL ", tag, " ", JSON.stringify(detail).left(800))


func frames(n := 1) -> void:
	for i in n:
		await get_tree().process_frame


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	await frames(3)
	RenderingServer.force_draw(false)
	if get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png")) != OK:
		failures.append("shot_" + name)
		print("FAIL shot_" + name)


func _make_touch(pos: Vector2) -> InputEventScreenTouch:
	var ev := InputEventScreenTouch.new()
	ev.pressed = true
	ev.position = pos
	return ev


func _make_mouse(pos: Vector2, device := 0) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.device = device
	ev.position = pos
	ev.global_position = pos
	return ev


func _plain_state(floor_no := 21) -> XState:
	var s := XState.new_game_blank()
	s.party.clear()
	s.battle_slots.clear()
	for id in [1, 2, 3]:
		s.add_actor(id)
		s.actor(id).recover_all()
	s.map_id = 117
	s.difficulty = 3
	s.set_variable(20, floor_no + 1)
	s.set_switch(2302, true)
	XState.current = s
	return s


func _tianqi_state() -> XState:
	var ids := XTier.ids(XTier.WEAK).filter(func(id): return not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id)).slice(0, 5)
	var s := XTianqi.start_new_game(3, "jianxian", ids)
	XTianqi.take_pending()
	s.map_id = 117
	s.set_variable(20, 22)
	XState.current = s
	return s


func _force_alien(sc: XBattleScene, enemy: XEnemy, tier: String, kind: String) -> void:
	var lg: XBattleLogic = sc.logic
	if not XRiftAlien.active(lg):
		var rng := XRiftAlien.stream(lg)
		lg.set_meta(XRiftAlien.META, {"units": {}, "queue": [], "poison": {}, "rng": rng})
		XRiftAlien._logic_ref = weakref(lg)
	var f := XRiftAlien.fight(lg)
	for old_e in f.units.keys():
		if old_e.has_meta("tianqi_prefix"):
			old_e.remove_meta("tianqi_prefix")
		if old_e.has_meta(XRiftAlien.LOOK):
			old_e.remove_meta(XRiftAlien.LOOK)
	f.units.clear()
	f.poison.clear()
	f.queue.clear()
	# 还原基础数值后再施加目标异化，避免跨用例叠乘
	enemy.setup(enemy.enemy_id, enemy.difficulty_id)
	XRiftAlien.apply(lg, [{"enemy": enemy, "tier": tier, "kind": kind, "class": "guardian"}])
	if sc.boss_hp != null and is_instance_valid(sc.boss_hp):
		sc.boss_hp._alien_sig = ""
		sc.boss_hp.step()
	if sc.boss_panel != null and is_instance_valid(sc.boss_panel):
		sc.boss_panel.refresh(true)
		sc.boss_panel._layout()


func _run() -> void:
	XMessageBox.auto = true
	var prev_state := XState.current
	var prev_stage := XRiftAlien.STAGE_OVERRIDE
	var prev_bar_status := XRiftAlien.BAR_STATUS
	var prev_cfg := XConfig.path_override
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	XConfig.path_override = DIR.path_join("options.json")
	if FileAccess.file_exists(XConfig.path_override):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(XConfig.path_override))
	XConfig.whisper_mark("rift1")
	XConfig.whisper_mark("rift2")
	XConfig.whisper_mark("rift3")
	XRiftAlien.reload_table()
	XRiftAlien.BAR_STATUS = true
	XRiftAlien.STAGE_OVERRIDE = 4

	_test_text_matches_json_and_rules()
	_test_dynamic_json_not_hardcoded()
	_test_layout_narrow_fallback()
	_test_battle_logs_and_rollback()
	await _test_boss_scene_all_12()
	await _test_normal_enemy_and_no_alien()
	await _test_tianqi_zero_diff()

	XRiftAlien.reload_table()
	XRiftAlien.BAR_STATUS = prev_bar_status
	XRiftAlien.STAGE_OVERRIDE = prev_stage
	XConfig.path_override = prev_cfg
	XState.current = prev_state
	print("TEST_RESULT=" + JSON.stringify({"passed": checks - failures.size(), "total": checks}))
	get_tree().quit.call_deferred(0 if failures.is_empty() else 1)


## 1. 4×3 文案与 json 数值及真实结算逐项一致，且不含禁用词
func _test_text_matches_json_and_rules() -> void:
	var bad_words := []
	for tier in TIERS:
		var ti := XRiftAlien.tier_info(tier)
		var idx := int(ti.idx)
		var hp := float(ti.hp)
		for kind in KINDS:
			var ki := XRiftAlien.kind_info(kind)
			var tag := XRiftAlien.short_label(tier, kind)
			var eff := XRiftAlien.effect_text(tier, kind)
			var line := XRiftAlien.bar_line(tier, kind, int(ki.count[idx]) if kind == "knell" else -1)
			var det := XRiftAlien.detail_lines(tier, kind, int(ki.count[idx]) if kind == "knell" else -1)
			var joined := tag + "|" + eff + "|" + line + "|" + "\n".join(det)
			for fw in FORBIDDEN:
				if joined.contains(fw):
					bad_words.append([tier, kind, fw])
			check("tag_%s_%s" % [kind, tier], tag == "%s·%s" % [str(ti.name), str(ki.name)], tag)
			match kind:
				"berserk":
					var m := float(ki.mult[idx])
					var hp_tot := hp * m
					var ok_b := eff.contains("全属性 ×%s（生命合计 ×%s）" % [XRiftAlien._fmt_num(m), XRiftAlien._fmt_num(hp_tot)])
					if idx >= 2:
						ok_b = ok_b and eff.contains("每次受伤物攻 +" + XRiftAlien._fmt_pct(float(ki.rage_per_hit))) and joined.contains("永久 +" + XRiftAlien._fmt_pct(float(ki.rage_per_hit)))
					else:
						ok_b = ok_b and not eff.contains("每次受伤")
					check("eff_berserk_%s" % tier, ok_b, eff)
				"lean":
					var hd := float(ki.heal_down[idx])
					var ok_l := eff.contains("×" + XRiftAlien._fmt_num(hp)) and eff.contains("生命／魔法回复 −" + XRiftAlien._fmt_pct(hd)) and joined.contains("荒年者倒下后解除")
					ok_l = ok_l and (eff.contains("，回合末再生失效") == (idx >= 2))
					check("eff_lean_%s" % tier, ok_l, [eff, det])
				"gland":
					var p := float(ki.poison[idx])
					var ok_g := eff.contains("×" + XRiftAlien._fmt_num(hp)) and eff.contains("命中致毒 %d 回合" % int(ki.turns)) and not eff.contains("挂毒") and eff.contains(XRiftAlien._fmt_pct(p)) and joined.contains("造成生命伤害时，对目标附加中毒")
					if idx >= 2:
						ok_g = ok_g and eff.contains("（限 %d 层）" % int(ki.stack_max)) and joined.contains("毒腺倒下后剩余层数")
					else:
						ok_g = ok_g and eff.contains("（限 1 层）") and (idx == 0 or joined.contains("毒腺倒下后剩余回合"))
					check("eff_gland_%s" % tier, ok_g, [eff, det])
				"knell":
					var cnt := int(ki.count[idx])
					var ok_k := eff.contains("×" + XRiftAlien._fmt_num(hp)) and eff.contains("每 %d 回合末令我方生命比例最低者倒下" % cnt) and line.contains("剩 %d 回合" % cnt)
					if idx >= 2:
						ok_k = ok_k and eff.contains("无视即死免疫") and eff.contains("其余我方损 " + XRiftAlien._fmt_pct(float(ki.toll_loss)) + " 最大生命") and not eff.contains("余众")
					else:
						ok_k = ok_k and eff.contains("即死免疫可挡") and joined.contains("即死免疫可挡，无视不死与护盾")
					check("eff_knell_%s" % tier, ok_k, [eff, line, det])
	check("no_forbidden_words", bad_words.is_empty(), bad_words)

	# 核对真实结算与文案一致（以化形四类为代表）
	var s := _plain_state(21)
	XRiftAlien.ENABLED = false
	var l0 := XBattleLogic.new()
	l0.setup(69, s, XBattleRandom.create(SEED, 1))
	var base_mhp := float(l0.enemies[0].mhp)
	var base_atk := float(l0.enemies[0].atk)
	l0.end_battle(0)
	XRiftAlien.ENABLED = true

	# 化形·战狂：实际 6× 生命、3× 物攻，受伤后物攻增加
	var lb := XBattleLogic.new()
	XRiftAlien.STAGE_OVERRIDE = 2
	XRiftAlien.ALIGN_LOBBY = false
	lb.setup(69, s, XBattleRandom.create(SEED, 1))
	XRiftAlien.apply(lb, [{"enemy": lb.enemies[0], "tier": "huaxing", "kind": "berserk", "class": "guardian"}])
	var eb: XEnemy = lb.enemies[0]
	var st_b := XRiftAlien.enemy_status(eb, lb)
	check("runtime_berserk_matches_text", absf(eb.mhp / base_mhp - 6.0) < 0.02 and absf(eb.atk / base_atk - 3.0) < 0.02
		and str(st_b.effect).contains("全属性 ×3（生命合计 ×6）"), [eb.mhp / base_mhp, st_b.effect])
	lb.end_battle(0)

	# 化形·荒年者：实际回复 50%、再生 0
	var ll := XBattleLogic.new()
	ll.setup(69, s, XBattleRandom.create(SEED, 1))
	XRiftAlien.apply(ll, [{"enemy": ll.enemies[0], "tier": "huaxing", "kind": "lean", "class": "guardian"}])
	var st_l := XRiftAlien.enemy_status(ll.enemies[0], ll)
	check("runtime_lean_matches_text", is_equal_approx(XRiftAlien.gain(ll.actors[0], "hp", 100.0), 50.0)
		and XRiftAlien.regen(ll, ll.actors[0], 100.0, 20.0) == [0.0, 0.0]
		and str(st_l.effect).contains("−50%") and str(st_l.effect).contains("回合末再生失效"), st_l.effect)
	ll.end_battle(0)
	XRiftAlien.ALIGN_LOBBY = true
	XRiftAlien.STAGE_OVERRIDE = 4


## 2. 动态改 json 数值：文案随之更新（证明不写死）
func _test_dynamic_json_not_hardcoded() -> void:
	var d := XRiftAlien.data()
	var old_mult := float(d.kinds.berserk.mult[2])
	var old_rage := float(d.kinds.berserk.rage_per_hit)
	var old_hd := float(d.kinds.lean.heal_down[1])
	var old_cnt := int(d.kinds.knell.count[0])
	d.kinds.berserk.mult[2] = 3.5
	d.kinds.berserk.rage_per_hit = 0.07
	d.kinds.lean.heal_down[1] = 0.35
	d.kinds.knell.count[0] = 6
	var eb := XRiftAlien.effect_text("huaxing", "berserk")
	var el := XRiftAlien.effect_text("shigu", "lean")
	var ek := XRiftAlien.effect_text("qinran", "knell")
	check("dynamic_json_berserk", eb.contains("全属性 ×3.5（生命合计 ×7）") and eb.contains("物攻 +7%"), eb)
	check("dynamic_json_lean", el.contains("−35%"), el)
	check("dynamic_json_knell", ek.contains("每 6 回合末"), ek)
	d.kinds.berserk.mult[2] = old_mult
	d.kinds.berserk.rage_per_hit = old_rage
	d.kinds.lean.heal_down[1] = old_hd
	d.kinds.knell.count[0] = old_cnt


## 3. 窄空间排版保底：屏幕放不下时至少短标签常显
func _test_layout_narrow_fallback() -> void:
	var st := {
		"tier": "huaxing", "kind": "knell", "short": "化形·丧钟", "tag": "化形·丧钟（剩 2 回合）",
		"effect": XRiftAlien.effect_text("huaxing", "knell"),
		"line": XRiftAlien.bar_line("huaxing", "knell", 2),
		"details": XRiftAlien.detail_lines("huaxing", "knell", 2),
	}
	var narrow1 := XRiftAlienStatusUI.layout_bar(st, 140.0, 12, 1, 0.0)
	check("narrow_1line_keeps_short_tag", bool(narrow1.get("truncated", false)) and str(narrow1.lines[0]).begins_with("化形·丧钟"), narrow1)
	var boss_lay := XRiftAlienStatusUI.layout_bar(st, XRiftAlienStatusUI.BOSS_BAR_W, 13, 2, XRiftAlienStatusUI.BOSS_BAR_W)
	check("boss_507_fits_full_in_2_lines", not bool(boss_lay.get("truncated", true)) and boss_lay.lines.size() <= 2, boss_lay)
	# P2-4：化形·毒腺在 507px 首领血条下不应出现末尾孤字折行
	var gland_st := {
		"tier": "huaxing", "kind": "gland", "short": "化形·毒腺", "tag": "化形·毒腺",
		"effect": XRiftAlien.effect_text("huaxing", "gland"),
		"line": XRiftAlien.bar_line("huaxing", "gland"),
		"details": XRiftAlien.detail_lines("huaxing", "gland"),
	}
	var gland_lay := XRiftAlienStatusUI.layout_bar(gland_st, XRiftAlienStatusUI.BOSS_BAR_W, 13, 2, XRiftAlienStatusUI.BOSS_BAR_W)
	var gland_no_orphan: bool = not bool(gland_lay.get("truncated", true)) and gland_lay.lines.all(func(ln): return str(ln).length() >= 4)
	check("boss_gland_no_orphan_wrap", gland_no_orphan, gland_lay)
	# P2-1：真减号 −50% 折行时不能把符号与数字劈开
	var minus_wrapped := XRiftAlienStatusUI.wrap_lines("在场时我方生命／魔法回复 −50%，回合末再生失效", 180.0, 13)
	check("wrap_keeps_true_minus_intact", minus_wrapped.any(func(ln): return str(ln).contains("−50%")), minus_wrapped)


## 4. 开战战斗文字补句与 BAR_STATUS 回退开关
func _test_battle_logs_and_rollback() -> void:
	var s := _plain_state(21)
	XRiftAlien.BAR_STATUS = true
	var lg := XBattleLogic.new()
	XRiftAlien.STAGE_OVERRIDE = 2
	XRiftAlien.ALIGN_LOBBY = false
	lg.setup(69, s, XBattleRandom.create(SEED, 1))
	XRiftAlien.apply(lg, [{"enemy": lg.enemies[0], "tier": "huaxing", "kind": "berserk", "class": "guardian"}])
	var logs := XRiftAlien.take_logs(lg)
	var texts := logs.map(func(x): return str(x.get("text", "")))
	check("start_log_has_name_and_effect", texts.any(func(t): return t.contains("漩涡的颜色渗进了") and t.contains("化形·战狂"))
		and texts.any(func(t): return t.contains("化形·战狂效果：") and t.contains("全属性 ×3")), texts)
	lg.end_battle(0)

	# 回退开关关：不补效果句、enemy_status 返回空
	XRiftAlien.BAR_STATUS = false
	var lg_off := XBattleLogic.new()
	lg_off.setup(69, s, XBattleRandom.create(SEED, 1))
	XRiftAlien.apply(lg_off, [{"enemy": lg_off.enemies[0], "tier": "huaxing", "kind": "berserk", "class": "guardian"}])
	var texts_off := XRiftAlien.take_logs(lg_off).map(func(x): return str(x.get("text", "")))
	check("rollback_off_no_effect_log_no_status", not texts_off.any(func(t): return t.contains("效果："))
		and XRiftAlien.enemy_status(lg_off.enemies[0], lg_off).is_empty(), texts_off)
	lg_off.end_battle(0)
	XRiftAlien.BAR_STATUS = true
	XRiftAlien.ALIGN_LOBBY = true
	XRiftAlien.STAGE_OVERRIDE = 4


## 5. 首领顶部血条 4 种 × 3 级实机截图＋不压下方状态面板＋触屏点按展开完整说明
func _test_boss_scene_all_12() -> void:
	var s := _plain_state(21)
	var sc := XBattleScene.new()
	sc.setup(756, true, false, XDB.map(117))  # 21 层【求道者】关羽（有顶部血条与下方首领状态面板）
	add_child(sc)
	await frames(25)
	var boss: XEnemy = sc.logic.enemies[0]
	check("boss_scene_has_top_bar", sc.boss_hp != null and sc.boss_hp.battler == boss and sc.boss_hp.visible)
	for kind in KINDS:
		for tier in TIERS:
			_force_alien(sc, boss, tier, kind)
			await frames(4)
			var ab := sc.boss_hp.alien_box
			var bar_bottom := sc.boss_hp.position.y + ab.position.y + ab.size.y
			var panel_y := sc.boss_panel.bar.position.y if sc.boss_panel != null and sc.boss_panel.visible else 999.0
			check("boss_%s_%s_visible_no_overlap" % [kind, tier],
				ab != null and ab.visible and sc.boss_hp.alien_bar_height() > 0.0 and panel_y >= bar_bottom + 4.0,
				[ab.visible if ab else false, bar_bottom, panel_y])
			await shot("boss_%s_%s" % [kind, tier])
	# P1 回归：模拟手机触屏同一帧先发 ScreenTouch 再发模拟鼠标左键（device == DEVICE_ID_EMULATION），断言保持展开
	var boss_tap_pos := Vector2(20, 10)
	sc.boss_hp.alien_box.gui_input.emit(_make_touch(boss_tap_pos))
	sc.boss_hp.alien_box.gui_input.emit(_make_mouse(boss_tap_pos, InputEvent.DEVICE_ID_EMULATION))
	await frames(3)
	check("boss_touch_double_event_stays_open", sc.alien_detail != null and sc.alien_detail.visible and sc.alien_detail.pinned and sc.alien_detail.target_enemy == boss)
	await shot("boss_knell_huaxing_detail")
	# 再点一次（同样双事件）关闭
	sc.boss_hp.alien_box.gui_input.emit(_make_touch(boss_tap_pos))
	sc.boss_hp.alien_box.gui_input.emit(_make_mouse(boss_tap_pos, InputEvent.DEVICE_ID_EMULATION))
	await frames(3)
	check("boss_touch_double_event_closes", not sc.alien_detail.visible)
	# 桌面鼠标左键点按（device == 0）仍正常展开与收起
	sc.boss_hp.alien_box.gui_input.emit(_make_mouse(boss_tap_pos, 0))
	await frames(2)
	check("boss_desktop_mouse_opens", sc.alien_detail.visible and sc.alien_detail.pinned and sc.alien_detail.target_enemy == boss)
	sc.boss_hp.alien_box.gui_input.emit(_make_mouse(boss_tap_pos, 0))
	await frames(2)
	check("boss_desktop_mouse_closes", not sc.alien_detail.visible)
	# 补拍侵染·丧钟详情卡截图（验证 P2-3「即死免疫可挡，无视不死与护盾」）
	_force_alien(sc, boss, "qinran", "knell")
	await frames(3)
	sc.boss_hp.alien_box.gui_input.emit(_make_mouse(boss_tap_pos, 0))
	await frames(2)
	check("boss_knell_qinran_detail_opens", sc.alien_detail.visible and sc.alien_detail.pinned)
	await shot("boss_knell_qinran_detail")
	sc.boss_hp.alien_box.gui_input.emit(_make_mouse(boss_tap_pos, 0))
	await frames(2)
	sc.logic.end_battle(0)
	sc.queue_free()
	await frames(3)


## 6. 普通敌人血条下方异化状态＋悬停／触屏展开＋未异化怪不显示
func _test_normal_enemy_and_no_alien() -> void:
	var s := _plain_state(10)
	XRiftAlien.STAGE_OVERRIDE = 1  # 先开一场无异化的普通敌群
	var sc := XBattleScene.new()
	sc.setup(2, true, false, XDB.map(5))  # 敌群 2：多只普通小怪，无首领顶部血条
	add_child(sc)
	await frames(25)
	check("normal_scene_no_boss_bar", sc.boss_hp == null or sc.boss_hp.battler == null)
	check("no_alien_no_bar", sc.logic.enemies.all(func(e): return not (sc.gauges[e].get("alien_rect", Rect2()) as Rect2).has_area()))
	await shot("normal_no_alien")

	# 把第一只普通敌人设为化形·毒腺，其余敌人保持未异化
	XRiftAlien.STAGE_OVERRIDE = 4
	var e0: XEnemy = sc.logic.enemies[0]
	_force_alien(sc, e0, "huaxing", "gland")
	await frames(5)
	var r0: Rect2 = sc.gauges[e0].get("alien_rect", Rect2())
	var other_clean := true
	for i in range(1, sc.logic.enemies.size()):
		if (sc.gauges[sc.logic.enemies[i]].get("alien_rect", Rect2()) as Rect2).has_area():
			other_clean = false
	check("normal_alien_bar_shown_in_bounds", r0.has_area() and r0.position.x >= 0.0 and r0.end.x <= 1280.0 and other_clean, [r0, other_clean])
	await shot("enemy_normal_gland_huaxing")

	# P1 回归：模拟手机触屏同一帧先发 ScreenTouch 再发模拟鼠标左键（device == DEVICE_ID_EMULATION），断言保持展开
	var tap_pos := r0.get_center()
	sc._gui_input(_make_touch(tap_pos))
	sc._gui_input(_make_mouse(tap_pos, InputEvent.DEVICE_ID_EMULATION))
	await frames(3)
	check("normal_enemy_touch_double_event_stays_open", sc.alien_detail.visible and sc.alien_detail.pinned and sc.alien_detail.target_enemy == e0)
	await shot("enemy_normal_gland_huaxing_detail")
	# 点按浮卡自身关闭，同帧后续模拟鼠标左键落到场景上也不得重新打开
	sc.alien_detail._gui_input(_make_touch(Vector2(20, 20)))
	sc._gui_input(_make_mouse(tap_pos, InputEvent.DEVICE_ID_EMULATION))
	await frames(3)
	check("normal_enemy_detail_close_no_reopen", not sc.alien_detail.visible)
	# 桌面鼠标左键点按普通敌人异化条与浮卡仍正常开关
	sc._gui_input(_make_mouse(tap_pos, 0))
	await frames(2)
	check("normal_enemy_desktop_mouse_opens", sc.alien_detail.visible and sc.alien_detail.pinned and sc.alien_detail.target_enemy == e0)
	sc.alien_detail._gui_input(_make_mouse(Vector2(20, 20), 0))
	await frames(2)
	check("normal_enemy_desktop_mouse_closes", not sc.alien_detail.visible)
	sc.logic.end_battle(0)
	sc.queue_free()
	await frames(3)


## 7. 天启篇零变化（即使高阶段也绝不触发血条下方异化状态）
func _test_tianqi_zero_diff() -> void:
	var ts := _tianqi_state()
	XRiftAlien.STAGE_OVERRIDE = 4
	var sc := XBattleScene.new()
	sc.setup(756, true, false, XDB.map(117))
	add_child(sc)
	await frames(25)
	var e0: XEnemy = sc.logic.enemies[0]
	check("tianqi_status_empty", XRiftAlien.enemy_status(e0, sc.logic).is_empty())
	check("tianqi_boss_bar_zero_extra", sc.boss_hp == null or sc.boss_hp.alien_bar_height() == 0.0)
	check("tianqi_enemy_no_alien_rect", sc.logic.enemies.all(func(e): return not (sc.gauges[e].get("alien_rect", Rect2()) as Rect2).has_area()))
	await shot("tianqi_zero_diff")
	sc.logic.end_battle(0)
	sc.queue_free()
	await frames(3)
