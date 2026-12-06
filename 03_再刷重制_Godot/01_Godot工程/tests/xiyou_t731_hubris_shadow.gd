extends Node
## T731（D318）：西游档狂妄扬名被公式预估的影子清掉——西游档开关 SHADOW_KEEP_XIYOU。
## 1. 西游档放招预估（run_item execute=false 克隆出手者）后真身扬名保留；
## 2. SHADOW_KEEP_XIYOU 关时回原行为（被清）；天启篇开关 SHADOW_KEEP 不影响西游档、反之亦然。

var results := []


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})
	if not ok:
		print("FAIL ", name, " ", JSON.stringify(detail).left(900))


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	XMessageBox.auto = true
	var s := XState.new_game_blank()
	s.actor_max_level = 99
	for id in [1, 8]:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.party = [1, 8]
	s.battle_slots = [1, 8]
	s.map_id = 4
	XState._become_current(s)
	var a := s.actor(1)
	var xiyou := not XTianqi.active(s)

	var hub := XGear.template("armor", XHubris.ARMOR).duplicate(true)
	hub[XHubris.FAME] = 0
	var slot := a.equip_slots().find(XTianqiGear.ARTIFACT)
	a.equips[slot] = hub
	a.refresh_passive()
	a.param_mark_dirty()

	var lg := XBattleLogic.new()
	lg.setup(2, s)
	var enemy: XEnemy = lg.enemies[0]
	lg.turn = 1
	XHeartsteel.start_battle(lg)
	XHubris.start_battle(lg)
	XHubris._award(lg, a, hub, 5)
	var sk := XDB.rec("Skills", 3)
	var before := XHubris.active_bonus(a) > 0.0

	XFormulaExecution.run_item(sk, a, enemy, lg.vars(), s.switches, false)
	var kept := XHubris.active_bonus(a) > 0.0
	_check("t731_xiyou_fame_survives_preview", xiyou and before and kept, [xiyou, before, kept])

	# 天启篇开关关掉不影响西游档
	XHubris.SHADOW_KEEP = false
	XFormulaExecution.run_item(sk, a, enemy, lg.vars(), s.switches, false)
	var kept_tq_off := XHubris.active_bonus(a) > 0.0
	XHubris.SHADOW_KEEP = true
	_check("t731_tianqi_switch_does_not_touch_xiyou", kept_tq_off, kept_tq_off)

	# 西游档开关关：回原行为，被清
	XHubris.SHADOW_KEEP_XIYOU = false
	XFormulaExecution.run_item(sk, a, enemy, lg.vars(), s.switches, false)
	var erased := XHubris.active_bonus(a) == 0.0
	XHubris.SHADOW_KEEP_XIYOU = true
	_check("t731_xiyou_switch_off_restores_old_erase", erased, erased)

	XHubris.end_battle(lg, 1)
	XHeartsteel.end_battle(1)
	XState.current = null
	var passed := results.filter(func(r): return r.passed).size()
	print("TEST_RESULT=" + JSON.stringify({"name": "xiyou_t731_hubris_shadow", "passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
