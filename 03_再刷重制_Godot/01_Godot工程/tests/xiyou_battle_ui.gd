extends Node
## 战斗画面验收：与原版参照（04_验证/本地结果/原版参照/40～43，地图 5、队伍 狗逍遥/修/罗琳/美娜、敌群 2）同一场面，
## 核对站位、窗口矩形与操作流程。内存新游戏，不写任何存档。窗口模式加 -- --out=<目录> 截图。

const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"
var results := []
var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	if has_meta("runner"):
		_run.call_deferred()
		return
	var runner := Node.new()
	runner.set_script(get_script())
	runner.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(runner)


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame


func _shot(name: String) -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		return
	RenderingServer.force_draw(false)
	_check("screenshot_" + name, get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png")) == OK)


func _until(cond: Callable, n := 900) -> bool:
	for i in range(n):
		if cond.call():
			return true
		await get_tree().process_frame
	return false


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		get_viewport().push_input(e)
		await _frames(2)


## AB_EnemyBook v1.28：指令窗按 Shift 打开「怪物信息」（本场敌人；没登记的写「？？？」），取消回到指令窗
func _battle_book(b: XBattleScene) -> void:
	await _key(KEY_SHIFT)
	await _frames(3)
	var p := b.book_page
	var unk := func(ops: Array) -> bool: return ops.any(func(o): return o[0] == "t" and o[1] == "？？？")
	_check("shift_opens_battle_book", p != null and p.in_battle and p.ids == [1] and not b.cmd_win.active, null if p == null else p.ids)
	# 没登记的敌人：战斗里照写数值（v0.01.01 玩家反馈，XEnemyBookPage.BATTLE_SHOW_UNREGISTERED）；关掉照原版写「？？？」；图鉴仍不画
	if p != null:
		var en: XEnemy = p.enemy(p.ids[0])
		_check("battle_book_unregistered_shown", not XEnemyBook.registered(XState.current, en.enemy_id) and not unk.call(p._status_ops)
			and XEnemyBookPage.status_ops(en, true).is_empty())
		XEnemyBookPage.BATTLE_SHOW_UNREGISTERED = false
		_check("battle_book_unregistered_rollback", unk.call(XEnemyBookPage.status_ops(en, false)))
		XEnemyBookPage.BATTLE_SHOW_UNREGISTERED = true
	await _shot("battle_42_enemy_book")
	# 窗口读数：与 ui_reference/review_system_pages.js 的 battle_book 同态，review_system_pages_compare.py 核对
	if p != null and out_dir != "" and DisplayServer.get_name() != "headless":
		var data := {"shot": "battle_42_enemy_book", "windows": {}}
		for k in ["index_win", "status_win"]:
			var w: Control = p.get(k)
			data.windows[k] = {"rect": [w.position.x, w.position.y, w.size.x, w.size.y], "visible": w.is_visible_in_tree()}
		FileAccess.open(out_dir.path_join("battle_42_enemy_book.json"), FileAccess.WRITE).store_string(JSON.stringify(data, "  "))
	await _press("ui_cancel")
	await _frames(3)
	_check("battle_book_cancel_back", b.book_page == null and b.cmd_win != null and b.cmd_win.active and b.list_win == null)


## 状态详情（installEquipmentStatusRuntime open('status')）：点右侧状态格打开，指令窗失活；Esc 关掉回指令窗
func _status_detail(b: XBattleScene) -> void:
	var a: XActor = b.logic.actors[1]
	var row: XSideStatus = b.status_rows[a]
	_check("status_cell_tip", row.cell_tip().begins_with(a.display_name() + "：") and row.cell_tip().ends_with("；点击查看全部状态"), row.cell_tip())
	var r := row.cell_button.get_global_rect()
	_check("status_cell_rect", r.size == Vector2(32, 32) and is_equal_approx(r.position.y, row.global_position.y + 20) and is_equal_approx(r.position.x, row.global_position.x - 36), r)
	await _mouse(r.get_center(), MOUSE_BUTTON_LEFT)
	await _frames(2)
	var p := b.status_panel
	_check("status_panel_open", p != null and p.actor() == a and not b.cmd_win.active and p.tab == "全部")
	await _shot("battle_43_status_detail")
	await _key(KEY_ESCAPE)
	await _frames(2)
	_check("status_panel_closed", b.status_panel == null and b.cmd_win != null and b.cmd_win.active)


## 真实鼠标事件（按下＋松开），坐标是视口坐标。headless 下根视口只有 64×64，点在外面 GUI 收不到（也到不了
## _unhandled_input）；点的时候把根视口临时设成游戏窗口的 1280×720（全屏的战斗场景跟着铺满，同真机），点完还原
func _mouse(pos: Vector2, button: MouseButton) -> void:
	var root := get_tree().root
	var old := root.size
	if old.x < 1280 or old.y < 720:
		root.size = Vector2i(1280, 720)
		await _frames(1)
	for down in [true, false]:
		if not down and button in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			break
		var e := InputEventMouseButton.new()
		e.button_index = button
		e.pressed = down
		e.position = pos
		e.global_position = pos
		Input.parse_input_event(e)
		await _frames(2)
	if root.size != old:
		root.size = old
		await _frames(1)


func _press(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	get_viewport().push_input(e)
	await _frames(2)
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	get_viewport().push_input(r)
	await _frames(2)


## 按住键的回显（XKeyRepeat 按 24／6 帧补的那种）：带虚拟键标记，免得被 XKeyRepeat 当系统回显吞掉；发完补松开
func _echo(code: Key) -> void:
	for pressed in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = pressed
		e.echo = pressed
		e.set_meta(XTouchControls.REPEAT_META, true)
		get_viewport().push_input(e)
		await _frames(2)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("xiyou_battle_ui")  # 本机开着自动战斗时指令窗不出现，后面全空
	XPartyFormation.ENABLED = false  # 对照原版站位：战斗站位回退到原版竖排（新阵型见 xiyou_party_formation）
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	seed(20261013)
	var s := XState.new_game(3, 1, [8, 9, 10])
	s.random_master = "2026101300000001"
	s.gain_item(1, 5)
	# 战斗物品窗口与物品页共用 XItemMarks.apply_list：置顶的在最前、名字带标记；不记看过（item_list_oracle.json）
	s.gain_item(5, 2)
	s.flags.TopItem = [5]
	s.flags.ItemSpLock = [1]
	# 先手美娜的唯一战技「寒锋」要求武器类型 1，默认水果刀（类型 0）在正式版也放不了（wtype_probe）；换成类型 1 的剃须刀
	s.actor(10).change_level_mv(10)  # 原版 req_level:10；一级会在 refresh 卸回背包。
	s.actor(10).equips[0] = XGear.create("weapon", 14)
	s.actor(10).refresh_passive()
	s.map_id = 5
	s.x = 10
	s.y = 10
	s.direction = 2
	get_tree().change_scene_to_file(MAP_SCENE)
	var ok := await _until(func(): return get_tree().current_scene is XMapScene and get_tree().current_scene.player != null and not get_tree().current_scene.busy)
	_check("map5_loaded", ok)
	var map: XMapScene = get_tree().current_scene
	await _frames(10)
	XMessageBox.auto = false
	map._set_busy(true)
	var res := {"value": null}
	var go := func(): res.value = await map.start_battle(2, true, false)
	go.call()
	ok = await _until(func(): return _battle(map) != null and _battle(map).cmd_win != null)
	_check("command_shown", ok)
	var b: XBattleScene = _battle(map)
	if b == null:
		_finish()
		return
	# 此夹具要操作美娜的寒锋（需 5 TP）；开战 TP 是本场 rule 的 0～24 随机，显式补足操作前提。
	var cold := XDB.rec("Skills", 3644)
	_check("skill_fixture_user", b._active == s.actor(10), null if b._active == null else b._active.actor_id)
	s.actor(10).tp = maxf(s.actor(10).tp, float(b.logic.skill_cost(s.actor(10), cold).tp))
	_check("skill_fixture_usable", b.logic.can_use(s.actor(10), cold), {"tp": s.actor(10).tp, "cost": b.logic.skill_cost(s.actor(10), cold)})
	# 站位（原版运行时：角色 x 819，y 230/329/427/526；敌人 = 敌群坐标 y + 48）
	var homes := b.logic.actors.map(func(a): return b.sprites[a].home)
	_check("actor_column", homes == [Vector2(819, 230), Vector2(819, 329), Vector2(819, 427), Vector2(819, 526)], homes)
	var ehomes := b.logic.enemies.map(func(e): return b.sprites[e].home)
	_check("enemy_reposition", ehomes == [Vector2(262, 331), Vector2(201, 463), Vector2(353, 409)], ehomes)
	_check("five_layout", XBattleScene.party_layout(5) == [Vector2(769, 216), Vector2(869, 297), Vector2(769, 378), Vector2(869, 459), Vector2(769, 540)], XBattleScene.party_layout(5))
	_check("actor_scale", is_equal_approx(b.sprites[b.logic.actors[0]].body_scale, 0.75))
	await _frames(30)
	await _shot("battle_40_input")
	await _shield_side(b, s)
	await _message_101(b)
	await _screen_fx(b)
	await _race_ui(b, s)
	await _select_confirm(b, s)
	await _alien_pick(b, s)
	await _alien_mimic(b, s)
	await _status_detail(b)
	# 指令窗（原版：851,462,220,196；6 条居中）
	var cw: XBattleList = b.cmd_win
	_check("command_rect", [cw.position, cw.size] == [Vector2(851, 462), Vector2(220, 196)], [cw.position, cw.size])
	_check("command_entries", cw.entries.map(func(e): return e.text) == ["攻击", "战技", "魔法", "防御", "物品", "逃跑"], cw.entries.map(func(e): return e.text))
	# Kyo 11-06 实机：鼠标左键点指令窗第 2 行先选中、再点一次确定→打开技能列表；右键回指令窗
	var row_at := func(w: XBattleList, i: int) -> Vector2:
		return (w.get_parent() as CanvasItem).get_global_transform() * (w.position + Vector2(w.padding + 20, w.padding + (i - w.top + 0.5) * XBattleList.LH))
	# 审查报告第 7 项：走真实事件分发（Input.parse_input_event → 视口 → GUI／_unhandled_input），不直接调 _gui_input
	for n in 2:
		await _mouse(row_at.call(cw, 1), MOUSE_BUTTON_LEFT)
	_check("mouse_pick_command", b.list_win != null, b.list_win != null)
	if b.list_win != null:
		# 滚轮：列表行数多于可见行时下滚一行（Window_Selectable.processWheel → scrollDown）
		var lw: XBattleList = b.list_win
		var many := lw.entries.size() > lw.rows
		var top0 := lw.top
		var idx0 := lw.index
		await _mouse(row_at.call(lw, lw.top), MOUSE_BUTTON_WHEEL_DOWN)
		_check("mouse_wheel_list", (lw.top > top0) if many else (lw.index == idx0 and b.list_win == lw), [many, top0, lw.top, idx0, lw.index])
		# 列表里左键点另一行：只选中（再点才确定）；点的是光标所在行会直接确定，所以挑一行光标不在的
		var row := lw.top if lw.index != lw.top else mini(lw.top + 1, lw.entries.size() - 1)
		if row != lw.index:
			await _mouse(row_at.call(lw, row), MOUSE_BUTTON_LEFT)
			var still := is_instance_valid(lw) and b.list_win == lw
			_check("mouse_pick_list_row", still and lw.index == row, [still, lw.index if still else -1, row])
		if is_instance_valid(lw) and b.list_win == lw:
			await _press("ui_cancel")
		await _frames(3)
	cw = b.cmd_win  # 关列表后指令窗是新建的
	if cw != null:
		cw.select(0)
	# 自动、变速按钮不拿键盘焦点（拿了的话空格／J 会先按到它们）
	_check("speed_auto_no_focus", b.auto_btn.focus_mode == Control.FOCUS_NONE and b.speed_btn.focus_mode == Control.FOCUS_NONE)
	# O-218·空列表一行高：没有技能时也按一行高；关掉照原版只剩内边距
	var empty := XBattleList.create(b.ui, [], 450)
	_check("empty_list_one_row", empty.rows == 1 and empty.size.y == XBattleList.LH + empty.padding * 2, [empty.rows, empty.size])
	empty.queue_free()
	XBattleList.EMPTY_ONE_ROW = false
	var raw := XBattleList.create(b.ui, [], 450)
	_check("empty_list_v028", raw.rows == 0 and raw.size.y == raw.padding * 2, [raw.rows, raw.size])
	raw.queue_free()
	XBattleList.EMPTY_ONE_ROW = true
	# 战技 → 技能列表（原版：830,478,450,51）
	await _press("ui_down")
	await _press("ui_accept")
	await _frames(5)
	var lw: XBattleList = b.list_win
	_check("skill_list_open", lw != null)
	if lw:
		_check("skill_list_rect", lw.position.x == 830.0 and lw.size == Vector2(450, 29 * lw.rows + 22), [lw.position, lw.size, lw.rows])
		# HelpExtend 说明卡：选中技能的卡在列表左侧，不盖住列表（原版参照 41：卡右边 ≈ 列表左边 −28）
		var hc: XHelpCard = b.help_card
		_check("skill_help_card", hc != null and hc.visible and hc.rows.size() > 0 and str(hc.rows[0][0]) == str(lw.entries[lw.index].text), null if hc == null else hc.rows.slice(0, 1))
		if hc:
			_check("skill_help_card_left_of_list", hc.position.x + hc.size.x + 10 <= lw.position.x and hc.position.y >= 0 and hc.position.y + hc.size.y <= 720, [hc.position, hc.size])
	await _shot("battle_41_skill")
	await _press("ui_cancel")
	await _frames(3)
	_check("list_cancel_back_to_command", b.list_win == null and b.cmd_win != null and b.cmd_win.active)
	await _battle_book(b)
	await _press("ui_up")
	await _press("ui_accept")
	await _frames(10)
	_check("target_mode", b._target_mode == "enemy")
	# Olivia_SideBattleUI updateFadeOut：选目标时指令窗不 hide，停用并 16 帧淡到 0（原版参照 selhelp2_attack／selhelp2_skill_target）
	_check("target_cmd_fading", b.cmd_win != null and b.cmd_win.visible and not b.cmd_win.active and b.cmd_win.modulate.a < 1.0, null if b.cmd_win == null else b.cmd_win.modulate.a)
	await get_tree().create_timer(0.35).timeout
	_check("target_cmd_faded_out", b.cmd_win != null and b.cmd_win.visible and b.cmd_win.modulate.a == 0.0, null if b.cmd_win == null else b.cmd_win.modulate.a)
	var target: XEnemy = b._hover
	_check("target_defaults_to_rightmost", target != null and b.sprites[target].home.x == 353)
	_check("only_selected_cursor", b.sprites.values().filter(func(v): return v.selected).size() == 1 and b.sprites[target].cursor != null)
	_check("target_hides_help_card", b.help_card == null or not b.help_card.visible)
	_check("auto_controls_clear_of_otb", b.auto_btn.get_global_rect().end.y < b.otb.position.y)
	await _shot("battle_42_target")
	await _press("ui_left")
	_check("keyboard_target_changes", b._hover != target and b.sprites[b._hover].selected and not b.sprites[target].selected)
	await _press("ui_cancel")
	_check("target_cancel_returns", b._target_mode == "" and b.cmd_win != null and b.cmd_win.visible and b.sprites.values().all(func(v): return not v.selected))
	_check("target_cancel_cmd_back", b.cmd_win != null and b.cmd_win.active and b.cmd_win.modulate.a == 1.0)
	await _press("ui_down")
	await _press("ui_accept")
	await _press("ui_accept")
	_check("skill_opens_target", b._target_mode == "enemy")
	# 按住取消（回显）也退出选目标（原版 Window_Selectable 认 isRepeated；O-375 HOLD_OK_TARGET）；回退开关只认新按下
	XBattleScene.HOLD_OK_TARGET = false
	await _echo(KEY_ESCAPE)
	_check("rollback_target_ignores_cancel_echo", b._target_mode == "enemy")
	XBattleScene.HOLD_OK_TARGET = true
	await _echo(KEY_ESCAPE)
	_check("skill_target_cancel_to_list", b._target_mode == "" and b.list_win != null and b.list_win.active and not b.cmd_win.active)
	await _press("ui_cancel")
	_check("skill_list_second_cancel_to_command", b.list_win == null and b.cmd_win != null and b.cmd_win.active)
	# 物品列表 → 我方目标；取消不消耗药水，目标状态条左移 24。
	for i in range(3):
		await _press("ui_down")
	await _press("ui_accept")
	_check("item_list_open", b.list_win != null)
	if b.list_win:
		var texts: Array = b.list_win.entries.map(func(e): return e.text)
		_check("item_list_marks_order", texts.size() == 2 and texts[0] == "止血草[置顶]" and texts[1] == "治疗药水(小)[锁定]" and b.list_win.index == 0, texts)
		_check("item_list_not_marked_seen", s.is_new(XDB.rec("Items", 5)) and s.is_new(XDB.rec("Items", 1)))
	await _shot("battle_43_item")
	await _press("ui_accept")
	_check("item_targets_ally", b._target_mode == "ally" and b.sprites[b._hover].cursor != null and b.status_rows[b._hover].selected)
	await _shot("battle_43b_ally_target")
	await _press("ui_cancel")
	_check("item_target_cancel_to_list", b.list_win != null and b.list_win.active and s.item_count(1) == 5)
	await _press("ui_cancel")
	for i in range(4):
		await _press("ui_up")
	await _press("ui_accept")
	target = b._hover
	var hp := target.hp
	# 按住确定（回显）在选目标也确认（玩家反馈：原版按住空格／J 连续出招）；回退开关只认新按下
	XBattleScene.HOLD_OK_TARGET = false
	await _echo(KEY_ENTER)
	_check("rollback_target_ignores_ok_echo", b._target_mode == "enemy" and target.hp == hp)
	XBattleScene.HOLD_OK_TARGET = true
	await _echo(KEY_ENTER)
	ok = await _until(func(): return b._target_mode == "" and target.hp < hp)
	_check("keyboard_target_confirm_attacks", ok, [hp, target.hp])
	_check("hold_ok_echo_confirms_target", ok)
	await _frames(4)
	await _shot("battle_48_attack")
	await _frames(16)
	await _shot("battle_48b_popup")
	_check("action_log_shown", b._log_lines.size() == 1 and b._log_lines[0].simple)
	# MOG_ComboCounter：打中显示「N 击中」（参照 48_attack_f42「1 击中」），数字中心 (115−30×位数+30×i, 135)、底图 (118,124)
	ok = await _until(func(): return b.combo.hits >= 1 and b.combo.layout_alpha == 255 and b.combo.digits.size() == 1)
	_check("combo_counts_in_battle", ok and b.combo.position == b._origin and b.combo.digits[0].dx == -30.0, [b.combo.hits, b.combo.digits])
	_combo_rules()
	await _prey_pick(b, s)
	# 真实打完这一战（同原版参照 45～47：敌人 HP 设为 1 后普通攻击），截取胜利镜头与结算
	# 循环上限只是防死循环；美娜装上武器后约需 62 轮，留足余量
	for i in range(200):
		for e in b.logic.enemies:
			if e.is_alive():
				e.hp = 1.0
		if b.logic.is_won():
			break
		if b.cmd_win != null and b.cmd_win.active and b._target_mode == "":
			await _press("ui_accept")
			await _frames(3)
			if b._target_mode != "":
				await _press("ui_accept")
		await _frames(10)
	ok = await _until(func(): return b.ui.get_children().any(func(c): return c is XVictoryScreen), 900)
	_check("real_victory_screen", ok)
	await get_tree().create_timer(0.5).timeout
	await _shot("battle_46_victory_window")
	await get_tree().create_timer(4.0).timeout
	await _shot("battle_47_victory_later")
	var vs: XVictoryScreen = b.ui.get_children().filter(func(c): return c is XVictoryScreen)[0] if ok else null
	if vs:
		vs.queue_free()
	# 五人结算与空掉落：第五行仍在画面内，不画虚构的「没有获得物品」。
	var members: Array = s.battle_members().duplicate()
	members.append(s.actor(2))
	var before := {}
	for a in members:
		before[a] = {"exp": a.exp_total, "level": a.level}
	var victory := XVictoryScreen.new()
	victory.setup({"gold":1234,"exp":5678,"drops":[]}, before, members, false)
	b.hide()
	map.ui.add_child(victory)
	await get_tree().create_timer(3.1).timeout
	_check("victory_five_fit", victory.rows.size() == 5 and XVictoryScreen.ROW_Y + 4 * XVictoryScreen.ROW_STEP + 72 <= 720)
	_check("victory_empty_drop_list", victory._drops.is_empty())
	await _shot("battle_44_victory_5_empty")
	_check("victory_sorted_drops", XVictoryScreen.grouped_drops([{ "kind":3,"id":2},{"kind":1,"id":2},{"kind":1,"id":1},{"kind":1,"id":2}]) == [{"kind":1,"id":1,"count":1},{"kind":1,"id":2,"count":2},{"kind":3,"id":2,"count":1}])
	_finish()


## XComboCounter 逐帧规则（不依赖战斗随机）
func _combo_rules() -> void:
	var c := XComboCounter.new()
	add_child(c)
	c.set_physics_process(false)
	var a := XActor.new()
	var e := XEnemy.new()
	c.action_started()
	for i in range(12):
		c.applied(a, e, true, 1, 100.0)
	c.step()
	var hold := c.timer == 90 and c.hits == 12 and c.total == 1200.0 and c.digits.size() == 2 and c.digits.map(func(g): return [g.n, g.dx]) == [[1, -60.0], [2, -30.0]]
	for i in range(30):
		c.step()
	hold = hold and c.timer == 90 and is_equal_approx(c.digits[0].scale, 1.0)   # 行动中不倒数；10 帧缩回 1 倍
	c.action_ended()
	for i in range(89):
		c.step()
	var counting := c.timer == 1 and c.hits == 12
	c.step()
	var reset := c.timer == 0 and c.hits == 0 and c.layout_alpha == 255
	var frames := 0
	while c.layout_alpha > 0 and frames < 100:
		c.step()
		frames += 1
	_check("combo_hold_and_fade", hold and counting and reset and frames == 26 and c.slide == 26 and c.digits.all(func(g): return g.alpha == 0), [hold, counting, reset, frames, c.slide])
	# 不带伤害类型不算；角色打敌人未命中、敌人打中角色都会打断
	c.applied(a, e, true, 0, 0.0)
	c.step()
	var no_damage := c.timer == 0 and c.hits == 0
	c.applied(a, e, true, 1, 5.0)
	c.step()
	c.applied(a, e, false, 1, 0.0)
	c.step()
	var miss_breaks := c.timer == 0 and c.hits == 0
	c.action_started()
	c.applied(a, e, true, 1, 5.0)
	c.step()
	c.applied(e, a, true, 1, 5.0)
	c.step()
	_check("combo_breaks", no_damage and miss_breaks and c.timer == 0 and c.hits == 0 and not c.acting, [no_damage, miss_breaks, c.timer, c.acting])
	c.queue_free()


func _battle(map: XMapScene) -> XBattleScene:
	for c in map.ui.get_children():
		if c is XBattleScene:
			return c
	return null


func _finish() -> void:
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)


## 战斗里的 101（十六层敌群 165 第 4 回合）：原版参照 battle_msg_101_formal（ui_reference 战斗夹具加同一条消息，无头像、背景 0、
## 位置 2）：消息窗 0,548,1280,172；名字框 \\n<海拉的幻影> 左对齐 0,484,298,64，黄字（\\c[6]）；右侧状态与行动顺序条照常显示。
## 另三种切片里真有的写法（八戒_45 用同一夹具截 battle_msg_101_face／_middle／_bigfont，读数见各行）：
## 带头像（三十层敌群 466 玉皇大帝，QY touxiang 2）：正文从 168 起（newLineX），名字框 0,484,272,64；
## 中间位置（敌群 825 圣劫使，位置 1）：消息窗 0,274,1280,172，无名字框；
## 放大字（敌群 831 魇脑，KH06-2_faces_MV_03 4，\\{\\{…\\}\\}\\!）：名字框 0,484,220,64，正文 168 起。
## 敌群事件只在回合里跑（没有指令窗），这里先收起指令窗模拟回合中，确认后再放回。
func _message_101(b: XBattleScene) -> void:
	# 原版窗口层 Window_Message 在 Window_OTBDisplay 之后：消息窗压在行动顺序条上（头像盖住条左端），也在敌人血条（z 5）之上
	_check("msg101_above_otb", b.message.z_index >= b.otb.z_index and b.message.get_index() > b.otb.get_index() and b.message.get_parent() == b.otb.get_parent(),
		[b.message.z_index, b.otb.z_index, b.message.get_index(), b.otb.get_index()])
	# 伤害数字在战斗图（z 0）与敌人血条（z 5）之上、窗口层（消息窗 8、帮助卡 10）之下：弹出时消息窗不被数字盖住
	_check("popup_below_windows", XBattleScene.POPUP_Z > 5 and XBattleScene.POPUP_Z < b.message.z_index, [XBattleScene.POPUP_Z, b.message.z_index])
	await _message_case(b, "msg101", {"face": "", "index": 0, "background": 0, "position": 2, "lines": ["\\n<海拉的幻影>很久没有打的这么尽兴了，哈哈哈。"]},
		Rect2(0, 548, 1280, 172), Rect2(0, 484, 298, 64), 0.0, "battle_49_message_101")
	await _message_case(b, "msg101_face", {"face": "QY touxiang", "index": 2, "background": 0, "position": 2, "lines": ["\\n<玉皇大帝>你确实很强，不过到此为止了！"]},
		Rect2(0, 548, 1280, 172), Rect2(0, 484, 272, 64), 168.0, "battle_49b_message_101_face")
	await _message_case(b, "msg101_middle", {"face": "", "index": 0, "background": 0, "position": 1, "lines": ["天空中的圣雷积攒到了极限"]},
		Rect2(0, 274, 1280, 172), Rect2(), 0.0, "battle_49c_message_101_middle")
	await _message_case(b, "msg101_bigfont", {"face": "KH06-2_faces_MV_03", "index": 4, "background": 0, "position": 2, "lines": ["\\n<魇脑>\\{\\{前所未有的兴奋！\\}\\}\\!"]},
		Rect2(0, 548, 1280, 172), Rect2(0, 484, 220, 64), 168.0, "battle_49d_message_101_bigfont")
	await _message_case(b, "msg101_click", {"face": "", "index": 0, "background": 0, "position": 2, "lines": ["第一句\\!", "第二句"]},
		Rect2(0, 548, 1280, 172), Rect2(), 0.0, "", true)


## name_rect 为空时应没有名字框；left 是正文起点（有头像时 168）
func _message_case(b: XBattleScene, tag: String, msg: Dictionary, rect: Rect2, name_rect: Rect2, left: float, shot: String, by_click := false) -> void:
	var cw: XBattleList = b.cmd_win
	cw.active = false
	cw.hide()
	var done := {"v": false}
	var go := func():
		await b.message.run(msg)
		done.v = true
	go.call()
	var shown := await _until(func(): return b.message.win.openness >= 255 and (b.message._state == null or b.message.win.pause))
	await _frames(40)
	var w := b.message.win
	var nw := b.message.name_win
	var origin: Vector2 = b.message.global_position
	_check(tag + "_shown", shown)
	_check(tag + "_rect", Rect2(origin + w.position, w.size) == rect, [origin + w.position, w.size])
	if name_rect.has_area():
		_check(tag + "_name_rect", nw.visible and nw.openness >= 255 and Rect2(origin + nw.position, nw.size) == name_rect, [origin + nw.position, nw.size, nw.openness])
	else:
		_check(tag + "_no_name", not nw.visible or nw.openness == 0, [nw.visible, nw.openness])
	if left > 0.0:
		var xs: Array = b.message._page_glyphs.filter(func(g): return g.has("t")).map(func(g): return float(g.x))
		_check(tag + "_text_left", not xs.is_empty() and xs.min() == left, xs.slice(0, 3))
	if shot != "":
		await _shot(shot)
	# \\! 停住时按一次继续，文字完再按一次关闭
	for i in range(3):
		if done.v:
			break
		if by_click:
			# 停住后消息窗还有几帧等待（Window_Message.updateWait，这期间不收输入，原版同）；一次点击要 6 帧，等它走完再点
			await _until(func(): return done.v or (b.message.win.pause and b.message._wait == 0), 120)
			if done.v:
				break
			await _mouse(rect.get_center(), MOUSE_BUTTON_LEFT)  # 审查报告第 7 项：战斗消息用鼠标左键翻页（真实事件分发）
		else:
			await _press("ui_accept")
		await _until(func(): return done.v or b.message.win.pause, 120)
	_check(tag + "_closed", await _until(func(): return done.v and w.openness == 0 and nw.openness == 0, 120), [done.v, w.openness, nw.openness])
	cw.show()
	cw.active = true
	await _frames(2)


## 护盾侧栏（ShieldSystem 钩 Window_BattleSideHP.refresh）：原版参照 battle_shield_side（ui_reference 战斗夹具四人，
## 美娜在输入左移 48；狗逍遥 242/485＋盾 100 蓝段在条内，修 450/450＋盾 225 按 max(上限, HP＋盾) 折算，
## 罗琳 300/525＋盾 123456 写「盾12.3万」，美娜 120/480＋盾 2.5 亿写「盾2.5亿」）。原版 HP 窗口 (1080＋8, 序号×121＋28)，内边距 4。
func _shield_side(b: XBattleScene, s) -> void:
	var cfg := [[1, 242.0, 100.0, 1171, 1204, "盾100"], [8, 450.0, 225.0, 1198, 1252, "盾225"],
		[9, 300.0, 123456.0, 1092, 1252, "盾12.3万"], [10, 120.0, 250000000.0, 1044, 1204, "盾2.50×10⁸"]]
	var keep := []
	for c in cfg:
		var a: XActor = s.actor(c[0])
		keep.append([a, a.hp, a.shield])
		a.hp = c[1]
		a.shield = c[2]
	for row in b.status_rows.values():
		row.refresh()
	await _frames(20)
	for i in cfg.size():
		var c: Array = cfg[i]
		var row: XSideStatus = b.status_rows[s.actor(c[0])]
		var seg := XSideStatus.shield_segment(row.actor.hp, row.actor.mhp, row.actor.shield, row.position.x + 8 + XSideStatus.PAD)
		_check("shield_seg_%d" % c[0], seg == Vector2i(c[3], c[4]), [seg, row.position.x])
		_check("shield_label_%d" % c[0], "盾" + XSideStatus.shield_text(c[2]) == c[5], XSideStatus.shield_text(c[2]))
	_check("shield_label_style", XSideStatus.SHIELD_COLOR == Color8(0x88, 0xcc, 0xff) and XSideStatus.SHIELD_OUTLINE == Color(0, 0, 0, 0.7)
		and XSideStatus.SHIELD_SEG == Color8(0, 136, 255, 179), [XSideStatus.SHIELD_COLOR, XSideStatus.SHIELD_OUTLINE])
	await _shot("battle_50_shield_side")
	# 窗口模式：截图上蓝段的起止列与原版 battle_shield_side 逐像素一致（行 y＝序号×121＋28＋16～21）
	if out_dir != "" and DisplayServer.get_name() != "headless":
		var img := get_viewport().get_texture().get_image()
		var blue := func(px: Color) -> bool: return px.b8 > 150 and px.r8 < 80 and px.b8 - px.g8 > 40
		for i in cfg.size():
			var c: Array = cfg[i]
			var cols := []
			for x in range(c[3] - 3, c[4] + 3):
				if blue.call(img.get_pixel(x, i * 121 + 28 + 18)):
					cols.append(x)
			_check("shield_pixels_%d" % c[0], not cols.is_empty() and cols.min() == c[3] and cols.max() == c[4] - 1, [cols.min() if cols else null, cols.max() if cols else null])
	for k in keep:
		k[0].hp = k[1]
		k[0].shield = k[2]
	for row in b.status_rows.values():
		row.refresh()


## 种族祝福（installNativeRaceRuntime；原版参照 race_blood_cmd_off／on、race_select_poison，ui_reference 战斗夹具同一场面，美娜设为魔族）：
## 魔族指令窗在「逃跑」后加「血契：关」，窗高 196→225（7 行）；确定后变「血契：开」、光标停在该行（记忆指令开）。
## 选敌时该敌人本回合记有毒鸡汤：说明卡两行「敌人名」「毒鸡汤（回合末） 名字：量」（12 号白字、品质 0 外框）；没有就不显示。
## 卡片位置照 O-107 贴在敌人旁（原版从上一张卡位置漂移）。做完把种族、毒鸡汤与指令记忆恢复，后面的流程不受影响。
func _race_ui(b: XBattleScene, s: XState) -> void:
	var a := s.actor(10)
	var before: Dictionary = XRace.data(s, a).duplicate()
	s.race.actors["10"] = {"race": 3, "rank": 7, "free": false, "blood": false, "legacy": []}
	XRace.sync(s, a)
	b._picked.emit("back")  # 重新进指令（_command 重画指令窗）
	await _frames(5)
	var cw: XBattleList = b.cmd_win
	_check("race_blood_entries", cw != null and cw.entries.map(func(e): return e.text) == ["攻击", "战技", "魔法", "防御", "物品", "逃跑", "血契：关"],
		null if cw == null else cw.entries.map(func(e): return e.text))
	_check("race_blood_rect", cw != null and [cw.position, cw.size] == [Vector2(851, 462), Vector2(220, 225)], null if cw == null else [cw.position, cw.size])
	await _shot("battle_51_race_blood_off")
	for i in range(6):
		await _press("ui_down")
	await _press("ui_accept")
	await _frames(5)
	cw = b.cmd_win
	_check("race_blood_on", cw != null and str(cw.entries[6].text) == "血契：开" and cw.index == 6 and bool(XRace.data(s, a).blood),
		null if cw == null else [cw.entries[6].text, cw.index])
	await _shot("battle_51b_race_blood_on")
	# 毒鸡汤说明卡：在最右的敌人身上记一笔本回合的毒鸡汤（狗逍遥 115）
	var e: XEnemy = b.logic.enemies.filter(func(x): return b.sprites[x].home.x == 353)[0]
	var pid := int(XRace.config().poisons[0])
	e.state_ids.append(pid)
	var owner := s.actor(1)
	XRaceBattle.state(b.logic, owner).poison.append({"target": e, "id": pid, "amount": 115.0, "turn": XRaceBattle.turn(b.logic)})
	a.last_command = "attack"  # 光标回到「攻击」
	b._picked.emit("back")
	await _frames(5)
	await _press("ui_accept")  # 攻击 → 选敌（默认最右）
	await _frames(10)
	var hc: XHelpCard = b.help_card
	var want := e.display_name() + "\n毒鸡汤（回合末） " + owner.display_name() + "：115"
	_check("race_poison_card", hc != null and hc.visible and hc.rows.size() == 1 and str(hc.rows[0][0]) == want and int(hc.rows[0][1]) == 12,
		null if hc == null else [hc.visible, hc.rows])
	if hc:
		_check("race_poison_card_beside_enemy", not Rect2(hc.position, hc.size).intersects(Rect2(b._origin + b.sprites[e].position - Vector2(88, 40), Vector2(176, 60))),
			[hc.position, hc.size, b.sprites[e].position])
	await _shot("battle_51c_race_poison_card")
	await _press("ui_left")
	_check("race_poison_card_hides", b._hover != e and not b.help_card.visible)
	# O-107 回退（POISON_HELP_NEAR = false）：照原版 Window_BattleEnemy.updateHelp，卡从上一张卡的位置再按 setItem 修正一次
	# （x<900 右移 52、否则左移 10，y<220 下移 32、>400 上移 100、仍>500 再上移 250，超出右／下边留 30），每回到这只就再挪一次；
	# 移到没有毒鸡汤的敌人时上一段文字留着、不收
	XBattleScene.POISON_HELP_NEAR = false
	await _press("ui_right")
	var p1: Vector2 = b.help_card.position - b._origin
	_check("race_poison_card_original_shown", b._hover == e and b.help_card.visible and str(b.help_card.rows[0][0]) == want, [b._hover == e, b.help_card.visible])
	await _press("ui_left")
	_check("race_poison_card_original_stays", b._hover != e and b.help_card.visible and str(b.help_card.rows[0][0]) == want, [b.help_card.visible, b.help_card.rows])
	await _press("ui_right")
	var p2: Vector2 = b.help_card.position - b._origin
	var sz: Vector2 = b.help_card.size
	var drift := p1
	drift.x += 52 if drift.x < 900 else -10
	drift.y += 32 if drift.y < 220 else 0
	drift.y -= 100 if drift.y > 400 else 0
	drift.y -= 250 if drift.y > 500 else 0
	if drift.x + sz.x > 1280:
		drift.x = 1280 - sz.x - 30
	if drift.y + sz.y > 720:
		drift.y = 720 - sz.y - 30
	_check("race_poison_card_original_drifts", p2.is_equal_approx(drift) and not p2.is_equal_approx(p1), [p1, p2, drift])
	XBattleScene.POISON_HELP_NEAR = true
	b.help_card.visible = false
	await _press("ui_cancel")
	await _frames(5)
	# 恢复
	XRaceBattle.state(b.logic, owner).poison.clear()
	e.state_ids.erase(pid)
	s.race.actors["10"] = before
	XRace.sync(s, a)
	a.last_command = ""
	b._picked.emit("back")
	await _frames(5)


## 指令窗光标移到某技能类型，打开列表并确定该技能（列表顺序同 battle_skills 按类型筛）。
## 返回列表里的序号（确定后列表就关了，要先记下）；没找到返回 -1。
func _choose_skill(b: XBattleScene, a: XActor, id: int) -> int:
	var sk := XDB.rec("Skills", id)
	var keys: Array = b._command_entries(a).map(func(e): return str(e.key))
	var ci := keys.find("stype:%d" % int(sk.stypeId))
	if ci < 0 or b.cmd_win == null:
		return -1
	b.cmd_win.select(ci)
	await _press("ui_accept")
	await _frames(3)
	var list := b.logic.battle_skills(a).filter(func(x): return int(x.stypeId) == int(sk.stypeId))
	var idx := list.find_custom(func(x): return int(x.id) == id)
	if b.list_win == null or idx < 0:
		return -1
	b.list_win.select(idx)
	await _press("ui_accept")
	await _frames(5)
	return idx


## YEP Select Help Window（原版参照 selhelp_all_enemies／random_enemy／user／all_allies，ui_reference 战斗夹具同一场面）：技能／物品确定后，
## 除 scope 0 外都先进选目标（onSelectAction 的 forceSelection）。全体／随机敌人：选敌、光标可移动、默认最右、只亮光标那只；
## 自身：锁在行动者；全体我方：锁在第 1 位。帮助窗不出字（说明卡没有 setBattler，YEP 抛错被吞），取消回技能列表原位。
## 攻击指令（YEP_WeaponUnleash commandAttack）先判 needsSelection，不受强制。做完恢复技能与 MP。
func _select_confirm(b: XBattleScene, s: XState) -> void:
	var a := s.actor(10)
	var ids := a.skill_ids.duplicate()
	var mp := a.mp
	var last := [a.last_command, a.last_battle_skill]
	for id in [10, 306, 108]:
		a.learn_skill(id)
	a.mp = a.mmp
	b._picked.emit("back")
	await _frames(5)
	for on in [true, false]:
		XBattleScene.SELECT_ALL_HIGHLIGHT = on
		for c in [[10, "enemy", "all_enemies"], [306, "ally", "user"], [108, "ally", "all_allies"]]:
			var tag: String = c[2] + ("" if on else "_off")
			var idx := await _choose_skill(b, a, c[0])
			var ok := idx >= 0
			_check("selhelp_%s_mode" % tag, ok and b._target_mode == c[1], [ok, b._target_mode])
			_check("selhelp_%s_no_help_text" % tag, b.help_card == null or not b.help_card.visible)
			# O-112 开：全体／随机那一组一起亮，箭头只在光标那只；关（原版）：只亮光标那只
			var group: Array = []
			if on and c[2] == "all_enemies":
				group = b.logic.alive(b.logic.enemies)
			elif on and c[2] == "all_allies":
				group = b.logic.alive(b.logic.actors)
			var lit: Array = b.sprites.keys().filter(func(k): return b.sprites[k].selected)
			_check("selhelp_%s_lit" % tag, lit.size() == maxi(1, group.size()) and group.all(func(x): return lit.has(x)), [lit.size(), group.size()])
			_check("selhelp_%s_one_arrow" % tag, b.sprites.values().filter(func(v): return v.selected and v.show_cursor).size() == 1 and b.sprites[b._hover].show_cursor)
			# 技能窗 onSelectAction 时 hide；指令窗留着、停用、淡出（Olivia updateFadeOut）
			_check("selhelp_%s_cmd_kept_fading" % tag, b.list_win == null and b.cmd_win != null and b.cmd_win.visible and not b.cmd_win.active and b.cmd_win.modulate.a < 1.0)
			var first = b._hover
			match tag:
				"all_enemies", "all_enemies_off":
					_check("selhelp_all_enemies_rightmost" + ("" if on else "_off"), first is XEnemy and b.sprites[first].home.x == 353)
					await _shot("battle_52_selhelp_all_enemies" + ("" if on else "_off"))
					await _press("ui_left")
					_check("selhelp_all_enemies_cursor_moves" + ("" if on else "_off"), b._hover is XEnemy and b._hover != first)
				"user", "user_off":
					_check("selhelp_user_self" + ("" if on else "_off"), first == a)
					await _shot("battle_52b_selhelp_user" + ("" if on else "_off"))
				"all_allies", "all_allies_off":
					_check("selhelp_all_allies_first" + ("" if on else "_off"), first == b.logic.actors[0])
					await _shot("battle_52c_selhelp_all_allies" + ("" if on else "_off"))
			if c[2] != "all_enemies":
				await _press("ui_down")
				_check("selhelp_%s_locked" % tag, b._hover == first)
			await _press("ui_cancel")
			await _frames(3)
			_check("selhelp_%s_cancel_cmd_shown" % tag, b.cmd_win != null and b.cmd_win.modulate.a == 1.0 and not b.cmd_win.active)
			_check("selhelp_%s_cancel_to_list" % tag, b._target_mode == "" and b.list_win != null and b.list_win.active and b.list_win.index == idx,
				[b._target_mode, null if b.list_win == null else b.list_win.index, idx])
			await _press("ui_cancel")
			await _frames(3)
	XBattleScene.SELECT_ALL_HIGHLIGHT = true
	# 攻击指令：全体范围的攻击技能也不进选目标
	var r = await b._pick_target({"id": 0, "scope": 2, "damage": {"type": 1}}, a, false)
	_check("selhelp_attack_not_forced", r == a and b._target_mode == "")
	a.skill_ids = ids
	a.mp = mp
	a.last_command = last[0]  # 选过技能类型会记进指令记忆，不恢复的话后面的指令窗光标会停在「魔法」
	a.last_battle_skill = last[1]
	b._picked.emit("back")
	await _frames(5)


## 异化行动道具投影的选目标（_pick_target 读投影后的技能）：祸祝把自身技能（7100，scope 11）改成选敌人，默认最右；
## 逆祷普攻（scope 1）改成选友方；逆祷原 scope 3～6（炸裂火球 274）不选目标。临时把锁队词条写进异化存储，做完撤掉。
func _alien_pick(b: XBattleScene, s: XState) -> void:
	var a := s.actor(10)
	var party: Dictionary = XAlienBattle._store(b.logic).party
	var had := party.has(a)
	var old = party.get(a)
	for c in [["blessing", 7100, "enemy"], ["prayer", 1, "ally"]]:
		party[a] = {"affix": c[0], "config": {}}
		var seen := []
		get_tree().create_timer(0.3).timeout.connect(func():
			seen.append([b._target_mode, b._hover])
			b._picked.emit(null), CONNECT_ONE_SHOT)
		var r = await b._pick_target(XDB.rec("Skills", int(c[1])), a)
		var mode = seen[0][0] if not seen.is_empty() else ""
		_check("alien_pick_%s_mode" % c[0], mode == c[2] and r == null, [mode, r])
		if c[0] == "blessing":
			var h = seen[0][1] if not seen.is_empty() else null
			_check("alien_pick_blessing_rightmost", h is XEnemy and b.sprites[h].home.x == b.logic.alive(b.logic.enemies).map(func(e): return b.sprites[e].home.x).max())
	party[a] = {"affix": "prayer", "config": {}}
	var r2 = await b._pick_target(XDB.rec("Skills", 274), a)
	_check("alien_pick_prayer_random_no_select", r2 == a and b._target_mode == "", [r2, b._target_mode])
	if had:
		party[a] = old
	else:
		party.erase(a)
	await _frames(3)


## 异化百相切换仿形的选择窗（Workshop:30-34 Window_AlienMimic）：战技列表里确定切换仿形（10197）先开选仿形窗——
## 宽 380、居中、y 100，三条记录各一行（行高 36＋内边距 14×2），当前仿形不可选、光标在第一项；确定不可选的那项不动，
## 取消回技能列表原位、不记选择；选定第二项后进选目标（自身），记下选择；取消选目标回列表时选择作废。临时写锁队数据，做完撤掉。
func _alien_mimic(b: XBattleScene, s: XState) -> void:
	var a := s.actor(10)
	var party: Dictionary = XAlienBattle._store(b.logic).party
	var had := party.has(a)
	var old = party.get(a)
	var last := [a.last_command, a.last_battle_skill]
	party[a] = {"affix": "mimic", "config": {"replace": 0}, "observed": [1924, 1926, 1928], "selected": 1924}
	b._picked.emit("back")
	await _frames(5)
	var idx := await _choose_skill(b, a, XAlienBattle.switch_id())
	var w: XAlienMimicWindow = b.mimic_win
	_check("alien_mimic_open", idx >= 0 and w != null and b.list_win == null, [idx, w != null])
	if w != null:
		_check("alien_mimic_rect", [w.position - b._origin, w.size] == [Vector2(450, 100), Vector2(380, 136)], [w.position, w.size])
		_check("alien_mimic_rows", w.entries.map(func(e): return [e.text, e.enabled]) == [["测试物理100不暴击", false], ["测试火焰100不暴击", true], ["测试寒冰100不暴击", true]] and w.index == 0,
			[w.entries, w.index])
		await _shot("battle_54_alien_mimic")
		await _press("ui_accept")
		_check("alien_mimic_current_disabled", b.mimic_win == w and is_instance_valid(w))
		await _press("ui_cancel")
		await _frames(3)
		_check("alien_mimic_cancel_to_list", b.mimic_win == null and b.list_win != null and b.list_win.active and b.list_win.index == idx
			and int(party[a].get("choice", 0)) == 0, [b.mimic_win != null, null if b.list_win == null else b.list_win.index])
	await _press("ui_accept")
	await _frames(3)
	_check("alien_mimic_reopen", b.mimic_win != null)
	await _press("ui_down")
	await _press("ui_accept")
	await _frames(5)
	_check("alien_mimic_chosen_then_target", b.mimic_win == null and int(party[a].get("choice", 0)) == 1926 and b._target_mode == "ally" and b._hover == a,
		[party[a].get("choice"), b._target_mode])
	await _press("ui_cancel")
	await _frames(3)
	_check("alien_mimic_target_cancel_clears", b.list_win != null and b.list_win.active and int(party[a].get("choice", 0)) == 0, party[a].get("choice"))
	await _press("ui_cancel")
	await _frames(3)
	if had:
		party[a] = old
	else:
		party.erase(a)
	a.last_command = last[0]
	a.last_battle_skill = last[1]
	b._picked.emit("back")
	await _frames(5)


## 妖族群攻手选猎物（种族 R:258／259）：妖族放全体伤害技能（闪电）时进选敌，默认最右；换一只确定后，行动打全体、猎物就是选中的那只。
## 用此刻轮到的角色，做完把种族改回。
func _prey_pick(b: XBattleScene, s: XState) -> void:
	var ok := await _until(func(): return b.cmd_win != null and b.cmd_win.active and b._target_mode == "" and b._active is XActor)
	_check("prey_pick_ready", ok)
	if not ok:
		return
	var a: XActor = b._active
	var key := str(a.actor_id)
	var before = s.race.actors.get(key)
	var last := [a.last_command, a.last_battle_skill]
	s.race.actors[key] = {"race": 1, "rank": 7, "free": false, "blood": false, "legacy": []}
	XRace.sync(s, a)
	a.learn_skill(10)
	a.mp = a.mmp
	b._picked.emit("back")
	await _frames(5)
	ok = (await _choose_skill(b, a, 10)) >= 0
	var first = b._hover
	_check("prey_pick_enemy_mode", ok and b._target_mode == "enemy" and first is XEnemy and b.sprites[first].home.x == b.logic.alive(b.logic.enemies).map(func(e): return b.sprites[e].home.x).max(),
		[ok, b._target_mode])
	await _press("ui_left")
	var chosen = b._hover
	_check("prey_pick_moves", chosen is XEnemy and chosen != first)
	# O-112：群攻选猎物时活着的敌人全亮，箭头和闪红（猎物）只在光标那只
	var foes: Array = b.logic.alive(b.logic.enemies)
	_check("prey_pick_all_lit", foes.all(func(e): return b.sprites[e].selected), foes.map(func(e): return b.sprites[e].selected))
	_check("prey_pick_marked", chosen is XEnemy and b.sprites[chosen].prey and b.sprites[chosen].show_cursor
		and foes.filter(func(e): return e != chosen).all(func(e): return not b.sprites[e].prey and not b.sprites[e].show_cursor))
	await _shot("battle_53_prey_pick")
	await _press("ui_accept")
	ok = await _until(func(): return XRaceBattle.state(b.logic, a).lastPrey != null)
	_check("prey_pick_is_chosen", ok and XRaceBattle.state(b.logic, a).lastPrey == chosen,
		[ok, null if chosen == null else chosen.display_name()])
	await _until(func(): return b.logic.is_won() or (b.cmd_win != null and b.cmd_win.active))
	if before == null:
		s.race.actors.erase(key)
	else:
		s.race.actors[key] = before
	XRace.sync(s, a)
	a.last_command = last[0]  # 后面的胜利循环按「攻击」确定
	a.last_battle_skill = last[1]


## rules-gaps11：战斗里 221 淡出 → 101（敌群 825 第 30 回合第一句，位置 1）→ 222 淡入 → 224 红闪 [255,0,0,170] 30 帧。
## 参照 tests/fixtures/battle_screen_fx_oracle.json（ui_reference 战斗夹具，独立 Game_Interpreter 每帧在场景更新后 update）：
## frames 每帧 [k, 指令下标, 亮度, 黑幕不透明度, 闪烁强度, 闪烁层不透明度, 消息忙, 消息窗开度]，k=1 是 221 执行的那帧。
## 比：淡出、淡入、闪烁逐帧的亮度／强度；221 之后第几帧消息开始（等 24 帧）；黑幕层在战斗画面之上、窗口之下。
func _screen_fx(b: XBattleScene) -> void:
	var f := FileAccess.open("res://tests/fixtures/battle_screen_fx_oracle.json", FileAccess.READ)
	var ref: Dictionary = JSON.parse_string(f.get_as_text()) if f != null else {}
	var frames: Array = ref.get("frames", [])
	_check("screen_fx_oracle", not frames.is_empty())
	if frames.is_empty():
		return
	var sx: XBattleScreen = b.screen_fx
	# 层次：战斗画面（背景、战斗者、伤害数字、连击数）之上，伤害记录与窗口层之下；不随镜头
	var at := sx.get_index()
	_check("screen_fx_layer", at > b.field.get_index() and at > b.fx.get_index() and at > b.combo.get_index() and at < b.ui.get_index()
		and (b.record == null or at < b.record.get_index()) and not b._cam_base.has(sx), [at, b.field.get_index(), b.ui.get_index()])
	# 自动／变速（O-006 重制新增）在黑幕之下、战斗画面之上，不随镜头（ui-zorder1：原先在 ui 里，淡出时露在黑幕上）
	_check("auto_speed_under_screen_fx", b.auto_btn.get_parent().get_parent() == b.low_ui and b.speed_btn.get_parent().get_parent() == b.low_ui
		and b.low_ui.get_index() < at and b.low_ui.get_index() > b.combo.get_index() and not b._cam_base.has(b.low_ui), [b.low_ui.get_index(), at])
	var cw: XBattleList = b.cmd_win
	cw.active = false
	cw.hide()
	sx.trace = []
	var marks := {"msg": -1, "in": -1, "flash": -1, "done": false}
	var start := Engine.get_physics_frames()
	var go := func():
		await b._event_view({"type": "event_view", "fade": "out"})
		marks.msg = Engine.get_physics_frames() - start
		await b.message.run({"face": "", "index": 0, "background": 0, "position": 1, "lines": ["天空中的圣雷积攒到了极限"]})
		marks["in"] = Engine.get_physics_frames() - start
		await b._event_view({"type": "event_view", "fade": "in"})
		marks.flash = Engine.get_physics_frames() - start
		await b._event_view({"type": "event_view", "flash": [255, 0, 0, 170], "duration": 30, "wait": false})
		marks.done = true
	go.call()
	# 截图与原版 gb9_fade_f12／f24 同一画面：原版 k=12 截图时淡出已推进 11 帧（k=2 起），这里 start 之后第 n 帧已推进 n 帧
	await _shot_at_physics(start, 11, "battle_60_fade_f12")
	await _shot_at_physics(start, 23, "battle_60b_fade_f24")
	var shown := await _until(func(): return b.message.win.openness >= 255 and b.message.win.pause)
	await _frames(10)
	await _shot("battle_60c_fade_message")
	_check("screen_fx_black_under_message", shown and is_zero_approx(sx.brightness) and is_equal_approx(sx.fade_opacity(), 255.0), [shown, sx.brightness])
	# 文字完按确定关闭。消息窗在物理帧里读输入，按一次可能先走完 _update_message 再停一次（原版 Window_Message 同），
	# 所以每按一次等它推进 3 个物理帧再看（无头时一个物理帧里会跑好几个空闲帧，只数空闲帧会把几次按键挤进同一物理帧）
	for i in range(5):
		if int(marks["in"]) >= 0 or b.message.win.is_closing():
			break
		await _press("ui_accept")
		for j in range(3):
			await get_tree().physics_frame
	await _until(func(): return int(marks["in"]) >= 0, 120)
	_check("screen_fx_message_closed", int(marks["in"]) >= 0, [b.message.win.openness, b.message.win.pause])
	await _until(func(): return marks.done, 300)
	var fstart := start + int(marks.flash)
	# 原版 gb9_flash_f5 在 k=147（224 在 k=144），闪烁推进了 3 帧（强度 153）
	await _shot_at_physics(fstart, 3, "battle_60d_flash_f5")
	await _until(func(): return sx.flash_duration == 0, 120)
	# 原版逐帧：221 在 k=1，之后每帧一次 updateFadeOut；消息在 k=1+24+1 起忙
	var ref_out: Array = []
	var ref_msg := -1
	for r in frames:
		if int(r[0]) >= 2 and int(r[0]) <= 25:
			ref_out.append(float(r[2]))
		if ref_msg < 0 and int(r[6]) == 1:
			ref_msg = int(r[0])
	var got_out: Array = sx.trace.filter(func(t): return int(t[0]) <= 24).map(func(t): return float(t[1]))
	_check("screen_fx_fade_out_frames", _close(got_out.slice(0, 24), ref_out), [got_out.slice(0, 6), ref_out.slice(0, 6), got_out.size()])
	_check("screen_fx_message_after_24", ref_msg >= 0 and int(marks.msg) == ref_msg - 1, [marks.msg, ref_msg])
	# 淡入、闪烁：从各自开始那帧算起的逐帧序列
	var ref_in := _ref_series(frames, 3, 2)
	var ref_flash := _ref_series(frames, 4, 4)
	var got_in: Array = []
	var got_flash: Array = []
	var phase := 0   # trace 的 k 每次 start_* 归零：第 1 段淡出、第 2 段淡入、第 3 段闪烁
	for t in sx.trace:
		if int(t[0]) == 1:
			phase += 1
		if phase == 2 and got_in.size() < 24:
			got_in.append(float(t[1]))
		elif phase == 3:
			got_flash.append(float(t[2]))
	_check("screen_fx_fade_in_frames", _close(got_in, ref_in.slice(0, got_in.size())) and got_in.size() == 24, [got_in.slice(0, 4), ref_in.slice(0, 4), got_in.size()])
	_check("screen_fx_flash_frames", _close(got_flash, ref_flash.slice(0, got_flash.size())) and got_flash.size() == 30, [got_flash.slice(0, 4), ref_flash.slice(0, 4), got_flash.size()])
	sx.trace = null
	cw.show()
	cw.active = true


## 参照里指令下标 idx 那条执行之后（k 是它执行的那帧）每帧的第 col 列，取 1..30 帧
func _ref_series(frames: Array, idx: int, col: int) -> Array:
	var k0 := -1
	for r in frames:
		if int(r[1]) > idx and k0 < 0:
			k0 = int(r[0])
	var out: Array = []
	for r in frames:
		if k0 >= 0 and int(r[0]) > k0 and out.size() < 30:
			out.append(float(r[col]))
	return out


func _close(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if absf(float(a[i]) - float(b[i])) > 0.001:
			return false
	return true


## 从 start（物理帧号）起第 k 帧画完后截图
func _shot_at_physics(start: int, k: int, name: String) -> void:
	while Engine.get_physics_frames() - start < k:
		await get_tree().process_frame
	await _shot(name)
