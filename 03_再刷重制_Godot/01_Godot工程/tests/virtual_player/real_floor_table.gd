extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T1017】台子站位和真进图逐项对照：1～36 层 × 四条线。只量数，不是专项。
##   … res://tests/virtual_player/real_floor_table.tscn -- [--floors=1-36] [--mode=ladder|t438|xinmo] [--dkey=lianyu] [--out=<json>]
## 台子这边：照各工具自己的建档函数建档（ladder＝验场、量基准；t438＝重量台子 A～D 组和 T438），RF.enter 站位、开战。
## 真进图这边：同一份存档抹掉台子写的图和层，图从事件里找（哪张图的事件真开守层者那个敌群），进度＝f，34～36 层照 XTianqiSummit.run_floor 的开法。
## 两边打印 RF.facts 全部字段，一处不同就算错；台子这边还要过 RF.check。xinmo：大厅闭关，已通 f 层，对游戏里的 pending_trial 开法。
const LB := preload("res://tests/virtual_player/ladder_build.gd")
const XP := preload("res://tests/virtual_player/xinmo_probe.gd")
const LN := ["war", "famine", "death", "plague"]
var tmode := "ladder"
var dkey := "lianyu"
var tout := ""
var _maps := {}
const CLOSED := [11]   # 科维努斯镇：旧七层，照原版不开，图里还留着同一个首领


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			tmode = a.substr(7)
		elif a.begins_with("--dkey="):
			dkey = a.substr(7)
		elif a.begins_with("--out="):
			tout = a.substr(6)
	super()


## 事件里真的开这个敌群的图；几张都有的取地图名写着第 f 层的
func _event_map(troop: int, f: int) -> int:
	if _maps.is_empty():   # 敌群号 → [图]，全部地图扫一遍
		for m in range(1, XDB.table("MapInfos").size()):
			if not FileAccess.file_exists("res://modes/xiyou/generated/maps/Map%03d.json" % m):
				continue
			for e in XDB.map(m).get("events", []):
				for p in (e.get("pages", []) if e is Dictionary else []):
					for c in p.list:
						if int(c.code) == 301 and int(c.parameters[0]) == 0:
							var t := int(c.parameters[1])
							if not _maps.has(t):
								_maps[t] = []
							if not _maps[t].has(m):
								_maps[t].append(m)
	var hit: Array = _maps.get(troop, []).filter(func(m): return not CLOSED.has(m))
	var own := hit.filter(func(m): return XZhenqi.parse_floor(str(XDB.rec("MapInfos", m).get("name", ""))) == f)
	return int((own if not own.is_empty() else hit)[0]) if not hit.is_empty() else 0


func _open(s: XState, f: int, ln: String) -> Dictionary:
	XState._become_current(s)   # 切档会清掉「正在跑哪层」，要在它之后报层：台子走自己的 arm，真进图照 XTianqiSummit.run_floor
	if s.flags.has(RF.KEY):
		RF.arm(s)
	else:
		RF.summit_enter(f if tmode != "xinmo" else 0)
	seed(4242 + f)
	var troop := int(XGuardianRework.TROOPS.get(f, 0))
	if tmode == "xinmo":
		troop = XP.start_xinmo(s, s.battle_members()[0], f)
	elif f == 34:
		XTianqiSummit.prepare_hongjun(s)
		troop = int(XTianqiSummit.data().hongjun.troop)
	elif f >= 35:
		XTianqiHorsemen.prepare(ln, s, "shadow" if f == 35 else "body")
		troop = int(XTianqiLine.data(ln).shell_troop)
	var lg := XBattleLogic.new()
	lg.setup(troop, s, XBattleRandom.create(str(s.random_master)))
	var r := RF.facts(lg, s)
	r["troop"] = troop
	r["bad"] = RF.check(lg, s)
	lg.end_battle(2)
	XZhenqi.battle = {}
	XZhenqi.pending_trial = {}
	return r


func _run() -> void:
	preload("res://tests/xiyou_test_env.gd").isolate("t1017_%d" % OS.get_process_id(), false)
	XMessageBox.auto = true
	XEnemy.force_roll = 100.0
	RF.soft = true
	var rows := []
	var wrong := 0
	for f in floors:
		for ln in LN:
			var s: XState
			var prog := int(f) + 1 if tmode == "xinmo" else int(f)
			if tmode == "t438":
				s = _build_state("C" if dkey == "lianyu" else "B", dkey, {"field": [168, 102, 13, 120], "roles": ["输出", "坦克", "辅助", "辅助"], "helper": 6}, int(f), floor_level_cap(int(f)) if int(f) > 30 else LB.cap_level(int(f)), ln, 1017).state
			else:
				var p := LB.pick_team(dkey, 1017)
				s = LB.build(prog, dkey, dkey, p.team, p.helper, 1017, ln).state
			if tmode == "xinmo":
				RF.enter(s, int(f), prog, RF.HALL)
			var real := XState.from_dict(s.to_dict().duplicate(true))
			var mine := _open(s, int(f), ln)
			real.flags.erase(RF.KEY)
			real.map_id = RF.HALL if tmode == "xinmo" else _event_map(int(mine.troop), int(f)) if int(f) <= 33 else int(XTianqiSummit.floor_info(int(f)).map)
			real.set_variable(20, prog)
			var game := _open(real, int(f), ln)
			game.erase("bad")
			var bad: Array = mine.bad
			mine.erase("bad")
			var diff := mine.keys().filter(func(k): return str(mine[k]) != str(game[k]))
			var pend := RF.PENDING.has(int(f)) and bad.size() == 1 and str(bad[0]).begins_with("pending")   # 数还没定的层只标待定，别的项照比
			var ok := diff.is_empty() and (bad.is_empty() or pend)
			wrong += int(not ok)
			rows.append({"floor": int(f), "line": ln, "ok": ok, "pending": pend, "diff": diff, "bad": bad, "bench": mine, "game": game})
			print("RFT|%d|%s|%s|%s|%s|%s" % [f, ln, "PENDING" if ok and pend else "OK" if ok else "BAD", str(diff), str(bad), JSON.stringify(mine)])
	if tout != "":
		var fh := FileAccess.open(tout, FileAccess.WRITE)
		fh.store_string(JSON.stringify({"mode": tmode, "diff": dkey, "rows": rows}, " "))
		fh.close()
	print("RFT_DONE|%s|%s|rows=%d|bad=%d" % [tmode, dkey, rows.size(), wrong])
	get_tree().quit(int(wrong > 0))
