extends "res://tests/virtual_player/t849_xiyou_same_seed.gd"
## 启封合批用：西游档全员同种子对照。每个能建档的角色满级学完自己的招，放普攻、最多 6 招伤害招、一次敌人还手，
## 逐段日志、随机流水、行动后读数全进指纹。在批次和 main 上各跑一遍，逐行比，应逐字节相同。-- --out=<文件>

const PER_ACTOR := 6


func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var f := FileAccess.open(out, FileAccess.WRITE)
	var n := 0
	for rec in XDB.table("Actors"):
		if not (rec is Dictionary) or str(rec.get("name", "")) == "" or int(rec.get("classId", 0)) <= 0:
			continue
		var id := int(rec.id)
		var s := _state(true, false, {}, false)
		if not s.party.has(id):
			s.add_actor(id)
		var a: XActor = s.actor(id)
		if a == null:
			continue
		a.change_level(99)
		a.refresh_passive()
		if not s.battle_slots.has(id):
			s.set_battle_slot(0, id)
		if XTianqi.active(s):
			print("ERR 不是西游档")
		var ids := [a.attack_skill_id()]
		for sid in a.skill_ids:
			var sk := XDB.rec("Skills", int(sid))
			if ids.size() <= PER_ACTOR and not ids.has(int(sid)) and int(sk.get("damage", {}).get("type", 0)) in [1, 5] and int(sk.get("occasion", 3)) in [0, 1] and int(sk.get("scope", 0)) in [1, 2, 3, 4, 5, 6]:
				ids.append(int(sid))
		for sid in ids:
			_line(f, "%d.%d" % [id, sid], _act_once(s, 4, id, int(sid), 3))
		for b in s.battle_members():
			b.recover_all()
		var lg := _logic(4, s)
		var logs: Array = lg.act(lg.enemies[0], XDB.rec("Skills", 1), a)
		_line(f, "%d.挨打" % id, {"hits": 0, "rows": [], "logs": _ser(logs), "random": lg.random.snapshot(), "after": lg.actors.map(func(b): return [b.hp, b.mp, b.tp, b.state_ids.duplicate(), b.shield])})
		n += 1
	f.close()
	print("ALL_WEST_DONE actors=", n)
	get_tree().quit()
