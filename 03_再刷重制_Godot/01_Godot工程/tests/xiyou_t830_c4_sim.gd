extends Node
## T835 长跑：四个入口 × 五档，用游戏的掷法（XTianqiBreaker.v10_rate＋v10_roll）连打，数平均几场一把，和方案 4.1 的期望比。
## 掷数只由种子和次数决定，所以每格再用真结算 grant_battle 打 REAL 场，中与不中要和前面逐场一样（整场结算一场约 10 毫秒，全用它跑太慢）。
## 三个固定种子，每个种子每格 BATTLES 场；零加成和典型队 +133% 各一遍。期望是 lib/breaker_c4_kit.gd 里独立算的。

const Kit := preload("res://tests/lib/tq_save_kit.gd")
const C4 := preload("res://tests/lib/breaker_c4_kit.gd")
const B := preload("res://modes/xiyou/core/tianqi_breaker_weapons.gd")
const SEEDS := [202612221, 202612222, 202612223]
const BATTLES := 3000
const REAL := 50
const BONUSES := [0.0, 133.0]

var results: Array = []


func _ready() -> void:
	_run.call_deferred()


func _check(name: String, ok: bool, detail = null) -> void:
	results.append({"name": name, "passed": ok, "detail": detail})


func _run() -> void:
	var kit := Kit.new("xiyou_t830_c4_sim")
	var tiers: Array = XTianqiDrop.table().bonus.tiers
	var t0 := Time.get_ticks_msec()
	for di in 5:
		var s := C4.state(C4.DIFFS[di])
		for entry in C4.ENTRIES:
			var lg := C4.entry_logic(s, entry)
			for b in BONUSES:
				C4.set_bonus(b)
				var p := C4.plan_rate(entry, di, b)
				var want := C4.expected(p)
				var each := []
				var worst := 0
				var hits_all := 0
				var rate := B.v10_rate(s, entry, XTianqiDrop.party_mult(s, XTianqiDrop._members(lg)))
				var head := []
				for sd in SEEDS:
					var acct := XTianqiDrop.store(s)
					acct["seed"] = sd
					acct.breaker_pity.clear()
					var hits := 0
					var gap := 0
					for i in BATTLES:
						gap += 1
						var hit := B.v10_roll(s, entry, rate)
						if sd == SEEDS[0] and i < REAL:
							head.append(hit)
						if hit:
							hits += 1
							worst = maxi(worst, gap)
							gap = 0
					hits_all += hits
					each.append(snappedf(float(BATTLES) / hits, 0.01))
				XTianqiDrop.store(s)["seed"] = SEEDS[0]
				XTianqiDrop.store(s).breaker_pity.clear()
				var real := []
				for i in REAL:
					real.append(B.grant_battle(lg).any(func(x): return x.type == "weapon"))
				s.gear.clear()
				lg.victory_texts.clear()
				var mean := float(BATTLES * SEEDS.size()) / hits_all
				print("C4SIM|%s|%s|+%d%%|概率 %.1f%%|期望 %.2f 场|实测 %.2f 场|各种子 %s|最长连空后第 %d 场出" % [C4.ENTRY_NAMES[entry], C4.DIFF_NAMES[C4.DIFFS[di]], int(b), p * 100.0, want, mean, str(each), worst])
				_check("%s_%s_%d" % [entry, C4.DIFFS[di], int(b)], absf(mean / want - 1.0) < 0.05 and each.all(func(v): return absf(v / want - 1.0) < 0.09) and worst <= 20 and real == head, [want, mean, each, worst, real == head])
	print("C4SIM_MS ", Time.get_ticks_msec() - t0)
	XTianqiDrop.table().bonus["tiers"] = tiers
	kit.teardown()
	var passed := results.filter(func(r): return r.passed).size()
	for r in results:
		if not r.passed:
			print("FAIL ", r.name, " ", JSON.stringify(r.detail))
	print("TEST_RESULT=" + JSON.stringify({"passed": passed, "total": results.size()}))
	get_tree().quit.call_deferred(0 if passed == results.size() else 1)
