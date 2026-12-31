extends Node
## 工具（不是专项）：T1027 专属法宝特效实机图：法宝详情、状态说明、护盾、复活。要真窗口：
##   godot --audio-driver Dummy --path 01_Godot工程 res://tests/t1027_shots.tscn -- --out=<目录>
const Kit := preload("res://tests/lib/tq_save_kit.gd")
const TEAM := [117, 164, 158, 13]
const WEAR := {117: 4556, 164: 125, 158: 119}

var out_dir := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	_run.call_deferred()


func _frames(n := 8) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("SHOT ", name)


func _wear(s: XState, a: XActor, base: int) -> int:
	var slot := a.equip_slots().find(int(XDB.rec("Armors", base).etypeId))
	if not (a.equips[slot] is Dictionary and int(a.equips[slot].get("base", 0)) == base):
		s.gain_gear("armor", base, 1)
		a.equips[slot] = s.gear.filter(func(g): return str(g.kind) == "armor" and int(g.base) == base).back()
		s.gear.erase(a.equips[slot])
		a.refresh_passive()
		a.param_mark_dirty()
	return slot


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	var kit := Kit.new("t1027_shots")
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	XTianqiSkills.reload_table()
	var s := XTianqi.start_new_game(3, "jianxian", [13])
	XTianqi.take_pending()
	for id in TEAM:
		XTianqi._joining = true
		s.add_actor(id)
		XTianqi._joining = false
		if not s.party.has(id):
			s.party.append(id)
		s.actor(id).change_level(80)
	s.map_id = 4
	XState._become_current(s)
	for id in WEAR:
		_wear(s, s.actor(id), WEAR[id])
	for sid in [10563, 10564]:
		s.actor(164).learn_skill(sid)
	for id in TEAM:
		s.actor(id).recover_all()

	var equip := XEquipScene.new()
	add_child(equip)
	await _frames()
	equip.actor_index = s.party.find(164)
	equip._slot = _wear(s, s.actor(164), 125)
	equip._mode = "slot"
	equip._refresh()
	await _frames(20)
	await _shot("1_法宝详情_超级赛亚人")
	equip.queue_free()
	await _frames()

	var sc := XBattleScene.new()
	sc.setup(8, true, false, XDB.map(5))
	add_child(sc)
	for i in 1800:
		if sc.inputting or sc.logic.is_over():
			break
		await get_tree().physics_frame
	var lg := sc.logic
	lg.actors = TEAM.map(func(id): return s.actor(id)) if lg.actors.size() < TEAM.size() else lg.actors
	print("ACTORS ", lg.actors.map(func(a): return a.actor_id))
	for a in lg.actors:
		a.hp = a.mhp
	s.actor(117).mp = s.actor(117).mmp
	await sc._play(lg.act(s.actor(117), XDB.rec("Skills", 6257), null))
	await _frames(20)
	await _shot("3_护盾_蔷薇之光")
	lg.act(s.actor(158), XDB.rec("Skills", 10750), lg.enemies[0])
	var p := XPartyStatusPanel.open(sc.ui, lg.actors, s.actor(158))
	await _frames(20)
	p._search.text = "电磁障"
	p._search.text_changed.emit(p._search.text)
	await _frames(20)
	await _shot("2_状态说明_电磁障")
	p.close()
	await _frames()
	for a in lg.actors:
		a.shield = 0.0
	var e: XEnemy = lg.enemies[0]
	e.add_param(2, 1e9)
	var logs := lg.act(e, XDB.rec("Skills", 1), s.actor(164))
	e.add_param(2, -1e9)
	print("REVIVE ", s.actor(164).hp, "/", s.actor(164).mhp, " ", s.actor(164).state_ids, " ", logs.filter(func(l): return l is Dictionary and l.has("text")).map(func(l): return l.text))
	sc._play(logs)
	for i in 14:
		await _frames(15)
		await _shot("4_复活_%02d" % i)
	kit.teardown()
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
