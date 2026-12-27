extends RefCounted
## 测试夹具：金角银角（敌群 462）刚打到第二只，第二只带 T821 倒计时胶囊，可再开八行技能列表。专项和截图台子共用
const NAMES := ["破空剑诀", "流云连斩", "凝霜护体", "焚天一击", "灵风步", "星陨落", "回春诀", "绝影闪"]
const TEAM := [163, 122, 131, 100]


## 返回 [战斗场景, 状态栏]。倒计时：给第二只配一条第 6 回合的秒杀，推到第 5 回合
static func open(host: Node) -> Array:
	var s := XTianqi.start_new_game(3, "jianxian", TEAM)
	XTianqi.take_pending()
	for id in TEAM:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		s.actor(id).change_level(99)
		s.actor(id).param_refresh()
		s.actor(id).recover_all()
	s.map_id = 4
	XState._become_current(s)
	var sc := XBattleScene.new()
	sc.setup(462, true, false, XDB.map(5))
	host.add_child(sc)
	for _i in 1800:
		for m in sc.logic.actors:
			if m.is_alive():
				m.hp = m.mhp
		if sc.inputting or sc.logic.is_over():
			break
		await host.get_tree().physics_frame
	var second: XEnemy = sc.logic.enemies[1]
	XTianqiBossEnrage.CONFIG_OVERRIDE = {"983": {"enemy_ids": [second.enemy_id], "name": "魔星降世", "trigger_turn": 6, "warn_turn": 5,
		"lead_turns": 1, "once_per_battle": true, "mode": "live_warning", "warning_text": "测试警告"}}
	XTianqiBossEnrage.TROOP_PAGES_OVERRIDE = []
	for id in [26, 48, 70, 89]:
		sc.logic._state_add(second, id)
	sc.logic.turn = 5
	XTianqiBossEnrage.start_turn(sc.logic)
	for _i in 30:  # 血弧淡入
		await host.get_tree().process_frame
	var bp := sc.boss_panel as XSkinBossStatus
	bp._last_hit = second
	bp.battler = bp.locate()
	bp.refresh(true)
	bp._layout()
	return [sc, bp]


static func open_list(host: Node, sc: XBattleScene) -> XSkinBattleSkillList:
	if sc.cmd_win != null and is_instance_valid(sc.cmd_win):
		sc.cmd_win.visible = false
		sc.cmd_win.active = false
	var rows := []
	for i in 8:
		rows.append({"text": NAMES[i], "icon": 76 + i, "enabled": true, "reason": "", "skin_costs": [{"text": "MP %d" % (10 + i * 5), "color": XUiSkin.MP, "icon": 0}],
			"target": "敌方单体", "left": "", "desc": "测试说明"})
	var w := XSkinBattleSkillList.create_list(sc.ui, rows, "技能", "MP 50,000　TP 0")
	sc.list_win = w
	sc._place_near_actor(w, sc.logic.actors[0], Vector2(16, 16))
	for _i in 18:
		await host.get_tree().process_frame
	return w


static func close(sc: XBattleScene) -> void:
	XTianqiBossEnrage.CONFIG_OVERRIDE = {}
	XTianqiBossEnrage.TROOP_PAGES_OVERRIDE = null
	sc.queue_free()
