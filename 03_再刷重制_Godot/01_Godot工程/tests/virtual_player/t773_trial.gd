extends Node
## 【cc·T773】破印兵器样板试玩（给 Kyo）：开一份临时的启封档，三个人各穿一把破印阶，直接进大厅；左上角按钮开打、升阶。
## 打开：双击 07_开发环境/试玩破印兵器.command。存档、设置都写在 user://t773_trial，不碰真实存档（关掉重开就是全新一份）。
## --shot=<png>：进地图后开一场灰印、截两张图就退出（自检用）。
const B := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")
const TestEnv := preload("res://tests/xiyou_test_env.gd")
const MAP_SCENE := "res://modes/xiyou/map/map_scene.tscn"
const PARTY := [150, 148, 163]  # 桐人（斩风）、黑崎一护（钝锋）、拳一（赤铜指虎）
const KEYS := ["zhanfeng", "dunfeng", "zhihu"]
const CT := preload("res://tests/virtual_player/c_tier.gd")
var _box: VBoxContainer
var shot := ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			shot = a.substr(7)
	if has_meta("runner"):
		_run.call_deferred()
		return
	var r := Node.new()
	r.set_script(get_script())
	r.set_meta("runner", true)
	get_tree().root.add_child.call_deferred(r)


func _run() -> void:
	GameApp.enter_mode("xiyou")
	await get_tree().process_frame
	TestEnv.isolate("t773_trial")
	XGuide.MILESTONE_ENABLED = false
	XState.current = _state()
	get_tree().change_scene_to_file(MAP_SCENE)
	await _idle()
	_panel()
	if shot != "":
		await _selfcheck()


func _state() -> XState:
	var lineup := PARTY.duplicate()
	for id in XTier.ids(XTier.WEAK):
		if lineup.size() < 5 and not XImportedBalance.is_disabled_actor(id) and not XActorModules.IDS.has(id):
			lineup.append(id)
	var s := XTianqi.start_new_game(3, "zhengdao", lineup)
	XTianqi.take_pending()
	XState.current = s
	for id in lineup:
		XTianqi._joining = true
		s.add_actor(int(id))
		XTianqi._joining = false
	s.flags.tianqi["line"] = "war"
	s.map_id = 4
	s.x = 14
	s.y = 23
	s.actor_max_level = 75
	for id in lineup:
		s.actor(id).change_level_mv(75)
	for i in KEYS.size():
		var a := s.actor(PARTY[i])
		var w := B.make(KEYS[i], "seal", s)
		s.register_gear(w)
		a.equips[0] = w
		a.param_mark_dirty()
		a.refresh_passive()
		for st in ["seal", "trial"]:
			var t := B.make(KEYS[i], st, s)
			s.register_gear(t)
			s.gear.append(t)
	for m in B.upgrade_price().items:
		s.items[int(m.id)] = int(m.count) * 5
	for a in s.members():
		a.recover_all()
	return s


func _idle() -> void:
	for i in 1800:
		await get_tree().process_frame
		var sc = get_tree().current_scene
		if sc is XMapScene and sc.player != null and not sc.busy:
			return


func _panel() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var box := VBoxContainer.new()
	box.position = Vector2(8, 170)
	layer.add_child(box)
	for row in [["打一场（无规则）", _fight.bind("")], ["打一场（灰印：没有暴击）", _fight.bind("hui")], ["打一场（默印：双数回合沉默）", _fight.bind("mo")], ["背包里的试锋胚全部升阶", _upgrade]]:
		var b := Button.new()
		b.text = row[0]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(row[1])
		box.add_child(b)
	_box = box


## 打的时候收起按钮；木桩血抬高，让一场打得到十来个回合（可以逃跑）
func _process(_d: float) -> void:
	if _box == null:
		return
	var sc = get_tree().current_scene
	var fighting: bool = sc is XMapScene and sc._battle_active
	_box.visible = sc is XMapScene and not fighting
	if not fighting:
		return
	for b in get_tree().root.find_children("*", "", true, false).filter(func(n): return n is XBattleScene and n.logic != null and not n.has_meta("t773")):
		b.set_meta("t773", true)
		for e in b.logic.enemies:
			e.add_param(0, 2000000.0)
			e.param_mark_dirty()
			e.recover_all()


func _fight(rule: String) -> void:
	var sc = get_tree().current_scene
	if not (sc is XMapScene) or sc.busy or sc._battle_active:
		return
	for a in XState.current.members():
		a.recover_all()
	if rule != "":
		XTianqiQiyinRule.prepare(rule)
	await sc.start_battle(CT.dummy_troop(1), true, true)
	for a in XState.current.members():
		a.recover_all()


func _upgrade() -> void:
	var s := XState.current
	var out := []
	for g in s.gear.duplicate():
		if B.stage_of(g) == "trial":
			var r := B.upgrade(s, g)
			out.append("%s：%s" % [g.name, str(r.error) if r.has("error") else "升到破印阶，补 %s" % "、".join(r.ok.map(func(x): return str(preload("res://modes/xiyou/core/tianqi_affix_table.gd").affix(str(x.key)).get("name", x.key))))])
	var sc = get_tree().current_scene
	if sc is XMapScene:
		sc.toast("没有试锋胚了" if out.is_empty() else "；".join(out))


func _selfcheck() -> void:
	for i in 60:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(shot + "_map.png")
	var t := XState.current.gear.filter(func(g): return B.stage_of(g) == "trial").size()
	_upgrade()
	print("T773_TRIAL map=%d trial_before=%d trial_after=%d worn=%s" % [get_tree().current_scene.map_id, t, XState.current.gear.filter(func(g): return B.stage_of(g) == "trial").size(),
		str(PARTY.map(func(id): return [XState.current.actor(id).equips[0].name, XState.current.actor(id).level, XState.current.actor(id).atk]))])
	XBattleScene.force_auto = true
	_fight("hui")
	for i in 420:
		await get_tree().process_frame
	var sc = get_tree().current_scene
	print("T773_TRIAL battle=%s" % str(sc is XMapScene and sc._battle_active))
	get_viewport().get_texture().get_image().save_png(shot + "_battle.png")
	get_tree().quit()
