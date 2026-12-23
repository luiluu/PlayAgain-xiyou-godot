extends "res://tests/virtual_player/t849_xiyou_same_seed.gd"
## T863：西游档同种子对照。普攻（带原版道法连击、破甲）、甚尔四把咒具、小猫剑招、渡鸦冥羽、马宝国真*爷拳和几条普通技能，逐段日志、随机流水、行动后读数全进指纹；
## 在本分支和 main 上各跑一遍，逐行比。-- --out=<文件>


func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var f := FileAccess.open(out, FileAccess.WRITE)
	for dao in [[], ["lianji", "pojia"]]:
		for p in [[1, 0], [2, 0], [4, 0], [60, 0], [60, 3896], [106, 0], [162, 0], [45, 0], [XToji.ACTOR, 0], [XToji.ACTOR, 10217], [XToji.ACTOR, 10218], [XToji.ACTOR, 10219],
				[XCat.ACTOR, 0], [XCat.ACTOR, 10437], [XRaven.ACTOR, 0], [XRaven.ACTOR, XRaven.FEATHER], [XYunshang.ACTOR, 0], [172, 0], [1, 311], [2, 502], [3, 506], [5, 169]]:
			var s := _state(true, false, {}, false)
			var id := int(p[0])
			if not s.party.has(id):
				s.add_actor(id)
			var a: XActor = s.actor(id)
			if not s.battle_slots.has(id):
				s.set_battle_slot(0, id)
			for k in dao:
				XZhenqi.data(a).daofa[k] = 1
				XZhenqi.learn_key(a, "daofa:" + k)
			var sid := int(p[1]) if int(p[1]) > 0 else a.attack_skill_id()
			if int(p[1]) > 0:
				a.learn_skill(sid)
			a.refresh_passive()
			var r := _act_once(s, 4, id, sid, 3)
			_line(f, "%d.%d.%s" % [id, sid, "/".join(dao)], r)
	f.close()
	print("T863_WEST_DONE")
	get_tree().quit()
