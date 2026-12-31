extends "res://tests/xiyou_t1003_self_stun_and_cache.gd"
## 【cc·T1018】单次选招耗时：同一局面不攒大招／攒大招各选 --n 次取中位（毫秒），只读。--actors=93,12 --tp=20,40 --n=15
## 每次都是新的一次 choose（只读窗口、估伤缓存从零开始）；要单独跑，别和别的 Godot 一起

func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1018c_%d" % OS.get_process_id(), false)
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	var ids := [93, 12, 108]
	var tps := [20.0, 40.0]
	var n := 15
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--actors="):
			ids = Array(a.substr(9).split(",")).map(func(x): return int(x))
			if a == "--actors=all":
				ids = XTianqiBase.line_data().get("actors", {}).keys().map(func(k): return int(k))
		elif a.begins_with("--tp="):
			tps = Array(a.substr(5).split(",")).map(func(x): return float(x))
		elif a.begins_with("--n="):
			n = int(a.substr(4))
	for id in ids:
		if XTianqi._disabled(id) and id != 180:
			continue
		var env := _setup_tq(id, 1, 11, [], true, 5e8)
		for tp in tps:
			env.actor.tp = tp
			var t := {false: [], true: []}
			var got := {}
			for i in n + 1:
				for on in [false, true]:
					if "--vs=t1037" in OS.get_cmdline_user_args():  # 两边都攒大招，只切换 T1037 加的
						XTianqiRelicFx.AI = on
						XTianqiAutoPlan.AIMED = on
						XTianqiAutoPlan.AID = on
					else:
						XTianqiAutoPlan.ON = on
					var t0 := Time.get_ticks_usec()
					var r := XSmartAI.choose(env.logic, env.actor, false, false)
					if i > 0:  # 第一次要读表，不算
						t[on].append(Time.get_ticks_usec() - t0)
					got[on] = int(r.get("skill", {}).get("id", 0))
			for k in t:
				t[k].sort()
			var off: float = t[false][n / 2] / 1000.0
			var on_ms: float = t[true][n / 2] / 1000.0
			print("COST|%d|tp%d|off=%.2f|on=%.2f|+%.1f%%|%d→%d" % [id, int(tp), off, on_ms, (on_ms / off - 1.0) * 100.0, got[false], got[true]])
		env.logic.end_battle(0)
	print("COST_DONE")
	get_tree().quit.call_deferred(0)
