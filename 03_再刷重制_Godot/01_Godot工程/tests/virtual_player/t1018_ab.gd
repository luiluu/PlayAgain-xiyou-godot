extends "res://tests/virtual_player/t984_group_b_boss.gd"
## 【cc·T1018】攒大招前后对照：同一队、同一种子，只切换被量那个人的规则（队友两边都用新规则），只读量数。
## 先跑新规则；整场一次都没换过招就不再跑旧的（两边必然一样）。坦克、辅助不进规划，不跑。
##   --cost=12 只量前 12 回合本人每次出手的单次选招耗时（攒／不攒各选 7 遍取中位；要单独跑）
##   --vs=t1037 两边都攒大招，只切换 T1037 的两条小规则（回 TP 按打中几个人算、换招算上减益），两边都跑满
##   --vs=hold 新的一边改成「原选招带的减益值它一半以上的伤害，这一动就不换」，旧的一边同 --vs=t1037 的旧规则；只为比哪种做法好，正式代码里没有
##   --by-skill 逐招对账：估伤和实打差多少
##   --part=k-n 按人分片  --actors=1,95  --floors=12,21,28,36  --seed=3（或 --seeds=1-5）  --out=<json>
## 结果 rows：{a, f, s, sw 换招次数, n 出手次数, us 单次选招最久微秒, new: [个人每回合, 队伍每回合, 回合], old: 同}


