extends "res://tests/virtual_player/t687_full_dummy.gd"
## 【cc·T867】一只木桩和三只木桩各打一遍（同人、同装、同种子；口径同 t687_full_dummy：证道、75 级、31 层装备、养成叠满），看打群的场面差多少。
## --ids= --seeds=3 --turns=12 --foes-list=1,3 [--fix=<t867_modes.gd 里 SETS 的名字>] --out=<json>


func _run() -> void:
	XMessageBox.auto = true
	CT.JOIN_ALL = true
	XGojo.unlock_override = 1
	for id in [181, 182]:
		XTianqiPlaceholders.unlock_override[id] = true
	rb = RB.new()
	XTianqiLedger.CAP_NINE = false
	var fix := ""
	var fl := [1, 3]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fix="):
			fix = a.substr(6)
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
		var row := {"actor": id, "fix": fix}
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
