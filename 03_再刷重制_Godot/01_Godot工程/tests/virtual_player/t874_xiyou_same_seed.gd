extends "res://tests/virtual_player/t863_xiyou_same_seed.gd"
## T874：西游档同种子对照，T863 那 44 组后面加八把替换普攻武器（蛇发女妖之弓、霸王丸一系、最后的牌、优雅提琴、修补能量锤）各打 6 次普攻。
## 在本分支和底上各跑一遍，逐行比。-- --out=<文件>


func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var f := FileAccess.open(out + ".gear", FileAccess.WRITE)
	for wid in [1123, 1887, 1505, 1504, 1508, 1614, 1748, 1390]:
		for n in 6:
			var s := _state(true, false, {}, false)
			if not s.party.has(162):
				s.add_actor(162)
			var a: XActor = s.actor(162)
			if not s.battle_slots.has(162):
				s.set_battle_slot(0, 162)
			a.keep_unequippable = true
			a.equips[0] = XGear.template("weapon", wid)  # 模板件，不掷属性
			for k in n:
				a.add_param(2, 7.0)  # 每次属性不同，换一组掷数
			a.param_mark_dirty()
			a.refresh_passive()
			_line(f, "w%d.%d" % [wid, n], _act_once(s, 4 + n, 162, a.attack_skill_id(), 3))
	f.close()
	super()