class ABLogic extends BossBench:
	var on := true
	static var hold := "--vs=hold" in OS.get_cmdline_user_args()
	static var small := hold or "--vs=t1037" in OS.get_cmdline_user_args()
	var sw := 0
	var acts_n := 0
	var us := 0
	var cost := 0            # 还量几次出手的耗时（--cost=次数）
	var by := {}             # --by-skill：{招: [次数, 实打合计, 估伤合计]}，实打＝这次选招到本人下次选招之间多出来的伤害
	var by_last := 0
	var by_dmg := 0.0
	var by_on := false
	var cost_ms := []        # 每次出手 [不攒, 攒] 毫秒（各试 7 遍取中位，只算不放）

	func decide(u) -> Array:
		if not (u is XActor and int(u.actor_id) == focus):
			return super(u)
		if cost > 0:
			cost -= 1
			var t := {false: [], true: []}
			var seen: Dictionary = auto_seen.duplicate(true)
			for i in 8:
				for v in [false, true]:
					XTianqiAutoPlan.ON = v
					auto_seen = seen.duplicate(true)  # 记账每遍还原：重复累加会算错 TP，也不许沾上一遍估好的光
					var c0 := Time.get_ticks_usec()
					XSmartAI.choose(self, u, false, false)
					if i > 0:  # 第一次要读表，不算
						t[v].append(Time.get_ticks_usec() - c0)
			auto_seen = seen
			for v in t:
				t[v].sort()
			cost_ms.append([t[false][3] / 1000.0, t[true][3] / 1000.0])
		if small:
			XTianqiAutoPlan.AIMED = on
			XTianqiAutoPlan.AID = on
			if hold and on:
				XTianqiAutoPlan.ON = false
				var ai := XSmartAI.new(self, u)
				var raw := int(ai._choose(false, true, true).get("skill", {}).get("id", 0))
				XTianqiAutoPlan.ON = not ai.scored.any(func(r): return not r.c.item and int(r.c.rec.id) == raw and float(r.r.get("aid", 0.0)) >= 0.5)
		else:
			XTianqiAutoPlan.ON = on
		var was := XTianqiAutoPlan.swapped
		var t0 := Time.get_ticks_usec()
		var out: Array = super(u)
		us = maxi(us, Time.get_ticks_usec() - t0)
		if by_on:
			settle()
			var sk: Dictionary = out[0] if out.size() > 0 and out[0] is Dictionary else {}
			by_last = int(sk.get("id", 0))
			by_dmg = float(dmg.get(focus, 0.0))
			var ai := XSmartAI.new(self, u)
			ai.context = {"friends": actors, "foes": alive(enemies)}
			var row: Array = by.get_or_add(by_last, [0, 0.0, 0.0])
			row[0] += 1
			row[2] += XTianqiAutoPlan._est(ai, sk, alive(enemies)) if not sk.is_empty() and not XSmartAI.is_item(sk) else 0.0
		acts_n += 1
		sw += XTianqiAutoPlan.swapped - was
		XTianqiAutoPlan.ON = true
		XTianqiAutoPlan.AIMED = true
		XTianqiAutoPlan.AID = true
		return out

	func settle() -> void:
		mark()
		if by.has(by_last):
			by[by_last][1] += float(dmg.get(focus, 0.0)) - by_dmg


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1018ab_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XImportedBalance.probe_enabled = XImportedBalance.probe_enabled + K.PROBE_ENABLE
	XGojo.unlock_override = 1
	XTianqiPlaceholders.unlock_override = {181: true, 182: true, 183: true}
	XEnemy.force_roll = 100.0
	verbose = false
	var crown := OS.get_cache_dir().path_join("t1018ab_crown_%d.json" % OS.get_process_id())
	var prev := XDemonCrown.path_override
	XDemonCrown.path_override = crown
	if actors_arg.is_empty():
		for k in XTianqiBase.line_data().get("actors", {}):
			if not str(XTianqiBase.line_data().actors[k].get("role", "")) in ["坦克", "辅助"] and not XTianqi._disabled(int(k)):
				actors_arg.append(int(k))
		actors_arg.sort()
	var cost_n := 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cost="):
			cost_n = int(a.substr(7))
			max_turns = cost_n  # 只量耗时：打够次数就收，不跑旧规则
	var rows := []
	for c in _build_cases():
		for fl in floors:
			for sd in seeds:
				var row := {"a": int(c.focus), "f": int(fl), "s": int(sd), "ms": 0}
				var t0 := Time.get_ticks_msec()
				for on in [true, false]:
					if not on and (row.sw == 0 and not ABLogic.small or cost_n > 0):
						row["old"] = row.new
						break
					_reset_crown_file(crown)
					var ln: String = lines[(int(sd) - 1) % 4]
					var bs := 20261229 + int(fl) * 1000 + int(sd)
					var s: XState = _build_state("C", "lianyu", c.tinfo.duplicate(true), int(fl), floor_level_cap(int(fl)), ln, bs).state
					var L := ABLogic.new()
					L.focus = int(c.focus)
					L.focus_actor = s.actor(L.focus)
					L.on = on
					L.by_on = "--by-skill" in OS.get_cmdline_user_args()
					L.cost = cost_n
					var r := _fight_d271_floor(s, int(fl), ln, bs, L)
					var turns := maxi(1, int(r.turns))
					L.settle()
					for id in L.by:
						var b: Array = L.by[id]
						print("BY|%d|f%d|s%d|%s|%d|次数%d|实打%d|估%d|实打/估=%.2f" % [row.a, row.f, row.s, "新" if on else "旧", id, b[0], b[1] / b[0], b[2] / b[0], b[1] / maxf(1.0, b[2])])
					row["new" if on else "old"] = [roundi(float(L.dmg.get(L.focus, 0.0)) / turns), roundi(L.total() / turns), int(r.turns)]
					if on:
						row["sw"] = L.sw
						row["n"] = L.acts_n
						row["us_ms"] = L.us
						if cost_n > 0 and not L.cost_ms.is_empty():
							var sum: Array = L.cost_ms.reduce(func(x, y): return [x[0] + y[0], x[1] + y[1]], [0.0, 0.0])
							var k := L.cost_ms.size()
							print("COST|%d|f%d|s%d|出手%d|不攒=%.2f|攒=%.2f|%+.1f%%|单次最多 %+.1f%%" % [row.a, row.f, row.s, k, sum[0] / k, sum[1] / k, (sum[1] / sum[0] - 1.0) * 100.0, L.cost_ms.map(func(x): return (x[1] / x[0] - 1.0) * 100.0).max()])
				row.ms = Time.get_ticks_msec() - t0
				rows.append(row)
				print("AB|%d|f%d|s%d|sw%d/%d|new=%s|old=%s|ms=%d" % [row.a, row.f, row.s, row.sw, row.n, row.new, row.old, row.ms])
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows": rows}))
	f.close()
	_cleanup_crown(crown, prev)
	print("AB_DONE")
	get_tree().quit.call_deferred(0)
