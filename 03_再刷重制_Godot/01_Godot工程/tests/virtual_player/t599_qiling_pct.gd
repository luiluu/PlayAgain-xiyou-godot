extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## T599：器灵攻击系数型单下占目标最大生命的比例（只算不打；无属性，不含目标受击状态）。不是专项，跑法同 t438_d271_benchmark。
## 队伍、养成、敌人全用 T438 的四套模板；每格 2 队 × 4 人，开场读数。

const Q := preload("res://modes/xiyou/core/tianqi_qiling.gd")
const ROWS := [["随击", [30, 80]], ["碎痕", [100, 250]], ["残光", [40, 100]]]  # 异痕、异构（淡、没有放大）


func _run() -> void:
	XMessageBox.auto = true
	XTestMode.unlock_override = "user://t599_no_unlock"
	teams_n = 2
	for tpl in ["A", "B", "C", "D"]:
		var diff := template_diff(tpl)
		_tier_role_pools(diff)
		var teams := _pick_template_teams(tpl)
		for f in [31, 33, 36]:
			var pct := {}
			var atk := []
			var hp := 0.0
			for ti in mini(2, teams.size()):
				var built := _build_state(tpl, diff, teams[ti], f, floor_level_cap(f), "war", 599000 + f * 100 + ti)
				var s: XState = built.state
				XState._become_current(s)
				var lg = VPLogic.new()
				if f == 36:
					XTianqiHorsemen.prepare("war", s, "body")
				lg.setup(int(GUARDIAN[f]) if GUARDIAN.has(f) else int(XTianqiLine.data("war").shell_troop), s, XBattleRandom.create("0123012301230123"))
				var t = lg.enemies[0]
				for e in lg.enemies:
					if e.mhp > t.mhp:
						t = e
				hp = t.mhp
				for a in lg.actors:
					atk.append(roundi(Q.main_attack(a)))
					for r in ROWS:
						for i in 2:
							var v := minf(Q.base_value(a, t, Q.raw_attack(a, int(r[1][i])), 1.0, false), Q.hit_cap(a, t, Q.main_attack(a)))
							var k := "%s%d" % [r[0], r[1][i]]
							if not pct.has(k):
								pct[k] = []
							pct[k].append(v / hp * 100.0)
				lg.end_battle(1)
			atk.sort()
			var out := []
			for k in pct:
				var l: Array = pct[k]
				l.sort()
				out.append("%s%% %.4f~%.4f(中 %.4f)" % [k, l[0], l[-1], l[l.size() / 2]])
			print("T599 tpl=%s %s floor=%d hp=%d 主攻=%s | %s" % [tpl, diff, f, roundi(hp), atk, " ; ".join(out)])
	XTestMode.unlock_override = ""
	get_tree().quit.call_deferred(0)
