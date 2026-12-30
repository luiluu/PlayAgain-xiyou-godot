extends "res://tests/tools/t888_shots.gd"
## 工具（不是专项）：T979 行动速度、攻击速度、回响改名后的样张。要真窗口且静音，参数同 t888_shots。
const B := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")


## 1 号位：止戈＋连击以外的道法连击（攻击速度 200%＋半套）、战技回响和魔法回响词条
static func arm(s: XState, a: XActor) -> void:
	seed(863)
	var it := B.make("zhihu", "seal", s)
	s.register_gear(it)
	XTianqiAffixRoll.set_affixes(it, [{"key": "combo", "tier": 4, "grade": "perfect", "extra": {}},
		{"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "zhan"}}, {"key": "recast", "tier": 4, "grade": "perfect", "extra": {"variant": "mo"}}])
	a.keep_unequippable = true
	a.equips[0] = it
	a.equips[1] = null
	var d := XZhenqi.data(a)
	d["brand_realm"] = 3
	d["brand"] = XTianqiBrand.node_of(3)
	d["brand_carved"] = 1
	d.daofa = {"lianji": 1}
	d.daofaStages = {"lianji": 1}
	XZhenqi.learn_key(a, "daofa:lianji")
	XZhenqi.refresh_rewards(a)
	a.param_mark_dirty()
	a.refresh_passive()
	a.read_touch()


func _one(name: String, open: Callable) -> void:
	if not only.is_empty() and not only.has(name):
		return
	var n: Node = await open.call()
	await _save(name)
	n.queue_free()
	await _frames(3)


func _fight() -> XBattleScene:
	var b := XBattleScene.new()
	b.setup(2, true, false, {})
	add_child(b)
	for i in 600:
		if b.inputting:
			break
		await get_tree().physics_frame
	return b


func _weapon(s: XState) -> Node:
	var page: XEquipScene = await _equip(s, 0, 0)
	page._mode = "slot"
	page._refresh()
	return page


func _detail(s: XState, ids: Array) -> Node:
	var b := await _fight()
	var me: XActor = s.members()[0]
	me.state_ids.clear()
	for id in ids:
		me.add_state(id)
	b._open_status(me)
	return b


func _attack_button() -> Node:
	var b := await _fight()
	await _frames(10)
	return b


func _log(a: XActor) -> Node:
	var b := await _fight()
	b._log_action(_rich[0], a, "战技回响")
	b._log_add("行动者敏捷提高了！")
	await _frames(4)
	return b


func _run() -> void:
	if out_dir == "" or DisplayServer.get_name() == "headless":
		print("SKIP 工具场景，没给参数")
		print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
		get_tree().quit.call_deferred(0)
		return
	TestEnv.isolate("t979_shots")
	XSplashScreen.shown = true
	XUpdateClient.ENABLED = false
	XUiSkin.FORCE = true
	XUiSkin.motion_override = XUiSkin.Motion.OFF
	var s := state()
	var a: XActor = s.members()[0]
	dress(s, a)
	arm(s, a)
	for m in s.members():
		if m != a:
			arm(s, m)
		m.hp = m.mhp * 0.8
		m.mp = m.mmp * 0.7
		var sk := {}
		for x in m.skills():
			if XTianqiEcho.kind_of(x) != "" and not m.is_attack(x):
				sk = x
		_rich.append(sk)
	print("SPEED ", XTianqiAttackLine.speed_text(a), " ", XTianqiAttackLine.card_rows(a, a.attack_skill()), XTianqiAttackLine.card_rows(a, _rich[0]))
	for v in views:
		tag = v
		XUiSkin.touch_override = VIEWS[v][2]
		await _win(VIEWS[v][0], VIEWS[v][1])
		await _one("1面板", _status.bind(s, 0))
		await _one("1面板附加", _status.bind(s, 1))
		await _one("3武器卡", _weapon.bind(s))
		await _one("4技能", _skill.bind(s, 0))
		await _one("2战中详情甲", _detail.bind(s, [22, 41]))
		await _one("2战中详情乙", _detail.bind(s, [2050]))
		await _one("5普攻", _attack_button)
		await _one("6记录", _log.bind(a))
	print("TEST_RESULT=" + JSON.stringify({"passed": 1, "total": 1}))
	get_tree().quit.call_deferred(0)
