extends "res://tests/virtual_player/t984_group_b_boss.gd"
## 【cc·T1018】攒大招前后对照：同一队、同一种子，只切换被量那个人的规则（队友两边都用新规则），只读量数。
## 先跑新规则；整场一次都没换过招就不再跑旧的（两边必然一样）。坦克、辅助不进规划，不跑。
##   --part=k-n 按人分片  --actors=1,95  --floors=12,21,28,36  --seed=3（或 --seeds=1-5）  --out=<json>
## 结果 rows：{a, f, s, sw 换招次数, n 出手次数, us 单次选招最久微秒, new: [个人每回合, 队伍每回合, 回合], old: 同}


class ABLogic extends BossBench:
	var on := true
	var sw := 0
	var acts_n := 0
	var us := 0

	func decide(u) -> Array:
		if not (u is XActor and int(u.actor_id) == focus):
			return super(u)
		XTianqiAutoPlan.ON = on
		var was := XTianqiAutoPlan.swapped
		var t0 := Time.get_ticks_usec()
		var out: Array = super(u)
		us = maxi(us, Time.get_ticks_usec() - t0)
		acts_n += 1
		sw += XTianqiAutoPlan.swapped - was
		XTianqiAutoPlan.ON = true
		return out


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
	var rows := []
	for c in _build_cases():
		for fl in floors:
			for sd in seeds:
				var row := {"a": int(c.focus), "f": int(fl), "s": int(sd), "ms": 0}
				var t0 := Time.get_ticks_msec()
				for on in [true, false]:
					if not on and row.sw == 0:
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
					var r := _fight_d271_floor(s, int(fl), ln, bs, L)
					var turns := maxi(1, int(r.turns))
					L.mark()
					row["new" if on else "old"] = [roundi(float(L.dmg.get(L.focus, 0.0)) / turns), roundi(L.total() / turns), int(r.turns)]
					if on:
						row["sw"] = L.sw
						row["n"] = L.acts_n
						row["us_ms"] = L.us
				row.ms = Time.get_ticks_msec() - t0
				rows.append(row)
				print("AB|%d|f%d|s%d|sw%d/%d|new=%s|old=%s|ms=%d" % [row.a, row.f, row.s, row.sw, row.n, row.new, row.old, row.ms])
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"rows": rows}))
	f.close()
	_cleanup_crown(crown, prev)
	print("AB_DONE")
	get_tree().quit.call_deferred(0)
