extends "res://tests/virtual_player/t977_roster_bench.gd"
## 【cc·T978 返修 1】满配（词条连击＋真形道法连击、75 级 31 层装备、99 级法宝）普攻回多少 TP、每个伤害招实际耗多少 TP、打一次多少伤害。
## 给全员重量用：普攻回 20 点时，主力招耗 20～30 点的人差一点放不出来。跑法同 t977_roster_bench，--from= --to= 分段


func _ready_for(a: XActor, foe: XEnemy) -> void:
	a.state_ids.clear()
	a.cooldowns.clear()
	a.refresh_passive()
	a.param_mark_dirty()
	a.read_touch()
	a.hp = a.mhp
	a.mp = a.mmp
	K._pin_def(foe)
	foe.hp = foe.mhp


func _run() -> void:
	var span := [1, 182]
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--from="):
			span[0] = int(x.substr(7))
		if x.begins_with("--to="):
			span[1] = int(x.substr(5))
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true}
	XTianqiFukong.test_free_route = true
	XTianqiJinran.ENABLED = false
	for id in range(span[0], span[1] + 1):
		if XTianqiSkills.data().skills.values().any(func(r): return r is Dictionary and int(r.get("actor", 0)) == id):
			_one_actor(id)
	print("T978_DONE")
	get_tree().quit()


func _one_actor(id: int) -> void:
	var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao")[30]
	for r in gear[id]:
		r.slot = int(r.slot)
	var s: XState = CT.build_state([id], gear, 31, 75, 99, 20261210, 75.0, false, "zhengdao")
	s.flags.tianqi["line"] = "war"
	var a: XActor = s.actor(id)
	a.keep_unequippable = true
	if a.equips[0] is Dictionary:
		var affixes: Array = a.equips[0].get("tianqi_affixes", [{}]).duplicate(true)
		if affixes.is_empty():
			affixes = [{}]
		affixes[0] = {"key": "combo", "tier": 4, "grade": "perfect", "extra": {}}
		XTianqiAffixRoll.set_affixes(a.equips[0], affixes)
	var zq := XZhenqi.data(a)
	zq.daofa = {"lianji": 1}
	zq.daofaStages = {"lianji": 3}
	zq["brand_realm"] = 4
	zq["brand"] = XTianqiBrand.node_of(4)
	zq.erase(XTianqiBrandRealm.KEY)
	XZhenqi.learn_key(a, "daofa:lianji")
	seed(9770)
	var lg := XBattleLogic.new()
	lg.setup(CT.dummy_troop(1), s, XBattleRandom.create(XRandomStream.hex64(9770)))
	var foe: XEnemy = lg.alive(lg.enemies)[0]
	_pin(foe)
	for e in lg.enemies:
		if not is_same(e, foe):
			e.hp = 0.0
			e.add_state(1)
	lg.start_turn()
	_ready_for(a, foe)
	a.tp = 0.0
	lg.act(a, a.attack_skill(), foe)
	var gain := a.tp
	var rows := []
	for sk0 in a.skills():
		var sk: Dictionary = sk0 if sk0 is Dictionary else XDB.rec("Skills", int(sk0))
		if sk.is_empty() or a.is_attack(sk) or not int(sk.get("damage", {}).get("type", 0)) in [1, 5] or int(sk.get("scope", 0)) >= 7 or int(sk.get("scope", 0)) == 0:
			continue
		_ready_for(a, foe)
		a.tp = 100.0
		var cost := int(lg.skill_cost(a, sk).get("tp", 0))
		var tier := XTianqiSkillCategory.tier_of(a, int(sk.id))
		if not lg.can_use(a, sk):
			rows.append([int(sk.id), sk.name, tier, cost, -1])
			continue
		var before := foe.hp
		lg.act(a, sk, foe)
		rows.append([int(sk.id), sk.name, tier, cost, roundi(before - foe.hp)])
	print("BAND|%s" % JSON.stringify({"id": id, "name": XTextFix.actor_name(id, str(XDB.rec("Actors", id).name)), "gain": gain, "speed": XTianqiAttackLine.speed(a, a.attack_skill()), "rows": rows}))
