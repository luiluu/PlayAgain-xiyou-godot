extends "res://tests/virtual_player/t939_solo_bench.gd"
## T939：不打架，只估伤。每名开放角色照九死档 B 模板配装（75 级），身上每一招伤害技、普攻各估一下改前改后；
## 带 A／B／C 标签的普攻不管学没学都算（BASICS），看少多少。-- [--part=k-n] [--mode=allon] --out=<json>

## [招, 角色]：原表带标签、启封里算普攻的
const BASICS := [[3930, 1], [3931, 1], [4769, 6], [4771, 6], [4782, 6], [3521, 6], [2864, 13], [4928, 40], [3222, 40], [3702, 43], [10710, 54], [10718, 69], [2774, 0], [2399, 0], [10720, 0], [7317, 85], [5848, 0], [5928, 0], [7451, 90]]

## 装备、秘籍换上的普攻（skill_groups.attack_shared 里带标签的）：[招, 换上它的武器]；戴上那把武器估。0＝没有直接换上它的武器：
## 3652、3653 是红牌变出来的，2802、2806 是霸王丸一系变出来的，6181 靠心法 6183，这几个直接拿招估
const GEAR_BASICS := [[3573, 1552], [3649, 1612], [3651, 1614], [3652, 1614], [3653, 1614], [3889, 1671], [4708, 1830], [4722, 1861],
	[995, 1105], [3547, 1536], [3548, 1538], [3575, 1564], [647, 954], [1003, 1107], [1007, 1106], [1871, 1361], [2802, 0], [2806, 0], [2815, 1502], [2816, 1503],
	[3188, 1514], [3189, 1515], [3190, 1516], [3191, 1517], [3888, 1668], [4369, 1717], [4441, 1740], [4444, 1757], [5420, 1760], [6015, 1255], [6016, 1253],
	[6017, 1252], [6018, 1254], [6181, 0]]
const GEAR_WHO := 1


## --gear-basics：1 号角色照九死档 B 模板配装，武器换成对应那把，估它换上的普攻改前改后
func _gear_basics() -> void:
	var rows := []
	var s: XState = _build_state("B", "jiusi", {"field": [GEAR_WHO] + MATES.map(func(m): return m if m != GEAR_WHO else 12), "roles": ROLES, "helper": 71}, bench_floor, 75, "war", 20261226).state
	XState._become_current(s)
	var a: XActor = s.actor(GEAR_WHO)
	var own = a.equips[0]
	for g in GEAR_BASICS:
		a.keep_unequippable = true
		a.equips[0] = XGear.create("weapon", g[1], s) if g[1] > 0 else own
		a.param_mark_dirty()
		a.refresh_passive()
		a.read_touch()
		if g[0] == 6181:
			a.learn_skill(6183)
		var lg := XBattleLogic.new()
		lg.setup(int(XGuardianRework.TROOPS[bench_floor]), s, XBattleRandom.create("0000000000000939"))
		var t: XEnemy = lg.enemies.filter(func(e): return not e.hidden)[0]
		var r := XDB.rec("Skills", g[0])
		var v := []
		for sw in [false, true]:
			XTianqiTierDvup.ENABLED = sw
			v.append(XDamage.preview_hit(r, a, t, {"critical": false, "tianqi_logic": lg}))
		rows.append({"skill": g[0], "weapon": g[1], "wname": str(XDB.rec("Weapons", g[1]).get("name", "")) if g[1] > 0 else "", "name": str(r.name).strip_edges(), "label": _label(g[0]), "is_attack": a.attack_skill_id() == g[0], "tier": XTianqiTierDvup.tier_of(a, g[0]), "old": v[0], "new": v[1], "dvup": a.passive_cache().get("skillTypeDvup", {})})
		lg.end_battle(1)
	var fh := FileAccess.open(out_path, FileAccess.WRITE)
	fh.store_string(JSON.stringify(rows, " "))
	fh.close()
	print("T939_GEAR_BASICS_DONE ", rows.size())
	get_tree().quit.call_deferred(0)


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t939_ratio_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	var part := [0, 1]
	for a in OS.get_cmdline_user_args():
		if a == "--mode=allon":
			all_on()
		elif a.begins_with("--part="):
			part = Array(a.substr(7).split("-")).map(func(x): return int(x))
	XTianqiSkills.data()
	if OS.get_cmdline_user_args().has("--gear-basics"):
		_gear_basics()
		return
	var rows := []
	XState._become_current(_build_state("B", "jiusi", {"field": [1, 13, 127, 96], "roles": ROLES, "helper": 71}, bench_floor, 75, "war", 1).state)
	var ids := bench_actors if not bench_actors.is_empty() else roster()
	for i in ids.size():
		if i % int(part[1]) != int(part[0]):
			continue
		var aid: int = ids[i]
		var built := _build_state("B", "jiusi", {"field": [aid] + MATES.map(func(m): return m if m != aid else 12), "roles": ROLES, "helper": 71}, bench_floor, 75, "war", 20261226)
		var s: XState = built.state
		XState._become_current(s)
		var a: XActor = s.actor(aid)
		var lg := XBattleLogic.new()
		lg.setup(int(XGuardianRework.TROOPS[bench_floor]), s, XBattleRandom.create("0000000000000939"))
		var t: XEnemy = lg.enemies.filter(func(e): return not e.hidden)[0]
		var want := {a.attack_skill_id(): true}
		for sk in a.skills():
			want[int(sk.id if sk is Dictionary else sk)] = true
		for b in BASICS:
			var known: bool = XTianqiSkillLevel.root(a, b[0]) == XTianqiSkillLevel.ATTACK
			if b[1] == aid or known:
				want[int(b[0])] = true
		for sid in want:
			var r := XDB.rec("Skills", sid)
			if not int(r.get("damage", {}).get("type", 0)) in [1, 5]:
				continue
			var v := []
			for sw in [false, true]:
				XTianqiTierDvup.ENABLED = sw
				v.append(XDamage.preview_hit(r, a, t, {"critical": false, "tianqi_logic": lg}))
			XTianqiTierDvup.ENABLED = true
			rows.append({"actor": aid, "who": str(XDB.rec("Actors", aid).name), "skill": sid, "name": str(r.name), "tier": XTianqiTierDvup.tier_of(a, sid), "label": _label(sid), "old": v[0], "new": v[1], "dvup": a.passive_cache().get("skillTypeDvup", {})})
		lg.end_battle(1)
	if out_path != "":
		var fh := FileAccess.open(out_path, FileAccess.WRITE)
		fh.store_string(JSON.stringify(rows, " "))
		fh.close()
	print("T939_RATIO_DONE ", rows.size())
	get_tree().quit.call_deferred(0)
