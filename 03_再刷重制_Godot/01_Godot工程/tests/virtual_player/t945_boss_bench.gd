extends "res://tests/virtual_player/t867_boss_bench.gd"
## 【cc·T945】启封首领判定统一前后量数：九死、炼狱 × 20／26／28／30／36 层守层者 × 三支队。只量数，不进整套，不改数值。
##   --arm=old|new  --diff=jiusi|lianyu  --seeds=1-4  --floors=20,26,28,30,36  --teams=0,1,2  --out=<jsonl>（已有的跳过）
## old＝三个开关全关（首领各条规则回到各自原来的判定、瘟疫线不补夹血、饮血不进 20% 顶）。
## 种子 5 起只打 26、36 层：20／28／30 层的守层者前后判定一样，四个种子只为证明不变。36 层的线按种子轮（同 T867）。
## 三支队是本单自己配的：输出队＝T867「炼狱 3」；控制减益队挑专属减益和控制多的；反弹护盾队四个人里三个带反弹。
## 返修前反弹护盾队的助力写的是 107 钟离，九死、炼狱助力位不许放超强者，开战就被清掉，交付单里那批数等于没有助力；现在换成 131。

const T945_TEAMS := [
	{"name": "输出", "field": [163, 122, 131, 100], "roles": ["输出", "输出", "坦克", "辅助"], "helper": 106},
	{"name": "控制减益", "field": [91, 25, 5, 100], "roles": ["输出", "输出", "输出", "辅助"], "helper": 131},
	{"name": "反弹护盾", "field": [60, 128, 123, 100], "roles": ["坦克", "输出", "输出", "辅助"], "helper": 131},
]


class Back extends Bench:
	var back := 0.0  # 敌人自己出手时掉的血：反弹、反击（反弹直接改 hp，不走上面的记账）

	func act(u: XBattler, skill, target) -> Array:
		var before := float(u.hp)
		var logs: Array = super(u, skill, target)
		if u is XEnemy:
			back += maxf(0.0, before - maxf(0.0, float(u.hp)))
		return logs


func _run() -> void:
	var arm := "new"
	var diff := "lianyu"
	var fl_arg := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--arm="):
			arm = a.substr(6)
		elif a.begins_with("--diff="):
			diff = a.substr(7)
		elif a.begins_with("--floors="):
			fl_arg = true
	if not fl_arg:
		floors = [20, 26, 28, 30, 36]
	preload("res://tests/xiyou_test_env.gd").isolate("t945_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t945_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	XTianqiCombat.BOSS_UNIFIED = arm == "new"
	XTianqiPlagueAlien.CLAMP_RESOURCES = arm == "new"
	XTianqiAffixBattle.WEAPON_STEAL_CAP = arm == "new"
	_load_done()
	for ti in (teams_arg if not teams_arg.is_empty() else range(T945_TEAMS.size())):
		for fl in floors:
			for sd in seeds:
				if sd > 4 and not fl in [26, 36]:
					continue
				var key := "%s|%s|t%d|%d|%d" % [arm, diff, ti, fl, sd]
				if done.has(key):
					continue
				var t0 := Time.get_ticks_msec()
				_reset_crown_file(crown)
				var ln: String = lines[(int(sd) - 1) % 4]
				var bs := 20261226 + int(fl) * 1000 + int(sd)
				var s: XState = _build_state("B" if diff == "jiusi" else "C", diff, T945_TEAMS[ti].duplicate(true), int(fl), floor_level_cap(int(fl)), ln, bs).state
				var L := Back.new()
				var r := _fight_d271_floor(s, int(fl), ln, bs, L)
				L.mark()
				var row := {"key": key, "arm": arm, "diff": diff, "team": ti, "floor": fl, "seed": sd, "line": ln, "won": r.won, "lost": r.get("lost", false),
					"turns": r.turns, "aborted": r.get("aborted", ""), "err": r.get("error", ""), "hp0": r.get("enemy_hp0", 0), "left": r.get("enemy_hp_left_pct", 0),
					"deaths": r.deaths, "dmg": L.dmg, "back": roundi(L.back), "ms": Time.get_ticks_msec() - t0}
				if out_path != "":
					var f := FileAccess.open(out_path, FileAccess.READ_WRITE if FileAccess.file_exists(out_path) else FileAccess.WRITE)
					f.seek_end()
					f.store_line(JSON.stringify(row))
					f.close()
				print("T945|%s" % JSON.stringify(row))
	_cleanup_crown(crown, prev)
	print("T945_BENCH_DONE")
	get_tree().quit.call_deferred(0)
