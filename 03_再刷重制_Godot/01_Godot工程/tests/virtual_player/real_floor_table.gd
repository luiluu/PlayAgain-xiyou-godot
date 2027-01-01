extends "res://tests/virtual_player/t438_d271_benchmark.gd"
## 【cc·T1017】台子站位和真进图逐项对照：1～36 层 × 四条线。只量数，不是专项。
##   … res://tests/virtual_player/real_floor_table.tscn -- [--floors=1-36] [--mode=ladder|t438|xinmo] [--dkey=lianyu] [--out=<json>]
## 台子这边：照各工具自己的建档函数建档（ladder＝验场、量基准；t438＝重量台子 A～D 组和 T438），RF.enter 站位、开战。
## 真进图这边（real_entry.gd，不调 real_floor.gd）：同一份存档抹掉台子写的东西、人放回大厅、进度＝f，跑大厅门的事件、守层者的事件或 XTianqiSummit.run_door，直到游戏自己开战。
## 两边都用 ENTRY.read 直接读游戏（含敌人真实面板），一处不同就算错；真进图那边还要刚好开了一场、开场事件走完、第一回合打得起来；台子这边还要过 RF.check。
## xinmo：大厅闭关，已通 f 层，敌群照 XZhenqi 的 pending_trial。
const ENTRY := preload("res://tests/virtual_player/real_entry.gd")
const LB := preload("res://tests/virtual_player/ladder_build.gd")
const XP := preload("res://tests/virtual_player/xinmo_probe.gd")
const LN := ["war", "famine", "death", "plague"]
var tmode := "ladder"
var dkey := "lianyu"
var tout := ""

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="):
			tmode = a.substr(7)
		elif a.begins_with("--dkey="):
			dkey = a.substr(7)
		elif a.begins_with("--out="):
			tout = a.substr(6)
	super()


## 台子那边：RF.arm 之后照台子的开法 setup
func _open(s: XState, f: int, ln: String) -> Dictionary:
	XState._become_current(s)
	RF.arm(s)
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
	seed(4242 + f)
	lg.setup(troop, s, XBattleRandom.create(XRandomStream.hex64(4242 + f)))
	var r := ENTRY.read(lg, s)
	r["troop"] = troop
	r["bad"] = RF.check(lg, s)
	lg.end_battle(2)
	_clean()
	return r


func _clean() -> void:
	XZhenqi.battle = {}
	XZhenqi.pending_trial = {}
	XTianqiSummit.reset()


## 真进图那边。goods：买过的天平货只在买的那层的图里算，存档里的记录留着，层改成要去的那层（玩家进层前在大厅买）
func _real(s: XState, f: int) -> Dictionary:
	XState._become_current(s)
	seed(4242 + f)
	var host := ENTRY.new()
	add_child(host)
	host.probe = ENTRY.read
	host.dice = 4242 + f
	var r := {}
	if tmode == "xinmo":
		s.map_id = ENTRY.HALL
		await host.start_battle(XP.start_xinmo(s, s.battle_members()[0], f), true, true)
		r = host.fights[0]
	else:
		r = await host.climb(s, f)
	host.queue_free()
	_clean()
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
			for k in real.flags.keys().filter(func(x): return str(x).begins_with("real_floor")):
				real.flags.erase(k)
			real.set_variable(20, prog)
			var game := await _real(real, int(f))
			var bad: Array = mine.bad
			mine.erase("bad")
			if game.is_empty():
				bad.append("真进图没开战")
			elif not game.opened or not game.fought:
				bad.append("真进图开了战但没打起来")
			var diff := mine.keys().filter(func(k): return str(mine[k]) != str(game.get(k, "没有")))
			var ok := diff.is_empty() and bad.is_empty()
			wrong += int(not ok)
			rows.append({"floor": int(f), "line": ln, "ok": ok, "diff": diff, "bad": bad, "bench": mine, "game": game})
			print("RFT|%d|%s|%s|%s|%s|%s" % [f, ln, "OK" if ok else "BAD", str(diff), str(bad), JSON.stringify(mine)])
	if tout != "":
		var fh := FileAccess.open(tout, FileAccess.WRITE)
		fh.store_string(JSON.stringify({"mode": tmode, "diff": dkey, "rows": rows}, " "))
		fh.close()
	print("RFT_DONE|%s|%s|rows=%d|bad=%d" % [tmode, dkey, rows.size(), wrong])
	get_tree().quit(int(wrong > 0))
