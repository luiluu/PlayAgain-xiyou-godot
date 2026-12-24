extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T867】一只木桩和三只木桩各打一遍（同人、同装、同种子；口径同 t687_full_dummy：证道、75 级、31 层装备、养成叠满），看打群的场面差多少。
## --ids= --seeds=3 --turns=12 --foes-list=1,3 [--fix=<t867_modes.gd 里 SETS 的名字>] --out=<json>


## T867 R1：先把进阶做满再配装。原来没进阶，渡鸦停在 0 阶，黑翼裁决、万魂归鸦都没学会
func _weapon(which: String, key: String, s: XState, sd: int) -> Dictionary:
	var a: XActor = s.battle_members()[0]
	preload("res://tests/virtual_player/t438_d271_benchmark.gd")._apply_advance(s, a, "C")
	if int(a.actor_id) == 71:  # T871：诸葛的五行招由遁甲天书·终篇（CE359）教，同 t867_boss_bench
		for c in XDB.rec("CommonEvents", 359).list:
			if int(c.code) == 318:
				if int(c.parameters[2]) == 0:
					a.learn_skill(int(c.parameters[3]))
				else:
					a.forget_skill(int(c.parameters[3]))
	if sd == 7730:
		print("T867F_ADV|%d|阶=%d|招=%s" % [a.actor_id, XAdvance.rank(s, a.actor_id), str(a.skill_ids)])
	return super(which, key, s, sd)


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1
	for id in [181, 182]:
		XTianqiPlaceholders.unlock_override[id] = true
	rb = RB.new()
	XTianqiLedger.CAP_NINE = false
	event_tail = not OS.get_cmdline_user_args().has("--no-event-tail")  # T870：T867 归档的 C 节数是没跑事件量的，要对旧数时带这个参数
	var fix := ""
	var fl := [1, 3]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix="):
			fix = a.substr(6)
		elif a == "--mode=t870":  # T871 改前
			load("res://tests/virtual_player/t867_modes.gd").apply("t870")
		elif a.begins_with("--foes-list="):
			fl = Array(a.substr(12).split(",")).map(func(x): return int(x))
	if fix != "":
		load("res://tests/virtual_player/t867_modes.gd").apply_fix(fix)
	var rows := []
	for id in ids:
		var gear: Dictionary = CT.floor_gears([id], [30], 3, 6, 20261210, func(_f): return 75, "zhengdao").get(30, {})
		if not gear.has(id):
			print("T867F_SKIP|%d" % id)
			rows.append({"actor": id, "skip": true})
			continue
		for r in gear[id]:
			r.slot = int(r.slot)
		var row := {"actor": id, "fix": fix, "wtype": gear[id].filter(func(r): return int(r.slot) == 0).map(func(r): return int(r.get("id", 0)))}
		for n in fl:
			foes = n
			var v := []
			for i in seeds:
				XTianqiOrbs.clear_cache()
				v.append(roundi(_one(int(id), gear, "zhanfeng", "full", "", 7730 + i * 101).dpt))
			row["f%d" % n] = v
		rows.append(row)
		print("T867F|%s" % JSON.stringify(row))
		var f := FileAccess.open(out_file, FileAccess.WRITE)
		f.store_string(JSON.stringify({"rows": rows}))
		f.close()
	rb.free()
	print("T867F_DONE")
	get_tree().quit()
