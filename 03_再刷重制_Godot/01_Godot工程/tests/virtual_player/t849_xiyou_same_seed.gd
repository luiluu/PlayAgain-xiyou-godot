extends "res://tests/xiyou_t813_feitian_lag.gd"
## T849：西游档同种子对照。147 的 11 招、4 个被动和另外几名角色各放一次，逐段日志、随机流水、行动后读数全进指纹；
## 在本分支和 main 的 modes/xiyou 上各跑一遍，逐行比。-- --out=<文件>


func _run() -> void:
	var out := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	var f := FileAccess.open(out, FileAccess.WRITE)
	for pas in [false, true]:
		for sid in [10072, 10481, 10484, 10489, 10485, 10486, 10487, 10488]:
			var s := _state(true, true)
			var a: XActor = s.actor(ACTOR_ID)
			for v in range(1580, 1590):
				s.set_variable(v, 1)
			for k in [sid] + ([10546, 10482, 10547, 10548, 10082] if pas else []):
				a.learn_skill(k)
			a.refresh_passive()
			_line(f, "147.%d.%s" % [sid, pas], _act_once(s, 4, ACTOR_ID, sid, 3))
	for p in [[1, 311], [2, 502], [3, 506], [5, 169]]:
		var s := _state(true, false, {}, false)
		s.actor(int(p[0])).learn_skill(int(p[1]))
		_line(f, "%d.%d" % p, _act_once(s, 4, int(p[0]), int(p[1]), 2))
	f.close()
	get_tree().quit()


func _line(f: FileAccess, tag: String, r: Dictionary) -> void:
	r.erase("ms")
	f.store_line("%s hits=%d rows=%s after=%s sha=%s" % [tag, r.hits, str(r.rows).md5_text(), str(r.after).left(300), JSON.stringify([r.logs, r.random, r.after]).sha256_text()])
